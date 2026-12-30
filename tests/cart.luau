-- Operate the real prompt, client receiver, shop and server purchase in sequence.
local panelTitle,waypoint={},nil
local function point(x)
	return setmetatable({x=x},{__sub=function(a,b) return {Magnitude=math.abs(a.x-b.x)} end})
end
local root={Position=point(0),IsA=function(_,n) return n=="BasePart" end}
local character={FindFirstChild=function(_,name) assert(name=="HumanoidRootPart") return root end}
local me={Character=character,UserId=41}
local Players={LocalPlayer=me}
local PANELS={{id="Pantry",station=true,title="Cart",icon=""}}
local puffs,items={},{}
function CollectionService:GetTagged(tag)
	assert(tag=="BakeryCartItem")
	return items
end
for i,item in Ingredients.Pantry do
	local slot={Position=point(i-1),CartIndex=i,IngredientId=item.id,BakeryStation="CartItem",live=true}
	slot.AddTag=function(self,tag) self.tag=tag end
	slot.IsA=root.IsA
	slot.IsDescendantOf=function(self,parent) return parent==Workspace and self.live end
	slot.GetAttribute=function(self,name) return self[name] end
	slot.FindFirstChild=function(_,name)
		assert(name=="Sparkle")
		return {IsA=function(_,kind) return kind=="ParticleEmitter" end,
			Emit=function(_,count) assert(count==16) table.insert(puffs,item.id) end}
	end
	items[i]=slot
end
local receipts={}
Widgets.register=function(row,paid) assert(not paid) row.register=true end
local requestRemote={}
function requestRemote:InvokeServer(action,id,amount)
	assert(action=="BuyIngredient" and type(amount)=="table" and type(amount.shelf)=="number")
	calls+=1
	return actions[action](me,data,id,amount)
end
local task={spawn=function(fn) fn() end}
BakeryUI.receipt=function(msg) table.insert(receipts,msg) end
BakeryUI.toast=function(msg) error(msg) end
--[[Request]]
--[[Directions]]
--[[Cart]]
--[[Window]]
local openPanel={OnClientEvent={Connect=function(self,fn) self.fire=fn end}}
function openPanel:FireClient(player,...)
	assert(player==me)
	self.OnClientEvent.fire(...)
end
--[[Client]]
--[[Hook]]
local trigger
hookPrompt({IsA=function() return true end,Parent=items[5],
	Triggered={Connect=function(_,fn) trigger=fn end}})
local function reset()
	data={stats={wishes=1},coins=12,upgrades={},garden={},ingredients={},recipes={CountryBread=true,StrawberryTart=true},
		ovens={},goods={},enchanted={},showcase={},pot={choice="CountryBread",added={Flour=1}}}
	state={data=data}
	currentPanel=nil
	panel.Visible=true
	ticket={recipeId="CountryBread",wishKey=11}
	GuiService.SelectedObject=nil
	now+=1
end
local function rowFor(id)
	for _,row in rows do if row.Name=="Cart_Item_"..id then return row end end
	error("Missing "..id)
end
reset()
currentPanel="Pot"
local marked=0
travelForRecipe=function(where) assert(where=="CartItem") marked+=1 end
assert(cartDirections(20)==21 and rows[20].button.Text=="Find cart")
local old=rows[20]
old.click()
assert(marked==1 and calls==0 and data.coins==12 and ticket.wishKey==11)
state.data=table.clone(data)
old.click()
assert(marked==1)
state.data=data
data.ingredients={Flour=1,Milk=1}
assert(cartDirections(20)==20) -- includes the flour already in the bowl
data.ingredients={}
data.coins=0
data.ovens,data.goods,data.enchanted,data.showcase={},{},{},{}
assert(cartDirections(20)==20) -- no extra trip during a free rescue mix
data.pot.recipeId="CountryBread"
assert(cartDirections(20)==20)
reset()
local gone=false
waypoint={Destroy=function() gone=true end}
trigger(me)
assert(currentPanel=="Pantry" and gone and not waypoint and atCart())
assert(GuiService.SelectedObject==rows[0].button and rows[0].register and ticket.wishKey==11)
assert(calls==0 and data.coins==12 and rows[1]==rowFor("Milk"))
assert(rowFor("Flour").hint:find("Need 1 more"))
assert(rows[0].hint:find("List costs 5") and rows[10].button.Text=="Shop all")
assert(not content:FindFirstChild("Cart_Buy_Honey"))
for _,item in {Ingredients.ById.Flour,Ingredients.ById.Milk} do
	local row=rowFor(item.id)
	assert(row.picture==item.icon and row.button.Text:find(tostring(item.price)) and row.button.Selectable)
