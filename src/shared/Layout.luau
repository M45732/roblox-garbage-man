--!strict
-- Layout: shared geometry for the depot, the Hollow Lane ring road and the truck route.
-- Every position is relative to Layout.Origin so the level stays clear of the
-- template SpawnLocation at the world origin.
--
-- Hollow Lane is a closed ring road around the Bag Busters depot. The truck leaves the
-- depot north through the gate, joins the ring and drives clockwise seen from above
-- (angle increasing: +X towards +Z). Its left side (local -X) faces the outer curb,
-- where 12 plots lie: 10 houses (stops 1..10, numbered clockwise), a playground and a
-- tower block. Inside the ring: the depot and, south of it, the growing garbage heap.
local Layout = {}

Layout.Origin = Vector3.new(120, 0, 0)
Layout.RingCenterXZ = Vector2.new(0, -12) -- level space, the centre of the depot yard
Layout.RingRadius = 100 -- road centre line
Layout.RoadHalf = 8 -- asphalt from RingRadius-8 to RingRadius+8
Layout.WalkWidth = 6 -- sidewalks on both sides of the road
Layout.TruckLane = 3 -- truck drives at RingRadius + 3 (outer lane)
Layout.EntranceAngle = 90 -- degrees: the depot road meets the ring due north (+Z)
Layout.CurbX = 11.2 -- radial offset of the curb line from the road centre (as before)
Layout.SidewalkTop = 0.3
Layout.HouseX = 48 -- house centre, radial offset from the road centre line
Layout.HouseSize = Vector3.new(14, 10, 14)
Layout.PathX = 4 -- house-space X of the garden path (in line with the front door)
Layout.BoundRadius = 182 -- invisible wall around everything
Layout.OutboundStops = 5 -- kept for old callers (no meaning on the ring)

function Layout.P(x: number, y: number, z: number): Vector3
	return Layout.Origin + Vector3.new(x, y, z)
end

-- A flat frame at (x, z) whose LookVector is `dir`.
function Layout.Facing(x: number, z: number, dir: Vector3): CFrame
	local p = Layout.P(x, 0, z)
	return CFrame.lookAt(p, p + dir)
end

-- Ring helpers: angle in degrees, radius from the ring centre.
function Layout.RingXZ(deg: number, r: number): Vector2
	local a = math.rad(deg)
	return Layout.RingCenterXZ + Vector2.new(math.cos(a) * r, math.sin(a) * r)
end
function Layout.RingPos(deg: number, r: number, y: number?): Vector3
	local v = Layout.RingXZ(deg, r)
	return Layout.P(v.X, y or 0, v.Y)
end
-- Driving direction (clockwise from above) at `deg`.
function Layout.RingTangent(deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(-math.sin(a), 0, math.cos(a))
end
function Layout.RingOutward(deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a), 0, math.sin(a))
end
-- Truck-style frame on the ring: LookVector along the driving direction.
function Layout.RingFrame(deg: number, r: number): CFrame
	local p = Layout.RingPos(deg, r)
	return CFrame.lookAt(p, p + Layout.RingTangent(deg))
end

-- 12 plots, roughly every 30 degrees, clockwise from just past the depot road. Slight
-- irregular steps so the street does not look like a clock face.
Layout.PlotAngles = { 112, 141, 168, 199, 226, 256, 283, 311, 341, 370, 398, 426 }
-- Which plot each stop's house stands on; the free plots hold the playground and the
-- tower block (walk-in, bags on its landings).
Layout.StopPlot = { 1, 2, 3, 5, 6, 7, 8, 10, 11, 12 }
Layout.PlaygroundPlot = 4
Layout.TowerPlot = 9
-- Small differences in how far each house sits back from the street (studs).
local SETBACK = { 0, 2.5, -1, 3, 0.5, -1.5, 2, 1, -0.5, 3.5 }

function Layout.StopAngle(i: number): number
	return Layout.PlotAngles[Layout.StopPlot[i]]
end

-- Kept for old callers: every stop is on the house side now.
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
Layout.TruckAtBay = Layout.Facing(0, 0, Vector3.zAxis) -- rear to the unloading bay, ready to leave
Layout.TruckHome = Layout.TruckAtBay -- after the route it backs into the bay the same way

