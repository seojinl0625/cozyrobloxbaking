--!strict
-- Builds a placeholder bakery out of plain parts so a fresh, empty place is
-- playable the moment Rojo syncs. When real models arrive (Studio or Blender),
-- put a Model named "Bakery" in Workspace and this builder will skip itself.
-- Stations are found by the "BakeryStation" attribute, so real models only
-- need that attribute on a part to hook into the game.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local ROOM_WIDTH = 48
local ROOM_DEPTH = 40
local WALL_HEIGHT = 16

local BuildBakery = {}

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function station(target: BasePart, stationId: string, actionText: string)
	target:SetAttribute("BakeryStation", stationId)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StationPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = target
end

local function chalkSign(target: BasePart, face: Enum.NormalId, title: string, lines: { string })
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	gui.Parent = target

	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = gui

	local function label(text: string, size: number, font: Enum.Font)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, -20, 0, size + 8)
		l.Font = font
		l.TextSize = size
		l.TextColor3 = Palette.Chalk
		l.Text = text
		l.Parent = gui
	end

	label(title, 56, Enum.Font.Sarpanch)
	for _, line in lines do
		label(line, 30, Enum.Font.Gotham)
	end
end

local function bulb(parent: Instance, position: Vector3)
	local b = part(parent, "Bulb", Vector3.new(0.7, 0.9, 0.7), CFrame.new(position), Palette.Bulb, Enum.Material.Neon)
	b.Shape = Enum.PartType.Ball
	b.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = Palette.Bulb
	light.Range = 14
	light.Brightness = 0.9
	light.Shadows = false
	light.Parent = b
end

local function hangingPlant(parent: Instance, top: Vector3)
	part(parent, "Pot", Vector3.new(1.6, 1.2, 1.6), CFrame.new(top), Palette.Cream, Enum.Material.Plastic)
	for i = 1, 4 do
		local offset = Vector3.new(math.sin(i * 1.7) * 0.6, -1 - i * 0.9, math.cos(i * 2.3) * 0.6)
		local leaf = part(parent, "Vine", Vector3.new(0.8, 1.2, 0.8), CFrame.new(top + offset), Palette.Leaf, Enum.Material.Grass)
		leaf.CanCollide = false
	end
end

local function loaf(parent: Instance, position: Vector3)
	part(parent, "Loaf", Vector3.new(1.6, 1, 1), CFrame.new(position), Palette.Crust, Enum.Material.Sand)
end

