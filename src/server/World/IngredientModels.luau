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
	-- The handle arching over.
	for i = 0, 8 do
		local a = math.rad(i * 22.5)
		local p = Vector3.new(math.cos(a) * 0.72, 0.65 + math.sin(a) * 0.9, 0)
		block(b, "Handle", Vector3.new(0.12, 0.12, 0.3), CFrame.new(p) * CFrame.Angles(0, 0, a), Color3.fromRGB(150, 104, 56), Enum.Material.Wood)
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

IngredientModels.Ids = { "Flour", "RiceFlour", "Butter", "Eggs", "Milk", "Sugar", "Honey" }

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

return IngredientModels
