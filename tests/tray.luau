-- Reuse the timer harness, actual transitions, actions and controller selection.
local opened,shown,rim=nil,nil,nil
BakeryUI.open=function(panel) opened=panel end
local notifications=0
BakeryUI.notify=function() notifications+=1 end
local function plateCopy()
	rim={Color="gold"}
	return {FindFirstChild=function(_,name) assert(name=="PlateRim") return rim end}
end
local surface={}
local plate={Clone=plateCopy,FindFirstChild=function() return {} end,GetAttribute=function(_,name)
	if name=="Surface" then return surface end
	assert(name=="TreatScale")
	return 0.45
end}
Palette.Starlight="star"
local function model(name)
	return {IsA=function(_,class) return class=="Model" end,Clone=function()
		shown={name=name,GetChildren=function() return {} end,ScaleTo=function(self,size) self.size=size end,PivotTo=function(self,pos) self.pos=pos end}
		return shown
	end}
end
local previewsFolder={FindFirstChild=function(_,name)
	if name=="ServingPlate" then return plate end
	assert(Recipes.ById[name] and name~=id and name~="StrawberryTart")
	return model(name)
end}
local patterns={FindFirstChild=function(_,name)
	assert(table.find(Recipes.TartStyles,name))
	return model(name)
end}
ReplicatedStorage.FindFirstChild=function(_,name)
	if not loaded then return nil end
	if name=="TreatPreviews" then return previewsFolder end
	if name=="TartPreviews" then return patterns end
	if name=="BreadPreviews" then
		return {FindFirstChild=function(_,style)
			assert(table.find(Recipes.BreadStyles,style))
			return model(style)
		end}
	end
	assert(name==id)
	return model(name)
end
local function snapshot()
	local d=table.clone(data)
	for _,key in {"ovens","pot","goods","enchanted","stats","showcase"} do d[key]=table.clone(data[key]) end
	shown=nil
	BakeryUI.setState({data=d,wishKeys={70,80},serverTime=now})
end
local function station(kind,x,filled)
 local h={Owner=7,CaseSlots=4,CaseFilled=filled,BakeryStation=kind}
 function h:GetAttribute(k) return self[k] end
 function h:IsA(k) return k=="BasePart" end
 function h:IsDescendantOf() return true end
 h.Position=setmetatable({x=x},{__sub=function(a,b) return {Magnitude=math.abs(a.x-b.x)} end})
 return h
end
local first,second,counter=station("Case",10,0),station("Case",25,0),station("Display",5)
local Players={LocalPlayer={UserId=7,Character={FindFirstChild=function() return station("root",0) end}}}
local oven=station("Oven",4)
local CollectionService={GetTagged=function() return {counter,first,second,oven} end}
local Workspace={}
--[[StationChoice]]
local function checkRoute(id,target)
 if id=="Oven" then marks+=1 return end
 assert(id==(if data.stats.sold==0 and data.stats.baked==1 then "Case" else "ShowOne"))
 opened=target
end
BakeryUI.pointTo=checkRoute
--[[Travel]]
local function resetTray()
	now+=2
	state=nil
	GuiService.SelectedObject=nil
	calls=0
	opened=nil
	data={tutorialDone=true,stats={sold=2,baked=4,wishes=2,enchanted=0},tartStyle="Heart",breadStyle="Sun",
		coins=100,pot={},goods={},enchanted={},wishes={},showcase={},ovens={},upgrades={Ovens=1}}
	currentPanel="Pot"
	snapshot()
end
request=function(action,name,enchanted)
	calls+=1
	assert(actions[action](nil,data,name,enchanted))
end
local function collect(name)
	data.ovens["1"]={recipeId=name,readyAt=now}
	assert(actions.Collect(nil,data,1))
	snapshot()
