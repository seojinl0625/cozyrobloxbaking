-- Drive the production schedule, payment and showcase code without Roblox rendering.
local data = {
	breadStyle="Sun",coins=30, stats={sold=0, earned=0}, showcase={}, goods={}, enchanted={}, upgrades={},
	tutorialDone=false, owned={}, decor={},
}
local state = {nextAt=100, customers={}, reserved={}}
local changed, notes, taken = 0, {}, 0
local PlayerData = {
	get=function() return data end,
	changed=function() changed += 1 end,
}
local Constants = {CurrencyIcon="✨"}
local Recipes = {PicnicGoal=5,ById={CountryBread={id="CountryBread", sellPrice=14, name="Bread", icon="🍞"}}}
local Shop = {comfort=function() return 10 end}
local Upgrades = (function() --[[Upgrades]] end)()
local function say(_, message, icon, amount)
	assert(icon=="🍞")
	table.insert(notes,{message=message,amount=amount})
end
local function coinPop() end
local function carry(customer,id,style,enchanted)
	assert(id=="CountryBread" and style=="Sun")
	assert(customer.served and data.stats.sold==taken+1 and changed==taken+1 and enchanted==(taken==0))
	taken += 1
end
local rng = {NextInteger=function() return 1 end}
local Showcase = {Cases={{position=0}}, standPosition=function() return 0 end}
local SPOTS = {0}
local origin = setmetatable({}, {__mul=function() return {Position=0} end})
local CFrame = {new=function() return origin end}
local function walk() end
local function face() end
local function bubble() return {}, {} end
local function showOrder(_,visitor,recipe,browsing) assert(browsing and visitor.id=='Pip' and recipe.id=='CountryBread') end
local function clearBubble() end
local task = {wait=function() end}
--[[Customers]]
--[[Card]]
local customer = {player={}, recipeId="CountryBread", visitor=PIP, spot=1, served=false, gone=false, vip=false}
assert(PIP.id=="Pip" and not visitDue(data,state,125))
data.tutorialDone = true
assert(visitDue(data,state,125) and not visitDue(data,state,10))
data.tutorialDone = false
data.showcase["1:1"] = {recipeId="CountryBread", enchanted=true}
assert(visitDue(data,state,1))
state.customers[1] = customer
assert(not visitDue(data,state,125))
-- A trip is for one specific plate, even if another of the same kind
-- and price replaces it while the customer is walking or looking.
for _,gold in {false,true} do
	for _,replacementGold in {false,true} do
		for _,duringWalk in {true,false} do
			local original={recipeId="CountryBread",enchanted=gold}
			local replacement={recipeId="CountryBread",enchanted=replacementGold}
			data.showcase["1:1"]=original
			local function swap()
				assert(state.reserved["1:1"] and data.showcase["1:1"]==original)
				data.showcase["1:1"]=replacement
			end
			walk=function() if duringWalk then swap() end end
			task.wait=function(dt) assert(not duringWalk and dt==1.8) swap() end
			assert(not browseShowcases(customer,origin,state))
			assert(not next(state.reserved) and data.showcase["1:1"]==replacement)
			assert(not customer.served and changed==0 and #notes==0 and data.coins==30)
		end
	end
end
walk=function() end
-- Disconnect during the peek should end the visit with the loaf still in the case.
task.wait=function() customer.gone=true end
assert(browseShowcases(customer,origin,state))
assert(not next(state.reserved) and data.showcase["1:1"] and changed==0)
customer.gone=false
-- Swapping treats in the same slot cannot sell the replacement without another look.
task.wait=function() data.showcase["1:1"]={recipeId="CountryBread"} end
assert(not browseShowcases(customer,origin,state) and data.showcase["1:1"] and changed==0)
-- The owner clears the display during the browse. No charge, reservation or stamp.
task.wait=function() data.showcase["1:1"]=nil end
assert(not browseShowcases(customer,origin,state))
assert(not next(state.reserved) and data.stats.sold==0 and changed==0 and #notes==0)
task.wait=function() end
data.showcase["1:1"] = {recipeId="CountryBread", enchanted=true}
assert(browseShowcases(customer,origin,state))
-- Enchanted loaf 42, customer bonus rounds to 53, tip 5.
assert(data.coins==88 and data.stats.earned==58 and data.stats.sold==1)
assert(not next(data.showcase) and not next(state.reserved) and taken==1)
assert(#notes==1 and not notes[1].amount and notes[1].message:find("+58",1,true))
state.customers = {}
assert(not visitDue(data,state,1) and visitDue(data,state,100))
-- A second payment attempt for a served customer must never take more stock.
data.showcase["1:1"]={recipeId="CountryBread"}
assert(browseShowcases(customer,origin,state) and data.showcase["1:1"] and changed==1)
data.showcase["1:1"]=nil
data.goods.CountryBread=2
assert(not pay(customer) and data.goods.CountryBread==2)
local second = table.clone(customer)
second.served=false
assert(pay(second) and not pay(second))
assert(data.goods.CountryBread==1 and data.stats.sold==2 and changed==2 and #notes==2 and taken==2)
assert(notes[2].amount==20 and notes[2].amount==data.coins-88)
for _, sold in {0,1,4,5,27} do
	local title, stars = stampCard(sold)
	local _, full = stars:gsub("★","")
	local _, empty = stars:gsub("☆","")
	assert(full==math.min(5,sold) and empty+full==5)
	assert(title:find("Pawprint Cookie") and (title:find("unlocked")~=nil)==(sold>=5))
end
