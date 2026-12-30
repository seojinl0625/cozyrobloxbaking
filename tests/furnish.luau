-- Run after the desk tests, sharing their button, clock and server harness.
local desk={Parent={GetAttribute=function() return nil end}}
local room="Sunroom"
local door={Parent={GetAttribute=function(_,key) assert(key=="LockFor") return room end}}
stationNames={Upgrades="Cottage Plans", Shop="Room door"}
myStation=function(id) return if id=="Shop" then door else desk end
inReach=function(obj) return obj==desk or obj==door end
InputHints.kind=function() return "Gamepad" end
function content:GetDescendants()
	local list={}
	for _,row in rows do
		local main=row.main or row:FindFirstChildWhichIsA("TextButton")
		if main then
			main.Visible=true
			main.Name=main.Name or "TextButton"
			main.FindFirstAncestorWhichIsA=function() return {Parent={LayoutOrder=row.LayoutOrder,IsA=function() return true end}} end
			table.insert(list,main)
		end
	end
	return list
end

local function home(coins)
	local d=bakery(1,coins)
	d.decor,d.owned={},{}
	state.data=d
	return d
end
local function furnish()
	now+=1
	BakeryUI.open("Upgrades")
	local before=requests
	rows[-1].link.click()
	assert(currentPanel=="Shop" and stationPart==desk and requests==before)
	assert(rows[3].title=="Sleepy Cat Basket")
	now+=1
end
local d=home(59)
furnish()
assert(GuiService.SelectedObject==rows[3].main)
rows[3].main.click()
assert(rows[3].sub.Text:find("Save 1 more") and not rows[3].pay)
for _,id in {"Sunroom","TeaRoom"} do
	room=id
	now+=1
	BakeryUI.close(true)
	panel.Visible=true
	BakeryUI.open("Shop")
	assert(stationPart==door and rows[2].title==Shop.ById[id].name and GuiService.SelectedObject==rows[2].main)
end

d=home(10000)
furnish()
for _,item in Shop.List do
	local before,coins=requests,d.coins
	local quote={id=item.id,coins=coins,cost=item.price}
	for _,k in {"id","cost","coins"} do
		local bad=table.clone(quote)
		bad[k]=false
		assert(not actions.BuyItem(nil,d,item.id,bad))
	end
	assert(not actions.BuyItem(nil,d,item.id) and d.coins==coins)
	local button=content:FindFirstChild("Plan_"..item.id)
	local function findRow()
		for _,r in rows do if r.title==item.name then return r end end
	end
	local r=findRow()
	assert(button==r.main)
	button.click()
	assert(r.sub.Text:find("up to "..(Shop.comfort(d.owned,d.decor)+item.comfort).."%."))
	if item.seats then assert(r.sub.Text:find("Seats go up to "..(Shop.seats(d.owned)+item.seats))) end
	local canceled=r.pay
	canceled.click()
	button.click()
	now+=1
	canceled.click()
	button.click()
	local stale=r.pay
	assert(stale.Text=="Buy "..item.price and r.sub.Text:find((coins-item.price).." ✨ left"))
	now+=1
	d.coins+=1
	stale.click()
	assert(not actions.BuyItem(nil,d,item.id,quote))
	GuiService.SelectedObject=stale
	render()
	r=findRow()
	assert(GuiService.SelectedObject==r.main and not r.pay)
	d.coins=coins
	render()
	stale.click()
	assert(requests==before and d.coins==coins)
	r=findRow()
	r.main.click()
	now+=1
	r.pay.click()
	now+=1
	r.pay.click()
	assert(requests==before+1 and d.coins==coins-item.price and d.owned[item.id])
	assert(not actions.BuyItem(nil,d,item.id,quote))
	render()
	assert(findRow().label=="Owned" and not findRow().enabled)
end
assert(Shop.seats(d.owned)==7)
-- With both doors removed, direct menu taps must still find the desk.
local goal
BakeryUI.pointTo=function(id,target) assert(target==desk) goal=id end
for _,visible in {true,false} do
	myStation=function(id) return if id=="Shop" then (if visible then door else nil) else desk end
	for _,from in {"Wishes","Workers","Shop"} do
		currentPanel=from
		goal=nil
		inReach=function() return false end
		BakeryUI.open("Shop")
		assert(currentPanel==from and goal=="Upgrades")
		goal=nil
		inReach=function(obj) return obj==desk end
		BakeryUI.open("Shop")
		assert(currentPanel=="Shop" and stationPart==desk and not goal)
	end
end
local decoration=Decor.List[1]
d.owned[decoration.id]=true
furnish()
assert(GuiService.SelectedObject==closeButton)
local before=requests
for _,row in rows do
	if row.label=="Set out" then
		row.click()
		row.click()
		assert(#d.decor==1 and requests==before+1)
		assert(not actions.ToggleDecor(nil,d,decoration.id,true))
		now+=1
		render()
		row.click()
		assert(requests==before+1)
		rows[row.LayoutOrder].click()
		assert(not actions.ToggleDecor(nil,d,decoration.id,false))
		break
	end
end
assert(#d.decor==0 and requests==before+2)

-- Robux is offered only when a level is out of reach, and never spends Glimmer.
do
	local asked={}
	local normal=request
	request=function(action,id,quote)
		if action=="RobuxUpgrade" then table.insert(asked,{id,quote}) else normal(action,id,quote) end
	end
	local function plans(coins)
		home(coins)
		state.data.stats.baked=20
		now+=1
		BakeryUI.open("Upgrades")
		now+=1
		for _,row in rows do
			if row.main and row.main.Name=="Plan_Ovens" then row.main.click() return row end
		end
		error("no oven plan")
	end
	assert(not plans(79).pay) -- purchases turned off for this player
	robuxOpen=true
	local rich=plans(80)
	assert(rich.pay.Text=="Buy 80" and rich.pay.Name=="PlanPay_Ovens")
	local short=plans(79)
	assert(short.pay.Name=="RobuxPlan_Ovens" and short.pay.Text=="R$ 19" and short.sub.Text:find("Save 1 more"))
	short.pay.click()
	assert(#asked==0) -- still under the first tap
	now+=1
	short.pay.click()
	short.pay.click()
	assert(#asked==1 and asked[1][1]=="Ovens" and asked[1][2].level==0 and asked[1][2].panel=="Upgrades")
	assert(state.data.coins==79 and not state.data.upgrades.Ovens)
	robuxOpen,request=false,normal
end
