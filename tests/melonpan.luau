-- Check both ends and the middle of every seam against the actual shell.
local dome=bunSample.CookieCrust
local function contact(part,x,y,z)
	local surface=dome.CFrame.Y+dome.Size.Y/2*math.sqrt(1-(2*x/dome.Size.X)^2-(2*z/dome.Size.Z)^2)
	assert(math.abs(y-surface)<part.Size.Y/2)
end
for _,part in bunSample:GetChildren() do
	local p=part.CFrame
	local step=part:GetAttribute("PressStep")
	if part.Name=="Grid" then
		assert((step==1 and p.yaw==math.pi/4) or (step==2 and p.yaw==-math.pi/4))
		for _,t in {-0.5,0,0.5} do
			local along=t*part.Size.X*math.cos(p.roll)
			contact(part,p.X+along*math.cos(p.yaw),p.Y+t*part.Size.X*math.sin(p.roll),p.Z-along*math.sin(p.yaw))
		end
	elseif part.Name=="SugarCrystal" then
		assert(step==(if p.X<0 then 3 else 4))
		contact(part,p.X,p.Y,p.Z)
	else
		assert(not step)
	end
end
local find=ReplicatedStorage.FindFirstChild
ReplicatedStorage.FindFirstChild=function(self,name)
	if name==id then return find(self,name) end
	assert(name=="TreatPreviews")
	if not loaded then return nil end
	return {FindFirstChild=function(_,key)
		if key=="ServingPlate" then return nil end
		assert(key=="Melonpan")
		return {IsA=function(_,kind) return kind=="Model" end, Clone=function()
			local parts={}
			for _,part in bunSample:GetChildren() do
				local copy=table.clone(part)
				copy.original=part
				table.insert(parts,1,copy)
			end
			table.insert(previews,parts)
			return {GetChildren=function() return parts end}
		end}
	end}
end
CFrame.new=makePose
local pending,lifts={},0
TweenService.Create=function(_,part,_,target)
	if target.CFrame then
		assert(part.Name=="SugarCrystal" and target.CFrame==part.original.CFrame)
		if target.Transparency==0 then
			assert(math.abs(part.CFrame.Y-target.CFrame.Y-0.48)<0.0001)
			lifts+=1
		end
	else
		assert(part.Name=="Grid")
	end
	return {Play=function() pending[part]=target end}
end
local function checkBun(index,n)
	for part,goal in pending do for k,v in goal do part[k]=v end end
	table.clear(pending)
	local cuts,sugar=0,0
	for _,part in previews[index] do
		assert(part.original.Transparency==nil and part.CFrame==part.original.CFrame)
		local step=part:GetAttribute("PressStep")
		if not step then assert(part.Transparency==nil) continue end
		assert(part.Transparency==(if step<=n then 0 else 0.83))
		if step<=n then
			if step<=2 then cuts+=1 else sugar+=1 end
		end
	end
	assert(cuts==20*math.min(n,2) and sugar==6*math.max(0,n-2))
end
local function bun(t) return {recipeId="Melonpan",readyAt=t,duration=30} end
local deadline=now+30
data.ovens={["1"]=bun(deadline),["2"]=bun(deadline)}
render()
local card=rows[-1]
checkBun(1,0)
assert(card.button.Text=="Press 0/4")
for n,label in {"Press 1/4","Sugar 2/4","Sugar 3/4","Again!"} do
	card.click()
	assert(card.button.Text==label)
	checkBun(1,n)
end
assert(lifts==12)
for _=1,5 do card.click() end
checkBun(1,1)
assert(lifts==24)
currentPanel="Oven"
render()
card.click()
checkBun(1,1)
checkBun(2,0)
rows[2].click()
rows[2].click()
checkBun(2,2)
data.ovens["2"]=cookie(deadline)
render()
assert(rows[2].button.Text=="Stamp 0/4" and rows[1].button.Text=="Press 1/4")
data.ovens["2"]=nil
loaded=false
render()
rows[1].click()
assert(#previews==0)
loaded=true
GuiService.SelectedObject=rows[1].button
render()
checkBun(1,2)
assert(GuiService.SelectedObject==rows[1].button)
now=deadline
rows[1].click()
checkBun(1,2)
render()
assert(GuiService.SelectedObject==rows[1].button and rows[1].button.Text=="Collect")
rows[1].click()
assert(calls==0 and data.coins==47 and not next(data.goods) and data.ovens["1"].readyAt==deadline)
now+=1
rows[1].click()
assert(calls==1 and data.goods.Melonpan==1 and data.stats.baked==1)
data.ovens["1"]=bun(now+30)
render()
checkBun(1,0)
now+=30
render()
rows[1].click()
assert(calls==2 and data.goods.Melonpan==2 and data.stats.baked==2)
