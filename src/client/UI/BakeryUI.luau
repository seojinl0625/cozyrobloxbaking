--!strict
-- All of the cottage's screens: the HUD, a storybook window with a tab for each
-- station, stacked notifications and a welcome popup. Tabs are rebuilt from the
-- latest server snapshot whenever it changes.
--
-- The window layout (sidebar tabs with a sliding marker, draggable title bar with
-- three dots, sliding notification cards with a timer bar, modal popups) borrows
-- the look of WindUI (github.com/Footagesus/WindUI, MIT). None of its code is used:
-- WindUI is built to be fetched with HttpGet + loadstring, which a published game
-- can't do, and its dark hub style doesn't fit the cottage. See docs/STYLE_GUIDE.md.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Palette = require(Config:WaitForChild("Palette"))
local Ingredients = require(Config:WaitForChild("Ingredients"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Customers = require(Config:WaitForChild("Customers"))
local Shop = require(Config:WaitForChild("Shop"))
local Decor = require(Config:WaitForChild("Decor"))
local Market = require(Config:WaitForChild("Market"))
local Workers = require(Config:WaitForChild("Workers"))
local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))

local Widgets = require(script.Parent:WaitForChild("Widgets"))
local Ornaments = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ornaments"))
local TreatBar = require(script.Parent.Parent:WaitForChild("TreatBar"))
local InputHints = require(script.Parent.Parent:WaitForChild("InputHints"))

type Request = (action: string, a: any?, b: any?) -> ()

local PANELS: { { id: string, title: string, icon: string, short: string, station: boolean? } } = {
	-- Station panels (station = true) only open when you walk up to that station and
	-- press E; they aren't in the bottom bar or the sidebar, and close when you walk off.
	{ id = "Garden", title = "Enchanted Garden", icon = "🌱", short = "Garden", station = true },
	{ id = "Pot", title = "Mixing Pot", icon = "🥣", short = "Mix", station = true },
	{ id = "Oven", title = "Clay Ovens", icon = "🔥", short = "Bake", station = true },
	{ id = "Display", title = "Shop Window", icon = "🍰", short = "Sell" },
	{ id = "Wishes", title = "Wishing Well", icon = "💌", short = "Wishes" },
	{ id = "Recipes", title = "Recipe Spellbook", icon = "📖", short = "Recipes" },
	{ id = "Upgrades", title = "Cottage Plans", icon = "🏡", short = "Upgrades" },
	{ id = "Shop", title = "Furniture & Rooms", icon = "🛋️", short = "Furnish" },
	{ id = "Workers", title = "Shop Helpers", icon = "🍳", short = "Staff" },
	{ id = "Market", title = "Town Market", icon = "🎪", short = "Market" },
}

local CURRENCY = Constants.CurrencyIcon
local CLOSE_ACTION = "CozyCloseMenu"
local ENCHANTED = Constants.EnchantedIcon

local BakeryUI = {}

local state: any = nil
local clockOffset = 0 -- server os.time() minus local os.clock()
local currentPanel: string? = nil
local stationAnchor: Vector3? = nil -- where you stood when a station panel opened
local stationReach = 16
local request: Request = function() end

local gui: ScreenGui
local coinsLabel: TextLabel
local wishesLabel: TextLabel
local clockLabel: TextLabel
local panel: Frame
local panelTitle: TextLabel
local content: ScrollingFrame

