-- GarbageManDatabase: the BAG BUSTERS incident database on the computers in the depot
-- and at home. The server sends the data (Fx kind "Database") when someone uses a
-- computer; this script shows it as decks of cards inside an old green CRT frame,
-- made to be browsed with a controller as well as with mouse, keyboard or touch:
--   FILES      one card per anomaly kind, with a turning 3D picture of its true form
--              (dark silhouette until one was contained, "?" until one was seen)
--   INCIDENTS  one card per anomaly or false alarm this run, newest first
--   RUN        the run in numbers, each shift, the warnings
-- Browse: stick / D-pad / A-D / arrows / mouse wheel / swipe. Deck: LB-RB / Tab / 1-3.
-- Turn a card over: A / Space / Enter / click / tap. Close: B / Q / Backspace / [X].
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local GM = ReplicatedStorage:WaitForChild("GarbageMan")
local Remotes = GM:WaitForChild("Remotes")
local FxEvent = Remotes:WaitForChild("Fx") :: RemoteEvent

local GREEN = Color3.fromRGB(90, 255, 120)
local DIM = Color3.fromRGB(50, 150, 70)
local DARK = Color3.fromRGB(20, 40, 24)
local AMBER = Color3.fromRGB(255, 190, 70)
local RED = Color3.fromRGB(255, 90, 80)
local BG = Color3.fromRGB(6, 14, 8)
local CARD_BG = Color3.fromRGB(12, 24, 15)
local WALK_AWAY = 14 -- the screen closes when you walk this far from the computer
local CARD_W, CARD_H = 330, 470
local DECKS = { "FILES", "INCIDENTS", "RUN" }

local function make(class: string, parent: Instance?, props: { [string]: any }): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local t = make("TextLabel", parent, {
		BackgroundTransparency = 1,
		Font = Enum.Font.Code,
		TextColor3 = GREEN,
		TextSize = 16,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	for k, v in props do
		(t :: any)[k] = v
	end
	return t
end

local function money(n: number): string
	return if n < 0 then "-$" .. -n else "$" .. n
end

---------------------------------------------------------------- frame
local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
	Name = "GarbageManDatabase",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 20,
	Enabled = false,
})
make("Frame", gui, { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.4, BorderSizePixel = 0 })
local frame = make("Frame", gui, {
	Name = "Terminal",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(1100, 680),
	BackgroundColor3 = BG,
	BorderSizePixel = 0,
	ClipsDescendants = true,
})
make("UICorner", frame, { CornerRadius = UDim.new(0, 14) })
make("UIStroke", frame, { Color = DIM, Thickness = 3 })
local frameScale = make("UIScale", frame, { Scale = 1 })

local title = label(frame, {
	Name = "Title",
	Position = UDim2.fromOffset(20, 14),
	Size = UDim2.new(1, -100, 0, 26),
	TextSize = 22,
	Text = "BAG BUSTERS · INCIDENT DATABASE",
})
local close = make("TextButton", frame, {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 12),
	Size = UDim2.fromOffset(56, 30),
	BackgroundColor3 = DARK,
	BorderSizePixel = 0,
	Font = Enum.Font.Code,
	TextColor3 = GREEN,
	TextSize = 20,
	Text = "[X]",
	Modal = true, -- frees the mouse in first person while the screen is open
	Selectable = false,
})

-- Deck tabs: [LB]  FILES  INCIDENTS  RUN  [RB]
local tabsBar = make("Frame", frame, {
	Name = "Decks",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 50),
	Size = UDim2.fromOffset(700, 34),
	BackgroundTransparency = 1,
})
make("UIListLayout", tabsBar, {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 10),
	SortOrder = Enum.SortOrder.LayoutOrder,
})
local lbHint = label(tabsBar, { Name = "LB", LayoutOrder = 0, Size = UDim2.fromOffset(60, 30), TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Text = "◀ LB" })
local deckButtons = {}
for k, name in DECKS do
	deckButtons[name] = make("TextButton", tabsBar, {
		Name = name,
		LayoutOrder = k,
		Size = UDim2.fromOffset(150, 32),
		BorderSizePixel = 0,
		Font = Enum.Font.Code,
		TextSize = 18,
		Text = name,
		Selectable = false,
	})
