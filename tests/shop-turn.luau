-- Exercise the equipped Tool, the worker, the physical case and the real dispatcher.
--[[Held]]
local tool
function player.Character:FindFirstChildOfClass(class) assert(class=="Tool") return tool end
local function equip(id,gold)
	tool={TreatId=id,Enchanted=gold,GetAttribute=function(self,k) return self[k] end}
end
local Customers={justServed=function() return false end}
local trigger,bursts=nil,0
local task={spawn=function(fn,...) fn(...) end}
local function sparkle(kind,p,h)
	assert(kind=="Case" and p==player and h==case)
	bursts+=1
end
local opened=0
local openPanel={FireClient=function(_,p,panel,id) assert(p==player and panel=="Display" and id==tostring(case.CaseIndex)) opened+=1 end}
function player:GetAttribute(k) return self[k] end
function player:SetAttribute(k,v) self[k]=v end
local notify={FireClient=function(_,_,msg) assert(msg:find(Constants.EnchantedIcon,1,true) and msg:find("is in case 1!")) end}
case.CaseIndex=1
function case:AddTag(tag) assert(tag==Constants.StationTag) end
--[[Hook]]
hookPrompt({Parent=case,IsA=function() return true end,GetAttribute=function(_,key) return key=="Quick" end,
	Triggered={Connect=function(_,fn) trigger=fn end}})
root.Position.X=150
quiet=false
for _,recipe in Recipes.List do
	local id=recipe.id
	reset(0)
	Bakery.forget(player)
	data.goods[id]=1
	data.enchanted[id]=1
	equip(id,false)
	assert(not jobs.Shopkeeper(player,data) and changes==0)
	bursts=0
	trigger(player)
	assert(data.showcase["1:1"].recipeId==id and not data.goods[id] and not data.showcase["1:1"].enchanted)
	tool=nil -- Carry.sync removes the last copy
	opened=0
	Bakery.syncCase(player,data)
	assert(player.CaseGoldOnly)
	now+=0.69
	trigger(player)
	assert(changes==1 and bursts==1 and data.enchanted[id]==1 and not data.showcase["1:2"])
	assert(not Bakery.caseSettling({}))
	assert(opened==0)
	now+=0.02
	trigger(player)
	assert(opened==1 and changes==1 and data.enchanted[id]==1 and not data.showcase["1:2"])
	equip(id,true)
	trigger(player)
	assert(changes==2 and bursts==2 and not data.enchanted[id] and data.showcase["1:2"].enchanted)
	Bakery.forget(player)
	assert(not Bakery.caseSettling(player))
end
-- A late ordinary arrival must not turn View gold into an unintended Fill.
reset(0)
data.enchanted.CountryBread=3
tool=nil
Bakery.syncCase(player,data)
assert(player.CaseGoldOnly)
data.goods.CountryBread=2
Bakery.syncCase(player,data)
assert(not player.CaseGoldOnly)
trigger(player)
assert(changes==0 and not next(data.showcase))
now+=1
trigger(player)
assert(changes==1 and not data.goods.CountryBread and data.enchanted.CountryBread==3)
assert(data.showcase["1:1"] and data.showcase["1:2"] and not data.showcase["1:3"])
local ok,hint=actions.StockCase(player,data,1)
assert(not ok and hint:find("Show 1") and data.enchanted.CountryBread==3)
Bakery.forget(player)
-- Just one free slot is kept across two cases, even with excess stock.
for _,gold in {false,true} do
	reset(0)
	data.upgrades.Showcases=1
	data.goods={CountryBread=2,StrawberryTart=9}
	data.enchanted.CountryBread=1
	equip("CountryBread",gold)
	assert(jobs.Shopkeeper(player,data)=="Stocked 2 cases")
	assert(not jobs.Shopkeeper(player,data) and changes==2)
	assert(data.goods.CountryBread==(if gold then nil else 1))
	assert(data.goods.StrawberryTart==(if gold then 4 else 3))
	assert(data.enchanted.CountryBread==1 and not data.showcase["1:1"])
	trigger(player)
	assert(data.showcase["1:1"].recipeId=="CountryBread" and (data.showcase["1:1"].enchanted==true)==gold)
	assert(changes==3 and not Upgrades.firstCaseSpace(data.upgrades,data.showcase))
	Bakery.forget(player)
end
reset(0)
data.goods.CountryBread=1
equip("CountryBread",false)
assert(not jobs.Shopkeeper(player,data))
tool=nil
assert(jobs.Shopkeeper(player,data) and not data.goods.CountryBread and data.showcase["1:1"])