-- Truck-space offsets (local -X = curb side). TruckExits[k] = where crew member k steps out.
Layout.TruckExit = CFrame.new(-6.5, 3, -2)
Layout.TruckExits = { Layout.TruckExit, CFrame.new(-6.5, 3, 2.5) }
Layout.TruckCabSide = CFrame.new(-6.5, 3, -7)
Layout.TruckRear = CFrame.new(-3, 3, 13.5)

-- House-space distance from the house centre to the curb line (with the setback).
function Layout.CurbDepth(i: number): number
	return Layout.HouseX - Layout.CurbX + (SETBACK[i] or 0)
end

-- House frame: ground centre of the house, LookVector towards the street (ring centre).
-- In house space the front wall is at -Z and the door side (+X) points towards
-- where the truck parks its rear, i.e. where the pickup stands.
function Layout.HouseCF(i: number): CFrame
	local deg = Layout.StopAngle(i)
	local p = Layout.RingPos(deg, Layout.RingRadius + Layout.HouseX + (SETBACK[i] or 0))
	return CFrame.lookAt(p, p - Layout.RingOutward(deg))
end

-- Frame of a free plot (playground, tower), same convention as a house frame.
function Layout.PlotCF(plot: number, offset: number?): CFrame
	local deg = Layout.PlotAngles[plot]
	local p = Layout.RingPos(deg, Layout.RingRadius + (offset or Layout.HouseX))
	return CFrame.lookAt(p, p - Layout.RingOutward(deg))
end

-- Pickups stand on the sidewalk just behind the parked truck, facing the street.
function Layout.FindBase(i: number): CFrame
	local h = Layout.HouseCF(i)
	local p = (h * CFrame.new(10, Layout.SidewalkTop, -Layout.CurbDepth(i))).Position
	return CFrame.lookAt(p, p + h.LookVector)
end

function Layout.LampPos(i: number): Vector3
	return (Layout.HouseCF(i) * CFrame.new(5, 12, -Layout.CurbDepth(i))).Position
end

-- Garden lights along the path from the sidewalk to the front door of house i,
-- alternating sides. Some are broken (dark); one flickers. { Pos (ground), Broken, Flicker }
function Layout.PathLights(i: number): { { Pos: Vector3, Broken: boolean, Flicker: boolean } }
	local h = Layout.HouseCF(i)
	local front = -Layout.HouseSize.Z / 2
	local yard = Layout.CurbDepth(i) - 3 + front -- depth of the front garden
	local lights = {}
	for k, f in { 0.15, 0.38, 0.62, 0.85 } do
		local side = if k % 2 == 1 then 1 else -1
		table.insert(lights, {
			Pos = (h * CFrame.new(Layout.PathX + side * 1.8, 0, front - yard * f)).Position,
			Broken = (i + k) % 5 == 0,
			Flicker = i == 4 and k == 3,
		})
	end
	return lights
end

-- The tower block (plot Layout.TowerPlot): 3 storeys, a stairwell, one landing per floor.
Layout.Tower = { W = 18, D = 14, FloorH = 9, Floors = 3, Setback = 40 }
function Layout.TowerCF(): CFrame
	return Layout.PlotCF(Layout.TowerPlot, Layout.Tower.Setback + Layout.Tower.D / 2 - 6)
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

-- Extra pickups on foot, in house space of house i: "yard" = front lawn beside the
-- path, "alley" = behind the house in the dark, "tower1".."tower3" = a landing of the
-- tower block (house i is then only used for the report). Runner bags flee between Waypoints.
function Layout.ExtraBase(i: number, spot: string): CFrame
	local floor = string.match(spot, "^tower(%d)$")
	if floor then
		return Layout.TowerLanding(tonumber(floor) :: number)
	end
	local h = Layout.HouseCF(i)
	local off = if spot == "alley" then CFrame.new(-1, 0.05, 12.5) else CFrame.new(-1.5, 0.05, -12)
	local p = (h * off).Position
	return CFrame.lookAt(p, p + h.LookVector)
end

-- The street lamp whose light falls on an extra pickup (for its shadow).
function Layout.ExtraLamp(i: number, spot: string): Vector3
	if string.match(spot, "^tower") then
		return (Layout.TowerCF() * CFrame.new(0, 30, -10)).Position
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

-- The garbage heap south of the depot, inside the ring (ground centre).
Layout.HeapCenter = Layout.P(0, 0, -76)

