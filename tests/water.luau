-- Exercise all five crops at every Fairy Rain level through the live dispatcher.
local function water(bed,expected)
	return Bakery.handle(player,"WaterBed",bed,expected)
end
for _,crop in Ingredients.Garden do
	for level=0,6 do
		reset(99)
		data.upgrades.GrowSpeed=level
		assert(Bakery.handle(player,"PlantSeed",crop.id,1))
		local plant=data.garden["1"]
		local old=table.clone(plant)
		local span=Upgrades.growSeconds(crop.growSeconds,data.upgrades)
		assert(plant.readyAt==epoch+span and plant.duration==span)
		local ok,msg=water(1,old)
		local saved=math.min(12,span//5)
		assert(ok and msg:find(saved.."s") and plant.watered and plant.readyAt==epoch+span-saved)
		assert(not water(1,old) and not water(1,table.clone(plant)) and changes==2)
		assert(data.coins==99-crop.seedPrice and not next(data.ingredients))
		epoch=plant.readyAt-1
		assert(not Bakery.handle(player,"HarvestAll"))
		epoch+=1
		assert(Bakery.handle(player,"HarvestAll") and data.ingredients[crop.id]==crop.yield)
		assert(not water(1,old))
	end
end

reset(15,"StrawberryTart")
local old={cropId="Strawberries",readyAt=epoch+2}
data.garden["1"]=table.clone(old)
data.garden["3"]=table.clone(old)
assert(not water(1,nil) and not water(1,1) and not water("1",old))
assert(not water(0,old) and not water(1.5,old) and not water(3,old) and not water(2,old))
assert(not water(1,{cropId="Matcha",readyAt=old.readyAt}) and not water(1,{cropId=old.cropId,readyAt=0}))
nearby=false
assert(not water(1,old) and changes==0 and not data.garden["1"].watered)
nearby=true
data.garden["3"]=nil
uiTime+=2
garden(2,false)
assert(label=="Water")
activate()
assert(data.garden["1"].readyAt==epoch and not next(data.ingredients) and changes==1)
garden(2,true)
assert(label=="Pick all ripe")
activate()
assert(data.garden["1"] and changes==1) -- finger still over the Water button

-- A helper harvests the wet crop and plants a new dry seed in its place.
local os={time=function() return epoch end,clock=function() return uiTime end}
local jobs={}
local Vector3={new=function() return {} end}
local Staff=(function() --[[Staff]] end)()
Bakery.QuickStations=QUICK_STATION
Bakery.run=function(p,action,a,b) return actions[action](p,data,a,b) end
--[[Gardener]]
assert(not jobs.Gardener(player,data)) -- freshly watered crop belongs to the nearby baker
nearby=false
assert(jobs.Gardener(player,data))
nearby=true
local nextCrop=data.garden["1"]
assert(data.ingredients.Strawberries==4 and data.coins==9)
assert(nextCrop.readyAt==epoch+45 and nextCrop.duration==45 and not nextCrop.watered)
assert(not water(1,old) and not nextCrop.watered)
epoch=nextCrop.readyAt
assert(not water(1,table.clone(nextCrop)) and changes==1)

-- Ordinary menu rows and the recipe guide share the same double-tap pause.
reset(30)
state.data=data
data.garden["1"]={cropId="Strawberries",readyAt=epoch+1}
local buttons={}
content={}
Widgets.row=function(_,order,_,_,hint,label,enabled,click)
	local b={Selectable=enabled,click=click,label=label,hint=hint}
	buttons[order]=b
	local sub={Text=hint}
	return {Parent=content,order=order,sub=sub,FindFirstChild=function() return {} end,FindFirstChildWhichIsA=function() return if label then b else nil end},sub
end
local ordinaryButton=Widgets.rowButton
Widgets.rowButton=function(row,text,enabled,callback,...)
	if text~="See cost" and not text:match("^Buy ") then return ordinaryButton(row,text,enabled,callback,...) end
	local b={Selectable=enabled,Text=text,click=callback,sub=row.sub,back=buttons[row.order],Destroy=function(self) self.dead=true end}
	buttons[row.order]=b
	return b
end
local renderers={}
local function heading() end
local function note(_,text) assert(text:find("Enchanted",1,true) and text:find("regular",1,true)) end
--[[GardenMenu]]
uiTime+=2
renderers.Garden()
assert(buttons[1].Name=="WaterBed1")
buttons[1].click()
renderers.Garden()
assert(buttons[3].Name=="GardenHarvest" and buttons[3].Selectable)
buttons[3].click()
buttons[6].click()
assert(changes==1 and data.coins==30 and data.garden["1"].watered)
uiTime+=1
buttons[3].click()
assert(changes==2 and data.ingredients.Strawberries==4)
buttons[6].click()
assert(data.coins==30)

-- Repaint a bed without a stage change. Check darkening, prompt and cache.
local CFrame={new=function() return 1 end}
local Color3={fromRGB=function(r) return r end}
local builds=0
local Crops={Stages=5,StageNames={"Seeded","Sprout","Growing","Flowering","Ripe"},
	build=function() builds+=1 return {Destroy=function() end} end}
--[[Stages]]
local Instance={new=function(class) assert(class=="Frame") return {} end}
UDim2.new=function(x,dx,y,dy) return {X=x,Y=y,dx=dx,dy=dy} end
UDim2.fromScale=function(x,y) return {X=x,Y=y} end
UDim2.fromOffset=function(x,y) return {dx=x,dy=y} end
Palette.Leaf,Palette.Gingham="green","pale"
--[[ShowGarden]]
local function setAttr(self,key,v) self[key]=v end
local function getAttr(self,key) return self[key] end
local soil={Size={Y=0.4},CFrame=1,SetAttribute=setAttr,GetAttribute=getAttr}
local bed={soil=soil,prompt={},tag={},label={}}
local plot={beds={bed},gardenPrompt={SetAttribute=setAttr,GetAttribute=getAttr}}
data.garden["1"]={cropId="Matcha",readyAt=epoch+77}
showGarden(plot,data)
assert(plot.gardenPrompt.ActionText=="Open garden")
assert(soil.Watered==false and soil.Color==96 and bed.prompt.ActionText=="Water Matcha")
assert(bed.label.Text=="🍵 💧 1:17" and bed.tag.Enabled and bed.tag.Size.dx==120)
local firstPlants,strip=bed.plants,bed.growth
assert(strip.track.Parent==bed.label and strip.fill.Parent==strip.track and strip.track.Visible)
assert(strip.fill.Size.X==1-77/130)
assert(water(1,table.clone(data.garden["1"])))
showGarden(plot,data)
showGarden(plot,data)
assert(strip==bed.growth and strip.fill.Size.X==1-65/130 and bed.label.Text=="🍵 🌱 1:05")
assert(firstPlants==bed.plants and builds==1 and soil.Watered and soil.Color==62 and bed.prompt.ActionText=="Check garden")
epoch=data.garden["1"].readyAt
showGarden(plot,data)
assert(soil.Ready and bed.prompt.ActionText=="Pick Matcha")
assert(strip.fill.Size.X==1 and bed.label.Text=="🍵 ✓ Pick!")
assert(plot.gardenPrompt.ActionText=="Pick all ripe")
data.garden["1"]=nil
showGarden(plot,data)
assert(plot.gardenPrompt.ActionText=="Open garden")
showGarden(plot,nil)
assert(soil.Watered==nil and soil.Color==96 and not soil.Ready)
assert(not bed.tag.Enabled and not strip.track.Visible and strip.fill.Size.X==0)

-- Fairy Rain must not turn a seven-second sprout back into a seed.
-- Compare a new planting and an older save without duration side by side.
do
	reset(200)
	local other={soil=table.clone(soil),tag={},label={},prompt={}}
	plot.beds[2]=other
	assert(actions.PlantSeed(player,data,"Strawberries",1))
	local plant=data.garden["1"]
	data.garden["2"]={cropId="Strawberries",readyAt=plant.readyAt}
	local legacy=data.garden["2"]
	showGarden(plot,data)
	assert(strip==bed.growth and strip.fill.Size.X==0 and strip.track.Visible)
	assert(other.growth~=strip and other.growth.fill.Size.X==0)
	epoch+=7
	showGarden(plot,data)
	local sprout=bed.plants
	assert(bed.key=="Strawberries:2" and strip.fill.Size.X==1-38/45)
	local offer={id="GrowSpeed",cost=45,level=0,coins=data.coins}
	assert(not actions.BuyUpgrade(player,data,"GrowSpeed",nil) and not legacy.duration)
	assert(actions.BuyUpgrade(player,data,"GrowSpeed",offer))
	assert(legacy.duration==45 and plant.duration==45 and legacy.readyAt==epoch+38)
	showGarden(plot,data)
	assert(sprout==bed.plants and strip.fill.Size.X==other.growth.fill.Size.X and strip.fill.Size.X==1-38/45)
	assert(water(1,table.clone(plant)) and plant.readyAt==epoch+29)
	showGarden(plot,data)
	assert(bed.label.Text=="🍓 🌱 0:29" and other.label.Text=="🍓 💧 0:38")
	assert(strip.fill.Size.X>other.growth.fill.Size.X and not water(1,table.clone(plant)))
	epoch=legacy.readyAt
	showGarden(plot,data)
	assert(other.soil.Ready and other.growth.fill.Size.X==1 and not legacy.watered)
	assert(actions.HarvestAll(player,data))
	showGarden(plot,data)
	assert(actions.PlantSeed(player,data,"Strawberries",1))
	assert(data.garden["1"].duration==41)
	showGarden(plot,data)
	assert(strip.fill.Size.X==0 and bed.label.Text=="🍓 💧 0:41" and not other.tag.Enabled)
	epoch+=40
	assert(water(1,table.clone(data.garden["1"])))
	showGarden(plot,data)
	assert(soil.Ready and strip.fill.Size.X==1 and bed.label.Text=="🍓 ✓ Pick!")
	for _,invalid in {0,0.5,-1,999,"30",false} do
		assert(Upgrades.growSeconds(45,data.upgrades,invalid)==41)
	end
	showGarden(plot,nil)
	plot.beds[2]=nil
end

-- Trigger the real bed prompt. Check owner and range before applying a pour.
local trigger,notice
local notify={FireClient=function(_,_,msg) notice=msg end}
local openPanel={OnClientEvent={Connect=function(self,fn) self.fire=fn end}}
function openPanel:FireClient(p,...)
	assert(p==player)
	self.OnClientEvent.fire(...)
end
local Vector2, closeButton = {zero={}}, {}
local InputHints={kind=function() return "Gamepad" end}
function BakeryUI.open(id)
	assert(id=="Garden")
	currentPanel=id
	buttons={}
	renderers.Garden()
end
--[[OpenGarden]]
--[[ClientGarden]]
--[[Prompt]]
soil.AddTag=function(self,tag) self.tag=tag end
soil.GetAttribute=function(self,key) return self[key] end
soil.BakeryStation,soil.Owner,soil.GardenBed="Bed",111,1
player.UserId=111
reset(30)
data.garden["1"]={cropId="Strawberries",readyAt=epoch+45}
showGarden(plot,data)
hookPrompt({IsA=function() return true end,Parent=soil,Triggered={Connect=function(_,fn) trigger=fn end}})
trigger({UserId=222})
assert(not data.garden["1"].watered and notice:find("cottage"))
nearby=false
trigger(player)
assert(not data.garden["1"].watered and notice:find("garden"))
nearby=true
trigger(player)
assert(data.garden["1"].watered and notice:find("9s") and changes==1)

showGarden(plot,data)
assert(soil.Watered and bed.prompt.ActionText=="Check garden")
state.data=data
notice,currentPanel=nil,nil
local deadline=data.garden["1"].readyAt
trigger(player)
assert(not currentPanel and not notice and changes==1)
uiTime+=1
trigger(player)
assert(currentPanel=="Garden" and not notice and changes==1)
assert(data.garden["1"].readyAt==deadline and data.coins==30)
assert(not next(data.ingredients) and not gardenBedOffer)

-- A locked bed previews the next upgrade, even if a later plot was tapped.
-- Repeated prompts, initial taps, stale prices and denied requests cost nothing.
reset(99999)
state.data=data
soil.GardenBed=8
plot.beds={[8]=bed}
showGarden(plot,data)
assert(bed.tag.Enabled and not strip.track.Visible and bed.tag.Size.dy==30)
assert(soil.Locked and bed.prompt.ActionText=="See next bed" and bed.label.Text:find("60"))
local function buyBed(quote) return Bakery.handle(player,"BuyUpgrade","GardenBeds",quote) end
assert(not buyBed(nil) and not buyBed("60") and not buyBed({level=0,cost=0}))
nearby=false
assert(not buyBed({level=0,cost=60}))
nearby=true
for level=0,5 do
	local price=Upgrades.costFor("GardenBeds",level)
	local before=data.coins
	local quote={id="GardenBeds",level=level,cost=price,coins=before,panel="Garden"}
	data.coins=price-1
	assert(not buyBed(quote))
	trigger(player)
	assert(buttons[-4].Text=="Back" and buttons[-4].sub.Text:find("Save 1 more"))
	data.coins=before
	trigger(player)
	local canceled=buttons[-4]
	canceled.back.click()
	assert(canceled.dead and canceled.back.Text=="See cost")
	for _,coins in {before,before+1} do
		data.coins=coins
		buttons={}
		renderers.Garden()
		assert(buttons[-4].Text=="See cost")
		uiTime+=1
		canceled.click()
		assert(data.coins==coins and changes==level)
	end
	data.coins=before
	trigger(player)
	trigger(player)
	local offer=buttons[-4]
	assert(offer.Selectable and offer.Text=="Buy "..price and offer.sub.Text:find("bed "..(level+3)))
	assert(content.CanvasPosition==Vector2.zero and GuiService.SelectedObject==closeButton)
	offer.click()
	buttons[level+6].click()
	assert(changes==level and data.coins==before and not next(data.garden))
	uiTime+=1
	currentPanel="Pot"
	offer.click()
	currentPanel="Garden"
	state.data=table.clone(data)
	offer.click()
	state.data=data
	assert(changes==level and data.coins==before)
	offer.click()
	offer.click()
	uiTime+=1
	offer.click()
	assert(not buyBed(quote))
	assert(changes==level+1 and data.coins==before-price and data.upgrades.GardenBeds==level+1)
	buttons={}
	renderers.Garden()
	assert(not buttons[-4])
	showGarden(plot,data)
end
assert(not soil.Locked and bed.prompt.ActionText=="Plant a seed")
trigger(player)
assert(not buttons[-4] and not buttons[10].Selectable and changes==6)
assert(not buyBed({level=6,cost=1}))

-- Local animation lifecycle with a simulated render signal. A loaded wet
-- bed stays quiet. Watering plays once and stops on timeout or streaming out.
local function effect()
	local instances,frame,update={},nil,nil
	local vec={}
	local function v(x,y,z)
		return setmetatable({X=x,Y=y,Z=z,Magnitude=math.sqrt(x*x+y*y+z*z)},vec)
	end
	vec.__unm=function(a) return v(-a.X,-a.Y,-a.Z) end
	vec.__add=function(a,b) return v(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
	vec.__sub=function(a,b) return a+(-b) end
	vec.__mul=function(a,k) return v(a.X*k,a.Y*k,a.Z*k) end
	vec.__div=function(a,k) return a*(1/k) end
	local Vector3={new=v,yAxis=v(0,1,0),zAxis=v(0,0,1)}
	local transform={}
	local function cf(x,y,z,a)
		return setmetatable({Position=v(x,y,z),angle=a or 0,VectorToWorldSpace=function(_,d) return d end},transform)
	end
	transform.__mul=function(a,b)
		if b.Position then
			local pos=a.Position+b.Position
			return cf(pos.X,pos.Y,pos.Z,a.angle+b.angle)
		end
		local c,s=math.cos(a.angle),math.sin(a.angle)
		return a.Position+v(b.X*c-b.Y*s,b.Y*c+b.X*s,b.Z)
	end
	local CFrame={identity=cf(0,0,0),new=cf,Angles=function(_,_,angle) return cf(0,0,0,angle) end,
		lookAt=function() return cf(0,0,0) end}
	local Enum={Material={Metal=1,SmoothPlastic=2},PartType={Cylinder=1},MeshType={Sphere=1}}
	local Workspace={}
	local Instance={new=function(kind)
		local obj={kind=kind,PivotTo=function(self,pos) self.pose=pos end,Destroy=function(self) self.gone=true end}
		table.insert(instances,obj)
		return obj
	end}
	local RunService={RenderStepped={Connect=function(_,fn)
		assert(not frame)
		frame=fn
		return {Disconnect=function() frame=nil end}
	end}}
	--[[Shower]]
	soil.GetAttributeChangedSignal=function() return {Connect=function(_,fn) update=fn end} end
	soil.Parent=Workspace
	soil.CFrame=CFrame.identity
	soil.Watered=true
	watchBed(soil)
	update()
	assert(not frame and #instances==0)
	soil.Watered=false
	update()
	soil.Watered=true
	update()
	update()
	assert(frame and instances[2].Name=="WateringCan")
	local visible=0
	for i=1,120 do
		if frame then frame(1/60) end
		for _,obj in instances do
			if obj.kind=="Part" then
				assert(obj.Anchored and not obj.CanCollide and not obj.CanQuery and not obj.CanTouch)
				if obj.Name=="Drop" and obj.Transparency<1 then
					assert(math.abs(obj.Position.X)<2.2 and math.abs(obj.Position.Z)<3.2)
					visible+=1
				end
			end
		end
	end
	assert(visible>0 and not frame and instances[1].gone)
	soil.Watered=false
	update()
	soil.Watered=true
	update()
	soil.Parent=nil
	frame(0.02)
	assert(not frame)
end
effect()
