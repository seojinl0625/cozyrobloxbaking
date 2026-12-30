--!strict
-- The parts of the cottage that make it more than a box: a bay window with a seat,
-- plus everything sold in the shop (Config/Shop). Shop furniture and rooms are built
-- into every cottage and start hidden; Services/Plots shows the ones the owner has
-- bought. Rooms behind a doorway get a locked door ("Locked_<id>") until then.
--
-- Coordinates are cottage-local: door facing +Z, floor at y = 0, walls at x = +-30,
-- back wall at z = -24 (see BuildBakery).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Config"):WaitForChild("Palette"))
local Ornaments = require(Shared:WaitForChild("Ornaments"))
local Shop = require(Shared:WaitForChild("Config"):WaitForChild("Shop"))
local Constants = require(Shared:WaitForChild("Constants"))

local Build = require(script.Parent:WaitForChild("Build"))

local part, ball, cylinder, light, ghost = Build.part, Build.ball, Build.cylinder, Build.light, Build.ghost

local Rooms = {}

local GLASS = Palette.Moonglow
local FRAME = Palette.Frosting

local function glassPane(parent: Instance, from: Vector3, to: Vector3, y0: number, y1: number)
	local length = (to - from).Magnitude
	local mid = (from + to) / 2
	local pane = part(parent, "Glass", Vector3.new(0.15, y1 - y0, length), CFrame.lookAt(Vector3.new(mid.X, (y0 + y1) / 2, mid.Z), Vector3.new(to.X, (y0 + y1) / 2, to.Z)) * CFrame.Angles(0, math.rad(90), 0), GLASS, Enum.Material.Glass)
	pane.Transparency = 0.6
	return pane
end

local function pottedPlant(parent: Instance, base: Vector3, scale: number)
	cylinder(parent, "PlantPot", 1.4 * scale, 1.6 * scale, base + Vector3.new(0, 0.7 * scale, 0), Palette.Clay, Enum.Material.Plaster)
	for i = 0, 3 do
		local offset = Vector3.new(math.cos(i * 1.7) * 0.5, 2 + i * 0.5, math.sin(i * 1.7) * 0.5) * scale
		ghost(ball(parent, "Leaves", Vector3.new(1.6, 1.4, 1.6) * scale, base + offset, if i % 2 == 0 then Palette.Leaf else Palette.Moss, Enum.Material.Grass))
	end
end

local function chair(parent: Instance, cframe: CFrame, color: Color3)
	part(parent, "ChairSeat", Vector3.new(1.8, 0.3, 1.8), cframe * CFrame.new(0, 1.7, 0), Palette.Oak, Enum.Material.Wood)
	part(parent, "ChairCushion", Vector3.new(1.6, 0.2, 1.6), cframe * CFrame.new(0, 1.95, 0), color, Enum.Material.Fabric)
	part(parent, "ChairBack", Vector3.new(1.8, 2, 0.25), cframe * CFrame.new(0, 2.9, 0.8), Palette.Oak, Enum.Material.Wood)
	for _, x in { -0.75, 0.75 } do
		for _, z in { -0.75, 0.75 } do
			part(parent, "ChairLeg", Vector3.new(0.25, 1.6, 0.25), cframe * CFrame.new(x, 0.8, z), Palette.Walnut, Enum.Material.Wood)
		end
	end
end

local function roundTable(parent: Instance, base: Vector3, diameter: number, cloth: Color3?)
	cylinder(parent, "TableLeg", 2.6, 0.5, base + Vector3.new(0, 1.3, 0), Palette.Walnut, Enum.Material.Wood)
	cylinder(parent, "TableTop", 0.3, diameter, base + Vector3.new(0, 2.75, 0), Palette.Oak, Enum.Material.Wood)
	if cloth then
		cylinder(parent, "TableCloth", 0.08, diameter * 0.8, base + Vector3.new(0, 2.94, 0), cloth, Enum.Material.Fabric)
	end
end

