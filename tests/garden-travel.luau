-- Continue with the real clock and passive status strip. Render the garden menu
-- with the same data and use actual water/harvest actions for the next tap.
local garden=child(bar,"Garden")
local crop,action,badge=child(garden,"Icon"),child(garden,"Caption"),child(garden,"GardenBadge")
local function cue(icon,label,goal)
	refreshKitchen()
	assert(width()==216 and crop.Text==icon and action.Text==label)
	assert(select(3,gardenCue(data,now))==goal and badge.Visible==(goal~=nil))
end
data.pot={choice="StrawberryTart",added={Flour=1}}
data.recipes={StrawberryTart=true}
data.ovens={}
local function plant(id,remain,watered)
	return {cropId=id,readyAt=now+remain,watered=watered}
end
data.garden={["3"]=plant("Matcha",-20),["1"]=plant("Unknown",0)}
cue("🌱","Garden",nil)
data.garden={["2"]=plant("Pistachios",10),["1"]=plant("Cocoa",10)}
cue("🍫","Water","WaterBed1")
assert(badge.Text=="💧")
data.garden["1"].watered=true
cue("🥜","Water","WaterBed2")
data.garden["1"].readyAt=now-1
cue("🍫","Pick!","GardenHarvest")
assert(badge.Text=="🧺" and action.TextColor3=="green")
data.garden={["1"]=plant("Matcha",130,true)}
cue("🍵","2:10","WaterBed1")
assert(badge.Text=="🌱" and action.TextColor3=="red")
now+=129.75
cue("🍵","1s","WaterBed1")
now+=0.25
cue("🍵","Pick!","GardenHarvest")
data.tutorialDone=false
refreshKitchen()
assert(width()==216 and action.Text=="Pick!" and crop.Text=="🍵" and badge.Visible)
data.tutorialDone=true
data.upgrades.GardenBeds=6
data.garden={["8"]=plant("Strawberries",45)}
cue("🍓","Water","WaterBed8")
assert(not garden.click and not garden.Selectable and moved==0 and opened==0)
local savedTicket=ticket
ticket=nil
local renderers,rows={},{}
local ReplicatedStorage={FindFirstChild=function() return nil end}
local expandRow,heading,flipsAt,note=noop,noop,noop,noop
local function live(label,fn) label.Text=fn() end
function Widgets.row(_,order,icon,title,hint,label,enabled,click,accent,side,lesson)
	local row=target("Row")
	row.side,row.lesson=side,lesson
	row.Parent=content
	row.LayoutOrder,row.title,row.hint,row.icon=order,title,hint,{Text=icon}
	row.button=if label then target(label) else nil
	if row.button then row.button.Selectable=enabled row.button.click=click end
	function row:FindFirstChild(name) return if name=="Icon" then self.icon else {} end
	function row:FindFirstChildWhichIsA() return self.button end
	rows[order]=row
	return row,row
end
function Widgets.rowButton(row,label,enabled,click)
	row.button=target(label)
	row.button.label=label
	row.button.click=click
	return row.button
end
function content:FindFirstChild(name)
	for _,row in rows do
		if row.Name==name then return row end
		if row.button and row.button.Name==name then return row.button end
	end
end
local changes=0
local function request(id,a,b)
	changes+=1
	assert(actions[id](nil,data,a,b))
end
--[[Menu]]
local function redraw()
	for _,row in rows do row.Parent=nil end
	rows={}
	renderers.Garden()
end
-- The player walks up to the garden sign. A normal visit prioritizes
-- free actions. A recipe ticket keeps the ingredient list first.
local function visitGarden()
	BakeryUI.open("Garden")
	gardenFromHud=ticket==nil
	gardenLead=nil
	redraw()
	if input=="Gamepad" then GuiService.SelectedObject=gardenFocus(nil) end
