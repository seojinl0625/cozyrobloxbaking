--!strict
-- Little 3D models of every treat, in a smooth, matte, slightly chunky Roblox style:
-- rounded discs, soft domes, crisp icing, sprinkles and chips, so each bake is
-- recognisable at a glance (country bread, strawberry tart, melonpan, mochi, conchas,
-- macarons, baklava, matcha shortcake).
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

-- Treats ----------------------------------------------------------------------------

local builders: { [string]: (Ctx) -> () } = {}

-- A plump golden country loaf with three slashes and a dusting of flour.
function builders.CountryBread(c)
	blob(c, "LoafBase", 0, 0.42, 0, Vector3.new(2.2, 0.9, 1.35), Palette.GoldenCrust)
	blob(c, "Loaf", 0, 0.62, 0, Vector3.new(2.1, 1.05, 1.25), Palette.GoldenCrust)
	for i = -1, 1 do
		stick(c, "Score", i * 0.55, 1.1 - math.abs(i) * 0.05, 0, 0.75, 0.1, Palette.CrustDark, CFrame.Angles(0, math.rad(60), 0))
		blob(c, "Flour", i * 0.55 + 0.12, 1.14 - math.abs(i) * 0.05, 0.12, Vector3.new(0.3, 0.06, 0.3), Palette.Frosting)
	end
	blob(c, "Flour", -0.2, 1.15, -0.25, Vector3.new(0.4, 0.06, 0.35), Palette.Frosting)
end

-- A fluted tart shell, vanilla cream, glossy strawberry halves and a mint leaf.
function builders.StrawberryTart(c)
	puck(c, "TartShell", 0, 0, 0, 0.55, 1.9, Palette.Dough, 0.25)
	for i = 1, 16 do
		local angle = i * math.pi / 8
		blob(c, "Flute", math.cos(angle) * 0.92, 0.32, math.sin(angle) * 0.92, Vector3.new(0.28, 0.5, 0.28), Palette.GoldenCrust)
	end
	disc(c, "Cream", 0, 0.45, 0, 0.1, 1.6, Palette.Frosting)
	for i = 1, 7 do
		local angle = i * math.pi * 2 / 7
		local berry = blob(c, "Strawberry", math.cos(angle) * 0.52, 0.68, math.sin(angle) * 0.52, Vector3.new(0.42, 0.36, 0.48), Palette.Berry, CFrame.Angles(0, -angle, math.rad(-25)))
		berry.Reflectance = 0.06
	end
	local middle = blob(c, "Strawberry", 0, 0.75, 0, Vector3.new(0.5, 0.45, 0.5), Palette.Berry)
	middle.Reflectance = 0.06
	blob(c, "MintLeaf", 0.12, 1, 0, Vector3.new(0.3, 0.05, 0.16), Palette.Leaf, CFrame.Angles(0, 0.4, math.rad(-15)))
end

-- Melonpan: a round bun under a crackly cookie crust scored in a diamond grid.
function builders.Melonpan(c)
	local crust = Color3.fromRGB(236, 214, 140)
	blob(c, "Bun", 0, 0.42, 0, Vector3.new(1.9, 0.95, 1.9), Palette.Dough)
	blob(c, "CookieCrust", 0, 0.58, 0, Vector3.new(1.85, 0.85, 1.85), crust)
	for _, direction in { 1, -1 } do
		for i = -2, 2 do
			stick(c, "Grid", i * 0.32, 0.99 - math.abs(i) * 0.06, 0, 1.4 - math.abs(i) * 0.35, 0.07, Palette.GoldenCrust, CFrame.Angles(0, math.rad(45 * direction), 0))
		end
	end
	for i = 1, 8 do
		local angle = i * 2.399
		local r = 0.6 * math.sqrt(i / 8)
		blob(c, "SugarCrystal", math.cos(angle) * r, 1.0 - r * 0.15, math.sin(angle) * r, Vector3.new(0.1, 0.06, 0.1), Palette.Frosting)
	end
end

-- Mochi: three soft rice cakes (pink, white, matcha) on a little wooden board,
-- one cut open to show the red bean inside.
function builders.RedBeanMochi(c)
	local board = Instance.new("Part")
	board.Name = "Board"
	board.Size = Vector3.new(2.2, 0.16, 1.3) * c.s
	board.CFrame = c.at * CFrame.new(0, 0.08 * c.s, 0)
	board.Color = Palette.Oak
	finish(board)
	board.Material = Enum.Material.Wood
	board.Parent = c.model
	local colors = { Palette.PinkIcing, Palette.Frosting, Palette.Mint }
	for i, color in colors do
		local x = (i - 2) * 0.68
		blob(c, "Mochi", x, 0.44, 0, Vector3.new(0.66, 0.56, 0.66), color)
		blob(c, "Dust", x, 0.68, 0, Vector3.new(0.3, 0.05, 0.3), Palette.Frosting)
	end
	-- The middle one is bitten open: a dark red bean filling peeks out.
	blob(c, "Anko", 0, 0.46, -0.24, Vector3.new(0.36, 0.3, 0.2), Color3.fromRGB(110, 40, 44))
	blob(c, "CherryBlossom", 0.68, 0.74, 0, Vector3.new(0.18, 0.06, 0.18), Palette.Rose)
end

