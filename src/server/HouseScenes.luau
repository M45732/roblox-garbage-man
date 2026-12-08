-- HouseScenes: what you see through each house's front window, rebuilt every day.
-- A scene sets the room light, furniture, residents and window dressing. Anomalous
-- scenes hint at the kind of anomaly in the pickup in front of that house:
--   pacer      Spectral     a black shape paces behind closed blinds; nobody is home
--   stare      Spectral     a pale resident stands at the glass and follows you with its head
--   frost      Spectral     the window is frosted over from the inside
--   blink      Electronic   the ceiling light blinks in the rhythm of a reverse beeper
--   static_tv  Electronic   the TV is turned to face the street and shows static
--   twins      Duplicate    two identical residents stand side by side
--   green      Radioactive  the room is lit sickly green, pulsing
-- Subtler day-2 versions: twins_far, blink_subtle, frost_light.
-- Normal scenes: lit_sofa, tv_night, dark, blinds_lit, boarded, lit_kitchen.
-- Client-side animation runs on tags: GM_TVFlicker (Mode), GM_Blink, GM_SickLight,
-- GM_Pacer (A, B, Period), GM_Watcher (Base), GM_Resident (Base, Mode, Wander).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("GarbageMan"):WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Layout"))
local Sounds = require(Shared:WaitForChild("Sounds"))

local HouseScenes = {}

-- Looped room sound, audible on the sidewalk in front of the window.
local function houseGroup(): SoundGroup
	local g = SoundService:FindFirstChild("GM_Houses") :: SoundGroup?
	if not g then
		g = Instance.new("SoundGroup")
		g.Name = "GM_Houses"
		g.Volume = Sounds.Groups and Sounds.Groups.GM_Houses or 1
		g.Parent = SoundService
	end
	return g
end

local function roomSound(p: BasePart, key: string, volume: number)
	local id = Sounds[key]
	if not id or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "RoomSound"
	s.SoundId = id
	s.Looped = true
	s.Volume = volume
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = 34
	s.SoundGroup = houseGroup()
	-- Start somewhere inside the loop so neighbouring houses don't sound in sync.
	s.TimePosition = (p.Position.Z % 17)
	s.Playing = true
	s.Parent = p
end

-- Must match WorldBuilder's HOUSE table.
local F = 0.7 -- floor top
local CEIL = 9.7
local WIN = { X0 = -5.6, X1 = 0.6, Y0 = 3, Y1 = 7.4 }
local WX = (WIN.X0 + WIN.X1) / 2
local FRONT_IN = -6.4 -- inside face of the front wall

local WARM = Color3.fromRGB(255, 205, 140)
local SKIN = { Color3.fromRGB(234, 192, 160), Color3.fromRGB(196, 140, 104), Color3.fromRGB(140, 96, 70), Color3.fromRGB(224, 176, 140) }
local SHIRTS = { Color3.fromRGB(120, 40, 40), Color3.fromRGB(50, 70, 110), Color3.fromRGB(70, 90, 60), Color3.fromRGB(150, 130, 90), Color3.fromRGB(90, 70, 110) }
local PANTS = { Color3.fromRGB(40, 44, 60), Color3.fromRGB(60, 50, 40), Color3.fromRGB(30, 30, 32), Color3.fromRGB(80, 80, 86) }

local LIGHT_SCENES = { lit_sofa = true, blinds_lit = true, lit_kitchen = true, blink = true, twins = true, green = true, pacer = true, twins_far = true, blink_subtle = true }

