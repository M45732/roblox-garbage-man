-- DepotPresenter: everything the player sees change because of their decisions:
-- house numbers / the bay sign (falsified by compacted anomalies) and the contents
-- of the quarantine window at the depot.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage:WaitForChild("GarbageMan"):WaitForChild("Shared"):WaitForChild("Layout"))

local DepotPresenter = {}

local world, catalog, FindModels, dayCfg

function DepotPresenter.Init(worldRefs, findCatalog, findModels)
	world = worldRefs
	catalog = findCatalog
	FindModels = findModels
end

function DepotPresenter.SetDay(cfg)
	dayCfg = cfg
end

local CORRUPT_COLOR = Color3.fromRGB(196, 44, 32)

function DepotPresenter.ApplyNumbers(corruptions)
	for _, plate in CollectionService:GetTagged("GM_NumberPlate") do
		if not plate:IsDescendantOf(world.Folder) then
			continue
		end
		local target = plate:GetAttribute("Target")
		local normal, corrupt
		if target == "Bay" then
			normal, corrupt = dayCfg.Bay.Label, dayCfg.Bay.Corrupt
		else
			local stop = dayCfg.Stops[tonumber(target)]
			if not stop then
				continue
			end
			normal, corrupt = stop.Number, stop.Corrupt
		end
		local isCorrupt = corruptions[target] == true
		local label = plate:FindFirstChild("Label", true)
		if label then
			label.Text = if isCorrupt then corrupt else normal
			label.TextColor3 = if isCorrupt then CORRUPT_COLOR else plate:GetAttribute("NormalColor")
			label.Rotation = 0
			label.TextTransparency = 0
		end
		plate:SetAttribute("Corrupted", isCorrupt)
	end
end

-- `list` = { { Stop, Find, Number? } }. revealed = show each find's true form (after a
-- night behind the glass) instead of the bag that was brought in.
function DepotPresenter.ShowQuarantine(list, revealed: boolean?)
	local window = world.Window
	local contents = window:FindFirstChild("Contents")
	contents:ClearAllChildren()
	local slots = Layout.Window.Slots
	local real = 0
	for k = 1, slots do
		local placard = window:FindFirstChild("Placard" .. k)
		local label = placard and placard:FindFirstChild("Label", true)
		local item = list[k]
		local variant = item and catalog[item.Find].Variant
		local number = item and (item.Number or (dayCfg.Stops[item.Stop] and dayCfg.Stops[item.Stop].Number) or "?")
		if item and catalog[item.Find].Anomaly then
			real += 1
		end
		if label then
			if not item then
				label.Text = string.format("Q%d — EMPTY", k)
			elseif revealed then
				label.Text = string.format("Q%d — %s", k, FindModels.TrueFormName(variant))
			else
				label.Text = string.format("Q%d — NO. %s", k, number)
			end
		end
		if item then
			if revealed then
				FindModels.TrueForm(variant, Layout.SlotBase(k), contents)
			else
				FindModels.WindowItem(variant, Layout.SlotBase(k), contents)
			end
		end
	end
	local counter = window:FindFirstChild("Counter")
	local counterLabel = counter and counter:FindFirstChild("Label", true)
	if counterLabel then
		counterLabel.Text = if #list == 0
			then "EMPTY — NOTHING SECURED"
			elseif revealed then string.format("%d CONTAINED — %d JUST TRASH", real, #list - real)
			else string.format("%d SECURED THIS RUN", #list)
	end
end

function DepotPresenter.Reset()
	DepotPresenter.ApplyNumbers({})
	DepotPresenter.ShowQuarantine({})
end

return DepotPresenter
