-- Pip can pay while the pattern editor covers the envelope. Use the
-- live letter when the editor closes, without interrupting an active trip.
do
	local display=renderers.Display
	renderers.Display=noop
	for _,scenario in {"late","early","ready","other","busy","wishes","travel","gone"} do
		setup()
		local before=notes
		currentPanel,patternDraft="Display","Wheat"
		data.tutorialDone=scenario~="early" and scenario~="late"
		update()
		data.stats.sold=1
		update()
		assert(notes==before and firstLetterDue)
		if scenario=="ready" then data.goods[bread]=1 end
		if scenario=="busy" then data.pot.recipeId=bread end
		if scenario=="other" then
			data.wishes={table.clone(data.wishes[1])}
			data.wishes[1].customerId="Puddle"
		end
		if scenario=="gone" then data.wishes={} end
		if scenario=="wishes" then currentPanel="Wishes" end
		if scenario=="early" then data.tutorialDone=true end
		update()
		assert(notes==before)
		BakeryUI.close(scenario=="travel")
		if scenario=="late" then
			assert(notes==before)
			data.tutorialDone=true
			update()
		end
		BakeryUI.close()
		update()
		assert(not reading and not currentPanel and not firstLetterDue and calls==0)
		if scenario=="ready" then assert(notes==before+1 and notice:find("gift is ready"))
		elseif scenario=="other" then assert(notes==before+1 and notice:find("Read") and not notice:find("Wren"))
		elseif scenario=="early" or scenario=="late" then assert(notes==before+1 and notice:find("Read for Granny Wren"))
		else assert(notes==before) end
	end
	renderers.Display=display
end

-- Use the real gamepad open and close paths. Put the destructive option
-- first in enumeration order so only explicit Keep priority can pass.
do
	local oldOpen,oldChildren=BakeryUI.open,content.GetDescendants
	local stationNames,PANELS,SUBTITLES,panelSubtitle={},{},{},{}
	local moveMarker=noop
	panel.Visible=true
	--[[OpenWish]]
	function content:GetDescendants()
		local list=oldChildren(self)
		for _,obj in list do
			obj.Visible=true
			obj.FindFirstAncestorWhichIsA=function() return nil end
		end
		if rows[1] then table.insert(list,1,rows[1].button) end
		return list
	end
	local key=setup()
	data.stats.sold=1
	currentPanel="Display"
	local oldDisplay=renderers.Display
	renderers.Display=noop
	update()
	assert(firstLetterDue)
	GuiService.SelectedObject=nil
	showLetter(key)
	assert(not firstLetterDue and GuiService.SelectedObject==rows[0].button)
	local function verifyPair()
		assert(rows[0].lesson=="Compact" and rows[1].lesson=="Compact")
		assert(rows[0].icon.Size==44 and rows[1].icon.Size==44)
		assert(rows[0].button.NextSelectionDown==rows[1].button)
		assert(rows[1].button.NextSelectionUp==rows[0].button)
	end
	verifyPair()
	assert(rows[0].hint:find("+29",1,true) and rows[1].button.Text=="To pot")
	rows[0].click() -- second press on Read must not dismiss the letter
	assert(reading==key and calls==0)
	now+=1
	-- A visitor takes the displayed loaf during a press. Never send a
	-- different gift or turn a held Give into a trip to the pot.
	data.showcase["1:1"]={recipeId=bread}
	update()
	verifyPair()
	assert(rows[1].button.Text=="Give 1" and rows[1].hint=="From case")
	now+=1
	GuiService.SelectedObject=rows[1].button
	local oldGive=rows[1].click
	update()
	assert(GuiService.SelectedObject==rows[1].button)
	data.showcase={}
	update()
	assert(GuiService.SelectedObject==rows[0].button and rows[1].button.Text=="To pot")
	rows[1].click()
	now+=1
	oldGive()
	assert(reading==key and not destination and data.coins==48 and calls==0)
	rows[3].click()
	verifyPair()
	assert(passCheck and rows[1].button.Text=="Pass now" and GuiService.SelectedObject==rows[0].button)
	local stale=rows[1].click
	local before=notes
	BakeryUI.close()
	assert(not passCheck and not reading and not currentPanel and notes==before)
	now+=1
	stale()
	assert(calls==0 and data.coins==48 and #data.wishes==2)
	panel.Visible=true
	data.enchanted[bread]=1
	update()
	showLetter(key)
	now+=1
	GuiService.SelectedObject=rows[1].button
	rows[1].click()
	assert(goldCheck and GuiService.SelectedObject==rows[0].button and rows[1].button.Text=="Give gold")
	verifyPair()
	local send=rows[1].click
	rows[0].click()
	assert(reading==key and not goldCheck)
	now+=1
	send()
	rows[1].click()
	assert(goldCheck and rows[1].hint=="1 gold from bag")
	BakeryUI.close()
	now+=1
	send()
	assert(not goldCheck and data.enchanted[bread]==1 and calls==0)
	BakeryUI.open,content.GetDescendants,renderers.Display=oldOpen,oldChildren,oldDisplay
end
