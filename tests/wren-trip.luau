-- Opt in from a particular live letter. Use the real recipe, pot, oven,
-- reader and gift handlers while keeping server snapshots separate from taps.
local bread=Recipes.StarterId
InputHints.kind=function() return "Gamepad" end
local destination,notice,notes=nil,nil,0
local Players={LocalPlayer={UserId=7,Character={
	FindFirstChild=function() return {IsA=function() return true end} end,
}}}
local function myStation(name,walking,bed)
	return {name=name,bed=bed,GetAttribute=function(_,key) return if key=="CropId" and bed then "Strawberries" else 7 end}
end
BakeryUI.pointTo=function(name,target,bed)
	if bed then
		assert(name=="Garden" and target.name=="Bed" and target.bed==bed and bed==1)
		notice="Follow berries"
	else
		assert(target.name==name)
	end
	destination=name
	BakeryUI.close(true)
	reading=nil
end
BakeryUI.open=function(name)
	currentPanel=name
	if name=="Wishes" then ticket=nil end
	render()
end
BakeryUI.notify=function(_,text) notice=text notes+=1 end
Widgets.packingBox=noop
Widgets.ticket=noop
--[[Walk]]
function renderers.Pot() firstMixCard() end
request=function(action,a,b)
	calls+=1
	assert(actions[action](nil,data,a,b))
end
local function update()
	local d=table.clone(data)
	for _,key in {"ovens","pot","goods","enchanted","stats","showcase","wishes","ingredients","recipes"} do
		d[key]=table.clone(data[key])
	end
	BakeryUI.setState({data=d,wishKeys=Wishes.keys(data),serverTime=now})
end
local function setup()
	now+=2
	notice,destination,reading,markedWish,state,currentPanel,ticket=nil,nil,nil,nil,nil,nil,nil
	manualPot,manualOven,calls=false,false,0
	data={coins=48,stats={baked=1,sold=0,wishes=0,enchanted=0,earned=18},
		ovens={},pot={last=bread},goods={},enchanted={},upgrades={},showcase={},workers={},
		recipes={[bread]=true},tutorialDone=true,wishes={},ingredients={Flour=2,Milk=1}}
	Wishes.refill(data)
	local wren=data.wishes[1]
	data.wishes={table.clone(wren),wren}
	update()
	return Wishes.key(wren)
end
assert(Customers.ById.Pip.name=="Sir Nib the Mouse" and Workers.ById.Apprentice.name=="Maple")
for _,busy in {"pot","window","guide","ready"} do
	setup()
	data.stats.sold=1
	if busy=="pot" then data.pot.recipeId=bread
	elseif busy=="window" then currentPanel="Wishes"
	elseif busy=="guide" then data.tutorialDone=false
	else data.goods[bread]=1 end
	update()
	if busy=="ready" then assert(notice:find("gift is ready!")) else assert(not notice) end
end
-- When the guide closes just after payment, only the letter should be announced.
for _,sameFrame in {false,true} do
	setup()
	data.tutorialDone=false
	update()
	local before=notes
	data.stats.sold=1
	if not sameFrame then
		update()
		assert(notes==before)
	end
	data.tutorialDone=true
	update()
	update()
	assert(notes==before+1 and notice:find("Read"))
end
function Instance.hasLoafStrip()
	for _,part in Instance.frames do
		if part.Name=="LoafSupplies" and part.Parent==rows[1].text then return true end
	end
	return false
