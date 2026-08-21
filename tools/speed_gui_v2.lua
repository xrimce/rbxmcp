local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = nil
pcall(function() CoreGui = game:GetService("CoreGui") end)

local LocalPlayer = Players.LocalPlayer
local guiParent = CoreGui or LocalPlayer:WaitForChild("PlayerGui")

-- Clean up any previous loops and GUIs
if getgenv and getgenv()._MCP_AFK_Loops then
    for _, l in pairs(getgenv()._MCP_AFK_Loops) do
        pcall(function() l:Disconnect() end)
    end
    getgenv()._MCP_AFK_Loops = {}
end

pcall(function()
    if guiParent:FindFirstChild("RBXMCP_SpeedEscapeGUI") then
        guiParent.RBXMCP_SpeedEscapeGUI:Destroy()
    end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RBXMCP_SpeedEscapeGUI"
screenGui.ResetOnSpawn = false
pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(screenGui) end
end)
screenGui.Parent = guiParent

local FULL_HEIGHT = 310
local MIN_HEIGHT = 36
local isMinimized = false
local afkFarmActive = true

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
local treadmillPos = Vector3.new(18, 14, -42)
local activeLoops = {}

-- Main Farm Engine: Keeps player on treadmill and feeds movement + remote step signals
local lastTick = 0
local farmLoop = RunService.Heartbeat:Connect(function()
    if not afkFarmActive then return end
    
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    
    if hum and hrp and hum.Health > 0 then
        -- Keep player grounded on treadmill
        local horizontalDist = (Vector2.new(hrp.Position.X, hrp.Position.Z) - Vector2.new(treadmillPos.X, treadmillPos.Z)).Magnitude
        if horizontalDist > 4.5 then
            hrp.CFrame = CFrame.new(treadmillPos)
            if remotes and remotes:FindFirstChild("TreadmillSignal") then
                pcall(function() remotes.TreadmillSignal:FireServer(true) end)
            end
        end
        
        -- Run forward continuously
        hum:Move(Vector3.new(0, 0, -1), true)
        
        local now = os.clock()
        if now - lastTick >= 0.15 then
            lastTick = now
            if remotes then
                if remotes:FindFirstChild("PersonalTreadmillStep") then
                    pcall(function() remotes.PersonalTreadmillStep:FireServer() end)
                end
                if remotes:FindFirstChild("UpdateSpeed") then
                    pcall(function() remotes.UpdateSpeed:FireServer("Walking") end)
                end
            end
        end
    end
end)
table.insert(activeLoops, farmLoop)

if getgenv then
    getgenv()._MCP_AFK_Loops = activeLoops
end

-- Teleport onto treadmill initially
pcall(function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        hrp.CFrame = CFrame.new(treadmillPos)
        if remotes and remotes:FindFirstChild("TreadmillSignal") then
            pcall(function() remotes.TreadmillSignal:FireServer(true) end)
        end
    end
end)

-- Main Draggable Window
local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.new(0, 280, 0, FULL_HEIGHT)
mainFrame.Position = UDim2.new(0.5, -140, 0.35, -155)
mainFrame.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.ClipsDescendants = true
mainFrame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = mainFrame

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(0, 220, 255)
stroke.Thickness = 1.5
stroke.Parent = mainFrame

-- Title Bar
local titleBar = Instance.new("Frame")
titleBar.Name = "TitleBar"
titleBar.Size = UDim2.new(1, 0, 0, 36)
titleBar.BackgroundColor3 = Color3.fromRGB(26, 34, 48)
titleBar.BorderSizePixel = 0
titleBar.Parent = mainFrame

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 10)
titleCorner.Parent = titleBar

