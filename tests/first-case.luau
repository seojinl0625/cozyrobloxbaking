-- Use the actual Sell renderer, controller selection and case actions.
local buttons={}
local waypoint,walkingOrder,ticket,returnGuide,stationPart,previewRecipe,teamPreview,manualPot,manualOven,guideQuote
local gardenBedOffer,gardenAction,manualGarden,gardenFromHud,gardenLead,bookPage,bookAction,markedWish,reading,packed,patternDraft,lastKey
local panel,stationNames,PANELS,panelSubtitle,SUBTITLES={Visible=true},{Display="Case"},{},{},{}
local closeButton,coinsLabel,wishesLabel={Name="Close",IsA=function() return true end,IsDescendantOf=function() return false end},{},{}
local function moveMarker() end
local nearest={BakeryStation="Display",GetAttribute=function(self,key) return self[key] end}
local function myStation(name) assert(name=="Display") return nearest end
local function inReach() return true end
InputHints.kind=function() return "Gamepad" end
local function clearContent()
	shelfTitle=nil
	for _,row in rows do row.Parent=nil end
	rows,buttons={},{}
	icon.Visible=true
end
function Widgets.button(parent,text,enabled,click)
	local button={Text=text,Selectable=enabled,Visible=true,Parent=parent,click=click,
		IsA=function(_,kind) return kind=="TextButton" or kind=="GuiObject" end,
		IsDescendantOf=function(_,root) return root==content end,
		FindFirstAncestorWhichIsA=function() return nil end}
	table.insert(buttons,1,button) -- All controls enumerates first
	return button
end
function content:GetDescendants() return buttons end
function content:FindFirstChild(name,recursive)
	if name=="ShelfTitle" then return shelfTitle end
	for _,button in buttons do if button.Name==name and (recursive or button.Parent==content) then return button end end
end
--[[Render]]
--[[Open]]
local bread=Recipes.StarterId
local rim,sample={},{}
local plate={GetAttribute=function(_,name) return if name=="Surface" then "surface" else 0.45 end,
	FindFirstChild=function() return {} end,Clone=function() return {FindFirstChild=function() return rim end} end}
Palette.Starlight="gold"
local function newLoaf(gold)
	data={tutorialDone=false,coins=30,stats={baked=1,sold=0},upgrades={},showcase={},wishes={{recipeId=bread,amount=1}},
		recipes={[bread]=true},goods={},enchanted={},breadStyle="Wheat"}
	(if gold then data.enchanted else data.goods)[bread]=1
	state.data=data
end
local function preview(_,name)
	if name=="TreatPreviews" then return {FindFirstChild=function() return plate end} end
	if name=="BreadPreviews" then return {FindFirstChild=function(_,style)
		assert(style=="Wheat")
		return {IsA=source.IsA,Clone=function()
			sample={ScaleTo=function(_,v) assert(v==0.45) end,PivotTo=function(_,at) assert(at=="surface") end}
			rim={}
			return sample
		end}
	end} end
