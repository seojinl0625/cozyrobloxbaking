--!strict
-- Builds the placeholder storybook neighborhood out of plain parts so a fresh, empty
-- place is playable the moment Rojo syncs. One cottage is built (thatched outside, a
-- warm log cabin with fairy lights dangling from the rafters inside, a garden, a
-- wishing well, toadstools and fireflies) and copied onto every plot, so every
-- player's bakery looks exactly the same. Each plot is one player's home and spawn.
--
-- To use real models (Studio or Blender), put a Model named "Bakery" in ServerStorage
-- with its origin (WorldPivot) at the middle of the floor and the front door facing +Z;
-- it is copied onto every plot instead. Stations are found by the "BakeryStation"
-- attribute, so real models only need that attribute on a part (plus a
-- ProximityPrompt). A ParticleEmitter named "Sparkle" on that part puffs when something
-- magical happens there. The owner's mixing pot and clay oven appear at a part with a
-- "KitchenNook" attribute, and a TextLabel named "OwnerName" shows the owner's name.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Palette = require(Config:WaitForChild("Palette"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))

local Build = require(script.Parent:WaitForChild("Build"))
local TreatModels = require(script.Parent:WaitForChild("TreatModels"))
local Village = require(script.Parent:WaitForChild("Village"))
local Rooms = require(script.Parent:WaitForChild("Rooms"))
local Showcase = require(script.Parent:WaitForChild("Showcase"))

local part, ball, cylinder, light = Build.part, Build.ball, Build.cylinder, Build.light
local sparkleEmitter, station, ghost = Build.sparkleEmitter, Build.station, Build.ghost

local ROOM_WIDTH = 60
local ROOM_DEPTH = 48
local WALL_HEIGHT = 16
local ROOF_HEIGHT = 12
local DOOR_WIDTH = 10
local DOOR_HEIGHT = 12

-- Shelf positions along the left wall; the owner's kitchen nook is under the second.
local NOOK_Z = { -12, -1 }

-- Openings in the side walls (z range along the wall, y range). The bay window is
-- always there; the doorways lead to rooms bought in the shop (see Config/Shop) and
-- are closed by a locked door until then.
type Opening = { z0: number, z1: number, y0: number, y1: number, glass: boolean? }
local RIGHT_OPENINGS: { Opening } = {
	{ z0 = -4, z1 = 6, y0 = 0, y1 = 10 }, -- Sunroom doorway
	{ z0 = 10, z1 = 18, y0 = 2.5, y1 = 11 }, -- bay window
}
local LEFT_OPENINGS: { Opening } = {
	{ z0 = 8, z1 = 16, y0 = 0, y1 = 10 }, -- Tea Room doorway
}
-- Glazed windows: x positions on the front wall (either side of the door) and the
-- back wall (either side of the chimney).
local FRONT_WINDOWS = { -14, 14 }
local BACK_WINDOWS = { -10, 10 }
local LOG_DIAMETER = 1.4
local LOG_STEP = 1.3

-- Village layout: a ring of cottages facing the town market (see Constants).
local ROW_OFFSET = Constants.YardDepth -- from a cottage's centre to the ring road
local VILLAGE_RADIUS = Constants.VillageRadius

local BuildBakery = {}

