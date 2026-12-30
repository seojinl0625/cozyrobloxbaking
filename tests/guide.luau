-- Walk-up tutorial with simulated stations, inputs, snapshots and time.
local now, input = 100, "Keyboard"
local clock=0
local os={clock=function() return clock end}
local buttons, calls, delays = {}, {}, {}
local function signal()
	return {Connect = function(self, callback) self.fire = callback return {Disconnect=function() end} end}
end
local function size(x, y) return {X=x, Y=y} end
local UDim2 = {fromOffset=size, fromScale=size, new=function(xs,x,ys,y)
	return {xs=xs,x=x,ys=ys,y=y}
end}
local Vector2, Vector3, UDim = {new=size}, {new=size}, {new=size}
local Enum = {Font={}}
local Instance = {new=function(class)
	local object = {ClassName=class, AbsoluteSize=size(320, 560),
		GetPropertyChangedSignal=signal, Destroy=function(self) self.dead=true end}
	if class=="TextButton" or class=="ImageButton" then
		object.Activated=signal()
		table.insert(buttons, object)
	end
	return object
end}
local task = {spawn=function() end, delay=function(seconds, fn) delays[seconds]=fn end}
local function bubble(quick)
	return {Enabled=true, Quick=quick, IsA=function(_,name) return name=="ProximityPrompt" end,
		GetAttribute=function(self,k) return self[k] end}
end
local function station(id,owner,hidden)
	local attributes={Owner=owner,BakeryStation=id,Hidden=hidden}
	return {attr=attributes,StationPrompt=bubble(true),MenuPrompt=bubble(false),
		FindFirstChild=function(self,name) return self[name] end,Parent=true, IsDescendantOf=function(self) return self.Parent==true end, IsA=function(_,class) return class=="BasePart" end,
		GetAttribute=function(_,key) return attributes[key] end}
end
local pot,oven,case = station("Pot",7), station("Oven",7), station("Case",7)
local spare=station("Case",7)
case.attr.CaseIndex,case.attr.CaseFilled,case.attr.CaseSlots=1,0,4
spare.attr.CaseIndex,spare.attr.CaseFilled,spare.attr.CaseSlots=2,0,4
local function attribute(self,key) return self[key] end
local services = {
	GuiService={},
	Players={LocalPlayer={UserId=7,GetAttribute=attribute,WaitForChild=function() return {} end}},
	Workspace={GetAttribute=attribute,GetServerTimeNow=function() return now end},
	CollectionService={GetTagged=function(_,tag)
		assert(tag=="CozyBakeryStation")
		return {station("Pot",9),station("Case",7,true),pot,oven,spare,case}
	end},
}
local me=services.Players.LocalPlayer
local avatar={FindFirstChild=function() return nil end,FindFirstChildOfClass=function(self,k)
	assert(k=="Tool")
	return self.tool
end}
me.Character=avatar
me.CaseFillCount=1
local prompts,shown={},{}
local script = {Parent={WaitForChild=function(_,name)
	if name=="Prompts" then return prompts end
	assert(name=="InputHints")
	return {kind=function() return input end, format=function(text)
		return (text:gsub("{E}",({Keyboard="Press E",Touch="Tap its bubble",Gamepad="Press X"})[input]))
	end}
end}}
local Color3 = {fromRGB=function() return {Lerp=function(_, _, amount) return amount end} end}
local config = {
	Ingredients=(function() --[[Ingredients]] end)(),
	Palette=(function() --[[Palette]] end)(),
	Recipes=(function() --[[Recipes]] end)(),
	Constants=(function() --[[Constants]] end)(),
	Upgrades=(function() --[[Upgrades]] end)(),
}
local folder = {WaitForChild=function(self, name) return config[name] or self end}
local game = {GetService=function(_, name) return services[name] or folder end}
local function require(x) return x end

do
	local Players,Recipes,Constants=services.Players,config.Recipes,config.Constants
	local Prompts=prompts
	--[[GuidePrompts]]
	shown=visible
