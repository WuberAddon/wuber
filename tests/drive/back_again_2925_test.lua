-- A rider who paid, left and comes back while the driver's thank-you is still open (120 s): a new ride, never a finished rider whom
-- the button removes, and their whisper is heard. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER, KEY = T.ANITA, "Dana Miller", "dana miller"
local ONE, TWO, FAR = "Hayley Clicks", "Farra Clicks", "Perry Faraway"

-- a rider without Wuber who was summoned, paid 2g and is still in the group
local function paid(kick)
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	w:addBot(RIDER, { spot = "Ratchet", class = "ROGUE" })
	w:addBot(ONE, { spot = "Orgrimmar" }) w:addBot(TWO, { spot = "Orgrimmar" }) w:addBot(FAR, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d, { price = 20000 })
	local DR = d.W.Drive
	DR.SetOpt("kickNow", kick == true)
	w:group({ ANITA, ONE, TWO, FAR })
	w:advance(2)
	w:chatFrom(RIDER, "summon to orgrimmar pls", "WHISPER")
	w:advance(8)
	if not w:player(RIDER).group then w:join(w:player(ANITA), w:player(RIDER)) w:advance(1) end
	d:setTarget(w:player(RIDER))
	w:cast(d, w.ritualName)
	w:advance(2) w:clickPortal(ONE) w:clickPortal(TWO) w:advance(4)
	if w:player(RIDER).pendingSummon then w:answerSummon(RIDER, true) end
	w:advance(5)
	DR.Do("PAID", RIDER, 20000)
	w:advance(2)
	eq(DR.customers[KEY] and DR.customers[KEY].state, "paid", "control: paid")
	return w, d, DR
end
local function away(w, secs) w:leave(RIDER) w:advance(1) w:move(RIDER, "Ratchet") w:advance(secs or 20) end
local function back(w) w:join(w:player(ANITA), w:player(RIDER)) w:advance(2) end
local function removes(DR) return tostring(DR.Plan().macrotext or ""):find("/uninvite Dana", 1, true) ~= nil end

test("back again: invited by hand after a paid ride is a new ride at the full fare, and nobody is removed", function()
	for _, kick in ipairs({ true, false }) do
		local w, _, DR = paid(kick)
		eq(removes(DR), kick, "control: a finished rider is offered for removal with that switch on")
		away(w)
		back(w)
		local c = DR.customers[KEY]
		eq(c and c.state, "joined") eq(DR.Due(c), 20000, "the fare is due again")
		eq(removes(DR), false, "not removed")
		ok(DR.Plan().title:find("Summon", 1, true), DR.Plan().title)
	end
end)