-- A whimsical brass cash register for the counter: a curly moon crest, a little bell,
-- round piano keys, a side crank and a glowing "thank you" window facing the customers.
-- `at` is the middle of the register's base, sitting on the counter top (+Z faces the door).
local function cashRegister(parent: Instance, at: CFrame)
	local model = Instance.new("Model")
	model.Name = "CashRegister"
	model.Parent = parent
	local function bit(p: BasePart): BasePart
		return ghost(p)
	end
	-- Walnut cash drawer with a little brass knob.
	part(model, "Drawer", Vector3.new(3.4, 0.8, 2.4), at * CFrame.new(0, 0.4, 0), Palette.Walnut, Enum.Material.Wood)
	bit(ball(model, "DrawerKnob", Vector3.new(0.3, 0.3, 0.3), at * CFrame.new(0, 0.4, 1.25), Palette.Gilt, Enum.Material.Metal))
	-- Rounded brass body.
	local body = part(model, "Body", Vector3.new(3, 1.7, 1.9), at * CFrame.new(0, 1.65, 0.15), Palette.Gilt, Enum.Material.Metal)
	bit(part(model, "BodyTrim", Vector3.new(3.15, 0.18, 2.05), at * CFrame.new(0, 0.9, 0.15), Palette.HoneyGlaze, Enum.Material.Metal))
	bit(part(model, "BodyTrim", Vector3.new(3.15, 0.18, 2.05), at * CFrame.new(0, 2.45, 0.15), Palette.HoneyGlaze, Enum.Material.Metal))
	-- Slanted key deck on the baker's side, with three rows of round pastel keys.
	local deck = bit(part(model, "KeyDeck", Vector3.new(2.9, 0.2, 1.3), at * CFrame.new(0, 1.35, -1.25) * CFrame.Angles(math.rad(-28), 0, 0), Palette.Cream, Enum.Material.SmoothPlastic))
	local keyColors = { Palette.Rose, Palette.Mint, Palette.Butter, Palette.Lavender }
	for row = 0, 2 do
		for col = 0, 3 do
			local key = deck.CFrame * CFrame.new(-1.05 + col * 0.7, 0.18, -0.4 + row * 0.4)
			bit(cylinder(model, "Key", 0.16, 0.3, key, keyColors[(row + col) % 4 + 1], Enum.Material.SmoothPlastic))
		end
	end
	-- "Thank you" window on top, glowing, facing the customers.
	local window = bit(part(model, "Window", Vector3.new(2.2, 0.8, 0.25), at * CFrame.new(0, 2.95, 0.8), Palette.Butter, Enum.Material.Neon))
	window.Transparency = 0.15
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.Parent = window
	local thanks = Instance.new("TextLabel")
	thanks.BackgroundTransparency = 1
	thanks.Size = UDim2.fromScale(1, 1)
	thanks.Font = Enum.Font.Fondamento
	thanks.TextScaled = true
	thanks.TextColor3 = Palette.Ink
	thanks.Text = "✨ thank you ✨"
	thanks.Parent = gui
	bit(part(model, "WindowFrame", Vector3.new(2.5, 1.05, 0.2), at * CFrame.new(0, 2.95, 0.7), Palette.HoneyGlaze, Enum.Material.Metal))
	-- Curly crest: two gilt scrolls holding a glowing crescent moon.
	for _, side in { -1, 1 } do
		bit(ball(model, "Scroll", Vector3.new(0.55, 0.55, 0.2), at * CFrame.new(side * 1.05, 3.6, 0.7), Palette.Gilt, Enum.Material.Metal))
		bit(ball(model, "ScrollCurl", Vector3.new(0.3, 0.3, 0.22), at * CFrame.new(side * 1.35, 3.35, 0.7), Palette.HoneyGlaze, Enum.Material.Metal))
	end
	local moonAt = at * CFrame.new(0, 3.95, 0.7) * CFrame.Angles(0, math.rad(90), 0)
	local moon = part(model, "Moon", Vector3.new(0.15, 1.1, 1.1), moonAt, Palette.Moonglow, Enum.Material.Neon)
	moon.Shape = Enum.PartType.Cylinder
	bit(moon)
	-- A second disc, offset, carves the moon into a crescent.
	local shade = part(model, "MoonShade", Vector3.new(0.17, 0.95, 0.95), moonAt * CFrame.new(0, 0.12, 0.28), Palette.Gilt, Enum.Material.Metal)
	shade.Shape = Enum.PartType.Cylinder
	bit(shade)
	light(moon, Palette.Moonglow, 7, 0.6)
	-- A tiny star hanging inside the crescent.
	bit(ball(model, "Star", Vector3.new(0.22, 0.22, 0.22), at * CFrame.new(-0.2, 3.85, 0.8), Palette.Starlight, Enum.Material.Neon))
	-- Side crank, the little bell on a curly stalk, and a pot of forget-me-nots.
	bit(cylinder(model, "CrankAxle", 0.6, 0.18, at * CFrame.new(1.75, 1.7, 0.15) * CFrame.Angles(0, 0, math.rad(90)), Palette.HoneyGlaze, Enum.Material.Metal))
	bit(part(model, "CrankArm", Vector3.new(0.15, 1, 0.15), at * CFrame.new(2.05, 1.35, 0.15), Palette.HoneyGlaze, Enum.Material.Metal))
	bit(ball(model, "CrankHandle", Vector3.new(0.35, 0.35, 0.35), at * CFrame.new(2.2, 0.9, 0.15), Palette.Rose, Enum.Material.SmoothPlastic))
	bit(part(model, "BellStalk", Vector3.new(0.1, 0.9, 0.1), at * CFrame.new(-1.9, 0.45, 0.6), Palette.Gilt, Enum.Material.Metal))
	bit(ball(model, "Bell", Vector3.new(0.6, 0.5, 0.6), at * CFrame.new(-1.9, 1, 0.6), Palette.Gilt, Enum.Material.Metal))
	bit(ball(model, "BellButton", Vector3.new(0.18, 0.18, 0.18), at * CFrame.new(-1.9, 1.27, 0.6), Palette.Rose, Enum.Material.SmoothPlastic))
	bit(cylinder(model, "FlowerPot", 0.5, 0.55, at * CFrame.new(1.2, 2.8, -0.35), Palette.Clay, Enum.Material.Slate))
	for i = 0, 4 do
		local angle = i / 5 * math.pi * 2
		bit(ball(model, "ForgetMeNot", Vector3.new(0.2, 0.2, 0.2), at * CFrame.new(1.2 + math.cos(angle) * 0.18, 3.15, -0.35 + math.sin(angle) * 0.18), Palette.Moonglow, Enum.Material.SmoothPlastic))
	end
	model.PrimaryPart = body
	return model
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
	ghost(b)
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

-- A treat on a cake stand under a glass cloche, with a soft glow in its own colour.
local function glowingTreat(parent: Instance, position: Vector3, recipe: Recipes.Recipe)
	cylinder(parent, "CakeStandFoot", 0.5, 0.5, position + Vector3.new(0, -0.05, 0), Palette.Butter, Enum.Material.SmoothPlastic)
	cylinder(parent, "CakeStand", 0.12, 2.4, position + Vector3.new(0, 0.2, 0), Palette.Butter, Enum.Material.SmoothPlastic)
	TreatModels.build(recipe.id, parent, CFrame.new(position + Vector3.new(0, 0.26, 0)) * CFrame.Angles(0, math.rad(20), 0), 0.95)
	local glow = part(parent, "TreatGlow", Vector3.new(0.2, 0.2, 0.2), CFrame.new(position + Vector3.new(0, 1, 0)), recipe.glow)
	glow.Transparency = 1
	ghost(glow)
	light(glow, recipe.glow, 5, 0.6)
	sparkleEmitter(glow, recipe.glow, 1.5)
	local cloche = ball(parent, "Cloche", Vector3.new(2.6, 3, 2.6), position + Vector3.new(0, 0.9, 0), Palette.Moonglow, Enum.Material.Glass)
	cloche.Transparency = 0.75
	ghost(cloche)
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
	-- Chimney above the cabin fireplace, with a wisp of glowing smoke.
	local chimney = part(bakery, "Chimney", Vector3.new(4, 12, 3), CFrame.new(0, WALL_HEIGHT + 7, -halfD + 1.5), Palette.Stone, Enum.Material.Cobblestone)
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
	-- Beams stand clear of every doorway and window.
	for _, x in { -halfW, -21, -8, 8, 21, halfW } do
		part(bakery, "Beam", Vector3.new(1, WALL_HEIGHT, 0.4), CFrame.new(x, y, halfD + 0.7), beam, Enum.Material.Wood)
	end
	for _, z in { -halfD, -12, halfD } do
		part(bakery, "Beam", Vector3.new(0.4, WALL_HEIGHT, 1), CFrame.new(-halfW - 0.7, y, z), beam, Enum.Material.Wood)
		part(bakery, "Beam", Vector3.new(0.4, WALL_HEIGHT, 1), CFrame.new(halfW + 0.7, y, z), beam, Enum.Material.Wood)
	end
	part(bakery, "Rail", Vector3.new(ROOM_WIDTH + 1, 0.8, 0.5), CFrame.new(0, WALL_HEIGHT - 0.5, halfD + 0.7), beam, Enum.Material.Wood)
	-- A flower box under each front window (the windows are cut into the wall).
	for _, x in FRONT_WINDOWS do
		part(bakery, "FlowerBox", Vector3.new(6, 1, 1.2), CFrame.new(x, 5.8, halfD + 1.2), Palette.Sage, Enum.Material.Wood)
		for i = 0, 4 do
			ball(bakery, "BoxFlower", Vector3.new(0.7, 0.7, 0.7), Vector3.new(x - 2.4 + i * 1.2, 6.6, halfD + 1.2), if i % 2 == 0 then Palette.Rose else Palette.Lavender)
		end
	end
	-- The front door stands open and welcoming.
	local door = part(bakery, "Door", Vector3.new(0.6, 11.5, 5), CFrame.new(-DOOR_WIDTH / 2 - 0.6, 5.75, halfD + 3.2), Palette.Rose, Enum.Material.Wood)
	ball(bakery, "Knob", Vector3.new(0.5, 0.5, 0.5), door.Position + Vector3.new(0.5, 0, 1.6), Palette.Gilt, Enum.Material.Metal)