local function teapot(parent: Instance, base: Vector3, color: Color3)
	ball(parent, "Teapot", Vector3.new(1, 0.85, 1), base + Vector3.new(0, 0.45, 0), color)
	cylinder(parent, "TeapotLid", 0.15, 0.5, base + Vector3.new(0, 0.9, 0), color)
	part(parent, "Spout", Vector3.new(0.2, 0.2, 0.6), CFrame.new(base + Vector3.new(0.55, 0.55, 0)) * CFrame.Angles(math.rad(40), math.rad(90), 0), color)
end

local function lockedDoor(parent: Instance, id: string, cframe: CFrame, width: number, height: number)
	local item = Shop.ById[id]
	local model = Instance.new("Model")
	model.Name = "Locked_" .. id
	model:SetAttribute("LockFor", id)
	model.Parent = parent
	local door = part(model, "LockedDoor", Vector3.new(0.5, height, width), cframe * CFrame.new(0, height / 2, 0), Palette.Walnut, Enum.Material.WoodPlanks)
	for _, z in { -width / 4, width / 4 } do
		part(model, "DoorBrace", Vector3.new(0.6, 0.5, width / 2 - 0.4), cframe * CFrame.new(0, height * 0.3, z), Palette.LogDark, Enum.Material.Wood)
	end
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 25
		gui.LightInfluence = 0.5
		gui.Parent = door
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.45)
		label.Size = UDim2.fromScale(0.9, 0.3)
		label.TextScaled = true
		Ornaments.letters(label, 2)
		label.Text = ("🔒 %s\n%d %s"):format(if item then item.name else id, if item then item.price else 0, Constants.CurrencyIcon)
		label.Parent = gui
	end
	local prompt = Build.station(door, "Shop", "Expand the cottage", Palette.Starlight, if item then item.name else id)
	prompt.MaxActivationDistance = 12
end

local function itemModel(parent: Instance, id: string): Model
	local model = Instance.new("Model")
	model.Name = id
	model:SetAttribute("ShopItem", id)
	model.Parent = parent
	return model
end

-- Always there ----------------------------------------------------------------------

-- A bay window bulging out of the right wall with a cushioned window seat.
function Rooms.bayWindow(parent: Instance)
	local z0, z1 = 10, 18
	local mid = (z0 + z1) / 2
	part(parent, "BaySeatBase", Vector3.new(3.3, 2.4, z1 - z0 - 0.3), CFrame.new(32.35, 1.2, mid), Palette.Cream, Enum.Material.Plaster)
	part(parent, "BaySeat", Vector3.new(3.6, 0.3, z1 - z0 - 0.2), CFrame.new(32, 2.6, mid), Palette.Oak, Enum.Material.Wood)
	part(parent, "BayCushion", Vector3.new(3.2, 0.5, z1 - z0 - 0.8), CFrame.new(32, 3, mid), Palette.Gingham, Enum.Material.Fabric)
	ball(parent, "Pillow", Vector3.new(0.8, 1.4, 1.4), Vector3.new(33.3, 3.8, z0 + 1.5), Palette.Rose, Enum.Material.Fabric)
	ball(parent, "Pillow", Vector3.new(0.8, 1.4, 1.4), Vector3.new(33.3, 3.8, z1 - 1.5), Palette.Lavender, Enum.Material.Fabric)
	local a, b, c, d = Vector3.new(30.5, 0, z0), Vector3.new(34, 0, z0 + 1.5), Vector3.new(34, 0, z1 - 1.5), Vector3.new(30.5, 0, z1)
	glassPane(parent, a, b, 2.5, 11)
	glassPane(parent, b, c, 2.5, 11)
	glassPane(parent, c, d, 2.5, 11)
	-- A post at every corner, the two against the wall too, so each pane sits in a frame.
	for _, corner in { a + Vector3.new(0.2, 0, 0.3), b, c, d + Vector3.new(0.2, 0, -0.3) } do
		part(parent, "BayMullion", Vector3.new(0.35, 8.5, 0.35), CFrame.new(corner.X, 6.75, corner.Z), FRAME, Enum.Material.Wood)
	end
	part(parent, "BayRoof", Vector3.new(4.4, 0.6, z1 - z0 + 0.8), CFrame.new(32.3, 11.35, mid), Palette.Walnut, Enum.Material.Wood)
	pottedPlant(parent, Vector3.new(32.6, 2.9, mid), 0.45)
