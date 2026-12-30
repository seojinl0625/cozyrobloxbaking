--!strict
-- The garden crops you can watch grow. Each crop has its own plant, built from parts,
-- in five stages:
--   1 Seeded:    a little mound of turned soil with a marker stick
--   2 Sprout:    a pair of tiny leaves
--   3 Growing:   a young plant, about half size
--   4 Flowering: full size, in bloom
--   5 Ripe:      full size with fruit, and a soft magical shimmer (press E to pick)
-- Services/Plots works out the stage from the time left and rebuilds a bed's plants
-- only when the stage changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))
local Build = require(script.Parent:WaitForChild("Build"))

local Crops = {}

Crops.Stages = 5
Crops.StageNames = { "Seeded", "Sprouting", "Growing", "Flowering", "Ripe" }

-- Four plants per bed, in a 2 x 2 grid on the soil (bed-local offsets).
local PLANT_SPOTS = { Vector3.new(-1.1, 0, -1.6), Vector3.new(1.1, 0, -1.6), Vector3.new(-1.1, 0, 1.6), Vector3.new(1.1, 0, 1.6) }

local LEAF = Palette.Leaf
local LEAF_LIGHT = Color3.fromRGB(122, 168, 84)
local STEM = Color3.fromRGB(96, 128, 62)
local BARK = Color3.fromRGB(110, 78, 54)
local BERRY_RED = Color3.fromRGB(214, 48, 58)
local BEAN_POD = Color3.fromRGB(150, 44, 52)
local COCOA_POD = Color3.fromRGB(226, 150, 52)
local PISTACHIO_SHELL = Color3.fromRGB(226, 206, 168)
local PISTACHIO_HUSK = Color3.fromRGB(214, 140, 150)
local TEA_GREEN = Color3.fromRGB(70, 120, 60)
local TEA_SHOOT = Color3.fromRGB(150, 214, 96)
local PETAL_WHITE = Color3.fromRGB(252, 248, 240)
local POLLEN = Color3.fromRGB(250, 214, 90)

local function bit(p: BasePart): BasePart
	return Build.ghost(p)
end

local function ball(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): BasePart
	return bit(Build.ball(parent, name, size, at, color, material or Enum.Material.SmoothPlastic))
end

local function block(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): BasePart
	return bit(Build.part(parent, name, size, at, color, material or Enum.Material.SmoothPlastic))
end

local function stem(parent: Instance, base: CFrame, height: number, thickness: number, color: Color3): BasePart
	return bit(Build.cylinder(parent, "Stem", height, thickness, base * CFrame.new(0, height / 2, 0), color, Enum.Material.SmoothPlastic))
end

-- A flat leaf tilted outwards at an angle around the stem.
local function leaf(parent: Instance, base: CFrame, angle: number, length: number, tilt: number, color: Color3)
	local at = base * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -length / 2) * CFrame.Angles(math.rad(tilt), 0, 0)
	ball(parent, "Leaf", Vector3.new(length * 0.55, 0.12, length), at, color, Enum.Material.Grass)
end

local function flower(parent: Instance, at: CFrame, size: number, petal: Color3)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		ball(parent, "Petal", Vector3.new(size * 0.5, size * 0.12, size * 0.5), at * CFrame.new(math.cos(a) * size * 0.3, 0, math.sin(a) * size * 0.3), petal)
	end
	ball(parent, "Pollen", Vector3.new(size * 0.3, size * 0.2, size * 0.3), at * CFrame.new(0, size * 0.06, 0), POLLEN, Enum.Material.Neon)
end

-- Stage 1 for every crop: a mound of turned soil and a little painted marker.
local function seeded(parent: Instance, base: CFrame, markerColor: Color3)
	ball(parent, "Mound", Vector3.new(1.2, 0.35, 1.2), base * CFrame.new(0, 0.05, 0), Palette.Soil, Enum.Material.Ground)
	block(parent, "MarkerStick", Vector3.new(0.08, 0.7, 0.08), base * CFrame.new(0.45, 0.35, 0.3), Palette.Oak, Enum.Material.Wood)
	block(parent, "Marker", Vector3.new(0.4, 0.3, 0.06), base * CFrame.new(0.45, 0.75, 0.3), markerColor, Enum.Material.SmoothPlastic)
