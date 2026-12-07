-- WorldBuilder: static level geometry from simple Studio parts (depot, unloading bay,
-- quarantine window, Hollow Lane with ten hollow houses and a roundabout, the truck)
-- plus night lighting. What is inside the houses is built per day by HouseScenes.
-- Built once into Workspace.GarbageManWorld; rebuilt only if BUILD_VERSION changes.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage:WaitForChild("GarbageMan"):WaitForChild("Shared"):WaitForChild("Layout"))
local P = Layout.P

local WorldBuilder = {}
local WORLD_NAME = "GarbageManWorld"
local BUILD_VERSION = 18

local C = {
	Asphalt = Color3.fromRGB(34, 34, 37),
	Concrete = Color3.fromRGB(74, 74, 76),
	Sidewalk = Color3.fromRGB(92, 92, 95),
	Grass = Color3.fromRGB(26, 38, 24),
	Line = Color3.fromRGB(200, 170, 60),
	Fence = Color3.fromRGB(70, 75, 78),
	Wall = Color3.fromRGB(92, 88, 80),
	Dark = Color3.fromRGB(18, 18, 20),
	Lamp = Color3.fromRGB(255, 196, 130),
	Truck = Color3.fromRGB(236, 234, 226), -- white cab
	TruckRed = Color3.fromRGB(186, 30, 30), -- lower cab panels, stripes
	TruckBox = Color3.fromRGB(232, 232, 226), -- white box
	Hazard = Color3.fromRGB(220, 178, 40),
}

