-- WorldBuilder: static level geometry from simple Studio parts (depot, unloading bay,
-- quarantine window, Hollow Lane with ten hollow houses and a roundabout, the truck)
-- plus night lighting. What is inside the houses is built per day by HouseScenes.
-- Built once into Workspace.GarbageManWorld; rebuilt only if BUILD_VERSION changes.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage:WaitForChild("GarbageMan"):WaitForChild("Shared"):WaitForChild("Layout"))
local Sounds = require(ReplicatedStorage:WaitForChild("GarbageMan"):WaitForChild("Shared"):WaitForChild("Sounds"))
local P = Layout.P

local WorldBuilder = {}
local WORLD_NAME = "GarbageManWorld"
local BUILD_VERSION = 30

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
	TruckRed = Color3.fromRGB(186, 30, 30), -- depot gate
	TruckAccent = Color3.fromRGB(240, 186, 24), -- truck: lower cab panels, stripes, lettering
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
	-- 03:00: the moon stands at about 45 degrees, so its cold light throws long shadows.
	Lighting.ClockTime = 3
	Lighting.Brightness = 1.05
	Lighting.ColorShift_Top = Color3.fromRGB(130, 155, 225)
	Lighting.ColorShift_Bottom = Color3.fromRGB(20, 24, 40)
	Lighting.GeographicLatitude = 30
	-- A large moon and a few stars (the Sky object of the template, or a new one).
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.CelestialBodiesShown = true
	sky.MoonAngularSize = 16
	sky.StarCount = 2500
	sky.Parent = Lighting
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

-- Sky: 0 = dusk (the shift starts at the depot, the sun has just set), 1 = night (from
-- departure on). GameServer blends between the two; setupLighting sets the night.
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local SKY = {
	[0] = {
		Clock = 18.75, Brightness = 1.1, Ambient = rgb(66, 58, 70), Outdoor = rgb(120, 100, 112),
		Fog = rgb(72, 56, 68), FogStart = 70, FogEnd = 420, AtmoColor = rgb(150, 108, 106), AtmoDecay = rgb(96, 62, 82),
		Density = 0.3, Haze = 1.8, Exposure = 0, Tint = rgb(255, 226, 210), Saturation = -0.15,
		Shift = rgb(255, 170, 125),
	},
	-- Night: moonlight at 03:00 (cold blue, long shadows), a little less haze so the
	-- moon shows through.
	[1] = {
		Clock = 27, Brightness = 1.05, Ambient = rgb(40, 42, 56), Outdoor = rgb(70, 78, 106),
		Fog = rgb(12, 14, 22), FogStart = 40, FogEnd = 250, AtmoColor = rgb(26, 30, 42), AtmoDecay = rgb(12, 12, 20),
		Density = 0.34, Haze = 1.1, Exposure = -0.25, Tint = rgb(200, 212, 240), Saturation = -0.35,
		Shift = rgb(130, 155, 225),
	},
}
function WorldBuilder.SetSky(a: number)
	a = math.clamp(a, 0, 1)
	local d, n = SKY[0], SKY[1]
	local function num(k)
		return d[k] + (n[k] - d[k]) * a
	end
	local function col(k)
		return d[k]:Lerp(n[k], a)
	end
	Lighting.ClockTime = num("Clock") % 24
	Lighting.Brightness = num("Brightness")
	Lighting.Ambient = col("Ambient")
	Lighting.OutdoorAmbient = col("Outdoor")
	Lighting.FogColor = col("Fog")
	Lighting.FogStart = num("FogStart")
	Lighting.FogEnd = num("FogEnd")
	Lighting.ExposureCompensation = num("Exposure")
	Lighting.ColorShift_Top = col("Shift")
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Color = col("AtmoColor")
		atmo.Decay = col("AtmoDecay")
		atmo.Density = num("Density")
		atmo.Haze = num("Haze")
	end
	local grade = Lighting:FindFirstChild("GM_Grade")
	if grade and grade:IsA("ColorCorrectionEffect") then
		grade.TintColor = col("Tint")
		grade.Saturation = num("Saturation")
	end
end

