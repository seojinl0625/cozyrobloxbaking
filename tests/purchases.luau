-- The real purchase service, profile rules and prices against simulated Roblox services.
local Constants={StartingCoins=30,StartingIngredients={},DataStoreName="test"}
local Recipes={PicnicGoal=5,PicnicId="PawprintCookie",StarterId="CountryBread",BreadStyles={"Classic"},TartStyles={"Ring"}}
local Robux=(function() --[[Robux]] end)()
local Upgrades=(function() --[[Upgrades]] end)()
local Ingredients={ById={Cocoa={growSeconds=100}}}
local stored,saveWorks,saves,duringSave={},true,0,nil
local function copy(value)
	if type(value)~="table" then return value end
	local new={}
	for k,v in value do new[k]=copy(v) end
	return new
end
local DataStoreService={GetDataStore=function() return {
	GetAsync=function(_,key)
		if key=="player_9" then error("offline") end
		return copy(stored[key])
	end,
	SetAsync=function(_,key,data)
		saves+=1
		if duringSave then duringSave() end
		if not saveWorks then error("no save") end
		stored[key]=copy(data)
	end,
} end}
local function warn() end
local waited=0
local onWait=function() end
local task={wait=function(n) waited+=n onWait() return n end,spawn=function(f,...) f(...) end}
local PlayerData=(function()
--[[Profiles]]
PlayerData.testLoad=load
PlayerData.testLeave=function(player) save(player) profiles[player]=nil writable[player]=nil player.Parent=nil end
return PlayerData
end)()
local Enum={ProductPurchaseDecision={PurchaseGranted="granted",NotProcessedYet="later"}}
local online,prompts={},{}
local signal={Connect=function() end}
local Players={PlayerAdded=signal,PlayerRemoving=signal,
	GetPlayers=function() return {} end,GetPlayerByUserId=function(_,id) return online[id] end}
local promptWorks=true
local MarketplaceService={PromptProductPurchase=function(_,player,id)
	if not promptWorks then error("closed") end
	table.insert(prompts,id)
end}
local policy=function() return {ArePaidRandomItemsRestricted=false} end
local PolicyService={GetPolicyInfoForPlayerAsync=function(_,player) return policy(player) end}
local RunService={IsStudio=function() return false end}
local Purchases=(function()
--[[Purchases]]
Purchases.testPolicy=checkPolicy
return Purchases
end)()
local notes={}
Purchases.start(function(_,message) table.insert(notes,message) end)
assert(MarketplaceService.ProcessReceipt==Purchases.receipt)

local function join(id,skipLoad)
	local player={UserId=id,Name="test",Parent=true,attributes={}}
	function player:SetAttribute(key,value) self.attributes[key]=value end
	online[id]=player
	Purchases.testPolicy(player)
	if not skipLoad then PlayerData.testLoad(player) end
	return player,PlayerData.get(player)
end
local function leave(player)
	online[player.UserId]=nil
	PlayerData.testLeave(player)
end
local function receipt(player,key,id)
	return Purchases.receipt({PlayerId=player.UserId,ProductId=Robux.ByKey[key].id,PurchaseId=id})
end

