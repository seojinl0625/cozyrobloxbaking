-- Exercise each activity with reversed parts and delayed tweens.
local fallback=ReplicatedStorage.FindFirstChild
ReplicatedStorage.FindFirstChild=function(self,name)
	if name==id then return fallback(self,name) end
	assert(name=="TreatPreviews")
	if not loaded then return nil end
	return {FindFirstChild=function(_,key)
		if key=="ServingPlate" then return nil end
		assert(key==recipeId)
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
CFrame.new=makePose
Vector3.new=makePose
local function label(n) return ("%s %d/%d"):format(verb,n,steps) end
local pending={}
TweenService.Create=function(_,part,_,goal)
	return {Play=function() pending[part]=goal end}
end
local function check(index,n)
	for part,goal in pending do for k,v in goal do part[k]=v end end
	table.clear(pending)
	local visible=0
	for _,part in previews[index] do
		local step=part:GetAttribute(stepKey)
		assert(part.original.Transparency==nil and part.CFrame==part.original.CFrame)
		if part.Name=="HoneyGlaze" then
			local full=part.original.Size
			local fraction=if step<=n then 1 else 0.2
			assert(near(part.Size.X,full.X*fraction) and near(part.Size.Z,full.Z*fraction))
			assert(part.Size.Y==full.Y)
		end
		if step then
			assert(part.Transparency==(if step<=n then 0 else 1))
		else
			assert(not part.Transparency)
		end
		if not step or step<=n then visible+=1 end
	end
	assert(visible==baseCount+3*n)
end
local duration=Recipes.ById[recipeId].bakeSeconds
local function batch(t) return {recipeId=recipeId,readyAt=t,duration=duration} end
local deadline=now+duration
data.ovens={["1"]=batch(deadline),["2"]=batch(deadline)}
render()
local card=rows[-1]
assert(card.button.Text==label(0))
check(1,0)
local before=nextPurchase
currentPanel=nil
card.click()
assert(nextPurchase==before and card.button.Text==label(0) and not next(pending))
currentPanel="Pot"
for i=1,steps do
	card.click()
	local falling=0
	for part,goal in pending do
		if goal.CFrame and goal.Transparency==0 then
			falling+=1
			assert(math.abs(part.CFrame.Y-goal.CFrame.Y-0.48)<0.001)
		end
	end
	assert(falling==2)
	check(1,i)
end
assert(card.button.Text=="Again!")
for _=1,2*steps+1 do card.click() end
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
assert(rows[1].button.Text==label(1) and rows[2].button.Text=="Stamp 0/4")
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
assert(calls==1 and data.goods[recipeId]==1 and data.stats.baked==1)
data.ovens["1"]=batch(now+duration)
render()
check(1,0)
now+=duration
render()
rows[1].click()
assert(calls==2 and data.goods[recipeId]==2 and data.stats.baked==2)