---------------------------------------------------------------- depot
-- A floodlight mast: a steel pole with a cross arm and two lamp heads aimed at `target`.
local function floodMast(parent: Instance, name: string, base: Vector3, height: number, target: Vector3, shadows: boolean)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	local steel = Color3.fromRGB(58, 60, 64)
	part(m, "Pole", Vector3.new(0.8, height, 0.8), CFrame.new(base + Vector3.new(0, height / 2, 0)), steel, { Material = Enum.Material.DiamondPlate })
	part(m, "Foot", Vector3.new(2, 0.6, 2), CFrame.new(base + Vector3.new(0, 0.3, 0)), Color3.fromRGB(70, 70, 72), { Material = Enum.Material.Concrete })
	local top = base + Vector3.new(0, height, 0)
	local flat = Vector3.new(target.X - top.X, 0, target.Z - top.Z)
	local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local side = dir:Cross(Vector3.yAxis).Unit
	part(m, "Arm", Vector3.new(0.4, 0.4, 5.2), CFrame.lookAt(top + Vector3.new(0, 0.3, 0), top + Vector3.new(0, 0.3, 0) + side), steel, { CanCollide = false })
	for _, s in { -1.6, 1.6 } do
		local at = top + side * s + dir * 0.6
		local cf = CFrame.lookAt(at, target)
		part(m, "Housing", Vector3.new(2.4, 1.6, 0.6), cf * CFrame.new(0, 0, 0.35), Color3.fromRGB(34, 34, 36), { CanCollide = false, CastShadow = false })
		local lamp = part(m, "Lamp", Vector3.new(2.1, 1.3, 0.1), cf, Color3.fromRGB(245, 245, 255), { Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		light(lamp, "SpotLight", { Face = Enum.NormalId.Front, Range = 70, Angle = 115, Brightness = 3.2, Color = Color3.fromRGB(235, 238, 255), Shadows = shadows })
	end
	return m
end

local function buildDepot(root, day)
	local f = folder(root, "Depot")
	part(f, "Yard", Vector3.new(100, 1, 84), P(5, -0.45, -18), C.Concrete, { Material = Enum.Material.Concrete })

	local fenceProps = { Material = Enum.Material.DiamondPlate, Transparency = 0.2 }
	part(f, "FenceWest", Vector3.new(0.4, 6, 84), P(-45, 3, -18), C.Fence, fenceProps)
	part(f, "FenceEast", Vector3.new(0.4, 6, 84), P(55, 3, -18), C.Fence, fenceProps)
	-- South: fence beyond the tipping walls (x -22..22, see below).
	part(f, "FenceSouthW", Vector3.new(23, 6, 0.4), P(-33.5, 3, Layout.TipZ), C.Fence, fenceProps)
	part(f, "FenceSouthE", Vector3.new(33, 6, 0.4), P(38.5, 3, Layout.TipZ), C.Fence, fenceProps)
	part(f, "FenceNorthW", Vector3.new(35, 6, 0.4), P(-27.5, 3, 24), C.Fence, fenceProps)
	part(f, "FenceNorthE", Vector3.new(45, 6, 0.4), P(32.5, 3, 24), C.Fence, fenceProps)
	part(f, "GatePostW", Vector3.new(1, 8, 1), P(-10.5, 4, 24), C.Fence)
	part(f, "GatePostE", Vector3.new(1, 8, 1), P(10.5, 4, 24), C.Fence)
	-- Escape-proof: invisible walls on top of every fence line (nobody jumps over from the
	-- truck, a counter or a crate), up to 22 studs.
	local guard = { Transparency = 1, CastShadow = false, CanTouch = false, CanQuery = false }
	part(f, "FenceGuard", Vector3.new(0.4, 16, 84), P(-45, 14, -18), C.Fence, guard)
	part(f, "FenceGuard", Vector3.new(0.4, 16, 84), P(55, 14, -18), C.Fence, guard)
	part(f, "FenceGuard", Vector3.new(100, 16, 0.4), P(5, 14, Layout.TipZ), C.Fence, guard)
	-- The tipping opening: open for the truck's load, closed for people.
	part(f, "FenceGuard", Vector3.new(14, 6, 0.4), P(0, 3, Layout.TipZ - 0.4), C.Fence, guard)
	part(f, "FenceGuard", Vector3.new(35, 16, 0.4), P(-27.5, 14, 24), C.Fence, guard)
	part(f, "FenceGuard", Vector3.new(45, 16, 0.4), P(32.5, 14, 24), C.Fence, guard)
	part(f, "FenceGuard", Vector3.new(1, 14, 1), P(-10.5, 15, 24), C.Fence, guard)
	part(f, "FenceGuard", Vector3.new(1, 14, 1), P(10.5, 15, 24), C.Fence, guard)
	-- Sliding gate: shut before and after the shift; GameServer opens it while the truck is
	-- out on the route. It runs just outside the fence and slides east behind it.
	local gateProps = { Material = Enum.Material.DiamondPlate, Transparency = 0.15 }
	local gateParts = {
		part(f, "DepotGate", Vector3.new(20.4, 7, 0.3), P(0, 3.6, 24.75), C.Fence, gateProps),
		part(f, "DepotGateRail", Vector3.new(20.4, 0.4, 0.4), P(0, 7.3, 24.75), C.TruckRed),
		part(f, "DepotGateGuard", Vector3.new(20.4, 15, 0.3), P(0, 14.6, 24.75), C.Fence, guard),
	}
	local gateSign = plate(f, "DepotGateSign", Vector3.new(6, 1.2, 0.1), P(0, 4.6, 24.95), Vector3.zAxis, C.TruckRed, "NO ENTRY · NIGHT SHIFT ONLY", Color3.fromRGB(245, 240, 230))
	table.insert(gateParts, gateSign)
	for _, g in gateParts do
		g:SetAttribute("ClosedCF", g.CFrame)
		g:SetAttribute("OpenCF", g.CFrame + Vector3.new(21, 0, 0))
		CollectionService:AddTag(g, "GM_DepotGate")
	end
	plate(f, "StreetSign", Vector3.new(7, 1.4, 0.2), P(15, 7.2, 23.7), -Vector3.zAxis, Color3.fromRGB(30, 70, 40), "HOLLOW LANE →", Color3.fromRGB(230, 230, 220))
	part(f, "StreetSignPost", Vector3.new(0.3, 7, 0.3), P(15, 3.5, 23.9), C.Fence)

	-- Tipping edge in the south fence: two brick walls flank a 14-stud opening with a
	-- steel kerb; the truck backs up to it and its load goes over onto the heap behind.
	local tz = Layout.TipZ
	for _, sx in { -1, 1 } do
		part(f, "TipWall", Vector3.new(15, 12, 1.2), P(sx * 14.5, 6, tz - 0.4), C.Wall, { Material = Enum.Material.Brick })
	end
	part(f, "TipGantry", Vector3.new(30, 0.8, 0.8), P(0, 12.4, tz - 0.4), Color3.fromRGB(60, 60, 64), { Material = Enum.Material.DiamondPlate })
	part(f, "TipKerb", Vector3.new(14, 0.5, 0.6), P(0, 0.3, tz + 0.5), C.Hazard)
	part(f, "TipPad", Vector3.new(16, 0.06, 16), P(0, 0.08, tz + 8), Color3.fromRGB(78, 76, 72), { Material = Enum.Material.Concrete, CanCollide = false })
	part(f, "BayLineW", Vector3.new(0.5, 0.06, 16), P(-7, 0.14, tz + 8), C.Line, { CanCollide = false })
	part(f, "BayLineE", Vector3.new(0.5, 0.06, 16), P(7, 0.14, tz + 8), C.Line, { CanCollide = false })
	-- Company logo on the west wall, lit from above; safety sign above it.
	logoSign(f, "CompanyLogo", 5.4, P(-14.5, 4.2, tz + 0.3), Vector3.zAxis)
	local logoLamp = part(f, "CompanyLogoLamp", Vector3.new(2.4, 0.3, 0.6), P(-14.5, 7.35, tz + 0.5), Color3.fromRGB(255, 236, 190), { Material = Enum.Material.Neon, CanCollide = false })
	light(logoLamp, "SpotLight", { Face = Enum.NormalId.Bottom, Range = 9, Angle = 80, Brightness = 2, Color = Color3.fromRGB(255, 230, 190) })
	plate(f, "SafetySign", Vector3.new(8, 2.2, 0.2), P(-14.5, 9.4, tz + 0.3), Vector3.zAxis, Color3.fromRGB(230, 200, 40), "DAYS WITHOUT INCIDENT: 0", Color3.fromRGB(20, 20, 20))
	-- Bay sign and the rule on the east wall, a flood light on the gantry.
	plate(f, "BaySign", Vector3.new(9, 3, 0.2), P(14.5, 8.6, tz + 0.3), Vector3.zAxis, C.Dark, day.Bay.Label, Color3.fromRGB(240, 200, 70), "Bay")
	plate(f, "RuleSign", Vector3.new(11, 1.4, 0.2), P(14.5, 5.2, tz + 0.3), Vector3.zAxis, C.Dark, "DO NOT COMPACT WHAT YOU CANNOT NAME", Color3.fromRGB(230, 220, 200), nil, Enum.Font.GothamBold)
	local flood = part(f, "BayFlood", Vector3.new(2, 0.5, 1), P(0, 11.7, tz + 0.4), Color3.fromRGB(220, 225, 255), { Material = Enum.Material.Neon, CanCollide = false })
	light(flood, "PointLight", { Range = 42, Brightness = 1.2, Color = Color3.fromRGB(200, 210, 255), Shadows = true })
	-- Floodlight masts in the four corners of the yard, aimed at its middle.
	local yardMid = P(5, 0, -18)
	for k, spot in { { -42, 21 }, { 52, 21 }, { -42, tz + 3 }, { 52, tz + 3 } } do
		floodMast(f, "FloodMast", P(spot[1], 0, spot[2]), 20, yardMid, k <= 2)
	end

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

	-- Equipment locker: tall steel cabinet with a hazard stripe; pick what goes on your belt.
	local lk = Layout.EquipLocker
	local steel = Color3.fromRGB(78, 86, 92)
	local function lp(name, size, x, y, z, color, props)
		return part(sf, name, size, lk * CFrame.new(x, y, z), color, props)
	end
	local cabinet = lp("EquipLocker", Vector3.new(3.6, 6.4, 1.8), 0, 3.2, 0, steel, { Material = Enum.Material.DiamondPlate })
	for _, dx in { -0.9, 0.9 } do
		lp("LockerDoor", Vector3.new(1.7, 6, 0.1), dx, 3.2, -0.95, Color3.fromRGB(90, 98, 104), { Material = Enum.Material.Metal, CanCollide = false })
		for k = 0, 2 do
			lp("LockerVent", Vector3.new(1.1, 0.08, 0.06), dx, 5.6 - k * 0.22, -1.02, Color3.fromRGB(40, 44, 48), { CanCollide = false })
		end
		lp("LockerHandle", Vector3.new(0.12, 0.6, 0.12), dx + (if dx < 0 then 0.65 else -0.65), 3.2, -1.05, Color3.fromRGB(200, 200, 205), { Material = Enum.Material.Metal, CanCollide = false })
	end
	lp("LockerStripe", Vector3.new(3.6, 0.35, 0.05), 0, 0.5, -0.93, C.Hazard, { CanCollide = false })
	plate(sf, "LockerSign", Vector3.new(3.4, 0.7, 0.08), (lk * CFrame.new(0, 6.85, -0.8)).Position, lk.LookVector, C.Dark, "EQUIPMENT", Color3.fromRGB(240, 200, 70), nil, Enum.Font.GothamBlack)
	local lockerLamp = lp("LockerLamp", Vector3.new(2.4, 0.2, 0.5), 0, 7.6, -1.2, Color3.fromRGB(235, 240, 255), { Material = Enum.Material.Neon, CanCollide = false })
	light(lockerLamp, "SpotLight", { Face = Enum.NormalId.Bottom, Range = 10, Angle = 70, Brightness = 1.4, Color = Color3.fromRGB(225, 235, 255) })
	prompt(cabinet, "EquipLockerPrompt", "Pick equipment", "Equipment locker", Enum.KeyCode.E, 0.2, 9)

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
	spare:PivotTo(Layout.Facing(-36, 8, Vector3.zAxis)) -- north-west corner, clear of the turn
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
	local curbDepth = Layout.CurbDepth(i)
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
	-- A child's bike left on the lawn of stop 7 (No. 6).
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

---------------------------------------------------------------- street (ring road)
local function tree(f, pos: Vector3, height: number)
	part(f, "TreeTrunk", Vector3.new(1, height, 1), pos + Vector3.new(0, height / 2, 0), Color3.fromRGB(40, 32, 26), { Material = Enum.Material.Wood })
	part(f, "TreeCrown", Vector3.new(7, 7, 7), pos + Vector3.new(0, height + 1.5, 0), Color3.fromRGB(20, 30, 20), {
		Material = Enum.Material.Grass,
		Shape = Enum.PartType.Ball,
	})
end

-- The loop is built from RING_N straight pieces. Each piece is as long as the chord
-- of its outer edge, so neighbours meet exactly at the outer corners (no gaps) and
-- overlap a little on the inside at the rounded corners; every other piece sits 0.01
-- higher so the overlap always has a clear winner (no flicker).
local RING_N = 160

local function inArc(deg: number, from: number?, to: number?): boolean
	if not from or not to then
		return true
	end
	deg %= 360
	from %= 360
	to %= 360
	if from <= to then
		return deg >= from and deg <= to
	end
	return deg >= from or deg <= to
end

local function ringBand(f, name, r0: number, r1: number, top: number, color: Color3, material: Enum.Material, skipFrom: number?, skipTo: number?, onlyFrom: number?, onlyTo: number?)
	local step = 360 / RING_N
	local depth, mid = r1 - r0, (r0 + r1) / 2
	for k = 0, RING_N - 1 do
		local deg = (k + 0.5) * step
		local skip = skipFrom ~= nil and inArc(deg, skipFrom, skipTo)
		local only = onlyFrom == nil or inArc(deg, onlyFrom, onlyTo)
		if only and not skip then
			-- As long as the outer edge of this piece (straights: exact; corners: the
			-- outer chord, overlapping a little on the inside).
			local len = (Layout.RingPos((k + 1) * step, r1) - Layout.RingPos(k * step, r1)).Magnitude + 0.02
			local y = top - 0.5 + (if k % 2 == 0 then 0.01 else 0)
			local pos = Layout.RingPos(deg, mid, y)
			local cf = CFrame.lookAt(pos, pos + Layout.RingOutward(deg))
			part(f, name, Vector3.new(len, 1, depth), cf, color, { Material = material })
		end
	end
end

-- The depot road: from the gate north, widening into a mouth that meets the ring.
local MOUTH_FROM, MOUTH_TO = Layout.EntranceAngle - 16, Layout.EntranceAngle + 16

local function buildRingRoad(f)
	local R, half, walk = Layout.RingRadius, Layout.RoadHalf, Layout.WalkWidth
	-- One meadow under everything (inside and outside the ring).
	local meadow = 2 * (Layout.SquareHalf + 130)
	part(f, "Meadow", Vector3.new(meadow, 1, meadow), P(Layout.RingCenterXZ.X, -0.48, Layout.RingCenterXZ.Y), C.Grass, {
		Material = Enum.Material.Grass,
	})
	ringBand(f, "Asphalt", R - half, R + half, 0.1, C.Asphalt, Enum.Material.Asphalt)
	ringBand(f, "SidewalkOuter", R + half, R + half + walk, Layout.SidewalkTop, C.Sidewalk, Enum.Material.Concrete)
	ringBand(f, "SidewalkInner", R - half - walk, R - half, Layout.SidewalkTop, C.Sidewalk, Enum.Material.Concrete, MOUTH_FROM, MOUTH_TO)
	-- The mouth of the depot road (asphalt fan up to the ring) and the road to the gate.
	ringBand(f, "Asphalt", R - half - 30, R - half, 0.1, C.Asphalt, Enum.Material.Asphalt, nil, nil, MOUTH_FROM, MOUTH_TO)
	local mouthZ = Layout.RingCenterXZ.Y + Layout.SquareHalf - half - 30 + 2
	local roadLen = mouthZ - 24
	part(f, "DepotRoad", Vector3.new(16, 1, roadLen), P(0, -0.4, 24 + roadLen / 2), C.Asphalt, { Material = Enum.Material.Asphalt })
	for z = 28, mouthZ - 4, 8 do
		part(f, "CentreLine", Vector3.new(0.35, 0.05, 4), P(0, 0.13, z), C.Line, { CanCollide = false })
	end
	-- Dashed centre line round the ring.
	for k = 0, 89 do
		local deg = k * 4 + 1
		if not inArc(deg, Layout.EntranceAngle - 5, Layout.EntranceAngle + 5) then
			local pos = Layout.RingPos(deg, R, 0.13)
			part(f, "CentreLine", Vector3.new(0.35, 0.05, 4), CFrame.lookAt(pos, pos + Layout.RingTangent(deg)), C.Line, { CanCollide = false })
		end
	end
	-- A give-way line where the depot road meets the ring, and a sign.
	local gv = Layout.RingPos(Layout.EntranceAngle, R - half - 1.5, 0.13)
	part(f, "GiveWay", Vector3.new(40, 0.05, 0.5), gv, Color3.fromRGB(220, 220, 220), { CanCollide = false })
	local signPos = Layout.P(-14, 7.5, 60)
	plate(f, "DepotSign", Vector3.new(12, 2.4, 0.2), signPos, Vector3.zAxis, C.Dark, "BAG BUSTERS DEPOT", Color3.fromRGB(250, 204, 21), nil, Enum.Font.GothamBlack)
	part(f, "DepotSignPost", Vector3.new(0.4, 7.5, 0.4), Layout.P(-14, 3.75, 60.2), C.Fence)
	-- A few street lamps along the inner side and at the mouth.
	for _, deg in { 20, 60, 120, 160, 200, 240, 280, 320 } do
		local base = Layout.RingPos(deg, R - half - 2.5, 0)
		local out = Layout.RingOutward(deg)
		part(f, "LampPole", Vector3.new(0.5, 12, 0.5), base + Vector3.new(0, 6, 0), Color3.fromRGB(45, 45, 48))
		local head = part(f, "LampHead", Vector3.new(1.2, 0.4, 0.8), base + out * 1.3 + Vector3.new(0, 12, 0), C.Lamp, { Material = Enum.Material.Neon, CanCollide = false })
		light(head, "PointLight", { Range = 28, Brightness = 1.1, Color = C.Lamp, Shadows = false })
		f:SetAttribute("InnerLamps", (f:GetAttribute("InnerLamps") or 0) + 1)
		head:SetAttribute("StreetLamp", true)
	end
end

-- Playground on a free plot: sand, swings, a slide, a bench and one weak lamp.
local function buildPlayground(f)
	local g = folder(f, "Playground")
	local h = Layout.PlotCF(Layout.PlaygroundPlot)
	local function gp(name, size, x, y, z, color, props, rot)
		return part(g, name, size, h * CFrame.new(x, y, z) * (rot or CFrame.identity), color, props)
	end
	local depth = Layout.HouseX - Layout.CurbX - 3 -- from the sidewalk to the plot centre
	gp("Sand", Vector3.new(30, 0.2, 26), 0, 0.12, -2, Color3.fromRGB(120, 108, 84), { Material = Enum.Material.Sand })
	gp("Path", Vector3.new(3, 0.2, depth - 11), 0, 0.12, -11 - (depth - 11) / 2, C.Sidewalk, { Material = Enum.Material.Concrete })
	-- Fence with a gap for the path
	for _, seg in { { -15, -1.8 }, { 1.8, 15 } } do
		local len = seg[2] - seg[1]
		gp("PlayFence", Vector3.new(len, 1.2, 0.2), (seg[1] + seg[2]) / 2, 0.8, -15, Color3.fromRGB(120, 60, 50))
	end
	for _, sx in { -15, 15 } do
		gp("PlayFence", Vector3.new(0.2, 1.2, 26), sx, 0.8, -2, Color3.fromRGB(120, 60, 50))
	end
	gp("PlayFence", Vector3.new(30, 1.2, 0.2), 0, 0.8, 11, Color3.fromRGB(120, 60, 50))
	-- Swing set (frame + two swings, one hangs crooked)
	local metal = Color3.fromRGB(60, 70, 90)
	for _, sx in { -8, 0 } do
		for _, sz in { -1.6, 1.6 } do
			gp("SwingLeg", Vector3.new(0.4, 8.4, 0.4), sx, 4, sz, metal, nil, CFrame.Angles(sz > 0 and -0.2 or 0.2, 0, 0))
		end
	end
	gp("SwingBeam", Vector3.new(8.8, 0.4, 0.4), -4, 8, 0, metal)
	-- The straight swing (k = 1) is a model of its own: now and then a ghost girl sits on
	-- it and it swings (Ambient on the server decides, the clients animate it).
	local ghostSwing = Instance.new("Model")
	ghostSwing.Name = "GhostSwing"
	ghostSwing:SetAttribute("Hinge", h * Layout.GhostSwingHinge)
	ghostSwing.Parent = g
	for k, sx in { -6, -2 } do
		local tilt = if k == 2 then CFrame.Angles(0.35, 0, 0.1) else CFrame.identity
		for _, ox in { -0.7, 0.7 } do
			local c = gp("SwingChain", Vector3.new(0.1, 5.6, 0.1), sx + ox, 5.2, 0, Color3.fromRGB(150, 150, 150), { CanCollide = false }, tilt)
			if k == 1 then
				c.Parent = ghostSwing
			end
		end
		local seat = gp("SwingSeat", Vector3.new(1.8, 0.2, 0.8), sx, 2.4, if k == 2 then 1 else 0, Color3.fromRGB(40, 40, 40), nil, tilt)
		if k == 1 then
			seat.Parent = ghostSwing
			ghostSwing.PrimaryPart = seat
		end
	end
	-- Slide: ladder tower + chute
	gp("SlideTower", Vector3.new(3, 5, 3), 7, 2.5, 3, Color3.fromRGB(150, 60, 40))
	gp("SlideRoof", Vector3.new(3.6, 0.4, 3.6), 7, 7.5, 3, Color3.fromRGB(180, 150, 60))
	for _, ox in { -1.3, 1.3 } do
		gp("SlidePost", Vector3.new(0.3, 2.6, 0.3), 7 + ox, 6.2, 3 + ox, metal)
	end
	gp("SlideChute", Vector3.new(2, 0.3, 9), 7, 2.6, -3.7, Color3.fromRGB(190, 160, 60), nil, CFrame.Angles(math.rad(-30), 0, 0))
	-- Sandbox with a forgotten bucket, a bench, a lamp near the sidewalk
	gp("Sandbox", Vector3.new(6, 0.6, 6), -8, 0.3, -9, Color3.fromRGB(110, 80, 50), { Material = Enum.Material.Wood })
	gp("SandboxSand", Vector3.new(5.4, 0.62, 5.4), -8, 0.32, -9, Color3.fromRGB(170, 150, 110), { Material = Enum.Material.Sand })
	gp("Bucket", Vector3.new(0.8, 0.9, 0.8), -7, 1.05, -8.2, Color3.fromRGB(200, 40, 40), { Shape = Enum.PartType.Cylinder }, CFrame.Angles(0, 0, math.rad(90)))
	gp("BenchSeat", Vector3.new(5, 0.3, 1.4), 9, 1.6, -10, Color3.fromRGB(90, 66, 44), { Material = Enum.Material.Wood })
	gp("BenchBack", Vector3.new(5, 1.4, 0.3), 9, 2.4, -9.4, Color3.fromRGB(90, 66, 44), { Material = Enum.Material.Wood })
	local pole = gp("LampPole", Vector3.new(0.5, 10, 0.5), -3, 5, -13, Color3.fromRGB(45, 45, 48))
	local _ = pole
	local head = gp("LampHead", Vector3.new(1, 0.4, 1), -3, 10.2, -13, C.Lamp, { Material = Enum.Material.Neon, CanCollide = false })
	light(head, "PointLight", { Range = 22, Brightness = 0.8, Color = C.Lamp, Shadows = false })
	CollectionService:AddTag(head, "GM_FlickerLamp")
	plate(g, "PlaygroundSign", Vector3.new(6, 1.4, 0.2), (h * CFrame.new(-6, 3, -15.3)).Position, h.LookVector, Color3.fromRGB(40, 70, 40), "PLAYGROUND · CLOSED AT DUSK", Color3.fromRGB(230, 230, 210))
	-- Litter bins on posts (the stop's own pickup stands in a wheelie bin by the gate;
	-- DayConfig extras with Spot "litter" lie by the one at the back).
	for _, spot in { { -12, 7.6 }, { 12.5, -11.6 } } do
		gp("LitterPost", Vector3.new(0.3, 3, 0.3), spot[1], 1.5, spot[2] + 0.9, Color3.fromRGB(50, 56, 50))
		gp("LitterBin", Vector3.new(2, 1.6, 1.6), spot[1], 2, spot[2], Color3.fromRGB(40, 70, 46), { Shape = Enum.PartType.Cylinder }, CFrame.Angles(0, 0, math.rad(90)))
	end
end

-- The tower block ("Hollow Towers"): three storeys you can walk into. A stair runs up
-- along the east wall to floor 2 and along the west wall to floor 3; flat doors on the
-- back wall; garbage bags stand on the landings (DayConfig extras "tower1".."tower3").
local function buildTower(f)
	local g = folder(f, "Tower")
	local T = Layout.Tower
	local t = Layout.TowerCF()
	local W, D, FH = T.W, T.D, T.FloorH
	local wallC = Color3.fromRGB(110, 106, 100)
	local function tp(name, size, x, y, z, color, props, rot)
		return part(g, name, size, t * CFrame.new(x, y, z) * (rot or CFrame.identity), color, props)
	end
	local top = FH * T.Floors
	tp("TowerFloor", Vector3.new(W, 0.4, D), 0, 0.2, 0, Color3.fromRGB(70, 68, 64), { Material = Enum.Material.Concrete })
	-- Outer walls: back and sides solid, front with a door and a window per floor.
	tp("TowerBack", Vector3.new(W, top, 0.6), 0, top / 2, D / 2 - 0.3, wallC, { Material = Enum.Material.Brick })
	for _, sx in { -1, 1 } do
		tp("TowerSide", Vector3.new(0.6, top, D - 1.2), sx * (W / 2 - 0.3), top / 2, 0, wallC, { Material = Enum.Material.Brick })
	end
	local holes = { { X0 = -1.8, X1 = 1.8, Y0 = 0.4, Y1 = 7.6 } }
	for fl = 1, T.Floors do
		local y0 = (fl - 1) * FH
		table.insert(holes, { X0 = -7.5, X1 = -4, Y0 = y0 + 3, Y1 = y0 + 6.5 })
		table.insert(holes, { X0 = 4, X1 = 7.5, Y0 = y0 + 3, Y1 = y0 + 6.5 })
		if fl > 1 then
			table.insert(holes, { X0 = -1.4, X1 = 1.4, Y0 = y0 + 3, Y1 = y0 + 6 })
		end
	end
	wallWithHoles(g, "TowerFront", t * CFrame.new(0, 0, -D / 2 + 0.3), W, top, 0.6, holes, wallC, { Material = Enum.Material.Brick })
	for fl = 1, T.Floors do
		local y0 = (fl - 1) * FH
		for _, wx in { -5.75, 5.75 } do
			local lit = (fl + (if wx > 0 then 1 else 0)) % 3 == 0
			tp("TowerWindow", Vector3.new(3.5, 3.5, 0.15), wx, y0 + 4.75, -D / 2 + 0.25, if lit then Color3.fromRGB(150, 120, 80) else Color3.fromRGB(30, 38, 50), {
				Material = if lit then Enum.Material.Neon else Enum.Material.Glass,
				Transparency = if lit then 0.4 else 0.35,
			})
		end
		if fl > 1 then
			tp("StairWindow", Vector3.new(2.8, 3, 0.15), 0, y0 + 4.5, -D / 2 + 0.25, Color3.fromRGB(40, 48, 60), { Material = Enum.Material.Glass, Transparency = 0.35 })
		end
	end
	-- Slabs between floors, each with a stairwell opening where its stair arrives.
	local inner = W - 1.2
	for fl = 2, T.Floors do
		local y = (fl - 1) * FH
		-- Stair to floor 2 arrives on the east side at the back; to floor 3 on the west at the front.
		local east = fl == 2
		local holeX0, holeX1 = if east then 4.6 else -inner / 2, if east then inner / 2 else -4.6
		local holeZ0, holeZ1 = if east then -2 else -(D / 2 - 0.6), if east then D / 2 - 0.6 else 2
		-- Slab = full width minus the hole: a strip beside the hole and the rest in front/behind it.
		local sx0 = if east then -inner / 2 else -4.6
		local sx1 = if east then 4.6 else inner / 2
		tp("Slab", Vector3.new(sx1 - sx0, 0.5, D - 1.2), (sx0 + sx1) / 2, y, 0, Color3.fromRGB(90, 88, 84), { Material = Enum.Material.Concrete })
		local rz0, rz1 = if east then -(D / 2 - 0.6) else 2, if east then -2 else D / 2 - 0.6
		tp("Slab", Vector3.new(holeX1 - holeX0, 0.5, rz1 - rz0), (holeX0 + holeX1) / 2, y, (rz0 + rz1) / 2, Color3.fromRGB(90, 88, 84), { Material = Enum.Material.Concrete })
		local _ = holeZ0 + holeZ1
		-- Railing along the open side of the stairwell, open where the stair arrives.
		local r0, r1 = if east then holeZ0 else -2.5, if east then 3.4 else holeZ1
		tp("Railing", Vector3.new(0.2, 1.1, r1 - r0), if east then 4.5 else -4.5, y + 0.8, (r0 + r1) / 2, Color3.fromRGB(50, 50, 54))
	end
	tp("TowerRoof", Vector3.new(W + 0.6, 0.6, D + 0.6), 0, top + 0.3, 0, Color3.fromRGB(46, 44, 42))
	-- Stairs: 12 steps of 0.75 per floor.
	local function flight(y0: number, x: number, zFrom: number, zTo: number)
		local n = 12
		for s = 1, n do
			local z = zFrom + (zTo - zFrom) * (s - 0.5) / n
			local yTop = y0 + s * (FH / n)
			tp("Step", Vector3.new(3, yTop - y0, math.abs(zTo - zFrom) / n + 0.05), x, y0 + (yTop - y0) / 2, z, Color3.fromRGB(100, 96, 90), { Material = Enum.Material.Concrete })
		end
	end
	flight(0, 7, -5.4, 6.3) -- floor 1 -> 2, east wall, front to back
	flight(FH, -7, 6.3, -5.4) -- floor 2 -> 3, west wall, back to front
	-- Flat doors on the back wall of every floor, a weak bulb on every landing.
	for fl = 1, T.Floors do
		local y0 = (fl - 1) * FH + (if fl > 1 then 0.25 else 0.4)
		for k, dx in { -3.2, 2.2 } do
			tp("FlatDoor", Vector3.new(2.8, 6.6, 0.2), dx, y0 + 3.3, D / 2 - 0.7, Color3.fromRGB(70, 50, 40))
			local num = tostring(fl) .. (if k == 1 then "A" else "B")
			plate(g, "FlatNumber", Vector3.new(1, 0.6, 0.1), (t * CFrame.new(dx, y0 + 7.2, D / 2 - 0.82)).Position, -t.LookVector, Color3.fromRGB(200, 190, 160), num, Color3.fromRGB(30, 30, 30))
		end
		local bulb = tp("LandingBulb", Vector3.new(0.5, 0.5, 0.5), 0, (fl - 1) * FH + FH - 0.6, 3, Color3.fromRGB(255, 220, 170), { Material = Enum.Material.Neon, CanCollide = false, Shape = Enum.PartType.Ball })
		light(bulb, "PointLight", { Range = 13, Brightness = 0.55, Color = Color3.fromRGB(255, 205, 150) })
		if fl == 2 then
			CollectionService:AddTag(bulb, "GM_FlickerLamp")
		end
	end
	-- Entrance: canopy, sign, path to the sidewalk, lamp.
	tp("Canopy", Vector3.new(5, 0.3, 2.4), 0, 8, -D / 2 - 1.2, Color3.fromRGB(46, 44, 42))
	plate(g, "TowerSign", Vector3.new(7, 1.2, 0.2), (t * CFrame.new(0, 9, -D / 2 - 0.1)).Position, t.LookVector, C.Dark, "HOLLOW TOWERS", Color3.fromRGB(230, 220, 190))
	local frontToCurb = (Layout.Tower.Setback + D / 2 - 6) - Layout.CurbX - 3 - D / 2
	tp("Path", Vector3.new(4, 0.2, frontToCurb), 0, 0.12, -D / 2 - frontToCurb / 2, C.Sidewalk, { Material = Enum.Material.Concrete })
	local head = tp("EntranceLamp", Vector3.new(0.6, 0.6, 0.6), 2.8, 7.4, -D / 2 - 0.5, Color3.fromRGB(255, 210, 150), { Material = Enum.Material.Neon, CanCollide = false })
	light(head, "PointLight", { Range = 16, Brightness = 0.9, Color = Color3.fromRGB(255, 200, 140) })
	-- Bins beside the entrance (clear of the door)
	for _, bx in { -7.5, -4.6, 5.2 } do
		tp("TowerBin", Vector3.new(2.6, 3.6, 2.6), bx, 1.8, -D / 2 - 2.5, Color3.fromRGB(44, 52, 48))
	end
end

-- The garbage heap behind the tipping edge: a dirt pit with berms, a tally board and
-- a flood light. The heap itself (bags stacked on bags) is drawn by GameServer from
-- the run's bag count (Layout.HeapBagCF).
WorldBuilder.HeapStages = 8 -- kept for old callers
local BAG_COLORS = { Color3.fromRGB(18, 18, 20), Color3.fromRGB(24, 30, 24), Color3.fromRGB(34, 34, 38), Color3.fromRGB(22, 22, 30), Color3.fromRGB(150, 140, 110) }
-- One bag of the heap: a squashed, tied garbage bag like the ones at the curb (a few
-- in other colours). Solid, so the crew can climb the pile.
local function sphereMesh(p: BasePart)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
end
function WorldBuilder.HeapBag(parent: Instance, k: number, cf: CFrame): BasePart
	local color = if k % 11 == 7 then BAG_COLORS[5] elseif k % 6 == 2 then BAG_COLORS[2] else BAG_COLORS[(k % 3 == 0) and 3 or 1]
	local p = part(parent, "HeapBag", Vector3.new(2.5, 1.9, 2.3), cf, color, { Reflectance = 0.06, Material = Enum.Material.SmoothPlastic })
	sphereMesh(p)
	local knot = part(parent, "HeapKnot", Vector3.new(0.55, 0.6, 0.55), cf * CFrame.new(0, 0.95, 0.2), color, { CanCollide = false, CanQuery = false, CastShadow = false })
	sphereMesh(knot)
	return p
end

local function buildHeap(root)
	local f = folder(root, "Heap")
	local c = Layout.HeapCenter
	local tz = Layout.TipZ
	local dirt = Color3.fromRGB(46, 40, 32)
	part(f, "PitFloor", Vector3.new(74, 0.2, 30), P(0, 0.08, tz - 16), Color3.fromRGB(38, 33, 27), { Material = Enum.Material.Ground })
	-- Berms round the pit (west, east, south).
	for _, sx in { -1, 1 } do
		part(f, "Berm", Vector3.new(5, 3, 30), CFrame.new(P(sx * 38, 0.8, tz - 16)) * CFrame.Angles(0, 0, math.rad(sx * 18)), dirt, { Material = Enum.Material.Ground })
	end
	part(f, "Berm", Vector3.new(80, 3, 5), CFrame.new(P(0, 0.8, tz - 31.5)) * CFrame.Angles(math.rad(18), 0, 0), dirt, { Material = Enum.Material.Ground })
	-- The heap: stacked bags only (GameServer fills the folder).
	folder(f, "Bags")
	-- Tally boards: one facing the road, one facing the yard (GameServer writes them).
	plate(f, "HeapBoard", Vector3.new(10, 3, 0.2), P(24, 5.5, tz - 29), -Vector3.zAxis, C.Dark, "HEAP: 0 BAGS", Color3.fromRGB(250, 204, 21), nil, Enum.Font.GothamBlack)
	part(f, "HeapBoardPost", Vector3.new(0.4, 5.5, 0.4), P(24, 2.75, tz - 28.8), C.Fence)
	plate(f, "HeapBoard", Vector3.new(8, 2.4, 0.2), P(30, 4.5, tz - 1.2), Vector3.zAxis, C.Dark, "HEAP: 0 BAGS", Color3.fromRGB(250, 204, 21), nil, Enum.Font.GothamBlack)
	part(f, "HeapBoardPost", Vector3.new(0.4, 4.5, 0.4), P(30, 2.25, tz - 1.4), C.Fence)
	local flood = part(f, "HeapFlood", Vector3.new(1.6, 0.6, 1), P(-28, 13, tz - 8), Color3.fromRGB(230, 230, 255), { Material = Enum.Material.Neon, CanCollide = false })
	light(flood, "SpotLight", { Face = Enum.NormalId.Bottom, Range = 45, Angle = 90, Brightness = 1.5, Color = Color3.fromRGB(210, 215, 255) })
	part(f, "HeapFloodPole", Vector3.new(0.5, 13, 0.5), P(-28, 6.5, tz - 8), Color3.fromRGB(45, 45, 48))
	-- Two floodlight masts at the far corners of the pit, aimed into it.
	for _, sx in { -1, 1 } do
		floodMast(f, "FloodMast", P(sx * 33, 0, tz - 27), 18, P(0, 0, tz - 12), false)
	end
	local _ = c
end

local function buildStreet(root, day)
	local f = folder(root, "Street")
	buildRingRoad(f)
	for i, stop in day.Stops do
		if Layout.StopKind(i) == "house" then
			buildHouse(f, i, stop)
		else
			-- Playground and tower block: a street lamp at the curb like every house.
			local h = Layout.HouseCF(i)
			local cd = Layout.CurbDepth(i)
			local lf = folder(f, "Lamp" .. i)
			part(lf, "LampPole", Vector3.new(0.5, 12, 0.5), (h * CFrame.new(5, 6, -(cd - 2.6))).Position, Color3.fromRGB(45, 45, 48))
			part(lf, "LampArm", Vector3.new(0.3, 0.3, 2.8), h * CFrame.new(5, 12, -(cd - 1.3)), Color3.fromRGB(45, 45, 48))
			local head = part(lf, "LampHead", Vector3.new(1.2, 0.4, 0.8), Layout.LampPos(i), C.Lamp, { Material = Enum.Material.Neon, CanCollide = false })
			light(head, "PointLight", { Range = 30, Brightness = 1.4, Color = C.Lamp, Shadows = false })
		end
	end
	buildPlayground(f)
	buildTower(f)
	-- Back gardens: a dark tree line behind the plots (not where the tower and the
	-- playground stand), and small woods on the two empty corners.
	local pg, tw = Layout.StopAngle(Layout.PlaygroundStop), Layout.StopAngle(Layout.TowerStop)
	for deg = 0, 359, 9 do
		if not inArc(deg, tw - 12, tw + 12) and not inArc(deg, pg - 10, pg + 10) then
			tree(f, Layout.RingPos(deg + (deg % 3), Layout.RingRadius + 80 + (deg % 5), 0), 9 + (deg % 3))
		end
	end
	for _, corner in { 45, 225 } do
		for k = 0, 6 do
			local u = corner - 9 + k * 3
			tree(f, Layout.RingPos(u, Layout.RingRadius + 30 + (k * 11) % 34, 0), 8 + k % 4)
		end
	end
end

---------------------------------------------------------------- truck
-- Side livery of the truck box: two yellow stripes, the company logo and the lettering.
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
	frame(gui, { Position = UDim2.fromScale(0, 0.72), Size = UDim2.fromScale(1, 0.09), BackgroundColor3 = C.TruckAccent })
	frame(gui, { Position = UDim2.fromScale(0, 0.84), Size = UDim2.fromScale(1, 0.03), BackgroundColor3 = C.TruckAccent })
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
	line(COMPANY[1], 0.08, 0.24, Enum.Font.GothamBlack, C.TruckAccent).TextStrokeTransparency = 0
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
	-- Floor and sides fit between front and back wall: no two faces share a plane (that flickers).
	part(m, "CabFloor", Vector3.new(7, 0.4, 4.9), L(0, 2.5, -8.25), C.Truck, cabNo)
	part(m, "CabRoof", Vector3.new(7.6, 0.4, 5.5), L(0, 8.4, -8.25), C.Truck, cabNo)
	part(m, "CabFront", Vector3.new(7.6, 2.6, 0.3), L(0, 3.6, -10.85), C.Truck, cabNo)
	part(m, "CabBack", Vector3.new(7.6, 5.5, 0.3), L(0, 5.45, -5.65), C.Truck, cabNo)
	for _, x in { -3.65, 3.65 } do
		part(m, "CabSide", Vector3.new(0.3, 2.6, 4.9), L(x, 3.6, -8.25), C.TruckAccent, cabNo)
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
		unit.TextColor3 = C.TruckAccent
		unit.TextStrokeTransparency = 0
		unit.Parent = gui
		gui.Parent = door
	end
	-- Rear warning above the hopper
	local rearSign = plate(m, "RearSign", Vector3.new(6.4, 0.9, 0.1), Vector3.new(0, 8.15, 9.06), Vector3.zAxis, C.Hazard, "DON'T COMPACT IF IT MOVES", Color3.fromRGB(20, 20, 20), nil, Enum.Font.GothamBlack)
	local rearLabel = rearSign:FindFirstChild("Label", true)
	if rearLabel and rearLabel:IsA("TextLabel") then
		rearLabel.TextWrapped = false -- always one line
	end

	local function lamp(name, size, cf, color, lightClass, props)
		local p = part(m, name, size, cf, color, { Material = Enum.Material.Neon, CanCollide = false })
		p:SetAttribute("LampColor", color)
		if lightClass then
			light(p, lightClass, props)
		end
		return p
	end
	for _, x in { -2.8, 2.8 } do
		local headlight = lamp("Headlight", Vector3.new(1.2, 0.8, 0.1), L(x, 3, -11.06), Color3.fromRGB(255, 246, 225), "SpotLight", {
			Face = Enum.NormalId.Front,
			Range = 70,
			Angle = 80,
			Brightness = 6,
			Color = Color3.fromRGB(255, 244, 220),
		})
		-- Low beam: a soft pool of light on the road right in front of the truck.
		light(headlight, "PointLight", { Range = 16, Brightness = 1.4, Color = Color3.fromRGB(255, 236, 200), Shadows = false })
		lamp("Taillight", Vector3.new(0.8, 0.8, 0.1), L(x * 1.2, 3.2, 11.14), Color3.fromRGB(220, 30, 30), "PointLight", {
			Range = 8,
			Brightness = 1,
			Color = Color3.fromRGB(255, 40, 40),
		})
	end
	-- Yellow-white light bar on the cab roof; the client alternates it while the engine runs.
	part(m, "LightBarBase", Vector3.new(6.6, 0.3, 1.2), L(0, 8.75, -9.3), Color3.fromRGB(30, 30, 32), cabNo)
	for k, x in { -2.4, -0.8, 0.8, 2.4 } do
		local amber = k == 1 or k == 4
		local c = if amber then Color3.fromRGB(255, 190, 20) else Color3.fromRGB(240, 240, 255)
		local seg = lamp("LightBar", Vector3.new(1.4, 0.45, 0.95), L(x, 9.12, -9.3), c, "PointLight", {
			Range = if amber then 22 else 16,
			Brightness = if amber then 1.8 else 1.2,
			Color = if amber then Color3.fromRGB(255, 180, 30) else Color3.fromRGB(235, 240, 255),
		})
		seg:SetAttribute("Phase", k % 2)
	end
	lamp("Beacon", Vector3.new(1, 0.5, 1), L(0, 9.15, 8.3), Color3.fromRGB(255, 190, 20), "PointLight", {
		Range = 20,
		Brightness = 1.4,
		Color = Color3.fromRGB(255, 180, 30),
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
	part(m, "Toolbox", Vector3.new(1.6, 0.9, 1.1), L(1.8, rackY + 0.45, -3), C.TruckAccent, gear)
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
		local r = part(m, "ReverseLight", Vector3.new(0.7, 0.5, 0.1), L(x, 3.2, 11.14), Color3.fromRGB(90, 90, 86), { CanCollide = false })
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
-- An old beige CRT computer: the BAG BUSTERS incident database (GameServer opens it
-- for whoever uses the prompt). `base` stands on the floor, LookVector = where the
-- screen faces. On a desk at home, on a steel cabinet in the depot.
local function computer(parent, name: string, base: CFrame, onDesk: boolean)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	local function cp(n, size, x, y, z, color, props)
		return part(m, n, size, base * CFrame.new(x, y, z), color, props)
	end
	local top
	if onDesk then
		top = 2.6
		cp("DeskTop", Vector3.new(3, 0.2, 2), 0, top - 0.1, 0, Color3.fromRGB(96, 72, 50), { Material = Enum.Material.Wood })
		for _, lx in { -1.35, 1.35 } do
			for _, lz in { -0.85, 0.85 } do
				cp("DeskLeg", Vector3.new(0.2, top - 0.2, 0.2), lx, (top - 0.2) / 2, lz, Color3.fromRGB(80, 60, 42), { Material = Enum.Material.Wood })
			end
		end
		cp("Chair", Vector3.new(1.4, 0.2, 1.4), 0, 1.6, -1.8, Color3.fromRGB(40, 40, 44))
		cp("ChairBack", Vector3.new(1.4, 1.6, 0.2), 0, 2.5, -2.5, Color3.fromRGB(40, 40, 44))
	else
		top = 3
		cp("Cabinet", Vector3.new(2.4, top, 1.8), 0, top / 2, 0, Color3.fromRGB(70, 76, 82), { Material = Enum.Material.DiamondPlate })
		cp("CabinetSign", Vector3.new(2, 0.5, 0.05), 0, top - 0.5, -0.93, C.Hazard)
	end
	local beige = Color3.fromRGB(196, 186, 160)
	cp("Monitor", Vector3.new(1.8, 1.5, 1.5), 0, top + 0.85, 0.15, beige)
	cp("MonitorBase", Vector3.new(1, 0.2, 0.8), 0, top + 0.1, 0.15, beige)
	cp("Keyboard", Vector3.new(1.6, 0.12, 0.55), 0, top + 0.06, -0.75, beige)
	cp("Tower", Vector3.new(0.6, 1.4, 1.4), if onDesk then -1.1 else 0.95, top + 0.7, 0.2, beige)
	local screen = cp("Screen", Vector3.new(1.45, 1.1, 0.05), 0, top + 0.9, -0.62, Color3.fromRGB(8, 22, 12), { Material = Enum.Material.Neon, CanCollide = false })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ScreenGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 80
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "Label"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "BAG BUSTERS\nINCIDENT DB\n\n> READY_"
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Font = Enum.Font.Code
	t.TextColor3 = Color3.fromRGB(90, 255, 120)
	t.Parent = gui
	gui.Parent = screen
	light(screen, "SurfaceLight", { Face = Enum.NormalId.Front, Range = 7, Angle = 120, Brightness = 0.6, Color = Color3.fromRGB(90, 255, 120) })
	local pp = prompt(screen, "DatabasePrompt", "Open database", "Incident database", Enum.KeyCode.E, 0, 8)
	pp.Enabled = true
	CollectionService:AddTag(m, "GM_Computer")
	return m
end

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
		EquipLocker = root.Depot.SupplyCounter:FindFirstChild("EquipLocker"),
		EquipLockerPrompt = root.Depot.SupplyCounter:FindFirstChild("EquipLocker") and root.Depot.SupplyCounter.EquipLocker:FindFirstChild("EquipLockerPrompt"),
		Street = root.Street,
		Runtime = root:FindFirstChild("Runtime") or folder(root, "Runtime"),
		Home = root:FindFirstChild("Home"),
	}
end

-- The crew's house, far outside the playable area: a study, hallway, bathroom and a
-- living room with a kitchen downstairs; a stairwell to the upstairs corridor with the
-- bedroom, a kids' room and a box room; a cellar with boiler, fuse box and dripping
-- water. Weak, flickering bulbs and noises from other rooms (GM_HomeNoise). After the night shift the crew is sent here; every
-- anomaly of the day can follow them home and shows itself at one "station", where a
-- countermeasure (HomeCatalog) can be bought with a prompt. Sign parts (HomeSign) are
-- shown while a threat is active, Done parts (HomeDone) once it was countered;
-- HomeNight (server) switches them. Below the house lies the dark scare stage.
local function buildHome(root)
	local f = folder(root, "Home")
	local h = Layout.Home
	local function hp(name, size, x, y, z, color, props, rot)
		return part(f, name, size, h * CFrame.new(x, y, z) * (rot or CFrame.identity), color, props)
	end
	local wallC = Color3.fromRGB(132, 124, 106)
	local hallC = Color3.fromRGB(108, 104, 94)
	local upC = Color3.fromRGB(118, 108, 96) -- faded upstairs wallpaper
	local cellarC = Color3.fromRGB(78, 78, 76)
	local door = { Y0 = 0, Y1 = 7.5 }
	local U = 9.4 -- upstairs floor level
	local B = -9.4 -- cellar floor level
	-- Wall along Z at x, from z0 to z1, standing on y0 (height ht); holes in world z.
	local function zWall(name, x, z0, z1, holes, color, y0, ht)
		local zc = (z0 + z1) / 2
		local local_ = {}
		for _, hole in holes do
			table.insert(local_, { X0 = zc - hole.Z1, X1 = zc - hole.Z0, Y0 = hole.Y0, Y1 = hole.Y1 })
		end
		wallWithHoles(f, name, h * CFrame.new(x, y0 or 0, zc) * CFrame.Angles(0, math.rad(90), 0), z1 - z0, ht or 9, 0.4, local_, color or wallC)
	end
	-- Wall along X at z, from x0 to x1, standing on y0; holes in world x.
	local function xWall(name, z, x0, x1, holes, color, y0, ht)
		local xc = (x0 + x1) / 2
		local local_ = {}
		for _, hole in holes do
			table.insert(local_, { X0 = hole.X0 - xc, X1 = hole.X1 - xc, Y0 = hole.Y0, Y1 = hole.Y1 })
		end
		wallWithHoles(f, name, h * CFrame.new(xc, y0 or 0, z), x1 - x0, ht or 9, 0.4, local_, color or wallC)
	end
	-- A floor / ceiling slab covering x0..x1, z0..z1 with its top at y.
	local function slab(name, x0, x1, z0, z1, y, color, props)
		return hp(name, Vector3.new(x1 - x0, 0.4, z1 - z0), (x0 + x1) / 2, y - 0.2, (z0 + z1) / 2, color, props)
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
	-- Shown until the action was bought (decoys: e.g. the dolls before they are turned).
	local function undo(p: BasePart, variant: string)
		p:SetAttribute("HomeUndo", variant)
		p:SetAttribute("ShowT", p.Transparency)
		return p
	end
	-- `stand` (house coordinates): where to stand to use it (tests only).
	local function station(p: BasePart, variant: string, object: string, stand: Vector3)
		p:SetAttribute("HomeStation", variant)
		p:SetAttribute("Stand", stand)
		prompt(p, "CurePrompt", "Use", object, Enum.KeyCode.E, 0.6, 8)
		return p
	end
	-- Somewhere the house makes noises from (client: creaks, a thud, a door).
	local function noise(x, y, z)
		local p = hp("NoiseSpot", Vector3.new(0.4, 0.4, 0.4), x, y, z, Color3.new(0, 0, 0), { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		CollectionService:AddTag(p, "GM_HomeNoise")
		return p
	end
	local function bulb(name, x, y, z, range, brightness, flicker)
		local b = hp(name, Vector3.new(0.6, 0.6, 0.6), x, y, z, Color3.fromRGB(255, 225, 170), { Material = Enum.Material.Neon, CanCollide = false, Shape = Enum.PartType.Ball })
		light(b, "PointLight", { Range = range, Brightness = brightness, Color = Color3.fromRGB(255, 205, 150), Shadows = true })
		if flicker then
			CollectionService:AddTag(b, "GM_FlickerLamp")
		end
		return b
	end
	local no = { CanCollide = false }
	-- A window in an outer wall (the wall itself leaves the hole). `axis` is the wall's
	-- normal ("X" or "Z"), `inward` (+1/-1) which side of it the room is on.
	-- Prepared for a later window anomaly: the glass is tagged GM_HomeWindow and carries
	-- WindowId and OutsideCF (a spot just outside, facing in); a hidden curtain
	-- (HomeWindowCurtain = id, ShowT) can be drawn by setting its Transparency to ShowT.
	local function window(id: string, x, y, z, axis: string, w, ht, inward: number, frosted: boolean?)
		local cf = h * CFrame.new(x, y, z) * (if axis == "X" then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity)
		local trim = Color3.fromRGB(206, 200, 186)
		local glass = part(f, "WindowPane", Vector3.new(w, ht, 0.1), cf, if frosted then Color3.fromRGB(200, 210, 215) else Color3.fromRGB(22, 28, 40), {
			Material = Enum.Material.Glass,
			Transparency = if frosted then 0.25 else 0.55,
			CanCollide = true,
		})
		glass:SetAttribute("WindowId", id)
		glass:SetAttribute("OutsideCF", cf * CFrame.new(0, -0.5, -inward * 2.5) * CFrame.Angles(0, if inward > 0 then math.pi else 0, 0))
		CollectionService:AddTag(glass, "GM_HomeWindow")
		-- Frame and sill sit inside the opening, so none of their faces share a plane
		-- with the wall's reveal (that flickers).
		for _, sx in { -1, 1 } do
			part(f, "WindowFrame", Vector3.new(0.25, ht - 0.2, 0.56), cf * CFrame.new(sx * (w / 2 - 0.125), 0.1, 0), trim, no)
		end
		part(f, "WindowFrame", Vector3.new(w - 0.5, 0.25, 0.56), cf * CFrame.new(0, ht / 2 - 0.125, 0), trim, no)
		part(f, "WindowSill", Vector3.new(w + 0.6, 0.2, 1.1), cf * CFrame.new(0, -ht / 2 + 0.1, inward * 0.25), trim, no)
		if not frosted then
			part(f, "WindowMullion", Vector3.new(0.12, ht - 0.45, 0.16), cf * CFrame.new(0, -0.025, 0), trim, no)
		end
		local curtain = part(f, "WindowCurtain", Vector3.new(w + 0.4, ht + 0.3, 0.08), cf * CFrame.new(0, 0.1, inward * 0.6), Color3.fromRGB(110, 40, 40), {
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		curtain:SetAttribute("HomeWindowCurtain", id)
		curtain:SetAttribute("ShowT", 0)
		curtain.Transparency = 1
		return glass
	end
	local function frame(name, x, y, z, w, ht, axis, color)
		-- A picture on a wall: dark frame with a faded canvas (axis = wall normal).
		local rot = if axis == "X" then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
		hp(name, Vector3.new(w + 0.3, ht + 0.3, 0.12), x, y, z, Color3.fromRGB(40, 30, 24), no, rot)
		hp(name .. "Canvas", Vector3.new(w, ht, 0.14), x, y, z, color, no, rot)
	end

	---------------------------------------------------------------- ground floor
	-- Study (x -8..8, z -7..7): the old bedroom; the desk with the PC (WorldBuilder.computer).
	slab("Floor", -8, 8, -7, 7, 0, Color3.fromRGB(96, 70, 50), { Material = Enum.Material.WoodPlanks })
	slab("Ceiling", -8, 8, -7, 7, 9.4, Color3.fromRGB(170, 166, 156))
	xWall("WallBack", 7, -8, 8, { { X0 = -6.5, X1 = -3.5, Y0 = 3.5, Y1 = 6.5 } })
	hp("WallLeft", Vector3.new(0.4, 9, 14), -8, 4.5, 0, wallC)
	zWall("WallRight", 8, -7, 7, { { Z0 = -5, Z1 = -1.5, Y0 = door.Y0, Y1 = door.Y1 } })
	wallWithHoles(f, "WallFront", h * CFrame.new(0, 0, -7), 16, 9, 0.4, { { X0 = -2.5, X1 = 2.5, Y0 = 3, Y1 = 7 } }, wallC)
	window("study", 0, 5, -7, "Z", 5, 4, 1)
	window("study_back", -5, 5, 7, "Z", 3, 3, -1)
	hp("Rug", Vector3.new(5, 0.1, 3.4), -1.5, 0.05, 1, Color3.fromRGB(100, 42, 38), { Material = Enum.Material.Fabric })
	hp("Bookshelf", Vector3.new(1.2, 7, 4.4), -7.2, 3.5, -3.5, Color3.fromRGB(70, 50, 36), { Material = Enum.Material.Wood })
	for k = 0, 3 do
		hp("Books", Vector3.new(0.9, 1.2, 3.8), -7, 1.4 + k * 1.6, -3.5, Color3.fromRGB(70 + k * 20, 40 + k * 8, 36), no)
	end
	hp("Armchair", Vector3.new(2.6, 1.6, 2.6), 4.5, 0.8, -4.2, Color3.fromRGB(70, 46, 44), { Material = Enum.Material.Fabric })
	hp("ArmchairBack", Vector3.new(2.6, 2.6, 0.6), 4.5, 2.1, -5.4, Color3.fromRGB(70, 46, 44), { Material = Enum.Material.Fabric })
	hp("Uniform", Vector3.new(1.8, 2.4, 0.3), -7.6, 5, 2, Color3.fromRGB(236, 234, 226), { Material = Enum.Material.Fabric })
	hp("UniformStripe", Vector3.new(1.82, 0.2, 0.32), -7.6, 4.6, 2, Color3.fromRGB(240, 186, 24), { Material = Enum.Material.Neon })
	frame("Portrait", 7.75, 5.5, 3.5, 2.2, 3, "X", Color3.fromRGB(70, 66, 58))
	local studyLamp = hp("DeskLamp", Vector3.new(0.6, 0.5, 0.6), -6.5, 3.1, 2.6, Color3.fromRGB(255, 220, 170), { Material = Enum.Material.Neon, CanCollide = false })
	light(studyLamp, "PointLight", { Range = 9, Brightness = 0.5, Color = Color3.fromRGB(255, 205, 150) })

	-- Hallway (x 8..14, z -7..21): front door at the north end, thermostat, coat rack.
	slab("HallFloor", 8, 14, -7, 21, 0, Color3.fromRGB(86, 64, 46), { Material = Enum.Material.WoodPlanks })
	hp("HallRunner", Vector3.new(2.6, 0.1, 22), 11, 0.05, 8, Color3.fromRGB(64, 40, 36), { Material = Enum.Material.Fabric })
	-- Ceiling only over the single-storey part; upstairs covers z 3..21.
	slab("HouseCeiling", 8, 30, -7, 3, 9.4, Color3.fromRGB(165, 160, 150))
	zWall("HallWallL", 8, 7, 21, {}, hallC)
	zWall("HallWallR", 14, -7, 21, {
		{ Z0 = -4, Z1 = -0.5, Y0 = door.Y0, Y1 = door.Y1 },
		{ Z0 = 10, Z1 = 14, Y0 = door.Y0, Y1 = door.Y1 },
	}, hallC)
	xWall("HallEnd", -7, 8, 14, { { X0 = 9.5, X1 = 12.5, Y0 = 4, Y1 = 7 } }, hallC)
	window("hall", 11, 5.5, -7, "Z", 3, 3, 1)
	xWall("HallFront", 21, 8, 14, {}, hallC)
	CollectionService:AddTag(bulb("HallBulb", 11, 8.6, 6, 14, 0.5, false), "GM_FlickerLamp")
	-- GHOST: a shadow at the front door; a salt line keeps it out.
	station(hp("FrontDoor", Vector3.new(4, 7.5, 0.3), 11, 3.75, 20.65, Color3.fromRGB(76, 50, 32), { Material = Enum.Material.Wood }), "shadow", "Front door", Vector3.new(11, 3, 16))
	hp("DoorKnob", Vector3.new(0.3, 0.3, 0.3), 12.4, 3.6, 20.45, Color3.fromRGB(200, 170, 90), { Material = Enum.Material.Metal, CanCollide = false })
	sign(hp("ShadowBody", Vector3.new(1.6, 4.6, 0.5), 11, 2.5, 17.6, Color3.fromRGB(4, 4, 6), { CanCollide = false, Transparency = 0.12, CastShadow = false }), "shadow")
	sign(hp("ShadowHead", Vector3.new(1.3, 1.3, 1.3), 11, 5.5, 17.6, Color3.fromRGB(4, 4, 6), { CanCollide = false, Transparency = 0.12, CastShadow = false, Shape = Enum.PartType.Ball }), "shadow")
	done(hp("SaltLine", Vector3.new(4.2, 0.08, 0.5), 11, 0.05, 19.9, Color3.fromRGB(240, 240, 235), { CanCollide = false, Material = Enum.Material.Sand }), "shadow")
	-- FROST WRAITH: the thermostat; the frost shows on the living room window.
	station(hp("Thermostat", Vector3.new(0.25, 1, 0.7), 8.33, 4.5, 12, Color3.fromRGB(225, 220, 205)), "cold", "Thermostat", Vector3.new(11, 3, 12))
	done(hp("ThermostatOn", Vector3.new(0.05, 0.35, 0.45), 8.48, 4.6, 12, Color3.fromRGB(255, 140, 40), { Material = Enum.Material.Neon, CanCollide = false }), "cold")
	hp("CoatRack", Vector3.new(0.3, 6, 0.3), 13.4, 3, 18.5, Color3.fromRGB(60, 44, 32), no)
	hp("Coat", Vector3.new(1.1, 2.8, 0.8), 13.3, 4.2, 18.5, Color3.fromRGB(40, 44, 50), { Material = Enum.Material.Fabric, CanCollide = false })
	frame("HallPicture", 8.25, 5.5, 2, 1.6, 2, "X", Color3.fromRGB(60, 70, 64))
	noise(11, 8, 0)

	-- Bathroom (x 14..24, z -7..3)
	slab("BathFloor", 14, 24, -7, 3, 0, Color3.fromRGB(190, 195, 190), { Material = Enum.Material.Slate })
	xWall("BathFront", -7, 14, 24, { { X0 = 17, X1 = 21, Y0 = 5.5, Y1 = 7.5 } })
	window("bath", 19, 6.5, -7, "Z", 4, 2, 1, true)
	zWall("BathWallR", 24, -7, 3, {})
	xWall("LivingSplit", 3, 14, 30, {})
	hp("Bathtub", Vector3.new(6, 1.8, 3), 19, 0.9, -5.3, Color3.fromRGB(225, 225, 220))
	local water = hp("BathWater", Vector3.new(5.4, 0.1, 2.4), 19, 1.65, -5.3, Color3.fromRGB(110, 130, 120), { CanCollide = false })
	water:SetAttribute("NormalColor", water.Color)
	local toxic = sign(hp("ToxicGlow", Vector3.new(5.3, 0.12, 2.3), 19, 1.7, -5.3, Color3.fromRGB(90, 255, 80), { Material = Enum.Material.Neon, CanCollide = false }), "radioactive")
	light(toxic, "PointLight", { Range = 16, Brightness = 1.4, Color = Color3.fromRGB(110, 255, 90), Enabled = false })
	hp("Toilet", Vector3.new(1.4, 1.6, 2), 22.8, 0.8, 1.6, Color3.fromRGB(225, 225, 220))
	hp("Sink", Vector3.new(1.4, 0.4, 1.8), 23, 3, -1, Color3.fromRGB(225, 225, 220))
	-- TOXIC WASTE: iodine pills in the medicine cabinet.
	station(hp("MedicineCabinet", Vector3.new(0.5, 2, 1.6), 23.6, 5.4, -1, Color3.fromRGB(230, 230, 226)), "radioactive", "Medicine cabinet", Vector3.new(20.5, 3, -1))
	hp("CabinetCross", Vector3.new(0.05, 0.6, 0.2), 23.33, 5.6, -1, Color3.fromRGB(200, 40, 40), no)
	hp("CabinetCross2", Vector3.new(0.05, 0.2, 0.6), 23.33, 5.6, -1, Color3.fromRGB(200, 40, 40), no)
	bulb("BathBulb", 19, 8.6, -2, 11, 0.35, true)

	-- Living room + kitchen (x 14..30, z 3..21); the door in the east wall leads to the stairs.
	slab("LivingFloor", 14, 30, 3, 21, 0, Color3.fromRGB(94, 70, 50), { Material = Enum.Material.WoodPlanks })
	zWall("LivingWallR", 30, 3, 21, { { Z0 = 3.6, Z1 = 6.6, Y0 = door.Y0, Y1 = door.Y1 } })
	xWall("LivingBack", 21, 14, 30, { { X0 = 15.5, X1 = 19.5, Y0 = 3, Y1 = 7 }, { X0 = 21, X1 = 27, Y0 = 4, Y1 = 7 } })
	window("kitchen", 24, 5.5, 21, "Z", 6, 3, -1)
	window("living", 17.5, 5, 21, "Z", 4, 4, -1)
	local frost = sign(hp("FrostWindow", Vector3.new(4, 3.8, 0.15), 17.5, 5.1, 20.6, Color3.fromRGB(210, 235, 255), { Material = Enum.Material.Ice, Transparency = 0.15, CanCollide = false }), "cold")
	light(frost, "PointLight", { Range = 14, Brightness = 0.9, Color = Color3.fromRGB(150, 200, 255), Enabled = false })
	hp("Sofa", Vector3.new(2.6, 2, 6), 22.5, 1, 13, Color3.fromRGB(62, 52, 70), { Material = Enum.Material.Fabric })
	hp("SofaBack", Vector3.new(0.8, 3.2, 6), 21.4, 1.6, 13, Color3.fromRGB(62, 52, 70), { Material = Enum.Material.Fabric })
	hp("TVStand", Vector3.new(1.6, 2, 4.4), 29, 1, 13, Color3.fromRGB(46, 36, 28), { Material = Enum.Material.Wood })
	hp("TVBody", Vector3.new(0.6, 2.7, 4.1), 29.2, 3.35, 13, Color3.fromRGB(25, 25, 28))
	-- STATIC HEAD: the TV turns itself on; tin foil shuts it up.
	local screen = station(hp("TV", Vector3.new(0.1, 2.3, 3.7), 28.86, 3.35, 13, Color3.fromRGB(10, 10, 12)), "radio", "Television", Vector3.new(25.5, 3, 13))
	light(screen, "PointLight", { Name = "Light", Range = 16, Brightness = 1.5, Color = Color3.fromRGB(200, 210, 230), Enabled = false })
	screen:SetAttribute("Mode", "static")
	done(hp("TVFoil", Vector3.new(0.9, 2.9, 4.4), 29.1, 3.35, 13, Color3.fromRGB(200, 200, 205), { Material = Enum.Material.Foil, CanCollide = false }), "radio")
	local floorLamp = hp("FloorLampShade", Vector3.new(1.4, 1.2, 1.4), 16, 6, 19.5, Color3.fromRGB(240, 210, 170), { Material = Enum.Material.Neon, CanCollide = false })
	hp("FloorLampPole", Vector3.new(0.2, 5.4, 0.2), 16, 2.7, 19.5, Color3.fromRGB(40, 40, 40), no)
	light(floorLamp, "PointLight", { Range = 12, Brightness = 0.35, Color = Color3.fromRGB(255, 200, 140) })
	hp("Counter", Vector3.new(8, 3, 1.8), 24, 1.5, 20, Color3.fromRGB(160, 155, 140))
	hp("Fridge", Vector3.new(2.4, 7, 2.4), 28.5, 3.5, 19.5, Color3.fromRGB(205, 208, 205))
	hp("KitchenTable", Vector3.new(3, 0.3, 3), 19, 2.8, 7, Color3.fromRGB(110, 82, 56), { Material = Enum.Material.Wood })
	hp("KitchenTableLeg", Vector3.new(0.4, 2.7, 0.4), 19, 1.35, 7, Color3.fromRGB(86, 66, 46), no)
	frame("LivingPicture", 14.25, 5.5, 13, 3, 2, "X", Color3.fromRGB(80, 60, 50))
	-- SCUTTLER: something in the walls behind the vent; a trap in front of it.
	station(hp("Trap", Vector3.new(0.1, 0.9, 1.8), 14.25, 0.8, 17, Color3.fromRGB(120, 120, 124), { Material = Enum.Material.DiamondPlate }), "runner", "Wall vent", Vector3.new(17, 3, 16.5))
	done(hp("MouseTrap", Vector3.new(0.7, 0.15, 1.1), 15.1, 0.08, 17, Color3.fromRGB(170, 130, 80), { Material = Enum.Material.Wood, CanCollide = false }), "runner")
	noise(22, 8, 12)

	---------------------------------------------------------------- stairwell (x 30..38, z 3..21)
	-- Landing by the living-room door; stairs up on the west side, down on the east side.
	slab("StairLanding", 30, 38, 3, 6.6, 0, Color3.fromRGB(80, 60, 44), { Material = Enum.Material.WoodPlanks })
	slab("UnderStairFloor", 30, 34, 6.6, 21, 0, Color3.fromRGB(72, 56, 42), { Material = Enum.Material.WoodPlanks })
	xWall("StairSouth", 3, 30, 38, {}, hallC)
	zWall("StairEast", 38, 3, 21, { { Z0 = 4, Z1 = 6, Y0 = 4, Y1 = 7 } }, hallC)
	window("stairs", 38, 5.5, 5, "X", 2, 3, -1)
	xWall("StairNorth", 21, 30, 38, {}, hallC)
	zWall("StairSplit", 34, 6.6, 21, {}, hallC)
	local steps = 14
	local run = (18.6 - 6.6) / steps
	for k = 1, steps do
		local top = U * k / steps
		hp("StepUp", Vector3.new(3.4, top, run), 32.1, top / 2, 6.6 + (k - 0.5) * run, Color3.fromRGB(84, 62, 44), { Material = Enum.Material.WoodPlanks })
		local down = -U * k / steps -- cellar floor B = -U
		if down - B > 0.05 then
			hp("StepDown", Vector3.new(3.4, down - B, run), 35.9, (B + down) / 2, 6.6 + (k - 0.5) * run, Color3.fromRGB(70, 66, 60), { Material = Enum.Material.Concrete })
		end
	end
	hp("StairRail", Vector3.new(0.2, 0.2, 12.6), 30.6, U * 0.5 + 3, 12.6, Color3.fromRGB(70, 50, 36), no, CFrame.Angles(math.atan2(U, 12), 0, 0))
	CollectionService:AddTag(bulb("StairBulb", 34, 8.5, 4.8, 12, 0.35, true), "GM_FlickerLamp")
	noise(32, 14, 12)

	---------------------------------------------------------------- upstairs (floor y 9.4, x 8..38, z 3..21)
	local upFloor = Color3.fromRGB(88, 66, 48)
	slab("UpFloor", 8, 30.4, 3, 21, U, upFloor, { Material = Enum.Material.WoodPlanks })
	slab("UpFloorEast", 33.8, 38, 3, 21, U, upFloor, { Material = Enum.Material.WoodPlanks })
	slab("UpFloorLanding", 30.4, 33.8, 3, 6.6, U, upFloor, { Material = Enum.Material.WoodPlanks })
	slab("UpFloorStairTop", 30.4, 33.8, 18.6, 21, U, upFloor, { Material = Enum.Material.WoodPlanks })
	slab("Roof", 8, 38, 3, 21, U + 9.4, Color3.fromRGB(150, 146, 136))
	-- Outer walls
	xWall("UpSouth", 3, 8, 38, { { X0 = 13.5, X1 = 17.5, Y0 = 3.5, Y1 = 6.5 }, { X0 = 24.5, X1 = 27.5, Y0 = 3.5, Y1 = 6.5 } }, upC, U)
	window("bedroom", 15.5, U + 5, 3, "Z", 4, 3, 1)
	window("kids", 26, U + 5, 3, "Z", 3, 3, 1)
	xWall("UpNorth", 21, 8, 38, { { X0 = 11, X1 = 13, Y0 = 4, Y1 = 6.5 }, { X0 = 25, X1 = 27, Y0 = 4, Y1 = 6.5 } }, upC, U)
	window("landing_west", 12, U + 5.25, 21, "Z", 2, 2.5, -1)
	window("landing_east", 26, U + 5.25, 21, "Z", 2, 2.5, -1)
	zWall("UpWest", 8, 3, 21, {}, upC, U)
	zWall("UpEast", 38, 3, 21, {}, upC, U)
	-- Corridor wall (z 17) with doors to bedroom, kids' room and box room; the stairwell
	-- between x 30.4 and 33.8 stays open to the corridor.
	xWall("CorridorWallW", 17, 8, 30.4, { { X0 = 12, X1 = 15, Y0 = 0, Y1 = 7.5 }, { X0 = 25, X1 = 28, Y0 = 0, Y1 = 7.5 } }, upC, U)
	xWall("CorridorWallE", 17, 33.8, 38, { { X0 = 34.6, X1 = 37.2, Y0 = 0, Y1 = 7.5 } }, upC, U)
	zWall("KidsWallW", 22, 3, 17, {}, upC, U)
	zWall("ShaftWallW", 30.4, 3, 17, {}, upC, U)
	zWall("ShaftWallE", 33.8, 3, 17, {}, upC, U)
	hp("ShaftRail", Vector3.new(3.4, 0.2, 0.2), 32.1, U + 3.4, 17, Color3.fromRGB(70, 50, 36), no)
	-- Corridor: runner, pictures, two weak bulbs, the attic hatch, the mirror at the east end.
	hp("UpRunner", Vector3.new(21, 0.1, 2.4), 19, U + 0.05, 19, Color3.fromRGB(70, 36, 36), { Material = Enum.Material.Fabric })
	bulb("CorridorBulbW", 15, U + 8.4, 19, 12, 0.3, true)
	bulb("CorridorBulbE", 35.5, U + 8.4, 19, 10, 0.25, true)
	frame("CorridorPortrait", 20, U + 5, 20.75, 1.6, 2.2, "Z", Color3.fromRGB(64, 58, 50))
	frame("CorridorPortrait2", 23.5, U + 5, 20.75, 1.6, 2.2, "Z", Color3.fromRGB(58, 52, 60))
	-- DOPPELGANGER: the corridor mirror (a sheet covers it).
	station(hp("Mirror", Vector3.new(0.1, 3.6, 2.2), 37.75, U + 5, 19, Color3.fromRGB(180, 190, 195), { Material = Enum.Material.Glass, Reflectance = 0.5 }), "duplicate", "Corridor mirror", Vector3.new(34.5, U + 3, 19))
	hp("MirrorFrame", Vector3.new(0.12, 3.9, 2.5), 37.8, U + 5, 19, Color3.fromRGB(56, 40, 28), no)
	sign(hp("MirrorFigure", Vector3.new(0.04, 2.8, 1.1), 37.68, U + 4.9, 19, Color3.fromRGB(10, 10, 12), { CanCollide = false, Transparency = 0.3 }), "duplicate")
	done(hp("MirrorSheet", Vector3.new(0.2, 4.3, 2.8), 37.6, U + 5, 19, Color3.fromRGB(225, 222, 214), { CanCollide = false, Material = Enum.Material.Fabric }), "duplicate")
	-- Decoy: the attic hatch with its pull cord; nailing it shut does nothing against anything.
	station(hp("AtticHatch", Vector3.new(3, 0.15, 2.4), 19.5, U + 9.1, 19, Color3.fromRGB(110, 96, 78), { Material = Enum.Material.WoodPlanks }), "hatch", "Attic hatch", Vector3.new(19.5, U + 3, 19))
	hp("HatchCord", Vector3.new(0.06, 2.4, 0.06), 20.6, U + 7.9, 19, Color3.fromRGB(200, 196, 180), no)
	for _, dz in { -0.6, 0.6 } do
		done(hp("HatchBoard", Vector3.new(3.6, 0.1, 0.4), 19.5, U + 8.95, 19 + dz, Color3.fromRGB(150, 120, 80), { CanCollide = false, Material = Enum.Material.Wood }), "hatch")
	end
	noise(19.5, U + 9.6, 19) -- in the attic
	noise(28, U + 2, 19)

	-- Bedroom (x 8..22, z 3..17): where the night ends. Dawn shows through its window.
	local dawn = hp("Dawn", Vector3.new(4, 3, 0.1), 15.5, U + 5, 2.4, Color3.fromRGB(200, 210, 230), { Material = Enum.Material.Neon, Transparency = 0.2 })
	light(dawn, "SurfaceLight", { Face = Enum.NormalId.Back, Range = 18, Brightness = 1.2, Color = Color3.fromRGB(190, 205, 235), Angle = 90 })
	hp("BedFrame", Vector3.new(4.4, 1.2, 7.4), 17.5, U + 0.6, 7.6, Color3.fromRGB(72, 50, 36), { Material = Enum.Material.Wood })
	hp("Headboard", Vector3.new(4.6, 3.4, 0.4), 17.5, U + 1.7, 3.7, Color3.fromRGB(64, 44, 32), { Material = Enum.Material.Wood })
	local mattress = hp("Mattress", Vector3.new(4.2, 0.6, 7.2), 17.5, U + 1.5, 7.6, Color3.fromRGB(205, 202, 194))
	prompt(mattress, "SleepPrompt", "Go to sleep", "Bed", Enum.KeyCode.E, 1.2, 8)
	hp("Pillow", Vector3.new(3, 0.5, 1.4), 17.5, U + 2.05, 4.6, Color3.fromRGB(225, 225, 220), { Material = Enum.Material.Fabric })
	hp("Blanket", Vector3.new(4.3, 0.35, 4.6), 17.5, U + 1.95, 9.2, Color3.fromRGB(56, 72, 100), { Material = Enum.Material.Fabric })
	hp("Nightstand", Vector3.new(1.8, 2, 1.8), 20.8, U + 1, 4.4, Color3.fromRGB(82, 58, 40), { Material = Enum.Material.Wood })
	local lamp = hp("LampShade", Vector3.new(0.9, 0.8, 0.9), 20.8, U + 2.9, 4.6, Color3.fromRGB(255, 215, 165), { Material = Enum.Material.Neon })
	light(lamp, "PointLight", { Range = 10, Brightness = 0.5, Color = Color3.fromRGB(255, 200, 145) })
	local clock = hp("AlarmClock", Vector3.new(0.9, 0.5, 0.4), 20.6, U + 2.25, 4, Color3.fromRGB(30, 30, 32))
	label(clock, Enum.NormalId.Back, "03:13", Color3.fromRGB(255, 50, 40), Enum.Font.Code) -- faces the bed
	hp("BedroomRug", Vector3.new(5, 0.1, 3.4), 12.2, U + 0.05, 10, Color3.fromRGB(110, 44, 40), { Material = Enum.Material.Fabric })
	hp("Wardrobe", Vector3.new(1.8, 7, 4), 9.1, U + 3.5, 13.6, Color3.fromRGB(70, 50, 36), { Material = Enum.Material.Wood })
	hp("WardrobeGap", Vector3.new(0.05, 6.6, 0.15), 10.02, U + 3.5, 13.6, Color3.fromRGB(5, 5, 6), no) -- the door stands ajar
	frame("BedroomPicture", 21.75, U + 5.5, 11, 2.4, 1.8, "X", Color3.fromRGB(56, 64, 74))
	-- FLESH MASS: something breathes under the bed; exorcism with candles around the rug.
	local under = sign(hp("UnderBedGlow", Vector3.new(3.8, 0.1, 6.6), 17.5, U + 0.08, 7.6, Color3.fromRGB(150, 20, 20), { Material = Enum.Material.Neon, Transparency = 0.55, CanCollide = false }), "heavy")
	light(under, "PointLight", { Range = 9, Brightness = 0.8, Color = Color3.fromRGB(255, 40, 30), Enabled = false })
	station(hp("RitualBook", Vector3.new(0.8, 0.15, 1.1), 12.2, U + 0.12, 10, Color3.fromRGB(60, 20, 20), no), "heavy", "Ritual book", Vector3.new(12.2, U + 3, 13))
	for k = 0, 4 do
		local a = math.rad(k * 72)
		local cx, cz = 12.2 + math.cos(a) * 1.8, 10 + math.sin(a) * 1.4
		hp("Candle", Vector3.new(0.3, 0.7, 0.3), cx, U + 0.35, cz, Color3.fromRGB(225, 215, 190), no)
		local flame = done(hp("CandleFlame", Vector3.new(0.15, 0.25, 0.15), cx, U + 0.83, cz, Color3.fromRGB(255, 170, 60), { Material = Enum.Material.Neon, CanCollide = false }), "heavy")
		light(flame, "PointLight", { Range = 6, Brightness = 0.8, Color = Color3.fromRGB(255, 170, 90), Enabled = false })
	end
	-- MIMIC: the white-noise machine on the dresser.
	hp("Dresser", Vector3.new(1.6, 3, 3), 9, U + 1.5, 6, Color3.fromRGB(82, 58, 40), { Material = Enum.Material.Wood })
	station(hp("NoiseMachine", Vector3.new(0.9, 0.5, 0.9), 9, U + 3.25, 5.5, Color3.fromRGB(40, 40, 44)), "beeper", "White-noise machine", Vector3.new(11.5, U + 3, 5.5))
	local noiseOn = done(hp("NoiseMachineLight", Vector3.new(0.5, 0.06, 0.5), 9, U + 3.52, 5.5, Color3.fromRGB(90, 170, 255), { Material = Enum.Material.Neon, CanCollide = false }), "beeper")
	light(noiseOn, "PointLight", { Range = 5, Brightness = 0.6, Color = Color3.fromRGB(90, 170, 255), Enabled = false })
	-- Decoy: garlic over the headboard.
	station(hp("GarlicHook", Vector3.new(0.4, 0.4, 0.2), 17.5, U + 3.8, 3.4, Color3.fromRGB(120, 110, 90), no), "garlic", "Hook over the bed", Vector3.new(17.5, U + 3, 9))
	done(hp("Garlic", Vector3.new(1.6, 0.9, 0.5), 17.5, U + 3.2, 3.6, Color3.fromRGB(235, 228, 200), { CanCollide = false, Material = Enum.Material.Fabric }), "garlic")
	noise(15, U + 1, 12)

	-- Kids' room (x 22..30.4, z 3..17): small bed, a rocking chair, dolls on a shelf.
	hp("KidsBed", Vector3.new(3, 1.6, 5.6), 25, U + 0.8, 6.4, Color3.fromRGB(150, 110, 140))
	hp("KidsBlanket", Vector3.new(3.1, 0.3, 3.2), 25, U + 1.75, 7.6, Color3.fromRGB(190, 150, 90), { Material = Enum.Material.Fabric })
	-- The rocking chair rocks by itself (client: GM_Rock rotates the model about RockPivot).
	local chair = Instance.new("Model")
	chair.Name = "RockingChair"
	chair.Parent = f
	local wood = Color3.fromRGB(96, 70, 48)
	part(chair, "Seat", Vector3.new(2.2, 0.3, 2.2), h * CFrame.new(28, U + 1.4, 13.5), wood, { Material = Enum.Material.Wood })
	part(chair, "Back", Vector3.new(2.2, 3, 0.3), h * CFrame.new(28, U + 3, 14.6), wood, { Material = Enum.Material.Wood, CanCollide = false })
	for _, x in { 27.1, 28.9 } do
		part(chair, "Runner", Vector3.new(0.2, 0.3, 2.8), h * CFrame.new(x, U + 0.3, 13.8), Color3.fromRGB(80, 58, 40), no)
		part(chair, "Leg", Vector3.new(0.2, 1.1, 0.2), h * CFrame.new(x, U + 0.85, 13.8), Color3.fromRGB(80, 58, 40), no)
	end
	chair.PrimaryPart = chair:FindFirstChild("Seat") :: BasePart
	chair:SetAttribute("RockPivot", h * CFrame.new(28, U, 13.8))
	chair:SetAttribute("RockBase", chair:GetPivot())
	CollectionService:AddTag(chair, "GM_Rock")
	hp("ToyBlock", Vector3.new(0.8, 0.8, 0.8), 25.5, U + 0.4, 11, Color3.fromRGB(200, 60, 50))
	hp("ToyBlock", Vector3.new(0.8, 0.8, 0.8), 26.2, U + 0.4, 11.6, Color3.fromRGB(60, 120, 200))
	hp("ToyBlock", Vector3.new(0.8, 0.8, 0.8), 25.8, U + 1.2, 11.2, Color3.fromRGB(230, 200, 60))
	hp("DollShelf", Vector3.new(0.8, 0.2, 5), 22.6, U + 5, 11, Color3.fromRGB(96, 70, 48), { Material = Enum.Material.Wood })
	-- Decoy: three dolls staring at the door; turning them to the wall does nothing.
	station(hp("DollShelfFront", Vector3.new(0.1, 0.3, 5), 23, U + 5.1, 11, Color3.fromRGB(80, 58, 40), no), "dolls", "Doll shelf", Vector3.new(25.5, U + 3, 11))
	for k = -1, 1 do
		local z = 11 + k * 1.5
		-- Facing the room (+X) until bought, then facing the wall.
		undo(hp("Doll", Vector3.new(0.6, 1.2, 0.6), 22.7, U + 5.7, z, Color3.fromRGB(230, 220, 205), no), "dolls")
		undo(hp("DollEyes", Vector3.new(0.05, 0.12, 0.4), 23.02, U + 6.05, z, Color3.fromRGB(10, 10, 12), { CanCollide = false, Material = Enum.Material.Neon }), "dolls")
		done(hp("DollTurned", Vector3.new(0.6, 1.2, 0.6), 22.7, U + 5.7, z, Color3.fromRGB(200, 190, 175), no), "dolls")
		done(hp("DollHair", Vector3.new(0.12, 0.7, 0.6), 23.02, U + 6, z, Color3.fromRGB(80, 50, 30), no), "dolls")
	end
	CollectionService:AddTag(bulb("KidsNightLight", 29.8, U + 1, 4, 7, 0.3, false), "GM_FlickerLamp")
	noise(26, U + 2, 14)

	-- Box room (x 33.8..38, z 3..17): sheets over furniture, boxes.
	hp("SheetedChair", Vector3.new(2.2, 3.2, 2.2), 36, U + 1.6, 6, Color3.fromRGB(215, 212, 204), { Material = Enum.Material.Fabric })
	hp("SheetedMirror", Vector3.new(0.6, 5, 2.6), 37.4, U + 2.5, 11, Color3.fromRGB(205, 202, 194), { Material = Enum.Material.Fabric })
	for k = 0, 2 do
		hp("Box", Vector3.new(1.8, 1.4, 1.8), 35, U + 0.7 + k * 1.4, 14.5, Color3.fromRGB(150, 120, 80 + k * 6), { Material = Enum.Material.Cardboard })
	end
	noise(36, U + 2, 9)

	---------------------------------------------------------------- cellar (floor y -9.4, x 14..38, z 3..21)
	slab("CellarFloor", 14, 38, 3, 21, B, Color3.fromRGB(60, 60, 58), { Material = Enum.Material.Concrete })
	zWall("CellarWest", 14, 3, 21, {}, cellarC, B, 9)
	zWall("CellarEast", 38, 3, 21, {}, cellarC, B, 9)
	xWall("CellarSouth", 3, 14, 38, {}, cellarC, B, 9)
	xWall("CellarNorth", 21, 14, 38, {}, cellarC, B, 9)
	-- The boiler hums and glows; one bulb swings on its cord.
	local boiler = hp("Boiler", Vector3.new(4, 3, 3), 17, B + 3, 6, Color3.fromRGB(70, 74, 76), { Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder }, CFrame.Angles(0, 0, math.rad(90)))
	local burner = hp("BoilerGlow", Vector3.new(0.8, 0.5, 0.1), 17, B + 1.2, 4.45, Color3.fromRGB(255, 110, 40), { Material = Enum.Material.Neon, CanCollide = false })
	light(burner, "PointLight", { Range = 8, Brightness = 0.7, Color = Color3.fromRGB(255, 110, 50) })
	local hum = Instance.new("Sound")
	hum.Name = "BoilerHum"
	hum.SoundId = Sounds.Hum
	hum.Volume = 0.3
	hum.PlaybackSpeed = 0.6
	hum.Looped = true
	hum.RollOffMaxDistance = 30
	hum.Playing = true
	hum.Parent = boiler
	local cord = hp("BulbCord", Vector3.new(0.06, 2, 0.06), 25, B + 7.6, 12, Color3.fromRGB(30, 30, 30), no)
	local cellarBulb = bulb("CellarBulb", 25, B + 6.4, 12, 16, 0.45, true)
	for _, p in { cellarBulb, cord } do
		p:SetAttribute("SwingPivot", h * CFrame.new(25, B + 8.6, 12))
		p:SetAttribute("SwingBase", p.CFrame)
	end
	CollectionService:AddTag(cellarBulb, "GM_Swing")
	CollectionService:AddTag(cord, "GM_Swing")
	for k = 0, 2 do
		hp("Shelf", Vector3.new(8, 0.2, 1.4), 22, B + 1.5 + k * 2, 20.2, Color3.fromRGB(80, 62, 44), { Material = Enum.Material.Wood })
		for j = 0, 4 do
			hp("Jar", Vector3.new(0.6, 0.9, 0.6), 18.8 + j * 1.6, B + 2.05 + k * 2, 20.2, Color3.fromRGB(120 + j * 12, 110, 60 + k * 30), { Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false })
		end
	end
	hp("WashingMachine", Vector3.new(2.4, 3, 2.4), 22, B + 1.5, 4.4, Color3.fromRGB(200, 200, 196))
	hp("OldChest", Vector3.new(3, 2, 1.8), 30, B + 1, 19.6, Color3.fromRGB(70, 50, 34), { Material = Enum.Material.Wood })
	local puddle = hp("Puddle", Vector3.new(3, 0.05, 2.4), 29, B + 0.03, 9, Color3.fromRGB(20, 22, 24), { Material = Enum.Material.Glass, Reflectance = 0.3, CanCollide = false })
	local drip = Instance.new("Sound")
	drip.Name = "Drip"
	drip.SoundId = Sounds.Drip
	drip.Volume = 0.45
	drip.Looped = true
	drip.RollOffMaxDistance = 34
	drip.Playing = true
	drip.Parent = puddle
	-- Decoy: the fuse box; resetting it does nothing against what is in the house.
	station(hp("FuseBox", Vector3.new(0.5, 2.2, 1.6), 14.45, B + 5, 12, Color3.fromRGB(110, 114, 110), { Material = Enum.Material.DiamondPlate }), "fuses", "Fuse box", Vector3.new(17, B + 3, 12))
	done(hp("FuseLamp", Vector3.new(0.05, 0.3, 0.3), 14.72, B + 5.6, 12.5, Color3.fromRGB(80, 255, 120), { Material = Enum.Material.Neon, CanCollide = false }), "fuses")
	-- Decoy: holy water on the cellar stairs.
	station(hp("HolyWater", Vector3.new(0.5, 0.8, 0.5), 37, B + 0.4, 20, Color3.fromRGB(170, 190, 220), { Material = Enum.Material.Glass, Transparency = 0.2 }), "holywater", "Bottle of holy water", Vector3.new(35, B + 3, 19.5))
	done(hp("WetStep", Vector3.new(3.2, 0.03, 2), 35.9, B + 0.02, 19.6, Color3.fromRGB(40, 50, 70), { CanCollide = false, Reflectance = 0.3 }), "holywater")
	noise(30, B + 2, 15)
	noise(18, B + 2, 18)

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
	local H, R, n = 80, Layout.BoundRadius, 64
	for k = 0, n - 1 do
		local deg = (k + 0.5) * 360 / n
		local len = (Layout.RingPos((k + 1) * 360 / n, R) - Layout.RingPos(k * 360 / n, R)).Magnitude + 1
		local pos = Layout.RingPos(deg, R, H / 2)
		part(f, "Wall", Vector3.new(len, H, 1), CFrame.lookAt(pos, pos + Layout.RingOutward(deg)), Color3.new(0, 0, 0), { Transparency = 1, CastShadow = false, CanTouch = false })
	end
	local c = Layout.RingCenterXZ
	local span = 2 * (Layout.SquareHalf + R - Layout.RingRadius) + 10
	part(f, "Ceiling", Vector3.new(span, 1, span), P(c.X, H, c.Y), Color3.new(0, 0, 0), { Transparency = 1, CastShadow = false, CanTouch = false })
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
	local greens = { Color3.fromRGB(16, 26, 18), Color3.fromRGB(20, 32, 20), Color3.fromRGB(14, 22, 16), Color3.fromRGB(24, 34, 22) }
	-- Closed belt of forest just outside the walls: undergrowth pieces + crowns.
	local R0, nSeg = Layout.BoundRadius + 6, 56
	for k = 0, nSeg - 1 do
		local deg = (k + 0.5) * 360 / nSeg
		local segLen = (Layout.RingPos((k + 1) * 360 / nSeg, R0 + 4) - Layout.RingPos(k * 360 / nSeg, R0 + 4)).Magnitude + 6
		local pos = Layout.RingPos(deg, R0 + 4, 4.5)
		part(f, "Undergrowth", Vector3.new(segLen, 9, 8), CFrame.lookAt(pos, pos + Layout.RingOutward(deg)), greens[3], with({ Material = Enum.Material.Grass }))
	end
	local n = 0
	for deg = 0, 359, 2.4 do
		n += 1
		local d = 9 + (n * 13) % 7
		local h = 6 + (n * 29) % 6
		local r = R0 + 2 + ((n * 37) % 7) * 1.2
		part(f, "Crown", Vector3.new(d, d, d), Layout.RingPos(deg, r, h + d * 0.3), greens[n % #greens + 1], with({ Material = Enum.Material.Grass, Shape = Enum.PartType.Ball }))
	end
	-- Water tower behind the east houses
	local wt = Layout.RingPos(35, Layout.BoundRadius + 40, 0)
	for _, o in { Vector3.new(4, 0, 4), Vector3.new(-4, 0, 4), Vector3.new(4, 0, -4), Vector3.new(-4, 0, -4) } do
		part(f, "TowerLeg", Vector3.new(0.8, 34, 0.8), wt + o + Vector3.new(0, 17, 0), Color3.fromRGB(40, 42, 46), cheap)
	end
	part(f, "TowerTank", Vector3.new(10, 14, 14), CFrame.new(wt + Vector3.new(0, 39, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 74, 78), with({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal }))
	local sign = part(f, "TowerSign", Vector3.new(0.2, 3, 10), wt + Vector3.new(-7.05, 39, 0), Color3.fromRGB(70, 74, 78), cheap)
	label(sign, Enum.NormalId.Left, "HOLLOW LANE", Color3.fromRGB(170, 170, 160), Enum.Font.GothamBlack)
	-- Radio mast beyond the roundabout, its warning light blinking (GM_RedBlink)
	local mast = Layout.RingPos(140, Layout.BoundRadius + 45, 0)
	part(f, "Mast", Vector3.new(1.2, 70, 1.2), mast + Vector3.new(0, 35, 0), Color3.fromRGB(46, 46, 50), cheap)
	for k = 1, 3 do
		part(f, "MastBrace", Vector3.new(6 - k * 1.4, 0.4, 0.4), mast + Vector3.new(0, k * 18, 0), Color3.fromRGB(46, 46, 50), cheap)
	end
	local beacon = part(f, "MastLight", Vector3.new(1.6, 1.6, 1.6), mast + Vector3.new(0, 71, 0), Color3.fromRGB(255, 40, 30), with({ Material = Enum.Material.Neon, Shape = Enum.PartType.Ball }))
	light(beacon, "PointLight", { Name = "Light", Range = 30, Brightness = 1.5, Color = Color3.fromRGB(255, 50, 40), Shadows = false })
	CollectionService:AddTag(beacon, "GM_RedBlink")
end

-- The place's template SpawnLocation sits at the world origin, which is now in a front
-- garden on the west side of the loop. Move every spawn plate under the crew's start
-- spot in the depot and hide it (the server places the crew there anyway).
local function hideSpawns()
	local spot = Layout.PlayerStart.Position
	for _, d in workspace:GetDescendants() do
		if d:IsA("SpawnLocation") then
			d.Anchored = true
			d.Size = Vector3.new(6, 0.2, 6)
			d.CFrame = CFrame.new(spot.X, 0.05, spot.Z)
			d.Transparency = 1
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			for _, c in d:GetChildren() do
				if c:IsA("Decal") or c:IsA("Texture") then
					c.Transparency = 1
				end
			end
		end
	end
end

function WorldBuilder.Build(day)
	local old = workspace:FindFirstChild(WORLD_NAME)
	if old then
		old:Destroy()
	end
	hideSpawns()
	setupLighting()
	local root = Instance.new("Folder")
	root.Name = WORLD_NAME
	root:SetAttribute("BuildVersion", BUILD_VERSION)
	buildDepot(root, day)
	buildStreet(root, day)
	buildHeap(root)
	buildBounds(root)
	buildBackdrop(root)
	buildHome(root)
	computer(root:FindFirstChild("Depot") or root, "DepotComputer", Layout.DepotComputer, false)
	computer(root:FindFirstChild("Home") or root, "HomeComputer", Layout.HomeComputer, true)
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
		hideSpawns()
		setupLighting() -- lighting lives outside the world folder: always set it
		return refs(root)
	end
	return WorldBuilder.Build(day)
end

return WorldBuilder
