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
		reward = math.floor(recipe.sellPrice * amount * REWARD_MULTIPLIER + REWARD_BONUS),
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
	while #data.wishes < Constants.WishSlots do
		table.insert(data.wishes, Wishes.make(data))
	end
end

return Wishes
