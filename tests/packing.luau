-- Exercise the real box with cloned models and camera changes.
local Widgets={corner=noop,button=function(parent,caption,enabled,click)
	local button=Instance.new("TextButton")
	button.Text,button.click,button.Parent=caption,click,parent
	return button
end}
local UDim2={new=noop,fromOffset=point}
CFrame.lookAt=noop
local base=Instance.new
Instance.new=function(class)
	local obj=base(class)
	obj.AbsoluteSize={X=194,Y=112}
	function obj:GetPropertyChangedSignal(property)
		assert(property=="AbsoluteSize")
		return {Connect=function(_,fn) self.resize=fn end}
	end
	return obj
end
local model={Clone=function()
	local food=Instance.new("Model")
	food.Name="Pastry"
	function food:ScaleTo(scale) self.scale=scale end
	function food:PivotTo(pose) self.pose=pose end
	return food
end}
--[[Box]]
for n=1,3 do
	for magic=0,n do
		local parent=Instance.new("Frame")
		local count=0
		Widgets.packingBox(parent,model,n,magic,0,88,function(value) count=value return true end)
		local card=parent.PastryBox
		local view=card.ViewportFrame
		local button=card.TextButton
		assert(button.Name=="Letter_Pack_88" and button.Text:find("0/"..n))
		local angle=view.CurrentCamera.FieldOfView
		view.AbsoluteSize.X=510
		view.resize()
		assert(view.CurrentCamera.FieldOfView<=angle and view.CurrentCamera.FieldOfView>30)
		local liners,gold=0,0
		for _,obj in view.children do
			if obj.Name=="Liner" then
				liners+=1
				if obj.Color==Palette.Starlight then gold+=1 end
			end
		end
		assert(liners==n and gold==magic and not view.Pastry)
		for i=1,n do
			button.click()
			local food=view.Pastry
			assert(count==i and food.scale==0.49 and food.pose.Y==0.06)
			assert(math.abs(food.pose.X-(i-(n+1)/2)*1.44)<0.001)
			assert((view.Knot~=nil)==(i==n))
		end
		assert(button.Text:find("Again"))
		button.click()
		assert(count==0 and view.Knot.dead and view.Pastry.dead)
		button.click()
		assert(count==1 and not view.Pastry.dead)
		card.Parent=nil
		button.click()
		assert(count==1)
	end
end
