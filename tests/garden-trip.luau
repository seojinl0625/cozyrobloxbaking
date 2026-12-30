waypoint=nil
owner=12
activate()
assert(errors==1 and not moved and currentPanel=="Pot")
owner=11
activate()
assert(waypoint=="Garden" and currentPanel=="Pot" and changes==0)
currentPanel="Garden" -- arrive on foot
garden(1,false)
assert(label=="Plant 6 ✨" and caption:find("Strawberries"))
activate() -- double tap on Garden
assert(changes==0 and data.coins==30)
uiTime+=1
activate()
assert(data.coins==24 and data.garden["1"].cropId=="Strawberries")
garden(2,false)
assert(label=="Water" and caption:find("45s"))
activate()
assert(not data.garden["1"].watered) -- repeated planting tap
uiTime+=1
activate()
activate()
assert(data.garden["1"].watered and data.garden["1"].readyAt==epoch+36 and changes==2)
garden(2,false)
assert(not activate and caption:find("Watered") and caption:find("36s"))
epoch+=36
uiTime+=36
garden(2,true)
assert(label=="Pick all ripe")
activate()
assert(data.ingredients.Strawberries==4 and not next(data.garden))
garden(1,false)
assert(label=="To pot")
uiTime+=1
activate()
assert(waypoint=="Pot" and currentPanel=="Garden" and data.coins==24)
currentPanel="Pot"
show("Pot")
assert(label=="Buy & mix 9 ✨")
activate() -- double tap on To pot
assert(data.coins==24 and not data.pot.recipeId)
uiTime+=1
activate()
assert(data.coins==15 and data.pot.recipeId=="StrawberryTart")
garden(1,false)
assert(not caption)

-- No duplicate seeds for a second crop or for anything already in the pot.
uiTime+=1 -- a new trip after the previous mix
reset(50,"Macarons")
currentPanel="Garden"
garden(1,false)
activate()
garden(2,false)
assert(caption:find("Pistachios"))
activate()
assert(data.coins==44)
uiTime+=1
activate()
assert(data.coins==28)
epoch+=45
uiTime+=45
garden(nil,true)
activate()
assert(data.ingredients.Strawberries==4)
garden(1,false)
assert(caption:find("Pistachios") and label=="Water")
data.pot.added={Pistachios=1}
garden(1,false)
assert(label=="To pot")

-- When all beds are busy, guide harvesting before suggesting a paid seed.
uiTime+=1
reset(20,"StrawberryTart")
data.garden={["1"]={cropId="Cocoa",readyAt=epoch},["2"]={cropId="Matcha",readyAt=epoch+5}}
garden(nil,true)
assert(label=="Pick all ripe")
activate()
garden(1,false)
activate()
assert(data.coins==20 and not data.garden["1"])
data.coins=0
garden(1,false)
assert(label=="To pot" and caption:find("Need 6"))
reset(0)
garden(1,false)
assert(not caption)