end

-- An inglenook: little stone benches either side of the fireplace.
function Rooms.inglenook(parent: Instance)
	for _, x in { -6.8, 6.8 } do
		part(parent, "HearthBench", Vector3.new(3, 1.6, 2.4), CFrame.new(x, 0.8, -21.2), Palette.Stone, Enum.Material.Cobblestone)
		part(parent, "BenchCushion", Vector3.new(2.6, 0.3, 2), CFrame.new(x, 1.75, -21.2), Palette.RoseDeep, Enum.Material.Fabric)
	end
end

-- Furniture -------------------------------------------------------------------------

local furniture: { [string]: (Model) -> () } = {}

function furniture.SleepyCat(m)
	local base = Vector3.new(7.2, 0, -17.6)
	cylinder(m, "Basket", 0.8, 2.6, base + Vector3.new(0, 0.4, 0), Palette.Thatch, Enum.Material.Fabric)
	cylinder(m, "Cushion", 0.3, 2.2, base + Vector3.new(0, 0.85, 0), Palette.Rose, Enum.Material.Fabric)
	ghost(cylinder(m, "BasketRim", 0.13, 2.72, base + Vector3.new(0, 0.78, 0), Palette.Oak, Enum.Material.Wood))
	local ginger = Color3.fromRGB(232, 150, 80)
	-- Face the open room. The paws rest on the cushion just below the nose.
	local head = base + Vector3.new(0.62, 1.46, 0.27)
	local cream = Color3.fromRGB(255, 228, 189)
	ghost(ball(m, "CatBody", Vector3.new(1.65, 0.93, 1.2), base + Vector3.new(-0.2, 1.39, -0.1), ginger))
	ghost(ball(m, "CatHead", Vector3.new(0.91, 0.79, 0.82), head, ginger))
	for _, side in {-1, 1} do
		local ear = Instance.new("WedgePart")
		ear.Name = "CatEar"
		ear.Anchored = true
		ear.Size = Vector3.new(0.15, 0.31, 0.27)
		ear.CFrame = CFrame.new(head + Vector3.new(side * 0.25, 0.31, 0))
			* CFrame.Angles(0, math.rad(side * 90), 0)
		ear.Color = ginger
		ghost(ear)
		ear.Parent = m
		ghost(ball(m, "SleepingEye", Vector3.new(0.16, 0.04, 0.055),
			CFrame.new(head + Vector3.new(side * 0.17, 0.02, 0.379)) * CFrame.Angles(0, side * 0.35, 0), Palette.Walnut))
		ghost(ball(m, "CatCheek", Vector3.new(0.21, 0.16, 0.13), head + Vector3.new(side * 0.08, -0.11, 0.38), cream))
		ghost(ball(m, "CatPaw", Vector3.new(0.24, 0.19, 0.36), head + Vector3.new(side * 0.13, -0.4, 0.36), cream))
	end
	ghost(ball(m, "CatNose", Vector3.new(0.11, 0.075, 0.065), head + Vector3.new(0, -0.067, 0.443), Palette.RoseDeep))
	ghost(ball(m, "CatTail", Vector3.new(0.32, 0.27, 0.93),
		CFrame.new(base + Vector3.new(-0.79, 1.18, 0.26)) * CFrame.Angles(0, 0.41, 0), ginger))
	ghost(ball(m, "CurledTail", Vector3.new(0.91, 0.26, 0.3), base + Vector3.new(-0.31, 1.16, 0.67), ginger))
	ghost(ball(m, "TailTip", Vector3.new(0.32, 0.25, 0.28), base + Vector3.new(0.09, 1.16, 0.67), cream))
