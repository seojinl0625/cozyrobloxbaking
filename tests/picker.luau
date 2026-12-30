-- Drive the real picker callbacks, plated models, controller restore,
-- basket and server-side recipe switch using simulated UI objects.
local title,icon,hint,controls,buttons,card
buttons={}
content.IsA=function() return true end
closeButton.IsA=function() return true end
closeButton.IsDescendantOf=function() return false end
local views={}
local plate,details,guestLine,notice
local quick,stripView={},nil
local guest
local Prompts={liveCounter=function() return nil end,potOrder=function(d)
	if d.tutorialDone and not d.pot.recipeId then return guest end
end}
local Enum={ScrollingDirection={},AutomaticSize={},FillDirection={},SortOrder={},TextXAlignment={},Font={}}
local UDim={new=function(_,offset) return {Offset=offset} end}
local function viewCount()
	local count=0
	for _,view in views do if view.Parent and view.Parent==(if card then plate else rows[1]) then count+=1 end end
	return count
end
Instance.new=function(class)
	local obj={Destroy=function(self) self.Parent=nil end}
	if class=="Frame" then
		obj.AbsoluteSize={X=186}
		obj.IsA=function() return true end
		function obj:GetPropertyChangedSignal(prop)
			assert(prop=="AbsoluteSize")
			return {Connect=function(_,fn) self.fit=fn end}
		end
		function obj:FindFirstChild(name)
			if name=="Icon" then return icon end
			if name=="FreshTray" then
				for _,view in views do if view.Parent==self then return view end end
			end
		end
	end
	if class=="ViewportFrame" then table.insert(views,obj) end
	if class=="ScrollingFrame" then stripView=obj end
	if class=="TextButton" then
		obj.Activated={Connect=function(_,fn) obj.click=fn end}
	end
	return obj
end
UDim2.new=function(x,dx,y,dy) if not x then return {} end return {width=x*174+dx,height=y*48+dy,x=x,dx=dx,dy=dy} end
UDim2.fromScale=function(x,y) return UDim2.new(x,0,y,0) end
UDim2.fromOffset=function(x,y) return UDim2.new(0,x,0,y) end
Widgets.padding=function(_,px) assert(px==6) end
Widgets.wrapLabel=function(parent,text,size,props)
	local obj={Text=text,Parent=parent,LayoutOrder=props.LayoutOrder,TextSize=size}
	if props.Name=="Title" then title,details=obj,parent end
	if props.Name=="PictureGuest" then guestLine,card=obj,parent end
	if props.Name=="ShelfNotice" then notice=obj end
	if props.Name=="Subtitle" then hint=obj end
	return obj
end
Widgets.button=function(parent,text,enabled,click)
	local b={Parent=parent,Selectable=enabled,Text=text,click=click,
		IsDescendantOf=function() return true end,IsA=function() return true end}
	controls=parent
	table.insert(buttons,b)
	return b
end
Widgets.stroke=noop
Widgets.label=function(parent,text,_,props)
	if props.Name=="Icon" then
		plate=parent
		icon={Size=props.Size,IsA=function() return true end}
		return icon
	end
	if parent.Name and parent.Name:sub(1,7)=="Recipe_" then
		quick[parent.Name:sub(8)]=parent
		if props.Name=="GuestStar" then parent.star=text end
	end
	return {}
end
local clearRows=clearContent
clearContent=function()
	if card then card.Parent=nil elseif controls then controls.Parent=nil end
	notice=nil
	if stripView then stripView.Parent=nil end
	quick={}
	watchKey=nil
	clearRows()
	buttons={}
	card=nil
end
local function button(name)
	for _,b in buttons do if b.Name==name then return b end end
end
local function click(name)
	local b=button("Picture"..name)
	assert(b and b.Selectable and b.Size.height==48 and b.Size.width>=44)
	b.click()
end
local findRow=content.FindFirstChild
content.FindFirstChild=function(self,name,recursive)
	local b=button(name)
	if b then return if recursive or b.Parent==content then b else nil end
	if rows[0] and rows[0].Name==name then return rows[0] end
	return findRow(self,name)
end
local function stirringRow(order)
	local row=Widgets.row(content,order,"","Stir","", "Stir!",true,noop)
	row.button.Name="KitchenPot"
