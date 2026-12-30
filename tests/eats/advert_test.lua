-- Wuber Eats E5, the Mage's advert (Wuber/Eats/Advert.lua, the third secure overlay WuberEatsAdvertButton in
-- Wuber/UI/Secure.lua, the Eats line in Net.Outreach's heardChatLine): the line is the approved one with the Mage's fee,
-- sent in English; it goes out only through the overlay's PreClick on the Mage's own left-button release; nothing on
-- Delivering: on, on a timer or on an event; SendChatMessage is never called by Eats Lua; the 15-minute wait is shared
-- with the driver advert; refused in combat and in the test addon's test mode; a heard Eats line counts no driver
-- advert and starts no hidden mention Q on this version. (2.5.x clients still send one mention Q for it, inside their
-- own polite limits: "[wuber eats]" holds the word "wuber".)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats advert"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, THIRD = T.ANA, T.BEA, T.CAL

-- the O messages of one sub-letter a player sent (field lists: f[3] the sub-letter, f[5] the order id)
local function sent(w, from, sub)
	local out = {}
	for _, e in ipairs(T.msgs(w, "O", from)) do
		local f = T.fields(e)
		if f[3] == sub then out[#out + 1] = f end
	end
	return out
end

local function has(c, name)
	local Eats = c.W.Eats
	return type(Eats) == "table" and type(Eats[name]) == "function"
end

-- a Mage delivering (40 water, 20 food) and a buyer (a Warrior) that heard it; opts.mageSpot, opts.buyerSpot, opts.prepare
local function two(opts)
	opts = opts or {}
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = opts.mageSpot or { mapID = 1454, x = 0.2, y = 0.8, zone = "Orgrimmar", sub = "" }, prepare = opts.magePrepare, saved = opts.mageSaved })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = opts.buyerSpot or "Orgrimmar", prepare = opts.buyerPrepare })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	local Em = m.W.Eats
	if type(Em) == "table" and type(Em.SignUp) == "function" then
		Em.SignUp()
		Em.SetDelivering(true)
	end
	w:advance(3)
	return w, m, b
end

-- the buyer orders, the Mage accepts: the order id (nil when that failed)
local function accepted(w, m, b)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	if not id then return nil end
	m.W.Eats.AcceptOrder(id)
	w:advance(1)
	return id
end

-- a spot on Durotar's map (1411)
local function durotar(x, y) return { mapID = 1411, x = x, y = y, zone = "Durotar", sub = "" } end

local S = H.state
local LINE = "[Wuber Eats] Conjured food & water, up to 6 stacks for 50s. I come to you. Whisper me."

-- SendChatMessage counted on a client (before Wuber loads, so any copy Wuber keeps is the spy)
local function spyChat(counter)
	return function(env)
		local real = env.SendChatMessage
		env.SendChatMessage = function(...)
			counter.n = counter.n + 1
			if real then return real(...) end
		end
	end
end

local function posts(w, from)
	local out = {}
	for _, p in ipairs(w.chatPosts or {}) do
		if not from or p.from == from then out[#out + 1] = p end
	end
	return out
end

-- a signed-up Mage at Orgrimmar (Trade joined), its console in a holder on the screen
local function mage(opts)
	opts = opts or {}
	local chat = { n = 0 }
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { prepare = spyChat(chat) })
	T.settle(w)
	local Em = m.W.Eats
	local con
	if type(Em) == "table" and type(Em.SignUp) == "function" then
		Em.SignUp()
		-- (3.0.0: a Mage who does not deliver has no advert)
		m:setBag(5350, 40)
		Em.SetDelivering(true)
		local holder = m.env.CreateFrame("Frame", nil, m.env.UIParent)
		holder:SetSize(340, 700)
		holder:SetPoint("CENTER")
		con = Em.Console(holder, 320)
		con:ClearAllPoints()
		con:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
		Em.RefreshConsole()
		w:advance(1)
	end
	return w, m, con, chat
end

test("eats advert: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Eats.Advert", "tests/eats/advert_test.lua", {
		["W.Eats.AdvertPlan"] = "function", ["W.Eats.AdvertText"] = "function", ["W.Eats.AdvertTarget"] = "function",
		["W.Eats.AdvertClicked"] = "function", ["W.Eats.ADVERT_LINE"] = "string",
	})
	T.clean(w)
end)

