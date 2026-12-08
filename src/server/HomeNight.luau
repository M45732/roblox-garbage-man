-- HomeNight: switches the house (WorldBuilder.buildHome) for the night at home.
-- Every threat (HomeCatalog) has a station with a CurePrompt, sign parts (HomeSign)
-- and a looping sound while active, and done parts (HomeDone) once it was countered.
-- Decoys (HomeCatalog.Decoys) are stations too; buying one only changes how it looks
-- (HomeDone shown, HomeUndo hidden). All stations are on offer every night.
-- It also puts the true forms of uncountered threats on the scare stage below.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("GarbageMan"):WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Layout"))
local Sounds = require(Shared:WaitForChild("Sounds"))
local HomeCatalog = require(Shared:WaitForChild("HomeCatalog"))
local FindModels = require(script.Parent:WaitForChild("FindModels"))

local HomeNight = {}

-- What each threat sounds like while it is active (looped at its sign or station).
local SOUND = {
	shadow = { Sounds.TvMurmur, 0.35, 0.6 }, -- id, volume, playback speed: low murmuring
	cold = { Sounds.Cold, 0.6, 0.8 },
	beeper = { Sounds.Beep, 0.25, 0.75 },
	radio = { Sounds.Static, 0.45, 1 },
	duplicate = { Sounds.Buzz, 0.35, 0.7 },
	heavy = { Sounds.Heartbeat, 0.9, 0.55 },
	radioactive = { Sounds.ScanPositive, 0.45, 1 },
	runner = { Sounds.PickUp, 0.5, 1.6 },
}

local home: Instance? = nil
local stations = {} -- [variant] = station part
local signs = {} -- [variant] = { parts }
local dones = {} -- [variant] = { parts }
local undos = {} -- [id] = { parts shown until the action was bought }
local sounds = {} -- [variant] = Sound
local scares = {} -- spawned true forms

local function show(p: BasePart, on: boolean)
	p.Transparency = if on then (p:GetAttribute("ShowT") or 0) else 1
	for _, l in p:GetChildren() do
		if l:IsA("Light") then
			l.Enabled = on
		end
	end
end

function HomeNight.Setup(folder: Instance)
	home = folder
	table.clear(stations)
	table.clear(signs)
	table.clear(dones)
	table.clear(undos)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			local v = d:GetAttribute("HomeStation")
			if v then
				stations[v] = d
			end
			v = d:GetAttribute("HomeSign")
			if v then
				signs[v] = signs[v] or {}
				table.insert(signs[v], d)
			end
			v = d:GetAttribute("HomeDone")
			if v then
				dones[v] = dones[v] or {}
				table.insert(dones[v], d)
			end
			v = d:GetAttribute("HomeUndo")
			if v then
				undos[v] = undos[v] or {}
				table.insert(undos[v], d)
			end
		end
	end
	for id, action in HomeCatalog.Decoys do
		local st = stations[id]
		local pp = st and st:FindFirstChild("CurePrompt") :: ProximityPrompt?
		if pp then
			pp.ActionText = string.format("%s ($%d)", action.Cure, action.Price)
			pp.HoldDuration = action.Hold or 0.8
		end
	end
	for variant, threat in HomeCatalog.Threats do
		local st = stations[variant]
		local pp = st and st:FindFirstChild("CurePrompt") :: ProximityPrompt?
		if pp then
			pp.ActionText = string.format("%s ($%d)", threat.Cure, threat.Price)
			pp.HoldDuration = threat.Hold or 0.8
		end
		local spec = SOUND[variant]
		local at = (signs[variant] and signs[variant][1]) or st
		if spec and at and not sounds[variant] then
			local s = Instance.new("Sound")
			s.Name = "ThreatSound"
			s.SoundId = spec[1]
			s.Volume = spec[2]
			s.PlaybackSpeed = spec[3]
			s.Looped = true
			s.RollOffMaxDistance = 45
			s.RollOffMinDistance = 6
			s.Parent = at
			sounds[variant] = s
		end
	end
end

function HomeNight.Prompt(variant: string): ProximityPrompt?
	local st = stations[variant]
	return st and st:FindFirstChild("CurePrompt") :: ProximityPrompt?
end

function HomeNight.Station(variant: string): BasePart?
	return stations[variant]
end

function HomeNight.SleepPrompt(): ProximityPrompt?
	local m = home and home:FindFirstChild("Mattress")
	return m and m:FindFirstChild("SleepPrompt") :: ProximityPrompt?
end