local function pick(list, n)
	return list[(n - 1) % #list + 1]
end

-- A builder bound to one house: positions are in house space (front wall at -Z).
local function builder(h: CFrame, parent: Instance)
	local b = {}
	function b.part(name, size, x, y, z, color, props, rot)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.Size = size
		p.CFrame = h * CFrame.new(x, y, z) * (rot or CFrame.identity)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if props then
			for k, v in props do
				(p :: any)[k] = v
			end
		end
		p.Parent = parent
		return p
	end
	return b
end

local function pointLight(p: BasePart, color: Color3, brightness: number, range: number)
	local l = Instance.new("PointLight")
	l.Name = "Light"
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false -- with shadows the small rooms stay dark; the spill onto the lawn is wanted
	l.Parent = p
	return l
end

---------------------------------------------------------------- residents
-- Blocky resident with its feet at (x, F, z), facing `yaw` (0 = towards the window).
local function figure(b, parent: Instance, h: CFrame, x, z, yaw, pose, look)
	local m = Instance.new("Model")
	m.Name = "Resident"
	m.Parent = parent
	local base = CFrame.new(x, F, z) * CFrame.Angles(0, yaw, 0)
	local mb = builder(h * base, m)
	local skin, shirt, pants = look.Skin, look.Shirt, look.Pants
	local head
	if pose == "sit" then
		local s = 1.8 -- seat height above the floor
		for _, sx in { -0.5, 0.5 } do
			mb.part("Thigh", Vector3.new(0.75, 0.8, 1.9), sx * 0.9, s + 0.4, -0.85, pants)
			mb.part("Shin", Vector3.new(0.7, s, 0.75), sx * 0.9, s / 2, -1.75, pants)
		end
		mb.part("Torso", Vector3.new(1.7, 2.3, 0.85), 0, s + 0.85 + 1.15, 0.1, shirt)
		for _, sx in { -1.15, 1.15 } do
			mb.part("Arm", Vector3.new(0.55, 2.1, 0.6), sx, s + 2.0, -0.1, shirt)
		end
		head = mb.part("Head", Vector3.new(1.1, 1.15, 1.1), 0, s + 4.05, 0.1, skin)
	else
		for _, sx in { -0.5, 0.5 } do
			mb.part("Leg", Vector3.new(0.7, 2.7, 0.75), sx * 0.85, 1.35, 0, pants)
		end
		mb.part("Torso", Vector3.new(1.7, 2.4, 0.85), 0, 3.9, 0, shirt)
		for _, sx in { -1.15, 1.15 } do
			mb.part("Arm", Vector3.new(0.55, 2.3, 0.6), sx, 3.85, 0, shirt)
		end
		head = mb.part("Head", Vector3.new(1.1, 1.15, 1.1), 0, 5.7, 0, skin)
	end
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	-- Eyes on the face (local -Z of the head).
	for _, ex in { -0.24, 0.24 } do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Anchored = true
		eye.CanCollide = false
		eye.CanTouch = false
		eye.Size = Vector3.new(0.2, 0.26, 0.05)
		eye.CFrame = head.CFrame * CFrame.new(ex, 0.12, -0.7)
		eye.Color = look.Eyes or Color3.fromRGB(20, 20, 20)
		eye.Material = if look.EyesGlow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		eye.Parent = m
		-- Eyes ride along when the client turns the (anchored) head.
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = eye
		weld.Parent = eye
		eye.Anchored = false
		eye.Massless = true
	end
	-- Hair for ordinary residents (the wrong ones stay bald and stiff).
	if look.Hair then
		local hair = Instance.new("Part")
		hair.Name = "Hair"
		hair.CanCollide = false
		hair.CanTouch = false
		hair.Size = Vector3.new(1.25, 0.5, 1.25)
		hair.CFrame = head.CFrame * CFrame.new(0, 0.45, 0.1)
		hair.Color = look.Hair
		hair.Material = Enum.Material.Fabric
		hair.Parent = m
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = hair
		weld.Parent = hair
		hair.Massless = true
	end
	if look.Nod then
		-- Dozing in front of the TV: the client nods the head now and then.
		head:SetAttribute("NodBase", head.CFrame)
		CollectionService:AddTag(head, "GM_Nod")
	end
	m.PrimaryPart = head
	if look.Alive then
		-- Ordinary residents move a little (client): sitting ones look around and lift an
		-- arm now and then, standing ones walk to and fro. The wrong ones stay stiff.
		m:SetAttribute("Base", h * base)
		m:SetAttribute("Mode", pose)
		m:SetAttribute("Wander", if pose == "stand" then 1.8 else 0)
		CollectionService:AddTag(m, "GM_Resident")
	end
	return m, head
end

local HAIR = { Color3.fromRGB(40, 28, 20), Color3.fromRGB(90, 60, 30), Color3.fromRGB(160, 150, 140), Color3.fromRGB(20, 18, 18), Color3.fromRGB(150, 100, 50) }
local function lookFor(i: number, salt: number?, nod: boolean?)
	local n = i * 7 + (salt or 0)
	return { Skin = pick(SKIN, n), Shirt = pick(SHIRTS, n + 2), Pants = pick(PANTS, n + 1), Hair = pick(HAIR, n + 3), Nod = nod, Alive = true }
end

---------------------------------------------------------------- furniture
local function rug(b, i)
	b.part("Rug", Vector3.new(7, 0.05, 6), WX, F + 0.03, 1.5, pick({ Color3.fromRGB(110, 50, 40), Color3.fromRGB(50, 60, 90), Color3.fromRGB(80, 90, 60) }, i))
end

local function pictures(b, i)
	-- Frames on the back wall.
	for k, px in { -4.5, 0.5, 4 } do
		local w = if k == 2 then 2.4 else 1.4
		b.part("PictureFrame", Vector3.new(w + 0.3, 1.9, 0.1), px, 6.6, 6.25, Color3.fromRGB(50, 36, 26))
		b.part("Picture", Vector3.new(w, 1.6, 0.05), px, 6.6, 6.18, pick({ Color3.fromRGB(120, 140, 160), Color3.fromRGB(170, 150, 110), Color3.fromRGB(90, 110, 80) }, i + k))
	end
end

local function sofa(b, x, z, yaw, color)
	local rot = CFrame.Angles(0, yaw, 0)
	local base = CFrame.new(x, 0, z) * rot
	local function sp(name, size, lx, ly, lz)
		local cf = base * CFrame.new(lx, ly, lz)
		b.part(name, size, cf.X, cf.Y, cf.Z, color, { Material = Enum.Material.Fabric }, cf.Rotation)
	end
	-- Seats face local -Z.
	sp("SofaSeat", Vector3.new(6, 1.1, 2.4), 0, F + 1.25, 0)
	sp("SofaBase", Vector3.new(6, 0.7, 2.4), 0, F + 0.35, 0)
	sp("SofaBack", Vector3.new(6, 2.4, 0.7), 0, F + 2.4, 0.9)
	for _, ax in { -3.2, 3.2 } do
		sp("SofaArm", Vector3.new(0.6, 1.8, 2.4), ax, F + 1.6, 0)
	end
end

-- TV on a stand; the screen faces local -Z of (x, z, yaw).
local function tv(b, x, z, yaw, mode)
	local base = CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0)
	local function sp(name, size, lx, ly, lz, color, props)
		local cf = base * CFrame.new(lx, ly, lz)
		return b.part(name, size, cf.X, cf.Y, cf.Z, color, props, cf.Rotation)
	end
	sp("TVStand", Vector3.new(4.2, 1.6, 1.4), 0, F + 0.8, 0, Color3.fromRGB(52, 40, 32), { Material = Enum.Material.Wood })
	sp("TV", Vector3.new(4.2, 2.6, 0.6), 0, F + 3, 0.1, Color3.fromRGB(20, 20, 22))
	local on = mode ~= nil
	local screen = sp("Screen", Vector3.new(3.8, 2.2, 0.05), 0, F + 3, -0.22, if on then Color3.fromRGB(120, 150, 220) else Color3.fromRGB(12, 14, 18), {
		Material = if on then Enum.Material.Neon else Enum.Material.Glass,
	})
	if on then
		local l = pointLight(screen, Color3.fromRGB(130, 160, 255), 1.6, 16)
		l.Shadows = false
		screen:SetAttribute("Mode", mode)
		CollectionService:AddTag(screen, "GM_TVFlicker")
	end
	return screen
