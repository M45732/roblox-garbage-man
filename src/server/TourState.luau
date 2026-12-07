-- TourState: pure run state for one day. No instances, no effects.
-- The server asks it whether an action is allowed and records the outcome.
-- Every mutator returns ok, result-or-reason.
local TourState = {}
TourState.__index = TourState

function TourState.new(dayConfig, catalog, dayNumber: number)
	local self = setmetatable({}, TourState)
	self.Day = dayNumber
	self.Config = dayConfig
	self.Catalog = catalog
	self.Phase = "Intro" -- Intro, Depot, Driving, AtStop, Return, Complete
	self.StopIndex = 0 -- 0 = depot before the route
	self.Target = nil -- stop number or "Depot" while driving
	self.PickedUp = {} -- [stop] = true
	self.Decisions = {} -- [stop] = "Compact" | "Quarantine"
	self.Quarantine = {} -- ordered list of { Stop, Find }
	self.Corruptions = {} -- ["3"] / ["Bay"] = true
	self.Settlement = nil
	return self
end

function TourState:StopCount(): number
	return #self.Config.Stops
end

function TourState:IsAnomaly(stop: number): boolean
	local cfg = self.Config.Stops[stop]
	return cfg ~= nil and self.Catalog[cfg.Find].Anomaly == true
end

function TourState:FinishIntro()
	if self.Phase ~= "Intro" then
		return false, "phase"
	end
	self.Phase = "Depot"
	return true
end

function TourState:NextTarget()
	if self.Phase == "Depot" then
		return 1
	elseif self.Phase == "AtStop" then
		if not self.Decisions[self.StopIndex] then
			return nil, "pickup not handled"
		end
		-- Stops whose bag was already carried over on foot are skipped.
		for i = self.StopIndex + 1, self:StopCount() do
			if not self.Decisions[i] then
				return i
			end
		end
		return "Depot"
	end
	return nil, "phase"
end

function TourState:BeginDrive()
	local target, err = self:NextTarget()
	if not target then
		return false, err
	end
	self.Phase = "Driving"
	self.Target = target
	return true, target
end

function TourState:Arrive()
	if self.Phase ~= "Driving" then
		return false, "phase"
	end
	if self.Target == "Depot" then
		self.Phase = "Return"
	else
		self.Phase = "AtStop"
		self.StopIndex = self.Target
	end
	self.Target = nil
	return true, self.Phase
end

function TourState:PickUp(stop: number)
	-- Any house's bag can be collected while the truck is parked (on foot for the
	-- others), as long as it was not handled yet.
	if self.Phase ~= "AtStop" then
		return false, "phase"
	end
	if not self.Config.Stops[stop] then
		return false, "no such stop"
	end
	if self.Decisions[stop] then
		return false, "already handled"
	end
	if self.PickedUp[stop] then
		return false, "already carried"
	end
	self.PickedUp[stop] = true
	return true
end

-- The carried find was lost (player respawned): it goes back to the curb.
function TourState:DropCarried(stop: number)
	if self.Phase == "AtStop" and self.PickedUp[stop] and not self.Decisions[stop] then
		self.PickedUp[stop] = nil
		return true
	end
	return false, "nothing carried"
end

function TourState:Decide(stop: number, choice: string)
	if choice ~= "Compact" and choice ~= "Quarantine" then
		return false, "bad choice"
	end
	if self.Phase ~= "AtStop" then
		return false, "phase"
	end
	if self.Decisions[stop] then
		return false, "already handled"
	end
	if not self.PickedUp[stop] then
		return false, "nothing carried"
	end
	self.Decisions[stop] = choice
	local anomaly = self:IsAnomaly(stop)
	local corrupts = nil
	if choice == "Quarantine" then
		table.insert(self.Quarantine, { Stop = stop, Find = self.Config.Stops[stop].Find })
	elseif anomaly then
		-- A compacted anomaly falsifies the next address, or the bay sign after the last stop.
		corrupts = if stop < self:StopCount() then tostring(stop + 1) else "Bay"
		self.Corruptions[corrupts] = true
	end
	return true, { Anomaly = anomaly, Corrupts = corrupts }
end

function TourState:ClockOut()
	if self.Phase ~= "Return" then
		return false, "phase"
	end
	self.Phase = "Complete"
	self.Settlement = self:BuildSettlement()
	return true, self.Settlement
end

-- The crew blacked out at a stop: the day ends here. Everything decided so far counts,
-- the rest of the route is "Missed" and the base pay is paid pro rata.
function TourState:EndEarly()
	if self.Phase ~= "AtStop" then
		return false, "phase"
	end
	self.Phase = "Complete"
	self.EndedEarly = true
	self.Settlement = self:BuildSettlement()
	return true, self.Settlement
end

function TourState:BuildSettlement()
	local cfg = self.Config
	local rows = {}
	local secured, anomalies, falseAlarms, compacted, correct, missed = 0, 0, 0, 0, 0, 0
	for i, stop in cfg.Stops do
		local entry = self.Catalog[stop.Find]
		local decision = self.Decisions[i]
		local verdict
		if not decision and self.EndedEarly then
			verdict = "Missed"
			missed += 1
		elseif entry.Anomaly then
			anomalies += 1
			if decision == "Quarantine" then
				verdict = "Secured"
				secured += 1
				correct += 1
			else
				verdict = "Anomaly compacted"
				compacted += 1
			end
		else
			if decision == "Quarantine" then
				verdict = "False alarm"
				falseAlarms += 1
			else
				verdict = "Correct"
				correct += 1
			end
		end
		rows[i] = {
			Stop = i,
			Address = if stop.Kind then stop.Number .. ", " .. cfg.Street else stop.Number .. " " .. cfg.Street,
			Label = entry.Label,
			Anomaly = entry.Anomaly,
			Variant = entry.Variant,
			Decision = decision or "None",
			Verdict = verdict,
		}
	end
	local pay = cfg.Pay
	local bonus = correct * pay.Correct
	local penalty = falseAlarms * pay.FalseAlarm + compacted * pay.CompactedAnomaly
	local done = #cfg.Stops - missed
	local base = math.floor(pay.Base * done / #cfg.Stops)
	return {
		Day = self.Day,
		Street = cfg.Street,
		Rows = rows,
		Secured = secured,
		Anomalies = anomalies,
		FalseAlarms = falseAlarms,
		Compacted = compacted,
		Correct = correct,
		Missed = missed,
		EndedEarly = self.EndedEarly == true,
		Pay = { Base = base, Bonus = bonus, Penalty = penalty, Total = math.max(0, base + bonus + penalty) },
	}
end

return TourState
