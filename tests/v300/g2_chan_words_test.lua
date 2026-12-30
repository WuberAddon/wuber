-- 3.0.0: whose word a message is. A player of the same name on another server, a rider of another realm type, a whispered player who is
-- offline: none of them changes what the riders see of an open driver, or what this account can send.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ANITA, TESTCHAR, HERE, THERE = T.ANITA, T.TESTCHAR, "Stormrage", "Doomhammer"

local function key(c) return c.W.Key(c.player.name) end
local function clockOf(c) return c.env.GetServerTime() - c.W.Mod("Net.Transport").ORDER.DAY0 end
local function beacon(n, o)
	local f = { "Orgrimmar", "1413", "500", "500", "20000", "", "open", "3", "4", "H", "3.0.0", "", "0", "1", HERE, "1" }
	for i = 17, 29 do f[i] = "" end
	f[26], f[29] = tostring(n), "A"
	for i, v in pairs(o or {}) do f[i] = v end
	return "D~1~" .. table.concat(f, "~")
end
local function world(seed)
	local w = T.newWorld({ seed = seed or 1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

test("v300 words: a D that is turned away puts none of the driver's own later words aside", function()
	for what, wrong in pairs({ faction = { [10] = "A" }, ["realm type"] = { [29] = "B", [15] = THERE }, ["fare too low"] = { [5] = "1" } }) do
		local w = world(3)
		local r = T.rider(w, TESTCHAR)
		w:addBot("Bran Ashvale")
		T.settle(w, 40)
		r.env.GetRealmName = function() return HERE end
		ok(r.W.SetRuleset("EU-PvE"), "control: my realm type")
		r.W.UI.Toggle()
		w:advance(10)
		local function say(text) w:inject("Bran Ashvale", text, "CHANNEL", nil, nil, r.W.CHANNEL) w:advance(1) end
		local function price() local d = r.W.drivers[r.W.Key("Bran Ashvale")] return d and d.price end
		say(beacon(clockOf(r) + 60, wrong))
		eq(price(), nil, what .. ": no driver for this rider")
		say(beacon(clockOf(r)))
		eq(price(), 20000, what .. ": the driver's own word, with a lower number, is read")
		say(beacon(clockOf(r) - 3, { [5] = "30000" }))
		eq(price(), 20000, what .. ": and still puts an older one of theirs aside")
		T.clean(w)
	end
end)

test("v300 words: a closing word under the driver's name that the driver never sent is answered, whatever its number; their own is not", function()
	local w = world(4)
	local d, r = T.driver(w, ANITA), T.rider(w, TESTCHAR)
	T.settle(w, 40)
	T.goOnline(d)
	r.W.UI.Toggle()
	w:advance(60)
	local k = key(d)
	ok(r.W.drivers[k], "setup: listed")
	local ORDER = d.W.Mod("Net.Transport").ORDER
	-- the driver told three players something by whisper: their numbers are ahead of the last one the channel heard
	for _ = 1, 3 do d.W.SendTo("Somebody Else", "X") end
	w:advance(6)
	d.W.SendBeacon()
	w:advance(3)
	local n = ORDER.last
	for _ = 1, 5 do ORDER.next() end
	local other, B = 0, d.W.Mod("Net.Beacons")
	local was = B.heardOther
	B.heardOther = function(...) other = other + 1 return was(...) end
	w:inject(ANITA, "X~1" .. ("~"):rep(26) .. (n + 2), "CHANNEL", nil, nil, d.W.CHANNEL)
	eq(r.W.drivers[k], nil, "control: the rider took it for the driver's word")
	eq(other, 1, "the driver knows it for another player's")
	local back
	for s = 1, 40 do w:advance(1) if r.W.drivers[k] then back = s break end end
	ok(back and back <= 35, "listed again after " .. tostring(back) .. " s")
	-- the driver's own words, a hundred of them, are never taken for another player's, nor the last ones of before a /reload
	other = 0
	for _ = 1, 100 do d.W.SendBeacon() w:advance(5) end
	d.W.SetDriving(false)
	w:advance(5)
	eq(other, 0, "own words taken for another player's")
	local last = d.W.Char().orderLast
	ORDER.mine, ORDER.list, ORDER.last, ORDER.old, ORDER.loaded = {}, {}, 0, 0, false
	eq(ORDER.foreign(last, last + 100), false, "after a /reload the last one is still the driver's own")
	T.clean(w)
end)

test("v300 words: a rider of another realm type gets no whisper from a driver, and one of mine, or who names none, does", function()
	local w = world(1)
	local d = T.driver(w, "Bella Lock", { netOnly = true })
	T.settle(w, 40)
	ok(d.W.SetRuleset("EU-PvE"), "control: my realm type")
	d.W.SetLocalDriver(function()
		if d.W.Char().drive ~= true then return nil end
		return { dest = "Ratchet", price = 20000, state = "open", team = 3, seats = 4, queue = 0, service = "Bella" }
	end)
	d.W.SetDriving(true)
	w:advance(10)
	local n = 0
	local function answered(claim)
		n = n + 1
		local name = "Rider " .. ({ "Aa", "Bb", "Cc", "Dd" })[n]
		w:addBot(name)
		local was = #T.msgs(w, "D", "Bella Lock", "WHISPER")
		w:inject(name, table.concat({ "Q", "1", "", "", "", "", "", "", "3.0.0", "ab1" .. n, claim }, "~"), "CHANNEL", nil, nil, d.W.CHANNEL)
		w:advance(40)
		return #T.msgs(w, "D", "Bella Lock", "WHISPER") - was
	end
	eq(answered("H7055"), 0, "another realm type: nothing")
	eq(answered("A6939"), 1, "my realm type")
	eq(answered(""), 1, "not said")
	-- the same on a stop
	local Sp = d.W.Mod("Net.ChannelSpread")
	local asked, B = 0, d.W.Mod("Net.Beacons")
	local real = B.heardWhisperPing
	B.heardWhisperPing = function() asked = asked + 1 end
	local function stop(name, claim) Sp.heard("Q", name, d.W.Key(name), { "", "", "", "", "", "", "3.0.0", "cd12", claim }, Sp.Name(3), 0) end
	stop("Stop Aa", "H7055") eq(asked, 0, "a stop: another realm type")
	stop("Stop Bb", "A6939") eq(asked, 1, "a stop: mine")
	B.heardWhisperPing = real
	T.clean(w)
end)

test("v300 words: three whispers to players who are offline, before anything was sent, are not this account's fault", function()
	for _, code in ipairs({ "TargetOffline", "GeneralError" }) do
		local w = T.newWorld()
		local r = T.rider(w, TESTCHAR, { prepare = function(env)
			env.C_ChatInfo.SendAddonMessage = function() return T.H.SEND_RESULT[code] end
		end })
		T.settle(w)
		eq(r.W.net.sent, 0, "setup: nothing was sent yet")
		for _, n in ipairs({ "Ann Lock", "Bea Lock", "Cyd Lock", "Dan Lock" }) do r.W.SendTo(n, "Q") w:advance(3) end
		eq(r.W.net.cantSend == true, code == "GeneralError", code .. ": whether Wuber takes the account for one that can not send")
		T.clean(w)
	end
end)

test("v300 words: lists nobody could read, from players the rider never asked by name, do not end the lists for the session", function()
	local w = T.newWorld({ seed = 6 })
	local r = R.rider(w, TESTCHAR, { rewrite = R.onLists, version = "3.0.0", packed = true, codes = true, turn = true })
	w:splitChannel(r, "lonely")
	local names = { "Bran Ashvale", "Cora Brook", "Dell Corrin" }
	for _, n in ipairs(names) do w:addBot(n, { spot = "Ratchet" }) end
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(2)
	local Tr, TT = r.W.Mod("Net.RingTrust"), r.W.Mod("Net.RingTurn").TT
	local function bad(n, tag) w:inject(n, r.W.Encode("Z", "1", "f", "Ratchet", tag, "nonsense"), "WHISPER", r) w:advance(1) end
	r.W.Mod("Net.ChannelSlots").coldSet("ab12")
	for _, n in ipairs(names) do bad(n, "@ab12") bad(n, "@ab12") end
	eq(TT.asked[r.W.Key(names[1])] and TT.asked[r.W.Key(names[1])].why, "cold", "setup: taken as answers to the question on the channel")
	ok(Tr.listsOk(), "the lists stay on")
	-- three drivers this rider asked by name: a faulty version is about
	for _, n in ipairs(names) do TT.asked[r.W.Key(n)] = { at = r.env.GetTime(), rec = {}, why = "poll" } bad(n, "") end
	eq(Tr.listsOk(), false, "control: from three drivers asked by name they end")
	T.clean(w)
end)
