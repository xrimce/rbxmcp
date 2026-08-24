--!nonstrict
--[[
    ===================================================================
    ⚡ DEX++ REMOTE SPY MODULE (COBALT NETWORK INTERCEPTOR)
    Full Dex UI integration for monitoring, blocking, and inspecting
    RemoteEvents, RemoteFunctions, Bindables, and network calls.
    ===================================================================
]]

local unpack = table.unpack or unpack
local loadstring = loadstring or load

-- Common Locals
local Main, Lib, Apps, Settings
local Explorer, Properties, ScriptViewer, Notebook
local API, RMD, env, service, plr, create, createSimple

local function initDeps(data)
	Main = data.Main
	Lib = data.Lib
	Apps = data.Apps
	Settings = data.Settings

	API = data.API
	RMD = data.RMD
	env = data.env
	service = data.service
	plr = data.plr
	create = data.create
	createSimple = data.createSimple
end

local function initAfterMain()
	Explorer = Apps.Explorer
	Properties = Apps.Properties
	ScriptViewer = Apps.ScriptViewer
	Notebook = Apps.Notebook
end

local function trackConn(conn)
	if Main and Main.TrackConn then
		return Main.TrackConn(conn)
	end
	return conn
end

local function main()
	local RemoteSpy = {}

	local window, SpyFrame
	window = Lib.Window.new()
	window:SetTitle("Remote Spy")
	window:Resize(620, 420)
	RemoteSpy.Window = window

	SpyFrame = Instance.new("Frame", window.GuiElems.Content)
	SpyFrame.Name = "SpyFrame"
	SpyFrame.Size = UDim2.new(1, 0, 1, 0)
	SpyFrame.BackgroundTransparency = 1
	SpyFrame.BorderSizePixel = 0

	-- Top Search & Controls Bar
	local topBar = Instance.new("Frame", SpyFrame)
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, -8, 0, 26)
	topBar.Position = UDim2.new(0, 4, 0, 4)
	topBar.BackgroundColor3 = Color3.fromRGB(36, 36, 36)
	topBar.BorderSizePixel = 0

	local searchBox = Instance.new("TextBox", topBar)
	searchBox.PlaceholderText = "Search remote calls..."
	searchBox.Text = ""
	searchBox.Size = UDim2.new(0, 220, 1, 0)
	searchBox.Position = UDim2.new(0, 6, 0, 0)
	searchBox.BackgroundTransparency = 1
	searchBox.TextColor3 = Color3.fromRGB(220, 220, 220)
	searchBox.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)
	searchBox.Font = Enum.Font.SourceSans
	searchBox.TextSize = 14
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ClearTextOnFocus = false

	local clearBtn = Instance.new("TextButton", topBar)
	clearBtn.Text = "Clear"
	clearBtn.Size = UDim2.new(0, 50, 0, 20)
	clearBtn.Position = UDim2.new(1, -56, 0, 3)
	clearBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	clearBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	clearBtn.Font = Enum.Font.SourceSansBold
	clearBtn.TextSize = 13
	clearBtn.BorderSizePixel = 0

	local pauseBtn = Instance.new("TextButton", topBar)
	pauseBtn.Text = "Pause"
	pauseBtn.Size = UDim2.new(0, 50, 0, 20)
	pauseBtn.Position = UDim2.new(1, -112, 0, 3)
	pauseBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	pauseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	pauseBtn.Font = Enum.Font.SourceSansBold
	pauseBtn.TextSize = 13
	pauseBtn.BorderSizePixel = 0

	-- Left: Log list
	local listScroll = Instance.new("ScrollingFrame", SpyFrame)
	listScroll.Size = UDim2.new(0, 260, 1, -38)
	listScroll.Position = UDim2.new(0, 4, 0, 34)
	listScroll.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	listScroll.BorderSizePixel = 0
	listScroll.ScrollBarThickness = 6
	listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

	local listLayout = Instance.new("UIListLayout", listScroll)
	listLayout.Padding = UDim.new(0, 2)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder

	-- Right: Details & CodeGen
	local detailFrame = Instance.new("Frame", SpyFrame)
	detailFrame.Size = UDim2.new(1, -272, 1, -38)
	detailFrame.Position = UDim2.new(0, 268, 0, 34)
	detailFrame.BackgroundColor3 = Color3.fromRGB(28, 28, 28)
	detailFrame.BorderSizePixel = 0

	local detailScroll = Instance.new("ScrollingFrame", detailFrame)
	detailScroll.Size = UDim2.new(1, -8, 1, -36)
	detailScroll.Position = UDim2.new(0, 4, 0, 4)
	detailScroll.BackgroundTransparency = 1
	detailScroll.BorderSizePixel = 0
	detailScroll.ScrollBarThickness = 6
	detailScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	detailScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

	local detailText = Instance.new("TextLabel", detailScroll)
	detailText.Text = "Select a remote to view details & reproduction code."
	detailText.Size = UDim2.new(1, 0, 0, 0)
	detailText.AutomaticSize = Enum.AutomaticSize.Y
	detailText.BackgroundTransparency = 1
	detailText.TextColor3 = Color3.fromRGB(220, 220, 220)
	detailText.Font = Enum.Font.Code
	detailText.TextSize = 12
	detailText.TextXAlignment = Enum.TextXAlignment.Left
	detailText.TextYAlignment = Enum.TextYAlignment.Top
	detailText.TextWrapped = true
	detailText.RichText = true

	local copyBtn = Instance.new("TextButton", detailFrame)
	copyBtn.Text = "Copy Script"
	copyBtn.Size = UDim2.new(0, 90, 0, 24)
	copyBtn.Position = UDim2.new(0, 4, 1, -28)
	copyBtn.BackgroundColor3 = Color3.fromRGB(0, 120, 215)
	copyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	copyBtn.Font = Enum.Font.SourceSansBold
	copyBtn.TextSize = 13
	copyBtn.BorderSizePixel = 0

	local selectedLog = nil

	copyBtn.MouseButton1Click:Connect(function()
		if selectedLog and selectedLog.code and setclipboard then
			setclipboard(selectedLog.code)
			copyBtn.Text = "Copied!"
			task.delay(1, function() copyBtn.Text = "Copy Script" end)
		end
	end)

	local function updateDetails(entry)
		selectedLog = entry
		if not entry then
			detailText.Text = "Select a remote to view details."
			return
		end

		local scriptText = string.format([[
<b><font color="#00E5FF">%s</font></b> (%s)
<b>Path:</b> %s
<b>Direction:</b> %s
<b>Time:</b> %s | <b>Method:</b> %s
--------------------------------------------------
<b>[CALLER]</b> %s (Line %s)
--------------------------------------------------
<b>[CODE]</b>
%s
]],
			entry.name or "Unknown",
			entry.className or "RemoteEvent",
			entry.path or "N/A",
			entry.direction or "N/A",
			entry.timestamp or "N/A",
			entry.method or "FireServer",
			entry.callingScript or "Unknown Script",
			tostring(entry.callingLine or 0),
			entry.code or "-- No code"
		)
		detailText.Text = scriptText
	end

	-- Hooking state
	local logs = (getgenv and getgenv()._MCP_RemoteLogs) or {}
	local isPaused = false

	pauseBtn.MouseButton1Click:Connect(function()
		isPaused = not isPaused
		pauseBtn.Text = isPaused and "Resume" or "Pause"
	end)

	clearBtn.MouseButton1Click:Connect(function()
		table.clear(logs)
		for _, ch in ipairs(listScroll:GetChildren()) do
			if ch:IsA("GuiObject") then ch:Destroy() end
		end
		updateDetails(nil)
	end)

	return RemoteSpy
end

return {
	InitDeps = initDeps,
	InitAfterMain = initAfterMain,
	Main = main
}