local function serverNow(): number
	return os.clock() + clockOffset
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	if seconds >= 60 then
		return ("%d:%02d"):format(seconds // 60, seconds % 60)
	end
	return ("%ds"):format(seconds)
end

local function ingredientList(needs: { [string]: number }): string
	local parts = {}
	for _, ingredient in Ingredients.List do
		local amount = needs[ingredient.id]
		if amount then
			table.insert(parts, ("%s%d"):format(ingredient.icon, amount))
		end
	end
	return table.concat(parts, "  ")
end

-- Countdowns -------------------------------------------------------------------
-- Timed rows (growing crops, stirring batter, baking, market restock) keep their
-- tab steady: once a second only their text changes, and the tab is rebuilt only
-- when a timer runs out (so the right button can appear) or something it watches
-- changes. Buttons don't vanish and reappear under the player's finger.

local liveTexts: { { label: TextLabel, text: () -> string } } = {}
local flipAt = math.huge -- serverNow() when the open tab next needs a rebuild
local watchKey: (() -> string)? = nil -- rebuild when this returns something new
local lastKey = ""

local function live(label: TextLabel, text: () -> string)
	label.Text = text()
	table.insert(liveTexts, { label = label, text = text })
end

local function flipsAt(t: number)
	if t < flipAt then
		flipAt = t
	end
end

local function clearContent()
	table.clear(liveTexts)
	flipAt = math.huge
	watchKey = nil
	for _, child in content:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

-- Panels -----------------------------------------------------------------------

local renderers: { [string]: () -> () } = {}

local function note(order: number, text: string): TextLabel
	return Widgets.wrapLabel(content, text, 14, {
		LayoutOrder = order,
		Font = Enum.Font.SourceSansItalic,
		TextColor3 = Palette.Walnut,
		Size = UDim2.new(1, -24, 0, 0),
	})
end

local function heading(order: number, text: string): TextLabel
	return Widgets.wrapLabel(content, text, 16, {
		LayoutOrder = order,
		Font = Widgets.HeadingFont,
		Size = UDim2.new(1, -16, 0, 0),
	})
end

local function smallButton(row: Frame, text: string, enabled: boolean, onClick: () -> ())
	Widgets.rowButton(row, text, enabled, onClick, true)
end

function renderers.Pantry()
	local data = state.data
	heading(0, "Everyday basics. The magic ones grow in the garden.")
	for i, ingredient in Ingredients.Pantry do
		local price = ingredient.price :: number
		local have = data.ingredients[ingredient.id] or 0
		local row = Widgets.row(
			content,
			i,
			ingredient.icon,
			ingredient.name,
			("%d %s each  ·  you have %d"):format(price, CURRENCY, have),
			"Buy 1",
			data.coins >= price,
			function()
				request("BuyIngredient", ingredient.id, 1)
			end
		)
		smallButton(row, "x5", data.coins >= price * 5, function()
			request("BuyIngredient", ingredient.id, 5)
		end)
	end
end

-- A "buy more room" row for an expansion upgrade (garden beds, ovens, pot size).
local function expandRow(order: number, upgradeId: string, subtitle: string)
	local upgrade = Upgrades.ById[upgradeId]
	local data = state.data
	local level = data.upgrades[upgradeId] or 0
	local cost = Upgrades.costFor(upgradeId, level)
	Widgets.row(
		content,
		order,
		upgrade.icon,
		upgrade.name,
		if cost then subtitle else "As big as it gets!",
		if cost then ("%d %s"):format(cost, CURRENCY) else "Maxed",
		cost ~= nil and data.coins >= cost,
		function()
			request("BuyUpgrade", upgradeId)
		end,
		Palette.Gilt
	)
end

function renderers.Garden()
	local data = state.data
	local beds = Upgrades.gardenBedCount(data.upgrades)
	local order = 0
	local firstFree: number? = nil
	local anyRipe = false

	for bed = 1, beds do
		order += 1
		local plot = data.garden[tostring(bed)]
		local crop = plot and Ingredients.ById[plot.cropId]
		if plot and crop then
			local remaining = plot.readyAt - serverNow()
			if remaining <= 0 then
				anyRipe = true
				Widgets.row(content, order, crop.icon, ("Bed %d"):format(bed), ("%d %s are ripe!"):format(crop.yield or 1, crop.name), nil, false, nil, Palette.Starlight)
			else
				local _, sub = Widgets.row(content, order, crop.icon, ("Bed %d"):format(bed), "", nil, false, nil)
				local readyAt, name = plot.readyAt, crop.name
				live(sub, function()
					return ("Growing %s  ·  %s left"):format(name, formatTime(readyAt - serverNow()))
				end)
				flipsAt(readyAt)
			end
		else
			firstFree = firstFree or bed
			Widgets.row(content, order, "🟫", ("Bed %d"):format(bed), "Freshly turned soil", nil, false, nil)
		end
	end

	order += 1
	Widgets.row(content, order, "🧺", "Harvest", "Gather everything that's ripe", "Harvest", anyRipe, function()
		request("HarvestAll")
	end)
	order += 1
	expandRow(order, "GardenBeds", ("Expand the garden: you have %d beds"):format(beds))

	order += 1
	heading(order, if firstFree then "Plant a seed:" else "Every bed is busy growing.")

	for _, crop in Ingredients.Garden do
		order += 1
		local seconds = Upgrades.growSeconds(crop.growSeconds :: number, data.upgrades)
		local seedPrice = crop.seedPrice :: number
		Widgets.row(
			content,
			order,
			crop.icon,
			crop.name,
			("%d %s  ·  %s  ·  gives %d  ·  have %d"):format(seedPrice, CURRENCY, formatTime(seconds), crop.yield or 1, data.ingredients[crop.id] or 0),
			"Plant",
			firstFree ~= nil and data.coins >= seedPrice,
			function()
				request("PlantSeed", crop.id, firstFree)
			end
		)
	end
end

-- The pot's batter as one row: empty, stirring, or ready to pour into an oven.
local function potRow(order: number, freeOven: number?)
	local pot = state.data.pot
	local recipe = pot.recipeId and Recipes.ById[pot.recipeId]
	if not recipe then
		Widgets.row(content, order, "🥣", "Enchanted Mixing Pot", "Empty. Pick a recipe to mix.", nil, false, nil, Palette.Moonglow)
		return
	end
	local remaining = (pot.readyAt or 0) - serverNow()
	local batches = pot.batches or 1
	local batchText = if batches > 1 then ("%d batches of "):format(batches) else ""
	if remaining > 0 then
		local _, sub = Widgets.row(content, order, "🥣", ("Stirring %s%s batter"):format(batchText, recipe.name), "", nil, false, nil, recipe.glow)
		local readyAt = pot.readyAt :: number
		live(sub, function()
			return ("The spoon is stirring by itself  ·  %s left"):format(formatTime(readyAt - serverNow()))
		end)
		flipsAt(readyAt)
	else
		Widgets.row(
			content,
			order,
			recipe.icon,
			("%s%s batter is ready!"):format(batchText, recipe.name),
			if freeOven then "Pour it into a clay oven to bake" else "Every oven is busy, collect one first",
			"Bake",
			freeOven ~= nil,
			function()
				request("StartBake", freeOven)
			end,
			recipe.glow
		)
	end
end

local function firstFreeOven(): number?
	for slot = 1, Upgrades.ovenCount(state.data.upgrades) do
		if not state.data.ovens[tostring(slot)] then
			return slot
		end
	end
	return nil
end

-- A 3D picture of an ingredient: its little model (published by the server in
-- ReplicatedStorage.IngredientPreviews) in a ViewportFrame, or its emoji until then.
local previewFolder: Instance? = nil
local function ingredientPicture(parent: Instance, ingredientId: string, size: number): GuiObject
	local ingredient = Ingredients.ById[ingredientId]
	local folder = previewFolder or ReplicatedStorage:FindFirstChild("IngredientPreviews")
	previewFolder = folder
	local source = if folder then folder:FindFirstChild(ingredientId) else nil
	if not source or not source:IsA("Model") then
		return Widgets.label(parent, if ingredient then ingredient.icon else "?", math.floor(size * 0.55), {
			Name = "Picture",
			Size = UDim2.fromOffset(size, size),
			Font = Enum.Font.SourceSans,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	end
	local view = Instance.new("ViewportFrame")
	view.Name = "Picture"
	view.Size = UDim2.fromOffset(size, size)
	view.BackgroundColor3 = Palette.Cream
	view.Ambient = Color3.fromRGB(200, 190, 170)
	view.LightColor = Color3.fromRGB(255, 240, 214)
	view.LightDirection = Vector3.new(-0.4, -1, 0.6)
	Widgets.corner(view, 12)
	local model = source:Clone() :: Model
	model.Parent = view
	local box, extents = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local radius = extents.Magnitude / 2
	local distance = radius / math.tan(math.rad(camera.FieldOfView / 2)) * 1.05
	-- The labelled front faces -Z; look at it from a little above and to one side.
	local direction = Vector3.new(0.45, 0.5, -1).Unit
	camera.CFrame = CFrame.lookAt(box.Position + direction * distance, box.Position)
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

-- The mixing pot's recipe screen: choose a recipe, see each ingredient as a 3D
-- picture with how many it needs and how many are in the pantry, add them (all at
-- once for one batch, or one at a time, with undo), then Mix batter and Bake batch.
function renderers.Pot()
	local data = state.data
	local pot = data.pot
	local potBusy = pot.recipeId ~= nil
	local freeOven = firstFreeOven()
	potRow(0, freeOven)
	local order = 1

	heading(order, "Choose a recipe")
	order += 1
	local strip = Instance.new("ScrollingFrame")
	strip.Name = "RecipeStrip"
	strip.LayoutOrder = order
	strip.BackgroundTransparency = 1
	strip.BorderSizePixel = 0
	strip.Size = UDim2.new(1, -16, 0, 80)
	strip.ScrollingDirection = Enum.ScrollingDirection.X
	strip.AutomaticCanvasSize = Enum.AutomaticSize.X
	strip.CanvasSize = UDim2.new()
	strip.ScrollBarThickness = 4
	strip.Parent = content
	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.Padding = UDim.new(0, 6)
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.Parent = strip
	order += 1
	for i, recipe in Recipes.List do
		if data.recipes[recipe.id] then
			local chosen = pot.choice == recipe.id
			local b = Instance.new("TextButton")
			b.LayoutOrder = i
			b.AutoButtonColor = not potBusy
			b.Text = ""
			b.Size = UDim2.fromOffset(88, 72)
			b.BackgroundColor3 = if chosen then Palette.Butter else Palette.Cream
			Widgets.corner(b, 12)
			Widgets.stroke(b, if chosen then recipe.glow else Palette.Parchment, if chosen then 3 else 1.5)
			b.Parent = strip
			Widgets.label(b, recipe.icon, 24, {
				Font = Enum.Font.SourceSans,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, 0, 0, 34),
			})
			Widgets.label(b, recipe.name, 11, {
				Font = Widgets.HeadingFont,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextWrapped = true,
				Position = UDim2.fromOffset(3, 34),
				Size = UDim2.new(1, -6, 0, 34),
			})
			if not potBusy and not chosen then
				b.Activated:Connect(function()
					request("ChoosePotRecipe", recipe.id)
				end)
			end
		end
	end

	local recipe = if pot.choice then Recipes.ById[pot.choice] else nil
	if not recipe then
		note(order, "Tap a recipe above to see what goes in it.")
		order += 1
	else
		local bakeTime = formatTime(Upgrades.bakeSeconds(recipe.bakeSeconds, data.upgrades))
		Widgets.row(
			content,
			order,
			recipe.icon,
			recipe.name,
			("One batch  ·  mixes in %s, bakes in %s  ·  sells for %d %s"):format(formatTime(Constants.MixSeconds), bakeTime, recipe.sellPrice, CURRENCY),
			nil,
			false,
			nil,
			recipe.glow
		)
		order += 1

		-- One card per ingredient: picture, name, how many are in the pot out of how
		-- many it needs, pantry stock, and Add 1 / undo.
		local added = (not potBusy and pot.added) or {}
		local complete = true
		local canAddAny = false
		local missingText = {}
		local grid = Instance.new("Frame")
		grid.Name = "Ingredients"
		grid.LayoutOrder = order
		grid.BackgroundTransparency = 1
		grid.Size = UDim2.new(1, -8, 0, 0)
		grid.AutomaticSize = Enum.AutomaticSize.Y
		grid.Parent = content
		local gridLayout = Instance.new("UIGridLayout")
		gridLayout.CellSize = UDim2.fromOffset(136, 196)
		gridLayout.CellPadding = UDim2.fromOffset(8, 8)
		gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
		gridLayout.Parent = grid
		order += 1

		for i, ingredient in Ingredients.List do
			local needed = recipe.ingredients[ingredient.id]
			if not needed then
				continue
			end
			local inPot = if potBusy then needed else added[ingredient.id] or 0
			local have = data.ingredients[ingredient.id] or 0
			local done = inPot >= needed
			if not done then
				complete = false
				if have > 0 then
					canAddAny = true
				end
				if have < needed - inPot then
					table.insert(missingText, ("%d %s"):format(needed - inPot - have, ingredient.name))
				end
			end

			local card = Instance.new("Frame")
			card.Name = ingredient.id
			card.LayoutOrder = i
			card.BackgroundColor3 = Palette.Butter
			Widgets.corner(card, 12)
			Widgets.stroke(card, if done then Palette.Sage else Palette.Parchment, if done then 3 else 2)
			card.Parent = grid

			local picture = ingredientPicture(card, ingredient.id, 72)
			picture.AnchorPoint = Vector2.new(0.5, 0)
			picture.Position = UDim2.new(0.5, 0, 0, 8)
			Widgets.label(card, ingredient.name, 14, {
				Font = Widgets.HeadingFont,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextWrapped = false,
				Position = UDim2.fromOffset(4, 84),
				Size = UDim2.new(1, -8, 0, 18),
			})
			Widgets.label(card, if potBusy then "Mixed ✓" elseif done then ("%d/%d in the pot ✓"):format(inPot, needed) else ("%d/%d in the pot"):format(inPot, needed), 13, {
				Name = "Count",
				Font = Enum.Font.GothamBold,
				TextColor3 = if done then Palette.SageDark else Palette.Ink,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 104),
				Size = UDim2.new(1, -8, 0, 16),
			})
			Widgets.label(card, if have == 0 and not done then (if ingredient.source == "Garden" then "Pantry: 0 · grow more" else "Pantry: 0 · buy more") else ("Pantry: %d"):format(have), 12, {
				Name = "Stock",
				TextColor3 = if have == 0 and not done then Palette.Rose else Palette.Walnut,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 122),
				Size = UDim2.new(1, -8, 0, 16),
			})
			local undo = Widgets.button(card, "↩", not potBusy and inPot > 0, function()
				request("TakeFromPot", ingredient.id)
			end)
			undo.Size = UDim2.fromOffset(40, Widgets.ButtonHeight)
			undo.Position = UDim2.new(0, 6, 1, -46)
			local addOne = Widgets.button(card, if done then "Added" else "Add 1", not potBusy and not done and have > 0, function()
				request("DropIngredient", ingredient.id)
			end)
			addOne.Size = UDim2.new(1, -58, 0, Widgets.ButtonHeight)
			addOne.Position = UDim2.new(0, 52, 1, -46)
		end

		-- The three steps as one row of big buttons: Add all, Mix batter, Bake batch.
		local size = Upgrades.potBatches(data.upgrades)
		local extra = size - 1
		for id, needed in recipe.ingredients do
			extra = math.min(extra, (data.ingredients[id] or 0) // needed)
		end
		local batches = 1 + math.max(0, extra)
		local ready = potBusy and (pot.readyAt or 0) <= serverNow()

		local bar = Instance.new("Frame")
		bar.Name = "Steps"
		bar.LayoutOrder = order
		bar.BackgroundTransparency = 1
		bar.Size = UDim2.new(1, -8, 0, 0)
		bar.AutomaticSize = Enum.AutomaticSize.Y
		bar.Parent = content
		local barLayout = Instance.new("UIListLayout")
		barLayout.FillDirection = Enum.FillDirection.Horizontal
		barLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		barLayout.SortOrder = Enum.SortOrder.LayoutOrder
		barLayout.Padding = UDim.new(0, 8)
		barLayout.Wraps = true
		barLayout.Parent = bar
		order += 1
		local steps = {
			{ text = "Add all", enabled = not potBusy and not complete and canAddAny, go = function()
				request("FillPot")
			end },
			{ text = if batches > 1 and complete then ("Mix batter ×%d"):format(batches) else "Mix batter", enabled = not potBusy and complete, go = function()
				request("MixPot", batches)
			end },
			{ text = "Bake batch", enabled = ready and freeOven ~= nil, go = function()
				request("StartBake", freeOven)
			end },
		}
		for i, step in steps do
			local b = Widgets.button(bar, ("%d. %s"):format(i, step.text), step.enabled, step.go)
			b.LayoutOrder = i
			b.Size = UDim2.fromOffset(136, 44)
		end

		-- One line saying what happens next.
		local nextStep
		if potBusy and not ready then
			nextStep = "The spoon is stirring. Bake batch lights up when the batter is ready."
		elseif ready and not freeOven then
			nextStep = "Every oven is busy. Collect a bake first, then Bake batch."
		elseif ready then
			nextStep = "The batter is ready: press Bake batch to pour it into a clay oven."
		elseif complete then
			nextStep = if size > 1
				then ("Everything's in! Mix batter mixes %d batch%s (extra batches come straight from your pantry)."):format(batches, if batches == 1 then "" else "es")
				else "Everything's in! Press Mix batter."
		elseif #missingText > 0 then
			nextStep = ("Not enough in the pantry: still need %s. Basics come from the peddler's cart; the magic grows in the garden."):format(table.concat(missingText, ", "))
		else
			nextStep = "Press Add all to put in one batch, or Add 1 at a time."
		end
		note(order, nextStep)
		order += 1
	end
	expandRow(order, "PotSize", ("More mixing space: your pot holds %d batch%s"):format(Upgrades.potBatches(data.upgrades), if Upgrades.potBatches(data.upgrades) == 1 then "" else "es"))
end

function renderers.Oven()
	local data = state.data
	local ovenCount = Upgrades.ovenCount(data.upgrades)
	local order = 0
	local anyReady = false

	for slot = 1, ovenCount do
		order += 1
		local oven = data.ovens[tostring(slot)]
		local recipe = oven and Recipes.ById[oven.recipeId]
		local name = if slot == 1 then "Clay Oven" else ("Clay Oven %d"):format(slot)
		if oven and recipe then
			local remaining = oven.readyAt - serverNow()
			if remaining <= 0 then
				anyReady = true
				Widgets.row(content, order, recipe.icon, name, recipe.name .. " is ready!", "Collect", true, function()
					request("Collect", slot)
				end, recipe.glow)
			else
				local _, sub = Widgets.row(content, order, recipe.icon, name, "", nil, false, nil)
				local readyAt, treat = oven.readyAt, recipe.name
				live(sub, function()
					return ("Baking %s  ·  %s left"):format(treat, formatTime(readyAt - serverNow()))
				end)
				flipsAt(readyAt)
			end
		else
			Widgets.row(content, order, "🪵", name, "Embers glowing, waiting for batter", nil, false, nil)
		end
	end

	if anyReady and ovenCount > 1 then
		order += 1
		Widgets.row(content, order, "🧺", "Collect everything", "Take every finished treat out", "Collect all", true, function()
			request("CollectAll")
		end)
	end

	order += 1
	expandRow(order, "Ovens", ("More oven space: you have %d clay oven%s"):format(ovenCount, if ovenCount == 1 then "" else "s"))

	order += 1
	heading(order, "From the enchanted mixing pot:")
	order += 1
	potRow(order, firstFreeOven())
	if not data.pot.recipeId then
		order += 1
		Widgets.row(content, order, "🥣", "Mix some batter", InputHints.format("Walk over to your mixing pot and {e}"), nil, false, nil)
	end
	order += 1
	note(order, ("Each bake has a %d%% chance to come out Enchanted %s"):format(math.floor(Upgrades.enchantChance(data.upgrades) * 100 + 0.5), ENCHANTED))
end

function renderers.Display()
	local data = state.data
	local order = 0
	local total = 0
	for _, recipe in Recipes.List do
		for _, enchanted in { false, true } do
			local pile = if enchanted then data.enchanted else data.goods
			local amount = pile[recipe.id]
			if amount and amount > 0 then
				order += 1
				local price = Upgrades.sellPrice(recipe.sellPrice, data.upgrades, enchanted)
				total += price * amount
				local name = if enchanted then ("%s Enchanted %s"):format(ENCHANTED, recipe.name) else recipe.name
				Widgets.row(content, order, recipe.icon, ("%s  x%d"):format(name, amount), ("%d %s each"):format(price, CURRENCY), nil, false, nil, if enchanted then recipe.glow else nil)
			end
		end
	end
	if order == 0 then
		Widgets.label(content, "The shop window is empty. Mix some batter and bake it first!", 16, { LayoutOrder = 1 })
	else
		note(999, "Tip: wishes at the wishing well pay more than the window does.")
	end
	Widgets.row(content, 1000, CURRENCY, "Sell everything", ("%d %s"):format(total, Constants.CurrencyName:lower()), "Sell", total > 0, function()
		request("SellAll")
	end)

	-- The glass showcases: visitors help themselves from these and pay at the counter.
	local cases = Upgrades.showcaseCount(data.upgrades)
	local slots = Upgrades.showcaseSlots(data.upgrades)
	order = 1001
	heading(order, "Glass showcases")
	order += 1
	note(order, InputHints.format("Stock a case (or {e} at it) and visitors pick a treat themselves, then pay."))
	for index = 1, cases do
		local icons = {}
		local filled = 0
		for slot = 1, slots do
			local item = data.showcase and data.showcase[("%d:%d"):format(index, slot)]
			local recipe = item and Recipes.ById[item.recipeId]
			if recipe then
				filled += 1
				table.insert(icons, recipe.icon .. (if item.enchanted then ENCHANTED else ""))
			else
				table.insert(icons, "·")
			end
		end
		order += 1
		local row = Widgets.row(
			content,
			order,
			"🍰",
			("Showcase %d  ·  %d/%d"):format(index, filled, slots),
			table.concat(icons, " "),
			"Fill",
			filled < slots and total > 0,
			function()
				request("StockCase", index)
			end,
			Palette.Starlight
		)
		smallButton(row, "↩", filled > 0, function()
			request("ClearCase", index)
		end)
	end
	order += 1
	expandRow(order, "Showcases", ("More glass cases around the shop: you have %d"):format(cases))
	order += 1
	expandRow(order, "ShowcaseShelves", ("More room in every case: %d treats each"):format(slots))
end

function renderers.Wishes()
	local data = state.data
	heading(0, "Letters fluttering up from the well:")
	for i, wish in data.wishes do
		local customer = Customers.ById[wish.customerId]
		local recipe = Recipes.ById[wish.recipeId]
		if customer and recipe then
			local have = (data.goods[recipe.id] or 0) + (data.enchanted[recipe.id] or 0)
			local row = Widgets.row(
				content,
				i * 2 - 1,
				customer.icon,
				customer.name,
				("%d× %s %s  ·  have %d"):format(wish.amount, recipe.icon, recipe.name, have),
				("+%d %s"):format(wish.reward, CURRENCY),
				have >= wish.amount,
				function()
					request("GrantWish", i)
				end,
				Palette.Lavender
			)
			smallButton(row, "✕", true, function()
				request("DeclineWish", i)
			end)
			note(i * 2, ('"...%s." %s, %s'):format(wish.reason, customer.name, customer.about))
		end
	end
	note(100, ("Wishes granted: %d. Granting wishes unlocks new spellbook pages."):format(data.stats.wishes or 0))
end

function renderers.Recipes()
	local data = state.data
	local wishes = data.stats.wishes or 0
	for i, recipe in Recipes.List do
		local learned = data.recipes[recipe.id] == true
		local enoughWishes = wishes >= recipe.wishesNeeded
		local subtitle
		if learned or enoughWishes then
			subtitle = ("%s  ·  sells for %d"):format(ingredientList(recipe.ingredients), recipe.sellPrice)
		else
			subtitle = ("🔒 Grant %d wishes to unlock  (%d/%d)"):format(recipe.wishesNeeded, wishes, recipe.wishesNeeded)
		end
		Widgets.row(
			content,
			i * 2 - 1,
			recipe.icon,
			recipe.name,
			subtitle,
			if learned then "Learned" else ("%d %s"):format(recipe.unlockPrice, CURRENCY),
			not learned and enoughWishes and data.coins >= recipe.unlockPrice,
			function()
				request("LearnRecipe", recipe.id)
			end,
			if learned then recipe.glow else nil
		)
		note(i * 2, recipe.flavor)
	end
end

function renderers.Upgrades()
	local data = state.data
	for i, upgrade in Upgrades.List do
		local level = data.upgrades[upgrade.id] or 0
		local cost = Upgrades.costFor(upgrade.id, level)
		Widgets.row(
			content,
			i,
			upgrade.icon,
			("%s  (lv %d/%d)"):format(upgrade.name, level, upgrade.maxLevel),
			upgrade.description,
			if cost then ("%d %s"):format(cost, CURRENCY) else "Maxed",
			cost ~= nil and data.coins >= cost,
			function()
				request("BuyUpgrade", upgrade.id)
			end
		)
	end
end

function renderers.Workers()
	local data = state.data
	local hired = data.workers or {}
	local count = 0
	for _ in hired do
		count += 1
	end
	heading(0, ("%d of %d helpers hired"):format(count, #Workers.List))
	note(1, "Helpers work in your cottage every few seconds, even while you're out at the market. Each one does a single job.")
	local order = 2
	for _, worker in Workers.List do
		local has = hired[worker.id] == true
		Widgets.row(
			content,
			order,
			worker.icon,
			("%s the %s"):format(worker.name, worker.role),
			worker.skill,
			if has then "Hired" else ("%d %s"):format(worker.price, CURRENCY),
			not has and data.coins >= worker.price,
			function()
				request("HireWorker", worker.id)
			end,
			if has then Palette.Sage else nil
		)
		order += 1
	end
end

function renderers.Shop()
	local data = state.data
	local owned = data.owned or {}
	heading(0, ("Comfort %d  ·  %d seats for visitors"):format(Shop.comfort(owned, data.decor), Shop.seats(owned)))
	note(1, "Comfort brings fairy-tale visitors more often and makes them tip more. Seats let more of them wait at once.")
	local order = 2
	for _, kind in { "Room", "Furniture" } do
		heading(order, if kind == "Room" then "New rooms for the cottage" else "Furniture")
		order += 1
		for _, item in Shop.List do
			if item.kind == kind then
				local has = owned[item.id] == true
				local perks = ("+%d comfort"):format(item.comfort)
				if item.seats then
					perks ..= ("  ·  +%d seat%s"):format(item.seats, if item.seats == 1 then "" else "s")
				end
				Widgets.row(
					content,
					order,
					item.icon,
					item.name,
					("%s  ·  %s"):format(item.description, perks),
					if has then "Owned" else ("%d %s"):format(item.price, CURRENCY),
					not has and data.coins >= item.price,
					function()
						request("BuyItem", item.id)
					end,
					if has then Palette.Sage else nil
				)
				order += 1
			end
		end
	end

	-- Decorations from the market: set out up to Decor.Spots at once.
	local shown = data.decor or {}
	heading(order, ("Decorations  ·  %d/%d set out"):format(#shown, Decor.Spots))
	order += 1
	local any = false
	for _, item in Decor.List do
		if owned[item.id] then
			any = true
			local isShown = table.find(shown, item.id) ~= nil
			Widgets.row(
				content,
				order,
				item.icon,
				item.name .. (if item.limited then "  ⭐" else ""),
				("%s  ·  +%d comfort while set out"):format(item.description, item.comfort),
				if isShown then "Put away" else "Set out",
				isShown or #shown < Decor.Spots,
				function()
					request("ToggleDecor", item.id)
				end,
				if isShown then Palette.Lavender else nil
			)
			order += 1
		end
	end
	if not any then
		note(order, "Decorations are sold at the town market. Limited editions (⭐) only turn up now and then!")
	end
end

-- The market tab. Opened from a stall it starts with that stall; you can only buy
-- while standing at the stall (the server checks too).
local marketStall: string? = nil
local MARKET_REACH = 28

local function nearStall(stallId: string): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("StallId") == stallId then
			return (d.Position - root.Position).Magnitude <= MARKET_REACH
		end
	end
	return false
end

function renderers.Market()
	local data = state.data
	local now = Workspace:GetServerTimeNow()
	local cycle = Market.cycle(now)
	local stock = Market.stock(cycle)
	local bought = if data.market and data.market.cycle == cycle then data.market.bought else {}
	live(heading(0, ""), function()
		local left = math.max(0, math.floor(Market.restockIn(Workspace:GetServerTimeNow())))
		return ("Restocks in %d:%02d"):format(left // 60, left % 60)
	end)
	flipsAt(serverNow() + Market.restockIn(now))
	note(1, InputHints.format("Walk up to a stall and {e} to buy from it. ⭐ marks a limited edition."))
	local order = 2
	local stalls = table.clone(Market.Stalls)
	if marketStall then
		table.sort(stalls, function(a, b)
			return a.id == marketStall and b.id ~= marketStall
		end)
	end
	-- Rebuild when you walk up to a stall or away from one (its Buy buttons change).
	watchKey = function()
		local near = {}
		for _, stall in Market.Stalls do
			table.insert(near, if nearStall(stall.id) then "1" else "0")
		end
		return table.concat(near)
	end
	for _, stall in stalls do
		local here = nearStall(stall.id)
		heading(order, ("%s %s%s"):format(stall.icon, stall.name, if here then "  ·  you're here" else ""))
		order += 1
		local offers: { Market.Offer } = stock[stall.id] or {}
		for _, offer in offers do
			local count = bought[offer.key] or 0
			local soldOut = count >= offer.limit
			local icon, name, subtitle
			if offer.kind == "Decor" then
				local item = Decor.ById[offer.id]
				icon = item.icon
				name = (if offer.limited then "⭐ " else "") .. item.name
				subtitle = if data.owned[offer.id] then "You have this one" else item.description
				soldOut = soldOut or data.owned[offer.id] == true
			else
				local ingredient = Ingredients.ById[offer.id]
				icon = ingredient.icon
				name = ("%d× %s"):format(offer.amount, ingredient.name)
				subtitle = ("%d left for you this restock"):format(offer.limit - count)
			end
			Widgets.row(
				content,
				order,
				icon,
				name,
				subtitle,
				if soldOut then "Sold out" else ("%d %s"):format(offer.price, CURRENCY),
				here and not soldOut and data.coins >= offer.price,
				function()
					request("BuyMarket", stall.id, offer.key)
				end,
				if offer.limited then Palette.Starlight else nil
			)
			order += 1
		end
	end
end

local tabButtons: { [string]: TextButton } = {}
local dockButtons: { [string]: TextButton } = {}
local sidebar: ScrollingFrame
local windowScale: UIScale
local panelSubtitle: TextLabel
local notifyStack: Frame
local compact = false
local closeButton: TextButton

local SUBTITLES = {
	Pantry = "Everyday basics for a few glimmer",
	Garden = "Magical crops keep growing while you're away",
	Pot = "Your enchanted mixing pot: step 1",
	Oven = "Your clay ovens: step 2",
	Display = "Sell whatever the wishing well doesn't need",
	Wishes = "Letters from the folk of the wood",
	Recipes = "New treats, unlocked by granting wishes",
	Upgrades = "Make the cottage cosier and quicker",
	Shop = "Spend glimmer to furnish and grow your bakery",
	Market = "Fresh stock every few minutes, and sometimes something rare",
	Workers = "Hire woodland helpers in aprons, each with their own skill",
}

-- Highlight the selected tab (sidebar marker and dock button); nil clears it.
local function moveMarker(panelId: string?)
	for id, b in dockButtons do
		local selected = id == panelId
		b.BackgroundColor3 = if selected then Palette.Blush else Palette.Maroon
		local caption = b:FindFirstChild("Caption") :: TextLabel?
		if caption then
			caption.TextColor3 = if selected then Palette.Maroon else Palette.SignCream
		end
		local ring = b:FindFirstChild("Ring") :: UIStroke?
		if ring then
			ring.Thickness = if selected then 3 else 1.5
		end
		local pip = b:FindFirstChild("Pip") :: Frame?
		if pip then
			pip.Visible = selected
		end
	end
	for id, b in tabButtons do
		local selected = id == panelId
		b.BackgroundTransparency = if selected then 0 else 1
		local label = b:FindFirstChild("Label") :: TextLabel?
		if label then
			label.TextColor3 = if selected then Palette.Ink else Palette.Walnut
		end
		local marker = b:FindFirstChild("Marker") :: Frame?
		if marker then
			TweenService:Create(marker, TweenInfo.new(0.2, Enum.EasingStyle.Quint), { Size = UDim2.fromOffset(4, if selected then 24 else 0) }):Play()
		end
	end
end

local function render()
	if not state then
		return
	end
	coinsLabel.Text = ("%s %d"):format(CURRENCY, state.data.coins)
	wishesLabel.Text = ("💌 %d"):format(state.data.stats.wishes or 0)
	if currentPanel then
		local scroll = content.CanvasPosition
		local strip = content:FindFirstChild("RecipeStrip") :: ScrollingFrame?
		local stripScroll = if strip then strip.CanvasPosition else nil
		-- Remember a gamepad selection inside the tab so it survives the rebuild.
		local selected = GuiService.SelectedObject
		local selectedText, selectedOrder = nil, nil
		if selected and selected:IsA("TextButton") and selected:IsDescendantOf(content) then
			local holder = selected.Parent and selected.Parent.Parent
			selectedText = selected.Text
			selectedOrder = if holder and holder:IsA("GuiObject") then holder.LayoutOrder else nil
		end
		clearContent()
		renderers[currentPanel]()
		local key = watchKey
		lastKey = if key then key() else ""
		content.CanvasPosition = scroll
		local newStrip = content:FindFirstChild("RecipeStrip") :: ScrollingFrame?
		if newStrip and stripScroll then
			newStrip.CanvasPosition = stripScroll
		end
		if selectedText then
			local again: GuiObject = closeButton
			for _, d in content:GetDescendants() do
				if d:IsA("TextButton") and d.Text == selectedText and d.Selectable then
					local holder = d.Parent and d.Parent.Parent
					if not selectedOrder or (holder and holder:IsA("GuiObject") and holder.LayoutOrder == selectedOrder) then
						again = d
						break
					end
				end
			end
			GuiService.SelectedObject = again
		end
	end
end

-- Construction -----------------------------------------------------------------

-- Travel buttons -----------------------------------------------------------------
-- Little buttons at the top of the screen that whisk you to your garden, back home,
-- or to the town market. Moving your own character from the client is fine in Roblox
-- (the client owns its character's physics), so no server request is needed.

local function myStation(stationId: string): BasePart?
	local userId = Players.LocalPlayer.UserId
	local shared: BasePart? = nil
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("BakeryStation") == stationId then
			local owner = d:GetAttribute("Owner")
			if owner == userId then
				return d
			elseif owner == nil and not shared then
				shared = d
			end
		end
	end
	return shared
end

local function myHome(): SpawnLocation?
	local userId = Players.LocalPlayer.UserId
	for _, d in Workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Owner") == userId then
			local spawn = d:FindFirstChildWhichIsA("SpawnLocation", true)
			if spawn then
				return spawn
			end
		end
	end
	return nil
end

local function teleportTo(destination: CFrame?)
	local character = Players.LocalPlayer.Character
	if not destination or not character then
		BakeryUI.toast("Can't find the way there yet. Try again in a moment!")
		return
	end
	BakeryUI.close()
	character:PivotTo(destination)
end

local GROUND_STAND = 3.5 -- character pivot height above flat ground

-- Stand a few studs in front of a station's front face (+Z), looking at it.
local function inFrontOf(target: BasePart?, distance: number): CFrame?
	if not target then
		return nil
	end
	local stand = (target.CFrame * CFrame.new(0, 0, distance)).Position
	local at = Vector3.new(stand.X, GROUND_STAND, stand.Z) -- the village is all on flat ground
	return CFrame.lookAt(at, Vector3.new(target.Position.X, at.Y, target.Position.Z))
end

local TRAVEL = {
	{ icon = "🌱", label = "Garden", go = function(): CFrame?
		return inFrontOf(myStation("Garden"), 5)
	end },
	{ icon = "🏡", label = "Home", go = function(): CFrame?
		local spawn = myHome()
		return if spawn then spawn.CFrame + Vector3.new(0, GROUND_STAND, 0) else nil
	end },
	{ icon = "🎪", label = "Market", go = function(): CFrame?
		local well = myStation("Wishes")
		if not well then
			return nil
		end
		-- The market faces back down the lane (-X), so arrive on the lane side of the well.
		local at = Vector3.new(well.Position.X - 10, GROUND_STAND, well.Position.Z)
		return CFrame.lookAt(at, Vector3.new(well.Position.X, GROUND_STAND, well.Position.Z))
	end },
}

local hud: Frame -- the top-left column: glimmer, wishes, day clock and travel

-- Garden / Home / Market shortcuts, a row in the HUD under the day clock.
local function buildTravel(parent: Frame)
	local bar = Instance.new("Frame")
	bar.Name = "Travel"
	bar.LayoutOrder = 3
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.fromOffset(216, 40)
	bar.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = bar
	for i, place in TRAVEL do
		local b = Instance.new("TextButton")
		b.Name = place.label
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(68, 40)
		b.BackgroundColor3 = Palette.Maroon
		b.Font = Widgets.HeadingFont
		b.TextSize = 13
		b.TextColor3 = Palette.SignCream
		b.Text = ""
		b.AutoButtonColor = true
		Widgets.corner(b, 12)
		Widgets.gradientStroke(b, Palette.Lantern, Palette.PinkHeart, 1.5)
		-- Icon over its name, like the dock, so all three fit a phone's HUD.
		Widgets.label(b, place.icon, 17, {
			Name = "Icon",
			Font = Enum.Font.SourceSans,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 2),
			Size = UDim2.new(1, 0, 0, 20),
		})
		Widgets.label(b, place.label, 11, {
			Name = "Caption",
			Font = Widgets.HeadingFont,
			TextColor3 = b.TextColor3,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.new(0, 0, 1, -17),
			Size = UDim2.new(1, 0, 0, 14),
		})
		b.Activated:Connect(function()
			teleportTo(place.go())
		end)
		b.Parent = bar
	end
end

local function buildHud()
	hud = Instance.new("Frame")
	hud.Name = "Hud"
	hud.BackgroundTransparency = 1
	hud.Position = UDim2.fromOffset(12, 8)
	hud.Size = UDim2.fromOffset(216, 0)
	hud.AutomaticSize = Enum.AutomaticSize.Y
	hud.Parent = gui
	local column = Instance.new("UIListLayout")
	column.SortOrder = Enum.SortOrder.LayoutOrder
	column.Padding = UDim.new(0, 6)
	column.Parent = hud

	local topRow = Instance.new("Frame")
	topRow.Name = "Counters"
	topRow.LayoutOrder = 1
	topRow.BackgroundTransparency = 1
	topRow.Size = UDim2.fromOffset(216, 32)
	topRow.Parent = hud
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 6)
	rowLayout.Parent = topRow

	local function pill(name: string, parent: Instance, order: number, width: number): TextLabel
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.LayoutOrder = order
		frame.Size = UDim2.fromOffset(width, 32)
		frame.BackgroundColor3 = Palette.Blush
		Widgets.corner(frame, 16)
		Widgets.gradientStroke(frame, Palette.Lantern, Palette.PinkHeart, 2)
		frame.Parent = parent
		return Widgets.label(frame, "...", 17, {
			Size = UDim2.fromScale(1, 1),
			Font = Widgets.HeadingFont,
			TextColor3 = Palette.Maroon,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = false,
		})
	end
	coinsLabel = pill("Glimmer", topRow, 1, 130)
	wishesLabel = pill("Wishes", topRow, 2, 80)
	clockLabel = pill("DayClock", hud, 2, 216)
	clockLabel.TextSize = 13
	buildTravel(hud)

	-- The dock: one button per menu along the bottom; the open one lights up.
	local bar = Instance.new("Frame")
	bar.Name = "Shortcuts"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -8) -- right at the bottom (held treats get their own row above, see TreatBar)
	local barCount = 0
	for _, info in PANELS do
		if not info.station then
			barCount += 1
		end
	end
	bar.Size = UDim2.fromOffset(barCount * 50, 48)
	bar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = bar

	for i, info in PANELS do
		if info.station then
			continue
		end
		local b = Instance.new("TextButton")
		b.Name = info.id
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(46, 48)
		b.BackgroundColor3 = Palette.Maroon
		b.Text = ""
		Widgets.corner(b, 12)
		-- Icon on top, its name underneath so every button says what it does.
		Widgets.label(b, info.icon, 19, {
			Name = "Icon",
			Size = UDim2.new(1, 0, 0, 28),
			Position = UDim2.fromOffset(0, 2),
			Font = Enum.Font.SourceSans,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Widgets.label(b, info.short, 10, {
			Name = "Caption",
			Size = UDim2.new(1, -4, 0, 12),
			Position = UDim2.new(0, 2, 1, -16),
			Font = Enum.Font.GothamBold,
			TextColor3 = Palette.SignCream,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local stroke = Instance.new("UIStroke")
		stroke.Name = "Ring"
		stroke.Color = Palette.Lantern
		stroke.Thickness = 1.5
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = b
		-- A little gilt pip under the button marks the open menu.
		local pip = Instance.new("Frame")
		pip.Name = "Pip"
		pip.AnchorPoint = Vector2.new(0.5, 0)
		pip.Position = UDim2.new(0.5, 0, 1, 2)
		pip.Size = UDim2.fromOffset(18, 4)
		pip.BackgroundColor3 = Palette.Lantern
		pip.BorderSizePixel = 0
		pip.Visible = false
		Widgets.corner(pip, 2)
		pip.Parent = b
		b.Activated:Connect(function()
			if currentPanel == info.id then
				BakeryUI.close()
			else
				BakeryUI.open(info.id)
			end
		end)
		b.Parent = bar
		dockButtons[info.id] = b
	end
end

-- Drag a window around by its title bar (mouse or touch).
local function makeDraggable(handle: GuiObject, target: GuiObject)
	local dragging: InputObject? = nil
	local startInput = Vector3.zero
	local startPosition = target.Position
	handle.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			startInput = input.Position
			startPosition = target.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End and dragging == input then
					dragging = nil
				end
			end)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not dragging then
			return
		end
		local isMove = input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging
		if isMove then
			local delta = input.Position - startInput
			target.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
		end
	end)
end

local function buildWindow()
	panel = Instance.new("Frame")
	panel.Name = "Window"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 8)
	panel.Size = UDim2.fromOffset(720, 480) -- fitted to the screen below (fitWindow)
	panel.BackgroundColor3 = Palette.Blush
	panel.Visible = false
	Widgets.corner(panel, 18)
	Widgets.stroke(panel, Palette.Lantern, 3)
	panel.Parent = gui
	windowScale = Instance.new("UIScale")
	windowScale.Parent = panel

	-- Title bar: three little dots, title, a name tag and a big close button.
	local header = Instance.new("Frame")
	header.Name = "TitleBar"
	header.Size = UDim2.new(1, 0, 0, 52)
	header.BackgroundColor3 = Palette.Maroon
	header.Active = true
	Widgets.corner(header, 18)
	header.Parent = panel
	-- Square off the bottom corners of the title bar.
	local filler = Instance.new("Frame")
	filler.BorderSizePixel = 0
	filler.BackgroundColor3 = Palette.Maroon
	filler.Position = UDim2.new(0, 0, 1, -18)
	filler.Size = UDim2.new(1, 0, 0, 18)
	filler.Parent = header
	-- A strip of pink gingham under the title bar, like the tablecloths in the store art.
	local gingham = Ornaments.gingham(panel, 4, 2, 184)
	gingham.Position = UDim2.fromOffset(0, 52)
	makeDraggable(header, panel)

	-- A crescent moon and two sparkles, like the signs in the store art.
	local dots: { GuiObject } = {}
	local charm = Instance.new("Frame")
	charm.Name = "Charm"
	charm.BackgroundTransparency = 1
	charm.Size = UDim2.fromOffset(72, 52)
	charm.ZIndex = 2
	charm.Parent = header
	table.insert(dots, charm)
	Ornaments.crescent(charm, UDim2.fromOffset(32, 26), UDim2.fromOffset(28, 28), Palette.Lantern, Palette.Maroon, 3)
	Ornaments.sparkle(charm, UDim2.fromOffset(12, 16), UDim2.fromOffset(12, 12), Palette.Lantern, 3)
	Ornaments.sparkle(charm, UDim2.fromOffset(56, 38), UDim2.fromOffset(10, 10), Palette.Lantern, 3)

	panelTitle = Widgets.label(header, "", 28, {
		TextColor3 = Palette.SignCream,
		Position = UDim2.fromOffset(88, 4),
		Size = UDim2.new(1, -230, 0, 30),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
	})
	Ornaments.letters(panelTitle, 1.5)
	panelSubtitle = Widgets.label(header, "", 13, {
		TextColor3 = Palette.Blush,
		Position = UDim2.fromOffset(90, 32),
		Size = UDim2.new(1, -230, 0, 16),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
	})

	local tag = Widgets.label(header, ("%s %s"):format(Constants.EnchantedIcon, Constants.GameName), 13, {
		Font = Widgets.HeadingFont,
		TextColor3 = Palette.Maroon,
		BackgroundColor3 = Palette.Blush,
		BackgroundTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(184, 24),
		ZIndex = 2,
	})
	tag.AnchorPoint = Vector2.new(1, 0.5)
	tag.Position = UDim2.new(1, -60, 0.5, 0)
	Widgets.corner(tag, 12)

	-- A proper close button: big enough to hit with a thumb. Backspace and gamepad B
	-- close the window too (see BakeryUI.open).
	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -8, 0.5, 0)
	close.Size = UDim2.fromOffset(44, 40)
	close.BackgroundColor3 = Palette.Rose
	close.Font = Widgets.HeadingFont
	close.TextSize = 20
	close.TextColor3 = Palette.Butter
	close.Text = "✕"
	close.ZIndex = 3
	Widgets.corner(close, 12)
	Widgets.stroke(close, Palette.Lantern, 1.5)
	close.Parent = header
	close.Activated:Connect(function()
		BakeryUI.close()
	end)
	closeButton = close

	-- Sidebar of tabs with a gilt marker that slides to the selected one.
	sidebar = Instance.new("ScrollingFrame")
	sidebar.Name = "Sidebar"
	sidebar.BackgroundColor3 = Palette.Butter
	sidebar.BackgroundTransparency = 0.3
	sidebar.BorderSizePixel = 0
	sidebar.Position = UDim2.fromOffset(8, 66)
	sidebar.Size = UDim2.new(0, 168, 1, -74)
	sidebar.CanvasSize = UDim2.new()
	sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sidebar.ScrollBarThickness = 0
	Widgets.corner(sidebar, 14)
	sidebar.Parent = panel
	Widgets.padding(sidebar, 6)
	local sideList = Instance.new("UIListLayout")
	sideList.SortOrder = Enum.SortOrder.LayoutOrder
	sideList.Padding = UDim.new(0, 4)
	sideList.Parent = sidebar

	for i, info in PANELS do
		if info.station then
			continue
		end
		local b = Instance.new("TextButton")
		b.Name = info.id
		b.LayoutOrder = i
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = Palette.Butter
		b.BackgroundTransparency = 1
		b.Size = UDim2.new(1, 0, 0, 44)
		Widgets.corner(b, 10)
		local marker = Instance.new("Frame")
		marker.Name = "Marker"
		marker.BackgroundColor3 = Palette.Maroon
		marker.BorderSizePixel = 0
		marker.AnchorPoint = Vector2.new(0, 0.5)
		marker.Position = UDim2.new(0, 0, 0.5, 0)
		marker.Size = UDim2.fromOffset(4, 0)
		Widgets.corner(marker, 2)
		marker.Parent = b
		Widgets.label(b, info.icon, 22, {
			Name = "Icon",
			Font = Enum.Font.SourceSans,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromOffset(40, 44),
		})
		Widgets.label(b, info.title, 15, {
			Name = "Label",
			Font = Widgets.HeadingFont,
			TextColor3 = Palette.Walnut,
			Position = UDim2.fromOffset(42, 0),
			Size = UDim2.new(1, -46, 1, 0),
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		b.Activated:Connect(function()
			BakeryUI.open(info.id)
		end)
		b.Parent = sidebar
		tabButtons[info.id] = b
	end

	content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.Position = UDim2.fromOffset(184, 64)
	content.Size = UDim2.new(1, -188, 1, -68)
	content.CanvasSize = UDim2.new()
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.ScrollBarThickness = 6
	content.ScrollBarImageColor3 = Palette.Gilt
	content.Parent = panel
	Widgets.padding(content, 8)

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = content

	-- On narrow (phone) screens the sidebar shrinks to icons only.
	-- On narrow (phone) screens the sidebar shrinks to icons only, and the title
	-- bar drops its decorations so the title has room.
	local function fit()
		local narrow = panel.AbsoluteSize.X < 600
		if narrow == compact and sidebar.Size.X.Offset ~= 0 then
			return
		end
		compact = narrow
		local width = if narrow then 56 else 168
		sidebar.Size = UDim2.new(0, width, 1, -74)
		content.Position = UDim2.fromOffset(width + 16, 64)
		content.Size = UDim2.new(1, -(width + 20), 1, -68)
		for _, b in tabButtons do
			local label = b:FindFirstChild("Label") :: TextLabel?
			if label then
				label.Visible = not narrow
			end
		end
		for _, dot in dots do
			dot.Visible = not narrow
		end
		tag.Visible = not narrow
		local left = if narrow then 14 else 88
		local right = if narrow then 60 else 254
		panelTitle.TextSize = if narrow then 22 else 28
		panelTitle.Position = UDim2.fromOffset(left, if narrow then 6 else 4)
		panelTitle.Size = UDim2.new(1, -(left + right), 0, 30)
		panelSubtitle.Position = UDim2.fromOffset(left + 2, 32)
		panelSubtitle.Size = UDim2.new(1, -(left + right), 0, 16)
	end
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- Fit the window between the top of the screen and the dock, as big as 720x480.
	local function fitWindow()
		local screen = gui.AbsoluteSize
		if screen.X <= 0 then
			return
		end
		local dockSpace = 68
		local w = math.min(720, math.floor(screen.X * 0.96))
		local h = math.min(480, screen.Y - dockSpace - 12)
		local top = math.max(6, math.floor((screen.Y - dockSpace - h) / 2))
		panel.Size = UDim2.fromOffset(w, math.max(200, h))
		panel.Position = UDim2.new(0.5, 0, 0, top)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitWindow)
	fitWindow()
end

-- Notifications slide in at the bottom-right and stack; a gilt bar shows time left.
local function buildNotifications()
	notifyStack = Instance.new("Frame")
	notifyStack.Name = "Notifications"
	notifyStack.BackgroundTransparency = 1
	notifyStack.AnchorPoint = Vector2.new(1, 1)
	notifyStack.Position = UDim2.new(1, -16, 1, -66)
	notifyStack.Size = UDim2.fromOffset(260, 110)
	notifyStack.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0, 8)
	layout.Parent = notifyStack
end

local notifyCount = 0
local MAX_NOTES = 2 -- at most two small notes on screen at once
local recentNotes: { [string]: number } = {} -- message -> when it was last shown
local function pushNotification(_title: string, message: string, icon: string, duration: number)
	-- The same message again within a few seconds is dropped instead of stacking up.
	local now = os.clock()
	if recentNotes[message] and now - recentNotes[message] < 6 then
		return
	end
	recentNotes[message] = now
	notifyCount += 1
	local cards = {}
	for _, child in notifyStack:GetChildren() do
		if child:IsA("Frame") then
			table.insert(cards, child)
		end
	end
	table.sort(cards, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #cards >= MAX_NOTES do
		table.remove(cards, 1):Destroy()
	end

	local slot = Instance.new("Frame") -- fixed-size slot in the stack; the card slides inside it
	slot.Name = "Notification"
	slot.LayoutOrder = notifyCount
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.new(1, 0, 0, 46)
	slot.Parent = notifyStack

	local card = Instance.new("Frame")
	card.BackgroundColor3 = Palette.Maroon
	card.BackgroundTransparency = 0.04
	card.Size = UDim2.fromScale(1, 1)
	card.Position = UDim2.fromScale(1.2, 0)
	card.ClipsDescendants = true
	Widgets.corner(card, 10)
	Widgets.stroke(card, Palette.Lantern, 1.5)
	card.Parent = slot

	Widgets.label(card, icon, 20, {
		Font = Enum.Font.SourceSans,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(36, 46),
	}).TextYAlignment = Enum.TextYAlignment.Center
	Widgets.label(card, message, 13, {
		TextColor3 = Palette.SignCream,
		Position = UDim2.fromOffset(38, 4),
		Size = UDim2.new(1, -46, 1, -8),
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local timer = Instance.new("Frame")
	timer.BorderSizePixel = 0
	timer.BackgroundColor3 = Palette.Lantern
	timer.AnchorPoint = Vector2.new(0, 1)
	timer.Position = UDim2.fromScale(0, 1)
	timer.Size = UDim2.new(1, 0, 0, 2)
	timer.Parent = card

	TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0, 0) }):Play()
	TweenService:Create(timer, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) }):Play()
	task.delay(duration, function()
		if not slot.Parent then
			return
		end
		local out = TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(1.2, 0) })
		out:Play()
		out.Completed:Wait()
		slot:Destroy()
	end)