-- Conchas: domed sweet buns with a seashell pattern of vanilla or chocolate sugar paste.
local function concha(c: Ctx, x: number, z: number, topping: Color3)
	blob(c, "Bun", x, 0.32, z, Vector3.new(1.1, 0.7, 1.1), Palette.GoldenCrust)
	blob(c, "Topping", x, 0.46, z, Vector3.new(1.0, 0.58, 1.0), topping)
	for i = -2, 2 do
		local angle = math.rad(i * 26)
		stick(c, "Shell", x + math.sin(angle) * 0.22, 0.72, z + math.cos(angle) * 0.22 - 0.1, 0.62, 0.05, Palette.GoldenCrust, CFrame.Angles(0, math.rad(90) - angle, 0))
	end
end

function builders.Conchas(c)
	concha(c, -0.55, 0.15, Palette.PinkIcing:Lerp(Palette.Frosting, 0.5))
	concha(c, 0.55, 0.15, Palette.Chocolate)
	concha(c, 0, -0.5, Palette.Frosting)
end

-- Macarons: smooth domed shells, a ruffled "foot" and a thick filling.
local function macaron(c: Ctx, x: number, y: number, z: number, color: Color3, filling: Color3, rotation: CFrame?)
	local base = c.at * CFrame.new(x * c.s, y * c.s, z * c.s) * (rotation or CFrame.identity)
	local inner: Ctx = { model = c.model, at = base, s = c.s }
	puck(inner, "ShellBottom", 0, 0, 0, 0.2, 1.05, color, 0.06)
	disc(inner, "Foot", 0, 0.16, 0, 0.07, 1.1, color:Lerp(Palette.Frosting, 0.25))
	disc(inner, "Filling", 0, 0.22, 0, 0.14, 0.98, filling)
	disc(inner, "Foot", 0, 0.36, 0, 0.07, 1.1, color:Lerp(Palette.Frosting, 0.25))
	puck(inner, "ShellTop", 0, 0.42, 0, 0.18, 1.05, color, 0.24)
end

function builders.Macarons(c)
	local pistachio = Color3.fromRGB(190, 214, 150)
	macaron(c, -0.45, 0, 0.1, Palette.PinkIcing, Palette.Frosting)
	macaron(c, -0.45, 0.66, 0.1, pistachio, Palette.Frosting)
	macaron(c, 0.62, 0.32, -0.05, Palette.Lavender, Palette.Berry, CFrame.Angles(0, 0, math.rad(-62)))
end

-- Baklava: golden diamonds of flaky layered pastry, honey glaze and crushed pistachio.
function builders.Baklava(c)
	local tray = Instance.new("Part")
	tray.Name = "Plate"
	tray.Shape = Enum.PartType.Cylinder
	tray.Size = Vector3.new(0.1, 2.1, 2.1) * c.s
	tray.CFrame = c.at * CFrame.new(0, 0.05 * c.s, 0) * CFrame.Angles(0, 0, math.rad(90))
	tray.Color = Palette.Gilt
	finish(tray)
	tray.Parent = c.model
	local pistachio = Color3.fromRGB(150, 184, 96)
	for _, spot in { { -0.56, -0.32 }, { 0, -0.32 }, { 0.56, -0.32 }, { -0.28, 0.32 }, { 0.28, 0.32 } } do
		local x, z = spot[1], spot[2]
		local diamond = CFrame.Angles(0, math.rad(45), 0)
		for layer = 0, 3 do
			local slab = Instance.new("Part")
			slab.Name = "Layer"
			slab.Size = Vector3.new(0.5, 0.08, 0.5) * c.s
			slab.CFrame = c.at * CFrame.new(x * c.s, (0.14 + layer * 0.09) * c.s, z * c.s) * diamond
			slab.Color = if layer % 2 == 0 then Palette.GoldenCrust else Palette.Dough
			finish(slab)
			slab.Parent = c.model
		end
		local glaze = Instance.new("Part")
		glaze.Name = "HoneyGlaze"
		glaze.Size = Vector3.new(0.5, 0.05, 0.5) * c.s
		glaze.CFrame = c.at * CFrame.new(x * c.s, 0.5 * c.s, z * c.s) * diamond
		glaze.Color = Palette.HoneyGlaze
		glaze.Reflectance = 0.1
		finish(glaze)
		glaze.Parent = c.model
		blob(c, "Pistachio", x, 0.55, z, Vector3.new(0.2, 0.07, 0.2), pistachio)
	end
end

-- Matcha shortcake: matcha sponge, whipped cream, a ring of strawberries on top.
function builders.MatchaShortcake(c)
	local sponge = Color3.fromRGB(170, 196, 120)
	disc(c, "Sponge", 0, 0, 0, 0.5, 1.9, sponge)
	disc(c, "CreamLayer", 0, 0.5, 0, 0.12, 1.92, Palette.Frosting)
	for i = 1, 10 do
		local angle = i * math.pi / 5
		blob(c, "BerrySlice", math.cos(angle) * 0.93, 0.56, math.sin(angle) * 0.93, Vector3.new(0.22, 0.1, 0.22), Palette.Berry)
	end
	disc(c, "Sponge", 0, 0.62, 0, 0.45, 1.9, sponge)
	puck(c, "Cream", 0, 1.05, 0, 0.18, 1.94, Palette.Frosting, 0.12)
	for i = 1, 8 do
		local angle = i * math.pi / 4
		local x, z = math.cos(angle) * 0.68, math.sin(angle) * 0.68
		blob(c, "CreamSwirl", x, 1.3, z, Vector3.new(0.3, 0.26, 0.3), Palette.Frosting)
		blob(c, "Strawberry", x, 1.52, z, Vector3.new(0.3, 0.36, 0.3), Palette.Berry)
	end
	local dust = blob(c, "MatchaDust", 0, 1.24, 0, Vector3.new(0.9, 0.05, 0.9), sponge)
	dust.Material = Enum.Material.Sand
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
