-- A parcel may combine loose treats and specific occupied case slots.
-- Use real wishes, actual server actions and the same plan the player sees.
local function loaf(magic)
	return {recipeId="CountryBread",enchanted=magic or nil}
end
local function letter(n)
	return {customerId="Wren",recipeId="CountryBread",reason="for tea",amount=n,reward=29}
end
local function fresh(n)
	return {goods={},enchanted={},showcase={},upgrades={},coins=0,recipes={CountryBread=true},
		stats={sold=0,earned=0,wishes=0},wishes={letter(n)},tutorialDone=true,pot={},ovens={}}
end
local function choice(profile,displayed,enchanted)
	local w=profile.wishes[1]
	local parcel=Upgrades.wishParcel(profile,w.recipeId,w.amount)
	assert(displayed==#parcel.slots and enchanted==parcel.enchanted)
	return {key=Wishes.key(w),quote=Upgrades.parcelQuote(parcel)}
end
local function inventoryMatrix()
	for n=1,3 do
		for stock=0,255 do
			local a,b,c,d=stock%4,(stock//4)%4,(stock//16)%4,stock//64
			local profile=fresh(n)
			profile.upgrades={Showcases=1,ShowcaseShelves=2}
			profile.goods.CountryBread=a
			profile.enchanted.CountryBread=c
			for i=1,b do profile.showcase["2:"..(i+5)]=loaf(false) end
			for i=1,d do profile.showcase["1:"..i]=loaf(true) end
			local spare={recipeId="StrawberryTart"}
			profile.showcase["1:4"]=spare
			local plan=Upgrades.wishParcel(profile,"CountryBread",n)
			local count=math.min(n,a+b+c+d)
			local ordinary=math.min(count,a+b)
			local loose=math.min(a,ordinary)
			local magic=math.min(c,count-ordinary)
			assert(plan.packed==count and plan.plain==loose and plan.magic==magic)
			assert(plan.enchanted==count-ordinary and #plan.slots==count-loose-magic)
			local expected=choice(profile,#plan.slots,plan.enchanted)
			local ok,msg=actions.GrantWish(nil,profile,1,expected)
			assert(ok==(count==n))
			if ok then
				assert(msg:find("Granny Wren") and msg:find("+29",1,true))
				assert(not actions.GrantWish(nil,profile,1,expected))
			end
			local paid=if ok then 29 else 0
			assert(profile.coins==paid and profile.stats.earned==paid and profile.stats.sold==0)
			assert(profile.stats.wishes==(if ok then 1 else 0))
			assert((profile.goods.CountryBread or 0)==a-(if ok then loose else 0))
			assert((profile.enchanted.CountryBread or 0)==c-(if ok then magic else 0))
			assert(profile.showcase["1:4"]==spare)
			for i=1,b do assert((profile.showcase["2:"..(i+5)]==nil)==(ok and i<=ordinary-loose)) end
			for i=1,d do assert((profile.showcase["1:"..i]==nil)==(ok and i<=count-ordinary-magic)) end
		end
	end
end
inventoryMatrix()

-- A saved but locked slot must not count, even if it contains a matching loaf.
data=fresh(2)
data.showcase={["2:1"]=loaf(false),["1:5"]=loaf(false),["1:2"]=loaf(true)}
data.goods.CountryBread=1
state.data=data
state.wishKeys=Wishes.keys(data)
ticket={recipeId="CountryBread",wishKey=state.wishKeys[1]}
markedWish=nil
local slipRow=slip()
assert(slipRow.label=="Wishes" and frameCount("WaxSeal")==2)
kitchenNext(true)
assert(rows[-1].label=="Wishes")
renderers.Wishes()
assert(rows[1].label=="Check gold" and rows[1].hint:find("1 from case") and rows[1].hint:find("Uses 1 enchanted"))
now+=1
rows[1].click()
renderers.Wishes()
assert(rows[1].label=="Give gold" and rows[1].hint:find("1 gold from case"))
rows[1].click()
assert(data.stats.wishes==0 and data.coins==0)
now+=1
rows[1].click()
renderers.Wishes()
assert(data.stats.wishes==1 and data.coins==29 and data.showcase["2:1"] and data.showcase["1:5"])
assert(not data.showcase["1:2"] and not data.goods.CountryBread)

-- A helper stocks a loaf between reading the letter and pressing Give.
local moved=fresh(1)
moved.goods.CountryBread=1
local oldChoice=choice(moved,0,0)
assert(actions.StockCase(nil,moved,1))
assert(not actions.GrantWish(nil,moved,1,oldChoice))
assert(not actions.GrantWish(nil,moved,1,{key=oldChoice.key}))
assert(moved.coins==0 and moved.showcase["1:1"])
assert(actions.GrantWish(nil,moved,1,choice(moved,1,0)))

-- Same counts and reward, but the case or the gold source changed.
do
	local d=fresh(2)
	d.goods.CountryBread=1
	d.showcase["1:1"]=loaf(true)
	local original=choice(d,1,1)
	d.showcase["1:2"],d.showcase["1:1"]=d.showcase["1:1"],nil
	assert(not actions.GrantWish(nil,d,1,original))
	local shifted=choice(d,1,1)
	d.goods.CountryBread=nil
	d.enchanted.CountryBread=1
	d.showcase["1:2"]=loaf(false)
	assert(not actions.GrantWish(nil,d,1,shifted))
	assert(not actions.GrantWish(nil,d,1,{key=original.key,quote=false}))
	assert(d.enchanted.CountryBread==1 and d.showcase["1:2"] and d.coins==0 and d.stats.wishes==0)
	assert(actions.GrantWish(nil,d,1,choice(d,1,1)))
	assert(d.coins==29 and not next(d.showcase) and not next(d.enchanted))
end

-- Run the real visitor peek in both possible orders with the real Give action.
local function compete(wishFirst)
	local profile=fresh(1)
	profile.showcase["1:1"]=loaf(false)
	local expected=choice(profile,1,0)
	local PlayerData={get=function() return profile end, changed=function() end}
	local Shop={comfort=function() return 0 end}
	local function noop() end
	local say,coinPop,carry,walk,face,clearBubble=noop,noop,noop,noop,noop,noop
	local function bubble() return {},{} end
	local showOrder=noop
	local rng={NextInteger=function() return 1 end}
	local Showcase={Cases={{position=0}},standPosition=function() return 0 end}
	local SPOTS={0}
	local origin=setmetatable({},{__mul=function() return {Position=0} end})
	local CFrame={new=function() return origin end}
	local task={wait=function()
		if wishFirst then assert(actions.GrantWish(nil,profile,1,expected)) end
	end}
	--[[Checkout]]
	local shopper={visitor=PIP,player={},spot=1,recipeId="CountryBread"}
	local visit={reserved={}}
	assert(browseShowcases(shopper,origin,visit)==not wishFirst)
	assert(not next(visit.reserved) and not next(profile.showcase))
	if wishFirst then
		assert(profile.coins==29 and profile.stats.wishes==1 and profile.stats.sold==0)
	else
		assert(profile.coins==18 and profile.stats.wishes==0 and profile.stats.sold==1)
		profile.showcase["1:1"]=loaf(true)
		assert(not actions.GrantWish(nil,profile,1,expected))
		assert(profile.showcase["1:1"].enchanted and profile.coins==18 and profile.stats.wishes==0)
	end
end
compete(true)
compete(false)

-- Each reply box is built inside its card, with no external models or textures.
local function checkBox()
	local parts={}
	local Instance={new=function(kind)
		local obj={kind=kind}
		table.insert(parts,obj)
		return obj
	end}
	local Vector3={new=function(x,y,z) return {x,y,z} end}
	local CFrame={new=function() return 1 end, Angles=function() return 1 end,lookAt=function() return 1 end}
	local Enum={Material={SmoothPlastic=1},PartType={Ball=2,Cylinder=3}}
	--[[GiftBox]]
	local card={}
	Widgets.giftBox(card)
	local view=parts[1]
	assert(view.Parent==card and view.CurrentCamera==parts[2] and parts[2].Parent==view)
	local names={}
	for _,part in parts do
		if part.kind=="Part" then
			assert(part.Parent==view and part.Anchored and not part.CanCollide)
			for _,dimension in part.Size do assert(dimension>0) end
			names[part.Name]=(names[part.Name] or 0)+1
		end
	end
	assert(names.Bow==2 and names.Wrap==4 and names.Lid==1 and names.Wax==1)
end
checkBox()
