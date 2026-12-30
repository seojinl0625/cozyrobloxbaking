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

type Ctx = { model: Model, at: CFrame, s: number, style: string? }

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

-- One set of cuts for the rising dough and the baked crust. Follow the
-- ellipsoid's surface normal so each cut lies tangent to the loaf.
-- The last argument groups matching details for the three brush strokes.
type Score = (number, number, number, number, number, CFrame, number) -> ()
function TreatModels.loafMarks(style: string?, h: number, draw: Score)
	local function mark(x: number, z: number, length: number, width: number, angle: number, step: number)
		local t = math.sqrt(1 - (x / 1.05)^2 - (z / 0.625)^2)
		local dx, dz = h*x/(1.05^2*t), h*z/(0.625^2*t)
		local tilt = CFrame.Angles(math.atan(dz), 0, -math.atan(dx / math.sqrt(1 + dz*dz)))
		draw(x, h*t, z, length, width, tilt * CFrame.Angles(0, angle, 0), step)
	end
	if style == "Sun" then
		mark(0, 0, 0.42, 0.42, 0, 1)
		for i = 0, 7 do
			local a = math.pi*i/4
			local x, z = 0.54*math.cos(a), 0.36*math.sin(a)
			mark(x, z, if i%4 == 0 then 0.52 else 0.28, 0.115, -math.atan2(z, x), 2 + i%2)
		end
	elseif style == "Wheat" then
		for i = -1, 1 do
			for _, side in {-1, 1} do
				mark(i*0.40 - 0.13, side*0.185, 0.50, 0.15, -side*0.73, i+2)
			end
		end
		mark(0.66, 0, 0.44, 0.16, 0, 3)
	else
		for i = -1, 1 do mark(i*0.51, 0, 0.78, 0.23, 1.12, i+2) end
	end
end

function builders.CountryBread(c)
	blob(c, "LoafBase", 0, 0.42, 0, Vector3.new(2.2, 0.9, 1.35), Palette.CrustDark)
	blob(c, "Loaf", 0, 0.62, 0, Vector3.new(2.1, 1.05, 1.25), Palette.GoldenCrust)
	TreatModels.loafMarks(c.style, 0.525, function(x, y, z, length, width, tilt, step)
		blob(c, "ToastedRim", x, 0.62+y-0.042, z, Vector3.new(length, 0.13, width), Palette.CrustDark, tilt)
			:SetAttribute("BrushStep", step)
		blob(c, "OpenCrumb", x, 0.62+y-0.012, z, Vector3.new(length*0.82, 0.11, width*0.64), Color3.fromRGB(255,219,152), tilt)
			:SetAttribute("BrushStep", step)
		if not c.style or c.style == "Classic" then
			blob(c, "Flour", x+0.15, 0.62+y-0.06-x*0.08, z+0.14, Vector3.new(0.31, 0.09, 0.14), Palette.Cream, tilt)
				:SetAttribute("BrushStep", step)
		end
	end)
end