end
input="Gamepad"
visitGarden()
assert(gardenFromHud and moved==0 and changes==0 and currentPanel=="Garden")
assert(data.coins==17 and data.pot.added.Flour==1)
assert(rows[8].LayoutOrder==-2 and rows[8].button==GuiService.SelectedObject)
assert(child(rows[8],"Picture").Text=="🍓" and rows[8].icon.Visible==false)
for i,item in Ingredients.Garden do assert(child(rows[11+i],"Picture").Text==item.icon) end
rows[8].button.click()
assert(changes==0)
now+=1
rows[8].button.click()
redraw()
cue("🍓","35s","WaterBed8")
assert(gardenFocus("WaterBed8")==rows[8] and not rows[8].button)
now+=35
cue("🍓","Pick!","GardenHarvest")
data.garden["4"]=plant("Strawberries",-2)
data.garden["2"]=plant("Matcha",-1)
redraw()
assert(rows[9].LayoutOrder==-2 and rows[9].hint=="+8 Strawberries • +3 Matcha")
assert(gardenFocus("WaterBed8")==rows[9].button)
local oldPick=rows[9].button.click
redraw()
now+=1
oldPick()
assert(changes==1 and data.garden["2"])
now+=1
rows[9].button.click()
redraw()
rows[12].button.click()
assert(changes==2 and data.coins==17 and not next(data.garden))
assert(data.ingredients.Strawberries==8 and data.ingredients.Matcha==3 and rows[-1].button.Name=="GardenGuide")
assert(gardenFocus("GardenHarvest")==closeButton and gardenFocus("GardenGuide")==rows[-1].button)
cue("🌱","Garden",nil)
now+=1
input="Touch"
GuiService.SelectedObject=nil
data.garden["5"]=plant("RedBeans",60)
visitGarden()
assert(not GuiService.SelectedObject and rows[5].LayoutOrder==-2 and changes==2)
ticket=savedTicket
local visits=opened
assert(travelForRecipe("Pot") and waypoint=="Pot" and ticket.wishKey==4)
assert(travelForRecipe("Garden") and waypoint=="Garden" and ticket==savedTicket)
assert(opened==visits and moved==0)
visitGarden()
assert(rows[5].LayoutOrder==0 and rows[-1].LayoutOrder==-1)

-- The first tart needs one seed and nine Glimmer for the pantry.
-- Keep paid seed buttons separate from free actions and reject obsolete rows.
local all
Widgets.button=function(parent,text,enabled,click)
	assert(enabled and text=="All controls")
	all={Parent=parent,click=click}
	return all
end
now+=2
data={recipes={CountryBread=true,StrawberryTart=true},pot={choice="StrawberryTart"},
	coins=17,ingredients={},stats={wishes=1,baked=2,sold=1},workers={},garden={},
	ovens={},upgrades={},tutorialDone=true}
state.data=data
changes=0
input="Gamepad"
ticket={recipeId="StrawberryTart"}
visitGarden()
local seed=rows[-1].button
assert(rows[-1].lesson and rows[-1].side==44)
assert(firstBerryPatch(data) and rows[-1].hint:find("4 berries") and rows[-1].hint:find("Need 2"))
assert(rows[-1].icon.Text=="🌱" and rows[-1].icon.TextSize==34 and not rows[1] and all.Name=="ManualGarden")
assert(rows[-1].hint:find("9 ✨ at the pot") and not rows[-1].hint:find("Need 9"))
assert(seed.Name:find("^GardenSeed_Strawberries_1_6_11_2_9_StrawberryTart") and gardenFocus(nil)==rows[-1])
-- Replay a delayed tap against changed server data before a fresh purchase.
do
	local function reject(modify, crop, offer)
		local d=table.clone(data)
		d.pot,d.ingredients,d.garden=table.clone(data.pot),{},{}
		modify(d)
		local coins=d.coins
		assert(not actions.PlantSeed(nil,d,crop or "Strawberries",offer or {bed=1,quote=seed.Name}))
		assert(d.coins==coins and not d.garden["1"])
	end
	reject(function(d) d.coins+=1 end)
	reject(function(d) d.pot.choice="CountryBread" end)
	reject(function(d) d.pot.recipeId="StrawberryTart" end)
	reject(function(d) d.ingredients.Butter=1 end)
	reject(function(d) d.ingredients.Strawberries=1 end)
	reject(function(d) d.ingredients.Strawberries=4 end)
	reject(function(d) d.garden["2"]=plant("Strawberries",12) end)
	reject(function() end,"Cocoa")
	reject(function() end,nil,{bed=1})
	reject(function() end,nil,{bed=2,quote=seed.Name})
	reject(function() end,nil,{bed=1,quote="stale"})
