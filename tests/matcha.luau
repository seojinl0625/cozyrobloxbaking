-- The whipped cream is the landing guide. Each adjacent pair frames a
-- matching leaf in the centre, even when parts replicate out of order.
local sample,recipeId,verb,stepKey,steps,baseCount=matchaSample,"MatchaShortcake","Berries","MatchaStep",4,20
local function near(a,b) return math.abs(a-b)<0.0001 end
local leaves,berries,swirls,stack={},{},{},{}
for _,part in sample:GetChildren() do
	local step=part:GetAttribute(stepKey)
	if part.Name=="Strawberry" then
		table.insert(berries,part)
	elseif part.Name=="MatchaDust" then
		assert(not leaves[step])
		leaves[step]=part
	else
		assert(not step)
		if part.Name=="CreamSwirl" then table.insert(swirls,part)
		elseif part.Name~="BerrySlice" then table.insert(stack,part) end
	end
	assert(not part.CanCollide and not part.CanQuery and not part.CanTouch)
end
assert(#berries==8 and #swirls==8 and #stack==4 and #leaves==4)
table.sort(stack,function(a,b) return a.CFrame.Y<b.CFrame.Y end)
local top=0
for _,disc in stack do
	assert(near(disc.CFrame.Y-disc.Size.X/2,top))
	top+=disc.Size.X
end
local filled={}
for step,leaf in leaves do
	local p=leaf.CFrame
	local angle=step*math.pi/2
	assert(near(p.Y,top) and near(p.X,0.23*math.cos(angle)) and near(p.Z,0.23*math.sin(angle)))
	local count=0
	for _,berry in berries do
		if berry:GetAttribute(stepKey)~=step then continue end
		count+=1
		local b=berry.CFrame
		assert(near(b.X*math.cos(angle)+b.Z*math.sin(angle),0.68*math.cos(math.pi/8)))
		for _,swirl in swirls do
			local s=swirl.CFrame
			if near(s.X,b.X) and near(s.Z,b.Z) then
				assert(not filled[swirl] and s.Y-swirl.Size.Y/2<top and s.Y>top)
				assert(b.Y-berry.Size.Y/2<s.Y+swirl.Size.Y/2 and b.Y>s.Y)
				filled[swirl]=true
			end
		end
	end
	assert(count==2)
end
for _,swirl in swirls do assert(filled[swirl]) end

local lens
local makeObject=Instance.new
Instance.new=function(class)
	local obj=makeObject(class)
	if class=="Camera" then lens=obj end
	return obj
end
CFrame.lookAt=function(eye,aim) return {eye=eye,aim=aim} end
--[[ToppingRounds]]

-- Exercise a full kitchen and prove every recipe offers local play.
for _,recipe in Recipes.List do assert(decorations[recipe.id]) end
data.upgrades.Ovens=5
for i=1,6 do data.ovens[tostring(i)]=batch(now+duration+i) end
render()
assert(#previews==6 and lens.Parent.Name=="TopMatcha")
for i=1,6 do
	for n=1,i%5 do rows[i].click() end
end
for i=1,6 do check(i,i%5) end
assert(calls==2 and data.coins==47)

-- Project the cake into the square game view. Check the bottom edge and
-- corners of every berry at rest and at the top of the 0.48 stud drop.
local eye,aim=lens.CFrame.eye,lens.CFrame.aim
local dy,dz=eye.Y-aim.Y,eye.Z-aim.Z
local dist=math.sqrt(dy^2+dz^2)
local function inFrame(x,y,z)
	y-=aim.Y
	local depth=dist-(dy*y+dz*z)/dist
	local radius=depth*math.tan(math.rad(lens.FieldOfView/2))
	assert(math.max(math.abs(x),math.abs((dz*y-dy*z)/dist))<radius*0.92)
end
for i=1,64 do
	local a=i*math.pi/32
	for _,y in {0,top} do inFrame(0.97*math.cos(a),y,0.97*math.sin(a)) end
end
for _,berry in berries do
	local p,size=berry.CFrame,berry.Size
	for _,x in {-0.5,0.5} do
		for _,z in {-0.5,0.5} do
			for _,y in {-size.Y/2,size.Y/2+0.48} do inFrame(p.X+x*size.X,p.Y+y,p.Z+z*size.Z) end
		end
	end
end
