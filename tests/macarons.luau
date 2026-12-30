-- Check each sandwich in the actual tray model, regardless of replication order.
local centers={{-0.52,0.30},{0.52,0.30},{0,-0.60}}
local function near(a,b) return math.abs(a-b)<0.0001 end
for i,a in centers do
	local group={}
	local radius=0
	for _,part in macaronSample:GetChildren() do
		if part.CFrame.X~=a[1] or part.CFrame.Z~=a[2] then continue end
		group[part.Name]=part
		radius=math.max(radius,part.Size.Z/2)
		local fixed=part.Name=="ShellBottom" or part.Name=="LowerFoot"
		assert(part:GetAttribute("MacaronStep")==(if fixed then nil else i))
		assert(not part.CanCollide and not part.CanTouch and not part.CanQuery)
	end
	assert(radius<0.5 and (math.sqrt(a[1]^2+a[2]^2)+radius)*0.45<1.11/2)
	for j,b in centers do
		if i~=j then assert((a[1]-b[1])^2+(a[2]-b[2])^2>1) end
	end
	local lower,upper,cream=group.LowerFoot,group.UpperFoot,group.Filling
	assert(near(group.ShellBottom.CFrame.Y,group.ShellBottom.Size.Y/2))
	assert(group.ShellBottom.Color==group.ShellTop.Color)
	assert(near(lower.CFrame.Y+lower.Size.X/2,cream.CFrame.Y-cream.Size.X/2))
	assert(near(upper.CFrame.Y-upper.Size.X/2,cream.CFrame.Y+cream.Size.X/2))
	assert(math.abs(lower.CFrame.Y-group.ShellBottom.CFrame.Y)<lower.Size.X/2)
	assert(math.abs(upper.CFrame.Y-group.ShellTop.CFrame.Y)<upper.Size.X/2)
end
local sample,recipeId,verb,stepKey,steps,baseCount=macaronSample,"Macarons","Stack","MacaronStep",3,6
