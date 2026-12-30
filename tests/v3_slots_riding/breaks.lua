-- The proof that the riding screen's tests can go red: each entry takes one protection out of a copy of the addon's source in memory
-- (A.with, tests/lib/attacks.lua; nothing on disk changes) and names the tests that must notice it, with words of the failure:
--   WUBER_PROVE=1 lua5.1 tests/run.lua --files=v3_slots_riding/proof_test
-- { name, file = the test file, tests = { the start of a test's name, ... }, says = plain text of the failure, edits = { { file, find, put, times } } }
local RIDES, PAY, PAGE, SECURE = "Net/Rides.lua", "UI/Rider/Pay.lua", "UI/Rider/Ride.lua", "UI/Secure.lua"
local function swap(file, find, put, times) return { file = file, find = find, put = put, times = times } end

return {
	-- who gets the gold
	{ name = "everybody may be paid", file = "pay", tests = { "v3 riding pay: the fare to a stranger" }, says = "the page warns",
		edits = { swap(RIDES, "	for _, f in ipairs({ \"driverKey\", \"driver\", \"payee\"", "	do return true end\n	for _, f in ipairs({ \"driverKey\", \"driver\", \"payee\"") } },
	{ name = "somebody the driver never named may be paid", file = "pay", tests = { "v3 riding pay: gold given before the summon to somebody the driver never named" }, says = "not counted",
		edits = { swap(RIDES, "	for _, f in ipairs({ \"driverKey\", \"driver\", \"payee\"", "	do return true end\n	for _, f in ipairs({ \"driverKey\", \"driver\", \"payee\"") } },
	{ name = "what to type stands under a stranger's trade", file = "pay", tests = { "v3 riding pay: the fare to a stranger" }, says = "no strip under a stranger's trade",
		edits = { swap(PAY, "	if okPartner == false and (rideActive(view) or owed) then", "	if false then") } },
	{ name = "the page says nothing about a stranger's trade", file = "pay", tests = { "v3 riding pay: the fare to a stranger" }, says = "the page warns",
		edits = { swap(PAGE, "	local stranger = trade and okPartner == false", "	local stranger = false") } },
	{ name = "the crew that the driver named may not be paid", file = "pay", tests = { "v3 riding pay: the fare paid to the crew" }, says = "the driver named them",
		edits = { swap(RIDES, "	for _, k in ipairs(type(r.crew) == \"table\" and r.crew or {}) do\n		if k == key then return true end\n	end\n	return false\nend\n\n-- Whether the trade open now", "	return false\nend\n\n-- Whether the trade open now") } },

	-- how much, and once
	{ name = "gold that leaves the purse without a trade is a fare", file = "pay", tests = { "v3 riding pay: a trade that is shut" }, says = "counted",
		edits = { swap(RIDES, "	if not (tradeCompleted(r) or (r.moneyUntil and now() <= r.moneyUntil)) then\n", "	if false then\n") } },
	{ name = "the purse is counted twice", file = "pay", tests = { "v3 riding pay: gold that goes a moment after a part" }, says = "a repair is no fare",
		edits = { swap(RIDES, "	r.moneyBefore, r.moneyUntil, r.tradeClosedAt, r.tradeComplete, r.tradeCompleteAt = nil, nil, nil, nil, nil\n	r.nextTrade = nil\n	if nextOurs", "	r.nextTrade = nil\n	if nextOurs") } },
	{ name = "a part that was paid is asked for again", file = "pay", tests = { "v3 riding pay: 60s of 1g" }, says = "after the first part",
		edits = { swap(PAY, "	if paid > 0 and paid < price then left = price - paid end\n", "") } },
	{ name = "the page asks for gold that has gone to the crew already", file = "pay", tests = { "v3 riding pay: a part of the fare paid to the crew" }, says = "40s are paid",
		edits = { swap(PAGE, "		local paid = N(raw.paidSoFar) or 0\n		if paid < rv.price then", "		local paid = 0\n		if paid < rv.price then") } },
	{ name = "a ride for nothing is still to be paid", file = "data", tests = { "v3 riding data: riding, paid_before" }, says = "no_charge: row",
		edits = { swap(PAGE, "		if paid < rv.price then", "		if paid < rv.price or rv.price == 0 then") } },
	{ name = "the tip is counted on what is left", file = "pay", tests = { "v3 riding pay: a tip chosen after a part" }, says = "40s are left and 20s tip",
		edits = { swap(PAY, "return left + UI.TipFor(price)", "return left + UI.TipFor(left)") } },
	{ name = "BALLER MODE's five gold are not asked for", file = "pay", tests = { "v3 riding pay: BALLER MODE on the page" }, says = "BALLER MODE on",
		edits = { swap(PAY, " + (baller and W.BallerTipFor(raw or rv) or 0)\n", "\n") } },
	{ name = "BALLER MODE is kept for the next ride", file = "pay", tests = { "v3 riding pay: the chosen tip is kept" }, says = "a new ride starts without BALLER MODE",
		edits = { swap(RIDES, "	r.baller = want\n", "	r.baller, W.db.ballerKept = want, want\n"),
			swap(RIDES, "local function fireRide(r)\n", "local function fireRide(r)\n	if W.db and W.db.ballerKept and r.state == \"requesting\" then r.baller = true end\n") } },
	{ name = "far too much gold is typed and nothing says so", file = "pay", tests = { "v3 riding pay: far too much typed" }, says = "30000 copper",
		edits = { swap(PAY, "typed < due * UI.OVERPAY_TIMES", "typed < due * 1000") } },
	{ name = "Wuber types the gold", file = "pay", tests = { "v3 riding pay: Wuber never puts gold" }, says = "SetTradeMoney", -- (the game has no such call for an addon, nor has the test's)
		edits = { swap(PAY, "	looked = true\n	drawStrip(TradeFrame)\n", "	looked = true\n	drawStrip(TradeFrame)\n	Set" .. "TradeMoney(10000)\n") } },

	-- nothing to pay
	{ name = "a guild ride that is ended is unpaid like any other", file = "journey", tests = { "v3 riding journey: End ride on a guild ride" }, says = "never unpaid",
		edits = { swap(RIDES, "		r.unpaid = not r.guildRide or nil", "		r.unpaid = true") } },
	{ name = "a gift leaves the fare standing", file = "journey", tests = { "v3 riding journey: a gift before the summon" }, says = "nothing is asked for",
		edits = { swap(RIDES, "	r.gifted, r.price, r.unpaid, r.moneyBefore, r.fareToCome = true, 0, nil, nil, nil\n", "	r.gifted, r.unpaid, r.moneyBefore, r.fareToCome = true, nil, nil, nil\n") } },
	{ name = "a gift leaves the trade with the gold open", file = "journey", tests = { "v3 riding journey: a gift comes while the trade with the gold is open:" }, says = "the trade is shut",
		edits = { swap(RIDES, "if W.InCombat() or not W.Try(\"trade-close\", CloseTrade) then", "if true then") } },

	-- Cancel and End ride
	{ name = "Cancel tells the driver nothing", file = "cancel", tests = { "v3 riding cancel: asked", "v3 riding cancel: accepted", "v3 riding cancel: invited", "v3 riding cancel: ingroup",
		"v3 riding cancel: summoning" }, says = "one message says so",
		edits = { swap(RIDES, "	W.SendTo(r.addr, \"C\", r.id)\n	return finish(r, \"cancelled\")", "	return finish(r, \"cancelled\")") } },
	{ name = "Cancel leaves the booking running", file = "cancel", tests = { "v3 riding cancel: a place was asked for" }, says = "the booking is off",
		edits = { swap(RIDES, "	if booking.active then bookingStop(\"cancelled\") end\n	booking.movedOn = {}\n	local r = W.ride\n	if not W.RideActive()",
			"	booking.movedOn = {}\n	local r = W.ride\n	if not W.RideActive()"), swap(RIDES, "		if booking.active then bookingStop(\"cancelled\") end\n", ""),
			swap(RIDES, "	elseif booking.active then bookingStop(\"cancelled\") end\n", "	end\n") } }, -- (it is stopped in three places)
	{ name = "Cancel says there is nothing to pay when gold has gone already", file = "cancel", tests = { "v3 riding cancel: paid before the summon, then cancelled: the page said so" }, says = "the words at Cancel",
		edits = { swap(PAGE, "c.tip = W.L[\"Cancel ride\"], gone and W.L", "c.tip = W.L[\"Cancel ride\"], false and W.L") } },
	{ name = "End ride leaves the trip as paid", file = "cancel", tests = { "v3 riding cancel: no Cancel once", "v3 riding cancel: End ride while" }, says = "expected true",
		edits = { swap(RIDES, "		r.unpaid = not r.guildRide or nil", "		r.unpaid = nil") } },
	-- (the second half of a double-click: the six slots' own places are taken out one by one in tests/v3_slots/breaks.lua)

	-- a fight
	{ name = "Accept summon in a fight says nothing", file = "journey", tests = { "v3 riding journey: a fight at the summon" }, says = "the player is told",
		edits = { swap(PAGE, "		if not still(arg, function(rv) return rv.portalUp end) then return false, \"changed\" end\n		if inCombat() then\n			UI.Toast(W.L[\"Leave combat first\"], \"warn\")\n",
			"		if not still(arg, function(rv) return rv.portalUp end) then return false, \"changed\" end\n		if inCombat() then\n") } },
	{ name = "the window comes up in a fight", file = "journey", tests = { "v3 riding journey: landed in a fight with Wuber shut" }, says = "no window comes up in a fight",
		edits = { swap(PAY, "	if inCombat() then\n		-- an arrival", "	if false then\n		-- an arrival"), swap(PAY, "	if not go then\n", "	if false then\n") } },
	{ name = "the invisible Cancel left behind by a fight eats every click", file = "stray", tests = { "v3 riding stray click: the summon comes in a fight (the invisible button stuck)" }, says = "one click",
		edits = { swap(SECURE, "	local button, rec, name, x, y = drawnUnder(b)\n	if not button then\n		if b.slot == \"request\"", "	local button, rec, name, x, y\n	if not button then\n		if b.slot == \"request\"") } },
	{ name = "Pay stands under the invisible Cancel left behind by a fight", file = "stray", tests = { "v3 riding stray click: landed in a fight" }, says = "one click on \"Pay Mia 50s\"",
		edits = { swap(PAGE, "		local lifted, low = pay ~= nil and s.lifted == d.id,", "		local lifted, low = false,") } },

	-- a /reload
	{ name = "what was paid is forgotten by a /reload", file = "journey", tests = { "v3 riding journey: a /reload after a part of the fare" }, says = "after the /reload",
		edits = { swap(RIDES, "\"flightExact\", \"paidSoFar\",", "\"flightExact\",") } },
	{ name = "BALLER MODE is forgotten by a /reload", file = "journey", tests = { "v3 riding journey: a /reload with BALLER MODE on" }, says = "after the /reload",
		edits = { swap(RIDES, "\"tradeCompleteAt\", \"baller\",", "\"tradeCompleteAt\",") } },
	{ name = "the tip is forgotten by a /reload", file = "journey", tests = { "v3 riding journey: a /reload with a tip chosen" }, says = "after the /reload",
		edits = { swap(PAY, "function UI.SetTipPct(pct)\n", "W.OnLogin(function() W.db.tipPct = 0 end)\nfunction UI.SetTipPct(pct)\n") } },

	-- the half second in which nobody has read what just appeared
	{ name = "a button that has just come up takes a click at once", file = "stray", tests = { "v3 riding stray click: Wuber opens by itself", "v3 riding stray click: the summon is there",
		"v3 riding stray click: a double-click on Custom", "v3 riding stray click: Share, which posts" }, says = "stray_test.lua",
		edits = { swap(PAGE, "local UNREAD = 0.5\n", "local UNREAD = 0\n") } },
	{ name = "the half second starts again at every redraw", file = "stray", tests = { "v3 riding stray click: the summon is there" }, says = "after it one click is enough",
		edits = { swap(PAGE, "		if does ~= s.does then s.mainAt, s.warned", "		if does then s.mainAt, s.warned") } },
	{ name = "what a stranger's trade took off the page takes a click as soon as it is back", file = "stray", tests = { "v3 riding stray click: a stranger's trade shuts and \"BALLER MODE\"",
		"v3 riding stray click: a stranger's trade shuts and \"20%\"", "v3 riding stray click: a stranger's trade shuts: Share waits" }, says = "stray_test.lua",
		edits = { swap(PAGE, "		if paying and s.strange and not stranger then comeUp(\"keysAt\") end", "") } },
	{ name = "a warning about the wrong place comes under the finger", file = "stray", tests = { "v3 riding stray click: the warning about the wrong place", "v3 riding stray click: the next summon" },
		says = "expected , got summon", edits = { swap(PAGE, "and not s.warned then s.mainAt", "and false then s.mainAt") } },
	{ name = "a warning that comes and goes holds the summon every time", file = "stray", tests = { "v3 riding stray click: the warning about the wrong place" }, says = "whatever comes and goes",
		edits = { swap(PAGE, "and not s.warned then s.mainAt, s.warned = now() + UNREAD, true end", "then if not s.warned then s.mainAt, s.warned = now() + UNREAD, true end else s.warned = nil end") } },

	-- the late fare
	{ name = "a fare after End ride is not counted", file = "pay", tests = { "v3 riding pay: End ride pressed too soon", "v3 riding pay: half the fare, End ride" }, says = "it is not unpaid",
		edits = { swap(RIDES, "	if W.RideActive() or tipOpen(r) or lateFare(r) then return r end\n", "	if W.RideActive() or tipOpen(r) then return r end\n") } },
	{ name = "a late fare may come for ever", file = "pay", tests = { "v3 riding pay: no late fare" }, says = "ten minutes are over",
		edits = { swap(RIDES, "local LATE_FARE = 600\n", "local LATE_FARE = 1e9\n") } },
	{ name = "a late fare may go to anybody", file = "pay", tests = { "v3 riding pay: no late fare" }, says = "a stranger got it",
		edits = { swap(RIDES, "	if W.Key(who) then t.ours = W.RideTrader(r, who) end\n", "	t.ours = ENDED[r.state] or W.RideTrader(r, who)\n") } },
	{ name = "the trip of a late fare does not count", file = "pay", tests = { "v3 riding pay: End ride pressed too soon", "v3 riding pay: a late fare after Done" }, says = "expected nil, got true",
		edits = { swap(RIDES, "			W.CountLateTrip(tripOf(r))\n", "") } },
	{ name = "a late fare is lost by Done", file = "pay", tests = { "v3 riding pay: a late fare after Done" }, says = "Done: the trip is not unpaid",
		edits = { swap(RIDES, "r.ballerTipUntil or lateFare(r) then tipRide = r end", "r.ballerTipUntil then tipRide = r end") } },
	{ name = "a part of a late fare announces a ride that was put away", file = "pay", tests = { "v3 riding pay: a part of a late fare after Done" }, says = "who heard of the old ride",
		edits = { swap(RIDES, "	elseif r == W.ride then\n		fireRide(r) -- part paid", "	else\n		fireRide(r) -- part paid") } },
	{ name = "a late fare is lost by a /reload", file = "pay", tests = { "v3 riding pay: a late fare after Done" }, says = "/reload: the trip is not unpaid",
		edits = { swap(RIDES, "	local late = not keep and lateFare(s)\n", "	local late = false\n") } },
	{ name = "the next ride's fare goes to the last ride", file = "pay", tests = { "v3 riding pay: a late fare is never taken" }, says = "expected done",
		edits = { swap(RIDES, "	if W.RideActive() or tipOpen(r) or lateFare(r) then return r end\n", "	if lateFare(tipRide) then return tipRide end\n	if W.RideActive() or tipOpen(r) or lateFare(r) then return r end\n") } },
	{ name = "a rider thrown out of the group pays a late fare", file = "pay", tests = { "v3 riding pay: thrown out of the group" }, says = "expected true",
		edits = { swap(RIDES, "not r.unpaid or r.removed or r.crewRide", "not r.unpaid or r.crewRide") } },

	-- the page
	{ name = "the page is laid out at every tick of the clock", file = "page", tests = { "v3 riding page: with a place in the line the clock runs" }, says = "laid out",
		edits = { swap(PAGE, "math.abs(row:Fit(row:GetWidth()) - high) > 0.5 then", "row:Fit(row:GetWidth()) then") } },
	{ name = "a taller line in the queue lies over the page", file = "page", tests = { "v3 riding page: with a place in the line the clock runs" }, says = "a taller line",
		edits = { swap(PAGE, "math.abs(row:Fit(row:GetWidth()) - high) > 0.5 then", "row:Fit(row:GetWidth()) < 0 then") } },
	{ name = "the portal's light is as strong beside words", file = "page", tests = { "v3 riding light: the glass is lit round the portal and every word beside it reads: pay_max" }, says = "of the portal's light behind it",
		edits = { swap(PAGE, "			(LIGHT.edge - LIGHT.words) / (LIGHT.edge - near), from, to)", "			1, from, to)") } },
	{ name = "the light of a scrolled portal lies behind the header", file = "page", tests = { "v3 riding page: a scrolled portal" }, says = "lies where the dark layer is gone",
		edits = { swap(PAGE, "local from, to = math.max(top, zero - (N(body:GetTop()) or 0)), math.min(top + high, zero - (N(body:GetBottom()) or 0))", "local from, to = top, top + high") } },
	{ name = "a portal that comes back into view stands still", file = "page", tests = { "v3 riding page: a scrolled portal" }, says = "back in view it moves again",
		edits = { swap(PAGE, "		s.portal:Play()\n", "") } },
}
