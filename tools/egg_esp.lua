local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CoreGui = nil
pcall(function() CoreGui = game:GetService("CoreGui") end)

local LocalPlayer = Players.LocalPlayer
local guiParent = CoreGui or LocalPlayer:WaitForChild("PlayerGui")

-- Clean up any previous GUI, ESP, and live loop
if getgenv and getgenv()._MCP_EggESP_Loop then
    pcall(function() getgenv()._MCP_EggESP_Loop:Disconnect() end)
    getgenv()._MCP_EggESP_Loop = nil
end

pcall(function()
    if guiParent:FindFirstChild("RBXMCP_EggESP_GUI") then
        guiParent.RBXMCP_EggESP_GUI:Destroy()
    end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "MCP_EggHL" or obj.Name == "MCP_EggBB" then
            obj:Destroy()
        end
    end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RBXMCP_EggESP_GUI"
screenGui.ResetOnSpawn = false
pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(screenGui) end
end)
screenGui.Parent = guiParent

local FULL_HEIGHT = 275
local MIN_HEIGHT = 36
local isMinimized = false
local chickenEspActive = true
local allEspActive = false

local createdHighlights = {}
local createdBillboards = {}
local liveDistanceTrackers = {}

local function clearESP()
    for _, h in ipairs(createdHighlights) do pcall(function() h:Destroy() end) end
    for _, b in ipairs(createdBillboards) do pcall(function() b:Destroy() end) end
    createdHighlights = {}
    createdBillboards = {}
    liveDistanceTrackers = {}
end

local function scanAndHighlight()
    clearESP()
    if not chickenEspActive and not allEspActive then return end

    local eggSlotFolder = workspace:FindFirstChild("AreaEggSlotsClient")
    local eggModels = {}
    if eggSlotFolder then
        for _, c in ipairs(eggSlotFolder:GetChildren()) do
            table.insert(eggModels, c)
        end
    end

    if #eggModels == 0 and workspace:FindFirstChild("__OBJECTS") and workspace.__OBJECTS:FindFirstChild("Areas") then
        local ga = workspace.__OBJECTS.Areas:FindFirstChild("GuardAreas")
        if ga then
            for _, area in ipairs(ga:GetChildren()) do
                local nests = area:FindFirstChild("Nests")
                if nests then
                    for _, n in ipairs(nests:GetChildren()) do
                        table.insert(eggModels, n)
                    end
                end
            end
        end
    end

    for _, model in ipairs(eggModels) do
        local cf, sz = model:GetBoundingBox()
        local pos = cf.Position

        local isChicken = (pos.X < 680 or model.Name:find("Forest") ~= nil)
        local isLake = (pos.X >= 680 and pos.X < 850)
        local isDesert = (pos.X >= 850 and pos.X < 1050)
        local isJungle = (pos.X >= 1050 and pos.X < 1350)
        local isSnow = (pos.X >= 1350 and pos.X < 1650)
        local isVolcano = (pos.X >= 1650 and pos.X < 2500)
        local isPrehistoric = (pos.X >= 2500 and pos.X < 3100)
        local isCosmic = (pos.X >= 3100)

        local labelText = "Egg"
        local hlColor = Color3.fromRGB(255, 255, 255)

        if isChicken then
            labelText = "🐔 Chicken Egg [Lvl 1]"
            hlColor = Color3.fromRGB(255, 215, 0)
        elseif isLake then
            labelText = "🌊 Lake Egg [Lvl 2]"
            hlColor = Color3.fromRGB(0, 220, 255)
        elseif isDesert then
            labelText = "🏜️ Desert Egg [Lvl 3]"
            hlColor = Color3.fromRGB(255, 150, 0)
        elseif isJungle then
            labelText = "🌴 Jungle Egg [Lvl 4]"
            hlColor = Color3.fromRGB(50, 220, 50)
        elseif isSnow then
            labelText = "❄️ Snow Egg [Lvl 5]"
            hlColor = Color3.fromRGB(200, 235, 255)
        elseif isVolcano then
            labelText = "🌋 Volcano Egg [Lvl 6]"
            hlColor = Color3.fromRGB(255, 50, 50)
        elseif isPrehistoric then
            labelText = "🦖 Prehistoric [Lvl 7]"
            hlColor = Color3.fromRGB(180, 100, 255)
        elseif isCosmic then
            labelText = "🌌 Cosmic Egg [Lvl 8]"
            hlColor = Color3.fromRGB(255, 0, 200)
        end

        local shouldRender = (isChicken and chickenEspActive) or allEspActive

        if shouldRender then
            local hl = Instance.new("Highlight")
            hl.Name = "MCP_EggHL"
            hl.FillColor = hlColor
            hl.OutlineColor = Color3.fromRGB(255, 255, 255)
            hl.FillTransparency = 0.3
            hl.OutlineTransparency = 0.05
            hl.Adornee = model
            hl.Parent = guiParent
            table.insert(createdHighlights, hl)

            local hitPart = model:FindFirstChild("Hitbox") or model:FindFirstChildOfClass("BasePart")
            if hitPart then
                local bb = Instance.new("BillboardGui")
                bb.Name = "MCP_EggBB"
                bb.Adornee = hitPart
                bb.Size = UDim2.new(0, 150, 0, 38)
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
                title.Text = labelText
                title.Font = Enum.Font.GothamBold
                title.TextSize = 10.5
                title.TextColor3 = hlColor
                title.Size = UDim2.new(1, 0, 0, 17)
                title.Position = UDim2.new(0, 0, 0, 2)
                title.BackgroundTransparency = 1
                title.Parent = frame

                local distLabel = Instance.new("TextLabel")
                distLabel.Text = "... studs away"
                distLabel.Font = Enum.Font.Gotham
                distLabel.TextSize = 9.5
                distLabel.TextColor3 = Color3.fromRGB(220, 235, 250)
                distLabel.Size = UDim2.new(1, 0, 0, 15)
                distLabel.Position = UDim2.new(0, 0, 0, 18)
                distLabel.BackgroundTransparency = 1
                distLabel.Parent = frame

                table.insert(createdBillboards, bb)
                table.insert(liveDistanceTrackers, {
                    label = distLabel,
                    targetPart = hitPart
                })
            end
        end
    end
