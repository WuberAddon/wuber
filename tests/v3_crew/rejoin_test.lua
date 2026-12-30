-- Version 3: a crew is the same on both windows. The captain lists a clicker exactly when the clicker's window names that captain,
-- also when a message of either could not arrive (logged out, reloaded, too late, several asked at once).
-- lua5.1 tests/run.lua "v3 crew rejoin"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL = T.ANA, T.BEA, T.CAL

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function open(w, name, saved, class) return w:addClient(name, { spot = "Orgrimmar", class = class or "WARLOCK", saved = saved }) end
local function apart()
	local w = T.newWorld()
	local a, b = open(w, ANA), open(w, BEA)
	T.settle(w)
	return w, a, b
end
-- the crew messages of one kind that left a window
local function team(w, kind, from, to)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBERT" and e.result == 0 and e.from == from and (not to or e.target == to) and e.text:match("^([^~]*)") == kind then n = n + 1 end
	end
	return n
end
local function cards(c)
	local seen = {}
	c.W.Listen("DRIVE_OFFER", function(from, service) seen[#seen + 1] = service end)
	return seen
end
local function alerts(c)
	local seen = {}
	c.W.Listen("DRIVE_ALERT", function(text, kind) seen[#seen + 1] = { text, kind } end)
	return seen
end
local function listed(cap, member) return cap.W.Drive.CrewEntry(member.W.myKey) ~= nil end
local function names(member, cap) return member.W.Drive.char().captain ~= "" and member.W.Drive.CaptainKey() == cap.W.myKey end
local function both(cap, member, want, why)
	eq(listed(cap, member), want, why .. ": the captain's list")
	eq(names(member, cap), want, why .. ": the clicker's window")
end
local function ask(w, cap, member, kind)
	ok(cap.W.Drive.OfferCrew(member.player.name, kind), "asked")
	w:advance(3)
end
local function join(w, cap, member)
	ask(w, cap, member)
	member.W.Drive.AnswerOffer(cap.player.name, true)
	w:advance(4)
	both(cap, member, true, "control: joined")
end

for _, how in ipairs({ "removed", "crew ended and made again" }) do
	test("v3 crew rejoin: a clicker who was logged out when " .. how .. " is in the crew again when the captain asks", function()
		local w, a, b = apart()
		local c = how ~= "removed" and open(w, CAL, nil, "MAGE") or nil
		join(w, a, b)
		local saved = w:logout(b)
		w:advance(5)
		if c then a.W.Drive.LeaveCrew() else a.W.Drive.RemoveCrew(BEA) end
		w:advance(5)
		if c then join(w, a, c) end
		b = open(w, BEA, saved)
		w:advance(90)
		ok(names(b, a), "control: her window was never told")
		local seen = cards(b)
		ask(w, a, b)
		w:advance(3)
		both(a, b, true, "asked again")
		eq(#seen, 0, "no second card: she said yes to this captain before")
		eq(a.W.Drive.offers[key(BEA)].state, "yes", "nobody waits for a Yes")
		eq(team(w, "TY", BEA, ANA), 2, "one yes for each ask")
		T.clean(w)
	end)
end

test("v3 crew rejoin: a raid pick of such a clicker makes them summon; one still in the crew gets no message at all", function()
	local w, a, b = apart()
	join(w, a, b)
	local to = team(w, "TO", ANA)
	local yes, why = a.W.Drive.OfferCrew(BEA, "raid")
	eq(yes, true) eq(why, "crew")
	w:advance(3)
	eq(team(w, "TO", ANA), to, "in the crew: nothing is sent, as before")
	a.W.Drive.RemoveSummoner(BEA)
	local saved = w:logout(b)
	a.W.Drive.RemoveCrew(BEA)
	w:advance(5)
	b = open(w, BEA, saved)
	w:advance(20)
	ask(w, a, b, "raid")
	w:advance(3)
	both(a, b, true, "raid pick")
	ok(("," .. table.concat(a.W.Char().summoners, ",") .. ","):find("," .. BEA .. ",", 1, true), "she is on the list of who summons")
	T.clean(w)
end)

test("v3 crew rejoin: only the saved captain is answered without a card, and not once blocked or hidden", function()
	local w, a, b = apart()
	local c = open(w, CAL)
	join(w, a, b)
	local seen = cards(b)
	ask(w, c, b)
	eq(#seen, 1, "another captain: a card")
	eq(team(w, "TY", BEA, CAL), 0, "and no answer before the click")
	both(a, b, true, "still Ana's")
	b.W.Drive.db.blocklist[key(ANA)] = { reason = "test" }
	a.W.Drive.DropCrewMember(key(BEA)) -- (her window hears nothing of it)
	local n = team(w, "TY", BEA, ANA)
	ask(w, a, b)
	w:advance(3)
	eq(team(w, "TY", BEA, ANA), n, "a blocked captain gets no answer")
	T.clean(w)
end)

test("v3 crew rejoin: taken out and asked again within the minute: a new card, not silence", function()
	for _, who in ipairs({ "captain removes", "captain ends the crew", "clicker leaves" }) do
		local w, a, b = apart()
		join(w, a, b)
		if who == "captain removes" then a.W.Drive.RemoveCrew(BEA)
		elseif who == "captain ends the crew" then a.W.Drive.LeaveCrew()
		else b.W.Drive.LeaveCrew() end
		w:advance(3)
		both(a, b, false, who)
		local seen = cards(b)
		ask(w, a, b)
		eq(#seen, 1, who .. ": the card is shown")
		eq(team(w, "TY", BEA, ANA), 1, who .. ": no yes without a click")
		b.W.Drive.AnswerOffer(ANA, true)
		w:advance(4)
		both(a, b, true, who .. ", then yes")
		T.clean(w)
	end
end)

test("v3 crew rejoin: a card without a yes still shows once a minute", function()
	local w, a, b = apart()
	local seen = cards(b)
	ask(w, a, b)
	ask(w, a, b)
	eq(#seen, 1, "asked twice")
	b.W.Drive.AnswerOffer(ANA, false)
	w:advance(2)
	ask(w, a, b)
	eq(#seen, 1, "said no and asked again at once: left in peace")
	w:advance(60)
	ask(w, a, b)
	eq(#seen, 2, "a minute later")
	T.clean(w)
end)

test("v3 crew rejoin: a yes the captain can't use any more takes the clicker's window out again", function()
	for _, how in ipairs({ "offer ran out", "offer taken back", "crew ended", "captain joined another crew" }) do
		local w, a, b = apart()
		local c = how == "captain joined another crew" and open(w, CAL) or nil
		if c then ask(w, c, a) end
		ask(w, a, b)
		if how == "offer ran out" then w:advance(301)
		elseif how == "offer taken back" then a.W.Drive.RemoveCrew(BEA)
		elseif how == "crew ended" then a.W.Drive.LeaveCrew()
		else a.W.Drive.AnswerOffer(CAL, true) end
		w:advance(3)
		b.W.Drive.AnswerOffer(ANA, true)
		w:advance(4)
		both(a, b, false, how)
		ok(b:said("you are no longer in Ana Smith's crew"), how .. ": and she is told")
		eq(team(w, "TL", ANA, BEA) > 0, true)
		if not c then
			ask(w, a, b)
			b.W.Drive.AnswerOffer(ANA, true)
			w:advance(4)
			both(a, b, true, how .. ", asked again")
		end
		T.clean(w)
	end
end)

test("v3 crew rejoin: a /reload of the captain between the question and the yes loses neither", function()
	local w, a, b = apart()
	ask(w, a, b)
	a = w:reload(a)
	w:advance(15)
	b.W.Drive.AnswerOffer(ANA, true)
	w:advance(4)
	both(a, b, true, "captain reloaded")
	ok(not b:said("you are no longer in Ana Smith's crew"), "and nobody puts her out")
	eq(team(w, "TL", ANA, BEA), 0)
	T.clean(w)
end)

test("v3 crew rejoin: a yes nobody asked for is answered at most once in ten seconds, and a member's never", function()
	local w, a, b = apart()
	for _ = 1, 9 do w:inject(BEA, "TY~1~L", "WHISPER", a, "WUBERT") w:advance(1) end
	eq(team(w, "TL", ANA, BEA), 1, "once")
	eq(#a.W.Drive.char().crew, 0, "and nobody joins by it")
	w:advance(10)
	join(w, a, b)
	a = w:reload(a) -- (the offer is forgotten, the member is not)
	w:advance(15)
	local n = team(w, "TL", ANA, BEA)
	w:inject(BEA, "TY~1~L", "WHISPER", a, "WUBERT")
	w:advance(3)
	eq(team(w, "TL", ANA, BEA), n, "a member stays")
	both(a, b, true, "still")
	T.clean(w)
end)

test("v3 crew rejoin: two windows that ask each other end with one captain", function()
	-- one after the other: Bea joins Ana, then Ana says yes to Bea's older card
	local w, a, b = apart()
	ask(w, a, b) ask(w, b, a)
	b.W.Drive.AnswerOffer(ANA, true)
	w:advance(4)
	both(a, b, true, "Bea said yes")
	a.W.Drive.AnswerOffer(BEA, true)
	w:advance(5)
	both(b, a, true, "Ana said yes later: Bea is the captain")
	eq(names(b, a), false, "and no longer the clicker")
	T.clean(w)
	-- each still lists the other from an evening when the other was logged out
	w, a, b = apart()
	a.W.Drive.SetCrewMember(BEA, "lock", true)
	b.W.Drive.SetCrewMember(ANA, "lock", true)
	ask(w, a, b)
	b.W.Drive.AnswerOffer(ANA, true)
	w:advance(5)
	both(a, b, true, "both had an old list")
	T.clean(w)
	-- both at the same moment
	w, a, b = apart()
	ask(w, a, b) ask(w, b, a)
	b.W.Drive.AnswerOffer(ANA, true)
	a.W.Drive.AnswerOffer(BEA, true)
	w:advance(6)
	both(a, b, true, "both said yes: the first by name is the captain")
	eq(names(a, b), false, "not each in the other's crew")
	T.clean(w)
end)

test("v3 crew rejoin: a clicker who left while the captain was logged out: Remove and a new ask bring them back", function()
	local w, a, b = apart()
	join(w, a, b)
	local saved = w:logout(a)
	w:advance(3)
	b.W.Drive.LeaveCrew()
	w:advance(5)
	a = open(w, ANA, saved)
	w:advance(30)
	a.W.Drive.RemoveCrew(BEA)
	w:advance(3)
	both(a, b, false, "removed")
	ask(w, a, b)
	b.W.Drive.AnswerOffer(ANA, true)
	w:advance(4)
	both(a, b, true, "asked and yes")
	T.clean(w)
end)

test("v3 crew rejoin: a yes to a full crew: the captain reads it, the clicker is told", function()
	local w, a, b = apart()
	local DR, said = a.W.Drive, alerts(a)
	ask(w, a, b)
	for i = 1, DR.CREW_MAX do DR.char().crew[i] = { name = "Full " .. string.char(64 + i) .. "xx", role = "helper", app = false } end
	b.W.Drive.AnswerOffer(ANA, true)
	w:advance(4)
	both(a, b, false, "full")
	eq(#said, 1, "said once")
	eq(said[1][1], "Crew is full (8 players)") eq(said[1][2], "warn")
	eq(team(w, "TL", ANA, BEA), 1)
	T.clean(w)
end)

test("v3 crew rejoin: removed and asked at once, with the messages in any order, ends the same on both windows", function()
	for seed = 1, 8 do
		local w, a, b = apart()
		join(w, a, b)
		w:reorderWhispers(seed, 0.9)
		a.W.Drive.RemoveCrew(BEA)
		ok(a.W.Drive.OfferCrew(BEA))
		w:advance(5)
		if b.W.Drive.pendingOffers[key(ANA)] then b.W.Drive.AnswerOffer(ANA, true) end
		w:advance(5)
		both(a, b, true, "seed " .. seed)
		T.clean(w)
	end
end)

test("v3 crew rejoin: six clickers asked in one go, all with the old crew saved, all come back", function()
	local w = T.newWorld()
	local a = open(w, ANA)
	local ALTS, cl = { "Moss Runner", "Moss Walker", "Moss Jumper", "Moss Diver", "Moss Climber", "Moss Skater" }, {}
	for i, n in ipairs(ALTS) do cl[i] = open(w, n, nil, i % 2 == 0 and "MAGE" or "WARLOCK") end
	T.settle(w)
	for _, n in ipairs(ALTS) do ok(a.W.Drive.OfferCrew(n)) end
	w:advance(8)
	for _, c in ipairs(cl) do c.W.Drive.AnswerOffer(ANA, true) end
	w:advance(40)
	for i, c in ipairs(cl) do both(a, c, true, ALTS[i]) end
	local saved = {}
	for i, c in ipairs(cl) do saved[i] = w:logout(c) end
	a.W.Drive.LeaveCrew()
	w:advance(15)
	for i, n in ipairs(ALTS) do cl[i] = open(w, n, saved[i], i % 2 == 0 and "MAGE" or "WARLOCK") end
	w:advance(30)
	for _, n in ipairs(ALTS) do ok(a.W.Drive.OfferCrew(n)) end
	w:advance(45)
	for i, c in ipairs(cl) do
		both(a, c, true, ALTS[i] .. " again")
		eq(#c.W.Drive.char().crew, 6, ALTS[i] .. " has the whole crew: the captain and five more")
	end
	T.clean(w)
end)
