-- Run full guest visits with Bramble. A Serve prompt may appear long after arrival.
--[[Held]]
local held
function player.Character:FindFirstChildOfClass(class) assert(class=="Tool") return held end
local function check(path,at)
	local id="CountryBread"
	recipe,clock,trigger,changed,paid,receipts,served=Recipes.ById[id],0,nil,0,0,0,0
	data={coins=0,upgrades={},stats={sold=0,earned=0},showcase={},goods={},enchanted={[id]=1},
		pot={},ovens={},workers={Cashier=true}}
	if path~="late" then data.goods[id]=if path=="extra" then 2 else 1 end
	body.Position=point(if path=="away" or path=="returned" then 12.1 else 12,0,0)
	if path=="returned" then Carry.takenBack(player,id,Workers.FirstTurnSeconds) end
	held=nil
	if path=="extra" or path=="unequip" or path=="manual" or path=="gold" then
		held={TreatId=id,Enchanted=path=="gold",GetAttribute=function(self,k) return self[k] end}
	end
	local state={customers={},reserved={}}
	task.wait=function(dt)
		if dt~=0.5 then return end
		clock+=dt
		if path=="returned" then now+=dt end
		assert(clock<=at and paid==0)
		if path=="late" and clock==5 then data.goods[id]=1 end
		if path=="leave" and clock==4 then body.Position=point(20,0,0) end
		if path=="unequip" and clock==12 then held=nil end
		if path=="manual" and clock==12 then trigger(player) end
	end
	visit(player,plot,state,1)
	trigger(player)
	assert(clock==at and changed==1 and paid==1 and receipts==1 and data.stats.sold==1)
	assert(served==(if path=="manual" then 0 else 1))
	assert(state.nextCounterTap>clock and data.enchanted[id]==1)
	assert(data.goods[id]==(if path=="extra" then 1 else nil))
end
check("near",10)
check("late",15)
check("away",3)
check("leave",4)
check("extra",10)
check("gold",10)
check("unequip",12)
check("manual",12)
check("returned",10)

-- Start with a real Find button, then collect away from the counter.
-- The selected guest stays put even while a helper stocks another pastry.
for _,path in {"walk","manual","away","wrongPlayer","twin","spare"} do
	local id="CountryBread"
	recipe,clock,trigger,changed,paid,receipts,served=Recipes.ById[id],0,nil,0,0,0,0
	data={coins=0,upgrades={},stats={sold=0,earned=0,baked=0},showcase={},goods={},enchanted={},
		pot={},ovens={},workers={Cashier=true}}
	body.Position=point()
	held=nil
	table.clear(guidance)
	local state={customers={},reserved={}}
	local matching=path=="walk" or path=="manual"
	local deadline=if path=="manual" then 5 elseif path=="walk" or path=="twin" then 12 else 3
	task.wait=function(dt)
		if dt~=0.5 then return end
		clock+=dt
		now+=dt
		assert(clock<=deadline and paid==0)
		if clock==0.5 then
			if path=="away" then body.Position=point(12.1,0,0) end
			if matching or path=="away" then
				trigger(player)
			elseif path=="wrongPlayer" then
				trigger({UserId=8})
			else
				local other=Instance.new("Part")
				other.Parent=model
				other:SetAttribute("Owner",7)
				other:SetAttribute("CounterRound",1)
				other:SetAttribute("BakeryStation","Customer")
				Carry.trackGuest(player,other,id,Workers.FirstTurnSeconds)
			end
			assert(#guidance==(if matching then 1 else 0))
			body.Position=point(30,0,0)
		elseif clock==2 then
			data.ovens["1"]={recipeId=id,readyAt=now}
			assert(actions.CollectAll(player,data))
			if path=="spare" then data.goods[id]=2 end
		elseif clock==3 and matching then
			data.showcase["1:1"]={recipeId="StrawberryTart"}
		elseif clock==5 and path=="manual" then
			body.Position=point()
			trigger(player)
		elseif clock==8 then
			data.showcase={}
		end
	end
	visit(player,plot,state,1)
	assert(clock==deadline and paid==1 and changed==1 and data.stats.baked==1)
	assert(served==(if path=="manual" then 0 else 1))
	assert(data.goods[id]==(if path=="spare" then 1 else nil))
	assert(Carry.guestTurn(player,data)==(if path=="spare" then id else nil) and data.stats.sold==1,path)
end
