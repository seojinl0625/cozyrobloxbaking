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
local TreatBar = require(script.Parent.Parent:WaitForChild("TreatBar"))

type Request = (action: string, a: any?, b: any?) -> ()

local PANELS = {
	{ id = "Pantry", title = "Peddler's Cart", icon = "🧺", short = "Cart" },
	{ id = "Garden", title = "Enchanted Garden", icon = "🌱", short = "Garden" },
	{ id = "Pot", title = "Mixing Pot", icon = "🥣", short = "Mix" },
	{ id = "Oven", title = "Clay Ovens", icon = "🔥", short = "Bake" },
	{ id = "Display", title = "Shop Window", icon = "🍰", short = "Sell" },
	{ id = "Wishes", title = "Wishing Well", icon = "💌", short = "Wishes" },
	{ id = "Recipes", title = "Recipe Spellbook", icon = "📖", short = "Recipes" },
	{ id = "Upgrades", title = "Cottage Plans", icon = "🏡", short = "Upgrades" },
	{ id = "Shop", title = "Furniture & Rooms", icon = "🛋️", short = "Furnish" },
	{ id = "Workers", title = "Shop Helpers", icon = "🍳", short = "Staff" },
	{ id = "Market", title = "Town Market", icon = "🎪", short = "Market" },
}

local CURRENCY = Constants.CurrencyIcon
local ENCHANTED = Constants.EnchantedIcon

local BakeryUI = {}

local state: any = nil
local clockOffset = 0 -- server os.time() minus local os.clock()
local currentPanel: string? = nil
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

local function canBake(recipe: Recipes.Recipe): boolean
	for id, amount in recipe.ingredients do
		if (state.data.ingredients[id] or 0) < amount then
			return false
		end
	end
	return true
end

local function clearContent()
	for _, child in content:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

-- Panels -----------------------------------------------------------------------

local renderers: { [string]: () -> () } = {}

local function note(order: number, text: string)
	Widgets.label(content, text, 14, {
		LayoutOrder = order,
		Font = Enum.Font.SourceSansItalic,
		TextColor3 = Palette.Walnut,
		Size = UDim2.new(1, -24, 0, 18),
	})
end

local function heading(order: number, text: string)
	Widgets.label(content, text, 16, {
		LayoutOrder = order,
		Font = Widgets.HeadingFont,
		Size = UDim2.new(1, -16, 0, 22),
	})
end

