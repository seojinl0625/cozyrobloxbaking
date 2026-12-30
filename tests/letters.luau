-- Run the ordinary list and the letter reader through the production renderer.
Widgets.ticket=noop
local sent,passed,potKey=0,0,nil
local function travelForRecipe(where,recipe,key)
	assert(where=="Pot" and recipe=="CountryBread")
	potKey=key
end
request=function(action,i,expected)
	assert(actions[action](nil,data,i,expected))
	if action=="GrantWish" then sent+=1 else assert(action=="DeclineWish") passed+=1 end
end
function Widgets.rowButton(row,label,enabled,click)
	assert(label=="Read")
	row.read={click=click,Selectable=enabled}
	return row.read
end
local box=nil
function Widgets.packingBox(_,picture,n,magic,count,key,pack)
	box={name=picture.name,n=n,magic=magic,count=count,key=key,pack=pack}
end
--[[Reader]]
local function refresh()
	state={data=data,wishKeys=Wishes.keys(data)}
	box,shown=nil,nil
	render()
end
BakeryUI.open=function(page)
	assert(page=="Wishes")
	refresh()
end
local function letter()
	return {recipeId="CountryBread",customerId="Wren",amount=3,reward=79,reason="for tea"}
end
closeButton.IsDescendantOf=function() return false end
closeButton.IsA=function() return true end
currentPanel="Wishes"
local first,second=letter(),letter()
local a,b=Wishes.key(first),Wishes.key(second)
data={goods={CountryBread=1},enchanted={CountryBread=1},showcase={["1:1"]={recipeId="CountryBread"}},
	wishes={first,second},stats={sold=1,earned=0,wishes=0},coins=10,breadStyle="Wheat",recipes={CountryBread=true},upgrades={}}
refresh()
assert(rows[1].read.Name=="Letter_Read_"..a and rows[3].read.Name=="Letter_Read_"..b)
assert(rows[3].button.Name:find("Letter_Send_"..b.."_",1,true))
local oldGive=rows[3].click
rows[3].read.click()
assert(reading==b and rows[0].button.Text=="Keep" and rows[3].button.Text=="Pass")
assert(rows[1].button.Text=="Check gold" and rows[1].hint:find("1 from case") and rows[1].hint:find("Uses 1 enchanted"))
rows[3].click()
rows[1].click()
assert(passed==0 and sent==0 and box.count==0 and box.magic==1 and box.name=="Wheat")
assert(box.pack(1) and box.pack(2) and packed==2)
local stale=box.pack
now+=1
oldGive()
assert(sent==0)
refresh()
assert(box.key==b and box.count==2 and not stale(3))
-- The reader follows the exact letter when another entry goes away.
table.remove(data.wishes,1)
refresh()
assert(box.key==b and box.count==2 and box.pack(3))
assert(data.coins==10 and data.goods.CountryBread==1 and data.enchanted.CountryBread==1)
local stalePass=rows[3].click
local oldPack=box.pack
local before=rows[1].click
GuiService.SelectedObject=rows[1].button
now+=1
data.showcase={}
refresh()
assert(not box and packed==0 and rows[1].button.Text=="To pot")
assert(GuiService.SelectedObject==rows[0].button and not oldPack(0))
rows[3].click() -- Pass has moved up under the box
now+=1
stalePass()
before()
assert(sent==0 and passed==0)
rows[1].click()
assert(potKey==b)
rows[0].click()
assert(not reading and data.wishes[1]==second)
now+=1
data.goods.CountryBread=2
refresh()
rows[1].read.click()
assert(box.count==0)
now+=1
local give=rows[1].click
give()
give()
assert(sent==0 and rows[1].button.Text=="Give gold" and rows[1].hint:find("1 gold from bag"))
rows[1].click()
assert(sent==0)
now+=1
rows[1].click()
rows[1].click()
assert(sent==1 and data.coins==89 and not next(data.goods) and not next(data.enchanted))
refresh()
assert(not reading and not box)
-- Keep the pinned wish and preserve access when model previews are missing.
data.wishes={first,letter()}
data.goods.CountryBread=3
loaded=false
markedWish=a
refresh()
now+=1
rows[-4].read.click()
assert(reading==a and not box and not shown and rows[1].button.Text=="Give 3")
rows[0].click()
assert(markedWish==a and rows[-4] and not reading)
now+=1
rows[-4].read.click()
local pass=rows[3].click
pass()
assert(passed==0)
now+=1
pass()
pass()
assert(passed==1 and data.goods.CountryBread==3 and data.coins==89 and data.stats.wishes==1)
refresh()
assert(reading==nil and not table.find(state.wishKeys,a))
now+=1
pass()
assert(passed==1)
-- A visitor can take an ordinary loaf while the same letter remains
-- ready with gold. Keep the focus safe and reset only the changed box.
do
	local w=letter()
	w.amount=1
	local key=Wishes.key(w)
	data.wishes={w}
	data.goods={}
	data.showcase={["1:1"]={recipeId="CountryBread"},["1:2"]={recipeId="CountryBread",enchanted=true}}
	loaded=true
	markedWish=nil
	showLetter(key)
	assert(box.pack(1))
	data.coins+=1
	refresh()
	assert(box.count==1)
	data.coins-=1
	local old=rows[1].click
	GuiService.SelectedObject=rows[1].button
	data.showcase["1:1"]=nil
	refresh()
	assert(box.count==0 and box.magic==1 and GuiService.SelectedObject==rows[0].button)
	rows[1].click()
	assert(not goldCheck)
	now+=1
	old()
	rows[1].click()
	assert(goldCheck and rows[1].hint=="1 gold from case" and sent==1)
	local staleGold=rows[1].click
	GuiService.SelectedObject=rows[1].button
	data.showcase["1:1"],data.showcase["1:2"]=data.showcase["1:2"],nil
	refresh()
	assert(not goldCheck and GuiService.SelectedObject==rows[0].button)
	now+=1
	staleGold()
	rows[0].click()
	now+=1
	rows[1].click()
	assert(goldCheck and goldCheck.fromList)
	rows[0].click()
	assert(not reading and not goldCheck and data.showcase["1:1"])
	now+=1
	loaded=false
	rows[1].click()
	assert(goldCheck and not box and rows[1].button.Text=="Give gold")
	local late=rows[1].click
	data.showcase={}
	refresh()
	now+=1
	late()
	assert(not goldCheck and sent==1 and rows[1].button.Text=="To pot")
	rows[0].click()
