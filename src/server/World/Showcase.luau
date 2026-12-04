--!strict
-- Whimsical glass showcases, like the cases in a real bakery, dotted around the shop.
-- The owner stocks treats into them (E at a case), the treats sit inside on little
-- shelves, and visitors walk up to a case, take what they fancy and pay at the counter
-- (Services/Customers). More cases and more shelf space are Cottage Plans upgrades.
--
-- Each case: a carved walnut base on gilt feet, a sloped glass front like a real
-- bakery case, a glass shelf, a pink scalloped trim, a strand of tiny fairy lights and
-- a crescent-moon finial. Up to MaxSlots treats: the top shelf first, then the bottom.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))
local Ornaments = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ornaments"))
local Build = require(script.Parent:WaitForChild("Build"))
local TreatModels = require(script.Parent:WaitForChild("TreatModels"))

local part, ball, ghost = Build.part, Build.ball, Build.ghost

local Showcase = {}

-- Where the cases stand (cottage-local): in a neat row along the counter line, the
-- first right next to the cash register, then the other side of the counter, then
-- further out. `front` is the way the glass faces (towards the door, where customers
-- stand to choose). The first case is there from the start.
Showcase.Cases = {
	{ position = Vector3.new(11.6, 0, 4), front = Vector3.new(0, 0, 1) },
	{ position = Vector3.new(-11.6, 0, 4), front = Vector3.new(0, 0, 1) },
	{ position = Vector3.new(18.2, 0, 4), front = Vector3.new(0, 0, 1) },
	{ position = Vector3.new(-18.2, 0, 4), front = Vector3.new(0, 0, 1) },
}
Showcase.MaxSlots = 8

local WIDTH, DEPTH = 6, 3
local BASE_HEIGHT = 1.6
local GLASS_HEIGHT = 2.6
local PANE = 0.08 -- glass thickness
local SHELF_Y = BASE_HEIGHT + 1.35
local SLOT_X = { -2.1, -0.7, 0.7, 2.1 }
local TREAT_SCALE = 0.45

-- The case's own frame: on the floor at its spot, -Z (LookVector) facing the shopper.
function Showcase.frame(origin: CFrame, index: number): CFrame
	local case = Showcase.Cases[index]
	return origin * CFrame.lookAt(case.position, case.position + case.front)
end

-- Where a customer stands to choose from a case (cottage-local).
function Showcase.standPosition(index: number): Vector3
	local case = Showcase.Cases[index]
	return case.position + case.front * 3.8
end

-- Slots: the top shelf first (1-4), then the floor of the case (5-8). Treats sit a
-- little back from the sloped front glass so nothing pokes through it.
local function slotFrame(caseFrame: CFrame, slot: number): CFrame
	local y = if slot <= 4 then SHELF_Y + 0.05 else BASE_HEIGHT + 0.02
	local z = if slot <= 4 then 0.35 else 0.1
	local x = SLOT_X[(slot - 1) % 4 + 1]
	return caseFrame * CFrame.new(x, y, z) * CFrame.Angles(0, math.pi, 0)
end

local function glassPane(model: Model, name: string, size: Vector3, at: CFrame): BasePart
	local pane = part(model, name, size, at, Palette.Moonglow, Enum.Material.Glass)
	pane.Transparency = 0.75
	pane.CastShadow = false
	pane.CanQuery = false
	return pane
end

