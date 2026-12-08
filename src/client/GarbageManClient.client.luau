-- GarbageManClient: HUD, shop window, scanner readout, subtitles, sounds and visual
-- effects. Shows server state only; every gameplay action goes through server-validated
-- ProximityPrompts or the Request remote.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ContextActionService = game:GetService("ContextActionService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local GM = ReplicatedStorage:WaitForChild("GarbageMan")
local Remotes = GM:WaitForChild("Remotes")
local Shared = GM:WaitForChild("Shared")
local Sounds = require(Shared:WaitForChild("Sounds"))
local ScannerCatalog = require(Shared:WaitForChild("ScannerCatalog"))
local Layout = require(Shared:WaitForChild("Layout"))
local HomeCatalog = require(Shared:WaitForChild("HomeCatalog"))
local StateEvent = Remotes:WaitForChild("State")
local FxEvent = Remotes:WaitForChild("Fx")
local RequestEvent = Remotes:WaitForChild("Request")

local current = nil
local introShownFor = nil

---------------------------------------------------------------- UI helpers
local gui = Instance.new("ScreenGui")
gui.Name = "GarbageManHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function make(class, parent, props)
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function text(parent, name, props)
	local t = make("TextLabel", parent, {
		Name = name,
		BackgroundTransparency = 1,
		TextColor3 = Color3.fromRGB(236, 228, 210),
		Font = Enum.Font.Gotham,
		TextScaled = true,
		TextWrapped = true,
	})
	for k, v in props do
		(t :: any)[k] = v
	end
	return t
end

local function maxText(t, n)
	make("UITextSizeConstraint", t, { MaxTextSize = n, MinTextSize = 9 })
end

local function corner(f, r)
	make("UICorner", f, { CornerRadius = UDim.new(0, r) })
end

local function pad(f, px)
	make("UIPadding", f, {
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
	})
end

local function button(parent, name, label, color, order)
	local b = make("TextButton", parent, {
		Name = name,
		LayoutOrder = order or 0,
		Size = UDim2.new(0, 230, 0, 50),
		BackgroundColor3 = color,
		Text = label,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		AutoButtonColor = true,
	})
	corner(b, 8)
	pad(b, 9)
	return b
end

---------------------------------------------------------------- HUD
local title = text(gui, "Title", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.36),
	Size = UDim2.fromScale(0.86, 0.11),
	Font = Enum.Font.GothamBlack,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
})
local hint = text(gui, "Hint", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.48),
	Size = UDim2.fromScale(0.8, 0.055),
	Font = Enum.Font.GothamMedium,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
})
maxText(hint, 34)

-- Small screens (phones, consoles at low resolution) get a compact HUD: a one-line
-- objective (tap it for the full text), one short status line on the right, no route
-- dots, smaller tips and captions. applyLayout() at the end of the script switches it.
local compact = false
local objectiveOpen = false -- compact: the full objective text is shown (tapped)
local objective = make("Frame", gui, {
	Name = "Objective",
	Position = UDim2.new(0, 16, 0, 64),
	Size = UDim2.new(0.44, 0, 0, 60),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.4,
	Visible = false,
})
corner(objective, 8)
pad(objective, 10)
make("UISizeConstraint", objective, { MaxSize = Vector2.new(520, 80) })
local objText = text(objective, "Text", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Left })
maxText(objText, 20)

local stopLabel = text(gui, "Stop", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 64),
	Size = UDim2.new(0, 230, 0, 30),
	Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = Color3.fromRGB(230, 190, 110),
	Visible = false,
})
maxText(stopLabel, 20)

local walletLabel = text(gui, "Wallet", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 96),
	Size = UDim2.new(0, 330, 0, 24),
	RichText = true,
	Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = Color3.fromRGB(150, 220, 150),
	Visible = false,
})
maxText(walletLabel, 18)

-- Route progress: ● done, ◉ here / next, ○ still to come.
local progressLabel = text(gui, "Progress", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 146),
	Size = UDim2.new(0, 260, 0, 18),
	Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = Color3.fromRGB(230, 190, 110),
	Visible = false,
})
maxText(progressLabel, 15)

-- Full-screen fade for getting in and out of the cab.
local fade = make("Frame", gui, {
	Name = "Fade",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	ZIndex = 50,
})
-- Red flash for the jumpscares at home.
local scareFlash = make("Frame", gui, {
	Name = "ScareFlash",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(150, 0, 0),
	BackgroundTransparency = 1,
	ZIndex = 49,
})
-- The night at home: what followed you, how to counter it, time until you fall asleep.
local homePanel = make("Frame", gui, {
	Name = "HomePanel",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 90),
	Size = UDim2.new(0, 360, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = Color3.fromRGB(10, 12, 16),
	BackgroundTransparency = 0.25,
	Visible = false,
})
corner(homePanel, 8)
make("UIPadding", homePanel, {
	PaddingTop = UDim.new(0, 8),
	PaddingBottom = UDim.new(0, 8),
	PaddingLeft = UDim.new(0, 10),
	PaddingRight = UDim.new(0, 10),
})
make("UIListLayout", homePanel, { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) })
local homeHeader = text(homePanel, "Header", {
	LayoutOrder = 0,
	Size = UDim2.new(1, 0, 0, 22),
	TextXAlignment = Enum.TextXAlignment.Left,
	Font = Enum.Font.GothamBlack,
	TextColor3 = Color3.fromRGB(235, 205, 120),
	Text = "TONIGHT AT HOME",
})
maxText(homeHeader, 16)
local homeRowsKey = ""

-- Fear meter ("NERVES") and torch battery, top left under the objective.
local nerves = make("Frame", gui, {
	Name = "Nerves",
	Position = UDim2.new(0, 16, 0, 132),
	Size = UDim2.new(0, 230, 0, 40),
	BackgroundTransparency = 1,
	Visible = false,
})
local nervesLabel = text(nerves, "Label", { Size = UDim2.new(0, 70, 0, 14), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, Text = "NERVES", TextColor3 = Color3.fromRGB(220, 200, 180) })
maxText(nervesLabel, 12)
local nervesBg = make("Frame", nerves, { Position = UDim2.new(0, 70, 0, 3), Size = UDim2.new(1, -70, 0, 9), BackgroundColor3 = Color3.fromRGB(30, 30, 34), BorderSizePixel = 0 })
corner(nervesBg, 4)
local nervesFill = make("Frame", nervesBg, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(200, 160, 90), BorderSizePixel = 0 })
corner(nervesFill, 4)
local torchLabel = text(nerves, "Torch", { Position = UDim2.new(0, 0, 0, 20), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamMedium, TextColor3 = Color3.fromRGB(230, 220, 180) })
maxText(torchLabel, 13)

-- Fear vignette: dark edges that close in as the meter fills.
local vignette = make("CanvasGroup", gui, { Name = "Vignette", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 40 })
for _, spec in { { UDim2.new(1, 0, 0.3, 0), UDim2.fromScale(0, 0), 90 }, { UDim2.new(1, 0, 0.3, 0), UDim2.fromScale(0, 0.7), -90 }, { UDim2.new(0.25, 0, 1, 0), UDim2.fromScale(0, 0), 0 }, { UDim2.new(0.25, 0, 1, 0), UDim2.fromScale(0.75, 0), 180 } } do
	local edge = make("Frame", vignette, { Size = spec[1], Position = spec[2], BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 })
	make("UIGradient", edge, { Rotation = spec[3], Transparency = NumberSequence.new(0, 1) })
end
local frozenText = text(gui, "Frozen", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.fromScale(0.7, 0.08),
	Font = Enum.Font.GothamBlack,
	TextColor3 = Color3.fromRGB(230, 220, 210),
	Visible = false,
	ZIndex = 45,
})
maxText(frozenText, 34)

-- "TRUCK LEAVES IN 7": the countdown after a crew member got in.
local leavingText = text(gui, "Leaving", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 96),
	Size = UDim2.new(0.6, 0, 0, 34),
	Font = Enum.Font.GothamBlack,
	TextColor3 = Color3.fromRGB(255, 200, 60),
	Visible = false,
	ZIndex = 44,
})
maxText(leavingText, 28)

-- Something hunts you: a pulsing red edge and a big word.
local chaseText = text(gui, "Chase", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.fromScale(0.7, 0.07),
	Font = Enum.Font.GothamBlack,
	TextColor3 = Color3.fromRGB(255, 70, 60),
	Visible = false,
	ZIndex = 45,
})
maxText(chaseText, 30)

local function blink(hold: number?)
	TweenService:Create(fade, TweenInfo.new(0.18), { BackgroundTransparency = 0 }):Play()
	task.delay(0.18 + (hold or 0.15), function()
		TweenService:Create(fade, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	end)
end

local crewLabel = text(gui, "Crew", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 122),
	Size = UDim2.new(0, 260, 0, 20),
	Font = Enum.Font.GothamMedium,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = Color3.fromRGB(180, 200, 220),
	Visible = false,
})
maxText(crewLabel, 15)

-- Coach tip (tutorial): shown once when the crew arrives at a stop that has one.
local tipFrame = make("Frame", gui, {
	Name = "Tip",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 136),
	Size = UDim2.new(0.6, 0, 0, 56),
	BackgroundColor3 = Color3.fromRGB(20, 34, 30),
	BackgroundTransparency = 0.15,
	Visible = false,
})
corner(tipFrame, 8)
pad(tipFrame, 8)
make("UISizeConstraint", tipFrame, { MaxSize = Vector2.new(640, 80) })
local tipText = text(tipFrame, "Text", { Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamMedium, TextColor3 = Color3.fromRGB(200, 240, 210) })
maxText(tipText, 18)
local tipShownFor = nil
local tipToken = 0

local subFrame = make("Frame", gui, {
	Name = "Subtitle",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -140),
	Size = UDim2.new(0.72, 0, 0, 42),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.45,
	Visible = false,
})
corner(subFrame, 6)
pad(subFrame, 6)
local subText = text(subFrame, "Text", { Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamMedium })
maxText(subText, 22)

-- Scanner readout (above the subtitles)
local readout = make("Frame", gui, {
	Name = "Readout",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -192),
	Size = UDim2.new(0, 340, 0, 74),
	BackgroundColor3 = Color3.fromRGB(10, 14, 12),
	BackgroundTransparency = 0.15,
	Visible = false,
})
corner(readout, 8)
pad(readout, 8)
local readoutName = text(readout, "Name", { Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left })
maxText(readoutName, 16)
local readoutValue = text(readout, "Value", { Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 0, 26), Font = Enum.Font.GothamBlack })
maxText(readoutValue, 22)
local readoutBarBg = make("Frame", readout, { Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = Color3.fromRGB(40, 44, 42), BorderSizePixel = 0 })
local readoutBar = make("Frame", readoutBarBg, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(120, 255, 90), BorderSizePixel = 0 })

---------------------------------------------------------------- shift report
local report = make("Frame", gui, {
	Name = "Report",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0.92, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = Color3.fromRGB(12, 12, 14),
	BackgroundTransparency = 0.08,
	Visible = false,
})
corner(report, 12)
pad(report, 18)
local reportScale = make("UIScale", report, { Scale = 1 })

-- Shrink panels on short screens (phones in landscape) so the buttons stay reachable.
local function fitPanel(panel: GuiObject, scale: UIScale)
	local viewport = workspace.CurrentCamera.ViewportSize
	local natural = panel.AbsoluteSize.Y / math.max(scale.Scale, 0.01)
	if natural > 0 then
		scale.Scale = math.clamp((viewport.Y - 24) / natural, 0.45, 1)
	end
end
make("UISizeConstraint", report, { MaxSize = Vector2.new(700, 640) })
make("UIListLayout", report, {
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
})
local reportTitle = text(report, "Title", {
	LayoutOrder = 1,
	Size = UDim2.new(1, 0, 0, 50),
	Font = Enum.Font.GothamBlack,
	TextColor3 = Color3.fromRGB(240, 196, 90),
})
local reportSub = text(report, "Sub", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 22) })
maxText(reportSub, 18)
local rowsFrame = make("Frame", report, { Name = "Rows", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 5 * 36), BackgroundTransparency = 1 })
make("UIListLayout", rowsFrame, { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
local summary = text(report, "Summary", { LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 44) })
maxText(summary, 18)
local payText = text(report, "Pay", { LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 30), Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(150, 220, 150) })
maxText(payText, 22)
local noteText = text(report, "Note", { LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 22), TextColor3 = Color3.fromRGB(190, 180, 160), Visible = false })
maxText(noteText, 16)
local buttonRow = make("Frame", report, { Name = "Buttons", LayoutOrder = 7, Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1 })
make("UIListLayout", buttonRow, {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 12),
	SortOrder = Enum.SortOrder.LayoutOrder,
})
local continueButton = button(buttonRow, "Continue", "Continue to Day 2", Color3.fromRGB(60, 140, 70), 1)
local replayButton = button(buttonRow, "Replay", "Replay Day 1", Color3.fromRGB(200, 110, 30), 2)
local newGameButton = button(buttonRow, "NewGame", "New run from Day 1", Color3.fromRGB(90, 90, 100), 3)