end
local flour=rowFor("Flour")
flour.click()
assert(calls==0)
now+=1
GuiService.SelectedObject=flour.button
flour.click()
flour.click()
assert(calls==1 and data.coins==10 and data.ingredients.Flour==1)
assert(puffs[1]=="Flour" and receipts[1]:find("Flour") and receipts[1]:find("10 Glimmer"))
render()
assert(GuiService.SelectedObject==rows[0].button and rowFor("Flour").button.Text=="Enough ✓")
assert(rows[0].hint:find("List costs 3") and not rowFor("Flour").button.Selectable)
now+=1
flour.click()
rowFor("Flour").click()
assert(calls==1)
rowFor("Milk").click()
render()
assert(rows[0].hint:find("All packed") and rowFor("Milk").button.Text=="Enough ✓" and data.coins==7 and data.ingredients.Milk==1)
assert(data.pot.added.Flour==1 and not data.pot.recipeId and ticket.wishKey==11)
now+=1
local switch=rows[10]
GuiService.SelectedObject=switch.button
switch.click()
assert(rows[10].button.Text=="My list" and GuiService.SelectedObject==rows[0].button)
assert(rows[1]==rowFor("Milk"))
for _,item in Ingredients.Pantry do
	local row=rowFor(item.id)
	assert(row.picture==item.icon and row.button.Text:find(tostring(item.price)) and row.button.Selectable)
