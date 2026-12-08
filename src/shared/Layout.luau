--!strict
-- Layout: shared geometry for the depot, the Hollow Lane loop road and the truck route.
-- Every position is relative to Layout.Origin so the level stays clear of the
-- template SpawnLocation at the world origin.
--
-- Hollow Lane is a closed loop road around the Bag Busters depot: a square with rounded
-- corners. The truck leaves the depot north through the gate, joins the loop and drives
-- clockwise seen from above. Positions along the loop are given as an angle-like
-- parameter u in degrees (0 = middle of the east side, 90 = north, 180 = west,
-- 270 = south; the corners are at 45, 135, 225, 315), spread evenly along the road.
-- The old ring helpers (RingPos, RingFrame, ...) keep their names and take u; their
-- "radius" r means RingRadius + the offset outwards from the road centre line.
-- Its left side (local -X) faces the outer curb, where 12 sites lie: 10 houses, the
-- playground and the tower block, all of them stops. Inside: the depot and, south of
-- it behind the tipping edge, the growing garbage heap.
local Layout = {}

Layout.Origin = Vector3.new(120, 0, 0)
Layout.RingCenterXZ = Vector2.new(0, -12) -- level space, the centre of the depot yard
Layout.SquareHalf = 96 -- road centre line: half the side of the rounded square
Layout.CornerRadius = 30 -- of the road centre line at the corners
Layout.RingRadius = 100 -- reference only: RingPos(u, RingRadius + d) is d studs outwards
Layout.RoadHalf = 8 -- asphalt from the centre line -8 to +8
Layout.WalkWidth = 6 -- sidewalks on both sides of the road
Layout.TruckLane = 3 -- truck drives 3 studs outwards of the centre line
Layout.EntranceAngle = 90 -- u: the depot road meets the loop in the middle of the north side
Layout.CurbX = 11.2 -- offset of the curb line from the road centre
Layout.SidewalkTop = 0.3
Layout.HouseX = 58 -- house centre, offset from the road centre line (long front gardens)
Layout.HouseSize = Vector3.new(14, 10, 14)
Layout.PathX = 4 -- house-space X of the garden path (in line with the front door)
Layout.BoundRadius = 190 -- invisible wall around everything (offset 90 outwards)
Layout.OutboundStops = 5 -- kept for old callers (no meaning on the loop)

function Layout.P(x: number, y: number, z: number): Vector3
	return Layout.Origin + Vector3.new(x, y, z)
end

-- A flat frame at (x, z) whose LookVector is `dir`.
function Layout.Facing(x: number, z: number, dir: Vector3): CFrame
	local p = Layout.P(x, 0, z)
	return CFrame.lookAt(p, p + dir)
end

-- The road centre line: a point (relative to the centre) and the outward normal at u.
local SQ_L = Layout.SquareHalf - Layout.CornerRadius -- half of each straight
local ARC = math.pi * Layout.CornerRadius / 2 -- one corner
local QUAD = 2 * SQ_L + ARC -- a quarter of the loop (side middle to side middle)
Layout.TrackLength = 4 * QUAD
local function track(u: number): (Vector2, Vector2)
	local k = math.floor(u / 90)
	local s = (u - k * 90) / 90 * QUAD
	local p, n
	if s <= SQ_L then
		p, n = Vector2.new(Layout.SquareHalf, s), Vector2.new(1, 0)
	elseif s <= SQ_L + ARC then
		local phi = (s - SQ_L) / Layout.CornerRadius
		n = Vector2.new(math.cos(phi), math.sin(phi))
		p = Vector2.new(SQ_L, SQ_L) + n * Layout.CornerRadius
	else
		p, n = Vector2.new(SQ_L - (s - SQ_L - ARC), Layout.SquareHalf), Vector2.new(0, 1)
	end
	for _ = 1, k % 4 do -- a quarter turn: (x, z) -> (-z, x)
		p = Vector2.new(-p.Y, p.X)
		n = Vector2.new(-n.Y, n.X)
	end
	return p, n
end

-- Loop helpers: u in degrees along the loop, r = RingRadius + offset from the centre line.
function Layout.RingXZ(deg: number, r: number): Vector2
	local p, n = track(deg)
	return Layout.RingCenterXZ + p + n * (r - Layout.RingRadius)