end

local function ceilingLamp(b, color: Color3?, brightness: number?)
	local lamp = b.part("CeilingLamp", Vector3.new(1.8, 0.3, 1.8), WX, CEIL - 0.15, 0, if color then color else Color3.fromRGB(60, 58, 54), {
		Material = if color then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Block,
	})
	if color then
		pointLight(lamp, color, brightness or 2.6, 22)
	end
	return lamp
end

local function cabinet(b)
	b.part("Cabinet", Vector3.new(1.6, 3.4, 3), 5.4, F + 1.7, 3.5, Color3.fromRGB(70, 52, 38), { Material = Enum.Material.Wood })
	b.part("Plant", Vector3.new(1.2, 1.4, 1.2), 5.4, F + 4.1, 3.5, Color3.fromRGB(40, 70, 40), { Shape = Enum.PartType.Ball })
end

local function blinds(b)
	local ww = WIN.X1 - WIN.X0
	local n = 10
	local step = (WIN.Y1 - WIN.Y0) / n
	for k = 0, n - 1 do
		b.part("BlindSlat", Vector3.new(ww, step * 0.72, 0.05), WX, WIN.Y0 + step * (k + 0.5), FRONT_IN - 0.15, Color3.fromRGB(150, 118, 78), { Material = Enum.Material.Neon, Transparency = 0.3 }, CFrame.Angles(math.rad(12), 0, 0))
	end
	b.part("BlindRail", Vector3.new(ww + 0.2, 0.3, 0.3), WX, WIN.Y1 + 0.1, FRONT_IN - 0.15, Color3.fromRGB(190, 180, 160))