function BuildBakery.build()
	if Workspace:FindFirstChild("Bakery") then
		return
	end

	local bakery = Instance.new("Model")
	bakery.Name = "Bakery"

	local halfW, halfD = ROOM_WIDTH / 2, ROOM_DEPTH / 2

	-- Floor and grounds
	part(bakery, "Lawn", Vector3.new(200, 1, 200), CFrame.new(0, -1, 0), Palette.Leaf, Enum.Material.Grass)
	part(bakery, "Floor", Vector3.new(ROOM_WIDTH, 1, ROOM_DEPTH), CFrame.new(0, -0.4, 0), Palette.Oak, Enum.Material.WoodPlanks)
	part(bakery, "Rug", Vector3.new(14, 0.1, 9), CFrame.new(0, 0.15, 2), Palette.Gingham, Enum.Material.Fabric)

	-- Walls: cream plaster, sage trim. Front wall has a doorway.
	local wallY = WALL_HEIGHT / 2
	part(bakery, "BackWall", Vector3.new(ROOM_WIDTH, WALL_HEIGHT, 1), CFrame.new(0, wallY, -halfD), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "LeftWall", Vector3.new(1, WALL_HEIGHT, ROOM_DEPTH), CFrame.new(-halfW, wallY, 0), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "RightWall", Vector3.new(1, WALL_HEIGHT, ROOM_DEPTH), CFrame.new(halfW, wallY, 0), Palette.Cream, Enum.Material.Plaster)
	local sideWidth = (ROOM_WIDTH - 10) / 2
	part(bakery, "FrontWallL", Vector3.new(sideWidth, WALL_HEIGHT, 1), CFrame.new(-halfW + sideWidth / 2, wallY, halfD), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "FrontWallR", Vector3.new(sideWidth, WALL_HEIGHT, 1), CFrame.new(halfW - sideWidth / 2, wallY, halfD), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "DoorLintel", Vector3.new(10, 4, 1), CFrame.new(0, WALL_HEIGHT - 2, halfD), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "Wainscot", Vector3.new(ROOM_WIDTH - 2, 4, 0.3), CFrame.new(0, 2, -halfD + 0.65), Palette.Sage, Enum.Material.Wood)

	-- Oven (back wall)
	local oven = part(bakery, "Oven", Vector3.new(8, 6, 4), CFrame.new(-10, 3, -halfD + 2.6), Palette.Butter, Enum.Material.SmoothPlastic)
	part(bakery, "OvenDoor", Vector3.new(6, 3, 0.2), CFrame.new(-10, 2.4, -halfD + 4.65), Palette.Chalkboard, Enum.Material.Glass)
	part(bakery, "Hood", Vector3.new(6, 3, 3), CFrame.new(-10, 11, -halfD + 2), Palette.Sage, Enum.Material.SmoothPlastic)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 150, 80)
	glow.Range = 8
	glow.Brightness = 1.5
	glow.Parent = oven
	station(oven, "Oven", "Bake")

	-- Counters with sage cabinets (back wall)
	part(bakery, "Cabinets", Vector3.new(14, 3.6, 3.6), CFrame.new(4, 1.8, -halfD + 2.4), Palette.Sage, Enum.Material.Wood)
	part(bakery, "Countertop", Vector3.new(14.4, 0.4, 4), CFrame.new(4, 3.8, -halfD + 2.4), Palette.Oak, Enum.Material.Wood)

	-- Pantry shelves (left wall)
	local pantry = part(bakery, "Pantry", Vector3.new(3, 10, 12), CFrame.new(-halfW + 2, 5, -6), Palette.Oak, Enum.Material.Wood)
	for i, color in { Palette.Parchment, Palette.Butter, Palette.Berry, Palette.DustyTeal, Palette.Parchment } do
		part(bakery, "Jar", Vector3.new(1.2, 1.6, 1.2), CFrame.new(-halfW + 3.8, 7.8, -10 + i * 1.6), color, Enum.Material.Glass)
	end
	for i = 1, 3 do
		part(bakery, "Sack", Vector3.new(1.8, 2.2, 1.8), CFrame.new(-halfW + 4, 1.1, -9 + i * 2.4), Palette.Parchment, Enum.Material.Fabric)
	end
	station(pantry, "Pantry", "Buy ingredients")

	-- Recipe chalkboard (right wall)
	local board = part(bakery, "RecipeBoard", Vector3.new(0.4, 7, 10), CFrame.new(halfW - 0.8, 8, -8), Palette.Chalkboard, Enum.Material.Slate)
	part(bakery, "BoardFrame", Vector3.new(0.3, 7.6, 10.6), CFrame.new(halfW - 0.6, 8, -8), Palette.Walnut, Enum.Material.Wood)
	chalkSign(board, Enum.NormalId.Left, "Recipes", { "Learn new bakes", "here" })
	station(board, "Recipes", "Learn recipes")

	-- Planner desk for upgrades (right side)
	local desk = part(bakery, "PlannerDesk", Vector3.new(4, 3, 6), CFrame.new(halfW - 4, 1.5, 6), Palette.Walnut, Enum.Material.Wood)
	part(bakery, "Notebook", Vector3.new(1.6, 0.3, 2.2), CFrame.new(halfW - 4, 3.15, 6), Palette.Berry, Enum.Material.Fabric)
	station(desk, "Upgrades", "Plan upgrades")

	-- Display case and selling counter (front, gingham skirt)
	local counter = part(bakery, "SellCounter", Vector3.new(16, 3.4, 3), CFrame.new(0, 1.7, 9), Palette.Oak, Enum.Material.Wood)
	part(bakery, "Gingham", Vector3.new(16.2, 2.6, 0.2), CFrame.new(0, 1.4, 10.6), Palette.Gingham, Enum.Material.Fabric)
	part(bakery, "DisplayGlass", Vector3.new(10, 2.4, 2.6), CFrame.new(-2, 4.6, 9), Palette.Butter, Enum.Material.Glass).Transparency = 0.6
	for i = 0, 3 do
		loaf(bakery, Vector3.new(-5.5 + i * 2.3, 3.9, 9))
	end
	local menu = part(bakery, "MenuBoard", Vector3.new(4, 3, 0.3), CFrame.new(6, 5.4, 9) * CFrame.Angles(math.rad(-12), 0, 0), Palette.Chalkboard, Enum.Material.Slate)
	chalkSign(menu, Enum.NormalId.Back, "Fresh Bread", { "baked today" })
	station(counter, "Display", "Sell bread")

	-- Bread shelf above the counter area (back wall)
	part(bakery, "BreadShelf", Vector3.new(12, 0.5, 2), CFrame.new(4, 9, -halfD + 1.5), Palette.Oak, Enum.Material.Wood)
	for i = 0, 3 do
		loaf(bakery, Vector3.new(-0.5 + i * 3, 9.75, -halfD + 1.5))
	end

	-- String lights across the room and a few hanging plants
	for i = 0, 10 do
		local x = -halfW + 4 + i * ((ROOM_WIDTH - 8) / 10)
		local sag = math.sin(i / 10 * math.pi) * 1.5
		bulb(bakery, Vector3.new(x, WALL_HEIGHT - 2.5 - sag, -2))
	end
	hangingPlant(bakery, Vector3.new(-halfW + 2, WALL_HEIGHT - 3, 6))
	hangingPlant(bakery, Vector3.new(halfW - 2, WALL_HEIGHT - 3, -16))
	hangingPlant(bakery, Vector3.new(12, WALL_HEIGHT - 3, -halfD + 2))

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.CFrame = CFrame.new(0, 0.2, 16)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = bakery

	bakery.Parent = Workspace
end

-- Warm evening light, like the moodboard.
function BuildBakery.applyLighting()
	Lighting.ClockTime = 18.6
	Lighting.Brightness = 1.6
	Lighting.Ambient = Color3.fromRGB(120, 98, 80)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 120, 104)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.3

	if not Lighting:FindFirstChild("CozyGrade") then
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "CozyGrade"
		grade.TintColor = Color3.fromRGB(255, 240, 222)
		grade.Saturation = -0.05
		grade.Contrast = 0.05
		grade.Parent = Lighting
	end
	if not Lighting:FindFirstChild("CozyBloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "CozyBloom"
		bloom.Intensity = 0.6
		bloom.Size = 28
		bloom.Threshold = 1.2
		bloom.Parent = Lighting
	end
end

return BuildBakery
