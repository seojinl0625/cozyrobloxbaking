-- Run an actual first visit with the HUD clock, the published character
-- builder and simulated walking. The sale itself is covered in sales.luau.
local home=child(bar,"Home")
local face,house=child(home,"Pip"),child(home,"Icon")
local dawn=child(home,"Dawn")
local sun=child(dawn,"Sun")
local plate=child(home,"PipPlate")
local treat=child(plate,"Treat")
Palette.SignCream,Palette.Starlight="cream","gold"
assert(plate.Position.x+plate.Size.x<24 and plate.Position.y+plate.Size.y<23)
assert(dawn.Position.x>48 and dawn.Position.x+dawn.Size.x<=72)
local baker=Players.LocalPlayer
baker.Name="Baker"
function baker:GetAttribute(k) return self[k] end
function baker:SetAttribute(k,v) assert(k=="PipVisit") self[k]=v end
local function marker()
	local result=nil
	for _,obj in widgets do
		if obj.Parent==gui and obj.Name=="FirstVisitor" then
			assert(not result)
			result=obj
		end
	end
	return result
end
local function clock(text,visible,resting)
	refreshKitchen()
	assert(clockLabel.Text:find(text,1,true),clockLabel.Text)
	assert(face.Visible==visible and house.Text==(if visible then "" else "🏡"))
	local eye=child(face,"Eye")
	assert(eye.Size.y==(if resting then 2 else 4))
	if resting then assert(eye.Rotation==15 and not visitingPip) end
	assert(width()==216 and child(home,"Caption").Text=="Lv 2")
