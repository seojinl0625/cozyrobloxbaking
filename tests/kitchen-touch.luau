-- Simulate the input and scrolling signals independently. Deliver Activated
-- even for canceled gestures to test the guard rather than the mock.
content.CanvasPosition={Y=0}
content.scrollers={}
function content:GetPropertyChangedSignal(name)
	assert(name=="CanvasPosition")
	return {Connect=function(_,fn)
		local link={}
		self.scrollers[link]=fn
		function link:Disconnect() content.scrollers[self]=nil end
		return link
	end}
end
function content:press(picture)
	local finger={Position={X=40,Y=20},UserInputType=Enum.UserInputType.Touch,UserInputState=0}
	local events={}
	function finger:GetPropertyChangedSignal(name)
		assert(name=="Position" or name=="UserInputState")
		return {Connect=function(_,fn)
			events[name]=fn
			return {Disconnect=function() events[name]=nil end}
		end}
	end
	function finger:move(x,y)
		self.Position={X=x,Y=y}
		events.Position()
	end
	function finger:finish(cancel)
		self.UserInputState=if cancel then Enum.UserInputState.Cancel else Enum.UserInputState.End
		events.UserInputState()
		assert(not next(events))
		picture.Activated.fire(self)
	end
	picture.InputBegan.fire(finger)
	return finger
end
function content:swipes(picture)
	local drag=self:press(picture)
	drag:move(55,20)
	drag:move(40,20)
	drag:finish()
	local scroll=self:press(picture)
	for _,y in {24,0} do
		self.CanvasPosition.Y=y
		for _,fn in self.scrollers do fn() end
	end
	scroll:finish()
	self:press(picture):finish(true)
	assert(not next(self.scrollers))
end
function content:tap(picture)
	local older=self:press(picture)
	local finger=self:press(picture)
	older:finish()
	finger:move(43,24)
	finger:finish()
	picture.Activated.fire(finger)
	assert(not next(self.scrollers))
end
