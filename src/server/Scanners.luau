-- Scanners: builds the handheld scanner Tools from ScannerCatalog and keeps their
-- hotbar name in step with the battery. The server decides every reading.
local Scanners = {}

local function weldTo(handle: BasePart, p: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = p
	w.Parent = p
end

local function piece(tool: Tool, handle: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CFrame = handle.CFrame * offset
	p.Parent = tool
	weldTo(handle, p)
	return p
end

function Scanners.DisplayName(item, charge: number): string
	return if charge > 0 then item.Name .. " ●" else item.Name .. " ○"
end

function Scanners.Build(item, charge: number): Tool
	local tool = Instance.new("Tool")
	tool.Name = Scanners.DisplayName(item, charge)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ToolTip = item.Blurb
	tool:SetAttribute("ScannerId", item.Id)
	tool:SetAttribute("Charge", charge)
	tool.Grip = CFrame.new(0, -0.2, 0.3) * CFrame.Angles(math.rad(-15), 0, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.5, 1.2, 0.5)
	handle.Color = Color3.fromRGB(30, 30, 32)
	handle.CanCollide = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool

	local body = piece(tool, handle, "Body", Vector3.new(1, 0.7, 1.4), CFrame.new(0, 0.75, -0.35), item.Color)
	local screen = piece(tool, handle, "Screen", Vector3.new(0.7, 0.05, 0.55), CFrame.new(0, 1.12, -0.5), item.Screen, Enum.Material.Neon)
	screen.Transparency = if charge > 0 then 0 else 0.85
	piece(tool, handle, "Probe", Vector3.new(0.18, 0.18, 0.7), CFrame.new(0, 0.75, -1.35), Color3.fromRGB(60, 60, 64))
	local light = Instance.new("PointLight")
	light.Name = "ScreenLight"
	light.Color = item.Screen
	light.Range = 4
	light.Brightness = if charge > 0 then 0.6 else 0
	light.Parent = screen
	body:SetAttribute("Detects", item.Detects)
	return tool
end

-- Reflect the battery on an existing tool (hotbar text, dim screen).
function Scanners.SetCharge(tool: Tool, item, charge: number)
	tool:SetAttribute("Charge", charge)
	tool.Name = Scanners.DisplayName(item, charge)
	local screen = tool:FindFirstChild("Screen") :: BasePart?
	if screen then
		screen.Transparency = if charge > 0 then 0 else 0.85
		local l = screen:FindFirstChild("ScreenLight") :: PointLight?
		if l then
			l.Brightness = if charge > 0 then 0.6 else 0
		end
	end
end

return Scanners
