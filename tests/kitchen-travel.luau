-- The status strip updates from the HUD clock and never takes focus or input.
local widgets={}
local function make(class)
	local obj={ClassName=class,Destroy=function(self) self.Parent=nil end}
	obj.Activated={Connect=function(_,fn) obj.click=fn end}
	table.insert(widgets,obj)
	return obj
end
local function child(parent,name)
	for _,obj in widgets do
		if obj.Parent==parent and obj.Name==name then return obj end
	end
	error("Missing "..name)
end
local Instance={new=make}
local UDim2={fromOffset=function(x,y) return {x=x,y=y} end,new=function() return {} end}
local UDim={new=function(_,offset) return offset end}
local Vector2={zero=0}
local Enum={FillDirection={},SortOrder={},Font={},TextXAlignment={}}
local Palette={Leaf="green",Maroon="red"}
local function noop() end
local Widgets={corner=noop,gradientStroke=noop,stroke=noop}
function Widgets.button(parent,_,_,click)
	local b=make("TextButton")
	b.Parent,b.click=parent,click
	return b
end
function Widgets.label(parent,text,_,props)
	local label=make("TextLabel")
	label.Parent,label.Name,label.Text=parent,props.Name,text
	return label
end
local function target(name)
	return {Name=name,Selectable=true,IsA=function() return true end}
end
local oven,pot,buy=target("KitchenOven"),target("KitchenPot"),target("KitchenMix")
local content={CanvasPosition=50,GetDescendants=function() return {buy,pot,oven} end}
local GuiService,closeButton={},{}
local input="Gamepad"
local InputHints={kind=function() return input end,format=function(key)
	assert(key=="{E}")
	return if input=="Gamepad" then "Press X" else "Press E"
end}
local caseLabel="Fill case"
local Prompts={liveCounter=function() return nil end,caseAction=function() return caseLabel end}
local hudFrame,gui,clockLabel={},{},{}
local Vector3={new=function(x,y,z) return {X=x,Y=y,Z=z} end}
local Workers=(function() --[[Workers]] end)()
local Workspace={GetAttribute=function(self,name) return self[name] end,GetServerTimeNow=function() return now end,
	FindFirstChild=function(self,name) return self[name] end}
local data={tutorialDone=false,pot={},garden={},ovens={},upgrades={},coins=17,ingredients={Flour=3}}
local state,currentPanel=nil,nil
local waypoint=nil
local moved,opened,errors=0,0,0
local owner=7
local character={FindFirstChild=function() return {IsA=function() return true end} end,
	PivotTo=function() moved+=1 end}
local Players={LocalPlayer={UserId=7,Character=character,GetAttribute=Workspace.GetAttribute}}
local available,lookups,draws=true,0,0
local function myStation(name,walking,bedIndex)
	assert(walking and (name=="Pot" or name=="Garden" or name=="Oven" or name=="Case" or (name=="Bed" and bedIndex)))
	lookups+=1
	if not available then return nil end
	return {id=if bedIndex then "Garden" else name,bed=bedIndex,GetAttribute=function() return owner end}
end
local function drawWaypoint(name,station,readyAt,picture)
	assert(station.id==name and owner==7 and not waypoint)
	draws+=1
	waypoint=make("BillboardGui")
	waypoint.GetAttribute=function(self,key) return self[key] end
	waypoint.id,waypoint.bed=name,station.bed
	waypoint.readyAt,waypoint.picture=readyAt,picture
	waypoint.Parent=gui
	return waypoint,{}
