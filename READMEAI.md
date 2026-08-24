# 🤖 Roblox Dex MCP Server (`rbxmcp`) — Protocol & Integration Reference

> **Roblox Dex MCP Server (`rbxmcp`) Protocol Reference**  
> This guide details how to interact with live Roblox game instances, inspect hierarchies, decompile LocalScripts & ModuleScripts, manipulate properties, spy on / intercept network traffic with Cobalt, and inject real-time GUIs using the **Roblox Dex MCP Server**.

---

## 🏗️ Architecture Overview

```mermaid
graph TD
    Client["MCP Client (Antigravity / Claude / Cursor)"] -- "MCP Protocol (stdio / SSE)" --> MCPServer["RBX-MCP Server (Python)"]
    MCPServer -- "RPC Dispatch" --> Bridge["FastAPI Bridge (0.0.0.0:8765)"]
    Bridge -- "WebSocket / HTTP Long-Poll" --> RobloxClient["Roblox Executor / Studio (Luau)"]
    RobloxClient -- "Cobalt Interceptor & Reflection" --> GameWorld["Live Roblox Game (Workspace, ReplicatedStorage)"]
```

1. **MCP Layer (`server/mcp_server.py`)**: Exposes **51 specialized Dex tools** for instance reflection, decompilation, memory stats, Cobalt remote spying, and physics manipulation.
2. **Bridge Server (`server/bridge.py` & `server/session.py`)**: Asynchronous RPC router bound to `0.0.0.0:8765` handling WebSockets (`/ws`) and HTTP polling (`/poll`, `/response`, `/execute`).
3. **Luau Client (`client/roblox_client.lua`)**: In-game client supporting **Delta, Synapse, Wave, Solara, Arceus X, Studio**, and mobile executors.

---

## 🚀 Quick Setup

### 1. Register in MCP Configs

#### **Antigravity CLI / IDE** (`~/.gemini/config/mcp_config.json`)
```json
{
  "mcpServers": {
    "roblox-dex": {
      "command": "python3",
      "args": ["/teamspace/studios/this_studio/pro/rbxmcp/start.py"],
      "env": {
        "RBXMCP_HOST": "0.0.0.0",
        "RBXMCP_PORT": "8765"
      }
    }
  }
}
```

#### **Claude Code / Desktop** (`~/.claude.json` or `.mcp.json`)
```json
{
  "mcpServers": {
    "roblox-dex": {
      "command": "python3",
      "args": ["/teamspace/studios/this_studio/pro/rbxmcp/start.py"],
      "env": {
        "RBXMCP_HOST": "0.0.0.0",
        "RBXMCP_PORT": "8765"
      }
    }
  }
}
```

### 2. Launching the Bridge & Client Execution
Start bridge in background:
```bash
PYTHONPATH=/teamspace/studios/this_studio/pro/rbxmcp python3 start.py --bridge-only
```

In Roblox executor, run:
```lua
loadstring(game:HttpGet("http://127.0.0.1:8765/client.lua"))()
```

---

## 🛠️ Complete MCP Tool Reference (51 Tools)

### 1. Connection & Direct Execution
- **`roblox_status`**: Get connected client info (player name, UserId, Place ID, Place Name, Executor type, FPS, Ping).
- **`roblox_execute(script: str)`**: Execute arbitrary Luau code directly inside the player's Roblox environment. Returns logs, execution time, and serialized return value.

---

### 2. Cobalt Remote Spy & Network Interceptor
| MCP Tool | Description |
| :--- | :--- |
| **`dex_start_remote_listener(block_ignored)`** | Starts / resumes two-way network interception on the client. |
| **`dex_stop_remote_listener()`** | Pauses active network interception. |
| **`dex_get_remote_logs(remote_name, class_name, direction, max_logs, search_query)`** | Fetches structured network logs with caller script, line, closure type, and serialized arguments. |
| **`dex_clear_remote_logs()`** | Clears the in-memory Remote Spy call history buffer. |
| **`dex_generate_remote_code(log_index, code_type)`** | Generates executable Luau reproduction scripts (`call`) or metamethod hook templates (`hook`). |
| **`dex_block_remote(path, blocked)`** / **`dex_unblock_remote(path)`** | Blocks or unblocks specific remotes from sending traffic across the network. |
| **`dex_ignore_remote(path, ignored)`** / **`dex_unignore_remote(path)`** | Ignores or unignores specific remotes from being logged. |
| **`dex_replay_remote(log_index)`** | Replays / re-fires an intercepted remote call using its recorded arguments. |
| **`dex_bypass_anticheat()`** | Scans for and bypasses active in-game client anticheats (e.g. Adonis). |
| **`dex_list_remotes(parent_path, max_results)`** | Finds all `RemoteEvent`, `RemoteFunction`, and `UnreliableRemoteEvent` instances. |
| **`dex_fire_remote(path, args, is_invoke)`** | Fires or invokes server-side remotes with custom arguments. |

