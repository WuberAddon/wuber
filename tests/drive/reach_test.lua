-- "Can riders see you?": the pure state behind the Drive tab's row and its check sheet.
-- Loaded by tests/run.lua with its helper table T. D.ReachState(now, facts) decides from a facts table (D.ReachFacts reads it
-- from the game); first match wins: not listed, paused, Group full, busy, rest / 24 h pause, channel, echo, realm type,
-- checking, ok. GREEN ONLY WITH PROOF: the driver's own echo on the faction channel within 10 min AND (another Wuber heard on that
-- channel within 5 min OR a rider asked within 15 min). Unsure is "check", never green.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20 -- (the name walk, as in game)
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return w, a, a.W, a.W.Driver
end

local NONE = {} -- "no value" in a facts override (a nil in a table constructor changes nothing)

-- an Open driver whose channel works and whom someone has heard: every row green
local function good(o)
	local f = {
		open = true, listed = true, bstate = "open", seats = 3, price = 10000, maxGroup = 5, groupSize = 2,
		manual = false, auto = nil, canInvite = true, parked = false, lastRide = false,
		age = 600, live = "WuberRideH", speaking = "WuberRideH", joinedLive = true, joinedAny = true,
		echoLive = true, echoAge = 100, echoOn = "WuberRideH", limit = false, combat = false, pending = false,
		paused24 = false, pauseHours = 0, resting = false, restLeft = 0, doubt = false,
		othersLive = 60, others = nil, rider = nil, most = nil,
	}
	for k, v in pairs(o or {}) do if v == NONE then f[k] = nil else f[k] = v end end
	return f
end

local function rowOf(s, key)
	for _, r in ipairs(s.rows) do if r.key == key then return r end end
end

test("reach: the 17 Dec case is a plain warning, never a green tick (seats 0, faction channel not joined, WuberNet only)", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ seats = 0, bstate = "busy", maxGroup = 5, groupSize = 5, joinedLive = false,
		speaking = "WuberNet", echoLive = false, echoOn = "WuberNet", othersLive = NONE, others = { age = 120, name = "WuberNet" } }))
	eq(s.level, "bad", "red")
	eq(s.key, "full", "Group full comes first")
	ok(s.more >= 1, "the channel is a second problem: " .. tostring(s.more))
	eq(rowOf(s, "channel").level, "bad", "the channel row is bad")
	eq(rowOf(s, "seats").level, "bad", "the seats row is bad")
	ok(s.line:find("Group full", 1, true), "its words: " .. tostring(s.line))
	ok(s.todo:find("5 of 5", 1, true), "what to do: " .. tostring(s.todo))
	ok(s.then_ and s.then_:find("/join WuberRideH", 1, true), "then: the /join: " .. tostring(s.then_))
	T.clean(w)
end)

test("reach: the same case with seats fine says the driver is not on the riders' channel (red, /join names the faction name)", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ joinedLive = false, speaking = "WuberNet", echoLive = false, echoOn = "WuberNet",
		othersLive = NONE, others = { age = 120, name = "WuberNet" }, age = 900 }))
	eq(s.level, "bad", "red")
	eq(s.key, "notjoined", "not on the riders' channel")
	eq(s.line, "You're not on the riders' channel", "the line")
	eq(s.todo, "Type /join WuberRideH", "the fix")
	eq(s.more, 0, "one problem")
	ok(s.level ~= "ok", "never a tick")
	T.clean(w)
end)

test("reach: echo alone is only 'check' (no other Wuber heard, no rider asked)", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ othersLive = NONE, rider = NONE, age = 7 * 60 }))
	eq(s.level, "check", "not green")
	eq(s.key, "noproof", "no proof yet")
	ok(s.line:find("Can't tell yet: no other Wuber heard for 7 min", 1, true), "the words: " .. tostring(s.line))
	ok(s.todo:find("Quiet times are normal", 1, true), "the caption: " .. tostring(s.todo))
	T.clean(w)
end)