---------------------------------------------------------------- shop window
local shop = make("Frame", gui, {
	Name = "Shop",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0.92, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = Color3.fromRGB(16, 20, 18),
	BackgroundTransparency = 0.05,
	Visible = false,
})
corner(shop, 12)
pad(shop, 16)
local shopScale = make("UIScale", shop, { Scale = 1 })
make("UISizeConstraint", shop, { MaxSize = Vector2.new(640, 640) })
make("UIListLayout", shop, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
text(shop, "Title", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 36), Font = Enum.Font.GothamBlack, Text = "SUPPLY COUNTER", TextColor3 = Color3.fromRGB(230, 220, 170) })
local shopInfo = text(shop, "Info", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 40) })
maxText(shopInfo, 17)
local grid = make("Frame", shop, { Name = "Grid", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 3 * 132 + 16), BackgroundTransparency = 1 })
make("UIGridLayout", grid, { CellSize = UDim2.new(0.5, -4, 0, 132), CellPadding = UDim2.new(0, 8, 0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
local cards = {}
-- The four scanners and the utility belt (one more device slot for the whole crew).
local shopItems = {}
for _, id in ScannerCatalog.Order do
	table.insert(shopItems, ScannerCatalog.Items[id])
end
table.insert(shopItems, ScannerCatalog.Belt)
for order, item in shopItems do
	local id = item.Id
	local isBelt = id == ScannerCatalog.Belt.Id
	local card = make("Frame", grid, { Name = id, LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(32, 36, 34) })
	corner(card, 8)
	pad(card, 8)
	make("Frame", card, { Name = "Swatch", Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = item.Color, BorderSizePixel = 0 })
	local name = text(card, "Name", { Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -70, 0, 22), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, Text = item.Name })
	maxText(name, 18)
	local reads = text(card, "Reads", { Position = UDim2.new(0, 12, 0, 22), Size = UDim2.new(1, -70, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = item.Screen, Text = if isBelt then "Device slots: +1 for everyone" else "Reads: " .. item.Detects })
	maxText(reads, 14)
	local blurb = text(card, "Blurb", { Position = UDim2.new(0, 12, 0, 42), Size = UDim2.new(1, -70, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(190, 190, 180), Text = item.Blurb })
	maxText(blurb, 13)
	local examples = text(card, "Examples", { Position = UDim2.new(0, 12, 0, 76), Size = UDim2.new(1, -150, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Font = Enum.Font.GothamMedium, TextColor3 = Color3.fromRGB(150, 200, 170), Text = item.Examples or "" })
	maxText(examples, 12)
	-- Small turning 3D model of the scanner (same shape as the tool: body, screen, probe).
	local vp = make("ViewportFrame", card, {
		Name = "Icon",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 58, 0, 58),
		BackgroundColor3 = Color3.fromRGB(20, 24, 22),
		Ambient = Color3.fromRGB(170, 170, 170),
		LightColor = Color3.fromRGB(255, 255, 255),
	})
	corner(vp, 6)
	local model = Instance.new("Model")
	local function iconPart(size, cf, color, material)
		return make("Part", model, { Size = size, CFrame = cf, Color = color, Material = material or Enum.Material.SmoothPlastic, Anchored = true })
	end
	iconPart(Vector3.new(1, 0.5, 1.8), CFrame.new(), item.Color)
	iconPart(Vector3.new(0.7, 0.06, 0.8), CFrame.new(0, 0.27, -0.3), item.Screen, Enum.Material.Neon)
	iconPart(Vector3.new(0.18, 0.18, 0.9), CFrame.new(0, 0, -1.3), Color3.fromRGB(60, 60, 64))
	model.Parent = vp
	local cam = make("Camera", vp, { CFrame = CFrame.lookAt(Vector3.new(2.2, 1.8, 1.6), Vector3.zero), FieldOfView = 40 })
	vp.CurrentCamera = cam
	task.spawn(function()
		local a = order
		while model.Parent do
			a += 0.03
			model:PivotTo(CFrame.Angles(0, a, 0))
			task.wait(1 / 30)
		end
	end)
	local buy = make("TextButton", card, {
		Name = "Buy",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0, 130, 0, 36),
		BackgroundColor3 = Color3.fromRGB(60, 140, 70),
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		Text = string.format("Buy  $%d", item.Price),
	})
	corner(buy, 6)
	pad(buy, 7)
	buy.Activated:Connect(function()
		if buy.Active then
			buy.Active = false
			RequestEvent:FireServer("Buy", id)
			task.delay(1, function()
				buy.Active = true
			end)
		end
	end)
	cards[id] = { Card = card, Buy = buy }
end
local shopNote = text(shop, "Note", { LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 20), TextColor3 = Color3.fromRGB(180, 175, 160), Text = "Bought scanners go into the equipment locker next door. Pick what you carry there." })
maxText(shopNote, 14)
local closeButton = button(shop, "Close", "Close", Color3.fromRGB(90, 90, 100), 5)

---------------------------------------------------------------- subtitles & sound
-- Two kinds of lines: hints that matter for the game (always shown) and captions that
-- only describe a sound (`isSound`), shown only with captions switched on (off by
-- default; the CC button / C key toggles them). Everyday sounds (engine, brakes,
-- compactor, lockers) have no line at all.
local soundCaptions = false
local subToken = 0
local function subtitle(msg: string, duration: number?, isSound: boolean?)
	if isSound and not soundCaptions then
		return
	end
	subToken += 1
	local my = subToken
	subText.Text = msg
	subFrame.Visible = true
	task.delay(duration or 3.4, function()
		if subToken == my then
			subFrame.Visible = false
		end
	end)
end

-- Mixer groups (Sounds.Groups); GM_Houses may already exist from the server.
local groups = {}
for name, vol in (Sounds.Groups or {}) do
	local g = SoundService:FindFirstChild(name) or Instance.new("SoundGroup")
	g.Name = name
	g.Volume = vol
	g.Parent = SoundService
	groups[name] = g
end
local TRUCK_SOUNDS = { [Sounds.EngineStart] = true, [Sounds.EngineStop] = true, [Sounds.EngineLoop] = true }

local function playAt(part: Instance?, id: string?, volume: number?, life: number?)
	if not id or id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.8
	s.SoundGroup = groups[if TRUCK_SOUNDS[id] then "GM_Truck" else "GM_Effects"]
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = 90
	s.Parent = if part and part.Parent then part else SoundService
	local trim = Sounds.Trim and Sounds.Trim[id]
	if trim then
		s.TimePosition = trim.Start
		life = trim.Length
		-- Fade out the cut so long clips do not end with a click.
		task.delay(math.max(trim.Length - 0.3, 0), function()
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(0.3), { Volume = 0 }):Play()
			end
		end)
	end
	s:Play()
	Debris:AddItem(s, life or 6)
	return s
end

local function play2D(id: string?, volume: number?)
	return playAt(nil, id, volume)
end

local function beepPattern(part: Instance?)
	task.spawn(function()
		for _ = 1, 3 do
			playAt(part, Sounds.Beep, 0.9, 2)
			task.wait(0.5)
		end
	end)
end

local function shake(duration: number, strength: number)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < duration do
			hum.CameraOffset = Vector3.new((math.random() - 0.5) * strength, (math.random() - 0.5) * strength, 0)
			task.wait(0.03)
		end
		hum.CameraOffset = Vector3.zero
	end)
end

-- Ambience and the engine idle loop (silent while their ids are empty).
local ambience
if Sounds.Ambience ~= "" then
	ambience = make("Sound", SoundService, { Name = "GMAmbience", SoundId = Sounds.Ambience, Looped = true, Volume = 0.35, SoundGroup = groups.GM_Ambience })
	ambience:Play()
end
local engineLoop: Sound? = nil
local function setEngineLoop(on: boolean, part: Instance?)
	-- Duck the night ambience while the engine runs.
	local amb = groups.GM_Ambience
	if amb then
		local base = (Sounds.Groups and Sounds.Groups.GM_Ambience) or 1
		TweenService:Create(amb, TweenInfo.new(1.2), { Volume = if on then base * 0.35 else base }):Play()
	end
	if on and Sounds.EngineLoop ~= "" and part then
		if not engineLoop then
			engineLoop = make("Sound", part, { Name = "EngineLoop", SoundId = Sounds.EngineLoop, Looped = true, Volume = 0.5, RollOffMaxDistance = 120, SoundGroup = groups.GM_Truck })
		end
		engineLoop.Parent = part
		engineLoop:Play()
	elseif engineLoop then
		engineLoop:Stop()
	end
end

---------------------------------------------------------------- state rendering
local function fadeText(obj: TextLabel, to: number, time: number)
	TweenService:Create(obj, TweenInfo.new(time), {
		TextTransparency = to,
		TextStrokeTransparency = if to < 1 then 0.5 else 1,
	}):Play()
end

local function playIntro(s)
	introShownFor = s.RunId
	local myRun = s.RunId
	local function stillHere()
		return current ~= nil and current.RunId == myRun
	end
	title.Text = s.Title
	fadeText(title, 0, 0.8)
	task.wait(3)
	fadeText(title, 1, 0.6)
	task.wait(0.6)
	for _, h in s.Hints do
		if not stillHere() then
			break
		end
		hint.Text = h
		fadeText(hint, 0, 0.5)
		task.wait(2.4)
		fadeText(hint, 1, 0.5)
		task.wait(0.6)
	end
end

-- "$12" / "-$12" (the wallet can go below zero after a repair).
local function money(n: number?): string
	n = n or 0
	return if n < 0 then string.format("-$%d", -n) else string.format("$%d", n)
end

local function objectiveFor(s): string?
	if s.Phase == "Depot" and (s.Shaken or 1) > 1 and (s.RepairDue or 0) <= 0 and not s.ShopOpen then
		return string.format("You slept badly (nerves x%.2g). What you didn't stop at home is out there tonight: if your nerves break, it comes for you. Run to the cab or a street lamp. Board at the cab door.", s.Shaken)
	end
	if s.Phase == "Return" and s.EndedEarly then
		return "You wake up in the locked depot, next to the truck. Nobody knows how you got here. Clock out at the time clock."
	end
	if s.Phase == "Depot" then
		if (s.RepairDue or 0) > 0 then
			return string.format("Something tore the compactor open overnight. Repair it at the truck's rear (%s) before the route.", money(s.RepairDue))
		end
		if s.ShopOpen then
			return "Supply counter is open (left of the yard); the equipment locker beside it decides what goes on your belt. Then board at the cab door."
		end
		if s.Load and s.Load.Bags > 0 then
			return string.format("Yesterday's load (%d bag%s) is still in the truck: unload it at the rear, or just board the cab door to start the route.", s.Load.Bags, if s.Load.Bags == 1 then "" else "s")
		end
		return "Board the truck: use the cab door to start the route."
	elseif s.Phase == "Driving" then
		return if s.Target == "Depot" then "Returning to the depot…" else ("Driving to stop " .. tostring(s.Target) .. "…")
	elseif s.Phase == "AtStop" then
		local head = string.format("Stop %d/%d — %s. ", s.StopIndex, s.StopCount, s.Address or "?")
		local extra = if (s.ExtrasHere or 0) > 0 then string.format("  (+%d extra pickup%s nearby on foot)", s.ExtrasHere, if s.ExtrasHere == 1 then "" else "s") else ""
		if not s.PickedUp then
			return head .. "Inspect the pickup, then lift it." .. extra
		elseif not s.Decided then
			if s.CarrierId and s.CarrierId ~= player.UserId then
				return head .. string.format("%s carries the pickup. Talk it through: Compact or Quarantine?", s.CarrierName or "Your partner")
			end
			return head .. "At the truck's rear: Compact, or Quarantine (lockers on both sides)."
		elseif s.StopIndex >= s.StopCount then
			return head .. "Back to the cab. Return to the depot." .. extra
		end
		return head .. "Back to the cab. Drive to the next stop." .. extra
	elseif s.Phase == "Return" then
		if s.Load and s.Load.Bags > 0 then
			return string.format("Back at the depot. Unload the compactor at the truck's rear (%d bag%s onto the heap), then the quarantine window and the time clock.", s.Load.Bags, if s.Load.Bags == 1 then "" else "s")
		end
		return "Walk to the quarantine window. Then clock out at the time clock."
	elseif s.Phase == "Home" and s.Home and not s.Home.Ending then
		if #s.Home.Threats == 0 then
			return "Night at home. Nothing followed you tonight. Go to bed (upstairs)."
		end
		return "Night at home. Something followed you: watch for the signs (right), find what helps against it, then go to bed upstairs."
	end
	return nil
end

local VERDICTS = {
	["Correct"] = { "COMPACTED · OK", "#b8c8b0" },
	["Secured"] = { "QUARANTINED · SECURED", "#7fd18b" },
	["False alarm"] = { "QUARANTINED · FALSE ALARM", "#e0b040" },
	["Anomaly compacted"] = { "COMPACTED · ANOMALY", "#e05a40" },
	["Missed"] = { "NOT COLLECTED", "#8a8a8a" },
}

local reportToken = 0
-- Third warning: the company ends the contract. The run in numbers, the warnings, and
-- only "New run" left.
local function fillGameOver(s)
	local g = s.GameOver
	local run = g.Run or { Days = 0, Secured = 0, Anomalies = 0, Pay = 0 }
	reportTitle.Text = "TERMINATED"
	reportSub.Text = "Bag Busters regrets to inform you that your contract has ended."
	for _, c in rowsFrame:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	local list = s.Strikes or {}
	rowsFrame.Size = UDim2.new(1, 0, 0, #list * 28)
	reportToken += 1
	for i, st in list do
		local t = text(rowsFrame, "Row" .. i, {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 24),
			RichText = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.format('<font color="#ff7a5a"><b>WARNING %d</b></font> · Day %d — %s', i, st.Day or 0, st.Reason or "?"),
		})
		maxText(t, 15)
	end
	summary.Text = string.format(
		"Days worked: %d     Anomalies secured: %d / %d     Earned: $%d",
		run.Days,
		run.Secured,
		run.Anomalies,
		run.Pay
	)
	payText.Text = "Final wallet: " .. money(s.Wallet)
	noteText.Visible = true
	noteText.Text = "The incident database keeps every pickup of this run until you start a new one."
	continueButton.Visible = false
	replayButton.Visible = false
	newGameButton.Visible = true
	newGameButton.Text = "New run from Day 1"
	for _, b in { continueButton, replayButton, newGameButton } do
		b.Active = true
		b.AutoButtonColor = true
	end
end

local function fillReport(s)
	if s.GameOver then
		fillGameOver(s)
		return
	end
	replayButton.Visible = true
	local r = s.Settlement
	reportTitle.Text = string.format("DAY %d COMPLETE", r.Day)
	reportSub.Text = "Shift report — " .. r.Street
	for _, c in rowsFrame:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	rowsFrame.Size = UDim2.new(1, 0, 0, #r.Rows * 28)
	reportToken += 1
	local myReport = reportToken
	for i, row in r.Rows do
		local v = VERDICTS[row.Verdict] or { row.Verdict, "#ffffff" }
		local t = text(rowsFrame, "Row" .. i, {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 24),
			RichText = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.format('<b>%s</b> · %s — %s  →  <font color="%s">%s</font>', if row.Extra then "Extra" else ("Stop " .. tostring(row.Stop)), row.Address, row.Label, v[2], v[1]),
		})
		maxText(t, 15)
		-- Stamped in one after another.
		t.TextTransparency = 1
		task.delay(0.35 + i * 0.22, function()
			if reportToken == myReport and t.Parent then
				t.TextTransparency = 0
				playAt(nil, Sounds.Buy, 0.25, 1)
			end
		end)
	end
	summary.Text = string.format(
		"Anomalies secured: %d / %d     False alarms: %d     Anomalies compacted: %d",
		r.Secured,
		r.Anomalies,
		r.FalseAlarms,
		r.Compacted
	)
	if r.Run and r.Run.Days > 1 then
		summary.Text ..= string.format("\nRun so far (%d days): %d / %d anomalies secured · $%d earned", r.Run.Days, r.Run.Secured, r.Run.Anomalies, r.Run.Pay)
	end
	payText.Text = string.format(
		"Shift pay: $%d  (base $%d, bonus +$%d, deductions -$%d)  ·  Wallet: %s",
		r.Pay.Total,
		r.Pay.Base,
		r.Pay.Bonus,
		-r.Pay.Penalty,
		money(r.Wallet or s.Wallet or 0)
	)
	continueButton.Visible = s.HasNextDay
	continueButton.Text = string.format("Continue to Day %d", r.Day + 1)
	replayButton.Text = string.format("Replay Day %d", r.Day)
	newGameButton.Visible = not s.HasNextDay
	noteText.Visible = true
	noteText.Text = if s.HasNextDay
		then "Your wallet carries over. The supply counter opens before tomorrow's route."
		else string.format("Day %d is not built yet. Replay keeps the money you had this morning.", r.Day + 1)
	if (r.Escaped or 0) > 0 then
		noteText.Text = string.format("%d compacted anomal%s broke out overnight%s. ", r.Escaped, if r.Escaped == 1 then "y" else "ies", if (r.RepairTomorrow or 0) > 0 then string.format(" — the compactor repair tomorrow costs %s", money(r.RepairTomorrow)) else "") .. noteText.Text
	end
	if r.EndedEarly then
		noteText.Text = string.format("It caught you — %d stop%s never collected (warning). Everything before that counts. ", r.Missed or 0, if r.Missed == 1 then " was" else "s were") .. noteText.Text
	end
	if r.Strike then
		noteText.Text = r.Strike .. " " .. noteText.Text
	end
	if (r.ExtrasCollected or 0) > 0 then
		summary.Text ..= string.format("\nExtra pickups collected on foot: %d", r.ExtrasCollected)
	end
	if r.Unloaded and r.Unloaded.Bags > 0 then
		local parts = {}
		for label, count in r.Unloaded.Kinds do
			table.insert(parts, string.format("%d× %s", count, label))
		end
		table.sort(parts)
		summary.Text ..= string.format("\nUnloaded onto the heap: %d bag%s (%s) · Heap: %d", r.Unloaded.Bags, if r.Unloaded.Bags == 1 then "" else "s", table.concat(parts, ", "), r.HeapBags or 0)
	elseif (r.LoadLeft or 0) > 0 then
		summary.Text ..= string.format("\nNot unloaded: %d bag%s still in the compactor", r.LoadLeft, if r.LoadLeft == 1 then "" else "s")
	end
	if r.Home and r.Home.Threats > 0 then
		summary.Text ..= string.format("\nNight at home: %d / %d countered ($%d spent)", r.Home.Countered, r.Home.Threats, r.Home.Spent)
		if #r.Home.Unresolved > 0 then
			noteText.Text = string.format("Not countered at home: %s.%s ", table.concat(r.Home.Unresolved, ", "), if s.HasNextDay then string.format(" You slept badly: nerves fray faster tomorrow (x%.2g).", r.Home.Shaken) else "") .. noteText.Text
		end
	end
	for _, b in { continueButton, replayButton, newGameButton } do
		b.Active = true
		b.AutoButtonColor = true
	end
end

local function setJumping(enabled: boolean)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, enabled)
	end
end

local function closeShop()
	if shop.Visible then
		shop.Visible = false
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(shop) then
			GuiService.SelectedObject = nil
		end
	end
end

local function renderShop(s)
	shopInfo.Text = string.format("Wallet: %s     Each crew member gets their own copy, battery for %d scans a night. Each reads only one kind of anomaly.", money(s.Wallet), ScannerCatalog.ChargesPerDay)
	for id, c in cards do
		local isBelt = id == ScannerCatalog.Belt.Id
		local item = if isBelt then ScannerCatalog.Belt else ScannerCatalog.Items[id]
		local own = if isBelt then s.BeltOwned else (s.Owned and s.Owned[id])
		if own then
			c.Buy.Text = "Owned"
			c.Buy.BackgroundColor3 = Color3.fromRGB(70, 74, 72)
			c.Buy.AutoButtonColor = false
		elseif (s.Wallet or 0) < item.Price then
			c.Buy.Text = string.format("$%d — short", item.Price)
			c.Buy.BackgroundColor3 = Color3.fromRGB(110, 60, 50)
			c.Buy.AutoButtonColor = false
		else
			c.Buy.Text = string.format("Buy  $%d", item.Price)
			c.Buy.BackgroundColor3 = Color3.fromRGB(60, 140, 70)
			c.Buy.AutoButtonColor = true
		end
	end
