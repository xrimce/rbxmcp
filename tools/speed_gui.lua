local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = nil
pcall(function() CoreGui = game:GetService("CoreGui") end)

local LocalPlayer = Players.LocalPlayer
local guiParent = CoreGui or LocalPlayer:WaitForChild("PlayerGui")

-- Clean up any existing auto-speed loop or GUI
if getgenv and getgenv()._MCP_SpeedFarmLoop then
    pcall(function() getgenv()._MCP_SpeedFarmLoop:Disconnect() end)
    getgenv()._MCP_SpeedFarmLoop = nil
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

local FULL_HEIGHT = 285
local MIN_HEIGHT = 36
local isMinimized = false
local autoSpeedActive = true

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
local updateSpeedRemote = remotes and remotes:FindFirstChild("UpdateSpeed")
local treadmillStepRemote = remotes and remotes:FindFirstChild("PersonalTreadmillStep")

-- Background Auto Speed Loop (Gains speed while standing still)
local lastStepTime = 0
local speedLoop = RunService.Heartbeat:Connect(function()
    if not autoSpeedActive then return end
    
    local now = os.clock()
    if now - lastStepTime >= 0.22 then
        lastStepTime = now
        
        -- 1. Fire UpdateSpeed Walking
        if updateSpeedRemote then
            pcall(function() updateSpeedRemote:FireServer("Walking") end)
        end
        
        -- 2. Fire Personal Treadmill Step
        if treadmillStepRemote then
            pcall(function() treadmillStepRemote:FireServer() end)
        end
    end
end)

if getgenv then
    getgenv()._MCP_SpeedFarmLoop = speedLoop
end

-- Main Draggable Window
local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.new(0, 280, 0, FULL_HEIGHT)
mainFrame.Position = UDim2.new(0.5, -140, 0.35, -140)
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
titleBar.BackgroundColor3 = Color3.fromRGB(26, 32, 46)
titleBar.BorderSizePixel = 0
titleBar.Parent = mainFrame

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 10)
titleCorner.Parent = titleBar

local titleFix = Instance.new("Frame")
titleFix.Name = "TitleFix"
titleFix.Size = UDim2.new(1, 0, 0, 10)
titleFix.Position = UDim2.new(0, 0, 1, -10)
titleFix.BackgroundColor3 = Color3.fromRGB(26, 32, 46)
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
    if speedLoop then pcall(function() speedLoop:Disconnect() end) end
    screenGui:Destroy()
end)

-- Content Area
local content = Instance.new("Frame")
content.Name = "Content"
content.Size = UDim2.new(1, -20, 0, 235)
content.Position = UDim2.new(0, 10, 0, 44)
content.BackgroundTransparency = 1
content.Parent = mainFrame

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 7)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = content

local function createButton(text, color, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 31)
    btn.Text = text
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 12.5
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

-- 1. Auto Speed Toggle (Gain Speed while standing still)
local toggleSpeedBtn = createButton("⚡ Gain Speed (No Movement): ON", Color3.fromRGB(0, 180, 100), function() end)
toggleSpeedBtn.MouseButton1Click:Connect(function()
    autoSpeedActive = not autoSpeedActive
    toggleSpeedBtn.Text = "⚡ Gain Speed (No Movement): " .. (autoSpeedActive and "ON" or "OFF")
    toggleSpeedBtn.BackgroundColor3 = autoSpeedActive and Color3.fromRGB(0, 180, 100) or Color3.fromRGB(60, 70, 85)
end)

-- 2. Teleport to Spawn Free Treadmill
createButton("🏃 Teleport onto Spawn Treadmill", Color3.fromRGB(0, 140, 220), function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        hrp.CFrame = CFrame.new(Vector3.new(18, 14, -42))
    end
end)

-- 3. WalkSpeed Boost Button
createButton("🚀 Boost WalkSpeed (+50)", Color3.fromRGB(230, 120, 0), function()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = hum.WalkSpeed + 50
    end
end)

-- 4. Live Speed Stats Label
local statsLabel = Instance.new("TextLabel")
statsLabel.Size = UDim2.new(1, 0, 0, 48)
statsLabel.BackgroundColor3 = Color3.fromRGB(12, 16, 24)
statsLabel.BorderSizePixel = 0
statsLabel.Font = Enum.Font.Gotham
statsLabel.TextSize = 11
statsLabel.TextColor3 = Color3.fromRGB(200, 230, 255)
statsLabel.Text = "• Current Speed: Loading...\n• Status: Farming speed automatically"
statsLabel.TextXAlignment = Enum.TextXAlignment.Left
statsLabel.TextYAlignment = Enum.TextYAlignment.Center
statsLabel.Parent = content

local statsCorner = Instance.new("UICorner")
statsCorner.CornerRadius = UDim.new(0, 6)
statsCorner.Parent = statsLabel

local statsPad = Instance.new("UIPadding")
statsPad.PaddingLeft = UDim.new(0, 10)
statsPad.Parent = statsLabel

-- Update stats label live
task.spawn(function()
    while screenGui.Parent do
        local sp = LocalPlayer.leaderstats and LocalPlayer.leaderstats:FindFirstChild("Speed") and LocalPlayer.leaderstats.Speed.Value or "0"
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local ws = hum and math.round(hum.WalkSpeed) or 16
        statsLabel.Text = string.format("• Leaderstat Speed: %s\n• Humanoid WalkSpeed: %d\n• Auto-Farm: %s", tostring(sp), ws, autoSpeedActive and "ACTIVE" or "PAUSED")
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

return "Speed Escape Auto-Farm GUI Deployed on " .. LocalPlayer.Name