-- A tracked trip protects one ordinary copy even when Ember takes it
-- out and Clementine stocks the cases in the same worker cycle.
local id="CountryBread"
local function startTrip()
	reset(0)
	tool=nil
	data.stats={baked=0,enchanted=0}
	local guest=part("Customer",120)
	guest.CounterRound=1
	Carry.trackGuest(player,guest,id,Staff.FirstTurnSeconds)
	data.ovens["1"]={recipeId=id,readyAt=now}
	assert(jobs.OvenKeeper(player,data))
	return guest
end
for _,heldId in {"none",id,"StrawberryTart"} do
	local guest=startTrip()
	assert(not jobs.Shopkeeper(player,data) and data.goods[id]==1)
	assert(not Carry.guestTurn({UserId=8},data))
	if heldId~="none" then equip(heldId,false) end
	now+=5
	data.goods.StrawberryTart=2
	data.ovens["1"]={recipeId=id,readyAt=now}
	assert(jobs.OvenKeeper(player,data) and jobs.Shopkeeper(player,data))
	assert(data.goods[id]==1 and data.goods.StrawberryTart==(if heldId=="StrawberryTart" then 1 else nil))
	tool=nil
	now+=4.9
	assert(Carry.guestTurn(player,data)==id)
	now+=0.1
	assert(not Carry.guestTurn(player,data)) -- a second batch didn't restart the wait
	assert(jobs.Shopkeeper(player,data) and not data.goods[id])
end
for _,path in {"round","owner","gone","use","replace"} do
	local guest=startTrip()
	if path=="round" then guest.CounterRound=2
	elseif path=="owner" then guest.Owner=8
	elseif path=="gone" then guest.Parent=nil
	elseif path=="use" then
		assert(actions.StockCase(player,data,1) and not data.goods[id])
		assert(not Carry.guestTurn(player,data))
		data.goods[id]=1
	else Carry.trackGuest(player,guest,"StrawberryTart",Staff.FirstTurnSeconds) end
	assert(jobs.Shopkeeper(player,data) and not data.goods[id])
end
rng.NextNumber=function() return 0 end
startTrip()
assert(data.enchanted[id]==1 and not Carry.guestTurn(player,data))
assert(not jobs.Shopkeeper(player,data) and data.enchanted[id]==1)

-- View on an empty bag is free, even at a stocked shelf. Test a new
-- arrival during that press, with another baker watching a different case.
do
	Bakery.forget(player)
	reset(25)
	tool=nil
	data.showcase["1:1"]={recipeId=id}
	opened,bursts=0,0
	local other={GetAttribute=player.GetAttribute,SetAttribute=player.SetAttribute}
	Bakery.syncCase(other,{goods={[id]=10},enchanted={},upgrades={}})
	Bakery.syncCase(player,data)
	assert(player.CaseFillCount==0 and not player.CaseGoldOnly and other.CaseFillCount==4)
	trigger(player)
	assert(opened==1 and changes==0 and bursts==0 and data.coins==25 and data.showcase["1:1"])
	data.goods[id]=1
	Bakery.syncCase(player,data)
	assert(player.CaseFillCount==1 and not Bakery.caseSettling(other))
	now+=0.69
	trigger(player)
	assert(changes==0 and data.goods[id]==1 and not data.showcase["1:2"])
	now+=0.02
	trigger(player)
	assert(changes==1 and not data.goods[id] and data.showcase["1:2"].recipeId==id)
	Bakery.syncCase(player,data)
	trigger(player)
	assert(opened==1 and player.CaseFillCount==0)
	now+=1
	trigger(player)
	assert(opened==2 and changes==1 and data.coins==25 and other.CaseFillCount==4)
end
-- The supply is bounded by one case. A partial fill only uses ordinary
-- treats and the number moved matches the hint even with a mixed bag.
for level=0,2 do
	for amount=1,10 do
		for occupied=0,3 do
			reset(25)
			Bakery.forget(player)
			data.upgrades.ShowcaseShelves=level
			local slots=Upgrades.showcaseSlots(data.upgrades)
			for slot=1,occupied do data.showcase["1:"..slot]={recipeId=id} end
			data.goods[id]=1
			if amount>1 then data.goods.StrawberryTart=amount-1 end
			data.enchanted[id]=2
			Bakery.syncCase(player,data)
			assert(player.CaseFillCount==math.min(amount,slots) and not player.CaseGoldOnly)
			local expected=math.min(player.CaseFillCount,slots-occupied)
			now+=1
			trigger(player)
			assert(changes==1 and data.coins==25 and data.enchanted[id]==2)
			for slot=1,slots do
				assert((data.showcase["1:"..slot]~=nil)==(slot<=occupied+expected))
			end
			Bakery.syncCase(player,data)
			assert(player.CaseFillCount==math.min(slots,amount-expected) and (player.CaseGoldOnly==true)==(amount==expected))
		end
	end
