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
local CollectionService = game:GetService("CollectionService")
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
local RobuxShop = require(script.Parent:WaitForChild("RobuxShop"))
local Ornaments = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ornaments"))
local TreatBar = require(script.Parent.Parent:WaitForChild("TreatBar"))
local Tutorial = require(script.Parent.Parent:WaitForChild("Tutorial"))
local Prompts = require(script.Parent.Parent:WaitForChild("Prompts"))
local InputHints = require(script.Parent.Parent:WaitForChild("InputHints"))

type Request = (action: string, a: any?, b: any?) -> ()

local CURRENCY = Constants.CurrencyIcon

local PANELS: { { id: string, title: string, icon: string, short: string, station: boolean?, dock: boolean? } } = {
	-- Station panels open on arrival or at a prompt, and close when you walk away.
	-- They aren't in the bottom bar or the sidebar.
	{ id = "Pantry", title = "Peddler’s Cart", icon = "🧺", short = "Cart", station = true },
	{ id = "Garden", title = "Enchanted Garden", icon = "🌱", short = "Garden", station = true },
	{ id = "Pot", title = "Mixing Pot", icon = "🥣", short = "Mix", station = true },
	{ id = "Oven", title = "Clay Ovens", icon = "🔥", short = "Bake", station = true },
	{ id = "Display", title = "Shop Window", icon = Prompts.stationIcon("Display"), short = "Sell" },
	{ id = "Wishes", title = "Wishing Well", icon = "💌", short = "Wishes" },
	{ id = "Recipes", title = "Recipe Spellbook", icon = "📖", short = "Recipes" },
	{ id = "Upgrades", title = "Cottage Plans", icon = Prompts.stationIcon("Upgrades"), short = "Upgrades" },
	{ id = "Shop", title = "Furniture & Rooms", icon = "🛋️", short = "Furnish" },
	{ id = "Workers", title = "Shop Helpers", icon = "🍳", short = "Staff" },
	{ id = "Market", title = "Town Market", icon = "🎪", short = "Market" },
	-- Opened from the + beside your Glimmer, so the bottom bar still fits small phones.
	{ id = "Glimmer", title = "Glimmer Shop", icon = CURRENCY, short = "Glimmer", dock = false },
}

local CLOSE_ACTION = "CozyCloseMenu"
local ENCHANTED = Constants.EnchantedIcon

local BakeryUI = {}

local state: any = nil
local currentPanel: string? = nil
local stationPart: BasePart? = nil
local request: Request = function() end

local gui: ScreenGui
local coinsLabel: TextLabel
local wishesLabel: TextLabel
local clockLabel: TextLabel
local panel: Frame
local panelTitle: TextLabel
local content: ScrollingFrame

local function serverNow(): number
	return Workspace:GetServerTimeNow()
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

local spoonMotion: RBXScriptConnection? = nil
local function stopStirring()
	if spoonMotion then spoonMotion:Disconnect() end
	spoonMotion = nil
end

local function clearContent()
	stopStirring()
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

-- A trip carries a suggestion, never a purchase or a change to the bowl.
type Ticket = { recipeId: string, wishKey: number?, wrenMix: boolean?, guidedMix: boolean?, breadFirst: boolean? }
local ticket: Ticket? = nil
local previewRecipe: string? = nil
local guestPin: string? = nil
local markedWish: number? = nil
local gardenFromHud = false
local gardenLead: string? = nil
local travelForRecipe: (string, string?, number?, number?) -> boolean
-- Check each snapshot, even with the window closed while walking. A letter
-- can change position, or disappear and be replaced by an identical request.
local function syncTicket(snapshot: any): number?
	local target = ticket
	if not target then return nil end
	local data = snapshot.data
	local key = target.wishKey
	local index = if key then table.find(snapshot.wishKeys, key) else nil
	local wish = if index then data.wishes[index] else nil
	if not Recipes.ById[target.recipeId] or not data.recipes[target.recipeId]
		or (key and (not wish or wish.recipeId ~= target.recipeId))
		or (not key and not target.guidedMix and data.pot.recipeId == target.recipeId) then
		ticket = nil
		return nil
	end
	return index
end

-- Only a deliberate trip from Wren's one-loaf letter continues the lesson.
-- Never infer a match from a similar letter in the same mailbox slot.
local function wrenTrip(snapshot: any): boolean
	local target = ticket
	if not target or not target.wishKey or target.recipeId ~= Recipes.StarterId then return false end
	local key = target.wishKey
	local data = snapshot.data
	local index = table.find(snapshot.wishKeys, key)
	local wish = index and data.wishes[index]
	return wish ~= nil and wish.customerId == "Wren" and wish.recipeId == Recipes.StarterId
		and wish.amount == 1 and data.tutorialDone == true and data.stats.wishes == 0
		and data.stats.sold == 1 and data.stats.baked == 1 and Upgrades.ovenCount(data.upgrades) == 1
		and not (data.workers and next(data.workers))
end

-- Both bread lessons require a complete, free basket and an empty kitchen.
local manualPot = false
local function firstLoafBasket(data: any): Ingredients.Basket?
	local first = not ticket and data.tutorialDone == false and data.stats.baked == 0 and data.stats.sold == 0
	if manualPot or (not first and not (state and state.data == data and wrenTrip(state)))
		or next(data.ovens) or next(data.goods) or next(data.enchanted)
		or next(data.showcase) then return nil end
	return Ingredients.StarterBasket(data, Recipes.ById[Recipes.StarterId])
end

-- A trip from the recipe book opts into one tart. Keep saved bowls,
-- wish orders, helpers and larger kitchens on their regular controls.
local caseRecipe: string? = nil
-- A loaf baked to pay for berries should not age a new baker out of
-- the short tart lesson. This allowance lasts only for this session.
local retryAtBake: number? = nil
local function earlyTart(data: any): boolean
	return data.stats.baked <= 2 or data.stats.baked == retryAtBake
end

local guideQuote: string? = nil
local function firstTartBasket(data: any): Ingredients.Basket?
	if manualPot or not ticket or ticket.wishKey or ticket.guidedMix
		or (ticket.recipeId ~= "StrawberryTart" and not (ticket.breadFirst and ticket.recipeId == Recipes.StarterId))
		or not data.tutorialDone or data.stats.wishes ~= 1 or not earlyTart(data)
		or not data.recipes.StrawberryTart or Upgrades.ovenCount(data.upgrades) ~= 1
		or (data.workers and next(data.workers)) or next(data.ovens)
		or next(data.goods) or next(data.enchanted) or next(data.showcase) then return nil end
	local pot = data.pot
	if pot.recipeId or (pot.choice and pot.choice ~= ticket.recipeId)
		or (pot.added and next(pot.added)) then return nil end
	return Ingredients.BasketFor(data, Recipes.ById[ticket.recipeId])
end

-- A free action can move a paid button under the same finger. Ignore
-- follow-up taps on the guide until the new row has had time to settle.
local nextPurchase = 0
local function pausePurchases()
	nextPurchase = os.clock() + 0.7
end

local gardenBedOffer: {bed: number, showPrice: boolean}? = nil
local manualGarden = false
local gardenAction: string? = nil

-- A "buy more room" row for an expansion upgrade (garden beds, ovens, pot size).
-- One local preview for the desk, equipment and market. Only Buy can spend.
local function planRow(order: number, id: string, icon: string, title: string, subtitle: string,
	gain: string, cost: number, level: number?, buyAtStall: (() -> ())?)
	local panelId, data = currentPanel, state.data
	local coins = data.coins
	local row, sub = Widgets.row(content, order, icon, title, subtitle, nil, false, nil, Palette.Gilt)
	local buttons = row:FindFirstChild("Actions") :: Frame
	buttons.Size = UDim2.fromOffset(0, 44)
	local back: TextButton
	local reviewing = false
	local pay: TextButton? = nil
	local function current()
		return currentPanel == panelId and state.data == data and row.Parent == content
			and coins == data.coins
			and (buyAtStall ~= nil or (if level == nil then not data.owned[id] else (data.upgrades[id] or 0) == level))
	end
	local function cancel()
		if pay then
			if GuiService.SelectedObject == pay then GuiService.SelectedObject = back end
			pay:Destroy()
			pay = nil
		end
		reviewing = false
		back.Text, sub.Text = "See cost", subtitle
	end
	local function preview()
		reviewing = true
		back.Text = "Back"
		local price = ("%s\n%d %s. "):format(gain, cost, CURRENCY)
		if coins < cost then
			sub.Text = price .. ("Save %d more."):format(cost - coins)
			-- Only offered while the level is out of reach. Roblox asks to confirm.
			local offer = if level then RobuxShop.plan(id, cost) else nil
			if not offer then return end
			sub.Text ..= " Or get it now with Robux."
			local button: TextButton
			button = Widgets.rowButton(row, RobuxShop.label(offer), true, function()
				if not current() or pay ~= button or os.clock() < nextPurchase then return end
				pausePurchases()
				request("RobuxUpgrade", id, {level = level, panel = panelId})
			end)
			button.Name = "RobuxPlan_" .. id
			button.Size = UDim2.fromOffset(94, 44)
			button.BackgroundColor3 = Palette.Leaf
			pay = button
			return
		end
		sub.Text = price .. ("%d %s left."):format(coins - cost, CURRENCY)
		local button: TextButton
		button = Widgets.rowButton(row, ("Buy %d"):format(cost), true, function()
			if not current() or pay ~= button or os.clock() < nextPurchase then return end
			pausePurchases()
			cancel()
			if buyAtStall then buyAtStall() return end
			request(if level == nil then "BuyItem" else "BuyUpgrade", id, {id = id, level = level, cost = cost, coins = coins, panel = panelId})
		end)
		button.Name = "PlanPay_" .. id
		button.Size = UDim2.fromOffset(94, 44)
		button.BackgroundColor3 = Palette.Maroon
		pay = button
	end
	back = Widgets.rowButton(row, "See cost", true, function()
		if not current() then return end
		if reviewing then
			pausePurchases()
			cancel()
		elseif os.clock() >= nextPurchase then
			pausePurchases()
			preview()
		end
	end)
	back.Name = "Plan_" .. id
	back.LayoutOrder = 100
	back.Size = UDim2.fromOffset(88, 44)
	-- The locked soil prompt already performed the free preview step.
	if panelId == "Garden" and gardenBedOffer and gardenBedOffer.showPrice and id == "GardenBeds" then
		gardenBedOffer.showPrice = false
		preview()
	end
end

local function expandRow(order: number, upgradeId: string, subtitle: string)
	local upgrade = Upgrades.ById[upgradeId]
	local panelId, data = currentPanel, state.data
	local level = data.upgrades[upgradeId] or 0
	local cost = Upgrades.costFor(upgradeId, level)
	local title = if panelId == "Upgrades" then ("%s  (%d/%d)"):format(upgrade.name, level, upgrade.maxLevel) else upgrade.name
	if not cost then
		Widgets.row(content, order, upgrade.icon, title, "All done!", "Maxed", false, function() end, Palette.Gilt)
		return
	end
	local gain = subtitle
	local levels = data.upgrades
	if upgradeId == "Ovens" then
		gain = ("Bake in %d ovens at once."):format(Upgrades.ovenCount(levels) + 1)
	elseif upgradeId == "PotSize" then
		gain = ("Mix %d batches at once."):format(Upgrades.potBatches(levels) + 1)
	elseif upgradeId == "Showcases" then
		gain = ("Have %d glass cases."):format(Upgrades.showcaseCount(levels) + 1)
	elseif upgradeId == "ShowcaseShelves" then
		gain = ("Fit %d treats in each case."):format(Upgrades.showcaseSlots(levels) + 2)
	elseif upgradeId == "GardenBeds" then
		gain = ("Grow a crop in bed %d."):format(Upgrades.gardenBedCount(levels) + 1)
	elseif upgradeId == "Enchant" then
		gain = ("Enchanted chance goes from %d%% to %d%%."):format(math.floor(Upgrades.enchantChance(levels) * 100 + 0.5),
			math.floor(Upgrades.enchantChance({Enchant = level + 1}) * 100 + 0.5))
	end
	planRow(order, upgradeId, upgrade.icon, title, subtitle, gain, cost, level)
end

-- Share one priority between the garden tile and the menu. Ripe beds
-- come first, then free watering, then the next crop to ripen.
local function gardenCue(data: any, now: number, recipe: Recipes.Recipe?): (string, string, string?, number?)
	local priority, deadline = 4, math.huge
	local selectedBed: number? = nil
	local symbol = "🌱"
	local target: string? = nil
	for bed = 1, Upgrades.gardenBedCount(data.upgrades) do
		local plot = data.garden[tostring(bed)]
		local crop = plot and Ingredients.ById[plot.cropId]
		if not crop or crop.source ~= "Garden" then continue end
		if recipe then
			local needed = recipe.ingredients[crop.id] or 0
			local inBowl = data.pot.added and data.pot.added[crop.id] or 0
			if needed <= inBowl + (data.ingredients[crop.id] or 0) then continue end
		end
		local rank = if plot.readyAt <= now then 1 elseif not plot.watered then 2 else 3
		if rank < priority or (rank == priority and plot.readyAt < deadline) then
			priority, deadline, symbol, selectedBed = rank, plot.readyAt, crop.icon, bed
			target = if rank == 1 then "GardenHarvest" else "WaterBed" .. bed
		end
	end
	if priority == 1 then return symbol, "Pick!", target, selectedBed end
	if priority == 2 then return symbol, "Water", target, selectedBed end
	if priority == 3 then return symbol, formatTime(deadline - now), target, selectedBed end
	return symbol, "Garden", nil, nil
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

local function ingredientRowPicture(row: Frame, id: string)
	local icon = row:FindFirstChild("Icon") :: TextLabel
	icon.Visible = false
	ingredientPicture(row, id, 56)
end

local function waterAction(bed: number, cropId: string, readyAt: number): () -> ()
	return function()
		if os.clock() < nextPurchase or serverNow() >= readyAt then return end
		pausePurchases()
		request("WaterBed", bed, {cropId = cropId, readyAt = readyAt})
	end
end

-- The recipe stays on the pot while the baker visits the garden. All current
-- crops yield enough for one batch, so one growing bed per missing crop suffices.
local function recipeGardenRow(firstFree: number?, anyRipe: boolean, compact: boolean?)
	local data = state.data
	local pot = data.pot
	local recipe = if pot.choice and not pot.recipeId then Recipes.ById[pot.choice] else nil
	if not recipe or not data.recipes[recipe.id] then return end

	local function show(icon: string, hint: string, label: string?, action: (() -> ())?, seedKey: string?): TextLabel
		local row, subtitle = Widgets.row(content, -1, icon, recipe.name, hint, nil, false, nil, Palette.Lantern,
			if compact then 44 else nil, if compact then "Garden" else nil)
		if compact then
			-- Keep the berry model inside the moving picture slot on rotation.
			local picture = row:FindFirstChild("Icon") :: TextLabel
			if icon == recipe.icon then
				picture.Text = ""
				ingredientPicture(picture, "Strawberries", 44)
			else
				picture.TextSize = 34
			end
			gardenAction = seedKey or label
		end
		if label and action then
			local buttons = row:FindFirstChild("Actions") :: Frame
			buttons.Size = UDim2.fromOffset(0, 48)
			local button = Widgets.rowButton(row, label, true, function()
				if row.Parent ~= content or currentPanel ~= "Garden" or state.data ~= data or os.clock() < nextPurchase then return end
				action()
			end)
			button.Size = UDim2.fromOffset(116, 48)
			button.BackgroundColor3 = Palette.Maroon
			button.Name = seedKey or "GardenGuide"
			if seedKey then
				-- A new price takes a deliberate move from the picture to Plant.
				gardenAction = seedKey
				row.Name = "GardenGuide"
				row.Selectable = true
				-- The nested button moves below the text on narrow screens.
				row.NextSelectionRight = button
				row.NextSelectionDown = button
			end
		else
			row.Name = "GardenGuide"
			row.Selectable = true
		end
		return subtitle
	end

	-- Preview the actual pantry bill, including ingredients in the bowl.
	-- Planting remains optional and never pays for the mix.
	local function pantryBill(cost: number, afterSeed: number): string
		if cost == 0 then return "Free mix!" end
		local bill = ("%d %s at the pot"):format(cost, CURRENCY)
		if cost > afterSeed then
			bill ..= ("\nNeed %d more %s"):format(cost - afterSeed, CURRENCY)
		end
		return bill
	end

	local needsGarden = false
	local seed: Ingredients.Ingredient? = nil
	local soonest = math.huge
	local growing: Ingredients.Ingredient? = nil
	local dryBed: number? = nil
	local added = pot.added or {}
	for _, crop in Ingredients.Garden do
		local needed = recipe.ingredients[crop.id]
		if not needed then continue end
		needsGarden = true
		if (data.ingredients[crop.id] or 0) + (added[crop.id] or 0) >= needed then continue end
		local planted = false
		for bed = 1, Upgrades.gardenBedCount(data.upgrades) do
			local plot = data.garden[tostring(bed)]
			if plot and plot.cropId == crop.id then
				planted = true
				if plot.readyAt < soonest then
					soonest, growing = plot.readyAt, crop
					dryBed = if plot.watered then nil else bed
				end
			end
		end
		if not planted then seed = seed or crop end
	end
	if not needsGarden then return end
	local function pick()
		if os.clock() < nextPurchase then return end
		pausePurchases()
		request("HarvestAll")
	end
	if growing and soonest <= serverNow() then
		local label = if compact then ("Pick %d %s"):format(growing.yield or 1, growing.icon) else "Pick all ripe"
		show(if compact then "🧺" else growing.icon, growing.name .. " ready!", label, pick)
	elseif seed and firstFree then
		local crop, bed = seed, firstFree
		local price = crop.seedPrice :: number
		if price > data.coins then
			show(if compact then "🌱" else crop.icon, ("Need %d more %s for %s. Try bread!"):format(price - data.coins, CURRENCY, crop.name),
				"To pot", function() travelForRecipe("Pot") end)
		else
			local seconds = Upgrades.growSeconds(crop.growSeconds :: number, data.upgrades)
			local hint = ("%s • %s"):format(crop.name, formatTime(seconds))
			local seedKey = "GardenSeed_" .. crop.id .. "_" .. bed
			if compact then
				local offer = Ingredients.TartSeedOffer(data, recipe, bed)
				if not offer then return end
				hint = ("1 seed → %d berries\nNeed %d more 🍓\n%s"):format(crop.yield or 1, offer.missing, pantryBill(offer.pantry, offer.left))
				seedKey = offer.key
			end
			show(if compact then "🌱" else crop.icon, hint,
				("Plant %d %s"):format(price, CURRENCY), function()
					-- A double tap must not buy the next seed on a two-crop recipe.
					if os.clock() < nextPurchase then return end
					pausePurchases()
					request("PlantSeed", crop.id, if compact then {bed = bed, quote = seedKey} else bed)
				end, seedKey)
		end
	elseif seed and anyRipe then
		show("🧺", "Pick a crop to make room.", "Pick all ripe", pick)
	elseif growing then
		local name = growing.name
		local water = if dryBed then waterAction(dryBed, growing.id, soonest) else nil
		local symbol = if not compact then growing.icon elseif water then "💧" else "⏳"
		local sub = show(symbol, "", if water then "Water" else nil, water)
		local status = if water then "Free water" else "Watered ✓"
		live(sub, function()
			return ("%s • %s • %s left"):format(name, status, formatTime(soonest - serverNow()))
		end)
		flipsAt(soonest)
	elseif seed then
		show(seed.icon, "Wait for a bed to open for " .. seed.name .. ".", nil, nil)
	else
		local hint = "Crops ready! Let's mix."
		if compact then
			local berries = (data.ingredients.Strawberries or 0) + (added.Strawberries or 0)
			hint = ("%d 🍓 ready • Use %d\n%s"):format(berries, recipe.ingredients.Strawberries, pantryBill(Ingredients.BasketFor(data, recipe).cost, data.coins))
		end
		show(recipe.icon, hint, "To pot", function() travelForRecipe("Pot") end)
	end
end

-- Keep the first tart focused on one strawberry plant. Other crops,
-- helpers and explicit bed purchases always get the complete garden.
local function firstBerryPatch(data: any): boolean
	if manualGarden or gardenBedOffer or not data.tutorialDone or data.stats.wishes ~= 1
		or not earlyTart(data) or data.pot.choice ~= "StrawberryTart" or data.pot.recipeId
		or not data.recipes.StrawberryTart or (ticket and ticket.recipeId ~= "StrawberryTart")
		or (data.workers and next(data.workers)) or next(data.ovens) then return false end
	local count = 0
	for key, plot in data.garden do
		count += 1
		local bed = tonumber(key)
		if count > 1 or plot.cropId ~= "Strawberries" or not bed or bed < 1
			or bed > Upgrades.gardenBedCount(data.upgrades) or tostring(bed) ~= key then return false end
	end
	return true
end

function renderers.Garden()
	local data = state.data
	local beds = Upgrades.gardenBedCount(data.upgrades)
	local previousAction = gardenAction
	gardenAction = nil
	if firstBerryPatch(data) then
		gardenLead = "GardenGuide"
		recipeGardenRow(if next(data.garden) then nil else 1, false, true)
		-- A slow Plant or Pick reply can put a new action under a retry.
		-- Leave ripening after a passive wait and ordinary redraws responsive.
		if gardenAction ~= previousAction and (previousAction or (gardenAction and gardenAction:sub(1, 11) == "GardenSeed_")) then
			pausePurchases()
		end
		local more: TextButton
		more = Widgets.button(content, "All controls", true, function()
			if currentPanel ~= "Garden" or more.Parent ~= content or state.data ~= data or os.clock() < nextPurchase then return end
			manualGarden = true
			pausePurchases()
			BakeryUI.open("Garden")
		end)
		more.Name = "ManualGarden"
		more.LayoutOrder = 1
		more.Size = UDim2.new(1, -8, 0, 44)
		more.BackgroundColor3, more.TextColor3 = Palette.Parchment, Palette.Walnut
		return
	end
	local order = 0
	local firstFree: number? = nil
	local anyRipe = false
	local now = serverNow()
	local _, _, lead = gardenCue(data, now)
	if gardenFromHud and gardenLead ~= lead then
		-- A helper or a timer may have moved a paid button under a finger.
		pausePurchases()
		gardenLead = lead
	end
	local priority = if gardenFromHud then -2 else 0
	local ripe: {[string]: number} = {}

	for bed = 1, beds do
		order += 1
		local plot = data.garden[tostring(bed)]
		local crop = plot and Ingredients.ById[plot.cropId]
		if plot and crop then
			local remaining = plot.readyAt - now
			if remaining <= 0 then
				anyRipe = true
				ripe[crop.id] = (ripe[crop.id] or 0) + (crop.yield or 1)
				Widgets.row(content, order, crop.icon, ("Bed %d"):format(bed), ("%d %s are ripe!"):format(crop.yield or 1, crop.name), nil, false, nil, Palette.Starlight)
			else
				local readyAt, name = plot.readyAt, crop.name
				local dry = not plot.watered
				local active = lead == "WaterBed" .. bed
				local row, sub = Widgets.row(content, order, crop.icon, ("Bed %d"):format(bed), "",
					if dry then "Water" else nil, dry, if dry then waterAction(bed, crop.id, readyAt) else nil,
					if active then Palette.Sage else nil, if active then 56 else nil)
				if active then
					row.LayoutOrder = priority
					ingredientRowPicture(row, crop.id)
				end
				local button = row:FindFirstChildWhichIsA("TextButton", true)
				local target = button or row
				target.Name = "WaterBed" .. bed
				target.Selectable = true
				local status = if dry then "Free water" else "Watered ✓"
				live(sub, function()
					return ("%s • %s • %s left"):format(name, status, formatTime(readyAt - serverNow()))
				end)
				flipsAt(readyAt)
			end
		else
			firstFree = firstFree or bed
			Widgets.row(content, order, "🟫", ("Bed %d"):format(bed), "Freshly turned soil", nil, false, nil)
		end
	end

	recipeGardenRow(firstFree, anyRipe)
	if gardenAction and gardenAction ~= previousAction then pausePurchases() end
	order += 1
	local basket = {}
	for _, crop in Ingredients.Garden do
		local amount = ripe[crop.id]
		if amount then table.insert(basket, ("+%d %s"):format(amount, crop.name)) end
	end
	local harvest: Frame
	harvest = Widgets.row(content, order, "🧺", if anyRipe then "Ready to pick!" else "Harvest",
		if anyRipe then table.concat(basket, " • ") else "Gather everything that's ripe",
		"Pick all", anyRipe, function()
			if currentPanel ~= "Garden" or state.data ~= data or harvest.Parent ~= content
				or not anyRipe or os.clock() < nextPurchase then return end
			pausePurchases()
			request("HarvestAll")
		end)
	if anyRipe then harvest.LayoutOrder = priority end
	local collect = harvest:FindFirstChildWhichIsA("TextButton", true)
	if collect then collect.Name = "GardenHarvest" end
	order += 1
	if gardenBedOffer and gardenBedOffer.bed ~= beds + 1 then
		gardenBedOffer = nil
		pausePurchases()
	end
	expandRow(if gardenBedOffer then -4 else order, "GardenBeds", ("Grow one more crop in bed %d."):format(beds + 1))

	order += 1
	heading(order, if firstFree then "Plant a seed:" else "Every bed is busy growing.")

	for _, crop in Ingredients.Garden do
		order += 1
		local seconds = Upgrades.growSeconds(crop.growSeconds :: number, data.upgrades)
		local seedPrice = crop.seedPrice :: number
		local row: Frame
		row = Widgets.row(
			content,
			order,
			crop.icon,
			crop.name,
			("%d %s  ·  %s  ·  gives %d  ·  have %d"):format(seedPrice, CURRENCY, formatTime(seconds), crop.yield or 1, data.ingredients[crop.id] or 0),
			"Plant",
			firstFree ~= nil and data.coins >= seedPrice,
			function()
				if currentPanel ~= "Garden" or state.data ~= data or row.Parent ~= content
					or not firstFree or os.clock() < nextPurchase then return end
				pausePurchases()
				request("PlantSeed", crop.id, firstFree)
			end, nil, 56
		)
		local plant = row:FindFirstChildWhichIsA("TextButton", true)
		if plant then plant.Name = "GardenSeed_" .. crop.id .. "_" .. tostring(firstFree) .. "_List" end
		ingredientRowPicture(row, crop.id)
	end
	note(order + 1, Upgrades.oddsText(data.upgrades))
end

-- Time is read from the same deadline as the action buttons. The meter
-- only updates with the label, including after a rejoin or helper action.
local function kitchenTimer(row: Frame, sub: TextLabel, deadline: number, duration: number, caption: string)
	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, 0, 0, 8)
	track.LayoutOrder = 3
	track.BorderSizePixel = 0
	track.BackgroundColor3 = Palette.Parchment
	Widgets.corner(track, 4)
	track.Parent = row:FindFirstChild("Text")
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Palette.Maroon
	Widgets.corner(fill, 4)
	fill.Parent = track
	live(sub, function()
		local left = math.max(0, deadline - serverNow())
		fill.Size = UDim2.fromScale(math.clamp(1 - left / duration, 0, 1), 1)
		return caption .. " • " .. formatTime(left)
	end)
	flipsAt(deadline)
end

-- A redraw can cancel Activated while the player still holds Stir or
-- a decorating button. Listen on the input itself so release still
-- protects the next button, even after the old row is destroyed.
local KitchenCard = { held = {} :: {[InputObject]: {row: Frame, disconnect: (boolean) -> ()}} }

-- Leaving the window or losing a controller may drop the release event.
function KitchenCard.resetHolds()
	if not next(KitchenCard.held) then return end
	for _, press in KitchenCard.held do press.disconnect(true) end
	table.clear(KitchenCard.held)
	pausePurchases()
end

function KitchenCard.bind(button: GuiObject, pictureTap: (() -> ())?, trackedRow: Frame?, guardRelease: boolean?)
	-- The list can scroll beneath a finger, then spring back before
	-- Activated. Once a touch becomes a swipe it cannot become a tap.
	local pending: {input: InputObject, start: Vector3, scroll: number}? = nil
	local function checkSwipe()
		local press = pending
		if not press then return end
		local position = press.input.Position
		local dx, dy = position.X - press.start.X, position.Y - press.start.Y
		if dx * dx + dy * dy >= 100 or math.abs(content.CanvasPosition.Y - press.scroll) >= 10
			or press.input.UserInputState == Enum.UserInputState.Cancel then
			pending = nil
		end
	end
	if pictureTap then
		local tap = pictureTap
		local picture = button :: GuiButton
		picture.Activated:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				checkSwipe()
				if not pending or pending.input ~= input then return end
				pending = nil
			elseif input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			tap()
		end)
	end
	button.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.KeyCode ~= Enum.KeyCode.ButtonA and input.KeyCode ~= Enum.KeyCode.Return
			and input.KeyCode ~= Enum.KeyCode.Space then return end
		local release: RBXScriptConnection
		local moved: RBXScriptConnection?
		local scrolled: RBXScriptConnection?
		if pictureTap and input.UserInputType == Enum.UserInputType.Touch then
			pending = {input = input, start = input.Position, scroll = content.CanvasPosition.Y}
			moved = input:GetPropertyChangedSignal("Position"):Connect(checkSwipe)
			scrolled = content:GetPropertyChangedSignal("CanvasPosition"):Connect(checkSwipe)
		end
		local function disconnect(cancelled: boolean)
			if cancelled and pending and pending.input == input then pending = nil end
			release:Disconnect()
			if moved then moved:Disconnect() end
			if scrolled then scrolled:Disconnect() end
		end
		release = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if input.UserInputState ~= Enum.UserInputState.End and input.UserInputState ~= Enum.UserInputState.Cancel then return end
			disconnect(false)
			if pending and pending.input == input then checkSwipe() end
			if trackedRow then
				local press = KitchenCard.held[input]
				if not press or press.disconnect ~= disconnect then return end
				KitchenCard.held[input] = nil
				-- A normal release can precede Activated on this same button.
				if not guardRelease and trackedRow.Parent == content then return end
			end
			if currentPanel == "Pot" or currentPanel == "Oven" then pausePurchases() end
		end)
		if trackedRow then
			local previous = KitchenCard.held[input]
			if previous then previous.disconnect(true) end
			KitchenCard.held[input] = {row = trackedRow, disconnect = disconnect}
		end
	end)
end

-- A timer or helper can replace a tray and move controller focus before
-- the release signal arrives. Only a fresh press may use the new controls.
function KitchenCard.canTake(): boolean
	if os.clock() < nextPurchase then return false end
	for _, press in KitchenCard.held do
		if press.row.Parent ~= content then return false end
	end
	return true
end

function KitchenCard.picture(row: Frame, name: string): ImageButton
	local icon = row:FindFirstChild("Icon") :: TextLabel
	local picture = Instance.new("ImageButton")
	picture.Name = name
	picture.Size = icon.Size
	picture.BackgroundTransparency = 1
	picture.Image = ""
	picture.AutoButtonColor = false
	picture.Selectable = false
	picture.ZIndex = 2
	picture.Parent = row
	return picture
end

-- Show the same bowl at both stations. The spoon is only interactive at the pot.
function KitchenCard.bowl(row: Frame, glow: Color3, mixing: boolean): Frame
	local function disc(parent: Instance, size: number, color: Color3, x: number, y: number): Frame
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(size, size)
		f.Position = UDim2.fromOffset(x, y)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		Widgets.corner(f, size / 2)
		f.Parent = parent
		return f
	end
	local icon = row:FindFirstChild("Icon") :: TextLabel
	local rim = disc(icon, 64, Palette.SageDark, 0, 0)
	local lip = disc(rim, 60, Palette.Frosting, 2, 2)
	local bowl = disc(lip, 54, Palette.Dough:Lerp(glow, 0.35), 3, 3)
	disc(bowl, 8, Palette.Frosting, 9, 16)
	disc(bowl, 5, Palette.Frosting, 18, 10)
	disc(bowl, 6, Palette.Butter, 34, 36)
	disc(bowl, 3, Palette.Butter, 42, 31)
	if not mixing then
		-- The mixed dough sits above the batter, like the mound in the pot.
		local mound = disc(bowl, 36, Palette.Dough, 9, 10)
		mound.Name = "ReadyDough"
		disc(mound, 30, Palette.Butter, 3, 1)
		disc(mound, 7, Palette.Frosting, 9, 6)
		disc(mound, 4, Palette.Frosting, 17, 5)
		return bowl
	end
	local handle = disc(bowl, 8, Palette.Walnut, 23, -5)
	handle.Name = "WoodenSpoon"
	handle.Size = UDim2.fromOffset(8, 39)
	local scoop = disc(bowl, 18, Palette.Walnut, 18, 25)
	disc(scoop, 12, Palette.Oak, 3, 3)
	return bowl
end

function KitchenCard.spin(bowl: Frame): () -> ()
	local boostUntil = 0
	stopStirring()
	spoonMotion = game:GetService("RunService").RenderStepped:Connect(function(dt)
		local boost = math.max(0, boostUntil - os.clock()) / 0.65
		bowl.Rotation = (bowl.Rotation + dt * (150 + 650 * boost)) % 360
	end)
	return function() boostUntil = os.clock() + 0.65 end
end

-- The oven can show the mixing pot, but only the pot has a Stir action.
function KitchenCard.ovenBowl(row: Frame, glow: Color3, mixing: boolean, lesson: boolean?)
	local bowl = KitchenCard.bowl(row, glow, mixing)
	if mixing then
		KitchenCard.spin(bowl)
		KitchenCard.bind(row, nil, if lesson then row else nil, true)
	end
end

function KitchenCard.sizeAction(row: Frame, button: TextButton)
	button.Size = UDim2.fromOffset(104, 46)
	local actions = row:FindFirstChild("Actions") :: Frame
	actions.Size = UDim2.fromOffset(0, 46)
end

