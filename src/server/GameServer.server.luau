-- GameServer: owns the run. The server decides day, phase, stop, decisions, the list
-- of secured finds, the wallet and the scanners, and validates every action (phase,
-- active find, distance, carrier, duplicates, money, battery). Clients only display.
-- Co-op for up to Layout.MaxCrew (2) players: the first two players are the crew and
-- share the truck, the wallet and the scanners (each carries their own copies with their
-- own batteries). Anyone beyond that
-- watches. Whoever lifts a pickup carries it and decides on it. Run memory only.
-- Outside the truck a fear meter climbs (dark, anomalies, alone); full = a breakdown.
-- If something followed you home last night and was not countered, it now hunts you
-- (escape into the cab or stay under a street lamp); otherwise you black out for a
-- moment. Caught: jumpscare. A partner can revive you where you fell; if nobody can,
-- the day ends: you wake up in the locked depot next to the truck (one warning).
-- Three warnings and the company terminates the contract (game over).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

local GM = ReplicatedStorage:WaitForChild("GarbageMan")
local Shared = GM:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Layout"))
local DayConfig = require(Shared:WaitForChild("DayConfig"))
local FindCatalog = require(Shared:WaitForChild("FindCatalog"))
local ScannerCatalog = require(Shared:WaitForChild("ScannerCatalog"))
local HomeCatalog = require(Shared:WaitForChild("HomeCatalog"))
local Sounds = require(Shared:WaitForChild("Sounds"))
local Remotes = GM:WaitForChild("Remotes")
local StateEvent = Remotes:WaitForChild("State") :: RemoteEvent
local FxEvent = Remotes:WaitForChild("Fx") :: RemoteEvent
local RequestEvent = Remotes:WaitForChild("Request") :: RemoteEvent

local TourState = require(script:WaitForChild("TourState"))
local WorldBuilder = require(script:WaitForChild("WorldBuilder"))
local FindModels = require(script:WaitForChild("FindModels"))
local DepotPresenter = require(script:WaitForChild("DepotPresenter"))
local TruckDriver = require(script:WaitForChild("TruckDriver"))
local Scanners = require(script:WaitForChild("Scanners"))
local HouseScenes = require(script:WaitForChild("HouseScenes"))
local HomeNight = require(script:WaitForChild("HomeNight"))
local Ambient = require(script:WaitForChild("Ambient"))

local INTRO_SECONDS = 9.5
local DISTANCE_SLACK = 4
local SCAN_RANGE = 12
local HEAVY_WALKSPEED = 7
local NORMAL_WALKSPEED = 16
local FRAGILE_WALKSPEED = 10
-- Fear (0..100 per player, shown through the GM_Fear player attribute)
local FEAR_BASE = 0.45 -- per second outside the truck
local FEAR_DARK = 2.4 -- multiplier away from street lamps without a torch
local FEAR_DARK_LIT = 1.3 -- ...with the torch on
local FEAR_TORCH = 0.8 -- multiplier under a lamp with the torch on
local FEAR_NEAR_TRUCK = 0.5 -- multiplier within reach of the truck
local FEAR_ANOMALY = 1.0 -- added per second near something wrong
local FEAR_ALONE = 0.3 -- added per second when the partner is far away
local FEAR_CAB = 6 -- drop per second while seated in the cab
local FEAR_SAFE = 3 -- drop per second at the depot
local LAMP_RADIUS = 18
local REVIVE_WINDOW = 30 -- seconds a caught crew member waits for help
local REVIVED_FEAR = 35
-- Breakdown (fear full)
local CHASE_SPEED = 13.5 -- studs/s; players walk 16
local CHASE_SPAWN = 40 -- studs behind the player
local CHASE_CATCH = 3.6
local CHASE_SAFE_LIT = 20 -- seconds under a street lamp until it gives up
local CHASE_MAX = 75 -- it gives up after this long in any case
local CHASE_AFTER_FEAR = 50
local BLACKOUT_SECONDS = 3
local BLACKOUT_AFTER_FEAR = 60
local WAKE_FEAR = 30
-- Boarding: whoever gets in first starts the countdown for the others.
local BOARD_COUNTDOWN = 10
-- Warnings
local STRIKES_MAX = 3
-- Torch
local BATTERY_DRAIN = 0.3 -- percent per second while on
-- Runner bags
local RUNNER_TRIGGER = 13 -- flees when someone comes this close (unless lit)
local RUNNER_MAX_ESCAPES = 4
local TORCH_CONE = math.cos(math.rad(32))
local TORCH_RANGE = 60
local IS_STUDIO = RunService:IsStudio()

local currentDay = 1
local dayCfg = DayConfig.Days[currentDay]
local world = WorldBuilder.Ensure(dayCfg)
local truck = TruckDriver.new(world.Truck)
DepotPresenter.Init(world, FindCatalog, FindModels)
DepotPresenter.SetDay(dayCfg)

-- Repair prompt at the truck's rear (morning after a breakout).
local repairPrompt = world.Hopper:FindFirstChild("RepairPrompt") or Instance.new("ProximityPrompt")
repairPrompt.Name = "RepairPrompt"
repairPrompt.ActionText = "Repair compactor"
repairPrompt.HoldDuration = 2
repairPrompt.MaxActivationDistance = 9
repairPrompt.RequiresLineOfSight = false
repairPrompt.Enabled = false
repairPrompt.Parent = world.Hopper

local state = nil
local crew: { Player } = {} -- in join order; crew[1] sits in the driver seat
-- carrying[player] = { Kind = "main", Stop = i } | { Kind = "extra", Index = k }, plus
-- Conn (fragile jump watch). Each crew member can hold one pickup.
local carrying = {}
local extras = {} -- [k] = { Rec, Cfg, Number, Points, Escapes, Picked, Decision, Moving }
local torchOn = {} -- [player] = true
local battery = {} -- [player] = percent
local busy = false
local runId = 0
local finds = {} -- [stop] = record from FindModels.Spawn

-- Run memory: survives day changes, reset by a new game. Shared by the crew.
local wallet = 0
local owned = {} -- [scannerId] = true
-- Devices: every crew member carries their own copy of each scanner the crew owns, with
-- its own battery (cells, one per scan, refilled each morning). The device bar has
-- slot 1 for the torch and the rest for the scanners picked at the equipment locker.
local cells = {} -- [player] = { [scannerId] = cells left today }
local loadout = {} -- [player] = { scannerId, ... } carried in slot order
local beltOwned = false -- the crew bought the utility belt (one more slot each)
local function slotCount(): number
	return ScannerCatalog.BaseSlots + (if beltOwned then ScannerCatalog.Belt.Slots else 0)
end
local function playerCells(player: Player)
	cells[player] = cells[player] or {}
	return cells[player]
end
local dayStart = { Wallet = 0, Owned = {}, Heap = { Stage = 0, Bags = 0 }, Load = nil :: any, Strikes = {} } -- restored by Replay
local runLog = {} -- [day] = { Secured, Anomalies, Pay } of the last clock-out of that day
local nightReveal = {} -- [day] = quarantine list of that day, shown as true forms overnight
local escapedOn = {} -- [day] = variants of anomalies compacted that day (they break out)
local hauntOn = {} -- [day] = home threats not countered the night before (they hunt that day)
local strikes = {} -- warnings this run: { Day, Reason }
local gameOver = nil -- { Reason, Day } once the third warning came
local leaving = nil -- { At, Run } while the truck waits for the rest of the crew

-- A broken-out compactor must be repaired the next morning before the route.
-- The wallet may go below zero for it.
local REPAIR_BASE = 35
local REPAIR_PER_EXTRA = 15 -- for every further anomaly that tore its way out
local repairDue = 0 -- cost of this morning's repair (0 = nothing to fix)

-- The night at home (HomeCatalog): what followed the crew home, what they countered.
local home = {
	Threats = {} :: { string }, -- variants, in HomeCatalog.Order
	Countered = {} :: { [string]: boolean }, -- active threats that were countered
	Bought = {} :: { [string]: boolean }, -- every action bought tonight (cures and decoys)
	EndsAt = 0, -- server time when they fall asleep anyway
	Spent = 0,
	Ending = false,
	Result = nil :: any, -- the day's settlement, finished after the night
}
local shakenFor = {} -- [day] = fear-rate multiplier from a bad night before that day

-- What is in the compactor, and the garbage heap it is unloaded onto (run memory only).
-- Bags/Kinds: ordinary trash by label; Stuck: anomalies that were compacted (they don't
-- come out when unloading and tear the compactor open overnight).
local load = { Bags = 0, Kinds = {} :: { [string]: number }, Stuck = 0 }
local heap = { Stage = 0, Bags = 0 }
local unloadedToday = { Bags = 0, Kinds = {} :: { [string]: number } }
local unloadPrompt = world.Hopper:FindFirstChild("UnloadPrompt") or Instance.new("ProximityPrompt")
unloadPrompt.Name = "UnloadPrompt"
unloadPrompt.ActionText = "Unload compactor"
unloadPrompt.ObjectText = "Onto the heap"
unloadPrompt.HoldDuration = 1.5
unloadPrompt.MaxActivationDistance = 10
unloadPrompt.RequiresLineOfSight = false
unloadPrompt.Enabled = false
unloadPrompt.Parent = world.Hopper

local function addToLoad(entry)
	if entry.Anomaly then
		load.Stuck += 1
	else
		load.Bags += 1
		load.Kinds[entry.Label] = (load.Kinds[entry.Label] or 0) + 1
	end
end

-- Draw the heap for the run's bag count: every bag stacked in its place
-- (Layout.HeapBagCF; bag k never moves, new bags are only added), and write the
-- tally boards.
local HEAP_MAX_BAGS = 600 -- parts budget; far beyond a normal run
local function showHeap()
	local f = world.Folder:FindFirstChild("Heap")
	if not f then
		return
	end
	local n = heap.Bags
	local bags = f:FindFirstChild("Bags")
	if bags then
		local shown = bags:GetAttribute("Shown") or 0
		if shown > n then -- Replay / New Game: the heap shrank
			bags:ClearAllChildren()
			shown = 0
		end
		for k = shown + 1, math.min(n, HEAP_MAX_BAGS) do
			WorldBuilder.HeapBag(bags, k, Layout.HeapBagCF(k))
		end
		bags:SetAttribute("Shown", math.min(n, HEAP_MAX_BAGS))
	end
	for _, board in f:GetChildren() do
		local label = board.Name == "HeapBoard" and board:FindFirstChild("Label", true)
		if label and label:IsA("TextLabel") then
			label.Text = string.format("HEAP: %d BAG%s", n, if n == 1 then "" else "S")
		end
	end
end

-- The truck stands at the tipping edge (only there can it be unloaded).
local function truckAtTip(): boolean
	return (world.Truck:GetPivot().Position - Layout.TruckAtTip.Position).Magnitude < 2
end
-- Where the truck spends the night / starts the day: at the tipping edge while it is
-- still loaded (unload before the shift), otherwise in its parking spot.
local function truckRestCF(): CFrame
	return if load.Bags > 0 then Layout.TruckAtTip else Layout.TruckAtBay
end
HomeNight.Setup(world.Home)
HomeNight.Reset(true)
Ambient.Init()

-- Card pictures for the incident database (client ViewportFrames): every anomaly's true
-- form, untagged so no client effect touches the copies.
do
	local old = GM:FindFirstChild("CardModels")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "CardModels"
	for _, variant in HomeCatalog.Order do
		local ok, m = pcall(FindModels.TrueForm, variant, CFrame.new(), f)
		if ok and m then
			m.Name = variant
			for _, inst in { m, table.unpack(m:GetDescendants()) } do
				for _, tag in inst:GetTags() do
					inst:RemoveTag(tag)
				end
				if inst:IsA("BasePart") then
					inst.Anchored = true
					inst.CanCollide = false
				elseif inst:IsA("Light") or inst:IsA("Sound") or inst:IsA("ParticleEmitter") then
					inst:Destroy()
				end
			end
		end
	end
	f.Parent = GM
end

local function repairCost(escaped): number
	if not escaped or #escaped == 0 then
		return 0
	end
	return REPAIR_BASE + REPAIR_PER_EXTRA * (#escaped - 1)
end

local NIGHT_SECONDS = 8 -- the "THAT NIGHT…" sequence between clock-out and the report
local BREAKOUT_SECONDS = 3.5 -- extra time when something broke out of the compactor
local UNLOAD_SECONDS = 3.4 -- tailgate up and the load out (client animation), then the heap grows

-- Where yesterday's escaped anomalies stand and watch the route (no chasing: they
-- vanish when you get close). Base frames on the ground, LookVector = where they face.
local function escapeSpot(deg: number): CFrame
	-- On the grass inside the ring, looking out at the road.
	local p = Layout.RingPos(deg, Layout.RingRadius - Layout.RoadHalf - Layout.WalkWidth - 4)
	return CFrame.lookAt(p, p + Layout.RingOutward(deg))
end
local ESCAPE_SPOTS = { escapeSpot(150), escapeSpot(225), escapeSpot(330) }

-- Totals over every day of this run (a replayed day counts once, with its latest result).
local function runSummary()
	local days, secured, anomalies, pay = 0, 0, 0, 0
	for _, d in runLog do
		days += 1
		secured += d.Secured
		anomalies += d.Anomalies
		pay += d.Pay
	end
	return { Days = days, Secured = secured, Anomalies = anomalies, Pay = pay }
end

