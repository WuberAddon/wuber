-- Version 3: "summon", then "to org". The place a rider names after they are on the list stands on their row and on the big button,
-- and no summon is offered for them while the driver does not go there (DR.WantsNow, DR.WantsElsewhere).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local DAN, EVE = "Dan Miller", "Eve Stone"

local function open(opts)
	local w = T.newWorld()
	opts = opts or {}
	opts.spot = opts.spot or "Undercity"
	local a = T.driver(w, T.ANITA, opts)
	T.settle(w)
	local DR = a.W.Drive
	DR.char().price = 10000
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	return w, a, DR
end
local function say(w, name, text, wait)
	w:chatFrom(name, text, "WHISPER", T.ANITA, "Horde")
	w:advance(wait or 1)
end
local function bot(w, name, accepts) w:addBot(name, { spot = "Ratchet", acceptsInvites = accepts, faction = "Horde" }) end

for _, first in ipairs({ "summon", "summon pls" }) do
	for _, second in ipairs({ "to org", "org", "orgrimmar pls", "sorry i mean org", "summon org pls", "can u do org" }) do
		test("other place: '" .. first .. "', then '" .. second .. "', once they are in the group", function()
			local w, a, DR = open()
			bot(w, DAN, true)
			say(w, DAN, first, 8)
			local c = DR.Find(DAN)
			eq(c and c.state, "joined", "in the group")
			ok(tostring(DR.Plan().macrotext):find("/cast", 1, true), "a summon is offered")
			say(w, DAN, second)
			local p = DR.Plan()
			ok(not tostring(p.macrotext):find("/cast", 1, true), "no summon is offered: " .. tostring(p.macrotext))
			eq(p.sub, "asked for Orgrimmar", "the button says it")
			eq((a.W.Driver.Describe(c)), "asked for Orgrimmar", "the row says it")
			-- the driver's click on the row decides
			DR.SetPriority(c)
			ok(tostring(DR.Plan().macrotext):find("/cast", 1, true), "clicked: offered")
			eq((a.W.Driver.Describe(c)), a.W.L["ready to summon"], "and the row as before")
			T.clean(w)
		end)
	end
end

test("other place: they name ours after all, and the next rider is offered meanwhile", function()
	local w, a, DR = open()
	bot(w, DAN, true) bot(w, EVE, true)
	say(w, DAN, "summon pls", 8) say(w, EVE, "summon pls", 8)
	eq(DR.NextSummon().name, DAN, "the first one")
	say(w, DAN, "to org")
	eq(DR.NextSummon().name, EVE, "the next one")
	say(w, DAN, "nah uc")
	eq(DR.Find(DAN).wants, nil, "ours again")
	eq(DR.NextSummon().name, DAN, "the first one again")
	T.clean(w)
end)

test("other place: invited but not in the group yet, and still waiting in the queue", function()
	local w, a, DR = open()
	bot(w, DAN, false)
	say(w, DAN, "summon", 4)
	local c = DR.Find(DAN)
	eq(c.state, "invited", "invited")
	say(w, DAN, "to org")
	eq((a.W.Driver.Describe(c)), "asked for Orgrimmar", "the row")
	eq(DR.Plan().sub, "asked for Orgrimmar", "the button")
	T.clean(w)

	w, a, DR = open()
	bot(w, DAN, true)
	DR.SetPaused(true)
	say(w, DAN, "summon")
	eq(DR.Find(DAN).state, "queued", "waits")
	say(w, DAN, "to org")
	eq(DR.Find(DAN).state, "lead", "waits for a click")
	eq(DR.Find(DAN).askedFor, "Orgrimmar", "with the place")
	say(w, DAN, "summon pls")
	DR.SetPaused(false)
	w:advance(10)
	eq(#w.invites, 0, "nobody is invited for a place we do not go to")
	say(w, DAN, "ok uc pls", 0.2) say(w, DAN, "uc pls", 8)
	eq(DR.Find(DAN).state, "joined", "they name ours: invited")
	T.clean(w)
end)

test("other place: words that say where they are, and talk, name no other place", function()
	local w, a, DR = open()
	bot(w, DAN, true)
	say(w, DAN, "summon pls", 8)
	local c = DR.Find(DAN)
	for _, l in ipairs({ "just left org", "org bank", "at org zep", "im in org", "i am in orgrimmar atm", "from org", "omw to org zep", "on my way to org",
		"flying to org now", "back in org", "going to org bank brb", "u org?", "bb", "dm me", "gz", "to the bank", "ty", "summon from org pls", "org is so laggy", "not org" }) do
		say(w, DAN, l, 0.2)
		eq(c.wants, nil, l)
	end
	eq(DR.NextSummon(), c, "still offered")
	for _, l in ipairs({ "to bb", "to tb", "2 org", "need org", "org instead", "summon to org bank pls", "Orgrimmar!" }) do
		c.wants = nil
		say(w, DAN, l, 0.2)
		ok(c.wants, l)
	end
	say(w, DAN, "Donnerfels", 0.2)
	eq(c.wants, "Thunder Bluff", "a name in another language")
	T.clean(w)
end)

test("other place: the driver goes there: offered; a /reload keeps what they said", function()
	local w, a, DR = open()
	bot(w, DAN, true)
	say(w, DAN, "summon pls", 8)
	say(w, DAN, "to org")
	local b = w:reload(a)
	w:advance(8)
	local D = b.W.Drive
	local c = D.Find(DAN)
	eq(c and c.state, "joined", "back in the group")
	eq(D.WantsElsewhere(c), "Orgrimmar", "kept")
	eq(D.NextSummon(), nil, "not offered")
	D.ServedPlaces = function() return { "Orgrimmar" } end
	eq(D.WantsElsewhere(c), nil, "we go there")
	T.clean(w)
end)

test("other place: a ride booked in Wuber keeps its own place", function()
	local w, a, DR = open()
	bot(w, DAN, true)
	say(w, DAN, "summon pls", 8)
	local c = DR.Find(DAN)
	c.wuberRide = "r1"
	say(w, DAN, "to org")
	eq(c.wants, nil, "the booking says where to")
	c.wuberRide = nil
	T.clean(w)
end)