end

local function buildGarden(bakery: Model, origin: Vector3, houseX: number, backZ: number, yardFenceZ: number)
	-- Eight raised beds (as many as the New Garden Bed upgrade allows), a picket fence
	-- and a sign post (the station). Each bed's soil is its own little station: the
	-- crop growing there is drawn on it by Services/Plots (see World/Crops), and E
	-- picks it when it's ripe.
	for row = 0, 1 do
		for col = 0, 3 do
			local index = row * 4 + col + 1
			local center = origin + Vector3.new(col * 7, 0, row * 9)
			part(bakery, "GardenBed", Vector3.new(5, 1.2, 7), CFrame.new(center + Vector3.new(0, 0.1, 0)), Palette.Oak, Enum.Material.WoodPlanks)
			local soil = part(bakery, "Soil", Vector3.new(4.4, 0.4, 6.4), CFrame.new(center + Vector3.new(0, 0.8, 0)), Palette.Soil, Enum.Material.Ground)
			soil.Name = ("GardenBed%d"):format(index)
			soil:SetAttribute("GardenBed", index)
			soil:SetAttribute("CropId", "")
			local prompt = station(soil, "Bed", "Plant a seed", Palette.Moonglow, ("Garden bed %d"):format(index))
			prompt.MaxActivationDistance = 7
			prompt.UIOffset = Vector2.new(0, -20)
			-- What's growing and how long is left, floating over the bed.
			local tag = Instance.new("BillboardGui")
			tag.Name = "GrowTag"
			tag.Size = UDim2.fromOffset(120, 30)
			tag.StudsOffset = Vector3.new(0, 4.2, 0)
			tag.MaxDistance = 45
			tag.LightInfluence = 0
			tag.Enabled = false
			tag.Parent = soil
			local label = Instance.new("TextLabel")
			label.Name = "Text"
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundColor3 = Palette.Butter
			label.BackgroundTransparency = 0.1
			label.Font = Enum.Font.FredokaOne
			label.TextSize = 16
			label.TextColor3 = Palette.Ink
			label.Parent = tag
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = label
		end
	end
	local x0, z0 = origin.X - 4, origin.Z - 5
	local x1, z1 = origin.X + 25, origin.Z + 14
	-- The yard fence on this side leaves the cottage wall behind the Sunroom and bay
	-- window (so it never cuts through them), runs out past the garden and down the
	-- far side to meet the front fence. The garden has its own fence along the back
	-- and front of the beds, with a gap by the sign to walk in.
	local function fence(from: Vector3, to: Vector3)
		Village.picketFence(bakery, from, to)
	end
	fence(Vector3.new(houseX, 0, backZ), Vector3.new(x1, 0, backZ))
	fence(Vector3.new(x1, 0, backZ), Vector3.new(x1, 0, yardFenceZ))
	fence(Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0))
	fence(Vector3.new(x1, 0, z1), Vector3.new(x0 + 6, 0, z1))
	-- Posts where fences meet or end.
	for _, corner in { Vector3.new(houseX, 0, backZ), Vector3.new(x1, 0, backZ), Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0), Vector3.new(x1, 0, z1), Vector3.new(x1, 0, yardFenceZ) } do
		part(bakery, "FencePost", Vector3.new(0.8, 3, 0.8), CFrame.new(corner + Vector3.new(0, 1.5, 0)), Palette.Cream, Enum.Material.Wood)
	end

	local post = part(bakery, "GardenSign", Vector3.new(4, 2.4, 0.4), CFrame.new(x0 + 2.5, 3.6, z1 + 0.4), Palette.Walnut, Enum.Material.Wood)
	part(bakery, "SignPost", Vector3.new(0.5, 3, 0.5), CFrame.new(x0 + 2.5, 1.5, z1 + 0.4), Palette.Walnut, Enum.Material.Wood)
	sign(post, Enum.NormalId.Back, "Garden", { "plant & harvest" }, Palette.Butter)
	Build.quickKey(station(post, "Garden", "Harvest ripe crops", Palette.Moonglow))
end

-- A little chalk sandwich board by the front path that says Open! or Closed for the
-- night (Services/DayNight writes the text). `at` stands it on the ground, facing +Z.
local function openSign(bakery: Model, at: CFrame)
	for _, side in { -1, 1 } do
		local leg = at * CFrame.new(0, 1.7, side * 0.45) * CFrame.Angles(math.rad(side * 12), 0, 0)
		part(bakery, "BoardLeg", Vector3.new(2.6, 3.6, 0.15), leg, Palette.Walnut, Enum.Material.Wood)
	end
	local board = ghost(part(bakery, "OpenBoard", Vector3.new(2.2, 2.6, 0.1), at * CFrame.new(0, 2, 0.84) * CFrame.Angles(math.rad(12), 0, 0), Palette.Chalkboard, Enum.Material.Slate))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.2
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "OpenSignText"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fondamento
	label.TextScaled = true
	label.TextColor3 = Palette.Starlight
	label.Text = "Open!"
	label.Parent = gui
	light(board, Palette.Starlight, 5, 0.4)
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
	e.Rate = 12
	e.Parent = area
end

-- Cabin interior -------------------------------------------------------------------

-- Honey-coloured logs stacked along the inside of every wall, leaving the doorway open.
-- Splits a wall into solid rectangles around its openings: (u0, u1) along the wall,
-- (v0, v1) in height.
local function wallPieces(from: number, to: number, height: number, openings: { Opening }): { { number } }
	local sorted = table.clone(openings)
	table.sort(sorted, function(a, b)
		return a.z0 < b.z0
	end)
	local pieces = {}
	local u = from
	for _, o in sorted do
		if o.z0 > u then
			table.insert(pieces, { u, o.z0, 0, height })
		end
		if o.y0 > 0 then
			table.insert(pieces, { o.z0, o.z1, 0, o.y0 })
		end
		table.insert(pieces, { o.z0, o.z1, o.y1, height })
		u = o.z1
	end
	if u < to then
		table.insert(pieces, { u, to, 0, height })
	end
	return pieces
