-- GarbageManDatabase: the BAG BUSTERS incident database on the computers in the depot
-- and at home. The server sends the data (Fx kind "Database") when someone uses a
-- computer; this script shows it as a green-on-black terminal with four tabs:
--   INCIDENTS  every anomaly and false alarm this run and what became of it
--   SHIFTS     each day's numbers (today's shift live, so far)
--   RUN        totals over the whole run
--   FILES      one file per anomaly kind, unlocked once one was contained
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local GM = ReplicatedStorage:WaitForChild("GarbageMan")
local Remotes = GM:WaitForChild("Remotes")
local FxEvent = Remotes:WaitForChild("Fx") :: RemoteEvent

local GREEN = Color3.fromRGB(90, 255, 120)
local DIM = Color3.fromRGB(50, 150, 70)
local AMBER = Color3.fromRGB(255, 190, 70)
local RED = Color3.fromRGB(255, 90, 80)
local BG = Color3.fromRGB(6, 14, 8)
local WALK_AWAY = 14 -- the screen closes when you walk this far from the computer

local function make(class: string, parent: Instance?, props: { [string]: any }): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
	Name = "GarbageManDatabase",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 20,
	Enabled = false,
})
make("Frame", gui, { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0 })
local frame = make("Frame", gui, {
	Name = "Terminal",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.78, 0.8),
	BackgroundColor3 = BG,
	BorderSizePixel = 0,
})
make("UICorner", frame, { CornerRadius = UDim.new(0, 14) })
make("UIStroke", frame, { Color = DIM, Thickness = 3 })
make("UISizeConstraint", frame, { MaxSize = Vector2.new(1100, 760) })
make("UIPadding", frame, {
	PaddingLeft = UDim.new(0, 18),
	PaddingRight = UDim.new(0, 18),
	PaddingTop = UDim.new(0, 14),
	PaddingBottom = UDim.new(0, 14),
})

local title = make("TextLabel", frame, {
	Name = "Title",
	Size = UDim2.new(1, -60, 0, 28),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	TextColor3 = GREEN,
	TextSize = 22,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "BAG BUSTERS · INCIDENT DATABASE",
})
local close = make("TextButton", frame, {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 0),
	Size = UDim2.fromOffset(48, 28),
	BackgroundColor3 = Color3.fromRGB(20, 40, 24),
	BorderSizePixel = 0,
	Font = Enum.Font.Code,
	TextColor3 = GREEN,
	TextSize = 20,
	Text = "[X]",
	Modal = true, -- frees the mouse in first person while the screen is open
})

local tabsBar = make("Frame", frame, {
	Name = "Tabs",
	Position = UDim2.fromOffset(0, 36),
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundTransparency = 1,
})
make("UIListLayout", tabsBar, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) })

local body = make("ScrollingFrame", frame, {
	Name = "Body",
	Position = UDim2.fromOffset(0, 76),
	Size = UDim2.new(1, 0, 1, -100),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 8,
	ScrollBarImageColor3 = DIM,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
})
make("UIListLayout", body, { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder })

local footer = make("TextLabel", frame, {
	Name = "Footer",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	TextColor3 = DIM,
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
})

---------------------------------------------------------------- rendering
local data: any = nil
local tab = "INCIDENTS"
local openAt: BasePart? = nil
local lineNo = 0