end

function furniture.LemonTree(m)
	local base = Vector3.new(-25.5, 0, 19)
	cylinder(m, "Pot", 2, 2.6, base + Vector3.new(0, 1, 0), Palette.Clay, Enum.Material.Plaster)
	cylinder(m, "Trunk", 3.5, 0.4, base + Vector3.new(0, 3.75, 0), Palette.Walnut, Enum.Material.Wood)
	ball(m, "Leaves", Vector3.new(3.6, 3, 3.6), base + Vector3.new(0, 6.2, 0), Palette.Leaf, Enum.Material.Grass)
	for i = 1, 7 do
		local angle = i * 2.399
		ghost(ball(m, "Lemon", Vector3.new(0.45, 0.55, 0.45), base + Vector3.new(math.cos(angle) * 1.5, 5.6 + (i % 3) * 0.5, math.sin(angle) * 1.5), Palette.Starlight))
	end
end

function furniture.Armchair(m)
	local at = CFrame.lookAt(Vector3.new(-9.5, 0, -14.5), Vector3.new(-2, 0, -19))
	part(m, "ArmchairBase", Vector3.new(3.4, 1.6, 3), at * CFrame.new(0, 0.8, 0), Palette.RoseDeep, Enum.Material.Fabric)
	part(m, "ArmchairSeat", Vector3.new(2.6, 0.5, 2.6), at * CFrame.new(0, 1.85, -0.1), Palette.Rose, Enum.Material.Fabric)
	part(m, "ArmchairBack", Vector3.new(3.4, 3, 0.8), at * CFrame.new(0, 2.6, 1.2), Palette.RoseDeep, Enum.Material.Fabric)
	for _, x in { -1.5, 1.5 } do
		part(m, "ArmchairArm", Vector3.new(0.6, 1, 3), at * CFrame.new(x, 2.1, 0), Palette.RoseDeep, Enum.Material.Fabric)
	end
	part(m, "Throw", Vector3.new(1.5, 0.1, 2.4), at * CFrame.new(-0.6, 2.13, 0.2) * CFrame.Angles(0, 0, math.rad(-8)), Palette.Gingham, Enum.Material.Fabric)
	local lampBase = (at * CFrame.new(-2.7, 0, 1)).Position
	cylinder(m, "LampStand", 5.5, 0.25, lampBase + Vector3.new(0, 2.75, 0), Palette.Walnut, Enum.Material.Wood)
	local shade = cylinder(m, "LampShade", 1.2, 1.6, lampBase + Vector3.new(0, 5.8, 0), Palette.Butter, Enum.Material.Fabric)
	light(shade, Palette.Bulb, 12, 0.8)
end