end

local function boards(b)
	local wood = Color3.fromRGB(96, 74, 52)
	for k, spec in { { 4.0, 8 }, { 5.2, -6 }, { 6.5, 4 } } do
		b.part("Board", Vector3.new(7.4, 0.8, 0.2), WX + (k - 2) * 0.2, spec[1], -7.3, wood, { Material = Enum.Material.WoodPlanks }, CFrame.Angles(0, 0, math.rad(spec[2])))
	end
end

local function kitchen(b, i)
	b.part("Table", Vector3.new(4, 0.3, 2.6), WX, F + 2.6, 2, Color3.fromRGB(110, 80, 52), { Material = Enum.Material.Wood })
	for _, lx in { -1.6, 1.6 } do
		for _, lz in { -1, 1 } do
			b.part("TableLeg", Vector3.new(0.3, 2.5, 0.3), WX + lx, F + 1.25, 2 + lz, Color3.fromRGB(90, 64, 42))
		end
	end
	b.part("Chair", Vector3.new(1.4, 1.6, 1.4), WX - 2.8, F + 0.8, 2, Color3.fromRGB(90, 64, 42))
	b.part("Fridge", Vector3.new(2.4, 6, 2), 4.8, F + 3, 5, Color3.fromRGB(220, 220, 214))
	b.part("Counter", Vector3.new(4, 3, 2), 1, F + 1.5, 5.3, Color3.fromRGB(150, 140, 120))
	b.part("Mug", Vector3.new(0.4, 0.5, 0.4), WX + 0.8, F + 3, 1.6, pick(SHIRTS, i))
end

---------------------------------------------------------------- scenes
local function living(b, i)
	rug(b, i)
	pictures(b, i)
	cabinet(b)
	sofa(b, WX, 0.6, math.pi, pick({ Color3.fromRGB(110, 70, 60), Color3.fromRGB(70, 80, 100), Color3.fromRGB(90, 96, 70) }, i))
end

local SCENES = {}

function SCENES.lit_sofa(b, ctx)
	living(b, ctx.I)
	ceilingLamp(b, WARM)
	tv(b, WX, 5.4, 0, nil)
	figure(b, ctx.Folder, ctx.H, WX + 1.2, 1.0, math.pi, "sit", lookFor(ctx.I, 0, true))
end

function SCENES.tv_night(b, ctx)
	living(b, ctx.I)
	ceilingLamp(b, nil)
	local screen = tv(b, WX, 5.4, 0, "normal")
	roomSound(screen, "TvMurmur", 0.35)
	figure(b, ctx.Folder, ctx.H, WX - 1.2, 1.0, math.pi, "sit", lookFor(ctx.I, 0, true))
end

function SCENES.dark(b, ctx)
	living(b, ctx.I)
	ceilingLamp(b, nil)
	tv(b, WX, 5.4, 0, nil)
end

function SCENES.blinds_lit(b, ctx)
	living(b, ctx.I)
	ceilingLamp(b, WARM)
	tv(b, WX, 5.4, 0, nil)
	blinds(b)
end

function SCENES.boarded(b, ctx)
	ceilingLamp(b, nil)
	b.part("DustSheet", Vector3.new(6.4, 2.4, 2.8), WX, F + 1.2, 1, Color3.fromRGB(190, 186, 176), { Material = Enum.Material.Fabric })
	boards(b)
end

function SCENES.lit_kitchen(b, ctx)
	pictures(b, ctx.I)
	kitchen(b, ctx.I)
	ceilingLamp(b, WARM)
	figure(b, ctx.Folder, ctx.H, WX + 1, 4.2, math.rad(200), "stand", lookFor(ctx.I))
end

-- Spectral: a black shape paces behind closed blinds; the sofa is empty.
function SCENES.pacer(b, ctx)
	living(b, ctx.I)
	ceilingLamp(b, WARM, 2.2)
	tv(b, WX, 5.4, 0, nil)
	blinds(b)
	local black = Color3.fromRGB(4, 4, 6)
	local m = figure(b, ctx.Folder, ctx.H, WX, -4.2, 0, "stand", { Skin = black, Shirt = black, Pants = black, Eyes = black })
	local a = ctx.H * CFrame.new(WIN.X0 + 1.2, F + 5.6, -4.2)
	local bpos = ctx.H * CFrame.new(WIN.X1 - 1.2, F + 5.6, -4.2)
	m:SetAttribute("A", a)
	m:SetAttribute("B", bpos)
	m:SetAttribute("Period", 5.5)
	CollectionService:AddTag(m, "GM_Pacer")
