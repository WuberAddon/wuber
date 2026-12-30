-- Version 3: a whisper that is nothing but one word that asks, or the place served, is a clear request (DR.BareAsk). The line
-- tester and the real whisper reader say the same for every line here.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function openDriver(spot)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = spot or "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic = true, true, true
	DR.char().price = 10000
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR
end

local n = 0
local function newName()
	n = n + 1
	return "Asker " .. string.char(65 + n % 26) .. string.char(97 + math.floor(n / 26) % 26) .. "ne"
end

-- What the real reader did with a whisper: "invite" or "lead" ("ignore": nobody listed). The row is taken off again.
local function real(w, a, DR, line, name)
	name = name or newName()
	a:fire("CHAT_MSG_WHISPER", line, name)
	local c = DR.Find(name)
	local got = c and (c.state == "lead" and "lead" or "invite") or "ignore"
	if c then DR.Remove(c) end
	w:advance(0.2)
	return got
end

local function both(w, a, DR, want, lines)
	for _, line in ipairs(lines) do
		eq(real(w, a, DR, line), want, "the reader: " .. line)
		eq(DR.WouldDo(line, "whisper").action, want, "the line tester: " .. line)
	end
end

test("short whispers: one word that asks, or the place served, is a clear request", function()
	local w, a, DR = openDriver()
	both(w, a, DR, "invite", { "inv", "invite", "summon", "summ", "sum", "uc", "undercity", "Unterstadt",
		"INV", "Inv!", "summon?", " summon. ", "inv inv", "Summon summon summon!", "UC", "uc?", "Undercity undercity" })
	eq(DR.WouldDo("inv", "whisper").reason, a.W.L["clear request"], "and it says why")
	T.clean(w)
end)

test("short whispers: a place of two words, and the short name of each place", function()
	local w, a, DR = openDriver("Booty Bay")
	both(w, a, DR, "invite", { "booty bay", "Booty Bay booty bay", "Beutebucht", "bb pls", "summon bb" })
	both(w, a, DR, "lead", { "stv", "booty bay ratchet", "bay" })
	both(w, a, DR, "lead", { "bb", "BB", "bb!!", "bb bb" }) -- ("bye bye")
	T.clean(w)
end)

test("short whispers: a short name that means something else alone still waits", function()
	for _, s in ipairs({ { "Gadgetzan", { "gz", "gz!" }, { "gadgetzan", "gadge" } }, { "Dire Maul", { "dm", "DM" }, { "dire maul", "dme" } } }) do
		local w, a, DR = openDriver()
		DR.ServedPlaces = function() return { s[1] } end
		both(w, a, DR, "lead", s[2])
		both(w, a, DR, "invite", s[3])
		T.clean(w)
	end
	-- names that are a place only beside other words (W.NICKS)
	local w, a, DR = openDriver()
	for name, e in pairs(a.W.NICKS) do
		if e.nick ~= "any" then
			DR.ServedPlaces = function() return { e[2].name } end
			eq(DR.BareAsk(name), nil, name .. " alone")
		end
	end
	T.clean(w)
end)

test("short whispers: everything else unclear still waits for the click", function()
	local w, a, DR = openDriver()
	both(w, a, DR, "lead", { "+", "123", "hey", "port", "me", "how much?", "price", "wts?", "u summoning?", "still summoning?",
		"org", "og", "tirisfal", "summon kargath", "inv uc me maybe", "inv summon", "ride", "ty", "wts summon", "inv ty", "summon +5",
		"\208\184\208\189\208\178 inv" })
	T.clean(w)
end)

test("short whispers: public chat reads them as before", function()
	local w, a, DR = openDriver()
	for _, line in ipairs({ "inv", "invite", "summon", "summ", "uc", "undercity", "inv inv" }) do
		local name = newName()
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
		w:chatFrom(name, line, "CHANNEL", "Trade", "Horde")
		w:advance(0.2)
		eq(DR.Find(name), nil, "nobody listed: " .. line)
		eq(DR.WouldDo(line, "public").action, "ignore", "the line tester: " .. line)
	end
	T.clean(w)
end)