function furniture.Bookshelf(m)
	local x, z = -10, -22.4
	part(m, "Bookcase", Vector3.new(5.2, 7.4, 1.4), CFrame.new(x, 3.7, z), Palette.Walnut, Enum.Material.Wood)
	local colors = { Palette.RoseDeep, Palette.Sage, Palette.Lavender, Palette.Gilt, Palette.Twilight, Palette.Berry }
	for row = 0, 2 do
		local y = 1 + row * 2.3
		part(m, "BookShelfBoard", Vector3.new(4.8, 0.2, 1.2), CFrame.new(x, y - 0.1, z + 0.15), Palette.Oak, Enum.Material.Wood)
		for i = 0, 8 do
			local h = 1.2 + ((i * 7 + row * 3) % 4) * 0.15
			part(m, "Book", Vector3.new(0.4, h, 0.9), CFrame.new(x - 2.1 + i * 0.5, y + h / 2, z + 0.27), colors[((i + row) % #colors) + 1], Enum.Material.SmoothPlastic)
		end
	end
end

function furniture.CafeTable(m)
	local base = Vector3.new(-15, 0, 9)
	roundTable(m, base, 3.4, Palette.Gingham)
	chair(m, CFrame.lookAt(base + Vector3.new(-2.6, 0, 0), base), Palette.Rose)
	chair(m, CFrame.lookAt(base + Vector3.new(2.6, 0, 0), base), Palette.Sage)
	ghost(cylinder(m, "Cup", 0.4, 0.5, base + Vector3.new(0.6, 3.15, 0.3), Palette.Frosting))
	local vase = cylinder(m, "Vase", 0.7, 0.45, base + Vector3.new(-0.4, 3.3, -0.3), Palette.Moonglow, Enum.Material.Glass)
	vase.Transparency = 0.4
	ghost(ball(m, "Flower", Vector3.new(0.45, 0.45, 0.45), base + Vector3.new(-0.4, 3.9, -0.3), Palette.Rose))
end

function furniture.Clock(m)
	local x, z = 26.6, 21.6
	part(m, "ClockCase", Vector3.new(2, 8, 1.4), CFrame.new(x, 4, z), Palette.Walnut, Enum.Material.Wood)
	part(m, "ClockHood", Vector3.new(2.4, 0.5, 1.7), CFrame.new(x, 8.25, z), Palette.LogDark, Enum.Material.Wood)
	local face = cylinder(m, "ClockFace", 0.1, 1.6, CFrame.new(x, 6.6, z - 0.72) * CFrame.Angles(math.rad(90), 0, 0), Palette.Butter)
	ghost(face)
	part(m, "Hand", Vector3.new(0.08, 0.6, 0.05), CFrame.new(x, 6.85, z - 0.8), Palette.Ink)
	part(m, "Hand", Vector3.new(0.45, 0.08, 0.05), CFrame.new(x + 0.2, 6.6, z - 0.8), Palette.Ink)
	local pendulum = part(m, "PendulumWindow", Vector3.new(1.2, 3.2, 0.05), CFrame.new(x, 3.6, z - 0.72), Palette.NightInk, Enum.Material.Glass)
	pendulum.Transparency = 0.3
	ghost(cylinder(m, "Pendulum", 0.08, 0.7, CFrame.new(x, 2.6, z - 0.76) * CFrame.Angles(math.rad(90), 0, 0), Palette.Gilt, Enum.Material.Metal))
end

function furniture.Chandelier(m)
	local centre = Vector3.new(0, 12.4, -4.5)
	for i = 0, 2 do
		local angle = i * math.pi * 2 / 3
		Build.strand(m, "Chain", centre + Vector3.new(math.cos(angle) * 2.2, 0, math.sin(angle) * 2.2), Vector3.new(0, 15.2, -4.5), 0.1, Palette.Gilt, Enum.Material.Metal)
	end
	ghost(cylinder(m, "Wheel", 0.3, 5, centre, Palette.Walnut, Enum.Material.Wood))
	for i = 0, 7 do
		local angle = i * math.pi / 4
		local p = centre + Vector3.new(math.cos(angle) * 2.2, 0.55, math.sin(angle) * 2.2)
		ghost(cylinder(m, "Candle", 0.8, 0.3, p, Palette.Butter))
		local flame = ball(m, "Flame", Vector3.new(0.2, 0.4, 0.2), p + Vector3.new(0, 0.6, 0), Palette.Starlight, Enum.Material.Neon)
		ghost(flame)
		if i % 2 == 0 then
			light(flame, Palette.Bulb, 14, 0.7)
		end
	end
end

-- Rooms -----------------------------------------------------------------------------

local rooms: { [string]: (Model) -> () } = {}

-- A reading loft over the back-right corner, with stairs up along the right wall.
function rooms.Loft(m)
	local top = 9
	part(m, "LoftFloor", Vector3.new(19.6, 0.6, 9.6), CFrame.new(19.8, top - 0.3, -18.8), Palette.Oak, Enum.Material.WoodPlanks)
	for _, x in { 10.6, 19 } do
		cylinder(m, "LoftPost", top - 0.6, 1, Vector3.new(x, (top - 0.6) / 2, -14.4), Palette.LogDark, Enum.Material.Wood)
	end
	-- Railings on the open sides (leaving a gap at the top of the stairs).
	local function rail(from: Vector3, to: Vector3)
		Build.strand(m, "Rail", from + Vector3.new(0, top + 2.6, 0), to + Vector3.new(0, top + 2.6, 0), 0.3, Palette.LogDark, Enum.Material.Wood).CanCollide = true
		local steps = math.floor((to - from).Magnitude / 1.2)
		for i = 1, steps do -- the first post belongs to the railing before (no doubled corner)
			local p = from:Lerp(to, i / steps)
			part(m, "Baluster", Vector3.new(0.2, 2.6, 0.2), CFrame.new(p + Vector3.new(0, top + 1.3, 0)), Palette.Oak, Enum.Material.Wood)
		end
	end
	rail(Vector3.new(10.1, 0, -14.1), Vector3.new(26.6, 0, -14.1))
	rail(Vector3.new(10.1, 0, -23.4), Vector3.new(10.1, 0, -14.1))
	-- Stairs: from the floor at z = -5 up to the loft at z = -14.
	for i = 1, 9 do
		part(m, "Stair", Vector3.new(2.6, i, 1), CFrame.new(27.4, i / 2, -4.6 - i), Palette.Oak, Enum.Material.WoodPlanks)
	end
	-- Cosy things up top.
	part(m, "LoftRug", Vector3.new(8, 0.1, 5), CFrame.new(20, top + 0.06, -19), Palette.Lavender, Enum.Material.Fabric)
	for i, color in { Palette.Rose, Palette.Sage, Palette.Butter } do
		ball(m, "FloorCushion", Vector3.new(2, 1, 2), Vector3.new(15 + i * 2.6, top + 0.5, -21.6), color, Enum.Material.Fabric)
	end
	part(m, "LoftShelf", Vector3.new(4, 3, 1), CFrame.new(25.5, top + 1.5, -22.9), Palette.Walnut, Enum.Material.Wood)
	for i = 0, 5 do
		part(m, "Book", Vector3.new(0.4, 1.1, 0.7), CFrame.new(24 + i * 0.55, top + 2.1, -22.7), if i % 2 == 0 then Palette.RoseDeep else Palette.Sage)
	end
	local lantern = part(m, "LoftLantern", Vector3.new(0.8, 1, 0.8), CFrame.new(22, top + 0.5, -16), Palette.Bulb, Enum.Material.Neon)
	light(lantern, Palette.Bulb, 12, 0.8)
end

-- A glass sunroom café through the right-hand doorway.
function rooms.Sunroom(m)
	-- Stops short of the bay window (z 10 to 18) so the two never overlap.
	local x0, x1, z0, z1 = 30.5, 44, -8, 8.5
	local height = 12
	part(m, "SunroomFloor", Vector3.new(x1 - x0, 0.4, z1 - z0), CFrame.new((x0 + x1) / 2, -0.1, (z0 + z1) / 2), Palette.Parchment, Enum.Material.Slate)
	part(m, "SunroomBase", Vector3.new(x1 - x0 + 1, 1.2, z1 - z0 + 1), CFrame.new((x0 + x1) / 2 + 0.3, -0.55, (z0 + z1) / 2), Palette.Stone, Enum.Material.Cobblestone)
	local corners = { Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0), Vector3.new(x1, 0, z1), Vector3.new(x0, 0, z1) }
	for i = 1, 3 do
		local a, b = corners[i], corners[i + 1]
		glassPane(m, a, b, 1, height)
		part(m, "SunroomKnee", Vector3.new(math.max(0.4, math.abs(b.X - a.X)), 1, math.max(0.4, math.abs(b.Z - a.Z))), CFrame.new((a + b) / 2 + Vector3.new(0, 0.5, 0)), FRAME, Enum.Material.Wood)
		local steps = math.floor((b - a).Magnitude / 3)
		for s = 0, steps do
			local p = a:Lerp(b, s / steps)
			part(m, "Mullion", Vector3.new(0.3, height, 0.3), CFrame.new(p + Vector3.new(0, height / 2, 0)), FRAME, Enum.Material.Wood)
		end
	end
	local roof = part(m, "SunroomRoof", Vector3.new(x1 - x0 + 0.6, 0.2, z1 - z0 + 0.6), CFrame.new((x0 + x1) / 2, height + 0.1, (z0 + z1) / 2), GLASS, Enum.Material.Glass)
	roof.Transparency = 0.6
	for z = z0, z1, 3 do
		part(m, "RoofBar", Vector3.new(x1 - x0 + 1, 0.3, 0.3), CFrame.new((x0 + x1) / 2, height + 0.25, z), FRAME, Enum.Material.Wood)
	end
	-- Café tables and plants.
	for _, z in { -3.5, 5 } do
		local base = Vector3.new(38, 0, z)
		roundTable(m, base, 3, Palette.PinkIcing)
		chair(m, CFrame.lookAt(base + Vector3.new(0, 0, -2.5), base), Palette.Sage)
		chair(m, CFrame.lookAt(base + Vector3.new(0, 0, 2.5), base), Palette.Rose)
	end
	for _, p in { Vector3.new(42.6, 0, -6.6), Vector3.new(42.6, 0, 7), Vector3.new(32, 0, -6.6) } do
		pottedPlant(m, p, 1)
	end
	-- Fairy lights along the roof edge.
	for i = 0, 12 do
		local p = Vector3.new(x1 - 0.4, height - 0.6 - math.abs(math.sin(i * 0.8)) * 0.5, z0 + i * (z1 - z0) / 12)
		local bulb = part(m, "FairyBulb", Vector3.new(0.32, 0.4, 0.32), CFrame.new(p), Palette.FairyWarm, Enum.Material.Neon)
		bulb.Shape = Enum.PartType.Ball
		ghost(bulb) -- not tagged for twinkling: the client tween would show it while hidden
	end
	local lamp = part(m, "SunroomLamp", Vector3.new(0.2, 0.2, 0.2), CFrame.new(38, height - 2, 1), Palette.Bulb)
	lamp.Transparency = 1
	ghost(lamp)
	light(lamp, Palette.Bulb, 18, 0.9)
end

-- A tea room built onto the left side, through the left-hand doorway.
function rooms.TeaRoom(m)
	local x0, x1, z0, z1 = -44, -30.5, 3, 21
	local height = 12
	local midX, midZ = (x0 + x1) / 2, (z0 + z1) / 2
	part(m, "TeaRoomFloor", Vector3.new(x1 - x0, 0.4, z1 - z0), CFrame.new(midX, -0.1, midZ), Palette.Oak, Enum.Material.WoodPlanks)
	-- Walls: plaster outside, sage wainscot inside, a round window at the far end.
	part(m, "TeaRoomWall", Vector3.new(1, height, z1 - z0 + 1), CFrame.new(x0 - 0.5, height / 2, midZ), Palette.Cream, Enum.Material.Plaster)
	for _, z in { z0 - 0.5, z1 + 0.5 } do
		part(m, "TeaRoomWall", Vector3.new(x1 - x0 + 1, height, 1), CFrame.new(midX - 0.5, height / 2, z), Palette.Cream, Enum.Material.Plaster)
		part(m, "Wainscot", Vector3.new(x1 - x0, 4, 0.3), CFrame.new(midX, 2, z + (if z < midZ then 0.65 else -0.65)), Palette.Sage, Enum.Material.Wood)
	end
	part(m, "Wainscot", Vector3.new(0.3, 3.9, z1 - z0 - 0.7), CFrame.new(x0 + 0.15, 1.95, midZ), Palette.Sage, Enum.Material.Wood)
	-- A round window, drawn on both faces of the end wall (outside and in).
	for _, x in { x0 - 1.06, x0 + 0.06 } do
		local window = cylinder(m, "RoundWindow", 0.1, 5, CFrame.new(x, 7.5, midZ) * CFrame.Angles(math.rad(90), 0, math.rad(90)), Palette.Lavender, Enum.Material.Neon)
		window.Transparency = 0.3
		local rim = cylinder(m, "RoundWindowRim", 0.06, 5.6, CFrame.new(x + (if x < x0 then 0.03 else -0.03), 7.5, midZ) * CFrame.Angles(math.rad(90), 0, math.rad(90)), Palette.Walnut, Enum.Material.Wood)
		rim.CanCollide = false
	end
	-- Ceiling and roof stop at the cottage wall instead of poking through it.
	part(m, "Ceiling", Vector3.new(x1 - x0 + 0.5, 0.3, z1 - z0 + 1), CFrame.new(midX - 0.25, height - 0.2, midZ), Palette.LogDark, Enum.Material.WoodPlanks)
	-- Thatched roof: two wedges, ridge running along X (same trick as the cottage roof).
	local roofDepth = (z1 - z0 + 4) / 2
	for _, side in { -1, 1 } do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "TeaRoomThatch"
		wedge.Anchored = true
		wedge.Size = Vector3.new(x1 - x0 + 1.5, 6, roofDepth)
		wedge.Color = Palette.Thatch
		wedge.Material = Enum.Material.Grass
		local cf = CFrame.new((x0 - 1.5 + x1) / 2, height + 3, midZ + side * roofDepth / 2)
		wedge.CFrame = if side == 1 then cf * CFrame.Angles(0, math.rad(180), 0) else cf
		wedge.Parent = m
	end
	-- The tea table, set for four.
	local base = Vector3.new(midX, 0, midZ)
	roundTable(m, base, 5, Palette.Frosting)
	for i = 0, 3 do
		local angle = i * math.pi / 2 + math.pi / 4
		chair(m, CFrame.lookAt(base + Vector3.new(math.cos(angle) * 3.6, 0, math.sin(angle) * 3.6), base), if i % 2 == 0 then Palette.Rose else Palette.Lavender)
		ghost(cylinder(m, "Teacup", 0.35, 0.55, base + Vector3.new(math.cos(angle) * 1.6, 3.13, math.sin(angle) * 1.6), Palette.Frosting))
	end
	teapot(m, base + Vector3.new(0, 2.95, 0), Palette.Sage)
	-- A dresser of teapots and a hanging lamp.
	part(m, "Dresser", Vector3.new(1.6, 7, 6), CFrame.new(x0 + 1, 3.5, midZ + 5), Palette.Walnut, Enum.Material.Wood)
	for i = 0, 2 do
		teapot(m, Vector3.new(x0 + 1.2, 7, midZ + 3.2 + i * 1.8), ({ Palette.Rose, Palette.Butter, Palette.Lavender })[i + 1])
	end
	Build.strand(m, "LampCord", Vector3.new(midX, height - 0.3, midZ), Vector3.new(midX, 8.6, midZ), 0.08, Palette.Walnut)
	local lamp = ball(m, "TeaLamp", Vector3.new(1, 1, 1), Vector3.new(midX, 8.2, midZ), Palette.Bulb, Enum.Material.Neon)
	ghost(lamp)
	light(lamp, Palette.Bulb, 16, 1)
	pottedPlant(m, Vector3.new(x1 - 2, 0, z1 - 2), 0.9)
end

-- Builds the bay window and inglenook, and every shop item (hidden later by Plots).
function Rooms.build(parent: Instance)
	Rooms.bayWindow(parent)
	Rooms.inglenook(parent)
	local folder = Instance.new("Folder")
	folder.Name = "ShopItems"
	folder.Parent = parent
	for _, item in Shop.List do
		local builder: ((Model) -> ())? = if item.kind == "Room" then rooms[item.id] else furniture[item.id]
		if builder then
			builder(itemModel(folder, item.id))
		end
	end
	lockedDoor(folder, "Sunroom", CFrame.new(30, 0, 1), 10, 10)
	lockedDoor(folder, "TeaRoom", CFrame.new(-30, 0, 12), 8, 10)
end

return Rooms
