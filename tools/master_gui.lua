local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CoreGui = nil
pcall(function() CoreGui = game:GetService("CoreGui") end)

local LocalPlayer = Players.LocalPlayer
local guiParent = CoreGui or LocalPlayer:WaitForChild("PlayerGui")

-- Clean up any previous GUI, ESP, and loops
if getgenv and getgenv()._MCP_MasterLoop then
    pcall(function() getgenv()._MCP_MasterLoop:Disconnect() end)
    getgenv()._MCP_MasterLoop = nil
end

pcall(function()
    if guiParent:FindFirstChild("RBXMCP_MasterGUI") then
        guiParent.RBXMCP_MasterGUI:Destroy()
    end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name:find("MCP_PlotHL") or obj.Name:find("MCP_PlotBB") or obj.Name:find("MCP_EggHL") or obj.Name:find("MCP_EggBB") then
            obj:Destroy()
        end
    end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RBXMCP_MasterGUI"
screenGui.ResetOnSpawn = false
pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(screenGui) end
end)
screenGui.Parent = guiParent

local FULL_HEIGHT = 330
local MIN_HEIGHT = 36
local isMinimized = false

local plotHighlightActive = true
local chickenEspActive = true
local allEggsEspActive = false

local createdHighlights = {}
local createdBillboards = {}
local liveDistanceTrackers = {}

-- Determine Player Plot
local myPlotModel = workspace:FindFirstChild("Plots") and workspace.Plots:FindFirstChild("7")
local plotPos = Vector3.new(522, 72, -477)

local function clearESP()
    for _, h in ipairs(createdHighlights) do pcall(function() h:Destroy() end) end
    for _, b in ipairs(createdBillboards) do pcall(function() b:Destroy() end) end
    createdHighlights = {}
    createdBillboards = {}
    liveDistanceTrackers = {}
end

