-- DayConfig: what happens on each day of a run. The server reads nothing else.
-- Both days use the same street (built once): 12 stops clockwise round the loop, see
-- Layout.Sites. Stop 2 is the playground (its litter bin), stop 9 the tower block (its
-- bin at the curb, more bags on the landings as extras); the rest are houses. Per day
-- only the pickups and the window scenes change.
-- Coach = optional tip shown when the crew arrives at that stop (the tutorial on day 1).
-- Stuck = the bin lid is jammed (long hold, knocking inside); Fragile = the bag tears
-- if its carrier jumps (walk slowly).
-- Extras = optional pickups on foot while the truck is parked at stop `At` (House = the
-- stop whose site it belongs to; Spot "yard" or "alley" at a house, "tower1".."tower3"
-- on the tower landings, "litter" in the playground's second litter bin). Extra money,
-- extra risk: the longer you are out, the more the fear meter climbs.
-- Scene = what the house's front window shows (HouseScenes). Anomalous scenes hint
-- at the kind of anomaly in front of that house; boarded/dark windows are just houses.
local DayConfig = {}

DayConfig.Days = {
	[1] = {
		Id = 1,
		Title = "DAY 1 — FIRST ROUTE",
		Hints = { "Inspect every pickup.", "Watch the windows. If something is wrong, quarantine it." },
		Street = "Hollow Lane",
		-- Sign at the unloading bay. Corrupt = what it shows if the last stop's anomaly was compacted.
		Bay = { Label = "BAY 3", Corrupt = "BAY 13" },
		ShopOpen = false,
		-- Corrupt = the house number shown when the previous stop's anomaly went into the press.
		Stops = {
			{ Find = "normal_bag", Container = "curb", Number = "1", Corrupt = "13", Scene = "lit_sofa", Coach = "Lift the bag (E) and carry it to the truck's rear. Ordinary trash goes into the compactor (E)." },
			{ Kind = "playground", Find = "normal_bag", Container = "bin", Number = "Playground", Coach = "The playground's litter bin is just inside the gate. The playground is a stop too." },
			{ Find = "shadow_bag", Container = "curb", Number = "2", Corrupt = "13", Scene = "pacer", Coach = "Look at the window of No. 2 and at the bag's shadow before you decide. Wrong things go into a quarantine locker (F) on either side of the truck." },
			{ Find = "normal_bag", Container = "bin", Number = "3", Corrupt = "13", Scene = "dark", Coach = "From here on you are on your own. Compacting something wrong costs more than a false alarm. Bags at other stops can be carried to the truck on foot; the truck skips stops you already cleared." },
			{ Find = "beeping_bag", Container = "bin", Number = "4", Corrupt = "13", Scene = "blink" },
			{ Find = "doubled_bag", Container = "bin", Number = "5", Corrupt = "13", Scene = "twins" },
			{ Find = "normal_bag", Container = "curb", Number = "6", Corrupt = "13", Scene = "tv_night" },
			{ Find = "normal_bag", Container = "bin", Number = "7", Corrupt = "13", Scene = "boarded" },
			{ Kind = "tower", Find = "normal_bag", Container = "bin", Number = "Hollow Towers", Coach = "Hollow Towers: the bin at the curb, and more bags on the landings inside." },
			{ Find = "cold_bag", Container = "curb", Number = "8", Corrupt = "13", Scene = "stare" },
			{ Find = "normal_bag", Container = "curb", Number = "9", Corrupt = "13", Scene = "lit_kitchen" },
			{ Find = "radio_bag", Container = "bin", Number = "10", Corrupt = "13", Scene = "static_tv" },
		},
		Extras = {
			{ At = 3, House = 3, Spot = "yard", Find = "normal_bag" },
			{ At = 8, House = 8, Spot = "alley", Find = "runner_bag" },
			-- Hollow Towers: bags on the landings.
			{ At = 9, House = 9, Spot = "tower1", Find = "normal_bag" },
			{ At = 9, House = 9, Spot = "tower3", Find = "normal_bag" },
		},
		Pay = { Base = 60, Correct = 8, FalseAlarm = -6, CompactedAnomaly = -15 },
	},
	[2] = {
		Id = 2,
		Title = "DAY 2 — SECOND ROUTE",
		Hints = { "The supply counter is open.", "Each scanner reads one kind of wrong. Three charges per night." },
		Street = "Hollow Lane",
		Bay = { Label = "BAY 3", Corrupt = "BAY 13" },
		ShopOpen = true,
		Stops = {
			{ Find = "heavy_bag", Container = "curb", Number = "1", Corrupt = "13", Scene = "twins_far", Coach = "Scanners sit in your device bar (keys 2-4, tap them, or D-pad left/right). Face a bag and click. Each reads one kind of wrong; its battery holds three scans a night." },
			{ Kind = "playground", Find = "doubled_bag", Container = "bin", Number = "Playground" },
			{ Find = "glowing_bag", Container = "curb", Number = "2", Corrupt = "13", Scene = "green" },
			{ Find = "squeaky_bag", Container = "bin", Number = "3", Corrupt = "13", Scene = "blinds_lit" },
			{ Find = "cold_bag", Container = "curb", Number = "4", Corrupt = "13", Scene = "frost_light" },
			{ Find = "radio_bag", Container = "bin", Number = "5", Corrupt = "13", Scene = "static_tv" },
			{ Find = "normal_bag", Container = "curb", Number = "6", Corrupt = "13", Scene = "boarded" },
			{ Find = "shadow_bag", Container = "curb", Number = "7", Corrupt = "13", Scene = "stare" },
			{ Kind = "tower", Find = "normal_bag", Container = "bin", Number = "Hollow Towers" },
			{ Find = "normal_bag", Container = "bin", Number = "8", Corrupt = "13", Scene = "tv_night", Stuck = true },
			{ Find = "beeping_bag", Container = "bin", Number = "9", Corrupt = "13", Scene = "blink_subtle" },
			{ Find = "normal_bag", Container = "curb", Number = "10", Corrupt = "13", Scene = "lit_kitchen", Fragile = true },
		},
		Extras = {
			{ At = 4, House = 4, Spot = "alley", Find = "radio_bag", Container = "bin", Stuck = true },
			{ At = 6, House = 6, Spot = "yard", Find = "normal_bag", Fragile = true },
			{ At = 10, House = 10, Spot = "alley", Find = "runner_bag" },
			{ At = 2, House = 2, Spot = "litter", Find = "normal_bag" },
			{ At = 9, House = 9, Spot = "tower2", Find = "normal_bag" },
			{ At = 9, House = 9, Spot = "tower3", Find = "glowing_bag" },
		},
		Pay = { Base = 70, Correct = 10, FalseAlarm = -8, CompactedAnomaly = -20 },
	},
}

DayConfig.Count = #DayConfig.Days

-- "3 Hollow Lane" for a house, "Playground, Hollow Lane" for the special stops.
function DayConfig.Address(stop, street: string): string
	if not stop then
		return "?"
	end
	return if stop.Kind then stop.Number .. ", " .. street else stop.Number .. " " .. street
end

return DayConfig
