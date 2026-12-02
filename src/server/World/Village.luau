--!strict
-- Everything outdoors that makes the neighborhood feel lived in: trees, flower beds,
-- picket fences, benches, lamp posts, bunting, a signpost, and the town market at the
-- end of the lane with the wishing well in the middle of the square.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local Build = require(script.Parent:WaitForChild("Build"))
local TreatModels = require(script.Parent:WaitForChild("TreatModels"))
local PeddlerCart = require(script.Parent:WaitForChild("PeddlerCart"))

local part, ball, cylinder, light, ghost = Build.part, Build.ball, Build.cylinder, Build.light, Build.ghost

local Village = {}

local FLOWER_COLORS = { Palette.Rose, Palette.Lavender, Palette.Butter, Palette.RoseDeep, Palette.Frosting, Palette.Starlight }

-- Small props --------------------------------------------------------------------------

-- A leafy tree; `blossom` gives it a pink spring canopy instead of green.
function Village.tree(parent: Instance, base: Vector3, scale: number, blossom: boolean?)
	local trunkHeight = 9 * scale
	cylinder(parent, "Trunk", trunkHeight, 1.6 * scale, base + Vector3.new(0, trunkHeight / 2, 0), Palette.Walnut, Enum.Material.Wood)
	local leaf = if blossom then Palette.PinkIcing else Palette.Leaf
	local leafLight = if blossom then Palette.Rose else Palette.Moss
	local top = base + Vector3.new(0, trunkHeight, 0)
	ball(parent, "Canopy", Vector3.new(10, 8, 10) * scale, top + Vector3.new(0, 2, 0), leaf, Enum.Material.Grass)
	for i = 1, 4 do
		local angle = i * math.pi / 2 + scale
		ball(parent, "Canopy", Vector3.new(6, 5, 6) * scale, top + Vector3.new(math.cos(angle) * 3.4 * scale, 0.5 * scale, math.sin(angle) * 3.4 * scale), if i % 2 == 0 then leaf else leafLight, Enum.Material.Grass)
	end
	ball(parent, "Canopy", Vector3.new(6, 5, 6) * scale, top + Vector3.new(0, 5.4 * scale, 0), leaf, Enum.Material.Grass)
end

-- More kinds of tree, so the village and the forest don't look copy-pasted. Each
-- takes a base on the ground and a scale; `rng` varies small details.

local PINE = Color3.fromRGB(52, 92, 62)
local PINE_LIGHT = Color3.fromRGB(70, 112, 72)
local BIRCH_BARK = Color3.fromRGB(236, 230, 218)
local BIRCH_LEAF = Color3.fromRGB(168, 196, 98)
local MAPLE = { Color3.fromRGB(226, 120, 58), Color3.fromRGB(204, 86, 56), Color3.fromRGB(238, 168, 72) }
local APPLE = Color3.fromRGB(206, 52, 52)

-- A tall pine: tiers of dark needles getting smaller towards the top.
function Village.pine(parent: Instance, base: Vector3, scale: number)
	cylinder(parent, "Trunk", 4 * scale, 1.2 * scale, base + Vector3.new(0, 2 * scale, 0), Palette.Walnut, Enum.Material.Wood)
	local tiers = { { 9, 3.2 }, { 7.4, 3 }, { 5.8, 2.8 }, { 4.2, 2.6 }, { 2.6, 2.4 }, { 1.2, 2 } }
	local y = 3.2
	for i, tier in tiers do
		ball(parent, "Needles", Vector3.new(tier[1], tier[2], tier[1]) * scale, base + Vector3.new(0, y * scale, 0), if i % 2 == 0 then PINE_LIGHT else PINE, Enum.Material.Grass)
		y += tier[2] * 0.72
	end
end

-- A slim white birch with a light, airy canopy.
function Village.birch(parent: Instance, base: Vector3, scale: number, rng: Random)
	local height = 12 * scale
	cylinder(parent, "Trunk", height, 0.8 * scale, base + Vector3.new(0, height / 2, 0), BIRCH_BARK, Enum.Material.Wood)
	for i = 1, 5 do
		local y = i * height / 6
		ghost(part(parent, "BarkMark", Vector3.new(0.5 * scale, 0.12, 0.84 * scale), CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, i * 1.3, 0), Palette.NightInk))
	end
	for i = 1, 6 do
		local a = i * 1.05 + rng:NextNumber(0, 0.5)
		local r = rng:NextNumber(1, 2.6) * scale
		local h = height - rng:NextNumber(0, 4) * scale
		ball(parent, "Leaves", Vector3.new(4, 3, 4) * scale, base + Vector3.new(math.cos(a) * r, h, math.sin(a) * r), if i % 2 == 0 then BIRCH_LEAF else Palette.Moss, Enum.Material.Grass)
	end
end

