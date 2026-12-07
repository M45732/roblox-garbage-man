--!strict
-- Layout: shared geometry for the depot, Hollow Lane and the truck route.
-- Every position is relative to Layout.Origin so the level stays clear of the
-- template SpawnLocation at the world origin.
--
-- Hollow Lane runs north (+Z) from the depot gate. Stops 1..5 are on the east side
-- (outbound, truck heading +Z), a roundabout at the far end turns the truck, and
-- stops 6..10 are on the west side (return, truck heading -Z), facing stops 5..1.
local Layout = {}

Layout.Origin = Vector3.new(120, 0, 0)
Layout.FirstStopZ = 70
Layout.StopSpacing = 50
Layout.OutboundStops = 5
Layout.TruckLaneX = 3
Layout.ReturnLaneX = -3
Layout.CurbX = 11.2
Layout.SidewalkTop = 0.3
Layout.HouseX = 48 -- house centre; the front garden runs from the sidewalk to x = 41
Layout.HouseSize = Vector3.new(14, 10, 14)
Layout.PathX = 4 -- house-space X of the garden path (in line with the front door)
Layout.OuterX = 86 -- the playable area ends here on both sides of the street

function Layout.P(x: number, y: number, z: number): Vector3
	return Layout.Origin + Vector3.new(x, y, z)
end

-- A flat frame at (x, z) whose LookVector is `dir`.
function Layout.Facing(x: number, z: number, dir: Vector3): CFrame
	local p = Layout.P(x, 0, z)
	return CFrame.lookAt(p, p + dir)
end

function Layout.IsOutbound(i: number): boolean
	return i <= Layout.OutboundStops
end

-- +1 = east side (outbound), -1 = west side (return).
function Layout.StopSide(i: number): number
	return if Layout.IsOutbound(i) then 1 else -1
end

function Layout.StopZ(i: number): number
	local k = if Layout.IsOutbound(i) then i else 2 * Layout.OutboundStops + 1 - i
	return Layout.FirstStopZ + (k - 1) * Layout.StopSpacing
end

-- The roundabout sits past the last outbound stop.
Layout.RoundaboutZ = Layout.FirstStopZ + (Layout.OutboundStops - 1) * Layout.StopSpacing + 60
Layout.RoundaboutRadius = 22 -- outer edge of the ring road
Layout.IslandRadius = 8
Layout.RoundaboutDriveRadius = 14

-- Truck pivots (ground level, centre of the truck). The truck's front is its LookVector.
-- Its local -X side always faces the curb of the stop it serves.
function Layout.TruckAtStop(i: number): CFrame
	if Layout.IsOutbound(i) then
		return Layout.Facing(Layout.TruckLaneX, Layout.StopZ(i), Vector3.zAxis)
	end
	return Layout.Facing(Layout.ReturnLaneX, Layout.StopZ(i), -Vector3.zAxis)
end
Layout.TruckAtBay = Layout.Facing(0, 0, Vector3.zAxis) -- ready to leave (morning)
Layout.TruckHome = Layout.Facing(0, 0, -Vector3.zAxis) -- parked nose-in after the route

-- Truck-space offsets (local -X = curb side). TruckExits[k] = where crew member k steps out.
Layout.TruckExit = CFrame.new(-6.5, 3, -2)
Layout.TruckExits = { Layout.TruckExit, CFrame.new(-6.5, 3, 2.5) }
Layout.TruckCabSide = CFrame.new(-6.5, 3, -7)
Layout.TruckRear = CFrame.new(-3, 3, 13.5)

-- House frame: ground centre of the house, LookVector towards the street.
-- In house space the front wall is at -Z and the door side (+X) points towards
-- where the truck parks its rear, i.e. where the pickup stands.
function Layout.HouseCF(i: number): CFrame
	local side = Layout.StopSide(i)
	local z = Layout.StopZ(i)
	local p = Layout.P(side * Layout.HouseX, 0, z)
	return CFrame.lookAt(p, Layout.P(0, 0, z))
end

-- House-space distance from the house centre to the curb line.
local CURB_DEPTH = Layout.HouseX - Layout.CurbX

-- Pickups stand on the sidewalk just behind the parked truck, facing the street.
function Layout.FindBase(i: number): CFrame
	local h = Layout.HouseCF(i)
	local p = (h * CFrame.new(10, Layout.SidewalkTop, -CURB_DEPTH)).Position
	return CFrame.lookAt(p, p + h.LookVector)
end

function Layout.LampPos(i: number): Vector3
	return (Layout.HouseCF(i) * CFrame.new(5, 12, -CURB_DEPTH)).Position
end

