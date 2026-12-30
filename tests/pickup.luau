-- Run the real order loop, stock removal, award, receipt dispatch and model
-- builders, including a prompt event delivered after a shopper changed plans.
local player=Instance.new("Player")
player.Name,player.UserId="Baker",7
local body=Instance.new("Part")
body.Name,body.Position="HumanoidRootPart",point()
player.Character=Instance.new("Model")
body.Parent=player.Character
mt.__sub=function(a,b) return {Magnitude=math.sqrt((a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2)} end
Enum.KeyCode={F="F",ButtonY="Y"}
local plot={GetPivot=function() return point() end}
local folder=Instance.new("Folder")
local model,trigger,mode,data,recipe,clock,changed,paid,receipts,served
local ENTRY={point(),point()}
mt.__add=function(a,b) return point(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
local Showcase={}
local bakery=Instance.new("Model")
local function part(...) return Build.part(...) end
--[[Positions]]
local Characters={build=function()
	model=Instance.new("Model")
	local root=Instance.new("Part")
	root.CFrame=point(0,2.5,0)
	root.Position=point()
	root.Parent=model
	model.PrimaryPart=root
	return model
end}
local PlayerData={get=function(p) assert(p==player) return data end,changed=function(p)
	assert(p==player and not model.PicnicTray)
	changed+=1
end}
local Shop={comfort=function() return 10 end}
local arrivals=0
local Plots={workerSays=function(p,who,text)
	assert(p==player)
	if who=="Crier" then
		assert(text=="Guest here!" and data.workers.Crier)
		arrivals+=1
	else
		assert(who=="Cashier" and text=="Served "..recipe.icon)
		served+=1
	end
end}
local bakeRng,patienceBar=rng,nil
local rng={NextInteger=function() return 1 end}
local walk,face,clearBubble=noop,noop,noop
local function bubble()
	local card=Instance.new("Frame")
	function card:FindFirstChildWhichIsA() return nil end
	local text=Instance.new("TextLabel")
	text.Parent=card
	patienceBar={}
	return text,patienceBar
end
local function chooseOrder() return recipe.id end
local priorCoins=0
local function coinPop(customer,total)
	assert(customer.served and changed==paid+1 and total==data.coins-priorCoins)
	assert(customer.model.PrimaryPart:GetAttribute("CounterRound")==nil)
	paid+=1
end
local notify={FireClient=function(_,who,message,item,amount)
	assert(who==player)
	if amount then
		assert(data.stats.sold>1 and item==recipe.icon and amount==data.coins-priorCoins)
		assert(message:find("+"..amount.." ✨",1,true))
	elseif item then
		assert(message=="Pip paid +"..data.coins.." ✨" and item==recipe.icon)
		receipts+=1
	end
end}
local signalNew=Instance.new
Instance.new=function(class)
	local obj=signalNew(class)
	if class=="ProximityPrompt" then
		obj.Name=class
		obj.Triggered={Connect=function(_,fn)
			obj.fire=fn
			if obj.Name~="GoldConfirm" then trigger=fn end
		end}
		function obj:Destroy() self.Parent=nil self.dead=true end
	end
	return obj
end
mt.__index=function(self,k) if k=="Position" then return self end end
CFrame.new=function(x,y,z) return if type(x)=="table" then x else point(x,y,z) end
CFrame.lookAt=function() return point() end
Enum.Font={}
UDim2.fromScale=point
UDim2.fromOffset=point
local os={clock=function() return clock end}
local guidance={}
local orderGuide={FireClient=function(_,who,event,target,order)
	assert(who==player and event=="OrderGuide" and order.Parent==model.PrimaryPart)
	assert(order:GetAttribute("OrderStep")==target and order:GetAttribute("TreatIcon")==recipe.icon)
	table.insert(guidance,target)
end}
local task={wait=function(seconds)
	if seconds==0.5 then
		clock+=seconds
		assert(clock<=10)
		trigger({UserId=8})
		assert(not model.PicnicTray and data.coins==0)
		if (mode=="manual" or mode=="cashier") and not data.goods[recipe.id] then
			-- Even with Bramble hired, only the baker can approve gold.
			if mode=="cashier" and clock<=3 then return end
			local confirm=model.PrimaryPart:FindFirstChild("GoldConfirm")
			if not confirm then
				trigger(player)
			else
				confirm.fire(player)
				confirm.fire(player)
			end
		elseif mode=="manual" then
			trigger(player)
			trigger(player)
		elseif mode=="switch" then
			data.showcase["1:1"]={recipeId=recipe.id,enchanted=true}
		end
	elseif seconds==1.8 and mode=="switch" then
		trigger(player)
		assert(not model.PicnicTray and data.coins==0 and data.goods[recipe.id]==2)
	end
end}
local Visitors={List={{id="Bear",name="Little Bear",icon="🐻",thanks="Thank you!"}}}
local Workers=(function() --[[Staff]] end)()
--[[Orders]]
-- End shared checkout setup
for _,item in Recipes.List do
	for _,path in {"case","manual","cashier","switch"} do
		for _,gold in {true,false} do
			mode,recipe,clock,trigger,changed,paid,receipts,served=path,item,0,nil,0,0,0,0
			local id=item.id
			data={coins=0,pot={},ovens={},upgrades={},stats={sold=0,earned=0},showcase={},goods={},enchanted={},
				workers={Cashier=path=="cashier",Crier=gold},breadStyle="Sun",tartStyle="Heart"}
			if path=="case" then data.showcase["1:1"]={recipeId=id,enchanted=gold} end
			if not gold or path=="switch" then data.goods[id]=2 end
			data.enchanted[id]=2
			local state={customers={},reserved={}}
			arrivals=0
			visit(player,plot,state,1)
			assert(arrivals==(if gold then 1 else 0))
			assert(model.dead and not next(state.customers) and not next(state.reserved) and not next(data.showcase))
			assert(changed==1 and paid==1 and receipts==1 and data.stats.sold==1 and not player:GetAttribute("PipVisit"))
			assert(served==(if path=="cashier" and not gold then 1 else 0))
			local counter=path=="manual" or path=="cashier"
			assert(data.enchanted[id]==(if counter and gold then 1 else 2))
			assert(data.goods[id]==(if counter and not gold then 1 elseif path=="switch" or not gold then 2 else nil))
			local special=gold or path=="switch"
			local price=math.floor(Upgrades.sellPrice(recipe.sellPrice,{},special)*1.25+0.5)
			assert(data.coins==price+math.floor(price*0.1+0.5) and data.stats.earned==data.coins)
			local tray=model.PicnicTray
			assert(tray and tray[id] and countParts(model,"PicnicTray")==1 and countParts(tray,"Grip")==2)
			assert(tray.Liner.Color==(if special then Palette.Starlight else Palette.Butter))
			assert(math.abs(tray.Board.CFrame.Y+0.05-(tray.Liner.CFrame.Y-0.02))<0.001)
			assert(math.abs(tray[id].WorldPivot.Y-tray.Liner.CFrame.Y-0.02)<0.001)
			if id=="CountryBread" then assert(countParts(tray,"OpenCrumb")==9) end
			if id=="StrawberryTart" then assert(countParts(tray,"HeartBerry")==10) end
			-- Test the entire sweep of the board, including an angled turn.
			-- The walker can stop up to 0.05 studs shy of its destination.
			local board=tray.Board
			local radius=math.sqrt((board.Size.X/2)^2+(math.abs(board.CFrame.Z)+board.Size.Z/2)^2)+0.05
			local cloth=bakery.Gingham
			local front=cloth.CFrame.Z+cloth.Size.Z/2
			for _,spot in SPOTS do assert(spot.Z-radius>front) end
			for i,case in Showcase.Cases do
				local stand=Showcase.standPosition(i)
				assert(stand.Z-radius>case.position.Z+DEPTH/2+0.1)
				assert(stand.Z-radius>front)
			end
			for _,part in tray:GetDescendants() do
				if part:IsA("BasePart") then
					assert(part.Massless and not part.Anchored and not part.CanTouch and not part.CanCollide and not part.CanQuery)
					assert(part.WeldConstraint.Part0==model.PrimaryPart and part.WeldConstraint.Part1==part)
				end
			end
		end
	end
end