-- A top-down bowl in the icon space. Stir only changes the spoon's motion.
local function stirringRow(order: number, title: string, glow: Color3, deadline: number)
	local pot = state.data.pot
	local row, sub = Widgets.row(content, order, "", title, "", nil, false, nil, glow, 64)
	local bowl = KitchenCard.bowl(row, glow, true)
	local boost = KitchenCard.spin(bowl)
	local function stir()
		if currentPanel ~= "Pot" or row.Parent ~= content or state.data.pot ~= pot or pot.readyAt ~= deadline then return end
		-- A last-frame stir must also guard the direction replacing it.
		pausePurchases()
		if serverNow() >= deadline then return end
		boost()
	end
	local button = Widgets.rowButton(row, "Stir!", true, stir)
	KitchenCard.bind(button)
	KitchenCard.bind(KitchenCard.picture(row, "StirBowl"), stir)
	button.Name = "KitchenPot"
	KitchenCard.sizeAction(row, button)
	kitchenTimer(row, sub, deadline, Constants.MixSeconds, "Mixes on its own")
end

-- One big action at the top of the pot, above the optional manual controls.
local function basketRow(order: number, recipe: Recipes.Recipe, guest: Prompts.CounterOrder?)
	local data = state.data
	local basket = Ingredients.BasketFor(data, recipe)
	local title = recipe.icon .. " " .. recipe.name
	local match = if guest and guest.id == recipe.id then guest else nil
	if match then title = "★ " .. title .. "\nFor " .. match.name end
	local hint = "Use your ingredients for one batch."
	local label = "Mix 1"
	local enabled = true
	if #basket.crops > 0 then
		hint = "Grow " .. table.concat(basket.crops, ", ") .. " first."
		label = "Garden"
	elseif basket.gift then
		hint = "Pip adds " .. table.concat(basket.basics, ", ") .. " for free!"
		label = "Free mix"
	elseif basket.cost > 0 then
		hint = ("One mix costs %d %s.\nBuy "):format(basket.cost, CURRENCY) .. table.concat(basket.basics, ", ")
		label = ("Buy & mix %d %s"):format(basket.cost, CURRENCY)
		if basket.cost > data.coins then
			enabled = false
			hint = if recipe.id == Recipes.StarterId then "Finish or sell your treats first." else "Try Country Bread instead."
			hint = ("One mix costs %d %s.\nNeed %d more %s. "):format(basket.cost, CURRENCY, basket.cost - data.coins, CURRENCY) .. hint
		end
	end
	-- A slow Pick response, a helper or a departing guest can change
	-- the offer after the previous tap guard has already expired.
	local paid = #basket.crops == 0 and basket.cost > 0
	local offer = if paid and enabled then (if match then "guest|" else "pot|") .. basket.quote else nil
	if offer and offer ~= guideQuote then pausePurchases() end
	guideQuote = offer
	local row = Widgets.row(content, order, "🧺", title, hint, nil, false, nil, Palette.Lantern)
	if paid then
		row.Name = "PictureCost"
		row.Selectable = true
	end
	if enabled then
		local buttons = row:FindFirstChild("Actions") :: Frame
		buttons.Size = UDim2.fromOffset(0, 48)
		local button = Widgets.rowButton(row, label, true, function()
			if currentPanel ~= "Pot" or state.data ~= data or row.Parent ~= content
				or os.clock() < nextPurchase then return end
			if match and Prompts.potOrder(data) ~= match then return end
			if #basket.crops > 0 then
				travelForRecipe("Garden")
			else
				pausePurchases()
				request("BasketMix", recipe.id, basket.quote)
			end
		end)
		if offer then
			button.Name = "PicturePay_" .. offer
			row.NextSelectionDown = button
			row.NextSelectionRight = button
		else
			button.Name = "KitchenMix"
		end
		button.BackgroundColor3 = Palette.Maroon
		button.Size = UDim2.fromOffset(116, 48)
	end
end

-- The pot's batter as one row: empty, stirring, or ready to pour into an oven.
local function potRow(order: number, freeOven: number?, guest: Prompts.CounterOrder?)
	local pot = state.data.pot
	local recipe = pot.recipeId and Recipes.ById[pot.recipeId]
	if not recipe then
		local chosen = if pot.choice then Recipes.ById[pot.choice] else nil
		if chosen and currentPanel == "Pot" then
			basketRow(order, chosen, guest)
			return
		end
		Widgets.row(content, order, "🥣", "Enchanted Mixing Pot", "Empty. Pick a recipe to mix.", nil, false, nil, Palette.Moonglow)
		return
	end
	local remaining = (pot.readyAt or 0) - serverNow()
	local batches = pot.batches or 1
	local batchText = if batches > 1 then ("%d batches of "):format(batches) else ""
	local ovenTitle = recipe.icon .. " " .. batchText .. recipe.name
	if remaining > 0 and currentPanel == "Oven" then
		local row, sub = Widgets.row(content, order, "", ovenTitle, "", nil, false, nil, recipe.glow, 64)
		row.Name = "KitchenPot"
		row.Selectable = freeOven ~= nil
		KitchenCard.ovenBowl(row, recipe.glow, true)
		kitchenTimer(row, sub, pot.readyAt, Constants.MixSeconds, "Mixing")
	elseif remaining > 0 then
		stirringRow(order, ("Mixing %s%s"):format(batchText, recipe.name), recipe.glow, pot.readyAt)
	else
		local panel, data = currentPanel, state.data
		local row: Frame
		row = Widgets.row(
			content,
			order,
			if panel == "Oven" then "" else recipe.icon,
			if panel == "Oven" then ovenTitle else ("%s%s batter is ready!"):format(batchText, recipe.name),
			if panel == "Pot" then "Walk to the clay oven."
				elseif freeOven then ("Pour into oven %d."):format(freeOven)
				else ("%d left in pot. Collect when ready."):format(batches),
			if panel == "Pot" then "Find oven" elseif batches > 1 then "Bake 1" else "Bake",
			panel == "Pot" or freeOven ~= nil,
			function()
				-- A queued direction tap must never become a pour on arrival.
				if currentPanel ~= panel or state.data ~= data or row.Parent ~= content
					or os.clock() < nextPurchase then return end
				if panel == "Pot" then travelForRecipe("Oven") return end
				if panel ~= "Oven" or not freeOven or not KitchenCard.canTake() then return end
				pausePurchases()
				request("StartBake", freeOven, { [tostring(freeOven)] = pot })
			end,
			recipe.glow,
			if panel == "Oven" then 64 else nil
		)
		if panel == "Oven" then KitchenCard.ovenBowl(row, recipe.glow, false) end
		local bake = row:FindFirstChildWhichIsA("TextButton", true)
		if bake then
			bake.Name = "KitchenPot"
			if panel == "Oven" then KitchenCard.sizeAction(row, bake) end
		end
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

-- The mixing pot's recipe screen: choose a recipe, see each ingredient as a 3D
-- picture with how many it needs and how many are in the pantry, add them (all at
-- once for one batch, or one at a time, with undo), then Mix batter and walk to the oven.
local function wishStock(data: any, id: string, amount: number): number
	return Upgrades.wishParcel(data, id, amount).packed
end

-- Ready parcels come first. Prefer ordinary treats to enchanted ones.
-- A quiet kitchen can also suggest one affordable batch, including Pip's loaf.
local function wishSuggestion(data: any, includeBake: boolean): (number?, boolean)
	local best: number? = nil
	local rank, price = math.huge, math.huge
	local preferred = ticket and ticket.wishKey
	local idle = includeBake and not data.pot.recipeId and not next(data.ovens)
	for i, wish in data.wishes do
		local recipe = Recipes.ById[wish.recipeId]
		if not recipe then continue end
		-- Do not suggest giving the tracked ingredients to a lookalike letter.
		local tracked = preferred and state.wishKeys[i] == preferred
		if preferred and ticket and ticket.recipeId == recipe.id and not tracked then continue end
		local parcel = Upgrades.wishParcel(data, recipe.id, wish.amount)
		local tier, cost = 0, 0
		if parcel.packed == wish.amount then
			if tracked then return i, true end
			tier = if parcel.enchanted == 0 then 0 else 1
		elseif idle and parcel.packed + 1 == wish.amount and data.recipes[recipe.id] then
			local basket = Ingredients.BasketFor(data, recipe)
			if #basket.crops > 0 or basket.cost > data.coins then continue end
			tier, cost = 2, basket.cost
		else
			continue
		end
		if tier < rank or (tier == rank and cost < price) then
			best, rank, price = i, tier, cost
		end
	end
	return best, rank < 2
end

-- The oven games use a top view. The kitchen tilts the same models
-- towards the player and shows the plate they will see in the case.
local function treatPicture(row: Frame, servedId: string?, enchanted: boolean?, gameView: string?): Model?
	local source: Instance?
	local plate: Instance? = nil
	local previews = if servedId and not gameView then ReplicatedStorage:FindFirstChild("TreatPreviews") else nil
	if not servedId or servedId == Recipes.PicnicId then
		source = ReplicatedStorage:FindFirstChild(Recipes.PicnicId)
	elseif servedId == Recipes.StarterId then
		local patterns = ReplicatedStorage:FindFirstChild("BreadPreviews")
		source = patterns and patterns:FindFirstChild(state.data.breadStyle or Recipes.BreadStyles[1])
	elseif servedId == "StrawberryTart" then
		local patterns = ReplicatedStorage:FindFirstChild("TartPreviews")
		source = patterns and patterns:FindFirstChild(state.data.tartStyle or Recipes.TartStyles[1])
	else
		local samples = previews or ReplicatedStorage:FindFirstChild("TreatPreviews")
		source = samples and samples:FindFirstChild(servedId)
	end
	if servedId and not gameView then
		plate = previews and previews:FindFirstChild("ServingPlate")
		if not plate or not plate:FindFirstChild("Porcelain") or not plate:FindFirstChild("PlateRim")
			or typeof(plate:GetAttribute("Surface")) ~= "CFrame" or type(plate:GetAttribute("TreatScale")) ~= "number" then
			return nil
		end
	end
	local icon = row:FindFirstChild("Icon")
	if not source or not source:IsA("Model") or not icon or not icon:IsA("TextLabel") then return nil end
	local view = Instance.new("ViewportFrame")
	view.Name = gameView or (if servedId then "FreshTray" else "PicnicPrize")
	view.BackgroundTransparency = 1
	view.Size = icon.Size
	view.Ambient = Color3.fromRGB(187, 172, 154)
	view.LightDirection = Vector3.new(-0.4, -1, 0.5)
	local camera = Instance.new("Camera")
	camera.FieldOfView = if gameView then 35 else 30
	-- Leave headroom for berries dropping onto the tall cake. Tilt the
	-- other filled treats towards the player to reveal the filling.
	camera.CFrame = if gameView == "TopMatcha" then CFrame.lookAt(Vector3.new(0, 5.41, 1.64), Vector3.new(0, 1.24, 0))
		elseif gameView == "WrapMochi" or gameView == "StackMacarons" then CFrame.lookAt(Vector3.new(0, 3.6, 2.92), Vector3.new(0, 0.36, 0))
		else CFrame.lookAt(Vector3.new(0, 4.4, 1.4), Vector3.new(0, 0.22, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	local model = source:Clone()
	if plate then
		local dish = plate:Clone()
		if enchanted then
			local rim = dish:FindFirstChild("PlateRim") :: BasePart
			rim.Color = Palette.Starlight
		end
		dish.Parent = view
		model:ScaleTo(plate:GetAttribute("TreatScale"))
		model:PivotTo(plate:GetAttribute("Surface"))
		camera.FieldOfView = 34
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 1.75, 2.05), Vector3.new(0, 0.28, 0))
	end
	model.Parent = view
	icon.Visible = false
	view.Parent = row
	return model
end

-- Each oven remembers one local drawing across panel changes and snapshots.
-- Every treat comes out fully decorated even if nobody plays.
type Decoration = {name: string, verb: string, steps: number, view: string?, key: string?}
local decorations: { [string]: Decoration } = {
	[Recipes.StarterId] = {name="Bread", verb="Brush", steps=3, view="BrushLoaf", key="BrushStep"},
	[Recipes.PicnicId] = {name="Cookie", verb="Stamp", steps=4},
	StrawberryTart = {name="Tart", verb="Add", steps=4, view="TopTart", key="ToppingStep"},
	Melonpan = {name="Bun", verb="Press", steps=4, view="PressBun", key="PressStep"},
	MatchaShortcake = {name="Shortcake", verb="Berries", steps=4, view="TopMatcha", key="MatchaStep"},
	Baklava = {name="Baklava", verb="Honey", steps=5, view="HoneyBaklava", key="HoneyStep"},
	Macarons = {name="Macarons", verb="Stack", steps=3, view="StackMacarons", key="MacaronStep"},
	Conchas = {name="Conchas", verb="Stamp", steps=3, view="StampShells", key="ShellStep"},
	RedBeanMochi = {name="Mochi", verb="Wrap", steps=3, view="WrapMochi", key="MochiStep"},
}
local ovenDrawings: { [string]: { deadline: number, design: string, count: number } } = {}
local function decorateRow(order: number, slot: string, deadline: number, title: string, recipe: Recipes.Recipe, lesson: boolean?)
	local panel = currentPanel
	local macaron = recipe.id == "Macarons"
	local baklava = recipe.id == "Baklava"
	local matcha = recipe.id == "MatchaShortcake"
	local bread = recipe.id == Recipes.StarterId
	local tart = recipe.id == "StrawberryTart"
	local bun = recipe.id == "Melonpan"
	local gameInfo = decorations[recipe.id]
	local stepKey = gameInfo.key
	local design = if bread then state.data.breadStyle or Recipes.BreadStyles[1]
		elseif tart then state.data.tartStyle or Recipes.TartStyles[1] else recipe.id
	local steps = gameInfo.steps
	local progress = ovenDrawings[slot]
	if not progress or progress.deadline ~= deadline or progress.design ~= design then
		progress = { deadline = deadline, design = design, count = 0 }
		ovenDrawings[slot] = progress
	end
	local row, sub = Widgets.row(content, order, recipe.icon, title, "", nil, false, nil, recipe.glow, 80, if lesson then "Oven" else nil)
	local icon = row:FindFirstChild("Icon") :: TextLabel
	local model = if stepKey then treatPicture(row, recipe.id, nil, gameInfo.view) else treatPicture(row)
	local marks: { [BasePart]: number } = {}
	local crust: { [BasePart]: Color3 } = {}
	local landings: { [BasePart]: CFrame } = {}
	local glazes: { [BasePart]: Vector3 } = {}
	local caps: { [BasePart]: {pose: CFrame, color: Color3} } = {}
	-- Capture the finished poses once. A tap during replay must never
	-- use a partly folded rice cake as the destination of the next tween.
	local wraps: { [BasePart]: {pose: CFrame, size: Vector3} } = {}
	if model then
		local toes: { BasePart } = {}
		local seen: { [number]: boolean } = {}
		local hasBase, paw, heels = false, false, 0
		for _, part in model:GetChildren() do
			if not part:IsA("BasePart") then continue end
			if stepKey then
				local step = part:GetAttribute(stepKey)
				if type(step) == "number" then
					seen[step] = true
					marks[part] = step
					if recipe.id == "Conchas" and part.Name == "Topping" then
						caps[part] = {pose = part.CFrame, color = part.Color}
					elseif recipe.id == "RedBeanMochi" then
						wraps[part] = {pose = part.CFrame, size = part.Size}
					elseif baklava and part.Name == "HoneyGlaze" then
						glazes[part] = part.Size
					elseif tart or baklava or (matcha and part.Name == "Strawberry")
						or (bun and part.Name == "SugarCrystal") or (macaron and part.Name ~= "Filling") then
						landings[part] = part.CFrame
					end
				else
					hasBase = true
					if part.Name == "Loaf" or part.Name == "LoafBase" then crust[part] = part.Color end
				end
			elseif part.Name == "Toe" then
				table.insert(toes, part)
			elseif part.Name == "Paw" or part.Name == "Heel" then
				marks[part] = steps
				if part.Name == "Paw" then paw = true else heels += 1 end
			else
				hasBase = true
			end
		end
		-- A model can replicate before its parts. Only show the drawing
		-- if every tap has something to reveal, including the final paw.
		local complete = hasBase
		if stepKey then
			for i = 1, steps do
				if not seen[i] then complete = false break end
			end
		else
			complete = complete and #toes == steps and paw and heels == 2
			table.sort(toes, function(a, b) return a.Position.X < b.Position.X end)
			for i, toe in toes do marks[toe] = i end
		end
		if not complete then
			local view = model.Parent
			if view then view:Destroy() end
			icon.Visible = true
			table.clear(marks)
			table.clear(crust)
			model = nil
		end
	end

	-- The picture and the labeled action share one local step. Leave
	-- controller focus on the labeled action when the card changes.
	local picture = KitchenCard.picture(row, "DecorateTreat")
	local dots: {Frame} = {}
	if not model then
		for i = 1, steps do
			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromOffset(10, 10)
			dot.Position = UDim2.fromOffset(35 + (i - (steps + 1) / 2) * 14, 60)
			dot.BorderSizePixel = 0
			Widgets.corner(dot, 5)
			dot.Parent = picture
			dots[i] = dot
		end
	end

	local function paint(button: TextButton, animate: boolean)
		local done = progress.count == steps
		local verb = if bun and progress.count >= 2 then "Sugar" else gameInfo.verb
		button.Text = if done then "Again!" else ("%s %d/%d"):format(verb, progress.count, steps)
		button.BackgroundColor3 = if done then Palette.Leaf else Palette.Maroon
		for i, dot in dots do
			dot.BackgroundColor3 = if i <= progress.count then Palette.Maroon else Palette.Parchment
		end
		for part, step in marks do
			local fade = if step <= progress.count then 0 elseif macaron or baklava or matcha or recipe.id == "Conchas" then 1 else 0.83
			local landing = landings[part]
			-- Only replay needs to repaint earlier steps and cancel pending drops.
			if animate and step ~= progress.count and progress.count ~= 1 then continue end
			local wrap = wraps[part]
			local cap = caps[part]
			if cap then
				-- The press lowers the sugar cap onto the bun. Work from
				-- the finished pose so repeated stamps cannot sink it.
				local pressed = step <= progress.count
				local pose = if pressed then cap.pose else CFrame.new(0, 0.065, 0) * cap.pose
				local color = if pressed then cap.color else Palette.Dough
				if animate then
					TweenService:Create(part, TweenInfo.new(0.2), {CFrame=pose, Color=color}):Play()
				else
					part.CFrame, part.Color = pose, color
				end
			elseif wrap then
				local closed = step <= progress.count
				local start = part:GetAttribute("FlatPose")
				local size = if closed then wrap.size else part:GetAttribute("FlatSize") or wrap.size
				local pose = if closed then wrap.pose else start or CFrame.new(0, -0.36, 0) * wrap.pose
				local alpha = if closed or start then 0 else 1
				if animate then
					TweenService:Create(part, TweenInfo.new(0.28), {CFrame = pose, Size = size, Transparency = alpha}):Play()
				else
					part.CFrame, part.Size, part.Transparency = pose, size, alpha
				end
			elseif glazes[part] then
				-- Spread honey outwards without lifting it off the pastry.
				local full = glazes[part]
				local size = if fade == 0 then full else Vector3.new(full.X * 0.2, full.Y, full.Z * 0.2)
				if animate then
					TweenService:Create(part, TweenInfo.new(0.18), {Size = size, Transparency = fade}):Play()
				else
					part.Size, part.Transparency = size, fade
				end
			elseif animate and landing then
				-- Lift only the new toppings. Always aim for the
				-- original pose so rapid taps never lift a topping twice.
				if step == progress.count then
					part.CFrame = CFrame.new(0, 0.48, 0) * landing
				end
				TweenService:Create(part, TweenInfo.new(0.2), { CFrame = landing, Transparency = fade }):Play()
			elseif animate then
				TweenService:Create(part, TweenInfo.new(0.16), { Transparency = fade }):Play()
			else
				part.Transparency = fade
			end
		end
		for part, baked in crust do
			local shade = Palette.Dough:Lerp(baked, progress.count / steps)
			if animate then
				TweenService:Create(part, TweenInfo.new(0.22), { Color = shade }):Play()
			else
				part.Color = shade
			end
		end
	end

	local button: TextButton
	local function decorate()
		local oven = state.data.ovens[slot]
		if currentPanel ~= panel or row.Parent ~= content or ovenDrawings[slot] ~= progress or not oven or oven.recipeId ~= recipe.id
			or oven.readyAt ~= deadline then return end
		-- The countdown can expire just before the button is redrawn.
		-- Protect the next tap even during that last fraction of a second.
		pausePurchases()
		if serverNow() >= deadline then return end
		progress.count = progress.count % steps + 1
		paint(button, true)
	end
	button = Widgets.rowButton(row, "", true, decorate)
	-- During the lesson, Collect can receive focus before release fires.
	local tracked = if lesson then row else nil
	KitchenCard.bind(picture, decorate, tracked, true)
	KitchenCard.bind(button, nil, tracked, true)
	button.Name = if order == -1 then "KitchenOven" else "OvenSlot" .. slot
	KitchenCard.sizeAction(row, button)
	paint(button, false)
	kitchenTimer(row, sub, deadline, Upgrades.bakeSeconds(recipe.bakeSeconds, state.data.upgrades, state.data.ovens[slot].duration), "Baking")
	return row
end

-- Keep the HUD and pot on the same oven, even for simultaneous bakes.
-- Once something is ready, the next deadline updates the number of ready treats.
local function ovenQueue(data: any, now: number): (number, Recipes.Recipe?, string, number, number, Prompts.CounterOrder?)
	local ovens = data.ovens
	local guest = if data.tutorialDone and not ticket and not caseRecipe then Prompts.liveCounter() else nil
	if guest and ((data.goods[guest.id] or 0) > 0 or (data.enchanted[guest.id] or 0) > 0) then guest = nil end
	local earliest, nextChange = math.huge, math.huge
	local first, ready = "", 0
	local requested, requestedAt = "", math.huge
	for slot, oven in ovens do
		if oven.readyAt <= now then
			ready += 1
			if guest and oven.recipeId == guest.id and (oven.readyAt < requestedAt
				or (oven.readyAt == requestedAt and slot < requested)) then
				requested, requestedAt = slot, oven.readyAt
			end
		else
			nextChange = math.min(nextChange, oven.readyAt)
		end
		if oven.readyAt < earliest or (oven.readyAt == earliest and slot < first) then
			earliest, first = oven.readyAt, slot
		end
	end
	-- A matching letter needs the same stock. Keep the usual order and
	-- avoid promising that treat to the guest while the letter is open.
	if guest and requested ~= "" then
		for _, wish in data.wishes do
			if wish.recipeId == guest.id then
				guest = nil
				break
			end
		end
		if guest then first, earliest = requested, requestedAt end
	end
	local recipe = if first ~= "" then Recipes.ById[ovens[first].recipeId] else nil
	return earliest, recipe, first, ready, nextChange, guest
end

-- Use the same next task on the kitchen dial and in the full oven menu.
-- Ready treats lead. Otherwise show the next timer we can act on.
local function batterFirst(pot: any, free: number?, finish: number, ready: number): boolean
	return ready == 0 and pot.recipeId ~= nil and free ~= nil and (pot.readyAt or 0) < finish
end

-- A case trip outlives its compass arrow. Remember only the chosen stack,
-- never a reserved item, shelf slot or permission to spend it.
local displayView: {
	manual: boolean, caseIndex: number?,
	pick: {id: string, gold: boolean, untilTime: number, gone: boolean?}?,
	pending: {key: string, enchanted: boolean, caseIndex: number?}?,
	placed: {key: string, id: string, gold: boolean}?,
	leftShelf: boolean?,
} = {manual = false}

-- These counts are suggestions for this session only. A bake must both
-- increase the baked total and add to loose stock. Taking a case apart
-- must not put old treats on the tray.
local fresh: { [string]: { [string]: number } } = { goods = {}, enchanted = {} }
local function updateTray(before: any, data: any)
	if not before or not data.tutorialDone then
		displayView.pick = nil
		table.clear(fresh.goods)
		table.clear(fresh.enchanted)
		return
	end
	-- Keep the receipt as history, but never outline a later refill, even
	-- when a customer bought the first plate before the reply arrived.
	local tracked = displayView.pending or displayView.placed
	if tracked then
		local prior, item = before.showcase[tracked.key], data.showcase[tracked.key]
		if prior and (not item or prior.recipeId ~= item.recipeId or prior.enchanted ~= item.enchanted) then
			displayView.leftShelf = true
		end
	end
	local baked = math.max(0, data.stats.baked - before.stats.baked)
	for _, pile in {"goods", "enchanted"} do
		for _, recipe in Recipes.List do
			local id = recipe.id
			local delta = (data[pile][id] or 0) - (before[pile][id] or 0)
			local change = math.min(delta, baked)
			local left = (fresh[pile][id] or 0) + change
			fresh[pile][id] = if left > 0 then left else nil
			baked -= math.max(0, change)
		end
	end
	local pick = displayView.pick
	if pick and not pick.gone then
		local pile = if pick.gold then "enchanted" else "goods"
		if not fresh[pile][pick.id] then pick.gone = true end
		for _, wish in data.wishes do
			if wish.recipeId == pick.id then pick.gone = true end
		end
	end
end

