-- FindModels: builds pickups (bags, bins, fake shadows) at the curb and their
-- variants behind the quarantine glass. Behaviour lives on tags/attributes that
-- the client animates:
--   GM_LivingShadow  shadow part that moves (attributes Pivot, Length)
--   GM_Beeper        bag that imitates the reverse beeper (Active, Source, Range)
--   GM_Duplicator    bag in the window that doubles when you come close
--   GM_Emitter       bag that repeats a sound (Active, Sound, Text, Source, Range, Interval)
--   GM_Radiant       bag with a faint green glow now and then
--   GM_Cold          bag that makes the headlamp stutter (Range)
local CollectionService = game:GetService("CollectionService")

local FindModels = {}

local EMITTERS = {
	squeak = { Sound = "Squeak", Text = "[Rubber squeaking — from %s]", Interval = 5, Range = 30 },
	radio = { Sound = "Static", Text = "[Radio static — from %s. A voice reads out a house number.]", Interval = 6, Range = 40 },
	knock = { Sound = "Lock", Text = "[Knocking — from inside %s]", Interval = 3.5, Range = 24 },
}

local function makeEmitter(bag: BasePart, variant: string, source: string, active: boolean)
	local e = EMITTERS[variant]
	bag:SetAttribute("Active", active)
	bag:SetAttribute("Sound", e.Sound)
	bag:SetAttribute("Text", e.Text)
	bag:SetAttribute("Source", source)
	bag:SetAttribute("Interval", e.Interval)
	bag:SetAttribute("Range", e.Range)
	CollectionService:AddTag(bag, "GM_Emitter")
end

local function makeRadiant(bag: BasePart)
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Color = Color3.fromRGB(120, 255, 90)
	glow.Range = 6
	glow.Brightness = 0
	glow.Shadows = false
	glow.Parent = bag
	CollectionService:AddTag(bag, "GM_Radiant")
end

-- Cold spot: a faint pale mist creeping off the bag (built-in smoke texture).
local function coldMist(bag: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "ColdMist"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(200, 225, 255))
	e.LightEmission = 0.15
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.82), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(2.5, 4)
	e.Rate = 3
	e.Speed = NumberRange.new(0.3, 0.8)
	e.SpreadAngle = Vector2.new(180, 30)
	e.Acceleration = Vector3.new(0, -0.15, 0)
	e.RotSpeed = NumberRange.new(-15, 15)
	e.Parent = bag
end

local BAG_COLOR = Color3.fromRGB(24, 24, 27)

