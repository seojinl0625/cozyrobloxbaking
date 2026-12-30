--!strict
-- Realistic-looking models of the peddler's basics, so every item sold at the cart is
-- a real object on it: a burlap flour sack, a cotton sack of rice flour, a block of
-- butter on a board, a wicker basket of eggs, glass milk bottles, a glass jar of sugar
-- cubes and a honey pot with a wooden dipper.
--
-- IngredientModels.build(id, parent, at) builds a Model whose base sits at `at`
-- (bottom centre; the labelled front faces `at.LookVector`).
-- Each is about 1.5 studs across. The client copies these into the cart's menu too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))
local Build = require(script.Parent:WaitForChild("Build"))

local IngredientModels = {}

local BURLAP = Color3.fromRGB(196, 164, 118)
local COTTON = Color3.fromRGB(240, 236, 226)
local TWINE = Color3.fromRGB(150, 116, 74)
local FLOUR = Color3.fromRGB(250, 248, 240)
local BUTTER = Color3.fromRGB(246, 222, 130)
local WICKER = Color3.fromRGB(176, 128, 72)
local EGG_BROWN = Color3.fromRGB(214, 168, 120)
local EGG_CREAM = Color3.fromRGB(244, 230, 206)
local GLASS = Color3.fromRGB(220, 236, 240)
local HONEY = Color3.fromRGB(222, 150, 34)
local CERAMIC = Color3.fromRGB(232, 206, 150)
local CORK = Color3.fromRGB(176, 138, 92)

type B = { model: Model, at: CFrame }

local function quiet(p: BasePart): BasePart
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = true
	return p
end

local function block(b: B, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?): BasePart
	return quiet(Build.part(b.model, name, size, b.at * offset, color, material))
end

local function ball(b: B, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?): BasePart
	return quiet(Build.ball(b.model, name, size, b.at * offset, color, material))
end

local function cyl(b: B, name: string, height: number, diameter: number, offset: CFrame, color: Color3, material: Enum.Material?): BasePart
	return quiet(Build.cylinder(b.model, name, height, diameter, b.at * offset, color, material))
end