end
-- Use the actual server text, including the multi-tray prompt.
local function refreshOven(pot,baking,ready,batches)
	local Constants=config.Constants
	local view={pot=pot,baking=baking,ready=ready,potBatches=batches or 1,ovens=3}
	--[[OvenPrompt]]
	oven.StationPrompt.ActionText=ovenLabel(view)
end
local function run(skipEarly, skipOnReturn, resumeBake)
	buttons, calls, delays = {}, {}, {}
	now,input=100,"Keyboard"
	table.clear(shown)
	avatar.tool,me.CaseGoldOnly=nil,false
	services.Workspace.IsNight,services.Players.LocalPlayer.PipVisit=false,nil
	--[[Tutorial]]

	local panel,close,sidebar,content={AbsoluteSize=size(307,500)},{},{},{}
	local tag,panelTitle,panelSubtitle,tabButtons,dots={},{},{},{},{}
	local currentPanel,refreshGuideHeader
	--[[GuideHeader]]
	local function header(id,width,expected)
		currentPanel=id
		panel.AbsoluteSize.X=width
		refreshGuideHeader()
		local narrow=width<600
		assert(close.Text==(if expected then expected .. "  ✕" else "✕"))
		assert(close.Size.Y>=44 and close.Size.X==(if expected then 136 else 44))
		assert(tag.Visible==(not narrow and not expected))
		for _,label in {panelTitle,panelSubtitle} do
			local span=width+label.Size.x
			assert(span>=60 and label.Position.X+span<=width-close.Size.X-12)
		end
		assert(sidebar.Size.x==(if narrow then 56 else 168))
	end
	Tutorial.start(function(action)
		assert(action == "FinishTutorial")
		table.insert(calls, action)
	end)
	local data = {coins=20,recipes={CountryBread=true},ingredients={Flour=2,Milk=1},tutorialDone=false,stats={baked=0,sold=0}, goods={}, enchanted={}, showcase={}, upgrades={}, pot={}, ovens={}}
	local function update() Tutorial.update({data=data}) end
	local function badges(waiting,go)
		for i,picture in pictures do
			if i==2 or i==3 then
				assert(picture.clock.Parent==picture.tile and picture.arrow.Parent==picture.tile)
				assert(picture.clock.Visible==(waiting==i) and picture.arrow.Visible==(go==i))
				assert(not (picture.check.Visible and (picture.clock.Visible or picture.arrow.Visible)))
			else
				assert(not picture.clock and not picture.arrow)
			end
		end
	end
	if resumeBake then
		data.ovens["1"]={recipeId="CountryBread",readyAt=103}
		shown[oven.StationPrompt]=true
		refreshOven("Empty",1,0)
		update()
		badges(3)
		assert(titleLabel.Text=="Baking 3s" and hintLabel.Text=="Watch the oven")
		Tutorial.setVisible(false)
		now=103
		Tutorial.setVisible(true)
		badges(3)
		assert(hintLabel.Text=="Wait for Collect" and not timerTrack.Visible)
		refreshOven("Empty",0,1)
		input="Touch"
		paint()
		badges(nil,3)
		assert(hintLabel.Text=="Tap its bubble to collect" and #calls==0)
		assert(#buttons==2 and not pictures[3].check.Visible)
		closeGuide()
		return
	end
	update()
	badges()
	assert(#buttons==2 and buttons[1].Text=="Skip" and not buttons[2].Visible)
	local skip,confirm=buttons[1],buttons[2]
	assert(skip.Size.X>=48 and skip.Size.Y>=48)
	Tutorial.setVisible(false)
	for _,width in {240,307,568,600,720} do
		header("Recipes",width,"🥣 Find pot")
		header("Pot",width,nil)
	end
	Tutorial.setVisible(true)
	local function endLesson()
		skip.Activated.fire()
		assert(confirm.Visible and confirm.Text=="Skip now" and skip.Text=="Keep guide")
		assert(not titleLabel.Visible and not hintLabel.Visible and not stepLabel.Visible)
		assert(skip.NextSelectionLeft==confirm and confirm.NextSelectionRight==skip)
		assert(skip.Size.y>=44 and confirm.Size.y>=44 and skip.Size.xs==0.5 and confirm.Size.xs==0.5)
		assert(198*skip.Size.xs+skip.Size.x>=90 and skip.Size.x+confirm.Size.x<=-8)
		confirm.Activated.fire()
		assert(not finished and #calls==0)
		clock+=1
		confirm.Activated.fire()
		confirm.Activated.fire()
		skip.Activated.fire()
		assert(finished and not cancelSkip and not GuiService.SelectedObject)
	end
	if skipEarly then
		input="Gamepad"
		skip.Activated.fire()
		assert(GuiService.SelectedObject==skip)
		skip.Activated.fire()
		assert(not confirm.Visible and skip.Text=="Skip" and not finished)
		clock+=1
		confirm.Activated.fire()
		assert(not finished)
		endLesson()
		assert(not gui and finished and not marker)
		header("Recipes",307,nil)
		delays[0.15]()
		assert(#calls==1)
		return
	end
	assert(titleLabel.ClassName=="TextLabel" and hintLabel.ClassName=="TextLabel")
	assert(marker.Adornee==pot and titleLabel.Text=="Walk to your pot")
	assert(marker.StudsOffsetWorldSpace.Y==3 and (marker.SizeOffset.Y-0.09)*marker.Size.Y>27+25)
	assert(hintLabel.Text=="Follow the hand")
	shown[oven.StationPrompt]=true
	paint()
	assert(hintLabel.Text=="Follow the hand")
	shown[pot.StationPrompt]=true
	paint()
	assert(titleLabel.Text=="At your pot")
	assert(hintLabel.Text:find("Press E") and hintLabel.Text:find("Mix 1"))
	input="Touch"
	paint()
	assert(hintLabel.Text:find("Tap its bubble") and hintLabel.Text:find("Mix 1"))
	-- The same stage can change during a rejoin or while a menu is open.
	local potHand=marker
	data.pot.choice="CountryBread"
	Tutorial.setVisible(false)
	update()
	Tutorial.setVisible(true)
	assert(marker==potHand and hintLabel.Text=="Tap its bubble • Mix 1")
	input="Gamepad"
	paint()
	assert(hintLabel.Text=="Press X • Mix 1")
	data.pot.added={Flour=1}
	update()
	assert(hintLabel.Text=="Press X • Check your bowl")
	data.pot={choice="Melonpan"}
	update()
	assert(hintLabel.Text=="Press X • Check your bowl")
	data.pot={choice="CountryBread"}
	data.ingredients.Milk=nil
	for _,coins in {20,0} do
		data.coins=coins
		update()
		assert(hintLabel.Text=="Press X • Check your bowl")
	end
	data.ingredients.Milk=1
	data.recipes.Melonpan=true
	update()
	assert(hintLabel.Text=="Press X • Check your bowl")
	data.recipes.Melonpan=nil
	data.pot={}
	update()
	assert(hintLabel.Text=="Press X • Pick bread • Mix 1")
	input="Touch"
	data.pot.choice="CountryBread"
	update()
	assert(hintLabel.Text=="Tap its bubble • Mix 1" and marker==potHand)
	skip.Activated.fire()
	clock+=8
	paint()
	assert(not confirm.Visible and titleLabel.Visible and hintLabel.Visible and not finished)
	skip.Activated.fire()
	Tutorial.setVisible(false)
	clock+=1
	confirm.Activated.fire()
	Tutorial.setVisible(true)
	assert(not confirm.Visible and not finished and marker==potHand)
	local function checkPath(stage)
		assert(#pictures==4 and strip.Parent==card)
		local names={"Mix","Bake","TakeOut","Sell"}
		for i, picture in pictures do
			assert(picture.tile.Name==names[i] and picture.tile.Parent==strip)
			assert(picture.check.Visible==(i<stage))
			assert(picture.outline.Enabled==(i==stage))
			assert(picture.tile.BackgroundColor3==(if i<stage then Palette.Gingham elseif i==stage then Palette.Lantern else Palette.Butter))
		end
	end
	checkPath(1)
	-- The picture strip fits next to the HUD or below it. It must never
	-- take space from directions or Skip when a player turns their phone.
	hud={Parent={},AbsoluteSize=size(216,134),AbsolutePosition=size(12,8)}
	for _,layout in {{320,560,true},{568,320,false},{480,320,false},{512,400,true},{270,600,true},{240,550,false},{1100,700,true}} do
		gui.AbsoluteSize=size(layout[1],layout[2])
		place(card,gui)
		assert(strip.Visible==layout[3] and card.Size.Y==(if strip.Visible then 110 else 70))
		assert(card.Position.X>=240 or card.Position.Y>=150)
		assert(card.Position.X+card.Size.X<=layout[1]-12)
		assert(titleLabel.Size.x+card.Size.X-18>=94 and hintLabel.Size.x==titleLabel.Size.x)
		if strip.Visible then
			local width=card.Size.X-18
			local right=0
			for _,picture in pictures do
				local pos,sz=picture.tile.Position,picture.tile.Size
				local left=pos.xs*width+pos.x
				local span=sz.xs*width+sz.x
				assert(left>=right+3 and span>=51)
				right=left+span
				assert(right<=width-3)
			end
		end
		checkPath(1)
	end
	Tutorial.setVisible(false)
	assert(not gui.Enabled and not Tutorial.target())
	Tutorial.setVisible(true)
	assert(gui.Enabled and Tutorial.target()==pot)
	local target,hand=Tutorial.target()
	assert(target==pot and hand==marker)
	pot.Parent={} -- retained inside a streamed-out kit
	assert(not Tutorial.target())
	pot.Parent=true
	marker.Adornee=station("Pot",8)
	assert(not Tutorial.target())
	marker.Adornee=station("Pot",7,true)
	assert(not Tutorial.target())
	-- Closing a wrong machine must restore the right hand immediately.
	Tutorial.setVisible(false)
	local oldHand=marker
	marker.Adornee=oven
	assert(not liveTarget())
	Tutorial.setVisible(true)
	assert(oldHand.dead and Tutorial.target()==pot)
	local restored=marker
	Tutorial.setVisible(false)
	Tutorial.setVisible(true)
	assert(marker==restored and not marker.dead)
	local savedSize,savedPosition=card.Size,card.Position
	card.Size,card.Position={X={Offset=300},Y={Offset=110}},{X={Offset=20},Y={Offset=8}}
	assert(Tutorial.covers(10,4,21,9) and Tutorial.covers(310,110,410,170))
	assert(not Tutorial.covers(320,30,400,60) and not Tutorial.covers(30,118,180,144))
	card.Size,card.Position=savedSize,savedPosition
	skip.Activated.fire()
	local firstMarker=marker
	shown[oven.StationPrompt]=nil
	refreshOven("Mixing",0,0)
	data.pot = {recipeId="CountryBread",readyAt=105}
	update()
	checkPath(2)
	assert(not confirm.Visible and titleLabel.Visible and stepLabel.Visible)
	assert(firstMarker.dead and marker.Adornee==oven and Tutorial.target()==oven)
	assert(titleLabel.Text=="Mixing 5s" and hintLabel.Text=="Walk to your oven")
	assert(timerTrack.Visible and timerFill.Size.X==0)
	now=102.5
	paint()
	assert(timerFill.Size.X==0.5)
	badges(2)
	shown[oven.StationPrompt]=true
	paint()
	assert(hintLabel.Text=="Wait here for Bake")
	refreshOven("Ready",0,0)
	paint()
	badges(2)
	assert(hintLabel.Text=="Wait here for Bake" and #calls==0)
	Tutorial.setVisible(false)
	header("Garden",307,"🥣 Mixing 3s")
	header("Oven",307,nil)
	now=105
	header("Garden",307,"🔥 Find oven")
	Tutorial.setVisible(true)
	paint()
	checkPath(2)
	oven.StationPrompt.Enabled=false
	paint()
	assert(hintLabel.Text=="Follow the hand")
	oven.StationPrompt=bubble(true)
	paint()
	assert(hintLabel.Text=="Follow the hand")
	shown[oven.StationPrompt]=true
	for _,late in {"Check oven","Bake","Bake 0","Collect 1","Peek inside"} do
		oven.StationPrompt.ActionText=late
		paint()
		assert(titleLabel.Text=="Batter ready!" and hintLabel.Text=="Wait here for Bake")
		badges(2)
	end
	refreshOven("Ready",0,0)
	paint()
	badges(nil,2)
	assert(not timerTrack.Visible and hintLabel.Text=="Tap its bubble to bake")
	input="Gamepad"
	local oldHand=marker
	local retired=oven.StationPrompt
	oven.StationPrompt=bubble(true)
	refreshOven("Ready",0,0,2)
	paint()
	assert(hintLabel.Text=="Follow the hand" and marker==oldHand and shown[retired])
	badges()
	shown[retired]=nil
	shown[oven.StationPrompt]=true
	paint()
	badges(nil,2)
	assert(hintLabel.Text=="Press X to bake" and #calls==0)
	data.pot={}
	data.ovens["1"]={recipeId="CountryBread",readyAt=117}
	update()
	checkPath(3)
	badges(3)
	assert(marker.Adornee==oven and titleLabel.Text=="Baking 12s")
	refreshOven("Empty",1,0)
	shown[oven.StationPrompt]=nil
	paint()
	assert(hintLabel.Text=="Walk to your oven")
	shown[oven.StationPrompt]=true
	now=111
	paint()
	assert(timerTrack.Visible and timerFill.Size.X==0.5)
	data.ovens["2"]={recipeId="Melonpan",readyAt=113}
	update()
	checkPath(3)
	assert(titleLabel.Text=="Baking 2s" and duration==30)
	Tutorial.setVisible(false)
	header("Wishes",720,"🔥 Baking 2s")
	header("Pot",720,nil)
	Tutorial.setVisible(true)
	skip.Activated.fire()
	now=113
	clock+=2
	paint()
	assert(not timerTrack.Visible and confirm.Visible)
	skip.Activated.fire()
	assert(titleLabel.Visible and titleLabel.Text=="Oven ready!" and not finished)
	Tutorial.setVisible(false)
	header("Wishes",720,"🔥 Oven ready!")
	header("Oven",720,nil)
	Tutorial.setVisible(true)
	input="Keyboard"
	paint()
	assert(hintLabel.Text=="Wait for Collect")
	badges(3)
	refreshOven("Ready",0,0)
	paint()
	assert(hintLabel.Text=="Wait for Collect")
	refreshOven("Empty",1,1)
	paint()
	badges(nil,3)
	assert(not timerTrack.Visible and hintLabel.Text=="Press E to collect")
	refreshOven("Empty",0,2)
	paint()
	badges(nil,3)
	assert(hintLabel.Text=="Press E to collect")
	assert(titleLabel.Text=="Oven ready!" and Tutorial.target()==oven)
	shown[oven.StationPrompt]=nil
	paint()
	assert(titleLabel.Text=="Oven ready!" and hintLabel.Text=="Follow the hand")
	badges()
	oven.attr.Owner=8
	shown[oven.StationPrompt]=true
	paint()
	assert(not Tutorial.target() and hintLabel.Text=="Finding your station…")
	oven.attr.Owner=7
	checkPath(3)
	assert(#calls==0)
	data.ovens["2"]=nil
	data.goods.Melonpan=1
	data.stats.baked=1
	update()
	checkPath(4)
	badges()
	shown[case.MenuPrompt],shown[spare.StationPrompt]=true,true
	paint()
	assert(hintLabel.Text=="Follow the hand")
	shown[case.StationPrompt]=true
	case.StationPrompt.Quick=false
	paint()
	assert(hintLabel.Text=="Follow the hand")
	case.StationPrompt.Quick=true
	case.attr.CaseSlots=nil
	paint()
	assert(hintLabel.Text=="Wait a moment…")
	case.attr.CaseSlots=4
	paint()
	assert(marker.Adornee==case and hintLabel.Text=="Press E • Fill 1")
	local handBefore=marker
	case.attr.CaseFilled=4
	paint()
	assert(titleLabel.Text=="Case full" and hintLabel.Text=="Wait for a spot")
	refreshCaseHand()
	assert(marker==handBefore and Tutorial.target()==spare)
	case.attr.CaseFilled=0
	refreshCaseHand()
	assert(Tutorial.target()==spare)
	spare.attr.Owner=8
	refreshCaseHand()
	assert(Tutorial.target()==case and #calls==0)
	spare.attr.Owner=7
	input="Touch"
	paint()
	assert(hintLabel.Text=="Tap the top bubble • Fill 1")
	avatar.tool={TreatId="Melonpan",Enchanted=false,GetAttribute=attribute}
	paint()
	assert(hintLabel.Text=="Wait a moment…")
	avatar.tool.TreatKey="Melonpan"
	paint()
	assert(hintLabel.Text=="Tap the top bubble • Place 1")
	input="Gamepad"
	paint()
	assert(hintLabel.Text=="Press X • Place 1")
	data.goods={}
	data.enchanted.Melonpan=1
	avatar.tool,me.CaseGoldOnly=nil,true
	update()
	assert(Tutorial.target()==case and titleLabel.Text=="Gold for Pip")
	assert(hintLabel.Text=="Press X • View gold\nThen Show 1")
	Tutorial.setVisible(false)
	shown[case.StationPrompt]=nil
	input="Touch"
	Tutorial.setVisible(true)
	assert(marker==handBefore and hintLabel.Text=="Follow the hand")
	shown[case.StationPrompt]=true
	paint()
	assert(hintLabel.Text=="Tap top • View gold\nThen Show 1")
	input="Keyboard"
	paint()
	assert(hintLabel.Text=="Press E • View gold\nThen Show 1")
	input="Gamepad"
	avatar.tool={TreatId="Melonpan",Enchanted=true,TreatKey="Melonpan|E",GetAttribute=attribute}
	paint()
	assert(hintLabel.Text=="Press X • Place 1 gold" and #calls==0)
	data.enchanted.Melonpan=nil
	avatar.tool,me.CaseGoldOnly=nil,false
	data.showcase["1:1"]={recipeId="Melonpan"}
	update()
	checkPath(5)
	assert(titleLabel.Text=="You did it!" and not marker and #calls==0)
	local closeAt=delays[5]
	assert(hintLabel.Text=="Pip pays at the case")
	services.Workspace.IsNight=true
	paint()
	assert(titleLabel.Text=="Pip at sunrise" and hintLabel.Text=="Try Sell → Decorate!")
	services.Players.LocalPlayer.PipVisit="Pip_Baker"
	paint()
	assert(titleLabel.Text=="Here comes Pip!" and hintLabel.Text=="Pip pays at the case")
	services.Players.LocalPlayer.PipVisit=nil
	paint()
	assert(titleLabel.Text=="Pip at sunrise" and #calls==0)
	services.Players.LocalPlayer.PipVisit="Pip_Baker"
	data.showcase={}
	update()
	assert(titleLabel.Text=="Case empty" and not marker)
	data.showcase["1:1"]={recipeId="Melonpan"}
	update()
	assert(titleLabel.Text=="Here comes Pip!")
	-- Clearing the shelf puts the treat back. A previous celebration
	-- cannot close the guide mid-walk or after a quick restock.
	for _,bag in {data.goods,data.enchanted} do
		data.showcase={}
		bag.Melonpan=1
		update()
		checkPath(4)
		header("Display",307,nil)
		header("Recipes",307,"🍰 Find case")
		assert(Tutorial.target()==case and stepLabel.Text=="4/4")
		if skipOnReturn then
			endLesson()
			closeAt()
			delays[0.15]()
			assert(finished and #calls==1)
			return
		end
		bag.Melonpan=nil
		data.showcase["1:1"]={recipeId="Melonpan",enchanted=bag==data.enchanted}
		update()
		checkPath(5)
		header("Display",307,nil)
		assert(delays[5]~=closeAt)
		closeAt()
		assert(not finished and #calls==0)
		closeAt=delays[5]
	end
	data.showcase={}
	data.stats.sold=1
	update()
	assert(titleLabel.Text=="First sale!" and not hintLabel.Text:find("Pip"))
	assert(delays[5]==closeAt and #calls==0)
	closeAt()
	assert(not strip and not next(pictures))
	assert(finished and not card and not gui and #layoutConnections==0)
	delays[0.15]()
	assert(#calls==1 and #buttons==2)
end
run(false,false,true)
run(true)
run(false,true)
run(false)