local function newPart(parent, name, size, cf, color, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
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

local function sphereMesh(p)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
end

-- A tied garbage bag standing on `base` (bottom centre). All bags are identical.
function FindModels.Bag(base: CFrame, parent: Instance?)
	local model = Instance.new("Model")
	model.Name = "Bag"
	local bag = newPart(model, "Bag", Vector3.new(2.3, 2.7, 2.1), base * CFrame.new(0, 1.35, 0), BAG_COLOR, {
		CanCollide = false,
		CastShadow = false,
		Reflectance = 0.06,
	})
	sphereMesh(bag)
	local knot = newPart(model, "Knot", Vector3.new(0.6, 0.75, 0.6), base * CFrame.new(0, 2.85, 0), BAG_COLOR, {
		CanCollide = false,
		CastShadow = false,
	})
	sphereMesh(knot)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = bag
	weld.Part1 = knot
	weld.Parent = bag
	model.PrimaryPart = bag
	model.Parent = parent
	return model, bag
end

-- Flat elliptic shadow. `pivot` sits at the bag's base; its local +Z points away from the light.
function FindModels.Shadow(pivot: CFrame, length: number, width: number, parent: Instance?)
	local s = newPart(parent, "Shadow", Vector3.new(width, 0.05, length), pivot * CFrame.new(0, 0.04, length / 2 - 0.4), Color3.new(0, 0, 0), {
		Transparency = 0.3,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	sphereMesh(s)
	s:SetAttribute("Pivot", pivot)
	s:SetAttribute("Length", length)
	return s
end

-- Wheelie bin with its lid open; `base` = bottom centre, local -Z towards the street.
function FindModels.Bin(base: CFrame, parent: Instance?)
	local m = Instance.new("Model")
	m.Name = "Bin"
	local green = Color3.fromRGB(32, 66, 42)
	newPart(m, "Body", Vector3.new(2.8, 3.8, 2.8), base * CFrame.new(0, 1.9, 0), green)
	newPart(m, "Rim", Vector3.new(3.05, 0.25, 3.05), base * CFrame.new(0, 3.85, 0), Color3.fromRGB(22, 46, 30))
	local hinge = base * CFrame.new(0, 3.95, 1.5)
	newPart(m, "Lid", Vector3.new(3.05, 0.2, 3.05), hinge * CFrame.Angles(math.rad(100), 0, 0) * CFrame.new(0, 0, -1.5), green)
	for _, x in { -1.1, 1.1 } do
		newPart(m, "Wheel", Vector3.new(0.4, 0.9, 0.9), base * CFrame.new(x, 0.45, 1.3), Color3.fromRGB(20, 20, 20), {
			Shape = Enum.PartType.Cylinder,
		})
	end
	m.Parent = parent
	return m
end

-- Four thin legs under a bag (the runner). Welded, so they come along when carried.
local function addLegs(model: Model, bag: BasePart, base: CFrame)
	for k, a in { 45, 135, 225, 315 } do
		local r = math.rad(a)
		local leg = newPart(model, "Leg", Vector3.new(0.14, 1.5, 0.14), base * CFrame.new(math.cos(r) * 0.9, 0.55, math.sin(r) * 0.9) * CFrame.Angles(math.sin(r) * 0.5, 0, -math.cos(r) * 0.5), Color3.fromRGB(14, 14, 16), {
			CanCollide = false,
			CanTouch = false,
		})
		local w = Instance.new("WeldConstraint")
		w.Part0 = bag
		w.Part1 = leg
		w.Parent = leg
		local _ = k
	end
end

-- Spawn the pickup for one stop (or an extra pickup). Returns a record the server keeps.
-- stopCfg.Stuck: jammed lid (long hold, knocking inside). stopCfg.Fragile: tears if the
-- carrier jumps.
function FindModels.Spawn(stop: number, stopCfg, entry, base: CFrame, lampPos: Vector3, parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Stop" .. stop
	folder.Parent = parent

	local rec = { Stop = stop, FindId = stopCfg.Find, Entry = entry, Folder = folder }
	local bagBase = base
	if stopCfg.Container == "bin" then
		rec.Bin = FindModels.Bin(base, folder)
		bagBase = base * CFrame.new(0, 2.4, 0)
	else
		-- Curb bags get a shadow cast by the street lamp, so a still one can be compared to a moving one.
		local flatLamp = Vector3.new(lampPos.X, base.Position.Y, lampPos.Z)
		local pivot = CFrame.lookAt(base.Position, flatLamp)
		rec.Shadow = FindModels.Shadow(pivot, 4.6, 2.1, folder)
	end
	rec.BagBase = bagBase
	if entry.Variant == "runner" then
		-- Stands on its legs: the bag sits higher.
		bagBase = bagBase * CFrame.new(0, 0.9, 0)
		rec.BagBase = bagBase
	end
	rec.Model, rec.Bag = FindModels.Bag(bagBase, folder)
	rec.Bag:SetAttribute("Stop", stop)
	if entry.Variant == "runner" then
		addLegs(rec.Model, rec.Bag, bagBase * CFrame.new(0, -0.9, 0))
	end
	rec.Fragile = stopCfg.Fragile == true
	if stopCfg.Stuck and rec.Bin then
		-- Something knocks from inside the jammed bin.
		local knocker = newPart(folder, "Knocker", Vector3.new(0.4, 0.4, 0.4), base * CFrame.new(0, 2, 0), Color3.new(0, 0, 0), { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		makeEmitter(knocker, "knock", "the jammed bin", true)
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickupPrompt"
	prompt.ActionText = "Pick up"
	prompt.ObjectText = if stopCfg.Fragile then "Soggy bag — don't jump" elseif stopCfg.Container == "bin" then "Bag in the bin" else "Garbage bag"
	prompt.HoldDuration = 0.3
	if stopCfg.Stuck then
		prompt.ActionText = "Pry open"
		prompt.ObjectText = "Jammed bin lid"
		prompt.HoldDuration = 2.6
	end
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = rec.Bag
	rec.Prompt = prompt

	if entry.Variant == "shadow" and rec.Shadow then
		CollectionService:AddTag(rec.Shadow, "GM_LivingShadow")
	elseif entry.Variant == "beeper" then
		rec.Bag:SetAttribute("Active", false)
		rec.Bag:SetAttribute("Source", "the bin at the curb")
		CollectionService:AddTag(rec.Bag, "GM_Beeper")
	elseif EMITTERS[entry.Variant] then
		makeEmitter(rec.Bag, entry.Variant, if stopCfg.Container == "bin" then "the bin at the curb" else "the bag at the curb", false)
	elseif entry.Variant == "radioactive" then
		makeRadiant(rec.Bag)
	elseif entry.Variant == "cold" then
		rec.Bag:SetAttribute("Range", 11)
		CollectionService:AddTag(rec.Bag, "GM_Cold")
		coldMist(rec.Bag)
	end
	return rec
end

-- The doubled bag: an identical bag stays in the bin after lifting it.
function FindModels.CopyInPlace(rec)
	local copy = FindModels.Bag(rec.BagBase, rec.Folder)
	copy.Name = "Bag"
	return copy
end

-- Weld the bag in front of the carrier, between the outstretched arms. A heavy bag hangs lower.
function FindModels.Attach(rec, root: BasePart, heavy: boolean?)
	local model = rec.Model
	model:PivotTo(root.CFrame * (if heavy then CFrame.new(0, -1.3, -1.9) else CFrame.new(0, -0.6, -2.1)))
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
		end
	end
	local weld = Instance.new("WeldConstraint")
	weld.Name = "CarryWeld"
	weld.Part0 = root
	weld.Part1 = rec.Bag
	weld.Parent = rec.Bag
end

function FindModels.Detach(rec)
	if not rec.Model or not rec.Model.Parent then
		return
	end
	local weld = rec.Bag:FindFirstChild("CarryWeld")
	if weld then
		weld:Destroy()
	end
	for _, p in rec.Model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
end

function FindModels.ReturnToBase(rec)
	FindModels.Detach(rec)
	if rec.Model and rec.Model.Parent then
		rec.Model:PivotTo(rec.BagBase * CFrame.new(0, 1.35, 0))
	end
	if rec.Copy then
		rec.Copy:Destroy()
		rec.Copy = nil
	end
	if rec.Shadow then
		rec.Shadow.Transparency = 0.3
	end
end

-- What a secured find looks like behind the quarantine glass.
function FindModels.WindowItem(variant: string, base: CFrame, parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Item_" .. variant
	folder.Parent = parent
	local _, bag = FindModels.Bag(base, folder)
	if variant == "shadow" then
		local pivot = base * CFrame.Angles(0, math.rad(200), 0)
		local s = FindModels.Shadow(pivot, 3, 1.8, folder)
		CollectionService:AddTag(s, "GM_LivingShadow")
	elseif variant == "beeper" then
		bag:SetAttribute("Active", true)
		bag:SetAttribute("Source", "behind the quarantine glass")
		bag:SetAttribute("Range", 30)
		bag:SetAttribute("Interval", 7)
		CollectionService:AddTag(bag, "GM_Beeper")
	elseif variant == "duplicate" then
		CollectionService:AddTag(bag, "GM_Duplicator")
	elseif EMITTERS[variant] then
		makeEmitter(bag, variant, "behind the quarantine glass", true)
		bag:SetAttribute("Range", 26)
		bag:SetAttribute("Interval", 8)
	elseif variant == "radioactive" then
		makeRadiant(bag)
	elseif variant == "cold" then
		bag:SetAttribute("Range", 7)
		CollectionService:AddTag(bag, "GM_Cold")
		coldMist(bag)
	elseif variant == "heavy" then
		-- It sags on the shelf as if it held two loads (anchored here, so drop the knot weld first).
		local weld = bag:FindFirstChildOfClass("WeldConstraint")
		if weld then
			weld:Destroy()
		end
		bag.Size = Vector3.new(2.9, 2.0, 2.6)
		bag.CFrame = base * CFrame.new(0, 1.0, 0)
		local knot = bag.Parent:FindFirstChild("Knot")
		if knot then
			knot.CFrame = base * CFrame.new(0, 2.15, 0)
		end
	end
	return folder
end

---------------------------------------------------------------- true forms
-- What a pickup really was, revealed overnight behind the quarantine glass (and what
-- escapes from the compactor). `base` = floor centre, local -Z facing the viewer.
-- Animated on the client through tags: GM_Float (bob), GM_Pulse (breathe),
-- GM_TVFlicker (static), GM_SickLight (green pulse), GM_RedBlink (blinking eye).
local TRUE_NAMES = {
	normal = "JUST TRASH",
	squeak = "JUST TRASH",
	shadow = "GHOST",
	cold = "FROST WRAITH",
	beeper = "MIMIC",
	radio = "STATIC HEAD",
	duplicate = "DOPPELGANGER",
	heavy = "FLESH MASS",
	radioactive = "TOXIC WASTE",
	runner = "SCUTTLER",
}

function FindModels.TrueFormName(variant: string): string
	return TRUE_NAMES[variant] or "UNKNOWN"
end

local function glowLight(p: BasePart, color: Color3, brightness: number, range: number)
	local l = Instance.new("PointLight")
	l.Name = "Light"
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = p
	return l
end

local function sparkleEmitter(p: BasePart, color: Color3, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.6
	e.Size = NumberSequence.new(0.25, 0)
	e.Lifetime = NumberRange.new(1, 2)
	e.Rate = rate
	e.Speed = NumberRange.new(0.6, 1.4)
	e.SpreadAngle = Vector2.new(25, 25)
	e.Parent = p
	return e
end

function FindModels.TrueForm(variant: string, base: CFrame, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "TrueForm_" .. variant
	local function p(name, size, x, y, z, color, props)
		return newPart(m, name, size, base * CFrame.new(x, y, z), color, props)
	end
	local function ball(name, d, x, y, z, color, props)
		local b = p(name, Vector3.new(d, d, d), x, y, z, color, props)
		b.Shape = Enum.PartType.Ball
		return b
	end
	local function eyes(head: BasePart, color: Color3, glow: boolean, spread: number?)
		for _, ex in { -(spread or 0.22), spread or 0.22 } do
			local e = newPart(m, "Eye", Vector3.new(0.2, 0.26, 0.05), head.CFrame * CFrame.new(ex, 0.08, -head.Size.Z / 2 - 0.02), color, {
				Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
			e.Parent = m
		end
	end
	local nc = { CanCollide = false }

	if variant == "shadow" then
		-- A ghost: a pale shimmering figure hanging in the air, hollow black eyes.
		local pale = Color3.fromRGB(200, 215, 235)
		local ff = { Material = Enum.Material.ForceField, CanCollide = false }
		p("Robe", Vector3.new(1.7, 2.6, 1), 0, 2.4, 0, pale, ff)
		p("Hem", Vector3.new(2.1, 0.9, 1.3), 0, 1.1, 0, pale, ff)
		for _, sx in { -1.05, 1.05 } do
			p("Arm", Vector3.new(0.45, 2.2, 0.5), sx, 2.5, -0.2, pale, ff)
		end
		local head = ball("Head", 1.2, 0, 4.15, 0, pale, ff)
		eyes(head, Color3.new(0, 0, 0), false, 0.25)
		glowLight(head, Color3.fromRGB(170, 200, 255), 1, 10)
		CollectionService:AddTag(m, "GM_Float")
	elseif variant == "cold" then
		-- A frost wraith: tall, thin, all ice, arms down to the floor, white eyes.
		local ice = Color3.fromRGB(190, 220, 245)
		local mat = { Material = Enum.Material.Ice, CanCollide = false }
		for _, sx in { -0.3, 0.3 } do
			p("Leg", Vector3.new(0.35, 2, 0.35), sx, 1, 0, ice, mat)
		end
		p("Body", Vector3.new(0.9, 2, 0.6), 0, 3, 0, ice, mat)
		for _, sx in { -0.65, 0.65 } do
			p("Arm", Vector3.new(0.25, 3.4, 0.25), sx, 2.4, -0.15, ice, mat)
		end
		local head = p("Head", Vector3.new(0.7, 0.9, 0.7), 0, 4.45, 0, ice, mat)
		eyes(head, Color3.new(1, 1, 1), true, 0.15)
		for k = -2, 2 do
			p("Icicle", Vector3.new(0.18, 0.7, 0.18), k * 0.8, 4.8, 0.6, ice, mat)
		end
		coldMist(p("MistSource", Vector3.new(0.2, 0.2, 0.2), 0, 1, 0, ice, { Transparency = 1, CanCollide = false }))
	elseif variant == "beeper" then
		-- A mimic: the wheelie bin had teeth all along. One red eye blinks like a reverse light.
		local green = Color3.fromRGB(32, 66, 42)
		p("Body", Vector3.new(2.6, 2.8, 2.4), 0, 1.4, 0, green)
		p("Lid", Vector3.new(2.8, 0.25, 2.6), 0, 3.3, 0.6, green, nc).CFrame = base * CFrame.new(0, 3.3, 0.4) * CFrame.Angles(math.rad(-25), 0, 0)
		p("Mouth", Vector3.new(2.2, 0.8, 0.1), 0, 2.4, -1.22, Color3.new(0, 0, 0), nc)
		for k = -4, 4 do
			p("Tooth", Vector3.new(0.18, 0.3, 0.08), k * 0.24, 2.7, -1.25, Color3.fromRGB(230, 225, 200), nc)
			p("Tooth", Vector3.new(0.18, 0.3, 0.08), k * 0.24 + 0.12, 2.1, -1.25, Color3.fromRGB(230, 225, 200), nc)
		end
		local eye = p("Eye", Vector3.new(0.4, 0.4, 0.08), 0.8, 1.4, -1.24, Color3.fromRGB(255, 40, 30), { Material = Enum.Material.Neon, CanCollide = false })
		glowLight(eye, Color3.fromRGB(255, 50, 40), 1.2, 8)
		CollectionService:AddTag(eye, "GM_RedBlink")
	elseif variant == "radio" then
		-- A static head: a thin figure whose head is a TV showing snow.
		local cloth = Color3.fromRGB(40, 40, 46)
		for _, sx in { -0.4, 0.4 } do
			p("Leg", Vector3.new(0.5, 2.2, 0.5), sx, 1.1, 0, cloth)
		end
		p("Torso", Vector3.new(1.5, 1.8, 0.7), 0, 3.1, 0, cloth)
		for _, sx in { -0.95, 0.95 } do
			p("Arm", Vector3.new(0.4, 2, 0.45), sx, 3, 0, cloth)
		end
		p("TV", Vector3.new(1.6, 1.2, 1.2), 0, 4.6, 0.1, Color3.fromRGB(26, 26, 28))
		local screen = p("Screen", Vector3.new(1.3, 0.95, 0.05), 0, 4.6, -0.52, Color3.fromRGB(200, 200, 200), { Material = Enum.Material.Neon, CanCollide = false })
		glowLight(screen, Color3.fromRGB(200, 200, 210), 1.4, 9)
		screen:SetAttribute("Mode", "static")
		CollectionService:AddTag(screen, "GM_TVFlicker")
	elseif variant == "duplicate" then
		-- A doppelganger: a sanitation worker in your uniform. It has no face.
		local orange = Color3.fromRGB(214, 110, 32)
		local skin = Color3.fromRGB(214, 190, 170)
		for _, sx in { -0.4, 0.4 } do
			p("Leg", Vector3.new(0.65, 2.3, 0.7), sx, 1.15, 0, Color3.fromRGB(40, 44, 60))
		end
		p("Torso", Vector3.new(1.7, 2.1, 0.85), 0, 3.35, 0, orange)
		p("Stripe", Vector3.new(1.72, 0.2, 0.87), 0, 3.0, 0, Color3.fromRGB(220, 220, 210), { Material = Enum.Material.Neon, CanCollide = false })
		p("Stripe", Vector3.new(1.72, 0.2, 0.87), 0, 3.6, 0, Color3.fromRGB(220, 220, 210), { Material = Enum.Material.Neon, CanCollide = false })
		for _, sx in { -1.15, 1.15 } do
			p("Arm", Vector3.new(0.55, 2.1, 0.6), sx, 3.3, 0, orange)
		end
		local head = p("Head", Vector3.new(1.1, 1.15, 1.1), 0, 4.95, 0, skin)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Head
		mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
		mesh.Parent = head
	elseif variant == "heavy" then
		-- A flesh mass: what weighed twice as much. It breathes.
		local flesh = { Color3.fromRGB(176, 96, 96), Color3.fromRGB(150, 70, 76), Color3.fromRGB(190, 120, 110) }
		local spots = { { 0, 1.1, 0, 2.2 }, { -0.9, 0.8, 0.3, 1.5 }, { 0.9, 0.9, -0.2, 1.6 }, { 0.2, 2.2, 0.1, 1.4 }, { -0.4, 1.9, -0.6, 1 }, { 0.7, 1.8, 0.6, 1.1 } }
		for k, s in spots do
			local b = ball("Lump", s[4], s[1], s[2], s[3], flesh[(k - 1) % #flesh + 1], { Material = Enum.Material.SmoothPlastic, Reflectance = 0.08 })
			b:SetAttribute("BaseSize", b.Size)
			CollectionService:AddTag(b, "GM_Pulse")
		end
		local eye = ball("Eye", 0.45, 0.35, 2.4, -0.55, Color3.fromRGB(240, 235, 200))
		ball("Pupil", 0.2, 0.38, 2.42, -0.76, Color3.new(0, 0, 0))
		local _ = eye
	elseif variant == "radioactive" then
		-- Toxic waste: a leaking drum, a glowing pool, bubbles rising.
		local drum = p("Drum", Vector3.new(3, 1.9, 1.9), 0, 1.5, 0.2, Color3.fromRGB(190, 160, 40), { Shape = Enum.PartType.Cylinder })
		drum.CFrame = base * CFrame.new(0, 1.5, 0.2) * CFrame.Angles(0, 0, math.rad(90))
		local band = p("Band", Vector3.new(0.2, 2, 2), 0, 1.5, 0.2, Color3.fromRGB(40, 40, 40), { Shape = Enum.PartType.Cylinder, CanCollide = false })
		band.CFrame = base * CFrame.new(0, 2.1, 0.2) * CFrame.Angles(0, 0, math.rad(90))
		local pool = p("Ooze", Vector3.new(0.1, 3, 3.6), 0, 0.06, -0.3, Color3.fromRGB(110, 255, 80), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, CanCollide = false })
		pool.CFrame = base * CFrame.new(0, 0.06, -0.3) * CFrame.Angles(0, 0, math.rad(90))
		p("Drip", Vector3.new(0.3, 1.1, 0.3), 0.5, 1.2, -0.75, Color3.fromRGB(110, 255, 80), { Material = Enum.Material.Neon, CanCollide = false })
		local l = glowLight(pool, Color3.fromRGB(120, 255, 90), 1.6, 12)
		local _ = l
		CollectionService:AddTag(pool, "GM_SickLight")
		sparkleEmitter(pool, Color3.fromRGB(150, 255, 110), 4)
	elseif variant == "runner" then
		-- A scuttler: a body like a split bag on six long jointed legs, a cluster of red eyes.
		local black = Color3.fromRGB(16, 16, 18)
		local body = ball("Body", 2.2, 0, 2.2, 0, black, { Reflectance = 0.08 })
		for k = 0, 5 do
			local a = math.rad(k * 60 + 30)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local knee = Vector3.new(0, 2.2, 0) + dir * 1.6 + Vector3.new(0, 0.9, 0)
			local foot = dir * 2.2
			local upper = (knee - Vector3.new(0, 2.2, 0))
			local lower = (foot - knee)
			local u = newPart(m, "Leg", Vector3.new(0.16, 0.16, upper.Magnitude), base * CFrame.lookAt(Vector3.new(0, 2.2, 0) + upper / 2, knee), black, nc)
			local l = newPart(m, "Leg", Vector3.new(0.12, 0.12, lower.Magnitude), base * CFrame.lookAt(knee + lower / 2, foot), black, nc)
			local _ = u
			local _ = l
		end
		for k = 0, 5 do
			local e = newPart(m, "Eye", Vector3.new(0.16, 0.16, 0.05), body.CFrame * CFrame.new(-0.5 + (k % 3) * 0.5, 0.2 + math.floor(k / 3) * 0.3, -1.08), Color3.fromRGB(255, 40, 30), { Material = Enum.Material.Neon, CanCollide = false })
			local _ = e
		end
		CollectionService:AddTag(m, "GM_Float")
	else
		-- Just trash: the bag split open. Nothing was ever wrong with it.
		p("Torn", Vector3.new(2.4, 0.6, 2), 0, 0.3, 0, BAG_COLOR, { Reflectance = 0.06 })
		local can = p("Can", Vector3.new(0.9, 0.5, 0.5), 0.9, 0.25, -0.6, Color3.fromRGB(180, 40, 40), { Shape = Enum.PartType.Cylinder })
		local _ = can
		p("Paper", Vector3.new(0.8, 0.05, 1), -0.8, 0.62, -0.5, Color3.fromRGB(230, 228, 220), nc)
		p("Peel", Vector3.new(0.9, 0.2, 0.3), -0.2, 0.68, -0.9, Color3.fromRGB(230, 200, 60), nc)
	end
	m.Parent = parent
	m:SetAttribute("BaseCF", m:GetPivot())
	return m
end

return FindModels