end

-- Stage 2 for every crop: two tiny seed leaves on a short stem.
local function sprout(parent: Instance, base: CFrame, color: Color3)
	ball(parent, "Mound", Vector3.new(1, 0.25, 1), base, Palette.Soil, Enum.Material.Ground)
	stem(parent, base, 0.45, 0.1, STEM)
	leaf(parent, base * CFrame.new(0, 0.45, 0), 0, 0.5, -20, color)
	leaf(parent, base * CFrame.new(0, 0.45, 0), math.pi, 0.5, -20, color)
end

-- Each crop's own plant for stages 3 to 5. `s` is the plant's scale (0.55 growing, 1 grown).
type PlantBuilder = (parent: Instance, base: CFrame, s: number, stage: number, rng: Random) -> ()
local plants: { [string]: PlantBuilder } = {}

-- Strawberries: a low, spreading clump of toothy leaves; white flowers; then red
-- berries with green caps dangling over the edge of the bed.
plants.Strawberries = function(parent, base, s, stage, rng)
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local h = 0.35 * s + (i % 2) * 0.12 * s
		stem(parent, base * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-30), 0, 0), h, 0.07, STEM)
		leaf(parent, base * CFrame.new(0, h, 0), a, 0.75 * s, -12, if i % 2 == 0 then LEAF else LEAF_LIGHT)
	end
	if stage < 4 then return end
	if stage == 4 then
		for _, angle in {0.5, 2.6} do
			flower(parent, base * CFrame.new(math.cos(angle) * 0.35, 0.55, math.sin(angle) * 0.35), 0.4, PETAL_WHITE)
		end
	end
	-- Pale fruit forms alongside the last flowers. Tilt the caps in towards
	-- the stems and vary the ripe berries without adding parts to a full bed.
	local ripe = stage == 5
	for i = 0, (if ripe then 4 else 1) do
		local angle = i / 5 * math.pi * 2 + 0.3
		local size = if ripe then 0.8 + 0.05 * ((i * 3) % 5) else 0.58
		local tint = if ripe then BERRY_RED:Lerp(Palette.Maroon, i * 0.065)
			else Palette.Sage:Lerp(Palette.Blush, 0.32 + i * 0.5)
		local at = base * CFrame.Angles(0, -angle, 0) * CFrame.new(0.62, 0.43 - 0.2 * size, 0)
			* CFrame.Angles(0, 0, 0.22 + 0.06 * i)
		ball(parent, "Strawberry", Vector3.new(0.35, 0.44, 0.35) * size, at, tint)
		ball(parent, "StrawberryCap", Vector3.new(0.3, 0.08, 0.3) * size, at * CFrame.new(0, 0.2 * size, 0), LEAF_LIGHT, Enum.Material.Grass)
	end
end

-- Red beans: a climbing vine twisting up a bamboo cane; lilac pea flowers; then long
-- dark red pods hanging all down the vine.
plants.RedBeans = function(parent, base, s, stage, _rng)
	local height = 3 * s
	block(parent, "Cane", Vector3.new(0.12, height + 0.4, 0.12), base * CFrame.new(0, (height + 0.4) / 2, 0), Color3.fromRGB(206, 184, 120), Enum.Material.Wood)
	local turns = math.floor(6 * s + 0.5)
	for i = 0, turns do
		local y = 0.3 + i / math.max(turns, 1) * (height - 0.3)
		local a = i * 1.3
		local at = base * CFrame.new(math.cos(a) * 0.18, y, math.sin(a) * 0.18)
		leaf(parent, at, a, 0.55, -5, if i % 2 == 0 then LEAF else LEAF_LIGHT)
		if stage == 4 and i % 2 == 1 then
			ball(parent, "PeaFlower", Vector3.new(0.22, 0.26, 0.22), at * CFrame.new(math.cos(a + 1.5) * 0.25, 0.05, math.sin(a + 1.5) * 0.25), Palette.Lavender)
		elseif stage == 5 and i % 2 == 1 then
			local pod = at * CFrame.new(math.cos(a + 1.5) * 0.3, -0.25, math.sin(a + 1.5) * 0.3) * CFrame.Angles(0, 0, math.rad(12))
			ball(parent, "BeanPod", Vector3.new(0.18, 0.75, 0.24), pod, BEAN_POD)
		end
	end
	ball(parent, "VineTip", Vector3.new(0.3, 0.3, 0.3), base * CFrame.new(0, height + 0.25, 0), LEAF_LIGHT, Enum.Material.Grass)
