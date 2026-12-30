-- A learner can choose a loaf without leaving the pot or spending a berry.
-- Drive the real pickup and payment handlers with separate state snapshots.
local Shop={comfort=function() return 0 end}
local PlayerData,coinPop,carry,say={changed=noop},noop,noop,noop
--[[Payment]]
local function offer(coins,stock)
	startTart(true)
	data.coins,data.ingredients=coins,stock
	update()
	local pick=if stock.Strawberries then buttons[2] else buttons[1]
	assert(pick.Text:find("Pick bread") and rows[1].title=="Sell a loaf")
	assert(pick.LayoutOrder==2 and rows[1].details:find("Sell a loaf") and rows[1].hint:find("Need"))
	if stock.Strawberries then assert(not buttons[1].Selectable and buttons[1].LayoutOrder>pick.LayoutOrder) end
	if stock.Strawberries then assert(rows[1].NextSelectionDown==pick) end
	now+=1
	GuiService.SelectedObject=pick
	pick.click()
	pick.click()
	assert(data.pot.choice==bread and calls==1 and data.coins==coins and ticket.recipeId==tart)
	update()
	assert(ticket.breadFirst and ticket.recipeId==bread and rows[1].hint:find("berries stay safe"))
	buttons[1].click()
	now+=1
	pick.click()
	assert(calls==1 and not data.pot.recipeId)
end
for _,coins in {0,5,6,7,8,9} do
	startTart(true)
	data.coins=coins
	data.garden["1"]={cropId="Strawberries",readyAt=now+10}
	update()
	assert(buttons[1].Text=="Garden")
	data.garden={}
	update()
	if coins>=6 then assert(buttons[1].Text=="Garden") end
	data.ingredients.Strawberries=2
	update()
	if coins==9 then
		assert(buttons[1].Selectable and buttons[2].Text=="All controls")
		continue
	end
	offer(coins,if coins==0 then {} else {Strawberries=2})
	local charge=if coins>=7 then 7 else 0
	if charge>0 then
		assert(buttons[1].Text:find("Buy & mix 7") and GuiService.SelectedObject==rows[1])
		assert(rows[1].hint:find(("%d - 7 = %d left"):format(coins,coins-7),1,true))
	else
		assert(buttons[1].Text=="Free mix" and rows[1].hint:find("Pip"))
	end
	buttons[1].click()
	buttons[1].click()
	assert(data.coins==coins-charge and calls==2 and not destination)
	assert(data.ingredients.Strawberries==(if coins==0 then nil else 2))
	update()
	assert(destination=="Oven" and not currentPanel and ticket.guidedMix)
	currentPanel="Oven"
	update()
	now=data.pot.readyAt
	render()
	assert(buttons[1].Text=="Bake")
	buttons[1].click()
	update()
	assert(rows[1].button.Text=="Brush 0/3")
	BakeryUI.close()
	now=data.ovens["1"].readyAt
	assert(quick.Oven(nil,data))
	update()
	assert(destination=="Case" and caseRecipe==bread and data.goods[bread]==1 and not ticket)
	assert(actions.StockCase(nil,data,1))
	update()
	assert(not caseRecipe and notice:find("bread") and data.coins==coins-charge)
	local item=data.showcase["1:1"]
	data.showcase["1:1"]=nil
	payFor({visitor=Customers.ById.Wren},data,Recipes.ById[item.recipeId],false)
	update()
	assert(notice:find("Recipes") and data.coins==coins-charge+18)
	now+=1
	assert(travelForRecipe("Pot",tart))
	currentPanel="Pot"
	update()
	assert(buttons[1].Text=="Pick tart")
	now+=1
	buttons[1].click()
	update()
	if coins==0 then assert(firstBerryPatch(data) and buttons[1].Text=="Garden")
	else assert(buttons[1].Text:find("Buy & mix 9")) end
end
offer(0,{Flour=2,Milk=1,Strawberries=4})
assert(buttons[1].Text=="Mix 1" and rows[1].hint:find("2 flour + 1 milk",1,true))
buttons[1].click()
assert(not data.ingredients.Flour and not data.ingredients.Milk and data.ingredients.Strawberries==4)

offer(0,{Flour=1})
assert(rows[1].hint:find("Use your 1 flour") and buttons[1].Text=="Free mix")
local free=buttons[1].click
GuiService.SelectedObject=buttons[1]
data.coins=8
update()
assert(buttons[1].Text:find("Buy & mix 5") and GuiService.SelectedObject==rows[1])
assert(not Instance.hasLoafStrip())
buttons[1].click()
now+=1
free()
assert(calls==1 and data.coins==8 and data.ingredients.Flour==1)
buttons[2].click()
assert(manualPot and not ticket and calls==1)
