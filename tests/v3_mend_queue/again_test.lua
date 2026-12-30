-- Who left the group before their summon, or declined the invite, and whispers for a summon again is invited again, once in half an hour
-- (Wuber/Drive/Queue.lua: DR.Request, slip). A second time, a request in a public chat, and somebody the driver took out wait for a click.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)
local DAN, EVE, SPOT = S.DAN, S.EVE, S.SPOT
local state = S.state

local function open(o)
	local w, d, DR = S.start(o)
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	return w, d, DR
end
local function ask(w, d, name, text) w:botWhisper(name, d, text or "summon pls") w:advance(4) end
local function invites(w, name)
	local n = 0
	for _, i in ipairs(w.invites) do if S.key(i.to) == S.key(name) then n = n + 1 end end
	return n
end

test("asks again: who left before the summon and whispers again is invited again and is the next to summon", function()
	local w, d, DR = open()
	ask(w, d, EVE)
	eq(state(d, EVE), "joined", "control: Eve is in the group")
	w:leave(EVE) w:advance(3)
	eq(state(d, EVE), nil, "control: she left")
	ask(w, d, EVE)
	eq(invites(w, EVE), 2, "invited again")
	eq(state(d, EVE), "joined", "a rider again")
	w:advance(1)
	local up = DR.NextSummon()
	eq(up and up.name, EVE, "and the next one to summon")
	T.clean(w)
end)

test("asks again: the second time in half an hour waits for the driver's click", function()
	local w, d = open()
	for _ = 1, 2 do
		ask(w, d, EVE)
		eq(state(d, EVE), "joined", "control: in the group")
		w:leave(EVE) w:advance(3)
	end
	ask(w, d, EVE)
	eq(invites(w, EVE), 2, "no third invite by itself")
	eq(state(d, EVE), "lead", "a row for one click")
	T.clean(w)
end)

test("asks again: who declined the invite and whispers again is invited again, once", function()
	local w, d = open()
	w:player(DAN).declines, w:player(DAN).acceptsInvites = true, false
	ask(w, d, DAN)
	eq(invites(w, DAN), 1, "control: invited, and declined")
	ask(w, d, DAN)
	eq(invites(w, DAN), 2, "invited again")
	ask(w, d, DAN)
	eq(invites(w, DAN), 2, "not a third time")
	eq(state(d, DAN), "lead", "a row for one click")
	T.clean(w)
end)

test("asks again: a request in a public chat, and somebody the driver took out, wait as before", function()
	local w, d = open()
	ask(w, d, EVE)
	w:leave(EVE) w:advance(3)
	w:chatFrom(EVE, "WTB summon to " .. SPOT, "CHANNEL", "Trade", w:player(S.ANA).faction)
	w:advance(4)
	eq(invites(w, EVE), 1, "no invite for a line in Trade")
	eq(state(d, EVE), "lead", "a row for one click")
	ask(w, d, DAN)
	eq(state(d, DAN), "joined", "control: Dan is in the group")
	d.env.C_PartyInfo.UninviteUnit(DAN) -- (what the game does at "/uninvite", and the fake one's own part of it)
	w:uninvite(d, DAN)
	w:advance(3)
	eq(state(d, DAN), nil, "control: the driver took him out")
	ask(w, d, DAN)
	eq(invites(w, DAN), 1, "no new invite by itself for him")
	T.clean(w)
end)