-- Home: the crew's house far outside the playable area (night at home, wake-up shot).
-- Lifted a little: its floors must not share a plane with the baseplate below (flicker).
Layout.Home = CFrame.new(Layout.P(-260, 0.3, -80))
-- Where the crew stands when they get home at night (bedroom, facing the door).
Layout.HomeStarts = {
	Layout.Home * CFrame.lookAt(Vector3.new(-3, 3, -3.5), Vector3.new(8, 3, -3.5)),
	Layout.Home * CFrame.lookAt(Vector3.new(-3, 3, -0.5), Vector3.new(8, 3, -3.5)),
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

-- Legs along the truck lane from angle a to angle b (b > a), every few degrees; the
-- driver runs consecutive forward legs as one smooth curve.
local function ringLegs(legs: { Leg }, a: number, b: number, speed: number)
	local steps = math.max(1, math.ceil((b - a) / 4))
	for s = 1, steps do
		table.insert(legs, { CF = Layout.RingFrame(a + (b - a) * s / steps, LANE), Speed = speed })
	end
end

-- Smooth joins between the depot road (x = 0) and the ring lane: a cubic Bezier curve
-- from p0 (heading d0) to p1 (heading d1), as legs facing along the curve.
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

local JOIN_OUT = Layout.EntranceAngle + 14 -- where the truck merges onto the ring
local JOIN_IN = Layout.EntranceAngle - 14 + 360 -- where it leaves the ring for the depot
local ROAD_TURN_Z = 58 -- the depot road starts to bend here

-- Depot (bay) -> through the gate -> a right-hand bend onto the ring.
local function leaveDepot(legs: { Leg })
	table.insert(legs, { CF = Layout.Facing(0, 30, Vector3.zAxis), Speed = 12 })
	table.insert(legs, { CF = Layout.Facing(0, ROAD_TURN_Z, Vector3.zAxis), Speed = 16 })
	local join = Layout.RingFrame(JOIN_OUT, LANE)
	bezierLegs(legs, Layout.P(0, 0, ROAD_TURN_Z), Vector3.zAxis, join.Position, join.LookVector, 8, 11)
	return JOIN_OUT
end

-- Ring -> right-hand bend into the depot road -> through the gate, then a three-point
-- turn in the yard so the truck backs into the bay (rear to the unloading wall).
local function enterDepot(legs: { Leg })
	local join = Layout.RingFrame(JOIN_IN, LANE)
	bezierLegs(legs, join.Position, join.LookVector, Layout.P(0, 0, ROAD_TURN_Z), -Vector3.zAxis, 8, 11)
	table.insert(legs, { CF = Layout.Facing(0, 24, -Vector3.zAxis), Speed = 12 })
	-- Forward: quarter circle round (12, 24) to (12, 12), now facing +X (east).
	for s = 1, 4 do
		local phi = math.rad(180 + 90 * s / 4)
		local prevPhi = math.rad(180 + 90 * (s - 1) / 4)
		local here = Layout.P(12 + 12 * math.cos(phi), 0, 24 + 12 * math.sin(phi))
		local before = Layout.P(12 + 12 * math.cos(prevPhi), 0, 24 + 12 * math.sin(prevPhi))
		local dir = if s == 4 then Vector3.xAxis else (here - before).Unit
		table.insert(legs, { CF = CFrame.lookAt(here, here + dir), Speed = 6 })
	end
	-- Reverse round (12, 0): the nose swings north, the rear ends at the bay.
	for s = 1, 3 do
		local phi = math.rad(90 + 90 * s / 4)
		local prevPhi = math.rad(90 + 90 * (s - 1) / 4)
		local here = Layout.P(12 + 12 * math.cos(phi), 0, 12 * math.sin(phi))
		local before = Layout.P(12 + 12 * math.cos(prevPhi), 0, 12 * math.sin(prevPhi))
		-- Moving backwards: the truck faces away from the direction of travel.
		table.insert(legs, { CF = CFrame.lookAt(here, here + (before - here).Unit), Speed = 4, Reverse = true })
	end
	table.insert(legs, { CF = Layout.TruckAtBay, Speed = 4, Reverse = true })
end

-- The angle (unwrapped, >= the start) the truck has reached at stop i.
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
		ringLegs(legs, at, goal + math.deg(6 / LANE), RING_SPEED)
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