test("reach: WuberNet echoes and WuberNet voices never make it green", function()
	local w, a, W, D = driver()
	-- the driver speaks on WuberNet (no faction name known, or not joined): the driver's echo and the others are all on WuberNet
	local s = D.ReachState(1000, good({ live = NONE, speaking = "WuberNet", joinedLive = false, echoLive = false, echoOn = "WuberNet",
		othersLive = NONE, others = { age = 30, name = "WuberNet" }, rider = NONE }))
	ok(s.level ~= "ok", "no tick without a faction channel: " .. s.level)
	local s2 = D.ReachState(1000, good({ joinedLive = false, echoLive = false, echoOn = "WuberNet", othersLive = NONE,
		others = { age = 30, name = "WuberNet" }, rider = 20, age = 900 }))
	ok(s2.level ~= "ok", "a rider asking does not turn a channel the driver is not on green: " .. s2.level)
	T.clean(w)
end)

test("reach: green with the driver's echo and another Wuber on the channel within 5 minutes", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ othersLive = 4 * 60 + 59 }))
	eq(s.level, "ok", "green")
	eq(s.line, "Riders can see you", "the line")
	eq(s.todo, "Riders see: Open · 3 seats · 1g", "what riders see: " .. tostring(s.todo))
	eq(s.more, 0, "no more")
	local s2 = D.ReachState(1000, good({ othersLive = 5 * 60 + 1 }))
	eq(s2.level, "check", "six minutes is not proof")
	T.clean(w)
end)

test("reach: green with the driver's echo and a rider who asked within 15 minutes", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ othersLive = NONE, rider = 14 * 60 }))
	eq(s.level, "ok", "green")
	local s2 = D.ReachState(1000, good({ othersLive = NONE, rider = 16 * 60 }))
	eq(s2.level, "check", "sixteen minutes is not proof")
	local s3 = D.ReachState(1000, good({ othersLive = 30, echoLive = false, echoAge = NONE }))
	ok(s3.level ~= "ok", "others heard but no echo of the driver's own: never green")
	T.clean(w)
end)

test("reach: the first 90 seconds after Open are 'check', even with every proof", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ age = 89 }))
	eq(s.level, "check", "checking")
	eq(s.key, "joining", "key")
	eq(s.line, "Checking if riders can see you…", "line")
	eq(s.todo, "Wuber is joining its channel. This takes about 30 s.", "caption")
	eq(D.ReachState(1000, good({ age = 91 })).level, "ok", "after 90 s the proof counts")
	T.clean(w)
end)

test("reach: a join on its way is 'check' with the rejoin text; a fight holds it: the fight text", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ joinedLive = false, echoLive = false, pending = true }))
	eq(s.level, "check", "check")
	eq(s.line, "You're not on the riders' channel yet", "line")
	eq(s.todo, "Wuber is rejoining WuberRideH: wait 30 s.", "rejoin text")
	local c = D.ReachState(1000, good({ joinedLive = false, echoLive = false, pending = true, combat = true }))
	eq(c.level, "check", "check in a fight")
	eq(c.todo, "Wuber joins WuberRideH when this fight ends.", "fight text")
	T.clean(w)
end)

test("reach: the chat channel list full is red with the too-many-channels text", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ joinedLive = false, echoLive = false, limit = true }))
	eq(s.level, "bad", "red")
	eq(s.line, "You're not on the riders' channel", "line")
	eq(s.todo, "Your chat has too many channels. Leave one, and Wuber joins WuberRideH by itself.", "text")
	T.clean(w)
end)

test("reach: resting after an outage and the 24 h pause are amber", function()
	local w, a, W, D = driver()
	local r = D.ReachState(1000, good({ resting = true, restLeft = 40, echoLive = false }))
	eq(r.level, "warn", "rest is amber")
	eq(r.line, "Wuber's channel isn't answering", "line")
	eq(r.todo, "Trying again in 40 s. Riders who already know you can still book you.", "text")
	local p = D.ReachState(1000, good({ paused24 = true, pauseHours = 9, joinedLive = false, echoLive = false }))
	eq(p.level, "warn", "the pause is amber")
	eq(p.line, "Wuber's channel is resting here for 9 h", "line")
	eq(p.todo, "Riders who already know you can still book you by whisper.", "text")
	T.clean(w)
end)

