--[[
    ===================================================================
    ⚡ COBALT++ ADVANCED REMOTE SPY & NETWORK INTERCEPTOR (RBX MCP)
    Full Two-Way RemoteEvent, RemoteFunction, BindableEvent, BindableFunction
    Interception, Caller Analysis, Luau Code Generation & Interactive GUI.
    ===================================================================
]]

local cloneref = cloneref or function(x) return x end
local HttpService = cloneref(game:GetService("HttpService"))
local Players = cloneref(game:GetService("Players"))
local RunService = cloneref(game:GetService("RunService"))
local TweenService = cloneref(game:GetService("TweenService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local TextService = cloneref(game:GetService("TextService"))
local StarterGui = cloneref(game:GetService("StarterGui"))
local CoreGui = nil
pcall(function() CoreGui = cloneref(game:GetService("CoreGui")) end)

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local guiParent = CoreGui or LocalPlayer:WaitForChild("PlayerGui")
local get_executor = identifyexecutor or getexecutorname or function() return "Unknown Executor" end
local ExecutorName = get_executor()

-- =====================================================================
-- 1. ADONIS ANTICHEAT BYPASS
-- =====================================================================
local AnticheatBypass = { Disabled = false, Name = "N/A" }
pcall(function()
    if getreg and getgc and isfunctionhooked then
        local adonisThreads = {}
        for _, thread in ipairs(getreg()) do
            if typeof(thread) == "thread" then
                local src = debug.info(thread, 1, "s")
                if src and (src:match(".Core.Anti") or src:match(".Plugins.Anti_Cheat")) then
                    table.insert(adonisThreads, thread)
                end
            end
        end

        if #adonisThreads > 0 then
            for _, th in ipairs(adonisThreads) do
                pcall(coroutine.close, th)
            end

            local adonisTables = {}
            for _, tbl in ipairs(getgc(true)) do
                if typeof(tbl) == "table" then
                    if typeof(rawget(tbl, "Detected")) == "function" and rawget(tbl, "RLocked") then
                        table.insert(adonisTables, tbl)
                    end
                end
            end

            for _, adonis in ipairs(adonisTables) do
                for _, fn in pairs(adonis) do
                    if typeof(fn) == "function" and not isfunctionhooked(fn) and hookfunction then
                        pcall(function()
                            hookfunction(fn, function(...)
                                coroutine.yield(coroutine.running())
                                return task.wait(9e9)
                            end)
                        end)
                    end
                end
            end
            AnticheatBypass.Disabled = true
            AnticheatBypass.Name = "Adonis Anti-Cheat"
        end
    end
end)

-- =====================================================================
-- 2. SERIALIZER & LUA ENCODE (COBALT DEEP SERIALIZATION)
-- =====================================================================
local CleanTable = { ['"'] = '\\"', ["\\"] = "\\\\" }
for i = 0, 31 do CleanTable[string.char(i)] = "\\" .. string.format("%03d", i) end
for i = 127, 255 do CleanTable[string.char(i)] = "\\" .. string.format("%03d", i) end

local function FormatLuaString(str)
    return string.gsub(tostring(str), '["\\\0-\31\127-\255]', CleanTable)
end

local SpecialChars = {
    ['"'] = '\\"', ["\\"] = "\\\\", ["\a"] = "\\a", ["\b"] = "\\b",
    ["\t"] = "\\t", ["\n"] = "\\n", ["\v"] = "\\v", ["\f"] = "\\f", ["\r"] = "\\r"
}
for i = 0, 255 do
    local ch = string.char(i)
    if not SpecialChars[ch] and (i < 32 or i > 126) then
        SpecialChars[ch] = string.format("\\x%02X", i)
    end
end

local function SerializeString(str)
    return '"' .. string.gsub(str, '[%z\\"\1-\31\127-\255]', SpecialChars) .. '"'
end

local LuaKeywords = {
    ["and"] = true, ["break"] = true, ["do"] = true, ["else"] = true, ["elseif"] = true,
    ["end"] = true, ["false"] = true, ["for"] = true, ["function"] = true, ["if"] = true,
    ["in"] = true, ["local"] = true, ["nil"] = true, ["not"] = true, ["or"] = true,
    ["repeat"] = true, ["return"] = true, ["then"] = true, ["true"] = true, ["until"] = true,
    ["while"] = true, ["continue"] = true
}

local function LuaEncode(inputVal, options)
    options = options or {}
    local prettify = options.Prettify == true
    local indentCount = options.IndentCount or (prettify and 4 or 0)
    local stackLevel = options._StackLevel or 1
    local visited = options._VisitedTables or {}
    local isArray = options.IsArray == true

    local indentBase = string.rep(" ", indentCount)
    local currentIndent = prettify and string.rep(" ", indentCount * stackLevel) or ""
    local prevIndent = prettify and string.rep(" ", indentCount * (stackLevel - 1)) or ""
    local newline = prettify and "\n" or ""
    local valSep = prettify and ", " or ","
    local eqSep = prettify and " = " or "="

    local t = typeof(inputVal)
    if t == "number" then
        if inputVal == 1/0 then return "math.huge"
        elseif inputVal == -1/0 then return "-math.huge"
        elseif inputVal ~= inputVal then return '0/0'
        elseif inputVal == math.pi then return "math.pi"
        else return string.format("%.14g", inputVal) end
    elseif t == "string" then
        return SerializeString(inputVal)
    elseif t == "boolean" then
        return inputVal and "true" or "false"
    elseif t == "nil" then
        return "nil"
    elseif t == "Vector3" then
        return string.format("Vector3.new(%.14g, %.14g, %.14g)", inputVal.X, inputVal.Y, inputVal.Z)
    elseif t == "Vector2" then
        return string.format("Vector2.new(%.14g, %.14g)", inputVal.X, inputVal.Y)
    elseif t == "CFrame" then
        local c = { inputVal:components() }
        local parts = {}
        for _, n in ipairs(c) do table.insert(parts, string.format("%.14g", n)) end
        return "CFrame.new(" .. table.concat(parts, valSep) .. ")"
    elseif t == "Color3" then
        return string.format("Color3.new(%.14g, %.14g, %.14g)", inputVal.R, inputVal.G, inputVal.B)
    elseif t == "BrickColor" then
        return string.format("BrickColor.new(%s)", SerializeString(inputVal.Name))
    elseif t == "UDim2" then
        return string.format("UDim2.new(%.14g, %d, %.14g, %d)", inputVal.X.Scale, inputVal.X.Offset, inputVal.Y.Scale, inputVal.Y.Offset)
    elseif t == "UDim" then
        return string.format("UDim.new(%.14g, %d)", inputVal.Scale, inputVal.Offset)
    elseif t == "NumberRange" then
        return string.format("NumberRange.new(%.14g, %.14g)", inputVal.Min, inputVal.Max)
    elseif t == "EnumItem" then
        return string.format("Enum.%s.%s", tostring(inputVal.EnumType), inputVal.Name)
    elseif t == "DateTime" then
        return string.format("DateTime.fromUnixTimestamp(%d)", inputVal.UnixTimestamp)
    elseif t == "Font" then
        return string.format("Font.new(%s, Enum.FontWeight.%s, Enum.FontStyle.%s)", SerializeString(inputVal.Family), inputVal.Weight.Name, inputVal.Style.Name)
    elseif t == "Instance" then
        local path = "game"
        pcall(function()
            local chain = {}
            local curr = inputVal
            while curr and curr ~= game do
                table.insert(chain, 1, curr.Name)
                curr = curr.Parent
            end
            for i, seg in ipairs(chain) do
                if i == 1 then
                    path = string.format("game:GetService(%s)", SerializeString(seg))
                else
                    if seg:match("^[%a_][%w_]*$") and not LuaKeywords[seg] then
                        path = path .. "." .. seg
                    else
                        path = string.format("%s[%s]", path, SerializeString(seg))
                    end
                end
            end
        end)
        return path
    elseif t == "table" then
        if visited[inputVal] then return "{--[[Cyclic Reference]]}" end
        visited[inputVal] = true

        local entries = {}
        local isConsecutiveArray = true
        local maxIdx = 0
        for k, _ in pairs(inputVal) do
            if type(k) == "number" and k > 0 and math.floor(k) == k then
                if k > maxIdx then maxIdx = k end
            else
                isConsecutiveArray = false
            end
        end
        if isConsecutiveArray and maxIdx == #inputVal and maxIdx > 0 then
            for i = 1, maxIdx do
                local valStr = LuaEncode(inputVal[i], {
                    Prettify = prettify, IndentCount = indentCount,
                    _StackLevel = stackLevel + 1, _VisitedTables = visited
                })
                table.insert(entries, currentIndent .. valStr)
            end
        else
            for k, v in pairs(inputVal) do
                local keyStr
                if type(k) == "string" and k:match("^[A-Za-z_][A-Za-z0-9_]*$") and not LuaKeywords[k] then
                    keyStr = k
                else
                    keyStr = "[" .. LuaEncode(k, { Prettify = false, _VisitedTables = visited }) .. "]"
                end
                local valStr = LuaEncode(v, {
                    Prettify = prettify, IndentCount = indentCount,
                    _StackLevel = stackLevel + 1, _VisitedTables = visited
                })
                table.insert(entries, currentIndent .. keyStr .. eqSep .. valStr)
            end
        end

        visited[inputVal] = nil

        if #entries == 0 then return "{}" end
        if prettify then
            return "{\n" .. table.concat(entries, ",\n") .. "\n" .. prevIndent .. "}"
        else
            return "{" .. table.concat(entries, ",") .. "}"
        end
    elseif t == "function" then
        local name = debug.info(inputVal, "n")
        return string.format("function() --[[ %s ]] end", (name and name ~= "") and name or "Anonymous")
    else
        return tostring(inputVal)
    end
end

-- =====================================================================
-- 3. CODE GENERATOR (COBALT CODEGEN)
-- =====================================================================
local CodeGen = {}

function CodeGen.GetFullPath(inst)
    if not inst or typeof(inst) ~= "Instance" then return "nil" end
    if inst == game then return "game" end
    if inst == workspace then return "workspace" end

    local chain = {}
    local curr = inst
    while curr and curr ~= game do
        table.insert(chain, 1, curr.Name)
        curr = curr.Parent
    end

    local path = "game"
    for i, seg in ipairs(chain) do
        if i == 1 then
            path = string.format("game:GetService(%s)", SerializeString(seg))
        else
            if seg:match("^[%a_][%w_]*$") and not LuaKeywords[seg] then
                path = path .. "." .. seg
            else
                path = string.format("%s[%s]", path, SerializeString(seg))
            end
        end
    end
    return path
end

function CodeGen.BuildCallCode(entry)
    local fullPath = entry.path or CodeGen.GetFullPath(entry.instance)
    local argsFormatted = {}
    for i, arg in ipairs(entry.rawArgs or {}) do
        table.insert(argsFormatted, LuaEncode(arg, { Prettify = true }))
    end
    local argsStr = table.concat(argsFormatted, ", ")

    local header = "-- Generated by Cobalt Remote Spy (RBX MCP)\n"
    local pathDecl = string.format("local Remote = %s\n", fullPath)

    if entry.direction == "CLIENT -> SERVER" or entry.type == "Outgoing" then
        if entry.className == "RemoteFunction" or entry.method == "InvokeServer" then
            return string.format("%s%slocal result = Remote:InvokeServer(%s)\nprint(\"Result:\", result)\n", header, pathDecl, argsStr)
        elseif entry.className == "BindableFunction" or entry.method == "Invoke" then
            return string.format("%s%slocal result = Remote:Invoke(%s)\nprint(\"Result:\", result)\n", header, pathDecl, argsStr)
        elseif entry.className == "BindableEvent" or entry.method == "Fire" then
            return string.format("%s%sRemote:Fire(%s)\n", header, pathDecl, argsStr)
        else
            return string.format("%s%sRemote:FireServer(%s)\n", header, pathDecl, argsStr)
        end
    else
        -- Incoming simulation
        if entry.className == "RemoteFunction" then
            return string.format("%s%slocal callback = getcallbackvalue(Remote, \"OnClientInvoke\")\nif callback then\n    callback(%s)\nend\n", header, pathDecl, argsStr)
        elseif entry.className == "BindableFunction" then
            return string.format("%s%slocal callback = getcallbackvalue(Remote, \"OnInvoke\")\nif callback then\n    callback(%s)\nend\n", header, pathDecl, argsStr)
        elseif entry.className == "BindableEvent" then
            return string.format("%s%sfiresignal(Remote.Event, %s)\n", header, pathDecl, argsStr)
        else
            return string.format("%s%sfiresignal(Remote.OnClientEvent, %s)\n", header, pathDecl, argsStr)
        end
    end
end

function CodeGen.BuildHookCode(entry)
    local fullPath = entry.path or CodeGen.GetFullPath(entry.instance)
    local header = "-- Hook Template generated by Cobalt Remote Spy (RBX MCP)\n"
    local pathDecl = string.format("local Remote = %s\n", fullPath)

    if entry.className == "RemoteFunction" then
        return string.format([[%s%s
local oldInvoke; oldInvoke = hookmetamethod(game, "__namecall", function(self, ...)
    local method = getnamecallmethod()
    local args = {...}
    if rawequal(self, Remote) and (method == "InvokeServer" or method == "invokeServer") then
        print("[Intercepted InvokeServer]", self:GetFullName(), ...)
        -- Modify args or return custom result here:
        -- return "custom_value"
    end
    return oldInvoke(self, ...)
end)
]], header, pathDecl)
    elseif entry.className == "RemoteEvent" or entry.className == "UnreliableRemoteEvent" then
        return string.format([[%s%s
local oldNamecall; oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
    local method = getnamecallmethod()
    local args = {...}
    if rawequal(self, Remote) and (method == "FireServer" or method == "fireServer") then
        print("[Intercepted FireServer]", self:GetFullName(), ...)
        -- return nil to block
    end
    return oldNamecall(self, ...)
end)
]], header, pathDecl)
    else
        return string.format([[%s%s
print("Hooking %s")
]], header, pathDecl, entry.className or "Instance")
    end
end

-- =====================================================================
-- 4. SPY STATE & GLOBAL REPOSITORIES
-- =====================================================================
local SPY_STATE = {
    Active = true,
    MaxLogs = 500,
    TotalOutgoing = 0,
    TotalIncoming = 0,
    BlockedRemotes = {},  -- [Instance] = true
    IgnoredRemotes = {},  -- [Instance] = true
    Listeners = {},       -- Connections list
    Hooks = {},           -- Hooked functions
    Logs = {}             -- Ordered list of log entries
}

-- Export to global environment for MCP server bridge integration
if getgenv then
    getgenv()._MCP_RemoteSpyEngine = SPY_STATE
    getgenv()._MCP_RemoteLogs = SPY_STATE.Logs
end

local function isBlocked(inst)
    return inst and SPY_STATE.BlockedRemotes[inst] == true
end

local function isIgnored(inst)
    return inst and SPY_STATE.IgnoredRemotes[inst] == true
end

-- =====================================================================
-- 5. CALLER INSPECTION HELPERS
-- =====================================================================
local function getCallingScriptSafe()
    local ok, s = pcall(getcallingscript)
    if ok and typeof(s) == "Instance" then return s end
    for level = 3, 8 do
        local fn, src = debug.info(level, "fs")
        if fn and src and src ~= "[C]" then
            local env = getfenv(fn)
            if env and typeof(env.script) == "Instance" then
                return env.script
            end
        end
    end
    return nil
end

local function inspectCallerInfo()
    local callingScript = getCallingScriptSafe()
    local line = nil
    local source = nil
    local funcName = nil
    local isC = false
    local isExecutor = (checkcaller and checkcaller()) or false

    for level = 3, 8 do
        local fn, src, l, name = debug.info(level, "fsln")
        if fn and src and src ~= "[C]" then
            line = l
            source = src
            funcName = (name and name ~= "") and name or "Anonymous"
            isC = (iscclosure and iscclosure(fn)) or false
            break
        end
    end

    return {
        script = callingScript,
        scriptPath = callingScript and CodeGen.GetFullPath(callingScript) or "Unknown Script",
        line = line or 0,
        source = source or "N/A",
        funcName = funcName or "Main",
        isCClosure = isC,
        isExecutor = isExecutor
    }
end

-- =====================================================================
-- 6. CORE LOGGING DISPATCHER
-- =====================================================================
local OnLogAdded = Instance.new("BindableEvent")

local function recordRemoteCall(inst, className, method, direction, rawArgs, returnVal)
    if isIgnored(inst) then return end

    if direction == "CLIENT -> SERVER" or direction == "Outgoing" then
        SPY_STATE.TotalOutgoing = SPY_STATE.TotalOutgoing + 1
    else
        SPY_STATE.TotalIncoming = SPY_STATE.TotalIncoming + 1
    end

    local caller = inspectCallerInfo()
    local fullPath = CodeGen.GetFullPath(inst)
    local serializedArgsList = {}
    for _, arg in ipairs(rawArgs or {}) do
        table.insert(serializedArgsList, LuaEncode(arg, { Prettify = false }))
    end
    local argSummary = table.concat(serializedArgsList, ", ")
    if #argSummary > 120 then argSummary = argSummary:sub(1, 117) .. "..." end

    local logEntry = {
        id = #SPY_STATE.Logs + 1,
        timestamp = os.date("%H:%M:%S"),
        instance = inst,
        name = inst.Name,
        className = className or inst.ClassName,
        method = method,
        direction = direction,
        path = fullPath,
        rawArgs = rawArgs or {},
        argCount = #(rawArgs or {}),
        argSummary = argSummary,
        returnValue = returnVal,
        caller = caller,
        blocked = isBlocked(inst)
    }

    table.insert(SPY_STATE.Logs, 1, logEntry)
    if #SPY_STATE.Logs > SPY_STATE.MaxLogs then
        table.remove(SPY_STATE.Logs)
    end

    OnLogAdded:Fire(logEntry)
end

-- =====================================================================
-- 7. TWO-WAY HOOKING & INTERCEPTION ENGINE
-- =====================================================================
local function setupInterception()
    -- Disconnect old listeners
    for _, conn in ipairs(SPY_STATE.Listeners) do
        pcall(function() conn:Disconnect() end)
    end
    SPY_STATE.Listeners = {}

    -- A. Hook Incoming RemoteEvents (OnClientEvent)
    local function hookRemoteEvent(inst)
        if not inst:IsA("RemoteEvent") and not inst:IsA("UnreliableRemoteEvent") then return end
        local ok, conn = pcall(function()
            return inst.OnClientEvent:Connect(function(...)
                if not SPY_STATE.Active then return end
                local args = { ... }
                recordRemoteCall(inst, inst.ClassName, "OnClientEvent", "SERVER -> CLIENT", args)
            end)
        end)
        if ok and conn then
            table.insert(SPY_STATE.Listeners, conn)
        end
    end

    -- B. Hook Incoming BindableEvents (Event)
    local function hookBindableEvent(inst)
        if not inst:IsA("BindableEvent") then return end
        local ok, conn = pcall(function()
            return inst.Event:Connect(function(...)
                if not SPY_STATE.Active then return end
                local args = { ... }
                recordRemoteCall(inst, "BindableEvent", "Event", "CLIENT -> CLIENT", args)
            end)
        end)
        if ok and conn then
            table.insert(SPY_STATE.Listeners, conn)
        end
    end

    -- Scan descendants
    for _, inst in ipairs(game:GetDescendants()) do
        if inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
            hookRemoteEvent(inst)
        elseif inst:IsA("BindableEvent") then
            hookBindableEvent(inst)
        end
    end

    -- Watch new descendants
    local addConn = game.DescendantAdded:Connect(function(inst)
        if inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
            hookRemoteEvent(inst)
        elseif inst:IsA("BindableEvent") then
            hookBindableEvent(inst)
        end
    end)
    table.insert(SPY_STATE.Listeners, addConn)

    -- C. Metamethod __namecall Hook (CLIENT -> SERVER)
    if hookmetamethod and getrawmetatable then
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            local args = { ... }

            if SPY_STATE.Active and typeof(self) == "Instance" then
                if (method == "FireServer" or method == "fireServer") and (self:IsA("RemoteEvent") or self:IsA("UnreliableRemoteEvent")) then
                    if isBlocked(self) then return end
                    recordRemoteCall(self, self.ClassName, method, "CLIENT -> SERVER", args)
                elseif (method == "InvokeServer" or method == "invokeServer") and self:IsA("RemoteFunction") then
                    if isBlocked(self) then return end
                    recordRemoteCall(self, "RemoteFunction", method, "CLIENT -> SERVER", args)
                    local res = oldNamecall(self, ...)
                    recordRemoteCall(self, "RemoteFunction", "InvokeServer [Return]", "SERVER -> CLIENT", { res })
                    return res
                elseif (method == "Fire" or method == "fire") and self:IsA("BindableEvent") then
                    if isBlocked(self) then return end
                    recordRemoteCall(self, "BindableEvent", method, "CLIENT -> CLIENT", args)
                elseif (method == "Invoke" or method == "invoke") and self:IsA("BindableFunction") then
                    if isBlocked(self) then return end
                    recordRemoteCall(self, "BindableFunction", method, "CLIENT -> CLIENT", args)
                end
            end

            return oldNamecall(self, ...)
        end)
    end

    -- D. Function Hooks (Direct .FireServer / .InvokeServer indexing)
    if hookfunction then
        pcall(function()
            local rf = Instance.new("RemoteFunction")
            local re = Instance.new("RemoteEvent")

            local oldFireServer; oldFireServer = hookfunction(re.FireServer, function(self, ...)
                if SPY_STATE.Active and typeof(self) == "Instance" and isBlocked(self) then return end
                if SPY_STATE.Active and typeof(self) == "Instance" and (self:IsA("RemoteEvent") or self:IsA("UnreliableRemoteEvent")) then
                    recordRemoteCall(self, self.ClassName, "FireServer", "CLIENT -> SERVER", { ... })
                end
                return oldFireServer(self, ...)
            end)

            local oldInvokeServer; oldInvokeServer = hookfunction(rf.InvokeServer, function(self, ...)
                if SPY_STATE.Active and typeof(self) == "Instance" and isBlocked(self) then return end
                if SPY_STATE.Active and typeof(self) == "Instance" and self:IsA("RemoteFunction") then
                    recordRemoteCall(self, "RemoteFunction", "InvokeServer", "CLIENT -> SERVER", { ... })
                end
                return oldInvokeServer(self, ...)
            end)

            rf:Destroy()
            re:Destroy()
        end)
    end
