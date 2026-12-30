--!strict
-- Fairy-tale customers built from simple parts, in the game's own chunky storybook
-- style (public-domain story archetypes, original designs). Each model has an anchored
-- "Root" part; every other part is welded to it, so moving the Root moves the whole
-- character. The Root's CFrame sits 2.5 studs above the ground.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local Characters = {}

Characters.RootHeight = 2.5

local SKIN = Color3.fromRGB(246, 214, 186)
local INK = Color3.fromRGB(50, 40, 40)

type Kit = { model: Model, root: BasePart }

local function attach(kit: Kit, p: BasePart)
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if p.Material == Enum.Material.Plastic then
		p.Material = Enum.Material.SmoothPlastic
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = kit.root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = kit.model
end

-- Offsets are from the character's feet (y = 0 at the ground), facing -Z.
local function box(kit: Kit, name: string, size: Vector3, offset: Vector3, color: Color3, rotation: CFrame?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = kit.root.CFrame * CFrame.new(offset - Vector3.new(0, Characters.RootHeight, 0)) * (rotation or CFrame.identity)
	p.Color = color
	attach(kit, p)
	return p
end

local function blob(kit: Kit, name: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material?): Part
	local p = box(kit, name, size, offset, color)
	p.Material = material or Enum.Material.SmoothPlastic
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function rod(kit: Kit, name: string, length: number, diameter: number, offset: Vector3, color: Color3, rotation: CFrame?): Part
	-- A cylinder standing upright unless rotated.
	local p = box(kit, name, Vector3.new(length, diameter, diameter), offset, color, (rotation or CFrame.identity) * CFrame.Angles(0, 0, math.rad(90)))
	p.Shape = Enum.PartType.Cylinder
	return p
end

type Look = {
	skin: Color3?,
	shirt: Color3,
	legs: Color3,
	shoes: Color3?,
	skirt: Color3?, -- a long skirt or robe instead of legs
	hair: Color3?,
}

-- The shared body: legs (or a skirt), torso, arms, a round head with a friendly face.
local function body(kit: Kit, look: Look)
	local skin = look.skin or SKIN
	if look.skirt then
		blob(kit, "Skirt", Vector3.new(2.6, 2.6, 2.4), Vector3.new(0, 1.2, 0), look.skirt, Enum.Material.Fabric)
	else
		for _, x in { -0.45, 0.45 } do
			box(kit, "Leg", Vector3.new(0.8, 1.9, 0.8), Vector3.new(x, 0.95, 0), look.legs)
			box(kit, "Shoe", Vector3.new(0.85, 0.4, 1), Vector3.new(x, 0.2, -0.1), look.shoes or Palette.Walnut)
		end
	end
	box(kit, "Torso", Vector3.new(1.9, 1.9, 1.05), Vector3.new(0, 2.85, 0), look.shirt)
	for _, x in { -1.3, 1.3 } do
		box(kit, "Arm", Vector3.new(0.65, 1.8, 0.65), Vector3.new(x, 2.85, 0), look.shirt)
		blob(kit, "Hand", Vector3.new(0.6, 0.6, 0.6), Vector3.new(x, 1.85, 0), skin)
	end
	blob(kit, "Head", Vector3.new(1.6, 1.55, 1.5), Vector3.new(0, 4.55, 0), skin)
	for _, x in { -0.3, 0.3 } do
		blob(kit, "Eye", Vector3.new(0.22, 0.3, 0.1), Vector3.new(x, 4.67, -0.72), INK)
		-- A little white sparkle in each eye makes them look bright and happy.
		blob(kit, "EyeShine", Vector3.new(0.07, 0.07, 0.04), Vector3.new(x + 0.04, 4.73, -0.77), Palette.Frosting)
		blob(kit, "Cheek", Vector3.new(0.34, 0.2, 0.08), Vector3.new(x * 1.6, 4.36, -0.66), Palette.Rose)
	end
	-- A big curved smile: little dots along a U, following the round face.
	for i = -3, 3 do
		local t = i / 3
		blob(kit, "Smile", Vector3.new(0.09, 0.09, 0.06), Vector3.new(t * 0.24, 4.2 + 0.1 * t * t, -0.75 + 0.04 * t * t), INK)
	end
	blob(kit, "Tongue", Vector3.new(0.14, 0.07, 0.04), Vector3.new(0, 4.22, -0.75), Palette.RoseDeep)
	if look.hair then
		blob(kit, "Hair", Vector3.new(1.7, 0.9, 1.6), Vector3.new(0, 5.15, 0.05), look.hair)
	end
end

local function hat(kit: Kit, brim: number, height: number, color: Color3, y: number)
	rod(kit, "HatBrim", 0.15, brim, Vector3.new(0, y, 0), color)
	rod(kit, "HatCrown", height, 1.2, Vector3.new(0, y + height / 2, 0), color)
end

local looks: { [string]: (Kit) -> () } = {}

function looks.RedHood(kit)
	local red = Color3.fromRGB(200, 48, 52)
	body(kit, { shirt = Palette.Frosting, legs = SKIN, skirt = red, hair = Color3.fromRGB(110, 70, 40) })
	blob(kit, "Hood", Vector3.new(1.95, 1.95, 1.9), Vector3.new(0, 4.75, 0.2), red, Enum.Material.Fabric)
	box(kit, "Cape", Vector3.new(2.2, 2.8, 0.2), Vector3.new(0, 3, 0.65), red).Material = Enum.Material.Fabric
	-- A basket on her arm with a gingham cloth.
	rod(kit, "Basket", 0.8, 1.2, Vector3.new(1.7, 1.9, -0.4), Palette.Thatch)
	box(kit, "BasketCloth", Vector3.new(1, 0.15, 1), Vector3.new(1.7, 2.35, -0.4), Palette.Gingham)
end

function looks.Woodcutter(kit)
	local plaid = Color3.fromRGB(70, 110, 80)
	body(kit, { shirt = plaid, legs = Color3.fromRGB(80, 70, 60), shoes = Palette.LogDark, hair = Color3.fromRGB(120, 80, 50) })
	for _, y in { 2.4, 3.2 } do
		box(kit, "PlaidStripe", Vector3.new(1.95, 0.15, 1.1), Vector3.new(0, y, 0), Palette.Berry)
	end
	blob(kit, "Beard", Vector3.new(1.3, 0.9, 0.7), Vector3.new(0, 4.05, -0.55), Color3.fromRGB(120, 80, 50))
	-- A bundle of firewood on his back.
	for i = -1, 1 do
		rod(kit, "Firewood", 2.2, 0.45, Vector3.new(i * 0.5, 3, 0.85), Palette.Walnut, CFrame.Angles(0, 0, math.rad(90)))
	end
end

function looks.Gingerbread(kit)
	local ginger = Palette.GoldenCrust
	body(kit, { skin = ginger, shirt = ginger, legs = ginger, shoes = ginger })
	for _, x in { -1.3, 1.3 } do
		box(kit, "Icing", Vector3.new(0.7, 0.12, 0.7), Vector3.new(x, 2.2, 0), Palette.Frosting)
	end
	for _, x in { -0.45, 0.45 } do
		box(kit, "Icing", Vector3.new(0.85, 0.12, 0.85), Vector3.new(x, 0.8, 0), Palette.Frosting)
	end
	for i, color in { Palette.Berry, Palette.Mint, Palette.PinkIcing } do
		blob(kit, "Button", Vector3.new(0.3, 0.3, 0.15), Vector3.new(0, 3.5 - i * 0.45, -0.55), color)
	end
end

function looks.Bear(kit)
	local fur = Color3.fromRGB(150, 100, 64)
	body(kit, { skin = fur, shirt = Color3.fromRGB(110, 140, 190), legs = fur, shoes = fur })
	for _, x in { -0.6, 0.6 } do
		blob(kit, "Ear", Vector3.new(0.55, 0.55, 0.3), Vector3.new(x, 5.25, 0), fur)
	end
	blob(kit, "Snout", Vector3.new(0.7, 0.5, 0.4), Vector3.new(0, 4.3, -0.7), Color3.fromRGB(214, 176, 130))
	blob(kit, "Nose", Vector3.new(0.25, 0.18, 0.12), Vector3.new(0, 4.45, -0.9), INK)
end

-- Pip wears a linen apron with a little honey-coloured bee pin.
function looks.Pip(kit)
	looks.Bear(kit)
	local apron = box(kit, "Apron", Vector3.new(1.38, 1.62, 0.08), Vector3.new(0, 2.74, -0.56), Palette.Cream)
	apron.Material = Enum.Material.Fabric
	for _, side in {-1, 1} do
		box(kit, "Strap", Vector3.new(0.15, 0.44, 0.07), Vector3.new(side * 0.52, 3.6, -0.56), Palette.Cream).Material = Enum.Material.Fabric
		blob(kit, "BeeWing", Vector3.new(0.19, 0.23, 0.08), Vector3.new(side * 0.1, 3.29, -0.63), Palette.Moonglow)
	end
	blob(kit, "Bee", Vector3.new(0.42, 0.27, 0.14), Vector3.new(0, 3.14, -0.67), Palette.HoneyGlaze)
	blob(kit, "Stripe", Vector3.new(0.09, 0.27, 0.15), Vector3.new(0, 3.14, -0.67), Palette.Chocolate)
	box(kit, "Pocket", Vector3.new(0.8, 0.42, 0.06), Vector3.new(0, 2.43, -0.63), Palette.Sage).Material = Enum.Material.Fabric
	box(kit, "Fold", Vector3.new(0.82, 0.095, 0.034), Vector3.new(0, 2.59, -0.67), Palette.SageDark).Material = Enum.Material.Fabric
	for _, side in {-1, 1} do
		blob(kit, "Rivet", Vector3.new(0.065, 0.065, 0.034), Vector3.new(side * 0.34, 2.59, -0.691), Palette.Gilt, Enum.Material.Metal)
	end
	for i = -2, 2 do
		box(kit, "Stitch", Vector3.new(0.085, 0.023, 0.022), Vector3.new(i * 0.14, 2.27, -0.664), Palette.Cream).Material = Enum.Material.Fabric
	end
end

function looks.FrogPrince(kit)
	local green = Color3.fromRGB(120, 180, 90)
	body(kit, { skin = green, shirt = Color3.fromRGB(120, 60, 140), legs = green, shoes = green })
	for _, x in { -0.45, 0.45 } do
		blob(kit, "EyeBulge", Vector3.new(0.6, 0.6, 0.6), Vector3.new(x, 5.2, -0.3), Palette.Frosting)
		blob(kit, "Pupil", Vector3.new(0.25, 0.25, 0.1), Vector3.new(x, 5.2, -0.6), INK)
	end
	rod(kit, "Crown", 0.5, 0.9, Vector3.new(0, 5.55, 0.15), Palette.Gilt)
	for i = 0, 4 do
		local angle = i * math.pi * 2 / 5
		box(kit, "CrownPoint", Vector3.new(0.15, 0.35, 0.15), Vector3.new(math.cos(angle) * 0.4, 5.95, 0.15 + math.sin(angle) * 0.4), Palette.Gilt)
	end
	box(kit, "Cape", Vector3.new(2.2, 2.6, 0.2), Vector3.new(0, 2.9, 0.65), Palette.Berry).Material = Enum.Material.Fabric
end

function looks.Godmother(kit)
	body(kit, { shirt = Palette.Lavender, legs = Palette.Lavender, skirt = Palette.Lavender, hair = Palette.Frosting })
	blob(kit, "HairBun", Vector3.new(0.8, 0.8, 0.8), Vector3.new(0, 5.55, 0.3), Palette.Frosting)
	box(kit, "Shawl", Vector3.new(2.1, 0.5, 1.2), Vector3.new(0, 3.6, 0), Palette.PinkIcing).Material = Enum.Material.Fabric
	rod(kit, "Wand", 1.6, 0.12, Vector3.new(1.4, 2.4, -0.6), Palette.Frosting, CFrame.Angles(math.rad(-30), 0, 0))
	local star = blob(kit, "WandStar", Vector3.new(0.45, 0.45, 0.2), Vector3.new(1.4, 3.15, -1.05), Palette.Starlight, Enum.Material.Neon)
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(Palette.Starlight)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(0.6, 1.2)
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Rate = 6
	sparkle.Parent = star
end

function looks.PussInBoots(kit)
	local orange = Color3.fromRGB(230, 150, 80)
	body(kit, { skin = orange, shirt = Palette.Butter, legs = orange, shoes = Palette.LogDark })
	for _, x in { -0.45, 0.45 } do
		box(kit, "Boot", Vector3.new(0.95, 1.2, 1.05), Vector3.new(x, 0.6, -0.05), Palette.LogDark)
	end
	for _, x in { -0.5, 0.5 } do
		local ear = Instance.new("WedgePart")
		ear.Name = "Ear"
		ear.Size = Vector3.new(0.2, 0.55, 0.5)
		ear.CFrame = kit.root.CFrame * CFrame.new(x, 5.35 - Characters.RootHeight, 0)
		ear.Color = orange
		attach(kit, ear)
	end
	for _, side in { -1, 1 } do
		box(kit, "Whisker", Vector3.new(0.7, 0.04, 0.04), Vector3.new(side * 0.65, 4.35, -0.72), INK)
	end
	hat(kit, 2.4, 0.6, Palette.Walnut, 5.3)
	box(kit, "Feather", Vector3.new(0.15, 1.2, 0.35), Vector3.new(0.7, 6, 0.2), Palette.Rose, CFrame.Angles(0, 0, math.rad(-25)))
	box(kit, "Cape", Vector3.new(2.2, 2.4, 0.2), Vector3.new(0, 2.9, 0.65), Palette.Berry).Material = Enum.Material.Fabric
end

function looks.Goldilocks(kit)
	local gold = Color3.fromRGB(240, 200, 90)
	body(kit, { shirt = Color3.fromRGB(130, 170, 220), legs = SKIN, skirt = Color3.fromRGB(130, 170, 220), hair = gold })
	blob(kit, "HairBack", Vector3.new(1.8, 1.9, 0.9), Vector3.new(0, 4.4, 0.45), gold)
	for _, x in { -0.9, 0.9 } do
		blob(kit, "Curl", Vector3.new(0.6, 1.2, 0.6), Vector3.new(x, 3.95, 0.1), gold)
	end
	blob(kit, "Bow", Vector3.new(0.8, 0.4, 0.3), Vector3.new(0, 5.4, 0.3), Palette.RoseDeep)
end

-- Builds a character standing at `ground` (feet on the ground, facing its LookVector).
-- Shop workers ------------------------------------------------------------------------
-- Original woodland shop folk (Config/Workers), each in a cute apron.

-- A bib apron over the torso and down the legs, with ties and a heart pocket.
local function apron(kit: Kit, color: Color3, trim: Color3, overSkirt: boolean?)
	-- Over a long skirt the apron hangs further forward so it isn't hidden.
	local z = if overSkirt then -1.01 else -0.58
	local pitch = if overSkirt then math.rad(26) else 0
	local tilt = CFrame.Angles(pitch, 0, 0)
	-- Sew the trim onto the same sloping panel as the skirt.
	local function onApron(x: number, y: number, depth: number): Vector3
		return Vector3.new(x, 2.05 + y * math.cos(pitch) + depth * math.sin(pitch),
			z + y * math.sin(pitch) - depth * math.cos(pitch))
	end
	box(kit, "ApronBib", Vector3.new(1.2, 0.8, 0.08), Vector3.new(0, 3.35, -0.56), color).Material = Enum.Material.Fabric
	box(kit, "ApronSkirt", Vector3.new(1.75, 1.9, 0.08), Vector3.new(0, 2.05, z), color, tilt).Material = Enum.Material.Fabric
	box(kit, "ApronHem", Vector3.new(1.8, 0.14, 0.1), onApron(0, -0.93, 0.02), trim, tilt)
	box(kit, "ApronTie", Vector3.new(2, 0.14, if overSkirt then 1.18 else 1.12), Vector3.new(0, 2.95, 0), trim)
	for _, x in { -0.45, 0.45 } do
		box(kit, "ApronStrap", Vector3.new(0.14, 1.2, 0.08), Vector3.new(x, 3.9, -0.3), trim, CFrame.Angles(math.rad(-25), 0, 0))
	end
	blob(kit, "ApronBow", Vector3.new(0.7, 0.4, 0.2), Vector3.new(0, 2.95, 0.6), trim)
	-- A little heart-shaped pocket: two round tops and a point.
	for _, x in { -0.1, 0.1 } do
		blob(kit, "HeartPocket", Vector3.new(0.24, 0.22, 0.06), onApron(x, 0.25, 0.06), trim)
	end
	box(kit, "HeartPocketTip", Vector3.new(0.22, 0.22, 0.06), onApron(0, 0.12, 0.06), trim, tilt * CFrame.Angles(0, 0, math.rad(45)))
end

local function chefHat(kit: Kit)
	rod(kit, "HatBand", 0.4, 1.5, Vector3.new(0, 5.35, 0), Palette.Frosting)
	blob(kit, "HatPuff", Vector3.new(1.8, 1.1, 1.8), Vector3.new(0, 5.95, 0), Palette.Frosting)
end

function looks.Apprentice(kit)
	body(kit, { shirt = Palette.Mint, legs = Palette.Walnut, hair = Color3.fromRGB(150, 96, 60) })
	apron(kit, Palette.Gingham, Palette.Rose)
	chefHat(kit)
	-- A turned wooden grip and two crossed loops of brass wire.
	rod(kit, "Whisk", 0.84, 0.17, Vector3.new(1.3, 1.7, -0.22), Palette.Oak).Material = Enum.Material.Wood
	rod(kit, "WhiskCollar", 0.14, 0.21, Vector3.new(1.3, 1.31, -0.22), Palette.Gilt).Material = Enum.Material.Metal
	for i = 0, 3 do
		local yaw = i * math.pi / 2
		local radius, height = 0, 1.27
		local function wire(r: number, y: number)
			local mid = (radius + r) / 2
			local center = Vector3.new(1.3 + mid * math.cos(yaw), (height + y) / 2, -0.22 - mid * math.sin(yaw))
			local dx, dy = r - radius, height - y
			local turn = CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, math.atan2(dx, dy))
			rod(kit, "WhiskWire", math.sqrt(dx * dx + dy * dy) + 0.025, 0.05, center, Palette.Gilt, turn).Material = Enum.Material.Metal
			radius, height = r, y
		end
		wire(0.23, 0.77)
		wire(0.17, 0.52)
		wire(0, 0.43)
	end
