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

-- guards Wuber/UI/Settings/Rows.lua aboutText and Mod.syncUpdates (4.2.1: the footer names this version and never a newer one)
test("mutation b5 settings rows: the footer says this version and the usual words, whatever older releases saved", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("window")
	w:advance(1)
	local about = d.W.UI.settings.about
	local usual = "Wuber " .. tostring(d.W.VERSION) .. " · summons on demand · wuber.io\n/wuber opens this app."
	eq(about:GetText(), usual, "the footer")
	d.W.db.newer = { ver = "9.9.9", at = T.H.EPOCH }
	about:SetText("")
	d.W.Mod("UI.Settings.Rows").syncUpdates()
	eq(about:GetText(), usual, "and again when it is written anew")
	T.clean(w)
end)