test("reach: messages that do not come back (a doubt running) are red with the next-name text", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ echoLive = false, echoAge = NONE, doubt = true }))
	eq(s.level, "bad", "red")
	eq(s.line, "Your messages aren't getting through", "line")
	eq(s.todo, "Wuber is trying the next channel name: wait about 1 min.", "text")
	local q = D.ReachState(1000, good({ echoLive = false, echoAge = NONE, doubt = false }))
	eq(q.level, "check", "no echo and no doubt yet: unsure is check")
	T.clean(w)
end)

-- 2.9.16: another name that more voices name is a fact for the reports, not a line on the driver's page
test("reach: most riders on another name: the page keeps to what it knows of the driver's own channel", function()
	local w, a, W, D = driver()
	local most = { name = "WuberLiftH", place = 2 }
	local s = D.ReachState(1000, good({ most = most }))
	eq(s.level, "ok", "green, with its proof")
	eq(s.line, "Riders can see you", "line")
	eq(s.more, 0, "no second problem")
	local n = D.ReachState(1000, good({ most = most, othersLive = NONE, age = 7 * 60 }))
	eq(n.level, "check", "no proof: never green")
	eq(n.line, "Can't tell yet: no other Wuber heard for 7 min", "line")
	eq(n.todo, "Your channel works. Quiet times are normal: riders who come online will see you.", "text")
	eq(n.more, 0, "no second problem")
	T.clean(w)
end)

test("reach: on the other name than most riders: no countdown, with a time and without one", function()
	local w, a, W, D = driver()
	local on2 = { live = "WuberLiftH", speaking = "WuberLiftH", echoOn = "WuberLiftH", most = { name = "WuberRideH", place = 1 } }
	for _, look in ipairs({ 42.7, NONE }) do
		on2.lookIn = look
		on2.othersLive = 60
		local s = D.ReachState(1000, good(on2))
		eq(s.key, "ok", "heard there: riders can see the driver")
		on2.othersLive = NONE
		local n = D.ReachState(1000, good(on2))
		eq(n.key, "noproof", "nobody heard there: can't tell yet")
		eq(n.then_, nil, "nothing after it")
	end
	T.clean(w)
end)

