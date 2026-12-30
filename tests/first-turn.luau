-- Use the real prompt, station reach, player dispatcher and both helper jobs.
local trigger,opened,bursts=nil,0,0
local task={spawn=function(fn,...) fn(...) end}
local function sparkle(kind,p,h)
	assert(kind=="Oven" and p==player and h==oven)
	bursts+=1
end
local openPanel={FireClient=function(_,p,id) assert(p==player and id=="Oven") opened+=1 end}
local notify={FireClient=function() error("unexpected oven warning") end}
function oven:AddTag(tag) assert(tag==Constants.StationTag) end
--[[Hook]]
local ovenButton={Parent=oven,Enabled=true,ActionText="Check oven",IsA=function(_,name) return name=="ProximityPrompt" end,
	GetAttribute=function(_,key) return key=="Quick" end,
	Triggered={Connect=function(_,fn) trigger=fn end}}
local current=ovenButton
function oven:FindFirstChild(key) assert(key=="StationPrompt") return current end
hookPrompt(ovenButton)
local function batch(age)
	return {recipeId="CountryBread",readyAt=now-age}
end
local function kitchen(x)
	Bakery.forget(player)
	assert(not Bakery.ovenSettling(player))
	reset(40)
	data.stats={baked=12,enchanted=0}
	data.upgrades.Ovens=2
	root.Position.X,root.Position.Z=x,0
	opened,bursts=0,0
	quiet=false
end
assert(Staff.FirstTurnSeconds==10)
-- A child can browse at the pot without Maple using the last ingredients.
kitchen(3)
data.ingredients={Flour=2,Milk=1}
assert(not jobs.Apprentice(player,data) and not data.pot.recipeId and changes==0)
root.Position.X=3.1
assert(jobs.Apprentice(player,data) and data.pot.recipeId=="CountryBread")
assert(not Bakery.ovenSettling(player))
now=data.pot.readyAt
assert(not jobs.Apprentice(player,data))
now+=9
assert(not jobs.Apprentice(player,data))
now+=1
assert(jobs.Apprentice(player,data)=="Poured 1" and Bakery.ovenSettling(player))
trigger(player)
assert(opened==0 and changes==2)
now+=1
trigger(player)
assert(opened==1 and changes==2)
-- Mixed trays. One snapshot collects older trays only, even if a later
-- slot just finished. Both the pot and the oven count as nearby.
for _,x in {-9,0,3,3.1,6,15} do
	kitchen(x)
	data.ovens={["1"]=batch(10),["2"]=batch(9),["3"]=batch(40)}
	assert(jobs.OvenKeeper(player,data)=="Collected 2" and changes==1)
	assert(data.goods.CountryBread==2 and data.ovens["2"] and data.stats.baked==14)
	assert(not jobs.OvenKeeper(player,data) and changes==1)
	now+=1
	assert(jobs.OvenKeeper(player,data)=="Collected 1" and changes==2)
	assert(data.goods.CountryBread==3 and data.stats.baked==15)
end
-- Neither walking between worktops nor swapping the order of worker jobs
-- should steal a fresh tray. Two quick presses cannot switch Collect to Bake.
for _,order in {{"OvenKeeper","Apprentice"},{"Apprentice","OvenKeeper"}} do
	kitchen(6)
	data.pot=batch(0)
	data.pot.batches=2
	data.ovens={["1"]=batch(0),["2"]=batch(4),["3"]=batch(-5)}
	for _,id in order do assert(not jobs[id](player,data)) end
	ovenButton.ActionText="Collect all (2)"
	assert(changes==0 and not Bakery.ovenSettling(player))
	trigger(player)
	assert(changes==1 and bursts==1 and data.goods.CountryBread==2 and data.pot.batches==2)
	assert(not jobs.OvenKeeper(player,data) and not Bakery.ovenSettling({}))
	ovenButton.ActionText="Bake 2"
	now+=0.69
	trigger(player)
	assert(changes==1 and bursts==1 and data.pot.batches==2 and opened==0)
	now+=0.02
	trigger(player)
	assert(changes==2 and bursts==2 and not data.pot.recipeId and data.ovens["1"] and data.ovens["2"])
	assert(data.stats.baked==14 and data.coins==40)
	now=math.ceil(now)
end
-- The clock can change between the equipment refresh and E or X.
-- Stale inspection, pour and collection labels only open the free menu.
kitchen(6)
data.pot=batch(0)
data.pot.batches=2
ovenButton.ActionText="Bake 2"
current={}
trigger(player)
current=ovenButton
ovenButton.Enabled=false
trigger(player)
ovenButton.Enabled=true
ovenButton.Parent=nil
trigger(player)
ovenButton.Parent=oven
assert(opened==0 and changes==0 and bursts==0 and data.pot.batches==2)
for _,label in {"Check oven","Peek inside","Bake 1","Collect 1"} do
	ovenButton.ActionText=label
	trigger(player)
	assert(changes==0 and bursts==0 and data.pot.batches==2 and not next(data.ovens))
