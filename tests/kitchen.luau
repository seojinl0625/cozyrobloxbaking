-- Minimal timer, frame and render signal stand-ins for the kitchen tests.
local Enum={UserInputType={Touch=1,MouseButton1=2},KeyCode={ButtonA=3,Return=4,Space=5},UserInputState={End=6,Cancel=7}}
--[[KitchenTouch]]
local frames={}
local Instance={new=function(class)
	local function signal() return {Connect=function(self,fn) self.fire=fn end} end
	local f={Rotation=0,Activated=signal(),InputBegan=signal()}
	if class=="ImageButton" then frames.picture=f end
	table.insert(frames,f)
	return f
end}
local UDim2={new=function() return {} end,fromScale=function(x,y) return {X=x,Y=y} end,fromOffset=function() end}
Palette.Dough={Lerp=function() return 1 end}
local tickFrame=nil
local RunService={RenderStepped={Connect=function(_,callback)
	assert(not tickFrame)
	tickFrame=callback
	return {Disconnect=function() tickFrame=nil end}
end}}
local game={GetService=function() return RunService end}

-- Tests below
--[[Pot]]
local function redraw()
	stopStirring()
	for _,row in rows do row.Parent=nil end
	rows,frames,deadline={},{},math.huge
	kitchenNext(true)
	if data.pot.recipeId then potRow(0,firstFreeOven()) end
end
local before=calls
currentPanel="Pot"
local finish=data.pot.readyAt
redraw()
assert(rows[0].label=="Stir!" and deadline==finish and frames[#frames].Size.X==0)
local bowl=frames[3]
do
	local picture=frames.picture
	assert(picture.Name=="StirBowl" and picture.Size==64 and not picture.Selectable and picture.Parent==rows[0])
	content:swipes(picture)
	tickFrame(.1)
	assert(bowl.Rotation==15)
	content:tap(picture)
	tickFrame(.1)
	assert(bowl.Rotation>30 and data.pot.readyAt==finish and calls==before)
	local last=picture
	redraw()
	now+=0.75
	local mouse={UserInputType=Enum.UserInputType.MouseButton1}
	last.Activated.fire(mouse)
	local original=data.pot
	data.pot=table.clone(original)
	frames.picture.Activated.fire(mouse)
	data.pot=original
	assert(nextPurchase<=now)
	bowl=frames[3]
	tickFrame(.1)
	assert(bowl.Rotation==15)
end
local stir=rows[0].click
stir()
tickFrame(.1)
assert(bowl.Rotation>30 and data.pot.readyAt==finish and data.coins==2 and calls==before)
now=finish-0.1
redraw()
assert(frames[#frames].Size.X>0.97)
-- No recent boost to mask a last-frame stir as the timer expires.
assert(nextPurchase<=now)
-- Separate finger held beyond redraw. Roblox may drop Activated entirely.
local released
local held={UserInputType=Enum.UserInputType.Touch,GetPropertyChangedSignal=function(_,name)
	assert(name=="UserInputState")
	return {Connect=function(_,fn)
		released=fn
		return {Disconnect=function() released=nil end}
	end}
end}
rows[0].button.InputBegan.fire(held)
assert(released)
held.UserInputState=0
released()
assert(released and nextPurchase<=now)
local bowlTouch=content:press(frames.picture)
local lastStir=rows[0].click
now=finish
lastStir()
assert(nextPurchase>now)
redraw()
assert(not tickFrame and rows[0].label=="Find oven")
rows[0].click()
assert(calls==before) -- no accidental bake from repeated stirring
now+=1
assert(nextPurchase<=now)
bowlTouch:finish()
assert(nextPurchase>now and not next(content.scrollers))
waypoint=nil
rows[0].click()
assert(waypoint==nil and calls==before and not next(data.ovens))
now+=1
held.UserInputState=Enum.UserInputState.End
released()
assert(not released and nextPurchase>now)
rows[0].click()
assert(calls==before and not next(data.ovens))
now+=1
rows[0].click()
assert(waypoint=="Oven" and calls==before and not next(data.ovens))
now+=1
currentPanel="Oven"
redraw()
assert(rows[0].label=="Bake")
data.pot.batches=2
rows[0].click()
assert(calls==before+1 and data.pot.batches==1)
local ready=data.ovens["1"].readyAt
redraw()
assert(not rows[0].enabled and rows[-1].value:find("Baking") and deadline==ready)
data.tutorialDone=false
now=ready
redraw()
assert(rows[-1].label=="Find oven" and not rows[0].enabled)
currentPanel="Pot"
redraw()
rows[-1].click()
assert(data.ovens["1"]) -- directions never collect
currentPanel="Oven"
request("CollectAll")
redraw()
assert(rows[0].enabled and data.goods.StrawberryTart==1 and data.pot.batches==1)
rows[0].click()
assert(not next(data.ovens))
now+=1
rows[0].click()
assert(not data.pot.recipeId and data.ovens["1"])
now=data.ovens["1"].readyAt
data.upgrades.Ovens=1
data.ovens["2"]={recipeId="CountryBread",readyAt=now+3}
redraw()
assert(rows[-1].label=="Find oven" and deadline==now+3)
now+=3
redraw()
assert(rows[-1].label=="Find oven")
rows[-1].click()
assert(data.ovens["1"] and data.ovens["2"])
request("CollectAll")
assert(not next(data.ovens) and data.goods.StrawberryTart==2 and data.goods.CountryBread==1)
data.ovens["1"]={recipeId="CountryBread",readyAt=now}
assert(actions.CollectAll(nil,data))
redraw()
assert(not rows[-1])

local function target(name,enabled)
	return {Name=name,Selectable=enabled,IsA=function() return true end}
end
local timer,stirButton,buy=target("KitchenOven",true),target("KitchenPot",true),target("KitchenMix",true)
local targets={timer,stirButton,buy}
local content={GetDescendants=function() return targets end}
local closeButton={}
--[[Focus]]
assert(kitchenFocus("KitchenPot")==stirButton and kitchenFocus("KitchenOven")==timer)
stirButton.Selectable=false
assert(kitchenFocus("KitchenPot")==timer)
targets={buy,stirButton}
assert(kitchenFocus("KitchenOven")==closeButton)
stirButton.Selectable=true
assert(kitchenFocus("KitchenOven")==stirButton)

local function typeof(_) return "CFrame" end
local CFrame={Angles=function(_,angle) return angle end}
local spoon={Parent={},IsA=function() return true end, GetAttribute=function() return 1 end,
	PivotTo=function(self,pose) self.pose=pose end}
--[[WorldSpoon]]
startSpoon(spoon)
startSpoon(spoon)
tickFrame(.4)
assert(math.abs(spoon.pose-math.pi/2)<0.0001)
stopSpoon(spoon)
assert(not tickFrame and spoon.pose==1)
startSpoon(spoon)
spoon.Parent=nil
stopSpoon(spoon)
assert(not tickFrame and not next(stirring))
