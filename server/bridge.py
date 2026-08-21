"""
FastAPI & WebSocket Bridge Server for Roblox Executors
"""
import asyncio
import json
import logging
import os
import time
from typing import Dict, Any, Optional
from fastapi import FastAPI, WebSocket, WebSocketDisconnect, Request, HTTPException
from fastapi.responses import HTMLResponse, PlainTextResponse, JSONResponse
from fastapi.middleware.cors import CORSMiddleware
from server.config import config
from server.session import session_manager, RobloxClient

logging.basicConfig(level=getattr(logging, config.LOG_LEVEL, logging.INFO))
logger = logging.getLogger("rbxmcp.bridge")

app = FastAPI(title="Roblox Dex MCP Bridge Server", version="2.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

LUA_CLIENT_PATH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "client", "roblox_client.lua")

@app.get("/", response_class=HTMLResponse)
async def dashboard(request: Request):
    active_client = session_manager.get_active_client()
    clients = session_manager.get_all_clients()
    
    host_header = request.headers.get("host", f"127.0.0.1:{config.PORT}")
    target_host = request.url.hostname or "127.0.0.1"
    if target_host in ("0.0.0.0", "::"):
        target_host = "127.0.0.1"

    status_badge = '<span style="color:#00e676;font-weight:bold;">● CONNECTED</span>' if active_client else '<span style="color:#ff5252;font-weight:bold;">○ WAITING FOR ROBLOX PLAYER</span>'
    
    player_info = ""
    if active_client:
        player_info = f"""
        <div style="background:#1e222d;border-radius:8px;padding:15px;margin-top:15px;border:1px solid #2a3142;">
            <h3 style="margin-top:0;color:#64b5f6;">🎮 Active Session Details</h3>
            <p><strong>Player:</strong> {active_client.player_name} (ID: {active_client.user_id})</p>
            <p><strong>Place Name:</strong> {active_client.place_name}</p>
            <p><strong>Place ID:</strong> {active_client.place_id} | <strong>Job ID:</strong> {active_client.job_id[:12]}...</p>
            <p><strong>Executor:</strong> <span style="background:#0d47a1;padding:2px 8px;border-radius:4px;">{active_client.executor_name}</span></p>
            <p><strong>Performance:</strong> {active_client.fps} FPS | Ping: {active_client.ping} ms</p>
            <p><strong>Connection Mode:</strong> {active_client.connection_type}</p>
        </div>
        """

    html = f"""
    <!DOCTYPE html>
    <html>
    <head>
        <title>Roblox Dex MCP Bridge (0.0.0.0)</title>
        <meta charset="utf-8">
        <style>
            body {{ font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; background: #0f1218; color: #e0e6ed; padding: 30px; margin: 0; }}
            .container {{ max-width: 900px; margin: 0 auto; background: #161b24; padding: 25px; border-radius: 12px; border: 1px solid #252d3d; box-shadow: 0 8px 30px rgba(0,0,0,0.5); }}
            h1 {{ margin-top: 0; color: #fff; display: flex; align-items: center; justify-content: space-between; }}
            .code-box {{ background: #0b0d13; border: 1px solid #2d3748; padding: 15px; border-radius: 8px; font-family: monospace; color: #81c784; overflow-x: auto; word-break: break-all; font-size: 15px; }}
            .btn {{ background: #1976d2; color: white; border: none; padding: 8px 16px; border-radius: 6px; cursor: pointer; font-size: 14px; text-decoration: none; display: inline-block; }}
            .btn:hover {{ background: #1565c0; }}
            .badge {{ background: #263238; padding: 3px 8px; border-radius: 4px; color: #80cbc4; font-size: 12px; }}
        </style>
    </head>
    <body>
        <div class="container">
            <h1>
                <span>⚡ Roblox Dex MCP Bridge <span class="badge">0.0.0.0:{config.PORT}</span></span>
                <span style="font-size:16px;">{status_badge}</span>
            </h1>
            <p>Bridge server bound to <code>0.0.0.0:{config.PORT}</code> (all network interfaces). Connect from localhost, LAN, emulator, or mobile!</p>
            
            <h3>🚀 Run in Roblox Executor</h3>
            <p>Execute this one-liner in your Roblox executor:</p>
            <div class="code-box">
                loadstring(game:HttpGet("http://{target_host}:{config.PORT}/client.lua"))()
            </div>
            
            {player_info}
            
            <h3>📊 Connected Clients ({len(clients)})</h3>
            <pre style="background:#0b0d13;padding:12px;border-radius:6px;color:#90caf9;">{json.dumps(clients, indent=2)}</pre>
            
            <div style="margin-top:20px;">
                <a href="/client.lua" class="btn" target="_blank">📄 View Client Lua Script</a>
                <a href="/status" class="btn" style="background:#37474f;">🔍 JSON Status API</a>
            </div>
        </div>
    </body>
    </html>
    """
    return html

