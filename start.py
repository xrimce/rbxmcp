#!/usr/bin/env python3
"""
Roblox Dex MCP - Master Server Runner
Runs the MCP server (Stdio / SSE) alongside the WebSocket/HTTP Roblox Bridge on 0.0.0.0.
"""
import argparse
import asyncio
import logging
import sys
import uvicorn
from server.config import config
from server.bridge import app as bridge_fastapi
from server.mcp_server import mcp_app

logging.basicConfig(
    level=getattr(logging, config.LOG_LEVEL, logging.INFO),
    format="[%(asctime)s] [%(levelname)s] [%(name)s] %(message)s",
    stream=sys.stderr
)
logger = logging.getLogger("rbxmcp.main")

async def run_stdio_with_bridge():
    uvicorn_config = uvicorn.Config(
        bridge_fastapi,
        host=config.HOST,
        port=config.PORT,
        log_level="warning",
        access_log=False
    )
    bridge_server = uvicorn.Server(uvicorn_config)
    bridge_task = asyncio.create_task(bridge_server.serve())
    logger.info(f"⚡ Roblox Bridge listening on http://{config.HOST}:{config.PORT} (WebSocket + HTTP on all interfaces)")
    logger.info(f"⚡ MCP Server running on stdio transport...")
    
    try:
        await mcp_app.run_stdio_async()
    finally:
        bridge_server.should_exit = True
        await bridge_task

async def run_bridge_only():
    print(f"\n=======================================================")
    print(f"🚀 Roblox Dex Bridge Server running on http://{config.HOST}:{config.PORT}")
    print(f"👉 Dashboard: http://localhost:{config.PORT}/")
    print(f"👉 Executor Script: http://localhost:{config.PORT}/client.lua")
    print(f"=======================================================\n")
    uvicorn_config = uvicorn.Config(
        bridge_fastapi,
        host=config.HOST,
        port=config.PORT,
        log_level=config.LOG_LEVEL.lower()
    )
    server = uvicorn.Server(uvicorn_config)
    await server.serve()

def main():
    parser = argparse.ArgumentParser(description="Roblox Dex MCP Server")
    parser.add_argument("--mode", choices=["stdio", "bridge", "sse"], default="stdio", help="Server mode (default: stdio)")
    parser.add_argument("--host", default=config.HOST, help="Host to bind bridge server to (default: 0.0.0.0)")
    parser.add_argument("--port", type=int, default=config.PORT, help="Port to bind bridge server to (default: 8765)")
    parser.add_argument("--bridge-only", action="store_true", help="Run only the bridge server (alias for --mode bridge)")
    
    args = parser.parse_args()
    config.HOST = args.host
    config.PORT = args.port

    mode = "bridge" if args.bridge_only else args.mode

    if mode == "bridge":
        asyncio.run(run_bridge_only())
    elif mode == "stdio":
        asyncio.run(run_stdio_with_bridge())
    elif mode == "sse":
        logger.info(f"Starting MCP in SSE mode on {config.HOST}:{config.PORT}...")
        mcp_app.run(transport="sse")

if __name__ == "__main__":
    main()
