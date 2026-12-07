-- DayConfig: what happens on each day of a run. The server reads nothing else.
-- Both days use the same street and houses (built once). Stops 1-5 are the east side
-- on the way out (odd numbers), stops 6-10 the west side on the way back (even
-- numbers), see Layout. Per day only the pickups and the window scenes change.
-- Coach = optional tip shown when the crew arrives at that stop (the tutorial on day 1).
-- Stuck = the bin lid is jammed (long hold, knocking inside); Fragile = the bag tears
-- if its carrier jumps (walk slowly).
-- Extras = optional pickups on foot while the truck is parked at stop `At` (any house:
-- Spot "yard" or "alley"). Extra money, extra risk: the longer you are out, the more
-- the fear meter climbs.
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
			{ Find = "normal_bag", Container = "curb", Number = "3", Corrupt = "13", Scene = "lit_sofa", Coach = "Lift the bag (E) and carry it to the truck's rear. Ordinary trash goes into the compactor (E)." },
			{ Find = "shadow_bag", Container = "curb", Number = "5", Corrupt = "13", Scene = "pacer", Coach = "Look at the window of No. 5 and at the bag's shadow before you decide. Wrong things go into a quarantine locker (F) on either side of the truck." },
			{ Find = "normal_bag", Container = "bin", Number = "7", Corrupt = "13", Scene = "dark", Coach = "From here on you are on your own. Compacting something wrong costs more than a false alarm. Bags at other houses can be carried to the truck on foot; the truck skips houses you already cleared." },
			{ Find = "beeping_bag", Container = "bin", Number = "9", Corrupt = "13", Scene = "blink" },
			{ Find = "doubled_bag", Container = "bin", Number = "11", Corrupt = "13", Scene = "twins" },
			{ Find = "normal_bag", Container = "curb", Number = "12", Corrupt = "13", Scene = "tv_night" },
			{ Find = "normal_bag", Container = "bin", Number = "10", Corrupt = "13", Scene = "boarded" },
			{ Find = "cold_bag", Container = "curb", Number = "8", Corrupt = "13", Scene = "stare" },
			{ Find = "normal_bag", Container = "curb", Number = "6", Corrupt = "13", Scene = "lit_kitchen" },
			{ Find = "radio_bag", Container = "bin", Number = "4", Corrupt = "13", Scene = "static_tv" },
		},
		Extras = {
			{ At = 2, House = 2, Spot = "yard", Find = "normal_bag" },
			{ At = 6, House = 6, Spot = "alley", Find = "runner_bag" },
			-- Hollow Towers (the tower block between stops 7 and 8): bags on the landings.
			{ At = 7, House = 7, Spot = "tower1", Find = "normal_bag" },
			{ At = 7, House = 7, Spot = "tower3", Find = "normal_bag" },
		},
		Pay = { Base = 60, Correct = 8, FalseAlarm = -6, CompactedAnomaly = -15 },
	},
	[2] = {
		Id = 2,
		Title = "DAY 2 — SECOND ROUTE",
		Hints = { "The supply counter is open.", "Each scanner reads one kind of wrong. One charge per night." },
		Street = "Hollow Lane",
		Bay = { Label = "BAY 3", Corrupt = "BAY 13" },
		ShopOpen = true,
		Stops = {
			{ Find = "heavy_bag", Container = "curb", Number = "3", Corrupt = "13", Scene = "twins_far", Coach = "Scanners: pick one with 1-4, then click next to the bag. Each reads one kind of wrong, one charge per night for the whole crew." },
			{ Find = "glowing_bag", Container = "curb", Number = "5", Corrupt = "13", Scene = "green" },
			{ Find = "squeaky_bag", Container = "bin", Number = "7", Corrupt = "13", Scene = "blinds_lit" },
			{ Find = "cold_bag", Container = "curb", Number = "9", Corrupt = "13", Scene = "frost_light" },
			{ Find = "radio_bag", Container = "bin", Number = "11", Corrupt = "13", Scene = "static_tv" },
			{ Find = "normal_bag", Container = "curb", Number = "12", Corrupt = "13", Scene = "boarded" },
			{ Find = "shadow_bag", Container = "curb", Number = "10", Corrupt = "13", Scene = "stare" },
			{ Find = "normal_bag", Container = "bin", Number = "8", Corrupt = "13", Scene = "tv_night", Stuck = true },
			{ Find = "beeping_bag", Container = "bin", Number = "6", Corrupt = "13", Scene = "blink_subtle" },
			{ Find = "normal_bag", Container = "curb", Number = "4", Corrupt = "13", Scene = "lit_kitchen", Fragile = true },
		},
		Extras = {
			{ At = 3, House = 3, Spot = "alley", Find = "radio_bag", Container = "bin", Stuck = true },
			{ At = 5, House = 5, Spot = "yard", Find = "normal_bag", Fragile = true },
			{ At = 8, House = 8, Spot = "alley", Find = "runner_bag" },
			{ At = 7, House = 7, Spot = "tower2", Find = "normal_bag" },
			{ At = 7, House = 7, Spot = "tower3", Find = "glowing_bag" },
		},
		Pay = { Base = 70, Correct = 10, FalseAlarm = -8, CompactedAnomaly = -20 },
	},
}

DayConfig.Count = #DayConfig.Days

return DayConfig
