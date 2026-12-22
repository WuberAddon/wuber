-- Cases taken out of tests/mutation/b15_rider_ui_guards_test.lua when version 3 was split up: they look at the screens of the part "done" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

-- guards Wuber/UI/Rider/Done.lua:319 (negate if: unpaid removed ride shows Removed from the group)
-- guards Wuber/UI/Rider/Done.lua:352 (cmp ==->~=: savedHow own omits about prefix while estimated includes it)
test("mutation b15 done screen formats unpaid removed state and exact vs estimated time saved", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	UI.Toggle(true)
	w:advance(1)
	local doneScr = UI.state.screens.done

	W.ride = {
		id = "d-rem", state = "done", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, unpaid = true, removed = true,
	}
	UI.Show("done")
	doneScr.update()
	ok(has(doneScr.unpaidText:GetText(), "Removed from the group"), "removed unpaid ride says Removed from the group")

	W.ride = {
		id = "d-own", state = "done", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, paid = 50000, saved = 180, savedHow = "own",
	}
	doneScr.update()
	local ownText = doneScr.saved:GetText()
	ok(has(ownText, "You saved ") and not has(ownText, "about "), "savedHow=own omits about prefix")

	W.ride = {
		id = "d-est", state = "done", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, paid = 50000, saved = 180, savedHow = "guess",
	}
	doneScr.update()
	ok(has(doneScr.saved:GetText(), "about "), "estimated savedHow includes about prefix")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Done.lua:388 (cmp ~=->==: nextBest skips declining driver and paused drivers)
-- guards Wuber/UI/Rider/Done.lua:467 (negate if: cancelled Sorry screen omits Nothing to pay when RaincheckAskable)
test("mutation b15 done Sorry screen picks nextBest driver and adjusts cancelled subtitle for raincheck", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	UI.Toggle(true)
	w:advance(1)
	local sorryScr = UI.state.screens.sorry

	local origDrivers = UI.Drivers
	local origRC = W.Raincheck
	W.Raincheck = { Ask = function() return true end }
	UI.Drivers = function()
		return {
			{ key = "mia", short = "Mia", service = "Mia Express", dest = "Stormwind", price = 50000, state = "open" },
			{ key = "paused-d", short = "Paused", service = "Paused Co", dest = "Stormwind", price = 40000, state = "paused" },
			{ key = "bob", short = "Bob", service = "Bob Rides", dest = "Stormwind", price = 60000, state = "open" },
		}
	end

	local nowT = r.env.time()
	W.ride = {
		id = "s-1", state = "cancelled", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, paid = 50000, paidAt = nowT - 30,
	}
	UI.Show("sorry")
	sorryScr.update()
	eq(sorryScr.alt.key, "bob", "nextBest skips declining driver and paused driver")
	ok(not has(sorryScr.sub:GetText(), "Nothing to pay"), "paid cancelled ride omits Nothing to pay")

	W.ride = {
		id = "s-2", state = "cancelled", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, paid = 0,
	}
	sorryScr.update()
	ok(has(sorryScr.sub:GetText(), "Nothing to pay"), "unpaid cancelled ride says Nothing to pay")

	UI.Drivers = origDrivers
	W.Raincheck = origRC
	T.clean(w)
end)
