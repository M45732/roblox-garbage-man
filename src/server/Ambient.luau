-- Ambient: life in Hollow Lane during the shift. A few night walkers go from one
-- house's front door to another's; now and then one of them is wrong (walks backwards,
-- is far too tall, or just stands under a lamp and watches). And sometimes a pale girl
-- sits on the playground swing. None of them chase anyone or block anything: they are
-- atmosphere only, not pickups.
--
-- The server only decides who appears where and when (the same for the whole crew).
-- Every client builds and moves its own copies (GarbageManAmbient), so walking is
-- smooth and free of physics. Shared state lives in ReplicatedStorage.GarbageMan.Ambient:
--   Rigs     Model templates (R15, made from HumanoidDescriptions, no scripts)
--   Walkers  one StringValue per figure, Value = JSON { Kind, Rig, Route|Spot, T0, Speed }
--   attributes GhostOn (bool), GhostT0 (server time the girl appeared)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local GM = ReplicatedStorage:WaitForChild("GarbageMan")
local Layout = require(GM:WaitForChild("Shared"):WaitForChild("Layout"))

local Ambient = {}

local MAX_WALKERS = 3 -- ordinary passers-by at a time
local SPAWN_EVERY = 6 -- seconds between spawn attempts
local SPAWN_CLEAR = 45 -- no one pops out of a door closer than this to the crew
local WALK_SPEED = { 4.2, 5.4 } -- studs per second
local ODD_CHANCE = { 0.12, 0.25, 0.35 } -- per spawn, by day (last value for later days)
local GHOST_CHECK = 12 -- seconds between rolls for the girl on the swing
local GHOST_CHANCE = { 0.2, 0.3, 0.4 }
local GHOST_COOLDOWN = 100
local GHOST_MAX = 50 -- seconds she stays at most
local GHOST_SEEN_FROM = 110 -- someone must be within this distance for her to appear...
local GHOST_NOT_CLOSER = 35 -- ...but no one this close
local GHOST_VANISH = 16 -- she is gone when someone comes this close
local GHOST_TORCH = 45 -- or when a torch shines on her from within this range

-- Body colours of the walkers' rigs: { skin, coat, trousers }.
local RIGS = {
	Walker1 = { Color3.fromRGB(234, 192, 160), Color3.fromRGB(60, 66, 80), Color3.fromRGB(40, 40, 46) },
	Walker2 = { Color3.fromRGB(160, 110, 80), Color3.fromRGB(110, 60, 50), Color3.fromRGB(50, 48, 44) },
	Walker3 = { Color3.fromRGB(205, 160, 125), Color3.fromRGB(70, 90, 70), Color3.fromRGB(60, 56, 70) },
	Walker4 = { Color3.fromRGB(110, 76, 56), Color3.fromRGB(150, 140, 120), Color3.fromRGB(36, 36, 40) },
	Walker5 = { Color3.fromRGB(240, 210, 180), Color3.fromRGB(40, 40, 44), Color3.fromRGB(80, 70, 60) },
	Pale = { Color3.fromRGB(200, 204, 210), Color3.fromRGB(26, 26, 30), Color3.fromRGB(26, 26, 30) },
	Girl = { Color3.fromRGB(214, 222, 232), Color3.fromRGB(200, 210, 224), Color3.fromRGB(200, 210, 224) },
}
local WALKER_RIGS = { "Walker1", "Walker2", "Walker3", "Walker4", "Walker5" }

local folder: Folder
local walkersFolder: Folder
local active = {} -- [StringValue] = { Kind, Until, Doors = { a, b }, Spot }
local nextId = 0
local spawnAcc = 0
local ghostAcc = 0
local ghostUntil = 0
local ghostCooldownUntil = 0
local rng = Random.new()

