-- 2.9.0 GLOW UP, the count (Drive/Glow.lua): which paid rides add a bar, and how many.
-- lua5.1 tests/run.lua "glow count"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

-- a solo driver, open, nothing lit; d.ev lists DRIVE_GLOW (tier, wasTier, why)
local function solo()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	d.W.Drive.SetPrice(10000)
	T.goOnline(d)
	w:advance(1)
	d.W.Mod("Drive.Glow").reset()
	d.W.Char().glow = nil
	d.ev = {}
	d.W.Listen("DRIVE_GLOW", function(t, was, why) d.ev[#d.ev + 1] = { t, was, why } end)
	return w, d, d.W.Drive
end

local riderN = 0
-- a fresh rider row at this fare (a name nobody used before in this run)
local function row(d, price)
	riderN = riderN + 1
	local name = "Tip" .. string.char(96 + (riderN - 1) % 26 + 1) .. string.char(96 + math.floor((riderN - 1) / 26) % 26 + 1) .. "rider"
	local c = d.W.Drive.Create(name, "arrived", "whisper")
	c.price = price or 10000
	return name, c
end

local function bars(d)
	local g = d.W.Char().glow
	return g and g.bars or 0
end

local function setBars(d, n)
	d.W.Char().glow = { bars = n, road = 0, seen = d.env.time(), top = d.W.GLOW and 0 or 0, novas = 0,
		nova = n >= 10 and d.W.GLOW.NOVA_SECS or nil }
end

test("glow count: a 10 % tip adds one bar, 9 % adds none; nothing is said about the untipped ride", function()
	local w, d, DR = solo()
	local a = row(d, 10000)
	DR.Do("PAID", a, 10900) -- 9 %
	eq(bars(d), 0, "9 % of the fare: no bar")
	eq(#d.ev, 0, "no DRIVE_GLOW for a ride that does not count")
	eq(d.W.Char().glow, nil, "nothing saved: the glow stays nil")
	local b = row(d, 10000)
	DR.Do("PAID", b, 11000) -- 10 %
	eq(bars(d), 1, "10 % of the fare: one bar")
	eq(d.ev[1] and d.ev[1][1], 1, "DRIVE_GLOW tier 1 (LIT)")
	eq(d.ev[1] and d.ev[1][2], 0, "from 0")
	eq(d.ev[1] and d.ev[1][3], "tip", "why: tip")
	local c = row(d, 10000)
	DR.Do("PAID", c, 10000) -- no tip
	eq(bars(d), 1, "a ride with no tip changes nothing")
	eq(#d.ev, 1, "and fires nothing")
	-- the share is rounded up to a copper: 10 % of 10001 is 1000.1, so 1000 is not enough, 1001 is
	local e = row(d, 10001)
	DR.Do("PAID", e, 11001)
	eq(bars(d), 1, "1000c on a 10001c fare: under 10 % (rounded up to a copper)")
	DR.Do("PAID", e, 1)
	eq(bars(d), 2, "1001c: counts")
	T.clean(w)
end)

test("glow count: two part-payments that together reach 10 % count once; later money on the same ride adds nothing", function()
	local w, d, DR = solo()
	local a = row(d, 10000)
	DR.Do("PAID", a, 10500)
	eq(bars(d), 0, "5 % so far: nothing")
	DR.Do("PAID", a, 500)
	eq(bars(d), 1, "10 % in two payments: one bar")
	DR.Do("PAID", a, 1000)
	DR.Do("PAID", a, 2000)
	eq(bars(d), 1, "the same ride never counts twice")
	eq(#d.ev, 1, "one DRIVE_GLOW")
	-- the same rider's next ride (Drive.Queue resetRide: nothing paid yet) is a new ride
	local c = DR.Find(a)
	DR.ResetRide(c)
	c.price = 10000
	DR.Do("PAID", a, 12000)
	eq(bars(d), 2, "the rider's next ride counts again")
	T.clean(w)
end)

test("glow count: a part-payment that later reaches 5g adds the missing 2 bars (never a third count)", function()
	local w, d, DR = solo()
	local a = row(d, 10000)
	DR.Do("PAID", a, 11000)
	eq(bars(d), 1, "first: one bar")
	DR.Do("PAID", a, d.W.BALLER_TIP)
	eq(bars(d), 3, "the tip passed W.BALLER_TIP: the missing 2 bars")
	eq(d.ev[2] and d.ev[2][3], "baller", "why: baller")
	eq(d.ev[2] and d.ev[2][1], 2, "GLOWING")
	DR.Do("PAID", a, d.W.BALLER_TIP)
	eq(bars(d), 3, "more money on the same ride: nothing more")
	-- from BLAZING (6): one plain bar, then the BALLER rest still lifts a whole tier (to SUPERNOVA), as one BALLER ride
	setBars(d, 6)
	local b = row(d, 10000)
	DR.Do("PAID", b, 11000)
	eq(bars(d), 7, "6 + 1")
	DR.Do("PAID", b, d.W.BALLER_TIP)
	eq(bars(d), 10, "the BALLER rest: at least the next tier (SUPERNOVA)")
	ok(d.W.Char().glow.nova ~= nil, "SUPERNOVA started")
	T.clean(w)
end)

test("glow count: by hand, a crew ride, a crew payer, an own character, no customer row, price 0: never", function()
	local w, d, DR = solo()
	local a = row(d, 10000)
	DR.Do("PAID", a, 20000, "m")
	eq(bars(d), 0, "marked paid by hand: no")
	local b, cb = row(d, 10000)
	cb.crewRide = true
	DR.Do("PAID", b, 20000)
	eq(bars(d), 0, "a crew ride: no")
	local c = row(d, 10000)
	table.insert(DR.char().crew, { name = c, role = "lock", app = true })
	DR.Do("PAID", c, 20000)
	eq(bars(d), 0, "a payer in the crew: no")
	local e = row(d, 10000)
	d.W.db.chars[d.W.Key(e)] = {}
	DR.Do("PAID", e, 20000)
	eq(bars(d), 0, "one of the player's own characters: no")
	DR.Do("PAID", "Nobodyonlist", 20000)
	eq(bars(d), 0, "no customer row: no")
	local f = row(d, 0)
	DR.Do("PAID", f, 20000)
	eq(bars(d), 0, "price 0: no")
	eq(#d.ev, 0, "no DRIVE_GLOW at all")
	local g = row(d, 10000)
	DR.Do("PAID", g, 20000)
	eq(bars(d), 1, "and an ordinary tipped ride after them counts")
	T.clean(w)
end)

test("glow count: tiers at 1, 3, 6, 10 bars; bars never pass 10; GlowInfo and the lines follow", function()
	local w, d, DR = solo()
	local want = { 1, 1, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4 }
	for i = 1, #want do
		local a = row(d, 10000)
		DR.Do("PAID", a, 11000)
		eq(DR.GlowInfo().tier, want[i], "after " .. i .. " tipped rides: tier " .. want[i])
		ok(bars(d) <= 10, "bars never over 10")
	end
	eq(bars(d), 10, "10 bars at the top")
	eq(d.W.Char().glow.top, 4, "top: SUPERNOVA")
	eq(d.W.Char().glow.novas, 1, "SUPERNOVA reached once")
	for t = 0, 4 do eq(d.W.GlowTier(({ 0, 1, 3, 6, 10 })[t + 1]), t, "W.GlowTier at the tier's bars") end
	eq(d.W.GlowTier(2), 1, "2 bars: LIT")
	eq(d.W.GlowTier(9), 3, "9 bars: BLAZING")
	eq(d.W.GlowTier("X"), 4, "X: SUPERNOVA")
	setBars(d, 4)
	local info = DR.GlowInfo()
	eq(info.tier, 2, "4 bars: GLOWING")
	eq(info.toNext, 2, "2 to BLAZING")
	eq(info.left, nil, "no clock below SUPERNOVA: left is nil")
	eq(DR.GlowNext(info), "2 more tipped rides to BLAZING", "the next line")
	eq(DR.GlowProgress(info), "You're GLOWING: 2 more tipped rides to BLAZING", "the progress line")
	setBars(d, 5)
	eq(DR.GlowNext(DR.GlowInfo()), "1 more tipped ride to BLAZING", "one to go")
	setBars(d, 10)
	info = DR.GlowInfo()
	eq(info.nova, true, "SUPERNOVA: nova")
	eq(info.left, d.W.GLOW.NOVA_SECS, "SUPERNOVA: left is its clock, full (3600)")
	eq(info.toNext, nil, "nothing to the next tier at the top")
	eq(DR.GlowProgress(info), "You're SUPERNOVA: 60 min on the road. Each tipped ride adds 10.", "the SUPERNOVA line alone")
	d.W.Char().glow = nil
	eq(DR.GlowNext(DR.GlowInfo()), nil, "off: no line")
	eq(DR.GlowProgress(DR.GlowInfo()), nil, "off: no progress line")
	eq(DR.GlowName(3), "BLAZING", "the names")
	eq(DR.GlowName(0), nil, "no name for 0")
	T.clean(w)
end)

test("glow count: a BALLER tip from 0, 1, 2, 5, 6 and 9 bars lands on 3, 4, 5, 8, 10 and 10", function()
	local w, d, DR = solo()
	local from = { 0, 1, 2, 5, 6, 9 }
	local to = { 3, 4, 5, 8, 10, 10 }
	for i = 1, #from do
		if from[i] == 0 then d.W.Char().glow = nil else setBars(d, from[i]) end
		local a = row(d, 10000)
		DR.Do("PAID", a, 10000 + d.W.BALLER_TIP)
		eq(bars(d), to[i], "BALLER from " .. from[i] .. " lands on " .. to[i])
		eq(d.ev[#d.ev][3], "baller", "why: baller")
	end
	T.clean(w)
end)

test("glow count: a crew of two: the runner's window counts a tip the member took, once; the member has no glow", function()
	local H = T.H
	local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Miller"
	local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
	local function saved(me)
		local other = me == ANA and BEA or ANA
		return { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = me == ANA and "" or ANA, wizard = true } } }
	end
	local w = H.NewWorld({})
	local ana = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", saved = { Wuber = saved(ANA) } })
	local bea = w:addClient(BEA, { spot = "Undercity", class = "WARLOCK", saved = { Wuber = saved(BEA) } })
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:group({ ANA, BEA, DAN })
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(3)
	for _, c in ipairs({ ana, bea }) do
		c.W.Char().glow = nil
		c.W.Mod("Drive.Glow").reset()
		c.W.Drive.Do("ADD", DAN)
	end
	w:advance(2)
	for _, c in ipairs({ ana, bea }) do
		local row = c.W.Drive.Find(DAN)
		ok(row, c.player.name .. " lists the rider")
		if row then row.price = 10000 end
	end
	eq(ana.W.Drive.IsCaptain(), true, "Ana runs the crew")
	bea.W.Drive.Do("PAID", DAN, 12000)
	w:advance(2)
	local g = ana.W.Char().glow
	eq(g and g.bars, 1, "the runner's window counted the tip Bea took")
	eq(bea.W.Char().glow, nil, "the member's window keeps no glow of its own")
	eq(bea.W.Drive.GlowWire(), nil, "and sends none")
	ana.W.Drive.Do("PAID", DAN, 1000)
	w:advance(2)
	eq(ana.W.Char().glow.bars, 1, "the same ride, paid on another window: still one bar")
	T.clean(w)
end)

test("glow count: an old rider (2.8.1 code path) tipping a new driver in a real trade adds a bar; the rider sends nothing for it", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet", money = 500000, version = "2.8.1" })
	T.settle(w)
	local DR = d.W.Drive
	DR.SetPrice(10000)
	T.goOnline(d)
	w:advance(1)
	d.W.Char().glow = nil
	d.W.Mod("Drive.Glow").reset()
	w:botWhisper(TESTCHAR, d, "summon")
	w:advance(1)
	if not r.W.InGroup() then
		w:invite(d, TESTCHAR)
		w:advance(0.5)
		r.env.AcceptGroup()
		w:advance(1)
	end
	w:move(TESTCHAR, "Orgrimmar")
	DR.Do("ARRIVED", TESTCHAR)
	w:advance(3)
	local c = DR.customers[d.W.Key(TESTCHAR)]
	ok(c, "the rider is on the list")
	if c then c.price = 10000 end
	ok(r.player.trade or w:openTrade(r, d), "trade opened")
	w:typeTradeMoney(r.player, 0, 120, 0) -- 1g 20s: 20 % over the 1g fare
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(d.player)
	w:advance(2)
	local g = d.W.Char().glow
	eq(g and g.bars, 1, "the driver's own Wuber read the tip from the trade: one bar")
	T.clean(w)
end)
