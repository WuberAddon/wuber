-- 2.9.6: a player who lets two of Wuber's own invites run out within 30 minutes is not invited by itself for 10 minutes: listed as
-- a lead, one click of the driver invites and ends it. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, DAN = "Ana Smith", "Dan Miller"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function driver()
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10 })
	w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = false })
	w:advance(15)
	local A = a.W.Drive
	ok(A.SetOpen(true), "setup: open")
	w:advance(5)
	return w, a, A
end

local function invites(w) return #w.invites end

local n = 0
local function ask(w, a, ver)
	n = n + 1
	local id = "askq" .. ("abcdefghij"):sub(math.floor(n / 10) % 10 + 1, math.floor(n / 10) % 10 + 1) .. ("abcdefghij"):sub(n % 10 + 1, n % 10 + 1)
	w:inject(DAN, "R~1~" .. id .. "~" .. SPOT .. "~" .. a.W.Drive.char().price .. "~1~12~" .. (ver or "2.9.6"), "WHISPER", a)
	w:advance(3)
	return a.W.Drive.customers[key(DAN)]
end

local function missOne(w, a)
	local c = ask(w, a)
	eq(c and c.state, "invited", "setup: invited")
	w:advance(95)
	eq(a.W.Drive.customers[key(DAN)], nil, "setup: the invite ran out")
end

test("missed invites 296: after the second unanswered invite a player is listed, not invited, for ten minutes", function()
	local w, a, A = driver()
	missOne(w, a)
	missOne(w, a)
	local before = invites(w)
	local c = ask(w, a)
	eq(c and c.state, "lead", "listed for the driver")
	w:advance(500)
	eq(invites(w), before, "no invite by itself")
	w:advance(110)
	A.driverActAt = a.env.GetTime()
	c = ask(w, a)
	ok(c and c.state == "invited", "ten minutes later invited as before, got " .. tostring(c and c.state))
	T.clean(w)
end)

test("missed invites 296: one missed invite, or two more than half an hour apart, hold nobody", function()
	local w, a, A = driver()
	missOne(w, a)
	eq(A.InviteHeld(key(DAN)), false, "one is no hold")
	w:advance(1810)
	A.driverActAt = a.env.GetTime()
	missOne(w, a)
	eq(A.InviteHeld(key(DAN)), false, "nor a second one much later")
	T.clean(w)
end)

test("missed invites 296: the driver's own invite goes out during the hold and ends it", function()
	local w, a, A = driver()
	missOne(w, a)
	missOne(w, a)
	local c = ask(w, a)
	local before = invites(w)
	A.Invite(c)
	w:advance(3)
	eq(invites(w), before + 1, "invited by hand")
	eq(A.InviteHeld(key(DAN)), false, "the hold is over")
	T.clean(w)
end)

test("missed invites 296: an invite sent by hand that runs out counts for nothing, and joining forgets a missed one", function()
	local w, a, A = driver()
	A.SetOpt("autoInvite", false)
	for _ = 1, 3 do
		A.Lead(DAN, "summon pls", "public")
		A.Invite(A.customers[key(DAN)])
		w:advance(100)
	end
	eq(A.InviteHeld(key(DAN)), false, "three by hand: no hold")
	A.SetOpt("autoInvite", true)
	missOne(w, a)
	local c = ask(w, a)
	w:join(a.player, w:player(DAN))
	w:advance(3)
	eq(A.customers[key(DAN)], c, "setup: joined on the same row")
	eq(A.missed[key(DAN)], nil, "joining forgets the missed one")
	T.clean(w)
end)

test("missed invites 296: a rider in the group is served whatever they missed before", function()
	local w, a, A = driver()
	missOne(w, a)
	missOne(w, a)
	ok(A.InviteHeld(key(DAN)), "setup: held")
	w:join(a.player, w:player(DAN))
	w:advance(3)
	local c = A.customers[key(DAN)]
	ok(c and c.state == "joined", "listed as a rider in the group")
	eq(A.InviteHeld(key(DAN)), false, "nothing held")
	T.clean(w)
end)

test("missed invites 296: the rider's Wuber hears that they are held, not that they are blocked", function()
	local w, a, A = driver()
	missOne(w, a)
	missOne(w, a)
	local why = {}
	local decline = a.W.DeclineRequest
	a.W.DeclineRequest = function(id, reason, ...) why[#why + 1] = tostring(reason) return decline(id, reason, ...) end
	ask(w, a)
	eq(table.concat(why, ","), "hold", "what they hear")
	T.clean(w)
end)
