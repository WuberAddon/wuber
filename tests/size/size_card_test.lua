-- (2.9.0) Size on first run: the size card (UI.Coach, WuberSizeCard), the sizes by name (UI.SetSize, UI.SetDriveSize), the
-- Settings rows, and the default size (UI.DEFAULT_SCALE 1.0, Medium is 100%).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)

local function near(a, b, msg) ok(math.abs((a or -1) - b) < 0.002, (msg or "") .. ": " .. tostring(a) .. " ~ " .. tostring(b)) end

local function box(f)
	local r = H.rect(f)
	return r and { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h } or nil
end
-- two frames' boxes in screen units overlap (using layout engine's E.inter and E.K.SLOP)
local function overlap(a, b)
	local A, B = box(a), box(b)
	if not (A and B) then return false end
	local iw, ih = E.inter(A, B)
	return iw > E.K.SLOP and ih > E.K.SLOP
end

-- opens the window and waits for the card; the What's new card (an update) goes first and is put away as a player would,
-- and the two are never up together
local function open(w, r)
	r.W.UI.Toggle(true)
	for _ = 1, 80 do
		w:advance(0.25)
		local c = r.W.UI.SizeCard()
		local news = rawget(r.env, "WuberNewsCard")
		if news and news:IsShown() then
			ok(not (c and c:IsShown()), "never beside the What's new card")
			r.W.Mod("UI.WhatsNew").Hide()
		elseif c and c:IsShown() then
			return c
		end
	end
	return r.W.UI.SizeCard()
end

local function rider(saved, o)
	local w = T.newWorld()
	o = o or {}
	saved = saved or { coach = true }
	if saved.tipsOn == nil then saved.tipsOn = false end -- (the login tip card would go first: it and the size card wait for each other)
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

test("size 2.9.0: the size card shows once beside the window; a size applies at once; Done ends it for good", function()
	local w, r = rider()
	local UI = r.W.UI
	local c = open(w, r)
	ok(c and c:IsShown(), "the card shows on the first open")
	ok(not overlap(c, r.env.WuberFrame), "it stands beside the window, not over it")
	ok(not (c.driveSeg and c.driveSeg:IsShown()), "a rider is not asked about the driving window")
	for _, b in ipairs(c.seg.buttons) do
		if b.value == "large" then r:clickOn(b) end
	end
	w:advance(0.5)
	near(r.W.db.scale, 1.25, "Large saved")
	near(r.env.WuberFrame:GetScale(), 1.25, "the window took it at once")
	ok(not overlap(c, r.env.WuberFrame), "still beside the bigger window")
	r:clickOn(c.done)
	w:advance(0.5)
	ok(not c:IsShown(), "Done puts it away")
	eq(r.W.db.sizeAsked, true, "asked for good")
	UI.Toggle(false)
	w:advance(1)
	UI.Toggle(true)
	w:advance(5)
	ok(not c:IsShown(), "not again on the next open")
	T.clean(w)
end)

test("size 2.9.0: the card and the first-open guide never show together; closing the window with no pick brings the card back next time", function()
	local w, r = rider({ coach = false })
	local UI = r.W.UI
	local function both()
		local c = UI.SizeCard()
		local coach = UI.state.coach
		return c and c:IsShown() and coach and coach:IsShown()
	end
	-- (3.0.0) the guide goes first; the size card no longer flashes up for a second before it
	UI.Toggle(true)
	local guided = false
	for _ = 1, 120 do
		w:advance(0.25)
		local c = UI.SizeCard()
		ok(not (c and c:IsShown()), "no size card before the guide is done")
		local coach = UI.state.coach
		if coach and coach:IsShown() then guided = true break end
	end
	ok(guided, "the guide comes on the first open")
	w:advance(1)
	r:clickOn(UI.state.coach.skip)
	local c = open(w, r)
	ok(c and c:IsShown(), "the size card comes after it")
	ok(not both(), "never both at once")
	UI.Toggle(false)
	w:advance(2)
	ok(not UI.SizeCard():IsShown(), "the window closed: away for now")
	ok(r.W.db.sizeAsked ~= true, "not asked yet")
	c = open(w, r)
	ok(c and c:IsShown(), "back on the next open")
	r:clickOn(c.done)
	for _ = 1, 40 do
		w:advance(0.25)
		ok(not both() and not c:IsShown(), "and done with")
	end
	T.clean(w)
end)

test("size 2.9.0: players set up before (an old saved size) see it once too, with their size kept until they pick", function()
	local w, r = rider({ coach = true, scale = 1.2, scaleV = 2 })
	local c = open(w, r)
	ok(c and c:IsShown(), "shown once")
	near(r.W.db.scale, 1.2, "their size kept")
	r:clickOn(c.x)
	w:advance(0.5)
	eq(r.W.db.sizeAsked, true, "the x ends it too")
	near(r.W.db.scale, 1.2, "and keeps their size")
	T.clean(w)
end)

test("size 2.9.0: the driving window has its own size (Medium is the big button's), in the card and in Settings, Driving", function()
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
	local w, r = rider({ coach = true, sizeAsked = true })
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

test("size 2.9.0: a Warlock's card asks about the driving window too, and it applies at once", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { saved = { Wuber = { coach = true, tipsOn = false } } })
	T.settle(w)
	local c = open(w, d)
	ok(c and c:IsShown(), "shown")
	ok(c.driveSeg:IsShown(), "the driving window's sizes are there")
	ok(not overlap(c, d.env.WuberFrame), "beside the window")
	for _, b in ipairs(c.driveSeg.buttons) do
		if b.value == "small" then d:clickOn(b) end
	end
	w:advance(0.5)
	eq(d.W.UI.DriveSizeChoice(), "small", "Small picked")
	T.clean(w)
end)
