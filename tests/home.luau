-- Exercise the production plot assignment against all six rotated cottages.
local Village, Equipment = {}, {build=function() return nil end,destroy=function() end}
local PlayerData={get=function() return nil end}
local function noop() end
local showItems,showGarden,showDecor,showCases,showWorkers=noop,noop,noop,noop,noop
local function warn() end
local VACANT,EMPTY_SIGN=0,"Empty"
local VILLAGE_RADIUS=Constants.VillageRadius
local plots,plotOf={},{}
frame.__index=frame
function frame:PointToObjectSpace(p)
	local d=p-self.Position
	return v(vector.dot(d,self.RightVector),d.Y,-vector.dot(d,self.LookVector))
end
--[[Fence]]
--[[Layout]]
--[[Owner]]
--[[Claim]]
--[[Away]]
local function attr(self,k,value) self[k]=value end
local function baker(id)
	return {UserId=id,Name="TestBaker",DisplayName="Baker",SetAttribute=attr}
end
local poses=plotCFrames(Constants.PlotCount)
local players={}
for i,pose in poses do
	local model={SetAttribute=attr,GetPivot=function() return pose end}
	local plot={model=model,stations={{SetAttribute=attr}},signs={{}},spawn={}}
	plots[i]=plot
	local player=baker(i)
	players[i]=player
	claim(player)
	local gate=player.BakeryGate
	assert(player.RespawnLocation==plot.spawn and model.Owner==i and plot.stations[1].Owner==i)
	local fence=Village.yardFenceZ(Constants.YardDepth)
	local expected=(pose*CFrame.new(0,4,fence)).Position
	assert(vector.magnitude(gate.Position-expected)<0.001)
	assert(math.abs(vector.magnitude(v(expected.X,0,expected.Z))-(VILLAGE_RADIUS-fence))<0.001)
	for _,localPoint in {v(-29,3,-23),v(28,3,-23),v(0,3,15),v(61,3,27),v(-50,3,35),v(0,3,fence-1)} do
		assert(not awayFromHome(gate,(pose*CFrame.new(localPoint)).Position,true))
	end
	assert(awayFromHome(gate,v(0,3,0),false))
	for j,other in poses do
		if i~=j then assert(awayFromHome(gate,other.Position,false)) end
	end
	local edge=(pose*CFrame.new(0,3,fence+4)).Position
	assert(awayFromHome(gate,edge,true) and not awayFromHome(gate,edge,false))
	assert(awayFromHome(gate,(pose*CFrame.new(0,3,Constants.YardDepth)).Position,false))
end
local visitor=baker(99)
claim(visitor)
assert(visitor.RespawnLocation==plots[1].spawn and not visitor.BakeryGate)
local oldGate=players[3].BakeryGate
release(players[3])
assert(not players[3].BakeryGate and not plots[3].owner and plots[3].model.Owner==VACANT)
claim(visitor)
assert(plots[3].owner==visitor and visitor.BakeryGate.Position==oldGate.Position)
assert(players[1].BakeryGate.Position~=visitor.BakeryGate.Position)
