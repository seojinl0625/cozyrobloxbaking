--!strict
-- The Peddler's Cart: a whimsical wooden market cart at the Town Market
-- (one for the whole server, so everyone walks there to shop), with spoked
-- wheels, a striped canopy with a scalloped fringe, a hanging sign and a lantern.
-- Every basic ingredient sits on it as a real object (World/IngredientModels) with a
-- little price card. Walk up to an item and press E to see all seven goods (Main routes the
-- "CartItem" station). Only the nearest item shows its prompt.
--
-- None of the cart's own parts collide; one invisible box around the whole cart keeps
-- players from climbing in among the goods and getting stuck.
--
-- PeddlerCart.build(parent, at): `at` is the middle of the cart on the floor, with
-- the display side facing +Z of `at`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Config"):WaitForChild("Palette"))
local Ornaments = require(Shared:WaitForChild("Ornaments"))
local Ingredients = require(Shared:WaitForChild("Config"):WaitForChild("Ingredients"))
local Constants = require(Shared:WaitForChild("Constants"))

local Build = require(script.Parent:WaitForChild("Build"))
local IngredientModels = require(script.Parent:WaitForChild("IngredientModels"))

local PeddlerCart = {}

local WOOD = Palette.Oak
local DARK = Palette.Walnut
local BED_Y = 3 -- top of the cart bed
local WHEEL_RADIUS = 1.25

-- Where each item stands (cart-local): the tall ones on the raised back step.
local SPOTS: { { id: string, at: Vector3 } } = {
	{ id = "Flour", at = Vector3.new(-3.7, BED_Y + 0.8, -1.2) },
	{ id = "RiceFlour", at = Vector3.new(-1.25, BED_Y + 0.8, -1.2) },
	{ id = "Milk", at = Vector3.new(1.25, BED_Y + 0.8, -1.2) },
	{ id = "Honey", at = Vector3.new(3.7, BED_Y + 0.8, -1.2) },
	{ id = "Butter", at = Vector3.new(-2.6, BED_Y, 1.05) },
	{ id = "Eggs", at = Vector3.new(0, BED_Y, 1.05) },
	{ id = "Sugar", at = Vector3.new(2.6, BED_Y, 1.05) },
}

local function wheel(parent: Instance, at: CFrame)
	local radius = WHEEL_RADIUS
	local rim = Build.part(parent, "Wheel", Vector3.new(0.3, radius * 2, radius * 2), at * CFrame.Angles(0, math.rad(90), 0), DARK, Enum.Material.Wood)
	rim.Shape = Enum.PartType.Cylinder
	local inner = Build.part(parent, "WheelInner", Vector3.new(0.34, radius * 2 - 0.5, radius * 2 - 0.5), at * CFrame.Angles(0, math.rad(90), 0), WOOD, Enum.Material.Wood)
	inner.Shape = Enum.PartType.Cylinder
	inner.Transparency = 0
	for i = 0, 3 do
		Build.part(parent, "Spoke", Vector3.new(0.14, radius * 2 - 0.3, 0.38 + i * 0.03), at * CFrame.Angles(0, 0, math.rad(i * 45)), DARK, Enum.Material.Wood)
	end
	Build.ball(parent, "Hub", Vector3.new(0.55, 0.55, 0.5), at * CFrame.new(0, 0, 0.1), Palette.Gilt, Enum.Material.Metal)
end

local function priceCard(parent: Instance, at: CFrame, ingredient: Ingredients.Ingredient)
	local card = Build.ghost(Build.part(parent, "PriceCard", Vector3.new(1.5, 0.5, 0.05), at, Palette.Blush, Enum.Material.SmoothPlastic))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- the +Z side, towards the room
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.6
	gui.Parent = card
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = Ornaments.LetterFace
	t.TextScaled = true
	t.TextColor3 = Palette.Maroon
	t.Text = ("%s %d%s"):format(ingredient.name, ingredient.price or 0, Constants.CurrencyIcon)
	t.Parent = gui
end