end
function Layout.RingPos(deg: number, r: number, y: number?): Vector3
	local v = Layout.RingXZ(deg, r)
	return Layout.P(v.X, y or 0, v.Y)
end
-- Driving direction (clockwise from above) at `deg`.
function Layout.RingTangent(deg: number): Vector3
	local _, n = track(deg)
	return Vector3.new(-n.Y, 0, n.X)
end
function Layout.RingOutward(deg: number): Vector3
	local _, n = track(deg)
	return Vector3.new(n.X, 0, n.Y)
end
-- Truck-style frame on the loop: LookVector along the driving direction.
function Layout.RingFrame(deg: number, r: number): CFrame
	local p = Layout.RingPos(deg, r)
	return CFrame.lookAt(p, p + Layout.RingTangent(deg))
end

-- The 12 sites along the outer curb, clockwise from just past the depot road; every
-- one is a stop. Three per side, the playground and the tower block on corners, the
-- north-east and south-west corners stay wooded.
Layout.Sites = {
	{ U = 114, Kind = "house" },
	{ U = 135, Kind = "playground" },
	{ U = 158, Kind = "house" },
	{ U = 180, Kind = "house" },
	{ U = 202, Kind = "house" },
	{ U = 248, Kind = "house" },
	{ U = 270, Kind = "house" },
	{ U = 292, Kind = "house" },
	{ U = 315, Kind = "tower" },
	{ U = 338, Kind = "house" },
	{ U = 360, Kind = "house" },
	{ U = 382, Kind = "house" },
}
Layout.PlaygroundStop = 2
Layout.TowerStop = 9
Layout.PlaygroundPlot = Layout.PlaygroundStop -- old names
Layout.TowerPlot = Layout.TowerStop
-- Small differences in how far each house sits back from the street (studs).
local SETBACK = { 0, 0, 2.5, -1, 3, 0.5, -1.5, 2, 0, 1, -0.5, 3.5 }

function Layout.StopAngle(i: number): number
	return Layout.Sites[i].U
end
function Layout.StopKind(i: number): string
	local site = Layout.Sites[i]
	return if site then site.Kind else "house"
end

-- Kept for old callers: every stop is on the house side.
function Layout.IsOutbound(_i: number): boolean
	return true
end
function Layout.StopSide(_i: number): number
	return 1
end

-- Truck pivots (ground level, centre of the truck). The truck's front is its LookVector.
-- Its local -X side always faces the curb of the stop it serves.
function Layout.TruckAtStop(i: number): CFrame
	return Layout.RingFrame(Layout.StopAngle(i), Layout.RingRadius + Layout.TruckLane)
end
-- Parked in the depot, nose to the gate, ready for the next shift.
Layout.TruckAtBay = Layout.Facing(0, 0, Vector3.zAxis)
-- The tipping edge on the south fence: the truck stands nose north, its rear over the
-- edge, to unload onto the heap behind it.
Layout.TipZ = -60
Layout.TruckAtTip = Layout.Facing(0, Layout.TipZ + 11.75, Vector3.zAxis)
Layout.TruckHome = Layout.TruckAtTip -- where the route back ends

-- Truck-space offsets (local -X = curb side). TruckExits[k] = where crew member k steps out.
Layout.TruckExit = CFrame.new(-6.5, 3, -2)
Layout.TruckExits = { Layout.TruckExit, CFrame.new(-6.5, 3, 2.5) }
Layout.TruckCabSide = CFrame.new(-6.5, 3, -7)
Layout.TruckRear = CFrame.new(-3, 3, 13.5)

-- House-space distance from the house centre to the curb line (with the setback).
function Layout.CurbDepth(i: number): number
	return Layout.HouseX - Layout.CurbX + (SETBACK[i] or 0)
end

-- Site frame: ground centre of the house (or plot), LookVector towards the street.
-- In house space the front wall is at -Z and the door side (+X) points towards
-- where the truck parks its rear, i.e. where the pickup stands.
function Layout.HouseCF(i: number): CFrame
	local deg = Layout.StopAngle(i)
	local p = Layout.RingPos(deg, Layout.RingRadius + Layout.HouseX + (SETBACK[i] or 0))
	return CFrame.lookAt(p, p - Layout.RingOutward(deg))
end