end

-- One wall of the cottage (cream plaster outside, logs inside) with real openings cut
-- through it, and a dark log frame around each opening. `frame` sits at the middle of
-- the wall at floor level, with X running along the wall and +Z pointing out of the
-- house; an opening's z0/z1 are positions along that X. Frames stick out a little past
-- the plaster on every side so no two faces ever sit in the same plane (that's what
-- made the old openings flicker). Openings marked `glass` get a glazed window.
local function cutWall(bakery: Model, name: string, frame: CFrame, halfLength: number, openings: { Opening })
	local inset = 0.5 + LOG_DIAMETER * 0.4
	for _, piece in wallPieces(-halfLength, halfLength, WALL_HEIGHT, openings) do
		local u0, u1, v0, v1 = piece[1], piece[2], piece[3], piece[4]
		part(bakery, name, Vector3.new(u1 - u0, v1 - v0, 1), frame * CFrame.new((u0 + u1) / 2, (v0 + v1) / 2, 0), Palette.Cream, Enum.Material.Plaster)
		local a, b = math.max(u0, -halfLength + 0.5), math.min(u1, halfLength - 0.5)
		local course = 0
		local y = LOG_DIAMETER / 2
		while y < WALL_HEIGHT and b > a do
			course += 1
			if y - LOG_DIAMETER / 2 >= v0 - 0.01 and y + LOG_DIAMETER / 2 <= v1 + 0.2 then
				local color = if course % 2 == 0 then Palette.Honey else Palette.Oak
				Build.log(bakery, "Log", b - a, LOG_DIAMETER, frame * CFrame.new((a + b) / 2, y, -inset), color)
			end
			y += LOG_STEP
		end
	end
	local depth, out = 2.5, -0.55 -- frames run from in front of the logs to 0.2 past the plaster
	for _, o in openings do
		local height = o.y1 - o.y0
		for _, u in { o.z0 - 0.35, o.z1 + 0.35 } do
			part(bakery, "OpeningPost", Vector3.new(0.9, height, depth), frame * CFrame.new(u, (o.y0 + o.y1) / 2, out), Palette.LogDark, Enum.Material.Wood)
		end
		-- Tall enough to cover the gap up to the next whole log above the opening.
		part(bakery, "OpeningHeader", Vector3.new(o.z1 - o.z0 + 1.8, 1.4, depth + 0.1), frame * CFrame.new((o.z0 + o.z1) / 2, o.y1 + 0.3, out), Palette.LogDark, Enum.Material.Wood)
		if o.y0 > 0 then
			part(bakery, "OpeningSill", Vector3.new(o.z1 - o.z0 + 1.8, 0.4, depth + 0.5), frame * CFrame.new((o.z0 + o.z1) / 2, o.y0, out + 0.2), Palette.LogDark, Enum.Material.Wood)
		end
		if o.glass then
			local mid = frame * CFrame.new((o.z0 + o.z1) / 2, (o.y0 + o.y1) / 2, 0)
			local pane = part(bakery, "WindowGlass", Vector3.new(o.z1 - o.z0 - 0.2, height - 0.6, 0.15), mid, Palette.Moonglow, Enum.Material.Glass)
			pane.Transparency = 0.55
			-- A little cross of glazing bars on both sides of the glass.
			for _, side in { -0.15, 0.15 } do
				ghost(part(bakery, "GlazingBar", Vector3.new(0.2, height - 0.6, 0.12), mid * CFrame.new(0, 0, side), Palette.Frosting, Enum.Material.Wood))
				ghost(part(bakery, "GlazingBar", Vector3.new(o.z1 - o.z0 - 0.2, 0.2, 0.14), mid * CFrame.new(0, 0, side), Palette.Frosting, Enum.Material.Wood))
			end
		end
	end
end

-- Thick log posts in the four inside corners (the log courses are laid by cutWall).
local function logWalls(bakery: Model, halfW: number, halfD: number)
	for _, x in { -halfW + 1.2, halfW - 1.2 } do
		for _, z in { -halfD + 1.2, halfD - 1.2 } do
			cylinder(bakery, "CornerPost", WALL_HEIGHT, 2, Vector3.new(x, WALL_HEIGHT / 2, z), Palette.LogDark, Enum.Material.Wood)
		end
	end
end

-- A little square window high on the back wall, twilight outside, gingham curtains.
local function cabinWindow(bakery: Model, x: number, halfD: number)
	local z = -halfD + 1.9 -- just in front of the log wall
	part(bakery, "WindowSill", Vector3.new(5.4, 0.3, 1.2), CFrame.new(x, 9.1, z + 0.5), Palette.Oak, Enum.Material.Wood)
	for _, side in { -1, 1 } do
		local curtain = part(bakery, "Curtain", Vector3.new(1.3, 4.2, 0.15), CFrame.new(x + side * 2.6, 10.8, z + 0.5), Palette.Gingham, Enum.Material.Fabric)
		ghost(curtain)
	end
	part(bakery, "CurtainRod", Vector3.new(6.6, 0.2, 0.2), CFrame.new(x, 13.1, z + 0.5), Palette.Gilt, Enum.Material.Wood)
	-- A sprig of wildflowers in a jar on the sill.
	local jar = part(bakery, "SillJar", Vector3.new(0.7, 1, 0.7), CFrame.new(x - 1.4, 9.75, z + 0.5), Palette.Moonglow, Enum.Material.Glass)
	jar.Transparency = 0.5
	for i = 0, 2 do
		ball(bakery, "SillFlower", Vector3.new(0.45, 0.45, 0.45), Vector3.new(x - 1.6 + i * 0.2, 10.5 + (i % 2) * 0.3, z + 0.5), if i == 1 then Palette.Lavender else Palette.Rose)
	end
end