end

local shopVisited = false -- the guide arrows lead to the counter until the shop was opened once

local function openShop()
	if not current or not current.ShopOpen then
		return
	end
	shopVisited = true
	renderShop(current)
	shop.Visible = true
	task.defer(fitPanel, shop, shopScale)
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = cards[ScannerCatalog.Order[1]].Buy
	end
end

local function render(s)
	current = s
	setJumping(s.Phase ~= "Driving")
	if s.Phase == "Intro" and introShownFor ~= s.RunId then
		task.spawn(playIntro, s)
	end
	local o = objectiveFor(s)
	objective.Visible = o ~= nil
	if o then
		if compact and not objectiveOpen then
			-- First sentence only; tap for the rest.
			local first = string.match(o, "^(.-[%.%?!:])%s") or o
			objText.Text = if #first < #o then first .. "  ▸" else o
		else
			objText.Text = o
		end
	end
	stopLabel.Visible = s.Phase ~= "Intro" and s.Phase ~= "Complete"
	walletLabel.Visible = s.Phase ~= "Intro" and s.Phase ~= "Complete"
	-- Warnings: ● given, ○ left before the company terminates the contract.
	local given = #(s.Strikes or {})
	local pips = string.rep("●", given) .. string.rep("○", math.max(0, (s.StrikesMax or 3) - given))
	walletLabel.Text = if compact
		then string.format('%s  <font color="%s">%s</font>', money(s.Wallet), if given > 0 then "#ff7a5a" else "#a8a8a8", pips)
		else string.format('WALLET %s   <font color="%s">WARNINGS %s</font>', money(s.Wallet), if given > 0 then "#ff7a5a" else "#a8a8a8", pips)
	walletLabel.TextColor3 = if (s.Wallet or 0) < 0 then Color3.fromRGB(230, 90, 70) else Color3.fromRGB(150, 220, 150)
	-- Tutorial tip on arrival, once per stop and run; hidden once the pickup is decided.
	local tipKey = s.Coach and (tostring(s.RunId) .. ":" .. tostring(s.StopIndex)) or nil
	if tipKey and tipKey ~= tipShownFor and not s.Decided then
		tipShownFor = tipKey
		tipToken += 1
		local my = tipToken
		tipText.Text = "TIP — " .. s.Coach
		tipFrame.Visible = true
		task.delay(if compact then 7 else 14, function()
			if tipToken == my then
				tipFrame.Visible = false
			end
		end)
	elseif s.Phase ~= "AtStop" or s.Decided then
		tipFrame.Visible = false
	end
	-- Route progress dots.
	local count = s.StopCount or 0
	local done = 0
	if s.Phase == "AtStop" then
		done = s.StopIndex - (if s.Decided then 0 else 1)
	elseif s.Phase == "Driving" then
		done = if s.Target == "Depot" then count else (tonumber(s.Target) or 1) - 1
	elseif s.Phase == "Return" or s.Phase == "Complete" or s.Phase == "Home" or s.Phase == "Night" then
		done = count
	end
	local dots = {}
	for k = 1, count do
		dots[k] = if k <= done then "●" elseif k == done + 1 then "◉" else "○"
	end
	progressLabel.Text = table.concat(dots, " ")
	progressLabel.Visible = walletLabel.Visible and count > 0 and not compact
	local names = s.Crew or {}
	local inCrew = table.find(s.CrewIds or {}, player.UserId) ~= nil
	local partnerDown = false
	for _, id in s.CrewIds or {} do
		local p = Players:GetPlayerByUserId(id)
		if p and p ~= player and p:GetAttribute("GM_Down") then
			partnerDown = true
		end
	end
	crewLabel.Visible = walletLabel.Visible and (not compact or partnerDown)
	crewLabel.Text = if not inCrew
		then "WATCHING — the crew is full"
		elseif #names >= 2 then "CREW: " .. table.concat(names, " + ") .. (function()
			for _, id in s.CrewIds or {} do
				local p = Players:GetPlayerByUserId(id)
				if p and p ~= player and p:GetAttribute("GM_Down") then
					return "  — " .. p.DisplayName .. " IS DOWN!"
				end
			end
			return ""
		end)()
		else "CREW: " .. (names[1] or player.DisplayName) .. " (a second player can join)"
	if compact then
		stopLabel.Text = if s.Phase == "AtStop" then string.format("D%d · %d/%d", s.Day, s.StopIndex, s.StopCount)
			elseif s.Phase == "Driving" then string.format("D%d · ROAD", s.Day)
			elseif s.Phase == "Home" then string.format("D%d · HOME", s.Day)
			else string.format("D%d · DEPOT", s.Day)
	elseif s.Phase == "AtStop" then
		stopLabel.Text = string.format("DAY %d · STOP %d/%d", s.Day, s.StopIndex, s.StopCount)
	elseif s.Phase == "Driving" then
		stopLabel.Text = string.format("DAY %d · ON THE ROAD", s.Day)
	elseif s.Phase == "Home" then
		stopLabel.Text = string.format("DAY %d · HOME", s.Day)
	else
		stopLabel.Text = string.format("DAY %d · DEPOT", s.Day)
	end
	if s.ShopOpen then
		if shop.Visible then
			renderShop(s)
		end
	else
		closeShop()
	end
	-- Night at home: one row per threat (marked once countered).
	homePanel.Visible = s.Phase == "Home" and s.Home ~= nil and not s.Home.Ending
	if s.Phase == "Home" and s.Home then
		local key = table.concat(s.Home.Threats, ",") .. "|"
		for _, v in s.Home.Threats do
			key ..= if s.Home.Countered[v] then "1" else "0"
		end
		if key ~= homeRowsKey then
			homeRowsKey = key
			for _, c in homePanel:GetChildren() do
				if c:IsA("TextLabel") and c ~= homeHeader then
					c:Destroy()
				end
			end
			-- Only what you notice, not what it is or what helps: that is in the files on
			-- the PC (and every action in the house can be bought, useful or not).
			for k, v in s.Home.Threats do
				local th = HomeCatalog.Threats[v]
				local ok = s.Home.Countered[v]
				local t = text(homePanel, "Threat" .. k, {
					LayoutOrder = k,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					TextWrapped = true,
					RichText = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = if ok then Color3.fromRGB(130, 200, 140) else Color3.fromRGB(230, 225, 215),
					Text = if ok then string.format('<font color="#8a9a8a"><s>%s</s></font>  it stopped', th.Sign) else "• " .. th.Sign,
				})
				maxText(t, 14)
			end
			if #s.Home.Threats == 0 then
				local calm = text(homePanel, "Calm", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(170, 175, 170), Text = "Nothing unusual. So far." })
				maxText(calm, 14)
			end
			local bed = text(homePanel, "Bed", {
				LayoutOrder = 99,
				Size = UDim2.new(1, 0, 0, 36),
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.fromRGB(150, 170, 210),
				Text = "What helps is in the files on the PC (study). Bedroom upstairs: go to bed when you're done.",
			})
			maxText(bed, 13)
		end
	else
		homeRowsKey = ""
	end
	local complete = s.Phase == "Complete" and (s.Settlement ~= nil or s.GameOver ~= nil)
	if complete then
		fillReport(s)
	end
	report.Visible = complete
	GuiService.TouchControlsEnabled = not complete
	if complete then
		task.defer(fitPanel, report, reportScale)
	end
	if complete and UserInputService.GamepadEnabled then
		GuiService.SelectedObject = if s.GameOver then newGameButton elseif s.HasNextDay then continueButton else replayButton
	elseif not complete and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(report) then
		GuiService.SelectedObject = nil
	end
end

StateEvent.OnClientEvent:Connect(render)

local function reportAction(b: TextButton, what: string)
	b.Activated:Connect(function()
		if current and current.Phase == "Complete" and b.Active then
			for _, other in { continueButton, replayButton, newGameButton } do
				other.Active = false
				other.AutoButtonColor = false
			end
			RequestEvent:FireServer(what)
		end
	end)
end
reportAction(continueButton, "Continue")
reportAction(replayButton, "Replay")
reportAction(newGameButton, "NewGame")
closeButton.Activated:Connect(closeShop)

-- Close the shop when walking away from the counter.
task.spawn(function()
	while true do
		task.wait(0.4)
		if shop.Visible then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local world = workspace:FindFirstChild("GarbageManWorld")
			local counter = world and world:FindFirstChild("Depot") and world.Depot:FindFirstChild("SupplyCounter")
			counter = counter and counter:FindFirstChild("Counter")
			if not root or not counter or (root.Position - counter.Position).Magnitude > 16 then
				closeShop()
			end
		end
	end
end)

---------------------------------------------------------------- scanners
local scanToken = 0
local function showReadout(scannerId: string, value: string, color: Color3, holdBar: boolean?)
	local item = ScannerCatalog.Items[scannerId]
	scanToken += 1
	local my = scanToken
	readoutName.Text = string.upper(item and item.Name or "Scanner")
	readoutName.TextColor3 = item and item.Screen or Color3.new(1, 1, 1)
	readoutValue.Text = value
	readoutValue.TextColor3 = color
	readoutBar.BackgroundColor3 = item and item.Screen or color
	readoutBar.Size = UDim2.fromScale(if holdBar then 1 else 0, 1)
	readout.Visible = true
	task.delay(4.5, function()
		if scanToken == my then
			readout.Visible = false
		end
	end)
	return my
end

