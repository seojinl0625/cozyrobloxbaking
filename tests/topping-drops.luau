-- Real published geometry in reverse order. Keep tweens in flight across
-- rapid taps, including replay, then let the last target for each part win.
CFrame.new=makePose
local pending={}
local lifts=0
TweenService.Create=function(_,part,_,goal)
	local pose=part.original.CFrame
	assert(goal.CFrame==pose)
	assert(part.CFrame.X==pose.X and part.CFrame.Z==pose.Z and part.CFrame.yaw==pose.yaw)
	if goal.Transparency==0 then
		assert(math.abs(part.CFrame.Y-pose.Y-0.48)<0.0001)
		lifts+=1
	end
	return {Play=function() pending[part]=goal end}
end
local function settle()
	for part,goal in pending do
		part.Transparency=goal.Transparency
		part.CFrame=goal.CFrame
	end
	table.clear(pending)
end
local find=ReplicatedStorage.FindFirstChild
ReplicatedStorage.FindFirstChild=function(self,name)
	if name==id then return find(self,name) end
	if name=="TreatPreviews" then return nil end
	assert(name=="TartPreviews")
	if not loaded then return nil end
	return {FindFirstChild=function(_,style)
		local sample=tartSamples:FindFirstChild(style)
		assert(sample)
		return {IsA=function(_,kind) return kind=="Model" end,Clone=function()
			local parts={}
			for _,part in sample:GetChildren() do
				local copy=table.clone(part)
				copy.original=part
				table.insert(parts,1,copy)
			end
			table.insert(previews,parts)
			return {GetChildren=function() return parts end}
		end}
	end}
end
local function checkTart(index,n)
	settle()
	local style=data.tartStyle or "Ring"
	local count={}
	local shell=0
	for _,part in previews[index] do
		local step=part:GetAttribute("ToppingStep")
		assert(part.original.Transparency==nil and part.CFrame==part.original.CFrame)
		if not step then
			assert(part.Transparency==nil)
			shell+=1
		elseif step<=n then
			assert(part.Transparency==0)
			count[part.Name]=(count[part.Name] or 0)+1
		else
			assert(part.Transparency==0.83)
		end
	end
	assert(shell==19) -- shell, dome, flutes and cream
	local done=n==4
	if style=="Ring" then
		assert((count.Strawberry or 0)==2*n)
		assert((count.MintLeaf or 0)==(if done then 2 else 0) and count.MintLeaf==count.LeafVein)
	elseif style=="Flower" then
		assert((count.BerryPetal or 0)==2*math.min(n,3) and count.SliceCore==count.BerryPetal)
		assert((count.CreamFold or 0)==(if done then 6 else 0))
		assert((count.HoneyDrop or 0)==(if done then 1 else 0) and count.CreamRosette==count.HoneyDrop)
	else
		assert((count.HeartBerry or 0)==(if done then 10 else 2*n))
	end
end
local deadline=now+20
local function tart(t) return {recipeId="StrawberryTart",readyAt=t,duration=20} end
data.ovens={["1"]=tart(deadline),["2"]=tart(deadline)}
for _,style in Recipes.TartStyles do
	data.tartStyle=if style=="Ring" then nil else style
	render()
	local card=rows[-1]
	assert(card.button.Text=="Add 0/4")
	checkTart(1,0)
	for i=1,4 do
		lifts=0
		card.click()
		assert(lifts>=2)
		checkTart(1,i)
	end
	assert(card.button.Text=="Again!")
	for _=1,5 do card.click() end
	checkTart(1,1)
	GuiService.SelectedObject=card.button
	render()
	card.click()
	assert(GuiService.SelectedObject==rows[-1].button)
	checkTart(1,1)
end
currentPanel="Oven"
GuiService.SelectedObject=nil
render()
checkTart(1,1)
checkTart(2,0)
rows[2].click()
rows[2].click()
checkTart(2,2)
checkTart(1,1)
data.ovens["2"]=cookie(deadline)
render()
assert(rows[2].button.Text=="Stamp 0/4" and rows[1].button.Text=="Add 1/4")
data.ovens["2"]=nil
loaded=false
render()
assert(#previews==0)
rows[1].click()
loaded=true
render()
checkTart(1,2)
now=deadline
GuiService.SelectedObject=rows[1].button
rows[1].click()
checkTart(1,2)
render()
assert(GuiService.SelectedObject==rows[1].button and rows[1].button.Text=="Collect")
rows[1].click()
assert(calls==0 and data.coins==47 and not next(data.goods) and data.ovens["1"].readyAt==deadline)
now+=1
rows[1].click()
assert(calls==1 and data.goods.StrawberryTart==1 and data.stats.baked==1)
data.ovens["1"]=tart(now+20)
render()
checkTart(1,0)
now+=20
render()
rows[1].click()
assert(calls==2 and data.goods.StrawberryTart==2 and data.stats.baked==2)
