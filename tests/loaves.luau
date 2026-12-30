-- Use the hearth models, the real preview publishers, cases and held tools.
local baseNew=Instance.new
Instance.new=function(class)
	local obj=baseNew(class)
	function obj:FindFirstChild(k)
		for _,v in self.children do if not v.dead and v.Name==k then return v end end
	end
	function obj:IsA(k) return k==class or (k=="BasePart" and class=="Part") end
	function obj:GetChildren() return self.children end
	function obj:GetDescendants()
		local list={}
		for _,child in self.children do
			if not child.dead then
				table.insert(list,child)
				for _,v in child:GetDescendants() do table.insert(list,v) end
			end
		end
		return list
	end
	return obj
end
local function countParts(model,name)
	local n=0
	for _,v in model:GetDescendants() do if v.Name==name then n+=1 end end
	return n
end
local marks={Classic=3,Wheat=7,Sun=9}
d.ovens["1"]={recipeId="CountryBread",readyAt=now+12}
for _,left in {12,6,0} do
	now=d.ovens["1"].readyAt-left
	for _,style in Recipes.BreadStyles do
		local old=kit.bakeModel
		d.breadStyle=style
		local model=refresh()
		assert(not old or old.dead)
		assert(countParts(model,if left==0 then "OpenCrumb" else "Score")==marks[style])
		if style=="Wheat" then
			-- The tip is the last cut in both builders. It must stay on
			-- the same side of the peel when the finished model appears.
			local tip=if left==0 then model.CountryBread.OpenCrumb else model.Score
			assert(math.abs(tip.CFrame.X-(kit.peel.X-0.33))<0.001)
		end
		decorative(model)
		d.tartStyle=if d.tartStyle=="Ring" then "Flower" else "Ring"
		assert(refresh()==model)
	end
end
local Showcase={MaxSlots=8,frame=function() return point() end}
--[[SlotFrame]]
Build.sparkleEmitter=noop
local Vector2={new=point}
Enum.NormalId={Front="Front",Back="Back"}
Enum.SurfaceGuiSizingMode={PixelsPerStud="PixelsPerStud"}
Enum.HighlightDepthMode={Occluded="Occluded"}
--[[Showcase]]
local ReplicatedStorage=Instance.new("Folder")
local script={Parent={World={Showcase=Showcase}}}
local function require(x) return x end
--[[Publish]]
assert(loaves.Parent==ReplicatedStorage and loaves.Name=="BreadPreviews")
for _,style in Recipes.BreadStyles do
	local sample=loaves:FindFirstChild(style)
	assert(countParts(sample,"OpenCrumb")==marks[style])
	for _,v in sample.children do
		if v.Name=="OpenCrumb" then
			local p=v.CFrame
			local y=0.62+0.525*math.sqrt(1-(p.X/1.05)^2-(p.Z/0.625)^2)
			assert(math.abs(p.Y-y)<v.Size.Y/2)
		end
	end
end
for _,style in Recipes.TartStyles do assert(patterns:FindFirstChild(style)) end
local dish=previews.ServingPlate
assert(dish:GetAttribute("TreatScale")==TREAT_SCALE)
assert(math.abs(dish.Porcelain.CFrame.Y+0.015-dish:GetAttribute("Surface").Y)<0.0001)
for _,recipe in Recipes.List do
	if recipe.id==Recipes.PicnicId then assert(ReplicatedStorage[recipe.id])
	elseif recipe.id~=Recipes.StarterId and recipe.id~="StrawberryTart" then assert(previews[recipe.id]) end
end
local case=Instance.new("Model")
local items={{recipeId="CountryBread",enchanted=true},{recipeId="StrawberryTart"}}
local shelf=Showcase.fill(case,point(),1,items,8,"Heart","Sun")
assert(countParts(shelf,"OpenCrumb")==9 and countParts(shelf,"HeartBerry")==10 and shelf.Slot1.EnchantedGlow)

