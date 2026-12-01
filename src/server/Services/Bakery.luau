--!strict
-- The core loop: buy basics + grow magic crops -> mix batter in the enchanted pot ->
-- bake it in a clay oven -> collect
-- (sometimes Enchanted!) -> grant wishes or sell -> learn recipes and upgrade.
-- Every client request lands in Bakery.handle and is validated here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Ingredients = require(Config:WaitForChild("Ingredients"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Shop = require(Config:WaitForChild("Shop"))
local Constants = require(Shared:WaitForChild("Constants"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Wishes = require(script.Parent:WaitForChild("Wishes"))

type Data = PlayerData.Data

local MAX_BUY_AMOUNT = 99
local CURRENCY = Constants.CurrencyName:lower()

local rng = Random.new()

local Bakery = {}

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
function actions.StartMix(_player, data, recipeId)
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
	for ingredientId, needed in recipe.ingredients do
		if count(data.ingredients, ingredientId) < needed then
			return false, "Missing " .. Ingredients.ById[ingredientId].name
		end
	end
	for ingredientId, needed in recipe.ingredients do
		add(data.ingredients, ingredientId, -needed)
	end
	data.pot = { recipeId = recipe.id, readyAt = os.time() + Constants.MixSeconds, last = recipe.id }
	return true, ("The spoon starts stirring %s batter all by itself..."):format(recipe.name)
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
	data.pot = { last = recipe.id }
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
		local ok, message = actions.StartBake(player, data, nil)
		if ok then
			return true, ("%s batter poured into the clay oven 🔥"):format(if recipe then recipe.name else "The")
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
			return true, enchantedMessage or "Fresh from the oven! Your treats are in the shop window 🧁"
		end
	end
	if data.pot.recipeId and os.time() >= (data.pot.readyAt or 0) then
		local recipe = Recipes.ById[data.pot.recipeId]
		local ok, message = actions.StartBake(player, data, nil)
		if ok then
			return true, ("%s is baking 🔥"):format(if recipe then recipe.name else "Your batter")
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

-- Stations whose E key does a quick action (the rest just open their menu).
Bakery.QuickStations = { Pot = true, Oven = true, Garden = true, Bed = true }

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
	if not handler then
		return false, "Unknown action"
	end
	local ok, message = handler(player, data, a, b)
	if ok then
		PlayerData.changed(player)
	end
	return ok, message
end

function Bakery.forget(player: Player)
	lastRequest[player] = nil
end

return Bakery