-- A fluted tart shell, vanilla cream and glossy strawberry halves.
function builders.StrawberryTart(c)
	puck(c, "TartShell", 0, 0, 0, 0.55, 1.9, Palette.Dough, 0.25)
	for i = 1, 16 do
		local angle = i * math.pi / 8
		blob(c, "Flute", math.cos(angle) * 0.92, 0.32, math.sin(angle) * 0.92, Vector3.new(0.28, 0.5, 0.28), Palette.GoldenCrust)
	end
	disc(c, "Cream", 0, 0.45, 0, 0.1, 1.6, Palette.Frosting)
	-- Tag each group together so sliced fruit lands with its center, even
	-- when the preview parts arrive on the client in a different order.
	local function topping(step: number, part: BasePart)
		part:SetAttribute("ToppingStep", step)
	end
	if c.style == "Flower" then
		-- Fan the glossy slices around a piped centre.
		for i = 0, 5 do
			local angle = i * math.pi / 3
			local petal = blob(c, "BerryPetal", math.cos(angle) * 0.44, 0.64, math.sin(angle) * 0.44,
				Vector3.new(0.62, 0.26, 0.31), Palette.Berry, CFrame.Angles(0, -angle, 0))
			petal.Reflectance = 0.08
			local step = i%3 + 1
			topping(step, petal)
			topping(step, blob(c, "SliceCore", math.cos(angle) * 0.39, 0.758, math.sin(angle) * 0.39,
				Vector3.new(0.28, 0.04, 0.1), Palette.PinkIcing, CFrame.Angles(0, -angle, 0)))
		end
		-- A low swirl of cream with a drop of honey in the middle.
		for i = 0, 5 do
			local angle = i * math.pi / 3
			topping(4, blob(c, "CreamFold", math.cos(angle)*0.12, 0.70, math.sin(angle)*0.12,
				Vector3.new(0.27, 0.30, 0.17), Palette.Butter, CFrame.Angles(0, 0.56-angle, 0)))
		end
		topping(4, blob(c, "CreamRosette", 0, 0.74, 0, Vector3.new(0.30, 0.29, 0.30), Palette.Butter))
		local honey = blob(c, "HoneyDrop", 0, 0.87, 0, Vector3.new(0.20, 0.11, 0.20), Palette.HoneyGlaze)
		honey.Reflectance = 0.1
		topping(4, honey)
		return
	elseif c.style == "Heart" then
		-- Mirror berry halves along the rim, leaving a cream heart in the middle.
		for _, side in {-1, 1} do
			for step, point in {{0.27,-0.43}, {0.52,-0.25}, {0.51,0.07}, {0.27,0.32}} do
				local half = blob(c, "HeartBerry", side * point[1], 0.67, point[2],
					Vector3.new(0.35, 0.31, 0.35), Palette.Berry)
				half.Reflectance = 0.08
				topping(step, half)
			end
		end
		for _, z in {-0.23, 0.55} do
			local endBerry = blob(c, "HeartBerry", 0, 0.67, z, Vector3.new(0.35, 0.31, 0.35), Palette.Berry)
			endBerry.Reflectance = 0.08
			topping(4, endBerry)
		end
		return
	end
	for i = 1, 7 do
		local angle = i * math.pi * 2 / 7 - math.pi / 2
		local berry = blob(c, "Strawberry", math.cos(angle) * 0.52, 0.68, math.sin(angle) * 0.52, Vector3.new(0.42, 0.36, 0.48), Palette.Berry, CFrame.Angles(0, -angle, math.rad(-25)))
		berry.Reflectance = 0.06
		topping(if i == 7 then 4 else math.min(i, 7-i), berry)
	end
	local middle = blob(c, "Strawberry", 0, 0.75, 0, Vector3.new(0.5, 0.45, 0.5), Palette.Berry)
	middle.Reflectance = 0.06
	topping(4, middle)
	-- Two fresh mint leaves share a stem at the crown of the berry.
	for _, side in {-1, 1} do
		local tilt = CFrame.Angles(0, side*0.4, -side*math.rad(15))
		topping(4, blob(c, "MintLeaf", side*0.12, 0.97, -0.05,
			Vector3.new(0.30, 0.065, 0.16), Palette.Leaf, tilt))
		topping(4, blob(c, "LeafVein", side*0.12, 0.998, -0.05,
			Vector3.new(0.23, 0.025, 0.027), Palette.Sage, tilt))
	end
end

