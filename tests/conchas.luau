-- The buns must fit on the porcelain and the cuts must stay embedded
-- along their full length, including where a line bends down the side.
local centers={{-0.53,0.30},{0.53,0.30},{0,-0.61}}
local styles={"Fan","Spiral","Wave"}
local lengths={20,20,15}
for i,a in centers do
	assert((math.sqrt(a[1]^2+a[2]^2)+0.5)*0.45<1.11/2)
	for j,b in centers do
		if i~=j then assert((a[1]-b[1])^2+(a[2]-b[2])^2>1) end
	end
end
for _,part in shellSample:GetChildren() do
	local step=part:GetAttribute("ShellStep")
	local p=part.CFrame
	if not step then
		assert(part.Name=="Bun" and p.Y==part.Size.Y/2)
	elseif part.Name=="Topping" then
		assert(p.X==centers[step][1] and p.Z==centers[step][2])
	else
		assert(part.Name==styles[step])
		for _,t in {-0.5,-0.25,0,0.25,0.5} do
			local dx=t*part.Size.X*math.cos(p.roll)
			local u=p.X+dx*math.cos(p.yaw)-centers[step][1]
			local v=p.Z-dx*math.sin(p.yaw)-centers[step][2]
			local y=p.Y+t*part.Size.X*math.sin(p.roll)
			local surface=0.44+0.275*math.sqrt(1-(u*u+v*v)/0.45^2)
			assert(math.abs(y-surface)<part.Size.Y/2,part.Name)
		end
	end
end
local fallback=ReplicatedStorage.FindFirstChild
ReplicatedStorage.FindFirstChild=function(self,name)
	if name==id then return fallback(self,name) end
	assert(name=="TreatPreviews")
	if not loaded then return nil end
	return {FindFirstChild=function(_,key)
		if key=="ServingPlate" then return nil end
		assert(key=="Conchas")
		return {IsA=function(_,kind) return kind=="Model" end,Clone=function()
			local parts={}
			for _,part in shellSample:GetChildren() do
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
Palette.Dough={}
local pending={}
TweenService.Create=function(_,part,_,goal)
	return {Play=function() pending[part]=goal end}
end
local function check(index,n)
	for part,goal in pending do for k,v in goal do part[k]=v end end
	table.clear(pending)
	local counts={0,0,0}
	local caps,buns=0,0
	for _,part in previews[index] do
		local step=part:GetAttribute("ShellStep")
		local original=part.original
		assert(original.Transparency==nil)
		if part.Name=="Bun" then
			buns+=1
			assert(not part.Transparency and part.CFrame==original.CFrame)
		elseif part.Name=="Topping" then
			caps+=1
			local height=original.CFrame.Y+(if step<=n then 0 else 0.065)
			assert(math.abs(part.CFrame.Y-height)<0.0001 and not part.Transparency)
			assert(part.Color==(if step<=n then original.Color else Palette.Dough))
		else
			assert(part.Transparency==(if step<=n then 0 else 1))
			counts[step]+=1
		end
	end
	assert(buns==3 and caps==3)
	for i,k in lengths do assert(counts[i]==k) end
end
local function batch(t) return {recipeId="Conchas",readyAt=t,duration=55} end
local deadline=now+55
data.ovens={["1"]=batch(deadline),["2"]=batch(deadline)}
render()
local card=rows[-1]
assert(card.button.Text=="Stamp 0/3")
check(1,0)
for i=1,3 do card.click() check(1,i) end
assert(card.button.Text=="Again!")
for _=1,7 do card.click() end
check(1,1)
currentPanel="Oven"
render()
card.click()
check(1,1)
check(2,0)
rows[2].click()
rows[2].click()
check(2,2)
check(1,1)
data.ovens["2"]=cookie(deadline)
render()
assert(rows[1].button.Text=="Stamp 1/3" and rows[2].button.Text=="Stamp 0/4")
data.ovens["2"]=nil
loaded=false
render()
rows[1].click()
assert(#previews==0)
loaded=true
GuiService.SelectedObject=rows[1].button
render()
check(1,2)
assert(GuiService.SelectedObject==rows[1].button)
now=deadline
rows[1].click()
check(1,2)
render()
assert(GuiService.SelectedObject==rows[1].button and rows[1].button.Text=="Collect")
rows[1].click()
assert(calls==0 and data.coins==47 and not next(data.goods))
now+=1
rows[1].click()
assert(calls==1 and data.goods.Conchas==1 and data.stats.baked==1)
data.ovens["1"]=batch(now+55)
render()
check(1,0)
now+=55
render()
rows[1].click()
assert(calls==2 and data.goods.Conchas==2 and data.stats.baked==2)
