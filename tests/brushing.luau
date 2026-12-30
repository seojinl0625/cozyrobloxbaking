-- Feed the published loaf geometry into the kitchen with a fresh clone per row.
Palette.Dough={Lerp=function(_,color,ratio) return {baked=color,ratio=ratio} end}
local cameras={}
local makeObject=Instance.new
Instance.new=function(class)
	local obj=makeObject(class)
	if class=="Camera" then table.insert(cameras,obj) end
	return obj
end
local function copyLoaf(sample)
	local parts={}
	for _,v in sample:GetChildren() do
		local copy=table.clone(v)
		if Instance.partial and v:GetAttribute("BrushStep")==2 then
			copy.GetAttribute=function() return nil end
		end
		copy.original=v
		table.insert(parts,1,copy) -- never depend on replication order
	end
	table.insert(previews,parts)
	return {GetChildren=function() return parts end}
end
ReplicatedStorage.FindFirstChild=function(_,name)
	if name=="TreatPreviews" then return nil end
	assert(name=="BreadPreviews")
	if not loaded then return nil end
	return {FindFirstChild=function(_,style)
		local sample=breadSamples:FindFirstChild(style)
		return {IsA=function(_,c) return c=="Model" end,Clone=function() return copyLoaf(sample) end}
	end}
end
local visible={Classic={0,1,2,3},Wheat={0,2,4,7},Sun={0,1,5,9}}
local function checkLoaf(index,n)
	local style=data.breadStyle or "Classic"
	local count={ToastedRim=0,OpenCrumb=0,Flour=0}
	local shells=0
	for _,part in previews[index] do
		assert(part.original.Transparency==nil)
		if count[part.Name] then
			local x,z=part.CFrame.X,part.CFrame.Z
			local step
			if style=="Classic" then
				if part.Name=="Flour" then x-=0.15 end
				step=math.round(x/0.51)+2
			elseif style=="Wheat" then
				step=if x< -0.35 then 1 elseif x<0 then 2 else 3
			else
				step=if x==0 and z==0 then 1 elseif math.abs(x*z)<0.001 then 2 else 3
			end
			assert(part.Transparency==(if n>=step then 0 else 0.83))
			if n>=step then count[part.Name]+=1 end
		else
			assert(part.Color.ratio==n/3 and part.Color.baked==part.original.Color)
			shells+=1
		end
	end
	assert(shells==2 and count.OpenCrumb==visible[style][n+1] and count.ToastedRim==count.OpenCrumb)
	assert(count.Flour==(if style=="Classic" then n else 0))
end
local function bread(t) return {recipeId=Recipes.StarterId,readyAt=t,duration=12} end
local finish=now+12
data.ovens={["1"]=bread(finish),["2"]=bread(finish)}
data.tutorialDone=false
render()
assert(rows[-1].button.Text=="Brush 0/3" and cameras[1].FieldOfView==35)
checkLoaf(1,0)
local first=rows[-1]
first.click()
GuiService.SelectedObject=first.button
render()
assert(GuiService.SelectedObject==rows[-1].button)
first.click()
checkLoaf(1,1)
currentPanel="Oven"
GuiService.SelectedObject=nil
render()
checkLoaf(1,1)
checkLoaf(2,0)
rows[2].click()
rows[2].click()
checkLoaf(2,2)
checkLoaf(1,1)
currentPanel="Pot"
for _,style in Recipes.BreadStyles do
	data.breadStyle=style
	render()
	for i=if style=="Classic" then 2 else 1,3 do
		checkLoaf(1,i-1)
		rows[-1].click()
		checkLoaf(1,i)
	end
	assert(rows[-1].button.Text=="Again!")
	rows[-1].click()
	checkLoaf(1,1)
end
assert(calls==0 and data.coins==47 and data.ovens["1"].readyAt==finish and not next(data.goods))
now=finish
GuiService.SelectedObject=rows[-1].button
render()
assert(rows[-1].button.Text=="Find oven" and GuiService.SelectedObject==rows[-1].button)
rows[-1].click()
assert(calls==0 and marks==1)
currentPanel="Oven"
render()
rows[3].click()
assert(calls==1 and data.goods.CountryBread==2)
currentPanel="Pot"
loaded=false
data.ovens["1"]=bread(now+12)
render()
assert(#previews==0 and rows[-1].button.Text=="Brush 0/3")
content:tap(Instance.pictures[1])
loaded=true
Instance.partial=true
render()
assert(rows[-1].icon.Visible and rows[-1].button.Text=="Brush 1/3")
content:tap(Instance.pictures[1])
Instance.partial=false
render()
assert(not rows[-1].icon.Visible and rows[-1].button.Text=="Brush 2/3")
checkLoaf(1,2)
content:tap(Instance.pictures[1])
checkLoaf(1,3)
content:tap(Instance.pictures[1])
checkLoaf(1,1)
assert(calls==1)
now+=11.9
rows[-1].click()
now+=0.1
rows[-1].click()
checkLoaf(1,2)
render()
rows[-1].click()
assert(calls==1)
now+=1
rows[-1].click()
assert(calls==1 and marks==2)
currentPanel="Oven"
render()
rows[1].click()
assert(calls==2 and data.goods.CountryBread==3 and data.stats.baked==3)
