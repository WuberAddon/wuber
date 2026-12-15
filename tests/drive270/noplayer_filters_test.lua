-- 2.7.0: two chat filters used to claim the game's "No player named X" line (Drive.Book's window sync and Drive.Team's crew
-- offers). Now every whisper of ours that the game may bounce is one claim (W.ExpectNotFound), and the one filter decision
-- (W.OwnNotFound) hides ONE line for each claim: neither side eats the other's line, and the player's own line stays.
-- Loaded by tests/run.lua with its helper table T (tests/drive270 is found by itself).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA, BEA = "Ana Smith", "Bea Jones"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function line(name) return ("No player named '%s' is currently playing."):format(name) end

local function shownNotFound(c)
	local n = 0
	for _, l in ipairs(c.chatShown) do
		if tostring(l.text):find("No player named", 1, true) then n = n + 1 end
	end
	return n
end

-- the crew of drive.book's tests: each window has the other as a crew member, marked as its own account, and they are grouped
local function crewSaved(me, names, captain)
	local crew, marks = {}, {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	for _, n in ipairs(names) do if n ~= me then marks[key(n)] = true end end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true,
		bookOwn = next(marks) and marks or nil } } }
end

-- Ana and Bea logged in and heard; then Bea logs off and Ana's group does not say so (as drive.book review 2)
local function crewGone()
	local names = { ANA, BEA }
	local w = T.newWorld()
	local cs = {}
	for i, name in ipairs(names) do
		cs[i] = w:addClient(name, { spot = "Undercity", class = "WARLOCK", saved = { Wuber = crewSaved(name, names, ANA) } })
	end
	w:group(names)
	w:advance(15)
	local ana, bea = cs[1], cs[2]
	w:advance(30)
	-- stub: Drive.Online answers whether the game's group shows a character online (true, false, or nil when it cannot tell);
	-- here it cannot tell, as in the minute after a logoff when the group has not said so yet; the fake group would say false at once
	ana.W.Drive.Online = function() return nil end
	w:logout(bea)
	return w, ana, ana.W.Drive
end

-- the BK whispers (the sync) that left for Bea
local function syncWhispers(w)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBERT" and e.from == ANA and e.target == BEA and e.text:match("^BK") then n = n + 1 end
	end
	return n
end

-- a note that the sync must tell Bea about; runs the clock in small steps until the sync's whisper has left
local function syncNow(w, DR)
	local before = syncWhispers(w)
	DR.SetNote("Rider One", "a note")
	for _ = 1, 40 do
		if syncWhispers(w) > before then return true end
		w:advance(0.25)
	end
	return false
end

test("no player named: the window sync's own line is hidden once; the player's own line about her right after stays", function()
	local w, ana, DR = crewGone()
	ok(syncNow(w, DR), "the sync whispered the window that left")
	w:advance(0.5) -- the game's answer comes back
	eq(shownNotFound(ana), 0, "the game's line about the sync whisper is hidden")
	ana:chatEvent("CHAT_MSG_SYSTEM", line(BEA))
	eq(shownNotFound(ana), 1, "the line for the player's own /w is shown (the sync's whisper had its one line already)")
	T.clean(w)
end)

test("no player named: a sync whisper and a crew offer to the same name: both lines hidden, the player's own line stays", function()
	local w, ana, DR = crewGone()
	ok(DR.OfferCrew(BEA), "the crew offer to the window that left goes out")
	ok(syncNow(w, DR), "the sync whispers her too, within a few seconds")
	w:advance(0.5)
	eq(shownNotFound(ana), 0, "the game's two lines (one for each whisper) are hidden, neither filter ate the other's")
	ana:chatEvent("CHAT_MSG_SYSTEM", line(BEA))
	eq(shownNotFound(ana), 1, "the player's own line is shown")
	ana:chatEvent("CHAT_MSG_SYSTEM", line(BEA))
	eq(shownNotFound(ana), 2, "and the next one too")
	T.clean(w)
end)

test("no player named: a line about another name is shown, and a long-past whisper hides nothing", function()
	local w, ana, DR = crewGone()
	ok(syncNow(w, DR))
	w:advance(0.5)
	ana:chatEvent("CHAT_MSG_SYSTEM", line("Zed Other"))
	eq(shownNotFound(ana), 1, "another name: shown")
	w:advance(30)
	ana:chatEvent("CHAT_MSG_SYSTEM", line(BEA))
	eq(shownNotFound(ana), 2, "long after the whisper: shown")
	T.clean(w)
end)

test("no player named: one claim hides one line; two claims two; an old claim none; every chat window answers the same", function()
	local w = T.newWorld()
	local ana = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK" })
	T.settle(w)
	local W = ana.W
	local k = W.Key(BEA)
	local f1, f2 = {}, {}
	ok(not W.OwnNotFound(f1, line(BEA)), "no claim: the line is not ours")
	W.ExpectNotFound(k, 5)
	ok(W.OwnNotFound(f1, line(BEA)), "one claim: the line is ours")
	ok(W.OwnNotFound(f2, line(BEA)), "the second chat window is told the same")
	ok(not W.OwnNotFound(f1, line(BEA)), "the next line (a new asking of the first window) is not ours: the claim is spent")
	W.ExpectNotFound(k, 5)
	W.ExpectNotFound(k, 5)
	ok(W.OwnNotFound(f1, line(BEA)), "two claims: the first line")
	ok(W.OwnNotFound(f1, line(BEA)), "the second line")
	ok(not W.OwnNotFound(f1, line(BEA)), "the third is not")
	W.ExpectNotFound(k, 5)
	w:advance(6)
	ok(not W.OwnNotFound(f1, line(BEA)), "a claim past its window hides nothing")
	W.ExpectNotFound(k, 5)
	ok(not W.OwnNotFound(f1, line("Zed Other")), "a claim is for its own name only")
	ok(not W.OwnNotFound(f1, "You are now AFK."), "other system lines are not ours")
	ok(not W.OwnNotFound(f1, nil), "nothing is not ours")
	ok(W.OwnNotFound(f1, line(BEA)), "the claim for her was still there")
	T.clean(w)
end)