-- Nothing can be bought until the product IDs are filled in.
local baker,data=join(1)
assert(baker.attributes.RobuxShop==true and not Robux.byProductId(0))
for _,product in Robux.List do product.id=0 end
assert(not Purchases.buyGlimmer(baker,"GlimmerPouch") and #prompts==0)
for i,product in Robux.List do product.id=1000+i end
assert(not Purchases.buyGlimmer(baker,"PlanSmall") and not Purchases.buyGlimmer(baker,nil) and not Purchases.buyGlimmer(baker,"Bogus"))

-- Opening the window grants nothing. The receipt does, exactly once.
assert(Purchases.buyGlimmer(baker,"GlimmerPouch") and #prompts==1 and data.coins==30)
assert(receipt(baker,"GlimmerPouch","a")=="granted" and data.coins==530 and stored.player_1.coins==530)
assert(receipt(baker,"GlimmerPouch","a")=="granted" and data.coins==530 and #notes==1)
assert(receipt(baker,"GlimmerPouch","b")=="granted" and data.coins==1030)
assert(Purchases.receipt({PlayerId=1,ProductId=555,PurchaseId="x"})=="later" and data.coins==1030)
assert(Purchases.receipt({PlayerId=77,ProductId=Robux.ByKey.GlimmerPouch.id,PurchaseId="x"})=="later")

-- A failed save is never acknowledged. A retry saves without paying out again.
saveWorks=false
assert(receipt(baker,"GlimmerPouch","c")=="later" and data.coins==1530 and stored.player_1.coins==1030)
saveWorks=true
assert(receipt(baker,"GlimmerPouch","c")=="granted" and data.coins==1530 and stored.player_1.coins==1530)
-- If they leave before any save works, the next visit pays from the same receipt.
saveWorks=false
assert(receipt(baker,"GlimmerPouch","d")=="later")
leave(baker)
saveWorks=true
baker,data=join(1)
assert(data.coins==1530 and receipt(baker,"GlimmerPouch","d")=="granted" and data.coins==2030)
-- The same receipt arriving again mid-save cannot pay twice.
duringSave=function() duringSave=nil assert(receipt(baker,"GlimmerPouch","e")=="granted") end
assert(receipt(baker,"GlimmerPouch","e")=="granted" and data.coins==2530)

-- A receipt that beats the profile waits for it.
leave(baker)
baker=join(1,true)
onWait=function() onWait=function() end PlayerData.testLoad(baker) end
assert(receipt(baker,"GlimmerPouch","f")=="granted")
data=PlayerData.get(baker)
assert(data.coins==3030)
for i=1,60 do assert(receipt(baker,"GlimmerPouch","many"..i)=="granted") end
assert(#data.receipts==50 and data.receipts[50]=="many60" and data.coins==33030)

-- An upgrade level: correct level, no Glimmer spent, growing plants keep their timer.
data.coins=5
data.garden={["1"]={cropId="Cocoa",readyAt=700}}
assert(not Purchases.buyPlan(baker,data,"GrowSpeed",nil) and not Purchases.buyPlan(baker,data,"GrowSpeed",{level=1}))
assert(not Purchases.buyPlan(baker,data,"HireTeam",{level=0}) and not Purchases.buyPlan(baker,data,"Nope",{level=0}))
assert(Purchases.buyPlan(baker,data,"GrowSpeed",{level=0}) and not data.upgrades.GrowSpeed)
assert(receipt(baker,"PlanSmall","g")=="granted" and data.upgrades.GrowSpeed==1 and data.coins==5)
assert(data.garden["1"].duration==100 and data.garden["1"].readyAt==700 and not data.plans.PlanSmall)
assert(receipt(baker,"PlanSmall","g")=="granted" and data.upgrades.GrowSpeed==1 and data.coins==5)
-- Bought with Glimmer while the window was open: pay out Glimmer worth the level.
assert(Purchases.buyPlan(baker,data,"Ovens",{level=0}))
data.upgrades.Ovens=1
assert(receipt(baker,"PlanSmall","h")=="granted" and data.upgrades.Ovens==1 and data.coins==155)
-- The chosen level survives a rejoin before the receipt.
assert(Purchases.buyPlan(baker,data,"Ovens",{level=1}))
leave(baker)
baker,data=join(1)
assert(receipt(baker,"PlanMedium","i")=="granted" and data.upgrades.Ovens==2 and data.coins==155)
-- A window that fails to open leaves an earlier choice alone.
assert(Purchases.buyPlan(baker,data,"PotSize",{level=0}))
promptWorks=false
assert(not Purchases.buyPlan(baker,data,"Decor",{level=0}) and data.plans.PlanSmall.id=="PotSize")
promptWorks=true

-- No sale without a working save, or where paid random items are restricted or unknown.
local lost=join(9)
local count=#prompts
assert(not Purchases.buyGlimmer(lost,"GlimmerPouch") and receipt(lost,"GlimmerPouch","z")=="later")
policy=function() return {ArePaidRandomItemsRestricted=true} end
local restricted,kept=join(2)
assert(restricted.attributes.RobuxShop==false and not Purchases.buyGlimmer(restricted,"GlimmerPouch"))
assert(not Purchases.buyPlan(restricted,kept,"Ovens",{level=0}) and not next(kept.plans))
policy=function() error("down") end
local unknown=join(3)
assert(unknown.attributes.RobuxShop==false and not Purchases.buyGlimmer(unknown,"GlimmerPouch") and #prompts==count)

-- Every level is covered by a product worth at least its cost, except the dearest few.
local uncovered=0
for _,upgrade in Upgrades.List do
	for level=0,upgrade.maxLevel do
		local cost=Upgrades.costFor(upgrade.id,level)
		local product=Robux.forPlan(upgrade.id,cost)
		if product then assert(product.kind=="Plan" and product.glimmer>=cost)
		elseif cost and upgrade.id~="HireTeam" then assert(cost>6500) uncovered+=1 end
	end
end
assert(uncovered==3)
assert(Upgrades.oddsText({})=="Every bake: 5% Enchanted (sells for 3x), 95% regular.")
assert(Upgrades.oddsText({Enchant=8}):find("37%% Enchanted") and Upgrades.oddsText({Enchant=8}):find("63%% regular"))
