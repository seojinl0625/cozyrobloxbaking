-- Drive prompt replacements through the real customer loop. Keep old
-- callbacks around to simulate a queued touch after a prompt disappears.
local function reset(item)
	table.clear(guidance)
	recipe,clock,trigger,changed,paid,receipts,served=item,0,nil,0,0,0,0
	data={coins=0,upgrades={},stats={sold=0,earned=0},showcase={},goods={},enchanted={},
		pot={choice=item.id,added={Flour=1}},ovens={},workers={}}
end
local function run()
	local state={customers={},reserved={}}
	visit(player,plot,state,1)
	assert(model.dead and not next(state.customers) and not next(state.reserved))
	assert(model.PrimaryPart:GetAttribute("CounterRound")==nil)
end
local function current(label)
	local p=model.PrimaryPart:FindFirstChild("ProximityPrompt")
	assert(p and p.ActionText==label and p:GetAttribute("TreatIcon")==recipe.icon)
	assert(p:GetAttribute("OrderRecipe")==recipe.id and p:GetAttribute("CounterRound")==1)
	assert(model.PrimaryPart:GetAttribute("CounterRound")==1 and p:GetAttribute("CounterSpot")==1)
	return p
end
-- Use the real billboard here. The visit loop above still uses its
-- lightweight checkout stub for clock and prompt tests.
local UDim={new=point}
UDim2.new=function(_,x,_,y) return point(x,y) end
--[[OrderCard]]
for index,item in Recipes.List do
	reset(item)
	local id=item.id
	local root=Instance.new("Part")
	local text=bubble({model={PrimaryPart=root},vip=index%2==0})
	assert(text.Parent.Parent==root.Order and root.Order.ClipsDescendants==false)
	local picture=showOrder(text,{name="The Fairy Godmother"},item)
	assert(picture.Text==item.icon and picture.TextSize==34)
	assert(picture.Position.X+picture.Size.X<=text.Position.X)
	assert(text.Position.Y>=9 and text.Position.Y+text.Size.Y<=60)
	assert(text.Position.X+text.Size.X<=230 and text.Text:find(item.name,1,true))
	local browsing,bar=bubble({model={PrimaryPart=root},vip=true})
	local choice=showOrder(browsing,{name="The Fairy Godmother"},item,true)
	assert(choice.Text==item.icon and choice.TextSize==34 and browsing.TextScaled)
	assert(browsing.Text=="The Fairy Godmother likes\n"..item.name.."!" and text.Text:find("please!"))
	assert(choice.Position.X+choice.Size.X<=browsing.Position.X and browsing.Position.Y+browsing.Size.Y<=60)
	local previous
	task.wait=function(dt)
		if dt~=0.5 then return end
		clock+=dt
		assert(clock<=4 and not model.PicnicTray and data.coins==0)
		if clock==0.5 then
			current("Find pot")
			trigger({UserId=8})
			assert(#guidance==0)
			trigger(player)
			assert(#guidance==1 and guidance[1]=="Pot" and data.pot.added.Flour==1)
			previous=trigger
			data.pot={recipeId=id,readyAt=clock+3}
			trigger(player)
			assert(#guidance==1)
		elseif clock==1 then
			current("Find oven")
			previous(player)
			trigger(player)
			assert(#guidance==2 and guidance[2]=="Oven")
			data.pot={}
			data.ovens["2"]={recipeId=id,readyAt=clock}
		elseif clock==1.5 then
			current("Find oven")
			trigger(player)
			assert(#guidance==3 and guidance[3]=="Oven")
			previous=trigger
			data.ovens={}
			data.goods[id],data.enchanted[id]=1,1
			trigger(player)
			assert(data.goods[id]==1 and #guidance==3)
		elseif clock==2 then
			current("Serve 1")
			previous(player)
			trigger(player) -- rapid second tap on replacement
			assert(data.goods[id]==1)
			previous=trigger
			data.goods[id]=nil
			trigger(player)
			assert(data.enchanted[id]==1)
		elseif clock==2.5 then
			current("Use gold?")
			previous(player)
			trigger(player)
			current("Keep gold")
			trigger(player)
			assert(data.enchanted[id]==1)
		elseif clock==3 then
			current("Use gold?")
			trigger(player)
			previous=model.PrimaryPart:FindFirstChild("GoldConfirm")
			assert(previous and previous.KeyboardKeyCode=="F" and previous.GamepadKeyCode=="Y")
			trigger(player)
			assert(previous.dead and data.enchanted[id]==1)
			trigger(player)
		else
			current("Keep gold")
			previous.fire(player)
			local confirm=model.PrimaryPart:FindFirstChild("GoldConfirm")
			confirm.fire({UserId=8})
			confirm.fire(player)
			confirm.fire(player)
			if clock==3.5 then assert(data.enchanted[id]==1 and not confirm.dead) end
		end
	end
	run()
	assert(changed==1 and receipts==1 and paid==1 and not data.enchanted[id] and #guidance==3)
end

-- A busy cashier never sends the player on a trip. No redirection if a
-- treat has just arrived on a shelf, or the visitor has run out of time.
reset(Recipes.ById.CountryBread)
data.workers.Cashier=true
task.wait=function(dt)
	if dt~=0.5 then return end
	clock+=dt
	assert(clock<=4 and not model.PicnicTray)
	if clock==4 then
		data.showcase["1:1"]={recipeId=recipe.id}
		trigger(player)
	end
end
run()
assert(#guidance==0 and served==0 and paid==1)
reset(Recipes.ById.CountryBread)
task.wait=function(dt) if dt==0.5 then clock+=dt assert(clock<=PATIENCE) end end
run()
trigger(player)
assert(clock==PATIENCE and #guidance==0 and changed==0 and paid==0)

-- Restock during the farewell. The outgoing cub can no longer buy,
-- and cannot clear a different visit when the goodbye finishes.
for _,replacement in {false,true} do
	reset(Recipes.ById.CountryBread)
	local item={recipeId=recipe.id,enchanted=true}
	local goodbye=false
	task.wait=function(dt)
		if dt==0.5 then
			clock+=dt
			assert(clock<=PATIENCE and player:GetAttribute("PipVisit")==model.Name)
		elseif dt==2.5 then
			assert(clock==PATIENCE and not player:GetAttribute("PipVisit"))
			assert(not model.PrimaryPart:GetAttribute("CounterRound"))
			data.showcase["1:1"]=item
			trigger(player)
			if replacement then player:SetAttribute("PipVisit","Pip_Next") end
			goodbye=true
		end
	end
	run()
	assert(goodbye and data.showcase["1:1"]==item and data.coins==0 and changed==0 and receipts==0)
	assert(player:GetAttribute("PipVisit")== (if replacement then "Pip_Next" else nil))
	player:SetAttribute("PipVisit",nil)
	-- The next visitor can now pick it up exactly once.
	task.wait=function() end
	run()
	assert(not next(data.showcase) and changed==1 and paid==1 and receipts==1 and data.stats.sold==1)
end

-- The short VIP visit keeps its original deadline. Queued controls
-- cannot start another trip once the shopper has left.
reset(Recipes.ById.CountryBread)
data.stats.sold=1
rng.NextNumber=function() return 0 end
Build.sparkleEmitter=noop
task.wait=function(dt)
	if dt~=0.5 then return end
	clock+=dt
	if clock==0.5 then trigger(player) end
	assert(clock<=VIP_PATIENCE)
end
run()
trigger(player)
assert(clock==VIP_PATIENCE and #guidance==1 and guidance[1]=="Pot" and paid==0)

-- A free direction or Keep can be followed immediately by a different
-- guest's plain sale in the same screen position. Require a fresh press.
for _,step in {"Pot","Oven","Enchanted"} do
	reset(Recipes.ById.CountryBread)
	local state={customers={},reserved={}}
	local function guest(n)
		local c={player=player,model=Characters.build(),recipeId=recipe.id,spot=n,visitor=PIP}
		local root=c.model.PrimaryPart
		root:SetAttribute("CounterRound",1)
		root:SetAttribute("Owner",7)
		root:SetAttribute("BakeryStation","Customer")
		return c
	end
	local a=guest(1)
	if step=="Oven" then data.ovens["1"]={recipeId=recipe.id,readyAt=5}
	elseif step=="Enchanted" then data.enchanted.CountryBread=1 end
	local find=makeOrderPrompt(a,state,step,false)
	find.fire(player)
	if step=="Enchanted" then
		assert(state.gold)
		clock=1
		find.fire(player)
		assert(not state.gold and data.enchanted.CountryBread==1)
	else
		assert(guidance[1]==step)
	end
	data.goods.CountryBread=1
	local b=guest(2)
	local serve=makeOrderPrompt(b,state,"Serve",false)
	clock+=0.59
	serve.fire(player)
	assert(not b.served and data.goods.CountryBread==1 and paid==0)
	clock+=0.02
	serve.fire(player)
	assert(b.served and not data.goods.CountryBread and paid==1)
end

-- A second press can hit a different guest while the first pill vanishes.
-- Even a valid enchanted sale must wait for a new tap after the pause.
do
	reset(Recipes.ById.CountryBread)
	local state={customers={},reserved={}}
	local function ready(index,step)
		local guest={player=player,model=Characters.build(),recipeId=recipe.id,spot=index,visitor=PIP}
		guest.model.PrimaryPart:SetAttribute("CounterRound",1)
		guest.model.PrimaryPart:SetAttribute("Owner",7)
		guest.model.PrimaryPart:SetAttribute("BakeryStation","Customer")
		local p=makeOrderPrompt(guest,state,step,false)
		assert(p:GetAttribute("CounterSpot")==index)
		return guest,trigger
	end
	local first,serve=ready(1,"Serve")
	local second,gold=ready(2,"Enchanted")
	data.goods.CountryBread,data.enchanted.CountryBread=1,1
	model=first.model
	serve(player)
	assert(first.served and changed==1 and paid==1 and not data.goods.CountryBread)
	model=second.model
	local balance=data.coins
	for _,time in {0,0.15,0.59} do
		clock=time
		gold(player)
		assert(not second.served and changed==1 and paid==1 and data.coins==balance and data.enchanted.CountryBread==1)
	end
	clock,priorCoins=0.61,balance
	gold(player)
	assert(not second.served and state.gold)
	clock+=1
	state.gold.confirm.fire(player)
	assert(second.served and paid==2 and not data.enchanted.CountryBread and data.stats.sold==2)
end

-- A Keep tap or any change to the live offer invalidates the old F / Y
-- callback, even if the next order looks identical.
do
	local avatar=player.Character
	local id="CountryBread"
	for _,reason in {"keep","timeout","far","respawn","left","plain","quantity","case","owner","round","switch"} do
		reset(Recipes.ById[id])
		data.enchanted[id]=2
		local state={customers={},reserved={}}
		local function guest(n)
			local c={player=player,model=Characters.build(),recipeId=id,spot=n,visitor=PIP}
			local root=c.model.PrimaryPart
			root:SetAttribute("Owner",7)
			root:SetAttribute("BakeryStation","Customer")
			root:SetAttribute("CounterRound",1)
			local p=makeOrderPrompt(c,state,"Enchanted",false)
			p.fire(player)
			assert(state.gold and p.ActionText=="Keep gold")
			return c,p,root
		end
		local c,p,root=guest(1)
		local confirm=state.gold.confirm
		clock=1
		if reason=="keep" then p.fire(player)
		elseif reason=="timeout" then clock=12
		elseif reason=="far" then body.Position=point(12.01,0,0)
		elseif reason=="respawn" then player.Character=nil
		elseif reason=="left" then c.gone=true
		elseif reason=="plain" then data.goods[id]=1
		elseif reason=="quantity" then data.enchanted[id]=1
		elseif reason=="case" then data.showcase["1:1"]={recipeId=id}
		elseif reason=="owner" then root:SetAttribute("Owner",8)
		elseif reason=="round" then root:SetAttribute("CounterRound",2)
		else guest(2) end
		confirm.fire(player)
		assert(confirm.dead and p.ActionText=="Use gold?" and not c.served)
		assert(data.coins==0 and paid==0 and changed==0 and data.enchanted[id]==(if reason=="quantity" then 1 else 2))
		if reason=="switch" then assert(state.gold and state.gold.customer.spot==2) else assert(not state.gold) end
		player.Character,body.Position=avatar,point()
	end
end

priorCoins=0
-- Use both clocks. The customer counts half-second steps, while the
-- original collection deadline is measured on the server's clock.
for _,vip in {false,true} do
	for _,gold in {false,true} do
		for _,path in {"serve","expire","depleted","untracked","early"} do
			local id="CountryBread"
			reset(Recipes.ById[id])
			data.stats.sold,data.stats.baked,data.stats.enchanted=1,0,0
			data.pot={}
			data.workers.Cashier=path~="untracked" and path~="early"
			rng.NextNumber=function() return if vip then 0 else 1 end
			bakeRng.NextNumber=function() return if gold then 0 else 1 end
			local normal=if vip then VIP_PATIENCE else PATIENCE
			local pickupAt=if path=="early" then 2 else normal-0.5
			local finish=if path=="untracked" or path=="early" then normal
				elseif path=="serve" then pickupAt+9.5
				elseif path=="depleted" then pickupAt+2 else pickupAt+10
			local bag=if gold then data.enchanted else data.goods
			local confirm
			body.Position=point()
			task.wait=function(dt)
				if dt~=0.5 then return end
				clock+=dt
				now+=dt
				assert(clock<=finish and paid==0 and not model.PicnicTray,path)
				if clock==0.5 then
					if path~="untracked" then trigger(player) end
					body.Position=point(25,0,0)
				end
				if clock==pickupAt then
					data.ovens["1"]={recipeId=id,readyAt=now}
					assert(actions.CollectAll(player,data))
					assert(bag[id]==1)
					if path~="untracked" and path~="early" then
						data.showcase["1:1"]={recipeId="StrawberryTart"}
					end
				end
				local elapsed=clock-pickupAt
				if elapsed>0 then
					local portion=patienceBar.Size.X
					assert(portion>=0 and portion<=1)
					if path~="untracked" and path~="early" then
						assert(patienceBar.BackgroundColor3==Palette.Gilt)
						assert(math.abs(portion-(10-elapsed+0.5)/10)<0.001)
					end
				end
				if path=="expire" and elapsed==3 then
					data.ovens["1"]={recipeId=id,readyAt=now}
					assert(actions.Collect(player,data,1) and bag[id]==2)
				elseif path=="depleted" and elapsed==2 then
					bag[id]=nil
				elseif path=="serve" or path=="expire" then
					if elapsed==7 then
						body.Position=point()
						if gold then
							current("Use gold?")
							trigger(player)
							current("Keep gold")
							trigger(player)
							assert(bag[id] and paid==0)
						end
					elseif elapsed==8 and gold then
						trigger(player)
						confirm=model.PrimaryPart:FindFirstChild("GoldConfirm")
						assert(confirm)
						confirm.fire(player)
						assert(paid==0)
					elseif elapsed==9.5 and path=="serve" then
						if gold then confirm.fire(player) else trigger(player) end
					end
				end
			end
			run()
			trigger(player)
			if confirm then confirm.fire(player) end
			local sales=if path=="serve" then 1 else 0
			assert(clock==finish and paid==sales and changed==sales and served==0)
			assert(data.stats.sold==1+sales)
			if path=="expire" then assert(bag[id]==2 and data.showcase["1:1"]) end
			if path=="serve" or path=="depleted" then assert(not bag[id]) end
			assert(select(2,Carry.guestTurn(player,data))==nil)
		end
	end
end