test("eats advert: the line is the approved one with the fee, in English, under 200 bytes", function()
	local w, m = mage()
	local Em = m.W.Eats
	if not has(m, "AdvertPlan") then ok(false, "Eats.AdvertPlan is there") T.clean(w) return end
	eq(Em.AdvertText(), LINE, "the approved line with 50s")
	Em.SetFee(25000)
	eq(Em.AdvertText(), "[Wuber Eats] Conjured food & water, up to 6 stacks for 2g 50s. I come to you. Whisper me.", "the Mage's own fee")
	Em.SetFee(5000)
	local plan = Em.AdvertPlan()
	ok(type(plan) == "table", "a plan out of combat with Trade joined")
	ok(plan and plan.macro:match("^/%d+ %[Wuber Eats%] ") ~= nil, "the macro: " .. tostring(plan and plan.macro))
	eq(plan and plan.text, LINE, "the plan's text")
	ok(plan and #plan.text <= 200 and not plan.text:find("[|\r\n]"), "200 bytes at most, one line, no codes")
	ok(plan and not plan.text:lower():find("[wuber]", 1, true), "never the driver tag")
	T.clean(w)
end)

test("eats advert: only through WuberEatsAdvertButton on the Mage's own left-button release", function()
	local w, m, con, chat = mage()
	local Em = m.W.Eats
	if not has(m, "AdvertPlan") then ok(false, "Eats.AdvertPlan is there") T.clean(w) return end
	local b = m.env.WuberEatsAdvertButton
	ok(b ~= nil, "the third overlay exists after login")
	if not b then T.clean(w) return end
	local s = S[b]
	ok(s.clicks and s.clicks.LeftButtonUp and not s.clicks.LeftButtonDown and not s.clicks.AnyDown, "left-button release only")
	eq(s.attrs.useOnKeyDown, false, "useOnKeyDown false")
	eq(s.attrs.macrotext, "", "no line before the click")
	ok(con and con.advert and H.visible(con.advert), "console.advert shows")
	local pill = con.advert and con.advert.pill
	ok(pill and H.visible(pill), "the Advertise deliveries pill shows")
	ok(H.visible(b), "the overlay lies over the pill")
	if not (pill and H.visible(b)) then T.clean(w) return end
	m:clickOn(pill)
	w:advance(1)
	local p = posts(w, MAGE)
	eq(#p, 1, "one line posted")
	eq(p[1] and p[1].text, LINE, "the approved line")
	eq(p[1] and p[1].how, "macro", "by the secure macro button")
	eq(S[b].attrs.macrotext, "", "the macro emptied after the click")
	eq(chat.n, 0, "SendChatMessage never called")
	ok(m.W.AdvertWait() > 0, "the 15-minute wait started")
	T.clean(w)
end)

test("eats advert: nothing on Delivering: on, on a timer or on an event; SendChatMessage never called", function()
	local w, m, con, chat = mage()
	local Em = m.W.Eats
	if not has(m, "AdvertPlan") then ok(false, "Eats.AdvertPlan is there") T.clean(w) return end
	m:setBag(5350, 40)
	Em.SetDelivering(true)
	w:advance(1000)
	Em.SetDelivering(false)
	Em.SetDelivering(true)
	m:fire("BAG_UPDATE_DELAYED")
	m:fire("PLAYER_REGEN_ENABLED")
	w:advance(1000)
	eq(#posts(w, MAGE), 0, "no line without a click")
	eq(chat.n, 0, "SendChatMessage never called")
	T.clean(w)
end)

test("eats advert: the 15-minute wait is shared with the driver advert", function()
	local w, m = mage()
	local Em = m.W.Eats
	if not has(m, "AdvertPlan") then ok(false, "Eats.AdvertPlan is there") T.clean(w) return end
	ok(Em.AdvertPlan(), "ready")
	m.W.AdvertPosted({ channel = "Trade", text = "[Wuber] Selling summons, 50s" })
	local plan, why = Em.AdvertPlan()
	eq(plan, nil, "no Eats advert after a driver advert")
	eq(why, "wait", "why")
	w:advance(901)
	local plan2 = Em.AdvertPlan()
	ok(plan2, "15 minutes later it may go")
	Em.AdvertClicked(plan2)
	local _, why2 = m.W.AdvertPlan("Ratchet", 5000)
	eq(why2, "wait", "the driver advert waits after an Eats advert")
	T.clean(w)
end)

test("eats advert: refused in combat and in the test addon's test mode", function()
	local w, m = mage()
	local Em = m.W.Eats
	if not has(m, "AdvertPlan") then ok(false, "Eats.AdvertPlan is there") T.clean(w) return end
	w:enterCombat(m)
	local plan, why = Em.AdvertPlan()
	eq(plan, nil, "no plan in combat")
	eq(why, "combat", "why")
	w:leaveCombat(m)
	local real = m.W.DriverBeacon
	m.W.DriverBeacon = function() return { only = true } end
	plan, why = Em.AdvertPlan()
	eq(plan, nil, "no plan in test mode")
	eq(why, "test", "why")
	m.W.DriverBeacon = real
	T.clean(w)
end)

test("eats advert: a heard Eats line counts no driver advert and starts no mention Q", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	w:addBot("Zed Frost", { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(120) -- (past the quiet minute after login)
	local W = b.W
	local heard = W.net.advertsHeard
	local key = W.HeardChatLine(LINE, "Zed Frost", "2. Trade - City", "Trade")
	eq(key, nil, "not taken as a driver advert")
	eq(W.net.advertsHeard, heard, "no driver advert counted")
	w:advance(60)
	local q = 0
	for _, e in ipairs(T.msgs(w, "Q", BUYER)) do
		if type(e.target) == "string" and H.key(e.target) == H.key("Zed Frost") then q = q + 1 end
	end
	eq(q, 0, "no hidden mention Q to the Eats seller (2.5.x clients still send one)")
	T.clean(w)
end)
