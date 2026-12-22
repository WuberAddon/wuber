-- Wuber Eats 2.8.3: the quiet listen and the ask (the Eats study of 19 Dec 2026, bugs 3 and 4).
--   1. QUIET LISTEN: a player low on food or water (UI.Eats.Offer's Mod.Low, the cards' own reading) holds the faction's
--      channel name as a rider does, window shut too, so the food and water cards and the minimap mark find the Mages'
--      beacons. Nothing is sent for it; it ends shortly after the player is no longer low; never started in a fight, never
--      in an instance.
--   2. ASK ONCE: a buyer who opens Wuber Eats sends one "any Mages?" (an E with "a" in the beacon's on field) on the
--      channel, at most once a minute; a Delivering Mage answers with her normal beacon at once (at most once in 15 s).
--      2.8.2 (the released code, the v2.8.2 tag) drops the ask without an error and lists nothing from it.
--   3. The size of the ask against the channel's limit.
-- On the network the game runs since 2.6.5 (the channel walk and slots on), as tests/eats/works_282_test.lua.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats listen ask"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, BUYER2 = T.ANA, T.BEA, T.CAL

local function realWorld(seed, opts)
	opts = opts or {}
	opts.seed = seed
	local w = T.newWorld(opts)
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

-- every Wuber message a player sent after index "from" of the world's log
local function sentSince(w, name, from)
	local out = {}
	for i, e in ipairs(w.addonLog) do
		if i > from and e.prefix == "WUBER" and e.from == name and not e.dropped then out[#out + 1] = e end
	end
	return out
end

local function isAsk(text) return type(text) == "string" and text:match("^E~[^~]*~e1~a~") ~= nil end
local function asks(w, name)
	local n = 0
	for _, e in ipairs(w:messages("E", name, "CHANNEL")) do if isAsk(e.text) then n = n + 1 end end
	return n
end
local function beacons(w, name)
	local n = 0
	for _, e in ipairs(w:messages("E", name, "CHANNEL")) do if not isAsk(e.text) then n = n + 1 end end
	return n
end

local function quiet(c)
	if c.W.db then c.W.db.helperNudgeOff = true end
end

-- a delivering Mage whose window was opened once (her channel name joined) and is shut again
local function deliver(w, m)
	m:setBag(5350, 60)
	m:setBag(5349, 40)
	m.W.UI.Show("home")
	ok(until_(w, 90, function() return m.W.OnNetwork() end) ~= nil, "setup: the Mage holds a channel name of ours")
	eq(m.W.Eats.SignUp(), true, "setup: signed up")
	eq(m.W.Eats.SetDelivering(true), true, "setup: Delivering on")
	m.W.UI.Toggle(false)
end

-- the same buyer with no Mage about (3.0.0: with one on the page there is nothing to ask for)
local function nobody(seed)
	local w = realWorld(seed)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	quiet(b)
	T.settle(w, 30)
	w:advance(90)
	return w, b
end
-- a Mage delivering, window shut, past every tail; and a Warrior buyer who never opened Wuber
local function scene(seed, buyerOpts)
	local w = realWorld(seed)
	local m = E.mage(w, MAGE)
	quiet(m)
	T.settle(w, 30)
	deliver(w, m)
	w:advance(200)
	local bo = buyerOpts or {}
	bo.class = bo.class or "WARRIOR"
	local b = T.rider(w, BUYER, bo)
	quiet(b)
	w:advance(20)
	return w, m, b
end

local function listening(b) return b.W.Eats.Listening and b.W.Eats.Listening() == true end
local function markUp(b)
	local O = b.W.Mod("UI.Eats.Offer")
	local f = type(O) == "table" and type(O.Mark) == "function" and O.Mark() or nil
	return f ~= nil and H.visible(f)
end

---------------------------------------------------------------------------
-- 1. The quiet listen
---------------------------------------------------------------------------

test("eats listen ask: low on health with no food, window never opened: Wuber listens, hears the Mage, the mark shows, and the buyer sends nothing", function()
	local w, m, b = scene(4)
	ok(not b.W.OnNetwork(), "before: not low, window never opened: no channel name of ours")
	eq(#b.W.Eats.Couriers(), 0, "before: no Mage known")
	local from = #w.addonLog
	b.player.health, b.player.healthMax = 30, 100
	local t = until_(w, 30, function() return b.W.OnNetwork() end)
	ok(t ~= nil, "low: the channel name is joined within 30 s, window shut (" .. tostring(t) .. ")")
	ok(listening(b), "Eats.Listening says so")
	local heard = until_(w, 90, function() return #b.W.Eats.Couriers() >= 1 end)
	ok(heard ~= nil, "the Mage's next beacon is heard within 90 s (" .. tostring(heard) .. ")")
	if T.HAVE_UI then ok(markUp(b), "the Wuber Eats mark by the minimap shows") end
	ok(not b.W.UI.IsShown(), "the window stayed shut")
	w:advance(120)
	local sent = sentSince(w, BUYER, from)
	local kinds = {}
	for _, e in ipairs(sent) do kinds[#kinds + 1] = e.chatType .. ":" .. tostring(e.text:match("^([^~]*)")) end
	eq(#sent, 0, "the quiet listen sends nothing: " .. table.concat(kinds, " "))
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("eats listen ask: not low: no channel name, no Mage heard, window shut for five minutes", function()
	local w, m, b = scene(5)
	b.player.health, b.player.healthMax = 90, 100
	w:advance(300)
	ok(not b.W.OnNetwork(), "not low: no channel name of ours")
	ok(not listening(b), "not listening")
	eq(#b.W.Eats.Couriers(), 0, "no Mage known")
	T.clean(w)
end)

test("eats listen ask: listening stops when the player is no longer low (after a short tail), and the name is left", function()
	local w, m, b = scene(6)
	b.player.health, b.player.healthMax = 30, 100
	ok(until_(w, 30, function() return b.W.OnNetwork() end) ~= nil, "low: joined")
	b.player.health = 100
	local off = until_(w, 60, function() return not listening(b) end)
	ok(off ~= nil and off <= 32, "listening ends about 30 s after health is back (" .. tostring(off) .. ")")
	local left = until_(w, 30, function() return not b.W.OnNetwork() end)
	ok(left ~= nil, "and the channel name is left soon after (" .. tostring(left) .. ")")
	T.clean(w)
end)

test("eats listen ask: low on mana for a Priest with nothing to drink listens; a Priest with water in the bags does not", function()
	do
		local w, m, b = scene(7, { class = "PRIEST" })
		b.player.mana, b.player.manaMax = 20, 100
		ok(until_(w, 30, function() return b.W.OnNetwork() end) ~= nil, "low mana, no drink: listening")
		T.clean(w)
	end
	do
		local w, m, b = scene(7, { class = "PRIEST" })
		b:setBag(159, 5) -- water from a vendor
		b.player.mana, b.player.manaMax = 20, 100
		w:advance(60)
		ok(not b.W.OnNetwork(), "drink in the bags: not low, no channel name")
		T.clean(w)
	end
end)

test("eats listen ask: never starts in a fight (joined after it) and never in an instance; never for a Mage", function()
	do
		local w, m, b = scene(8)
		b.env.InCombatLockdown = function() return true end
		b.env.UnitAffectingCombat = function() return true end
		b:fire("PLAYER_REGEN_DISABLED")
		b.player.health, b.player.healthMax = 30, 100
		w:advance(40)
		ok(not b.W.OnNetwork(), "in a fight: not joined")
		b.env.InCombatLockdown = function() return false end
		b.env.UnitAffectingCombat = function() return false end
		b:fire("PLAYER_REGEN_ENABLED")
		ok(until_(w, 30, function() return b.W.OnNetwork() end) ~= nil, "after the fight: joined")
		T.clean(w)
	end
	do
		local w, m, b = scene(9)
		b.player.instance = "party"
		b.player.health, b.player.healthMax = 30, 100
		w:advance(60)
		ok(not listening(b), "in an instance: no listening")
		ok(not b.W.OnNetwork(), "and no channel name")
		T.clean(w)
	end
	do
		local w, m, b = scene(10, { class = "MAGE" })
		b.player.mana, b.player.manaMax = 10, 100
		b.player.health, b.player.healthMax = 10, 100
		w:advance(60)
		ok(not listening(b), "a Mage conjures her own: no listening")
		T.clean(w)
	end
end)

test("eats listen ask: the first Mage heard while low brings the food card (the fight's own look found none)", function()
	if not T.HAVE_UI then return end
	local w, m, b = scene(11)
	local d = b.W.Char()
	d.eatsOffer = d.eatsOffer or {}
	d.eatsOffer.bought = true -- (no "Wuber Eats is here" card first)
	b.player.health, b.player.healthMax = 30, 100
	b:fire("PLAYER_REGEN_DISABLED")
	w:advance(1)
	b:fire("PLAYER_REGEN_ENABLED")
	w:advance(4)
	local O = b.W.Mod("UI.Eats.Offer")
	local up = function() local c = O.Card() return c ~= nil and H.visible(c) end
	ok(not up(), "right after the fight: no Mage known yet, no card")
	local t = until_(w, 90, up)
	ok(t ~= nil, "the card comes once the quiet listen hears the Mage (" .. tostring(t) .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. The ask
---------------------------------------------------------------------------

test("eats listen ask: a buyer opening Wuber sends one ask and the Mage answers with her beacon within seconds, not up to a minute", function()
	local w, m, b = scene(12)
	-- (the Mage's beacon has just gone: without the ask the buyer would wait about a minute)
	local n0 = beacons(w, MAGE)
	ok(until_(w, 70, function() return beacons(w, MAGE) > n0 end) ~= nil, "setup: the Mage's minute beacon went just now")
	local before = beacons(w, MAGE)
	b.W.UI.Show("home")
	local t = until_(w, 60, function() return #b.W.Eats.Couriers() >= 1 end)
	ok(t ~= nil and t <= 20, "the buyer lists the Mage within 20 s of opening Wuber (" .. tostring(t) .. ")")
	eq(asks(w, BUYER), 1, "one ask on the channel")
	ok(beacons(w, MAGE) >= before + 1, "the Mage answered with her normal beacon")
	local askAt
	for _, e in ipairs(w:messages("E", BUYER, "CHANNEL")) do if isAsk(e.text) then askAt = e.at end end
	local answer
	for _, e in ipairs(w:messages("E", MAGE, "CHANNEL")) do if askAt and not answer and e.at >= askAt then answer = e.at - askAt end end
	ok(answer ~= nil and answer <= 5, "her beacon followed the ask within 5 s (" .. tostring(answer) .. ")")
	eq(#w:messages(nil, MAGE, "WHISPER"), 0, "the Mage whispered nobody")
	eq(#w:messages("E", BUYER, "WHISPER"), 0, "the ask is never whispered")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("eats listen ask: once a minute at most, however often Wuber Eats is opened", function()
	local w, b = nobody(13)
	b.W.UI.Show("home")
	ok(until_(w, 30, function() return asks(w, BUYER) >= 1 end) ~= nil, "the first ask went")
	for _ = 1, 5 do
		b.W.UI.Toggle(false)
		w:advance(3)
		b.W.UI.Show("home")
		w:advance(3)
		b.W.Eats.OpenOrder(nil)
		w:advance(2)
	end
	eq(asks(w, BUYER), 1, "still one ask within the minute")
	b.W.UI.Toggle(false)
	w:advance(65) -- (whoever was on the channel all the last minute has heard every Mage there is)
	b.W.UI.Show("home")
	ok(until_(w, 25, function() return asks(w, BUYER) >= 2 end) ~= nil, "a minute later, opening Wuber asks again")
	T.clean(w)
end)

test("eats listen ask: one ask per opening: a window left open on Ride home for five minutes, redrawn by every beacon, asks once", function()
	local w, b = nobody(15)
	b.W.UI.Show("home")
	ok(until_(w, 30, function() return asks(w, BUYER) >= 1 end) ~= nil, "opening Wuber asked")
	-- (the Mage's beacon every minute redraws Ride home: that is no new opening)
	for _ = 1, 10 do
		w:advance(30)
		if type(b.W.UI.Refresh) == "function" then b.W.UI.Refresh(true) end
	end
	ok(b.W.UI.IsShown(), "the window stayed open")
	eq(asks(w, BUYER), 1, "one ask in five minutes with the window open")
	b.W.UI.Toggle(false)
	w:advance(2)
	b.W.UI.Show("home")
	ok(until_(w, 25, function() return asks(w, BUYER) >= 2 end) ~= nil, "shut and opened again: it asks again")
	T.clean(w)
end)

test("eats listen ask: /wuber bug and /wuber improve open the window but are no opening of Wuber Eats: no ask", function()
	local w, b = nobody(16)
	b.W.SlashCommand("bug")
	w:advance(45)
	eq(asks(w, BUYER), 0, "no ask while the bug report covers the window")
	b.W.UI.Bug.Close(true)
	b.W.UI.Toggle(false)
	w:advance(2)
	b.W.SlashCommand("improve")
	w:advance(45)
	eq(asks(w, BUYER), 0, "no ask while the improve sheet covers the window")
	T.clean(w)
end)

test("eats listen ask: a Mage answers asks at most once in 15 s; no ask from a Mage, with an order on the go or the Eats card hidden", function()
	local w, m, b = scene(14)
	local b2 = T.rider(w, BUYER2, { class = "WARRIOR" })
	quiet(b2)
	w:advance(20)
	local before = beacons(w, MAGE)
	b.W.UI.Show("home")
	ok(until_(w, 30, function() return asks(w, BUYER) >= 1 end) ~= nil, "buyer 1 asked")
	w:advance(3)
	-- (3.0.0: buyer 2's own page would not ask, the Mage has just answered; a press on Wuber Eats does)
	b2.W.UI.Show("home")
	ok(until_(w, 10, function() return b2.W.OnNetwork() end) ~= nil, "buyer 2 is on the channel")
	b2.W.Eats.OpenOrder(nil)
	ok(until_(w, 30, function() return asks(w, BUYER2) >= 1 end) ~= nil, "buyer 2 asked")
	w:advance(1)
	local n = beacons(w, MAGE) - before
	ok(n <= 2, "two asks a few seconds apart: one answer (plus at most her own minute's beacon): " .. n)
	-- the Mage herself never asks
	m.W.UI.Show("home")
	w:advance(10)
	m.W.Eats.OpenOrder(nil)
	w:advance(5)
	eq(asks(w, MAGE), 0, "a Mage never asks")
	-- an order on the go: no ask (her Mage is known), also past the minute
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(type(id) == "string", "buyer 1 ordered")
	w:advance(2)
	m.W.Eats.AcceptOrder(id)
	w:advance(65)
	b.W.UI.Toggle(false)
	w:advance(1)
	b.W.UI.Show("home")
	w:advance(10)
	eq(asks(w, BUYER), 1, "with an order on the go: no second ask")
	-- the Eats card hidden: no ask
	local w2, m2, c = scene(15)
	c.W.db.eatsCard = false
	c.W.UI.Show("home")
	w2:advance(30)
	eq(asks(w2, BUYER), 0, "the Eats card hidden in Settings: no ask")
	T.clean(w2)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. Size and 2.8.2
---------------------------------------------------------------------------

test("eats listen ask: the ask is a few bytes, far under the Eats limit and the channel's 255", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	local Eb = b.W.Eats
	for _, fac in ipairs({ "H", "A" }) do
		local text = Eb.EncodeAsk(fac)
		ok(type(text) == "string", "the ask encodes for " .. fac)
		ok(#text < Eb.EATS.MAX_BYTES, "under the Eats limit of " .. Eb.EATS.MAX_BYTES .. " bytes: " .. #text)
		ok(#text < 255, "under the channel's 255 bytes")
		ok(isAsk(text), "reads as an ask: " .. text)
		local kind, _, f = b.W.Decode(text)
		eq(kind, "E")
		eq((Eb.DecodeAsk(f) or {}).faction, fac, "decodes back")
		eq(Eb.DecodeBeacon(f), nil, "never read as a beacon")
	end
	eq(Eb.EncodeAsk("X"), nil, "no faction, no ask")
	T.clean(w)
end)

-- the whole Wuber folder of a release (git archive of the tag), extracted once into the temporary folder
local function releaseDir(tag)
	local repo = (T.dir .. "/.."):gsub("\\", "/")
	local rev = dofile(T.dir .. "/lib/oldcommit.lua")(repo, tag) -- (it errors when the release cannot be had)
	local tmp = os.getenv("WUBER_RELEASE_CACHE") or os.getenv("TMPDIR") or os.getenv("TEMP") or os.getenv("TMP") or "/tmp"
	tmp = tmp:gsub("\\", "/"):gsub("/+$", "")
	local dir = tmp .. "/wuber-full-" .. tag:gsub("[^%w%.%-]", "_") .. "-" .. rev:sub(1, 10)
	local function exists(f) local h = io.open(f, "rb") if h then h:close() return true end return false end
	if not exists(dir .. "/complete") then
		if package.config:sub(1, 1) == "\\" then os.execute('mkdir "' .. dir:gsub("/", "\\") .. '" 2>nul') else os.execute('mkdir -p "' .. dir .. '"') end
		os.execute('git -C "' .. repo .. '" archive ' .. rev .. ' Wuber | tar -x -C "' .. dir .. '"')
		if not exists(dir .. "/Wuber/Wuber.toc") or not exists(dir .. "/Wuber/Eats/Net.lua") then error("could not extract " .. tag, 0) end
		local h = io.open(dir .. "/complete", "wb")
		if h then h:write(rev, "\n") h:close() end
	end
	return dir .. "/Wuber"
end

test("eats listen ask: 2.8.2 against the ask: an old Mage drops it without an error and goes on beaconing; an old buyer lists nothing from it; a new buyer still finds the old Mage", function()
	local dir = releaseDir("v2.8.2")
	local w = realWorld(16)
	local old = T.rider(w, MAGE, { class = "MAGE", addonDirs = { Wuber = dir } })
	local oldBuyer = T.rider(w, BUYER2, { class = "WARRIOR", addonDirs = { Wuber = dir } })
	quiet(old)
	quiet(oldBuyer)
	T.settle(w, 30)
	eq(old.W.VERSION, "2.8.2", "the old Mage runs the released 2.8.2 code")
	eq(type(old.W.Eats.AskMages), "nil", "and has no ask of its own")
	deliver(w, old)
	oldBuyer.W.UI.Show("home")
	ok(until_(w, 120, function() return #oldBuyer.W.Eats.Couriers() >= 1 end) ~= nil, "setup: the old buyer lists the old Mage")
	w:advance(200)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	quiet(b)
	w:advance(20)
	local before = beacons(w, MAGE)
	local t0 = w.time
	b.W.UI.Show("home")
	ok(until_(w, 30, function() return asks(w, BUYER) >= 1 end) ~= nil, "the new buyer asked on the channel")
	w:advance(5)
	-- the old Mage drops it: no answer before her own minute, no error
	local t = until_(w, 90, function() return #b.W.Eats.Couriers() >= 1 end)
	ok(t ~= nil, "the new buyer still lists the old Mage, from her own minute's beacon (" .. tostring(t) .. ")")
	-- her rhythm is untouched by the ask: every gap between two of her beacons is her minute
	local last, short = nil, 0
	for _, e in ipairs(w:messages("E", MAGE, "CHANNEL")) do
		if last and e.at - last < 55 then short = short + 1 end
		last = e.at
	end
	eq(short, 0, "the old Mage sent no beacon out of her minute's rhythm (the ask did not reach her Eats)")
	ok(beacons(w, MAGE) > before, "and she went on beaconing")
	ok(old.W.Eats.Delivering(), "the old Mage is still delivering")
	eq(#oldBuyer.W.Eats.Couriers(), 1, "the old buyer lists the one Mage, nothing from the ask")
	eq(#w.errors, 0, "no Lua error on any client, old or new")
	T.clean(w)
end)