end
assert(opened==4)
data.ovens={["1"]=batch(0),["2"]=batch(-1)}
for _,label in {"Bake 2","Peek inside","Collect all (2)"} do
	ovenButton.ActionText=label
	trigger(player)
	assert(opened>=5 and changes==0 and not next(data.goods))
end
ovenButton.ActionText="Collect 1"
local choice,seen=Bakery.needsChoice(player,"Oven",nil,ovenButton.ActionText)
assert(not choice and seen["1"] and not seen["2"])
now+=1
assert(not Bakery.handle(player,"Quick","Oven",seen,oven))
assert(data.ovens["1"] and data.ovens["2"] and not next(data.goods))
now+=1
trigger(player)
assert(opened==8 and changes==0 and bursts==0 and data.pot.batches==2)
ovenButton.ActionText="Collect all (2)"
trigger(player)
assert(changes==1 and bursts==1 and data.goods.CountryBread==2 and data.pot.batches==2)

-- Leaving, respawning or standing behind the cottage wall resumes work.
for _,x in {-9.1,15.1,50,6} do
	kitchen(x)
	if x==6 then root.Position.Z=2 end
	data.ovens["1"]=batch(0)
	data.pot=batch(0)
	assert(jobs.OvenKeeper(player,data)=="Collected 1")
	root.Position.X,root.Position.Z=6,0
	trigger(player)
	assert(changes==1 and not next(data.ovens) and data.pot.recipeId and opened==0)
	assert(not jobs.Apprentice(player,data))
	local character=player.Character
	player.Character=nil
	assert(jobs.Apprentice(player,data)=="Poured 1")
	player.Character=character
	assert(not data.pot.recipeId and changes==2)
end
-- Player requests cannot override the server clock. The menu can still
-- take a new tray while helpers are waiting, including an older save.
kitchen(6)
data.ovens={["1"]=batch(-1),["2"]=batch(0)}
assert(Bakery.handle(player,"CollectAll",now+300,{["2"]=batch(0)}))
assert(data.ovens["1"] and not data.ovens["2"] and data.stats.baked==13)
now+=1
assert(Bakery.handle(player,"CollectAll",0,{["1"]=batch(0)}))
assert(not jobs.OvenKeeper(player,data) and changes==2 and data.stats.baked==14)
data.pot={recipeId="CountryBread"}
assert(jobs.Apprentice(player,data)=="Poured 1")
Bakery.forget(player)
assert(not Bakery.ovenSettling(player))

-- A late menu request cannot pour a different bowl or empty a replacement tray.
local function menu(action,slot,seen)
	now+=1
	return Bakery.handle(player,action,slot,seen)
end
kitchen(6)
data.pot=batch(1)
data.pot.batches=3
local seen={["1"]=table.clone(data.pot)}
assert(not menu("StartBake",1,nil) and not menu("StartBake",2,seen))
data.pot.recipeId="StrawberryTart"
assert(not menu("StartBake",1,seen))
data.pot.recipeId="CountryBread"
data.pot.readyAt+=1
assert(not menu("StartBake",1,seen))
data.pot.readyAt-=1
data.pot.batches=2
assert(not menu("StartBake",1,seen) and changes==0 and not next(data.ovens))
assert(menu("StartBake",1,{["1"]=table.clone(data.pot)}))
assert(changes==1 and data.pot.batches==1)
-- Old saves with no batch count or mixing deadline still pour once.
data.pot={recipeId="CountryBread"}
assert(menu("StartBake",2,{["2"]={recipeId="CountryBread",readyAt=0,batches=1}}))
assert(changes==2 and not data.pot.recipeId)

kitchen(6)
data.ovens={["1"]=batch(4),["2"]=batch(-1)}
local first={["1"]=table.clone(data.ovens["1"])}
assert(not menu("CollectAll",nil,first)) -- slot 2 has just finished
assert(changes==0 and not next(data.goods))
local both=table.clone(data.ovens)
data.ovens["1"]=batch(0)
assert(not menu("Collect",1,first))
assert(not menu("CollectAll",nil,both) and data.ovens["2"])
data.ovens["1"]=nil -- helper picked up one
assert(not menu("CollectAll",nil,both))
assert(not menu("Collect",2,false) and not menu("CollectAll",nil,{}))
assert(changes==0 and data.stats.baked==12)
assert(menu("Collect",2,{["2"]=table.clone(data.ovens["2"])}))
assert(not menu("Collect",2,both))
assert(data.stats.baked==13 and data.goods.CountryBread==1 and data.coins==40)
