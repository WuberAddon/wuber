-- (3.0.0) The call: a question that names the place a rider wants (Net.Call). Who answers it and who stays silent, what is no call, how
-- much noise made-up calls can make, calls that are passed on, and the caller of a test build, which is off everywhere else.
-- Loaded by tests/run.lua with its table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local NAME = "Bella Lock" -- the driver under test

local function driver(own)
	local w = T.newWorld()
	w.channelCycle, w.channelSlots = true, true -- (as in the game)
	local d = T.driver(w, NAME, { netOnly = true })
	local b = { dest = "Ratchet", price = 20000, state = "open", team = 3, seats = 4, queue = 0, service = "Bella" }
	for k, v in pairs(own or {}) do b[k] = v end
	d.W.VERSION = "3.0.0"
	T.settle(w)
	d.W.SetLocalDriver(function()
		if d.W.Char().drive ~= true then return nil end
		return b
	end)
	d.W.SetDriving(true)
	w:advance(8)
	w.channel = d.W.CHANNEL
	return w, d, b
end
-- (a whisper to somebody the game does not know tells Wuber that they are gone)
local function there(w, name)
	if name:find("^%a+ %a+$") and not w:player(name) then w:addBot(name) end
end
-- another driver's D on the channel the driver under test holds
local function other(w, name, o)
	o = o or {}
	there(w, name)
	local f = {}
	for i = 1, 35 do f[i] = "" end
	for i, v in ipairs({ "D", "1", o.dest or "Ratchet", "1413", "500", "500", tostring(o.price or 20000), "Svc", o.state or "open", "3", "4",
		"", o.ver or "3.0.0", "", "0", "1", "", "1" }) do f[i] = v end
	if o.ahead then f[30] = tostring(o.ahead) end
	if o.hour then f[35] = "1" end
	if o.mark then f[27], f[36] = "1", "1" end -- (fields 25 and 34: the gold mark of an older release, and its proof)
	w:inject(name, table.concat(f, "~"), "CHANNEL", nil, nil, w.channel)
	w:advance(0.1)
end
local function text(o)
	local f = { "Q", "1", "", "", "", o.place or "Ratchet", o.want or "w", tostring(o.try or 1), o.ver or "3.0.0", o.id or "ab12", "", o.ten or "", o.proof or "" }
	return table.concat(f, "~")
end
local function call(w, name, o, d) -- d: by whisper to this client
	o = o or {}
	there(w, name)
	if o.ten then there(w, o.ten) end
	w:inject(name, text(o), d and "WHISPER" or "CHANNEL", d, nil, not d and w.channel or nil)
	w:advance(o.wait or 1)
end
-- the Ds whispered to name since `from` (a place in the log)
local function offers(w, name, from)
	local n = 0
	for i, e in ipairs(T.msgs(w, "D", NAME, "WHISPER")) do if i > (from or 0) and tostring(e.target):find(name, 1, true) then n = n + 1 end end
	return n
end
local function count(w, kind, chat) return #T.msgs(w, kind, NAME, chat) end

