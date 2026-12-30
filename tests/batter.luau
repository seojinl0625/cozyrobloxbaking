-- Drive the real equipment through a bowl saved at each step. No changes to
-- ingredients, clocks or oven slots are allowed during a repaint.
for _,recipe in Recipes.List do
	d.ovens={}
	d.upgrades={Ovens=1}
	d.pot={choice=recipe.id,added={}}
	kit=fresh()
	local function check(state)
		refresh()
		local b=kit.batter
		local stirring=state=="Mixing"
		local waiting=state=="Ready"
		local hidden=state=="Empty" or state=="Picked"
		local card=kit.potTimer
		assert(card.gui.Enabled==(state~="Empty"))
		assert(card.picture.Text==(if state=="Empty" then "" else recipe.icon))
		if hidden then assert(card.fill.Size.X==0) end
		if waiting then assert(card.fill.Size.X==1) end
		if stirring then
			assert(card.fill.Size.X==1-(d.pot.readyAt-now)/Constants.MixSeconds)
		end
		assert((b.mound.Transparency==1)==hidden)
		assert(kit.spoon.stirring==stirring and kit.liquidLight.Enabled==(stirring or waiting))
		assert(#b.folds==3 and #b.oven==3)
		for _,fold in b.folds do
			assert(fold.Parent==kit.spoon and (fold.Transparency==0)==stirring)
			local p=fold.CFrame
			assert(math.sqrt(p.X^2+p.Z^2)+math.max(fold.Size.X,fold.Size.Z)/2<0.875)
		end
		for _,piece in b.oven do
			assert(piece.Parent==kit.model and (piece.Transparency==0)==waiting and piece.CFrame.Z < -1.4)
		end
		decorative(kit.model)
		return b.mound.Size.Y
	end
	check("Picked")
	assert(kit.potTimer.time.Text=="Picked" and kit.potPrompt.ActionText=="Open recipe")
	local total,count=0,0
	for _,n in recipe.ingredients do total+=n end
	local height=0
	for id,n in recipe.ingredients do
		for i=1,n do
			d.pot.added[id]=i
			count+=1
			local h=check("Filling")
			assert(h>height and d.pot.added[id]==i and kit.potTimer.fill.Size.X==count/total)
			height=h
			assert(kit.potTimer.time.Text==(if count==total then "Mix now!" else ("🥣 %d / %d"):format(count,total)))
			kit=fresh()
			assert(check("Filling")==h)
		end
	end
	d.pot={}
	check("Empty")
	d.pot={choice=recipe.id,recipeId=recipe.id,batches=2,readyAt=now+Constants.MixSeconds}
	local b=kit.batter
	local strip=kit.potTimer.fill
	local low=check("Mixing")
	now+=math.ceil(Constants.MixSeconds/2)
	local high=check("Mixing")
	assert(high>low and kit.batter==b and kit.potTimer.fill==strip)
	now=d.pot.readyAt
	local risen=check("Ready")
	assert(risen>high and kit.batter==b and kit.potTimer.time.Text=="🔥 To oven!")
	kit=fresh()
	assert(check("Ready")==risen and d.pot.batches==2)
	assert(actions.StartBake(nil,d,1))
	assert(check("Ready")==risen and d.pot.batches==1)
	d.ovens["2"]={recipeId=recipe.id,readyAt=now+1}
	check("Ready")
	assert(kit.potTimer.time.Text=="Ovens busy")
	now+=1
	check("Ready")
	assert(kit.potTimer.time.Text=="Collect first")
	d.ovens["2"]=nil
	assert(actions.StartBake(nil,d,2))
	check("Empty")
	assert(not d.pot.recipeId and kit.swirl.Rate==0)
end