local function runScan(data)
	local item = ScannerCatalog.Items[data.Scanner]
	local my = showReadout(data.Scanner, "SCANNING…", Color3.fromRGB(220, 220, 210))
	readoutBar.Size = UDim2.fromScale(0, 1)
	TweenService:Create(readoutBar, TweenInfo.new(1.3, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
	playAt(data.Part, Sounds.ScanHum, 0.6, 3)
	task.wait(1.35)
	if scanToken ~= my then
		return
	end
	local who = if data.ById and data.ById ~= player.UserId then string.format(" (%s)", data.By or "partner") else ""
	if data.Positive then
		showReadout(data.Scanner, "READING: " .. string.upper(item.Detects) .. "!", Color3.fromRGB(255, 90, 70), true)
		playAt(data.Part, Sounds.ScanPositive, 0.9)
		subtitle(string.format("[%s%s — strong reading from the pickup]", item.Name, who), 3)
	else
		showReadout(data.Scanner, "NO READING", Color3.fromRGB(170, 180, 175), true)
		playAt(data.Part, Sounds.ScanNegative, 0.7)
		subtitle(string.format("[%s%s — nothing it can read]", item.Name, who), 3)
	end
	local left = data.Left or 0
	showReadout(data.Scanner, readoutValue.Text .. (if left > 0 then string.format("   ·   %d left", left) else "   ·   battery empty"), readoutValue.TextColor3, true)
end

-- Equipped scanners report activation to the server (which spends the charge), with the
-- bag outlined in front of the player (see the scan outline further down).
local scanAim: Model? = nil
local hooked = setmetatable({}, { __mode = "k" })
local function hookTool(t: Instance)
	if not t:IsA("Tool") or hooked[t] or not t:GetAttribute("ScannerId") then
		return
	end
	hooked[t] = true
	t.Activated:Connect(function()
		RequestEvent:FireServer("Scan", { Id = t:GetAttribute("ScannerId"), Bag = scanAim })
	end)
end
local function watchContainer(c: Instance?)
	if not c then
		return
	end
	for _, t in c:GetChildren() do
		hookTool(t)
	end
	c.ChildAdded:Connect(hookTool)
end

---------------------------------------------------------------- server effects
-- "THAT NIGHT…": fade out, look at the quarantine window where the secured finds now
-- show their true form, then (if anything was compacted) at the torn-open truck.
-- The server holds the report back (Phase "Night") until this is over.
local cinematic = false -- a scripted shot owns the camera (the cab camera keeps out)
local function nightCinematic(data)
	cinematic = true
	local cam = workspace.CurrentCamera
	TweenService:Create(fade, TweenInfo.new(0.6), { BackgroundTransparency = 0 }):Play()
	title.Text = if data.WakeHome then "EVERYTHING GOES BLACK" else "THAT NIGHT…"
	fadeText(title, 0, 0.6)
	task.wait(1.6)
	local w = Layout.Window
	local wz = (w.ZMin + w.ZMax) / 2
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(Layout.P(17, 6.5, wz + 16), Layout.P(32, 4.5, wz + 2))
	fadeText(title, 1, 0.5)
	TweenService:Create(fade, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(cam, TweenInfo.new(4.6, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(Layout.P(19, 6, wz - 12), Layout.P(32, 4.5, wz - 14)) }):Play()
	if (data.Revealed or 0) > 0 then
		subtitle("[Behind the glass, what you secured shows what it really is]", 4)
	else
		subtitle("[The quarantine shelves stay empty]", 4)
	end
	task.wait(4.8)
	if (data.Escaped or 0) > 0 then
		TweenService:Create(fade, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()
		task.wait(0.3)
		local tw = workspace:FindFirstChild("GarbageManWorld")
		local tm = tw and tw:FindFirstChild("Truck")
		local bay = if tm and tm:IsA("Model") then tm:GetPivot() else Layout.TruckAtBay
		cam.CFrame = CFrame.lookAt((bay * CFrame.new(6, 6.5, 24)).Position, (bay * CFrame.new(0, 3.5, 10)).Position)
		TweenService:Create(fade, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		play2D(Sounds.Corrupt, 0.7)
		shake(0.6, 0.5)
		subtitle(string.format("[The compactor has been torn open from the inside. %d of them got out.]", data.Escaped), 3.2)
		task.wait(3.2)
	end
	if data.WakeHome then
		-- Morning, in bed. Nobody remembers the drive home.
		TweenService:Create(fade, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
		task.wait(0.6)
		cam.CFrame = CFrame.lookAt(Layout.HomeWake.From.Position, Layout.HomeWake.To.Position)
		title.Text = "YOU COME TO AT HOME"
		fadeText(title, 0, 0.8)
		TweenService:Create(fade, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(cam, TweenInfo.new(3.5, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(Layout.HomeWake.From2.Position, Layout.HomeWake.To2.Position) }):Play()
		subtitle("[Night. You don't remember how you got home. The shift ended without you.]", 4)
		task.wait(3.6)
		fadeText(title, 1, 0.4)
	end
	TweenService:Create(fade, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
	task.wait(0.45)
	cam.CameraType = Enum.CameraType.Custom
	cinematic = false
	TweenService:Create(fade, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
end

-- Arriving home: a short fade (hides the teleport) and what to do.
local function homeStart(data)
	fade.BackgroundTransparency = 0
	title.Text = "HOME · 03:13"
	fadeText(title, 0, 0.3)
	TweenService:Create(fade, TweenInfo.new(1), { BackgroundTransparency = 1 }):Play()
	if (data.Count or 0) > 0 then
		subtitle("[Something followed you home. Find it and deal with it — or go to bed and hope.]", 4.5)
	else
		subtitle("[Nothing followed you home tonight.]", 3)
	end
	task.wait(2)
	fadeText(title, 1, 0.5)
end

-- Not countered: lights out, then each true form lunges at the camera on the dark
-- stage below the house. Timed to the server (0.6 s + 1.7 s per scare).
local function homeScare(data)
	cinematic = true
	local cam = workspace.CurrentCamera
	homePanel.Visible = false
	TweenService:Create(fade, TweenInfo.new(0.5), { BackgroundTransparency = 0 }):Play()
	task.wait(0.6)
	cam.CameraType = Enum.CameraType.Scriptable
	local world = workspace:FindFirstChild("GarbageManWorld")
	local home = world and world:FindFirstChild("Home")
	local stage = home and home:FindFirstChild("ScareStage")
	for k, base in data.Bases or {} do
		local variant = (data.Variants or {})[k]
		local model = stage and variant and stage:FindFirstChild("TrueForm_" .. variant)
		local focus, size = base.Position + Vector3.new(0, 2, 0), Vector3.new(3, 3, 3)
		if model and model:IsA("Model") then
			local cf, sz = model:GetBoundingBox()
			focus, size = cf.Position, sz
		end
		local fwd = base.LookVector
		local near = math.max(size.Magnitude * 0.55, 1.8)
		cam.CFrame = CFrame.lookAt(focus + fwd * near * 4 + Vector3.new(0, 0.3, 0), focus)
		TweenService:Create(fade, TweenInfo.new(0.06), { BackgroundTransparency = 1 }):Play()
		play2D(Sounds.Corrupt, 1)
		play2D(Sounds.Static, 0.8)
		local lunge = CFrame.lookAt(focus + fwd * near, focus)
		TweenService:Create(cam, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = lunge }):Play()
		task.wait(0.22)
		scareFlash.BackgroundTransparency = 0.3
		TweenService:Create(scareFlash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		title.Text = (data.Names or {})[k] or "?"
		fadeText(title, 0, 0.05)
		-- Camera judder
		local t0 = os.clock()
		while os.clock() - t0 < 0.55 do
			cam.CFrame = lunge * CFrame.new((math.random() - 0.5) * 0.5, (math.random() - 0.5) * 0.5, 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * 0.08)
			task.wait(0.03)
		end
		cam.CFrame = lunge
		task.wait(0.48)
		fadeText(title, 1, 0.15)
		TweenService:Create(fade, TweenInfo.new(0.1), { BackgroundTransparency = 0 }):Play()
		task.wait(0.45)
	end
end

-- Caught on the route: the thing lunges into the camera, red flash, its name. If a
-- partner can still revive you, the screen comes back and you lie where it got you.
local function caughtScare(data)
	cinematic = true
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local model = data.Model
	local focus, size
	if model and model.Parent and model:IsA("Model") then
		local cf, sz = model:GetBoundingBox()
		focus, size = cf.Position, sz
	else
		focus, size = cam.CFrame.Position + cam.CFrame.LookVector * 5, Vector3.new(3, 3, 3)
	end
	local back = (cam.CFrame.Position - focus) * Vector3.new(1, 0, 1)
	back = if back.Magnitude > 0.01 then back.Unit else Vector3.zAxis
	local near = math.max(size.Magnitude * 0.55, 1.8)
	cam.CFrame = CFrame.lookAt(focus + back * near * 3 + Vector3.new(0, 0.3, 0), focus)
	play2D(Sounds.Corrupt, 1)
	play2D(Sounds.Static, 0.9)
	local lunge = CFrame.lookAt(focus + back * near, focus)
	TweenService:Create(cam, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = lunge }):Play()
	task.wait(0.2)
	scareFlash.BackgroundTransparency = 0.2
	TweenService:Create(scareFlash, TweenInfo.new(0.7), { BackgroundTransparency = 1 }):Play()
	title.Text = data.Name or "?"
	fadeText(title, 0, 0.05)
	local t0 = os.clock()
	while os.clock() - t0 < 0.6 do
		cam.CFrame = lunge * CFrame.new((math.random() - 0.5) * 0.5, (math.random() - 0.5) * 0.5, 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * 0.1)
		task.wait(0.03)
	end
	fadeText(title, 1, 0.2)
	TweenService:Create(fade, TweenInfo.new(0.12), { BackgroundTransparency = 0 }):Play()
	task.wait(0.6)
	cam.CameraType = Enum.CameraType.Custom
	cinematic = false
	-- Back on the ground; the day-over blackout (if nobody is left) takes the screen again.
	TweenService:Create(fade, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
end

-- Nobody left standing: black, then (unless terminated) awake in the depot.
local function dayOverBlackout(data)
	TweenService:Create(fade, TweenInfo.new(0.5), { BackgroundTransparency = 0 }):Play()
	title.Text = "EVERYTHING GOES BLACK"
	fadeText(title, 0, 0.5)
	play2D(Sounds.Corrupt, 0.8)
	task.wait(1.6)
	fadeText(title, 1, 0.4)
	if not data.Wake then
		task.wait(1)
		TweenService:Create(fade, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	end
end

local function wakeDepot()
	fade.BackgroundTransparency = 0
	title.Text = "YOU WAKE UP IN THE DEPOT"
	fadeText(title, 0, 0.6)
	play2D(Sounds.Lock, 0.7)
	TweenService:Create(fade, TweenInfo.new(1.6), { BackgroundTransparency = 1 }):Play()
	subtitle("[The gate is locked. The truck is back in the yard. You don't remember the way here.]", 5)
	task.wait(2.6)
	fadeText(title, 1, 0.5)
end

-- Fear full without anything hunting you: the world goes away for a few seconds.
local function breakdownBlackout(data)
	local secs = data.Seconds or 3
	TweenService:Create(fade, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()
	play2D(Sounds.Corrupt, 0.5)
	shake(0.5, 0.4)
	title.Text = "BREATHE"
	fadeText(title, 0, 0.4)
	task.wait(secs - 0.6)
	fadeText(title, 1, 0.3)
	TweenService:Create(fade, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	subtitle("[You come to, on your feet. Your hands are still shaking.]", 3)
end

-- Morning in bed, then the report.
local function homeMorning(data)
	local cam = workspace.CurrentCamera
	homePanel.Visible = false
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(Layout.HomeWake.From.Position, Layout.HomeWake.To.Position)
	title.Text = "MORNING"
	fadeText(title, 0, 0.6)
	TweenService:Create(fade, TweenInfo.new(1), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(cam, TweenInfo.new(2.8, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(Layout.HomeWake.From2.Position, Layout.HomeWake.To2.Position) }):Play()
	if (data.Count or 0) > 0 then
		subtitle(string.format("[You barely slept. Your nerves will fray faster today (x%.2g).]", data.Shaken or 1), 3)
	else
		subtitle("[You slept through the night.]", 3)
	end
	task.wait(2.8)
	fadeText(title, 1, 0.3)
	cam.CameraType = Enum.CameraType.Custom
	cinematic = false
end

-- The packer blade slams down over the hopper mouth and rises again (local animation).
local function slamBlade(hopper: Instance?)
	local truck = hopper and hopper.Parent
	local blade = truck and truck:FindFirstChild("CompactorBlade") :: BasePart?
	if not blade then
		return
	end
	local up = blade.CFrame
	local down = up * CFrame.new(0, -2.6, 0)
	local t1 = TweenService:Create(blade, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = down })
	t1:Play()
	t1.Completed:Once(function()
		task.wait(0.25)
		TweenService:Create(blade, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { CFrame = up }):Play()
	end)
end

-- Unloading at the tipping edge: the tailgate (hopper, blade, rear lights) swings up on
-- its top hinge, the load slides out and tumbles onto the heap behind the truck, the
-- tailgate shuts again. The server draws the grown heap when the bags have landed.
local TAILGATE_SKIP = { Wheel = true, Box = true, Locker = true, LockerR = true, LockerDoor = true, LockerRDoor = true }
local function unloadScene(data)
	local hopper = data.Part :: BasePart?
	local truck = hopper and hopper.Parent
	if not truck or not truck:IsA("Model") then
		return
	end
	local pivot = truck:GetPivot()
	local hinge = pivot * CFrame.new(0, 8.9, 9)
	local gate = {}
	for _, d in truck:GetChildren() do
		if d:IsA("BasePart") and not TAILGATE_SKIP[d.Name] and pivot:PointToObjectSpace(d.Position).Z > 8.95 then
			table.insert(gate, { Part = d, Rel = hinge:ToObjectSpace(d.CFrame), Home = d.CFrame })
		end
	end
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(a)
		local h = hinge * CFrame.Angles(-math.rad(78) * a, 0, 0)
		for _, e in gate do
			e.Part.CFrame = h * e.Rel
		end
	end)
	playAt(hopper, Sounds.Compact, 0.45, 1.4)
	TweenService:Create(value, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = 1 }):Play()
	-- The load: bags slide out of the mouth and arc onto their places on the heap.
	local mouth = (pivot * CFrame.new(0, 4.2, 11.5)).Position
	local flying = {}
	for k, target in data.Targets or {} do
		task.delay(0.8 + k * 0.1, function()
			local bag = Instance.new("Part")
			bag.Name = "FlyingBag"
			bag.Shape = Enum.PartType.Ball
			bag.Size = Vector3.new(2.3, 1.7, 2.1)
			bag.Color = Color3.fromRGB(18 + (k % 3) * 8, 18 + (k % 2) * 8, 20)
			bag.Material = Enum.Material.Plastic
			bag.Anchored, bag.CanCollide, bag.CanQuery, bag.CanTouch = true, false, false, false
			bag.CFrame = CFrame.new(mouth)
			bag.Parent = workspace
			table.insert(flying, bag)
			local t = Instance.new("NumberValue")
			local from, to = mouth, (target :: CFrame).Position
			t.Changed:Connect(function(a)
				local pos = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 3.5, 0)
				bag.CFrame = CFrame.new(pos) * CFrame.Angles(a * 4, k, a * 3)
			end)
			local tw = TweenService:Create(t, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 1 })
			tw:Play()
			tw.Completed:Once(function()
				t:Destroy()
				if k % 3 == 1 then
					playAt(hopper, Sounds.BagRustle, 0.5, 1.2)
				end
			end)
		end)
	end
	-- Dust where the load comes down.
	task.delay(1.4, function()
		local first = (data.Targets or {})[1]
		if not first then
			return
		end
		local puff = Instance.new("Part")
		puff.Name = "Dust"
		puff.Shape = Enum.PartType.Ball
		puff.Size = Vector3.new(3, 3, 3)
		puff.Color = Color3.fromRGB(110, 100, 86)
		puff.Material = Enum.Material.SmoothPlastic
		puff.Transparency = 0.45
		puff.Anchored, puff.CanCollide, puff.CanQuery, puff.CanTouch, puff.CastShadow = true, false, false, false, false
		puff.CFrame = CFrame.new((first :: CFrame).Position + Vector3.new(0, 1, 0))
		puff.Parent = workspace
		TweenService:Create(puff, TweenInfo.new(2, Enum.EasingStyle.Quad), { Size = Vector3.new(14, 7, 14), Transparency = 1 }):Play()
		task.delay(2.1, function()
			puff:Destroy()
		end)
	end)
	task.delay(2.5, function()
		playAt(hopper, Sounds.Compact, 0.3, 0.9)
		local close = TweenService:Create(value, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 0 })
		close:Play()
		close.Completed:Once(function()
			for _, e in gate do
				e.Part.CFrame = e.Home
			end
			value:Destroy()
		end)
	end)
	-- The server shows the grown heap now; the flying stand-ins go.
	task.delay(3.5, function()
		for _, b in flying do
			b:Destroy()
		end
	end)
end

-- A quarantine locker's door swings open on its front hinge, then shuts.
local function swingLockerDoor(locker: Instance?)
	local truck = locker and locker.Parent
	local door = truck and truck:FindFirstChild(locker.Name .. "Door") :: BasePart?
	if not door then
		return
	end
	local closed = door.CFrame
	local halfLen = door.Size.Z / 2
	local hinge = closed * CFrame.new(0, 0, -halfLen)
	local sign = door:GetAttribute("Swing") or 1
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(a)
		-- Rotate about the hinge by `a` of the full swing.
		door.CFrame = hinge * CFrame.Angles(0, math.rad(100) * sign * a, 0) * CFrame.new(0, 0, halfLen)
	end)
	local t1 = TweenService:Create(value, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Value = 1 })
	t1:Play()
	t1.Completed:Once(function()
		task.wait(0.35)
		local t2 = TweenService:Create(value, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 0 })
		t2:Play()
		t2.Completed:Once(function()
			door.CFrame = closed
			value:Destroy()
		end)
	end)
end

-- Put the camera behind the character, looking where it faces (start spots, exits).
local function cameraBehind(cf: CFrame)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local focus = cf.Position + Vector3.new(0, 1.5, 0)
	cam.CFrame = CFrame.lookAt(focus - look * 10 + Vector3.new(0, 3.5, 0), focus + look * 4)
end

FxEvent.OnClientEvent:Connect(function(data)
	local kind = data.Kind
	if kind == "Night" then
		task.spawn(nightCinematic, data)
	elseif kind == "Unload" then
		task.spawn(unloadScene, data)
		local parts = {}
		for label, count in data.Kinds or {} do
			table.insert(parts, string.format("%d× %s", count, label))
		end
		table.sort(parts)
		local msg = string.format("[%d bag%s onto the heap: %s. Heap: %d]", data.Bags or 0, if data.Bags == 1 then "" else "s", table.concat(parts, ", "), data.Heap or 0)
		if (data.Stuck or 0) > 0 then
			msg ..= " [Something stays inside. The blade won't close all the way.]"
			task.delay(1.2, function()
				shake(0.4, 0.3)
			end)
		end
		subtitle(msg, 5)
	elseif kind == "UnloadEmpty" then
		subtitle(if (data.Stuck or 0) > 0 then "[Nothing comes out. Something inside holds on.]" else "[The compactor is empty.]", 3)
	elseif kind == "HomeStart" then
		task.spawn(homeStart, data)
	elseif kind == "HomeCountered" then
		playAt(data.Part, Sounds.Buy, 0.6, 1)
		subtitle(string.format("[%s] (%s, $%d)", data.Done or "Done.", data.By or "?", data.Price or 0), 3.4)
	elseif kind == "HomeNoMoney" then
		subtitle(string.format('[Not enough money: "%s" costs $%d — you have %s]', data.Cure or "?", data.Price or 0, money(data.Wallet)), 3.4)
	elseif kind == "HomeScare" then
		task.spawn(homeScare, data)
	elseif kind == "HomeSleep" then
		TweenService:Create(fade, TweenInfo.new(0.9), { BackgroundTransparency = 0 }):Play()
		subtitle("[The house is quiet. You fall asleep.]", 2, true)
	elseif kind == "HomeMorning" then
		task.spawn(homeMorning, data)
	elseif kind == "TorchClick" then
		local who = Players:GetPlayerByUserId(data.Who)
		local head = who and who.Character and who.Character:FindFirstChild("Head")
		playAt(head, Sounds.Click, 0.5, 1)
	elseif kind == "TorchEmpty" then
		subtitle("[Your torch flickers out — the battery is dead]", 3)
	elseif kind == "Down" then
		if data.Who == player.UserId then
			task.delay(1.6, function()
				subtitle("[You're down. You can't get up on your own.]", 4)
			end)
		else
			subtitle(string.format("[%s is down — get to them and revive them]", data.Name or "Your partner"), 4)
		end
	elseif kind == "Revived" then
		subtitle(string.format("[%s helps %s back on their feet]", data.By or "Someone", if data.Who == player.UserId then "you" else (data.Name or "them")), 3)
	elseif kind == "Blackout" then
		task.spawn(dayOverBlackout, data)
	elseif kind == "WakeDepot" then
		task.spawn(wakeDepot)
	elseif kind == "Breakdown" then
		task.spawn(breakdownBlackout, data)
	elseif kind == "PartnerBlackout" then
		subtitle(string.format("[%s stares into nothing for a moment]", data.Who or "Your partner"), 3)
	elseif kind == "ChaseStart" then
		play2D(Sounds.Corrupt, 0.9)
		shake(0.4, 0.4)
		subtitle(string.format("[Your nerves give out. Behind you: the %s. It followed you home — and now it's here. RUN: the cab, or a street lamp.]", string.lower(data.Name or "thing")), 5)
	elseif kind == "ChaseEnd" then
		subtitle(if data.Why == "cab" then "[You slam the cab door. Whatever it was, it's gone.]" elseif data.Why == "light" then "[It won't come into the light. After a while, it's just gone.]" else "[It stops. It turns. It's gone — for now.]", 4)
	elseif kind == "PartnerChased" then
		play2D(Sounds.Corrupt, 0.4)
		subtitle(string.format("[Something is after %s — the %s]", data.Who or "your partner", string.lower(data.Name or "thing")), 4)
	elseif kind == "Caught" then
		task.spawn(caughtScare, data)
	elseif kind == "PartnerCaught" then
		play2D(Sounds.Corrupt, 0.7)
		subtitle(string.format("[The %s got %s. Get to them and revive them!]", string.lower(data.Name or "thing"), data.Who or "your partner"), 4.5)
	elseif kind == "Leaving" then
		if data.ById ~= player.UserId then
			subtitle(string.format("[%s got in — the truck leaves in %d seconds]", data.By or "Your partner", data.Seconds or 10), 3.4)
		end
	elseif kind == "LeavingCancelled" then
		subtitle("[The truck waits — someone is down]", 3)
	elseif kind == "Strike" then
		play2D(Sounds.Clock, 0.9)
		title.Text = string.format("WARNING %d / %d", data.Count or 1, data.Max or 3)
		fadeText(title, 0, 0.3)
		task.delay(2.6, function()
			fadeText(title, 1, 0.5)
		end)
		subtitle(string.format("[Bag Busters: %s.%s]", data.Reason or "?", if data.Over then " That was the last one." else ""), 4.5)
	elseif kind == "Terminated" then
		play2D(Sounds.Static, 0.8)
		subtitle('[The phone rings. A tired voice: "Don\'t come in tomorrow. Leave the keys in the truck."]', 6)
	elseif kind == "Tore" then
		subtitle(if data.Carrier == player.UserId then "[The soggy bag tears as you jump — you drop it]" else "[The soggy bag tears and drops]", 3)
	elseif kind == "Scuttle" then
		playAt(data.Part, Sounds.Squeak, 0.5, 1)
		subtitle("[Something skitters away on little legs]", 2.4, true)
	elseif kind == "Repaired" then
		playAt(data.Part, Sounds.Compact, 0.35)
		if data.Covered then
			subtitle(string.format("[%s patches the compactor — the company pays, and writes it down]", data.By or "You"), 3.4)
		else
			subtitle(string.format("[%s patches the compactor — %s. Wallet: %s]", data.By or "You", money(-(data.Cost or 0)), money(data.Wallet)), 3.4)
		end
	elseif kind == "AirBrake" then
		playAt(data.Part, Sounds.AirBrake, 0.55)
	elseif kind == "Place" then
		-- Spawn / restart spot: settle locally (the client owns its character), then aim the camera.
		task.spawn(function()
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - data.CF.Position).Magnitude > 2 then
				char:PivotTo(data.CF)
			end
			cameraBehind(data.CF)
			task.wait(0.1)
			cameraBehind(data.CF)
		end)
	elseif kind == "Exit" then
		-- Leave the cab: short fade, the cab door, stand up locally, step out next to the truck.
		blink(0.25)
		local world = workspace:FindFirstChild("GarbageManWorld")
		local cabDoor = world and world:FindFirstChild("Truck") and world.Truck:FindFirstChild("CabDoor")
		playAt(cabDoor, Sounds.Lock, 0.6)
		task.spawn(function()
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum then
				return
			end
			hum.Sit = false
			for _ = 1, 10 do
				if hum.SeatPart == nil then
					break
				end
				task.wait(0.05)
			end
			for _ = 1, 3 do
				local root = char:FindFirstChild("HumanoidRootPart")
				if root and (root.Position - data.CF.Position).Magnitude > 2 then
					char:PivotTo(data.CF)
				end
				task.wait(0.15)
			end
			cameraBehind(data.CF)
		end)
	elseif kind == "TruckBeep" then
		beepPattern(data.Part)
	elseif kind == "Engine" then
		playAt(data.Part, if data.On then Sounds.EngineStart else Sounds.EngineStop, 0.8)
		setEngineLoop(data.On, data.Part)
	elseif kind == "Compact" then
		slamBlade(data.Part)
		playAt(data.Part, Sounds.Compact, 0.55)
		shake(0.35, 0.35)
	elseif kind == "Stored" then
		swingLockerDoor(data.Part)
		playAt(data.Part, Sounds.Lock, 0.8)
	elseif kind == "PickUp" then
		playAt(data.Part, Sounds.PickUp, 0.7)
	elseif kind == "Heavy" then
		if data.Carrier and data.Carrier ~= player.UserId then
			subtitle("[Your partner staggers — the bag is far heavier than it looks]", 3.4)
		else
			subtitle("[The bag drags at your arms — far heavier than it looks]", 3.4)
		end
	elseif kind == "Corrupt" then
		play2D(Sounds.Corrupt, 0.5)
	elseif kind == "ClockOut" then
		playAt(data.Part, Sounds.Clock, 0.9)
	elseif kind == "Shop" then
		openShop()
	elseif kind == "Bought" then
		playAt(data.Part, Sounds.Buy, 0.8)
		if data.Scanner == ScannerCatalog.Belt.Id then
			subtitle("[Utility belt: one more device slot for everyone]", 2.6)
		else
			local item = ScannerCatalog.Items[data.Scanner]
			subtitle(string.format("[%s bought — one for each of you, in the equipment locker]", item and item.Name or "Scanner"), 3)
		end
	elseif kind == "Scan" then
		task.spawn(runScan, data)
	elseif kind == "ScanEmpty" then
		showReadout(data.Scanner, "BATTERY EMPTY — RECHARGES TOMORROW", Color3.fromRGB(220, 150, 80), false)
	elseif kind == "ScanNothing" then
		showReadout(data.Scanner, "NO PICKUP IN RANGE", Color3.fromRGB(170, 170, 170), false)
	end
end)

---------------------------------------------------------------- world effects
-- Anything that repeats a sound: the beeper (truck reverse pattern) and generic emitters.
local lastSound = {}
task.spawn(function()
	while true do
		task.wait(0.25)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			for _, b in CollectionService:GetTagged("GM_Beeper") do
				if b:IsDescendantOf(workspace) and b:GetAttribute("Active") then
					local range = b:GetAttribute("Range") or 45
					local interval = b:GetAttribute("Interval") or 4.5
					if (b.Position - root.Position).Magnitude <= range and os.clock() - (lastSound[b] or 0) >= interval then
						lastSound[b] = os.clock()
						beepPattern(b)
						subtitle("[Reverse beeping — from " .. tostring(b:GetAttribute("Source") or "somewhere close") .. "]", 3.2, true)
					end
				end
			end
			for _, b in CollectionService:GetTagged("GM_Emitter") do
				if b:IsDescendantOf(workspace) and b:GetAttribute("Active") then
					local range = b:GetAttribute("Range") or 30
					local interval = b:GetAttribute("Interval") or 5
					if (b.Position - root.Position).Magnitude <= range and os.clock() - (lastSound[b] or 0) >= interval then
						lastSound[b] = os.clock()
						playAt(b, Sounds[b:GetAttribute("Sound") or ""], 0.8, 4)
						subtitle(string.format(b:GetAttribute("Text") or "[%s]", tostring(b:GetAttribute("Source") or "somewhere close")), 3.2, true)
					end
				end
			end
		end
	end
end)

-- Moving shadows (the bag itself never moves) and faint radioactive glows.
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for _, s in CollectionService:GetTagged("GM_LivingShadow") do
		local pivot = s:GetAttribute("Pivot")
		local length = s:GetAttribute("Length")
		if pivot and length and s:IsDescendantOf(workspace) then
			local seed = (pivot.Position.Z % 7)
			local angle = math.sin(t * 0.8 + seed) * 0.85 + math.sin(t * 2.1 + seed) * 0.15
			local len = length * (1 + 0.38 * math.sin(t * 1.3 + seed))
			s.Size = Vector3.new(s.Size.X, s.Size.Y, len)
			s.CFrame = pivot * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0.04, len / 2 - 0.4)
		end
	end
	for _, b in CollectionService:GetTagged("GM_Radiant") do
		local glow = b:FindFirstChild("Glow")
		if glow and b:IsDescendantOf(workspace) then
			local seed = (b.Position.Z % 5)
			-- Short green pulse roughly every six seconds.
			glow.Brightness = math.max(0, math.sin(t * 1.05 + seed)) ^ 8 * 1.3
		end
	end
end)

-- Cold spots: the headlamp stutters and breath fogs close to them.
local lastCold = 0
task.spawn(function()
	while true do
		task.wait(0.08)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local head = char and char:FindFirstChild("Head")
		local fl = char and char:FindFirstChild("Flashlight")
		local lamp = fl and fl:FindFirstChild("Torch", true)
		if root and lamp then
			local cold = false
			for _, b in CollectionService:GetTagged("GM_Cold") do
				if b:IsDescendantOf(workspace) and (b.Position - root.Position).Magnitude <= (b:GetAttribute("Range") or 10) then
					cold = true
					break
				end
			end
			if cold then
				lamp.Brightness = if math.random() < 0.35 then 0.05 else 6
				if os.clock() - lastCold > 9 then
					lastCold = os.clock()
					play2D(Sounds.Cold, 0.5)
					subtitle("[Your breath fogs. The torch stutters.]", 3, true)
				end
			else
				lamp.Brightness = 6
			end
		end
	end
end)

-- Secured "doubled" bags copy themselves once more when you step up to the glass.
local duplicated = {}
task.spawn(function()
	while true do
		task.wait(0.3)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			for _, bag in CollectionService:GetTagged("GM_Duplicator") do
				if not duplicated[bag] and bag:IsDescendantOf(workspace) and (bag.Position - root.Position).Magnitude < 14 then
					duplicated[bag] = true
					local model = bag.Parent
					local copy = model:Clone()
					local copyBag = copy:FindFirstChild("Bag")
					if copyBag then
						CollectionService:RemoveTag(copyBag, "GM_Duplicator")
						duplicated[copyBag] = true
					end
					copy:PivotTo(model:GetPivot() * CFrame.new(1.2, 0, 0))
					copy.Name = "Copy"
					copy.Parent = model.Parent
				end
			end
		end
	end
end)

-- Ordinary residents behind the windows (tag GM_Resident) move a little: sitting ones
-- look around and lift an arm now and then (a remote, a cup), standing ones walk to and
-- fro with swinging arms and legs. Only the parts are moved locally; eyes and hair are
-- welded to the head and come along.
type Resident = { Base: CFrame, Mode: string, Wander: number, Seed: number, Parts: { { Part: BasePart, Offset: CFrame } }, Nods: boolean }
local residents: { [Instance]: Resident | false } = {}
local function setupResident(m: Model): Resident | false
	local base = m:GetAttribute("Base")
	if typeof(base) ~= "CFrame" then
		return false
	end
	local parts = {}
	local nods = false
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and not p:FindFirstChildOfClass("WeldConstraint") then
			table.insert(parts, { Part = p, Offset = base:ToObjectSpace(p.CFrame) })
			if CollectionService:HasTag(p, "GM_Nod") then
				nods = true
			end
		end
	end
	return {
		Base = base,
		Mode = m:GetAttribute("Mode") or "sit",
		Wander = m:GetAttribute("Wander") or 0,
		Seed = base.Position.X % 7 + base.Position.Z % 3,
		Parts = parts,
		Nods = nods,
	}
end
-- Turn `offset` about a pivot point (in the figure's local space) by `rot`.
local function about(pivot: Vector3, rot: CFrame, offset: CFrame): CFrame
	return CFrame.new(pivot) * rot * CFrame.new(-pivot) * offset
end
local function animateResident(r: Resident, t: number)
	local s = t + r.Seed * 3
	if r.Mode == "stand" then
		-- To and fro along the room: slow at the ends (standing about), turning into
		-- the direction of the walk.
		local phase = s * 0.55
		local x = r.Wander * math.sin(phase)
		local speed = math.cos(phase) -- -1..1
		local walking = math.abs(speed)
		local yaw = math.rad(80) * speed
		local stride = math.sin(s * 6.5) * math.rad(28) * walking
		local body = r.Base * CFrame.new(x, 0.08 * walking * math.abs(math.sin(s * 6.5)), 0) * CFrame.Angles(0, yaw, 0)
		for _, e in r.Parts do
			local o = e.Offset
			local name = e.Part.Name
			local side = if o.Position.X > 0 then 1 else -1
			local cf = o
			if name == "Leg" then
				cf = about(Vector3.new(o.Position.X, 2.7, o.Position.Z), CFrame.Angles(stride * side, 0, 0), o)
			elseif name == "Arm" then
				cf = about(Vector3.new(o.Position.X, 4.9, o.Position.Z), CFrame.Angles(-stride * side * 0.8, 0, 0), o)
			elseif name == "Head" then
				cf = o * CFrame.Angles(0, math.rad(20) * math.sin(s * 0.9), 0)
			end
			e.Part.CFrame = body * cf
		end
	else
		-- Sitting: every ~11 s one arm comes up (remote, cup), the head looks about.
		local lift = math.max(0, math.sin(s * 0.57)) ^ 6
		for _, e in r.Parts do
			local o = e.Offset
			local name = e.Part.Name
			if name == "Arm" and o.Position.X > 0 then
				local shoulder = Vector3.new(o.Position.X, o.Position.Y + 0.9, o.Position.Z)
				e.Part.CFrame = r.Base * about(shoulder, CFrame.Angles(math.rad(-75) * lift, 0, 0), o)
			elseif name == "Head" and not r.Nods then
				e.Part.CFrame = r.Base * o * CFrame.Angles(math.rad(4) * math.sin(s * 0.4), math.rad(28) * math.sin(s * 0.23), 0)
			elseif name == "Torso" then
				e.Part.CFrame = r.Base * o * CFrame.Angles(0, math.rad(3) * math.sin(s * 0.31), 0)
			end
		end
	end
end

-- House windows (HouseScenes): TV light, blinking and sick lights, the pacing shape
-- behind the blinds and the resident whose head follows you.
local tvNext = {}
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local camPos = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or Vector3.zero
	for _, m in CollectionService:GetTagged("GM_Resident") do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			local r = residents[m]
			if r == nil then
				r = setupResident(m)
				residents[m] = r
				m.AncestryChanged:Connect(function()
					if not m:IsDescendantOf(workspace) then
						residents[m] = nil
					end
				end)
			end
			if r and (r.Base.Position - camPos).Magnitude < 120 then
				animateResident(r, t)
			end
		end
	end
	for _, screen in CollectionService:GetTagged("GM_TVFlicker") do
		local l = screen:FindFirstChild("Light")
		if l and screen:IsDescendantOf(workspace) and t >= (tvNext[screen] or 0) then
			if screen:GetAttribute("Mode") == "static" then
				-- Snow: fast grey/white noise.
				tvNext[screen] = t + 0.04 + math.random() * 0.05
				local g = 0.55 + math.random() * 0.45
				screen.Color = Color3.new(g, g, g)
				l.Color = Color3.new(g * 0.9, g * 0.95, g)
				l.Brightness = 1.2 + math.random() * 1.4
			else
				-- A programme: cuts every now and then, blue-white light.
				tvNext[screen] = t + 0.12 + math.random() * 0.6
				local hue = 0.55 + math.random() * 0.12
				local c = Color3.fromHSV(hue, 0.25 + math.random() * 0.4, 0.6 + math.random() * 0.4)
				screen.Color = c
				l.Color = c
				l.Brightness = 0.6 + math.random() * 1.6
			end
		end
	end
	for _, lamp in CollectionService:GetTagged("GM_Blink") do
		local l = lamp:FindFirstChild("Light")
		if l and lamp:IsDescendantOf(workspace) then
			-- Three short beeps, then a pause, like the truck's reverse beeper.
			-- "Subtle" lamps (day 2) only do it every other cycle.
			local phase = t % 2.4
			local quiet = lamp:GetAttribute("Subtle") and math.floor(t / 2.4) % 2 == 1
			local on = quiet or not (phase < 1.5 and (phase % 0.5) < 0.22)
			l.Enabled = on
			lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			lamp.Color = if on then lamp:GetAttribute("OnColor") or lamp.Color else Color3.fromRGB(60, 58, 54)
		end
	end
	for _, lamp in CollectionService:GetTagged("GM_FlickerLamp") do
		local l = lamp:FindFirstChildOfClass("PointLight")
		if l and lamp:IsDescendantOf(workspace) then
			-- Mostly on, with short stuttering dropouts every few seconds.
			local seed = lamp.Position.Z % 7
			local phase = (t + seed) % 4.3
			local off = phase < 0.6 and math.noise(t * 9, seed) > 0
			l.Enabled = not off
			lamp.Material = if off then Enum.Material.SmoothPlastic else Enum.Material.Neon
		end
	end
	-- At home: the empty rocking chair rocks, the cellar bulb swings on its cord.
	for _, m in CollectionService:GetTagged("GM_Rock") do
		local pivot, base = m:GetAttribute("RockPivot"), m:GetAttribute("RockBase")
		if pivot and base and m:IsA("Model") and m:IsDescendantOf(workspace) then
			local a = math.rad(9) * math.sin(t * 1.6)
			m:PivotTo(pivot * CFrame.Angles(a, 0, 0) * pivot:ToObjectSpace(base))
		end
	end
	for _, p in CollectionService:GetTagged("GM_Swing") do
		local pivot, base = p:GetAttribute("SwingPivot"), p:GetAttribute("SwingBase")
		if pivot and base and p:IsA("BasePart") and p:IsDescendantOf(workspace) then
			local a = math.rad(7) * math.sin(t * 1.1)
			local b = math.rad(4) * math.sin(t * 0.7 + 1)
			p.CFrame = pivot * CFrame.Angles(b, 0, a) * pivot:ToObjectSpace(base)
		end
	end
	-- True forms: ghosts drift up and down, flesh breathes, the mimic's eye blinks.
	for _, m in CollectionService:GetTagged("GM_Float") do
		local base = m:GetAttribute("BaseCF")
		if base and m:IsA("Model") and m:IsDescendantOf(workspace) then
			local seed = base.Position.Z % 3
			m:PivotTo(base * CFrame.new(0, 0.35 + 0.3 * math.sin(t * 1.2 + seed), 0) * CFrame.Angles(0, 0.15 * math.sin(t * 0.7 + seed), 0))
		end
	end
	for _, b in CollectionService:GetTagged("GM_Pulse") do
		local size = b:GetAttribute("BaseSize")
		if size and b:IsDescendantOf(workspace) then
			local k = 1 + 0.06 * math.sin(t * 2.2 + b.Position.X * 3)
			b.Size = size * k
		end
	end
	for _, eye in CollectionService:GetTagged("GM_RedBlink") do
		local l = eye:FindFirstChild("Light")
		if eye:IsDescendantOf(workspace) then
			local on = (t % 1) < 0.5
			eye.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			if l then
				l.Enabled = on
			end
		end
	end
	for _, head in CollectionService:GetTagged("GM_Nod") do
		local base = head:GetAttribute("NodBase")
		if base and head:IsDescendantOf(workspace) then
			-- Dozing: the chin sinks slowly now and then, then jerks back up.
			local seed = base.Position.X % 5
			local sink = math.max(0, math.sin(t * 0.5 + seed)) ^ 4
			head.CFrame = base * CFrame.Angles(-math.rad(22) * sink, 0, 0)
		end
	end
	for _, lamp in CollectionService:GetTagged("GM_SickLight") do
		local l = lamp:FindFirstChild("Light")
		if l and lamp:IsDescendantOf(workspace) then
			l.Brightness = 0.9 + 0.8 * (0.5 + 0.5 * math.sin(t * 1.7))
		end
	end
	for _, m in CollectionService:GetTagged("GM_Pacer") do
		local a, b = m:GetAttribute("A"), m:GetAttribute("B")
		if a and b and m:IsDescendantOf(workspace) and m:IsA("Model") then
			local period = m:GetAttribute("Period") or 5
			local s = 0.5 - 0.5 * math.cos(t * 2 * math.pi / period)
			m:PivotTo(a:Lerp(b, s))
		end
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for _, head in CollectionService:GetTagged("GM_Watcher") do
		local base = head:GetAttribute("Base")
		if base and head:IsDescendantOf(workspace) then
			local goal = base
			if root and (root.Position - base.Position).Magnitude < 60 then
				-- Turn (yaw only, at most 75 degrees) to face the player.
				local toPlayer = base:PointToObjectSpace(root.Position)
				local yaw = math.clamp(math.atan2(-toPlayer.X, -toPlayer.Z), math.rad(-75), math.rad(75))
				goal = base * CFrame.Angles(0, yaw, 0)
			end
			head.CFrame = head.CFrame:Lerp(goal, math.clamp(dt * 1.5, 0, 1))
		end
	end
end)

-- Carry pose: characters marked GM_Carry by the server hold their arms out in front.
-- Applied after the animator each frame (Stepped), for Motor6D and AnimationConstraint joints.
local CARRY_ARMS = {
	{ "RightUpperArm", "RightShoulder", 1 },
	{ "LeftUpperArm", "LeftShoulder", 1 },
	{ "Torso", "Right Shoulder", 0 },
	{ "Torso", "Left Shoulder", 0 },
}
RunService.Stepped:Connect(function()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local mode = char and char:GetAttribute("GM_Carry")
		if mode and mode > 0 then
			local angle = math.rad(if mode == 2 then 45 else 70)
			for _, j in CARRY_ARMS do
				local holder = char:FindFirstChild(j[1])
				local joint = holder and holder:FindFirstChild(j[2])
				if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
					local rot
					if j[3] == 1 then
						rot = CFrame.Angles(angle, 0, 0) -- R15: rotate about the shoulder's X axis
					else
						rot = CFrame.Angles(0, 0, if j[2] == "Right Shoulder" then angle else -angle) -- R6
					end
					joint.Transform = rot * joint.Transform
				end
			end
		elseif char and p:GetAttribute("GM_Torch") then
			-- Torch on: the right arm holds the flashlight out in front, held still (the walk
			-- animation no longer swings it). The beam follows the view, ~10° below it so the
			-- path in front is lit; the partner's points down the road.
			local pitch = math.rad(-16)
			if p == player then
				local look = math.asin(math.clamp(workspace.CurrentCamera.CFrame.LookVector.Y, -0.95, 0.95))
				pitch = math.clamp(look - math.rad(10), math.rad(-70), math.rad(45))
			end
			local angle = math.rad(90) + pitch
			for k = 1, 3, 2 do
				local j = CARRY_ARMS[k]
				local holder = char:FindFirstChild(j[1])
				local joint = holder and holder:FindFirstChild(j[2])
				if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
					joint.Transform = if j[3] == 1 then CFrame.Angles(angle, 0, 0) else CFrame.Angles(0, 0, angle)
				end
			end
			for _, jn in { { "RightLowerArm", "RightElbow" }, { "RightHand", "RightWrist" } } do
				local holder = char:FindFirstChild(jn[1])
				local joint = holder and holder:FindFirstChild(jn[2])
				if joint and joint:IsA("Motor6D") then
					joint.Transform = CFrame.identity
				end
			end
			local fl = char:FindFirstChild("Flashlight")
			local emit = fl and fl:FindFirstChild("Emitter")
			local aim = emit and emit:FindFirstChild("TorchAim")
			if aim and aim:IsA("Motor6D") then
				aim.Transform = CFrame.Angles(pitch, 0, 0)
			end
		end
	end
end)

-- Cab view: everyone gets our own chase camera behind the truck (first-person players
-- too; they are back in first person once they get out). The default camera would pop
-- into the head, because the (anchored) cab roof and walls block its view. Right mouse / touch drag / right stick orbits, the wheel zooms, and
-- after a moment without input the view swings back behind the truck.
-- The roof beacon flashes while the engine runs.
local origMaxZoom, origMinZoom = player.CameraMaxZoomDistance, player.CameraMinZoomDistance
local inCab = false
local cabFirstPerson = false
local wasFirstPerson = false
local footZoom = 12.5 -- camera distance on foot, given back after the cab
local CHASE_MIN, CHASE_MAX = 16, 60
local chase = { On = false, Seat = nil :: BasePart?, Yaw = 0, Pitch = math.rad(20), Dist = 34, Heading = nil :: Vector3?, LastInput = 0, Dragging = false }

local function chaseInput(dx: number, dy: number)
	chase.Yaw -= dx
	chase.Pitch = math.clamp(chase.Pitch + dy, math.rad(4), math.rad(60))
	chase.LastInput = os.clock()
end

UserInputService.InputBegan:Connect(function(input, processed)
	if chase.On and not processed and input.UserInputType == Enum.UserInputType.MouseButton2 then
		chase.Dragging = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 and chase.Dragging then
		chase.Dragging = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end)
UserInputService.InputChanged:Connect(function(input, processed)
	if not chase.On then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		chase.Dist = math.clamp(chase.Dist - input.Position.Z * 4, CHASE_MIN, CHASE_MAX)
	elseif input.UserInputType == Enum.UserInputType.MouseMovement and chase.Dragging then
		chaseInput(input.Delta.X * 0.006, input.Delta.Y * 0.006)
	elseif input.UserInputType == Enum.UserInputType.Touch and not processed then
		chaseInput(input.Delta.X * 0.008, input.Delta.Y * 0.008)
	end
end)

local function chaseStart(seat: BasePart)
	chase.On, chase.Seat = true, seat
	chase.Yaw, chase.Heading, chase.LastInput = 0, nil, 0
	workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
end

local function chaseStop()
	if not chase.On then
		return
	end
	chase.On, chase.Seat = false, nil
	if chase.Dragging then
		chase.Dragging = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	if not cinematic then
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end

local chaseRay = RaycastParams.new()
chaseRay.FilterType = Enum.RaycastFilterType.Exclude
chaseRay.RespectCanCollide = true
RunService:BindToRenderStep("GM_CabChase", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local seat = chase.Seat
	if not chase.On or cinematic or not seat or not seat.Parent then
		return
	end
	local cam = workspace.CurrentCamera
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	-- Gamepad right stick
	for _, st in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if st.KeyCode == Enum.KeyCode.Thumbstick2 and st.Position.Magnitude > 0.2 then
			chaseInput(st.Position.X * dt * 2.5, -st.Position.Y * dt * 2)
		end
	end
	-- Swing back behind the truck after 2.5 s without input.
	if not chase.Dragging and os.clock() - chase.LastInput > 2.5 then
		chase.Yaw *= math.exp(-dt * 1.5)
	end
	local fwd = seat.CFrame.LookVector * Vector3.new(1, 0, 1)
	fwd = if fwd.Magnitude > 1e-3 then fwd.Unit else Vector3.new(0, 0, -1)
	chase.Heading = if chase.Heading then chase.Heading:Lerp(fwd, math.min(1, dt * 4)).Unit else fwd
	local dir = CFrame.fromAxisAngle(Vector3.yAxis, chase.Yaw):VectorToWorldSpace(chase.Heading)
	local truck = seat.Parent
	local focus = seat.Position + Vector3.new(0, 4, 0)
	local back = -dir * math.cos(chase.Pitch) + Vector3.yAxis * math.sin(chase.Pitch)
	local dist = chase.Dist
	-- Stop short of houses and trees between truck and camera (the truck itself is ignored).
	chaseRay.FilterDescendantsInstances = { truck :: Instance, player.Character :: Instance }
	local hit = workspace:Raycast(focus, back * dist, chaseRay)
	if hit then
		dist = math.max(4, hit.Distance - 1)
	end
	cam.CFrame = CFrame.lookAt(focus + back * dist, focus + dir * 8)
	cam.Focus = CFrame.new(focus)
end)

local lightBar: { BasePart } = {}
local lightBarOf: Instance? = nil
local lightBarAt = 0
RunService.Heartbeat:Connect(function()
	if homePanel.Visible and current and current.Home then
		local left = math.max(0, math.floor(current.Home.EndsAt - workspace:GetServerTimeNow()))
		homeHeader.Text = string.format("TONIGHT AT HOME · asleep in %d:%02d", left // 60, left % 60)
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local seated = seat ~= nil and (seat.Name == "DriverSeat" or seat.Name == "PassengerSeat")
	if not seated and not inCab and not cinematic then
		local cam = workspace.CurrentCamera
		local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
		if cam and head and cam.CameraType == Enum.CameraType.Custom then
			local d = (cam.CFrame.Position - head.Position).Magnitude
			wasFirstPerson = d < 2
			if not wasFirstPerson then
				footZoom = d
			end
		end
	end
	if seated ~= inCab then
		inCab = seated
		if seated then
			blink(0.1)
			-- Was the player in first person just before getting in? (Measured while still on
			-- foot: once seated, the cab roof may already have pushed the camera into the head.)
			-- Everyone sees the truck from behind while riding, first person included;
			-- first person comes back when getting out.
			cabFirstPerson = wasFirstPerson
			chaseStart(seat :: BasePart)
		else
			local wasChase = chase.On
			chaseStop()
			player.CameraMaxZoomDistance = origMaxZoom
			player.CameraMinZoomDistance = origMinZoom
			if cabFirstPerson then
				player.CameraMaxZoomDistance = 0.5
				task.delay(0.3, function()
					if not inCab then
						player.CameraMaxZoomDistance = origMaxZoom
					end
				end)
			elseif wasChase then
				-- The default camera may have collapsed under the cab roof meanwhile: push it back
				-- out to the on-foot distance for a moment, then free the zoom again.
				player.CameraMinZoomDistance = math.clamp(footZoom, origMinZoom, origMaxZoom)
				task.delay(0.3, function()
					if not inCab then
						player.CameraMinZoomDistance = origMinZoom
					end
				end)
			end
		end
	end
	local world = workspace:FindFirstChild("GarbageManWorld")
	local truck = world and world:FindFirstChild("Truck")
	local beacon = truck and truck:FindFirstChild("Beacon")
	local l = beacon and beacon:FindFirstChildOfClass("PointLight")
	if l and truck:GetAttribute("EngineOn") then
		l.Brightness = if (os.clock() * 2.5) % 1 < 0.5 then 2.2 else 0.15
	end
	-- Light bar: left and right halves (red + white each) take turns while the engine runs.
	if truck then
		-- Re-collect now and then: the segments may replicate after the truck itself.
		if lightBarOf ~= truck or os.clock() - lightBarAt > 2 then
			lightBarOf = truck
			lightBarAt = os.clock()
			lightBar = {}
			for _, c in truck:GetChildren() do
				if c.Name == "LightBar" and c:IsA("BasePart") then
					table.insert(lightBar, c)
				end
			end
		end
		local on = truck:GetAttribute("EngineOn") == true
		local beat = math.floor(os.clock() * 4) % 2
		for _, seg in lightBar do
			local lit = on and seg:GetAttribute("Phase") == beat
			local c = seg:GetAttribute("LampColor") or seg.Color
			seg.Color = if lit then c else c:Lerp(Color3.new(0, 0, 0), 0.65)
			seg.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			local pl = seg:FindFirstChildOfClass("PointLight")
			if pl then
				pl.Enabled = lit
			end
		end
	end
end)

-- Performance: lights inside houses far from the camera are switched off by setting
-- their range to 0 (animations keep driving Enabled/Brightness).
task.spawn(function()
	while true do
		task.wait(0.5)
		local cam = workspace.CurrentCamera
		local world = workspace:FindFirstChild("GarbageManWorld")
		local street = world and world:FindFirstChild("Street")
		if cam and street then
			local camPos = cam.CFrame.Position
			for _, hf in street:GetChildren() do
				local scene = hf:FindFirstChild("Scene")
				local anchor = hf:FindFirstChild("WindowGlass")
				if scene and anchor then
					local near = (anchor.Position - camPos).Magnitude < 150
					for _, l in scene:GetDescendants() do
						if l:IsA("Light") then
							local orig = l:GetAttribute("GM_Range")
							if not orig then
								orig = l.Range
								l:SetAttribute("GM_Range", orig)
							end
							l.Range = if near then orig else 0
						end
					end
				end
			end
		end
		-- Escaped anomalies watch from a distance and are gone once you come close.
		local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if myRoot then
			for _, m in CollectionService:GetTagged("GM_Vanish") do
				if m:IsA("Model") and m:IsDescendantOf(workspace) and not m:GetAttribute("Gone") then
					local dist = (m:GetPivot().Position - myRoot.Position).Magnitude
					if dist < 28 then
						m:SetAttribute("Gone", true) -- local only
						play2D(Sounds.Corrupt, 0.35)
						subtitle(string.format("[Something from yesterday's load — the %s — was standing there]", string.lower(m:GetAttribute("Name") or "thing")), 3.4, true)
						for _, p in m:GetDescendants() do
							if p:IsA("BasePart") then
								TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 1 }):Play()
							elseif p:IsA("Light") then
								p.Enabled = false
							elseif p:IsA("ParticleEmitter") then
								p.Enabled = false
							end
						end
					end
				end
			end
		end
	end
end)

