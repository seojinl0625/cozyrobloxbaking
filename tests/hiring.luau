-- Real plans and staff panels against the production purchase handlers.
-- The shared dispatcher checks distance separately.
local Vector3={new=function() return {} end}
local Workers=(function() --[[Workers]] end)()
local Upgrades=(function() --[[Upgrades]] end)()
local Constants=(function() --[[Constants]] end)()
local Decor=(function() --[[Decor]] end)()
local Shop=(function() --[[Shop]] end)()
local Ingredients={ById={}}
local actions,CURRENCY={},Constants.CurrencyIcon
--[[BuyUpgrade]]
--[[HireWorker]]

local function bakery(level,coins)
	return {stats={baked=level-1},coins=coins,workers={},upgrades={}}
end
local function buy(data)
	return actions.BuyUpgrade(nil,data,"HireTeam",{id="HireTeam",cost=50,coins=data.coins})
end
local function hire(data,id)
	local worker=Workers.ById[id]
	return actions.HireWorker(nil,data,id,{id=id,cost=worker and worker.price,coins=data.coins})
end
local fee=Upgrades.costFor("HireTeam",0)
assert(fee==50 and not Upgrades.costFor("HireTeam",1))
assert(Workers.HireLevel==11 and Workers.level({})==1 and #Workers.List==6)
for level=1,10 do
	local early=bakery(level,9999)
	assert(Workers.level(early)==level and not buy(early))
	for _,worker in Workers.List do assert(not hire(early,worker.id)) end
	assert(early.coins==9999 and not next(early.workers) and not next(early.upgrades))
	early.upgrades.HireTeam=1
	assert(not Workers.canHire(early) and not hire(early,"Crier"))
end
local first=bakery(1,80)
assert(not actions.BuyUpgrade(nil,first,"Ovens"))
assert(actions.BuyUpgrade(nil,first,"Ovens",{id="Ovens",level=0,cost=80,coins=80}) and first.upgrades.Ovens==1)
assert(first.coins==0 and Workers.level(first)==1)
local unlocked=bakery(11,fee-1)
assert(not buy(unlocked) and not hire(unlocked,"Apprentice") and unlocked.coins==fee-1)
unlocked.coins=fee
assert(buy(unlocked) and unlocked.coins==0 and Workers.canHire(unlocked))
assert(not hire(unlocked,"Apprentice") and not hire(unlocked,"Bogus") and not hire(unlocked,{}))
unlocked.coins=9999
assert(not buy(unlocked) and unlocked.coins==9999 and unlocked.upgrades.HireTeam==1)
for _,worker in Workers.List do
	local before=unlocked.coins
	assert(hire(unlocked,worker.id) and not hire(unlocked,worker.id))
	assert(unlocked.coins==before-worker.price and unlocked.workers[worker.id])
end
assert(Workers.countHired(unlocked)==#Workers.List)
-- Older bakeries keep their helpers. A full roster must not pay a fee.
unlocked.upgrades={}
assert(not buy(unlocked))
local old=bakery(10,800)
old.workers={OvenKeeper=true,Removed=true,Cashier=false}
assert(Workers.countHired(old)==1 and not hire(old,"Cashier") and old.workers.OvenKeeper)
assert(not buy(old) and old.coins==800)

-- Check the exact offer even if a sale or replant leaves plenty of money.
local rich=bakery(11,2000)
assert(not actions.BuyUpgrade(nil,rich,"HireTeam"))
for _,bad in {false,{}, {id="HireTeam",coins=2000,cost=1}, {id="Cashier",cost=50,coins=2000},
	{id="HireTeam",cost=50,coins=1999}} do
	assert(not actions.BuyUpgrade(nil,rich,"HireTeam",bad))
end
assert(rich.coins==2000 and buy(rich))
for _,worker in Workers.List do
	local id=worker.id
	local price=worker.price
	assert(not actions.HireWorker(nil,rich,id))
	for _,bad in {"",1,{}, {id=id,cost=price,coins=1956}, {id=id,cost=price,coins=1940},
		{id="HireTeam",cost=price,coins=1950}, {id=id,cost=price-1,coins=1950}} do
		assert(not actions.HireWorker(nil,rich,id,bad))
	end
end
assert(rich.coins==1950 and not next(rich.workers))
assert(hire(rich,"Apprentice"))
assert(not actions.HireWorker(nil,rich,"Gardener",{id="Gardener",cost=500,coins=1950}))
assert(rich.coins==1550 and not rich.workers.Gardener)

local now,nextPurchase=0,0
local os={clock=function() return now end}
local function pausePurchases() nextPurchase=now+0.7 end
local GuiService,UDim2={},{fromOffset=function(x,y) return {x,y} end}
local state,currentPanel,content,Palette={data=old},"Workers",{},{}
local rows,renderers={},{}
local Widgets={row=function(parent,order,icon,title,hint,label,enabled,click)
	local sub={Text=hint}
	local row={Parent=parent,icon=icon,title=title,hint=hint,label=label,enabled=enabled,click=click,sub=sub}
	row.LayoutOrder=order
	function row:FindFirstChild(key) assert(key=="Actions") return {} end
	function row:FindFirstChildWhichIsA(kind)
		assert(kind=="TextButton")
		if not label then return nil end
		if not self.link then
			self.link={Text=label,Selectable=enabled,click=click,IsA=function(_,class) return class=="TextButton" end,
				IsDescendantOf=function() return self.Parent==content end}
		end
		return self.link
	end
	rows[order]=row
	return row,sub
end}
function Widgets.rowButton(row,text,enabled,click)
	local button={Text=text,click=click,Selectable=enabled,Destroy=function(self) self.dead=true end,
		IsA=function(_,kind) return kind=="TextButton" end,
		IsDescendantOf=function(self) return not self.dead and row.Parent==content end}
	if row.main then row.pay=button else row.main=button end
	return button
end
local requests=0
local function request(action,id,quote)
	requests+=1
	assert(actions[action](nil,state.data,id,quote))
end
local found={}
local BakeryUI={findWorker=function(id) table.insert(found,id) end}
local function noop() end
local heading,note=noop,noop
local stationPart, myStation, inReach, waypoint
local panel,PANELS,SUBTITLES,panelSubtitle,Vector2={Visible=true},{},{},{},{zero=0}
local stationNames,InputHints,ContextActionService={},{kind=function() return "Touch" end},{UnbindAction=noop}
local moveMarker,stopStirring= noop,noop
local closeButton={IsA=function() return false end,IsDescendantOf=function() return false end}
local coinsLabel,wishesLabel={},{}
local function clearContent()
	for _,row in rows do row.Parent=nil end
	rows={}
end
function content:FindFirstChild(name)
	for _,row in rows do
		if row.link and row.link.Name==name then return row.link end
		if row.main and row.main.Name==name then return row.main end
		if row.pay and row.pay.Name==name and not row.pay.dead then return row.pay end
	end
end
function content:GetDescendants() return {} end
local robuxOpen=false
local RobuxConfig=(function() --[[Robux]] end)()
local RobuxShop={plan=function(id,cost) return if robuxOpen then RobuxConfig.forPlan(id,cost) else nil end,
	label=function(product) return "R$ "..product.robux end}
--[[Plans]]
--[[Staff]]
--[[MarketAndDesk]]
--[[DeskClose]]
BakeryUI.open("Workers")
assert(rows[0].title:find("Level 10") and rows[0].hint:find("11"))
assert(rows[2].label=="Find" and rows[2].enabled and rows[2].hint:find("Hired"))
for i,worker in Workers.List do
	if i==2 then continue end
	now+=1
	local row=rows[i]
	assert(row.main.Text=="Meet")
	row.main.click()
	assert(row.sub.Text:find(worker.name) and row.sub.Text:find("Unlock") and not row.pay)
	if worker.id=="Gardener" then assert(row.sub.Text:find("spend Glimmer on seeds")) end
	row.main.click()
	assert(row.main.Text=="Meet")
end
assert(requests==0)
now+=1
rows[0].click()
assert(currentPanel=="Upgrades" and rows[1].label=="Level 11" and not rows[1].enabled)
assert(rows[1].hint:find("1 more treat") and rows[0].label=="Staff")
now+=1
rows[1].click()
assert(requests==0)
old.stats.baked+=1
old.coins=49
BakeryUI.open("Upgrades")
rows[1].main.click()
assert(rows[1].sub.Text:find("Save 1 more") and not rows[1].pay)
old.coins=800
now+=1
BakeryUI.open("Upgrades")
assert(rows[1].main.Text=="See cost" and rows[1].hint:find("50"))
local stale=rows[1].main.click
state.data=table.clone(old)
stale()
assert(not rows[1].pay)
BakeryUI.open("Upgrades")
local feeRow=rows[1]
GuiService.SelectedObject=feeRow.main
feeRow.main.click()
local canceled=feeRow.pay
assert(canceled.Text=="Unlock 50" and feeRow.sub.Text:find("750") and feeRow.sub.Text:find("extra"))
assert(feeRow.main.Text=="Back" and GuiService.SelectedObject==feeRow.main)
canceled.click()
feeRow.main.click()
assert(canceled.dead and requests==0)
now+=1
feeRow.main.click()
now+=1
canceled.click()
assert(requests==0)
local unlock=feeRow.pay
GuiService.SelectedObject=unlock
unlock.click()
now+=1
unlock.click()
assert(requests==1 and state.data.coins==750 and GuiService.SelectedObject==feeRow.main)
BakeryUI.open("Upgrades")
assert(rows[1].label=="Unlocked" and not rows[1].enabled)
rows[0].click()
assert(currentPanel=="Workers" and rows[1].main and rows[2].link.Name=="Team_Find_OvenKeeper")
rows[1].main.click()
assert(not rows[1].pay and requests==1) -- button under the first tap
now+=1
rows[1].main.click()
local former=rows[1].pay
now+=1
rows[5].main.click()
assert(former.dead and rows[1].main.Text=="Meet" and rows[5].pay.Text=="Hire 500")
now+=1
former.click()
local detached=rows[5].pay
BakeryUI.open("Workers")
detached.click()
assert(requests==1 and not rows[5].pay)
rows[1].main.click()
local staleHire=rows[1].pay
state.data=table.clone(state.data)
now+=1
staleHire.click()
assert(requests==1 and state.data.coins==750)
BakeryUI.open("Workers")
rows[1].main.click()
local hireMaple=rows[1].pay
assert(hireMaple.Text=="Hire 400" and rows[1].sub.Text:find("350"))
hireMaple.click()
assert(requests==1)
now+=1
hireMaple.click()
now+=1
hireMaple.click()
assert(requests==2 and state.data.coins==350 and state.data.workers.Apprentice and state.data.workers.OvenKeeper)
BakeryUI.open("Workers")
assert(rows[1].label=="Find" and rows[1].enabled)
rows[4].main.click()
assert(rows[4].sub.Text:find("Save 250 more") and not rows[4].pay)
now+=1
rows[3].main.click()
assert(rows[3].sub.Text:find("0 ✨ left") and rows[3].pay.Text=="Hire 350")
local late=rows[3].pay

-- Cottage Plans shows the same price as the garden and sends the exact quote.
now+=1
BakeryUI.open("Upgrades")
late.click()
assert(requests==2)
local bedIndex
for i,upgrade in Upgrades.List do if upgrade.id=="GardenBeds" then bedIndex=i end end
local bedButton=rows[bedIndex]
assert(bedButton.main.Text=="See cost")
bedButton.main.click()
assert(bedButton.pay.Text=="Buy 60" and bedButton.sub.Text:find("290 ✨ left"))
bedButton.pay.click()
assert(requests==2)
now+=1
bedButton.pay.click()
bedButton.pay.click()
assert(requests==3 and state.data.coins==290 and state.data.upgrades.GardenBeds==1)

-- Each plan has its own price, balance and level, even after a panel change.
for i,upgrade in Upgrades.List do
	local id=upgrade.id
	if id=="HireTeam" then continue end
	local d=bakery(1,1000000)
	state.data=d
	for level=0,upgrade.maxLevel-1 do
		local cost=Upgrades.costFor(id,level)
		local quote={id=id,level=level,cost=cost,coins=d.coins,panel="Upgrades"}
		for _,key in {"id","level","cost","coins"} do
			local bad=table.clone(quote)
			bad[key]=nil
			assert(not actions.BuyUpgrade(nil,d,id,bad))
		end
		local before=requests
		now+=1
		BakeryUI.open("Upgrades")
		local r=rows[i]
		r.main.click()
		local canceled=r.pay
		assert(canceled.Text=="Buy "..cost and r.sub.Text:find((d.coins-cost).." ✨ left"))
		r.main.click()
		now+=1
		canceled.click()
		r.main.click()
		local detached=r.pay
		GuiService.SelectedObject=detached
		now+=1
		render()
		assert(GuiService.SelectedObject==rows[i].main and rows[i].main.Text=="See cost")
		detached.click()
		r=rows[i]
		r.main.click()
		now+=1
		d.coins+=1
		r.pay.click()
		assert(not actions.BuyUpgrade(nil,d,id,quote))
		d.coins-=1
		currentPanel="Oven"
		r.pay.click()
		assert(before==requests and quote.coins==d.coins)
		currentPanel="Upgrades"
		GuiService.SelectedObject=r.pay
		r.pay.click()
		now+=1
		r.pay.click()
		assert(GuiService.SelectedObject==r.main and r.pay.dead)
		assert(requests==before+1 and d.coins==quote.coins-cost and d.upgrades[id]==level+1)
		quote.coins=d.coins
		assert(not actions.BuyUpgrade(nil,d,id,quote))
	end
	BakeryUI.open("Upgrades")
	assert(rows[i].label=="Maxed" and not rows[i].enabled)
	state.data=bakery(1,upgrade.baseCost-1)
	BakeryUI.open("Upgrades")
	rows[i].main.click()
	assert(rows[i].sub.Text:find("Save 1 more") and not rows[i].pay)
end

-- Every introduction is free. All six price buttons send their own offer.
for i,worker in Workers.List do
	now+=1
	state.data=bakery(11,worker.price)
	state.data.upgrades.HireTeam=1
	BakeryUI.open("Workers")
	local before=requests
	local row=rows[i]
	GuiService.SelectedObject=row.main
	row.main.click()
	assert(row.sub.Text:find(worker.name) and row.sub.Text:find("0 ✨ left"))
	assert(row.pay.Text=="Hire "..worker.price and row.main.Text=="Back")
	assert(requests==before and GuiService.SelectedObject==row.main)
	now+=1
	row.main.click()
	assert(nextPurchase>now and requests==before)
	now+=1
	row.main.click()
	now+=1
	GuiService.SelectedObject=row.pay
	row.pay.click()
	assert(state.data.coins==0 and state.data.workers[worker.id] and requests==before+1)
	assert(GuiService.SelectedObject==row.main and row.pay.dead)
end

-- A child can stay on a greeting while other helpers keep working.
local function refresh(coins)
	local nextData=table.clone(state.data)
	nextData.ovenTick=(nextData.ovenTick or 0)+1
	nextData.coins=coins
	state.data=nextData
	render()
end
local before=requests
now+=1
state.data=bakery(11,700)
state.data.upgrades.HireTeam=1
BakeryUI.open("Workers")
content.CanvasPosition=240
rows[5].main.click()
local fern=rows[5].sub.Text
local original=rows[5].pay
GuiService.SelectedObject=original
local deadline=nextPurchase
for _=1,6 do
	now+=4
	refresh(700)
	assert(rows[5].sub.Text==fern and rows[5].main.Text=="Back")
	assert(rows[5].pay.Text=="Hire 500" and rows[5].pay~=original)
	assert(content.CanvasPosition==240 and GuiService.SelectedObject==rows[5].pay)
	assert(nextPurchase==deadline)
end
original.click()
assert(requests==before)
local stale=rows[5].pay
refresh(718)
assert(rows[5].sub.Text:find("218 ✨ left") and rows[5].pay.Text=="Check price")
assert(GuiService.SelectedObject==rows[5].main)
rows[5].pay.click()
assert(rows[5].pay.Text=="Check price")
now+=1
refresh(700)
now+=1
refresh(700)
stale.click()
assert(requests==before and rows[5].pay.Text=="Check price")
local check=rows[5].pay
GuiService.SelectedObject=check
check.click()
assert(GuiService.SelectedObject==rows[5].main and rows[5].pay.Text=="Hire 500")
rows[5].pay.click()
now+=1
check.click()
assert(requests==before)
rows[5].pay.click()
assert(requests==before+1 and state.data.coins==200 and state.data.workers.Gardener)
refresh(200)
assert(rows[5].label=="Find" and not teamPreview and GuiService.SelectedObject==closeButton)

-- Crossing the price threshold, changing the price itself and unlocking
-- hiring must never create a live payment from a free action.
before=requests
now+=1
refresh(399)
rows[1].main.click()
assert(not rows[1].pay and rows[1].sub.Text:find("Save 1 more"))
for _,coins in {400,399,400} do
	now+=1
	refresh(coins)
	assert(rows[1].main.Text=="Back" and rows[1].sub.Text:find("Maple"))
	if coins==399 then assert(not rows[1].pay) else assert(rows[1].pay.Text=="Check price") end
end
now+=1
rows[1].pay.click()
assert(rows[1].pay.Text=="Hire 400")
local maple=Workers.ById.Apprentice
maple.price=390
refresh(400)
assert(rows[1].pay.Text=="Check price" and rows[1].sub.Text:find("10 ✨ left"))
maple.price=400
refresh(400)
assert(rows[1].pay.Text=="Check price")
rows[1].main.click()
refresh(400)
assert(not rows[1].pay and rows[1].main.Text=="Meet")
now+=1
state.data=bakery(10,500)
BakeryUI.open("Workers")
rows[1].main.click()
refresh(500)
assert(rows[1].sub.Text:find("Unlock") and not rows[1].pay)
state.data.stats.baked=10
state.data.upgrades.HireTeam=1
refresh(500)
assert(rows[1].pay.Text=="Check price")
local departed=rows[1].pay
BakeryUI.close(true)
assert(not teamPreview)
now+=1
departed.click()
panel.Visible=true
BakeryUI.open("Workers")
assert(rows[1].main.Text=="Meet" and not rows[1].pay and requests==before)

-- The one-time unlock at Cottage Plans follows the same rules.
state.data=bakery(11,60)
BakeryUI.open("Upgrades")
rows[1].main.click()
local previousFee=rows[1].pay
GuiService.SelectedObject=previousFee
refresh(60)
assert(rows[1].pay.Text=="Unlock 50" and GuiService.SelectedObject==rows[1].pay)
refresh(54)
assert(rows[1].pay.Text=="Check price" and GuiService.SelectedObject==rows[1].main)
assert(rows[1].sub.Text:find("4 ✨ left"))
now+=1
previousFee.click()
assert(requests==before)
rows[1].pay.click()
now+=1
rows[1].pay.click()
assert(requests==before+1 and state.data.coins==4 and state.data.upgrades.HireTeam==1)
refresh(4)
assert(not teamPreview and rows[1].label=="Unlocked")

-- A fee buys access only. Show a reachable goal and never charge for
-- the pictured helper unless the player visits Staff and chooses Hire.
for _,coins in {49,50,349,350} do
	now+=1
	state.data=bakery(11,coins)
	BakeryUI.open("Upgrades")
	local r=rows[1]
	assert(r.title=="Open hiring" and r.icon=="🧤" and r.hint:find("50 to open"))
	assert(r.hint:find("Ember costs 300 extra") and r.hint:find("350 ✨ for both"))
	if coins<350 then assert(r.hint:find("Save "..(350-coins).." more"))
	else assert(not r.hint:find("Save")) end
	local count=requests
	r.main.click()
	assert(requests==count and r.sub.Text:find("Open hiring only") and r.sub.Text:find("300 extra"))
	if coins<50 then
		assert(not r.pay and r.sub.Text:find("Save 1 more"))
		continue
	end
	assert(r.pay.Text=="Unlock 50")
	r.pay.click()
	assert(requests==count)
	now+=1
	local pay=r.pay
	pay.click()
	pay.click()
	assert(requests==count+1 and state.data.coins==coins-50 and not next(state.data.workers))
	refresh(coins-50)
	assert(rows[1].hint:find("Meet Ember") and rows[1].label=="Unlocked")
	if coins<350 then assert(rows[1].hint:find("Save "..(350-coins).." more"))
	else assert(rows[1].hint:find("hire now")) end
end
-- Existing hires must never be offered twice, even for returning players.
state.data=bakery(11,349)
state.data.workers.OvenKeeper=true
BakeryUI.open("Upgrades")
assert(rows[1].icon=="🍰" and rows[1].hint:find("Clementine costs 350 extra"))
assert(rows[1].hint:find("400 ✨ for both") and rows[1].hint:find("Save 51 more"))
refresh(400)
assert(not rows[1].hint:find("Save"))
for _,worker in Workers.List do state.data.workers[worker.id]=true end
refresh(400)
assert(rows[1].hint:find("whole team") and not rows[1].main and not rows[1].enabled)
state.data=bakery(10,700)
state.data.upgrades.HireTeam=1
BakeryUI.open("Upgrades")
assert(rows[1].label=="Level 11" and not rows[1].enabled and rows[1].hint:find("paid"))

-- Every possible returning team, with and without a paid plan.
for mask=0,63 do
	for _,coins in {0,49,50,349,350,850} do
		for _,paid in {false,true} do
			local d=bakery(11,coins)
			local eligible={}
			for i,w in Workers.List do
				if bit32.btest(mask,2^(i-1)) then d.workers[w.id]=true else table.insert(eligible,w) end
			end
			table.sort(eligible,function(a,b) return a.price<b.price end)
			if paid then d.upgrades.HireTeam=1 end
			state.data=d
			local before=requests
			BakeryUI.open("Upgrades")
			local r=rows[1]
			if #eligible==0 then assert(r.hint:find("whole team") and not r.enabled)
			else
				local w=eligible[1]
				assert(r.hint:find(w.name) and r.hint:find(tostring(w.price)))
				local target=w.price+(if paid then 0 else 50)
				if not paid then assert(r.hint:find(target.." ✨ for both") and r.icon==w.icon) end
				if target>coins then assert(r.hint:find("Save "..(target-coins).." more")) else assert(not r.hint:find("Save")) end
			end
			assert(requests==before and d.coins==coins)
		end
	end
end

-- Drive the controller at the desk on a new profile with exactly enough
-- for the fee and Ember. A rejected unlock must leave the plan in place.
do
	InputHints.kind=function() return "Gamepad" end
	local before=requests
	local send=request
	local refused=0
	request=function(action,id,quote)
		assert(action=="BuyUpgrade" and id=="HireTeam" and quote.cost==50 and quote.coins==350)
		refused+=1
	end
	now+=2
	state.data=bakery(11,350)
	BakeryUI.open("Upgrades")
	assert(GuiService.SelectedObject==rows[1].main and rows[1].main.Text=="See cost")
	rows[1].main.click()
	now+=1
	GuiService.SelectedObject=rows[1].pay
	rows[1].pay.click()
	refresh(350)
	assert(refused==1 and GuiService.SelectedObject==rows[1].main and not Workers.canHire(state.data))
	request=send
	now+=1
	rows[1].main.click()
	local fee=rows[1].pay
	GuiService.SelectedObject=fee
	now+=1
	fee.click()
	fee.click()
	assert(requests==before+1 and state.data.coins==300 and not next(state.data.workers))
	assert(GuiService.SelectedObject==rows[1].main)
	local stale=rows[0].link
	refresh(300)
	assert(GuiService.SelectedObject==rows[0].link and rows[0].link.Text=="Staff")
	rows[0].link.click()
	assert(currentPanel=="Upgrades") -- release cannot follow through
	now+=1
	stale.click()
	assert(currentPanel=="Upgrades")
	rows[0].link.click()
	local ember=rows[2]
	assert(ember.title:find("★ Ember") and ember.icon=="🧤" and rows[0].hint:find("300"))
	assert(rows[0].LayoutOrder<ember.LayoutOrder and ember.LayoutOrder<rows[1].LayoutOrder)
	assert(GuiService.SelectedObject==ember.main and ember.main.Text=="Meet")
	ember.main.click()
	assert(not ember.pay)
	now+=1
	ember.main.click()
	assert(ember.pay.Text=="Hire 300" and GuiService.SelectedObject==ember.main)
	assert(requests==before+1 and state.data.coins==300)
	local plans=rows[0].link
	render() -- identical snapshot, detached link
	now+=1
	plans.click()
	assert(currentPanel=="Workers" and GuiService.SelectedObject==rows[2].main)
	local pay=rows[2].pay
	GuiService.SelectedObject=pay
	pay.click()
	pay.click()
	assert(requests==before+2 and state.data.coins==0 and state.data.workers.OvenKeeper)
	refresh(0)
	assert(GuiService.SelectedObject==closeButton and rows[2].label=="Find")
	local find=rows[2].link
	assert(find.Size[2]>=44 and find.Selectable)
	find.click()
	assert(#found==0)
	now+=1
	local snapshot=state.data
	state.data=table.clone(snapshot)
	find.click()
	state.data=snapshot
	assert(#found==0)
	find.click()
	assert(#found==1 and found[1]=="OvenKeeper" and requests==before+2)
	refresh(0)
	find.click()
	assert(#found==1)
	assert(rows[2].LayoutOrder==ember.LayoutOrder and not rows[3].title:find("★"))
	now+=1
	rows[0].link.click()
	assert(currentPanel=="Upgrades" and GuiService.SelectedObject==rows[0].link)
	now+=1
	rows[0].link.click()
	assert(rows[3].title:find("★ Clementine") and GuiService.SelectedObject==rows[3].main)
	now+=1
	rows[3].main.click()
	assert(rows[3].sub.Text:find("Save 350") and not rows[3].pay and requests==before+2)
end

-- Each returning roster sees the same helper in both tabs. No one can
-- accidentally land on a payment, even below level 11 or with a full team.
do
	local before=requests
	for mask=0,63 do
		for _,level in {10,11} do
			for _,paid in {false,true} do
				local d=bakery(level,1000)
				if paid then d.upgrades.HireTeam=1 end
				local cheapest
				for i,w in Workers.List do
					if bit32.btest(mask,2^(i-1)) then d.workers[w.id]=true
					elseif not cheapest or w.price<Workers.List[cheapest].price then cheapest=i end
				end
				state.data=d
				BakeryUI.open("Upgrades")
				local offer=level==11 and not paid and cheapest
				assert(GuiService.SelectedObject==(if offer then rows[1].main else rows[0].link))
				BakeryUI.open("Workers")
				if paid and level==11 and cheapest then
					local lead=rows[cheapest]
					assert(lead.LayoutOrder==-1 and lead.title:find("★") and lead.main.Text=="Meet")
					assert(GuiService.SelectedObject==lead.main)
				else
					assert(GuiService.SelectedObject==rows[0].link)
				end
				assert(requests==before and d.coins==1000)
			end
		end
	end
end
