-- Cases taken out of tests/mutation/b5_ui_settings_rows_guards_test.lua when version 3 was split up: they look at the screens of the part "setdriving" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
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

local function findKeyCapture(set)
	for _, ch in ipairs({ set:GetParent():GetChildren() }) do
		if ch.GetScript and ch:GetScript("OnKeyDown") then
			return ch
		end
	end
end

local function scrollToControl(w, st, ctl)
	local wheel = st.clip and st.clip:GetScript("OnMouseWheel")
	if not wheel or not ctl or not ctl.GetTop or not st.clip.GetTop then return end
	for _ = 1, 40 do
		local ct, cb = st.clip:GetTop(), st.clip:GetBottom()
		local rt, rb = ctl:GetTop(), ctl:GetBottom()
		if rt and rb and ct and cb and rt <= ct and rb >= cb then return end
		if rt and ct and rt > ct then
			wheel(st.clip, 2)
		else
			wheel(st.clip, -2)
		end
		w:advance(1)
	end
end

-- guards Wuber/UI/Settings/Rows.lua:384 (r ~= nil -> r == nil: soundInBgOff ignores GetCVar "0")
test("mutation b5 settings rows: Alert character tooltip warns when Sound in Background is off", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local origCC, origGet = d.env.C_CVar, d.env.GetCVar
	d.env.C_CVar = nil
	d.env.GetCVar = function(name)
		if name == "Sound_EnableSoundWhenGameIsInBG" then return "0" end
	end
	local st = openDriving(w, d)
	local field = st.controls["drive.bell"]
	ok(field and field.edit and field.edit.wuberTip, "drive.bell edit has wuberTip")
	local tipText = field.edit.wuberTip.text(field.edit)
	ok(tipText:find("Sound in Background is off", 1, true) ~= nil, "tooltip mentions Sound in Background is off")
	d.env.C_CVar, d.env.GetCVar = origCC, origGet
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Rows.lua:593 (and -> or: captain treated as crewWindow)
test("mutation b5 settings rows: captain window can toggle Show ride passphrase", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	d.W.Drive.IsCaptain = function() return true end
	d.W.Drive.opts().showPass = false
	local st = openDriving(w, d)
	local t = st.controls["drive.showPass"]
	ok(t, "drive.showPass toggle")
	scrollToControl(w, st, t)
	d:clickOn(t)
	w:advance(0.5)
	eq(d.W.Drive.opts().showPass, true, "captain click enables showPass")
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Rows.lua:712 (fr == set -> fr ~= set: GLOBAL_MOUSE_DOWN on Set cancels capture)
-- guards Wuber/UI/Settings/Rows.lua:714 (drop statement: GLOBAL_MOUSE_DOWN elsewhere leaves capture active)
-- guards Wuber/UI/Settings/Rows.lua:728 (drop statement: st.capturing not cleared after binding a key)
-- guards Wuber/UI/Settings/Rows.lua:731 (key == "ESCAPE" -> key ~= "ESCAPE": Escape binds or blocks normal key)
test("mutation b5 settings rows: key capture starts disabled, ignores Esc, cancels on outside click, and stops after one key", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = openDriving(w, d)
	local set = st.controls["drive.key"]
	ok(set, "drive.key Set button")
	local cap = findKeyCapture(set)
	ok(cap, "key capture frame")
	eq(cap:IsKeyboardEnabled(), false, "keyboard disabled before clicking Set")

	local origFoci = d.env.GetMouseFoci
	d:scrollIntoView(set)
	-- Click Set, then GLOBAL_MOUSE_DOWN on Set keeps capture alive
	d:clickOn(set)
	d.env.GetMouseFoci = function() return { set } end
	cap:GetScript("OnEvent")(cap, "GLOBAL_MOUSE_DOWN")
	cap:GetScript("OnKeyDown")(cap, "F8")
	eq(d.W.db.drive.button.key, "F8", "F8 bound while capture kept alive on Set")

	-- Pressing another key after capture finished does not overwrite keybind
	cap:GetScript("OnKeyDown")(cap, "F9")
	eq(d.W.db.drive.button.key, "F8", "subsequent key does not overwrite F8")

	-- Escape cancels without changing keybind
	d:clickOn(set)
	cap:GetScript("OnKeyDown")(cap, "ESCAPE")
	eq(d.W.db.drive.button.key, "F8", "Escape does not overwrite F8")

	-- GLOBAL_MOUSE_DOWN outside Set cancels capture
	d:clickOn(set)
	d.env.GetMouseFoci = function() return {} end
	cap:GetScript("OnEvent")(cap, "GLOBAL_MOUSE_DOWN")
	cap:GetScript("OnKeyDown")(cap, "F10")
	eq(d.W.db.drive.button.key, "F8", "outside click cancelled capture")

	d.env.GetMouseFoci = origFoci
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Rows.lua:748 (SetKey == "function" -> ~= "function": Clear button fails to clear keybind)
test("mutation b5 settings rows: Clear button removes the big button keybind", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	d.W.Drive.SetKey("F8")
	eq(d.W.db.drive.button.key, "F8", "initial key F8")
	local st = openDriving(w, d)
	local set = st.controls["drive.key"]
	ok(set, "drive.key Set button")
	local clear
	for _, ch in ipairs({ set:GetParent():GetChildren() }) do
		if ch ~= set and ch.label and ch.label.GetText and ch.label:GetText() == "Clear" then
			clear = ch
			break
		end
	end
	ok(clear, "Clear button")
	local setKeyCalls = 0
	local origSetKey = d.W.Drive.SetKey
	d.W.Drive.SetKey = function(k)
		setKeyCalls = setKeyCalls + 1
		return origSetKey(k)
	end
	d:scrollIntoView(clear)
	d:clickOn(clear)
	w:advance(0.2)
	d.W.Drive.SetKey = origSetKey
	eq(setKeyCalls, 1, "Clear calls Drive.SetKey")
	eq(d.W.db.drive.button.key, nil, "Clear removes saved keybind")
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Rows.lua:1001 (always sets shown=true and keepClosed=true)
-- guards Wuber/UI/Settings/Rows.lua:1004 (waiting sets shown=true and keepClosed=false)
-- guards Wuber/UI/Settings/Rows.lua:1007 (wuber sets shown=false)
test("mutation b5 settings rows: Big button on screen segmented control updates shown and keepClosed", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = openDriving(w, d)
	local seg = st.controls["drive.onScreen"]
	ok(seg, "drive.onScreen segmented control")
	scrollToControl(w, st, seg.buttons[3])
	d:clickOn(seg.buttons[3])
	eq(d.W.db.drive.button.shown, false, "Only in Wuber sets shown=false")
	d:clickOn(seg.buttons[1])
	eq(d.W.db.drive.button.shown, true, "Always sets shown=true")
	eq(d.W.db.drive.button.keepClosed, true, "Always sets keepClosed=true")
	d:clickOn(seg.buttons[3])
	d:clickOn(seg.buttons[2])
	eq(d.W.db.drive.button.shown, true, "When riders wait sets shown=true")
	eq(d.W.db.drive.button.keepClosed, false, "When riders wait sets keepClosed=false")
	T.clean(w)
end)