end

setupInterception()

-- =====================================================================
-- 8. MODERN INTERACTIVE GUI (COBALT THEME)
-- =====================================================================
pcall(function()
    if guiParent:FindFirstChild("RBXMCP_Cobalt_RemoteSpy") then
        guiParent.RBXMCP_Cobalt_RemoteSpy:Destroy()
    end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RBXMCP_Cobalt_RemoteSpy"
screenGui.ResetOnSpawn = false
pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(screenGui) end
end)
screenGui.Parent = guiParent

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.new(0, 680, 0, 460)
mainFrame.Position = UDim2.new(0.5, -340, 0.5, -230)
mainFrame.BackgroundColor3 = Color3.fromRGB(15, 18, 26)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = mainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(35, 45, 65)
mainStroke.Thickness = 1.5
mainStroke.Parent = mainFrame

-- Title Bar
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 38)
topBar.BackgroundColor3 = Color3.fromRGB(22, 28, 40)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 10)
topCorner.Parent = topBar

local title = Instance.new("TextLabel")
title.Text = "⚡ Cobalt Remote Spy & Interceptor"
title.Font = Enum.Font.GothamBold
title.TextSize = 13.5
title.TextColor3 = Color3.fromRGB(0, 225, 255)
title.Position = UDim2.new(0, 14, 0, 0)
title.Size = UDim2.new(0, 280, 1, 0)
title.BackgroundTransparency = 1
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = topBar