-- A printed label on the front of a part (its -Z face in the model's frame is Front).
local function label(p: BasePart, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 1
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Fondamento
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	t.Parent = gui
end

local builders: { [string]: (B) -> () } = {}

-- Burlap sack, gathered and tied at the top, a little flour spilling over, a wheat sprig.
function builders.Flour(b)
	ball(b, "SackBody", Vector3.new(1.5, 1.9, 1.2), CFrame.new(0, 0.95, 0), BURLAP, Enum.Material.Fabric)
	ball(b, "SackNeck", Vector3.new(0.8, 0.6, 0.7), CFrame.new(0, 1.95, 0), BURLAP, Enum.Material.Fabric)
	cyl(b, "Twine", 0.12, 0.62, CFrame.new(0, 1.8, 0), TWINE, Enum.Material.Fabric)
	ball(b, "SackMouth", Vector3.new(0.7, 0.25, 0.6), CFrame.new(0, 2.25, 0), FLOUR, Enum.Material.Sand)
	local tag = block(b, "SackLabel", Vector3.new(0.9, 0.55, 0.02), CFrame.new(0, 0.95, -0.6), COTTON, Enum.Material.Fabric)
	label(tag, "FLOUR", Palette.Walnut)
	for i = -1, 1 do
		local stem = block(b, "WheatStem", Vector3.new(0.04, 0.9, 0.04), CFrame.new(0.25 + i * 0.07, 2.4, 0.1) * CFrame.Angles(0, 0, math.rad(-12 + i * 10)), Color3.fromRGB(214, 176, 96))
		Build.ghost(stem)
		ball(b, "WheatEar", Vector3.new(0.12, 0.3, 0.12), CFrame.new(0.15 + i * 0.16, 2.9, 0.1) * CFrame.Angles(0, 0, math.rad(-12 + i * 10)), Color3.fromRGB(222, 184, 104), Enum.Material.Sand)
	end
end

-- A smaller white cotton sack with a blue band, folded open to show the fine flour.
function builders.RiceFlour(b)
	block(b, "SackBody", Vector3.new(1.2, 1.4, 0.9), CFrame.new(0, 0.7, 0), COTTON, Enum.Material.Fabric)
	block(b, "SackFold", Vector3.new(1.26, 0.22, 0.96), CFrame.new(0, 1.32, 0), Color3.fromRGB(226, 220, 206), Enum.Material.Fabric)
	ball(b, "FlourMound", Vector3.new(1, 0.4, 0.75), CFrame.new(0, 1.42, 0), FLOUR, Enum.Material.Sand)
	local band = block(b, "SackBand", Vector3.new(1.22, 0.4, 0.02), CFrame.new(0, 0.72, -0.46), Color3.fromRGB(118, 150, 196), Enum.Material.Fabric)
	label(band, "RICE FLOUR", Palette.Starlight)
	-- A little wooden scoop resting in the flour.
	block(b, "ScoopHandle", Vector3.new(0.08, 0.08, 0.7), CFrame.new(0.25, 1.6, 0.15) * CFrame.Angles(math.rad(25), 0, 0), Palette.Oak, Enum.Material.Wood)
	ball(b, "ScoopBowl", Vector3.new(0.3, 0.15, 0.3), CFrame.new(0.25, 1.48, -0.2), Palette.Oak, Enum.Material.Wood)
end

-- A block of butter, half unwrapped from its paper, on a wooden board with a knife.
function builders.Butter(b)
	block(b, "Board", Vector3.new(1.6, 0.12, 1.1), CFrame.new(0, 0.06, 0), Palette.Oak, Enum.Material.Wood)
	block(b, "ButterBlock", Vector3.new(0.9, 0.42, 0.55), CFrame.new(-0.1, 0.33, 0), BUTTER, Enum.Material.SmoothPlastic)
	block(b, "Paper", Vector3.new(0.5, 0.44, 0.57), CFrame.new(0.15, 0.33, 0), COTTON, Enum.Material.SmoothPlastic)
	block(b, "PaperFlap", Vector3.new(0.4, 0.02, 0.6), CFrame.new(0.55, 0.14, 0) * CFrame.Angles(0, 0, math.rad(-8)), COTTON, Enum.Material.SmoothPlastic)
	-- A curl shaved off the end.
	ball(b, "ButterCurl", Vector3.new(0.22, 0.14, 0.2), CFrame.new(-0.62, 0.2, 0.25), BUTTER)
	block(b, "KnifeBlade", Vector3.new(0.55, 0.03, 0.12), CFrame.new(-0.35, 0.14, 0.4) * CFrame.Angles(0, math.rad(20), 0), Color3.fromRGB(200, 204, 210), Enum.Material.Metal)
	block(b, "KnifeHandle", Vector3.new(0.4, 0.07, 0.1), CFrame.new(0.12, 0.15, 0.56) * CFrame.Angles(0, math.rad(20), 0), Palette.Walnut, Enum.Material.Wood)
end

-- A round wicker basket with a gingham cloth and a clutch of brown and cream eggs.
function builders.Eggs(b)
	cyl(b, "Basket", 0.6, 1.5, CFrame.new(0, 0.3, 0), WICKER, Enum.Material.Fabric)
	cyl(b, "BasketRim", 0.12, 1.6, CFrame.new(0, 0.62, 0), Color3.fromRGB(150, 104, 56), Enum.Material.Wood)
	block(b, "Cloth", Vector3.new(0.9, 0.04, 0.9), CFrame.new(0.35, 0.66, 0.35) * CFrame.Angles(0, math.rad(45), math.rad(-20)), Palette.Gingham, Enum.Material.Fabric)
	local spots = { Vector3.new(-0.3, 0, -0.2), Vector3.new(0.25, 0, -0.25), Vector3.new(0, 0, 0.25), Vector3.new(-0.32, 0.18, 0.2), Vector3.new(0.05, 0.2, -0.02) }
	for i, p in spots do
		ball(b, "Egg", Vector3.new(0.42, 0.56, 0.42), CFrame.new(p.X, 0.85 + p.Y, p.Z) * CFrame.Angles(math.rad(15 * (i % 2)), 0, math.rad(-10 + i * 5)), if i % 2 == 0 then EGG_CREAM else EGG_BROWN)
	end
	-- Split willow uprights tucked under three bands.
	for i = 1, 12 do
		local angle = i * math.pi / 6
		block(b, "Upright", Vector3.new(0.075, 0.54, 0.04),
			CFrame.Angles(0, angle, 0) * CFrame.new(0, 0.31, -0.75), TWINE, Enum.Material.Wood)
	end
	for i = 0, 2 do
		cyl(b, "WickerBand", 0.06, 1.56, CFrame.new(0, 0.08 + 0.21*i, 0), WICKER, Enum.Material.Wood)
	end
	-- Fit each segment to its two endpoints on the oval. Slight overlap
	-- closes the outer corners where the bent wood changes direction.
	local x, y = 0.72, 0.64
	for i = 1, 12 do
		local a = i * math.pi / 12
		local nx, ny = math.cos(a)*0.72, 0.64 + math.sin(a)*0.94
		local dx, dy = nx-x, ny-y
		local pose = CFrame.new((x+nx)/2, (y+ny)/2, 0) * CFrame.Angles(0, 0, math.atan2(dy, dx))
		block(b, "Handle", Vector3.new(math.sqrt(dx*dx+dy*dy)+0.024, 0.09, 0.12), pose, TWINE, Enum.Material.Wood)
		x, y = nx, ny
	end
end

-- Two old-fashioned glass milk bottles with foil caps.
function builders.Milk(b)
	for i, x in { -0.32, 0.34 } do
		local h = if i == 1 then 1.3 else 1.15
		local bottle = cyl(b, "Bottle", h, 0.56, CFrame.new(x, h / 2, 0), GLASS, Enum.Material.Glass)
		bottle.Transparency = 0.55
		cyl(b, "MilkInside", h - 0.2, 0.48, CFrame.new(x, (h - 0.2) / 2 + 0.04, 0), FLOUR, Enum.Material.SmoothPlastic)
		local neck = cyl(b, "Neck", 0.3, 0.32, CFrame.new(x, h + 0.15, 0), GLASS, Enum.Material.Glass)
		neck.Transparency = 0.55
		cyl(b, "MilkNeck", 0.26, 0.26, CFrame.new(x, h + 0.13, 0), FLOUR)
		cyl(b, "Cap", 0.08, 0.36, CFrame.new(x, h + 0.33, 0), if i == 1 then Color3.fromRGB(70, 150, 200) else Palette.Gilt, Enum.Material.Metal)
	end
	local tag = block(b, "BottleLabel", Vector3.new(0.5, 0.35, 0.02), CFrame.new(-0.32, 0.6, -0.29), COTTON)
	label(tag, "MILK", Color3.fromRGB(70, 150, 200))
end

-- A glass jar of sugar cubes with a cork stopper and a twine bow.
function builders.Sugar(b)
	local jar = cyl(b, "Jar", 1.2, 1, CFrame.new(0, 0.6, 0), GLASS, Enum.Material.Glass)
	jar.Transparency = 0.6
	for layer = 0, 2 do
		for i = 0, 3 do
			local x = (i % 2) * 0.32 - 0.16
			local z = (i // 2) * 0.32 - 0.16
			block(b, "SugarCube", Vector3.new(0.28, 0.28, 0.28), CFrame.new(x, 0.18 + layer * 0.3, z) * CFrame.Angles(0, math.rad(layer * 20), 0), FLOUR, Enum.Material.Sand)
		end
	end
	cyl(b, "Cork", 0.3, 0.75, CFrame.new(0, 1.32, 0), CORK, Enum.Material.Sand)
	cyl(b, "Twine", 0.08, 1.04, CFrame.new(0, 1.08, 0), TWINE, Enum.Material.Fabric)
	ball(b, "Bow", Vector3.new(0.3, 0.16, 0.08), CFrame.new(0, 1.08, -0.53), Palette.Rose, Enum.Material.Fabric)
end

-- A round ceramic honey pot with a lid, a wooden dipper and a golden drip.
function builders.Honey(b)
	ball(b, "Pot", Vector3.new(1.3, 1.2, 1.3), CFrame.new(0, 0.6, 0), CERAMIC, Enum.Material.SmoothPlastic)
	cyl(b, "PotBand", 0.2, 1.22, CFrame.new(0, 0.78, 0), HONEY, Enum.Material.SmoothPlastic)
	cyl(b, "Lid", 0.14, 0.85, CFrame.new(0, 1.22, 0), CERAMIC)
	ball(b, "LidKnob", Vector3.new(0.22, 0.18, 0.22), CFrame.new(0, 1.35, 0), CERAMIC)
	-- Golden honey dripping from the rim.
	ball(b, "Drip", Vector3.new(0.18, 0.4, 0.12), CFrame.new(-0.45, 0.95, -0.38), HONEY, Enum.Material.Glass).Transparency = 0.15
	-- The dipper leaning on the pot: a stick with a ridged head.
	local tilt = CFrame.new(0.45, 1.25, 0.1) * CFrame.Angles(0, 0, math.rad(-35))
	block(b, "DipperStick", Vector3.new(0.08, 1, 0.08), tilt, Palette.Oak, Enum.Material.Wood)
	for i = 0, 2 do
		cyl(b, "DipperRidge", 0.1, 0.3 - i * 0.04, tilt * CFrame.new(0, 0.5 + i * 0.12, 0), Palette.Oak, Enum.Material.Wood)
	end
end

-- Garden crops, as they come out of the garden (used for the mixing pot's pictures).

local BOWL = Color3.fromRGB(236, 222, 196)

-- A shallow ceramic bowl with a sage band, for loose things like beans and nuts.
local function bowl(b: B)
	cyl(b, "Bowl", 0.45, 1.5, CFrame.new(0, 0.22, 0), BOWL, Enum.Material.SmoothPlastic)
	cyl(b, "BowlBand", 0.1, 1.54, CFrame.new(0, 0.36, 0), Palette.Sage, Enum.Material.SmoothPlastic)
end

-- A heap of small rounded pieces in a bowl.
local function heap(b: B, name: string, size: Vector3, colors: { Color3 }, count: number)
	for i = 1, count do
		local a = i * 2.4
		local r = 0.12 + (i % 4) * 0.13
		local y = 0.5 + (i // 6) * 0.14
		ball(b, name, size, CFrame.new(math.cos(a) * r, y, math.sin(a) * r) * CFrame.Angles(a, a * 0.7, 0), colors[(i % #colors) + 1])
	end
end

-- A little wicker punnet of strawberries with green caps.
function builders.Strawberries(b)
	block(b, "Punnet", Vector3.new(1.4, 0.45, 1.1), CFrame.new(0, 0.225, 0), WICKER, Enum.Material.Fabric)
	-- Split willow strips tuck under the rim and the lower binding.
	for _, side in {-1,1} do
		for i=-2,2 do
			block(b, "Willow", Vector3.new(0.16,0.36,0.04), CFrame.new(i*0.27,0.22,side*0.555), Palette.Oak, Enum.Material.Wood)
		end
		for _, y in {0.07,0.415} do
			block(b, "Binding", Vector3.new(1.46,0.08,0.06), CFrame.new(0,y,side*0.565), Palette.Honey, Enum.Material.Wood)
			block(b, "Binding", Vector3.new(0.06,0.08,1.07), CFrame.new(side*0.70,y,0), Palette.Honey, Enum.Material.Wood)
		end
	end
	local red = Color3.fromRGB(214, 52, 62)
	local leaf = Color3.fromRGB(92, 150, 72)
	local spots = { Vector3.new(-0.4, 0, -0.25), Vector3.new(0, 0, -0.3), Vector3.new(0.4, 0, -0.2), Vector3.new(-0.3, 0, 0.25), Vector3.new(0.15, 0, 0.2), Vector3.new(-0.05, 0.22, -0.02) }
	for i, p in spots do
		local at = CFrame.new(p.X, 0.62 + p.Y, p.Z) * CFrame.Angles(math.rad(-15 + i * 6), math.rad(i * 40), 0)
		ball(b, "Berry", Vector3.new(0.36, 0.44, 0.36), at, red)
		for j=0,1 do
			local cap = at * CFrame.new(0,0.204,0) * CFrame.Angles(0,j*math.pi/2,0)
			ball(b, "Cap", Vector3.new(0.32,0.08,0.13), cap, leaf, Enum.Material.Fabric)
		end
	end
end

-- A bowl of glossy dark red adzuki beans.
function builders.RedBeans(b)
	bowl(b)
	heap(b, "Bean", Vector3.new(0.2, 0.14, 0.14), { Color3.fromRGB(128, 30, 40), Color3.fromRGB(150, 44, 52), Color3.fromRGB(110, 26, 36) }, 22)
end

-- A cocoa pod split open, with roasted beans spilling beside it.
function builders.Cocoa(b)
	local pod = Color3.fromRGB(196, 120, 52)
	local inside = Color3.fromRGB(240, 226, 200)
	ball(b, "PodHalf", Vector3.new(1.5, 0.6, 0.75), CFrame.new(-0.15, 0.3, 0) * CFrame.Angles(0, math.rad(20), 0), pod)
	ball(b, "PodFlesh", Vector3.new(1.2, 0.2, 0.55), CFrame.new(-0.15, 0.55, 0) * CFrame.Angles(0, math.rad(20), 0), inside)
	for i = 0, 4 do
		ball(b, "Bean", Vector3.new(0.26, 0.16, 0.18), CFrame.new(0.45 + (i % 2) * 0.22, 0.09, -0.3 + i * 0.16) * CFrame.Angles(0, i, 0), Color3.fromRGB(92, 52, 34))
	end
end

-- A bowl of pistachios, a few cracked open to show the green.
function builders.Pistachios(b)
	bowl(b)
	heap(b, "Shell", Vector3.new(0.24, 0.18, 0.18), { Color3.fromRGB(222, 200, 160), Color3.fromRGB(206, 182, 140) }, 16)
	heap(b, "Kernel", Vector3.new(0.16, 0.12, 0.12), { Color3.fromRGB(140, 178, 78) }, 6)
end

-- A tea tin of bright matcha with a bamboo whisk leaning on it.
function builders.Matcha(b)
	cyl(b, "Tin", 1, 0.95, CFrame.new(-0.15, 0.5, 0), Color3.fromRGB(70, 104, 76), Enum.Material.Metal)
	cyl(b, "TinBand", 0.3, 0.98, CFrame.new(-0.15, 0.5, 0), Palette.Starlight, Enum.Material.SmoothPlastic)
	ball(b, "Powder", Vector3.new(0.85, 0.3, 0.85), CFrame.new(-0.15, 1.02, 0), Color3.fromRGB(132, 176, 76), Enum.Material.Sand)
	cyl(b, "Whisk", 0.55, 0.42, CFrame.new(0.55, 0.28, 0.1), Color3.fromRGB(226, 206, 150), Enum.Material.Wood)
	cyl(b, "WhiskHandle", 0.55, 0.18, CFrame.new(0.55, 0.82, 0.1), Color3.fromRGB(206, 182, 124), Enum.Material.Wood)
end

IngredientModels.Ids = { "Flour", "RiceFlour", "Butter", "Eggs", "Milk", "Sugar", "Honey" }

IngredientModels.PreviewFolderName = "IngredientPreviews"

function IngredientModels.build(id: string, parent: Instance, at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = id
	local builder = builders[id]
	if builder then
		builder({ model = model, at = at })
	end
	model.WorldPivot = at
	model.Parent = parent
	return model
end

-- One small model of every ingredient (pantry and garden) in ReplicatedStorage, so
-- the client can show them as 3D pictures in its menus (the mixing pot's recipe screen).
function IngredientModels.publishPreviews()
	local folder = Instance.new("Folder")
	folder.Name = IngredientModels.PreviewFolderName
	for id in builders do
		IngredientModels.build(id, folder, CFrame.identity)
	end
	folder.Parent = ReplicatedStorage
end

return IngredientModels