end

-- Each recipe keeps its actual preview, including selected designs.
loaded=true
for _,recipe in Recipes.List do
	local w=letter()
	w.recipeId=recipe.id
	data.tartStyle="Flower"
	data.wishes={w}
	data.goods={[recipe.id]=3}
	markedWish=nil
	refresh()
	now+=1
	rows[1].read.click()
	assert(box and box.n==3 and box.magic==0)
	assert(box.name==(if recipe.id=="CountryBread" then "Wheat" elseif recipe.id=="StrawberryTart" then "Flower" else recipe.id))
	rows[0].click()
end

-- The first Wren letter gets a deliberate second choice, even if the
-- mailbox already contains a similar request. No new server actions.
do
	local original,copy=letter(),letter()
	original.amount,copy.amount=1,1
	local key=Wishes.key(original)
	data.wishes={original,copy}
	data.stats.wishes=0
	data.goods,data.enchanted,data.showcase={},{},{}
	local oldSent,oldPassed,coins=sent,passed,data.coins
	refresh()
	local function confirm()
		showLetter(key)
		now+=1
		local firstTap=rows[3].click
		firstTap()
		firstTap()
		assert(passCheck and rows[0].button.Name=="Letter_Keep_"..key and rows[1].button.Text=="Pass now")
		local approve=rows[1].click
		approve()
		assert(passed==oldPassed and sent==oldSent)
		now+=1
		return approve
	end
	local stale=confirm()
	rows[0].click()
	stale()
	assert(not passCheck and reading==key and rows[1].button.Text=="To pot")
	stale=confirm()
	data.goods.CountryBread=1
	refresh()
	stale()
	assert(not passCheck and rows[1].button.Text=="Give 1" and passed==oldPassed)
	stale=confirm()
	data.wishes[1]=table.clone(original)
	refresh()
	stale()
	assert(not reading and not passCheck and passed==oldPassed)
	data.wishes={original,copy}
	refresh()
	local approve=confirm()
	approve()
	approve()
	assert(passed==oldPassed+1 and sent==oldSent and data.wishes[1]==copy)
	assert(data.goods.CountryBread==1 and data.coins==coins and data.stats.wishes==0)
	refresh()
	assert(not passCheck and not reading)
end