end

-- Cocoa: a little tree with a forked trunk and a broad dark canopy; tiny pink
-- flowers on the trunk; then big ridged golden pods growing straight off the trunk.
plants.Cocoa = function(parent, base, s, stage, _rng)
	local trunk = 2.2 * s
	stem(parent, base, trunk, 0.32 * s, BARK)
	for _, side in { -1, 1 } do
		bit(Build.cylinder(parent, "Branch", 0.9 * s, 0.16 * s, base * CFrame.new(side * 0.25 * s, trunk + 0.25 * s, 0) * CFrame.Angles(0, 0, math.rad(side * -35)), BARK, Enum.Material.Wood))
	end
	local crown = base * CFrame.new(0, trunk + 0.75 * s, 0)
	ball(parent, "Canopy", Vector3.new(1.9, 1.1, 1.9) * s, crown, Color3.fromRGB(58, 96, 50), Enum.Material.Grass)
	ball(parent, "CanopyTop", Vector3.new(1.3, 0.8, 1.3) * s, crown * CFrame.new(0.2 * s, 0.45 * s, -0.1 * s), Color3.fromRGB(86, 120, 56), Enum.Material.Grass)
	if stage == 4 then
		for i = 0, 5 do
			local a = i * 1.1
			ball(parent, "CocoaFlower", Vector3.new(0.12, 0.12, 0.12), base * CFrame.new(math.cos(a) * 0.17, 0.6 + i * 0.25, math.sin(a) * 0.17), Palette.Rose, Enum.Material.Neon)
		end
	elseif stage == 5 then
		for i = 0, 2 do
			local a = i / 3 * math.pi * 2
			local at = base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.8 + i * 0.4, -0.3) * CFrame.Angles(math.rad(-15), 0, 0)
			ball(parent, "CocoaPod", Vector3.new(0.38, 0.75, 0.38), at, if i == 1 then Color3.fromRGB(196, 92, 52) else COCOA_POD)
			for r = 0, 2 do
				local ra = r / 3 * math.pi * 2
				ball(parent, "PodRidge", Vector3.new(0.07, 0.62, 0.07), at * CFrame.new(math.cos(ra) * 0.17, 0, math.sin(ra) * 0.17), Palette.HoneyGlaze)
			end
		end
	end
end

-- Pistachios: a slim tree with a silvery grey-green, slightly airy canopy; reddish
-- catkins; then bunches of rosy husked nuts with a few cream shells split open.
plants.Pistachios = function(parent, base, s, stage, rng)
	local trunk = 1.9 * s
	stem(parent, base * CFrame.Angles(0, 0, math.rad(6)), trunk, 0.24 * s, Color3.fromRGB(140, 120, 104))
	local crown = base * CFrame.new(0.1 * s, trunk + 0.6 * s, 0)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		local at = crown * CFrame.new(math.cos(a) * 0.55 * s, rng:NextNumber(-0.1, 0.25) * s, math.sin(a) * 0.55 * s)
		ball(parent, "Canopy", Vector3.new(0.95, 0.7, 0.95) * s, at, if i % 2 == 0 then Color3.fromRGB(140, 160, 116) else Color3.fromRGB(116, 140, 96), Enum.Material.Grass)
	end
	ball(parent, "CanopyTop", Vector3.new(1, 0.8, 1) * s, crown * CFrame.new(0, 0.4 * s, 0), Color3.fromRGB(150, 172, 124), Enum.Material.Grass)
	if stage == 4 then
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2 + 0.4
			ball(parent, "Catkin", Vector3.new(0.14, 0.45, 0.14), crown * CFrame.new(math.cos(a) * 0.9 * s, -0.35 * s, math.sin(a) * 0.9 * s), Palette.RoseDeep)
		end
	elseif stage == 5 then
		for cluster = 0, 3 do
			local a = cluster / 4 * math.pi * 2 + 0.4
			local at = crown * CFrame.new(math.cos(a) * 0.85 * s, -0.45 * s, math.sin(a) * 0.85 * s)
			for n = 0, 4 do
				local na = n / 5 * math.pi * 2
				local color = if n == 0 then PISTACHIO_SHELL else PISTACHIO_HUSK
				ball(parent, "Pistachio", Vector3.new(0.16, 0.22, 0.16), at * CFrame.new(math.cos(na) * 0.12, -n * 0.05, math.sin(na) * 0.12), color)
			end
			if cluster % 2 == 0 then
				ball(parent, "PistachioKernel", Vector3.new(0.08, 0.12, 0.08), at * CFrame.new(0.13, 0.02, 0), Color3.fromRGB(150, 196, 86), Enum.Material.Neon)
			end
		end
	end
