-- Run real prompt handlers, garden repainting, station reach and Fern's job together.
local CFrame={new=function() return 1 end}
local Crops={Stages=5,StageNames={"Seeded","Sprout","Growing","Flowering","Ripe"},
	build=function() return {Destroy=function() end} end}
--[[Stages]]
--[[ShowGarden]]
local opened,bursts,message=0,0,nil
local task={spawn=function(fn,...) fn(...) end}
local function sparkle() bursts+=1 end
local openPanel={FireClient=function(_,p,id) assert(p==player and id=="Garden") opened+=1 end}
local baskets=0
local notify={FireClient=function(_,p,msg,icon,amount,harvest)
	assert(p==player and harvest and not icon and not amount)
	message=msg
	baskets+=1
end}
--[[Hook]]
local function prompt(holder,index)
	local function set(self,k,v) self[k]=v end
	holder.AddTag=function() end
	holder.SetAttribute=set
	holder.CFrame,holder.Size,holder.GardenBed=1,{Y=0.4},index
	local pr={Parent=holder,IsA=function() return true end,Quick=index==nil,
		GetAttribute=holder.GetAttribute,SetAttribute=set}
	pr.Triggered={Connect=function(_,fn) pr.trigger=fn end}
	hookPrompt(pr)
	return pr
end
local second=part("Bed",93)
table.insert(plot.stations,second)
local a,b,sign=prompt(bed,1),prompt(second,2),prompt(garden)
plot.beds={{soil=bed,prompt=a},{soil=second,prompt=b}}
plot.gardenPrompt=sign
local changed=PlayerData.changed
PlayerData.changed=function(p) changed(p) showGarden(plot,data) end
local function start(x)
	showGarden(plot,nil)
	assert(not bed.GardenActionAfter and not second.GardenActionAfter and not sign.GardenActionAfter)
	Bakery.forget(player)
	reset(15,"StrawberryTart")
	quiet=false
	now=math.ceil(now)
	root.Position.X=x
	data.garden={["1"]=ready("Strawberries"),["2"]=ready("Strawberries")}
	showGarden(plot,data)
	opened,bursts,message,baskets=0,0,nil,0
end

for _,x in {50,90,103} do
	start(x)
	assert(not jobs.Gardener(player,data) and changes==0)
	data.garden["1"].readyAt-=1
	now+=9
	-- Cross a second boundary between the replant plan and the actual harvest.
	local run=Bakery.run
	Bakery.run=function(p,action,...)
		if action=="HarvestAll" then now+=1 end
		return run(p,action,...)
	end
	assert(jobs.Gardener(player,data):find("-6"))
	Bakery.run=run
	assert(changes==2 and data.ingredients.Strawberries==4 and data.coins==9)
	assert(data.garden["1"].readyAt>now and data.garden["2"].readyAt==now-10)
	assert(a.ActionText=="Water Strawberries" and b.ActionText=="Pick Strawberries")
	root.Position.X=90
	a.trigger(player)
	assert(changes==2 and not data.garden["1"].watered and not message)
	b.trigger(player)
	assert(message=="Picked 4 🍓 Strawberries!" and baskets==1 and bursts==1 and changes==3)
	assert(data.ingredients.Strawberries==8 and data.coins==9)
	now+=0.69
	b.trigger(player)
	assert(opened==0)
	now+=0.02
	b.trigger(player)
	assert(opened==1 and changes==3)
end

start(60)
sign.trigger(player)
sign.trigger(player)
assert(opened==0 and bursts==1 and changes==1 and data.ingredients.Strawberries==8)
assert(baskets==1 and message=="Picked 8 🍓 Strawberries!")
now+=1
sign.trigger(player)
assert(opened==1)
start(60)
local success,summary=Bakery.handle(player,"HarvestAll",now-99)
assert(success and summary=="Picked 8 🍓 Strawberries!" and data.ingredients.Strawberries==8)
assert(baskets==0 and data.coins==15)
now+=1
local retry,warning=Bakery.handle(player,"HarvestAll")
assert(not retry and warning=="Nothing is ripe yet" and changes==1)
start(49.99)
assert(jobs.Gardener(player,data) and data.ingredients.Strawberries==8 and data.coins==9)
assert(not message and baskets==0)
-- A late manual pick after Fern must not claim her harvest.
root.Position.X=60
now+=1
local ok,miss=Bakery.handle(player,"HarvestAll")
assert(not ok and miss=="Nothing is ripe yet" and data.ingredients.Strawberries==8)
-- All five crops, reverse planting order, duplicate yields and one unripe bed.
start(60)
data.upgrades.GardenBeds=6
data.garden={}
for i,crop in Ingredients.Garden do data.garden[tostring(6-i)]=ready(crop.id) end
data.garden["6"]=ready("Strawberries")
data.garden["7"]=ready("Cocoa")
data.garden["8"]={cropId="Strawberries",readyAt=now+2}
data.ingredients.Cocoa=9
showGarden(plot,data)
sign.trigger(player)
assert(baskets==1 and message=="Picked 8 🍓 • 4 🫘\n8 🍫 • 3 🥜 • 3 🍵")
assert(data.garden["8"] and data.ingredients.Cocoa==17 and data.ingredients.Strawberries==8 and data.coins==15)
now+=2
local harvested,silent=Bakery.run(player,"HarvestAll",now)
assert(harvested and silent==nil and baskets==1 and data.ingredients.Strawberries==12)
for count=2,3 do
	start(60)
	data.upgrades.GardenBeds=1
	data.garden["2"]=ready("RedBeans")
	if count==3 then data.garden["3"]=ready("Cocoa") end
	local success,summary=Bakery.handle(player,"HarvestAll")
	assert(success and summary==(if count==2 then "Picked 4 🍓 • 4 🫘" else "Picked 4 🍓 • 4 🫘 • 4 🍫"))
end