-- The company: name and lettering on the truck, logo on the truck and in the depot.
-- (The user's own "Bag Busters" brand, chosen knowing the film-parody trademark risk.)
local COMPANY = { "BAG", "BUSTERS" }
local TAGLINE = "PARANORMAL WASTE REMOVAL · NIGHT SHIFT"
local UNIT = "UNIT 13"

local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function part(parent, name, size, cf, color, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	if props and props.Shape then
		p.Shape = props.Shape
	end
	p.Size = size
	p.CFrame = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			if k ~= "Shape" then
				(p :: any)[k] = v
			end
		end
	end
	p.Parent = parent
	return p
end

local function label(p, face, text, color, font)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "Label"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = font or Enum.Font.GothamBlack
	t.TextColor3 = color
	t.Parent = gui
	gui.Parent = p
	return t
end

local function facing(pos: Vector3, dir: Vector3)
	return CFrame.lookAt(pos, pos + dir)
end

-- Thin sign whose Front face points along `dir`. `target` makes it a number plate.
local function plate(parent, name, size, pos, dir, bg, text, textColor, target, font)
	local p = part(parent, name, size, facing(pos, dir), bg, { CanCollide = false, CastShadow = false })
	label(p, Enum.NormalId.Front, text, textColor, font)
	if target then
		p:SetAttribute("Target", target)
		p:SetAttribute("NormalColor", textColor)
		CollectionService:AddTag(p, "GM_NumberPlate")
	end
	return p
end

local function light(p, class, props)
	local l = Instance.new(class)
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = p
	return l
end

local function prompt(parent, name, action, object, key, hold, dist)
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = key or Enum.KeyCode.E
	pp.GamepadKeyCode = if key == Enum.KeyCode.F then Enum.KeyCode.ButtonY else Enum.KeyCode.ButtonX
	pp.HoldDuration = hold
	pp.MaxActivationDistance = dist
	pp.RequiresLineOfSight = false
	pp.Enabled = false
	pp.Parent = parent
	return pp
end

---------------------------------------------------------------- company logo
-- The "Bag Busters" logo drawn from GUI frames (no uploaded image needed): a yellow ring
-- with a black outline around a cream disc, a black tied garbage bag, a yellow slash
-- across it, and a black banner with the name. Fills `parent` as a square.
local LOGO_YELLOW = Color3.fromRGB(250, 204, 21)
local LOGO_CREAM = Color3.fromRGB(247, 236, 218)
local LOGO_BLACK = Color3.fromRGB(14, 14, 14)

local function busterLogo(parent: Instance, position: UDim2, size: UDim2, anchor: Vector2?)
	local root = Instance.new("Frame")
	root.Name = "BagBustersLogo"
	root.BackgroundTransparency = 1
	root.AnchorPoint = anchor or Vector2.zero
	root.Position = position
	root.Size = size
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = root
	local function shape(name, x, y, w, h, color, z, corner, rotation)
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Rotation = rotation or 0
		if corner then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(corner, 0)
			c.Parent = f
		end
		f.Parent = root
		return f
	end
	-- Ring: black edge, yellow band, thin black line, cream field.
	local cx, cy = 0.5, 0.43
	shape("Edge", cx, cy, 0.86, 0.86, LOGO_BLACK, 1, 0.5)
	shape("Ring", cx, cy, 0.82, 0.82, LOGO_YELLOW, 2, 0.5)
	shape("Line", cx, cy, 0.66, 0.66, LOGO_BLACK, 3, 0.5)
	shape("Field", cx, cy, 0.64, 0.64, LOGO_CREAM, 4, 0.5)
	-- Tied garbage bag
	shape("BagBody", 0.5, 0.5, 0.36, 0.33, LOGO_BLACK, 5, 0.32)
	shape("BagShoulder", 0.5, 0.37, 0.24, 0.16, LOGO_BLACK, 5, 0.45)
	shape("BagNeck", 0.5, 0.29, 0.08, 0.06, LOGO_BLACK, 5, 0.3)
	shape("BagTie", 0.5, 0.285, 0.09, 0.014, LOGO_CREAM, 6, 0.5)
	shape("BagEarL", 0.47, 0.235, 0.05, 0.1, LOGO_BLACK, 5, 0.5, -28)
	shape("BagEarR", 0.53, 0.235, 0.05, 0.1, LOGO_BLACK, 5, 0.5, 28)
	-- Slash from top left to bottom right, outlined in black
	shape("SlashEdge", cx, cy, 0.66, 0.1, LOGO_BLACK, 7, nil, 45)
	shape("Slash", cx, cy, 0.66, 0.075, LOGO_YELLOW, 8, nil, 45)
	-- Name banner
	local banner = shape("Banner", 0.5, 0.875, 0.97, 0.2, LOGO_BLACK, 9, 0.22)
	local t = Instance.new("TextLabel")
	t.Name = "Name"
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.52)
	t.Size = UDim2.fromScale(0.92, 0.82)
	t.BackgroundTransparency = 1
	t.Text = table.concat(COMPANY, " ")
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = LOGO_CREAM
	t.ZIndex = 10
	t.Parent = banner
	root.Parent = parent
	return root
end

-- A square sign carrying the logo on its Front face, pointing along `dir`.
local function logoSign(parent, name, size: number, pos: Vector3, dir: Vector3)
	local p = part(parent, name, Vector3.new(size, size, 0.15), facing(pos, dir), Color3.fromRGB(240, 240, 236), { CanCollide = false, CastShadow = false, Transparency = 1 })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Logo"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 1
	busterLogo(gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	gui.Parent = p
	return p
end

---------------------------------------------------------------- lighting
local function setupLighting()
	Lighting.ClockTime = 0.5
	Lighting.Brightness = 0.6
	Lighting.Ambient = Color3.fromRGB(40, 42, 54)
	Lighting.OutdoorAmbient = Color3.fromRGB(72, 76, 98)
	Lighting.EnvironmentDiffuseScale = 0.2
	Lighting.EnvironmentSpecularScale = 0.2
	Lighting.FogColor = Color3.fromRGB(12, 14, 20)
	Lighting.FogStart = 40
	Lighting.FogEnd = 240
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.38
	atmo.Offset = 0.1
	atmo.Color = Color3.fromRGB(24, 26, 34)
	atmo.Decay = Color3.fromRGB(10, 10, 16)
	atmo.Glare = 0
	atmo.Haze = 1.4
	atmo.Parent = Lighting
	-- New lighting system (Technology is gone): "Realistic" keeps hard, long shadows and a
	-- steep light falloff, so lamps make islands of light in the dark. Not every client
	-- build may know these properties yet, hence the pcalls.
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Realistic
	end)
	pcall(function()
		(Lighting :: any).PrioritizeLightingQuality = true
	end)
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.15
	Lighting.ExposureCompensation = -0.25
	local function effect(class, name)
		local e = Lighting:FindFirstChild(name) or Lighting:FindFirstChildOfClass(class) or Instance.new(class)
		e.Name = name
		e.Parent = Lighting
		return e
	end
	-- Cold, washed-out grade with a bit more contrast.
	local grade = effect("ColorCorrectionEffect", "GM_Grade")
	grade.Brightness = -0.03
	grade.Contrast = 0.18
	grade.Saturation = -0.35
	grade.TintColor = Color3.fromRGB(205, 214, 235)
	-- Only really bright things (neon lamps, beacons) bloom.
	local bloom = effect("BloomEffect", "Bloom")
	bloom.Intensity = 0.6
	bloom.Size = 24
	bloom.Threshold = 1.6
	-- No sun at night; a touch of far blur makes the dark end of the street murky.
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Enabled = false
	end
	local dof = effect("DepthOfFieldEffect", "DepthOfField")
	dof.FarIntensity = 0.12
	dof.FocusDistance = 30
	dof.InFocusRadius = 45
	dof.NearIntensity = 0
end

---------------------------------------------------------------- depot
local function buildDepot(root, day)
	local f = folder(root, "Depot")
	part(f, "Yard", Vector3.new(100, 1, 72), P(5, -0.45, -12), C.Concrete, { Material = Enum.Material.Concrete })

	local fenceProps = { Material = Enum.Material.DiamondPlate, Transparency = 0.2 }
	part(f, "FenceWest", Vector3.new(0.4, 6, 72), P(-45, 3, -12), C.Fence, fenceProps)
	part(f, "FenceEast", Vector3.new(0.4, 6, 72), P(55, 3, -12), C.Fence, fenceProps)
	part(f, "FenceSouth", Vector3.new(100, 6, 0.4), P(5, 3, -48), C.Fence, fenceProps)
	part(f, "FenceNorthW", Vector3.new(35, 6, 0.4), P(-27.5, 3, 24), C.Fence, fenceProps)
	part(f, "FenceNorthE", Vector3.new(45, 6, 0.4), P(32.5, 3, 24), C.Fence, fenceProps)
	part(f, "GatePostW", Vector3.new(1, 8, 1), P(-10.5, 4, 24), C.Fence)
	part(f, "GatePostE", Vector3.new(1, 8, 1), P(10.5, 4, 24), C.Fence)
	plate(f, "StreetSign", Vector3.new(7, 1.4, 0.2), P(15, 7.2, 23.7), -Vector3.zAxis, Color3.fromRGB(30, 70, 40), "HOLLOW LANE →", Color3.fromRGB(230, 230, 220))
	part(f, "StreetSignPost", Vector3.new(0.3, 7, 0.3), P(15, 3.5, 23.9), C.Fence)

	-- Unloading bay
	part(f, "BayWall", Vector3.new(36, 12, 1.2), P(4, 6, -28), C.Wall, { Material = Enum.Material.Brick })
	-- Company logo on the bay wall, lit from above.
	logoSign(f, "CompanyLogo", 7, P(-7, 6.2, -27.3), Vector3.zAxis)
	local logoLamp = part(f, "CompanyLogoLamp", Vector3.new(2.4, 0.3, 0.6), P(-7, 10.3, -27.1), Color3.fromRGB(255, 236, 190), { Material = Enum.Material.Neon, CanCollide = false })
	light(logoLamp, "SpotLight", { Face = Enum.NormalId.Bottom, Range = 12, Angle = 70, Brightness = 2, Color = Color3.fromRGB(255, 230, 190) })
	part(f, "BayLineW", Vector3.new(0.5, 0.06, 18), P(-6, 0.08, -17), C.Line, { CanCollide = false })
	part(f, "BayLineE", Vector3.new(0.5, 0.06, 18), P(6, 0.08, -17), C.Line, { CanCollide = false })
	part(f, "BayStopBar", Vector3.new(12.5, 0.06, 0.8), P(0, 0.08, -26), C.Line, { CanCollide = false })
	plate(f, "BaySign", Vector3.new(9, 3, 0.2), P(11, 8.5, -27.3), Vector3.zAxis, C.Dark, day.Bay.Label, Color3.fromRGB(240, 200, 70), "Bay")
	local flood = part(f, "BayFlood", Vector3.new(2, 0.5, 1), P(11, 11.2, -27), Color3.fromRGB(220, 225, 255), { Material = Enum.Material.Neon, CanCollide = false })
	light(flood, "PointLight", { Range = 42, Brightness = 1.2, Color = Color3.fromRGB(200, 210, 255), Shadows = true })

	-- Walkway paint from the bay to the quarantine window
	for k = 0, 4 do
		part(f, "Walkway", Vector3.new(3, 0.06, 0.6), P(11 + k * 4, 0.08, 1 - k * 2.2), Color3.fromRGB(200, 200, 200), { CanCollide = false })
	end

	-- Quarantine window (front wall at x = 30, chamber x 31..34, glass from ZMin to ZMax)
	local w = Layout.Window
	local qf = folder(f, "QuarantineWindow")
	local glassLen = w.ZMax - w.ZMin
	local wz = (w.ZMin + w.ZMax) / 2
	local blockS, blockN = w.ZMin - 3, w.ZMax + 5
	local blockLen, blockMid = blockN - blockS, (blockS + blockN) / 2
	part(qf, "Block", Vector3.new(8, 12, blockLen), P(38, 6, blockMid), C.Wall, { Material = Enum.Material.Brick })
	part(qf, "Sill", Vector3.new(1, 2, blockLen), P(30.5, 1, blockMid), C.Wall)
	part(qf, "Lintel", Vector3.new(1, 4, blockLen), P(30.5, 10, blockMid), C.Wall)
	part(qf, "PierS", Vector3.new(1, 6, 3), P(30.5, 5, w.ZMin - 1.5), C.Wall)
	part(qf, "PierN", Vector3.new(1, 6, 5), P(30.5, 5, w.ZMax + 2.5), C.Wall)
	part(qf, "Shelf", Vector3.new(3.2, 3, glassLen), P(32.6, 1.5, wz), Color3.fromRGB(150, 146, 136))
	part(qf, "Ceiling", Vector3.new(3.2, 0.4, glassLen), P(32.6, 8.2, wz), Color3.fromRGB(58, 56, 54))
	part(qf, "ChamberS", Vector3.new(3.2, 6, 0.4), P(32.6, 5, w.ZMin - 0.2), Color3.fromRGB(58, 56, 54))
	part(qf, "ChamberN", Vector3.new(3.2, 6, 0.4), P(32.6, 5, w.ZMax + 0.2), Color3.fromRGB(58, 56, 54))
	local slotWidth = glassLen / w.Slots
	for k = 1, w.Slots - 1 do
		part(qf, "Divider", Vector3.new(3.2, 5, 0.2), P(32.6, 5.5, w.ZMin + slotWidth * k), Color3.fromRGB(80, 78, 74))
	end
	part(qf, "Glass", Vector3.new(0.2, 6, glassLen), P(30.4, 5, wz), Color3.fromRGB(150, 180, 175), {
		Material = Enum.Material.Glass,
		Transparency = 0.55,
	})
	local chamberLight = part(qf, "ChamberLight", Vector3.new(1.4, 0.15, glassLen - 2), P(32.6, 7.9, wz), Color3.fromRGB(200, 225, 205), {
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	light(chamberLight, "PointLight", { Range = 16, Brightness = 1.1, Color = Color3.fromRGB(190, 230, 200), Shadows = false })
	local light2 = Instance.new("PointLight")
	light2.Range, light2.Brightness, light2.Color, light2.Shadows = 16, 1.1, Color3.fromRGB(190, 230, 200), false
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 0, glassLen / 4)
	att.Parent = chamberLight
	light2.Parent = att
	local att2 = Instance.new("Attachment")
	att2.Position = Vector3.new(0, 0, -glassLen / 4)
	att2.Parent = chamberLight
	light2:Clone().Parent = att2
	for k = 1, w.Slots do
		local z = Layout.SlotZ(k)
		plate(qf, "Placard" .. k, Vector3.new(4.1, 0.8, 0.15), P(29.9, 1.2, z), -Vector3.xAxis, C.Dark, string.format("Q%d — EMPTY", k), Color3.fromRGB(185, 195, 185), nil, Enum.Font.GothamBold)
	end
	plate(qf, "Header", Vector3.new(16, 1.8, 0.2), P(29.85, 10.8, wz), -Vector3.xAxis, C.Dark, "QUARANTINE", Color3.fromRGB(230, 80, 60))
	plate(qf, "Counter", Vector3.new(12, 1.0, 0.2), P(29.85, 8.9, wz), -Vector3.xAxis, C.Dark, "EMPTY — NOTHING SECURED", Color3.fromRGB(205, 205, 195), nil, Enum.Font.GothamBold)
	for _, lz in { wz - glassLen / 4, wz + glassLen / 4 } do
		local windowLamp = part(qf, "WindowLamp", Vector3.new(1, 0.4, 3), P(29.3, 12.2, lz), Color3.fromRGB(220, 225, 255), { Material = Enum.Material.Neon, CanCollide = false })
		light(windowLamp, "PointLight", { Range = 18, Brightness = 0.9, Color = Color3.fromRGB(200, 210, 255) })
	end
	folder(qf, "Contents")

	local clock = part(qf, "TimeClock", Vector3.new(0.8, 2.2, 1.6), Layout.TimeClock, Color3.fromRGB(50, 52, 58))
	label(clock, Enum.NormalId.Left, "TIME\nCLOCK", Color3.fromRGB(230, 200, 120), Enum.Font.GothamBold)
	prompt(clock, "ClockPrompt", "Clock out", "Time clock", Enum.KeyCode.E, 0.4, 8)

	-- Supply counter (scanner shop), west of the player start, facing the yard (+X).
	local sf = folder(f, "SupplyCounter")
	part(sf, "BackWall", Vector3.new(0.6, 9, 10), P(-21, 4.5, 8), C.Wall, { Material = Enum.Material.Brick })
	part(sf, "Awning", Vector3.new(5.4, 0.4, 10.6), P(-18.6, 8.2, 8), Color3.fromRGB(40, 70, 60))
	local counter = part(sf, "Counter", Vector3.new(2, 3.4, 7), P(-17, 1.7, 8), Color3.fromRGB(70, 66, 60), { Material = Enum.Material.WoodPlanks })
	plate(sf, "Sign", Vector3.new(8, 1.4, 0.2), P(-15.85, 9.1, 8), Vector3.xAxis, Color3.fromRGB(24, 40, 34), "SUPPLY COUNTER", Color3.fromRGB(230, 220, 170))
	plate(sf, "Status", Vector3.new(5, 0.9, 0.15), P(-15.95, 2.2, 8), Vector3.xAxis, C.Dark, "CLOSED TONIGHT", Color3.fromRGB(220, 120, 90), nil, Enum.Font.GothamBold)
	local displayColors = { Color3.fromRGB(226, 196, 40), Color3.fromRGB(90, 96, 120), Color3.fromRGB(40, 110, 120), Color3.fromRGB(150, 150, 156) }
	for k, color in displayColors do
		part(sf, "Display", Vector3.new(0.9, 0.6, 1.1), P(-17.2, 3.7, 5.4 + (k - 1) * 1.75), color, { CanCollide = false })
	end
	local shopLamp = part(sf, "Lamp", Vector3.new(1, 0.3, 3), P(-17.5, 7.85, 8), Color3.fromRGB(255, 230, 180), { Material = Enum.Material.Neon, CanCollide = false })
	light(shopLamp, "PointLight", { Range = 16, Brightness = 1, Color = Color3.fromRGB(255, 225, 170) })
	prompt(counter, "ShopPrompt", "Browse scanners", "Supply counter", Enum.KeyCode.E, 0.2, 9)

	-- Atmosphere: yard lamps, puddles, safety signs, a glow strip under the quarantine shelf.
	for _, pos in { P(-33, 0, -20), P(40, 0, 16) } do
		part(f, "YardLampPole", Vector3.new(0.6, 16, 0.6), pos + Vector3.new(0, 8, 0), Color3.fromRGB(45, 45, 48))
		local head = part(f, "YardLampHead", Vector3.new(2.2, 0.5, 1.2), pos + Vector3.new(0, 16.1, 0), Color3.fromRGB(255, 220, 170), { Material = Enum.Material.Neon, CanCollide = false })
		light(head, "PointLight", { Range = 38, Brightness = 1.1, Color = Color3.fromRGB(255, 214, 160), Shadows = false })
	end
	for _, spec in { { -8, 6, 7, 4.5 }, { 18, -14, 5, 3.5 }, { -30, 2, 6, 3 }, { 24, 12, 4, 2.5 } } do
		part(f, "Puddle", Vector3.new(0.05, spec[3], spec[4]), CFrame.new(P(spec[1], 0.06, spec[2])) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(16, 18, 22), {
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Glass,
			Reflectance = 0.35,
			Transparency = 0.15,
			CanCollide = false,
		})
	end
	plate(f, "SafetySign", Vector3.new(8, 2.2, 0.2), P(-6, 8.6, -27.3), Vector3.zAxis, Color3.fromRGB(230, 200, 40), "DAYS WITHOUT INCIDENT: 0", Color3.fromRGB(20, 20, 20))
	plate(f, "RuleSign", Vector3.new(10, 1.4, 0.2), P(-6, 5.8, -27.3), Vector3.zAxis, C.Dark, "DO NOT COMPACT WHAT YOU CANNOT NAME", Color3.fromRGB(230, 220, 200), nil, Enum.Font.GothamBold)
	local w = Layout.Window
	part(qf, "ShelfGlow", Vector3.new(0.15, 0.2, w.ZMax - w.ZMin), P(31.05, 2.95, (w.ZMin + w.ZMax) / 2), Color3.fromRGB(140, 220, 180), { Material = Enum.Material.Neon, CanCollide = false })
end

-- A second, retired truck parked at the far bay: a lights-off copy without seats or prompts.
local function buildSpareTruck(root, truck: Model)
	local spare = truck:Clone()
	spare.Name = "SpareTruck"
	for _, d in spare:GetDescendants() do
		if d:IsA("ProximityPrompt") or d:IsA("Seat") then
			d:Destroy()
		elseif d:IsA("Light") then
			d.Enabled = false
		elseif d:IsA("BasePart") and d:GetAttribute("LampColor") then
			d.Material = Enum.Material.SmoothPlastic
			d.Color = (d:GetAttribute("LampColor") :: Color3):Lerp(Color3.new(0, 0, 0), 0.7)
			d:SetAttribute("LampColor", nil)
		end
	end
	local box = spare:FindFirstChild("Box")
	if box then
		box.Color = Color3.fromRGB(150, 150, 144)
	end
	spare:PivotTo(Layout.Facing(-24, -16, Vector3.zAxis))
	spare.Parent = root
end

---------------------------------------------------------------- houses
local HOUSE_COLORS = {
	Color3.fromRGB(96, 84, 70),
	Color3.fromRGB(78, 88, 92),
	Color3.fromRGB(104, 92, 78),
	Color3.fromRGB(82, 76, 86),
	Color3.fromRGB(90, 96, 84),
	Color3.fromRGB(88, 80, 74),
	Color3.fromRGB(72, 82, 78),
	Color3.fromRGB(100, 88, 84),
	Color3.fromRGB(80, 84, 96),
	Color3.fromRGB(94, 90, 76),
}
local ROOF_COLORS = {
	Color3.fromRGB(46, 40, 40),
	Color3.fromRGB(58, 34, 30),
	Color3.fromRGB(36, 44, 52),
	Color3.fromRGB(52, 50, 44),
}
local CAR_COLORS = { Color3.fromRGB(110, 30, 30), Color3.fromRGB(40, 60, 90), Color3.fromRGB(150, 150, 140), Color3.fromRGB(40, 70, 50) }
-- House shapes, cycled along the street: a garage with a car in the drive, a porch
-- with a roof and railing, or a second storey.
local VARIANTS = { "garage", "porch", "twostory" }
-- Street lamps that flicker (client animation), by stop index.
local FLICKER_LAMPS = { [3] = true, [8] = true }
local WALLPAPERS = {
	Color3.fromRGB(176, 160, 128),
	Color3.fromRGB(150, 168, 150),
	Color3.fromRGB(170, 146, 140),
	Color3.fromRGB(140, 150, 170),
	Color3.fromRGB(180, 170, 150),
}

-- House-space layout (see Layout.HouseCF): front wall at -Z, door on the +X side.
local HOUSE = {
	W = 14, -- width (local X)
	D = 14, -- depth (local Z)
	H = 10, -- wall height
	T = 0.6, -- wall thickness
	Floor = 0.6, -- interior floor top
	Door = { X0 = 2.4, X1 = 5.6, Y0 = 0.6, Y1 = 7.6 },
	Window = { X0 = -5.6, X1 = 0.6, Y0 = 3, Y1 = 7.4 },
}
WorldBuilder.House = HOUSE

-- Wall in the local XY plane (x from -w/2..w/2, y from 0..h) with rectangular holes.
-- Splits the wall into vertical strips and fills every part of a strip that is not a hole.
local function wallWithHoles(parent, name, frame: CFrame, w, h, t, holes, color, props)
	local xs = { -w / 2, w / 2 }
	for _, hole in holes do
		table.insert(xs, hole.X0)
		table.insert(xs, hole.X1)
	end
	table.sort(xs)
	for k = 1, #xs - 1 do
		local x0, x1 = xs[k], xs[k + 1]
		if x1 - x0 > 0.01 then
			local cuts = {}
			for _, hole in holes do
				if hole.X0 <= x0 + 0.001 and hole.X1 >= x1 - 0.001 then
					table.insert(cuts, { hole.Y0, hole.Y1 })
				end
			end
			table.sort(cuts, function(a, b)
				return a[1] < b[1]
			end)
			local y = 0
			local function fill(y0, y1)
				if y1 - y0 > 0.01 then
					part(parent, name, Vector3.new(x1 - x0, y1 - y0, t), frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0), color, props)
				end
			end
			for _, cut in cuts do
				fill(y, cut[1])
				y = math.max(y, cut[2])
			end
			fill(y, h)
		end
	end
end

local function buildHouse(f, i, stop)
	local h = Layout.HouseCF(i)
	local hf = folder(f, "Stop" .. i)
	hf:SetAttribute("Stop", i)
	local W, D, H, T = HOUSE.W, HOUSE.D, HOUSE.H, HOUSE.T
	local siding = HOUSE_COLORS[i] or HOUSE_COLORS[1]
	local wallProps = { Material = Enum.Material.WoodPlanks }
	local trim = Color3.fromRGB(206, 200, 186)
	local function hp(name, size, x, y, z, color, props, rot)
		return part(hf, name, size, h * CFrame.new(x, y, z) * (rot or CFrame.identity), color, props)
	end

	-- Shell: floor, back and side walls, a front wall with a door and a window opening.
	hp("Foundation", Vector3.new(W + 0.4, HOUSE.Floor, D + 0.4), 0, HOUSE.Floor / 2, 0, Color3.fromRGB(70, 68, 66), { Material = Enum.Material.Concrete })
	hp("Floor", Vector3.new(W - 2 * T, 0.1, D - 2 * T), 0, HOUSE.Floor + 0.05, 0, Color3.fromRGB(92, 66, 46), { Material = Enum.Material.WoodPlanks })
	hp("BackWall", Vector3.new(W, H, T), 0, H / 2, D / 2 - T / 2, siding, wallProps)
	for _, sx in { -1, 1 } do
		hp("SideWall", Vector3.new(T, H, D - 2 * T), sx * (W / 2 - T / 2), H / 2, 0, siding, wallProps)
	end
	wallWithHoles(hf, "FrontWall", h * CFrame.new(0, 0, -D / 2 + T / 2), W, H, T, { HOUSE.Door, HOUSE.Window }, siding, wallProps)
	hp("Ceiling", Vector3.new(W - 2 * T, 0.3, D - 2 * T), 0, H - 0.15, 0, Color3.fromRGB(200, 196, 186))

	-- Interior wallpaper, so a lit room reads as a room through the glass.
	local paper = WALLPAPERS[(i - 1) % #WALLPAPERS + 1]
	hp("Wallpaper", Vector3.new(W - 2 * T, H - HOUSE.Floor - 0.3, 0.1), 0, (H + HOUSE.Floor - 0.3) / 2, D / 2 - T - 0.05, paper)
	for _, sx in { -1, 1 } do
		hp("Wallpaper", Vector3.new(0.1, H - HOUSE.Floor - 0.3, D - 2 * T), sx * (W / 2 - T - 0.05), (H + HOUSE.Floor - 0.3) / 2, 0, paper)
	end
	hp("Baseboard", Vector3.new(W - 2 * T, 0.4, 0.15), 0, HOUSE.Floor + 0.2, D / 2 - T - 0.1, Color3.fromRGB(60, 50, 42))

	-- Window: glass, frame, cross bar, sill. HouseScenes tints the glass and fills the room.
	local win = HOUSE.Window
	local wx, wy = (win.X0 + win.X1) / 2, (win.Y0 + win.Y1) / 2
	local ww, wh = win.X1 - win.X0, win.Y1 - win.Y0
	local frontZ = -D / 2
	local glass = hp("WindowGlass", Vector3.new(ww, wh, 0.1), wx, wy, frontZ + T / 2, Color3.fromRGB(40, 52, 66), {
		Material = Enum.Material.Glass,
		Transparency = 0.55,
		CastShadow = false,
	})
	glass:SetAttribute("BaseColor", glass.Color)
	glass:SetAttribute("BaseTransparency", glass.Transparency)
	local fz = frontZ - 0.08
	hp("WindowFrame", Vector3.new(ww + 0.5, 0.3, 0.25), wx, win.Y1 + 0.1, fz, trim)
	hp("WindowFrame", Vector3.new(0.3, wh, 0.25), win.X0 - 0.1, wy, fz, trim)
	hp("WindowFrame", Vector3.new(0.3, wh, 0.25), win.X1 + 0.1, wy, fz, trim)
	hp("WindowBar", Vector3.new(0.18, wh, 0.12), wx, wy, frontZ + 0.2, trim, { CanCollide = false })
	hp("WindowBar", Vector3.new(ww, 0.18, 0.12), wx, wy + 0.5, frontZ + 0.2, trim, { CanCollide = false })
	hp("WindowSill", Vector3.new(ww + 0.8, 0.3, 0.7), wx, win.Y0 - 0.15, frontZ - 0.25, trim)

	-- Door, step, porch lamp, house number
	local door = HOUSE.Door
	local dx = (door.X0 + door.X1) / 2
	hp("Door", Vector3.new(door.X1 - door.X0, door.Y1 - door.Y0, 0.3), dx, (door.Y0 + door.Y1) / 2, frontZ + T / 2, Color3.fromRGB(60, 40, 30))
	hp("DoorKnob", Vector3.new(0.25, 0.25, 0.2), door.X0 + 0.5, 3.8, frontZ - 0.05, Color3.fromRGB(190, 160, 90), { CanCollide = false })
	hp("DoorFrame", Vector3.new(door.X1 - door.X0 + 0.6, 0.3, 0.25), dx, door.Y1 + 0.15, fz, trim)
	hp("Step", Vector3.new(4.4, 0.5, 2), dx, 0.25, frontZ - 1, Color3.fromRGB(90, 88, 84), { Material = Enum.Material.Concrete })
	local porch = hp("PorchLamp", Vector3.new(0.5, 0.7, 0.4), door.X1 + 0.7, 6.6, frontZ - 0.25, Color3.fromRGB(120, 110, 90), { CanCollide = false })
	porch:SetAttribute("OnColor", Color3.fromRGB(255, 200, 130))
	plate(hf, "HouseNumber", Vector3.new(2.6, 1.6, 0.2), (h * CFrame.new(dx, 8.7, frontZ - 0.15)).Position, h.LookVector, Color3.fromRGB(30, 30, 28), stop.Number, Color3.fromRGB(235, 225, 200), tostring(i))

	local variant = VARIANTS[(i - 1) % #VARIANTS + 1]
	hf:SetAttribute("Variant", variant)

	-- Second storey: walls from H up to `top`, with a small upper window.
	local top = H
	if variant == "twostory" then
		local up = 7
		top = H + up
		local upperWin = { X0 = -3.2, X1 = 0.8, Y0 = 2.2, Y1 = 5.4 }
		wallWithHoles(hf, "UpperFront", h * CFrame.new(0, H, -D / 2 + T / 2), W, up, T, { upperWin }, siding, wallProps)
		hp("UpperBack", Vector3.new(W, up, T), 0, H + up / 2, D / 2 - T / 2, siding, wallProps)
		for _, sx in { -1, 1 } do
			hp("UpperSide", Vector3.new(T, up, D - 2 * T), sx * (W / 2 - T / 2), H + up / 2, 0, siding, wallProps)
		end
		hp("UpperCeiling", Vector3.new(W - 2 * T, 0.3, D - 2 * T), 0, top - 0.15, 0, Color3.fromRGB(190, 186, 176))
		local ux, uy = (upperWin.X0 + upperWin.X1) / 2, H + (upperWin.Y0 + upperWin.Y1) / 2
		local lit = i % 2 == 0
		-- A drawn curtain just behind the glass, faintly lit in some houses.
		hp("UpperCurtain", Vector3.new(upperWin.X1 - upperWin.X0, upperWin.Y1 - upperWin.Y0, 0.1), ux, uy, -D / 2 + T + 0.1, if lit then Color3.fromRGB(150, 110, 70) else Color3.fromRGB(40, 36, 40), {
			Material = if lit then Enum.Material.Neon else Enum.Material.Fabric,
			Transparency = if lit then 0.35 else 0,
			CanCollide = false,
		})
		hp("UpperGlass", Vector3.new(upperWin.X1 - upperWin.X0, upperWin.Y1 - upperWin.Y0, 0.1), ux, uy, -D / 2 + T / 2, Color3.fromRGB(40, 52, 66), {
			Material = Enum.Material.Glass,
			Transparency = 0.5,
		})
		hp("UpperSill", Vector3.new(upperWin.X1 - upperWin.X0 + 0.6, 0.25, 0.5), ux, H + upperWin.Y0 - 0.12, -D / 2 - 0.2, trim)
	end

	-- Gable roof (ridge along local X) with gable ends, plus a chimney.
	local roofColor = ROOF_COLORS[(i - 1) % #ROOF_COLORS + 1]
	local pitch = math.rad(32)
	local half = D / 2 + 0.8
	local slope = half / math.cos(pitch)
	local rise = half * math.tan(pitch)
	for _, sz in { -1, 1 } do
		hp("Roof", Vector3.new(W + 1.4, 0.5, slope), 0, top + rise / 2 + 0.2, sz * half / 2, roofColor, nil, CFrame.Angles(sz * pitch, 0, 0))
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			-- WedgePart: tall face at local +Z; turned so each wedge's tall face meets the ridge.
			local wedge = Instance.new("WedgePart")
			wedge.Name = "Gable"
			wedge.Anchored = true
			wedge.Size = Vector3.new(0.4, rise, D / 2)
			wedge.CFrame = h * CFrame.new(sx * (W / 2 - 0.2), top + rise / 2, sz * D / 4) * (if sz > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
			wedge.Color = siding
			wedge.Material = Enum.Material.WoodPlanks
			wedge.TopSurface = Enum.SurfaceType.Smooth
			wedge.BottomSurface = Enum.SurfaceType.Smooth
			wedge.Parent = hf
		end
	end
	hp("Chimney", Vector3.new(1.6, 5, 1.6), -4, top + 3, 3, Color3.fromRGB(90, 52, 44), { Material = Enum.Material.Brick })

	-- Front yard: path to the sidewalk, mailbox at the curb, street lamp.
	local curbDepth = Layout.HouseX - Layout.CurbX
	local yardDepth = curbDepth - 3 - D / 2 -- from the front wall to the sidewalk edge
	hp("Path", Vector3.new(3, 0.2, yardDepth), dx, 0.12, frontZ - yardDepth / 2, C.Sidewalk, { Material = Enum.Material.Concrete })
	-- The long front garden: shrubs line the path, garden lights (some dead, one
	-- flickering), a tree on the lawn. The way up to the door should feel exposed.
	local bushColors = { Color3.fromRGB(26, 46, 28), Color3.fromRGB(32, 54, 30), Color3.fromRGB(22, 38, 26), Color3.fromRGB(38, 52, 32) }
	local rows = math.floor(yardDepth / 2.6)
	for k = 1, rows do
		local z = frontZ - 2.4 - (k - 0.5) * (yardDepth - 3.4) / rows
		for _, side in { -1, 1 } do
			local n = i * 13 + k * 7 + (side + 1) * 3
			if n % 6 ~= 0 then -- a few gaps so it doesn't look planted with a ruler
				local d = 1.5 + (n % 5) * 0.3
				local b = hp("Bush", Vector3.new(d, d, d), dx + side * (2.7 + d * 0.4), d * 0.32, z, bushColors[n % #bushColors + 1], { Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, CastShadow = true })
				local _ = b
			end
		end
	end
	for k, gl in Layout.PathLights(i) do
		part(hf, "GardenLightPost", Vector3.new(0.35, 1.4, 0.35), gl.Pos + Vector3.new(0, 0.7, 0), Color3.fromRGB(36, 36, 38))
		local headColor = if gl.Broken then Color3.fromRGB(50, 46, 40) else Color3.fromRGB(255, 214, 150)
		local glHead = part(hf, "GardenLight", Vector3.new(0.5, 0.3, 0.5), gl.Pos + Vector3.new(0, 1.55, 0), headColor, {
			Material = if gl.Broken then Enum.Material.Glass else Enum.Material.Neon,
			CanCollide = false,
		})
		if not gl.Broken then
			light(glHead, "PointLight", { Range = 11, Brightness = 0.75, Color = Color3.fromRGB(255, 200, 140), Shadows = false })
			if gl.Flicker then
				CollectionService:AddTag(glHead, "GM_FlickerLamp")
			end
		end
		local _ = k
	end
	-- A tree on the lawn (window side), its crown low enough to hang over the path.
	local tx, tz = -4.5, frontZ - yardDepth * (0.45 + (i % 3) * 0.12)
	if variant ~= "garage" or tz > -8 then
		local th = 8 + (i % 3)
		hp("YardTreeTrunk", Vector3.new(0.9, th, 0.9), tx, th / 2, tz, Color3.fromRGB(40, 32, 26), { Material = Enum.Material.Wood })
		hp("YardTreeCrown", Vector3.new(6.5, 6.5, 6.5), tx, th + 1.2, tz, Color3.fromRGB(20, 32, 22), { Material = Enum.Material.Grass, Shape = Enum.PartType.Ball })
	end
	local mz = -(curbDepth - 3.4)
	hp("MailboxPost", Vector3.new(0.4, 3.6, 0.4), -4, 2, mz, Color3.fromRGB(50, 50, 50))
	hp("Mailbox", Vector3.new(2.4, 1.3, 1.4), -4, 4.4, mz, Color3.fromRGB(40, 60, 90))
	plate(hf, "MailboxNumber", Vector3.new(2.2, 1.1, 0.1), (h * CFrame.new(-4, 4.4, mz - 0.75)).Position, h.LookVector, Color3.fromRGB(235, 235, 230), stop.Number, Color3.fromRGB(20, 20, 20), tostring(i))
	hp("LampPole", Vector3.new(0.5, 12, 0.5), 5, 6, -(curbDepth - 2.6), Color3.fromRGB(45, 45, 48))
	hp("LampArm", Vector3.new(0.3, 0.3, 2.8), 5, 12, -(curbDepth - 1.3), Color3.fromRGB(45, 45, 48))
	local head = part(hf, "LampHead", Vector3.new(1.2, 0.4, 0.8), Layout.LampPos(i), C.Lamp, { Material = Enum.Material.Neon, CanCollide = false })
	light(head, "PointLight", { Range = 30, Brightness = 1.4, Color = C.Lamp, Shadows = false })
	if FLICKER_LAMPS[i] then
		CollectionService:AddTag(head, "GM_FlickerLamp")
	end
	-- A hedge along the side of the lot (beyond the garage, if there is one).
	local hedgeX = if variant == "garage" then -W / 2 - 10.5 else -W / 2 - 2
	hp("Hedge", Vector3.new(1.6, 2.4, yardDepth + D), hedgeX, 1.2, frontZ - yardDepth / 2 + D / 2, Color3.fromRGB(22, 40, 24), { Material = Enum.Material.Grass })

	if variant == "garage" then
		-- Garage on the window side, a concrete drive to the sidewalk and a parked car.
		local gx, gw, gz0, gz1 = -11.35, 8.3, frontZ + 1, 5
		local gd = gz1 - gz0
		hp("Garage", Vector3.new(gw, 7.5, gd), gx, 3.75, (gz0 + gz1) / 2, siding, wallProps)
		hp("GarageRoof", Vector3.new(gw + 0.6, 0.4, gd + 0.6), gx, 7.7, (gz0 + gz1) / 2, roofColor)
		hp("GarageDoor", Vector3.new(6.6, 6, 0.2), gx, 3.2, gz0 - 0.08, Color3.fromRGB(176, 170, 156))
		for k = 1, 4 do
			hp("GarageDoorLine", Vector3.new(6.6, 0.08, 0.05), gx, 0.2 + k * 1.2, gz0 - 0.2, Color3.fromRGB(130, 126, 116), { CanCollide = false })
		end
		local driveLen = (curbDepth - 3) + gz0
		hp("Driveway", Vector3.new(7, 0.2, driveLen), gx, 0.12, gz0 - driveLen / 2, C.Sidewalk, { Material = Enum.Material.Concrete })
		local cz = gz0 - 6.5
		local carColor = CAR_COLORS[(i - 1) % #CAR_COLORS + 1]
		hp("CarBody", Vector3.new(5.2, 1.6, 10), gx, 1.4, cz, carColor, { Material = Enum.Material.Metal })
		hp("CarCabin", Vector3.new(4.8, 1.5, 5.2), gx, 2.95, cz + 0.6, Color3.fromRGB(20, 24, 30), { Material = Enum.Material.Glass, Transparency = 0.25 })
		hp("CarRoof", Vector3.new(4.9, 0.2, 5), gx, 3.75, cz + 0.6, carColor, { Material = Enum.Material.Metal })
		for _, wx2 in { -2.5, 2.5 } do
			for _, wz2 in { -3.2, 3.2 } do
				hp("CarWheel", Vector3.new(0.8, 2, 2), gx + wx2, 1, cz + wz2, Color3.fromRGB(18, 18, 18), { Shape = Enum.PartType.Cylinder })
			end
		end
	elseif variant == "porch" then
		-- Covered porch across the front, with a railing below the window.
		local pz = frontZ - 1.6
		hp("PorchDeck", Vector3.new(W - 0.6, 0.5, 3.2), 0, 0.85, pz, Color3.fromRGB(96, 78, 60), { Material = Enum.Material.WoodPlanks })
		for _, sx in { -1, 1 } do
			hp("PorchPost", Vector3.new(0.4, 8.3, 0.4), sx * (W / 2 - 0.6), 5.25, frontZ - 3, trim)
		end
		hp("PorchRoof", Vector3.new(W + 0.4, 0.4, 3.8), 0, 9.6, frontZ - 1.8, roofColor)
		hp("PorchRail", Vector3.new(7.6, 0.25, 0.25), -2.7, 2.75, frontZ - 3, trim)
		for k = 0, 6 do
			hp("PorchBaluster", Vector3.new(0.18, 1.6, 0.18), -6.3 + k * 1.2, 1.9, frontZ - 3, trim)
		end
	end

	-- A low picket fence along the front of every other lot (gaps for path and drive).
	if i % 2 == 1 then
		local fz2 = -(curbDepth - 5.2)
		local x0 = if variant == "garage" then -7.4 else -W / 2 - 1
		for _, seg in { { x0, dx - 1.7 }, { dx + 1.7, W / 2 + 1 } } do
			local len = seg[2] - seg[1]
			if len > 0.5 then
				local mx = (seg[1] + seg[2]) / 2
				for _, ry in { 0.9, 2.1 } do
					hp("FenceRail", Vector3.new(len, 0.18, 0.12), mx, ry, fz2, Color3.fromRGB(190, 186, 172))
				end
				for x = seg[1], seg[2], 1.1 do
					hp("FencePicket", Vector3.new(0.3, 2.5, 0.1), x, 1.25, fz2 - 0.1, Color3.fromRGB(200, 196, 182))
				end
			end
		end
	end

	-- A closed wheelie bin beside the path at most houses (not every bin holds a pickup).
	if i % 3 ~= 1 then
		hp("YardBin", Vector3.new(2.4, 3.4, 2.4), dx + 3.2, 1.7, frontZ - 6, Color3.fromRGB(44, 52, 48))
		hp("YardBinLid", Vector3.new(2.6, 0.25, 2.6), dx + 3.2, 3.5, frontZ - 6, Color3.fromRGB(34, 40, 36))
	end
	-- A child's bike left on the lawn of stop 7 (No. 10).
	if i == 7 then
		local bz = frontZ - 7
		for _, bx in { -3.5, -1.3 } do
			hp("BikeWheel", Vector3.new(0.15, 1.8, 1.8), bx, 0.12, bz, Color3.fromRGB(20, 20, 20), { Shape = Enum.PartType.Cylinder }, CFrame.Angles(0, 0, math.rad(90)))
		end
		hp("BikeFrame", Vector3.new(2.2, 0.15, 0.15), -2.4, 0.25, bz, Color3.fromRGB(170, 40, 40), nil, CFrame.Angles(0, math.rad(10), 0))
	end

	-- Scene contents (furniture, residents, lights) are rebuilt per day by HouseScenes.
	folder(hf, "Scene")
end

---------------------------------------------------------------- street
local function tree(f, pos: Vector3, height: number)
	part(f, "TreeTrunk", Vector3.new(1, height, 1), pos + Vector3.new(0, height / 2, 0), Color3.fromRGB(40, 32, 26), { Material = Enum.Material.Wood })
	part(f, "TreeCrown", Vector3.new(7, 7, 7), pos + Vector3.new(0, height + 1.5, 0), Color3.fromRGB(20, 30, 20), {
		Material = Enum.Material.Grass,
		Shape = Enum.PartType.Ball,
	})
end

local function buildRoundabout(f)
	local zc = Layout.RoundaboutZ
	local flat = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis up
	local R, r = Layout.RoundaboutRadius, Layout.IslandRadius
	part(f, "RoundaboutRing", Vector3.new(1, 2 * R, 2 * R), CFrame.new(P(0, -0.4, zc)) * flat, C.Asphalt, {
		Material = Enum.Material.Asphalt,
		Shape = Enum.PartType.Cylinder,
	})
	part(f, "RoundaboutCurb", Vector3.new(1, 2 * r + 1, 2 * r + 1), CFrame.new(P(0, -0.15, zc)) * flat, C.Sidewalk, {
		Material = Enum.Material.Concrete,
		Shape = Enum.PartType.Cylinder,
	})
	part(f, "RoundaboutIsland", Vector3.new(1, 2 * r, 2 * r), CFrame.new(P(0, 0.05, zc)) * flat, C.Grass, {
		Material = Enum.Material.Grass,
		Shape = Enum.PartType.Cylinder,
	})
	tree(f, P(0, 0.5, zc), 9)
	-- Keep-right arrows on the island
	for _, phi in { 0, 90, 180, 270 } do
		local a = math.rad(phi)
		local pos = P((r + 0.6) * math.sin(a), 1.3, zc - (r + 0.6) * math.cos(a))
		local out = (pos - P(0, 1.3, zc)).Unit
		plate(f, "RoundaboutArrow", Vector3.new(2.2, 1.4, 0.15), pos, out, Color3.fromRGB(20, 60, 140), "↺", Color3.fromRGB(240, 240, 240))
	end
	-- Low wall and dark trees beyond the ring
	part(f, "EndWall", Vector3.new(60, 2, 1), P(0, 1, zc + R + 6), Color3.fromRGB(70, 66, 62), { Material = Enum.Material.Brick })
	for k = -2, 2 do
		tree(f, P(k * 12, 0, zc + R + 12 + (k % 2) * 4), 10 + (k % 3))
	end
end

local function buildStreet(root, day)
	local f = folder(root, "Street")
	local zc = Layout.RoundaboutZ
	local zStart, zEnd = 24, zc
	local len, mid = zEnd - zStart, (zStart + zEnd) / 2
	part(f, "Asphalt", Vector3.new(16, 1, len), P(0, -0.4, mid), C.Asphalt, { Material = Enum.Material.Asphalt })
	local walkEnd = zc - Layout.RoundaboutRadius + 2
	local walkLen = walkEnd - zStart
	part(f, "SidewalkE", Vector3.new(6, 1, walkLen), P(11, -0.2, zStart + walkLen / 2), C.Sidewalk, { Material = Enum.Material.Concrete })
	part(f, "SidewalkW", Vector3.new(6, 1, walkLen), P(-11, -0.2, zStart + walkLen / 2), C.Sidewalk, { Material = Enum.Material.Concrete })
	local grassLen = zc + 60 - zStart
	local grassW = Layout.OuterX + 6 - 14
	part(f, "GrassE", Vector3.new(grassW, 1, grassLen), P(14 + grassW / 2, -0.45, zStart + grassLen / 2), C.Grass, { Material = Enum.Material.Grass })
	part(f, "GrassW", Vector3.new(grassW, 1, grassLen), P(-14 - grassW / 2, -0.45, zStart + grassLen / 2), C.Grass, { Material = Enum.Material.Grass })
	part(f, "GrassEnd", Vector3.new(28, 1, 70), P(0, -0.45, zc + 35), C.Grass, { Material = Enum.Material.Grass })
	for z = zStart + 6, zc - Layout.RoundaboutRadius - 3, 10 do
		part(f, "CentreLine", Vector3.new(0.35, 0.05, 5), P(0, 0.13, z), C.Line, { CanCollide = false })
	end
	buildRoundabout(f)
	for i, stop in day.Stops do
		buildHouse(f, i, stop)
	end
	-- Back gardens: a dark tree line behind both rows of houses.
	local backX = Layout.HouseX + 22
	for z = 50, zc, 25 do
		tree(f, P(backX, 0, z), 9 + (z % 3))
		tree(f, P(-backX, 0, z + 12), 9 + (z % 2))
	end
end

---------------------------------------------------------------- truck
-- Side livery of the truck box: two red stripes, the company logo and the lettering.
-- Drawn as one SurfaceGui per side.
local function livery(box: BasePart, face: Enum.NormalId, frontIsLeft: boolean)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Livery"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	local function x(fromFront: number, width: number): UDim
		-- Horizontal position measured from the truck's front end.
		return UDim.new(if frontIsLeft then fromFront else 1 - fromFront - width, 0)
	end
	local function frame(parent, props)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		for k, v in props do
			(f :: any)[k] = v
		end
		f.Parent = parent
		return f
	end
	-- Stripes along the whole side
	frame(gui, { Position = UDim2.fromScale(0, 0.72), Size = UDim2.fromScale(1, 0.09), BackgroundColor3 = C.TruckRed })
	frame(gui, { Position = UDim2.fromScale(0, 0.84), Size = UDim2.fromScale(1, 0.03), BackgroundColor3 = C.TruckRed })
	-- Company logo near the front end
	busterLogo(gui, UDim2.new(x(0.015, 0.3), UDim.new(0.02, 0)), UDim2.fromScale(0.3, 0.68))
	-- Lettering
	local function line(text, yScale, hScale, font, color)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(x(0.33, 0.32), UDim.new(yScale, 0))
		t.Size = UDim2.fromScale(0.32, hScale)
		t.Text = text
		t.TextScaled = true
		t.Font = font
		t.TextColor3 = color
		t.TextXAlignment = if frontIsLeft then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		t.TextStrokeTransparency = 0.4
		t.Parent = gui
		return t
	end
	line(COMPANY[1], 0.08, 0.24, Enum.Font.GothamBlack, C.TruckRed)
	line(COMPANY[2], 0.31, 0.2, Enum.Font.GothamBlack, Color3.fromRGB(30, 30, 32)).TextStrokeTransparency = 1
	line(TAGLINE, 0.53, 0.09, Enum.Font.GothamBold, Color3.fromRGB(60, 60, 64)).TextStrokeTransparency = 1
	gui.Parent = box
end

local function buildTruck(root)
	local m = Instance.new("Model")
	m.Name = "Truck"
	local L = function(x, y, z)
		return CFrame.new(x, y, z)
	end
	part(m, "Chassis", Vector3.new(7.6, 1.4, 22), L(0, 1.6, 0), Color3.fromRGB(40, 40, 42))
	for _, x in { -3.5, 3.5 } do
		for _, z in { -7.5, 6.5 } do
			part(m, "Wheel", Vector3.new(1.2, 3, 3), L(x, 1.5, z), Color3.fromRGB(20, 20, 20), { Shape = Enum.PartType.Cylinder })
		end
	end
	-- Hollow cab (floor 2.7 .. roof 8.6) so a seated R15 driver (head top ~6.7) sits fully inside.
	local cabNo = { CanCollide = false }
	local glass = { Material = Enum.Material.Glass, Transparency = 0.45, CanCollide = false }
	local glassColor = Color3.fromRGB(30, 40, 55)
	part(m, "CabFloor", Vector3.new(7.6, 0.4, 5.5), L(0, 2.5, -8.25), C.Truck, cabNo)
	part(m, "CabRoof", Vector3.new(7.6, 0.4, 5.5), L(0, 8.4, -8.25), C.Truck, cabNo)
	part(m, "CabFront", Vector3.new(7.6, 2.6, 0.3), L(0, 3.6, -10.85), C.Truck, cabNo)
	part(m, "CabBack", Vector3.new(7.6, 5.5, 0.3), L(0, 5.45, -5.65), C.Truck, cabNo)
	for _, x in { -3.65, 3.65 } do
		part(m, "CabSide", Vector3.new(0.3, 2.6, 5.5), L(x, 3.6, -8.25), C.TruckRed, cabNo)
		part(m, "CabPillar", Vector3.new(0.3, 3.3, 0.4), L(x, 6.55, -10.8), C.Truck, cabNo)
		part(m, "SideWindow", Vector3.new(0.12, 3.3, 4.6), L(x, 6.55, -8.25), glassColor, glass)
	end
	part(m, "Windshield", Vector3.new(7, 3.3, 0.12), L(0, 6.55, -10.9), glassColor, glass)
	local box = part(m, "Box", Vector3.new(7.8, 6.6, 14.5), L(0, 5.6, 1.75), C.TruckBox)
	-- Livery on both sides. The front of the truck is on the GUI's left on the Left face
	-- and on its right on the Right face; the quarantine lockers cover the rear third.
	livery(box, Enum.NormalId.Left, true)
	livery(box, Enum.NormalId.Right, false)
	local hopper = part(m, "Hopper", Vector3.new(7.8, 5, 2), L(0, 4.8, 10), Color3.fromRGB(62, 62, 64))
	part(m, "HopperMouth", Vector3.new(6.2, 2.2, 0.1), L(0, 4.2, 11.05), Color3.fromRGB(5, 5, 5), { CanCollide = false })
	part(m, "HopperStripe", Vector3.new(7.8, 0.5, 0.1), L(0, 2.6, 11.06), C.Hazard, { CanCollide = false })
	-- Packer blade over the mouth; the client slams it down when something is compacted.
	part(m, "CompactorBlade", Vector3.new(6.4, 0.6, 0.18), L(0, 5.6, 11.16), Color3.fromRGB(120, 112, 70), { CanCollide = false, Material = Enum.Material.DiamondPlate })
	-- Quarantine lockers on both sides of the box (curb side = Locker, street side = LockerR).
	local locker = part(m, "Locker", Vector3.new(0.9, 2.4, 3), L(-4.35, 4, 5.5), C.Hazard)
	local lockerR = part(m, "LockerR", Vector3.new(0.9, 2.4, 3), L(4.35, 4, 5.5), C.Hazard)
	-- Doors the client swings open and shut when something is quarantined. The label
	-- sits on the door's outer face, so it stays readable and swings with the door.
	for _, spec in { { "LockerDoor", -4.86, -1, Enum.NormalId.Left }, { "LockerRDoor", 4.86, 1, Enum.NormalId.Right } } do
		local d = part(m, spec[1], Vector3.new(0.12, 2.1, 2.7), L(spec[2], 4, 5.5), Color3.fromRGB(200, 160, 30), { CanCollide = false })
		d:SetAttribute("Swing", spec[3])
		label(d, spec[4], "QUARANTINE", Color3.fromRGB(30, 30, 30), Enum.Font.GothamBlack)
	end
	local door = part(m, "CabDoor", Vector3.new(0.1, 3.6, 3), L(-3.86, 3.9, -7.4), C.Truck, { CanCollide = false })
	do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "DoorLogo"
		gui.Face = Enum.NormalId.Left
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 1
		busterLogo(gui, UDim2.fromScale(0.5, 0.05), UDim2.fromScale(0.9, 0.7), Vector2.new(0.5, 0))
		local unit = Instance.new("TextLabel")
		unit.BackgroundTransparency = 1
		unit.Position = UDim2.fromScale(0.1, 0.8)
		unit.Size = UDim2.fromScale(0.8, 0.14)
		unit.Text = UNIT
		unit.TextScaled = true
		unit.Font = Enum.Font.GothamBlack
		unit.TextColor3 = C.TruckRed
		unit.Parent = gui
		gui.Parent = door
	end
	-- Rear warning above the hopper
	plate(m, "RearSign", Vector3.new(6.4, 0.9, 0.1), Vector3.new(0, 8.15, 9.06), Vector3.zAxis, C.Hazard, "IF IT MOVES, DON'T COMPACT IT", Color3.fromRGB(20, 20, 20), nil, Enum.Font.GothamBlack)

	local function lamp(name, size, cf, color, lightClass, props)
		local p = part(m, name, size, cf, color, { Material = Enum.Material.Neon, CanCollide = false })
		p:SetAttribute("LampColor", color)
		if lightClass then
			light(p, lightClass, props)
		end
		return p
	end
	for _, x in { -2.8, 2.8 } do
		lamp("Headlight", Vector3.new(1.2, 0.8, 0.1), L(x, 3, -11.06), Color3.fromRGB(255, 240, 200), "SpotLight", {
			Face = Enum.NormalId.Front,
			Range = 45,
			Angle = 70,
			Brightness = 3,
			Color = Color3.fromRGB(255, 240, 210),
		})
		lamp("Taillight", Vector3.new(0.8, 0.8, 0.1), L(x * 1.2, 3.2, 11.07), Color3.fromRGB(220, 30, 30), "PointLight", {
			Range = 8,
			Brightness = 1,
			Color = Color3.fromRGB(255, 40, 40),
		})
	end
	-- Red-white light bar on the cab roof; the client alternates it while the engine runs.
	part(m, "LightBarBase", Vector3.new(6.6, 0.3, 1.2), L(0, 8.75, -9.3), Color3.fromRGB(30, 30, 32), cabNo)
	for k, x in { -2.4, -0.8, 0.8, 2.4 } do
		local red = k == 1 or k == 4
		local c = if red then Color3.fromRGB(230, 30, 30) else Color3.fromRGB(240, 240, 255)
		local seg = lamp("LightBar", Vector3.new(1.4, 0.45, 0.95), L(x, 9.12, -9.3), c, if red then "PointLight" else nil, {
			Range = 16,
			Brightness = 1.2,
			Color = Color3.fromRGB(255, 40, 40),
		})
		seg:SetAttribute("Phase", k % 2)
	end
	lamp("Beacon", Vector3.new(1, 0.5, 1), L(0, 9.15, 8.3), Color3.fromRGB(255, 150, 30), "PointLight", {
		Range = 14,
		Brightness = 1,
		Color = Color3.fromRGB(255, 150, 30),
	})
	-- Roof rack with the gear of a paranormal clean-up crew (no collision, no shadows).
	local gear = { CanCollide = false, CastShadow = false }
	local rackY = 9.0
	for _, x in { -3.3, 3.3 } do
		part(m, "RackRail", Vector3.new(0.2, 0.2, 13), L(x, rackY + 0.6, 1.75), Color3.fromRGB(60, 60, 64), gear)
		for _, z in { -4.5, 8 } do
			part(m, "RackPost", Vector3.new(0.2, 0.7, 0.2), L(x, rackY + 0.25, z), Color3.fromRGB(60, 60, 64), gear)
		end
	end
	for _, z in { -4.5, 1.75, 8 } do
		part(m, "RackBar", Vector3.new(6.8, 0.15, 0.2), L(0, rackY + 0.6, z), Color3.fromRGB(60, 60, 64), gear)
	end
	for _, z in { -3, -0.6 } do
		part(m, "GasCylinder", Vector3.new(2.6, 1.1, 1.1), L(-1.8, rackY + 0.6, z) * CFrame.Angles(0, math.rad(90), 0), C.Hazard, { CanCollide = false, CastShadow = false, Shape = Enum.PartType.Cylinder })
		part(m, "CylinderBand", Vector3.new(0.25, 1.15, 1.15), L(-1.8, rackY + 0.6, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(25, 25, 25), { CanCollide = false, CastShadow = false, Shape = Enum.PartType.Cylinder })
	end
	part(m, "HoseReel", Vector3.new(0.6, 2.2, 2.2), L(1.7, rackY + 0.35, 1.6) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(28, 28, 30), { CanCollide = false, CastShadow = false, Shape = Enum.PartType.Cylinder })
	part(m, "Toolbox", Vector3.new(1.6, 0.9, 1.1), L(1.8, rackY + 0.45, -3), C.TruckRed, gear)
	local pod = part(m, "ScannerPod", Vector3.new(1.4, 0.9, 1.6), L(-1.9, rackY + 0.45, 3.6), Color3.fromRGB(50, 54, 58), gear)
	part(m, "ScannerPodScreen", Vector3.new(1.0, 0.5, 0.05), pod.CFrame * CFrame.new(0, 0.1, -0.82), Color3.fromRGB(120, 255, 140), { CanCollide = false, CastShadow = false, Material = Enum.Material.Neon })
	part(m, "DishPost", Vector3.new(0.3, 1.4, 0.3), L(1.6, rackY + 0.7, 6), Color3.fromRGB(60, 60, 64), gear)
	part(m, "Dish", Vector3.new(0.3, 2.6, 2.6), L(1.6, rackY + 1.7, 6) * CFrame.Angles(0, math.rad(30), math.rad(60)), Color3.fromRGB(200, 200, 196), { CanCollide = false, CastShadow = false, Shape = Enum.PartType.Cylinder })
	for _, spec in { { -3.2, 8.4, 5 }, { 3.2, 8.4, 3.6 }, { 3.4, -6.2, 2.6 } } do
		local baseY = if spec[2] < -5 then 8.6 else rackY
		part(m, "Antenna", Vector3.new(0.12, spec[3], 0.12), L(spec[1], baseY + spec[3] / 2, spec[2]), Color3.fromRGB(30, 30, 32), gear)
	end
	-- Reverse lights: only on while backing up (TruckDriver:SetReverse).
	for _, x in { -1.6, 1.6 } do
		local r = part(m, "ReverseLight", Vector3.new(0.7, 0.5, 0.1), L(x, 3.2, 11.07), Color3.fromRGB(90, 90, 86), { CanCollide = false })
		light(r, "SpotLight", { Face = Enum.NormalId.Back, Range = 22, Angle = 80, Brightness = 2, Color = Color3.fromRGB(240, 240, 255), Enabled = false })
	end

	-- Two seats in the cab: driver (curb side) and passenger, for the 2-player crew.
	for _, spec in { { "DriverSeat", -1.7 }, { "PassengerSeat", 1.7 } } do
		local seat = Instance.new("Seat")
		seat.Name = spec[1]
		seat.Anchored = true
		seat.Size = Vector3.new(2, 1, 2)
		seat.CFrame = L(spec[2], 2.8, -8.5)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.Disabled = true
		seat.Parent = m
	end

	prompt(door, "CabPrompt", "Start route", "Truck", Enum.KeyCode.E, 0.3, 10)
	prompt(hopper, "HopperPrompt", "Compact", "Compactor", Enum.KeyCode.E, 0.5, 8)
	prompt(locker, "LockerPrompt", "Quarantine", "Quarantine locker", Enum.KeyCode.F, 0.5, 8)
	prompt(lockerR, "LockerPrompt", "Quarantine", "Quarantine locker", Enum.KeyCode.F, 0.5, 8)

	m.WorldPivot = CFrame.new()
	m:PivotTo(Layout.TruckAtBay)
	m.Parent = root
	return m
end

---------------------------------------------------------------- public
local function refs(root)
	local truck = root:FindFirstChild("Truck")
	local window = root.Depot.QuarantineWindow
	return {
		Folder = root,
		Truck = truck,
		CabDoor = truck.CabDoor,
		Hopper = truck.Hopper,
		Locker = truck.Locker,
		Lockers = { truck.Locker, truck.LockerR },
		CabPrompt = truck.CabDoor.CabPrompt,
		HopperPrompt = truck.Hopper.HopperPrompt,
		LockerPrompt = truck.Locker.LockerPrompt,
		LockerPrompts = { truck.Locker.LockerPrompt, truck.LockerR.LockerPrompt },
		Window = window,
		TimeClock = window.TimeClock,
		ClockPrompt = window.TimeClock.ClockPrompt,
		ShopCounter = root.Depot.SupplyCounter.Counter,
		ShopPrompt = root.Depot.SupplyCounter.Counter.ShopPrompt,
		ShopStatus = root.Depot.SupplyCounter.Status:FindFirstChild("Label", true),
		Street = root.Street,
		Runtime = root:FindFirstChild("Runtime") or folder(root, "Runtime"),
		Home = root:FindFirstChild("Home"),
	}
end

-- The crew's house, far outside the playable area: bedroom, hallway, bathroom and a
-- living room with a kitchen corner. After the night shift the crew is sent here; every
-- anomaly of the day can follow them home and shows itself at one "station", where a
-- countermeasure (HomeCatalog) can be bought with a prompt. Sign parts (HomeSign) are
-- shown while a threat is active, Done parts (HomeDone) once it was countered;
-- HomeNight (server) switches them. Below the house lies the dark scare stage.
local function buildHome(root)
	local f = folder(root, "Home")
	local h = Layout.Home
	local function hp(name, size, x, y, z, color, props)
		return part(f, name, size, h * CFrame.new(x, y, z), color, props)
	end
	local wallC = Color3.fromRGB(150, 140, 120)
	local hallC = Color3.fromRGB(120, 116, 104)
	local door = { Y0 = 0, Y1 = 7.5 }
	-- Wall along Z at x, from z0 to z1; holes as world z ranges.
	local function zWall(name, x, z0, z1, holes, color)
		local zc = (z0 + z1) / 2
		local local_ = {}
		for _, hole in holes do
			table.insert(local_, { X0 = zc - hole.Z1, X1 = zc - hole.Z0, Y0 = hole.Y0, Y1 = hole.Y1 })
		end
		wallWithHoles(f, name, h * CFrame.new(x, 0, zc) * CFrame.Angles(0, math.rad(90), 0), z1 - z0, 9, 0.4, local_, color or wallC)
	end
	-- Wall along X at z, from x0 to x1; holes as world x ranges.
	local function xWall(name, z, x0, x1, holes, color)
		local xc = (x0 + x1) / 2
		local local_ = {}
		for _, hole in holes do
			table.insert(local_, { X0 = hole.X0 - xc, X1 = hole.X1 - xc, Y0 = hole.Y0, Y1 = hole.Y1 })
		end
		wallWithHoles(f, name, h * CFrame.new(xc, 0, z), x1 - x0, 9, 0.4, local_, color or wallC)
	end
	local function sign(p: BasePart, variant: string)
		p:SetAttribute("HomeSign", variant)
		p:SetAttribute("ShowT", p.Transparency)
		p.Transparency = 1
		return p
	end
	local function done(p: BasePart, variant: string)
		p:SetAttribute("HomeDone", variant)
		p:SetAttribute("ShowT", p.Transparency)
		p.Transparency = 1
		return p
	end
	-- `stand` (house coordinates): where to stand to use it (tests only).
	local function station(p: BasePart, variant: string, object: string, stand: Vector3)
		p:SetAttribute("HomeStation", variant)
		p:SetAttribute("Stand", stand)
		prompt(p, "CurePrompt", "Use", object, Enum.KeyCode.E, 0.6, 8)
		return p
	end
	local no = { CanCollide = false }

	---------------------------------------------------------------- bedroom (x -8..8, z -7..7)
	hp("Floor", Vector3.new(16, 0.4, 14), 0, -0.2, 0, Color3.fromRGB(110, 80, 56), { Material = Enum.Material.WoodPlanks })
	hp("Ceiling", Vector3.new(16, 0.4, 14), 0, 9.2, 0, Color3.fromRGB(200, 196, 186))
	hp("WallBack", Vector3.new(16, 9, 0.4), 0, 4.5, 7, wallC)
	hp("WallLeft", Vector3.new(0.4, 9, 14), -8, 4.5, 0, wallC)
	zWall("WallRight", 8, -7, 7, { { Z0 = -5, Z1 = -1.5, Y0 = door.Y0, Y1 = door.Y1 } })
	wallWithHoles(f, "WallFront", h * CFrame.new(0, 0, -7), 16, 9, 0.4, { { X0 = -2.5, X1 = 2.5, Y0 = 3, Y1 = 7 } }, wallC)
	hp("WindowGlass", Vector3.new(5, 4, 0.1), 0, 5, -7, Color3.fromRGB(170, 190, 215), { Material = Enum.Material.Glass, Transparency = 0.5 })
	local dawn = hp("Dawn", Vector3.new(5, 4, 0.1), 0, 5, -7.6, Color3.fromRGB(200, 210, 230), { Material = Enum.Material.Neon, Transparency = 0.2 })
	light(dawn, "SurfaceLight", { Face = Enum.NormalId.Back, Range = 18, Brightness = 1.2, Color = Color3.fromRGB(190, 205, 235), Angle = 90 })
	-- Bed with pillow and a tangled blanket
	hp("BedFrame", Vector3.new(4.4, 1.2, 7.4), 3, 0.6, 3, Color3.fromRGB(80, 56, 40), { Material = Enum.Material.Wood })
	local mattress = hp("Mattress", Vector3.new(4.2, 0.6, 7.2), 3, 1.5, 3, Color3.fromRGB(220, 218, 210))
	prompt(mattress, "SleepPrompt", "Go to sleep", "Bed", Enum.KeyCode.E, 1.2, 8)
	hp("Pillow", Vector3.new(3, 0.5, 1.4), 3, 2.05, 6, Color3.fromRGB(235, 235, 230), { Material = Enum.Material.Fabric })
	hp("Blanket", Vector3.new(4.3, 0.35, 4.6), 3, 1.95, 1.4, Color3.fromRGB(60, 80, 110), { Material = Enum.Material.Fabric })
	-- Nightstand: lamp and an alarm clock
	hp("Nightstand", Vector3.new(1.8, 2, 1.8), 6.4, 1, 5.6, Color3.fromRGB(90, 64, 44), { Material = Enum.Material.Wood })
	local lamp = hp("LampShade", Vector3.new(0.9, 0.8, 0.9), 6.4, 2.9, 5.9, Color3.fromRGB(255, 220, 170), { Material = Enum.Material.Neon })
	light(lamp, "PointLight", { Range = 12, Brightness = 0.7, Color = Color3.fromRGB(255, 205, 150) })
	local clock = hp("AlarmClock", Vector3.new(0.9, 0.5, 0.4), 6, 2.25, 5.2, Color3.fromRGB(30, 30, 32))
	label(clock, Enum.NormalId.Back, "03:13", Color3.fromRGB(255, 50, 40), Enum.Font.Code) -- faces the bed
	-- The uniform on a hook, a poster, a rug
	hp("Uniform", Vector3.new(1.8, 2.4, 0.3), -7.6, 5, 2, Color3.fromRGB(236, 234, 226), { Material = Enum.Material.Fabric })
	hp("UniformStripe", Vector3.new(1.82, 0.2, 0.32), -7.6, 4.6, 2, Color3.fromRGB(186, 30, 30), { Material = Enum.Material.Neon })
	hp("Poster", Vector3.new(0.1, 3, 2.2), 7.75, 5.5, 3.5, Color3.fromRGB(60, 90, 120))
	hp("Rug", Vector3.new(5, 0.05, 3.4), -1.5, 0.03, 1, Color3.fromRGB(120, 50, 44), { Material = Enum.Material.Fabric })
	-- FLESH MASS: something breathes under the bed; exorcism with candles around the rug.
	local under = sign(hp("UnderBedGlow", Vector3.new(3.8, 0.1, 6.6), 3, 0.08, 3, Color3.fromRGB(150, 20, 20), { Material = Enum.Material.Neon, Transparency = 0.55, CanCollide = false }), "heavy")
	light(under, "PointLight", { Range = 9, Brightness = 0.8, Color = Color3.fromRGB(255, 40, 30), Enabled = false })
	station(hp("RitualBook", Vector3.new(0.8, 0.15, 1.1), -1.5, 0.12, 1, Color3.fromRGB(60, 20, 20), no), "heavy", "Ritual book", Vector3.new(-4.5, 3, 1))
	for k = 0, 4 do
		local a = math.rad(k * 72)
		local cx, cz = -1.5 + math.cos(a) * 1.8, 1 + math.sin(a) * 1.4
		hp("Candle", Vector3.new(0.3, 0.7, 0.3), cx, 0.35, cz, Color3.fromRGB(235, 225, 200), no)
		local flame = done(hp("CandleFlame", Vector3.new(0.15, 0.25, 0.15), cx, 0.83, cz, Color3.fromRGB(255, 170, 60), { Material = Enum.Material.Neon, CanCollide = false }), "heavy")
		light(flame, "PointLight", { Range = 6, Brightness = 0.8, Color = Color3.fromRGB(255, 170, 90), Enabled = false })
	end
	-- MIMIC: the white-noise machine on the dresser.
	hp("Dresser", Vector3.new(1.6, 3, 3), -7, 1.5, -3, Color3.fromRGB(90, 64, 44), { Material = Enum.Material.Wood })
	station(hp("NoiseMachine", Vector3.new(0.9, 0.5, 0.9), -7, 3.25, -3.5, Color3.fromRGB(40, 40, 44)), "beeper", "White-noise machine", Vector3.new(-4.5, 3, -3.5))
	local noiseOn = done(hp("NoiseMachineLight", Vector3.new(0.5, 0.06, 0.5), -7, 3.52, -3.5, Color3.fromRGB(90, 170, 255), { Material = Enum.Material.Neon, CanCollide = false }), "beeper")
	light(noiseOn, "PointLight", { Range = 5, Brightness = 0.6, Color = Color3.fromRGB(90, 170, 255), Enabled = false })

	---------------------------------------------------------------- hallway (x 8..14, z -7..21)
	hp("HallFloor", Vector3.new(6, 0.4, 28), 11, -0.2, 7, Color3.fromRGB(96, 72, 52), { Material = Enum.Material.WoodPlanks })
	hp("HallRunner", Vector3.new(2.6, 0.05, 22), 11, 0.03, 8, Color3.fromRGB(70, 46, 40), { Material = Enum.Material.Fabric })
	hp("HouseCeiling", Vector3.new(22, 0.4, 28), 19, 9.2, 7, Color3.fromRGB(190, 186, 176))
	zWall("HallWallL", 8, 7, 21, {}, hallC)
	zWall("HallWallR", 14, -7, 21, {
		{ Z0 = -4, Z1 = -0.5, Y0 = door.Y0, Y1 = door.Y1 },
		{ Z0 = 10, Z1 = 14, Y0 = door.Y0, Y1 = door.Y1 },
	}, hallC)
	xWall("HallEnd", -7, 8, 14, {}, hallC)
	xWall("HallFront", 21, 8, 14, {}, hallC)
	local bulb = hp("HallBulb", Vector3.new(0.6, 0.6, 0.6), 11, 8.6, 6, Color3.fromRGB(255, 230, 180), { Material = Enum.Material.Neon, CanCollide = false, Shape = Enum.PartType.Ball })
	light(bulb, "PointLight", { Range = 16, Brightness = 0.55, Color = Color3.fromRGB(255, 215, 160) })
	CollectionService:AddTag(bulb, "GM_FlickerLamp")
	-- GHOST: a shadow at the front door; a salt line keeps it out.
	station(hp("FrontDoor", Vector3.new(4, 7.5, 0.3), 11, 3.75, 20.65, Color3.fromRGB(86, 56, 36), { Material = Enum.Material.Wood }), "shadow", "Front door", Vector3.new(11, 3, 16))
	hp("DoorKnob", Vector3.new(0.3, 0.3, 0.3), 12.4, 3.6, 20.45, Color3.fromRGB(200, 170, 90), { Material = Enum.Material.Metal, CanCollide = false })
	sign(hp("ShadowBody", Vector3.new(1.6, 4.6, 0.5), 11, 2.5, 17.6, Color3.fromRGB(4, 4, 6), { CanCollide = false, Transparency = 0.12, CastShadow = false }), "shadow")
	sign(hp("ShadowHead", Vector3.new(1.3, 1.3, 1.3), 11, 5.5, 17.6, Color3.fromRGB(4, 4, 6), { CanCollide = false, Transparency = 0.12, CastShadow = false, Shape = Enum.PartType.Ball }), "shadow")
	done(hp("SaltLine", Vector3.new(4.2, 0.08, 0.5), 11, 0.05, 19.9, Color3.fromRGB(240, 240, 235), { CanCollide = false, Material = Enum.Material.Sand }), "shadow")
	-- FROST WRAITH: the thermostat; the frost shows on the living room window.
	station(hp("Thermostat", Vector3.new(0.25, 1, 0.7), 8.33, 4.5, 12, Color3.fromRGB(225, 220, 205)), "cold", "Thermostat", Vector3.new(11, 3, 12))
	done(hp("ThermostatOn", Vector3.new(0.05, 0.35, 0.45), 8.48, 4.6, 12, Color3.fromRGB(255, 140, 40), { Material = Enum.Material.Neon, CanCollide = false }), "cold")
	-- DOPPELGANGER: the hallway mirror (a sheet covers it).
	station(hp("Mirror", Vector3.new(0.1, 3.6, 2.2), 13.75, 5, 5, Color3.fromRGB(190, 200, 205), { Material = Enum.Material.Glass, Reflectance = 0.5 }), "duplicate", "Hallway mirror", Vector3.new(10.5, 3, 5))
	hp("MirrorFrame", Vector3.new(0.12, 3.9, 2.5), 13.8, 5, 5, Color3.fromRGB(60, 44, 30), { CanCollide = false })
	sign(hp("MirrorFigure", Vector3.new(0.04, 2.8, 1.1), 13.68, 4.9, 5, Color3.fromRGB(10, 10, 12), { CanCollide = false, Transparency = 0.3 }), "duplicate")
	done(hp("MirrorSheet", Vector3.new(0.2, 4.3, 2.8), 13.6, 5, 5, Color3.fromRGB(235, 232, 224), { CanCollide = false, Material = Enum.Material.Fabric }), "duplicate")

	---------------------------------------------------------------- bathroom (x 14..24, z -7..3)
	hp("BathFloor", Vector3.new(10, 0.4, 10), 19, -0.2, -2, Color3.fromRGB(200, 205, 200), { Material = Enum.Material.Slate })
	xWall("BathFront", -7, 14, 24, {})
	zWall("BathWallR", 24, -7, 3, {})
	xWall("LivingSplit", 3, 14, 30, {})
	hp("Bathtub", Vector3.new(6, 1.8, 3), 19, 0.9, -5.3, Color3.fromRGB(235, 235, 230))
	local water = hp("BathWater", Vector3.new(5.4, 0.1, 2.4), 19, 1.65, -5.3, Color3.fromRGB(150, 180, 200), { CanCollide = false })
	water:SetAttribute("NormalColor", water.Color)
	local toxic = sign(hp("ToxicGlow", Vector3.new(5.3, 0.12, 2.3), 19, 1.7, -5.3, Color3.fromRGB(90, 255, 80), { Material = Enum.Material.Neon, CanCollide = false }), "radioactive")
	light(toxic, "PointLight", { Range = 16, Brightness = 1.4, Color = Color3.fromRGB(110, 255, 90), Enabled = false })
	hp("Toilet", Vector3.new(1.4, 1.6, 2), 22.8, 0.8, 1.6, Color3.fromRGB(235, 235, 230))
	hp("Sink", Vector3.new(1.4, 0.4, 1.8), 23, 3, -1, Color3.fromRGB(235, 235, 230))
	-- TOXIC WASTE: iodine pills in the medicine cabinet.
	station(hp("MedicineCabinet", Vector3.new(0.5, 2, 1.6), 23.6, 5.4, -1, Color3.fromRGB(240, 240, 236)), "radioactive", "Medicine cabinet", Vector3.new(20.5, 3, -1))
	hp("CabinetCross", Vector3.new(0.05, 0.6, 0.2), 23.33, 5.6, -1, Color3.fromRGB(200, 40, 40), no)
	hp("CabinetCross2", Vector3.new(0.05, 0.2, 0.6), 23.33, 5.6, -1, Color3.fromRGB(200, 40, 40), no)

	---------------------------------------------------------------- living room + kitchen (x 14..30, z 3..21)
	hp("LivingFloor", Vector3.new(16, 0.4, 18), 22, -0.2, 12, Color3.fromRGB(104, 78, 56), { Material = Enum.Material.WoodPlanks })
	zWall("LivingWallR", 30, 3, 21, { { Z0 = 8, Z1 = 13, Y0 = 3, Y1 = 7 } })
	xWall("LivingBack", 21, 14, 30, {})
	hp("LivingWindow", Vector3.new(0.1, 4, 5), 30, 5, 10.5, Color3.fromRGB(30, 40, 60), { Material = Enum.Material.Glass, Transparency = 0.4 })
	local frost = sign(hp("FrostWindow", Vector3.new(0.15, 4, 5), 29.75, 5, 10.5, Color3.fromRGB(210, 235, 255), { Material = Enum.Material.Ice, Transparency = 0.15, CanCollide = false }), "cold")
	light(frost, "PointLight", { Range = 14, Brightness = 0.9, Color = Color3.fromRGB(150, 200, 255), Enabled = false })
	hp("Sofa", Vector3.new(2.6, 2, 6), 22.5, 1, 15, Color3.fromRGB(70, 60, 80), { Material = Enum.Material.Fabric })
	hp("SofaBack", Vector3.new(0.8, 3.2, 6), 21.4, 1.6, 15, Color3.fromRGB(70, 60, 80), { Material = Enum.Material.Fabric })
	hp("TVStand", Vector3.new(1.6, 2, 4.4), 29, 1, 15, Color3.fromRGB(50, 40, 32), { Material = Enum.Material.Wood })
	hp("TVBody", Vector3.new(0.6, 2.7, 4.1), 29.2, 3.35, 15, Color3.fromRGB(25, 25, 28))
	-- STATIC HEAD: the TV turns itself on; tin foil shuts it up.
	local screen = station(hp("TV", Vector3.new(0.1, 2.3, 3.7), 28.86, 3.35, 15, Color3.fromRGB(10, 10, 12)), "radio", "Television", Vector3.new(25.5, 3, 15))
	light(screen, "PointLight", { Name = "Light", Range = 16, Brightness = 1.5, Color = Color3.fromRGB(200, 210, 230), Enabled = false })
	screen:SetAttribute("Mode", "static")
	done(hp("TVFoil", Vector3.new(0.9, 2.9, 4.4), 29.1, 3.35, 15, Color3.fromRGB(200, 200, 205), { Material = Enum.Material.Foil, CanCollide = false }), "radio")
	local floorLamp = hp("FloorLampShade", Vector3.new(1.4, 1.2, 1.4), 16, 6, 19.5, Color3.fromRGB(240, 220, 180), { Material = Enum.Material.Neon, CanCollide = false })
	hp("FloorLampPole", Vector3.new(0.2, 5.4, 0.2), 16, 2.7, 19.5, Color3.fromRGB(40, 40, 40), no)
	light(floorLamp, "PointLight", { Range = 14, Brightness = 0.45, Color = Color3.fromRGB(255, 205, 150) })
	-- Kitchen corner: counter, fridge, table
	hp("Counter", Vector3.new(8, 3, 1.8), 24, 1.5, 20, Color3.fromRGB(180, 175, 160))
	hp("Fridge", Vector3.new(2.4, 7, 2.4), 29, 3.5, 19.5, Color3.fromRGB(220, 222, 220))
	hp("KitchenTable", Vector3.new(3, 0.3, 3), 19, 2.8, 8, Color3.fromRGB(120, 90, 60), { Material = Enum.Material.Wood })
	hp("KitchenTableLeg", Vector3.new(0.4, 2.7, 0.4), 19, 1.35, 8, Color3.fromRGB(90, 70, 50), no)
	-- SCUTTLER: something in the walls behind the vent; a trap in front of it.
	station(hp("Trap", Vector3.new(0.1, 0.9, 1.8), 14.25, 0.8, 18, Color3.fromRGB(120, 120, 124), { Material = Enum.Material.DiamondPlate }), "runner", "Wall vent", Vector3.new(17, 3, 16.5))
	done(hp("MouseTrap", Vector3.new(0.7, 0.15, 1.1), 15.1, 0.08, 18, Color3.fromRGB(170, 130, 80), { Material = Enum.Material.Wood, CanCollide = false }), "runner")

	---------------------------------------------------------------- scare stage (below)
	-- A closed black room far below the house; HomeNight puts the true forms of
	-- whatever was left active here, and the client cuts to them for the jumpscare.
	local stage = folder(f, "ScareStage")
	local s = h * CFrame.new(0, -80, 0)
	local black = Color3.fromRGB(4, 4, 6)
	local function sp(name, size, x, y, z)
		part(stage, name, size, s * CFrame.new(x, y, z), black, { CastShadow = false })
	end
	sp("StageFloor", Vector3.new(80, 1, 20), 0, -0.5, 0)
	sp("StageCeiling", Vector3.new(80, 1, 20), 0, 14.5, 0)
	sp("StageBack", Vector3.new(80, 15, 1), 0, 7, 10.5)
	sp("StageFront", Vector3.new(80, 15, 1), 0, 7, -10.5)
	sp("StageLeft", Vector3.new(1, 15, 22), -40.5, 7, 0)
	sp("StageRight", Vector3.new(1, 15, 22), 40.5, 7, 0)
end

-- Invisible walls around the playable area (depot yard + street), tall enough that
-- nobody can jump over the fences and out of the map.
local function buildBounds(root)
	local f = folder(root, "Bounds")
	local H, zEnd, sx = 80, Layout.RoundaboutZ + 62, Layout.OuterX
	local function wall(name, size, pos)
		part(f, name, size, pos, Color3.new(0, 0, 0), { Transparency = 1, CastShadow = false, CanTouch = false })
	end
	-- Depot yard (fence line x -45..55, z -48..24)
	wall("DepotWest", Vector3.new(1, H, 74), P(-45.5, H / 2, -12))
	wall("DepotEast", Vector3.new(1, H, 74), P(55.5, H / 2, -12))
	wall("DepotSouth", Vector3.new(102, H, 1), P(5, H / 2, -48.5))
	-- Street (x -OuterX..OuterX from the gate to past the roundabout), joined to the yard at z 24
	wall("JoinWest", Vector3.new(sx - 45, H, 1), P(-(45 + sx) / 2, H / 2, 24.5))
	wall("JoinEast", Vector3.new(sx - 55, H, 1), P((55 + sx) / 2, H / 2, 24.5))
	wall("StreetWest", Vector3.new(1, H, zEnd - 24), P(-sx - 0.5, H / 2, (24 + zEnd) / 2))
	wall("StreetEast", Vector3.new(1, H, zEnd - 24), P(sx + 0.5, H / 2, (24 + zEnd) / 2))
	wall("StreetEnd", Vector3.new(2 * sx + 2, H, 1), P(0, H / 2, zEnd + 0.5))
	wall("Ceiling", Vector3.new(2 * sx + 2, 1, zEnd + 50), P(0, H, (zEnd - 50) / 2))
end

-- What lies beyond the bounds: no grid tiles, no void. The template baseplate (if the
-- place has one) becomes a dark meadow that runs into the fog; a closed belt of forest
-- (dark undergrowth + overlapping crowns, no collision, no shadows) rings the whole
-- area just outside the invisible walls; a water tower and a radio mast with a
-- blinking red light stand out against the night sky. About 180 cheap parts.
local function buildBackdrop(root)
	local f = folder(root, "Backdrop")
	local bp = workspace:FindFirstChild("Baseplate")
	if bp and bp:IsA("BasePart") then
		bp.Color = Color3.fromRGB(20, 28, 19)
		bp.Material = Enum.Material.Grass
		for _, t in bp:GetChildren() do
			if t:IsA("Texture") or t:IsA("Decal") then
				t.Transparency = 1
			end
		end
	end
	local cheap = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	local function with(extra)
		local t = table.clone(cheap)
		for k, v in extra do
			t[k] = v
		end
		return t
	end
	local sx, zEnd = Layout.OuterX + 5, Layout.RoundaboutZ + 67
	-- Closed loop just outside the walls (x, z in level space)
	local loop = {
		Vector2.new(-50.5, -53.5),
		Vector2.new(60.5, -53.5),
		Vector2.new(60.5, 19.5),
		Vector2.new(sx, 19.5),
		Vector2.new(sx, zEnd),
		Vector2.new(-sx, zEnd),
		Vector2.new(-sx, 19.5),
		Vector2.new(-50.5, 19.5),
	}
	local greens = { Color3.fromRGB(16, 26, 18), Color3.fromRGB(20, 32, 20), Color3.fromRGB(14, 22, 16), Color3.fromRGB(24, 34, 22) }
	local n = 0
	for k, a in loop do
		local b = loop[k % #loop + 1]
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local dir = (b - a).Unit
		local frame = CFrame.lookAt(P(mid.X, 0, mid.Y), P(b.X, 0, b.Y))
		part(f, "Undergrowth", Vector3.new(7, 9, len + 7), frame * CFrame.new(0, 4.5, 0), greens[3], with({ Material = Enum.Material.Grass }))
		local steps = math.max(1, math.floor(len / 8))
		for s = 0, steps do
			n += 1
			local t = s / steps
			local p = a + (b - a) * t
			local jitter = ((n * 37) % 7 - 3) * 0.6
			local d = 9 + (n * 13) % 7
			local h = 6 + (n * 29) % 6
			local side = Vector2.new(-dir.Y, dir.X) * jitter
			local crown = part(f, "Crown", Vector3.new(d, d, d), P(p.X + side.X, h + d * 0.3, p.Y + side.Y), greens[n % #greens + 1], with({ Material = Enum.Material.Grass, Shape = Enum.PartType.Ball }))
			local _ = crown
		end
	end
	-- Water tower behind the east houses
	local wt = P(sx + 28, 0, 210)
	for _, o in { Vector3.new(4, 0, 4), Vector3.new(-4, 0, 4), Vector3.new(4, 0, -4), Vector3.new(-4, 0, -4) } do
		part(f, "TowerLeg", Vector3.new(0.8, 34, 0.8), wt + o + Vector3.new(0, 17, 0), Color3.fromRGB(40, 42, 46), cheap)
	end
	part(f, "TowerTank", Vector3.new(10, 14, 14), CFrame.new(wt + Vector3.new(0, 39, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 74, 78), with({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal }))
	local sign = part(f, "TowerSign", Vector3.new(0.2, 3, 10), wt + Vector3.new(-7.05, 39, 0), Color3.fromRGB(70, 74, 78), cheap)
	label(sign, Enum.NormalId.Left, "HOLLOW LANE", Color3.fromRGB(170, 170, 160), Enum.Font.GothamBlack)
	-- Radio mast beyond the roundabout, its warning light blinking (GM_RedBlink)
	local mast = P(-30, 0, zEnd + 40)
	part(f, "Mast", Vector3.new(1.2, 70, 1.2), mast + Vector3.new(0, 35, 0), Color3.fromRGB(46, 46, 50), cheap)
	for k = 1, 3 do
		part(f, "MastBrace", Vector3.new(6 - k * 1.4, 0.4, 0.4), mast + Vector3.new(0, k * 18, 0), Color3.fromRGB(46, 46, 50), cheap)
	end
	local beacon = part(f, "MastLight", Vector3.new(1.6, 1.6, 1.6), mast + Vector3.new(0, 71, 0), Color3.fromRGB(255, 40, 30), with({ Material = Enum.Material.Neon, Shape = Enum.PartType.Ball }))
	light(beacon, "PointLight", { Name = "Light", Range = 30, Brightness = 1.5, Color = Color3.fromRGB(255, 50, 40), Shadows = false })
	CollectionService:AddTag(beacon, "GM_RedBlink")
end

function WorldBuilder.Build(day)
	local old = workspace:FindFirstChild(WORLD_NAME)
	if old then
		old:Destroy()
	end
	setupLighting()
	local root = Instance.new("Folder")
	root.Name = WORLD_NAME
	root:SetAttribute("BuildVersion", BUILD_VERSION)
	buildDepot(root, day)
	buildStreet(root, day)
	buildBounds(root)
	buildBackdrop(root)
	buildHome(root)
	local truck = buildTruck(root)
	buildSpareTruck(root, truck)
	folder(root, "Runtime")
	root.Parent = workspace
	return refs(root)
end

-- Use the world saved in the place if it is current, otherwise build it.
function WorldBuilder.Ensure(day)
	local root = workspace:FindFirstChild(WORLD_NAME)
	if root and root:GetAttribute("BuildVersion") == BUILD_VERSION then
		return refs(root)
	end
	return WorldBuilder.Build(day)
end

return WorldBuilder