end
assert(rows[-1].NextSelectionRight==seed and rows[-1].NextSelectionDown==seed)
seed.click()
assert(changes==0)
now+=1
currentPanel="Pot"
seed.click()
currentPanel="Garden"
state.data=table.clone(data)
seed.click()
state.data=data
redraw()
seed.click()
assert(changes==0 and data.coins==17)
rows[-1].button.click()
rows[-1].button.click()
assert(changes==1 and data.coins==11 and data.garden["1"].cropId=="Strawberries")
assert(not actions.PlantSeed(nil,data,"Strawberries",{bed=1,quote=seed.Name}) and data.coins==11)
now+=2 -- delayed planting reply
redraw()
assert(rows[-1].icon.Text=="💧")
assert(not rows[1] and rows[-1].Text:find("Free water") and gardenFocus(seed.Name)==rows[-1].button)
rows[-1].button.click()
assert(changes==1)
now+=1
rows[-1].button.click()
redraw()
assert(rows[-1].icon.Text=="⏳")
assert(not rows[-1].button and rows[-1].Text:find("Watered") and changes==2)
assert(gardenFocus("GardenGuide")==rows[-1])
now=data.garden["1"].readyAt
redraw()
assert(rows[-1].hint:find("ready") and gardenFocus("GardenGuide")==rows[-1].button)
assert(rows[-1].icon.Text=="🧺")
local pick=rows[-1].button
assert(pick.label=="Pick 4 🍓" and pick.Size.x==116 and pick.Size.y==48)
pick.click()
pick.click()
now+=2 -- delayed harvest reply
redraw()
assert(child(rows[-1].icon,"Picture").Text=="🍓" and rows[-1].icon.Text=="")
assert(changes==3 and data.ingredients.Strawberries==4 and rows[-1].hint:find("9 ✨ at the pot"))
assert(rows[-1].hint:find("4 🍓 ready • Use 2") and rows[-1].button.label=="To pot")
assert(gardenFocus("GardenGuide")==rows[-1].button)
data.pot.added={Strawberries=1}
data.ingredients.Strawberries=3
redraw()
assert(rows[-1].hint:find("4 🍓 ready • Use 2"))
data.pot.added=nil
data.ingredients.Strawberries=4
redraw()
assert(data.coins==11 and not rows[1] and Ingredients.BasketFor(data,Recipes.ById.StrawberryTart).cost==9)
local oldGoal=waypoint
rows[-1].button.click()
assert(waypoint==oldGoal)
now+=1
redraw() -- an unchanged balance or goal must not keep restarting the guard
rows[-1].button.click()
assert(waypoint=="Pot" and data.pot.choice=="StrawberryTart")
now+=1
all.click()
assert(manualGarden and currentPanel=="Garden")
redraw()
assert(rows[1] and not rows[-1].lesson and rows[6].button.Name=="GardenSeed_Strawberries_1_List")
local stale=rows[6].button.click
now+=1
currentPanel="Pot"
stale()
currentPanel="Garden"
state.data=table.clone(data)
stale()
state.data=data
redraw()
stale()
assert(changes==3 and data.coins==11)
-- A helper taking the last berries must not turn a free selection into a seed purchase.
data.ingredients={}
redraw()
assert(rows[-1].button.Name=="GardenSeed_Strawberries_1" and gardenFocus("GardenGuide")==rows[-1])
rows[-1].button.click()
assert(changes==3)
now+=1
rows[6].button.click()
assert(changes==4 and data.coins==5)
manualGarden=false
data.garden["2"]=plant("Strawberries",30)
assert(not firstBerryPatch(data))
data.garden={["1"]=plant("Cocoa",30)}
assert(not firstBerryPatch(data))
data.garden={}
data.workers.Gardener=true
assert(not firstBerryPatch(data))
data.workers={}
-- Seed preview and return share the real bill. A wallet or bowl change
-- moves focus off Plant, even when the seed itself still costs six.
now+=2
data.coins=17
data.ingredients={Strawberries=1}
visitGarden()
assert(rows[-1].hint:find("Need 1 more 🍓") and rows[-1].hint:find("9 ✨ at the pot"))
local prior=rows[-1].button
now+=1
data.coins=6
redraw()
assert(rows[-1].hint:find("Need 9 more ✨") and gardenFocus(prior.Name)==rows[-1])
prior.click()
rows[-1].button.click()
assert(changes==4 and data.coins==6)
now+=1
prior=rows[-1].button
data.ingredients={}
data.pot.added={Strawberries=1,Butter=1}
redraw()
assert(gardenFocus(prior.Name)==rows[-1] and rows[-1].hint:find("Need 1 more 🍓"))
assert(rows[-1].hint:find("5 ✨ at the pot") and rows[-1].hint:find("Need 5 more ✨"))
data.pot.added=nil
redraw()
now+=1
redraw()
rows[-1].button.click()
assert(data.coins==0 and changes==5)
now+=2
visitGarden()
assert(rows[-1].icon.Text=="💧" and not rows[-1].hint:find("seed"))
now=data.garden["1"].readyAt
redraw()
assert(rows[-1].icon.Text=="🧺" and rows[-1].button.label=="Pick 4 🍓")
now+=1
rows[-1].button.click()
redraw()
assert(changes==6 and rows[-1].hint:find("Need 9 more ✨") and rows[-1].button.label=="To pot")
data.ingredients.Butter=1
data.pot.added={Flour=1,Sugar=1}
redraw()
assert(rows[-1].hint:find("Free mix!") and not rows[-1].hint:find("Need"))
data.pot.added=nil
data.ingredients={}
gardenBedOffer={bed=3,showPrice=true}
assert(not firstBerryPatch(data))