local statsBadge = Instance.new("TextLabel")
statsBadge.Text = string.format("🟢 Out: 0 | In: 0 | %s", ExecutorName)
statsBadge.Font = Enum.Font.GothamMedium
statsBadge.TextSize = 11
statsBadge.TextColor3 = Color3.fromRGB(140, 165, 195)
statsBadge.Position = UDim2.new(0, 300, 0, 0)
statsBadge.Size = UDim2.new(0, 260, 1, 0)
statsBadge.BackgroundTransparency = 1
statsBadge.TextXAlignment = Enum.TextXAlignment.Left
statsBadge.Parent = topBar

local closeBtn = Instance.new("TextButton")
closeBtn.Text = "✕"
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 14
closeBtn.TextColor3 = Color3.fromRGB(255, 95, 95)
closeBtn.Position = UDim2.new(1, -36, 0, 6)
closeBtn.Size = UDim2.new(0, 26, 0, 26)
closeBtn.BackgroundColor3 = Color3.fromRGB(35, 25, 35)
closeBtn.BorderSizePixel = 0
closeBtn.Parent = topBar

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn
closeBtn.MouseButton1Click:Connect(function()
    screenGui.Enabled = not screenGui.Enabled
end)

-- Controls Bar (Search & Filter)
local controlsBar = Instance.new("Frame")
controlsBar.Name = "ControlsBar"
controlsBar.Size = UDim2.new(1, -24, 0, 32)
controlsBar.Position = UDim2.new(0, 12, 0, 46)
controlsBar.BackgroundColor3 = Color3.fromRGB(20, 25, 36)
controlsBar.BorderSizePixel = 0
controlsBar.Parent = mainFrame