local titleFix = Instance.new("Frame")
titleFix.Name = "TitleFix"
titleFix.Size = UDim2.new(1, 0, 0, 10)
titleFix.Position = UDim2.new(0, 0, 1, -10)
titleFix.BackgroundColor3 = Color3.fromRGB(26, 34, 48)
titleFix.BorderSizePixel = 0
titleFix.Parent = titleBar

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "Title"
titleLabel.Text = "⚡ +1 Speed AFK Auto-Farm"
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 13
titleLabel.TextColor3 = Color3.fromRGB(0, 230, 255)
titleLabel.Position = UDim2.new(0, 12, 0, 0)
titleLabel.Size = UDim2.new(1, -75, 1, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = titleBar

local minBtn = Instance.new("TextButton")
minBtn.Name = "MinBtn"
minBtn.Text = "-"
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 16
minBtn.TextColor3 = Color3.fromRGB(220, 230, 245)
minBtn.BackgroundColor3 = Color3.fromRGB(45, 55, 75)
minBtn.Position = UDim2.new(1, -54, 0, 6)
minBtn.Size = UDim2.new(0, 22, 0, 22)
minBtn.BorderSizePixel = 0
minBtn.Parent = titleBar

local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim.new(0, 6)
minCorner.Parent = minBtn

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "CloseBtn"
closeBtn.Text = "X"
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 13
closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBtn.BackgroundColor3 = Color3.fromRGB(220, 50, 50)
closeBtn.Position = UDim2.new(1, -28, 0, 6)
closeBtn.Size = UDim2.new(0, 22, 0, 22)
closeBtn.BorderSizePixel = 0
closeBtn.Parent = titleBar

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn

closeBtn.MouseButton1Click:Connect(function()
    for _, l in ipairs(activeLoops) do pcall(function() l:Disconnect() end) end
    screenGui:Destroy()
end)

-- Content Area
local content = Instance.new("Frame")
content.Name = "Content"
content.Size = UDim2.new(1, -20, 0, 260)
content.Position = UDim2.new(0, 10, 0, 44)
content.BackgroundTransparency = 1
content.Parent = mainFrame

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = content

local function createButton(text, color, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 30)
    btn.Text = text
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 12
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.BackgroundColor3 = color
    btn.BorderSizePixel = 0
    btn.Parent = content

    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(0, 6)
    btnCorner.Parent = btn

    btn.MouseButton1Click:Connect(callback)
    return btn
end

-- 1. AFK Auto-Farm Toggle
local toggleFarmBtn = createButton("⚡ AFK Auto-Speed Farm: ON", Color3.fromRGB(0, 180, 100), function() end)
toggleFarmBtn.MouseButton1Click:Connect(function()
    afkFarmActive = not afkFarmActive
    toggleFarmBtn.Text = "⚡ AFK Auto-Speed Farm: " .. (afkFarmActive and "ON" or "OFF")
    toggleFarmBtn.BackgroundColor3 = afkFarmActive and Color3.fromRGB(0, 180, 100) or Color3.fromRGB(60, 70, 85)
    
    if afkFarmActive then
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            hrp.CFrame = CFrame.new(treadmillPos)
            if remotes and remotes:FindFirstChild("TreadmillSignal") then
                pcall(function() remotes.TreadmillSignal:FireServer(true) end)
            end
        end
    else
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum:Move(Vector3.zero, false) end
    end
end)

-- 2. Teleport to Treadmill Button
createButton("🏃 Teleport to Spawn Treadmill", Color3.fromRGB(0, 140, 220), function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        hrp.CFrame = CFrame.new(treadmillPos)
        if remotes and remotes:FindFirstChild("TreadmillSignal") then
            pcall(function() remotes.TreadmillSignal:FireServer(true) end)
        end
    end
end)

-- 3. WalkSpeed Boost Button (+50)
createButton("🚀 Boost WalkSpeed (+50)", Color3.fromRGB(230, 120, 0), function()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = hum.WalkSpeed + 50
    end
end)

-- 4. JumpPower Boost Button (+40)
createButton("🦘 Boost Jump (+40)", Color3.fromRGB(180, 70, 220), function()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.UseJumpPower = true
        hum.JumpPower = hum.JumpPower + 40
    end
end)

-- 5. Real-Time Stats Display Box
local statsLabel = Instance.new("TextLabel")
statsLabel.Size = UDim2.new(1, 0, 0, 48)
statsLabel.BackgroundColor3 = Color3.fromRGB(12, 16, 24)
statsLabel.BorderSizePixel = 0
statsLabel.Font = Enum.Font.Gotham
statsLabel.TextSize = 10.5
statsLabel.TextColor3 = Color3.fromRGB(200, 230, 255)
statsLabel.Text = "• Current Speed: Loading...\n• Status: AFK Farm Active"
statsLabel.TextXAlignment = Enum.TextXAlignment.Left
statsLabel.TextYAlignment = Enum.TextYAlignment.Center
statsLabel.Parent = content

local statsCorner = Instance.new("UICorner")
statsCorner.CornerRadius = UDim.new(0, 6)
statsCorner.Parent = statsLabel

local statsPad = Instance.new("UIPadding")
statsPad.PaddingLeft = UDim.new(0, 10)
statsPad.Parent = statsLabel

-- Live Stats Updater
task.spawn(function()
    while screenGui.Parent do
        local sp = LocalPlayer.leaderstats and LocalPlayer.leaderstats:FindFirstChild("Speed") and LocalPlayer.leaderstats.Speed.Value or "0"
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local ws = hum and math.round(hum.WalkSpeed) or 16
        statsLabel.Text = string.format("• Leaderstat Speed: %s\n• WalkSpeed: %d | JumpPower: %d\n• AFK Auto-Farm: %s", tostring(sp), ws, hum and hum.JumpPower or 50, afkFarmActive and "ACTIVE (Farming Speed)" or "PAUSED")
        task.wait(0.5)
    end
end)

-- Minimize toggle
minBtn.MouseButton1Click:Connect(function()
    isMinimized = not isMinimized
    local targetHeight = isMinimized and MIN_HEIGHT or FULL_HEIGHT
    minBtn.Text = isMinimized and "+" or "-"

    if isMinimized then
        content.Visible = false
        titleFix.Visible = false
    end

    local tween = TweenService:Create(mainFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 280, 0, targetHeight)
    })
    tween:Play()

    if not isMinimized then
        tween.Completed:Connect(function()
            if not isMinimized then
                content.Visible = true
                titleFix.Visible = true
            end
        end)
    end
end)

-- Draggable Logic
local dragging = false
local dragInput, dragStart, startPos

local function update(input)
    local delta = input.Position - dragStart
    local targetPos = UDim2.new(
        startPos.X.Scale,
        startPos.X.Offset + delta.X,
        startPos.Y.Scale,
        startPos.Y.Offset + delta.Y
    )
    TweenService:Create(mainFrame, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Position = targetPos
    }):Play()
end

titleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = mainFrame.Position

        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

titleBar.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        update(input)
    end
end)

return "AFK Speed Farmer V2 Active on " .. LocalPlayer.Name
