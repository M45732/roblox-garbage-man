-- FindCatalog: every kind of pickup. All bags look identical; anomalies differ only in
-- behaviour (Variant), which FindModels and the client turn into effects.
-- Kind = which scanner reads it (ScannerCatalog.Detects); normal finds have no Kind.
--   normal      : nothing supernatural, anywhere
--   squeak      : normal bag with a squeaky toy inside (a decoy)
--   shadow      : the bag is still, its shadow moves                   Spectral
--   cold        : the headlamp stutters and breath fogs next to it     Spectral
--   beeper      : imitates the truck's reverse beeper                  Electronic
--   radio       : radio static from a bin with no radio in it          Electronic
--   duplicate   : after lifting it, the same bag is still in the bin   Duplicate
--   heavy       : weighs as much as two bags, you walk slowly          Duplicate
--   radioactive : a faint green glow, now and then                     Radioactive
--   runner      : the bag has legs and runs from you; freezes in torchlight  Living (no scanner)
return {
	normal_bag = { Anomaly = false, Label = "Garbage bag", Variant = "normal" },
	squeaky_bag = { Anomaly = false, Label = "Bag with a squeaky toy", Variant = "squeak" },
	shadow_bag = { Anomaly = true, Kind = "Spectral", Label = "Bag with a moving shadow", Variant = "shadow" },
	cold_bag = { Anomaly = true, Kind = "Spectral", Label = "Bag with a cold spot", Variant = "cold" },
	beeping_bag = { Anomaly = true, Kind = "Electronic", Label = "Bag imitating the reverse beeper", Variant = "beeper" },
	radio_bag = { Anomaly = true, Kind = "Electronic", Label = "Bag broadcasting static", Variant = "radio" },
	doubled_bag = { Anomaly = true, Kind = "Duplicate", Label = "Bag that stayed in the bin", Variant = "duplicate" },
	heavy_bag = { Anomaly = true, Kind = "Duplicate", Label = "Bag that weighs double", Variant = "heavy" },
	glowing_bag = { Anomaly = true, Kind = "Radioactive", Label = "Bag with a faint glow", Variant = "radioactive" },
	runner_bag = { Anomaly = true, Kind = "Living", Label = "Bag that ran away on legs", Variant = "runner" },
}