end

function looks.OvenKeeper(kit)
	local ginger = Color3.fromRGB(200, 96, 52)
	body(kit, { shirt = Palette.Cream, legs = Palette.LogDark, hair = ginger })
	apron(kit, Palette.Ember, Palette.Walnut)
	box(kit, "Bandana", Vector3.new(1.7, 0.3, 1.6), Vector3.new(0, 5.15, 0), Palette.Berry)
	-- Big quilted oven mitts.
	for _, x in { -1.3, 1.3 } do
		blob(kit, "OvenMitt", Vector3.new(0.85, 0.95, 0.8), Vector3.new(x, 1.85, 0), Palette.Rose, Enum.Material.Fabric)
	end
end

function looks.Shopkeeper(kit)
	local blonde = Color3.fromRGB(236, 200, 120)
	body(kit, { shirt = Palette.Lavender, legs = SKIN, skirt = Palette.Lavender, hair = blonde })
	apron(kit, Palette.Frosting, Palette.PinkIcing, true)
	blob(kit, "HairBun", Vector3.new(0.8, 0.8, 0.8), Vector3.new(0, 5.6, 0.2), blonde)
	blob(kit, "HairRibbon", Vector3.new(0.6, 0.3, 0.3), Vector3.new(0, 5.35, 0.55), Palette.Rose)
