-- Rejoin with no live ticket. Use the existing HUD clock and state handlers.
local function step(id,text)
	assert(waypoint and waypoint.id==id and returnGuide.marker==waypoint)
	assert(returnGuide.label.Text==text,returnGuide.label.Text)
	assert(not ticket and not currentPanel and moved==0 and opened==0 and not GuiService.SelectedObject)
end
local function update()
	BakeryUI.setState({data=data,serverTime=now,wishKeys={3,4}})
end
data.stats.sold=2
data.ovens={}
data.pot={recipeId="CountryBread",readyAt=now+3}
data.garden={["1"]={cropId="Strawberries",readyAt=now-12}}
assert(rejoin(false):find("Mixing"))
step("Oven","Oven • Mixing")
local prior=waypoint
local scans,count,markers=lookups,#notices,draws
now+=3
refreshReturnGuide()
step("Oven","Oven • Bake")
update()
assert(waypoint==prior and lookups==scans and draws==markers and #notices==count)

-- A full oven defers the mixed batter. A finished bake takes priority.
data.ovens["1"]={recipeId="StrawberryTart",readyAt=now+8}
assert(rejoin(false):find("Still baking"))
step("Oven","Oven • Baking")
now+=8
refreshReturnGuide()
step("Oven","Oven • Collect")
data.upgrades.Ovens=1
update()
step("Oven","Oven • Collect")
-- The normal compass removes its marker as soon as the player arrives.
waypoint=nil
refreshReturnGuide()
update()
assert(not returnGuide and not waypoint)

data.ovens={}
data.pot={choice="StrawberryTart",added={Flour=1}}
assert(rejoin(false):find("marked plant to pick"))
step("Garden","Garden • Pick")
local plant=data.garden["1"]
plant.readyAt=now+8
data.garden["2"]={cropId="Cocoa",readyAt=now-10}
assert(rejoin(false):find("marked plant to water"))
step("Garden","Garden • Water")
assert(waypoint.bed==1)
refreshKitchen()
local tile=child(bar,"Garden")
assert(child(tile,"Caption").Text=="Water" and child(tile,"Icon").Text=="🍓")
plant.watered=true
update()
step("Garden","Garden • 8s")
now+=8
refreshReturnGuide()
step("Garden","Garden • Pick")
assert(waypoint.bed==1)
-- The recipe needs two berries. Shelf and bowl each supply one.
data.pot.added.Strawberries=1
data.ingredients.Strawberries=1
assert(rejoin(false):find("finish your recipe"))
step("Pot","Mixing pot")
assert(data.pot.added.Flour==1 and data.pot.added.Strawberries==1 and data.ingredients.Strawberries==1)
assert(data.coins==17 and data.garden["1"]==plant and plant.watered)
data.pot={last="CountryBread"}
rejoin(false)
step("Garden","Garden • Pick")

-- An independent crop needs no recipe. Update the same sign and HUD
-- through a long wait. No inputs, station scans or repeat toasts.
data.garden={["1"]={cropId="Matcha",watered=true,readyAt=now+130}}
assert(rejoin(false):find("Still growing"))
step("Garden","Garden • 2:10")
assert(waypoint.picture=="🍵" and waypoint.readyAt==now+130)
prior,scans,count,markers=waypoint,lookups,#notices,draws
for _,elapsed in {45,84.5,0.5} do
	now+=elapsed
	refreshKitchen()
	refreshReturnGuide()
	local left=data.garden["1"].readyAt-now
	local text=if left>0 then formatTime(left) else "Pick!"
	assert(child(tile,"Icon").Text=="🍵" and child(tile,"Caption").Text==text)
	step("Garden","Garden • "..(if left>0 then text else "Pick"))
	assert(waypoint==prior and draws==markers and lookups==scans and #notices==count)
end
assert(data.coins==17 and not data.ingredients.Matcha and data.garden["1"].watered)
data.garden["1"]={cropId="Cocoa",readyAt=now+10}
update()
assert(not waypoint and not returnGuide and prior.Parent==nil)

-- A first unsold treat takes priority over unrelated gardening. The
-- selected recipe, existing timers, stocked case and later sales still win.
data.stats.sold=0
for _,bag in {data.goods,data.enchanted} do
	bag.CountryBread=1
	caseLabel="Fill case"
	input="Touch"
	assert(rejoin(false):find("Tap the top bubble"))
	step("Case","Case • Fill case")
	assert(caption.Text==caseLabel and icon.Text=="🍰")
	prior=waypoint
	caseLabel="Place 1"
	refreshReturnGuide()
	refreshKitchen()
	assert(waypoint==prior and caption.Text==caseLabel)
	step("Case","Case • Place 1")
	input="Gamepad"
	assert(rejoin(false):find("Press X"))
	input="Keyboard"
	assert(rejoin(false):find("Press E"))
	assert(bag.CountryBread==1 and not next(data.showcase) and data.coins==17)
	data.pot={choice="CountryBread"}
	rejoin(false)
	step("Pot","Mixing pot")
	data.pot={}
	data.ovens["1"]={recipeId="MatchaShortcake",readyAt=now+120}
	rejoin(false)
	step("Oven","Oven • Baking")
	assert(waypoint.readyAt==now+120)
	now+=120
	refreshReturnGuide()
	step("Oven","Oven • Collect")
	data.ovens={}
	data.stats.sold=1
	rejoin(false)
	step("Garden","Garden • Pick")
	data.stats.sold=0
	rejoin(false)
	step("Case","Case • Place 1")
	bag.CountryBread=nil
	update()
	assert(not waypoint and not returnGuide)
end
data.stats.sold=2
-- The oven and avatar can appear after the initial snapshot. Don't keep
-- looking forever, and don't rebuild the marker when the timer flips.
data.pot={recipeId="CountryBread",readyAt=now+2}
available=false
rejoin(false)
assert(returnGuide and not waypoint)
now+=3
available=true
refreshReturnGuide()
step("Oven","Oven • Bake")
available=false
rejoin(false)
now+=12
scans=lookups
refreshReturnGuide()
available=true
refreshReturnGuide()
assert(not returnGuide and not waypoint and lookups==scans)

-- No stale oven hint when a helper finishes, or when the player chooses
-- another destination or opens a menu during streaming.
for _,why in {"helper","menu","ticket","waypoint"} do
	data.pot={recipeId="CountryBread",readyAt=now+2}
	available=false
	rejoin(false)
	local chosen=make("BillboardGui")
	chosen.Parent=gui
	if why=="helper" then data.pot={}
	elseif why=="menu" then currentPanel="Recipes"
	elseif why=="ticket" then ticket={recipeId="CountryBread"}
	else waypoint=chosen end
	available=true
	refreshReturnGuide()
	assert(not returnGuide and waypoint==(if why=="waypoint" then chosen else nil))
	assert(chosen.Parent==gui)
end
data.tutorialDone=false
count=#notices
rejoin(false)
assert(not waypoint and not returnGuide and #notices==count)
data.tutorialDone=true
function Players.LocalPlayer:GetAttribute(key) return self[key] end
data.stats.sold=0
data.showcase["1:1"]={recipeId="CountryBread"}
rejoin(false)
assert(not waypoint and not returnGuide and #notices==count)
assert(rejoin(true):find("won't save"))
assert(not waypoint and not returnGuide and #notices==count+1)