-- Melonpan: a round bun under a crackly cookie crust scored in a diamond grid.
function builders.Melonpan(c)
	local crust = Color3.fromRGB(236, 214, 140)
	blob(c, "Bun", 0, 0.42, 0, Vector3.new(1.9, 0.95, 1.9), Palette.Dough)
	blob(c, "CookieCrust", 0, 0.58, 0, Vector3.new(1.85, 0.85, 1.85), crust)
	-- A slice through the crust is an ellipse. Equal angle steps keep the
	-- seams short near the steep edge. Overlap the ends to close the joins.
	local radius, rise, spacing = 0.925, 0.425, 0.26
	for step, yaw in {math.pi / 4, -math.pi / 4} do
		local cos, sin = math.cos(yaw), math.sin(yaw)
		for line = -2, 2 do
			local offset = line * spacing
			local scale = math.sqrt(1 - (offset / radius)^2)
			local function point(angle: number): (number, number)
				return radius * scale * math.sin(angle), 0.59 + rise * scale * math.cos(angle)
			end
			local u, y = point(-1.1)
			for segment = 1, 4 do
				local v, h = point(-1.1 + segment * 0.55)
				local mid, dx, dy = (u + v) / 2, v - u, h - y
				local rot = CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, math.atan2(dy, dx))
				local seam = stick(c, "Grid", mid*cos + offset*sin, (y+h)/2, offset*cos - mid*sin,
					math.sqrt(dx*dx + dy*dy) + 0.016, 0.055, Palette.GoldenCrust, rot)
				seam:SetAttribute("PressStep", step)
				u, y = v, h
			end
		end
	end
	-- A pinch on each side, centred inside the diamonds between the cuts.
	for _, side in {-1, 1} do
		for i, cell in {{1,0}, {2,-1}, {2,1}, {3,0}, {1,-2}, {1,2}} do
			local x, z = side * cell[1] * spacing / math.sqrt(2), cell[2] * spacing / math.sqrt(2)
			local y = 0.59 + rise * math.sqrt(1 - (x*x + z*z) / (radius*radius))
			local size = if i % 2 == 0 then 0.085 else 0.105
			local sugar = blob(c, "SugarCrystal", x, y, z, Vector3.new(size, 0.06, size), Palette.Frosting)
			sugar:SetAttribute("PressStep", if side < 0 then 3 else 4)
		end
	end
end

-- The oven paddle and the little wrapping game use the same board.
-- Pressing a wrapper flat widens it front to back, away from its neighbours.
function TreatModels.mochiBoard(parent: Model, at: CFrame, scale: number, wrapped: number)
	local c: Ctx = {model = parent, at = at, s = scale}
	local board = Instance.new("Part")
	board.Name = "Board"
	board.Size = Vector3.new(2.2, 0.16, 1.3) * scale
	board.CFrame = at * CFrame.new(0, 0.08 * scale, 0)
	board.Color = Palette.Oak
	finish(board)
	board.Material = Enum.Material.Wood
	board.Parent = parent
	for _, side in {-1, 1} do
		local trim = stick(c, "Inlay", 0, 0.155, side * 0.54, 2.04, 0.038, Palette.Walnut)
		trim.Material = Enum.Material.Wood
	end
	for i, color in {Palette.PinkIcing, Palette.Frosting, Palette.Mint} do
		local x = (i - 2) * 0.68
		local closed = i <= wrapped
		local function mark(part: BasePart)
			part:SetAttribute("MochiStep", i)
		end
		local flat = Vector3.new(0.66, 0.2, 0.86)
		local cake = blob(c, "Mochi", x, if closed then 0.44 else 0.26, 0,
			if closed then Vector3.new(0.66, 0.56, 0.66) else flat, color)
		mark(cake)
		local cut = closed and i == 2
		local filling = blob(c, "Anko", x, if cut then 0.56 else 0.42, if cut then 0.24 else 0,
			Vector3.new(0.32, 0.23, 0.24), Color3.fromRGB(110, 40, 44))
		mark(filling)
		if not closed then continue end
		-- Store the two starting poses on the finished model for the preview.
		cake:SetAttribute("FlatSize", flat * scale)
		cake:SetAttribute("FlatPose", at * CFrame.new(x * scale, 0.26 * scale, 0))
		filling:SetAttribute("FlatPose", at * CFrame.new(x * scale, 0.42 * scale, 0))
		if cut then
			-- Face the open edge toward the camera on the plated preview.
			mark(blob(c, "RiceRim", x, 0.54, 0.214, Vector3.new(0.40, 0.31, 0.22), color))
		end
		for j, offset in {{-0.12,-0.08}, {0.03,-0.145}, {0.15,-0.04}} do
			local dx, dz = offset[1], offset[2]
			local y = 0.44 + 0.28 * math.sqrt(1 - (dx*dx + dz*dz) / 0.33^2)
			mark(blob(c, "Dust", x+dx, y, dz, Vector3.new(0.12-j*0.013, 0.033, 0.061), Palette.Frosting))
		end
		if i == 3 then
			for petal = 0, 4 do
				local angle = petal * 2 * math.pi / 5
				mark(blob(c, "Petal", x + 0.105*math.cos(angle), 0.718, -0.105*math.sin(angle),
					Vector3.new(0.21, 0.08, 0.134), Palette.RoseDeep, CFrame.Angles(0, angle, 0)))
			end
			mark(blob(c, "BlossomHeart", x, 0.757, 0, Vector3.new(0.126, 0.076, 0.126), Palette.Starlight))
		end
	end
