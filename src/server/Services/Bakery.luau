--!strict
-- The core loop: buy basics + grow magic crops -> mix batter in the enchanted pot ->
-- bake it in a clay oven -> collect
-- (sometimes Enchanted!) -> grant wishes or sell -> learn recipes and upgrade.
-- Every client request lands in Bakery.handle and is validated here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Ingredients = require(Config:WaitForChild("Ingredients"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Shop = require(Config:WaitForChild("Shop"))
local Decor = require(Config:WaitForChild("Decor"))
local Market = require(Config:WaitForChild("Market"))
local Constants = require(Shared:WaitForChild("Constants"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Wishes = require(script.Parent:WaitForChild("Wishes"))

type Data = PlayerData.Data

local MAX_BUY_AMOUNT = 99
local CURRENCY = Constants.CurrencyName:lower()

local rng = Random.new()

local DayNight = require(script.Parent:WaitForChild("DayNight"))
local Showcase = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Showcase"))
local Carry = require(script.Parent:WaitForChild("Carry"))
local Gestures = require(script.Parent:WaitForChild("Gestures"))
local Workers = require(Config:WaitForChild("Workers"))
local Plots = require(script.Parent:WaitForChild("Plots"))

-- Actions you can only do standing at the station (the panels for these open from
-- the station's prompt). Shop workers skip this (Bakery.run).
local AT_POT = { Pot = true }
local AT_OVEN = { Oven = true, Pot = true }
local AT_GARDEN = { Garden = true, Bed = true }
local NEEDS_STATION: { [string]: { kinds: { [string]: boolean }, range: number, where: string } } = {
	ChoosePotRecipe = { kinds = AT_POT, range = 18, where = "your mixing pot" },
	DropIngredient = { kinds = AT_POT, range = 18, where = "your mixing pot" },
	TakeFromPot = { kinds = AT_POT, range = 18, where = "your mixing pot" },
	FillPot = { kinds = AT_POT, range = 18, where = "your mixing pot" },
	MixPot = { kinds = AT_POT, range = 18, where = "your mixing pot" },
	StartBake = { kinds = AT_OVEN, range = 18, where = "your clay oven" },
	Collect = { kinds = AT_OVEN, range = 18, where = "your clay oven" },
	CollectAll = { kinds = AT_OVEN, range = 18, where = "your clay oven" },
	PlantSeed = { kinds = AT_GARDEN, range = 24, where = "your garden" },
	HarvestAll = { kinds = AT_GARDEN, range = 24, where = "your garden" },
}

local Bakery = {}

-- True while a shop worker is doing something for the player (no avatar moves then).
local quiet = false

local function count(map: { [string]: number }, id: string): number
	return map[id] or 0
end

local function add(map: { [string]: number }, id: string, amount: number)
	local new = count(map, id) + amount
	map[id] = if new > 0 then new else nil
end

local function isWholeNumber(value: any, min: number, max: number): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= min and value <= max
end

local actions: { [string]: (Player, Data, any, any) -> (boolean, string?) } = {}

-- Asks for a fresh snapshot (the client calls this once its UI is ready).
function actions.Sync(_player, _data)
	return true, nil
end

function actions.BuyIngredient(_player, data, ingredientId, amount)
	local ingredient = if type(ingredientId) == "string" then Ingredients.ById[ingredientId] else nil
	if not ingredient or ingredient.source ~= "Pantry" then
		return false, "The peddler doesn't sell that"
	end
	amount = amount or 1
	if not isWholeNumber(amount, 1, MAX_BUY_AMOUNT) then
		return false, "Bad amount"
	end
	local cost = (ingredient.price :: number) * amount
	if data.coins < cost then
		return false, "Not enough " .. CURRENCY
	end
	data.coins -= cost
	add(data.ingredients, ingredient.id, amount)
	return true, nil
end

-- Step 1 at the enchanted mixing pot: the ingredients go in and the spoon stirs itself.
-- A Bigger Mixing Pot mixes several batches at once (as many as the pantry allows,
-- up to its size, or `wanted` if given); each batch fills one oven.
function actions.StartMix(_player, data, recipeId, wanted)
	local recipe = if type(recipeId) == "string" then Recipes.ById[recipeId] else nil
	if not recipe then
		return false, "Unknown recipe"
	end
	if not data.recipes[recipe.id] then
		return false, "You haven't learned that recipe yet"
	end
	if data.pot.recipeId then
		if os.time() >= (data.pot.readyAt or 0) then
			return false, "Pour the batter into an oven first"
		end
		return false, "The pot is still stirring"
	end
	local batches = Upgrades.potBatches(data.upgrades)
	if type(wanted) == "number" and wanted >= 1 then
		batches = math.min(batches, math.floor(wanted))
	end
	for ingredientId, needed in recipe.ingredients do
		local have = count(data.ingredients, ingredientId)
		if have < needed then
			return false, "Missing " .. Ingredients.ById[ingredientId].name
		end
		batches = math.min(batches, have // needed)
	end
	for ingredientId, needed in recipe.ingredients do
		add(data.ingredients, ingredientId, -needed * batches)
	end
	data.pot = { recipeId = recipe.id, readyAt = os.time() + Constants.MixSeconds, last = recipe.id, batches = batches }
	if not quiet then
		Gestures.play(_player, "Stir")
	end
	if batches > 1 then
		return true, ("The spoon starts stirring %d batches of %s batter..."):format(batches, recipe.name)
	end
	return true, ("The spoon starts stirring %s batter all by itself..."):format(recipe.name)
end

-- Mixing by hand: pick a recipe at the pot, drop its ingredients in one at a time,
-- then mix. (StartMix above does it all at once; only shop workers use that.)

local function potBusy(data: Data): string?
	if data.pot.recipeId then
		return if os.time() >= (data.pot.readyAt or 0) then "Pour the batter into an oven first" else "The pot is still stirring"
	end
	return nil
end

-- Gives back anything in the pot that `keep` doesn't need.
local function returnExtras(data: Data, keep: Recipes.Recipe?)
	local added: { [string]: number } = data.pot.added or {}
	for ingredientId, amount in added do
		local wanted = if keep then keep.ingredients[ingredientId] or 0 else 0
		if amount > wanted then
			add(data.ingredients, ingredientId, amount - wanted)
			added[ingredientId] = if wanted > 0 then wanted else nil
		end
	end
	data.pot.added = if next(added) then added else nil
end

function actions.ChoosePotRecipe(_player, data, recipeId)
	local recipe = if type(recipeId) == "string" then Recipes.ById[recipeId] else nil
	if not recipe or not data.recipes[recipe.id] then
		return false, "You haven't learned that recipe yet"
	end
	local busy = potBusy(data)
	if busy then
		return false, busy
	end
	data.pot.choice = recipe.id
	returnExtras(data, recipe) -- anything the new recipe doesn't use goes back on the shelf
	return true, nil
end

function actions.DropIngredient(player, data, ingredientId)
	local busy = potBusy(data)
	if busy then
		return false, busy
	end
	local recipe = if data.pot.choice then Recipes.ById[data.pot.choice] else nil
	if not recipe then
		return false, "Pick a recipe at the pot first"
	end
	local ingredient = if type(ingredientId) == "string" then Ingredients.ById[ingredientId] else nil
	local needed = if ingredient then recipe.ingredients[ingredient.id] else nil
	if not ingredient or not needed then
		return false, ("%s doesn't need that"):format(recipe.name)
	end
	local added: { [string]: number } = data.pot.added or {}
	if (added[ingredient.id] or 0) >= needed then
		return false, ("That's all the %s it needs"):format(ingredient.name)
	end
	if count(data.ingredients, ingredient.id) < 1 then
		return false, ("You're out of %s %s. The peddler's cart has more!"):format(ingredient.icon, ingredient.name)
	end
	add(data.ingredients, ingredient.id, -1)
	added[ingredient.id] = (added[ingredient.id] or 0) + 1
	data.pot.added = added
	if not quiet then
		Gestures.drop(player, ingredient.id)
	end
	return true, nil
end

-- "Add all": drop in everything still missing for one batch, as far as the pantry
-- allows. Whatever can't be added is named in the reply.
function actions.FillPot(player, data)
	local busy = potBusy(data)
	if busy then
		return false, busy
	end
	local recipe = if data.pot.choice then Recipes.ById[data.pot.choice] else nil
	if not recipe then
		return false, "Pick a recipe at the pot first"
	end
	local added: { [string]: number } = data.pot.added or {}
	local moved = 0
	local first = ""
	local short = {}
	for _, ingredient in Ingredients.List do
		local needed = recipe.ingredients[ingredient.id]
		if needed then
			local missing = needed - (added[ingredient.id] or 0)
			local take = math.min(missing, count(data.ingredients, ingredient.id))
			if take > 0 then
				add(data.ingredients, ingredient.id, -take)
				added[ingredient.id] = (added[ingredient.id] or 0) + take
				moved += take
				first = if first == "" then ingredient.id else first
			end
			if missing - math.max(take, 0) > 0 then
				table.insert(short, ("%d %s %s"):format(missing - math.max(take, 0), ingredient.icon, ingredient.name))
			end
		end
	end
	data.pot.added = if next(added) then added else nil
	if moved > 0 and not quiet then
		Gestures.drop(player, first)
	end
	if #short > 0 then
		local where = "Basics come from the peddler's cart; the magic grows in the garden"
		if moved == 0 then
			return false, ("Still needs %s. %s"):format(table.concat(short, ", "), where)
		end
		return true, ("Added what you had. Still needs %s"):format(table.concat(short, ", "))
	end
	if moved == 0 then
		return false, "Everything's already in the pot"
	end
	return true, nil
end

function actions.TakeFromPot(_player, data, ingredientId)
	local added = data.pot.added
	if potBusy(data) or not added or type(ingredientId) ~= "string" or (added[ingredientId] or 0) <= 0 then
		return false, "That isn't in the pot"
	end
	added[ingredientId] -= 1
	if added[ingredientId] <= 0 then
		added[ingredientId] = nil
	end
	add(data.ingredients, ingredientId, 1)
	data.pot.added = if next(added :: { [string]: number }) then added else nil
	return true, nil
end

-- Mix what's been dropped in. A Bigger Mixing Pot mixes extra batches straight from
-- the pantry (up to `wanted`), once the first one is in the pot by hand.
function actions.MixPot(player, data, wanted)
	local busy = potBusy(data)
	if busy then
		return false, busy
	end
	local recipe = if data.pot.choice then Recipes.ById[data.pot.choice] else nil
	if not recipe then
		return false, "Pick a recipe at the pot first"
	end
	local added: { [string]: number } = data.pot.added or {}
	for ingredientId, needed in recipe.ingredients do
		if (added[ingredientId] or 0) < needed then
			local ingredient = Ingredients.ById[ingredientId]
			return false, ("Still needs %d %s %s"):format(needed - (added[ingredientId] or 0), ingredient.icon, ingredient.name)
		end
	end
	local extra = Upgrades.potBatches(data.upgrades) - 1
	if type(wanted) == "number" then
		extra = math.min(extra, math.max(0, math.floor(wanted) - 1))
	end
	for ingredientId, needed in recipe.ingredients do
		extra = math.min(extra, count(data.ingredients, ingredientId) // needed)
	end
	for ingredientId, needed in recipe.ingredients do
		add(data.ingredients, ingredientId, -needed * extra)
	end
	local batches = 1 + extra
	data.pot = { recipeId = recipe.id, readyAt = os.time() + Constants.MixSeconds, last = recipe.id, batches = batches, choice = recipe.id }
	if not quiet then
		Gestures.play(player, "Stir")
	end
	if batches > 1 then
		return true, ("The spoon starts stirring %d batches of %s batter..."):format(batches, recipe.name)
	end
	return true, nil
end

-- Step 2 at a clay oven: the finished batter from the pot goes in to bake.
-- Slot is optional; without it the first free oven is used.
function actions.StartBake(_player, data, slot)
	local recipeId = data.pot.recipeId
	local recipe = if recipeId then Recipes.ById[recipeId] else nil
	if not recipe then
		return false, "Mix some batter in the enchanted pot first"
	end
	if os.time() < (data.pot.readyAt or 0) then
		return false, "The batter is still mixing"
	end
	local ovenCount = Upgrades.ovenCount(data.upgrades)
	if slot == nil then
		for i = 1, ovenCount do
			if not data.ovens[tostring(i)] then
				slot = i
				break
			end
		end
		if slot == nil then
			return false, "Every oven is busy"
		end
	end
	if not isWholeNumber(slot, 1, ovenCount) then
		return false, "No such oven"
	end
	local key = tostring(slot)
	if data.ovens[key] then
		return false, "That oven is busy"
	end
	if not quiet then
		Gestures.play(_player, "Pour", recipe.glow)
	end
	local left = (data.pot.batches or 1) - 1
	if left > 0 then
		data.pot.batches = left -- the rest of the batter waits in the pot
	else
		data.pot = { last = recipe.id }
	end
	data.ovens[key] = {
		recipeId = recipe.id,
		readyAt = os.time() + Upgrades.bakeSeconds(recipe.bakeSeconds, data.upgrades),
	}
	return true, nil
end

function actions.Collect(_player, data, slot)
	if not isWholeNumber(slot, 1, Upgrades.ovenCount(data.upgrades)) then
		return false, "No such oven"
	end
	local key = tostring(slot)
	local oven = data.ovens[key]
	if not oven then
		return false, "That oven is empty"
	end
	if os.time() < oven.readyAt then
		return false, "Still baking"
	end
	data.ovens[key] = nil
	data.stats.baked += 1
	if rng:NextNumber() < Upgrades.enchantChance(data.upgrades) then
		add(data.enchanted, oven.recipeId, 1)
		data.stats.enchanted += 1
		local recipe = Recipes.ById[oven.recipeId]
		return true, ("%s It came out Enchanted: %s!"):format(Constants.EnchantedIcon, if recipe then recipe.name else "a treat")
	end
	add(data.goods, oven.recipeId, 1)
	return true, nil
end

function actions.CollectAll(player, data)
	local collected = 0
	local enchantedMessage: string? = nil
	for slot = 1, Upgrades.ovenCount(data.upgrades) do
		local oven = data.ovens[tostring(slot)]
		if oven and os.time() >= oven.readyAt then
			local _, message = actions.Collect(player, data, slot)
			enchantedMessage = message or enchantedMessage
			collected += 1
		end
	end
	if collected == 0 then
		return false, "Nothing is ready yet"
	end
	return true, enchantedMessage
end

function actions.PlantSeed(_player, data, cropId, bed)
	local crop = if type(cropId) == "string" then Ingredients.ById[cropId] else nil
	if not crop or crop.source ~= "Garden" then
		return false, "That won't grow here"
	end
	if not isWholeNumber(bed, 1, Upgrades.gardenBedCount(data.upgrades)) then
		return false, "No such garden bed"
	end
	local key = tostring(bed)
	if data.garden[key] then
		return false, "Something is already growing there"
	end
	local cost = crop.seedPrice :: number
	if data.coins < cost then
		return false, "Not enough " .. CURRENCY
	end
	data.coins -= cost
	data.garden[key] = {
		cropId = crop.id,
		readyAt = os.time() + Upgrades.growSeconds(crop.growSeconds :: number, data.upgrades),
	}
	return true, nil
end

function actions.HarvestAll(_player, data)
	local harvested = 0
	for bed = 1, Upgrades.gardenBedCount(data.upgrades) do
		local key = tostring(bed)
		local plot = data.garden[key]
		local crop = plot and Ingredients.ById[plot.cropId]
		if plot and os.time() >= plot.readyAt then
			data.garden[key] = nil
			if crop then
				add(data.ingredients, crop.id, crop.yield or 1)
				harvested += 1
			end
		end
	end
	if harvested == 0 then
		return false, "Nothing is ripe yet"
	end
	return true, nil
end

-- Use ordinary treats first and only dip into Enchanted ones if needed.
function actions.GrantWish(_player, data, index)
	if not isWholeNumber(index, 1, #data.wishes) then
		return false, "That wish has blown away"
	end
	local wish = data.wishes[index]
	local recipe = Recipes.ById[wish.recipeId]
	local plain = count(data.goods, wish.recipeId)
	local magic = count(data.enchanted, wish.recipeId)
	if not recipe or plain + magic < wish.amount then
		return false, "You need more " .. (if recipe then recipe.name else "treats")
	end
	local fromPlain = math.min(plain, wish.amount)
	add(data.goods, wish.recipeId, -fromPlain)
	add(data.enchanted, wish.recipeId, -(wish.amount - fromPlain))
	data.coins += wish.reward
	data.stats.wishes += 1
	data.stats.earned += wish.reward
	table.remove(data.wishes, index)
	Wishes.refill(data)
	return true, ("Wish granted! +%d %s"):format(wish.reward, CURRENCY)
end

function actions.DeclineWish(_player, data, index)
	if not isWholeNumber(index, 1, #data.wishes) then
		return false, "That wish has blown away"
	end
	table.remove(data.wishes, index)
	Wishes.refill(data)
	return true, "The letter drifts back into the well"
end

function actions.SellAll(_player, data)
	if DayNight.isNight() then
		return false, "🌙 The shop is closed for the night. Your treats will keep until morning!"
	end
	local earned = 0
	local sold = 0
	local function sellPile(pile: { [string]: number }, enchanted: boolean)
		for recipeId, amount in pile do
			local recipe = Recipes.ById[recipeId]
			if recipe then
				earned += Upgrades.sellPrice(recipe.sellPrice, data.upgrades, enchanted) * amount
				sold += amount
			end
		end
	end
	sellPile(data.goods, false)
	sellPile(data.enchanted, true)
	if sold == 0 then
		return false, "The shop window is empty"
	end
	data.goods = {}
	data.enchanted = {}
	data.coins += earned
	data.stats.sold += sold
	data.stats.earned += earned
	return true, ("Sold %d treats for %d %s"):format(sold, earned, CURRENCY)
end

function actions.BuyUpgrade(_player, data, upgradeId)
	if type(upgradeId) ~= "string" or not Upgrades.ById[upgradeId] then
		return false, "Unknown upgrade"
	end
	local level = data.upgrades[upgradeId] or 0
	local cost = Upgrades.costFor(upgradeId, level)
	if not cost then
		return false, "Already maxed out"
	end
	if data.coins < cost then
		return false, "Not enough " .. CURRENCY
	end
	data.coins -= cost
	data.upgrades[upgradeId] = level + 1
	return true, nil
end

-- Furniture and rooms for the cottage (they appear in the world via Services/Plots).
function actions.BuyItem(_player, data, itemId)
	local item = if type(itemId) == "string" then Shop.ById[itemId] else nil
	if not item then
		return false, "Unknown item"
	end
	if data.owned[item.id] then
		return false, "You already have that"
	end
	if data.coins < item.price then
		return false, "Not enough " .. CURRENCY
	end
	data.coins -= item.price
	data.owned[item.id] = true
	return true, ("%s %s is yours!"):format(item.icon, item.name)
end

-- Glass showcases ----------------------------------------------------------------------
-- Treats move from the shop window into a case's slots; visitors take them from there.

local function caseKey(case: number, slot: number): string
	return ("%d:%d"):format(case, slot)
end

-- Fills every empty slot in a case from the shop window, mixing the treats up so the
-- case looks varied (ordinary treats first, then Enchanted ones).
function actions.StockCase(_player, data, caseIndex)
	if not isWholeNumber(caseIndex, 1, Upgrades.showcaseCount(data.upgrades)) then
		return false, "Buy that showcase first"
	end
	local slots = Upgrades.showcaseSlots(data.upgrades)
	local placed = 0
	for _, pile in { { map = data.goods, enchanted = false }, { map = data.enchanted, enchanted = true } } do
		local progress = true
		while progress do
			progress = false
			for _, recipe in Recipes.List do
				if (pile.map[recipe.id] or 0) > 0 then
					local free: number? = nil
					for slot = 1, slots do
						if not data.showcase[caseKey(caseIndex, slot)] then
							free = slot
							break
						end
					end
					if not free then
						break
					end
					add(pile.map, recipe.id, -1)
					data.showcase[caseKey(caseIndex, free)] = { recipeId = recipe.id, enchanted = pile.enchanted or nil }
					placed += 1
					progress = true
				end
			end
		end
	end
	if placed == 0 then
		for slot = 1, slots do
			if not data.showcase[caseKey(caseIndex, slot)] then
				return false, "Your shop window is empty. Bake some treats first!"
			end
		end
		return false, "This showcase is full"
	end
	return true, ("Set %d treat%s out in the showcase 🍰"):format(placed, if placed == 1 then "" else "s")
end

-- Sets the treat the player is holding down in the first free spot of a case.
function actions.PlaceTreat(player, data, caseIndex)
	if not isWholeNumber(caseIndex, 1, Upgrades.showcaseCount(data.upgrades)) then
		return false, "Buy that showcase first"
	end
	local recipeId, enchanted = Carry.held(player)
	local recipe = if recipeId then Recipes.ById[recipeId] else nil
	if not recipe then
		return false, "Hold a treat first (pick one from your backpack)"
	end
	local pile = if enchanted then data.enchanted else data.goods
	if (pile[recipe.id] or 0) <= 0 then
		return false, ("You don't have any %s left"):format(recipe.name)
	end
	for slot = 1, Upgrades.showcaseSlots(data.upgrades) do
		local key = caseKey(caseIndex, slot)
		if not data.showcase[key] then
			add(pile, recipe.id, -1)
			data.showcase[key] = { recipeId = recipe.id, enchanted = enchanted or nil }
			return true, ("%s %s set out in the showcase"):format(recipe.icon, recipe.name)
		end
	end
	return false, "This showcase is full"
end

-- Takes every treat in a case back to the shop window.
function actions.ClearCase(_player, data, caseIndex)
	if not isWholeNumber(caseIndex, 1, Upgrades.showcaseCount(data.upgrades)) then
		return false, "No such showcase"
	end
	local taken = 0
	for slot = 1, Showcase.MaxSlots do
		local key = caseKey(caseIndex, slot)
		local item = data.showcase[key]
		if item then
			data.showcase[key] = nil
			add(if item.enchanted then data.enchanted else data.goods, item.recipeId, 1)
			taken += 1
		end
	end
	if taken == 0 then
		return false, "That showcase is already empty"
	end
	return true, ("Took %d treat%s back to the shop window"):format(taken, if taken == 1 then "" else "s")
end

function actions.FinishTutorial(_player, data)
	data.tutorialDone = true
	return true, nil
end

-- Shop workers -------------------------------------------------------------------------

function actions.HireWorker(_player, data, workerId)
	local worker = if type(workerId) == "string" then Workers.ById[workerId] else nil
	if not worker then
		return false, "Unknown worker"
	end
	if data.workers[worker.id] then
		return false, ("%s already works for you"):format(worker.name)
	end
	if data.coins < worker.price then
		return false, "Not enough " .. CURRENCY
	end
	data.coins -= worker.price
	data.workers[worker.id] = true
	return true, ("%s %s the %s is hired! Look for them in your cottage."):format(worker.icon, worker.name, worker.role)
end

-- The town market ------------------------------------------------------------------

local stallParts: { [string]: BasePart }? = nil
local function stallPart(stallId: string): BasePart?
	if not stallParts then
		local found: { [string]: BasePart } = {}
		for _, d in Workspace:GetDescendants() do
			local id = d:GetAttribute("StallId")
			if d:IsA("BasePart") and type(id) == "string" then
				found[id] = d
			end
		end
		stallParts = found
	end
	return (stallParts :: { [string]: BasePart })[stallId]
end

local MARKET_REACH = 30 -- studs: you have to be at the stall to buy from it

function actions.BuyMarket(player, data, stallId, offerKey)
	if type(stallId) ~= "string" or type(offerKey) ~= "string" then
		return false, "Unknown offer"
	end
	local counter = stallPart(stallId)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not counter or not root or not root:IsA("BasePart") or (root.Position - counter.Position).Magnitude > MARKET_REACH then
		return false, "Walk over to the stall at the town market to buy that"
	end
	local now = Workspace:GetServerTimeNow()
	local cycle = Market.cycle(now)
	local offer = nil
	local offers: { Market.Offer } = Market.stock(cycle)[stallId] or {}
	for _, candidate in offers do
		if candidate.key == offerKey then
			offer = candidate
		end
	end
	if not offer then
		return false, "That's sold out. The market restocks soon!"
	end
	if data.market.cycle ~= cycle then
		data.market = { cycle = cycle, bought = {} }
	end
	local bought = data.market.bought[offer.key] or 0
	if bought >= offer.limit then
		return false, "You've bought all of those for now. The market restocks soon!"
	end
	if offer.kind == "Decor" and data.owned[offer.id] then
		return false, "You already have that decoration"
	end
	if data.coins < offer.price then
		return false, "Not enough " .. CURRENCY
	end
	if offer.kind == "Decor" and not Decor.ById[offer.id] then
		return false, "Unknown decoration"
	end
	data.coins -= offer.price
	data.market.bought[offer.key] = bought + 1
	local item = if offer.kind == "Decor" then Decor.ById[offer.id] else nil
	if item then
		data.owned[offer.id] = true
		-- Set it out straight away if there's room.
		if #data.decor < Decor.Spots then
			table.insert(data.decor, offer.id)
		end
		return true, ("%s %s%s is yours! Set it out from Furniture & Rooms."):format(item.icon, if offer.limited then "Limited edition " else "", item.name)
	end
	add(data.ingredients, offer.id, offer.amount)
	local ingredient = Ingredients.ById[offer.id]
	return true, ("Bought %d %s %s"):format(offer.amount, ingredient.icon, ingredient.name)
end

-- Set a decoration out in the cottage, or put it away.
function actions.ToggleDecor(_player, data, decorId)
	local item = if type(decorId) == "string" then Decor.ById[decorId] else nil
	if not item or not data.owned[item.id] then
		return false, "You don't have that decoration"
	end
	local index = table.find(data.decor, item.id)
	if index then
		table.remove(data.decor, index)
		return true, ("Put the %s away"):format(item.name)
	end
	if #data.decor >= Decor.Spots then
		return false, ("Only %d decorations fit at once. Put one away first."):format(Decor.Spots)
	end
	table.insert(data.decor, item.id)
	return true, ("Set out the %s %s"):format(item.icon, item.name)
end

function actions.LearnRecipe(_player, data, recipeId)
	local recipe = if type(recipeId) == "string" then Recipes.ById[recipeId] else nil
	if not recipe then
		return false, "Unknown recipe"
	end
	if data.recipes[recipe.id] then
		return false, "Already learned"
	end
	if data.stats.wishes < recipe.wishesNeeded then
		return false, ("Grant %d wishes to unlock this page"):format(recipe.wishesNeeded)
	end
	if data.coins < recipe.unlockPrice then
		return false, "Not enough " .. CURRENCY
	end
	data.coins -= recipe.unlockPrice
	data.recipes[recipe.id] = true
	return true, ("Learned %s!"):format(recipe.name)
end

-- Quick actions: pressing E at a station does the obvious next step without opening
-- the menu (F still opens it). Each returns a message so the player always hears back.

local function hasIngredients(data: Data, recipe: Recipes.Recipe): boolean
	for ingredientId, needed in recipe.ingredients do
		if count(data.ingredients, ingredientId) < needed then
			return false
		end
	end
	return true
end

-- The recipe E at the pot should mix: the last one again if possible, otherwise the
-- best-selling learned recipe the pantry can make right now.
local function quickRecipe(data: Data): (string?, string?)
	local last = data.pot.last
	local lastRecipe = if last then Recipes.ById[last] else nil
	if lastRecipe and data.recipes[lastRecipe.id] and hasIngredients(data, lastRecipe) then
		return lastRecipe.id, nil
	end
	local best = nil
	for _, recipe in Recipes.List do
		if data.recipes[recipe.id] and hasIngredients(data, recipe) and (not best or recipe.sellPrice > best.sellPrice) then
			best = recipe
		end
	end
	if best then
		return best.id, nil
	end
	local wanted = lastRecipe or Recipes.ById[Recipes.StarterId]
	return nil, ("Not enough ingredients for %s %s. Visit the Peddler's Cart or the garden!"):format(wanted.icon, wanted.name)
end

local function secondsLeft(readyAt: number): string
	return ("%ds left"):format(math.max(1, readyAt - os.time()))
end

local quick: { [string]: (Player, Data, any) -> (boolean, string?) } = {}

quick.Pot = function(player: Player, data: Data, _extra: any): (boolean, string?)
	if data.pot.recipeId then
		local recipe = Recipes.ById[data.pot.recipeId]
		if os.time() < (data.pot.readyAt or 0) then
			return false, ("The spoon is still stirring %s (%s)"):format(if recipe then recipe.name else "batter", secondsLeft(data.pot.readyAt or 0))
		end
		local poured, ok, message = 0, true, nil
		while ok and data.pot.recipeId do
			ok, message = actions.StartBake(player, data, nil)
			if ok then
				poured += 1
			end
		end
		if poured > 0 then
			return true, ("%s batter poured into %d clay oven%s 🔥"):format(if recipe then recipe.name else "The", poured, if poured == 1 then "" else "s")
		end
		return false, message
	end
	local recipeId, problem = quickRecipe(data)
	if not recipeId then
		return false, problem
	end
	return actions.StartMix(player, data, recipeId)
end

quick.Oven = function(player: Player, data: Data, _extra: any): (boolean, string?)
	for slot = 1, Upgrades.ovenCount(data.upgrades) do
		local oven = data.ovens[tostring(slot)]
		if oven and os.time() >= oven.readyAt then
			local _, enchantedMessage = actions.CollectAll(player, data)
			return true, enchantedMessage or "Fresh from the oven! Your treats are in the shop window 🍰"
		end
	end
	if data.pot.recipeId and os.time() >= (data.pot.readyAt or 0) then
		local recipe = Recipes.ById[data.pot.recipeId]
		local baked, ok, message = 0, true, nil
		while ok and data.pot.recipeId do
			ok, message = actions.StartBake(player, data, nil)
			if ok then
				baked += 1
			end
		end
		if baked > 0 then
			return true, ("%s is baking in %d oven%s 🔥"):format(if recipe then recipe.name else "Your batter", baked, if baked == 1 then "" else "s")
		end
		return false, message
	end
	local soonest: number? = nil
	for _, oven in data.ovens do
		soonest = if soonest then math.min(soonest, oven.readyAt) else oven.readyAt
	end
	if soonest then
		return false, "Still baking: " .. secondsLeft(soonest)
	end
	if data.pot.recipeId then
		return false, "The batter is still mixing: " .. secondsLeft(data.pot.readyAt or 0)
	end
	return false, "The oven is empty. Press E at the mixing pot to mix some batter first"
end

quick.Garden = function(player: Player, data: Data, _extra: any): (boolean, string?)
	local ok, message = actions.HarvestAll(player, data)
	if ok then
		return true, "Harvested everything that was ripe 🌱"
	end
	return false, message
end

-- E at a glass showcase: fill it from the shop window.
quick.Case = function(player: Player, data: Data, caseIndex: any): (boolean, string?)
	-- Holding a treat: set that one down. Empty-handed: fill the case with a mix.
	if Carry.held(player) then
		return actions.PlaceTreat(player, data, caseIndex)
	end
	return actions.StockCase(player, data, caseIndex)
end

-- E at one garden bed: pick its crop if it's ripe.
quick.Bed = function(_player: Player, data: Data, bed: any): (boolean, string?)
	if not isWholeNumber(bed, 1, Upgrades.gardenBedCount(data.upgrades)) then
		return false, "Buy this bed in Cottage Plans first"
	end
	local key = tostring(bed)
	local growing = data.garden[key]
	local crop = if growing then Ingredients.ById[growing.cropId] else nil
	if not growing or not crop then
		return false, "Nothing is planted here yet"
	end
	if os.time() < growing.readyAt then
		local left = growing.readyAt - os.time()
		return false, ("%s %s will be ready in %d:%02d"):format(crop.icon, crop.name, left // 60, left % 60)
	end
	data.garden[key] = nil
	local amount = crop.yield or 1
	add(data.ingredients, crop.id, amount)
	return true, ("Picked %d %s %s!"):format(amount, crop.icon, crop.name)
end

function actions.Quick(player, data, stationId, extra)
	local handler = if type(stationId) == "string" then quick[stationId] else nil
	if not handler then
		return false, "Nothing to do here"
	end
	return handler(player, data, extra)
end

-- When E at a station needs the player to choose something first, the picker or tab
-- to open instead of a quick action: an empty pot (or an idle oven with no batter)
-- asks which recipe to mix; a garden with nothing ripe opens the seed list.
function Bakery.needsChoice(player: Player, stationId: string): string?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if stationId == "Pot" then
		return if data.pot.recipeId then nil else "Pot"
	elseif stationId == "Oven" then
		if data.pot.recipeId then
			return nil -- pour it, or say it's still mixing
		end
		for slot = 1, Upgrades.ovenCount(data.upgrades) do
			if data.ovens[tostring(slot)] then
				return nil -- something is baking or ready to collect
			end
		end
		return "Pot"
	elseif stationId == "Garden" then
		for bed = 1, Upgrades.gardenBedCount(data.upgrades) do
			local growing = data.garden[tostring(bed)]
			if growing and os.time() >= growing.readyAt then
				return nil
			end
		end
		return "Garden"
	end
	return nil
end

-- Stations whose E key does a quick action (the rest just open their menu).
Bakery.QuickStations = { Pot = true, Oven = true, Garden = true, Bed = true, Case = true }

local lastRequest: { [Player]: number } = {}

function Bakery.handle(player: Player, action: any, a: any, b: any): (boolean, string?)
	local now = os.clock()
	if now - (lastRequest[player] or 0) < 0.05 then
		return false, "Slow down a little"
	end
	lastRequest[player] = now

	local data = PlayerData.get(player)
	if not data then
		return false, "Your cottage is still loading"
	end
	local handler = if type(action) == "string" then actions[action] else nil
	if not handler or action == "StartMix" then -- players mix by hand (MixPot)
		return false, "Unknown action"
	end
	local station = NEEDS_STATION[action]
	if station and not Plots.nearStation(player, station.kinds, station.range) then
		return false, ("Walk over to %s first"):format(station.where)
	end
	local ok, message = handler(player, data, a, b)
	if ok then
		PlayerData.changed(player)
	end
	return ok, message
end

-- Runs an action on a shop worker's behalf: no rate limit and no avatar moves.
function Bakery.run(player: Player, action: string, a: any, b: any): (boolean, string?)
	local data = PlayerData.get(player)
	local handler = actions[action]
	if not data or not handler then
		return false, nil
	end
	quiet = true
	local ok, result, message = pcall(handler, player, data, a, b)
	quiet = false
	if not ok then
		warn("[Bakery] worker action failed:", result)
		return false, nil
	end
	if result then
		PlayerData.changed(player)
	end
	return result, message
end

function Bakery.forget(player: Player)
	lastRequest[player] = nil
end

return Bakery
