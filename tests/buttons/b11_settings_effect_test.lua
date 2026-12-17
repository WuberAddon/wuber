-- Tests: additional settings rows that have an observable offline effect (not just saved value).
-- Clicks each control via Client:clickOn(region) and verifies the feature's observable behaviour changes.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function openSection(ctx, sec, adv)
	local W = ctx.W
	if adv ~= nil then W.SetAdvanced(adv and true or false) end
	if not W.UI.state or not W.UI.state.win or not W.UI.state.win:IsShown() then
		W.UI.Toggle(true)
		ctx.w:advance(1)
	end
	W.UI.OpenSettings(sec)
	ctx.w:advance(1)
	return W.UI.settings
end

local function clickSeg(c, ctl, val)
	for _, b in ipairs(ctl.buttons) do
		if b.value == val then
			c:scrollIntoView(b)
			c:clickOn(b)
			return true
		end
	end
	return false
end

test("settings effect b11: advertOnline controls whether going online posts a public advert", function()
	local function runAdvertOnline(wantOn)
		local ctx = Lib.newWorld()
		local w, c, W = ctx.w, ctx.c, ctx.W
		w:joinChannel(c, "Trade - City")
		w:advance(1)
		W.Char().wizard = true
		W.Char().crew = {
			{ name = "Bea", role = "helper", app = false },
			{ name = "Cal Brown", role = "helper", app = false },
		}

		local st = openSection(ctx, "driving", false)
		local ctl = st.controls.advertOnline
		ok(ctl and ctl.on == true, "advertOnline starts on")
		if not wantOn then
			c:scrollIntoView(ctl)
			c:clickOn(ctl)
			w:advance(0.4)
			eq(ctl.on, false, "advertOnline toggled off")
		end

		W.UI.CloseSettings()
		w:advance(0.5)
		c:clickText("Drive")
		w:advance(1)
		local openBtn = W.Driver and W.Driver.ui and W.Driver.ui.console and W.Driver.ui.console.open
		ok(openBtn and openBtn:IsVisible(), "Drive Open button is visible")

		local before = 0
		for _, p in ipairs(w.chatPosts or {}) do
			if p.from == "Anita Lift" then before = before + 1 end
		end
		c:clickOn(openBtn)
		w:advance(2)
		local after = 0
		for _, p in ipairs(w.chatPosts or {}) do
			if p.from == "Anita Lift" then after = after + 1 end
		end
		eq(#w.errors, 0, "no Lua errors")
		return after - before
	end

	eq(runAdvertOnline(false), 0, "advertOnline off: clicking Open posts no advert")
	eq(runAdvertOnline(true), 1, "advertOnline on: clicking Open posts 1 advert")
end)

test("settings effect b11: autoLeave controls leaving the group after a paid ride", function()
	local function runAutoLeave(wantOn)
		local ctx = Lib.newWorld()
		local w, c, W = ctx.w, ctx.c, ctx.W
		local d = w:addClient("Dan Driver", { spot = "Orgrimmar", class = "WARLOCK", addons = { "Wuber" }, allowMissing = true })
		w:advance(2)
		d.W.Drive.SetOpen(true)
		w:advance(3)

		local st = openSection(ctx, "riding", true)
		local ctl = st.controls.autoLeave
		ok(ctl and ctl.on == true, "autoLeave starts on")
		if not wantOn then
			c:scrollIntoView(ctl)
			c:clickOn(ctl)
			w:advance(0.4)
			eq(ctl.on, false, "autoLeave toggled off")
		end

		ok(W.RequestRide("dan driver") ~= nil, "ride requested from Dan Driver")
		w:advance(0.5)
		d.env.C_PartyInfo.InviteUnit("Anita Lift")
		w:advance(2)
		ok(W.InGroup(), "rider is in driver group")

		ok(W.AutoLeave(W.ride) == wantOn, "W.AutoLeave reflects setting")
		w:advance(4)
		eq(#w.errors, 0, "no Lua errors")
		return W.InGroup()
	end

	ok(runAutoLeave(false), "autoLeave off: rider stays in group after ride")
	ok(not runAutoLeave(true), "autoLeave on: rider leaves group after ride")
end)

test("settings effect b11: plates toggles driver badges over nameplates", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.drivers["mia runner"] = { key = "mia runner", name = "Mia Runner", spot = "Undercity", state = "open", seen = W.Now(), adAt = W.Now(), online = true, badge = "flame" }
	c.env.C_CVar.SetCVar("nameplateShowFriends", "1")
	c:showPlate("Mia Runner")
	w:advance(0.5)
	ok(W.Plates.Count() > 0, "plates on: badge shown over driver nameplate")

	local st = openSection(ctx, "sound", false)
	local ctl = st.controls.plates
	ok(ctl and ctl.on == true, "plates starts on")
	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, false, "plates toggled off")
	eq(W.Plates.Count(), 0, "plates off: nameplate badges cleared")

	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, true, "plates toggled on")
	ok(W.Plates.Count() > 0, "plates on restored: badge shown over driver nameplate again")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect b11: foldWide switches between wide unfolded and narrow layout", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	c.wide = true
	W.db.coach = true
	W.db.pos = { point = "CENTER", rel = "CENTER", x = 150, y = 0 }
	local st = openSection(ctx, "window", true)
	local ctl = st.controls.foldWide
	ok(ctl ~= nil, "foldWide control exists")
	ok(W.UI.Fold.IsUnfolded(), "auto mode: wide window is unfolded")

	ok(clickSeg(c, ctl, "narrow"), "clicked Always narrow")
	w:advance(0.4)
	ok(not W.UI.Fold.IsUnfolded(), "narrow mode: window folded to narrow")

	ok(clickSeg(c, ctl, "auto"), "clicked Auto")
	w:advance(0.4)
	ok(W.UI.Fold.IsUnfolded(), "auto mode restored: window is unfolded again")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect b11: drive.locked prevents moving WuberDriveButton on drag", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Drive.SetOpen(true)
	w:advance(0.4)
	local st = openSection(ctx, "driving", true)
	ok(clickSeg(c, st.controls["drive.onScreen"], "always"), "set drive.onScreen always")
	w:advance(0.2)

	local btn = c.env.WuberDriveButton
	ok(btn and btn:IsShown(), "WuberDriveButton is shown")
	local ctl = st.controls["drive.locked"]
	ok(ctl and ctl.on == false, "drive.locked starts off")

	local calls = 0
	local origStartMoving = btn.StartMoving
	btn.StartMoving = function(self, ...)
		calls = calls + 1
		if origStartMoving then return origStartMoving(self, ...) end
	end

	local onDrag = btn:GetScript("OnDragStart")
	ok(type(onDrag) == "function", "WuberDriveButton has OnDragStart")
	local origShift = c.env.IsShiftKeyDown
	c.env.IsShiftKeyDown = function() return true end

	onDrag(btn)
	eq(calls, 1, "unlocked: shift-drag starts moving WuberDriveButton")

	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, true, "drive.locked toggled on")

	onDrag(btn)
	eq(calls, 1, "locked: shift-drag does not move WuberDriveButton")

	c:clickOn(ctl)
	w:advance(0.4)
	onDrag(btn)
	eq(calls, 2, "unlocked again: shift-drag moves WuberDriveButton")
	c.env.IsShiftKeyDown = origShift
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect b11: drive.showPass advertises passphrase support to riders", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local r = w:addClient("Rita Rider", { spot = "Ratchet", class = "MAGE", addons = { "Wuber" }, allowMissing = true })
	w:advance(2)
	W.Drive.SetOpen(true)
	w:advance(2)

	local st = openSection(ctx, "driving", true)
	local ctl = st.controls["drive.showPass"]
	ok(ctl and ctl.on == false, "drive.showPass starts off")
	ok(not (r.W.drivers["anita lift"] and r.W.drivers["anita lift"].showPass), "showPass off: rider does not see showPass")

	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(3)
	eq(ctl.on, true, "drive.showPass toggled on")
	ok(r.W.drivers["anita lift"] and r.W.drivers["anita lift"].showPass == true, "showPass on: rider sees showPass on driver entry")

	c:clickOn(ctl)
	w:advance(3)
	eq(ctl.on, false, "drive.showPass toggled off")
	ok(not (r.W.drivers["anita lift"] and r.W.drivers["anita lift"].showPass), "showPass off again: rider entry clears showPass")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect b11: drive.whisperMode changes W.Drive.ChatMode", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Drive.SetOpen(true)
	w:advance(0.4)
	local st = openSection(ctx, "driving", true)
	local ctl = st.controls["drive.whisperMode"]
	ok(ctl ~= nil, "drive.whisperMode control exists")

	ok(clickSeg(c, ctl, "off"), "clicked whisperMode off")
	w:advance(0.4)
	eq(W.Drive.ChatMode(), "off", "whisperMode off: ChatMode returns off")

	ok(clickSeg(c, ctl, "box"), "clicked whisperMode box")
	w:advance(0.4)
	eq(W.Drive.ChatMode(), "box", "whisperMode box: ChatMode returns box")

	ok(clickSeg(c, ctl, "auto"), "clicked whisperMode auto")
	w:advance(0.4)
	ok(W.Drive.ChatMode() ~= "off" and W.Drive.ChatMode() ~= "box", "whisperMode auto: ChatMode returns button mode (" .. tostring(W.Drive.ChatMode()) .. ")")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect b11: tips toggles whether UI.Tips shows a login tip", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local tipsMod = W.Mod("UI.Tips")
	ok(tipsMod ~= nil, "UI.Tips module exists")

	local st = openSection(ctx, "riding", false)
	local ctl = st.controls.tips
	ok(ctl and ctl.on == true, "tips starts on")
	eq(tipsMod.IsOn(), true, "tips on: UI.Tips.IsOn() is true")

	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, false, "tips toggled off")
	eq(tipsMod.IsOn(), false, "tips off: UI.Tips.IsOn() is false")

	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, true, "tips toggled on")
	eq(tipsMod.IsOn(), true, "tips on restored: UI.Tips.IsOn() is true")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect b11: drive.bell and drive.bellTest ring the alert character", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local b = w:addClient("Ben Bell", { spot = "Orgrimmar", class = "MAGE", addons = { "Wuber" }, allowMissing = true })
	w:advance(2)
	W.Drive.SetOpen(true)
	w:advance(0.4)

	local st = openSection(ctx, "driving", true)
	local bellField = st.controls["drive.bell"]
	local bellTest = st.controls["drive.bellTest"]
	ok(bellField and bellTest, "drive.bell and drive.bellTest controls exist")

	c:scrollIntoView(bellTest)
	c:clickOn(bellTest)
	w:advance(0.4)
	ok(not (b.env.WuberBell and b.env.WuberBell:IsShown()), "no bell set: Ben Bell banner not shown")

	c:scrollIntoView(bellField.edit)
	c:clickOn(bellField.edit)
	bellField.edit:SetText("Ben Bell")
	local onEnter = bellField.edit:GetScript("OnEnterPressed")
	if onEnter then onEnter(bellField.edit) end
	w:advance(0.4)

	c:scrollIntoView(bellTest)
	c:clickOn(bellTest)
	w:advance(4)
	ok(b:said("Test from Anita") or (b.env.WuberBell and b.env.WuberBell:IsShown()), "bell set and Test clicked: Ben Bell received test alert")
	eq(#w.errors, 0, "no Lua errors")
end)