local function updateAllESP()
    clearESP()
    local myChar = LocalPlayer.Character
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")

    -- 1. Plot Highlight & Billboard
    if plotHighlightActive and myPlotModel then
        local hl = Instance.new("Highlight")
        hl.Name = "MCP_PlotHL"
        hl.FillColor = Color3.fromRGB(0, 230, 180) -- Cyan/Emerald
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.FillTransparency = 0.4
        hl.OutlineTransparency = 0.05
        hl.Adornee = myPlotModel
        hl.Parent = guiParent
        table.insert(createdHighlights, hl)

        local pen = myPlotModel:FindFirstChild("ToUpdate") and myPlotModel.ToUpdate:FindFirstChild("StarterPen")
        local hitPart = (pen and pen:FindFirstChildOfClass("BasePart")) or myPlotModel:FindFirstChildOfClass("BasePart")
        if hitPart then
            local bb = Instance.new("BillboardGui")
            bb.Name = "MCP_PlotBB"
            bb.Adornee = hitPart
            bb.Size = UDim2.new(0, 160, 0, 42)
            bb.StudsOffset = Vector3.new(0, 5, 0)
            bb.AlwaysOnTop = true
            bb.Parent = guiParent

            local frame = Instance.new("Frame")
            frame.Size = UDim2.new(1, 0, 1, 0)
            frame.BackgroundColor3 = Color3.fromRGB(12, 22, 28)
            frame.BackgroundTransparency = 0.2
            frame.BorderSizePixel = 0
            frame.Parent = bb

            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(0, 6)
            c.Parent = frame

            local s = Instance.new("UIStroke")
            s.Color = Color3.fromRGB(0, 230, 180)
            s.Thickness = 1.5
            s.Parent = frame

            local title = Instance.new("TextLabel")
            title.Text = "🏡 YOUR BASE [Plot 7]"
            title.Font = Enum.Font.GothamBold
            title.TextSize = 11
            title.TextColor3 = Color3.fromRGB(0, 240, 190)
            title.Size = UDim2.new(1, 0, 0, 18)
            title.Position = UDim2.new(0, 0, 0, 3)
            title.BackgroundTransparency = 1
            title.Parent = frame

            local distLabel = Instance.new("TextLabel")
            distLabel.Text = "... studs away"
            distLabel.Font = Enum.Font.Gotham
            distLabel.TextSize = 10
            distLabel.TextColor3 = Color3.fromRGB(210, 240, 245)
            distLabel.Size = UDim2.new(1, 0, 0, 16)
            distLabel.Position = UDim2.new(0, 0, 0, 21)
            distLabel.BackgroundTransparency = 1
            distLabel.Parent = frame

            table.insert(createdBillboards, bb)
            table.insert(liveDistanceTrackers, { label = distLabel, targetPart = hitPart })
        end
    end

    -- 2. Egg ESP Highlights
    if chickenEspActive or allEggsEspActive then
        local eggSlotFolder = workspace:FindFirstChild("AreaEggSlotsClient")
        local eggModels = {}
        if eggSlotFolder then
            for _, c in ipairs(eggSlotFolder:GetChildren()) do table.insert(eggModels, c) end
        end

        for _, model in ipairs(eggModels) do
            local cf, _ = model:GetBoundingBox()
            local pos = cf.Position

            local isChicken = (pos.X < 680 or model.Name:find("Forest") ~= nil)
            local shouldShow = (isChicken and chickenEspActive) or allEggsEspActive

            if shouldShow then
                local hlColor = isChicken and Color3.fromRGB(255, 215, 0) or Color3.fromRGB(255, 150, 0)
                local hl = Instance.new("Highlight")
                hl.Name = "MCP_EggHL"
                hl.FillColor = hlColor
                hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                hl.FillTransparency = 0.35
                hl.OutlineTransparency = 0.05
                hl.Adornee = model
                hl.Parent = guiParent
                table.insert(createdHighlights, hl)

                local hitPart = model:FindFirstChild("Hitbox") or model:FindFirstChildOfClass("BasePart")
                if hitPart then
                    local bb = Instance.new("BillboardGui")
                    bb.Name = "MCP_EggBB"
                    bb.Adornee = hitPart
                    bb.Size = UDim2.new(0, 145, 0, 36)
                    bb.StudsOffset = Vector3.new(0, 3.2, 0)
                    bb.AlwaysOnTop = true
                    bb.Parent = guiParent

                    local frame = Instance.new("Frame")
                    frame.Size = UDim2.new(1, 0, 1, 0)
                    frame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
                    frame.BackgroundTransparency = 0.2
                    frame.BorderSizePixel = 0
                    frame.Parent = bb

                    local c = Instance.new("UICorner")
                    c.CornerRadius = UDim.new(0, 6)
                    c.Parent = frame

                    local s = Instance.new("UIStroke")
                    s.Color = hlColor
                    s.Thickness = 1.5
                    s.Parent = frame

                    local title = Instance.new("TextLabel")
                    title.Text = isChicken and "🐔 Chicken Egg [Lvl 1]" or "🥚 Egg"
                    title.Font = Enum.Font.GothamBold
                    title.TextSize = 10
                    title.TextColor3 = hlColor
                    title.Size = UDim2.new(1, 0, 0, 16)
                    title.Position = UDim2.new(0, 0, 0, 2)
                    title.BackgroundTransparency = 1
                    title.Parent = frame

                    local distLabel = Instance.new("TextLabel")
                    distLabel.Text = "... studs"
                    distLabel.Font = Enum.Font.Gotham
                    distLabel.TextSize = 9.5
                    distLabel.TextColor3 = Color3.fromRGB(220, 235, 250)
                    distLabel.Size = UDim2.new(1, 0, 0, 14)
                    distLabel.Position = UDim2.new(0, 0, 0, 18)
                    distLabel.BackgroundTransparency = 1
                    distLabel.Parent = frame

                    table.insert(createdBillboards, bb)
                    table.insert(liveDistanceTrackers, { label = distLabel, targetPart = hitPart })
                end
            end
        end
    end
end

-- Live RenderStepped Distance Updater Loop
local masterLoop = RunService.RenderStepped:Connect(function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local hrpPos = hrp.Position
    for i = 1, #liveDistanceTrackers do
        local tracker = liveDistanceTrackers[i]
        local part = tracker.targetPart
        local label = tracker.label
        if part and part.Parent and label and label.Parent then
            local dist = math.round((part.Position - hrpPos).Magnitude)
            label.Text = dist .. " studs away"
        end
    end
end)

if getgenv then
    getgenv()._MCP_MasterLoop = masterLoop
end

updateAllESP()

-- Main Draggable Window
local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.new(0, 280, 0, FULL_HEIGHT)
mainFrame.Position = UDim2.new(0.5, -140, 0.35, -165)
mainFrame.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.ClipsDescendants = true
mainFrame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = mainFrame

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(0, 230, 180)
stroke.Thickness = 1.5
stroke.Parent = mainFrame