end

-- Live RenderStepped Distance Updater Loop
local espLoop = RunService.RenderStepped:Connect(function()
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
    getgenv()._MCP_EggESP_Loop = espLoop
end

scanAndHighlight()

-- Main Draggable Window
local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.new(0, 280, 0, FULL_HEIGHT)
mainFrame.Position = UDim2.new(0.5, -140, 0.35, -135)
mainFrame.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.ClipsDescendants = true
mainFrame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = mainFrame

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 215, 0)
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
titleLabel.Text = "🐔 Chicken Egg Finder [Lvl 1]"
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 13
titleLabel.TextColor3 = Color3.fromRGB(255, 225, 100)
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
    if espLoop then pcall(function() espLoop:Disconnect() end) end
    clearESP()
    screenGui:Destroy()
end)

-- Content Area
local content = Instance.new("Frame")
content.Name = "Content"
content.Size = UDim2.new(1, -20, 0, 225)
content.Position = UDim2.new(0, 10, 0, 44)
content.BackgroundTransparency = 1
content.Parent = mainFrame

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 7)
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

local toggleChickenBtn = createButton("Chicken Eggs (Lvl 1): ON", Color3.fromRGB(0, 170, 90), function() end)
toggleChickenBtn.MouseButton1Click:Connect(function()
    chickenEspActive = not chickenEspActive
    toggleChickenBtn.Text = "Chicken Eggs (Lvl 1): " .. (chickenEspActive and "ON" or "OFF")
    toggleChickenBtn.BackgroundColor3 = chickenEspActive and Color3.fromRGB(0, 170, 90) or Color3.fromRGB(60, 70, 85)
    scanAndHighlight()
end)

local toggleAllBtn = createButton("All Eggs (Lvl 1-8): OFF", Color3.fromRGB(60, 70, 85), function() end)
toggleAllBtn.MouseButton1Click:Connect(function()
    allEspActive = not allEspActive
    toggleAllBtn.Text = "All Eggs (Lvl 1-8): " .. (allEspActive and "ON" or "OFF")
    toggleAllBtn.BackgroundColor3 = allEspActive and Color3.fromRGB(0, 170, 90) or Color3.fromRGB(60, 70, 85)
    scanAndHighlight()
end)

createButton("Teleport to Chicken Egg (Lvl 1)", Color3.fromRGB(230, 140, 0), function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local targetPos = Vector3.new(595, 71, -328)
    local eggSlotFolder = workspace:FindFirstChild("AreaEggSlotsClient")
    if eggSlotFolder then
        for _, egg in ipairs(eggSlotFolder:GetChildren()) do
            local cf, _ = egg:GetBoundingBox()
            if cf.Position.X < 680 or egg.Name:find("Forest") then
                targetPos = cf.Position + Vector3.new(0, 3.5, 0)
                break
            end
        end
    end

    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    hrp.CFrame = CFrame.new(targetPos)
end)

local infoLabel = Instance.new("TextLabel")
infoLabel.Size = UDim2.new(1, 0, 0, 46)
infoLabel.BackgroundColor3 = Color3.fromRGB(12, 15, 22)
infoLabel.BorderSizePixel = 0
infoLabel.Font = Enum.Font.Gotham
infoLabel.TextSize = 10.5
infoLabel.TextColor3 = Color3.fromRGB(200, 220, 245)
infoLabel.Text = "Level: Level 1 (Chicken Egg)\nLocation: X: 595, Y: 68, Z: -328\nStatus: Live Real-Time Distance Active"
infoLabel.TextXAlignment = Enum.TextXAlignment.Left
infoLabel.TextYAlignment = Enum.TextYAlignment.Center
infoLabel.Parent = content

local infoCorner = Instance.new("UICorner")
infoCorner.CornerRadius = UDim.new(0, 6)
infoCorner.Parent = infoLabel

local infoPad = Instance.new("UIPadding")
infoPad.PaddingLeft = UDim.new(0, 10)
infoPad.Parent = infoLabel

createButton("Refresh / Re-scan Eggs", Color3.fromRGB(50, 110, 210), function()
    scanAndHighlight()
end)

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

return "Live Distance Egg ESP Deployed on " .. LocalPlayer.Name