test("short whispers: the driver's own whisper word and the names under Also called", function()
	local w, a, DR = openDriver()
	both(w, a, DR, "lead", { "123", "taxi", "the hole" })
	DR.opts().keywords = { "123", "summon" }
	DR.char().destWords = "the hole, sewers"
	both(w, a, DR, "invite", { "123", "the hole", "Sewers!" })
	both(w, a, DR, "lead", { "taxi", "1234", "hole" })
	T.clean(w)
end)

test("short whispers: a friend or guild member who says only inv waits; their summon does not", function()
	local w, a, DR = openDriver()
	local FRIEND, MATE = "Fay Friend", "Gil Mate"
	a.env.C_FriendList = { GetNumFriends = function() return 1 end,
		GetFriendInfoByIndex = function() return { name = FRIEND, connected = true } end }
	local inGuild = a.W.InMyGuild
	a.W.InMyGuild = function(name) return key(name) == key(MATE) end
	for _, name in ipairs({ FRIEND, MATE }) do
		eq(real(w, a, DR, "inv", name), "lead", name .. ": inv")
		eq(real(w, a, DR, "Invite!", name), "lead", name .. ": invite")
		eq(real(w, a, DR, "summon", name), "invite", name .. ": summon")
		eq(real(w, a, DR, "inv pls", name), "invite", name .. ": inv pls, as before")
	end
	eq(real(w, a, DR, "inv"), "invite", "anybody else")
	a.W.InMyGuild = inGuild
	T.clean(w)
end)

test("short whispers: an invite marked as wrong is not given again for those words", function()
	local w, a, DR = openDriver()
	for _, line in ipairs({ "inv", "uc" }) do
		local name = newName()
		a:fire("CHAT_MSG_WHISPER", line, name)
		local c = DR.Find(name)
		ok(c and c.state ~= "lead" and DR.CanOops(c), "invited by itself: " .. line)
		ok(DR.Oops(c), "marked as wrong")
		both(w, a, DR, "lead", { line, line:upper() .. "!" })
	end
	both(w, a, DR, "invite", { "summon", "summon uc" })
	T.clean(w)
end)

test("short whispers: each makes the sound of a request, but not a place's name just after a ride", function()
	local w, a, DR = openDriver()
	local function rings(line, name)
		w:advance(25)
		local was = #a.sounds
		real(w, a, DR, line, name)
		local heard = 0
		for i = was + 1, #a.sounds do -- (the first request on an empty list has a sound of its own)
			if a.sounds[i] == a.W.SOUND.lead or a.sounds[i] == a.W.SOUND.request then heard = heard + 1 end
		end
		return heard
	end
	eq(rings("inv"), 1, "inv")
	eq(rings("uc"), 1, "uc")
	DR.finished[key("Pat Paid")] = a.env.GetTime()
	eq(rings("uc", "Pat Paid"), 0, "uc, just after their ride")
	eq(rings("summon", "Pat Paid"), 1, "summon, just after their ride")
	T.clean(w)
end)

test("short whispers: every other gate stays", function()
	local w, a, DR = openDriver()
	local BLOCKED, CREW, MISSED = "Bob Blocked", "Cal Crew", "Mia Missed"
	DR.db.blocklist[key(BLOCKED)] = { name = BLOCKED }
	eq(real(w, a, DR, "inv", BLOCKED), "ignore", "a blocked player")
	DR.SetCrewMember(CREW, "lock", true)
	eq(real(w, a, DR, "inv", CREW), "ignore", "one of the crew")
	DR.missed[key(MISSED)] = { at = a.env.GetTime(), till = a.env.GetTime() + 600 }
	eq(real(w, a, DR, "inv", MISSED), "lead", "two invites unanswered")
	-- paid and still in the group: one word starts no second ride, asking for one does
	local c = DR.Create("Pat Paid", "joined", "whisper")
	DR.units[c.key] = "party1"
	DR.SetState(c, "paid")
	a:fire("CHAT_MSG_WHISPER", "summon", "Pat Paid")
	eq(DR.Find("Pat Paid"), c, "paid, one word: the same ride")
	eq(c.state, "paid")
	DR.units[c.key] = nil
	DR.SetState(c, "done")
	a:fire("CHAT_MSG_WHISPER", "uc", "Pat Paid")
	eq(c.state, "done", "just brought there: a place name is chat")
	DR.Remove(c)
	eq(real(w, a, DR, "uc", "Pat Paid"), "lead", "and still is after they left the group")
	eq(real(w, a, DR, "summon", "Pat Paid"), "lead", "the word that asks is listed for a click")
	w:advance(300)
	eq(real(w, a, DR, "summon", "Pat Paid"), "invite", "five minutes later it asks again")
	eq(real(w, a, DR, "uc", "Pat Paid"), "invite", "five minutes later it asks again")
	DR.opts().autoInvite = false
	eq(DR.WouldDo("inv", "whisper").action, "lead", "the driver invites by hand")
	DR.opts().autoInvite = true
	DR.SetOpen(false)
	w:advance(1)
	eq(real(w, a, DR, "inv"), "ignore", "closed")
	eq(DR.WouldDo("inv", "whisper").action, "ignore", "closed, the line tester")
	T.clean(w)
end)