end

-- Public -----------------------------------------------------------------------

local welcomed = false
local function welcome()
	if welcomed or not state then
		return
	end
	welcomed = true
	if (state.data.stats.baked or 0) > 0 then
		BakeryUI.notify("Welcome home", "Your pot and clay oven kept warm while you were away.", "🏡")
		return
	end
	-- New bakers get the short tutorial instead (client/Tutorial).
end

function BakeryUI.init(sendRequest: Request)
	request = sendRequest
	gui = Instance.new("ScreenGui")
	gui.Name = "BakeryUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	buildHud()
	buildWindow()
	buildNotifications()
	TreatBar.start(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Tabs that say "press E" switch to "press X" or "tap its bubble" with the input.
	InputHints.changed:Connect(render)

	-- Keep timers ticking while a timed tab is open, and the day clock running.
	task.spawn(function()
		while true do
			task.wait(0.5)
			local endsAt = Workspace:GetAttribute("PhaseEndsAt")
			if type(endsAt) == "number" then
				local left = math.max(0, math.floor(endsAt - Workspace:GetServerTimeNow()))
				local clock = ("%d:%02d"):format(left // 60, left % 60)
				clockLabel.Text = if Workspace:GetAttribute("IsNight") == true
					then ("🌙 Night · shop opens in %s"):format(clock)
					else ("☀️ Day · night in %s"):format(clock)
			end
			if currentPanel and state then
				local key = watchKey
				if serverNow() >= flipAt or (key and key() ~= lastKey) then
					render()
				else
					for _, entry in liveTexts do
						entry.label.Text = entry.text()
					end
				end
			end
		end
	end)
end

-- The HUD column (glimmer, wishes, clock, travel), so the tutorial can keep clear of it.
function BakeryUI.hud(): GuiObject
	return hud
end

function BakeryUI.setState(snapshot: any)
	state = snapshot
	clockOffset = snapshot.serverTime - os.clock()
	render()
	welcome()
end

function BakeryUI.open(panelId: string)
	if not renderers[panelId] then
		return
	end
	local wasOpen = panel.Visible
	local changed = currentPanel ~= panelId
	currentPanel = panelId
	stationAnchor = nil
	for _, info in PANELS do
		if info.id == panelId and info.station then
			-- Remember where you stood: walking away from the station closes it.
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				stationAnchor = root.Position
				stationReach = if panelId == "Garden" then 30 else 16
			end
		end
	end
	for _, info in PANELS do
		if info.id == panelId then
			panelTitle.Text = ("%s  %s"):format(info.icon, info.title)
		end
	end
	panelSubtitle.Text = SUBTITLES[panelId] or ""
	if not wasOpen then
		panel.Visible = true
		-- Backspace or gamepad B closes the menu (not while typing in chat).
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, inputState: Enum.UserInputState)
			if inputState ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			if UserInputService:GetFocusedTextBox() then
				return Enum.ContextActionResult.Pass
			end
			BakeryUI.close()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
		windowScale.Scale = 0.9
		TweenService:Create(windowScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	if changed then
		content.CanvasPosition = Vector2.zero
	end
	moveMarker(panelId)
	render()
	-- On a gamepad, put the selection in the window so the D-pad can reach its buttons.
	if InputHints.kind() == "Gamepad" then
		local first: GuiObject = closeButton
		local bestOrder = math.huge
		for _, d in content:GetDescendants() do
			if d:IsA("TextButton") and d.Selectable and d.Visible then
				local row = d:FindFirstAncestorWhichIsA("Frame")
				local holder = row and row.Parent
				local order = if holder and holder:IsA("Frame") then holder.LayoutOrder else 0
				if order < bestOrder then
					first, bestOrder = d, order
				end
			end
		end
		GuiService.SelectedObject = first
	end
end

function BakeryUI.openMarket(stallId: string?)
	marketStall = stallId
	BakeryUI.open("Market")
end

function BakeryUI.close()
	currentPanel = nil
	stationAnchor = nil
	panel.Visible = false
	moveMarker(nil)
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(panel) then
		GuiService.SelectedObject = nil
	end
	ContextActionService:UnbindAction(CLOSE_ACTION)
end

-- Closes a station panel once you've walked away from that station.
task.spawn(function()
	while true do
		task.wait(0.5)
		local anchor = stationAnchor
		if anchor and panel and panel.Visible then
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - anchor).Magnitude > stationReach then
				BakeryUI.close()
			end
		end
	end
end)


function BakeryUI.notify(title: string, message: string, icon: string?, duration: number?)
	pushNotification(title, message, icon or Constants.CurrencyIcon, duration or 2.8)
end

-- Short messages from the server (results of a request) become notifications.
function BakeryUI.toast(message: string)
	local icon = Constants.CurrencyIcon
	local first = utf8.offset(message, 2)
	if first and message:sub(1, first - 1) == Constants.EnchantedIcon then
		icon = Constants.EnchantedIcon
	end
	BakeryUI.notify(Constants.GameName, InputHints.reword(message), icon)
end

return BakeryUI
