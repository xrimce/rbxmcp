"""
Roblox Dex MCP Server Implementation
Complete Dex Explorer, Properties, Console, Decompiler, Interactions, Environment & Execution.
"""
import asyncio
import json
import logging
from typing import Dict, Any, List, Optional, Union
from mcp.server.mcpserver import MCPServer
from server.session import session_manager
from server.config import config

logger = logging.getLogger("rbxmcp.server")

mcp_app = MCPServer(
    name="roblox-dex-mcp",
    version="2.0.0"
)

def format_result(data: Any) -> str:
    if isinstance(data, str):
        return data
    return json.dumps(data, indent=2, ensure_ascii=False)


# =========================================================================
# 1. CORE STATUS & SCRIPT EXECUTION
# =========================================================================

@mcp_app.tool()
async def roblox_status() -> str:
    """
    Check the live connection status of the Roblox executor client.
    Returns player username, UserId, PlaceId, PlaceName, executor name, ping, and FPS.
    """
    active = session_manager.get_active_client()
    if not active or not active.is_alive():
        return (
            "⚠️ No Roblox executor client is currently connected.\n"
            f"To connect, run this in your Roblox executor:\n\n"
            f'loadstring(game:HttpGet("http://127.0.0.1:{config.PORT}/client.lua"))()'
        )
    return format_result(active.to_dict())


@mcp_app.tool()
async def roblox_execute(code: str, timeout: Optional[float] = 25.0) -> str:
    """
    Execute arbitrary Luau/Lua code on the connected Roblox client in executor context.
    Captures print statements, warnings, errors, and return values.
    
    Args:
        code: The Luau/Lua code to execute.
        timeout: Execution timeout in seconds (default 25s).
    """
    if not config.ALLOW_ARBITRARY_EXECUTION:
        return "❌ Arbitrary Luau execution is disabled in server configuration."
    try:
        res = await session_manager.send_rpc("execute", {"code": code}, timeout=timeout)
        return format_result(res)
    except Exception as e:
        return f"❌ Execution failed: {str(e)}"


# =========================================================================
# 2. CONSOLE & LOGS & PERFORMANCE STATS
# =========================================================================