test("call: a free driver of that place answers by whisper with the ordinary D, once", function()
	local w, d = driver()
	call(w, "Ann Rider")
	eq(offers(w, "Ann Rider"), 1, "an offer")
	local e = T.msgs(w, "D", NAME, "WHISPER")
	local f = T.fields(e[#e])
	eq(f[3], "Ratchet", "the place") eq(f[7], "20000", "the fare")
	eq(count(w, "Z", "WHISPER") + count(w, "K", "WHISPER") + count(w, "M", "WHISPER"), 0, "nothing else goes with it")
	call(w, "Ann Rider", { try = 2 })
	eq(offers(w, "Ann Rider"), 1, "the second try of the same call: they have it")
	eq(d.W.Mod("Net.Call").stats.offers, 1, "counted once")
	T.clean(w)
end)

test("call: another place, a closed or paused driver, a driver riding with them: silence", function()
	local w, d, b = driver()
	call(w, "Ann Rider", { place = "Gadgetzan" })
	call(w, "Ann Rider", { place = "Nowhere At All", id = "ab13" })
	b.state = "paused"
	call(w, "Ben Rider")
	b.state = "open"
	d.W.Mod("Net.Base").fb.booked["cat rider"] = d.W.Mod("Net.Base").now()
	call(w, "Cat Rider")
	eq(count(w, "D", "WHISPER"), 0, "no offer")
	d.W.SetDriving(false)
	w:advance(2)
	call(w, "Dan Rider")
	eq(count(w, "D", "WHISPER"), 0, "nor from somebody who does not drive")
	T.clean(w)
end)

test("call: what lacks a part of it is the ordinary question it is to an older driver", function()
	local w, d = driver()
	local Call = d.W.Mod("Net.Call")
	local on = w.channel:lower()
	local function f(o) local all = T.fields({ text = text(o or {}) }) return { select(3, unpack(all)) } end
	eq(Call.heard("Ann Rider", "ann rider", f({ want = "l" }), on), false, "a list question")
	eq(Call.heard("Ann Rider", "ann rider", f({ want = "" }), on), false, "no wish named")
	eq(Call.heard("Ann Rider", "ann rider", f({ try = 4 }), on), false, "a fourth try")
	eq(Call.heard("Ann Rider", "ann rider", f({ try = "" }), on), false, "no try")
	eq(Call.heard("Ann Rider", "ann rider", f({ id = "abc" }), on), false, "a short id")
	eq(Call.heard("Ann Rider", "ann rider", f({ id = "ab%2" }), on), false, "an id of other signs")
	eq(Call.heard("Ann Rider", "ann rider", f({ ver = "2.9.21" }), on), false, "an older version")
	eq(Call.heard("Ann Rider", "ann rider", f({ ver = "x" }), on), false, "no version")
	eq(Call.heard("Ann Rider", "ann rider", f({ ver = "3..0" }), on), false, "a made-up one")
	eq(Call.heard("Ann Rider", "ann rider", f({ place = "" }), on), false, "no place")
	eq(Call.heard("Ann Rider", "ann rider", f({ place = ("R"):rep(41) }), on), false, "a place too long")
	eq(Call.heard("Ann Rider", "ann rider", {}, on), false, "nothing at all")
	eq(Call.heard("Ann Rider", "ann rider", nil, on), false, "no fields")
	eq(Call.stats.heard, 0, "none was read as a call")
	w:advance(2)
	eq(count(w, "D", "WHISPER"), 0, "and none got an offer")
	eq((Call.heard("Ann Rider", "ann rider", f(), on)), true, "the whole one is")
	T.clean(w)
end)

test("call: the first three in the rider's own order answer the first try, the others later ones", function()
	local w, d = driver()
	local W, Call = d.W, d.W.Mod("Net.Call")
	for i = 1, 9 do other(w, "Lock" .. string.char(96 + i) .. " Driver") end
	local first, second = 0, 0
	for i = 1, 40 do
		local rider = "Rider" .. string.char(96 + (i - 1) % 26 + 1) .. string.char(96 + math.floor((i - 1) / 26) + 1) .. " Smith"
		local mine, before = W.EvenNumber(rider:lower() .. "|" .. NAME:lower()), 0
		for k in pairs(W.drivers) do if W.EvenNumber(rider:lower() .. "|" .. k) < mine then before = before + 1 end end
		Call.reset()
		call(w, rider, { wait = 0.3 })
		eq(Call.stats.offers, before < 3 and 1 or 0, rider .. ", first try, " .. before .. " before me")
		first = first + Call.stats.offers
		call(w, rider, { try = 2, wait = 0.3 })
		eq(Call.stats.offers, before < 8 and 1 or 0, rider .. ", second try")
		second = second + Call.stats.offers
		call(w, rider, { try = 3, wait = 0.3 })
		eq(Call.stats.offers, 1, rider .. ", third try: everybody")
		w:advance(3)
	end
	ok(first > 3 and first < 25, "about three in ten answer at once (" .. first .. " of 40)")
	ok(second > first and second < 40, "more at the second try (" .. second .. ")")
	T.clean(w)
end)

test("call: marks, WUBER HOUR, close fares and very low ones stand as in a rider's booking", function()
	-- three free drivers stand before me, or not: then the first try gets no offer, or one
	local function answers(own, others)
		local w, d = driver(own)
		for i = 1, 3 do
			local o = {}
			for k, v in pairs(others) do o[k] = v end
			other(w, "Lock" .. string.char(96 + i) .. " Driver", o)
		end
		local n = 0
		for i = 1, 6 do
			d.W.Mod("Net.Call").reset()
			call(w, "Rider" .. string.char(96 + i) .. " Smith", { wait = 0.3 })
			n = n + d.W.Mod("Net.Call").stats.offers
		end
		T.clean(w)
		return n
	end
	eq(answers({ price = 40000 }, { price = 20000 }), 0, "4g against three at 2g")
	eq(answers({ price = 20000 }, { price = 40000 }), 6, "2g against three at 4g")
	local close = answers({ price = 30000 }, { price = 20000 })
	ok(close > 0 and close < 7, "3g against three at 2g is close: my turn now and then (" .. close .. " of 6)")
	eq(answers({ price = 10000 }, { price = 60000, ver = "3.0.3", mark = true }), 6, "three with an older release's gold mark, dearer: a mark is no turn")
	eq(answers({ price = 30000 }, { price = 110000, ver = "3.0.3", mark = true }), 6, "... nor above ten gold")
	eq(answers({ price = 20000 }, { price = 6000 }), 6, "three under 1g come after me")
	eq(answers({ price = 20000 }, { price = 20000, state = "busy" }), 6, "busy ones do not count")
	eq(answers({ price = 20000 }, { price = 20000, ahead = 1 }), 6, "nor those with a rider waiting")
	eq(answers({ price = 90000 }, { price = 20000, dest = "Gadgetzan" }), 6, "nor those of another place")
	eq(answers({ price = 90000 }, { price = 20000, ver = "2.9.21" }), 6, "nor those who can't answer a call")
end)

test("call: who has riders waiting answers from the second try on, after everybody free", function()
	local w, d = driver({ ahead = 1, queue = 1 })
	call(w, "Ann Rider")
	eq(offers(w, "Ann Rider"), 0, "the first try")
	call(w, "Ann Rider", { try = 2 })
	eq(offers(w, "Ann Rider"), 1, "the second")
	T.clean(w)
end)

test("call: a guild ride on the house is offered at once, and by whisper I am asked myself", function()
	local w, d, b = driver({ price = 90000 })
	for i = 1, 9 do other(w, "Lock" .. string.char(96 + i) .. " Driver") end
	w:advance(12) -- (they get my D first)
	call(w, "Ann Rider")
	eq(offers(w, "Ann Rider"), 0, "nine cheaper ones stand before me")
	call(w, "Ann Rider", { id = "ab13" }, d)
	eq(offers(w, "Ann Rider"), 1, "a favourite's call by whisper is answered")
	eq(count(w, "Z", "WHISPER") + count(w, "K", "WHISPER"), 0, "with the offer alone")
	b.guildHouse = true
	d.W.InMyGuild = function(n) return n == "Gil Mate" end
	call(w, "Ben Rider")
	call(w, "Gil Mate")
	eq(offers(w, "Ben Rider"), 0, "no guild of mine")
	eq(offers(w, "Gil Mate"), 1, "a member of my guild")
	T.clean(w)
end)

test("call: made-up calls make a driver neither noisy nor blind", function()
	local w, d = driver()
	local Call = d.W.Mod("Net.Call")
	-- one player, ever new ids
	for i = 1, 20 do call(w, "Ann Rider", { id = ("a%03d"):format(i), wait = 1.5 }) end
	eq(Call.stats.offers, Call.K.EACH, "one player gets three a minute")
	ok(offers(w, "Ann Rider") <= Call.K.EACH, "... and no more go out")
	ok(Call.stats.heard <= Call.K.CALLS, "and is read six times")
	-- many players at once
	local D0 = count(w, "D", "CHANNEL")
	for i = 1, 60 do call(w, "Fake" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26)) .. " Name", { id = ("b%03d"):format(i), wait = 0.2 }) end
	w:advance(20)
	eq(Call.stats.offers, Call.K.OFFERS, "twelve offers a minute in all")
	ok(count(w, "D", "WHISPER") <= Call.K.OFFERS, "... and no more go out")
	ok(count(w, "D", "CHANNEL") - D0 >= 1 and count(w, "D", "CHANNEL") - D0 <= 3, "then the ordinary D on the channel, for all (" .. count(w, "D", "CHANNEL") - D0 .. ")")
	w:advance(70)
	call(w, "Zoe Rider")
	eq(offers(w, "Zoe Rider"), 1, "a minute later a rider is answered again")
	T.clean(w)
end)

