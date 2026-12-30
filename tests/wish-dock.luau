-- Run the dock control and actual reader with a lightweight button.
local function signal()
	return {Connect=function(self,callback) self.fire=callback end}
end
local button={InputBegan=signal(),Activated=signal()}
local icon,caption={},{}
local frames={}
Instance.new=function(class)
	local part={ClassName=class}
	table.insert(frames,part)
	return part
end
local function find(name)
	for _,part in frames do if part.Name==name then return part end end
	error("missing "..name)
end
local Enum={Font={},TextXAlignment={}}
UDim2.fromOffset=function(x,y) return {X=x,Y=y} end
Widgets.stroke=noop
Widgets.label=function(parent,text,_,props)
	local label=Instance.new("TextLabel")
	label.Parent,label.Text,label.Name=parent,text,props.Name
	return label
end
Palette.Leaf,Palette.Maroon="green","red"
--[[Dock]]
bindWishDock(button,icon,caption)
local envelope,seal,check=find("Letter"),find("Wax"),find("Ready")
assert(envelope.Size.X==30 and envelope.Position.X==8 and check.Parent==seal)
assert(find("LeftFold").Rotation==-find("RightFold").Rotation)
local function press()
	local input={}
	button.InputBegan.fire(input)
	return function() button.Activated.fire(input) end
end
local function tap() press()() end
local function reset()
	currentPanel,reading,markedWish=nil,nil,nil
	now+=1
	refresh()
end
local opens,closes=0,0
BakeryUI.open=function(page)
	assert(page=="Wishes")
	opens+=1
	currentPanel=page
	refresh()
end
BakeryUI.close=function()
	closes+=1
	reset()
end
local bread,tart="CountryBread","StrawberryTart"
local function order(recipe,amount)
	local w=letter()
	w.recipeId,w.amount=recipe,amount
	return w
end
local wren=order(bread,1)
local many=order(bread,3)
local fruit=order(tart,1)
data={goods={},enchanted={},showcase={},stats={sold=0,earned=0,wishes=0},coins=0,
	ingredients={},pot={},upgrades={},ovens={},recipes={[bread]=true,[tart]=true},
	wishes={many,fruit,wren},tutorialDone=true,tartStyle="Ring"}
reset()
assert(caption.Text=="Wishes" and icon.Visible and not envelope.Visible)
data.stats.sold=1
data.tutorialDone=false
refresh()
assert(caption.Text=="Wishes")
data.tutorialDone=true
refresh()
assert(caption.Text=="Read" and not icon.Visible and not check.Visible and envelope.Visible)
assert(seal.BackgroundColor3=="red" and Ingredients.BasketFor(data,Recipes.ById[bread]).gift)
local keepSent,keepPassed=sent,passed
tap()
tap()
assert(opens==1 and closes==0 and reading==Wishes.key(wren))
assert(rows[0].button.Text=="Keep" and rows[1].button.Text=="To pot" and rows[3].button.Text=="Pass")
rows[3].click()
assert(passed==keepPassed and data.coins==0 and not next(data.ingredients))
rows[0].click()
assert(reading==Wishes.key(wren) and opens==1)
now+=1
rows[0].click()
assert(not reading and rows[-4].button.Name=="Letter_Trip_"..Wishes.key(wren))
now+=1
tap()
assert(closes==1 and caption.Text=="Read")
local previousOpens=opens -- Keep reopens the list.
-- Never send a child to plant crops or to a paid recipe they cannot afford.
data.wishes={many,fruit}
data.coins=20
refresh()
assert(caption.Text=="Wishes")
data.ingredients.Strawberries=2
data.coins=8
refresh()
assert(caption.Text=="Wishes")
data.coins=9
refresh()
assert(caption.Text=="Read")
data.recipes[tart]=nil
refresh()
assert(caption.Text=="Wishes")
data.recipes[tart]=true
data.wishes={fruit,wren}
assert(wishSuggestion(data,true)==2) -- seven for a loaf beats nine for the tart
data.pot={choice=tart,added={Butter=1,Sugar=1,Flour=1}}
assert(wishSuggestion(data,true)==1)
data.pot.recipeId=bread
refresh()
assert(caption.Text=="Wishes")
data.pot={}
data.ovens["1"]={recipeId=bread,readyAt=now+1}
refresh()
assert(caption.Text=="Wishes")
-- Prefer the ordinary treat. A visitor can buy it between press and release.
data.enchanted[tart]=1
data.showcase["1:1"]={recipeId=bread}
refresh()
assert(envelope.Visible and check.Visible and caption.Text=="Ready!" and seal.BackgroundColor3=="green")
assert(wishSuggestion(data,true)==2)
local release=press()
data.showcase={}
refresh()
assert(wishSuggestion(data,true)==1)
release()
assert(opens==previousOpens)
-- Even a replacement letter for the same amount gets a new key.
local replacement=order(tart,1)
release=press()
data.wishes[1]=replacement
refresh()
release()
assert(opens==previousOpens)
tap()
assert(reading==Wishes.key(replacement) and box.magic==1 and rows[1].hint:find("enchanted"))
rows[1].click()
assert(sent==keepSent and passed==keepPassed and data.enchanted[tart]==1 and data.coins==9)
assert(data.stats.wishes==0 and data.stats.sold==1)
-- No suggestion inside a station. A ready kitchen row pins exactly its match.
data.ovens={}
data.goods[bread]=1
reset()
currentPanel="Pot"
refresh()
assert(caption.Text=="Wishes" and rows[-1].title=="Wish ready!")
local stale=rows[-1].click
refresh()
stale()
assert(opens==previousOpens+1)
rows[-1].click()
assert(markedWish==Wishes.key(wren) and rows[-4].button.Name:find("Letter_Send_"..markedWish.."_",1,true))
assert(sent==keepSent and passed==keepPassed and data.goods[bread]==1)
reset()
data.wishes={many}
refresh()
tap()
assert(currentPanel=="Wishes" and not reading and rows[1].button.Text=="To pot")