-- Garden lights along the path from the sidewalk to the front door of house i,
-- alternating sides. Some are broken (dark); one flickers. { Pos (ground), Broken, Flicker }
function Layout.PathLights(i: number): { { Pos: Vector3, Broken: boolean, Flicker: boolean } }
	local h = Layout.HouseCF(i)
	local front = -Layout.HouseSize.Z / 2
	local yard = CURB_DEPTH - 3 + front -- depth of the front garden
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

-- Extra pickups on foot, in house space of house i: "yard" = front lawn beside the
-- path, "alley" = behind the house in the dark. Runner bags flee between Waypoints.
function Layout.ExtraBase(i: number, spot: string): CFrame
	local h = Layout.HouseCF(i)
	local off = if spot == "alley" then CFrame.new(-1, 0.05, 12.5) else CFrame.new(-1.5, 0.05, -12)
	local p = (h * off).Position
	return CFrame.lookAt(p, p + h.LookVector)
end

function Layout.ExtraWaypoints(i: number, spot: string): { CFrame }
	local base = Layout.ExtraBase(i, spot)
	local offsets = if spot == "alley"
		then { Vector3.new(6, 0, 1), Vector3.new(-6, 0, 2), Vector3.new(3, 0, 5), Vector3.new(-3, 0, 4) }
		else { Vector3.new(5, 0, 2.5), Vector3.new(-5, 0, -2.5), Vector3.new(-4, 0, 3), Vector3.new(6, 0, -3) }
	local points = {}
	for _, o in offsets do
		table.insert(points, base * CFrame.new(o))
	end
	return points
end

-- Home: the crew's house far outside the playable area (night at home, wake-up shot).
Layout.Home = CFrame.new(Layout.P(-260, 0, -80))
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

-- Point on the roundabout drive circle; phi = 0 is the south point, the truck
-- goes round anticlockwise seen from above (east side north, west side south).
local function roundaboutPoint(phiDeg: number): CFrame
	local phi = math.rad(phiDeg)
	local r = Layout.RoundaboutDriveRadius
	return Layout.Facing(r * math.sin(phi), Layout.RoundaboutZ - r * math.cos(phi), Vector3.new(math.cos(phi), 0, math.sin(phi)))
end

-- Fixed drive legs. No leg turns more than 90 degrees so CFrame:Lerp stays well defined.
-- reverseIn: back into the stop (bins, with the reverse beeper) instead of pulling straight up.
function Layout.RouteTo(fromStop: number, target: number | string, reverseIn: boolean?): { Leg }
	local legs: { Leg } = {}
	local onReturnSide = fromStop > Layout.OutboundStops
	if target == "Depot" then
		if not onReturnSide then
			-- Turn on the spot (only used if a day ends on the outbound side).
			local z = Layout.StopZ(fromStop)
			table.insert(legs, { CF = Layout.Facing(0.5, z + 7, -Vector3.xAxis), Speed = 7 })
			table.insert(legs, { CF = Layout.Facing(Layout.ReturnLaneX, z, -Vector3.zAxis), Speed = 7 })
		end
		-- Straight in through the gate and nose-first into the bay; the truck is turned
		-- round overnight (Layout.TruckAtBay) before the next shift.
		table.insert(legs, { CF = Layout.Facing(Layout.ReturnLaneX, 40, -Vector3.zAxis), Speed = 18 })
		table.insert(legs, { CF = Layout.Facing(-0.5, 18, -Vector3.zAxis), Speed = 9 })
		table.insert(legs, { CF = Layout.TruckHome, Speed = 6 })
		return legs
	end
	local stop = target :: number
	if fromStop == 0 then
		table.insert(legs, { CF = Layout.Facing(0, 28, Vector3.zAxis), Speed = 16 })
	end
	if not onReturnSide and not Layout.IsOutbound(stop) then
		-- Up to the roundabout, once round the island, back down the west lane.
		table.insert(legs, { CF = Layout.Facing(Layout.TruckLaneX, Layout.RoundaboutZ - 30, Vector3.zAxis), Speed = 18 })
		-- Fine steps round the island; the driver runs them as one smooth curve.
		for phi = 45, 300, 15 do
			table.insert(legs, { CF = roundaboutPoint(phi), Speed = 11 })
		end
		table.insert(legs, { CF = Layout.Facing(Layout.ReturnLaneX, Layout.RoundaboutZ - 30, -Vector3.zAxis), Speed = 10 })
	end
	local stopCF = Layout.TruckAtStop(stop)
	if reverseIn then
		table.insert(legs, { CF = stopCF * CFrame.new(0, 0, -6), Speed = 24 })
		table.insert(legs, { CF = stopCF, Speed = 4, Reverse = true })
	else
		table.insert(legs, { CF = stopCF, Speed = 22 })
	end
	return legs
end

return Layout