local function freshTray(guestOnly: boolean?, forPip: boolean?): string?
	local data = state.data
	if not next(fresh.goods) and not next(fresh.enchanted) then return nil end
	-- Several ovens can finish together. Prefer the requested tray over
	-- an unrelated partial wish. Keep the guest's own wish and plain stock first.
	local guest = if not ticket and not caseRecipe then Prompts.liveCounter() else nil
	if guest then
		local pile = if (data.goods[guest.id] or 0) > 0 then "goods" else "enchanted"
		if not fresh[pile][guest.id] or (data[pile][guest.id] or 0) < 1 then guest = nil end
	end
	if guestOnly and not guest then return nil end
	local case = if guestOnly then nil else Upgrades.firstCaseSpace(data.upgrades, data.showcase)
	local wanted: { [string]: number } = {}
	for i, wish in data.wishes do
		if not wanted[wish.recipeId] or (ticket and ticket.wishKey and ticket.wishKey == state.wishKeys[i]) then
			wanted[wish.recipeId] = i
		end
	end
	-- While other ovens are occupied, show only the fresh plate for
	-- this guest. Never take a matching wish's supplies.
	if guestOnly and guest and wanted[guest.id] then return nil end
	for _, pile in {"goods", "enchanted"} do
		for _, recipe in Recipes.List do
			local id = recipe.id
			if not fresh[pile][id] or (data[pile][id] or 0) < 1 then continue end
			local enchanted = pile == "enchanted"
			local title = if enchanted then ENCHANTED .. " Enchanted " .. recipe.name else recipe.name
			local letter = if forPip then nil else wanted[id]
			if guest and guest.id ~= id then continue end
			local hint = if case then "Open Sell, then Show 1." else "Cases full. Check your shop."
			local label = if case then "Find case" else "Open Sell"
			if forPip and not guest then
				hint = "Show your loaf to Pip!"
				watchKey = function() return if Prompts.liveCounter() then "guest" else "case" end
			elseif letter then
				local needed = data.wishes[letter].amount
				hint = ("Save for a wish • %d/%d"):format(wishStock(data, id, needed), needed)
				label = "Wishes"
			elseif guest then
				title = "★ " .. title
				hint, label = "For " .. guest.name .. "\nLook for the ★.", "Find guest"
				watchKey = function() return if Prompts.liveCounter() == guest then "waiting" else "left" end
			end
			-- Count fresh treats still in the bag, including duplicates. Keep
			-- the strip short even after many rounds without a sale.
			local icons: {string} = {}
			local total = 0
			for _, kind in {"goods", "enchanted"} do
				for _, treat in Recipes.List do
					local count = math.min(fresh[kind][treat.id] or 0, data[kind][treat.id] or 0)
					total += count
					for _ = 1, math.min(count, 6 - #icons) do
						table.insert(icons, if kind == "enchanted" then ENCHANTED .. treat.icon else treat.icon)
					end
				end
			end
			if total > 1 then
				hint ..= "\nFresh  " .. table.concat(icons, " ")
				if total > #icons then hint ..= " +" .. tostring(total - #icons) end
			end
			local panel = currentPanel
			local row: Frame
			row = Widgets.row(content, -1, recipe.icon, title, hint, label, true, function()
				if currentPanel ~= panel or row.Parent ~= content or state.data ~= data
					or (data[pile][id] or 0) < 1 or os.clock() < nextPurchase then return end
				if forPip and (ticket or caseRecipe or Prompts.liveCounter() ~= guest) then return end
				if guest and not letter and (ticket or caseRecipe or Prompts.liveCounter() ~= guest) then return end
				pausePurchases()
				if letter then
					markedWish = state.wishKeys[letter]
					BakeryUI.open("Wishes")
				elseif guest then
					BakeryUI.close(true)
				elseif case then
					if travelForRecipe(if forPip then "Case" else "ShowOne") and not forPip then
						displayView.pick = {id = id, gold = enchanted, untilTime = os.clock() + 90}
					end
				else
					BakeryUI.open("Display")
				end
			end, if enchanted then recipe.glow else Palette.Gilt, 76)
			treatPicture(row, id, enchanted)
			local button = row:FindFirstChildWhichIsA("TextButton", true)
			if button then
				button.Name = "Fresh_" .. pile .. "_" .. id .. "_" .. label
				button.Size = UDim2.fromOffset(104, 46)
				local actions = row:FindFirstChild("Actions") :: Frame
				actions.Size = UDim2.fromOffset(0, 46)
				if guestOnly then
					row.LayoutOrder = -4 -- above the batter timer and Bake button
					return button.Name
				end
			end
			return nil
		end
	end
	return nil
end

-- While mixing, show oven progress and directions for the next step.
local function kitchenNext(atPot: boolean, hasTicket: boolean?, matchingGuest: boolean?): string?
	local data = state.data
	-- A second batch can be waiting in the pot while every oven is full.
	-- Point to the oven even with the tutorial hidden by the panel.
	if atPot then
		local readyAt, nextRecipe, nextSlot, readyCount, nextChange, guest = ovenQueue(data, serverNow())
		flipsAt(nextChange)
		if nextRecipe then
			if readyCount > 0 then
				local title = if readyCount > 1 then ("%d treats"):format(readyCount) else nextRecipe.name
				if guest and guest.id == nextRecipe.id then
					title = "★ " .. title
					watchKey = function() return if Prompts.liveCounter() == guest then "waiting" else "left" end
				end
				local row: Frame
				row = Widgets.row(content, -1, nextRecipe.icon, title, "Ready to take out!",
					"Find oven", true, function()
						if currentPanel ~= "Pot" or state.data ~= data or row.Parent ~= content
							or os.clock() < nextPurchase then return end
						travelForRecipe("Oven")
					end, Palette.Lantern)
				local take = row:FindFirstChildWhichIsA("TextButton", true)
				if take then take.Name = "KitchenOven" end
			elseif decorations[nextRecipe.id] then
				decorateRow(-1, nextSlot, readyAt, nextRecipe.name, nextRecipe)
			else
				local row, sub = Widgets.row(content, -1, nextRecipe.icon, nextRecipe.name, "", nil, false, nil)
				row.Name = "KitchenOven"
				row.Selectable = true -- keep controller focus here until Find oven appears
				kitchenTimer(row, sub, readyAt, Upgrades.bakeSeconds(nextRecipe.bakeSeconds, data.upgrades, data.ovens[nextSlot].duration), "Baking")
			end
			return nil
		end
	end
	if hasTicket or not data.tutorialDone then return nil end
	if data.pot.recipeId then
		-- Maple can start a mix while a child is taking out a guest's
		-- treat. Keep directions at the oven without interrupting the pot.
		if atPot or ticket or caseRecipe or wishSuggestion(data, false) then return nil end
		return freshTray(true)
	end
	-- After Skip the tutorial hand is gone. Give the first loaf the
	-- same destination, or point to Pip directly for a tracked order.
	local bread = Recipes.StarterId
	if data.stats.sold == 0 and data.stats.baked == 1 and (fresh.goods[bread] or fresh.enchanted[bread])
		and not ticket and not caseRecipe and not matchingGuest and not data.pot.choice
		and not next(data.showcase) and not next(data.ovens) then
		local order = Prompts.liveCounter()
		if not order or order.id == bread then return freshTray(false, true) end
	end
	local index = wishSuggestion(data, false)
	if index then
		local wish = data.wishes[index]
		local recipe = Recipes.ById[wish.recipeId]
		local key = state.wishKeys[index]
		local row: Frame
		row = Widgets.row(content, -1, "💌", "Wish ready!", ("%d × %s %s"):format(wish.amount, recipe.icon, recipe.name),
			"Wishes", true, function()
				if row.Parent ~= content or state.data ~= data or state.wishKeys[index] ~= key
					or os.clock() < nextPurchase then return end
				pausePurchases()
				markedWish = key
				BakeryUI.open("Wishes")
			end, Palette.Lantern)
		local button = row:FindFirstChildWhichIsA("TextButton", true)
		if button then button.Name = "TicketAction" end
		return nil
	end
	if not matchingGuest and not next(data.ovens) then return freshTray() end
	-- The guest can be served as soon as their plate is in the bag.
	-- Other ready batches keep their own Collect controls below the tray.
	if not atPot then return freshTray(true) end
	return nil
end

local function cartTotal(cost: number, seeds: number): string
	return ("Cart %d + seeds %d = %d %s"):format(cost, seeds, cost + seeds, CURRENCY)
end

-- During the first loaf, opening the other machine should lead back to
-- the current step. Closing the window reveals the tutorial's own hand
-- and compass, so there is no second waypoint or station action.
local function firstLoafDirections(panelId: string, expand: () -> ()): boolean
	local data = state.data
	if data.tutorialDone ~= false or ticket or data.stats.sold ~= 0 or next(data.showcase)
		or Upgrades.ovenCount(data.upgrades) ~= 1 or (data.workers and next(data.workers)) then return false end
	local pot, oven = data.pot, data.ovens["1"]
	local bread = Recipes.StarterId
	if pot.recipeId or (pot.choice and pot.choice ~= bread) or (pot.added and next(pot.added)) then return false end
	local label: string
	local hint: string
	local baking = false
	if next(data.goods) or next(data.enchanted) then
		if next(data.ovens) or pot.choice or data.stats.baked ~= 1 or not (data.goods[bread] or data.enchanted[bread]) then return false end
		label, hint = "Find case", "Show your loaf to Pip!"
	elseif data.stats.baked ~= 0 then
		return false
	elseif panelId == "Oven" and not next(data.ovens) then
		label, hint = "Find pot", if pot.choice then "Mix your bread first." else "Pick bread at the pot."
	elseif panelId == "Pot" and oven and oven.recipeId == bread and not pot.choice then
		baking = serverNow() < oven.readyAt
		label, hint = "Find oven", if baking then "Your loaf is baking" else "Ready to collect!"
	else
		return false
	end

	local recipe = Recipes.ById[bread]
	local row: Frame
	if baking then
		row = decorateRow(-1, "1", oven.readyAt, hint, recipe)
	else
		row = Widgets.row(content, 1, recipe.icon, recipe.name, hint, nil, false, nil, Palette.Gilt, 44)
		treatPicture(row, bread, data.enchanted[bread] ~= nil)
	end
	local function current(): boolean
		return currentPanel == panelId and state.data == data and row.Parent == content
			and not ticket and os.clock() >= nextPurchase
	end
	local find = Widgets.button(content, label, true, function()
		if not current() then return end
		pausePurchases()
		BakeryUI.close(true)
	end)
	find.Name = "LessonRoute"
	find.LayoutOrder = 2
	find.BackgroundColor3 = Palette.Maroon
	find.Size = UDim2.new(1, -8, 0, 48)
	local more = Widgets.button(content, "All controls", true, function()
		if not current() then return end
		expand()
		pausePurchases()
		BakeryUI.open(panelId)
	end)
	more.Name = "Manual" .. panelId
	more.LayoutOrder = 3
	more.BackgroundColor3 = Palette.Parchment
	more.TextColor3 = Palette.Walnut
	more.Size = UDim2.new(1, -8, 0, 44)
	return true
end

-- Pot-only helpers stay in a block to leave room under Luau’s local register limit.
do
-- A changing wish list must never redirect a ticket to a lookalike letter.
local function recipeTicket(): string?
	local index = syncTicket(state)
	local target = ticket
	if not target then return nil end
	local data = state.data
	local recipe = Recipes.ById[target.recipeId]
	local key = target.wishKey
	local wish = if index then data.wishes[index] else nil
	local pot = data.pot
	if not wish and pot.choice == recipe.id then return recipe.id end

	local amount = if wish then wish.amount else 0
	local have = if wish then wishStock(data, recipe.id, amount) else 0
	local done = wish ~= nil and have == amount
	local baking = 0
	for _, oven in data.ovens do
		if oven.recipeId == recipe.id then baking += 1 end
	end
	local customer = wish and Customers.ById[wish.customerId]
	local hint = if customer then ("%s %s • %d/%d ready"):format(customer.icon, customer.name, have, amount)
		else "From your recipe book"
	local label: string? = nil
	if done then
		label = "Wishes"
	elseif not wish or have + baking < amount then
		if pot.recipeId then
			hint ..= if pot.recipeId == recipe.id then " • In the pot" else " • Finish your mix first"
		elseif pot.choice ~= recipe.id then
			local partial = pot.added and next(pot.added) ~= nil
			label = if partial then "Switch" else "Pick"
			if partial then hint ..= " • Extra ingredients go back on the shelf." end
		end
	end
	if wish and not done and baking > 0 then
		hint ..= (" • %d in oven"):format(baking)
	end
	local row: Frame
	row = Widgets.row(content, -2, recipe.icon, recipe.name, hint, label, label ~= nil, function()
		if currentPanel ~= "Pot" or row.Parent ~= content or state.data ~= data
			or ticket ~= target or os.clock() < nextPurchase then return end
		pausePurchases()
		if done then
			markedWish = key
			BakeryUI.open("Wishes")
		elseif label then
			request("ChoosePotRecipe", recipe.id)
		end
	end, if done then Palette.Leaf else Palette.Gilt)
	Widgets.ticket(row, amount, have)
	local button = row:FindFirstChildWhichIsA("TextButton", true)
	if button then button.Name = "TicketAction" end
	return recipe.id
end

-- Both the picture picker and the quick strip select only a recipe.
-- Buying basics or mixing still needs a separate tap on the basket.
local function pickAtPot(data: any, id: string, guest: Prompts.CounterOrder?)
	if currentPanel ~= "Pot" or state.data ~= data or os.clock() < nextPurchase then return end
	if data.pot.recipeId or data.pot.choice == id or not data.recipes[id] then return end
	if guest and guest.id == id and Prompts.potOrder(data) ~= guest then return end
	pausePurchases()
	if ticket and ticket.recipeId ~= id then ticket = nil end
	request("ChoosePotRecipe", id)
end

local function pictureHint(data: any, recipe: Recipes.Recipe): string
	local basket = Ingredients.BasketFor(data, recipe)
	if #basket.crops > 0 then return "Grow " .. table.concat(basket.crops, ", ") end
	if basket.gift then return "Free mix from Pip!" end
	if basket.cost == 0 then return "Ready to mix!" end
	if basket.cost > data.coins then
		return ("Need %d more %s"):format(basket.cost - data.coins, CURRENCY)
	end
	return ("Mix for %d %s"):format(basket.cost, CURRENCY)
end

-- Show one full-size plate at a time. Browsing stays on the client, even
-- when the player has a partially filled bowl or an active wish ticket.
local function picturePicker(order: number, wanted: string?, guest: Prompts.CounterOrder?): number
	local data = state.data
	if data.pot.recipeId then return order end
	local pages: { Recipes.Recipe } = {}
	local index = 1
	local preferred = previewRecipe or wanted or data.pot.choice or (guest and guest.id) or data.pot.last or Recipes.StarterId
	for _, recipe in Recipes.List do
		if data.recipes[recipe.id] then
			table.insert(pages, recipe)
			if preferred == recipe.id then index = #pages end
		end
	end
	if #pages == 0 then return order end
	-- Keep the buttons near the plate. Longer guest names and shopping
	-- lists wrap below them, so they cannot move Pick under a finger.
	local card = Instance.new("Frame")
	card.Name = "PicturePicker"
	card.LayoutOrder = order
	card.Size = UDim2.new(1, -8, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Palette.Butter
	Widgets.corner(card, 12)
	Widgets.stroke(card, Palette.Gilt, 3)
	Widgets.padding(card, 6)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = card

	local header = Instance.new("Frame")
	header.Name = "PictureHeader"
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 84)
	header.AutomaticSize = Enum.AutomaticSize.Y
	header.LayoutOrder = 1
	header.Parent = card
	-- The fallback icon and the 3D preview share a holder. Rotating a
	-- phone moves both together without rebuilding the pastry or camera.
	local plate = Instance.new("Frame")
	plate.Name = "PicturePlate"
	plate.BackgroundTransparency = 1
	plate.Size = UDim2.fromOffset(84, 84)
	plate.Parent = header
	local icon = Widgets.label(plate, "", 32, {
		Name = "Icon", Font = Enum.Font.SourceSans, Size = plate.Size,
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	local details = Instance.new("Frame")
	details.Name = "PictureDetails"
	details.BackgroundTransparency = 1
	details.AutomaticSize = Enum.AutomaticSize.Y
	details.Parent = header
	local stack = Instance.new("UIListLayout")
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Padding = UDim.new(0, 4)
	stack.Parent = details
	local title = Widgets.wrapLabel(details, "", 16, {
		Name = "Title", LayoutOrder = 1, Font = Widgets.HeadingFont,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	-- Reserve two lines even for short names when browsing on a phone.
	title.Size = UDim2.new(1, 0, 0, 40)
	if data.pot.added and next(data.pot.added) ~= nil then
		Widgets.wrapLabel(details, "Switch puts extras back on the shelf.", 14, {
			Name = "ShelfNotice", LayoutOrder = 2, TextColor3 = Palette.Walnut,
		})
	end
	local controls = Instance.new("Frame")
	controls.Name = "PictureControls"
	controls.BackgroundTransparency = 1
	controls.LayoutOrder = 3
	controls.Size = UDim2.new(1, 0, 0, 48)
	controls.Parent = details
	local guestLine = Widgets.wrapLabel(card, "", 16, {
		Name = "PictureGuest", LayoutOrder = 2, Font = Widgets.HeadingFont,
		TextColor3 = Palette.Maroon,
	})
	local hint = Widgets.wrapLabel(card, "", 14, {
		Name = "Subtitle", LayoutOrder = 3, TextColor3 = Palette.Walnut,
	})

	local stacked: boolean? = nil
	local function fitPicture()
		-- Leave at least 156 px for three 46 px or wider buttons.
		local narrow = card.AbsoluteSize.X < 260
		if stacked == narrow then return end
		stacked = narrow
		plate.Position = if narrow then UDim2.new(0.5, -42, 0, 0) else UDim2.fromOffset(0, 4)
		details.Position = if narrow then UDim2.fromOffset(0, 88) else UDim2.fromOffset(92, 0)
		details.Size = UDim2.new(1, if narrow then 0 else -92, 0, 0)
	end
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPicture)
	card.Parent = content
	fitPicture()

	local pick = Widgets.button(controls, "Pick", true, function()
		if card.Parent ~= content or not controls.Parent then return end
		pickAtPot(data, pages[index].id, guest)
	end)
	pick.Name = "PicturePick"
	pick.Position = UDim2.fromScale(if #pages == 1 then 0 else 1/3, 0)
	pick.Size = if #pages == 1 then UDim2.fromScale(1, 1) else UDim2.new(1/3, -4, 1, 0)

	local function paint()
		local recipe = pages[index]
		previewRecipe = recipe.id
		local selected = recipe.id == data.pot.choice
		local partial = not selected and data.pot.added and next(data.pot.added) ~= nil
		title.Text = ("%d/%d  %s"):format(index, #pages, recipe.name)
		hint.Text = pictureHint(data, recipe)
		guestLine.Visible = guest ~= nil and recipe.id == guest.id
		guestLine.Text = ""
		if guest and recipe.id == guest.id then
			title.Text = "★ " .. guest.icon .. " " .. recipe.name
			guestLine.Text = "For " .. guest.name
		end
		pick.Text = if selected then "Picked ✓" elseif partial then "Switch" else "Pick"
		pick.Selectable = not selected
		pick.AutoButtonColor = not selected
		pick.BackgroundColor3 = if selected then Palette.Parchment else Palette.Maroon
		pick.TextColor3 = if selected then Palette.Walnut else Palette.Butter
		local oldPlate = plate:FindFirstChild("FreshTray")
		if oldPlate then oldPlate:Destroy() end
		icon.Text = recipe.icon
		icon.Visible = true
		treatPicture(plate, recipe.id)
	end
	if #pages > 1 then
		for _, step in {-1, 1} do
			local back = step < 0
			local turn = Widgets.button(controls, if back then "‹ Back" else "Next ›", true, function()
				if card.Parent ~= content or not controls.Parent or state.data ~= data or currentPanel ~= "Pot" then return end
				index = (index - 1 + step) % #pages + 1
				paint()
			end)
			turn.Name = if back then "PictureBack" else "PictureNext"
			turn.Position = if back then UDim2.new(0, 0, 0, 0) else UDim2.new(2/3, 2, 0, 0)
			turn.Size = UDim2.new(1/3, -6, 1, 0)
		end
	end
	paint()
	return order + 1
end

-- One picture per measure. The shop's milk model is a pair of bottles,
-- so draw single measures here without extra cameras or moving controls.
function KitchenCard.loafSupplies(row: Frame, basket: Ingredients.Basket)
	local strip = Instance.new("Frame")
	strip.Name = "LoafSupplies"
	strip.LayoutOrder = 3
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromOffset(120, 30)
	strip.Active, strip.Selectable = false, false

	local function piece(name: string, x: number, y: number, w: number, h: number, color: Color3, radius: number)
		local shape = Instance.new("Frame")
		shape.Name = name
		shape.Position, shape.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		shape.BackgroundColor3 = color
		shape.BorderSizePixel = 0
		shape.Active, shape.Selectable = false, false
		if radius > 0 then Widgets.corner(shape, radius) end
		shape.Parent = strip
		return shape
	end
	local function mark(text: string, x: number, y: number, w: number, h: number)
		local glyph = Instance.new("TextLabel")
		glyph.Text = text
		glyph.BackgroundTransparency = 1
		glyph.TextColor3 = Palette.Walnut
		glyph.TextScaled = true
		glyph.Position, glyph.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		glyph.Active, glyph.Selectable = false, false
		glyph.Parent = strip
	end

	local x = 0
	for _ = 1, basket.fromShelf.Flour do
		piece("Fold", x+4, 3, 13, 6, Palette.Dough, 2)
		piece("Tie", x+5, 7, 11, 3, Palette.Walnut, 1)
		piece("Flour", x, 9, 21, 19, Palette.CrustDark, 5)
		piece("Canvas", x+1, 10, 19, 16, Palette.Dough, 4)
		mark(Ingredients.ById.Flour.icon, x+3, 10, 15, 16)
		x += 23
	end
	mark("+", x, 6, 13, 20)
	x += 16
	for _ = 1, basket.fromShelf.Milk do
		piece("Neck", x+4, 3, 8, 10, Palette.SageDark, 2)
		piece("Milk", x, 9, 16, 19, Palette.SageDark, 5)
		piece("Glass", x+2, 10, 12, 16, Palette.Frosting, 4)
		piece("Foil", x+3, 2, 10, 4, Palette.Twilight, 1)
		piece("Band", x+1, 15, 14, 5, Palette.Lavender, 1)
		x += 17
	end
	mark("→", x, 5, 16, 20)
	piece("Spoon", 110, 1, 4, 18, Palette.Walnut, 2).Rotation = 27
	piece("Bowl", 97, 12, 22, 16, Palette.Leaf, 8)
	piece("Glaze", 96, 12, 24, 5, Palette.SageDark, 2)
	piece("Dough", 98, 12, 20, 3, Palette.Dough, 1)
	KitchenCard.fitSupplies(row, strip)
end

function KitchenCard.tartSupplies(row: Frame, basket: Ingredients.Basket, berryMark: string)
	local strip = Instance.new("Frame")
	strip.Name = "TartSupplies"
	strip.LayoutOrder = 3
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromOffset(120, 36)
	strip.Active, strip.Selectable = false, false

	local index = 0
	local function glyph(name: string, value: string, y: number, height: number)
		local label = Instance.new("TextLabel")
		label.Name, label.Text = name .. index, value
		label.Position = UDim2.fromOffset((index - 1) * 24, y)
		label.Size = UDim2.fromOffset(22, height)
		label.TextScaled = true
		label.TextColor3 = Palette.Walnut
		label.BackgroundTransparency, label.BorderSizePixel = 1, 0
		label.Active, label.Selectable = false, false
		label.Parent = strip
		return label
	end
	for _, id in {"Flour", "Butter", "Sugar", "Strawberries"} do
		local item = Ingredients.ById[id]
		for unit = 1, Recipes.ById.StrawberryTart.ingredients[id] do
			index += 1
			glyph("TartItem", item.icon, 0, 20)
			local have = unit <= basket.fromShelf[id]
			local mark = if have then "✓" elseif item.price then tostring(item.price) .. CURRENCY else berryMark
			local badge = glyph("TartMark", mark, 20, 16)
			badge.BackgroundTransparency = 0
			badge.BackgroundColor3 = if have then Palette.Leaf else Palette.Parchment
			if have then badge.TextColor3 = Palette.Butter end
			Widgets.corner(badge, 5)
		end
	end
	KitchenCard.fitSupplies(row, strip)
end

function KitchenCard.fitSupplies(row: Frame, strip: Frame)
	-- In short landscape windows, keep the whole Mix 1 button in reach.
	-- Reserve room beside the two lines without changing the row's layout.
	local text = row:FindFirstChild("Text") :: Frame
	local inset = Instance.new("UIPadding")
	local beside: boolean? = nil
	-- The tart's smaller picture leaves 110px for the balance on a
	-- 296px row. Portrait stacks the five ingredients under the price.
	local tart = strip.Name == "TartSupplies"
	local function fit()
		local wide = row.AbsoluteSize.X >= (if tart then 296 else 336)
		if beside == wide then return end
		beside = wide
		if wide then
			inset.PaddingRight = UDim.new(0, 128)
			inset.Parent = text
			strip.Parent = row
			strip.Position = UDim2.new(1, -120, 0, if tart then 2 else 7)
		else
			inset.Parent = nil
			strip.Parent = text
		end
	end
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

-- Use the same picture and full-width controls for the early recipes.
-- A paid mix starts on the picture and requires a separate selection.
local function firstMixCard(): boolean
	local data = state.data
	local trip = firstTartBasket(data)
	local breadFirst = trip and ticket and ticket.breadFirst
	local tart = trip and not breadFirst
	local basket = trip or firstLoafBasket(data)
	if not basket then return false end
	local recipe = if tart then Recipes.ById.StrawberryTart else Recipes.ById[Recipes.StarterId]
	local picked = data.pot.choice == recipe.id
	local garden = picked and #basket.crops > 0
	local paid = picked and not garden and basket.cost > 0
	local enabled = not paid or data.coins >= basket.cost
	local seed, berryMark, ripe = 0, "🌱", false
	local berryBed: number? = nil
	if tart and #basket.crops > 0 then
		local beds = Upgrades.gardenBedCount(data.upgrades)
		seed = Ingredients.SeedPlan(data, basket, beds).cost
		if seed == 0 then
			local ripeAt = math.huge
			for bed = 1, beds do
				local plot = data.garden[tostring(bed)]
				if plot and plot.cropId == "Strawberries" and plot.readyAt < ripeAt then
					ripeAt, berryBed = plot.readyAt, bed
				end
			end
			ripe = ripeAt <= serverNow()
			if ripe then
				berryMark = "🧺"
			else
				berryMark = "⏳"
				flipsAt(ripeAt)
			end
		end
	end
	local seedShort = seed > data.coins
	local offerBread = picked and tart and data.recipes[Recipes.StarterId] and (seedShort or not enabled)
	local hint, label = "Your first loaf", "Pick bread"
	local details: string? = nil
	if trip then
		if not picked then
			if tart then hint, label = "Your first tart", "Pick tart" end
		elseif basket.gift then
			hint, label = "Pip adds " .. table.concat(basket.basics, ", ") .. " for free!", "Free mix"
		elseif seedShort and offerBread then
			hint = ("Need %d more"):format(seed - data.coins)
			details = ("Seeds cost %d %s."):format(seed, CURRENCY)
			label = "🍞 Pick bread"
		elseif garden then
			label = "Garden"
			hint = if seed > 0 then ("Plant • %d %s"):format(seed, CURRENCY)
				elseif ripe then "Pick berries!"
				else "Still growing!"
		elseif paid then
			local left = data.coins - basket.cost
			local balance = if left < 0 then ("Need %d more"):format(-left)
				else ("%d - %d = %d left"):format(data.coins, basket.cost, left)
			if tart then
				hint = balance
				details = "Buy " .. table.concat(basket.basics, ", ")
			else
				hint = table.concat(basket.basics, ", ") .. "\n" .. balance
			end
			label = ("Buy & mix %d %s"):format(basket.cost, CURRENCY)
		else
			hint, label = "Ready to mix!", "Mix 1"
		end
	elseif picked then
		hint = ("%d flour + %d milk"):format(recipe.ingredients.Flour, recipe.ingredients.Milk)
		label = "Mix 1"
	elseif ticket then
		hint = "For Granny Wren"
	end
	if breadFirst and picked then
		local stock = {}
		for _, id in {"Flour", "Milk"} do
			local n = basket.fromShelf[id] or 0
			if n > 0 then table.insert(stock, ("%d %s"):format(n, id:lower())) end
		end
		if #stock > 0 then hint ..= "\nUse your " .. table.concat(stock, " + ") .. "." end
		hint ..= "\nYour berries stay safe."
	end
	if offerBread then details = (details or "") .. "\nSell a loaf to earn Glimmer!" end
	-- Use the same wallet snapshot for focus, tap protection and checkout.
	local coins = data.coins
	local quote = if paid then basket.quote .. "@" .. tostring(coins)
		elseif tart and picked then label else nil
	if quote and quote ~= guideQuote and (paid or guideQuote ~= nil) then pausePurchases() end
	guideQuote = quote
	local title = if offerBread then "Sell a loaf" elseif tart then "Berry tart" else recipe.name
	local row = Widgets.row(content, 1, recipe.icon, title, hint, nil, false, nil, Palette.Gilt,
		if tart then 36 else 44, if tart then "Compact" else nil)
	treatPicture(row, recipe.id)
	if not trip then KitchenCard.loafSupplies(row, basket)
	elseif tart then KitchenCard.tartSupplies(row, basket, berryMark) end
	local function current(): boolean
		return row.Parent == content and currentPanel == "Pot" and state.data == data and os.clock() >= nextPurchase
	end
	local function chooseBread()
		if not offerBread or not current() then return end
		pausePurchases()
		request("ChoosePotRecipe", Recipes.StarterId)
	end
	local action = Widgets.button(content, label, enabled, function()
		if not enabled or not current() then return end
		if seedShort and offerBread then
			chooseBread()
		elseif not picked then
			pickAtPot(data, recipe.id)
		elseif garden then
			travelForRecipe("Garden", nil, nil, berryBed)
		else
			pausePurchases()
			request("BasketMix", recipe.id, if paid then {quote = basket.quote, coins = coins} else basket.quote)
		end
	end)
	if paid then
		row.Name = "PictureCost"
		row.Selectable = true
		action.Name = "PicturePay_" .. (quote :: string)
		if enabled then row.NextSelectionDown = action end
	else
		action.Name = if picked and not offerBread then "KitchenMix" else "PicturePick"
	end
	action.LayoutOrder = 2
	if enabled then action.BackgroundColor3 = Palette.Maroon end
	action.Size = UDim2.new(1, -8, 0, 48)
	local extra = offerBread and not enabled
	if extra then
		local bread = Widgets.button(content, "🍞 Pick bread", true, chooseBread)
		bread.Name = "PicturePick"
		-- Put the free way forward above an unaffordable mix.
		bread.LayoutOrder, action.LayoutOrder = 2, 3
		bread.Size = UDim2.new(1, -8, 0, 48)
		bread.BackgroundColor3 = Palette.Maroon
		row.NextSelectionDown = bread
	end
	local more = Widgets.button(content, "All controls", true, function()
		if not current() then return end
		manualPot = true
		if trip then ticket = nil end
		pausePurchases()
		BakeryUI.open("Pot")
	end)
	more.Name = "ManualPot"
	local nextOrder = if extra then 4 else 3
	if details then note(nextOrder, details) end
	more.LayoutOrder = if details then nextOrder + 1 else nextOrder
	more.BackgroundColor3 = Palette.Parchment
	more.TextColor3 = Palette.Walnut
	more.Size = UDim2.new(1, -8, 0, 44)
	return true
end

-- An optional shopping trip. Keep the short first-loaf lesson and
-- Pip's free rescue mix simple, with no extra stop at the market.
local function cartDirections(order: number): number
	local data = state.data
	local recipe = data.pot.choice and Recipes.ById[data.pot.choice]
	if not recipe or data.pot.recipeId then return order end
	local basket = Ingredients.BasketFor(data, recipe)
	if basket.gift or #basket.basics == 0 then return order end
	local hint = "Look for free. Buy one at a time."
	if #basket.crops > 0 then
		local seeds = Ingredients.SeedPlan(data, basket, Upgrades.gardenBedCount(data.upgrades))
		hint = cartTotal(basket.cost, seeds.cost)
	end
	local row: Frame
	row = Widgets.row(content, order, "🛒", "Walk to the cart", hint, "Find cart", true, function()
		if currentPanel ~= "Pot" or row.Parent ~= content or state.data ~= data or os.clock() < nextPurchase then return end
		travelForRecipe("CartItem")
	end, Palette.Sage, 56)
	return order + 1
end

-- Keep the first button in place as the safe choice. A new snapshot rebuilds
-- this row and dismisses any pending confirmation.
local function clearBowlRow(order: number): number
	local data = state.data
	local choice = data.pot.choice
	if not choice or data.pot.recipeId then return order end
	local workers = data.workers or {}
	local hint = {}
	if workers.Apprentice then table.insert(hint, "Maple waits for you.") end
	if workers.Gardener then table.insert(hint, "Fern saves room and Glimmer for this bake.") end
	local summary = if #hint > 0 then table.concat(hint, " ") else "You can put everything back for free."
	local row, sub = Widgets.row(content, order, "↩", "Changed your mind?", summary, nil, false, nil)
	local keep: TextButton
	local confirm: TextButton? = nil
	local function current()
		return currentPanel == "Pot" and state.data == data and row.Parent == content
	end
	local function cancel()
		if confirm then confirm:Destroy() end
		confirm = nil
		keep.Text, sub.Text = "Clear bowl", summary
	end
	keep = Widgets.rowButton(row, "Clear bowl", true, function()
		if not current() then return end
		if confirm then cancel() return end
		if os.clock() < nextPurchase then return end
		pausePurchases()
		local explain = {"Clear this recipe?"}
		if data.pot.added and next(data.pot.added) then table.insert(explain, "Food goes back on the shelf.") end
		if workers.Apprentice then table.insert(explain, "Maple can mix when you leave the pot.") end
		if workers.Gardener then table.insert(explain, "Fern can spend Glimmer on seeds.") end
		keep.Text, sub.Text = "Keep", table.concat(explain, " ")
		local clear: TextButton
		clear = Widgets.rowButton(row, "Clear", true, function()
			if not current() or confirm ~= clear or os.clock() < nextPurchase then return end
			pausePurchases()
			if GuiService.SelectedObject == clear then GuiService.SelectedObject = keep end
			cancel()
			request("ClearBowl", choice, data.pot.added or {})
		end)
		clear.Name = "ConfirmClearBowl"
		clear.Size = UDim2.fromOffset(76, 44)
		confirm = clear
	end)
	keep.LayoutOrder = 100
	keep.Name = "ClearBowl"
	keep.Size = UDim2.fromOffset(104, 44)
	return order + 1
end

function renderers.Pot()
	if not manualPot and firstLoafDirections("Pot", function() manualPot = true end) then return end
	if firstMixCard() then return end
	local wanted = recipeTicket()
	local data = state.data
	local guest = if not wanted then Prompts.potOrder(data) else nil
	kitchenNext(true, wanted ~= nil, guest ~= nil)
	local pot = data.pot
	local potBusy = pot.recipeId ~= nil
	local freeOven = firstFreeOven()
	if potBusy or not pot.choice then guideQuote = nil end
	if potBusy or pot.choice then potRow(0, freeOven, guest) end
	-- A guest suggests a picture, never a recipe ticket or a purchase.
	-- Keep the strip still under a finger if they leave mid-browse.
	if not previewRecipe then guestPin = if guest then guest.id else nil end
	if guest then
		watchKey = function() return if Prompts.potOrder(data) == guest then "waiting" else "left" end
	end
	local order = cartDirections(picturePicker(1, wanted, guest))
	order = clearBowlRow(order)

	heading(order, if potBusy then "Finish this batch first" else "Quick picks")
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
			b.Name = "Recipe_" .. recipe.id
			b.LayoutOrder = if (wanted or guestPin) == recipe.id then 0 else i
			b.Selectable = not potBusy and not chosen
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
			if guest and guest.id == recipe.id then
				Widgets.label(b, "★", 18, {
					Name = "GuestStar",
					TextColor3 = Palette.Maroon,
					Position = UDim2.fromOffset(64, 2),
					Size = UDim2.fromOffset(22, 24),
					TextXAlignment = Enum.TextXAlignment.Center,
				})
			end
			if not potBusy and not chosen then
				b.Activated:Connect(function()
					if b.Parent and strip.Parent == content then pickAtPot(data, recipe.id, guest) end
				end)
			end
		end
	end

	local recipe = if pot.choice then Recipes.ById[pot.choice] else nil
	if not recipe then
		note(order, if potBusy then "Watch the timer above." else "Picking a recipe is free. Mix when you’re ready.")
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
		local seen = { choice = recipe.id, added = table.clone(added) }
		local prefix = "Scoop_" .. recipe.id .. "_"
		local function manual(parent: Frame, action: string, value: any?)
			if potBusy or parent.Parent ~= content or currentPanel ~= "Pot"
				or state.data ~= data or os.clock() < nextPurchase then return end
			pausePurchases()
			request(action, value, seen)
		end
		local grid = Instance.new("Frame")
		grid.Name = "Ingredients"
		grid.LayoutOrder = order
		grid.BackgroundTransparency = 1
		grid.Size = UDim2.new(1, -8, 0, 0)
		grid.AutomaticSize = Enum.AutomaticSize.Y
		grid.Parent = content
		local gridLayout = Instance.new("UIGridLayout")
		gridLayout.CellSize = UDim2.fromOffset(136, 216)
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
			card.Name = prefix .. ingredient.id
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
				TextColor3 = if have == 0 and not done then Palette.Maroon else Palette.Walnut,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 122),
				Size = UDim2.new(1, -8, 0, 16),
			})
			-- One dot per scoop. Keep the numeric count for early readers.
			Widgets.label(card, string.rep("● ", inPot) .. string.rep("○ ", needed - inPot), 17, {
				Name = "Scoops",
				Font = Enum.Font.SourceSansBold,
				TextColor3 = Palette.SageDark,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 139),
				Size = UDim2.new(1, -8, 0, 20),
			})
			local undo = Widgets.button(card, "Undo 1", not potBusy and inPot > 0, function()
				manual(grid, "TakeFromPot", ingredient.id)
			end)
			undo.Name = card.Name .. "_Undo"
			undo.Size = UDim2.fromOffset(59, 44)
			undo.Position = UDim2.new(0, 6, 1, -50)
			local addOne = Widgets.button(card, if done then "Added" else "Add 1", not potBusy and not done and have > 0, function()
				manual(grid, "DropIngredient", ingredient.id)
			end)
			addOne.Name = card.Name .. "_Add"
			addOne.Size = UDim2.fromOffset(59, 44)
			addOne.Position = UDim2.new(0, 71, 1, -50)
		end

		-- Both pot actions fit on one row.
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
				manual(bar, "FillPot", nil)
			end },
			{ text = if batches > 1 and complete then ("Mix batter ×%d"):format(batches) else "Mix batter", enabled = not potBusy and complete, go = function()
				manual(bar, "MixPot", batches)
			end },
		}
		for i, step in steps do
			local b = Widgets.button(bar, ("%d. %s"):format(i, step.text), step.enabled, step.go)
			b.Name = prefix .. (if i == 1 then "Fill" else "Mix" .. batches)
			b.LayoutOrder = i
			b.Size = UDim2.fromOffset(136, 44)
		end

		-- One line saying what happens next.
		local nextStep
		if potBusy and not ready then
			nextStep = "The spoon is stirring. Walk to the oven when the batter is ready."
		elseif ready and not freeOven then
			nextStep = "Walk to the oven and collect a bake to make room."
		elseif ready then
			nextStep = "Batter ready! Walk to the oven to bake."
		elseif complete then
			nextStep = if size > 1
				then ("Everything's in! Mix batter mixes %d batch%s (extra batches come straight from your pantry)."):format(batches, if batches == 1 then "" else "es")
				else "Everything's in! Press Mix batter."
		elseif #missingText > 0 then
			nextStep = ("Missing %s. Check the basket at the top."):format(table.concat(missingText, ", "))
		else
			nextStep = "Press Add all to put in one batch, or Add 1 at a time."
		end
		note(order, nextStep)
		order += 1
	end
	expandRow(order, "PotSize", ("More mixing space: your pot holds %d batch%s"):format(Upgrades.potBatches(data.upgrades), if Upgrades.potBatches(data.upgrades) == 1 then "" else "es"))
	note(order + 1, Upgrades.oddsText(data.upgrades))
end

end -- Pot-only helpers

-- Arriving during the first mix opens the oven before its quick action
-- is ready. Keep the same focus target from the countdown to collection.
local manualOven = false
local ovenLead: string? = nil
local function firstOvenLesson(data: any): boolean
	local first = not ticket and data.tutorialDone == false and data.stats.baked == 0 and data.stats.sold == 0
	if not first and not (ticket and (ticket.wrenMix or ticket.guidedMix)) then return false end
	local id = if ticket and ticket.guidedMix then ticket.recipeId else Recipes.StarterId
	if next(data.goods) or next(data.enchanted) or next(data.showcase)
		or Upgrades.ovenCount(data.upgrades) ~= 1 then return false end
	local pot, oven = data.pot, data.ovens["1"]
	if pot.added and next(pot.added) then return false end
	if oven then
		return oven.recipeId == id and not pot.recipeId and not pot.choice
	end
	return not next(data.ovens) and pot.recipeId == id and (pot.batches or 1) == 1
end