end

function builders.RedBeanMochi(c)
	TreatModels.mochiBoard(c.model, c.at, c.s, 3)
end

-- The centers form a triangle on both the oven paddle and the plate.
-- A half-stud radius leaves a small gap between neighbouring buns.
function TreatModels.conchas(parent: Model, at: CFrame, scale: number, stage: number)
	local c: Ctx = {model=parent, at=at, s=scale}
	local height = if stage == 1 then 0.32 elseif stage == 2 then 0.53 else 0.64
	local function bun(step: number, x: number, z: number, color: Color3)
		blob(c, "Bun", x, height/2, z, Vector3.new(1, height, 1), if stage == 1 then Palette.Dough else Palette.GoldenCrust)
		if stage == 1 then return end
		local cap = blob(c, "Topping", x, height-0.2, z, Vector3.new(0.9, 0.55, 0.9), color)
		cap:SetAttribute("ShellStep", step)
		if stage == 2 then return end

		-- Project each short chord onto the curved sugar crust. Its local
		-- X axis follows the cut in both the horizontal and vertical planes.
		local function trace(name: string, count: number, path: (number) -> (number, number))
			local function point(t: number): (number, number, number)
				local u, v = path(t)
				local y = height-0.194 + 0.275*math.sqrt(1 - (u*u+v*v)/0.45^2)
				return x+u, y, z+v
			end
			local ax, ay, az = point(0)
			for i = 1, count do
				local bx, by, bz = point(i/count)
				local dx, dy, dz = bx-ax, by-ay, bz-az
				local run = math.sqrt(dx*dx + dz*dz)
				local rotation = CFrame.Angles(0, -math.atan2(dz, dx), 0) * CFrame.Angles(0, 0, math.atan2(dy, run))
				local cut = stick(c, name, (ax+bx)/2, (ay+by)/2, (az+bz)/2,
					math.sqrt(run*run + dy*dy)+0.014, 0.054, if step==2 then Palette.GoldenCrust else Palette.CrustDark, rotation)
				cut:SetAttribute("ShellStep", step)
				ax, ay, az = bx, by, bz
			end
		end
		if step == 1 then
			for ray = -2, 2 do
				trace("Fan", 4, function(t)
					return ray*(0.05+0.105*t), 0.285-(0.65-0.075*math.abs(ray))*t
				end)
			end
		elseif step == 2 then
			trace("Spiral", 20, function(t)
				local angle, radius = 3.2*math.pi*t, 0.04+0.337*t
				return radius*math.cos(angle), radius*math.sin(angle)
			end)
		else
			for i, span in {0.305, 0.39, 0.345} do
				trace("Wave", 5, function(t)
					local u = 2*t-1
					return span*u, (i-2)*0.205-0.05+0.10*(1-u*u)
				end)
			end
		end
	end
	bun(1, -0.53, 0.30, Palette.PinkIcing)
	bun(2, 0.53, 0.30, Palette.Chocolate)
	bun(3, 0, -0.61, Palette.Frosting)
