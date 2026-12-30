-- "Every driver says busy" (a player's report, 16 Dec 2026): a Wuber ride that ended because the driver's group invite
-- could not reach the rider (the rider was in another group, declined the invite or never answered it) told the rider
-- "They're busy with another ride". The rider is told what really happened and what to do. A driver whose group a stranger
-- leads (nobody can invite) says "try again a little later", not busy. An older rider app still hears "busy".
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER = T.ANITA, "Whoopsy Daisy"

local BUSY = "They're busy with another ride."
local IN_GROUP = "You're in a group. Leave it so Anita can invite you."
local INVITE = "Their group invite wasn't accepted. Ask again, then accept the invite."
local HOLD = "Try again a little later."

local function setup()
	local w = T.newWorld({ incomingSummon = true })
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet" })
	w:addBot("Hayley Clicks", { spot = "Orgrimmar" })
	w:addBot("Farra Clicks", { spot = "Orgrimmar" })
	w:addBot("Pal Friend", { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	-- what the driver answers (N reasons), as sent
	local sent = {}
	local decline = d.W.DeclineRequest
	-- stub: the real W.DeclineRequest, called through, only noting the reason (the fake game has no record of N reasons)
	d.W.DeclineRequest = function(id, reason, buyer)
		sent[#sent + 1] = reason
		return decline(id, reason, buyer)
	end
	return w, d, r, d.W.Drive, sent
end

local function says(r, text)
	r.W.UI.Toggle(true)
	r.world:advance(2)
	-- (a long line stands on two, broken after a sentence or a comma)
	for _, t in ipairs(r:visibleTexts()) do if t:gsub("\n", " "):find(text, 1, true) then return true end end
	return false
end

local function shown(r) return table.concat(r:visibleTexts(), " | ") end

test("busy decline: a rider in another group when the invite goes out is told to leave it, not that the driver is busy", function()
	local w, d, r, DR, sent = setup()
	ok(r.W.RequestRide("anita lift"), "ride requested")
	w:group({ RIDER, "Pal Friend" }) -- a friend's group, joined before the driver's invite
	w:advance(1)
	T.take(d)
	w:advance(60)
	eq(sent[#sent], "group", "the driver says the rider is in a group")
	eq(r.W.ride and r.W.ride.state, "declined", "the ride ended")
	eq(r.W.ride.reason, "group", "the rider reads why")
	ok(says(r, IN_GROUP), "what to do (" .. shown(r) .. ")")
	eq(says(r, BUSY), false, "not told the driver is busy")
	T.clean(w)
end)

test("busy decline: a declined invite ends with 'accept the invite', not busy", function()
	local w, d, r, DR, sent = setup()
	r.W.db.autoAccept = false
	ok(r.W.RequestRide("anita lift"), "ride requested")
	w:advance(1)
	T.take(d)
	w:advance(2)
	local fmt = d.env.ERR_DECLINE_GROUP_S or "%s declines your group invitation."
	d:fire("CHAT_MSG_SYSTEM", fmt:format(RIDER))
	w:advance(3)
	eq(sent[#sent], "invite", "the driver says the invite was turned down")
	eq(r.W.ride and r.W.ride.reason, "invite")
	ok(says(r, INVITE), "what to do (" .. shown(r) .. ")")
	T.clean(w)
end)

test("busy decline: an older rider app still hears busy for a declined invite (it reads any new word as busy)", function()
	local w, d, r, DR, sent = setup()
	r.W.VERSION = "2.6.5"
	r.W.db.autoAccept = false
	ok(r.W.RequestRide("anita lift"), "ride requested")
	w:advance(1)
	T.take(d)
	w:advance(2)
	local fmt = d.env.ERR_DECLINE_GROUP_S or "%s declines your group invitation."
	d:fire("CHAT_MSG_SYSTEM", fmt:format(RIDER))
	w:advance(3)
	eq(sent[#sent], "busy", "the old answer for an old app")
	T.clean(w)
end)

test("busy decline: an older driver's 'busy' to a rider in another group reads as 'leave your group'", function()
	local w, d, r = setup()
	ok(r.W.RequestRide("anita lift"), "ride requested")
	local id = r.W.ride.id
	w:group({ RIDER, "Pal Friend" })
	w:advance(0.5)
	w:inject(ANITA, "N~1~" .. id .. "~busy", "WHISPER", r)
	w:advance(1)
	eq(r.W.ride and r.W.ride.state, "declined")
	eq(r.W.ride.reason, "group", "in a group without the driver: that is what stops the ride")
	ok(says(r, IN_GROUP), "what to do (" .. shown(r) .. ")")
	T.clean(w)
end)

test("busy decline: 'busy' to a rider who is not in a group stays busy", function()
	local w, d, r = setup()
	ok(r.W.RequestRide("anita lift"), "ride requested")
	local id = r.W.ride.id
	w:inject(ANITA, "N~1~" .. id .. "~busy", "WHISPER", r)
	w:advance(1)
	eq(r.W.ride and r.W.ride.reason, "busy")
	ok(says(r, BUSY), "the busy line (" .. shown(r) .. ")")
	T.clean(w)
end)

test("busy decline: a driver nobody in whose group can invite says try again later, not busy", function()
	local w, d, r, DR, sent = setup()
	ok(r.W.RequestRide("anita lift"), "ride requested")
	DR.CanInvite = function() return false end -- (a stranger took the lead a moment before the request came)
	w:advance(3)
	eq(sent[#sent], "hold")
	eq(r.W.ride and r.W.ride.reason, "hold")
	ok(says(r, HOLD), "try again later (" .. shown(r) .. ")")
	T.clean(w)
end)
