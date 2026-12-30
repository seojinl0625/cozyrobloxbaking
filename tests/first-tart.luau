-- Continue in the same kitchen harness, with real server actions and
-- independently delivered snapshots. Only a book trip opts into this help.
local panel,ContextActionService={},{UnbindAction=noop}
local moveMarker,refreshWishDock=noop,noop
renderers.Garden=noop
--[[Close]]
local tart="StrawberryTart"
note=function(order,text)
	if currentPanel=="Pot" and rows[1] then rows[1].details=text rows[1].detailOrder=order end
end
local function letter(amount)
	return {recipeId=tart,customerId="Puddle",amount=amount,reason="for my royal pond banquet",reward=math.floor(amount*30*1.75+5)}
end
local function startTart(picked)
	now+=2
	destination,notice,state,GuiService.SelectedObject=nil,nil,nil,nil
	calls,manualOven,manualPot,currentPanel=0,false,false,"Pot"
	ticket={recipeId=tart}
	data={coins=17,stats={wishes=1,baked=2,sold=1,enchanted=0,earned=47},
		recipes={[bread]=true,[tart]=true},ingredients={},pot=if picked then {choice=tart} else {},
		ovens={},goods={},enchanted={},wishes={},workers={},upgrades={},garden={},showcase={},
		tartStyle="Ring",tutorialDone=true}
	update()
end
-- The five pictures reflect real stock, including a single berry. A
-- slow recipe reply must never turn a retry into a different action.
do
	local create, parts = Instance.new, {}
	Instance.new = function(kind)
		local part = create(kind)
		table.insert(parts, part)
		return part
	end
	local function check(marks)
		local strip
		for _,part in Instance.frames do
			if part.Name=="TartSupplies" then strip=part end
		end
		assert(strip and strip.Parent==rows[1].text and not strip.Selectable)
		local seen={}
		for _,part in parts do
			if part.Parent==strip then
				assert(part.Active==false and part.Selectable==false)
				seen[part.Name]=part.Text
			end
		end
		for i,id in {"Flour","Butter","Sugar","Strawberries","Strawberries"} do
			assert(seen["TartItem"..i]==Ingredients.ById[id].icon)
			assert(seen["TartMark"..i]==marks[i])
		end
		table.clear(parts)
	end
	for _,kind in {"plant","grow","short","free","paid"} do
		startTart(false)
		data.coins=if kind=="plant" then 6 elseif kind=="paid" then 11 else 5
		data.ingredients={Butter=1,Strawberries=1}
		if kind=="grow" then data.garden["1"]={cropId="Strawberries",readyAt=now+10}
		elseif kind=="free" then data.ingredients=table.clone(Recipes.ById[tart].ingredients)
		elseif kind=="paid" then data.ingredients={Strawberries=2} end
		update()
		buttons[1].click()
		now+=2
		update()
		buttons[1].click()
		assert(calls==1 and not destination and data.pot.choice==tart and not data.pot.recipeId)
		if kind=="grow" then
			assert(rows[1].hint:find("growing") and deadline==now+8)
			check({"2"..CURRENCY,"✓","3"..CURRENCY,"✓","⏳"})
			now=deadline
			render()
			assert(rows[1].hint:find("Pick berries") and buttons[1].Text=="Garden")
			check({"2"..CURRENCY,"✓","3"..CURRENCY,"✓","🧺"})
			buttons[1].click()
			assert(destination=="Garden" and notice=="Follow berries" and calls==1 and data.coins==5)
			assert(data.garden["1"] and data.ingredients.Strawberries==1 and ticket.recipeId==tart)
		elseif kind=="plant" then
			assert(rows[1].hint:find("Plant") and rows[1].hint:find("6 "..CURRENCY))
			check({"2"..CURRENCY,"✓","3"..CURRENCY,"✓","🌱"})
			now+=1
			data.coins=5
			update()
			assert(buttons[1].Text:find("Pick bread"))
			buttons[1].click()
			assert(calls==1 and data.pot.choice==tart)
		elseif kind=="short" then
			assert(buttons[1].Text:find("Pick bread") and data.coins==5)
		elseif kind=="free" then
			check({"✓","✓","✓","✓","✓"})
			now+=1
			update()
			buttons[1].click()
			assert(calls==2 and data.coins==5 and data.pot.recipeId==tart)
		else
			assert(data.coins==11)
			now+=1
			GuiService.SelectedObject=buttons[1]
			local saved=request
			local queued
			request=function(action,id,seen)
				assert(action=="BasketMix" and id==tart and type(seen)=="table")
				assert(seen.coins==11 and seen.quote==Ingredients.BasketFor(data,Recipes.ById[tart]).quote)
				queued=seen
			end
			buttons[1].click()
			request=saved
			now+=2
			data.coins=12
			assert(queued and not actions.BasketMix(nil,data,tart,queued))
			assert(not data.pot.recipeId and data.ingredients.Strawberries==2 and not destination and not ticket.guidedMix)
			update()
			assert(GuiService.SelectedObject==rows[1] and rows[1].hint:find("12 - 9 = 3 left",1,true))
			buttons[1].click()
			assert(calls==1 and data.coins==12)
			now+=1
			update()
			buttons[1].click()
			assert(calls==2 and data.coins==3 and data.pot.recipeId==tart and not destination)
			update()
			assert(destination=="Oven" and ticket.guidedMix and not currentPanel)
		end
	end
	Instance.new=create