local function setTV(active: boolean)
	local tv = stations.radio
	if not tv then
		return
	end
	if active then
		CollectionService:AddTag(tv, "GM_TVFlicker")
	else
		CollectionService:RemoveTag(tv, "GM_TVFlicker")
		tv.Color = Color3.fromRGB(10, 10, 12)
	end
	local l = tv:FindFirstChild("Light") :: Light?
	if l then
		l.Enabled = active
	end
end

local function setWater(toxic: boolean)
	local water = home and home:FindFirstChild("BathWater") :: BasePart?
	if water then
		water.Color = if toxic then Color3.fromRGB(70, 200, 60) else water:GetAttribute("NormalColor") or water.Color
	end
end

-- Everything calm: no signs, no sounds, nothing countered, prompts off. Morning light off
-- unless `dawn` (the wake-up view).
local function allIds(): { string }
	local ids = {}
	for id in HomeCatalog.Threats do
		table.insert(ids, id)
	end
	for id in HomeCatalog.Decoys do
		table.insert(ids, id)
	end
	return ids
end

function HomeNight.Reset(dawn: boolean?)
	for _, variant in allIds() do
		for _, p in signs[variant] or {} do
			show(p, false)
		end
		for _, p in dones[variant] or {} do
			show(p, false)
		end
		for _, p in undos[variant] or {} do
			show(p, true)
		end
		if sounds[variant] then
			sounds[variant]:Stop()
		end
		local pp = HomeNight.Prompt(variant)
		if pp then
			pp.Enabled = false
		end
	end
	setTV(false)
	setWater(false)
	local sleep = HomeNight.SleepPrompt()
	if sleep then
		sleep.Enabled = false
	end
	HomeNight.SetDawn(dawn ~= false)
	HomeNight.ClearScares()
end

function HomeNight.SetDawn(on: boolean)
	local d = home and home:FindFirstChild("Dawn") :: BasePart?
	if not d then
		return
	end
	d.Color = if on then Color3.fromRGB(200, 210, 230) else Color3.fromRGB(8, 10, 18)
	d.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local l = d:FindFirstChildOfClass("SurfaceLight")
	if l then
		l.Enabled = on
	end
end

-- A threat shows itself: signs on, sound on.
function HomeNight.Activate(variant: string)
	for _, p in signs[variant] or {} do
		show(p, true)
	end
	if sounds[variant] then
		sounds[variant]:Play()
	end
	if variant == "radio" then
		setTV(true)
	elseif variant == "radioactive" then
		setWater(true)
	end
end

-- Every station is on offer (threat cures and decoys alike).
function HomeNight.OpenAll()
	for _, id in allIds() do
		local pp = HomeNight.Prompt(id)
		if pp then
			pp.Enabled = true
		end
	end
end

-- The countermeasure worked: signs and sound off, the "done" look on, prompt off.
function HomeNight.Counter(variant: string)
	for _, p in signs[variant] or {} do
		show(p, false)
	end
	for _, p in dones[variant] or {} do
		show(p, true)
	end
	for _, p in undos[variant] or {} do
		show(p, false)
	end
	if sounds[variant] then
		sounds[variant]:Stop()
	end
	if variant == "radio" then
		setTV(false)
	elseif variant == "radioactive" then
		setWater(false)
	end
	local pp = HomeNight.Prompt(variant)
	if pp then
		pp.Enabled = false
	end
end

-- Going to sleep: every prompt off, every sound off.
function HomeNight.Silence()
	for _, variant in allIds() do
		if sounds[variant] then
			sounds[variant]:Stop()
		end
		local pp = HomeNight.Prompt(variant)
		if pp then
			pp.Enabled = false
		end
	end
	local sleep = HomeNight.SleepPrompt()
	if sleep then
		sleep.Enabled = false
	end
end

-- True forms of the given variants on the scare stage; returns their base CFrames.
function HomeNight.SpawnScares(variants: { string }): { CFrame }
	HomeNight.ClearScares()
	local stage = home and home:FindFirstChild("ScareStage")
	local bases = {}
	for k, variant in variants do
		local base = Layout.ScareBase(k)
		local m = FindModels.TrueForm(variant, base, stage or workspace)
		-- Lit from the camera side in a sick red.
		local lamp = Instance.new("Part")
		lamp.Name = "ScareLight"
		lamp.Anchored = true
		lamp.CanCollide = false
		lamp.Transparency = 1
		lamp.Size = Vector3.new(0.2, 0.2, 0.2)
		lamp.CFrame = base * CFrame.new(0, 3, -4)
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 60, 50)
		l.Brightness = 3
		l.Range = 14
		l.Parent = lamp
		lamp.Parent = m
		table.insert(scares, m)
		bases[k] = base
	end
	return bases
end

function HomeNight.ClearScares()
	for _, m in scares do
		m:Destroy()
	end
	table.clear(scares)
end

return HomeNight