@mcp_app.tool()
async def dex_get_console_logs(
    log_type: str = "all",
    search_query: Optional[str] = None,
    max_logs: int = 80
) -> str:
    """
    Get Roblox client engine console logs (prints, warnings, errors, info messages).
    
    Args:
        log_type: Filter by log type ('all', 'Output', 'Info', 'Warning', 'Error').
        search_query: Optional search keyword to filter log messages.
        max_logs: Maximum number of log entries to retrieve (default: 80).
    """
    try:
        res = await session_manager.send_rpc("get_console_logs", {
            "log_type": log_type,
            "search_query": search_query,
            "max_logs": max_logs
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get console logs: {str(e)}"


@mcp_app.tool()
async def dex_clear_console_logs() -> str:
    """
    Clear the in-memory console log history buffer.
    """
    try:
        res = await session_manager.send_rpc("clear_console_logs", {})
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to clear console logs: {str(e)}"


@mcp_app.tool()
async def dex_get_performance_stats() -> str:
    """
    Get live client performance statistics: FPS, Ping, Memory breakdown by tag
    (Physics, Textures, Meshes, Gui, Sounds, Instances, LuaHeap, Scripts), Network KB/s, and instance count.
    """
    try:
        res = await session_manager.send_rpc("get_performance_stats", {})
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get performance stats: {str(e)}"


# =========================================================================
# 3. DEX EXPLORER & HIERARCHY OPERATIONS
# =========================================================================

@mcp_app.tool()
async def dex_get_hierarchy(path: str = "Workspace", max_children: int = 50) -> str:
    """
    List children and hierarchy structure of an Instance path in Roblox (Dex Explorer).
    
    Args:
        path: Instance path (e.g. 'Workspace', 'Players', 'ReplicatedStorage', 'Lighting', 'CoreGui', 'Workspace.Map').
        max_children: Maximum children to return (default: 50).
    """
    try:
        res = await session_manager.send_rpc("get_hierarchy", {
            "path": path,
            "max_children": max_children
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get hierarchy for '{path}': {str(e)}"


@mcp_app.tool()
async def dex_find_parts(
    name_filter: Optional[str] = None,
    class_name: Optional[str] = "BasePart",
    parent_path: str = "Workspace",
    tag: Optional[str] = None,
    max_results: int = 30
) -> str:
    """
    Search for parts or instances across Workspace or any container (Dex Search).
    
    Args:
        name_filter: Name or substring to search for.
        class_name: Class filter (e.g. 'BasePart', 'Part', 'MeshPart', 'Model', 'Humanoid', 'Script', 'RemoteEvent'). Set to None for any class.
        parent_path: Root container (default: 'Workspace').
        tag: Optional CollectionService tag.
        max_results: Max results (default: 30).
    """
    try:
        res = await session_manager.send_rpc("find_parts", {
            "name_filter": name_filter,
            "class_name": class_name,
            "parent_path": parent_path,
            "tag": tag,
            "max_results": max_results
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Search failed: {str(e)}"


@mcp_app.tool()
async def dex_clone_instance(
    path: str,
    new_parent_path: Optional[str] = None,
    new_name: Optional[str] = None
) -> str:
    """
    Duplicate / clone an instance to an optional new parent with an optional new name.
    
    Args:
        path: Path to the instance to clone (e.g. 'Workspace.Model1').
        new_parent_path: Destination parent path (defaults to same parent).
        new_name: Optional new name for the cloned instance.
    """
    try:
        res = await session_manager.send_rpc("clone_instance", {
            "path": path,
            "new_parent_path": new_parent_path,
            "new_name": new_name
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Clone failed: {str(e)}"


@mcp_app.tool()
async def dex_rename_instance(path: str, new_name: str) -> str:
    """
    Rename an instance in the game.
    
    Args:
        path: Path to the instance (e.g. 'Workspace.Part').
        new_name: New name for the instance.
    """
    try:
        res = await session_manager.send_rpc("rename_instance", {
            "path": path,
            "new_name": new_name
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Rename failed: {str(e)}"


@mcp_app.tool()
async def dex_reparent_instance(path: str, new_parent_path: str) -> str:
    """
    Move an instance to a new parent container.
    
    Args:
        path: Path to the instance.
        new_parent_path: Path to the new parent container.
    """
    try:
        res = await session_manager.send_rpc("reparent_instance", {
            "path": path,
            "new_parent_path": new_parent_path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Reparent failed: {str(e)}"


@mcp_app.tool()
async def dex_clear_children(path: str) -> str:
    """
    Delete all children of an instance (:ClearAllChildren()).
    
    Args:
        path: Path to the parent instance.
    """
    try:
        res = await session_manager.send_rpc("clear_children", {
            "path": path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to clear children: {str(e)}"


@mcp_app.tool()
async def dex_get_instance_path(path: str) -> str:
    """
    Generate exact Lua code path for referencing an instance (e.g. game:GetService("ReplicatedStorage").Remotes.Buy).
    
    Args:
        path: Path or name of the instance.
    """
    try:
        res = await session_manager.send_rpc("get_instance_path", {
            "path": path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get code path: {str(e)}"


# =========================================================================
# 4. ATTRIBUTES & TAGS
# =========================================================================

@mcp_app.tool()
async def dex_set_attribute(path: str, attribute_name: str, value: Any) -> str:
    """
    Set a custom attribute on any instance.
    
    Args:
        path: Path to the instance.
        attribute_name: Name of the attribute.
        value: Value to set (string, number, boolean, Vector3, Color3, etc.).
    """
    try:
        res = await session_manager.send_rpc("set_attribute", {
            "path": path,
            "attribute_name": attribute_name,
            "value": value
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to set attribute: {str(e)}"


@mcp_app.tool()
async def dex_get_attributes(path: str) -> str:
    """
    Get all attributes of an instance.
    
    Args:
        path: Path to the instance.
    """
    try:
        res = await session_manager.send_rpc("get_attributes", {
            "path": path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get attributes: {str(e)}"


@mcp_app.tool()
async def dex_add_tag(path: str, tag: str) -> str:
    """
    Add a CollectionService tag to an instance.
    
    Args:
        path: Path to the instance.
        tag: Tag name to add.
    """
    try:
        res = await session_manager.send_rpc("add_tag", {
            "path": path,
            "tag": tag
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to add tag: {str(e)}"


@mcp_app.tool()
async def dex_remove_tag(path: str, tag: str) -> str:
    """
    Remove a CollectionService tag from an instance.
    
    Args:
        path: Path to the instance.
        tag: Tag name to remove.
    """
    try:
        res = await session_manager.send_rpc("remove_tag", {
            "path": path,
            "tag": tag
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to remove tag: {str(e)}"


@mcp_app.tool()
async def dex_get_tagged_instances(tag: str, max_results: int = 50) -> str:
    """
    Find all instances across the entire game tagged with a CollectionService tag.
    
    Args:
        tag: Tag name to search for.
        max_results: Max instances to return (default: 50).
    """
    try:
        res = await session_manager.send_rpc("get_tagged_instances", {
            "tag": tag,
            "max_results": max_results
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get tagged instances: {str(e)}"


# =========================================================================
# 5. 3D PART LOCATOR & PROPERTIES
# =========================================================================

@mcp_app.tool()
async def dex_get_part_location(part_identifier: str) -> str:
    """
    Locate where a part is in 3D world space and hierarchy.
    Returns exact World Position (X, Y, Z), CFrame, Size, Distance to LocalPlayer,
    Direction, Parent Model, Material, Color, Anchored status, and nearby objects.
    
    Args:
        part_identifier: Full path (e.g. 'Workspace.Baseplate') or part name (e.g. 'SpawnLocation', 'Door').
    """
    try:
        res = await session_manager.send_rpc("get_part_location", {
            "identifier": part_identifier
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to locate part '{part_identifier}': {str(e)}"


@mcp_app.tool()
async def dex_get_properties(path: str, property_names: Optional[List[str]] = None) -> str:
    """
    Get all properties, attributes, and tags for any Instance (Dex Properties Window).
    
    Args:
        path: Path to the instance (e.g. 'Workspace.Part', 'Players.LocalPlayer.Character.Humanoid').
        property_names: Optional list of specific property names to read.
    """
    try:
        res = await session_manager.send_rpc("get_properties", {
            "path": path,
            "property_names": property_names
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get properties for '{path}': {str(e)}"


@mcp_app.tool()
async def dex_set_properties(path: str, properties: Dict[str, Any]) -> str:
    """
    Modify properties on an Instance (Dex Property Editing).
    Automatically converts JSON types to Roblox Luau types (Vector3, CFrame, Color3, BrickColor, Enum, etc.).
    
    Args:
        path: Path to the instance.
        properties: Dictionary of property names and new values.
    """
    try:
        res = await session_manager.send_rpc("set_properties", {
            "path": path,
            "properties": properties
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to set properties for '{path}': {str(e)}"


# =========================================================================
# 6. SCRIPT VIEWER & DECOMPILER
# =========================================================================

@mcp_app.tool()
async def dex_list_scripts(
    parent_path: str = "Workspace",
    script_type: str = "all",
    max_results: int = 50
) -> str:
    """
    List all scripts (LocalScript, ModuleScript, Script) in Workspace, ReplicatedStorage, or any service.
    
    Args:
        parent_path: Container path to scan.
        script_type: Filter by script type ('all', 'LocalScript', 'ModuleScript', 'Script').
        max_results: Max scripts to return (default: 50).
    """
    try:
        res = await session_manager.send_rpc("list_scripts", {
            "parent_path": parent_path,
            "script_type": script_type,
            "max_results": max_results
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to list scripts under '{parent_path}': {str(e)}"


@mcp_app.tool()
async def dex_decompile_script(script_path: str) -> str:
    """
    Decompile / view the Luau source code of a LocalScript or ModuleScript (Dex Script Viewer).
    
    Args:
        script_path: Path to the script (e.g. 'StarterPlayer.StarterPlayerScripts.PlayerModule').
    """
    try:
        res = await session_manager.send_rpc("decompile_script", {
            "path": script_path
        }, timeout=45.0)
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to decompile script '{script_path}': {str(e)}"


@mcp_app.tool()
async def dex_require_module(path: str) -> str:
    """
    Require a ModuleScript and inspect the returned table / functions / values.
    
    Args:
        path: Path to the ModuleScript.
    """
    try:
        res = await session_manager.send_rpc("require_module", {
            "path": path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to require module '{path}': {str(e)}"


# =========================================================================
# 7. DEBUG, ENVIRONMENT & CONNECTIONS
# =========================================================================

@mcp_app.tool()
async def dex_get_running_scripts(max_results: int = 40) -> str:
    """
    Get all currently running scripts in the Lua VM using getrunningscripts().
    """
    try:
        res = await session_manager.send_rpc("get_running_scripts", {
            "max_results": max_results
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get running scripts: {str(e)}"


@mcp_app.tool()
async def dex_get_loaded_modules(max_results: int = 40) -> str:
    """
    Get all loaded ModuleScripts in memory using getloadedmodules().
    """
    try:
        res = await session_manager.send_rpc("get_loaded_modules", {
            "max_results": max_results
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get loaded modules: {str(e)}"


@mcp_app.tool()
async def dex_get_env(env_type: str = "getgenv", search_key: Optional[str] = None) -> str:
    """
    Inspect global environment variables and tables (getgenv, _G, or shared).
    
    Args:
        env_type: Type of environment ('getgenv', '_G', 'shared').
        search_key: Optional key to search for.
    """
    try:
        res = await session_manager.send_rpc("get_env", {
            "env_type": env_type,
            "search_key": search_key
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get environment: {str(e)}"


@mcp_app.tool()
async def dex_get_connections(path: str, event_name: str) -> str:
    """
    Inspect active script connections on an RBXScriptSignal (e.g. Part.Touched, Button.MouseButton1Click).
    
    Args:
        path: Path to the instance.
        event_name: Name of the event signal (e.g. 'Touched', 'MouseButton1Click', 'Changed').
    """
    try:
        res = await session_manager.send_rpc("get_connections", {
            "path": path,
            "event_name": event_name
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get connections for '{path}.{event_name}': {str(e)}"


# =========================================================================
# 8. INTERACTION ACTIONS (CLICK, PROMPT, TOUCH)
# =========================================================================

@mcp_app.tool()
async def dex_fire_click_detector(path: str, distance: float = 0.0) -> str:
    """
    Fire / click a ClickDetector on any part in the game.
    
    Args:
        path: Path to the ClickDetector or parent part.
        distance: Distance simulation (default: 0.0 studs).
    """
    try:
        res = await session_manager.send_rpc("fire_click_detector", {
            "path": path,
            "distance": distance
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to fire ClickDetector: {str(e)}"


@mcp_app.tool()
async def dex_fire_proximity_prompt(path: str) -> str:
    """
    Trigger a ProximityPrompt on any part in the game.
    
    Args:
        path: Path to the ProximityPrompt or parent part.
    """
    try:
        res = await session_manager.send_rpc("fire_proximity_prompt", {
            "path": path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to trigger ProximityPrompt: {str(e)}"


@mcp_app.tool()
async def dex_fire_touch_interest(part1_path: str, part2_path: Optional[str] = None) -> str:
    """
    Trigger a touch event between two parts (or between a part and LocalPlayer's HumanoidRootPart).
    
    Args:
        part1_path: Path to the first part (e.g. 'Workspace.KillBrick', 'Workspace.Coin').
        part2_path: Path to the second part (defaults to LocalPlayer's HumanoidRootPart).
    """
    try:
        res = await session_manager.send_rpc("fire_touch_interest", {
            "part1": part1_path,
            "part2": part2_path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to fire TouchInterest: {str(e)}"


# =========================================================================
# 9. PLAYER & TELEPORTATION
# =========================================================================

@mcp_app.tool()
async def dex_teleport_player(target: str, offset_y: float = 3.0) -> str:
    """
    Teleport the local player's character to a target part, coordinate, or another player.
    
    Args:
        target: Part path (e.g. 'Workspace.Map.Spawn'), part name, player name, or coordinate string ('100, 20, -50').
        offset_y: Vertical offset in studs above target (default: 3.0 studs).
    """
    try:
        res = await session_manager.send_rpc("teleport_player", {
            "target": target,
            "offset_y": offset_y
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Teleport failed: {str(e)}"


@mcp_app.tool()
async def dex_get_players(include_backpack: bool = True) -> str:
    """
    Get information on all players in the server (health, team, character position, distance, equipped tool, backpack inventory).
    
    Args:
        include_backpack: Whether to include inventory/tools for each player (default: True).
    """
    try:
        res = await session_manager.send_rpc("get_players", {
            "include_backpack": include_backpack
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get players: {str(e)}"


# =========================================================================
# 10. REMOTES & NETWORK INTERCEPTION (COBALT SPY)
# =========================================================================

@mcp_app.tool()
async def dex_list_remotes(parent_path: str = "ReplicatedStorage", max_results: int = 50) -> str:
    """
    List all RemoteEvents, RemoteFunctions, and UnreliableRemoteEvents in the game.
    
    Args:
        parent_path: Container path to scan (default: 'ReplicatedStorage').
        max_results: Max remotes to return (default: 50).
    """
    try:
        res = await session_manager.send_rpc("list_remotes", {
            "parent_path": parent_path,
            "max_results": max_results
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to list remotes: {str(e)}"


@mcp_app.tool()
async def dex_fire_remote(remote_path: str, args: Optional[List[Any]] = None, is_invoke: bool = False) -> str:
    """
    Fire a RemoteEvent or invoke a RemoteFunction on the server with arguments.
    
    Args:
        remote_path: Path to the remote.
        args: List of arguments to pass to the remote.
        is_invoke: True if invoking a RemoteFunction, False if firing a RemoteEvent.
    """
    try:
        res = await session_manager.send_rpc("fire_remote", {
            "path": remote_path,
            "args": args or [],
            "is_invoke": is_invoke
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to call remote '{remote_path}': {str(e)}"


@mcp_app.tool()
async def dex_start_remote_listener(block_ignored: bool = False) -> str:
    """
    Start or resume the Cobalt two-way Remote Spy / listener on the Roblox client.
    Captures both Outgoing (__namecall FireServer/InvokeServer) and Incoming (OnClientEvent) network traffic.
    """
    try:
        res = await session_manager.send_rpc("start_remote_listener", {
            "block_ignored": block_ignored
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to start remote listener: {str(e)}"


@mcp_app.tool()
async def dex_stop_remote_listener() -> str:
    """
    Pause / stop the active Remote Spy listener on the Roblox client.
    """
    try:
        res = await session_manager.send_rpc("stop_remote_listener", {})
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to stop remote listener: {str(e)}"


@mcp_app.tool()
async def dex_get_remote_logs(
    remote_name: Optional[str] = None,
    class_name: Optional[str] = None,
    direction: Optional[str] = "ALL",
    max_logs: int = 50,
    search_query: Optional[str] = None
) -> str:
    """
    Retrieve captured remote calls intercepted by the Cobalt Remote Spy.
    Returns caller information (script path, line, closure type, isExecutor), timestamps, and serialized arguments.
    
    Args:
        remote_name: Filter by remote name substring (e.g. 'Buy', 'Attack', 'Step').
        class_name: Filter by ClassName ('RemoteEvent', 'RemoteFunction', 'UnreliableRemoteEvent', 'BindableEvent', 'BindableFunction').
        direction: Filter by direction ('ALL', 'OUTGOING', 'INCOMING').
        max_logs: Maximum number of log records to return (default: 50).
        search_query: Free-text search across remote names, paths, methods, and calling scripts.
    """
    try:
        res = await session_manager.send_rpc("get_remote_logs", {
            "remote_name": remote_name,
            "class_name": class_name,
            "direction": direction,
            "max_logs": max_logs,
            "search_query": search_query
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get remote logs: {str(e)}"


@mcp_app.tool()
async def dex_clear_remote_logs() -> str:
    """
    Clear the in-memory Cobalt Remote Spy call logs buffer.
    """
    try:
        res = await session_manager.send_rpc("clear_remote_logs", {})
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to clear remote logs: {str(e)}"


@mcp_app.tool()
async def dex_generate_remote_code(log_index: int = 1, code_type: str = "call") -> str:
    """
    Generate clean, runnable Luau code for any captured remote call from the logs buffer.
    
    Args:
        log_index: The log entry ID to generate code for (default: 1, most recent).
        code_type: 'call' to generate a reproduction script, or 'hook' to generate an interception hookmetamethod template.
    """
    try:
        res = await session_manager.send_rpc("generate_remote_code", {
            "log_index": log_index,
            "code_type": code_type
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to generate remote code: {str(e)}"


@mcp_app.tool()
async def dex_block_remote(path: str, blocked: bool = True) -> str:
    """
    Block a RemoteEvent, RemoteFunction, or Bindable from executing or sending traffic across the network.
    
    Args:
        path: Path to the remote instance (e.g. 'ReplicatedStorage.Remotes.BanPlayer').
        blocked: True to block, False to unblock.
    """
    try:
        res = await session_manager.send_rpc("block_remote", {
            "path": path,
            "blocked": blocked
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to set remote blocking for '{path}': {str(e)}"


@mcp_app.tool()
async def dex_unblock_remote(path: str) -> str:
    """
    Unblock a previously blocked remote instance so it can fire normally again.
    
    Args:
        path: Path to the remote instance.
    """
    try:
        res = await session_manager.send_rpc("unblock_remote", {
            "path": path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to unblock remote '{path}': {str(e)}"


@mcp_app.tool()
async def dex_ignore_remote(path: str, ignored: bool = True) -> str:
    """
    Ignore a remote from being recorded into the spy log buffer (filters spammy remotes).
    
    Args:
        path: Path to the remote instance.
        ignored: True to ignore, False to unignore.
    """
    try:
        res = await session_manager.send_rpc("ignore_remote", {
            "path": path,
            "ignored": ignored
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to ignore remote '{path}': {str(e)}"


@mcp_app.tool()
async def dex_unignore_remote(path: str) -> str:
    """
    Unignore a remote so it resumes being recorded in spy logs.
    
    Args:
        path: Path to the remote instance.
    """
    try:
        res = await session_manager.send_rpc("unignore_remote", {
            "path": path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to unignore remote '{path}': {str(e)}"


@mcp_app.tool()
async def dex_replay_remote(log_index: int = 1) -> str:
    """
    Replay / re-fire an intercepted remote call using its exact recorded arguments.
    
    Args:
        log_index: The log ID of the captured call to replay.
    """
    try:
        res = await session_manager.send_rpc("replay_remote", {
            "log_index": log_index
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to replay remote: {str(e)}"


@mcp_app.tool()
async def dex_bypass_anticheat() -> str:
    """
    Scan for and bypass active in-game client anticheats (such as Adonis Anti-Cheat).
    """
    try:
        res = await session_manager.send_rpc("bypass_anticheat", {})
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to run anticheat bypass: {str(e)}"


# =========================================================================
# 11. CREATION, DELETION, SAVEINSTANCE & VISUALS
# =========================================================================

@mcp_app.tool()
async def dex_create_instance(
    class_name: str,
    parent_path: str = "Workspace",
    properties: Optional[Dict[str, Any]] = None
) -> str:
    """
    Create a new Roblox Instance (Part, Model, Highlight, PointLight, SelectionBox, Folder, etc.) with properties.
    
    Args:
        class_name: The ClassName to instantiate (e.g. 'Part', 'Highlight', 'PointLight', 'Folder').
        parent_path: Where to parent the instance (default: 'Workspace').
        properties: Dictionary of initial properties.
    """
    try:
        res = await session_manager.send_rpc("create_instance", {
            "class_name": class_name,
            "parent_path": parent_path,
            "properties": properties or {}
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to create instance '{class_name}': {str(e)}"


@mcp_app.tool()
async def dex_destroy_instance(path: str) -> str:
    """
    Destroy / remove an instance from the game.
    
    Args:
        path: Path to the instance to delete.
    """
    try:
        res = await session_manager.send_rpc("destroy_instance", {
            "path": path
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to destroy instance '{path}': {str(e)}"


@mcp_app.tool()
async def dex_highlight_instance(
    path: str,
    fill_color: str = "#00FF00",
    outline_color: str = "#FFFFFF",
    duration_seconds: float = 15.0
) -> str:
    """
    Create a 3D visual Highlight / ESP box around any part or model in the game (visible to player).
    
    Args:
        path: Path or name of the instance to highlight.
        fill_color: Hex color string for fill (default: '#00FF00' green).
        outline_color: Hex color string for outline (default: '#FFFFFF' white).
        duration_seconds: How long the highlight should stay active (default: 15s).
    """
    try:
        res = await session_manager.send_rpc("highlight_instance", {
            "path": path,
            "fill_color": fill_color,
            "outline_color": outline_color,
            "duration": duration_seconds
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to highlight '{path}': {str(e)}"


@mcp_app.tool()
async def dex_save_instance(path: Optional[str] = None, mode: str = "full") -> str:
    """
    Save / download an instance or the entire place to a file using executor saveinstance().
    
    Args:
        path: Optional path to an instance/model to save (or None for the entire place).
        mode: Save mode ('full', 'scripts', 'noscripts').
    """
    try:
        res = await session_manager.send_rpc("save_instance", {
            "path": path or "",
            "options": {"mode": mode}
        }, timeout=60.0)
        return format_result(res)
    except Exception as e:
        return f"❌ SaveInstance failed: {str(e)}"


@mcp_app.tool()
async def dex_get_nil_instances(class_filter: Optional[str] = None, max_results: int = 30) -> str:
    """
    Retrieve instances parented to nil (orphaned / hidden objects using getnilinstances()).
    
    Args:
        class_filter: Optional ClassName filter (e.g. 'Script', 'LocalScript', 'ModuleScript', 'Part').
        max_results: Maximum results to return (default: 30).
    """
    try:
        res = await session_manager.send_rpc("get_nil_instances", {
            "class_filter": class_filter,
            "max_results": max_results
        })
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get nil instances: {str(e)}"


@mcp_app.tool()
async def dex_get_game_info() -> str:
    """
    Get place metadata and environment information (PlaceId, GameId, JobId, PlaceVersion, Server Time, Player Count, Gravity).
    """
    try:
        res = await session_manager.send_rpc("get_game_info", {})
        return format_result(res)
    except Exception as e:
        return f"❌ Failed to get game info: {str(e)}"