local HOUSES = {}
for i, site in Layout.Sites do
	if site.Kind == "house" then
		table.insert(HOUSES, i)
	end
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function makeRig(name: string, colors)
	local d = Instance.new("HumanoidDescription")
	d.HeadColor = colors[1]
	d.LeftArmColor, d.RightArmColor, d.TorsoColor = colors[2], colors[2], colors[2]
	d.LeftLegColor, d.RightLegColor = colors[3], colors[3]
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[GarbageMan] Ambient: could not make rig " .. name .. ": " .. tostring(model))
		return
	end
	model.Name = name
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy() -- the clients play the walk themselves
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Anchored = p.Name == "HumanoidRootPart"
		end
	end
	-- The default R15 head is now a "dynamic head" (MeshPart with FaceControls) that often
	-- does not draw on the clients' copies: hide it and weld a classic head with a face on.
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local faceControls = head:FindFirstChildOfClass("FaceControls")
		if faceControls then
			faceControls:Destroy()
		end
		head.Transparency = 1
		local shape = Instance.new("Part")
		shape.Name = "HeadShape"
		shape.Size = head.Size
		shape.CFrame = head.CFrame
		shape.Color = colors[1]
		shape.CanCollide = false
		shape.CanQuery = false
		shape.CanTouch = false
		shape.Massless = true
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Head
		mesh.Scale = Vector3.new(1.15, 1.15, 1.15)
		mesh.Parent = shape
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Face = Enum.NormalId.Front
		face.Texture = "rbxasset://textures/face.png"
		face.Parent = shape
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = shape
		weld.Parent = shape
		shape.Parent = model
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	model.Parent = folder:FindFirstChild("Rigs")
end

function Ambient.Init()
	folder = GM:FindFirstChild("Ambient") or Instance.new("Folder")
	folder.Name = "Ambient"
	folder:ClearAllChildren()
	local rigs = Instance.new("Folder")
	rigs.Name = "Rigs"
	rigs.Parent = folder
	walkersFolder = Instance.new("Folder")
	walkersFolder.Name = "Walkers"
	walkersFolder.Parent = folder
	folder:SetAttribute("GhostOn", false)
	folder:SetAttribute("GhostT0", 0)
	folder.Parent = GM
	task.spawn(function()
		for name, colors in RIGS do
			makeRig(name, colors)
		end
		folder:SetAttribute("RigsReady", true)
	end)
end

local function crewPositions(): { Vector3 }
	local list = {}
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(list, root.Position)
		end
	end
	return list
end

local function nearest(pos: Vector3, list: { Vector3 }): number
	local best = math.huge
	for _, q in list do
		best = math.min(best, (Vector3.new(q.X, pos.Y, q.Z) - pos).Magnitude)
	end
	return best
end

local function publish(spec, life: number)
	nextId += 1
	local v = Instance.new("StringValue")
	v.Name = "W" .. nextId
	v.Value = HttpService:JSONEncode(spec)
	v.Parent = walkersFolder
	active[v] = { Kind = spec.Kind, Until = now() + life, Doors = spec.Route and { spec.Route[1], spec.Route[2] } }
end

local function doorsInUse(): { [number]: boolean }
	local used = {}
	for _, w in active do
		if w.Doors then
			used[w.Doors[1]], used[w.Doors[2]] = true, true
		end
	end
	return used
end

local function routeLength(a: number, b: number): number
	local pts = Layout.WalkRoute(a, b)
	local len = 0
	for k = 2, #pts do
		len += (pts[k] - pts[k - 1]).Magnitude
	end
	return len
end

