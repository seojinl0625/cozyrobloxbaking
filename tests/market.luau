-- The real market catalog and handlers, with deterministic stand-ins for Roblox
-- Random, tagged counters and the server clock. Exercise price changes across cycles.
local Random={new=function(seed)
	local function roll()
		seed=seed*16807%2147483647
		return seed/2147483647
	end
	return {NextNumber=function(_,lo,hi) return (lo or 0)+roll()*((hi or 1)-(lo or 0)) end,
		NextInteger=function(_,lo,hi) return lo+math.floor(roll()*(hi-lo+1)) end}
end}
--[[Stock]]
local Ingredients=(function() --[[Ingredients]] end)()
local Color3={fromRGB=function() return {} end}
local Recipes=(function() --[[Recipes]] end)()
local epoch,scans=2401,0
local function serverNow() return epoch end
local Workspace={GetServerTimeNow=serverNow}
local counters={}
local CollectionService={GetTagged=function(_,tag)
	assert(tag==Constants.StallTag)
	scans+=1
	return counters
end}
local function part(id)
	return {StallId=id,BakeryStation="Stall",
		IsA=function(_,kind) return kind=="BasePart" end,
		IsDescendantOf=function(self,world) return world==Workspace and not self.detached end,
		GetAttribute=function(self,key) return self[key] end}
end
-- Luau-web vectors do not implement Roblox's Magnitude property.
local function pos(x)
	return setmetatable({x=x},{__sub=function(a,b) return {Magnitude=math.abs(a.x-b.x)} end})
end
for i,s in Market.Stalls do
	local p=part(s.id)
	p.Position=pos(40*i)
	table.insert(counters,p)