-- Carrying a bag: it rustles with every few steps (slower with a heavy one), and
-- ordinary trash also clatters now and then (cans, bottles). Anomalies only rustle.
-- Played for every crew member's character, so you hear your partner's bag too.
task.spawn(function()
	local nextStep = {}
	while true do
		task.wait(0.1)
		local now = os.clock()
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local carry = char and char:GetAttribute("GM_Carry") or 0
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if carry > 0 and hum and root and hum.MoveDirection.Magnitude > 0.1 then
				if now >= (nextStep[p] or 0) then
					nextStep[p] = now + (if carry == 2 then 0.85 else 0.55) + math.random() * 0.15
					playAt(root, Sounds.BagRustle, 0.28 + math.random() * 0.12, 0.6)
					if char:GetAttribute("GM_CarryNormal") and math.random() < 0.45 then
						task.delay(math.random() * 0.2, function()
							playAt(root, Sounds.BagClatter, 0.22 + math.random() * 0.12, 1.2)
						end)
					end
				end
			else
				nextStep[p] = nil
			end
		end
	end
end)

-- Fear meter, vignette, heartbeat, frozen state; torch on L (and a touch button).
local heartbeat = make("Sound", SoundService, { Name = "GMHeartbeat", SoundId = Sounds.Heartbeat or "", Looped = true, Volume = 0, SoundGroup = groups.GM_Effects })
if Sounds.Heartbeat and Sounds.Heartbeat ~= "" then
	heartbeat:Play()