end
local rowWidget=Widgets.row
Widgets.row=function(...)
	local row,sub=rowWidget(...)
	row.IsDescendantOf=function() return row.Parent==content end
	row.IsA=function(_,kind) return kind=="Frame" or kind=="GuiObject" end
	return row,sub
end
local rowAction=Widgets.rowButton
Widgets.rowButton=function(row,text,enabled,callback)
	local b=rowAction(row,text,enabled,callback)
	b.Text,b.Selectable,b.click=text,enabled,callback
	return b
end
--[[Basket]]
--[[Picker]]
-- Exercise the real Pot renderer down through the quick picks.
local function recipeTicket() return ticket and ticket.recipeId end
local kitchenNext=noop
local function cartDirections(order) return order end
local function clearBowlRow(order) return order end
--[[PotStart]]
end

local stationNames,stationPart={},nil
local panel,panelSubtitle,PANELS,SUBTITLES={Visible=true},{},{},{}
local moveMarker=noop
InputHints.kind=function() return "Gamepad" end
--[[OpenPot]]
local bread,tart="CountryBread","StrawberryTart"
data={coins=20,tutorialDone=true,stats={baked=0,wishes=0,sold=0},tartStyle="Flower",breadStyle="Wheat",
	recipes={[bread]=true},pot={},goods={},enchanted={},ingredients={},ovens={},showcase={},upgrades={}}
state=nil
snapshot()
assert(title.Text:find("1/1") and hint.Text:find("Mix for 7") and shown.name=="Wheat")
assert(not button("PictureNext") and not button("PictureBack") and button("PicturePick").Size.width==174)
assert(viewCount()==1 and not icon.Visible)
local stalePick=button("PicturePick")
data.recipes[tart]=true
data.recipes[id]=true
snapshot()
stalePick.click()
assert(calls==0)
click("Back")
assert(title.Text:find("3/3") and shown.name==id and viewCount()==1)
click("Next")
click("Next")
assert(shown.name=="Flower" and hint.Text:find("Strawberries") and viewCount()==1)
GuiService.SelectedObject=button("PictureNext")
data.coins=0
snapshot()
assert(GuiService.SelectedObject==button("PictureNext") and shown.name=="Flower")
click("Next")
assert(hint.Text:find("Need 9 more"))
click("Next")
assert(hint.Text:find("Free mix from Pip"))
data.ingredients={Flour=2,Milk=1}
snapshot()
assert(hint.Text=="Ready to mix!" and calls==0 and data.pot.choice==nil)
GuiService.SelectedObject=button("PicturePick")
click("Pick")
click("Pick")
assert(calls==1 and data.pot.choice==bread and data.ingredients.Flour==2 and data.coins==0)
snapshot()
assert(GuiService.SelectedObject==rows[0].button and not button("PicturePick").Selectable)
rows[0].click()
assert(calls==1 and not data.pot.recipeId) -- immediate Mix blocked

-- Reading a page keeps the ticket and bowl. Explicit Switch returns extras.
data.ingredients={}
data.coins=30
data.pot.added={Flour=2,Milk=1}
data.wishes={{recipeId=bread},{recipeId=tart}}
ticket={recipeId=tart,wishKey=80}
previewRecipe=nil
snapshot()
assert(shown.name=="Flower" and button("PicturePick").Text=="Switch" and notice.Text:find("shelf"))
click("Back")
click("Next")
assert(ticket.wishKey==80 and data.pot.added.Milk==1 and not next(data.ingredients))
now+=1
click("Pick")
assert(ticket.wishKey==80 and data.pot.choice==tart and data.coins==30)
assert(data.pot.added.Flour==1 and data.ingredients.Milk==1 and data.ingredients.Flour==1)
snapshot()
assert(shown.name=="Flower" and content.CanvasPosition==Vector2.zero)
click("Next")
assert(hint.Text:find("Mix for 7"))
now+=1
click("Pick")
assert(not ticket and data.pot.choice==id and calls==3)
snapshot()
loaded=false
click("Back")
assert(icon.Visible and icon.Text==Recipes.ById[tart].icon and viewCount()==0)
loaded=true
click("Next")
assert(viewCount()==1 and not icon.Visible)
local staleNext=button("PictureNext")
data.pot={recipeId=id,readyAt=now+3}
snapshot()
now+=1
staleNext.click()
pickAtPot(state.data,bread)
assert(not card and not previewRecipe and calls==3)
data.pot={last=id}
for _,recipe in Recipes.List do data.recipes[recipe.id]=true end
snapshot()
assert(shown.name==id)
local seen={}
for i=1,9 do
	assert(viewCount()==1 and not seen[previewRecipe])
	seen[previewRecipe]=true
	click("Next")