-- Title Bar
local titleBar = Instance.new("Frame")
titleBar.Name = "TitleBar"
titleBar.Size = UDim2.new(1, 0, 0, 36)
titleBar.BackgroundColor3 = Color3.fromRGB(26, 34, 46)
titleBar.BorderSizePixel = 0
titleBar.Parent = mainFrame

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 10)
titleCorner.Parent = titleBar

local titleFix = Instance.new("Frame")
titleFix.Name = "TitleFix"
titleFix.Size = UDim2.new(1, 0, 0, 10)
titleFix.Position = UDim2.new(0, 0, 1, -10)
titleFix.BackgroundColor3 = Color3.fromRGB(26, 34, 46)
titleFix.BorderSizePixel = 0
titleFix.Parent = titleBar

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "Title"
titleLabel.Text = "⚡ RBX MCP Master Panel"
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 13
titleLabel.TextColor3 = Color3.fromRGB(230, 245, 255)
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
    if masterLoop then pcall(function() masterLoop:Disconnect() end) end
    clearESP()
    screenGui:Destroy()
end)

-- Content Area
local content = Instance.new("Frame")
content.Name = "Content"
content.Size = UDim2.new(1, -20, 0, 280)
content.Position = UDim2.new(0, 10, 0, 44)
content.BackgroundTransparency = 1
content.Parent = mainFrame

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = content

local function createButton(text, color, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 29)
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

-- 1. Plot Highlight Toggle Button
local togglePlotBtn = createButton("🏡 Highlight My Plot (Plot 7): ON", Color3.fromRGB(0, 180, 140), function() end)
togglePlotBtn.MouseButton1Click:Connect(function()
    plotHighlightActive = not plotHighlightActive
    togglePlotBtn.Text = "🏡 Highlight My Plot (Plot 7): " .. (plotHighlightActive and "ON" or "OFF")
    togglePlotBtn.BackgroundColor3 = plotHighlightActive and Color3.fromRGB(0, 180, 140) or Color3.fromRGB(60, 70, 85)
    updateAllESP()
end)

-- 2. Teleport to My Plot Button
createButton("⚡ Teleport to My Plot (Plot 7)", Color3.fromRGB(0, 150, 210), function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        hrp.CFrame = CFrame.new(plotPos)
    end
end)

-- 3. Chicken Egg Highlight Toggle
local toggleChickenBtn = createButton("🐔 Highlight Chicken Eggs: ON", Color3.fromRGB(210, 160, 0), function() end)
toggleChickenBtn.MouseButton1Click:Connect(function()
    chickenEspActive = not chickenEspActive
    toggleChickenBtn.Text = "🐔 Highlight Chicken Eggs: " .. (chickenEspActive and "ON" or "OFF")
    toggleChickenBtn.BackgroundColor3 = chickenEspActive and Color3.fromRGB(210, 160, 0) or Color3.fromRGB(60, 70, 85)
    updateAllESP()
end)

-- 4. Teleport to Chicken Egg Button
createButton("⚡ Teleport to Chicken Egg [Lvl 1]", Color3.fromRGB(230, 120, 0), function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        hrp.CFrame = CFrame.new(Vector3.new(595, 71, -328))
    end
end)

-- 5. Information Banner
local infoLabel = Instance.new("TextLabel")
infoLabel.Size = UDim2.new(1, 0, 0, 40)
infoLabel.BackgroundColor3 = Color3.fromRGB(12, 16, 24)
infoLabel.BorderSizePixel = 0
infoLabel.Font = Enum.Font.Gotham
infoLabel.TextSize = 10.5
infoLabel.TextColor3 = Color3.fromRGB(200, 230, 245)
infoLabel.Text = "• Your Plot: Plot #7 (X: 522, Z: -477)\n• Live 3D Box & Distance Tracker Active"
infoLabel.TextXAlignment = Enum.TextXAlignment.Left
infoLabel.TextYAlignment = Enum.TextYAlignment.Center
infoLabel.Parent = content

local infoCorner = Instance.new("UICorner")
infoCorner.CornerRadius = UDim.new(0, 6)
infoCorner.Parent = infoLabel

local infoPad = Instance.new("UIPadding")
infoPad.PaddingLeft = UDim.new(0, 10)
infoPad.Parent = infoLabel

-- 6. Refresh Button
createButton("🔄 Refresh / Update All Highlights", Color3.fromRGB(50, 95, 180), function()
    updateAllESP()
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

return "Master Panel with Plot Highlight Deployed on " .. LocalPlayer.Name
