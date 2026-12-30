-- Version 3, the riding screen: Cancel at every stage, End ride, and what must not come back afterwards. The clicks go where the words are
-- drawn (tests/oldnew/lib.lua). The fights at each stage are tests/attacks. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local P = S.P

local FULL = 500000

local function begin(w)
	local d, r = P.driver(w, nil, { price = S.FARE }), P.rider(w)
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", false)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	return d, r
end
local function cancels(w) return #w:messages("C", P.RIDER) end -- the cancel messages the rider sent

local STAGES = {
	{ "asked", function(w, d, r) P.request(w, r, P.DRIVER, function() w.latency = 4 end) eq(P.state(r), "requesting", "control: no answer yet") end },
	{ "accepted", function(w, d, r) d.W.Drive.opts().autoInvite = false P.request(w, r, P.DRIVER) P.reach(w, r, "accepted") end },
	{ "invited", function(w, d, r) r.W.db.autoAccept = false P.request(w, r, P.DRIVER) P.reach(w, r, "accepted") w:advance(3) ok(r.player.pendingInvite and not r.player.group, "control: the invite is up") end },
	{ "ingroup", function(w, d, r) P.request(w, r, P.DRIVER) P.reach(w, r, "ingroup") end },
	{ "summoning", function(w, d, r) P.request(w, r, P.DRIVER) P.reach(w, r, "ingroup") P.cast(w, d, P.RIDER) P.reach(w, r, "summoning") end },
}
for _, stage in ipairs(STAGES) do
	test("v3 riding cancel: " .. stage[1] .. ": one click, the driver knows it, nothing is owed, a second click asks nobody", function()
		local w = T.newWorld()
		local d, r = begin(w)
		stage[2](w, d, r)
		if not r.W.UI.IsShown() then r.W.UI.Toggle(true) end
		w:advance(1.5)
		eq(S.look(r).cancel, true, stage[1] .. ": Cancel is there: " .. tostring(P.state(r)))
		local id, told = r.W.ride.id, cancels(w)
		local x, y = S.spot(r, P.sees(r, S.words.cancelAsk) and S.words.cancelAsk or S.words.cancel)
		r:clickAt(x, y)
		w:advance(0.2)
		r:clickAt(x, y) -- (the second half of a double-click, on whatever is there now)
		w:advance(3)
		ok(not r.W.RideActive(), stage[1] .. ": the ride is off: " .. tostring(P.state(r)))
		eq(cancels(w), told + 1, stage[1] .. ": one message says so")
		eq(r.player.money, FULL, "no gold moved")
		eq(#r.W.db.rides, 0, "no trip")
		ok(not r.W.ride or r.W.ride.id == id or not r.W.RideActive(), "no new ride")
		-- what was on its way does not bring the ride back
		w.latency = nil
		P.idle(w, 30)
		ok(not r.W.RideActive(), stage[1] .. ": it stays off")
		-- and the driver's list lets the rider go, at the latest when they have left the group
		P.over(w, d, r)
		T.clean(w)
	end)
end

test("v3 riding cancel: the summon box is up: no Cancel beside it, a click where it stood does nothing; Decline in the box ends the ride and nothing is owed", function()
	local w = T.newWorld()
	local d, r = begin(w)
	P.request(w, r, P.DRIVER) P.reach(w, r, "ingroup") P.cast(w, d, P.RIDER) P.reach(w, r, "summoning")
	if not r.W.UI.IsShown() then r.W.UI.Toggle(true) end
	w:advance(1.5)
	local x, y = S.spot(r, S.words.cancel)
	P.portal(w, d.clickers[1], d.clickers[2]) P.reach(w, r, "portal")
	w:advance(1.5)
	eq(S.look(r).cancel, false, "no Cancel now")
	ok(not P.sees(r, S.words.cancel), "nor its words")
	r:clickAt(x, y)
	w:advance(1)
	ok(r.W.RideActive() and r.player.pendingSummon, "the ride and the box are still there")
	r.env.C_SummonInfo.CancelSummon()
	w:advance(3)
	eq(r.player.money, FULL, "no gold moved")
	eq(#r.W.db.rides, 0, "no trip")
	ok(P.state(r) ~= "arrived" and P.state(r) ~= "paying", "no fare is asked for: " .. tostring(P.state(r)))
	T.clean(w)
end)

test("v3 riding cancel: a place was asked for: Cancel takes the whole booking back, the next driver is not asked", function()
	local w = T.newWorld()
	local d = P.driver(w, nil, { price = S.FARE })
	local second = P.driver(w, P.SECOND, { clickerNames = { "Eli Helper", "Fay Helper" }, price = 15000 })
	local r = P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.open(w, second)
	P.knows(w, r, P.DRIVER)
	P.knows(w, r, P.SECOND)
	P.wouldAsk(w, r, P.SPOT, { P.DRIVER, P.SECOND })
	d.W.Drive.opts().autoInvite = false
	P.requestPlace(w, r, P.SPOT, function() w:closeClient(d, false) end) -- (the first never answers)
	w:advance(3)
	P.clickWords(r, S.words.cancelAsk, "WuberCancelButton")
	w:advance(1)
	ok(not r.W.RideActive() and not r.W.Booking.State().active, "the booking is off")
	P.idle(w, 60)
	eq(P.rowState(second, P.RIDER), nil, "the second driver never heard of it")
	T.clean(w)
end)

test("v3 riding cancel: no Cancel once the rider has landed; End ride asks for nothing, says nothing to the driver, and keeps the trip as not paid", function()
	local w = T.newWorld()
	local d, r = S.landed(w)
	local page = S.look(r)
	eq(page.cancel, false, "no Cancel after the landing")
	eq(page.finish, true, "End ride instead")
	local told = cancels(w)
	S.finish(w, r)
	w:advance(2)
	eq(P.state(r), "done")
	eq(r.W.ride.unpaid, true, "not paid, and it says so")
	eq(r.player.money, FULL)
	eq(cancels(w), told, "nothing tells the driver the ride was cancelled")
	eq(#r.W.db.rides, 1)
	eq(r.W.db.rides[1].unpaid, true)
	eq((r.W.Stats()).rides, 0, "a trip that was not paid counts for nothing")
	T.clean(w)
end)

test("v3 riding cancel: End ride while the trade with the gold is open: the trade still pays, or the ride says it is not paid", function()
	local w = T.newWorld()
	local d, r = S.landed(w)
	ok(w:openTrade(d, r), "the trade")
	w:advance(1)
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.5)
	S.finish(w, r)
	w:advance(0.5)
	eq(P.state(r), "done")
	w:tradeCancel(r)
	w:advance(3)
	eq(r.player.money, FULL, "the trade was shut: the gold stays")
	eq(r.W.ride.unpaid, true)
	T.clean(w)
end)

test("v3 riding cancel: paid before the summon, then cancelled: the page said so, and nobody is told there was nothing to pay", function()
	local w, c = S.scene("paid_before")
	eq(S.look(c).cancel, true)
	local x, y = S.spot(c, S.words.cancel)
	c:moveMouse(x, y)
	w:advance(1)
	ok(P.sees(c, "Stop this ride before the summon. You have already paid some or all of the fare."), "the words at Cancel: " .. T.list(c:visibleTexts()))
	ok(not P.sees(c, "Stop this ride before the summon. Nothing to pay."), "never both")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Paid before the summon, then cancelled by the rider: Home, with its line, whatever was paid
---------------------------------------------------------------------------

local OVER, NOTHING = "Ride cancelled", "Nothing to pay. Pick another driver when you're ready."
-- in the driver's group, `copper` of the fare given by trade, no summon yet, the window open
local function early(w, copper)
	local d, r = begin(w)
	S.Rides.tradeWindow(r)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(8)
	if copper > 0 then -- (the driver comes to the rider for the gold and goes back)
		w:move(P.DRIVER, "Orgrimmar")
		w:advance(0.3)
		ok(w:openTrade(d, r), "control: the trade opens")
		w:advance(0.5)
		w:typeTradeMoney(r.player, 0, copper / 100, 0)
		w:tradeAccept(r)
		w:advance(0.2)
		w:tradeAccept(d)
		w:advance(0.3)
		w:move(P.DRIVER, P.SPOT)
		w:advance(2)
	end
	eq(r.player.money, FULL - copper, "control: given")
	eq(P.state(r), "ingroup", "control: no summon yet")
	P.window(w, r)
	return d, r
end
local function away(r, how) eq(P.sees(r, OVER), nil, how .. ": its line is gone") end

test("v3 riding cancel: paid before the summon, then cancelled with a double-click: one message, Home, and no gold moves", function()
	local w = T.newWorld()
	local d, r = early(w, S.FARE)
	local told, id = cancels(w), r.W.ride.id
	local x, y = S.spot(r, S.words.cancel)
	r:clickAt(x, y)
	w:advance(0.2)
	r:clickAt(x, y)
	w:advance(3)
	ok(not r.W.RideActive(), "the ride is off")
	eq(cancels(w), told + 1, "one message says so")
	eq(P.sees(r, NOTHING), nil, "paid: it does not say there was nothing to pay")
	eq(r.player.money, FULL - S.FARE, "no gold moved")
	eq(r.W.UI.state.screen, "home")
	ok(not r.W.ride or r.W.ride.id ~= id, "the ride is forgotten")
	T.clean(w)
end)

test("v3 riding cancel: a paid ride that was cancelled never comes up again: the window shut, another tab, a /reload", function()
	local ways = {
		{ "the window shut", function(w, r) r.W.UI.Toggle(false) end },
		{ "Escape", function(w, r) r.W.UI.state.win:Hide() end },
		{ "another tab", function(w, r) r.W.UI.SelectTab("Drive") w:advance(1) r.W.UI.SelectTab("Ride") end },
		{ "a /reload", function(w, r) return S.reload(w, r) end },
	}
	for _, way in ipairs(ways) do
		local w = T.newWorld()
		local d, r = early(w, S.FARE)
		P.clickWords(r, S.words.cancel, "WuberCancelButton")
		w:advance(1.5)
		ok(not r.W.RideActive(), way[1] .. ": control: the ride is off")
		r = way[2](w, r) or r
		w:advance(2)
		if way[1] ~= "another tab" then
			w:advance(60)
			eq(r.W.UI.IsShown(), false, way[1] .. ": nothing opens by itself")
			P.window(w, r)
		end
		w:advance(5)
		away(r, way[1])
		eq(r.W.UI.state.screen, "home", way[1])
		P.idle(w, 30)
		away(r, way[1] .. ", later")
		eq(#w:messages("V", P.RIDER), 0, way[1] .. ": nobody was asked for anything")
		T.clean(w)
	end
end)

test("v3 riding cancel: not paid, a part or all of the fare: Cancel goes Home as ever, with its line", function()
	for _, copper in ipairs({ 0, S.FARE / 2, S.FARE }) do
		local w = T.newWorld()
		local d, r = early(w, copper)
		P.clickWords(r, S.words.cancel, "WuberCancelButton")
		w:advance(0.6)
		ok(P.sees(r, OVER), copper .. ": it says so")
		eq(r.W.UI.state.screen, "home", copper .. ": Home")
		eq(r.W.ride, nil, copper .. ": the ride is forgotten")
		w:advance(20)
		away(r, copper .. ", later")
		T.clean(w)
	end
end)

test("v3 riding cancel: paid before the summon and cancelled in a fight: Home as well, and nothing of it comes up later", function()
	local w = T.newWorld()
	local d, r = early(w, S.FARE)
	w:enterCombat(r)
	w:advance(1)
	P.clickWords(r, S.words.cancel)
	w:advance(1.5)
	ok(not r.W.RideActive(), "the ride is off")
	eq(r.W.UI.state.screen, "home", "Home")
	r.W.UI.Toggle(false)
	w:advance(2)
	w:leaveCombat(r)
	w:advance(5)
	P.window(w, r)
	away(r, "after the fight")
	eq(#w.violations, 0, "no broken rule: " .. table.concat(w.violations, "; "))
	T.clean(w)
end)