end
-- Ordinary bakes keep a plate when the game ends or is skipped.
-- Slot two finishes first. Missing assets must leave the icon usable.
for _,recipe in Recipes.List do
	for _,available in {true,false} do
		resetTray()
		currentPanel="Oven"
		loaded=available
		data.ovens["1"]=cookie(now+1)
		data.ovens["2"]={recipeId=recipe.id,readyAt=now}
		now+=1
		snapshot()
		local lead=rows[2]
		assert(lead.LayoutOrder==-2 and lead.title=="Ready!" and lead.hint==recipe.name.." • Oven 2")
		assert(lead.button.Text=="Collect" and ovenLead=="OvenSlot2")
		assert(rows[1]:FindFirstChild("Icon").Visible~=false)
		local icon=lead:FindFirstChild("Icon")
		assert(icon.Size==56)
		if available then
			assert(icon.Visible==false and shown.Parent.Name=="FreshTray" and shown.Parent.Parent==lead)
			assert(shown.size==0.45 and shown.pos==surface)
			assert(shown.name==(if recipe.id=="StrawberryTart" then "Heart" elseif recipe.id=="CountryBread" then "Sun" else recipe.id))
		else
			assert(not shown and icon.Visible~=false)
		end
		lead.click()
		lead.click()
		assert(calls==1 and not data.ovens["2"] and data.ovens["1"])
		assert((data.goods[recipe.id] or 0)+(data.enchanted[recipe.id] or 0)==1)
		snapshot()
		assert(rows[1].title=="Ready!" and ovenLead=="OvenSlot1")
		now+=1
		lead.click()
		assert(calls==1 and data.ovens["1"])
	end
end
loaded=true
-- A skipped lesson still leads to a first sale. A ready letter must
-- not hide the case route unless the child chose that letter.
do
	local guest=nil
	local live=Prompts.liveCounter
	Prompts.liveCounter=function() return guest end
	for _,gold in {false,true} do
		for _,letter in {false,true} do
			resetTray()
			currentPanel="Oven"
			data.stats.baked,data.stats.sold,data.stats.wishes=0,0,0
			data.recipes={CountryBread=true}
			if letter then data.wishes={{recipeId="CountryBread",amount=1,customerId="Wren"}} end
			data.ovens["1"]={recipeId="CountryBread",readyAt=now}
			snapshot()
			GuiService.SelectedObject=rows[1].button
			rng.NextNumber=function() return if gold then 0 else 1 end
			rows[1].click()
			snapshot()
			local route=rows[-1]
			assert(route.button.Text=="Find case" and route.hint:find("Pip") and GuiService.SelectedObject==route.button)
			route.click()
			assert(not opened and calls==1)
			now+=1
			guest={id="CountryBread",name="Pip"}
			route.click()
			assert(not opened and calls==1)
			snapshot()
			assert(rows[-1].button.Text=="Find guest")
			guest=nil
			if letter then
				ticket={recipeId="CountryBread",wishKey=70}
				snapshot()
				assert(rows[-1].button.Text=="Wishes")
				ticket=nil
			end
			snapshot()
			rows[-1].click()
			assert(opened==first and calls==1 and data.coins==100 and not next(data.showcase))
			assert((if gold then data.enchanted else data.goods).CountryBread==1)
			data.stats.sold=1
			snapshot()
			if letter then assert(rows[-1].button.Text=="Wishes") end
		end
	end
	Prompts.liveCounter=live
	rng.NextNumber=function() return 1 end
end

-- Every recipe including its serving geometry, fallback, and one exact placement.
for _,recipe in Recipes.List do
	resetTray()
	data.goods[recipe.id]=2
	snapshot()
	assert(not rows[-1]) -- older stock
	collect(recipe.id)
	local tray=rows[-1]
	assert(tray.hint=="Open Sell, then Show 1.") -- exclude old stock
	assert(tray.button.Text=="Find case" and shown.size==0.45 and shown.pos==surface)
	assert(shown.name==(if recipe.id=="StrawberryTart" then "Heart" elseif recipe.id=="CountryBread" then "Sun" else recipe.id))
	assert(rim.Color=="gold" and shown.Parent.Name=="FreshTray")
	tray.click()
	tray.click()
	assert(opened==first and calls==0 and data.goods[recipe.id]==3 and not next(data.showcase))
	assert(actions.DisplayOne(nil,data,recipe.id,{enchanted=false,key="1:1"})) -- at case
	assert(data.goods[recipe.id]==2 and data.coins==100 and data.stats.sold==2)
	assert(data.showcase["1:1"].recipeId==recipe.id and not data.showcase["1:1"].enchanted)
	snapshot()
	assert(not rows[-1]) -- leave older stock alone
	now+=1
	tray.click()
	assert(calls==0)
