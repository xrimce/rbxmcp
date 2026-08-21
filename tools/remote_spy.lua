local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local LogService = game:GetService("LogService")
local CoreGui = nil
pcall(function() CoreGui = game:GetService("CoreGui") end)

local LocalPlayer = Players.LocalPlayer
local guiParent = CoreGui or LocalPlayer:WaitForChild("PlayerGui")

-- Global Remote Event Logger table
if getgenv then
    getgenv()._MCP_RemoteLogs = getgenv()._MCP_RemoteLogs or {}
    getgenv()._MCP_RemoteListeners = getgenv()._MCP_RemoteListeners or {}
    
    -- Disconnect previous listeners if running
    for _, conn in ipairs(getgenv()._MCP_RemoteListeners) do
        pcall(function() conn:Disconnect() end)
    end
    getgenv()._MCP_RemoteListeners = {}
end

local remoteLogs = (getgenv and getgenv()._MCP_RemoteLogs) or {}
local MAX_LOGS = 200

local function serializeArg(arg)
    local t = typeof(arg)
    if t == "string" then
        return '"' .. arg .. '"'
    elseif t == "number" or t == "boolean" then
        return tostring(arg)
    elseif t == "Vector3" then
        return string.format("Vector3.new(%.1f, %.1f, %.1f)", arg.X, arg.Y, arg.Z)
    elseif t == "CFrame" then
        return string.format("CFrame.new(%.1f, %.1f, %.1f)", arg.Position.X, arg.Position.Y, arg.Position.Z)
    elseif t == "Instance" then
        return arg:GetFullName()
    elseif t == "table" then
        local parts = {}
        for k, v in pairs(arg) do
            if #parts < 8 then
                table.insert(parts, tostring(k) .. "=" .. serializeArg(v))
            end
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    else
        return tostring(arg)
    end
end

local function logEvent(remoteName, remotePath, direction, args)
    local formattedArgs = {}
    for i, a in ipairs(args) do
        table.insert(formattedArgs, serializeArg(a))
    end
    local argString = table.concat(formattedArgs, ", ")

    local entry = {
        timestamp = os.date("%X"),
        name = remoteName,
        path = remotePath,
        direction = direction,
        argCount = #args,
        argString = argString
    }

    table.insert(remoteLogs, entry)
    if #remoteLogs > MAX_LOGS then
        table.remove(remoteLogs, 1)
    end

    print(string.format("[REMOTE %s] %s | Args: %s", direction, remoteName, argString))
end

-- 1. Hook all existing RemoteEvents (OnClientEvent)
local hookedCount = 0
for _, inst in ipairs(game:GetDescendants()) do
    if inst:IsA("RemoteEvent") then
        local ok, conn = pcall(function()
            return inst.OnClientEvent:Connect(function(...)
                local args = {...}
                logEvent(inst.Name, inst:GetFullName(), "SERVER -> CLIENT", args)
            end)
        end)
        if ok and conn then
            hookedCount = hookedCount + 1
            if getgenv then
                table.insert(getgenv()._MCP_RemoteListeners, conn)
            end
        end
    end
end

-- 2. Hook newly added remotes dynamically
local descConn = game.DescendantAdded:Connect(function(inst)
    if inst:IsA("RemoteEvent") then
        pcall(function()
            local conn = inst.OnClientEvent:Connect(function(...)
                local args = {...}
                logEvent(inst.Name, inst:GetFullName(), "SERVER -> CLIENT", args)
            end)
            if getgenv then
                table.insert(getgenv()._MCP_RemoteListeners, conn)
            end
        end)
    end
end)
if getgenv then table.insert(getgenv()._MCP_RemoteListeners, descConn) end

-- 3. Hook __namecall if executor supports hookmetamethod to catch CLIENT -> SERVER FireServer / InvokeServer
local hookSuccess = false
if hookmetamethod and getrawmetatable then
    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
        local method = getnamecallmethod()
        local args = {...}
        
        if (method == "FireServer" or method == "fireServer") and typeof(self) == "Instance" and self:IsA("RemoteEvent") then
            logEvent(self.Name, self:GetFullName(), "CLIENT -> SERVER (FireServer)", args)
        elseif (method == "InvokeServer" or method == "invokeServer") and typeof(self) == "Instance" and self:IsA("RemoteFunction") then
            logEvent(self.Name, self:GetFullName(), "CLIENT -> SERVER (InvokeServer)", args)
        end
        
        return oldNamecall(self, ...)
    end)
    hookSuccess = true
end

-- 4. Create floating Mini-HUD to show active listener status
pcall(function()
    if guiParent:FindFirstChild("RBXMCP_RemoteSpy_HUD") then
        guiParent.RBXMCP_RemoteSpy_HUD:Destroy()
    end
end)

local hud = Instance.new("ScreenGui")
hud.Name = "RBXMCP_RemoteSpy_HUD"
hud.ResetOnSpawn = false
pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(hud) end
end)
hud.Parent = guiParent

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 260, 0, 48)
frame.Position = UDim2.new(1, -270, 0, 65)
frame.BackgroundColor3 = Color3.fromRGB(15, 20, 30)
frame.BorderSizePixel = 0
frame.Parent = hud

local c = Instance.new("UICorner")
c.CornerRadius = UDim.new(0, 8)
c.Parent = frame

local s = Instance.new("UIStroke")
s.Color = Color3.fromRGB(0, 200, 255)
s.Thickness = 1.5
s.Parent = frame

local label = Instance.new("TextLabel")
label.Text = string.format("📡 Listening to %d Remotes\n%s", hookedCount, hookSuccess and "✅ Full Two-Way Spy Active" or "✅ Server->Client Listener Active")
label.Font = Enum.Font.GothamBold
label.TextSize = 11.5
label.TextColor3 = Color3.fromRGB(0, 230, 255)
label.Size = UDim2.new(1, 0, 1, 0)
label.BackgroundTransparency = 1
label.Parent = frame

return {
    status = "Remote Event Listener Active",
    hookedRemotesCount = hookedCount,
    twoWaySpyActive = hookSuccess
}
