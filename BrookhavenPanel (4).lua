-- BROOKHAVEN PANEL: ONE LocalScript = Command Bar + Panel
--
-- COMMAND BAR   press  .  (the period key) to fade it in | Enter runs | Tab autocompletes | Esc fades it out
--               /cmds (or /commands) opens the Commands window (list + search, + to collapse, X to close)
--               /admin (or /panel) opens or closes the Admin Panel
-- ADMIN PANEL   press  ,  (the comma key) or tap the "Admin" button. Only players with a rank can open it.
--               Tabs: Home - Players - Chat - Protections - Visual - Ai Assistant - ScriptBlox - Commands
--               Title-bar buttons: Support Games, Credits
--               Chat = game chat room + GIF picker (needs an executor with HTTP, like HttpGet / request)
--               Protections = the full list of anti toggles with a search box
--               ScriptBlox = search scripts, then Execute / Editor / Save / Copy (needs an executor)
--               Commands = console + chat commands (prefix ;, change it with ;prefix) + commands window + ranks window
--               Click a player's round picture in Chat for an Info-style profile ('Info' opens the Players > Info page)
-- RANKS         Mods < Admin < HeadAdmin < Co owner < Owner. ONE list, used by the command bar, the panel
--               and the chat name colors (edit it in the "Ranks" section below).
-- SHARED VIEW   /spectate, /unspectate and the Players tab View / Unview all control the same camera.
--
-- Running this script again AUTO-REPLACES the old copy: old GUIs are removed, and so are the old
-- KCoreCommandBar / KCoreAdminPanel scripts. Use KCore OR KCore2, not both at once.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local MarketplaceService = game:GetService("MarketplaceService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")




local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

---------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------
-- Command bar
local BAR_OPEN_KEY = Enum.KeyCode.Period -- the "." key (NOT ;)
local BAR_Y = 66                 -- restored original vertical position
local DISABLE_EMOTE_MENU = true   -- Roblox's emote wheel also uses the "." key, so turn it off
local COMMANDS_POSITION = UDim2.new(0, 414, 0, 60) -- where the Commands window opens (from your screenshot)
local COMMANDS_START_COLLAPSED = false            -- true = opens as just the title bar (press + to expand)
local DOT_IN_TEXTBOX = false     -- also opens when "." is the first thing typed in any text box (on-screen keyboard)

-- Admin Panel
local ADMIN_OPEN_KEY = Enum.KeyCode.Comma               -- the "," key
local REQUIRED_RANK = "Mods"                            -- lowest rank allowed to open the panel
local SHOW_BUTTON = true                                -- small "Admin" button (good for mobile)
local BUTTON_POSITION = UDim2.new(0, 10, 0, 100)
local PANEL_POSITION = UDim2.new(0, 104, 0, 60)         -- where the panel opens
local START_COLLAPSED = false                           -- true = opens as just the title bar
local PANEL_TITLE = "Brookhaven Panel"
local PREMIUM_UNLOCKED = true                       -- two Protections toggles say "Premium"; true = everyone can use them
-- Ai is OFFLINE. To turn it on later: set AI_ONLINE = true and paste your own Gemini key
local AI_ONLINE = false
local AI_API_KEY = ""
local PANEL_ACCENT = Color3.fromRGB(255, 255, 255) -- scrollbars and small highlights in the Chat / Protections / ScriptBlox tabs (change this one color to recolor them)

---------------------------------------------------------------------
-- On-screen status message (so you can see if it loaded, or what broke)
---------------------------------------------------------------------
local function toast(text, isError)
	if not isError then return end -- only real errors show here; normal notifications are in Settings > Notifications
	local gui = Instance.new("ScreenGui")
	gui.Name = "KCoreToast"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 200

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, 70)
	label.Size = UDim2.new(0.8, 0, 0, isError and 130 or 30)
	label.BackgroundColor3 = isError and Color3.fromRGB(120, 0, 0) or Color3.new(0, 0, 0)
	label.BackgroundTransparency = 0.25
	label.BorderSizePixel = 0
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.SourceSansBold
	label.TextSize = 18
	label.TextWrapped = true
	label.Text = text
	label.Parent = gui

	gui.Parent = playerGui
	task.delay(isError and 40 or 4, function()
		gui:Destroy()
	end)
end

local function main()

---------------------------------------------------------------------
-- Start clean (running the script again replaces the old copy)
---------------------------------------------------------------------
if _G.KCoreCleanup then
	pcall(_G.KCoreCleanup)
end
-- cleanups left behind by the old, separate scripts
if _G.KCoreCmdBarCleanup then
	pcall(_G.KCoreCmdBarCleanup)
end
if _G.KCoreAdminCleanup then
	pcall(_G.KCoreAdminCleanup)
end

for _, guiName in ipairs({ "KCoreCmdBar", "KCoreCommands", "KCoreAdminPanel", "KCoreAdmin" }) do
	local oldGui = playerGui:FindFirstChild(guiName)
	if oldGui then oldGui:Destroy() end
end

-- Auto-replace: delete the older KCore scripts so only this one runs
local OLD_SCRIPT_NAMES = {
	"KCore", "KCore2", "KCoreClient", "KCoreChat", "KCoreCommandBar", "KCoreCmdBar",
	"KCoreAdminPanel", "KCoreAdmin", "KCoreAdminOld",
}
local myName = script and script.Name
for _, place in ipairs({ playerGui, localPlayer:FindFirstChild("PlayerScripts") }) do
	if place then
		for _, obj in ipairs(place:GetDescendants()) do
			if obj ~= script and obj:IsA("LocalScript") and obj.Name ~= myName
				and table.find(OLD_SCRIPT_NAMES, obj.Name) then
				pcall(function()
					obj:Destroy()
				end)
			end
		end
	end
end

---------------------------------------------------------------------
-- Shared helpers
---------------------------------------------------------------------
local conns = {}         -- every connection (disconnected when the script is replaced)
local guis = {}          -- every ScreenGui this script makes
local extraCleanups = {} -- extra functions to run when the script is replaced

local function bind(signal, fn)
	table.insert(conns, signal:Connect(fn))
end

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)

local function make(class, props, parent)
	local inst = Instance.new(class)
	for key, value in pairs(props) do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

-- (ONE set of ranks, shared by the command bar AND the Admin Panel)
---------------------------------------------------------------------
-- Ranks (lowest to highest). A higher rank can use every lower rank's commands.
-- Put usernames (in quotes) or UserIds (numbers) under each rank.  EDIT THESE
---------------------------------------------------------------------
local RANKS = { "Mods", "Admin", "HeadAdmin", "Co owner", "Owner" }

local RANK_USERS = {
	["Owner"] = { "johnCyrusPlana3" },
	["Co owner"] = {},
	["HeadAdmin"] = {},
	["Admin"] = {},
	["Mods"] = {},
}

-- Optional: give ranks by group rank number (set GROUP_ID to your group, 0 = off)
local GROUP_ID = 0
local GROUP_RANKS = {
	["Mods"] = 100,
	["Admin"] = 150,
	["HeadAdmin"] = 200,
	["Co owner"] = 250,
	["Owner"] = 255,
}
local groupRank = 0

if GROUP_ID > 0 then
	task.spawn(function()
		local ok, rank = pcall(function()
			return localPlayer:GetRankInGroup(GROUP_ID)
		end)
		if ok then groupRank = rank end
	end)
end

local function myLevel()
	local level = 0
	-- the game's creator is always Owner
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId == localPlayer.UserId then
		level = #RANKS
	end
	for i, rankName in ipairs(RANKS) do
		for _, who in ipairs(RANK_USERS[rankName] or {}) do
			if who == localPlayer.UserId
				or (type(who) == "string" and who:lower() == localPlayer.Name:lower()) then
				level = math.max(level, i)
			end
		end
		local needed = GROUP_RANKS[rankName]
		if GROUP_ID > 0 and needed and groupRank >= needed then
			level = math.max(level, i)
		end
	end
	return level
end

local function hasRank(required)
	if not required then return true end
	local index = table.find(RANKS, required)
	return index ~= nil and myLevel() >= index
end


---------------------------------------------------------------------
-- Shared view / spectate (used by /spectate, /unspectate and the Players tab)
---------------------------------------------------------------------
local viewState = { target = nil }
local viewConns = {}
local viewListeners = {} -- called whenever you start or stop viewing someone

local function fireViewChanged()
	for _, fn in ipairs(viewListeners) do
		pcall(fn)
	end
end

local function applyCameraSubject()
	local camera = Workspace.CurrentCamera
	local character = viewState.target and viewState.target.Character or localPlayer.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if camera and hum then
		camera.CameraSubject = hum
	end
end

local function stopViewing()
	for _, c in ipairs(viewConns) do
		c:Disconnect()
	end
	table.clear(viewConns)
	viewState.target = nil
	applyCameraSubject()
	fireViewChanged()
end

local function startViewing(target)
	stopViewing()
	viewState.target = target
	applyCameraSubject()
	table.insert(viewConns, target.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid", 5)
		if viewState.target == target then applyCameraSubject() end
	end))
	table.insert(viewConns, Players.PlayerRemoving:Connect(function(p)
		if p == target then stopViewing() end
	end))
	fireViewChanged()
end

bind(localPlayer.CharacterAdded, function()
	task.wait(0.5)
	if viewState.target then applyCameraSubject() end
end)

local adminApi = {} -- filled in by the Admin Panel (adminApi.toggle)

---------------------------------------------------------------------
-- Auto resize: fits phones, tablets, PC and console, and follows rotation
---------------------------------------------------------------------
local scaled = {} -- { object, UIScale }

local function viewSize()
	local camera = Workspace.CurrentCamera
	return camera and camera.ViewportSize
end

local uiScaleMult = 1 -- Settings > Display > UI Scale
local function screenScale()
	local view = viewSize()
	if not view or view.X <= 0 or view.Y <= 0 then return 1 end
	local fit = math.min(view.X / 560, view.Y / 360) -- shrink so the panel always fits
	local big = math.clamp(view.Y / 720, 1, 1.5)     -- grow a bit on big PC / TV screens
	return math.max(0.3, math.min(fit, big) * uiScaleMult)
end

local function resizeOne(entry)
	local object, scale = entry[1], entry[2]
	local s = screenScale()
	scale.Scale = s
	-- keep windows on screen (only ones placed by pixel offset from the top left)
	local view = viewSize()
	local pos = object.Position
	if view and object.AnchorPoint == Vector2.new(0, 0) and pos.X.Scale == 0 and pos.Y.Scale == 0 then
		local x = math.clamp(pos.X.Offset, 0, math.max(0, view.X - object.Size.X.Offset * s))
		local y = math.clamp(pos.Y.Offset, 0, math.max(0, view.Y - 40))
		object.Position = UDim2.new(0, x, 0, y)
	end
end

local function addScale(object)
	local entry = { object, make("UIScale", {}, object) }
	table.insert(scaled, entry)
	resizeOne(entry)
end

local function resizeAll()
	for _, entry in ipairs(scaled) do
		if entry[1].Parent then resizeOne(entry) end
	end
end

local viewConnection
local function watchCamera()
	if viewConnection then viewConnection:Disconnect() end
	local camera = Workspace.CurrentCamera
	if camera then
		viewConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(resizeAll)
	end
	resizeAll()
end
watchCamera()
bind(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
table.insert(extraCleanups, function()
	if viewConnection then viewConnection:Disconnect() end
end)

-- One cleanup for everything (the old separate cleanups are gone)
_G.KCoreCmdBarCleanup = nil
_G.KCoreAdminCleanup = nil
_G.KCoreCleanup = function()
	for _, fn in ipairs(extraCleanups) do
		pcall(fn)
	end
	pcall(stopViewing)
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	for _, g in ipairs(guis) do
		pcall(function()
			g:Destroy()
		end)
	end
end

local function buildCommandBar()

local screenGui
local commandsGui

---------------------------------------------------------------------
-- Build the UI (same properties as the original command bar)
---------------------------------------------------------------------
local GREY = Color3.fromRGB(150, 150, 150)

screenGui = make("ScreenGui", {
	Name = "KCoreCmdBar",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 100,
	ZIndexBehavior = Enum.ZIndexBehavior.Global,
}, playerGui)
table.insert(guis, screenGui)

local commandBar = make("Frame", {
	Name = "CommandBar",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, BAR_Y),
	Size = UDim2.new(1, 0, 0, 0),
	Visible = false,
}, screenGui)

local barBG = make("Frame", {
	Name = "BG",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.75,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, -24),
	Size = UDim2.new(1, 0, 0, 48),
	ZIndex = 7,
}, commandBar)

local cmdBar = make("TextBox", {
	Name = "CmdBar",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, -12),
	Size = UDim2.new(1, 0, 0, 24),
	ClearTextOnFocus = false,
	Font = Enum.Font.SourceSans,
	Text = "",
	TextColor3 = WHITE,
	TextSize = 18,
	TextStrokeTransparency = 1,
	TextTransparency = 0,          -- force visible from the start
	ZIndex = 9,
}, commandBar)

local list = make("ScrollingFrame", {
	Name = "List",
	Active = true,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Position = UDim2.new(0, 0, 0, 25),
	Size = UDim2.new(1, 0, 0, 200), -- fits 8 complete rows; extra commands scroll
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.None,
	ScrollBarThickness = 5,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	TopImage = "rbxassetid://305807549",
	MidImage = "rbxassetid://305807572",
	BottomImage = "rbxassetid://305807605",
	ZIndex = 8,
}, commandBar)

local ROW_HEIGHT = 24
local ROW_STEP = 25
local VISIBLE_LIST_HEIGHT = 200
local rows = {}
for i = 1, 16 do
	rows[i] = make("TextLabel", {
		Name = "BG",
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.75,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, ROW_STEP * (i - 1)),
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		Font = Enum.Font.SourceSansBold,
		Text = "",
		TextSize = 18,
		TextColor3 = WHITE,
		TextStrokeColor3 = BLACK,
		TextStrokeTransparency = 0.7,
		TextTransparency = 0,       -- force visible
		TextWrapped = true,
		Visible = false,
		ZIndex = 9,
	}, list)
end

---------------------------------------------------------------------
-- Fade animation (ONLY backgrounds – text stays solid white)
---------------------------------------------------------------------
local FADE = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local fadeItems = {}

local function register(inst, original)
	local item = { inst = inst, original = original }
	table.insert(fadeItems, item)
	return item
end

local function setItem(item, visible)
	for prop, value in pairs(item.original) do
		item.inst[prop] = visible and value or 1
	end
end

local function fadeBackgrounds(visible)
	for _, item in ipairs(fadeItems) do
		if item.original.BackgroundTransparency then
			local goal = {
				BackgroundTransparency = visible and item.original.BackgroundTransparency or 1
			}
			TweenService:Create(item.inst, FADE, goal):Play()
		end
	end
end

-- Force every piece of text to stay fully visible
local function forceTextVisible()
	cmdBar.TextTransparency = 0
	cmdBar.TextColor3 = WHITE
	cmdBar.TextStrokeTransparency = 1


	for _, row in ipairs(rows) do
		row.TextTransparency = 0
		row.TextStrokeTransparency = 0.7
	end
end

register(barBG, { BackgroundTransparency = 0.75 })
register(cmdBar, { BackgroundTransparency = 0.5 })
for _, row in ipairs(rows) do
	register(row, { BackgroundTransparency = 0.75 })
end

---------------------------------------------------------------------
-- Helpers for the commands (from the old Spectate section)
---------------------------------------------------------------------
local function getHumanoid()
	local character = localPlayer.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function findPlayer(query) -- username, nickname (display name) or UserId
	query = query:lower()
	local id = tonumber(query)
	local partial
	for _, p in ipairs(Players:GetPlayers()) do
		local name, display = p.Name:lower(), p.DisplayName:lower()
		if (id and p.UserId == id) or name == query or display == query then
			return p
		end
		if not partial and (name:sub(1, #query) == query or display:sub(1, #query) == query) then
			partial = p
		end
	end
	return partial
end

---------------------------------------------------------------------
-- Commands (client-side). Add your own here.
-- run(args) gets the words typed after the command name, and can
-- return a string that is shown as a brief notification.
-- rank = "HeadAdmin" means HeadAdmin and above can use it.
---------------------------------------------------------------------
local showCommandsWindow -- defined below, after the command list

local commands = {
	{
		name = "cmds", aliases = { "commands" }, usage = "",
		desc = "Show the list of commands",
		run = function()
			showCommandsWindow()
		end,
	},
	{
		name = "fov", aliases = {}, usage = "[1-120]",
		desc = "Change your field of view",
		rank = "HeadAdmin",
		run = function(args)
			local n = tonumber(args[1])
			if not n then return "Give a number 1-120" end
			Workspace.CurrentCamera.FieldOfView = math.clamp(n, 1, 120)
			return "FOV: " .. math.clamp(n, 1, 120)
		end,
	},
	{
		name = "gravity", aliases = { "grav" }, usage = "[number]",
		desc = "Change gravity (only you see it)",
		rank = "HeadAdmin",
		run = function(args)
			local n = tonumber(args[1])
			if not n then return "Give a number" end
			Workspace.Gravity = n
			return "Gravity: " .. n
		end,
	},
	{
		name = "jump", aliases = { "jp" }, usage = "[number]",
		desc = "Set your jump power",
		rank = "HeadAdmin",
		run = function(args)
			local n = tonumber(args[1])
			local hum = getHumanoid()
			if not n then return "Give a number" end
			if not hum then return "No character" end
			hum.UseJumpPower = true
			hum.JumpPower = n
			return "Jump power: " .. n
		end,
	},
	{
		name = "reset", aliases = { "re", "respawn" }, usage = "",
		desc = "Reset your character",
		rank = "Mods",
		run = function()
			local hum = getHumanoid()
			if not hum then return "No character" end
			hum.Health = 0
		end,
	},
	{
		name = "sit", aliases = {}, usage = "",
		desc = "Make your character sit",
		rank = "HeadAdmin",
		run = function()
			local hum = getHumanoid()
			if not hum then return "No character" end
			hum.Sit = true
		end,
	},
	{
		name = "rank", aliases = {}, usage = "",
		desc = "Show your rank",
		run = function()
			local level = myLevel()
			return "Your rank: " .. (level > 0 and RANKS[level] or "none")
		end,
	},
	{
		name = "spectate", aliases = { "spec" }, usage = "[Users,Nickname,Id]", rank = "HeadAdmin",
		desc = "Watch a player's camera",
		run = function(args)
			if not args[1] then return "Usage: spectate [Users,Nickname,Id]" end
			local target = findPlayer(args[1])
			if not target then return "Player not found: " .. args[1] end
			if target == localPlayer then return "That's you" end
			startViewing(target)
			return "Spectating " .. target.DisplayName .. " (@" .. target.Name .. ")"
		end,
	},
	{
		name = "unspectate", aliases = { "unspec" }, usage = "[Users,Nickname,Id]", rank = "HeadAdmin",
		desc = "Go back to your own camera",
		run = function(args)
			if not viewState.target then return "You're not spectating anyone" end
			if args[1] and findPlayer(args[1]) ~= viewState.target then
				return "You're not spectating " .. args[1]
			end
			stopViewing()
			return "Stopped spectating"
		end,
	},
}

table.insert(commands, {
	name = "admin", aliases = { "panel" }, usage = "",
	desc = "Open or close the Admin Panel",
	rank = REQUIRED_RANK,
	run = function()
		if not adminApi.toggle then return "Admin Panel isn't loaded" end
		adminApi.toggle()
	end,
})

table.sort(commands, function(a, b) return a.name < b.name end)

---------------------------------------------------------------------
-- Commands window (copied from the DexRE screenshots)
-- Commands (Frame)
--   BG (Frame) | Bar (Frame) | List (Frame) > Search (Frame) > BG (TextBox)
--   List (ScrollingFrame) | Close (TextButton) | Hide (TextButton) | Title (TextLabel)
---------------------------------------------------------------------
local WINDOW_W = 300
local WINDOW_ROW = 20
local SEARCH_PLACEHOLDER = "Type here to search"

commandsGui = make("ScreenGui", {
	Name = "KCoreCommands",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 101,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)
table.insert(guis, commandsGui)

local win = make("Frame", {
	Name = "Commands",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = COMMANDS_POSITION,
	Size = UDim2.new(0, WINDOW_W, 0, 20),
	ZIndex = 6,
	Visible = false,
}, commandsGui)

local winBG = make("Frame", {
	Name = "BG",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.75,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 21),
	Size = UDim2.new(1, 0, 0, 260),
	ZIndex = 6,
}, win)

local winBar = make("Frame", {
	Name = "Bar",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.75,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	ZIndex = 6,
}, win)

local winListHolder = make("Frame", {
	Name = "List",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	ZIndex = 1,
}, win)

local winSearch = make("Frame", {
	Name = "Search",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 282),
	Size = UDim2.new(1, 0, 0, 20),
	ZIndex = 6,
}, winListHolder)

local searchBox = make("TextBox", {
	Name = "BG",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.75,
	BorderSizePixel = 0,
	ClearTextOnFocus = true,
	ClipsDescendants = true,
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	Font = Enum.Font.SourceSansBold,
	Text = SEARCH_PLACEHOLDER,
	PlaceholderColor3 = Color3.fromRGB(128, 128, 128),
	TextColor3 = WHITE,
	TextSize = 14,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextTransparency = 0,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 1,
}, winSearch)

local winList = make("ScrollingFrame", {
	Name = "List",
	Active = true,
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Position = UDim2.new(0, 0, 0, 21),
	Size = UDim2.new(1, 0, 0, 260),
	CanvasSize = UDim2.new(1, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.None,
	ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
	ScrollBarThickness = 5,
	ScrollBarImageColor3 = WHITE,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollingEnabled = true,
	VerticalScrollBarPosition = Enum.VerticalScrollBarPosition.Right,
	TopImage = "rbxassetid://305807549",
	MidImage = "rbxassetid://305807572",
	BottomImage = "rbxassetid://305807605",
	ZIndex = 7,
}, win)

local winClose = make("TextButton", {
	Name = "Close",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(1, -20, 0, 0),
	Size = UDim2.new(0, 20, 0, 20),
	Font = Enum.Font.Arial,
	Text = "X",
	TextColor3 = WHITE,
	TextSize = 18,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	Modal = true,
	ZIndex = 7,
}, win)

local winHide = make("TextButton", {
	Name = "Hide",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(1, -40, 0, 0),
	Size = UDim2.new(0, 20, 0, 20),
	Font = Enum.Font.Arial,
	Text = "+",
	TextColor3 = WHITE,
	TextSize = 24,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	Modal = true,
	ZIndex = 7,
}, win)

local winTitle = make("TextLabel", {
	Name = "Title",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 5, 0, 0),
	Size = UDim2.new(1, -45, 0, 20),
	Font = Enum.Font.SourceSansBold,
	Text = "Commands",
	TextColor3 = WHITE,
	TextSize = 18,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 7,
}, win)

-- One row per command: "N - name usage" (TextBox, not editable, like your "List > TextBox")
local windowRows = {}
for i, cmd in ipairs(commands) do
	local usage = cmd.usage ~= "" and (" " .. cmd.usage) or ""
	local haystack = cmd.name:lower() .. " " .. cmd.usage:lower()
	for _, alias in ipairs(cmd.aliases) do
		haystack = haystack .. " " .. alias:lower()
	end
	local row = make("TextBox", {
		Name = "TextBox",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		TextEditable = false,
		ClipsDescendants = true,
		Position = UDim2.new(0, 5, 0, (i - 1) * WINDOW_ROW),
		Size = UDim2.new(1, -10, 0, WINDOW_ROW),
		Font = Enum.Font.SourceSans,
		Text = i .. " - " .. cmd.name .. usage,
		TextColor3 = WHITE,
		TextSize = 18,
		TextStrokeColor3 = BLACK,
		TextStrokeTransparency = 0.75,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 7,
	}, winList)
	windowRows[i] = { row = row, haystack = haystack }
end

local function refreshWindowList()
	local query = searchBox.Text
	if query == SEARCH_PLACEHOLDER then query = "" end
	query = query:lower():gsub("^%s*/", ""):gsub("^%s+", ""):gsub("%s+$", "")

	local shown = 0
	for _, item in ipairs(windowRows) do
		local hit = query == "" or string.find(item.haystack, query, 1, true) ~= nil
		item.row.Visible = hit
		if hit then
			item.row.Position = UDim2.new(0, 5, 0, shown * WINDOW_ROW)
			shown += 1
		end
	end
	winList.CanvasPosition = Vector2.new(0, 0)
	winList.CanvasSize = UDim2.new(1, 0, 0, shown * WINDOW_ROW)
end

local windowExpanded = true
local function setExpanded(on)
	windowExpanded = on
	winBG.Visible = on
	winList.Visible = on
	winSearch.Visible = on
	winHide.Text = on and "-" or "+"
end

local function clampWindow()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local view = camera.ViewportSize
	local pos = win.Position
	local x = math.clamp(pos.X.Offset, 0, math.max(0, view.X - WINDOW_W * screenScale()))
	local y = math.clamp(pos.Y.Offset, 0, math.max(0, view.Y - 20))
	win.Position = UDim2.new(0, x, 0, y)
end

showCommandsWindow = function()
	searchBox.Text = SEARCH_PLACEHOLDER
	refreshWindowList()
	setExpanded(not COMMANDS_START_COLLAPSED)
	win.Position = COMMANDS_POSITION
	clampWindow()
	win.Visible = true
end

bind(searchBox:GetPropertyChangedSignal("Text"), refreshWindowList)
bind(searchBox.FocusLost, function()
	if searchBox.Text == "" then
		searchBox.Text = SEARCH_PLACEHOLDER
	end
end)

bind(winClose.Activated, function()
	win.Visible = false
end)

bind(winHide.Activated, function()
	setExpanded(not windowExpanded)
end)

-- Drag the window by its title bar (mouse or touch)
local dragging, dragStart, startPos = false, nil, nil
local function beginDrag(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = win.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end
bind(winBar.InputBegan, beginDrag)
bind(winTitle.InputBegan, beginDrag)

bind(UserInputService.InputChanged, function(input)
	if not dragging then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then
		local delta = input.Position - dragStart
		win.Position = UDim2.new(0, startPos.X.Offset + delta.X, 0, startPos.Y.Offset + delta.Y)
		clampWindow()
	end
end)

setExpanded(not COMMANDS_START_COLLAPSED)

---------------------------------------------------------------------
-- Suggestion list
---------------------------------------------------------------------
local function clearRows()
	for _, row in ipairs(rows) do
		row.Visible = false
	end
	list.CanvasPosition = Vector2.new(0, 0)
	list.CanvasSize = UDim2.new(0, 0, 0, 0)
end

local function updateListCanvas(rowCount)
	local contentHeight = math.max(0, rowCount * ROW_STEP)
	list.CanvasSize = UDim2.new(0, 0, 0, contentHeight)
	list.ScrollBarThickness = contentHeight > VISIBLE_LIST_HEIGHT and 5 or 0
end

local function findCommand(word)
	word = word:lower()
	for _, cmd in ipairs(commands) do
		if cmd.name == word then return cmd end
		for _, alias in ipairs(cmd.aliases) do
			if alias == word then return cmd end
		end
	end
	return nil
end

local function describe(cmd)
	local usage = cmd.usage ~= "" and (" " .. cmd.usage) or ""
	local tag = cmd.rank and (" (" .. cmd.rank .. ")") or ""
	return cmd.name .. usage .. tag .. "  -  " .. cmd.desc
end

local currentMatches = {}

local function refreshList()
	clearRows()
	currentMatches = {}

	local text = (cmdBar.Text:gsub("^%s*/", ""))
	local first = text:match("^%s*(%S*)") or ""
	local hasSpace = text:match("^%s*%S+%s") ~= nil

	-- Keep the suggestion panel empty until the user types a command prefix.
	-- This also prevents every command from appearing when the bar first opens.
	if first == "" then
		return
	end

	if hasSpace then
		-- already typing arguments: just show that command's usage
		local cmd = findCommand(first)
		if cmd then
			currentMatches = { cmd }
			rows[1].Text = describe(cmd)
			rows[1].TextColor3 = hasRank(cmd.rank) and WHITE or GREY
			rows[1].Visible = true
			updateListCanvas(1)
		end
		return
	end

	first = first:lower()
	for _, cmd in ipairs(commands) do
		local hit = cmd.name:sub(1, #first) == first
		if not hit then
			for _, alias in ipairs(cmd.aliases) do
				if alias:sub(1, #first) == first then
					hit = true
					break
				end
			end
		end
		if hit then
			table.insert(currentMatches, cmd)
		end
	end

	local shownCount = math.min(#currentMatches, #rows)
	for i = 1, shownCount do
		local cmd = currentMatches[i]
		local row = rows[i]
		row.Text = describe(cmd)
		row.TextColor3 = hasRank(cmd.rank) and WHITE or GREY -- grey = you can't use it
		row.Visible = true
	end
	updateListCanvas(shownCount)
end

---------------------------------------------------------------------
-- Open / close (fade in / fade out) + notifications
---------------------------------------------------------------------
local isOpen = false
local noticeToken = 0
local hideToken = 0
local ignoreDotUntil = 0 -- while this is in the future, a leading "." is deleted

local function hideBar()
	commandBar.Visible = false
	cmdBar.Text = ""
	clearRows()
end

-- Show command feedback as a toast; the command bar itself stays title-free.
local function notify(text)
	local env2 = (getgenv and getgenv()) or _G
	if type(env2.BH_SHOWTOAST) == "function" then
		env2.BH_SHOWTOAST("Command", tostring(text), "info")
	end
end

local function setOpen(open)
	if open == isOpen then return end
	isOpen = open
	hideToken += 1
	local myHide = hideToken

	if open then
		noticeToken += 1
		commandBar.Visible = true
		forceTextVisible()          -- text is instantly solid white (no more invisible typing)
		refreshList()
		fadeBackgrounds(true)       -- only backgrounds fade
		cmdBar:CaptureFocus()
	else
		fadeBackgrounds(false)
		task.delay(FADE.Time, function()
			if not isOpen and myHide == hideToken then
				hideBar()
			end
		end)
	end
end

local function runCommand(text)
	text = text:gsub("^%s*/", "")
	local words = {}
	for word in text:gmatch("%S+") do
		table.insert(words, word)
	end
	if #words == 0 then return end

	local name = table.remove(words, 1)
	local cmd = findCommand(name)
	if not cmd then
		notify("Unknown command: " .. name)
		return
	end
	if not hasRank(cmd.rank) then
		notify("You need " .. cmd.rank)
		return
	end

	local ok, result = pcall(cmd.run, words)
	if not ok then
		warn("Command error:", result)
		notify("Command failed")
	elseif result then
		notify(result)
	end
end

hideBar()

bind(cmdBar:GetPropertyChangedSignal("Text"), function()
	-- remove the "." that the key press types into the bar
	if os.clock() < ignoreDotUntil and cmdBar.Text:sub(1, 1) == "." then
		cmdBar.Text = cmdBar.Text:sub(2)
		return
	end
	if isOpen then
		refreshList()
		forceTextVisible()  -- keep text solid while typing
	end
end)

bind(cmdBar.FocusLost, function(enterPressed)
	local text = cmdBar.Text
	setOpen(false)
	if enterPressed then
		runCommand(text)
	end
end)

-- True for the "." key: normal period, numpad dot, or any key whose character is "."
local function isOpenKey(input)
	if input.KeyCode == BAR_OPEN_KEY or input.KeyCode == Enum.KeyCode.KeypadPeriod then
		return true
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local ok, text = pcall(function()
			return UserInputService:GetStringForKeyCode(input.KeyCode)
		end)
		return ok and text == "."
	end
	return false
end

local function openFromKey()
	if isOpen then return end
	ignoreDotUntil = os.clock() + 0.7 -- the "." typed by the key press is deleted
	cmdBar.Text = ""
	setOpen(true)
end

bind(UserInputService.InputBegan, function(input, processed)
	-- Tab: autocomplete the first match while typing
	if input.KeyCode == Enum.KeyCode.Tab and isOpen and cmdBar:IsFocused() then
		local cmd = currentMatches[1]
		if cmd then
			RunService.Heartbeat:Wait()
			local slash = cmdBar.Text:match("^%s*/") and "/" or ""
			cmdBar.Text = slash .. cmd.name .. " "
			cmdBar.CursorPosition = #cmdBar.Text + 1
		end
		return
	end

	-- note: we do NOT stop when "processed" is true, because Roblox's emote wheel
	-- also uses "." and marks the key as already used
	if isOpen then return end
	if UserInputService:GetFocusedTextBox() then return end

	if isOpenKey(input) then
		openFromKey()
	end
end)

-- Grab "." before Roblox's emote wheel can take it
pcall(function()
	ContextActionService:BindActionAtPriority("KCoreOpenBar", function(_, state)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if isOpen or UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		task.spawn(openFromKey)
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 1000, BAR_OPEN_KEY, Enum.KeyCode.KeypadPeriod)
end)
table.insert(conns, {
	Disconnect = function()
		pcall(function()
			ContextActionService:UnbindAction("KCoreOpenBar")
		end)
	end,
})

if DISABLE_EMOTE_MENU then
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
	end)
end

-- On-screen keyboards don't send key presses. So if you press "." on the keyboard as the
-- first character in any text box, that "." is removed and the command bar opens instead.
if DOT_IN_TEXTBOX then
	local dotConn

	bind(UserInputService.TextBoxFocused, function(box)
		if dotConn then
			dotConn:Disconnect()
			dotConn = nil
		end
		if box == cmdBar then return end
		local ok, conn = pcall(function()
			return box:GetPropertyChangedSignal("Text"):Connect(function()
				if box.Text == "." and not isOpen then
					box.Text = ""
					box:ReleaseFocus()
					task.defer(function()
						ignoreDotUntil = os.clock() + 0.7
						cmdBar.Text = ""
						setOpen(true)
					end)
				end
			end)
		end)
		if ok then dotConn = conn end
	end)

	bind(UserInputService.TextBoxFocusReleased, function()
		if dotConn then
			dotConn:Disconnect()
			dotConn = nil
		end
	end)
end

print("KCore: command bar ready")

end

local function buildAdminPanel()

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "KCoreAdminPanel"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 102
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui
table.insert(guis, screenGui)

---------------------------------------------------------------------
-- Your playtime counts from when this script started
---------------------------------------------------------------------
local sessionStart = os.time()

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d:%02d", seconds // 3600, (seconds % 3600) // 60, seconds % 60)
end

---------------------------------------------------------------------
-- Admin Panel (same structure/values as the Commands window, wider)
-- Admin (Frame)
--   BG (Frame) | Bar (Frame)
--   Home (ScrollingFrame) | Tabs (Frame)
--   Close (TextButton) | Hide (TextButton) | Title (TextLabel)
---------------------------------------------------------------------
local WINDOW_W = 500
local WINDOW_ROW = 20

local function scrollProps(props)
	local base = {
		Active = true,
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.new(0, 0, 0, 41),
		Size = UDim2.new(1, 0, 0, 240),
		CanvasSize = UDim2.new(1, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = WHITE,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollingEnabled = true,
		VerticalScrollBarPosition = Enum.VerticalScrollBarPosition.Right,
		TopImage = "rbxassetid://305807549",
		MidImage = "rbxassetid://305807572",
		BottomImage = "rbxassetid://305807605",
		ZIndex = 7,
	}
	for k, v in pairs(props) do
		base[k] = v
	end
	return base
end

local win = make("Frame", {
	Name = "Admin",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = PANEL_POSITION,
	Size = UDim2.new(0, WINDOW_W, 0, 20),
	ZIndex = 6,
	Visible = false,
}, screenGui)

local winBG = make("Frame", {
	Name = "BG",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.75,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 21),
	Size = UDim2.new(1, 0, 0, 260),
	ZIndex = 6,
}, win)

local winBar = make("Frame", {
	Name = "Bar",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.75,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	ZIndex = 6,
}, win)

-- Tabs bar (right under the title bar)
local winTabs = make("Frame", {
	Name = "Tabs",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 21),
	Size = UDim2.new(1, 0, 0, 20),
	ZIndex = 7,
}, win)

local homeTab = make("TextButton", {
	Name = "Home",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 5, 0, 1),
	Size = UDim2.new(0, 70, 0, 18),
	Font = Enum.Font.SourceSansBold,
	Text = "Home",
	TextColor3 = WHITE,
	TextSize = 16,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	ZIndex = 8,
}, winTabs)

local playersTab = make("TextButton", {
	Name = "PlayersTab",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.85,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 80, 0, 1),
	Size = UDim2.new(0, 70, 0, 18),
	Font = Enum.Font.SourceSansBold,
	Text = "Players",
	TextColor3 = WHITE,
	TextSize = 16,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	ZIndex = 8,
}, winTabs)

-- Page: Home
local homePage = make("ScrollingFrame", scrollProps({
	Name = "HomePage",
}))
homePage.Parent = win

local GREY = Color3.fromRGB(200, 200, 200)
local GREEN = Color3.fromRGB(90, 220, 120)
local YELLOW = Color3.fromRGB(240, 200, 70)
local RED = Color3.fromRGB(235, 90, 90)
local BLUE = Color3.fromRGB(90, 160, 255)

make("TextLabel", {
	Name = "Welcome",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 6),
	Size = UDim2.new(1, 0, 0, 26),
	Font = Enum.Font.SourceSansBold,
	Text = "Welcome to my Admin Panel",
	TextColor3 = WHITE,
	TextSize = 24,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 7,
}, homePage)

local subtitleLabel = make("TextLabel", {
	Name = "Greeting",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 32),
	Size = UDim2.new(1, 0, 0, 18),
	Font = Enum.Font.SourceSans,
	Text = "",
	TextColor3 = GREY,
	TextSize = 16,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 7,
}, homePage)

-- thin divider under the greeting
make("Frame", {
	Name = "Divider",
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.8,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 10, 0, 54),
	Size = UDim2.new(1, -20, 0, 1),
	ZIndex = 7,
}, homePage)

-- Stat boxes: 3 per row, in a grid
local statsHolder = make("Frame", {
	Name = "Stats",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 5, 0, 64),
	Size = UDim2.new(1, -10, 0, 124),
	ZIndex = 7,
}, homePage)

make("UIGridLayout", {
	CellSize = UDim2.new(1 / 3, -4, 0, 58),
	CellPadding = UDim2.new(0, 6, 0, 8),
	FillDirection = Enum.FillDirection.Horizontal,
	SortOrder = Enum.SortOrder.LayoutOrder,
}, statsHolder)

local cardOrder = 0
local function makeCard(name, label, accent)
	cardOrder += 1
	local card = make("Frame", {
		Name = name,
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		LayoutOrder = cardOrder,
		ZIndex = 7,
	}, statsHolder)
	make("UICorner", { CornerRadius = UDim.new(0, 4) }, card)
	make("Frame", { -- colored strip on the left
		Name = "Accent",
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 3, 1, 0),
		ZIndex = 8,
	}, card)
	make("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 10, 0, 4),
		Size = UDim2.new(1, -14, 0, 18),
		Font = Enum.Font.SourceSansBold,
		Text = label,
		TextColor3 = GREY,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 8,
	}, card)
	local value = make("TextLabel", {
		Name = "Value",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 10, 0, 22),
		Size = UDim2.new(1, -14, 0, 28),
		Font = Enum.Font.SourceSansBold,
		Text = "...",
		TextColor3 = WHITE,
		TextSize = 22,
		TextStrokeColor3 = BLACK,
		TextStrokeTransparency = 0.75,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 8,
	}, card)
	return value, card
end

local playersValue, playersCard = makeCard("PlayersBox", "Players", GREEN)
local serverTimeValue = makeCard("ServerPlaytimeBox", "Server playtime", BLUE)
local yourTimeValue = makeCard("YourPlaytimeBox", "Your playtime", BLUE)
local gameValue = makeCard("GamesBox", "Games", Color3.fromRGB(190, 130, 255))
local pingValue = makeCard("PingBox", "Ping", YELLOW)
local fpsValue = makeCard("FpsBox", "FPS", YELLOW)

-- bar under the Players number: fills up as the server fills up
local playersBarBG = make("Frame", {
	Name = "BarBG",
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.8,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 10, 1, -6),
	Size = UDim2.new(1, -18, 0, 3),
	ZIndex = 8,
}, playersCard)
local playersFill = make("Frame", {
	Name = "Fill",
	BackgroundColor3 = GREEN,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 0, 1, 0),
	ZIndex = 9,
}, playersBarBG)

-- Games = the name of this game
gameValue.Text = game.Name
task.spawn(function()
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfo(game.PlaceId)
	end)
	if ok and info and info.Name then
		gameValue.Text = info.Name
	end
end)

-- Page: Players (search box on top, one row per player below)
local playersPage = make("Frame", {
	Name = "PlayersPage",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 41),
	Size = UDim2.new(1, 0, 0, 240),
	ZIndex = 7,
	Visible = false,
}, win)

local playerSearch = make("TextBox", {
	Name = "Search",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	ClearTextOnFocus = false,
	ClipsDescendants = true,
	Position = UDim2.new(0, 5, 0, 3),
	Size = UDim2.new(1, -10, 0, 22),
	Font = Enum.Font.SourceSansBold,
	Text = "",
	PlaceholderText = "Search players",
	PlaceholderColor3 = Color3.fromRGB(128, 128, 128),
	TextColor3 = WHITE,
	TextSize = 16,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 8,
}, playersPage)
make("UICorner", { CornerRadius = UDim.new(0, 4) }, playerSearch)

local playersList = make("ScrollingFrame", scrollProps({
	Name = "PlayersList",
	Position = UDim2.new(0, 0, 0, 30),
	Size = UDim2.new(1, 0, 0, 210),
}))
playersList.Parent = playersPage

-- Page: player Info, and page: list of people (friends etc.). No tabs on these.
local infoPage = make("ScrollingFrame", scrollProps({
	Name = "InfoPage",
	Position = UDim2.new(0, 0, 0, 21),
	Size = UDim2.new(1, 0, 0, 260),
	Visible = false,
}))
infoPage.Parent = win

local peoplePage = make("ScrollingFrame", scrollProps({
	Name = "PeoplePage",
	Position = UDim2.new(0, 0, 0, 21),
	Size = UDim2.new(1, 0, 0, 260),
	Visible = false,
}))
peoplePage.Parent = win

local backButton = make("TextButton", {
	Name = "Back",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 4, 0, 0),
	Size = UDim2.new(0, 24, 0, 20),
	Font = Enum.Font.SourceSansBold,
	Text = "<",
	TextColor3 = WHITE,
	TextSize = 22,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	Visible = false,
	ZIndex = 8,
}, win)

local winClose = make("TextButton", {
	Name = "Close",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(1, -20, 0, 0),
	Size = UDim2.new(0, 20, 0, 20),
	Font = Enum.Font.Arial,
	Text = "X",
	TextColor3 = WHITE,
	TextSize = 18,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	Modal = true,
	ZIndex = 7,
}, win)

local winHide = make("TextButton", {
	Name = "Hide",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(1, -40, 0, 0),
	Size = UDim2.new(0, 20, 0, 20),
	Font = Enum.Font.Arial,
	Text = "+",
	TextColor3 = WHITE,
	TextSize = 24,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	Modal = true,
	ZIndex = 7,
}, win)

local winTitle = make("TextLabel", {
	Name = "Title",
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 5, 0, 0),
	Size = UDim2.new(1, -45, 0, 20),
	Font = Enum.Font.SourceSansBold,
	Text = PANEL_TITLE,
	TextColor3 = WHITE,
	TextSize = 18,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 7,
}, win)

---------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------
local expanded = true
local mode = "home" -- "home", "players", "info" or "people"

local extraPages = {} -- [mode] = { page, tab } for Chat, Protections, ScriptBlox, Commands
local subPages = {}   -- [mode] = page inside the panel with the < button (like Info)

local function applyVisibility()
	local sub = mode == "info" or mode == "people" or subPages[mode] ~= nil
	winBG.Visible = expanded
	winTabs.Visible = expanded and not sub
	homePage.Visible = expanded and mode == "home"
	playersPage.Visible = expanded and mode == "players"
	infoPage.Visible = expanded and mode == "info"
	peoplePage.Visible = expanded and mode == "people"
	backButton.Visible = sub
	winTitle.Position = UDim2.new(0, sub and 32 or 5, 0, 0)
	winHide.Text = expanded and "-" or "+"
	for key, extra in pairs(extraPages) do
		extra.page.Visible = expanded and mode == key
		extra.tab.BackgroundTransparency = mode == key and 0.4 or 0.75
	end
	for key, page in pairs(subPages) do
		page.Visible = expanded and mode == key
	end
	homeTab.BackgroundTransparency = mode == "home" and 0.4 or 0.75
	playersTab.BackgroundTransparency = mode == "players" and 0.4 or 0.75
end

-- FPS counter
local frames, fps, acc = 0, 0, 0
bind(RunService.Heartbeat, function(dt)
	frames += 1
	acc += dt
	if acc >= 0.5 then
		fps = math.floor(frames / acc + 0.5)
		frames = 0
		acc = 0
	end
end)

local function getPing()
	local ok, ms = pcall(function()
		return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if ok and ms then return math.floor(ms) end
	local ok2, p = pcall(function()
		return localPlayer:GetNetworkPing() * 2000
	end)
	return ok2 and math.floor(p) or nil
end

local function updateSubtitle()
	local level = myLevel()
	subtitleLabel.Text = "Hello, " .. localPlayer.DisplayName .. "  |  Rank: "
		.. (level > 0 and RANKS[level] or "none")
end

-- Home: refresh the stat boxes
local function updateHome()
	local count, max = #Players:GetPlayers(), Players.MaxPlayers
	local frac = max > 0 and math.clamp(count / max, 0, 1) or 0
	local fullColor = frac >= 0.9 and RED or (frac >= 0.6 and YELLOW or GREEN)
	playersValue.Text = count .. "/" .. max
	playersValue.TextColor3 = fullColor
	playersFill.Size = UDim2.new(frac, 0, 1, 0)
	playersFill.BackgroundColor3 = fullColor

	serverTimeValue.Text = formatTime(Workspace.DistributedGameTime)
	yourTimeValue.Text = formatTime(os.time() - sessionStart)

	local ping = getPing()
	if ping then
		pingValue.Text = ping .. " ms"
		pingValue.TextColor3 = ping < 100 and GREEN or (ping < 200 and YELLOW or RED)
	else
		pingValue.Text = "-"
		pingValue.TextColor3 = WHITE
	end

	fpsValue.Text = tostring(fps)
	fpsValue.TextColor3 = fps >= 50 and GREEN or (fps >= 30 and YELLOW or RED)
end

local function goHome()
	mode = "home"
	applyVisibility()
	updateSubtitle()
	updateHome()
end

---------------------------------------------------------------------
-- Players tab: search, click a player to open View/Unview + TP
---------------------------------------------------------------------
local expandedPlayer = nil
local playerRowFrames = {}

local function teleportTo(target)
	local myChar = localPlayer.Character
	if not (myChar and myChar:FindFirstChild("HumanoidRootPart")) then
		return "No character"
	end
	local targetRoot = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if not targetRoot then
		return "No target"
	end
	local ok = pcall(function()
		myChar:PivotTo(targetRoot.CFrame * CFrame.new(0, 0, 3))
	end)
	return ok and "Done" or "Failed"
end

local function makeActionButton(parent, text, position, size)
	return make("TextButton", {
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		Position = position,
		Size = size,
		Font = Enum.Font.SourceSansBold,
		Text = text,
		TextColor3 = WHITE,
		TextSize = 18,
		TextStrokeColor3 = BLACK,
		TextStrokeTransparency = 0.75,
		ZIndex = 9,
	}, parent)
end

local function thumb(userId)
	return "rbxthumb://type=AvatarHeadShot&id=" .. userId .. "&w=150&h=150"
end

local function makeText(parent, text, position, size, textSize, props)
	local base = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = position,
		Size = size,
		Font = Enum.Font.SourceSans,
		Text = text,
		TextColor3 = WHITE,
		TextSize = textSize,
		TextStrokeColor3 = BLACK,
		TextStrokeTransparency = 0.75,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 8,
	}
	for k, v in pairs(props or {}) do
		base[k] = v
	end
	return make("TextLabel", base, parent)
end

local function makeAvatar(parent, userId, position, size)
	local image = make("ImageLabel", {
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		Position = position,
		Size = size,
		Image = thumb(userId),
		ZIndex = 8,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, image)
	return image
end

local function makeRow(parent, y, height)
	local row = make("Frame", {
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 5, 0, y),
		Size = UDim2.new(1, -15, 0, height),
		ZIndex = 7,
	}, parent)
	return row
end

---------------------------------------------------------------------
-- Info page and people lists
---------------------------------------------------------------------
local navStack = {} -- pages you can go back through with <
local pageToken = 0 -- ignores late results after you left a page
local infoItems, peopleItems = {}, {}
local goPlayers, showInfo -- defined below

local function clearItems(list)
	for _, item in ipairs(list) do
		item:Destroy()
	end
	table.clear(list)
end

local function openPage(render)
	table.insert(navStack, render)
	render()
end

local function goBack()
	table.remove(navStack)
	local previous = navStack[#navStack]
	if previous then
		previous()
	else
		goPlayers()
	end
end

-- open one of the panel's own pages; "<" goes back to the tab named backMode
local function openSubPage(key, backMode)
	if not win.Visible and adminApi.open then
		adminApi.open()
	end
	table.clear(navStack)
	table.insert(navStack, function()
		mode = backMode
		applyVisibility()
	end)
	openPage(function()
		mode = key
		pageToken += 1
		expanded = true
		applyVisibility()
	end)
end

local function fetchFriends(userId)
	local result = {}
	local ok = pcall(function()
		local pages = Players:GetFriendsAsync(userId)
		while true do
			for _, friend in ipairs(pages:GetCurrentPage()) do
				table.insert(result, { id = friend.Id, name = friend.Username, display = friend.DisplayName })
			end
			if pages.IsFinished then break end
			pages:AdvanceToNextPageAsync()
		end
	end)
	return ok, result
end

-- Followers/Following NUMBERS need web access (game:HttpGet). Shows N/A when not allowed.
local function fetchCount(userId, kind)
	local ok, count = pcall(function()
		local body = game:HttpGet("https://friends.roproxy.com/v1/users/" .. userId .. "/" .. kind .. "/count")
		return HttpService:JSONDecode(body).count
	end)
	return ok and count or nil
end

local function showPeople(title, userId, isFriends)
	mode = "people"
	pageToken += 1
	local token = pageToken
	clearItems(peopleItems)
	applyVisibility()
	peoplePage.CanvasPosition = Vector2.new(0, 0)
	peoplePage.CanvasSize = UDim2.new(1, 0, 0, 0)

	local header = makeText(peoplePage, title, UDim2.new(0, 8, 0, 4), UDim2.new(1, -20, 0, 22), 20,
		{ Font = Enum.Font.SourceSansBold })
	table.insert(peopleItems, header)

	local status = makeText(peoplePage, "Loading...", UDim2.new(0, 8, 0, 32), UDim2.new(1, -20, 0, 44), 18,
		{ TextColor3 = GREY, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
	table.insert(peopleItems, status)

	if not isFriends then
		status.Text = "Roblox now needs a login to see this list, so it can't be shown in game."
		return
	end

	task.spawn(function()
		local ok, friends = fetchFriends(userId)
		if token ~= pageToken then return end
		if not ok then
			status.Text = "Could not load friends."
			return
		end
		if #friends == 0 then
			status.Text = "No friends to show."
			return
		end
		status:Destroy()
		header.Text = title .. " (" .. #friends .. ")"
		local y = 32
		for _, friend in ipairs(friends) do
			local row = makeRow(peoplePage, y, 40)
			table.insert(peopleItems, row)
			makeAvatar(row, friend.id, UDim2.new(0, 4, 0, 3), UDim2.new(0, 34, 0, 34))
			makeText(row, friend.display .. " (@" .. friend.name .. ")",
				UDim2.new(0, 46, 0, 0), UDim2.new(1, -116, 1, 0), 18)
			local info = makeActionButton(row, "Info", UDim2.new(1, -64, 0, 6), UDim2.new(0, 58, 0, 28))
			info.Activated:Connect(function()
				openPage(function() showInfo(friend) end)
			end)
			y += 44
		end
		peoplePage.CanvasSize = UDim2.new(1, 0, 0, y + 4)
	end)
end

-- user = { id = number, name = username, display = nickname }
showInfo = function(user)
	mode = "info"
	pageToken += 1
	local token = pageToken
	clearItems(infoItems)
	applyVisibility()
	infoPage.CanvasPosition = Vector2.new(0, 0)
	infoPage.CanvasSize = UDim2.new(1, 0, 0, 260)

	local function keep(item)
		table.insert(infoItems, item)
		return item
	end

	keep(makeAvatar(infoPage, user.id, UDim2.new(0, 8, 0, 8), UDim2.new(0, 100, 0, 100)))
	keep(makeText(infoPage, "Id: " .. user.id, UDim2.new(0, 120, 0, 16), UDim2.new(1, -135, 0, 24), 20))
	keep(makeText(infoPage, "Nickname: " .. user.display, UDim2.new(0, 120, 0, 46), UDim2.new(1, -135, 0, 24), 20))
	keep(makeText(infoPage, "User: @" .. user.name, UDim2.new(0, 120, 0, 76), UDim2.new(1, -135, 0, 24), 20))

	local function countButton(label, column)
		local button = keep(makeActionButton(infoPage, label .. "\n...",
			UDim2.new((column - 1) / 3, 6, 0, 116), UDim2.new(1 / 3, -12, 0, 46)))
		button.BackgroundTransparency = 0.5
		button.TextSize = 18
		return button
	end
	local followersButton = countButton("Followers", 1)
	local followingButton = countButton("Following", 2)
	local friendsButton = countButton("Friends", 3)

	local function open(label, isFriends)
		openPage(function()
			showPeople(user.display .. " - " .. label, user.id, isFriends)
		end)
	end
	followersButton.Activated:Connect(function() open("Followers", false) end)
	followingButton.Activated:Connect(function() open("Following", false) end)
	friendsButton.Activated:Connect(function() open("Friends", true) end)

	task.spawn(function()
		local count = fetchCount(user.id, "followers")
		if token == pageToken then followersButton.Text = "Followers\n" .. (count or "N/A") end
	end)
	task.spawn(function()
		local count = fetchCount(user.id, "followings")
		if token == pageToken then followingButton.Text = "Following\n" .. (count or "N/A") end
	end)
	task.spawn(function()
		local ok, friends = fetchFriends(user.id)
		if token == pageToken then friendsButton.Text = "Friends\n" .. (ok and #friends or "N/A") end
	end)

	local function divider(y)
		keep(make("Frame", {
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 6, 0, y),
			Size = UDim2.new(1, -16, 0, 1),
			ZIndex = 8,
		}, infoPage))
	end
	divider(172)
	keep(makeText(infoPage, "Items inventory (wearing now)", UDim2.new(0, 8, 0, 176), UDim2.new(1, -20, 0, 24), 20,
		{ Font = Enum.Font.SourceSansBold }))
	divider(204)
	local status = keep(makeText(infoPage, "Loading...", UDim2.new(0, 8, 0, 212), UDim2.new(1, -20, 0, 24), 18,
		{ TextColor3 = GREY }))

	task.spawn(function()
		local ok, appearance = pcall(function()
			return Players:GetCharacterAppearanceInfoAsync(user.id)
		end)
		if token ~= pageToken then return end
		if not ok or not appearance.assets or #appearance.assets == 0 then
			status.Text = ok and "No items." or "Could not load items."
			return
		end
		status:Destroy()
		for i, asset in ipairs(appearance.assets) do
			local column = (i - 1) % 5
			local line = math.floor((i - 1) / 5)
			local cell = keep(make("Frame", {
				BackgroundColor3 = BLACK,
				BackgroundTransparency = 0.6,
				BorderSizePixel = 0,
				Position = UDim2.new(column / 5, 6, 0, 212 + line * 104),
				Size = UDim2.new(1 / 5, -8, 0, 100),
				ZIndex = 7,
			}, infoPage))
			make("UICorner", { CornerRadius = UDim.new(0, 4) }, cell)
			make("ImageLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.new(0.5, -30, 0, 4),
				Size = UDim2.new(0, 60, 0, 60),
				Image = "rbxthumb://type=Asset&id=" .. asset.id .. "&w=150&h=150",
				ZIndex = 8,
			}, cell)
			makeText(cell, asset.name, UDim2.new(0, 3, 0, 66), UDim2.new(1, -6, 0, 32), 14, {
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
		end
		infoPage.CanvasSize = UDim2.new(1, 0, 0, 212 + math.ceil(#appearance.assets / 5) * 104 + 6)
	end)
end

---------------------------------------------------------------------
-- Players list: avatar + name; click the line for View / TP / Info
---------------------------------------------------------------------
local playerEntries = {} -- { player, row, name, arrow, viewButton }
local SLIDE = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CLOSED_H, OPEN_H = 40, 76

-- place every line; with animate = true they slide open/closed
local function layoutPlayers(animate)
	local y = 3
	for _, entry in ipairs(playerEntries) do
		local isOpen = expandedPlayer == entry.player
		local goal = {
			Position = UDim2.new(0, 5, 0, y),
			Size = UDim2.new(1, -15, 0, isOpen and OPEN_H or CLOSED_H),
		}
		if animate then
			TweenService:Create(entry.row, SLIDE, goal):Play()
		else
			entry.row.Position = goal.Position
			entry.row.Size = goal.Size
		end
		entry.arrow.Text = isOpen and "-" or "+"
		y += (isOpen and OPEN_H or CLOSED_H) + 4
	end
	if #playerEntries > 0 then
		playersList.CanvasSize = UDim2.new(1, 0, 0, y + 3)
	end
end

-- update "[viewing]" and View/Unview without rebuilding the list
local function updateViewState()
	for _, entry in ipairs(playerEntries) do
		local p = entry.player
		local tag = (p == localPlayer and "  (you)" or "") .. (viewState.target == p and "  [viewing]" or "")
		entry.name.Text = p.DisplayName .. " (@" .. p.Name .. ")" .. tag
		if entry.viewButton then
			entry.viewButton.Text = viewState.target == p and "Unview" or "View"
		end
	end
end

table.insert(viewListeners, updateViewState)

local function refreshPlayers()
	local keepScroll = playersList.CanvasPosition
	clearItems(playerRowFrames)
	table.clear(playerEntries)

	local query = playerSearch.Text:lower()
	query = query:gsub("^%s+", "")
	query = query:gsub("%s+$", "")

	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if query == "" or string.find(p.Name:lower(), query, 1, true)
			or string.find(p.DisplayName:lower(), query, 1, true) then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return a.Name:lower() < b.Name:lower()
	end)

	if #list == 0 then
		table.insert(playerRowFrames, makeText(playersList, "No players found",
			UDim2.new(0, 8, 0, 3), UDim2.new(1, -20, 0, 26), 18, { TextColor3 = GREY }))
		playersList.CanvasSize = UDim2.new(1, 0, 0, 33)
		return
	end

	for _, p in ipairs(list) do
		local row = makeRow(playersList, 0, CLOSED_H)
		row.ClipsDescendants = true -- hides the buttons while the line is closed
		table.insert(playerRowFrames, row)

		makeAvatar(row, p.UserId, UDim2.new(0, 4, 0, 3), UDim2.new(0, 34, 0, 34))

		local header = make("TextButton", { -- the whole line is clickable
			BackgroundTransparency = 1,
			Text = "",
			Size = UDim2.new(1, 0, 0, CLOSED_H),
			ZIndex = 9,
		}, row)
		header.Activated:Connect(function()
			expandedPlayer = expandedPlayer ~= p and p or nil
			layoutPlayers(true)
		end)

		local entry = {
			player = p,
			row = row,
			name = makeText(row, "", UDim2.new(0, 46, 0, 0), UDim2.new(1, -74, 0, CLOSED_H), 18),
			arrow = makeText(row, "+", UDim2.new(1, -24, 0, 0), UDim2.new(0, 20, 0, CLOSED_H), 22),
		}

		local user = { id = p.UserId, name = p.Name, display = p.DisplayName }
		local isMe = p == localPlayer
		local infoButton = makeActionButton(row, "Info",
			isMe and UDim2.new(0, 4, 0, 44) or UDim2.new(2 / 3, 2, 0, 44),
			isMe and UDim2.new(1, -8, 0, 28) or UDim2.new(1 / 3, -6, 0, 28))
		infoButton.Activated:Connect(function()
			table.clear(navStack)
			openPage(function() showInfo(user) end)
		end)

		if not isMe then
			entry.viewButton = makeActionButton(row, "View",
				UDim2.new(0, 4, 0, 44), UDim2.new(1 / 3, -6, 0, 28))
			entry.viewButton.Activated:Connect(function()
				if viewState.target == p then
					stopViewing()
				else
					startViewing(p)
				end
				updateViewState()
			end)

			local tpButton = makeActionButton(row, "TP",
				UDim2.new(1 / 3, 1, 0, 44), UDim2.new(1 / 3, -4, 0, 28))
			tpButton.Activated:Connect(function()
				tpButton.Text = teleportTo(p)
				task.delay(1.2, function()
					if tpButton.Parent then tpButton.Text = "TP" end
				end)
			end)
		end

		table.insert(playerEntries, entry)
	end

	updateViewState()
	layoutPlayers(false)
	playersList.CanvasPosition = keepScroll
end

goPlayers = function()
	mode = "players"
	pageToken += 1
	table.clear(navStack)
	applyVisibility()
	refreshPlayers()
end

---------------------------------------------------------------------
-- Look + helpers used by the Chat, Protections and ScriptBlox tabs
-- (black see-through cards + white text, same as the Home tab; no green)
---------------------------------------------------------------------
local LP = localPlayer
local Panel = BLACK
local TextHi = WHITE
local TextMid = Color3.fromRGB(200, 200, 200)
local TextLo = Color3.fromRGB(128, 128, 128)
local Accent = PANEL_ACCENT
local AccentDim = Color3.fromRGB(160, 160, 160)
local StrokeCol = Color3.fromRGB(200, 200, 200)
local Red = Color3.fromRGB(235, 90, 90)
local OkColor = Color3.fromRGB(235, 235, 235)
local CoreGui = game:GetService("CoreGui")

local function lbl(parent, text, size, color, font, xalign)
	return make("TextLabel", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 20),
		Font = font or Enum.Font.SourceSansBold,
		Text = text,
		TextSize = size + 2,
		TextColor3 = color,
		TextStrokeColor3 = BLACK,
		TextStrokeTransparency = 0.75,
		TextXAlignment = xalign or Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
	}, parent)
end

local function corner(obj, radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius >= 15 and radius or 4) }, obj)
end

-- no outlines (like the Home tab). Returns an invisible stroke so old tween code keeps working.
local function stroke(obj)
	return make("UIStroke", { Thickness = 0, Transparency = 1 }, obj)
end

-- small box at the top of the screen. kind: "success", "error", "info" or "loading"
-- returns { spinner, titleLbl, msgLbl, stroke, dismiss }; duration 0 = stays until dismiss()
local toastHolders = {}
local function toastHolder(side)
	local h = toastHolders[side]
	if h and h.gui.Parent then return h.frame end
	local left = side == "Left"
	local gui = make("ScreenGui", { Name = "KCoreToast", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 200 }, playerGui)
	table.insert(guis, gui)
	local frame = make("Frame", {
		AnchorPoint = Vector2.new(left and 0 or 1, 0),
		Position = UDim2.new(left and 0 or 1, left and 10 or -10, 0, 70),
		Size = UDim2.new(0, 300, 1, -80),
		BackgroundTransparency = 1,
	}, gui)
	make("UIListLayout", {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = left and Enum.HorizontalAlignment.Left or Enum.HorizontalAlignment.Right,
	}, frame)
	toastHolders[side] = { gui = gui, frame = frame }
	return frame
end

-- notification box. Settings > Notifications controls: master switch, side (Left / Right) and how long it stays.
-- kind: "success", "error", "info" or "loading"; duration 0 = stays until dismiss()
local toastOrder = 0
local function showToast(title, text, kind, duration)
	local env2 = (getgenv and getgenv()) or _G
	if env2.BH_NOTIFY_MASTER == false then
		-- notifications are switched off: hand back a harmless stand-in
		return { spinner = { Visible = false }, titleLbl = {}, msgLbl = {}, stroke = {}, dismiss = function() end }
	end
	local side = tostring(env2.BH_NOTIFY_SIDE or "Right"):lower() == "left" and "Left" or "Right"
	title = (tostring(title):gsub("<.->", ""))
	if title == "" then title = "Notification" end
	local accent = kind == "error" and Red or kind == "success" and Color3.fromRGB(90, 220, 120)
		or kind == "loading" and Color3.fromRGB(255, 200, 90) or Color3.fromRGB(120, 170, 255)
	toastOrder += 1
	local box = make("Frame", {
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		LayoutOrder = toastOrder,
	}, toastHolder(side))
	corner(box, 4)
	make("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = accent, BorderSizePixel = 0 }, box)
	local outline = make("UIStroke", {
		Color = accent, Thickness = 1, Transparency = 0.7,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, box)
	local textX = kind == "loading" and 34 or 14
	local spinner = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0),
		Size = UDim2.new(0, 20, 1, 0),
		Font = Enum.Font.SourceSansBold,
		Text = "|",
		TextColor3 = accent,
		TextSize = 20,
		Visible = kind == "loading",
	}, box)
	local titleLbl = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, textX, 0, 3),
		Size = UDim2.new(1, -textX - 8, 0, 20),
		Font = Enum.Font.SourceSansBold,
		Text = title,
		TextColor3 = WHITE,
		TextSize = 18,
		TextStrokeColor3 = BLACK,
		TextStrokeTransparency = 0.75,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, box)
	local msgLbl = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, textX, 0, 24),
		Size = UDim2.new(1, -textX - 8, 0, 18),
		Font = Enum.Font.SourceSans,
		Text = tostring(text),
		TextColor3 = Color3.fromRGB(200, 200, 200),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, box)
	local dismissed = false
	local function dismiss()
		if dismissed then return end
		dismissed = true
		box:Destroy()
	end
	if kind == "loading" then
		task.spawn(function()
			local frames = { "|", "/", "-", "\\" }
			local i = 0
			while not dismissed and spinner.Visible do
				i = i % #frames + 1
				spinner.Text = frames[i]
				task.wait(0.12)
			end
		end)
	end
	if duration ~= 0 then
		task.delay(duration or tonumber(env2.BH_NOTIFY_TIME) or 2.5, dismiss)
	end
	return { spinner = spinner, titleLbl = titleLbl, msgLbl = msgLbl, stroke = outline, dismiss = dismiss }
end
do
	local env2 = (getgenv and getgenv()) or _G
	env2.BH_SHOWTOAST = showToast
end

local function popIn() end -- (the ScriptBlox cards animate themselves)

-- Executors name their HTTP function differently, so use whichever one exists
local function httpRequest(method, url, body)
	local fn = (syn and syn.request) or http_request or request or (http and http.request)
		or (fluxus and fluxus.request)
	if not fn then return nil, "no http function" end
	local options = { Url = url, Method = method, Headers = { ["Content-Type"] = "application/json" } }
	if body then options.Body = body end
	local ok, res = pcall(fn, options)
	if ok then return res end
	return nil, res
end

local function httpOk(res)
	if not res then return false end
	local code = res.StatusCode or res.status_code
	if code then return code >= 200 and code < 300 end
	return res.Success == true
end

-- GET a url and decode the JSON (nil if anything fails)
local function httpGetJSON(url)
	local body
	pcall(function()
		if game.HttpGet then body = game:HttpGet(url) end
	end)
	if not body then
		local res = httpRequest("GET", url, nil)
		if res then body = res.Body or res.body end
	end
	if type(body) ~= "string" or body == "" then return nil end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(body)
	end)
	if ok then return data end
	return nil
end

-- run a script string (needs an executor's loadstring)
local function safeExecute(code)
	if not loadstring then return false, "loadstring not available" end
	local fn, err = loadstring(code)
	if not fn then return false, err end
	local ok, res = pcall(fn)
	return ok, res
end

-- Chat rank numbers: 1 member, 2 Mods, 3 Admin, 4 HeadAdmin, 5 Co owner, 6 Owner (rainbow)
-- They follow the ONE shared Ranks list at the top of this script.
local Shared = setmetatable({
	premium = PREMIUM_UNLOCKED,
	basePremium = false,
	RANK_NAMES = { "Member", "Mods", "Admin", "HeadAdmin", "Co owner", "Owner" },
}, {
	__index = function(t, key)
		if key == "rank" then
			-- your own rank (plus a rank you were given with the rank commands), always up to date
			return math.max(myLevel() + 1, rawget(t, "grantRank") or 0)
		elseif key == "baseRank" then
			return myLevel() + 1
		end
		return nil
	end,
})

function Shared.rankOf(uid)
	uid = tonumber(uid)
	if not uid then return 1 end
	if uid == localPlayer.UserId then return Shared.rank end
	local level = 0
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId == uid then
		level = #RANKS
	end
	local plr = Players:GetPlayerByUserId(uid)
	for i, rankName in ipairs(RANKS) do
		for _, who in ipairs(RANK_USERS[rankName] or {}) do
			if who == uid or (type(who) == "string" and plr and who:lower() == plr.Name:lower()) then
				level = math.max(level, i)
			end
		end
	end
	return level + 1
end

-- What the Commands tab expects: rank lists, the view system, opening the panel, a lock cover
Shared.RANK_IDS = {}
for _, rankName in ipairs(RANKS) do
	local ids = {}
	for _, who in ipairs(RANK_USERS[rankName] or {}) do
		if type(who) == "number" then table.insert(ids, who) end
	end
	Shared.RANK_IDS[rankName] = ids
end
Shared.RANK_IDS["Co-owner"] = Shared.RANK_IDS["Co owner"]
Shared.PREMIUM_IDS = {}
Shared.recompute = function()
	Shared.premium = PREMIUM_UNLOCKED or rawget(Shared, "grantPremium") or false
end
Shared.view = viewState
Shared.viewStart = startViewing
Shared.viewStop = stopViewing
Shared.openPanel = function()
	if adminApi.open then
		adminApi.open()
	elseif adminApi.toggle then
		adminApi.toggle()
	end
end

function Shared.makeLock(page, title, text, isLocked)
	local overlay = make("Frame", {
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 60,
		Active = true,
		Visible = false,
	}, page)
	local t = lbl(overlay, title, 20, TextHi, nil, Enum.TextXAlignment.Center)
	t.Position = UDim2.new(0, 0, 0.5, -26)
	t.ZIndex = 61
	local s = lbl(overlay, text, 14, TextMid, Enum.Font.SourceSans, Enum.TextXAlignment.Center)
	s.Position = UDim2.new(0, 0, 0.5, 0)
	s.ZIndex = 61
	task.spawn(function()
		while overlay.Parent do
			overlay.Visible = isLocked() == true
			task.wait(1)
		end
	end)
end

-- the Commands tab opens its windows (command list, ranks, Anti-AFK) in their own screen gui
local gui = make("ScreenGui", {
	Name = "KCoreCmdWindows",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 103,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)
table.insert(guis, gui)

-- Content = the area under the tabs where the Chat, Protections, ScriptBlox and Commands pages live
local Content = make("Frame", {
	Name = "Content",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 41),
	Size = UDim2.new(1, 0, 0, 240),
	ZIndex = 7,
}, win)

-- ===================== CHAT + Gallery / GIF (panel — no Axer UI) =====================
local ChatPage
ChatPage = Instance.new("Frame", Content)
ChatPage.Name = "ChatPage"
ChatPage.BackgroundTransparency = 1
ChatPage.BorderSizePixel = 0
ChatPage.Size = UDim2.new(1, 0, 1, 0)
ChatPage.Visible = false
ChatPage.ZIndex = 3

local okChatBuild, errChatBuild = pcall(function()
do
    local CHAT_BASE = "https://axer-chat-v2-default-rtdb.asia-southeast1.firebasedatabase.app/"
    local ROOM = "AdminPanelChat/v25/global/messages"
    local POLL = 2.5
    local MAX_SHOW = 80
    local seen = {}
    local polling = false
    local lastSend = 0
    local galleryOpen = false
    local DEFAULT_GIFS = {
        { url = "rbxthumb://type=Asset&id=12573542769&w=150&h=150", name = "gif1", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=13297237968&w=150&h=150", name = "gif2", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=135055229700449&w=150&h=150", name = "gif3", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=14164452624&w=150&h=150", name = "gif4", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=118477781128724&w=150&h=150", name = "gif5", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=83990024276263&w=150&h=150", name = "gif6", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=15404150022&w=150&h=150", name = "gif7", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=168290988&w=150&h=150", name = "gif8", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=15149485377&w=150&h=150", name = "gif9", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=14742201370&w=150&h=150", name = "gif10", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=13329191544&w=150&h=150", name = "gif11", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=12753246648&w=150&h=150", name = "gif12", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=15314865297&w=150&h=150", name = "gif13", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=13276722238&w=150&h=150", name = "gif14", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=13249175283&w=150&h=150", name = "gif15", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=7037371946&w=150&h=150", name = "gif16", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=13967189767&w=150&h=150", name = "gif17", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=443560505&w=150&h=150", name = "gif18", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=13116796587&w=150&h=150", name = "gif19", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=14493140295&w=150&h=150", name = "gif20", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=2888515085&w=150&h=150", name = "gif21", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=13231918877&w=150&h=150", name = "gif22", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=9086717675&w=150&h=150", name = "gif23", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=14833591986&w=150&h=150", name = "gif24", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=16360873499&w=150&h=150", name = "gif25", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=129040222524985&w=150&h=150", name = "gif26", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=112758420253845&w=150&h=150", name = "gif27", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=95770046851932&w=150&h=150", name = "gif28", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=71442089462191&w=150&h=150", name = "gif29", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=98946997706325&w=150&h=150", name = "gif30", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=87239554144904&w=150&h=150", name = "gif31", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=75030286063678&w=150&h=150", name = "gif32", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=136413255954959&w=150&h=150", name = "gif33", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=83671542566237&w=150&h=150", name = "gif34", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=124047412639555&w=150&h=150", name = "gif35", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=130819442854007&w=150&h=150", name = "gif36", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=135700976643537&w=150&h=150", name = "gif37", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=107679067587993&w=150&h=150", name = "gif38", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=100722574482118&w=150&h=150", name = "gif39", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=102243712812624&w=150&h=150", name = "gif40", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=124145396344946&w=150&h=150", name = "gif41", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=77449075537615&w=150&h=150", name = "gif42", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=86278563388796&w=150&h=150", name = "gif43", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=113540856419753&w=150&h=150", name = "gif44", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=115062400395026&w=150&h=150", name = "gif45", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=91965007204396&w=150&h=150", name = "gif46", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=74143981281416&w=150&h=150", name = "gif47", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=128965568153551&w=150&h=150", name = "gif48", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=105612301516352&w=150&h=150", name = "gif49", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=81437059666138&w=150&h=150", name = "gif50", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=96930545429149&w=150&h=150", name = "gif51", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=90357041968118&w=150&h=150", name = "gif52", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=106503865025496&w=150&h=150", name = "gif53", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=107949395268622&w=150&h=150", name = "gif54", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=95112780943766&w=150&h=150", name = "gif55", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=90286953844894&w=150&h=150", name = "gif56", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=108550928457595&w=150&h=150", name = "gif57", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=111616336841381&w=150&h=150", name = "gif58", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=72793460663497&w=150&h=150", name = "gif59", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=97531898393056&w=150&h=150", name = "gif60", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=86402817297314&w=150&h=150", name = "gif61", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=108283809544243&w=150&h=150", name = "gif62", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=76757365751988&w=150&h=150", name = "gif63", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=134676873059671&w=150&h=150", name = "gif64", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=108796531608917&w=150&h=150", name = "gif65", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=87693756574279&w=150&h=150", name = "gif66", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=107991336904158&w=150&h=150", name = "gif67", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=102923210652647&w=150&h=150", name = "gif68", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=85407192167743&w=150&h=150", name = "gif69", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=127600871692693&w=150&h=150", name = "gif70", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=116671713835756&w=150&h=150", name = "gif71", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=91554946838716&w=150&h=150", name = "gif72", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=129299999390074&w=150&h=150", name = "gif73", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=112947637609310&w=150&h=150", name = "gif74", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=9535816766&w=150&h=150", name = "gif75", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=113433225859507&w=150&h=150", name = "gif76", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=129716842531162&w=150&h=150", name = "gif77", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=120533300214549&w=150&h=150", name = "gif78", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=121648840999566&w=150&h=150", name = "gif79", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=18260819726&w=150&h=150", name = "gif80", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=16199278981&w=150&h=150", name = "gif81", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=17597703320&w=150&h=150", name = "gif82", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=13166065031&w=150&h=150", name = "gif83", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=120578004452417&w=150&h=150", name = "gif84", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=12729122625&w=150&h=150", name = "gif85", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=9897741285&w=150&h=150", name = "gif86", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=130121292590990&w=150&h=150", name = "gif87", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=14036814111&w=150&h=150", name = "gif88", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=128535076379472&w=150&h=150", name = "gif89", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=12410868506&w=150&h=150", name = "gif90", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=88936593668553&w=150&h=150", name = "gif91", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=100088928101922&w=150&h=150", name = "gif92", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=16450680734&w=150&h=150", name = "gif93", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=12028496352&w=150&h=150", name = "gif94", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=12028382065&w=150&h=150", name = "gif95", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=18974318836&w=150&h=150", name = "gif96", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=86247165299072&w=150&h=150", name = "gif97", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=16172341273&w=150&h=150", name = "gif98", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=81322691393605&w=150&h=150", name = "gif99", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=14107602842&w=150&h=150", name = "gif100", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=124905421403275&w=150&h=150", name = "gif101", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=104386409157529&w=150&h=150", name = "gif102", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=96811408303163&w=150&h=150", name = "gif103", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=94625331166483&w=150&h=150", name = "gif104", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=92064377599037&w=150&h=150", name = "gif105", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=103845863474380&w=150&h=150", name = "gif106", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=90727287236387&w=150&h=150", name = "gif107", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=7530801913&w=150&h=150", name = "gif108", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=14412069881&w=150&h=150", name = "gif109", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=88780855152800&w=150&h=150", name = "gif110", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=71992024065641&w=150&h=150", name = "gif111", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=16022747924&w=150&h=150", name = "gif112", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=139094555259200&w=150&h=150", name = "gif113", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=17894229494&w=150&h=150", name = "gif114", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=96463708021010&w=150&h=150", name = "gif115", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=17883713384&w=150&h=150", name = "gif116", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=18355912002&w=150&h=150", name = "gif117", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=10180536602&w=150&h=150", name = "gif118", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=11818627075&w=150&h=150", name = "gif119", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=9142678957&w=150&h=150", name = "gif120", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=11623459250&w=150&h=150", name = "gif121", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=2245118763&w=150&h=150", name = "gif122", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=2094272667&w=150&h=150", name = "gif123", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=12053823662&w=150&h=150", name = "gif124", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=5292514021&w=150&h=150", name = "gif125", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=2790989672&w=150&h=150", name = "gif126", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=3072000000&w=150&h=150", name = "gif127", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=11648246819&w=150&h=150", name = "gif128", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=10149736922&w=150&h=150", name = "gif129", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=1049903144&w=150&h=150", name = "gif130", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=5663084305&w=150&h=150", name = "gif131", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=14790980059&w=150&h=150", name = "gif132", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=10982686736&w=150&h=150", name = "gif133", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=6754961478&w=150&h=150", name = "gif134", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=6892957751&w=150&h=150", name = "gif135", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=14334644220&w=150&h=150", name = "gif136", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=7118722842&w=150&h=150", name = "gif137", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=77649364&w=150&h=150", name = "gif138", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=4575171289&w=150&h=150", name = "gif139", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=2939688117&w=150&h=150", name = "gif140", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=377662481&w=150&h=150", name = "gif141", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=8602843662&w=150&h=150", name = "gif142", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=84406977929953&w=150&h=150", name = "gif143", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=99638752080138&w=150&h=150", name = "gif144", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=11648237431&w=150&h=150", name = "gif145", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=5883531940&w=150&h=150", name = "gif146", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=9597834616&w=150&h=150", name = "gif147", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=92917449577250&w=150&h=150", name = "gif148", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=135244211779631&w=150&h=150", name = "gif149", t = 0, preset = true },
        { url = "rbxthumb://type=Asset&id=106542899596174&w=150&h=150", name = "gif150", t = 0, preset = true }
    }
    for _, ch in ipairs(ChatPage:GetChildren()) do ch:Destroy() end
    ChatPage.ClipsDescendants = true

    local title = lbl(ChatPage, "CHAT", 15, TextHi)
    title.Position = UDim2.new(0, 4, 0, 2)
    title.Size = UDim2.new(1, -120, 0, 18)
    title.ZIndex = 4

    local sub = lbl(ChatPage, "Messages  •  GIF", 10, TextMid, Enum.Font.SourceSans)
    sub.Position = UDim2.new(0, 4, 0, 20)
    sub.Size = UDim2.new(1, -120, 0, 14)
    sub.ZIndex = 4

    local msgScroll = Instance.new("ScrollingFrame", ChatPage)
    msgScroll.Name = "MsgScroll"
    msgScroll.BackgroundColor3 = Panel
    msgScroll.BackgroundTransparency = 0.6
    msgScroll.BorderSizePixel = 0
    msgScroll.Position = UDim2.new(0, 0, 0, 40)
    msgScroll.Size = UDim2.new(1, 0, 1, -88)
    msgScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    msgScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    msgScroll.ScrollBarThickness = 3
    msgScroll.ScrollBarImageColor3 = Accent
    msgScroll.ZIndex = 4
    corner(msgScroll, 10)
    stroke(msgScroll, StrokeCol, 1, 0.4)

    local msgLay = Instance.new("UIListLayout", msgScroll)
    msgLay.Padding = UDim.new(0, 6)
    msgLay.SortOrder = Enum.SortOrder.LayoutOrder
    local msgPad = Instance.new("UIPadding", msgScroll)
    msgPad.PaddingTop = UDim.new(0, 8)
    msgPad.PaddingBottom = UDim.new(0, 8)
    msgPad.PaddingLeft = UDim.new(0, 8)
    msgPad.PaddingRight = UDim.new(0, 8)

    -- Gallery tray (slides over messages)
    local galTray = Instance.new("Frame", ChatPage)
    galTray.Name = "GalleryTray"
    galTray.BackgroundColor3 = BLACK
    galTray.BackgroundTransparency = 0.1
    galTray.BorderSizePixel = 0
    galTray.Position = UDim2.new(0, 0, 0, 40)
    galTray.Size = UDim2.new(1, 0, 1, -88)
    galTray.Visible = false
    galTray.ZIndex = 20
    corner(galTray, 10)
    stroke(galTray, AccentDim, 1, 0.35)

    local galTitle = lbl(galTray, "GIF", 12, TextHi, Enum.Font.SourceSansBold)
    galTitle.Position = UDim2.new(0, 10, 0, 8)
    galTitle.Size = UDim2.new(1, -20, 0, 16)
    galTitle.ZIndex = 21

    local galScroll = Instance.new("ScrollingFrame", galTray)
    galScroll.BackgroundTransparency = 1
    galScroll.Position = UDim2.new(0, 8, 0, 30)
    galScroll.Size = UDim2.new(1, -16, 1, -38)
    galScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    galScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    galScroll.ScrollBarThickness = 3
    galScroll.ScrollBarImageColor3 = Accent
    galScroll.ZIndex = 21
    local galLay = Instance.new("UIGridLayout", galScroll)
    galLay.CellSize = UDim2.new(0, 72, 0, 72)
    galLay.CellPadding = UDim2.new(0, 6, 0, 6)
    galLay.SortOrder = Enum.SortOrder.LayoutOrder

    local inputBar = Instance.new("Frame", ChatPage)
    inputBar.BackgroundColor3 = Panel
    inputBar.BackgroundTransparency = 0.6
    inputBar.BorderSizePixel = 0
    inputBar.AnchorPoint = Vector2.new(0, 1)
    inputBar.Position = UDim2.new(0, 0, 1, -4)
    inputBar.Size = UDim2.new(1, 0, 0, 40)
    inputBar.ZIndex = 25
    corner(inputBar, 10)
    stroke(inputBar, StrokeCol, 1, 0.4)

    local chatBox = Instance.new("TextBox", inputBar)
    chatBox.BackgroundTransparency = 1
    chatBox.Position = UDim2.new(0, 12, 0, 0)
    chatBox.Size = UDim2.new(1, -150, 1, 0)
    chatBox.Font = Enum.Font.SourceSans
    chatBox.PlaceholderText = "Message..."
    chatBox.PlaceholderColor3 = TextLo
    chatBox.Text = ""
    chatBox.TextColor3 = TextHi
    chatBox.TextSize = 15
    chatBox.TextXAlignment = Enum.TextXAlignment.Left
    chatBox.ClearTextOnFocus = false
    chatBox.ZIndex = 26

    local imgBtn = Instance.new("TextButton", inputBar)
    imgBtn.BackgroundColor3 = BLACK
    imgBtn.BackgroundTransparency = 0.6
    imgBtn.BorderSizePixel = 0
    imgBtn.AnchorPoint = Vector2.new(1, 0.5)
    imgBtn.Position = UDim2.new(1, -76, 0.5, 0)
    imgBtn.Size = UDim2.new(0, 60, 0, 28)
    imgBtn.Font = Enum.Font.SourceSansBold
    imgBtn.Text = "GIF"
    imgBtn.TextColor3 = TextHi
    imgBtn.TextSize = 13
    imgBtn.AutoButtonColor = false
    imgBtn.ZIndex = 26
    corner(imgBtn, 8)

    local sendBtn = Instance.new("TextButton", inputBar)
    sendBtn.BackgroundColor3 = BLACK
    sendBtn.BackgroundTransparency = 0.5
    sendBtn.BorderSizePixel = 0
    sendBtn.AnchorPoint = Vector2.new(1, 0.5)
    sendBtn.Position = UDim2.new(1, -8, 0.5, 0)
    sendBtn.Size = UDim2.new(0, 60, 0, 28)
    sendBtn.Font = Enum.Font.SourceSansBold
    sendBtn.Text = "Send"
    sendBtn.TextColor3 = WHITE
    sendBtn.TextSize = 14
    sendBtn.AutoButtonColor = false
    sendBtn.ZIndex = 26
    corner(sendBtn, 8)

    local orderN = 0
    local function scrollBottom()
        task.defer(function()
            msgScroll.CanvasPosition = Vector2.new(0, math.max(0, msgScroll.AbsoluteCanvasSize.Y))
        end)
    end

    -- Player profile: a page inside the panel, same look as the Info page
    local profile = make("ScrollingFrame", scrollProps({
        Name = "ProfilePage",
        Position = UDim2.new(0, 0, 0, 21),
        Size = UDim2.new(1, 0, 0, 260),
        Visible = false,
    }))
    profile.Parent = win
    subPages.profile = profile
    local profItems = {}

    local function openProfile(uid, userName, displayName, rank)
        uid = tonumber(uid) or 0
        if Shared.rankOf then
            rank = Shared.rankOf(uid)
        else
            rank = tonumber(rank) or 1
        end
        if uid == LP.UserId then
            rank = math.max(rank, tonumber(Shared.rank) or 1)
        end
        local rName = (Shared.RANK_NAMES and Shared.RANK_NAMES[rank]) or "Member"
        local user = {
            id = uid,
            name = tostring(userName or "?"),
            display = tostring(displayName or userName or "?"),
        }

        local function render()
            mode = "profile"
            pageToken += 1
            local token = pageToken
            clearItems(profItems)
            applyVisibility()
            profile.CanvasPosition = Vector2.new(0, 0)
            profile.CanvasSize = UDim2.new(1, 0, 0, 260)

            local function keep(item)
                table.insert(profItems, item)
                return item
            end

            keep(makeAvatar(profile, user.id, UDim2.new(0, 8, 0, 8), UDim2.new(0, 100, 0, 100)))
            local lines = { "Id: " .. user.id, "Nickname: " .. user.display, "User: @" .. user.name, "Rank: " .. rName }
            for i, text in ipairs(lines) do
                keep(makeText(profile, text, UDim2.new(0, 120, 0, 8 + (i - 1) * 26), UDim2.new(1, -135, 0, 24), 20))
            end

            local function copy(label, value)
                if setclipboard then setclipboard(tostring(value)) end
                showToast("Copied", label .. ": " .. tostring(value), "success")
            end
            local actions = {
                { "Copy User", function() copy("User", user.name) end },
                { "Copy Nick", function() copy("Nickname", user.display) end },
                { "Copy ID", function() copy("ID", user.id) end },
                { "Info", function() openPage(function() showInfo(user) end) end },
            }
            for i, action in ipairs(actions) do
                local button = keep(makeActionButton(profile, action[1],
                    UDim2.new((i - 1) / 4, 6, 0, 116), UDim2.new(1 / 4, -12, 0, 30)))
                button.Activated:Connect(action[2])
            end

            local function countButton(label, column)
                return keep(makeActionButton(profile, label .. "\n...",
                    UDim2.new((column - 1) / 3, 6, 0, 152), UDim2.new(1 / 3, -12, 0, 46)))
            end
            local followersButton = countButton("Followers", 1)
            local followingButton = countButton("Following", 2)
            local friendsButton = countButton("Friends", 3)
            local function open(label, isFriends)
                openPage(function()
                    showPeople(user.display .. " - " .. label, user.id, isFriends)
                end)
            end
            followersButton.Activated:Connect(function() open("Followers", false) end)
            followingButton.Activated:Connect(function() open("Following", false) end)
            friendsButton.Activated:Connect(function() open("Friends", true) end)

            task.spawn(function()
                local count = fetchCount(user.id, "followers")
                if token == pageToken then followersButton.Text = "Followers\n" .. (count or "N/A") end
            end)
            task.spawn(function()
                local count = fetchCount(user.id, "followings")
                if token == pageToken then followingButton.Text = "Following\n" .. (count or "N/A") end
            end)
            task.spawn(function()
                local ok, friends = fetchFriends(user.id)
                if token == pageToken then friendsButton.Text = "Friends\n" .. (ok and #friends or "N/A") end
            end)

            local function divider(y)
                keep(make("Frame", {
                    BackgroundColor3 = WHITE,
                    BackgroundTransparency = 0.6,
                    BorderSizePixel = 0,
                    Position = UDim2.new(0, 6, 0, y),
                    Size = UDim2.new(1, -16, 0, 1),
                    ZIndex = 8,
                }, profile))
            end
            divider(206)
            keep(makeText(profile, "Items inventory (wearing now)", UDim2.new(0, 8, 0, 210),
                UDim2.new(1, -20, 0, 24), 20, { Font = Enum.Font.SourceSansBold }))
            divider(238)
            local status = keep(makeText(profile, "Loading...", UDim2.new(0, 8, 0, 246), UDim2.new(1, -20, 0, 24), 18))

            task.spawn(function()
                local ok, appearance = pcall(function()
                    return Players:GetCharacterAppearanceInfoAsync(user.id)
                end)
                if token ~= pageToken then return end
                if not ok or not appearance.assets or #appearance.assets == 0 then
                    status.Text = ok and "No items." or "Could not load items."
                    return
                end
                status:Destroy()
                for i, asset in ipairs(appearance.assets) do
                    local column = (i - 1) % 5
                    local line = math.floor((i - 1) / 5)
                    local cell = keep(make("Frame", {
                        BackgroundColor3 = BLACK,
                        BackgroundTransparency = 0.6,
                        BorderSizePixel = 0,
                        Position = UDim2.new(column / 5, 6, 0, 246 + line * 104),
                        Size = UDim2.new(1 / 5, -8, 0, 100),
                        ZIndex = 7,
                    }, profile))
                    make("UICorner", { CornerRadius = UDim.new(0, 4) }, cell)
                    make("ImageLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.new(0.5, -30, 0, 4),
                        Size = UDim2.new(0, 60, 0, 60),
                        Image = "rbxthumb://type=Asset&id=" .. asset.id .. "&w=150&h=150",
                        ZIndex = 8,
                    }, cell)
                    makeText(cell, asset.name, UDim2.new(0, 3, 0, 66), UDim2.new(1, -6, 0, 32), 14, {
                        TextWrapped = true,
                        TextXAlignment = Enum.TextXAlignment.Center,
                    })
                end
                profile.CanvasSize = UDim2.new(1, 0, 0, 246 + math.ceil(#appearance.assets / 5) * 104 + 6)
            end)
        end

        table.clear(navStack)
        table.insert(navStack, function()
            mode = "chat"
            applyVisibility()
        end)
        openPage(render)
    end

    local function addBubble(sender, display, text, isMe, isSystem, imgUrl, userId, rank)
        orderN = orderN + 1
        local row = Instance.new("Frame", msgScroll)
        row.BackgroundTransparency = 1
        row.Size = UDim2.new(1, 0, 0, 0)
        row.AutomaticSize = Enum.AutomaticSize.Y
        row.LayoutOrder = orderN
        row.ZIndex = 5

        userId = tonumber(userId)
        if userId and Shared.rankOf then
            rank = Shared.rankOf(userId)
        else
            rank = tonumber(rank) or 1
        end
        if userId and userId == LP.UserId then
            rank = math.max(rank, tonumber(Shared.rank) or 1)
        end
        local rankCols = {
            [2] = Color3.fromRGB(70, 140, 255),   -- Mod blue
            [3] = Color3.fromRGB(230, 70, 70),    -- Admin red
            [4] = Color3.fromRGB(255, 210, 50),   -- HeadAdmin yellow
            [5] = Color3.fromRGB(255, 140, 40),   -- Co-owner orange
        }
        local nameCol = rankCols[rank] or TextMid

        -- avatar
        if userId and userId > 0 and not isSystem then
            local av = Instance.new("ImageButton", row)
            av.BackgroundColor3 = BLACK
            av.BackgroundTransparency = 0.6
            av.BorderSizePixel = 0
            av.Size = UDim2.new(0, 30, 0, 30)
            av.Position = isMe and UDim2.new(1, -30, 0, 0) or UDim2.new(0, 0, 0, 0)
            av.Image = "rbxthumb://type=AvatarHeadShot&id=" .. userId .. "&w=150&h=150"
            av.ZIndex = 8
            av.AutoButtonColor = false
            corner(av, 15)
            av.MouseButton1Click:Connect(function()
                openProfile(userId, sender, display, rank)
            end)
        end

        local bubble = Instance.new("Frame", row)
        bubble.BorderSizePixel = 0
        bubble.AutomaticSize = Enum.AutomaticSize.Y
        bubble.ZIndex = 6
        if isSystem then
            bubble.BackgroundColor3 = BLACK
            bubble.BackgroundTransparency = 0.6
            bubble.Position = UDim2.new(0, 0, 0, 0)
            bubble.Size = UDim2.new(1, 0, 0, 0)
            corner(bubble, 8)
        elseif isMe then
            bubble.BackgroundColor3 = Color3.fromRGB(75, 75, 75)
            bubble.BackgroundTransparency = 0.6
            bubble.AnchorPoint = Vector2.new(1, 0)
            bubble.Position = UDim2.new(1, -36, 0, 0)
            bubble.Size = UDim2.new(0.78, 0, 0, 0)
            corner(bubble, 12)
        else
            bubble.BackgroundColor3 = BLACK
            bubble.BackgroundTransparency = 0.6
            bubble.Position = UDim2.new(0, 36, 0, 0)
            bubble.Size = UDim2.new(0.78, 0, 0, 0)
            corner(bubble, 12)
        end

        local pad = Instance.new("UIPadding", bubble)
        pad.PaddingTop = UDim.new(0, 6)
        pad.PaddingBottom = UDim.new(0, 8)
        pad.PaddingLeft = UDim.new(0, 10)
        pad.PaddingRight = UDim.new(0, 10)

        -- hold-to-delete (only your messages)
        local delBtn = nil
        if isMe and not isSystem then
            delBtn = Instance.new("TextButton", row)
            delBtn.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
            delBtn.BackgroundTransparency = 0.3
            delBtn.BorderSizePixel = 0
            delBtn.AnchorPoint = Vector2.new(1, 0)
            delBtn.Position = UDim2.new(1, -36, 0, 34)
            delBtn.Size = UDim2.new(0, 56, 0, 24)
            delBtn.Font = Enum.Font.SourceSansBold
            delBtn.Text = "Delete"
            delBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
            delBtn.TextSize = 13
            delBtn.Visible = false
            delBtn.ZIndex = 12
            corner(delBtn, 8)
            delBtn.MouseButton1Click:Connect(function()
                -- local delete only (your view)
                for _, d in ipairs(row:GetDescendants()) do
                    if d:IsA("TextLabel") then
                        TweenService:Create(d, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
                    elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
                        TweenService:Create(d, TweenInfo.new(0.25), { ImageTransparency = 1 }):Play()
                    elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
                        TweenService:Create(d, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
                    end
                end
                TweenService:Create(bubble, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
                task.delay(0.28, function()
                    if row.Parent then row:Destroy() end
                end)
            end)

            local holdTok = 0
            local function beginHold()
                holdTok += 1
                local my = holdTok
                task.delay(0.45, function()
                    if my == holdTok and delBtn then
                        delBtn.Visible = true
                        delBtn.TextTransparency = 1
                        TweenService:Create(delBtn, TweenInfo.new(0.15), { TextTransparency = 0 }):Play()
                    end
                end)
            end
            local function endHold()
                holdTok += 1
            end
            bubble.InputBegan:Connect(function(inp)
                if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                    beginHold()
                end
            end)
            bubble.InputEnded:Connect(function(inp)
                if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                    endHold()
                end
            end)
        end

        local y = 0
        if not isSystem then
            local label = tostring(display or sender or "?")
            if sender and display and tostring(sender) ~= tostring(display) then
                label = tostring(display) .. "  ·  @" .. tostring(sender)
            elseif sender then
                label = tostring(sender)
            end
            local who = lbl(bubble, label, 10, nameCol, Enum.Font.SourceSansBold)
            who.Size = UDim2.new(1, 0, 0, 14)
            who.ZIndex = 7
            if rank >= 6 then
                task.spawn(function()
                    local t0 = tick()
                    while who.Parent do
                        who.TextColor3 = Color3.fromHSV((tick() - t0) * 0.4 % 1, 0.85, 1)
                        task.wait(0.05)
                    end
                end)
            end
            local rName = (Shared.RANK_NAMES and Shared.RANK_NAMES[rank]) or ""
            if rName ~= "" and rank >= 2 then
                local tag = lbl(bubble, rName, 9, nameCol, Enum.Font.SourceSans)
                tag.Position = UDim2.new(0, 0, 0, 14)
                tag.Size = UDim2.new(1, 0, 0, 12)
                tag.ZIndex = 7
                if rank >= 6 then
                    task.spawn(function()
                        local t0 = tick()
                        while tag.Parent do
                            tag.TextColor3 = Color3.fromHSV((tick() - t0) * 0.4 % 1, 0.85, 1)
                            task.wait(0.05)
                        end
                    end)
                end
                y = 28
            else
                y = 16
            end
        end

        if type(imgUrl) == "string" and imgUrl ~= "" then
            local img = Instance.new("ImageLabel", bubble)
            img.BackgroundColor3 = BLACK
            img.BackgroundTransparency = 0.6
            img.BorderSizePixel = 0
            img.Position = UDim2.new(0, 0, 0, y)
            img.Size = UDim2.new(1, 0, 0, 110)
            img.ScaleType = Enum.ScaleType.Fit
            img.ZIndex = 7
            corner(img, 8)
            pcall(function() img.Image = imgUrl end)
            y = y + 114
        end

        if text and text ~= "" and not (imgUrl and text == "[Image]") then
            local body = Instance.new("TextLabel", bubble)
            body.BackgroundTransparency = 1
            body.Position = UDim2.new(0, 0, 0, y)
            body.Size = UDim2.new(1, 0, 0, 0)
            body.AutomaticSize = Enum.AutomaticSize.Y
            body.Font = Enum.Font.SourceSans
            body.Text = tostring(text)
            body.TextColor3 = TextHi
            body.TextSize = 14
            body.TextWrapped = true
            body.TextXAlignment = Enum.TextXAlignment.Left
            body.ZIndex = 7
        end
        scrollBottom()
    end

    local function bust()
        return tostring(os.clock()):gsub("%.", "") .. "_" .. tostring(math.random(1000, 9999))
    end

    local function fetchMessages()
        local url = CHAT_BASE .. ROOM .. ".json?bust=" .. bust()
        local body = nil
        pcall(function()
            if game.HttpGet then body = game:HttpGet(url) end
        end)
        if not body then
            local res = select(1, httpRequest("GET", url, nil))
            if res then body = res.Body or res.body end
        end
        if not body or body == "null" or body == "" then return end
        local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
        if not ok or type(data) ~= "table" then return end

        local list = {}
        for id, msg in pairs(data) do
            if type(msg) == "table" and (msg.text or msg.imgUrl) then
                list[#list + 1] = { id = tostring(id), msg = msg }
            end
        end
        table.sort(list, function(a, b)
            return (tonumber(a.msg.timestamp) or 0) < (tonumber(b.msg.timestamp) or 0)
        end)
        if #list > MAX_SHOW then
            local cut = {}
            for i = #list - MAX_SHOW + 1, #list do cut[#cut + 1] = list[i] end
            list = cut
        end
        for _, item in ipairs(list) do
            if not seen[item.id] then
                seen[item.id] = true
                local m = item.msg
                local uid = tonumber(m.userId)
                local banned = uid and Shared.chatBans and Shared.chatBans[uid]
                local isMe = (uid and uid == LP.UserId) or tostring(m.sender) == LP.Name
                if banned and not isMe then
                    -- skip for everyone else
                else
                    local isSys = m.isSystem == true or m.isJoin == true
                    local img = (m.isImg and m.imgUrl) and tostring(m.imgUrl) or (m.imgUrl and tostring(m.imgUrl) or "")
                    if img == "" then img = nil end
                    local rk = 1
                    if isMe then
                        rk = Shared.rank or 1
                    elseif Shared.rankOf then
                        rk = math.max(tonumber(m.rank) or 1, Shared.rankOf(uid) or 1)
                    else
                        rk = tonumber(m.rank) or 1
                    end
                    addBubble(m.sender, m.displayName or m.sender, m.text, isMe, isSys, img, uid, rk)
                end
            end
        end
    end

    local function postPayload(payloadTable)
        local payload = HttpService:JSONEncode(payloadTable)
        local url = CHAT_BASE .. ROOM .. ".json"
        local res = select(1, httpRequest("POST", url, payload))
        return httpOk(res)
    end

    local function sendMessage(text, imgUrl)
        if Shared.isChatBanned and Shared.isChatBanned(LP.UserId) then
            if showToast then showToast("Chat", "You are chat-banned", "error") end
            return
        end
        text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
        imgUrl = imgUrl and tostring(imgUrl) or ""
        if text == "" and imgUrl == "" then return end
        if #text > 300 then text = text:sub(1, 300) end
        if tick() - lastSend < 1.0 then
            if showToast then showToast("Chat", "Slow down", "error") end
            return
        end
        lastSend = tick()
        local isImg = imgUrl ~= ""
        task.spawn(function()
            local ok = postPayload({
                sender = LP.Name,
                displayName = LP.DisplayName,
                text = isImg and (text ~= "" and text or "[Image]") or text,
                isImg = isImg,
                imgUrl = imgUrl,
                isJoin = false,
                isSystem = false,
                timestamp = os.time(),
                placeId = game.PlaceId,
                userId = LP.UserId,
                rank = math.max(1, tonumber(Shared.rank) or 1),
            })
            if not ok then
                if showToast then showToast("Chat", "Send failed", "error") end
            else
                chatBox.Text = ""
                task.wait(0.3)
                pcall(fetchMessages)
            end
        end)
    end

    local function refreshGallery()
        for _, c in ipairs(galScroll:GetChildren()) do
            if c:IsA("Frame") or c:IsA("ImageButton") then c:Destroy() end
        end
        for i, item in ipairs(DEFAULT_GIFS) do
            local cell = Instance.new("ImageButton", galScroll)
            cell.BackgroundColor3 = Panel
            cell.BackgroundTransparency = 0.6
            cell.BorderSizePixel = 0
            cell.LayoutOrder = i
            cell.ZIndex = 22
            corner(cell, 8)
            stroke(cell, StrokeCol, 1, 0.4)
            local img = Instance.new("ImageLabel", cell)
            img.BackgroundTransparency = 1
            img.Size = UDim2.new(1, -4, 1, -4)
            img.Position = UDim2.new(0, 2, 0, 2)
            img.ScaleType = Enum.ScaleType.Crop
            img.ZIndex = 23
            pcall(function() img.Image = item.url end)
            corner(img, 6)
            cell.MouseButton1Click:Connect(function()
                sendMessage("", item.url)
                galleryOpen = false
                galTray.Visible = false
                imgBtn.Text = "GIF"
                if showToast then showToast("Chat", "Image sent", "success") end
            end)
            -- long path: right click not available on mobile; small send is click
        end
    end

    imgBtn.MouseButton1Click:Connect(function()
        galleryOpen = not galleryOpen
        galTray.Visible = galleryOpen
        imgBtn.Text = galleryOpen and "Close" or "GIF"
        if galleryOpen then refreshGallery() end
    end)

    sendBtn.MouseButton1Click:Connect(function()
        sendMessage(chatBox.Text)
    end)
    chatBox.FocusLost:Connect(function(enter)
        if enter then sendMessage(chatBox.Text) end
    end)

    local function startPoll()
        if polling then return end
        polling = true
        task.spawn(function()
            while polling and ChatPage.Parent do
                if ChatPage.Visible then
                    pcall(fetchMessages)
                end
                task.wait(POLL)
            end
        end)
    end

    ChatPage:GetPropertyChangedSignal("Visible"):Connect(function()
        if ChatPage.Visible then
            startPoll()
            pcall(fetchMessages)
        end
    end)

    task.defer(function()
        task.wait(1.2)
        pcall(function()
            postPayload({
                sender = LP.Name,
                displayName = LP.DisplayName,
                text = (LP.DisplayName or LP.Name) .. " joined chat.",
                isJoin = true,
                isSystem = true,
                isImg = false,
                imgUrl = "",
                timestamp = os.time(),
                userId = LP.UserId,
            })
        end)
    end)
end
end)
if not okChatBuild then
    warn("[Panel] Chat tab build failed: ", errChatBuild)
    pcall(function()
        local t = Instance.new("TextLabel", ChatPage)
        t.BackgroundTransparency = 1
        t.Size = UDim2.new(1, -16, 0, 40)
        t.Position = UDim2.new(0, 8, 0, 8)
        t.Font = Enum.Font.SourceSans
        t.TextSize = 15
        t.TextColor3 = Color3.fromRGB(255, 120, 120)
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.Text = "Chat failed to load. Other tabs still work."
    end)
end



-- ===================== PROTECTIONS =====================
Shared.protections = Shared.protections or {
    states = {},
    conns = {},
    threads = {},
}

local function protSet(key, on)
    Shared.protections.states[key] = on and true or false
end
local function protOn(key)
    return Shared.protections.states[key] == true
end
local function protClear(key)
    local c = Shared.protections.conns[key]
    if type(c) == "table" then
        for _, x in ipairs(c) do pcall(function() x:Disconnect() end) end
    elseif c then
        pcall(function() c:Disconnect() end)
    end
    Shared.protections.conns[key] = nil
    local th = Shared.protections.threads[key]
    if th then pcall(task.cancel, th) end
    Shared.protections.threads[key] = nil
end

function Shared.setProtection(key, on)
    key = tostring(key or ""):lower()
    protClear(key)
    protSet(key, on)
    local LP = Players.LocalPlayer

    if key == "anticollision" then
        if on then
            local function strip(char)
                if not char then return end
                for _, p in ipairs(char:GetDescendants()) do
                    if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                        pcall(function() p.CanCollide = false end)
                    end
                end
            end
            local list = {}
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LP and plr.Character then strip(plr.Character) end
                list[#list+1] = plr.CharacterAdded:Connect(function(c) if plr ~= LP then strip(c) end end)
            end
            list[#list+1] = Players.PlayerAdded:Connect(function(plr)
                list[#list+1] = plr.CharacterAdded:Connect(function(c) if plr ~= LP then strip(c) end end)
            end)
            Shared.protections.conns[key] = list
        end
    elseif key == "antisit" or key == "antisitv2" then
        if on then
            local function apply(h)
                if h then pcall(function() h:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end) end
            end
            local char = LP.Character
            apply(char and char:FindFirstChildOfClass("Humanoid"))
            local c = LP.CharacterAdded:Connect(function(ch)
                apply(ch:WaitForChild("Humanoid", 5))
            end)
            Shared.protections.conns[key] = c
        else
            local h = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
            if h then pcall(function() h:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end) end
        end
    elseif key == "anticrash" then
        if on then
            pcall(function()
                local ps = LP:FindFirstChild("PlayerScripts")
                local b = ps and ps:FindFirstChild("BulletVisualizerScript")
                if b then b.Disabled = true end
            end)
        else
            pcall(function()
                local ps = LP:FindFirstChild("PlayerScripts")
                local b = ps and ps:FindFirstChild("BulletVisualizerScript")
                if b then b.Disabled = false end
            end)
        end
    elseif key == "antivoid" then
        if on then
            pcall(function() workspace.FallenPartsDestroyHeight = 0/0 end)
        else
            pcall(function() workspace.FallenPartsDestroyHeight = -500 end)
        end
    elseif key == "antilagserver" then
        if on then
            local th = task.spawn(function()
                while protOn("antilagserver") do
                    pcall(function()
                        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
                    end)
                    task.wait(2)
                end
            end)
            Shared.protections.threads[key] = th
        end
    elseif key == "antiscripters" then
        -- Premium: basic tool/script noise reduction (local)
        if on then
            local th = task.spawn(function()
                while protOn("antiscripters") do
                    pcall(function()
                        for _, plr in ipairs(Players:GetPlayers()) do
                            if plr ~= LP and plr.Character then
                                for _, t in ipairs(plr.Character:GetChildren()) do
                                    if t:IsA("Tool") and t.Name:lower():find("kill") then
                                        -- ignore; cannot remove others' tools FE
                                    end
                                end
                            end
                        end
                    end)
                    task.wait(1)
                end
            end)
            Shared.protections.threads[key] = th
        end
    elseif key == "antiflingcanoes" or key == "antiflingsmalljets" or key == "antiflinghelicopters" or key == "antiflingball" then
        if on then
            local th = task.spawn(function()
                while protOn(key) do
                    local char = LP.Character
                    local root = char and char:FindFirstChild("HumanoidRootPart")
                    if root then
                        local v = root.AssemblyLinearVelocity
                        if v.Magnitude > 120 then
                            root.AssemblyLinearVelocity = Vector3.zero
                            root.AssemblyAngularVelocity = Vector3.zero
                        end
                    end
                    task.wait(0.1)
                end
            end)
            Shared.protections.threads[key] = th
        end
    elseif key == "antidoors" then
        if on then
            local function doorish(obj)
                local n = obj.Name:lower()
                return n:find("door") or n:find("gate")
            end
            local function apply()
                for _, d in ipairs(workspace:GetDescendants()) do
                    if d:IsA("BasePart") and doorish(d) then
                        pcall(function() d.CanCollide = false end)
                    end
                end
            end
            apply()
            local c = workspace.DescendantAdded:Connect(function(d)
                if d:IsA("BasePart") and doorish(d) then
                    pcall(function() d.CanCollide = false end)
                end
            end)
            Shared.protections.conns[key] = c
        end
    elseif key == "antibanana" then
        if on then
            local function sweep()
                for _, d in ipairs(workspace:GetDescendants()) do
                    local n = d.Name:lower()
                    if n:find("banana") or n:find("peel") then
                        pcall(function() d:Destroy() end)
                    end
                    pcall(function()
                        if d:HasTag("Minions2026_BananaPeel") then d:Destroy() end
                    end)
                end
            end
            sweep()
            local list = {}
            list[#list+1] = workspace.DescendantAdded:Connect(function(d)
                local n = d.Name:lower()
                if n:find("banana") or n:find("peel") then pcall(function() d:Destroy() end) end
            end)
            local th = task.spawn(function()
                while protOn("antibanana") do
                    sweep()
                    task.wait(5)
                end
            end)
            Shared.protections.conns[key] = list
            Shared.protections.threads[key] = th
        end
    elseif key == "bypassprop" then
        local lots = workspace:FindFirstChild("001_Lots")
        if lots then
            for _, h in pairs(lots:GetChildren()) do
                pcall(function()
                    local a = h:FindFirstChild("HousePickedByPlayer")
                    local b = a and a:FindFirstChild("HouseModel")
                    local r = b and b:FindFirstChild("Permissions:SetPropPlacementBlockedForOthers")
                    if r then r:InvokeServer(not on) end
                end)
            end
        end
    elseif key == "antiskybox" then
        if on then
            local IDS = {[115959405843119]=true,[115869670697835]=true,[100839513065432]=true}
            local list = {}
            local function bad(desc)
                if not desc then return false end
                local function hit(v)
                    if type(v) == "table" then
                        for _, id in ipairs(v) do if IDS[tonumber(id)] then return true end end
                        return false
                    end
                    return IDS[tonumber(v)] == true
                end
                if hit(desc.Head) or hit(desc.Face) or hit(desc.Shirt) or hit(desc.Pants) then return true end
                for _, b in ipairs({"Torso","RightArm","LeftArm","RightLeg","LeftLeg"}) do
                    if hit(desc[b]) then return true end
                end
                local f = false
                pcall(function()
                    for _, ac in ipairs(desc:GetAccessories(true)) do
                        if ac.AssetId and IDS[tonumber(ac.AssetId)] then f = true break end
                    end
                end)
                return f
            end
            local function strip(c)
                for _, n in ipairs({"Head","Torso","UpperTorso","LowerTorso","Left Leg","Right Leg","LeftUpperLeg","RightUpperLeg","LeftLowerLeg","RightLowerLeg"}) do
                    local p = c:FindFirstChild(n)
                    if p then pcall(function() p:Destroy() end) end
                end
            end
            local function watch(plr, char)
                if not protOn("antiskybox") or plr == LP or not char then return end
                local hum = char:FindFirstChildOfClass("Humanoid")
                if not hum then return end
                pcall(function() if bad(hum:GetAppliedDescription()) then strip(char) end end)
                list[#list+1] = hum.DescendantAdded:Connect(function()
                    if protOn("antiskybox") then pcall(function() if bad(hum:GetAppliedDescription()) then strip(char) end end) end
                end)
            end
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LP then
                    if plr.Character then watch(plr, plr.Character) end
                    list[#list+1] = plr.CharacterAdded:Connect(function(c) watch(plr, c) end)
                end
            end
            list[#list+1] = Players.PlayerAdded:Connect(function(plr)
                if plr ~= LP then list[#list+1] = plr.CharacterAdded:Connect(function(c) watch(plr, c) end) end
            end)
            Shared.protections.conns[key] = list
        end
    elseif key == "antifling" then
        if on then
            Shared.protections.conns[key] = RunService.Stepped:Connect(function()
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= LP and plr.Character then
                        for _, p in ipairs(plr.Character:GetDescendants()) do
                            if p:IsA("BasePart") then p.CanCollide = false end
                        end
                    end
                end
                local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
                if root and (root.AssemblyLinearVelocity.Magnitude > 120
                    or root.AssemblyAngularVelocity.Magnitude > 50) then
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end
            end)
        end
    elseif key == "antiragdoll" then
        local STATES = {
            Enum.HumanoidStateType.Ragdoll,
            Enum.HumanoidStateType.FallingDown,
            Enum.HumanoidStateType.PlatformStanding,
        }
        local function apply(h, enabled)
            if not h then return end
            for _, s in ipairs(STATES) do
                pcall(function() h:SetStateEnabled(s, enabled) end)
            end
        end
        apply(LP.Character and LP.Character:FindFirstChildOfClass("Humanoid"), not on)
        if on then
            Shared.protections.conns[key] = LP.CharacterAdded:Connect(function(ch)
                apply(ch:WaitForChild("Humanoid", 5), false)
            end)
        end
    elseif key == "antiblind" then
        if on then
            local BAD = { "BlurEffect", "ColorCorrectionEffect", "BloomEffect",
                          "SunRaysEffect", "DepthOfFieldEffect" }
            local function kill(o)
                for _, c in ipairs(BAD) do
                    if o:IsA(c) then pcall(function() o.Enabled = false end) end
                end
            end
            local Lighting = game:GetService("Lighting")
            for _, o in ipairs(Lighting:GetDescendants()) do kill(o) end
            local list = { Lighting.DescendantAdded:Connect(kill) }
            local cam = workspace.CurrentCamera
            if cam then
                for _, o in ipairs(cam:GetDescendants()) do kill(o) end
                list[#list+1] = cam.DescendantAdded:Connect(kill)
            end
            Shared.protections.conns[key] = list
        end
    elseif key == "antivoidtp" then
        if on then
            local lastSafe
            Shared.protections.conns[key] = RunService.Heartbeat:Connect(function()
                local char = LP.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if not (root and hum) then return end
                if hum.FloorMaterial ~= Enum.Material.Air then
                    lastSafe = root.CFrame
                elseif root.Position.Y < -150 and lastSafe then
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.CFrame = lastSafe + Vector3.new(0, 4, 0)
                end
            end)
        end
    end
    return true
end

local ProtectionsPage
do
    ProtectionsPage = Instance.new("ScrollingFrame", Content)
    ProtectionsPage.Name = "ProtectionsPage"
    ProtectionsPage.BackgroundTransparency = 1
    ProtectionsPage.BorderSizePixel = 0
    ProtectionsPage.Size = UDim2.new(1, 0, 1, 0)
    ProtectionsPage.CanvasSize = UDim2.new(0, 0, 0, 0)
    ProtectionsPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
    ProtectionsPage.ScrollBarThickness = 3
    ProtectionsPage.ScrollBarImageColor3 = Accent
    ProtectionsPage.Visible = false
    ProtectionsPage.ZIndex = 3

    local lay = Instance.new("UIListLayout", ProtectionsPage)
    lay.Padding = UDim.new(0, 8)
    lay.SortOrder = Enum.SortOrder.LayoutOrder
    local pad = Instance.new("UIPadding", ProtectionsPage)
    pad.PaddingTop = UDim.new(0, 6)
    pad.PaddingBottom = UDim.new(0, 12)
    pad.PaddingLeft = UDim.new(0, 4)
    pad.PaddingRight = UDim.new(0, 4)

    local title = lbl(ProtectionsPage, "DEFENSE", 15, TextHi)
    title.LayoutOrder = 1
    title.Size = UDim2.new(1, 0, 0, 20)

    local searchWrap = Instance.new("Frame", ProtectionsPage)
    searchWrap.LayoutOrder = 3
    searchWrap.BackgroundColor3 = Panel
    searchWrap.BackgroundTransparency = 0.6
    searchWrap.BorderSizePixel = 0
    searchWrap.Size = UDim2.new(1, 0, 0, 34)
    searchWrap.ZIndex = 4
    corner(searchWrap, 10)
    stroke(searchWrap, StrokeCol, 1, 0.4)
    local protSearch = Instance.new("TextBox", searchWrap)
    protSearch.BackgroundTransparency = 1
    protSearch.Position = UDim2.new(0, 12, 0, 0)
    protSearch.Size = UDim2.new(1, -24, 1, 0)
    protSearch.Font = Enum.Font.SourceSans
    protSearch.PlaceholderText = "Search protections..."
    protSearch.PlaceholderColor3 = TextLo
    protSearch.Text = ""
    protSearch.TextColor3 = TextHi
    protSearch.TextSize = 14
    protSearch.TextXAlignment = Enum.TextXAlignment.Left
    protSearch.ClearTextOnFocus = false
    protSearch.ZIndex = 5

    local listHost = Instance.new("Frame", ProtectionsPage)
    listHost.LayoutOrder = 4
    listHost.BackgroundTransparency = 1
    listHost.Size = UDim2.new(1, 0, 0, 0)
    listHost.AutomaticSize = Enum.AutomaticSize.Y
    listHost.ZIndex = 4
    local listLay = Instance.new("UIListLayout", listHost)
    listLay.Padding = UDim.new(0, 6)
    listLay.SortOrder = Enum.SortOrder.LayoutOrder

    local PROT_ITEMS = {
        { key = "bypassprop", name = "Bypass Prop", premium = false },
        { key = "anticollision", name = "Anti Collision", premium = false },
        { key = "antisit", name = "Anti Sit", premium = false },
        { key = "anticrash", name = "Anti Crash", premium = false },
        { key = "antivoid", name = "Anti Void", premium = false },
        { key = "antilagserver", name = "Anti Lag Server", premium = true },
        { key = "antiskybox", name = "Anti Skybox / Nuke", premium = false },
        { key = "antiscripters", name = "Anti Scripters [V2]", premium = true },
        { key = "antiflingcanoes", name = "Anti Fling Canoes [V2]", premium = false },
        { key = "antiflingsmalljets", name = "Anti Fling Small Jets and others [V2]", premium = false },
        { key = "antiflinghelicopters", name = "Anti Fling Helicopters [V2]", premium = false },
        { key = "antiflingball", name = "Anti Fling Ball [V2]", premium = false },
        { key = "antisitv2", name = "Anti Sit [V2]", premium = false },
        { key = "antidoors", name = "Anti Doors [V2]", premium = false },
        { key = "antibanana", name = "Anti Banana [V2]", premium = false },
        { key = "antifling", name = "Anti Fling (Players)", premium = false },
        { key = "antiragdoll", name = "Anti Ragdoll", premium = false },
        { key = "antiblind", name = "Anti Blind / Blur", premium = false },
        { key = "antivoidtp", name = "Anti Void (TP Back)", premium = false },
    }

    local rows = {}

    local function makeToggle(parent, z)
        local t = Instance.new("TextButton", parent)
        t.BackgroundColor3 = BLACK
        t.BackgroundTransparency = 0.2
        t.BorderSizePixel = 0
        t.Size = UDim2.new(0, 48, 0, 26)
        t.Text = ""
        t.AutoButtonColor = false
        t.ZIndex = z or 6
        corner(t, 99)
        stroke(t, Color3.fromRGB(50, 50, 56), 1, 0.5)
        local knob = Instance.new("Frame", t)
        knob.BackgroundColor3 = Color3.fromRGB(210, 210, 215)
        knob.BackgroundTransparency = 0
        knob.BorderSizePixel = 0
        knob.Size = UDim2.new(0, 20, 0, 20)
        knob.Position = UDim2.new(0, 3, 0.5, -10)
        knob.ZIndex = (z or 6) + 1
        corner(knob, 99)
        return t, knob
    end

    for i, item in ipairs(PROT_ITEMS) do
        local row = Instance.new("Frame", listHost)
        row.LayoutOrder = i
        row.BackgroundColor3 = Panel
        row.BackgroundTransparency = 0.6
        row.BorderSizePixel = 0
        row.Size = UDim2.new(1, 0, 0, 40)
        row.ZIndex = 5
        corner(row, 10)
        stroke(row, StrokeCol, 1, 0.45)
        row:SetAttribute("SearchKey", string.lower(item.name .. " " .. item.key))

        local labelText = item.name
        if item.premium then labelText = item.name .. "  (Premium)" end
        local nameL = lbl(row, labelText, 12, TextHi, Enum.Font.SourceSans)
        nameL.Position = UDim2.new(0, 14, 0, 0)
        nameL.Size = UDim2.new(1, -78, 1, 0)
        nameL.ZIndex = 6
        nameL.TextYAlignment = Enum.TextYAlignment.Center

        local tog, knob = makeToggle(row, 6)
        tog.AnchorPoint = Vector2.new(1, 0.5)
        tog.Position = UDim2.new(1, -12, 0.5, 0)

        local function setVisual(on)
            TweenService:Create(tog, TweenInfo.new(0.15), {
                BackgroundColor3 = on and Color3.fromRGB(225, 225, 225) or BLACK
            }):Play()
            TweenService:Create(knob, TweenInfo.new(0.15), {
                Position = on and UDim2.new(1, -23, 0.5, -10) or UDim2.new(0, 3, 0.5, -10),
                BackgroundColor3 = on and Color3.fromRGB(30, 30, 30) or Color3.fromRGB(210, 210, 215)
            }):Play()
        end
        setVisual(protOn(item.key))

        tog.MouseButton1Click:Connect(function()
            if item.premium and not Shared.premium then
                return
            end
            local nextOn = not protOn(item.key)
            Shared.setProtection(item.key, nextOn)
            setVisual(nextOn)
            if showToast then
            end
        end)

        rows[#rows + 1] = { row = row, item = item, setVisual = setVisual }
    end

    protSearch:GetPropertyChangedSignal("Text"):Connect(function()
        local q = string.lower(protSearch.Text)
        for _, r in ipairs(rows) do
            local key = r.row:GetAttribute("SearchKey") or ""
            r.row.Visible = (q == "" or key:find(q, 1, true) ~= nil)
        end
    end)

    Shared._protRows = rows
end


-- ===================== SCRIPTBLOX (v1.3 - FETCHES FULL SCRIPT) =====================
local SBloxPage = Instance.new("Frame", Content)
SBloxPage.BackgroundTransparency = 1
SBloxPage.Size = UDim2.new(1, 0, 1, 0)
SBloxPage.Visible = false
SBloxPage.ZIndex = 3

local SbT = lbl(SBloxPage, "SCRIPTBLOX", 15, TextHi)
SbT.Position = UDim2.new(0, 2, 0, 2)
SbT.Size = UDim2.new(1, -4, 0, 20)

local SbS = lbl(SBloxPage, "Search and execute scripts", 10, TextMid, Enum.Font.SourceSans)
SbS.Position = UDim2.new(0, 2, 0, 22)
SbS.Size = UDim2.new(1, -4, 0, 14)

local SbSearch = Instance.new("Frame", SBloxPage)
SbSearch.BackgroundColor3 = Panel
SbSearch.BackgroundTransparency = 0.6
SbSearch.BorderSizePixel = 0
SbSearch.Position = UDim2.new(0, 2, 0, 42)
SbSearch.Size = UDim2.new(1, -6, 0, 30)
SbSearch.ZIndex = 4
corner(SbSearch, 8)
local sbSearchStroke = stroke(SbSearch, StrokeCol, 1, 0.4)

local SbInput = Instance.new("TextBox", SbSearch)
SbInput.BackgroundTransparency = 1
SbInput.Position = UDim2.new(0, 12, 0, 0)
SbInput.Size = UDim2.new(1, -80, 1, 0)
SbInput.Font = Enum.Font.SourceSans
SbInput.PlaceholderText = "Search scripts... (press Enter)"
SbInput.PlaceholderColor3 = TextLo
SbInput.Text = ""
SbInput.TextColor3 = TextHi
SbInput.TextSize = 13
SbInput.TextXAlignment = Enum.TextXAlignment.Left
SbInput.ClearTextOnFocus = false
SbInput.ZIndex = 5

local SbGo = Instance.new("TextButton", SbSearch)
SbGo.BackgroundColor3 = BLACK
SbGo.BackgroundTransparency = 0.5
SbGo.BorderSizePixel = 0
SbGo.AnchorPoint = Vector2.new(1, 0.5)
SbGo.Position = UDim2.new(1, -6, 0.5, 0)
SbGo.Size = UDim2.new(0, 56, 0, 22)
SbGo.Font = Enum.Font.SourceSansBold
SbGo.Text = "Search"
SbGo.TextColor3 = WHITE
SbGo.TextSize = 12
SbGo.AutoButtonColor = false
SbGo.ZIndex = 5
corner(SbGo, 6)

local SbGames = Instance.new("ScrollingFrame", SBloxPage)
SbGames.BackgroundTransparency = 1
SbGames.Position = UDim2.new(0, 2, 0, 76)
SbGames.Size = UDim2.new(1, -6, 0, 30)
SbGames.CanvasSize = UDim2.new(0, 0, 0, 0)
SbGames.AutomaticCanvasSize = Enum.AutomaticSize.X
SbGames.ScrollBarThickness = 0
SbGames.BorderSizePixel = 0
SbGames.ScrollingDirection = Enum.ScrollingDirection.X
SbGames.ZIndex = 4

local SbGamesLayout = Instance.new("UIListLayout", SbGames)
SbGamesLayout.FillDirection = Enum.FillDirection.Horizontal
SbGamesLayout.Padding = UDim.new(0, 6)
SbGamesLayout.SortOrder = Enum.SortOrder.LayoutOrder

local SbList = Instance.new("ScrollingFrame", SBloxPage)
SbList.BackgroundTransparency = 1
SbList.Position = UDim2.new(0, 2, 0, 112)
SbList.Size = UDim2.new(1, -6, 1, -116)
SbList.CanvasSize = UDim2.new(0, 0, 0, 0)
SbList.AutomaticCanvasSize = Enum.AutomaticSize.Y
SbList.ScrollBarThickness = 3
SbList.ScrollBarImageColor3 = Accent
SbList.BorderSizePixel = 0
SbList.ZIndex = 4

local SbLayout = Instance.new("UIListLayout", SbList)
SbLayout.Padding = UDim.new(0, 6)
SbLayout.SortOrder = Enum.SortOrder.LayoutOrder

local SbStatus = lbl(SbList, "Type a query or pick a game above", 11, TextMid,
    Enum.Font.SourceSans, Enum.TextXAlignment.Center)
SbStatus.Size = UDim2.new(1, 0, 0, 40)
SbStatus.LayoutOrder = 1
SbStatus.TextWrapped = true
SbStatus.TextTruncate = Enum.TextTruncate.None

local thumbCache = {}
local scriptCache = {}

local function getGameThumb(universeId, callback)
    if not universeId or universeId == 0 then callback(nil) return end
    if thumbCache[universeId] ~= nil then callback(thumbCache[universeId] or nil) return end
    task.spawn(function()
        local url = "https://thumbnails.roproxy.com/v1/games/icons?universeIds="
            .. tostring(universeId) .. "&size=150x150&format=Png&isCircular=false"
        local res = httpGetJSON(url)
        local imageUrl = nil
        if res and res.data and res.data[1] and res.data[1].imageUrl then
            imageUrl = res.data[1].imageUrl
        end
        thumbCache[universeId] = imageUrl or false
        callback(imageUrl)
    end)
end

local function fetchFullScript(scriptData)
    if type(scriptData) ~= "table" then return nil end
    -- the single-script endpoint is keyed by slug; fall back to the id
    local keys = {}
    if scriptData.slug then table.insert(keys, scriptData.slug) end
    if scriptData._id then table.insert(keys, scriptData._id) end
    if scriptData.id then table.insert(keys, scriptData.id) end
    for _, key in ipairs(keys) do
        if scriptCache[key] then return scriptCache[key] end
        local res = httpGetJSON("https://scriptblox.com/api/script/" .. tostring(key))
        local body = res and res.script and res.script.script
        if type(body) == "string" and body ~= "" then
            scriptCache[key] = body
            return body
        end
    end
    return nil
end

local function showExecuteToast(scriptData)
    local toast = showToast("Fetching script...", scriptData.title or "Untitled", "loading", 0)

    task.spawn(function()
        task.wait(0.25)
        local code = scriptData.script
        if not code or code == "" then
            code = fetchFullScript(scriptData)
        end

        if not code or code == "" then
            toast.spinner.Visible = false
            toast.titleLbl.Text = "Fetch Failed"
            toast.msgLbl.Text = "Could not retrieve script source"
            toast.stroke.Color = Red
            task.delay(2, toast.dismiss)
            return
        end

        toast.titleLbl.Text = "Executing..."
        toast.msgLbl.Text = scriptData.title or "Untitled Script"

        task.wait(0.15)
        local ok, msg = safeExecute(code)

        toast.spinner.Visible = false
        if ok then
            toast.titleLbl.Text = "Executed Successfully"
            toast.msgLbl.Text = "Script is now running"
            toast.stroke.Color = WHITE
            toast.stroke.Transparency = 0.2
        else
            toast.titleLbl.Text = "Execution Failed"
            toast.msgLbl.Text = tostring(msg):sub(1, 80)
            toast.stroke.Color = Red
        end

        task.delay(2, toast.dismiss)
    end)
end

local function fmtNum(n)
    n = tonumber(n) or 0
    if n >= 1000000 then
        local s = string.format("%.1f", n / 1000000)
        s = s:gsub("%.0$", "")
        return s .. "M"
    elseif n >= 1000 then
        local s = string.format("%.1f", n / 1000)
        s = s:gsub("%.0$", "")
        return s .. "K"
    end
    return tostring(math.floor(n))
end

-- small thumbs-up icon drawn with frames
local function drawLikeIcon(parent, x, y, col, z)
    local box = Instance.new("Frame", parent)
    box.BackgroundTransparency = 1
    box.Position = UDim2.new(0, x, 0, y)
    box.Size = UDim2.new(0, 14, 0, 14)
    box.ZIndex = z
    local function part(px, py, sx, sy, rad)
        local f = Instance.new("Frame", box)
        f.BackgroundColor3 = col
        f.BackgroundTransparency = 0.6
        f.BorderSizePixel = 0
        f.Position = UDim2.new(0, px, 0, py)
        f.Size = UDim2.new(0, sx, 0, sy)
        f.ZIndex = z
        corner(f, rad)
    end
    part(0, 6, 3, 8, 1)
    part(4, 5, 10, 9, 2)
    part(6, 0, 3, 7, 2)
    return box
end

local function openScriptModal(scriptData, thumbImage)
    for _, n in ipairs({ "SbModal", "SbBackdrop", "SbEditor" }) do
        local old = SBloxPage:FindFirstChild(n)
        if old then old:Destroy() end
    end

    local bd = Instance.new("TextButton", SBloxPage)
    bd.Name = "SbBackdrop"
    bd.BackgroundColor3 = Color3.new(0, 0, 0)
    bd.BackgroundTransparency = 0.6
    bd.BackgroundTransparency = 1
    bd.BorderSizePixel = 0
    bd.Size = UDim2.new(1, 0, 1, 0)
    bd.ZIndex = 90
    bd.Text = ""
    bd.AutoButtonColor = false

    local mw = math.min(380, math.max(260, SBloxPage.AbsoluteSize.X - 24))

    local modal = Instance.new("Frame", SBloxPage)
    modal.Name = "SbModal"
    modal.BackgroundColor3 = BLACK
    modal.BackgroundTransparency = 0.1
    modal.BorderSizePixel = 0
    modal.AnchorPoint = Vector2.new(0.5, 0.5)
    modal.Position = UDim2.new(0.5, 0, 0.5, 14)
    modal.Size = UDim2.new(0, mw, 0, 214)
    modal.ZIndex = 91
    corner(modal, 14)
    stroke(modal, Accent, 1.2, 0.55)

    TweenService:Create(bd, TweenInfo.new(0.22), { BackgroundTransparency = 0.45 }):Play()
    TweenService:Create(modal, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        { Position = UDim2.new(0.5, 0, 0.5, 0) }):Play()

    local closing = false
    local function closeModal()
        if closing then return end
        closing = true
        TweenService:Create(bd, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
        local tw = TweenService:Create(modal,
            TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
            { Position = UDim2.new(0.5, 0, 0.5, 14) })
        tw.Completed:Connect(function()
            if modal.Parent then modal:Destroy() end
            if bd.Parent then bd:Destroy() end
        end)
        tw:Play()
    end
    bd.MouseButton1Click:Connect(closeModal)

    -- header: icon, title, game, likes / views
    local iconBox = Instance.new("ImageLabel", modal)
    iconBox.BackgroundColor3 = BLACK
    iconBox.BackgroundTransparency = 0.6
    iconBox.BorderSizePixel = 0
    iconBox.Position = UDim2.new(0, 16, 0, 16)
    iconBox.Size = UDim2.new(0, 46, 0, 46)
    iconBox.Image = (type(thumbImage) == "string") and thumbImage or ""
    iconBox.ZIndex = 92
    corner(iconBox, 10)
    stroke(iconBox, AccentDim, 1.2, 0.3)

    if iconBox.Image == "" then
        local glyph = lbl(iconBox, "</>", 13, Accent, Enum.Font.SourceSansBold, Enum.TextXAlignment.Center)
        glyph.Size = UDim2.new(1, 0, 1, 0)
        glyph.ZIndex = 93
    end

    local mTitle = lbl(modal, scriptData.title or "Untitled", 14, TextHi)
    mTitle.Position = UDim2.new(0, 74, 0, 16)
    mTitle.Size = UDim2.new(1, -74 - 44, 0, 18)
    mTitle.ZIndex = 92

    local gName = (scriptData.game and scriptData.game.name) or "Universal"
    local mGame = lbl(modal, gName, 10, TextMid, Enum.Font.SourceSans)
    mGame.Position = UDim2.new(0, 74, 0, 36)
    mGame.Size = UDim2.new(1, -74 - 44, 0, 14)
    mGame.ZIndex = 92

    drawLikeIcon(modal, 74, 55, Accent, 92)
    local likes = scriptData.likeCount or scriptData.likes
    local mLikes = lbl(modal, likes ~= nil and fmtNum(likes) or "-", 11, TextHi)
    mLikes.Position = UDim2.new(0, 94, 0, 54)
    mLikes.Size = UDim2.new(0, 56, 0, 16)
    mLikes.ZIndex = 92

    local mViews = lbl(modal, fmtNum(scriptData.views) .. " views", 10, TextMid, Enum.Font.SourceSans)
    mViews.Position = UDim2.new(0, 154, 0, 54)
    mViews.Size = UDim2.new(1, -154 - 44, 0, 16)
    mViews.ZIndex = 92

    local mClose = Instance.new("TextButton", modal)
    mClose.BackgroundTransparency = 1
    mClose.AnchorPoint = Vector2.new(1, 0)
    mClose.Position = UDim2.new(1, -12, 0, 12)
    mClose.Size = UDim2.new(0, 26, 0, 26)
    mClose.Font = Enum.Font.SourceSansBold
    mClose.Text = "X"
    mClose.TextColor3 = TextMid
    mClose.TextSize = 15
    mClose.AutoButtonColor = false
    mClose.ZIndex = 94
    mClose.MouseButton1Click:Connect(closeModal)

    local divider = Instance.new("Frame", modal)
    divider.BackgroundColor3 = StrokeCol
    divider.BackgroundTransparency = 0.6
    divider.BorderSizePixel = 0
    divider.Position = UDim2.new(0, 16, 0, 78)
    divider.Size = UDim2.new(1, -32, 0, 1)
    divider.ZIndex = 92

    local function styleBtn(btn, base, hover)
        btn.MouseEnter:Connect(function()
            TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = hover }):Play()
        end)
        btn.MouseLeave:Connect(function()
            TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = base }):Play()
        end)
    end

    -- primary action
    local execBtn = Instance.new("TextButton", modal)
    execBtn.BackgroundColor3 = BLACK
    execBtn.BackgroundTransparency = 0.5
    execBtn.BorderSizePixel = 0
    execBtn.Position = UDim2.new(0, 16, 0, 92)
    execBtn.Size = UDim2.new(1, -32, 0, 44)
    execBtn.Font = Enum.Font.SourceSansBold
    execBtn.Text = "EXECUTE SCRIPT"
    execBtn.TextColor3 = WHITE
    execBtn.TextSize = 14
    execBtn.AutoButtonColor = false
    execBtn.ZIndex = 92
    corner(execBtn, 10)
    styleBtn(execBtn, BLACK, Color3.fromRGB(70, 70, 70))

    -- secondary actions
    local row = Instance.new("Frame", modal)
    row.BackgroundTransparency = 1
    row.Position = UDim2.new(0, 16, 0, 146)
    row.Size = UDim2.new(1, -32, 0, 38)
    row.ZIndex = 92
    local grid = Instance.new("UIGridLayout", row)
    grid.CellSize = UDim2.new(0.3333, -6, 1, 0)
    grid.CellPadding = UDim2.new(0, 9, 0, 0)
    grid.SortOrder = Enum.SortOrder.LayoutOrder

    local function secBtn(text, order)
        local b = Instance.new("TextButton", row)
        b.BackgroundColor3 = BLACK
        b.BackgroundTransparency = 0.6
        b.BorderSizePixel = 0
        b.LayoutOrder = order
        b.Font = Enum.Font.SourceSansBold
        b.Text = text
        b.TextColor3 = TextHi
        b.TextSize = 13
        b.AutoButtonColor = false
        b.ZIndex = 93
        corner(b, 10)
        stroke(b, StrokeCol, 1, 0.2)
        styleBtn(b, BLACK, Color3.fromRGB(50, 50, 50))
        return b
    end

    local editorBtn = secBtn("Editor", 1)
    local saveBtn = secBtn("Save", 2)
    local copyBtn = secBtn("Copy", 3)

    local hint = lbl(modal, "Tap outside to close", 9, TextLo, Enum.Font.SourceSans, Enum.TextXAlignment.Center)
    hint.Position = UDim2.new(0, 0, 0, 192)
    hint.Size = UDim2.new(1, 0, 0, 14)
    hint.ZIndex = 92

    local function getCode()
        local code = scriptData.script
        if type(code) ~= "string" or code == "" then
            code = fetchFullScript(scriptData)
        end
        if type(code) ~= "string" or code == "" then return nil end
        return code
    end

    execBtn.MouseButton1Click:Connect(function()
        closeModal()
        task.defer(function() showExecuteToast(scriptData) end)
    end)

    editorBtn.MouseButton1Click:Connect(function()
        closeModal()
        task.spawn(function()
            local code = getCode()
            if not code then
                showToast("Editor Failed", "Could not fetch script body", "error")
                return
            end
            if setclipboard then setclipboard(code) end

            -- very long text in a TextBox can freeze mobile, so only preview the start
            local preview = code
            if #preview > 12000 then
                preview = preview:sub(1, 12000) .. "\n\n-- (preview cut, full script copied to clipboard)"
            end

            local old = SBloxPage:FindFirstChild("SbEditor")
            if old then old:Destroy() end

            local ed = Instance.new("Frame", SBloxPage)
            ed.Name = "SbEditor"
            ed.BackgroundColor3 = BLACK
            ed.BackgroundTransparency = 0.1
            ed.BorderSizePixel = 0
            ed.AnchorPoint = Vector2.new(0.5, 0.5)
            ed.Position = UDim2.new(0.5, 0, 0.5, 0)
            ed.Size = UDim2.new(0, math.min(400, mw + 20), 0, 236)
            ed.ZIndex = 95
            corner(ed, 14)
            stroke(ed, Accent, 1.2, 0.55)

            local edTitle = lbl(ed, scriptData.title or "Script Editor", 12, TextHi)
            edTitle.Position = UDim2.new(0, 16, 0, 10)
            edTitle.Size = UDim2.new(1, -60, 0, 20)
            edTitle.ZIndex = 96

            local edClose = Instance.new("TextButton", ed)
            edClose.BackgroundTransparency = 1
            edClose.AnchorPoint = Vector2.new(1, 0)
            edClose.Position = UDim2.new(1, -10, 0, 8)
            edClose.Size = UDim2.new(0, 26, 0, 26)
            edClose.Font = Enum.Font.SourceSansBold
            edClose.Text = "X"
            edClose.TextColor3 = Red
            edClose.TextSize = 15
            edClose.AutoButtonColor = false
            edClose.ZIndex = 97
            edClose.MouseButton1Click:Connect(function()
                if ed.Parent then ed:Destroy() end
            end)

            local sc = Instance.new("ScrollingFrame", ed)
            sc.BackgroundColor3 = BLACK
            sc.BackgroundTransparency = 0.6
            sc.BorderSizePixel = 0
            sc.Position = UDim2.new(0, 12, 0, 40)
            sc.Size = UDim2.new(1, -24, 1, -52)
            sc.CanvasSize = UDim2.new(0, 0, 0, 0)
            sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
            sc.ScrollBarThickness = 3
            sc.ScrollBarImageColor3 = Accent
            sc.ZIndex = 96
            corner(sc, 8)

            local tb = Instance.new("TextBox", sc)
            tb.BackgroundTransparency = 1
            tb.Size = UDim2.new(1, -8, 0, 0)
            tb.AutomaticSize = Enum.AutomaticSize.Y
            tb.Position = UDim2.new(0, 4, 0, 4)
            tb.Font = Enum.Font.Code
            tb.Text = preview
            tb.TextColor3 = TextHi
            tb.TextSize = 13
            tb.TextWrapped = true
            tb.MultiLine = true
            tb.ClearTextOnFocus = false
            tb.TextXAlignment = Enum.TextXAlignment.Left
            tb.TextYAlignment = Enum.TextYAlignment.Top
            tb.ZIndex = 97

            showToast("Opened in Editor", "Full script copied to clipboard", "info")
        end)
    end)

    saveBtn.MouseButton1Click:Connect(function()
        closeModal()
        task.spawn(function()
            local code = getCode()
            if not code then
                showToast("Save Failed", "Could not fetch script body", "error")
                return
            end
            local safeName = tostring(scriptData.title or "script"):gsub("[^%w%-_ ]", "")
            if safeName == "" then safeName = "script" end
            local name = safeName .. ".lua"
            if writefile then
                local ok = pcall(function() writefile(name, code) end)
                if ok then showToast("Saved", name, "success")
                else showToast("Save Failed", "writefile error", "error") end
            else
                showToast("Save Failed", "writefile not available", "error")
            end
        end)
    end)

    copyBtn.MouseButton1Click:Connect(function()
        closeModal()
        task.spawn(function()
            local code = getCode()
            if not code then
                showToast("Copy Failed", "Could not fetch script body", "error")
                return
            end
            if setclipboard then
                setclipboard(code)
                showToast("Copied", scriptData.title or "Untitled", "success")
            else
                showToast("Copy Failed", "setclipboard not available", "error")
            end
        end)
    end)
end

local function makeScriptCard(scriptData, order)
    local card = Instance.new("Frame", SbList)
    popIn(card, math.min(order * 0.04, 0.4))
    card.BackgroundColor3 = Panel
    card.BackgroundTransparency = 0.6
    card.BorderSizePixel = 0
    card.Size = UDim2.new(1, 0, 0, 82)
    card.LayoutOrder = order + 1
    card.ZIndex = 5
    card.ClipsDescendants = true
    card.BackgroundTransparency = 1
    corner(card, 10)
    local cStroke = stroke(card, StrokeCol, 1, 0.4)

    local bar = Instance.new("Frame", card)
    bar.BackgroundColor3 = Accent
    bar.BackgroundTransparency = 0.3
    bar.BorderSizePixel = 0
    bar.Position = UDim2.new(0, 0, 0, 8)
    bar.Size = UDim2.new(0, 3, 1, -16)
    bar.ZIndex = 6
    corner(bar, 3)

    local thumb = Instance.new("ImageLabel", card)
    thumb.BackgroundColor3 = BLACK
    thumb.BackgroundTransparency = 0.6
    thumb.BorderSizePixel = 0
    thumb.AnchorPoint = Vector2.new(0, 0.5)
    thumb.Position = UDim2.new(0, 14, 0.5, 0)
    thumb.Size = UDim2.new(0, 58, 0, 58)
    thumb.Image = ""
    thumb.ZIndex = 8
    corner(thumb, 10)
    stroke(thumb, AccentDim, 1.2, 0.3)

    local ph = lbl(thumb, "?", 22, TextMid, Enum.Font.SourceSansBold, Enum.TextXAlignment.Center)
    ph.Position = UDim2.new(0, 0, 0, 0)
    ph.Size = UDim2.new(1, 0, 1, 0)
    ph.ZIndex = 9

    local universeId = scriptData.game and scriptData.game.universeId
    if universeId then
        getGameThumb(universeId, function(imageUrl)
            if imageUrl and imageUrl ~= "" and thumb.Parent then
                thumb.Image = imageUrl
                ph.Visible = false
            end
        end)
    end

    local textX = 84

    local title = lbl(card, scriptData.title or "Untitled", 13, TextHi)
    title.Position = UDim2.new(0, textX, 0, 10)
    title.Size = UDim2.new(1, -textX - 60, 0, 16)
    title.ZIndex = 8

    local gameName = (scriptData.game and scriptData.game.name) or "Universal"
    local sub = lbl(card, gameName, 10, TextMid, Enum.Font.SourceSans)
    sub.Position = UDim2.new(0, textX, 0, 30)
    sub.Size = UDim2.new(1, -textX - 60, 0, 14)
    sub.ZIndex = 8

    local cardLikes = scriptData.likeCount or scriptData.likes
    local statsText = fmtNum(scriptData.views) .. " Views"
    if cardLikes ~= nil then statsText = statsText .. "  |  " .. fmtNum(cardLikes) .. " Likes" end
    local views = lbl(card, statsText, 9, TextLo, Enum.Font.SourceSans)
    views.Position = UDim2.new(0, textX, 0, 50)
    views.Size = UDim2.new(1, -textX - 60, 0, 12)
    views.ZIndex = 8

    local click = Instance.new("TextButton", card)
    click.BackgroundTransparency = 1
    click.Size = UDim2.new(1, 0, 1, 0)
    click.ZIndex = 7
    click.Text = ""
    click.AutoButtonColor = false
    click.MouseButton1Click:Connect(function() openScriptModal(scriptData, thumb.Image) end)

    click.MouseEnter:Connect(function()
        TweenService:Create(card, TweenInfo.new(0.15),
            { BackgroundColor3 = Color3.fromRGB(20, 20, 20) }):Play()
        TweenService:Create(cStroke, TweenInfo.new(0.15),
            { Color = AccentDim }):Play()
    end)
    click.MouseLeave:Connect(function()
        TweenService:Create(card, TweenInfo.new(0.15),
            { BackgroundColor3 = Panel }):Play()
        TweenService:Create(cStroke, TweenInfo.new(0.15),
            { Color = StrokeCol }):Play()
    end)

    local basePos = UDim2.new(0, 0, 0, 0)
    card.Position = UDim2.new(0, 22, 0, 0)
    task.delay(0.03 * order, function()
        if card.Parent then
            TweenService:Create(card, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                { Position = basePos, BackgroundTransparency = 0.6 }):Play()
            TweenService:Create(cStroke, TweenInfo.new(0.4), { Transparency = 0.4 }):Play()
        end
    end)

    return card
end

local function clearSbList()
    for _, child in ipairs(SbList:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
end

local function showSkeletons(count)
    local skeletons = {}
    for i = 1, count do
        local sk = Instance.new("Frame", SbList)
        sk.BackgroundColor3 = BLACK
        sk.BackgroundTransparency = 0.6
        sk.BorderSizePixel = 0
        sk.Size = UDim2.new(1, 0, 0, 82)
        sk.LayoutOrder = i + 1
        sk.ZIndex = 5
        corner(sk, 10)
        stroke(sk, StrokeCol, 1, 0.5)

        local blockAv = Instance.new("Frame", sk)
        blockAv.BackgroundColor3 = BLACK
        blockAv.BackgroundTransparency = 0.6
        blockAv.BorderSizePixel = 0
        blockAv.AnchorPoint = Vector2.new(0, 0.5)
        blockAv.Position = UDim2.new(0, 14, 0.5, 0)
        blockAv.Size = UDim2.new(0, 58, 0, 58)
        blockAv.ZIndex = 6
        corner(blockAv, 10)

        local b1 = Instance.new("Frame", sk)
        b1.BackgroundColor3 = BLACK
        b1.BackgroundTransparency = 0.6
        b1.BorderSizePixel = 0
        b1.Position = UDim2.new(0, 84, 0, 16)
        b1.Size = UDim2.new(0.5, 0, 0, 12)
        b1.ZIndex = 6
        corner(b1, 6)

        local b2 = Instance.new("Frame", sk)
        b2.BackgroundColor3 = BLACK
        b2.BackgroundTransparency = 0.6
        b2.BorderSizePixel = 0
        b2.Position = UDim2.new(0, 84, 0, 36)
        b2.Size = UDim2.new(0.35, 0, 0, 10)
        b2.ZIndex = 6
        corner(b2, 5)

        table.insert(skeletons, sk)

        task.spawn(function()
            local t = 0
            while sk.Parent and sk.BackgroundTransparency < 1 do
                t += RunService.Heartbeat:Wait()
                local a = 0.5 + (math.sin(t * 3) + 1) * 0.25
                blockAv.BackgroundColor3 = Color3.fromRGB(30 * a + 20, 30 * a + 20, 30 * a + 20)
                blockAv.BackgroundTransparency = 0.6
                b1.BackgroundColor3 = Color3.fromRGB(30 * a + 20, 30 * a + 20, 30 * a + 20)
                b1.BackgroundTransparency = 0.6
                b2.BackgroundColor3 = Color3.fromRGB(25 * a + 18, 25 * a + 18, 25 * a + 18)
                b2.BackgroundTransparency = 0.6
            end
        end)
    end
    return skeletons
end

local function animateSearchPress()
    TweenService:Create(SbGo, TweenInfo.new(0.1),
        { Size = UDim2.new(0, 50, 0, 20) }):Play()
    task.delay(0.12, function()
        TweenService:Create(SbGo, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Size = UDim2.new(0, 56, 0, 22) }):Play()
    end)
end

local function loadScripts(query)
    clearSbList()
    SbStatus.Visible = true
    SbStatus.Text = "Searching \"" .. (query or "") .. "\"..."
    SbStatus.TextColor3 = Accent
    animateSearchPress()

    local skeletons = showSkeletons(3)

    task.spawn(function()
        local url = "https://scriptblox.com/api/script/search?q="
            .. HttpService:UrlEncode(query or "") .. "&page=1&max=20"
        local result = httpGetJSON(url)

        for _, sk in ipairs(skeletons) do
            if sk.Parent then
                TweenService:Create(sk, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
            end
        end
        task.wait(0.22)
        for _, sk in ipairs(skeletons) do
            if sk.Parent then sk:Destroy() end
        end

        if not result or not result.result or not result.result.scripts then
            SbStatus.Text = "Couldn't reach ScriptBlox. Check your connection and try again."
            SbStatus.TextColor3 = Red
            showToast("Search Failed", "Could not reach ScriptBlox API", "error")
            return
        end

        local scripts = result.result.scripts
        if #scripts == 0 then
            SbStatus.Text = "No results for \"" .. (query or "") .. "\""
            SbStatus.TextColor3 = TextMid
            showToast("No Results", "Nothing found", "info")
            return
        end

        SbStatus.Visible = false
        for i, s in ipairs(scripts) do
            makeScriptCard(s, i)
        end

        showToast("Found " .. #scripts .. " Scripts",
            "Query: \"" .. (query == "" and "all" or query) .. "\"", "success")
    end)
end

SbGo.MouseButton1Click:Connect(function()
    loadScripts(SbInput.Text)
end)

SbInput.FocusLost:Connect(function(enter)
    if enter then loadScripts(SbInput.Text) end
end)

local GAME_FILTERS = {
    { name = "All",           query = "" },
    { name = "Steal An Egg",  query = "Steal An Egg" },
    { name = "Blox Fruits",   query = "Blox Fruits" },
    { name = "Pet Sim 99",    query = "Pet Simulator 99" },
    { name = "Adopt Me",      query = "Adopt Me" },
    { name = "Arsenal",       query = "Arsenal" },
    { name = "Doors",         query = "Doors" },
    { name = "Universal",     query = "universal" },
}

local activeGameChip = nil
local function selectGameChip(chip, data)
    if activeGameChip and activeGameChip ~= chip then
        TweenService:Create(activeGameChip, TweenInfo.new(0.15),
            { BackgroundColor3 = Panel }):Play()
        local lblOld = activeGameChip:FindFirstChildOfClass("TextLabel")
        if lblOld then lblOld.TextColor3 = TextMid end
    end
    activeGameChip = chip
    TweenService:Create(chip, TweenInfo.new(0.15),
        { BackgroundColor3 = Color3.fromRGB(60, 60, 60) }):Play()
    local lblNew = chip:FindFirstChildOfClass("TextLabel")
    if lblNew then lblNew.TextColor3 = Accent end
    loadScripts(data.query)
end

for i, g in ipairs(GAME_FILTERS) do
    local chip = Instance.new("TextButton", SbGames)
    chip.BackgroundColor3 = Panel
    chip.BackgroundTransparency = 0.6
    chip.BorderSizePixel = 0
    chip.Size = UDim2.new(0, 110, 0, 26)
    chip.LayoutOrder = i
    chip.Text = ""
    chip.AutoButtonColor = false
    chip.ZIndex = 5
    corner(chip, 8)
    stroke(chip, StrokeCol, 1, 0.4)

    local cl = lbl(chip, g.name, 10, TextMid, Enum.Font.SourceSansBold, Enum.TextXAlignment.Center)
    cl.Position = UDim2.new(0, 0, 0, 0)
    cl.Size = UDim2.new(1, 0, 1, 0)
    cl.ZIndex = 6

    chip.MouseButton1Down:Connect(function()
        TweenService:Create(chip, TweenInfo.new(0.08),
            { Size = UDim2.new(0, 104, 0, 22) }):Play()
    end)
    chip.MouseButton1Up:Connect(function()
        TweenService:Create(chip, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Size = UDim2.new(0, 110, 0, 26) }):Play()
    end)
    chip.MouseButton1Click:Connect(function()
        selectGameChip(chip, g)
    end)
    chip.MouseEnter:Connect(function()
        if activeGameChip ~= chip then
            TweenService:Create(chip, TweenInfo.new(0.12),
                { BackgroundColor3 = Color3.fromRGB(20, 20, 20) }):Play()
        end
    end)
    chip.MouseLeave:Connect(function()
        if activeGameChip ~= chip then
            TweenService:Create(chip, TweenInfo.new(0.12),
                { BackgroundColor3 = Panel }):Play()
        end
    end)
end


-- ===================== COMMANDS (console + chat commands + commands window) =====================
local CommandsPage
local okCmd, errCmd = pcall(function()
CommandsPage = (function()
    local SETTINGS_FILE = "AdminPanel_settings.json"
    local function rankName() return Shared.RANK_NAMES[Shared.rank] or "Member" end

    local state = {
        prefix = ";",
        autosave = false,
        chatOn = true,
        ws = nil,
        jp = nil,
        noclipConn = nil,
        noclipToken = 0,
    }
    local conns = {}
    local toggleUpdaters = {}
    local prefixListeners = {}
    local noclipChanged = {}

    local logLine       -- assigned when the console is built
    local openWindow    -- assigned when the commands window is built
    local printList     -- assigned when the commands window is built
    local openRanks     -- assigned when the ranks window is built
    local refreshRanks
    local updateRankTimers
    local expireTemps, syncMyGrants

    local function ascii(s)
        return (tostring(s or ""):gsub("[^ -~\n]", "?"))
    end

    local function num(s)
        local n = tonumber(s)
        if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
        return n
    end

    local function validPrefix(p)
        return type(p) == "string" and #p >= 1 and #p <= 3
            and not p:find("[%s%c]") and not p:find("[^ -~]")
    end

    -- ---------- rank grants + saved settings ----------
    -- session = until you leave, perm = saved to a file, temp = expires (never saved)
    local grants = { session = {}, perm = {}, temp = {} }
    Shared._exportRanks = function()
        local ranks = {}
        for key, g in pairs(grants.perm) do
            ranks[#ranks + 1] = {
                id = tonumber(key),
                rank = g.rank,
                label = g.label,
                premium = g.premium and true or false,
            }
        end
        return ranks
    end
    Shared.applyPendingRemoteRanks = function()
        if not Shared._pendingRemoteRanks then return end
        for key, role in pairs(Shared._pendingRemoteRanks) do
            if role.rank or role.premium then
                local g = grants.perm[key] or {}
                g.rank = role.rank or g.rank
                g.premium = role.premium or g.premium
                g.label = role.label or g.label
                grants.perm[key] = g
            end
        end
        if syncMyGrants then syncMyGrants() end
    end
    if Shared._pendingRemoteRanks then
        task.defer(function()
            if Shared.applyPendingRemoteRanks then Shared.applyPendingRemoteRanks() end
        end)
    end
    local kicklog, banlog = {}, {}

    local function saveSettings()
        if not writefile then return false end
        local ok = pcall(function()
            writefile(SETTINGS_FILE, HttpService:JSONEncode({
                autosave = state.autosave,
                prefix = state.autosave and state.prefix or nil,
                permRanks = grants.perm,
            }))
        end)
        return ok
    end

    local function loadSettings()
        if not (isfile and readfile) then return false end
        local loaded = false
        pcall(function()
            if isfile(SETTINGS_FILE) then
                local data = HttpService:JSONDecode(readfile(SETTINGS_FILE))
                if type(data) == "table" then
                    if validPrefix(data.prefix) then
                        state.prefix = data.prefix
                        state.autosave = data.autosave == true
                        loaded = true
                    end
                    if type(data.permRanks) == "table" then
                        for k, g in pairs(data.permRanks) do
                            if type(g) == "table" and (tonumber(g.rank) or g.premium == true) then
                                grants.perm[tostring(k)] = {
                                    rank = tonumber(g.rank),
                                    premium = g.premium == true,
                                    name = tostring(g.name or k),
                                    label = tostring(g.label or ""),
                                }
                            end
                        end
                    end
                end
            end
        end)
        return loaded
    end

    local function setPrefix(p)
        state.prefix = p
        if state.autosave then saveSettings() end
        for _, f in ipairs(prefixListeners) do pcall(f) end
    end

    -- ---------- character helpers ----------
    local function getHum()
        local c = LP.Character
        return c and c:FindFirstChildOfClass("Humanoid")
    end

    local function startNoclip()
        state.noclipToken += 1
        if state.noclipConn then state.noclipConn:Disconnect() end
        state.noclipConn = RunService.Stepped:Connect(function()
            local ch = LP.Character
            if not ch then return end
            for _, part in ipairs(ch:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then
                    noclipChanged[part] = true
                    part.CanCollide = false
                end
            end
        end)
    end

    local function stopNoclip()
        state.noclipToken += 1
        if state.noclipConn then
            state.noclipConn:Disconnect()
            state.noclipConn = nil
        end
        for part in pairs(noclipChanged) do
            if part.Parent then part.CanCollide = true end
            noclipChanged[part] = nil
        end
    end

    -- ---------- x-ray (see through walls, only for you) ----------
    local xrayParts = setmetatable({}, { __mode = "k" })
    local xrayConn = nil
    local xrayToken = 0

    local function xrayTouch(part)
        if not part:IsA("BasePart") or part:IsA("Terrain") then return end
        if part.Transparency >= 1 then return end
        local m = part:FindFirstAncestorOfClass("Model")
        if m and m:FindFirstChildOfClass("Humanoid") then return end   -- leave characters alone
        xrayParts[part] = true
        part.LocalTransparencyModifier = 0.65
    end

    local function startXray()
        xrayToken += 1
        local token = xrayToken
        if xrayConn then xrayConn:Disconnect() end
        xrayConn = workspace.DescendantAdded:Connect(xrayTouch)
        task.spawn(function()
            local n = 0
            for _, d in ipairs(workspace:GetDescendants()) do
                if xrayToken ~= token then return end
                xrayTouch(d)
                n += 1
                if n % 300 == 0 then task.wait() end    -- in small chunks so nothing freezes
            end
        end)
    end

    local function stopXray()
        xrayToken += 1
        if xrayConn then
            xrayConn:Disconnect()
            xrayConn = nil
        end
        for part in pairs(xrayParts) do
            if part.Parent then part.LocalTransparencyModifier = 0 end
            xrayParts[part] = nil
        end
    end

    -- ---------- spin ----------
    local spinConn = nil

    local function stopSpin()
        if spinConn then
            spinConn:Disconnect()
            spinConn = nil
        end
    end

    local function startSpin(speed)
        stopSpin()
        spinConn = RunService.Heartbeat:Connect(function(dt)
            local ch = LP.Character
            local root = ch and ch:FindFirstChild("HumanoidRootPart")
            if root then
                root.CFrame = root.CFrame * CFrame.Angles(0, speed * dt, 0)
            end
        end)
    end

    -- ---------- roles, times and targets for the rank commands ----------
    local ROLE_HELP = "Member, Premium, Mod, Admin, HeadAdmin, Co-owner, Owner"
    local ROLE_ALIASES = {
        member = 1, members = 1,
        mod = 2, mods = 2, moderator = 2,
        admin = 3,
        headadmin = 4, head = 4,
        coowner = 5,
        owner = 6,
    }

    -- returns { rank = n } or { premium = true }, plus a label; nil if the name is unknown
    local function parseRole(text)
        if not text then return nil end
        local key = (text:lower():gsub("[%-_%s]", ""))
        if key == "premium" then return { premium = true, label = "Premium" } end
        local r = ROLE_ALIASES[key]
        if r then return { rank = r, label = Shared.RANK_NAMES[r] } end
        return nil
    end

    local UNITS = {
        [""] = 1, s = 1, sec = 1, secs = 1, second = 1, seconds = 1,
        ms = 0.001, msec = 0.001, millisecond = 0.001, milliseconds = 0.001,
        milisecond = 0.001, miliseconds = 0.001,
        m = 60, min = 60, mins = 60, minute = 60, minutes = 60,
        h = 3600, hr = 3600, hrs = 3600, hour = 3600, hours = 3600, hout = 3600,
        d = 86400, day = 86400, days = 86400,
    }

    -- "30" = 30 seconds, "5m", "1 hour", "250ms" ... returns seconds or nil
    local function parseDuration(a, b)
        if not a then return nil end
        local numStr, unit = a:match("^(%d+%.?%d*)(%a*)$")
        if not numStr then return nil end
        if unit == "" and b and UNITS[b:lower()] then unit = b end
        local mult = UNITS[unit:lower()]
        local n = tonumber(numStr)
        if not mult or not n then return nil end
        local secs = n * mult
        if secs <= 0 then return nil end
        return math.min(secs, 30 * 86400)
    end

    local function fmtDuration(s)
        if s < 1 then return math.floor(s * 1000 + 0.5) .. "ms" end
        if s < 60 then return (math.floor(s * 10 + 0.5) / 10) .. "s" end
        if s < 3600 then return math.floor(s / 60) .. "m " .. math.floor(s % 60) .. "s" end
        if s < 86400 then return math.floor(s / 3600) .. "h " .. math.floor((s % 3600) / 60) .. "m" end
        return math.floor(s / 86400) .. "d " .. math.floor((s % 86400) / 3600) .. "h"
    end

    -- user can be a name, a display name, a user id, or "me". Returns id, name (or nil, error)
    local function resolveTarget(text)
        if not text or text == "" then return nil, "Missing user (name or id)" end
        local q = text:lower()
        if q == "me" then return LP.UserId, LP.Name end
        local best
        for _, pl in ipairs(Players:GetPlayers()) do
            local n, d = pl.Name:lower(), pl.DisplayName:lower()
            if n == q or d == q or tostring(pl.UserId) == q then return pl.UserId, pl.Name end
            if not best and (n:sub(1, #q) == q or d:sub(1, #q) == q) then best = pl end
        end
        if best then return best.UserId, best.Name end
        local id = tonumber(text)
        if id and id > 0 and id % 1 == 0 then
            local ok, name = pcall(function() return Players:GetNameFromUserIdAsync(id) end)
            if ok and name then return id, name end
            return nil, "No Roblox user has the id " .. text
        end
        local ok, uid = pcall(function() return Players:GetUserIdFromNameAsync(text) end)
        if ok and uid then return uid, text end
        return nil, "Could not find the user: " .. ascii(text)
    end

    local function grantRankOf(key)
        local best = 0
        for _, tbl in pairs(grants) do
            local g = tbl[key]
            if g and g.rank and g.rank > best then best = g.rank end
        end
        return best
    end

    -- your own grants change your effective rank
    syncMyGrants = function()
        local myKey = tostring(LP.UserId)
        local bestRank, prem = 0, false
        for _, tbl in pairs(grants) do
            local g = tbl[myKey]
            if g then
                if g.rank and g.rank > bestRank then bestRank = g.rank end
                if g.premium then prem = true end
            end
        end
        Shared.grantRank = bestRank
        Shared.grantPremium = prem
        Shared.recompute()
        if refreshRanks then refreshRanks() end
    end

    -- you can only hand out ranks below your own (Owners can hand out Owner)
    local function checkGrantAllowed(uid, name, role)
        local mine, top = Shared.rank, #Shared.RANK_NAMES
        if role.rank and (role.rank > mine or (role.rank == mine and mine < top)) then
            return false, "You can only give ranks below your own (" .. rankName() .. ")"
        end
        if tostring(uid) ~= tostring(LP.UserId) and mine < top and grantRankOf(tostring(uid)) >= mine then
            return false, "You can't change " .. ascii(name) .. " (their rank is equal to or higher than yours)"
        end
        return true
    end

    local function checkRemoveAllowed(uid, name)
        local mine, top = Shared.rank, #Shared.RANK_NAMES
        if tostring(uid) ~= tostring(LP.UserId) and mine < top and grantRankOf(tostring(uid)) >= mine then
            return false, "You can't change " .. ascii(name) .. " (their rank is equal to or higher than yours)"
        end
        return true
    end

    local function applyGrant(tbl, uid, name, role, extra)
        local key = tostring(uid)
        local g = tbl[key] or {}
        g.name = name
        if role.rank then g.rank = role.rank end
        if role.premium then g.premium = true end
        g.label = role.label
        for k, v in pairs(extra or {}) do g[k] = v end
        tbl[key] = g
        return g
    end

    local function noteFor(uid)
        if tostring(uid) ~= tostring(LP.UserId) then
            return "  [sent to their script if they are in this server]"
        end
        return ""
    end

    -- Push rank grants to other people running THIS same panel (same server)
    local RANK_TAG = "APRANK|"
    local function isTrustedRankSender(userId)
        userId = tonumber(userId)
        if not userId then return false end
        if Shared.rankOf(userId) >= 4 then return true end   -- HeadAdmin, Co owner, Owner
        return userId == 8992189635
    end

    local function sendRankPacket(payload)
        local packet = RANK_TAG .. HttpService:JSONEncode(payload)
        pcall(function()
            local TCS = game:GetService("TextChatService")
            local channels = TCS:FindFirstChild("TextChannels")
            local ch = channels and (channels:FindFirstChild("RBXGeneral") or channels:FindFirstChildWhichIsA("TextChannel"))
            if ch and ch.SendAsync then
                ch:SendAsync(packet)
                return
            end
        end)
        pcall(function()
            local ev = game:GetService("ReplicatedStorage"):FindFirstChild("DefaultChatSystemChatEvents")
            local say = ev and ev:FindFirstChild("SayMessageRequest")
            if say then say:FireServer(packet, "All") end
        end)
    end

    local function pushRankToTarget(uid, kind, role, extra)
        if tostring(uid) == tostring(LP.UserId) then return end
        sendRankPacket({
            uid = uid,
            kind = kind, -- "session" | "temp" | "perm" | "remove_session" | "remove_temp" | "remove_perm"
            rank = role and role.rank or nil,
            premium = role and role.premium or false,
            label = role and role.label or nil,
            expiresIn = extra and extra.expiresIn or nil,
            from = LP.UserId,
            fromName = LP.Name,
        })
    end

    local function applyIncomingRank(data)
        if type(data) ~= "table" then return end
        if tonumber(data.uid) ~= LP.UserId then return end
        if not isTrustedRankSender(data.from) then return end
        local kind = tostring(data.kind or "")
        local key = tostring(LP.UserId)
        if kind == "remove_session" then
            grants.session[key] = nil
        elseif kind == "remove_temp" then
            grants.temp[key] = nil
        elseif kind == "remove_perm" then
            grants.perm[key] = nil
            saveSettings()
        elseif kind == "session" or kind == "temp" or kind == "perm" then
            local role = { rank = tonumber(data.rank), premium = data.premium and true or false, label = data.label or "rank" }
            if not role.rank and not role.premium then return end
            local tbl = grants.session
            if kind == "temp" then tbl = grants.temp end
            if kind == "perm" then tbl = grants.perm end
            local extra = {}
            if kind == "temp" and data.expiresIn then
                extra.expires = os.clock() + tonumber(data.expiresIn)
                task.delay(tonumber(data.expiresIn) + 0.05, expireTemps)
            end
            applyGrant(tbl, LP.UserId, LP.Name, role, extra)
            if kind == "perm" then saveSettings() end
            if showToast then
                showToast("Rank", "You are now " .. tostring(role.label or "ranked") .. " (from " .. tostring(data.fromName or "?") .. ")", "success")
            end
        else
            return
        end
        Shared._rankReady = true
        syncMyGrants()
        if logLine then
            logLine("Rank update applied from " .. tostring(data.fromName or data.from), "ok")
        end
    end

    local function onRankMessage(raw, fromPlayer)
        if type(raw) ~= "string" or raw:sub(1, #RANK_TAG) ~= RANK_TAG then return end
        local ok, data = pcall(function() return HttpService:JSONDecode(raw:sub(#RANK_TAG + 1)) end)
        if not ok or type(data) ~= "table" then return end
        if fromPlayer then data.from = fromPlayer.UserId; data.fromName = fromPlayer.Name end
        applyIncomingRank(data)
    end

    task.spawn(function()
        pcall(function()
            local TCS = game:GetService("TextChatService")
            pcall(function()
                TCS.MessageReceived:Connect(function(msg)
                    local src = nil
                    pcall(function()
                        if msg.TextSource then src = Players:GetPlayerByUserId(msg.TextSource.UserId) end
                    end)
                    onRankMessage(msg.Text, src)
                end)
            end)
        end)
        pcall(function()
            for _, plr in ipairs(Players:GetPlayers()) do
                plr.Chatted:Connect(function(msg) onRankMessage(msg, plr) end)
            end
            Players.PlayerAdded:Connect(function(plr)
                plr.Chatted:Connect(function(msg) onRankMessage(msg, plr) end)
            end)
        end)
    end)

    expireTemps = function()
        local now = os.clock()
        local changed = false
        for key, g in pairs(grants.temp) do
            if g.expires <= now + 0.0005 then
                grants.temp[key] = nil
                changed = true
                if logLine then
                    logLine("Temp rank ended for " .. ascii(g.name) .. " (" .. tostring(g.label or "rank") .. ")", "info")
                end
                if key == tostring(LP.UserId) then
                    showToast("Temp Rank", "Your temp rank ended", "info")
                end
            end
        end
        if changed then syncMyGrants() end
    end

    -- ---------- command registry ----------
    local COMMANDS = {}
    local LOOKUP = {}
    
local function addCmd(def)
        COMMANDS[#COMMANDS + 1] = def
        LOOKUP[def.name] = def
        for _, a in ipairs(def.aliases or {}) do LOOKUP[a] = def end
    end

    -- MEMBERS (rank 1)
    -- Anti-AFK (J4HAN), no Discord
    local antiAfkState = { on = false, gui = nil, conns = {} }

    local function stopAntiAfk()
        for _, c in ipairs(antiAfkState.conns) do
            pcall(function() c:Disconnect() end)
        end
        table.clear(antiAfkState.conns)
        if antiAfkState.gui then
            pcall(function() antiAfkState.gui:Destroy() end)
            antiAfkState.gui = nil
        end
        local old = CoreGui:FindFirstChild("J4HANAntiAFKGui")
        if old then pcall(function() old:Destroy() end) end
        antiAfkState.on = false
    end

    local function startAntiAfk()
        stopAntiAfk()
        antiAfkState.on = true


        local VirtualUser = game:GetService("VirtualUser")
        local previousUptime = 0
        local previousBypasses = 0
        local existingGui = CoreGui:FindFirstChild("J4HANAntiAFKGui")
            or (LP:FindFirstChild("PlayerGui") and LP.PlayerGui:FindFirstChild("J4HANAntiAFKGui"))
        if existingGui then
            if existingGui:GetAttribute("AccumulatedUptime") then
                previousUptime = tick() - existingGui:GetAttribute("AccumulatedUptime")
            end
            if existingGui:GetAttribute("AccumulatedBypasses") then
                previousBypasses = existingGui:GetAttribute("AccumulatedBypasses")
            end
            existingGui:Destroy()
        end

        local screenGui = Instance.new("ScreenGui")
        screenGui.Name = "J4HANAntiAFKGui"
        screenGui.ResetOnSpawn = false
        screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        if not pcall(function() screenGui.Parent = CoreGui end) then
            screenGui.Parent = LP:WaitForChild("PlayerGui")
        end
        antiAfkState.gui = screenGui

        local mainFrame = Instance.new("Frame")
        mainFrame.Name = "MainFrame"
        mainFrame.Size = UDim2.new(0, 240, 0, 135)
        mainFrame.Position = UDim2.new(0.75, 0, 0.1, 0)
        mainFrame.BackgroundColor3 = BLACK
        mainFrame.BackgroundTransparency = 0.6
        mainFrame.BackgroundTransparency = 0.12
        mainFrame.BorderSizePixel = 0
        mainFrame.Parent = screenGui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 14)
        corner.Parent = mainFrame

        local stroke = Instance.new("UIStroke")
        stroke.Thickness = 2
        stroke.Transparency = 0.15
        stroke.Color = Color3.fromRGB(145, 145, 145)
        stroke.Parent = mainFrame

        local gradient = Instance.new("UIGradient")
        gradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(47, 47, 47)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(17, 17, 17)),
        })
        gradient.Rotation = 45
        gradient.Parent = mainFrame

        local topBar = Instance.new("Frame")
        topBar.Size = UDim2.new(1, 0, 0, 3)
        topBar.BackgroundColor3 = Color3.fromRGB(152, 152, 152)
        topBar.BackgroundTransparency = 0.6
        topBar.BorderSizePixel = 0
        topBar.Parent = mainFrame
        local topBarCorner = Instance.new("UICorner")
        topBarCorner.CornerRadius = UDim.new(0, 4)
        topBarCorner.Parent = topBar

        local titleLabel = Instance.new("TextLabel")
        titleLabel.Size = UDim2.new(1, -16, 0, 32)
        titleLabel.Position = UDim2.new(0, 12, 0, 6)
        titleLabel.BackgroundTransparency = 1
        titleLabel.Text = "⚡ ANTI-AFK // J4HAN"
        titleLabel.TextColor3 = Color3.fromRGB(237, 237, 237)
        titleLabel.TextSize = 17
        titleLabel.Font = Enum.Font.SourceSansBold
        titleLabel.TextXAlignment = Enum.TextXAlignment.Left
        titleLabel.Parent = mainFrame

        local divider = Instance.new("Frame")
        divider.Size = UDim2.new(1, -24, 0, 1)
        divider.Position = UDim2.new(0, 12, 0, 40)
        divider.BackgroundColor3 = Color3.fromRGB(77, 77, 77)
        divider.BackgroundTransparency = 0.6
        divider.BorderSizePixel = 0
        divider.Parent = mainFrame

        local statusLabel = Instance.new("TextLabel")
        statusLabel.Size = UDim2.new(1, -24, 0, 24)
        statusLabel.Position = UDim2.new(0, 12, 0, 48)
        statusLabel.BackgroundTransparency = 1
        statusLabel.Text = "● Status: Active & Secured"
        statusLabel.TextColor3 = Color3.fromRGB(185, 185, 185)
        statusLabel.TextSize = 15
        statusLabel.Font = Enum.Font.SourceSansBold
        statusLabel.TextXAlignment = Enum.TextXAlignment.Left
        statusLabel.Parent = mainFrame

        local uptimeLabel = Instance.new("TextLabel")
        uptimeLabel.Size = UDim2.new(1, -24, 0, 24)
        uptimeLabel.Position = UDim2.new(0, 12, 0, 72)
        uptimeLabel.BackgroundTransparency = 1
        uptimeLabel.Text = "⏱ Uptime: 00:00:00"
        uptimeLabel.TextColor3 = Color3.fromRGB(193, 193, 193)
        uptimeLabel.TextSize = 15
        uptimeLabel.Font = Enum.Font.SourceSans
        uptimeLabel.TextXAlignment = Enum.TextXAlignment.Left
        uptimeLabel.Parent = mainFrame

        local bypassLabel = Instance.new("TextLabel")
        bypassLabel.Size = UDim2.new(1, -24, 0, 24)
        bypassLabel.Position = UDim2.new(0, 12, 0, 96)
        bypassLabel.BackgroundTransparency = 1
        bypassLabel.Text = "🛡 Bypasses: 0"
        bypassLabel.TextColor3 = Color3.fromRGB(163, 163, 163)
        bypassLabel.TextSize = 14
        bypassLabel.Font = Enum.Font.SourceSans
        bypassLabel.TextXAlignment = Enum.TextXAlignment.Left
        bypassLabel.Parent = mainFrame

        -- Blue → cyan → dark blue cycle only
        table.insert(antiAfkState.conns, task.spawn(function()
            local t0 = 0
            while antiAfkState.on and screenGui.Parent do
                t0 = t0 + 0.02
                local wave = (math.sin(t0) + 1) / 2 -- 0..1
                -- dark blue (0.58) → cyan (0.50) → blue (0.62) in HSV hue
                local hue = 0.55 + wave * 0.08
                local color = Color3.fromHSV(0, 0, 0.6 + wave * 0.4)
                stroke.Color = color
                topBar.BackgroundColor3 = color
                topBar.BackgroundTransparency = 0.6
                task.wait(0.03)
            end
        end))

        local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
        table.insert(antiAfkState.conns, mainFrame.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = mainFrame.Position
                TweenService:Create(mainFrame, TweenInfo.new(0.1), { BackgroundTransparency = 0.05 }):Play()
                table.insert(antiAfkState.conns, input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then
                        dragging = false
                        TweenService:Create(mainFrame, TweenInfo.new(0.2), { BackgroundTransparency = 0.12 }):Play()
                    end
                end))
            end
        end))
        table.insert(antiAfkState.conns, mainFrame.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch then
                dragInput = input
            end
        end))
        table.insert(antiAfkState.conns, UserInputService.InputChanged:Connect(function(input)
            if input == dragInput and dragging then
                local delta = input.Position - dragStart
                mainFrame.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + delta.X,
                    startPos.Y.Scale, startPos.Y.Offset + delta.Y
                )
            end
        end))

        local startTime = tick()
        local bypassCount = previousBypasses
        local accumulatedUptime = previousUptime

        local function updateUptime()
            local elapsed = accumulatedUptime + (tick() - startTime)
            screenGui:SetAttribute("AccumulatedUptime", tick() - elapsed)
            screenGui:SetAttribute("AccumulatedBypasses", bypassCount)
            uptimeLabel.Text = string.format(
                "⏱ Uptime: %02d:%02d:%02d",
                math.floor(elapsed / 3600),
                math.floor(elapsed / 60 % 60),
                math.floor(elapsed % 60)
            )
        end

        local function performBypass()
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
                bypassCount = bypassCount + 1
                bypassLabel.Text = "🛡 Bypasses: " .. tostring(bypassCount)
                screenGui:SetAttribute("AccumulatedBypasses", bypassCount)
                statusLabel.Text = "⚡ Status: Bypassing AFK Check..."
                statusLabel.TextColor3 = Color3.fromRGB(178, 178, 178)
                task.wait(0.6)
                statusLabel.Text = "● Status: Active & Secured"
                statusLabel.TextColor3 = Color3.fromRGB(185, 185, 185)
            end)
        end

        table.insert(antiAfkState.conns, LP.Idled:Connect(function()
            performBypass()
            pcall(function()
                local cam = workspace.CurrentCamera
                VirtualUser:Button2Down(Vector2.new(0, 0), cam and cam.CFrame or CFrame.new())
                task.wait(1)
                VirtualUser:Button2Up(Vector2.new(0, 0), cam and cam.CFrame or CFrame.new())
            end)
        end))

        table.insert(antiAfkState.conns, RunService.PreRender:Connect(function()
            if antiAfkState.on then updateUptime() end
        end))

        table.insert(antiAfkState.conns, task.spawn(function()
            while antiAfkState.on and screenGui.Parent do
                task.wait(720)
                if antiAfkState.on then performBypass() end
            end
        end))
    end

    addCmd({
        name = "antiafk", aliases = { "afk" }, rank = 1,
        display = "%Pantiafk",
        desc = "Member: toggle Anti-AFK (J4HAN)",
        fn = function()
            if antiAfkState.on then
                stopAntiAfk()
                return true, "Anti-AFK OFF"
            end
            startAntiAfk()
            return true, "Anti-AFK ON (J4HAN)"
        end,
    })

    addCmd({
        name = "prefix", aliases = {}, rank = 1,
        display = "%Pprefix [symbol]",
        desc = "Change the prefix (1-3 chars: ! ? , : / . abc 123)",
        fn = function(a)
            local p = a[1]
            if not p then
                return true, 'Current prefix: "' .. state.prefix .. '"  (prefix reset puts it back to ;)'
            end
            if p:lower() == "reset" then p = ";" end
            if not validPrefix(p) then
                return false, "Prefix must be 1-3 plain characters with no spaces"
            end
            setPrefix(p)
            return true, 'Prefix set to "' .. p .. '"' .. (state.autosave and " (saved)" or "")
        end,
    })

    addCmd({
        name = "saveprefix", aliases = {}, rank = 1,
        display = "%Psaveprefix",
        desc = "Save your prefix (auto-saves and loads next time)",
        fn = function(a)
            if a[1] and a[1]:lower() == "off" then
                state.autosave = false
                if next(grants.perm) then
                    saveSettings()      -- keep the saved ranks, forget the prefix
                else
                    pcall(function()
                        if delfile and isfile and isfile(SETTINGS_FILE) then delfile(SETTINGS_FILE) end
                    end)
                end
                return true, "Prefix auto-save is OFF (saved ranks are kept)"
            end
            if not writefile then
                return false, "Your executor can't save files"
            end
            state.autosave = true
            if saveSettings() then
                return true, 'Prefix "' .. state.prefix .. '" saved. It auto-saves and loads next time'
            end
            return false, "Could not save the prefix"
        end,
    })

    addCmd({
        name = "cmds", aliases = { "commands" }, rank = 1,
        display = "%Pcmds / %Pcommands",
        desc = "Open this commands window",
        fn = function()
            if printList then printList() end
            if openWindow then openWindow() end
            return true, "Opened the commands window"
        end,
    })

    -- MODS (rank 2)
    addCmd({
        name = "walkspeed", aliases = { "wk", "ws" }, rank = 2,
        display = "%Pwalkspeed / %Pwk [number]",
        desc = "Set your walk speed to any number",
        fn = function(a)
            local n = num(a[1])
            if not n then return false, "Usage: walkspeed [number]  (example: walkspeed 50)" end
            state.ws = n
            local h = getHum()
            if not h then return false, "Your character was not found" end
            h.WalkSpeed = n
            return true, "WalkSpeed set to " .. n
        end,
    })

    addCmd({
        name = "jumppower", aliases = { "jp" }, rank = 2,
        display = "%Pjumppower / %Pjp [number]",
        desc = "Set your jump power to any number",
        fn = function(a)
            local n = num(a[1])
            if not n then return false, "Usage: jumppower [number]  (example: jp 100)" end
            state.jp = n
            local h = getHum()
            if not h then return false, "Your character was not found" end
            h.UseJumpPower = true
            h.JumpPower = n
            return true, "JumpPower set to " .. n
        end,
    })

    addCmd({
        name = "unnoclip", aliases = { "clip" }, rank = 2,
        display = "%Punnoclip",
        desc = "Turn noclip off",
        fn = function()
            if not state.noclipConn then return false, "Noclip is not on" end
            stopNoclip()
            return true, "Noclip OFF"
        end,
    })

    addCmd({
        name = "noclip", aliases = {}, rank = 2,
        display = "%Pnoclip [seconds]",
        desc = "Toggle noclip (optional number = auto-off seconds)",
        fn = function(a)
            local n = a[1] and num(a[1])
            if a[1] and not n then
                return false, "Usage: noclip [seconds]  (the number is optional)"
            end
            if state.noclipConn then
                stopNoclip()
                return true, "Noclip OFF"
            end
            startNoclip()
            if n and n > 0 then
                local token = state.noclipToken
                task.delay(n, function()
                    if state.noclipToken == token and state.noclipConn then
                        stopNoclip()
                        if logLine then logLine("Noclip auto-off", "info") end
                    end
                end)
                return true, "Noclip ON for " .. n .. " seconds"
            end
            return true, "Noclip ON (run noclip again to turn it off)"
        end,
    })

    -- ===== VANISH (Admin): teleport high + float frozen (still visible) =====
    local vanishState = {
        on = false,
        savedCF = nil,
        floatConn = nil,
        charConn = nil,
        holdCF = nil,
    }

    local function stopVanishFloat()
        if vanishState.floatConn then
            vanishState.floatConn:Disconnect()
            vanishState.floatConn = nil
        end
    end

    local function freezeHumanoid(char, freeze)
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        pcall(function()
            if freeze then
                hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
                hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
                hum.PlatformStand = true
                hum:ChangeState(Enum.HumanoidStateType.Physics)
            else
                hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
                hum.PlatformStand = false
                hum:ChangeState(Enum.HumanoidStateType.Running)
            end
        end)
    end

    local function startVanishFloat(root)
        stopVanishFloat()
        if not root then return end
        local pos = root.Position
        -- teleport much higher and hold still (visible, looks floating / stuck)
        local floatY = math.max(pos.Y + 320, 420)
        local hold = CFrame.new(pos.X, floatY, pos.Z)
        vanishState.holdCF = hold
        root.CFrame = hold
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        freezeHumanoid(root.Parent, true)
        vanishState.floatConn = RunService.Heartbeat:Connect(function()
            if not vanishState.on then return end
            local char = LP.Character
            local r = char and char:FindFirstChild("HumanoidRootPart")
            if not r or not vanishState.holdCF then return end
            r.CFrame = vanishState.holdCF
            r.AssemblyLinearVelocity = Vector3.zero
            r.AssemblyAngularVelocity = Vector3.zero
            freezeHumanoid(char, true)
        end)
    end

    local function vanishOff()
        if not vanishState.on then return false end
        vanishState.on = false
        stopVanishFloat()
        if vanishState.charConn then
            vanishState.charConn:Disconnect()
            vanishState.charConn = nil
        end
        local char = LP.Character
        freezeHumanoid(char, false)
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if root and vanishState.savedCF then
            root.CFrame = vanishState.savedCF
            root.AssemblyLinearVelocity = Vector3.zero
        end
        vanishState.savedCF = nil
        vanishState.holdCF = nil
        return true
    end

    local function vanishOn()
        if vanishState.on then return false, "Already vanished — use ;unvanish" end
        local char = LP.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return false, "No character" end
        vanishState.savedCF = root.CFrame
        vanishState.on = true
        startVanishFloat(root)
        if vanishState.charConn then vanishState.charConn:Disconnect() end
        vanishState.charConn = LP.CharacterAdded:Connect(function(newChar)
            if not vanishState.on then return end
            task.wait(0.35)
            local r = newChar:FindFirstChild("HumanoidRootPart") or newChar:WaitForChild("HumanoidRootPart", 5)
            if r and vanishState.on then
                startVanishFloat(r)
            end
        end)
        return true
    end

    addCmd({
        name = "vanish", aliases = {}, rank = 3,
        display = "%Pvanish",
        desc = "Admin: teleport high and float frozen in the air (still visible)",
        fn = function()
            local ok, err = vanishOn()
            if ok == false then return false, err or "Already vanished" end
            return true, "Vanished high up — floating. Use ;unvanish to return"
        end,
    })

    addCmd({
        name = "unvanish", aliases = {}, rank = 3,
        display = "%Punvanish",
        desc = "Admin: stop floating and return to where you were",
        fn = function()
            if not vanishState.on then return false, "You are not vanished" end
            vanishOff()
            return true, "Unvanished — back to your old position"
        end,
    })
    -- ===== GLOBAL ANNOUNCEMENT (HeadAdmin+) — teal theme, animated, script-only viewers =====
    local GA_ACCENT = Color3.fromRGB(0, 200, 180)
    local GA_PANEL  = Color3.fromRGB(18, 22, 26)
    local GA_FIELD  = Color3.fromRGB(8, 10, 12)
    local GA_BAR    = Color3.fromRGB(28, 36, 42)
    local GA_TEXT   = Color3.fromRGB(240, 244, 248)
    local GA_MUTED  = Color3.fromRGB(140, 150, 160)
    -- Panel-only announcement (no chat). Shows for the broadcaster.



    -- Script ban / kick: only affects people who run THIS panel (not Roblox server ban)




    addCmd({
        name = "unxray", aliases = {}, rank = 2,
        display = "%Punxray",
        desc = "Turn x-ray off",
        fn = function()
            if not xrayConn then return false, "X-ray is not on" end
            stopXray()
            return true, "X-ray OFF"
        end,
    })

    addCmd({
        name = "xray", aliases = {}, rank = 2,
        display = "%Pxray",
        desc = "Toggle x-ray: see through walls (only for you)",
        fn = function()
            if xrayConn then
                stopXray()
                return true, "X-ray OFF"
            end
            startXray()
            return true, "X-ray ON (run xray again to turn it off)"
        end,
    })

    addCmd({
        name = "to", aliases = { "goto", "teleport", "tp" }, rank = 2,
        display = "%Pto [user/id]",
        desc = "Mod: teleport to a player",
        fn = function(a)
            if not a[1] then return false, "Usage: to / goto / teleport [user/id]" end
            local uid, name = resolveTarget(a[1])
            if not uid then return false, name end
            local plr = Players:GetPlayerByUserId(uid)
            if not plr then return false, ascii(name) .. " is not in this server" end
            local tChar = plr.Character
            local tRoot = tChar and tChar:FindFirstChild("HumanoidRootPart")
            if not tRoot then return false, ascii(name) .. " has no character" end
            local char = LP.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if not root then return false, "You have no character" end
            root.CFrame = tRoot.CFrame * CFrame.new(0, 0, 3)
            return true, "Teleported to " .. ascii(name)
        end,
    })





    local function toggleProtCmd(key, needPremium, needRank)
        return function(a)
            if needPremium and not Shared.premium then
                return false, "Locked Only Premium🔒"
            end
            if needRank and Shared.rank < needRank then
                return false, "Rank too low"
            end
            local on = not (Shared.protections and Shared.protections.states and Shared.protections.states[key])
            if a[1] then
                local s = string.lower(tostring(a[1]))
                if s == "on" or s == "1" or s == "true" then on = true
                elseif s == "off" or s == "0" or s == "false" then on = false end
            end
            if not Shared.setProtection then return false, "Protections not ready" end
            Shared.setProtection(key, on)
            if Shared._protRows then
                for _, r in ipairs(Shared._protRows) do
                    if r.item.key == key then r.setVisual(on) end
                end
            end
            return true, key .. (on and " ON" or " OFF")
        end
    end











    addCmd({
        name = "panel", aliases = {}, rank = 1,
        display = "%Ppanel",
        desc = "Member: open the Admin Panel",
        fn = function()
            if Shared.openPanel then
                Shared.openPanel()
                return true, "Admin Panel opened"
            end
            Shared._wantOpenPanel = true
            return true, "Opening Admin Panel..."
        end,
    })

    addCmd({
        name = "view", aliases = { "spectate" }, rank = 2,
        display = "%Pview [user/id]",
        desc = "Watch a player through their camera",
        fn = function(a)
            if not a[1] then return false, "Usage: view [user/id]" end
            local uid, name = resolveTarget(a[1])
            if not uid then return false, name end
            local plr = Players:GetPlayerByUserId(uid)
            if not plr then return false, ascii(name) .. " is not in this server" end
            if plr == LP then
                Shared.viewStop()
                return true, "Your camera is back on you"
            end
            Shared.viewStart(plr)
            return true, "Viewing " .. ascii(plr.Name) .. "  (unview to stop)"
        end,
    })

    addCmd({
        name = "unview", aliases = { "unspectate" }, rank = 2,
        display = "%Punview [user/id]",
        desc = "Stop watching (the user is optional)",
        fn = function(a)
            local cur = Shared.view.target
            if not cur then return false, "You are not viewing anyone" end
            if a[1] then
                local uid, name = resolveTarget(a[1])
                if not uid then return false, name end
                if uid ~= cur.UserId then return false, "You are not viewing " .. ascii(name) end
            end
            local n = cur.Name
            Shared.viewStop()
            return true, "Stopped viewing " .. ascii(n)
        end,
    })



    addCmd({
        name = "spin", aliases = {}, rank = 2,
        display = "%Pspin [number]",
        desc = "Spin your character (the number is the speed, negative spins the other way)",
        fn = function(a)
            local n = 10
            if a[1] then
                n = num(a[1])
                if not n then return false, "Usage: spin [number]  (example: spin 20)" end
            end
            if not (LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")) then
                return false, "Your character was not found"
            end
            startSpin(n)
            return true, "Spinning at " .. n .. "  (unspin to stop)"
        end,
    })

    addCmd({
        name = "unspin", aliases = {}, rank = 2,
        display = "%Punspin",
        desc = "Stop spinning",
        fn = function()
            if not spinConn then return false, "You are not spinning" end
            stopSpin()
            return true, "Stopped spinning"
        end,
    })

    -- MEMBERS: see who has a rank

    addCmd({
        name = "addgames", aliases = { "addgame" }, rank = 6,
        display = "%Paddgames [id] [text]",
        desc = "Owner only: add a Place ID + text to the Supported Games tab",
        fn = function(a)
            if not a[1] then
                return false, "Usage: addgames [PlaceId] [text]   example: addgames 12345678 BedWars"
            end
            local id = tonumber(a[1])
            if not id then return false, "Place ID must be a number" end
            local textParts = {}
            for i = 2, #a do textParts[#textParts + 1] = a[i] end
            local label = table.concat(textParts, " ")
            if label == "" then label = "Game " .. tostring(id) end
            Shared.supportedGames = Shared.supportedGames or {}
            -- update if same id exists
            local found = false
            for _, g in ipairs(Shared.supportedGames) do
                if g.id == id then
                    g.text = label
                    found = true
                    break
                end
            end
            if not found then
                Shared.supportedGames[#Shared.supportedGames + 1] = { id = id, text = label }
            end
            if Shared.saveSupportedGames then Shared.saveSupportedGames() end
            if Shared.refreshSupportedGamesUI then Shared.refreshSupportedGamesUI() end
            for _, f in ipairs(Shared.supportedGamesListeners or {}) do pcall(f) end
            return true, string.format("Supported Games: ID %d — %s", id, label)
        end,
    })

    addCmd({
        name = "removegames", aliases = { "removegame" }, rank = 6,
        display = "%Premovegames [id]",
        desc = "Owner only: remove a Place ID from Supported Games",
        fn = function(a)
            local id = a[1] and tonumber(a[1])
            if not id then return false, "Usage: removegames [PlaceId]" end
            Shared.supportedGames = Shared.supportedGames or {}
            local removed = false
            for i = #Shared.supportedGames, 1, -1 do
                if Shared.supportedGames[i].id == id then
                    table.remove(Shared.supportedGames, i)
                    removed = true
                end
            end
            if not removed then return false, "No entry with ID " .. tostring(id) end
            if Shared.saveSupportedGames then Shared.saveSupportedGames() end
            if Shared.refreshSupportedGamesUI then Shared.refreshSupportedGamesUI() end
            for _, f in ipairs(Shared.supportedGamesListeners or {}) do pcall(f) end
            return true, "Removed Place ID " .. tostring(id)
        end,
    })

    addCmd({
        name = "ranks", aliases = {}, rank = 1,
        display = "%Pranks",
        desc = "Show who has ranks: (auto) (rank) (temprank) (permrank)",
        fn = function()
            if openRanks then openRanks() end
            return true, "Opened the ranks window"
        end,
    })

    -- Admin/HeadAdmin ban & kick removed — only Owner ;ban ;unban ;kick ;bans (script bans)



    addCmd({
        name = "rank", aliases = {}, rank = 3,
        display = "%Prank [user/id] [rank]",
        desc = "Give a rank until you leave (not saved)  [Premium required]",
        fn = function(a)
            if not Shared.premium then
                return false, "Locked Only Premium🔒  — you need Premium to use rank"
            end
            local role = parseRole(a[2])
            if not a[1] or not role then
                return false, "Usage: rank [user/id] [rank]   ranks: " .. ROLE_HELP
            end
            local uid, name = resolveTarget(a[1])
            if not uid then return false, name end
            local ok, err = checkGrantAllowed(uid, name, role)
            if not ok then return false, err end
            applyGrant(grants.session, uid, name, role)
            syncMyGrants()
            pushRankToTarget(uid, "session", role)
            return true, ascii(name) .. " is now " .. role.label .. " until you leave" .. noteFor(uid)
        end,
    })

    addCmd({
        name = "unranks", aliases = { "unrank" }, rank = 3,
        display = "%Punranks [user/id]",
        desc = "Remove the rank you gave with rank",
        fn = function(a)
            if not a[1] then return false, "Usage: unranks [user/id]" end
            local uid, name = resolveTarget(a[1])
            if not uid then return false, name end
            local ok, err = checkRemoveAllowed(uid, name)
            if not ok then return false, err end
            if not grants.session[tostring(uid)] then
                return false, ascii(name) .. " has no session rank"
            end
            grants.session[tostring(uid)] = nil
            syncMyGrants()
            pushRankToTarget(uid, "remove_session", nil)
            return true, "Removed the session rank from " .. ascii(name)
        end,
    })

    addCmd({
        name = "temprank", aliases = {}, rank = 3,
        display = "%Ptemprank [user/id] [rank] [time]",
        desc = "Give a rank for a time: 500ms 30s 5m 1h (a bare number = seconds)  [Premium required]",
        fn = function(a)
            if not Shared.premium then
                return false, "Locked Only Premium🔒  — you need Premium to use temprank"
            end
            local role = parseRole(a[2])
            local secs = parseDuration(a[3], a[4])
            if not a[1] or not role or not secs then
                return false, "Usage: temprank [user/id] [rank] [time]   example: temprank Bob Mod 5m"
            end
            local uid, name = resolveTarget(a[1])
            if not uid then return false, name end
            local ok, err = checkGrantAllowed(uid, name, role)
            if not ok then return false, err end
            applyGrant(grants.temp, uid, name, role, { expires = os.clock() + secs })
            syncMyGrants()
            task.delay(secs + 0.05, expireTemps)
            pushRankToTarget(uid, "temp", role, { expiresIn = secs })
            return true, ascii(name) .. " is now " .. role.label .. " for " .. fmtDuration(secs)
                .. noteFor(uid)
        end,
    })

    addCmd({
        name = "untemprank", aliases = {}, rank = 3,
        display = "%Puntemprank [user/id]",
        desc = "Remove a temp rank before its time is up",
        fn = function(a)
            if not a[1] then return false, "Usage: untemprank [user/id]" end
            local uid, name = resolveTarget(a[1])
            if not uid then return false, name end
            local ok, err = checkRemoveAllowed(uid, name)
            if not ok then return false, err end
            if not grants.temp[tostring(uid)] then
                return false, ascii(name) .. " has no temp rank"
            end
            grants.temp[tostring(uid)] = nil
            syncMyGrants()
            pushRankToTarget(uid, "remove_temp", nil)
            return true, "Removed the temp rank from " .. ascii(name)
        end,
    })

    -- HEADADMIN (rank 4)
    addCmd({
        name = "permrank", aliases = {}, rank = 4,
        display = "%Ppermrank [user/id] [rank]",
        desc = "Give a rank and save it (loads again next time)  [Premium required]",
        fn = function(a)
            if not Shared.premium then
                return false, "Locked Only Premium🔒  — you need Premium to use permrank"
            end
            local role = parseRole(a[2])
            if not a[1] or not role then
                return false, "Usage: permrank [user/id] [rank]   ranks: " .. ROLE_HELP
            end
            local uid, name = resolveTarget(a[1])
            if not uid then return false, name end
            local ok, err = checkGrantAllowed(uid, name, role)
            if not ok then return false, err end
            applyGrant(grants.perm, uid, name, role)
            syncMyGrants()
            local saved = saveSettings()
            pushRankToTarget(uid, "perm", role)
            if Shared.syncRanksToApi then pcall(Shared.syncRanksToApi) end
            if Shared.pushModApi then
                pcall(Shared.pushModApi, "/rank", {
                    id = uid, rank = role.rank, label = role.label, premium = role.premium and true or false,
                })
            end
            return true, ascii(name) .. " is now " .. role.label
                .. (saved and " (saved)" or "")
                .. noteFor(uid)
        end,
    })

    addCmd({
        name = "unpermrank", aliases = {}, rank = 4,
        display = "%Punpermrank [user/id]",
        desc = "Remove a saved rank",
        fn = function(a)
            if not a[1] then return false, "Usage: unpermrank [user/id]" end
            local uid, name = resolveTarget(a[1])
            if not uid then return false, name end
            local ok, err = checkRemoveAllowed(uid, name)
            if not ok then return false, err end
            if not grants.perm[tostring(uid)] then
                return false, ascii(name) .. " has no saved rank"
            end
            grants.perm[tostring(uid)] = nil
            syncMyGrants()
            saveSettings()
            pushRankToTarget(uid, "remove_perm", nil)
            if Shared.syncRanksToApi then pcall(Shared.syncRanksToApi) end
            if Shared.pushModApi then pcall(Shared.pushModApi, "/unrank", { id = uid }) end
            return true, "Removed the saved rank from " .. ascii(name)
        end,
    })

    -- TOKEN COMMANDS






    -- returns status (true / false / "unknown") and a message
    local function runCommand(raw)
        raw = tostring(raw or "")
        raw = raw:match("^%s*(.-)%s*$") or ""
        local p = state.prefix
        if raw:sub(1, #p) == p then
            raw = raw:sub(#p + 1)
        elseif raw:sub(1, 1) == ";" then
            raw = raw:sub(2)
        end
        local parts = {}
        for w in raw:gmatch("%S+") do parts[#parts + 1] = w end
        if #parts == 0 then return nil, nil end
        local name = table.remove(parts, 1):lower()
        local entry = LOOKUP[name]
        if not entry then
            return "unknown", "Unknown command: " .. ascii(name) .. '  (type "cmds" for the list)'
        end
        if Shared.rank < entry.rank then
            local need = Shared.RANK_NAMES[entry.rank] or "Higher"
            local have = Shared.RANK_NAMES[Shared.rank] or ("Rank " .. tostring(Shared.rank))
            local msg = need .. " only  ·  your rank: " .. have
            if showToast then
                showToast("No rank access", msg, "error")
            end
            return false, msg
        end
        local ok, res, msg = pcall(entry.fn, parts)
        if not ok then return false, "Error: " .. ascii(res) end
        return res, msg
    end

    local function setChat(on, quiet)
        state.chatOn = on
        for _, f in ipairs(toggleUpdaters) do pcall(f, true) end
        if not quiet then
            if logLine then
                logLine(on and ("Chat commands ON - type " .. state.prefix .. "command in chat")
                    or "Chat commands OFF - use the console (cmds still opens the list)", "info")
            end
            showToast("Chat Commands", on and "ON" or "OFF", on and "success" or "info")
        end
    end

    -- ---------- UI helpers ----------
    local function makeToggle(parent, z)
        local tog = Instance.new("TextButton", parent)
        tog.Text = ""
        tog.AutoButtonColor = false
        tog.BorderSizePixel = 0
        tog.Size = UDim2.new(0, 54, 0, 24)
        tog.ZIndex = z
        corner(tog, 99)

        local txt = Instance.new("TextLabel", tog)
        txt.BackgroundTransparency = 1
        txt.Font = Enum.Font.SourceSansBold
        txt.TextSize = 12
        txt.ZIndex = z + 1

        local knob = Instance.new("Frame", tog)
        knob.BackgroundColor3 = Color3.new(1, 1, 1)
        knob.BackgroundTransparency = 0
        knob.BorderSizePixel = 0
        knob.AnchorPoint = Vector2.new(0, 0.5)
        knob.Size = UDim2.new(0, 18, 0, 18)
        knob.ZIndex = z + 1
        corner(knob, 99)

        local function refresh(animate)
            local ti = TweenInfo.new(animate and 0.22 or 0.001,
                Enum.EasingStyle.Back, Enum.EasingDirection.Out)
            TweenService:Create(tog, ti, {
                BackgroundColor3 = state.chatOn and Accent or Color3.fromRGB(30, 30, 30),
            }):Play()
            TweenService:Create(knob, ti, {
                Position = state.chatOn and UDim2.new(1, -21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                BackgroundColor3 = state.chatOn and Color3.fromRGB(30, 30, 30) or Color3.fromRGB(210, 210, 215),
            }):Play()
            txt.Text = state.chatOn and "ON" or "OFF"
            txt.TextColor3 = state.chatOn and Color3.fromRGB(0, 0, 0) or TextMid
            txt.TextXAlignment = state.chatOn and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
            txt.Position = state.chatOn and UDim2.new(0, 9, 0, 0) or UDim2.new(0, 0, 0, 0)
            txt.Size = UDim2.new(1, -9, 1, 0)
        end
        refresh(false)
        table.insert(toggleUpdaters, refresh)

        tog.MouseButton1Click:Connect(function() setChat(not state.chatOn) end)
        return tog
    end

    local function smallBtn(parent, text, w, h, z, primary)
        local base = BLACK
        local b = Instance.new("TextButton", parent)
        b.BackgroundColor3 = base
        b.BackgroundTransparency = 0.6
        b.BorderSizePixel = 0
        b.Size = UDim2.new(0, w, 0, h)
        b.Font = Enum.Font.SourceSansBold
        b.Text = text
        b.TextColor3 = primary and WHITE or TextMid
        b.TextSize = 12
        b.AutoButtonColor = false
        b.ZIndex = z
        corner(b, 8)
        if not primary then stroke(b, StrokeCol, 1, 0.4) end
        local hover = primary and Color3.fromRGB(70, 70, 70) or Color3.fromRGB(20, 20, 20)
        b.MouseEnter:Connect(function()
            TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = hover }):Play()
        end)
        b.MouseLeave:Connect(function()
            TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = base }):Play()
        end)
        return b
    end

    local function inputBox(parent, placeholder, z)
        local box = Instance.new("Frame", parent)
        box.BackgroundColor3 = Panel
        box.BackgroundTransparency = 0.6
        box.BorderSizePixel = 0
        box.ZIndex = z
        corner(box, 10)
        stroke(box, StrokeCol, 1, 0.3)
        local tb = Instance.new("TextBox", box)
        tb.BackgroundTransparency = 1
        tb.Position = UDim2.new(0, 12, 0, 0)
        tb.Size = UDim2.new(1, -20, 1, 0)
        tb.Font = Enum.Font.Code
        tb.PlaceholderText = placeholder
        tb.PlaceholderColor3 = TextLo
        tb.Text = ""
        tb.TextColor3 = TextHi
        tb.TextSize = 14
        tb.TextXAlignment = Enum.TextXAlignment.Left
        tb.ClearTextOnFocus = false
        tb.ZIndex = z + 1
        tb.Focused:Connect(function()
            TweenService:Create(box, TweenInfo.new(0.15),
                { BackgroundColor3 = Color3.fromRGB(18, 18, 18) }):Play()
        end)
        tb.FocusLost:Connect(function()
            TweenService:Create(box, TweenInfo.new(0.15), { BackgroundColor3 = Panel }):Play()
        end)
        return box, tb
    end

    -- ---------- commands tab (console) ----------
    local Page = Instance.new("Frame", Content)
    Page.BackgroundTransparency = 1
    Page.Size = UDim2.new(1, 0, 1, 0)
    Page.Visible = false
    Page.ZIndex = 3

    local T = lbl(Page, "COMMANDS", 15, TextHi)
    T.Position = UDim2.new(0, 2, 0, 2)
    T.Size = UDim2.new(1, -216, 0, 20)

    local S = lbl(Page, "", 10, TextMid, Enum.Font.SourceSans)
    S.Position = UDim2.new(0, 2, 0, 22)
    S.Size = UDim2.new(1, -216, 0, 14)
    local function updateSub()
        S.Text = 'Prefix: "' .. state.prefix .. '"  |  type cmds for the list'
    end
    updateSub()
    table.insert(prefixListeners, updateSub)

    local Tog = makeToggle(Page, 5)
    Tog.AnchorPoint = Vector2.new(1, 0)
    Tog.Position = UDim2.new(1, -6, 0, 6)

    local TogLbl = lbl(Page, "Chat Commands", 10, TextMid, Enum.Font.SourceSansBold, Enum.TextXAlignment.Right)
    TogLbl.AnchorPoint = Vector2.new(1, 0)
    TogLbl.Position = UDim2.new(1, -66, 0, 8)
    TogLbl.Size = UDim2.new(0, 88, 0, 20)
    TogLbl.ZIndex = 5

    local ListBtn = smallBtn(Page, "List", 50, 24, 5, false)
    ListBtn.AnchorPoint = Vector2.new(1, 0)
    ListBtn.Position = UDim2.new(1, -160, 0, 6)

    local Console = Instance.new("ScrollingFrame", Page)
    Console.BackgroundColor3 = BLACK
    Console.BackgroundTransparency = 0.5
    Console.BorderSizePixel = 0
    Console.Position = UDim2.new(0, 2, 0, 42)
    Console.Size = UDim2.new(1, -6, 1, -84)
    Console.CanvasSize = UDim2.new(0, 0, 0, 0)
    Console.AutomaticCanvasSize = Enum.AutomaticSize.Y
    Console.ScrollBarThickness = 3
    Console.ScrollBarImageColor3 = Accent
    Console.ZIndex = 4
    corner(Console, 10)
    stroke(Console, StrokeCol, 1, 0.3)

    local cLayout = Instance.new("UIListLayout", Console)
    cLayout.Padding = UDim.new(0, 2)
    cLayout.SortOrder = Enum.SortOrder.LayoutOrder
    local cPad = Instance.new("UIPadding", Console)
    cPad.PaddingTop = UDim.new(0, 8)
    cPad.PaddingBottom = UDim.new(0, 8)
    cPad.PaddingLeft = UDim.new(0, 10)
    cPad.PaddingRight = UDim.new(0, 10)

    local lines, lineOrder = {}, 0
    local KIND_COLOR = { input = Accent, ok = OkColor, err = Red, info = TextMid, out = TextHi }

    logLine = function(text, kind)
        lineOrder += 1
        local l = Instance.new("TextLabel", Console)
        l.BackgroundTransparency = 1
        l.Size = UDim2.new(1, 0, 0, 0)
        l.AutomaticSize = Enum.AutomaticSize.Y
        l.Font = Enum.Font.Code
        l.TextSize = 13
        l.TextColor3 = KIND_COLOR[kind or "out"] or TextHi
        l.TextWrapped = true
        l.RichText = false
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextYAlignment = Enum.TextYAlignment.Top
        l.Text = ascii(text)
        l.LayoutOrder = lineOrder
        l.ZIndex = 5
        l.TextTransparency = 1
        TweenService:Create(l, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()

        table.insert(lines, l)
        while #lines > 200 do
            local old = table.remove(lines, 1)
            if old then old:Destroy() end
        end

        task.defer(function()
            task.wait()
            pcall(function()
                Console.CanvasPosition = Vector2.new(0,
                    math.max(0, Console.AbsoluteCanvasSize.Y - Console.AbsoluteWindowSize.Y))
            end)
        end)
    end

    local InBox, CInput = inputBox(Page, "Type a command, e.g. walkspeed 50", 5)
    InBox.AnchorPoint = Vector2.new(0, 1)
    InBox.Position = UDim2.new(0, 2, 1, -2)
    InBox.Size = UDim2.new(1, -142, 0, 32)

    local RunBtn = smallBtn(Page, "Run", 64, 32, 5, true)
    RunBtn.AnchorPoint = Vector2.new(1, 1)
    RunBtn.Position = UDim2.new(1, -72, 1, -2)
    RunBtn.TextSize = 14

    local ClearBtn = smallBtn(Page, "Clear", 62, 32, 5, false)
    ClearBtn.AnchorPoint = Vector2.new(1, 1)
    ClearBtn.Position = UDim2.new(1, -6, 1, -2)

    local history, histIdx = {}, 1

    local function submit(text)
        text = tostring(text or ""):match("^%s*(.-)%s*$") or ""
        if text == "" then return end
        logLine("> " .. text, "input")
        table.insert(history, text)
        while #history > 40 do table.remove(history, 1) end
        histIdx = #history + 1
        local status, msg = runCommand(text)
        if msg then logLine(msg, status == true and "ok" or "err") end
    end

    RunBtn.MouseButton1Click:Connect(function()
        local t = CInput.Text
        CInput.Text = ""
        submit(t)
    end)
    CInput.FocusLost:Connect(function(enter)
        if enter then
            local t = CInput.Text
            CInput.Text = ""
            submit(t)
        end
    end)
    ClearBtn.MouseButton1Click:Connect(function()
        for _, l in ipairs(lines) do l:Destroy() end
        lines = {}
    end)

    -- Up / Down arrows walk through earlier commands (keyboard)
    conns[#conns + 1] = UserInputService.InputBegan:Connect(function(inp)
        if not CInput:IsFocused() then return end
        if inp.KeyCode == Enum.KeyCode.Up and #history > 0 then
            histIdx = math.max(1, histIdx - 1)
            CInput.Text = history[histIdx] or ""
        elseif inp.KeyCode == Enum.KeyCode.Down and #history > 0 then
            histIdx = math.min(#history + 1, histIdx + 1)
            CInput.Text = history[histIdx] or ""
        end
    end)

    -- ---------- commands window (opened by ;cmds / ;commands) ----------
    local WIN_W, WIN_H = 380, 330

    -- the command list is a page inside the Admin Panel (like Info)
    local Win2 = make("Frame", {
        Name = "CommandListPage",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 0, 0, 21),
        Size = UDim2.new(1, 0, 0, 260),
        Visible = false,
        ZIndex = 7,
    }, win)
    subPages.cmdlist = Win2
    local listTitle = lbl(Win2, "Commands", 18, TextHi)
    listTitle.Position = UDim2.new(0, 8, 0, 2)
    listTitle.Size = UDim2.new(1, -16, 0, 22)
    listTitle.ZIndex = 8

    local Body = Instance.new("Frame", Win2)
    Body.BackgroundTransparency = 1
    Body.Position = UDim2.new(0, 0, 0, 26)
    Body.Size = UDim2.new(1, 0, 1, -26)
    Body.ZIndex = 41

    local List = Instance.new("ScrollingFrame", Body)
    List.BackgroundTransparency = 1
    List.BorderSizePixel = 0
    List.Position = UDim2.new(0, 10, 0, 8)
    List.Size = UDim2.new(1, -20, 1, -108)
    List.CanvasSize = UDim2.new(0, 0, 0, 0)
    List.AutomaticCanvasSize = Enum.AutomaticSize.Y
    List.ScrollBarThickness = 3
    List.ScrollBarImageColor3 = Accent
    List.ScrollingEnabled = true
    List.ScrollingDirection = Enum.ScrollingDirection.Y
    List.ZIndex = 42
    local lLayout = Instance.new("UIListLayout", List)
    lLayout.Padding = UDim.new(0, 4)
    lLayout.SortOrder = Enum.SortOrder.LayoutOrder
    local lPad = Instance.new("UIPadding", List)
    lPad.PaddingRight = UDim.new(0, 8)
    lPad.PaddingLeft = UDim.new(0, 4)
    lPad.PaddingTop = UDim.new(0, 2)
    lPad.PaddingBottom = UDim.new(0, 6)

    local Bottom = Instance.new("Frame", Body)
    Bottom.BackgroundTransparency = 1
    Bottom.Position = UDim2.new(0, 0, 1, -96)
    Bottom.Size = UDim2.new(1, 0, 0, 96)
    Bottom.ZIndex = 42

    local WBox, WInput = inputBox(Bottom, "Run Command...", 43)
    WBox.Position = UDim2.new(0, 10, 0, 0)
    WBox.Size = UDim2.new(1, -150, 0, 30)

    local WRun = smallBtn(Bottom, "Run Command", 128, 30, 43, true)
    WRun.AnchorPoint = Vector2.new(1, 0)
    WRun.Position = UDim2.new(1, -10, 0, 0)

    local WStatus = lbl(Bottom, "", 10, TextMid, Enum.Font.SourceSans)
    WStatus.Position = UDim2.new(0, 12, 0, 36)
    WStatus.Size = UDim2.new(1, -24, 0, 16)
    WStatus.ZIndex = 43

    local WTogLbl = lbl(Bottom, "Chat Commands", 11, TextHi, Enum.Font.SourceSansBold)
    WTogLbl.Position = UDim2.new(0, 12, 0, 58)
    WTogLbl.Size = UDim2.new(0, 130, 0, 28)
    WTogLbl.ZIndex = 43

    local WTog = makeToggle(Bottom, 43)
    WTog.AnchorPoint = Vector2.new(1, 0)
    WTog.Position = UDim2.new(1, -10, 0, 60)

    local WHint = lbl(Bottom, "cmds always works", 9, TextLo, Enum.Font.SourceSans, Enum.TextXAlignment.Right)
    WHint.AnchorPoint = Vector2.new(1, 0)
    WHint.Position = UDim2.new(1, -72, 0, 58)
    WHint.Size = UDim2.new(0, 110, 0, 28)
    WHint.ZIndex = 43

    local function fillPrefix(s)
        return (s:gsub("%%P", function() return state.prefix end))
    end

    local function renderList()
        for _, c in ipairs(List:GetChildren()) do
            if c:IsA("GuiObject") then c:Destroy() end
        end
        List.CanvasPosition = Vector2.new(0, 0)

        local order, pops = 0, 0
        local function nextOrder()
            order += 1
            return order
        end
        -- each item enters a little after the one before it
        local function nextDelay()
            pops += 1
            return 0.05 + math.min(pops * 0.05, 0.7)
        end

        local function header(text)
            local h = lbl(List, "------" .. text .. "------", 11, Accent, Enum.Font.Code,
                Enum.TextXAlignment.Center)
            h.LayoutOrder = nextOrder()
            h.Size = UDim2.new(1, 0, 0, 26)
            h.ZIndex = 43
            h.TextTransparency = 1
            local d = nextDelay()
            task.delay(d, function()
                if h.Parent then
                    TweenService:Create(h, TweenInfo.new(0.35), { TextTransparency = 0 }):Play()
                end
            end)
        end

        -- "Soon" fades in, then slowly breathes
        local function soon()
            local s = lbl(List, "Soon", 11, TextLo, Enum.Font.SourceSans, Enum.TextXAlignment.Center)
            s.LayoutOrder = nextOrder()
            s.Size = UDim2.new(1, 0, 0, 22)
            s.ZIndex = 43
            s.TextTransparency = 1
            local d = nextDelay()
            task.delay(d, function()
                if not s.Parent then return end
                TweenService:Create(s, TweenInfo.new(0.35), { TextTransparency = 0.2 }):Play()
                task.wait(0.4)
                if s.Parent then
                    TweenService:Create(s,
                        TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
                        { TextTransparency = 0.65 }):Play()
                end
            end)
        end

        local function cmdRow(def)
            local locked = Shared.rank < def.rank
            local row = Instance.new("TextButton", List)
            row.LayoutOrder = nextOrder()
            row.BackgroundColor3 = Panel
            row.BackgroundTransparency = 0.6
            row.BorderSizePixel = 0
            row.Size = UDim2.new(1, 0, 0, 44)
            row.Text = ""
            row.AutoButtonColor = false
            row.ZIndex = 43
            corner(row, 10)
            local rowStroke = stroke(row, StrokeCol, 1, 0.4)

            local bar = Instance.new("Frame", row)
            bar.BackgroundColor3 = Accent
            bar.BackgroundTransparency = 0.1
            bar.BorderSizePixel = 0
            bar.AnchorPoint = Vector2.new(0, 0.5)
            bar.Position = UDim2.new(0, 0, 0.5, 0)
            bar.Size = UDim2.new(0, 3, 0, 0)
            bar.ZIndex = 44
            corner(bar, 3)

            local u = lbl(row, fillPrefix(def.display), 11, locked and TextLo or Accent, Enum.Font.Code)
            u.Position = UDim2.new(0, 14, 0, 7)
            u.Size = UDim2.new(1, -96, 0, 16)
            u.ZIndex = 44

            local d = lbl(row, def.desc, 10, TextMid, Enum.Font.SourceSans)
            d.Position = UDim2.new(0, 14, 0, 26)
            d.Size = UDim2.new(1, -28, 0, 26)
            d.TextWrapped = true
            d.TextTruncate = Enum.TextTruncate.None
            d.TextYAlignment = Enum.TextYAlignment.Top
            d.ZIndex = 44

            local RANK_COLORS = {
                OkColor, Color3.fromRGB(255, 200, 70), Color3.fromRGB(255, 150, 60),
                Color3.fromRGB(255, 120, 190), Color3.fromRGB(190, 140, 255), Color3.fromRGB(120, 220, 255),
            }
            local chipText = string.upper(Shared.RANK_NAMES[def.rank] or "?")
            local chipColor = RANK_COLORS[def.rank] or TextMid
            if locked then
                chipText, chipColor = "LOCKED", Red
            end
            local chip = lbl(row, chipText, 8, chipColor, Enum.Font.SourceSansBold, Enum.TextXAlignment.Right)
            chip.AnchorPoint = Vector2.new(1, 0)
            chip.Position = UDim2.new(1, -12, 0, 8)
            chip.Size = UDim2.new(0, 60, 0, 14)
            chip.ZIndex = 44

            -- entrance: fade + pop
            local sc = Instance.new("UIScale", row)
            sc.Scale = 0.9
            row.BackgroundTransparency = 1
            rowStroke.Transparency = 1
            local labels = { u, d, chip }
            for _, l in ipairs(labels) do l.TextTransparency = 1 end
            task.delay(nextDelay(), function()
                if not row.Parent then return end
                TweenService:Create(sc,
                    TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                    { Scale = 1 }):Play()
                TweenService:Create(row, TweenInfo.new(0.3), { BackgroundTransparency = 0.6 }):Play()
                TweenService:Create(rowStroke, TweenInfo.new(0.3), { Transparency = 0.4 }):Play()
                for _, l in ipairs(labels) do
                    TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
                end
            end)

            -- hover: row lights up and the accent bar grows
            row.MouseEnter:Connect(function()
                TweenService:Create(row, TweenInfo.new(0.15),
                    { BackgroundColor3 = Color3.fromRGB(20, 20, 20) }):Play()
                TweenService:Create(bar, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
                    { Size = UDim2.new(0, 3, 1, -18) }):Play()
            end)
            row.MouseLeave:Connect(function()
                TweenService:Create(row, TweenInfo.new(0.15), { BackgroundColor3 = Panel }):Play()
                TweenService:Create(bar, TweenInfo.new(0.15), { Size = UDim2.new(0, 3, 0, 0) }):Play()
            end)

            -- tap: fill the Run Command box, with a quick flash
            row.MouseButton1Click:Connect(function()
                WInput.Text = def.name .. " "
                WStatus.Text = "Filled: " .. def.name .. "  (add a value, then Run Command)"
                WStatus.TextColor3 = Accent
                TweenService:Create(row, TweenInfo.new(0.08),
                    { BackgroundColor3 = Color3.fromRGB(55, 55, 55) }):Play()
                task.delay(0.12, function()
                    if row.Parent then
                        TweenService:Create(row, TweenInfo.new(0.25),
                            { BackgroundColor3 = Panel }):Play()
                    end
                end)
            end)
        end

        header("members")
        for _, def in ipairs(COMMANDS) do
            if def.rank == 1 then cmdRow(def) end
        end
        header("mods")
        for _, def in ipairs(COMMANDS) do
            if def.rank == 2 then cmdRow(def) end
        end
        for i = 3, #Shared.RANK_NAMES do
            header(Shared.RANK_NAMES[i])
            local any = false
            for _, def in ipairs(COMMANDS) do
                if def.rank == i then
                    cmdRow(def)
                    any = true
                end
            end
            if not any then soon() end
        end
    end

    -- same list, printed in the console (used by cmds)
    printList = function()
        logLine("------members------", "info")
        for _, def in ipairs(COMMANDS) do
            if def.rank == 1 then logLine(fillPrefix(def.display) .. "  -  " .. def.desc, "out") end
        end
        logLine("------mods------", "info")
        for _, def in ipairs(COMMANDS) do
            if def.rank == 2 then logLine(fillPrefix(def.display) .. "  -  " .. def.desc, "out") end
        end
        for i = 3, #Shared.RANK_NAMES do
            logLine("------" .. Shared.RANK_NAMES[i] .. "------", "info")
            local any = false
            for _, def in ipairs(COMMANDS) do
                if def.rank == i then
                    logLine(fillPrefix(def.display) .. "  -  " .. def.desc, "out")
                    any = true
                end
            end
            if not any then logLine("Soon", "info") end
        end
    end
    table.insert(prefixListeners, renderList)

    openWindow = function()
        renderList()
        WStatus.Text = "Your rank: " .. rankName()
        WStatus.TextColor3 = TextMid
        openSubPage("cmdlist", "commands")
    end
    ListBtn.MouseButton1Click:Connect(function() openWindow() end)

    local function runFromWindow()
        local text = tostring(WInput.Text or ""):match("^%s*(.-)%s*$") or ""
        WInput.Text = ""
        if text == "" then return end
        logLine("> " .. text, "input")
        local status, msg = runCommand(text)
        if msg then
            logLine(msg, status == true and "ok" or "err")
            WStatus.Text = ascii(msg)
            WStatus.TextColor3 = (status == true) and OkColor or Red
        end
    end
    WRun.MouseButton1Click:Connect(runFromWindow)
    WInput.FocusLost:Connect(function(enter)
        if enter then runFromWindow() end
    end)

    -- ---------- ranks window (opened by ;ranks) ----------
    -- a "window" is now a page inside the Admin Panel (like Info)
    local function makeWindow(title)
        local page = make("Frame", {
            Name = title .. "Page",
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.new(0, 0, 0, 21),
            Size = UDim2.new(1, 0, 0, 260),
            Visible = false,
            ZIndex = 7,
        }, win)
        local key = "win_" .. title
        subPages[key] = page
        local heading = lbl(page, title, 18, TextHi)
        heading.Position = UDim2.new(0, 8, 0, 2)
        heading.Size = UDim2.new(1, -16, 0, 22)
        heading.ZIndex = 8
        local body = make("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, 26),
            Size = UDim2.new(1, 0, 1, -26),
            ZIndex = 8,
        }, page)
        local W = { frame = page, body = body }
        function W.open() openSubPage(key, "commands") end
        function W.close() if mode == key then goBack() end end
        function W.isOpen() return page.Visible end
        return W
    end

    local RW = makeWindow("Ranks", 360, 340, 24, 12)
    Shared.makeWindow = makeWindow

    local RList = Instance.new("ScrollingFrame", RW.body)
    RList.BackgroundTransparency = 1
    RList.BorderSizePixel = 0
    RList.Position = UDim2.new(0, 10, 0, 8)
    RList.Size = UDim2.new(1, -20, 1, -16)
    RList.CanvasSize = UDim2.new(0, 0, 0, 0)
    RList.AutomaticCanvasSize = Enum.AutomaticSize.Y
    RList.ScrollBarThickness = 3
    RList.ScrollBarImageColor3 = Accent
    RList.ScrollingDirection = Enum.ScrollingDirection.Y
    RList.ZIndex = 42
    local rLayout = Instance.new("UIListLayout", RList)
    rLayout.Padding = UDim.new(0, 6)
    rLayout.SortOrder = Enum.SortOrder.LayoutOrder
    local rPad = Instance.new("UIPadding", RList)
    rPad.PaddingRight = UDim.new(0, 8)
    rPad.PaddingLeft = UDim.new(0, 4)
    rPad.PaddingTop = UDim.new(0, 2)
    rPad.PaddingBottom = UDim.new(0, 8)

    local nameCache = {}
    local rankTimers = {}
    local TAG_TEXT = { auto = "(auto)", rank = "(rank)", permrank = "(permrank)", temprank = "(temprank)" }
    local TAG_NOTE = {
        auto = "automatic", rank = "until you leave", permrank = "saved", temprank = "",
    }
    local TAG_COLOR = {
        auto = OkColor, rank = Accent,
        permrank = Color3.fromRGB(255, 200, 70), temprank = Color3.fromRGB(255, 150, 60),
    }
    local TAG_ORDER = { auto = 1, permrank = 2, rank = 3, temprank = 4 }

    local function collectRanks()
        local entries = {}
        local function add(uid, name, rank, premium, tag, expires)
            entries[#entries + 1] = {
                uid = uid, name = name, rank = rank, premium = premium, tag = tag, expires = expires,
            }
        end
        -- (auto): the rank you get from DEFAULT_RANK / RANK_IDS at the top of the script
        add(LP.UserId, LP.Name, Shared.baseRank, Shared.basePremium, "auto")
        for rk, rankLabel in ipairs(Shared.RANK_NAMES) do
            local list = Shared.RANK_IDS[rankLabel]
            if list then
                for _, id in ipairs(list) do
                    if id ~= LP.UserId then add(id, nil, rk, false, "auto") end
                end
            end
        end
        for _, id in ipairs(Shared.PREMIUM_IDS) do
            if id ~= LP.UserId then add(id, nil, nil, true, "auto") end
        end
        for key, g in pairs(grants.session) do add(tonumber(key), g.name, g.rank, g.premium, "rank") end
        for key, g in pairs(grants.perm) do add(tonumber(key), g.name, g.rank, g.premium, "permrank") end
        for key, g in pairs(grants.temp) do add(tonumber(key), g.name, g.rank, g.premium, "temprank", g.expires) end
        return entries
    end

    local function renderRanks()
        for _, c in ipairs(RList:GetChildren()) do
            if c:IsA("GuiObject") then c:Destroy() end
        end
        rankTimers = {}

        local order, pops = 0, 0
        local function nextOrder()
            order += 1
            return order
        end

        local function header(text)
            local h = lbl(RList, "------" .. text .. "------", 11, Accent, Enum.Font.Code,
                Enum.TextXAlignment.Center)
            h.LayoutOrder = nextOrder()
            h.Size = UDim2.new(1, 0, 0, 24)
            h.ZIndex = 43
        end

        local function addRow(e)
            pops += 1
            local idText = string.format("%d", e.uid or 0)
            local row = Instance.new("Frame", RList)
            row.LayoutOrder = nextOrder()
            row.BackgroundColor3 = Panel
            row.BackgroundTransparency = 0.6
            row.BorderSizePixel = 0
            row.Size = UDim2.new(1, 0, 0, 54)
            row.ZIndex = 43
            corner(row, 10)
            stroke(row, StrokeCol, 1, 0.4)

            local sc = Instance.new("UIScale", row)
            sc.Scale = 0.92
            task.delay(math.min(pops * 0.05, 0.5), function()
                if sc.Parent then
                    TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                        { Scale = 1 }):Play()
                end
            end)

            -- the player's face
            local av = Instance.new("ImageLabel", row)
            av.BackgroundColor3 = BLACK
            av.BackgroundTransparency = 0.6
            av.BorderSizePixel = 0
            av.Position = UDim2.new(0, 10, 0.5, -20)
            av.Size = UDim2.new(0, 40, 0, 40)
            av.Image = "rbxthumb://type=AvatarHeadShot&id=" .. idText .. "&w=150&h=150"
            av.ZIndex = 44
            corner(av, 0).CornerRadius = UDim.new(0.5, 0)
            stroke(av, TAG_COLOR[e.tag], 1.5, 0.2)

            local pl = Players:GetPlayerByUserId(e.uid or 0)
            local name = e.name or (pl and pl.Name) or nameCache[e.uid]
            local nameL = lbl(row, ascii(name or ("ID " .. idText)), 12, TextHi)
            nameL.Position = UDim2.new(0, 60, 0, 9)
            nameL.Size = UDim2.new(1, -170, 0, 16)
            nameL.ZIndex = 44
            if not name then
                task.spawn(function()
                    local ok, n = pcall(function() return Players:GetNameFromUserIdAsync(e.uid) end)
                    if ok and n then
                        nameCache[e.uid] = n
                        if nameL.Parent then nameL.Text = ascii(n) end
                    end
                end)
            end

            local parts = {}
            if e.rank then parts[#parts + 1] = Shared.RANK_NAMES[e.rank] end
            if e.premium then parts[#parts + 1] = "Premium" end
            local subL = lbl(row, table.concat(parts, "  |  "), 10, TextMid, Enum.Font.SourceSans)
            subL.Position = UDim2.new(0, 60, 0, 29)
            subL.Size = UDim2.new(1, -170, 0, 14)
            subL.ZIndex = 44

            local tagL = lbl(row, TAG_TEXT[e.tag], 10, TAG_COLOR[e.tag], Enum.Font.SourceSansBold,
                Enum.TextXAlignment.Right)
            tagL.AnchorPoint = Vector2.new(1, 0)
            tagL.Position = UDim2.new(1, -12, 0, 10)
            tagL.Size = UDim2.new(0, 100, 0, 14)
            tagL.ZIndex = 44

            local noteL = lbl(row, TAG_NOTE[e.tag], 9, TextLo, Enum.Font.SourceSans, Enum.TextXAlignment.Right)
            noteL.AnchorPoint = Vector2.new(1, 0)
            noteL.Position = UDim2.new(1, -12, 0, 29)
            noteL.Size = UDim2.new(0, 100, 0, 14)
            noteL.ZIndex = 44
            if e.expires then
                rankTimers[#rankTimers + 1] = { label = noteL, expires = e.expires }
                noteL.Text = fmtDuration(math.max(0, e.expires - os.clock())) .. " left"
            end
        end

        local groups = {}
        for _, e in ipairs(collectRanks()) do
            local key = e.rank or 0
            groups[key] = groups[key] or {}
            table.insert(groups[key], e)
        end
        for key = #Shared.RANK_NAMES, 0, -1 do
            local list = groups[key]
            if list then
                table.sort(list, function(a, b)
                    if a.tag ~= b.tag then return TAG_ORDER[a.tag] < TAG_ORDER[b.tag] end
                    return tostring(a.name or a.uid) < tostring(b.name or b.uid)
                end)
                header(key == 0 and "Premium" or Shared.RANK_NAMES[key])
                for _, e in ipairs(list) do addRow(e) end
            end
        end
    end

    refreshRanks = function()
        if RW.isOpen() then renderRanks() end
    end

    updateRankTimers = function()
        if not RW.isOpen() then return end
        local now = os.clock()
        for _, t in ipairs(rankTimers) do
            if t.label.Parent then
                t.label.Text = fmtDuration(math.max(0, t.expires - now)) .. " left"
            end
        end
    end

    openRanks = function()
        renderRanks()
        RW.open()
    end

    -- ---------- chat commands ----------
    local lastMsg, lastAt = "", 0
    local function handleChat(msg)
        if type(msg) ~= "string" then return end
        local p = state.prefix
        if msg:sub(1, #p) ~= p then return end
        if msg == lastMsg and os.clock() - lastAt < 0.6 then return end   -- both chat systems fired
        local body = msg:sub(#p + 1)
        local name = (body:match("^%s*(%S+)") or ""):lower()
        local entry = LOOKUP[name]
        if not entry then return end                    -- normal chat, ignore quietly
        if not state.chatOn and entry.name ~= "cmds" then return end
        lastMsg, lastAt = msg, os.clock()
        logLine("[chat] " .. msg, "input")
        local status, out = runCommand(msg)
        if out then
            logLine(out, status == true and "ok" or "err")
            showToast("Command", ascii(out), status == true and "success" or "error")
        end
    end

    conns[#conns + 1] = LP.Chatted:Connect(handleChat)
    pcall(function()
        local TextChatService = game:GetService("TextChatService")
        conns[#conns + 1] = TextChatService.MessageReceived:Connect(function(message)
            local src = message.TextSource
            if src and src.UserId == LP.UserId then handleChat(message.Text) end
        end)
    end)

    -- keep walk speed / jump power after respawning
    conns[#conns + 1] = LP.CharacterAdded:Connect(function(ch)
        local h = ch:WaitForChild("Humanoid", 10)
        if not h then return end
        task.wait(0.3)
        if state.ws then h.WalkSpeed = state.ws end
        if state.jp then
            h.UseJumpPower = true
            h.JumpPower = state.jp
        end
    end)

    conns[#conns + 1] = gui.Destroying:Connect(function()
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        stopNoclip()
        stopXray()
        stopSpin()
        Shared.viewStop()
        stopAntiAfk()
        vanishOff()
    end)

    -- ---------- startup ----------
    if loadSettings() then
        updateSub()
        for _, f in ipairs(prefixListeners) do pcall(f) end
    end
    syncMyGrants()      -- saved ranks that belong to you apply right away

    task.spawn(function()
        while gui.Parent do
            task.wait(1)
            expireTemps()
            if updateRankTimers then updateRankTimers() end
        end
    end)
    logLine("Brookhaven Panel console  -  rank: " .. rankName(), "info")
    logLine('Type a command like "walkspeed 50", or "cmds" for the full list.', "info")
    logLine("Chat commands use the prefix " .. state.prefix
        .. " (other players can see chat messages). Console commands stay private.", "info")
    if state.autosave then logLine("Loaded your saved prefix.", "ok") end
    do
        local savedCount = 0
        for _ in pairs(grants.perm) do savedCount += 1 end
        if savedCount > 0 then logLine("Loaded " .. savedCount .. " saved rank(s).", "ok") end
    end

    Shared.makeLock(Page, "Mods only", "Ask a Mod or higher to unlock this tab.",
        function() return Shared.rank < 2 end)

    return Page
end)()
end)
if not okCmd then
    warn("KCore Commands tab error:", errCmd)
    CommandsPage = make("Frame", {
        Name = "CommandsFailed",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        Visible = false,
        ZIndex = 3,
    }, Content)
    local failLbl = lbl(CommandsPage, "Commands tab failed to load: " .. tostring(errCmd):sub(1, 180), 14, Red)
    failLbl.Position = UDim2.new(0, 10, 0, 10)
    failLbl.Size = UDim2.new(1, -20, 0, 80)
    failLbl.TextWrapped = true
    failLbl.TextTruncate = Enum.TextTruncate.None
    failLbl.TextYAlignment = Enum.TextYAlignment.Top
end


---------------------------------------------------------------------
-- Visual + Ai Assistant tabs, Support Games + Credits pages
---------------------------------------------------------------------
Shared.supportedGamesListeners = {}
Shared.tokens = 0
Shared.tokenListeners = {}
Shared.spendTokens = function() return true, 0 end -- no token system: the AI is unlimited here
Shared.playTokenEmptyAnim = function() end

local function failedPage(name, err)
    warn("KCore " .. name .. " page error:", err)
    local page = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Visible = false, ZIndex = 3 }, Content)
    local text = lbl(page, name .. " failed to load: " .. tostring(err):sub(1, 180), 14, Red)
    text.Position = UDim2.new(0, 10, 0, 10)
    text.Size = UDim2.new(1, -20, 0, 80)
    text.TextWrapped = true
    text.TextTruncate = Enum.TextTruncate.None
    return page
end

local SupportedGamesPage
do
    local okPage, errPage = pcall(function()
-- ===================== SUPPORTED GAMES =====================
do
    local SUP_FILE = "AdminPanel_supported_games.json"
    Shared.supportedGames = Shared.supportedGames or {}

    local function saveSupported()
        if writefile then
            pcall(function()
                writefile(SUP_FILE, HttpService:JSONEncode({ games = Shared.supportedGames }))
            end)
        end
    end

    local function loadSupported()
        Shared.supportedGames = {}
        if readfile and isfile then
            pcall(function()
                if isfile(SUP_FILE) then
                    local data = HttpService:JSONDecode(readfile(SUP_FILE))
                    if type(data) == "table" and type(data.games) == "table" then
                        for _, g in ipairs(data.games) do
                            if type(g) == "table" and tonumber(g.id) then
                                Shared.supportedGames[#Shared.supportedGames + 1] = {
                                    id = tonumber(g.id),
                                    text = tostring(g.text or g.name or ""),
                                }
                            end
                        end
                    end
                end
            end)
        end
    end
    loadSupported()
    Shared.saveSupportedGames = saveSupported
    Shared.loadSupportedGames = loadSupported

    SupportedGamesPage = Instance.new("ScrollingFrame", Content)
    SupportedGamesPage.Name = "SupportedGamesPage"
    SupportedGamesPage.BackgroundTransparency = 1
    SupportedGamesPage.BorderSizePixel = 0
    SupportedGamesPage.Size = UDim2.new(1, 0, 1, 0)
    SupportedGamesPage.CanvasSize = UDim2.new(0, 0, 0, 0)
    SupportedGamesPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
    SupportedGamesPage.ScrollBarThickness = 3
    SupportedGamesPage.ScrollBarImageColor3 = Accent
    SupportedGamesPage.Visible = false
    SupportedGamesPage.ZIndex = 3

    local lay = Instance.new("UIListLayout", SupportedGamesPage)
    lay.Padding = UDim.new(0, 8)
    lay.SortOrder = Enum.SortOrder.LayoutOrder
    local pad = Instance.new("UIPadding", SupportedGamesPage)
    pad.PaddingTop = UDim.new(0, 8)
    pad.PaddingBottom = UDim.new(0, 12)
    pad.PaddingLeft = UDim.new(0, 4)
    pad.PaddingRight = UDim.new(0, 4)

    local title = lbl(SupportedGamesPage, "SUPPORT GAMES", 14, TextHi)
    title.LayoutOrder = 1
    title.Size = UDim2.new(1, 0, 0, 20)


    local listHost = Instance.new("Frame", SupportedGamesPage)
    listHost.LayoutOrder = 3
    listHost.BackgroundTransparency = 1
    listHost.Size = UDim2.new(1, 0, 0, 0)
    listHost.AutomaticSize = Enum.AutomaticSize.Y
    listHost.ZIndex = 4
    local listLay = Instance.new("UIListLayout", listHost)
    listLay.Padding = UDim.new(0, 6)
    listLay.SortOrder = Enum.SortOrder.LayoutOrder

    local emptyLbl = lbl(listHost, "No games yet.", 11, TextLo, Enum.Font.SourceSans)
    emptyLbl.LayoutOrder = 0
    emptyLbl.Size = UDim2.new(1, 0, 0, 24)
    emptyLbl.TextWrapped = true

    local function refreshSupportedUI()
        for _, c in ipairs(listHost:GetChildren()) do
            if c:IsA("Frame") or (c:IsA("TextLabel") and c ~= emptyLbl) then
                c:Destroy()
            end
        end
        local games = Shared.supportedGames or {}
        emptyLbl.Visible = (#games == 0)
        for i, g in ipairs(games) do
            local row = Instance.new("Frame", listHost)
            row.LayoutOrder = i
            row.BackgroundColor3 = Panel
            row.BackgroundTransparency = 0.6
            row.BorderSizePixel = 0
            row.Size = UDim2.new(1, 0, 0, 56)
            row.ZIndex = 5
            corner(row, 10)
            stroke(row, StrokeCol, 1, 0.4)

            local idLbl = lbl(row, "ID  " .. tostring(g.id), 11, Accent, Enum.Font.SourceSansBold)
            idLbl.Position = UDim2.new(0, 12, 0, 8)
            idLbl.Size = UDim2.new(1, -24, 0, 16)
            idLbl.ZIndex = 6

            local txt = lbl(row, tostring(g.text or ""), 12, TextHi, Enum.Font.SourceSans)
            txt.Position = UDim2.new(0, 12, 0, 28)
            txt.Size = UDim2.new(1, -24, 0, 18)
            txt.TextTruncate = Enum.TextTruncate.AtEnd
            txt.ZIndex = 6
        end
    end
    Shared.refreshSupportedGamesUI = refreshSupportedUI
    refreshSupportedUI()
    table.insert(Shared.supportedGamesListeners, refreshSupportedUI)
end
    end)
    if not okPage or not SupportedGamesPage then
        SupportedGamesPage = failedPage("Support Games", errPage)
    end
    -- opened from a title-bar button, so it is a page of its own (like Info)
    SupportedGamesPage.Parent = win
    SupportedGamesPage.Position = UDim2.new(0, 0, 0, 21)
    SupportedGamesPage.Size = UDim2.new(1, 0, 0, 260)
    SupportedGamesPage.ZIndex = 7
    subPages.supported = SupportedGamesPage
end

local VisualPage
do
    local okPage, errPage = pcall(function()
-- ===================== VISUAL (Freecam) =====================
do
    VisualPage = Instance.new("ScrollingFrame", Content)
    VisualPage.Name = "VisualPage"
    VisualPage.BackgroundTransparency = 1
    VisualPage.BorderSizePixel = 0
    VisualPage.Size = UDim2.new(1, 0, 1, 0)
    VisualPage.CanvasSize = UDim2.new(0, 0, 0, 0)
    VisualPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
    VisualPage.ScrollBarThickness = 3
    VisualPage.ScrollBarImageColor3 = Accent
    VisualPage.Visible = false
    VisualPage.ZIndex = 3

    local lay = Instance.new("UIListLayout", VisualPage)
    lay.Padding = UDim.new(0, 10)
    lay.SortOrder = Enum.SortOrder.LayoutOrder
    local pad = Instance.new("UIPadding", VisualPage)
    pad.PaddingTop = UDim.new(0, 8)
    pad.PaddingBottom = UDim.new(0, 12)
    pad.PaddingLeft = UDim.new(0, 4)
    pad.PaddingRight = UDim.new(0, 4)

    local title = lbl(VisualPage, "VISUAL", 15, TextHi)
    title.LayoutOrder = 1
    title.Size = UDim2.new(1, 0, 0, 20)
    local sub = lbl(VisualPage, "Freecam  •  controls stay in this panel", 10, TextMid, Enum.Font.SourceSans)
    sub.LayoutOrder = 2
    sub.Size = UDim2.new(1, 0, 0, 16)

    local card = Instance.new("Frame", VisualPage)
    card.LayoutOrder = 3
    card.BackgroundColor3 = Panel
    card.BackgroundTransparency = 0.6
    card.BorderSizePixel = 0
    card.Size = UDim2.new(1, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.ZIndex = 4
    corner(card, 12)
    stroke(card, StrokeCol, 1, 0.4)
    local cPad = Instance.new("UIPadding", card)
    cPad.PaddingTop = UDim.new(0, 12)
    cPad.PaddingBottom = UDim.new(0, 12)
    cPad.PaddingLeft = UDim.new(0, 12)
    cPad.PaddingRight = UDim.new(0, 12)
    local cLay = Instance.new("UIListLayout", card)
    cLay.Padding = UDim.new(0, 8)
    cLay.SortOrder = Enum.SortOrder.LayoutOrder

    local head = lbl(card, "FREECAM", 12, Accent, Enum.Font.SourceSansBold)
    head.LayoutOrder = 1
    head.Size = UDim2.new(1, 0, 0, 18)

    -- Freecam state (no floating CAM button — panel only)
    local ContextActionService = game:GetService("ContextActionService")
    local camera = workspace.CurrentCamera
    local fc = {
        active = false,
        flySpeed = 100,
        minSpeed = 10,
        maxSpeed = 1000,
        speedStep = 10,
        touchSensitivity = 0.35,
        mouseSensitivity = 0.20,
        camYaw = 0,
        camPitch = 0,
        camPos = Vector3.zero,
        rememberPosition = false,
        savedPos = nil,
        savedPitch = nil,
        savedYaw = nil,
        frozenCFrame = nil,
        originalAnchored = false,
        fallingAfterTeleport = false,
        teleportFallStartTime = 0,
        renderConnection = nil,
        keysDown = { W = false, A = false, S = false, D = false, E = false, Q = false, LeftShift = false },
        moveTouchId = nil,
        lookTouchId = nil,
        joystickCenter = Vector2.zero,
        joystickVector = Vector2.zero,
        joystickMaxRadius = 50,
        controls = nil,
        conns = {},
        minimized = false,
    }
    local interceptedKeyCodes = {
        [Enum.KeyCode.W] = "W", [Enum.KeyCode.A] = "A", [Enum.KeyCode.S] = "S", [Enum.KeyCode.D] = "D",
        [Enum.KeyCode.E] = "E", [Enum.KeyCode.Q] = "Q",
        [Enum.KeyCode.LeftShift] = "LeftShift", [Enum.KeyCode.RightShift] = "LeftShift",
    }
    pcall(function()
        local ps = LP:WaitForChild("PlayerScripts", 2)
        local pm = ps and ps:FindFirstChild("PlayerModule")
        if pm then fc.controls = require(pm):GetControls() end
    end)

    -- Optional minimal joystick only while freecam on (not the CAM toggle)
    local joyGui = Instance.new("ScreenGui")
    joyGui.Name = "AP_VisualFreecam"
    joyGui.ResetOnSpawn = false
    table.insert(guis, joyGui)
    joyGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    pcall(function() joyGui.Parent = CoreGui end)
    if not joyGui.Parent then joyGui.Parent = LP:WaitForChild("PlayerGui") end

    local joystickFrame = Instance.new("Frame", joyGui)
    joystickFrame.Name = "DynamicJoystick"
    joystickFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    joystickFrame.Size = UDim2.new(0, 110, 0, 110)
    joystickFrame.Visible = false
    joystickFrame.BackgroundColor3 = BLACK
    joystickFrame.BackgroundTransparency = 0.6
    joystickFrame.BackgroundTransparency = 0.45
    joystickFrame.BorderSizePixel = 0
    corner(joystickFrame, 55)
    stroke(joystickFrame, Accent, 1.2, 0.35)
    local joystickKnob = Instance.new("Frame", joystickFrame)
    joystickKnob.AnchorPoint = Vector2.new(0.5, 0.5)
    joystickKnob.Size = UDim2.new(0, 46, 0, 46)
    joystickKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
    joystickKnob.BackgroundColor3 = BLACK
    joystickKnob.BackgroundTransparency = 0.6
    joystickKnob.BorderSizePixel = 0
    corner(joystickKnob, 23)
    stroke(joystickKnob, Color3.fromRGB(255, 255, 255), 1, 0.4)

    local statusLbl = lbl(card, "Status: OFF", 11, TextMid, Enum.Font.SourceSans)
    statusLbl.LayoutOrder = 2
    statusLbl.Size = UDim2.new(1, 0, 0, 16)

    local function panelBtn(parent, text, order, bg, tc)
        local b = Instance.new("TextButton", parent)
        b.LayoutOrder = order
        b.BackgroundColor3 = bg or Panel
        b.BackgroundTransparency = 0.6
        b.BorderSizePixel = 0
        b.Size = UDim2.new(1, 0, 0, 36)
        b.Font = Enum.Font.SourceSansBold
        b.Text = text
        b.TextColor3 = tc or TextHi
        b.TextSize = 15
        b.AutoButtonColor = false
        b.ZIndex = 5
        corner(b, 10)
        stroke(b, StrokeCol, 1, 0.4)
        local sc = Instance.new("UIScale", b)
        sc.Scale = 1
        b.MouseButton1Down:Connect(function()
            TweenService:Create(sc, TweenInfo.new(0.08), { Scale = 0.94 }):Play()
        end)
        b.MouseButton1Up:Connect(function()
            TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1 }):Play()
        end)
        return b
    end

    local toggleBtn = panelBtn(card, "Freecam: OFF", 3, Panel, TextHi)

    local speedLbl = lbl(card, "Speed (number)", 10, TextMid, Enum.Font.SourceSans)
    speedLbl.LayoutOrder = 4
    speedLbl.Size = UDim2.new(1, 0, 0, 14)

    local speedBox = Instance.new("TextBox", card)
    speedBox.LayoutOrder = 5
    speedBox.BackgroundColor3 = BLACK
    speedBox.BackgroundTransparency = 0.6
    speedBox.BorderSizePixel = 0
    speedBox.Size = UDim2.new(1, 0, 0, 34)
    speedBox.Font = Enum.Font.SourceSans
    speedBox.Text = "100"
    speedBox.PlaceholderText = "Type speed number (10–1000)"
    speedBox.PlaceholderColor3 = TextLo
    speedBox.TextColor3 = TextHi
    speedBox.TextSize = 15
    speedBox.ClearTextOnFocus = false
    speedBox.ZIndex = 5
    corner(speedBox, 10)
    stroke(speedBox, StrokeCol, 1, 0.4)
    local sp = Instance.new("UIPadding", speedBox)
    sp.PaddingLeft = UDim.new(0, 10)

    local function applySpeedFromBox()
        local n = tonumber(speedBox.Text)
        if not n then
            speedBox.Text = tostring(fc.flySpeed)
            return
        end
        fc.flySpeed = math.clamp(math.floor(n + 0.5), fc.minSpeed, fc.maxSpeed)
        speedBox.Text = tostring(fc.flySpeed)
    end
    speedBox.FocusLost:Connect(function()
        applySpeedFromBox()
    end)
    speedBox:GetPropertyChangedSignal("Text"):Connect(function()
        local cleaned = speedBox.Text:gsub("[^%d%.]", "")
        if cleaned ~= speedBox.Text then
            speedBox.Text = cleaned
        end
    end)

    local function handleKeyAction(actionName, inputState, inputObject)
        if not fc.active then return Enum.ContextActionResult.Pass end
        if inputObject and inputObject.KeyCode then
            local keyName = interceptedKeyCodes[inputObject.KeyCode]
            if keyName then
                fc.keysDown[keyName] = (inputState == Enum.UserInputState.Begin)
            end
        end
        return Enum.ContextActionResult.Sink
    end

    local function startFreecam()
        local char = LP.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not char or not hum or not root then return false end
        camera = workspace.CurrentCamera
        pcall(function() hum:UnequipTools() end)
        pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end)
        fc.fallingAfterTeleport = false
        fc.originalAnchored = root.Anchored
        fc.frozenCFrame = root.CFrame
        root.Anchored = true
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        if fc.controls then pcall(function() fc.controls:Disable() end) end
        local touchGui = LP:FindFirstChild("PlayerGui") and LP.PlayerGui:FindFirstChild("TouchGui")
        if touchGui then touchGui.Enabled = false end
        ContextActionService:BindActionAtPriority(
            "AP_VisualFreecamSink", handleKeyAction, false, 2000000,
            Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
            Enum.KeyCode.E, Enum.KeyCode.Q, Enum.KeyCode.Space,
            Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift,
            Enum.PlayerActions.CharacterForward, Enum.PlayerActions.CharacterBackward,
            Enum.PlayerActions.CharacterLeft, Enum.PlayerActions.CharacterRight,
            Enum.PlayerActions.CharacterJump
        )
        local currentCF = camera.CFrame
        fc.camPos = currentCF.Position
        local x, y = currentCF:ToOrientation()
        fc.camPitch, fc.camYaw = math.deg(x), math.deg(y)
        camera.CameraType = Enum.CameraType.Scriptable
        if fc.renderConnection then fc.renderConnection:Disconnect() end
        fc.renderConnection = RunService.RenderStepped:Connect(function(dt)
            camera = workspace.CurrentCamera
            char = LP.Character
            root = char and char:FindFirstChild("HumanoidRootPart")
            if char and root then
                if fc.fallingAfterTeleport then
                    local elapsed = tick() - fc.teleportFallStartTime
                    local vel = root.AssemblyLinearVelocity
                    local groundParams = RaycastParams.new()
                    groundParams.FilterType = Enum.RaycastFilterType.Exclude
                    groundParams.FilterDescendantsInstances = { char }
                    local castDist = (root.Size.Y / 2) + 0.35
                    local groundHit = workspace:Raycast(root.Position, Vector3.new(0, -castDist, 0), groundParams)
                    if elapsed > 0.15 and ((groundHit and math.abs(vel.Y) < 1.5) or elapsed > 8) then
                        fc.fallingAfterTeleport = false
                        root.Anchored = true
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.AssemblyAngularVelocity = Vector3.zero
                        fc.frozenCFrame = root.CFrame
                    end
                else
                    root.CFrame = fc.frozenCFrame
                    root.Anchored = true
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end
            end
            local rotCFrame = CFrame.Angles(0, math.rad(fc.camYaw), 0) * CFrame.Angles(math.rad(fc.camPitch), 0, 0)
            local moveVector = Vector3.zero
            if fc.joystickVector.Magnitude > 0.05 then
                moveVector = moveVector + rotCFrame.RightVector * fc.joystickVector.X + rotCFrame.LookVector * fc.joystickVector.Y
            end
            local kbF, kbR, kbU = 0, 0, 0
            if fc.keysDown.W then kbF = kbF + 1 end
            if fc.keysDown.S then kbF = kbF - 1 end
            if fc.keysDown.D then kbR = kbR + 1 end
            if fc.keysDown.A then kbR = kbR - 1 end
            if fc.keysDown.E then kbU = kbU + 1 end
            if fc.keysDown.Q then kbU = kbU - 1 end
            if kbF ~= 0 or kbR ~= 0 or kbU ~= 0 then
                moveVector = moveVector + rotCFrame.LookVector * kbF + rotCFrame.RightVector * kbR + Vector3.new(0, 1, 0) * kbU
            end
            if moveVector.Magnitude > 0 then
                local mult = fc.keysDown.LeftShift and 2 or 1
                fc.camPos = fc.camPos + moveVector.Unit * (fc.flySpeed * mult * dt)
            end
            camera.CFrame = CFrame.new(fc.camPos) * rotCFrame
        end)
        return true
    end

    local function stopFreecam()
        if fc.renderConnection then fc.renderConnection:Disconnect(); fc.renderConnection = nil end
        pcall(function() ContextActionService:UnbindAction("AP_VisualFreecamSink") end)
        pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true) end)
        fc.moveTouchId, fc.lookTouchId = nil, nil
        fc.joystickVector = Vector2.zero
        joystickFrame.Visible = false
        if fc.controls then pcall(function() fc.controls:Enable() end) end
        local touchGui = LP:FindFirstChild("PlayerGui") and LP.PlayerGui:FindFirstChild("TouchGui")
        if touchGui then touchGui.Enabled = true end
        for k in pairs(fc.keysDown) do fc.keysDown[k] = false end
        local char = LP.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if hum then workspace.CurrentCamera.CameraSubject = hum end
        if root then
            root.Anchored = fc.originalAnchored
            if not fc.fallingAfterTeleport then
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end
        fc.fallingAfterTeleport = false
        workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
    end

    local function setFreecam(on)
        if on == fc.active then return end
        if on then
            if not startFreecam() then
                if showToast then showToast("Freecam", "No character", "error") end
                return
            end
            fc.active = true
            toggleBtn.Text = "Freecam: ON"
            statusLbl.Text = "Status: ON  •  WASD move  Q/E up/down  RMB look"
            statusLbl.TextColor3 = Accent
            TweenService:Create(toggleBtn, TweenInfo.new(0.2), { BackgroundColor3 = Color3.fromRGB(90, 90, 90), TextColor3 = WHITE }):Play()
            local sc = toggleBtn:FindFirstChildOfClass("UIScale")
            if sc then
                sc.Scale = 0.9
                TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
            end
        else
            fc.active = false
            stopFreecam()
            toggleBtn.Text = "Freecam: OFF"
            statusLbl.Text = "Status: OFF"
            statusLbl.TextColor3 = TextMid
            TweenService:Create(toggleBtn, TweenInfo.new(0.2), { BackgroundColor3 = Panel, TextColor3 = TextHi }):Play()
        end
    end

    toggleBtn.MouseButton1Click:Connect(function() setFreecam(not fc.active) end)

    -- Mobile look / move while freecam
    table.insert(fc.conns, UserInputService.InputBegan:Connect(function(input, gp)
        if not fc.active then return end
        if input.UserInputType == Enum.UserInputType.Touch and not gp then
            local vp = workspace.CurrentCamera.ViewportSize
            local touchPos = Vector2.new(input.Position.X, input.Position.Y)
            if touchPos.X < vp.X * 0.48 and not fc.moveTouchId then
                fc.moveTouchId = input
                fc.joystickCenter = touchPos
                joystickFrame.Position = UDim2.new(0, touchPos.X, 0, touchPos.Y)
                joystickKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
                fc.joystickVector = Vector2.zero
                joystickFrame.Visible = true
            elseif touchPos.X >= vp.X * 0.48 and not fc.lookTouchId then
                fc.lookTouchId = input
            end
        end
    end))
    table.insert(fc.conns, UserInputService.InputChanged:Connect(function(input)
        if not fc.active then return end
        if input.UserInputType == Enum.UserInputType.Touch then
            if input == fc.moveTouchId then
                local currentPos = Vector2.new(input.Position.X, input.Position.Y)
                local delta = currentPos - fc.joystickCenter
                if delta.Magnitude > fc.joystickMaxRadius then delta = delta.Unit * fc.joystickMaxRadius end
                joystickKnob.Position = UDim2.new(0.5, delta.X, 0.5, delta.Y)
                fc.joystickVector = Vector2.new(delta.X / fc.joystickMaxRadius, -delta.Y / fc.joystickMaxRadius)
            elseif input == fc.lookTouchId then
                local d = input.Delta
                fc.camYaw = fc.camYaw - (d.X * fc.touchSensitivity)
                fc.camPitch = math.clamp(fc.camPitch - (d.Y * fc.touchSensitivity), -89, 89)
            end
        elseif input.UserInputType == Enum.UserInputType.MouseMovement then
            if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
                local d = input.Delta
                fc.camYaw = fc.camYaw - (d.X * fc.mouseSensitivity)
                fc.camPitch = math.clamp(fc.camPitch - (d.Y * fc.mouseSensitivity), -89, 89)
            end
        end
    end))
    table.insert(fc.conns, UserInputService.InputEnded:Connect(function(input)
        if input == fc.moveTouchId then
            fc.moveTouchId = nil
            fc.joystickVector = Vector2.zero
            joystickFrame.Visible = false
        elseif input == fc.lookTouchId then
            fc.lookTouchId = nil
        end
    end))

    Shared.setFreecam = setFreecam
    Shared.setFreecamSpeed = function(v) fc.flySpeed = math.clamp(v, fc.minSpeed, fc.maxSpeed) end
    Shared.isFreecam = function() return fc.active end
    table.insert(extraCleanups, function()
        setFreecam(false)
        for _, c in ipairs(fc.conns) do c:Disconnect() end
    end)
end
    end)
    if not okPage or not VisualPage then
        VisualPage = failedPage("Visual", errPage)
    end
end

local AiPage
do
    local okPage, errPage = pcall(function()
-- ===================== AI ASSISTANT (Gemini) =====================
do
    -- NOTE: anyone who gets this script can read this key. If you share the
    -- script publicly, use your own restricted key or ask users to paste theirs.
    local GEMINI_API_KEY = AI_API_KEY -- set it in Settings at the top
    local MODELS = { "gemini-3.5-flash-lite" }
    local SYSTEM_PROMPT = "You are the AI Assistant inside Brookhaven Panel for Roblox. You can chat, "
        .. "explain, write and review Luau/Lua code, and help with GUI design. When the user pastes code, "
        .. "analyze it and suggest clear fixes. Give practical answers with short paragraphs. Use plain "
        .. "text only (no markdown symbols, no emoji). Reply in the same language the user writes in. "
        .. "Keep replies focused unless they ask for more detail."

    AiPage = Instance.new("Frame", Content)
    AiPage.BackgroundTransparency = 1
    AiPage.Size = UDim2.new(1, 0, 1, 0)
    AiPage.Visible = false
    AiPage.ZIndex = 3

    local AiT = lbl(AiPage, "AI", 15, TextHi)
    AiT.Position = UDim2.new(0, 2, 0, 2)
    AiT.Size = UDim2.new(1, -200, 0, 20)

    local AiS = lbl(AiPage, "Speak, code, ask anything — put code in chat too", 10, TextMid, Enum.Font.SourceSans)
    AiS.Position = UDim2.new(0, 2, 0, 20)
    AiS.Size = UDim2.new(1, -200, 0, 14)

    -- Clear on the left side of the top bar (not overlapping tokens)
    local ClearBtn = Instance.new("TextButton", AiPage)
    ClearBtn.BackgroundColor3 = Panel
    ClearBtn.BackgroundTransparency = 0.6
    ClearBtn.BorderSizePixel = 0
    ClearBtn.AnchorPoint = Vector2.new(1, 0)
    ClearBtn.Position = UDim2.new(1, -8, 0, 2)
    ClearBtn.Size = UDim2.new(0, 52, 0, 24)
    ClearBtn.Font = Enum.Font.SourceSansBold
    ClearBtn.Text = "Clear"
    ClearBtn.TextColor3 = TextMid
    ClearBtn.TextSize = 12
    ClearBtn.AutoButtonColor = false
    ClearBtn.ZIndex = 6
    corner(ClearBtn, 8)
    stroke(ClearBtn, StrokeCol, 1, 0.4)

    -- smooth token pill (right side, clear gap from Clear)
    local TokenPill = Instance.new("Frame", AiPage)
    TokenPill.BackgroundColor3 = BLACK
    TokenPill.BackgroundTransparency = 0.6
    TokenPill.BorderSizePixel = 0
    TokenPill.AnchorPoint = Vector2.new(1, 0)
    TokenPill.Position = UDim2.new(1, -8, 0, 2)
    TokenPill.Size = UDim2.new(0, 112, 0, 24)
    TokenPill.ZIndex = 6
    TokenPill.Visible = false
    corner(TokenPill, 8)
    stroke(TokenPill, Accent, 1, 0.5)
    local TokenDot = Instance.new("Frame", TokenPill)
    TokenDot.BackgroundColor3 = Accent
    TokenDot.BackgroundTransparency = 0.3
    TokenDot.BorderSizePixel = 0
    TokenDot.AnchorPoint = Vector2.new(0, 0.5)
    TokenDot.Position = UDim2.new(0, 9, 0.5, 0)
    TokenDot.Size = UDim2.fromOffset(6, 6)
    TokenDot.ZIndex = 7
    corner(TokenDot, 3)
    local TokenLbl = lbl(TokenPill, string.format("%.2f", Shared.tokens), 11, TextHi, Enum.Font.SourceSansBold, Enum.TextXAlignment.Left)
    TokenLbl.Position = UDim2.new(0, 22, 0, 0)
    TokenLbl.Size = UDim2.new(1, -28, 1, 0)
    TokenLbl.ZIndex = 7
    table.insert(Shared.tokenListeners, function(n)
        TokenLbl.Text = string.format("%.2f", n)
        TweenService:Create(TokenPill, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(24, 40, 52) }):Play()
        task.delay(0.22, function()
            if TokenPill.Parent then
                TweenService:Create(TokenPill, TweenInfo.new(0.3), { BackgroundColor3 = Color3.fromRGB(14, 22, 30) }):Play()
            end
        end)
    end)
    AiS.Size = UDim2.new(1, -180, 0, 14)

    -- Online status under the subtitle, clearly spaced
    local OnDot = Instance.new("Frame", AiPage)
    OnDot.BackgroundColor3 = WHITE
    OnDot.BackgroundTransparency = 0.6
    OnDot.BorderSizePixel = 0
    OnDot.AnchorPoint = Vector2.new(0, 0.5)
    OnDot.Position = UDim2.new(0, 4, 0, 42)
    OnDot.Size = UDim2.new(0, 6, 0, 6)
    OnDot.ZIndex = 5
    corner(OnDot, 4)

    local OnLbl = lbl(AiPage, AI_ONLINE and "Online" or "Offline", 10, AI_ONLINE and WHITE or TextLo, Enum.Font.SourceSansBold, Enum.TextXAlignment.Left)
    OnLbl.Position = UDim2.new(0, 16, 0, 34)
    OnLbl.Size = UDim2.new(0, 70, 0, 16)
    OnLbl.ZIndex = 5

    task.spawn(function()
        local t = 0
        while AI_ONLINE and OnDot.Parent do
            t += RunService.Heartbeat:Wait()
            local w = (math.sin(t * 3) + 1) / 2
            OnDot.BackgroundTransparency = 0.6 * (1 - w)
            local s = 6 + 2 * w
            OnDot.Size = UDim2.new(0, s, 0, s)
        end
    end)

    local Chat = Instance.new("ScrollingFrame", AiPage)
    Chat.BackgroundTransparency = 1
    Chat.BorderSizePixel = 0
    Chat.Position = UDim2.new(0, 2, 0, 54)
    Chat.Size = UDim2.new(1, -6, 1, -96)
    Chat.CanvasSize = UDim2.new(0, 0, 0, 0)
    Chat.AutomaticCanvasSize = Enum.AutomaticSize.Y
    Chat.ScrollBarThickness = 3
    Chat.ScrollBarImageColor3 = Accent
    Chat.ZIndex = 4

    local ChatLayout = Instance.new("UIListLayout", Chat)
    ChatLayout.Padding = UDim.new(0, 8)
    ChatLayout.SortOrder = Enum.SortOrder.LayoutOrder

    local ChatPad = Instance.new("UIPadding", Chat)
    ChatPad.PaddingRight = UDim.new(0, 8)
    ChatPad.PaddingBottom = UDim.new(0, 4)

    -- input row
    local InputBox = Instance.new("Frame", AiPage)
    InputBox.BackgroundColor3 = Panel
    InputBox.BackgroundTransparency = 0.6
    InputBox.BorderSizePixel = 0
    InputBox.AnchorPoint = Vector2.new(0, 1)
    InputBox.Position = UDim2.new(0, 2, 1, -2)
    InputBox.Size = UDim2.new(1, -88, 0, 32)
    InputBox.ZIndex = 5
    corner(InputBox, 10)
    stroke(InputBox, StrokeCol, 1, 0.3)

    local Input = Instance.new("TextBox", InputBox)
    Input.BackgroundTransparency = 1
    Input.Position = UDim2.new(0, 12, 0, 0)
    Input.Size = UDim2.new(1, -20, 1, 0)
    Input.Font = Enum.Font.SourceSans
    Input.PlaceholderText = "Ask Johan AI..."
    Input.PlaceholderColor3 = TextLo
    Input.Text = ""
    Input.TextColor3 = TextHi
    Input.TextSize = 14
    Input.TextXAlignment = Enum.TextXAlignment.Left
    Input.ClearTextOnFocus = false
    Input.ZIndex = 6

    local SendBtn = Instance.new("TextButton", AiPage)
    SendBtn.BackgroundColor3 = BLACK
    SendBtn.BackgroundTransparency = 0.6
    SendBtn.BorderSizePixel = 0
    SendBtn.AnchorPoint = Vector2.new(1, 1)
    SendBtn.Position = UDim2.new(1, -6, 1, -2)
    SendBtn.Size = UDim2.new(0, 74, 0, 32)
    SendBtn.Font = Enum.Font.SourceSansBold
    SendBtn.Text = "Send"
    SendBtn.TextColor3 = WHITE
    SendBtn.TextSize = 14
    SendBtn.AutoButtonColor = false
    SendBtn.ZIndex = 5
    corner(SendBtn, 10)

    Input.Focused:Connect(function()
        TweenService:Create(InputBox, TweenInfo.new(0.15),
            { BackgroundColor3 = Color3.fromRGB(18, 18, 18) }):Play()
    end)
    Input.FocusLost:Connect(function()
        TweenService:Create(InputBox, TweenInfo.new(0.15), { BackgroundColor3 = Panel }):Play()
    end)
    SendBtn.MouseEnter:Connect(function()
        TweenService:Create(SendBtn, TweenInfo.new(0.12),
            { BackgroundColor3 = Color3.fromRGB(70, 70, 70) }):Play()
    end)
    SendBtn.MouseLeave:Connect(function()
        TweenService:Create(SendBtn, TweenInfo.new(0.12),
            { BackgroundColor3 = BLACK, Size = UDim2.new(0, 74, 0, 32) }):Play()
    end)
    SendBtn.MouseButton1Down:Connect(function()
        TweenService:Create(SendBtn, TweenInfo.new(0.08), { Size = UDim2.new(0, 68, 0, 28) }):Play()
    end)
    SendBtn.MouseButton1Up:Connect(function()
        TweenService:Create(SendBtn,
            TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Size = UDim2.new(0, 74, 0, 32) }):Play()
    end)
    ClearBtn.MouseEnter:Connect(function()
        TweenService:Create(ClearBtn, TweenInfo.new(0.12),
            { BackgroundColor3 = Color3.fromRGB(20, 20, 20) }):Play()
    end)
    ClearBtn.MouseLeave:Connect(function()
        TweenService:Create(ClearBtn, TweenInfo.new(0.12), { BackgroundColor3 = Panel }):Play()
    end)

    -- ---------- chat bubbles ----------
    local msgOrder = 0
    local history = {}

    local function scrollBottom()
        task.defer(function()
            task.wait()
            pcall(function()
                Chat.CanvasPosition = Vector2.new(0,
                    math.max(0, Chat.AbsoluteCanvasSize.Y - Chat.AbsoluteWindowSize.Y))
            end)
        end)
    end

    local function addBubble(role, text, isError)
        msgOrder += 1
        local wrap = Instance.new("Frame", Chat)
        wrap.BackgroundTransparency = 1
        wrap.Size = UDim2.new(1, 0, 0, 0)
        wrap.AutomaticSize = Enum.AutomaticSize.Y
        wrap.LayoutOrder = msgOrder
        wrap.ZIndex = 5

        local wl = Instance.new("UIListLayout", wrap)
        wl.SortOrder = Enum.SortOrder.LayoutOrder
        wl.Padding = UDim.new(0, 4)
        wl.HorizontalAlignment = (role == "user") and Enum.HorizontalAlignment.Right
            or Enum.HorizontalAlignment.Left

        local b = Instance.new("TextLabel", wrap)
        b.AutomaticSize = Enum.AutomaticSize.XY
        b.Size = UDim2.new(0, 0, 0, 0)
        b.BackgroundColor3 = (role == "user") and Color3.fromRGB(75, 75, 75) or Panel
        b.BackgroundTransparency = 0.6
        b.BorderSizePixel = 0
        b.Font = Enum.Font.SourceSans
        b.TextSize = 14
        b.TextColor3 = isError and Red or TextHi
        b.TextWrapped = true
        b.RichText = false
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.TextYAlignment = Enum.TextYAlignment.Top
        b.Text = text
        b.ZIndex = 6
        corner(b, 10)
        local bStroke = stroke(b, (role == "user") and AccentDim or StrokeCol, 1, 1)

        b.BackgroundTransparency = 1
        b.TextTransparency = 1
        popIn(b, 0)
        TweenService:Create(b, TweenInfo.new(0.3),
            { BackgroundTransparency = 0.5, TextTransparency = 0 }):Play()
        TweenService:Create(bStroke, TweenInfo.new(0.3), { Transparency = 0.3 }):Play()

        local pad = Instance.new("UIPadding", b)
        pad.PaddingTop = UDim.new(0, 8)
        pad.PaddingBottom = UDim.new(0, 8)
        pad.PaddingLeft = UDim.new(0, 12)
        pad.PaddingRight = UDim.new(0, 12)

        local limit = Instance.new("UISizeConstraint", b)
        limit.MaxSize = Vector2.new(340, 100000)
        return b, wrap
    end

    -- emoji / odd unicode and markdown can break or clutter labels, so tidy replies
    local function cleanReply(s)
        s = tostring(s or "")
        s = s:gsub("\r", "")
        s = s:gsub("[\240-\247][\128-\191]*", "")
        s = s:gsub("\226\128\141", "")
        s = s:gsub("\239\184\143", "")
        s = s:gsub("```%w*\n?", "")
        s = s:gsub("%*%*(.-)%*%*", "%1")
        s = s:gsub("\n#+%s*", "\n")
        s = s:gsub("^#+%s*", "")
        s = s:gsub("\n%s*%*%s+", "\n- ")
        s = s:gsub("`", "")
        s = s:gsub("\n\n\n+", "\n\n")
        s = s:match("^%s*(.-)%s*$") or s
        if #s > 6000 then s = s:sub(1, 6000) .. "..." end
        if s == "" then s = "(empty reply)" end
        return s
    end

    -- ---------- Gemini ----------
    local function httpPostJSON(url, payload)
        local req = (syn and syn.request)
            or (http and http.request)
            or http_request
            or request
            or (fluxus and fluxus.request)

        local function decode(body)
            local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
            if ok then return data end
            return nil
        end

        if req then
            local ok, res = pcall(function()
                return req({
                    Url = url,
                    Method = "POST",
                    Headers = { ["Content-Type"] = "application/json" },
                    Body = payload,
                })
            end)
            if ok and type(res) == "table" and type(res.Body) == "string" then
                return decode(res.Body), tonumber(res.StatusCode) or 0
            end
            return nil, 0
        end

        local ok2, body = pcall(function()
            return game:HttpPost(url, payload, "application/json")
        end)
        if ok2 and type(body) == "string" then return decode(body), 200 end
        return nil, 0
    end

    local function postWithTimeout(url, payload, secs)
        local done, data, status = false, nil, 0
        task.spawn(function()
            data, status = httpPostJSON(url, payload)
            done = true
        end)
        local t0 = os.clock()
        while not done and os.clock() - t0 < secs do task.wait(0.1) end
        if not done then return nil, -1 end
        return data, status
    end

    local function routeUrl(host, model)
        if host == "studio" then
            return "https://generativelanguage.googleapis.com/v1beta/models/"
                .. model .. ":generateContent?key=" .. GEMINI_API_KEY
        end
        return "https://aiplatform.googleapis.com/v1/publishers/google/models/"
            .. model .. ":generateContent?key=" .. GEMINI_API_KEY
    end

    local function extractText(data)
        local c = data and data.candidates and data.candidates[1]
        local parts = c and c.content and c.content.parts
        if type(parts) ~= "table" then return nil end
        local out = {}
        for _, part in ipairs(parts) do
            if type(part.text) == "string" then table.insert(out, part.text) end
        end
        if #out == 0 then return nil end
        return table.concat(out)
    end

    local function errorOf(data)
        local e = data and (data.error or (data[1] and data[1].error))
        if type(e) == "table" and e.message then return tostring(e.message) end
        return nil
    end

    -- Google issues two key styles (AI Studio and Vertex express, both can start with
    -- "AQ."), so try both hosts and remember whichever one works.
    local workingRoute = nil

    local function callGemini()
        if GEMINI_API_KEY == "" then return nil, "No API key set" end

        local contents = {}
        for _, h in ipairs(history) do
            table.insert(contents, { role = h.role, parts = { { text = h.text } } })
        end
        local payload = HttpService:JSONEncode({
            systemInstruction = { parts = { { text = SYSTEM_PROMPT } } },
            contents = contents,
            generationConfig = { temperature = 0.7, maxOutputTokens = 2048 },
        })

        local routes = {}
        if workingRoute then table.insert(routes, workingRoute) end
        for _, m in ipairs(MODELS) do
            for _, h in ipairs({ "studio", "vertex" }) do
                local dup = workingRoute and workingRoute.host == h and workingRoute.model == m
                if not dup then table.insert(routes, { host = h, model = m }) end
            end
        end

        local lastErr = "Couldn't reach Gemini. Check your connection."
        for _, r in ipairs(routes) do
            local data, status = postWithTimeout(routeUrl(r.host, r.model), payload, 25)
            status = tonumber(status) or 0

            if status == -1 then
                return nil, "Request timed out. Try again."
            end

            if data and status >= 200 and status < 300 then
                local text = extractText(data)
                if text then
                    workingRoute = r
                    return text
                end
                local block = data.promptFeedback and data.promptFeedback.blockReason
                return nil, block and ("Blocked: " .. tostring(block)) or "Empty reply, try rephrasing."
            end

            if status == 429 then
                return nil, "Rate limit reached. Wait a moment and try again."
            end

            local msg = errorOf(data)
            if msg then
                lastErr = cleanReply(msg)
                if #lastErr > 160 then lastErr = lastErr:sub(1, 157) .. "..." end
            end
        end
        return nil, lastErr
    end

    -- one-shot Gemini call used by the GUI Builder (returns text, or nil and an error)
    function Shared.gemini(systemText, userText, maxTokens)
        if GEMINI_API_KEY == "" then return nil, "No API key set" end
        local payload = HttpService:JSONEncode({
            systemInstruction = { parts = { { text = systemText } } },
            contents = { { role = "user", parts = { { text = userText } } } },
            generationConfig = { temperature = 0.4, maxOutputTokens = maxTokens or 4096 },
        })

        local routes = {}
        if workingRoute then table.insert(routes, workingRoute) end
        for _, m in ipairs(MODELS) do
            for _, h in ipairs({ "studio", "vertex" }) do
                local dup = workingRoute and workingRoute.host == h and workingRoute.model == m
                if not dup then table.insert(routes, { host = h, model = m }) end
            end
        end

        local lastErr = "Couldn't reach Gemini. Check your connection."
        for _, r in ipairs(routes) do
            local data, status = postWithTimeout(routeUrl(r.host, r.model), payload, 60)
            status = tonumber(status) or 0
            if status == -1 then
                return nil, "Request timed out. Try again."
            end
            if data and status >= 200 and status < 300 then
                local text = extractText(data)
                if text then
                    workingRoute = r
                    return text
                end
                return nil, "Empty reply, try rephrasing."
            end
            if status == 429 then
                return nil, "Rate limit reached. Wait a moment and try again."
            end
            local msg = errorOf(data)
            if msg then
                lastErr = cleanReply(msg)
                if #lastErr > 160 then lastErr = lastErr:sub(1, 157) .. "..." end
            end
        end
        return nil, lastErr
    end

    -- ---------- typing / writing animations + copy button ----------
    local typingNow, skipTyping = false, false
    local statusToken = 0

    local function nearBottom()
        local ok, res = pcall(function()
            return (Chat.AbsoluteCanvasSize.Y - Chat.AbsoluteWindowSize.Y
                - Chat.CanvasPosition.Y) < 70
        end)
        return (not ok) or res
    end

    local function snapBottom()
        pcall(function()
            Chat.CanvasPosition = Vector2.new(0,
                math.max(0, Chat.AbsoluteCanvasSize.Y - Chat.AbsoluteWindowSize.Y))
        end)
    end

    -- header shows "Johan AI is typing..." while a reply is coming
    local function setTypingStatus(active)
        statusToken += 1
        local token = statusToken
        if not active then
            AiS.Text = "Ask anything - Powered by Johan AI"
            AiS.TextColor3 = TextMid
            return
        end
        AiS.TextColor3 = Accent
        task.spawn(function()
            local n = 0
            while statusToken == token and AiPage.Parent do
                n = n % 3 + 1
                AiS.Text = "Johan AI is typing" .. string.rep(".", n)
                task.wait(0.35)
            end
        end)
    end

    -- three bouncing dots while waiting for the reply
    local function addTyping()
        msgOrder += 1
        local wrap = Instance.new("Frame", Chat)
        wrap.BackgroundTransparency = 1
        wrap.Size = UDim2.new(1, 0, 0, 34)
        wrap.LayoutOrder = msgOrder
        wrap.ZIndex = 5

        local bub = Instance.new("Frame", wrap)
        bub.BackgroundColor3 = Panel
        bub.BackgroundTransparency = 0.6
        bub.BorderSizePixel = 0
        bub.Size = UDim2.new(0, 62, 0, 32)
        bub.ZIndex = 6
        corner(bub, 10)
        stroke(bub, StrokeCol, 1, 0.3)
        popIn(bub, 0)

        local dots = {}
        for i = 1, 3 do
            local d = Instance.new("Frame", bub)
            d.BackgroundColor3 = Accent
            d.BackgroundTransparency = 0.3
            d.BorderSizePixel = 0
            d.AnchorPoint = Vector2.new(0.5, 0.5)
            d.Size = UDim2.new(0, 7, 0, 7)
            d.Position = UDim2.new(0, 17 + (i - 1) * 14, 0.5, 0)
            d.ZIndex = 7
            corner(d, 4)
            dots[i] = d
        end

        task.spawn(function()
            local t = 0
            while wrap.Parent do
                t += RunService.Heartbeat:Wait()
                for i, d in ipairs(dots) do
                    local w = math.sin(t * 7 - i * 0.9)
                    local k = (w + 1) / 2
                    d.Position = UDim2.new(0, 17 + (i - 1) * 14, 0.5, -w * 4)
                    d.BackgroundTransparency = 0.55 - 0.55 * k
                    local s = 6 + 2 * k
                    d.Size = UDim2.new(0, s, 0, s)
                end
            end
        end)
        return wrap
    end

    -- reveals the reply letter by letter (tap Skip to show it all at once)
    local function typewrite(label)
        local full = label.Text
        local total = utf8.len(full) or #full
        typingNow, skipTyping = true, false
        local follow = nearBottom()
        label.MaxVisibleGraphemes = 0
        local dur = math.clamp(total / 160, 0.6, 5)
        local t0 = os.clock()
        while label.Parent and not skipTyping do
            local a = (os.clock() - t0) / dur
            if a >= 1 then break end
            label.MaxVisibleGraphemes = math.floor(total * a)
            if follow then snapBottom() end
            RunService.Heartbeat:Wait()
        end
        label.MaxVisibleGraphemes = -1
        typingNow, skipTyping = false, false
        if follow then scrollBottom() end
    end

    local function addCopyButton(wrap, getText)
        local cb = Instance.new("TextButton", wrap)
        cb.LayoutOrder = 2
        cb.BackgroundColor3 = Panel
        cb.BackgroundTransparency = 0.6
        cb.BorderSizePixel = 0
        cb.Size = UDim2.new(0, 60, 0, 22)
        cb.Font = Enum.Font.SourceSansBold
        cb.Text = "Copy"
        cb.TextColor3 = TextMid
        cb.TextSize = 12
        cb.AutoButtonColor = false
        cb.ZIndex = 6
        corner(cb, 8)
        local cbStroke = stroke(cb, StrokeCol, 1, 1)

        cb.BackgroundTransparency = 1
        cb.TextTransparency = 1
        TweenService:Create(cb, TweenInfo.new(0.3),
            { BackgroundTransparency = 0.5, TextTransparency = 0 }):Play()
        TweenService:Create(cbStroke, TweenInfo.new(0.3), { Transparency = 0.3 }):Play()

        cb.MouseEnter:Connect(function()
            TweenService:Create(cb, TweenInfo.new(0.12),
                { BackgroundColor3 = Color3.fromRGB(22, 22, 22) }):Play()
        end)
        cb.MouseLeave:Connect(function()
            TweenService:Create(cb, TweenInfo.new(0.12), { BackgroundColor3 = Panel }):Play()
        end)

        local resetToken
        cb.MouseButton1Click:Connect(function()
            local copyFn = setclipboard or toclipboard
            local ok = false
            if copyFn then
                ok = pcall(function() copyFn(getText()) end)
            end
            cb.Text = ok and "Copied!" or "Failed"
            cb.TextColor3 = ok and WHITE or Red
            local token = {}
            resetToken = token
            task.delay(1.4, function()
                if resetToken == token and cb.Parent then
                    cb.Text = "Copy"
                    cb.TextColor3 = TextMid
                end
            end)
        end)
        return cb
    end

    -- ---------- send / clear ----------
    local busy = false

    local function welcome()
        addBubble("ai", AI_ONLINE and "Hi! I'm Johan AI. Ask me anything about Roblox, scripting or this game."
            or "Ai is offline right now.", false)
    end

    local function send()
        if busy then
            -- while a reply is being typed out, Send becomes Skip
            if typingNow then skipTyping = true end
            return
        end
        local text = (Input.Text or ""):match("^%s*(.-)%s*$") or ""
        if text == "" then return end
        if #text > 1500 then text = text:sub(1, 1500) end
        if not AI_ONLINE then
            Input.Text = ""
            addBubble("user", text, false)
            addBubble("ai", "Ai is offline right now.", false)
            scrollBottom()
            return
        end

        -- deduct AI Premium tokens (0.05 – 0.10 cents-style random)
        local okSpend, cost = Shared.spendTokens()
        if not okSpend then
            addBubble("ai", string.format("Out of tokens (need ~%.2f, have %.2f). Refills in 2–4 hours, or (tokens disabled).", cost or 1, Shared.tokens), true)
            Shared.playTokenEmptyAnim(AiPage)
            return
        end

        Input.Text = ""
        busy = true
        SendBtn.Text = "..."

        addBubble("user", text, false)
        table.insert(history, { role = "user", text = text })
        while #history > 30 do table.remove(history, 1) end
        if history[1] and history[1].role ~= "user" then table.remove(history, 1) end

        local typing = addTyping()
        setTypingStatus(true)
        scrollBottom()

        task.spawn(function()
            local ok, reply, err = pcall(callGemini)
            if not ok then
                err = tostring(reply)
                reply = nil
            end
            if typing.Parent then typing:Destroy() end

            if reply then
                local clean = cleanReply(reply)
                table.insert(history, { role = "model", text = clean })
                local bubble, wrap = addBubble("ai", clean, false)
                SendBtn.Text = "Skip"
                typewrite(bubble)
                if wrap.Parent then
                    addCopyButton(wrap, function() return clean end)
                end
            else
                addBubble("ai", "Error: " .. tostring(err or "Unknown error"), true)
                table.remove(history)   -- drop the failed question
            end

            setTypingStatus(false)
            busy = false
            SendBtn.Text = "Send"
            scrollBottom()
        end)
    end

    SendBtn.MouseButton1Click:Connect(send)
    Input.FocusLost:Connect(function(enterPressed)
        if enterPressed then send() end
    end)

    ClearBtn.MouseButton1Click:Connect(function()
        if busy then return end
        for _, c in ipairs(Chat:GetChildren()) do
            if c:IsA("Frame") then c:Destroy() end
        end
        history = {}
        msgOrder = 0
        welcome()
    end)

    Shared.makeLock(AiPage, "Locked Only Premium🔒", "You need Premium permission to use this tab.",
        function() return not Shared.premium end)

    welcome()
end
    end)
    if not okPage or not AiPage then
        AiPage = failedPage("Ai Assistant", errPage)
    end
end

local CreditsPage
do
    local okPage, errPage = pcall(function()
-- ===================== CREDITS =====================
do
    CreditsPage = Instance.new("ScrollingFrame", Content)
    CreditsPage.BackgroundTransparency = 1
    CreditsPage.BorderSizePixel = 0
    CreditsPage.Size = UDim2.new(1, 0, 1, 0)
    CreditsPage.CanvasSize = UDim2.new(0, 0, 0, 0)
    CreditsPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
    CreditsPage.ScrollBarThickness = 3
    CreditsPage.ScrollBarImageColor3 = Accent
    CreditsPage.Visible = false
    CreditsPage.ZIndex = 3

    local layout = Instance.new("UIListLayout", CreditsPage)
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center

    local pad = Instance.new("UIPadding", CreditsPage)
    pad.PaddingTop = UDim.new(0, 4)
    pad.PaddingRight = UDim.new(0, 8)
    pad.PaddingBottom = UDim.new(0, 10)

    -- header: floating sparkles, animated shield, "Admin Panel"
    local Header = Instance.new("Frame", CreditsPage)
    Header.BackgroundTransparency = 1
    Header.LayoutOrder = 1
    Header.Size = UDim2.new(1, 0, 0, 130)
    Header.ClipsDescendants = true
    Header.ZIndex = 4

    local particles = {}
    for i = 1, 12 do
        local d = Instance.new("Frame", Header)
        d.BackgroundColor3 = Accent
        d.BackgroundTransparency = 0.3
        d.BorderSizePixel = 0
        d.AnchorPoint = Vector2.new(0.5, 0.5)
        local s = 2 + (i % 3)
        d.Size = UDim2.new(0, s, 0, s)
        d.ZIndex = 4
        corner(d, 3)
        particles[i] = {
            f = d,
            x = ((i * 37) % 90 + 5) / 100,
            speed = 0.10 + (i % 4) * 0.04,
            off = (i * 0.173) % 1,
        }
    end

    local glow = Instance.new("Frame", Header)
    glow.BackgroundColor3 = Accent
    glow.BackgroundTransparency = 0.3
    glow.BackgroundTransparency = 0.9
    glow.BorderSizePixel = 0
    glow.AnchorPoint = Vector2.new(0.5, 0.5)
    glow.Position = UDim2.new(0.5, 0, 0, 42)
    glow.Size = UDim2.new(0, 84, 0, 84)
    glow.ZIndex = 4
    corner(glow, 0).CornerRadius = UDim.new(0.5, 0)

    local K = 2.1
    local group = Instance.new("Frame", Header)
    group.BackgroundTransparency = 1
    group.AnchorPoint = Vector2.new(0.5, 0.5)
    group.Position = UDim2.new(0.5, 0, 0, 42)
    group.Size = UDim2.new(0, 20 * K, 0, 24 * K)
    group.ZIndex = 5

    local function shape(px, py, sx, sy, rot, col, rad, z, centered)
        local f = Instance.new("Frame", group)
        f.BackgroundColor3 = col
        f.BackgroundTransparency = 0
        f.BorderSizePixel = 0
        f.AnchorPoint = centered and Vector2.new(0.5, 0.5) or Vector2.new(0, 0)
        f.Position = UDim2.new(0, px * K, 0, py * K)
        f.Size = UDim2.new(0, sx * K, 0, sy * K)
        f.Rotation = rot
        f.ZIndex = z
        corner(f, rad * K)
        return f
    end

    local dark = Color3.fromRGB(8, 8, 8)
    local outerTop = shape(0, 0, 20, 15, 0, Accent, 4, 5, false)
    local outerTip = shape(10, 14, 14, 14, 45, Accent, 2, 5, true)
    shape(2, 2, 16, 11, 0, dark, 3, 6, false)
    shape(10, 13, 11, 11, 45, dark, 2, 6, true)
    local armL = shape(7.9, 11, 2.4, 9, -25, Accent, 1, 7, true)
    local armR = shape(12.1, 11, 2.4, 9, 25, Accent, 1, 7, true)

    local Title = lbl(Header, "Brookhaven Panel", 22, TextHi, Enum.Font.SourceSansBold, Enum.TextXAlignment.Center)
    Title.AnchorPoint = Vector2.new(0.5, 0)
    Title.Position = UDim2.new(0.5, 0, 0, 78)
    Title.Size = UDim2.new(1, 0, 0, 26)
    Title.ZIndex = 6

    local tg = Instance.new("UIGradient", Title)
    tg.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, TextHi),
        ColorSequenceKeypoint.new(0.42, TextHi),
        ColorSequenceKeypoint.new(0.5, Accent),
        ColorSequenceKeypoint.new(0.58, TextHi),
        ColorSequenceKeypoint.new(1, TextHi),
    })
    tg.Offset = Vector2.new(-1, 0)
    TweenService:Create(tg,
        TweenInfo.new(2.4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, false, 1.2),
        { Offset = Vector2.new(1, 0) }):Play()

    local Sub = lbl(Header, "Version 2.0", 11, Accent, Enum.Font.SourceSansBold, Enum.TextXAlignment.Center)
    Sub.AnchorPoint = Vector2.new(0.5, 0)
    Sub.Position = UDim2.new(0.5, 0, 0, 107)
    Sub.Size = UDim2.new(1, 0, 0, 16)
    Sub.ZIndex = 6

    -- animation loop (only works while the tab is open)
    task.spawn(function()
        local t = 0
        while Header.Parent do
            t += RunService.Heartbeat:Wait()
            if CreditsPage.Visible then
                local wave = math.sin(t * 2.2)
                local w = (wave + 1) / 2
                group.Position = UDim2.new(0.5, 0, 0, 42 + wave * 2.5)
                local c = AccentDim:Lerp(Accent, 0.6 + 0.4 * w)
                outerTop.BackgroundColor3 = c
                outerTop.BackgroundTransparency = 0.6
                outerTip.BackgroundColor3 = c
                outerTip.BackgroundTransparency = 0.6
                local e = Accent:Lerp(Color3.new(1, 1, 1), w * 0.75)
                armL.BackgroundColor3 = e
                armL.BackgroundTransparency = 0.6
                armR.BackgroundColor3 = e
                armR.BackgroundTransparency = 0.6
                local s = 78 + 14 * w
                glow.Size = UDim2.new(0, s, 0, s)
                glow.BackgroundTransparency = 0.94 - 0.12 * w
                for _, pt in ipairs(particles) do
                    local ph = (t * pt.speed + pt.off) % 1
                    pt.f.Position = UDim2.new(pt.x, 0, 1 - ph, 0)
                    pt.f.BackgroundTransparency = 0.25 + 0.75 * (1 - math.sin(ph * math.pi))
                end
            end
        end
    end)

    -- divider
    local Div = Instance.new("Frame", CreditsPage)
    Div.LayoutOrder = 2
    Div.BackgroundColor3 = Color3.new(1, 1, 1)
    Div.BackgroundTransparency = 0.6
    Div.BorderSizePixel = 0
    Div.Size = UDim2.new(1, -40, 0, 2)
    Div.ZIndex = 4
    local dg = Instance.new("UIGradient", Div)
    dg.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Accent),
        ColorSequenceKeypoint.new(0.5, AccentDim),
        ColorSequenceKeypoint.new(1, Accent),
    })
    dg.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0.15),
        NumberSequenceKeypoint.new(1, 1),
    })

    -- credit cards
    local introScales = {}

    local function makeCard(order, title, subtitle, chips)
        local c = Instance.new("Frame", CreditsPage)
        c.LayoutOrder = order
        c.BackgroundColor3 = Panel
        c.BackgroundTransparency = 0.6
        c.BorderSizePixel = 0
        c.Size = UDim2.new(1, 0, 0, 60)
        c.ZIndex = 4
        corner(c, 12)
        stroke(c, StrokeCol, 1, 0.4)

        local bar = Instance.new("Frame", c)
        bar.BackgroundColor3 = Accent
        bar.BackgroundTransparency = 0.3
        bar.BorderSizePixel = 0
        bar.Position = UDim2.new(0, 0, 0, 10)
        bar.Size = UDim2.new(0, 3, 1, -20)
        bar.ZIndex = 5
        corner(bar, 3)

        local chipCount = chips and #chips or 0
        local reserve = chipCount > 0 and (chipCount * 64 + 14) or 14

        local t = lbl(c, title, 15, TextHi)
        t.Position = UDim2.new(0, 18, 0, 10)
        t.Size = UDim2.new(1, -18 - reserve, 0, 20)
        t.ZIndex = 5

        local s = lbl(c, subtitle, 10, TextMid, Enum.Font.SourceSans)
        s.Position = UDim2.new(0, 18, 0, 34)
        s.Size = UDim2.new(1, -18 - reserve, 0, 14)
        s.ZIndex = 5

        for i, name in ipairs(chips or {}) do
            local chip = Instance.new("TextLabel", c)
            chip.BackgroundColor3 = BLACK
            chip.BackgroundTransparency = 0.6
            chip.BorderSizePixel = 0
            chip.AnchorPoint = Vector2.new(1, 0.5)
            chip.Position = UDim2.new(1, -14 - (chipCount - i) * 64, 0.5, 0)
            chip.Size = UDim2.new(0, 58, 0, 24)
            chip.Font = Enum.Font.SourceSansBold
            chip.Text = name
            chip.TextColor3 = Accent
            chip.TextSize = 12
            chip.ZIndex = 5
            corner(chip, 8)
            stroke(chip, AccentDim, 1, 0.3)
        end

        local sc = Instance.new("UIScale", c)
        table.insert(introScales, sc)
        return c
    end

    makeCard(3, "Made by Johan", "Creator of Brookhaven Panel", { "Coder", "Design" })
    makeCard(4, "Ai Assistant", "Powered by Johan AI", { "AI" })
    makeCard(5, "Fyy Community", "Thanks for the support and feedback")
    makeCard(6, "You", "Thank you for using Brookhaven Panel")

    local Foot = lbl(CreditsPage, "Brookhaven Panel", 10, TextLo,
        Enum.Font.SourceSans, Enum.TextXAlignment.Center)
    Foot.LayoutOrder = 10
    Foot.Size = UDim2.new(1, 0, 0, 18)
    Foot.ZIndex = 4

    -- cards pop in one after another every time the tab opens
    local function playIntro()
        for i, sc in ipairs(introScales) do
            sc.Scale = 0.85
            task.delay(0.12 + (i - 1) * 0.09, function()
                if sc.Parent then
                    TweenService:Create(sc,
                        TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
                        { Scale = 1 }):Play()
                end
            end)
        end
    end
    CreditsPage:GetPropertyChangedSignal("Visible"):Connect(function()
        if CreditsPage.Visible then playIntro() end
    end)
end
    end)
    if not okPage or not CreditsPage then
        CreditsPage = failedPage("Credits", errPage)
    end
    -- opened from a title-bar button, so it is a page of its own (like Info)
    CreditsPage.Parent = win
    CreditsPage.Position = UDim2.new(0, 0, 0, 21)
    CreditsPage.Size = UDim2.new(1, 0, 0, 260)
    CreditsPage.ZIndex = 7
    subPages.credits = CreditsPage
end

---------------------------------------------------------------------
-- Tabs: Home - Players - Chat - Protections
---------------------------------------------------------------------
local function addPageTab(key, title, page)
	local tab = make("TextButton", {
		Name = title .. "Tab",
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.75,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 1),
		Size = UDim2.new(0, 70, 0, 18),
		Font = Enum.Font.SourceSansBold,
		Text = title,
		TextColor3 = WHITE,
		TextSize = 16,
		TextStrokeColor3 = BLACK,
		TextStrokeTransparency = 0.75,
		ZIndex = 8,
	}, winTabs)
	extraPages[key] = { page = page, tab = tab }
	bind(tab.Activated, function()
		mode = key
		pageToken += 1
		applyVisibility()
	end)
	return tab
end

local chatTab = addPageTab("chat", "Chat", ChatPage)
local protectTab = addPageTab("protect", "Defense", ProtectionsPage)
local sbTab = addPageTab("scriptblox", "ScriptBlox", SBloxPage)
local cmdTab = addPageTab("commands", "Commands", CommandsPage)
local visualTab = addPageTab("visual", "Character", VisualPage)
local aiTab = addPageTab("ai", "Ai", AiPage)
local settingsTab

---------------------------------------------------------------------
-- HOME sections (Welcome Back, Overview, Streamer Mode, Server, Changelog) + SETTINGS tab
-- (the same ones as the ResoHub panel, built natively for Brookhaven)
---------------------------------------------------------------------
do
	local env = (getgenv and getgenv()) or _G
	local TeleportService = game:GetService("TeleportService")
	local DD_BG = Color3.fromRGB(18, 18, 18)
	local DD_STROKE = Color3.fromRGB(55, 55, 55)
	local DD_HOVER = Color3.fromRGB(40, 40, 40)
	local BUILD = "v1.0"
	local SCRIPT_NAME = "Brookhaven Panel"

	------------------------------------------------------------------ saved settings
	local SAVE_FILE = "BrookhavenPanel_ui.json"
	local S = {
		notifMaster = true, notifSide = "Right", notifTime = 2.5,
		showAdminButton = true, unlockMouse = false, scale = "100%",
		panelKey = "Comma",
		streamerScope = "only You", streamerNick = "redacted",
		hopSort = "Smallest", hopMin = 0, hopMax = 100, hopFull = false,
	}
	do
		local ok, data = pcall(function()
			if isfile and readfile and isfile(SAVE_FILE) then
				return HttpService:JSONDecode(readfile(SAVE_FILE))
			end
		end)
		if ok and type(data) == "table" then
			for k, v in pairs(data) do
				if S[k] ~= nil and type(v) == type(S[k]) then S[k] = v end
			end
		end
	end
	local function save()
		pcall(function()
			if writefile then writefile(SAVE_FILE, HttpService:JSONEncode(S)) end
		end)
	end
	local function applyNotifySettings()
		env.BH_NOTIFY_MASTER = S.notifMaster
		env.BH_NOTIFY_SIDE = S.notifSide
		env.BH_NOTIFY_TIME = S.notifTime
	end
	applyNotifySettings()
	if S.panelKey and Enum.KeyCode[S.panelKey] then ADMIN_OPEN_KEY = Enum.KeyCode[S.panelKey] end

	------------------------------------------------------------------ small UI toolkit
	local order = 0
	local function nextOrder() order += 1 return order end
	local boxOrder = 0

	local function body(box)
		local pad = Instance.new("UIPadding", box)
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 8)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
		local lay = Instance.new("UIListLayout", box)
		lay.Padding = UDim.new(0, 6)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
	end
	local function groupbox(column, title)
		boxOrder += 1
		local box = make("Frame", {
			Name = title, BackgroundColor3 = BLACK, BackgroundTransparency = 0.6, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = boxOrder, ZIndex = 4,
		}, column)
		Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)
		body(box)
		local head = lbl(box, title, 14, TextHi)
		head.Size = UDim2.new(1, 0, 0, 18)
		head.LayoutOrder = -2
		head.ZIndex = 5
		make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.85, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 1), LayoutOrder = -1, ZIndex = 5 }, box)
		return box
	end
	local function tabbox(column, title, names)
		local box = groupbox(column, title)
		local bar = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 0, ZIndex = 5 }, box)
		local barLay = Instance.new("UIListLayout", bar)
		barLay.FillDirection = Enum.FillDirection.Horizontal
		barLay.Padding = UDim.new(0, 4)
		local tabs, buttons = {}, {}
		for i, name in ipairs(names) do
			local b = make("TextButton", {
				BackgroundColor3 = BLACK, BackgroundTransparency = i == 1 and 0.3 or 0.7, BorderSizePixel = 0,
				Size = UDim2.new(1 / #names, -4 + 4 / #names, 1, 0), Font = Enum.Font.SourceSansBold, Text = name,
				TextColor3 = i == 1 and WHITE or TextMid, TextSize = 14, AutoButtonColor = false, LayoutOrder = i, ZIndex = 6,
			}, bar)
			Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
			local holder = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Visible = i == 1, ZIndex = 5 }, box)
			local l = Instance.new("UIListLayout", holder)
			l.Padding = UDim.new(0, 6)
			l.SortOrder = Enum.SortOrder.LayoutOrder
			tabs[name] = holder
			buttons[name] = b
			bind(b.Activated, function()
				for n, h in pairs(tabs) do
					h.Visible = n == name
					buttons[n].BackgroundTransparency = n == name and 0.3 or 0.7
					buttons[n].TextColor3 = n == name and WHITE or TextMid
				end
			end)
		end
		return tabs, box
	end
	local function addLabel(box, text, size, color)
		local l = lbl(box, text, size or 12, color or TextMid, Enum.Font.SourceSans)
		l.TextWrapped = true
		l.TextTruncate = Enum.TextTruncate.None
		l.RichText = true
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.Size = UDim2.new(1, 0, 0, 16)
		l.LayoutOrder = nextOrder()
		l.ZIndex = 5
		return l
	end
	local function addDivider(box, text)
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, text and 16 or 6), LayoutOrder = nextOrder(), ZIndex = 5 }, box)
		make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.85, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 1), ZIndex = 5 }, row)
		if text then
			local t = lbl(row, text, 11, TextMid, Enum.Font.SourceSansBold, Enum.TextXAlignment.Center)
			t.AutomaticSize = Enum.AutomaticSize.X
			t.AnchorPoint = Vector2.new(0.5, 0.5)
			t.Position = UDim2.new(0.5, 0, 0.5, 0)
			t.Size = UDim2.new(0, 0, 1, 0)
			t.BackgroundTransparency = 0
			t.BackgroundColor3 = Color3.fromRGB(14, 14, 14)
			t.ZIndex = 6
			local p = Instance.new("UIPadding", t) p.PaddingLeft, p.PaddingRight = UDim.new(0, 4), UDim.new(0, 4)
		end
		return row
	end
	local function addToggle(box, caption, default, onChange)
		local row = make("TextButton", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Text = "",
			AutoButtonColor = false, LayoutOrder = nextOrder(), ZIndex = 5 }, box)
		local check = make("Frame", { BackgroundColor3 = DD_BG, BackgroundTransparency = 0.1, BorderSizePixel = 0,
			Position = UDim2.new(0, 0, 0.5, -8), Size = UDim2.new(0, 16, 0, 16), ZIndex = 6 }, row)
		Instance.new("UICorner", check).CornerRadius = UDim.new(0, 4)
		make("UIStroke", { Color = DD_STROKE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, check)
		local mark = make("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0, 10, 0, 10), ZIndex = 7 }, check)
		Instance.new("UICorner", mark).CornerRadius = UDim.new(0, 2)
		local cap = lbl(row, caption, 12, TextHi)
		cap.Position = UDim2.new(0, 22, 0, 0)
		cap.Size = UDim2.new(1, -22, 1, 0)
		cap.ZIndex = 6
		local state = { value = default and true or false, cap = cap }
		local function paint()
			mark.Visible = state.value
			cap.TextColor3 = state.value and TextHi or TextMid
		end
		function state:Set(v, silent)
			state.value = v and true or false
			paint()
			if not silent and onChange then task.spawn(onChange, state.value) end
		end
		paint()
		bind(row.Activated, function() state:Set(not state.value) end)
		return state
	end
	local function addSlider(box, caption, min, max, default, onChange, decimals, suffix)
		decimals = decimals or 0
		suffix = suffix or ""
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = nextOrder(), ZIndex = 5 }, box)
		local cap = lbl(row, caption, 12, TextMid, Enum.Font.SourceSans)
		cap.Size = UDim2.new(1, 0, 0, 14)
		cap.ZIndex = 6
		local track = make("TextButton", {
			BackgroundColor3 = DD_BG, BackgroundTransparency = 0.1, BorderSizePixel = 0,
			Position = UDim2.new(0, 0, 0, 16), Size = UDim2.new(1, 0, 0, 18), AutoButtonColor = false, Text = "", ZIndex = 6,
		}, row)
		Instance.new("UICorner", track).CornerRadius = UDim.new(0, 4)
		make("UIStroke", { Color = DD_STROKE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, track)
		local fill = make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.75, BorderSizePixel = 0,
			Size = UDim2.new(0, 0, 1, 0), ZIndex = 7 }, track)
		Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 4)
		local valueLbl = lbl(track, "", 12, WHITE, nil, Enum.TextXAlignment.Center)
		valueLbl.Size = UDim2.new(1, 0, 1, 0)
		valueLbl.ZIndex = 8
		local mult = 10 ^ decimals
		local function fmt(v)
			if decimals == 0 then return tostring(math.floor(v + 0.5)) end
			return string.format("%." .. decimals .. "f", v)
		end
		local function show(v)
			local rel = max > min and (v - min) / (max - min) or 0
			fill.Size = UDim2.new(math.clamp(rel, 0, 1), 0, 1, 0)
			valueLbl.Text = fmt(v) .. "/" .. fmt(max) .. suffix
		end
		show(default)
		local dragging = false
		local function setFromX(x)
			local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
			local v = math.floor((min + (max - min) * rel) * mult + 0.5) / mult
			show(v)
			if onChange then onChange(v) end
		end
		bind(track.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				setFromX(input.Position.X)
			end
		end)
		bind(UserInputService.InputChanged, function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				setFromX(input.Position.X)
			end
		end)
		bind(UserInputService.InputEnded, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
		return row
	end
	local function addButton(box, caption, onClick)
		local btn = make("TextButton", {
			BackgroundColor3 = DD_BG, BackgroundTransparency = 0.1, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 22), Font = Enum.Font.SourceSansBold, Text = caption,
			TextColor3 = WHITE, TextSize = 14, AutoButtonColor = false, LayoutOrder = nextOrder(), ZIndex = 6,
		}, box)
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)
		make("UIStroke", { Color = DD_STROKE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
		bind(btn.MouseEnter, function() btn.BackgroundColor3 = DD_HOVER end)
		bind(btn.MouseLeave, function() btn.BackgroundColor3 = DD_BG end)
		bind(btn.Activated, function() if onClick then onClick(btn) end end)
		return btn
	end
	local function addButtonPair(box, a, fa, b, fb)
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = nextOrder(), ZIndex = 5 }, box)
		local l1 = addButton(row, a, fa) l1.Size = UDim2.new(0.5, -3, 1, 0)
		local l2 = addButton(row, b, fb) l2.Size = UDim2.new(0.5, -3, 1, 0) l2.Position = UDim2.new(0.5, 3, 0, 0)
		return row
	end
	-- asks for a second click within 3 seconds before running (like ResoHub's double-click buttons)
	local function addConfirmButton(box, caption, onClick)
		local pending = false
		local btn
		btn = addButton(box, caption, function()
			if pending then
				pending = false
				btn.Text = caption
				onClick()
				return
			end
			pending = true
			btn.Text = "Click again to confirm"
			task.delay(3, function()
				if pending and btn.Parent then pending = false btn.Text = caption end
			end)
		end)
		return btn
	end
	local function addInput(box, caption, placeholder, default, onDone)
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = nextOrder(), ZIndex = 5 }, box)
		local cap = lbl(row, caption, 12, TextMid, Enum.Font.SourceSans)
		cap.Size = UDim2.new(1, 0, 0, 14)
		cap.ZIndex = 6
		local tb = make("TextBox", {
			BackgroundColor3 = DD_BG, BackgroundTransparency = 0.1, BorderSizePixel = 0, ClearTextOnFocus = false,
			Position = UDim2.new(0, 0, 0, 16), Size = UDim2.new(1, 0, 0, 22), Font = Enum.Font.SourceSans,
			Text = default or "", PlaceholderText = placeholder or "", PlaceholderColor3 = TextLo, TextColor3 = WHITE,
			TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
		}, row)
		Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 4)
		make("UIStroke", { Color = DD_STROKE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, tb)
		local p = Instance.new("UIPadding", tb) p.PaddingLeft = UDim.new(0, 6)
		bind(tb.FocusLost, function() if onDone then onDone(tb.Text) end end)
		return tb
	end
	-- "dropdown": click to go to the next choice
	local function addCycle(box, caption, values, default, onChange)
		local idx = table.find(values, default) or 1
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = nextOrder(), ZIndex = 5 }, box)
		local cap = lbl(row, caption, 12, TextMid, Enum.Font.SourceSans)
		cap.Size = UDim2.new(1, 0, 0, 14)
		cap.ZIndex = 6
		local btn = make("TextButton", {
			BackgroundColor3 = DD_BG, BackgroundTransparency = 0.1, BorderSizePixel = 0,
			Position = UDim2.new(0, 0, 0, 16), Size = UDim2.new(1, 0, 0, 22), Font = Enum.Font.SourceSansBold,
			TextColor3 = WHITE, TextSize = 14, AutoButtonColor = false, ZIndex = 6, Text = "",
		}, row)
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)
		make("UIStroke", { Color = DD_STROKE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
		local function paint() btn.Text = tostring(values[idx]) .. "   >" end
		paint()
		bind(btn.Activated, function()
			idx = idx % #values + 1
			paint()
			if onChange then onChange(values[idx]) end
		end)
		return { Set = function(_, v) idx = table.find(values, v) or idx paint() end }
	end

	local function twoColumns(parent, layoutOrder)
		local cols = make("Frame", { Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = layoutOrder or 10, ZIndex = 3 }, parent)
		local lay = Instance.new("UIListLayout", cols)
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.Padding = UDim.new(0, 6)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		local function column(o)
			local c = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.5, -3, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = o, ZIndex = 3 }, cols)
			local l = Instance.new("UIListLayout", c)
			l.Padding = UDim.new(0, 6)
			l.SortOrder = Enum.SortOrder.LayoutOrder
			return c
		end
		return cols, column(1), column(2)
	end

	local function goTab(key)
		mode = key
		pageToken += 1
		applyVisibility()
	end

	------------------------------------------------------------------ session numbers shared by Home + Usage
	local hops = 0
	local hopLabel
	local function hopHttp(url)
		local ok, res = pcall(function() return game:HttpGet(url) end)
		if ok and type(res) == "string" and res ~= "" then return res end
		local req = (syn and syn.request) or request or http_request or (http and http.request)
		if req then
			local ok2, r = pcall(req, { Url = url, Method = "GET" })
			if ok2 and type(r) == "table" and r.Body then return r.Body end
		end
		return nil
	end
	local function rejoin()
		if #Players:GetPlayers() <= 1 then
			pcall(function() TeleportService:Teleport(game.PlaceId, localPlayer) end)
		else
			pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, localPlayer) end)
		end
	end
	local hopping = false
	local function serverHop()
		if hopping then return end
		hopping = true
		showToast("Server-hop", "Looking for a server...", "info")
		task.spawn(function()
			local candidates = {}
			local cursor = ""
			local dir = S.hopSort == "Largest" and "Desc" or "Asc"
			for _ = 1, 4 do
				local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=100%s")
					:format(game.PlaceId, dir, cursor ~= "" and ("&cursor=" .. cursor) or "")
				local bodyText = hopHttp(url)
				if not bodyText then break end
				local ok, data = pcall(function() return HttpService:JSONDecode(bodyText) end)
				if not ok or type(data) ~= "table" then break end
				for _, sv in ipairs(data.data or {}) do
					if sv.id ~= game.JobId
						and (S.hopFull or (sv.playing or 0) < (sv.maxPlayers or 0))
						and (sv.playing or 0) >= math.min(S.hopMin, S.hopMax)
						and (sv.playing or 0) <= math.max(S.hopMin, S.hopMax) then
						table.insert(candidates, sv)
					end
				end
				cursor = data.nextPageCursor or ""
				if #candidates >= 10 or cursor == "" then break end
			end
			if #candidates == 0 then
				showToast("Server-hop", "No server found with these settings", "error")
				hopping = false
				return
			end
			local pick = S.hopSort == "Random" and candidates[math.random(#candidates)] or candidates[1]
			hops += 1
			if hopLabel then hopLabel.Text = ("Server hops: <b>%d</b>"):format(hops) end
			showToast("Server-hop", ("Joining a server with %d players"):format(pick.playing or 0), "success")
			local ok = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pick.id, localPlayer) end)
			if not ok then showToast("Server-hop", "Teleport failed", "error") end
			task.delay(5, function() hopping = false end)
		end)
	end

	------------------------------------------------------------------ Streamer Mode (hides names on screen)
	local streamer = { on = false }
	local streamOrig = {} -- [textObject] = { original, replaced }
	local function esc(str) return (str:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
	local function streamTargets()
		if S.streamerScope == "Everyone" then return Players:GetPlayers() end
		return { localPlayer }
	end
	local function streamName(index)
		local nick = S.streamerNick ~= "" and S.streamerNick or "redacted"
		return S.streamerScope == "Everyone" and (nick .. index) or nick
	end
	local function streamRestore()
		for obj, info in pairs(streamOrig) do
			if obj.Parent and obj.Text == info[2] then pcall(function() obj.Text = info[1] end) end
			streamOrig[obj] = nil
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
			if hum then pcall(function() hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer end) end
		end
	end
	local function streamScan()
		local list = {}
		for i, plr in ipairs(streamTargets()) do
			table.insert(list, { plr.DisplayName, streamName(i) })
			table.insert(list, { plr.Name, streamName(i) })
			local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
			if hum then pcall(function() hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end) end
		end
		table.sort(list, function(a, b) return #a[1] > #b[1] end)
		local roots = { playerGui }
		pcall(function() table.insert(roots, CoreGui) end)
		for _, root in ipairs(roots) do
			for _, obj in ipairs(root:GetDescendants()) do
				if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" then
					local text = obj.Text
					local info = streamOrig[obj]
					if info and text == info[2] then
						-- already replaced
					else
						local newText = text
						for _, pair in ipairs(list) do
							if pair[1] ~= "" and newText:find(pair[1], 1, true) then
								newText = newText:gsub(esc(pair[1]), (pair[2]:gsub("%%", "%%%%")))
							end
						end
						if newText ~= text then
							streamOrig[obj] = { info and info[1] or text, newText }
							pcall(function() obj.Text = newText end)
						end
					end
				end
			end
		end
	end
	task.spawn(function()
		while win.Parent do
			if streamer.on then pcall(streamScan) end
			task.wait(1)
		end
	end)
	table.insert(extraCleanups, function() streamer.on = false pcall(streamRestore) end)

	------------------------------------------------------------------ HOME sections
	local okHome, errHome = pcall(function()
		local extra = make("Frame", { Name = "HomeExtras", BackgroundTransparency = 1, Position = UDim2.new(0, 5, 0, 196),
			Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 7 }, homePage)
		local _, left, right = twoColumns(extra)
		local function fitHome()
			local sc = win:FindFirstChildOfClass("UIScale")
			local scale = sc and sc.Scale or 1
			homePage.CanvasSize = UDim2.new(0, 0, 0, 196 + extra.AbsoluteSize.Y / math.max(scale, 0.1) + 12)
		end
		bind(extra:GetPropertyChangedSignal("AbsoluteSize"), fitHome)

		-- Welcome Back
		local welcome = groupbox(left, "Welcome Back")
		local avatarRow = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 76), LayoutOrder = nextOrder(), ZIndex = 5 }, welcome)
		make("ImageLabel", {
			BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.new(0, 76, 0, 76), ZIndex = 6, ScaleType = Enum.ScaleType.Fit,
			Image = ("rbxthumb://type=AvatarBust&id=%d&w=180&h=180"):format(localPlayer.UserId),
		}, avatarRow)
		local hour = tonumber(os.date("%H")) or 12
		local greeting = hour >= 5 and hour < 12 and "morning" or hour >= 12 and hour < 17 and "afternoon"
			or hour >= 17 and hour < 21 and "evening" or "night"
		addLabel(welcome, "<b>" .. SCRIPT_NAME .. " " .. BUILD .. "</b>", 18, TextHi)
		addLabel(welcome, ("Good %s, <b>%s</b>."):format(greeting, localPlayer.DisplayName))
		addDivider(welcome, "Quick Access")
		addButtonPair(welcome, "Players", function() goTab("players") end, "Settings", function() goTab("settings") end)

		-- Streamer Mode
		local sm = groupbox(left, "Streamer Mode")
		addToggle(sm, "Disabled", false, function(v)
			streamer.on = v
			if not v then pcall(streamRestore) end
		end)
		do
			-- the toggle caption switches between Disabled / Enabled
			local toggleRow = sm:FindFirstChildWhichIsA("TextButton")
			local capLabel = toggleRow and toggleRow:FindFirstChildWhichIsA("TextLabel")
			if toggleRow and capLabel then
				bind(toggleRow.Activated, function()
					task.defer(function() capLabel.Text = streamer.on and "Enabled" or "Disabled" end)
				end)
			end
		end
		addLabel(sm, "Hides player names on screen with generic replacements")
		addCycle(sm, "Affects", { "only You", "Everyone" }, S.streamerScope, function(v)
			S.streamerScope = v
			save()
			pcall(streamRestore)
		end)
		addInput(sm, "Nickname", "redacted", S.streamerNick, function(text)
			S.streamerNick = text ~= "" and text or "redacted"
			save()
			pcall(streamRestore)
		end)

		-- Changelog
		local changelog = groupbox(left, "Changelog")
		addLabel(changelog, [[<b>]] .. SCRIPT_NAME .. " " .. BUILD .. [[</b>
• Home: Welcome Back, Overview, Streamer Mode, Server and Changelog
• New Settings tab (menu key, display scale, notifications)
• Server-hop with sort, player limits and full servers
• Notifications: one style, choose the side
• Defense, Visual, Ai, ScriptBlox, Chat and Commands tabs

<b>Changed</b>
• Old black notifications replaced by the new ones
• Tabs resized so everything fits]], 14, TextMid)

		-- Overview: Session / License / Usage
		local overview = tabbox(right, "Overview", { "Session", "License", "Usage" })
		do
			local session, license, usage = overview.Session, overview.License, overview.Usage
			local cardHolder = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 100), LayoutOrder = nextOrder(), ZIndex = 5 }, session)
			local card = make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, ZIndex = 6,
				Image = ("rbxthumb://type=GameIcon&id=%d&w=512&h=512"):format(game.GameId) }, cardHolder)
			Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
			local gameName = addLabel(session, "<b>Brookhaven</b>", 14, TextHi)
			task.spawn(function()
				local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
				if ok and info and info.Name then gameName.Text = "<b>" .. tostring(info.Name):gsub("<", "") .. "</b>" end
			end)
			addLabel(session, "Build: <b>" .. BUILD .. "</b>")
			addDivider(session, "This Session")
			local timeLbl = addLabel(session, "Local time: <b>00:00</b>")
			local spentLbl = addLabel(session, "Session time: <b>0m 0s</b>")
			local playersLbl = addLabel(session, "Server players: <b>0/0</b>")
			local protLbl = addLabel(session, "Protections on: <b>0</b>")

			addLabel(license, ("Licensed to: <b>%s</b>"):format(localPlayer.DisplayName))
			addLabel(license, ("User ID: <b>%d</b>"):format(localPlayer.UserId))
			addDivider(license, "License")
			addLabel(license, "Status: <b>Active</b>")
			addLabel(license, "Script: <b>" .. SCRIPT_NAME .. "</b>")
			addLabel(license, "Build: <b>" .. BUILD .. "</b>")

			addDivider(usage, "This Session")
			addLabel(usage, ("Started at: <b>%s</b>"):format(os.date("%H:%M")))
			hopLabel = addLabel(usage, "Server hops: <b>0</b>")
			addDivider(usage, "Script")
			addLabel(usage, "Build: <b>" .. BUILD .. "</b>")
			addLabel(usage, "Interface: <b>" .. SCRIPT_NAME .. " UI</b>")

			task.spawn(function()
				while win.Parent do
					local spent = os.time() - sessionStart
					timeLbl.Text = ("Local time: <b>%s</b>"):format(os.date("%H:%M"))
					spentLbl.Text = ("Session time: <b>%dm %ds</b>"):format(spent // 60, spent % 60)
					playersLbl.Text = ("Server players: <b>%d/%d</b>"):format(#Players:GetPlayers(), Players.MaxPlayers)
					local on = 0
					for _, v in pairs(Shared.protections.states or {}) do if v then on += 1 end end
					protLbl.Text = ("Protections on: <b>%d</b>"):format(on)
					task.wait(1)
				end
			end)
		end

		-- Server: Actions / Server-hop
		local server = tabbox(right, "Server", { "Actions", "Server-hop" })
		do
			local actions, hop = server.Actions, server["Server-hop"]
			addConfirmButton(actions, "Unload Script", function()
				if _G.KCoreCleanup then pcall(_G.KCoreCleanup) end
			end)
			addConfirmButton(actions, "Rejoin", rejoin)
			addButton(actions, "Server-hop", serverHop)

			addCycle(hop, "Sort", { "Smallest", "Largest", "Random" }, S.hopSort, function(v) S.hopSort = v save() end)
			addSlider(hop, "Min players", 0, 100, S.hopMin, function(v) S.hopMin = v save() end)
			addSlider(hop, "Max players", 1, 100, S.hopMax, function(v) S.hopMax = v save() end)
			addToggle(hop, "Include full servers", S.hopFull, function(v) S.hopFull = v save() end)
			addButton(hop, "Server-hop", serverHop)
		end
		task.defer(fitHome)
	end)
	if not okHome then toast("Home sections error: " .. tostring(errHome), true) end

	------------------------------------------------------------------ SETTINGS tab
	local okSet, errSet = pcall(function()
		local page = make("ScrollingFrame", {
			Name = "SettingsPage", BackgroundTransparency = 1, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 1, 0), CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
			ScrollBarImageColor3 = Accent, ScrollingDirection = Enum.ScrollingDirection.Y,
			Visible = false, ZIndex = 3,
		}, Content)
		local lay = Instance.new("UIListLayout", page)
		lay.Padding = UDim.new(0, 6)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		local pad = Instance.new("UIPadding", page)
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 10)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 4), UDim.new(0, 8)
		local _, left, right = twoColumns(page)

		-- Menu
		local menu = groupbox(left, "Menu")
		do
			local listening = false
			local keyBtn
			local function paint() keyBtn.Text = "Panel key:  [" .. tostring(ADMIN_OPEN_KEY.Name) .. "]" end
			keyBtn = addButton(menu, "", function()
				if listening then return end
				listening = true
				keyBtn.Text = "Press a key... (Esc = cancel)"
				local conn
				conn = UserInputService.InputBegan:Connect(function(input)
					if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
					conn:Disconnect()
					if input.KeyCode ~= Enum.KeyCode.Escape then
						ADMIN_OPEN_KEY = input.KeyCode
						S.panelKey = input.KeyCode.Name
						save()
					end
					listening = false
					paint()
				end)
			end)
			paint()
		end
		addLabel(menu, "Click the key button, then press the key that opens / closes the panel.")
		addToggle(menu, "Show Admin button", S.showAdminButton, function(v)
			S.showAdminButton = v
			save()
			local b = screenGui and screenGui:FindFirstChild("AdminButton")
			if b then b.Visible = v end
		end)
		addDivider(menu, "Mouse")
		local mouseToggle = addToggle(menu, "Unlock Mouse", S.unlockMouse, function(v) S.unlockMouse = v save() end)
		bind(RunService.RenderStepped, function()
			if S.unlockMouse then pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.Default end) end
		end)

		-- Display
		local display = groupbox(left, "Display")
		addDivider(display, "Scale")
		addCycle(display, "UI Scale", { "50%", "75%", "100%", "125%", "150%", "175%", "200%" }, S.scale, function(v)
			S.scale = v
			uiScaleMult = (tonumber((v:gsub("%%", ""))) or 100) / 100
			save()
			resizeAll()
		end)
		addButton(display, "Reset to Default", function()
			S.scale = "100%"
			uiScaleMult = 1
			save()
			resizeAll()
			showToast("Display", "UI scale reset to 100%", "success")
		end)

		-- Notifications
		local notif = groupbox(right, "Notifications")
		addToggle(notif, "Master Switch", S.notifMaster, function(v)
			S.notifMaster = v
			applyNotifySettings()
			save()
		end)
		addDivider(notif, "Appearance")
		addCycle(notif, "Notification Side", { "Left", "Right" }, S.notifSide, function(v)
			S.notifSide = v
			applyNotifySettings()
			save()
		end)
		addSlider(notif, "Duration", 1, 8, S.notifTime, function(v)
			S.notifTime = v
			applyNotifySettings()
			save()
		end, 1, "s")
		addButton(notif, "Test notification", function()
			showToast("Notification", "This is how notifications look", "info")
		end)

		-- Interface
		local interface = groupbox(right, "Interface")
		addLabel(interface, "<b>" .. SCRIPT_NAME .. " " .. BUILD .. "</b>")
		addLabel(interface, "Settings are saved on this device and loaded the next time you run the script.")
		addButton(interface, "Reset all settings", function()
			S.notifMaster, S.notifSide, S.notifTime = true, "Right", 2.5
			S.scale, S.unlockMouse, S.showAdminButton = "100%", false, true
			uiScaleMult = 1
			applyNotifySettings()
			save()
			resizeAll()
			showToast("Settings", "Reset - re-run the script to refresh the Settings tab", "success")
		end)

		-- apply saved values on start
		uiScaleMult = (tonumber((S.scale:gsub("%%", ""))) or 100) / 100
		resizeAll()
		task.defer(function()
			local b = screenGui and screenGui:FindFirstChild("AdminButton")
			if b then b.Visible = S.showAdminButton end
		end)

		settingsTab = addPageTab("settings", "Settings", page)
	end)
	if not okSet then toast("Settings tab error: " .. tostring(errSet), true) end

	------------------------------------------------------------------ CHARACTER tab (was Visual): Player / Fov / Position / Extras
	local okChar, errChar = pcall(function()
		local page = VisualPage
		local P = { speed = nil, jump = nil, grav = nil, fov = nil, infJump = false, noclip = false, fly = false, flySpeed = 60, savedCF = nil }
		local gravOrig = workspace.Gravity
		local function getChar() return localPlayer.Character end
		local function getHum() local c = getChar() return c and c:FindFirstChildOfClass("Humanoid") end
		local function getRoot() local c = getChar() return c and c:FindFirstChild("HumanoidRootPart") end

		-- new page title; the old FREECAM card (mobile controls + status) moves to the bottom
		for _, child in ipairs(page:GetChildren()) do
			if child:IsA("TextLabel") then
				if child.Text == "VISUAL" then child.Text = "CHARACTER"
				elseif child.Text:find("Freecam", 1, true) then child.Text = "Player  •  Fov  •  Position  •  Extras" end
			elseif child:IsA("Frame") and child.LayoutOrder == 3 then
				child.LayoutOrder = 20
			end
		end
		local function pbox(title, layoutOrder)
			local b = groupbox(page, title)
			b.LayoutOrder = layoutOrder
			return b
		end

		-- keeps the chosen values in place (the game tends to reset them)
		bind(RunService.Heartbeat, function()
			local h = getHum()
			if h then
				if P.speed then h.WalkSpeed = P.speed end
				if P.jump then h.UseJumpPower = true h.JumpPower = P.jump end
			end
			if P.grav then workspace.Gravity = P.grav end
			if P.fov then workspace.CurrentCamera.FieldOfView = P.fov end
		end)

		-- Noclip (also the vehicle / seat you are sitting in)
		local noclipOrig = {}
		bind(RunService.Stepped, function()
			if not P.noclip then return end
			local c = getChar()
			if not c then return end
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("BasePart") and d.CanCollide then noclipOrig[d] = true d.CanCollide = false end
			end
			local h = getHum()
			local seat = h and h.SeatPart
			local model = seat and seat:FindFirstAncestorOfClass("Model")
			if model then
				for _, d in ipairs(model:GetDescendants()) do
					if d:IsA("BasePart") and d.CanCollide then noclipOrig[d] = true d.CanCollide = false end
				end
			end
		end)
		local function noclipOff()
			for part in pairs(noclipOrig) do
				if part.Parent then pcall(function() part.CanCollide = true end) end
				noclipOrig[part] = nil
			end
		end

		-- Infinite jump
		bind(UserInputService.JumpRequest, function()
			if P.infJump then
				local h = getHum()
				if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
			end
		end)

		-- Fly
		local flyBV, flyBG, flyConn
		local function stopFly()
			if flyConn then flyConn:Disconnect() flyConn = nil end
			if flyBV then flyBV:Destroy() flyBV = nil end
			if flyBG then flyBG:Destroy() flyBG = nil end
			local h = getHum()
			if h then h.PlatformStand = false end
		end
		local function startFly()
			local r, h = getRoot(), getHum()
			if not r or not h then
				showToast("Fly", "No character", "error")
				return false
			end
			stopFly()
			flyBV = Instance.new("BodyVelocity")
			flyBV.MaxForce = Vector3.new(1e9, 1e9, 1e9)
			flyBV.Velocity = Vector3.zero
			flyBV.Parent = r
			flyBG = Instance.new("BodyGyro")
			flyBG.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
			flyBG.P = 9e4
			flyBG.CFrame = r.CFrame
			flyBG.Parent = r
			h.PlatformStand = true
			flyConn = RunService.RenderStepped:Connect(function()
				local rr, hh = getRoot(), getHum()
				if not rr or not hh or not flyBV or not flyBV.Parent then return end
				local cam = workspace.CurrentCamera.CFrame
				local flatLook = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z)
				flatLook = flatLook.Magnitude > 0.01 and flatLook.Unit or Vector3.new(0, 0, -1)
				local flatRight = Vector3.new(cam.RightVector.X, 0, cam.RightVector.Z)
				flatRight = flatRight.Magnitude > 0.01 and flatRight.Unit or Vector3.new(1, 0, 0)
				local move = hh.MoveDirection
				local vel = (cam.LookVector * move:Dot(flatLook) + cam.RightVector * move:Dot(flatRight)) * P.flySpeed
				local up = 0
				if UserInputService:IsKeyDown(Enum.KeyCode.Space) then up += 1 end
				if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then up -= 1 end
				flyBV.Velocity = vel + Vector3.new(0, up * P.flySpeed, 0)
				flyBG.CFrame = cam
			end)
			return true
		end
		local flyToggle
		local function setFly(v)
			P.fly = v
			if v then
				if not startFly() then
					P.fly = false
					if flyToggle then flyToggle:Set(false, true) end
				end
			else
				stopFly()
			end
		end
		bind(localPlayer.CharacterAdded, function()
			if P.fly then task.delay(1, function() if P.fly then startFly() end end) end
		end)

		-- Player
		local player = pbox("Player", 3)
		addSlider(player, "Speed", 0, 300, 16, function(v) P.speed = v end)
		addSlider(player, "Jumppower", 0, 300, 50, function(v) P.jump = v end)
		addSlider(player, "Gravity", 0, 400, math.floor(gravOrig * 10 + 0.5) / 10, function(v) P.grav = v end, 1)
		addToggle(player, "Infinite jump", false, function(v) P.infJump = v end)
		addToggle(player, "Ultimate Noclip", false, function(v)
			P.noclip = v
			if not v then noclipOff() end
		end)

		-- Change Fov
		local fovBox = pbox("Change Fov", 4)
		local fovInput = addInput(fovBox, "Fov players", "Enter Fov Value (default:70)", "", nil)
		bind(fovInput:GetPropertyChangedSignal("Text"), function()
			local clean = (fovInput.Text:gsub("[^%d%.]", ""))
			if clean ~= fovInput.Text then fovInput.Text = clean end
		end)
		addButton(fovBox, "Adjust Fov", function()
			local n = math.clamp(tonumber(fovInput.Text) or 70, 1, 120)
			P.fov = n ~= 70 and n or nil
			workspace.CurrentCamera.FieldOfView = n
			showToast("Fov", ("Fov set to %s"):format(tostring(n)), "success")
		end)

		-- Custom Position
		local posBox = pbox("Custom Position", 5)
		local posLbl = addLabel(posBox, "Saved position: <b>none</b>")
		addButton(posBox, "Save Position", function()
			local r = getRoot()
			if not r then
				showToast("Position", "No character", "error")
				return
			end
			P.savedCF = r.CFrame
			local p = r.Position
			posLbl.Text = ("Saved position: <b>%d, %d, %d</b>"):format(math.floor(p.X), math.floor(p.Y), math.floor(p.Z))
			showToast("Position", "Position saved", "success")
		end)
		addButton(posBox, "TP to Position", function()
			local r = getRoot()
			if not P.savedCF then
				showToast("Position", "Save a position first", "error")
				return
			end
			if not r then
				showToast("Position", "No character", "error")
				return
			end
			r.CFrame = P.savedCF
		end)

		-- Extras
		local extras = pbox("Extras", 6)
		addSlider(extras, "Free Cam Speed", 10, 1000, 100, function(v)
			if Shared.setFreecamSpeed then Shared.setFreecamSpeed(v) end
		end)
		local fcToggle = addToggle(extras, "Freecam", false, function(v)
			if Shared.setFreecam then Shared.setFreecam(v) end
		end)
		addSlider(extras, "Fly Speed", 10, 300, 60, function(v) P.flySpeed = v end)
		flyToggle = addToggle(extras, "Fly", false, setFly)
		task.spawn(function()
			while win.Parent do
				if Shared.isFreecam then fcToggle:Set(Shared.isFreecam() and true or false, true) end
				task.wait(0.5)
			end
		end)

		table.insert(extraCleanups, function()
			P.speed, P.jump, P.fov = nil, nil, nil
			if P.grav then workspace.Gravity = gravOrig end
			P.grav = nil
			P.noclip = false
			pcall(noclipOff)
			P.fly = false
			pcall(stopFly)
		end)
	end)
	if not okChar then toast("Character tab error: " .. tostring(errChar), true) end
end

do
	local order = {
		{ homeTab, 44 }, { playersTab, 50 }, { chatTab, 40 }, { cmdTab, 64 },
		{ protectTab, 54 }, { visualTab, 62 }, { aiTab, 30 }, { sbTab, 62 }, { settingsTab, 54 },
	}
	local x = 3
	for _, item in ipairs(order) do
		if item[1] then
			item[1].Position = UDim2.new(0, x, 0, 1)
			item[1].Size = UDim2.new(0, item[2], 0, 18)
			item[1].TextSize = 14
			x += item[2] + 3
		end
	end
end

-- "+" (same look as X) opens a page with Support Games and Credits
local morePage = make("Frame", {
	Name = "MorePage",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 0, 0, 21),
	Size = UDim2.new(1, 0, 0, 260),
	Visible = false,
	ZIndex = 7,
}, win)
subPages.more = morePage

for i, entry in ipairs({ { "Support Games", "supported" }, { "Credits", "credits" } }) do
	local button = makeActionButton(morePage, entry[1], UDim2.new(0, 10, 0, 10 + (i - 1) * 50), UDim2.new(1, -20, 0, 40))
	button.Activated:Connect(function()
		openPage(function()
			mode = entry[2]
			pageToken += 1
			applyVisibility()
		end)
	end)
end

local plusButton = make("TextButton", {
	Name = "More",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(1, -60, 0, 0),
	Size = UDim2.new(0, 20, 0, 20),
	Font = Enum.Font.Arial,
	Text = "+",
	TextColor3 = WHITE,
	TextSize = 24,
	TextStrokeColor3 = BLACK,
	TextStrokeTransparency = 0.75,
	ZIndex = 9,
}, winHide.Parent)
bind(plusButton.Activated, function()
	local back = (extraPages[mode] or mode == "home" or mode == "players") and mode or "home"
	openSubPage("more", back)
end)
-- when the panel is collapsed the "-" already shows as "+", so hide this one then
bind(winHide:GetPropertyChangedSignal("Text"), function()
	plusButton.Visible = winHide.Text ~= "+"
end)

-- switch the protections off again when the script is replaced
table.insert(extraCleanups, function()
	for key, on in pairs(Shared.protections.states) do
		if on and key ~= "bypassprop" then
			pcall(Shared.setProtection, key, false)
		end
	end
end)

local function clampWindow()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local view = camera.ViewportSize
	local pos = win.Position
	local x = math.clamp(pos.X.Offset, 0, math.max(0, view.X - WINDOW_W * screenScale()))
	local y = math.clamp(pos.Y.Offset, 0, math.max(0, view.Y - 20))
	win.Position = UDim2.new(0, x, 0, y)
end

local adminButton -- created below

local function showPanel()
	if not hasRank(REQUIRED_RANK) then
		if adminButton then
			adminButton.Text = "No rank"
			task.delay(1.5, function()
				if adminButton then adminButton.Text = "Admin" end
			end)
		end
		return
	end
	expanded = not START_COLLAPSED
	goHome()
	win.Position = PANEL_POSITION
	clampWindow()
	win.Visible = true
end

local function togglePanel()
	if win.Visible then
		win.Visible = false
	else
		showPanel()
	end
end

adminApi.toggle = togglePanel
adminApi.open = showPanel

bind(homeTab.Activated, goHome)
bind(backButton.Activated, goBack)
bind(playersTab.Activated, goPlayers)
bind(playerSearch:GetPropertyChangedSignal("Text"), function()
	if mode == "players" then refreshPlayers() end
end)
bind(Players.PlayerAdded, function()
	if mode == "players" and win.Visible then task.delay(0.2, refreshPlayers) end
end)
bind(Players.PlayerRemoving, function(p)
	if p == expandedPlayer then expandedPlayer = nil end
	if mode == "players" and win.Visible then task.delay(0.2, refreshPlayers) end
end)
-- X: ask first. "Yes" removes everything this script made
local confirmGui
bind(winClose.Activated, function()
	if confirmGui and confirmGui.Parent then return end
	confirmGui = make("ScreenGui", { Name = "BrookhavenConfirm", ResetOnSpawn = false, IgnoreGuiInset = true,
		DisplayOrder = 150 }, playerGui)
	table.insert(guis, confirmGui)
	make("TextButton", { Name = "Backdrop", AutoButtonColor = false, Text = "", BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.6, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, 0), ZIndex = 1 }, confirmGui)
	local box = make("Frame", { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 330, 0, 110), BackgroundColor3 = BLACK, BackgroundTransparency = 0.25,
		BorderSizePixel = 0, ZIndex = 2 }, confirmGui)
	make("UICorner", { CornerRadius = UDim.new(0, 4) }, box)
	make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.new(0, 10, 0, 8), Size = UDim2.new(1, -20, 0, 48),
		Font = Enum.Font.SourceSansBold, Text = "Are u sure u want to Close this Panel?", TextColor3 = WHITE,
		TextSize = 20, TextWrapped = true, ZIndex = 3 }, box)
	local function choice(text, xScale)
		return make("TextButton", { BackgroundColor3 = BLACK, BackgroundTransparency = 0.4, BorderSizePixel = 0,
			Position = UDim2.new(xScale, 10, 1, -42), Size = UDim2.new(0.5, -20, 0, 32), Font = Enum.Font.SourceSansBold,
			Text = text, TextColor3 = WHITE, TextSize = 18, ZIndex = 3 }, box)
	end
	local dialog = confirmGui
	choice("Yes", 0).Activated:Connect(function()
		if _G.KCoreCleanup then _G.KCoreCleanup() end
	end)
	choice("No", 0.5).Activated:Connect(function()
		dialog:Destroy()
	end)
	addScale(box)
end)
bind(winHide.Activated, function()
	expanded = not expanded
	applyVisibility()
end)

-- Keep the Players / Play time table live while Home is showing
task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		if win.Visible and expanded and mode == "home" then
			updateHome()
		end
	end
end)

-- Drag the panel by its title bar (mouse or touch)
local dragging, dragStart, startPos = false, nil, nil
local function beginDrag(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = win.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end
bind(winBar.InputBegan, beginDrag)
bind(winTitle.InputBegan, beginDrag)

bind(UserInputService.InputChanged, function(input)
	if not dragging then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then
		local delta = input.Position - dragStart
		win.Position = UDim2.new(0, startPos.X.Offset + delta.X, 0, startPos.Y.Offset + delta.Y)
		clampWindow()
	end
end)

---------------------------------------------------------------------
-- Open button + key
---------------------------------------------------------------------
if SHOW_BUTTON then
	adminButton = make("TextButton", {
		Name = "AdminButton",
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.75,
		BorderSizePixel = 0,
		Position = BUTTON_POSITION,
		Size = UDim2.new(0, 60, 0, 24),
		Font = Enum.Font.SourceSansBold,
		Text = "Admin",
		TextColor3 = WHITE,
		TextSize = 18,
		TextStrokeColor3 = BLACK,
		TextStrokeTransparency = 0.75,
		ZIndex = 5,
	}, screenGui)
	bind(adminButton.Activated, togglePanel)
end

bind(UserInputService.InputBegan, function(input, processed)
	if processed then return end
	if input.KeyCode == ADMIN_OPEN_KEY and not UserInputService:GetFocusedTextBox() then
		togglePanel()
	end
end)

applyVisibility()
print("KCore: admin panel ready")

end

---------------------------------------------------------------------
-- Start both (if one fails to build, the other still loads)
---------------------------------------------------------------------
local errors = {}

local okBar, errBar = pcall(buildCommandBar)
if not okBar then
	warn("KCore command bar error:", errBar)
	table.insert(errors, "Command bar: " .. tostring(errBar):sub(1, 200))
end

local okAdmin, errAdmin = pcall(buildAdminPanel)
if not okAdmin then
	warn("KCore admin panel error:", errAdmin)
	table.insert(errors, "Admin panel: " .. tostring(errAdmin):sub(1, 200))
end

-- scale the windows (the "." command bar already stretches with the screen)
for _, gui in ipairs(guis) do
	if gui.Name == "KCoreAdminPanel" or gui.Name == "KCoreCommands" then
		for _, child in ipairs(gui:GetChildren()) do
			if child:IsA("GuiObject") then addScale(child) end
		end
	end
end

if #errors > 0 then
	toast("Brookhaven Panel error:\n" .. table.concat(errors, "\n"), true)
end

end

local ok, err = pcall(main)
if not ok then
	warn("KCore error:", err)
	toast("Brookhaven Panel error: " .. tostring(err):sub(1, 300), true)
end
