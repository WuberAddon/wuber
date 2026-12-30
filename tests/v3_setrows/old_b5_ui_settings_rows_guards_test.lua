-- Cases taken out of tests/mutation/b5_ui_settings_rows_guards_test.lua when version 3 was split up: they look at the screens of the part "setrows" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- guards Wuber/UI/Settings/Rows.lua:350 (and->or: C_CVar.GetCVar result overwritten by GetCVar)
-- guards Wuber/UI/Settings/Rows.lua:352 (r ~= nil -> r == nil: GetCVar fallback ignored)
-- guards Wuber/UI/Settings/Rows.lua:357 (s == "0" -> s ~= "0": "1" treated as off)
-- guards Wuber/UI/Settings/Rows.lua:359 (n == 1 -> n ~= 1: non-1 numeric CVar treated as on)
-- guards Wuber/UI/Settings/Rows.lua:361 (p == true -> p ~= true: non-boolean/non-1 string treated as on)
-- guards Wuber/UI/Settings/Rows.lua:367 (ok -> not ok: GetCVarBool fallback ignored)
-- guards Wuber/UI/Settings/Rows.lua:369 (p == true -> p ~= true: GetCVarBool inverted)
test("mutation b5 settings rows: friendlyPlatesOn handles C_CVar, GetCVar, numeric, string and GetCVarBool fallbacks", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local Rows = d.W.Mod("UI.Settings.Rows")
	local origCC, origGet, origBool = d.env.C_CVar, d.env.GetCVar, d.env.GetCVarBool

	-- C_CVar.GetCVar takes precedence over GetCVar
	d.env.C_CVar = { GetCVar = function(name) if name == "nameplateShowFriends" then return "1" end end }
	d.env.GetCVar = function(name) if name == "nameplateShowFriends" then return "0" end end
	d.env.GetCVarBool = nil
	eq(Rows.friendlyPlatesOn(), true, "C_CVar '1' wins over GetCVar '0'")

	-- GetCVar fallback when C_CVar is absent
	d.env.C_CVar = {}
	d.env.GetCVar = function(name) if name == "nameplateShowFriends" then return "1" end end
	eq(Rows.friendlyPlatesOn(), true, "GetCVar '1' returns true")

	d.env.GetCVar = function(name) if name == "nameplateShowFriends" then return "0" end end
	eq(Rows.friendlyPlatesOn(), false, "GetCVar '0' returns false")

	-- Numeric CVar other than 1 is false
	d.env.GetCVar = function(name) if name == "nameplateShowFriends" then return 2 end end
	eq(Rows.friendlyPlatesOn(), false, "numeric 2 is not 1")

	-- Non-numeric non-1 string is false; boolean true is true
	d.env.GetCVar = function(name) if name == "nameplateShowFriends" then return "yes" end end
	eq(Rows.friendlyPlatesOn(), false, "non-boolean string 'yes' is false")
	d.env.GetCVar = function(name) if name == "nameplateShowFriends" then return true end end
	eq(Rows.friendlyPlatesOn(), true, "boolean true is true")

	-- GetCVarBool fallback when both GetCVar functions return nil
	d.env.GetCVar = function() return nil end
	d.env.GetCVarBool = function(name) if name == "nameplateShowFriends" then return true end end
	eq(Rows.friendlyPlatesOn(), true, "GetCVarBool true returns true")

	d.env.GetCVarBool = function(name) if name == "nameplateShowFriends" then return false end end
	eq(Rows.friendlyPlatesOn(), false, "GetCVarBool false returns false")

	d.env.C_CVar, d.env.GetCVar, d.env.GetCVarBool = origCC, origGet, origBool
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Rows.lua:1206 (newerVersion shown in aboutText on NEWER_VERSION)
test("mutation b5 settings rows: about footer updates when NEWER_VERSION fires", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("window")
	w:advance(1)
	local origNewer = d.W.NewerVersion
	d.W.NewerVersion = function() return "9.9.9" end
	d.W.Fire("NEWER_VERSION")
	local txt = d.W.UI.settings.about and d.W.UI.settings.about:GetText() or ""
	ok(txt:find("Wuber " .. tostring(d.W.VERSION), 1, true) ~= nil, "about footer shows current version")
	ok(txt:find("Wuber 9.9.9 is out", 1, true) ~= nil, "about footer shows newer version")
	d.W.NewerVersion = origNewer
	T.clean(w)
end)
