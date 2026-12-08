-- HomeCatalog: the night at home. Every anomaly the crew compacted (it broke out) or
-- missed that day follows them home (secured ones stay in quarantine); each kind shows itself somewhere in the
-- house and has one countermeasure that costs money. Whatever is still active when the
-- crew goes to sleep (or the time runs out) jumps at them, and they wake up shaken:
-- their nerves fray faster the next day.
local HomeCatalog = {}

HomeCatalog.Seconds = 150 -- time at home before you fall asleep anyway (bigger house)
HomeCatalog.ShakenPerThreat = 0.25 -- next day's fear rate +25% per threat left active
HomeCatalog.ShakenMax = 2

-- [variant] = threat. Station = part name in the house (WorldBuilder.buildHome);
-- Sign = what you notice; Cure = the prompt's action; Done = what it looks like after.
HomeCatalog.Threats = {
	shadow = {
		Name = "GHOST",
		Room = "Hallway",
		Station = "FrontDoor",
		Sign = "A shadow stands at the end of the hallway.",
		Cure = "Pour a salt line",
		Done = "The salt line holds. The shadow is gone.",
		Price = 10,
	},
	cold = {
		Name = "FROST WRAITH",
		Room = "Hallway",
		Station = "Thermostat",
		Sign = "Frost creeps over the living room window.",
		Cure = "Turn the heating up",
		Done = "The radiators knock. The frost melts away.",
		Price = 12,
	},
	beeper = {
		Name = "MIMIC",
		Room = "Bedroom",
		Station = "NoiseMachine",
		Sign = "Something in the bedroom copies every sound you make.",
		Cure = "Switch on the white-noise machine",
		Done = "White noise. Nothing left to copy.",
		Price = 10,
	},
	radio = {
		Name = "STATIC HEAD",
		Room = "Living room",
		Station = "TV",
		Sign = "The TV switched itself on. Static, and a voice in it.",
		Cure = "Wrap the TV in tin foil",
		Done = "The static dies under the foil.",
		Price = 6,
	},
	duplicate = {
		Name = "DOPPELGANGER",
		Room = "Upstairs corridor",
		Station = "Mirror",
		Sign = "Your reflection in the mirror upstairs is a second too slow.",
		Cure = "Cover the mirror with a sheet",
		Done = "The mirror is covered. Nobody looks back.",
		Price = 8,
	},
	heavy = {
		Name = "FLESH MASS",
		Room = "Bedroom",
		Station = "RitualBook",
		Sign = "Something breathes under the bed.",
		Cure = "Light the candles and perform the exorcism",
		Done = "The breathing stops. The candles burn steady.",
		Price = 25,
		Hold = 4,
	},
	radioactive = {
		Name = "TOXIC WASTE",
		Room = "Bathroom",
		Station = "MedicineCabinet",
		Sign = "The bathtub glows green. A Geiger counter ticks.",
		Cure = "Take iodine pills",
		Done = "Bitter pills. The glow fades from the tub.",
		Price = 15,
	},
	runner = {
		Name = "SCUTTLER",
		Room = "Kitchen",
		Station = "Trap",
		Sign = "Tiny feet scratch inside the kitchen walls.",
		Cure = "Set a trap",
		Done = "Snap. Then silence in the walls.",
		Price = 10,
	},
}

-- Fixed order for the HUD list.
HomeCatalog.Order = { "shadow", "cold", "beeper", "radio", "duplicate", "heavy", "radioactive", "runner" }

-- Things you can buy at home that help against nothing. Every station (threat cures
-- and these) is always on offer, so what to buy is never handed to you: the signs say
-- what is there, the files on the PC say what helps.
HomeCatalog.Decoys = {
	hatch = { Cure = "Nail the attic hatch shut", Done = "The hatch is nailed shut. Something above goes quiet for a moment.", Price = 8 },
	fuses = { Cure = "Reset the fuse box", Done = "The fuses click. The bulbs keep flickering.", Price = 4 },
	dolls = { Cure = "Turn the dolls to the wall", Done = "The dolls face the wall now.", Price = 5 },
	garlic = { Cure = "Hang garlic over the bed", Done = "Garlic over the bed. It smells, at least.", Price = 6 },
	holywater = { Cure = "Sprinkle holy water on the cellar stairs", Done = "The steps are wet. Nothing hisses.", Price = 9 },
}
HomeCatalog.DecoyOrder = { "hatch", "fuses", "dolls", "garlic", "holywater" }

-- Any purchasable action at home: a threat's cure or a decoy.
function HomeCatalog.Action(id: string)
	return HomeCatalog.Threats[id] or HomeCatalog.Decoys[id]
end

return HomeCatalog
