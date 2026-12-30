-- Exercise the full oven panel with the actual pot row and server actions.
local stationNames,stationPart={},nil
local panel,panelSubtitle,PANELS,SUBTITLES={Visible=true},{},{},{}
local moveMarker=noop
InputHints.kind=function() return "Gamepad" end
--[[Open]]
local ContextActionService,refreshWishDock={UnbindAction=noop},noop
--[[TrayClose]]
loaded=false
UDim2.fromOffset=function(x,y) return {width=x,height=y} end
local expansion
expandRow=function(order)
	expansion=Widgets.row(content,order,"","More ovens","","Buy",true,function() error("Unexpected purchase") end)
end
function content:GetDescendants()
	local out={}
	for _,row in rows do
		row.IsDescendantOf=function() return row.Parent==content end
		row.IsA=function(_,kind) return kind=="GuiObject" or kind=="Frame" end
		if row.Selectable then table.insert(out,row) end
		table.insert(out,row.button)
	end
	return out
end
local function refresh()
	local d=table.clone(data)
	d.pot=table.clone(data.pot)
	d.ovens=table.clone(data.ovens)
	state={data=d}
	render()
end
local function focus(name)
	local target=GuiService.SelectedObject
	assert(target and target.Name==name and target~=expansion.button,name)
	assert(table.find(content:GetDescendants(),target) or target==closeButton)
end
local function arrive()
	GuiService.SelectedObject=nil
	state={data=data}
	BakeryUI.open("Oven")
end
data.coins=10000
data.tutorialDone=true
data.wishes={}
data.ovens={}
data.stats.enchanted=0
arrive()
focus("Close")
assert(expansion.button.Selectable and calls==0)
data.pot={recipeId=id,batches=3,readyAt=now+3}
data.ovens["2"]=cookie(now+12)
arrive()
focus("KitchenPot")
assert(rows[-3].Selectable and rows[-3].title:find("3 batches"))
assert(rows[-3].title:find(Recipes.ById[id].icon,1,true))
game:checkBowl(rows[-3],true)
local release=holdDecoration(rows[-3],nil,Enum.KeyCode.ButtonA)
refresh()
game:checkBowl(rows[-3],true)
assert(rows[-3].LayoutOrder<rows[2].LayoutOrder and rows[2].LayoutOrder<expansion.LayoutOrder)
now+=3
refresh()
focus("KitchenPot")
assert(rows[-3].button.Text=="Bake 1" and rows[-3].hint:find("oven 1"))
game:checkBowl(rows[-3],false,"Pour into oven 1.")
assert(rows[-3].button.Size.height==46 and rows[-3].actions.Size.height==46)
release(Enum.UserInputState.End)
rows[-3].click()
assert(calls==0 and data.pot.batches==3 and not data.ovens["1"])
now+=1
local stale=rows[-3].click
render()
stale()
assert(calls==0)
local pour=rows[-3].click
pour()
pour()
assert(calls==1 and data.pot.batches==2 and data.ovens["1"])
refresh()
focus("OvenSlot2")
assert(not rows[0].button.Selectable and rows[0].hint:find("2 left in pot"))
game:checkBowl(rows[0],false,"2 left in pot. Collect when ready.")
now+=1
pour()
assert(calls==1)
-- Two ready treats come before more batter. Taking one keeps the
-- other ahead of Bake, even with a newly available slot.
now=data.ovens["1"].readyAt
refresh()
assert(rows[3].LayoutOrder==-1 and rows[2].LayoutOrder==-2 and rows[3].title=="2 ready to collect")
focus("OvenSlot2")
local take,all=rows[2].click,rows[3].click
refresh()
take()
all()
assert(calls==1)
rows[2].click()
refresh()
focus("OvenSlot1")
assert(rows[0].button.Selectable and rows[1].LayoutOrder<rows[0].LayoutOrder)
rows[1].click()
assert(calls==2)
now+=1
rows[1].click()
refresh()
focus("KitchenPot")
assert(calls==3 and data.stats.baked==2 and not next(data.ovens))
now+=1
rows[-3].click()
refresh()
focus("KitchenPot")
assert(data.pot.batches==1 and rows[-3].button.Text=="Bake" and rows[-3].hint:find("oven 2"))
now+=1
rows[-3].click()
refresh()
focus("OvenSlot1")
assert(not data.pot.recipeId and calls==5)
now=data.ovens["2"].readyAt
refresh()
rows[3].click()
refresh()
focus("Close")
assert(calls==6 and data.stats.baked==4 and data.coins==10000)