end

-- Follow the exact pictured variant. Once a helper takes the last fresh
-- treat, older stock or a new bake cannot revive an abandoned selection.
for _,gold in {true,false} do
	resetTray()
	local pile=if gold then data.enchanted else data.goods
	pile.StrawberryTart=2
	data.goods.CountryBread=2
	snapshot()
	rng.NextNumber=function() return if gold then 0 else 1 end
	collect("StrawberryTart")
	rows[-1].click()
	local pick=displayView.pick
	assert(opened==first and pick.id=="StrawberryTart" and pick.gold==gold and not pick.gone)
	pile.StrawberryTart-=1
	snapshot()
	assert(pick.gone and pile.StrawberryTart==2)
	collect("StrawberryTart")
	assert(pick.gone and calls==0)
end
rng.NextNumber=function() return 1 end

-- Repeated bakes have a bounded strip. A helper removes one at a time.
do
	resetTray()
	local icon=Recipes.ById.CountryBread.icon
	for _=1,8 do collect("CountryBread") end
	local strip="\nFresh "..string.rep(" "..icon,6)
	assert(rows[-1].hint=="Open Sell, then Show 1."..strip.." +2")
	data.goods.CountryBread=7
	snapshot()
	assert(rows[-1].hint=="Open Sell, then Show 1."..strip.." +1")
	data.goods.CountryBread=1
	snapshot()
	assert(rows[-1].hint=="Open Sell, then Show 1.")
end

-- Take all includes two different piles. Focus may follow the first card
-- from Collect all but must never jump from plain to enchanted.
for _,panel in {"Pot","Oven"} do
	resetTray()
	currentPanel=panel
	data.ovens={["1"]=cookie(now),["2"]=cookie(now)}
	local roll=0
	rng.NextNumber=function() roll+=1 return if roll==1 then 1 else 0 end
	snapshot()
	local take=rows[if panel=="Pot" then -1 else 3]
	if panel=="Pot" then
		take.click()
		assert(calls==0 and data.ovens["1"])
		now+=1 -- walking to the oven clears the navigation tap guard
		currentPanel="Oven"
		snapshot()
		take=rows[3]
	end
	GuiService.SelectedObject=take.button
	take.click()
	snapshot()
	assert(calls==1 and data.goods[id]==1 and data.enchanted[id]==1)
	local icon=Recipes.ById[id].icon
	assert(rows[-1].hint=="Open Sell, then Show 1.\nFresh  "..icon.." "..ENCHANTED..icon)
	assert(GuiService.SelectedObject==rows[-1].button and rim.Color=="gold")
	rows[-1].click()
	assert(calls==1)
	now+=1
	rows[-1].click()
	assert(opened==first and calls==1)
	request("DisplayOne",id,{enchanted=false,key="1:1"})
	snapshot()
	assert(calls==2 and data.enchanted[id]==1 and not data.goods[id])
	assert(GuiService.SelectedObject==closeButton and rim.Color=="star")
	assert(rows[-1].title:find("Enchanted"))
	now+=1
	rows[-1].click()
	assert(calls==2 and not data.showcase["1:2"])
	request("DisplayOne",id,{enchanted=true,key="1:2"})
	assert(data.showcase["1:2"].enchanted and calls==3)
end
rng.NextNumber=function() return 1 end

resetTray()
data.wishes={{recipeId="CountryBread",amount=2}}
collect("CountryBread")
assert(rows[-1].button.Text=="Wishes" and rows[-1].hint:find("1/2"))
rows[-1].click()
assert(opened=="Wishes" and markedWish==70 and calls==0 and data.goods.CountryBread==1)
collect("CountryBread")
assert(rows[-1].title=="Wish ready!")
data.wishes={}
data.pot.recipeId="CountryBread"
snapshot()
assert(not rows[-1])
data.pot={}
snapshot()
rows={}
kitchenNext(true,true)
assert(not rows[-1]) -- ticket
data.wishes={}
snapshot()
assert(rows[-1].button.Text=="Find case")
rows={}
kitchenNext(true,false,true)
assert(not rows[-1]) -- don't send a guest order to an unrelated case
data.tutorialDone=false
snapshot()
assert(not rows[-1])

