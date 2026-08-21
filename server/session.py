"""
Roblox Session & RPC Dispatch Manager
"""
import asyncio
import logging
import time
import uuid
from typing import Dict, Any, Optional, List
from server.config import config

logger = logging.getLogger("rbxmcp.session")

class RobloxClient:
    def __init__(self, client_id: str, ws_connection=None):
        self.client_id = client_id
        self.ws_connection = ws_connection
        self.player_name: str = "Unknown"
        self.user_id: int = 0
        self.place_id: int = 0
        self.place_name: str = "Unknown"
        self.job_id: str = ""
        self.executor_name: str = "Unknown Executor"
        self.fps: float = 60.0
        self.ping: float = 0.0
        self.last_seen: float = time.time()
        self.connected_at: float = time.time()
        self.connection_type: str = "websocket" if ws_connection else "http_poll"
        
        # Pending RPC futures: request_id -> asyncio.Future
        self.pending_requests: Dict[str, asyncio.Future] = {}
        # Outgoing queue for HTTP polling clients
        self.http_outgoing_queue: asyncio.Queue = asyncio.Queue()

    def is_alive(self, timeout_sec: float = 30.0) -> bool:
        return (time.time() - self.last_seen) < timeout_sec

    def update_info(self, info: Dict[str, Any]):
        self.last_seen = time.time()
        if "player_name" in info:
            self.player_name = str(info["player_name"])
        if "user_id" in info:
            self.user_id = int(info["user_id"])
        if "place_id" in info:
            self.place_id = int(info["place_id"])
        if "place_name" in info:
            self.place_name = str(info["place_name"])
        if "job_id" in info:
            self.job_id = str(info["job_id"])
        if "executor_name" in info:
            self.executor_name = str(info["executor_name"])
        if "fps" in info:
            self.fps = float(info["fps"])
        if "ping" in info:
            self.ping = float(info["ping"])

    def to_dict(self) -> Dict[str, Any]:
        return {
            "client_id": self.client_id,
            "player_name": self.player_name,
            "user_id": self.user_id,
            "place_id": self.place_id,
            "place_name": self.place_name,
            "job_id": self.job_id,
            "executor": self.executor_name,
            "fps": round(self.fps, 1),
            "ping_ms": round(self.ping, 1),
            "connection_type": self.connection_type,
            "online": self.is_alive(),
            "uptime_seconds": round(time.time() - self.connected_at, 1),
            "last_seen_seconds_ago": round(time.time() - self.last_seen, 1)
        }


class SessionManager:
    def __init__(self):
        self.clients: Dict[str, RobloxClient] = {}
        self.active_client_id: Optional[str] = None
        self._lock = asyncio.Lock()

    def register_client(self, client_id: str, ws_connection=None) -> RobloxClient:
        client = RobloxClient(client_id, ws_connection)
        self.clients[client_id] = client
        self.active_client_id = client_id
        logger.info(f"Registered new Roblox client: {client_id} (type: {client.connection_type})")
        return client

    def unregister_client(self, client_id: str):
        if client_id in self.clients:
            client = self.clients[client_id]
            # Cancel all pending requests
            for req_id, fut in list(client.pending_requests.items()):
                if not fut.done():
                    fut.set_exception(ConnectionResetError("Roblox client disconnected"))
            del self.clients[client_id]
            if self.active_client_id == client_id:
                alive = [cid for cid, c in self.clients.items() if c.is_alive()]
                self.active_client_id = alive[-1] if alive else None
            logger.info(f"Unregistered Roblox client: {client_id}")

    def get_active_client(self) -> Optional[RobloxClient]:
        if self.active_client_id and self.active_client_id in self.clients:
            c = self.clients[self.active_client_id]
            if c.is_alive():
                return c
        # Find any alive client
        for cid, c in reversed(list(self.clients.items())):
            if c.is_alive():
                self.active_client_id = cid
                return c
        return None

    def get_all_clients(self) -> List[Dict[str, Any]]:
        return [c.to_dict() for c in self.clients.values()]

    async def send_rpc(self, action: str, params: Optional[Dict[str, Any]] = None, timeout: Optional[float] = None) -> Dict[str, Any]:
        """
        Sends an RPC request to the connected Roblox client and awaits response.
        """
        client = self.get_active_client()
        if not client:
            raise ConnectionError(
                "No Roblox executor client is currently connected! "
                "Please execute the Roblox client script in your executor (e.g. loadstring(game:HttpGet('http://localhost:8765/client.lua'))())"
            )

        req_id = str(uuid.uuid4())
        payload = {
            "id": req_id,
            "action": action,
            "params": params or {}
        }

        loop = asyncio.get_running_loop()
        future: asyncio.Future = loop.create_future()
        client.pending_requests[req_id] = future

        timeout_val = timeout or config.TIMEOUT_SECONDS

        try:
            if client.ws_connection:
                # WebSocket send
                import json
                await client.ws_connection.send_text(json.dumps(payload))
            else:
                # HTTP long-polling queue
                await client.http_outgoing_queue.put(payload)

            result = await asyncio.wait_for(future, timeout=timeout_val)
            return result
        except asyncio.TimeoutError:
            logger.error(f"RPC request {action} (ID: {req_id}) timed out after {timeout_val}s")
            raise TimeoutError(f"Roblox executor took longer than {timeout_val}s to respond for action '{action}'")
        finally:
            client.pending_requests.pop(req_id, None)

    def handle_rpc_response(self, response_data: Dict[str, Any]):
        """
        Called when a response arrives from the Roblox client.
        """
        req_id = response_data.get("id")
        if not req_id:
            logger.warning("Received response without request id: %s", response_data)
            return

        for client in self.clients.values():
            if req_id in client.pending_requests:
                fut = client.pending_requests[req_id]
                if not fut.done():
                    if response_data.get("error"):
                        fut.set_exception(RuntimeError(response_data.get("error")))
                    else:
                        fut.set_result(response_data.get("result", {}))
                return
        logger.warning(f"No pending request found for ID: {req_id}")

session_manager = SessionManager()
