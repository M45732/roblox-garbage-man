-- GarbageManAmbient: draws the life in Hollow Lane that the server's Ambient module
-- schedules (ReplicatedStorage.GarbageMan.Ambient): passers-by walking from door to
-- door, the odd wrong one among them, and the girl on the playground swing. Every
-- figure is a local copy moved by CFrame (no physics, no collisions); all clients see
-- the same walk because it is computed from the shared start time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local GM = ReplicatedStorage:WaitForChild("GarbageMan")
local Layout = require(GM:WaitForChild("Shared"):WaitForChild("Layout"))
local Sounds = require(GM.Shared:WaitForChild("Sounds"))
local amb = GM:WaitForChild("Ambient")
local rigs = amb:WaitForChild("Rigs")
local walkersFolder = amb:WaitForChild("Walkers")

local WALK_ANIM = "rbxassetid://913402848" -- Roblox R15 walk
local FADE = 1 -- seconds to appear at / disappear into a door
local TALL_SCALE = 1.45
local TALL_VANISH = 14 -- the tall one is gone when someone comes this close
local WATCHER_VANISH = 22
local SWING_AMPLITUDE = math.rad(32)
local SWING_PERIOD = 2.5

local holder = Instance.new("Folder")
holder.Name = "GM_AmbientLocal"
holder.Parent = Workspace

local function now(): number
	return Workspace:GetServerTimeNow()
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

local function nearest(pos: Vector3, list: { Vector3 }): (number, Vector3?)
	local best, at = math.huge, nil
	for _, q in list do
		local d = (Vector3.new(q.X, pos.Y, q.Z) - pos).Magnitude
		if d < best then
			best, at = d, q
		end
	end
	return best, at
end

------------------------------------------------------------------ figures
type Figure = {
	Model: Model,
	Root: BasePart,
	Offset: number, -- root height above the ground
	Parts: { { Part: BasePart, Base: number, Whole: boolean } },
	Decals: { Decal },
	Walk: AnimationTrack?,
	Pose: { [Instance]: CFrame }?,
	Alpha: number,
}

local function setAlpha(fig: Figure, a: number)
	if math.abs(fig.Alpha - a) < 0.01 then
		return
	end
	fig.Alpha = a
	for _, e in fig.Parts do
		if e.Whole then
			-- Dynamic head: Roblox draws it wrongly (see-through) at any Transparency
			-- between 0 and 1, so it is only ever fully shown or fully hidden.
			e.Part.Transparency = if a >= 0.5 then 0 else 1
		else
			e.Part.Transparency = 1 - (1 - e.Base) * a
		end
	end
	for _, d in fig.Decals do
		d.Transparency = 1 - a
	end
end

local function loadTrack(model: Model, id: string): AnimationTrack?
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil
	end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	return if ok then track else nil
end

local function makeFigure(rigName: string, scale: number?, faceless: boolean?, partTransparency: number?): Figure?
	local tpl = rigs:FindFirstChild(rigName) or rigs:WaitForChild(rigName, 5)
	if not tpl then
		return nil
	end
	local m = tpl:Clone() :: Model
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.EvaluateStateMachine = false -- moved by CFrame only
	end
	local minY = math.huge
	local parts, decals = {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if d ~= root then
				minY = math.min(minY, d.Position.Y - d.Size.Y / 2)
				d.CastShadow = false
				local base = partTransparency or d.Transparency
				-- The default R15 head is a dynamic head (skinned mesh with FaceControls).
				local dynamicHead = d:IsA("MeshPart") and d:FindFirstChildOfClass("FaceControls") ~= nil
				if dynamicHead and faceless then
					-- Its face is painted into the head texture, not a decal: drop the texture.
					(d :: MeshPart).TextureID = ""
				end
				table.insert(parts, { Part = d, Base = base, Whole = dynamicHead })
			end
		elseif d:IsA("Decal") then
			if faceless then
				d:Destroy()
			else
				table.insert(decals, d)
			end
		end
	end
	local fig: Figure = {
		Model = m,
		Root = root,
		Offset = root.Position.Y - minY,
		Parts = parts,
		Decals = decals,
		Alpha = -1,
	}
	setAlpha(fig, 0)
	m.Parent = holder
	return fig
end

-- Joint poses are written to the joints' Transform every frame (works for Motor6D and
-- the newer AnimationConstraint joints, whose C0 is read-only).
local function jointPose(m: Model, spec: { [string]: CFrame }): { [Instance]: CFrame }
	local pose = {}
	for name, cf in spec do
		local j = m:FindFirstChild(name, true)
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			pose[j] = cf
		end
	end
	return pose