end
local function choice(gold)
	local show=buttons[2]
	assert(#buttons==2 and not rows[0] and show.Text=="Show 1" and buttons[1].Text=="All controls")
	assert(show.Size.h==48 and buttons[1].Size.h>=44 and show.Size.w==104)
	assert(show.Parent==rows[1]:FindFirstChild("Actions") and show.Parent.Size.h==48)
	assert(rows[1].lesson=="Display" and rows[1].side==56)
	assert(rows[1].title==(if gold then "Gold loaf" else "Your loaf") and rows[1].details:find("Pip"))
	return show
end
-- Follow the active visit through sunset, departure and sunrise. Capture
-- the real eye positions, including when the plate preview isn't loaded.
do
	local create=Instance.new
	local parts={}
	Instance.new=function(kind)
		local obj=create(kind)
		table.insert(parts,obj)
		return obj
	end
	local function checkPip(message,asleep)
		local row=rows[1]
		assert(row.details:find(message,1,true))
		local seen=0
		for _,part in parts do
			if part.Name=="Eye" and part.Parent.Parent==row then
				seen+=1
				assert(part.Parent.Name=="Pip" and part.Size.h==(if asleep then 2 else 4))
				assert(math.abs(part.Rotation)==(if asleep then 15 else 0))
			end
		end
		assert(seen==2)
	end
	for _,gold in {false,true} do
		night=false
		newLoaf(gold)
		local before=requests
		BakeryUI.open("Display")
		checkPip("Pip pays at pickup.",false)
		for _,step in {{"Pip_Baker",false,"Pip is visiting!"},{"Pip_Baker",true,"Pip is visiting!"},
			{nil,true,"Pip visits at sunrise."},{nil,false,"Pip pays at pickup."}} do
			local prior=choice(gold)
			Players.LocalPlayer.PipVisit,night=step[1],step[2]
			if watchKey()~=lastKey then
				render()
				prior.click()
			end
			checkPip(step[3],step[2] and not step[1])
			assert(GuiService.SelectedObject==choice(gold) and requests==before)
			assert(data.coins==30 and not next(data.showcase))
		end
	end
	Instance.new=create
end
local fallback=ReplicatedStorage.FindFirstChild
for _,gold in {false,true} do
	for _,dark in {false,true} do
		night=dark
		now+=2
		newLoaf(gold)
		ReplicatedStorage.FindFirstChild=if dark then fallback else preview
		local before=requests
		GuiService.SelectedObject=nil
		BakeryUI.open("Display")
		local old=choice(gold)
		assert(GuiService.SelectedObject==old and requests==before)
		if dark then assert(icon.Visible) else
			assert(not icon.Visible and sample.Parent.Name=="FreshTray" and sample.Parent.Parent==rows[1])
			assert((rim.Color=="gold")==gold)
		end
		render()
		assert(GuiService.SelectedObject==choice(gold))
		old.click()
		local stale=choice(gold)
		newLoaf(not gold)
		stale.click()
		render()
		assert(GuiService.SelectedObject==closeButton and requests==before)
		newLoaf(gold)
		BakeryUI.open("Display")
		local show=choice(gold)
		currentPanel="Oven"
		show.click()
		currentPanel="Display"
		assert(requests==before)
		show.click()
		show.click()
		assert(requests==before+1 and not next(data.goods) and not next(data.enchanted))
		local item=data.showcase["1:1"]
		assert(item.recipeId==bread and (item.enchanted==true)==gold and data.coins==30 and data.stats.sold==0)
		render()
		assert(GuiService.SelectedObject==closeButton and rows[0])
	end
end
-- Withdrawal is tied to the original row and snapshot, even if the same slot refills.
local before=requests
assert(rows["Take back 1"].enabled and rows["Take back 1"].Size.h==44)
local withdraw=rows["Take back 1"].click
now+=2
render()
withdraw()
withdraw=rows["Take back 1"].click
state.data=table.clone(data)
withdraw()
state.data=data
currentPanel="Pot"
withdraw()
currentPanel="Display"
assert(requests==before and data.showcase["1:1"])
-- Hold controller focus on the withdrawal, then remove the last plate.
local take=rows["Take back 1"]
assert(take.Name=="TakeCase" and take.Selectable and take.CaseQuote==Upgrades.caseQuote(data,1))
GuiService.SelectedObject=take
local oldRequest=request
request=function(action,index,quote)
	assert(action=="ClearCase" and index==1 and actions.ClearCase(player,data,index,quote))
	requests+=1
end
withdraw()
withdraw()
assert(requests==before+1 and not next(data.showcase) and data.enchanted[bread]==1)
request=oldRequest
now+=2
render()
assert(GuiService.SelectedObject==closeButton)
local stale=choice(true)
buttons[1].click()
assert(rows[0] and rows[3].label=="Show 1" and displayView.manual)
now+=2
stale.click()
assert(requests==before+1 and data.coins==30 and data.enchanted[bread]==1)
displayView.manual=false
for _,variant in {"skip","paid","extra","stocked","other"} do
	newLoaf(false)
	if variant=="skip" then data.tutorialDone=true
	elseif variant=="paid" then data.stats.sold=1
	elseif variant=="extra" then data.enchanted[bread]=1
	elseif variant=="stocked" then data.showcase["1:1"]={recipeId=bread}
	else data.goods={StrawberryTart=1} end
	render()
	assert(rows[0] and #buttons==0)
end

-- Match the preview, not just the button text, during a controller refresh.
do
	newLoaf(false)
	data.tutorialDone=true
	data.upgrades.Showcases=1
	data.goods={[bread]=3,StrawberryTart=2}
	data.enchanted={[bread]=1}
	data.showcase["1:2"]={recipeId="Melonpan",enchanted=true}
	function content:GetDescendants()
		local controls={}
		for index=1003,1004 do
			local row=rows[index]
			if row then table.insert(controls,row:FindFirstChild("Actions").fill) end
		end
		return controls
	end
	local function fill() return rows[1003]:FindFirstChild("Actions").fill end
	now+=2
	render()
	local original=rows[1003]
	assert(original.label=="Fill 3" and original.details=="Now  + 🍈* · ·\nAdd  🍞 🥧 🍞")
	assert(rows[1004].label=="Fill 4" and rows[1004].details:find("Add  🍞 🥧 🍞 🥧"))
	GuiService.SelectedObject=fill()
	data.goods[bread]+=1
	render()
	assert(GuiService.SelectedObject==fill())
	data.goods.StrawberryTart=nil
	render()
	assert(rows[1003].label=="Fill 3" and GuiService.SelectedObject==closeButton)
	assert(rows[1003].details:find("Add  🍞 🍞 🍞"))
	local calls=0
	request=function(action,index,quote)
		assert(action=="StockCase" and index==1 and quote==fill().CaseQuote)
		assert(actions.StockCase(player,data,index,quote))
		calls+=1
	end
	original.click()
	assert(calls==0)
	local tap=rows[1003].click
	tap()
	tap()
	assert(calls==1 and data.goods[bread]==1 and data.enchanted[bread]==1)
	render()
	assert(rows[1003].label=="Full" and not fill().Selectable and not rows[1003].details:find("Add"))
	assert(not rows[1003].details:find("+",1,true))
	data.goods={}
	render()
	assert(not rows[1004].enabled and not rows[1004].details:find("Add"))
end

-- Walk up to case 2 with a gold loaf. Even if case 1 is empty, follow
-- the + in case 2. A counter visit clears the pin, even with Sell open.
do
	local receive
	function content:GetDescendants() return buttons end
	local openPanel={OnClientEvent={Connect=function(_,fn) receive=fn end}}
	--[[CaseClient]]
	now+=2
	newLoaf(true)
	data.upgrades.Showcases=1
	request=oldRequest
	GuiService.SelectedObject=nil
	nearest.BakeryStation,nearest.CaseIndex="Case",2
	currentPanel="Oven"
	BakeryUI.open("Display")
	assert(rows[1].details:find("+ Case 2 • Spot 1",1,true))
	nearest.CaseIndex=1
	receive("Display","2")
	assert(rows[1].details:find("+ Case 2 • Spot 1",1,true) and GuiService.SelectedObject==choice(true))
	buttons[1].click()
	assert(rows[3].details:find("+ Case 2 • Spot 1",1,true))
	now+=2
	rows[3].click()
	assert(data.showcase["2:1"].enchanted and not data.showcase["1:1"] and not next(data.enchanted))
	data.goods[bread]=2
	render()
	assert(rows[2].details:find("+ Case 2 • Spot 2",1,true))
	local function showButton() return rows[2]:FindFirstChild("Actions").fill end
	function content:GetDescendants() return {showButton()} end
	GuiService.SelectedObject=showButton()
	render()
	assert(GuiService.SelectedObject==showButton())
	data.showcase["2:2"]={recipeId=bread}
	render()
	assert(GuiService.SelectedObject==closeButton and rows[2].details:find("Spot 3"))
	for i=3,4 do data.showcase["2:"..i]={recipeId=bread} end
	render()
	assert(rows[2].label=="Case 2 full" and not rows[2].enabled and rows["Find case"].title=="Case 2 full")
	now+=2
	rows[2].click()
	assert(data.goods[bread]==2 and not data.showcase["1:1"])
	receive("Display")
	assert(rows[2].details:find("+ Case 1 • Spot 1",1,true))
	rows[2].click()
	assert(data.goods[bread]==1 and data.showcase["1:1"].recipeId==bread)
	-- Visitor opens an earlier spot, helper fills a slot, then counter
	-- gets a new first case. No stale request can spend either pile.
	data.enchanted[bread]=1
	local function refuse(offer)
		assert(not actions.DisplayOne(player,data,bread,offer))
		assert(data.goods[bread]==1 and data.enchanted[bread]==1)
	end
	for _,bad in {false,{}, {key="1:2",enchanted=0},{caseIndex=3,key="3:1",enchanted=true},
		{caseIndex=1.5,key="1:2",enchanted=false},{caseIndex=2,key="1:2",enchanted=true}} do
		refuse(bad)
	end
	data.showcase["2:1"]=nil
	refuse({caseIndex=2,key="2:2",enchanted=true})
	data.showcase["2:2"]=nil
	refuse({caseIndex=2,key="2:2",enchanted=false})
	refuse({key="2:1",enchanted=true})
	assert(not data.showcase["2:1"] and not data.showcase["2:2"] and not data.showcase["1:2"])
	data.upgrades.ShowcaseShelves=2
	data.showcase["2:1"]={recipeId=bread}
	data.showcase["2:2"]={recipeId=bread}
	now+=2
	receive("Display","2")
	assert(rows[3].details:find("+ Case 2 • Spot 5",1,true))
	local waiting
	request=function(action,id,offer)
		assert(action=="DisplayOne" and id==bread and offer.enchanted and offer.caseIndex==2)
		waiting=offer
	end
	rows[3].click()
	assert(waiting.key=="2:5")
	data.showcase["2:5"]={recipeId="Melonpan"}
	refuse(waiting)
	assert(data.showcase["2:5"].recipeId=="Melonpan" and not data.showcase["2:6"])
	render()
	assert(rows[3].details:find("+ Case 2 • Spot 6",1,true))
end

-- A full case offers a walk or an inspection. Neither spends a treat.
do
	now+=2
	newLoaf(true)
	data.tutorialDone=true
	data.upgrades.Showcases=2
	for index=1,3 do
		for slot=1,4 do data.showcase[index..":"..slot]={recipeId=bread} end
	end
	data.showcase["1:3"]=nil
	local before=requests
	local walks=0
	request=function() error("Directions should not send a request") end
	BakeryUI.findOpenCase=function(open)
		assert(open[1] and not open[2] and not open[3])
		walks+=1
	end
	function content:GetDescendants()
		if not rows[-2] then return {} end
		local help=rows[-2]:FindFirstChild("Actions").fill
		help.Visible=true
		return {help}
	end
	GuiService.SelectedObject=nil
	BakeryUI.open("Display",2)
	local route=rows[-2]
	assert(route.label=="Find case" and route.title=="Case 2 full")
	assert(GuiService.SelectedObject.Name=="CaseHelp" and GuiService.SelectedObject.Size.h>=44)
	state.data=table.clone(data)
	route.click()
	state.data=data
	currentPanel="Oven"
	route.click()
	currentPanel="Display"
	render()
	route.click()
	assert(walks==0)
	route=rows[-2]
	route.click()
	route.click()
	assert(walks==1 and data.enchanted[bread]==1)
	data.showcase["1:3"]={recipeId=bread}
	render()
	assert(rows[-2].label=="View shelves" and GuiService.SelectedObject==closeButton)
	now+=2
	route.click()
	Vector2.new=function(x,y) return {X=x,Y=y} end
	content.AbsolutePosition={Y=103}
	content.CanvasPosition={Y=20}
	rows[-2].click()
	assert(content.CanvasPosition.Y==420 and shelfTitle.Selectable and GuiService.SelectedObject==shelfTitle)
	assert(walks==1 and requests==before and data.enchanted[bread]==1 and data.showcase["2:1"])
	-- A guest opens a spot in this case. Neither old action should fire.
	local old=rows[-2]
	data.showcase["2:2"]=nil
	render()
	now+=2
	old.click()
	assert(not rows[-2] and rows[3].enabled and walks==1 and not data.showcase["2:2"])
	assert(shelfTitle and GuiService.SelectedObject==shelfTitle and shelfTitle.Selectable)
	assert(data.enchanted[bread]==1)
end

-- A trip from the oven keeps the exact variant above the unlocked stamp.
-- Navigating to the active button is separate from arriving at the plate.
do
	request=oldRequest
	ReplicatedStorage.FindFirstChild=fallback
	function content:FindFirstChild(name)
		for _,child in self:GetDescendants() do if child.Name==name then return child end end
	end
	function content:GetDescendants()
		local controls={}
		for _,index in {-3,-2,2,4,5} do
			local row=rows[index]
			if row then
				local show=row:FindFirstChild("Actions").fill
				show.Visible=true
				function show:FindFirstAncestorWhichIsA() return self.Parent end
				table.insert(controls,show)
				if row.Name then
					function row:IsDescendantOf(root) return root==content end
					table.insert(controls,row)
				end
			end
		end
		return controls
	end
	local function visit(gold,elapsed,gone,full)
		now+=2
		newLoaf(false)
		data.tutorialDone=true
		data.stats.sold=10
		data.upgrades.Showcases=1
		data.recipes[Recipes.PicnicId]=true
		data.goods.StrawberryTart=1
		data.enchanted.StrawberryTart=1
		if full then for i=1,4 do data.showcase["2:"..i]={recipeId=bread} end end
		GuiService.SelectedObject=nil
		currentPanel=nil
		displayView.pick={id="StrawberryTart",gold=gold,untilTime=now+90-elapsed,gone=gone}
		BakeryUI.open("Display",2)
	end
	for _,gold in {true,false} do
		visit(gold,12)
		local row=rows[-3]
		assert(row and row.details:find("From your tray") and row.details:find("Case 2 • Spot 1"))
		assert(rows[0].label=="To pot" and rows[2] and rows[if gold then 4 else 5] and not rows[if gold then 5 else 4])
		assert((row.title:find("Enchanted")~=nil)==gold and GuiService.SelectedObject==row)
		render()
		assert(GuiService.SelectedObject==rows[-3])
		local button=rows[-3].NextSelectionRight
		assert(button.Text=="Show 1" and button.Size.h==46 and button==rows[-3].NextSelectionDown)
		GuiService.SelectedObject=button
		render()
		assert(GuiService.SelectedObject==rows[-3].NextSelectionDown)
		local stale=rows[-3]
		data.showcase["2:1"]={recipeId=bread}
		render()
		assert(GuiService.SelectedObject==closeButton)
		local before=requests
		stale.click()
		assert(requests==before)
		local tap=rows[-3].click
		GuiService.SelectedObject=rows[-3].NextSelectionDown
		tap()
		tap()
		assert(GuiService.SelectedObject==closeButton and rows[-3].title=="Placing…" and not rows[-3].click)
		local offer=displayView.pending
		assert(offer.key=="2:2" and offer.enchanted==gold and offer.caseIndex==2)
		local placed=data.showcase["2:2"]
		assert(requests==before+1 and placed.recipeId=="StrawberryTart" and (placed.enchanted==true)==gold)
		assert(data.goods[bread]==1 and (if gold then data.goods else data.enchanted).StrawberryTart==1)
		-- A customer may buy it before the response arrives. No snapshot
		-- alone can award the receipt, nor can a copy of the same offer.
		data.showcase["2:2"]=nil
		now+=2
		render()
		assert(not BakeryUI.displayResult(table.clone(offer),true))
		assert(rows[-3].title=="Placing…" and rows[2].label=="Wait" and not rows[2].enabled)
		rows[2].click()
		assert(requests==before+1)
		night=gold
		assert(BakeryUI.displayResult(offer,true))
		assert(not displayView.pick and not displayView.pending)
		assert(rows[-3].title=="✓ Case 2 • Spot 2" and not rows[-3].click)
		assert(rows[-3].details:find("Strawberry Tart") and (rows[-3].details:find("*",1,true)~=nil)==gold)
		assert(rows[-3].details:find(if gold then "after sunrise" else "pay at pickup"))
		assert(not BakeryUI.displayResult(offer,true))
		assert(GuiService.SelectedObject==closeButton and data.coins==30)
	end
	-- A helper fills the same slot with the same recipe. Rejection
	-- restores the player's picture and uses the new first free spot.
	visit(false,1)
	local delayed
	request=function(_,_,offer) delayed=offer end
	rows[-3].click()
	data.showcase["2:1"]={recipeId="StrawberryTart"}
	render()
	assert(rows[-3].title=="Placing…" and not actions.DisplayOne(player,data,"StrawberryTart",delayed))
	assert(not BakeryUI.displayResult(delayed,false))
	assert(not displayView.placed and rows[-3].details:find("Spot 2"))
	now+=2
	rows[-3].click()
	assert(delayed.key=="2:2")
	visit(true,1)
	assert(not BakeryUI.displayResult(delayed,true))
	assert(not displayView.placed and rows[-3].title:find("Enchanted"))
	request=oldRequest
	visit(true,12,true)
	assert(not rows[-3] and GuiService.SelectedObject==closeButton)
	visit(false,91)
	assert(not rows[-3] and not displayView.pick)
	visit(true,2,false,true)
	assert(not rows[-3] and GuiService.SelectedObject.Name=="CaseHelp")
	BakeryUI.findOpenCase=function(open,single)
		assert(single and open[1] and not open[2])
		displayView={manual=false}
		return true
	end
	rows[-2].click()
	assert(displayView.pick.gold and displayView.pick.id=="StrawberryTart")
	BakeryUI.open("Display",1)
	assert(rows[-3].details:find("Case 1 • Spot 1"))
	BakeryUI.open("Display",0)
	assert(not rows[-3] and not displayView.pick)
end
