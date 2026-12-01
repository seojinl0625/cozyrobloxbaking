--!strict
-- Whimsical glass showcases, like the cases in a real bakery, dotted around the shop.
-- The owner stocks treats into them (E at a case), the treats sit inside on little
-- shelves, and visitors walk up to a case, take what they fancy and pay at the counter
-- (Services/Customers). More cases and more shelf space are Cottage Plans upgrades.
--
-- Each case: a carved walnut base on gilt feet, a glass cabinet with a curved glass
-- top, a glass shelf, a pink scalloped trim, a strand of tiny fairy lights and a
-- crescent-moon finial. Up to MaxSlots treats: the top shelf first, then the bottom.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))
local Build = require(script.Parent:WaitForChild("Build"))
local TreatModels = require(script.Parent:WaitForChild("TreatModels"))

local part, ball, ghost = Build.part, Build.ball, Build.ghost

local Showcase = {}

-- Where the cases stand (cottage-local). `front` is the way the glass faces, towards
-- where a customer stands to choose. The first case is there from the start.
Showcase.Cases = {
	{ position = Vector3.new(-14, 0, 1), front = Vector3.new(0, 0, 1) },
	{ position = Vector3.new(14, 0, 1), front = Vector3.new(0, 0, 1) },
	{ position = Vector3.new(22, 0, 12), front = Vector3.new(-1, 0, 0) },
	{ position = Vector3.new(-22, 0, 12), front = Vector3.new(1, 0, 0) },
}
Showcase.MaxSlots = 8

local WIDTH, DEPTH = 6, 3
local BASE_HEIGHT = 1.6
local GLASS_HEIGHT = 2.8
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
	return case.position + case.front * 3.6
end

local function slotFrame(caseFrame: CFrame, slot: number): CFrame
	local shelf = if slot <= 4 then BASE_HEIGHT + GLASS_HEIGHT / 2 + 0.06 else BASE_HEIGHT
	local x = SLOT_X[(slot - 1) % 4 + 1]
	-- Treats face the shopper (front of the case).
	return caseFrame * CFrame.new(x, shelf, -0.1) * CFrame.Angles(0, math.pi, 0)
end

