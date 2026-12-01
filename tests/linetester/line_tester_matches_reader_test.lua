-- #322: the dry run (DR.WouldDo) must pick what the real whisper reader does. A whisper that names only a place
-- the driver does not serve is held as a lead by the reader (DR.Request), so the tester must say "lead", not "invite".
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openDriver(spot)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = spot or "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic = true, true, true
	DR.char().price = 10000 -- 1g
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR
end

local function realWhisper(w, a, DR, line, sender)
	local before = #w.invites
	a:fire("CHAT_MSG_WHISPER", line, sender)
	w:advance(2)
	local c = DR.customers[a.W.Key(sender)]
	if #w.invites > before or (c and (c.state == "queued" or c.state == "invited")) then return "invite", c end
	if c and c.state == "lead" then return "lead", c end
	return "ignore", c
end

test("line tester: a whisper naming another place is a lead, as the real reader holds it (#322)", function()
	local w, a, DR = openDriver("Undercity")
	local line = "wtb summon to orgrimmar"
	local saw = DR.WouldDo(line, "whisper")
	local real, c = realWhisper(w, a, DR, line, "Rideone")
	eq(real, "lead", "the real reader holds the sender as a lead")
	ok(c and c.askedFor ~= nil, "the lead remembers the place asked for")
	eq(saw.action, "lead", "the tester says the same as the reader")
	T.clean(w)
end)

test("line tester: a whisper naming the place we serve is still an invite (#322)", function()
	local w, a, DR = openDriver("Undercity")
	local line = "wtb summon to undercity"
	local saw = DR.WouldDo(line, "whisper")
	local real = realWhisper(w, a, DR, line, "Ridertwo")
	eq(real, "invite")
	eq(saw.action, "invite")
	T.clean(w)
end)

test("line tester: the tester changes nothing while it answers (#322)", function()
	local w, a, DR = openDriver("Undercity")
	DR.WouldDo("wtb summon to orgrimmar", "whisper")
	local n = 0
	for _ in pairs(DR.customers) do n = n + 1 end
	eq(n, 0)
	eq(#w.invites, 0)
	T.clean(w)
end)