---------------------------------------------------------------- helpers
local function rootOf(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return root, hum
end

local function near(player: Player, part: BasePart, maxDist: number?): boolean
	local root = rootOf(player)
	if not root or not part then
		return false
	end
	if not maxDist then
		local pp = part:FindFirstChildOfClass("ProximityPrompt")
		maxDist = (if pp then pp.MaxActivationDistance else 10) + DISTANCE_SLACK
	end
	return (root.Position - part.Position).Magnitude <= maxDist
end

local function crewIndex(player: Player): number?
	return table.find(crew, player)
end

local function crewNames()
	local names = {}
	for _, p in crew do
		table.insert(names, p.DisplayName)
	end
	return names
end

local function mainCarrier(): Player?
	for p, c in carrying do
		if c.Kind == "main" then
			return p
		end
	end
	return nil
end

local function isDown(p: Player): boolean
	return p:GetAttribute("GM_Down") == true
end

local function anyDown(): boolean
	for _, p in crew do
		if isDown(p) then
			return true
		end
	end
	return false
end

-- Extras collectable right now (not yet taken or decided): on foot, whenever the
-- truck is parked somewhere on the ring.
local function extraOpen(ex): boolean
	return state ~= nil and state.Phase == "AtStop" and not ex.Picked and not ex.Decision
end

local function shopOpen(): boolean
	return state ~= nil and dayCfg.ShopOpen == true and state.Phase == "Depot"
end

local function snapshot()
	local stop = dayCfg.Stops[state.StopIndex]
	return {
		RunId = runId,
		Day = state.Day,
		DayCount = DayConfig.Count,
		HasNextDay = DayConfig.Days[state.Day + 1] ~= nil,
		Title = dayCfg.Title,
		Hints = dayCfg.Hints,
		Phase = state.Phase,
		StopIndex = state.StopIndex,
		StopCount = state:StopCount(),
		Address = if stop then DayConfig.Address(stop, dayCfg.Street) else nil,
		Coach = if stop and state.Phase == "AtStop" then stop.Coach else nil,
		Target = state.Target,
		PickedUp = state.PickedUp[state.StopIndex] == true,
		Decided = state.Decisions[state.StopIndex] ~= nil,
		QuarantineCount = #state.Quarantine,
		Settlement = state.Settlement,
		Wallet = wallet,
		Owned = owned,
		BeltOwned = beltOwned,
		Slots = slotCount(),
		-- Per crew member (by UserId): carried scanners and their battery cells.
		Equip = (function()
			local t = {}
			for _, p in crew do
				t[tostring(p.UserId)] = { Loadout = loadout[p] or {}, Cells = playerCells(p) }
			end
			return t
		end)(),
		ShopOpen = shopOpen(),
		ShopToday = dayCfg.ShopOpen == true,
		Crew = crewNames(),
		CrewIds = (function()
			local ids = {}
			for _, p in crew do
				table.insert(ids, p.UserId)
			end
			return ids
		end)(),
		CarrierId = if mainCarrier() then mainCarrier().UserId else nil,
		CarrierName = if mainCarrier() then mainCarrier().DisplayName else nil,
		RepairDue = repairDue,
		Shaken = shakenFor[state.Day] or 1,
		Haunted = hauntOn[state.Day] ~= nil and #hauntOn[state.Day] > 0,
		Strikes = strikes,
		StrikesMax = STRIKES_MAX,
		GameOver = if gameOver then { Reason = gameOver.Reason, Day = gameOver.Day, Run = runSummary() } else nil,
		Leaving = if leaving then leaving.At else nil,
		EndedEarly = state.EndedEarly == true,
		Load = { Bags = load.Bags, Stuck = load.Stuck },
		HeapBags = heap.Bags,
		HeapStage = heap.Stage,
		Home = if state.Phase == "Home"
			then {
				Threats = home.Threats,
				Countered = home.Countered,
				EndsAt = home.EndsAt,
				Ending = home.Ending,
			}
			else nil,
		ExtrasHere = (function()
			local n = 0
			for _, ex in extras do
				if extraOpen(ex) then
					n += 1
				end
			end
			return n
		end)(),
	}
end

local function broadcast()
	if state then
		StateEvent:FireAllClients(snapshot())
	end
end

local function fx(kind: string, data: { [string]: any }?)
	local payload = data or {}
	payload.Kind = kind
	FxEvent:FireAllClients(payload)
end

-- Depot gate: shut before and after the shift, open while the truck is out on the route
-- (from "Start route" until it is back at the bay).
local function setGate(open: boolean)
	for _, g in CollectionService:GetTagged("GM_DepotGate") do
		if g:IsA("BasePart") and g:IsDescendantOf(workspace) and g:GetAttribute("Open") ~= open then
			g:SetAttribute("Open", open)
			local cf = g:GetAttribute(if open then "OpenCF" else "ClosedCF")
			if cf then
				TweenService:Create(g, TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = cf }):Play()
			end
			if g.Name == "DepotGate" then
				local snd = Instance.new("Sound")
				snd.SoundId = Sounds.Lock
				snd.Volume = 0.8
				snd.PlaybackSpeed = 0.6
				snd.RollOffMaxDistance = 90
				snd.Parent = g
				snd:Play()
				Debris:AddItem(snd, 4)
			end
		end
	end
end

local function refreshPrompts()
	local phase, i = state.Phase, state.StopIndex
	setGate(phase == "Driving" or phase == "AtStop")
	local count = state:StopCount()
	local decided = state.Decisions[i] ~= nil
	local holding = next(carrying) ~= nil
	-- Each crew member gets in on their own; the first one starts the countdown.
	world.CabPrompt.Enabled = not busy and not anyDown() and gameOver == nil and ((phase == "Depot" and repairDue <= 0) or (phase == "AtStop" and decided))
	repairPrompt.Enabled = phase == "Depot" and repairDue > 0
	unloadPrompt.Enabled = not busy and not holding and (phase == "Return" or phase == "Depot") and load.Bags > 0 and truckAtTip()
	unloadPrompt.ObjectText = string.format("%d bag%s onto the heap", load.Bags, if load.Bags == 1 then "" else "s")
	repairPrompt.ObjectText = string.format("Torn open overnight — $%d", repairDue)
	world.CabPrompt.ActionText = if phase == "Depot" then "Get in · start route" elseif i >= count then "Get in · return to depot" else "Get in · next stop"
	local anyCarry = phase == "AtStop" and holding
	world.HopperPrompt.Enabled = anyCarry
	for _, pp in world.LockerPrompts do
		pp.Enabled = anyCarry
	end
	world.ClockPrompt.Enabled = phase == "Return"
	world.ShopPrompt.Enabled = shopOpen()
	if world.EquipLockerPrompt then
		world.EquipLockerPrompt.Enabled = phase == "Depot" or phase == "Intro"
	end
	if world.ShopStatus then
		world.ShopStatus.Text = if not dayCfg.ShopOpen then "CLOSED TONIGHT" elseif shopOpen() then "OPEN — BEFORE YOUR ROUTE" else "CLOSED UNTIL TOMORROW"
		world.ShopStatus.TextColor3 = if shopOpen() then Color3.fromRGB(140, 220, 140) else Color3.fromRGB(220, 120, 90)
	end
	for stop, rec in finds do
		-- Every house's bag while the truck is parked (the others on foot).
		rec.Prompt.Enabled = phase == "AtStop" and not state.PickedUp[stop] and not state.Decisions[stop]
	end
	for _, ex in extras do
		if ex.Rec.Prompt.Parent then
			ex.Rec.Prompt.Enabled = not busy and extraOpen(ex)
		end
	end
end

local function rejected(action: string, reason: string?)
	if IS_STUDIO then
		print(string.format("[GarbageMan] %s rejected: %s", action, tostring(reason)))
	end
	return false, reason
end

local function isCrew(player: Player?): boolean
	return state ~= nil and player ~= nil and crewIndex(player) ~= nil
end

local function setWalkSpeed(player: Player?, speed: number)
	if not player then
		return
	end
	local _, hum = rootOf(player)
	if hum then
		hum.WalkSpeed = speed
	end
end

-- Place a character and tell its client where to put the camera (behind, looking ahead).
local function placeAt(player: Player, cf: CFrame)
	local char = player.Character
	if char then
		char:PivotTo(cf)
		FxEvent:FireClient(player, { Kind = "Place", CF = cf })
	end
end

---------------------------------------------------------------- scanners (tools)
local function scannerTools(player: Player)
	local found = {}
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if container then
			for _, t in container:GetChildren() do
				if t:IsA("Tool") and t:GetAttribute("ScannerId") then
					found[t:GetAttribute("ScannerId")] = t
				end
			end
		end
	end
	return found
end

-- Keep a player's loadout valid (owned, unique, fits the belt) and fill free slots
-- with owned scanners in catalog order.
local function fillLoadout(player: Player)
	local room = slotCount() - 1
	local list, seen = {}, {}
	for _, id in loadout[player] or {} do
		if owned[id] and not seen[id] and #list < room then
			table.insert(list, id)
			seen[id] = true
		end
	end
	for _, id in ScannerCatalog.Order do
		if #list >= room then
			break
		end
		if owned[id] and not seen[id] then
			table.insert(list, id)
			seen[id] = true
		end
	end
	loadout[player] = list
end

-- Make a crew member's tools match their loadout and batteries.
local function syncTools(player: Player?)
	if not player then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local have = scannerTools(player)
	local member = crewIndex(player) ~= nil
	local carry = {}
	for _, id in (if member then loadout[player] else nil) or {} do
		carry[id] = true
	end
	for id, tool in have do
		if not carry[id] or not owned[id] then
			tool:Destroy()
		end
	end
	if not member then
		return
	end
	local mine = playerCells(player)
	for _, id in loadout[player] or {} do
		local item = ScannerCatalog.Items[id]
		local charge = mine[id] or 0
		local tool = have[id]
		if tool and tool.Parent then
			Scanners.SetCharge(tool, item, charge)
		else
			Scanners.Build(item, charge).Parent = backpack
		end
	end
end

local function syncAllTools()
	for _, p in crew do
		syncTools(p)
	end
end

---------------------------------------------------------------- carrying
-- Arms held out in front while carrying: the server only marks the character
-- (GM_Carry = 0 none, 1 carrying, 2 heavy); every client bends the arms after the
-- walk animation each frame, so both crew members see it on both rigs.
local function setCarryPose(player: Player?, on: boolean, heavy: boolean?)
	local char = player and player.Character
	if char then
		char:SetAttribute("GM_Carry", if not on then 0 elseif heavy then 2 else 1)
		if not on then
			char:SetAttribute("GM_CarryNormal", nil)
		end
	end
end

-- A carrier lost their pickup (respawned / left / froze / the bag tore): it goes back
-- to where it was picked up.
local function dropCarried(who: Player)
	local c = carrying[who]
	carrying[who] = nil
	if not c then
		return
	end
	if c.Conn then
		c.Conn:Disconnect()
	end
	setWalkSpeed(who, NORMAL_WALKSPEED)
	setCarryPose(who, false)
	if not state then
		return
	end
	if c.Kind == "main" then
		if state:DropCarried(c.Stop) and finds[c.Stop] then
			FindModels.ReturnToBase(finds[c.Stop])
			finds[c.Stop].Model:SetAttribute("Carried", nil)
		end
	else
		local ex = extras[c.Index]
		if ex and not ex.Decision then
			ex.Picked = false
			FindModels.ReturnToBase(ex.Rec)
			ex.Rec.Model:SetAttribute("Carried", nil)
		end
	end
	refreshPrompts()
	broadcast()
end

-- Start carrying `rec` (weld, pose, speed); fragile bags tear when their carrier jumps.
local function startCarry(player: Player, rec, entry: { [string]: any })
	local root, hum = rootOf(player)
	local variant = rec.Entry.Variant
	FindModels.Attach(rec, root, variant == "heavy")
	setCarryPose(player, true, variant == "heavy")
	-- Ordinary trash clatters in the bag (cans, bottles); anomalies only rustle.
	if player.Character then
		player.Character:SetAttribute("GM_CarryNormal", entry.Anomaly ~= true)
	end
	if variant == "heavy" then
		setWalkSpeed(player, HEAVY_WALKSPEED)
		fx("Heavy", { Part = rec.Bag, Carrier = player.UserId })
	elseif rec.Fragile then
		setWalkSpeed(player, FRAGILE_WALKSPEED)
	end
	if rec.Fragile and hum then
		entry.Conn = hum.StateChanged:Connect(function(_, new)
			if new == Enum.HumanoidStateType.Jumping and carrying[player] == entry then
				fx("Tore", { Part = rec.Bag, Carrier = player.UserId })
				dropCarried(player)
			end
		end)
	end
	rec.Model:SetAttribute("Carried", true) -- no scan outline while in someone's arms
	if rec.Bag:GetAttribute("Active") ~= nil then
		-- Beeper / emitter: the sound now comes from what is being carried.
		rec.Bag:SetAttribute("Source", "the bag " .. player.DisplayName .. " is holding")
		rec.Bag:SetAttribute("Active", true)
	end
	carrying[player] = entry
	fx("PickUp", { Part = rec.Bag })
end

---------------------------------------------------------------- arrivals
local function onArriveStop(stop: number, myRun: number)
	for _, ex in extras do
		if ex.Cfg.At == stop and ex.Rec.Bag:GetAttribute("Active") == false then
			ex.Rec.Bag:SetAttribute("Active", true)
		end
	end
	local rec = finds[stop]
	if rec and rec.Bag:GetAttribute("Active") == false then
		-- The truck's engine is off; a moment later the pickup starts making its sound.
		task.delay(2.5, function()
			if runId == myRun and state and state.StopIndex == stop and not state.Decisions[stop] and rec.Bag.Parent then
				rec.Bag:SetAttribute("Active", true)
			end
		end)
	end
end

local function onArriveDepot()
	DepotPresenter.ShowQuarantine(state.Quarantine)
end

-- Where crew member k steps out of the cab, looking at the pickup (or the window).
local function exitCFrame(k: number): CFrame
	local offset = Layout.TruckExits[k] or Layout.TruckExits[1]
	local exitPos = (truck:GetPivot() * offset).Position
	local look
	if state.Phase == "Return" then
		look = Layout.WindowLook
	else
		local rec = finds[state.StopIndex]
		look = if rec then rec.BagBase.Position else exitPos + Vector3.zAxis
	end
	if (Vector3.new(look.X, exitPos.Y, look.Z) - exitPos).Magnitude < 0.5 then
		look = exitPos + truck:GetPivot().LookVector
	end
	return CFrame.lookAt(exitPos, Vector3.new(look.X, exitPos.Y, look.Z))
end

