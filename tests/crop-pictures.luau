-- Exercise every pantry and garden model and the real viewport code. The loading
-- fallback is exercised separately in garden-travel.
Enum.NormalId,Enum.SurfaceGuiSizingMode,Enum.Font={},{},{}
UDim2.fromScale=point
local IngredientModels={}
--[[Crops]]
local folder=Instance.new("Folder")
local names={Strawberries="Berry",RedBeans="Bean",Cocoa="PodHalf",Pistachios="Kernel",Matcha="Whisk",
	Flour="SackMouth",RiceFlour="ScoopBowl",Butter="ButterCurl",Eggs="Egg",
	Milk="MilkInside",Sugar="SugarCube",Honey="DipperRidge"}
local seen=0
function folder:FindFirstChild(id)
	seen+=1
	local source=self[id]
	assert(source and source[names[id]])
	return source
end
local ReplicatedStorage={FindFirstChild=function(_,name)
	assert(name=="IngredientPreviews")
	return folder
end}
local UDim2={fromOffset=point}
local Widgets={corner=noop}
local Ingredients=(function() --[[Ingredients]] end)()
local function isModel(_,class) return class=="Model" end
local function clone(self)
	local copy=Instance.new("Model")
	copy.Name=self.Name
	copy.GetBoundingBox=function() return {Position=point()},{Magnitude=2} end
	return copy
end
for _,crop in Ingredients.List do
	local model=IngredientModels.build(crop.id,folder,point())
	model.IsA,model.Clone=isModel,clone
	local totals={}
	for _,v in model.children do
		assert(v.Anchored and not v.CanTouch and not v.CanCollide and v.Color)
		totals[v.Name]=(totals[v.Name] or 0)+1
	end
	if crop.id=="Eggs" then
		assert(totals.Upright==12 and totals.Handle==12 and totals.Egg==5 and totals.WickerBand==3)
		local x,y=0.72,0.64
		for _,part in model.children do
			if part.Name=="Handle" then
				local nx,ny=part.CFrame.X*2-x,part.CFrame.Y*2-y
				local distance=math.sqrt((nx-x)^2+(ny-y)^2)
				assert(distance<part.Size.X and part.Size.X-distance<0.03)
				assert(math.abs((nx/0.72)^2+((ny-0.64)/0.94)^2-1)<0.0001)
				x,y=nx,ny
			end
		end
		assert(math.abs(x+0.72)<0.0001 and math.abs(y-0.64)<0.0001)
	elseif crop.id=="Strawberries" then
		assert(totals.Willow==10 and totals.Binding==8 and totals.Berry==6 and totals.Cap==12)
		assert(math.abs(model.Punnet.CFrame.Y-model.Punnet.Size.Y/2)<0.001)
	end
end
mt.__add=function(a,b) return point(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
Vector3.new=function(x,y,z)
	local v=point(x,y,z)
	v.Unit=point(x,y,z)
	return v
end
CFrame.lookAt=function(pos) return pos end
--[[Picture]]
for _,crop in Ingredients.List do
	local row=Instance.new("Frame")
	row.Icon={Visible=true}
	function row:FindFirstChild(name) return self[name] end
	ingredientRowPicture(row,crop.id)
	local pic=row.Picture
	assert(not row.Icon.Visible and pic.Size.X==56 and pic.Size.Y==56)
	assert(pic.CurrentCamera.Parent==pic and pic[crop.id]~=folder[crop.id])
	assert(pic[crop.id].Parent==pic and folder[crop.id].Parent==folder)
end
assert(seen==12)