end
local root=part(nil)
root.Position=pos(0)
local shopper={Character={FindFirstChild=function() return root end}}
local Players={LocalPlayer=shopper}
local watchKey,lastKey,flipAt
local function live(_,fn) assert(fn():find("New stock")) end
local function flipsAt(t) flipAt=math.min(flipAt or math.huge,t) end
--[[BuyMarket]]
local ticket,travelForRecipe
--[[MarketPanel]]
do
	local d={pot={},ovens={},recipes={StrawberryTart=true},upgrades={},garden={},
		stats={},coins=5000,owned={},decor={},ingredients={},market={cycle=3,bought={old=1}}}
	local previous,send,device=state.data,request,InputHints.kind
	state.data=d
	local calls,found,alerts=0,nil,0
	BakeryUI.findStall=function(s) found=s.id end
	BakeryUI.toast=function() alerts+=1 end
	request=function(action,id,quote)
		assert(action=="BuyMarket" and actions.BuyMarket(shopper,d,id,quote))
		calls+=1
	end
	local trip,walks=nil,0
	local packed={recipeId="CountryBread",wishKey=42}
	ticket=packed
	travelForRecipe=function(id,recipe)
		assert(not recipe)
		trip=id
		walks+=1
		pausePurchases()
		return true
	end
	local function quote(offer)
		local cycle=Market.cycle(epoch)
		return {id=offer.key,cost=offer.price,coins=d.coins,cycle=cycle,amount=offer.amount,
			bought=if d.market.cycle==cycle then d.market.bought[offer.key] or 0 else 0}
	end
	local function buy(offer,q)
		return actions.BuyMarket(shopper,d,offer.stallId,q)
	end
	BakeryUI.openMarket("Fruit")
	local stale=rows[1]
	assert(stale.link.Text=="To pot" and ticket==packed)
	stale.click()
	assert(walks==0)
	now+=1
	GuiService.SelectedObject=stale.link
	d.pot.recipeId="CountryBread"
	render()
	assert(GuiService.SelectedObject==rows[1].link and rows[1].link.Text=="To oven")
	stale.click()
	assert(walks==0)
	rows[1].click()
	rows[1].click()
	assert(walks==1 and trip=="Oven" and calls==0)
	d.pot.recipeId=nil
	now+=1
	BakeryUI.open("Market")
	state.data=table.clone(d)
	rows[1].click()
	assert(walks==1)
	state.data=d
	rows[1].click()
	assert(walks==2 and trip=="Pot" and ticket==packed and calls==0 and d.coins==5000)
	now+=1
	assert(rows[2].link.Text=="Find" and not rows[3].enabled)
	rows[2].link.click()
	assert(found=="Fruit" and calls==0)
	local before=scans
	assert(watchKey()=="" and scans==before+1)
	for i,counter in counters do
		root.Position=pos(i*40+12)
		BakeryUI.openMarket(counter.StallId)
		assert(watchKey()==counter.StallId and rows[3].main.Text=="See cost")
		assert(flipAt==2640)
		for _,key in {"Hidden","Owner","detached"} do
			counter[key]=true
			assert(watchKey()=="")
			counter[key]=nil
		end
	end
	root.Position=pos(40)
	local function fruit(cycle)
		for _,o in Market.stock(cycle).Fruit do if o.kind=="Ingredient" then return o end end
	end
	local offer=fruit(10)
	local q=quote(offer)
	for k in q do
		local bad=table.clone(q)
		bad[k]=nil
		assert(not buy(offer,bad))
	end
	assert(not buy(offer,offer.key) and not buy(offer,nil))
	local nextCycle
	for cycle=11,60 do
		for _,o in Market.stock(cycle).Fruit do
			if o.key==offer.key and o.price~=offer.price then nextCycle=cycle break end
		end
		if nextCycle then break end
	end
	epoch=nextCycle*240
	assert(not buy(offer,q) and d.market.cycle==3 and d.market.bought.old==1)
	epoch=2401
	local function openPrice()
		BakeryUI.openMarket("Fruit")
		local row
		for _,v in rows do if v.main and v.main.Name=="Plan_Market_10_"..offer.key then row=v end end
		assert(row)
		now+=1
		GuiService.SelectedObject=row.main
		row.main.click()
		assert(row.main.Text=="Back" and GuiService.SelectedObject==row.main)
		return row
	end
	d.coins=offer.price-1
	local r=openPrice()
	assert(not r.pay and r.sub.Text:find("Save 1 more"))
	d.coins=q.coins
	r=openPrice()
	local cancel=r.pay
	cancel.click()
	r.main.click()
	now+=1
	cancel.click()
	assert(cancel.dead and calls==0)
	r=openPrice()
	GuiService.SelectedObject=r.pay
	render()
	assert(GuiService.SelectedObject.Name=="Plan_Market_10_"..offer.key)
	now+=1
	r.pay.click()
	r=openPrice()
	now+=1
	root.Position=pos(52.01)
	r.pay.click()
	assert(not buy(offer,q) and alerts==1)
	root.Position=pos(52)
	r=openPrice()
	epoch=2640
	now+=1
	r.pay.click()
	assert(calls==0 and alerts==2)
	epoch=2401
	r=openPrice()
	now+=1
	d.coins+=1
	r.pay.click()
	assert(not buy(offer,q) and calls==0)
	d.coins=q.coins
	r=openPrice()
	assert(r.pay.Text=="Buy "..offer.price and r.sub.Text:find((d.coins-offer.price).." ✨ left"))
	now+=1
	r.pay.click()
	now+=1
	r.pay.click()
	assert(calls==1 and d.ingredients[offer.id]==offer.amount and d.coins==q.coins-offer.price)
	d.coins=q.coins
	assert(not buy(offer,q))
	for i=2,offer.limit do assert(buy(offer,quote(offer))) end
	assert(not buy(offer,quote(offer)) and d.ingredients[offer.id]==offer.limit*offer.amount)
	root.Position=pos(80)
	local decorations=Market.stock(10).Flowers
	local first,second=decorations[1],decorations[2]
	local ok,msg=buy(first,quote(first))
	assert(ok and msg:find("on display") and d.decor[1]==first.id)
	for i=2,Decor.Spots do d.decor[i]="other"..i end
	ok,msg=buy(second,quote(second))
	assert(ok and msg:find("Furnish") and d.owned[second.id] and not table.find(d.decor,second.id))
	epoch=2641
	assert(not buy(first,quote(first)))
	-- A tray can finish before the next timer repaint. An old detached
	-- button cannot send the player anywhere once the panel redraws.
	root.Position=pos(40)
	d.ovens={["1"]={recipeId="CountryBread",readyAt=epoch+12},
		["2"]={recipeId="StrawberryTart",readyAt=epoch+4}}
	flipAt=nil
	BakeryUI.openMarket("Fruit")
	now+=1
	local prior=rows[1]
	assert(prior.link.Text=="To pot" and flipAt==epoch+4)
	GuiService.SelectedObject=prior.link
	epoch+=4
	prior.click()
	assert(trip=="Oven" and walks==3)
	now+=1
	render()
	prior.click()
	assert(walks==3 and rows[1].hint:find("tray") and GuiService.SelectedObject==rows[1].link)
	d.pot={recipeId="CountryBread",readyAt=epoch+2}
	render()
	assert(rows[1].hint:find("tray"))
	d.ovens["2"]=nil
	flipAt=nil
	render()
	assert(rows[1].hint:find("Mixing") and flipAt==epoch+2)
	epoch+=2
	render()
	assert(rows[1].hint:find("batter") and rows[1].link.Text=="To oven")
	d.ovens={}
	d.pot={}
	packed.recipeId="StrawberryTart"
	d.ingredients={Sugar=1,Butter=1}
	d.coins=5
	render()
	assert(rows[1].link.Text=="To pot")
	d.pot={choice="StrawberryTart",added={Flour=1,Strawberries=1}}
	render()
	assert(rows[1].link.Text=="To pot")
	d.coins=6
	render()
	assert(rows[1].link.Text=="Garden" and rows[1].hint:find("Grow"))
	d.coins=0
	d.garden["1"]={cropId="Strawberries"}
	render()
	assert(rows[1].hint:find("Check") and rows[1].link.Text=="Garden")
	rows[1].click()
	assert(trip=="Garden" and walks==4 and ticket==packed and d.coins==0)
	d.coins=100
	for cycle=12,60 do
		epoch=cycle*240
		for _,pack in Market.stock(cycle).Fruit do
			if pack.id=="Strawberries" then assert(buy(pack,quote(pack))) break end
		end
		if d.ingredients.Strawberries then break end
	end
	now+=1
	render()
	assert(d.ingredients.Strawberries and rows[1].link.Text=="To pot")
	assert(GuiService.SelectedObject==rows[1].link and ticket.wishKey==42)
	state.data,request,InputHints.kind=previous,send,device
	GuiService.SelectedObject=nil
	now+=1
end