test("reach: every mix of facts: another name changes nothing on the page, and a channel that works is never amber or red", function()
	local w, a, W, D = driver()
	local function words(s)
		local out = { s.level, s.key, tostring(s.line), tostring(s.todo), tostring(s.then_), tostring(s.more) }
		for _, r in ipairs(s.rows) do out[#out + 1] = r.key .. "=" .. tostring(r.value) .. "/" .. r.level end
		return table.concat(out, "\n")
	end
	local CHANNEL = { nolive = true, notjoined = true, limit = true, fight = true, pending = true, echo = true, rest = true, pause = true, elsewhere = true }
	local AXES = {
		{ {}, { bstate = "paused", auto = "away" }, { bstate = "busy", parked = true }, { seats = 0, bstate = "busy", groupSize = 5 }, { listed = false, bstate = NONE, seats = NONE } },
		{ {}, { joinedLive = false }, { live = NONE, joinedLive = false } },
		{ {}, { echoLive = false, echoOn = NONE }, { echoLive = false, echoOn = NONE, doubt = true } },
		{ {}, { resting = true, restLeft = 40 }, { paused24 = true, pauseHours = 9 } },
		{ {}, { limit = true }, { combat = true }, { pending = true } },
		{ {}, { age = 20 } },
		{ {}, { othersLive = NONE }, { othersLive = NONE, rider = 60 }, { othersLive = NONE, others = { age = 30, name = "WuberLiftH" } } },
		{ {}, { saidType = "US PvE", myType = "US PvP" } },
	}
	local mixes, works, green, wrong = 0, 0, 0, {}
	local function bad(what, s) if #wrong < 5 then wrong[#wrong + 1] = what .. ": " .. words(s):gsub("\n", " | ") end end
	local function look(f)
		mixes = mixes + 1
		local s = D.ReachState(1000, good(f))
		local plain = words(s)
		for _, lookIn in ipairs({ 289, NONE }) do
			f.most, f.lookIn = { name = "WuberSeatH", place = 3 }, lookIn
			local m = D.ReachState(1000, good(f))
			if words(m) ~= plain then bad("another name changes the page", m) end
		end
		f.most, f.lookIn = nil, nil
		if plain:find("Most riders listen", 1, true) or plain:find("Wuber is checking", 1, true) or plain:find("Riders there", 1, true) then bad("the old words", s) end
		if plain:find("Trying again in", 1, true) and not f.resting then bad("a countdown without a rest", s) end
		local g = good(f)
		if g.live and g.joinedLive and g.echoLive and not g.resting and not g.paused24 then
			works = works + 1
			if CHANNEL[s.key] then bad("a channel that works is named as the fault", s) end
			for _, r in ipairs(s.rows) do
				if (r.key == "channel" or r.key == "echo") and r.level ~= "ok" then bad("a channel that works has a row that is not green", s) end
			end
			if g.listed and g.bstate == "open" and not g.saidType and s.level ~= "ok" and s.level ~= "check" then bad("amber or red with nothing wrong", s) end
		end
		if s.level == "ok" then
			green = green + 1
			if not (g.joinedLive and g.echoLive and g.age >= 90 and ((g.othersLive or 1e9) <= 300 or (g.rider or 1e9) <= 900)) then bad("green without proof", s) end
		end
	end
	local function walk(i, f)
		if i > #AXES then return look(f) end
		for _, o in ipairs(AXES[i]) do
			local n = {}
			for k, v in pairs(f) do n[k] = v end
			for k, v in pairs(o) do n[k] = v end
			walk(i + 1, n)
		end
	end
	walk(1, {})
	eq(table.concat(wrong, "\n"), "", "what is wrong")
	eq(mixes, 5 * 3 * 3 * 3 * 4 * 2 * 4 * 2, "mixes looked at")
	eq(works, 5 * 4 * 2 * 4 * 2, "of them with a channel that works")
	eq(green, 4 * 2, "of them green")
	T.clean(w)
end)

test("reach: the order, first match wins (not listed, paused, Group full, busy, rest, channel)", function()
	local w, a, W, D = driver()
	local function key(o) return D.ReachState(1000, good(o)).key end
	eq(key({ listed = false, bstate = NONE, seats = NONE, auto = "away", joinedLive = false }), "nolist", "not listed first")
	eq(key({ bstate = "paused", auto = "away", seats = 0, joinedLive = false }), "paused", "paused before Group full")
	eq(key({ seats = 0, bstate = "busy", joinedLive = false }), "full", "Group full before the channel")
	eq(key({ bstate = "busy", parked = true, resting = true }), "busy", "busy before rest")
	eq(key({ resting = true, joinedLive = false }), "rest", "rest before the channel")
	eq(key({ joinedLive = false, echoLive = false, doubt = true }), "notjoined", "channel before echo")
	eq(key({ echoLive = false, doubt = true, most = { name = "WuberLiftH", place = 2 } }), "echo", "messages that do not come back")
	local nl = D.ReachState(1000, good({ listed = false, bstate = NONE, seats = NONE, crew = true }))
	eq(nl.level, "bad", "red")
	eq(nl.line, "Riders can't see you", "line")
	eq(nl.todo, "Your crew isn't complete. Invite your clickers to the group.", "text")
	T.clean(w)
end)

test("reach: paused and busy words, one per reason", function()
	local w, a, W, D = driver()
	local function st(o) return D.ReachState(1000, good(o)) end
	local away = st({ bstate = "paused", auto = "away" })
	eq(away.level, "warn", "amber")
	eq(away.line, "Riders see you as paused", "line")
	eq(away.todo, "You're away. Move or type, and riders see you open again.", "away")
	eq(st({ bstate = "paused", auto = "shards" }).todo, "You don't have enough Soul Shards. Riders see you open again when you get more.", "no Soul Shards, a Warlock")
	local isLock = W.Drive.IsWarlock
	W.Drive.IsWarlock = function() return false end
	eq(st({ bstate = "paused", auto = "shards" }).todo, "Paused: not enough Soul Shards", "no Soul Shards, the leader is no Warlock")
	W.Drive.IsWarlock = isLock
	eq(st({ bstate = "paused", auto = "flight" }).todo, "You're on a flight. Riders see you open again when you land.", "flight")
	eq(st({ bstate = "paused", auto = "instance" }).todo, "You're in an instance. Leave it so riders can book you.", "instance")
	eq(st({ bstate = "paused", canInvite = false }).todo, "Nobody in your group can invite. Make yourself group leader.", "nobody can invite")
	local busy = st({ bstate = "busy", parked = true })
	eq(busy.level, "warn", "busy is amber")
	eq(busy.line, "Riders see you as busy", "line")
	eq(busy.todo, "Log in your clickers to take new riders.", "parked")
	T.clean(w)
end)

test("reach: the 'N more' chip and the second problem's text", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ bstate = "paused", auto = "away", joinedLive = false, echoLive = false }))
	eq(s.key, "paused", "first")
	eq(s.more, 1, "one more")
	eq(s.then_, "Type /join WuberRideH", "and then")
	eq(D.ReachState(1000, good()).more, 0, "none when all is fine")
	T.clean(w)
