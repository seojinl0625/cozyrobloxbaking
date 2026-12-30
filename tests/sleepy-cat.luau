-- Use the real room and part builders with a lightweight instance recorder.
local pieces, furniture, Build, Palette = {}, {}, {}, {}
local Color3={fromRGB=vector.create}
local Enum={Material={},PartType={},SurfaceType={},MeshType={}}
local Instance={new=function(class)
	local object={ClassName=class}
	if class~="SpecialMesh" then table.insert(pieces,object) end
	return object
end}
local function typeof(value) return if type(value)=="vector" then "Vector3" else type(value) end
--[[Build]]
local ball,cylinder,ghost=Build.ball,Build.cylinder,Build.ghost
--[[Cat]]
local model={}
furniture.SleepyCat(model)
local counts={}
for _,p in pieces do
	counts[p.Name]=(counts[p.Name] or 0)+1
	assert(p.Parent==model and p.Anchored and p.CFrame.Position.Y>0)
	if p.Name~="Basket" and p.Name~="Cushion" then
		assert(p.CanCollide==false and p.CanTouch==false and p.CanQuery==false and p.CastShadow==false)
	end
end
assert(#pieces<=18 and counts.CatEar==2 and counts.SleepingEye==2 and counts.CatPaw==2)
assert(counts.TailTip==1 and counts.CatNose==1 and counts.BasketRim==1)