end
startTart(false)
assert(not Instance.hasLoafStrip())
assert(buttons[1].Text=="Pick tart")
GuiService.SelectedObject=buttons[1]
buttons[1].click()
update()
assert(GuiService.SelectedObject==buttons[1] and buttons[1].Text=="Garden")
buttons[1].click()
assert(not destination and calls==1)
now+=1
buttons[1].click()
assert(destination=="Garden" and not currentPanel and data.coins==17)
currentPanel="Garden"
assert(actions.PlantSeed(nil,data,"Strawberries",1))
update()
assert(destination=="Garden" and data.coins==11)
BakeryUI.close()
assert(ticket and not currentPanel)
now=data.garden["1"].readyAt
assert(quick.Bed(nil,data,1))
update()
assert(destination=="Pot" and data.ingredients.Strawberries==4)
currentPanel="Pot"
update()
assert(rows[1].hint=="11 - 9 = 2 left" and rows[1].details:find("Butter"))
assert(rows[1].lesson=="Compact" and rows[1].icon.Size==36 and rows[1].title=="Berry tart")
assert(rows[1].detailOrder>buttons[1].LayoutOrder and rows[1].detailOrder<buttons[2].LayoutOrder)
assert(rows[1].NextSelectionDown==buttons[1] and buttons[1].Text:find("Buy & mix 9"))
buttons[1].click()
assert(data.coins==11 and calls==1)
now+=1
buttons[1].click()
buttons[1].click()
assert(data.coins==2 and data.ingredients.Strawberries==2 and calls==2 and destination=="Pot")
update()
assert(ticket.guidedMix and destination=="Oven" and not currentPanel)
currentPanel="Oven"
update()
assert(rows[1].Name=="OvenSlot1" and deadline==data.pot.readyAt)
game:checkBowl(rows[1],true)
local originalDeadline=deadline
BakeryUI.close()
assert(not game.tick and not currentPanel and ticket and ticket.guidedMix)
currentPanel="Oven"
update()
game:checkBowl(rows[1],true)
assert(deadline==originalDeadline and data.coins==2 and not next(data.ovens))
now=deadline
render()
game:checkBowl(rows[1],false)
assert(rows[1].lesson=="Oven" and buttons[1].Parent==rows[1].actions)
assert(buttons[1].Text=="Bake")
buttons[1].click()
update()
assert(rows[1].lesson=="Oven" and rows[1].button.Text=="Add 0/4")
rows[1].click()
assert(rows[1].button.Text=="Add 1/4")
now=data.ovens["1"].readyAt
render()
assert(rows[1].lesson=="Oven" and buttons[1].Parent==rows[1].actions and buttons[1].Text=="Collect")
rng.NextNumber=function() return 1 end
data.wishes={letter(2),letter(3)}
buttons[1].click()
assert(destination=="Oven")
update()
assert(not ticket and destination=="Case" and data.goods[tart]==1 and not next(data.showcase))
assert(caseRecipe and not currentPanel and data.coins==2)
local cleared=false
waypoint={Destroy=function() cleared=true end}
local priorNotes=notes
update()
assert(caseRecipe and not cleared and notes==priorNotes)
assert(actions.StockCase(nil,data,1))
assert(not cleared and notes==priorNotes)
update()
assert(not caseRecipe and cleared and not waypoint and notice:find("Visitors"))
assert(data.coins==2 and data.showcase["1:1"].recipeId==tart)
update()
assert(notes==priorNotes+1)