end)

test("reach: the six rows of the sheet, in order, with their values", function()
	local w, a, W, D = driver()
	local s = D.ReachState(1000, good({ rider = 4 * 60 }))
	local keys = {}
	for i, r in ipairs(s.rows) do keys[i] = r.key end
	eq(table.concat(keys, ","), "listed,seats,channel,echo,others,rider", "the six, in order")
	eq(s.rows[1].label, "Listed for riders", "label 1")
	eq(s.rows[2].label, "Seats riders see", "label 2")
	eq(s.rows[3].label, "Riders' channel", "label 3")
	eq(s.rows[4].label, "Your messages come back", "label 4")
	eq(s.rows[5].label, "Other Wuber heard", "label 5")
	eq(s.rows[6].label, "A rider asked you", "label 6")
	eq(s.rows[1].value, "Open", "value 1")
	eq(s.rows[2].value, "3", "value 2")
	eq(s.rows[3].value, "WuberRideH", "value 3")
	eq(s.rows[4].value, "on WuberRideH", "value 4")
	eq(s.rows[5].value, "1 min ago, on WuberRideH", "value 5")
	eq(s.rows[6].value, "4 min ago", "value 6")
	local q = D.ReachState(1000, good({ othersLive = NONE, rider = NONE, others = { age = 120, name = "WuberNet" } }))
	eq(q.rows[5].value, "2 min ago, on WuberNet", "others on WuberNet are shown, and are 'check'")
	eq(q.rows[5].level, "check", "never ok")
	eq(q.rows[6].value, "not yet this shift", "no rider yet")
	local f = D.ReachState(1000, good({ seats = 0, bstate = "busy" }))
	eq(f.rows[2].value, "0 (Group full)", "seats 0")
	T.clean(w)
end)