end

function builders.Conchas(c)
	TreatModels.conchas(c.model, c.at, c.s, 3)
end

-- Macarons: a pale baked foot along the edge of each almond shell.
-- The bottom halves stay on the tray while the player adds the tops.
local function macaron(c: Ctx, step: number, x: number, z: number, color: Color3, filling: Color3)
	local foot = color:Lerp(Palette.Frosting, 0.32)
	local shell = Vector3.new(0.94, 0.3, 0.94)
	blob(c, "ShellBottom", x, 0.15, z, shell, color)
	disc(c, "LowerFoot", x, 0.145, z, 0.085, 0.96, foot)
	local cream = disc(c, "Filling", x, 0.23, z, 0.14, 0.91, filling)
	local edge = disc(c, "UpperFoot", x, 0.37, z, 0.085, 0.96, foot)
	local top = blob(c, "ShellTop", x, 0.45, z, shell, color)
	cream:SetAttribute("MacaronStep", step)
	edge:SetAttribute("MacaronStep", step)
	top:SetAttribute("MacaronStep", step)
end

function builders.Macarons(c)
	local pistachio = Color3.fromRGB(190, 214, 150)
	macaron(c, 1, -0.52, 0.30, Palette.PinkIcing, Palette.Berry)
	macaron(c, 2, 0.52, 0.30, pistachio, Color3.fromRGB(138, 166, 83))
	macaron(c, 3, 0, -0.60, Palette.Lavender, Palette.PinkIcing)
end

-- Baklava: keep the same five diamond positions from dough to serving.
function TreatModels.baklava(parent: Model, at: CFrame, scale: number, stage: number)
	local c: Ctx = {model=parent, at=at, s=scale}
	disc(c, "Plate", 0, 0, 0, 0.1, 2.1, Palette.Frosting)
	local diamond = CFrame.Angles(0, math.rad(45), 0)
	local function piece(step: number, x: number, z: number)
		local function layer(name: string, base: number, height: number, color: Color3): BasePart
			local slab = Instance.new("Part")
			slab.Name = name
			slab.Size = Vector3.new(0.56, height, 0.56) * scale
			slab.CFrame = at * CFrame.new(x * scale, (base + height/2) * scale, z * scale) * diamond
			slab.Color = color
			finish(slab)
			slab.Parent = parent
			return slab
		end
		-- Before the timer ends only the outline and rise are needed on the peel.
		if stage < 3 then
			layer("PastryLayer", 0.1, if stage == 1 then 0.14 else 0.3, if stage == 1 then Palette.Dough else Palette.GoldenCrust)
			return
		end
		layer("Layer", 0.1, 0.12, Palette.GoldenCrust)
		layer("NutLayer", 0.22, 0.1, Palette.SageDark)
		layer("Layer", 0.32, 0.14, Palette.Dough)
		local glaze = layer("HoneyGlaze", 0.46, 0.05, Palette.HoneyGlaze)
		glaze.Reflectance = 0.1
		glaze:SetAttribute("HoneyStep", step)
		local nut = blob(c, "Pistachio", x-0.06, 0.55, z+0.03, Vector3.new(0.2, 0.1, 0.13), Palette.Moss, diamond)
		local chip = blob(c, "Pistachio", x+0.08, 0.54, z-0.04, Vector3.new(0.13, 0.08, 0.16), Color3.fromRGB(148, 181, 79))
		nut:SetAttribute("HoneyStep", step)
		chip:SetAttribute("HoneyStep", step)
	end
	piece(1, -0.45, 0.45)
	piece(2, 0.45, 0.45)
	piece(3, 0, 0)
	piece(4, -0.45, -0.45)
	piece(5, 0.45, -0.45)
