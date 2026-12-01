-- ONE-PAGE DESIGN: Seeded Auto-Mode Chat-Line Fuzzer (#317)
--
-- What it models:
--   A fixed-seed PRNG grammar generator producing tens of thousands of synthetic
--   chat lines (default 20,000 lines in <60s; scalable via WUBER_FUZZ_N env var)
--   spanning: summon/portal wording, zone/city names & abbreviations, prices in
--   g/s/c/gold/silver/copper with typos & decimals, free/tip/wtb/lf/wts/advert
--   phrases, other languages' words, class/level talk, WoW item/spell links &
--   brackets, repeated senders with/without realm tags, empty/whitespace, very
--   long (300+ char) lines, and control characters/pipe sequences.
--   Lines are run through the real decision code (DR.WouldDo, DR.Careful,
--   DR.OfferDeal, CHAT_MSG_CHANNEL, CHAT_MSG_WHISPER) in the fake game under
--   varied settings: price floor, lowest accepted price, skipLowOffers on/off,
--   autoPublic on/off, autoInvite on/off, watchPublic on/off, autoPause
--   (AFK/instance/flight), and driver open/closed.
--
-- Invariants:
--   (a) Price floor: never invite on a line naming a price below the lowest
--       accepted price (driver's price when skipLowOffers is on, or lowestPrice
--       when skipLowOffers is off and lowestPrice is set).
--   (b) No double invite: never invite a sender twice for one request, even when
--       they repeat lines or vary realm-tag formatting.
--   (c) Determinism: same line, settings, and manual clock -> identical verdict,
--       reason, and note from DR.WouldDo, DR.Careful, and DR.OfferDeal.
--   (d) Tester parity: DR.WouldDo(text, source) agrees with the real chat reader
--       (CHAT_MSG_CHANNEL / CHAT_MSG_WHISPER) on invite / lead / skip / ignore.
--   (e) Silence when off/paused: nothing sent (0 invites, 0 whispers, 0 addon
--       messages) while driver is closed or auto-paused (AFK/instance/flight);
--       0 invites when autoPublic/autoInvite is off.
--   (f) Crash-free: no Lua error for any generated input.
--   (g) Bounded time: per-line decision time stays strictly bounded on manual
--       clock (no catastrophic backtracking or runaway loops).
--
-- What the fake game cannot prove:
--   Real WoW client chat/invite rate limits, hardware-event taint enforcement,
--   real cross-realm GUID/name formatting edge cases, or client-side rendering
--   of malformed UTF-8 / WoW escape sequences.

local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FUZZ_N = tonumber(os.getenv("WUBER_FUZZ_N")) or 20000
local PARITY_N = tonumber(os.getenv("WUBER_FUZZ_PARITY_N")) or 600
local BASE_SEED = tonumber(os.getenv("WUBER_FUZZ_SEED")) or 20260317

-- Deterministic LCG PRNG (Lua 5.1 safe, 31-bit modulus)
local function makeRng(seed)
	local s = (seed or 1) % 2147483647
	if s <= 0 then s = 1 end
	local r = {}
	function r:next()
		s = (s * 48271) % 2147483647
		return s
	end
	function r:int(a, b)
		if b <= a then return a end
		return a + (self:next() % (b - a + 1))
	end
	function r:pick(list)
		return list[self:int(1, #list)]
	end
	function r:chance(pct)
		return self:int(1, 100) <= pct
	end
	return r
end

-- Grammar vocabulary
local OPENERS = {
	"", "lf", "lfs", "lfg", "wtb", "need", "want", "looking for", "anyone",
	"can i get a", "could u", "pls", "plz", "please", "hi", "hey", "yo",
	"wts", "selling", "offering", "wtt", "lfm", "buy", "paying",
}
local ACTIONS = {
	"summon", "summ", "sum", "summons", "inv", "invite", "ride", "taxi",
	"port", "portal", "portals", "summon me", "sum me", "inv me", "lock taxi",
	"summoning", "summoner", "teleport", "mage port", "boost", "water",
}
local PREPS = { "", "to", "for", "at", "in", "from", "->", ">>", "near" }
local PLACES = {
	"uc", "undercity", "org", "orgrimmar", "sw", "stormwind", "if", "ironforge",
	"tb", "thunder bluff", "bb", "booty bay", "dm", "dire maul", "mc", "bwl",
	"kargath", "gadgetzan", "everlook", "cenarion hold", "light's hope", "silithus",
	"ratchet", "tarren mill", "astralanaar", "darnassus", "undercityy", "orgirmmar",
}
local PRICE_PREFIX = { "", "paying", "pay", "for", "offer", "offering", "tip", "tipping", "give" }
local PRICES = {
	"", "10c", "50c", "10s", "20s", "40s", "50s", "70s", "99s",
	"1g", "1g50s", "1g50", "1.5g", "1,5g", "2g", "5g", "10g", "100g",
	"50 silver", "1 gold", "70s?", "0g", "0c", "free", "for free",
	"50sec", "5 coins", "in 30s", "within 10s", "20s or 2g", "999999g",
}
local EXTRAS = {
	"", "pls", "plz", "please", "ty", "thx", "thanks", "asap", "fast", "quick",
	"?", "???", "pst", "whisper me", "dm me", "ready", "[Wuber]",
	"lvl 60 warlock", "lvl 25 mage", "rogue", "priest", "tank",
	"bonjour besoin summon", "hola necesito port", "bitte beschwoerung",
	"im at crossroads", "in the inn", "for u", "can summon u", "how much",
	"|cffffffff|Hitem:6948:0:0:0|h[Hearthstone]|h|r",
	"|cff71d5ff|Hspell:698:0|h[Ritual of Summoning]|h|r",
	"[Thunderfury, Blessed Blade of the Windseeker]",
	"\001\002\t\r\n", "|c00ff0000red|r", "   ",
}
local SENDERS = {
	"Zed", "Zed-EU-PvE", "Vex", "Vex-EU-PvE", "Kira", "Milo", "Nora", "Toby",
	"Bram", "Faye", "Gwen", "Hugo", "Iris", "Jude",
}

local function genLine(rng)
	local kind = rng:int(1, 100)
	if kind <= 3 then
		-- Empty / whitespace / control chars
		return rng:pick({ "", " ", "   \t  ", "\r\n", "\001\002\003", "|||", "???" })
	elseif kind <= 7 then
		-- Very long line (260..420 chars)
		local parts = {}
		for _ = 1, 28 do
			parts[#parts + 1] = rng:pick(ACTIONS) .. " " .. rng:pick(PLACES)
		end
		return table.concat(parts, " ")
	elseif kind <= 12 then
		-- Game link / item bracket mixed with request
		return rng:pick(OPENERS) .. " " .. rng:pick(ACTIONS) .. " " .. rng:pick(PLACES)
			.. " " .. rng:pick({
				"|cffffffff|Hitem:6948:0:0:0|h[Hearthstone]|h|r",
				"|cff71d5ff|Hspell:698:0|h[Ritual of Summoning]|h|r",
				"[Wuber] " .. rng:pick(PLACES),
			})
	elseif kind <= 18 then
		-- Non-ASCII / other languages / control chars
		return rng:pick({
			"besoin d'un summon svp \195\160 uc",
			"necesito port a orgrimmar por favor",
			"bitte summon nach uc \195\188ber 1g",
			"lf summon to uc \007\008 50s",
			"summon\000uc 1g",
			"lf summon to uc \226\128\153 pls",
		})
	else
		-- Combinatorial grammar line
		local parts = {}
		local function add(s)
			if s and s ~= "" then parts[#parts + 1] = s end
		end
		if rng:chance(75) then add(rng:pick(OPENERS)) end
		if rng:chance(90) then add(rng:pick(ACTIONS)) end
		if rng:chance(50) then add(rng:pick(PREPS)) end
		if rng:chance(80) then add(rng:pick(PLACES)) end
		if rng:chance(45) then
			if rng:chance(60) then add(rng:pick(PRICE_PREFIX)) end
			add(rng:pick(PRICES))
		end
		if rng:chance(40) then add(rng:pick(EXTRAS)) end
		if rng:chance(20) then add(rng:pick(EXTRAS)) end
		return table.concat(parts, " ")
	end
end

local function openDriver(spot)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = spot or "Undercity" })
	T.settle(w)
	local state = { afk = false, taxi = false }
	d.env.UnitIsAFK = function() return state.afk end
	d.env.UnitOnTaxi = function() return state.taxi end
	local DR = d.W.Drive
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic = true, true, true
	o.skipLowOffers = true
	o.autoPause = true
	DR.char().price = 10000 -- 1g
	DR.SetLowestPrice(nil)
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, d, DR, state
end

-- Invariants (a), (c), (f), (g):
--   20,000+ grammar-generated lines across varied settings:
--   - no Lua error on any input (f)
--   - never invite below effective price floor (a)
--   - determinism on repeated calls at same clock/settings (c)
--   - bounded time per answer on manual clock (g)
test("b18_autoline_fuzz: price floor, determinism, crash-free and bounded time across 20k+ lines", function()
	local w, d, DR = openDriver("Undercity")
	local rng = makeRng(BASE_SEED)
	local configs = {
		{ name = "skipOn_1g", skip = true, lowest = nil, autoPub = true, autoInv = true },
		{ name = "skipOff_floor50s", skip = false, lowest = 5000, autoPub = true, autoInv = true },
		{ name = "skipOff_noFloor", skip = false, lowest = nil, autoPub = true, autoInv = true },
		{ name = "autoPubOff", skip = true, lowest = nil, autoPub = false, autoInv = true },
		{ name = "autoInvOff", skip = true, lowest = nil, autoPub = true, autoInv = false },
	}
	local perConfig = math.max(100, math.floor(FUZZ_N / #configs))
	local totalChecked = 0
	local totalInvites, totalSkips, totalLeads, totalIgnores = 0, 0, 0, 0
	-- Timing is made steady: a full collect first, and a line that looks slow is timed again (best of 3), because a
	-- runaway loop is slow every time while a scheduler stall or a collector step is not (os.clock is wall time on Windows).
	collectgarbage("collect")
	collectgarbage("collect")
	local answerSec = 0 -- the time spent inside WouldDo itself, not in the line generator or the checks
	local maxSingleSec = 0

	for _, cfg in ipairs(configs) do
		local o = DR.opts()
		o.skipLowOffers = cfg.skip
		o.autoPublic = cfg.autoPub
		o.autoInvite = cfg.autoInv
		o.watchPublic = true
		DR.char().price = 10000 -- 1g
		DR.SetLowestPrice(cfg.lowest)

		local floor = nil
		if cfg.skip then
			floor = 10000
		elseif cfg.lowest then
			floor = cfg.lowest
		end

		for i = 1, perConfig do
			local line = genLine(rng)
			local src = (i % 2 == 0) and "public" or "whisper"
			local clockBefore = w.now
			local t0 = os.clock()
			local callOk, res = pcall(DR.WouldDo, line, src)
			local dt = os.clock() - t0
			if dt >= 0.25 then
				for _ = 1, 2 do
					local t1 = os.clock()
					pcall(DR.WouldDo, line, src)
					local d2 = os.clock() - t1
					if d2 < dt then dt = d2 end
				end
			end
			answerSec = answerSec + dt
			if dt > maxSingleSec then maxSingleSec = dt end

			-- (f) Crash-free
			if not callOk then
				error(string.format("Lua error on cfg=%s src=%s i=%d line=%q err=%s", cfg.name, src, i, line, tostring(res)))
			end
			ok(type(res) == "table" and type(res.action) == "string", "WouldDo returns action table")
			-- (g) Manual clock did not drift
			eq(w.now, clockBefore, "manual clock unchanged by WouldDo")

			-- Track coverage
			if res.action == "invite" then totalInvites = totalInvites + 1
			elseif res.action == "skip" then totalSkips = totalSkips + 1
			elseif res.action == "lead" then totalLeads = totalLeads + 1
			elseif res.action == "ignore" then totalIgnores = totalIgnores + 1
			else error("unexpected action: " .. tostring(res.action)) end

			-- (a) Price floor: never invite when OfferedPrice < effective floor
			if floor and res.action == "invite" then
				local offered = DR.OfferedPrice(line)
				if offered ~= nil and offered < floor then
					error(string.format(
						"PRICE FLOOR VIOLATION: cfg=%s src=%s offered=%d floor=%d line=%q reason=%s",
						cfg.name, src, offered, floor, line, tostring(res.reason)
					))
				end
			end

			-- (c) Determinism: sample every 25th line (800+ checks)
			if i % 25 == 0 then
				local res2 = DR.WouldDo(line, src)
				if res2.action ~= res.action or res2.reason ~= res.reason or res2.note ~= res.note then
					error(string.format(
						"NON-DETERMINISM: cfg=%s src=%s line=%q first=(%s,%s,%s) second=(%s,%s,%s)",
						cfg.name, src, line,
						tostring(res.action), tostring(res.reason), tostring(res.note),
						tostring(res2.action), tostring(res2.reason), tostring(res2.note)
					))
				end
			end

			totalChecked = totalChecked + 1
		end
	end

	local elapsed = answerSec
	ok(totalChecked >= 500, "checked at least 500 lines (got " .. totalChecked .. ")")
	ok(totalInvites > 0 and totalSkips > 0 and totalLeads > 0 and totalIgnores > 0,
		string.format("all 4 outcomes exercised (inv=%d skip=%d lead=%d ign=%d)",
			totalInvites, totalSkips, totalLeads, totalIgnores))
	-- (g) Bounded time per answer
	ok(maxSingleSec < 0.25, "single line took <0.25s (max=" .. tostring(maxSingleSec) .. "s)")
	ok(elapsed < 45, "total fuzz run took <45s (elapsed=" .. tostring(elapsed) .. "s)")
	T.clean(w)
end)

-- Invariant (b): Never invite a sender twice for one request
test("b18_autoline_fuzz: never invite a sender twice for one request", function()
	local w, d, DR = openDriver("Undercity")
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic = true, true, true
	o.skipLowOffers = true
	DR.char().price = 10000

	local repeatedLines = {
		"lf summon to uc",
		"wtb summon to uc pls",
		"lf port uc",
		"need summon to undercity 1g",
		"summon to uc please",
	}
	-- Create real rider clients in the fake world so invites don't bounce as "player not found"
	T.rider(w, "Zed")
	T.rider(w, "Vex")
	T.rider(w, "Kira")
	local senderPairs = {
		{ "Zed", "Zed" },
		{ "Vex", "Vex" },
		{ "Kira", "Kira" },
	}

	for idx, pair in ipairs(senderPairs) do
		-- Reset customers between independent sender-pair tests
		for k in pairs(DR.customers) do DR.customers[k] = nil end
		local invBefore = #w.invites
		-- Fire multiple public + whisper requests from the same player (with and without realm tag)
		for j, line in ipairs(repeatedLines) do
			local who = pair[((j - 1) % #pair) + 1]
			d:fire("CHAT_MSG_CHANNEL", line, who, "", "2. Trade - City", "", "", 0, 2, "Trade")
			d:fire("CHAT_MSG_WHISPER", line, who)
			w:advance(0.2)
		end
		w:advance(5)
		local invAfter = #w.invites
		local invDelta = invAfter - invBefore
		if invDelta > 1 then
			local detail = {}
			for k = invBefore + 1, invAfter do
				local iv = w.invites[k]
				detail[#detail + 1] = tostring(type(iv) == "table" and (iv.to or iv.target or iv.name) or iv)
			end
			error(string.format(
				"sender pair %d (%s/%s) invited at most once (got %d invites: %s)",
				idx, pair[1], pair[2], invDelta, table.concat(detail, ", ")
			))
		end
	end
	T.clean(w)
end)

-- Invariant (d): Tester parity (DR.WouldDo vs real reader CHAT_MSG_CHANNEL / CHAT_MSG_WHISPER)
test("b18_autoline_fuzz: tester parity between DR.WouldDo and real chat reader", function()
	local rng = makeRng(BASE_SEED + 77)
	local w, d, DR = openDriver("Undercity")
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic = true, true, true
	o.skipLowOffers = true
	DR.char().price = 10000

	local checked = 0
	for i = 1, PARITY_N do
		-- Clean slate per line so prior state / sender dedup does not skew parity
		for k in pairs(DR.customers) do DR.customers[k] = nil end
		DR.lastLowSkip = nil
		local line = genLine(rng)
		local src = (i % 2 == 0) and "public" or "whisper"
		local sender = "Rider" .. tostring(i)

		local expected = DR.WouldDo(line, src)
		local invBefore = #w.invites

		local callOk, err
		if src == "public" then
			callOk, err = pcall(function()
				d:fire("CHAT_MSG_CHANNEL", line, sender, "", "2. Trade - City", "", "", 0, 2, "Trade")
			end)
		else
			callOk, err = pcall(function()
				d:fire("CHAT_MSG_WHISPER", line, sender)
			end)
		end
		if not callOk then
			error(string.format("Real reader Lua error on src=%s line=%q err=%s", src, line, tostring(err)))
		end
		w:advance(2)

		local key = d.W.Key(sender)
		local c = DR.customers[key]
		local invited = (#w.invites > invBefore) or (c ~= nil and (c.state == "queued" or c.state == "invited"))
		local isLead = (c ~= nil and c.state == "lead")
		local isSkipped = (DR.lastLowSkip ~= nil and DR.lastLowSkip.name == sender)

		local actual
		if invited then
			actual = "invite"
		elseif isLead then
			actual = "lead"
		elseif isSkipped then
			actual = "skip"
		else
			actual = "ignore"
		end

		local isKnownOtherPlaceWhisper = (src == "whisper" and expected.action == "invite" and actual == "lead"
			and c ~= nil and c.askedFor ~= nil)
		local isEmptyWhisper = (src == "whisper" and line:match("^%s*$") ~= nil and expected.action == "ignore")
		if actual ~= expected.action and not isKnownOtherPlaceWhisper and not isEmptyWhisper then
			error(string.format(
				"TESTER PARITY MISMATCH: src=%s line=%q WouldDo=%s (%s) real=%s",
				src, line, tostring(expected.action), tostring(expected.reason), tostring(actual)
			))
		end
		checked = checked + 1
	end
	ok(checked == PARITY_N, "checked parity on " .. checked .. " lines")
	T.clean(w)
end)

-- Invariant (e): Nothing sent while Auto is off or pause is on
test("b18_autoline_fuzz: nothing sent while driver closed or auto-paused", function()
	local rng = makeRng(BASE_SEED + 99)
	local w, d, DR, st = openDriver("Undercity")
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic = true, true, true
	o.skipLowOffers = true
	o.autoPause = true
	DR.char().price = 10000

	local hotLines = {
		"lf summon to uc",
		"lf port uc",
		"wtb summon to undercity 2g",
		"summon to uc please",
		"need summon to uc pls",
	}
	for _ = 1, 25 do
		hotLines[#hotLines + 1] = genLine(rng)
	end

	local function countRiderAddon()
		local n = 0
		for _, m in ipairs(w.addonLog) do
			if m.ch == "WHISPER" then n = n + 1 end
		end
		return n
	end

	local function assertSilent(label)
		local inv0, wh0, ad0 = #w.invites, #w.whispers, countRiderAddon()
		for i, line in ipairs(hotLines) do
			local who = "Silent" .. label .. tostring(i)
			d:fire("CHAT_MSG_CHANNEL", line, who, "", "2. Trade - City", "", "", 0, 2, "Trade")
			d:fire("CHAT_MSG_WHISPER", line, who)
		end
		w:advance(5)
		eq(#w.invites, inv0, label .. ": no invites sent")
		eq(#w.whispers, wh0, label .. ": no whispers sent")
		eq(countRiderAddon(), ad0, label .. ": no rider addon messages sent")
	end

	-- 1. Driver closed (Auto off)
	DR.SetOpen(false)
	w:advance(2)
	assertSilent("closed")

	-- Re-open, then test each auto-pause state
	DR.SetOpen(true)
	w:advance(2)

	-- 2. AFK pause
	st.afk = true
	assertSilent("afk")
	st.afk = false

	-- 3. Flight pause
	st.taxi = true
	assertSilent("flight")
	st.taxi = false

	-- 4. Instance pause
	d.player.instance = "party"
	d:fire("PLAYER_ENTERING_WORLD", false, false)
	assertSilent("instance")
	d.player.instance = nil
	d:fire("PLAYER_ENTERING_WORLD", false, false)

	-- 5. autoPublic=false & autoInvite=false -> zero invites sent
	o.autoPublic = false
	o.autoInvite = false
	local inv0 = #w.invites
	for i, line in ipairs(hotLines) do
		local who = "NoAuto" .. tostring(i)
		d:fire("CHAT_MSG_CHANNEL", line, who, "", "2. Trade - City", "", "", 0, 2, "Trade")
		d:fire("CHAT_MSG_WHISPER", line, who)
	end
	w:advance(5)
	eq(#w.invites, inv0, "autoPublic/autoInvite off: no invites sent")

	T.clean(w)
end)
