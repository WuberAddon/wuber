-- 2.9.7: "Oops, wrong invite" on a line that plainly asks for a place we serve ("summon org": the words Wuber tells people to
-- send; "wtb summon to orgrimmar") is about that rider. Those words stay a request from everybody else, and public buyers still get
-- the automatic answer. The rider is held as before; words that name no place we serve are remembered as before.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 plain words"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local DAN, EVE, FAY = "Dan Miller", "Eve Stone", "Fay Wood"
local WORDS = "you marked these words as a wrong invite"
local RIDER = "you marked this player's invite as wrong"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function invitesTo(w, name)
	local n = 0
	for _, inv in ipairs(w.invites) do if key(inv.to) == key(name) then n = n + 1 end end
	return n
end

local function open(prepare)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar", shards = 10 })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic = true, true
	if prepare then prepare(DR) end
	ok(DR.SetOpen(true), "open in Orgrimmar")
	w:advance(3)
	return w, a, DR
end
local function whisper(w, a, name, text)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false }) end
	w:botWhisper(name, a, text)
	w:advance(3)
end
local function trade(w, a, name, text)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = a.player.faction }) end
	w:chatFrom(name, text, "CHANNEL", "Trade", a.player.faction)
	w:advance(9)
end

-- the driver's Oops, and the row it leaves is gone (nobody is answered while one is being taken out)
local function oops(w, DR, name)
	local c = DR.customers[key(name)]
	eq(DR.Oops(c), true, "Oops")
	w:advance(2)
	DR.Remove(c, "drop")
	w:advance(8)
end

for _, words in ipairs({ "summon org", "summon Orgrimmar", "summ to org pls", "can i get a summon to org please" }) do
	test("2961 plain words: after an Oops on \"" .. words .. "\" the next rider who whispers it is invited", function()
		local w, a, DR = open()
		whisper(w, a, DAN, words)
		eq(invitesTo(w, DAN), 1, "control: Dan was invited by himself")
		eq(DR.Oops(DR.customers[key(DAN)]), true, "Oops")
		w:advance(2)
		eq(DR.Careful(words, "whisper", EVE), "invite", "a request from anybody else")
		whisper(w, a, EVE, words)
		eq(invitesTo(w, EVE), 1, "Eve is invited")
		-- the click counts for Dan
		eq(select(2, DR.Careful(words, "whisper", DAN)), RIDER, "Dan is marked")
		ok(DR.ServeHold(DAN), "and held")
		eq(#DR.OopsLog(), 1, "the line is in the bug report's list")
		T.clean(w)
	end)
end

test("2961 plain words: after an Oops on them a public buyer still gets the automatic answer, and a /reload keeps it so", function()
	local w, a, DR = open()
	whisper(w, a, DAN, "summon org")
	oops(w, DR, DAN)
	trade(w, a, EVE, "WTB summon to Orgrimmar")
	eq(#w:whispersTo(EVE, "reply"), 1, "Eve is told how to ask")
	a = w:reload(a)
	w:advance(20)
	DR = a.W.Drive
	eq(DR.Careful("summon org", "whisper", FAY), "invite")
	trade(w, a, FAY, "WTB summon to Orgrimmar")
	eq(#w:whispersTo(FAY, "reply"), 1, "Fay too")
	eq(select(2, DR.Careful("summon org", "whisper", DAN)), RIDER, "Dan is still marked")
	T.clean(w)
end)

test("2961 plain words: a mark saved by an older version no longer holds them back", function()
	local w, a, DR = open(function(DR)
		DR.db.oops = { players = {}, lines = { [DR.Norm("summon org")] = 1021, [DR.Norm("summ pls")] = 1022 }, log = {} }
	end)
	eq(DR.Careful("summon org", "whisper", EVE), "invite")
	whisper(w, a, EVE, "summon org")
	eq(invitesTo(w, EVE), 1, "invited")
	eq(select(2, DR.Careful("summ pls", "whisper", EVE)), WORDS, "a line that names no place stays as marked")
	T.clean(w)
end)

test("2961 plain words: after an Oops on a buyer from public chat the next buyer with the same line is invited, or answered", function()
	local w, a, DR = open(function(DR) DR.opts().autoPublic = true end)
	trade(w, a, DAN, "WTB summon to Orgrimmar")
	eq(invitesTo(w, DAN), 1, "control: invited from public chat")
	oops(w, DR, DAN)
	eq(DR.Careful("WTB summon to Orgrimmar", "public", EVE), "invite")
	eq(select(2, DR.Careful("WTB summon to Orgrimmar", "public", DAN)), RIDER, "the click counts for Dan")
	trade(w, a, EVE, "WTB summon to Orgrimmar")
	eq(invitesTo(w, EVE), 1, "Eve is invited")
	DR.Remove(DR.customers[key(EVE)], "drop")
	DR.opts().autoPublic = false
	trade(w, a, FAY, "WTB summon to Orgrimmar")
	eq(invitesTo(w, FAY), 0, "the switch is off")
	eq(#w:whispersTo(FAY, "reply"), 1, "Fay is told how to ask")
	T.clean(w)
end)

-- guard: what an Oops teaches besides stays
test("2961 plain words guard: words that name no place we serve are remembered as before", function()
	local w, a, DR = open()
	whisper(w, a, DAN, "summ pls")
	oops(w, DR, DAN)
	eq(select(2, DR.Careful("summ pls", "whisper", EVE)), WORDS)
	whisper(w, a, EVE, "summ pls")
	eq(invitesTo(w, EVE), 0, "a lead for the driver to click")
	eq(DR.customers[key(EVE)].state, "lead")
	T.clean(w)
end)

-- guard: a place we do not serve
test("2961 plain words guard: a whisper for another place is still no invite", function()
	local w, a = open()
	whisper(w, a, DAN, "summon to ratchet pls")
	eq(invitesTo(w, DAN), 0)
	T.clean(w)
end)