-- The heart of the cabin: a stone fireplace with a mantel and the enchantments board.
local function fireplace(bakery: Model, halfD: number)
	local z = -halfD + 2
	part(bakery, "ChimneyBreast", Vector3.new(10, WALL_HEIGHT, 2.6), CFrame.new(0, WALL_HEIGHT / 2, z), Palette.Stone, Enum.Material.Cobblestone)
	part(bakery, "Firebox", Vector3.new(5, 3.6, 0.4), CFrame.new(0, 2.1, z + 1.2), Palette.NightInk, Enum.Material.Slate)
	part(bakery, "Hearthstone", Vector3.new(9, 0.4, 2.4), CFrame.new(0, 0.2, z + 2.4), Palette.Stone, Enum.Material.Slate)
	for i = -1, 1 do
		Build.log(bakery, "FireLog", 2.6, 0.5, CFrame.new(i * 0.6, 0.7, z + 1.5) * CFrame.Angles(0, math.rad(80 + i * 15), 0), Palette.Walnut)
	end
	local fire = ball(bakery, "Fire", Vector3.new(2.8, 2, 0.6), Vector3.new(0, 1.6, z + 1.5), Palette.Ember, Enum.Material.Neon)
	ghost(fire)
	light(fire, Palette.Ember, 18, 1.6)
	sparkleEmitter(fire, Palette.Starlight, 2, "Embers")

	part(bakery, "Mantel", Vector3.new(12, 0.6, 2), CFrame.new(0, 6.2, z + 1.6), Palette.Walnut, Enum.Material.Wood)
	-- A pink bakery tray of cookies on the mantel, like a picture-book shop.
	TreatModels.tray(bakery, CFrame.new(0, 6.5, z + 1.6), { "SugarCookie", "GlazedCookie", "ChocolateChipCookie" }, 0.6)
	for _, x in { -5.4, 5.4 } do
		cylinder(bakery, "Candle", 1, 0.4, Vector3.new(x, 7, z + 1.6), Palette.Butter)
		local flame = ball(bakery, "Flame", Vector3.new(0.25, 0.45, 0.25), Vector3.new(x, 7.7, z + 1.6), Palette.Starlight, Enum.Material.Neon)
		ghost(flame)
	end

	-- A wreath of leaves and berries over the mantel (where a chalk menu used to hang).
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local at = Vector3.new(math.cos(a) * 2, 10 + math.sin(a) * 2, z + 1.6)
		ghost(ball(bakery, "WreathLeaf", Vector3.new(1.1, 1.1, 0.6), at, if i % 2 == 0 then Palette.Leaf else Palette.Moss, Enum.Material.Grass))
		if i % 3 == 0 then
			ghost(ball(bakery, "WreathBerry", Vector3.new(0.4, 0.4, 0.4), at + Vector3.new(0, 0, 0.4), Palette.Berry))
		end
	end
	ghost(part(bakery, "WreathBow", Vector3.new(1.4, 0.8, 0.3), CFrame.new(0, 8, z + 2), Palette.Rose, Enum.Material.Fabric))
end

-- Bundles of dried lavender and roses hung upside down from a rafter.
local function driedFlowers(bakery: Model, top: Vector3, color: Color3)
	Build.strand(bakery, "Twine", top, top - Vector3.new(0, 1.2, 0), 0.08, Palette.Thatch)
	for i = 1, 5 do
		local angle = i * 1.25
		local tip = top - Vector3.new(math.cos(angle) * 0.5, 2.6 + (i % 2) * 0.3, math.sin(angle) * 0.5)
		Build.strand(bakery, "Stem", top - Vector3.new(0, 1.1, 0), tip, 0.1, Palette.SageDark)
		ghost(ball(bakery, "DriedBloom", Vector3.new(0.45, 0.6, 0.45), tip, color, Enum.Material.Fabric))
	end
end

-- Fairy lights: swags of tiny bulbs along every rafter, with strands dangling down.
-- Bulbs are tagged "FairyBulb" so the client can make some of them twinkle.
local FAIRY_COLORS = { Palette.FairyWarm, Palette.FairyWarm, Palette.FairyWarm, Palette.Rose, Palette.FairyWarm, Palette.Lavender, Palette.Starlight }