test("short whispers: a place with a please, in every language of the game", function()
	local w, a, DR = openDriver()
	both(w, a, DR, "invite", { "uc pls", "UC Please!", "pls uc", "to uc pls", "undercity plz", "uc bitte", "nach uc bitte", "Unterstadt bitte",
		"uc svp", "uc stp", "uc s'il te pla\195\174t", "uc s'il vous plait", "uc por favor", "uc porfa", "uc plis", "uc pfv", "uc pf",
		"uc \208\191\208\182", "uc \208\159\208\190\208\182\208\176\208\187\209\131\208\185\209\129\209\130\208\176", "\208\191\208\187\208\183 uc",
		"uc \235\182\128\237\131\129\237\149\180\236\154\148", "uc\236\154\148", "uc \236\163\188\236\132\184\236\154\148", "uc \236\162\128",
		"\232\175\183\229\136\176uc", "uc \233\186\187\231\131\166\228\186\134\239\188\129", "uc \230\139\156\230\137\152", "\232\171\139 uc" })
	both(w, a, DR, "lead", { "pls", "bitte", "org pls", "nice uc pls", "uc ty", "in uc pls", "to pls", "dm pls", "gz pls", "\232\175\183", "\236\154\148" })
	T.clean(w)
end)

test("short whispers: 'uc pls' makes the sound of a request, 'bb' makes none", function()
	local w, a, DR = openDriver("Booty Bay")
	local function rings(line)
		w:advance(25)
		local n = 0
		for _, s in ipairs(a.sounds) do if s == a.W.SOUND.lead or s == a.W.SOUND.request then n = n - 1 end end
		real(w, a, DR, line)
		for _, s in ipairs(a.sounds) do if s == a.W.SOUND.lead or s == a.W.SOUND.request then n = n + 1 end end
		return n
	end
	real(w, a, DR, "hello") -- (the first row on an empty list has a sound of its own)
	eq(rings("booty bay pls"), 1, "with a please")
	eq(rings("bb"), 0, "bye bye")
	T.clean(w)
end)

test("short whispers: a place alone from a friend or guild member is a quiet row", function()
	local w, a, DR = openDriver()
	local FRIEND, MATE = "Fay Friend", "Gil Mate"
	a.env.C_FriendList = { GetNumFriends = function() return 1 end,
		GetFriendInfoByIndex = function() return { name = FRIEND, connected = true } end }
	a.W.InMyGuild = function(name) return key(name) == key(MATE) end
	real(w, a, DR, "hello")
	for _, name in ipairs({ FRIEND, MATE }) do
		for _, line in ipairs({ "uc", "Undercity!", "Unterstadt", "uc uc" }) do
			w:advance(25)
			local was = #a.sounds
			a:fire("CHAT_MSG_WHISPER", line, name)
			local c = DR.Find(name)
			eq(c and c.state, "lead", name .. ": a row: " .. line)
			for i = was + 1, #a.sounds do ok(a.sounds[i] ~= a.W.SOUND.request and a.sounds[i] ~= a.W.SOUND.lead, "no sound: " .. line) end
			eq(DR.Careful(line, "whisper", name), "lead", "the same gate elsewhere: " .. line)
			DR.Remove(c)
		end
		eq(real(w, a, DR, "uc pls", name), "invite", name .. " asks: uc pls")
		eq(real(w, a, DR, "summon uc", name), "invite", name .. " asks: summon uc")
	end
	eq(real(w, a, DR, "uc"), "invite", "anybody else")
	T.clean(w)
end)