end

-- One mixed case goes back to its owner. A stale quote and rapid second
-- press cannot move replacements. Spare copies remain available for work.
do
	reset(25)
	Bakery.forget(player)
	tool=nil
	data.upgrades.Showcases=1
	data.showcase={["1:1"]={recipeId=id},["1:3"]={recipeId=id},["1:4"]={recipeId=id,enchanted=true},
		["2:1"]={recipeId="StrawberryTart"}}
	local quote=Upgrades.caseQuote(data,1)
	data.showcase["1:1"]={recipeId="StrawberryTart"}
	assert(not Bakery.handle(player,"ClearCase",1,quote))
	assert(changes==0 and not Bakery.caseSettling(player) and Carry.returnCount(player,id)==0)
	now+=1
	local stale=Upgrades.caseQuote(data,1)
	data.showcase["1:1"]={recipeId=id}
	assert(Bakery.handle(player,"ClearCase",1,quote))
	assert(Bakery.caseSettling(player) and data.coins==25 and changes==1)
	assert(data.goods[id]==2 and data.enchanted[id]==1 and data.showcase["2:1"])
	assert(Carry.returnCount(player,id)==2 and Carry.returnCount({UserId=8},id)==0)
	assert(not Bakery.handle(player,"ClearCase",1,stale))
	assert(not jobs.Shopkeeper(player,data))
	data.goods[id]+=1
	data.goods.StrawberryTart=1
	assert(jobs.Shopkeeper(player,data) and data.goods[id]==2 and not data.goods.StrawberryTart)
	now+=9.99
	assert(not jobs.Shopkeeper(player,data))
	assert(not Bakery.handle(player,"ClearCase",1,quote))
	now+=0.02
	assert(jobs.Shopkeeper(player,data) and not data.goods[id] and data.enchanted[id]==1)
	assert(data.coins==25 and not Bakery.caseSettling(player))
end

-- Sell menu requests must still match the displayed plates after a
-- network delay. Other cases and surplus copies do not affect the offer.
do
	reset(70)
	Bakery.forget(player)
	tool=nil
	data.upgrades.Showcases=1
	local gold={recipeId=id,enchanted=true}
	data.showcase["1:2"]=gold
	data.goods={[id]=2,StrawberryTart=1}
	data.enchanted[id]=2
	local plan=Upgrades.fillPlan(data,Recipes.List,1)
	local offer=Upgrades.fillQuote(Upgrades.caseQuote(data,1),plan)
	assert(#plan==3 and plan[1].key=="1:1" and plan[2].key=="1:3" and plan[3].key=="1:4")
	assert(plan[1].id==id and plan[2].id=="StrawberryTart" and plan[3].id==id)
	local function decline(index,quote)
		now+=1
		assert(not Bakery.handle(player,"StockCase",index,quote))
		assert(changes==0 and not data.showcase["1:1"] and data.enchanted[id]==2)
	end
	decline(1,nil)
	decline(1,{})
	decline(1,offer.."x")
	decline(2,offer)
	decline(0,offer)
	data.goods.StrawberryTart=nil
	data.goods.Melonpan=1
	decline(1,offer)
	assert(data.goods[id]==2 and data.goods.Melonpan==1)
	data.goods.StrawberryTart=1
	data.goods.Melonpan=nil
	data.showcase["1:2"],data.showcase["1:3"]=nil,gold
	decline(1,offer)
	data.showcase["1:2"],data.showcase["1:3"]=gold,nil
	gold.enchanted=false
	decline(1,offer)
	gold.enchanted=true
	data.showcase["2:1"]={recipeId=id}
	data.goods[id]=5
	now+=1
	assert(Bakery.handle(player,"StockCase",1,offer))
	assert(changes==1 and data.showcase["1:2"]==gold and data.showcase["2:1"])
	for _,move in plan do assert(data.showcase[move.key].recipeId==move.id and not data.showcase[move.key].enchanted) end
	now+=1
	assert(not Bakery.handle(player,"StockCase",1,offer))
	assert(data.goods[id]==3 and not data.goods.StrawberryTart and data.enchanted[id]==2 and data.coins==70)
end