local function drive(fromStop: number, target, myRun: number)
	truck:SetEngine(true)
	fx("Engine", { On = true, Part = world.CabDoor })
	-- The whole crew rides along, wherever they are standing.
	for k, p in crew do
		local _, hum = rootOf(p)
		truck:Board(hum, k)
	end
	-- Back up only into bins (reverse beeper); pull straight up to curb bags.
	local stopCfg = if typeof(target) == "number" then dayCfg.Stops[target] else nil
	local legs = Layout.RouteTo(fromStop, target, stopCfg ~= nil and stopCfg.Container == "bin")
	local finished = truck:Drive(legs, function(leg)
		if leg.Reverse then
			fx("TruckBeep", { Part = world.Hopper })
		end
	end, function()
		return runId ~= myRun
	end)
	if not finished or runId ~= myRun then
		return
	end
	fx("AirBrake", { Part = world.Hopper })
	state:Arrive()
	if state.Phase == "Return" then
		onArriveDepot()
	end
	-- Each client owns its character, so it also places itself next to the truck.
	local exits = {}
	for k, p in crew do
		exits[k] = exitCFrame(k)
		FxEvent:FireClient(p, { Kind = "Exit", CF = exits[k] })
	end
	truck:UnboardAll(function(k)
		return exits[k] or exitCFrame(k)
	end)
	truck:SetEngine(false)
	fx("Engine", { On = false, Part = world.CabDoor })
	if state.Phase == "AtStop" then
		onArriveStop(state.StopIndex, myRun)
	end
	busy = false
	refreshPrompts()
	broadcast()
end

---------------------------------------------------------------- the night
-- The compactor has been torn open from the inside; a dark trail runs to the gate.
-- Lives in Runtime, so the next day's reset clears it.
local function spawnBreakout()
	local f = Instance.new("Folder")
	f.Name = "Breakout"
	local bay = world.Truck:GetPivot()
	local function bp(name, size, cf, color, props)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		if props then
			for k, v in props do
				(p :: any)[k] = v
			end
		end
		p.Parent = f
		return p
	end
	-- Bent-out hopper flap and claw marks on the rear of the truck (truck space, +Z = rear).
	bp("TornFlap", Vector3.new(6.4, 2.6, 0.2), bay * CFrame.new(0, 5.6, 12.2) * CFrame.Angles(math.rad(55), 0, math.rad(8)), Color3.fromRGB(70, 70, 72), { Material = Enum.Material.DiamondPlate })
	for k = -1, 1 do
		bp("ClawMark", Vector3.new(0.12, 2.4, 0.05), bay * CFrame.new(k * 0.5 + 2.4, 4.2, 11.12) * CFrame.Angles(0, 0, math.rad(15)), Color3.fromRGB(10, 10, 10))
	end
	-- Trail of dark ooze round the truck and out through the gate.
	local points = { { 1, 13 }, { 5, 9 }, { 6.5, 3 }, { 7, -4 }, { 6, -12 }, { 3, -19 }, { 0.5, -26 } }
	for k, pt in points do
		local d = 2.2 - k * 0.15
		local blob = bp("Ooze", Vector3.new(0.06, d, d * 1.4), bay * CFrame.new(pt[1], 0.08, pt[2]) * CFrame.Angles(0, math.rad(k * 23), math.rad(90)), Color3.fromRGB(26, 34, 24), {
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Glass,
			Reflectance = 0.25,
		})
		local _ = blob
	end
	f.Parent = world.Runtime
end

-- Yesterday's escaped anomalies wait along the route in their true form.
local function spawnEscaped(variants)
	if not variants or #variants == 0 then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "Escaped"
	f.Parent = world.Runtime
	for k, variant in variants do
		local spot = ESCAPE_SPOTS[k]
		if not spot then
			break
		end
		local m = FindModels.TrueForm(variant, spot, f)
		m:SetAttribute("Name", FindModels.TrueFormName(variant))
		game:GetService("CollectionService"):AddTag(m, "GM_Vanish")
	end
end

---------------------------------------------------------------- actions
-- Prompts, HUD buttons and the Studio debug hook all go through these.
local Actions = {}
local startHome -- defined with the night at home
local standUp -- defined with the fear meter