function PeddlerCart.build(parent: Instance, at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "PeddlersCart"
	model.Parent = parent
	local function p(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?): Part
		return Build.part(model, name, size, at * offset, color, material or Enum.Material.Wood)
	end

	-- Each axle hangs from the bed on two wooden bearing blocks.
	for _, x in { -4, 4 } do
		local drop = BED_Y - 0.5 - WHEEL_RADIUS
		for _, side in { -1, 1 } do
			local hub = at * CFrame.new(x, WHEEL_RADIUS, side * 2.5)
			wheel(model, if side == 1 then hub else hub * CFrame.Angles(0, math.pi, 0))
			p("AxleMount", Vector3.new(0.55, drop, 0.42), CFrame.new(x, WHEEL_RADIUS + drop/2, side * 1.85), WOOD)
		end
		p("Axle", Vector3.new(0.3, 0.3, 5.2), CFrame.new(x, WHEEL_RADIUS, 0), DARK)
	end
	-- Chock the wheel beside the lantern. Each block touches the rim at its top inside edge.
	local chockHeight = 0.4
	local contact = math.sqrt(WHEEL_RADIUS^2 - (WHEEL_RADIUS - chockHeight)^2)
	for _, side in { -1, 1 } do
		p("WheelChock", Vector3.new(0.54, chockHeight, 0.48), CFrame.new(4 + side * (contact + 0.27), chockHeight/2, 2.5), WOOD)
	end
	p("CartBed", Vector3.new(11, 0.5, 4.6), CFrame.new(0, BED_Y - 0.25, 0), WOOD, Enum.Material.WoodPlanks)
	p("FrontLip", Vector3.new(11.2, 0.3, 0.22), CFrame.new(0, BED_Y + 0.15, 2.4), DARK) -- low, so the front goods show
	p("BackBoard", Vector3.new(11.2, 2, 0.22), CFrame.new(0, BED_Y + 1, -2.4), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -5.6, 5.6 } do
		p("EndBoard", Vector3.new(0.22, 1.2, 5.02), CFrame.new(x, BED_Y + 0.6, 0), DARK)
	end
	p("BackStep", Vector3.new(10.9, 0.8, 1.9), CFrame.new(0, BED_Y + 0.4, -1.3), WOOD, Enum.Material.WoodPlanks)
	-- Fold the tow bar up against the end board so it stays out of the lane.
	for _, z in { -1.6, 1.6 } do
		p("Hinge", Vector3.new(0.6, 0.35, 0.4), CFrame.new(-5.65, BED_Y, z), Palette.Gilt, Enum.Material.Metal)
		p("Handle", Vector3.new(0.25, 3.4, 0.25), CFrame.new(-5.85, BED_Y + 1.7, z), DARK)
	end
	p("Grip", Vector3.new(0.3, 0.3, 3.5), CFrame.new(-5.85, BED_Y + 3.4, 0), WOOD)

	-- The striped canopy on four posts, with a scalloped fringe.
	local roofY = 8
	for _, x in { -5.35, 5.35 } do
		for _, z in { -2.15, 2.15 } do
			Build.cylinder(model, "CanopyPost", roofY - BED_Y, 0.3, at * CFrame.new(x, (roofY + BED_Y) / 2, z), DARK, Enum.Material.Wood)
		end
	end
	local stripes = 7
	local width = 11.8 / stripes
	for i = 0, stripes - 1 do
		local x = -5.9 + width / 2 + i * width
		p("CanopyStripe", Vector3.new(width + 0.01, 0.2, 5.4), CFrame.new(x, roofY + 0.1 + (i % 2) * 0.01, 0), if i % 2 == 0 then Palette.Rose else Palette.Cream, Enum.Material.Fabric)
		local scallop = Build.ball(model, "Scallop", Vector3.new(width * 0.95, 0.6, 0.15), at * CFrame.new(x, roofY - 0.1, 2.72), if i % 2 == 0 then Palette.Rose else Palette.Cream, Enum.Material.Fabric)
		Build.ghost(scallop)
	end
	-- A sign hanging under the front edge.
	local board = p("CartSign", Vector3.new(4.2, 0.9, 0.15), CFrame.new(0, roofY - 0.9, 2.62), DARK)
	for _, x in { -1.6, 1.6 } do
		Build.strand(model, "SignRope", (at * CFrame.new(x, roofY - 0.45, 2.62)).Position, (at * CFrame.new(x, roofY, 2.62)).Position, 0.06, Palette.Parchment)
	end
	Build.storySign(board, { Enum.NormalId.Back }, "Peddler's Cart", 60)
	-- A little lantern on the front corner.
	local lantern = Build.ball(model, "CartLantern", Vector3.new(0.6, 0.7, 0.6), at * CFrame.new(5.35, roofY - 1.1, 2.6), Palette.Bulb, Enum.Material.Neon)
	Build.ghost(lantern)
	Build.light(lantern, Palette.Bulb, 10, 0.8)

	-- The goods, each with a price card and a free browsing prompt.
	local facing = CFrame.Angles(0, math.pi, 0) -- item fronts face the room (+Z)
	for index, spot in SPOTS do
		local ingredient = Ingredients.ById[spot.id]
		if ingredient then
			local base = at * CFrame.new(spot.at) * facing
			local item = IngredientModels.build(spot.id, model, base)
			item.Name = "CartItem_" .. spot.id
			-- Back row: on the front of the step. Front row: on the front edge of the bed.
			local cardZ = if spot.at.Z < 0 then -0.32 else 2.36
			local cardY = if spot.at.Z < 0 then BED_Y + 0.45 else BED_Y - 0.25
			priceCard(model, at * CFrame.new(spot.at.X, cardY, cardZ), ingredient)
			local hitbox = Build.part(model, "CartItemHitbox", Vector3.new(1.8, 2.4, 1.8), at * CFrame.new(spot.at + Vector3.new(0, 1.2, 0)), Palette.Butter)
			hitbox.Transparency = 1
			hitbox.CanCollide = false
			hitbox.CanTouch = false
			hitbox:SetAttribute("IngredientId", spot.id)
			hitbox:SetAttribute("CartIndex", index)
			hitbox:AddTag("BakeryCartItem")
			local prompt = Build.station(hitbox, "CartItem", ("Look • %s %s • %d %s"):format(ingredient.icon, ingredient.name, ingredient.price or 0, Constants.CurrencyIcon), Palette.Butter, ingredient.name)
			prompt.MaxActivationDistance = Constants.CartReach
			prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
			prompt.RequiresLineOfSight = false
		end
	end

	-- Nothing on the cart collides; a single smooth invisible box does instead.
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end
	local blocker = Build.part(model, "CartBlocker", Vector3.new(11.6, roofY + 0.4, 5.6), at * CFrame.new(0, (roofY + 0.4) / 2, 0), Palette.Oak)
	blocker.Transparency = 1
	blocker.CanCollide = true
	blocker.CanQuery = false
	blocker.CanTouch = false
	return model
end

return PeddlerCart