local ctrlCorner = Instance.new("UICorner")
ctrlCorner.CornerRadius = UDim.new(0, 6)
ctrlCorner.Parent = controlsBar

local searchBox = Instance.new("TextBox")
searchBox.PlaceholderText = "🔍 Search remotes, paths, methods..."
searchBox.Text = ""
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 12
searchBox.TextColor3 = Color3.fromRGB(230, 235, 245)
searchBox.PlaceholderColor3 = Color3.fromRGB(110, 125, 150)
searchBox.Position = UDim2.new(0, 10, 0, 0)
searchBox.Size = UDim2.new(0, 220, 1, 0)
searchBox.BackgroundTransparency = 1
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.ClearTextOnFocus = false
searchBox.Parent = controlsBar

local filterDirection = "ALL" -- ALL, OUTGOING, INCOMING

local function createFilterBtn(text, posX, dirKey)
    local btn = Instance.new("TextButton")
    btn.Text = text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10.5
    btn.TextColor3 = Color3.fromRGB(180, 195, 220)
    btn.BackgroundColor3 = Color3.fromRGB(30, 38, 54)
    btn.BorderSizePixel = 0
    btn.Position = UDim2.new(0, posX, 0, 4)
    btn.Size = UDim2.new(0, 68, 0, 24)
    btn.Parent = controlsBar

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 5)
    c.Parent = btn
    return btn