-- Frame of a site with a custom offset from the road centre (playground, tower).
function Layout.PlotCF(i: number, offset: number?): CFrame
	local deg = Layout.StopAngle(i)
	local p = Layout.RingPos(deg, Layout.RingRadius + (offset or Layout.HouseX))
	return CFrame.lookAt(p, p - Layout.RingOutward(deg))
end

-- Where a stop's pickup stands: on the sidewalk just behind the parked truck, facing
-- the street; at the playground in its litter bin just inside the gate.
function Layout.FindBase(i: number): CFrame
	local h = Layout.HouseCF(i)
	if Layout.StopKind(i) == "playground" then
		local g = Layout.PlotCF(i)
		local p = (g * CFrame.new(4.5, 0.2, -12.5)).Position
		return CFrame.lookAt(p, p + g.LookVector)
	end
	local p = (h * CFrame.new(10, Layout.SidewalkTop, -Layout.CurbDepth(i))).Position
	return CFrame.lookAt(p, p + h.LookVector)
end

function Layout.LampPos(i: number): Vector3
	return (Layout.HouseCF(i) * CFrame.new(5, 12, -Layout.CurbDepth(i))).Position
end

-- Garden lights along the path from the sidewalk to the front door of house i,
-- alternating sides. Some are broken (dark); one flickers. { Pos (ground), Broken, Flicker }
-- Only houses have them.
function Layout.PathLights(i: number): { { Pos: Vector3, Broken: boolean, Flicker: boolean } }
	if Layout.StopKind(i) ~= "house" then
		return {}
	end
	local h = Layout.HouseCF(i)
	local front = -Layout.HouseSize.Z / 2
	local yard = Layout.CurbDepth(i) - 3 + front -- depth of the front garden
	local lights = {}
	for k, f in { 0.12, 0.31, 0.5, 0.69, 0.88 } do
		local side = if k % 2 == 1 then 1 else -1
		table.insert(lights, {
			Pos = (h * CFrame.new(Layout.PathX + side * 1.8, 0, front - yard * f)).Position,
			Broken = (i + k) % 5 == 0,
			Flicker = i == 5 and k == 3,
		})
	end
	return lights
end

-- The tower block (stop Layout.TowerStop): 3 storeys, a stairwell, one landing per floor.
Layout.Tower = { W = 18, D = 14, FloorH = 9, Floors = 3, Setback = 50 }
function Layout.TowerCF(): CFrame
	return Layout.PlotCF(Layout.TowerStop, Layout.Tower.Setback + Layout.Tower.D / 2 - 6)
end
-- Where a bag stands on landing `floor` (1..3), in front of a flat door.
function Layout.TowerLanding(floor: number): CFrame
	local t = Layout.TowerCF()
	local T = Layout.Tower
	local x = if floor % 2 == 1 then 4.5 else -4.5
	local y = if floor == 1 then 0.4 else (floor - 1) * T.FloorH + 0.25 -- floor / slab top
	local p = (t * CFrame.new(x, y, 2.5)).Position
	return CFrame.lookAt(p, p + t.LookVector)
end

-- Extra pickups on foot, in house space of site i: "yard" = front lawn beside the
-- path, "alley" = behind the house in the dark, "tower1".."tower3" = a landing of the
-- tower block, "litter" = the second litter bin on the playground. Runner bags flee
-- between Waypoints.
function Layout.ExtraBase(i: number, spot: string): CFrame
	local floor = string.match(spot, "^tower(%d)$")
	if floor then
		return Layout.TowerLanding(tonumber(floor) :: number)
	end
	if spot == "litter" then
		local g = Layout.PlotCF(Layout.PlaygroundStop)
		local p = (g * CFrame.new(-12, 0.2, 6)).Position
		return CFrame.lookAt(p, p + g.LookVector)
	end
	local h = Layout.HouseCF(i)
	local off = if spot == "alley" then CFrame.new(-1, 0.05, 12.5) else CFrame.new(-1.5, 0.05, -14)
	local p = (h * off).Position
	return CFrame.lookAt(p, p + h.LookVector)
end

-- The street lamp whose light falls on an extra pickup (for its shadow).
function Layout.ExtraLamp(i: number, spot: string): Vector3
	if string.match(spot, "^tower") then
		return (Layout.TowerCF() * CFrame.new(0, 30, -10)).Position
	end
	if spot == "litter" then
		return (Layout.PlotCF(Layout.PlaygroundStop) * CFrame.new(-3, 10, -13)).Position
	end
	return Layout.LampPos(i)
