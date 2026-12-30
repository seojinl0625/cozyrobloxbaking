-- Test production mail, checkout and guide callbacks with a deterministic clock.
local Color3 = {fromRGB=function() return {} end}
local Constants = (function() --[[Constants]] end)()
local Recipes = (function() --[[Recipes]] end)()
local Ingredients = (function() --[[Ingredients]] end)()
local Upgrades = (function() --[[Upgrades]] end)()
local Customers = (function() --[[Customers]] end)()
local Random = {new=function() return {NextInteger=function(_,lo) return lo end} end}
local Wishes = (function() --[[Wishes]] end)()
local CURRENCY, ENCHANTED, quiet = Constants.CurrencyIcon, Constants.EnchantedIcon, true
local now = 100
local os = {clock=function() return now end,time=function() return now end}
local rng = {NextNumber=function() return 1 end}
local Carry={held=function() return nil,false end}
--[[Trips]]
--[[Actions]]
--[[Learn]]
-- End shared bakery setup
local data = {stats={wishes=0,earned=0,baked=1,sold=1},recipes={CountryBread=true},
	wishes={},goods={},enchanted={},showcase={},ingredients={},upgrades={},garden={},
	pot={},ovens={},coins=Constants.StartingCoins+18,tutorialDone=true}
Wishes.refill(data)
local first=data.wishes[1]
assert(first.customerId=="Wren" and first.recipeId=="CountryBread")
assert(first.reward==29 and first.amount==1 and #data.wishes==3)
local key=Wishes.key(first)
assert(Wishes.keys(data)[1]==key)
assert(Wishes.key(table.clone(first))~=key)
assert(Wishes.key(data.wishes[2])~=Wishes.key(data.wishes[3]))
local old = table.clone(data)
old.wishes=table.clone(data.wishes)
local existing=old.wishes[2]
assert(actions.DeclineWish(nil,old,1,key))
Wishes.refill(old)
assert(old.wishes[1]==existing and #old.wishes==3)
assert(not actions.DeclineWish(nil,old,1,key))
assert(not actions.LearnRecipe(nil,data,"StrawberryTart"))

local state, renderers, Palette = {data=data,wishKeys=Wishes.keys(data)}, {}, {}
local rows, opened, calls = {}, "", 0
local function heading() end
local function note(index,text) if index==2 and rows[0] then rows[0].detail=text end end
local content,currentPanel={}, "Wishes"
local function ingredientList() return "" end
local function serverNow() return now end
local deadline=math.huge
local function flipsAt(t) assert(t>now) deadline=math.min(deadline,t) end
local function live(sub,fn) sub.value=fn() end
local function formatTime(n) return tostring(n) end
--[[KitchenWidgets]]
local Vector2={zero={Y=0}}
local InputHints={kind=function() return "Touch" end}
local function ingredientRowPicture() end
local ReplicatedStorage={FindFirstChild=function() return nil end}
local Widgets = {ButtonHeight=40,corner=function() end,rowButton=function(row,text,enabled,click)
	if text=="Read" then row.read=click return {} end
	if text=="Look" then row.look=click return {} end
	row.label,row.enabled,row.click=text,enabled,click
	return row.button
end,row=function(_,order,icon,title,hint,label,enabled,click,glow,side)
	local r={Parent=content,title=title,label=label,enabled=enabled,click=click,hint=hint}
	r.InputBegan={Connect=function(self,fn) self.fire=fn end}
	r.button={InputBegan={Connect=function(self,fn) self.fire=fn end}}
	r.FindFirstChildWhichIsA=function() return r.button end
	r.FindFirstChild=function(_,name) return if name=='Icon' then {Size=side or 40} else {} end
	rows[order]=r
	return r,r
end}
local waypoint
local BakeryUI = {open=function(id) opened=id end,pointTo=function(id) waypoint=id end}
local owner,errors=11,0
BakeryUI.toast=function() errors+=1 end
local Players={LocalPlayer={UserId=11,Character={
	FindFirstChild=function() return {IsA=function() return true end} end,
	PivotTo=function() error("Unexpected teleport") end,
}}}
local function myStation() return {GetAttribute=function() return owner end} end
local function inFrontOf(_,offset) return offset end
Widgets.stroke=function() end
--[[TicketWidget]]
--[[Tracking]]
local function request(action,id,expected)
	calls+=1
	assert(actions[action](nil,data,id,expected))
	state.wishKeys=Wishes.keys(data)
end
--[[Cooldown]]
--[[Trip]]
--[[Basket]]
--[[Timers]]
--[[Kitchen]]
local STAMP_GOAL=Recipes.PicnicGoal
--[[Letters]]
currentPanel="Recipes"
renderers.Recipes()
assert(rows[5].label=="Sell" and rows[5].hint:find("1/5"))
rows[5].click()
assert(opened=="Display" and calls==0)
now+=1
rows={}
currentPanel="Wishes"
renderers.Wishes()
assert(not rows[-1]) -- no free Learn offer for a locked picnic page
assert(rows[1].label=="To pot")
rows[1].click()
assert(waypoint=="Pot" and opened=="Display" and calls==0)
opened=waypoint
currentPanel="Pot" -- arrive before using Find oven
data.ovens["1"]={recipeId="CountryBread",readyAt=105}
kitchenNext(true)
assert(rows[-1].value:find("4"))
now=105
kitchenNext(true)
assert(rows[-1].label=="Find oven")
rows[-1].click()
assert(waypoint=="Oven" and calls==0)
request("CollectAll") -- arrive at oven
assert(data.goods.CountryBread==1 and calls==1)
rows={}
data.tutorialDone=false
kitchenNext(true)
assert(not rows[-1])
data.tutorialDone=true
kitchenNext(false)
assert(rows[-1].label=="Wishes")
rows[-1].click()
assert(opened=="Pot")
now+=1
rows[-1].click()
assert(opened=="Wishes")
currentPanel="Wishes"
renderers.Wishes()
assert(markedWish==key and rows[-4].label=="Give 1")
local give=rows[-4].click
give()
assert(calls==1)
now+=1
give()
assert(calls==2 and data.coins==77 and data.stats.wishes==1 and not next(data.goods))
data.enchanted.CountryBread=1
assert(not actions.GrantWish(nil,data,1,{key=key,displayed=0,enchanted=1}) and data.enchanted.CountryBread==1)
renderers.Wishes()
rows[1].read()
assert(calls==2)
rows[-1].click()
assert(opened=="Wishes")
now+=1
rows[-1].click()
assert(opened=="Recipes")
currentPanel="Recipes"
renderers.Recipes()
assert(rows[-1].button.Name=="WishPreview" and rows[-1].label=="Look" and bookScroll==Vector2.zero)
assert(bookPage=="StrawberryTart" and data.coins==77)
renderers.Recipes()
assert(rows[1].label:find("Learn 60") and rows[1].hint:find("17 left"))
assert(rows[0].hint:find("Seed 6 + pantry 9",1,true) and rows[0].detail:find("2 left after mixing"))
local tart=Recipes.ById.StrawberryTart
local function budget()
	local _,_,hint=bookOffer(data,tart)
	return hint
end
data.coins=60
assert(budget():find("Need 15 more"))
data.garden["1"]={cropId="Strawberries",readyAt=now+10}
assert(budget():find("Need 9 more"))
data.garden={}
data.ingredients.Strawberries=2
assert(budget():find("Need 9 more"))
data.ingredients.Strawberries=nil
data.coins=77
rows[1].click()
assert(not data.recipes.StrawberryTart)
now+=1
rows[1].click()
assert(data.recipes.StrawberryTart and data.coins==17 and calls==3)
renderers.Recipes()
assert(rows[1].label=="To pot")
rows[1].click()
assert(opened=="Recipes")
rows[0].click()
assert(bookPage=="StrawberryTart")
now+=1
rows[0].click()
assert(not bookPage)
currentPanel="Wishes"
assert(actions.ChoosePotRecipe(nil,data,"StrawberryTart"))
assert(actions.PlantSeed(nil,data,"Strawberries",1))
now=data.garden["1"].readyAt
assert(actions.HarvestAll(nil,data))
local basket=Ingredients.BasketFor(data,Recipes.ById.StrawberryTart)
assert(actions.BasketMix(nil,data,"StrawberryTart",basket.quote))
assert(data.coins==2 and data.pot.recipeId=="StrawberryTart")