end
RunService.RenderStepped:Connect(function()
	local fear = player:GetAttribute("GM_Fear") or 0
	local down = player:GetAttribute("GM_Down") == true
	local showHud = current ~= nil and (current.Phase == "AtStop" or current.Phase == "Driving" or current.Phase == "Depot")
	nerves.Visible = showHud
	nervesFill.Size = UDim2.fromScale(fear / 100, 1)
	nervesFill.BackgroundColor3 = Color3.fromRGB(200, 160, 90):Lerp(Color3.fromRGB(220, 40, 40), math.clamp((fear - 50) / 50, 0, 1))
	local bat = player:GetAttribute("GM_Battery") or 100
	-- The torch lives in the device bar now (slot 1, battery cells); no text line here.
	torchLabel.Visible = false
	local _ = bat
	local intensity = if down then 1 else math.clamp((fear - 45) / 55, 0, 1)
	vignette.GroupTransparency = 1 - intensity * 0.92
	heartbeat.Volume = math.clamp((fear - 55) / 45, 0, 1) * 0.9 + (if down then 0.3 else 0)
	heartbeat.PlaybackSpeed = 0.85 + fear / 250
	frozenText.Visible = down
	if down then
		local helpers = 0
		for _, id in (current and current.CrewIds or {}) do
			local p = Players:GetPlayerByUserId(id)
			if p and p ~= player and not p:GetAttribute("GM_Down") then
				helpers += 1
			end
		end
		frozenText.Text = if helpers > 0 then "YOU'RE DOWN — your partner can revive you" else "YOU'RE DOWN"
	end
end)