local function smallButton(row: Frame, text: string, enabled: boolean, rightOffset: number, onClick: () -> ())
	local b = Widgets.button(row, text, enabled, onClick)
	b.Size = UDim2.fromOffset(34, 30)
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -rightOffset, 0.5, 0)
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
		smallButton(row, "x5", data.coins >= price * 5, 112, function()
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
				Widgets.row(content, order, crop.icon, ("Bed %d"):format(bed), ("Growing %s  ·  %s left"):format(crop.name, formatTime(remaining)), nil, false, nil)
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
		Widgets.row(content, order, "🥣", ("Stirring %s%s batter"):format(batchText, recipe.name), ("The spoon is stirring by itself  ·  %s left"):format(formatTime(remaining)), nil, false, nil, recipe.glow)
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

function renderers.Pot()
	local data = state.data
	local potBusy = data.pot.recipeId ~= nil
	potRow(0, firstFreeOven())
	heading(1, if potBusy then "Mix the next batch once the pot is free:" else "Pick a recipe to mix:")
	local size = Upgrades.potBatches(data.upgrades)
	note(2, if size > 1
		then ("Your pot mixes up to %d batches at once; each batch fills one oven."):format(size)
		else "Step 1: mix batter here.  Step 2: bake it in your clay oven.")

	local order = 2
	for _, recipe in Recipes.List do
		if data.recipes[recipe.id] then
			order += 1
			Widgets.row(
				content,
				order,
				recipe.icon,
				recipe.name,
				("%s  ·  bakes in %s"):format(ingredientList(recipe.ingredients), formatTime(Upgrades.bakeSeconds(recipe.bakeSeconds, data.upgrades))),
				"Mix",
				not potBusy and canBake(recipe),
				function()
					request("StartMix", recipe.id)
				end,
				recipe.glow
			)
		end
	end
	order += 1
	note(order, "Missing something? The peddler sells basics and the garden grows the magic.")
	order += 1
	expandRow(order, "PotSize", ("More mixing space: your pot holds %d batch%s"):format(size, if size == 1 then "" else "es"))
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
				Widgets.row(content, order, recipe.icon, name, ("Baking %s  ·  %s left"):format(recipe.name, formatTime(remaining)), nil, false, nil)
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
		Widgets.row(content, order, "🥣", "Mix some batter", "Open your mixing pot", "Open", true, function()
			BakeryUI.open("Pot")
		end)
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
	note(order, "Stock a case (or press E at it) and visitors pick a treat themselves, then pay.")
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
		smallButton(row, "↩", filled > 0, 112, function()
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
			smallButton(row, "✕", true, 112, function()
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
	local left = math.floor(Market.restockIn(now))
	heading(0, ("Restocks in %d:%02d"):format(left // 60, left % 60))
	note(1, "Walk up to a stall and press E to buy from it. ⭐ marks a limited edition.")
	local order = 2
	local stalls = table.clone(Market.Stalls)
	if marketStall then
		table.sort(stalls, function(a, b)
			return a.id == marketStall and b.id ~= marketStall
		end)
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
local sidebar: ScrollingFrame
local windowScale: UIScale
local panelSubtitle: TextLabel
local notifyStack: Frame
local compact = false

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

-- Highlight the selected tab and grow its little gilt marker.
local function moveMarker(panelId: string)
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
		clearContent()
		renderers[currentPanel]()
		content.CanvasPosition = scroll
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

local function buildTravel()
	local bar = Instance.new("Frame")
	bar.Name = "Travel"
	bar.BackgroundTransparency = 1
	-- In its own ScreenGui that ignores the top bar inset, so the buttons sit right at
	-- the top of the screen, centred between Roblox's own menu buttons.
	local topGui = Instance.new("ScreenGui")
	topGui.Name = "CozyTravel"
	topGui.ResetOnSpawn = false
	topGui.IgnoreGuiInset = true
	topGui.DisplayOrder = 2
	topGui.Parent = gui.Parent
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 10)
	bar.Size = UDim2.fromOffset(0, 30)
	bar.AutomaticSize = Enum.AutomaticSize.X
	bar.Parent = topGui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = bar
	for i, place in TRAVEL do
		local b = Instance.new("TextButton")
		b.Name = place.label
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(84, 30)
		b.BackgroundColor3 = if i == 1 then Palette.Sage else Palette.Butter
		b.Font = Widgets.HeadingFont
		b.TextSize = 14
		b.TextColor3 = if i == 1 then Palette.Butter else Palette.Ink
		b.Text = ("%s %s"):format(place.icon, place.label)
		b.AutoButtonColor = true
		Widgets.corner(b, 15)
		Widgets.gradientStroke(b, Palette.Gilt, Palette.Rose, 1.5)
		b.Activated:Connect(function()
			teleportTo(place.go())
		end)
		b.Parent = bar
	end
end

local function buildHud()
	local function pill(name: string, x: number, width: number, y: number?): TextLabel
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Size = UDim2.fromOffset(width, 32)
		frame.Position = UDim2.fromOffset(x, y or 8)
		frame.BackgroundColor3 = Palette.Butter
		Widgets.corner(frame, 16)
		Widgets.gradientStroke(frame, Palette.Gilt, Palette.Rose, 1.5)
		frame.Parent = gui
		return Widgets.label(frame, "...", 17, {
			Size = UDim2.fromScale(1, 1),
			Font = Widgets.HeadingFont,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	end
	coinsLabel = pill("Glimmer", 12, 110)
	wishesLabel = pill("Wishes", 128, 70)
	clockLabel = pill("DayClock", 12, 210, 46)
	clockLabel.TextSize = 13

	local bar = Instance.new("Frame")
	bar.Name = "Shortcuts"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -8) -- right at the bottom (held treats get their own row above, see TreatBar)
	bar.Size = UDim2.fromOffset(#PANELS * 50, 48)
	bar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 4)
	layout.Parent = bar

	for _, info in PANELS do
		local b = Instance.new("TextButton")
		b.Name = info.id
		b.Size = UDim2.fromOffset(46, 48)
		b.BackgroundColor3 = Palette.Sage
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
			TextColor3 = Palette.Butter,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Widgets.stroke(b, Palette.Gilt, 1.5)
		b.Activated:Connect(function()
			if currentPanel == info.id then
				BakeryUI.close()
			else
				BakeryUI.open(info.id)
			end
		end)
		b.Parent = bar
	end

	buildTravel()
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
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.47)
	panel.Size = UDim2.new(0.94, 0, 0.68, 0)
	panel.BackgroundColor3 = Palette.Parchment
	panel.Visible = false
	Widgets.corner(panel, 18)
	Widgets.stroke(panel, Palette.Gilt, 3)
	panel.Parent = gui
	windowScale = Instance.new("UIScale")
	windowScale.Parent = panel

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(720, 480)
	limit.Parent = panel

	-- Title bar: three little dots (the rose one closes), title, and a name tag.
	local header = Instance.new("Frame")
	header.Name = "TitleBar"
	header.Size = UDim2.new(1, 0, 0, 52)
	header.BackgroundColor3 = Palette.Twilight
	header.Active = true
	Widgets.corner(header, 18)
	header.Parent = panel
	-- Square off the bottom corners of the title bar.
	local filler = Instance.new("Frame")
	filler.BorderSizePixel = 0
	filler.BackgroundColor3 = Palette.Twilight
	filler.Position = UDim2.new(0, 0, 1, -18)
	filler.Size = UDim2.new(1, 0, 0, 18)
	filler.Parent = header
	makeDraggable(header, panel)

	for i, color in { Palette.Rose, Palette.Starlight, Palette.Sage } do
		local dot = Instance.new("TextButton")
		dot.Name = "Dot"
		dot.Text = ""
		dot.AutoButtonColor = i == 1
		dot.BackgroundColor3 = color
		dot.Size = UDim2.fromOffset(14, 14)
		dot.AnchorPoint = Vector2.new(0, 0.5)
		dot.Position = UDim2.new(0, 16 + (i - 1) * 22, 0.5, 0)
		Widgets.corner(dot, 7)
		dot.Parent = header
		if i == 1 then
			dot.Activated:Connect(function()
				BakeryUI.close()
			end)
		end
	end

	panelTitle = Widgets.label(header, "", 28, {
		Font = Widgets.TitleFont,
		TextColor3 = Palette.Starlight,
		Position = UDim2.fromOffset(88, 4),
		Size = UDim2.new(1, -230, 0, 30),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
	})
	panelSubtitle = Widgets.label(header, "", 13, {
		TextColor3 = Palette.Moonglow,
		Position = UDim2.fromOffset(90, 32),
		Size = UDim2.new(1, -230, 0, 16),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
	})

	local tag = Widgets.label(header, ("%s %s"):format(Constants.EnchantedIcon, Constants.GameName), 13, {
		Font = Widgets.HeadingFont,
		TextColor3 = Palette.Twilight,
		BackgroundColor3 = Palette.Starlight,
		BackgroundTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(140, 24),
		ZIndex = 2,
	})
	Widgets.corner(tag, 12)

	-- Sidebar of tabs with a gilt marker that slides to the selected one.
	sidebar = Instance.new("ScrollingFrame")
	sidebar.Name = "Sidebar"
	sidebar.BackgroundColor3 = Palette.Butter
	sidebar.BackgroundTransparency = 0.3
	sidebar.BorderSizePixel = 0
	sidebar.Position = UDim2.fromOffset(8, 60)
	sidebar.Size = UDim2.new(0, 168, 1, -68)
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
		local b = Instance.new("TextButton")
		b.Name = info.id
		b.LayoutOrder = i
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = Palette.Gingham
		b.BackgroundTransparency = 1
		b.Size = UDim2.new(1, 0, 0, 40)
		Widgets.corner(b, 10)
		local marker = Instance.new("Frame")
		marker.Name = "Marker"
		marker.BackgroundColor3 = Palette.Gilt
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
			Size = UDim2.fromOffset(40, 40),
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
	content.Position = UDim2.fromOffset(184, 58)
	content.Size = UDim2.new(1, -188, 1, -62)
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
	local function fit()
		local narrow = panel.AbsoluteSize.X < 520
		if narrow == compact and sidebar.Size.X.Offset ~= 0 then
			return
		end
		compact = narrow
		local width = if narrow then 56 else 168
		sidebar.Size = UDim2.new(0, width, 1, -68)
		content.Position = UDim2.fromOffset(width + 16, 58)
		content.Size = UDim2.new(1, -(width + 20), 1, -62)
		for _, b in tabButtons do
			local label = b:FindFirstChild("Label") :: TextLabel?
			if label then
				label.Visible = not narrow
			end
		end
	end
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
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
	card.BackgroundColor3 = Palette.Twilight
	card.BackgroundTransparency = 0.08
	card.Size = UDim2.fromScale(1, 1)
	card.Position = UDim2.fromScale(1.2, 0)
	card.ClipsDescendants = true
	Widgets.corner(card, 10)
	Widgets.stroke(card, Palette.Gilt, 1.5)
	card.Parent = slot

	Widgets.label(card, icon, 20, {
		Font = Enum.Font.SourceSans,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(36, 46),
	}).TextYAlignment = Enum.TextYAlignment.Center
	Widgets.label(card, message, 13, {
		TextColor3 = Palette.Moonglow,
		Position = UDim2.fromOffset(38, 4),
		Size = UDim2.new(1, -46, 1, -8),
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local timer = Instance.new("Frame")
	timer.BorderSizePixel = 0
	timer.BackgroundColor3 = Palette.Gilt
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

-- A modal storybook popup with buttons.
type PopupButton = { text: string, primary: boolean?, onClick: (() -> ())? }

local function showPopup(icon: string, title: string, body: string, buttons: { PopupButton })
	local shade = Instance.new("TextButton")
	shade.Name = "Popup"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Palette.NightInk
	shade.BackgroundTransparency = 0.45
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 20
	shade.Parent = gui

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.new(0.86, 0, 0, 300)
	card.BackgroundColor3 = Palette.Parchment
	card.ZIndex = 21
	Widgets.corner(card, 18)
	Widgets.stroke(card, Palette.Gilt, 3)
	card.Parent = shade
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(440, 300)
	limit.Parent = card
	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = card

	Widgets.label(card, icon, 40, { Font = Enum.Font.SourceSans, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 44), ZIndex = 22 })
	Widgets.label(card, title, 28, { Font = Widgets.TitleFont, TextColor3 = Palette.Twilight, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 32), ZIndex = 22 })
	Widgets.label(card, body, 15, { TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(20, 98), Size = UDim2.new(1, -40, 0, 130), ZIndex = 22 })

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -16)
	row.Size = UDim2.new(1, -32, 0, 40)
	row.ZIndex = 22
	row.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.Parent = row

	local function dismiss()
		shade:Destroy()
	end
	for _, info in buttons do
		local b = Widgets.button(row, info.text, true, function()
			dismiss()
			if info.onClick then
				info.onClick()
			end
		end)
		b.Size = UDim2.fromOffset(150, 40)
		b.ZIndex = 23
		if not info.primary then
			b.BackgroundColor3 = Palette.Butter
			b.TextColor3 = Palette.Ink
			Widgets.stroke(b, Palette.Gilt, 2)
		end
	end
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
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
	showPopup(
		"🏡",
		"Welcome to " .. Constants.GameName,
		"This cottage is your very own bakery, with your name over the door. Inside are your enchanted mixing pot and clay oven. Mix batter in the pot, bake it in the oven, then sell it or grant a wish. Fairy-tale visitors will stop by your counter to buy treats, and you can spend glimmer on furniture and new rooms.",
		{
			{ text = "Open my pot", primary = true, onClick = function()
				BakeryUI.open("Pot")
			end },
			{ text = "Look around" },
		}
	)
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
			if currentPanel == "Oven" or currentPanel == "Garden" or currentPanel == "Pot" or currentPanel == "Market" then
				render()
			end
		end
	end)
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
	for _, info in PANELS do
		if info.id == panelId then
			panelTitle.Text = ("%s  %s"):format(info.icon, info.title)
		end
	end
	panelSubtitle.Text = SUBTITLES[panelId] or ""
	if not wasOpen then
		panel.Visible = true
		windowScale.Scale = 0.9
		TweenService:Create(windowScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	if changed then
		content.CanvasPosition = Vector2.zero
	end
	moveMarker(panelId)
	render()
end

function BakeryUI.openMarket(stallId: string?)
	marketStall = stallId
	BakeryUI.open("Market")
end

function BakeryUI.close()
	currentPanel = nil
	panel.Visible = false
end

-- The recipe picker: pressing E at an empty mixing pot (or an idle oven) pops up a
-- small strip of your recipes just above the bottom bar. Tap one to mix it.
local picker: Frame? = nil
local pickerBatches = 1

local function closePicker()
	if picker then
		picker:Destroy()
		picker = nil
	end
end

local function drawPicker()
	closePicker()
	if not state then
		return
	end
	local data = state.data
	local frame = Instance.new("Frame")
	frame.Name = "RecipePicker"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -112) -- above the treat row and the bottom bar
	frame.Size = UDim2.fromOffset(math.min(560, gui.AbsoluteSize.X - 24), 158)
	frame.BackgroundColor3 = Palette.Parchment
	frame.BackgroundTransparency = 0.04
	Widgets.corner(frame, 14)
	Widgets.stroke(frame, Palette.Gilt, 2)
	frame.Parent = gui
	picker = frame

	Widgets.label(frame, "🥣 What shall we mix?", 16, {
		Font = Widgets.HeadingFont,
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(1, -60, 0, 24),
	})
	local close = Widgets.button(frame, "✕", true, closePicker)
	close.Size = UDim2.fromOffset(28, 24)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 6)

	-- A bigger pot can mix several batches at once (each fills one oven).
	local size = Upgrades.potBatches(data.upgrades)
	pickerBatches = math.clamp(pickerBatches, 1, size)
	if size > 1 then
		for n = size, 1, -1 do
			local b = Widgets.button(frame, ("×%d"):format(n), n ~= pickerBatches, function()
				pickerBatches = n
				drawPicker()
			end)
			b.Size = UDim2.fromOffset(34, 24)
			b.AnchorPoint = Vector2.new(1, 0)
			b.Position = UDim2.new(1, -44 - (size - n) * 38, 0, 6)
		end
	end

	local strip = Instance.new("ScrollingFrame")
	strip.BackgroundTransparency = 1
	strip.BorderSizePixel = 0
	strip.Position = UDim2.fromOffset(8, 36)
	strip.Size = UDim2.new(1, -16, 1, -42)
	strip.ScrollingDirection = Enum.ScrollingDirection.X
	strip.AutomaticCanvasSize = Enum.AutomaticSize.X
	strip.CanvasSize = UDim2.new()
	strip.ScrollBarThickness = 4
	strip.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = strip

	local any = false
	for i, recipe in Recipes.List do
		if data.recipes[recipe.id] then
			any = true
			local ok = canBake(recipe)
			local card = Instance.new("TextButton")
			card.LayoutOrder = if ok then i else 100 + i -- the ones you can make first
			card.AutoButtonColor = ok
			card.Text = ""
			card.Size = UDim2.fromOffset(100, 108)
			card.BackgroundColor3 = if ok then Palette.Butter else Palette.Cream
			Widgets.corner(card, 12)
			Widgets.stroke(card, if ok then recipe.glow else Palette.Oak, if ok then 2 else 1)
			card.Parent = strip
			Widgets.label(card, recipe.icon, 30, {
				Font = Enum.Font.SourceSans,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(0, 4),
				Size = UDim2.new(1, 0, 0, 38),
			})
			Widgets.label(card, recipe.name, 13, {
				Font = Widgets.HeadingFont,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextWrapped = true,
				Position = UDim2.fromOffset(4, 42),
				Size = UDim2.new(1, -8, 0, 32),
			})
			Widgets.label(card, if ok then "Tap to mix" else "Need: " .. ingredientList(recipe.ingredients), 11, {
				TextXAlignment = Enum.TextXAlignment.Center,
				TextWrapped = true,
				TextColor3 = if ok then Palette.SageDark else Palette.RoseDeep,
				Position = UDim2.fromOffset(4, 74),
				Size = UDim2.new(1, -8, 0, 30),
			})
			if ok then
				card.Activated:Connect(function()
					request("StartMix", recipe.id, pickerBatches)
					closePicker()
				end)
			end
		end
	end
	if not any then
		Widgets.label(strip, "Learn a recipe in the Recipe Spellbook first.", 14, { Size = UDim2.fromOffset(400, 60) })
	end
	-- Tidy itself away if left alone.
	task.delay(20, function()
		if picker == frame then
			closePicker()
		end
	end)
end

function BakeryUI.pickRecipe()
	BakeryUI.close()
	drawPicker()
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
	BakeryUI.notify(Constants.GameName, message, icon)
end

return BakeryUI