end

function Layout.ExtraWaypoints(i: number, spot: string): { CFrame }
	local base = Layout.ExtraBase(i, spot)
	local offsets = if string.match(spot, "^tower")
		then { Vector3.new(2, 0, 0.5), Vector3.new(-2, 0, 0.5), Vector3.new(1, 0, -0.5), Vector3.new(-1, 0, 1) }
		elseif spot == "alley" then { Vector3.new(6, 0, 1), Vector3.new(-6, 0, 2), Vector3.new(3, 0, 5), Vector3.new(-3, 0, 4) }
		else { Vector3.new(5, 0, 2.5), Vector3.new(-5, 0, -2.5), Vector3.new(-4, 0, 3), Vector3.new(6, 0, -3) }
	local points = {}
	for _, o in offsets do
		table.insert(points, base * CFrame.new(o))
	end
	return points
end

-- The garbage heap behind the tipping edge, south of the depot. It grows with every
-- bag ever unloaded in this run: nothing but bags, stacked like cannonballs. Bag k
-- always lies in the same place: on the ground near the drop point, or on top of four
-- bags below it, whichever is higher and closer (so the pile grows up and outwards).
Layout.HeapCenter = Layout.P(0, 0, -76) -- the pit (board, flood light)
Layout.HeapStep = 2.1 -- distance between neighbouring bags
Layout.HeapLayerH = 1.45 -- height of one layer of bags
local HEAP_DROP = Vector2.new(0, Layout.TipZ - 6.5) -- level x, z where the load lands
local HEAP_I, HEAP_JMIN, HEAP_JMAX = 15, -10, 1 -- grid bounds of the bottom layer (pit)
local heapSlots: { { number } } = {} -- [k] = { layer, i, j }
local heapTaken: { [string]: boolean } = {}
local function heapKey(l: number, i: number, j: number): string
	return l .. ":" .. i .. ":" .. j
end
local function heapXZ(l: number, i: number, j: number): (number, number)
	local s = Layout.HeapStep
	return HEAP_DROP.X + (i + l * 0.5) * s, HEAP_DROP.Y + (j + l * 0.5) * s
end
local function heapSupported(l: number, i: number, j: number): boolean
	if l == 0 then
		return i >= -HEAP_I and i <= HEAP_I and j >= HEAP_JMIN and j <= HEAP_JMAX
	end
	return heapTaken[heapKey(l - 1, i, j)] and heapTaken[heapKey(l - 1, i + 1, j)]
		and heapTaken[heapKey(l - 1, i, j + 1)] and heapTaken[heapKey(l - 1, i + 1, j + 1)] or false