test("short whispers: a place alone from somebody who has been talking is a quiet row; after a greeting it asks", function()
	local w, a, DR = openDriver()
	local function said(...)
		local name, was = newName(), nil
		for i, line in ipairs({ ... }) do
			w:advance(25)
			was = #a.sounds
			a:fire("CHAT_MSG_WHISPER", line, name)
		end
		local c, rang = DR.Find(name), false
		for i = was + 1, #a.sounds do rang = rang or a.sounds[i] == a.W.SOUND.request or a.sounds[i] == a.W.SOUND.lead end
		local state = c and c.state
		if c then DR.Remove(c) end
		return (state == "lead" and "lead" or state and "invite" or "ignore") .. (rang and " rings" or "")
	end
	eq(said("hey nice mount where did you get it", "uc"), "lead", "talk, then uc")
	eq(said("what level are you now", "cool thanks", "Undercity"), "lead", "talk, thanks, then the name")
	eq(said("what level are you now", "uc pls"), "invite rings", "talk, then a please")
	eq(said("what level are you now", "summon", "uc"), "invite rings", "talk, then a request")
	for _, first in ipairs({ "hi", "hey man", "hello there", "+", "you still open?", "are you there mate?", "how much?", "can you port me there" }) do
		eq(said(first, "uc"):match("^%a+"), "invite", first .. ", then uc")
	end
	T.clean(w)
end)

test("short whispers: 'bb' answers no question either", function()
	local w, a, DR = openDriver("Booty Bay")
	local c = DR.Lead("Pat Asks", "summon org", "whisper")
	c.elsewhere, c.elsewhereTold = true, true
	a:fire("CHAT_MSG_WHISPER", "bb", "Pat Asks")
	eq(DR.Find("Pat Asks").state, "lead", "bye bye")
	a:fire("CHAT_MSG_WHISPER", "booty bay", "Pat Asks")
	ok(DR.Find("Pat Asks").state ~= "lead", "the place is an answer")
	T.clean(w)
end)

for _, word in ipairs({ "summon", "inv", "sum", "invite" }) do
	for _, after in ipairs({ 5, 200 }) do
		test("short whispers: paid and thanked, still in the group, '" .. word .. "' after " .. after .. " s starts no second ride", function()
			local w, a, DR = openDriver()
			for _, n in ipairs({ "Bob Helper", "Cam Helper" }) do w:addBot(n, { spot = "Undercity" }) end
			w:addBot("Pat Paid", { spot = "Undercity", money = 90000 })
			w:group({ T.ANITA, "Bob Helper", "Cam Helper", "Pat Paid" })
			w:advance(2)
			local c = DR.Find("Pat Paid") or DR.Create("Pat Paid", "joined", "whisper")
			c.tries = 1
			DR.SetState(c, "arrived")
			DR.Do("PAID", "Pat Paid", 10000)
			DR.Do("THX", "Pat Paid")
			eq(DR.Find("Pat Paid").state, "done", "the ride is over")
			w:advance(after)
			a:fire("CHAT_MSG_WHISPER", word, "Pat Paid")
			w:advance(1)
			local d = DR.Find("Pat Paid")
			eq(d and d.state, "done", "no second ride")
			eq(DR.Due(d), 0, "nothing owed")
			eq(d.msg, word, "the driver can still read it")
			T.clean(w)
		end)
	end
end

test("short whispers: a rider who left and comes back later with one word gets a new ride", function()
	local w, a, DR = openDriver()
	local c = DR.Create("Pat Paid", "joined", "whisper")
	c.tries = 1
	DR.SetState(c, "arrived")
	DR.Do("PAID", "Pat Paid", 10000)
	DR.Do("THX", "Pat Paid")
	w:advance(400)
	eq(real(w, a, DR, "summon", "Pat Paid"), "invite", "a new ride")
	T.clean(w)
end)