-- An autumn maple in orange and red.
function Village.maple(parent: Instance, base: Vector3, scale: number, rng: Random)
	local trunk = 8 * scale
	cylinder(parent, "Trunk", trunk, 1.4 * scale, base + Vector3.new(0, trunk / 2, 0), Palette.Walnut, Enum.Material.Wood)
	local top = base + Vector3.new(0, trunk, 0)
	ball(parent, "Canopy", Vector3.new(11, 7, 11) * scale, top + Vector3.new(0, 2, 0), MAPLE[1], Enum.Material.Grass)
	for i = 1, 5 do
		local a = i * 1.25
		ball(parent, "Canopy", Vector3.new(5.5, 4.5, 5.5) * scale, top + Vector3.new(math.cos(a) * 4 * scale, rng:NextNumber(0, 3) * scale, math.sin(a) * 4 * scale), MAPLE[i % 3 + 1], Enum.Material.Grass)
	end
end

-- A round little apple tree with red apples.
function Village.appleTree(parent: Instance, base: Vector3, scale: number, rng: Random)
	local trunk = 5 * scale
	cylinder(parent, "Trunk", trunk, 1.1 * scale, base + Vector3.new(0, trunk / 2, 0), Palette.Walnut, Enum.Material.Wood)
	local crown = base + Vector3.new(0, trunk + 2.5 * scale, 0)
	ball(parent, "Canopy", Vector3.new(8, 6.5, 8) * scale, crown, Palette.Leaf, Enum.Material.Grass)
	for i = 1, 9 do
		local a = i * 2.4
		local y = rng:NextNumber(-1.8, 1.8)
		local r = math.sqrt(math.max(0, 1 - (y / 3.25) ^ 2)) * 3.9
		ghost(ball(parent, "Apple", Vector3.new(0.6, 0.6, 0.6) * scale, crown + Vector3.new(math.cos(a) * r, y, math.sin(a) * r) * scale, APPLE, Enum.Material.SmoothPlastic))
	end
end

-- A low round bush, sometimes with berries or flowers.
function Village.bush(parent: Instance, base: Vector3, scale: number, rng: Random)
	local green = if rng:NextNumber() < 0.5 then Palette.Leaf else Palette.Moss
	ball(parent, "Bush", Vector3.new(4, 2.6, 4) * scale, base + Vector3.new(0, 1 * scale, 0), green, Enum.Material.Grass)
	ball(parent, "Bush", Vector3.new(3, 2.2, 3) * scale, base + Vector3.new(1.4 * scale, 0.8 * scale, 0.6 * scale), Palette.Moss, Enum.Material.Grass)
	if rng:NextNumber() < 0.5 then
		local dot = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)]
		for i = 1, 6 do
			local a = i * 1.1
			ghost(ball(parent, "Berry", Vector3.new(0.4, 0.4, 0.4) * scale, base + Vector3.new(math.cos(a) * 1.7, 1.6 + (i % 2) * 0.5, math.sin(a) * 1.7) * scale, dot, Enum.Material.SmoothPlastic))
		end
	end
end

-- A tree wrapped in fairy lights, glowing warmly at dusk.
function Village.fairyTree(parent: Instance, base: Vector3, scale: number)
	Village.tree(parent, base, scale)
	local top = base + Vector3.new(0, 9 * scale, 0)
	for i = 0, 23 do
		local t = i / 24
		local a = t * math.pi * 6
		local y = 2 * scale - t * 6 * scale
		local r = (4.5 + t * 1.5) * scale
		ghost(ball(parent, "FairyBulb", Vector3.new(0.35, 0.35, 0.35), top + Vector3.new(math.cos(a) * r, y + 3 * scale, math.sin(a) * r), if i % 4 == 0 then Palette.Rose else Palette.FairyWarm, Enum.Material.Neon))
	end
	local glow = ghost(part(parent, "TreeGlow", Vector3.new(0.2, 0.2, 0.2), CFrame.new(top + Vector3.new(0, 2, 0)), Palette.FairyWarm))
	glow.Transparency = 1
	light(glow, Palette.FairyWarm, 16, 0.8)
end

-- One of the tree kinds above, picked by `rng`.
function Village.anyTree(parent: Instance, base: Vector3, scale: number, rng: Random)
	local roll = rng:NextNumber()
	if roll < 0.3 then
		Village.pine(parent, base, scale * rng:NextNumber(0.9, 1.4))
	elseif roll < 0.45 then
		Village.birch(parent, base, scale, rng)
	elseif roll < 0.6 then
		Village.maple(parent, base, scale, rng)
	elseif roll < 0.72 then
		Village.appleTree(parent, base, scale, rng)
	elseif roll < 0.8 then
		Village.tree(parent, base, scale, true)
	else
		Village.tree(parent, base, scale)
	end
end

