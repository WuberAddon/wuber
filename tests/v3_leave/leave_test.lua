-- tests/v3_leave/leave_test.lua: the X of the window. One click closes it, always; a driver who is open stays open and has the big button,
-- one who is closed has nothing left on the screen.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)

local function closed(o)
	local s = X.console(o)
	s.d.W.UI.Toggle(true)
	s.w:advance(2)
	ok(s.d.env.WuberFrame:IsShown(), "control: the window is there")
	local open = s.d.W.Drive.IsOpen()
	s.d:clickOn(s.d.W.UI.state.close)
	s.w:advance(1)
	eq(s.d.env.WuberFrame:IsShown(), false, "one click closes the window")
	eq(s.d.W.Drive.IsOpen(), open, "and changes nothing else")
	return s
end
local function big(s) local b = s.d.env.WuberDriveButton return b ~= nil and H.visible(b) end

test("the X: one click closes an open driver's window, they stay open, and the big button is there", function()
	local s = closed({ open = true })
	eq(s.d.W.Drive.IsOpen(), true, "still open")
	eq(big(s), true, "the big button")
	s:done()
end)

test("the X: a paused driver, too", function()
	local s = closed({ open = true, paused = true })
	eq(big(s), true, "the big button")
	s:done()
end)

test("the X: a closed driver has nothing left on the screen", function()
	local s = closed({ open = false })
	eq(big(s), false, "no big button")
	s:done()
end)