-- Fill both shelves, sell one, then restock. Unchanged plates must keep
-- their instance identity even when another treat has a different style.
do
	local function paint(tart,bread)
		assert(Showcase.fill(case,point(),1,items,8,tart or "Heart",bread or "Sun")==shelf)
	end
	local function slot(i) return shelf:FindFirstChild("Slot"..i) end
	for i=3,8 do items[i]={recipeId="PawprintCookie",enchanted=i==8} end
	paint()
	local original={}
	for i=1,8 do
		original[i]=slot(i)
		assert(original[i].ModelStreamingMode==Enum.ModelStreamingMode.Atomic and original[i].Porcelain)
	end
	decorative(shelf)
	local glow=slot(8).EnchantedGlow
	items[4]=nil
	paint()
	assert(original[4].dead and not slot(4) and countParts(shelf,"Porcelain")==7)
	for i=1,8 do if i~=4 then assert(slot(i)==original[i]) end end
	items[4]={recipeId="Baklava"}
	paint()
	assert(slot(4).Baklava and countParts(shelf,"Porcelain")==8)
	local filled=slot(4)
	paint("Heart","Wheat")
	assert(original[1].dead and slot(2)==original[2] and countParts(shelf,"OpenCrumb")==7)
	local changed=slot(1)
	paint("Ring","Wheat")
	assert(slot(1)==changed and original[2].dead and countParts(shelf,"HeartBerry")==0)
	items[1].enchanted=false
	paint("Ring","Wheat")
	assert(changed.dead and not slot(1).EnchantedGlow and slot(8).EnchantedGlow==glow and slot(4)==filled)
	items[4]={recipeId="Macarons"}
	paint("Ring","Wheat")
	assert(filled.dead and slot(4).Macarons)
	table.clear(items)
	paint()
	assert(shelf:FindFirstChild("NextSpot"):GetAttribute("Slot")==1)
	Showcase.fill(case,point(),1,items,0,nil,nil)
	assert(#shelf:GetDescendants()==0)
end

-- An equipped tool must keep the same handle and stay equipped when repainted.
--[[Carry]]
local bag=Instance.new("Backpack")
local player={FindFirstChildOfClass=function() return bag end}
d.goods={CountryBread=2,StrawberryTart=1}
d.enchanted={CountryBread=1}
d.breadStyle="Wheat"
d.tartStyle="Heart"
Carry.sync(player,d)
local plain,magic,tart=table.unpack(bag.children)
assert(#bag.children==3 and magic:GetAttribute("Enchanted"))
assert(countParts(magic,"OpenCrumb")==7 and countParts(tart,"HeartBerry")==10)
local handle,old,unchanged=magic.Handle,magic.CountryBread,tart.StrawberryTart
local character=Instance.new("Model")
player.Character=character
table.remove(bag.children,2)
magic.Parent=character
table.insert(character.children,magic)
handle.CFrame=point(9,10,11)
d.breadStyle="Sun"
Carry.sync(player,d)
assert(old.dead and not magic.dead and magic.Parent==character and magic.Handle==handle)
assert(countParts(magic,"OpenCrumb")==9 and countParts(plain,"OpenCrumb")==9)
assert(tart.StrawberryTart==unchanged and not unchanged.dead)
assert(magic.CountryBread.WorldPivot.X==9 and magic:GetAttribute("Enchanted"))
for _,part in magic.CountryBread.children do
	assert(not part.Anchored and part.Massless and part.WeldConstraint.Part0==handle)
end
local same=magic.CountryBread
Carry.sync(player,d)
assert(magic.CountryBread==same and not same.dead and #bag.children==2)
assert(d.goods.CountryBread==2 and d.enchanted.CountryBread==1)

-- Taking a loaf out manually retires its helper protection, even if
-- the baker is between backpacks and collects another loaf soon after.
do
	local baker={FindFirstChildOfClass=function() return nil end}
	Carry.takenBack(baker,"CountryBread",10)
	Carry.takenBack(baker,"CountryBread",10)
	Carry.sync(baker,{goods={CountryBread=1}})
	assert(Carry.returnCount(baker,"CountryBread")==1)
	Carry.sync(baker,{goods={}})
	Carry.sync(baker,{goods={CountryBread=1}})
	assert(Carry.returnCount(baker,"CountryBread")==0)
end
