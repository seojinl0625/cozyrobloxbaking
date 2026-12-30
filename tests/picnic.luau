-- Use the real save, sales, recipe and baking paths for a returning bakery.
local task = {spawn=function(fn,...) fn(...) end}
local legacy = {coins=55, stats={sold=12}, recipes={StrawberryTart=true}}
local storeMock = {GetAsync=function(_,key)
	if key=="player_1" then return legacy end
end}
local DataStoreService={GetDataStore=function() return storeMock end}
--[[Profiles]]
local id = Recipes.PicnicId
local seen = 0
PlayerData.onChanged(function(_,data)
	assert((data.recipes[id]==true)==(data.stats.sold>=5))
	seen+=1
end)
local old = {UserId=1,Parent=true}
load(old)
local restored = PlayerData.get(old)
assert(restored.coins==55 and restored.recipes.StrawberryTart and restored.recipes[id])
assert(not next(restored.goods) and seen==1)

local baker = {UserId=2,Parent=true}
load(baker)
local d = PlayerData.get(baker)
d.stats.wishes=30
d.goods.CountryBread=4
assert(actions.SellAll(baker,d,Upgrades.shopSale(d,Recipes.List,false).quote))
PlayerData.changed(baker)
local balance=d.coins
assert(d.stats.sold==4 and not d.recipes[id])
assert(not actions.LearnRecipe(baker,d,id) and not actions.ChoosePotRecipe(baker,d,id))
assert(d.coins==balance and not d.pot.choice)
d.goods.CountryBread=3
d.wishes={{recipeId="CountryBread",amount=1}}
assert(actions.SellExtras(baker,d,Upgrades.shopSale(d,Recipes.List,true).quote))
assert(d.goods.CountryBread==1)
PlayerData.changed(baker)
PlayerData.changed(baker)
assert(d.stats.sold==6 and d.recipes[id] and d.coins==balance+28 and seen==5)
assert(not actions.LearnRecipe(baker,d,id))
assert(actions.ChoosePotRecipe(baker,d,id))
d.ingredients={}
local offer=Ingredients.BasketFor(d,Recipes.ById[id])
assert(offer.cost==9 and #offer.crops==0)
assert(actions.BasketMix(baker,d,id,offer.quote))
now=d.pot.readyAt
assert(actions.StartBake(baker,d,1))
assert(d.ovens["1"].readyAt==now+15)
now+=15
assert(actions.Collect(baker,d,1) and d.goods[id]==1)
assert(actions.SellExtras(baker,d,Upgrades.shopSale(d,Recipes.List,true).quote))
PlayerData.changed(baker)
assert(d.stats.sold==7 and d.coins==balance+28-9+20)

local builders,Palette={},{}
local CFrame={Angles=function() end}
local Vector3={new=function(x,y,z) return {X=x,Y=y,Z=z} end}
local function disc() end
local function puck() end
local function blob(parts,name,x,y,z,size)
	assert(math.sqrt(x*x+z*z)+math.max(size.X,size.Z)/2<=1.051)
	parts[name]=(parts[name] or 0)+1
	return {}
end
--[[Cookie]]
local parts={}
builders[id](parts)
assert(parts.Toe==4 and parts.Paw==1 and parts.Heel==2 and parts.Scallop==14)
