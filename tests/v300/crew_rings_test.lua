-- 3.0.0: two windows that follow each other (an older Wuber saves such crews): both asked and both said yes, so one of them becomes the
-- captain by itself. Nothing else is settled by itself: not with a rider on the list, not with somebody blocked, hidden or never met, not
-- when a window follows somebody who follows somebody else. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local A, B, C, OLD, PAT, PAM = "Ana Smith", "Bea Jones", "Cal Brown", "Old Captain", "Pat One", "Pam Two"

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function captain(c) return c.W.Drive.char().captain end

-- o.saved: { [name] = { captain, { names on the list }, mates, more saved fields } }; o.lead: who leads the group; o.late: who logs in later
local function world(o)
	local w = H.NewWorld({ latency = 0.1 })
	w.helperEvents = false
	local cs, group = {}, {}
	local function login(n)
		local s = o.saved[n]
		local ch = { wizard = true, price = 10000, captain = s[1], crew = {} }
		for _, m in ipairs(s[2] or {}) do ch.crew[#ch.crew + 1] = { name = m, role = "lock", app = true } end
		for k, v in pairs(s[4] or {}) do ch[k] = v end
		cs[n] = w:addClient(n, { spot = "Undercity", class = "WARLOCK", shards = 20, crewRule = true, youDecide = true,
			saved = { Wuber = { coach = true, drive = s[3] and { mates = s[3] } or nil, chars = { [key(n)] = ch } } } })
	end
	for _, n in ipairs({ A, B, C }) do
		if o.saved[n] then
			if n ~= o.late then login(n) end
			group[#group + 1] = n
		end
	end
	for _, n in ipairs({ PAT, PAM }) do w:addBot(n, { spot = "Undercity", class = "ROGUE" }) group[#group + 1] = n end
	table.sort(group, function(x, y) if (x == (o.lead or A)) ~= (y == (o.lead or A)) then return x == (o.lead or A) end return x < y end)
	local sent = {}
	local real = w.sendAddon
	function w:sendAddon(client, prefix, text, chatType, target)
		if prefix == "WUBERT" then
			local kind = text:match("^%u+")
			sent[kind] = (sent[kind] or 0) + 1
			if o.heard then o.heard(w, client.player.name, kind, text) end
		end
		return real(self, client, prefix, text, chatType, target)
	end
	if not o.late then w:group(group) end
	return w, cs, sent, login, group
end

-- one crew: cap is the captain in every window and has all the others, linked
local function one(cs, cap, who, when)
	eq(captain(cs[cap]), "", when .. ": " .. cap .. " is the captain")
	for _, n in ipairs(who) do
		if n ~= cap then
			eq(captain(cs[n]), cap, when .. ": whom " .. n .. " follows")
			local m = cs[cap].W.Drive.CrewEntry(key(n))
			ok(m and m.app ~= false, when .. ": " .. n .. " is on the list")
			eq(cs[cap].W.Drive.Unlinked(key(n)), false, when .. ": " .. n .. " is linked")
		end
	end
end
local function unasked(cs, sent, when)
	eq(sent.TO, nil, when .. ": questions")
	for n, c in pairs(cs) do
		local f = rawget(c.env, "WuberCrewOffer")
		ok(not (f and f:IsVisible()), when .. ": no card at " .. n)
	end
end
-- a rider for each of them: every window may cast, and what one casts is offered to nobody else
local function rides(w, cs, cap, who)
	for _, n in ipairs({ PAT, PAM }) do cs[cap].W.Drive.AddPlainHelper(n) end
	cs[cap].W.Drive.SetOpen(true) w:advance(3)
	for i, by in ipairs(who) do
		local rider = ({ "Fay Miller", "Gus Hill", "Hal Ford" })[i]
		w:addBot(rider, { spot = "Orgrimmar", class = "PRIEST", money = 500000 })
		w:join(w:player(cap), w:player(rider)) w:advance(5)
		local want = "Summon " .. rider:match("^%a+")
		local function title(n) cs[n].W.Drive.Button.Refresh() return cs[n].W.Drive.Plan().title end
		for _, n in ipairs(who) do eq(title(n), want, n .. "'s button") end
		for _ = 1, 8 do
			if w.rituals and w.rituals[by] then break end
			local b = cs[by].env.WuberDriveButton
			if b and H.visible(b) then cs[by]:clickOn(b) end
			w:advance(0.8)
		end
		ok(w.rituals and w.rituals[by], by .. " casts")
		w:advance(1)
		for _, n in ipairs(who) do if n ~= by then ok(title(n) ~= want, n .. " is not offered " .. rider .. " any more: " .. title(n)) end end
		w:clickPortal(PAT) w:advance(0.4) w:clickPortal(PAM) w:advance(1.5)
		if w:player(rider).pendingSummon then w:answerSummon(rider, true) end
		w:advance(4)
		for _, n in ipairs(who) do ok(title(n) ~= want, "landed: " .. n .. ": " .. title(n)) end
		w:leave(rider) w:advance(3)
	end
end

-- as an older Wuber leaves them: both asked, both said yes, and the second Yes emptied that window's list
local function pair() return { [A] = { B, { B } }, [B] = { A, {} } } end

for _, o in ipairs({ { A, A }, { B, B }, { PAT, A } }) do
	test("crew rings: two windows follow each other and " .. o[1] .. " leads the group: " .. o[2] .. " is the captain in both, and both cast", function()
		local w, cs, sent = world({ saved = pair(), lead = o[1] })
		w:advance(8)
		one(cs, o[2], { A, B }, "after 8 s") unasked(cs, sent, "after 8 s")
		w:advance(60)
		one(cs, o[2], { A, B }, "a minute later") unasked(cs, sent, "a minute later")
		eq(sent.TL, nil, "nobody is told to go")
		rides(w, cs, o[2], { A, B })
		T.clean(w)
	end)
end

test("crew rings: the price and the settings the two drove with stay", function()
	local saved = pair()
	saved[A][4] = { price = 23400, crewOwn = { price = 10000 } }
	local w, cs = world({ saved = saved })
	w:advance(10)
	one(cs, A, { A, B }, "after 10 s")
	eq(cs[A].W.Drive.char().price, 23400) eq(cs[B].W.Drive.char().price, 23400, "the other window follows it")
	T.clean(w)
end)

for i = 1, 4 do
	test("crew rings: two windows follow each other, " .. ({ "a /reload of the one", "a /reload of the other", "both reload at once", "the leadership goes to the other one" })[i]
		.. " in the middle of it", function()
		for _, at in ipairs({ 0.4, 1.1, 1.6, 2.2 }) do
			local w, cs, sent = world({ saved = pair() })
			w:advance(at)
			if i == 1 or i == 3 then cs[A] = w:reload(cs[A], { gap = 2 }) end
			if i == 2 or i == 3 then cs[B] = w:reload(cs[B], { gap = 2 }) end
			if i == 4 then local g = w:player(A).group g.leader = B w:rosterChanged(g) end
			w:advance(30)
			one(cs, captain(cs[A]) == "" and A or B, { A, B }, "at " .. at) unasked(cs, sent, "at " .. at)
			T.clean(w)
		end
	end)
end

test("crew rings: both take themselves for the leader for a moment: two captains, each window has the button, and nobody changes again", function()
	local w, cs, sent = world({ saved = pair() })
	for _, n in ipairs({ A, B }) do
		local DR = cs[n].W.Drive
		DR.IsLeader = function() return true end
		DR.IsLeaderKey = function(k) return k == key(n) end
	end
	w:advance(12)
	for _ = 1, 90 do
		w:advance(1)
		eq(captain(cs[A]), "") eq(captain(cs[B]), "")
	end
	unasked(cs, sent, "by itself")
	eq(cs[A].W.Drive.MayAsk(key(B)), true, "Ana's button") eq(cs[B].W.Drive.MayAsk(key(A)), true, "Bea's button")
	cs[A].W.Drive.AskUnlinked() w:advance(2) cs[B].W.Drive.AnswerOffer(A, true) w:advance(5)
	one(cs, A, { A, B }, "one press and one Yes")
	T.clean(w)
end)

test("crew rings: the second window logs in half a minute later", function()
	local w, cs, sent, login, group = world({ saved = pair(), late = B })
	w:addBot("Zed Low", { spot = "Undercity", class = "ROGUE" })
	w:group({ A, PAT, PAM }) w:advance(30)
	eq(captain(cs[A]), B, "alone, Ana's window waits for Bea's")
	login(B) w:advance(1) w:group(group) w:advance(10)
	one(cs, A, { A, B }, "after 10 s") unasked(cs, sent, "after 10 s")
	T.clean(w)
end)

test("crew rings: both asked, and both click Yes in the same moment or shortly one after the other: one crew, no window is told to go", function()
	for _, gap in ipairs({ 0, 0.05, 0.3 }) do
		local w, cs, sent = world({ saved = { [A] = {}, [B] = {} } })
		w:advance(8)
		cs[A].W.Drive.OfferCrew(B) cs[B].W.Drive.OfferCrew(A) w:advance(2)
		cs[A].W.Drive.AnswerOffer(B, true)
		if gap > 0 then w:advance(gap) end
		cs[B].W.Drive.AnswerOffer(A, true)
		w:advance(15)
		one(cs, captain(cs[A]) == "" and A or B, { A, B }, gap .. " s between the two")
		if gap < 0.1 then eq(sent.TL, nil, "nobody is told to go") end
		T.clean(w)
	end
end)

-- Cal once said yes to Bea, who is in Ana's crew now. knows: who of Ana and Cal remembers the other from a crew
local function friends(knows)
	return { [A] = { nil, { B }, knows.ana and { [key(C)] = "mine" } }, [B] = { A, { A }, { [key(C)] = "mine" } }, [C] = { B, { B }, knows.cal and { [key(A)] = "seen" } } }
end
local function asked(c) local f = rawget(c.env, "WuberCrewOffer") return f ~= nil and f:IsVisible() and next(c.W.Drive.pendingOffers) ~= nil end

for _, o in ipairs({
	{ "and never was in Ana's", {} },
	{ "and only Cal knows Ana", { cal = true } },
	{ "and only Ana knows Cal", { ana = true } },
	{ "and both know each other", { ana = true, cal = true } },
	{ "and blocked Ana by hand", { ana = true, cal = true }, function(W) W.Drive.Blacklist(A, "rude") end },
	{ "and hid Ana", { ana = true, cal = true }, function(W) W.db.hidden = { [key(A)] = true } end },
}) do
	test("crew rings: Cal follows Bea from an old evening " .. o[1] .. ": he goes to no other captain, is asked nothing and is free", function()
		local w, cs, sent = world({ saved = friends(o[2]) })
		local own = cs[C].W.Drive.char().price
		if o[3] then o[3](cs[C].W) end
		for i = 1, 40 do
			w:advance(1)
			ok(captain(cs[C]) ~= A, i .. " s: not in Ana's crew") ok(not asked(cs[C]), i .. " s: no question")
		end
		eq(captain(cs[C]), "", "free") eq(cs[C].W.Drive.char().price, own, "his own price")
		one(cs, A, { A, B }, "Ana and Bea") eq(cs[A].W.Drive.CrewEntry(key(C)), nil, "not on Ana's list")
		T.clean(w)
	end)
end

test("crew rings: Cal follows Bea and stands on Ana's list: not linked, Ana's button asks him, and his Yes makes one crew", function()
	for _, late in ipairs({ false, true }) do
		local w, cs, sent, login, group = world({ saved = { [A] = { nil, { B, C } }, [B] = { A, { A, C } }, [C] = { B, { B, A } } }, late = late and C or nil })
		if late then w:group({ A, B, PAT, PAM }) w:advance(40) login(C) w:advance(1) w:group(group) end
		for i = 1, 40 do w:advance(1) ok(captain(cs[C]) ~= A, i .. " s: only his Yes") end
		unasked(cs, sent, "by itself")
		eq(cs[A].W.Drive.MayAsk(key(C)), true, "Ana's button") eq(cs[A].W.Drive.AskUnlinked(), 1, "asks him alone") w:advance(2)
		ok(asked(cs[C]), "the question") cs[C].W.Drive.AnswerOffer(A, true) w:advance(5)
		one(cs, A, { A, B, C }, "he said yes")
		if not late then rides(w, cs, A, { C, B, A }) end
		T.clean(w)
	end
end)

test("crew rings: a rider who once was in the crew of Ana's clicker stays a rider and pays, also when Ana knows them", function()
	for _, knows in ipairs({ {}, { ana = true, cal = true } }) do
		local w, cs, _, login = world({ saved = friends(knows), late = C })
		w:group({ A, B, PAT, PAM }) w:advance(10)
		local D = cs[A].W.Drive
		D.AddPlainHelper(PAT) D.AddPlainHelper(PAM) D.SetOpen(true) w:advance(3)
		login(C) w:move(C, "Orgrimmar") w:advance(2)
		w:botWhisper(C, cs[A], "summon to Undercity please") w:advance(1)
		ok(D.Find(C), "Ana heard him ask")
		w:join(w:player(A), w:player(C)) w:advance(1)
		for i = 1, 40 do
			w:advance(1)
			local c = D.Find(C)
			ok(c and D.Due(c) == 10000, i .. " s: on the list, and owes the fare")
			eq(D.CrewEntry(key(C)), nil, i .. " s: not in the crew")
		end
		D.Button.Refresh() eq(D.Plan().title, "Summon Cal", "Ana's button")
		eq(captain(cs[C]), "", "he is in no crew")
		T.clean(w)
	end
end)

test("crew rings: whom the captain took off the list does not come back with one of the crew", function()
	local w, cs = world({ saved = { [A] = { nil, { B }, { [key(C)] = "out" } }, [B] = { A, { A }, { [key(C)] = "mine" } }, [C] = { B, { B } } } })
	w:advance(30)
	eq(cs[A].W.Drive.CrewEntry(key(C)), nil) eq(captain(cs[C]), "", "Cal is told so")
	T.clean(w)
end)

test("crew rings: a rider on the list: the two windows stay as they are until the ride is over and the car is empty", function()
	for _, who in ipairs({ A, B }) do
		local saved = pair()
		saved[A][4], saved[B][4] = { drive = true }, { drive = true } -- (a /reload in the middle of the evening)
		local w, cs, sent = world({ saved = saved })
		w:addBot("Fay Miller", { spot = "Orgrimmar", class = "PRIEST", money = 500000 }) w:advance(0.2)
		w:botWhisper("Fay Miller", cs[who], "summon to Undercity please") w:advance(0.3)
		w:join(w:player(A), w:player("Fay Miller"))
		for i = 1, 60 do
			w:advance(1)
			ok(cs[who].W.Drive.Find("Fay Miller"), i .. " s: her row at " .. who)
			eq(captain(cs[A]), B, i .. " s: whom Ana follows") eq(captain(cs[B]), A, i .. " s: whom Bea follows")
		end
		unasked(cs, sent, "meanwhile") eq(sent.TL, nil, "nobody is told to go")
		for _, n in ipairs({ "Fay Miller", PAT, PAM }) do w:leave(n) end
		w:advance(40)
		for n, c in pairs(cs) do eq(next(c.W.Drive.customers), nil, "nobody on the list of " .. n) end
		one(cs, A, { A, B }, "the ride is over") unasked(cs, sent, "the ride is over")
		T.clean(w)
	end
end)

test("crew rings: both click Yes in no group and one of them has a rider in the car: one captain, and the rider and the fare stay", function()
	for _, who in ipairs({ A, B }) do
		local w, cs = world({ saved = { [A] = {}, [B] = {} } })
		w:leave(who == A and B or A)
		w:addBot("Fay Miller", { spot = "Orgrimmar", class = "PRIEST", money = 500000 }) w:advance(3)
		local D = cs[who].W.Drive
		for _, n in ipairs({ PAT, PAM }) do D.AddPlainHelper(n) end
		D.SetOpen(true) w:advance(2) w:join(w:player(who), w:player("Fay Miller")) w:advance(4)
		cs[A].W.Drive.OfferCrew(B) cs[B].W.Drive.OfferCrew(A) w:advance(2)
		cs[A].W.Drive.AnswerOffer(B, true) cs[B].W.Drive.AnswerOffer(A, true)
		for i = 1, 20 do
			w:advance(1)
			local c = D.Find("Fay Miller")
			ok(D.IsOpen() and c and D.Due(c) == 10000, i .. " s: in the car, and owes the fare")
		end
		local free = captain(cs[A]) == "" and A or B
		eq(captain(cs[free]), "") eq(captain(cs[free == A and B or A]), free, "one captain")
		T.clean(w)
	end
end)

test("crew rings: one of the two blocked or hid the other: the two windows stay as they are", function()
	for i, do_ in ipairs({
		function(cs) cs[A].W.Drive.db.blocklist[key(B)] = { reason = "rude", at = "2026-12-01", hand = true } end,
		function(cs) cs[B].W.Drive.db.blocklist[key(A)] = { reason = "rude", at = "2026-12-01", hand = true } end,
		function(cs) cs[A].W.db.hidden = { [key(B)] = true } end, function(cs) cs[B].W.db.hidden = { [key(A)] = true } end,
	}) do
		local w, cs, sent = world({ saved = pair() })
		do_(cs)
		for s = 1, 60 do
			w:advance(1)
			ok(captain(cs[A]) == B and captain(cs[B]) == A, "way " .. i .. ", " .. s .. " s: as before")
		end
		unasked(cs, sent, "way " .. i)
		T.clean(w)
	end
end)

test("crew rings: a window became the captain by itself: within ten minutes it does not do so a second time", function()
	local w, cs = world({ saved = pair() })
	w:advance(10)
	one(cs, A, { A, B }, "after 10 s")
	local ch = cs[A].W.Drive.char()
	ch.captain, ch.crew = B, {}
	cs[B].W.Drive.char().captain = A
	w:advance(300)
	eq(captain(cs[A]), B, "five minutes later")
	w:advance(330)
	one(cs, A, { A, B }, "after ten minutes")
	T.clean(w)
end)

test("crew rings: three windows in a ring: no window goes to another captain, nobody is asked, and it comes to rest", function()
	for _, lead in ipairs({ A, B, C }) do
		local saved = { [A] = { B, { B } }, [B] = { C, { C } }, [C] = { A, { A } } }
		local w, cs, sent = world({ saved = saved, lead = lead })
		for i = 1, 30 do
			w:advance(1)
			for n, c in pairs(cs) do ok(captain(c) == "" or captain(c) == saved[n][1], i .. " s: whom " .. n .. " follows") end
		end
		local was = captain(cs[A]) .. "," .. captain(cs[B]) .. "," .. captain(cs[C])
		w:advance(60)
		eq(captain(cs[A]) .. "," .. captain(cs[B]) .. "," .. captain(cs[C]), was, "a minute later")
		unasked(cs, sent, "by itself")
		T.clean(w)
	end
end)

-- Ana's captain is away, and Bea follows Ana. do_(world, clients) is what Ana's player does then; the captain comes after it and still has
-- Ana on the list
local function comesLater(do_)
	local w, cs, sent = world({ saved = { [A] = { OLD, { OLD, B }, nil, { price = 23400, crewOwn = { price = 15000 } } }, [B] = { A, { A } } } })
	w:advance(30)
	eq(captain(cs[A]), OLD, "Ana waits for him: she did not leave")
	do_(w, cs)
	cs[OLD] = w:addClient(OLD, { spot = "Undercity", class = "WARLOCK", shards = 20, crewRule = true, youDecide = true,
		saved = { Wuber = { coach = true, chars = { [key(OLD)] = { wizard = true, price = 90000, crew = { { name = A, role = "lock", app = true } } } } } } })
	w:advance(1) w:join(w:player(A), w:player(OLD)) w:advance(25)
	return w, cs, sent
end

test("crew rings: Ana's captain is away and Bea follows Ana: Ana stays in his crew, and is in it when he comes", function()
	local w, cs, sent = comesLater(function() end)
	one(cs, OLD, { OLD, A }, "he is here") eq(captain(cs[B]), "", "Bea is free") unasked(cs, sent, "by itself")
	T.clean(w)
end)

test("crew rings: Ana's player drives by herself since: nobody takes her car, her clicker or her rider when the captain of before comes", function()
	for i, more in ipairs({ function() end, function(w, a) a.W.Drive.RemoveCrew(PAM) w:advance(1) end }) do
		local w, cs = comesLater(function(w, cs)
			local D = cs[A].W.Drive
			D.LeaveCrew() w:advance(1)
			D.OfferCrew(B) w:advance(2) cs[B].W.Drive.AnswerOffer(A, true) w:advance(3)
			for _, n in ipairs({ PAT, PAM }) do D.AddPlainHelper(n) end
			D.SetOpen(true) w:advance(3)
			w:addBot("Fay Miller", { spot = "Orgrimmar", class = "PRIEST", money = 500000 })
			w:join(w:player(A), w:player("Fay Miller")) w:advance(5)
			more(w, cs[A])
		end)
		one(cs, A, { A, B }, "way " .. i)
		eq(cs[A].W.Drive.char().price, 15000, "her own price") ok(cs[A].W.Drive.IsOpen(), "her car is open") cs[A].W.Drive.Button.Refresh()
		eq(cs[A].W.Drive.Plan().title, "Summon Fay", "her button")
		T.clean(w)
	end
end)

-- An older window (a bot that says what such a window says): it does not become the captain by itself, whoever leads. ver: its Wuber;
-- follows: whom its hello names; from: the second from which on it answers a hello that asks for the crew's settings, answers: with this.
-- each(a, i, w): looked at every second. with: who else is in the group (nobody)
local function older(ver, follows, answers, from, each, with)
	local a, now = nil, 0
	local function say(text) if a then a.W.Drive.OnTeamAddon("WUBERT", text, "PARTY", B) end end
	local function hello() say("HI~1~" .. ver .. "~20~1~0~0~L~WARLOCK~Undercity~1458~~~1" .. (follows and "~" .. follows or "")) end
	local w, cs, sent, login = world({ saved = { [A] = { B, { B } } }, late = A, heard = function(w, who, kind, text)
		if who == A and kind == "HI" and text:match("^HI~[^~]*~[^~]*~[^~]*~[^~]*~1") then
			w:after(0.7, function() hello() if answers and now >= (from or 0) then say(answers) end end)
		end
	end })
	w:addBot(B, { spot = "Undercity", class = "WARLOCK" })
	login(A) w:advance(1) w:group({ B, A, unpack(with or {}) })
	a = cs[A]
	for i = 1, 150 do
		now = i
		if i % 15 == 3 then hello() if answers and i >= (from or 0) then say(answers) end end
		w:advance(1)
		if each then each(a, i, w) end
	end
	return w, a, sent
end

test("crew rings: a window on 2.9.15 that follows Ana and leads the group: Ana is the captain, the other one stays as it is", function()
	local changes, was = 0, B
	local w, a, sent = older("2.9.15", A, nil, nil, function(a, i)
		if captain(a) ~= was then was, changes = captain(a), changes + 1 end
		if i == 25 then eq(was, "", "within 25 s") end
	end)
	eq(captain(a), "") eq(changes, 1, "once") eq(a.W.Drive.Unlinked(key(B)), false, "Bea is linked") ok(a.W.Drive.CrewEntry(key(B)), "and on the list")
	eq(sent.TO, nil, "questions") eq(sent.TL, nil)
	T.clean(w)
end)

test("crew rings: a window on 2.9.15 that follows Ana, and somebody else in the group: Bea may have them in her car, so all stays as it is", function()
	local w, a = older("2.9.15", A, nil, nil, function(a, i, w)
		if i <= 90 then eq(captain(a), B, i .. " s: whom Ana follows") end
		if i == 90 then w:leave(PAT) end
		if i == 115 then eq(captain(a), "", "nobody else is there any more") end
	end, { PAT })
	T.clean(w)
	w, a = older("2.9.15", A, nil, nil, function(a, i)
		if i == 1 then a.W.Drive.SetCrewMember(PAT, "helper", false) a.W.Drive.SetCrewMember(PAM, "helper", false) end
	end, { PAT, PAM })
	eq(captain(a), "", "a clicker on the list is no rider")
	T.clean(w)
end)

test("crew rings: a window on 3.0.0 that follows Ana and does not say that it may settle: all stays as it is", function()
	local w, a, sent = older("3.0.0", A, nil, nil, function(a, i) eq(captain(a), B, i .. " s: whom Ana follows") end)
	eq(sent.TO, nil, "questions") eq(sent.TL, nil)
	T.clean(w)
end)

test("crew rings: both asked and both said yes, and the other window is older: one captain within seconds, or none while somebody else is there", function()
	for i, with in ipairs({ {}, { PAT, PAM }, { PAT, PAM } }) do
		local w, cs, sent = world({ saved = { [A] = {} }, late = A })
		w:addBot(B, { spot = "Undercity", class = "WARLOCK" })
		cs[A] = w:addClient(A, { spot = "Undercity", class = "WARLOCK", shards = 20, crewRule = true, youDecide = true, saved = { Wuber = { coach = true, chars = { [key(A)] = { wizard = true, price = 10000 } } } } })
		w:advance(1) w:group({ B, A, unpack(with) }) w:advance(5)
		local DR = cs[A].W.Drive
		DR.OnTeamAddon("WUBERT", "HI~1~2.9.14~20~1~0~0~L~WARLOCK~Undercity~1458~~~1", "PARTY", B)
		DR.OfferCrew(B) DR.OnTeamAddon("WUBERT", "TO~1~", "WHISPER", B) w:advance(1)
		DR.AnswerOffer(B, true) eq(captain(cs[A]), B)
		DR.OnTeamAddon("WUBERT", "TY~1~L", "WHISPER", B)
		if i == 3 then w:advance(0.5) DR.OnTeamAddon("WUBERT", "TL~1", "WHISPER", B) end -- (what 2.9.15 answers to Ana's Yes)
		w:advance(10)
		if i == 1 then
			eq(captain(cs[A]), "") ok(DR.CrewEntry(key(B)), "Bea is on the list") eq(sent.TL, nil, "nobody is told to go")
		else
			ok(captain(cs[A]) == B or not DR.CrewEntry(key(B)), "Ana is not Bea's captain") eq(sent.TL, 1, "Bea is told so")
		end
		T.clean(w)
	end
end)

test("crew rings: a captain on 2.9.14 whose settings and list come late, or never: Ana stays in that crew all the time", function()
	for _, from in ipairs({ 0, 20, 40, 999 }) do
		local w, a, sent = older("2.9.14", nil, "CRW~1~" .. B .. ":L," .. A .. ":L", from, function(a, i)
			eq(captain(a), B, "list from second " .. from .. " on, " .. i .. " s: whom Ana follows")
		end)
		eq(sent.TO, nil, "questions") eq(sent.TL, nil)
		T.clean(w)
	end
end)
