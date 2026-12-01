--!strict
-- Decoration models (Config/Decor), built from parts. Each fits in about a 3 x 3 stud
-- footprint and stands on the floor at one of a cottage's decoration spots, with its
-- front (-Z of the CFrame) facing into the room. Services/Plots places them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))
local Build = require(script.Parent:WaitForChild("Build"))

local Decor = {}

-- Floor spots inside the cottage (cottage-local), away from the counter, the doors,
-- the kitchen nook and the shop furniture.
Decor.SpotPositions = {
	Vector3.new(-20, 0, 20),
	Vector3.new(-12, 0, 20),
	Vector3.new(12, 0, 20),
	Vector3.new(20, 0, 20),
	Vector3.new(18, 0, -6),
	Vector3.new(-16, 0, -8),
}

local function bit(p: BasePart): BasePart
	p.CanCollide = false
	p.CastShadow = true
	return p
end

local function block(m: Model, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): BasePart
	return bit(Build.part(m, name, size, at, color, material or Enum.Material.SmoothPlastic))
end

local function ball(m: Model, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): BasePart
	return bit(Build.ball(m, name, size, at, color, material or Enum.Material.SmoothPlastic))
end

local function cyl(m: Model, name: string, height: number, diameter: number, at: CFrame, color: Color3, material: Enum.Material?): BasePart
	return bit(Build.cylinder(m, name, height, diameter, at, color, material or Enum.Material.SmoothPlastic))
end

type Builder = (m: Model, base: CFrame) -> ()
local builders: { [string]: Builder } = {}

builders.MushroomLamp = function(m, base)
	cyl(m, "Stalk", 3.4, 0.8, base * CFrame.new(0, 1.7, 0), Palette.Frosting)
	local cap = ball(m, "Cap", Vector3.new(3, 1.5, 3), base * CFrame.new(0, 3.6, 0), Palette.Toadstool)
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		ball(m, "Spot", Vector3.new(0.45, 0.2, 0.45), base * CFrame.new(math.cos(a) * 0.95, 3.95, math.sin(a) * 0.95), Palette.Starlight, Enum.Material.Neon)
	end
	ball(m, "Glow", Vector3.new(1.6, 0.4, 1.6), base * CFrame.new(0, 3.05, 0), Palette.FairyWarm, Enum.Material.Neon)
	Build.light(cap, Palette.FairyWarm, 12, 0.9)
end

builders.TeacupTower = function(m, base)
	local colors = { Palette.Rose, Palette.Sage, Palette.Butter, Palette.Lavender, Palette.PinkIcing }
	local y = 0
	for i, color in colors do
		local size = 2.2 - i * 0.22
		local tilt = CFrame.Angles(0, i * 0.7, math.rad((i % 2 - 0.5) * 8))
		local at = base * CFrame.new(math.sin(i) * 0.15, y, 0) * tilt
		cyl(m, "Saucer", 0.12, size + 0.6, at * CFrame.new(0, 0.06, 0), Palette.Frosting)
		cyl(m, "Cup", size * 0.55, size, at * CFrame.new(0, 0.12 + size * 0.275, 0), color)
		cyl(m, "Tea", 0.05, size * 0.85, at * CFrame.new(0, 0.12 + size * 0.55, 0), Palette.Crust)
		block(m, "Handle", Vector3.new(0.15, size * 0.35, 0.4), at * CFrame.new(size / 2 + 0.1, 0.12 + size * 0.3, 0), color)
		y += 0.12 + size * 0.55
	end
end

