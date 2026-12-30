-- The direction button reopens the guide by closing the wrong window.
-- The guide tests check the hand, including a station replaced during play.
do
	local manualPot=false
	local regular=false
	--[[PotEntry]]
		regular=true
	end
	local before=calls
	local function visit(panel)
		now+=2
		regular=false
		currentPanel=panel
		GuiService.SelectedObject=nil
		snapshot()
	end
	local function route(text)
		assert(not regular and #buttons==2 and buttons[2].Text=="All controls")
		assert(buttons[1].Name=="LessonRoute" and buttons[1].Text==text and buttons[1].Size.height>=48)
		assert(kitchenFocus("KitchenPot")==buttons[1])
		return buttons[1].click
	end
	beginner()
	data.pot={}
	visit("Oven")
	local stale=route("Find pot")
	data.pot.choice=bread
	snapshot()
	stale()
	assert(currentPanel=="Oven" and rows[1].hint=="Mix your bread first.")
	route("Find pot")()
	assert(currentPanel==nil and data.pot.choice==bread and calls==before)
	data.pot={}
	data.ovens["1"]={recipeId=bread,readyAt=now+12}
	visit("Pot")
	assert(rows[-1].button.Text=="Brush 0/3" and deadline==data.ovens["1"].readyAt)
	route("Find oven")
	GuiService.SelectedObject=rows[-1].button
	rows[-1].click()
	assert(rows[-1].button.Text=="Brush 1/3")
	local held=holdDecoration(rows[-1].button,nil,Enum.KeyCode.ButtonA)
	now=deadline
	render()
	assert(GuiService.SelectedObject==buttons[1] and rows[1].hint=="Ready to collect!")
	held(Enum.UserInputState.End)
	route("Find oven")()
	assert(currentPanel=="Pot")
	now+=1
	route("Find oven")()
	assert(not currentPanel and data.ovens["1"] and not data.pot.recipeId)
	state=nil
	visit("Pot")
	route("Find oven")
	buttons[2].click()
	assert(manualPot and opened=="Pot")
	visit("Pot")
	assert(regular)
	manualPot=false
	data.ovens={}
	data.stats.baked=1
	for _,bag in {"goods","enchanted"} do
		data[bag][bread]=1
		for _,panel in {"Pot","Oven"} do
			visit(panel)
			local find=route("Find case")
			ticket={recipeId=bread}
			find()
			assert(currentPanel==panel)
			ticket=nil
			find()
			find()
			assert(not currentPanel and data[bag][bread]==1 and not next(data.showcase))
		end
		data[bag]={}
	end
	data.stats.baked=0
	visit("Oven")
	route("Find pot")
	buttons[2].click()
	assert(manualOven and opened=="Oven")
	manualOven=false
	data.tutorialDone=true
	visit("Oven")
	assert(#buttons==0 and expanded==2)
	data.tutorialDone=false
	data.pot={choice=bread,added={Milk=1}}
	visit("Oven")
	assert(#buttons==0 and data.pot.added.Milk==1)
	assert(calls==before and data.coins==80 and not next(data.ovens) and not next(data.showcase))
end