test("back again: a new request by whisper is heard, a thank-you is not one", function()
	local w, _, DR = paid()
	away(w)
	local n = #w.invites
	for _, said in ipairs({ "ty for the summon!", "thanks", "that was a quick summon, cheers" }) do
		w:chatFrom(RIDER, said, "WHISPER") w:advance(2)
		eq(DR.customers[KEY] and DR.customers[KEY].state, "paid", said) eq(#w.invites, n, said)
	end
	w:chatFrom(RIDER, "summon to orgrimmar pls", "WHISPER") w:advance(2)
	eq(#w.invites, n + 1, "invited") ok(DR.customers[KEY].state == "invited" or DR.customers[KEY].state == "joined", "a new ride: " .. DR.customers[KEY].state) -- the fake player accepts at once
end)

test("back again: one word alone brings the row back for the driver's click", function()
	local w, _, DR = paid()
	away(w)
	w:chatFrom(RIDER, "summon", "WHISPER") w:advance(2)
	local c = DR.customers[KEY]
	ok(c and c.state ~= "paid", "in sight again: " .. tostring(c and c.state))
end)

test("back again: a moment out of the group, or a closed driver, asks nobody for a second fare", function()
	local w, _, DR = paid()
	w:leave(RIDER) w:advance(1) back(w)
	eq(DR.customers[KEY].state, "paid", "one second out")
	local w2, _, DR2 = paid()
	away(w2)
	DR2.SetOpen(false)
	back(w2)
	local c = DR2.customers[KEY]
	ok(not c or c.state == "paid" or c.state == "done", "closed: " .. tostring(c and c.state))
end)

test("back again: a paid rider who never left owes nothing when the driver left and is back", function()
	local w, _, DR = paid()
	w:leave(ANITA) w:advance(10)
	w:group({ ANITA, ONE, TWO, FAR, RIDER }) w:advance(3)
	eq(DR.customers[KEY] and DR.customers[KEY].state, "paid") eq(DR.Due(DR.customers[KEY]), 0, "owes nothing")
end)

test("back again: a paid rider whose name could not be read for a while owes nothing", function()
	local w, d, DR = paid()
	local real, hide = d.env.UnitName, nil
	for i = 1, 4 do if tostring(real("party" .. i)):find("Dana", 1, true) then hide = "party" .. i end end
	ok(hide, "control: in the group")
	d.env.UnitName = function(u) if u == hide then return "Unknown", nil end return real(u) end
	d:fire("GROUP_ROSTER_UPDATE") w:advance(25)
	ok(DR.customers[KEY] and DR.customers[KEY].gone, "control: not seen")
	d.env.UnitName = real
	d:fire("GROUP_ROSTER_UPDATE") w:advance(8)
	eq(DR.customers[KEY] and DR.customers[KEY].state, "paid") eq(DR.Due(DR.customers[KEY]), 0, "owes nothing")
end)

-- (3.0.0) a ride without a fare: whoever had it and comes back owes nothing until they ask anew
test("back again: a rider whose ride was a gift, a guild ride or a crew ride owes nothing when they are back", function()
	for _, kind in ipairs({ "gifted", "guildHouse", "guildGift", "crewRide" }) do
		local w, _, DR = paid()
		local c = DR.customers[KEY]
		c.gifted, c[kind] = true, true -- (a present of gold for such a ride makes the row "paid")
		away(w)
		ok(DR.customers[KEY] and DR.customers[KEY].gone, "control: gone, the row stays for the thanks")
		back(w)
		eq(DR.customers[KEY] and DR.customers[KEY].state, "paid", kind)
		eq(DR.Due(DR.customers[KEY]), 0, kind .. ": owes nothing")
		w:chatFrom(RIDER, "summon to orgrimmar pls", "WHISPER") w:advance(2)
		eq(DR.Due(DR.customers[KEY]), 20000, kind .. ": asked anew, a ride like any other")
	end
end)

test("back again: a gift not used yet stays a gift when the rider was out of the group for a moment; a used one is over", function()
	for _, kind in ipairs({ "waiting", "guild", "landed" }) do
		local w = T.newWorld()
		local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
		w:addBot(RIDER, { spot = "Ratchet", class = "ROGUE" })
		w:addBot(ONE, { spot = "Orgrimmar" }) w:addBot(TWO, { spot = "Orgrimmar" }) w:addBot(FAR, { spot = "Ratchet" })
		T.settle(w)
		T.goOnline(d, { price = 20000 })
		local DR = d.W.Drive
		w:group({ ANITA, ONE, TWO, FAR })
		w:advance(2)
		w:chatFrom(RIDER, "summon to orgrimmar pls", "WHISPER")
		w:advance(8)
		if not w:player(RIDER).group then w:join(w:player(ANITA), w:player(RIDER)) w:advance(1) end
		local c = DR.customers[KEY]
		c.guildGift = kind == "guild" or nil
		ok(DR.GiftRide(c), "control: given away")
		w:advance(1)
		if kind == "landed" then
			d:setTarget(w:player(RIDER))
			w:cast(d, w.ritualName)
			w:advance(2) w:clickPortal(ONE) w:clickPortal(TWO) w:advance(4)
			w:answerSummon(RIDER, true)
			w:advance(5)
			eq(DR.customers[KEY].state, "arrived", "control: landed")
		end
		away(w, 10)
		eq(DR.customers[KEY], nil, "control: off the list")
		back(w)
		c = DR.customers[KEY]
		eq(c and c.state, "joined", kind)
		eq(DR.Due(c), kind == "landed" and 20000 or 0, kind .. ": what is due")
		eq(c.guildGift, kind == "guild" or nil, kind .. ": what it is called")
	end
end)