end

function looks.Cashier(kit)
	body(kit, { shirt = Palette.Butter, legs = Palette.Walnut, hair = Color3.fromRGB(90, 64, 50) })
	apron(kit, Palette.Cream, Palette.Sage)
	box(kit, "Bowtie", Vector3.new(0.55, 0.25, 0.1), Vector3.new(0, 3.8, -0.6), Palette.Berry)
	-- Round spectacles.
	for _, x in { -0.3, 0.3 } do
		rod(kit, "Spectacle", 0.04, 0.38, Vector3.new(x, 4.67, -0.78), Palette.Gilt, CFrame.Angles(math.rad(90), 0, 0))
	end
end

function looks.Gardener(kit)
	body(kit, { shirt = Palette.Butter, legs = Color3.fromRGB(110, 130, 170), hair = Color3.fromRGB(70, 50, 40) })
	apron(kit, Palette.Sage, Palette.SageDark)
	rod(kit, "StrawBrim", 0.12, 2.6, Vector3.new(0, 5.25, 0), Palette.Thatch)
	rod(kit, "StrawCrown", 0.6, 1.4, Vector3.new(0, 5.6, 0), Palette.Thatch)
	blob(kit, "HatFlower", Vector3.new(0.35, 0.35, 0.35), Vector3.new(0.6, 5.5, -0.4), Palette.Rose)
	-- A little watering can.
	rod(kit, "WateringCan", 0.8, 0.8, Vector3.new(1.4, 1.5, -0.5), Palette.Sage)
	box(kit, "Spout", Vector3.new(0.12, 0.12, 0.8), Vector3.new(1.4, 1.7, -1.1), Palette.Sage, CFrame.Angles(math.rad(-30), 0, 0))