---

### 3. Reading & Decompiling Scripts
| MCP Tool | Description | Target Types |
| :--- | :--- | :--- |
| **`dex_list_scripts(parent_path, script_type, max_results)`** | List all scripts under a path. Filter by `LocalScript`, `ModuleScript`, `Script`, or `all`. | All Scripts |
| **`dex_decompile_script(script_path)`** | **Decompiles and retrieves complete Luau source code** using the executor decompiler or `.Source` reflection. | `LocalScript`, `ModuleScript` |
| **`dex_require_module(path)`** | Requires a `ModuleScript` in real-time and inspects its returned dictionary, functions, and constants. | `ModuleScript` |
| **`dex_get_running_scripts(max_results)`** | Fetches all active executing scripts in the Lua VM using `getrunningscripts()`. | Lua VM Threads |
| **`dex_get_loaded_modules(max_results)`** | Lists all loaded `ModuleScript` instances cached in memory via `getloadedmodules()`. | Loaded Modules |

---

### 4. Explorer & Hierarchy Manipulation
- **`dex_get_hierarchy(path, max_depth, max_children)`**: Inspect children, class names, and child counts (similar to Dex Explorer tree).
- **`dex_find_parts(name_pattern, class_name, search_root)`**: Fast search for instances using name patterns and class filters.
- **`dex_get_part_location(part_path)`**: Retrieve 3D `Position`, `Orientation`, `CFrame`, `Size`, `Mass`, and collision flags.
- **`dex_get_instance_path(target_name, search_root)`**: Discover full hierarchical path (e.g. `Workspace.Map.Nests.Egg_01`).
- **`dex_clone_instance(path, new_parent)`**: Clone any instance to a target container.
- **`dex_rename_instance(path, new_name)`**: Rename an instance.
- **`dex_reparent_instance(path, new_parent)`**: Reparent an instance across hierarchy.
- **`dex_clear_children(path, class_filter)`**: Clear child objects.
- **`dex_get_nil_instances(class_filter)`**: Access instances stored in `nil` parent (detached memory).

---

### 5. Properties, Attributes & Tags
- **`dex_get_properties(path, property_names)`**: Query properties with complete Roblox type serialization.
- **`dex_set_properties(path, properties)`**: Update multiple properties dynamically (`Transparency`, `CanCollide`, `Anchored`, `Color`, etc.).
- **`dex_get_attributes(path)`**: Read all custom attributes defined on an instance.
- **`dex_set_attribute(path, attribute_name, value)`**: Set or create custom attributes.
- **`dex_add_tag(path, tag)`** / **`dex_remove_tag(path, tag)`**: Modify `CollectionService` tags.
- **`dex_get_tagged_instances(tag)`**: Find all instances with a specific `CollectionService` tag.

---

### 6. Interactive Actions & Physics
- **`dex_fire_click_detector(path, distance)`**: Trigger a `ClickDetector`.
- **`dex_fire_proximity_prompt(path)`**: Instantly trigger a `ProximityPrompt` without waiting for hold duration.
- **`dex_fire_touch_interest(part1, part2)`**: Simulate physical touch between two parts (using `firetouchinterest`).
- **`dex_teleport_player(target, offset_y)`**: Safely teleport the player to any Part, Model, Player, or Vector3 coordinates.
- **`dex_get_players(include_backpack)`**: List all players in the server, their team, health, position, and inventory.
- **`dex_highlight_instance(path, fill_color, outline_color, duration)`**: Render an in-game 3D bounding highlight box.
- **`dex_get_game_info()`**: Fetch Place ID, Universe ID, Game Name, Creator, and Server Job ID.
- **`dex_save_instance(path, options)`**: Save instance hierarchy to file using `saveinstance()`.

---

### 7. Console & Diagnostics
- **`dex_get_console_logs(max_logs, message_type)`**: Retrieve live client/server console output captured via `LogService.MessageOut`.
- **`dex_clear_console_logs()`**: Clear captured console buffer.
- **`dex_get_performance_stats()`**: Read client FPS, Ping, Memory usage, Physics step time, and Draw calls.

---

## ⚡ Direct HTTP Execution API

```bash
# Execute Luau script directly
curl -X POST http://127.0.0.1:8765/execute \
  -H "Content-Type: application/json" \
  -d '{"script": "return game:GetService(\"Players\").LocalPlayer.Name"}'
```

---

## 📄 License & Credits
Built for Roblox Dex Protocol & MCP tooling. Inspired by Dark Dex V3 / Dex++ by Moon & Dex Developers, and Cobalt by notpoiu.