end
local rbHint = label(tabsBar, { Name = "RB", LayoutOrder = 9, Size = UDim2.fromOffset(60, 30), TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Text = "RB ▶" })

-- The carousel: the current card in the middle, its neighbours peeking in at the sides.
local stage = make("Frame", frame, {
	Name = "Stage",
	Position = UDim2.fromOffset(0, 92),
	Size = UDim2.new(1, 0, 1, -140),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
})
local prevButton = make("TextButton", frame, {
	Name = "Prev",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 14, 0.5, 20),
	Size = UDim2.fromOffset(48, 90),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	Font = Enum.Font.Code,
	TextColor3 = GREEN,
	TextSize = 34,
	Text = "‹",
	ZIndex = 20,
	Selectable = false,
})
local nextButton = make("TextButton", frame, {
	Name = "Next",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 20),
	Size = UDim2.fromOffset(48, 90),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	Font = Enum.Font.Code,
	TextColor3 = GREEN,
	TextSize = 34,
	Text = "›",
	ZIndex = 20,
	Selectable = false,
})
make("UICorner", prevButton, { CornerRadius = UDim.new(0, 8) })
make("UICorner", nextButton, { CornerRadius = UDim.new(0, 8) })

local counter = label(frame, {
	Name = "Counter",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -26),
	Size = UDim2.fromOffset(300, 20),
	TextColor3 = DIM,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "",
})
local footer = label(frame, {
	Name = "Footer",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -6),
	Size = UDim2.new(1, -40, 0, 18),
	TextSize = 14,
	TextColor3 = DIM,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "",
})

-- Fit the whole terminal on small screens (phones, consoles at low resolution).
local function fit()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	frameScale.Scale = math.clamp(math.min((vp.X - 24) / 1100, (vp.Y - 24) / 680), 0.4, 1.25)
end

---------------------------------------------------------------- 3D pictures
-- The server puts every anomaly's true form into GarbageMan.CardModels.
local spinning: { { Model: Model, Center: CFrame } } = {}

local function picture(parent: Instance, variant: string?, mode: string, height: number): ViewportFrame
	-- mode: "color" (known), "silhouette" (seen, not contained), "unknown" (never seen)
	local vp = make("ViewportFrame", parent, {
		Name = "Picture",
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = Color3.fromRGB(4, 10, 6),
		BorderSizePixel = 0,
		Ambient = Color3.fromRGB(150, 160, 150),
		LightColor = Color3.fromRGB(230, 255, 230),
		LightDirection = Vector3.new(-1, -1, -1),
	})
	make("UICorner", vp, { CornerRadius = UDim.new(0, 8) })
	local templates = GM:FindFirstChild("CardModels")
	local template = variant and templates and templates:FindFirstChild(variant)
	if mode == "unknown" or not template then
		label(vp, {
			Size = UDim2.fromScale(1, 1),
			TextSize = 64,
			TextColor3 = DIM,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			Text = "?",
		})
		return vp
	end
	local m = template:Clone()
	m.Parent = vp
	local cf, size = m:GetBoundingBox()
	local cam = make("Camera", vp, { FieldOfView = 32 })
	local dist = math.max(size.X, size.Y, size.Z) * 1.9 + 1.5
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, size.Y * 0.12, dist), cf.Position)
	vp.CurrentCamera = cam
	if mode == "silhouette" then
		vp.ImageColor3 = Color3.new(0, 0, 0)
		vp.BackgroundColor3 = Color3.fromRGB(26, 60, 34)
	end
	table.insert(spinning, { Model = m, Center = CFrame.new(cf.Position) })
	return vp
end

RunService.Heartbeat:Connect(function(dt)
	if not gui.Enabled then
		return
	end
	for _, s in spinning do
		if s.Model.Parent then
			local pivot = s.Model:GetPivot()
			local rel = s.Center:ToObjectSpace(pivot)
			-- Rotate around the picture's centre, keeping the pose.
			s.Model:PivotTo(s.Center * CFrame.Angles(0, dt * 0.6, 0) * rel)
		end
	end
end)

---------------------------------------------------------------- cards
local data: any = nil
local deck = "FILES"
local index = { FILES = 1, INCIDENTS = 1, RUN = 1 }
local openAt: BasePart? = nil
local cards: { { Root: Frame, Front: Frame, Back: Frame, Flipped: boolean } } = {}

