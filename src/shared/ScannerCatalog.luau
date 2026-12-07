-- ScannerCatalog: handheld testers sold at the depot supply counter.
-- Each one reads exactly one kind of anomaly (FindCatalog.Kind) and holds one
-- charge per night; the charge refills when the next day starts.
local ScannerCatalog = {}

ScannerCatalog.Order = { "geiger", "ghost", "frequency", "scale" }

ScannerCatalog.Items = {
	geiger = {
		Id = "geiger",
		Name = "Geiger Counter",
		Detects = "Radioactive",
		Price = 55,
		Color = Color3.fromRGB(226, 196, 40),
		Screen = Color3.fromRGB(120, 255, 90),
		Blurb = "Clicks at radiation. Blind to everything else.",
		Examples = "Window hint: a room glowing sick green.",
	},
	ghost = {
		Id = "ghost",
		Name = "Ghost Scanner",
		Detects = "Spectral",
		Price = 60,
		Color = Color3.fromRGB(90, 96, 120),
		Screen = Color3.fromRGB(150, 200, 255),
		Blurb = "Reads cold spots and things that should not move.",
		Examples = "Window hints: a pacing shape, a pale watcher, frost.",
	},
	frequency = {
		Id = "frequency",
		Name = "Frequency Scanner",
		Detects = "Electronic",
		Price = 45,
		Color = Color3.fromRGB(40, 110, 120),
		Screen = Color3.fromRGB(255, 170, 60),
		Blurb = "Finds signals that have no electronics to come from.",
		Examples = "Window hints: a light blinking like a beeper, static on TV.",
	},
	scale = {
		Id = "scale",
		Name = "Mass Scale",
		Detects = "Duplicate",
		Price = 40,
		Color = Color3.fromRGB(150, 150, 156),
		Screen = Color3.fromRGB(240, 240, 220),
		Blurb = "Weighs a pickup. Tells you if there is more of it than there should be.",
		Examples = "Window hint: two residents who look exactly alike.",
	},
}

ScannerCatalog.ChargesPerDay = 1

return ScannerCatalog
