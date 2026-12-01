--!strict
-- Little 3D models of every treat, in a smooth, matte, slightly chunky Roblox style:
-- rounded discs, soft domes, crisp icing, sprinkles and chips. Real-looking bakes first,
-- with one small fairy-tale touch each (a star, a dewdrop, a toadstool cap).
--
-- TreatModels.build(recipeId, parent, cframe, scale) returns a Model whose base sits at
-- `cframe` (bottom centre). At scale 1 a treat is about 2 studs across.
-- Nothing collides, so treats can sit anywhere without getting in the way.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local TreatModels = {}

type Ctx = { model: Model, at: CFrame, s: number }

local MATTE = Enum.Material.SmoothPlastic

local function finish(p: BasePart): BasePart
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Material = MATTE
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- A flat disc (upright cylinder) whose bottom is at height y.
local function disc(c: Ctx, name: string, x: number, y: number, z: number, height: number, diameter: number, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, diameter, diameter) * c.s
	p.CFrame = c.at * CFrame.new(x * c.s, (y + height / 2) * c.s, z * c.s) * CFrame.Angles(0, 0, math.rad(90))
	p.Color = color
	finish(p)
	p.Parent = c.model
	return p
end

-- A squashable sphere centred at (x, y, z).
local function blob(c: Ctx, name: string, x: number, y: number, z: number, size: Vector3, color: Color3, rotation: CFrame?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size * c.s
	p.CFrame = c.at * CFrame.new(x * c.s, y * c.s, z * c.s) * (rotation or CFrame.identity)
	p.Color = color
	finish(p)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	p.Parent = c.model
	return p
end

-- A small stick lying along its local X axis (sprinkle, scoring line, drip).
local function stick(c: Ctx, name: string, x: number, y: number, z: number, length: number, thickness: number, color: Color3, rotation: CFrame?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(length, thickness, thickness) * c.s
	p.CFrame = c.at * CFrame.new(x * c.s, y * c.s, z * c.s) * (rotation or CFrame.identity)
	p.Color = color
	finish(p)
	p.Parent = c.model
	return p
end

-- A soft-edged disc: a cylinder with a squashed dome on top, so the top edge looks
-- rounded instead of sharp (the "bevel" from the inspiration photo).
local function puck(c: Ctx, name: string, x: number, y: number, z: number, height: number, diameter: number, color: Color3, domeHeight: number?): BasePart
	local body = disc(c, name, x, y, z, height * 0.6, diameter, color)
	blob(c, name .. "Top", x, y + height * 0.6, z, Vector3.new(diameter * 0.985, (domeHeight or height * 0.8), diameter * 0.985), color)
	return body
end

local SPRINKLES = { Palette.PinkIcing, Palette.Lavender, Palette.Frosting, Palette.Starlight, Palette.Mint, Palette.Rose }

local function sprinkles(c: Ctx, y: number, radius: number, count: number)
	for i = 1, count do
		local angle = i * 2.399 -- golden angle spreads them evenly
		local r = radius * math.sqrt(i / count)
		stick(c, "Sprinkle", math.cos(angle) * r, y, math.sin(angle) * r, 0.32, 0.09, SPRINKLES[(i % #SPRINKLES) + 1], CFrame.Angles(0, angle * 1.7, 0))
	end
end

local function star(c: Ctx, x: number, y: number, z: number, size: number)
	local centre = blob(c, "Star", x, y, z, Vector3.new(size * 0.5, size * 0.5, size * 0.25), Palette.Starlight)
	centre.Material = Enum.Material.Neon
	for i = 0, 4 do
		local angle = math.rad(90 + i * 72)
		local point = stick(c, "StarPoint", x + math.cos(angle) * size * 0.32, y + math.sin(angle) * size * 0.32, z, size * 0.42, size * 0.16, Palette.Starlight, CFrame.Angles(0, 0, angle))
		point.Material = Enum.Material.Neon
	end
end

-- Treats ----------------------------------------------------------------------------

local builders: { [string]: (Ctx) -> () } = {}

-- A plump, golden bloomer loaf with three slashes and a dusting of moon-white flour.
function builders.MoonflourLoaf(c)
	blob(c, "LoafBase", 0, 0.42, 0, Vector3.new(2.2, 0.9, 1.35), Palette.GoldenCrust)
	blob(c, "Loaf", 0, 0.62, 0, Vector3.new(2.1, 1.05, 1.25), Palette.GoldenCrust)
	for i = -1, 1 do
		stick(c, "Score", i * 0.55, 1.1 - math.abs(i) * 0.05, 0, 0.75, 0.1, Palette.CrustDark, CFrame.Angles(0, math.rad(60), 0))
		blob(c, "Flour", i * 0.55 + 0.12, 1.14 - math.abs(i) * 0.05, 0.12, Vector3.new(0.3, 0.06, 0.3), Palette.Frosting)
	end
	blob(c, "Flour", -0.2, 1.15, -0.25, Vector3.new(0.4, 0.06, 0.35), Palette.Frosting)
end

-- A golden tart shell, pink custard, glossy starberries and a tiny gold star.
function builders.StarberryTartlet(c)
	puck(c, "TartShell", 0, 0, 0, 0.55, 1.9, Palette.Dough, 0.25)
	disc(c, "TartRim", 0, 0.4, 0, 0.12, 1.9, Palette.GoldenCrust)
	disc(c, "Custard", 0, 0.45, 0, 0.1, 1.55, Palette.PinkIcing)
	for i = 1, 6 do
		local angle = i * math.pi / 3
		blob(c, "Starberry", math.cos(angle) * 0.5, 0.68, math.sin(angle) * 0.5, Vector3.new(0.38, 0.42, 0.38), Palette.Berry)
		blob(c, "BerryLeaf", math.cos(angle) * 0.5, 0.88, math.sin(angle) * 0.5, Vector3.new(0.2, 0.06, 0.2), Palette.Leaf)
	end
	star(c, 0, 0.85, 0, 0.45)
end

-- Three soft honey buns glazed in amber, each with a clear dewdrop on top.
function builders.DewdropBuns(c)
	for i = 0, 2 do
		local angle = i * math.pi * 2 / 3
		local x, z = math.cos(angle) * 0.5, math.sin(angle) * 0.5
		blob(c, "Bun", x, 0.38, z, Vector3.new(1, 0.78, 1), Palette.GoldenCrust)
		local glaze = blob(c, "HoneyGlaze", x, 0.55, z, Vector3.new(0.86, 0.5, 0.86), Palette.HoneyGlaze)
		glaze.Reflectance = 0.08
		local drop = blob(c, "Dewdrop", x, 0.86, z, Vector3.new(0.22, 0.26, 0.22), Color3.fromRGB(190, 230, 255))
		drop.Material = Enum.Material.Glass
		drop.Transparency = 0.25
	end
end

-- Pastel macarons: smooth domed shells, a ruffled "foot" and a thick cream filling.
local function macaron(c: Ctx, x: number, y: number, z: number, color: Color3, rotation: CFrame?)
	local base = c.at * CFrame.new(x * c.s, y * c.s, z * c.s) * (rotation or CFrame.identity)
	local inner: Ctx = { model = c.model, at = base, s = c.s }
	puck(inner, "ShellBottom", 0, 0, 0, 0.2, 1.05, color, 0.06)
	disc(inner, "Foot", 0, 0.16, 0, 0.07, 1.1, color:Lerp(Palette.Frosting, 0.25))
	disc(inner, "Filling", 0, 0.22, 0, 0.14, 0.98, Palette.Frosting)
	disc(inner, "Foot", 0, 0.36, 0, 0.07, 1.1, color:Lerp(Palette.Frosting, 0.25))
	puck(inner, "ShellTop", 0, 0.42, 0, 0.18, 1.05, color, 0.24)
end

function builders.RosebriarMacarons(c)
	macaron(c, -0.45, 0, 0.1, Palette.PinkIcing)
	macaron(c, -0.45, 0.66, 0.1, Palette.Lavender)
	macaron(c, 0.62, 0.32, -0.05, Palette.Mint, CFrame.Angles(0, 0, math.rad(-62)))
	blob(c, "RosePetal", 0.3, 0.06, 0.55, Vector3.new(0.35, 0.05, 0.25), Palette.RoseDeep, CFrame.Angles(0, 0.6, 0))
end

-- A buttery tart topped with a red toadstool cap of strawberry glaze and cream spots.
function builders.ToadstoolTart(c)
	puck(c, "TartShell", 0, 0, 0, 0.5, 1.9, Palette.Dough, 0.22)
	disc(c, "Cream", 0, 0.42, 0, 0.1, 1.6, Palette.Frosting)
	blob(c, "Stem", 0, 0.7, 0, Vector3.new(0.55, 0.6, 0.55), Palette.Frosting)
	blob(c, "Cap", 0, 0.98, 0, Vector3.new(1.35, 0.75, 1.35), Palette.Toadstool)
	for i = 1, 5 do
		local angle = i * 1.26
		blob(c, "Spot", math.cos(angle) * 0.38, 1.22, math.sin(angle) * 0.38, Vector3.new(0.2, 0.08, 0.2), Palette.Frosting)
	end
	blob(c, "Spot", 0, 1.34, 0, Vector3.new(0.22, 0.08, 0.22), Palette.Frosting)
end

-- Piped meringue kisses, minty white, with a pale green drizzle.
local function kiss(c: Ctx, x: number, z: number, scale: number)
	blob(c, "Meringue", x, 0.2 * scale, z, Vector3.new(0.9, 0.42, 0.9) * scale, Palette.Frosting)
	blob(c, "Meringue", x, 0.45 * scale, z, Vector3.new(0.65, 0.4, 0.65) * scale, Palette.Frosting)
	blob(c, "Meringue", x, 0.66 * scale, z, Vector3.new(0.4, 0.36, 0.4) * scale, Palette.Frosting)
	blob(c, "Tip", x, 0.84 * scale, z, Vector3.new(0.16, 0.24, 0.16) * scale, Palette.Frosting)
	stick(c, "Drizzle", x, 0.5 * scale, z, 0.66 * scale, 0.06, Palette.Mint, CFrame.Angles(0, 0.8, 0.3))
end

function builders.FrostmintMeringue(c)
	kiss(c, -0.45, 0.3, 1)
	kiss(c, 0.5, 0.25, 0.9)
	kiss(c, 0, -0.45, 1.1)
end

-- Two sponge layers with buttercream, drips of honey icing and a golden apple on top.
function builders.GoldenAppleCake(c)
	disc(c, "Sponge", 0, 0, 0, 0.5, 1.9, Palette.Dough)
	disc(c, "CreamLayer", 0, 0.5, 0, 0.12, 1.92, Palette.Frosting)
	disc(c, "Sponge", 0, 0.62, 0, 0.45, 1.9, Palette.Dough)
	puck(c, "Icing", 0, 1.05, 0, 0.18, 1.94, Palette.Frosting, 0.12)
	for i = 1, 10 do
		local angle = i * math.pi / 5
		local length = 0.25 + (i % 3) * 0.12
		stick(c, "Drip", math.cos(angle) * 0.96, 1.1 - length / 2, math.sin(angle) * 0.96, length, 0.14, Palette.HoneyGlaze, CFrame.Angles(0, -angle, math.rad(90)))
	end
	local apple = blob(c, "GoldenApple", 0, 1.52, 0, Vector3.new(0.75, 0.68, 0.75), Palette.Gilt)
	apple.Reflectance = 0.1
	stick(c, "AppleStem", 0, 1.9, 0, 0.22, 0.06, Palette.CrustDark, CFrame.Angles(0, 0, math.rad(80)))
	blob(c, "AppleLeaf", 0.14, 1.92, 0, Vector3.new(0.26, 0.05, 0.14), Palette.Leaf, CFrame.Angles(0, 0, math.rad(-20)))
end

-- A two-tier lavender wish cake with a gilt ribbon, pearls and a glowing star.
function builders.WishingStarCake(c)
	puck(c, "TierBottom", 0, 0, 0, 0.75, 2, Palette.Lavender, 0.12)
	disc(c, "Ribbon", 0, 0.15, 0, 0.12, 2.03, Palette.Gilt)
	puck(c, "TierTop", 0, 0.75, 0, 0.6, 1.3, Palette.Frosting, 0.12)
	disc(c, "Ribbon", 0, 0.85, 0, 0.1, 1.33, Palette.Gilt)
	for i = 1, 12 do
		local angle = i * math.pi / 6
		blob(c, "Pearl", math.cos(angle) * 0.95, 0.76, math.sin(angle) * 0.95, Vector3.new(0.14, 0.14, 0.14), Palette.Frosting)
	end
	star(c, 0, 1.75, 0, 0.6)
end

-- Cookies from the inspiration tray ------------------------------------------------------

function builders.SugarCookie(c)
	puck(c, "Cookie", 0, 0, 0, 0.3, 1.8, Palette.Dough, 0.12)
	puck(c, "Icing", 0, 0.24, 0, 0.08, 1.55, Palette.PinkIcing, 0.08)
end

function builders.GlazedCookie(c)
	puck(c, "Cookie", 0, 0, 0, 0.3, 1.8, Palette.CrustDark, 0.12)
	puck(c, "Glaze", 0, 0.24, 0, 0.08, 1.6, Palette.Chocolate, 0.08)
	sprinkles(c, 0.36, 0.6, 7)
end

function builders.ChocolateChipCookie(c)
	puck(c, "Cookie", 0, 0, 0, 0.34, 1.8, Palette.Dough:Lerp(Palette.GoldenCrust, 0.35), 0.16)
	for i = 1, 7 do
		local angle = i * 2.399
		local r = 0.62 * math.sqrt(i / 7)
		blob(c, "Chip", math.cos(angle) * r, 0.37, math.sin(angle) * r, Vector3.new(0.24, 0.12, 0.24), Palette.Chocolate)
	end
end

-- Public -----------------------------------------------------------------------------

function TreatModels.has(recipeId: string): boolean
	return builders[recipeId] ~= nil
end

function TreatModels.build(recipeId: string, parent: Instance, at: CFrame, scale: number?): Model
	local model = Instance.new("Model")
	model.Name = recipeId
	local builder = builders[recipeId] or builders.ChocolateChipCookie
	builder({ model = model, at = at, s = scale or 1 })
	model.WorldPivot = at
	model.Parent = parent
	return model
end

-- A pink bakery tray (like the inspiration photo) holding a row of treats.
function TreatModels.tray(parent: Instance, at: CFrame, recipeIds: { string }, scale: number?): Model
	local s = scale or 1
	local model = Instance.new("Model")
	model.Name = "TreatTray"
	local length = #recipeIds * 2.1 + 0.4
	local function slab(name: string, size: Vector3, offset: Vector3, color: Color3)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * s
		p.CFrame = at * CFrame.new(offset * s)
		p.Color = color
		finish(p)
		p.Parent = model
	end
	slab("TrayBase", Vector3.new(length, 0.15, 2.3), Vector3.new(0, 0.075, 0), Palette.PinkIcing)
	for _, z in { -1.1, 1.1 } do
		slab("TrayLip", Vector3.new(length, 0.35, 0.12), Vector3.new(0, 0.2, z), Palette.Rose)
	end
	for _, x in { -length / 2, length / 2 } do
		slab("TrayLip", Vector3.new(0.12, 0.35, 2.3), Vector3.new(x, 0.2, 0), Palette.Rose)
	end
	for i, recipeId in recipeIds do
		local x = -length / 2 + 0.2 + 1.05 + (i - 1) * 2.1
		TreatModels.build(recipeId, model, at * CFrame.new(x * s, 0.15 * s, 0), s * 0.95)
	end
	model.WorldPivot = at
	model.Parent = parent
	return model
end

return TreatModels
