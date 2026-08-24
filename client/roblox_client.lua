--[[
    ===================================================================
    ⚡ ROBLOX DEX MCP CLIENT BRIDGE (FULL DEX++)
    Connects Roblox Executor to the MCP Server for AI pair programming.
    Features:
      - Console: Engine logs, print history, warnings, errors, memory & performance stats
      - Explorer: Hierarchy, deep search, clone, rename, reparent, clear children, path resolver
      - Properties: Full dynamic reflection, deep type deserializer/serializer, hidden props
      - Attributes & Tags: Get/Set Attributes, CollectionService Tags & Tagged Instances
      - 3D Part Locator: Exact World Position, CFrame, Size, Distance to Player, Nearby parts
      - Script Viewer & Decompiler: Decompile scripts, inspect bytecode, require ModuleScripts
      - Debug & Environment: Loaded modules, running scripts, getgenv, getgc, getconnections
      - Interactions: Fire ClickDetector, ProximityPrompt, TouchInterest
      - Remotes: List remotes, FireServer, InvokeServer
      - Player & Teleportation: Teleport player, get all players with health/inventory
      - Visuals: 3D ESP Highlight, Bounding boxes
      - SaveInstance: Save place / model
      - Script Execution: Run arbitrary Luau with captured console output
    ===================================================================
]]

local DEFAULT_HOST = "{{BRIDGE_HOST}}" ~= "{{" .. "BRIDGE_HOST}}" and "{{BRIDGE_HOST}}" or "127.0.0.1"
local DEFAULT_PORT = {{BRIDGE_PORT}}
if type(DEFAULT_PORT) ~= "number" then DEFAULT_PORT = 8765 end

local SAVED_URL = (getgenv and getgenv()._RBXMCP_SAVED_URL) or string.format("http://%s:%d", DEFAULT_HOST, DEFAULT_PORT)

