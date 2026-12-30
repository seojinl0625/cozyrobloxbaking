-- Exercise the real request boundary, dispatcher and physical station checks together.
local Constants=(function() --[[Constants]] end)()
local Plots, plotOf, workspace = {}, {}, {}
local position = {__sub=function(a,b) return {Magnitude=math.abs(a.X-b.X)} end}
local function part(kind,x)
	return {
		CFrame={PointToObjectSpace=function(_,point) return {Z=point.Z or 0} end},
		BakeryStation=kind, Owner=7, Position=setmetatable({X=x},position), Parent=workspace,
		GetAttribute=function(self,k) return self[k] end,
		IsA=function(_,class) return class=="BasePart" end,
		IsDescendantOf=function(self,node) return self.Parent==node end,
	}
end
local root, pot, oven = part(nil,0),part("Pot",0),part("Oven",6)
local desk, garden, bed = part("Upgrades",30),part("Garden",60),part("Bed",90)
local shop, case, otherCase = part("Display",120),part("Case",150),part("Case",180)
local player={UserId=7,Character={FindFirstChild=function(_,name) if name=="HumanoidRootPart" then return root end end}}
local plot={kit={potPrompt={Parent=pot},ovenPrompt={Parent=oven}},stations={desk,garden,bed,shop,case,otherCase}}
plotOf[player]=plot
--[[Near]]
--[[Rules]]
local tick, changes, calls, quiet = 0,0,0,false
local os = {clock=function() tick+=1 return tick end}
local PlayerData = {get=function() return {pot={}} end, changed=function() changes+=1 end}
local function record()
	calls+=1
	return true
end
local actions = {StartMix=record,FirstBake=record,BuyUpgrade=record,BuyItem=record,ToggleDecor=record,Quick=record}
for action in NEEDS_STATION do actions[action]=record end
--[[Dispatcher]]
local request, SPARKLE_STATIONS = {},{}
--[[Invoke]]
local function check(expected, x, ...)
	root.Position.X=x
	local before=changes
	local ok=request.OnServerInvoke(player,...)
	assert(ok==expected, tostring(select(1,...)).." at "..x)
	assert(changes==before+(if expected then 1 else 0) and calls==changes)
end
for _,name in {"ChoosePotRecipe","ClearBowl","DropIngredient","TakeFromPot","FillPot","BasketMix","MixPot"} do
	check(true,-9,name)
	check(false,-9.01,name)
	check(true,3,name)
	check(false,3.01,name)
end
for _,name in {"StartBake","Collect","CollectAll"} do
	check(false,3,name)
	check(true,3.01,name,1,{})
	check(true,15,name,1,{})
	check(false,15.01,name)
end
root.Position.Z=4 -- outside the cottage wall
check(false,0,"MixPot")
check(false,6,"StartBake")
root.Position.Z=0
for _,name in {"PlantSeed","WaterBed","HarvestAll"} do
	check(true,50,name)
	check(false,49.99,name)
	check(true,90,name)
end
for _,name in {"SellAll","SellExtras","DisplayOne","PlaceTreat","ClearCase"} do
	check(true,110,name)
	check(false,109.99,name)
	check(true,150,name)
end
check(false,110,"StockCase",1)
check(false,110,"StockCase",1,{})
check(true,110,"StockCase",1,"preview")
check(false,109.99,"StockCase",1,"preview")
check(true,150,"StockCase",1,"preview")
local door=part("Shop",220)
table.insert(plot.stations,door)
for _,action in {"BuyItem","ToggleDecor"} do
	check(false,0,action)
	check(true,232,action)
	check(false,232.01,action)
	door.Owner=8
	check(false,220,action)
	door.Owner=7
	door.Hidden=true
	check(false,220,action)
	check(true,40,action)
	check(false,40.01,action)
	desk.Owner=8
	check(false,30,action)
	desk.Owner=7
	door.Hidden=false
end
check(true,40,"HireWorker")
check(false,40.01,"HireWorker")
check(true,30,"BuyUpgrade","HireTeam")
check(false,0,"BuyUpgrade","HireTeam")
check(false,0,"BuyUpgrade","OvenSpeed")
check(true,30,"BuyUpgrade","OvenSpeed")
check(false,6,"BuyUpgrade","OvenSpeed",{panel="Oven"})
check(true,30,"BuyUpgrade","Ovens",{panel="Upgrades"})
check(false,6,"BuyUpgrade","Ovens",{panel="Upgrades"})
check(true,6,"BuyUpgrade","Ovens",{panel="Oven"})
check(false,0,"BuyUpgrade","Ovens",{panel="Oven"})
check(false,30,"BuyUpgrade","Ovens",{panel="Oven"})
check(true,0,"BuyUpgrade","PotSize",{panel="Pot"})
check(false,6,"BuyUpgrade","PotSize",{panel="Pot"})
for _,id in {"Showcases","ShowcaseShelves"} do
	check(true,120,"BuyUpgrade",id,{panel="Display"})
	check(true,150,"BuyUpgrade",id,{panel="Display"})
	check(false,6,"BuyUpgrade",id,{panel="Display"})
	case.Owner=8
	check(false,150,"BuyUpgrade",id,{panel="Display"})
	case.Owner=7
end
check(true,30,"BuyUpgrade","GardenBeds")
check(true,60,"BuyUpgrade","GardenBeds")
check(true,100,"BuyUpgrade","GardenBeds")
check(false,100.01,"BuyUpgrade","GardenBeds")
check(false,0,"BuyUpgrade","GardenBeds")
desk.Hidden=true
check(false,30,"HireWorker")
desk.Hidden=false
desk.Owner=8
check(false,30,"BuyUpgrade","Decor",{panel="Upgrades"})
check(false,30,"BuyUpgrade","HireTeam")
desk.Owner=7
desk.Parent=nil
check(false,30,"HireWorker")
check(false,0,"FirstBake",1)
check(false,0,"StartMix","CountryBread")
check(false,0,"Quick","Pot",nil,pot)
check(false,6,"Quick","Oven",nil,oven)
assert(Bakery.handle(player,"Quick","Oven",nil,oven))
assert(not Bakery.handle(player,"Quick","Oven",nil,pot))
root.Position.X=0
assert(not Bakery.handle(player,"Quick","Oven",nil,oven))
assert(not Bakery.handle(player,"Quick","Pot",nil,pot))
root.Position.X=150
assert(Bakery.handle(player,"Quick","Case",1,case))
assert(not Bakery.handle(player,"Quick","Case",2,otherCase))
assert(not Bakery.handle(player,"Quick","Case",1,part("Case",150)))
case.Hidden=true
assert(not Bakery.handle(player,"Quick","Case",1,case))
plotOf[player]=nil
check(false,6,"StartBake")
plotOf[player]=plot
player.Character=nil
check(false,0,"MixPot")
assert(Bakery.run(player,"Quick","Pot",nil) and Bakery.run(player,"StartMix","CountryBread",nil))
assert(not quiet and changes==calls)

-- Completion can arrive alongside a station tap. Neither reset the station
-- cooldown nor lose the one completion event sent by the client.
local profile={tutorialDone=false}
PlayerData.get=function() return profile end
os.clock=function() return tick end
local before=changes
assert(Bakery.handle(player,"FinishTutorial") and profile.tutorialDone)
assert(not Bakery.handle(player,"FinishTutorial"))
local allowed,reason=Bakery.handle(player,"BuyUpgrade","OvenSpeed")
assert(not allowed and reason=="Slow down a little")
assert(changes==before+1)
