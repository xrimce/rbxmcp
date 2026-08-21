--[[
    ===================================================================
    ⚡ ROBLOX DEX MCP STUDIO BRIDGE
    For running inside Roblox Studio (Command Bar or Plugin).
    Requires HttpService.HttpEnabled = true in Game Settings.
    ===================================================================
]]

local BRIDGE_HOST = "127.0.0.1"
local BRIDGE_PORT = 8765
local HTTP_BASE = string.format("http://%s:%d", BRIDGE_HOST, BRIDGE_PORT)

local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local clientId = "studio_" .. HttpService:GenerateGUID(false):sub(1, 8)
print("[RBXMCP Studio] Starting polling loop on " .. HTTP_BASE .. " (ID: " .. clientId .. ")")

local function collectStudioInfo()
    return {
        player_name = "StudioUser",
        user_id = 0,
        place_id = game.PlaceId,
        place_name = "Roblox Studio Place",
        job_id = "studio_local",
        executor_name = "Roblox Studio",
        fps = 60,
        ping = 0
    }
end

task.spawn(function()
    while true do
        local pollPayload = {
            client_id = clientId,
            info = collectStudioInfo()
        }

        local ok, res = pcall(function()
            return HttpService:RequestAsync({
                Url = HTTP_BASE .. "/poll",
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = HttpService:JSONEncode(pollPayload)
            })
        end)

        if ok and res and res.StatusCode == 200 then
            local data = HttpService:JSONDecode(res.Body)
            if data.has_command and data.command then
                local cmd = data.command
                print("[RBXMCP Studio] Executing action: " .. tostring(cmd.action))
                
                -- Simple executor in Studio
                local reply = { id = cmd.id }
                if cmd.action == "execute" then
                    local fn, err = loadstring(cmd.params.code or "")
                    if not fn then
                        reply.error = "Compile error: " .. tostring(err)
                    else
                        local runOk, runRes = pcall(fn)
                        if not runOk then
                            reply.error = tostring(runRes)
                        else
                            reply.result = { status = "Success", returnValue = tostring(runRes) }
                        end
                    end
                else
                    reply.result = { status = "Studio command acknowledged" }
                end

                pcall(function()
                    HttpService:RequestAsync({
                        Url = HTTP_BASE .. "/response",
                        Method = "POST",
                        Headers = { ["Content-Type"] = "application/json" },
                        Body = HttpService:JSONEncode(reply)
                    })
                end)
            end
        else
            task.wait(2)
        end
        task.wait(0.2)
    end
end)
