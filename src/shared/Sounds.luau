-- Sounds: asset ids used by the client. An empty id means "subtitle only".
-- All ids are free Creator Store audio by ProSoundEffects / APMOfficial (Roblox-licensed),
-- except Beep (Andrewdude302, public). Every id was load-checked in Studio.
local Sounds = {
	Beep = "rbxassetid://5471337533", -- truck reverse beep, single
	Compact = "rbxassetid://9120270688", -- truck hit body, metallic
	Lock = "rbxassetid://9114881875", -- iron door latch
	Squeak = "rbxassetid://9125994570", -- rubber squeak
	Static = "rbxassetid://9125774208", -- police radio voices + static
	EngineStart = "rbxassetid://9125349929", -- pickup start + idle (trimmed)
	EngineStop = "rbxassetid://9114142431", -- door latch (key turned off)
	EngineLoop = "rbxassetid://9112988114", -- engine idle loop
	PickUp = "rbxassetid://9117414729", -- plastic bag jerk
	ScanHum = "rbxassetid://9119997638", -- device hum (trimmed)
	ScanPositive = "rbxassetid://9114564963", -- geiger counter (trimmed)
	ScanNegative = "rbxassetid://9119141141", -- short nasal beep
	Buy = "rbxassetid://9114026047", -- date stamp
	Clock = "rbxassetid://9125482360", -- date stamp, reverberant
	Corrupt = "rbxassetid://134785366676981", -- deep boom
	Cold = "rbxassetid://9113286782", -- wind gust (trimmed)
	Ambience = "rbxassetid://9112764573", -- crickets at night, looped
	-- Heard through the house windows (looped, HouseScenes)
	TvMurmur = "rbxassetid://9119996136", -- subdued crowd walla, like a TV in the next room
	Hum = "rbxassetid://9112889082", -- transformer hum (green room)
	Buzz = "rbxassetid://9112823813", -- light bulb buzz (blinking room)
	AirBrake = "rbxassetid://109083794861112", -- bus air brake hiss when the truck stops (DisBuilder, public)
	Heartbeat = "rbxassetid://9119855716", -- low pulsing whomp, looped as a heartbeat when scared
	Click = "rbxassetid://9119730203", -- switch click (flashlight)
	BagRustle = "rbxassetid://9120258581", -- trash movement, rummaging (carrying a bag)
	BagClatter = "rbxassetid://9117855070", -- soft metallic clinking, like cans in a bag
	-- Music (ProSoundEffects tonal beds, looped)
	Music = "rbxassetid://9114228148", -- eerie metallic swirling tone, hollow: the night outside
	ChaseMusic = "rbxassetid://9114226992", -- eerie metallic tone that builds: something follows you
	-- The house at night (ProSoundEffects)
	Creak = "rbxassetid://9114496277", -- floor creaks, slow, somewhat reverberant room
	Creak2 = "rbxassetid://9114493757", -- floor creaks, stress
	Thud = "rbxassetid://9113479759", -- body fall on carpet: a low thud from another room
	DoorBang = "rbxassetid://9114748191", -- a door bouncing against the wall, rattling
	Drip = "rbxassetid://9120526794", -- single drops into a tin bucket, slow (cellar, looped)
}

-- Mixer: SoundGroup name -> volume. The client ducks Ambience while the engine runs.
Sounds.Groups = { GM_Ambience = 0.7, GM_Effects = 1, GM_Truck = 0.8, GM_Houses = 0.9, GM_Music = 0.95 }

-- Long clips are cut to a short window: [id] = { Start = seconds, Length = seconds }.
Sounds.Trim = {
	[Sounds.Static] = { Start = 0, Length = 3.5 },
	[Sounds.EngineStart] = { Start = 0, Length = 4 },
	[Sounds.ScanHum] = { Start = 0, Length = 1.4 },
	[Sounds.ScanPositive] = { Start = 0, Length = 2.6 },
	[Sounds.Cold] = { Start = 0, Length = 3 },
	[Sounds.AirBrake] = { Start = 0, Length = 2.5 },
	[Sounds.PickUp] = { Start = 0, Length = 1.2 },
}

return Sounds