-- A ring of forest between two radii around `centre`, thick enough that the world
-- never seems to end: mixed trees and bushes, toadstools, with tall pines at the back.
function Village.forest(parent: Instance, centre: Vector3, inner: number, outer: number, seed: number)
	local folder = Instance.new("Folder")
	folder.Name = "Forest"
	folder.Parent = parent
	local rng = Random.new(seed)
	local rings = math.floor((outer - inner) / 22)
	for ring = 0, rings do
		local radius = inner + ring * 22
		local count = math.floor(2 * math.pi * radius / 24)
		local offset = rng:NextNumber(0, math.pi * 2)
		for i = 1, count do
			local angle = offset + i / count * math.pi * 2 + rng:NextNumber(-0.04, 0.04)
			local r = radius + rng:NextNumber(-7, 7)
			local at = centre + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			if ring >= rings - 1 then
				Village.pine(folder, at, rng:NextNumber(1.5, 2.2)) -- a tall dark wall at the back
			else
				Village.anyTree(folder, at, rng:NextNumber(0.9, 1.4), rng)
				if rng:NextNumber() < 0.35 then
					Village.bush(folder, at + Vector3.new(rng:NextNumber(-7, 7), 0, rng:NextNumber(-7, 7)), rng:NextNumber(0.8, 1.3), rng)
				end
			end
		end
	end
end

-- Small lantern on a post for lighting paths.
function Village.pathLantern(parent: Instance, base: Vector3)
	cylinder(parent, "LanternPost", 4, 0.3, base + Vector3.new(0, 2, 0), Palette.Walnut, Enum.Material.Wood)
	part(parent, "LanternArm", Vector3.new(0.2, 0.2, 1.2), CFrame.new(base + Vector3.new(0, 3.9, 0.5)), Palette.Walnut, Enum.Material.Wood)
	local lantern = part(parent, "Lantern", Vector3.new(0.7, 0.9, 0.7), CFrame.new(base + Vector3.new(0, 3.3, 1)), Palette.Bulb, Enum.Material.Neon)
	lantern.Transparency = 0.15
	ghost(part(parent, "LanternCap", Vector3.new(0.9, 0.15, 0.9), CFrame.new(base + Vector3.new(0, 3.82, 1)), Palette.Gilt, Enum.Material.Metal))
	light(lantern, Palette.Bulb, 12, 0.8)
end

-- A string of glowing fairy bulbs between two points, sagging a little.
function Village.stringLights(parent: Instance, from: Vector3, to: Vector3, sag: number?)
	local droop = sag or 1.5
	local length = (to - from).Magnitude
	local count = math.max(3, math.floor(length / 2))
	local previous = from
	for i = 1, count do
		local t = i / count
		local point = from:Lerp(to, t) - Vector3.new(0, math.sin(t * math.pi) * droop, 0)
		Build.strand(parent, "LightString", previous, point, 0.05, Palette.NightInk)
		if i < count then
			ghost(ball(parent, "StringBulb", Vector3.new(0.35, 0.45, 0.35), point - Vector3.new(0, 0.3, 0), if i % 3 == 0 then Palette.Rose elseif i % 3 == 1 then Palette.FairyWarm else Palette.Starlight, Enum.Material.Neon))
		end
		previous = point
	end
	local glow = ghost(part(parent, "StringGlow", Vector3.new(0.2, 0.2, 0.2), CFrame.new(from:Lerp(to, 0.5) - Vector3.new(0, droop, 0)), Palette.FairyWarm))
	glow.Transparency = 1
	light(glow, Palette.FairyWarm, 14, 0.6)
end