---------------------------------------------------------------- chase, countdown, lying, music
-- Background music: a low tonal bed at night outside (quieter in the cab and the depot),
-- and a building tension layer while something hunts you or your partner.
local music = make("Sound", SoundService, { Name = "GMMusic", SoundId = Sounds.Music or "", Looped = true, Volume = 0, SoundGroup = groups.GM_Music })
local chaseMusic = make("Sound", SoundService, { Name = "GMChaseMusic", SoundId = Sounds.ChaseMusic or "", Looped = true, Volume = 0, SoundGroup = groups.GM_Music })
if Sounds.Music and Sounds.Music ~= "" then
	music:Play()
end
local MUSIC_LEVEL = { Depot = 0.25, Driving = 0.35, AtStop = 0.6, Return = 0.35, Night = 0.4, Home = 0.45 }
local lyingDone = false
local lastBeat = 0
RunService.Heartbeat:Connect(function(dt)
	local s = current
	local hunted = player:GetAttribute("GM_Chased") == true
	local partnerHunted = false
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("GM_Chased") then
			partnerHunted = true
		end
	end
	-- Music levels (smoothed)
	local want = if s then (MUSIC_LEVEL[s.Phase] or 0) else 0
	if hunted or partnerHunted then
		want *= 0.3
	end
	local k = math.min(1, dt * 0.8)
	music.Volume += (want - music.Volume) * k
	local wantChase = if hunted then 0.9 elseif partnerHunted then 0.45 else 0
	if wantChase > 0 and not chaseMusic.IsPlaying and Sounds.ChaseMusic ~= "" then
		chaseMusic.TimePosition = 0
		chaseMusic:Play()
	end
	chaseMusic.Volume += (wantChase - chaseMusic.Volume) * math.min(1, dt * (if wantChase > 0 then 2 else 0.7))
	if wantChase == 0 and chaseMusic.IsPlaying and chaseMusic.Volume < 0.02 then
		chaseMusic:Stop()
	end
	-- Hunted: a pulsing word, and the red edge breathes.
	chaseText.Visible = hunted
	if hunted then
		local t = os.clock()
		chaseText.Text = "RUN — THE CAB OR A STREET LAMP"
		chaseText.TextTransparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 6))
		if t - lastBeat > 1.2 then
			lastBeat = t
			scareFlash.BackgroundTransparency = 0.82
			TweenService:Create(scareFlash, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
		end
	end
	-- Truck countdown
	local seated = false
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart and (hum.SeatPart.Name == "DriverSeat" or hum.SeatPart.Name == "PassengerSeat") then
		seated = true
	end
	if s and s.Leaving then
		local left = math.max(0, math.ceil(s.Leaving - workspace:GetServerTimeNow()))
		leavingText.Visible = true
		leavingText.Text = if seated
			then (if left > 0 then string.format("WAITING FOR YOUR PARTNER · %d", left) else "WAITING FOR YOUR PARTNER")
			else (if left > 0 then string.format("TRUCK LEAVES IN %d", left) else "TRUCK IS LEAVING")
	else
		leavingText.Visible = false
	end
	-- Lying where it got you (own character only; the others see it through replication).
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local lying = char ~= nil and char:GetAttribute("GM_Lying") == true
	if char and root and hum then
		if lying and not lyingDone then
			lyingDone = true
			hum.PlatformStand = true
			char:PivotTo(CFrame.new(root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y / 2 - 0.6, 0)) * root.CFrame.Rotation * CFrame.Angles(-math.pi / 2, 0, 0))
		elseif not lying and lyingDone then
			lyingDone = false
			hum.PlatformStand = false
			local look = root.CFrame.UpVector * Vector3.new(1, 0, 1)
			look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
			local pos = root.Position + Vector3.new(0, hum.HipHeight + root.Size.Y / 2, 0)
			char:PivotTo(CFrame.lookAt(pos, pos + look))
		end
	end
end)

---------------------------------------------------------------- scan outline
-- With a scanner in hand at a stop, the undecided bag in front of you (within reach)
-- gets an outline in the scanner's colour: that is the one a click scans.
local SCAN_REACH = 11
local scanHighlight = make("Highlight", nil, {
	Name = "GM_ScanOutline",
	FillTransparency = 0.82,
	OutlineTransparency = 0,
	DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
	Enabled = false,
})
scanHighlight.Parent = workspace.CurrentCamera -- local only
task.spawn(function()
	while true do
		task.wait(0.1)
		local char = player.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		local id = tool and tool:GetAttribute("ScannerId")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local best: Model? = nil
		if id and root and current and current.Phase == "AtStop" then
			local cam = workspace.CurrentCamera
			local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
			look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
			local bestScore = math.huge
			for _, m in CollectionService:GetTagged("GM_Scannable") do
				if m:IsA("Model") and m:IsDescendantOf(workspace) and not m:GetAttribute("Carried") then
					local pos = m:GetPivot().Position
					local to = (pos - root.Position) * Vector3.new(1, 0, 1)
					local dist = to.Magnitude
					if dist < SCAN_REACH then
						local facing = if dist > 0.5 then to.Unit:Dot(look) else 1
						if facing > 0.35 then
							local score = dist * (2 - facing)
							if score < bestScore then
								bestScore, best = score, m
							end
						end
					end
				end
			end
			local item = ScannerCatalog.Items[id]
			if item then
				scanHighlight.OutlineColor = item.Screen
				scanHighlight.FillColor = item.Screen
			end
		end
		scanAim = best
		scanHighlight.Adornee = best
		scanHighlight.Enabled = best ~= nil
	end
end)

ContextActionService:BindAction("GM_Torch", function(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		RequestEvent:FireServer("Torch")
	end
	return Enum.ContextActionResult.Sink
end, true, Enum.KeyCode.L, Enum.KeyCode.DPadUp)
ContextActionService:SetTitle("GM_Torch", "Torch")
ContextActionService:SetPosition("GM_Torch", UDim2.new(1, -150, 1, -150))

-- Falsified numbers flicker and twitch.
task.spawn(function()
	while true do
		task.wait(0.09)
		for _, plate in CollectionService:GetTagged("GM_NumberPlate") do
			local l = plate:FindFirstChild("Label", true)
			if l and plate:GetAttribute("Corrupted") then
				l.Rotation = math.random(-5, 5)
				l.TextTransparency = if math.random() < 0.1 then 0.7 else 0
			end
		end
	end
end)

---------------------------------------------------------------- guide arrows
-- Glowing chevrons on the ground lead new players along the first steps: board the
-- truck on day 1, pick up the first bag and carry it to the truck's rear, back to the cab,
-- and later to the supply counter the first time it opens (and to a due repair).
local GUIDE_COLOR = Color3.fromRGB(90, 255, 170)
local GUIDE_SPACING = 3.2
local GUIDE_MAX = 16
local guideFolder = Instance.new("Folder")
guideFolder.Name = "GM_Guide"
guideFolder.Parent = workspace
local chevrons = {}
for k = 1, GUIDE_MAX do
	local m = Instance.new("Model")
	for _, side in { -1, 1 } do
		make("Part", m, {
			Name = "Wing",
			Size = Vector3.new(0.35, 0.08, 1.5),
			Color = GUIDE_COLOR,
			Material = Enum.Material.Neon,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}):SetAttribute("Side", side)
	end
	m.Parent = guideFolder
	chevrons[k] = m
end
local guideRing = make("Part", guideFolder, {
	Name = "Ring",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(0.1, 4, 4),
	Color = GUIDE_COLOR,
	Material = Enum.Material.Neon,
	Anchored = true,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
	CastShadow = false,
})

local function placeChevron(m: Model, pos: Vector3, dir: Vector3, alpha: number)
	local base = CFrame.lookAt(pos, pos + dir)
	for _, w in m:GetChildren() do
		local side = w:GetAttribute("Side")
		-- Two wings meeting at the front: a ">" pointing along the path.
		w.CFrame = base * CFrame.new(side * 0.5, 0, -0.1) * CFrame.Angles(0, side * math.rad(40), 0)
		w.Transparency = alpha
	end
end

local function hideGuide()
	for _, m in chevrons do
		for _, w in m:GetChildren() do
			w.Transparency = 1
		end
	end
	guideRing.Transparency = 1
end
hideGuide()

local function guideTarget(): BasePart?
	local s = current
	local world = workspace:FindFirstChild("GarbageManWorld")
	if not s or not world or s.Busy then
		return nil
	end
	if not table.find(s.CrewIds or {}, player.UserId) or player:GetAttribute("GM_Down") then
		return nil
	end
	local truck = world:FindFirstChild("Truck")
	local cab = truck and truck:FindFirstChild("CabDoor")
	local rear = truck and truck:FindFirstChild("Hopper")
	if s.Phase == "Return" and s.Day == 1 and s.Load and s.Load.Bags > 0 then
		return rear
	end
	if s.Phase == "Depot" then
		if (s.RepairDue or 0) > 0 then
			return rear
		end
		if s.ShopOpen and not shopVisited then
			local counter = world:FindFirstChild("Depot") and world.Depot:FindFirstChild("SupplyCounter")
			return counter and counter:FindFirstChild("Counter")
		end
		if s.Day == 1 then
			return cab
		end
	elseif s.Phase == "AtStop" and s.Day == 1 and s.StopIndex == 1 then
		if not s.PickedUp then
			local stop = world:FindFirstChild("Runtime") and world.Runtime:FindFirstChild("Stop1")
			if stop then
				for _, d in stop:GetDescendants() do
					if d:IsA("BasePart") and d:GetAttribute("Stop") == 1 then
						return d
					end
				end
			end
		elseif not s.Decided then
			if s.CarrierId == player.UserId then
				return rear
			end
		else
			return cab
		end
	end
	return nil
end

local guideParams = RaycastParams.new()
guideParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundAt(p: Vector3, exclude): Vector3
	guideParams.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), guideParams)
	return if hit then hit.Position else Vector3.new(p.X, p.Y - 3, p.Z)
end

RunService.Heartbeat:Connect(function()
	local target = guideTarget()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not target or not root or (hum and hum.SeatPart) then
		hideGuide()
		return
	end
	local world = workspace:FindFirstChild("GarbageManWorld")
	local exclude = { char, guideFolder, world and world:FindFirstChild("Truck"), world and world:FindFirstChild("Runtime") }
	local goal = groundAt(target.Position, exclude)
	local from = groundAt(root.Position - Vector3.new(0, 2, 0), exclude)
	local flat = Vector3.new(goal.X - from.X, 0, goal.Z - from.Z)
	local dist = flat.Magnitude
	local t = os.clock()
	guideRing.CFrame = CFrame.new(goal + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
	guideRing.Transparency = 0.35 + 0.3 * math.sin(t * 4)
	if dist < 1 then
		for k = 1, GUIDE_MAX do
			placeChevron(chevrons[k], goal, Vector3.zAxis, 1)
		end
		return
	end
	local dir = flat / dist
	-- The chevrons drift toward the goal; they start 2 studs ahead of you and end before it.
	local shift = (t * 4) % GUIDE_SPACING
	for k = 1, GUIDE_MAX do
		local d = 2 + (k - 1) * GUIDE_SPACING + shift
		local m = chevrons[k]
		if d > dist - 2.5 then
			placeChevron(m, goal, dir, 1)
		else
			local p = from + dir * d
			local g = groundAt(Vector3.new(p.X, from.Y + (goal.Y - from.Y) * d / dist, p.Z), exclude)
			-- Fade in near you and out toward the end of the visible stretch.
			local alpha = 0.15 + 0.6 * math.clamp((d - (GUIDE_MAX - 3) * GUIDE_SPACING) / (3 * GUIDE_SPACING), 0, 1)
			alpha = math.max(alpha, 1 - math.clamp((d - 2) / 2, 0, 1))
			placeChevron(m, g + Vector3.new(0, 0.1, 0), dir, alpha)
		end
	end
end)

-- No glow around the player any more: in the dark the torch (L) is your light.
-- Scanner tools get hooked per character.
local function onCharacter(char: Model)
	local head = char:WaitForChild("Head", 5)
	local old = head and head:FindFirstChild("Glow")
	if old then
		old:Destroy()
	end
	watchContainer(char)
	watchContainer(player:WaitForChild("Backpack", 5))
	if current then
		task.defer(setJumping, current.Phase ~= "Driving")
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

---------------------------------------------------------------- the house at night
-- While the crew is at home the house makes noises somewhere else: creaking floors,
-- a thud upstairs, a door banging. Never twice from the same spot in a row.
task.spawn(function()
	local kinds = { { Sounds.Creak, 0.55 }, { Sounds.Creak2, 0.5 }, { Sounds.Thud, 0.6 }, { Sounds.DoorBang, 0.45 }, { Sounds.Creak, 0.4 } }
	local last: Instance? = nil
	while true do
		task.wait(6 + math.random() * 9)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if current and current.Phase == "Home" and current.Home and not current.Home.Ending and root then
			local spots = {}
			for _, p in CollectionService:GetTagged("GM_HomeNoise") do
				if p:IsDescendantOf(workspace) and p ~= last and (p.Position - root.Position).Magnitude > 10 and (p.Position - root.Position).Magnitude < 70 then
					table.insert(spots, p)
				end
			end
			if #spots > 0 then
				local spot = spots[math.random(#spots)]
				local k = kinds[math.random(#kinds)]
				last = spot
				local snd = playAt(spot, k[1], k[2], 6)
				if snd then
					snd.PlaybackSpeed = 0.8 + math.random() * 0.25
					snd.RollOffMaxDistance = 70
				end
				subtitle("[Something creaks in another room]", 2.4, true)
			end
		end
	end
end)

---------------------------------------------------------------- device bar
-- Our own bar replaces the Roblox backpack: slot 1 the torch, then the scanners picked
-- at the equipment locker. Each slot shows a battery with three cells (green 3, yellow 2,
-- red 1, empty grey and the slot dimmed). Keys 1-4 / tap a slot / D-pad left-right on a
-- controller; the torch slot switches the torch (L and D-pad up still work).
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function()
			game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end) then
			break
		end
		task.wait(0.5)
	end
end)

local CELL_COLORS = { Color3.fromRGB(239, 74, 60), Color3.fromRGB(240, 194, 58), Color3.fromRGB(79, 209, 106) }
local bar = make("Frame", gui, {
	Name = "DeviceBar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.new(0, 0, 0, 92),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	Visible = false,
})
make("UIListLayout", bar, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom })
local barScale = make("UIScale", bar, { Scale = 1 })

type Slot = { Root: TextButton, Name: TextLabel, Key: TextLabel, Cells: { Frame }, Id: string? }
local slots: { Slot } = {}
local useSlot: (number) -> () -- defined below
local function makeSlot(k: number): Slot
	local root = make("TextButton", bar, {
		Name = "Slot" .. k,
		LayoutOrder = k,
		Size = UDim2.new(0, 64, 0, 86),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	})
	local box = make("Frame", root, { Name = "Box", Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = Color3.fromRGB(20, 26, 22), BackgroundTransparency = 0.15 })
	corner(box, 8)
	make("UIStroke", box, { Name = "Edge", Color = Color3.fromRGB(58, 74, 62), Thickness = 2 })
	local name = text(box, "Name", { Position = UDim2.new(0, 4, 0, 18), Size = UDim2.new(1, -8, 0, 26), Font = Enum.Font.GothamBlack, TextColor3 = Color3.fromRGB(215, 225, 215) })
	maxText(name, 14)
	local key = text(box, "Key", { Position = UDim2.new(0, 4, 0, 2), Size = UDim2.new(0, 16, 0, 14), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(150, 160, 150), Text = tostring(k) })
	maxText(key, 12)
	-- Battery: three cells in a case with a nub on the right.
	local case = make("Frame", root, { Name = "Battery", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, -2, 0, 70), Size = UDim2.new(0, 40, 0, 15), BackgroundTransparency = 1 })
	make("UIStroke", case, { Color = Color3.fromRGB(150, 158, 152), Thickness = 1.5 })
	corner(case, 3)
	make("Frame", root, { Name = "Nub", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 20, 0, 74), Size = UDim2.new(0, 3, 0, 7), BackgroundColor3 = Color3.fromRGB(150, 158, 152), BorderSizePixel = 0 })
	local cellsList = {}
	for c = 1, 3 do
		cellsList[c] = make("Frame", case, { Name = "Cell" .. c, Position = UDim2.new(0, 3 + (c - 1) * 12, 0, 3), Size = UDim2.new(0, 10, 1, -6), BackgroundColor3 = Color3.fromRGB(43, 50, 45), BorderSizePixel = 0 })
		corner(cellsList[c], 1)
	end
	local s: Slot = { Root = root, Name = name, Key = key, Cells = cellsList, Id = nil }
	root.Activated:Connect(function()
		useSlot(k)
	end)
	return s