local function fairyBulb(parent: Instance, position: Vector3, index: number): Part
	local color = FAIRY_COLORS[(index % #FAIRY_COLORS) + 1]
	local b = part(parent, "FairyBulb", Vector3.new(0.32, 0.4, 0.32), CFrame.new(position), color, Enum.Material.Neon)
	b.Shape = Enum.PartType.Ball
	ghost(b)
	CollectionService:AddTag(b, Constants.FairyBulbTag)
	return b
end

local function fairyLights(bakery: Model, halfW: number, rafterZ: { number }, rafterY: number)
	local lights = Instance.new("Folder")
	lights.Name = "FairyLights"
	lights.Parent = bakery
	local spacing = 4
	local bulbIndex = 0
	for r, z in rafterZ do
		local x = -halfW + 3
		local previous: Vector3? = nil
		local strand = 0
		while x <= halfW - 3 do
			strand += 1
			local hook = Vector3.new(x, rafterY, z)
			-- Swag: the wire droops between hooks with a bulb at the low point.
			if previous then
				local low = (previous + hook) / 2 - Vector3.new(0, 0.9, 0)
				Build.strand(lights, "Wire", previous, low, 0.06, Palette.SageDark)
				Build.strand(lights, "Wire", low, hook, 0.06, Palette.SageDark)
				bulbIndex += 1
				fairyBulb(lights, low - Vector3.new(0, 0.2, 0), bulbIndex)
			end
			-- Dangling strand, a different length each time.
			local length = 2.2 + ((strand * 7 + r * 3) % 5) * 0.8
			if z < -13 and x > 8 then
				length = 0.9 -- keep headroom over the reading loft
			end
			local bottom = hook - Vector3.new(0, length, 0)
			Build.strand(lights, "Wire", hook, bottom, 0.05, Palette.SageDark)
			local count = math.floor(length / 0.9)
			for i = 1, count do
				bulbIndex += 1
				local b = fairyBulb(lights, hook - Vector3.new(0, i * (length / count), 0), bulbIndex)
				if i == count and strand % 4 == 2 then
					light(b, Palette.FairyWarm, 11, 0.55)
				end
			end
			previous = hook
			x += spacing
		end
	end
end

local function rafters(bakery: Model, halfW: number, halfD: number): ({ number }, number)
	part(bakery, "Ceiling", Vector3.new(ROOM_WIDTH, 0.2, ROOM_DEPTH), CFrame.new(0, WALL_HEIGHT - 0.15, 0), Palette.LogDark, Enum.Material.WoodPlanks)
	local zs = {}
	local diameter = 1.2
	local y = WALL_HEIGHT - 0.2 - diameter / 2
	local z = -halfD + 6
	while z < halfD - 2 do
		table.insert(zs, z)
		Build.log(bakery, "Rafter", ROOM_WIDTH - 1, diameter, CFrame.new(0, y, z), Palette.LogDark)
		z += 9
	end
	Build.log(bakery, "RidgeBeam", ROOM_DEPTH - 1, diameter, CFrame.new(0, y + 0.1, 0) * CFrame.Angles(0, math.rad(90), 0), Palette.Walnut)
	return zs, y - diameter / 2
end

-- The invisible marker where the owner's mixing pot and clay oven are placed: on the
-- floor against the left wall, facing into the room. Shelves of jars line both walls.
local function kitchenNooks(bakery: Model, halfW: number)
	local wallX = -(halfW - 1.4)
	local z = NOOK_Z[2]
	local marker = part(bakery, "KitchenNook", Vector3.new(1, 0.2, 1), CFrame.lookAt(Vector3.new(wallX, 0.2, z), Vector3.new(0, 0.2, z)), Palette.Oak)
	marker.Transparency = 1
	ghost(marker)
	marker:SetAttribute("KitchenNook", 1)
	-- Shelves of jars along the left wall, and lanterns on both walls.
	for _, shelfZ in NOOK_Z do
		part(bakery, "NookShelf", Vector3.new(1.4, 0.3, 8), CFrame.new(-(halfW - 1.9), 9.2, shelfZ), Palette.Oak, Enum.Material.Wood)
		for j = -1, 1 do
			local jar = part(bakery, "NookJar", Vector3.new(0.8, 1.1, 0.8), CFrame.new(-(halfW - 1.9), 9.9, shelfZ + j * 2.4), if j == 0 then Palette.Rose else Palette.Parchment, Enum.Material.Glass)
			jar.Transparency = 0.45
		end
	end
	for _, lamp in { Vector3.new(-1, 8, -6.5), Vector3.new(-1, 8, 4.5), Vector3.new(1, 8, -8), Vector3.new(1, 8, 8) } do
		bulb(bakery, Vector3.new(lamp.X * (halfW - 1.6), lamp.Y, lamp.Z))
	end
end

-- A sign over the front door that shows whose cottage this is (Services/Plots fills it in).
local function ownerSign(bakery: Model, halfD: number)
	local board = part(bakery, "OwnerSign", Vector3.new(12, 2.6, 0.4), CFrame.new(0, WALL_HEIGHT + 1.6, halfD + 1.4), Palette.Walnut, Enum.Material.Wood)
	for _, x in { -4.5, 4.5 } do
		Build.strand(bakery, "SignChain", Vector3.new(x, WALL_HEIGHT + 2.9, halfD + 1.4), Vector3.new(x, WALL_HEIGHT + 4.2, halfD + 1.4), 0.15, Palette.Gilt, Enum.Material.Metal)
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0.3
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "OwnerName"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fondamento
	label.TextScaled = true
	label.TextColor3 = Palette.Starlight
	label.Text = "An empty cottage"
	label.Parent = gui
end

-- Builds one complete cottage (outside, log cabin inside, garden, well, spawn) around
-- the origin. It isn't parented anywhere: BuildBakery.buildNeighborhood copies it
-- onto every plot.
function BuildBakery.buildCottage(): Model
	local bakery = Instance.new("Model")
	bakery.Name = "Bakery"

	local halfW, halfD = ROOM_WIDTH / 2, ROOM_DEPTH / 2

	-- Floor (the lawn is shared by the whole neighborhood)
	part(bakery, "Floor", Vector3.new(ROOM_WIDTH, 1, ROOM_DEPTH), CFrame.new(0, -0.4, 0), Palette.Oak, Enum.Material.WoodPlanks)

	-- Outside: cream plaster walls and a dark timber frame. Inside: the log cabin.
	-- Front: the doorway and two glazed windows. Back: two small glazed windows.
	local front: { Opening } = { { z0 = -DOOR_WIDTH / 2, z1 = DOOR_WIDTH / 2, y0 = 0, y1 = DOOR_HEIGHT } }
	for _, x in FRONT_WINDOWS do
		table.insert(front, { z0 = x - 2.5, z1 = x + 2.5, y0 = 6.5, y1 = 11.5, glass = true })
	end
	local back: { Opening } = {}
	for _, x in BACK_WINDOWS do
		-- The back wall's X runs the other way (it faces -Z), so flip positions.
		table.insert(back, { z0 = -x - 2, z1 = -x + 2, y0 = 9.25, y1 = 12.75, glass = true })
	end
	local function alongZ(openings: { Opening }, flip: boolean): { Opening }
		local result = {}
		for _, o in openings do
			table.insert(result, if flip then { z0 = -o.z1, z1 = -o.z0, y0 = o.y0, y1 = o.y1, glass = o.glass } else o)
		end
		return result
	end
	cutWall(bakery, "FrontWall", CFrame.new(0, 0, halfD), halfW, front)
	cutWall(bakery, "BackWall", CFrame.new(0, 0, -halfD) * CFrame.Angles(0, math.pi, 0), halfW, back)
	-- Right wall: X runs towards -Z. Left wall: X runs towards +Z.
	cutWall(bakery, "RightWall", CFrame.new(halfW, 0, 0) * CFrame.Angles(0, math.rad(90), 0), halfD, alongZ(RIGHT_OPENINGS, true))
	cutWall(bakery, "LeftWall", CFrame.new(-halfW, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), halfD, alongZ(LEFT_OPENINGS, false))
	timberFrame(bakery, halfW, halfD)
	buildRoof(bakery, halfD)
	ownerSign(bakery, halfD)

	logWalls(bakery, halfW, halfD)
	local rafterZ, rafterBottom = rafters(bakery, halfW, halfD)
	fairyLights(bakery, halfW, rafterZ, rafterBottom)
	fireplace(bakery, halfD)
	cabinWindow(bakery, -10, halfD)
	cabinWindow(bakery, 10, halfD)
	kitchenNooks(bakery, halfW)
	Rooms.build(bakery)
	for index in Showcase.Cases do
		Showcase.build(bakery, CFrame.new(), index) -- Services/Plots shows the ones you own
	end

	-- Braided rugs: a round welcome rug where you appear, and a long one by the counter.
	cylinder(bakery, "WelcomeRug", 0.1, 9, Vector3.new(0, 0.12, 15), Palette.Gingham, Enum.Material.Fabric).CanCollide = false
	cylinder(bakery, "WelcomeRugBorder", 0.08, 10, Vector3.new(0, 0.1, 15), Palette.Sage, Enum.Material.Fabric).CanCollide = false
	part(bakery, "Rug", Vector3.new(16, 0.1, 6), CFrame.new(0, 0.12, -10), Palette.Rose, Enum.Material.Fabric).CanCollide = false

	-- Peddler's pantry (back-left): sage cabinets, open shelves of jars, linen sacks.
	local pantry = part(bakery, "Pantry", Vector3.new(12, 3.6, 3), CFrame.new(-19, 1.8, -halfD + 2.6), Palette.Sage, Enum.Material.Wood)
	part(bakery, "PantryTop", Vector3.new(12.4, 0.4, 3.4), CFrame.new(-19, 3.8, -halfD + 2.6), Palette.Oak, Enum.Material.Wood)
	for row = 0, 1 do
		part(bakery, "PantryShelf", Vector3.new(11, 0.3, 1.4), CFrame.new(-19, 7 + row * 2.6, -halfD + 1.9), Palette.Oak, Enum.Material.Wood)
		for i, color in { Palette.Parchment, Palette.Butter, Palette.Rose, Palette.Sage, Palette.Parchment } do
			local jar = part(bakery, "Jar", Vector3.new(1.1, 1.5, 1.1), CFrame.new(-24.5 + i * 1.9, 7.9 + row * 2.6, -halfD + 1.9), color, Enum.Material.Glass)
			jar.Transparency = 0.5
		end
	end
	for i = 1, 3 do
		part(bakery, "Sack", Vector3.new(1.8, 2.2, 1.8), CFrame.new(-26 + i * 2.2, 1.1, -halfD + 5.6), Palette.Parchment, Enum.Material.Fabric)
	end
	station(pantry, "Pantry", "Buy basics")

	-- Recipe spellbook on a lectern (back-right), glowing pages.
	local lectern = part(bakery, "Lectern", Vector3.new(2, 4, 2), CFrame.new(13, 2, -halfD + 6), Palette.Walnut, Enum.Material.Wood)
	for _, side in { -1, 1 } do
		local page = part(bakery, "Page", Vector3.new(2.2, 0.15, 1.6), CFrame.new(13 + side * 1.05, 4.25, -halfD + 6) * CFrame.Angles(0, 0, math.rad(side * -12)) * CFrame.Angles(math.rad(15), 0, 0), Palette.Parchment, Enum.Material.SmoothPlastic)
		page.CanCollide = false
	end
	light(lectern, Palette.Starlight, 8, 0.8)
	station(lectern, "Recipes", "Open the spellbook")

	-- Planner desk for upgrades (back-right corner, against the wall).
	local desk = part(bakery, "PlannerDesk", Vector3.new(6, 3, 3), CFrame.new(21, 1.5, -halfD + 2.2), Palette.Walnut, Enum.Material.Wood)
	part(bakery, "Blueprints", Vector3.new(2.4, 0.2, 1.8), CFrame.new(21, 3.1, -halfD + 2.2), Palette.Parchment, Enum.Material.SmoothPlastic)
	part(bakery, "Quill", Vector3.new(0.2, 1.4, 0.2), CFrame.new(22.4, 3.7, -halfD + 2.6) * CFrame.Angles(0, 0, math.rad(25)), Palette.Lavender, Enum.Material.SmoothPlastic)
	station(desk, "Upgrades", "Cottage plans")

	-- Shop window counter (middle of the room, gingham skirt facing the door),
	-- with glowing treats under glass.
	local counter = part(bakery, "SellCounter", Vector3.new(16, 3.4, 3), CFrame.new(0, 1.7, 4), Palette.Oak, Enum.Material.Wood)
	part(bakery, "Gingham", Vector3.new(16.2, 2.6, 0.2), CFrame.new(0, 1.4, 5.6), Palette.Gingham, Enum.Material.Fabric)
	for i = 1, 4 do
		glowingTreat(bakery, Vector3.new(-6.5 + (i - 1) * 3, 3.5, 4), Recipes.List[i])
	end
	cashRegister(bakery, CFrame.new(6.1, 3.4, 4))
	station(counter, "Display", "Sell treats")

	-- Greenery and dried flowers hanging from the rafters.
	hangingPlant(bakery, Vector3.new(-halfW + 3, WALL_HEIGHT - 3, -halfD + 3))
	hangingPlant(bakery, Vector3.new(halfW - 3, WALL_HEIGHT - 3, -halfD + 3))
	hangingPlant(bakery, Vector3.new(-halfW + 3, WALL_HEIGHT - 3, halfD - 3))
	hangingPlant(bakery, Vector3.new(halfW - 3, WALL_HEIGHT - 3, halfD - 3))
	for i, z in rafterZ do
		driedFlowers(bakery, Vector3.new(if i % 2 == 0 then -14 else 14, rafterBottom, z), if i % 2 == 0 then Palette.Lavender else Palette.Rose)
	end

	-- Outside: the garden, a front yard down to the lane, toadstools and trees.
	-- (The wishing well is in the town market now.)
	buildGarden(bakery, Vector3.new(halfW + 10, 0, halfD - 6), halfW + 0.5, -11, Village.yardFenceZ(ROW_OFFSET))
	Village.frontYard(bakery, halfW, halfD, ROW_OFFSET)
	openSign(bakery, CFrame.new(7, 0, halfD + 5))
	toadstool(bakery, Vector3.new(-42, 0, 36), 1.6, Palette.Toadstool)
	toadstool(bakery, Vector3.new(-52, 0, -6), 1.1, Palette.RoseDeep)
	toadstool(bakery, Vector3.new(14, 0, 46), 1.3, Palette.Toadstool)
	toadstool(bakery, Vector3.new(-36, 0, -38), 2, Palette.Toadstool)
	toadstool(bakery, Vector3.new(40, 0, -34), 1.4, Palette.RoseDeep)
	glowcaps(bakery, Vector3.new(-22, 0, 32), Palette.Lavender)
	glowcaps(bakery, Vector3.new(16, 0, 38), Color3.fromRGB(150, 255, 200))
	glowcaps(bakery, Vector3.new(-50, 0, 24), Palette.Moonglow)
	glowcaps(bakery, Vector3.new(30, 0, 40), Palette.Lavender)
	bush(bakery, Vector3.new(-halfW - 4, 0, halfD + 3), Palette.Rose)
	bush(bakery, Vector3.new(-halfW - 4, 0, -6), Palette.Lavender)
	bush(bakery, Vector3.new(halfW + 4, 0, -12), Palette.Moonglow)
	bush(bakery, Vector3.new(-12, 0, halfD + 4), Palette.Rose)
	fireflies(bakery)

	-- Players appear on the welcome rug inside the cabin, facing the shop counter.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, 0.2, 15), Vector3.new(0, 0.2, 0))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = bakery

	bakery.WorldPivot = CFrame.new() -- plots are placed relative to the cottage's origin
	return bakery
