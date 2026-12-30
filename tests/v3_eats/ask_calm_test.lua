-- Version 3: many Mages, one "any Mages?" (Eats.Mage heardAsk). Every delivering Mage answered every ask at once: with a dozen of
-- them that was two thirds of all that a channel name carried, and then all of them were quiet together until the next minute, so whoever
-- asked a moment later saw nobody for up to a minute. Now the EATS.ASK_TOP who have been silent there longest answer: the first over the
-- channel, for all to hear, the others there too after EATS.ASK_CALM s of silence. One who has spoken too lately whispers it to the
-- asker alone. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local NAMES = { "Ada Frost", "Bel Frost", "Cid Frost", "Dee Frost", "Eli Frost", "Fay Frost" }
local ASKER = "Gus Mars"

local function isAsk(text) return text:match("^E~[^~]*~e1~a~") ~= nil end
-- the Mages' own words since from: over the channel or (whispered) to the asker alone: the names, in order, and how often each
local function words(w, from, whispered)
	local all, by = {}, {}
	for _, name in ipairs(NAMES) do
		for _, e in ipairs(w:messages("E", name, whispered and "WHISPER" or "CHANNEL")) do
			if e.at > from and not isAsk(e.text) then
				all[#all + 1] = { at = e.at, name = name }
				by[name] = (by[name] or 0) + 1
			end
		end
	end
	table.sort(all, function(a, b) return a.at < b.at end)
	return all, by
end

-- n delivering Mages with their windows open on one name of the channel, who began apart s one after the other in the order of NAMES (nil:
-- all in one moment), and a player whose client sends the asks
local function world(n, apart, seed)
	local w, m = T.newWorld({ seed = seed or 1 }), {}
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	for i = 1, n do m[i] = E.mage(w, NAMES[i]) end
	local b = T.rider(w, ASKER, { class = "WARRIOR" })
	T.settle(w, 30)
	b.W.db.helperNudgeOff = true
	b.realAsk = b.W.Eats.AskMages
	b.W.Eats.AskMages = function() return false end -- (the test asks)
	b.W.UI.Show("home")
	for _, c in ipairs(m) do
		c.W.db.helperNudgeOff = true
		c:setBag(5350, 60)
		c.W.UI.Show("home")
	end
	w:advance(20)
	for _, c in ipairs(m) do
		eq(c.W.Eats.SignUp(), true, "setup: signed up")
		eq(c.W.Eats.SetDelivering(true), true, "setup: Delivering on")
		w:advance(apart or 0)
	end
	w:advance(5)
	return w, b, m
end
local function ask(w, b)
	eq(b.W.Eats.SendAsk(b.W.Faction()), true, "setup: the ask goes")
	return w.time
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 eats calm: six Mages: the three who have been silent longest answer, the first for all to hear, the others to the asker", function()
	local w, b = world(6, 5) -- (they spoke 30, 25, 20, 15, 10 and 5 s ago, and 5 s more)
	local from = ask(w, b)
	w:advance(3)
	local all = words(w, from)
	eq(#all, 1, "one word on the channel")
	eq(all[1].name, NAMES[1], "of the one who had been silent longest")
	local _, by = words(w, from, true)
	eq(by[NAMES[2]], 1, "the second whispers")
	eq(by[NAMES[3]], 1, "the third too")
	eq(#(words(w, from, true)), 2, "nobody else")
	ok(#b.W.Eats.OpenCouriers() >= 3, "the asker lists them")
	done(w)
end)

test("v3 eats calm: the next ask is answered by the next one, not by the same Mage again", function()
	local w, b = world(6, 5)
	local from, seen = w.time, {}
	for i = 1, 3 do -- (one player may not send many more a minute)
		if i > 1 then w:advance(4) end
		ask(w, b)
		w:advance(1)
	end
	local all = words(w, from)
	eq(#all, 3, "one word an ask")
	for i, e in ipairs(all) do
		ok(not seen[e.name], e.name .. " spoke once")
		seen[e.name] = i
	end
	done(w)
end)

test("v3 eats calm: Mages silent for ASK_CALM s answer over the channel, three of them", function()
	local w, b, m = world(6, 1)
	w:advance(m[1].W.Eats.EATS.ASK_CALM)
	local from = ask(w, b)
	w:advance(2)
	local _, by = words(w, from)
	for i = 1, 3 do eq(by[NAMES[i]], 1, NAMES[i] .. " on the channel") end
	eq(#(words(w, from)), 3, "and nobody else")
	eq(#(words(w, from, true)), 0, "nothing is left to whisper")
	done(w)
end)

test("v3 eats calm: Mages who once spoke in one moment do not go on speaking together", function()
	local w, b = world(6)
	w:advance(15)
	for i = 1, 3 do
		local from = ask(w, b)
		w:advance(5)
		local all = words(w, from)
		eq(#all, 1, "ask " .. i .. ": one word on the channel")
		eq(all[1].name, NAMES[i], "ask " .. i .. ": by name")
	end
	done(w)
end)

test("v3 eats calm: thirty asks in three minutes: six Mages say no more on the channel than one word an ask and their own minute", function()
	local w, _, m = world(6, 5)
	local from = w.time
	for i = 1, 30 do -- (of thirty players: one alone may not send that many)
		for _, c in ipairs(m) do c.W.Mod("Eats.Mage").heardAsk({ faction = c.W.Faction() }, { key = "asker " .. i, name = "Asker " .. i }) end
		w:advance(6)
	end
	local all, by = words(w, from)
	ok(#all >= 18 and #all <= 36, "18 to 36 words, not 70: " .. #all)
	for _, name in ipairs(NAMES) do ok((by[name] or 0) <= 7, name .. " no more than the others: " .. (by[name] or 0)) end
	done(w)
end)

test("v3 eats calm: one Mage alone answers every new buyer: over the channel at most every 15 s, else by whisper", function()
	local w, b, m = world(1)
	local c = T.rider(w, "Hew Mars", { class = "WARRIOR" })
	T.settle(w, 20)
	c.W.UI.Show("home")
	w:advance(5)
	local from = ask(w, b)
	w:advance(2)
	eq(#(words(w, from)), 1, "the first: on the channel")
	eq(#(words(w, from, true)), 0, "and not twice")
	w:advance(3)
	local again = ask(w, c)
	w:advance(2)
	eq(#(words(w, again)), 0, "the second, a moment later: not on the channel")
	eq(#(words(w, again, true)), 1, "to that buyer alone")
	eq(#c.W.Eats.OpenCouriers(), 1, "who lists the Mage")
	ask(w, c)
	w:advance(2)
	eq(#(words(w, again, true)), 1, "the same buyer within 15 s: nothing more")
	local C = m[1].W.Mod("Net.Channels")
	for _ = 1, 60 do if not C.room() then w:advance(1) end end -- (the stop is said once, when the channel takes it)
	m[1].W.Eats.SetDelivering(false)
	w:advance(3)
	eq(#c.W.Eats.OpenCouriers(), 0, "and no longer when the Mage stops")
	done(w)
end)

test("v3 eats calm: two buyers who ask in one moment share the answer on the channel, and nobody whispers about it later", function()
	local w, b = world(1)
	local c = T.rider(w, "Hew Mars", { class = "WARRIOR" })
	T.settle(w, 20)
	c.W.UI.Show("home")
	w:advance(5)
	local from = w.time
	b.realAsk()
	c.W.Eats.AskMages()
	w:advance(2)
	eq(#(words(w, from)), 1, "one word on the channel")
	eq(#b.W.Eats.OpenCouriers() + #c.W.Eats.OpenCouriers(), 2, "both list the Mage")
	w:advance(100)
	for _, e in ipairs(w:messages("E", nil, "WHISPER")) do ok(e.at <= from, "a whisper " .. (e.at - from) .. " s later") end
	done(w)
end)

test("v3 eats calm: a buyer who comes a second after the only Mage's word has a whisper, not a minute's wait", function()
	local w, b, m = world(1)
	w:advance(20)
	local from = ask(w, b)
	w:advance(0.8)
	eq(#(words(w, from)), 1, "setup: the Mage has just spoken on the channel")
	local W = m[1].W
	W.Mod("Eats.Mage").heardAsk({ faction = W.Faction() }, { key = b.W.Key(ASKER), name = ASKER, addr = b.W.Me(), chan = "CHANNEL" })
	w:advance(1)
	eq(#(words(w, from, true)), 1, "whispered to the one who came too late to hear it")
	done(w)
end)

test("v3 eats calm: right after a Mage's word the next ask is answered to the asker alone: whoever listens has just heard one", function()
	local w, b, m = world(6, 5)
	local c = T.rider(w, "Hew Mars", { class = "WARRIOR" })
	T.settle(w, 20)
	c.W.UI.Show("home")
	w:advance(m[1].W.Eats.EATS.ASK_HUSH + 1)
	local from = ask(w, b)
	w:advance(1)
	ok(#(words(w, from)) >= 1, "setup: answered over the channel")
	local again = ask(w, c)
	w:advance(1)
	eq(#(words(w, again)), 0, "a second later: nothing on the channel")
	eq(#(words(w, again, true)), 3, "three whispers to that buyer")
	done(w)
end)

test("v3 eats calm: a Mage from whom the channel takes nothing more now whispers, and says it there as soon as it can", function()
	local w, b, m = world(1)
	w:advance(20)
	local C, full = m[1].W.Mod("Net.Channels"), true
	local real = C.room
	C.room = function() return not full and real() end
	local from = ask(w, b)
	w:advance(3)
	eq(#(words(w, from)), 0, "setup: no room on the channel")
	eq(#(words(w, from, true)), 1, "the asker has the answer all the same")
	full = false
	w:advance(2)
	eq(#(words(w, from)), 1, "and the channel once there is room")
	done(w)
end)

test("v3 eats calm: an ask over the community's channel is never whispered to: that name may be a stranger's", function()
	local w, b, m = world(1)
	local from, W = w.time, m[1].W
	local who = { key = b.W.Key(ASKER), name = ASKER, addr = b.W.Me(), chan = "CHANNEL", viaComm = true }
	W.Mod("Eats.Mage").heardAsk({ faction = W.Faction() }, who)
	w:advance(2)
	eq(#(words(w, from)) + #(words(w, from, true)), 0, "the Mage spoke five seconds ago: nothing")
	who.viaComm = nil
	W.Mod("Eats.Mage").heardAsk({ faction = W.Faction() }, who)
	w:advance(2)
	eq(#(words(w, from, true)), 1, "control: the same player on our own channel gets a whisper")
	done(w)
end)

test("v3 eats calm: a buyer does not doubt a listed Mage whose turn it was not", function()
	local w, b = world(6, 5)
	w:advance(15) -- (45 to 20 s since they spoke)
	local from = w.time
	eq(b.realAsk(), true, "setup: the buyer's own ask goes")
	w:advance(12)
	local n = 0
	for _, e in ipairs(w:messages("E", ASKER)) do if e.at > from and e.chatType == "WHISPER" then n = n + 1 end end
	eq(n, 0, "no whisper to a Mage on the list")
	eq(#b.W.Eats.OpenCouriers(), 6, "all six are listed")
	done(w)
end)

test("v3 eats calm: a listed Mage whose turn it was and who is gone is asked by whisper, and leaves the list", function()
	local w, b, m = world(6, 5)
	w:advance(15)
	local real = w.sendAddon
	w.sendAddon = function(self, c, ...) if c ~= m[1] then return real(self, c, ...) end return 0 end -- (gone without a word)
	eq(b.realAsk(), true, "setup: the buyer's own ask goes")
	w:advance(28) -- (75 s after that Mage's last word: before a missed beacon would tell)
	local there = {}
	for _, c in ipairs(b.W.Eats.OpenCouriers()) do there[c.name] = true end
	ok(not there[NAMES[1]], "gone from the list within half a minute")
	eq(#b.W.Eats.OpenCouriers(), 5, "the others stay")
	done(w)
end)