end

local function myEquip()
	local e = current and current.Equip and current.Equip[tostring(player.UserId)]
	return e and e.Loadout or {}, e and e.Cells or {}
end

local function toolFor(id: string): Tool?
	for _, container in { player.Character, player:FindFirstChildOfClass("Backpack") } do
		if container then
			for _, t in container:GetChildren() do
				if t:IsA("Tool") and t:GetAttribute("ScannerId") == id then
					return t
				end
			end
		end
	end
	return nil
end

useSlot = function(k: number)
	local s = slots[k]
	if not s or not s.Id or not current or current.Phase == "Intro" or current.Phase == "Complete" then
		return
	end
	if s.Id == "torch" then
		RequestEvent:FireServer("Torch")
		return
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local tool = toolFor(s.Id)
	if not hum or not tool then
		return
	end
	if tool.Parent == player.Character then
		hum:UnequipTools()
	else
		hum:EquipTool(tool)
	end
end

-- Controller: D-pad left/right steps through the scanner slots (and back to none).
local function cycle(dir: number)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local ids = {}
	for k = 2, #slots do
		if slots[k].Id then
			table.insert(ids, k)
		end
	end
	if #ids == 0 then
		return
	end
	local held = player.Character:FindFirstChildOfClass("Tool")
	local at = 0
	for i, k in ids do
		if held and held:GetAttribute("ScannerId") == slots[k].Id then
			at = i
		end
	end
	local nextAt = (at + dir) % (#ids + 1)
	if nextAt == 0 then
		hum:UnequipTools()
	else
		useSlot(ids[nextAt])
	end
end

local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four }
ContextActionService:BindAction("GM_Slots", function(_, inputState, input)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if input.KeyCode == Enum.KeyCode.DPadLeft then
		cycle(-1)
	elseif input.KeyCode == Enum.KeyCode.DPadRight then
		cycle(1)
	else
		local k = table.find(KEYS, input.KeyCode)
		if k then
			useSlot(k)
		end
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight)

local function paintCells(s: Slot, n: number, blink: boolean)
	local color = CELL_COLORS[math.clamp(n, 1, 3)]
	for c = 1, 3 do
		local on = c <= n and not (blink and n == 1 and (os.clock() % 0.6) < 0.3)
		s.Cells[c].BackgroundColor3 = if on then color else Color3.fromRGB(43, 50, 45)
	end
end

RunService.Heartbeat:Connect(function()
	local s = current
	local show = s ~= nil and s.Phase ~= "Intro" and s.Phase ~= "Complete" and s.Phase ~= "Home" and s.Phase ~= "Night" and table.find(s.CrewIds or {}, player.UserId) ~= nil
	bar.Visible = show
	if not show then
		return
	end
	local count = s.Slots or 3
	while #slots < count do
		table.insert(slots, makeSlot(#slots + 1))
	end
	local loadout, cellsLeft = myEquip()
	local held = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local heldId = held and held:GetAttribute("ScannerId")
	for k, slot in slots do
		slot.Root.Visible = k <= count
		local id = if k == 1 then "torch" else loadout[k - 1]
		slot.Id = id
		local box = slot.Root:FindFirstChild("Box") :: Frame
		local edge = box:FindFirstChild("Edge") :: UIStroke
		local n, active = 0, false
		if id == "torch" then
			n = math.ceil((player:GetAttribute("GM_Battery") or 0) / 33.34)
			active = player:GetAttribute("GM_Torch") == true
			slot.Name.Text = ScannerCatalog.Short.torch
		elseif id then
			n = cellsLeft[id] or 0
			active = heldId == id
			slot.Name.Text = ScannerCatalog.Short[id] or string.upper(id)
		else
			slot.Name.Text = "—"
		end
		local item = id and ScannerCatalog.Items[id]
		slot.Name.TextColor3 = if item then item.Screen elseif id == "torch" then Color3.fromRGB(255, 235, 180) else Color3.fromRGB(90, 100, 92)
		edge.Color = if active then Color3.fromRGB(255, 230, 140) elseif id then Color3.fromRGB(58, 74, 62) else Color3.fromRGB(40, 46, 42)
		edge.Thickness = if active then 3 else 2
		box.BackgroundTransparency = if id and n == 0 then 0.6 else 0.15
		slot.Name.TextTransparency = if id and n == 0 then 0.55 else 0
		paintCells(slot, if id then n else 0, id == "torch" and active)
		local bat = slot.Root:FindFirstChild("Battery") :: Frame
		bat.Visible = id ~= nil
		local nub = slot.Root:FindFirstChild("Nub") :: Frame
		nub.Visible = id ~= nil
	end
end)

---------------------------------------------------------------- equipment locker
local locker = make("Frame", gui, {
	Name = "Locker",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0, 560, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = Color3.fromRGB(18, 22, 24),
	BackgroundTransparency = 0.05,
	Visible = false,
})
corner(locker, 12)
pad(locker, 16)
local lockerScale = make("UIScale", locker, { Scale = 1 })
make("UIListLayout", locker, { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
text(locker, "Title", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 32), Font = Enum.Font.GothamBlack, Text = "EQUIPMENT LOCKER", TextColor3 = Color3.fromRGB(240, 200, 70) })
local lockerInfo = text(locker, "Info", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 36), TextColor3 = Color3.fromRGB(200, 205, 200) })
maxText(lockerInfo, 16)
local lockerGrid = make("Frame", locker, { Name = "Grid", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 120), BackgroundTransparency = 1 })
make("UIGridLayout", lockerGrid, { CellSize = UDim2.new(0.25, -6, 0, 120), CellPadding = UDim2.new(0, 8, 0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
local lockerButtons = make("Frame", locker, { Name = "Buttons", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1 })
make("UIListLayout", lockerButtons, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder })
local lockerSave = button(lockerButtons, "Save", "Take these", Color3.fromRGB(60, 140, 70), 1)
local lockerClose = button(lockerButtons, "Close", "Close", Color3.fromRGB(90, 90, 100), 2)
local picked: { string } = {}
local lockerCards = {}
local function renderLocker()
	local s = current
	if not s then
		return
	end
	local room = (s.Slots or 3) - 1
	lockerInfo.Text = string.format("Pick up to %d scanner%s for your belt (slot 1 is always the torch). %s", room, if room == 1 then "" else "s", if s.BeltOwned then "" else "The utility belt at the counter adds a slot.")
	for order, id in ScannerCatalog.Order do
		local item = ScannerCatalog.Items[id]
		local c = lockerCards[id]
		if not c then
			c = make("TextButton", lockerGrid, { Name = id, LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(32, 36, 38), Text = "", AutoButtonColor = true })
			corner(c, 8)
			make("UIStroke", c, { Name = "Edge", Color = Color3.fromRGB(60, 66, 70), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
			make("Frame", c, { Name = "Swatch", Position = UDim2.new(0, 8, 0, 8), Size = UDim2.new(1, -16, 0, 6), BackgroundColor3 = item.Color, BorderSizePixel = 0 })
			local n = text(c, "Name", { Position = UDim2.new(0, 6, 0, 20), Size = UDim2.new(1, -12, 0, 36), Font = Enum.Font.GothamBold, Text = item.Name })
			maxText(n, 15)
			local r = text(c, "Reads", { Position = UDim2.new(0, 6, 0, 58), Size = UDim2.new(1, -12, 0, 20), TextColor3 = item.Screen, Text = item.Detects })
			maxText(r, 13)
			local st = text(c, "State", { Position = UDim2.new(0, 6, 1, -30), Size = UDim2.new(1, -12, 0, 22), Font = Enum.Font.GothamBold })
			maxText(st, 14)
			c.Activated:Connect(function()
				local s2 = current
				if not s2 or not (s2.Owned and s2.Owned[id]) then
					return
				end
				local at = table.find(picked, id)
				if at then
					table.remove(picked, at)
				elseif #picked < (s2.Slots or 3) - 1 then
					table.insert(picked, id)
				end
				renderLocker()
			end)
			lockerCards[id] = c
		end
		local own = s.Owned and s.Owned[id]
		local on = table.find(picked, id) ~= nil
		local st = c:FindFirstChild("State") :: TextLabel
		st.Text = if not own then "NOT BOUGHT" elseif on then "ON THE BELT" else "IN THE LOCKER"
		st.TextColor3 = if not own then Color3.fromRGB(150, 110, 100) elseif on then Color3.fromRGB(120, 230, 140) else Color3.fromRGB(190, 190, 180)
		local edge = c:FindFirstChild("Edge") :: UIStroke
		edge.Color = if on then Color3.fromRGB(120, 230, 140) else Color3.fromRGB(60, 66, 70)
		c.BackgroundTransparency = if own then 0 else 0.5
	end
end
local function closeLocker()
	locker.Visible = false
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(locker) then
		GuiService.SelectedObject = nil
	end
end
local function openLocker()
	local loadout = myEquip()
	picked = table.clone(loadout)
	renderLocker()
	locker.Visible = true
	task.defer(fitPanel, locker, lockerScale)
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = lockerCards[ScannerCatalog.Order[1]]
	end
end
lockerSave.Activated:Connect(function()
	RequestEvent:FireServer("Loadout", picked)
	closeLocker()
end)
lockerClose.Activated:Connect(closeLocker)
FxEvent.OnClientEvent:Connect(function(data)
	if data.Kind == "Locker" then
		openLocker()
	end
end)
-- Walking away closes it.
task.spawn(function()
	while true do
		task.wait(0.4)
		if locker.Visible then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local world = workspace:FindFirstChild("GarbageManWorld")
			local lk = world and world:FindFirstChild("Depot") and world.Depot:FindFirstChild("SupplyCounter")
			lk = lk and lk:FindFirstChild("EquipLocker")
			if not root or not lk or (root.Position - lk.Position).Magnitude > 16 or (current and current.Phase ~= "Depot" and current.Phase ~= "Intro") then
				closeLocker()
			end
		end
	end
end)

---------------------------------------------------------------- captions toggle
-- CC button (and the C key): sound captions on or off. Hints always show.
local ccButton = make("TextButton", gui, {
	Name = "Captions",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -12, 1, -12),
	Size = UDim2.new(0, 44, 0, 28),
	BackgroundColor3 = Color3.fromRGB(20, 22, 26),
	BackgroundTransparency = 0.2,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(150, 150, 150),
	Text = "CC",
})
corner(ccButton, 6)
local ccStroke = make("UIStroke", ccButton, { Color = Color3.fromRGB(80, 80, 86), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
local function setCaptions(on: boolean)
	soundCaptions = on
	ccButton.TextColor3 = if on then Color3.fromRGB(255, 230, 140) else Color3.fromRGB(150, 150, 150)
	ccStroke.Color = if on then Color3.fromRGB(255, 230, 140) else Color3.fromRGB(80, 80, 86)
end
setCaptions(false)
ccButton.Activated:Connect(function()
	setCaptions(not soundCaptions)
	subtitle(if soundCaptions then "[Sound captions on]" else "[Sound captions off]", 1.6)
end)
ContextActionService:BindAction("GM_Captions", function(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		setCaptions(not soundCaptions)
		subtitle(if soundCaptions then "[Sound captions on]" else "[Sound captions off]", 1.6)
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.C)

---------------------------------------------------------------- layout (normal / compact)
-- Compact on phones (touch without keyboard) and on short screens.
local function setMax(label: TextLabel, n: number)
	local c = label:FindFirstChildOfClass("UITextSizeConstraint")
	if c then
		c.MaxTextSize = n
	end
end
-- Tap (click) the objective on a small screen to read all of it.
local objectiveTap = make("TextButton", objective, { Name = "Tap", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5 })
local function applyLayout()
	local vp = workspace.CurrentCamera.ViewportSize
	local was = compact
	compact = vp.Y < 560 or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	local c = compact
	local open = c and objectiveOpen
	objective.Position = if c then UDim2.new(0, 12, 0, 52) else UDim2.new(0, 16, 0, 64)
	objective.Size = if c then UDim2.new(0.46, 0, 0, if open then 70 else 30) else UDim2.new(0.44, 0, 0, 60)
	setMax(objText, if c then 13 else 20)
	objectiveTap.Visible = c
	stopLabel.Position = if c then UDim2.new(1, -12, 0, 52) else UDim2.new(1, -16, 0, 64)
	stopLabel.Size = if c then UDim2.new(0, 160, 0, 20) else UDim2.new(0, 230, 0, 30)
	setMax(stopLabel, if c then 15 else 20)
	walletLabel.Position = if c then UDim2.new(1, -12, 0, 72) else UDim2.new(1, -16, 0, 96)
	walletLabel.Size = if c then UDim2.new(0, 160, 0, 18) else UDim2.new(0, 330, 0, 24)
	setMax(walletLabel, if c then 14 else 18)
	crewLabel.Position = if c then UDim2.new(1, -12, 0, 90) else UDim2.new(1, -16, 0, 122)
	crewLabel.Size = if c then UDim2.new(0, 200, 0, 16) else UDim2.new(0, 260, 0, 20)
	nerves.Position = if c then UDim2.new(0, 12, 0, if open then 128 else 88) else UDim2.new(0, 16, 0, 132)
	nerves.Size = if c then UDim2.new(0, 160, 0, 20) else UDim2.new(0, 230, 0, 40)
	tipFrame.Position = if c then UDim2.new(0.5, 0, 0, 118) else UDim2.new(0.5, 0, 0, 136)
	tipFrame.Size = if c then UDim2.new(0.52, 0, 0, 38) else UDim2.new(0.6, 0, 0, 56)
	setMax(tipText, if c then 13 else 18)
	subFrame.Position = if c then UDim2.new(0.5, 0, 1, -96) else UDim2.new(0.5, 0, 1, -140)
	subFrame.Size = if c then UDim2.new(0.66, 0, 0, 30) else UDim2.new(0.72, 0, 0, 42)
	setMax(subText, if c then 15 else 22)
	readout.Position = if c then UDim2.new(0.5, 0, 1, -132) else UDim2.new(0.5, 0, 1, -192)
	readout.Size = if c then UDim2.new(0, 260, 0, 56) else UDim2.new(0, 340, 0, 74)
	leavingText.Position = if c then UDim2.new(0.5, 0, 0, 160) else UDim2.new(0.5, 0, 0, 96)
	leavingText.Size = if c then UDim2.new(0.5, 0, 0, 24) else UDim2.new(0.6, 0, 0, 34)
	barScale.Scale = if c then 0.75 else 1
	ccButton.AnchorPoint = Vector2.new(1, 0)
	ccButton.Position = if c then UDim2.new(1, -12, 0, 110) else UDim2.new(1, -16, 0, 172)
	if was ~= compact and current then
		render(current)
	end
end
objectiveTap.Activated:Connect(function()
	objectiveOpen = not objectiveOpen
	applyLayout()
	if current then
		render(current)
	end
end)
applyLayout()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayout)
UserInputService.LastInputTypeChanged:Connect(applyLayout)

RequestEvent:FireServer("Sync")
