-- Version 3, Net.FindLog: the record of each channel name, two lines a name in /wuber netreport.
-- A name can go silent for one player while the game still lists it and says nothing. The lines tell the two cases apart: our own
-- messages came back after the last join (the name was lost later), or they never did (that join did not take). Numbers only: no
-- player's name in a line or in what is saved. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local reader = assert(loadfile((T.dir or "tests") .. "/../tools/netreport-read.lua"))("--lib")

local function chan(c) return c.W.Mod("Net.Channels") end
local function til(w, limit, fn)
	local t0 = w.time
	while w.time - t0 <= limit do
		if fn() then return w.time - t0 end
		w:advance(0.5)
	end
	return nil
end
local function world(o)
	o = o or {}
	local w = T.newWorld({ seed = o.seed or 1, frameStep = 0.5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = T.driver(w, T.ANITA)
	local b = T.driver(w, T.BOB)
	T.settle(w, 40)
	if not o.closed then
		T.goOnline(d)
		T.goOnline(b)
		w:advance(75)
	end
	return w, d, b
end
-- What the report says about the name at that place, read back by tools/netreport-read.lua
local function said(c, place)
	local text = c.W.UI.Bug.NetReport()
	ok(text, "setup: there is a report")
	ok(#text < 1900, "it fits one Discord message: " .. #text)
	local t, why = reader.parse(text)
	ok(t, "it reads back: " .. tostring(why))
	return (t.names or {})[place or 1] or {}, text
end
-- c's own copy on that name is lost while fn() is true. Everybody else goes on hearing everything.
local function loseCopy(w, c0, name, fn)
	local real, last = w.sendAddon, nil
	w.sendAddon = function(self, c, prefix, text, chatType, target, ...)
		local e = chatType == "CHANNEL" and self:channelOf(c.player, tonumber(target))
		last = e and e.name:lower() or nil
		return real(self, c, prefix, text, chatType, target, ...)
	end
	w.echoDelay = function(c) if c == c0 and last == name and fn() then return math.huge end end
end
local function secs(v) return tonumber((tostring(v):match("^(%d+)s$"))) end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("name record 300: a driver's first name: joined, our own messages came back, who is there", function()
	local w, d = world()
	local n, text = said(d)
	ok(secs(n["in"]) and secs(n["in"]) > 60, "how long we are in it: " .. tostring(n["in"]))
	ok(n.sent and n.sent > 0 and n.back and n.back > 0, "what we sent there and what came back")
	ok(secs(n.first), "the first came back so long after the join: " .. tostring(n.first))
	ok(secs(n.last) and secs(n.heard), "the last one, and the last word of another player")
	eq(n.people, 1, "the other driver")
	ok(til(w, 330, function() return (tonumber((tostring(said(d).got):match("^(%d+)/min$"))) or 0) > 0 end), "their messages a minute")
	w:advance(400) -- (a driver with nothing new says little: still there)
	n = said(d)
	eq(n.people, 1, "the other driver, minutes later")
	eq(n.joins, 1, "joined once")
	eq(n.again, 0, "never anew by itself")
	eq(n.silence and n.silence.n, 0, "no silence")
	ok(text:find("stuck=0 inside=0", 1, true), "the walk's line counts the looks")
	done(w)
end)

test("name record 300: lost while the game still lists it: the silence says that our messages had come back before", function()
	local w, d = world()
	local one = chan(d).Name(1):lower()
	w:kickFromChannel(one, d, { stuck = 60 })
	ok(til(w, 330, function() return d.W.db.silences and #d.W.db.silences > 0 end), "setup: noticed")
	local n = said(d)
	eq(n.silence.n, 1, "one silence")
	ok(n.silence.back and n.silence.back > 0, "with messages that had come back since the join: it was lost later")
	ok(secs(n.silence.echo) and secs(n.silence.join) and secs(n.silence.join) >= secs(n.silence.echo), "the last one since the join")
	eq(n.silence["end"], "-", "not over yet")
	eq(n.kick, nil, "(the notices stand on the silence's line)")
	eq(n.silence.kick, 0, "and the game said nothing")
	done(w)
end)

test("name record 300: a join after which nothing ever comes back reads first=never", function()
	local w, d = world({ closed = true })
	loseCopy(w, d, chan(d).Name(1):lower(), function() return true end)
	T.goOnline(d)
	ok(til(w, 120, function() return d.W.db.silences and #d.W.db.silences > 0 end), "setup: noticed")
	local e = d.W.db.silences[1]
	eq(e.back, 0, "nothing had come back since the join")
	eq(e.echo, nil, "ever")
	local n = said(d)
	eq(n.first, n.sent > 0 and "never" or "-", "the first echo")
	eq(n.silence.echo, "-", "and on the silence's line")
	done(w)
end)

test("name record 300: a new join starts its count anew, so the first echo is always the last join's", function()
	local w, d = world()
	local F, one = d.W.FindLog, chan(d).Name(1)
	F.NameOut(one)
	F.NameIn(one)
	for _ = 1, 3 do F.NameSent(one) end
	local n = said(d)
	eq(n.first, "never", "nothing has come back since")
	eq(n.back, 0)
	eq(n.joins, 2)
	eq(n.leaves, 1)
	F.NameIn(one)
	F.NameSent(one)
	F.NameBack(one)
	n = said(d)
	eq(n.first, "0s", "the game let us in anew by itself")
	eq(n.again, 1)
	eq(n.joins, 2, "which is no join of ours")
	done(w)
end)

test("name record 300: the last five silences are kept over a /reload, with no player's name in them", function()
	local w, d = world()
	local F, one = d.W.FindLog, chan(d).Name(1)
	for i = 1, 7 do F.NameSilent(one, "test" .. i) end
	local d2 = w:reload(d)
	w:advance(20)
	local list = d2.W.db.silences
	eq(#list, 5, "five")
	eq(list[5].why, "test7", "the newest last")
	local n = said(d2)
	eq(n.silence.n, 5)
	eq(n.silence.why, "test7")
	ok(n["in"] == "yes" or secs(n["in"]), "still in it: " .. tostring(n["in"]))
	for _, e in ipairs(list) do
		for k, v in pairs(e) do
			ok(type(v) == "number" or k == "name" or k == "why" or k == "done", "a number: " .. k)
		end
		eq(e.name, one:lower(), "the channel's name, nobody else's")
	end
	done(w)
end)

test("name record 300: a silence says how long before it the chat server was found again, the zone changed and the screen loaded", function()
	local w, d = world()
	local F, one = d.W.FindLog, chan(d).Name(1)
	F.NameSilent(one, "before")
	eq(said(d).silence.server, "-", "the chat server was never lost")
	d:fire("CHAT_SERVER_RECONNECTED")
	w:advance(10)
	d:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(20)
	F.NameSilent(one, "after")
	w:advance(5)
	local s = said(d).silence
	eq(s.server, "30s")
	eq(s.zone, "20s")
	ok(secs(s.boot) and secs(s.boot) > 30 and s.load == s.boot, "the login's own loading screen: " .. tostring(s.load))
	done(w)
end)

test("name record 300: a rider's lost question is one too, and ends with the next message that comes back", function()
	local w, d = world({ closed = true })
	local r = T.rider(w, T.TESTCHAR)
	local lost = true
	loseCopy(w, r, chan(r).Name(1):lower(), function() return lost end)
	T.settle(w, 5)
	r.W.UI.Toggle()
	ok(til(w, 120, function() return r.W.db.silences and #r.W.db.silences > 0 end), "setup: the question was lost")
	local e = r.W.db.silences[1]
	eq(e.why, "question")
	eq(e.done, nil, "not over")
	r.W.FindLog.NameBack(e.name)
	eq(e.done, "back", "over")
	local n = said(r, chan(r).indexOf(e.name))
	ok(tostring(n.silence["end"]):find("^back@%d+s$"), "and how long it took: " .. tostring(n.silence["end"]))
	done(w)
end)

test("name record 300: the game's notices are counted, for our names only", function()
	local w, d = world()
	local one = chan(d).Name(1)
	local function tell(kind, name) d:fire("CHAT_MSG_CHANNEL_NOTICE_USER", kind, "Passer By", "", "5. " .. name, "Someone Else", "", "", 0, 5, name) end
	tell("OWNER_CHANGED", one)
	tell("PLAYER_KICKED", one)
	tell("PLAYER_KICKED", one)
	tell("PLAYER_KICKED", "Trade - City")
	local n, text = said(d)
	eq(n.silence.kick, 2)
	ok(n.silence.owner >= 1)
	eq(n.silence.ban, 0)
	for _, word in ipairs({ "Passer", "Someone", "Trade", "WuberRide" }) do ok(not text:find(word, 1, true), "no name: " .. word) end
	done(w)
end)