-- Builds one empty case into the cottage template, styled like a real bakery case:
-- a carved base, a sloped glass front, glass sides and top on gilt frames, one glass
-- shelf. The glass is separate thin panes that never overlap each other (overlapping
-- see-through parts flicker in Roblox), and nothing shares a face with anything else.
-- E and F prompts sit on an invisible box over the case (BakeryStation "Case").
function Showcase.build(parent: Instance, origin: CFrame, index: number): Model
	local model = Instance.new("Model")
	model.Name = ("Showcase%d"):format(index)
	model:SetAttribute("ShowcaseIndex", index)
	local at = Showcase.frame(origin, index)
	local top = BASE_HEIGHT + GLASS_HEIGHT

	-- Carved base on little gilt bun feet, with a pink scalloped trim along the front.
	part(model, "CaseBase", Vector3.new(WIDTH, BASE_HEIGHT - 0.3, DEPTH), at * CFrame.new(0, 0.3 + (BASE_HEIGHT - 0.3) / 2, 0), Palette.Walnut, Enum.Material.Wood)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			ghost(ball(model, "Foot", Vector3.new(0.5, 0.6, 0.5), at * CFrame.new(x * (WIDTH / 2 - 0.4), 0.3, z * (DEPTH / 2 - 0.4)), Palette.Gilt, Enum.Material.Metal))
		end
	end
	for i = 0, 7 do
		ghost(ball(model, "Scallop", Vector3.new(0.7, 0.45, 0.2), at * CFrame.new(-WIDTH / 2 + 0.42 + i * 0.74, BASE_HEIGHT - 0.4, -DEPTH / 2 - 0.12), Palette.PinkIcing))
	end
	-- A cream lining on the floor of the case, just inside the frame.
	ghost(part(model, "Lining", Vector3.new(WIDTH - 0.4, 0.04, DEPTH - 0.4), at * CFrame.new(0, BASE_HEIGHT + 0.02, 0.05), Palette.Frosting, Enum.Material.Fabric))

	-- Gilt frame: four corner posts and rails round the top.
	local frontZ, backZ = -DEPTH / 2 + 0.9, DEPTH / 2 - 0.06
	for _, x in { -1, 1 } do
		local px = x * (WIDTH / 2 - 0.06)
		ghost(part(model, "BackPost", Vector3.new(0.12, GLASS_HEIGHT, 0.12), at * CFrame.new(px, BASE_HEIGHT + GLASS_HEIGHT / 2, backZ), Palette.Gilt, Enum.Material.Metal))
		ghost(part(model, "FrontPost", Vector3.new(0.12, GLASS_HEIGHT, 0.12), at * CFrame.new(px, BASE_HEIGHT + GLASS_HEIGHT / 2, frontZ), Palette.Gilt, Enum.Material.Metal))
	end
	ghost(part(model, "TopRailFront", Vector3.new(WIDTH, 0.12, 0.12), at * CFrame.new(0, top + 0.06, frontZ), Palette.Gilt, Enum.Material.Metal))
	ghost(part(model, "TopRailBack", Vector3.new(WIDTH, 0.12, 0.12), at * CFrame.new(0, top + 0.06, backZ), Palette.Gilt, Enum.Material.Metal))
	ghost(part(model, "BottomRail", Vector3.new(WIDTH, 0.14, 0.14), at * CFrame.new(0, BASE_HEIGHT + 0.07, -DEPTH / 2 + 0.07), Palette.Gilt, Enum.Material.Metal))

	-- Glass: a sloped front (from the bottom front edge up to the top rail), two sides,
	-- a back and a top, each inset so no two panes touch.
	local bottomFront = Vector3.new(0, BASE_HEIGHT + 0.14, -DEPTH / 2 + 0.07)
	local topFront = Vector3.new(0, top - 0.02, frontZ)
	local slope = (topFront - bottomFront)
	local sloped = CFrame.lookAt((bottomFront + topFront) / 2, (bottomFront + topFront) / 2 + slope) * CFrame.Angles(math.rad(90), 0, 0)
	glassPane(model, "FrontGlass", Vector3.new(WIDTH - 0.3, slope.Magnitude - 0.1, PANE), at * sloped)
	glassPane(model, "TopGlass", Vector3.new(WIDTH - 0.3, PANE, backZ - frontZ - 0.2), at * CFrame.new(0, top + 0.02, (frontZ + backZ) / 2))
	glassPane(model, "BackGlass", Vector3.new(WIDTH - 0.3, GLASS_HEIGHT - 0.3, PANE), at * CFrame.new(0, BASE_HEIGHT + GLASS_HEIGHT / 2, backZ))
	for _, x in { -1, 1 } do
		glassPane(model, "SideGlass", Vector3.new(PANE, GLASS_HEIGHT - 0.3, DEPTH - 0.4), at * CFrame.new(x * (WIDTH / 2 - 0.06), BASE_HEIGHT + GLASS_HEIGHT / 2, 0.1))
	end
	local shelf = ghost(part(model, "Shelf", Vector3.new(WIDTH - 0.5, 0.06, 1.5), at * CFrame.new(0, SHELF_Y, 0.4), Palette.Moonglow, Enum.Material.Glass))
	shelf.Transparency = 0.45
	shelf.CastShadow = false

	-- A strand of tiny fairy lights along the top front rail, and a moon finial.
	for i = 0, 9 do
		local x = -WIDTH / 2 + 0.3 + i * (WIDTH - 0.6) / 9
		local sag = math.sin(i / 9 * math.pi) * 0.22
		ghost(ball(model, "TinyBulb", Vector3.new(0.16, 0.16, 0.16), at * CFrame.new(x, top - 0.12 - sag, frontZ - 0.16), if i % 3 == 0 then Palette.Rose else Palette.FairyWarm, Enum.Material.Neon))
	end
	local moonAt = at * CFrame.new(0, top + 0.6, (frontZ + backZ) / 2) * CFrame.Angles(0, math.rad(90), 0)
	local moon = part(model, "Moon", Vector3.new(0.12, 0.9, 0.9), moonAt, Palette.Starlight, Enum.Material.Neon)
	moon.Shape = Enum.PartType.Cylinder
	ghost(moon)
	local bite = part(model, "MoonBite", Vector3.new(0.16, 0.78, 0.78), moonAt * CFrame.new(0, 0.12, 0.25), Palette.Gilt, Enum.Material.Metal)
	bite.Shape = Enum.PartType.Cylinder
	ghost(bite)
	ghost(part(model, "MoonStem", Vector3.new(0.1, 0.2, 0.1), at * CFrame.new(0, top + 0.18, (frontZ + backZ) / 2), Palette.Gilt, Enum.Material.Metal))

	-- Warm light inside, from an invisible part (so it doesn't flicker with the glass).
	local glow = ghost(part(model, "CaseGlow", Vector3.new(0.2, 0.2, 0.2), at * CFrame.new(0, top - 0.4, 0.4), Palette.FairyWarm))
	glow.Transparency = 1
	Build.light(glow, Palette.FairyWarm, 8, 0.6)

	-- The station: an invisible box around the case that holds the prompts and blocks
	-- players walking through it.
	local hitbox = part(model, "CaseHitbox", Vector3.new(WIDTH + 0.2, top + 0.3, DEPTH + 0.2), at * CFrame.new(0, (top + 0.3) / 2, 0), Palette.Moonglow)
	hitbox.Transparency = 1
	hitbox.CastShadow = false
	hitbox:SetAttribute("CaseIndex", index)
	local prompt = Build.station(hitbox, "Case", "Place treats", Palette.Starlight, ("Glass showcase %d"):format(index))
	prompt.MaxActivationDistance = 9
	Build.quickKeys(prompt, "Open the shop window")

	-- A little label on the base.
	local tag = ghost(part(model, "Label", Vector3.new(2.4, 0.5, 0.05), at * CFrame.new(0, 0.75, -DEPTH / 2 - 0.08), Palette.Maroon, Enum.Material.SmoothPlastic))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.Parent = tag
	local label = Instance.new("TextLabel")
	label.Name = "CaseLabel"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.TextScaled = true
	Ornaments.letters(label, 1)
	label.Text = "Fresh treats"
	label.Parent = gui

	model.Parent = parent
	return model
end

export type SlotItem = { recipeId: string, enchanted: boolean? }

-- Redraws the treats inside a case. `items` is slot number -> what's there.
function Showcase.fill(model: Model, origin: CFrame, index: number, items: { [number]: SlotItem }): Folder
	local old = model:FindFirstChild("Treats")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Treats"
	local at = Showcase.frame(origin, index)
	for slot, item in items do
		local treat = TreatModels.build(item.recipeId, folder, slotFrame(at, slot), TREAT_SCALE)
		for _, d in treat:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
			end
		end
		if item.enchanted then
			local sparkle = Build.part(folder, "EnchantedGlow", Vector3.new(0.2, 0.2, 0.2), slotFrame(at, slot) * CFrame.new(0, 0.6, 0), Palette.Starlight)
			sparkle.Transparency = 1
			ghost(sparkle)
			Build.sparkleEmitter(sparkle, Palette.Starlight, 3, "EnchantedSparkle")
		end
	end
	folder.Parent = model
	return folder
end

return Showcase