end
data.stats.baked=1
local stock={["1:1"]={recipeId="CountryBread"}}
data.ovens,data.pot={},{}
Workspace.IsNight=true
Workspace.PhaseEndsAt=now+61.2
clock("shop opens in 1:02",false)
data.showcase=stock
local prior=#notices
ticket,waypoint=nil,nil
clock("Pip at sunrise • 1:02",true,true)
assert(dawn.Visible and sun.Position.y==7 and #notices==prior and plate.Visible and treat.Text=="🍞") -- play only warning wins
state.sessionOnly=false
currentPanel="Display"
refreshKitchen()
currentPanel=nil
data.pot.choice="CountryBread"
refreshKitchen()
data.pot.choice=nil
Workspace.PhaseEndsAt=now+14
refreshKitchen()
assert(#notices==prior)
Workspace.PhaseEndsAt=now+61.2
refreshKitchen()
assert(#notices==prior+1 and notices[#notices]:find("Sell → Decorate for free!"))
local before=#notices
rejoin(false)
assert(#notices==before)
now+=61
clock("Pip at sunrise • 0:01",true,true)
assert(dawn.Visible and sun.Position.y==0)
Workspace.PhaseEndsAt=now+480
clock("Pip visits at sunrise",true,true)
assert(not dawn.Visible and not clockLabel.Text:find("8:00"))
Workspace.IsNight=false
clock("Waiting for Pip",true)
assert(not marker() and not visitingPip)
-- Keep the plate honest until the guest selects a treat.
local count=#widgets
for _,recipe in Recipes.List do
	for _,gold in {false,true} do
		data.showcase={["1:2"]={recipeId=recipe.id,enchanted=gold}}
		clock("Waiting for Pip",true)
		assert(plate.Visible and treat.Text==recipe.icon)
		assert(plate.BackgroundColor3==(if gold then "gold" else "cream"))
		data.showcase["2:1"]={recipeId="CountryBread"}
		refreshKitchen()
		assert(not plate.Visible)
	end
end
assert(count==#widgets)
data.showcase=stock
local folder={children={},FindFirstChild=Workspace.FindFirstChild,Pip_Other={}}
Workspace.Customers=folder
local earlierCoins,earlierTrips=data.coins,moved
do
	--[[Geometry]]
	mt.__sub=function(a,b) return point(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
	CFrame.new=function(x,y,z) return if type(x)=="table" then x else point(x,y,z) end
	CFrame.lookAt=point
	Enum.Material.Fabric,Enum.Material.Metal="fabric","metal"
	local Characters=(function() --[[Character]] end)()
	local PlayerData={get=function() return data end}
	local PIP={id="Pip"}
	local ENTRY={0,1,2}
	local chooseOrder=function() return "CountryBread" end
	local announcements=0
	local function say(player) assert(player==baker) announcements+=1 end
	local function walk(customer)
		if not baker.PipVisit then return end -- leaving
		local model=customer.model
		assert(baker.PipVisit=="Pip_Baker" and model.Parent==folder)
		local counts={Stitch=0,Rivet=0,Fold=0}
		for _,part in model.children do
			if counts[part.Name] then
				counts[part.Name]+=1
				assert(not part.CanTouch and not part.CanCollide and not part.CanQuery and part.Massless)
				assert(part.WeldConstraint.Part0==model.PrimaryPart)
				local back=part.CFrame.Z+part.Size.Z/2
				assert(back>=(if part.Name=="Rivet" then -0.687 else -0.66))
			end
		end
		assert(counts.Stitch==5 and counts.Rivet==2 and counts.Fold==1)
		function model:IsA(class) return class=="Model" end
		local root=model.PrimaryPart
		root.FindFirstChild=Workspace.FindFirstChild
		root.GetAttribute=Workspace.GetAttribute
		-- Only the neighbour is streamed in. No false target or sunrise countdown.
		folder[model.Name]=nil
		Workspace.IsNight=true
		Workspace.PhaseEndsAt=now+120
		clock("Pip pays at the case",true)
		assert(not marker() and not visitingPip and plate.Visible)
		folder[model.Name]=model
		clock("Pip pays at the case",true)
		local tag=marker()
		assert(visitingPip==root and tag and tag.Adornee==root and child(child(tag,"Nameplate"),"Pip"))
		refreshKitchen()
		assert(marker()==tag)
		root.Order={}
		refreshKitchen()
		assert(not marker() and visitingPip==root) -- no overlap with the browsing bubble
		root.Order=nil
		refreshKitchen()
		assert(marker().Adornee==root)
		data.showcase={}
		clock("shop opens",false)
		assert(not marker() and not visitingPip)
		root.BakeryStation,root.Owner,root.CounterRound="Customer",baker.UserId,1
		clock("Pip waits at the counter",true)
		assert(not marker() and not visitingPip and not dawn.Visible and not plate.Visible)
		root.Owner=8
		clock("shop opens",false)
		root.Owner=baker.UserId
		folder[model.Name]=nil
		clock("shop opens",false)
		folder[model.Name]=model
		data.stats.sold=1
		clock("shop opens",false)
		data.stats.sold=0
		data.showcase=stock
		clock("Pip waits at the counter",true)
		assert(not marker() and not visitingPip)
		assert(not plate.Visible)
		root.CounterRound=nil
		refreshKitchen()
		assert(marker().Adornee==root and plate.Visible)
		-- A departing cub can remain on screen after the visit ends.
		baker.PipVisit=nil
		clock("Pip at sunrise • 2:00",true,true)
		assert(not marker() and not visitingPip and dawn.Visible and plate.Visible)
		Workspace.IsNight=false
		clock("Waiting for Pip",true)
		assert(not marker() and not visitingPip and not dawn.Visible and plate.Visible)
		Workspace.IsNight=true
		baker.PipVisit=model.Name
		folder[model.Name]=nil
		refreshKitchen()
		assert(not marker() and not visitingPip)
		folder[model.Name]=model
	end
	local function browseShowcases()
		data.stats.sold=1
		clock("shop opens",false)
		assert(not marker() and not visitingPip)
		return true
	end
	--[[Visit]]
	local visitors={customers={}}
	visit(baker,{GetPivot=function() return point() end},visitors,1)
	assert(not baker.PipVisit and not next(visitors.customers) and announcements==1)
end
Workspace.IsNight=false
clock("Day · night in",false)
assert(not plate.Visible and data.coins==earlierCoins and moved==earlierTrips)