end
local BakeryUI={
	open=function(panel) opened+=1 currentPanel=panel end,
	close=function() currentPanel=nil end,
	toast=function() errors+=1 end,
	pointTo=function(id,station)
		assert(id==station.id and station:GetAttribute("Owner")==Players.LocalPlayer.UserId)
		waypoint=id
	end,
}
local function serverNow() return now end
local notices={}
function BakeryUI.notify(_,message) table.insert(notices,message) end
local clockOffset,STAMP_GOAL,render=0,Recipes.PicnicGoal,noop
data.stats={sold=0,wishes=0,baked=0}
data.goods,data.enchanted,data.showcase={},{},{}
local ticket=nil
local travelForRecipe,gardenFromHud,gardenLead
--[[Shortcut]]
buildTravel(hudFrame)
local bar=child(hudFrame,"Travel")
local tile=child(bar,"Kitchen")
local caption,icon,dial=child(tile,"Caption"),child(tile,"Icon"),child(tile,"Timer")
local face=child(dial,"Enamel")
local pointer=child(face,"Pivot")
local level=child(child(bar,"Home"),"Caption")
local function width()
	local total,n=0,0
	for _,obj in widgets do
		assert(obj.ClassName~="TextButton" and obj.ClassName~="ImageButton" and not obj.click)
		assert(not obj.Active and not obj.Selectable)
		if obj.Parent==bar and obj.ClassName~="UIListLayout" then
			assert(obj.ClassName=="Frame" and obj.Visible~=false)
			total+=obj.Size.x
			n+=1
		end
	end
	assert(n==3)
	return total