-- Services
local cloneref = cloneref or function(x) return x end
local HttpService = cloneref(game:GetService("HttpService"))
local Players = cloneref(game:GetService("Players"))
local RunService = cloneref(game:GetService("RunService"))
local TweenService = cloneref(game:GetService("TweenService"))
local CollectionService = cloneref(game:GetService("CollectionService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local Workspace = cloneref(game:GetService("Workspace"))
local Lighting = cloneref(game:GetService("Lighting"))
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local StarterGui = cloneref(game:GetService("StarterGui"))
local LogService = cloneref(game:GetService("LogService"))
local Stats = cloneref(game:GetService("Stats"))
local CoreGui = nil
pcall(function() CoreGui = cloneref(game:GetService("CoreGui")) end)

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

-- Environment Helpers
local req = request or http_request or (syn and syn.request) or (http and http.request)
local decompileFunc = decompile or decompile_script or (getgenv and getgenv().decompile)
local getnil = getnilinstances or (getgenv and getgenv().getnilinstances)
local set_hidden = sethiddenproperty or set_hidden_property or (getgenv and getgenv().sethiddenproperty)
local get_hidden = gethiddenproperty or get_hidden_property or (getgenv and getgenv().gethiddenproperty)
local get_executor = identifyexecutor or getexecutorname or function() return "Unknown Executor" end
local save_instance = saveinstance or (syn and syn.saveinstance) or (getgenv and getgenv().saveinstance)
local fire_click = fireclickdetector or (getgenv and getgenv().fireclickdetector)
local fire_prompt = fireproximityprompt or (getgenv and getgenv().fireproximityprompt)
local fire_touch = firetouchinterest or (getgenv and getgenv().firetouchinterest)
local get_conns = getconnections or (getgenv and getgenv().getconnections)
local get_running = getrunningscripts or (getgenv and getgenv().getrunningscripts)
local get_loaded = getloadedmodules or (getgenv and getgenv().getloadedmodules)
local get_gc = getgc or (getgenv and getgenv().getgc)

-- =====================================================================
-- LOG HISTORY BUFFER (Real-time capture)
-- =====================================================================
local liveLogBuffer = {}
local MAX_LOG_BUFFER = 300

pcall(function()
    LogService.MessageOut:Connect(function(message, messageType)
        local typeName = tostring(messageType):gsub("Enum%.MessageType%.Message", ""):gsub("Enum%.MessageType%.", "")
        table.insert(liveLogBuffer, {
            message = tostring(message),
            messageType = typeName,
            timestamp = os.time()
        })
        if #liveLogBuffer > MAX_LOG_BUFFER then
            table.remove(liveLogBuffer, 1)
        end
    end)
end)

-- Forward declarations for Connection Manager
local ConnectionManager = {
    CurrentHttpUrl = SAVED_URL,
    CurrentWsUrl = "ws://" .. DEFAULT_HOST .. ":" .. DEFAULT_PORT .. "/ws",
    IsConnected = false,
    ActiveSocket = nil,
    PollActive = false,
    ConnectModal = nil
}

-- =====================================================================
-- HUD NOTIFICATION SYSTEM
-- =====================================================================
local HUD = {}
local guiParent = CoreGui or LocalPlayer:WaitForChild("PlayerGui")
local hudScreen = Instance.new("ScreenGui")
hudScreen.Name = "RBXMCP_HUD_" .. HttpService:GenerateGUID(false):sub(1, 8)
hudScreen.ResetOnSpawn = false
pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(hudScreen) end
    hudScreen.Parent = guiParent
end)

local mainPill = Instance.new("Frame")
mainPill.Name = "StatusPill"
mainPill.Size = UDim2.new(0, 240, 0, 42)
mainPill.Position = UDim2.new(1, -255, 0, 15)
mainPill.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
mainPill.BorderSizePixel = 0
mainPill.Parent = hudScreen

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = mainPill

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(42, 53, 72)
stroke.Thickness = 1.5
stroke.Parent = mainPill

local statusDot = Instance.new("Frame")
statusDot.Name = "Dot"
statusDot.Size = UDim2.new(0, 10, 0, 10)
statusDot.Position = UDim2.new(0, 12, 0.5, -5)
statusDot.BackgroundColor3 = Color3.fromRGB(255, 82, 82)
statusDot.BorderSizePixel = 0
statusDot.Parent = mainPill

local dotCorner = Instance.new("UICorner")
dotCorner.CornerRadius = UDim.new(1, 0)
dotCorner.Parent = statusDot

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "Title"
titleLabel.Text = "RBX Dex MCP"
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 13
titleLabel.TextColor3 = Color3.fromRGB(240, 244, 250)
titleLabel.Position = UDim2.new(0, 30, 0, 6)
titleLabel.Size = UDim2.new(0, 190, 0, 16)
titleLabel.BackgroundTransparency = 1
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = mainPill

local subLabel = Instance.new("TextLabel")
subLabel.Name = "Sub"
subLabel.Text = "Click to Connect..."
subLabel.Font = Enum.Font.Gotham
subLabel.TextSize = 11
subLabel.TextColor3 = Color3.fromRGB(150, 165, 185)
subLabel.Position = UDim2.new(0, 30, 0, 22)
subLabel.Size = UDim2.new(0, 190, 0, 14)
subLabel.BackgroundTransparency = 1
subLabel.TextXAlignment = Enum.TextXAlignment.Left
subLabel.Parent = mainPill

-- Click pill to open Connect Prompt GUI
local pillBtn = Instance.new("TextButton")
pillBtn.Name = "PillClickTrigger"
pillBtn.Text = ""
pillBtn.Size = UDim2.new(1, 0, 1, 0)
pillBtn.BackgroundTransparency = 1
pillBtn.Parent = mainPill
pillBtn.MouseButton1Click:Connect(function()
    if ConnectionManager.showConnectModal then
        ConnectionManager.showConnectModal(ConnectionManager.CurrentHttpUrl)
    end
end)

function HUD.setConnected(connected, subText)
    if connected then
        statusDot.BackgroundColor3 = Color3.fromRGB(0, 230, 118)
        stroke.Color = Color3.fromRGB(0, 200, 83)
        subLabel.Text = subText or "Connected | Active"
    else
        statusDot.BackgroundColor3 = Color3.fromRGB(255, 82, 82)
        stroke.Color = Color3.fromRGB(42, 53, 72)
        subLabel.Text = subText or "Disconnected (Click to connect)"
    end
end

function HUD.flashActivity(actionName)
    subLabel.Text = "⚡ " .. tostring(actionName):sub(1, 20)
    subLabel.TextColor3 = Color3.fromRGB(100, 181, 246)
    task.delay(1.5, function()
        if subLabel.TextColor3 == Color3.fromRGB(100, 181, 246) then
            subLabel.TextColor3 = Color3.fromRGB(150, 165, 185)
            local cleanHost = ConnectionManager.CurrentHttpUrl:gsub("^https?://", "")
            subLabel.Text = ConnectionManager.IsConnected and cleanHost or "Disconnected"
        end
    end)
end

-- =====================================================================
-- URL NORMALIZATION & CONNECTION TESTING
-- =====================================================================
local function normalizeServerUrl(rawUrl)
    rawUrl = tostring(rawUrl or ""):gsub("^%s+", ""):gsub("%s+$", "")
    rawUrl = rawUrl:gsub("/+$", "")
    if rawUrl == "" then
        rawUrl = string.format("http://%s:%d", DEFAULT_HOST, DEFAULT_PORT)
    end
    if not rawUrl:match("^https?://") then
        rawUrl = "http://" .. rawUrl
    end
    local isHttps = rawUrl:match("^https://") ~= nil
    local hostPort = rawUrl:gsub("^https?://", "")
    local wsBase = (isHttps and "wss://" or "ws://") .. hostPort .. "/ws"
    return rawUrl, wsBase
end

local function testServerConnection(httpUrl)
    local testUrl = httpUrl .. "/status"
    local resultData = nil

    if req then
        local ok, res = pcall(function()
            return req({
                Url = testUrl,
                Method = "GET",
                Headers = { ["Accept"] = "application/json" }
            })
        end)
        if ok and res and (res.StatusCode == 200 or res.Status == 200) then
            local decOk, data = pcall(HttpService.JSONDecode, HttpService, res.Body)
            if decOk and data and (data.status == "online" or data.status == "ok") then
                return true, data
            end
        end
    end

    local okHttp, body = pcall(game.HttpGet, game, testUrl)
    if okHttp and body then
        local decOk, data = pcall(HttpService.JSONDecode, HttpService, body)
        if decOk and data and (data.status == "online" or data.status == "ok") then
            return true, data
        end
    end

    return false, "Server unreachable at " .. testUrl .. ". Please make sure start.py is running."
end

-- =====================================================================
-- SERIALIZATION & TYPE UTILITIES
-- =====================================================================
local Serializer = {}

function Serializer.serializeValue(val, depth)
    depth = depth or 0
    if depth > 4 then return tostring(val) end

    local t = typeof(val)
    if t == "string" or t == "number" or t == "boolean" then
        return val
    elseif t == "nil" then
        return nil
    elseif t == "Vector3" then
        return { __type = "Vector3", X = math.round(val.X * 100) / 100, Y = math.round(val.Y * 100) / 100, Z = math.round(val.Z * 100) / 100 }
    elseif t == "Vector2" then
        return { __type = "Vector2", X = math.round(val.X * 100) / 100, Y = math.round(val.Y * 100) / 100 }
    elseif t == "CFrame" then
        local pos = val.Position
        local look = val.LookVector
        return {
            __type = "CFrame",
            Position = { X = math.round(pos.X * 100) / 100, Y = math.round(pos.Y * 100) / 100, Z = math.round(pos.Z * 100) / 100 },
            LookVector = { X = math.round(look.X * 100) / 100, Y = math.round(look.Y * 100) / 100, Z = math.round(look.Z * 100) / 100 }
        }
    elseif t == "Color3" then
        return { __type = "Color3", R = math.round(val.R * 255), G = math.round(val.G * 255), B = math.round(val.B * 255), Hex = "#" .. val:ToHex() }
    elseif t == "BrickColor" then
        return { __type = "BrickColor", Name = val.Name, Number = val.Number }
    elseif t == "EnumItem" then
        return { __type = "EnumItem", EnumType = tostring(val.EnumType), Name = val.Name, Value = val.Value }
    elseif t == "UDim2" then
        return { __type = "UDim2", X = { Scale = val.X.Scale, Offset = val.X.Offset }, Y = { Scale = val.Y.Scale, Offset = val.Y.Offset } }
    elseif t == "UDim" then
        return { __type = "UDim", Scale = val.Scale, Offset = val.Offset }
    elseif t == "NumberRange" then
        return { __type = "NumberRange", Min = val.Min, Max = val.Max }
    elseif t == "Instance" then
        return { __type = "Instance", Name = val.Name, ClassName = val.ClassName, FullName = val:GetFullName() }
    elseif t == "table" then
        local res = {}
        for k, v in pairs(val) do
            res[tostring(k)] = Serializer.serializeValue(v, depth + 1)
        end
        return res
    elseif t == "function" then
        return "[Function]"
    else
        return tostring(val)
    end
end

function Serializer.deserializeValue(val)
    if type(val) ~= "table" then
        return val
    end
    local t = val.__type
    if t == "Vector3" or (val.X and val.Y and val.Z and not val.LookVector) then
        return Vector3.new(tonumber(val.X) or 0, tonumber(val.Y) or 0, tonumber(val.Z) or 0)
    elseif type(val) == "table" and #val == 3 and type(val[1]) == "number" then
        return Vector3.new(val[1], val[2], val[3])
    elseif t == "Vector2" or (val.X and val.Y and not val.Z) then
        return Vector2.new(tonumber(val.X) or 0, tonumber(val.Y) or 0)
    elseif t == "Color3" then
        if val.Hex then
            return Color3.fromHex(val.Hex:gsub("#", ""))
        else
            return Color3.fromRGB(tonumber(val.R) or 255, tonumber(val.G) or 255, tonumber(val.B) or 255)
        end
    elseif t == "BrickColor" then
        return BrickColor.new(val.Name or val.Number or "White")
    elseif t == "CFrame" and val.Position then
        local p = val.Position
        return CFrame.new(tonumber(p.X) or 0, tonumber(p.Y) or 0, tonumber(p.Z) or 0)
    elseif t == "UDim2" then
        return UDim2.new(val.X.Scale or 0, val.X.Offset or 0, val.Y.Scale or 0, val.Y.Offset or 0)
    elseif t == "NumberRange" then
        return NumberRange.new(tonumber(val.Min) or 0, tonumber(val.Max) or 0)
    end
    return val
end

-- =====================================================================
-- PATH RESOLVER
-- =====================================================================
local function resolvePath(pathStr)
    if not pathStr or pathStr == "" or pathStr == "game" then
        return game
    end
    if pathStr == "Workspace" or pathStr == "workspace" then
        return Workspace
    end

    pathStr = pathStr:gsub("^game%.", "")
    pathStr = pathStr:gsub("^game:", "")

    local segments = {}
    for seg in string.gmatch(pathStr, "[^%.]+") do
        table.insert(segments, seg)
    end

    local current = game
    for i, seg in ipairs(segments) do
        local serviceMatch = seg:match("GetService%([\"']([^\"']+)[\"']%)")
        if serviceMatch then
            local ok, s = pcall(game.GetService, game, serviceMatch)
            if ok and s then
                current = s
            else
                return nil, "Service not found: " .. serviceMatch
            end
        elseif seg == "Workspace" or seg == "workspace" then
            current = Workspace
        elseif seg == "LocalPlayer" and current == Players then
            current = LocalPlayer
        else
            local child = current:FindFirstChild(seg)
            if not child then
                for _, ch in ipairs(current:GetChildren()) do
                    if ch.Name:lower() == seg:lower() then
                        child = ch
                        break
                    end
                end
            end
            if not child then
                return nil, string.format("Instance '%s' not found under '%s'", seg, current:GetFullName())
            end
            current = child
        end
    end
    return current
end

-- =====================================================================
-- DEX ENGINE (FULL DEX++ MODULES)
-- =====================================================================
local DexEngine = {}

local CLASS_PROPS = {
    Instance = { "Name", "ClassName", "Archivable" },
    BasePart = {
        "Position", "CFrame", "Size", "Orientation", "Anchored",
        "CanCollide", "CanTouch", "CanQuery", "CastShadow", "Color",
        "BrickColor", "Material", "Transparency", "Reflectance", "Mass"
    },
    Model = { "PrimaryPart", "WorldPivot", "LevelOfDetail" },
    Humanoid = {
        "Health", "MaxHealth", "WalkSpeed", "JumpPower", "JumpHeight",
        "DisplayName", "RigType", "AutoRotate", "Sit", "FloorMaterial"
    },
    Player = {
        "UserId", "Name", "DisplayName", "AccountAge", "Team"
    },
    Camera = {
        "CFrame", "Focus", "FieldOfView", "CameraType"
    },
    PointLight = { "Brightness", "Color", "Enabled", "Range", "Shadows" },
    SpotLight = { "Angle", "Brightness", "Color", "Enabled", "Face", "Range", "Shadows" },
    SurfaceLight = { "Angle", "Brightness", "Color", "Enabled", "Face", "Range", "Shadows" },
    Sound = { "SoundId", "Volume", "PlaybackSpeed", "Playing", "Looped", "TimeLength", "TimePosition" },
    Highlight = { "FillColor", "FillTransparency", "OutlineColor", "OutlineTransparency", "Enabled" },
    SelectionBox = { "Color3", "LineThickness", "Transparency", "Visible" },
    GuiObject = { "Position", "Size", "AnchorPoint", "BackgroundColor3", "BackgroundTransparency", "Visible", "ZIndex" },
    TextLabel = { "Text", "TextColor3", "TextSize", "Font", "TextScaled", "TextTransparency" },
    TextButton = { "Text", "TextColor3", "TextSize", "Font", "TextScaled", "AutoButtonColor" },
    ImageLabel = { "Image", "ImageColor3", "ImageTransparency" },
    Script = { "Enabled", "Disabled" },
    LocalScript = { "Enabled", "Disabled" },
    ProximityPrompt = { "ActionText", "ObjectText", "HoldDuration", "MaxActivationDistance", "Enabled" },
    Tool = { "ToolTip", "RequiresHandle", "CanBeDropped", "Enabled" }
}

-- ---------------------------------------------------------------------
-- 1. CONSOLE & LOGGING & PERFORMANCE
-- ---------------------------------------------------------------------
function DexEngine.getConsoleLogs(logTypeFilter, searchFilter, maxLogs)
    maxLogs = maxLogs or 100
    logTypeFilter = logTypeFilter and logTypeFilter:lower() or "all"
    searchFilter = searchFilter and searchFilter:lower() or nil

    local rawLogs = {}
    local ok, history = pcall(function() return LogService:GetLogHistory() end)
    if ok and type(history) == "table" and #history > 0 then
        for _, entry in ipairs(history) do
            local typeName = tostring(entry.messageType):gsub("Enum%.MessageType%.Message", ""):gsub("Enum%.MessageType%.", "")
            table.insert(rawLogs, {
                message = tostring(entry.message),
                messageType = typeName,
                timestamp = entry.timestamp or os.time()
            })
        end
    else
        rawLogs = liveLogBuffer
    end

    local filtered = {}
    for i = #rawLogs, 1, -1 do
        if #filtered >= maxLogs then break end
        local item = rawLogs[i]
        local matchType = (logTypeFilter == "all") or (item.messageType:lower() == logTypeFilter) or (item.messageType:lower() == "message" .. logTypeFilter)
        local matchQuery = (not searchFilter) or (item.message:lower():find(searchFilter, 1, true) ~= nil)

        if matchType and matchQuery then
            table.insert(filtered, 1, item)
        end
    end

    return {
        totalLogs = #filtered,
        filter = { type = logTypeFilter, search = searchFilter },
        logs = filtered
    }
end

function DexEngine.clearConsoleLogs()
    liveLogBuffer = {}
    return { status = "Live console logs cleared" }
end

function DexEngine.getPerformanceStats()
    local memTotal = 0
    local memTags = {}
    pcall(function()
        memTotal = math.round(Stats:GetTotalMemoryUsageMb() * 10) / 10
        local checkTags = {
            "PhysicsParts", "GraphicsTexture", "GraphicsMesh", "Gui",
            "Sounds", "Instances", "Signals", "LuaHeap", "Script", "Animation"
        }
        for _, tag in ipairs(checkTags) do
            local ok, val = pcall(function() return Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag[tag]) end)
            if ok and val then
                memTags[tag] = math.round(val * 10) / 10
            end
        end
    end)

    local ping = 0
    local recvKB = 0
    local sendKB = 0
    pcall(function()
        ping = math.round(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
        recvKB = math.round(Stats.Network.ServerStatsItem["Data Receive Kbps"]:GetValue() * 10) / 10
        sendKB = math.round(Stats.Network.ServerStatsItem["Data Send Kbps"]:GetValue() * 10) / 10
    end)

    return {
        fps = math.round(Workspace:GetRealPhysicsFPS()),
        pingMs = ping,
        totalMemoryMb = memTotal,
        memoryBreakdown = memTags,
        networkKbps = { receive = recvKB, send = sendKB },
        instanceCount = #Workspace:GetDescendants()
    }
end

-- ---------------------------------------------------------------------
-- 2. EXPLORER & HIERARCHY OPERATIONS
-- ---------------------------------------------------------------------
function DexEngine.getHierarchy(path, maxChildren)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    maxChildren = maxChildren or 50
    local children = inst:GetChildren()
    local result = {
        name = inst.Name,
        className = inst.ClassName,
        path = inst:GetFullName(),
        totalChildren = #children,
        children = {}
    }

    for i = 1, math.min(#children, maxChildren) do
        local child = children[i]
        local count = #child:GetChildren()
        table.insert(result.children, {
            name = child.Name,
            className = child.ClassName,
            path = child:GetFullName(),
            childCount = count,
            hasChildren = count > 0
        })
    end
    return result
end

function DexEngine.findParts(nameFilter, className, parentPath, tag, maxResults)
    local root, err = resolvePath(parentPath or "Workspace")
    if not root then return { error = err } end

    maxResults = maxResults or 30
    local results = {}
    local descendants = root:GetDescendants()

    nameFilter = nameFilter and nameFilter:lower() or nil

    for _, inst in ipairs(descendants) do
        if #results >= maxResults then break end

        local match = true
        if className and className ~= "" and not inst:IsA(className) then
            match = false
        end
        if match and nameFilter and not inst.Name:lower():find(nameFilter, 1, true) then
            match = false
        end
        if match and tag and tag ~= "" and not CollectionService:HasTag(inst, tag) then
            match = false
        end

        if match then
            local entry = {
                name = inst.Name,
                className = inst.ClassName,
                path = inst:GetFullName(),
                parent = inst.Parent and inst.Parent.Name or "nil"
            }
            if inst:IsA("BasePart") then
                entry.position = Serializer.serializeValue(inst.Position)
                entry.size = Serializer.serializeValue(inst.Size)
                entry.anchored = inst.Anchored
                entry.canCollide = inst.CanCollide
            end
            table.insert(results, entry)
        end
    end

    return {
        query = { name = nameFilter, class = className, root = root:GetFullName(), tag = tag },
        totalFound = #results,
        results = results
    }
end

function DexEngine.cloneInstance(path, newParentPath, newName)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local parent = inst.Parent
    if newParentPath and newParentPath ~= "" then
        local p, pErr = resolvePath(newParentPath)
        if not p then return { error = pErr } end
        parent = p
    end

    local ok, cloned = pcall(function() return inst:Clone() end)
    if not ok or not cloned then
        return { error = "Failed to clone instance: " .. tostring(cloned) }
    end

    if newName and newName ~= "" then
        cloned.Name = newName
    end
    cloned.Parent = parent

    return {
        status = "Cloned successfully",
        original = inst:GetFullName(),
        cloned = cloned:GetFullName()
    }
end

function DexEngine.renameInstance(path, newName)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end
    local oldName = inst.Name
    inst.Name = newName
    return {
        status = "Renamed successfully",
        oldName = oldName,
        newName = newName,
        path = inst:GetFullName()
    }
end

function DexEngine.reparentInstance(path, newParentPath)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end
    local newParent, pErr = resolvePath(newParentPath)
    if not newParent then return { error = pErr } end

    inst.Parent = newParent
    return {
        status = "Reparented successfully",
        path = inst:GetFullName(),
        newParent = newParent:GetFullName()
    }
end

function DexEngine.clearChildren(path)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end
    local count = #inst:GetChildren()
    local ok, cErr = pcall(function() inst:ClearAllChildren() end)
    if not ok then return { error = "Failed to clear children: " .. tostring(cErr) } end
    return { status = "Cleared all children", deletedCount = count, path = inst:GetFullName() }
end

function DexEngine.getInstancePath(path)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local chain = {}
    local curr = inst
    while curr and curr ~= game do
        table.insert(chain, 1, curr.Name)
        curr = curr.Parent
    end

    local codePath = "game"
    for i, seg in ipairs(chain) do
        if i == 1 then
            codePath = string.format("game:GetService(\"%s\")", seg)
        else
            if seg:match("^[%a_][%w_]*$") then
                codePath = codePath .. "." .. seg
            else
                codePath = string.format("%s[\"%s\"]", codePath, seg:gsub("\"", "\\\""))
            end
        end
    end

    return {
        name = inst.Name,
        className = inst.ClassName,
        fullName = inst:GetFullName(),
        luaCodePath = codePath
    }
end

-- ---------------------------------------------------------------------
-- 3. ATTRIBUTES & TAGS
-- ---------------------------------------------------------------------
function DexEngine.setAttribute(path, attributeName, value)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local cleanVal = Serializer.deserializeValue(value)
    local ok, sErr = pcall(function() inst:SetAttribute(attributeName, cleanVal) end)
    if not ok then return { error = "Failed to set attribute: " .. tostring(sErr) } end

    return {
        status = "Attribute set",
        path = inst:GetFullName(),
        attribute = attributeName,
        value = Serializer.serializeValue(cleanVal)
    }
end

function DexEngine.getAttributes(path)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local attrs = {}
    pcall(function()
        for k, v in pairs(inst:GetAttributes()) do
            attrs[k] = Serializer.serializeValue(v)
        end
    end)

    return { path = inst:GetFullName(), attributes = attrs }
end

function DexEngine.addTag(path, tag)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local ok, tErr = pcall(function() CollectionService:AddTag(inst, tag) end)
    if not ok then return { error = "Failed to add tag: " .. tostring(tErr) } end
    return { status = "Tag added", path = inst:GetFullName(), tag = tag }
end

function DexEngine.removeTag(path, tag)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local ok, tErr = pcall(function() CollectionService:RemoveTag(inst, tag) end)
    if not ok then return { error = "Failed to remove tag: " .. tostring(tErr) } end
    return { status = "Tag removed", path = inst:GetFullName(), tag = tag }
end

function DexEngine.getTaggedInstances(tag, maxResults)
    maxResults = maxResults or 50
    local results = {}
    local ok, list = pcall(function() return CollectionService:GetTagged(tag) end)
    if not ok or not list then return { error = "Failed to get tagged instances" } end

    for i = 1, math.min(#list, maxResults) do
        local inst = list[i]
        table.insert(results, {
            name = inst.Name,
            className = inst.ClassName,
            path = inst:GetFullName()
        })
    end

    return { tag = tag, totalFound = #list, results = results }
end

-- ---------------------------------------------------------------------
-- 4. INTERACTION ACTIONS (ClickDetector, ProximityPrompt, Touched)
-- ---------------------------------------------------------------------
function DexEngine.fireClickDetector(path, distance)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local cd = inst:IsA("ClickDetector") and inst or inst:FindFirstChildOfClass("ClickDetector")
    if not cd then return { error = "No ClickDetector found on " .. inst:GetFullName() } end

    if fire_click then
        pcall(fire_click, cd, distance or 0)
    else
        pcall(function() cd.MouseClick:Fire(LocalPlayer) end)
    end

    return { status = "Fired ClickDetector", path = cd:GetFullName() }
end

function DexEngine.fireProximityPrompt(path)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local prompt = inst:IsA("ProximityPrompt") and inst or inst:FindFirstChildOfClass("ProximityPrompt")
    if not prompt then return { error = "No ProximityPrompt found on " .. inst:GetFullName() } end

    if fire_prompt then
        pcall(fire_prompt, prompt)
    else
        pcall(function()
            prompt:InputHoldBegin()
            task.wait(prompt.HoldDuration + 0.1)
            prompt:InputHoldEnd()
            prompt.Triggered:Fire(LocalPlayer)
        end)
    end

    return { status = "Triggered ProximityPrompt", path = prompt:GetFullName() }
end

function DexEngine.fireTouchInterest(partPath1, partPath2)
    local p1, err1 = resolvePath(partPath1)
    if not p1 or not p1:IsA("BasePart") then return { error = "Part 1 invalid: " .. tostring(err1) } end

    local p2 = nil
    if partPath2 and partPath2 ~= "" then
        local res, err2 = resolvePath(partPath2)
        if res and res:IsA("BasePart") then p2 = res end
    else
        local char = LocalPlayer.Character
        p2 = char and char:FindFirstChild("HumanoidRootPart")
    end

    if not p2 then return { error = "Part 2 invalid (no Character/HumanoidRootPart)" } end

    if fire_touch then
        pcall(fire_touch, p1, p2, 0)
        task.wait(0.05)
        pcall(fire_touch, p1, p2, 1)
    else
        return { error = "firetouchinterest is not supported by your executor" }
    end

    return { status = "Fired TouchInterest", part1 = p1:GetFullName(), part2 = p2:GetFullName() }
end

function DexEngine.getConnections(path, eventName)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    if not get_conns then
        return { error = "getconnections() is not supported by your executor" }
    end

    local sig = nil
    local ok, res = pcall(function() return inst[eventName] end)
    if ok and typeof(res) == "RBXScriptSignal" then
        sig = res
    else
        return { error = string.format("Event '%s' not found on '%s'", tostring(eventName), inst.ClassName) }
    end

    local conns = {}
    local okList, list = pcall(get_conns, sig)
    if okList and type(list) == "table" then
        for i, c in ipairs(list) do
            table.insert(conns, {
                index = i,
                enabled = c.Enabled,
                state = c.State
            })
        end
    end

    return {
        path = inst:GetFullName(),
        event = eventName,
        connectionCount = #conns,
        connections = conns
    }
end

-- ---------------------------------------------------------------------
-- 5. DEBUG & ENVIRONMENT INSPECTOR
-- ---------------------------------------------------------------------
function DexEngine.getRunningScripts(maxResults)
    if not get_running then return { error = "getrunningscripts() is not supported by your executor" } end
    maxResults = maxResults or 40
    local list = {}
    local ok, res = pcall(get_running)
    if ok and type(res) == "table" then
        for i = 1, math.min(#res, maxResults) do
            local s = res[i]
            if typeof(s) == "Instance" then
                table.insert(list, {
                    name = s.Name,
                    className = s.ClassName,
                    path = s:GetFullName()
                })
            end
        end
    end
    return { totalRunning = #list, scripts = list }
end

function DexEngine.getLoadedModules(maxResults)
    if not get_loaded then return { error = "getloadedmodules() is not supported by your executor" } end
    maxResults = maxResults or 40
    local list = {}
    local ok, res = pcall(get_loaded)
    if ok and type(res) == "table" then
        for i = 1, math.min(#res, maxResults) do
            local m = res[i]
            if typeof(m) == "Instance" then
                table.insert(list, {
                    name = m.Name,
                    className = m.ClassName,
                    path = m:GetFullName()
                })
            end
        end
    end
    return { totalLoaded = #list, modules = list }
end

function DexEngine.requireModule(path)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end
    if not inst:IsA("ModuleScript") then return { error = "Instance is not a ModuleScript: " .. inst.ClassName } end

    local ok, res = pcall(require, inst)
    if not ok then
        return { error = "Failed to require module: " .. tostring(res) }
    end

    return {
        name = inst.Name,
        path = inst:GetFullName(),
        returnedType = typeof(res),
        value = Serializer.serializeValue(res)
    }
end

function DexEngine.getEnv(envType, searchKey)
    local targetEnv = {}
    if envType == "getgenv" and getgenv then
        targetEnv = getgenv()
    elseif envType == "_G" then
        targetEnv = _G
    elseif envType == "shared" then
        targetEnv = rawget(_G, "shared") or {}
    else
        targetEnv = (getgenv and getgenv()) or _G or {}
    end

    local items = {}
    searchKey = searchKey and searchKey:lower() or nil

    for k, v in pairs(targetEnv) do
        local kStr = tostring(k)
        if not searchKey or kStr:lower():find(searchKey, 1, true) then
            items[kStr] = {
                type = typeof(v),
                preview = (typeof(v) == "table" or typeof(v) == "function" or typeof(v) == "Instance") and tostring(v) or Serializer.serializeValue(v)
            }
        end
    end

    return { envType = envType or "global", totalEntries = #items, items = items }
end

function DexEngine.saveInstance(path, options)
    if not save_instance then
        return { error = "saveinstance() is not supported by your executor" }
    end
    local inst = nil
    if path and path ~= "" and path ~= "game" then
        local i, err = resolvePath(path)
        if not i then return { error = err } end
        inst = i
    end

    options = options or {}
    local ok, res = pcall(function()
        if inst then
            return save_instance(inst, options)
        else
            return save_instance(options)
        end
    end)

    if not ok then return { error = "SaveInstance error: " .. tostring(res) } end
    return { status = "Saved instance/place successfully", result = tostring(res) }
end

-- ---------------------------------------------------------------------
-- 6. PART LOCATOR, PROPERTIES & SCRIPTS
-- ---------------------------------------------------------------------
function DexEngine.getPartLocation(identifier)
    local target = nil
    local resolved, _ = resolvePath(identifier)
    if resolved and (resolved:IsA("BasePart") or resolved:IsA("Model")) then
        target = resolved
    else
        for _, desc in ipairs(Workspace:GetDescendants()) do
            if desc.Name:lower() == identifier:lower() and (desc:IsA("BasePart") or desc:IsA("Model")) then
                target = desc
                break
            end
        end
    end

    if not target then
        return { error = "Could not locate part or model: " .. tostring(identifier) }
    end

    local pos, cframe, size
    if target:IsA("BasePart") then
        pos = target.Position
        cframe = target.CFrame
        size = target.Size
    elseif target:IsA("Model") then
        cframe, size = target:GetBoundingBox()
        pos = cframe.Position
    end

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local distance = hrp and (hrp.Position - pos).Magnitude or nil

    local chain = {}
    local curr = target
    while curr and curr ~= game do
        table.insert(chain, 1, curr.Name)
        curr = curr.Parent
    end

    local nearby = {}
    for _, other in ipairs(Workspace:GetDescendants()) do
        if #nearby >= 5 then break end
        if other:IsA("BasePart") and other ~= target then
            local d = (other.Position - pos).Magnitude
            if d <= 35 then
                table.insert(nearby, {
                    name = other.Name,
                    className = other.ClassName,
                    distance = math.round(d * 10) / 10
                })
            end
        end
    end

    local result = {
        name = target.Name,
        className = target.ClassName,
        path = target:GetFullName(),
        hierarchyChain = table.concat(chain, " > "),
        position = Serializer.serializeValue(pos),
        size = Serializer.serializeValue(size),
        cframe = Serializer.serializeValue(cframe),
        distanceFromPlayer = distance and (math.round(distance * 10) / 10) or "N/A",
        nearbyParts = nearby
    }

    if target:IsA("BasePart") then
        result.anchored = target.Anchored
        result.canCollide = target.CanCollide
        result.material = tostring(target.Material.Name)
        result.transparency = target.Transparency
        result.color = Serializer.serializeValue(target.Color)
    end

    return result
end

function DexEngine.getProperties(path, propNames)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local props = {}
    local toCheck = {}

    if propNames and #propNames > 0 then
        toCheck = propNames
    else
        for cls, pList in pairs(CLASS_PROPS) do
            if inst:IsA(cls) then
                for _, p in ipairs(pList) do
                    table.insert(toCheck, p)
                end
            end
        end
    end

    for _, prop in ipairs(toCheck) do
        local ok, val = pcall(function() return inst[prop] end)
        if not ok and get_hidden then
            ok, val = pcall(get_hidden, inst, prop)
        end
        if ok and val ~= nil then
            props[prop] = Serializer.serializeValue(val)
        end
    end

    local attributes = {}
    pcall(function() attributes = inst:GetAttributes() end)
    local tags = {}
    pcall(function() tags = CollectionService:GetTags(inst) end)

    return {
        name = inst.Name,
        className = inst.ClassName,
        path = inst:GetFullName(),
        properties = props,
        attributes = attributes,
        tags = tags
    }
end

function DexEngine.setProperties(path, properties)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local updated = {}
    local errors = {}

    for propName, rawVal in pairs(properties) do
        local val = Serializer.deserializeValue(rawVal)
        local ok, setErr = pcall(function() inst[propName] = val end)
        if not ok and set_hidden then
            ok, setErr = pcall(set_hidden, inst, propName, val)
        end
        if ok then
            table.insert(updated, propName)
        else
            errors[propName] = tostring(setErr)
        end
    end

    return {
        path = inst:GetFullName(),
        updated = updated,
        errors = next(errors) ~= nil and errors or nil
    }
end

function DexEngine.listScripts(parentPath, scriptType, maxResults)
    local root, err = resolvePath(parentPath or "Workspace")
    if not root then return { error = err } end

    maxResults = maxResults or 50
    local results = {}
    local descendants = root:GetDescendants()

    for _, inst in ipairs(descendants) do
        if #results >= maxResults then break end
        local isScript = inst:IsA("LocalScript") or inst:IsA("ModuleScript") or inst:IsA("Script")
        if isScript then
            if scriptType == "all" or inst.ClassName == scriptType then
                local sInfo = {
                    name = inst.Name,
                    className = inst.ClassName,
                    path = inst:GetFullName(),
                    parent = inst.Parent and inst.Parent.Name or "nil"
                }
                if inst:IsA("LocalScript") or inst:IsA("Script") then
                    pcall(function() sInfo.enabled = inst.Enabled end)
                end
                table.insert(results, sInfo)
            end
        end
    end

    return {
        container = root:GetFullName(),
        scriptCount = #results,
        scripts = results
    }
end

function DexEngine.decompileScript(path)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    if not (inst:IsA("LocalScript") or inst:IsA("ModuleScript") or inst:IsA("Script")) then
        return { error = "Instance is not a script: " .. inst.ClassName }
    end

    local sourceCode = nil
    local method = "unknown"

    if decompileFunc then
        local ok, res = pcall(decompileFunc, inst)
        if ok and type(res) == "string" and res ~= "" then
            sourceCode = res
            method = "decompiler"
        end
    end

    if not sourceCode then
        local ok, res = pcall(function() return inst.Source end)
        if ok and type(res) == "string" and res ~= "" then
            sourceCode = res
            method = "instance.Source"
        end
    end

    if not sourceCode then
        return {
            error = "Failed to decompile script. Your executor may not support decompilation for this script type.",
            name = inst.Name,
            className = inst.ClassName,
            path = inst:GetFullName()
        }
    end

    local lines = 0
    for _ in sourceCode:gmatch("[^\r\n]+") do lines = lines + 1 end

    return {
        name = inst.Name,
        className = inst.ClassName,
        path = inst:GetFullName(),
        method = method,
        lineCount = lines,
        characterCount = #sourceCode,
        source = sourceCode
    }
end

function DexEngine.teleportPlayer(targetStr, offsetY)
    offsetY = offsetY or 3.0
    local char = LocalPlayer.Character
    if not char then return { error = "LocalPlayer has no Character" } end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return { error = "HumanoidRootPart not found" } end

    local targetPos = nil

    local x, y, z = targetStr:match("([%-%d%.]+)%s*,%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)")
    if x and y and z then
        targetPos = Vector3.new(tonumber(x), tonumber(y) + offsetY, tonumber(z))
    end

    if not targetPos then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and (p.Name:lower() == targetStr:lower() or p.DisplayName:lower() == targetStr:lower()) then
                if p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                    targetPos = p.Character.HumanoidRootPart.Position + Vector3.new(0, offsetY, 0)
                    break
                end
            end
        end
    end

    if not targetPos then
        local inst, _ = resolvePath(targetStr)
        if inst then
            if inst:IsA("BasePart") then
                targetPos = inst.Position + Vector3.new(0, offsetY, 0)
            elseif inst:IsA("Model") then
                local cf, _ = inst:GetBoundingBox()
                targetPos = cf.Position + Vector3.new(0, offsetY, 0)
            end
        end
    end

    if not targetPos then
        for _, desc in ipairs(Workspace:GetDescendants()) do
            if desc.Name:lower() == targetStr:lower() then
                if desc:IsA("BasePart") then
                    targetPos = desc.Position + Vector3.new(0, offsetY, 0)
                    break
                elseif desc:IsA("Model") then
                    local cf, _ = desc:GetBoundingBox()
                    targetPos = cf.Position + Vector3.new(0, offsetY, 0)
                    break
                end
            end
        end
    end

    if not targetPos then
        return { error = "Could not find teleport target for: " .. tostring(targetStr) }
    end

    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    hrp.CFrame = CFrame.new(targetPos)

    return {
        status = "Teleported successfully",
        target = targetStr,
        newPosition = Serializer.serializeValue(targetPos)
    }
end

function DexEngine.getPlayers(includeBackpack)
    local list = {}
    local myChar = LocalPlayer.Character
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")

    for _, p in ipairs(Players:GetPlayers()) do
        local char = p.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        local pData = {
            name = p.Name,
            displayName = p.DisplayName,
            userId = p.UserId,
            accountAge = p.AccountAge,
            team = p.Team and p.Team.Name or "Neutral",
            isLocalPlayer = (p == LocalPlayer)
        }

        if hum then
            pData.health = math.round(hum.Health)
            pData.maxHealth = math.round(hum.MaxHealth)
        end

        if hrp then
            pData.position = Serializer.serializeValue(hrp.Position)
            if myHrp and p ~= LocalPlayer then
                pData.distance = math.round((hrp.Position - myHrp.Position).Magnitude * 10) / 10
            end
        end

        if includeBackpack and p.Backpack then
            local tools = {}
            for _, t in ipairs(p.Backpack:GetChildren()) do
                if t:IsA("Tool") then table.insert(tools, t.Name) end
            end
            if char then
                for _, t in ipairs(char:GetChildren()) do
                    if t:IsA("Tool") then table.insert(tools, t.Name .. " (Equipped)") end
                end
            end
            pData.inventory = tools
        end

        table.insert(list, pData)
    end
    return { playerCount = #list, players = list }
end

-- =====================================================================
-- 10. ADVANCED REMOTE SPY & NETWORK INTERCEPTOR (COBALT ENGINE)
-- =====================================================================
local RemoteSpyEngine = {
    Active = true,
    MaxLogs = 500,
    Stats = { Outgoing = 0, Incoming = 0 },
    BlockedRemotes = {}, -- [Instance] = true
    IgnoredRemotes = {}, -- [Instance] = true
    Listeners = {},
    Logs = {},
    AnticheatStatus = { Bypassed = false, Name = "None" }
}

-- Global bridge export
if getgenv then
    getgenv()._MCP_RemoteSpyEngine = RemoteSpyEngine
    getgenv()._MCP_RemoteLogs = RemoteSpyEngine.Logs
end

function DexEngine.bypassAnticheat()
    local bypassed = false
    local name = "None"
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
                bypassed = true
                name = "Adonis Anti-Cheat"
            end
        end
    end)

    RemoteSpyEngine.AnticheatStatus = { Bypassed = bypassed, Name = name }
    return { status = bypassed and ("Bypassed " .. name) or "No known anticheats detected", bypassed = bypassed, name = name }
end

local function recordRemoteLog(inst, className, method, direction, rawArgs, returnVal)
    if not inst or RemoteSpyEngine.IgnoredRemotes[inst] then return end

    if direction == "CLIENT -> SERVER" or direction == "Outgoing" then
        RemoteSpyEngine.Stats.Outgoing = RemoteSpyEngine.Stats.Outgoing + 1
    else
        RemoteSpyEngine.Stats.Incoming = RemoteSpyEngine.Stats.Incoming + 1
    end

    local callingScript = nil
    pcall(function()
        if getcallingscript then
            local s = getcallingscript()
            if typeof(s) == "Instance" then callingScript = s end
        end
    end)

    local line = nil
    local source = nil
    local isC = false
    local isExec = (checkcaller and checkcaller()) or false

    for level = 3, 8 do
        local fn, src, l = debug.info(level, "fsl")
        if fn and src and src ~= "[C]" then
            line = l
            source = src
            isC = (iscclosure and iscclosure(fn)) or false
            break
        end
    end

    local fullPath = inst:GetFullName()
    local serializedArgs = {}
    for _, a in ipairs(rawArgs or {}) do
        table.insert(serializedArgs, Serializer.serializeValue(a))
    end

    local logEntry = {
        id = #RemoteSpyEngine.Logs + 1,
        timestamp = os.date("%H:%M:%S"),
        unixTime = os.time(),
        name = inst.Name,
        className = className or inst.ClassName,
        method = method,
        direction = direction,
        path = fullPath,
        args = serializedArgs,
        rawArgs = rawArgs or {},
        argCount = #(rawArgs or {}),
        returnValue = returnVal and Serializer.serializeValue(returnVal) or nil,
        caller = {
            scriptPath = callingScript and callingScript:GetFullName() or "Unknown Script",
            line = line or 0,
            source = source or "N/A",
            isCClosure = isC,
            isExecutor = isExec
        },
        blocked = RemoteSpyEngine.BlockedRemotes[inst] == true
    }

    table.insert(RemoteSpyEngine.Logs, 1, logEntry)
    if #RemoteSpyEngine.Logs > RemoteSpyEngine.MaxLogs then
        table.remove(RemoteSpyEngine.Logs)
    end
end

local function setupRemoteInterception()
    -- Clear old listeners
    for _, conn in ipairs(RemoteSpyEngine.Listeners) do
        pcall(function() conn:Disconnect() end)
    end
    RemoteSpyEngine.Listeners = {}

    -- 1. Hook Incoming RemoteEvents
    local function hookRE(inst)
        if not (inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent")) then return end
        local ok, conn = pcall(function()
            return inst.OnClientEvent:Connect(function(...)
                if not RemoteSpyEngine.Active then return end
                recordRemoteLog(inst, inst.ClassName, "OnClientEvent", "SERVER -> CLIENT", { ... })
            end)
        end)
        if ok and conn then table.insert(RemoteSpyEngine.Listeners, conn) end
    end

    -- 2. Hook Incoming BindableEvents
    local function hookBE(inst)
        if not inst:IsA("BindableEvent") then return end
        local ok, conn = pcall(function()
            return inst.Event:Connect(function(...)
                if not RemoteSpyEngine.Active then return end
                recordRemoteLog(inst, "BindableEvent", "Event", "CLIENT -> CLIENT", { ... })
            end)
        end)
        if ok and conn then table.insert(RemoteSpyEngine.Listeners, conn) end
    end

    -- Initial scan
    for _, inst in ipairs(game:GetDescendants()) do
        if inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
            hookRE(inst)
        elseif inst:IsA("BindableEvent") then
            hookBE(inst)
        end
    end

    -- DescendantAdded listener
    local descConn = game.DescendantAdded:Connect(function(inst)
        if inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
            hookRE(inst)
        elseif inst:IsA("BindableEvent") then
            hookBE(inst)
        end
    end)
    table.insert(RemoteSpyEngine.Listeners, descConn)

    -- 3. Metamethod __namecall Hook (CLIENT -> SERVER)
    if hookmetamethod and getrawmetatable then
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            local args = { ... }

            if RemoteSpyEngine.Active and typeof(self) == "Instance" then
                if (method == "FireServer" or method == "fireServer") and (self:IsA("RemoteEvent") or self:IsA("UnreliableRemoteEvent")) then
                    if RemoteSpyEngine.BlockedRemotes[self] then return end
                    recordRemoteLog(self, self.ClassName, method, "CLIENT -> SERVER", args)
                elseif (method == "InvokeServer" or method == "invokeServer") and self:IsA("RemoteFunction") then
                    if RemoteSpyEngine.BlockedRemotes[self] then return end
                    recordRemoteLog(self, "RemoteFunction", method, "CLIENT -> SERVER", args)
                    local res = oldNamecall(self, ...)
                    recordRemoteLog(self, "RemoteFunction", "InvokeServer [Return]", "SERVER -> CLIENT", { res })
                    return res
                elseif (method == "Fire" or method == "fire") and self:IsA("BindableEvent") then
                    if RemoteSpyEngine.BlockedRemotes[self] then return end
                    recordRemoteLog(self, "BindableEvent", method, "CLIENT -> CLIENT", args)
                elseif (method == "Invoke" or method == "invoke") and self:IsA("BindableFunction") then
                    if RemoteSpyEngine.BlockedRemotes[self] then return end
                    recordRemoteLog(self, "BindableFunction", method, "CLIENT -> CLIENT", args)
                end
            end

            return oldNamecall(self, ...)
        end)
    end

    -- 4. Function Hooks for direct indexing
    if hookfunction then
        pcall(function()
            local rf = Instance.new("RemoteFunction")
            local re = Instance.new("RemoteEvent")

            local oldFire; oldFire = hookfunction(re.FireServer, function(self, ...)
                if RemoteSpyEngine.Active and typeof(self) == "Instance" and RemoteSpyEngine.BlockedRemotes[self] then return end
                if RemoteSpyEngine.Active and typeof(self) == "Instance" and (self:IsA("RemoteEvent") or self:IsA("UnreliableRemoteEvent")) then
                    recordRemoteLog(self, self.ClassName, "FireServer", "CLIENT -> SERVER", { ... })
                end
                return oldFire(self, ...)
            end)

            local oldInvoke; oldInvoke = hookfunction(rf.InvokeServer, function(self, ...)
                if RemoteSpyEngine.Active and typeof(self) == "Instance" and RemoteSpyEngine.BlockedRemotes[self] then return end
                if RemoteSpyEngine.Active and typeof(self) == "Instance" and self:IsA("RemoteFunction") then
                    recordRemoteLog(self, "RemoteFunction", "InvokeServer", "CLIENT -> SERVER", { ... })
                end
                return oldInvoke(self, ...)
            end)

            rf:Destroy()
            re:Destroy()
        end)
    end
end

-- Initialize on load
setupRemoteInterception()
pcall(DexEngine.bypassAnticheat)

function DexEngine.startRemoteListener(blockIgnored)
    RemoteSpyEngine.Active = true
    setupRemoteInterception()
    return { status = "Remote listener started", active = true, hookedListeners = #RemoteSpyEngine.Listeners }
end

function DexEngine.stopRemoteListener()
    RemoteSpyEngine.Active = false
    return { status = "Remote listener paused", active = false }
end

function DexEngine.getRemoteLogs(remoteName, className, direction, maxLogs, searchQuery)
    maxLogs = maxLogs or 50
    remoteName = remoteName and remoteName:lower() or nil
    className = className and className ~= "" and className or nil
    direction = direction and direction:upper() or "ALL"
    searchQuery = searchQuery and searchQuery:lower() or nil

    local filtered = {}
    for _, log in ipairs(RemoteSpyEngine.Logs) do
        if #filtered >= maxLogs then break end

        local match = true
        if remoteName and not log.name:lower():find(remoteName, 1, true) then
            match = false
        end
        if match and className and log.className ~= className then
            match = false
        end
        if match and direction ~= "ALL" then
            if direction == "OUTGOING" and not (log.direction == "CLIENT -> SERVER" or log.direction == "Outgoing") then
                match = false
            elseif direction == "INCOMING" and not (log.direction == "SERVER -> CLIENT" or log.direction == "Incoming") then
                match = false
            end
        end
        if match and searchQuery then
            local textMatch = log.name:lower():find(searchQuery, 1, true)
                or log.path:lower():find(searchQuery, 1, true)
                or log.method:lower():find(searchQuery, 1, true)
                or log.caller.scriptPath:lower():find(searchQuery, 1, true)
            if not textMatch then match = false end
        end

        if match then
            table.insert(filtered, {
                id = log.id,
                timestamp = log.timestamp,
                name = log.name,
                className = log.className,
                method = log.method,
                direction = log.direction,
                path = log.path,
                argCount = log.argCount,
                args = log.args,
                returnValue = log.returnValue,
                caller = log.caller,
                blocked = log.blocked
            })
        end
    end

    return {
        totalLogsCaptured = #RemoteSpyEngine.Logs,
        totalOutgoing = RemoteSpyEngine.Stats.Outgoing,
        totalIncoming = RemoteSpyEngine.Stats.Incoming,
        active = RemoteSpyEngine.Active,
        returnedCount = #filtered,
        logs = filtered
    }
end

function DexEngine.clearRemoteLogs()
    RemoteSpyEngine.Logs = {}
    if getgenv then getgenv()._MCP_RemoteLogs = RemoteSpyEngine.Logs end
    RemoteSpyEngine.Stats.Outgoing = 0
    RemoteSpyEngine.Stats.Incoming = 0
    return { status = "Cleared remote logs" }
end

function DexEngine.generateRemoteCode(logIndex, codeType)
    logIndex = logIndex or 1
    codeType = codeType or "call" -- "call" or "hook"

    local entry = nil
    for _, log in ipairs(RemoteSpyEngine.Logs) do
        if log.id == logIndex then
            entry = log
            break
        end
    end
    if not entry then
        entry = RemoteSpyEngine.Logs[1]
    end
    if not entry then
        return { error = "No remote log entry found at index " .. tostring(logIndex) }
    end

    local fullPath = entry.path or ('game:GetService("ReplicatedStorage").' .. entry.name)
    local argsFormatted = {}
    for _, arg in ipairs(entry.args or {}) do
        if type(arg) == "table" and arg.__type then
            table.insert(argsFormatted, tostring(arg.X or arg.Name or arg.Hex or ""))
        else
            table.insert(argsFormatted, HttpService:JSONEncode(arg))
        end
    end
    local argsStr = table.concat(argsFormatted, ", ")

    if codeType == "hook" then
        local hookCode = string.format([[-- Intercept & Modify %s
local oldNamecall; oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
    local method = getnamecallmethod()
    local args = {...}
    if self:GetFullName() == %s and (method == "%s" or method == "%s") then
        print("[Cobalt Hook] Intercepted %s", ...)
        -- Modify args or return custom response:
    end
    return oldNamecall(self, ...)
end)]], entry.name, SerializeString(fullPath), entry.method, entry.method:lower(), entry.name)

        return {
            logId = entry.id,
            remoteName = entry.name,
            codeType = "hook",
            code = hookCode
        }
    else
        local callCode
        if entry.className == "RemoteFunction" then
            callCode = string.format([[-- Invoke %s
local Remote = %s
local result = Remote:InvokeServer(%s)
print("Remote returned:", result)
]], entry.name, fullPath, argsStr)
        else
            callCode = string.format([[-- Fire %s
local Remote = %s
Remote:FireServer(%s)
]], entry.name, fullPath, argsStr)
        end

        return {
            logId = entry.id,
            remoteName = entry.name,
            codeType = "call",
            code = callCode
        }
    end
end

function DexEngine.blockRemote(path, blocked)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end
    if blocked == nil then blocked = true end

    RemoteSpyEngine.BlockedRemotes[inst] = blocked
    return {
        path = inst:GetFullName(),
        name = inst.Name,
        blocked = blocked,
        status = blocked and "Remote blocked from firing" or "Remote unblocked"
    }
end

function DexEngine.ignoreRemote(path, ignored)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end
    if ignored == nil then ignored = true end

    RemoteSpyEngine.IgnoredRemotes[inst] = ignored
    return {
        path = inst:GetFullName(),
        name = inst.Name,
        ignored = ignored,
        status = ignored and "Remote ignored from spy logging" or "Remote unignored"
    }
end

function DexEngine.replayRemote(logIndex)
    local entry = nil
    for _, log in ipairs(RemoteSpyEngine.Logs) do
        if log.id == logIndex then
            entry = log
            break
        end
    end
    if not entry then
        entry = RemoteSpyEngine.Logs[1]
    end
    if not entry then
        return { error = "No remote log entry found at index " .. tostring(logIndex) }
    end

    local inst, err = resolvePath(entry.path)
    if not inst then return { error = "Remote instance not found: " .. tostring(err) } end

    local cleanArgs = {}
    for _, a in ipairs(entry.rawArgs or {}) do
        table.insert(cleanArgs, a)
    end

    if entry.className == "RemoteFunction" then
        local ok, res = pcall(function()
            return inst:InvokeServer(table.unpack(cleanArgs))
        end)
        if not ok then return { error = "Replay InvokeServer failed: " .. tostring(res) } end
        return { status = "Replayed InvokeServer successfully", returnValue = Serializer.serializeValue(res) }
    elseif entry.className == "BindableFunction" then
        local ok, res = pcall(function()
            return inst:Invoke(table.unpack(cleanArgs))
        end)
        if not ok then return { error = "Replay Invoke failed: " .. tostring(res) } end
        return { status = "Replayed Invoke successfully", returnValue = Serializer.serializeValue(res) }
    elseif entry.className == "BindableEvent" then
        local ok, res = pcall(function()
            inst:Fire(table.unpack(cleanArgs))
        end)
        if not ok then return { error = "Replay Fire failed: " .. tostring(res) } end
        return { status = "Replayed Fire successfully" }
    else
        local ok, res = pcall(function()
            inst:FireServer(table.unpack(cleanArgs))
        end)
        if not ok then return { error = "Replay FireServer failed: " .. tostring(res) } end
        return { status = "Replayed FireServer successfully" }
    end
end

function DexEngine.listRemotes(parentPath, maxResults)
    local root, err = resolvePath(parentPath or "ReplicatedStorage")
    if not root then return { error = err } end

    maxResults = maxResults or 50
    local remotes = {}
    local descendants = root:GetDescendants()

    for _, inst in ipairs(descendants) do
        if #remotes >= maxResults then break end
        if inst:IsA("RemoteEvent") or inst:IsA("RemoteFunction") or inst:IsA("UnreliableRemoteEvent") then
            table.insert(remotes, {
                name = inst.Name,
                className = inst.ClassName,
                path = inst:GetFullName(),
                parent = inst.Parent and inst.Parent.Name or "nil",
                isBlocked = RemoteSpyEngine.BlockedRemotes[inst] == true,
                isIgnored = RemoteSpyEngine.IgnoredRemotes[inst] == true
            })
        end
    end

    return {
        root = root:GetFullName(),
        totalFound = #remotes,
        remotes = remotes
    }
end

function DexEngine.fireRemote(path, args, isInvoke)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    local cleanArgs = {}
    for i, a in ipairs(args or {}) do
        table.insert(cleanArgs, Serializer.deserializeValue(a))
    end

    if isInvoke or inst:IsA("RemoteFunction") then
        local ok, res = pcall(function()
            return inst:InvokeServer(table.unpack(cleanArgs))
        end)
        if not ok then return { error = "InvokeServer error: " .. tostring(res) } end
        return { status = "Invoked successfully", returnValue = Serializer.serializeValue(res) }
    else
        local ok, res = pcall(function()
            inst:FireServer(table.unpack(cleanArgs))
        end)
        if not ok then return { error = "FireServer error: " .. tostring(res) } end
        return { status = "Fired successfully" }
    end
end

function DexEngine.createInstance(className, parentPath, properties)
    local parent, err = resolvePath(parentPath or "Workspace")
    if not parent then return { error = err } end

    local ok, inst = pcall(Instance.new, className)
    if not ok or not inst then
        return { error = "Invalid ClassName for Instance.new: " .. tostring(className) }
    end

    for k, v in pairs(properties or {}) do
        pcall(function()
            inst[k] = Serializer.deserializeValue(v)
        end)
    end
    inst.Parent = parent

    return {
        status = "Created instance",
        name = inst.Name,
        className = inst.ClassName,
        path = inst:GetFullName()
    }
end

function DexEngine.destroyInstance(path)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end
    local name = inst.Name
    local fullName = inst:GetFullName()
    local ok, dErr = pcall(function() inst:Destroy() end)
    if not ok then return { error = "Failed to destroy: " .. tostring(dErr) } end
    return { status = "Destroyed instance", name = name, path = fullName }
end

function DexEngine.highlightInstance(path, fillColor, outlineColor, duration)
    local inst, err = resolvePath(path)
    if not inst then return { error = err } end

    duration = duration or 15.0
    local hl = Instance.new("Highlight")
    hl.Name = "DexHighlight_" .. inst.Name
    hl.FillColor = fillColor and Color3.fromHex(fillColor:gsub("#", "")) or Color3.fromRGB(0, 255, 0)
    hl.OutlineColor = outlineColor and Color3.fromHex(outlineColor:gsub("#", "")) or Color3.fromRGB(255, 255, 255)
    hl.FillTransparency = 0.4
    hl.OutlineTransparency = 0.1
    hl.Adornee = inst
    hl.Parent = CoreGui or LocalPlayer:WaitForChild("PlayerGui")

    task.delay(duration, function()
        pcall(function() hl:Destroy() end)
    end)

    return {
        status = "Highlighted instance",
        path = inst:GetFullName(),
        durationSeconds = duration
    }
end

function DexEngine.getNilInstances(classFilter, maxResults)
    if not getnil then
        return { error = "getnilinstances() is not supported by your executor" }
    end

    maxResults = maxResults or 30
    local nilList = getnil()
    local results = {}

    for _, inst in ipairs(nilList) do
        if #results >= maxResults then break end
        if typeof(inst) == "Instance" then
            if not classFilter or classFilter == "" or inst:IsA(classFilter) then
                table.insert(results, {
                    name = inst.Name,
                    className = inst.ClassName
                })
            end
        end
    end

    return { totalFound = #results, nilInstances = results }
end

function DexEngine.getGameInfo()
    return {
        placeId = game.PlaceId,
        gameId = game.GameId,
        jobId = game.JobId,
        placeVersion = game.PlaceVersion,
        serverTime = os.time(),
        playerCount = #Players:GetPlayers(),
        gravity = Workspace.Gravity,
        executor = get_executor(),
        localPlayer = {
            name = LocalPlayer.Name,
            displayName = LocalPlayer.DisplayName,
            userId = LocalPlayer.UserId
        }
    }
end

function DexEngine.executeScript(code)
    local logs = {}
    local customEnv = setmetatable({
        print = function(...)
            local args = {...}
            local strs = {}
            for i = 1, select("#", ...) do
                strs[i] = tostring(args[i])
            end
            table.insert(logs, "[PRINT] " .. table.concat(strs, " "))
        end,
        warn = function(...)
            local args = {...}
            local strs = {}
            for i = 1, select("#", ...) do
                strs[i] = tostring(args[i])
            end
            table.insert(logs, "[WARN] " .. table.concat(strs, " "))
        end
    }, { __index = getfenv() })

    local loader = loadstring or load
    if not loader then
        return { error = "loadstring is not supported in this environment" }
    end

    local chunk, compileErr = loader(code)
    if not chunk then
        return { error = "Compilation error: " .. tostring(compileErr) }
    end

    setfenv(chunk, customEnv)

    local startTime = os.clock()
    local ok, returnVal = pcall(chunk)
    local durationMs = math.round((os.clock() - startTime) * 1000 * 10) / 10

    if not ok then
        return {
            status = "Error",
            error = tostring(returnVal),
            logs = logs,
            executionTimeMs = durationMs
        }
    end

    return {
        status = "Success",
        returnValue = Serializer.serializeValue(returnVal),
        logs = logs,
        executionTimeMs = durationMs
    }
end

-- =====================================================================
-- DISPATCHER
-- =====================================================================
local function handleAction(action, params)
    HUD.flashActivity(action)
    
    -- Console & Performance
    if action == "get_console_logs" then
        return DexEngine.getConsoleLogs(params.log_type, params.search_query, params.max_logs)
    elseif action == "clear_console_logs" then
        return DexEngine.clearConsoleLogs()
    elseif action == "get_performance_stats" then
        return DexEngine.getPerformanceStats()
        
    -- Execution
    elseif action == "execute" then
        return DexEngine.executeScript(params.code or "")
        
    -- Explorer
    elseif action == "get_hierarchy" then
        return DexEngine.getHierarchy(params.path, params.max_children)
    elseif action == "find_parts" then
        return DexEngine.findParts(params.name_filter, params.class_name, params.parent_path, params.tag, params.max_results)
    elseif action == "clone_instance" then
        return DexEngine.cloneInstance(params.path, params.new_parent_path, params.new_name)
    elseif action == "rename_instance" then
        return DexEngine.renameInstance(params.path, params.new_name)
    elseif action == "reparent_instance" then
        return DexEngine.reparentInstance(params.path, params.new_parent_path)
    elseif action == "clear_children" then
        return DexEngine.clearChildren(params.path)
    elseif action == "get_instance_path" then
        return DexEngine.getInstancePath(params.path)
        
    -- Attributes & Tags
    elseif action == "set_attribute" then
        return DexEngine.setAttribute(params.path, params.attribute_name, params.value)
    elseif action == "get_attributes" then
        return DexEngine.getAttributes(params.path)
    elseif action == "add_tag" then
        return DexEngine.addTag(params.path, params.tag)
    elseif action == "remove_tag" then
        return DexEngine.removeTag(params.path, params.tag)
    elseif action == "get_tagged_instances" then
        return DexEngine.getTaggedInstances(params.tag, params.max_results)
        
    -- 3D Locator & Properties
    elseif action == "get_part_location" then
        return DexEngine.getPartLocation(params.identifier)
    elseif action == "get_properties" then
        return DexEngine.getProperties(params.path, params.property_names)
    elseif action == "set_properties" then
        return DexEngine.setProperties(params.path, params.properties)
        
    -- Scripts & Decompiler
    elseif action == "list_scripts" then
        return DexEngine.listScripts(params.parent_path, params.script_type, params.max_results)
    elseif action == "decompile_script" then
        return DexEngine.decompileScript(params.path)
    elseif action == "require_module" then
        return DexEngine.requireModule(params.path)
        
    -- Debug & Env
    elseif action == "get_running_scripts" then
        return DexEngine.getRunningScripts(params.max_results)
    elseif action == "get_loaded_modules" then
        return DexEngine.getLoadedModules(params.max_results)
    elseif action == "get_env" then
        return DexEngine.getEnv(params.env_type, params.search_key)
    elseif action == "save_instance" then
        return DexEngine.saveInstance(params.path, params.options)
        
    -- Interactions
    elseif action == "fire_click_detector" then
        return DexEngine.fireClickDetector(params.path, params.distance)
    elseif action == "fire_proximity_prompt" then
        return DexEngine.fireProximityPrompt(params.path)
    elseif action == "fire_touch_interest" then
        return DexEngine.fireTouchInterest(params.part1, params.part2)
    elseif action == "get_connections" then
        return DexEngine.getConnections(params.path, params.event_name)
        
    -- Player & Teleport
    elseif action == "teleport_player" then
        return DexEngine.teleportPlayer(params.target, params.offset_y)
    elseif action == "get_players" then
        return DexEngine.getPlayers(params.include_backpack)
        
    -- Remotes, Interception & Remote Spy
    elseif action == "list_remotes" then
        return DexEngine.listRemotes(params.parent_path, params.max_results)
    elseif action == "fire_remote" then
        return DexEngine.fireRemote(params.path, params.args, params.is_invoke)
    elseif action == "start_remote_listener" then
        return DexEngine.startRemoteListener(params.block_ignored)
    elseif action == "stop_remote_listener" then
        return DexEngine.stopRemoteListener()
    elseif action == "get_remote_logs" then
        return DexEngine.getRemoteLogs(params.remote_name, params.class_name, params.direction, params.max_logs, params.search_query)
    elseif action == "clear_remote_logs" then
        return DexEngine.clearRemoteLogs()
    elseif action == "generate_remote_code" then
        return DexEngine.generateRemoteCode(params.log_index, params.code_type)
    elseif action == "block_remote" then
        return DexEngine.blockRemote(params.path, params.blocked ~= false)
    elseif action == "unblock_remote" then
        return DexEngine.blockRemote(params.path, false)
    elseif action == "ignore_remote" then
        return DexEngine.ignoreRemote(params.path, params.ignored ~= false)
    elseif action == "unignore_remote" then
        return DexEngine.ignoreRemote(params.path, false)
    elseif action == "replay_remote" then
        return DexEngine.replayRemote(params.log_index)
    elseif action == "bypass_anticheat" then
        return DexEngine.bypassAnticheat()
    elseif action == "create_instance" then
        return DexEngine.createInstance(params.class_name, params.parent_path, params.properties)
    elseif action == "destroy_instance" then
        return DexEngine.destroyInstance(params.path)
    elseif action == "highlight_instance" then
        return DexEngine.highlightInstance(params.path, params.fill_color, params.outline_color, params.duration)
    elseif action == "get_nil_instances" then
        return DexEngine.getNilInstances(params.class_filter, params.max_results)
    elseif action == "get_game_info" then
        return DexEngine.getGameInfo()
    else
        return { error = "Unknown RPC action: " .. tostring(action) }
    end
end

-- =====================================================================
-- WEBSOCKET & HTTP NETWORK CLIENT LOOPS
-- =====================================================================
local function collectClientInfo()
    local fps = 60
    local ping = 0
    pcall(function()
        fps = math.round(Workspace:GetRealPhysicsFPS())
        ping = math.round(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
    end)

    return {
        player_name = LocalPlayer.Name,
        user_id = LocalPlayer.UserId,
        place_id = game.PlaceId,
        place_name = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId).Name or "Roblox Game",
        job_id = game.JobId,
        executor_name = get_executor(),
        fps = fps,
        ping = ping
    }
end

local function runWebSocketClient(targetWsUrl)
    local wsConstructor = WebSocket and WebSocket.connect or (syn and syn.websocket and syn.websocket.connect)
    if not wsConstructor then
        return false, "WebSocket constructor unavailable"
    end

    local ws
    local ok, err = pcall(function()
        ws = wsConstructor(targetWsUrl)
    end)
    if not ok or not ws then
        return false, "WebSocket connect failed: " .. tostring(err)
    end

    ConnectionManager.ActiveSocket = ws
    ConnectionManager.IsConnected = true
    HUD.setConnected(true, "WS: " .. targetWsUrl:gsub("^wss?://", ""):gsub("/ws$", ""))

    pcall(function()
        ws:Send(HttpService:JSONEncode({
            type = "handshake",
            data = collectClientInfo()
        }))
    end)

    local running = true
    task.spawn(function()
        while running and ConnectionManager.IsConnected do
            task.wait(4)
            pcall(function()
                ws:Send(HttpService:JSONEncode({
                    type = "heartbeat",
                    data = collectClientInfo()
                }))
            end)
        end
    end)

    ws.OnMessage:Connect(function(msgStr)
        task.spawn(function()
            local msg = HttpService:JSONDecode(msgStr)
            if msg.action and msg.id then
                local res = handleAction(msg.action, msg.params or {})
                local reply = {
                    type = "response",
                    id = msg.id
                }
                if res and res.error then
                    reply.error = res.error
                else
                    reply.result = res
                end
                pcall(function()
                    ws:Send(HttpService:JSONEncode(reply))
                end)
            end
        end)
    end)

    ws.OnClose:Connect(function()
        running = false
        ConnectionManager.IsConnected = false
        ConnectionManager.ActiveSocket = nil
        HUD.setConnected(false, "WebSocket Closed")
    end)

    return true
end

local function runHttpPollingClient(targetHttpUrl)
    local clientId = "http_" .. LocalPlayer.UserId .. "_" .. HttpService:GenerateGUID(false):sub(1, 6)
    ConnectionManager.PollActive = true
    ConnectionManager.IsConnected = true
    HUD.setConnected(true, "HTTP: " .. targetHttpUrl:gsub("^https?://", ""))

    task.spawn(function()
        while ConnectionManager.PollActive do
            local pollPayload = {
                client_id = clientId,
                info = collectClientInfo()
            }

            local response = nil
            local ok, postErr = pcall(function()
                if req then
                    local r = req({
                        Url = targetHttpUrl .. "/poll",
                        Method = "POST",
                        Headers = { ["Content-Type"] = "application/json" },
                        Body = HttpService:JSONEncode(pollPayload)
                    })
                    response = HttpService:JSONDecode(r.Body)
                end
            end)

            if ok and response then
                HUD.setConnected(true, "HTTP: " .. targetHttpUrl:gsub("^https?://", ""))
                if response.has_command and response.command then
                    local cmd = response.command
                    task.spawn(function()
                        local res = handleAction(cmd.action, cmd.params or {})
                        local reply = {
                            id = cmd.id
                        }
                        if res and res.error then
                            reply.error = res.error
                        else
                            reply.result = res
                        end

                        pcall(function()
                            if req then
                                req({
                                    Url = targetHttpUrl .. "/response",
                                    Method = "POST",
                                    Headers = { ["Content-Type"] = "application/json" },
                                    Body = HttpService:JSONEncode(reply)
                                })
                            end
                        end)
                    end)
                end
            else
                HUD.setConnected(false, "Bridge Unreachable")
                task.wait(3)
            end
            task.wait(0.2)
        end
    end)
end

function ConnectionManager.disconnect()
    ConnectionManager.IsConnected = false
    ConnectionManager.PollActive = false
    if ConnectionManager.ActiveSocket then
        pcall(function() ConnectionManager.ActiveSocket:Close() end)
        ConnectionManager.ActiveSocket = nil
    end
    HUD.setConnected(false, "Disconnected")
end

function ConnectionManager.startConnection(httpUrl, wsUrl)
    ConnectionManager.disconnect()
    ConnectionManager.CurrentHttpUrl = httpUrl
    ConnectionManager.CurrentWsUrl = wsUrl

    local hostPort = httpUrl:gsub("^https?://", "")
    HUD.setConnected(false, "Connecting: " .. hostPort)

    task.spawn(function()
        print("[RBXMCP] Attempting WebSocket connection to " .. wsUrl .. "...")
        local wsOk, wsErr = runWebSocketClient(wsUrl)
        if not wsOk then
            print("[RBXMCP] WebSocket unavailable (" .. tostring(wsErr) .. "), using HTTP Long-Polling on " .. httpUrl .. "...")
            runHttpPollingClient(httpUrl)
        else
            print("[RBXMCP] Connected via WebSocket successfully to " .. wsUrl)
        end
    end)
end

-- =====================================================================
-- INTERACTIVE CONNECT MODAL GUI
-- =====================================================================
function ConnectionManager.showConnectModal(initialUrl)
    if ConnectionManager.ConnectModal then
        pcall(function() ConnectionManager.ConnectModal:Destroy() end)
        ConnectionManager.ConnectModal = nil
    end

    initialUrl = initialUrl or ConnectionManager.CurrentHttpUrl or string.format("http://%s:%d", DEFAULT_HOST, DEFAULT_PORT)

    local modalGui = Instance.new("ScreenGui")
    modalGui.Name = "RBXMCP_ConnectModal"
    modalGui.ResetOnSpawn = false
    pcall(function()
        if syn and syn.protect_gui then syn.protect_gui(modalGui) end
    end)
    modalGui.Parent = guiParent
    ConnectionManager.ConnectModal = modalGui

    local frame = Instance.new("Frame")
    frame.Name = "Card"
    frame.Size = UDim2.new(0, 430, 0, 240)
    frame.Position = UDim2.new(0.5, -215, 0.45, -120)
    frame.BackgroundColor3 = Color3.fromRGB(15, 18, 26)
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Draggable = true
    frame.Parent = modalGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(0, 210, 255)
    stroke.Thickness = 1.5
    stroke.Parent = frame

    -- Top Header
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 36)
    header.BackgroundColor3 = Color3.fromRGB(22, 28, 40)
    header.BorderSizePixel = 0
    header.Parent = frame

    local hCorner = Instance.new("UICorner")
    hCorner.CornerRadius = UDim.new(0, 10)
    hCorner.Parent = header

    local title = Instance.new("TextLabel")
    title.Text = "⚡ Connect to RBX Dex MCP Server"
    title.Font = Enum.Font.GothamBold
    title.TextSize = 13
    title.TextColor3 = Color3.fromRGB(0, 225, 255)
    title.Position = UDim2.new(0, 12, 0, 0)
    title.Size = UDim2.new(1, -50, 1, 0)
    title.BackgroundTransparency = 1
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local closeBtn = Instance.new("TextButton")
    closeBtn.Text = "✕"
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 14
    closeBtn.TextColor3 = Color3.fromRGB(255, 95, 95)
    closeBtn.Position = UDim2.new(1, -32, 0, 6)
    closeBtn.Size = UDim2.new(0, 24, 0, 24)
    closeBtn.BackgroundColor3 = Color3.fromRGB(35, 25, 35)
    closeBtn.BorderSizePixel = 0
    closeBtn.Parent = header

    local closeCorner = Instance.new("UICorner")
    closeCorner.CornerRadius = UDim.new(0, 6)
    closeCorner.Parent = closeBtn
    closeBtn.MouseButton1Click:Connect(function()
        modalGui:Destroy()
        ConnectionManager.ConnectModal = nil
    end)

    -- Subtitle
    local subText = Instance.new("TextLabel")
    subText.Text = "Type or confirm the server URL where start.py is running:"
    subText.Font = Enum.Font.Gotham
    subText.TextSize = 11.5
    subText.TextColor3 = Color3.fromRGB(160, 175, 200)
    subText.Position = UDim2.new(0, 14, 0, 44)
    subText.Size = UDim2.new(1, -28, 0, 20)
    subText.BackgroundTransparency = 1
    subText.TextXAlignment = Enum.TextXAlignment.Left
    subText.Parent = frame

    -- URL Input Box Container
    local inputContainer = Instance.new("Frame")
    inputContainer.Size = UDim2.new(1, -28, 0, 36)
    inputContainer.Position = UDim2.new(0, 14, 0, 70)
    inputContainer.BackgroundColor3 = Color3.fromRGB(22, 28, 40)
    inputContainer.BorderSizePixel = 0
    inputContainer.Parent = frame

    local inCorner = Instance.new("UICorner")
    inCorner.CornerRadius = UDim.new(0, 6)
    inCorner.Parent = inputContainer

    local inStroke = Instance.new("UIStroke")
    inStroke.Color = Color3.fromRGB(45, 60, 85)
    inStroke.Thickness = 1.2
    inStroke.Parent = inputContainer

    local urlBox = Instance.new("TextBox")
    urlBox.Text = initialUrl
    urlBox.PlaceholderText = "http://127.0.0.1:8765"
    urlBox.Font = Enum.Font.Code
    urlBox.TextSize = 12.5
    urlBox.TextColor3 = Color3.fromRGB(240, 245, 255)
    urlBox.PlaceholderColor3 = Color3.fromRGB(110, 125, 150)
    urlBox.Position = UDim2.new(0, 10, 0, 0)
    urlBox.Size = UDim2.new(1, -20, 1, 0)
    urlBox.BackgroundTransparency = 1
    urlBox.TextXAlignment = Enum.TextXAlignment.Left
    urlBox.ClearTextOnFocus = false
    urlBox.Parent = inputContainer

    -- Status Feedback Label
    local statusLabel = Instance.new("TextLabel")
    statusLabel.Text = "Ready to connect. Click 'Connect & Test' to verify."
    statusLabel.Font = Enum.Font.GothamMedium
    statusLabel.TextSize = 11
    statusLabel.TextColor3 = Color3.fromRGB(150, 175, 205)
    statusLabel.Position = UDim2.new(0, 14, 0, 114)
    statusLabel.Size = UDim2.new(1, -28, 0, 32)
    statusLabel.BackgroundTransparency = 1
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.TextWrapped = true
    statusLabel.RichText = true
    statusLabel.Parent = frame

    -- Presets & Connect Row
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -28, 0, 34)
    row.Position = UDim2.new(0, 14, 0, 156)
    row.BackgroundTransparency = 1
    row.Parent = frame

    local function createButton(text, posX, width, bgColor, textColor)
        local btn = Instance.new("TextButton")
        btn.Text = text
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.TextColor3 = textColor or Color3.fromRGB(240, 245, 255)
        btn.BackgroundColor3 = bgColor or Color3.fromRGB(30, 40, 58)
        btn.BorderSizePixel = 0
        btn.Position = UDim2.new(0, posX, 0, 0)
        btn.Size = UDim2.new(0, width, 1, 0)
        btn.Parent = row

        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 6)
        c.Parent = btn
        return btn
    end

    local btnLocal = createButton("🏠 Localhost", 0, 95, Color3.fromRGB(32, 42, 60))
    local btnLan = createButton("📱 Injected LAN", 102, 105, Color3.fromRGB(32, 42, 60))
    local btnConnect = createButton("⚡ Connect & Test", 214, 188, Color3.fromRGB(0, 160, 230), Color3.fromRGB(255, 255, 255))

    btnLocal.MouseButton1Click:Connect(function()
        urlBox.Text = "http://127.0.0.1:8765"
    end)

    btnLan.MouseButton1Click:Connect(function()
        urlBox.Text = string.format("http://%s:%d", DEFAULT_HOST, DEFAULT_PORT)
    end)

    local isTesting = false
    local function executeConnectTest()
        if isTesting then return end
        isTesting = true
        btnConnect.Text = "⏳ Testing..."
        btnConnect.BackgroundColor3 = Color3.fromRGB(210, 150, 20)

        local rawInput = urlBox.Text
        local targetHttp, targetWs = normalizeServerUrl(rawInput)
        statusLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
        statusLabel.Text = string.format("⏳ Testing connection to %s/status ...", targetHttp)

        task.spawn(function()
            local success, detail = testServerConnection(targetHttp)
            if success then
                statusLabel.TextColor3 = Color3.fromRGB(0, 230, 118)
                statusLabel.Text = string.format("✅ Server verified online! Connecting to %s ...", targetHttp)
                btnConnect.Text = "✅ Connected!"
                btnConnect.BackgroundColor3 = Color3.fromRGB(0, 180, 80)

                if getgenv then
                    getgenv()._RBXMCP_SAVED_URL = targetHttp
                end

                ConnectionManager.startConnection(targetHttp, targetWs)

                task.delay(0.6, function()
                    pcall(function()
                        if modalGui and modalGui.Parent then modalGui:Destroy() end
                        ConnectionManager.ConnectModal = nil
                    end)
                end)
            else
                statusLabel.TextColor3 = Color3.fromRGB(255, 82, 82)
                statusLabel.Text = string.format("❌ Connection failed! Error: %s", tostring(detail))
                btnConnect.Text = "⚡ Retry Connection"
                btnConnect.BackgroundColor3 = Color3.fromRGB(220, 50, 50)
                isTesting = false
            end
        end)
    end

    btnConnect.MouseButton1Click:Connect(executeConnectTest)
    urlBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then
            executeConnectTest()
        end
    end)

    -- Auto-test prefilled URL in background
    task.spawn(function()
        task.wait(0.2)
        local initialHttp, _ = normalizeServerUrl(initialUrl)
        local ok, _ = testServerConnection(initialHttp)
        if ok then
            statusLabel.TextColor3 = Color3.fromRGB(0, 220, 180)
            statusLabel.Text = "🟢 Server detected on " .. initialHttp .. ". Click 'Connect & Test' to start!"
        end
    end)
end

-- =====================================================================
-- INITIALIZATION ENTRYPOINT
-- =====================================================================
task.spawn(function()
    print("[RBXMCP] Displaying Connect GUI Prompt...")
    ConnectionManager.showConnectModal(SAVED_URL)
end)
