-- TruckDriver: moves the anchored truck along fixed legs (no vehicle physics),
-- seats the crew while driving (driver + passenger seat) and switches the engine lights.
local RunService = game:GetService("RunService")

local TruckDriver = {}
TruckDriver.__index = TruckDriver

function TruckDriver.new(model: Model)
	local self = setmetatable({}, TruckDriver)
	self.Model = model
	self.Seats = { model:FindFirstChild("DriverSeat") :: Seat, model:FindFirstChild("PassengerSeat") :: Seat }
	self.Riders = {} -- [seat index] = Humanoid
	self.Lights = {}
	self.Lamps = {}
	self.Reverse = {} -- reverse light parts
	self.Wheels = {} -- { Part, Base (offset from the pivot) }
	self.WheelAngle = 0
	local pivot = model:GetPivot()
	for _, d in model:GetDescendants() do
		if d:IsA("Light") then
			if d.Parent and d.Parent.Name ~= "ReverseLight" then
				table.insert(self.Lights, d)
			end
		elseif d:IsA("BasePart") and d:GetAttribute("LampColor") then
			table.insert(self.Lamps, d)
		elseif d:IsA("BasePart") and d.Name == "ReverseLight" then
			table.insert(self.Reverse, d)
		elseif d:IsA("BasePart") and d.Name == "Wheel" then
			table.insert(self.Wheels, { Part = d, Base = pivot:ToObjectSpace(d.CFrame) })
		end
	end
	return self
end

function TruckDriver:SetReverse(on: boolean)
	for _, p in self.Reverse do
		p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = if on then Color3.fromRGB(245, 245, 255) else Color3.fromRGB(90, 90, 86)
		local l = p:FindFirstChildOfClass("SpotLight")
		if l then
			l.Enabled = on
		end
	end
end

-- Place the truck: body at `cf` tilted by `pitch` (nose down when negative),
-- wheels on the untilted frame, rolled to the current wheel angle.
function TruckDriver:Pose(cf: CFrame, pitch: number)
	self.Model:PivotTo(cf * CFrame.Angles(pitch, 0, 0))
	local roll = CFrame.Angles(self.WheelAngle, 0, 0)
	for _, w in self.Wheels do
		w.Part.CFrame = cf * w.Base * roll
	end
end

function TruckDriver:GetPivot(): CFrame
	return self.Model:GetPivot()
end

function TruckDriver:PivotTo(cf: CFrame)
	self:Pose(cf, 0)
end

function TruckDriver:SetEngine(on: boolean)
	for _, l in self.Lights do
		l.Enabled = on
	end
	for _, p in self.Lamps do
		local c = p:GetAttribute("LampColor")
		p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = if on then c else c:Lerp(Color3.new(0, 0, 0), 0.65)
	end
	self.Model:SetAttribute("EngineOn", on)
end

-- Seat `humanoid` in seat `k` (1 = driver, 2 = passenger).
function TruckDriver:Board(humanoid: Humanoid?, k: number?)
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local index = k or 1
	local seat = self.Seats[index] or self.Seats[1]
	self.Riders[index] = humanoid
	seat.Disabled = false
	seat:Sit(humanoid)
end

-- Forget a rider without moving it (it left the game or respawned).
function TruckDriver:Forget(humanoid: Humanoid)
	for k, hum in self.Riders do
		if hum == humanoid then
			self.Riders[k] = nil
			local seat = self.Seats[k]
			local weld = seat and seat:FindFirstChild("SeatWeld")
			if weld then
				weld:Destroy()
			end
		end
	end
end

-- Release every rider; exitFor(k, humanoid) returns where rider k steps out.
function TruckDriver:UnboardAll(exitFor: (number, Humanoid) -> CFrame)
	local riders = self.Riders
	self.Riders = {}
	for k, hum in riders do
		hum.Sit = false
		local seat = self.Seats[k]
		local weld = seat and seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	for _, seat in self.Seats do
		if seat then
			seat.Disabled = true
		end
	end
	-- The client owns its character; repeat the move until the seat release has
	-- replicated, otherwise the client can snap the character back into the cab.
	local pending = 0
	for k, hum in riders do
		if hum.Parent then
			pending += 1
			local exitCF = exitFor(k, hum)
			task.spawn(function()
				local char = hum.Parent :: Model
				for _ = 1, 8 do
					local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if not root or not char.Parent then
						break
					end
					if (root.Position - exitCF.Position).Magnitude > 2 then
						char:PivotTo(exitCF)
					end
					task.wait(0.08)
				end
				pending -= 1
			end)
		end
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 2 do
		task.wait(0.05)
	end
end

local WHEEL_RADIUS = 1.5
local PITCH_PER_ACCEL = 0.0006
local MAX_PITCH = 0.035 -- radians, about 2 degrees
local ACCEL = 12 -- studs/s^2, for speeding up and braking on forward runs