end

local btnAll = createFilterBtn("ALL", 240, "ALL")
local btnOut = createFilterBtn("OUTGOING", 314, "OUTGOING")
local btnIn = createFilterBtn("INCOMING", 388, "INCOMING")

local clearBtn = createFilterBtn("🗑️ Clear", 466, "")
local pauseBtn = createFilterBtn("⏸️ Pause", 540, "")

clearBtn.MouseButton1Click:Connect(function()
    SPY_STATE.Logs = {}
    if getgenv then getgenv()._MCP_RemoteLogs = SPY_STATE.Logs end
    SPY_STATE.TotalOutgoing = 0
    SPY_STATE.TotalIncoming = 0
    statsBadge.Text = string.format("🟢 Out: 0 | In: 0 | %s", ExecutorName)
    OnLogAdded:Fire(nil)
end)

pauseBtn.MouseButton1Click:Connect(function()
    SPY_STATE.Active = not SPY_STATE.Active
    if SPY_STATE.Active then
        pauseBtn.Text = "⏸️ Pause"
        pauseBtn.TextColor3 = Color3.fromRGB(180, 195, 220)
    else
        pauseBtn.Text = "▶️ Resume"
        pauseBtn.TextColor3 = Color3.fromRGB(255, 180, 50)
    end
end)

