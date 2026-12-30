-- Reach the oven before the spoon stops. Use real actions with delayed snapshots.
local buttons,deadline,expanded={},nil,0
local oldClear=clearContent
clearContent=function()
	oldClear()
	buttons={}
end
flipsAt=function(at) deadline=at end
expandRow=function() expanded+=1 end
UDim2.new=function(_,_,_,height) return {height=height} end
UDim2.fromOffset=function(width,height) return {width=width,height=height} end
function Widgets.button(parent,text,enabled,click)
	local button={Parent=parent,Selectable=enabled,Text=text,click=click,
		IsA=function() return true end,IsDescendantOf=function() return true end}
	button.InputBegan={Connect=function(self,fn) self.fire=fn end}
	table.insert(buttons,button)
	return button
end
function content:GetDescendants()
	local out=table.clone(buttons)
	for _,row in rows do
		if row.Selectable then
			row.IsDescendantOf=function() return true end
			row.IsA=function(_,class) return class=="GuiObject" or class=="Frame" end
			table.insert(out,row)
		end
		table.insert(out,row.button)
	end
	return out
end
BakeryUI.close=function(walking)
	assert(walking)
	currentPanel=nil
	guideQuote=nil
	GuiService.SelectedObject=nil
end
local bread=Recipes.StarterId
local send=request
request=function(action,slot,seen)
	if action=="StartBake" or action=="Collect" then
		assert(slot==1 and seen["1"].recipeId==bread)
	end
	send(action,slot,seen)
end
local function beginner()
	now+=2
	manualOven=false
	GuiService.SelectedObject=nil
	currentPanel="Oven"
	state=nil
	data={tutorialDone=false,stats={sold=0,baked=0,wishes=0,enchanted=0},coins=80,
		pot={recipeId=bread,batches=1,readyAt=now+Constants.MixSeconds},
		recipes={[bread]=true},goods={},enchanted={},showcase={},ovens={},upgrades={},wishes={}}
	snapshot()
end
for _,magic in {false,true} do
	rng.NextNumber=function() return if magic then 0 else 1 end
	beginner()
	assert(#buttons==1 and buttons[1].Text=="All controls" and deadline==data.pot.readyAt)
	assert(rows[1].Selectable and rows[1].Name=="OvenSlot1")
	game:checkBowl(rows[1],true)
	assert(not shown)
	GuiService.SelectedObject=rows[1]
	local lastTick=game.tick
	snapshot()
	assert(GuiService.SelectedObject==rows[1] and lastTick~=game.tick and not shown)
	game:checkBowl(rows[1],true)
	local releaseWait=holdDecoration(rows[1],if magic then Enum.UserInputType.Touch else nil,if magic then nil else Enum.KeyCode.ButtonA)
	local stale=buttons[1].click
	now=deadline
	render()
	stale()
	assert(not manualOven and GuiService.SelectedObject==buttons[1])
	assert(buttons[1].Text=="Bake" and buttons[1].Size.height==48)
	game:checkBowl(rows[1],false)
	assert(not shown)
	local bake=buttons[1].click
	local before=calls
	assert(rows[1].lesson=="Oven" and buttons[1].Parent==rows[1].actions and buttons[1].Size.width==104)
	bake() -- Activated can arrive before release on the previous control.
	assert(calls==before and not next(data.ovens))
	releaseWait(Enum.UserInputState.End)
	bake()
	assert(calls==before and not next(data.ovens) and data.pot.recipeId==bread)
	now+=1
	snapshot()
	bake()
	assert(calls==before)
	buttons[1].click()
	buttons[1].click()
	assert(calls==before+1 and data.ovens["1"] and not data.pot.recipeId)
	snapshot()
	assert(deadline==data.ovens["1"].readyAt and GuiService.SelectedObject==rows[1].button)
	assert(rows[1].lesson=="Oven" and rows[1].icon.Size==80)
	assert(rows[1].button.Text=="Brush 0/3")
	local release
	if magic then
		now=deadline-0.1
		rows[1].click()
		assert(rows[1].button.Text=="Brush 1/3")
	else
		release=holdDecoration(rows[1].button,nil,Enum.KeyCode.ButtonA)
	end
	now=deadline
	render()
	assert(not game.tick and shown and shown.Parent.Name=="FreshTray")
	assert(GuiService.SelectedObject==buttons[1] and buttons[1].Text=="Collect" and buttons[1].Size.height==48)
	assert(rows[1].lesson=="Oven" and buttons[1].Parent==rows[1].actions)
	if release then
		assert(nextPurchase<=now)
		buttons[1].click()
		assert(calls==before+1 and data.ovens["1"])
		release(Enum.UserInputState.End)
	end
	buttons[1].click()
	assert(calls==before+1)
	local collect=buttons[1].click
	now+=1
	snapshot() -- unchanged response
	collect()
	assert(calls==before+1 and currentPanel=="Oven")
	buttons[1].click()
	buttons[1].click()
	assert(calls==before+2 and currentPanel=="Oven" and data.stats.baked==1)
	assert((if magic then data.enchanted else data.goods)[bread]==1)
	snapshot()
	assert(not currentPanel and data.coins==80 and expanded==0)
	-- Using Sell manually must also reveal the last tutorial card.
	currentPanel="Display"
	renderers.Display=noop
	snapshot()
	assert(currentPanel=="Display")
	data.goods,data.enchanted={},{}
	data.showcase["1:1"]={recipeId=bread,enchanted=magic}
	snapshot()
	assert(not currentPanel)
end
-- Hold a decorating picture over the deadline. Disconnect all input
-- listeners even if the app loses focus before the finger comes up.
do
	beginner()
	now=deadline
	render()
	buttons[1].click()
	snapshot()
	local before=calls
	local picture=Instance.pictures[1]
	local finger=content:press(picture)
	assert(next(content.scrollers) and next(KitchenCard.held))
	KitchenCard.resetHolds()
	assert(not next(content.scrollers) and not next(KitchenCard.held))
	picture.Activated.fire(finger)
	assert(rows[1].button.Text=="Brush 0/3")
	local release,detached=holdDecoration(picture,Enum.UserInputType.MouseButton1)
	now=deadline
	render()
	buttons[1].click()
	assert(calls==before and data.ovens["1"])
	KitchenCard.resetHolds()
	assert(detached() and not next(KitchenCard.held))
	buttons[1].click()
	assert(calls==before)
end
beginner()
-- Older saves can omit a mixing deadline. Match the server's immediate readiness.
for _,time in {0,-1} do
	data.pot.readyAt=time
	snapshot()
	game:checkBowl(rows[1],false)
end
data.pot.readyAt=nil
snapshot()
game:checkBowl(rows[1],false)
assert(buttons[1].Text=="Bake")
buttons[1].click()
assert(data.ovens["1"] and not data.pot.recipeId)
beginner()
ticket={recipeId=bread,wishKey=70}
assert(not firstOvenLesson(data))
ticket=nil
data.pot.batches=2
assert(not firstOvenLesson(data))
data.pot.batches=1
data.upgrades.Ovens=1
assert(not firstOvenLesson(data))
data.upgrades.Ovens=nil
data.pot.recipeId="Melonpan"
assert(not firstOvenLesson(data))
beginner()
buttons[1].click()
assert(manualOven and opened=="Oven")
snapshot()
assert(expanded==1 and #buttons==0 and rows[-3].Name=="KitchenPot")
game:checkBowl(rows[-3],true)