end

-- Spectral: a pale resident at the glass, head turning to follow you.
function SCENES.stare(b, ctx)
	living(b, ctx.I)
	ceilingLamp(b, nil)
	tv(b, WX, 5.4, 0, nil)
	local glow = b.part("ColdGlow", Vector3.new(0.4, 0.4, 0.4), WX, 4, 3, Color3.fromRGB(120, 150, 200), { Transparency = 1 })
	pointLight(glow, Color3.fromRGB(110, 140, 210), 0.9, 14)
	local pale = Color3.fromRGB(214, 218, 220)
	local _, head = figure(b, ctx.Folder, ctx.H, WX, FRONT_IN + 0.9, 0, "stand", {
		Skin = pale,
		Shirt = Color3.fromRGB(200, 200, 196),
		Pants = Color3.fromRGB(180, 180, 176),
		Eyes = Color3.fromRGB(0, 0, 0),
	})
	head:SetAttribute("Base", head.CFrame)
	CollectionService:AddTag(head, "GM_Watcher")
end

-- Spectral (cold): the window frosted over from the inside.
function SCENES.frost(b, ctx)
	living(b, ctx.I)
	ceilingLamp(b, nil)
	tv(b, WX, 5.4, 0, nil)
	local ww, wh = WIN.X1 - WIN.X0, WIN.Y1 - WIN.Y0
	b.part("Frost", Vector3.new(ww, wh, 0.06), WX, (WIN.Y0 + WIN.Y1) / 2, FRONT_IN - 0.12, Color3.fromRGB(220, 236, 250), {
		Material = Enum.Material.Ice,
		Transparency = 0.2,
	})
	local glow = b.part("ColdGlow", Vector3.new(0.4, 0.4, 0.4), WX, 5, -2, Color3.fromRGB(150, 190, 230), { Transparency = 1 })
	pointLight(glow, Color3.fromRGB(150, 200, 255), 1.1, 12)
	roomSound(glow, "Cold", 0.3)
	ctx.Glass.Color = Color3.fromRGB(190, 215, 235)
	ctx.Glass.Transparency = 0.35
end

-- Electronic: the ceiling light blinks in the rhythm of a reverse beeper.
function SCENES.blink(b, ctx)
	living(b, ctx.I)
	local lamp = ceilingLamp(b, WARM)
	lamp:SetAttribute("OnColor", WARM)
	CollectionService:AddTag(lamp, "GM_Blink")
	roomSound(lamp, "Buzz", 0.35)
	tv(b, WX, 5.4, 0, nil)
	figure(b, ctx.Folder, ctx.H, WX + 1.2, 1.0, math.pi, "sit", lookFor(ctx.I))
end

-- Electronic: the TV is turned around to face the street and shows static.
function SCENES.static_tv(b, ctx)
	living(b, ctx.I)
	ceilingLamp(b, nil)
	local screen = tv(b, WX, FRONT_IN + 1.3, 0, "static")
	roomSound(screen, "Static", 0.4)
end

-- Duplicate: two identical residents side by side, facing the street.
function SCENES.twins(b, ctx)
	rug(b, ctx.I)
	pictures(b, ctx.I)
	cabinet(b)
	ceilingLamp(b, WARM)
	local look = lookFor(ctx.I, 3)
	look.Alive = false -- the twins stand perfectly still: part of the hint
	figure(b, ctx.Folder, ctx.H, WX - 1.5, -2.6, 0, "stand", look)
	figure(b, ctx.Folder, ctx.H, WX + 1.5, -2.6, 0, "stand", look)
end

-- Radioactive: the room glows sickly green, pulsing.
function SCENES.green(b, ctx)
	living(b, ctx.I)
	local lamp = ceilingLamp(b, Color3.fromRGB(140, 255, 110), 2.4)
	CollectionService:AddTag(lamp, "GM_SickLight")
	roomSound(lamp, "Hum", 0.45)
	tv(b, WX, 5.4, 0, nil)
	figure(b, ctx.Folder, ctx.H, WX - 1.2, 1.0, math.pi, "sit", lookFor(ctx.I))
	ctx.Glass.Color = Color3.fromRGB(70, 110, 70)