-- An oven due at the same time as the mix wins the tie. A manual
-- selection on a different occupied oven survives an unrelated refresh.
data.pot={recipeId=id,batches=1,readyAt=now+4}
data.ovens["2"]=cookie(now+4)
arrive()
focus("OvenSlot2")
data.upgrades.Ovens=2
data.ovens["3"]=cookie(now+8)
refresh()
GuiService.SelectedObject=rows[3].button
refresh()
focus("OvenSlot3")
now+=4
arrive()
focus("OvenSlot2")
local oldCollect=rows[2].click
currentPanel="Pot"
oldCollect()
potRow(0,1)
local walk=rows[0].click
currentPanel="Oven"
walk()
assert(calls==6 and marks==0 and not data.ovens["1"])

-- The oldest loaf stays available, but a waiting guest's ready tart
-- should be visible and focused before Collect all on a small screen.
do
	now+=2
	data.pot,data.goods,data.enchanted={},{},{}
	local guest={id="StrawberryTart",name="The Fairy Godmother"}
	Prompts.liveCounter=function() return guest end
	ReplicatedStorage.FindFirstChild=function() return nil end -- picture fallback
	data.ovens={
		["1"]={recipeId="CountryBread",readyAt=now-9},
		["2"]={recipeId=guest.id,readyAt=now-1},
		["3"]={recipeId=guest.id,readyAt=now-2},
	}
	arrive()
	focus("OvenSlot3")
	assert(rows[3].title=="★ For "..guest.name and rows[3].hint:find("Strawberry Tart"))
	assert(rows[3].LayoutOrder<rows[4].LayoutOrder and rows[4].LayoutOrder<rows[1].LayoutOrder)
	assert(not rows[2].title:find("★") and rows[4].button.Text=="Collect all (3)")
	local stale=rows[3].click
	GuiService.SelectedObject=rows[1].button
	data.ovens["2"].readyAt=now-2
	refresh()
	focus("OvenSlot1")
	assert(ovenLead=="OvenSlot2" and not rows[3].title:find("★"))
	stale()
	assert(calls==6 and data.ovens["3"])
	arrive()
	focus("OvenSlot2")
	local take=rows[2].click
	take()
	take()
	assert(calls==7 and data.ovens["1"] and not data.ovens["2"] and data.ovens["3"])
	assert((data.goods[guest.id] or 0)+(data.enchanted[guest.id] or 0)==1)
	refresh()
	focus("OvenSlot1")
	assert(not rows[3].title:find("★"))
end

-- Use the real menu switch while a first loaf is still mixing.
do
	local more
	function Widgets.button(_,label,enabled,click)
		assert(label=="All controls" and enabled)
		more=click
		return {}
	end
	Prompts.liveCounter=noop
	now+=2
	data.tutorialDone=false
	data.stats={sold=0,baked=0,enchanted=0}
	data.upgrades,data.ovens,data.goods,data.enchanted,data.showcase={},{},{},{},{}
	data.pot={recipeId=Recipes.StarterId,readyAt=now+4}
	local before=calls
	arrive()
	focus("OvenSlot1")
	game:checkBowl(rows[1],true)
	local previous=game.tick
	more()
	assert(manualOven and game.tick~=previous and calls==before)
	focus("KitchenPot")
	game:checkBowl(rows[-3],true)
	local lift=holdDecoration(rows[-3],Enum.UserInputType.Touch)
	now=data.pot.readyAt
	refresh()
	focus("KitchenPot")
	game:checkBowl(rows[-3],false,"Pour into oven 1.")
	lift(Enum.UserInputState.End)
	rows[-3].click()
	assert(calls==before and not next(data.ovens))
	now+=1
	rows[-3].click()
	assert(calls==before+1 and data.ovens["1"].recipeId==Recipes.StarterId)
	-- A full kitchen never gives the mixing row focus or enables a pour.
	data.upgrades.Ovens=1
	data.ovens["2"]=cookie(now+9)
	data.pot={recipeId=id,batches=3,readyAt=now+3}
	arrive()
	focus("OvenSlot2")
	assert(not rows[0].Selectable)
	game:checkBowl(rows[0],true)
	now+=3
	refresh()
	focus("OvenSlot2")
	assert(not rows[0].button.Selectable)
	game:checkBowl(rows[0],false,"3 left in pot. Collect when ready.")
	-- Old single-batch pots can lack a deadline.
	data.ovens={}
	data.pot={recipeId=id}
	arrive()
	focus("KitchenPot")
	game:checkBowl(rows[-3],false,"Pour into oven 1.")
	assert(rows[-3].button.Text=="Bake")
	rows[-3].click()
	assert(calls==before+2 and data.ovens["1"].recipeId==id and not data.pot.recipeId)