end
assert(previewRecipe==id and calls==3)
pickAtPot(state.data,bread)
assert(calls==4 and data.pot.choice==bread)

-- A counter request is a picture hint, never an instruction to spend or
-- change a bowl. Even the last recipe in the list can lead the strip.
do
	local start=calls
	now+=1
	ticket,previewRecipe=nil,nil
	data.pot={last=bread}
	data.ingredients={}
	data.wishes={}
	state=nil
	local recipe=Recipes.List[#Recipes.List]
	guest={name="Pip",id=recipe.id,icon=recipe.icon}
	snapshot()
	assert(previewRecipe==recipe.id and title.Text:find("★ "..recipe.icon,1,true) and guestLine.Visible and guestLine.Text=="For Pip")
	assert(quick[recipe.id].LayoutOrder==0 and quick[recipe.id].star=="★" and not quick[bread].star)
	-- Simulate Quick picks being returned before the nested controls. A
	-- ready oven or ticket should still take precedence over both.
	local descendants=content.GetDescendants
	local priority=nil
	function content:GetDescendants()
		local function candidate(b,order)
			b.Visible=true
			b.IsA=function() return true end
			b.FindFirstAncestorWhichIsA=function()
				return {Parent={LayoutOrder=order,IsA=function() return true end}}
			end
			return b
		end
		local options={candidate(quick[bread],0),candidate(button("PicturePick"),details.LayoutOrder or 0)}
		if priority then table.insert(options,candidate(priority,-1)) end
		return options
	end
	GuiService.SelectedObject=nil
	BakeryUI.open("Pot")
	assert(GuiService.SelectedObject==button("PicturePick") and previewRecipe==recipe.id)
	priority={Name="KitchenOven",Selectable=true}
	BakeryUI.open("Pot")
	assert(GuiService.SelectedObject==priority)
	GuiService.SelectedObject=nil
	content.GetDescendants=descendants
	assert(not ticket and calls==start and not data.pot.choice and viewCount()==1)
	click("Next")
	assert(previewRecipe==bread and not title.Text:find("★") and not guestLine.Visible and guestLine.Text=="")
	GuiService.SelectedObject=button("PictureNext")
	snapshot()
	assert(GuiService.SelectedObject==button("PictureNext") and previewRecipe==bread and calls==start)
	click("Back")
	local oldQuick,oldPick=quick[recipe.id],button("PicturePick")
	assert(watchKey()=="waiting")
	guest=nil
	assert(watchKey()=="left")
	oldQuick.click()
	oldPick.click()
	assert(calls==start and not data.pot.choice)
	render()
	assert(not watchKey and previewRecipe==recipe.id and not title.Text:find("★"))
	assert(quick[recipe.id].LayoutOrder==0 and not quick[recipe.id].star)
	oldQuick.click()
	oldPick.click()
	assert(calls==start)

	-- Partial bowls and requested letters take priority over the guest.
	guest={name="The Fairy Godmother",id=tart,icon="🥧"}
	data.pot={choice=bread,added={Milk=1}}
	previewRecipe=nil
	snapshot()
	assert(previewRecipe==bread and not button("PicturePick").Selectable and quick[tart].star)
	assert(not rows[0].title:find("★"))
	click("Next")
	assert(previewRecipe==tart and button("PicturePick").Text=="Switch")
	assert(hint.Text:find("Strawberries") and notice.Text:find("shelf") and guestLine.Text:find(guest.name))
	assert(data.pot.added.Milk==1 and not next(data.ingredients) and calls==start)
	data.pot={last=bread}
	data.wishes={{recipeId=id}}
	ticket={recipeId=id,wishKey=70}
	previewRecipe=nil
	snapshot()
	assert(ticket.wishKey==70 and previewRecipe==id and not quick[tart].star and quick[id].LayoutOrder==0)
	assert(not watchKey and not title.Text:find("★") and calls==start)
	ticket,previewRecipe=nil,nil
	data.wishes={}
	loaded=false
	snapshot()
	assert(icon.Visible and icon.Text==guest.icon and title.Text:find("★") and viewCount()==0)
	loaded=true
	local balance=data.coins
	now+=1 -- let the prior bowl-clear tap guard expire
	quick[tart].click()
	quick[tart].click()
	assert(calls==start+1 and data.pot.choice==tart and not ticket and data.coins==balance)
	assert(not data.pot.recipeId and not next(data.ingredients))
	guest=nil
end

-- Use the existing window and sidebar dimensions to rotate a live plate.
-- These are geometry and hierarchy checks, not engine font measurements.
do
	local start=calls
	local recipe=Recipes.ById.MatchaShortcake
	guest={name="The Fairy Godmother",id=recipe.id,icon=recipe.icon}
	data.pot={choice=bread,added={Milk=1}}
	previewRecipe=nil
	snapshot()
	click("Back")
	assert(title.Text:find(recipe.name) and guestLine.Text=="For "..guest.name)
	assert(hint.Text:find("Strawberries") and hint.Text:find("Matcha"))
	assert(guestLine.Parent==card and hint.Parent==card and hint.LayoutOrder>guestLine.LayoutOrder)
	assert(notice.Parent==details and notice.LayoutOrder<controls.LayoutOrder)
	assert(title.TextSize==16 and hint.TextSize==14 and guestLine.TextSize==16)
	local function rotate(screen,stack)
		local panel=math.min(720,math.floor(screen*0.96))
		local width=panel-(if panel<600 then 76 else 188)-16-8
		card.AbsoluteSize.X=width
		card.fit()
		assert(plate.Size.width==84 and plate.Size.height==84 and icon.Size==plate.Size)
		assert(details.Parent==plate.Parent and controls.Parent==details)
		assert(details.Position.dy==(if stack then 88 else 0))
		assert(details.Position.dx==(if stack then 0 else 92))
		assert(plate.Position.x==(if stack then 0.5 else 0))
		local available=width-12+details.Size.dx
		assert(controls.Size.x==1 and controls.Size.dx==0 and controls.Size.height==48)
		for _,b in buttons do
			assert(b.Size.x*available+b.Size.dx>=44 and b.Size.height==48)
		end
	end
	local modelBefore=shown
	GuiService.SelectedObject=button("PictureBack")
	for _,width in {280,320,374,375,414,568,800,320} do
		rotate(width,width<375)
		assert(viewCount()==1 and shown==modelBefore and not icon.Visible)
		assert(GuiService.SelectedObject==button("PictureBack") and guestLine.Visible)
	end
	loaded=false
	click("Next")
	assert(not guestLine.Visible and not guestLine.Text:find(guest.name))
	click("Back")
	rotate(568,false)
	rotate(320,true)
	assert(viewCount()==0 and icon.Visible and icon.Text==recipe.icon)
	assert(data.pot.added.Milk==1 and data.pot.choice==bread and calls==start)
	loaded=true
	guest=nil
end

-- Walk through a delayed guest Pick with real basket and payment actions.
do
	local start=calls
	local oldRequest=request
	request=function(action,recipe,quote)
		calls+=1
		assert(actions[action](nil,data,recipe,quote))
	end
	local function costCard(price)
		local row=rows[0]
		assert(row.Name=="PictureCost" and row.Selectable and GuiService.SelectedObject==row)
		assert(not row.Activated)
		if price then
			assert(row.hint:find("One mix costs "..price.." ") and row.button.Text:find("Buy & mix "..price.." "))
			assert(row.NextSelectionDown==row.button and row.NextSelectionRight==row.button)
			assert(row.button.Name:find("^PicturePay_") and row.button.Size.height==48)
		else
			assert(not row.NextSelectionDown and not row.NextSelectionRight)
		end
		return row.button
	end
	guest={name="Granny Wren",id=id,icon=Recipes.ById[id].icon}
	GuiService.SelectedObject=nil
	data.pot={}
	data.ingredients={}
	data.coins=20
	now+=2
	snapshot()
	now+=1 -- the previous bowl has cleared
	GuiService.SelectedObject=button("PicturePick")
	click("Pick")
	now+=2 -- original guard expired before the selection response arrived
	snapshot()
	local pay=costCard(9)
	assert(rows[0].title:find("★") and rows[0].title:find(guest.name))
	pay.click()
	assert(calls==start+1 and data.coins==20 and not data.pot.recipeId)
	now+=1
	snapshot()
	local same=costCard(9)
	assert(nextPurchase<now)
	pay.click()
	assert(calls==start+1)
	GuiService.SelectedObject=same
	snapshot()
	assert(GuiService.SelectedObject==rows[0].button and nextPurchase<now)
	-- Pantry changes alter both price and selection. A tap on the
	-- old purchase or immediately on the replacement must do nothing.
	data.ingredients.Flour=1
	snapshot()
	local changed=costCard(7)
	same.click()
	changed.click()
	assert(data.coins==20 and calls==start+1)
	now+=1
	GuiService.SelectedObject=changed
	guest=nil
	changed.click()
	assert(watchKey()=="left" and calls==start+1)
	render()
	local plain=costCard(7)
	assert(not rows[0].title:find("★") and data.pot.choice==id)
	plain.click()
	assert(calls==start+1)
	now+=1
	GuiService.SelectedObject=plain
	data.coins=6
	snapshot()
	costCard(nil)
	assert(rows[0].hint:find("Need 1 more") and rows[0].hint:find("One mix costs 7"))
	plain.click()
	assert(data.coins==6 and calls==start+1)
	data.coins=7
	snapshot()
	local exact=costCard(7)
	exact.click()
	assert(not data.pot.recipeId)
	now+=1
	GuiService.SelectedObject=exact
	exact.click()
	exact.click()
	snapshot()
	assert(calls==start+2 and data.coins==0 and data.pot.recipeId==id and data.pot.batches==1)
	assert(GuiService.SelectedObject.Name=="KitchenPot")

	-- A choice from the strip also stops on the price. A full shelf
	-- can turn the same recipe free, or become a paid offer again.
	now+=1
	data.coins=20
	data.pot={}
	data.ingredients={}
	GuiService.SelectedObject=nil
	snapshot()
	local shortcut=quick[bread]
	shortcut.IsDescendantOf=function() return true end
	shortcut.IsA=function() return true end
	shortcut.Parent.IsA=function() return true end
	GuiService.SelectedObject=shortcut
	shortcut.click()
	now+=1
	snapshot()
	costCard(7)
	BakeryUI.open("Pot")
	costCard(7)
	data.ingredients={Flour=2,Milk=1}
	snapshot()
	assert(rows[0].button.Name=="KitchenMix" and not guideQuote)
	GuiService.SelectedObject=rows[0].button
	data.ingredients={}
	now+=2
	snapshot()
	costCard(7)
	assert(nextPurchase>now)
	assert(GuiService.SelectedObject~=rows[0].button)
	assert(calls==start+3 and data.coins==20)
	request=oldRequest
end

-- Capture the real strip, including its fallback artwork and layout.
do
	local create=Instance.new
	Instance.new=function(kind)
		local child=create(kind)
		child.kind=kind
		table.insert(Instance.drawn,child)
		return child
	end
	function Instance.checkSupplies()
		local strip
		local flour,milk,wheat,bowl=0,0,0,0
		for _,part in Instance.drawn do
			if part.Name=="LoafSupplies" then
				assert(not strip and part.Parent==rows[1].text and part.LayoutOrder==3)
				strip=part
				assert(not strip.Active and not strip.Selectable)
				assert(strip.Size.width<=math.floor(320*0.96)-76-16-8-16-50-6 and strip.Size.height<=30)
			end
		end
		assert(strip and viewCount()==1 and #buttons==2)
		for _,part in Instance.drawn do
			if part.Parent~=strip then continue end
			assert((part.kind=="Frame" or part.kind=="TextLabel") and not part.Selectable and not part.Active)
			assert(part.Position.dx>=0 and part.Position.dx+part.Size.width<=strip.Size.width)
			assert(part.Position.dy>=0 and part.Position.dy+part.Size.height<=strip.Size.height)
			if part.Name=="Flour" then flour+=1 end
			if part.Name=="Milk" then milk+=1 end
			if part.Name=="Bowl" then bowl+=1 end
			if part.Text==Ingredients.ById.Flour.icon then wheat+=1 end
		end
		assert(flour==2 and wheat==flour and milk==1 and bowl==1)
		-- At minimum window height the 60px row and 48px action exactly
		-- fit the panel once its header, list gap and padding are removed.
		local row=rows[1]
		local padding
		for _,part in Instance.drawn do if part.kind=="UIPadding" then padding=part end end
		for _,width in {336,540,335,199,410,200} do
			row.AbsoluteSize.X=width
			row.resize()
			if width>=336 then
				assert(strip.Parent==row and padding.Parent==row.text)
				assert(padding.PaddingRight.Offset>=strip.Size.width+8)
				assert(width-16-50-padding.PaddingRight.Offset>=140)
				assert(strip.Position.dy+strip.Size.height<=44)
				assert(44+16+8+buttons[1].Size.height+16<=200-68)
			else
				assert(strip.Parent==row.text and not padding.Parent)
			end
		end
	end
	Instance.drawn={}
end
-- Beginner plate, tap guards and the server-confirmed walk to the oven.
data={coins=30,tutorialDone=false,stats={baked=0,wishes=0,sold=0},recipes={[bread]=true},
	ingredients={Flour=4,Milk=2},pot={},goods={},enchanted={},showcase={},ovens={},upgrades={}}
state=nil
ticket=nil
now+=1
GuiService.SelectedObject=nil
local closed=0
BakeryUI.close=function(walking)
	assert(walking)
	closed+=1
	currentPanel=nil
end
request=function(action,recipe,quote)
	calls+=1
	assert(actions[action](nil,data,recipe,quote))
end
local before=calls
snapshot()
local pick=button("PicturePick")
Instance.checkSupplies()
assert(pick.Text=="Pick bread" and rows[1].hint=="Your first loaf" and viewCount()==1)
assert(pick.Size.width==166 and pick.Size.height==48 and #buttons==2)
assert(button("ManualPot").Text=="All controls")
GuiService.SelectedObject=pick
pick.click()
pick.click()
assert(calls==before+1 and not data.pot.recipeId and data.coins==30)
content.CanvasPosition=500
now+=2 -- the original tap guard expires before the Pick bread snapshot
assert(now>nextPurchase)
Instance.drawn={}
snapshot()
Instance.checkSupplies()
local mix=button("KitchenMix")
assert(mix.Text=="Mix 1" and mix.Size.width==pick.Size.width and mix.Size.height==48)
assert(rows[1].hint=="2 flour + 1 milk" and not button("PicturePick") and #buttons==2)
assert(content.CanvasPosition==Vector2.zero and GuiService.SelectedObject==mix)
mix.click()
assert(calls==before+1 and not data.pot.recipeId and data.ingredients.Flour==4 and data.ingredients.Milk==2)
now+=1
pick.click()
currentPanel="Oven"
mix.click()
currentPanel="Pot"
assert(calls==before+1 and not data.pot.recipeId)
-- A delayed or rejected request cannot dismiss the pot. A redraw retires old controls.
local realRequest=request
request=function() calls+=1 end
mix.click()
mix.click()
assert(calls==before+2 and not data.pot.recipeId and closed==0)
snapshot()
assert(not data.pot.recipeId and currentPanel=="Pot" and closed==0)
now+=1
request=realRequest
mix.click()
assert(calls==before+2)
button("KitchenMix").click()
button("KitchenMix").click()
assert(calls==before+3 and data.pot.recipeId==bread and data.coins==30 and closed==0)
assert(data.ingredients.Flour==2 and data.ingredients.Milk==1)
snapshot()
snapshot()
assert(closed==1 and currentPanel==nil and not next(data.ovens))
-- Saved partial bowls, extra recipes, missing supplies, tickets and skips retain the full pot.
data.pot={choice=bread,added={Milk=1}}
assert(not firstLoafBasket(data))
do
	local old=state
	state={data=data}
	assert(not firstMixCard())
	state=old
end
data.pot={}
data.recipes[tart]=true
assert(not firstLoafBasket(data))
data.recipes[tart]=nil
data.ingredients={}
assert(not firstLoafBasket(data))
data.coins=0
assert(not firstLoafBasket(data))
data.ingredients={Flour=2,Milk=1}
ticket={recipeId=bread}
assert(not firstLoafBasket(data))
ticket=nil
data.tutorialDone=true
assert(not firstLoafBasket(data))
data.tutorialDone=false
currentPanel="Pot"
now+=1
snapshot()
local expanded=false
BakeryUI.open=function(name) expanded=name=="Pot" end
button("ManualPot").click()
assert(expanded and not firstLoafBasket(data) and calls==before+3)
