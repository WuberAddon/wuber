local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openDriving(w, d)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	return d.W.UI.settings
end

-- guards Wuber/UI/Settings/Rows.lua:857 (crew window Remove riders toggle shows opposite of captain setting)
test("mutation b3 settings rows: crew window Remove riders toggle keeps captain state on click", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local DR = d.W.Drive
	DR.IsCaptain = function() return false end
	local st = openDriving(w, d)
	local t = st.controls["drive.kickAfter"]
	ok(t and t.buttons and t.buttons[3], "drive.kickAfter segmented control")
	DR.opts().kickAfter = true
	DR.opts().kickNow = false
	d.W.UI.UpdateSettings()
	w:advance(0.5)
	d:scrollIntoView(t)
	d:clickOn(t.buttons[3])
	w:advance(0.5)
	eq(t.value, "full", "crew control remains on When full matching captain")
	eq(DR.opts().kickAfter, true, "saved kickAfter unchanged")
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Rows.lua:874 (Block and tell them fails to enable autoBlock)
test("mutation b3 settings rows: leavers Block and tell them enables autoBlock and tellBlocked", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = openDriving(w, d)
	local seg = st.controls["drive.leavers"]
	ok(seg, "drive.leavers segmented control")
	seg.buttons[3]:Click()
	d.W.Drive.opts().autoBlock = false
	d.W.Drive.opts().tellBlocked = false
	seg.buttons[1]:Click()
	eq(d.W.Drive.opts().autoBlock, true, "autoBlock enabled")
	eq(d.W.Drive.opts().tellBlocked, true, "tellBlocked enabled")
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Rows.lua:877 (Block quietly fails to enable autoBlock)
test("mutation b3 settings rows: leavers Block quietly enables autoBlock and disables tellBlocked", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = openDriving(w, d)
	local seg = st.controls["drive.leavers"]
	ok(seg, "drive.leavers segmented control")
	seg.buttons[3]:Click()
	d.W.Drive.opts().autoBlock = false
	d.W.Drive.opts().tellBlocked = true
	seg.buttons[2]:Click()
	eq(d.W.Drive.opts().autoBlock, true, "autoBlock enabled")
	eq(d.W.Drive.opts().tellBlocked, false, "tellBlocked disabled")
	T.clean(w)
end)
