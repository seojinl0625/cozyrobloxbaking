-- Exercise the market and PeddlerCart builders with a horizontal coordinate frame.
-- Rotations of decorative meshes don't affect their centre or the shopping prompts.
local Vector3 = {new=vector.create}
local v = Vector3.new
local CFrame, frame = {}, {}
local function pose(p, forward)
	return setmetatable({Position=p, LookVector=forward, RightVector=v(-forward.Z,0,forward.X)},frame)
end
function CFrame.new(x,y,z)
	return pose(if type(x)=="vector" then x else v(x,y,z),v(0,0,-1))
end
function CFrame.lookAt(p,q) return pose(p,vector.normalize(q-p)) end
function CFrame.Angles() return CFrame.new(0,0,0) end
frame.__mul=function(a,b)
	local d=b.Position
	return pose(a.Position + a.RightVector*d.X + v(0,d.Y,0) - a.LookVector*d.Z,a.LookVector)
end
local Constants=(function() --[[Constants]] end)()
local Palette, Ornaments, UDim2 = {}, {}, {fromScale=function() end}
local Enum = {Material={},PartType={},NormalId={},SurfaceGuiSizingMode={},ProximityPromptExclusivity={}}
local Instance={new=function() return {GetDescendants=function() return {} end} end}
local IngredientModels = {build=function() return {} end}
local Ingredients=(function() --[[Ingredients]] end)()
local parts, counters, prompts = {}, {}, {}
local function part(_,name,size,cf)
	local p={Position=cf.Position, Size=size, SetAttribute=function(self,k,v) self[k]=v end, AddTag=function() end}
	parts[name]=parts[name] or {}
	table.insert(parts[name],p)
	return p
end
local function cylinder(parent,name,h,w,p) return part(parent,name,v(h,w,w),CFrame.new(p)) end
local function noop() end
local Build = {part=part, ball=part, cylinder=noop, light=noop, strand=noop, storySign=noop,
	ghost=function(p) return p end, station=function(p,id,action)
		assert(id=="CartItem" and p.CartIndex==#prompts+1)
		local item=Ingredients.ById[p.IngredientId]
		assert(action=="Look • "..item.icon.." "..item.name.." • "..item.price.." "..Constants.CurrencyIcon)
		table.insert(prompts,p)
		return p
	end}
local Village = {lampPost=noop, bench=noop, flowerPatch=noop, tree=noop, wishingWell=noop, bunting=noop}
local PeddlerCart=(function()
	--[[PeddlerCart]]
end)()
--[[Village]]
stall=function(_,cf) table.insert(counters,cf.Position) end

local centre = v(0,0,0)
local entrance = setmetatable({X=1,Z=0,Unit=v(1,0,0)},{__add=function(p,d) return p+d.Unit end})
Village.market({},centre,entrance)
assert(#parts.CartBlocker==1 and #counters==6 and #prompts==7)
local plaza, block = parts.Plaza[1], parts.CartBlocker[1]
local surface = plaza.Position.Y + plaza.Size.X/2
local radius = plaza.Size.Y/2
local cart = v(block.Position.X,0,block.Position.Z)
local inward = vector.normalize(centre-cart)
local along = v(inward.Z,0,-inward.X)
assert(vector.magnitude(cart)>radius-5)
assert(vector.dot(parts.CartSign[1].Position-cart,inward)>2.5)
assert(#parts.Wheel==4 and #parts.WheelChock==2)
for _,name in {"Wheel","WheelChock"} do
	for _,p in parts[name] do assert(math.abs(p.Position.Y-p.Size.Y/2-surface)<0.001) end
end
for _,chock in parts.WheelChock do
	local gap = math.huge
	for _,wheel in parts.Wheel do
		local delta = wheel.Position-chock.Position
		if math.abs(vector.dot(delta,inward))<0.01 then
			local x = math.abs(vector.dot(delta,along))-chock.Size.X/2
			local y = delta.Y-chock.Size.Y/2
			gap = math.min(gap,math.sqrt(x*x+y*y)-wheel.Size.Y/2)
		end
	end
	assert(math.abs(gap)<0.001)
end
for _,p in parts.Handle do assert(p.Position.Y-p.Size.Y/2>surface+2) end

-- Allow for the folded handle and canopy overhang beyond the collision box.
-- Keep the six-stud gravel lanes and their edging clear through the square.
for _,x in {-6,6} do
	for _,z in {-2.9,2.9} do
		local corner = cart + along*x + inward*z
		assert(vector.magnitude(corner)<radius)
		for i=0,5 do
			local a = i*math.pi/3
			local across = v(-math.sin(a),0,math.cos(a))
			assert(vector.dot(corner,across)*math.sign(vector.dot(cart,across))>4)
		end
	end
end
local function clearance(p)
	local x = math.max(0,math.abs(vector.dot(p-cart,along))-6)
	local z = math.max(0,math.abs(vector.dot(p-cart,inward))-2.9)
	return math.sqrt(x*x+z*z)
end
for _,counter in counters do assert(clearance(counter)>8) end
for _,post in parts.ArchPost do assert(clearance(post.Position)-post.Size.Y/2>3) end

-- A small avatar standing in the middle of the shopping aisle can open
-- the cart without competing prompts from the well or the nearby stalls.
local shopper = cart + inward*4.5 + v(0,2,0)
assert(4.5-block.Size.Z/2>=1.5 and vector.magnitude(shopper)>12)
for _,counter in counters do assert(vector.magnitude(shopper-counter)>12) end
for _,p in prompts do
	local facing = shopper + along*vector.dot(p.Position-cart,along)
	assert(vector.magnitude(facing-p.Position)<p.MaxActivationDistance)
	assert(p.MaxActivationDistance==Constants.CartReach and Constants.CartReach==7)
end
