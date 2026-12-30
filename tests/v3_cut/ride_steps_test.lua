-- The rider's side of a RIDE event (UI.Moments onRide): what the ride's change does stands apart from what is said about it.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("ride steps: a toast that cannot be drawn never stops the pay screen or the way back to the ride", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W, UI = r.W, r.W.UI
	local toast, pay, flash, safe = UI.Toast, UI.OpenForPay, UI.FlashMinimap, W.Safe
	local asked, flashes, failed, order = {}, 0, {}, {}
	W.Safe = function(where, fn, ...)
		local fine, a = pcall(fn, ...)
		if not fine then failed[#failed + 1] = where end
		return fine and a or nil
	end
	UI.OpenForPay = function(why) asked[#asked + 1] = why order[#order + 1] = "pay" return false end
	UI.FlashMinimap = function() flashes = flashes + 1 end

	-- as it always was: the toast first, then the pay screen, once for each step of the ride (paid before the summon: with the fare still due
	-- the landing says nothing, "Trade Anita 50s" follows)
	UI.Toast = function() order[#order + 1] = "toast" end
	W.ride = { id = "steps1", state = "arrived", paid = true, driver = "Anita Lift", dest = "Ironforge", price = 5000 }
	UI.state.peek = "steps1"
	W.Fire("RIDE", W.ride)
	eq(table.concat(order, " "), "toast pay", "arrived: the toast, then the pay screen")
	eq(UI.state.peek, nil, "the ride moved on: back to its own screen")
	W.Fire("RIDE", W.ride)
	eq(table.concat(order, " "), "toast pay", "the same step again says and asks nothing")

	-- the toast fails: paying does not wait for it
	UI.Toast = function() error("no toast today") end
	flashes = 0
	W.ride = { id = "steps2", state = "arrived", paid = true, driver = "Anita Lift", dest = "Ironforge", price = 5000 }
	UI.state.peek = "steps2"
	W.Fire("RIDE", W.ride)
	eq(#asked, 2, "the pay screen is asked for all the same")
	eq(asked[2], "arrived")
	eq(UI.state.peek, nil, "and the ride's own screen is back")
	eq(flashes, 1, "and the minimap button is told")
	ok(failed[1] == "ride toast" and #failed == 1, "the failure is reported once, as the toast's")

	-- only an arrival asks for the pay screen
	UI.Toast = function() end
	W.ride = { id = "steps3", state = "declined", driver = "Anita Lift", dest = "Ironforge", price = 5000 }
	W.Fire("RIDE", W.ride)
	eq(#asked, 2, "declined: no pay screen")

	UI.Toast, UI.OpenForPay, UI.FlashMinimap, W.Safe = toast, pay, flash, safe
	T.clean(w)
end)
