local Constants = {StartingCoins=30, StartingIngredients={}, DataStoreName="test"}
local Recipes = {PicnicGoal=5,PicnicId="PawprintCookie",StarterId="CountryBread",BreadStyles={"Classic","Wheat","Sun"},TartStyles={"Ring","Flower","Heart"}}
local writes = {}
local wateredSave=nil
local storeMock = {
	GetAsync=function(_,key)
		if key=="player_1" then error("offline") end
		if key=="player_2" then return {coins=123, stats={wishes=3}, breadStyle="Sun",tartStyle="Heart", garden={["1"]={cropId="Cocoa",readyAt=500,watered=true,duration=80},["2"]={cropId="Matcha",readyAt=600}}} end
		if key=="player_3" then return "invalid" end
		return nil
	end,
	SetAsync=function(_,key,data)
		writes[key]=data.coins
		if key=="player_2" then wateredSave=data.garden end
	end,
}
local DataStoreService = {GetDataStore=function() return storeMock end}
local function warn() end
--[[Profiles]]
assert(reconcile({coins=13}).breadStyle=="Classic")
assert(reconcile({breadStyle="Heart"}).breadStyle=="Classic")
assert(reconcile({breadStyle={"Sun"}}).breadStyle=="Classic")
assert(reconcile({coins=13}).tartStyle=="Ring")
assert(reconcile({tartStyle="unknown"}).tartStyle=="Ring")
for id=1,4 do
	local player={UserId=id, Name="test", Parent=true}
	load(player)
	local d=PlayerData.get(player)
	local expected = id==2 or id==4
	assert(PlayerData.canSave(player)==expected)
	if id==2 then assert(d.coins==123 and d.stats.wishes==3 and d.tartStyle=="Heart" and d.breadStyle=="Sun") end
	d.coins+=1
	save(player)
	assert(writes["player_"..id]==(if expected then d.coins else nil))
end
assert(wateredSave["1"].watered and wateredSave["1"].readyAt==500 and wateredSave["1"].duration==80)
assert(not wateredSave["2"].watered and wateredSave["2"].readyAt==600 and wateredSave["2"].duration==nil)
