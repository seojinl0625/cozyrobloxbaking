-- Run the real server clock for a full village day. Lighting can change
-- continuously, while each client only needs one deadline per phase.
local constants=(function() --[[Constants]] end)()
local now,beat,changes,looks=0,nil,{},0
local os={clock=function() return now end}
local task={spawn=function(fn,arg) fn(arg) end}
local Color3={fromRGB=function()
	return {Lerp=function(_,_,ratio)
		assert(ratio>=0 and ratio<=1)
		looks+=1
	end}
end}
local board={Name="OpenSignText",IsA=function(_,k) return k=="TextLabel" end}
local writes={IsNight=0,PhaseEndsAt=0}
local workspace={
	GetServerTimeNow=function() return 10000+now end,
	GetDescendants=function() return {board} end,
	SetAttribute=function(self,key,value)
		writes[key]+=1
		self[key]=value
	end,
}
local storage={WaitForChild=function(self) return self end}
local services={Workspace=workspace,ReplicatedStorage=storage,
	Lighting={FindFirstChildOfClass=function() end},
	RunService={Heartbeat={Connect=function(_,fn) beat=fn end}}}
local game={GetService=function(_,name) return services[name] end}
local function require(obj) assert(obj==storage) return constants end
local clock=(function() --[[DayNight]] end)()
clock.onChanged(function(night)
	assert(night==workspace.IsNight and night==clock.isNight())
	assert(board.Text==(if night then "Closed\nfor the night" else "Open!"))
	table.insert(changes,night)
end)
clock.start()
local day=constants.DaySeconds
local cycle=day+constants.NightSeconds
for i=1,cycle*10+5 do
	now=i/10
	beat(0.1)
	local night=now>=day and now<cycle
	assert(workspace.IsNight==night)
	local deadline=if night then cycle elseif now>=cycle then cycle+day else day
	assert(math.abs(workspace.PhaseEndsAt-10000-deadline)<0.001)
end
assert(#changes==3 and not changes[1] and changes[2] and not changes[3])
assert(writes.IsNight==3 and writes.PhaseEndsAt==3 and looks==2*(cycle*10+5))
