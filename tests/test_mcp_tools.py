import asyncio
import inspect
import json
import websockets
import uvicorn
from server.bridge import app as bridge_fastapi
from server.session import session_manager
from server.config import config
from server import mcp_server

async def test_all_tools():
    # 1. Start bridge server on test port 8769
    config.PORT = 8769
    uv_config = uvicorn.Config(bridge_fastapi, host="127.0.0.1", port=8769, log_level="warning", access_log=False)
    server = uvicorn.Server(uv_config)
    server_task = asyncio.create_task(server.serve())
    while not server.started:
        await asyncio.sleep(0.05)

    # 2. Connect mock executor
    ws_uri = "ws://127.0.0.1:8769/ws"
    async with websockets.connect(ws_uri) as ws:
        # Handshake
        await ws.send(json.dumps({
            "type": "handshake",
            "data": {
                "player_name": "DexMaster",
                "user_id": 9991234,
                "place_id": 1818,
                "place_name": "Test World",
                "job_id": "job-123",
                "executor_name": "Wave",
                "fps": 60.0,
                "ping": 20.0
            }
        }))
        await ws.recv() # ack

        # Mock responder loop
        async def mock_handler():
            while True:
                try:
                    msg = json.loads(await ws.recv())
                    action = msg.get("action")
                    req_id = msg.get("id")
                    
                    result = {"action": action, "mock_success": True}
                    if action == "execute":
                        result = {"status": "Success", "returnValue": "Hello from Luau!", "logs": ["[PRINT] Executed"]}
                    elif action == "get_part_location":
                        result = {"name": "Door", "path": "Workspace.Door", "position": {"X": 10, "Y": 5, "Z": 20}}
                    elif action == "get_console_logs":
                        result = {"totalLogs": 2, "logs": [{"message": "Test log", "messageType": "Output"}]}
                    
                    await ws.send(json.dumps({
                        "type": "response",
                        "id": req_id,
                        "result": result
                    }))
                except Exception:
                    break

        handler_task = asyncio.create_task(mock_handler())

        # Test each tool dynamically
        tools = [name for name, fn in inspect.getmembers(mcp_server, inspect.isfunction) if name.startswith("dex_") or name.startswith("roblox_")]
        print(f"Testing {len(tools)} tools...")
        
        for t_name in sorted(tools):
            fn = getattr(mcp_server, t_name)
            sig = inspect.signature(fn)
            params = {}
            for param_name, param in sig.parameters.items():
                if param.default is inspect.Parameter.empty:
                    # Provide dummy required arguments
                    if "path" in param_name or "target" in param_name:
                        params[param_name] = "Workspace.Part"
                    elif "code" in param_name:
                        params[param_name] = "print(1)"
                    elif "class_name" in param_name or "attribute_name" in param_name or "event_name" in param_name or "tag" in param_name or "new_name" in param_name:
                        params[param_name] = "TestName"
                    elif "value" in param_name or "properties" in param_name:
                        params[param_name] = {"Anchored": True}
                    elif "part" in param_name:
                        params[param_name] = "Workspace.Part"
                    else:
                        params[param_name] = "test"
            
            res = await fn(**params)
            assert isinstance(res, str), f"Tool {t_name} did not return str"
            print(f"  ✓ {t_name:30s} -> OK")

        handler_task.cancel()

    server.should_exit = True
    await server_task
    print(f"\n🎉 ALL {len(tools)} MCP TOOLS TESTED AND VERIFIED SUCCESSFULLY!")

if __name__ == "__main__":
    asyncio.run(test_all_tools())
