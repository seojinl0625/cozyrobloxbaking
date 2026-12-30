-- Reuse the wish test's server actions and the timer tests' GUI stubs.
local function slip()
	rows,frames={},{}
	local id=recipeTicket()
	return rows[-2],id
end
local function frameCount(name)
	local result=0
	for _,f in frames do
		if f.Name==name then result+=1 end
	end
	return result
end
now+=3
data.pot={choice="CountryBread",added={Flour=2,Milk=1}}
data.ingredients={}
data.ovens={}
data.goods={}
data.enchanted={}
data.coins=20
data.tutorialDone=true
local startCalls=calls
local previous=opened
ticket=nil
owner=42
currentPanel="Recipes"
renderers.Recipes()
rows[3].click()
assert(opened==previous and not ticket and errors==1)
owner=11
rows[3].click()
assert(waypoint=="Pot" and opened==previous and ticket.recipeId=="StrawberryTart" and not ticket.wishKey)
currentPanel="Pot"
local button=slip()
assert(button.label=="Switch" and button.hint:find("shelf"))
assert(frameCount("BrassClip")==1 and frameCount("Blank")==0)
button.click()
assert(calls==startCalls and data.pot.choice=="CountryBread" and data.pot.added.Milk==1)
now+=1
-- A walking player can revisit the same ticket, but only the fresh row works.
currentPanel="Oven"
button.click()
currentPanel="Pot"
button.Parent=nil
button.click()
assert(calls==startCalls)
button=slip()
button.click()
assert(calls==startCalls+1 and data.pot.choice=="StrawberryTart")
assert(data.pot.added.Flour==1 and data.ingredients.Flour==1 and data.ingredients.Milk==1)
local hidden,pinned=slip()
assert(not hidden and pinned=="StrawberryTart")
basketRow(0,Recipes.ById.StrawberryTart)
assert(rows[0].label=="Garden")
rows[0].click()
assert(waypoint=="Pot") -- repeated tap on Switch cannot travel
now+=1
rows[0].click()
assert(waypoint=="Garden")
travelForRecipe("Pot")
assert(ticket.recipeId=="StrawberryTart" and data.coins==20 and calls==startCalls+1)

-- The second of two identical letters must be the one returned to the top.
local w={customerId="Wren",recipeId="CountryBread",reason="for lunch",amount=3,reward=73}
local other=table.clone(w)
data.wishes={other,w}
state.wishKeys=Wishes.keys(data)
data.pot={recipeId="StrawberryTart",batches=2,readyAt=now+5}
now+=1
currentPanel="Wishes"
renderers.Wishes()
rows[3].click()
currentPanel="Pot"
assert(ticket.wishKey==Wishes.key(w))
button=slip()
assert(not button.label and button.hint:find("Finish") and frameCount("Blank")==3)
assert(data.pot.batches==2 and calls==startCalls+1)
data.pot={}
data.goods.CountryBread=1
data.enchanted.CountryBread=1
data.showcase={["1:1"]={recipeId="Melonpan"}}
data.ovens={["1"]={recipeId="CountryBread",readyAt=now+2},["2"]={recipeId="Melonpan",readyAt=now+10}}
button=slip()
assert(not button.label and button.hint:find("2/3") and button.hint:find("1 in oven"))
assert(frameCount("WaxSeal")==2 and frameCount("Blank")==1)
data.ovens={}
button=slip()
assert(button.label=="Pick")
now+=1
button.click()
assert(data.pot.choice=="CountryBread" and data.coins==20)
data.goods.CountryBread=2
button=slip()
assert(button.label=="Wishes" and frameCount("WaxSeal")==3)
now+=1
button.click()
assert(opened=="Wishes" and markedWish==Wishes.key(w))
currentPanel="Wishes"
renderers.Wishes()
assert(rows[-4].label=="Check gold" and rows[1].label=="Check gold")
rows[-4].click()
assert(data.wishes[2]==w and data.coins==20)
now+=1
rows[-4].click()
renderers.Wishes()
assert(rows[0].label=="Keep" and rows[1].label=="Give gold" and data.coins==20)
now+=1
rows[1].click()
renderers.Wishes()
assert(data.wishes[1]==other and data.wishes[2]~=w and data.coins==93)
assert(not data.goods.CountryBread and not data.enchanted.CountryBread and data.showcase["1:1"])
-- A vanished wish cannot silently select the other identical request.
ticket={recipeId="CountryBread",wishKey=Wishes.key(w)}
assert(not slip() and not ticket)
ticket={recipeId="Macarons"}
assert(not slip() and not ticket)
-- A key cannot be reused for another recipe. Plain book reminders end at
-- the first matching mix, but a wish stays pinned until the handoff.
ticket={recipeId="StrawberryTart",wishKey=Wishes.key(other)}
syncTicket(state)
assert(not ticket)
data.pot={recipeId="CountryBread",readyAt=now+5}
ticket={recipeId="CountryBread"}
syncTicket(state)
assert(not ticket)
ticket={recipeId="CountryBread",wishKey=Wishes.key(other)}
syncTicket(state)
assert(ticket.wishKey==Wishes.key(other))
local readySlip=target("TicketAction",true)
targets={buy,readySlip}
assert(kitchenFocus("KitchenOven")==readySlip)
targets={timer,readySlip,stirButton}
assert(kitchenFocus("KitchenOven")==timer and kitchenFocus("KitchenPot")==stirButton)