end

-- A ready tray changes while a child holds Collect. Cover both orders
-- of Activated and release, including a swap that keeps the same count.
do
	now+=3
	local before=calls
	local function tray(recipe,offset) return {recipeId=recipe,readyAt=now+offset} end
	local function group(n)
		local all=content:FindFirstChild("OvenSlotAll")
		if n<2 then assert(not all) return end
		assert(all==rows[7].button and all.Text==("Collect all (%d)"):format(n))
		assert(all.Size.height==46 and rows[7].actions.Size.height==46)
		local pictures={}
		for slot=1,6 do
			local batch=data.ovens[tostring(slot)]
			if batch and batch.readyAt<=now then
				table.insert(pictures,Recipes.ById[batch.recipeId].icon)
			end
		end
		assert(#pictures==n and rows[7].hint==table.concat(pictures," "))
		assert(rows[7].LayoutOrder==-1)
		return rows[7]
	end
	data.tutorialDone=true
	data.goods,data.enchanted,data.pot={},{},{}
	data.upgrades.Ovens=5
	data.ovens={["1"]=cookie(now),["2"]=tray("StrawberryTart",1),["3"]=cookie(now+2)}
	arrive()
	group(1)
	focus("OvenSlot1")
	assert(rows[1].button.Size.height==46 and rows[1].actions.Size.height==46)
	now+=1
	refresh()
	local pair=group(2)
	GuiService.SelectedObject=pair.button
	local finger=holdDecoration(pair.button,Enum.UserInputType.Touch)
	now+=1
	refresh()
	focus("OvenSlotAll")
	group(3).click()
	finger(Enum.UserInputState.End)
	pair.click()
	group(3).click()
	assert(calls==before and not next(KitchenCard.held))
	now+=1
	local keyUp=holdDecoration(rows[7].button,nil,Enum.KeyCode.ButtonA)
	data.ovens["1"]=nil
	data.ovens["4"]=tray("Baklava",0)
	refresh()
	group(3).click()
	keyUp(Enum.UserInputState.End)
	rows[7].click()
	assert(calls==before and not next(KitchenCard.held))
	now+=1
	local mouse=holdDecoration(rows[7].button,Enum.UserInputType.MouseButton1)
	data.ovens["2"],data.ovens["3"]=nil,nil
	refresh()
	group(1)
	focus("OvenSlot4")
	rows[4].click()
	mouse(Enum.UserInputState.End)
	rows[4].click()
	assert(calls==before and not next(KitchenCard.held))
	now+=1
	holdDecoration(rows[4].button,Enum.UserInputType.Touch)(Enum.UserInputState.End)
	rows[4].click()
	assert(calls==before+1 and not next(data.ovens))
	now+=2
	local baked=data.stats.baked
	for i,recipe in {"CountryBread",id,"StrawberryTart",id,"Baklava","Macarons"} do
		data.ovens[tostring(i)]=tray(recipe,0)
	end
	arrive()
	local six=group(6)
	local finish=holdDecoration(six.button,nil,Enum.KeyCode.ButtonA)
	six.click()
	finish(Enum.UserInputState.End)
	six.click()
	assert(calls==before+2 and not next(data.ovens) and data.stats.baked==baked+6)
	assert(not next(KitchenCard.held))
end

-- An interrupted input never sends End. The old connection must be
-- disconnected and the next press must still work.
do
	now+=2
	local before=calls
	data.ovens={["1"]=cookie(now),["2"]=cookie(now)}
	arrive()
	local _,detached=holdDecoration(rows[7].button,nil,Enum.KeyCode.ButtonA)
	BakeryUI.close()
	assert(not currentPanel and not next(KitchenCard.held) and detached())
	panel.Visible=true -- skip window opening animation
	arrive()
	rows[7].click()
	assert(calls==before)
	now+=1
	local _,lost=holdDecoration(rows[1].button,Enum.UserInputType.MouseButton1)
	KitchenCard.resetHolds()
	assert(lost() and not next(KitchenCard.held))
	rows[1].click()
	assert(calls==before)
	now+=1
	rows[7].click()
	assert(calls==before+1 and not next(data.ovens))
end
