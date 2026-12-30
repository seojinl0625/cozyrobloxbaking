-- The displayed register and actual checkout share prices. Cases, wishes
-- and magic treats all stay independent of an extras sale.
local function billFor(extras) return Upgrades.shopSale(data,Recipes.List,extras) end
local bread,tart="CountryBread","StrawberryTart"
local function letter(n) return {recipeId=bread,amount=n} end
local displayed={recipeId=bread}
local function restock()
	data={goods={[bread]=5,[tart]=1},enchanted={[bread]=2},coins=30,upgrades={},
		stats={earned=20,sold=3},showcase={["1:1"]=displayed},wishes={letter(1),letter(2)},recipes={}}
	state.data=data
end
restock()
local extras,all=billFor(true),billFor(false)
assert(extras.total==58 and extras.count==3 and extras.forWishes==3 and extras.magic==2)
assert(all.total==184 and all.count==8 and all.quote~=extras.quote)
assert(not actions.SellAll(player,data,extras.quote) and not actions.SellExtras(player,data,all.quote))
assert(not actions.SellExtras(player,data,nil) and not actions.SellAll(player,data,{}))
night=true
assert(not actions.SellExtras(player,data,extras.quote) and not actions.SellAll(player,data,all.quote))
night=false
data.wishes[1].amount=2
assert(not actions.SellExtras(player,data,extras.quote) and not actions.SellAll(player,data,all.quote))
data.wishes[1].amount=1
data.upgrades.Display=2
assert(not actions.SellExtras(player,data,extras.quote))
assert(billFor(true).total==70)
data.upgrades.Display=nil
data.goods[tart]=nil
assert(not actions.SellExtras(player,data,extras.quote))
assert(data.coins==30 and data.stats.sold==3 and data.stats.earned==20 and data.goods[bread]==5)
-- Equal totals, equal counts, different treats.
data.goods={Macarons=1,[tart]=2}
local first=billFor(true)
data.goods={RedBeanMochi=3}
local second=billFor(true)
assert(first.total==second.total and first.count==second.count and first.quote~=second.quote)
assert(not actions.SellExtras(player,data,first.quote))

for loose=0,7 do
	for wishA=1,3 do
		for wishB=1,3 do
			for magic=0,2 do
				restock()
				data.goods={[bread]=loose}
				data.enchanted[bread]=magic
				data.wishes={letter(wishA),letter(wishB)}
				data.upgrades={Display=1,Decor=2}
				local sale=billFor(true)
				local n=math.max(0,loose-wishA-wishB)
				assert(sale.count==n and sale.total==n*17)
				assert(actions.SellExtras(player,data,sale.quote)==(n>0))
				assert(data.goods[bread]==loose-n and data.enchanted[bread]==magic)
				assert(data.coins==30+17*n and data.stats.earned==20+17*n and data.stats.sold==3+n)
				assert(data.showcase["1:1"]==displayed and #data.wishes==2)
				data.goods[bread]=loose
				assert(not actions.SellExtras(player,data,sale.quote))
			end
		end
	end
end

-- Real row callbacks with a simulated snapshot refresh and day/night switch.
restock()
local function redraw()
	for _,row in rows do row.Parent=nil end
	rows={}
	renderers.Display()
end
BakeryUI.open=function(panel) assert(panel=="Display") redraw() end
local calls=0
request=function(action,quote)
	local success,msg=actions[action](player,data,quote)
	assert(success and msg:find("Sold"))
	calls+=1
end
now+=2
redraw()
assert(rows[981].enabled and rows[981].title:find("58") and rows[981].details:find("3 for wishes"))
local old=rows[981].click
night=true
assert(watchKey()=="night")
old()
redraw()
assert(not rows[981].enabled and not rows[1000].enabled and calls==0)
night=false
assert(watchKey()=="day")
redraw()
old()
assert(calls==0)
rows["Sell extras"].click()
rows["Sell extras"].click()
rows["Check all"].click()
assert(calls==1 and not saleDraft and data.coins==88 and data.goods[bread]==3 and not data.goods[tart])
assert(data.enchanted[bread]==2 and data.showcase["1:1"]==displayed)
redraw()
assert(not rows[981].enabled and rows[981].title=="No extras yet")
now+=1
rows["Check all"].click()
assert(rows[0].label=="Back" and rows[1].title:find("Country Bread") and rows[2].title:find("Enchanted"))
assert(rows[3].title:find("126") and rows[3].label=="Sell all")
local stale=rows[3].click
stale()
assert(calls==1)
rows.Back.click()
now+=1
stale()
assert(calls==1 and not saleDraft)
rows["Check all"].click()
local changed=rows["Sell all"].click
data.goods[bread]=2 -- helper moved a loaf
redraw()
assert(rows[0].title=="Your shop changed" and not rows["Sell all"])
now+=1
changed()
assert(calls==1)
rows.Back.click()
now+=1
rows["Check all"].click()
now+=1
local confirm=rows["Sell all"].click
confirm()
confirm()
assert(calls==2 and not saleDraft and not next(data.goods) and not next(data.enchanted))
assert(data.coins==200 and data.stats.sold==10 and data.stats.earned==190 and data.showcase["1:1"]==displayed)
