-- 2.9.13: a whisper that is nothing but one word that asks is a clear request (DR.BareAsk). The line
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

test("short whispers: one word that asks is a clear request", function()
	local w, a, DR = openDriver()
	both(w, a, DR, "invite", { "inv", "invite", "summon", "summ", "sum",
		"INV", "Inv!", "summon?", " summon. ", "inv inv", "Summon summon summon!" })
	eq(DR.WouldDo("inv", "whisper").reason, a.W.L["clear request"], "and it says why")
	T.clean(w)
end)

test("short whispers: everything else unclear still waits for the click", function()
	local w, a, DR = openDriver()
	both(w, a, DR, "lead", { "+", "123", "hey", "port", "me", "how much?", "price", "wts?", "u summoning?", "still summoning?",
		"org", "og", "uc", "undercity", "tirisfal", "summon kargath", "inv uc me maybe", "inv summon", "ride", "ty", "wts summon", "inv ty", "summon +5",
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

test("short whispers: the driver's own whisper word", function()
	local w, a, DR = openDriver()
	both(w, a, DR, "lead", { "123", "taxi" })
	DR.opts().keywords = { "123", "summon" }
	both(w, a, DR, "invite", { "123" })
	both(w, a, DR, "lead", { "taxi", "1234" })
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
	for _, line in ipairs({ "inv", "sum" }) do
		local name = newName()
		a:fire("CHAT_MSG_WHISPER", line, name)
		local c = DR.Find(name)
		ok(c and c.state ~= "lead" and DR.CanOops(c), "invited by itself: " .. line)
		ok(DR.Oops(c), "marked as wrong")
		both(w, a, DR, "lead", { line, line:upper() .. "!" })
	end
	both(w, a, DR, "invite", { "summon", "summon uc pls" })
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
	DR.Remove(c)
	eq(real(w, a, DR, "summon", "Pat Paid"), "lead", "just after their ride: listed for a click")
	w:advance(300)
	eq(real(w, a, DR, "summon", "Pat Paid"), "invite", "five minutes later it asks")
	DR.opts().autoInvite = false
	eq(DR.WouldDo("inv", "whisper").action, "lead", "the driver invites by hand")
	DR.opts().autoInvite = true
	DR.SetOpen(false)
	w:advance(1)
	eq(real(w, a, DR, "inv"), "ignore", "closed")
	eq(DR.WouldDo("inv", "whisper").action, "ignore", "closed, the line tester")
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