resetTray()
data.upgrades.Showcases=1
first.CaseFilled=4
for slot=1,4 do data.showcase["1:"..slot]={recipeId=id} end
collect(id)
assert(rows[-1].button.Text=="Find case")
rows[-1].click()
assert(opened==second and calls==0 and data.goods[id]==1 and not data.showcase["2:1"])
first.CaseFilled=0
resetTray()
for slot=1,4 do data.showcase["1:"..slot]={recipeId=id} end
collect(id)
assert(rows[-1].button.Text=="Open Sell")
rows[-1].click()
assert(opened=="Display" and calls==0 and data.goods[id]==1)
resetTray()
loaded=false
collect(id)
assert(not shown and rows[-1].button.Text=="Find case")
local old=rows[-1]
assert(actions.StockCase(nil,data,1))
snapshot()
old.click()
assert(calls==0 and not rows[-1])
data.showcase={}
data.goods[id]=1
snapshot()
assert(not rows[-1]) -- a case withdrawal is not a bake

-- Peek shows the leading oven even if the other five slots are empty.
resetTray()
loaded=true
currentPanel="Oven"
data.upgrades.Ovens=5
data.ovens["6"]={recipeId="CountryBread",readyAt=now+12}
snapshot()
assert(shown.name=="Sun" and rows[6].button.Name=="OvenSlot6")
assert(rows[6].button.Selectable and rows[6].LayoutOrder<rows[1].LayoutOrder)
GuiService.SelectedObject=rows[6].button
assert(rows[6].button.Text=="Brush 0/3")
now+=12
snapshot()
assert(GuiService.SelectedObject==rows[6].button and rows[6].button.Text=="Collect")
assert(rows[6].LayoutOrder<rows[1].LayoutOrder and calls==0)

-- Two identical requests. Follow the second letter from the oven for both
-- a partial tray and a ready wish. Never give away a treat on navigation.
resetTray()
currentPanel="Oven"
data.recipes={CountryBread=true}
data.wishes={{recipeId="CountryBread",amount=1},{recipeId="CountryBread",amount=2}}
ticket={recipeId="CountryBread",wishKey=80}
collect("CountryBread")
assert(rows[-1].hint:find("1/2") and not wishSuggestion(state.data,false))
rows[-1].click()
assert(markedWish==80 and calls==0)
now+=1
markedWish=nil
collect("CountryBread")
assert(rows[-1].title=="Wish ready!" and wishSuggestion(state.data,true)==2)
rows[-1].click()
assert(markedWish==80 and calls==0 and data.goods.CountryBread==2)

-- An ordinary ready wish is a safe target when the Collect button disappears.
ticket=nil
resetTray()
currentPanel="Oven"
data.wishes={{recipeId="CountryBread",amount=1}}
data.ovens["1"]={recipeId="CountryBread",readyAt=now}
snapshot()
GuiService.SelectedObject=rows[1].button
rows[1].click()
snapshot()
assert(GuiService.SelectedObject==rows[-1].button and rows[-1].button.Text=="Wishes")
rows[-1].click()
assert(not opened and calls==1)
now+=1
rows[-1].click()
assert(opened=="Wishes" and markedWish==70 and calls==1)