end

-- Matcha: a round, dense, clipped tea bush; small white tea flowers with gold centres;
-- then bright new leaf shoots all over the top, ready to pick.
plants.Matcha = function(parent, base, s, stage, _rng)
	local bush = base * CFrame.new(0, 0.55 * s, 0)
	ball(parent, "TeaBush", Vector3.new(1.7, 1.15, 1.7) * s, bush, TEA_GREEN, Enum.Material.Grass)
	ball(parent, "TeaBushTop", Vector3.new(1.35, 0.8, 1.35) * s, bush * CFrame.new(0, 0.35 * s, 0), Color3.fromRGB(84, 136, 66), Enum.Material.Grass)
	stem(parent, base, 0.2, 0.18 * s, BARK)
	if stage == 4 then
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2 + 0.3
			flower(parent, bush * CFrame.new(math.cos(a) * 0.75 * s, 0.15 * s, math.sin(a) * 0.75 * s), 0.3, PETAL_WHITE)
		end
	elseif stage == 5 then
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			local r = if i % 2 == 0 then 0.5 else 0.25
			local at = bush * CFrame.new(math.cos(a) * r * s, 0.72 * s, math.sin(a) * r * s) * CFrame.Angles(math.rad(-15), a, 0)
			ball(parent, "TeaShoot", Vector3.new(0.14, 0.4, 0.22), at, TEA_SHOOT, Enum.Material.Neon)
		end
	end
end

local MARKER_COLORS: { [string]: Color3 } = {
	Strawberries = BERRY_RED,
	RedBeans = BEAN_POD,
	Cocoa = COCOA_POD,
	Pistachios = Color3.fromRGB(150, 196, 86),
	Matcha = TEA_SHOOT,
}

-- Builds one bed's plants. `soilTop` is the centre of the soil's top surface.
function Crops.build(cropId: string, stage: number, parent: Instance, soilTop: CFrame): Model
	local model = Instance.new("Model")
	model.Name = ("%s_%s"):format(cropId, Crops.StageNames[stage] or "Growing")
	local rng = Random.new(#cropId * 31 + stage) -- same look every time for the same stage
	local plant = plants[cropId]
	for i, spot in PLANT_SPOTS do
		local base = soilTop * CFrame.new(spot) * CFrame.Angles(0, (i - 1) * 1.7, 0)
		if stage <= 1 or not plant then
			seeded(model, base, MARKER_COLORS[cropId] or Palette.Rose)
		elseif stage == 2 then
			sprout(model, base, LEAF_LIGHT)
		else
			plant(model, base, if stage == 3 then 0.55 else 1, stage, rng)
		end
	end
	if stage >= Crops.Stages then
		-- A gentle shimmer says "ready to pick".
		local shimmer = block(model, "RipeShimmer", Vector3.new(4.2, 0.2, 6), soilTop * CFrame.new(0, 0.4, 0), Palette.Starlight)
		shimmer.Transparency = 1
		Build.sparkleEmitter(shimmer, Palette.Starlight, 3, "RipeSparkle")
	end
	model.Parent = parent
	return model
end

-- Which stage a crop is at, from how much of its growing time has passed (0 to 1).
function Crops.stageFor(progress: number): number
	if progress >= 1 then
		return 5
	elseif progress >= 0.7 then
		return 4
	elseif progress >= 0.4 then
		return 3
	elseif progress >= 0.15 then
		return 2
	end
	return 1
end

return Crops
