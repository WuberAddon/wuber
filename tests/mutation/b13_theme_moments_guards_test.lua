-- Guard tests for Wuber/Theme/Tokens.lua, Wuber/FX/Moments.lua, and Wuber/UI/Moments.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

---------------------------------------------------------------------------
-- Wuber/Theme/Tokens.lua guards
---------------------------------------------------------------------------

-- guards Wuber/Theme/Tokens.lua:1120 (swap and->or: ThemeId reads W.db.theme when id is nil)
-- guards Wuber/Theme/Tokens.lua:1122 (cmp ==->~=: ThemeId accepts known theme id string)
-- guards Wuber/Theme/Tokens.lua:1123 (return -> nil: ThemeId falls back to DEFAULT_THEME on unknown id)
test("mutation b13 theme ThemeId resolves saved, known, and unknown theme ids", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local Tkn = W.Theme

	eq(Tkn.ThemeId("ember"), "ember", "known theme id returned as-is")
	eq(Tkn.ThemeId("no_such_theme"), Tkn.DEFAULT_THEME, "unknown theme id falls back to DEFAULT_THEME")
	W.db.theme = "ocean"
	eq(Tkn.ThemeId(nil), "ocean", "nil id reads W.db.theme")
	T.clean(w)
end)

-- guards Wuber/Theme/Tokens.lua:1132 (cmp ==->~=: ApplyTheme skips repaint when already active unless forced)
test("mutation b13 theme ApplyTheme skips unforced repeat, repaints on force, and updates glow aliases", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local Tkn = W.Theme

	local calls = 0
	local obj = {}
	Tkn.OnTheme(obj, function() calls = calls + 1 end)

	Tkn.ApplyTheme("ember")
	local afterEmber = calls
	ok(afterEmber >= 1, "OnTheme callback fired on theme switch")
	eq(Tkn.C.open[1], Tkn.C.glow[1], "C.open aliases C.glow")
	eq(Tkn.C.green[2], Tkn.C.glow[2], "C.green aliases C.glow")

	Tkn.ApplyTheme("ember", false)
	eq(calls, afterEmber, "unforced ApplyTheme on active theme skips repaint")

	Tkn.ApplyTheme("ember", true)
	eq(calls, afterEmber + 1, "forced ApplyTheme repaints active theme")
	T.clean(w)
end)

-- guards Wuber/Theme/Tokens.lua:1062 (cmp ==->~=: classic flag is true only for DEFAULT_THEME)
-- guards Wuber/Theme/Tokens.lua:1064 (drop statement: paintBackdrop calls showArt with classic flag)
-- guards Wuber/Theme/Tokens.lua:1113 (cmp ~=->==: RegisterBackdrop paints immediately when non-default theme is active)
test("mutation b13 theme RegisterBackdrop paints non-default themes and toggles classic showArt", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local Tkn = W.Theme

	eq(Tkn.RegisterBackdrop(nil, {}), nil, "nil frame returns nil")

	Tkn.ApplyTheme("ember")
	local seenClassic = nil
	local frame = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	local bd = Tkn.RegisterBackdrop(frame, { showArt = function(c) seenClassic = c end })
	ok(bd ~= nil, "RegisterBackdrop returns descriptor")
	eq(seenClassic, false, "non-default active theme paints backdrop immediately with classic=false")

	Tkn.ApplyTheme(Tkn.DEFAULT_THEME)
	eq(seenClassic, true, "switching to DEFAULT_THEME calls showArt(true)")
	T.clean(w)
end)

-- guards Wuber/UI/Moments.lua:71 (swap and->or: paying toast uses UI.PayTotal when available)
-- guards Wuber/UI/Moments.lua:80 (swap and->or: FlashMinimap only flashes when portalUp and window hidden)
test("mutation b13 moments onRide flashes minimap only when portalUp and hidden, and paying toast uses PayTotal", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	local flashes = {}
	local origFlash = UI.FlashMinimap
	UI.FlashMinimap = function(on) flashes[#flashes + 1] = on and true or false end
	local toasts = {}
	local origToast = UI.Toast
	UI.Toast = function(msg) toasts[#toasts + 1] = msg end
	local origPayTotal = UI.PayTotal
	UI.PayTotal = function() return 75000 end -- 7g 50s

	UI.Toggle(true)
	w:advance(2)
	W.ride = { id = "um1", state = "portal", portal = true, driver = "Anita Lift", dest = "Stormwind", price = 50000 }
	W.Fire("RIDE", W.ride)
	eq(flashes[#flashes], false, "minimap does not flash while window is open")

	UI.Toggle(false)
	w:advance(1)
	W.ride = { id = "um2", state = "portal", portal = true, driver = "Anita Lift", dest = "Stormwind", price = 50000 }
	W.Fire("RIDE", W.ride)
	eq(flashes[#flashes], true, "minimap flashes when portalUp and window hidden")

	W.ride = { id = "um2", state = "paying", driver = "Anita Lift", dest = "Stormwind", price = 50000 }
	W.Fire("RIDE", W.ride)
	ok(has(toasts[#toasts], "7g 50s"), "paying toast uses PayTotal amount")

	UI.FlashMinimap, UI.Toast, UI.PayTotal = origFlash, origToast, origPayTotal
	T.clean(w)
end)
