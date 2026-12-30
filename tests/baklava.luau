-- Each diamond fits on the plate, has no gaps between layers and carries
-- two pistachio pieces. Check the geometry of the actual preview model.
local sample,recipeId,verb,stepKey,steps,baseCount=baklavaSample,"Baklava","Honey","HoneyStep",5,16
local centers={{-0.45,0.45},{0.45,0.45},{0,0},{-0.45,-0.45},{0.45,-0.45}}
local function near(a,b) return math.abs(a-b)<0.0001 end
local dish=sample.Plate
assert(near(dish.CFrame.Y,dish.Size.X/2))
for step,a in centers do
	local stack,nuts={},{}
	for _,part in sample:GetChildren() do
		if part==dish then continue end
		local p=part.CFrame
		local tag=part:GetAttribute(stepKey)
		if part.Name=="Pistachio" then
			if tag==step then table.insert(nuts,part) end
		elseif p.X==a[1] and p.Z==a[2] then
			assert(tag==(if part.Name=="HoneyGlaze" then step else nil))
			assert(near(p.yaw,math.pi/4) and near(part.Size.X,part.Size.Z))
			table.insert(stack,part)
		end
	end
	table.sort(stack,function(a,b) return a.CFrame.Y<b.CFrame.Y end)
	assert(#stack==4 and stack[2].Name=="NutLayer" and stack[4].Name=="HoneyGlaze" and #nuts==2)
	local top=dish.CFrame.Y+dish.Size.X/2
	local span=stack[1].Size.X/math.sqrt(2)
	for _,part in stack do
		assert(near(part.Size.X/math.sqrt(2),span))
		assert(near(part.CFrame.Y-part.Size.Y/2,top))
		top+=part.Size.Y
	end
	for _,offset in {{span,0},{-span,0},{0,span},{0,-span}} do
		assert((a[1]+offset[1])^2+(a[2]+offset[2])^2<(dish.Size.Y/2)^2)
	end
	for j,b in centers do
		if j~=step then assert(math.abs(a[1]-b[1])+math.abs(a[2]-b[2])>2*span) end
	end
	for _,nut in nuts do
		local p=nut.CFrame
		assert(p.Y>top and p.Y-nut.Size.Y/2<=top)
		assert(math.abs(p.X-a[1])+math.abs(p.Z-a[2])+math.max(nut.Size.X,nut.Size.Z)/math.sqrt(2)<span)
	end
end
