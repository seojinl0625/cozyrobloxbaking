-- Drive the actual case cache, model builder and placement search together.
do
	--[[CaseVisibility]]
	--[[Repaint]]
	local plot={cases={},caseKeys={},model={GetPivot=function() return point() end}}
	local data={upgrades={},showcase={},breadStyle="Classic",tartStyle="Ring"}
	for i=1,4 do
		local model=Instance.new("Model")
		local hit=Instance.new("Part")
		hit.Name="CaseHitbox"
		hit.Size=point(6.2,4.5,3.2)
		hit:SetAttribute("CaseIndex",i)
		hit:SetAttribute("BakeryStation","Case")
		hit.Parent=model
		plot.cases[i]=model
	end
	local function check(owner)
		showCases(plot,owner)
		for index,model in plot.cases do
			local active=owner and index<=Upgrades.showcaseCount(owner.upgrades)
			local capacity=if active then Upgrades.showcaseSlots(owner.upgrades) else 0
			local folder=model.Treats
			local hit=model.CaseHitbox
			for _,side in {"Front","Back"} do
				local strip=hit:FindFirstChild(side.."Numbers")
				if not active then assert(not strip) continue end
				assert(strip.Face==side and not strip.AlwaysOnTop and not strip.Active and strip.MaxDistance==24)
				assert(strip.PixelsPerStud==80 and #strip:GetDescendants()==capacity)
				for slot=1,capacity do
					local label=strip:FindFirstChild("Spot"..slot)
					assert(label.Text==tostring(slot) and not label.Active and not label.Selectable)
					local centre=slotFrame(point(),slot)
					local x=(label.Position.X-0.5)*hit.Size.X*(if side=="Front" then -1 else 1)
					local y=(1-label.Position.Y)*hit.Size.Y
					assert(math.abs(centre.X-x)<0.001 and y<centre.Y and centre.Y-y<0.2)
					assert(label.Size.X/strip.PixelsPerStud<1.4 and math.abs(x)+0.2<hit.Size.X/2)
				end
			end
			if not active then
				assert(#folder:GetDescendants()==0)
				continue
			end
			assert(model.CaseHitbox:GetAttribute("Hidden")==false)
			local _,key=Upgrades.firstCaseSpace(owner.upgrades,owner.showcase,index)
			local marker=folder:FindFirstChild("NextSpot")
			if key then
				local n=marker:GetAttribute("Slot")
				assert(key==index..":"..n and countParts(folder,"NextSpot")==1)
				local mat=folder:FindFirstChild("Open"..n)
				assert(mat and marker.BrassClip.CFrame.X==mat.CFrame.X)
				assert(math.abs(marker.BrassClip.CFrame.Y-0.045-mat.CFrame.Y-0.015)<0.001)
				assert(marker.Card.CFrame.Y+marker.Card.Size.Y/2<mat.CFrame.Y+1)
				assert(marker.PlusAcross.Size.Z>marker.Card.Size.Z and marker.PlusUpright.Size.Z>marker.Card.Size.Z)
				decorative(marker)
			else
				assert(not marker)
			end
			for n=1,8 do
				local occupied=owner.showcase[index..":"..n]~=nil and n<=capacity
				local mat=folder:FindFirstChild("Open"..n)
				assert((mat~=nil)==(n<=capacity and not occupied))
				assert((folder:FindFirstChild("Slot"..n)~=nil)==occupied)
				if mat then
					assert(mat.Anchored and not mat.CanQuery and not mat.CanCollide and not mat.CanTouch and not mat.CastShadow)
					assert(mat.Material==Enum.Material.Fabric and mat.Size.X<1.4 and mat.Size.Z<1.4)
					assert(math.abs(mat.CFrame.Y-mat.Size.Y/2-(if n<=4 then 2.98 else 1.64))<0.001)
					assert(math.abs(mat.CFrame.X)+mat.Size.X/2<2.75)
					if n<=4 then assert(math.abs(mat.CFrame.Z-0.4)+mat.Size.Z/2<0.75) end
				end
			end
		end
	end
	check(nil)
	check(data)
	local first=plot.cases[1].Treats
	local mat,sign=first.Open1,first.NextSpot
	data.upgrades.Showcases=1
	check(data)
	data.upgrades.ShowcaseShelves=1
	check(data)
	data.upgrades.ShowcaseShelves=2
	data.upgrades.Showcases=3
	check(data)
	assert(first:FindFirstChild("Open1")==mat and first:FindFirstChild("NextSpot")==sign)
	for n=1,8 do data.showcase["1:"..n]={recipeId="CountryBread",enchanted=n==8} end
	check(data)
	assert(mat.dead and sign.dead)
	local numbers=plot.cases[1].CaseHitbox.FrontNumbers
	local gold=first.Slot8.EnchantedGlow
	for _,slot in {6,3,1} do
		data.showcase["1:"..slot]=nil
		check(data)
		assert(first.NextSpot:GetAttribute("Slot")==slot and first.Slot8.EnchantedGlow==gold)
	end
	local retained=first.Open6
	data.showcase["1:1"]={recipeId="StrawberryTart"}
	check(data)
	assert(first.NextSpot:GetAttribute("Slot")==3 and first.Open6==retained and not retained.dead)
	assert(plot.cases[1].CaseHitbox.FrontNumbers==numbers and not numbers.dead)
	--[[RevealTest]]
	check(nil)
	check({upgrades={},showcase={}})
end
