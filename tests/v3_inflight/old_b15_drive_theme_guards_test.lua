-- Cases taken out of tests/mutation/b15_drive_theme_guards_test.lua when version 3 was split up: they look at the screens of the part "inflight" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/UI/InFlight.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/InFlight.lua:89 (cmp <-> >=: InFlight picks pricier driver on equal prominence)
test("mutation b15 inflight picks cheaper open driver on equal prominence", function()
	local w = T.newWorld({ clubs = true })
	local r = T.rider(w, T.DAN, { spot = "Durotar", screenW = 1024, screenH = 768 })
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local mod = W.Mod("UI.InFlight")
	r.env.UnitOnTaxi = function() return true end
	W.FlightLeft = function() return 180, "Orgrimmar" end
	UI.Drivers = function()
		return {
			{ key = "expensive", name = "Expensive Driver", state = "open", dest = "Orgrimmar", price = 9000 },
			{ key = "cheap", name = "Cheap Driver", state = "open", dest = "Orgrimmar", price = 4000 },
		}
	end
	UI.Prominence = function() return 1 end
	UI.SummonWait = function() return 30 end
	local shown = mod.Check()
	eq(shown, true, "in-flight card shown")
	local card = r.env.WuberInFlight
	ok(card ~= nil, "card frame exists")
	eq(mod.Driver(), "cheap", "cheaper driver selected on equal prominence")
	T.clean(w)
end)

-- guards Wuber/UI/InFlight.lua:125 (drop statement: clicking Don't show fails to save midFlight=false)
test("mutation b15 inflight clicking Dont show saves midFlight false", function()
	local w = T.newWorld({ clubs = true })
	local r = T.rider(w, T.DAN, { spot = "Durotar", screenW = 1024, screenH = 768 })
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local mod = W.Mod("UI.InFlight")
	r.env.UnitOnTaxi = function() return true end
	W.FlightLeft = function() return 180, "Orgrimmar" end
	UI.Drivers = function()
		return {
			{ key = "cheap", name = "Cheap Driver", state = "open", dest = "Orgrimmar", price = 4000 },
		}
	end
	UI.Prominence = function() return 1 end
	UI.SummonWait = function() return 30 end
	eq(mod.Check(), true, "in-flight card shown")
	local card = r.env.WuberInFlight
	ok(card and card.never, "Dont show link exists")
	r:clickOn(card.never)
	eq(W.db.midFlight, false, "midFlight saved as false")
	T.clean(w)
end)