-- A warning from the company. The third one ends the run (the caller decides when the
-- TERMINATED screen comes: right away, or after the night).
local function addStrike(reason: string): boolean
	if not state or gameOver then
		return gameOver ~= nil
	end
	table.insert(strikes, { Day = state.Day, Reason = reason })
	if #strikes >= STRIKES_MAX then
		gameOver = { Reason = reason, Day = state.Day }
	end
	fx("Strike", { Count = #strikes, Max = STRIKES_MAX, Reason = reason, Over = gameOver ~= nil })
	broadcast()
	return gameOver ~= nil
end

-- Game over now: the report screen becomes the TERMINATED screen.
local function terminateNow()
	if not state then
		return
	end
	leaving = nil
	busy = false
	state.Phase = "Complete"
	refreshPrompts()
	broadcast()
	fx("Terminated", { Reason = gameOver and gameOver.Reason or "?" })
end

-- Is every crew member sitting in their seat?
local function allAboard(): boolean
	for k, p in crew do
		local _, hum = rootOf(p)
		local seat = truck.Seats[k] or truck.Seats[1]
		if not hum or hum.SeatPart ~= seat then
			return false
		end
	end
	return true
end

local function departNow()
	leaving = nil
	local fromStop = state.StopIndex
	local ok, target = state:BeginDrive()
	if not ok then
		broadcast()
		return rejected("Depart", target)
	end
	busy = true
	refreshPrompts()
	broadcast()
	task.spawn(drive, fromStop, target, runId)
	return true, target
end

-- The cab door: get in. Alone (or once everyone sits) the truck leaves right away;
-- otherwise the others get BOARD_COUNTDOWN seconds to come, then they are fetched in.
-- The same rule holds for the last ride home: the shift goes on once the truck is back.
function Actions.Depart(player: Player)
	if not isCrew(player) then
		return rejected("Depart", "not in the crew")
	end
	if busy or gameOver then
		return rejected("Depart", "busy")
	end
	if not near(player, world.CabDoor) then
		return rejected("Depart", "too far from the cab")
	end
	if carrying[player] then
		return rejected("Depart", "still carrying a pickup")
	end
	if anyDown() then
		return rejected("Depart", "a crew member is down")
	end
	if state.Phase == "Depot" and repairDue > 0 then
		return rejected("Depart", "the compactor needs repairing first")
	end
	local target, err = state:NextTarget()
	if not target then
		return rejected("Depart", err)
	end
	local _, hum = rootOf(player)
	truck:Board(hum, crewIndex(player))
	if #crew <= 1 or allAboard() then
		return departNow()
	end
	if not leaving then
		leaving = { At = workspace:GetServerTimeNow() + BOARD_COUNTDOWN, Run = runId }
		fx("Leaving", { By = player.DisplayName, ById = player.UserId, Seconds = BOARD_COUNTDOWN })
		broadcast()
	end
	return true, "waiting"
end

-- While the truck waits: leave once everyone sits or the time is up (a pickup in
-- someone's arms is finished first); a crew member going down calls it off.
local function leavingTick()
	if not leaving then
		return
	end
	if not state or leaving.Run ~= runId or busy or gameOver or (state.Phase ~= "Depot" and state.Phase ~= "AtStop") then
		leaving = nil
		broadcast()
		return
	end
	if anyDown() then
		leaving = nil
		fx("LeavingCancelled", {})
		broadcast()
		return
	end
	if allAboard() then
		departNow()
	elseif workspace:GetServerTimeNow() >= leaving.At and next(carrying) == nil then
		departNow()
	end
end

function Actions.PickUp(player: Player, stop: number)
	if not isCrew(player) then
		return rejected("PickUp", "not in the crew")
	end
	if busy then
		return rejected("PickUp", "busy")
	end
	if carrying[player] or isDown(player) then
		return rejected("PickUp", "hands full or frozen")
	end
	local rec = finds[stop]
	if not rec then
		return rejected("PickUp", "no such pickup")
	end
	if not near(player, rec.Bag) then
		return rejected("PickUp", "too far")
	end
	local ok, err = state:PickUp(stop)
	if not ok then
		return rejected("PickUp", err)
	end
	local variant = rec.Entry.Variant
	if variant == "duplicate" then
		rec.Copy = FindModels.CopyInPlace(rec)
	end
	if rec.Shadow and variant ~= "shadow" then
		-- A normal shadow leaves with its bag; the moving one stays on the curb.
		rec.Shadow.Transparency = 1
	end
	startCarry(player, rec, { Kind = "main", Stop = stop })
	refreshPrompts()
	broadcast()
	return true
end

-- Extra pickups on foot (yards and back alleys near the current stop).
function Actions.PickUpExtra(player: Player, k: number)
	if not isCrew(player) then
		return rejected("PickUpExtra", "not in the crew")
	end
	local ex = extras[tonumber(k) or 0]
	if not ex or busy or not extraOpen(ex) then
		return rejected("PickUpExtra", "not available")
	end
	if carrying[player] or isDown(player) then
		return rejected("PickUpExtra", "hands full or frozen")
	end
	if not near(player, ex.Rec.Bag) then
		return rejected("PickUpExtra", "too far")
	end
	if ex.Moving then
		return rejected("PickUpExtra", "it got away")
	end
	ex.Picked = true
	startCarry(player, ex.Rec, { Kind = "extra", Index = tonumber(k) })
	refreshPrompts()
	broadcast()
	return true
end

function Actions.Decide(player: Player, choice: string)
	if not isCrew(player) then
		return rejected("Decide", "not in the crew")
	end
	if busy then
		return rejected("Decide", "busy")
	end
	if choice ~= "Compact" and choice ~= "Quarantine" then
		return rejected("Decide", "bad choice")
	end
	local c = carrying[player]
	if not c then
		return rejected("Decide", "not carrying a pickup")
	end
	local target
	if choice == "Compact" then
		target = world.Hopper
		if not near(player, target) then
			return rejected("Decide", "too far from the hopper")
		end
	else
		for _, locker in world.Lockers do
			if near(player, locker) then
				target = locker
			end
		end
		if not target then
			return rejected("Decide", "too far from a quarantine locker")
		end
	end
	local rec, info
	if c.Kind == "main" then
		local ok
		ok, info = state:Decide(c.Stop, choice)
		if not ok then
			return rejected("Decide", info)
		end
		rec = finds[c.Stop]
	else
		local ex = extras[c.Index]
		ex.Decision = choice
		rec = ex.Rec
		info = { Anomaly = rec.Entry.Anomaly == true, Extra = true }
		if choice == "Quarantine" then
			table.insert(state.Quarantine, { Stop = 0, Find = ex.Cfg.Find, Number = ex.Number })
		end
	end
	if choice == "Compact" then
		addToLoad(rec.Entry)
	end
	if c.Conn then
		c.Conn:Disconnect()
	end
	carrying[player] = nil
	setWalkSpeed(player, NORMAL_WALKSPEED)
	setCarryPose(player, false)
	FindModels.Detach(rec)
	local model = rec.Model
	local from = model:GetPivot()
	local to = target.CFrame
	task.spawn(function()
		for a = 0, 1, 0.1 do
			if not model.Parent then
				return
			end
			model:PivotTo(from:Lerp(to, a))
			task.wait(0.03)
		end
		model:Destroy()
	end)
	if rec.Shadow then
		rec.Shadow:Destroy()
		rec.Shadow = nil
	end
	fx(if choice == "Compact" then "Compact" else "Stored", { Part = target })
	if info.Corrupts then
		DepotPresenter.ApplyNumbers(state.Corruptions)
		fx("Corrupt", { Target = info.Corrupts })
	end
	refreshPrompts()
	broadcast()
	return true, info
end

-- Where an extra pickup lay, for reports and the database.
local function extraAddress(ex): string
	return if string.match(ex.Cfg.Spot, "^tower")
		then "Hollow Towers, floor " .. string.sub(ex.Cfg.Spot, 6)
		elseif ex.Cfg.Spot == "litter" then "Playground, second litter bin"
		else ex.Number .. " " .. dayCfg.Street .. (if ex.Cfg.Spot == "alley" then " (back)" else " (yard)")
end

-- Extra pickups decided today: their verdicts join the shift report.
local function settleExtras(result)
	local pay = dayCfg.Pay
	local collected = 0
	for _, ex in extras do
		if ex.Decision then
			collected += 1
			local entry = ex.Rec.Entry
			local verdict
			if entry.Anomaly then
				result.Anomalies += 1
				if ex.Decision == "Quarantine" then
					verdict = "Secured"
					result.Secured += 1
					result.Correct += 1
					result.Pay.Bonus += pay.Correct
				else
					verdict = "Anomaly compacted"
					result.Compacted += 1
					result.Pay.Penalty += pay.CompactedAnomaly
				end
			elseif ex.Decision == "Quarantine" then
				verdict = "False alarm"
				result.FalseAlarms += 1
				result.Pay.Penalty += pay.FalseAlarm
			else
				verdict = "Correct"
				result.Correct += 1
				result.Pay.Bonus += pay.Correct
			end
			table.insert(result.Rows, {
				Extra = true,
				Address = extraAddress(ex),
				Label = entry.Label,
				Anomaly = entry.Anomaly,
				Variant = entry.Variant,
				Decision = ex.Decision,
				Verdict = verdict,
			})
		end
	end
	result.ExtrasCollected = collected
	result.Pay.Total = math.max(0, result.Pay.Base + result.Pay.Bonus + result.Pay.Penalty)
end

---------------------------------------------------------------- the night at home
-- After the night sequence the crew is at home. Every threat shows itself; each can be
-- countered at its station for money. Going to bed (or the time running out) ends it:
-- whatever is still active jumps at them, and the next day their nerves fray faster.
local HOME_SCARE_SECONDS = 1.7 -- per jumpscare (client cinematic)

local function finishHome()
	local myRun = runId
	local unresolved = {}
	for _, v in home.Threats do
		if not home.Countered[v] then
			table.insert(unresolved, v)
		end
	end
	local result = home.Result
	local names = {}
	for _, v in unresolved do
		table.insert(names, HomeCatalog.Threats[v].Name)
	end
	local shaken = math.min(HomeCatalog.ShakenMax, 1 + HomeCatalog.ShakenPerThreat * #unresolved)
	if DayConfig.Days[state.Day + 1] then
		shakenFor[state.Day + 1] = if #unresolved > 0 then shaken else nil
		-- What was not countered comes back on the route tomorrow and hunts whoever breaks down.
		hauntOn[state.Day + 1] = if #unresolved > 0 then table.clone(unresolved) else nil
	end
	result.Home = {
		Threats = #home.Threats,
		Countered = #home.Threats - #unresolved,
		Spent = home.Spent,
		Unresolved = names,
		Shaken = if #unresolved > 0 then shaken else 1,
	}
	result.Wallet = wallet
	local wait = 1.5
	if #unresolved > 0 then
		local shown = { table.unpack(unresolved, 1, math.min(3, #unresolved)) }
		local bases = HomeNight.SpawnScares(shown)
		fx("HomeScare", { Variants = shown, Bases = bases, Names = names })
		wait = 0.6 + HOME_SCARE_SECONDS * #shown + 1.2
	else
		fx("HomeSleep", {})
	end
	task.delay(wait, function()
		if runId ~= myRun or not state or state.Phase ~= "Home" then
			return
		end
		HomeNight.ClearScares()
		HomeNight.SetDawn(true)
		fx("HomeMorning", { Shaken = result.Home.Shaken, Count = #unresolved })
		task.delay(3, function()
			if runId == myRun and state and state.Phase == "Home" then
				state.Phase = "Complete"
				refreshPrompts()
				broadcast()
				if gameOver then
					fx("Terminated", { Reason = gameOver.Reason })
				end
			end
		end)
	end)
end

local function endHome()
	if not state or state.Phase ~= "Home" or home.Ending then
		return
	end
	home.Ending = true
	HomeNight.Silence()
	broadcast()
	finishHome()
end

startHome = function(result, threats: { string })
	home.Threats = threats
	home.Countered = {}
	home.Bought = {}
	home.Spent = 0
	home.Ending = false
	home.Result = result
	home.EndsAt = workspace:GetServerTimeNow() + HomeCatalog.Seconds
	state.Phase = "Home"
	HomeNight.Reset(false)
	for _, v in threats do
		HomeNight.Activate(v)
	end
	HomeNight.OpenAll()
	local sleep = HomeNight.SleepPrompt()
	if sleep then
		sleep.Enabled = true
	end
	for k, p in crew do
		dropCarried(p)
		if isDown(p) then
			standUp(p)
		end
		setWalkSpeed(p, NORMAL_WALKSPEED)
		placeAt(p, Layout.HomeStarts[k] or Layout.HomeStarts[1])
	end
	refreshPrompts()
	broadcast()
	fx("HomeStart", { Count = #threats })
	local myRun = runId
	task.delay(HomeCatalog.Seconds, function()
		if runId == myRun then
			endHome()
		end
	end)
end

function Actions.Counter(player: Player, variant: string)
	if not isCrew(player) then
		return rejected("Counter", "not in the crew")
	end
	if not state or state.Phase ~= "Home" or home.Ending then
		return rejected("Counter", "phase")
	end
	-- Every action is on offer, whether anything is there or not (decoys included); only
	-- the right cure for a threat that is really in the house counts.
	local action = typeof(variant) == "string" and HomeCatalog.Action(variant)
	if not action or home.Bought[variant] then
		return rejected("Counter", "nothing to buy")
	end
	local station = HomeNight.Station(variant)
	if not station or not near(player, station, 10) then
		return rejected("Counter", "too far")
	end
	if wallet < action.Price then
		FxEvent:FireClient(player, { Kind = "HomeNoMoney", Price = action.Price, Wallet = wallet, Cure = action.Cure })
		return rejected("Counter", "not enough money")
	end
	wallet -= action.Price
	home.Spent += action.Price
	home.Bought[variant] = true
	if HomeCatalog.Threats[variant] and table.find(home.Threats, variant) then
		home.Countered[variant] = true
	end
	HomeNight.Counter(variant)
	-- Neutral feedback: whether it helped shows only in the house (the signs stop).
	fx("HomeCountered", { Variant = variant, Part = station, By = player.DisplayName, Done = action.Cure .. ": done.", Price = action.Price })
	broadcast()
	return true
end

function Actions.Sleep(player: Player)
	if not isCrew(player) then
		return rejected("Sleep", "not in the crew")
	end
	if not state or state.Phase ~= "Home" or home.Ending then
		return rejected("Sleep", "phase")
	end
	endHome()
	return true
end

-- After the clock-out (or a blackout): pay, the night sequence, then the report.
local function finishDay(result, wakeHome: boolean)
	settleExtras(result)
	wallet += result.Pay.Total
	result.Wallet = wallet
	-- Two or more anomalies in the press in one shift: a warning.
	if result.Compacted >= 2 then
		addStrike(string.format("%d anomalies compacted on day %d", result.Compacted, state.Day))
		result.Strike = "Warning: " .. result.Compacted .. " anomalies went into the press."
	end
	-- Report: the whole result (the night at home is added to it later), for the database.
	runLog[state.Day] = { Secured = result.Secured, Anomalies = result.Anomalies, Pay = result.Pay.Total, Report = result }
	result.Run = runSummary()

	-- The night: secured finds show their true form behind the glass; every anomaly that
	-- went into the press breaks out of the truck. The report follows after the sequence.
	local secured = {}
	for _, q in state.Quarantine do
		table.insert(secured, { Stop = q.Stop, Find = q.Find, Number = q.Number or dayCfg.Stops[q.Stop].Number })
	end
	nightReveal[state.Day] = secured
	local escaped = {}
	for i, stop in dayCfg.Stops do
		local entry = FindCatalog[stop.Find]
		if entry.Anomaly and state.Decisions[i] == "Compact" then
			table.insert(escaped, entry.Variant)
		end
	end
	for _, ex in extras do
		if ex.Rec.Entry.Anomaly and ex.Decision == "Compact" then
			table.insert(escaped, ex.Rec.Entry.Variant)
		end
	end
	escapedOn[state.Day] = escaped
	-- What follows the crew home: every anomaly of the day that was compacted (it broke
	-- out) or missed. Whatever was secured stays locked in quarantine.
	local seen = {}
	for i, stop in dayCfg.Stops do
		local entry = FindCatalog[stop.Find]
		if entry.Anomaly and state.Decisions[i] ~= "Quarantine" then
			seen[entry.Variant] = true
		end
	end
	for _, ex in extras do
		if ex.Rec.Entry.Anomaly and ex.Decision ~= "Quarantine" then
			seen[ex.Rec.Entry.Variant] = true
		end
	end
	local threats = {}
	for _, v in HomeCatalog.Order do
		if seen[v] then
			table.insert(threats, v)
		end
	end
	result.Escaped = #escaped
	result.Unloaded = { Bags = unloadedToday.Bags, Kinds = table.clone(unloadedToday.Kinds) }
	result.HeapBags = heap.Bags
	result.LoadLeft = load.Bags
	result.Stuck = load.Stuck
	result.Revealed = #secured
	result.WokeHome = wakeHome
	state.Phase = "Night" -- TourState knows Complete; the server holds it back for the night
	result.RepairTomorrow = if DayConfig.Days[state.Day + 1] then repairCost(escaped) else 0
	DepotPresenter.ShowQuarantine(secured, true)
	-- Overnight the truck stays at the tipping edge if it is still loaded, otherwise in
	-- its parking spot; whatever broke out leaves the compactor torn open. Done just
	-- after the screen goes dark.
	local nightRun = runId
	task.delay(1, function()
		if runId == nightRun then
			truck:PivotTo(truckRestCF())
			if #escaped > 0 then
				spawnBreakout()
			end
		end
	end)
	refreshPrompts()
	broadcast()
	fx("Night", { Escaped = #escaped, Revealed = #secured, WakeHome = wakeHome })
	local myRun = runId
	local seconds = NIGHT_SECONDS + (if #escaped > 0 then BREAKOUT_SECONDS else 0) + (if wakeHome then 4 else 0)
	task.delay(seconds, function()
		if runId == myRun and state and state.Phase == "Night" then
			startHome(result, threats)
		end
	end)
end

function Actions.ClockOut(player: Player)
	if not isCrew(player) then
		return rejected("ClockOut", "not in the crew")
	end
	if busy then
		return rejected("ClockOut", "busy")
	end
	if not near(player, world.TimeClock) then
		return rejected("ClockOut", "too far from the time clock")
	end
	local ok, result = state:ClockOut()
	if not ok then
		return rejected("ClockOut", result)
	end
	fx("ClockOut", { Part = world.TimeClock })
	finishDay(result, false)
	return true, result
end

-- Scan a pickup with one of your scanners: the bag you face (outlined on your screen),
-- else any undecided one in range. Uses one cell of that scanner's battery (your own).
function Actions.Scan(player: Player, scannerId: string, aimed: Instance?)
	if not isCrew(player) then
		return rejected("Scan", "not in the crew")
	end
	local item = typeof(scannerId) == "string" and ScannerCatalog.Items[scannerId]
	if not item then
		return rejected("Scan", "unknown scanner")
	end
	if not owned[scannerId] or not table.find(loadout[player] or {}, scannerId) then
		return rejected("Scan", "not carried")
	end
	local mine = playerCells(player)
	if (mine[scannerId] or 0) <= 0 then
		FxEvent:FireClient(player, { Kind = "ScanEmpty", Scanner = scannerId })
		return rejected("Scan", "battery empty")
	end
	if state.Phase ~= "AtStop" then
		FxEvent:FireClient(player, { Kind = "ScanNothing", Scanner = scannerId })
		return rejected("Scan", "no pickup here")
	end
	-- Every undecided pickup in range (any house's bag, extras); the aimed one wins,
	-- else the nearest.
	local candidates = {}
	for stop, r in finds do
		if not state.Decisions[stop] and r.Bag.Parent and near(player, r.Bag, SCAN_RANGE) then
			table.insert(candidates, r)
		end
	end
	for _, ex in extras do
		if not ex.Decision and ex.Rec.Bag.Parent and near(player, ex.Rec.Bag, SCAN_RANGE) then
			table.insert(candidates, ex.Rec)
		end
	end
	local rec = nil
	local root = rootOf(player)
	local best = math.huge
	for _, r in candidates do
		if aimed ~= nil and (r.Model == aimed or r.Bag == aimed) then
			rec = r
			break
		end
		local d = if root then (r.Bag.Position - root.Position).Magnitude else 0
		if d < best then
			best, rec = d, r
		end
	end
	if not rec then
		FxEvent:FireClient(player, { Kind = "ScanNothing", Scanner = scannerId })
		return rejected("Scan", "no pickup in range")
	end
	mine[scannerId] -= 1
	syncTools(player)
	local positive = rec.Entry.Kind == item.Detects
	-- Both crew members see the reading; the scanning player's name goes along.
	fx("Scan", { Scanner = scannerId, Positive = positive, Part = rec.Bag, By = player.DisplayName, ById = player.UserId, Left = mine[scannerId] })
	broadcast()
	return true, positive
end

function Actions.OpenShop(player: Player)
	if not isCrew(player) then
		return rejected("OpenShop", "not in the crew")
	end
	if not shopOpen() then
		return rejected("OpenShop", "closed")
	end
	if not near(player, world.ShopCounter) then
		return rejected("OpenShop", "too far from the counter")
	end
	FxEvent:FireClient(player, { Kind = "Shop" })
	return true
end

function Actions.Buy(player: Player, scannerId: string)
	if not isCrew(player) then
		return rejected("Buy", "not in the crew")
	end
	local isBelt = scannerId == ScannerCatalog.Belt.Id
	local item = if isBelt then ScannerCatalog.Belt elseif typeof(scannerId) == "string" then ScannerCatalog.Items[scannerId] else nil
	if not item then
		return rejected("Buy", "unknown item")
	end
	if not shopOpen() then
		return rejected("Buy", "closed")
	end
	if not near(player, world.ShopCounter) then
		return rejected("Buy", "too far from the counter")
	end
	if (isBelt and beltOwned) or (not isBelt and owned[scannerId]) then
		return rejected("Buy", "already owned")
	end
	if wallet < item.Price then
		return rejected("Buy", "not enough money")
	end
	wallet -= item.Price
	if isBelt then
		beltOwned = true
	else
		owned[scannerId] = true
		for _, p in crew do
			playerCells(p)[scannerId] = ScannerCatalog.ChargesPerDay
		end
	end
	for _, p in crew do
		fillLoadout(p)
	end
	syncAllTools()
	fx("Bought", { Scanner = scannerId, Part = world.ShopCounter, By = player.DisplayName })
	broadcast()
	return true
end

-- The equipment locker in the depot: pick which scanners go into the device bar (before
-- the route only). `ids` in slot order; must be owned, unique and fit the belt.
function Actions.OpenLocker(player: Player)
	if not isCrew(player) or not world.EquipLocker or not near(player, world.EquipLocker, 12) then
		return rejected("OpenLocker", "too far")
	end
	FxEvent:FireClient(player, { Kind = "Locker" })
	return true
end

function Actions.SetLoadout(player: Player, ids: any)
	if not isCrew(player) then
		return rejected("SetLoadout", "not in the crew")
	end
	if not state or (state.Phase ~= "Depot" and state.Phase ~= "Intro") then
		return rejected("SetLoadout", "only before the route")
	end
	if not world.EquipLocker or not near(player, world.EquipLocker, 14) then
		return rejected("SetLoadout", "too far from the locker")
	end
	if typeof(ids) ~= "table" then
		return rejected("SetLoadout", "bad list")
	end
	local list, seen = {}, {}
	for _, id in ids do
		if typeof(id) == "string" and owned[id] and not seen[id] then
			table.insert(list, id)
			seen[id] = true
		end
	end
	if #list > slotCount() - 1 then
		return rejected("SetLoadout", "too many")
	end
	loadout[player] = list
	syncTools(player)
	broadcast()
	return true
end

-- Morning after a breakout: patch the compactor before the route. Costs money even
-- if the wallet goes below zero.
function Actions.Repair(player: Player)
	if not isCrew(player) then
		return rejected("Repair", "not in the crew")
	end
	if state.Phase ~= "Depot" or repairDue <= 0 then
		return rejected("Repair", "nothing to repair")
	end
	if not near(player, world.Hopper, 13) then
		return rejected("Repair", "too far from the compactor")
	end
	local cost = repairDue
	-- Short of money: the company pays, and writes it down as a warning.
	local covered = wallet < cost
	if not covered then
		wallet -= cost
	end
	repairDue = 0
	local damage = world.Runtime:FindFirstChild("Breakout")
	if damage then
		damage:Destroy()
	end
	fx("Repaired", { Cost = if covered then 0 else cost, Covered = covered, By = player.DisplayName, Part = world.Hopper, Wallet = wallet })
	refreshPrompts()
	broadcast()
	if covered and addStrike(string.format("Company paid the $%d repair", cost)) then
		terminateNow()
	end
	return true
end

-- Tip the compactor's load onto the heap (truck at the bay: end of the shift, or the
-- next morning if it was forgotten). Only ordinary trash comes out; the heap grows one
-- stage per unload that had any. An empty compactor changes nothing.
function Actions.Unload(player: Player)
	if not isCrew(player) then
		return rejected("Unload", "not in the crew")
	end
	if busy or not state or (state.Phase ~= "Return" and state.Phase ~= "Depot") then
		return rejected("Unload", "phase")
	end
	if not truckAtTip() then
		return rejected("Unload", "not at the tipping edge")
	end
	if not near(player, world.Hopper, 13) then
		return rejected("Unload", "too far from the compactor")
	end
	if load.Bags <= 0 then
		FxEvent:FireClient(player, { Kind = "UnloadEmpty", Stuck = load.Stuck })
		return rejected("Unload", "empty")
	end
	local n, kinds = load.Bags, load.Kinds
	local before = heap.Bags
	heap.Bags += n
	heap.Stage = math.min(WorldBuilder.HeapStages, heap.Stage + 1)
	unloadedToday.Bags += n
	for label, count in kinds do
		unloadedToday.Kinds[label] = (unloadedToday.Kinds[label] or 0) + count
	end
	load.Bags = 0
	load.Kinds = {}
	-- Where the new bags land (the client throws them there); at most 16 fly visibly.
	local targets = {}
	for k = before + 1, heap.Bags do
		table.insert(targets, Layout.HeapBagCF(k, heap.Bags))
	end
	while #targets > 16 do
		table.remove(targets, 1)
	end
	busy = true
	refreshPrompts()
	fx("Unload", { Part = world.Hopper, Bags = n, Kinds = kinds, Stuck = load.Stuck, Heap = heap.Bags, By = player.DisplayName, Targets = targets })
	broadcast()
	-- The tailgate lifts, the load slides out (client animation), the heap grows, the
	-- tailgate shuts and the truck rolls forward into its parking spot.
	local myRun = runId
	task.delay(UNLOAD_SECONDS, function()
		if runId ~= myRun then
			return
		end
		showHeap()
		task.wait(1.6)
		if runId ~= myRun then
			return
		end
		truck:SetEngine(true)
		fx("Engine", { On = true, Part = world.CabDoor })
		truck:Drive(Layout.ParkLegs(), nil, function()
			return runId ~= myRun
		end)
		truck:SetEngine(false)
		fx("Engine", { On = false, Part = world.CabDoor })
		if runId == myRun then
			busy = false
			refreshPrompts()
			broadcast()
		end
	end)
	return true
end

---------------------------------------------------------------- torch
-- A real flashlight in every crew member's right hand (switched by the server so the
-- partner sees it too). The clients raise the arm while it is on and aim it along the
-- view. The battery (GM_Battery) drains while it is on and refills every morning.
local TORCH_BRIGHTNESS = 6
local function torchLight(player: Player): SpotLight?
	local char = player.Character
	local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return nil
	end
	local model = char:FindFirstChild("Flashlight")
	if not model then
		model = Instance.new("Model")
		model.Name = "Flashlight"
		-- The beam leaves the hand along its -Y axis (the arm's pointing direction).
		local grip = if hand.Name == "RightHand" then CFrame.new(0, -0.35, 0) else CFrame.new(0, -1.05, 0)
		-- The light and the visible torch hang on an invisible emitter jointed to the root
		-- at the right shoulder (TorchAim). While the torch is on, the clients tilt that joint
		-- along the view and the torch parts ride on the emitter, so nothing swings with the
		-- walk animation. While it is off, the torch parts hang in the right hand.
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local emit = Instance.new("Part")
		emit.Name = "Emitter"
		emit.Size = Vector3.new(0.1, 0.1, 0.1)
		emit.Transparency = 1
		emit.CanCollide, emit.CanQuery, emit.CanTouch, emit.Massless = false, false, false, true
		local shoulder = CFrame.new(0.65, 0.65, -0.3)
		local tipFromShoulder = CFrame.new(-0.3, -0.1, 2.9) -- C1: the tip sits 2.9 studs ahead
		if root then
			emit.CFrame = root.CFrame * shoulder * tipFromShoulder:Inverse()
			local m = Instance.new("Motor6D")
			m.Name = "TorchAim"
			m.Part0 = root
			m.Part1 = emit
			m.C0 = shoulder
			m.C1 = tipFromShoulder
			m.Parent = emit
		else
			emit.CFrame = hand.CFrame * grip * CFrame.new(0, -1.3, 0) * CFrame.Angles(math.rad(-90), 0, 0)
		end
		emit.Parent = model
		-- `along` = distance behind the tip (emitter) when the torch is aimed.
		local function piece(name, size, offset: CFrame, along: number, color, material)
			local p = Instance.new("Part")
			p.Name = name
			p.Shape = Enum.PartType.Cylinder
			p.Size = size
			p.Color = color
			p.Material = material
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CastShadow = false
			-- A cylinder's axis is its X; in the hand it runs along the hand's -Y, on the
			-- emitter along its -Z (the beam).
			local handC0 = grip * offset * CFrame.Angles(0, 0, math.rad(90))
			local aimC0 = CFrame.new(0, 0, along) * CFrame.Angles(0, math.rad(90), 0)
			p:SetAttribute("HandC0", handC0)
			p:SetAttribute("AimC0", aimC0)
			p.CFrame = hand.CFrame * handC0
			local w = Instance.new("Weld")
			w.Name = "TorchWeld"
			w.Part0 = hand
			w.Part1 = p
			w.C0 = handC0
			w.Parent = p
			p.Parent = model
			return p
		end
		piece("Body", Vector3.new(1.3, 0.32, 0.32), CFrame.new(0, -0.35, 0), 0.95, Color3.fromRGB(32, 32, 34), Enum.Material.Metal)
		piece("Grip", Vector3.new(0.5, 0.36, 0.36), CFrame.new(0, -0.15, 0), 1.35, Color3.fromRGB(150, 30, 30), Enum.Material.Plastic)
		local lens = piece("Lens", Vector3.new(0.3, 0.46, 0.46), CFrame.new(0, -1.1, 0), 0.15, Color3.fromRGB(70, 70, 72), Enum.Material.Metal)
		local l = Instance.new("SpotLight")
		l.Name = "Torch"
		l.Face = Enum.NormalId.Front
		l.Range = TORCH_RANGE
		l.Angle = 72
		l.Brightness = TORCH_BRIGHTNESS
		l.Color = Color3.fromRGB(255, 244, 220)
		l.Shadows = true
		l.Enabled = false
		l.Parent = emit
		-- A little spill so the ground right in front of you is not pitch black.
		local fill = Instance.new("PointLight")
		fill.Name = "TorchFill"
		fill.Range = 12
		fill.Brightness = 0.8
		fill.Color = Color3.fromRGB(255, 236, 205)
		fill.Shadows = false
		fill.Enabled = false
		fill.Parent = emit
		lens:SetAttribute("OffColor", lens.Color)
		model.Parent = char
	end
	local emit = model:FindFirstChild("Emitter")
	return emit and emit:FindFirstChild("Torch") :: SpotLight?
end

local function setTorch(player: Player, on: boolean)
	if on and (battery[player] or 0) <= 0 then
		on = false
	end
	torchOn[player] = on or nil
	local l = torchLight(player)
	if l then
		l.Enabled = on
		-- Torch parts: on the steady emitter while lit, in the hand while off.
		local model = l.Parent and l.Parent.Parent
		local char = player.Character
		local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))
		if model and hand then
			for _, pc in model:GetChildren() do
				local w = pc:FindFirstChild("TorchWeld") :: Weld?
				if w then
					w.Part0 = if on then l.Parent :: BasePart else hand :: BasePart
					w.C0 = pc:GetAttribute(if on then "AimC0" else "HandC0")
				end
			end
		end
		local fill = l.Parent and l.Parent:FindFirstChild("TorchFill") :: Light?
		if fill then
			fill.Enabled = on
		end
		local lens = l.Parent and l.Parent.Parent and l.Parent.Parent:FindFirstChild("Lens") :: BasePart?
		if lens then
			lens.Color = if on then Color3.fromRGB(255, 246, 225) else lens:GetAttribute("OffColor") or lens.Color
			lens.Material = if on then Enum.Material.Neon else Enum.Material.Metal
		end
	end
	player:SetAttribute("GM_Torch", on)
end

function Actions.Torch(player: Player)
	if not isCrew(player) or isDown(player) then
		return rejected("Torch", "not now")
	end
	if not torchOn[player] and (battery[player] or 0) <= 0 then
		FxEvent:FireClient(player, { Kind = "TorchEmpty" })
		return rejected("Torch", "battery empty")
	end
	setTorch(player, not torchOn[player])
	fx("TorchClick", { Who = player.UserId })
	return true
end

-- Is `part` inside anyone's torch beam?
local function inTorchlight(part: BasePart): boolean
	for p in torchOn do
		local head = p.Character and p.Character:FindFirstChild("Head")
		if head then
			local to = part.Position - head.Position
			local dist = to.Magnitude
			if dist < TORCH_RANGE and dist > 0 and to.Unit:Dot(head.CFrame.LookVector) > TORCH_CONE then
				return true
			end
		end
	end
	return false
end

---------------------------------------------------------------- fear, freezing, blackout
local lampPositions = {}
local gardenLights = {} -- working garden lights along the front paths (small pools of light)
for i = 1, #dayCfg.Stops do
	table.insert(lampPositions, Layout.LampPos(i))
	for _, gl in Layout.PathLights(i) do
		if not gl.Broken then
			table.insert(gardenLights, gl.Pos)
		end
	end
end
local GARDEN_LIGHT_RADIUS = 8

local function setFear(player: Player, value: number)
	player:SetAttribute("GM_Fear", math.clamp(math.floor(value * 10 + 0.5) / 10, 0, 100))
end

function standUp(player: Player)
	player:SetAttribute("GM_Down", false)
	if player.Character then
		player.Character:SetAttribute("GM_Lying", nil)
	end
	local root, hum = rootOf(player)
	if hum then
		hum.WalkSpeed = NORMAL_WALKSPEED
		hum.JumpHeight = hum:GetAttribute("GM_Jump") or 7.2
		hum.JumpPower = hum:GetAttribute("GM_JumpPower") or 50
	end
	local pp = root and root:FindFirstChild("HelpUpPrompt")
	if pp then
		pp:Destroy()
	end
end

local endChase -- defined with the chase

-- Nobody is left standing: the day ends at this stop (a warning). Whatever was decided
-- counts, the rest is missed. Everyone wakes up in the locked depot next to the truck
-- and clocks out from there. On the third warning the run ends right here.
local function dayOver()
	if not state or state.Phase ~= "AtStop" then
		return
	end
	leaving = nil
	for _, p in crew do
		endChase(p, "over")
		dropCarried(p)
		setTorch(p, false)
	end
	local over = addStrike(string.format("Caught on the route, day %d", state.Day))
	fx("Blackout", { Wake = not over })
	if over then
		local ok, result = state:EndEarly()
		if ok then
			settleExtras(result)
			wallet += result.Pay.Total
			result.Wallet = wallet
			runLog[state.Day] = { Secured = result.Secured, Anomalies = result.Anomalies, Pay = result.Pay.Total, Report = result }
		end
		task.delay(1.5, terminateNow)
		return
	end
	-- TourState: the route is over; clocking out settles it with the rest "Missed".
	state.EndedEarly = true
	state.Phase = "Return"
	state.Target = nil
	busy = true
	refreshPrompts()
	broadcast()
	local myRun = runId
	task.delay(1.4, function()
		if runId ~= myRun or not state then
			return
		end
		truck:Reset()
		truck:SetEngine(false)
		truck:PivotTo(truckRestCF())
		onArriveDepot()
		for k, p in crew do
			standUp(p)
			setWalkSpeed(p, NORMAL_WALKSPEED)
			setFear(p, WAKE_FEAR)
			placeAt(p, exitCFrame(k))
		end
		busy = false
		refreshPrompts()
		broadcast()
		fx("WakeDepot", {})
	end)
end

function Actions.Revive(helper: Player, target: Player)
	if not isCrew(helper) or not isCrew(target) or helper == target then
		return rejected("Revive", "not possible")
	end
	if isDown(helper) or not isDown(target) then
		return rejected("Revive", "nobody to help")
	end
	local troot = rootOf(target)
	if not troot or not near(helper, troot, 12) then
		return rejected("Revive", "too far")
	end
	standUp(target)
	setFear(target, REVIVED_FEAR)
	fx("Revived", { Who = target.UserId, Name = target.DisplayName, By = helper.DisplayName })
	refreshPrompts()
	broadcast()
	return true
end

-- Caught: down where it got you. A partner can revive you (hold E); if nobody is left
-- standing, or nobody comes within REVIVE_WINDOW seconds, the day is over.
local function goDown(player: Player)
	if isDown(player) or not state or state.Phase ~= "AtStop" then
		return
	end
	dropCarried(player)
	setTorch(player, false)
	player:SetAttribute("GM_Down", true)
	if player.Character then
		player.Character:SetAttribute("GM_Lying", true) -- its own client lays the character down
	end
	local root, hum = rootOf(player)
	if hum then
		hum:SetAttribute("GM_Jump", hum.JumpHeight)
		hum:SetAttribute("GM_JumpPower", hum.JumpPower)
		hum.WalkSpeed = 0
		hum.JumpHeight = 0
		hum.JumpPower = 0
	end
	fx("Down", { Who = player.UserId, Name = player.DisplayName })
	local standing = 0
	for _, p in crew do
		if not isDown(p) then
			standing += 1
		end
	end
	local myRun = runId
	if standing == 0 then
		task.delay(2.5, function()
			if runId == myRun then
				dayOver()
			end
		end)
	else
		if root then
			local pp = Instance.new("ProximityPrompt")
			pp.Name = "HelpUpPrompt"
			pp.ActionText = "Revive"
			pp.ObjectText = player.DisplayName .. " is down"
			pp.HoldDuration = 1.5
			pp.MaxActivationDistance = 9
			pp.RequiresLineOfSight = false
			pp.Parent = root
			pp.Triggered:Connect(function(helper)
				Actions.Revive(helper, player)
			end)
		end
		task.delay(REVIVE_WINDOW, function()
			if runId == myRun and isDown(player) then
				dayOver()
			end
		end)
	end
	refreshPrompts()
	broadcast()
end

-- Something wrong nearby? (undecided anomalous pickups, yesterday's escaped forms)
local function nearAnomaly(pos: Vector3): boolean
	for stop, rec in finds do
		if rec.Entry.Anomaly and not state.Decisions[stop] and rec.Bag.Parent and (rec.Bag.Position - pos).Magnitude < 12 then
			return true
		end
	end
	for _, ex in extras do
		if ex.Rec.Entry.Anomaly and not ex.Decision and ex.Rec.Bag.Parent and (ex.Rec.Bag.Position - pos).Magnitude < 12 then
			return true
		end
	end
	if Ambient.NearWrong(pos) then
		return true
	end
	local esc = world.Runtime:FindFirstChild("Escaped")
	if esc then
		for _, m in esc:GetChildren() do
			if m:IsA("Model") and (m:GetPivot().Position - pos).Magnitude < 22 then
				return true
			end
		end
	end
	return false
end

---------------------------------------------------------------- breakdown: hunted or a blackout
-- Fear full at a stop. If a threat from home was not countered last night, its true form
-- appears CHASE_SPAWN studs behind you and walks you down (a little slower than you,
-- straight through fences and houses). Safe: in the cab, or CHASE_SAFE_LIT seconds
-- under a street lamp (it waits at the edge of the light). Otherwise a short blackout.
local chases = {} -- [player] = { Model, Off, Pos, Dir, Lit, T0, Run, Variant, Name }
local blackedOut = {} -- [player] = true while the screen is black

local function groundUnder(root: BasePart, hum: Humanoid): number
	return root.Position.Y - hum.HipHeight - root.Size.Y / 2
end

local function litByLamp(pos: Vector3): Vector3?
	for _, lp in lampPositions do
		if (Vector3.new(lp.X, pos.Y, lp.Z) - pos).Magnitude < LAMP_RADIUS then
			return lp
		end
	end
	return nil
end

endChase = function(player: Player, why: string)
	local ch = chases[player]
	if not ch then
		return
	end
	chases[player] = nil
	player:SetAttribute("GM_Chased", nil)
	local m = ch.Model
	if m.Parent and why ~= "caught" then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				TweenService:Create(d, TweenInfo.new(0.8), { Transparency = 1 }):Play()
			elseif d:IsA("Light") or d:IsA("ParticleEmitter") then
				d.Enabled = false
			end
		end
		Debris:AddItem(m, 1)
	end
	if why == "cab" or why == "light" or why == "tired" then
		setFear(player, math.min(player:GetAttribute("GM_Fear") or 0, CHASE_AFTER_FEAR))
		FxEvent:FireClient(player, { Kind = "ChaseEnd", Why = why, Name = ch.Name })
	end
end

local function startChase(player: Player, variant: string)
	local root, hum = rootOf(player)
	if not root or not hum then
		return
	end
	dropCarried(player)
	local f = world.Runtime:FindFirstChild("Chasers")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Chasers"
		f.Parent = world.Runtime
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local feet = Vector3.new(root.Position.X, groundUnder(root, hum), root.Position.Z)
	local pos = feet - look * CHASE_SPAWN
	local base = CFrame.lookAt(pos, pos + look)
	local m = FindModels.TrueForm(variant, base, f)
	m.Name = "Chaser_" .. player.UserId
	CollectionService:RemoveTag(m, "GM_Float") -- the client would pin it to its spawn spot
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local threat = HomeCatalog.Threats[variant]
	local name = if threat then threat.Name else FindModels.TrueFormName(variant)
	chases[player] = {
		Model = m,
		Off = base:ToObjectSpace(m:GetPivot()),
		Pos = pos,
		Dir = look,
		Lit = 0,
		T0 = os.clock(),
		Run = runId,
		Variant = variant,
		Name = name,
	}
	player:SetAttribute("GM_Chased", true)
	FxEvent:FireClient(player, { Kind = "ChaseStart", Name = name, Model = m })
	for _, other in crew do
		if other ~= player then
			FxEvent:FireClient(other, { Kind = "PartnerChased", Who = player.DisplayName, Name = name })
		end
	end
end

local function blackout(player: Player)
	blackedOut[player] = true
	dropCarried(player)
	setWalkSpeed(player, 0)
	FxEvent:FireClient(player, { Kind = "Breakdown", Seconds = BLACKOUT_SECONDS })
	for _, other in crew do
		if other ~= player then
			FxEvent:FireClient(other, { Kind = "PartnerBlackout", Who = player.DisplayName })
		end
	end
	local myRun = runId
	task.delay(BLACKOUT_SECONDS, function()
		blackedOut[player] = nil
		if runId == myRun and not isDown(player) then
			setWalkSpeed(player, NORMAL_WALKSPEED)
			setFear(player, BLACKOUT_AFTER_FEAR)
		end
	end)
end

local function breakdown(player: Player)
	if chases[player] or blackedOut[player] or isDown(player) or not state or state.Phase ~= "AtStop" then
		return
	end
	local haunts = hauntOn[state.Day]
	if haunts and #haunts > 0 then
		local k = crewIndex(player) or 1
		startChase(player, haunts[(k - 1) % #haunts + 1])
	else
		blackout(player)
	end
end

local function caught(player: Player)
	local ch = chases[player]
	endChase(player, "caught")
	FxEvent:FireClient(player, { Kind = "Caught", Name = ch and ch.Name or "?", Model = ch and ch.Model })
	for _, other in crew do
		if other ~= player then
			FxEvent:FireClient(other, { Kind = "PartnerCaught", Who = player.DisplayName, Name = ch and ch.Name or "it" })
		end
	end
	if ch then
		Debris:AddItem(ch.Model, 1.8)
	end
	goDown(player)
end

-- Every frame: move each hunter toward its target.
RunService.Heartbeat:Connect(function(dt)
	if next(chases) == nil then
		return
	end
	for p, ch in chases do
		local root, hum = rootOf(p)
		if not root or not hum or not state or state.Phase ~= "AtStop" or ch.Run ~= runId or not ch.Model.Parent then
			endChase(p, "gone")
			continue
		end
		if hum.SeatPart then
			endChase(p, "cab")
			continue
		end
		if os.clock() - ch.T0 > CHASE_MAX then
			endChase(p, "tired")
			continue
		end
		local pos = root.Position
		local groundY = groundUnder(root, hum)
		local lamp = litByLamp(pos)
		local target = Vector3.new(pos.X, groundY, pos.Z)
		if lamp then
			ch.Lit += dt
			if ch.Lit >= CHASE_SAFE_LIT then
				endChase(p, "light")
				continue
			end
			-- It will not step into the light: it waits at the edge, on its own side.
			local away = Vector3.new(ch.Pos.X - lamp.X, 0, ch.Pos.Z - lamp.Z)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			target = Vector3.new(lamp.X, groundY, lamp.Z) + away * (LAMP_RADIUS + 3)
		else
			ch.Lit = 0
		end
		local flat = Vector3.new(target.X - ch.Pos.X, 0, target.Z - ch.Pos.Z)
		local dir = if flat.Magnitude > 0.05 then flat.Unit else ch.Dir
		ch.Dir = dir
		local step = math.min(flat.Magnitude, CHASE_SPEED * dt)
		ch.Pos = Vector3.new(ch.Pos.X, groundY, ch.Pos.Z) + dir * step
		local toPlayer = Vector3.new(pos.X - ch.Pos.X, 0, pos.Z - ch.Pos.Z)
		local face = if toPlayer.Magnitude > 0.05 then toPlayer.Unit else dir
		ch.Model:PivotTo(CFrame.lookAt(ch.Pos, ch.Pos + face) * ch.Off)
		if not lamp and toPlayer.Magnitude < CHASE_CATCH then
			caught(p)
		end
	end
end)

local function fearTick(dt: number)
	if not state then
		return
	end
	local truckPos = truck:GetPivot().Position
	for _, p in crew do
		local root, hum = rootOf(p)
		-- Torch battery
		if torchOn[p] then
			battery[p] = math.max(0, (battery[p] or 0) - BATTERY_DRAIN * dt)
			if battery[p] <= 0 then
				setTorch(p, false)
				FxEvent:FireClient(p, { Kind = "TorchEmpty" })
			end
		end
		p:SetAttribute("GM_Battery", math.floor(battery[p] or 0))
		local fear = p:GetAttribute("GM_Fear") or 0
		if root and hum and not isDown(p) and not chases[p] and not blackedOut[p] then
			local seated = hum.SeatPart ~= nil
			if state.Phase ~= "AtStop" and state.Phase ~= "Driving" then
				fear -= FEAR_SAFE * dt
			elseif seated then
				fear -= FEAR_CAB * dt
			elseif state.Phase == "AtStop" then
				local pos = root.Position
				local lit = false
				for _, lp in lampPositions do
					if (Vector3.new(lp.X, pos.Y, lp.Z) - pos).Magnitude < LAMP_RADIUS then
						lit = true
						break
					end
				end
				if not lit then
					for _, gp in gardenLights do
						if (Vector3.new(gp.X, pos.Y, gp.Z) - pos).Magnitude < GARDEN_LIGHT_RADIUS then
							lit = true
							break
						end
					end
				end
				local rate = FEAR_BASE
				if not lit then
					rate *= if torchOn[p] then FEAR_DARK_LIT else FEAR_DARK
				elseif torchOn[p] then
					rate *= FEAR_TORCH
				end
				if (truckPos - pos).Magnitude < 16 then
					rate *= FEAR_NEAR_TRUCK
				end
				if nearAnomaly(pos) then
					rate += FEAR_ANOMALY
				end
				if #crew > 1 then
					for _, other in crew do
						local oroot = other ~= p and rootOf(other)
						if oroot and (oroot.Position - pos).Magnitude > 45 then
							rate += FEAR_ALONE
						end
					end
				end
				fear += rate * dt * (shakenFor[state.Day] or 1)
			end
			fear = math.clamp(fear, 0, 100)
			setFear(p, fear)
			if fear >= 100 then
				breakdown(p)
			end
		end
	end
end

---------------------------------------------------------------- runner bags
-- A bag on legs scuttles to the waypoint farthest from whoever comes close, unless it is
-- caught in a torch beam (then it freezes and can be grabbed). It tires after a few runs.
local function runnerTick()
	if not state or state.Phase ~= "AtStop" or busy then
		return
	end
	for _, ex in extras do
		local rec = ex.Rec
		if rec.Entry.Variant == "runner" and extraOpen(ex) and not ex.Moving and ex.Escapes < RUNNER_MAX_ESCAPES and rec.Bag.Parent then
			local bagPos = rec.Bag.Position
			local closest, cdist = nil, math.huge
			for _, p in crew do
				local root = rootOf(p)
				if root and not isDown(p) then
					local d = (root.Position - bagPos).Magnitude
					if d < cdist then
						closest, cdist = root, d
					end
				end
			end
			if closest and cdist < RUNNER_TRIGGER and not inTorchlight(rec.Bag) then
				local best, bestD = nil, -1
				for _, wp in ex.Points do
					local d = (wp.Position - closest.Position).Magnitude
					if d > bestD and (wp.Position - bagPos).Magnitude > 2 then
						best, bestD = wp, d
					end
				end
				if best then
					ex.Moving = true
					ex.Escapes += 1
					rec.Prompt.Enabled = false
					fx("Scuttle", { Part = rec.Bag })
					local from = rec.Model:GetPivot()
					local toBase = best * CFrame.new(0, 0.9, 0)
					local to = toBase * CFrame.new(0, 1.35, 0)
					task.spawn(function()
						local steps = 24
						for k = 1, steps do
							if not rec.Model.Parent or ex.Picked then
								break
							end
							local a = k / steps
							rec.Model:PivotTo(from:Lerp(to, a) * CFrame.new(0, math.abs(math.sin(a * math.pi * 5)) * 0.35, 0))
							task.wait(0.04)
						end
						if rec.Model.Parent and not ex.Picked then
							rec.Model:PivotTo(to)
							rec.BagBase = toBase
						end
						ex.Moving = false
						refreshPrompts()
					end)
				end
			end
		end
	end
end

-- A bag at another house (collected on foot) starts acting up once someone of the crew
-- comes close: its beeping, static or knocking begins as at the truck's own stop.
local WAKE_RADIUS = 30
local function wakeNearbyFinds()
	if not state or state.Phase ~= "AtStop" then
		return
	end
	for stop, rec in finds do
		if rec.Bag:GetAttribute("Active") == false and not state.Decisions[stop] and rec.Bag.Parent then
			for _, p in crew do
				local root = rootOf(p)
				if root and (root.Position - rec.Bag.Position).Magnitude < WAKE_RADIUS then
					rec.Bag:SetAttribute("Active", true)
					break
				end
			end
		end
	end
	for _, ex in extras do
		local bag = ex.Rec.Bag
		if bag:GetAttribute("Active") == false and not ex.Decision and bag.Parent then
			for _, p in crew do
				local root = rootOf(p)
				if root and (root.Position - bag.Position).Magnitude < WAKE_RADIUS then
					bag:SetAttribute("Active", true)
					break
				end
			end
		end
	end
end

-- Sky: dusk while the crew is at the depot before the shift, then night falls slowly
-- once the truck leaves (and stays until the next shift starts).
local SKY_NIGHTFALL = 50 -- seconds from dusk to full night after departure
local skyTarget = -1
local skyValue = Instance.new("NumberValue")
skyValue.Changed:Connect(function(a)
	WorldBuilder.SetSky(a)
end)
local skyTween: Tween? = nil
local function skyTo(target: number, seconds: number)
	skyTarget = target
	if skyTween then
		skyTween:Cancel()
		skyTween = nil
	end
	if seconds <= 0 then
		skyValue.Value = target
		WorldBuilder.SetSky(target)
	else
		skyTween = TweenService:Create(skyValue, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = target })
		skyTween:Play()
	end
end
local function skyTick()
	if not state then
		return
	end
	local beforeShift = state.Phase == "Intro" or state.Phase == "Depot"
	local want = if beforeShift then 0 else 1
	if want ~= skyTarget then
		skyTo(want, if beforeShift then 0 else SKY_NIGHTFALL)
	end
end

local tickAcc = 0
RunService.Heartbeat:Connect(function(dt)
	tickAcc += dt
	if tickAcc >= 0.2 then
		local step = tickAcc
		tickAcc = 0
		fearTick(step)
		leavingTick()
		runnerTick()
		wakeNearbyFinds()
		skyTick()
		local torches = {}
		for p in torchOn do
			local head = p.Character and p.Character:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				table.insert(torches, { Pos = head.Position, Dir = head.CFrame.LookVector })
			end
		end
		local phase = state and state.Phase
		Ambient.Tick(step, {
			Outdoor = phase == "Driving" or phase == "AtStop" or phase == "Return",
			Day = state and state.Day or currentDay,
			Torches = torches,
		})
	end
end)

local function placeAtStart(player: Player)
	local k = crewIndex(player)
	placeAt(player, Layout.PlayerStarts[k or 1] or Layout.PlayerStart)
end

local function newRun()
	runId += 1
	local myRun = runId
	busy = false
	leaving = nil
	for p in chases do
		endChase(p, "reset")
	end
	table.clear(blackedOut)
	for p, c in carrying do
		if c.Conn then
			c.Conn:Disconnect()
		end
		setCarryPose(p, false)
	end
	table.clear(carrying)
	table.clear(extras)
	truck:Reset()
	for _, rec in finds do
		rec.Folder:Destroy()
	end
	table.clear(finds)
	world.Runtime:ClearAllChildren()

	state = TourState.new(dayCfg, FindCatalog, currentDay)
	home.Ending = false
	HomeNight.Reset(true)
	unloadedToday = { Bags = 0, Kinds = {} }
	showHeap()
	DepotPresenter.Reset()
	-- Morning: last night's true forms are still behind the glass.
	if nightReveal[currentDay - 1] then
		DepotPresenter.ShowQuarantine(nightReveal[currentDay - 1], true)
	end
	HouseScenes.ApplyDay(world.Street, dayCfg)
	truck:PivotTo(truckRestCF())
	truck:SetEngine(false)
	if repairDue > 0 then
		spawnBreakout() -- still torn open from last night
	end
	for i, stopCfg in dayCfg.Stops do
		local rec = FindModels.Spawn(i, stopCfg, FindCatalog[stopCfg.Find], Layout.FindBase(i), Layout.LampPos(i), world.Runtime)
		rec.Prompt.Triggered:Connect(function(p)
			Actions.PickUp(p, i)
		end)
		finds[i] = rec
		CollectionService:AddTag(rec.Model, "GM_Scannable") -- outlined while a scanner is out
	end
	-- Extra pickups on foot for this day.
	for k, exCfg in dayCfg.Extras or {} do
		local entry = FindCatalog[exCfg.Find]
		local rec = FindModels.Spawn("X" .. k, exCfg, entry, Layout.ExtraBase(exCfg.House, exCfg.Spot), Layout.ExtraLamp(exCfg.House, exCfg.Spot), world.Runtime)
		if entry.Variant == "runner" and rec.Shadow then
			rec.Shadow:Destroy()
			rec.Shadow = nil
		end
		rec.Prompt.ObjectText = (if exCfg.Stuck then "Jammed bin lid" elseif exCfg.Fragile then "Soggy bag — don't jump" else "Extra pickup")
		CollectionService:AddTag(rec.Model, "GM_Scannable")
		rec.Prompt.Triggered:Connect(function(p)
			Actions.PickUpExtra(p, k)
		end)
		extras[k] = {
			Rec = rec,
			Cfg = exCfg,
			Number = if string.match(exCfg.Spot, "^tower") then "Hollow Towers" elseif dayCfg.Stops[exCfg.House] then dayCfg.Stops[exCfg.House].Number else "?",
			Points = Layout.ExtraWaypoints(exCfg.House, exCfg.Spot),
			Escapes = 0,
		}
	end
	spawnEscaped(escapedOn[currentDay - 1])
	for _, p in Players:GetPlayers() do
		placeAtStart(p)
		if isDown(p) then
			standUp(p)
		end
		setWalkSpeed(p, NORMAL_WALKSPEED)
		setFear(p, 0)
		setTorch(p, false)
		syncTools(p)
	end
	refreshPrompts()
	broadcast()
	task.delay(INTRO_SECONDS, function()
		if runId == myRun and state and state:FinishIntro() then
			refreshPrompts()
			broadcast()
		end
	end)
end

-- Begin `dayNumber` from the current wallet/scanners; batteries refill.
local function startDay(dayNumber: number)
	currentDay = dayNumber
	dayCfg = DayConfig.Days[dayNumber]
	DepotPresenter.SetDay(dayCfg)
	load.Stuck = 0 -- whatever was stuck in the compactor broke out overnight
	dayStart = {
		Wallet = wallet,
		Owned = table.clone(owned),
		Belt = beltOwned,
		Heap = table.clone(heap),
		Load = { Bags = load.Bags, Kinds = table.clone(load.Kinds), Stuck = 0 },
		Strikes = table.clone(strikes),
	}
	-- Every battery is full again in the morning (each player's own scanners and torch).
	for _, p in Players:GetPlayers() do
		local mine = playerCells(p)
		table.clear(mine)
		for id in owned do
			mine[id] = ScannerCatalog.ChargesPerDay
		end
		fillLoadout(p)
		battery[p] = 100
	end
	repairDue = repairCost(escapedOn[dayNumber - 1])
	newRun()
end

function Actions.Replay(player: Player)
	if not isCrew(player) then
		return rejected("Replay", "not in the crew")
	end
	if state.Phase ~= "Complete" then
		return rejected("Replay", "phase")
	end
	if gameOver then
		return rejected("Replay", "terminated")
	end
	-- Same day again, as it began: money, scanners and warnings from that morning.
	wallet = dayStart.Wallet
	strikes = table.clone(dayStart.Strikes or {})
	owned = table.clone(dayStart.Owned)
	beltOwned = dayStart.Belt == true
	-- The heap and the load go back to how they were that morning.
	heap = table.clone(dayStart.Heap)
	local l = dayStart.Load or { Bags = 0, Kinds = {}, Stuck = 0 }
	load = { Bags = l.Bags, Kinds = table.clone(l.Kinds), Stuck = 0 }
	startDay(currentDay)
	return true
end

function Actions.Continue(player: Player)
	if not isCrew(player) then
		return rejected("Continue", "not in the crew")
	end
	if state.Phase ~= "Complete" then
		return rejected("Continue", "phase")
	end
	if not DayConfig.Days[currentDay + 1] or gameOver then
		return rejected("Continue", "no next day")
	end
	startDay(currentDay + 1)
	return true
end

function Actions.NewGame(player: Player)
	if not isCrew(player) then
		return rejected("NewGame", "not in the crew")
	end
	if state.Phase ~= "Complete" then
		return rejected("NewGame", "phase")
	end
	wallet = 0
	owned = {}
	beltOwned = false
	table.clear(loadout)
	table.clear(runLog)
	table.clear(nightReveal)
	table.clear(escapedOn)
	table.clear(shakenFor)
	table.clear(hauntOn)
	strikes = {}
	gameOver = nil
	heap = { Stage = 0, Bags = 0 }
	load = { Bags = 0, Kinds = {}, Stuck = 0 }
	startDay(1)
	return true
end

---------------------------------------------------------------- wiring
world.CabPrompt.Triggered:Connect(function(p)
	Actions.Depart(p)
end)
world.HopperPrompt.Triggered:Connect(function(p)
	Actions.Decide(p, "Compact")
end)
for _, pp in world.LockerPrompts do
	pp.Triggered:Connect(function(p)
		Actions.Decide(p, "Quarantine")
	end)
end
world.ClockPrompt.Triggered:Connect(function(p)
	Actions.ClockOut(p)
end)
world.ShopPrompt.Triggered:Connect(function(p)
	Actions.OpenShop(p)
end)
if world.EquipLockerPrompt then
	world.EquipLockerPrompt.Triggered:Connect(function(p)
		Actions.OpenLocker(p)
	end)
end
unloadPrompt.Triggered:Connect(function(p)
	Actions.Unload(p)
end)
repairPrompt.Triggered:Connect(function(p)
	Actions.Repair(p)
end)

---------------------------------------------------------------- incident database (PCs)
-- The computers in the depot and at home show everything this run: every pickup and
-- what became of it, each shift's numbers, and a file per anomaly kind that unlocks
-- once one was contained. Run memory only (no DataStore yet).
local function dbRows(rows)
	local out = {}
	for _, r in rows do
		local threat = r.Variant and HomeCatalog.Threats[r.Variant]
		table.insert(out, {
			Address = r.Address,
			Label = r.Label,
			Anomaly = r.Anomaly == true,
			Decision = r.Decision,
			Verdict = r.Verdict,
			Variant = r.Variant,
			Name = if r.Anomaly and threat then threat.Name else nil,
			Extra = r.Extra == true,
		})
	end
	return out
end

local function dbDay(result)
	return {
		Day = result.Day,
		Street = result.Street,
		Live = false,
		Rows = dbRows(result.Rows),
		Secured = result.Secured,
		Anomalies = result.Anomalies,
		FalseAlarms = result.FalseAlarms,
		Compacted = result.Compacted,
		Missed = result.Missed or 0,
		Escaped = result.Escaped or 0,
		Pay = result.Pay and result.Pay.Total or 0,
		Bags = result.Unloaded and result.Unloaded.Bags or 0,
		EndedEarly = result.EndedEarly == true,
		Home = if result.Home then { Threats = result.Home.Threats, Countered = result.Home.Countered, Spent = result.Home.Spent } else nil,
	}
end

-- Today's shift so far: only what has been decided yet.
local function dbToday()
	local rows = {}
	local secured, anomalies, falseAlarms, compacted = 0, 0, 0, 0
	local function add(address, entry, decision, extra)
		local verdict
		if entry.Anomaly then
			anomalies += 1
			if decision == "Quarantine" then
				verdict, secured = "Secured", secured + 1
			else
				verdict, compacted = "Anomaly compacted", compacted + 1
			end
		elseif decision == "Quarantine" then
			verdict, falseAlarms = "False alarm", falseAlarms + 1
		else
			verdict = "Correct"
		end
		table.insert(rows, { Address = address, Label = entry.Label, Anomaly = entry.Anomaly, Variant = entry.Variant, Decision = decision, Verdict = verdict, Extra = extra })
	end
	for i, stop in dayCfg.Stops do
		local d = state.Decisions[i]
		if d then
			add(DayConfig.Address(stop, dayCfg.Street), FindCatalog[stop.Find], d, false)
		end
	end
	for _, ex in extras do
		if ex.Decision then
			add(extraAddress(ex), ex.Rec.Entry, ex.Decision, true)
		end
	end
	return {
		Day = state.Day,
		Street = dayCfg.Street,
		Live = true,
		Rows = dbRows(rows),
		Secured = secured,
		Anomalies = anomalies,
		FalseAlarms = falseAlarms,
		Compacted = compacted,
		Missed = 0,
		Escaped = 0,
		Pay = 0,
		Bags = unloadedToday.Bags,
		EndedEarly = false,
	}
end

local function databaseData()
	local days = {}
	local finished = state.Phase == "Night" or state.Phase == "Home" or state.Phase == "Complete"
	for d = 1, state.Day do
		local log = runLog[d]
		if d == state.Day and not finished then
			table.insert(days, dbToday())
		elseif log and log.Report then
			table.insert(days, dbDay(log.Report))
		end
	end
	local seen, contained = {}, {}
	for _, day in days do
		for _, r in day.Rows do
			if r.Anomaly and r.Variant then
				seen[r.Variant] = (seen[r.Variant] or 0) + 1
				if r.Decision == "Quarantine" then
					contained[r.Variant] = (contained[r.Variant] or 0) + 1
				end
			end
		end
	end
	local files = {}
	for _, v in HomeCatalog.Order do
		local t = HomeCatalog.Threats[v]
		local entry
		for _, e in FindCatalog do
			if e.Variant == v then
				entry = e
				break
			end
		end
		table.insert(files, {
			Variant = v,
			Name = t.Name,
			Label = entry and entry.Label or "?",
			Kind = entry and entry.Kind or "?",
			Sign = t.Sign,
			Cure = t.Cure,
			Price = t.Price,
			Seen = seen[v] or 0,
			Contained = contained[v] or 0,
		})
	end
	return {
		Day = state.Day,
		Phase = state.Phase,
		Days = days,
		Files = files,
		Heap = heap.Bags,
		Wallet = wallet,
		Repair = repairDue,
		Strikes = strikes,
		StrikesMax = STRIKES_MAX,
		GameOver = gameOver,
	}
end

local function openDatabase(player: Player, screen: BasePart?)
	if not state then
		return
	end
	FxEvent:FireClient(player, { Kind = "Database", Data = databaseData(), Part = screen })
end
for _, pc in CollectionService:GetTagged("GM_Computer") do
	if pc:IsDescendantOf(world.Folder) then
		local pp = pc:FindFirstChild("DatabasePrompt", true)
		if pp and pp:IsA("ProximityPrompt") then
			pp.Triggered:Connect(function(player)
				openDatabase(player, pp.Parent :: BasePart)
			end)
		end
	end
end

RequestEvent.OnServerEvent:Connect(function(player, what, arg)
	if not state then
		return
	end
	if what == "Sync" then
		StateEvent:FireClient(player, snapshot())
	elseif what == "Replay" then
		Actions.Replay(player)
	elseif what == "Continue" then
		Actions.Continue(player)
	elseif what == "NewGame" then
		Actions.NewGame(player)
	elseif what == "Buy" then
		Actions.Buy(player, arg)
	elseif what == "Scan" then
		-- arg: the scanner id, or { Id = scanner id, Bag = the outlined bag model }
		if typeof(arg) == "table" then
			Actions.Scan(player, arg.Id, arg.Bag)
		else
			Actions.Scan(player, arg)
		end
	elseif what == "Torch" then
		Actions.Torch(player)
	elseif what == "Loadout" then
		Actions.SetLoadout(player, arg)
	elseif what == "Sleep" then
		Actions.Sleep(player)
	elseif what == "Database" then
		openDatabase(player, nil)
	end
end)

local homeActions = table.clone(HomeCatalog.Order)
for _, id in HomeCatalog.DecoyOrder do
	table.insert(homeActions, id)
end
for _, variant in homeActions do
	local pp = HomeNight.Prompt(variant)
	if pp then
		pp.Triggered:Connect(function(p)
			Actions.Counter(p, variant)
		end)
	end
end
do
	local sleep = HomeNight.SleepPrompt()
	if sleep then
		sleep.Triggered:Connect(function(p)
			Actions.Sleep(p)
		end)
	end
end

-- Where a (re)spawning player belongs right now.
local function placeForPhase(player: Player)
	if not state then
		return
	end
	local k = crewIndex(player)
	if state.Phase == "Home" then
		placeAt(player, Layout.HomeStarts[k or 1] or Layout.HomeStarts[1])
	elseif state.Phase == "Intro" or state.Phase == "Depot" or state.Phase == "Complete" or state.Phase == "Return" or state.Phase == "Night" or not k then
		placeAtStart(player)
	elseif state.Phase == "Driving" then
		-- Back into the moving cab.
		local _, hum = rootOf(player)
		truck:Board(hum, k)
	else
		placeAt(player, exitCFrame(k))
	end
end

local function onCharacter(player: Player, char: Model)
	char:WaitForChild("HumanoidRootPart", 5)
	char:WaitForChild("Head", 5)
	setTorch(player, torchOn[player] == true)
	if not state then
		return
	end
	if isDown(player) then
		-- Respawning shakes off the freeze, but not the fear.
		standUp(player)
		setFear(player, 80)
	end
	placeForPhase(player)
	syncTools(player)
end

local runStarted = false

local function joinCrew(player: Player)
	if crewIndex(player) or #crew >= Layout.MaxCrew then
		return
	end
	table.insert(crew, player)
	battery[player] = battery[player] or 100
	local mine = playerCells(player)
	for id in owned do
		if mine[id] == nil then
			mine[id] = ScannerCatalog.ChargesPerDay
		end
	end
	fillLoadout(player)
	if state then
		task.spawn(function()
			if not player.Character then
				player.CharacterAdded:Wait()
			end
			player.Character:WaitForChild("HumanoidRootPart", 5)
			task.wait(0.3)
			placeForPhase(player)
			syncTools(player)
			broadcast()
		end)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	player.CharacterRemoving:Connect(function(char)
		if carrying[player] then
			dropCarried(player)
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			truck:Forget(hum)
		end
	end)
	joinCrew(player)
	if not runStarted and crewIndex(player) then
		runStarted = true
		task.spawn(function()
			if not player.Character then
				player.CharacterAdded:Wait()
			end
			player.Character:WaitForChild("HumanoidRootPart", 5)
			task.wait(0.5)
			startDay(1)
		end)
	elseif state then
		task.defer(function()
			StateEvent:FireClient(player, snapshot())
		end)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do
	onPlayerAdded(p)
end
Players.PlayerRemoving:Connect(function(player)
	local k = crewIndex(player)
	if not k then
		return
	end
	if carrying[player] then
		dropCarried(player)
	end
	torchOn[player] = nil
	battery[player] = nil
	cells[player] = nil
	loadout[player] = nil
	local _, hum = rootOf(player)
	if hum then
		truck:Forget(hum)
	end
	table.remove(crew, k)
	-- A waiting player takes the free spot.
	for _, p in Players:GetPlayers() do
		if p ~= player and not crewIndex(p) then
			joinCrew(p)
		end
	end
	if #crew > 0 and state and state.Phase == "AtStop" then
		-- Whoever is left is frozen: nobody can help any more.
		local standing = 0
		for _, p in crew do
			if not isDown(p) then
				standing += 1
			end
		end
		if standing == 0 then
			dayOver()
		end
	end
	if #crew == 0 then
		-- Nobody left to play: forget the run.
		state = nil
		runStarted = false
		runId += 1
		wallet = 0
		owned = {}
		beltOwned = false
		table.clear(runLog)
		table.clear(nightReveal)
		table.clear(escapedOn)
		table.clear(shakenFor)
		table.clear(hauntOn)
		strikes = {}
		gameOver = nil
		leaving = nil
		return
	end
	broadcast()
end)

---------------------------------------------------------------- Studio test hook
if IS_STUDIO then
	local hook = ServerStorage:FindFirstChild("GMDebug") or Instance.new("BindableFunction")
	hook.Name = "GMDebug"
	hook.Parent = ServerStorage
	local actorIndex = 1 -- which crew member `goto` / `act` use ("as" switches)
	local function actor(): Player?
		return crew[actorIndex] or crew[1]
	end
	local function moveActor(cf: CFrame)
		local p = actor()
		local char = p and p.Character
		if char then
			char:PivotTo(cf)
		end
	end
	hook.OnInvoke = function(cmd: string, ...)
		local args = { ... }
		if cmd == "state" then
			local s = snapshot()
			s.Busy = busy
			s.Corruptions = state.Corruptions
			s.Quarantine = state.Quarantine
			s.Decisions = state.Decisions
			return HttpService:JSONEncode(s)
		elseif cmd == "as" then
			actorIndex = tonumber(args[1]) or 1
			local p = actor()
			return p and p.Name
		elseif cmd == "crew" then
			local out = {}
			for k, p in crew do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				local pos = root and (root.Position - Layout.Origin) or Vector3.zero
				table.insert(out, string.format("%d:%s pos(%.0f,%.0f,%.0f) seat=%s ws=%s", k, p.Name, pos.X, pos.Y, pos.Z, hum and hum.SeatPart and hum.SeatPart.Name or "-", hum and hum.WalkSpeed or "?"))
			end
			return table.concat(out, " | ")
		elseif cmd == "goto" then
			local where = args[1]
			local t = truck:GetPivot()
			if where == "cab" then
				moveActor(t * Layout.TruckCabSide)
			elseif where == "rear" then
				moveActor(t * Layout.TruckRear)
			elseif where == "lockerR" then
				moveActor(t * CFrame.new(6.5, 3, 5.5))
			elseif where == "find" then
				local rec = finds[state.StopIndex]
				if rec then
					-- Stand on the street side of the pickup.
					moveActor(CFrame.new(rec.BagBase.Position + rec.BagBase.LookVector * 3 + Vector3.new(0, 3, 0)))
				end
			elseif where == "house" then
				-- On the sidewalk opposite the window of house args[2], looking in.
				local i = tonumber(args[2]) or state.StopIndex
				local h = Layout.HouseCF(i)
				local eye = (h * CFrame.new(-2.5, 3, -21)).Position
				moveActor(CFrame.lookAt(eye, (h * CFrame.new(-2.5, 3, 0)).Position))
			elseif where == "extra" then
				local ex = extras[tonumber(args[2]) or 1]
				if ex then
					local pos = ex.Rec.Bag.Position
					moveActor(CFrame.new(pos + (ex.Rec.BagBase.LookVector * 3) + Vector3.new(0, 2, 0)))
				end
			elseif where == "clock" then
				moveActor(CFrame.new(Layout.TimeClock + Vector3.new(-3, 0, 0)))
			elseif where == "window" then
				moveActor(CFrame.lookAt(Layout.P(25, 3, -10), Layout.WindowLook))
			elseif where == "shop" then
				moveActor(Layout.ShopSpot)
			elseif where == "far" then
				moveActor(CFrame.new(Layout.P(-30, 3, -30)))
			elseif where == "station" then
				-- In front of a home station (`goto station cold`).
				local st = HomeNight.Station(args[2] or "")
				if st then
					local stand = st:GetAttribute("Stand") or Vector3.zero
					moveActor(CFrame.lookAt(Layout.Home * stand, st.Position))
				end
			end
			return true
		elseif cmd == "act" then
			local name = args[1]
			local p = actor()
			if name == "Depart" then
				return Actions.Depart(p)
			elseif name == "PickUp" then
				return Actions.PickUp(p, args[2] or state.StopIndex)
			elseif name == "PickUpExtra" then
				return Actions.PickUpExtra(p, args[2])
			elseif name == "Torch" then
				return Actions.Torch(p)
			elseif name == "Repair" then
				return Actions.Repair(p)
			elseif name == "Revive" then
				return Actions.Revive(p, crew[tonumber(args[2]) or 2])
			elseif name == "Compact" or name == "Quarantine" then
				return Actions.Decide(p, name)
			elseif name == "ClockOut" then
				return Actions.ClockOut(p)
			elseif name == "Unload" then
				return Actions.Unload(p)
			elseif name == "Counter" then
				return Actions.Counter(p, args[2])
			elseif name == "Sleep" then
				return Actions.Sleep(p)
			elseif name == "HomeNow" then
				-- Test only: straight to the night at home with the given threats
				-- (`act HomeNow shadow cold`), the day's settlement as it stands.
				local threats = {}
				for k = 2, #args do
					if not HomeCatalog.Threats[args[k]] then
						return false, "unknown threat: " .. tostring(args[k])
					end
					table.insert(threats, args[k])
				end
				local result = state.Settlement or state:BuildSettlement()
				state.Settlement = result
				startHome(result, threats)
				return true
			elseif name == "Replay" then
				return Actions.Replay(p)
			elseif name == "Continue" then
				return Actions.Continue(p)
			elseif name == "NewGame" then
				return Actions.NewGame(p)
			elseif name == "OpenShop" then
				return Actions.OpenShop(p)
			elseif name == "Buy" then
				return Actions.Buy(p, args[2])
			elseif name == "Scan" then
				return Actions.Scan(p, args[2])
			end
			return false, "unknown action"
		elseif cmd == "fear" then
			local p = actor()
			if args[1] then
				setFear(p, tonumber(args[1]) or 0)
			end
			return p:GetAttribute("GM_Fear"), p:GetAttribute("GM_Down"), p:GetAttribute("GM_Battery")
		elseif cmd == "own" then
			-- `own ghost`, `own belt`: give the crew a device without the shop.
			if args[1] == "belt" then
				beltOwned = true
			elseif args[1] and ScannerCatalog.Items[args[1]] then
				owned[args[1]] = true
				for _, p in crew do
					playerCells(p)[args[1]] = ScannerCatalog.ChargesPerDay
				end
			end
			for _, p in crew do
				fillLoadout(p)
			end
			syncAllTools()
			broadcast()
			local p = actor()
			return HttpService:JSONEncode({ Slots = slotCount(), Loadout = loadout[p], Cells = playerCells(p) })
		elseif cmd == "breakdown" then
			-- `breakdown shadow` = hunted by that threat; `breakdown` alone = as the day has it;
			-- `breakdown none` = no haunt (blackout).
			if args[1] == "none" then
				hauntOn[state.Day] = nil
			elseif args[1] then
				hauntOn[state.Day] = { args[1] }
			end
			local p = actor()
			setFear(p, 100)
			breakdown(p)
			local ch = chases[p]
			return if ch then "chase " .. ch.Name elseif blackedOut[p] then "blackout" else "nothing"
		elseif cmd == "chase" then
			local p = actor()
			local ch = chases[p]
			local root = rootOf(p)
			if not ch or not root then
				return "none", p:GetAttribute("GM_Down")
			end
			return string.format("dist %.1f lit %.1f", (ch.Pos - root.Position).Magnitude, ch.Lit)
		elseif cmd == "strike" then
			if args[1] then
				local over = addStrike(args[1])
				if over and args[2] == "now" then
					terminateNow()
				end
			end
			return HttpService:JSONEncode({ Strikes = strikes, GameOver = gameOver })
		elseif cmd == "extras" then
			local out = {}
			for k, ex in extras do
				table.insert(out, string.format("%d:%s@%d open=%s picked=%s dec=%s esc=%d", k, ex.Cfg.Find, ex.Cfg.At, tostring(extraOpen(ex)), tostring(ex.Picked), tostring(ex.Decision), ex.Escapes))
			end
			return table.concat(out, " | ")
		elseif cmd == "db" then
			return HttpService:JSONEncode(databaseData())
		elseif cmd == "ambient" then
			if args[1] then
				Ambient.Force(args[1])
			end
			return Ambient.Count()
		elseif cmd == "wallet" then
			if args[1] then
				wallet = args[1]
				broadcast()
			end
			return wallet
		elseif cmd == "tools" then
			local out = {}
			for k, member in crew do
				for id, t in scannerTools(member) do
					table.insert(out, k .. ":" .. id .. "=" .. t.Name .. "@" .. t.Parent.Name)
				end
			end
			table.sort(out)
			return table.concat(out, " ")
		elseif cmd == "plates" then
			local out = {}
			for _, p in game:GetService("CollectionService"):GetTagged("GM_NumberPlate") do
				local l = p:FindFirstChild("Label", true)
				table.insert(out, string.format("%s:%s=%s%s", p.Parent.Name, tostring(p:GetAttribute("Target")), l and l.Text or "?", if p:GetAttribute("Corrupted") then "!" else ""))
			end
			table.sort(out)
			return table.concat(out, " ")
		elseif cmd == "window" then
			local out = {}
			for _, item in world.Window.Contents:GetChildren() do
				table.insert(out, item.Name)
			end
			local counter = world.Window.Counter:FindFirstChild("Label", true)
			return table.concat(out, ","), counter and counter.Text
		end
		return nil
	end
end