end
local function heapGrow(n: number)
	while #heapSlots < n do
		local best, bestCost = nil, math.huge
		local function try(l, i, j)
			if heapTaken[heapKey(l, i, j)] or not heapSupported(l, i, j) then
				return
			end
			local x, z = heapXZ(l, i, j)
			local cost = math.sqrt((x - HEAP_DROP.X) ^ 2 + (z - HEAP_DROP.Y) ^ 2) - 2.6 * l
			if cost < bestCost - 1e-6 then
				best, bestCost = { l, i, j }, cost
			end
		end
		for i = -HEAP_I, HEAP_I do
			for j = HEAP_JMIN, HEAP_JMAX do
				try(0, i, j)
			end
		end
		for _, s in heapSlots do -- every bag can carry a bag above it (with three others)
			local l, i, j = s[1] + 1, s[2], s[3]
			try(l, i, j)
			try(l, i - 1, j)
			try(l, i, j - 1)
			try(l, i - 1, j - 1)
		end
		if not best then
			best = { 99, #heapSlots, 0 } -- pit full (never in practice): pile up anyway
		end
		table.insert(heapSlots, best)
		heapTaken[heapKey(best[1], best[2], best[3])] = true
	end
end
-- Where bag k (1-based) lies on the heap (`count` is kept for old callers).
function Layout.HeapBagCF(k: number, _count: number?): CFrame
	heapGrow(k)
	local s = heapSlots[k]
	local x, z = heapXZ(s[1], s[2], s[3])
	local y = 0.18 + 0.85 + s[1] * Layout.HeapLayerH
	local h = (k * 0.618034) % 1 -- a stable "random" lie for every bag
	return CFrame.new(Layout.P(x, y, z)) * CFrame.Angles((h - 0.5) * 0.5, h * 6.28, ((k * 0.414) % 1 - 0.5) * 0.5)
end
-- Rough ground centre, radius and height of a heap of `count` bags (old callers).
function Layout.HeapShape(count: number): (Vector3, number, number)
	local r, top = 2.5, 0
	for k = 1, count do
		local p = Layout.HeapBagCF(k).Position
		r = math.max(r, Vector2.new(p.X - Layout.Origin.X - HEAP_DROP.X, p.Z - HEAP_DROP.Y).Magnitude + 1.2)
		top = math.max(top, p.Y + 0.9)
	end
	return Layout.P(HEAP_DROP.X, 0, HEAP_DROP.Y), r, top
end

-- Passers-by (Ambient) walk on the outer sidewalk, between the lamp posts and the
-- pickups, from one house's front door to another's.
Layout.WalkLane = 12.8 -- offset from the road centre line
Layout.WalkY = Layout.SidewalkTop
-- Front door step and the garden path's end on the lane, for house site i.
function Layout.WalkDoor(i: number): (Vector3, Vector3)
	local h = Layout.HouseCF(i)
	local laneZ = -(Layout.HouseX + (SETBACK[i] or 0) - Layout.WalkLane)
	return (h * CFrame.new(3.6, 0, -Layout.HouseSize.Z / 2 - 0.8)).Position, (h * CFrame.new(3.6, 0, laneZ)).Position
end
-- u (degrees) of the point where house i's garden path meets the lane.
function Layout.WalkDoorU(i: number): number
	local u = Layout.StopAngle(i)
	local _, gate = Layout.WalkDoor(i)
	local a, b = Layout.RingPos(u - 0.5, Layout.RingRadius + Layout.WalkLane), Layout.RingPos(u + 0.5, Layout.RingRadius + Layout.WalkLane)
	local t = (b - a).Unit
	return u + (gate - (a + b) / 2):Dot(t) / (b - a).Magnitude
end
-- Ground points of a walk from house a's front door to house b's (along the shorter way).
function Layout.WalkRoute(a: number, b: number): { Vector3 }
	local doorA, gateA = Layout.WalkDoor(a)
	local doorB, gateB = Layout.WalkDoor(b)
	local ua, ub = Layout.WalkDoorU(a), Layout.WalkDoorU(b)
	local d = (ub - ua) % 360
	if d > 180 then
		d -= 360
	end
	local pts = { doorA, gateA }
	local steps = math.max(1, math.floor(math.abs(d) / 3))
	for s = 1, steps - 1 do
		table.insert(pts, Layout.RingPos(ua + d * s / steps, Layout.RingRadius + Layout.WalkLane))
	end
	table.insert(pts, gateB)
	table.insert(pts, doorB)
	for k, p in pts do
		pts[k] = Vector3.new(p.X, Layout.WalkY, p.Z)
	end
	return pts
end
-- Where a still figure waits under a street lamp on the inner sidewalk (u in degrees).
function Layout.LampWaitSpot(u: number): Vector3
	return Layout.RingPos(u + 1.2, Layout.RingRadius - Layout.RoadHalf - 3.5, Layout.WalkY)
end
Layout.InnerLampUs = { 20, 60, 120, 160, 200, 240, 280, 320 }

-- The incident database computers (WorldBuilder.computer): base on the floor, looking
-- at whoever uses it. In the depot beside the time clock, at home in the bedroom.
Layout.DepotComputer = Layout.Facing(28.4, 9, -Vector3.xAxis)

-- The playground swing the girl sits on: hinge on the swing beam (playground space).
Layout.GhostSwingHinge = CFrame.new(-6, 8, 0)

-- Home: the crew's house far outside the playable area (night at home, wake-up shot).
-- Lifted a little: its floors must not share a plane with the baseplate below (flicker).
Layout.Home = CFrame.new(Layout.P(-260, 0.3, -80))
Layout.HomeComputer = Layout.Home * CFrame.lookAt(Vector3.new(-6.7, 0, 4.9), Vector3.new(0, 0, 4.9)) -- bedroom desk
-- Where the crew stands when they get home at night (just inside the front door,
-- looking down the dark hallway).
Layout.HomeStarts = {
	Layout.Home * CFrame.lookAt(Vector3.new(11, 3, 18.4), Vector3.new(11, 3, 6)),
	Layout.Home * CFrame.lookAt(Vector3.new(12.6, 3, 16.8), Vector3.new(11, 3, 6)),
}
-- Morning shot in the upstairs bedroom (camera from/to, start and end of the move).
Layout.HomeWake = {
	From = Layout.Home * CFrame.new(13, 12, 13),
	To = Layout.Home * CFrame.new(16.5, 12.6, 3),
	From2 = Layout.Home * CFrame.new(13, 13, 12),
	To2 = Layout.Home * CFrame.new(15.5, 14.2, 3),
}
-- The scare stage below the house (WorldBuilder.buildHome): slot k for the k-th scare.
function Layout.ScareBase(k: number): CFrame
	return Layout.Home * CFrame.new(-28 + (k - 1) * 14, -80, 0) * CFrame.Angles(0, math.pi, 0)
end

-- Depot
Layout.PlayerStart = CFrame.lookAt(Layout.P(10, 3, 13), Layout.P(2, 3, 6))
-- Crew start spots (2-player co-op), both facing the truck's cab door with open yard behind.
Layout.PlayerStarts = { Layout.PlayerStart, CFrame.lookAt(Layout.P(13.5, 3, 9.5), Layout.P(2, 3, 2)) }
Layout.MaxCrew = 2
Layout.Window = { FrontX = 30, ZMin = -43, ZMax = 1, Slots = 10, ShelfTop = 3 }
Layout.WindowLook = Layout.P(30, 3, (Layout.Window.ZMin + Layout.Window.ZMax) / 2)
Layout.TimeClock = Layout.P(29.6, 3.6, 4)
Layout.ShopSpot = CFrame.lookAt(Layout.P(-12.5, 3, 8), Layout.P(-17, 3, 8))
-- Equipment locker beside the supply counter (base on the floor, facing the yard +X).
Layout.EquipLocker = CFrame.lookAt(Layout.P(-19.6, 0, 15.8), Layout.P(-10, 0, 15.8))

function Layout.SlotZ(k: number): number
	local w = Layout.Window
	local width = (w.ZMax - w.ZMin) / w.Slots
	return w.ZMin + width * (k - 0.5)
end

function Layout.SlotBase(k: number): CFrame
	local p = Layout.P(32.3, Layout.Window.ShelfTop, Layout.SlotZ(k))
	return CFrame.lookAt(p, p - Vector3.xAxis)
end

export type Leg = { CF: CFrame, Speed: number, Reverse: boolean? }

local RING_SPEED = 20
local LANE = Layout.RingRadius + Layout.TruckLane

-- Legs along the truck lane from u = a to u = b (b > a), every few degrees; the
-- driver runs consecutive forward legs as one smooth curve.
local function ringLegs(legs: { Leg }, a: number, b: number, speed: number)
	local steps = math.max(1, math.ceil((b - a) / 3))
	for s = 1, steps do
		table.insert(legs, { CF = Layout.RingFrame(a + (b - a) * s / steps, LANE), Speed = speed })
	end
end

-- Smooth joins: a cubic Bezier curve from p0 (heading d0) to p1 (heading d1), as legs
-- facing along the curve.
local function bezierLegs(legs: { Leg }, p0: Vector3, d0: Vector3, p1: Vector3, d1: Vector3, n: number, speed: number)
	local l = (p1 - p0).Magnitude * 0.45
	local c0, c1 = p0 + d0 * l, p1 - d1 * l
	local function at(t: number): Vector3
		local u = 1 - t
		return p0 * (u * u * u) + c0 * (3 * u * u * t) + c1 * (3 * u * t * t) + p1 * (t * t * t)
	end
	for s = 1, n do
		local t = s / n
		local pos = at(t)
		local ahead = if s < n then at(math.min(1, t + 0.02)) - pos else d1
		table.insert(legs, { CF = CFrame.lookAt(pos, pos + ahead.Unit), Speed = speed })
	end
end

local JOIN_OUT = Layout.EntranceAngle + 14 -- where the truck merges onto the loop
local JOIN_IN = Layout.EntranceAngle - 14 + 360 -- where it leaves the loop for the depot
local ROAD_TURN_Z = 58 -- the depot road starts to bend here

-- Depot (parking spot or tipping edge, both on x = 0 facing north) -> through the gate
-- -> a right-hand bend onto the loop.
local function leaveDepot(legs: { Leg })
	table.insert(legs, { CF = Layout.Facing(0, 30, Vector3.zAxis), Speed = 12 })
	table.insert(legs, { CF = Layout.Facing(0, ROAD_TURN_Z, Vector3.zAxis), Speed = 16 })
	local join = Layout.RingFrame(JOIN_OUT, LANE)
	bezierLegs(legs, Layout.P(0, 0, ROAD_TURN_Z), Vector3.zAxis, join.Position, join.LookVector, 8, 11)
	return JOIN_OUT
end

-- Loop -> right-hand bend into the depot road -> through the gate, swing west and make
-- one wide U-turn so the truck faces north on the centre line, then back straight up
-- to the tipping edge (a single short reverse, with the beeper).
local UTURN_C, UTURN_R = Vector2.new(-13, -32), 13
local function enterDepot(legs: { Leg })
	local join = Layout.RingFrame(JOIN_IN, LANE)
	bezierLegs(legs, join.Position, join.LookVector, Layout.P(0, 0, ROAD_TURN_Z), -Vector3.zAxis, 8, 11)
	table.insert(legs, { CF = Layout.Facing(0, 24, -Vector3.zAxis), Speed = 10 })
	table.insert(legs, { CF = Layout.Facing(0, 8, -Vector3.zAxis), Speed = 9 })
	local uStart = Layout.P(UTURN_C.X - UTURN_R, 0, UTURN_C.Y)
	bezierLegs(legs, Layout.P(0, 0, 8), -Vector3.zAxis, uStart, -Vector3.zAxis, 8, 8)
	for s = 1, 8 do
		local phi = math.rad(180 + 180 * s / 8)
		local pos = Layout.P(UTURN_C.X + UTURN_R * math.cos(phi), 0, UTURN_C.Y + UTURN_R * math.sin(phi))
		local dir = Vector3.new(-math.sin(phi), 0, math.cos(phi))
		table.insert(legs, { CF = CFrame.lookAt(pos, pos + dir), Speed = 6 })
	end
	table.insert(legs, { CF = Layout.TruckAtTip, Speed = 4, Reverse = true })
end

-- After unloading: roll forward from the tipping edge to the parking spot.
function Layout.ParkLegs(): { Leg }
	return { { CF = Layout.TruckAtBay, Speed = 7 } }
end

-- The u (unwrapped, >= the start) the truck has reached at stop i.
local function stopAngle(i: number): number
	local a = Layout.StopAngle(i)
	while a < JOIN_OUT do
		a += 360
	end
	return a
end

-- Fixed drive legs. reverseIn: back into the stop (bins, with the reverse beeper)
-- instead of pulling straight up.
function Layout.RouteTo(fromStop: number, target: number | string, reverseIn: boolean?): { Leg }
	local legs: { Leg } = {}
	local at
	if fromStop == 0 then
		at = leaveDepot(legs)
	else
		at = stopAngle(fromStop)
	end
	if target == "Depot" then
		ringLegs(legs, at, JOIN_IN, RING_SPEED)
		enterDepot(legs)
		return legs
	end
	local stop = target :: number
	local goal = stopAngle(stop)
	local stopCF = Layout.TruckAtStop(stop)
	if reverseIn then
		-- Pull 6 studs past the stop, then back in with the beeper.
		ringLegs(legs, at, goal + 6 / Layout.TrackLength * 360, RING_SPEED)
		table.insert(legs, { CF = stopCF, Speed = 4, Reverse = true })
	else
		ringLegs(legs, at, goal, RING_SPEED)
	end
	return legs
end

-- For test tooling: the full loop, from the depot once round and back in.
function Layout.FullLoop(): { Leg }
	local legs: { Leg } = {}
	local at = leaveDepot(legs)
	ringLegs(legs, at, JOIN_IN, RING_SPEED)
	enterDepot(legs)
	return legs
end

return Layout