end
local function arrive()
	local key=setup()
	data.stats.sold=1
	update()
	assert(notice:find("Read"))
	showLetter(key)
	assert(rows[1].button.Text=="To pot")
	now+=1
	rows[1].click()
	assert(destination=="Pot" and ticket.wishKey==key and not currentPanel)
	now+=1
	currentPanel="Pot"
	update()
	assert(Instance.hasLoafStrip())
	assert(rows[1].hint=="For Granny Wren" and buttons[1].Text=="Pick bread" and #buttons==2)
	return key
end
for _,scenario in {"window","quick","replace","cancel","manual"} do
	local key=arrive()
	buttons[1].click()
	buttons[1].click()
	assert(calls==1 and data.pot.choice==bread)
	now+=2
	update()
	assert(Instance.hasLoafStrip())
	buttons[1].click()
	assert(calls==1 and not data.pot.recipeId and data.ingredients.Flour==2 and data.ingredients.Milk==1)
	now+=1
	update() -- unrelated snapshots cannot keep the button locked
	assert(now>=nextPurchase)
	assert(buttons[1].Text=="Mix 1" and rows[1].hint=="2 flour + 1 milk")
	now+=1
	buttons[1].click()
	assert(calls==2 and destination=="Pot" and currentPanel=="Pot")
	update()
	assert(not currentPanel and destination=="Oven" and ticket.wrenMix and ticket.wishKey==key)
	assert(data.coins==48 and not next(data.ingredients))
	local quick=scenario=="quick"
	if quick then
		now=data.pot.readyAt
		request("StartBake",1)
	else
		currentPanel="Oven"
		update()
		assert(rows[1].Selectable and rows[1].Name=="OvenSlot1")
		now=data.pot.readyAt
		render()
		assert(buttons[1].Text=="Bake")
		buttons[1].click()
	end
	update()
	assert(ticket.wrenMix and data.ovens["1"])
	now=data.ovens["1"].readyAt
	render()
	if scenario=="manual" then
		buttons[2].click()
		assert(not ticket.wrenMix and manualOven)
		continue
	end
	if not quick then assert(buttons[1].Text=="Collect") end
	if scenario=="cancel" then ticket=nil end
	if scenario=="replace" then data.wishes[2]=table.clone(data.wishes[2]) end
	if scenario=="window" then table.remove(data.wishes,1) end
	rng.NextNumber=function() return if quick then 0 else 1 end
	if quick then request("Collect",1) else buttons[1].click() end
	assert(not reading and calls==4)
	update()
	if scenario=="replace" or scenario=="cancel" then
		assert(not reading and not ticket and data.goods[bread]==1)
		continue
	end
	assert(currentPanel=="Wishes" and reading==key and markedWish==key and rows[1].button.Text==(if quick then "Check gold" else "Give 1"))
	assert((rows[1].title=="Gold loaf")==quick and rows[1].hint=="From bag")
	local give=rows[1].click
	give()
	assert(data.coins==48 and calls==4 and data.stats.wishes==0)
	now+=1
	give()
	give()
	if quick then
		assert(calls==4 and rows[1].button.Text=="Give gold")
		now+=1
		rows[1].click()
	end
	assert(calls==5 and data.stats.wishes==1 and data.coins==77 and data.stats.sold==1)
	assert(not next(data.goods) and not next(data.enchanted) and not table.find(Wishes.keys(data),key))
	content.CanvasPosition=500
	GuiService.SelectedObject=rows[1].button
	update()
	assert(not reading and currentPanel=="Wishes" and content.CanvasPosition==Vector2.zero)
	assert(GuiService.SelectedObject==rows[-1].button and rows[-1].button.Name=="WishPreview")
	assert(rows[-1].lesson=="Display" and rows[-1].button.Text=="Look" and shown.name==Recipes.TartStyles[1])
	local stale=rows[-1].click
	stale()
	assert(not bookPage)
	content.CanvasPosition=48
	update()
	assert(content.CanvasPosition==48)
	now+=1
	stale()
	assert(not bookPage and calls==5)
	rows[-1].click()
	assert(currentPanel=="Recipes" and bookPage=="StrawberryTart" and bookScroll==Vector2.zero)
	assert(calls==5 and data.coins==77)
	now+=1
	local learn=rows[1].click
	learn()
	assert(calls==6 and data.coins==17 and not state.data.recipes.StrawberryTart)
	if quick then
		-- A late purchase must not reopen a book the player closed.
		currentPanel,bookPage,bookAction,GuiService.SelectedObject=nil,nil,nil,nil
		now+=2
		update()
		learn()
		assert(not currentPanel and not ticket and calls==6 and data.coins==17)
		continue
	end
	content.CanvasPosition=90
	GuiService.SelectedObject=rows[3]
	now+=2
	update()
	assert(content.CanvasPosition==Vector2.zero and GuiService.SelectedObject==rows[0].button)
	assert(rows[1].button.Text=="To pot" and rows[0].button.NextSelectionDown==rows[1].button)
	rows[1].click()
	learn()
	assert(currentPanel=="Recipes" and not ticket and calls==6)
	now+=1
	content.CanvasPosition=48
	update()
	assert(content.CanvasPosition==48)
	rows[1].click()
	assert(ticket.recipeId=="StrawberryTart" and not ticket.wishKey and destination=="Pot")
	assert(not currentPanel and not data.pot.choice and not data.pot.recipeId and data.coins==17 and calls==6)
	bookPage=nil
end
for _,why in {"paid","worker","partial","extra","different","many","more ovens"} do
	arrive()
	if why=="paid" then data.ingredients={}
	elseif why=="worker" then data.workers.Apprentice=true
	elseif why=="partial" then data.pot.added={Milk=1}
	elseif why=="extra" then data.goods[bread]=1
	elseif why=="different" then data.wishes[2].customerId="Pip"
	elseif why=="many" then data.wishes[2].amount=2
	else data.upgrades.Ovens=1 end
	update()
	assert(not firstLoafBasket(state.data) and calls==0)
end
