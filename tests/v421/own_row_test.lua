-- (4.2.1) Every open driver is heard for itself. A new rider's one question on the channel is answered by a few drivers only, by whisper, and they
-- tell of the drivers THEY know. A driver they did not name stayed unknown to that rider until its next "still here", up to five minutes later. So
-- a driver whom a question leaves silent says its own row on the channel a few seconds later (Net/ChannelSlots.lua, sayOwn).
--   the riders  each of them lists such a driver within seconds of their first one, whoever answers
--   the limits  one row in 25 s at most, for all who asked before it; none with eight others there or more, none when it answered by whisper, none
--               while it can take nobody; with the answers on the channel four in a minute, so that its own changes still go as soon as ever
-- lua5.1 tests/run.lua --files=v421/own_row_test
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/strangers.lua")
local ME = "Driver Brook"

local function world(seed)
	local w = T.newWorld({ realm = H.FOUNDER_REALM, seed = seed or 11 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end
local function driver(w, name)
	local d = w:addClient(name, { spot = "Ratchet", class = "WARLOCK", faction = "Horde", lockEngine = true })
	T.netOnly(d)
	d.W.SetDriving(true)
	return d
end
local function slots(c) return c.W.Mod("Net.ChannelSlots") end
local function answers(c) return slots(c).status().stats.coldAnswers or 0 end

-- the rows this driver has said on the channel since a place in the log: their times
local function rows(w, since)
	local out = {}
	for i = since + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ME and e.chatType == "CHANNEL" and e.text:find("^D~") then out[#out + 1] = e.at end
	end
	return out
end
-- a row of a driver who is not in this world, on the channel
local function says(w, d, name, ver)
	if not w:player(name) then V.online(w, name) end
	local f = {}
	for i = 1, 29 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", "5000", "Svc", "open"
	f[8], f[9], f[10], f[11], f[13], f[14] = "1", "4", "H", ver or "4.2.1", "0", "1"
	w:inject(name, "D~1~" .. table.concat(f, "~"), "CHANNEL", nil, nil, d.W.CHANNEL)
end
-- a new rider's question, as the driver's client hears it. first: the driver is (true) or is not (false) among the few who answer that rider
local n = 0
local function asks(d, first)
	local name
	repeat
		n = n + 1
		name = "Rider " .. string.char(65 + n % 26) .. string.char(97 + math.floor(n / 26) % 26) .. "shvale"
	until slots(d).few(d.W.CHANNEL:lower(), d.W.Key(name)) == first
	slots(d).coldHeard(name:gsub(" ", "-"), d.W.Key(name), { "1", "", "", "", "", "", "4.2.1", ("%04d"):format(n) }, d.W.CHANNEL)
end
-- an open driver who last spoke a while ago, with so many others there; set(state) makes the driver "busy", "paused" or "open"
local OTHERS = { "Ash Low", "Birch Low", "Clay Low", "Dale Low", "Elm Low", "Fern Low", "Gorse Low", "Hazel Low", "Ivy Low" }
local function among(others)
	local w = world()
	local d = driver(w, ME)
	local state = "open"
	d.W.SetLocalDriver(function()
		return { dest = "Ratchet", mapID = 1413, x = 0.5, y = 0.5, price = 5000, service = d.W.Me(), state = state, team = 3, seats = 4 }
	end)
	w:advance(90)
	for i = 1, others do says(w, d, OTHERS[i]) end
	w:advance(1)
	eq(#slots(d).openThere(d.W.CHANNEL:lower()), others, "setup: the driver knows the others")
	return w, d, #w.addonLog, function(to) state = to end
end

test("421 own row: a question that others answer brings the driver's own row within seconds", function()
	local w, d, from = among(5)
	asks(d, false)
	w:advance(6)
	eq(answers(d), 0, "the few others answer that rider")
	eq(#rows(w, from), 1, "the driver says its own row on the channel")
	w:advance(60)
	eq(#rows(w, from), 1, "once: nobody has asked since")
	T.clean(w)
end)

test("421 own row: a driver who answers by whisper says nothing more on the channel", function()
	local w, d, from = among(5)
	asks(d, true)
	w:advance(30)
	eq(answers(d), 1, "setup: the driver is among the few")
	eq(#rows(w, from), 0, "that rider has the row already")
	T.clean(w)
end)

test("421 own row: one row in 25 s at most, and a question that comes sooner is not forgotten", function()
	local w, d, from = among(5)
	local asked = {}
	for i = 1, 15 do
		asked[i] = w.time
		asks(d, false)
		w:advance(4)
	end
	w:advance(30)
	local at = rows(w, from)
	ok(#at <= 4, "15 questions in a minute: a row every 25 to 29 s (" .. #at .. ")")
	for i = 2, #at do ok(at[i] - at[i - 1] >= 25, ("row %d comes %.0f s after the one before"):format(i, at[i] - at[i - 1])) end
	for i, t in ipairs(asked) do
		local wait
		for _, x in ipairs(at) do if x >= t then wait = wait or x - t end end
		ok(wait and wait <= 30, ("question %d: a row after %s s"):format(i, tostring(wait)))
	end
	T.clean(w)
end)

test("421 own row: a driver who can take nobody now says nothing for a question", function()
	for _, state in ipairs({ "busy", "paused" }) do
		local w, d, from, set = among(5)
		set(state)
		w:advance(30)
		eq(#rows(w, from), 1, "setup: " .. state .. ", and the riders know")
		for _ = 1, 3 do
			asks(d, false)
			w:advance(10)
		end
		eq(#rows(w, from), 1, state .. ": no row more")
		T.clean(w)
	end
end)

test("421 own row: with eight others on the name it stays with the few", function()
	local w, d, from = among(8)
	for _ = 1, 5 do
		asks(d, false)
		w:advance(10)
	end
	eq(#rows(w, from), 0, "so many rows would fill the name")
	T.clean(w)
end)

test("421 own row: names that say no version do not keep the driver silent", function()
	local w, d, since = among(0)
	for _, name in ipairs(OTHERS) do says(w, d, name, "") end
	w:advance(1)
	ok(#slots(d).openThere(d.W.CHANNEL:lower()) >= 8, "setup: that many names are open there")
	asks(d, false)
	w:advance(6)
	eq(#rows(w, since), 1, "the driver's own row")
	T.clean(w)
end)

test("421 own row: a driver with no whisper left is heard too, though another one has just spoken", function()
	local w, d, from = among(3)
	for _ = 1, slots(d).K.COLD_BUDGET do asks(d, true) w:advance(3) end
	eq(answers(d), slots(d).K.COLD_BUDGET, "setup: the minute's whispers are given")
	w:advance(12)
	eq(#rows(w, from), 0, "setup: nothing said on the channel yet")
	asks(d, true)
	w:advance(0.2)
	says(w, d, OTHERS[1])
	w:advance(5)
	eq(#rows(w, from), 1, "the other driver's row does not stand for this one")
	T.clean(w)
end)

test("421 own row: however many ask, the driver's own change still goes as soon as ever", function()
	local w, d, from, set = among(3)
	for i = 1, 60 do
		asks(d, i % 2 == 0)
		w:advance(1)
	end
	local said = #rows(w, from)
	ok(said >= 2 and said <= 4, "60 questions in a minute: four rows for them at most (" .. said .. ")")
	from = #w.addonLog
	set("busy")
	w:advance(6) -- (any two rows of a driver are 5 s apart)
	local last
	for i = from + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ME and e.chatType == "CHANNEL" and e.text:find("^D~") then last = e end
	end
	ok(last, "a ride that begins now is one more row")
	eq(T.fields(last)[9], "busy", "and says so")
	T.clean(w)
end)

-- Real windows: four drivers who did not hear this one (they do not name it), and riders who come one after the other
test("421 own row: riders list a driver whom those who answer them do not know", function()
	local w = world()
	local others = {}
	for i, s in ipairs({ "Ash", "Birch", "Clay", "Dale" }) do others[i] = driver(w, "Driver " .. s .. "vale") end
	local me = driver(w, ME)
	local key = me.W.Key(ME)
	for _, d in ipairs(others) do
		local fire = d.fire
		d.fire = function(self, event, prefix, text, chan, from, ...)
			if event == "CHAT_MSG_ADDON" and d.W.Key(tostring(from)) == key and tostring(text):find("^[DMZI]~") then return end
			return fire(self, event, prefix, text, chan, from, ...)
		end
	end
	w:advance(90)
	for i, s in ipairs({ "Frost", "Gale", "Hart", "Isle", "Jarn", "Kell" }) do
		local r = w:addClient("Nora " .. s, { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
		w:advance(5)
		r.W.UI.Toggle(true)
		local first
		for t = 1, 40 do
			w:advance(0.5)
			if next(r.W.drivers) then first = t / 2 break end
		end
		ok(first, "rider " .. i .. ": a driver is listed")
		w:advance(6)
		ok(r.W.drivers[key], "rider " .. i .. ": this one is listed as well, 6 s after the first")
		w:closeClient(r, true)
		w:advance(20)
	end
	T.clean(w)
end)