-- Builds one empty case into the cottage template. Returns the model; its glass is the
-- station (BakeryStation "Case", CaseIndex), so E fills it and F opens the menu.
function Showcase.build(parent: Instance, origin: CFrame, index: number): Model
	local model = Instance.new("Model")
	model.Name = ("Showcase%d"):format(index)
	model:SetAttribute("ShowcaseIndex", index)
	local at = Showcase.frame(origin, index)

	-- Carved base on little gilt bun feet.
	part(model, "CaseBase", Vector3.new(WIDTH, BASE_HEIGHT - 0.3, DEPTH), at * CFrame.new(0, 0.3 + (BASE_HEIGHT - 0.3) / 2, 0), Palette.Walnut, Enum.Material.Wood)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			ghost(ball(model, "Foot", Vector3.new(0.5, 0.6, 0.5), at * CFrame.new(x * (WIDTH / 2 - 0.4), 0.3, z * (DEPTH / 2 - 0.4)), Palette.Gilt, Enum.Material.Metal))
		end
	end
	-- Scalloped pink trim along the front of the base.
	for i = 0, 7 do
		ghost(ball(model, "Scallop", Vector3.new(0.75, 0.5, 0.2), at * CFrame.new(-WIDTH / 2 + 0.4 + i * 0.74, BASE_HEIGHT - 0.25, -DEPTH / 2 - 0.05), Palette.PinkIcing))
	end
	ghost(part(model, "BaseTop", Vector3.new(WIDTH + 0.2, 0.1, DEPTH + 0.2), at * CFrame.new(0, BASE_HEIGHT - 0.05, 0), Palette.Gilt, Enum.Material.Metal))

	-- The glass cabinet, with gilt corner posts and a glass shelf.
	local glassAt = at * CFrame.new(0, BASE_HEIGHT + GLASS_HEIGHT / 2, 0)
	local glass = part(model, "Glass", Vector3.new(WIDTH, GLASS_HEIGHT, DEPTH), glassAt, Palette.Moonglow, Enum.Material.Glass)
	glass.Transparency = 0.82
	glass.CastShadow = false
	glass:SetAttribute("BakeryStation", "Case")
	glass:SetAttribute("CaseIndex", index)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			ghost(part(model, "Post", Vector3.new(0.14, GLASS_HEIGHT, 0.14), at * CFrame.new(x * WIDTH / 2, BASE_HEIGHT + GLASS_HEIGHT / 2, z * DEPTH / 2), Palette.Gilt, Enum.Material.Metal))
		end
	end
	local shelf = ghost(part(model, "Shelf", Vector3.new(WIDTH - 0.3, 0.08, DEPTH - 0.3), at * CFrame.new(0, BASE_HEIGHT + GLASS_HEIGHT / 2, 0), Palette.Moonglow, Enum.Material.Glass))
	shelf.Transparency = 0.5

	-- Curved glass top: a half cylinder lying along the case.
	local dome = part(model, "GlassDome", Vector3.new(WIDTH, DEPTH, DEPTH), at * CFrame.new(0, BASE_HEIGHT + GLASS_HEIGHT, 0), Palette.Moonglow, Enum.Material.Glass)
	dome.Shape = Enum.PartType.Cylinder
	dome.Transparency = 0.82
	ghost(dome)
	ghost(part(model, "TopRail", Vector3.new(WIDTH + 0.1, 0.12, 0.12), at * CFrame.new(0, BASE_HEIGHT + GLASS_HEIGHT + DEPTH / 2, 0), Palette.Gilt, Enum.Material.Metal))

	-- A strand of tiny fairy lights along the front edge, and a moon on top.
	for i = 0, 9 do
		local x = -WIDTH / 2 + 0.3 + i * (WIDTH - 0.6) / 9
		local sag = math.sin(i / 9 * math.pi) * 0.25
		ghost(ball(model, "TinyBulb", Vector3.new(0.18, 0.18, 0.18), at * CFrame.new(x, BASE_HEIGHT + GLASS_HEIGHT - 0.1 - sag, -DEPTH / 2 - 0.08), if i % 3 == 0 then Palette.Rose else Palette.FairyWarm, Enum.Material.Neon))
	end
	local moonAt = at * CFrame.new(0, BASE_HEIGHT + GLASS_HEIGHT + DEPTH / 2 + 0.55, 0) * CFrame.Angles(0, math.rad(90), 0)
	local moon = part(model, "Moon", Vector3.new(0.12, 0.9, 0.9), moonAt, Palette.Starlight, Enum.Material.Neon)
	moon.Shape = Enum.PartType.Cylinder
	ghost(moon)
	local bite = part(model, "MoonBite", Vector3.new(0.14, 0.78, 0.78), moonAt * CFrame.new(0, 0.12, 0.25), Palette.Gilt, Enum.Material.Metal)
	bite.Shape = Enum.PartType.Cylinder
	ghost(bite)
	Build.light(glass, Palette.FairyWarm, 9, 0.7)

	-- E fills the case from the shop window; F opens the shop window menu.
	local prompt = Build.station(glass, "Case", "Fill with treats", Palette.Starlight, ("Glass showcase %d"):format(index))
	prompt.MaxActivationDistance = 9
	Build.quickKeys(prompt, "Open the shop window")

	-- Little price-tag style label on the base.
	local tag = ghost(part(model, "Label", Vector3.new(2.4, 0.6, 0.05), at * CFrame.new(0, 0.85, -DEPTH / 2 - 0.03), Palette.Parchment, Enum.Material.SmoothPlastic))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.Parent = tag
	local label = Instance.new("TextLabel")
	label.Name = "CaseLabel"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fondamento
	label.TextScaled = true
	label.TextColor3 = Palette.Ink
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
