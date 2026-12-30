-- Exercise the book with the real open, close, render and learn callbacks.
local stationNames,stationPart={},nil
local InputHints={kind=function() return "Gamepad" end}
local panel,panelSubtitle,PANELS,SUBTITLES={Visible=true},{},{},{}
local moveMarker,stopStirring=noop,noop
local ContextActionService={UnbindAction=noop}
local gardenFromHud,gardenLead,patternDraft,saleDraft,previewRecipe,ticket,reading,packed,stationAnchor
local Enum={Font={},TextXAlignment={}}
local function ingredientList() return "ingredients" end
local trips=0
local function travelForRecipe(where,name)
	assert(where=="Pot" and data.recipes[name])
	trips+=1
end
local find=ReplicatedStorage.FindFirstChild
ReplicatedStorage.FindFirstChild=function(self,name)
	if name=="IngredientPreviews" then return nil end
	return find(self,name)
end
Widgets.label=function(parent,text)
	parent.picture=text
	return {}
end
local function wire(button,row)
	button.Visible=true
	button.FindFirstAncestorWhichIsA=function() return {Parent=row} end
	return button
end
local make=Widgets.row
function Widgets.row(...)
	local row,sub=make(...)
	row.symbol=select(3,...)
	wire(row.button,row)
	row.IsA=function(_,kind) return kind=="GuiObject" or kind=="Frame" end
	row.IsDescendantOf=function() return true end
	return row,sub
end
function Widgets.rowButton(row,text,enabled,click)
	assert(text=="Look")
	row.look=wire({Parent={Parent=row},Selectable=enabled,Text=text,click=click,
		IsDescendantOf=function() return true end,IsA=function() return true end},row)
	return row.look
end
function content:GetDescendants()
	local result={}
	for _,row in rows do
		if row.button.Text then table.insert(result,row.button) end
		if row.Selectable then table.insert(result,row) end
		if row.look then table.insert(result,row.look) end
	end
	return result
end
closeButton.IsDescendantOf=function() return false end
closeButton.IsA=function() return true end
note=function(index,text)
	if index==2 and rows[0] then rows[0].detail=text end
end
--[[Pictures]]
--[[Book]]
--[[Open]]
renderers.Display=noop
renderers.Wishes=noop
local bread,tart=Recipes.StarterId,"StrawberryTart"
data={recipes={[bread]=true},pot={added={Flour=1},choice=bread},coins=59,upgrades={OvenSpeed=1,Display=1},
	ingredients={Butter=1},stats={sold=3,wishes=1},breadStyle="Sun",tartStyle="Heart"}
state={data=data}
currentPanel=nil
do
	local ready,toast=state,BakeryUI.toast
	state=nil
	local notice
	BakeryUI.toast=function(text) notice=text end
	BakeryUI.open("Recipes")
	assert(not currentPanel and notice:find("loading"))
	state,BakeryUI.toast=ready,toast
end
BakeryUI.open("Recipes")
local function look(index)
	now+=1
	content.CanvasPosition=123
	local row=rows[index*2-1]
	if row.look then row.look.click() else assert(row.button.Text=="Look") row.click() end
	assert(GuiService.SelectedObject==rows[0].button and rows[0].button.Name=="Book_Back")
	assert(bookPage==Recipes.List[index].id and content.CanvasPosition==0)
end
for i,recipe in Recipes.List do
	shown=nil
	look(i)
	assert(shown and shown.name==(if i==1 then "Sun" elseif i==2 then "Heart" else recipe.id))
	local pos=3
	for _,item in Ingredients.List do
		local n=recipe.ingredients[item.id]
		if n then
			assert(rows[pos].Selectable and rows[pos].Name=="Book_Item_"..item.id)
			assert(rows[pos].picture==item.icon and rows[pos].title==n.." × "..item.name)
			pos+=1
		end
	end
	assert(not rows[pos] and (i~=9 or pos==9))
	if i==9 then
		GuiService.SelectedObject=rows[8]
		render()
		assert(GuiService.SelectedObject==rows[8] and rows[8].Name=="Book_Item_Matcha")
	end
	if i==1 then assert(rows[1].button.Text=="To pot")
	elseif i==2 then
		assert(rows[0].detail:find("18s") and rows[0].detail:find("33"))
		assert(rows[0].lesson=="Compact" and rows[1].lesson=="Compact")
		assert(not rows[0].button.NextSelectionDown and rows[1].button.Text:find("Learn 60"))
		rows[0].click() -- a second Look tap lands on Back
		assert(bookPage==tart and calls==0)
		now+=1
		assert(rows[1].hint:find("Need 1 more") and not rows[1].button.Selectable)
		assert(rows[3].hint:find("Ready") and rows[4].hint:find("Ready"))
		assert(rows[5].hint:find("pantry") and rows[6].hint:find("Grow 2"))
	elseif i==3 then assert(rows[1].button.Text=="Sell" and rows[1].hint:find("3/5"))
	else assert(rows[1].button.Text=="Wishes") end
	local stale=rows[1].click
	rows[0].click()
	assert(not bookPage and content.CanvasPosition==123 and GuiService.SelectedObject.Name=="Book_Look_"..recipe.id)
	now+=1
	stale()
	assert(currentPanel=="Recipes" and calls==0 and trips==0 and data.coins==59)
end
loaded=false
shown=nil
look(2)
assert(not shown and rows[0].title=="Strawberry Tart" and rows[6].picture)
now+=1
for _,coins in {60,75,77} do
	data.coins=coins
	render()
	assert(rows[1].button.Selectable and rows[1].hint==(coins-60).." left")
	assert(rows[0].button.NextSelectionDown==rows[1].button and rows[1].button.NextSelectionUp==rows[0].button)
	if coins==60 then assert(rows[0].detail:find("Need 9 more")) end
	if coins==75 then assert(rows[0].detail:find("6 left after mixing")) end
	rows[1].click()
	assert(calls==0 and data.coins==coins)
	now+=1
	GuiService.SelectedObject=rows[1].button