@app.get("/client.lua", response_class=PlainTextResponse)
async def serve_client_script(request: Request):
    """Serves the Luau executor script, dynamically injecting host and port"""
    if os.path.exists(LUA_CLIENT_PATH):
        with open(LUA_CLIENT_PATH, "r", encoding="utf-8") as f:
            content = f.read()
            
            # Determine client-accessible host
            client_host = request.url.hostname or config.HOST
            if client_host in ("0.0.0.0", "::", ""):
                client_host = "127.0.0.1"
                
            client_port = request.url.port or config.PORT
            
            content = content.replace("{{BRIDGE_HOST}}", client_host)
            content = content.replace("{{BRIDGE_PORT}}", str(client_port))
            return content
    return "-- Roblox client script not found on server"

@app.get("/status")
async def get_status():
    active_client = session_manager.get_active_client()
    return {
        "status": "online",
        "active_client": active_client.to_dict() if active_client else None,
        "total_clients": len(session_manager.clients),
        "clients": session_manager.get_all_clients(),
        "bridge_host": config.HOST,
        "bridge_port": config.PORT,
        "arbitrary_execution_allowed": config.ALLOW_ARBITRARY_EXECUTION
    }

@app.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket):
    await websocket.accept()
    client_id = str(id(websocket))
    client = session_manager.register_client(client_id, ws_connection=websocket)
    logger.info(f"WebSocket client connected: {client_id}")
    
    try:
        while True:
            raw_data = await websocket.receive_text()
            try:
                msg = json.loads(raw_data)
                msg_type = msg.get("type", "unknown")
                
                if msg_type in ("handshake", "heartbeat"):
                    client.update_info(msg.get("data", {}))
                    await websocket.send_text(json.dumps({
                        "type": "ack",
                        "server_time": time.time(),
                        "status": "connected"
                    }))
                elif msg_type == "response":
                    session_manager.handle_rpc_response(msg)
                else:
                    logger.debug(f"Received unknown message type: {msg_type}")
            except json.JSONDecodeError:
                logger.warning(f"Invalid JSON from WebSocket client: {raw_data[:100]}")
    except WebSocketDisconnect:
        logger.info(f"WebSocket client disconnected: {client_id}")
    except Exception as e:
        logger.error(f"WebSocket error: {e}")
    finally:
        session_manager.unregister_client(client_id)

@app.post("/poll")
async def http_poll(request: Request):
    try:
        body = await request.json()
    except Exception:
        body = {}
        
    client_id = body.get("client_id", request.client.host if request.client else "http_client")
    
    if client_id not in session_manager.clients:
        client = session_manager.register_client(client_id, ws_connection=None)
    else:
        client = session_manager.clients[client_id]
        
    if "info" in body:
        client.update_info(body["info"])
        
    try:
        command = await asyncio.wait_for(client.http_outgoing_queue.get(), timeout=10.0)
        return {"has_command": True, "command": command}
    except asyncio.TimeoutError:
        return {"has_command": False, "command": None, "heartbeat": True}

@app.post("/response")
async def http_response(request: Request):
    try:
        body = await request.json()
        session_manager.handle_rpc_response(body)
        return {"status": "ok"}
    except Exception as e:
        return {"status": "error", "message": str(e)}

@app.post("/execute")
async def direct_execute(request: Request):
    if not config.ALLOW_ARBITRARY_EXECUTION:
        raise HTTPException(status_code=403, detail="Arbitrary execution is disabled in config")
    body = await request.json()
    script = body.get("script", "")
    if not script:
        raise HTTPException(status_code=400, detail="Missing 'script' parameter")
    try:
        res = await session_manager.send_rpc("execute", {"code": script})
        return res
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
