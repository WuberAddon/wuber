-- "Why was I refused?" (2.7.0): a player in the driver's group who is not clicking is a customer; a real clicker, a crew
-- member or a held rider is told why, not that they are blocked; a finished ride never leaves a 30-minute hold behind.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER = T.ANITA, "Whoopsy Daisy"
local KEY = "whoopsy daisy"

local function setup(riderVer)
	local w = T.newWorld({ incomingSummon = true })
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet" })
	w:addBot("Hayley Clicks", { spot = "Orgrimmar" })
	w:addBot("Farra Clicks", { spot = "Orgrimmar" })
	T.settle(w)
	if riderVer then r.W.VERSION, d.W.VERSION = riderVer, riderVer end
	T.goOnline(d)
	return w, d, r, d.W.Drive
end

local function book(w, d, r)
	ok(r.W.RequestRide("anita lift"), "ride requested")
	w:advance(1)
	T.take(d)
	w:advance(3)
end

local function served(d, r, why)
	local c = d.W.Drive.Find(RIDER)
	ok(c and c.state ~= "lead" and c.state ~= "done", why .. ": on the riders list (" .. tostring(c and c.state) .. ")")
	ok(r.W.ride and r.W.ride.state ~= "declined", why .. ": not declined (" .. tostring(r.W.ride and r.W.ride.reason) .. ")")
end

local function says(r, text)
	r.W.UI.Toggle(true)
	r.world:advance(2)
	-- (a long line stands on two, broken after a sentence or a comma)
	for _, t in ipairs(r:visibleTexts()) do if t:gsub("\n", " "):find(text, 1, true) then return true end end
	return false
end

local HELPING, LEAVE = "You're helping Anita right now", "Leave their group first, then ask for a ride."
local HOLD, BLOCKED = "Try again a little later.", "They can't take your request."

local function markedHelper(w, d, DR)
	w:group({ ANITA, "Hayley Clicks", RIDER })
	w:advance(3)
	local c = DR.Find(RIDER)
	ok(c, "the group member has a row")
	DR.NotRider(c)
	w:advance(1)
end