end

function builders.Baklava(c)
	TreatModels.baklava(c.model, c.at, c.s, 3)
end

-- Matcha shortcake: each pair of strawberries frames one stencilled
-- matcha leaf. The four leaves make a clover in the middle of the cream.
function builders.MatchaShortcake(c)
	local sponge = Color3.fromRGB(170, 196, 120)
	disc(c, "Sponge", 0, 0, 0, 0.5, 1.9, sponge)
	disc(c, "CreamLayer", 0, 0.5, 0, 0.12, 1.92, Palette.Frosting)
	disc(c, "Sponge", 0, 0.62, 0, 0.45, 1.9, sponge)
	disc(c, "Cream", 0, 1.07, 0, 0.16, 1.94, Palette.Frosting)
	for step = 1, 4 do
		local angle = step * math.pi / 2
		local leaf = blob(c, "MatchaDust", math.cos(angle)*0.23, 1.23, math.sin(angle)*0.23,
			Vector3.new(0.43, 0.05, 0.27), Palette.Moss, CFrame.Angles(0, -angle, 0))
		leaf.Material = Enum.Material.Sand
		leaf:SetAttribute("MatchaStep", step)
		for _, offset in {-1, 1} do
			local a = angle + offset * math.pi / 8
			local x, z = math.cos(a), math.sin(a)
			blob(c, "BerrySlice", x*0.93, 0.56, z*0.93, Vector3.new(0.22, 0.1, 0.22), Palette.Berry)
			blob(c, "CreamSwirl", x*0.68, 1.31, z*0.68, Vector3.new(0.36, 0.26, 0.36), Palette.Frosting)
			local berry = blob(c, "Strawberry", x*0.68, 1.54, z*0.68, Vector3.new(0.32, 0.34, 0.32), Palette.Berry)
			berry.Reflectance = 0.06
			berry:SetAttribute("MatchaStep", step)
		end
	end
end

-- A fluted butter biscuit with a glossy dark caramel print. The toe pads
-- angle outwards, with the inner pair just ahead of the outer pair.
function builders.PawprintCookie(c)
	disc(c, "ToastedBase", 0, 0, 0, 0.09, 1.86, Palette.CrustDark)
	puck(c, "Biscuit", 0, 0.06, 0, 0.25, 1.88, Palette.GoldenCrust)
	for i = 1, 14 do
		local a = i * math.pi / 7
		blob(c, "Scallop", 0.86 * math.cos(a), 0.14, 0.86 * math.sin(a),
			Vector3.new(0.38, 0.26, 0.38), Palette.GoldenCrust)
	end
	puck(c, "SugarGlaze", 0, 0.23, 0, 0.12, 1.69, Palette.Frosting)
	local function caramel(name: string, x: number, z: number, w: number, length: number, tilt: number)
		local pad = blob(c, name, x, 0.337, z, Vector3.new(w, 0.135, length),
			Palette.Chocolate, CFrame.Angles(0, tilt, 0))
		pad.Reflectance = 0.08
	end
	caramel("Paw", 0, 0.18, 0.76, 0.63, 0)
	for _, side in {-1, 1} do
		caramel("Heel", side * 0.25, 0.34, 0.48, 0.43, 0)
		caramel("Toe", side * 0.19, -0.44, 0.29, 0.43, -side * 0.14)
		caramel("Toe", side * 0.54, -0.19, 0.28, 0.38, -side * 0.46)
	end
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

function TreatModels.build(recipeId: string, parent: Instance, at: CFrame, scale: number?, style: string?): Model
	local model = Instance.new("Model")
	model.Name = recipeId
	local builder = builders[recipeId] or builders.ChocolateChipCookie
	builder({ model = model, at = at, s = scale or 1, style = style })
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