local function line(text: string, color: Color3?, size: number?)
	lineNo += 1
	make("TextLabel", body, {
		Name = "Line",
		LayoutOrder = lineNo,
		Size = UDim2.new(1, -12, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = Enum.Font.Code,
		TextColor3 = color or GREEN,
		TextSize = size or 17,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
	})
end

-- Pads to n characters (UTF-8 aware, so "—" and "…" count as one).
local function pad(s: string, n: number): string
	local len = utf8.len(s) or #s
	if len > n then
		return string.sub(s, 1, (utf8.offset(s, n) or n) - 1) .. "…"
	end
	return s .. string.rep(" ", n - len)
end

local function money(n: number): string
	return if n < 0 then "-$" .. -n else "$" .. n
end

-- What became of an anomaly: secured, broke out, still in the compactor, missed.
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

local function drawIncidents()
	line(pad("DAY", 5) .. pad("ADDRESS", 30) .. pad("FILE", 16) .. "STATUS", DIM)
	local any = false
	for _, day in data.Days do
		for _, r in day.Rows do
			if r.Anomaly or r.Verdict == "False alarm" or (r.Verdict == "Missed" and r.Anomaly) then
				any = true
				local status, color = outcome(day, r)
				-- The true name is only known once you have seen it: in the glass at night
				-- (contained) or at home (it followed you).
				local name = if r.Anomaly and (r.Decision == "Quarantine" or not day.Live) and r.Name then r.Name
					elseif r.Anomaly then "UNKNOWN"
					else "—"
				line(pad(tostring(day.Day), 5) .. pad(r.Address, 30) .. pad(name, 16) .. status, color)
			end
		end
	end
	if not any then
		line("No incidents on file.", DIM)
	end
end

local function drawShifts()
	if #data.Days == 0 then
		line("No shifts on file yet.", DIM)
		return
	end
	for _, d in data.Days do
		line(string.format("DAY %d — %s%s", d.Day, d.Street or "Hollow Lane", if d.Live then "   [SHIFT IN PROGRESS]" elseif d.EndedEarly then "   [BLACKOUT]" else ""), if d.Live then AMBER else GREEN, 19)
		line(string.format("  Pickups decided: %d    Anomalies contained: %d / %d    False alarms: %d", #d.Rows, d.Secured, d.Anomalies, d.FalseAlarms))
		local second = string.format("  Compacted: %d", d.Compacted)
		if not d.Live then
			second ..= string.format("    Broke out overnight: %d    Missed: %d    Pay: %s", d.Escaped, d.Missed, money(d.Pay))
		end
		second ..= string.format("    Unloaded: %d bag%s", d.Bags, if d.Bags == 1 then "" else "s")
		line(second, if d.Compacted > 0 then AMBER else GREEN)
		if d.Home and d.Home.Threats > 0 then
			line(string.format("  Night at home: %d / %d countered (%s spent)", d.Home.Countered, d.Home.Threats, money(d.Home.Spent)), if d.Home.Countered < d.Home.Threats then AMBER else GREEN)
		end
		line(" ")
	end
end

local function drawRun()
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
	line(string.format("RUN — %d shift%s finished, now on day %d", t.Days, if t.Days == 1 then "" else "s", data.Day), GREEN, 19)
	line(" ")
	line(string.format("  Pickups decided ......... %d", t.Pickups))
	line(string.format("  Anomalies contained ..... %d / %d  (%d%%)", t.Secured, t.Anomalies, rate), if rate >= 75 then GREEN else AMBER)
	line(string.format("  False alarms ............ %d", t.False), if t.False > 0 then AMBER else GREEN)
	line(string.format("  Compacted ............... %d  (broke out: %d)", t.Compacted, t.Escaped), if t.Compacted > 0 then RED else GREEN)
	line(string.format("  Missed (caught) ......... %d", t.Missed), if t.Missed > 0 then AMBER else GREEN)
	line(string.format("  Nights at home .......... %d / %d countered, %s spent", t.Countered, t.Threats, money(t.Spent)))
	line(" ")
	line(string.format("  Earned .................. %s", money(t.Pay)))
	line(string.format("  Wallet .................. %s", money(data.Wallet or 0)))
	if (data.Repair or 0) > 0 then
		line(string.format("  Compactor repair due .... %s", money(data.Repair)), RED)
	end
	line(string.format("  Garbage heap ............ %d bag%s", data.Heap or 0, if data.Heap == 1 then "" else "s"))
	line(" ")
	local strikes = data.Strikes or {}
	line(string.format("  Warnings ................ %d / %d%s", #strikes, data.StrikesMax or 3, if data.GameOver then "  — CONTRACT TERMINATED" else ""), if #strikes > 0 then RED else GREEN)
	for i, st in strikes do
		line(string.format("    %d. day %d — %s", i, st.Day or 0, st.Reason or "?"), RED)
	end
end

local function drawFiles()
	line("Files unlock once one of a kind is contained (its true form seen behind the glass).", DIM)
	line(" ")
	for _, f in data.Files do
		if f.Contained > 0 then
			line(string.format("[%s]  scanner: %s    contained %d, seen %d", f.Name, f.Kind, f.Contained, f.Seen), GREEN, 19)
			line("  On the route: " .. f.Label)
			line("  If it follows you home: " .. f.Sign)
			line(string.format("  Countermeasure: %s (%s)", f.Cure, money(f.Price)))
		elseif f.Seen > 0 then
			line(string.format("[??????]  seen %d time%s — contain one to open the file", f.Seen, if f.Seen == 1 then "" else "s"), AMBER, 19)
			line("  On the route: " .. f.Label, AMBER)
		else
			line("[LOCKED]  ████████████", DIM, 19)
		end
		line(" ")
	end
end

local tabButtons = {}
local function render()
	for _, c in body:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	lineNo = 0
	if not data then
		return
	end
	for name, b in tabButtons do
		b.BackgroundColor3 = if name == tab then DIM else Color3.fromRGB(20, 40, 24)
		b.TextColor3 = if name == tab then BG else GREEN
	end
	title.Text = string.format("BAG BUSTERS · INCIDENT DATABASE · DAY %d", data.Day)
	footer.Text = "> " .. string.lower(tab) .. "   ·   run memory only   ·   [X] to log off"
	if tab == "INCIDENTS" then
		drawIncidents()
	elseif tab == "SHIFTS" then
		drawShifts()
	elseif tab == "RUN" then
		drawRun()
	else
		drawFiles()
	end
	body.CanvasPosition = Vector2.zero
end

for k, name in { "INCIDENTS", "SHIFTS", "RUN", "FILES" } do
	local b = make("TextButton", tabsBar, {
		Name = name,
		LayoutOrder = k,
		Size = UDim2.fromOffset(130, 30),
		BorderSizePixel = 0,
		Font = Enum.Font.Code,
		TextSize = 18,
		Text = name,
	})
	tabButtons[name] = b
	b.Activated:Connect(function()
		tab = name
		render()
	end)
end

local function closeScreen()
	gui.Enabled = false
	openAt = nil
end
close.Activated:Connect(closeScreen)

FxEvent.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" or msg.Kind ~= "Database" then
		return
	end
	data = msg.Data
	if msg.Part then
		openAt = msg.Part
	end
	gui.Enabled = true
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
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and gui.Enabled and (input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Q) then
		closeScreen()
	end
end)