test("why no: a helper in the group is told they are helping, not blocked (2.6.5-style answer)", function()
	local w, d, r, DR = setup()
	markedHelper(w, d, DR)
	book(w, d, r)
	eq(r.W.ride.reason, "helper", "the rider reads an older driver's 'blocked' in their own group as helping")
	ok(says(r, HELPING), "the helping title (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	ok(says(r, LEAVE), "what to do")
	eq(says(r, BLOCKED), false, "not told they are blocked")
	T.clean(w)
end)

test("why no: a helper gets the reason 'helper' from a 2.7.0 driver", function()
	local w, d, r, DR = setup("2.7.0")
	markedHelper(w, d, DR)
	book(w, d, r)
	eq(r.W.ride.reason, "helper")
	ok(says(r, HELPING) and says(r, LEAVE), "the helping lines (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	T.clean(w)
end)

test("why no: a crew member is not refused (2.7.0 crew ride), by a new or an older rider app", function()
	for _, ver in ipairs({ "2.7.0", false }) do
		local w, d, r, DR = setup(ver or nil)
		ok(DR.AddPlainHelper(RIDER), "added to the crew")
		book(w, d, r)
		served(d, r, "crew")
		eq(r.W.ride.price, 0, "nothing to pay")
		T.clean(w)
	end
end)

test("why no: a serve hold says try again later", function()
	local w, d, r, DR = setup("2.7.0")
	DR.SetServeHold(RIDER, true)
	book(w, d, r)
	eq(r.W.ride.reason, "hold")
	ok(says(r, HOLD), "try again later (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	eq(says(r, BLOCKED), false, "not told they are blocked")
	T.clean(w)
end)

test("why no: a real blocklist entry still says they can't take your request", function()
	local w, d, r, DR = setup("2.7.0")
	w:group({ ANITA, "Hayley Clicks", RIDER })
	w:advance(3)
	DR.Blacklist(RIDER, "blocked by hand")
	book(w, d, r)
	eq(r.W.ride.reason, "blocked")
	ok(says(r, BLOCKED), "the blocked line (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	T.clean(w)
end)

test("why no: an answer this version does not know gets the plain words", function()
	local w, d, r = setup()
	w:group({ ANITA, "Hayley Clicks" })
	ok(r.W.RequestRide("anita lift"), "ride requested")
	w:inject(ANITA, "N~1~" .. r.W.ride.id .. "~somethingnew", "WHISPER", r)
	w:advance(1)
	eq(r.W.ride.state, "declined")
	ok(says(r, "They can't take your ride right now."), "the plain line (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	T.clean(w)
end)

-- (a) the clicker mark
test("why no (a): the 'Not a rider' mark goes when they leave the group", function()
	local w, d, r, DR = setup()
	markedHelper(w, d, DR)
	w:leave(RIDER)
	w:advance(3)
	eq(DR.helpers[KEY], nil, "the mark is gone")
	book(w, d, r)
	served(d, r, "after leaving")
	T.clean(w)
end)

-- (b) left early
local function paidRide(w, d, r, DR)
	r.W.db.autoLeave = false -- they stay in the group after paying
	w:group({ ANITA, "Hayley Clicks" })
	book(w, d, r)
	w:advance(5)
	w:summon(d, RIDER)
	w:advance(3)
	local c = DR.Find(RIDER)
	DR.Apply("PAID", d.W.myKey, c.name, DR.Due(c), "m")
	w:advance(5)
	eq(r.W.ride.state, "done", "the ride is finished")
	ok(r.W.InGroup(), "still in the group")
end

test("why no (b): a finished rider who books again in the group, leaves and asks once more gets a ride", function()
	local w, d, r, DR = setup()
	paidRide(w, d, r, DR)
	w:advance(20)
	book(w, d, r)
	served(d, r, "resummon in the group")
	w:leave(RIDER)
	w:advance(5)
	eq(DR.leftEarly[KEY], nil, "no 30-minute hold after a finished ride")
	if r.W.RideActive() then r.W.EndRide("rider") end
	w:advance(20)
	book(w, d, r)
	served(d, r, "asking again after leaving")
	T.clean(w)
end)

test("why no (b): a rider whose summon they accepted leaves and asks again: no hold", function()
	local w, d, r, DR = setup()
	w:addBot("Bea Lane", { spot = "Ratchet", acceptsSummon = false })
	w:botWhisper("Bea Lane", d, "summon pls")
	w:advance(4)
	local c = DR.Find("Bea Lane")
	eq(c and c.state, "joined")
	-- summoned and accepted, but this window never saw them land (the row falls back to "joined")
	c.tries, c.summonAccepted = 1, true
	w:leave("Bea Lane")
	w:advance(2)
	eq(DR.leftEarly["bea lane"], nil, "no hold")
	T.clean(w)
end)

test("why no (b): a group member who never asked is not held after leaving", function()
	local w, d, r, DR = setup()
	w:group({ ANITA, RIDER })
	w:advance(3)
	eq(DR.Find(RIDER) and DR.Find(RIDER).state, "joined", "invited by hand: a rider row")
	w:leave(RIDER)
	w:advance(5)
	book(w, d, r)
	served(d, r, "their first request")
	T.clean(w)
end)

-- in the group, not clicking: a customer
test("why no: a paid rider still in the group who whispers for another summon is served; thanks are not a request", function()
	local w, d, r, DR = setup()
	paidRide(w, d, r, DR)
	w:advance(20)
	w:botWhisper(RIDER, d, "thanks for the summon!")
	w:advance(3)
	eq(DR.Find(RIDER) and DR.Find(RIDER).state, "paid", "thanks: still the finished ride")
	w:botWhisper(RIDER, d, "summon pls")
	w:advance(3)
	local c = DR.Find(RIDER)
	ok(c and (c.state == "queued" or c.state == "joined"), "a new ride (" .. tostring(c and c.state) .. ")")
	eq(c.paid, 0, "nothing paid on the new ride yet")
	T.clean(w)
end)

test("why no: a gifted ride is finished: the same rider books again", function()
	local w, d, r, DR = setup()
	w:group({ ANITA, "Hayley Clicks" })
	book(w, d, r)
	w:advance(5)
	r.W.db.autoLeave = false
	local c = DR.Find(RIDER)
	c.gifted = true
	w:summon(d, RIDER)
	w:advance(3)
	DR.SetState(c, "arrived")
	w:advance(5)
	eq(c.state, "arrived", "the gifted rider landed, nothing to pay")
	if r.W.RideActive() then r.W.EndRide("rider") end
	ok(r.W.InGroup(), "still in the group")
	w:advance(20)
	book(w, d, r)
	served(d, r, "after a gifted ride")
	T.clean(w)
end)

test("why no: the Request button's tooltip warns a helper before asking", function()
	local w, d, r = setup()
	w:group({ ANITA, "Hayley Clicks", RIDER })
	w:advance(3)
	local tip = r.W.UI.HelpingTip
	ok(type(tip) == "function", "UI.HelpingTip")
	ok((tip("anita lift") or ""):find(HELPING, 1, true), "warned in the driver's group")
	w:leave(RIDER)
	w:advance(2)
	eq(tip("anita lift"), nil, "nothing to warn about outside it")
	T.clean(w)
end)