end
rowFor("Honey").click()
assert(calls==2)
data.ovens["1"]={recipeId="CountryBread",readyAt=now+1}
render()
assert(rows[0].button.Text=="To pot")
now+=1
render()
assert(rows[0].button.Text=="To oven" and rows[0].hint:find("tray"))
assert(GuiService.SelectedObject==rows[0].button and rows[10].button.Text=="My list")
data.ovens={}
render()
now+=1
switch.click()
GuiService.SelectedObject=rowFor("Honey").button
rowFor("Honey").click()
render()
assert(data.coins==2 and GuiService.SelectedObject==rows[0].button)
assert(not rowFor("Honey").button.Selectable and rowFor("Honey").Selectable and rowFor("Honey").hint:find("Short 3"))
now+=1
rowFor("Honey").click()
assert(calls==3 and #receipts==3)
local homeTrips=0
travelForRecipe=function(where) assert(where=="Pot") homeTrips+=1 end
rows[0].click()
assert(homeTrips==1 and data.coins==2)
local function buy(id,n) return actions.BuyIngredient(me,data,id,n) end
reset()
root.Position=point(13.01)
assert(not buy("Flour",1))
root.Position=point(13) -- exactly seven from the opposite end
assert(buy("Flour",nil) and data.coins==10)
items[1].live=false
assert(not buy("Flour",1))
items[1].live=true
assert(not buy("Strawberries",1) and not buy("Missing",1))
for _,n in {false,0,-1,0.5,100,"1",math.huge} do assert(not buy("Honey",n)) end
assert(not buy("Honey",3))
me.Character=nil
assert(not buy("Sugar",1) and data.coins==10 and #puffs==4)
me.Character=character
root.Position=point(0)
for i,item in Ingredients.Pantry do
	reset()
	ticket=nil
	data.pot={}
	BakeryUI.openPantry(item.id)
	assert(not rows[10])
	assert(rows[1]==rowFor(item.id))
	now+=1
	rows[1].click()
	assert(data.coins==12-item.price and data.ingredients[item.id]==1 and puffs[#puffs]==item.id)
end

-- Test the actual purchase callbacks and totals for every recipe. Never
-- buy a crop or another copy after filling one batch.
for _,recipe in Recipes.List do
	reset()
	data.coins=75
	data.recipes[recipe.id]=true
	data.pot={choice=recipe.id}
	ticket={recipeId=if recipe.id=="CountryBread" then "StrawberryTart" else "CountryBread",wishKey=12}
	BakeryUI.openPantry("Honey")
	assert(rows[0].title:find(recipe.name) and ticket.wishKey==12)
	local total=0
	for _,item in Ingredients.Pantry do
		local need=recipe.ingredients[item.id] or 0
		if need==0 then
			assert(not content:FindFirstChild("Cart_Buy_"..item.id))
			continue
		end
		local index=rowFor(item.id).LayoutOrder
		for n=1,need do
			now+=1
			local row=rowFor(item.id)
			assert(row.button.Selectable and row.hint:find("Need "..(need-n+1).." more"))
			GuiService.SelectedObject=row.button
			row.click()
			render()
			total+=item.price
			assert(data.coins==75-total and data.ingredients[item.id]==n)
			assert(rowFor(item.id).LayoutOrder==index)
		end
		assert(GuiService.SelectedObject==rows[0].button)
		now+=1
		rowFor(item.id).click()
		assert(data.coins==75-total and data.ingredients[item.id]==need)
	end
	local crops=Ingredients.BasketFor(data,recipe).crops
	local dest=if #crops>0 then "Garden" else "Pot"
	assert(rows[0].hint:find(if #crops>0 then "Grow" else "All packed"))
	travelForRecipe=function(where) assert(where==dest) end
	rows[0].click()
	assert(ticket.wishKey==12 and data.coins==75-total)
end

-- A different active letter must not override a partly filled pot.
reset()
ticket.recipeId="StrawberryTart"
BakeryUI.openPantry("Sugar")
assert(rows[0].title:find("Country Bread") and rows[0].hint:find("List costs 5"))
data.pot={recipeId="CountryBread",readyAt=now+2}
render()
assert(rows[0].button.Text=="To oven" and rows[0].hint:find("Mixing"))
now+=2
render()
assert(rows[0].hint:find("batter") and rows[0].button.Text=="To oven")
travelForRecipe=function(where,recipe) assert(where=="Oven" and not recipe) homeTrips+=1 end
rows[0].click()
assert(homeTrips==2 and ticket.recipeId=="StrawberryTart")
assert(rows[0].hint:find("changed") and not content:FindFirstChild("Cart_Buy_Flour"))
reset()
data.pot={}
ticket.recipeId="StrawberryTart"
BakeryUI.openPantry("Sugar")
assert(rows[0].title:find("Strawberry Tart") and rows[0].hint:find("Cart 9 + seeds 6 = 15",1,true) and rows[0].button.Text=="To pot")
now+=1
rowFor("Sugar").click()
assert(data.ingredients.Sugar==1)
reset()
data.coins=2
BakeryUI.openPantry("Flour")
now+=1
rowFor("Flour").click()
assert(rows[0].hint:find("free") and rowFor("Flour").button.Text=="Pip helps" and data.coins==2)
assert(not buy("Flour",{shelf=0,choice="CountryBread",recipeId="CountryBread",quote=Ingredients.BasketFor(data,Recipes.ById.CountryBread).quote}))
now+=1
rows[10].click()
assert(rowFor("Flour").button.Selectable)
now+=1
rows[10].click()
assert(not rowFor("Flour").button.Selectable and data.coins==2)
reset()
data.coins=4
data.pot={choice="StrawberryTart"}
BakeryUI.openPantry("Butter")
assert(rows[0].hint:find("Short 11") and rows[0].hint:find("Strawberries"))

-- Price one batch using only unlocked beds. A ripe plant still has
-- to be picked. Seed estimates never change the shelf or mixing quote.
do
	local tart=Recipes.ById.StrawberryTart
	local function choose(id,coins)
		reset()
		data.recipes[id]=true
		data.pot={choice=id}
		data.coins=coins
	end
	local function plan()
		local list=Ingredients.BasketFor(data,Recipes.ById[data.pot.choice])
		return Ingredients.SeedPlan(data,list,Upgrades.gardenBedCount(data.upgrades)),list
	end
	local function tartOrder(seeds)
		return {recipeId=tart.id,choice=tart.id,shelf=0,seedCost=seeds,quote=Ingredients.BasketFor(data,tart).quote}
	end
	choose(tart.id,15)
	local empty,list=plan()
	assert(empty.cost==6 and #empty.grow==1 and list.cost==9 and list.missing.Strawberries==2)
	assert(cartDirections(19)==20 and rows[19].hint:find("Cart 9 + seeds 6 = 15",1,true))
	local old=tartOrder(6)
	for _,plant in {{readyAt=now+20},{readyAt=now+10,watered=true},{readyAt=now-1}} do
		plant.cropId="Strawberries"
		data.garden["1"]=plant
		local planted,unchanged=plan()
		assert(planted.cost==0 and #planted.planted==1 and #planted.grow==0)
		assert(unchanged.quote==list.quote and not data.ingredients.Strawberries)
		assert(not buy("Flour",old) and data.coins==15)
	end
	data.garden["3"]=data.garden["1"]
	data.garden["1"]=nil
	assert(plan().cost==6 and not buy("Flour",tartOrder(0)))
	data.upgrades.GardenBeds=1
	assert(plan().cost==0)
	local new=tartOrder(0)
	data.garden={}
	assert(not buy("Flour",new) and not buy("Flour",tartOrder(-1)) and data.coins==15)
	data.ingredients.Strawberries=1
	data.pot.added={Strawberries=1}
	assert(plan().cost==0 and #plan().grow==0)
	choose("Macarons",36)
	local both,mac=plan()
	assert(both.cost==22 and #both.grow==2 and mac.cost==14)
	data.garden["1"]={cropId="Pistachios",readyAt=now+1}
	data.garden["2"]={cropId="Pistachios",readyAt=now+2}
	assert(plan().cost==6)
	BakeryUI.openPantry("Eggs")
	assert(rows[0].hint:find("Cart 14 + seeds 6 = 20",1,true))
	assert(rows[0].hint:find("In garden") and rows[0].hint:find("Grow"))
	choose("MatchaShortcake",55)
	assert(plan().cost==30)
	data.pot.added={Matcha=1}
	data.ingredients.Matcha=1
	assert(plan().cost==6)
	data.garden["1"]={cropId="Strawberries",readyAt=now+20}
	assert(plan().cost==0)
	-- One less than the full cost. The last tap must not eat into seeds.
	for _,coins in {14,15} do
		choose(tart.id,coins)
		BakeryUI.openPantry("Butter")
		for _,id in {"Flour","Sugar"} do
			now+=1
			rowFor(id).click()
			render()
		end
		local butter=rowFor("Butter")
		assert(butter.button.Selectable==(coins==15))
		if coins==14 then
			assert(rows[0].hint:find("Short 1") and butter.hint:find("Save for seeds"))
			assert(not buy("Butter",tartOrder(6)) and data.coins==9)
		end
		now+=1
		butter.click()
		render()
		assert(data.coins==(if coins==14 then 9 else 6) and rows[0].button.Text=="Garden")
		assert(actions.PlantSeed(me,data,"Strawberries",1))
		render()
		assert(rows[0].hint:find("In garden") and not rows[0].hint:find("Grow"))
		if coins==15 then
			assert(data.coins==0 and not data.ingredients.Strawberries)
			now=data.garden["1"].readyAt
			assert(actions.HarvestAll(me,data))
			render()
			assert(rows[0].hint:find("All packed") and rows[0].button.Text=="To pot")
		end
	end
	choose(tart.id,9)
	BakeryUI.openPantry("Butter")
	assert(rows[0].hint:find("Short 6") and rows[0].button.Text=="Garden")
	assert(rows[10].hint:find("seed money") and not rowFor("Butter").button.Selectable)
	now+=1
	GuiService.SelectedObject=rowFor("Butter")
	data.coins=10 -- customer sale enables butter
	render()
	assert(GuiService.SelectedObject==rows[0].button and rowFor("Butter").button.Selectable)
	rowFor("Butter").click()
	assert(data.coins==10)
	now+=1
	rowFor("Butter").click()
	assert(data.coins==6)
	choose(tart.id,4)
	BakeryUI.openPantry("Butter")
	assert(rows[0].button.Text=="To pot" and rows[0].hint:find("Sell bread"))
	now+=1
	rows[10].click()
	rowFor("Butter").click()
	assert(data.coins==4)
	now+=1
	rowFor("Butter").click()
	assert(data.coins==0 and data.ingredients.Butter==1) -- explicit Shop all
end

-- The client serializes buys until the remote returns, even when the
-- usual double-tap delay has expired. Failed calls must unlock the next tap.
reset()
BakeryUI.openPantry("Milk")
local immediate,toast=task.spawn,BakeryUI.toast
local scheduled,errors={},0
task.spawn=function(fn) table.insert(scheduled,fn) end
BakeryUI.toast=function() errors+=1 end
now+=1
rowFor("Milk").click()
now+=3
rowFor("Flour").click()
assert(#scheduled==1)
local remote=requestRemote.InvokeServer
requestRemote.InvokeServer=function() error("connection lost") end
scheduled[1]()
requestRemote.InvokeServer=remote
now+=1
rowFor("Flour").click()
assert(#scheduled==2 and errors==1)
data.pot.choice="StrawberryTart"
scheduled[2]()
assert(errors==2 and data.coins==12)
data.pot.choice="CountryBread"
now+=1
rowFor("Flour").click()
scheduled[3]()
assert(data.coins==10)
now+=1
rowFor("Flour").click()
scheduled[4]() -- same row, delayed snapshot
assert(data.coins==10 and errors==3)
task.spawn,BakeryUI.toast=immediate,toast
local quote=Ingredients.BasketFor(data,Recipes.ById.CountryBread).quote
local order={shelf=0,recipeId="CountryBread",choice="CountryBread",quote=quote}
assert(not buy("Honey",order))
assert(not buy("Flour",{shelf=1,recipeId="CountryBread",choice="CountryBread",quote=quote}))
assert(not buy("Milk",{shelf=0,recipeId="CountryBread",choice="CountryBread",quote="stale"}))
assert(not buy("Milk",{shelf=0,recipeId={},quote=quote}))
assert(buy("Milk",order) and not buy("Milk",order) and data.coins==7)
assert(buy("Milk",{shelf=1}) and not buy("Milk",{shelf=1}) and data.coins==4)

-- A walk along the counter stays in range of a different item. A tap
-- between crossing the boundary and the next close poll is harmless.
reset()
root.Position=point(-7)
BakeryUI.openPantry("Flour")
assert(currentPanel=="Pantry")
local poll
local spawn=task.spawn
task.spawn=function(fn) poll=coroutine.wrap(fn) end
task.wait=coroutine.yield
local closed=0
BakeryUI.close=function(walking) assert(walking) closed+=1 currentPanel=nil end
--[[LeaveCart]]
task.spawn=spawn
assert(poll()==0.5)
root.Position=point(13)
assert(atCart() and poll()==0.5 and closed==0)
now+=1
local before=calls
rowFor("Flour").click()
assert(calls==before+1 and data.coins==10)
now+=1
root.Position=point(13.01)
rowFor("Milk").click()
assert(not atCart() and calls==before+1 and not buy("Milk",1))
assert(poll()==0.5 and closed==1 and ticket.wishKey==11)
trigger(me)
assert(not currentPanel)
root.Position=point(13)
for _,key in {"Hidden","Owner"} do
 items[7][key]=true
 assert(not atCart() and not buy("Flour",1))
 items[7][key]=nil
end
items[7].live=false
assert(not atCart() and not buy("Honey",1))
items[7].live=true
assert(atCart())
me.Character=nil
assert(not atCart())