end

function looks.Crier(kit)
	local blue = Color3.fromRGB(96, 120, 186)
	body(kit, { shirt = blue, legs = Palette.Cream, hair = Color3.fromRGB(160, 110, 70) })
	apron(kit, Palette.Butter, blue)
	box(kit, "HatBrim", Vector3.new(1.9, 0.15, 1.9), Vector3.new(0, 5.25, 0), Palette.NightInk)
	box(kit, "HatTop", Vector3.new(1.2, 0.6, 1.2), Vector3.new(0, 5.6, 0), Palette.NightInk)
	blob(kit, "HatFeather", Vector3.new(0.25, 1, 0.25), Vector3.new(0.6, 5.9, 0.2), Palette.Rose)
	-- A brass hand bell.
	blob(kit, "Bell", Vector3.new(0.6, 0.7, 0.6), Vector3.new(1.3, 1.3, -0.3), Palette.Gilt, Enum.Material.Metal)
end

function Characters.build(id: string, ground: CFrame): Model
	local model = Instance.new("Model")
	model.Name = id
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = true -- so the ProximityPrompt can be clicked
	root.CFrame = ground * CFrame.new(0, Characters.RootHeight, 0)
	root.Parent = model
	model.PrimaryPart = root
	local kit: Kit = { model = model, root = root }
	local look = looks[id] or looks.Woodcutter
	look(kit)
	return model
end

return Characters