startTart(true)
data.ingredients={Strawberries=2}
data.coins=8
update()
assert(not buttons[1].Selectable and rows[1].hint:find("Need 1 more"))
now+=1
buttons[1].click()
assert(calls==0)
data.coins=11
update()
now+=1
GuiService.SelectedObject=buttons[1]
local stalePay=buttons[1].click
data.ingredients.Flour=1
update()
assert(GuiService.SelectedObject==rows[1])
buttons[1].click()
now+=1
stalePay()
assert(calls==0 and data.coins==11)
local send=request
request=function() end -- rejected mix
buttons[1].click()
update()
assert(not destination and not ticket.guidedMix and currentPanel=="Pot")
request=send
data.ingredients=table.clone(Recipes.ById[tart].ingredients)
now+=1
update()
assert(buttons[1].Text=="Mix 1")
buttons[1].click()
assert(not data.pot.recipeId)
now+=1
buttons[1].click()
update()
assert(data.coins==11 and destination=="Oven")
now=data.pot.readyAt
assert(quick.Oven(nil,data))
currentPanel="Oven"
update()
BakeryUI.close()
assert(ticket and ticket.guidedMix and not currentPanel)
now=data.ovens["1"].readyAt
rng.NextNumber=function() return 0 end
assert(quick.Oven(nil,data))
local ready=letter(1)
data.wishes={letter(3),ready,table.clone(ready)}
local key=Wishes.key(ready)
update()
assert(not ticket and data.enchanted[tart]==1 and destination=="Oven" and not caseRecipe)
assert(currentPanel=="Wishes" and reading==key and markedWish==key)
assert(rows[0].button.Text=="Keep" and rows[1].hint:find("enchanted") and rows[1].button.Text=="Check gold")
local give=rows[1].click
give()
assert(data.enchanted[tart]==1 and data.coins==11)
table.remove(data.wishes,1)
update()
now+=1
give()
assert(reading==key and data.enchanted[tart]==1 and data.stats.wishes==1)
rows[1].click()
rows[1].click()
assert(rows[1].button.Text=="Give gold" and data.stats.wishes==1)
now+=1
rows[1].click()
assert(data.stats.wishes==2 and data.coins==68 and not data.enchanted[tart])
assert(not table.find(Wishes.keys(data),key))
BakeryUI.close()

-- A night sale waits for sunrise. Giving or selling a loose tart should
-- never announce that the tart went on display.
for _,path in {"night","gone","other recipe"} do
	startTart(true)
	data.pot={last=tart}
	data.ovens["1"]={recipeId=tart,readyAt=now}
	data.coins=2
	currentPanel=nil
	ticket.guidedMix=true
	update()
	rng.NextNumber=function() return 1 end
	local ok,message=quick.Oven(nil,data)
	assert(ok and not message:find("case"))
	update()
	assert(caseRecipe and destination=="Case")
	Workspace.IsNight=true
	if path=="night" then assert(actions.StockCase(nil,data,1))
	elseif path=="gone" then data.goods={}
	else data.pot.choice=bread end
	update()
	assert(not caseRecipe)
	if path=="night" then assert(notice:find("Tart on display") and notice:find("sunrise") and data.coins==2) else assert(not notice) end
	Workspace.IsNight=false
end

startTart(true)
buttons[2].click()
assert(manualPot and not ticket and calls==0)
for _,why in {"worker","other","partial","wish","none","experienced","full"} do
	startTart(true)
	if why=="worker" then data.workers.Apprentice=true
	elseif why=="other" then data.pot.choice=bread
	elseif why=="partial" then data.pot.added={Flour=1}
	elseif why=="wish" then ticket.wishKey=33
	elseif why=="none" then ticket=nil
	elseif why=="experienced" then data.stats.baked=8
	else data.goods[bread]=1 end
	assert(not firstTartBasket(data))
end
for _,kind in {"empty","manual","other","wish"} do
	startTart(true)
	currentPanel="Garden"
	if kind~="empty" then
		data.garden["1"]={cropId=if kind=="other" then "Matcha" else "Strawberries",readyAt=now+30}
	end
	if kind=="manual" then manualGarden=true end
	if kind=="wish" then ticket.wishKey=33 end
	BakeryUI.close()
	assert(not ticket)
end