end
refreshKitchen()
assert(not dial.Visible and width()==216)
BakeryUI.setState({data=data,serverTime=now})
assert(#notices==0 and width()==216 and level.Text=="Lv 1")
data=table.clone(data)
data.tutorialDone=true
BakeryUI.setState({data=data,serverTime=now})
BakeryUI.setState({data=data,serverTime=now})
assert(#notices==1 and notices[1]:find("mixing pot"))
assert(caption.Text=="Mix" and not dial.Visible)
caseRecipe="StrawberryTart"
refreshKitchen()
assert(caption.Text=="Fill case" and icon.Text==Recipes.ById.StrawberryTart.icon and not dial.Visible)
caseLabel="Place 1"
refreshKitchen()
assert(caption.Text=="Place 1" and width()==216)
caseRecipe=nil
data.stats.baked=10
refreshKitchen()
assert(level.Text=="Lv 11")
data.stats.baked=0
refreshKitchen()
assert(level.Text=="Lv 1")
-- Walking with menus closed still validates a wish by its unique key.
data.recipes={StrawberryTart=true,CountryBread=true}
data.wishes={{recipeId="StrawberryTart"},{recipeId="StrawberryTart"}}
ticket={wishKey=4,recipeId="StrawberryTart"}
BakeryUI.setState({data=data,serverTime=now,wishKeys={3,4}})
assert(ticket.wishKey==4)
BakeryUI.setState({data=data,serverTime=now,wishKeys={4,5}})
assert(ticket.wishKey==4)
BakeryUI.setState({data=data,serverTime=now,wishKeys={3,5}})
assert(not ticket)
ticket={wishKey=4,recipeId="StrawberryTart"}
owner=9
assert(not travelForRecipe("Pot"))
owner=7
assert(errors==1 and not waypoint and moved==0 and opened==0)
assert(travelForRecipe("Pot") and waypoint=="Pot" and ticket.wishKey==4)
assert(content.CanvasPosition==50 and not GuiService.SelectedObject)
data.pot={recipeId="CountryBread",readyAt=105}
refreshKitchen()
assert(dial.Visible and pointer.Rotation==330 and caption.Text=="5s")
now=102.5
refreshKitchen()
assert(pointer.Rotation==165 and caption.Text=="3s")
now=105
refreshKitchen()
assert(not dial.Visible and caption.Text=="Bake" and caption.TextColor3=="green")
assert(width()==216 and opened==0 and moved==0)
data.ovens["1"]={recipeId="CountryBread",readyAt=117}
refreshKitchen()
assert(dial.Visible and caption.Text=="12s" and icon.Text==Recipes.ById.CountryBread.icon)
now=111
refreshKitchen()
assert(pointer.Rotation==165)
data.ovens["1"].duration=12
data.upgrades.OvenSpeed=4
refreshKitchen()
assert(pointer.Rotation==165 and caption.Text=="6s")
data.upgrades.OvenSpeed=nil
assert(not GuiService.SelectedObject and moved==0)
data.upgrades.Ovens=1
refreshKitchen()
assert(caption.Text=="Bake")
data.pot.readyAt=119
refreshKitchen()
assert(caption.Text=="6s")
data.ovens["2"]={recipeId="PawprintCookie",readyAt=116}
refreshKitchen()
assert(icon.Text==Recipes.ById.PawprintCookie.icon and caption.Text=="5s")
now=116
refreshKitchen()
assert(caption.Text=="Ready!" and not dial.Visible)
local _,_,slot,ready,change=ovenQueue(data,now)
assert(slot=="2" and ready==1 and change==117)
now=117
refreshKitchen()
assert(not GuiService.SelectedObject and moved==0 and opened==0)
assert(data.ovens["1"] and data.ovens["2"] and data.pot.readyAt==119)
data.ovens["2"].readyAt=117
assert(select(3,ovenQueue(data,now))=="1")
do
	local saved=ticket
	local guest={id="PawprintCookie"}
	Prompts.liveCounter=function() return guest end
	refreshKitchen()
	assert(icon.Text==Recipes.ById.CountryBread.icon) -- active wish
	ticket=nil
	refreshKitchen()
	assert(icon.Text==Recipes.ById.PawprintCookie.icon and caption.Text=="Ready!")
	caseRecipe="CountryBread"
	refreshKitchen()
	assert(icon.Text==Recipes.ById.CountryBread.icon)
	caseRecipe,guest=nil,nil
	refreshKitchen()
	assert(icon.Text==Recipes.ById.CountryBread.icon)
	ticket=saved
end
data.pot={}
data.ovens={["1"]={recipeId="MatchaShortcake",readyAt=237}}
refreshKitchen()
assert(caption.Text=="2:00" and dial.Visible)
now=237
refreshKitchen()
assert(caption.Text=="Ready!" and not dial.Visible)
input="Touch"
GuiService.SelectedObject=nil
assert(width()==216 and moved==0 and opened==0 and not GuiService.SelectedObject)
assert(data.coins==17 and data.ingredients.Flour==3 and data.ovens["1"].readyAt==237)
data.ovens={}
refreshKitchen()
assert(caption.Text=="Mix" and caption.TextColor3=="red" and not dial.Visible)

-- First snapshots from returning bakers, including offline progress.
local priorTicket,priorWaypoint=ticket,waypoint
local function rejoin(sessionOnly)
	stopReturnGuide()
	ticket,waypoint,currentPanel=nil,nil,nil
	welcomed=false
	state=nil
	BakeryUI.setState({data=data,serverTime=now,sessionOnly=sessionOnly,wishKeys={3,4}})
	return notices[#notices]
end
assert(rejoin(false):find("mixing pot"))
data.pot={recipeId="CountryBread",readyAt=now}
assert(rejoin(false):find("oven to bake"))
data.upgrades.Ovens=0 -- one occupied oven, so the batter must wait
data.ovens["1"]={recipeId="CountryBread",readyAt=now+10}
assert(rejoin(false):find("oven timer"))
now+=10
assert(rejoin(false):find("oven to take out"))
assert(rejoin(true):find("won't save"))

-- A batch may skip past level 11. Show the real new level and price once.
do
	local saved=state
	local before=#notices
	local function bake(count,hired,paid)
		local d=table.clone(data)
		d.workers=hired
		d.upgrades=table.clone(data.upgrades)
		if paid then d.upgrades.HireTeam=1 end
		d.stats=table.clone(data.stats)
		d.stats.baked=count
		BakeryUI.setState({data=d,serverTime=now,wishKeys={3,4}})
	end
	bake(9)
	bake(11)
	bake(12)
	assert(#notices==before+1 and notices[#notices]:find("Level 12!") and notices[#notices]:find("50 to open + 300 for Ember",1,true))
	bake(9)
	bake(10,{OvenKeeper=true})
	assert(#notices==before+2 and notices[#notices]:find("50 to open + 350 for Clementine",1,true))
	bake(9)
	bake(10,{OvenKeeper=true},true)
	assert(#notices==before+3 and notices[#notices]:find("Meet Clementine in Staff for free!"))
	local full={}
	for _,w in Workers.List do full[w.id]=true end
	bake(9)
	bake(10,full)
	assert(#notices==before+3)
	state=saved
	refreshKitchen()
end

ticket,waypoint=priorTicket,priorWaypoint
