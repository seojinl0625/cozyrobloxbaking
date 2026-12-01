--!strict
-- Builds a placeholder storybook cottage out of plain parts so a fresh, empty place
-- is playable the moment Rojo syncs: a thatched bakery at the edge of an enchanted
-- wood, with a garden, a wishing well, giant toadstools and fireflies.
--
-- When real models arrive (Studio or Blender), put a Model named "Bakery" in
-- Workspace and this builder will skip itself. Stations are found by the
-- "BakeryStation" attribute, so real models only need that attribute on a part
-- (plus a ProximityPrompt) to hook into the game. A ParticleEmitter named
-- "Sparkle" on that part will puff when something magical happens there.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Palette = require(Config:WaitForChild("Palette"))
local Recipes = require(Config:WaitForChild("Recipes"))

local ROOM_WIDTH = 48
local ROOM_DEPTH = 40
local WALL_HEIGHT = 16
local ROOF_HEIGHT = 12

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

local function ball(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material?): Part
	-- A squashable sphere: a SpecialMesh stretches it to any size.
	local p = part(parent, name, size, CFrame.new(position), color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function cylinder(parent: Instance, name: string, height: number, diameter: number, position: Vector3, color: Color3, material: Enum.Material?): Part
	-- Upright cylinder (Roblox cylinders run along X, so tip it onto its end).
	local p = part(parent, name, Vector3.new(height, diameter, diameter), CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function light(parent: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
end

local function sparkleEmitter(parent: Instance, color: Color3, idleRate: number?)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Speed = NumberRange.new(2, 5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 2, 0)
	e.Rate = idleRate or 0
	e.Parent = parent
end

local function station(target: BasePart, stationId: string, actionText: string, sparkleColor: Color3?)
	target:SetAttribute("BakeryStation", stationId)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StationPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = target
	sparkleEmitter(target, sparkleColor or Palette.Starlight)
end

local function sign(target: BasePart, face: Enum.NormalId, title: string, lines: { string }, textColor: Color3)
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
		l.TextColor3 = textColor
		l.Text = text
		l.Parent = gui
	end

	label(title, 56, Enum.Font.Fondamento)
	for _, line in lines do
		label(line, 30, Enum.Font.Gotham)
	end
end

local function bulb(parent: Instance, position: Vector3)
	local b = part(parent, "Bulb", Vector3.new(0.7, 0.9, 0.7), CFrame.new(position), Palette.Bulb, Enum.Material.Neon)
	b.Shape = Enum.PartType.Ball
	b.CanCollide = false
	light(b, Palette.Bulb, 14, 0.9)
end

local function hangingPlant(parent: Instance, top: Vector3)
	part(parent, "Pot", Vector3.new(1.6, 1.2, 1.6), CFrame.new(top), Palette.Cream, Enum.Material.Plastic)
	for i = 1, 4 do
		local offset = Vector3.new(math.sin(i * 1.7) * 0.6, -1 - i * 0.9, math.cos(i * 2.3) * 0.6)
		local leaf = part(parent, "Vine", Vector3.new(0.8, 1.2, 0.8), CFrame.new(top + offset), Palette.Leaf, Enum.Material.Grass)
		leaf.CanCollide = false
	end
end

-- A giant red-and-cream toadstool, the kind you could shelter under in the rain.
local function toadstool(parent: Instance, base: Vector3, scale: number, capColor: Color3)
	local stemHeight = 6 * scale
	cylinder(parent, "ToadstoolStem", stemHeight, 2 * scale, base + Vector3.new(0, stemHeight / 2, 0), Palette.Cream, Enum.Material.Plaster)
	local capY = stemHeight + 0.6 * scale
	ball(parent, "ToadstoolCap", Vector3.new(8, 4, 8) * scale, base + Vector3.new(0, capY, 0), capColor, Enum.Material.SmoothPlastic)
	for i = 1, 6 do
		local angle = i * math.pi / 3 + scale
		local spot = base + Vector3.new(math.cos(angle) * 2.4 * scale, capY + 1.3 * scale, math.sin(angle) * 2.4 * scale)
		ball(parent, "Spot", Vector3.new(1, 0.5, 1) * scale, spot, Palette.Butter, Enum.Material.SmoothPlastic)
	end
end

-- A cluster of small glowing mushrooms (the glowcaps from the garden).
local function glowcaps(parent: Instance, base: Vector3, color: Color3)
	for i = 1, 3 do
		local offset = Vector3.new(math.cos(i * 2.1) * 1.1, 0, math.sin(i * 2.1) * 1.1)
		local h = 0.8 + i * 0.35
		cylinder(parent, "GlowStem", h, 0.35, base + offset + Vector3.new(0, h / 2, 0), Palette.Cream)
		local cap = ball(parent, "GlowCap", Vector3.new(1.2, 0.6, 1.2), base + offset + Vector3.new(0, h, 0), color, Enum.Material.Neon)
		cap.CanCollide = false
		if i == 2 then
			light(cap, color, 9, 0.8)
		end
	end
end

local function bush(parent: Instance, base: Vector3, flowerColor: Color3)
	for i = 1, 3 do
		local offset = Vector3.new((i - 2) * 1.6, 1.2 + (i % 2) * 0.4, math.sin(i) * 0.6)
		ball(parent, "Bush", Vector3.new(3, 2.6, 3), base + offset, Palette.Leaf, Enum.Material.Grass)
	end
	for i = 1, 5 do
		local offset = Vector3.new(math.cos(i * 1.3) * 2.2, 2.4 + math.sin(i) * 0.4, math.sin(i * 1.3) * 1.2)
		ball(parent, "Flower", Vector3.new(0.5, 0.5, 0.5), base + offset, flowerColor, Enum.Material.SmoothPlastic)
	end
end

-- A little treat on a cake stand with a soft glow in its own colour.
local function glowingTreat(parent: Instance, position: Vector3, recipe: Recipes.Recipe)
	part(parent, "CakeStand", Vector3.new(1.6, 0.2, 1.6), CFrame.new(position), Palette.Butter, Enum.Material.SmoothPlastic)
	local treat = ball(parent, recipe.id, Vector3.new(1.2, 0.8, 1.2), position + Vector3.new(0, 0.5, 0), recipe.glow, Enum.Material.SmoothPlastic)
	light(treat, recipe.glow, 5, 0.6)
	sparkleEmitter(treat, recipe.glow, 1.5)
	local cloche = ball(parent, "Cloche", Vector3.new(1.8, 2, 1.8), position + Vector3.new(0, 0.7, 0), Palette.Moonglow, Enum.Material.Glass)
	cloche.Transparency = 0.7
	cloche.CanCollide = false
end

local function buildRoof(bakery: Model, halfD: number)
	local width = ROOM_WIDTH + 4
	local depth = halfD + 2
	local y = WALL_HEIGHT + ROOF_HEIGHT / 2
	-- A WedgePart is tallest at its +Z (back) side, so the back half points its
	-- tall side to the ridge as-is and the front half is turned around.
	for _, side in { -1, 1 } do
		local roof = Instance.new("WedgePart")
		roof.Name = "Thatch"
		roof.Anchored = true
		roof.Size = Vector3.new(width, ROOF_HEIGHT, depth)
		roof.Color = Palette.Thatch
		roof.Material = Enum.Material.Grass
		local cf = CFrame.new(0, y, side * depth / 2)
		roof.CFrame = if side == 1 then cf * CFrame.Angles(0, math.rad(180), 0) else cf
		roof.Parent = bakery
	end
	part(bakery, "Ridge", Vector3.new(width + 0.4, 1, 1.4), CFrame.new(0, WALL_HEIGHT + ROOF_HEIGHT, 0), Palette.Walnut, Enum.Material.Wood)
	-- Chimney above the hearth oven, with a wisp of glowing smoke.
	local chimney = part(bakery, "Chimney", Vector3.new(3, 10, 3), CFrame.new(-10, WALL_HEIGHT + 6, -halfD + 3), Palette.Stone, Enum.Material.Cobblestone)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Color = ColorSequence.new(Palette.Moonglow, Palette.Lavender)
	smoke.LightEmission = 0.3
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 4) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(4, 6)
	smoke.Speed = NumberRange.new(2, 3)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.Rate = 3
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = chimney
end

local function timberFrame(bakery: Model, halfW: number, halfD: number)
	local beam = Palette.Walnut
	local y = WALL_HEIGHT / 2
	for _, x in { -halfW, -halfW / 2, -5.5, 5.5, halfW / 2, halfW } do
		part(bakery, "Beam", Vector3.new(1, WALL_HEIGHT, 0.4), CFrame.new(x, y, halfD + 0.7), beam, Enum.Material.Wood)
	end
	for _, z in { -halfD, 0, halfD } do
		part(bakery, "Beam", Vector3.new(0.4, WALL_HEIGHT, 1), CFrame.new(-halfW - 0.7, y, z), beam, Enum.Material.Wood)
		part(bakery, "Beam", Vector3.new(0.4, WALL_HEIGHT, 1), CFrame.new(halfW + 0.7, y, z), beam, Enum.Material.Wood)
	end
	part(bakery, "Rail", Vector3.new(ROOM_WIDTH + 1, 0.8, 0.4), CFrame.new(0, WALL_HEIGHT - 0.5, halfD + 0.7), beam, Enum.Material.Wood)
	-- Round windows that glow from inside.
	for _, x in { -14, 14 } do
		local window = part(bakery, "RoundWindow", Vector3.new(0.4, 5, 5), CFrame.new(x, 9, halfD + 0.6) * CFrame.Angles(0, math.rad(90), 0), Palette.Bulb, Enum.Material.Neon)
		window.Shape = Enum.PartType.Cylinder
		window.Transparency = 0.25
		local frame = part(bakery, "WindowFrame", Vector3.new(0.3, 5.8, 5.8), CFrame.new(x, 9, halfD + 0.5) * CFrame.Angles(0, math.rad(90), 0), beam, Enum.Material.Wood)
		frame.Shape = Enum.PartType.Cylinder
		-- Flower box under each window.
		part(bakery, "FlowerBox", Vector3.new(6, 1, 1.2), CFrame.new(x, 5.8, halfD + 1.2), Palette.Sage, Enum.Material.Wood)
		for i = 0, 4 do
			ball(bakery, "BoxFlower", Vector3.new(0.7, 0.7, 0.7), Vector3.new(x - 2.4 + i * 1.2, 6.6, halfD + 1.2), if i % 2 == 0 then Palette.Rose else Palette.Lavender)
		end
	end
	-- The front door stands open and welcoming.
	local door = part(bakery, "Door", Vector3.new(0.6, 9, 5), CFrame.new(-5.2, 4.5, halfD + 3), Palette.Rose, Enum.Material.Wood)
	ball(bakery, "Knob", Vector3.new(0.5, 0.5, 0.5), door.Position + Vector3.new(0.5, 0, 1.6), Palette.Gilt, Enum.Material.Metal)
end

local function buildGarden(bakery: Model, origin: Vector3)
	-- Six raised beds, a picket fence and a sign post (the station).
	for row = 0, 1 do
		for col = 0, 2 do
			local center = origin + Vector3.new(col * 7, 0, row * 9)
			part(bakery, "GardenBed", Vector3.new(5, 1.2, 7), CFrame.new(center + Vector3.new(0, 0.1, 0)), Palette.Oak, Enum.Material.WoodPlanks)
			part(bakery, "Soil", Vector3.new(4.4, 0.4, 6.4), CFrame.new(center + Vector3.new(0, 0.8, 0)), Palette.Soil, Enum.Material.Ground)
			for i = 0, 3 do
				local sprout = center + Vector3.new((i % 2 - 0.5) * 2, 1.5, (i // 2 - 0.5) * 3)
				ball(bakery, "Sprout", Vector3.new(1.2, 1.2, 1.2), sprout, Palette.Moss, Enum.Material.Grass)
				local bloom = ball(bakery, "Bloom", Vector3.new(0.5, 0.5, 0.5), sprout + Vector3.new(0, 0.7, 0), if (row + col + i) % 3 == 0 then Palette.Moonglow else Palette.Rose, Enum.Material.Neon)
				bloom.CanCollide = false
			end
		end
	end
	local x0, z0 = origin.X - 4, origin.Z - 5
	local x1, z1 = origin.X + 18, origin.Z + 14
	local function fence(from: Vector3, to: Vector3)
		local length = (to - from).Magnitude
		local mid = (from + to) / 2
		local cf = CFrame.lookAt(mid, to)
		part(bakery, "FenceRail", Vector3.new(0.3, 0.4, length), cf + Vector3.new(0, 1.8, 0), Palette.Cream, Enum.Material.Wood)
		for i = 0, math.floor(length / 1.5) do
			local p = from:Lerp(to, i / math.floor(length / 1.5))
			part(bakery, "Picket", Vector3.new(0.5, 2.6, 0.3), CFrame.lookAt(p, p + (to - from).Unit) + Vector3.new(0, 1.3, 0), Palette.Cream, Enum.Material.Wood)
		end
	end
	fence(Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0))
	fence(Vector3.new(x1, 0, z0), Vector3.new(x1, 0, z1))
	fence(Vector3.new(x1, 0, z1), Vector3.new(x0 + 6, 0, z1))

	local post = part(bakery, "GardenSign", Vector3.new(4, 2.4, 0.4), CFrame.new(x0 + 2.5, 3.6, z1 + 0.4), Palette.Walnut, Enum.Material.Wood)
	part(bakery, "SignPost", Vector3.new(0.5, 3, 0.5), CFrame.new(x0 + 2.5, 1.5, z1 + 0.4), Palette.Walnut, Enum.Material.Wood)
	sign(post, Enum.NormalId.Back, "Garden", { "plant & harvest" }, Palette.Butter)
	station(post, "Garden", "Tend the garden", Palette.Moonglow)
end

local function buildWishingWell(bakery: Model, base: Vector3)
	local ring = cylinder(bakery, "WellRing", 3, 7, base + Vector3.new(0, 1.5, 0), Palette.Stone, Enum.Material.Cobblestone)
	local water = cylinder(bakery, "WellWater", 0.2, 5.6, base + Vector3.new(0, 2.9, 0), Palette.Lavender, Enum.Material.Neon)
	water.Transparency = 0.2
	light(water, Palette.Lavender, 12, 1.2)
	for _, x in { -3, 3 } do
		part(bakery, "WellPost", Vector3.new(0.6, 6, 0.6), CFrame.new(base + Vector3.new(x, 5, 0)), Palette.Walnut, Enum.Material.Wood)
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
		roof.Parent = bakery
	end
	-- Wish letters floating above the water.
	for i = 1, 3 do
		local angle = i * 2.1
		local letter = part(bakery, "WishLetter", Vector3.new(0.9, 0.1, 0.6), CFrame.new(base + Vector3.new(math.cos(angle) * 1.4, 4 + i * 0.5, math.sin(angle) * 1.4)) * CFrame.Angles(0.3, angle, 0.2), Palette.Parchment, Enum.Material.SmoothPlastic)
		letter.CanCollide = false
	end
	sparkleEmitter(water, Palette.Lavender, 3)
	station(ring, "Wishes", "Read wishes", Palette.Lavender)
end

local function fireflies(bakery: Model)
	local area = part(bakery, "Fireflies", Vector3.new(140, 10, 140), CFrame.new(0, 7, 20), Palette.Starlight)
	area.Transparency = 1
	area.CanCollide = false
	area.CanQuery = false
	area.CanTouch = false
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fireflies"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Color = ColorSequence.new(Palette.Starlight)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new(0.22)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0),
		NumberSequenceKeypoint.new(0.7, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(5, 9)
	e.Speed = NumberRange.new(0.3, 1)
	e.SpreadAngle = Vector2.new(180, 180)
	e.RotSpeed = NumberRange.new(-30, 30)
	e.Rate = 25
	e.Parent = area
end

function BuildBakery.build()
	if Workspace:FindFirstChild("Bakery") then
		return
	end

	local bakery = Instance.new("Model")
	bakery.Name = "Bakery"

	local halfW, halfD = ROOM_WIDTH / 2, ROOM_DEPTH / 2

	-- Floor and grounds
	part(bakery, "Lawn", Vector3.new(220, 1, 220), CFrame.new(0, -1, 0), Palette.Moss, Enum.Material.Grass)
	part(bakery, "Floor", Vector3.new(ROOM_WIDTH, 1, ROOM_DEPTH), CFrame.new(0, -0.4, 0), Palette.Oak, Enum.Material.WoodPlanks)
	part(bakery, "Rug", Vector3.new(14, 0.1, 9), CFrame.new(0, 0.15, 2), Palette.Gingham, Enum.Material.Fabric)
	-- Stepping-stone path from the door into the wood.
	for i = 0, 7 do
		local stone = cylinder(bakery, "SteppingStone", 0.3, 2.6, Vector3.new(math.sin(i * 0.7) * 1.5, -0.35, halfD + 3 + i * 3.2), Palette.Stone, Enum.Material.Slate)
		stone.CanCollide = false
	end

	-- Walls: cream plaster, sage wainscot, dark timber frame outside. Front wall has a doorway.
	local wallY = WALL_HEIGHT / 2
	part(bakery, "BackWall", Vector3.new(ROOM_WIDTH, WALL_HEIGHT, 1), CFrame.new(0, wallY, -halfD), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "LeftWall", Vector3.new(1, WALL_HEIGHT, ROOM_DEPTH), CFrame.new(-halfW, wallY, 0), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "RightWall", Vector3.new(1, WALL_HEIGHT, ROOM_DEPTH), CFrame.new(halfW, wallY, 0), Palette.Cream, Enum.Material.Plaster)
	local sideWidth = (ROOM_WIDTH - 10) / 2
	part(bakery, "FrontWallL", Vector3.new(sideWidth, WALL_HEIGHT, 1), CFrame.new(-halfW + sideWidth / 2, wallY, halfD), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "FrontWallR", Vector3.new(sideWidth, WALL_HEIGHT, 1), CFrame.new(halfW - sideWidth / 2, wallY, halfD), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "DoorLintel", Vector3.new(10, 4, 1), CFrame.new(0, WALL_HEIGHT - 2, halfD), Palette.Cream, Enum.Material.Plaster)
	part(bakery, "Wainscot", Vector3.new(ROOM_WIDTH - 2, 4, 0.3), CFrame.new(0, 2, -halfD + 0.65), Palette.Sage, Enum.Material.Wood)
	timberFrame(bakery, halfW, halfD)
	buildRoof(bakery, halfD)

	-- Hearth oven (back wall): a stone dome with fire inside.
	local oven = part(bakery, "HearthOven", Vector3.new(8, 4, 5), CFrame.new(-10, 2, -halfD + 3), Palette.Stone, Enum.Material.Cobblestone)
	ball(bakery, "HearthDome", Vector3.new(8, 7, 5), Vector3.new(-10, 4, -halfD + 3), Palette.Stone, Enum.Material.Cobblestone)
	local fire = ball(bakery, "HearthFire", Vector3.new(3.4, 2.4, 0.6), Vector3.new(-10, 4.4, -halfD + 5.4), Color3.fromRGB(255, 150, 80), Enum.Material.Neon)
	fire.CanCollide = false
	light(fire, Color3.fromRGB(255, 150, 80), 12, 1.8)
	part(bakery, "PeelRack", Vector3.new(0.3, 5, 0.3), CFrame.new(-4.8, 2.5, -halfD + 1.2) * CFrame.Angles(math.rad(10), 0, 0), Palette.Walnut, Enum.Material.Wood)
	station(oven, "Oven", "Bake")

	-- Counters with sage cabinets (back wall)
	part(bakery, "Cabinets", Vector3.new(14, 3.6, 3.6), CFrame.new(4, 1.8, -halfD + 2.4), Palette.Sage, Enum.Material.Wood)
	part(bakery, "Countertop", Vector3.new(14.4, 0.4, 4), CFrame.new(4, 3.8, -halfD + 2.4), Palette.Oak, Enum.Material.Wood)
	for i, color in { Palette.Lavender, Palette.Rose, Palette.Moonglow } do
		local jar = part(bakery, "GlowJar", Vector3.new(1, 1.4, 1), CFrame.new(-0.5 + i * 2.2, 4.7, -halfD + 2.2), color, Enum.Material.Glass)
		jar.Transparency = 0.4
		light(jar, color, 5, 0.5)
	end

	-- Peddler's cart pantry (left wall): shelves and sacks of basics.
	local pantry = part(bakery, "Pantry", Vector3.new(3, 10, 12), CFrame.new(-halfW + 2, 5, -6), Palette.Oak, Enum.Material.Wood)
	for i, color in { Palette.Parchment, Palette.Butter, Palette.Rose, Palette.Sage, Palette.Parchment } do
		local jar = part(bakery, "Jar", Vector3.new(1.2, 1.6, 1.2), CFrame.new(-halfW + 3.8, 7.8, -10 + i * 1.6), color, Enum.Material.Glass)
		jar.Transparency = 0.5
	end
	for i = 1, 3 do
		part(bakery, "Sack", Vector3.new(1.8, 2.2, 1.8), CFrame.new(-halfW + 4, 1.1, -9 + i * 2.4), Palette.Parchment, Enum.Material.Fabric)
	end
	station(pantry, "Pantry", "Buy basics")

	-- Recipe spellbook on a lectern (right side), glowing pages.
	local lectern = part(bakery, "Lectern", Vector3.new(2, 4, 2), CFrame.new(halfW - 5, 2, -8), Palette.Walnut, Enum.Material.Wood)
	for _, side in { -1, 1 } do
		local page = part(bakery, "Page", Vector3.new(1.6, 0.15, 2.2), CFrame.new(halfW - 5, 4.25, -8 + side * 1.05) * CFrame.Angles(math.rad(side * 12), 0, math.rad(-15)), Palette.Parchment, Enum.Material.SmoothPlastic)
		page.CanCollide = false
	end
	light(lectern, Palette.Starlight, 8, 0.8)
	station(lectern, "Recipes", "Open the spellbook")

	-- Chalkboard of today's enchantments (right wall), from the original moodboard.
	local board = part(bakery, "MenuChalkboard", Vector3.new(0.4, 7, 10), CFrame.new(halfW - 0.8, 8, -8), Palette.Chalkboard, Enum.Material.Slate)
	part(bakery, "BoardFrame", Vector3.new(0.3, 7.6, 10.6), CFrame.new(halfW - 0.6, 8, -8), Palette.Walnut, Enum.Material.Wood)
	sign(board, Enum.NormalId.Left, "Enchantments", { "starberry tartlets", "moonflour loaves" }, Palette.Chalk)

	-- Planner desk for upgrades (right side)
	local desk = part(bakery, "PlannerDesk", Vector3.new(4, 3, 6), CFrame.new(halfW - 4, 1.5, 6), Palette.Walnut, Enum.Material.Wood)
	part(bakery, "Blueprints", Vector3.new(1.8, 0.2, 2.4), CFrame.new(halfW - 4, 3.1, 6), Palette.Parchment, Enum.Material.SmoothPlastic)
	part(bakery, "Quill", Vector3.new(0.2, 1.4, 0.2), CFrame.new(halfW - 3.4, 3.7, 6.8) * CFrame.Angles(0, 0, math.rad(25)), Palette.Lavender, Enum.Material.SmoothPlastic)
	station(desk, "Upgrades", "Cottage plans")

	-- Shop window counter (front, gingham skirt) with glowing treats under glass.
	local counter = part(bakery, "SellCounter", Vector3.new(16, 3.4, 3), CFrame.new(0, 1.7, 9), Palette.Oak, Enum.Material.Wood)
	part(bakery, "Gingham", Vector3.new(16.2, 2.6, 0.2), CFrame.new(0, 1.4, 10.6), Palette.Gingham, Enum.Material.Fabric)
	for i = 1, 4 do
		glowingTreat(bakery, Vector3.new(-6.5 + (i - 1) * 3, 3.5, 9), Recipes.List[i])
	end
	local menu = part(bakery, "MenuBoard", Vector3.new(4, 3, 0.3), CFrame.new(6, 5.4, 9) * CFrame.Angles(math.rad(-12), 0, 0), Palette.Chalkboard, Enum.Material.Slate)
	sign(menu, Enum.NormalId.Back, "Fresh Magic", { "baked tonight" }, Palette.Chalk)
	station(counter, "Display", "Sell treats")

	-- Treat shelf above the counters (back wall)
	part(bakery, "TreatShelf", Vector3.new(12, 0.5, 2), CFrame.new(4, 9, -halfD + 1.5), Palette.Oak, Enum.Material.Wood)
	for i = 0, 3 do
		local recipe = Recipes.List[(i % #Recipes.List) + 5] or Recipes.List[1]
		local treat = ball(bakery, "ShelfTreat", Vector3.new(1.6, 1, 1.2), Vector3.new(-0.5 + i * 3, 9.75, -halfD + 1.5), recipe.glow)
		light(treat, recipe.glow, 4, 0.4)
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

	-- Outside: the enchanted garden, the wishing well and the edge of the wood.
	buildGarden(bakery, Vector3.new(halfW + 10, 0, halfD - 6))
	buildWishingWell(bakery, Vector3.new(-16, 0, halfD + 14))
	toadstool(bakery, Vector3.new(-34, 0, 30), 1.6, Palette.Toadstool)
	toadstool(bakery, Vector3.new(-40, 0, 8), 1.1, Palette.RoseDeep)
	toadstool(bakery, Vector3.new(14, 0, 46), 1.3, Palette.Toadstool)
	toadstool(bakery, Vector3.new(-30, 0, -32), 2, Palette.Toadstool)
	toadstool(bakery, Vector3.new(36, 0, -30), 1.4, Palette.RoseDeep)
	glowcaps(bakery, Vector3.new(-22, 0, 30), Palette.Lavender)
	glowcaps(bakery, Vector3.new(8, 0, 34), Color3.fromRGB(150, 255, 200))
	glowcaps(bakery, Vector3.new(-30, 0, 14), Palette.Moonglow)
	glowcaps(bakery, Vector3.new(30, 0, 40), Palette.Lavender)
	bush(bakery, Vector3.new(-halfW - 4, 0, halfD - 4), Palette.Rose)
	bush(bakery, Vector3.new(-halfW - 4, 0, -6), Palette.Lavender)
	bush(bakery, Vector3.new(halfW + 4, 0, -12), Palette.Moonglow)
	bush(bakery, Vector3.new(-8, 0, halfD + 4), Palette.Rose)
	fireflies(bakery)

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

-- Lavender twilight outside, warm lamplight inside.
function BuildBakery.applyLighting()
	Lighting.ClockTime = 18.9
	Lighting.Brightness = 1.5
	Lighting.Ambient = Color3.fromRGB(112, 96, 110)
	Lighting.OutdoorAmbient = Color3.fromRGB(132, 116, 150)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.3

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Name = "TwilightHaze"
		atmosphere.Density = 0.32
		atmosphere.Offset = 0.1
		atmosphere.Color = Color3.fromRGB(214, 196, 230)
		atmosphere.Decay = Color3.fromRGB(110, 92, 150)
		atmosphere.Glare = 0.2
		atmosphere.Haze = 1.6
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChild("StorybookGrade") then
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "StorybookGrade"
		grade.TintColor = Color3.fromRGB(255, 240, 236)
		grade.Saturation = 0.02
		grade.Contrast = 0.05
		grade.Parent = Lighting
	end
	if not Lighting:FindFirstChild("MagicBloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "MagicBloom"
		bloom.Intensity = 0.7
		bloom.Size = 30
		bloom.Threshold = 1.1
		bloom.Parent = Lighting
	end
end

return BuildBakery