-- Find guest only closes the machine. A departed customer must not
-- redirect a late tap to another visitor or the case instead.
do
	local guest,closed={id="CountryBread",name="Granny Wren"},0
	Prompts.liveCounter=function() return guest end
	BakeryUI.close=function(walking) assert(walking) closed+=1 end
	ticket=nil
	resetTray()
	currentPanel="Oven"
	collect("CountryBread")
	assert(rows[-1].button.Text=="Find guest")
	now+=1
	rows[-1].click()
	assert(closed==1 and not opened and calls==0 and data.goods.CountryBread==1)
	guest=nil
	now+=1
	rows[-1].click()
	assert(closed==1 and not opened and calls==0)
	snapshot()
	assert(rows[-1].button.Text=="Find case")
	guest={id="CountryBread",name="Granny Wren"}
	data.wishes={{recipeId="CountryBread",amount=2}}
	snapshot()
	assert(rows[-1].button.Text=="Wishes")

	-- An unfinished bread wish cannot hide the tracked tart after Collect all.
	for _,gold in {false,true} do
		resetTray()
		currentPanel="Oven"
		guest={id="StrawberryTart",name="The Fairy Godmother"}
		data.wishes={{recipeId="CountryBread",amount=2}}
		data.ovens={["1"]={recipeId="CountryBread",readyAt=now},["2"]={recipeId=guest.id,readyAt=now}}
		rng.NextNumber=function() return if gold then 0 else 1 end
		snapshot()
		rows[3].click()
		snapshot()
		local plate=rows[-1]
		assert(not next(data.ovens) and plate.button.Text=="Find guest" and shown.name=="Heart")
		assert(plate.hint:find(guest.name) and plate.hint:find(Recipes.ById.CountryBread.icon))
		assert(plate.hint:find(Recipes.ById.StrawberryTart.icon) and (plate.title:find("Enchanted")~=nil)==gold)
		local before=closed
		guest=nil
		now+=1
		plate.click()
		assert(closed==before and not opened and calls==1)
		snapshot()
		assert(rows[-1].button.Text=="Wishes" and rows[-1].hint:find("1/2"))
	end
	rng.NextNumber=function() return 1 end

	-- A later recipe must still surface when more than one tray is fresh.
	resetTray()
	currentPanel="Oven"
	guest={id="StrawberryTart",name="The Fairy Godmother"}
	collect("CountryBread")
	assert(rows[-1].button.Text=="Find case")
	collect("StrawberryTart")
	assert(rows[-1].button.Text=="Find guest" and shown.name=="Heart")
	guest=nil
	snapshot()
	assert(rows[-1].button.Text=="Find case" and shown.name=="Sun")
end

