-- 3.0.4: whoever the game refuses Wuber's channel names is told nothing red. The driver still holds other channels, is found by whispers and is
-- on the lists that others pass on; the old warning ("You're not on the riders' channel. Log out ...") was wrong, and logging out cost them more.
-- "Riders can still find you" only with proof, else the neutral line of a driver nobody has heard yet. The bug report keeps the whole truth.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local ok, eq, test = T.ok, T.eq, T.test

local NONE = {}
local GOOD = {
	open = true, listed = true, bstate = "open", seats = 3, price = 10000, maxGroup = 5, groupSize = 2, canInvite = true,
	age = 600, live = "WuberRideH", speaking = "WuberRideH", joinedLive = true, joinedAny = true,
	echoLive = true, echoOn = "WuberRideH", othersLive = 60,
}
local OUT = { refused = true, joinedLive = false, joinedAny = false, echoLive = false, echoOn = NONE, othersLive = NONE }
local function with(...)
	local f = {}
	for _, from in ipairs({ GOOD, ... }) do for k, v in pairs(from) do if v == NONE then f[k] = nil else f[k] = v end end end
	return f
end
local FOUND, CHECKING = "Riders can still find you", "Checking if riders can see you\226\128\166"
local function driver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return w, a, a.W, a.W.Driver
end
-- nothing red or amber in it, nothing to fix, and no advice that does not help
local function calm(s, what)
	ok(s ~= nil, what .. ": there is an answer")
	ok(s.level == "ok" or s.level == "check", what .. ": " .. s.level .. " " .. s.key)
	for _, r in ipairs(s.rows) do ok(r.level == "ok" or r.level == "check", what .. ": the check " .. r.key .. " is " .. r.level) end
	for _, words in ipairs({ s.line, s.todo or "", s.then_ or "" }) do
		ok(not words:lower():find("log out", 1, true) and not words:find("/join", 1, true) and not words:gsub("channel yet", ""):find("not on the riders' channel", 1, true)
			and not words:find("getting through", 1, true), what .. ": " .. words)
	end
end

test("304 no red box: a refused driver is calm whatever else the channel says, and never green without proof", function()
	local w, _, _, D = driver()
	local n = 0
	for _, a in ipairs({ {}, { live = NONE }, { joinedLive = true, doubt = true }, { joinedLive = true, doubt = true, limit = true }, { doubt = true } }) do
		for _, b in ipairs({ {}, { pending = true }, { combat = true }, { resting = true, restLeft = 40 }, { paused24 = true, pauseHours = 9 } }) do
			for _, c in ipairs({ {}, { age = 20 }, { rider = 5000 }, { stop = 5000 }, { whisper = 5000 }, { others = { age = 20, name = "WuberNet" } } }) do
				local s = D.ReachState(1000, with(OUT, a, b, c))
				calm(s, "mix " .. n)
				eq(s.level, "check", "no proof, no tick")
				eq(s.line, CHECKING, "the words that were there already")
				n = n + 1
			end
		end
	end
	eq(n, 5 * 5 * 6)
	T.clean(w)
end)

test("304 no red box: a rider who asked lately, an own message back on another channel, or a driver's whisper is the proof", function()
	local w, _, _, D = driver()
	for what, more in pairs({ rider = { rider = 40 }, stop = { stop = 300 }, whisper = { whisper = 100 } }) do
		local s = D.ReachState(1000, with(OUT, more))
		calm(s, what)
		eq(s.level, "ok", what)
		eq(s.line, FOUND, what)
		eq(D.ReachState(1000, with(OUT, more, { live = NONE })).line, FOUND, what .. ", no name to speak on")
	end
	-- (the page of a driver whose channel works is what it was)
	eq(D.ReachState(1000, with({ refused = true })).line, "Riders can see you", "one name refused them, the next one works")
	eq(D.ReachState(1000, with({ othersLive = NONE, stop = 10, whisper = 10 })).key, "noproof", "not refused: the old rule")
	T.clean(w)
end)

test("304 no red box: what a driver can really mend is still said, first and in its colour", function()
	local w, _, _, D = driver()
	for _, x in ipairs({
		{ "limit", "bad", { limit = true, pending = true } }, { "full", "bad", { seats = 0, bstate = "busy", groupSize = 5 } },
		{ "nolist", "bad", { listed = false, crew = true, seats = NONE } }, { "paused", "warn", { bstate = "paused", auto = "away" } },
		{ "busy", "warn", { bstate = "busy", parked = true } }, { "type", "warn", { saidType = "US PvE", myType = "US PvP" } },
	}) do
		local s = D.ReachState(1000, with(OUT, x[3], { rider = 40 }))
		eq(s.key, x[1]) eq(s.level, x[2], x[1])
		eq(s.more, 0, x[1] .. ": and nothing about the channel behind it")
		eq(s.then_, nil, x[1])
	end
	eq(D.ReachState(1000, with(OUT, { refused = NONE })).key, "notjoined", "off the channel for another reason: as before")
	eq(D.ReachState(1000, with({ echoLive = false, doubt = true })).key, "echo", "messages that do not come back, nobody refused: as before")
	T.clean(w)
end)

