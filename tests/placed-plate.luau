-- Exercise the real local outline against the case models above.
do
	local BakeryUI,Workspace={},{}
	local Players={LocalPlayer={UserId=42}}
	local state={data=data}
	local target=plot.cases[2].CaseHitbox
	local neighbor=plot.cases[1].CaseHitbox
	neighbor:SetAttribute("CaseIndex",2)
	neighbor:SetAttribute("Owner",7)
	target:SetAttribute("Owner",42)
	local gap=6
	local position=setmetatable({}, {__sub=function() return {Magnitude=gap} end})
	local function myRoot() return {Position=position} end
	local CollectionService={GetTagged=function() return {neighbor,target} end}
	local callbacks={}
	local task={delay=function(t,fn) assert(t==4) table.insert(callbacks,fn) end}
	for _,hit in {neighbor,target} do
		hit.Position=position
		function hit:IsDescendantOf(root) return root==Workspace end
	end
	--[[DisplayView]]
	--[[Reveal]]
	data.tutorialDone=true
	data.stats={baked=2}
	data.goods,data.enchanted={},{}
	local receipt={key="2:8",id="CountryBread",gold=true}
	displayView.placed=receipt
	BakeryUI.revealPlate()
	assert(#callbacks==0)
	for _,slot in {7,8} do data.showcase["2:"..slot]={recipeId=receipt.id,enchanted=true} end
	check(data)
	local shelf=plot.cases[2].Treats
	target:SetAttribute("Hidden",true)
	BakeryUI.revealPlate()
	target:SetAttribute("Hidden",false)
	gap=11
	BakeryUI.revealPlate()
	gap=6
	receipt.gold=false
	BakeryUI.revealPlate()
	receipt.gold=true
	local current=shelf.Slot8:GetAttribute("DisplayKey")
	for _,wrong in {"StrawberryTart:Heart*","CountryBread:Classic"} do
		shelf.Slot8:SetAttribute("DisplayKey",wrong)
		BakeryUI.revealPlate()
	end
	assert(#callbacks==0 and not first.Slot8.JustPlaced)
	shelf.Slot8:SetAttribute("DisplayKey",current)
	BakeryUI.revealPlate()
	local glow=shelf.Slot8.JustPlaced
	assert(glow.Adornee==shelf.Slot8 and not shelf.Slot7.JustPlaced and not first.Slot8.JustPlaced)
	assert(glow.FillTransparency==1 and glow.DepthMode=="Occluded")
	receipt.key="2:7"
	BakeryUI.revealPlate()
	local nextGlow=shelf.Slot7.JustPlaced
	callbacks[1]()
	assert(glow.dead and not nextGlow.dead)
	callbacks[2]()
	assert(nextGlow.dead)
	-- Identical refills cannot inherit the previous plate's receipt.
	for _,waiting in {true,false} do
		displayView.leftShelf=nil
		displayView.placed=if waiting then nil else receipt
		displayView.pending=if waiting then {key=receipt.key} else nil
		local before=table.clone(data)
		before.showcase=table.clone(data.showcase)
		local plate=shelf.Slot7
		data.showcase["2:7"]=nil
		updateTray(before,data)
		check(data)
		assert(plate.dead and displayView.leftShelf)
		data.showcase["2:7"]={recipeId=receipt.id,enchanted=true}
		check(data)
		displayView.placed=receipt
		BakeryUI.revealPlate()
		assert(#callbacks==2 and not shelf.Slot7.JustPlaced)
	end
	neighbor:SetAttribute("CaseIndex",1)
end
