--!strict
-- The core loop: buy ingredients -> bake in ovens -> collect -> sell -> upgrade.
-- Every client request lands in Bakery.handle and is validated here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Ingredients = require(Config:WaitForChild("Ingredients"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Upgrades = require(Config:WaitForChild("Upgrades"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

type Data = PlayerData.Data
type Result = (boolean, string?)

local MAX_BUY_AMOUNT = 99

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

local actions: { [string]: (Player, Data, any, any) -> Result } = {}

-- Asks for a fresh snapshot (the client calls this once its UI is ready).
function actions.Sync(_player, _data)
	return true, nil
end

function actions.BuyIngredient(_player, data, ingredientId, amount)
	local ingredient = type(ingredientId) == "string" and Ingredients.ById[ingredientId]
	if not ingredient then
		return false, "Unknown ingredient"
	end
	amount = amount or 1
	if not isWholeNumber(amount, 1, MAX_BUY_AMOUNT) then
		return false, "Bad amount"
	end
	local cost = ingredient.price * amount
	if data.coins < cost then
		return false, "Not enough coins"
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
		return false, "No such oven"
	end
	local key = tostring(slot)
	if data.ovens[key] then
		return false, "That oven is busy"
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
	add(data.goods, oven.recipeId, 1)
	data.stats.baked += 1
	return true, nil
end

function actions.CollectAll(player, data)
	local collected = 0
	for slot = 1, Upgrades.ovenCount(data.upgrades) do
		local oven = data.ovens[tostring(slot)]
		if oven and os.time() >= oven.readyAt then
			actions.Collect(player, data, slot)
			collected += 1
		end
	end
	if collected == 0 then
		return false, "Nothing is ready yet"
	end
	return true, nil
end

function actions.SellAll(_player, data)
	local earned = 0
	local sold = 0
	for recipeId, amount in data.goods do
		local recipe = Recipes.ById[recipeId]
		if recipe then
			earned += Upgrades.sellPrice(recipe.sellPrice, data.upgrades) * amount
			sold += amount
		end
	end
	if sold == 0 then
		return false, "Your display case is empty"
	end
	data.goods = {}
	data.coins += earned
	data.stats.sold += sold
	data.stats.earned += earned
	return true, ("Sold %d for %d coins"):format(sold, earned)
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
		return false, "Not enough coins"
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
	if data.coins < recipe.unlockPrice then
		return false, "Not enough coins"
	end
	data.coins -= recipe.unlockPrice
	data.recipes[recipe.id] = true
	return true, ("Learned %s!"):format(recipe.name)
end

local lastRequest: { [Player]: number } = {}

function Bakery.handle(player: Player, action: any, a: any, b: any): Result
	local now = os.clock()
	if now - (lastRequest[player] or 0) < 0.05 then
		return false, "Slow down a little"
	end
	lastRequest[player] = now

	local data = PlayerData.get(player)
	if not data then
		return false, "Your bakery is still loading"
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