local function firstOvenCard(data: any)
	local oven = data.ovens["1"]
	local tart = ticket and ticket.guidedMix and ticket.recipeId == "StrawberryTart"
	local recipe = if tart then Recipes.ById.StrawberryTart else Recipes.ById[Recipes.StarterId]
	local deadline = if oven then oven.readyAt else (data.pot.readyAt or 0)
	local waiting = serverNow() < deadline
	local row: Frame
	local function current(): boolean
		return currentPanel == "Oven" and row.Parent == content and state.data == data and KitchenCard.canTake()
	end
	if oven and waiting then
		row = decorateRow(1, "1", deadline, if tart then "Add berries" else "Brush the bread", recipe, true)
		note(2, if tart then "It bakes on its own. Add berries for fun!" else "It bakes on its own. Brush for fun!")
	else
		local hint = if waiting then "" elseif not oven then "Ready to bake!" elseif tart then "Your tart is ready!" else "Your loaf is ready!"
		local card, sub = Widgets.row(content, 1, if oven then recipe.icon else "", recipe.name, hint, nil, false, nil, Palette.Gilt, 64, "Oven")
		row = card
		if oven then
			treatPicture(row, recipe.id)
		else
			KitchenCard.ovenBowl(row, recipe.glow, waiting, true)
		end
		if waiting then
			row.Name = "OvenSlot1"
			row.Selectable = true
			kitchenTimer(row, sub, deadline, Constants.MixSeconds, "Mixing")
			note(2, "Wait here for Bake.")
		else
			local actions = row:FindFirstChild("Actions") :: Frame
			actions.Size = UDim2.fromOffset(0, 48)
			local action = Widgets.button(actions, if oven then "Collect" else "Bake", true, function()
				if not current() then return end
				pausePurchases()
				request(if oven then "Collect" else "StartBake", 1, { ["1"] = oven or data.pot })
			end)
			action.Name = "OvenSlot1"
			action.BackgroundColor3 = Palette.Maroon
			action.Size = UDim2.fromOffset(104, 48)
			KitchenCard.bind(action, nil, row)
		end
	end
	local more = Widgets.button(content, "All controls", true, function()
		if not current() then return end
		manualOven = true
		if ticket and ticket.guidedMix then ticket = nil elseif ticket then ticket.wrenMix = nil end
		pausePurchases()
		BakeryUI.open("Oven")
	end)
	more.Name = "ManualOven"
	more.LayoutOrder = 3
	more.BackgroundColor3 = Palette.Parchment
	more.TextColor3 = Palette.Walnut
	more.Size = UDim2.new(1, -8, 0, 44)
end