-- Main Content Layout (Split Left: List, Right: Details)
local contentFrame = Instance.new("Frame")
contentFrame.Size = UDim2.new(1, -24, 1, -90)
contentFrame.Position = UDim2.new(0, 12, 0, 84)
contentFrame.BackgroundTransparency = 1
contentFrame.Parent = mainFrame

local listScroll = Instance.new("ScrollingFrame")
listScroll.Size = UDim2.new(0, 280, 1, 0)
listScroll.Position = UDim2.new(0, 0, 0, 0)
listScroll.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
listScroll.BorderSizePixel = 0
listScroll.ScrollBarThickness = 5
listScroll.ScrollBarImageColor3 = Color3.fromRGB(50, 65, 90)
listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
listScroll.Parent = contentFrame

local listCorner = Instance.new("UICorner")
listCorner.CornerRadius = UDim.new(0, 8)
listCorner.Parent = listScroll

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 4)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = listScroll

local listPadding = Instance.new("UIPadding")
listPadding.PaddingTop = UDim.new(0, 4)
listPadding.PaddingBottom = UDim.new(0, 4)
listPadding.PaddingLeft = UDim.new(0, 4)
listPadding.PaddingRight = UDim.new(0, 4)
listPadding.Parent = listScroll

-- Right Pane: Details & Inspector
local detailFrame = Instance.new("Frame")
detailFrame.Size = UDim2.new(1, -290, 1, 0)
detailFrame.Position = UDim2.new(0, 290, 0, 0)
detailFrame.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
detailFrame.BorderSizePixel = 0
detailFrame.Parent = contentFrame

local detailCorner = Instance.new("UICorner")
detailCorner.CornerRadius = UDim.new(0, 8)
detailCorner.Parent = detailFrame

local detailScroll = Instance.new("ScrollingFrame")
detailScroll.Size = UDim2.new(1, -12, 1, -44)
detailScroll.Position = UDim2.new(0, 6, 0, 6)
detailScroll.BackgroundTransparency = 1
detailScroll.BorderSizePixel = 0
detailScroll.ScrollBarThickness = 4
detailScroll.ScrollBarImageColor3 = Color3.fromRGB(50, 65, 90)
detailScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
detailScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
detailScroll.Parent = detailFrame

local detailText = Instance.new("TextLabel")
detailText.Text = "👈 Select a remote event to view details, inspect caller arguments, generate code, or block/replay."
detailText.Font = Enum.Font.Code
detailText.TextSize = 11.5
detailText.TextColor3 = Color3.fromRGB(200, 215, 235)
detailText.Size = UDim2.new(1, -10, 0, 0)
detailText.AutomaticSize = Enum.AutomaticSize.Y
detailText.BackgroundTransparency = 1
detailText.TextXAlignment = Enum.TextXAlignment.Left
detailText.TextYAlignment = Enum.TextYAlignment.Top
detailText.TextWrapped = true
detailText.RichText = true
detailText.Parent = detailScroll

-- Action Buttons at bottom of Inspector
local actionRow = Instance.new("Frame")
actionRow.Size = UDim2.new(1, -12, 0, 30)
actionRow.Position = UDim2.new(0, 6, 1, -34)
actionRow.BackgroundTransparency = 1
actionRow.Parent = detailFrame

local function createActionBtn(text, posX, width, color)
    local btn = Instance.new("TextButton")
    btn.Text = text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10.5
    btn.TextColor3 = Color3.fromRGB(240, 245, 255)
    btn.BackgroundColor3 = color or Color3.fromRGB(30, 42, 62)
    btn.BorderSizePixel = 0
    btn.Position = UDim2.new(0, posX, 0, 0)
    btn.Size = UDim2.new(0, width, 1, 0)
    btn.Parent = actionRow

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 5)
    c.Parent = btn
    return btn
end