-- A scroll to All controls persists on refresh. On a lesson transition,
-- show the next card from the top, without jumping in the full garden.
do
	local coinsLabel,wishesLabel,watchKey,lastKey={},{},nil,nil
	local originalFind=content.FindFirstChild
	function content:FindFirstChild(name)
		if name=="ManualGarden" then return all end
		return originalFind(self,name)
	end
	local function clearContent()
		for _,row in rows do row.Parent=nil end
		rows,all={},nil
	end
	--[[RenderGarden]]
	GuiService.SelectedObject=nil
	gardenBedOffer=nil
	data.coins=17
	render()
	content.CanvasPosition=48
	render()
	assert(content.CanvasPosition==48)
	data.garden["1"]=plant("Strawberries",10)
	render()
	assert(content.CanvasPosition==0 and rows[-1].button.label=="Water")
	content.CanvasPosition=32
	now+=10
	render()
	assert(content.CanvasPosition==0 and rows[-1].button.label=="Pick 4 🍓")
	local before=changes
	rows[-1].button.click()
	assert(changes==before and data.garden["1"]) -- scrolled action moved under a tap
	now+=1
	render()
	rows[-1].button.click()
	assert(changes==before+1 and not data.garden["1"])
	manualGarden=true
	content.CanvasPosition=99
	render()
	assert(content.CanvasPosition==99 and not all)
end