-- Return to the waiting customer without waiting for an unrelated oven.
-- Use the real Collect, queue, guest tray, snapshot and focus callbacks.
do
	local guest,closed=nil,0
	Prompts.liveCounter=function() return guest end
	BakeryUI.close=function(walking)
		assert(walking)
		closed+=1
		currentPanel=nil
	end
	local function begin()
		ticket=nil
		resetTray()
		currentPanel="Oven"
		guest={id="StrawberryTart",name="The Fairy Godmother"}
		data.ovens["1"]={recipeId=guest.id,readyAt=now}
		data.ovens["2"]=cookie(now+14)
		snapshot()
		assert(not rows[-1] and rows[1].button.Text=="Collect")
	end
	local function guestRow()
		local row=rows[-1]
		assert(row and row.button.Text=="Find guest" and row.title:find("★"))
		assert(row.hint:find(guest.name) and row.LayoutOrder<rows[2].LayoutOrder)
		assert(row.button.Name==ovenLead and watchKey()=="waiting")
		return row
	end
	-- A later, requested tart moves ahead of plain bread only once
	-- ready. Its plate uses the baker's own tart pattern.
	begin()
	data.ovens["1"]={recipeId="CountryBread",readyAt=now-3}
	data.ovens["2"]={recipeId=guest.id,readyAt=now+1}
	snapshot()
	assert(ovenLead=="OvenSlot1" and rows[2].title:find("★"))
	now+=1
	snapshot()
	assert(ovenLead=="OvenSlot2" and shown.name=="Heart" and shown.Parent.Name=="FreshTray")
	local savedGuest=guest
	guest=nil
	assert(watchKey()=="left")
	render()
	assert(ovenLead=="OvenSlot1" and not rows[2].title:find("★"))
	guest=savedGuest
	for _,pile in {data.goods,data.enchanted} do
		pile[guest.id]=1
		snapshot()
		assert(ovenLead=="OvenSlot1" and not rows[2].title:find("★"))
		pile[guest.id]=nil
	end
	data.wishes={{recipeId=guest.id,amount=2}}
	snapshot()
	assert(ovenLead=="OvenSlot1" and not rows[2].title:find("★"))
	data.wishes={{recipeId="CountryBread",amount=1}}
	data.recipes={CountryBread=true}
	ticket={recipeId="CountryBread",wishKey=70}
	snapshot()
	assert(ticket and ovenLead=="OvenSlot1" and not rows[2].title:find("★"))
	ticket=nil
	currentPanel="Pot"
	snapshot()
	assert(rows[-1].title=="★ 2 treats" and rows[-1].button.Text=="Find oven")
	guest=nil
	assert(watchKey()=="left")
	render()
	assert(rows[-1].title=="2 treats" and calls==0)

	for _,gold in {false,true} do
		begin()
		rng.NextNumber=function() return if gold then 0 else 1 end
		GuiService.SelectedObject=rows[1].button
		rows[1].click()
		snapshot()
		local row=guestRow()
		local count=closed
		local bag=if gold then data.enchanted else data.goods
		assert(GuiService.SelectedObject==row.button and bag[guest.id]==1)
		assert((row.title:find("Enchanted")~=nil)==gold)
		row.click() -- rapid second tap after Collect
		assert(closed==count)
		now+=1
		row.click()
		row.click()
		assert(closed==count+1 and not currentPanel and not opened and calls==1)
		assert(data.coins==100 and bag[guest.id]==1 and data.ovens["2"])
	end
	rng.NextNumber=function() return 1 end
	begin()
	local count=closed
	-- An oven keeper collects while the player is decorating a cookie.
	GuiService.SelectedObject=rows[2].button
	assert(actions.CollectAll(nil,data))
	snapshot()
	local old=guestRow()
	assert(GuiService.SelectedObject==rows[2].button)
	GuiService.SelectedObject=old.button
	guest=table.clone(guest) -- same name and pastry, different counter trip
	assert(watchKey()=="left")
	old.click()
	assert(closed==count and calls==0)
	guest=nil
	render()
	assert(not rows[-1] and GuiService.SelectedObject==closeButton)
	old.click()
	assert(not opened and closed==count and calls==0)

	begin()
	collect(guest.id)
	local removed=guestRow()
	data.goods[guest.id]=nil -- cashier takes the last one
	snapshot()
	removed.click()
	assert(not rows[-1] and closed==count and calls==0)
	-- Old stock is not a fresh order. Extra bakes for the case also wait.
	data.goods[guest.id]=1
	snapshot()
	collect("CountryBread")
	assert(not rows[-1])
	begin()
	collect(guest.id)
	data.wishes={{recipeId=guest.id,amount=2}}
	snapshot()
	assert(not rows[-1]) -- a matching unfinished wish protects its tray
	data.wishes[1].amount=1
	snapshot()
	assert(rows[-1].button.Text=="Wishes")
	data.wishes={}
	ticket={recipeId="CountryBread"}
	data.recipes={CountryBread=true}
	snapshot()
	assert(not rows[-1])
	ticket=nil
	data.pot={recipeId="CountryBread",readyAt=now}
	snapshot()
	assert(guestRow().LayoutOrder<rows[-3].LayoutOrder and rows[-3].button.Text=="Bake")
	data.pot={}
	snapshot()
	local beforeReady=guestRow()
	now=data.ovens["2"].readyAt
	render()
	local afterReady=guestRow()
	assert(beforeReady~=afterReady and rows[2].button.Text=="Collect")
	beforeReady.click()
	assert(calls==0 and closed==count)

	-- The new guest tray stays above two other finished bakes. Taking
	-- the guest's plate and leaving must not collect either extra loaf.
	for _,gold in {false,true} do
		begin()
		data.upgrades.Ovens=2
		local bread={recipeId="CountryBread",readyAt=now-2}
		local other={recipeId="CountryBread",readyAt=now-1}
		data.ovens["2"],data.ovens["3"]=bread,other
		snapshot()
		assert(ovenLead=="OvenSlot1" and rows[1].title:find(guest.name))
		rng.NextNumber=function() return if gold then 0 else 1 end
		GuiService.SelectedObject=rows[1].button
		local prior=closed
		rows[1].click()
		snapshot()
		local tray=guestRow()
		assert(GuiService.SelectedObject==tray.button and tray.hint:find("★"))
		assert(rows[2].button.Text=="Collect" and rows[3].button.Text=="Collect")
		assert(rows[2].LayoutOrder<rows[4].LayoutOrder and rows[4].button.Text=="Collect all (2)")
		assert((tray.title:find("Enchanted")~=nil)==gold)
		tray.click()
		assert(closed==prior and calls==1)
		now+=1
		tray.click()
		tray.click()
		assert(closed==prior+1 and not currentPanel and calls==1)
		local bag=if gold then data.enchanted else data.goods
		assert(bag[guest.id]==1 and not data.goods.CountryBread and not data.enchanted.CountryBread)
		assert(data.ovens["2"]==bread and data.ovens["3"]==other and data.stats.baked==5)
		assert(data.coins==100 and data.stats.sold==2 and not opened)
	end
	rng.NextNumber=function() return 1 end

	-- A helper can finish the selected order. Leave manual focus on
	-- the other ready oven, and invalidate stale directions on withdrawal.
	begin()
	data.ovens["1"].readyAt=now-11
	data.ovens["2"]=cookie(now)
	snapshot()
	GuiService.SelectedObject=rows[2].button
	assert(actions.CollectAll(nil,data,now-10))
	assert(data.ovens["2"] and not data.ovens["1"])
	snapshot()
	local offered=guestRow()
	assert(GuiService.SelectedObject==rows[2].button)
	data.goods[guest.id]=nil
	snapshot()
	offered.click()
	assert(not rows[-1] and ovenLead=="OvenSlot2" and calls==0 and currentPanel=="Oven")
	assert(GuiService.SelectedObject==rows[2].button)

	-- Maple can begin a new batch while the player reaches for Find guest.
	-- Use the real mix, timer and collection logic for plain and gold orders.
	for _,gold in {false,true} do
		begin()
		local prior=closed
		rng.NextNumber=function() return if gold then 0 else 1 end
		GuiService.SelectedObject=rows[1].button
		rows[1].click()
		snapshot()
		local original=guestRow()
		assert(GuiService.SelectedObject==original.button)
		now+=1
		data.recipes={CountryBread=true}
		data.ingredients={Flour=2,Milk=1}
		assert(actions.StartMix(nil,data,"CountryBread"))
		local bowl,other=data.pot,data.ovens["2"]
		snapshot()
		original.click()
		local mixing=guestRow()
		assert(calls==1 and closed==prior and currentPanel=="Oven")
		assert(mixing.LayoutOrder<rows[-3].LayoutOrder and rows[-3].Name=="KitchenPot")
		assert(GuiService.SelectedObject==mixing.button)
		now=bowl.readyAt
		render()
		mixing.click()
		local ready=guestRow()
		assert(ready.LayoutOrder<rows[-3].LayoutOrder and rows[-3].button.Text=="Bake")
		assert(GuiService.SelectedObject==ready.button and closed==prior)
		GuiService.SelectedObject=rows[-3].button
		snapshot()
		assert(GuiService.SelectedObject==rows[-3].button)
		local find=guestRow()
		find.click()
		find.click()
		assert(closed==prior+1 and not currentPanel and not opened and calls==1)
		assert(data.pot==bowl and bowl.batches==1 and bowl.recipeId=="CountryBread")
		assert(not data.ovens["1"] and data.ovens["2"]==other and data.stats.baked==5)
		local bag=if gold then data.enchanted else data.goods
		assert(bag[guest.id]==1 and data.coins==100 and data.stats.sold==2)
	end
	rng.NextNumber=function() return 1 end

	-- A different guest with the same order cannot inherit a tap.
	begin()
	data.ovens["2"]=cookie(now)
	collect(guest.id)
	local oldGuest=guestRow()
	guest=table.clone(guest)
	oldGuest.click()
	assert(watchKey()=="left" and currentPanel=="Oven")
	data.pot={recipeId="CountryBread",readyAt=now}
	snapshot()
	assert(guestRow().LayoutOrder<rows[2].LayoutOrder and rows[0].button.Text=="Bake")
	data.ovens["1"]={recipeId="CountryBread",readyAt=now+5}
	snapshot()
	local full=guestRow()
	assert(not rows[0].button.Selectable and rows[2].button.Text=="Collect")
	rows[0].click()
	assert(calls==0 and data.pot.recipeId=="CountryBread")
	data.wishes={{recipeId=guest.id,amount=2}}
	snapshot()
	full.click()
	assert(not rows[-1] and currentPanel=="Oven" and calls==0)
	data.wishes[1].amount=1
	snapshot()
	assert(not rows[-1] and ovenLead=="OvenSlot2")
	data.wishes={{recipeId="CountryBread",amount=1}}
	ticket={recipeId="CountryBread",wishKey=70}
	data.recipes={CountryBread=true}
	snapshot()
	assert(ticket and not rows[-1])
	ticket=nil
	data.goods.CountryBread=1
	snapshot()
	assert(not rows[-1] and ovenLead=="OvenSlot2") -- a ready letter takes priority
	data.wishes={}
	snapshot()
	local active=guestRow()
	local saved=guest
	guest=nil
	assert(watchKey()=="left")
	active.click()
	render()
	assert(not rows[-1] and currentPanel=="Oven" and calls==0)
	guest=saved
	snapshot()
	local taken=guestRow()
	data.goods[guest.id]=nil
	snapshot()
	taken.click()
	assert(not rows[-1] and currentPanel=="Oven" and calls==0)
	-- Without batter, a matching wish still owns the fresh plate.
	begin()
	data.ovens["2"]=cookie(now)
	collect(guest.id)
	data.wishes={{recipeId=guest.id,amount=2}}
	snapshot()
	assert(not rows[-1] and ovenLead=="OvenSlot2")
	data.wishes[1].amount=1
	snapshot()
	assert(rows[-1].button.Text=="Wishes" and calls==0 and data.ovens["2"])

	-- Collecting both together while a third runs still finds the
	-- guest's pastry ahead of a case sale.
	begin()
	data.upgrades.Ovens=2
	data.ovens["3"]={recipeId="CountryBread",readyAt=now}
	snapshot()
	GuiService.SelectedObject=rows[4].button
	rows[4].click()
	snapshot()
	assert(GuiService.SelectedObject==guestRow().button and calls==1)
	assert(data.goods.CountryBread==1 and data.goods.StrawberryTart==1 and data.ovens["2"])
