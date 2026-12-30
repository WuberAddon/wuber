-- (2.9.0) The window's size: the sizes by name (UI.SetSize, UI.SetDriveSize), the Settings rows, and the default size (UI.DEFAULT_SCALE 1.0,
-- Medium is 100%). (The card that asked for a size at the first open went in 3.0.0.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local function near(a, b, msg) ok(math.abs((a or -1) - b) < 0.002, (msg or "") .. ": " .. tostring(a) .. " ~ " .. tostring(b)) end

local function rider(saved, o)
	local w = T.newWorld()
	o = o or {}
	saved = saved or { coach = true }
	o.saved = { Wuber = saved }
	local r = T.rider(w, T.TESTCHAR, o)
	T.settle(w)
	return w, r
end

test("size 2.9.0: a saved size is never changed; no saved size is Fit my screen", function()
	local w, r = rider()
	eq(r.W.UI.SizeChoice(), "fit", "no size saved: Fit my screen")
	T.clean(w)
	-- the sizes by name: Medium is the default, 100%
	eq(r.W.UI.DEFAULT_SCALE, 1.0, "the default size is 100%")
	eq(r.W.UI.SIZES.medium, r.W.UI.DEFAULT_SCALE, "Medium is the default")
	ok(r.W.UI.SIZES.small < r.W.UI.SIZES.medium and r.W.UI.SIZES.medium < r.W.UI.SIZES.large, "Small < Medium < Large")
	local w2, r2 = rider({ coach = true, scale = 1.2, scaleV = 2 })
	near(r2.W.UI.WantedScale(), 1.2, "a saved 1.2 stays")
	eq(r2.W.UI.SizeChoice(), "custom", "1.2 is none of the named sizes")
	T.clean(w2)
end)

test("size 2.9.0: a new player on a big screen starts at 100%, and Medium is 100%", function()
	local w, r = rider(nil, { screenW = 3840, screenH = 2160 })
	near(r.W.UI.WantedScale(), 1.0, "no size saved: 100%")
	eq(r.W.db.scale, nil, "nothing saved by looking")
	r.W.UI.SetSize("medium")
	near(r.W.db.scale, 1.0, "Medium saves 100%")
	eq(r.W.UI.SizeChoice(), "medium", "and reads as Medium")
	T.clean(w)
end)

test("size 2.9.0: MigrateScale never changes a saved size (1.15 and 1.0 stay)", function()
	for _, saved in ipairs({ 1.15, 1.0, 1.25, 0.8 }) do
		local w, r = rider({ coach = true, scale = saved })
		r.W.db.scale, r.W.db.scaleV = saved, nil
		r.W.UI.MigrateScale()
		near(r.W.db.scale, saved, "a saved " .. saved .. " stays after the migration")
		eq(r.W.db.scaleV, 2, "version marked")
		near(r.W.UI.WantedScale(), math.min(saved, 2), "and the window wants it")
		T.clean(w)
	end
	-- a whole load of a saved 1.15 (his): the window is drawn at 1.15
	local w, r = rider({ coach = true, scale = 1.15 })
	near(r.env.WuberFrame:GetScale(), 1.15, "the window drawn at the saved 1.15")
	T.clean(w)
end)

test("size 2.9.0: the driving window has its own size (Medium is the big button's), in Settings, Driving", function()
	local w, r = rider({ coach = true })
	local UI = r.W.UI
	eq(UI.DriveSizeChoice(), "medium", "Medium by default")
	eq(UI.DriveScale(), 1, "the button's own size")
	ok(UI.SetDriveSize("small"), "Small")
	near(r.W.db.miniScale, 0.8, "saved")
	eq(UI.DriveSizeChoice(), "small", "read back")
	ok(UI.SetDriveSize("medium"), "Medium")
	eq(r.W.db.miniScale, nil, "Medium saves nothing")
	eq(UI.SetDriveSize("huge"), false, "an unknown size is refused")
	UI.Toggle(true)
	w:advance(1)
	UI.OpenSettings("drive")
	w:advance(1)
	local st = UI.settings
	local seg = st.controls["drive.miniSize"]
	ok(seg and seg.buttons, "the Driving window size row is there")
	for _, b in ipairs(seg.buttons) do
		if b.value == "large" then r:scrollIntoView(b) r:clickOn(b) end
	end
	w:advance(0.5)
	near(r.W.db.miniScale, 1.25, "Large from Settings")
	r:scrollIntoView(st.controls["drive.miniSizeReset"])
	r:clickOn(st.controls["drive.miniSizeReset"])
	w:advance(0.5)
	eq(r.W.db.miniScale, nil, "Reset: Medium")
	eq(seg.value, "medium", "the row shows it")
	T.clean(w)
end)

test("size 2.9.0: Settings, This window: the size by name sets the window and follows the slider", function()
	local w, r = rider({ coach = true })
	local UI = r.W.UI
	UI.Toggle(true)
	w:advance(1)
	UI.OpenSettings("window")
	w:advance(1)
	local st = UI.settings
	local seg = st.controls.sizeChoice
	ok(seg and seg.buttons, "the Window size row is there")
	eq(seg.value, "fit", "Fit my screen while no size is saved")
	for _, b in ipairs(seg.buttons) do
		if b.value == "small" then r:scrollIntoView(b) r:clickOn(b) end
	end
	w:advance(0.5)
	near(r.W.db.scale, 0.8, "Small saved")
	near(r.env.WuberFrame:GetScale(), 0.8, "the window took it")
	UI.SetSize("fit")
	w:advance(0.5)
	eq(seg.value, "fit", "the row follows a size set elsewhere")
	eq(r.W.db.scale, nil, "Fit my screen saves nothing")
	T.clean(w)
end)