builders.FlowerCart = function(m, base)
	block(m, "CartBed", Vector3.new(3, 1, 2), base * CFrame.new(0, 1.6, 0), Palette.Oak, Enum.Material.WoodPlanks)
	for _, side in { -1, 1 } do
		local wheel = cyl(m, "Wheel", 0.2, 1.6, base * CFrame.new(-0.6, 0.8, side * 1.1) * CFrame.Angles(math.rad(90), 0, 0), Palette.Walnut, Enum.Material.Wood)
		wheel.Name = "Wheel"
	end
	block(m, "Handle", Vector3.new(1.6, 0.15, 0.15), base * CFrame.new(2.2, 1.9, 0.6) * CFrame.Angles(0, 0, math.rad(-15)), Palette.Walnut, Enum.Material.Wood)
	block(m, "Handle", Vector3.new(1.6, 0.15, 0.15), base * CFrame.new(2.2, 1.9, -0.6) * CFrame.Angles(0, 0, math.rad(-15)), Palette.Walnut, Enum.Material.Wood)
	local colors = { Palette.Rose, Palette.Butter, Palette.Lavender, Palette.RoseDeep, Palette.Frosting }
	for i = 0, 11 do
		local x, z = (i % 4 - 1.5) * 0.7, (i // 4 - 1) * 0.55
		local stemTop = base * CFrame.new(x, 2.6 + (i % 3) * 0.15, z)
		block(m, "Stem", Vector3.new(0.08, 0.6, 0.08), stemTop * CFrame.new(0, -0.3, 0), Palette.Leaf)
		ball(m, "Tulip", Vector3.new(0.35, 0.5, 0.35), stemTop, colors[i % #colors + 1])
	end
end

builders.OwlPerch = function(m, base)
	cyl(m, "Stand", 0.2, 1.6, base * CFrame.new(0, 0.1, 0), Palette.Walnut, Enum.Material.Wood)
	cyl(m, "Pole", 4, 0.3, base * CFrame.new(0, 2.1, 0), Palette.Walnut, Enum.Material.Wood)
	block(m, "Perch", Vector3.new(2.2, 0.25, 0.25), base * CFrame.new(0, 4.1, 0), Palette.Walnut, Enum.Material.Wood)
	local body = base * CFrame.new(0, 4.95, 0)
	local brown = Color3.fromRGB(150, 110, 80)
	ball(m, "Body", Vector3.new(1.3, 1.6, 1.1), body, brown)
	ball(m, "Belly", Vector3.new(0.9, 1.1, 0.4), body * CFrame.new(0, -0.1, -0.4), Palette.Parchment)
	ball(m, "Head", Vector3.new(1.2, 1, 1), body * CFrame.new(0, 1, 0), brown)
	for _, side in { -1, 1 } do
		ball(m, "Eye", Vector3.new(0.4, 0.4, 0.15), body * CFrame.new(side * 0.25, 1.05, -0.48), Palette.Starlight, Enum.Material.Neon)
		ball(m, "Pupil", Vector3.new(0.18, 0.18, 0.1), body * CFrame.new(side * 0.25, 1.05, -0.55), Palette.NightInk)
		block(m, "Tuft", Vector3.new(0.15, 0.4, 0.15), body * CFrame.new(side * 0.4, 1.55, 0) * CFrame.Angles(0, 0, math.rad(side * -20)), brown)
	end
	ball(m, "Beak", Vector3.new(0.18, 0.25, 0.2), body * CFrame.new(0, 0.85, -0.52), Palette.HoneyGlaze)
end

builders.CandyToadstools = function(m, base)
	local caps = { Palette.PinkIcing, Palette.Rose, Palette.Mint }
	for i, color in caps do
		local a = i / 3 * math.pi * 2
		local h = 0.8 + i * 0.5
		local at = base * CFrame.new(math.cos(a) * 0.8, 0, math.sin(a) * 0.8)
		cyl(m, "Stalk", h, 0.35 + i * 0.1, at * CFrame.new(0, h / 2, 0), Palette.Frosting)
		ball(m, "Cap", Vector3.new(1 + i * 0.35, 0.6 + i * 0.15, 1 + i * 0.35), at * CFrame.new(0, h + 0.15, 0), color)
		for j = 0, 3 do
			local ja = j / 4 * math.pi * 2
			ball(m, "Sprinkle", Vector3.new(0.12, 0.08, 0.12), at * CFrame.new(math.cos(ja) * 0.3, h + 0.4 + i * 0.05, math.sin(ja) * 0.3), Palette.Frosting)
		end
	end
end

builders.MoonLantern = function(m, base)
	cyl(m, "Stand", 0.2, 1.4, base * CFrame.new(0, 0.1, 0), Palette.Gilt, Enum.Material.Metal)
	cyl(m, "Pole", 4.6, 0.2, base * CFrame.new(0, 2.4, 0), Palette.Gilt, Enum.Material.Metal)
	block(m, "Arm", Vector3.new(1.2, 0.15, 0.15), base * CFrame.new(0.6, 4.6, 0), Palette.Gilt, Enum.Material.Metal)
	local hang = base * CFrame.new(1.1, 3.6, 0)
	block(m, "Chain", Vector3.new(0.06, 0.8, 0.06), hang * CFrame.new(0, 0.6, 0), Palette.Gilt, Enum.Material.Metal)
	local glass = ball(m, "Glass", Vector3.new(1.2, 1.4, 1.2), hang * CFrame.new(0, -0.4, 0), Palette.Moonglow, Enum.Material.Glass)
	glass.Transparency = 0.5
	-- The crescent inside: a glowing disc with a second, offset disc "biting" it.
	local moon = Build.part(m, "Moon", Vector3.new(0.12, 0.8, 0.8), hang * CFrame.new(0, -0.4, 0) * CFrame.Angles(0, math.rad(90), 0), Palette.Moonglow, Enum.Material.Neon)
	moon.Shape = Enum.PartType.Cylinder
	bit(moon)
	local bite = Build.part(m, "MoonBite", Vector3.new(0.14, 0.7, 0.7), hang * CFrame.new(0.2, -0.3, 0) * CFrame.Angles(0, math.rad(90), 0), Palette.NightInk, Enum.Material.SmoothPlastic)
	bite.Shape = Enum.PartType.Cylinder
	bit(bite)
	Build.light(moon, Palette.Moonglow, 12, 1)
	Build.sparkleEmitter(moon, Palette.Moonglow, 2, "Shimmer")
end

builders.FairyHouse = function(m, base)
	local bark = Color3.fromRGB(122, 88, 62)
	cyl(m, "Stump", 2.4, 2.6, base * CFrame.new(0, 1.2, 0), bark, Enum.Material.Wood)
	cyl(m, "Rings", 0.1, 2.5, base * CFrame.new(0, 2.45, 0), Palette.Oak, Enum.Material.Wood)
	local roof = ball(m, "Roof", Vector3.new(3, 1.6, 3), base * CFrame.new(0, 2.9, 0), Palette.Toadstool)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		ball(m, "RoofSpot", Vector3.new(0.4, 0.15, 0.4), base * CFrame.new(math.cos(a) * 0.9, 3.4, math.sin(a) * 0.9), Palette.Frosting)
	end
	block(m, "Door", Vector3.new(0.7, 1.1, 0.1), base * CFrame.new(0, 0.6, -1.32), Palette.Rose, Enum.Material.Wood)
	ball(m, "DoorKnob", Vector3.new(0.1, 0.1, 0.1), base * CFrame.new(0.2, 0.6, -1.38), Palette.Gilt, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		local window = base * CFrame.Angles(0, side * 0.9, 0) * CFrame.new(0, 1.5, -1.3)
		block(m, "Window", Vector3.new(0.5, 0.5, 0.1), window, Palette.FairyWarm, Enum.Material.Neon)
	end
	Build.light(roof, Palette.FairyWarm, 8, 0.6)
end

builders.StarJar = function(m, base)
	cyl(m, "Table", 0.2, 1.8, base * CFrame.new(0, 2.2, 0), Palette.Walnut, Enum.Material.Wood)
	cyl(m, "Leg", 2.1, 0.3, base * CFrame.new(0, 1.05, 0), Palette.Walnut, Enum.Material.Wood)
	local jar = cyl(m, "Jar", 1.8, 1.3, base * CFrame.new(0, 3.2, 0), Palette.Moonglow, Enum.Material.Glass)
	jar.Transparency = 0.6
	cyl(m, "Lid", 0.25, 1.1, base * CFrame.new(0, 4.2, 0), Palette.Gilt, Enum.Material.Metal)
	block(m, "Ribbon", Vector3.new(1.2, 0.15, 1.2), base * CFrame.new(0, 3.9, 0), Palette.Rose, Enum.Material.Fabric)
	for i = 0, 6 do
		local a = i * 2.3
		ball(m, "Star", Vector3.new(0.22, 0.22, 0.22), base * CFrame.new(math.cos(a) * 0.35, 2.6 + (i % 4) * 0.3, math.sin(a) * 0.35), if i % 2 == 0 then Palette.Starlight else Palette.Moonglow, Enum.Material.Neon)
	end
	Build.light(jar, Palette.Starlight, 10, 0.9)
	Build.sparkleEmitter(jar, Palette.Starlight, 3, "Shimmer")
end

builders.SnowGlobe = function(m, base)
	cyl(m, "Table", 0.2, 1.8, base * CFrame.new(0, 2.2, 0), Palette.Walnut, Enum.Material.Wood)
	cyl(m, "Leg", 2.1, 0.3, base * CFrame.new(0, 1.05, 0), Palette.Walnut, Enum.Material.Wood)
	cyl(m, "GlobeBase", 0.5, 1.5, base * CFrame.new(0, 2.55, 0), Palette.Gilt, Enum.Material.Wood)
	local inside = base * CFrame.new(0, 2.85, 0)
	cyl(m, "Snow", 0.15, 1.3, inside, Palette.Frosting)
	block(m, "TinyHouse", Vector3.new(0.5, 0.4, 0.4), inside * CFrame.new(-0.15, 0.25, 0), Palette.Rose)
	block(m, "TinyRoof", Vector3.new(0.6, 0.12, 0.5), inside * CFrame.new(-0.15, 0.5, 0), Palette.Frosting)
	cyl(m, "TinyTree", 0.6, 0.3, inside * CFrame.new(0.35, 0.35, 0.1), Palette.Leaf)
	local globe = ball(m, "Globe", Vector3.new(1.7, 1.7, 1.7), inside * CFrame.new(0, 0.6, 0), Palette.Moonglow, Enum.Material.Glass)
	globe.Transparency = 0.7
	local snow = Build.sparkleEmitter(globe, Palette.Frosting, 6, "Snowfall")
	snow.Speed = NumberRange.new(0.2, 0.5)
	snow.Acceleration = Vector3.new(0, -0.6, 0)
	snow.Lifetime = NumberRange.new(1.5, 2.5)
end

builders.PumpkinCoach = function(m, base)
	local orange = Color3.fromRGB(232, 140, 52)
	local body = base * CFrame.new(0, 1.7, 0)
	for i = 0, 5 do
		local a = i / 6 * math.pi
		ball(m, "Pumpkin", Vector3.new(2.4, 1.9, 0.9), body * CFrame.Angles(0, a, 0), if i % 2 == 0 then orange else Color3.fromRGB(214, 120, 40))
	end
	cyl(m, "Stem", 0.5, 0.3, body * CFrame.new(0, 1.1, 0), Palette.Leaf)
	block(m, "CoachDoor", Vector3.new(0.7, 0.9, 0.1), body * CFrame.new(0, 0, -1.22), Palette.Gilt, Enum.Material.Metal)
	block(m, "CoachWindow", Vector3.new(0.45, 0.4, 0.1), body * CFrame.new(0, 0.1, -1.28), Palette.FairyWarm, Enum.Material.Neon)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			cyl(m, "Wheel", 0.15, 1, base * CFrame.new(x * 0.9, 0.5, z * 1.1) * CFrame.Angles(math.rad(90), 0, 0), Palette.Gilt, Enum.Material.Metal)
		end
	end
	ball(m, "Curl", Vector3.new(0.5, 0.5, 0.5), body * CFrame.new(0.3, 1.3, 0), Palette.Leaf)
end

-- Builds a decoration standing at `base` (on the floor). Its front faces -Z of `base`.
function Decor.build(id: string, parent: Instance, base: CFrame): Model?
	local builder = builders[id]
	if not builder then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Decor_" .. id
	builder(model, base)
	model.Parent = parent
	return model
end

return Decor
