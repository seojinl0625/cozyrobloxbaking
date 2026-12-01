--!strict
-- Everything outdoors that makes the neighborhood feel lived in: trees, flower beds,
-- picket fences, benches, lamp posts, bunting, a signpost, and the town market at the
-- end of the lane with the wishing well in the middle of the square.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local Build = require(script.Parent:WaitForChild("Build"))
local TreatModels = require(script.Parent:WaitForChild("TreatModels"))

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
function Village.frontYard(parent: Instance, halfW: number, halfD: number, laneZ: number)
	local fenceZ = laneZ - 14
	for i = 0, math.floor((fenceZ - halfD - 2) / 3.2) do
		local z = halfD + 3 + i * 3.2
		local stone = cylinder(parent, "SteppingStone", 0.3, 2.6, Vector3.new(math.sin(i * 0.7) * 1.2, -0.35, z), Palette.Stone, Enum.Material.Slate)
		stone.CanCollide = false
	end
	part(parent, "GatePath", Vector3.new(6, 0.2, laneZ - fenceZ - 4), CFrame.new(0, -0.45, (fenceZ + laneZ - 4) / 2), Palette.Stone, Enum.Material.Cobblestone).CanCollide = false
	-- Flower beds along both sides of the path.
	for _, x in { -5.5, 5.5 } do
		for i = 0, 2 do
			local z = halfD + 8 + i * ((fenceZ - halfD - 12) / 2)
			Village.flowerPatch(parent, Vector3.new(x, 0, z), 3.5, 7, i + (if x > 0 then 3 else 0))
		end
	end
	-- Fence along the front with a gate gap for the path.
	Village.picketFence(parent, Vector3.new(-halfW - 22, 0, fenceZ), Vector3.new(-3.5, 0, fenceZ))
	Village.picketFence(parent, Vector3.new(3.5, 0, fenceZ), Vector3.new(halfW + 22, 0, fenceZ))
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
	Village.tree(parent, Vector3.new(-halfW - 20, 0, -halfD + 4), 1.2)
	Village.tree(parent, Vector3.new(halfW + 22, 0, -halfD + 2), 1.1, true)
	Village.tree(parent, Vector3.new(-halfW + 6, 0, -halfD - 18), 1)
	Village.tree(parent, Vector3.new(halfW - 10, 0, -halfD - 20), 1.3)
	Village.tree(parent, Vector3.new(-halfW - 18, 0, fenceZ - 8), 0.9, true)
	Village.tree(parent, Vector3.new(halfW + 24, 0, fenceZ - 6), 1)
end

return Village