end

-- Day-2 variants: the same hints, harder to read.
-- Duplicate: the twins stand back by the far wall, half in the dark.
function SCENES.twins_far(b, ctx)
	rug(b, ctx.I)
	pictures(b, ctx.I)
	cabinet(b)
	ceilingLamp(b, WARM, 1.1)
	local look = lookFor(ctx.I, 5)
	look.Alive = false -- the twins stand perfectly still: part of the hint
	figure(b, ctx.Folder, ctx.H, WX - 1.3, 4.6, 0, "stand", look)
	figure(b, ctx.Folder, ctx.H, WX + 1.3, 4.6, 0, "stand", look)
end

-- Electronic: the light only blinks the beeper rhythm every other cycle.
function SCENES.blink_subtle(b, ctx)
	living(b, ctx.I)
	local lamp = ceilingLamp(b, WARM)
	lamp:SetAttribute("OnColor", WARM)
	lamp:SetAttribute("Subtle", true)
	CollectionService:AddTag(lamp, "GM_Blink")
	roomSound(lamp, "Buzz", 0.2)
	tv(b, WX, 5.4, 0, nil)
	figure(b, ctx.Folder, ctx.H, WX + 1.2, 1.0, math.pi, "sit", lookFor(ctx.I, 0, true))
end

-- Spectral (cold): only the corners of the glass have frosted over.
function SCENES.frost_light(b, ctx)
	living(b, ctx.I)
	ceilingLamp(b, nil)
	tv(b, WX, 5.4, 0, nil)
	for _, c in { { WIN.X0 + 0.6, WIN.Y0 + 0.5 }, { WIN.X1 - 0.6, WIN.Y0 + 0.5 }, { WIN.X0 + 0.6, WIN.Y1 - 0.5 }, { WIN.X1 - 0.6, WIN.Y1 - 0.5 } } do
		b.part("Frost", Vector3.new(1.2, 1, 0.06), c[1], c[2], FRONT_IN - 0.12, Color3.fromRGB(225, 238, 250), {
			Material = Enum.Material.Ice,
			Transparency = 0.3,
		})
	end
	local glow = b.part("ColdGlow", Vector3.new(0.4, 0.4, 0.4), WX, 5, -2, Color3.fromRGB(150, 190, 230), { Transparency = 1 })
	pointLight(glow, Color3.fromRGB(150, 200, 255), 0.6, 10)
	roomSound(glow, "Cold", 0.18)
end

HouseScenes.Names = SCENES

---------------------------------------------------------------- public
local function setPorch(houseFolder: Instance, on: boolean)
	local porch = houseFolder:FindFirstChild("PorchLamp") :: BasePart?
	if not porch then
		return
	end
	local l = porch:FindFirstChild("Light") :: PointLight?
	if not l then
		l = pointLight(porch, Color3.fromRGB(255, 200, 130), 1, 12)
		l.Shadows = false
	end
	l.Enabled = on
	porch.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	porch.Color = if on then porch:GetAttribute("OnColor") else Color3.fromRGB(120, 110, 90)
end

-- Build the scene `name` inside house `i` (a "Stop<i>" folder under `street`).
function HouseScenes.Apply(street: Instance, i: number, name: string?)
	local hf = street:FindFirstChild("Stop" .. i)
	if not hf then
		return
	end
	local scene = hf:FindFirstChild("Scene")
	if scene then
		scene:Destroy()
	end
	scene = Instance.new("Folder")
	scene.Name = "Scene"
	scene:SetAttribute("Name", name or "dark")
	local glass = hf:FindFirstChild("WindowGlass") :: BasePart
	if glass then
		glass.Color = glass:GetAttribute("BaseColor") or glass.Color
		glass.Transparency = glass:GetAttribute("BaseTransparency") or glass.Transparency
	end
	local h = Layout.HouseCF(i)
	local build = SCENES[name or "dark"] or SCENES.dark
	build(builder(h, scene), { I = i, H = h, Folder = scene, Glass = glass })
	setPorch(hf, LIGHT_SCENES[name or "dark"] == true)
	scene.Parent = hf
end

function HouseScenes.ApplyDay(street: Instance, dayCfg)
	for i, stop in dayCfg.Stops do
		HouseScenes.Apply(street, i, stop.Scene)
	end
end

return HouseScenes
