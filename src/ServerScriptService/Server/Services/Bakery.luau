--!strict
-- The core loop: buy basics + grow magic crops -> mix batter in the enchanted pot ->
-- bake it in a clay oven -> collect
-- (sometimes Enchanted!) -> grant wishes or sell -> learn recipes and upgrade.
-- Every client request lands in Bakery.handle and is validated here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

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
local Carry = require(script.Parent:WaitForChild("Carry"))
local Gestures = require(script.Parent:WaitForChild("Gestures"))
local Workers = require(Config:WaitForChild("Workers"))
local Plots = require(script.Parent:WaitForChild("Plots"))

-- Actions you can only do standing at the station (the panels for these open from
-- the station's prompt). Shop workers skip this (Bakery.run).
local AT_POT = { Pot = true }
type Reach = { kinds: { [string]: boolean }, range: number, where: string }
local POT: Reach = { kinds = AT_POT, range = 9, where = "your mixing pot" }
local OVEN: Reach = { kinds = { Oven = true }, range = 9, where = "your clay oven" }
local GARDEN: Reach = { kinds = { Garden = true, Bed = true }, range = 10, where = "your garden" }
local DISPLAY: Reach = { kinds = { Display = true, Case = true }, range = 10, where = "your shop counter" }
local BED_PLANS: Reach = { kinds = { Garden = true, Bed = true, Upgrades = true }, range = 10, where = "your garden or Cottage Plans desk" }
local ROOM_DOOR: Reach = { kinds = { Shop = true }, range = 12, where = "your room door or Cottage Plans desk" }
local DESK: Reach = { kinds = { Upgrades = true }, range = 10, where = "your Cottage Plans desk" }

local NEEDS_STATION: { [string]: Reach } = {
	ChoosePotRecipe = POT, ClearBowl = POT, DropIngredient = POT, TakeFromPot = POT,
	FillPot = POT, BasketMix = POT, MixPot = POT,
	StartBake = OVEN, Collect = OVEN, CollectAll = OVEN,
	PlantSeed = GARDEN, WaterBed = GARDEN, HarvestAll = GARDEN,
	SellAll = DISPLAY, SellExtras = DISPLAY, StockCase = DISPLAY,
	DisplayOne = DISPLAY, PlaceTreat = DISPLAY, ClearCase = DISPLAY,
	HireWorker = DESK,
}
local QUICK_STATION: { [string]: Reach } = { Oven = OVEN, Garden = GARDEN, Bed = GARDEN, Case = DISPLAY }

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

-- The town cart is shared, so it is outside a player's plot stations.
-- Reach any part of the cart to shop the back row as well as the front.
local function cartItemInReach(player: Player, id: string): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local _, item = Constants.cartTarget(root, CollectionService:GetTagged("BakeryCartItem"), Workspace, id)
	return item
end

function actions.BuyIngredient(player, data, ingredientId, amount)
	local ingredient = if type(ingredientId) == "string" then Ingredients.ById[ingredientId] else nil
	if not ingredient or ingredient.source ~= "Pantry" then
		return false, "The peddler doesn't sell that"
	end
	-- The wagon sends the shelf count shown on the tapped row. A late
	-- repeat must not buy another unit while the new snapshot is in flight.
	if type(amount) == "table" then
		local order = amount
		if order.shelf ~= (data.ingredients[ingredient.id] or 0) then
			return false, "Your shelf changed. Check the list."
		end
		if order.recipeId ~= nil or order.quote ~= nil then
			local recipe = if type(order.recipeId) == "string" then Recipes.ById[order.recipeId] else nil
			if not recipe or not data.recipes[recipe.id] or data.pot.recipeId or data.pot.choice ~= order.choice
				or (data.pot.choice and data.pot.choice ~= recipe.id) then
				return false, "Check your recipe at the pot."
			end
			local basket = Ingredients.BasketFor(data, recipe)
			if basket.gift or basket.quote ~= order.quote or not basket.missing[ingredient.id] then
				return false, "Your list changed. Check it again."
			end
			-- Planting can change the seed bill without changing any shelf counts.
			-- The recipe list protects this amount. Shop all is a separate choice.
			if #basket.crops > 0 then
				local seeds = Ingredients.SeedPlan(data, basket, Upgrades.gardenBedCount(data.upgrades))
				if order.seedCost ~= seeds.cost then return false, "Your garden changed. Check the list." end
				if data.coins - (ingredient.price :: number) < seeds.cost then
					return false, "Save your Glimmer for seeds."
				end
			end
		end
		amount = 1
	end
	if amount == nil then amount = 1 end
	if not isWholeNumber(amount, 1, MAX_BUY_AMOUNT) then
		return false, "Bad amount"
	end
	local item = cartItemInReach(player, ingredient.id)
	if not item then return false, "Walk over to the peddler's cart first" end
	local cost = (ingredient.price :: number) * amount
	if data.coins < cost then
		return false, "Not enough " .. CURRENCY
	end
	data.coins -= cost
	add(data.ingredients, ingredient.id, amount)
	local puff = item:FindFirstChild("Sparkle")
	if puff and puff:IsA("ParticleEmitter") then puff:Emit(16) end
	return true, ("+%d %s • %d Glimmer left"):format(amount, ingredient.name, data.coins)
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
	-- Quick mixes (including the Apprentice) must not overwrite a hand-filled pot.
	if data.pot.added and next(data.pot.added) then
		return false, "Finish the mix in your pot first"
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

do
-- A delayed tap must still refer to the same recipe and scoops.
-- Only the server's bowl and pantry supply ingredients.
local BOWL_CHANGED = "Your bowl changed. Check it again."
local function sameBowl(data: Data, choice: any, expected: any): boolean
	if type(choice) ~= "string" or choice ~= data.pot.choice or type(expected) ~= "table" then return false end
	local added = data.pot.added or {}
	for id, amount in added do
		if expected[id] ~= amount then return false end
	end
	for id in expected do
		if added[id] == nil then return false end
	end
	return true
end

local function sameScoops(data: Data, seen: any): boolean
	return type(seen) == "table" and sameBowl(data, seen.choice, seen.added)
end

function actions.ClearBowl(_player, data, choice, expected)
	local busy = potBusy(data)
	if busy then return false, busy end
	if not sameBowl(data, choice, expected) then return false, BOWL_CHANGED end
	local added = data.pot.added or {}
	local filled = next(added) ~= nil
	returnExtras(data, nil)
	data.pot.choice = nil
	return true, if filled then "Ingredients back on the shelf!" else "Your bowl is free!"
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

function actions.DropIngredient(player, data, ingredientId, seen)
	if not sameScoops(data, seen) then return false, BOWL_CHANGED end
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
		if ingredient.source == "Garden" then
			return false, ("Grow %s %s in your garden."):format(ingredient.icon, ingredient.name)
		end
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
function actions.FillPot(player, data, _unused, seen)
	if not sameScoops(data, seen) then return false, BOWL_CHANGED end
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

function actions.TakeFromPot(_player, data, ingredientId, seen)
	if not sameScoops(data, seen) then return false, BOWL_CHANGED end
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
local function mixBatter(player: Player, data: Data, wanted: number)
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
	if not isWholeNumber(wanted, 1, Upgrades.potBatches(data.upgrades)) then return false, BOWL_CHANGED end
	local extra = wanted - 1
	for ingredientId, needed in recipe.ingredients do
		if count(data.ingredients, ingredientId) < extra * needed then
			return false, "Check how many batches you can mix."
		end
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

function actions.MixPot(player, data, wanted, seen)
	if not sameScoops(data, seen) then return false, BOWL_CHANGED end
	return mixBatter(player, data, wanted)
end

-- Pip supplies only the missing basics. Start a single batch immediately so
-- a gift cannot be taken back out of the bowl or redirected to another recipe.
function actions.BasketMix(player, data, recipeId, quote)
	local busy = potBusy(data)
	if busy then return false, busy end
	local recipe = if type(recipeId) == "string" then Recipes.ById[recipeId] else nil
	if not recipe or not data.recipes[recipe.id] or data.pot.choice ~= recipe.id then
		return false, "Pick your recipe again"
	end
	local basket = Ingredients.BasketFor(data, recipe)
	if #basket.crops > 0 then return false, "Grow " .. table.concat(basket.crops, ", ") end
	-- The guided card shows how much the baker will have left. A sale
	-- can change that number even if the ingredients still cost the same.
	if type(quote) == "table" then
		if quote.coins ~= data.coins then return false, "Your Glimmer changed. Check the price again." end
		quote = quote.quote
	end
	if basket.quote ~= quote then return false, "Your basket changed. Check it again." end
	if basket.cost > data.coins then return false, "Not enough Glimmer" end
	-- Never spend or change inventory until every check has passed.
	data.coins -= basket.cost
	for id, amount in basket.fromShelf do
		if amount > 0 then add(data.ingredients, id, -amount) end
	end
	data.pot.added = table.clone(recipe.ingredients)
	return mixBatter(player, data, 1)
end
end -- manual bowl actions

do
-- Menu taps describe what was on screen. Prompt and helper actions
-- use live server state instead. Older pots held a single batch.
local TRAY_CHANGED = "The oven changed. Check it again."
local function sameBatch(actual: any, seen: any): boolean
	return actual ~= nil and type(seen) == "table" and actual.recipeId == seen.recipeId
		and (actual.readyAt or 0) == (seen.readyAt or 0)
		and (actual.batches or 1) == (seen.batches or 1)
end

-- Step 2 at a clay oven: the finished batter from the pot goes in to bake.
-- Slot is optional; without it the first free oven is used.
function actions.StartBake(_player, data, slot, seen)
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
	if seen and not sameBatch(data.pot, seen[key]) then return false, TRAY_CHANGED end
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
	local duration = Upgrades.bakeSeconds(recipe.bakeSeconds, data.upgrades)
	data.ovens[key] = {
		recipeId = recipe.id,
		readyAt = os.time() + duration,
		duration = duration,
	}
	return true, nil
end

function actions.Collect(player, data, slot, seen)
	if not isWholeNumber(slot, 1, Upgrades.ovenCount(data.upgrades)) then
		return false, "No such oven"
	end
	local key = tostring(slot)
	local oven = data.ovens[key]
	if not oven then
		return false, "That oven is empty"
	end
	if seen and not sameBatch(oven, seen[key]) then return false, TRAY_CHANGED end
	if os.time() < oven.readyAt then
		return false, "Still baking"
	end
	data.ovens[key] = nil
	data.stats.baked += 1
	-- Either result gives the baker time to return to the waiting guest.
	Carry.collected(player, oven.recipeId)
	if rng:NextNumber() < Upgrades.enchantChance(data.upgrades) then
		add(data.enchanted, oven.recipeId, 1)
		data.stats.enchanted += 1
		local recipe = Recipes.ById[oven.recipeId]
		return true, ("%s It came out Enchanted: %s!"):format(Constants.EnchantedIcon, if recipe then recipe.name else "a treat")
	end
	add(data.goods, oven.recipeId, 1)
	return true, nil
end

function actions.CollectAll(player, data, through, seen)
	-- Only Ember can request a shorter window. Use one snapshot for
	-- the whole tray so later slots cannot cross the boundary mid-loop.
	local now = os.time()
	if quiet and type(through) == "number" then now = math.min(now, through) end
	local count = Upgrades.ovenCount(data.upgrades)
	if seen then
		-- Check the whole tray before taking anything. A newly finished
		-- bake or a helper's pickup changes the count shown to the child.
		for slot = 1, count do
			local key = tostring(slot)
			local oven = data.ovens[key]
			if oven and now >= oven.readyAt then
				if not sameBatch(oven, seen[key]) then return false, TRAY_CHANGED end
			elseif seen[key] ~= nil then
				return false, TRAY_CHANGED
			end
		end
	end
	local collected = 0
	local enchantedMessage: string? = nil
	for slot = 1, count do
		local oven = data.ovens[tostring(slot)]
		if oven and now >= oven.readyAt then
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
end -- oven actions

function actions.PlantSeed(_player, data, cropId, bed)
	-- The recipe guide quotes the whole batch. The manual seed list and
	-- the gardener still choose a crop and a bed directly.
	if type(bed) == "table" then
		local offer = Ingredients.TartSeedOffer(data, Recipes.ById.StrawberryTart, bed.bed)
		if cropId ~= "Strawberries" or not offer or offer.key ~= bed.quote then
			return false, "Check your garden and seed price again."
		end
		bed = bed.bed
	end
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
	local duration = Upgrades.growSeconds(crop.growSeconds :: number, data.upgrades)
	data.garden[key] = {
		cropId = crop.id,
		duration = duration,
		readyAt = os.time() + duration,
	}
	return true, nil
end

-- One free pour per planting. Check the crop and its original deadline so
-- a late tap cannot water a replacement planted by the Gardener.
function actions.WaterBed(_player, data, bed, expected)
	if not isWholeNumber(bed, 1, Upgrades.gardenBedCount(data.upgrades)) then
		return false, "Choose one of your open beds"
	end
	local growing = data.garden[tostring(bed)]
	local crop = growing and Ingredients.ById[growing.cropId]
	if not growing or not crop or crop.source ~= "Garden" or type(expected) ~= "table"
		or expected.cropId ~= growing.cropId or expected.readyAt ~= growing.readyAt then
		return false, "That bed changed. Check your garden again!"
	end
	local now = os.time()
	if growing.readyAt <= now then return false, "Ready to pick!" end
	if growing.watered then return false, "Already watered!" end
	local duration = Upgrades.growSeconds(crop.growSeconds :: number, data.upgrades, growing.duration)
	local saved = math.min(growing.readyAt - now, 12, math.max(1, math.floor(duration / 5)))
	growing.watered = true
	growing.readyAt -= saved
	return true, ("💧 %s watered! Saved %ds."):format(crop.name, saved)
end

function actions.HarvestAll(_player, data, through)
	-- Fern can leave fresh crops for the baker. Manual picks always
	-- take every ripe bed, regardless of arguments sent by the client.
	local now = os.time()
	if quiet and type(through) == "number" then now = math.min(now, through) end
	local harvested = 0
	local picked: {[string]: number} = {}
	for bed = 1, Upgrades.gardenBedCount(data.upgrades) do
		local key = tostring(bed)
		local plot = data.garden[key]
		local crop = plot and Ingredients.ById[plot.cropId]
		if plot and now >= plot.readyAt then
			data.garden[key] = nil
			if crop then
				local amount = crop.yield or 1
				add(data.ingredients, crop.id, amount)
				if not quiet then add(picked, crop.id, amount) end
				harvested += 1
			end
		end
	end
	if harvested == 0 then
		return false, "Nothing is ripe yet"
	end
	if quiet then return true, nil end

	-- Count the actual pantry additions in garden order. A crop may
	-- ripen after a button is drawn, or Fern may already have picked it.
	local parts = {}
	local name = ""
	for _, crop in Ingredients.Garden do
		local amount = picked[crop.id]
		if amount then
			name = crop.name
			table.insert(parts, ("%d %s"):format(amount, crop.icon))
		end
	end
	if #parts == 1 then return true, ("Picked %s %s!"):format(parts[1], name) end
	if #parts > 3 then
		return true, "Picked " .. table.concat(parts, " • ", 1, 2) .. "\n" .. table.concat(parts, " • ", 3)
	end
	return true, "Picked " .. table.concat(parts, " • ")
end

-- Rebuild the whole gift before taking a treat. Only the server plan
-- supplies the slots to empty and the letter determines the reward.
function actions.GrantWish(_player, data, index, expected)
	if not isWholeNumber(index, 1, #data.wishes) or type(expected) ~= "table"
		or Wishes.key(data.wishes[index]) ~= expected.key then
		return false, "That wish has blown away"
	end
	local wish = data.wishes[index]
	local recipe = Recipes.ById[wish.recipeId]
	if not recipe or not isWholeNumber(wish.amount, 1, math.huge) then
		return false, "Check your letters again"
	end
	local parcel = Upgrades.wishParcel(data, recipe.id, wish.amount)
	if parcel.packed ~= wish.amount then
		return false, "You need more " .. recipe.name
	end
	if expected.quote ~= Upgrades.parcelQuote(parcel) then
		return false, "Your treats changed. Check the gift again."
	end
	add(data.goods, recipe.id, -parcel.plain)
	add(data.enchanted, recipe.id, -parcel.magic)
	for _, key in parcel.slots do
		data.showcase[key] = nil
	end
	data.coins += wish.reward
	data.stats.wishes += 1
	data.stats.earned += wish.reward
	table.remove(data.wishes, index)
	Wishes.refill(data)
	return true, Wishes.thanks(wish)
end

function actions.DeclineWish(_player, data, index, expected)
	if not isWholeNumber(index, 1, #data.wishes) or Wishes.key(data.wishes[index]) ~= expected then
		return false, "That wish has blown away"
	end
	table.remove(data.wishes, index)
	Wishes.refill(data)
	return true, "The letter drifts back into the well"
end

-- Rebuild the bill from the player's current stock. No yield between
-- checking the preview and paying, even if a helper is restocking.
local function sell(data: Data, extras: boolean, quote: any): (boolean, string?)
	if DayNight.isNight() then
		return false, "🌙 The shop is closed for the night. Your treats will keep until morning!"
	end
	local sale = Upgrades.shopSale(data, Recipes.List, extras)
	if type(quote) ~= "string" or quote ~= sale.quote then
		return false, "Your shop changed. Check the sale again."
	end
	if sale.count == 0 then
		return false, if extras then "No extra treats to sell" else "The shop window is empty"
	end
	for _, line in sale.lines do
		add(if line.enchanted then data.enchanted else data.goods, line.id, -line.amount)
	end
	data.coins += sale.total
	data.stats.sold += sale.count
	data.stats.earned += sale.total
	local unit = if extras then "extra" else "treat"
	return true, ("Sold %d %s%s • +%d %s"):format(sale.count, unit, if sale.count == 1 then "" else "s", sale.total, CURRENCY)
end

function actions.SellExtras(_player, data, quote)
	return sell(data, true, quote)
end

function actions.SellAll(_player, data, quote)
	return sell(data, false, quote)
end

-- The desk shows the balance after this purchase. A sale or seed purchase
-- can change that number even if there is still enough to buy the offer.
local function samePricedOffer(data: Data, quote: any, id: string, cost: number): boolean
	return type(quote) == "table" and quote.id == id and quote.cost == cost and quote.coins == data.coins
end

function actions.BuyUpgrade(_player, data, upgradeId, quote)
	if type(upgradeId) ~= "string" or not Upgrades.ById[upgradeId] then
		return false, "Unknown upgrade"
	end
	if upgradeId == "HireTeam" then
		if Workers.level(data) < Workers.HireLevel then
			return false, ("Reach level %d to unlock hiring"):format(Workers.HireLevel)
		end
		if Workers.countHired(data) == #Workers.List then
			return false, "Your whole team is here!"
		end
	end
	local level = data.upgrades[upgradeId] or 0
	local cost = Upgrades.costFor(upgradeId, level)
	if not cost then
		return false, "Already maxed out"
	end
	if upgradeId == "HireTeam" and not samePricedOffer(data, quote, upgradeId, cost) then
		return false, "Check the hiring fee again."
	end
	-- A delayed tap must never pay for the next tier or spend a changed balance.
	if upgradeId ~= "HireTeam" and (not samePricedOffer(data, quote, upgradeId, cost) or quote.level ~= level) then
		return false, "Check the new upgrade price first."
	end
	if data.coins < cost then
		return false, "Not enough " .. CURRENCY
	end
	-- Before a speed change, freeze the best estimate for older plantings.
	-- Do this only after the price and balance checks. Never move readyAt.
	if upgradeId == "GrowSpeed" and data.garden then
		for _, plant in data.garden do
			local crop = Ingredients.ById[plant.cropId]
			if crop and crop.growSeconds then
				plant.duration = Upgrades.growSeconds(crop.growSeconds, data.upgrades, plant.duration)
			end
		end
	end
	data.coins -= cost
	data.upgrades[upgradeId] = level + 1
	if upgradeId == "HireTeam" then
		return true, "Hiring unlocked! Open Staff to pick a helper."
	elseif upgradeId == "GardenBeds" then
		return true, ("Bed %d is ready to plant!"):format(Upgrades.gardenBedCount(data.upgrades))
	end
	return true, nil
end

-- Furniture and rooms for the cottage (they appear in the world via Services/Plots).
function actions.BuyItem(_player, data, itemId, quote)
	local item = if type(itemId) == "string" then Shop.ById[itemId] else nil
	if not item then
		return false, "Unknown item"
	end
	if data.owned[item.id] then
		return false, "You already have that"
	end
	if not samePricedOffer(data, quote, item.id, item.price) then
		return false, "Check the price again."
	end
	if data.coins < item.price then
		return false, "Not enough " .. CURRENCY
	end
	data.coins -= item.price
	data.owned[item.id] = true
	if item.id == "SleepyCat" then return true, "🐈 Your cat is sleeping by the fire!" end
	return true, ("%s %s is yours!"):format(item.icon, item.name)
end

-- Glass showcases ----------------------------------------------------------------------
-- Treats move from the shop window into a case's slots; visitors take them from there.

-- Preview changes are local. Only an explicit choice refreshes the case models.
local lastPattern: {[Player]: number} = {}
local function canRedecorate(player: Player): boolean
	local now = os.clock()
	if now - (lastPattern[player] or -math.huge) < 2 then return false end
	lastPattern[player] = now
	return true
end

function actions.SetBreadStyle(player, data, style)
	if type(style) ~= "string" or not table.find(Recipes.BreadStyles, style) then
		return false, "Pick a bread pattern"
	end
	if data.breadStyle == style then return false, "Already on your bread!" end
	if not canRedecorate(player) then return false, "Wait a moment and try again" end
	data.breadStyle = style
	return true, "Your loaves have a new pattern!"
end

function actions.SetTartStyle(player, data, style)
	if not data.recipes.StrawberryTart then return false, "Learn Strawberry Tart first" end
	if type(style) ~= "string" or not table.find(Recipes.TartStyles, style) then
		return false, "Pick a berry pattern"
	end
	if data.tartStyle == style then return false, "Already on your tarts!" end
	if not canRedecorate(player) then return false, "Wait a moment and try again" end
	data.tartStyle = style
	return true, "Your display tarts have a new pattern!"
end

local function caseKey(case: number, slot: number): string
	return ("%d:%d"):format(case, slot)
end

-- Bulk Fill uses ordinary treats only. Gold needs a specific Show 1
-- or an equipped gold Tool, even if the bag changes during a tap.
function actions.StockCase(player, data, caseIndex, quote)
	if not isWholeNumber(caseIndex, 1, Upgrades.showcaseCount(data.upgrades)) then
		return false, "Buy that showcase first"
	end
	local slots = Upgrades.showcaseSlots(data.upgrades)
	-- A Tool represents a whole stack. Leave one treat in the baker's
	-- hand and one open space across all cases, even for a gold Tool.
	local keep: {[string]: number}? = nil
	local keepSlot: string? = nil
	if quiet then
		local reservedId = Carry.guestTurn(player, data)
		local held, gold = Carry.held(player)
		keep = {}
		for _, recipe in Recipes.List do
			keep[recipe.id] = Carry.returnCount(player, recipe.id)
		end
		if reservedId then keep[reservedId] = math.max(1, keep[reservedId] or 0) end
		if held and ((if gold then data.enchanted else data.goods)[held] or 0) > 0 then
			if not gold then keep[held] = math.max(1, keep[held] or 0) end
			local _, key = Upgrades.firstCaseSpace(data.upgrades, data.showcase, nil)
			keepSlot = key
		end
	end
	local plan = Upgrades.fillPlan(data, Recipes.List, caseIndex, keep, keepSlot)
	if quote ~= nil and quote ~= Upgrades.fillQuote(Upgrades.caseQuote(data, caseIndex), plan) then
		return false, "The treats changed. Check the pictures again."
	end
	for _, move in plan do
		add(data.goods, move.id, -1)
		data.showcase[move.key] = {recipeId = move.id}
	end
	local placed = #plan
	if placed == 0 then
		for slot = 1, slots do
			if not data.showcase[caseKey(caseIndex, slot)] then
				if next(data.enchanted) then return false, "For gold, open Sell and pick Show 1." end
				return false, "Your shop window is empty. Bake some treats first!"
			end
		end
		return false, "This showcase is full"
	end
	return true, ("Set %d treat%s out in the showcase 🍰"):format(placed, if placed == 1 then "" else "s")
end

-- One move, no payment. A customer can buy the treat after it is displayed.
local function displayOne(data: Data, recipe: Recipes.Recipe, enchanted: boolean, onlyCase: number?, expectedKey: string?): (boolean, string)
	local pile = if enchanted then data.enchanted else data.goods
	if (pile[recipe.id] or 0) < 1 then
		return false, ("No more %s left"):format(recipe.name)
	end
	local index, key = Upgrades.firstCaseSpace(data.upgrades, data.showcase, onlyCase)
	if not index or not key then
		return false, if onlyCase then "This showcase is full" else "All your cases are full"
	end
	-- A guest can open an earlier spot, or a helper can fill this one.
	if expectedKey and expectedKey ~= key then
		return false, "The spot changed. Check the + and try again."
	end
	add(pile, recipe.id, -1)
	data.showcase[key] = { recipeId = recipe.id, enchanted = enchanted or nil }
	local star = if enchanted then Constants.EnchantedIcon .. " " else ""
	return true, ("%s %s%s is in case %d!"):format(recipe.icon, star, recipe.name, index)
end

-- The client names the spot it saw. Only the server chooses a free slot.
function actions.DisplayOne(_player, data, recipeId, offer)
	local recipe = if type(recipeId) == "string" then Recipes.ById[recipeId] else nil
	if not recipe or type(offer) ~= "table" or type(offer.enchanted) ~= "boolean"
		or type(offer.key) ~= "string" then
		return false, "Choose a treat to show"
	end
	if offer.caseIndex ~= nil and not isWholeNumber(offer.caseIndex, 1, Upgrades.showcaseCount(data.upgrades)) then
		return false, "Choose an open case"
	end
	return displayOne(data, recipe, offer.enchanted, offer.caseIndex, offer.key)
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
	return displayOne(data, recipe, enchanted, caseIndex, nil)
end

-- Takes every treat in a case back to the shop window.
function actions.ClearCase(player, data, caseIndex, quote)
	if not isWholeNumber(caseIndex, 1, Upgrades.showcaseCount(data.upgrades)) then
		return false, "No such showcase"
	end
	if type(quote) ~= "string" or quote ~= Upgrades.caseQuote(data, caseIndex) then
		return false, "The case changed. Check the treats again."
	end
	local taken = 0
	for slot = 1, Upgrades.showcaseSlots(data.upgrades) do
		local key = caseKey(caseIndex, slot)
		local item = data.showcase[key]
		if item then
			data.showcase[key] = nil
			add(if item.enchanted then data.enchanted else data.goods, item.recipeId, 1)
			if not item.enchanted then Carry.takenBack(player, item.recipeId, Workers.FirstTurnSeconds) end
			taken += 1
		end
	end
	if taken == 0 then
		return false, "That showcase is already empty"
	end
	return true, ("Case %d • %d treat%s back in your bag!"):format(caseIndex, taken, if taken == 1 then "" else "s")
end

function actions.FinishTutorial(_player, data)
	data.tutorialDone = true
	return true, nil
end

-- Shop workers -------------------------------------------------------------------------

function actions.HireWorker(_player, data, workerId, quote)
	local worker = if type(workerId) == "string" then Workers.ById[workerId] else nil
	if not worker then
		return false, "Unknown worker"
	end
	if data.workers[worker.id] then
		return false, ("%s already works for you"):format(worker.name)
	end
	-- Keep helpers from earlier saves. Only new hires need the team upgrade.
	if not Workers.canHire(data) then
		return false, ("Open hiring at level %d in Cottage Plans."):format(Workers.HireLevel)
	end
	if not samePricedOffer(data, quote, worker.id, worker.price) then
		return false, ("Meet %s again to check your Glimmer."):format(worker.name)
	end
	if data.coins < worker.price then
		return false, "Not enough " .. CURRENCY
	end
	data.coins -= worker.price
	data.workers[worker.id] = true
	return true, ("%s %s joined! Choose Find in Staff."):format(worker.icon, worker.name)
end

-- The town market ------------------------------------------------------------------

function actions.BuyMarket(player, data, stallId, quote)
	if type(stallId) ~= "string" or not Market.ById[stallId] or type(quote) ~= "table" or type(quote.id) ~= "string" then
		return false, "Check the price first."
	end
	if Market.nearby(player, CollectionService:GetTagged(Constants.StallTag), Workspace) ~= stallId then
		return false, "Walk to the " .. Market.ById[stallId].name .. " first."
	end
	local cycle = Market.cycle(Workspace:GetServerTimeNow())
	if quote.cycle ~= cycle then return false, "New stock! Check the price again." end
	local offer = nil
	local offers: { Market.Offer } = Market.stock(cycle)[stallId] or {}
	for _, candidate in offers do
		if candidate.key == quote.id then
			offer = candidate
		end
	end
	if not offer then
		return false, "That's sold out. The market restocks soon!"
	end
	-- The same item can return at a new price. A delayed second payment
	-- must also fail if a sale restored the previous Glimmer balance.
	local bought = if data.market.cycle == cycle then data.market.bought[offer.key] or 0 else 0
	if not samePricedOffer(data, quote, offer.key, offer.price) or quote.amount ~= offer.amount or quote.bought ~= bought then
		return false, "Check the price and pack again."
	end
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
	if data.market.cycle ~= cycle then data.market = { cycle = cycle, bought = {} } end
	data.coins -= offer.price
	data.market.bought[offer.key] = bought + 1
	local item = if offer.kind == "Decor" then Decor.ById[offer.id] else nil
	if item then
		data.owned[offer.id] = true
		-- Set it out straight away if there's room.
		if #data.decor < Decor.Spots then
			table.insert(data.decor, offer.id)
			return true, ("%s %s is on display at home!"):format(item.icon, item.name)
		end
		return true, ("%s %s is yours! Pick Furnish to set it out."):format(item.icon, item.name)
	end
	add(data.ingredients, offer.id, offer.amount)
	local ingredient = Ingredients.ById[offer.id]
	return true, ("Bought %d %s %s"):format(offer.amount, ingredient.icon, ingredient.name)
end

-- Set a decoration out in the cottage, or put it away.
function actions.ToggleDecor(_player, data, decorId, setOut)
	local item = if type(decorId) == "string" then Decor.ById[decorId] else nil
	if not item or not data.owned[item.id] then
		return false, "You don't have that decoration"
	end
	local index = table.find(data.decor, item.id)
	if setOut ~= (index == nil) then return false, "Check your decorations again." end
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

function actions.LearnRecipe(_player, data, recipeId, quote)
	local recipe = if type(recipeId) == "string" then Recipes.ById[recipeId] else nil
	if not recipe then
		return false, "Unknown recipe"
	end
	if data.recipes[recipe.id] then
		return false, "Already learned"
	end
	if recipe.id == Recipes.PicnicId then
		return false, ("Sell %d treats for Pip's recipe"):format(Recipes.PicnicGoal)
	end
	if data.stats.wishes < recipe.wishesNeeded then
		return false, ("Grant %d wishes to unlock this page"):format(recipe.wishesNeeded)
	end
	if data.coins < recipe.unlockPrice then
		return false, "Not enough " .. CURRENCY
	end
	local budget = Ingredients.LessonBudget(data, recipe, Upgrades.gardenBedCount(data.upgrades))
	if quote ~= budget.quote then
		return false, "Your budget changed. Check the recipe again."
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

-- The recipe an apprentice should mix: the last one again if possible, otherwise the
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

quick.Oven = function(player: Player, data: Data, seen: any): (boolean, string?)
	-- Physical prompts carry the server's ready set. An empty set means
	-- Bake. A tray finishing during the dispatch cannot change that tap.
	local collect = seen and next(seen) ~= nil
	if not seen then
		for slot = 1, Upgrades.ovenCount(data.upgrades) do
			local oven = data.ovens[tostring(slot)]
			if oven and os.time() >= oven.readyAt then collect = true break end
		end
	end
	if collect then
		local ok, message = actions.CollectAll(player, data, nil, seen)
		return ok, message or "Fresh from the oven! 🍰"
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
	return false, "The oven is empty. Mix batter at your pot first!"
end

quick.Garden = function(player: Player, data: Data, _extra: any): (boolean, string?)
	return actions.HarvestAll(player, data)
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

-- Pot and oven menus belong to separate workstations, even when one is empty.
function Bakery.needsChoice(player: Player, stationId: string, caseIndex: number?, actionText: string?): (string?, {[string]: any}?)
	local data = PlayerData.get(player)
	if not data then
		return nil, nil
	end
	if stationId == "Pot" then
		return "Pot", nil
	elseif stationId == "Oven" then
		-- A timer can end before the next sign refresh. A stale action
		-- opens the free oven view instead of moving a different batch.
		local now, baking, ready = os.time(), 0, 0
		local count = Upgrades.ovenCount(data.upgrades)
		local seen = {}
		for slot = 1, count do
			local key = tostring(slot)
			local oven = data.ovens[key]
			if oven and oven.readyAt <= now then
				ready += 1
				seen[key] = oven
			elseif oven then
				baking += 1
			end
		end
		local batter = if data.pot.recipeId and (data.pot.readyAt or 0) <= now then data.pot.batches or 1 else 0
		if (ready == 0 and (batter == 0 or baking == count))
			or actionText ~= Constants.ovenAction(ready, baking, count, batter) then
			return "Oven", nil
		end
		return nil, seen
	elseif stationId == "Case" and caseIndex then
		-- A full shelf opens the same free view as F. Never spill a held
		-- treat into another case, even if it has room.
		if not Upgrades.firstCaseSpace(data.upgrades, data.showcase, caseIndex) then return "Display", nil end
		if not next(data.goods) and (not next(data.enchanted) or not Carry.held(player)) then return "Display", nil end
	elseif stationId == "Garden" then
		for bed = 1, Upgrades.gardenBedCount(data.upgrades) do
			local growing = data.garden[tostring(bed)]
			if growing and os.time() >= growing.readyAt then
				return nil, nil
			end
		end
		return "Garden", nil
	end
	return nil, nil
end

-- Stations whose E key does a quick action (the rest just open their menu).
Bakery.QuickStations = QUICK_STATION

local lastRequest: { [Player]: number } = {}

-- After a collection, the same physical button can immediately mean
-- Bake instead. Let the new prompt settle before accepting another tap.
local ovenAfter: {[Player]: number} = {}
local function ovenChanged(player: Player)
	ovenAfter[player] = os.clock() + 0.7
end

function Bakery.ovenSettling(player: Player): boolean
	local untilTime = ovenAfter[player]
	return untilTime ~= nil and os.clock() < untilTime
end

-- Placing the last copy unequips the Tool. A second tap would otherwise
-- switch to filling the case with the remaining ordinary treats.
local caseAfter: {[Player]: number} = {}
function Bakery.caseSettling(player: Player): boolean
	return os.clock() < (caseAfter[player] or 0)
end

-- A case can take at most one shelf set. Replicate only that much
-- ordinary stock, and protect a queued View tap as new treats arrive.
function Bakery.syncCase(player: Player, data: Data)
	local capacity = Upgrades.showcaseSlots(data.upgrades)
	local supply = 0
	for _, recipe in Recipes.List do
		supply += count(data.goods, recipe.id)
		if supply >= capacity then
			supply = capacity
			break
		end
	end
	local previous = player:GetAttribute("CaseFillCount")
	if previous ~= supply then
		if previous == 0 and supply > 0 then caseAfter[player] = os.clock() + 0.7 end
		player:SetAttribute("CaseFillCount", supply)
	end
	local goldOnly = supply == 0 and next(data.enchanted) ~= nil
	if (player:GetAttribute("CaseGoldOnly") == true) ~= goldOnly then
		player:SetAttribute("CaseGoldOnly", goldOnly)
	end
end

-- Only Main.hookPrompt supplies a holder. The request remote forwards exactly a and b.
function Bakery.handle(player: Player, action: any, a: any, b: any, holder: BasePart?): (boolean, string?)
	local now = os.clock()
	-- The guide sends completion once, sometimes alongside a station tap.
	-- Only its first transition is independent of the station cooldown.
	local data = PlayerData.get(player)
	if action ~= "FinishTutorial" or not data or data.tutorialDone then
		if now - (lastRequest[player] or 0) < 0.05 then
			return false, "Slow down a little"
		end
		lastRequest[player] = now
	end
	if not data then
		return false, "Your cottage is still loading"
	end
	local handler = if type(action) == "string" then actions[action] else nil
	if not handler or action == "StartMix" or action == "FirstBake" then
		return false, "Unknown action"
	end
	local station = NEEDS_STATION[action]
	if action == "Quick" then
		if not holder or type(a) ~= "string" or not QUICK_STATION[a] or holder:GetAttribute("BakeryStation") ~= a then
			return false, "Use the prompt at your station"
		end
		station = QUICK_STATION[a]
	elseif action == "BuyItem" or action == "ToggleDecor" then
		-- Both doors disappear once bought. The desk always stays available.
		if not Plots.nearStation(player, DESK.kinds, DESK.range, holder) then station = ROOM_DOOR end
	elseif action == "BuyUpgrade" then
		-- The panel can only narrow the server's check to a matching machine.
		local panel = if type(b) == "table" then b.panel else nil
		station = DESK
		if a == "GardenBeds" then
			station = BED_PLANS
		elseif a == "Ovens" and panel == "Oven" then
			station = OVEN
		elseif a == "PotSize" and panel == "Pot" then
			station = POT
		elseif (a == "Showcases" or a == "ShowcaseShelves") and panel == "Display" then
			station = DISPLAY
		end
	end
	if station and not Plots.nearStation(player, station.kinds, station.range, holder) then
		return false, ("Walk over to %s first"):format(station.where)
	end
	if (action == "StartBake" or action == "Collect" or action == "CollectAll") and type(b) ~= "table" then
		return false, "Check the oven first."
	end
	-- Only the Sell panel requests StockCase directly. Physical prompts
	-- and helpers plan their own moves from the current server state.
	if action == "StockCase" and type(b) ~= "string" then
		return false, "Check the case first."
	end
	local ok, message = handler(player, data, a, b)
	if ok then
		if station == OVEN then ovenChanged(player) end
		if (action == "Quick" and a == "Case") or action == "PlaceTreat" or action == "StockCase" or action == "DisplayOne" or action == "ClearCase" then
			caseAfter[player] = now + 0.7
		end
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
	local pouring = action == "Quick" and a == "Pot" and data.pot.recipeId ~= nil
	quiet = true
	local ok, result, message = pcall(handler, player, data, a, b)
	quiet = false
	if not ok then
		warn("[Bakery] worker action failed:", result)
		return false, nil
	end
	if result then
		if pouring or action == "CollectAll" then ovenChanged(player) end
		PlayerData.changed(player)
	end
	return result, message
end

function Bakery.forget(player: Player)
	lastRequest[player] = nil
	ovenAfter[player] = nil
	caseAfter[player] = nil
	lastPattern[player] = nil
end

return Bakery