-- A walk from a door no one is near to a door one to three houses along.
local function spawnWalker(kind: string, crewPos: { Vector3 })
	local used = doorsInUse()
	local starts = {}
	for k, i in HOUSES do
		local door = Layout.WalkDoor(i)
		if not used[i] and nearest(door, crewPos) > SPAWN_CLEAR then
			table.insert(starts, k)
		end
	end
	if #starts == 0 then
		return
	end
	local ka = starts[rng:NextInteger(1, #starts)]
	local kb = ((ka - 1 + (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextInteger(1, 3)) % #HOUSES) + 1
	local a, b = HOUSES[ka], HOUSES[kb]
	if used[b] then
		return
	end
	local speed = rng:NextNumber(WALK_SPEED[1], WALK_SPEED[2])
	local rig = WALKER_RIGS[rng:NextInteger(1, #WALKER_RIGS)]
	if kind == "tall" then
		speed, rig = 2.6, "Pale"
	elseif kind == "backwards" then
		speed = 3.4
	end
	local spec = { Kind = kind, Rig = rig, Route = { a, b }, T0 = now(), Speed = speed }
	publish(spec, routeLength(a, b) / speed + 4)
end

-- A figure under an inner street lamp across the road from the crew, watching them.
local function spawnWatcher(crewPos: { Vector3 })
	local choices = {}
	for _, u in Layout.InnerLampUs do
		local spot = Layout.LampWaitSpot(u)
		local d = nearest(spot, crewPos)
		if d > 35 and d < 90 then
			table.insert(choices, u)
		end
	end
	if #choices == 0 then
		return
	end
	local u = choices[rng:NextInteger(1, #choices)]
	publish({ Kind = "watcher", Rig = "Pale", Spot = u, T0 = now() }, 40)
end

function Ambient.Clear()
	for v in active do
		v:Destroy()
	end
	table.clear(active)
	if folder then
		folder:SetAttribute("GhostOn", false)
	end
	ghostUntil = 0
end

local function swingSeat(): BasePart?
	local w = Workspace:FindFirstChild("GarbageManWorld")
	local pg = w and w:FindFirstChild("Playground", true)
	local swing = pg and pg:FindFirstChild("GhostSwing")
	return swing and swing:FindFirstChild("SwingSeat") :: BasePart?
end

-- The girl's head, roughly (for distances and torch checks).
function Ambient.GhostPos(): Vector3?
	if not folder or not folder:GetAttribute("GhostOn") then
		return nil
	end
	local seat = swingSeat()
	return seat and seat.Position + Vector3.new(0, 2.2, 0)
end

-- Something wrong close to `pos`? (adds fear like an anomaly does)
function Ambient.NearWrong(pos: Vector3): boolean
	local g = Ambient.GhostPos()
	if g and (g - pos).Magnitude < 30 then
		return true
	end
	return false
end

-- ctx = { Outdoor = bool (the shift is on the street), Day = number,
--         Torches = { { Pos = Vector3, Dir = Vector3 } } }
function Ambient.Tick(dt: number, ctx)
	if not folder or not folder:GetAttribute("RigsReady") then
		return
	end
	local t = now()
	-- Retire figures whose walk is over (or all of them off shift).
	for v, w in active do
		if not ctx.Outdoor or t > w.Until then
			v:Destroy()
			active[v] = nil
		end
	end
	if not ctx.Outdoor then
		if folder:GetAttribute("GhostOn") then
			folder:SetAttribute("GhostOn", false)
		end
		return
	end
	local crewPos = crewPositions()
	local day = math.max(1, ctx.Day or 1)
	-- Passers-by
	spawnAcc += dt
	if spawnAcc >= SPAWN_EVERY then
		spawnAcc = 0
		local normal, odd = 0, 0
		for _, w in active do
			if w.Kind == "normal" then
				normal += 1
			else
				odd += 1
			end
		end
		if odd == 0 and rng:NextNumber() < (ODD_CHANCE[day] or ODD_CHANCE[#ODD_CHANCE]) then
			local r = rng:NextNumber()
			if r < 0.34 then
				spawnWatcher(crewPos)
			else
				spawnWalker(if r < 0.67 then "backwards" else "tall", crewPos)
			end
		elseif normal < MAX_WALKERS then
			spawnWalker("normal", crewPos)
		end
	end
	-- The girl on the swing
	local seat = swingSeat()
	if not seat then
		return
	end
	local girl = seat.Position + Vector3.new(0, 2.2, 0)
	if folder:GetAttribute("GhostOn") then
		local gone = t > ghostUntil or nearest(girl, crewPos) < GHOST_VANISH
		for _, torch in ctx.Torches or {} do
			local to = girl - torch.Pos
			if to.Magnitude < GHOST_TORCH and to.Unit:Dot(torch.Dir) > math.cos(math.rad(20)) then
				gone = true
			end
		end
		if gone then
			folder:SetAttribute("GhostOn", false)
			ghostCooldownUntil = t + GHOST_COOLDOWN
		end
	else
		ghostAcc += dt
		if ghostAcc >= GHOST_CHECK then
			ghostAcc = 0
			local d = nearest(girl, crewPos)
			if t > ghostCooldownUntil and d < GHOST_SEEN_FROM and d > GHOST_NOT_CLOSER
				and rng:NextNumber() < (GHOST_CHANCE[day] or GHOST_CHANCE[#GHOST_CHANCE]) then
				folder:SetAttribute("GhostT0", t)
				folder:SetAttribute("GhostOn", true)
				ghostUntil = t + GHOST_MAX
			end
		end
	end
end

-- Debug: force a figure ("normal", "backwards", "tall", "watcher") or the girl ("ghost").
function Ambient.Force(kind: string)
	local crewPos = crewPositions()
	if kind == "ghost" then
		folder:SetAttribute("GhostT0", now())
		folder:SetAttribute("GhostOn", true)
		ghostUntil = now() + GHOST_MAX
	elseif kind == "watcher" then
		spawnWatcher(crewPos)
	else
		spawnWalker(kind, {})
	end
end

function Ambient.Count(): number
	local n = 0
	for _ in active do
		n += 1
	end
	return n
end

return Ambient
