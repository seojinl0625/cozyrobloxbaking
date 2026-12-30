local near = true
local Plots = {nearStation=function(p,kinds,range)
	assert(p==player and kinds.Pot and range==9)
	return near
end}
--[[Station]]
--[[Dispatcher]]
local function clear(choice,expected)
	now+=1
	return Bakery.handle(player,"ClearBowl",choice,expected)
end

-- Try every legal partial fill of each recipe. Only real ingredients return.
for _,recipe in Recipes.List do
	local ids={}
	for id in recipe.ingredients do table.insert(ids,id) end
	local added={}
	local function check(i)
		local id=ids[i]
		if id then
			for count=0,recipe.ingredients[id] do
				added[id]=if count>0 then count else nil
				check(i+1)
			end
			added[id]=nil
			return
		end
		reset(17)
		data.recipes[recipe.id]=true
		data.pot.choice=recipe.id
		data.pot.added=table.clone(added)
		for _,key in ids do data.ingredients[key]=2 end
		assert(clear(recipe.id,table.clone(added)))
		assert(not data.pot.choice and not data.pot.added and data.pot.last=="CountryBread")
		assert(not clear(recipe.id,added) and data.coins==17 and changes==1)
		for _,key in ids do assert(data.ingredients[key]==2+(added[key] or 0)) end
	end
	check(1)
end

reset(9,"StrawberryTart")
data.pot.added={Flour=1}
data.ingredients={Flour=1,Milk=1}
near=false
assert(not clear("StrawberryTart",{Flour=1}))
near=true
assert(not clear("CountryBread",{Flour=1}) and not clear(nil,{}))
for _,bad in {false,1,"",{}, {Flour=2},{Flour=1,Milk=1},{Sugar=1}} do
	assert(not clear("StrawberryTart",bad))
end
assert(changes==0 and data.pot.added.Flour==1 and data.ingredients.Flour==1)
assert(not jobs.Apprentice(player,data))
assert(clear("StrawberryTart",{Flour=1}) and changes==1)
assert(jobs.Apprentice(player,data) and data.pot.recipeId=="CountryBread")
assert(not clear("CountryBread",{}))
reset(9,"StrawberryTart")
assert(clear("StrawberryTart",{}))
data.garden["1"]=ready("Strawberries")
assert(jobs.Gardener(player,data) and data.coins==3)
reset(7,"CountryBread")
quiet=true
assert(actions.BasketMix(player,data,"CountryBread",Ingredients.BasketFor(data,Recipes.ById.CountryBread).quote))
assert(not clear("CountryBread",{}))
now=data.pot.readyAt
assert(not clear("CountryBread",{}) and data.pot.recipeId=="CountryBread" and data.coins==0)

-- Real callbacks, with fake widgets and no live server.
local content, currentPanel, GuiService, state = {}, "Pot", {}, {}
local UDim2={fromOffset=function() return {} end}
local row, sub, buttons, calls = nil,nil,{},{}
local Widgets={
	row=function(parent,order,icon,title,hint)
		row={Parent=parent}
		sub={Text=hint}
		return row,sub
	end,
	rowButton=function(_,text,enabled,click)
		local b={Text=text,click=click,Destroy=function(self) self.dead=true end}
		buttons[text]=b
		return b
	end,
}
local function request(...) table.insert(calls,{...}) end
--[[Cooldown]]
--[[Row]]
local function show(workers,pot)
	now+=1
	state.data={workers=workers,pot=pot}
	local order=clearBowlRow(3)
	if order==3 then return nil end
	assert(order==4 and buttons["Clear bowl"].LayoutOrder==100)
	return sub.Text
end
local pot={choice="StrawberryTart",added={Sugar=1}}
local both={Apprentice=true,Gardener=true}
assert(not show(both,{}) and not show(both,{choice=pot.choice,recipeId=pot.choice}))
assert(not show(nil,pot):find("Maple") and not show({Cashier=true},pot):find("Fern"))
assert(show({Apprentice=true},pot):find("Maple") and not sub.Text:find("Fern"))
assert(show({Gardener=true},pot):find("Fern") and not sub.Text:find("Maple"))
assert(show(both,pot):find("Maple") and sub.Text:find("Fern"))
local keep=buttons["Clear bowl"]
GuiService.SelectedObject=keep
keep.click()
local old=buttons.Clear
assert(sub.Text:find("when you leave the pot"))
assert(keep.Text=="Keep" and GuiService.SelectedObject==keep and sub.Text:find("shelf") and sub.Text:find("seeds"))
old.click()
keep.click()
assert(old.dead and keep.Text=="Clear bowl" and #calls==0)
now+=1
keep.click()
now+=1
old.click()
currentPanel="Oven"
buttons.Clear.click()
currentPanel="Pot"
assert(#calls==0)
local stale=buttons.Clear
show(both,pot)
stale.click()
assert(#calls==0)
buttons["Clear bowl"].click()
local clearButton=buttons.Clear
GuiService.SelectedObject=clearButton
now+=1
clearButton.click()
now+=1
clearButton.click()
assert(#calls==1 and calls[1][1]=="ClearBowl" and calls[1][2]==pot.choice and calls[1][3].Sugar==1)
assert(GuiService.SelectedObject==buttons["Clear bowl"] and pot.added.Sugar==1)

local ticket={recipeId=pot.choice,wishKey=11}
local function receive(nextPot)
	local snapshot={data={pot=nextPot}}
	--[[Snapshot]]
end
receive(pot)
assert(ticket.wishKey==11)
state.data.pot={choice=pot.choice,recipeId=pot.choice}
receive({})
assert(ticket.wishKey==11)
state.data.pot=pot
ticket.recipeId="CountryBread"
receive({})
assert(ticket.recipeId=="CountryBread")
ticket.recipeId=pot.choice
for _,flag in {"guidedMix","wrenMix"} do
	ticket[flag]=true
	receive({})
	assert(ticket.wishKey==11)
	ticket[flag]=nil
end
receive({})
assert(not ticket and nextPurchase>now)
