-- Run the production worker actions with one profile and a deterministic clock.
--[[Kitchen]]
root.Position.X=45 -- outside both the kitchen and garden
local Vector3={new=function() return {} end}
local Staff=(function() --[[Staff]] end)()
local data, changes = nil, 0
local PlayerData = {
	get = function(p) assert(p == player) return data end,
	changed = function(p) assert(p == player) changes += 1 end,
}
local jobs = {}
--[[Quick]]
--[[Run]]
--[[Jobs]]

local function ready(id)
	return {cropId=id, readyAt=now}
end
local function reset(coins, choice)
	changes = 0
	data = {pot={last="CountryBread"}, recipes={CountryBread=true,StrawberryTart=true,Macarons=true},
		coins=coins, ingredients={}, upgrades={}, garden={}, ovens={}, goods={}, enchanted={}, showcase={}}
	if choice then assert(actions.ChoosePotRecipe(player,data,choice)) end
end

-- End shared helper setup
-- The last loaf would be affordable, but the player chose tart and left to shop.
reset(9,"StrawberryTart")
data.ingredients = {Flour=2,Milk=1}
assert(not jobs.Apprentice(player,data) and changes==0)
assert(data.pot.choice=="StrawberryTart" and not data.pot.recipeId and data.ingredients.Flour==2)
data.pot.added = {Sugar=1}
assert(not jobs.Apprentice(player,data) and data.pot.added.Sugar==1 and changes==0)

-- Exact change survives harvesting, then the child mixes and Maple pours.
reset(9,"StrawberryTart")
data.garden["1"]=ready("Strawberries")
assert(jobs.Gardener(player,data) and changes==1 and not data.garden["1"])
local basket=Ingredients.BasketFor(data,Recipes.ById.StrawberryTart)
assert(data.coins==9 and basket.cost==9 and #basket.crops==0)
quiet=true
assert(actions.BasketMix(player,data,"StrawberryTart",basket.quote) and data.coins==0)
assert(not jobs.Apprentice(player,data) and changes==1)
now=data.pot.readyAt
assert(jobs.Apprentice(player,data)=="Poured 1" and data.ovens["1"].recipeId=="StrawberryTart")
assert(not data.pot.choice and changes==2)
data.ingredients={Flour=2,Milk=1}
assert(jobs.Apprentice(player,data)=="Mixing "..Recipes.ById.CountryBread.icon and data.pot.recipeId=="CountryBread" and changes==3)

-- Two ripe beds compete for just one surplus seed. Recheck after each purchase.
reset(15,"StrawberryTart")
data.garden={["1"]=ready("Strawberries"),["2"]=ready("Strawberries")}
assert(jobs.Gardener(player,data):find("-6") and changes==2)
assert(data.ingredients.Strawberries==8 and data.coins==9 and data.garden["1"] and not data.garden["2"])
assert(not jobs.Gardener(player,data) and changes==2)

-- Leave the sole available bed for pistachios, even with plenty of money.
reset(100,"Macarons")
data.garden={["1"]=ready("Strawberries"),["2"]={cropId="Cocoa",readyAt=now+20},
	["3"]=ready("Pistachios")} -- locked bed
assert(jobs.Gardener(player,data) and data.coins==100 and not data.garden["1"])
assert(not data.ingredients.Pistachios and actions.PlantSeed(player,data,"Pistachios",1))
-- Two free beds, but reserve 14 for basics plus 6 for the missing berries.
reset(35,"Macarons")
data.garden["1"]=ready("Pistachios")
assert(jobs.Gardener(player,data) and data.coins==35 and not data.garden["1"])
assert(actions.PlantSeed(player,data,"Strawberries",1) and data.coins==29)
-- The growing berries already cover that seed. Spend only the new surplus.
data.coins=30
data.garden["2"]=ready("Pistachios")
assert(jobs.Gardener(player,data) and data.coins==14 and data.garden["2"].readyAt>now)

-- Pip's rescue loaf is free. Keep the last few coins while it is selected.
reset(6,"CountryBread")
data.garden["1"]=ready("Strawberries")
assert(Ingredients.BasketFor(data,Recipes.ById.CountryBread).gift)
assert(jobs.Gardener(player,data) and data.coins==6 and not data.garden["1"])
reset(6)
data.garden["1"]=ready("Strawberries")
assert(jobs.Gardener(player,data) and data.coins==0 and data.garden["1"].readyAt>now)

-- Maple pours only into available ovens. Ember counts completed treats,
-- including gold, and Clementine reports cases rather than individual items.
reset(0)
data.stats={baked=11,enchanted=0}
data.pot={recipeId="CountryBread",batches=3,readyAt=now}
data.upgrades={Ovens=1}
assert(jobs.Apprentice(player,data)=="Poured 2" and data.pot.batches==1)
assert(not jobs.Apprentice(player,data) and not jobs.OvenKeeper(player,data))
now=data.ovens["1"].readyAt
rng.NextNumber=function() return 0 end
assert(jobs.OvenKeeper(player,data)=="Collected 2" and data.stats.baked==13)
assert(not jobs.OvenKeeper(player,data) and not jobs.Shopkeeper(player,data))
data.goods.CountryBread=2
assert(jobs.Shopkeeper(player,data)=="Stocked 1 case" and data.enchanted.CountryBread==2)
assert(not jobs.Shopkeeper(player,data))