end
local function applyPose(pose: { [Instance]: CFrame }?)
	if pose then
		for j, cf in pose do
			(j :: any).Transform = cf
		end
	end
end

local function destroyFigure(fig: Figure?)
	if fig then
		fig.Model:Destroy()
	end
end

------------------------------------------------------------------ walkers
type Walker = {
	Spec: any,
	Fig: Figure?,
	Points: { Vector3 },
	Cum: { number },
	Total: number,
	Facing: Vector3,
	Gone: number?, -- local time a wrong one started to vanish
}
local walkers: { [StringValue]: Walker } = {}

local function addWalker(v: StringValue)
	local ok, spec = pcall(HttpService.JSONDecode, HttpService, v.Value)
	if not ok then
		return
	end
	local w: Walker = { Spec = spec, Points = {}, Cum = {}, Total = 0, Facing = Vector3.zAxis }
	walkers[v] = w
	task.spawn(function()
		local fig
		if spec.Kind == "tall" then
			fig = makeFigure(spec.Rig, TALL_SCALE, true)
		elseif spec.Kind == "watcher" then
			fig = makeFigure(spec.Rig, 1.08, true)
		else
			fig = makeFigure(spec.Rig, 1, false)
		end
		if not fig or walkers[v] ~= w then
			destroyFigure(fig)
			return
		end
		w.Fig = fig
		if spec.Kind == "watcher" then
			-- Stands perfectly still. No idle sway, no breathing.
			return
		end
		fig.Walk = loadTrack(fig.Model, WALK_ANIM)
		if fig.Walk then
			fig.Walk.Looped = true
			fig.Walk:Play(0)
			local rate = spec.Speed / 8
			fig.Walk:AdjustSpeed(if spec.Kind == "backwards" then -rate else rate)
		end
		if spec.Kind == "tall" then
			fig.Pose = jointPose(fig.Model, { Neck = CFrame.Angles(0.25, 0, 0.5) }) -- head hangs to one side
		end
	end)
	if spec.Route then
		w.Points = Layout.WalkRoute(spec.Route[1], spec.Route[2])
		w.Cum[1] = 0
		for k = 2, #w.Points do
			w.Cum[k] = w.Cum[k - 1] + (w.Points[k] - w.Points[k - 1]).Magnitude
		end
		w.Total = w.Cum[#w.Points]
		w.Facing = (w.Points[2] - w.Points[1]).Unit
	end
end

local function removeWalker(v: Instance)
	local w = walkers[v :: StringValue]
	if w then
		walkers[v :: StringValue] = nil
		destroyFigure(w.Fig)
	end
end

local function along(w: Walker, s: number): (Vector3, Vector3)
	s = math.clamp(s, 0, w.Total)
	for k = 2, #w.Points do
		if s <= w.Cum[k] or k == #w.Points then
			local a, b = w.Points[k - 1], w.Points[k]
			local len = w.Cum[k] - w.Cum[k - 1]
			local f = if len > 0 then (s - w.Cum[k - 1]) / len else 1
			return a:Lerp(b, math.clamp(f, 0, 1)), (b - a).Unit
		end
	end
	return w.Points[1], Vector3.zAxis
end

local function updateWalker(w: Walker, dt: number, crew: { Vector3 })
	local fig = w.Fig
	if not fig then
		return
	end
	local spec = w.Spec
	local t = now() - spec.T0
	if spec.Kind == "watcher" then
		local spot = Layout.LampWaitSpot(spec.Spot)
		local d, at = nearest(spot, crew)
		local look = if at then Vector3.new(at.X, spot.Y, at.Z) - spot else -Layout.RingOutward(spec.Spot)
		if look.Magnitude > 0.1 then
			w.Facing = w.Facing:Lerp(look.Unit, math.min(1, dt * 1.5))
		end
		local p = spot + Vector3.new(0, fig.Offset, 0)
		fig.Root.CFrame = CFrame.lookAt(p, p + Vector3.new(w.Facing.X, 0, w.Facing.Z))
		if not w.Gone and d < WATCHER_VANISH then
			w.Gone = os.clock()
		end
		local a = if w.Gone then 1 - (os.clock() - w.Gone) / 0.25 else math.min(1, t / 2)
		setAlpha(fig, math.clamp(a, 0, 1))
		return
	end
	-- Walking: appear at the first door, walk, disappear into the last one.
	local s = math.max(0, t - FADE * 0.5) * spec.Speed
	local pos, dir = along(w, s)
	local target = if spec.Kind == "backwards" then -dir else dir
	w.Facing = w.Facing:Lerp(target, math.min(1, dt * 5))
	local f = Vector3.new(w.Facing.X, 0, w.Facing.Z)
	if f.Magnitude < 0.01 then
		f = target
	end
	local p = pos + Vector3.new(0, fig.Offset, 0)
	fig.Root.CFrame = CFrame.lookAt(p, p + f)
	applyPose(fig.Pose)
	local a = math.min(1, t / FADE)
	if s >= w.Total then
		local over = t - FADE * 0.5 - w.Total / spec.Speed
		a = math.min(a, 1 - over / FADE)
		if fig.Walk and fig.Walk.IsPlaying then
			fig.Walk:Stop(0.3)
		end
	end
	if spec.Kind == "tall" then
		local d = nearest(pos, crew)
		if not w.Gone and d < TALL_VANISH then
			w.Gone = os.clock()
		end
	end
	if w.Gone then
		a = math.min(a, 1 - (os.clock() - w.Gone) / 0.4)
	end
	setAlpha(fig, math.clamp(a, 0, 1))
end

for _, v in walkersFolder:GetChildren() do
	if v:IsA("StringValue") then
		addWalker(v)
	end
end
walkersFolder.ChildAdded:Connect(function(v)
	if v:IsA("StringValue") then
		addWalker(v)
	end
end)
walkersFolder.ChildRemoved:Connect(removeWalker)

------------------------------------------------------------------ the girl on the swing
local ghost = {
	Fig = nil :: Figure?,
	Swing = nil :: Model?,
	Home = {} :: { [BasePart]: CFrame },
	Hair = nil :: BasePart?,
	Lift = 0.6, -- root above the seat's centre so the lower torso rests on it
	Amp = 0, -- current amplitude (radians)
	Fading = nil :: number?, -- os.clock() when she started to fade
	LastSide = 0,
}

local function findSwing(): Model?
	local w = Workspace:FindFirstChild("GarbageManWorld")
	local pg = w and w:FindFirstChild("Playground", true)
	local s = pg and pg:FindFirstChild("GhostSwing")
	return if s and s:IsA("Model") then s else nil
end

-- The girl sits: thighs forward, shins down, hands up on the chains, head bowed.
local SEAT_POSE = {
	LeftHip = CFrame.Angles(math.rad(90), 0, 0),
	RightHip = CFrame.Angles(math.rad(90), 0, 0),
	LeftKnee = CFrame.Angles(math.rad(-85), 0, 0),
	RightKnee = CFrame.Angles(math.rad(-85), 0, 0),
	LeftShoulder = CFrame.Angles(math.rad(160), 0, math.rad(14)),
	RightShoulder = CFrame.Angles(math.rad(160), 0, math.rad(-14)),
	LeftElbow = CFrame.Angles(math.rad(10), 0, 0),
	RightElbow = CFrame.Angles(math.rad(10), 0, 0),
	Neck = CFrame.Angles(math.rad(-12), 0, 0),
}

local function spawnGirl()
	local swing = findSwing()
	if not swing or not rigs:FindFirstChild("Girl") then
		return
	end
	local fig = makeFigure("Girl", 0.72, true, 0.35)
	if not fig then
		return
	end
	ghost.Fig = fig
	if ghost.Swing ~= swing then -- not still swinging from her last visit
		ghost.Swing = swing
		table.clear(ghost.Home)
		for _, p in swing:GetChildren() do
			if p:IsA("BasePart") then
				ghost.Home[p] = p.CFrame
			end
		end
	end
	fig.Pose = jointPose(fig.Model, SEAT_POSE)
	local lt = fig.Model:FindFirstChild("LowerTorso") :: BasePart?
	local rootJoint = lt and lt:FindFirstChild("Root")
	if lt and rootJoint and (rootJoint:IsA("Motor6D") or rootJoint:IsA("AnimationConstraint")) then
		local rj = rootJoint :: any
		local rel = rj.C0 * rj.C1:Inverse() -- root -> lower torso
		ghost.Lift = 0.1 + lt.Size.Y / 2 - rel.Position.Y
	end
	for _, e in fig.Parts do
		e.Part.Material = Enum.Material.SmoothPlastic
	end
	-- Long dark hair, a cold glow.
	local head = fig.Model:FindFirstChild("Head") :: BasePart?
	if head then
		local hair = Instance.new("Part")
		hair.Name = "Hair"
		hair.Size = Vector3.new(0.95, 1.5, 0.3)
		hair.Color = Color3.fromRGB(20, 20, 24)
		hair.Material = Enum.Material.SmoothPlastic
		hair.Anchored, hair.CanCollide, hair.CanQuery, hair.CanTouch, hair.CastShadow = true, false, false, false, false
		hair.Parent = fig.Model
		ghost.Hair = hair
		table.insert(fig.Parts, { Part = hair, Base = 0.15 })
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(170, 200, 255)
		glow.Range = 9
		glow.Brightness = 0.7
		glow.Shadows = false
		glow.Parent = head
	end
	fig.Alpha = -1
	setAlpha(fig, 0)
	ghost.Fading = nil
	ghost.Amp = SWING_AMPLITUDE
end

local function placeSwing(angle: number)
	local swing = ghost.Swing
	if not swing then
		return
	end
	local hinge = swing:GetAttribute("Hinge")
	if typeof(hinge) ~= "CFrame" then
		return
	end
	local rot = hinge * CFrame.Angles(angle, 0, 0) * hinge:Inverse()
	local seatHome: CFrame? = nil
	for p, home in ghost.Home do
		if p.Parent then
			p.CFrame = rot * home
			if p.Name == "SwingSeat" then
				seatHome = home
			end
		end
	end
	local fig = ghost.Fig
	if fig and seatHome then
		local seatCF = rot * seatHome
		local rootCF = seatCF * CFrame.new(0, ghost.Lift, 0.12)
		fig.Root.CFrame = rootCF
		applyPose(fig.Pose)
		local head = fig.Model:FindFirstChild("Head") :: BasePart?
		if ghost.Hair and head then
			ghost.Hair.CFrame = head.CFrame * CFrame.new(0, -0.35, 0.42)
		end
	end
end

local function endSwing()
	for p, home in ghost.Home do
		if p.Parent then
			p.CFrame = home
		end
	end
	table.clear(ghost.Home)
	ghost.Swing = nil
	ghost.Amp = 0
end

local function squeak(part: BasePart)
	local s = Instance.new("Sound")
	s.SoundId = Sounds.Squeak
	s.Volume = 0.35
	s.PlaybackSpeed = 0.55
	s.RollOffMaxDistance = 90
	s.Parent = part
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

local function updateGhost(dt: number)
	local on = amb:GetAttribute("GhostOn") == true
	if on and not ghost.Fig then
		spawnGirl()
	elseif not on and ghost.Fig and not ghost.Fading then
		ghost.Fading = os.clock()
	end
	if not ghost.Swing then
		return
	end
	local t = now() - (amb:GetAttribute("GhostT0") or 0)
	local fig = ghost.Fig
	if fig then
		if ghost.Fading then
			local a = 1 - (os.clock() - ghost.Fading) / 0.8
			setAlpha(fig, math.clamp(a, 0, 1))
			if a <= 0 then
				destroyFigure(fig)
				ghost.Fig = nil
				ghost.Hair = nil
			end
		else
			setAlpha(fig, math.clamp(t / 1.5, 0, 1))
		end
	else
		-- She is gone; the empty swing slowly comes to rest.
		ghost.Amp *= math.exp(-dt * 0.35)
		if ghost.Amp < math.rad(1) then
			endSwing()
			return
		end
	end
	local phase = math.sin(2 * math.pi * t / SWING_PERIOD)
	placeSwing(ghost.Amp * phase)
	local side = if phase > 0.97 then 1 elseif phase < -0.97 then -1 else 0
	if side ~= 0 and side ~= ghost.LastSide then
		local seat = ghost.Swing and ghost.Swing:FindFirstChild("SwingSeat")
		if seat and seat:IsA("BasePart") and ghost.Amp > math.rad(8) then
			squeak(seat)
		end
	end
	if side ~= 0 then
		ghost.LastSide = side
	end
end

------------------------------------------------------------------ loop
RunService.Heartbeat:Connect(function(dt)
	local crew = crewPositions()
	for _, w in walkers do
		updateWalker(w, dt, crew)
	end
	updateGhost(dt)
end)