test("call: more callers than are remembered push nobody out and cost nothing", function()
	local w, d = driver()
	local Call = d.W.Mod("Net.Call")
	Call.K.KNOWN_MAX = 5
	for i = 1, 9 do call(w, "Fake" .. string.char(96 + i) .. " Name", { place = "Gadgetzan", wait = 0.1 }) end
	eq(Call.stats.heard, 5, "five are read")
	eq(Call.stats.full, 4, "the others get the ordinary D on the channel")
	w:advance(130)
	Call.K.LOOKS = 2
	for i = 1, 3 do call(w, "More" .. string.char(96 + i) .. " Name", { place = "Gadgetzan", wait = 0.1 }) end
	eq(Call.stats.heard, 7, "nor are more worked out in a minute than there is time for")
	Call.K.LOOKS = 120
	w:advance(130)
	call(w, "Ann Rider")
	eq(offers(w, "Ann Rider"), 1, "later there is room again")
	T.clean(w)
end)

test("call: a driver passes a call on to the three best they know, once", function()
	local w, d = driver({ dest = "Gadgetzan" })
	other(w, "Lowa Driver", { price = 20000 }) other(w, "Lowb Driver", { price = 20000 }) other(w, "Lowc Driver", { price = 20000 })
	other(w, "Dear Driver", { price = 90000 }) other(w, "Old Driver", { price = 10000, ver = "2.9.21" }) other(w, "Far Driver", { dest = "Orgrimmar" })
	call(w, "Ann Rider", { ten = "+", proof = "1", try = 2 }, d)
	local to = {}
	for _, e in ipairs(T.msgs(w, "Q", NAME, "WHISPER")) do
		local f = T.fields(e)
		if f[7] == "w" then
			to[#to + 1] = e.target
			eq(table.concat({ f[6], f[8], f[9], f[10], f[11], f[12], f[13] }, "~"), "Ratchet~2~3.0.0~ab12~~Ann Rider~", "as it came, with the caller's name, and no wish for a mark's proof")
		end
	end
	table.sort(to)
	eq(table.concat(to, ","), "Lowa Driver,Lowb Driver,Lowc Driver", "to the best three who can answer")
	call(w, "Ann Rider", { ten = "+", try = 2 }, d)
	eq(d.W.Mod("Net.Call").stats.passed, 3, "the same try again: not again")
	for i = 1, 6 do call(w, "Fake" .. string.char(96 + i) .. " Name", { ten = "+", wait = 0.2 }, d) end
	eq(d.W.Mod("Net.Call").stats.passed, d.W.Mod("Net.Call").K.PASSES, "nine whispers a minute at most")
	eq(offers(w, "Ann Rider"), 0, "I drive elsewhere")
	T.clean(w)
end)

test("call: on the channel a call that is to be passed on does not go to those who heard it there", function()
	local w, d = driver({ dest = "Gadgetzan" })
	other(w, "Here Driver")
	call(w, "Ann Rider", { ten = "+" })
	ok(#d.W.Mod("Net.ChannelSlots").openThere(w.channel:lower()) == 1, "one is known there")
	eq(d.W.Mod("Net.Call").stats.passed, 0, "they are on that name themselves")
	call(w, "Ben Rider")
	eq(d.W.Mod("Net.Call").stats.passed, 0, "and without the sign nothing is passed on")
	T.clean(w)
end)

test("call: one that was passed on is answered to the caller, and a bad name gains nothing", function()
	local w, d = driver({ price = 90000 })
	for i = 1, 9 do other(w, "Lock" .. string.char(96 + i) .. " Driver") end
	w:advance(12)
	call(w, "Pat Driver", { ten = "Ann Rider" }, d)
	eq(offers(w, "Ann Rider"), 1, "the caller gets my D, whatever my place in the order")
	eq(offers(w, "Pat Driver"), 0, "not who passed it on")
	call(w, "Pau Driver", { ten = "Ann Rider" }, d)
	eq(offers(w, "Ann Rider"), 1, "passed on by two: one answer")
	local Call = d.W.Mod("Net.Call")
	Call.reset()
	local n = count(w, "D", "WHISPER")
	for i, bad in ipairs({ "x", "Ann|cffRider", "123 456", NAME, ("Long"):rep(20) .. " Name", "Pix Driver" }) do
		call(w, i == 6 and "Pix Driver" or "Pat Driver", { ten = bad, id = "c00" .. i, wait = 0.3 }, d)
	end
	call(w, "Pat Driver", { ten = "Cat Rider", id = "c009" }) -- on the channel nobody names another
	eq(count(w, "D", "WHISPER"), n, "no whisper to a bad name, to myself, to the sender, or for a name said on the channel")
	Call.reset()
	for i = 1, 12 do call(w, "Pat Driver", { ten = "Fake" .. string.char(96 + i) .. " Name", id = ("d%03d"):format(i), wait = 0.2 }, d) end
	eq(Call.stats.offers, Call.K.FROM, "one player can make me whisper to six names a minute")
	T.clean(w)
end)

test("call: an older version wants the proof of a mark along with the offer: it gets the offer, and nothing else", function()
	local w, d = driver()
	local function got(name)
		local kinds = {}
		for _, e in ipairs(w:messages(nil, NAME, "WHISPER")) do
			if tostring(e.target):find(name, 1, true) then kinds[#kinds + 1] = T.fields(e)[1] end
		end
		return table.concat(kinds, " ")
	end
	call(w, "Ann Rider", { ver = "3.0.3", wait = 15 })
	call(w, "Ben Rider", { ver = "3.0.3", proof = "1", id = "ab13", wait = 15 })
	eq(got("Ann Rider"), "D", "control: a call without the wish")
	eq(got("Ben Rider"), "D", "with it")
	eq(d.W.Mod("Net.Call").stats.offers, 2, "both counted")
	eq(#w.errors, 0, tostring(w.errors[1]))
	T.clean(w)
end)

test("call: without a call a driver sends what they sent before", function()
	-- the same evening twice, once as if the module were not there (a /reload on top of the older file list)
	local function evening(without)
		local w, d = driver()
		if without then for k in pairs(d.W.Mod("Net.Call")) do d.W.Mod("Net.Call")[k] = nil end end
		math.randomseed(7)
		other(w, "Locka Driver") other(w, "Lockb Driver", { ver = "2.9.21" })
		w:inject("Ann Rider", "Q~1~~~~~~~2.9.21~ab12", "CHANNEL", nil, nil, w.channel)
		w:advance(3)
		w:inject("Ben Rider", "Q~1~0~~~~~~2.9.21", "WHISPER", d)
		w:advance(3)
		w:inject("Cat Rider", "Q~1~1~~~~l~~2.9.21", "WHISPER", d)
		w:advance(3)
		w:inject("Dan Rider", "Q~1~~~~Ratchet~w~1~2.9.21~cd34", "CHANNEL", nil, nil, w.channel) -- (a "w" from an older version)
		w:advance(40)
		local out = {}
		for _, e in ipairs(w.addonLog) do
			if e.from == NAME or e.sender == NAME then out[#out + 1] = tostring(e.chat) .. " " .. tostring(e.target) .. " " .. tostring(e.text):gsub("~14%d%d%d%d%d~", "~N~") end
		end
		T.clean(w)
		return table.concat(out, "\n")
	end
	local with, before = evening(false), evening(true)
	ok(#before > 100, "there was something to compare")
	eq(with, before, "byte for byte the same")
end)

test("call: nobody can call unless a test build switches it on", function()
	local function rider(marked)
		local w = T.newWorld()
		w.channelCycle, w.channelSlots = true, true
		local r = T.rider(w, T.TESTCHAR)
		r.testBuild = marked
		r.W.VERSION = "3.0.0"
		T.settle(w)
		return w, r
	end
	local w, r = rider(false)
	eq(r.W.CALL_TEST, false, "off as built")
	local row, why = r.W.Mod("Net.Call").start("Ratchet")
	eq(row, nil, "no call") eq(why, "off", "and why")
	r.W.CALL_TEST = true
	eq(r.W.Mod("Net.Call").start("Ratchet"), nil, "nor with the switch alone, in a published build")
	T.clean(w)
	w, r = rider(true)
	eq(r.W.Mod("Net.Call").start("Ratchet"), nil, "nor in a test build with the switch off")
	local d = T.driver(w, NAME, { netOnly = true })
	d.W.VERSION = "3.0.0"
	d.W.SetLocalDriver(function() return d.W.Char().drive and { dest = "Ratchet", price = 20000, state = "open", team = 3, seats = 4, queue = 0 } or nil end)
	w:advance(15)
	d.W.SetDriving(true)
	w:advance(8)
	r.W.CALL_TEST = true
	r.W.UI.Show()
	w:advance(3)
	r.W.drivers = {}
	row = r.W.Mod("Net.Call").start("Ratchet")
	ok(row, "a marked build with the switch on calls")
	eq(select(2, r.W.Mod("Net.Call").start("Ratchet")), "calling-now", "one at a time")
	w:advance(5)
	local sent
	for _, e in ipairs(T.msgs(w, "Q", T.TESTCHAR, "CHANNEL")) do local f = T.fields(e) if f[7] == "w" then sent = f end end
	ok(sent, "the call went on the channel")
	eq(table.concat({ sent[6], sent[7], sent[8], sent[9], sent[13] }, "~"), "Ratchet~w~1~3.0.0~1", "the fields a driver reads")
	ok(sent[10]:match("^%w%w%w%w$"), "and an id")
	eq(row.offers, 1, "one offer")
	ok(row.first and row.first < 5, "within five seconds (" .. tostring(row.first) .. ")")
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "nobody was asked for a ride")
	w:advance(15)
	eq(r.W.Mod("Net.Call").callsNow(), false, "it ends by itself")
	eq(#r.W.Mod("Net.Call").calls, 1, "and is kept for the report")
	ok(r.W.Mod("Net.Call").start("Everlook"), "a second one, for a place nobody goes to")
	w:advance(20)
	local two = r.W.Mod("Net.Call").calls[2]
	eq(table.concat({ r.W.Mod("Net.Call").tally() }, ","), "2,1", "one of two within five seconds")
	eq(two.offers, 0, "no offer") eq(two.tries, 3, "three tries")
	T.clean(w)
end)