local btnCopyCall = createActionBtn("📋 Copy Call", 0, 80, Color3.fromRGB(0, 140, 220))
local btnCopyHook = createActionBtn("🪝 Copy Hook", 86, 80, Color3.fromRGB(80, 60, 160))
local btnReplay = createActionBtn("🔄 Replay", 172, 70, Color3.fromRGB(40, 140, 80))
local btnBlock = createActionBtn("🚫 Block", 248, 62, Color3.fromRGB(180, 50, 50))
local btnIgnore = createActionBtn("👁️ Ignore", 316, 62, Color3.fromRGB(80, 80, 90))

local selectedEntry = nil

local function updateInspector(entry)
    selectedEntry = entry
    if not entry then
        detailText.Text = "👈 Select a remote event to view details, inspect caller arguments, generate code, or block/replay."
        return
    end

    local codeCall = CodeGen.BuildCallCode(entry)
    local codeHook = CodeGen.BuildHookCode(entry)

    local blockedStr = isBlocked(entry.instance) and "<font color='#FF5252'>[BLOCKED]</font>" or "<font color='#00E676'>[ACTIVE]</font>"
    local ignoredStr = isIgnored(entry.instance) and "<font color='#FFA726'>[IGNORED]</font>" or ""

    local details = string.format([[
<b><font color="#00E5FF">%s</font></b> (%s) %s %s
<b>Path:</b> %s
<b>Direction:</b> %s
<b>Timestamp:</b> %s | <b>Method:</b> %s
--------------------------------------------------
<b>[CALLER INFORMATION]</b>
<b>Script:</b> %s
<b>Source:</b> %s
<b>Line:</b> %d | <b>Function:</b> %s
<b>Closure:</b> %s | <b>Executor:</b> %s
--------------------------------------------------
<b>[ARGUMENTS (%d)]</b>
%s
--------------------------------------------------
<b>[REPRODUCTION CODE]</b>
%s
]],
        entry.name, entry.className, blockedStr, ignoredStr,
        entry.path,
        entry.direction,
        entry.timestamp, entry.method,
        entry.caller.scriptPath,
        entry.caller.source,
        entry.caller.line, entry.caller.funcName,
        entry.caller.isCClosure and "C Closure" or "Luau Closure",
        entry.caller.isExecutor and "Yes (checkcaller)" or "Game Script",
        entry.argCount,
        LuaEncode(entry.rawArgs, { Prettify = true }),
        codeCall
    )

    detailText.Text = details
    btnBlock.Text = isBlocked(entry.instance) and "🔓 Unblock" or "🚫 Block"
    btnIgnore.Text = isIgnored(entry.instance) and "👁️ Unignore" or "👁️ Ignore"
end

btnCopyCall.MouseButton1Click:Connect(function()
    if not selectedEntry then return end
    local code = CodeGen.BuildCallCode(selectedEntry)
    if setclipboard then
        setclipboard(code)
        btnCopyCall.Text = "✅ Copied!"
        task.delay(1.5, function() btnCopyCall.Text = "📋 Copy Call" end)
    end
end)

btnCopyHook.MouseButton1Click:Connect(function()
    if not selectedEntry then return end
    local code = CodeGen.BuildHookCode(selectedEntry)
    if setclipboard then
        setclipboard(code)
        btnCopyHook.Text = "✅ Copied!"
        task.delay(1.5, function() btnCopyHook.Text = "🪝 Copy Hook" end)
    end
end)

btnReplay.MouseButton1Click:Connect(function()
    if not selectedEntry then return end
    pcall(function()
        local inst = selectedEntry.instance
        if not inst then return end
        if selectedEntry.direction == "CLIENT -> SERVER" or selectedEntry.type == "Outgoing" then
            if inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
                inst:FireServer(table.unpack(selectedEntry.rawArgs))
            elseif inst:IsA("RemoteFunction") then
                inst:InvokeServer(table.unpack(selectedEntry.rawArgs))
            elseif inst:IsA("BindableEvent") then
                inst:Fire(table.unpack(selectedEntry.rawArgs))
            elseif inst:IsA("BindableFunction") then
                inst:Invoke(table.unpack(selectedEntry.rawArgs))
            end
        else
            if firesignal then
                if inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
                    firesignal(inst.OnClientEvent, table.unpack(selectedEntry.rawArgs))
                elseif inst:IsA("BindableEvent") then
                    firesignal(inst.Event, table.unpack(selectedEntry.rawArgs))
                end
            end
        end
    end)
    btnReplay.Text = "⚡ Fired!"
    task.delay(1.2, function() btnReplay.Text = "🔄 Replay" end)
end)

btnBlock.MouseButton1Click:Connect(function()
    if not selectedEntry or not selectedEntry.instance then return end
    local inst = selectedEntry.instance
    SPY_STATE.BlockedRemotes[inst] = not SPY_STATE.BlockedRemotes[inst]
    updateInspector(selectedEntry)
end)

btnIgnore.MouseButton1Click:Connect(function()
    if not selectedEntry or not selectedEntry.instance then return end
    local inst = selectedEntry.instance
    SPY_STATE.IgnoredRemotes[inst] = not SPY_STATE.IgnoredRemotes[inst]
    updateInspector(selectedEntry)
end)

