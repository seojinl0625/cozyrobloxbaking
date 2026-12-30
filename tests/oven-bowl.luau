-- Render only the one active spoon. Reopening the panel or receiving a
-- snapshot must disconnect its previous animation before starting another.
local game={}
function game:GetService(name)
	assert(name=="RunService")
	return {RenderStepped={Connect=function(_,tick)
		assert(not self.tick)
		self.tick=tick
		return {Disconnect=function()
			assert(self.tick==tick)
			self.tick=nil
		end}
	end}}
end
Palette.Dough={Lerp=function(self,_,portion) assert(portion==0.35) return self end}
function game:checkBowl(row,mixing,hint)
	assert(row.icon.Size==64 and row.icon.Visible)
	for _,picture in Instance.pictures do assert(picture.Parent~=row) end
	local spoon,dough
	for _,f in Instance.frames do
		if f.Name=="WoodenSpoon" then spoon=f end
		if f.Name=="ReadyDough" then dough=f end
	end
	if mixing then
		assert(spoon and not dough and self.tick and row.hint=="")
		self.tick(.1)
		assert(spoon.Parent.Rotation==15)
	else
		assert(not spoon and dough and not self.tick and row.hint==(hint or "Ready to bake!"))
	end
end