local function newCard(): (Frame, Frame, Frame)
	local root = make("Frame", stage, {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		BackgroundTransparency = 1,
	})
	local function face(name: string): Frame
		local f = make("Frame", root, {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = CARD_BG,
			BorderSizePixel = 0,
			ClipsDescendants = true,
		})
		make("UICorner", f, { CornerRadius = UDim.new(0, 12) })
		make("UIStroke", f, { Name = "Edge", Color = DIM, Thickness = 2 })
		make("UIPadding", f, {
			PaddingLeft = UDim.new(0, 14),
			PaddingRight = UDim.new(0, 14),
			PaddingTop = UDim.new(0, 12),
			PaddingBottom = UDim.new(0, 12),
		})
		make("UIListLayout", f, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
		return f
	end
	local front = face("Front")
	local back = face("Back")
	back.Visible = false
	return root, front, back
end

local order = 0
local function row(parent: Instance, text: string, color: Color3?, size: number?, props: { [string]: any }?): TextLabel
	order += 1
	local t = label(parent, {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextColor3 = color or GREEN,
		TextSize = size or 16,
		RichText = true,
		Text = text,
	})
	for k, v in props or {} do
		(t :: any)[k] = v
	end
	return t
end

local function stamp(parent: Instance, text: string, color: Color3)
	order += 1
	local s = label(parent, {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 30),
		TextSize = 22,
		Font = Enum.Font.Code,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = text,
	})
	make("UIStroke", s, { Color = color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	return s
end

-- What became of an incident: contained, broke out, still in the compactor, missed.
local function outcome(day, r): (string, Color3)
	if r.Verdict == "Missed" then
		return "MISSED", AMBER
	elseif not r.Anomaly then
		return "FALSE ALARM", AMBER
	elseif r.Decision == "Quarantine" then
		return "CONTAINED", GREEN
	elseif day.Live then
		return "IN COMPACTOR", RED
	end
	return "ESCAPED", RED
end

local function fileCard(f)
	local root, front, back = newCard()
	local mode = if f.Contained > 0 then "color" elseif f.Seen > 0 then "silhouette" else "unknown"
	order = 0
	row(front, if mode == "color" then "<b>" .. f.Name .. "</b>" elseif mode == "silhouette" then "<b>??????</b>" else "<b>LOCKED FILE</b>", if mode == "color" then GREEN else DIM, 24)
	order += 1
	picture(front, f.Variant, mode, 210).LayoutOrder = order
	if mode == "unknown" then
		row(front, "Never seen on the route.", DIM)
		row(front, "Contain one to open this file.", DIM)
	else
		row(front, "On the route: " .. f.Label, GREEN)
		row(front, "Scanner: <b>" .. string.upper(f.Kind) .. "</b>", AMBER)
		if mode == "color" then
			row(front, "At home: " .. f.Sign, GREEN, 14)
			row(front, string.format("Counter: %s (%s)", f.Cure, money(f.Price)), GREEN, 14)
		else
			row(front, "Contain one to read its file.", DIM, 14)
		end
	end
	row(front, string.format("seen %d · contained %d", f.Seen, f.Contained), DIM, 14)
	-- Back: every incident of this kind.
	order = 0
	row(back, "<b>CASE LOG</b>", GREEN, 22)
	row(back, if mode == "color" then f.Name else "??????", DIM)
	local any = false
	for _, day in data.Days do
		for _, r in day.Rows do
			if r.Variant == f.Variant and r.Anomaly then
				any = true
				local status, color = outcome(day, r)
				row(back, string.format("Day %d · %s<br/><b>%s</b>", day.Day, r.Address, status), color, 15)
			end
		end
	end
	if not any then
		row(back, "No incidents on file.", DIM)
	end
	return root, front, back
end

local function incidentCard(day, r)
	local root, front, back = newCard()
	local status, color = outcome(day, r)
	-- The true name is only known once you have seen it: in the glass at night
	-- (contained) or at home (it followed you).
	local known = r.Anomaly and (r.Decision == "Quarantine" or not day.Live) and r.Name
	order = 0
	row(front, string.format("<b>DAY %d</b>%s", day.Day, if r.Extra then "  · extra pickup" else ""), DIM, 16)
	row(front, "<b>" .. r.Address .. "</b>", GREEN, 20)
	order += 1
	picture(front, if r.Anomaly then r.Variant else nil, if known then "color" elseif r.Anomaly then "silhouette" else "unknown", 190).LayoutOrder = order
	row(front, r.Label, GREEN)
	row(front, if known then "Identified: <b>" .. known .. "</b>" elseif r.Anomaly then "Identified: UNKNOWN" else "Nothing wrong with it.", if known then GREEN else DIM)
	stamp(front, status, color)
	order = 0
	row(back, "<b>REPORT</b>", GREEN, 22)
	row(back, string.format("Day %d, %s", day.Day, r.Address), DIM)
	row(back, "Pickup: " .. r.Label)
	row(back, "Decision: " .. (if r.Decision == "Quarantine" then "QUARANTINE" elseif r.Decision == "Compact" then "COMPACT" else "none"))
	row(back, "Verdict: " .. (r.Verdict or "?"), color)
	if r.Anomaly and r.Decision == "Compact" and not day.Live then
		row(back, "It broke out of the compactor that night.", RED, 14)
	elseif r.Verdict == "False alarm" then
		row(back, "Ordinary trash in quarantine: pay deducted.", AMBER, 14)
	end
	return root, front, back
end

-- lines / backLines: { { text, color? } }
local function textCard(heading: string, lines: { any }, backLines: { any }?)
	local root, front, back = newCard()
	order = 0
	row(front, "<b>" .. heading .. "</b>", GREEN, 22)
	for _, l in lines do
		row(front, l[1], l[2], 16)
	end
	order = 0
	row(back, "<b>" .. heading .. "</b>", GREEN, 22)
	for _, l in backLines or { { "Nothing more on file.", DIM } } do
		row(back, l[1], l[2], 15)
	end
	return root, front, back
end

local function runCards()
	local list = {}
	local t = { Days = 0, Pickups = 0, Anomalies = 0, Secured = 0, False = 0, Compacted = 0, Escaped = 0, Missed = 0, Pay = 0, Threats = 0, Countered = 0, Spent = 0 }
	for _, d in data.Days do
		if not d.Live then
			t.Days += 1
		end
		t.Pickups += #d.Rows
		t.Anomalies += d.Anomalies
		t.Secured += d.Secured
		t.False += d.FalseAlarms
		t.Compacted += d.Compacted
		t.Escaped += d.Escaped
		t.Missed += d.Missed
		t.Pay += d.Pay
		if d.Home then
			t.Threats += d.Home.Threats
			t.Countered += d.Home.Countered
			t.Spent += d.Home.Spent
		end
	end
	local rate = if t.Anomalies > 0 then math.floor(100 * t.Secured / t.Anomalies + 0.5) else 0
	local strikes = data.Strikes or {}
	local warn = {}
	for i, st in strikes do
		table.insert(warn, { string.format("%d. Day %d — %s", i, st.Day or 0, st.Reason or "?"), RED })
	end
	if #warn == 0 then
		table.insert(warn, { "No warnings. Keep it that way.", GREEN })
	end
	table.insert(list, {
		textCard("THE RUN", {
			{ string.format("%d shift%s finished · now day %d", t.Days, if t.Days == 1 then "" else "s", data.Day), DIM },
			{ string.format("Anomalies contained: <b>%d / %d</b> (%d%%)", t.Secured, t.Anomalies, rate), if rate >= 75 then GREEN else AMBER },
			{ string.format("Pickups decided: %d", t.Pickups) },
			{ string.format("False alarms: %d", t.False), if t.False > 0 then AMBER else GREEN },
			{ string.format("Compacted: %d (broke out: %d)", t.Compacted, t.Escaped), if t.Compacted > 0 then RED else GREEN },
			{ string.format("Missed (caught): %d", t.Missed), if t.Missed > 0 then AMBER else GREEN },
			{ string.format("Nights at home: %d / %d countered", t.Countered, t.Threats) },
			{ string.format("Earned %s · wallet <b>%s</b>", money(t.Pay), money(data.Wallet or 0)), GREEN },
			{ string.format("Garbage heap: %d bags", data.Heap or 0), DIM },
			{ string.format("WARNINGS %s%s", string.rep("●", #strikes) .. string.rep("○", math.max(0, (data.StrikesMax or 3) - #strikes)), if data.GameOver then " · TERMINATED" else ""), if #strikes > 0 then RED else GREEN },
		}, warn),
	})
	for i = #data.Days, 1, -1 do
		local d = data.Days[i]
		local lines = {
			{ d.Street or "Hollow Lane", DIM },
			{ string.format("Pickups decided: %d", #d.Rows) },
			{ string.format("Contained: <b>%d / %d</b>", d.Secured, d.Anomalies), if d.Secured >= d.Anomalies then GREEN else AMBER },
			{ string.format("False alarms: %d", d.FalseAlarms), if d.FalseAlarms > 0 then AMBER else GREEN },
			{ string.format("Compacted: %d", d.Compacted), if d.Compacted > 0 then RED else GREEN },
			{ string.format("Unloaded: %d bags", d.Bags), DIM },
		}
		if not d.Live then
			table.insert(lines, { string.format("Missed: %d · pay %s", d.Missed, money(d.Pay)) })
		end
		if d.Home and d.Home.Threats > 0 then
			table.insert(lines, { string.format("At home: %d / %d countered (%s)", d.Home.Countered, d.Home.Threats, money(d.Home.Spent)), if d.Home.Countered < d.Home.Threats then AMBER else GREEN })
		end
		table.insert(lines, { if d.Live then "SHIFT IN PROGRESS" elseif d.EndedEarly then "ENDED EARLY — CAUGHT" else "SHIFT COMPLETE", if d.Live then AMBER elseif d.EndedEarly then RED else GREEN })
		local backLines = {}
		for _, r in d.Rows do
			local status, color = outcome(d, r)
			table.insert(backLines, { string.format("%s — %s", r.Address, status), color })
		end
		table.insert(list, { textCard(string.format("DAY %d", d.Day), lines, backLines) })
	end
	return list
end

-- Where each card sits relative to the current one (0 = centre).
local function layoutCards(animate: boolean)
	local cur = index[deck]
	for k, c in cards do
		local off = k - cur
		local visible = math.abs(off) <= 2
		c.Root.Visible = visible
		if visible then
			-- The card keeps its size; a UIScale shrinks the neighbours (content and all).
			local scale = if off == 0 then 1 else 0.78
			local pos = UDim2.new(0.5, off * (CARD_W * 0.92), 0.5, 0)
			local uiScale = c.Root:FindFirstChildOfClass("UIScale") or make("UIScale", c.Root, { Scale = scale })
			c.Root.ZIndex = 10 - math.abs(off)
			for _, f in { c.Front, c.Back } do
				local edge = f:FindFirstChild("Edge")
				if edge then
					edge.Color = if off == 0 then GREEN else DIM
					edge.Thickness = if off == 0 then 3 else 2
				end
				for _, d in f:GetDescendants() do
					if d:IsA("GuiObject") then
						d.ZIndex = 10 - math.abs(off)
					end
				end
				f.BackgroundTransparency = if off == 0 then 0 else 0.3
			end
			if animate then
				local info = TweenInfo.new(0.22, Enum.EasingStyle.Quad)
				TweenService:Create(c.Root, info, { Position = pos }):Play()
				TweenService:Create(uiScale, info, { Scale = scale }):Play()
			else
				c.Root.Position = pos
				uiScale.Scale = scale
			end
		end
	end
	counter.Text = if #cards > 0 then string.format("%d / %d", cur, #cards) else ""
	prevButton.Visible = cur > 1
	nextButton.Visible = cur < #cards
end

local function render()
	for _, c in cards do
		c.Root:Destroy()
	end
	table.clear(cards)
	table.clear(spinning)
	if not data then
		return
	end
	for _, name in DECKS do
		local b = deckButtons[name]
		b.BackgroundColor3 = if name == deck then DIM else DARK
		b.TextColor3 = if name == deck then BG else GREEN
	end
	title.Text = string.format("BAG BUSTERS · INCIDENT DATABASE · DAY %d", data.Day)
	local made = {}
	if deck == "FILES" then
		for _, f in data.Files do
			table.insert(made, { fileCard(f) })
		end
	elseif deck == "INCIDENTS" then
		for i = #data.Days, 1, -1 do
			local day = data.Days[i]
			for j = #day.Rows, 1, -1 do
				local r = day.Rows[j]
				if r.Anomaly or r.Verdict == "False alarm" then
					table.insert(made, { incidentCard(day, r) })
				end
			end
		end
		if #made == 0 then
			table.insert(made, { textCard("NO INCIDENTS", { { "Nothing on file yet.", DIM }, { "Anomalies and false alarms show up here as soon as they are decided.", DIM } }) })
		end
	else
		made = runCards()
	end
	for _, m in made do
		table.insert(cards, { Root = m[1], Front = m[2], Back = m[3], Flipped = false })
	end
	index[deck] = math.clamp(index[deck], 1, math.max(1, #cards))
	layoutCards(false)
end

---------------------------------------------------------------- controls
local function step(dir: number)
	if #cards == 0 then
		return
	end
	local n = math.clamp(index[deck] + dir, 1, #cards)
	if n ~= index[deck] then
		index[deck] = n
		layoutCards(true)
	end
end

local function switchDeck(dir: number)
	local k = table.find(DECKS, deck) or 1
	deck = DECKS[(k - 1 + dir) % #DECKS + 1]
	render()
end

local flipping = false
local function flip()
	local c = cards[index[deck]]
	if not c or flipping then
		return
	end
	flipping = true
	local showing = if c.Flipped then c.Back else c.Front
	local other = if c.Flipped then c.Front else c.Back
	local half = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local tw = TweenService:Create(showing, half, { Size = UDim2.fromScale(0, 1) })
	tw:Play()
	tw.Completed:Wait()
	showing.Visible = false
	showing.Size = UDim2.fromScale(1, 1)
	other.Size = UDim2.fromScale(0, 1)
	other.Visible = true
	TweenService:Create(other, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 1) }):Play()
	c.Flipped = not c.Flipped
	task.wait(0.12)
	flipping = false
end

local function closeScreen()
	if not gui.Enabled then
		return
	end
	gui.Enabled = false
	openAt = nil
	ContextActionService:UnbindAction("GM_DB")
	for _, c in cards do
		c.Root:Destroy()
	end
	table.clear(cards)
	table.clear(spinning)
end

-- Stick and D-pad: one step per push (held: repeats after a moment).
local stickHeld = 0
local stickNext = 0
local function onAction(_, inputState: Enum.UserInputState, input: InputObject)
	local key = input.KeyCode
	if key == Enum.KeyCode.Thumbstick1 then
		local x = input.Position.X
		if math.abs(x) > 0.6 then
			local dir = if x > 0 then 1 else -1
			local now = os.clock()
			if stickHeld ~= dir then
				stickHeld = dir
				stickNext = now + 0.4
				step(dir)
			elseif now >= stickNext then
				stickNext = now + 0.16
				step(dir)
			end
		elseif math.abs(x) < 0.3 then
			stickHeld = 0
		end
		return Enum.ContextActionResult.Sink
	end
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	if key == Enum.KeyCode.Left or key == Enum.KeyCode.A or key == Enum.KeyCode.DPadLeft then
		step(-1)
	elseif key == Enum.KeyCode.Right or key == Enum.KeyCode.D or key == Enum.KeyCode.DPadRight then
		step(1)
	elseif key == Enum.KeyCode.ButtonL1 or (key == Enum.KeyCode.Tab and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)) then
		switchDeck(-1)
	elseif key == Enum.KeyCode.ButtonR1 or key == Enum.KeyCode.Tab then
		switchDeck(1)
	elseif key == Enum.KeyCode.One or key == Enum.KeyCode.Two or key == Enum.KeyCode.Three then
		deck = DECKS[if key == Enum.KeyCode.One then 1 elseif key == Enum.KeyCode.Two then 2 else 3]
		render()
	elseif key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Space or key == Enum.KeyCode.Return or key == Enum.KeyCode.F or key == Enum.KeyCode.E then
		task.spawn(flip)
	elseif key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Q or key == Enum.KeyCode.Backspace then
		closeScreen()
	end
	return Enum.ContextActionResult.Sink
end

local function footerText()
	if UserInputService.GamepadEnabled and UserInputService:GetLastInputType().Name:find("Gamepad") then
		return "◀ ▶ browse   ·   LB / RB deck   ·   A turn over   ·   B log off"
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "swipe to browse   ·   tap a card to turn it over   ·   [X] log off"
	end
	return "A / D or wheel: browse   ·   Tab or 1-3: deck   ·   Space or click: turn over   ·   Q: log off"
end

local function openScreen()
	fit()
	gui.Enabled = true
	footer.Text = footerText()
	ContextActionService:BindActionAtPriority(
		"GM_DB",
		onAction,
		false,
		Enum.ContextActionPriority.High.Value + 50,
		Enum.KeyCode.Thumbstick1,
		Enum.KeyCode.DPadLeft,
		Enum.KeyCode.DPadRight,
		Enum.KeyCode.DPadUp,
		Enum.KeyCode.DPadDown,
		Enum.KeyCode.ButtonL1,
		Enum.KeyCode.ButtonR1,
		Enum.KeyCode.ButtonA,
		Enum.KeyCode.ButtonB,
		Enum.KeyCode.ButtonX,
		Enum.KeyCode.ButtonY,
		Enum.KeyCode.Left,
		Enum.KeyCode.Right,
		Enum.KeyCode.Up,
		Enum.KeyCode.Down,
		Enum.KeyCode.A,
		Enum.KeyCode.D,
		Enum.KeyCode.W,
		Enum.KeyCode.S,
		Enum.KeyCode.Tab,
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Space,
		Enum.KeyCode.Return,
		Enum.KeyCode.F,
		Enum.KeyCode.E,
		Enum.KeyCode.Q,
		Enum.KeyCode.Backspace
	)
	if GuiService.SelectedObject then
		GuiService.SelectedObject = nil
	end
end

for _, name in DECKS do
	deckButtons[name].Activated:Connect(function()
		deck = name
		render()
	end)
end
prevButton.Activated:Connect(function()
	step(-1)
end)
nextButton.Activated:Connect(function()
	step(1)
end)
close.Activated:Connect(closeScreen)
-- The LB / RB hints only matter with a controller.
local function hints()
	local pad = UserInputService.GamepadEnabled
	lbHint.Visible = pad
	rbHint.Visible = pad
end
hints()
UserInputService.GamepadConnected:Connect(hints)
UserInputService.GamepadDisconnected:Connect(hints)

-- Mouse wheel browses; a click or tap on the middle card turns it over, on a side card
-- brings it to the middle; a swipe browses.
local swipeFrom: Vector3? = nil
stage.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		swipeFrom = input.Position
	end
end)
stage.InputEnded:Connect(function(input)
	if not swipeFrom or not (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		return
	end
	local dx = input.Position.X - swipeFrom.X
	local at = swipeFrom
	swipeFrom = nil
	if math.abs(dx) > 40 then
		step(if dx < 0 then 1 else -1)
		return
	end
	-- A tap: which card is under it?
	local cur = cards[index[deck]]
	if not cur then
		return
	end
	-- Horizontal position only: the cards sit side by side.
	local p, s = cur.Root.AbsolutePosition, cur.Root.AbsoluteSize
	local x = at.X
	if x >= p.X and x <= p.X + s.X then
		task.spawn(flip)
	elseif x < p.X then
		step(-1)
	elseif x > p.X + s.X then
		step(1)
	end
end)
stage.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		step(if input.Position.Z > 0 then -1 else 1)
	end
end)

FxEvent.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" or msg.Kind ~= "Database" then
		return
	end
	data = msg.Data
	if msg.Part then
		openAt = msg.Part
	end
	if not gui.Enabled then
		openScreen()
	end
	render()
end)

-- Walking away (or the computer vanishing) logs you off.
RunService.Heartbeat:Connect(function()
	if not gui.Enabled then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if openAt and (not openAt.Parent or (root and (root.Position - openAt.Position).Magnitude > WALK_AWAY)) then
		closeScreen()
	end
end)
UserInputService.LastInputTypeChanged:Connect(function()
	if gui.Enabled then
		footer.Text = footerText()
	end
end)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	if gui.Enabled then
		fit()
	end
end)