end

-- Plot origins: two rows of cottages facing each other across a village green, front
-- doors towards the middle. Matches Constants.PlotCount (keep Max Players the same).

-- Cottages stand in a ring around the market, each with its front door (+Z) facing
-- the middle, so the market is a short walk straight out of every front gate.
local function plotCFrames(count: number): { CFrame }
	local result = {}
	for i = 1, count do
		local angle = (i - 1) / count * math.pi * 2
		local position = Vector3.new(math.cos(angle), 0, math.sin(angle)) * VILLAGE_RADIUS
		-- lookAt points -Z at its target, so look away from the market to face +Z in.
		table.insert(result, CFrame.lookAt(position, position * 2))
	end
	return result
end

-- Copies the cottage onto every plot and lays the village: a round green, a ring road
-- joining every front gate (lamps, bunting, flower beds, trees, benches), paths in to
-- the town market in the middle, where the wishing well and the stalls are.
-- Returns the plot models (Plot1, Plot2...).
function BuildBakery.buildNeighborhood(template: Model, count: number): { Model }
	local neighborhood = Instance.new("Folder")
	neighborhood.Name = "Neighborhood"
	local centre = Vector3.zero
	local roadRadius = VILLAGE_RADIUS - ROW_OFFSET

	-- Grass all the way out under the forest, and rolling hills beyond it, so the world
	-- never just stops past the houses.
	local forestInner, forestOuter = VILLAGE_RADIUS + 62, VILLAGE_RADIUS + 190
	cylinder(neighborhood, "Lawn", 1, (forestOuter + 60) * 2, Vector3.new(0, -1, 0), Palette.Moss, Enum.Material.Grass)
	Village.forest(neighborhood, centre, forestInner, forestOuter, 2026)
	local terrain = Workspace.Terrain
	for i = 0, 15 do
		local angle = i / 16 * math.pi * 2 + (i % 3) * 0.1
		local distance = forestOuter + 70 + (i % 4) * 18
		local radius = 70 + (i % 5) * 12
		local at = Vector3.new(math.cos(angle) * distance, -radius * 0.55, math.sin(angle) * distance)
		terrain:FillBall(at, radius, Enum.Material.Grass)
	end

	-- The ring road: 3D gravel all the way round.
	local segments = 32
	local segmentLength = 2 * math.pi * roadRadius / segments + 0.6
	for i = 0, segments - 1 do
		local angle = (i + 0.5) / segments * math.pi * 2
		local at = Vector3.new(math.cos(angle), 0, math.sin(angle)) * roadRadius
		Village.gravel(neighborhood, CFrame.lookAt(at, at + Vector3.new(-math.sin(angle), 0, math.cos(angle))), 10, segmentLength, 100 + i)
	end

	-- Lamps on both sides of the road with bunting between them.
	local lampCount = 18
	local inner, outer = {}, {}
	for i = 0, lampCount - 1 do
		local angle = (i + 0.5) / lampCount * math.pi * 2 -- half a step off, clear of the gate paths
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local a, b = dir * (roadRadius - 7), dir * (roadRadius + 7)
		Village.lampPost(neighborhood, a)
		Village.lampPost(neighborhood, b)
		table.insert(inner, a + Vector3.new(0, 9, 0))
		table.insert(outer, b + Vector3.new(0, 9, 0))
	end
	-- Fairy string lights on the inside of the road, bunting on the outside, and more
	-- string lights across the road between each pair of lamps.
	for i = 1, lampCount do
		local j = i % lampCount + 1
		Village.stringLights(neighborhood, inner[i] - Vector3.new(0, 0.5, 0), inner[j] - Vector3.new(0, 0.5, 0), 2)
		Village.bunting(neighborhood, outer[i], outer[j], 2)
		if i % 3 == 0 then
			Village.stringLights(neighborhood, inner[i], outer[i], 1.2)
		end
	end

	-- A path from each cottage's gate in to the market, and between the paths:
	-- flower beds, a tree and a bench looking towards the well.
	local plotAngle = math.pi * 2 / count
	for i = 0, count - 1 do
		local angle = i * plotAngle
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local from, to = dir * (roadRadius - 5), dir * 37
		local length = (from - to).Magnitude
		Village.gravel(neighborhood, CFrame.lookAt((from + to) / 2, to), 6, length, 200 + i)
		-- Lanterns along the path, alternating sides.
		local side = Vector3.new(-dir.Z, 0, dir.X)
		for step = 1, 3 do
			local along = from:Lerp(to, step / 4)
			Village.pathLantern(neighborhood, along + side * (if step % 2 == 0 then 4.5 else -4.5))
		end
		Village.signpost(neighborhood, dir * (roadRadius - 10) + Vector3.new(-dir.Z, 0, dir.X) * 5, -dir, "Town Market")

		local between = angle + plotAngle / 2
		local mid = Vector3.new(math.cos(between), 0, math.sin(between))
		local rng = Random.new(300 + i)
		Village.fairyTree(neighborhood, mid * (roadRadius - 20), 1)
		Village.flowerPatch(neighborhood, mid * (roadRadius - 32), 8, 4, i)
		Village.bench(neighborhood, CFrame.lookAt(mid * (roadRadius - 13), centre))
		Village.anyTree(neighborhood, mid * (roadRadius + 24), 1.1, rng)
		Village.bush(neighborhood, mid * (roadRadius - 26) + Vector3.new(-mid.Z, 0, mid.X) * 6, 1, rng)
		Village.bush(neighborhood, mid * (roadRadius + 14) + Vector3.new(mid.Z, 0, -mid.X) * 5, 0.9, rng)
	end

	Village.market(neighborhood, centre, Vector3.new(1, 0, 0))

	local plots = {}
	for index, cframe in plotCFrames(count) do
		local plot = template:Clone()
		plot.Name = ("Plot%d"):format(index)
		plot:SetAttribute("Plot", index)
		plot:PivotTo(cframe)
		plot.Parent = neighborhood
		table.insert(plots, plot)
	end
	neighborhood.Parent = Workspace
	return plots
end

-- Lavender twilight outside, warm lamplight inside.
function BuildBakery.applyLighting()
	-- Services/DayNight sets the time of day and eases the colours below day to night.
	Lighting.ClockTime = 7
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
