-- Drive the actual Notify listener, stack and star card. A bulk sale uses
-- the cash register. An ordinary server note should never award a stamp.
local function noop() end
local function xy(x,y) return {X=x,Y=y} end
local UDim2={new=function(_,x,_,y) return xy(x,y) end,fromOffset=xy,fromScale=xy}
local Vector2={new=xy}
local Enum={Font={},TextXAlignment={},TextYAlignment={},TextTruncate={},EasingStyle={},EasingDirection={}}
local TweenInfo={new=noop}
local TweenService={Create=function() return {Play=noop,Completed={Wait=noop}} end}
local function object(kind)
	local obj={children={}}
	function obj:IsA(k) return kind==k end
	function obj:GetChildren() return self.children end
	function obj:Destroy()
		table.remove(self.Parent.children,table.find(self.Parent.children,self))
		self.Parent=nil
	end
	return setmetatable(obj,{__newindex=function(self,k,v)
		if k=="Parent" then table.insert(v.children,self) end
		rawset(self,k,v)
	end})
end
local Instance={new=object}
local notifyStack=object("Frame")
local BakeryUI,Palette={},{}
local delays={}
local task={delay=function(t,f) delays[t]=f end}
local Widgets={corner=noop,stroke=noop,register=function(card,open) card.drawer=open end}
local InputHints={reword=function(x) return x end}
local receive
local notify={OnClientEvent={Connect=function(_,f) receive=f end}}
local UDim={new=xy}
local Vector3={new=xy}
Enum.FillDirection,Enum.SortOrder={},{}
Widgets.gradientStroke=noop
local hud,coinsLabel,wishesLabel=object("Frame"),nil,nil
local requestRemote={}
--[[FirstReceipt]]
for i,recipe in Recipes.List do
	local message="Pip paid +58 ✨"
	if i%2==0 then BakeryUI.notify("Wishes","Read "..i,"💌",6.5) end
	receive(message,recipe.icon)
	local receipt=notifyStack.children[#notifyStack.children]
	if i%2==1 then BakeryUI.notify("Wishes","Read "..i,"💌",6.5) end
	assert(#notifyStack.children==2 and receipt.Size.Y==62)
	local card=receipt.children[1]
	local seen={}
	for _,entry in card.children do
		assert(not entry.Active and not entry.Selectable)
		if entry.Name=="Pip" or entry:IsA("TextLabel") then
			assert(entry.Position.X>=0 and entry.Position.X+entry.Size.X<=260)
			assert(entry.Position.Y>=0 and entry.Position.Y+entry.Size.Y<=60)
			seen[entry.Text or entry.Name]=true
		end
	end
	assert(seen.Pip and seen[message] and seen[recipe.icon] and seen["★ ☆ ☆ ☆ ☆ 🍪"])
	delays[6]()
	assert(#notifyStack.children==1 and not receipt.Parent)
	delays[6.5]()
	assert(#notifyStack.children==0)
end
receive("Morning!")
receive("Morning!")
assert(#notifyStack.children==1 and notifyStack.children[1].Size.Y==46)
BakeryUI.receipt("Sold extras")
assert(notifyStack.children[2].children[1].drawer)
receive("Pip paid +18 ✨","🍞")
assert(#notifyStack.children==2)
delays[2.8]()
delays[4]()
delays[6]()
assert(#notifyStack.children==0)

-- A manual menu pick returns via the request, a bed or sign via Notify.
-- Two identical picks are distinct and neither one changes the sales badge.
do
	local reply="Picked 4 🍓 Strawberries!"
	local success=true
	task.spawn=function(fn) fn() end
	function requestRemote:InvokeServer(action)
		assert(action=="HarvestAll")
		return success,reply
	end
	local function verify(index)
		local slot=notifyStack.children[index]
		assert(slot.Size.Y==46 and not badge.Visible)
		local card=slot.children[1]
		assert(not card.drawer and card.children[1].Text=="🧺")
		assert(card.children[2].Text==reply and card.children[2].TextSize==15)
	end
	request("HarvestAll")
	verify(1)
	local first=delays[4]
	receive(reply,nil,nil,true)
	verify(2)
	first()
	delays[4]()
	assert(#notifyStack.children==0)
	reply="Picked 16 🍓 • 4 🫘\n4 🍫 • 3 🥜 • 3 🍵"
	request("HarvestAll")
	verify(1)
	delays[4]()
	success,reply=false,"Nothing is ripe yet"
	request("HarvestAll")
	assert(notifyStack.children[1].children[1].children[1].Text~="🧺")
	delays[2.8]()
	assert(#notifyStack.children==0)
end

-- Run the real request wrapper with a delayed server, including an
-- unrelated ingredient purchase. Only the original offer gets its receipt.
do
	local queue,results,notes={},{},{}
	local toast=BakeryUI.toast
	task.spawn=function(fn) table.insert(queue,fn) end
	BakeryUI.toast=function(text) table.insert(notes,text) end
	BakeryUI.displayResult=function(offer,success)
		results[offer]=success
		return success and offer.tray
	end
	local mode="ok"
	function requestRemote:InvokeServer(action)
		if action=="BuyIngredient" then return false,"No flour" end
		assert(action=="DisplayOne")
		if mode=="offline" then error("connection lost") end
		if mode=="rejected" then return false,"Spot changed" end
		return true,"In case 2!"
	end
	local original={tray=true}
	local second=table.clone(original)
	request("DisplayOne","StrawberryTart",original)
	request("DisplayOne","StrawberryTart",second)
	assert(#queue==1 and results[original]==nil and results[second]==false)
	assert(#notes==1 and notes[1]:find("Still placing"))
	request("BuyIngredient","Flour",1)
	request("BuyIngredient","Flour",1)
	assert(#queue==2)
	table.remove(queue,2)()
	assert(notes[2]=="No flour")
	request("DisplayOne","CountryBread",{})
	assert(#queue==1)
	table.remove(queue,1)()
	assert(results[original] and #notes==3) -- no second toast for a tray receipt
	for _,reply in {"offline","rejected","ok"} do
		mode=reply
		local ordinary={}
		request("DisplayOne","CountryBread",ordinary)
		assert(#queue==1)
		table.remove(queue,1)()
		assert(results[ordinary]==(mode=="ok"))
		assert(notes[#notes]==(if mode=="ok" then "In case 2!" elseif mode=="rejected" then "Spot changed" else "Couldn't reach the bakery, try again"))
	end
	BakeryUI.toast=toast
end

-- Later guest purchases share one noninteractive badge and never
-- overwrite the balance, wish count or first-sale card.
local function checkWidth()
	local width=balance.Size.X+wishes.Size.X+rowLayout.Padding.Y
	if badge.Visible then width+=badge.Size.X+rowLayout.Padding.Y end
	assert(width==216 and width==topRow.Size.X)
	assert(balance.LayoutOrder<badge.LayoutOrder and badge.LayoutOrder<wishes.LayoutOrder)
	assert(badge.Size.Y==32 and not badge.Selectable and not badge.Active)
end
assert(not badge.Visible and not delays[3])
checkWidth()
coinsLabel.Text,wishesLabel.Text="✨ 1234567","💌 120"
receive("Guest paid +58 ✨","🍞",58)
assert(badge.Visible and badge.Text=="🍞 +58" and #notifyStack.children==0)
checkWidth()
local hide=delays[3]
receive("Another sale","🥧",20)
assert(badge.Text=="🧺 +78")
hide()
assert(badge.Visible and coinsLabel.Text=="✨ 1234567" and wishesLabel.Text=="💌 120")
checkWidth()
receive("Market open")
assert(#notifyStack.children==1 and badge.Text=="🧺 +78")
delays[3]()
assert(not badge.Visible and balance.Size.X==130 and wishes.Size.X==80)
checkWidth()
for _,recipe in Recipes.List do
	receive("Sale",recipe.icon,104)
	assert(badge.Text==recipe.icon.." +104" and badge.Visible)
	checkWidth()
	delays[3]()
end

-- Project both billboards at different zooms using the real order
-- and payment geometry. Include the VIP tab and the final faded frame.
for _,vip in {false,true} do
	for _,path in {"normal","left","removed"} do
		local root=object("Part")
		root.Parent=object("Model")
		local shopper={model={PrimaryPart=root},vip=vip}
		bubble(shopper)
		local order=root.children[1]
		local lastY,lastFade,steps=0,0,0
		local animate
		task.spawn=function(callback) animate=callback end
		coinPop(shopper,158)
		local pop=root.children[2]
		local label=pop.children[1]
		assert(pop.Name=="CoinPop" and label.Text=="+158 ✨" and pop.AlwaysOnTop)
		task.wait=function(dt)
			assert(dt==0.07 and pop.SizeOffset.Y>lastY)
			steps+=1
			for _,scale in {3,12,50} do
				local top=order.StudsOffset.Y*scale+order.Size.Y/2+(if vip then 14 else 0)
				local bottom=pop.StudsOffset.Y*scale+pop.Size.Y*(pop.SizeOffset.Y-0.5)
				assert(bottom>=top+6)
			end
			lastY=pop.SizeOffset.Y
			assert((label.TextTransparency or 0)>=lastFade)
			lastFade=label.TextTransparency or 0
			if path=="left" then shopper.gone=true end
			if path=="removed" then root:Destroy() end
		end
		animate()
		assert(not pop.Parent and #root.children==1 and root.children[1]==order)
		if path=="normal" then
			assert(steps==15 and label.TextTransparency==1 and label.TextStrokeTransparency==1)
		else
			assert(steps==1)
		end
	end
end
