-- Use the real published board and check the tilted preview. Replicate
-- the pieces in reverse order and leave tweens pending for replay tests.
local fallback=ReplicatedStorage.FindFirstChild
ReplicatedStorage.FindFirstChild=function(self,name)
	if name==id then return fallback(self,name) end
	assert(name=="TreatPreviews")
	if not loaded then return nil end
	return {FindFirstChild=function(_,key)
		if key=="ServingPlate" then return nil end
		assert(key=="RedBeanMochi")
		return {IsA=function(_,kind) return kind=="Model" end, Clone=function()
			local parts={}
			for _,part in mochiSample:GetChildren() do
				local copy=table.clone(part)
				copy.original=part
				table.insert(parts,1,copy)
			end
			table.insert(previews,parts)
			return {GetChildren=function() return parts end}
		end}
	end}
end
local lens
local makeObject=Instance.new
Instance.new=function(class)
	local obj=makeObject(class)
	if class=="Camera" then lens=obj end
	return obj
end
Vector3.new=makePose
CFrame.new=makePose
CFrame.lookAt=function(eye,aim) return {eye=eye,aim=aim} end
local board=mochiSample.Board
local top=board.CFrame.Y+board.Size.Y/2
local function onBoard(pose,size)
	assert(math.abs(pose.Y-size.Y/2-top)<0.0001)
	assert(math.abs(pose.Z)+size.Z/2<board.Size.Z/2)
	assert(math.abs(pose.X)+size.X/2<board.Size.X/2 and size.X<0.68)
end
local pending={}
TweenService.Create=function(_,part,_,target)
	assert(target.CFrame and target.Size and target.Transparency~=nil)
	if part.Name=="Mochi" then
		onBoard(part.CFrame,part.Size)
		onBoard(target.CFrame,target.Size)
		-- Size and position share the same easing. Contact must hold in between too.
		local y=(part.CFrame.Y+target.CFrame.Y)/2
		assert(math.abs(y-(part.Size.Y+target.Size.Y)/4-top)<0.0001)
	end
	return {Play=function() pending[part]=target end}
end
local function checkBoard(index,n)
	for part,goal in pending do for k,v in goal do part[k]=v end end
	table.clear(pending)
	local cakes,beans,petals,dust,heart,trim=0,0,0,0,0,0
	for _,part in previews[index] do
		local step=part:GetAttribute("MochiStep")
		local pose,size=part.CFrame,part.Size
		assert(part.original.Transparency==nil)
		if not step then
			assert(not part.Transparency and pose==part.original.CFrame)
			if part.Name=="Inlay" then trim+=1 end
			continue
		end
		if step<=n then
			assert(pose==part.original.CFrame and size==part.original.Size and part.Transparency==0)
		end
		if part.Name=="Mochi" then
			cakes+=1
			onBoard(pose,size)
			assert(pose.X==(step-2)*0.68 and size.Y==(if step<=n then 0.56 else 0.2))
			assert(part.Transparency==0)
		elseif part.Name=="Anko" then
			beans+=1
			assert(part.Transparency==0 and pose.X==(step-2)*0.68)
			if step==2 and step<=n then
				assert(pose.Z>0 and pose.Z+size.Z/2>0.33)
			else
				assert(pose.Z==0 and pose.Y-size.Y/2<top+0.2)
			end
		elseif step>n then
			assert(part.Transparency==1)
		elseif part.Name=="Petal" then
			petals+=1
			local r2=(pose.X-0.68)^2+pose.Z^2
			assert(math.abs(pose.Y-(0.44+0.28*math.sqrt(1-r2/0.33^2)))<size.Y/2)
		elseif part.Name=="BlossomHeart" then heart+=1
		elseif part.Name=="Dust" then dust+=1 end
	end
	assert(trim==2 and cakes==3 and beans==3 and dust==n*3)
	assert(petals==(if n==3 then 5 else 0) and heart==(if n==3 then 1 else 0))
end
local function mochi(t) return {recipeId="RedBeanMochi",duration=40,readyAt=t} end
local deadline=now+40
data.ovens={["1"]=mochi(deadline),["2"]=mochi(deadline)}
render()
local card=rows[-1]
assert(lens.Parent.Name=="WrapMochi" and lens.CFrame.eye.Z>2.5)
assert(card.button.Text=="Wrap 0/3")
checkBoard(1,0)
for i=1,3 do card.click() checkBoard(1,i) end
assert(card.button.Text=="Again!")
for i=1,7 do card.click() end
checkBoard(1,1)
currentPanel="Oven"
render()
card.click() -- stale pot control
checkBoard(1,1)
checkBoard(2,0)
rows[2].click()
rows[2].click()
checkBoard(2,2)
checkBoard(1,1)
data.ovens["2"]=cookie(deadline)
render()
assert(rows[2].button.Text=="Stamp 0/4" and rows[1].button.Text=="Wrap 1/3")
data.ovens["2"]=nil
loaded=false
render()
assert(#previews==0)
rows[1].click()
loaded=true
GuiService.SelectedObject=rows[1].button
render()
checkBoard(1,2)
assert(GuiService.SelectedObject==rows[1].button and calls==0)
now=deadline
rows[1].click()
checkBoard(1,2)
render()
assert(GuiService.SelectedObject==rows[1].button and rows[1].button.Text=="Collect")
rows[1].click()
assert(calls==0 and data.coins==47 and not next(data.goods) and data.ovens["1"].readyAt==deadline)
now+=1
rows[1].click()
assert(calls==1 and data.goods.RedBeanMochi==1 and data.stats.baked==1)
data.ovens["1"]=mochi(now+40)
render()
checkBoard(1,0)
now+=40
render()
rows[1].click()
assert(calls==2 and data.goods.RedBeanMochi==2 and data.stats.baked==2)
