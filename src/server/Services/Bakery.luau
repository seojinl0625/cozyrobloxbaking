--!strict
-- The core loop: buy basics + grow magic crops -> bake in hearth ovens -> collect
-- (sometimes Enchanted!) -> grant wishes or sell -> learn recipes and upgrade.
-- Every client request lands in Bakery.handle and is validated here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Ingredients = require(Config:WaitForChild("Ingredients"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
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
	local ingredient = type(ingredientId) == "string" and Ingredients.ById[ingredientId]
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

function actions.StartBake(_player, data, recipeId, slot)
	local recipe = type(recipeId) == "string" and Recipes.ById[recipeId]
	if not recipe then
		return false, "Unknown recipe"
	end
	if not data.recipes[recipe.id] then
		return false, "You haven't learned that recipe yet"
	end
	if not isWholeNumber(slot, 1, Upgrades.ovenCount(data.upgrades)) then
		return false, "No such hearth"
	end
	local key = tostring(slot)
	if data.ovens[key] then
		return false, "That hearth is busy"
	end
	for ingredientId, needed in recipe.ingredients do
		if count(data.ingredients, ingredientId) < needed then
			return false, "Missing " .. Ingredients.ById[ingredientId].name
		end
	end
	for ingredientId, needed in recipe.ingredients do
		add(data.ingredients, ingredientId, -needed)
	end
	data.ovens[key] = {
		recipeId = recipe.id,
		readyAt = os.time() + Upgrades.bakeSeconds(recipe.bakeSeconds, data.upgrades),
	}
	return true, nil
end

function actions.Collect(_player, data, slot)
	if not isWholeNumber(slot, 1, Upgrades.ovenCount(data.upgrades)) then
		return false, "No such hearth"
	end
	local key = tostring(slot)
	local oven = data.ovens[key]
	if not oven then
		return false, "That hearth is empty"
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
	local crop = type(cropId) == "string" and Ingredients.ById[cropId]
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

function actions.LearnRecipe(_player, data, recipeId)
	local recipe = type(recipeId) == "string" and Recipes.ById[recipeId]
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
	local handler = type(action) == "string" and actions[action]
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