-- UI Render List
local function renderLogs()
    for _, child in ipairs(listScroll:GetChildren()) do
        if child:IsA("GuiObject") then child:Destroy() end
    end

    local query = searchBox.Text:lower()

    for idx, entry in ipairs(SPY_STATE.Logs) do
        -- Filtering
        local matchDir = true
        if filterDirection == "OUTGOING" and not (entry.direction == "CLIENT -> SERVER" or entry.direction == "Outgoing") then
            matchDir = false
        elseif filterDirection == "INCOMING" and not (entry.direction == "SERVER -> CLIENT" or entry.direction == "Incoming") then
            matchDir = false
        end

        local matchQuery = true
        if query ~= "" then
            matchQuery = entry.name:lower():find(query, 1, true) ~= nil
                or entry.path:lower():find(query, 1, true) ~= nil
                or entry.method:lower():find(query, 1, true) ~= nil
                or entry.argSummary:lower():find(query, 1, true) ~= nil
        end

        if matchDir and matchQuery then
            local card = Instance.new("TextButton")
            card.Size = UDim2.new(1, 0, 0, 42)
            card.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
            card.BorderSizePixel = 0
            card.Text = ""
            card.AutoButtonColor = true
            card.Parent = listScroll

            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(0, 6)
            c.Parent = card

            local isOut = (entry.direction == "CLIENT -> SERVER" or entry.direction == "Outgoing")
            local badge = Instance.new("Frame")
            badge.Size = UDim2.new(0, 4, 1, -8)
            badge.Position = UDim2.new(0, 4, 0, 4)
            badge.BackgroundColor3 = isOut and Color3.fromRGB(0, 200, 255) or Color3.fromRGB(0, 230, 118)
            badge.BorderSizePixel = 0
            badge.Parent = card

            local nameLbl = Instance.new("TextLabel")
            nameLbl.Text = entry.name
            nameLbl.Font = Enum.Font.GothamBold
            nameLbl.TextSize = 11.5
            nameLbl.TextColor3 = Color3.fromRGB(240, 245, 255)
            nameLbl.Position = UDim2.new(0, 14, 0, 4)
            nameLbl.Size = UDim2.new(1, -65, 0, 16)
            nameLbl.BackgroundTransparency = 1
            nameLbl.TextXAlignment = Enum.TextXAlignment.Left
            nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
            nameLbl.Parent = card

            local timeLbl = Instance.new("TextLabel")
            timeLbl.Text = entry.timestamp
            timeLbl.Font = Enum.Font.Gotham
            timeLbl.TextSize = 9.5
            timeLbl.TextColor3 = Color3.fromRGB(120, 140, 165)
            timeLbl.Position = UDim2.new(1, -50, 0, 4)
            timeLbl.Size = UDim2.new(0, 45, 0, 16)
            timeLbl.BackgroundTransparency = 1
            timeLbl.TextXAlignment = Enum.TextXAlignment.Right
            timeLbl.Parent = card

            local subLbl = Instance.new("TextLabel")
            subLbl.Text = string.format("%s | %s", entry.method, entry.argSummary ~= "" and entry.argSummary or "No args")
            subLbl.Font = Enum.Font.Gotham
            subLbl.TextSize = 10
            subLbl.TextColor3 = Color3.fromRGB(140, 160, 185)
            subLbl.Position = UDim2.new(0, 14, 0, 20)
            subLbl.Size = UDim2.new(1, -20, 0, 16)
            subLbl.BackgroundTransparency = 1
            subLbl.TextXAlignment = Enum.TextXAlignment.Left
            subLbl.TextTruncate = Enum.TextTruncate.AtEnd
            subLbl.Parent = card

            card.MouseButton1Click:Connect(function()
                updateInspector(entry)
            end)
        end
    end
end

btnAll.MouseButton1Click:Connect(function()
    filterDirection = "ALL"
    btnAll.TextColor3 = Color3.fromRGB(0, 225, 255)
    btnOut.TextColor3 = Color3.fromRGB(180, 195, 220)
    btnIn.TextColor3 = Color3.fromRGB(180, 195, 220)
    renderLogs()
end)

btnOut.MouseButton1Click:Connect(function()
    filterDirection = "OUTGOING"
    btnAll.TextColor3 = Color3.fromRGB(180, 195, 220)
    btnOut.TextColor3 = Color3.fromRGB(0, 225, 255)
    btnIn.TextColor3 = Color3.fromRGB(180, 195, 220)
    renderLogs()
end)

btnIn.MouseButton1Click:Connect(function()
    filterDirection = "INCOMING"
    btnAll.TextColor3 = Color3.fromRGB(180, 195, 220)
    btnOut.TextColor3 = Color3.fromRGB(180, 195, 220)
    btnIn.TextColor3 = Color3.fromRGB(0, 225, 255)
    renderLogs()
end)

searchBox:GetPropertyChangedSignal("Text"):Connect(renderLogs)

local lastRender = 0
OnLogAdded.Event:Connect(function()
    statsBadge.Text = string.format("🟢 Out: %d | In: %d | %s", SPY_STATE.TotalOutgoing, SPY_STATE.TotalIncoming, ExecutorName)
    local now = os.clock()
    if now - lastRender > 0.1 then
        lastRender = now
        renderLogs()
    end
end)

if AnticheatBypass.Disabled then
    print(string.format("[Cobalt Remote Spy] Bypassed %s", AnticheatBypass.Name))
end

print("[Cobalt Remote Spy] Initialized successfully. Two-way listener active.")

return {
    status = "Cobalt Remote Spy Active",
    spyState = SPY_STATE,
    codeGen = CodeGen,
    serializer = LuaEncode
}
