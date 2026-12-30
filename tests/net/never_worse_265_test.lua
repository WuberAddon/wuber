-- 2.6.5, the never-worse grid (13 Dec 2026): what was left once the cold rider joined WuberNet again.
-- B: a new or reloaded rider with one or two free channel slots never joined (the plan kept two spare for everybody).
-- C: a cold rider's first driver took 20-40 s on a live WuberNet (riders never send there): the cold ask. A rider who lists
--    nobody sends ONE channel Q with a request id; a few drivers chosen by a hash answer it by whisper (D, then a table
--    tagged with the id), within a budget.
-- 10: a list of channels none of which is known as the game's no longer waits the whole minute.
-- A: a rider with no voice whose name gives nothing (a join that did not take, no echo) steps on to the next name.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local DNAMES = { "Ash", "Birch", "Clay", "Dale", "Elm", "Frost", "Gorse", "Heath", "Iris", "Jade" }
local SUR = { "Ashvale", "Brook", "Corrin", "Dunmore" }

local function slotsWorld(seed)
	local w = T.newWorld({ realm = H.FOUNDER_REALM, seed = seed or 7 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function addDrivers(w, n, at)
	local out = {}
	for i = 1, n do
		local name = "Driver " .. DNAMES[(i - 1) % #DNAMES + 1] .. SUR[math.floor((i - 1) / #DNAMES) % #SUR + 1]
		local d = w:addClient(name, { spot = at or "Ratchet", class = "WARLOCK", faction = "Horde", lockEngine = true })
		T.netOnly(d)
		d.W.SetDriving(true)
		out[i] = d
	end
	return out
end

-- Seconds until the rider lists a driver (nil: not within limit).
local function firstListed(w, r, limit)
	for s = 1, limit do
		w:advance(1)
		if next(r.W.drivers) then return s end
	end
	return nil
end

local function stats(c) return c.W.Mod("Net.ChannelSlots").status().stats end

local function coldAnswers(ds)
	local n = 0
	for _, d in ipairs(ds) do n = n + (stats(d).coldAnswers or 0) end
	return n
end

---------------------------------------------------------------------------
-- B: one or two free slots
---------------------------------------------------------------------------
local function slotScene(free)
	local w = slotsWorld(7)
	addDrivers(w, 3)
	w:advance(60)
	-- a brand-new Horde rider who already sits in 20 - free channels (guild, trade groups, addons' own)
	local r = w:addClient("Nora Frost", { spot = "Orgrimmar", class = "MAGE", faction = "Horde", channels = 20 - free })
	w:advance(5)
	r.W.UI.Toggle(true)
	return w, r, firstListed(w, r, 60)
end

test("never worse 265 B: a new rider with one free channel slot joins her one name and lists a driver within 60 s (2.6.4: 3 s)", function()
	local w, r, found = slotScene(1)
	ok(found ~= nil, "a driver listed with 1 free slot (" .. tostring(found) .. ")")
	ok(r.W.OnNetwork(), "she is in her name")
	ok(#r.player.channels <= 20, "never past the game's limit")
	T.clean(w)
end)

test("never worse 265 B: a new rider with two free channel slots lists a driver within 60 s (2.6.4: 3 s)", function()
	local w, r, found = slotScene(2)
	ok(found ~= nil, "a driver listed with 2 free slots (" .. tostring(found) .. ")")
	T.clean(w)
end)

test("never worse 265 B: no free slot at all: the rider joins nothing", function()
	local w, r = slotScene(0)
	eq(r.W.OnNetwork(), false, "not in a name with 20 channels already")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- C: the cold ask
---------------------------------------------------------------------------
test("never worse 265 C: a new rider on a live WuberNet with six open drivers lists one within 10 s of opening (2.6.4: 3 s)", function()
	local w = slotsWorld(7)
	local ds = addDrivers(w, 6)
	w:advance(90)
	local r = w:addClient("Nora Frost", { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	w:advance(5)
	r.W.UI.Toggle(true)
	local found = firstListed(w, r, 10)
	ok(found ~= nil, "a driver listed within 10 s of opening (" .. tostring(found) .. ")")
	ok(stats(r).coldAsks >= 1, "her cold ask went")
	ok(coldAnswers(ds) <= 3, "a few drivers answered, not all six (" .. coldAnswers(ds) .. ")")
	T.clean(w)
end)

test("never worse 265 C: a lone driver answers a cold rider within 10 s", function()
	local w = slotsWorld(11)
	local ds = addDrivers(w, 1)
	w:advance(90)
	local r = w:addClient("Nora Frost", { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	w:advance(5)
	r.W.UI.Toggle(true)
	local found = firstListed(w, r, 10)
	ok(found ~= nil, "the lone driver listed within 10 s (" .. tostring(found) .. ")")
	w:advance(4) -- (3.0.0: her word on the channel is there first, her list by whisper a moment later)
	eq(coldAnswers(ds), 1, "her one answer")
	T.clean(w)
end)

test("never worse 265 C: forty open drivers: about two answer one cold ask", function()
	local w = slotsWorld(13)
	local ds = addDrivers(w, 40)
	w:advance(120)
	local before = coldAnswers(ds)
	local r = w:addClient("Nora Frost", { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	w:advance(5)
	r.W.UI.Toggle(true)
	local found = firstListed(w, r, 10)
	w:advance(10)
	local n = coldAnswers(ds) - before
	ok(found ~= nil, "a driver listed within 10 s (" .. tostring(found) .. ")")
	ok(n >= 1 and n <= 4, "about two of forty answered (" .. n .. ")")
	T.clean(w)
end)

test("never worse 265 C: a restart wave of 50 riders keeps every driver within her cold-answer budget", function()
	local w = slotsWorld(17)
	local ds = addDrivers(w, 5)
	w:advance(90)
	local rs = {}
	for i = 1, 50 do
		rs[i] = w:addClient("Rider " .. DNAMES[(i - 1) % #DNAMES + 1] .. SUR[math.floor((i - 1) / #DNAMES) % #SUR + 1] .. "x",
			{ spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	end
	w:advance(5)
	for _, r in ipairs(rs) do r.W.UI.Toggle(true) end
	w:advance(55)
	local K = ds[1].W.Mod("Net.ChannelSlots").K
	for _, d in ipairs(ds) do
		ok((stats(d).coldAnswers or 0) <= K.COLD_BUDGET, d.player.name .. " within her budget (" .. tostring(stats(d).coldAnswers) .. ")")
	end
	local listed = 0
	for _, r in ipairs(rs) do if next(r.W.drivers) then listed = listed + 1 end end
	ok(listed == #rs, "every rider lists a driver within a minute (" .. listed .. "/" .. #rs .. ")")
	T.clean(w)
end)

test("never worse 265 C: a troll sending 100 cold Qs keeps the drivers within their budget", function()
	local w = slotsWorld(19)
	local ds = addDrivers(w, 3)
	w:advance(90)
	local W = ds[1].W
	for i = 1, 100 do
		local who = "Troll" .. string.char(97 + (i - 1) % 26) .. string.char(97 + math.floor((i - 1) / 26))
		local text = W.Encode("Q", "", "", "", "", "", "", "2.6.5", string.format("t%03d", i))
		for _, d in ipairs(ds) do
			d:fire("CHAT_MSG_ADDON", W.PREFIX, text, "CHANNEL", who, nil, nil, d.W.ChannelIndex(), d.W.CHANNEL)
		end
		w:advance(0.3)
	end
	w:advance(10)
	local K = W.Mod("Net.ChannelSlots").K
	for _, d in ipairs(ds) do
		ok((stats(d).coldAnswers or 0) <= K.COLD_BUDGET, d.player.name .. " within her budget (" .. tostring(stats(d).coldAnswers) .. ")")
	end
	T.clean(w)
end)

-- The rider's side of the answer, message by message (a bot driver: the order is ours to choose).
local SPOT, NEW = "Ratchet", "2.6.5"
local function dText(price) return "D~1~" .. SPOT .. "~1413~500~500~" .. price .. "~~open~1~0~~" .. NEW .. "~~~~Stormrage" end
local function zText(r, id, rows)
	local fields = r.W.Mod("Net.RingList").buildZ("f", rows, nil, SPOT, id)
	return r.W.Encode("Z", unpack(fields))
end
local function row(name, price) return { name = name, state = "o", price = price or 6000, age = 3, mark = 1, place = SPOT } end

local function coldRider(seed)
	local w = T.newWorld({ seed = seed })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists, version = NEW, packed = true, codes = true, turn = true })
	w:splitChannel(r, "lonely")
	for _, n in ipairs({ "Bran Ashvale", "Cora Brook", "Dell Corrin", "Eda Dunmore", "Finn Ashvale" }) do w:addBot(n, { spot = SPOT }) end
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(2)
	return w, r
end
local function key(r, n) return r.W.Key(n) end

test("never worse 265 C: Z before D: the tagged table's rows come first, her D then lists her", function()
	local w, r = coldRider(3)
	r.W.Mod("Net.ChannelSlots").coldSet("ab12")
	w:inject("Bran Ashvale", zText(r, "ab12", { row("Bran Ashvale", 5000), row("Cora Brook", 6000) }), "WHISPER", r)
	w:advance(1)
	ok(r.W.drivers[key(r, "Cora Brook")] ~= nil, "Cora listed from the tagged table")
	w:inject("Bran Ashvale", dText(5000), "WHISPER", r)
	w:advance(1)
	local b = r.W.drivers[key(r, "Bran Ashvale")]
	ok(b ~= nil and not b.told, "Bran listed first-hand by her D")
	T.clean(w)
end)

test("never worse 265 C: D before Z: her D lists her, the tagged table adds the others", function()
	local w, r = coldRider(4)
	r.W.Mod("Net.ChannelSlots").coldSet("cd34")
	w:inject("Bran Ashvale", dText(5000), "WHISPER", r)
	w:advance(1)
	ok(r.W.drivers[key(r, "Bran Ashvale")] ~= nil, "Bran listed by her D")
	w:inject("Bran Ashvale", zText(r, "cd34", { row("Bran Ashvale", 5000), row("Cora Brook", 6000) }), "WHISPER", r)
	w:advance(1)
	ok(r.W.drivers[key(r, "Cora Brook")] ~= nil, "Cora listed from the tagged table")
	T.clean(w)
end)

test("never worse 265 C: a tagged table after the request expired, an untagged unasked one, a wrong id: all ignored", function()
	local w, r = coldRider(5)
	local CS = r.W.Mod("Net.ChannelSlots")
	w:inject("Bran Ashvale", zText(r, nil, { row("Bran Ashvale"), row("Cora Brook") }), "WHISPER", r)
	w:advance(1)
	eq(r.W.drivers[key(r, "Cora Brook")], nil, "an unasked table builds no row")
	CS.coldSet("ef56")
	w:inject("Bran Ashvale", zText(r, "zz99", { row("Bran Ashvale"), row("Cora Brook") }), "WHISPER", r)
	w:advance(1)
	eq(r.W.drivers[key(r, "Cora Brook")], nil, "a table tagged with another id builds no row")
	w:advance(CS.K.COLD_KEEP + 2)
	w:inject("Bran Ashvale", zText(r, "ef56", { row("Bran Ashvale"), row("Cora Brook") }), "WHISPER", r)
	w:advance(1)
	eq(r.W.drivers[key(r, "Cora Brook")], nil, "a late table builds no row")
	T.clean(w)
end)

test("never worse 265 C: one cold request takes tables from three drivers at most", function()
	local w, r = coldRider(6)
	r.W.Mod("Net.ChannelSlots").coldSet("gh78")
	local senders = { "Bran Ashvale", "Cora Brook", "Dell Corrin", "Eda Dunmore" }
	for i, s in ipairs(senders) do
		w:inject(s, zText(r, "gh78", { row(s), row("Finn Ashvale", 6000 + i) }), "WHISPER", r)
		w:advance(0.5)
	end
	w:advance(1)
	eq(r.W.Mod("Net.ChannelSlots").status().stats.coldTaken, 3, "three senders taken")
	T.clean(w)
end)

test("never worse 265 C: a cold ask carries fields 4 to 6 empty (2.6.4 reads them) and the id as field 8", function()
	local w = slotsWorld(23)
	addDrivers(w, 2)
	w:advance(90)
	local r = w:addClient("Nora Frost", { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	w:advance(5)
	r.W.UI.Toggle(true)
	w:advance(8)
	local qs = T.msgs(w, "Q", r.player.name, "CHANNEL")
	ok(#qs >= 1 and #qs <= 2, "one or two channel Qs (" .. #qs .. ")")
	local _, _, f = r.W.Decode(qs[1].text)
	eq((f[4] or "") .. (f[5] or "") .. (f[6] or ""), "", "fields 4 to 6 empty")
	ok(type(f[8]) == "string" and f[8]:match("^%w%w%w%w$") ~= nil, "a request id as field 8 (" .. tostring(f[8]) .. ")")
	T.clean(w)
end)

test("never worse 265 C: the channel Q is not counted in the rate that holds the drivers' D", function()
	local w = slotsWorld(29)
	local ds = addDrivers(w, 1)
	w:advance(60)
	local Sc = ds[1].W.Mod("Net.ChannelScale")
	local before = Sc.rate()
	local W = ds[1].W
	for i = 1, 30 do
		local text = W.Encode("Q", "", "", "", "", "", "", "2.6.5", string.format("q%03d", i))
		ds[1]:fire("CHAT_MSG_ADDON", W.PREFIX, text, "CHANNEL", "Asker" .. string.char(96 + i % 26 + 1), nil, nil, W.ChannelIndex(), W.CHANNEL)
	end
	ok(Sc.rate() <= before, "thirty Qs add nothing to the D rate (" .. before .. " -> " .. Sc.rate() .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 10: the game's channels under names we do not read
---------------------------------------------------------------------------
test("never worse 265 10: channels in, none of them known as the game's: the join does not wait the minute", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { channels = 0 })
	r.player.channels[1] = { index = 1, name = "Plauderecke" } -- (names no table of ours knows: a client of another language)
	r.player.channels[2] = { index = 2, name = "Marktplatz" }
	local joined
	for s = 1, 40 do
		w:advance(1)
		if r.W.OnNetwork() then joined = s break end
	end
	ok(joined ~= nil and joined <= 15, "joined within 15 s, not after the minute (" .. tostring(joined) .. ")")
	ok(r.W.ChannelIndex() > 2, "after the channels already there (/" .. tostring(r.W.ChannelIndex()) .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A: a dead first name
---------------------------------------------------------------------------
test("never worse 265 A: a rider with no voice whose cold ask does not come back on a silent name sets it aside", function()
	local w = slotsWorld(31)
	local r = w:addClient("Nora Frost", { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	w:advance(10)
	local first = r.W.Mod("Net.Channels").Name(1)
	w:muteChannel(first, r, true) -- (her sends arrive nowhere, her own echo neither; her join takes)
	r.W.UI.Toggle(true)
	w:advance(30)
	ok((stats(r).steps or 0) >= 1, "her silent first name was set aside (" .. tostring(stats(r).steps) .. ")")
	ok(r.W.CHANNEL ~= first, "she went on to the next name (" .. tostring(r.W.CHANNEL) .. ")")
	T.clean(w)
end)