function TruckDriver:_seatRiders()
	for k, hum in self.Riders do
		local seat = self.Seats[k]
		if seat and hum.Parent and hum.Health > 0 and hum.SeatPart ~= seat then
			seat:Sit(hum)
		end
	end
end

-- One continuous forward run through several waypoints: speeds up, cruises at each
-- piece's speed (braking ahead of slower pieces) and stops only at the last point, so
-- curves like the roundabout flow instead of stopping at every waypoint.
function TruckDriver:_run(start: CFrame, run, isCancelled): (boolean, CFrame)
	local points = { start }
	local lengths, speeds, cum = {}, {}, { 0 }
	for i, leg in run do
		points[i + 1] = leg.CF
		lengths[i] = (leg.CF.Position - points[i].Position).Magnitude
		speeds[i] = leg.Speed
		cum[i + 1] = cum[i] + lengths[i]
	end
	local total = cum[#cum]
	local s, v = 0, 0
	local last = start
	while s < total - 0.001 do
		local dt = RunService.Heartbeat:Wait()
		if isCancelled() then
			return false, last
		end
		local seg = 1
		while seg < #run and s >= cum[seg + 1] do
			seg += 1
		end
		-- Fastest speed that can still brake for every slower piece ahead and the stop.
		local allowed = math.sqrt(2 * ACCEL * (total - s))
		for j = seg + 1, #run do
			allowed = math.min(allowed, math.sqrt(speeds[j] ^ 2 + 2 * ACCEL * (cum[j] - s)))
		end
		local before = v
		v = math.min(v + ACCEL * dt, speeds[seg], allowed)
		v = math.max(v, 1.2) -- never stall short of the end
		s = math.min(total, s + v * dt)
		local accel = (v - before) / math.max(dt, 1e-3)
		seg = 1
		while seg < #run and s > cum[seg + 1] do
			seg += 1
		end
		local frac = if lengths[seg] > 0 then (s - cum[seg]) / lengths[seg] else 1
		local cf = points[seg]:Lerp(points[seg + 1], math.clamp(frac, 0, 1))
		self.WheelAngle -= (cf.Position - last.Position):Dot(cf.LookVector) / WHEEL_RADIUS
		last = cf
		self:Pose(cf, math.clamp(accel * PITCH_PER_ACCEL, -MAX_PITCH, MAX_PITCH))
		self:_seatRiders()
	end
	local final = points[#points]
	self:Pose(final, 0)
	return true, final
end

-- Drive along `legs`; `onLeg(leg)` fires as each leg starts. Returns false if cancelled.
-- Consecutive forward legs are driven as one continuous run (see _run). Reverse legs
-- ease in and out on their own (smootherstep), so the body settles level in between.
function TruckDriver:Drive(legs, onLeg, isCancelled)
	local level = self.Model:GetPivot()
	local k = 1
	while k <= #legs do
		if isCancelled() then
			self:SetReverse(false)
			return false
		end
		if not legs[k].Reverse then
			local run = {}
			while k <= #legs and not legs[k].Reverse do
				if onLeg then
					onLeg(legs[k])
				end
				table.insert(run, legs[k])
				k += 1
			end
			self:SetReverse(false)
			local ok, final = self:_run(level, run, isCancelled)
			if not ok then
				return false
			end
			level = final
			continue
		end
		local leg = legs[k]
		k += 1
		if onLeg then
			onLeg(leg)
		end
		self:SetReverse(true)
		local from = level
		local to = leg.CF
		local dist = (to.Position - from.Position).Magnitude
		local dur = math.max(0.8, dist / leg.Speed)
		local t = 0
		local last = from
		while t < dur do
			t += RunService.Heartbeat:Wait()
			if isCancelled() then
				self:SetReverse(false)
				return false
			end
			local u = math.clamp(t / dur, 0, 1)
			local a = u * u * u * (u * (u * 6 - 15) + 10)
			-- Acceleration along the path (studs/s^2) from the smootherstep's 2nd derivative.
			local accel = dist / (dur * dur) * (120 * u ^ 3 - 180 * u ^ 2 + 60 * u)
			local dir = if leg.Reverse then -1 else 1
			local pitch = math.clamp(accel * dir * PITCH_PER_ACCEL, -MAX_PITCH, MAX_PITCH)
			local cf = from:Lerp(to, a)
			local forward = (cf.Position - last.Position):Dot(cf.LookVector)
			self.WheelAngle -= forward / WHEEL_RADIUS
			last = cf
			self:Pose(cf, pitch)
			self:_seatRiders()
		end
		self:Pose(to, 0)
		level = to
	end
	self:SetReverse(false)
	return true
end

function TruckDriver:Reset(exitFor)
	if next(self.Riders) then
		self:UnboardAll(exitFor or function(k)
			return self.Model:GetPivot() * CFrame.new(-6.5, 3, -2 + (k - 1) * 4.5)
		end)
	end
	for _, seat in self.Seats do
		if seat then
			seat.Disabled = true
		end
	end
end

return TruckDriver