function renderers.Oven()
	if not manualOven and firstLoafDirections("Oven", function() manualOven = true end) then
		ovenLead = "LessonRoute"
		return
	end
	if not manualOven and firstOvenLesson(state.data) then
		ovenLead = "OvenSlot1"
		firstOvenCard(state.data)
		return
	end
	local data = state.data
	local ovenCount = Upgrades.ovenCount(data.upgrades)
	local order = 0
	local now = serverNow()
	local finish, _, lead, ready, _, guest = ovenQueue(data, now)
	local free = firstFreeOven()
	local pourFirst = batterFirst(data.pot, free, finish, ready)
	local guestLead = kitchenNext(false)
	local back = guest and ready == 0 and not data.pot.recipeId and not data.pot.choice
		and not wishSuggestion(data, false) and Prompts.potOrder(data)
	if guest and not watchKey then
		-- The replacement prompt can arrive after the pour snapshot.
		watchKey = function()
			if Prompts.liveCounter() ~= guest then return "left" end
			return if Prompts.potOrder(data) == guest then "pot" else "oven"
		end
	end
	ovenLead = if guestLead then guestLead elseif pourFirst then "KitchenPot"
		elseif lead ~= "" then "OvenSlot" .. lead else nil
	if data.pot.recipeId then potRow(if pourFirst then -3 else 0, free) end

	local finished = {}
	local icons: {string} = {}
	for slot = 1, ovenCount do
		order += 1
		local oven = data.ovens[tostring(slot)]
		local recipe = oven and Recipes.ById[oven.recipeId]
		local name = if slot == 1 then "Clay Oven" else ("Clay Oven %d"):format(slot)
		if oven and recipe then
			local remaining = oven.readyAt - now
			local match = guest and guest.id == recipe.id
			local star = if match then "★ " else ""
			if remaining <= 0 then
				finished[tostring(slot)] = oven
				table.insert(icons, recipe.icon)
				-- Only the first ready batch gets a 3D plate, even with six ovens.
				local first = tostring(slot) == lead
				local forGuest = if match and first then guest else nil
				local title = if forGuest then "★ For " .. forGuest.name elseif first then "Ready!" else name
				local row: Frame
				local hint = if first then ("%s • Oven %d"):format(recipe.name, slot) else recipe.name .. " is ready!"
				row = Widgets.row(content, order, recipe.icon, title, hint, "Collect", true, function()
					if currentPanel ~= "Oven" or state.data ~= data or row.Parent ~= content
						or not KitchenCard.canTake() then return end
					pausePurchases()
					request("Collect", slot, { [tostring(slot)] = oven })
				end, recipe.glow, if first then 56 else nil)
				if first then
					row.LayoutOrder = -2
					treatPicture(row, recipe.id)
				end
				local collect = row:FindFirstChildWhichIsA("TextButton", true)
				if collect then
					collect.Name = "OvenSlot" .. tostring(slot)
					KitchenCard.sizeAction(row, collect)
					KitchenCard.bind(collect, nil, row)
				end
			elseif decorations[recipe.id] then
				local treat = decorations[recipe.id].name
				local row = decorateRow(order, tostring(slot), oven.readyAt, ("%s%s • Oven %d"):format(star, treat, slot), recipe)
				if tostring(slot) == lead then row.LayoutOrder = -2 end
			elseif tostring(slot) == lead then
				local row, sub = Widgets.row(content, order, recipe.icon, star .. recipe.name, "", nil, false, nil, recipe.glow, 80)
				row.LayoutOrder = -2 -- visible on small screens even when the first slots are empty
				row.Name = "OvenSlot" .. lead
				row.Selectable = true
				treatPicture(row, recipe.id)
				kitchenTimer(row, sub, oven.readyAt, Upgrades.bakeSeconds(recipe.bakeSeconds, data.upgrades, oven.duration), star .. name)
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

	-- One icon per finished slot, including repeats. Keep the guest's
	-- individual plate first and avoid additional 3D previews.
	if #icons > 1 then
		order += 1
		local row: Frame
		local pictures: TextLabel
		row, pictures = Widgets.row(content, order, "🧺", ("%d ready to collect"):format(#icons),
			table.concat(icons, " "), ("Collect all (%d)"):format(#icons), true, function()
				if currentPanel ~= "Oven" or state.data ~= data or row.Parent ~= content
					or not KitchenCard.canTake() then return end
				pausePurchases()
				request("CollectAll", nil, finished)
			end)
		pictures.TextSize = 20
		row.LayoutOrder = -1
		local collect = row:FindFirstChildWhichIsA("TextButton", true)
		if collect then
			collect.Name = "OvenSlotAll"
			KitchenCard.sizeAction(row, collect)
			KitchenCard.bind(collect, nil, row)
		end
	end

	if back then
		local row: Frame
		row = Widgets.row(content, -3, back.icon, "★ " .. Recipes.ById[back.id].name, "For " .. back.name, "Find pot", true, function()
			if row.Parent ~= content or currentPanel ~= "Oven" or state.data ~= data or os.clock() < nextPurchase then return end
			local prompt = back.root:FindFirstChild("ProximityPrompt")
			if prompt and prompt:IsA("ProximityPrompt") then BakeryUI.orderGuide("Pot", prompt, back) end
		end, Palette.Lantern)
		local find = row:FindFirstChildWhichIsA("TextButton", true)
		if find then
			find.Name = "Fresh_GuestPot"
			find.Size = UDim2.fromOffset(104, 46)
			ovenLead = find.Name
		end
	elseif not data.pot.recipeId then
		order += 1
		Widgets.row(content, order, "🥣", "Mix some batter", InputHints.format("Walk over to your mixing pot and {e}"), nil, false, nil)
	end
	order += 1
	expandRow(order, "Ovens", ("More oven space: you have %d clay oven%s"):format(ovenCount, if ovenCount == 1 then "" else "s"))
	order += 1
	note(order, Upgrades.oddsText(data.upgrades))
end

-- Drafts are local to the Sell panel. Re-rendering after a visitor pays
-- preserves the draft. Leaving the panel discards any unapplied design.
local patternDraft: string? = nil
local editingBread = false
local function showPatternEditor(style: string?, bread: boolean?)
	editingBread = bread == true
	patternDraft = style
	content.CanvasPosition = Vector2.zero
	pausePurchases()
	BakeryUI.open("Display")
end

local function patternEditor()
	local card = Instance.new("Frame")
	local bread = editingBread
	local appliedStyle = if bread then state.data.breadStyle else state.data.tartStyle
	card.Name = if bread then "BreadEditor" else "TartEditor"
	card.Size = UDim2.new(1, -8, 0, 246)
	card.BackgroundColor3 = Palette.Butter
	Widgets.corner(card, 14)
	Widgets.stroke(card, Palette.Lantern, 2)
	card.Parent = content
	local caption = Widgets.label(card, "", 18, {
		Font = Widgets.HeadingFont,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 32),
	})
	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.new(1, -12, 0, 148)
	view.Position = UDim2.fromOffset(6, 32)
	view.BackgroundColor3 = Palette.Gingham
	view.Ambient = Color3.fromRGB(176, 158, 149)
	view.LightColor = Color3.fromRGB(255, 245, 222)
	view.LightDirection = Vector3.new(0.4, -1, -0.4)
	Widgets.corner(view, 10)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 4.9, 1.7), Vector3.new(0, 0.48, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = card

	local function control(column: number, label: string, callback: () -> ()): TextButton
		local button = Widgets.button(card, label, true, callback)
		button.BackgroundColor3 = Palette.Maroon
		button.LayoutOrder = column
		return button
	end
	local sample: Model? = nil
	local use = control(1, "Use", function()
		local style = patternDraft
		if card.Parent == content and sample and style and style ~= appliedStyle then
			pausePurchases()
			request(if bread then "SetBreadStyle" else "SetTartStyle", style)
		end
	end)
	use.Name = "ApplyPattern"
	local function paint(style: string)
		if sample then sample:Destroy() end
		sample = nil
		local folder = ReplicatedStorage:FindFirstChild(if bread then "BreadPreviews" else "TartPreviews")
		local source = folder and folder:FindFirstChild(style)
		if source and source:IsA("Model") then
			local model = source:Clone()
			model.Parent = view
			sample = model
		end
		caption.Text = if sample then (if bread then "Bread • " else "Case tarts • ") .. style else "Loading • Try Next"
		local applied = appliedStyle == style
		use.Text = if applied then "In use ✓" else "Use"
		use.BackgroundColor3 = if applied then Palette.Leaf else Palette.Maroon
	end
	local nextButton = control(0, "Next", function()
		if card.Parent ~= content then return end
		local options = if bread then Recipes.BreadStyles else Recipes.TartStyles
		local current = table.find(options, patternDraft or "") or 0
		local style = options[current % #options + 1]
		patternDraft = style
		paint(style)
	end)
	nextButton.Name = "NextPattern"
	local back = control(2, "Back", function()
		if card.Parent == content then showPatternEditor(nil) end
	end)
	-- On a short landscape phone keep the controls beside the preview.
	local function fit()
		local wide = content.AbsoluteSize.X >= 360 and content.AbsoluteSize.Y < 270
		card.Size = UDim2.new(1, -8, 0, if wide then 158 else 246)
		caption.Size = UDim2.new(1, if wide then -130 else 0, 0, 32)
		view.Size = if wide then UDim2.new(1, -142, 0, 120) else UDim2.new(1, -12, 0, 148)
		for i, button in {nextButton, use, back} do
			if wide then
				button.Size = UDim2.fromOffset(122, 46)
				button.Position = UDim2.new(1, -128, 0, 5 + (i - 1) * 51)
			else
				button.Size = UDim2.new(1/3, -8, 0, 50)
				button.Position = UDim2.new((i - 1)/3, 4, 0, 188)
			end
		end
	end
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	paint(patternDraft or appliedStyle)
end

-- The stamp card is derived from lifetime sales, so old saves get credit too.
local STAMP_GOAL = Recipes.PicnicGoal
local function stampCard(sold: number): (string, string)
	local count = math.clamp(sold, 0, STAMP_GOAL)
	local stars = string.rep("★ ", count) .. string.rep("☆ ", STAMP_GOAL - count)
	local title = if count == STAMP_GOAL then "Pawprint Cookie unlocked!"
		else ("Sell %d treats for Pawprint Cookie • %d/%d"):format(STAMP_GOAL, count, STAMP_GOAL)
	return title, stars
end

local saleDraft: string? = nil
-- Scope shop-only functions to leave room for Luau's local register limit.
do
-- Sell extras is always a separate button. A sale that may take special
-- treats gets a picture list with Back first for controller users.
local function openBill(quote: string?)
	pausePurchases()
	saleDraft = quote
	content.CanvasPosition = Vector2.zero
	BakeryUI.open("Display")
end

local function bill(data: any, sale: Upgrades.Sale, night: boolean)
	local changed = saleDraft ~= sale.quote or sale.count == 0
	local title = if changed then "Your shop changed" elseif night then "Shop closed" else "Sell everything?"
	local hint = if changed then "Go back to check your treats." elseif night then "Come back in the morning."
		else ("For wishes • %d    Enchanted • %d"):format(sale.forWishes, sale.magic)
	local back: Frame
	back = Widgets.row(content, 0, "🧾", title, hint, "Back", true, function()
		if back.Parent == content and currentPanel == "Display" then openBill(nil) end
	end, Palette.Lantern)
	if changed or night then return end
	for index, line in sale.lines do
		local recipe = Recipes.ById[line.id]
		local name = if line.enchanted then "Enchanted " .. recipe.name else recipe.name
		local item = Widgets.row(content, index, recipe.icon, ("%d × %s"):format(line.amount, name),
			("+%d %s"):format(line.value, CURRENCY), nil, false, nil, if line.enchanted then Palette.Gilt else nil, 56)
		treatPicture(item, line.id, line.enchanted)
	end
	local confirm: Frame
	confirm = Widgets.row(content, #sale.lines+1, CURRENCY, ("Get %d Glimmer"):format(sale.total),
		("Sell all %d in your bag?"):format(sale.count), "Sell all", true, function()
			if os.clock() < nextPurchase or confirm.Parent ~= content or currentPanel ~= "Display"
				or state.data ~= data or saleDraft ~= sale.quote or Workspace:GetAttribute("IsNight") then return end
			openBill(nil)
			request("SellAll", sale.quote)
		end, Palette.RoseDeep)
end

local function register(data: any, night: boolean, all: Upgrades.Sale)
	if all.count == 0 then return end
	local extras = Upgrades.shopSale(data, Recipes.List, true)
	local ready = not night and extras.count > 0
	local title = if night then "Opens at sunrise" elseif extras.count == 0 then "No extras yet"
		else ("%d extra%s • +%d %s"):format(extras.count, if extras.count == 1 then "" else "s", extras.total, CURRENCY)
	local hint = ("Keep %d for wishes and %d enchanted."):format(extras.forWishes, extras.magic)
	local row: Frame
	row = Widgets.row(content, 981, "", title, hint, "Sell extras", ready, function()
		if not ready or os.clock() < nextPurchase or row.Parent ~= content or currentPanel ~= "Display"
			or state.data ~= data or Workspace:GetAttribute("IsNight") then return end
		pausePurchases()
		request("SellExtras", extras.quote)
	end, Palette.SageDark, 60)
	Widgets.register(row, false)
	local review: Frame
	review = Widgets.row(content, 1000, "🧾", "Sell everything",
		("%d %s • Includes wish treats and enchanted treats."):format(all.total, CURRENCY),
		"Check all", not night, function()
			if night or os.clock() < nextPurchase or review.Parent ~= content or currentPanel ~= "Display"
				or state.data ~= data or Workspace:GetAttribute("IsNight") then return end
			openBill(all.quote)
		end)
end

-- A first gold loaf opens Sell even when the baker uses the top case
-- prompt. Show the actual plate before introducing stamps or checkout.
local function firstCaseCard(data: any, all: Upgrades.Sale, spot: string, key: string, place: (string, boolean) -> ()): boolean
	if displayView.manual or data.tutorialDone ~= false or data.stats.sold ~= 0 or data.stats.baked ~= 1
		or next(data.showcase) or all.count ~= 1 or all.lines[1].id ~= Recipes.StarterId then return false end
	local bread = Recipes.StarterId
	local gold = all.lines[1].enchanted
	local recipe = Recipes.ById[bread]
	-- A visit already underway can finish after sunset. Use the same
	-- server signal as the case guide, even if Pip has streamed out.
	local function pipStatus(): string
		if Players.LocalPlayer:GetAttribute("PipVisit") then return "visiting" end
		return if Workspace:GetAttribute("IsNight") then "asleep" else "day"
	end
	watchKey = pipStatus
	local status = pipStatus()
	local hint = if status == "asleep" then "Pip visits at sunrise."
		elseif status == "visiting" then "Pip is visiting!" else "Pip pays at pickup."
	local row = Widgets.row(content, 1, recipe.icon, if gold then "Gold loaf" else "Your loaf",
		hint .. (if spot == "" then "" else "\n" .. spot), nil, false, nil, if gold then Palette.Starlight else Palette.Gilt, 56, "Display")
	treatPicture(row, bread, gold)
	local _, eyes = Widgets.pipBadge(row, UDim2.fromOffset(16, 56))
	Widgets.pipSleeping(eyes, status == "asleep")
	local function current(): boolean
		return currentPanel == "Display" and row.Parent == content and state.data == data
			and not displayView.manual and os.clock() >= nextPurchase
	end
	local actions = row:FindFirstChild("Actions") :: Frame
	actions.Size = UDim2.fromOffset(0, 48)
	local show = Widgets.button(actions, "Show 1", true, function()
		if not current() then return end
		pausePurchases()
		-- The confirmed stock snapshot closes the window and reveals Pip.
		place(bread, gold)
	end)
	-- Restore controller focus only if the same kind of loaf is still here.
	show.Name = (if gold then "Fresh_FirstGold" else "Fresh_FirstLoaf") .. "_" .. key
	show.Size = UDim2.fromOffset(104, 48)
	show.BackgroundColor3 = Palette.Maroon
	local more = Widgets.button(content, "All controls", true, function()
		if not current() then return end
		displayView.manual = true
		content.CanvasPosition = Vector2.zero
		pausePurchases()
		BakeryUI.open("Display")
	end)
	more.Name = "ManualDisplay"
	more.LayoutOrder = 3
	more.Size = UDim2.new(1, -8, 0, 44)
	more.BackgroundColor3 = Palette.Parchment
	more.TextColor3 = Palette.Walnut
	return true
end

function renderers.Display()
	local data = state.data
	if patternDraft then
		patternEditor()
		return
	end
	watchKey = function() return if Workspace:GetAttribute("IsNight") then "night" else "day" end
	local night = Workspace:GetAttribute("IsNight") == true
	local all = Upgrades.shopSale(data, Recipes.List, false)
	if saleDraft then
		bill(data, all, night)
		return
	end
	local cases = Upgrades.showcaseCount(data.upgrades)
	local pinned = displayView.caseIndex
	local pick = displayView.pick
	local freeCase, key = Upgrades.firstCaseSpace(data.upgrades, data.showcase, pinned)
	local spot = ""
	if freeCase and key and cases > 1 then
		spot = ("+ Case %d • Spot %s"):format(freeCase, key:match(":(%d+)$") or "")
	end
	local function place(id: string, gold: boolean)
		if not key or displayView.pending then return end
		local offer = {enchanted = gold, caseIndex = pinned, key = key}
		displayView.placed, displayView.leftShelf = nil, nil
		if pick and not pick.gone and pick.id == id and pick.gold == gold then
			displayView.pending = offer
			BakeryUI.refreshPlate()
		end
		request("DisplayOne", id, offer)
	end
	if key and firstCaseCard(data, all, spot, key, place) then return end
	-- Keep the same plate above the stamps. A snapshot alone cannot tell
	-- whether the player or a helper filled a spot.
	local placed = displayView.placed
	local item = placed or (displayView.pending and pick)
	if item then
		local recipe = Recipes.ById[item.id]
		local title = "Placing…"
		local detail = (if item.gold then ENCHANTED .. " " else "") .. recipe.name
		if placed then
			local case, slot = placed.key:match("^(%d+):(%d+)$")
			title = ("✓ Case %s • Spot %s"):format(case, slot)
			detail ..= if night then "\nVisitors come after sunrise." else "\nVisitors pay at pickup."
		end
		local row = Widgets.row(content, -3, recipe.icon, title, detail, nil, false, nil,
			if item.gold then Palette.Starlight else Palette.Gilt, 64)
		treatPicture(row, item.id, item.gold)
	end
	local order = 0
	local title, stars = stampCard(data.stats.sold)
	local earned = data.recipes[Recipes.PicnicId] == true
	local card, stamps = Widgets.row(content, 0, "🐾", title, stars, if earned then "To pot" else nil, earned, function()
		if not earned or os.clock() < nextPurchase then return end
		travelForRecipe("Pot", Recipes.PicnicId)
	end, Palette.Lantern)
	treatPicture(card)
	stamps.Font = Enum.Font.SourceSans
	stamps.TextSize = 20
	local canFill = next(data.goods) ~= nil
	local full = if pinned and cases > 1 then ("Case %d full"):format(pinned) else "Cases full"
	local shelves: TextLabel? = nil
	if not freeCase and all.count > 0 then
		local canWalk = pinned ~= nil and Upgrades.firstCaseSpace(data.upgrades, data.showcase) ~= nil
		local route: Frame
		route = Widgets.row(content, -2, if canWalk then "+" else "🍰", if canWalk then full else "Cases full",
			if canWalk then "Follow the cake to a free spot." else "Visitors make room by day. You can take treats back too.",
			if canWalk then "Find case" else "View shelves", true, function()
				if currentPanel ~= "Display" or route.Parent ~= content or state.data ~= data
					or os.clock() < nextPurchase then return end
				pausePurchases()
				if canWalk then
					local openCases: {[number]: boolean} = {}
					for index = 1, cases do
						if Upgrades.firstCaseSpace(data.upgrades, data.showcase, index) then openCases[index] = true end
					end
					if BakeryUI.findOpenCase(openCases, pick ~= nil) and pick then
						pick.untilTime = os.clock() + 90
						displayView.pick = pick
					end
				elseif shelves then
					-- Scroll without selecting a withdrawal or a paid upgrade.
					local title = shelves
					local offset = title.AbsolutePosition.Y - content.AbsolutePosition.Y
					content.CanvasPosition = Vector2.new(0, math.max(0, content.CanvasPosition.Y + offset))
					if InputHints.kind() == "Gamepad" then
						title.Selectable = true
						GuiService.SelectedObject = title
					end
				end
			end, Palette.SageDark)
		local buttons = route:FindFirstChild("Actions")
		local lead = buttons and buttons:FindFirstChildWhichIsA("TextButton")
		if lead then
			lead.Name = "CaseHelp"
			lead.Size = UDim2.fromOffset(112, 44)
		end
	elseif freeCase and not canFill and next(data.enchanted) then
		note(1, "💫 Gold treats! Pick Show 1 to put one in a case.")
	end
	local wanted: { [string]: boolean } = {}
	for _, wish in data.wishes do
		wanted[wish.recipeId] = true
	end
	for recipeIndex, recipe in Recipes.List do
		for _, enchanted in { false, true } do
			local pile = if enchanted then data.enchanted else data.goods
			local amount = pile[recipe.id]
			if amount and amount > 0 then
				-- Keep the same gamepad target even when a different pile disappears.
				order = recipeIndex * 2 + (if enchanted then 1 else 0)
				local price = Upgrades.sellPrice(recipe.sellPrice, data.upgrades, enchanted)
				local name = if enchanted then ("%s Enchanted %s"):format(ENCHANTED, recipe.name) else recipe.name
				local details = ("%d %s each with Sell"):format(price, CURRENCY)
				if spot ~= "" then details = spot .. "\n" .. details end
				if wanted[recipe.id] then details ..= "  •  💌 Needed for a wish" end
				local featured = freeCase and pick and not displayView.pending and not pick.gone and pick.id == recipe.id
					and pick.gold == enchanted and not wanted[recipe.id]
				if featured then details = if spot == "" then "From your tray" else "From your tray\n" .. spot end
				local choice: Frame
				choice = Widgets.row(content, if featured then -3 else order, recipe.icon, ("%s  x%d"):format(name, amount), details,
					if displayView.pending then "Wait" elseif freeCase then "Show 1" else full, freeCase ~= nil and not displayView.pending, function()
						if displayView.pending or not freeCase or currentPanel ~= "Display" or choice.Parent ~= content
							or state.data ~= data or os.clock() < nextPurchase then return end
						pausePurchases()
						place(recipe.id, enchanted)
					end, if enchanted then recipe.glow elseif featured then Palette.Gilt else nil, if featured then 64 else nil)
				local buttons = choice:FindFirstChild("Actions")
				local show = buttons and buttons:FindFirstChildWhichIsA("TextButton")
				if show then
					show.Name = "ShowTreat"
					show:SetAttribute("CaseQuote", key)
					if featured and buttons and buttons:IsA("Frame") then
						treatPicture(choice, recipe.id, enchanted)
						-- The plate is a safe first stop. Only a deliberate move
						-- to Show 1 can place the pictured variant in this slot.
						choice.Name, choice.Selectable = "Fresh_Plate", true
						choice.NextSelectionRight, choice.NextSelectionDown = show, show
						show.Name = "Fresh_Show_" .. tostring(order) .. "_" .. tostring(key)
						show.Size = UDim2.fromOffset(104, 46)
						buttons.Size = UDim2.fromOffset(0, 46)
					end
				end
			end
		end
	end
	if order == 0 then
		local hint = "Bake a treat to fill your case."
		if next(data.showcase) then
			hint = "Your case is stocked! Visitors come by day."
		end
		note(1, hint)
	else
		note(980, if freeCase then "Show 1 puts one treat in a case for visitors." else full .. ". Use Take back below to make room.")
	end
	-- Put the free pattern activity in reach while the first case waits for morning.
	local loaf: Frame
	loaf = Widgets.row(content, 990, "🍞", "Country Bread", (data.breadStyle or "Classic") .. " • Free patterns", "Decorate", true, function()
		if currentPanel ~= "Display" or loaf.Parent ~= content or state.data ~= data or os.clock() < nextPurchase then return end
		showPatternEditor(data.breadStyle or Recipes.BreadStyles[1], true)
	end, Palette.GoldenCrust)
	if night and data.stats.sold == 0 and next(data.showcase) then loaf.LayoutOrder = -1 end
	treatPicture(loaf, Recipes.StarterId)
	if data.recipes.StrawberryTart then
		local tart = Widgets.row(content, 991, "🍓", "Display tarts", data.tartStyle .. " • Free patterns", "Decorate", true, function()
			showPatternEditor(data.tartStyle)
		end, Palette.Rose)
		treatPicture(tart, "StrawberryTart")
	end
	register(data, night, all)

	-- Visitors pay when they pick up a treat.
	local slots = Upgrades.showcaseSlots(data.upgrades)
	order = 1001
	shelves = heading(order, "Glass showcases")
	shelves.Name = "ShelfTitle"
	order += 1
	note(order, "+ marks the next spot. Fill uses regular treats. Take back puts all treats in your bag.")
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
				-- Match the small green plus on the first open linen mat.
				table.insert(icons, if filled == slot - 1 then "+" else "·")
			end
		end
		local quote = Upgrades.caseQuote(data, index)
		local plan = Upgrades.fillPlan(data, Recipes.List, index, nil, nil)
		local offer = Upgrades.fillQuote(quote, plan)
		local details = "Now  " .. table.concat(icons, " ")
		if #plan > 0 then
			local additions = {}
			for _, move in plan do table.insert(additions, Recipes.ById[move.id].icon) end
			details ..= "\nAdd  " .. table.concat(additions, " ")
		end
		order += 1
		local row: Frame
		row = Widgets.row(
			content,
			order,
			"🍰",
			("Case %d  ·  %d/%d"):format(index, filled, slots),
			details,
			if #plan > 0 then ("Fill %d"):format(#plan) elseif filled == slots then "Full" else "Fill",
			#plan > 0,
			function()
				if #plan == 0 or row.Parent ~= content or currentPanel ~= "Display"
					or state.data ~= data or os.clock() < nextPurchase then return end
				pausePurchases()
				request("StockCase", index, offer)
			end,
			Palette.Starlight
		)
		-- Both controls share a single line below the pictures on phones.
		local buttons = row:FindFirstChild("Actions") :: Frame
		buttons.Size = UDim2.fromOffset(0, 44)
		local fill = buttons:FindFirstChildWhichIsA("TextButton")
		if fill then
			fill.Size = UDim2.fromOffset(64, 44)
			fill.Name = "FillCase"
			fill:SetAttribute("CaseQuote", offer)
		end
		local label = if filled > 0 then ("Take back %d"):format(filled) else "Empty"
		local take = Widgets.rowButton(row, label, filled > 0, function()
			if filled == 0 or currentPanel ~= "Display" or row.Parent ~= content
				or state.data ~= data or os.clock() < nextPurchase then return end
			pausePurchases()
			request("ClearCase", index, quote)
		end)
		take.Size = UDim2.fromOffset(104, 44)
		take.Name = "TakeCase"
		take:SetAttribute("CaseQuote", quote)
	end
	order += 1
	expandRow(order, "Showcases", ("More glass cases around the shop: you have %d"):format(cases))
	order += 1
	expandRow(order, "ShowcaseShelves", ("More room in every case: %d treats each"):format(slots))
end

end -- shop-only functions

-- A second tap should never send the next letter after the list shifts.
local function respondToLetter(action: string, index: number, key: number, parcel: Upgrades.Parcel?)
	if os.clock() < nextPurchase then return end
	pausePurchases()
	if parcel then
		request(action, index, {key = key, quote = Upgrades.parcelQuote(parcel)})
	else
		request(action, index, key)
	end
end

-- The reader follows a particular letter through snapshots. Packing is
-- optional play, never a reservation or a request to spend a treat.
local reading: number? = nil
local packed = 0
local boxQuote: string? = nil
local passCheck: {key: number, ready: boolean}? = nil
local goldCheck: {key: number, quote: string, fromList: boolean}? = nil
local function showLetter(key: number?)
	reading, packed, passCheck, goldCheck, boxQuote = key, 0, nil, nil, nil
	content.CanvasPosition = Vector2.zero
	pausePurchases()
	BakeryUI.open("Wishes")
end

-- The list never spends Glimmer. Only an open picture page can teach
-- a recipe, and only the server can mark that page as learned.
local bookPage: string? = nil
local bookAction: string? = nil
local bookScroll = Vector2.zero

local function turnBook(id: string?)
	local previous = bookPage
	if id then bookScroll = if currentPanel == "Recipes" then content.CanvasPosition else Vector2.zero end
	bookPage, bookAction = id, nil
	content.CanvasPosition = Vector2.zero
	pausePurchases()
	BakeryUI.open("Recipes")
	if previous and not id then
		content.CanvasPosition = bookScroll
		if InputHints.kind() == "Gamepad" then
			local look = content:FindFirstChild("Book_Look_" .. previous, true)
			if look and look:IsA("TextButton") then GuiService.SelectedObject = look end
		end
	end
end

do
local function nameLetterButton(row: Frame, action: string, key: number, parcel: Upgrades.Parcel?)
	local button = row:FindFirstChildWhichIsA("TextButton", true)
	if button then
		button.Name = "Letter_" .. action .. "_" .. tostring(key)
		if parcel then button.Name ..= "_" .. Upgrades.parcelQuote(parcel) end
		button.Size = UDim2.fromOffset(104, 46)
		local buttons = row:FindFirstChild("Actions") :: Frame
		buttons.Size = UDim2.fromOffset(0, 46)
	end
end

local function giveOrCheck(i: number, key: number, parcel: Upgrades.Parcel)
	if os.clock() < nextPurchase then return end
	if parcel.enchanted == 0 then
		respondToLetter("GrantWish", i, key, parcel)
		return
	end
	goldCheck = {key = key, quote = Upgrades.parcelQuote(parcel), fromList = reading == nil}
	reading = key
	content.CanvasPosition = Vector2.zero
	pausePurchases()
	BakeryUI.open("Wishes")
end

local function letterPage(i: number, key: number, data: any)
	local wish = data.wishes[i]
	local recipe = Recipes.ById[wish.recipeId]
	local customer = Customers.ById[wish.customerId]
	local parcel = Upgrades.wishParcel(data, recipe.id, wish.amount)
	local ready = parcel.packed == wish.amount
	local function current(row: Frame): boolean
		return row.Parent == content and currentPanel == "Wishes" and reading == key
			and state.data == data and state.wishKeys[i] == key
	end
	-- Keep both choices together on Wren's first one-loaf letter. The
	-- full message still appears beneath the two main rows.
	local firstLoaf = data.stats.wishes == 0 and wish.customerId == "Wren"
		and recipe.id == Recipes.StarterId and wish.amount == 1
	local lesson = if firstLoaf then "Compact" else nil
	local function pair(top: Frame, bottom: Frame)
		if not firstLoaf then return end
		local keep = top:FindFirstChildWhichIsA("TextButton", true)
		local action = bottom:FindFirstChildWhichIsA("TextButton", true)
		if keep and action then
			keep.NextSelectionDown = action
			action.NextSelectionUp = keep
		end
	end
	local quote = Upgrades.parcelQuote(parcel)
	local check = goldCheck
	if check then
		if check.key == key and check.quote == quote and ready and parcel.enchanted > 0 then
			local back: Frame
			back = Widgets.row(content, 0, customer.icon, customer.name,
				("Give %d for +%d %s?"):format(wish.amount, wish.reward, CURRENCY), "Keep", true, function()
					if current(back) then showLetter(if check.fromList then nil else key) end
				end, Palette.Lantern, if firstLoaf then 44 else nil, lesson)
			nameLetterButton(back, "Keep", key)
			local function source(count: number, bag: number, kind: string): string
				if bag == 0 then return ("%d %s from case"):format(count, kind) end
				if bag == count then return ("%d %s from bag"):format(count, kind) end
				return ("%d %s from bag + %d from case"):format(bag, kind, count - bag)
			end
			local hint = source(parcel.enchanted, parcel.magic, "gold")
			local plain = wish.amount - parcel.enchanted
			if plain > 0 then hint ..= "\n" .. source(plain, parcel.plain, "plain") end
			local send: Frame
			send = Widgets.row(content, 1, recipe.icon, if firstLoaf then "Gold loaf" else recipe.name, hint, "Give gold", true, function()
				if current(send) and goldCheck == check then
					respondToLetter("GrantWish", i, key, parcel)
				end
			end, Palette.Starlight, if firstLoaf then 44 else 64, lesson)
			nameLetterButton(send, "Gold", key, parcel)
			pair(back, send)
			treatPicture(send, recipe.id, true)
			return
		end
		goldCheck, packed = nil, 0
		pausePurchases()
	end
	if passCheck then
		if firstLoaf and passCheck.key == key and passCheck.ready == ready then
			local back: Frame
			back = Widgets.row(content, 0, customer.icon, customer.name, "Keep this letter?", "Keep", true, function()
				if current(back) then showLetter(key) end
			end, Palette.Lantern, 44, lesson)
			nameLetterButton(back, "Keep", key)
			local replace: Frame
			replace = Widgets.row(content, 1, recipe.icon, "New letter?", "Keep your treats.",
				"Pass now", true, function()
					if current(replace) and passCheck and passCheck.key == key and os.clock() >= nextPurchase then
						passCheck = nil
						respondToLetter("DeclineWish", i, key)
					end
				end, nil, 44, lesson)
			nameLetterButton(replace, "Replace", key)
			pair(back, replace)
			treatPicture(replace, recipe.id, parcel.enchanted > 0)
			return
		end
		passCheck = nil
		pausePurchases()
	end
	local message = ('"I need %d %s %s."'):format(wish.amount, recipe.name, wish.reason)
	local keep: Frame
	keep = Widgets.row(content, 0, customer.icon, customer.name,
		if firstLoaf then ("1 loaf • +%d %s"):format(wish.reward, CURRENCY) else message, "Keep", true, function()
			if current(keep) and (not firstLoaf or os.clock() >= nextPurchase) then showLetter(nil) end
		end, Palette.Lantern, if firstLoaf then 44 else nil, lesson)
	nameLetterButton(keep, "Keep", key)

	local hint = ("%d/%d • +%d %s"):format(parcel.packed, wish.amount, wish.reward, CURRENCY)
	if #parcel.slots > 0 then hint ..= (" • %d from case"):format(#parcel.slots) end
	if ready and parcel.enchanted > 0 then hint ..= (" • Uses %d enchanted %s"):format(parcel.enchanted, ENCHANTED) end
	local title = recipe.name
	if firstLoaf then
		title = if parcel.enchanted > 0 then "Gold loaf" else "Your loaf"
		hint = if not ready then "Bake one!" elseif #parcel.slots > 0 then "From case" else "From bag"
	end
	local gift: Frame
	gift = Widgets.row(content, 1, recipe.icon, title, hint,
		if not ready then "To pot" elseif parcel.enchanted > 0 then "Check gold" else ("Give %d"):format(wish.amount), true, function()
			if not current(gift) or os.clock() < nextPurchase then return end
			if ready then
				giveOrCheck(i, key, parcel)
			else
				travelForRecipe("Pot", recipe.id, key)
			end
		end, recipe.glow, if firstLoaf then 44 else 64, lesson)
	nameLetterButton(gift, if ready then "Give" else "Bake", key, if ready then parcel else nil)
	if firstLoaf then
		pair(keep, gift)
		keep.LayoutOrder, gift.LayoutOrder = -1, 0
		note(1, message)
	end
	local model = treatPicture(gift, recipe.id, parcel.enchanted > 0)
	if not ready then packed = 0 end
	local canPack = ready and model ~= nil and wish.amount >= 1 and wish.amount <= 3
	-- A visitor can take the last treat while a finger is over Pack.
	-- Give the Pass button time to settle if the box disappears.
	local nextBox = if canPack then "box/" .. quote elseif ready then "text/" .. quote else nil
	if nextBox ~= boxQuote then
		boxQuote, packed = nextBox, 0
		pausePurchases()
	end
	if canPack and model then
		Widgets.packingBox(content, model, wish.amount, parcel.enchanted, packed, key, function(count)
			if not current(gift) then return false end
			packed = count
			pausePurchases()
			return true
		end)
	end

	local pass: Frame
	pass = Widgets.row(content, 3, "💌", "Get a new letter?", "Pass this wish. Keep your treats.",
		"Pass", true, function()
			if not current(pass) or os.clock() < nextPurchase then return end
			if firstLoaf then
				passCheck = {key = key, ready = ready}
				content.CanvasPosition = Vector2.zero
				pausePurchases()
				BakeryUI.open("Wishes")
			else
				respondToLetter("DeclineWish", i, key)
			end
		end)
	nameLetterButton(pass, "Pass", key)
end

function renderers.Wishes()
	local data = state.data
	if reading then
		local index = table.find(state.wishKeys, reading)
		if index then
			letterPage(index, reading, data)
			return
		end
		reading, packed, passCheck, goldCheck, boxQuote = nil, 0, nil, nil, nil
		pausePurchases()
	end
	for _, page in Recipes.List do
		if page.id ~= Recipes.PicnicId and not data.recipes[page.id] and data.stats.wishes >= page.wishesNeeded then
			local short = page.unlockPrice - data.coins
			local hint = if short > 0 then ("Need %d more %s"):format(short, CURRENCY)
				else ("Learn for %d %s"):format(page.unlockPrice, CURRENCY)
			local preview: Frame
			preview = Widgets.row(content, -1, page.icon, page.name, hint, "Look", true, function()
				if currentPanel ~= "Wishes" or state.data ~= data or preview.Parent ~= content
					or os.clock() < nextPurchase then return end
				turnBook(page.id)
			end, Palette.Lantern, 64, "Display")
			treatPicture(preview, page.id)
			local look = preview:FindFirstChildWhichIsA("TextButton", true)
			if look then
				look.Name = "WishPreview"
				look.Size = UDim2.fromOffset(104, 48)
				local actions = preview:FindFirstChild("Actions") :: Frame
				actions.Size = UDim2.fromOffset(0, 48)
			end
			break
		end
	end
	heading(0, "Give treats to earn Glimmer")
	for i, wish in data.wishes do
		local customer = Customers.ById[wish.customerId]
		local recipe = Recipes.ById[wish.recipeId]
		if customer and recipe then
			local parcel = Upgrades.wishParcel(data, recipe.id, wish.amount)
			local have = parcel.packed
			local ready = have == wish.amount
			local details = ("%s %s • %d/%d • +%d %s"):format(recipe.icon, recipe.name, have, wish.amount, wish.reward, CURRENCY)
			if #parcel.slots > 0 then
				details ..= (" • %d from case"):format(#parcel.slots)
			end
			if ready and parcel.enchanted > 0 then
				details ..= (" • Uses %d enchanted %s"):format(parcel.enchanted, ENCHANTED)
			end
			local key = state.wishKeys[i]
			local pinned = markedWish ~= nil and key == markedWish
			local order = if pinned then -4 else i * 2 - 1
			local row: Frame
			row = Widgets.row(
				content, order, customer.icon, customer.name,
				details,
				if not ready then "To pot" elseif parcel.enchanted > 0 then "Check gold" else ("Give %d"):format(wish.amount),
				true, function()
					if row.Parent ~= content or currentPanel ~= "Wishes" or state.wishKeys[i] ~= key
						or state.data ~= data or reading then return end
					if ready then
						giveOrCheck(i, key, parcel)
					elseif os.clock() >= nextPurchase then
						travelForRecipe("Pot", recipe.id, key)
					end
				end,
				if ready then Palette.Lantern else Palette.Lavender
			)
			nameLetterButton(row, if ready then "Send" else "Trip", key, if ready then parcel else nil)
			local read = Widgets.rowButton(row, "Read", true, function()
				if row.Parent == content and currentPanel == "Wishes" and state.data == data
					and state.wishKeys[i] == key and os.clock() >= nextPurchase then showLetter(key) end
			end)
			read.Name = "Letter_Read_" .. tostring(key)
			read.Size = UDim2.fromOffset(60, 46)
			if pinned then Widgets.ticket(row, wish.amount, math.min(have, wish.amount)) end
			note(order + 1, ('"I need %d %s %s."'):format(wish.amount, recipe.icon, wish.reason))
		end
	end
	note(100, "Give uses regular treats first. Treats in your glass cases count too!")
end

end -- wish reader and list

local function bookOffer(data: any, recipe: Recipes.Recipe): (string, string, string, any?)
	if data.recipes[recipe.id] then
		return "Pot", "To pot", "Pick this recipe at the pot.", nil
	elseif recipe.id == Recipes.PicnicId then
		return "Sell", "Sell", ("Free from Pip • %d/%d treats sold"):format(data.stats.sold, STAMP_GOAL), nil
	elseif (data.stats.wishes or 0) < recipe.wishesNeeded then
		return "Wishes", "Wishes", ("💌 %d/%d wishes • %d %s"):format(data.stats.wishes or 0, recipe.wishesNeeded, recipe.unlockPrice, CURRENCY), nil
	end
	local budget = Ingredients.LessonBudget(data, recipe, Upgrades.gardenBedCount(data.upgrades))
	local left = budget.left
	local price = ("Learn %d %s"):format(recipe.unlockPrice, CURRENCY)
	if left < 0 then
		return "Short", price, ("You have %d %s • Need %d more"):format(data.coins, CURRENCY, -left), budget
	end
	local hint = ("You have %d %s • %d left after learning"):format(data.coins, CURRENCY, left)
	local balance = left - budget.seed - budget.pantry
	hint ..= ("\nSeed %d + pantry %d • "):format(budget.seed, budget.pantry)
		.. (if balance < 0 then ("Need %d more"):format(-balance) else ("%d left after mixing"):format(balance))
	return "Learn", price, hint, budget
end

local function bookRow(order: number, recipe: Recipes.Recipe, page: boolean, back: TextButton?)
	local data = state.data
	local id = recipe.id
	local action, label, hint, budget = bookOffer(data, recipe)
	local offer = if action == "Learn" then budget.quote else id
	local row: Frame
	local function current(): boolean
		return row.Parent == content and currentPanel == "Recipes" and state.data == data
			and bookPage == (if page then id else nil)
	end
	local function look()
		if current() and os.clock() >= nextPurchase then turnBook(id) end
	end
	if page then
		-- A sale may change the balance even when Learn stays affordable.
		local identity = action .. "_" .. offer
		if bookAction ~= identity then pausePurchases() end
		bookAction = identity
	elseif action == "Learn" or action == "Short" then
		action, label = "Look", "Look"
		hint = ("Recipe • %d %s"):format(recipe.unlockPrice, CURRENCY)
	elseif action == "Pot" then
		hint = ("%s • Sell for %d %s"):format(ingredientList(recipe.ingredients), Upgrades.sellPrice(recipe.sellPrice, data.upgrades), CURRENCY)
	end
	local title = if not page then recipe.name
		elseif action == "Learn" or action == "Short" then "Recipe only • Ingredients separate"
		elseif action == "Sell" then "Pip’s gift"
		elseif action == "Wishes" then "Help more friends"
		else "Recipe learned"
	local detail = hint
	local icon = if page then "📖" else recipe.icon
	if back and action == "Pot" then
		icon, title, hint = "🥣", "Learned!", "Walk to the pot"
	elseif back and budget then
		title = "Recipe only"
		hint = if budget.left < 0 then ("Need %d more"):format(-budget.left) else ("%d left"):format(budget.left)
	end
	row = Widgets.row(content, order, icon, title, hint,
		label, action ~= "Short", function()
			if not current() or os.clock() < nextPurchase then return end
			if action == "Look" then
				look()
			elseif action == "Pot" then
				travelForRecipe("Pot", id)
			elseif action == "Sell" or action == "Wishes" then
				pausePurchases()
				BakeryUI.open(if action == "Sell" then "Display" else "Wishes")
			elseif page and action == "Learn" then
				local latest, _, _, bill = bookOffer(state.data, recipe)
				if latest ~= "Learn" or bill.quote ~= offer then return end
				pausePurchases()
				request("LearnRecipe", id, offer)
			end
		end, if action == "Pot" then recipe.glow else nil, if back then 36 else nil, if back then "Compact" else nil)
	local primary = row:FindFirstChildWhichIsA("TextButton", true)
	if primary then
		primary.Name = "Book_" .. action .. "_" .. offer
		if back then
			primary.Size = UDim2.fromOffset(104, 46)
			local buttons = row:FindFirstChild("Actions") :: Frame
			buttons.Size = UDim2.fromOffset(0, 46)
			if primary.Selectable then
				back.NextSelectionDown, primary.NextSelectionUp = primary, back
			end
		end
	end
	if not page and action ~= "Look" then
		local preview = Widgets.rowButton(row, "Look", true, look)
		preview.Name = "Book_Look_" .. id
		preview.Size = UDim2.fromOffset(60, Widgets.ButtonHeight)
	end
	return detail
end

function renderers.Recipes()
	local data = state.data
	local page = bookPage and Recipes.ById[bookPage]
	if page then
		local card: Frame
		local facts = ("Bake %ds • Sell for %d %s"):format(Upgrades.bakeSeconds(page.bakeSeconds, data.upgrades),
			Upgrades.sellPrice(page.sellPrice, data.upgrades), CURRENCY)
		local basket = Ingredients.BasketFor(data, page)
		local seeds = Ingredients.SeedPlan(data, basket, Upgrades.gardenBedCount(data.upgrades))
		-- Keep Back and To pot in the same places when the purchase arrives.
		local compact = page.id == "StrawberryTart" and data.stats.wishes == 1
		local summary = if compact then ("Seed %d + pantry %d"):format(seeds.cost, basket.cost) else facts
		card = Widgets.row(content, 0, page.icon, page.name, summary, "Back", true, function()
			if compact and os.clock() < nextPurchase then return end
			if card.Parent == content and currentPanel == "Recipes" and bookPage == page.id then turnBook(nil) end
		end, page.glow, if compact then 36 else 84, if compact then "Compact" else nil)
		local back = card:FindFirstChildWhichIsA("TextButton", true)
		if back then
			back.Name = "Book_Back"
			if compact then
				back.Size = UDim2.fromOffset(104, 46)
				local buttons = card:FindFirstChild("Actions") :: Frame
				buttons.Size = UDim2.fromOffset(0, 46)
			end
		end
		treatPicture(card, page.id)
		local detail = bookRow(1, page, true, if compact then back else nil)
		if compact then note(2, detail .. "\n" .. facts) else heading(2, "For one batch") end
		local order = 3
		for _, item in Ingredients.List do
			local need = page.ingredients[item.id]
			if not need then continue end
			local missing = basket.missing[item.id]
			local hint = if not missing then "Ready ✓"
				elseif seeds.covered[item.id] then "In garden • Pick when ripe"
				elseif item.source == "Garden" then ("Grow %d more"):format(missing)
				else ("Need %d more from the pantry"):format(missing)
			local row = Widgets.row(content, order, item.icon, ("%d × %s"):format(need, item.name), hint,
				nil, false, nil, if not missing then Palette.Sage else nil, 56)
			-- Let the D-pad scroll through every ingredient on a small screen.
			row.Name = "Book_Item_" .. item.id
			row.Selectable = true
			ingredientRowPicture(row, item.id)
			order += 1
		end
		note(order, page.flavor)
		return
	end
	for i, recipe in Recipes.List do
		bookRow(i * 2 - 1, recipe, false)
		note(i * 2, recipe.flavor)
	end
end

-- Save just the open introduction across redraws. Each snapshot gets fresh
-- buttons and callbacks. A changed offer stays unconfirmed until a new tap.
local teamPreview: {panel: string, id: string, cost: number, coins: number, locked: boolean, reviewed: boolean}? = nil

-- Pin once per visit. A hire must not slide a different helper under a finger.
local staffLead: Workers.Worker? = nil
local function teamOffers(panelId: string)
	local data = state.data
	local coins = data.coins
	local previous = teamPreview
	teamPreview = nil -- a completed unlock or newly hired worker has no offer to restore
	local dismiss: (() -> ())? = nil
	return function(order: number, icon: string, title: string, summary: string, id: string,
		cost: number, greeting: string, locked: boolean)
		local plan = id == "HireTeam"
		local label = if plan then "See cost" else "Meet"
		local row, sub = Widgets.row(content, order, icon, title, summary, nil, false, nil)
		local back: TextButton
		local action: TextButton? = nil
		local function current()
			return currentPanel == panelId and state.data == data and row.Parent == content
		end
		local function cancel()
			if action then
				if GuiService.SelectedObject == action then GuiService.SelectedObject = back end
				action:Destroy()
				action = nil
			end
			back.Text, sub.Text = label, summary
			dismiss, teamPreview = nil, nil
		end
		local function show(reviewed: boolean)
			teamPreview = {panel = panelId, id = id, cost = cost, coins = coins, locked = locked, reviewed = reviewed}
			dismiss = cancel
			back.Text = "Back"
			local balance = coins - cost
			local details = ("%s\n%d %s once. "):format(greeting, cost, CURRENCY)
			if locked then
				sub.Text = details .. "Unlock hiring in Plans first."
				return
			elseif balance < 0 then
				sub.Text = details .. (if plan then "Save %d more to open." else "Save %d more."):format(-balance)
				return
			end
			sub.Text = details .. ("You’ll have %d %s left."):format(balance, CURRENCY)
			local labelText = if reviewed then (if plan then "Unlock " else "Hire ") .. cost else "Check price"
			local button: TextButton
			button = Widgets.rowButton(row, labelText, true, function()
				if not current() or action ~= button or os.clock() < nextPurchase then return end
				pausePurchases()
				cancel()
				if not reviewed then
					show(true)
					return
				end
				request(if plan then "BuyUpgrade" else "HireWorker", id, {id = id, cost = cost, coins = coins})
			end)
			button.Name = (if reviewed then "Pay_" else "Check_") .. id
			button.Size = UDim2.fromOffset(96, 44)
			if reviewed then button.BackgroundColor3 = Palette.Maroon end
			action = button
		end
		back = Widgets.rowButton(row, label, true, function()
			if not current() then return end
			if dismiss == cancel then
				pausePurchases()
				cancel()
				return
			end
			if os.clock() < nextPurchase then return end
			if dismiss then dismiss() end
			pausePurchases()
			show(true)
		end)
		back.LayoutOrder = 100
		back.Name = "Meet_" .. id
		back.Size = UDim2.fromOffset(88, 44)
		if previous and previous.panel == panelId and previous.id == id then
			local unchanged = previous.cost == cost and previous.coins == coins and previous.locked == locked
			if not unchanged then pausePurchases() end
			show(unchanged and previous.reviewed)
		end
		return row
	end
end

function renderers.Upgrades()
	local offer = teamOffers("Upgrades")
	local data = state.data
	local baker = Workers.level(data)
	local helper = Workers.cheapestAvailable(data)
	local header: Frame
	header = Widgets.row(content, 0, "📋", ("Bakery level %d"):format(baker),
		"Take a treat out of the oven to gain a level. Meet your helpers here.", "Staff", true, function()
			if header.Parent ~= content or currentPanel ~= "Upgrades" or state.data ~= data or os.clock() < nextPurchase then return end
			pausePurchases()
			BakeryUI.open("Workers")
		end, Palette.Lantern)
	local staff = header:FindFirstChildWhichIsA("TextButton", true)
	if staff then staff.Name = "Team_Staff" end
	local home: Frame
	home = Widgets.row(content, -1, "🛋️", "Furniture & Rooms", "Pick a cat, a chair or a new room.", "Furnish", true, function()
		if home.Parent ~= content or currentPanel ~= "Upgrades" or state.data ~= data or os.clock() < nextPurchase then return end
		pausePurchases()
		BakeryUI.open("Shop")
	end, Palette.Sage)
	local furnish = home:FindFirstChildWhichIsA("TextButton", true)
	if furnish then furnish.Name = "Team_Home" end
	for i, upgrade in Upgrades.List do
		if upgrade.id ~= "HireTeam" then
			expandRow(i, upgrade.id, upgrade.description)
			continue
		end
		local cost = Upgrades.costFor(upgrade.id, data.upgrades[upgrade.id] or 0)
		local title = upgrade.name
		local hint, label, enabled
		if not helper then
			hint, label, enabled = "Your whole team is here!", "Unlocked", false
		elseif not cost and baker < Workers.HireLevel then
			hint = ("Your plan is paid. Reach level %d to hire."):format(Workers.HireLevel)
			label, enabled = ("Level %d"):format(Workers.HireLevel), false
		elseif not cost then
			local left = helper.price - data.coins
			hint = ("Meet %s in Staff for free. Hire for %d %s."):format(helper.name, helper.price, CURRENCY)
				.. (if left > 0 then (" Save %d more to hire."):format(left) else " You can hire now!")
			label, enabled = "Unlocked", false
		elseif baker < Workers.HireLevel then
			local left = Workers.HireLevel - baker
			hint = ("Bake %d more %s to unlock hiring for %d %s."):format(left, if left == 1 then "treat" else "treats", cost, CURRENCY)
			label, enabled = ("Level %d"):format(Workers.HireLevel), false
		else
			local total = cost + helper.price
			local prices = ("%d to open. %s costs %d extra."):format(cost, helper.name, helper.price)
			local goal = ("%d %s for both."):format(total, CURRENCY)
			if data.coins < total then goal ..= (" Save %d more."):format(total - data.coins) end
			offer(i, helper.icon, title, prices .. "\n" .. goal,
				upgrade.id, cost, ("Open hiring only? %s costs %d extra."):format(helper.name, helper.price), false)
			continue
		end
		Widgets.row(content, i, upgrade.icon, title, hint, label, enabled, function() end)
	end
end

-- One stable shopping list per visit. Buying never reorders the buttons.
local cartFirst: string? = nil
local cartRecipeId: string? = nil
local shopAll = false
local cartEnabled: {[string]: boolean} = {}

local function shoppingRecipe(data: any): string?
	if data.pot.recipeId then return nil end
	-- An unfinished bowl takes priority over a different wish letter.
	local id = data.pot.choice or (ticket and ticket.recipeId)
	return if id and Recipes.ById[id] and data.recipes[id] then id else nil
end

-- The same free trip from either shop. A ticket alone still needs a visit
-- to the pot before the garden can guide the player through that recipe.
function BakeryUI.shoppingReturn(data: any, now: number, keepGarden: boolean?): (string, string, string?, number)
	local finish = math.huge
	for _, tray in data.ovens do
		finish = math.min(finish, tray.readyAt)
	end
	local pot = data.pot
	-- A baker already following Garden can finish that trip if the bowl
	-- still needs the crop. A helper may have picked it on the way home.
	if not pot.recipeId and (keepGarden or finish > now) then
		local recipe = pot.choice and data.recipes[pot.choice] and Recipes.ById[pot.choice]
		if recipe then
			local basket = Ingredients.BasketFor(data, recipe)
			if #basket.crops > 0 then
				local seeds = Ingredients.SeedPlan(data, basket, Upgrades.gardenBedCount(data.upgrades))
				-- Finish an affordable cart list first. Never spend the seed reserve.
				if seeds.cost <= data.coins and (keepGarden or basket.cost == 0 or basket.cost + seeds.cost > data.coins) then
					local cue = if #seeds.grow > 0 then "Grow " .. table.concat(seeds.grow, ", ")
						else "Check " .. table.concat(seeds.planted, ", ")
					return "Garden", "Garden", cue, if keepGarden then math.huge else finish
				end
			end
		end
	end
	if finish <= now then return "Oven", "To oven", "🍞 Your tray is ready!", math.huge end
	if pot.recipeId then
		if (pot.readyAt or 0) > now then
			return "Oven", "To oven", "🥣 Mixing! Walk to your oven.", math.min(finish, pot.readyAt)
		end
		return "Oven", "To oven", "🥣 Your batter is ready!", finish
	end
	return "Pot", "To pot", nil, finish
end

local function atCart(): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return false end
	local nearest = Constants.cartTarget(root, CollectionService:GetTagged("BakeryCartItem"), Workspace)
	return nearest ~= nil and (nearest.Position - root.Position).Magnitude <= Constants.CartReach
end
-- A missing item keeps its row when it becomes complete. The next tap
-- can't land on a different ingredient or turn into a purchase of extras.
local function cartButton(row: Frame, name: string)
	local button = row:FindFirstChildWhichIsA("TextButton", true)
	if button then
		button.Name = name
		button.Size = UDim2.fromOffset(104, 46)
		local actions = row:FindFirstChild("Actions") :: Frame
		actions.Size = UDim2.fromOffset(0, 46)
	end
end

function renderers.Pantry()
	local data = state.data
	local id = cartRecipeId
	local recipe = if id and id == shoppingRecipe(data) then Recipes.ById[id] else nil
	local basket = if recipe and not shopAll then Ingredients.BasketFor(data, recipe) else nil
	local function current(row: Frame): boolean
		return row.Parent == content and currentPanel == "Pantry" and state.data == data and os.clock() >= nextPurchase and atCart()
	end
	local title = "Your pantry"
	local hint = ("You have %d %s"):format(data.coins, CURRENCY)
	local station, route, cue, nextChange = BakeryUI.shoppingReturn(data, serverNow())
	flipsAt(nextChange)
	local seedCost = 0
	if basket and recipe then
		title = recipe.icon .. " " .. recipe.name
		if basket.gift then
			hint = "Pip can help! Mix for free at the pot."
		elseif #basket.crops > 0 then
			local seeds = Ingredients.SeedPlan(data, basket, Upgrades.gardenBedCount(data.upgrades))
			seedCost = seeds.cost
			local short = basket.cost + seedCost - data.coins
			hint = cartTotal(basket.cost, seedCost) .. "\n" .. hint
			if short > 0 then hint ..= (" • Short %d %s"):format(short, CURRENCY) end
			if #seeds.grow > 0 then hint ..= "\nGrow " .. table.concat(seeds.grow, ", ") end
			if #seeds.planted > 0 then hint ..= "\nIn garden • " .. table.concat(seeds.planted, ", ") end
			if data.coins < seedCost then
				hint ..= "\nSell bread to earn more."
			end
		elseif basket.cost > 0 then
			hint ..= (" • List costs %d %s"):format(basket.cost, CURRENCY)
			if data.coins < basket.cost then hint ..= (" • Short %d %s"):format(basket.cost - data.coins, CURRENCY) end
		else
			hint = "✓ All packed!"
		end
	elseif id and not shopAll then
		-- A helper started a batch or the letter changed mid-visit.
		-- Wait for a deliberate choice before exposing other purchases.
		hint = "Your recipe changed."
	end
	if cue and (station == "Oven" or not basket) then hint = cue .. "\n" .. hint end
	local header: Frame
	header = Widgets.row(content, 0, "", title, hint, route, true, function()
		if not current(header) then return end
		-- A tray can finish between the last repaint and the tap.
		local destination = BakeryUI.shoppingReturn(data, serverNow())
		travelForRecipe(destination)
	end, Palette.Gilt, 60)
	Widgets.register(header, false)
	cartButton(header, "Cart_Home")
	for i, item in Ingredients.Pantry do
		if id and not shopAll and (not recipe or not recipe.ingredients[item.id]) then continue end
		local have = data.ingredients[item.id] or 0
		local price = item.price :: number
		local stock = ("On shelf: %d"):format(have)
		local accent: Color3? = nil
		local label = ("Buy 1 • %d %s"):format(price, CURRENCY)
		local enabled = data.coins >= price
		local order: {[string]: any} = {shelf = have}
		if basket then
			order.recipeId, order.quote, order.choice = id, basket.quote, data.pot.choice
			order.seedCost = seedCost
			local short = basket.missing[item.id]
			if not short or basket.gift then
				label = if short then "Pip helps" else "Enough ✓"
				enabled = false
				accent = Palette.Sage
			else
				stock ..= (" • Need %d more"):format(short)
				if seedCost > 0 and data.coins - price < seedCost then
					enabled = false
					stock ..= " • Save for seeds"
				end
				accent = Palette.Lantern
			end
		end
		if seedCost == 0 and data.coins < price and (not basket or (basket.missing[item.id] and not basket.gift)) then
			stock ..= (" • Short %d %s"):format(price - data.coins, CURRENCY)
		end
		-- A sale or a gardener can turn a protected row into a paid action.
		if enabled and cartEnabled[item.id] == false then pausePurchases() end
		cartEnabled[item.id] = enabled
		local row: Frame
		row = Widgets.row(content, if item.id == cartFirst then 1 else i + 1, item.icon, item.name, stock,
			label, enabled, function()
				if not enabled or not current(row) then return end
				pausePurchases()
				request("BuyIngredient", item.id, order)
			end, accent, 56)
		ingredientRowPicture(row, item.id)
		cartButton(row, "Cart_Buy_" .. item.id)
		row.Name = "Cart_Item_" .. item.id
		row.Selectable = not enabled
	end
	if id then
		local switch: Frame
		switch = Widgets.row(content, 10, "🧺", if shopAll then "One batch" else "Want extras?",
			if shopAll then "See what you need." elseif seedCost > 0 then "Extras can use your seed money." else "See all seven ingredients.", if shopAll then "My list" else "Shop all", true, function()
				if not current(switch) then return end
				pausePurchases()
				shopAll = not shopAll
				content.CanvasPosition = Vector2.zero
				BakeryUI.open("Pantry")
			end)
		cartButton(switch, "Cart_Switch")
	end
	note(11, Upgrades.oddsText(data.upgrades))
end

function renderers.Workers()
	local offer = teamOffers("Workers")
	local data = state.data
	local hired = data.workers or {}
	local count = Workers.countHired(data)
	local unlocked = Workers.canHire(data)
	local hint = if count == #Workers.List then "Your whole team is here!"
		elseif unlocked then "Meet helpers for free. Hire once and they stay on your team."
		elseif Workers.level(data) < Workers.HireLevel then ("Reach level %d to unlock hiring at the Cottage Plans desk."):format(Workers.HireLevel)
		else "Choose Open hiring in Plans first."
	local lead = staffLead
	if lead and unlocked and not hired[lead.id] then
		hint = ("★ Meet %s for free. Hire for %d %s."):format(lead.name, lead.price, CURRENCY)
	end
	local header: Frame
	header = Widgets.row(content, 0, "📋", ("Level %d • %d of %d helpers"):format(Workers.level(data), count, #Workers.List),
		hint, "Plans", true, function()
			if header.Parent ~= content or currentPanel ~= "Workers" or state.data ~= data or os.clock() < nextPurchase then return end
			pausePurchases()
			BakeryUI.open("Upgrades")
		end, Palette.Lantern)
	header.LayoutOrder = -2
	local plans = header:FindFirstChildWhichIsA("TextButton", true)
	if plans then plans.Name = "Team_Plans" end
	for order, worker in Workers.List do
		local title = ("%s the %s"):format(worker.name, worker.role)
		local row: Frame
		if hired[worker.id] then
			row = Widgets.row(content, order, worker.icon, title, "Hired • " .. worker.skill, "Find", true, function()
				if currentPanel ~= "Workers" or row.Parent ~= content or state.data ~= data or os.clock() < nextPurchase then return end
				BakeryUI.findWorker(worker.id)
			end, Palette.Sage)
			local find = row:FindFirstChildWhichIsA("TextButton", true)
			if find then
				find.Name = "Team_Find_" .. worker.id
				find.Size = UDim2.fromOffset(88, 44)
			end
		else
			if worker == lead then title = "★ " .. title end
			row = offer(order, worker.icon, title, ("%s • %d %s"):format(worker.skill, worker.price, CURRENCY),
				worker.id, worker.price, ("Hi, I’m %s! %s"):format(worker.name, worker.greeting), not unlocked)
		end
		if worker == lead then row.LayoutOrder = -1 end
	end
end

function renderers.Shop()
	local data = state.data
	local owned = data.owned or {}
	local comfort, seats = Shop.comfort(owned, data.decor), Shop.seats(owned)
	heading(0, ("Comfort %d  ·  %d seats"):format(comfort, seats))
	note(1, "More comfort brings more visitors and bigger tips. More seats let friends wait together.")
	local door = stationPart and stationPart.Parent
	local featured = door and door:GetAttribute("LockFor")
	local order = 2
	local function show(item: Shop.Item)
		if owned[item.id] then
			Widgets.row(content, order, item.icon, item.name, item.description, "Owned", false, function() end, Palette.Sage)
		else
			local perks = ("Comfort goes up to %d."):format(comfort + item.comfort)
			if item.seats then perks ..= (" Seats go up to %d."):format(seats + item.seats) end
			planRow(order, item.id, item.icon, item.name, item.description, perks, item.price, nil)
		end
		order += 1
	end
	-- Keep the tapped room first. At the desk start with the cat basket.
	if type(featured) == "string" and Shop.ById[featured] then show(Shop.ById[featured]) end
	for _, kind in { "Furniture", "Room" } do
		heading(order, if kind == "Room" then "New rooms" else "Furniture")
		order += 1
		for _, item in Shop.List do
			if item.kind == kind and item.id ~= featured then show(item) end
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
			local row: Frame
			row = Widgets.row(
				content,
				order,
				item.icon,
				item.name .. (if item.limited then "  ⭐" else ""),
				("%s  ·  +%d comfort while set out"):format(item.description, item.comfort),
				if isShown then "Put away" else "Set out",
				isShown or #shown < Decor.Spots,
				function()
					if currentPanel ~= "Shop" or row.Parent ~= content or state.data ~= data or os.clock() < nextPurchase then return end
					pausePurchases()
					request("ToggleDecor", item.id, not isShown)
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
local function nearbyStall(): string
	return Market.nearby(Players.LocalPlayer, CollectionService:GetTagged(Constants.StallTag), Workspace) or ""
end

function renderers.Market()
	local data = state.data
	local now = serverNow()
	local cycle = Market.cycle(now)
	local stock = Market.stock(cycle)
	local bought = if data.market and data.market.cycle == cycle then data.market.bought else {}
	live(heading(0, ""), function()
		local left = math.max(0, math.ceil(now + Market.restockIn(now) - serverNow()))
		return ("New stock in %d:%02d"):format(left // 60, left % 60)
	end)
	flipsAt(now + Market.restockIn(now))
	local _, route, cue, nextChange = BakeryUI.shoppingReturn(data, now)
	flipsAt(nextChange)
	local back: Frame
	back = Widgets.row(content, 1, "🏡", "Back to baking", cue or "Follow the house to your gate.",
		route, true, function()
			if back.Parent ~= content or state.data ~= data or currentPanel ~= "Market" or os.clock() < nextPurchase then return end
			local destination = BakeryUI.shoppingReturn(data, serverNow())
			travelForRecipe(destination)
		end, Palette.Sage)
	local home = back:FindFirstChildWhichIsA("TextButton", true)
	if home then
		home.Name = "Plan_MarketHome"
		home.Size = UDim2.fromOffset(94, 44)
	end
	local order = 2
	local stalls = table.clone(Market.Stalls)
	-- Pin the opening counter without shuffling the other stalls between taps.
	for index, stall in stalls do
		if stall.id == marketStall then
			table.remove(stalls, index)
			table.insert(stalls, 1, stall)
			break
		end
	end
	watchKey = nearbyStall
	local nearby = nearbyStall()
	for _, stall in stalls do
		local here = nearby == stall.id
		if here then
			heading(order, ("%s %s • You’re here"):format(stall.icon, stall.name))
		else
			local row: Frame
			row = Widgets.row(content, order, stall.icon, stall.name, "Walk here to buy.", "Find", true, function()
				if row.Parent ~= content or currentPanel ~= "Market" or state.data ~= data or os.clock() < nextPurchase then return end
				pausePurchases()
				BakeryUI.findStall(stall)
			end, Palette.Sage)
			local find = row:FindFirstChildWhichIsA("TextButton", true)
			if find then
				find.Name = "Plan_FindStall_" .. stall.id
				find.Size = UDim2.fromOffset(88, 44)
			end
		end
		order += 1
		for _, offer in stock[stall.id] do
			local count = bought[offer.key] or 0
			local owned = offer.kind == "Decor" and data.owned[offer.id] == true
			local icon, name, subtitle, gain
			if offer.kind == "Decor" then
				local item = Decor.ById[offer.id]
				icon = item.icon
				name = (if offer.limited then "⭐ " else "") .. item.name
				subtitle = item.description
				gain = if #data.decor < Decor.Spots then "Goes on display at home." else "Pick Furnish to set it out."
			else
				local ingredient = Ingredients.ById[offer.id]
				icon = ingredient.icon
				name = ("%d× %s"):format(offer.amount, ingredient.name)
				local remaining = math.max(0, offer.limit - count)
				subtitle = ("%d %s left for you."):format(remaining, if remaining == 1 then "pack" else "packs")
				gain = ("You’ll have %d %s."):format((data.ingredients[offer.id] or 0) + offer.amount, ingredient.name)
			end
			if owned or count >= offer.limit or not here then
				local label = if owned then "Owned" elseif count >= offer.limit then "Sold out" else ("%d %s"):format(offer.price, CURRENCY)
				Widgets.row(content, order, icon, name, subtitle, label, false, function() end, if offer.limited then Palette.Starlight else nil)
			else
				local coins = data.coins
				local id = ("Market_%d_%s"):format(cycle, offer.key)
				planRow(order, id, icon, name, subtitle, gain, offer.price, nil, function()
					if Market.cycle(serverNow()) ~= cycle or nearbyStall() ~= stall.id or (bought[offer.key] or 0) ~= count then
						BakeryUI.toast("Check the stall again.")
						return
					end
					request("BuyMarket", stall.id, {id = offer.key, cost = offer.price, coins = coins,
						amount = offer.amount, cycle = cycle, bought = count})
				end)
			end
			order += 1
		end
	end
	note(order, Upgrades.oddsText(data.upgrades))
end

-- Glimmer packs for Robux. Everything they buy can also be earned by baking.
function renderers.Glimmer()
	local data = state.data
	local packs = RobuxShop.packs()
	heading(0, ("You have %d %s"):format(data.coins, CURRENCY))
	if #packs == 0 then
		note(1, "Glimmer packs aren't available right now. Bake and sell treats to earn more!")
		return
	end
	note(1, "You can earn Glimmer by baking too. Packs are just quicker.")
	for i, pack in packs do
		local row: Frame
		row = Widgets.row(content, i + 1, pack.icon, pack.name, ("+%d Glimmer"):format(pack.glimmer),
			RobuxShop.label(pack), true, function()
				if row.Parent ~= content or currentPanel ~= "Glimmer" or os.clock() < nextPurchase then return end
				pausePurchases()
				request("RobuxGlimmer", pack.key)
			end, Palette.Gilt)
		local buy = row:FindFirstChildWhichIsA("TextButton", true)
		if buy then buy.Name = "RobuxPack_" .. pack.key end
	end
	note(#packs + 2, "Saving for an upgrade? At Cottage Plans, See cost can show a Robux price for the next level.")
	note(#packs + 3, Upgrades.oddsText(data.upgrades))
end

local tabButtons: { [string]: TextButton } = {}
local dockButtons: { [string]: TextButton } = {}
local sidebar: ScrollingFrame
local windowScale: UIScale
local panelSubtitle: TextLabel
local notifyStack: Frame
local closeButton: TextButton

local SUBTITLES = {
	Pantry = "Look for free. Buy one at a time.",
	Garden = "Magical crops keep growing while you're away",
	Pot = "Your enchanted mixing pot: step 1",
	Oven = "Your clay ovens: step 2",
	Display = "Sell whatever the wishing well doesn't need",
	Wishes = "Letters from the folk of the wood",
	Recipes = "New treats, unlocked by granting wishes",
	Upgrades = "Make the cottage cosier and quicker",
	Shop = "See cost is free. Buy adds it to your cottage.",
	Market = "Find shows the way. See cost is free. Only Buy spends Glimmer.",
	Glimmer = "Optional packs for Robux",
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

-- Match the same panel action first. A waiting oven can hold gamepad focus
-- until it is ready. Never redirect focus from collection to a paid mix.
local function kitchenFocus(previous: string): GuiObject
	local fallback: GuiObject? = nil
	local lead: GuiObject? = nil
	local slip: GuiObject? = nil
	local tray: GuiObject? = nil
	for _, target in content:GetDescendants() do
		if not target:IsA("GuiObject") or not target.Selectable then continue end
		if target.Name == previous or target.Name == "LessonRoute" then return target end
		if currentPanel == "Oven" and target.Name == ovenLead then lead = target end
		if target.Name == "TicketAction" then slip = target end
		if target.Name:sub(1, 6) == "Fresh_" then tray = target end
		if target.Name == "KitchenOven" or target.Name == "KitchenPot" then fallback = target end
	end
	return lead or slip or fallback or tray or closeButton
end

-- Follow the free garden action only. An empty bed must never redirect
-- a second gamepad press to a paid seed or expansion.
local function gardenFocus(previous: string?): GuiObject
	local seed = previous and previous:sub(1, 11) == "GardenSeed_"
	local name = if seed then previous elseif gardenFromHud and previous ~= "GardenGuide" then gardenLead
		else previous or "GardenGuide"
	local target = name and content:FindFirstChild(name, true)
	if not target and seed then target = content:FindFirstChild("GardenGuide", true) end
	if not target and not gardenFromHud then target = content:FindFirstChild("GardenHarvest", true) end
	return if target and target:IsA("GuiObject") and target.Selectable then target else closeButton
end

local refreshWishDock = function() end
local function render()
	if not state then
		return
	end
	coinsLabel.Text = ("%s %d"):format(CURRENCY, state.data.coins)
	wishesLabel.Text = ("💌 %d"):format(state.data.stats.wishes or 0)
	refreshWishDock()
	if currentPanel then
		local scroll = content.CanvasPosition
		local previousGardenAction = gardenAction
		local strip = content:FindFirstChild("RecipeStrip") :: ScrollingFrame?
		local stripScroll = if strip then strip.CanvasPosition else nil
		-- Remember a gamepad selection inside the tab so it survives the rebuild.
		local selected = GuiService.SelectedObject
		local reviewingShelves = currentPanel == "Display" and selected and selected.Name == "ShelfTitle"
			and selected:IsDescendantOf(content)
		local selectedText, selectedOrder, selectedQuote = nil, nil, nil
		local wasApplying = false
		local gardenTarget: string? = nil
		if currentPanel == "Garden" and selected and selected:IsDescendantOf(content)
			and (selected.Name == "GardenGuide" or selected.Name:sub(1, 11) == "GardenSeed_" or selected.Name == "GardenHarvest" or selected.Name:sub(1, 8) == "WaterBed") then
			gardenTarget = selected.Name
		end
		local recipeButton: string? = nil
		local pictureTarget: string? = nil
		if currentPanel == "Pot" and selected and selected:IsDescendantOf(content)
			and (selected.Name:sub(1, 7) == "Picture" or (selected.Name == "KitchenMix" and not state.data.pot.recipeId)) then
			pictureTarget = selected.Name
		end
		local teamTarget: string? = nil
		if selected and selected:IsDescendantOf(content) then
			local name = selected.Name
			local planId = name:match("^PlanPay_(.+)$") or name:match("^RobuxPlan_(.+)$") or name:match("^Plan_(.+)$")
			if planId then
				teamTarget = "Plan_" .. planId
			elseif (currentPanel == "Workers" or currentPanel == "Upgrades")
				and (name:match("^Team_") or name:match("^Meet_") or name:match("^Check_") or name:match("^Pay_")) then
				teamTarget = name
			end
		end
		local cartTarget: string? = nil
		if currentPanel == "Pantry" and selected and selected:IsDescendantOf(content)
			and selected.Name:sub(1, 5) == "Cart_" then
			cartTarget = selected.Name
		end
		local bookTarget: string? = nil
		if currentPanel == "Recipes" and selected and selected:IsDescendantOf(content)
			and selected.Name:sub(1, 5) == "Book_" then
			bookTarget = selected.Name
		end
		local letterTarget: string? = nil
		if currentPanel == "Wishes" and selected and selected:IsDescendantOf(content)
			and selected.Name:sub(1, 7) == "Letter_" then
			letterTarget = selected.Name
		end
		local trayTarget: string? = nil
		if selected and selected:IsDescendantOf(content) and selected.Name:sub(1, 6) == "Fresh_" then
			trayTarget = selected.Name
		end
		local ovenTarget: string? = nil
		if currentPanel == "Oven" and selected and selected:IsDescendantOf(content)
			and (selected.Name == "KitchenPot" or selected.Name:sub(1, 8) == "OvenSlot") then
			ovenTarget = selected.Name
		end
		local scoopTarget: string? = nil
		local kitchenStep: string? = nil
		if currentPanel == "Pot" and selected and selected:IsDescendantOf(content) then
			if selected.Name == "KitchenOven" then
				kitchenStep = "KitchenOven"
			elseif selected.Name == "KitchenPot" or (state.data.pot.recipeId and (selected.Name == "KitchenMix"
				or (selected.Parent and selected.Parent.Name == "Steps"))) then
				kitchenStep = "KitchenPot"
			elseif selected.Name:sub(1, 6) == "Scoop_" then
				scoopTarget = selected.Name
			end
		end
		if selected and selected:IsA("TextButton") and selected:IsDescendantOf(content) then
			local holder = selected.Parent and selected.Parent.Parent
			selectedText = selected.Text
			if selected.Name == "FillCase" or selected.Name == "TakeCase" or selected.Name == "ShowTreat" then
				selectedQuote = selected:GetAttribute("CaseQuote")
			end
			wasApplying = selected.Name == "ApplyPattern"
			if selected.Name == "TicketAction" or selected.Name:sub(1, 7) == "Recipe_" then
				recipeButton = selected.Name
			end
			selectedOrder = if holder and holder:IsA("GuiObject") then holder.LayoutOrder else nil
		end
		clearContent()
		renderers[currentPanel]()
		local key = watchKey
		lastKey = if key then key() else ""
		-- Keep ordinary redraws still, but bring a new lesson step into view
		-- if the baker scrolled down to All controls on a small phone.
		if currentPanel == "Garden" and previousGardenAction ~= gardenAction
			and scroll ~= Vector2.zero and content:FindFirstChild("ManualGarden") then
			pausePurchases()
			scroll = Vector2.zero
		end
		content.CanvasPosition = scroll
		local newStrip = content:FindFirstChild("RecipeStrip") :: ScrollingFrame?
		if newStrip and stripScroll then
			newStrip.CanvasPosition = stripScroll
		end
		if reviewingShelves then
			local title = content:FindFirstChild("ShelfTitle")
			if title and title:IsA("TextLabel") then
				title.Selectable = true
				GuiService.SelectedObject = title
			else
				GuiService.SelectedObject = closeButton
			end
		elseif gardenTarget then
			GuiService.SelectedObject = gardenFocus(gardenTarget)
		elseif pictureTarget and pictureTarget:sub(1, 11) == "PicturePay_" and state.data.pot.recipeId then
			GuiService.SelectedObject = kitchenFocus("KitchenPot")
		elseif pictureTarget then
			local same = content:FindFirstChild(pictureTarget, true)
			local cost = content:FindFirstChild("PictureCost")
			local mix = content:FindFirstChild("KitchenMix", true)
			GuiService.SelectedObject = if same and same:IsA("TextButton") and same.Selectable
				and (pictureTarget ~= "KitchenMix" or same.Text == selectedText) then same
				elseif cost and cost:IsA("Frame") and cost.Selectable then cost
				elseif pictureTarget == "PicturePick" and mix and mix:IsA("TextButton") and mix.Selectable then mix
				else closeButton
		elseif teamTarget then
			-- Never move focus from a free check to a payment. If the offer
			-- changed, Back is still on the same helper's row.
			local same = content:FindFirstChild(teamTarget, true)
			local id = teamTarget:match("^[^_]+_(.+)$")
			local target = same or (id and content:FindFirstChild("Meet_" .. id, true))
			if not target and id == "HireTeam" and currentPanel == "Upgrades" and Workers.canHire(state.data) then
				target = content:FindFirstChild("Team_Staff", true)
			end
			GuiService.SelectedObject = if target and target:IsA("TextButton") and target.Selectable then target else closeButton
		elseif cartTarget then
			local same = content:FindFirstChild(cartTarget, true)
			local home = content:FindFirstChild("Cart_Home", true)
			GuiService.SelectedObject = if same and same:IsA("GuiObject") and same.Selectable then same
				elseif home and home:IsA("TextButton") then home else closeButton
		elseif bookTarget then
			local same = content:FindFirstChild(bookTarget, true) or content:FindFirstChild("Book_Back", true)
			GuiService.SelectedObject = if same and same:IsA("GuiObject") and same.Selectable then same else closeButton
		elseif letterTarget then
			-- A different letter or action can take the same row after a delivery.
			local same = content:FindFirstChild(letterTarget, true)
			local key = letterTarget:match("^Letter_%a+_(%d+)_")
			local safe = if key then content:FindFirstChild("Letter_Keep_" .. key, true) else nil
			GuiService.SelectedObject = if same and same:IsA("TextButton") and same.Selectable then same
				elseif safe and safe:IsA("TextButton") and safe.Selectable then safe else closeButton
		elseif trayTarget then
			-- A different item can replace this one, including an enchanted
			-- version. Never carry the selection to that new Show 1 button.
			local same = content:FindFirstChild(trayTarget, true)
			GuiService.SelectedObject = if same and same:IsA("GuiObject") and same.Selectable then same else closeButton
		elseif ovenTarget then
			GuiService.SelectedObject = kitchenFocus(ovenTarget)
		elseif kitchenStep then
			GuiService.SelectedObject = kitchenFocus(kitchenStep)
		elseif scoopTarget then
			-- Repeated Add 1 labels share a grid. Rest on the same card
			-- when finished so pressing A again cannot undo or buy anything.
			local same = content:FindFirstChild(scoopTarget, true)
			if same and same:IsA("TextButton") and same.Selectable then
				GuiService.SelectedObject = same
			else
				local card = if same and same:IsA("Frame") then same else same and same.Parent
				if card and card:IsA("Frame") and card.Name:sub(1, 6) == "Scoop_" then
					card.Selectable = true
					GuiService.SelectedObject = card
				else
					GuiService.SelectedObject = closeButton
				end
			end
		elseif recipeButton then
			local same = content:FindFirstChild(recipeButton, true)
			local cost = content:FindFirstChild("PictureCost")
			local mix = content:FindFirstChild("KitchenMix", true)
			GuiService.SelectedObject = if same and same:IsA("TextButton") and same.Selectable then same
				elseif cost and cost:IsA("Frame") and cost.Selectable then cost
				elseif mix and mix:IsA("TextButton") and mix.Selectable then mix
				else closeButton
		elseif selectedText then
			local again: GuiObject = closeButton
			for _, d in content:GetDescendants() do
				if d:IsA("TextButton") and (d.Text == selectedText or (wasApplying and d.Name == "ApplyPattern")) and d.Selectable then
					local holder = d.Parent and d.Parent.Parent
					-- Sunrise can move bread back below the register. Keep focus off tart patterns.
					local order = if holder and holder:IsA("GuiObject") then holder.LayoutOrder else nil
					local sameLoaf = currentPanel == "Display" and selectedText == "Decorate"
						and (selectedOrder == -1 or selectedOrder == 990) and (order == -1 or order == 990)
					-- A different plate can replace one with the same button count.
					if selectedQuote and d:GetAttribute("CaseQuote") ~= selectedQuote then continue end
					if not selectedOrder or order == selectedOrder or sameLoaf then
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

-- Keep a late reply out of a newly opened case or another activity.
function BakeryUI.refreshPlate()
	if currentPanel ~= "Display" or saleDraft or patternDraft then return end
	pausePurchases()
	render()
end

function BakeryUI.displayResult(offer: any, success: boolean): boolean
	local pick = displayView.pick
	if not pick or not displayView.pending or displayView.pending ~= offer then return false end
	displayView.pending = nil
	if currentPanel ~= "Display" or saleDraft or patternDraft then return false end
	if success then
		displayView.placed = {id = pick.id, gold = pick.gold, key = offer.key}
		displayView.pick = nil
	end
	BakeryUI.refreshPlate()
	return success
end

-- Waypoints help children find their own equipment. Only prompts and
-- nearby panels can operate it. The server independently checks reach.
local stationNames = {
	Pot = "Mixing pot", Oven = "Clay oven", Display = "Shop window", Case = "a glass case", CartItem = "the cart",
	Garden = "Garden", Upgrades = "Cottage Plans", Workers = "Cottage Plans", Shop = "Room door",
}
local waypoint: BillboardGui? = nil
local walkingOrder: ProximityPrompt? = nil

local function myRoot(): BasePart?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function myStation(stationId: string, forWalk: boolean?, bed: number?): BasePart?
	local root = myRoot()
	if not root then return nil end
	if stationId == "CartItem" then
		local nearest = Constants.cartTarget(root, CollectionService:GetTagged("BakeryCartItem"), Workspace)
		return nearest
	end
	local id = if stationId == "Workers" then "Upgrades" else stationId
	local best, distance = nil, math.huge
	local stations = CollectionService:GetTagged(Constants.StationTag)
	if forWalk and id == "Case" then
		return Constants.caseTarget(root, stations, Workspace, Players.LocalPlayer.UserId)
	end
	for _, d in stations do
		if not d:IsDescendantOf(Workspace) then continue end
		if not d:IsA("BasePart") then continue end
		local kind = d:GetAttribute("BakeryStation")
		if kind ~= id and not (id == "Display" and kind == "Case")
			and not (not forWalk and id == "Garden" and kind == "Bed") then continue end
		if d:GetAttribute("Owner") ~= Players.LocalPlayer.UserId or d:GetAttribute("Hidden") then continue end
		if bed and (d:GetAttribute("GardenBed") ~= bed or d:GetAttribute("Locked")) then continue end
		local gap = (d.Position - root.Position).Magnitude
		if gap < distance then best, distance = d, gap end
	end
	return best
end

local function inReach(target: BasePart): boolean
	local root = myRoot()
	if not root or not target:IsDescendantOf(Workspace) or target:GetAttribute("Hidden")
		or target:GetAttribute("Owner") ~= Players.LocalPlayer.UserId then return false end
	local kind = target:GetAttribute("BakeryStation")
	local kitchen = kind == "Pot" or kind == "Oven"
	if (root.Position - target.Position).Magnitude > (if kitchen then 9 elseif kind == "Shop" then 12 else 10) then return false end
	if kitchen and not Constants.atWorktop(root, target) then return false end
	if kitchen and target.Parent then
		local pot = target.Parent:FindFirstChild("MixingPot")
		local oven = target.Parent:FindFirstChild("ClayOven")
		if pot and pot:IsA("BasePart") and oven and oven:IsA("BasePart") then
			return Constants.closestMachine(root, pot, oven) == target
		end
	end
	return true
end

-- The plus has moved to the next opening. Briefly show this baker the
-- exact plate instead. Parenting to the slot removes it on sale or stream-out.
do
	local lastPlate: Highlight? = nil
	function BakeryUI.revealPlate()
		local placed = displayView.placed
		if not placed or displayView.leftShelf or not state then return end
		local item = state.data.showcase[placed.key]
		if not item or item.recipeId ~= placed.id or (item.enchanted == true) ~= placed.gold then return end
		local index, slot = placed.key:match("^(%d+):(%d+)$")
		if not index or not slot then return end
		for _, holder in CollectionService:GetTagged(Constants.StationTag) do
			if not holder:IsA("BasePart") or holder:GetAttribute("BakeryStation") ~= "Case"
				or holder:GetAttribute("CaseIndex") ~= tonumber(index) or not inReach(holder) then continue end
			local model = holder.Parent
			local shelf = model and model:FindFirstChild("Treats")
			local plate = shelf and shelf:FindFirstChild("Slot" .. slot)
			if not plate or not plate:IsA("Model") then return end
			local key = plate:GetAttribute("DisplayKey")
			if type(key) ~= "string" or key:match("^([^:]+):") ~= placed.id
				or (key:sub(-1) == "*") ~= placed.gold then return end
			if lastPlate then lastPlate:Destroy() end
			local glow = Instance.new("Highlight")
			glow.Name = "JustPlaced"
			glow.Adornee = plate
			glow.DepthMode = Enum.HighlightDepthMode.Occluded
			glow.FillTransparency = 1
			glow.OutlineColor = Palette.Butter
			glow.OutlineTransparency = 0
			glow.Parent = plate
			lastPlate = glow
			task.delay(4, function()
				if lastPlate == glow then
					lastPlate = nil
					glow:Destroy()
				end
			end)
			return
		end
	end
end

-- The return marker shares the compass with player-selected trips.
-- It has no ticket, input handler or effect on an open window.
local returnGuide: {id: string, bed: number?, cropId: string?, untilTime: number, marker: BillboardGui?, label: TextLabel?}? = nil

local function stopReturnGuide()
	if returnGuide and returnGuide.marker == waypoint and waypoint then
		waypoint:Destroy()
		waypoint = nil
	end
	returnGuide = nil
end

local function drawWaypoint(id: string, target: BasePart?, readyAt: number?, picture: string?,
	caption: string?, homeGate: CFrame?): (BillboardGui, TextLabel)
	if waypoint then waypoint:Destroy() end
	walkingOrder = nil
	local marker = Instance.new("BillboardGui")
	marker.Name = "WalkHere"
	marker:SetAttribute("Destination", id)
	marker.Adornee = target
	marker.Size = UDim2.fromOffset(208, 42)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
	marker.SizeOffset = Vector2.new(0, 1.65) -- clear the timer and tutorial hand
	marker.AlwaysOnTop = true
	-- Match the edge compass. Changing a timer only changes the caption.
	marker.LightInfluence = 0
	local sign = Instance.new("Frame")
	sign.Size = UDim2.fromScale(1, 1)
	sign.BackgroundColor3 = Palette.Dough
	sign.BorderSizePixel = 0
	sign.Parent = marker
	Widgets.corner(sign, 14)
	Widgets.stroke(sign, Palette.Maroon, 2)
	local tip = Instance.new("Frame")
	tip.Size = UDim2.fromOffset(14, 14)
	tip.Position = UDim2.new(0.5, -7, 1, -7)
	tip.Rotation = 45
	tip.BorderSizePixel = 0
	tip.BackgroundColor3 = Palette.Lantern
	tip.Parent = sign
	Widgets.corner(tip, 3)
	Widgets.stroke(tip, Palette.Maroon, 2)
	Widgets.label(sign, picture or Prompts.stationIcon(id), 24, {
		Name = "StationIcon", Size = UDim2.fromOffset(44, 42), Font = Enum.Font.SourceSans,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local label = Widgets.label(sign, caption or (if id == "Display" then "Open Sell" else stationNames[id]), 17, {
		Name = "Caption", TextColor3 = Palette.Ink, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -50, 1, 0), Font = Enum.Font.GothamBold,
	})
	marker.Parent = gui
	waypoint = marker
	-- Let a long bake or crop reach its ready cue before the sign expires.
	-- Arrival, menu choices and manual trips can still end it immediately.
	if homeGate then marker:SetAttribute("HomeGate", homeGate) end
	local lifetime = if homeGate then 90 elseif readyAt then math.clamp(readyAt - serverNow() + 15, 45, 150) else 45
	game:GetService("Debris"):AddItem(marker, lifetime)
	return marker, label
end

function BakeryUI.findStall(stall: Market.Stall)
	for _, counter in CollectionService:GetTagged(Constants.StallTag) do
		if counter:IsA("BasePart") and Market.stallId(counter, Workspace) == stall.id then
			stopReturnGuide()
			BakeryUI.close(true)
			local marker = drawWaypoint("Stall", counter, nil, stall.icon, stall.name)
			marker:SetAttribute("StallId", stall.id)
			BakeryUI.notify(stall.name, "Walk to the sign and browse for free.", stall.icon, 5)
			return
		end
	end
	BakeryUI.toast("Walk to the town square and try Find again.")
end

-- A free walk from the desk. Keep the cottage reference on the marker
-- so replacing a trip or expiring the marker also drops the reference.
function BakeryUI.findWorker(id: string)
	local worker = Workers.ById[id]
	local desk = stationPart
	if currentPanel ~= "Workers" or not worker or not state.data.workers or state.data.workers[id] ~= true
		or not desk or desk:GetAttribute("BakeryStation") ~= "Upgrades" or not inReach(desk) then return end
	local cottage = desk.Parent
	if not cottage or cottage:GetAttribute("Owner") ~= Players.LocalPlayer.UserId then return end
	pausePurchases()
	stopReturnGuide()
	BakeryUI.close(true)
	local marker = drawWaypoint("Helper", nil, nil, worker.icon, worker.name)
	marker:SetAttribute("HelperId", id)
	local home = Instance.new("ObjectValue")
	home.Name = "Cottage"
	home.Value = cottage
	home.Parent = marker
	BakeryUI.notify("Staff", worker.findHint, worker.icon, 6)
end

function BakeryUI.pointTo(id: string, target: BasePart, berryBed: number?)
	stopReturnGuide()
	BakeryUI.close(true)
	local showOne = id == "ShowOne"
	if showOne then id = "Display" end
	if berryBed then
		caseRecipe = nil
		local marker = drawWaypoint(id, target, nil, "🍓", Prompts.berryCaption(target))
		marker:SetAttribute("BerryBed", berryBed)
		BakeryUI.notify("Strawberries", "Walk to the berries.\n" .. InputHints.format("{E}"), "🍓", 6)
		return
	end
	local marker = drawWaypoint(id, target)
	if showOne then marker:SetAttribute("ShowOne", true) end
	if id == "Case" then
		local key = if InputHints.kind() == "Touch" then "Tap the top bubble" else InputHints.format("{E}")
		BakeryUI.notify("Ready!", "Walk to the glass case.\n" .. key .. " • " .. Prompts.caseAction(target), if caseRecipe == "CountryBread" then "🍞" elseif caseRecipe == "StrawberryTart" then "🥧" else "🍰", 6)
	elseif id == "Pot" and ticket and ticket.recipeId == "StrawberryTart" and not ticket.wishKey then
		caseRecipe = nil
		BakeryUI.notify("Mixing pot", "Walk to the bowl.\n" .. InputHints.format("{E}"), Prompts.stationIcon(id), 6)
	elseif id == "Display" then
		caseRecipe = nil
		local atCase = target:GetAttribute("BakeryStation") == "Case"
		local key = InputHints.format(if atCase then "{F}" else "{E}")
		local where = if atCase then "Walk to the glass case." else "Walk to the counter."
		local action = if showOne then "Open Sell, then Show 1" else "Open Sell"
		BakeryUI.notify("Open Sell", where .. "\n" .. key .. " • " .. action, Prompts.stationIcon(id), 6)
	else
		caseRecipe = nil
		BakeryUI.toast("Walk to " .. stationNames[id] .. " and use the prompt.")
	end
end

-- Directions only. Keep Sell open while the matching case streams in.
function BakeryUI.findOpenCase(openCases: {[number]: boolean}, showOne: boolean?): boolean
	local root = myRoot()
	local target = root and Constants.caseTarget(root, CollectionService:GetTagged(Constants.StationTag),
		Workspace, Players.LocalPlayer.UserId, openCases)
	if not target then
		BakeryUI.toast("Checking the cases. Try Find case again soon!")
		return false
	end
	BakeryUI.pointTo(if showOne then "ShowOne" else "Case", target)
	return true
end

-- Leave the shop with directions, even if the kitchen has not streamed in.
-- The active marker owns this trip. Replacing it cancels all pending work.
function BakeryUI.walkHome(stationId: string): boolean
	local gate = Players.LocalPlayer:GetAttribute("BakeryGate")
	if typeof(gate) ~= "CFrame" or not myRoot() then
		BakeryUI.toast("Your bakery is still loading. Try again soon!")
		return false
	end
	pausePurchases()
	stopReturnGuide()
	BakeryUI.close(true)
	caseRecipe = nil
	drawWaypoint(stationId, nil, nil, nil, nil, gate)
	BakeryUI.notify("Back to baking", "Follow the house. Look for your next picture at the gate!", "🏡", 5)
	return true
end

travelForRecipe = function(stationId: string, recipeId: string?, wishKey: number?, berryBed: number?)
	if (currentPanel == "Market" or currentPanel == "Pantry") and not recipeId
		and (stationId == "Pot" or stationId == "Garden" or stationId == "Oven") then
		return BakeryUI.walkHome(stationId)
	end
	-- Show 1 needs an open shelf like Fill, but uses the Sell prompt.
	-- Plant at the sign. Once planted, follow the same strawberries as
	-- the pot picture. The sign remains usable while the bed streams in.
	local target = if stationId == "Garden" and berryBed then myStation("Bed", true, berryBed) else nil
	if not target or target:GetAttribute("CropId") ~= "Strawberries" then
		berryBed = nil
		target = myStation(if stationId == "ShowOne" then "Case" else stationId, true)
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local owner = if stationId == "CartItem" then nil else Players.LocalPlayer.UserId
	if not target or target:GetAttribute("Owner") ~= owner
		or not root or not root:IsA("BasePart") then
		BakeryUI.toast(if stationId == "CartItem" then "The cart is still loading. Try again soon!" else "Your cottage is still loading. Try again soon!")
		return false
	end
	pausePurchases()
	if recipeId then ticket = { recipeId = recipeId, wishKey = wishKey } end
	BakeryUI.pointTo(stationId, target, berryBed)
	return true
end

-- A customer can point to a machine, never select a recipe, change the
-- current bowl or open the controls. Leave other trips and lessons intact.
function BakeryUI.orderGuide(id: string, order: ProximityPrompt, fromOven: Prompts.CounterOrder?)
	if not state or not state.data.tutorialDone or (id ~= "Pot" and id ~= "Oven") then return end
	if fromOven then
		if currentPanel ~= "Oven" or id ~= "Pot" or ticket or caseRecipe
			or Prompts.potOrder(state.data) ~= fromOven or order.Parent ~= fromOven.root then return end
	elseif panel.Visible or not order.Enabled then return end
	if waypoint and waypoint.Parent and not walkingOrder then
		if waypoint:GetAttribute("Destination") ~= id then BakeryUI.toast("Follow your arrow first.") end
		return
	end
	local target = myStation(id, true)
	if not target then
		BakeryUI.toast("Your kitchen is still loading. Try again soon!")
		return
	end
	if walkingOrder == order and waypoint and waypoint.Parent then return end
	local guest = Prompts.trackOrder(order, id)
	if not guest then return end
	if fromOven then
		pausePurchases()
		BakeryUI.close(true)
	end
	local _, label = drawWaypoint(id, target)
	walkingOrder = order
	label.Text = (if id == "Pot" then "★ " else "") .. guest.icon .. "  " .. stationNames[id]
	-- A different batch can occupy the bowl. Point to the actual batter
	-- unless the requested treat is already in one of the ovens.
	if id == "Oven" then
		local batter = state.data.pot.recipeId
		if not batter or batter == guest.id or not Recipes.ById[batter] then return end
		for _, batch in state.data.ovens do
			if batch.recipeId == guest.id then return end
		end
		label.Text = Recipes.ById[batter].icon .. "  Bake this first"
	end
end

local hud: Frame -- the top-left column: glimmer, wishes, day clock and status

-- The clock hand winds down to twelve. A full oven takes priority over
-- waiting batter, so Bake only appears when there is room to pour.
local function kitchenCue(): (string, string, number?, string?)
	local data = state.data
	local now = serverNow()
	local finish, recipe, slot, ready = ovenQueue(data, now)
	if recipe and ready > 0 then
		return recipe.icon, "Ready!", nil, "KitchenOven"
	end
	local pot = data.pot
	local mixedAt = pot.readyAt or 0
	if batterFirst(pot, firstFreeOven(), finish, ready) then
		if mixedAt <= now then return "🔥", "Bake", nil, "KitchenPot" end
		local left = mixedAt - now
		return "🥣", formatTime(left), left / Constants.MixSeconds, "KitchenPot"
	end
	if recipe then
		local left = finish - now
		local duration = Upgrades.bakeSeconds(recipe.bakeSeconds, data.upgrades, data.ovens[slot].duration)
		return recipe.icon, formatTime(left), left / duration, "KitchenOven"
	end
	if caseRecipe then
		return Recipes.ById[caseRecipe].icon, Prompts.caseAction(), nil, nil
	end
	-- A baker can leave between collecting a first treat and displaying
	-- it. Use the actual case action without equipping or stocking it.
	if data.tutorialDone and data.stats.sold == 0 and not ticket and not pot.choice
		and not next(data.showcase) and (next(data.goods) or next(data.enchanted)) then
		for _, treat in Recipes.List do
			if (data.goods[treat.id] or 0) > 0 or (data.enchanted[treat.id] or 0) > 0 then
				return "🍰", Prompts.caseAction(), nil, "Case"
			end
		end
	end
	return "🥣", "Mix", nil, nil
end

-- A brass rim, ivory face, four hour marks and a red hand. The dial uses
-- the existing HUD tick and never starts a second countdown.
local function kitchenDial(tile: Frame): (Frame, Frame)
	local function piece(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Position = UDim2.fromOffset(x, y)
		frame.Size = UDim2.fromOffset(w, h)
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = color
		frame.Parent = parent
		return frame
	end
	local rim = piece(tile, "Timer", 13, 3, 20, 20, Palette.Gilt)
	Widgets.corner(rim, 10)
	local face = piece(rim, "Enamel", 2, 2, 16, 16, Palette.Butter)
	Widgets.corner(face, 8)
	for _, point in {{7, 0}, {14, 7}, {7, 14}, {0, 7}} do
		piece(face, "Mark", point[1], point[2], 2, 2, Palette.Walnut)
	end
	local pivot = piece(face, "Pivot", 0, 0, 16, 16, Palette.Butter)
	pivot.BackgroundTransparency = 1
	piece(pivot, "Hand", 7, 2, 2, 7, Palette.Berry)
	Widgets.corner(piece(face, "Pin", 6, 6, 4, 4, Palette.Maroon), 2)
	return rim, pivot
end

-- Match the bear on Home to the sign above the visiting cub. The badge
-- shares the level display's icon space and takes no input.
local visitingPip: BasePart? = nil
local function bindFirstVisit(home: Frame, symbol: TextLabel, house: string)
	local asleep = false
	local suggested = false
	local face, eyes = Widgets.pipBadge(home, UDim2.new(0.5, -12, 0, 2))
	-- Use the free space left of the bear for the single treat on display.
	-- Keep the right side clear for the sunrise clock.
	local plate = Instance.new("Frame")
	plate.Name = "PipPlate"
	plate.Size = UDim2.fromOffset(20, 20)
	plate.Position = UDim2.fromOffset(2, 2)
	plate.BorderSizePixel = 0
	plate.Visible = false
	plate.Parent = home
	Widgets.corner(plate, 10)
	Widgets.stroke(plate, Palette.Walnut, 1)
	local treat = Widgets.label(plate, "", 16, {
		Name = "Treat", Font = Enum.Font.SourceSans, TextWrapped = false,
		Size = UDim2.fromOffset(20, 20), TextXAlignment = Enum.TextXAlignment.Center,
	})
	-- The sun rises beside the sleeping cub on the existing clock tick.
	local dawn = Instance.new("Frame")
	dawn.Name = "Dawn"
	dawn.Size = UDim2.fromOffset(18, 18)
	dawn.Position = UDim2.fromOffset(50, 2)
	dawn.BackgroundTransparency = 1
	dawn.ClipsDescendants = true
	dawn.Visible = false
	dawn.Parent = home
	local sun = Instance.new("Frame")
	sun.Name = "Sun"
	sun.BackgroundColor3 = Palette.HoneyGlaze
	sun.BorderSizePixel = 0
	sun.Size = UDim2.fromOffset(14, 14)
	Widgets.corner(sun, 7)
	sun.Parent = dawn
	local horizon = Instance.new("Frame")
	horizon.Name = "Horizon"
	horizon.BackgroundColor3 = Palette.Walnut
	horizon.BorderSizePixel = 0
	horizon.Size = UDim2.fromOffset(18, 3)
	horizon.Position = UDim2.fromOffset(0, 15)
	horizon.ZIndex = 2
	horizon.Parent = dawn
	face.Visible = false
	local marker: BillboardGui? = nil
	local function follow(root: BasePart?)
		if not root then
			if marker then marker:Destroy() end
			marker = nil
			return
		end
		if marker then
			marker.Adornee = root
			return
		end
		local sign = Instance.new("BillboardGui")
		sign.Name = "FirstVisitor"
		sign.AlwaysOnTop = true
		sign.LightInfluence = 0
		sign.StudsOffset = Vector3.new(0, 4.3, 0)
		sign.Size = UDim2.fromOffset(74, 34)
		sign.Adornee = root
		local label = Instance.new("Frame")
		label.Name = "Nameplate"
		label.Size = UDim2.fromOffset(68, 28)
		label.Position = UDim2.fromOffset(3, 3)
		label.BackgroundColor3 = Palette.Maroon
		label.BorderSizePixel = 0
		label.Parent = sign
		Widgets.label(label, "Pip", 17, {
			Name = "Name", Size = UDim2.fromOffset(34, 28), Position = UDim2.fromOffset(30, 0),
			Font = Widgets.HeadingFont, TextColor3 = Palette.Butter, TextXAlignment = Enum.TextXAlignment.Center,
		})
		Widgets.corner(label, 14)
		Widgets.stroke(label, Palette.Lantern, 2)
		Widgets.pipBadge(label, UDim2.fromOffset(6, 4))
		sign.Parent = gui
		marker = sign
	end
	return function()
		local night = Workspace:GetAttribute("IsNight") == true
		local endsAt = Workspace:GetAttribute("PhaseEndsAt")
		local clock: string? = nil
		local left: number? = nil
		if type(endsAt) == "number" then
			-- The new day deadline can replicate before the night flag clears.
			local seconds = math.max(0, math.ceil(endsAt - Workspace:GetServerTimeNow()))
			if seconds <= (if night then Constants.NightSeconds else Constants.DaySeconds) then
				left = seconds
				clock = ("%d:%02d"):format(seconds // 60, seconds % 60)
			end
		end
		local data = state and state.data
		local first = data ~= nil and data.stats.sold == 0
		local waiting = first and next(data.showcase) ~= nil
		local visitor = if first and (waiting or data.tutorialDone) then Players.LocalPlayer:GetAttribute("PipVisit") else nil
		-- A customer already walking to the case can finish after dark.
		-- The visit attribute survives streaming even when the cub is far away.
		local awake = waiting and (not night or visitor ~= nil)
		local resting = waiting and not awake
		if resting ~= asleep then
			asleep = resting
			Widgets.pipSleeping(eyes, asleep)
		end
		dawn.Visible = resting and left ~= nil
		if resting and left then
			sun.Position = UDim2.fromOffset(2, math.floor(14 * left / Constants.NightSeconds))
			if not suggested and left >= 15 and data.tutorialDone and not state.sessionOnly
				and not currentPanel and not ticket and not waypoint and not returnGuide and not caseRecipe
				and not data.pot.choice and not data.pot.recipeId and not next(data.ovens) then
				suggested = true
				BakeryUI.notify("Pip", "Pip comes at sunrise.\nTry Sell → Decorate for free!", "🍞", 6)
			end
		end
		local root: BasePart? = nil
		if type(visitor) == "string" then
			local customers = Workspace:FindFirstChild("Customers")
			local cub = customers and customers:FindFirstChild(visitor)
			if cub and cub:IsA("Model") then root = cub.PrimaryPart end
		end
		-- Empty cases can still have a live order after sunset. The usual
		-- counter compass and speech bubble handle that visit on their own.
		local counter = root ~= nil and data.tutorialDone and root:GetAttribute("BakeryStation") == "Customer"
			and root:GetAttribute("Owner") == Players.LocalPlayer.UserId and type(root:GetAttribute("CounterRound")) == "number"
		-- With multiple treats, only the server knows which Pip will pick.
		local showPlate = false
		if waiting and not counter then
			local slot, item = next(data.showcase)
			local recipe = item and Recipes.ById[item.recipeId]
			if recipe and not next(data.showcase, slot) then
				treat.Text = recipe.icon
				plate.BackgroundColor3 = if item.enchanted then Palette.Starlight else Palette.SignCream
				showPlate = true
			end
		end
		plate.Visible = showPlate
		face.Visible = waiting or counter
		symbol.Text = if waiting or counter then "" else house
		visitingPip = if waiting and not counter then root else nil
		follow(if visitingPip and not visitingPip:FindFirstChild("Order") then visitingPip else nil)
		if counter then
			clockLabel.Text = "🐻 Pip waits at the counter"
		elseif awake then
			clockLabel.Text = if visitor then "🐻 Pip pays at the case" else "☀️ Waiting for Pip"
		elseif waiting then
			clockLabel.Text = if clock then "🌙 Pip at sunrise • " .. clock else "🌙 Pip visits at sunrise"
		elseif clock then
			clockLabel.Text = if night then "🌙 Night · shop opens in " .. clock else "☀️ Day · night in " .. clock
		else
			clockLabel.Text = "..."
		end
	end
end

local refreshKitchen = function() end
-- One quiet readout. Only the stations in the world take input.
local function buildTravel(parent: Frame)
	local bar = Instance.new("Frame")
	bar.Name = "Travel"
	bar.LayoutOrder = 3
	bar.BackgroundColor3 = Palette.Butter
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromOffset(216, 42)
	Widgets.corner(bar, 14)
	Widgets.gradientStroke(bar, Palette.Lantern, Palette.PinkHeart, 1.5)
	bar.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	local function cell(name: string, order: number, icon: string, label: string): (Frame, TextLabel, TextLabel)
		local tile = Instance.new("Frame")
		tile.Name = name
		tile.LayoutOrder = order
		tile.Size = UDim2.fromOffset(72, 42)
		tile.BackgroundTransparency = 1
		tile.Parent = bar
		local symbol = Widgets.label(tile, icon, 17, {
			Name = "Icon", Font = Enum.Font.SourceSans, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(25, 2), Size = UDim2.fromOffset(22, 20),
		})
		local caption = Widgets.label(tile, label, 13, {
			Name = "Caption", Font = Widgets.HeadingFont, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(2, 23), Size = UDim2.fromOffset(68, 16),
			TextColor3 = Palette.Maroon, TextWrapped = false,
		})
		return tile, symbol, caption
	end

	local garden, gardenIcon, gardenCaption = cell("Garden", 1, "🌱", "Garden")
	local gardenBadge = Widgets.label(garden, "", 15, {
		Name = "GardenBadge", Font = Enum.Font.SourceSans, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(13, 2), Size = UDim2.fromOffset(21, 20), Visible = false,
	})
	local home, house, level = cell("Home", 2, "🏡", "Lv 1")
	local refreshClock = bindFirstVisit(home, house, "🏡")
	local kitchen, icon, caption = cell("Kitchen", 3, "🥣", "Kitchen")
	local rim, pivot = kitchenDial(kitchen)
	rim.Visible = false
	refreshKitchen = function()
		refreshClock()
		if not state then return end
		level.Text = ("Lv %d"):format(Workers.level(state.data))
		local selected = returnGuide and returnGuide.bed and state.data.pot.choice
		local crop, cue, target = gardenCue(state.data, serverNow(), if selected then Recipes.ById[selected] else nil)
		gardenIcon.Text, gardenCaption.Text = crop, cue
		gardenIcon.Position = UDim2.fromOffset(if target then 37 else 25, 2)
		gardenBadge.Visible = target ~= nil
		gardenBadge.Text = if cue == "Pick!" then "🧺" elseif cue == "Water" then "💧" else "🌱"
		gardenCaption.TextColor3 = if cue == "Pick!" then Palette.Leaf else Palette.Maroon

		local symbol, label, fraction = kitchenCue()
		caption.Text, icon.Text = label, symbol
		rim.Visible = fraction ~= nil
		pivot.Rotation = 330 * math.clamp(fraction or 0, 0, 1)
		icon.Position = UDim2.fromOffset(if fraction then 37 else 25, 2)
		caption.TextColor3 = if label == "Ready!" or label == "Bake" then Palette.Leaf else Palette.Maroon
	end
end

-- Replace the envelope illustration inside the existing dock button.
-- The ordinary list stays available via Keep, the sidebar and the well.
local function bindWishDock(button: TextButton, icon: TextLabel, caption: TextLabel)
	local function piece(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3, radius: number)
		local part = Instance.new("Frame")
		part.Name = name
		part.BorderSizePixel = 0
		part.Position = UDim2.fromOffset(x, y)
		part.Size = UDim2.fromOffset(w, h)
		part.BackgroundColor3 = color
		Widgets.corner(part, radius)
		part.Parent = parent
		return part
	end
	local paper = piece(button, "Letter", 8, 6, 30, 20, Palette.SignCream, 3)
	Widgets.stroke(paper, Palette.Gilt, 1)
	paper.Visible = false
	piece(paper, "LeftFold", 0, 6, 17, 2, Palette.Oak, 1).Rotation = 31
	piece(paper, "RightFold", 13, 6, 17, 2, Palette.Oak, 1).Rotation = -31
	local seal = piece(paper, "Wax", 8, 4, 14, 14, Palette.Maroon, 7)
	Widgets.stroke(seal, Palette.Gilt, 1)
	local check = Widgets.label(seal, "✓", 14, {
		Name = "Ready", Size = UDim2.fromScale(1, 1), Font = Enum.Font.SourceSansBold,
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Palette.Butter, TextWrapped = false,
	})
	local key: number? = nil
	refreshWishDock = function()
		key = nil
		local ready = false
		if state and not currentPanel and state.data.tutorialDone and state.data.stats.sold > 0 then
			local index, done = wishSuggestion(state.data, true)
			if index then key, ready = state.wishKeys[index], done end
		end
		paper.Visible = key ~= nil
		icon.Visible = key == nil
		check.Visible = ready
		seal.BackgroundColor3 = if ready then Palette.Leaf else Palette.Maroon
		caption.Text = if ready then "Ready!" elseif key then "Read" else "Wishes"
	end

	-- A purchase by a visitor can change the suggestion during a press.
	local pressed: {[InputObject]: number} = setmetatable({}, {__mode = "k"})
	button.InputBegan:Connect(function(input)
		pressed[input] = key or 0
	end)
	button.Activated:Connect(function(input)
		local began = pressed[input]
		pressed[input] = nil
		if os.clock() < nextPurchase or (began and began ~= (key or 0)) then return end
		if currentPanel == "Wishes" then
			BakeryUI.close()
		elseif key then
			markedWish = key
			showLetter(key)
		else
			pausePurchases()
			BakeryUI.open("Wishes")
		end
	end)
end

-- The + on the Glimmer counter and its tab in the menu. Both stay away until the first
-- loaf lesson is over, and for players who can't be offered Robux purchases.
function BakeryUI.refreshGlimmerShop()
	local open = state ~= nil and state.data.tutorialDone and #RobuxShop.packs() > 0
	local tab = tabButtons.Glimmer
	if tab then tab.Visible = open end
	local plus = (coinsLabel.Parent :: Instance):FindFirstChild("GetGlimmer") :: TextButton?
	if plus and plus.Visible ~= open then
		plus.Visible = open
		coinsLabel.Size = if open then UDim2.new(1, -28, 1, 0) else UDim2.fromScale(1, 1)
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
	wishesLabel = pill("Wishes", topRow, 3, 80)
	-- Keep the counters within the same 216px row. Rapid sales share
	-- one stamp without displacing wish or recipe notifications.
	local badge = Widgets.label(topRow, "", 17, {
		Name = "SaleStamp", LayoutOrder = 2, Size = UDim2.fromOffset(66, 32),
		BackgroundTransparency = 0, BackgroundColor3 = Palette.Maroon,
		TextColor3 = Palette.Starlight, Font = Widgets.HeadingFont,
		TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false,
		Visible = false, Active = false, Selectable = false,
	})
	Widgets.corner(badge, 16)
	Widgets.stroke(badge, Palette.Lantern, 2)
	for _, label in {badge, coinsLabel, wishesLabel} do
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = 17
		fit.Parent = label
		label.TextScaled = true
	end
	local balance = coinsLabel.Parent :: Frame
	local wishes = wishesLabel.Parent :: Frame
	local total, version = 0, 0
	function BakeryUI.saleStamp(icon: string, amount: number)
		local picture = if total > 0 then "🧺" else icon
		total += amount
		version += 1
		local current = version
		badge.Text = ("%s +%d"):format(picture, total)
		balance.Size = UDim2.fromOffset(88, 32)
		wishes.Size = UDim2.fromOffset(50, 32)
		badge.Visible = true
		task.delay(3, function()
			if current ~= version then return end
			total = 0
			badge.Visible = false
			balance.Size = UDim2.fromOffset(130, 32)
			wishes.Size = UDim2.fromOffset(80, 32)
		end)
	end

	clockLabel = pill("DayClock", hud, 2, 216)
	clockLabel.TextSize = 13
	buildTravel(hud)

	-- The whole counter is the button. The + only marks it.
	local plus = Instance.new("TextButton")
	plus.Name = "GetGlimmer"
	plus.BackgroundTransparency = 1
	plus.Text = ""
	plus.Size = UDim2.fromScale(1, 1)
	plus.ZIndex = 2
	plus.Visible = false
	local mark = Widgets.label(plus, "+", 18, {
		Name = "Mark", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 0, BackgroundColor3 = Palette.Leaf,
		TextColor3 = Palette.Butter, Font = Widgets.HeadingFont, TextXAlignment = Enum.TextXAlignment.Center,
	})
	Widgets.corner(mark, 12)
	plus.Activated:Connect(function()
		if currentPanel == "Glimmer" then BakeryUI.close() else BakeryUI.open("Glimmer") end
	end)
	plus.Parent = coinsLabel.Parent

	-- The dock: one button per menu along the bottom; the open one lights up.
	local bar = Instance.new("Frame")
	bar.Name = "Shortcuts"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -8) -- right at the bottom (held treats get their own row above, see TreatBar)
	local barCount = 0
	for _, info in PANELS do
		if not info.station and info.dock ~= false then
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
		if info.station or info.dock == false then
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
		local icon = Widgets.label(b, info.icon, 19, {
			Name = "Icon",
			Size = UDim2.new(1, 0, 0, 28),
			Position = UDim2.fromOffset(0, 2),
			Font = Enum.Font.SourceSans,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local caption = Widgets.label(b, info.short, 10, {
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
		if info.id == "Wishes" then
			bindWishDock(b, icon, caption)
		else
			b.Activated:Connect(function()
				if currentPanel == info.id then
					BakeryUI.close()
				else
					BakeryUI.open(info.id)
				end
			end)
		end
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

local refreshGuideHeader: () -> ()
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

	-- Reuse Close so the first-bake cue never takes focus or shifts
	-- the list of actions underneath a player's finger.
	local compact: boolean? = nil
	local lastHint: string? = nil
	local function fit()
		local narrow = panel.AbsoluteSize.X < 600
		local hint = Tutorial.menuHint(currentPanel)
		if narrow == compact and hint == lastHint then return end
		local resize = narrow ~= compact or (hint == nil) ~= (lastHint == nil)
		lastHint = hint
		close.Text = if hint then hint .. "  ✕" else "✕"
		if not resize then return end
		close.Size = UDim2.fromOffset(if hint then 136 else 44, 44)
		close.TextSize = if hint then 14 else 20
		close.BackgroundColor3 = if hint then Palette.Leaf else Palette.Rose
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
		tag.Visible = not narrow and not hint
		local left = if narrow then 14 else 88
		local right = if hint then 152 elseif narrow then 60 else 254
		panelTitle.TextSize = if narrow then 22 else 28
		panelTitle.Position = UDim2.fromOffset(left, if narrow then 6 else 4)
		panelTitle.Size = UDim2.new(1, -(left + right), 0, 30)
		panelSubtitle.Position = UDim2.fromOffset(left + 2, 32)
		panelSubtitle.Size = UDim2.new(1, -(left + right), 0, 16)
	end
	refreshGuideHeader = fit
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	panel:GetPropertyChangedSignal("Visible"):Connect(fit)
	panelTitle:GetPropertyChangedSignal("Text"):Connect(fit)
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
	notifyStack.Size = UDim2.fromOffset(260, 132) -- two gift cards and the 8px gap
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
local function pushNotification(title: string, message: string, icon: string, duration: number, gift: boolean?, receipt: boolean?, firstTreat: string?)
	-- The same message again within a few seconds is dropped instead of stacking up.
	local now = os.clock()
	local large = gift or receipt or firstTreat ~= nil
	-- Two beds can give identical yields. Keep both confirmed picks
	-- without caching every possible combination of crops.
	local harvest = title == "Harvest"
	if not large and not harvest then
		if recentNotes[message] and now - recentNotes[message] < 6 then return end
		recentNotes[message] = now
	end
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
	slot.Size = UDim2.new(1, 0, 0, if large then 62 else 46)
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

	if firstTreat then
		-- The same bear and five picnic stars as the visit and Sell card.
		-- Use the item and payment from this checkout, even if the baker
		-- spends Glimmer before the next snapshot arrives.
		local _, stars = stampCard(1)
		Widgets.pipBadge(card, UDim2.fromOffset(13, 7))
		Widgets.label(card, firstTreat, 23, {
			Position = UDim2.fromOffset(5, 28), Size = UDim2.fromOffset(40, 28),
			Font = Enum.Font.SourceSans, TextXAlignment = Enum.TextXAlignment.Center,
		})
		Widgets.label(card, message, 18, {
			Position = UDim2.fromOffset(52, 4), Size = UDim2.fromOffset(202, 26),
			TextColor3 = Palette.SignCream, TextWrapped = false,
		})
		Widgets.label(card, stars .. "🍪", 21, {
			Position = UDim2.fromOffset(52, 29), Size = UDim2.fromOffset(202, 28),
			TextColor3 = Palette.Starlight, Font = Enum.Font.SourceSans, TextWrapped = false,
		})
	else
		if gift then
			Widgets.giftBox(card)
		elseif receipt then
			Widgets.register(card, true)
		else
			Widgets.label(card, icon, 20, {
				Font = Enum.Font.SourceSans,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromOffset(36, 46),
			}).TextYAlignment = Enum.TextYAlignment.Center
		end
		local inset = if large then 64 else 38
		Widgets.label(card, message, if harvest then 15 else 13, {
			TextColor3 = Palette.SignCream,
			Position = UDim2.fromOffset(inset, 4),
			Size = UDim2.new(1, -inset - 8, 1, -8),
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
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

-- A station outside the camera view needs a turn cue. A screen projection
-- reverses behind the camera, so use camera-space X there instead.
local function compassDirection(camera: Camera, position: Vector3, last: number): number?
	local point, visible = camera:WorldToViewportPoint(position)
	if point.Z <= 0 then
		local x = camera.CFrame:PointToObjectSpace(position).X
		if math.abs(x) < 0.15 then return if last == 180 then 180 else 0 end
		return if x < 0 then 180 else 0
	end
	if visible then return nil end
	if point.X < 0 then return 180 end
	if point.X > camera.ViewportSize.X then return 0 end
	return if point.Y < 0 then -90 else 90
end

local function compassPosition(screen: Vector2, angle: number): UDim2
	-- Keep the icon away from the top cards, joystick, jump button and dock.
	local top = math.max(177, Tutorial.cardBottom() + 38)
	local bottom = screen.Y - 145
	if bottom < top then
		-- On short screens use a side lane clear of the centre tool belt.
		local y = math.min(screen.Y - 102, top)
		local x = if angle == 180 then 40 else screen.X - 40
		if y < top and screen.X >= 310 and Tutorial.cardBottom() > 145 then
			return UDim2.fromOffset(screen.X - 40, 84)
		end
		return UDim2.fromOffset(x, y)
	end
	if angle == 90 or angle == -90 then
		return UDim2.fromOffset(screen.X * 0.5, if angle == 90 then bottom else top)
	end
	local side = if angle == 180 then 40 else screen.X - 40
	return UDim2.fromOffset(side, math.clamp(screen.Y * 0.46, top, bottom))
end

-- Only a stocking trip can change shelves. Keep an open destination
-- stable and avoid scanning all stations on every compass tick.
local function stockingTarget(marker: BillboardGui, holder: Instance?): (BasePart?, boolean)
	local valid = holder and holder:IsA("BasePart") and holder:IsDescendantOf(Workspace)
		and holder:GetAttribute("BakeryStation") == "Case" and not holder:GetAttribute("Hidden")
		and holder:GetAttribute("Owner") == Players.LocalPlayer.UserId
	local target = if valid then holder :: BasePart else nil
	local room = if target then Constants.caseHasRoom(target) else nil
	local retry = marker:GetAttribute("CheckCaseAt")
	if not target or (not room and (not retry or os.clock() >= retry)) then
		target = myStation("Case", true)
		if not target then return nil, false end
		if marker.Adornee ~= target then marker.Adornee = target end
		room = Constants.caseHasRoom(target)
		marker:SetAttribute("CheckCaseAt", if room then nil else os.clock() + 0.5)
	elseif retry and room then
		marker:SetAttribute("CheckCaseAt", nil)
	end
	-- A full case can still open Sell so the baker can make room.
	if marker:GetAttribute("ShowOne") then return target, room ~= nil end
	local full = room == false
	if full ~= (marker:GetAttribute("CaseFull") == true) then
		marker:SetAttribute("CaseFull", full)
		local caption = marker:FindFirstChild("Caption", true)
		if caption and caption:IsA("TextLabel") then
			caption.Text = if full then "Full • View" else stationNames.Case
		end
	end
	return target, room == true
end

-- Only a matching public stall may bypass cottage ownership on the compass.
local function markedStall(marker: BillboardGui?, goal: Instance?): Market.Stall?
	if not marker or not goal or marker:GetAttribute("Destination") ~= "Stall" then return nil end
	local id = Market.stallId(goal, Workspace)
	return if id and id == marker:GetAttribute("StallId") then Market.ById[id] else nil
end

local function navigationTarget(): (BasePart?, BillboardGui?)
	local marker = waypoint
	local root = myRoot()
	if marker and marker:GetAttribute("Destination") == "Helper" then
		local home = marker:FindFirstChild("Cottage")
		local cottage = home and home:IsA("ObjectValue") and home.Value
		local id = marker:GetAttribute("HelperId")
		local owner = Players.LocalPlayer.UserId
		if root and marker.Parent and cottage and cottage:IsDescendantOf(Workspace) and cottage:GetAttribute("Owner") == owner
			and state.data.workers and state.data.workers[id] == true then
			-- The server replaces this whole folder on a new hire. Resolve
			-- only the requested helper, including while its parts stream in.
			local team = cottage:FindFirstChild("Workers")
			local helper = team and team:FindFirstChild("Worker_" .. id)
			local goal = helper and helper:FindFirstChild("Root")
			if goal and goal:IsA("BasePart") and goal:GetAttribute("Owner") == owner and goal:GetAttribute("HelperId") == id then
				if marker.Adornee ~= goal then marker.Adornee = goal end
				if marker:GetAttribute("RetryUntil") then marker:SetAttribute("RetryUntil", nil) end
				local camera = Workspace.CurrentCamera
				if (root.Position - goal.Position).Magnitude > 8 or not camera or compassDirection(camera, goal.Position, 0) then
					return goal, marker
				end
			else
				marker.Adornee = nil
				local untilTime = marker:GetAttribute("RetryUntil")
				if not untilTime then
					marker:SetAttribute("RetryUntil", os.clock() + 8)
					return nil, nil
				end
				if os.clock() < untilTime then return nil, nil end
				BakeryUI.toast("Still loading. Try Find again at Cottage Plans.")
			end
		end
		marker:Destroy()
		waypoint, walkingOrder = nil, nil
		marker = nil
	end
	if marker then
		-- Retire the directions if the shopper switches to a case, leaves
		-- or the order turns into a Serve prompt while the baker walks.
		local liveOrder = not walkingOrder or Prompts.walkingTo(walkingOrder, marker:GetAttribute("Destination"))
		local goal = if liveOrder then marker.Adornee else nil
		local canArrive = true
		local berryBed = marker:GetAttribute("BerryBed")
		if berryBed and goal then
			if goal:GetAttribute("GardenBed") ~= berryBed or goal:GetAttribute("Locked")
				or goal:GetAttribute("CropId") ~= "Strawberries" then
				goal = nil
			else
				local label = marker:FindFirstChild("Caption", true)
				local caption = Prompts.berryCaption(goal)
				if label and label:IsA("TextLabel") and label.Text ~= caption then label.Text = caption end
			end
		end
		if root and marker.Parent and (marker:GetAttribute("Destination") == "Case" or marker:GetAttribute("ShowOne")) then
			goal, canArrive = stockingTarget(marker, goal)
		end
		local stall = markedStall(marker, goal)
		if marker:GetAttribute("Destination") == "Stall" and not stall then goal = nil end
		local cart = goal and goal:GetAttribute("BakeryStation") == "CartItem"
		if cart and root and marker.Parent then
			-- A different ingredient may be closer by the time we arrive.
			goal = myStation("CartItem", true)
			if goal and marker.Adornee ~= goal then marker.Adornee = goal end
		end
		if root and marker.Parent and goal and goal:IsA("BasePart") and goal:IsDescendantOf(Workspace)
			and not goal:GetAttribute("Hidden") and (cart or stall or goal:GetAttribute("Owner") == Players.LocalPlayer.UserId) then
			local prompt = Prompts.destinationPrompt(goal, marker)
			local camera = Workspace.CurrentCamera
			if not canArrive or not prompt or not prompt.Enabled or not Prompts.isShown(prompt)
				or (root.Position - goal.Position).Magnitude > prompt.MaxActivationDistance
				or (not cart and not stall and not inReach(goal)) or not camera or compassDirection(camera, goal.Position, 0) ~= nil then
				return goal, marker
			end
		end
		marker:Destroy()
		waypoint, walkingOrder = nil, nil
	end
	if not root then return nil, nil end
	local guide, hand = Tutorial.target()
	if guide then return guide, hand end

	-- The HUD resolves the local player's visitor once per clock update.
	-- Recheck its identity in case the visit ended or streamed out meanwhile.
	local cub = visitingPip
	local model = cub and cub.Parent
	if cub and model and model:IsA("Model") and model.PrimaryPart == cub and model:IsDescendantOf(Workspace)
		and model.Name == Players.LocalPlayer:GetAttribute("PipVisit") then
		return cub, nil
	end
	return nil, nil
end

-- The station can enter view before the sign above it. Project the actual
-- raised cue using the same inset as the HUD, then reuse the compass disc.
local function clippedCue(camera: Camera, goal: BasePart, cue: BillboardGui, screen: Vector2): (number?, UDim2?)
	local anchor = camera:WorldToScreenPoint(goal.Position + cue.StudsOffsetWorldSpace)
	local w, h = cue.Size.X.Offset, cue.Size.Y.Offset
	local left = anchor.X - w / 2
	local top = anchor.Y - (cue.SizeOffset.Y + 0.5) * h
	local right, bottom = left + w, top + h
	if anchor.Z > 0 and left >= 0 and right <= screen.X and top >= 0 and bottom <= screen.Y
		and not Tutorial.covers(left, top, right, bottom)
		and not (hud and left < hud.AbsolutePosition.X + hud.AbsoluteSize.X
			and right > hud.AbsolutePosition.X and top < hud.AbsolutePosition.Y + hud.AbsoluteSize.Y) then
		return nil, nil
	end
	local prompt = Prompts.destinationPrompt(goal, cue)
	if prompt and prompt.Enabled and Prompts.isShown(prompt) then return nil, nil end
	local point = camera:WorldToScreenPoint(goal.Position)
	local minY, maxY = math.max(177, Tutorial.cardBottom() + 38), screen.Y - 145
	if minY > maxY or screen.X < 160 then
		local pos = compassPosition(screen, if point.X < screen.X / 2 then 180 else 0)
		return math.deg(math.atan2(point.Y - pos.Y.Offset, point.X - pos.X.Offset)), pos
	end
	local x = math.clamp(point.X + (if point.X < screen.X / 2 then 58 else -58), 40, screen.X - 40)
	local y = math.clamp(point.Y, minY, maxY)
	return math.deg(math.atan2(point.Y - y, point.X - x)), UDim2.fromOffset(x, y)
end

-- Coordinates are relative to the gate, with +Z toward town. The garden
-- extends farther right than the house. Leave a little room at the edges
-- so walking along the fence doesn't switch the picture on and off.
local function awayFromHome(gate: CFrame, position: Vector3, away: boolean): boolean
	local p = gate:PointToObjectSpace(position)
	local margin = if away then 0 else 8
	return p.X < -52 - margin or p.X > 65 + margin or p.Z < -76 - margin or p.Z > margin
end

local function homePointer(camera: Camera, position: Vector3, screen: Vector2, last: number): (number, UDim2)
	local turn = compassDirection(camera, position, last)
	if turn then return turn, compassPosition(screen, turn) end

	-- Place the house just above the opening, with its gold tip pointing
	-- at the gate. When space is tight, use the same safe lanes as stations.
	local point = camera:WorldToScreenPoint(position)
	local top, bottom = math.max(177, Tutorial.cardBottom() + 38), screen.Y - 145
	local x, y
	if top > bottom or screen.X < 160 then
		local side = compassPosition(screen, if point.X < screen.X / 2 then 180 else 0)
		x, y = side.X.Offset, side.Y.Offset
	else
		x = math.clamp(point.X, 40, screen.X - 40)
		y = math.clamp(point.Y - 54, top, bottom)
		if math.abs(y - point.Y) < 42 then
			x = math.clamp(point.X + (if point.X < screen.X / 2 then 58 else -58), 40, screen.X - 40)
		end
	end
	return math.deg(math.atan2(point.Y - y, point.X - x)), UDim2.fromOffset(x, y)
end

local function buildCompass()
	local disc = Instance.new("Frame")
	disc.Name = "StationCompass"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Size = UDim2.fromOffset(42, 42)
	disc.BackgroundColor3 = Palette.Butter
	disc.BorderSizePixel = 0
	disc.Visible = false
	Widgets.corner(disc, 21)
	Widgets.stroke(disc, Palette.Maroon, 3)
	disc.Parent = gui
	local arm = Instance.new("Frame")
	arm.Size = UDim2.fromScale(1, 1)
	arm.BackgroundTransparency = 1
	arm.Parent = disc
	local tip = Instance.new("Frame")
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Size = UDim2.fromOffset(14, 14)
	tip.Position = UDim2.new(1, 3, 0.5, 0)
	tip.BackgroundColor3 = Palette.Lantern
	tip.Rotation = 45
	tip.BorderSizePixel = 0
	Widgets.corner(tip, 3)
	Widgets.stroke(tip, Palette.Maroon, 3)
	tip.Parent = arm
	local icon = Widgets.label(disc, "", 23, {
		Size = UDim2.fromScale(1, 1), Font = Enum.Font.SourceSans,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local bear = Widgets.pipBadge(disc, UDim2.new(0.5, -12, 0.5, -10))
	local lastGate: CFrame? = nil
	local away = false
	-- Use the existing compass tick. Check only the selected root and
	-- wait for bag stock and the replacement prompt to agree in either order.
	local outline: Highlight? = nil
	local guestStar: TextLabel? = nil
	local function markPicture(root: Instance?)
		if guestStar then
			if root and guestStar:IsDescendantOf(root) then return end
			guestStar:Destroy()
			guestStar = nil
		end
		-- The order card can replicate after the prompt. Retry on the
		-- compass tick, then let the picture carry the local star with it.
		local card = root and root:FindFirstChild("Order")
		local picture = card and card:FindFirstChild("OrderPicture", true)
		if not picture then return end
		local star = Instance.new("TextLabel")
		star.Name = "GuestStar"
		star.Text = "★"
		star.Font = Enum.Font.GothamBold
		star.TextSize = 19
		star.TextColor3 = Palette.Starlight
		star.BackgroundColor3 = Palette.Maroon
		star.BorderSizePixel = 0
		star.Active = false
		star.Selectable = false
		star.Size = UDim2.fromOffset(24, 24)
		star.Position = UDim2.fromOffset(11, -24)
		star.ZIndex = 3
		Widgets.corner(star, 12)
		Widgets.stroke(star, Palette.Lantern, 1.5)
		star.Parent = picture
		guestStar = star
	end
	local function showGuest(serve: ProximityPrompt?)
		Prompts.markOrder(serve)
		local root = serve and serve.Parent
		local model = root and root.Parent
		markPicture(if model then root else nil)
		if not model then
			if outline then outline:Destroy() outline = nil end
			return
		end
		if not outline then
			local glow = Instance.new("Highlight")
			glow.Name = "WaitingGuest"
			glow.FillColor = Palette.Lantern
			glow.FillTransparency = 0.84
			glow.OutlineColor = Palette.Starlight
			glow.OutlineTransparency = 0
			glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			glow.Adornee = model
			glow.Parent = Workspace
			outline = glow
		elseif outline.Adornee ~= model then
			outline.Adornee = model
		end
	end
	local function readyGuest(): ProximityPrompt?
		local order = Prompts.liveCounter()
		if not order or not state or ticket or caseRecipe or returnGuide then return nil end
		local data = state.data
		if not data.tutorialDone then return nil end
		local step = if (data.goods[order.id] or 0) > 0 then "Serve"
			elseif (data.enchanted[order.id] or 0) > 0 then "Enchanted" else nil
		if not step then return nil end
		local prompt = order.root:FindFirstChild("ProximityPrompt")
		-- World enables one nearby button. Directions also work from the
		-- kitchen, before this guest is near enough to become that choice.
		if prompt and prompt:IsA("ProximityPrompt") and prompt.Parent == order.root and not order.root:GetAttribute("Hidden")
			and prompt:GetAttribute("CounterRound") == order.round
			and prompt:GetAttribute("OrderRecipe") == order.id and prompt:GetAttribute("OrderStep") == step then
			return prompt
		end
		return nil
	end
	-- Reuse the same sign and its original expiry. Only check a live route
	-- on a new snapshot or timer, or when looking up a missing station.
	local homeData: any = nil
	local homeChange = math.huge
	local function checkDestination(marker: BillboardGui, stationId: string): string
		homeData = state.data
		local id, _, cue, deadline = BakeryUI.shoppingReturn(homeData, serverNow(), stationId == "Garden")
		homeChange = deadline
		if id ~= stationId then
			marker.Adornee = nil
			marker:SetAttribute("Destination", id)
			marker:SetAttribute("RetryUntil", nil)
			marker:SetAttribute("CheckHomeAt", nil)
			local picture = marker:FindFirstChild("StationIcon", true)
			local caption = marker:FindFirstChild("Caption", true)
			if picture and picture:IsA("TextLabel") then picture.Text = Prompts.stationIcon(id) end
			if caption and caption:IsA("TextLabel") then caption.Text = stationNames[id] end
			BakeryUI.toast(cue or "🥣 Back to the mixing pot!")
		end
		return id
	end

	-- A requested return takes precedence over the passive visitor hints.
	-- Follow the gap in the fence before highlighting equipment behind it.
	local function followHome(marker: BillboardGui, gate: CFrame, camera: Camera?): boolean
		local root = myRoot()
		if not marker.Parent or panel.Visible or not root or Players.LocalPlayer:GetAttribute("BakeryGate") ~= gate then
			marker:Destroy()
			waypoint = nil
			return false
		end
		if awayFromHome(gate, root.Position, true) then
			if marker.Adornee then marker.Adornee = nil end
			if marker:GetAttribute("RetryUntil") then marker:SetAttribute("RetryUntil", nil) end
		else
			local stationId = marker:GetAttribute("Destination")
			local goal = marker.Adornee
			local now = os.clock()
			if goal and goal:IsA("BasePart") and goal:IsDescendantOf(Workspace)
				and goal:GetAttribute("BakeryStation") == stationId and not goal:GetAttribute("Hidden")
				and goal:GetAttribute("Owner") == Players.LocalPlayer.UserId then
				-- Never move a destination while the child can use its prompt.
				if (homeData == state.data and serverNow() < homeChange) or inReach(goal) then return false end
			elseif goal then
				marker.Adornee = nil
			end
			if now >= (marker:GetAttribute("CheckHomeAt") or 0) then
				stationId = checkDestination(marker, stationId)
				if marker.Adornee then return false end
				local target = myStation(stationId, true)
				if target then
					marker.Adornee = target
					marker:SetAttribute("RetryUntil", nil)
					marker:SetAttribute("CheckHomeAt", nil)
					return false
				end
				marker:SetAttribute("CheckHomeAt", now + 0.5)
				local deadline = marker:GetAttribute("RetryUntil")
				if not deadline then
					marker:SetAttribute("RetryUntil", now + 8)
					BakeryUI.toast("Your station is loading.")
				elseif now >= deadline then
					marker:Destroy()
					waypoint = nil
					BakeryUI.toast("Still loading. Try your station again soon.")
					return false
				end
			end
			-- While waiting inside, never point the baker back out of the yard.
			disc.Visible = false
			showGuest(nil)
			return true
		end
		showGuest(nil)
		disc.Visible = camera ~= nil
		if camera then
			bear.Visible = false
			icon.Text = "🏡"
			arm.Rotation, disc.Position = homePointer(camera, gate.Position, gui.AbsoluteSize, arm.Rotation)
		end
		return true
	end
	local function refresh()
		local marker = waypoint
		local gate = marker and marker:GetAttribute("HomeGate")
		if marker and gate and followHome(marker, gate, Workspace.CurrentCamera) then return end
		if not gate then homeData = nil end
		local goal, cue = navigationTarget()
		local camera = Workspace.CurrentCamera
		local guest = if not goal and not panel.Visible and camera then readyGuest() else nil
		showGuest(guest)
		if panel.Visible or not camera then
			disc.Visible = false
			return
		end
		local tracked = if guest then Prompts.liveCounter() else nil
		if tracked then
			local angle = compassDirection(camera, tracked.root.Position, arm.Rotation)
			disc.Visible = angle ~= nil
			if angle then
				bear.Visible = false
				icon.Text = tracked.icon
				arm.Rotation = angle
				disc.Position = compassPosition(gui.AbsoluteSize, angle)
			end
			return
		end
		-- Home is a last resort. Never replace a trip, tutorial, return
		-- reminder or Pip, even when that goal is already in view.
		if not goal then
			local gate = Players.LocalPlayer:GetAttribute("BakeryGate")
			local root = myRoot()
			if not root or typeof(gate) ~= "CFrame" then
				lastGate, away, disc.Visible = nil, false, false
				return
			end
			away = awayFromHome(gate, root.Position, gate == lastGate and away)
			lastGate = gate
			disc.Visible = away and not returnGuide
			if disc.Visible then
				bear.Visible = false
				icon.Text = "🏡"
				arm.Rotation, disc.Position = homePointer(camera, gate.Position, gui.AbsoluteSize, arm.Rotation)
			end
			return
		end
		local stall = markedStall(cue, goal)
		if goal:GetAttribute("Hidden")
			or (not stall and goal ~= visitingPip and goal:GetAttribute("BakeryStation") ~= "CartItem"
				and goal:GetAttribute("Owner") ~= Players.LocalPlayer.UserId) then
			disc.Visible = false
			return
		end
		local angle = compassDirection(camera, goal.Position, arm.Rotation)
		local compact: UDim2? = nil
		if not angle and cue then
			angle, compact = clippedCue(camera, goal, cue, gui.AbsoluteSize)
		end
		if cue and cue == waypoint then cue.Enabled = compact == nil end
		disc.Visible = angle ~= nil
		if angle == nil then return end
		bear.Visible = goal == visitingPip
		local destination = cue and cue:GetAttribute("Destination")
		icon.Text = if bear.Visible then ""
			elseif stall then stall.icon
			elseif cue and cue:GetAttribute("BerryBed") then "🍓"
			elseif cue and destination == "Helper" then Workers.ById[cue:GetAttribute("HelperId")].icon
			else Prompts.stationIcon(destination or goal:GetAttribute("BakeryStation"))
		arm.Rotation = angle
		disc.Position = compact or compassPosition(gui.AbsoluteSize, angle)
	end
	task.spawn(function()
		while gui.Parent do
			refresh()
			task.wait(0.1)
		end
		showGuest(nil)
	end)
end

local welcomed = false

-- A finished bake takes priority over a new batch. For a selected
-- recipe only suggest crops still missing from the bowl and shelf.
local function returnStep(): (string?, string, string, string, number?)
	local data = state.data
	local icon, label, _, taskId = kitchenCue()
	if taskId == "Case" then
		local key = if InputHints.kind() == "Touch" then "Tap the top bubble" else InputHints.format("{E}")
		return "Case", "Case • " .. label, "Walk to your glass case.\n" .. key .. " • " .. label, icon, nil
	elseif taskId then
		if label == "Ready!" then
			return "Oven", "Oven • Collect", "Walk to your oven to take out your treats.", icon, nil
		elseif label == "Bake" then
			return "Oven", "Oven • Bake", "Walk to your oven to bake.", icon, nil
		elseif taskId == "KitchenPot" then
			return "Oven", "Oven • Mixing", "Mixing! Walk to your oven.", icon, nil
		end
		return "Oven", "Oven • Baking", "Still baking! Watch your oven timer.", icon, nil
	end
	local recipe = if data.pot.choice then Recipes.ById[data.pot.choice] else nil
	local crop, cue, _, bed = gardenCue(data, serverNow(), recipe)
	if cue == "Pick!" then
		return "Garden", "Garden • Pick", "Walk to the marked plant to pick it!", crop, bed
	elseif cue == "Water" then
		return "Garden", "Garden • Water", "Walk to the marked plant to water it.", crop, bed
	elseif bed then
		return "Garden", "Garden • " .. cue, "Still growing! Watch the garden timer.", crop, bed
	elseif recipe then
		return "Pot", "Mixing pot", "Walk to your pot to finish your recipe.", recipe.icon, nil
	end
	return nil, "", "Walk to your mixing pot to begin.", icon, nil
end

-- A snapshot can arrive before the character or station. Retry on the
-- existing clock tick, then update only the label as the timer finishes.
local function refreshReturnGuide()
	local guide = returnGuide
	if not guide then return end
	local data = state.data
	if currentPanel or ticket or waypoint ~= guide.marker or state.sessionOnly or not data.tutorialDone
		or (data.stats.sold == 0 and next(data.showcase)) then
		stopReturnGuide()
		return
	end
	local id, caption, _, icon, bed = returnStep()
	local plot = bed and data.garden[tostring(bed)]
	if not id or id ~= guide.id or bed ~= guide.bed or (plot and plot.cropId ~= guide.cropId) then
		stopReturnGuide()
		return
	end
	if not guide.marker then
		if os.clock() >= guide.untilTime then stopReturnGuide() return end
		-- The garden sign can harvest a different ripe crop. A bed
		-- prompt operates only on the plant shown in the reminder.
		local target = myStation(if bed then "Bed" else id, true, bed)
		if not target then return end
		local readyAt = if plot then plot.readyAt
			elseif id == "Oven" and next(data.ovens) then ovenQueue(data, serverNow()) else nil
		guide.marker, guide.label = drawWaypoint(id, target, readyAt, if bed then icon else nil)
	end
	local label = guide.label
	if label and label.Text ~= caption and not (id == "Case" and guide.marker and guide.marker:GetAttribute("CaseFull")) then
		label.TextSize = 16
		label.Text = caption
	end
end

local function welcome()
	if welcomed then
		if returnGuide then refreshReturnGuide() end
		return
	end
	if not state then return end
	welcomed = true
	if state.sessionOnly then
		BakeryUI.notify("Bakery", "Play only. Progress won't save. Try rejoining later.", "⚠️", 12)
		return
	end
	local data = state.data
	if not data.tutorialDone or currentPanel or ticket or waypoint
		or (data.stats.sold == 0 and next(data.showcase)) then return end
	local id, _, hint, icon, bed = returnStep()
	if id then
		local cropId = if bed then data.garden[tostring(bed)].cropId else nil
		returnGuide = {id = id, bed = bed, cropId = cropId, untilTime = os.clock() + 12}
		refreshReturnGuide()
	end
	BakeryUI.notify("Welcome home", hint, icon, 6)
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
	TreatBar.start(gui, panel)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	buildCompass()
	-- Tabs that say "press E" switch to "press X" or "tap its bubble" with the input.
	InputHints.changed:Connect(render)
	RobuxShop.onPrice(function()
		if currentPanel then render() end
	end)
	UserInputService.WindowFocusReleased:Connect(KitchenCard.resetHolds)
	UserInputService.GamepadDisconnected:Connect(KitchenCard.resetHolds)

	-- Keep timers ticking while a timed tab is open, and the day clock running.
	task.spawn(function()
		while true do
			task.wait(0.5)
			refreshKitchen()
			BakeryUI.refreshGlimmerShop()
			if returnGuide then refreshReturnGuide() end
			if currentPanel and state then
				refreshGuideHeader()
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

-- The HUD column (glimmer, wishes, clock, status), so the tutorial can keep clear of it.
function BakeryUI.window(): GuiObject
	return panel
end

function BakeryUI.hud(): GuiObject
	return hud
end

-- The case cue follows the equipped treat until the server confirms
-- stocking, the tart leaves the bag, or another batch starts.
local function updateGuidedCase(data: any)
	local id = caseRecipe
	if not id then return end
	if not data.goods[id] and not data.enchanted[id] then
		caseRecipe = nil
		for _, item in data.showcase do
			if item.recipeId == id then
				local name = if id == Recipes.StarterId then "Bread" else "Tart"
				local night = Workspace:GetAttribute("IsNight") == true
				local hint = if night then name .. " on display!\nShop opens at sunrise."
					else "Visitors can buy your " .. name:lower() .. " here."
				BakeryUI.notify("On display!", hint, Recipes.ById[id].icon, 5)
				break
			end
		end
	elseif data.pot.choice or data.pot.recipeId or next(data.ovens) then
		caseRecipe = nil
	end
	if not caseRecipe and waypoint then waypoint:Destroy() waypoint, walkingOrder = nil, nil end
end

local function guideCase(id: string)
	caseRecipe = id
	if not travelForRecipe("Case") then caseRecipe = nil end
end

local function guideTart(snapshot: any)
	local data = snapshot.data
	-- A letter for several tarts can strand a baker with only
	-- one tart and too little Glimmer for the next batch.
	local readyKey: number? = nil
	for i, wish in data.wishes do
		if wish.recipeId == "StrawberryTart" and wish.amount >= 1
			and wishStock(data, wish.recipeId, wish.amount) == wish.amount then
			readyKey = snapshot.wishKeys[i]
			break
		end
	end
	if readyKey then
		markedWish = readyKey
		showLetter(readyKey)
	else
		guideCase("StrawberryTart")
	end
end

-- The first sale can land behind a menu or before the guide finishes.
-- Re-read the same suggestion as the dock once the baker can see it.
local firstLetterDue = false
local function suggestFirstLetter(): boolean
	if not firstLetterDue or not state then return false end
	local data = state.data
	if currentPanel == "Wishes" or data.stats.wishes ~= 0 or data.stats.sold == 0 then
		firstLetterDue = false
		return false
	end
	if currentPanel or not data.tutorialDone then return false end
	firstLetterDue = false
	if ticket or caseRecipe or data.pot.recipeId or data.pot.choice or next(data.ovens) then return false end
	local index, ready = wishSuggestion(data, true)
	if not index then return false end
	local wish = data.wishes[index]
	local text = if ready then "Your gift is ready! Open the letter."
		elseif wish.customerId == "Wren" then "Choose Read for Granny Wren!"
		else "Choose Read to help a friend!"
	BakeryUI.notify("Wishes", text, "💌", 6)
	return true
end

function BakeryUI.setState(snapshot: any)
	-- Only a confirmed idle-to-empty change releases the matching reminder.
	-- Pouring finished batter can also empty the pot and must keep its guide.
	if state and state.data.pot.choice and not state.data.pot.recipeId
		and not snapshot.data.pot.choice and not snapshot.data.pot.recipeId then
		if ticket and not ticket.guidedMix and not ticket.wrenMix and ticket.recipeId == state.data.pot.choice then
			ticket = nil
		end
		pausePurchases()
	end
	-- The guide is behind the window. Reveal the oven hand only when
	-- the server confirms a new mix, never on a tap or a rejected request.
	local followOven = currentPanel == "Pot" and state and snapshot.data.pot.recipeId == Recipes.StarterId
		and state.data.pot.choice == Recipes.StarterId and firstLoafBasket(state.data) ~= nil
	-- A stale reply or a rejected tap must leave the current action visible.
	local tracked = ticket and ticket.wrenMix
	local tripActive = ticket and ticket.guidedMix
	local data = snapshot.data
	local choice = state and state.data.pot.choice
	local beforeTrip = choice and firstTartBasket(state.data)
	local beforeTart = choice == "StrawberryTart" and beforeTrip
	local choseBread = currentPanel == "Pot" and beforeTart and data.pot.choice == Recipes.StarterId
		and not data.pot.recipeId
	local mixedTrip = currentPanel == "Pot" and beforeTrip and #beforeTrip.crops == 0
		and data.pot.recipeId == choice and (data.pot.batches or 1) == 1
	-- The world harvest prompt bypasses the garden panel. Only redirect
	-- when this pick supplied the last missing berries for the chosen tart.
	local pickedBerries = not currentPanel and beforeTart and #beforeTart.crops > 0
		and data.pot.choice == "StrawberryTart" and firstTartBasket(data)
		and (data.ingredients.Strawberries or 0) >= Recipes.ById.StrawberryTart.ingredients.Strawberries
	local collectedId = if tripActive and ticket then ticket.recipeId else Recipes.StarterId
	local collected = state and (currentPanel == "Oven" or ((tracked or tripActive) and not currentPanel))
		and state.data.ovens["1"] and not snapshot.data.ovens["1"] and firstOvenLesson(state.data)
		and snapshot.data.stats.baked > state.data.stats.baked
		and (data.goods[collectedId] or data.enchanted[collectedId])
	local firstBatch = ticket == nil
	local watchShop = currentPanel == "Display" and state and state.data.tutorialDone == false
		and not patternDraft and not saleDraft and state.data.stats.sold == 0
		and not next(state.data.showcase) and next(snapshot.data.showcase)
	local learnedTart = currentPanel == "Recipes" and bookPage == "StrawberryTart"
		and data.stats.wishes == 1 and state and not state.data.recipes.StrawberryTart and data.recipes.StrawberryTart
	local firstGift = currentPanel == "Wishes" and state and state.data.stats.wishes == 0
		and snapshot.data.stats.wishes == 1 and not snapshot.data.recipes.StrawberryTart
		and (not reading or not table.find(snapshot.wishKeys, reading))
	local oldLevel = if state then Workers.level(state.data) else nil
	local finishedGuide = state and not state.data.tutorialDone and snapshot.data.tutorialDone
	local previous = if state then state.data.stats.sold else nil
	if state and (state.data.pot.choice ~= snapshot.data.pot.choice or state.data.pot.recipeId ~= snapshot.data.pot.recipeId) then
		previewRecipe = nil
		if currentPanel == "Pot" then content.CanvasPosition = Vector2.zero end
	end
	updateTray(if state then state.data else nil, snapshot.data)
	local wasEmpty = state and not choice
	state = snapshot
	-- The reply may take longer than the original tap guard. Protect
	-- the newly displayed action once, not on every snapshot.
	if currentPanel == "Pot" and wasEmpty and
		((data.pot.choice == Recipes.StarterId and firstLoafBasket(data))
		or (data.pot.choice == "StrawberryTart" and firstTartBasket(data))) then
		pausePurchases()
	end
	if caseRecipe then updateGuidedCase(data) end
	if choseBread and ticket then
		ticket.recipeId, ticket.breadFirst = Recipes.StarterId, true
		pausePurchases()
	end
	if mixedTrip and ticket then ticket.guidedMix = true end
	syncTicket(snapshot)
	if mixedTrip and ticket then
		if firstOvenLesson(data) then travelForRecipe("Oven") else ticket = nil end
	elseif pickedBerries then
		travelForRecipe("Pot")
	elseif tripActive then
		if not firstOvenLesson(data) then ticket = nil end
		if collected and not data.pot.recipeId and not next(data.ovens) then
			if collectedId == Recipes.StarterId then
				retryAtBake = data.stats.baked
				guideCase(collectedId)
			else
				guideTart(snapshot)
			end
		end
	elseif followOven and ticket and wrenTrip(snapshot) then
		ticket.wrenMix = true
		travelForRecipe("Oven")
	elseif tracked and ticket then
		-- A new task or a missing batch ends the shortcut. An ordinary
		-- ticket can still guide the player through the full controls.
		if not wrenTrip(snapshot) or not firstOvenLesson(snapshot.data) then ticket.wrenMix = nil end
		if collected and ticket.wishKey and snapshot.data.stats.wishes == 0
			and not snapshot.data.pot.recipeId and not next(snapshot.data.ovens) then
			markedWish = ticket.wishKey
			showLetter(markedWish) -- reading is free, Give is a separate action
		end
	elseif (firstBatch and (followOven or collected)) or watchShop then
		BakeryUI.close(true)
	end
	if (previous == 0 or (previous == nil and not data.tutorialDone)) and data.stats.sold > 0 then
		firstLetterDue = true
	end
	local suggestedWish = suggestFirstLetter()
	if retryAtBake and data.stats.baked == retryAtBake and previous and data.stats.sold > previous
		and not next(data.showcase) and not currentPanel and not ticket then
		BakeryUI.notify("Recipes", "Open Recipes to try your tart again!", "🍓", 6)
	end
	if previous and previous < STAMP_GOAL and state.data.stats.sold >= STAMP_GOAL then
		BakeryUI.notify("Pip", "You got my Pawprint Cookie recipe! Open Sell to try it.", "🐾", 6)
	end
	refreshKitchen()
	if oldLevel and oldLevel < Workers.HireLevel and Workers.level(data) >= Workers.HireLevel then
		local helper = Workers.cheapestAvailable(data)
		local price = Upgrades.costFor("HireTeam", data.upgrades.HireTeam or 0)
		if helper then
			local hint = if price then ("%d to open + %d for %s"):format(price, helper.price, helper.name)
				else ("Meet %s in Staff for free!"):format(helper.name)
			BakeryUI.notify("Hiring", ("Level %d! Cottage Plans\n%s"):format(Workers.level(data), hint), helper.icon, 9)
		end
	end
	if finishedGuide and not suggestedWish and not currentPanel and not next(state.data.ovens) and not state.data.pot.recipeId
		and not next(state.data.goods) and not next(state.data.enchanted)
		and (state.data.stats.sold > 0 or not next(state.data.showcase)) then
		BakeryUI.notify("Kitchen", "Walk to your mixing pot to begin.", "🥣", 6)
	end
	render()
	-- The player may be reading a letter or ingredients when the reply arrives.
	-- Reveal the next step once, with focus on a safe button.
	if (learnedTart and currentPanel == "Recipes") or (firstGift and currentPanel == "Wishes") then
		local safe = content:FindFirstChild(if learnedTart then "Book_Back" else "WishPreview", true)
		if safe and safe:IsA("TextButton") then
			content.CanvasPosition = Vector2.zero
			if InputHints.kind() == "Gamepad" then GuiService.SelectedObject = safe end
		end
	end
	welcome()
end

function BakeryUI.open(panelId: string, caseIndex: number?)
	if not renderers[panelId] then
		return
	end
	if not state then
		BakeryUI.toast("Your cottage is still loading.")
		return
	end
	if returnGuide then stopReturnGuide() end
	-- A locked door opens its own room. Furnish keeps the desk as the
	-- active station, even when both doors have been removed.
	local route = if panelId == "Shop" and currentPanel == "Upgrades" then "Upgrades" else panelId
	local target = if stationNames[route] then myStation(route) else nil
	-- A sidebar or bottom-bar tap away from a visible door should always
	-- point to the permanent desk, including after the last room unlocks.
	if route == "Shop" and (not target or not inReach(target)) then
		route = "Upgrades"
		target = myStation(route)
	end
	if stationNames[route] then
		if not target then BakeryUI.toast("Your cottage is still loading.") return end
		if not inReach(target) then BakeryUI.pointTo(route, target) return end
		if waypoint then waypoint:Destroy() waypoint, walkingOrder = nil, nil end
	end
	if waypoint and waypoint.Parent and waypoint:GetAttribute("HomeGate") then
		waypoint:Destroy()
		waypoint = nil
	end
	if panelId == "Market" then
		marketStall = nearbyStall()
		if waypoint and waypoint:GetAttribute("Destination") == "Stall" then waypoint:Destroy() waypoint = nil end
	end
	local wasOpen = panel.Visible
	local changed = currentPanel ~= panelId
	if changed and currentPanel == "Oven" then KitchenCard.resetHolds() end
	if changed or not wasOpen then
		staffLead = if panelId == "Workers" and Workers.canHire(state.data) then Workers.cheapestAvailable(state.data) else nil
	end
	teamPreview = nil
	if panelId ~= "Pot" then manualPot, guideQuote = false, nil end
	if panelId ~= "Oven" then manualOven = false end
	if panelId ~= "Garden" then gardenBedOffer, gardenAction, manualGarden = nil, nil, false end
	gardenFromHud, gardenLead = panelId == "Garden" and ticket == nil, nil
	if panelId ~= "Recipes" then bookPage, bookAction = nil, nil end
	-- Internal redraws (All controls, patterns, receipts) keep the same case.
	if panelId ~= "Display" then
		patternDraft, saleDraft, displayView = nil, nil, {manual = false}
	elseif changed or not wasOpen or caseIndex ~= nil then
		-- Menu shortcuts have no prompt ID. Use the closest owned station
		-- already checked above, unless the counter explicitly sent zero.
		if caseIndex == nil and target and target:GetAttribute("BakeryStation") == "Case" then
			caseIndex = target:GetAttribute("CaseIndex") :: number?
		end
		local pick = displayView.pick
		displayView = {manual = false, caseIndex = if caseIndex and caseIndex > 0 then caseIndex else nil}
		if pick and displayView.caseIndex and os.clock() <= pick.untilTime then
			displayView.pick = pick
			content.CanvasPosition = Vector2.zero
		end
	end
	if changed then previewRecipe = nil end
	if panelId ~= "Pot" and panelId ~= "Oven" and panelId ~= "Garden"
		and panelId ~= "Pantry" and panelId ~= "Market" then ticket = nil end
	if panelId ~= "Wishes" then
		markedWish, reading, packed, passCheck, goldCheck, boxQuote = nil, nil, 0, nil, nil, nil
	else
		firstLetterDue = false
	end
	currentPanel = panelId
	stationPart = target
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
		if panelId == "Display" and displayView.pick and not patternDraft and not saleDraft then
			local focus = content:FindFirstChild("CaseHelp", true) or content:FindFirstChild("Fresh_Plate")
			GuiService.SelectedObject = if focus and focus:IsA("GuiObject") and focus.Selectable then focus else closeButton
			return
		end
		if panelId == "Workers" or panelId == "Upgrades" then
			-- Only a free introduction, price preview or navigation link can lead.
			local lead = staffLead
			local name = if panelId == "Upgrades" then "Meet_HireTeam" elseif lead then "Meet_" .. lead.id else "Team_Plans"
			local focus = content:FindFirstChild(name, true)
				or content:FindFirstChild(if panelId == "Upgrades" then "Team_Staff" else "Team_Plans", true)
			GuiService.SelectedObject = if focus and focus:IsA("TextButton") and focus.Selectable then focus else closeButton
			return
		end
		if panelId == "Pot" then
			local focus = content:FindFirstChild("LessonRoute") or content:FindFirstChild("PictureCost") or content:FindFirstChild("PicturePick") or content:FindFirstChild("KitchenMix")
			if focus and focus:IsA("GuiObject") and focus.Selectable then
				GuiService.SelectedObject = focus
				return
			end
		end
		if panelId == "Garden" then
			GuiService.SelectedObject = gardenFocus(nil)
			return
		end
		if panelId == "Oven" then
			-- An empty oven must not put the first A press on an upgrade.
			GuiService.SelectedObject = kitchenFocus(ovenLead or "KitchenPot")
			return
		end
		-- Never start on a button that costs Robux.
		if panelId == "Glimmer" then
			GuiService.SelectedObject = closeButton
			return
		end
		local first: GuiObject = closeButton
		local bestOrder = math.huge
		for _, d in content:GetDescendants() do
			if d:IsA("TextButton") and d.Selectable and d.Visible then
				if panelId == "Shop" and not d.Name:match("^Plan_") then continue end
				if d.Name == "CaseHelp" or d.Name:sub(1, 11) == "Fresh_First"
					or d.Name == "Book_Back" or d.Name == "NextPattern" or d.Name:sub(1,12) == "Letter_Keep_" then
					first = d
					break
				end
				local row = d:FindFirstAncestorWhichIsA("Frame")
				local holder = row and row.Parent
				local order = if holder and holder:IsA("Frame") then holder.LayoutOrder else 0
				-- The nested plate and Quick picks can tie. Prefer the large
				-- free Pick button, keeping earlier ticket and oven rows first.
				if order < bestOrder or (order == bestOrder and d.Name == "PicturePick" and state and not state.data.pot.choice) then
					first, bestOrder = d, order
				end
			end
		end
		GuiService.SelectedObject = first
	end
end

function BakeryUI.openGarden(showBed: boolean)
	gardenBedOffer = if showBed and state then {bed = Upgrades.gardenBedCount(state.data.upgrades) + 1, showPrice = true} else nil
	pausePurchases()
	BakeryUI.open("Garden")
	if showBed and currentPanel == "Garden" then
		-- A second prompt press must not land on a purchase or a seed.
		if InputHints.kind() == "Gamepad" then GuiService.SelectedObject = closeButton end
		content.CanvasPosition = Vector2.zero
	end
end

function BakeryUI.openPantry(ingredientId: string)
	local item = Ingredients.ById[ingredientId]
	if not item or item.source ~= "Pantry" or currentPanel == "Pantry" or not state or not atCart() then return end
	if waypoint then waypoint:Destroy() waypoint, walkingOrder = nil, nil end
	cartFirst = ingredientId
	table.clear(cartEnabled)
	cartRecipeId = shoppingRecipe(state.data)
	shopAll = false
	pausePurchases()
	BakeryUI.open("Pantry")
end

function BakeryUI.openMarket(_stallId: string?)
	pausePurchases()
	BakeryUI.open("Market")
end

-- A child can dismiss a timer and use the physical bed or oven prompt
-- when ready. Keep this reminder only during the guided tart activity.
local function waitingForTart(): boolean
	if not ticket or not state then return false end
	local data = state.data
	if currentPanel == "Oven" then
		return not manualOven and ticket.guidedMix == true and firstOvenLesson(data)
	end
	return currentPanel == "Garden" and next(data.garden) ~= nil
		and firstBerryPatch(data) and firstTartBasket(data) ~= nil
end

function BakeryUI.close(walking: boolean?)
	if currentPanel == "Display" and not walking and not saleDraft and not patternDraft then
		BakeryUI.revealPlate()
	end
	if currentPanel == "Oven" then KitchenCard.resetHolds() end
	teamPreview = nil
	stopStirring()
	if not walking and not waitingForTart() then ticket = nil end
	manualPot, manualOven, guideQuote = false, false, nil
	markedWish, previewRecipe = nil, nil
	reading, packed, passCheck, goldCheck, boxQuote = nil, 0, nil, nil, nil
	bookPage, bookAction = nil, nil
	patternDraft, saleDraft, displayView = nil, nil, {manual = false}
	currentPanel = nil
	gardenFromHud, gardenLead, gardenBedOffer = false, nil, nil
	manualGarden, gardenAction = false, nil
	stationPart = nil
	panel.Visible = false
	moveMarker(nil)
	refreshWishDock()
	if walking then firstLetterDue = false elseif firstLetterDue then suggestFirstLetter() end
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
		local part = stationPart
		if (part and not inReach(part)) or (currentPanel == "Pantry" and not atCart()) then
			-- Leaving Sell on foot also reveals a first sale behind the editor.
			BakeryUI.close(currentPanel ~= "Display")
		end
	end
end)


function BakeryUI.firstSale(message: string, firstTreat: string)
	pushNotification("Pip", message, "", 6, false, false, firstTreat)
end

function BakeryUI.harvest(message: string)
	pushNotification("Harvest", message, "🧺", 4)
end

function BakeryUI.receipt(message: string)
	pushNotification("Shop", message, "", 4, false, true)
end

function BakeryUI.wishThanks(message: string)
	pushNotification("Wishes", message, "", 4.5, true)
end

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