end
-- A changed but still affordable offer must lose focus, even with a delayed server reply.
do
	local function change(apply)
		local _,_,_,before=bookOffer(data,Recipes.ById[tart])
		local stale=rows[1].click
		GuiService.SelectedObject=rows[1].button
		apply()
		local coins=data.coins
		stale()
		assert(calls==0 and not actions.LearnRecipe(nil,data,tart,before.quote))
		render()
		assert(GuiService.SelectedObject==rows[0].button)
		rows[1].click()
		assert(calls==0 and data.coins==coins and not data.recipes[tart])
		now+=1
	end
	change(function() data.coins=78 end)
	change(function() data.coins=77 end)
	change(function() data.ingredients.Sugar=1 end)
	change(function() data.ingredients.Sugar=nil end)
	change(function() data.garden={["1"]={cropId="Strawberries",readyAt=now+25}} end)
	for _,wrong in {false, {}, "bad", "Macarons|60|77|0|3"} do
		assert(not actions.LearnRecipe(nil,data,tart,wrong))
	end
	assert(not actions.LearnRecipe(nil,data,tart) and data.coins==77)
end
GuiService.SelectedObject=rows[1].button
render()
assert(rows[1].button.Selectable and rows[1].hint:find("17 left"))
assert(GuiService.SelectedObject==rows[1].button and now>=nextPurchase)
assert(rows[0].hint:find("Seed 0") and rows[6].hint:find("Pick when ripe"))
data.garden["1"].readyAt=now
render()
assert(rows[6].hint:find("Pick when ripe") and not data.ingredients.Strawberries)
data.garden={}
render()
assert(rows[0].hint:find("Seed 6") and rows[6].hint:find("Grow 2"))
rows[1].click() -- the last crop is gone
assert(calls==0)
local old=rows[1].click
now+=1
render()
old()
assert(calls==0)
GuiService.SelectedObject=rows[1].button
local learn=rows[1].click
do
	local _,_,_,bill=bookOffer(data,Recipes.ById[tart])
	learn()
	learn()
	assert(not actions.LearnRecipe(nil,data,tart,bill.quote))
end
assert(calls==1 and data.coins==17 and data.recipes[tart])
now+=2 -- simulated delay before the page redraws
render()
assert(GuiService.SelectedObject==rows[0].button and rows[1].button.Text=="To pot")
assert(rows[0].lesson=="Compact" and rows[1].lesson=="Compact")
assert(rows[0].icon.Size==36 and rows[1].icon.Size==36 and rows[1].symbol=="🥣")
assert(rows[1].title=="Learned!" and rows[1].hint=="Walk to the pot")
assert(rows[0].button.NextSelectionDown==rows[1].button and rows[1].button.NextSelectionUp==rows[0].button)
assert(rows[0].detail:find("18s") and rows[0].detail:find("33"))
learn()
rows[1].click()
rows[0].click()
assert(trips==0 and calls==1 and bookPage==tart)
now+=1
GuiService.SelectedObject=rows[1].button
render()
assert(GuiService.SelectedObject==rows[1].button)
rows[1].click()
assert(trips==1 and data.ingredients.Butter==1 and data.pot.added.Flour==1 and data.pot.choice==bread)
BakeryUI.open("Wishes")
assert(not bookPage and not bookAction)
BakeryUI.open("Recipes")
look(3)
now+=1
rows[1].click()
assert(currentPanel=="Display" and not bookPage and calls==1)
BakeryUI.open("Recipes")
look(9)
now+=1
rows[1].click()
assert(currentPanel=="Wishes" and not bookPage and calls==1)
BakeryUI.open("Recipes")
look(1)
BakeryUI.close()
assert(not currentPanel and not bookPage and not bookAction)

-- Keep the same reminder when the panel closes for a walk, including a
-- visit to the oven. Explicitly closing it or reading a different menu cancels it.
local pinned={recipeId=tart,wishKey=17}
ticket=pinned
renderers.Pot,renderers.Oven,renderers.Garden,renderers.Pantry=noop,noop,noop,noop
data.ovens={}
for _,id in {"Pot","Oven","Garden","Pantry","Pot"} do
	panel.Visible=true
	BakeryUI.open(id)
	assert(currentPanel==id and ticket==pinned)
	BakeryUI.close(true)
	assert(not currentPanel and ticket==pinned)
end
panel.Visible=true
BakeryUI.open("Pot")
BakeryUI.close()
assert(not ticket)
ticket=pinned
panel.Visible=true
BakeryUI.open("Wishes")
assert(not ticket)

-- A mixed recipe can use an existing plant even before it is harvested.
do
	local sample={recipes={},stats={wishes=Recipes.ById.Macarons.wishesNeeded},coins=2536,upgrades={},ingredients={},pot={},garden={}}
	local function check(seed,remaining)
		local action,_,hint=bookOffer(sample,Recipes.ById.Macarons)
		assert(action=="Learn" and hint:find("Seed "..seed.." + pantry 14",1,true))
		assert(hint:find(remaining.." left after mixing",1,true))
	end
	check(22,0)
	sample.garden["1"]={cropId="Pistachios",readyAt=now+20}
	check(6,16)
	assert(sample.coins==2536 and not next(sample.ingredients))
	sample.ingredients={Pistachios=1,Strawberries=1}
	check(0,22)
end
