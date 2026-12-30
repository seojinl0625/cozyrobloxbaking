--!strict
-- Wish letters: storybook customers ask for a few of one treat and pay more than
-- the shop window does. Granting wishes is also what unlocks new recipes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Constants = require(Shared:WaitForChild("Constants"))
local Customers = require(Config:WaitForChild("Customers"))
local Recipes = require(Config:WaitForChild("Recipes"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

type Data = PlayerData.Data
type Wish = PlayerData.Wish

local REWARD_MULTIPLIER = 1.75 -- versus selling the same treats in the shop window
local REWARD_BONUS = 5

local rng = Random.new()

local Wishes = {}

-- Identical letters can be neighbours. Issue a distinct number per live
-- letter without storing any of these session identifiers in player saves.
local sequence = 0
local keys: {[Wish]: number} = setmetatable({}, {__mode = "k"}) :: any
function Wishes.key(wish: Wish): number
	local key = keys[wish]
	if not key then
		sequence += 1
		key = sequence
		keys[wish] = key
	end
	return key
end

function Wishes.keys(data: Data): {number}
	local result = {}
	for i, wish in data.wishes do
		result[i] = Wishes.key(wish)
	end
	return result
end

-- Short notes fit the gift card on a phone. Each writer has a different voice.
local replies: {[string]: string} = {
	Wren = "Chirp! Thank you!",
	Pip = "A feast for a knight!",
	Puddle = "A royal feast! Ribbit!",
	MothQueen = "My lanterns glow for you!",
	Bramble = "A little bite of magic!",
	Bruin = "Worth waking up for!",
	Nettle = "Special delivery! Thanks!",
	Thistledown = "A picnic fit for a queen!",
	Mossback = "You made my day!",
}

function Wishes.thanks(wish: Wish): string
	local author = Customers.ById[wish.customerId]
	return ("%s  +%d %s\n%s"):format(if author then author.name else "Wish granted", wish.reward,
		Constants.CurrencyIcon, replies[wish.customerId] or "Thank you, baker!")
end

local function reward(recipe: Recipes.Recipe, amount: number): number
	return math.floor(recipe.sellPrice * amount * REWARD_MULTIPLIER + REWARD_BONUS)
end

function Wishes.make(data: Data): Wish
	local known = {}
	for _, recipe in Recipes.List do
		if data.recipes[recipe.id] then
			table.insert(known, recipe)
		end
	end
	-- Lean towards the newest recipes the player knows, so wishes keep up with them.
	local index = math.max(1, #known - rng:NextInteger(0, 2))
	local recipe = known[index]
	local amount = rng:NextInteger(1, if recipe.sellPrice >= 150 then 2 else 3)
	local customer = Customers.List[rng:NextInteger(1, #Customers.List)]
	return {
		customerId = customer.id,
		recipeId = recipe.id,
		amount = amount,
		reward = reward(recipe, amount),
		reason = customer.reasons[rng:NextInteger(1, #customer.reasons)],
	}
end

-- Drop wishes that no longer make sense and top the well back up.
function Wishes.refill(data: Data)
	for i = #data.wishes, 1, -1 do
		local wish = data.wishes[i]
		if type(wish) ~= "table" or not Recipes.ById[wish.recipeId] or not Customers.ById[wish.customerId] then
			table.remove(data.wishes, i)
		end
	end
	-- A new baker can use the second starter loaf. Keep existing mail intact.
	if #data.wishes == 0 and data.stats.wishes == 0 then
		local bread = Recipes.ById[Recipes.StarterId]
		table.insert(data.wishes, {
			customerId = "Wren", recipeId = bread.id, amount = 1,
			reward = reward(bread, 1), reason = "for my nestlings' first flight",
		})
	end
	while #data.wishes < Constants.WishSlots do
		table.insert(data.wishes, Wishes.make(data))
	end
end

return Wishes