test("304 no red box: the row, the sheet and the driving window of a refused driver", function()
	if not T.HAVE_UI then return end
	local w, a, W, D = driver()
	local Reach, says = W.Mod("UI.Driver.Reach"), with(OUT)
	D.ReachFacts = function() return says end
	W.Drive.IsOpen = function() return true end
	for _, x in ipairs({ { nil, "check", CHECKING }, { 40, "ok", FOUND } }) do
		says = with(OUT, { rider = x[1] })
		for _, waiting in ipairs({ false, true }) do
			W.Drive.Sorted = function() return waiting and { { name = "Dan Rider", key = "dan rider", state = "joined" } } or {} end
			local d = Reach.Data({ view = waiting and "mark" or "row" })
			eq(d.level, x[2]) eq(d.title, x[3])
			local mini = W.Mod("UI.Driver.Mini").Data({ view = "mini" })
			eq(mini and mini.note, nil, "the driving window says nothing")
		end
		local sheet = Reach.Data({ view = "sheet" })
		eq(sheet.fix, nil, "nothing to fix") eq(sheet.fixTitle, nil) eq(sheet.next, nil)
		eq(#sheet.rows, 6)
		for _, r in ipairs(sheet.rows) do ok(r.tone ~= "warn" and r.tone ~= "caution", r.title .. ": " .. tostring(r.tone)) end
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The game as it is (tests/net/channel_stuck_300_test.lua): a name that refused the player stays in the list
---------------------------------------------------------------------------
-- dead: so many names of the walk refuse them; stops: the hundreds of names beside it do too
local function refusedIn(who, dead, stops)
	local w = T.newWorld({ seed = 1, frameStep = 0.5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	w.numberEarly, w.refusedStays, w.refusedAgain = true, true, false
	local me = who == "driver" and T.ANITA or T.TESTCHAR
	local c = w:addClient(me, { spot = "Ratchet", class = who == "driver" and "WARLOCK" or nil })
	local function mine(o) return o.player.name == me end
	for i = 1, dead do w:disableChannel(c.W.Mod("Net.Channels").Name(i), mine) end
	if stops then
		local S = c.W.Mod("Net.ChannelSpread")
		for i = 1, S.K.RINGS[#S.K.RINGS] do w:disableChannel(S.Name(i), mine) end
	end
	w:advance(40)
	return w, c
end
local BAD = { "log out", "won't let you", "fix first", "/join", "not on the riders' channel", "isn't on its channel", "getting through" }
local function silent(c, what)
	for where, list in pairs({ window = c:visibleTexts(), chat = c.chatLines }) do
		for _, line in ipairs(list) do
			for _, bad in ipairs(BAD) do ok(not tostring(line):lower():gsub("channel yet", ""):find(bad, 1, true), what .. ", in the " .. where .. ": " .. tostring(line)) end
		end
	end
end

for _, dead in ipairs({ 1, 3, 5, 12 }) do
	test("304 no red box: a driver whom " .. dead .. " names refuse, second by second", function()
		local w, a = refusedIn("driver", dead)
		local D, seen = a.W.Driver, {}
		T.goOnline(a)
		if T.HAVE_UI then a.W.UI.Toggle(true) a.W.UI.SelectTab("Drive") end
		for s = 1, 420 do
			w:advance(1)
			local r = D.ReachState(a.W.Now(), D.ReachFacts())
			calm(r, "second " .. s)
			seen[r.key] = true
			if s % 5 == 0 then silent(a, "second " .. s) end
		end
		if dead == 12 then
			eq(a.W.OnNetwork(), false, "the scene: in no name")
			eq((a.W.ChannelNote()), nil, "no line") eq(select(2, a.W.ChannelNote()), "refused", "and who asks for the reason hears it")
			ok(seen.found, "their own messages come back on the other channels")
		end
		T.clean(w)
	end)
end

test("304 no red box: refused everywhere, a driver is told that riders find them only after one asked", function()
	local w, a = refusedIn("driver", 12, true)
	local D = a.W.Driver
	T.goOnline(a)
	for s = 1, 300 do
		w:advance(1)
		local r = D.ReachState(a.W.Now(), D.ReachFacts())
		calm(r, "second " .. s)
		eq(r.level, "check", "second " .. s .. ": no proof, no tick")
	end
	a.W.net.riderAskAt = a.W.Now()
	eq(D.ReachState(a.W.Now(), D.ReachFacts()).line, FOUND)
	w:advance(920)
	calm(D.ReachState(a.W.Now(), D.ReachFacts()), "a quarter of an hour later")
	eq(D.ReachState(a.W.Now(), D.ReachFacts()).level, "check", "the proof is old")
	T.clean(w)
end)

test("304 no red box: a rider whom every name refuses reads that Wuber is searching, and nothing about channels", function()
	if not T.HAVE_UI then return end
	local w, r = refusedIn("rider", 12)
	r.W.UI.Toggle(true)
	for s = 1, 60 do
		w:advance(5)
		silent(r, s * 5 .. " s")
		for _, line in ipairs(r:visibleTexts()) do ok(not line:find("No drivers online", 1, true), s * 5 .. " s: more than Wuber knows: " .. line) end
	end
	eq(r.W.OnNetwork(), false, "the scene: in no name")
	ok(table.concat(r:visibleTexts(), "\n"):find("Searching...", 1, true), "what Wuber does")
	T.clean(w)
end)

test("304 no red box: the bug report still tells who was refused, and sends nobody to the character screen for it", function()
	if not T.HAVE_UI then return end
	for _, dead in ipairs({ 5, 12 }) do
		local w, a = refusedIn("driver", dead)
		T.goOnline(a)
		w:advance(240)
		local text = a.W.Mod("UI.BugText").text()
		if dead == 12 then ok(text:find("the game did not let this player into Wuber's channel", 1, true), "the verdict") end
		ok(text:lower():find("refused", 1, true), "the facts")
		ok(not text:lower():find("log out", 1, true), "no advice to log out")
		T.clean(w)
	end
end)