end

-- A tart order behind bread batter. Simulate a helper clearing the bowl
-- before the customer's new Find prompt replicates.
do
	local prompt={IsA=function(_,kind) return kind=="ProximityPrompt" end}
	local guest={name="Pip",id="StrawberryTart",icon="🥧",root={FindFirstChild=function() return prompt end}}
	local active,arrived,walks=guest,false,0
	Prompts.liveCounter=function() return active end
	Prompts.potOrder=function(d)
		if not active or not arrived or d.pot.recipeId then return nil end
		for _,batch in d.ovens do if batch.recipeId==guest.id then return nil end end
		return guest
	end
	BakeryUI.orderGuide=function(target,p,person)
		assert(target=="Pot" and p==prompt and person==guest)
		walks+=1
	end
	ticket=nil
	resetTray()
	currentPanel="Oven"
	data.pot={recipeId="CountryBread",readyAt=now,batches=1}
	snapshot()
	assert(ovenLead=="KitchenPot" and rows[-3].button.Text=="Bake")
	data.pot={}
	data.ovens["1"]={recipeId="CountryBread",readyAt=now+10}
	snapshot()
	assert(not rows[-3] and watchKey()=="oven")
	arrived=true
	assert(watchKey()=="pot")
	render()
	local back=rows[-3]
	assert(back.title=="★ Strawberry Tart" and back.hint=="For Pip")
	assert(back.button.Text=="Find pot" and ovenLead==back.button.Name)
	back.click()
	assert(walks==1 and calls==0 and data.coins==100 and not next(data.pot))
	snapshot()
	back.click()
	assert(walks==1)
	active=nil
	assert(watchKey()=="left")
	render()
	assert(not rows[-3])
	active=guest
	ticket={recipeId="CountryBread"}
	data.recipes={CountryBread=true}
	snapshot()
	assert(not rows[-3])
	ticket=nil
	data.wishes={{recipeId="CountryBread",amount=1}}
	data.goods.CountryBread=1
	snapshot()
	assert(not rows[-3] and rows[-1].title=="Wish ready!")
	data.wishes,data.goods={},{}
	data.ovens["2"]={recipeId=guest.id,readyAt=now+15}
	snapshot()
	assert(not rows[-3] and rows[2].title:find("★") and not rows[1].title:find("★"))
	now+=15
	render()
	assert(rows[2].button.Text=="Collect" and rows[2].title:find("★") and not rows[-3])
	data.ovens["2"]=nil
	snapshot()
	assert(not rows[-3] and ovenLead=="OvenSlot1" and calls==0)
end
