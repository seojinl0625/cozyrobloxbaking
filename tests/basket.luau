-- Test the basket through the real dispatcher, using simulated time and pot range.
local quiet = true
local Color3 = {fromRGB=function() return {} end}
local Constants = {MixSeconds=5}
local CURRENCY = "glimmer"
local RobuxShop = {plan=function() return nil end}
local Recipes = (function() --[[Recipes]] end)()
local Upgrades = (function() --[[Upgrades]] end)()
local Ingredients = (function() --[[Ingredients]] end)()
local player, nearby, time, changes = {}, true, 1, 0
local epoch = 100
local os = {clock=function() time+=1 return time end, time=function() return epoch end}
local data
local PlayerData = {
	get=function() return data end,
	changed=function() changes+=1 end,
}
local Plots = {nearStation=function(_, kinds, range)
	assert((kinds.Pot and range==9) or (kinds.Garden and range==10))
	return nearby
end}
--[[Station]]
--[[Actions]]
--[[Dispatcher]]
local function reset(coins, id)
	id = id or "CountryBread"
	data = {coins=coins, garden={}, pot={choice=id}, ingredients={}, ovens={}, showcase={}, goods={},
		enchanted={}, upgrades={PotSize=3}, recipes={[id]=true}}
	changes = 0
end
local function quote()
	return Ingredients.BasketFor(data,Recipes.ById[data.pot.choice])
end
local function mix(ticket)
	return Bakery.handle(player,"BasketMix",data.pot.choice,ticket)
end
reset(10)
local paid=quote()
assert(paid.cost==7 and #paid.basics==2 and not paid.gift)
nearby=false
assert(not mix(paid.quote))
nearby=true
assert(not mix(0) and not mix({}))
data.recipes.CountryBread=nil
assert(not mix(paid.quote))
data.recipes.CountryBread=true
assert(not Bakery.handle(player,"BasketMix","Melonpan",paid.quote))
assert(data.coins==10 and changes==0)
assert(mix(paid.quote) and data.coins==3 and changes==1)
assert(data.pot.batches==1 and data.pot.readyAt==105 and not mix(paid.quote))
assert(data.coins==3 and changes==1)
reset(8)
data.pot.added={Flour=1}
data.ingredients={Flour=2, Sugar=3}
assert(not mix(paid.quote) and data.coins==8 and data.pot.added.Flour==1)
assert(quote().cost==3 and mix(quote().quote))
assert(data.coins==5 and data.ingredients.Flour==1 and data.ingredients.Sugar==3)
reset(0)
data.ingredients={Milk=1,Flour=1}
local help=quote()
assert(help.gift and help.cost==0)
for _,field in {"goods","enchanted","showcase","ovens"} do
	data[field].slot=1
	assert(not quote().gift and not mix(help.quote) and not mix(quote().quote))
	data[field].slot=nil
end
data.coins=5
assert(not mix(help.quote) and data.coins==5)
data.coins=0
assert(mix(help.quote) and not next(data.ingredients) and not data.pot.added)
assert(data.pot.batches==1 and data.coins==0 and not mix(help.quote))
reset(25,"StrawberryTart")
assert(#quote().crops==1 and not mix(quote().quote) and data.coins==25)
data.ingredients.Strawberries=3
assert(quote().cost==9 and mix(quote().quote))
assert(data.ingredients.Strawberries==1 and data.coins==16)
reset(0)
data.ingredients={Flour=8,Milk=4}
data.pot.added={Milk=1}
assert(not actions.StartMix(player,data,"CountryBread",1))
assert(data.pot.added.Milk==1 and data.ingredients.Milk==4)
assert(not quote().gift and quote().cost==0 and mix(quote().quote))
assert(data.ingredients.Flour==6 and data.ingredients.Milk==4 and data.pot.batches==1)

-- A delayed guided payment must match the whole displayed subtraction.
for _,balance in {10,12} do
	reset(11,"StrawberryTart")
	data.ingredients.Strawberries=4
	local seen={quote=quote().quote,coins=11}
	data.coins=balance
	assert(not mix(seen) and data.coins==balance and changes==0)
	assert(data.ingredients.Strawberries==4 and not data.pot.recipeId and not data.pot.added)
	seen.coins=balance
	nearby=false
	assert(not mix(seen))
	nearby=true
	assert(not mix({quote=seen.quote}) and not mix({coins=balance}) and not mix({coins=tostring(balance),quote=seen.quote}))
	assert(mix(seen) and not mix(seen) and changes==1)
	assert(data.coins==balance-9 and data.ingredients.Strawberries==2 and data.pot.recipeId=="StrawberryTart")
end
reset(11,"StrawberryTart")
data.ingredients.Strawberries=2
do
	local seen={quote=quote().quote,coins=11}
	data.ingredients.Flour=1
	assert(not mix(seen) and changes==0 and data.coins==11 and data.ingredients.Flour==1)
	data.ingredients.Butter,data.ingredients.Sugar=1,1
	assert(not mix(seen) and data.ingredients.Strawberries==2 and not data.pot.recipeId)
	assert(mix(quote().quote) and changes==1 and data.coins==11 and not next(data.ingredients))
end

-- Exercise the actual offer and callback independently of Roblox layout.
local state, currentPanel, CURRENCY = {}, "Pot", "✨"
local Palette, UDim2 = {}, {fromOffset=function() return {} end}
local caption, label, activate
local Widgets = {
	row=function(_,_,_,_,hint)
		caption, label, activate = hint,nil,nil
		return {FindFirstChild=function() return {} end}, {}
	end,
	rowButton=function(_,text,enabled,callback)
		assert(enabled)
		label, activate = text, callback
		return {}
	end,
}
local function request(action,id,ticket)
	if action=="BasketMix" then
		assert(id==data.pot.choice and mix(ticket))
	elseif action=="BuyUpgrade" then
		assert(currentPanel=="Garden" and id=="GardenBeds" and Bakery.handle(player,action,id,ticket))
	else
		assert(currentPanel=="Garden" and (action=="PlantSeed" or action=="HarvestAll" or action=="WaterBed"))
		assert(Bakery.handle(player,action,id,ticket))
	end
end
--[[Garden]]
--[[Offer]]
local function show(panel)
	currentPanel=panel
	state.data=data
	potRow(0,1)
end
reset(7)
show("Oven")
assert(not activate)
show("Pot")
assert(label=="Buy & mix 7 ✨" and caption:find("Flour") and caption:find("Milk"))
activate() -- guard starts when the offer appears
assert(data.coins==7 and changes==0)
uiTime+=1
local previousData=state.data
local send=activate
currentPanel="Oven"
send()
currentPanel="Pot"
state.data=table.clone(previousData)
send()
assert(data.coins==7 and changes==0)
state.data=previousData
send()
send()
assert(data.coins==0 and data.pot.batches==1 and changes==1)
uiTime+=1
reset(0)
show("Pot")
assert(label=="Free mix")
data.goods.CountryBread=1
show("Pot")
assert(not activate and caption:find("Need 7 more"))
reset(30,"StrawberryTart")
show("Pot")
assert(label=="Garden" and caption:find("Strawberries"))
--[[TripTests]]