-- A 3D gravel path: a pebbly bed scattered with real little stones in mixed sizes
-- and colours. `cframe` is the middle of the path on the ground, length along -Z.
local GRAVEL_COLORS = {
	Color3.fromRGB(168, 160, 150),
	Color3.fromRGB(146, 138, 128),
	Color3.fromRGB(190, 178, 160),
	Color3.fromRGB(128, 122, 116),
	Color3.fromRGB(176, 152, 128),
}
function Village.gravel(parent: Instance, cframe: CFrame, width: number, length: number, seed: number)
	local bed = part(parent, "GravelBed", Vector3.new(width, 0.3, length), cframe * CFrame.new(0, -0.4, 0), Color3.fromRGB(158, 148, 134), Enum.Material.Pebble)
	bed.CanCollide = false
	local rng = Random.new(seed)
	local count = math.floor(width * length * 0.11)
	for _ = 1, count do
		local size = rng:NextNumber(0.35, 0.85)
		local at = cframe * CFrame.new(rng:NextNumber(-width / 2 + 0.3, width / 2 - 0.3), -0.25 + size * 0.15, rng:NextNumber(-length / 2, length / 2)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		local stone = ghost(ball(parent, "Pebble", Vector3.new(size, size * 0.55, size * rng:NextNumber(0.7, 1.1)), at, GRAVEL_COLORS[rng:NextInteger(1, #GRAVEL_COLORS)], Enum.Material.Slate))
		stone.CastShadow = false
	end
	-- A neat edging of bigger stones along both sides.
	for _, side in { -1, 1 } do
		local edges = math.floor(length / 1.6)
		for i = 0, edges do
			local z = -length / 2 + i * (length / math.max(edges, 1))
			local s = rng:NextNumber(0.8, 1.2)
			local stone = ghost(ball(parent, "EdgeStone", Vector3.new(s, s * 0.6, s * 1.2), cframe * CFrame.new(side * (width / 2 + 0.2), -0.15, z), GRAVEL_COLORS[rng:NextInteger(1, #GRAVEL_COLORS)], Enum.Material.Slate))
			stone.CastShadow = false
		end
	end
end

-- A mound of greenery dotted with flowers.
function Village.flowerPatch(parent: Instance, base: Vector3, width: number, depth: number, seed: number)
	local mound = ball(parent, "FlowerBed", Vector3.new(width, 1.2, depth), base + Vector3.new(0, 0.1, 0), Palette.Moss, Enum.Material.Grass)
	mound.CanCollide = false
	local count = math.floor(width * depth / 3)
	for i = 1, count do
		local angle = (i + seed) * 2.399
		local r = math.sqrt(i / count) * 0.45
		local p = base + Vector3.new(math.cos(angle) * r * width, 0.75, math.sin(angle) * r * depth)
		ghost(ball(parent, "Flower", Vector3.new(0.6, 0.5, 0.6), p, FLOWER_COLORS[((i + seed) % #FLOWER_COLORS) + 1], Enum.Material.SmoothPlastic))
	end
end

function Village.picketFence(parent: Instance, from: Vector3, to: Vector3, color: Color3?)
	local c = color or Palette.Cream
	local length = (to - from).Magnitude
	local cf = CFrame.lookAt((from + to) / 2, to)
	part(parent, "FenceRail", Vector3.new(0.3, 0.4, length), cf + Vector3.new(0, 1.8, 0), c, Enum.Material.Wood)
	part(parent, "FenceRail", Vector3.new(0.3, 0.4, length), cf + Vector3.new(0, 0.8, 0), c, Enum.Material.Wood)
	local steps = math.max(1, math.floor(length / 1.5))
	for i = 0, steps do
		local p = from:Lerp(to, i / steps)
		part(parent, "Picket", Vector3.new(0.5, 2.6, 0.3), CFrame.lookAt(p, p + (to - from).Unit) + Vector3.new(0, 1.3, 0), c, Enum.Material.Wood)
	end
end

function Village.bench(parent: Instance, cframe: CFrame)
	part(parent, "BenchSeat", Vector3.new(5, 0.3, 1.6), cframe * CFrame.new(0, 1.6, 0), Palette.Oak, Enum.Material.Wood)
	part(parent, "BenchBack", Vector3.new(5, 1.4, 0.25), cframe * CFrame.new(0, 2.6, 0.75) * CFrame.Angles(math.rad(-10), 0, 0), Palette.Oak, Enum.Material.Wood)
	for _, x in { -2.1, 2.1 } do
		part(parent, "BenchLeg", Vector3.new(0.3, 1.5, 1.4), cframe * CFrame.new(x, 0.75, 0), Palette.Walnut, Enum.Material.Wood)
	end
end

function Village.lampPost(parent: Instance, base: Vector3)
	cylinder(parent, "LampPost", 9, 0.5, base + Vector3.new(0, 4.5, 0), Palette.Walnut, Enum.Material.Wood)
	part(parent, "LampCap", Vector3.new(1.8, 0.3, 1.8), CFrame.new(base + Vector3.new(0, 10.45, 0)), Palette.Walnut, Enum.Material.Wood)
	local lamp = part(parent, "Lamp", Vector3.new(1.2, 1.4, 1.2), CFrame.new(base + Vector3.new(0, 9.6, 0)), Palette.Bulb, Enum.Material.Neon)
	lamp.Transparency = 0.1
	light(lamp, Palette.Bulb, 18, 1)
	-- A little hanging basket of flowers.
	ball(parent, "Basket", Vector3.new(1.4, 0.9, 1.4), base + Vector3.new(0, 7.2, 0.9), Palette.Thatch, Enum.Material.Fabric)
	for i = 1, 4 do
		ghost(ball(parent, "Flower", Vector3.new(0.5, 0.5, 0.5), base + Vector3.new(math.cos(i * 1.6) * 0.5, 7.7, 0.9 + math.sin(i * 1.6) * 0.5), FLOWER_COLORS[i], Enum.Material.SmoothPlastic))
	end
end

-- A string of little triangular flags between two points, sagging in the middle.
function Village.bunting(parent: Instance, from: Vector3, to: Vector3, sag: number?)
	local droop = sag or 1.5
	local length = (to - from).Magnitude
	local count = math.max(2, math.floor(length / 1.6))
	local previous = from
	for i = 1, count do
		local t = i / count
		local point = from:Lerp(to, t) - Vector3.new(0, math.sin(t * math.pi) * droop, 0)
		Build.strand(parent, "BuntingString", previous, point, 0.06, Palette.Walnut)
		if i < count then
			local flag = Instance.new("WedgePart")
			flag.Name = "Flag"
			flag.Anchored = true
			flag.Size = Vector3.new(0.05, 1, 0.8)
			flag.CFrame = CFrame.lookAt(point, point + (to - from).Unit) * CFrame.new(0, -0.5, 0) * CFrame.Angles(math.rad(180), 0, 0)
			flag.Color = FLOWER_COLORS[(i % #FLOWER_COLORS) + 1]
			flag.Material = Enum.Material.Fabric
			ghost(flag)
			flag.Parent = parent
		end
		previous = point
	end
end

-- A wooden signpost with one arrow sign; `facing` is the direction the arrow points.
function Village.signpost(parent: Instance, base: Vector3, facing: Vector3, text: string)
	cylinder(parent, "SignPost", 7, 0.5, base + Vector3.new(0, 3.5, 0), Palette.Walnut, Enum.Material.Wood)
	local board = part(parent, "ArrowSign", Vector3.new(6, 1.4, 0.3), CFrame.lookAt(base + Vector3.new(0, 6, 0), base + Vector3.new(0, 6, 0) + Vector3.new(facing.Z, 0, -facing.X)) * CFrame.new(2.6, 0, 0), Palette.Oak, Enum.Material.Wood)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.5
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.Fondamento
		label.TextScaled = true
		label.TextColor3 = Palette.Walnut
		label.Text = text
		label.Parent = gui
	end
end

local function crate(parent: Instance, cframe: CFrame, fruit: Color3)
	part(parent, "Crate", Vector3.new(2.4, 1.2, 1.6), cframe * CFrame.new(0, 0.6, 0), Palette.Oak, Enum.Material.WoodPlanks)
	for i = 0, 5 do
		local x, z = (i % 3 - 1) * 0.7, (i // 3 - 0.5) * 0.6
		ghost(ball(parent, "Fruit", Vector3.new(0.6, 0.6, 0.6), (cframe * CFrame.new(x, 1.35, z)).Position, fruit, Enum.Material.SmoothPlastic))
	end
end

-- The wishing well (a station anyone can use: it opens your own wish letters).
function Village.wishingWell(parent: Instance, base: Vector3)
	local ring = cylinder(parent, "WellRing", 3, 7, base + Vector3.new(0, 1.5, 0), Palette.Stone, Enum.Material.Cobblestone)
	local water = cylinder(parent, "WellWater", 0.2, 5.6, base + Vector3.new(0, 2.9, 0), Palette.Lavender, Enum.Material.Neon)
	water.Transparency = 0.2
	light(water, Palette.Lavender, 12, 1.2)
	for _, x in { -3, 3 } do
		part(parent, "WellPost", Vector3.new(0.6, 6, 0.6), CFrame.new(base + Vector3.new(x, 5, 0)), Palette.Walnut, Enum.Material.Wood)
	end
	for _, side in { -1, 1 } do
		local roof = Instance.new("WedgePart")
		roof.Name = "WellRoof"
		roof.Anchored = true
		roof.Size = Vector3.new(8, 2, 2.6)
		roof.Color = Palette.Thatch
		roof.Material = Enum.Material.Grass
		local cf = CFrame.new(base + Vector3.new(0, 9, side * 1.3))
		roof.CFrame = if side == 1 then cf * CFrame.Angles(0, math.rad(180), 0) else cf
		roof.Parent = parent
	end
	for i = 1, 3 do
		local angle = i * 2.1
		ghost(part(parent, "WishLetter", Vector3.new(0.9, 0.1, 0.6), CFrame.new(base + Vector3.new(math.cos(angle) * 1.4, 4 + i * 0.5, math.sin(angle) * 1.4)) * CFrame.Angles(0.3, angle, 0.2), Palette.Parchment, Enum.Material.SmoothPlastic))
	end
	Build.sparkleEmitter(water, Palette.Lavender, 3)
	local prompt = Build.station(ring, "Wishes", "Read wishes", Palette.Lavender, "Wishing Well")
	prompt.MaxActivationDistance = 12
end

-- A market stall: counter, four posts and a striped awning, with goods on top.
local STALLS = {
	{ name = "Fruit", stripe = Palette.Berry, goods = "fruit" },
	{ name = "Flowers", stripe = Palette.Lavender, goods = "flowers" },
	{ name = "Bakery", stripe = Palette.Rose, goods = "bread" },
	{ name = "Dairy", stripe = Palette.Sage, goods = "dairy" },
	{ name = "Spices", stripe = Palette.HoneyGlaze, goods = "jars" },
	{ name = "Sweets", stripe = Palette.PinkIcing, goods = "sweets" },
}

local function stall(parent: Instance, cframe: CFrame, info: { name: string, stripe: Color3, goods: string })
	-- cframe faces the shopper (LookVector points out of the stall).
	local counter = part(parent, "StallCounter", Vector3.new(9, 3.2, 3), cframe * CFrame.new(0, 1.6, 0), Palette.Oak, Enum.Material.WoodPlanks)
	-- Shoppable: E opens the market tab (Config/Market has what each stall stocks).
	counter:SetAttribute("StallId", info.name)
	local prompt = Build.station(counter, "Stall", "Browse the stall", info.stripe, ("%s Stall"):format(info.name))
	prompt.MaxActivationDistance = 12
	part(parent, "StallSkirt", Vector3.new(9.2, 2.4, 0.15), cframe * CFrame.new(0, 1.3, -1.55), info.stripe, Enum.Material.Fabric)
	for _, x in { -4.3, 4.3 } do
		for _, z in { -1.3, 3.5 } do
			part(parent, "StallPost", Vector3.new(0.4, 8.5, 0.4), cframe * CFrame.new(x, 4.25, z), Palette.Walnut, Enum.Material.Wood)
		end
	end
	-- Striped awning, tilted down towards the shopper.
	for i = 0, 7 do
		local stripe = part(parent, "Awning", Vector3.new(1.2, 0.2, 6.2), cframe * CFrame.new(-4.2 + i * 1.2, 8.6, 1.1) * CFrame.Angles(math.rad(-14), 0, 0), if i % 2 == 0 then info.stripe else Palette.Frosting, Enum.Material.Fabric)
		ghost(stripe)
	end
	local top = cframe * CFrame.new(0, 3.2, 0)
	if info.goods == "fruit" then
		crate(parent, top * CFrame.new(-2.6, 0, 0), Palette.Berry)
		crate(parent, top * CFrame.new(0, 0, 0), Color3.fromRGB(240, 170, 60))
		crate(parent, top * CFrame.new(2.6, 0, 0), Color3.fromRGB(170, 200, 90))
	elseif info.goods == "flowers" then
		for i = -3, 3 do
			local bucket = top * CFrame.new(i * 1.2, 0, 0)
			cylinder(parent, "Bucket", 1, 0.9, bucket * CFrame.new(0, 0.5, 0), Palette.Stone, Enum.Material.Metal)
			for j = 1, 3 do
				ghost(ball(parent, "Bloom", Vector3.new(0.55, 0.55, 0.55), (bucket * CFrame.new(math.cos(j * 2) * 0.25, 1.3 + j * 0.12, math.sin(j * 2) * 0.25)).Position, FLOWER_COLORS[((i + j) % #FLOWER_COLORS) + 1]))
			end
		end
	elseif info.goods == "bread" then
		for i, id in { "CountryBread", "Conchas", "Melonpan" } do
			TreatModels.build(id, parent, top * CFrame.new((i - 2) * 2.7, 0, 0), 0.9)
		end
	elseif info.goods == "dairy" then
		for i = -3, 3 do
			local bottle = top * CFrame.new(i * 1, 0, 0.3)
			cylinder(parent, "MilkBottle", 1.1, 0.55, bottle * CFrame.new(0, 0.55, 0), Palette.Frosting, Enum.Material.Glass)
			cylinder(parent, "BottleCap", 0.15, 0.4, bottle * CFrame.new(0, 1.17, 0), Palette.Sage)
		end
		ball(parent, "CheeseWheel", Vector3.new(1.8, 0.8, 1.8), (top * CFrame.new(-2.5, 0.4, -0.6)).Position, Palette.Butter)
	elseif info.goods == "jars" then
		for i = -3, 3 do
			local jar = part(parent, "SpiceJar", Vector3.new(0.8, 1.1, 0.8), top * CFrame.new(i * 1.1, 0.55, 0), FLOWER_COLORS[(i + 4) % #FLOWER_COLORS + 1], Enum.Material.Glass)
			jar.Transparency = 0.3
		end
	elseif info.goods == "sweets" then
		TreatModels.tray(parent, top, { "SugarCookie", "GlazedCookie", "ChocolateChipCookie" }, 0.9)
	end
	-- Name board over the stall.
	local board = part(parent, "StallSign", Vector3.new(5, 1.3, 0.2), cframe * CFrame.new(0, 9.8, -1.7), Palette.Walnut, Enum.Material.Wood)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.4
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fondamento
	label.TextScaled = true
	label.TextColor3 = Palette.Starlight
	label.Text = info.name
	label.Parent = gui
end

-- The town market: a round cobbled square with the wishing well in the middle, six
-- stalls in a ring, bunting, lamps, benches and trees, and an arch over the way in.
-- `entrance` is the direction the lane arrives from.
function Village.market(parent: Instance, centre: Vector3, entrance: Vector3)
	local folder = Instance.new("Folder")
	folder.Name = "TownMarket"
	folder.Parent = parent
	local radius = 38
	local plaza = cylinder(folder, "Plaza", 0.2, radius * 2, centre + Vector3.new(0, -0.45, 0), Palette.Stone, Enum.Material.Cobblestone)
	plaza.CanCollide = false
	cylinder(folder, "PlazaRing", 0.18, 16, centre + Vector3.new(0, -0.4, 0), Palette.Parchment, Enum.Material.Slate).CanCollide = false
	Village.wishingWell(folder, centre)
	for i = 0, 3 do
		local angle = i * math.pi / 2 + math.pi / 4
		Village.flowerPatch(folder, centre + Vector3.new(math.cos(angle) * 11, 0, math.sin(angle) * 11), 6, 4, i)
	end

	-- Stalls in a ring, skipping the side the lane comes in from.
	local entranceAngle = math.atan2(entrance.Z, entrance.X)
	for i, info in STALLS do
		local angle = entranceAngle + math.rad(45 + (i - 1) * 54)
		local position = centre + Vector3.new(math.cos(angle) * (radius - 8), 0, math.sin(angle) * (radius - 8))
		stall(folder, CFrame.lookAt(position, Vector3.new(centre.X, 0, centre.Z)), info)
		-- Lamp and a barrel or two between stalls.
		local between = angle + math.rad(27)
		local lampAt = centre + Vector3.new(math.cos(between) * (radius - 4), 0, math.sin(between) * (radius - 4))
		Village.lampPost(folder, lampAt)
		cylinder(folder, "Barrel", 2.4, 2, lampAt + Vector3.new(math.cos(between + 1.6) * 2.4, 1.2, math.sin(between + 1.6) * 2.4), Palette.Oak, Enum.Material.WoodPlanks)
	end

	-- Bunting from the well to the lamps, like a maypole.
	local hub = centre + Vector3.new(0, 11, 0)
	for i = 0, 5 do
		local angle = entranceAngle + math.rad(45 + 27 + i * 54)
		local lampTop = centre + Vector3.new(math.cos(angle) * (radius - 4), 9, math.sin(angle) * (radius - 4))
		Village.bunting(folder, hub, lampTop, 1.2)
	end
	cylinder(folder, "Maypole", 2, 0.4, centre + Vector3.new(0, 10, 0), Palette.Gilt, Enum.Material.Wood)

	-- Benches facing the well.
	for i = 0, 3 do
		local angle = entranceAngle + math.rad(90 * i + 20)
		local position = centre + Vector3.new(math.cos(angle) * 18, 0, math.sin(angle) * 18)
		Village.bench(folder, CFrame.lookAt(position, Vector3.new(centre.X, 0, centre.Z)))
	end

	-- Trees around the edge.
	for i = 0, 7 do
		local angle = entranceAngle + math.rad(22.5 + i * 45)
		if math.abs(math.deg(angle - entranceAngle) % 360) > 20 then
			Village.tree(folder, centre + Vector3.new(math.cos(angle) * (radius + 9), 0, math.sin(angle) * (radius + 9)), 1 + (i % 3) * 0.15, i % 3 == 0)
		end
	end

	-- The Peddler's Cart: the one place in town to buy ingredients, so everyone comes
	-- here. Just inside the arch, to the right of the path, display side to the well.
	-- Its handles point away from the path, toward the nearest stall.
	local cartAngle = entranceAngle - math.rad(24)
	local cartAt = centre + Vector3.new(math.cos(cartAngle) * 22, 0, math.sin(cartAngle) * 22)
	local outward = Vector3.new(cartAt.X - centre.X, 0, cartAt.Z - centre.Z).Unit
	PeddlerCart.build(folder, CFrame.lookAt(cartAt, cartAt + outward))

	-- An arch over the way in, with the market's name.
	local gate = centre + entrance.Unit * (radius + 2)
	local side = Vector3.new(-entrance.Unit.Z, 0, entrance.Unit.X)
	for _, s in { -1, 1 } do
		cylinder(folder, "ArchPost", 13, 1, gate + side * 7 * s + Vector3.new(0, 6.5, 0), Palette.Walnut, Enum.Material.Wood)
		Village.flowerPatch(folder, gate + side * 9.5 * s, 3, 3, s)
	end
	local arch = part(folder, "ArchSign", Vector3.new(16, 2.4, 0.5), CFrame.lookAt(gate + Vector3.new(0, 12.5, 0), gate + Vector3.new(0, 12.5, 0) + entrance), Palette.Oak, Enum.Material.Wood)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0.3
		gui.Parent = arch
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.Fondamento
		label.TextScaled = true
		label.TextColor3 = Palette.Starlight
		label.Text = "Town Market"
		label.Parent = gui
	end
	Village.bunting(folder, gate + side * 7 + Vector3.new(0, 12, 0), gate - side * 7 + Vector3.new(0, 12, 0), 1)
end

-- The front yard of a cottage (cottage-local coordinates, door facing +Z): a stone path
-- to the lane with flower beds on both sides, a picket fence with a gate, a mailbox,
-- a bench, and trees around the house.
function Village.yardFenceZ(laneZ: number): number
	return laneZ - 14
end

-- How far the yard fence reaches on each side (the garden side is wider).
Village.YardLeft = 22 -- past the cottage's left wall
Village.YardRight = 35 -- past the right wall, to the far side of the garden

function Village.frontYard(parent: Instance, halfW: number, halfD: number, laneZ: number)
	local fenceZ = Village.yardFenceZ(laneZ)
	for i = 0, math.floor((fenceZ - halfD - 2) / 3.2) do
		local z = halfD + 3 + i * 3.2
		local stone = cylinder(parent, "SteppingStone", 0.3, 2.6, Vector3.new(math.sin(i * 0.7) * 1.2, -0.35, z), Palette.Stone, Enum.Material.Slate)
		stone.CanCollide = false
	end
	Village.gravel(parent, CFrame.new(0, 0, (fenceZ + laneZ - 4) / 2), 6, laneZ - fenceZ - 4, 7)
	-- Flower beds along both sides of the path.
	for _, x in { -5.5, 5.5 } do
		for i = 0, 2 do
			local z = halfD + 8 + i * ((fenceZ - halfD - 12) / 2)
			Village.flowerPatch(parent, Vector3.new(x, 0, z), 3.5, 7, i + (if x > 0 then 3 else 0))
		end
	end
	-- Fence along the front with a gate gap for the path.
	local left, right = -halfW - Village.YardLeft, halfW + Village.YardRight
	Village.picketFence(parent, Vector3.new(left, 0, fenceZ), Vector3.new(-3.5, 0, fenceZ))
	Village.picketFence(parent, Vector3.new(3.5, 0, fenceZ), Vector3.new(right, 0, fenceZ))
	-- The left side closes back to the cottage wall (behind where the Tea Room goes);
	-- the garden fence closes the right side (World/BuildBakery).
	local backZ = -2
	Village.picketFence(parent, Vector3.new(left, 0, fenceZ), Vector3.new(left, 0, backZ))
	Village.picketFence(parent, Vector3.new(left, 0, backZ), Vector3.new(-halfW - 0.5, 0, backZ))
	for _, corner in { Vector3.new(left, 0, fenceZ), Vector3.new(left, 0, backZ), Vector3.new(-halfW - 0.5, 0, backZ) } do
		part(parent, "FencePost", Vector3.new(0.8, 3, 0.8), CFrame.new(corner + Vector3.new(0, 1.5, 0)), Palette.Cream, Enum.Material.Wood)
	end
	for _, x in { -3.5, 3.5 } do
		part(parent, "GatePost", Vector3.new(0.8, 3.6, 0.8), CFrame.new(x, 1.8, fenceZ), Palette.Cream, Enum.Material.Wood)
		ghost(ball(parent, "GatePostCap", Vector3.new(1, 1, 1), Vector3.new(x, 3.9, fenceZ), Palette.Cream, Enum.Material.Wood))
	end
	-- Mailbox by the gate.
	part(parent, "MailboxPost", Vector3.new(0.4, 3.4, 0.4), CFrame.new(6, 1.7, fenceZ + 1), Palette.Walnut, Enum.Material.Wood)
	part(parent, "Mailbox", Vector3.new(1.2, 1, 1.8), CFrame.new(6, 3.8, fenceZ + 1), Palette.RoseDeep, Enum.Material.Wood)
	part(parent, "MailFlag", Vector3.new(0.1, 0.8, 0.3), CFrame.new(6.65, 4.2, fenceZ + 1.3), Palette.Starlight)
	Village.bench(parent, CFrame.new(-14, 0, halfD + 9) * CFrame.Angles(0, math.rad(-90), 0))
	-- Trees around the house.
	-- Trees around the house: a mix of kinds, so the yard feels lived in.
	local rng = Random.new(42)
	Village.pine(parent, Vector3.new(-halfW - 20, 0, -halfD + 4), 1.3)
	Village.tree(parent, Vector3.new(halfW + 22, 0, -halfD + 2), 1.1, true)
	Village.birch(parent, Vector3.new(-halfW + 6, 0, -halfD - 18), 1, rng)
	Village.maple(parent, Vector3.new(halfW - 10, 0, -halfD - 20), 1.1, rng)
	Village.appleTree(parent, Vector3.new(-halfW - 18, 0, fenceZ - 8), 1, rng)
	Village.fairyTree(parent, Vector3.new(halfW + 24, 0, fenceZ - 6), 0.9)
	Village.bush(parent, Vector3.new(-halfW - 4, 0, halfD + 6), 1, rng)
	Village.bush(parent, Vector3.new(halfW + 2, 0, halfD + 8), 1.1, rng)
	-- Lanterns either side of the gate.
	Village.pathLantern(parent, Vector3.new(-4.6, 0, fenceZ + 1.5))
	Village.pathLantern(parent, Vector3.new(4.6, 0, fenceZ + 1.5))
end

return Village
