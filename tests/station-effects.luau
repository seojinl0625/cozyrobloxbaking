-- The real remote dispatch and prompt handler share the tagged station set.
local Constants=(function() --[[Constants]] end)()
local now,scans=100.25,0
local Workspace={GetServerTimeNow=function() return now end}
local stations,stalls={},{}
local CollectionService={GetTagged=function(_,tag)
	if tag==Constants.StallTag then return stalls end
	assert(tag==Constants.StationTag)
	scans+=1
	return stations
end}
local function pos(x)
	return setmetatable({x=x},{__sub=function(a,b) return {Magnitude=math.abs(a.x-b.x)} end})
end
local function station(kind,owner)
	local h={BakeryStation=kind,Owner=owner,bursts=0,live=true,Position=pos(0),
		GetAttribute=function(self,key) return self[key] end,
		IsA=function(_,name) return name=="BasePart" end,
		IsDescendantOf=function(self,parent) return parent==Workspace and self.live end}
	function h:AddTag(tag)
		if tag==Constants.StallTag then table.insert(stalls,self) return end
		assert(tag==Constants.StationTag)
		if not table.find(stations,self) then table.insert(stations,self) end
	end
	function h:FindFirstChild(name)
		assert(name=="Sparkle")
		return {IsA=function(_,class) return class=="ParticleEmitter" end,
			Emit=function(_,n) assert(n==24) self.bursts+=1 end}
	end
	return h
end
local root=station("Root",7)
local player={UserId=7,Character={FindFirstChild=function() return root end}}
local Players={LocalPlayer=player}
local task={spawn=function(fn,...) fn(...) end}
local request={}
local accept=true
local Bakery={handle=function(_,action,kind,_,holder)
	if action=="Quick" then assert(kind=="Case" and holder.BakeryStation=="Case") end
	return accept
end,caseSettling=function() return false end,needsChoice=function() end,QuickStations={Case=true}}
--[[Sparkle]]
--[[Hook]]
local function connect(h)
	local trigger
	hookPrompt({IsA=function(_,name) return name=="ProximityPrompt" end,Parent=h,
		GetAttribute=function(_,key) return key=="Quick" end,
		Triggered={Connect=function(_,fn) trigger=fn end}})
	return trigger
end
-- A customer has its own short-lived Serve prompt and no station panel.
assert(not connect(station("Customer",7)) and #stations==0)
local pot,foreign,hidden,detached=station("Pot",7),station("Pot",8),station("Pot",7),station("Pot",7)
hidden.Hidden=true
detached.live=false
for _,h in {pot,foreign,hidden,detached} do connect(h) end
local case1,case2=station("Case",7),station("Case",7)
connect(case1)
local use=connect(case2)
use(player)
assert(case1.bursts==0 and case2.bursts==1 and scans==0)
accept=false
use(player)
assert(not request.OnServerInvoke(player,"BasketMix") and case2.bursts==1 and scans==0)
accept=true
assert(request.OnServerInvoke(player,"BasketMix") and request.OnServerInvoke(player,"MixPot"))
assert(pot.bursts==2 and foreign.bursts==0 and hidden.bursts==0 and detached.bursts==0 and scans==2)

-- A detached template cannot take precedence over the actual stall.
--[[ServerStall]]
--[[ClientStall]]
local template,stall=station("Stall"),station("Stall")
template.StallId,stall.StallId="Fruit","Fruit"
template.live=false
connect(template)
connect(stall)
assert(#stalls==2 and nearbyStall()=="Fruit")
root.Position=pos(12)
assert(nearbyStall()=="Fruit")
root.Position=pos(12.01)
assert(nearbyStall()=="")
root.Position=pos(0)
stall.live=false
assert(nearbyStall()=="")
--[[Clock]]
assert(serverNow()==100.25)
now=105
assert(serverNow()==105)