test("reach: closed gives no state at all (no row)", function()
	local w, a, W, D = driver()
	eq(D.ReachState(1000, good({ open = false })), nil, "closed: nil")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The reader: what D.ReachFacts takes from the game
---------------------------------------------------------------------------

test("reach facts: the /join text names the live faction name, Horde and Alliance", function()
	for _, case in ipairs({ { "H", "WuberRideH" }, { "A", "WuberRideA" } }) do
		local w, a, W, D = driver()
		local DR = W.Drive
		DR.IsOpen = function() return true end
		DR.NetBeacon = function() return { state = "open", seats = 3, price = 10000 } end
		W.Faction = function() return case[1] end
		a.env.GetChannelName = function() return 0 end -- no Wuber channel joined
		D.ReachReset(1000 - 900) -- opened 15 minutes ago
		local f = D.ReachFacts(1000)
		eq(f.live, case[2], case[1] .. ": the live name")
		eq(f.joinedLive, false, "not joined")
		local s = D.ReachState(1000, f)
		ok(s.todo and s.todo:find("/join " .. case[2], 1, true) or (s.then_ or ""):find("/join " .. case[2], 1, true),
			case[1] .. ": the text names " .. case[2] .. ": " .. tostring(s.todo))
		T.clean(w)
	end
end)

test("reach facts: what came back on WuberNet before the update is no answer of today's (3.0.0: nobody speaks there)", function()
	local w, a, W, D = driver()
	W.Drive.IsOpen = function() return true end
	W.Drive.NetBeacon = function() return { state = "open", seats = 3, price = 10000 } end
	W.Faction = function() return "H" end
	W.Mod("Net.Channels").aliveFor = function(name) return tostring(name):lower() == "wubernet" end
	eq(D.ReachFacts(a.env.GetTime()).echoOn, nil, "not said to come back")
	W.CHANNEL_OLD_ON = true
	eq(D.ReachFacts(a.env.GetTime()).echoOn, "WuberNet", "while Wuber still speaks there it is")
	T.clean(w)
end)

test("reach facts: the 17 Dec case read from the game (list wiped, WuberNet only, others on WuberNet, seats 0)", function()
	local w, a, W, D = driver()
	local DR = W.Drive
	local now = 5000
	DR.IsOpen = function() return true end
	DR.NetBeacon = function() return { state = "busy", seats = 0, price = 10000 } end
	DR.MaxGroup = function() return 5 end
	DR.GroupSize = function() return 5 end
	W.Faction = function() return "H" end
	W.CHANNEL = "WuberNet"
	a.env.GetChannelName = function(n) if tostring(n):lower() == "wubernet" then return 3 end return 0 end
	W.drivers = { ["other one"] = { key = "other one", state = "open", chanAt = a.env.GetTime() - 120, chanName = "wubernet" } }
	D.ReachReset(a.env.GetTime() - 900)
	local f = D.ReachFacts(a.env.GetTime())
	eq(f.joinedLive, false, "the faction name is not joined")
	eq(f.joinedAny, true, "WuberNet is")
	eq(f.speaking, "WuberNet", "the driver talks on WuberNet")
	ok(f.others and f.others.name == "wubernet" or (f.others and f.others.name == "WuberNet"), "others heard on WuberNet")
	eq(f.othersLive, nil, "nobody heard on the faction channel")
	-- a told row (another driver's word about her) is no voice, whatever channel it names
	W.drivers["told one"] = { key = "told one", state = "open", told = true, chanAt = a.env.GetTime() - 5, chanName = "wubernet" }
	local g = D.ReachFacts(a.env.GetTime())
	eq(g.others and g.others.age, f.others.age, "a told row is never 'Other Wuber heard'")
	W.drivers["told one"] = nil
	local s = D.ReachState(a.env.GetTime(), f)
	eq(s.level, "bad", "red")
	eq(s.key, "full", "key")
	ok(s.more >= 1, "more")
	eq(rowOf(s, "channel").level, "bad", "the channel row")
	ok(s.level ~= "ok", "never green")
	T.clean(w)
end)

test("reach facts: only Open selling counts; raid mode and closed show nothing", function()
	local w, a, W, D = driver()
	local DR = W.Drive
	DR.IsOpen = function() return false end
	eq(D.ReachState(1000), nil, "closed")
	DR.IsOpen = function() return true end
	DR.Mode = function() return "raid" end
	eq(D.ReachState(1000), nil, "raid mode")
	T.clean(w)
end)
