-- Tests of the Mage tip (2.7.7): the self-appearing card that tells a Mage who can conjure, and has not signed up, that
-- they can deliver food and water with Wuber Eats. Who and when, the 7-day and 3-times limits, the setting, the buttons
-- ("Set it up" opens the Mage console, "How it works" shows the guide's address in a copy box, the x), nothing sent,
-- never in a fight or an instance, never over the Wuber window, another card or the big round button.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "mage tip"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, WARRIOR = T.ANA, T.BEA
local DELAY = 120 -- about two minutes after entering the world
local WEEK = 7 * 86400

local function bird(c) return c.W.Mod("UI.Bird") end
local function card(c)
	local m = bird(c)
	local f = type(m.MageTipCard) == "function" and m.MageTipCard() or nil
	return f
end
local function up(c)
	local f = card(c)
	return f ~= nil and H.visible(f)
end

-- a Mage who knows Conjure Water (5504), not signed up, Eats on; opts as E.mage's
local function mage(w, opts)
	opts = opts or {}
	local o = { level = 60, spells = opts.spells or { 5504 }, screenW = opts.screenW, screenH = opts.screenH, locale = opts.locale }
	local m = E.mage(w, opts.name or MAGE, o)
	-- (the Helper's own login card would be up first: the Mage tip waits for it, so it is switched off here)
	if m.W.db then m.W.db.helperNudgeOff = true end
	return m
end

local function overlaps(a, b)
	local al, ar, at, ab = a:GetLeft(), a:GetRight(), a:GetTop(), a:GetBottom()
	local bl, br, bt, bb = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
	if not (al and bl) then return false end
	return al < br and bl < ar and ab < bt and bb < at
end

test("mage tip: a Mage who can conjure and has not signed up gets the card once, about two minutes after login", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = mage(w)
	T.settle(w)
	local L = m.W.L
	ok(type(bird(m).TryMageTip) == "function", "UI.Bird has TryMageTip")
	w:advance(90)
	ok(not up(m), "not in the first minute and a half")
	w:advance(DELAY - 90 + 10)
	ok(up(m), "shown about two minutes after entering the world")
	local c = card(m)
	if not c then return end
	ok(L["You're a Mage. Riders need your food and water."]:find(E.text(c.text), 1, true) and #E.text(c.text) > 20, "the large line: " .. E.text(c.text))
	eq(E.text(c.line), L["Deliver it with Wuber Eats: riders order from you, and you set your own fee."], "the line")
	eq(E.text(c.setUp.label), L["Set it up"], "Set it up")
	eq(E.text(c.how.label), L["How it works"], "How it works")
	ok(c.x and H.visible(c.x), "an x")
	ok(not (c.box and H.visible(c.box)), "no address before How it works")
	local saved = m.W.Char().mageTip
	ok(type(saved) == "table" and saved.n == 1 and type(saved.at) == "number", "counted once, with the time")
	-- the x closes it; it counts as one time, it does not end the tip
	m:clickOn(c.x)
	w:advance(0.5)
	ok(not up(m), "the x closes it")
	eq(m.W.Char().mageTip.done, nil, "the x does not end it for good")
	eq(bird(m).TryMageTip(), false, "never twice in one session")
	w:advance(3600)
	ok(not up(m), "not again in the same session")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("mage tip: never for a non-Mage, a Mage who cannot conjure, a signed-up Mage, Eats off or the setting off", function()
	if not T.HAVE_UI then return end
	do
		local w = T.newWorld()
		local r = T.rider(w, WARRIOR, { class = "WARRIOR" })
		T.settle(w)
		w:advance(DELAY + 60)
		ok(not up(r), "never for a Warrior")
		T.clean(w)
	end
	do
		local w = T.newWorld()
		local m = mage(w, { spells = {} })
		T.settle(w)
		eq(m.W.Eats.CanMake("water"), 0, "knows no Conjure spell")
		w:advance(DELAY + 60)
		ok(not up(m), "never for a Mage who knows no Conjure spell")
		T.clean(w)
	end
	do
		local w = T.newWorld()
		local m = mage(w)
		T.settle(w)
		m.W.Eats.SignUp()
		eq(m.W.Eats.SignedUp(), true, "signed up")
		w:advance(DELAY + 60)
		ok(not up(m), "never for a Mage who already signed up as a courier")
		T.clean(w)
	end
	do
		local w = T.newWorld()
		local m = mage(w)
		T.settle(w)
		m.W.Eats.SetOn(false)
		w:advance(DELAY + 60)
		ok(not up(m), "never while Wuber Eats is off")
		T.clean(w)
	end
	do
		local w = T.newWorld()
		local m = mage(w)
		T.settle(w)
		eq(m.W.db.mageTip, true, "the setting Mage tip is on by default")
		m.W.db.mageTip = false
		w:advance(DELAY + 60)
		ok(not up(m), "never with the setting off")
		eq(m.W.Char().mageTip, nil, "nothing counted while the setting is off")
		T.clean(w)
	end
end)

test("mage tip: the setting is under Wuber Eats in Settings for a Mage, and switching it off takes the card away", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = mage(w)
	T.settle(w)
	w:advance(DELAY + 10)
	ok(up(m), "the card is up")
	m.W.UI.OpenSettings("eats")
	w:advance(0.5)
	local st = m.W.UI.settings
	local ctl = st and st.controls and st.controls.mageTip
	ok(ctl ~= nil, "Settings has the Mage tip switch for a Mage")
	if not ctl then T.clean(w) return end
	local eatsSw = st.controls.eatsOff
	ok(eatsSw and ctl:GetTop() <= eatsSw:GetBottom(), "it sits under Wuber Eats")
	eq(ctl.on, true, "on by default")
	m:scrollIntoView(ctl)
	w:advance(0.2)
	m:clickOn(ctl)
	w:advance(0.5)
	eq(m.W.db.mageTip, false, "a click turns it off (saved)")
	ok(not up(m), "the card is gone (the open window hides it anyway: the next test is the one for the setting alone)")
	T.clean(w)
	-- not for a Warrior
	local w2 = T.newWorld()
	local r = T.rider(w2, WARRIOR, { class = "WARRIOR" })
	T.settle(w2)
	r.W.UI.OpenSettings("riding")
	w2:advance(0.5)
	local c2 = r.W.UI.settings and r.W.UI.settings.controls and r.W.UI.settings.controls.mageTip
	eq(c2, nil, "no Mage tip switch for a Warrior")
	T.clean(w2)
end)

test("mage tip: again only after 7 days, at most 3 times in all; Set it up ends it for good", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = mage(w)
	T.settle(w)
	w:advance(DELAY + 10)
	ok(up(m), "first time")
	m:clickOn(card(m).x)
	w:advance(0.5)
	-- next session, under 7 days later: no
	m.W.Char().mageTip.at = m.env.time() - WEEK + 3600
	m = w:reload(m)
	T.settle(w)
	w:advance(DELAY + 60)
	ok(not up(m), "not again within 7 days")
	eq(m.W.Char().mageTip.n, 1, "still one time")
	-- 7 days later: the second time
	m.W.Char().mageTip.at = m.env.time() - WEEK - 1
	m = w:reload(m)
	T.settle(w)
	w:advance(DELAY + 10)
	ok(up(m), "again after 7 days")
	eq(m.W.Char().mageTip.n, 2, "two times")
	m:clickOn(card(m).x)
	w:advance(0.5)
	-- the third time
	m.W.Char().mageTip.at = m.env.time() - WEEK - 1
	m = w:reload(m)
	T.settle(w)
	w:advance(DELAY + 10)
	ok(up(m), "a third time")
	eq(m.W.Char().mageTip.n, 3, "three times")
	m:clickOn(card(m).x)
	w:advance(0.5)
	-- never a fourth
	m.W.Char().mageTip.at = m.env.time() - 30 * 86400
	m = w:reload(m)
	T.settle(w)
	w:advance(DELAY + 60)
	ok(not up(m), "never a fourth time")
	eq(bird(m).TryMageTip(true), false, "not even when asked (3 times in all)")
	T.clean(w)

	-- Set it up ends it for good on that character
	local w2 = T.newWorld()
	local m2 = mage(w2)
	T.settle(w2)
	w2:advance(DELAY + 10)
	ok(up(m2), "shown")
	m2:clickOn(card(m2).setUp)
	w2:advance(0.5)
	eq(m2.W.Char().mageTip.done, true, "Set it up ends it for good")
	m2.W.Char().mageTip.at = m2.env.time() - 30 * 86400
	m2 = w2:reload(m2)
	T.settle(w2)
	w2:advance(DELAY + 60)
	ok(not up(m2), "never again after Set it up")
	T.clean(w2)
end)

test("mage tip: Set it up opens the Wuber window on the Mage console; How it works shows wuber.io/mage to copy", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = mage(w)
	T.settle(w)
	w:advance(DELAY + 10)
	local c = card(m)
	ok(c and up(m), "shown")
	if not c then return end
	-- How it works: the guide line and the address in a box; the card stays
	m:clickOn(c.how)
	w:advance(0.3)
	ok(up(m), "the card stays")
	eq(E.text(c.guide), m.W.L["Watch the 3-minute guide: wuber.io/mage"], "the guide line")
	ok(c.box and H.visible(c.box), "the address box shows")
	eq(c.edit:GetText(), "wuber.io/mage", "the box holds the exact address")
	ok(not H.visible(c.how), "How it works has done its job")
	ok(not overlaps(c.box, c.setUp), "the box and Set it up do not overlap")
	-- typing into the box puts the address back
	c.edit:SetText("x")
	local f = c.edit:GetScript("OnTextChanged")
	if f then f(c.edit, true) end
	eq(c.edit:GetText(), "wuber.io/mage", "the address cannot be typed over")
	-- Set it up: the window opens on Ride home with the Mage console, the card goes
	local calls = 0
	local orig = m.W.Eats.OpenMage
	m.W.Eats.OpenMage = function(...) calls = calls + 1 return orig(...) end -- stub: counts the calls, then the real console opens
	m:clickOn(c.setUp)
	w:advance(0.5)
	eq(calls, 1, "Set it up calls Eats.OpenMage")
	ok(m.W.UI.IsShown(), "the Wuber window is open")
	ok(not up(m), "the card is gone")
	local homeCard
	for _, fr in ipairs(m.frames) do
		if type(fr.wuberEatsCard) == "table" and fr.wuberEatsCard.onHome then homeCard = fr.wuberEatsCard break end
	end
	ok(homeCard and homeCard.mageOpen == true, "the Mage console is open on the Eats card")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("mage tip: nothing is sent to anyone, no chat line, no whisper, no sound", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = mage(w)
	T.settle(w)
	w:advance(DELAY - 20)
	local sends, sounds, clicks = 0, 0, 0
	local env = m.env
	local CLICK = 856 -- the game's own button click, played on the player's own click of any Wuber button
	local function wrap(tbl, name, sound)
		if type(tbl) == "table" and type(tbl[name]) == "function" then
			local o = tbl[name]
			tbl[name] = function(...)
				if not sound then sends = sends + 1
				elseif (...) == CLICK then clicks = clicks + 1
				else sounds = sounds + 1 end
				return o(...)
			end
		end
	end
	wrap(env.C_ChatInfo, "SendAddonMessage")
	wrap(env, "SendAddonMessage")
	wrap(env, "SendChatMessage")
	wrap(env, "PlaySound", true)
	wrap(env, "PlaySoundFile", true)
	local whispers0, chat0 = #w.whispers, #(w.chatPosts or {})
	-- shown, How it works, x: all in one frame, so nothing else of Wuber's runs in between
	ok(bird(m).TryMageTip(true), "shown")
	eq(sounds + clicks, 0, "showing makes no sound")
	local c = card(m)
	m:clickOn(c.how)
	m:clickOn(c.x)
	eq(sends, 0, "no addon message or chat line")
	eq(sounds, 0, "no sound but the game's own button click")
	eq(#w.whispers, whispers0, "no whisper")
	eq(#(w.chatPosts or {}), chat0, "no chat post")
	T.clean(w)
end)

test("mage tip: never in a fight, an instance, a ride or an order; a fight takes it away", function()
	if not T.HAVE_UI then return end
	local function blocked(name, set)
		local w = T.newWorld()
		local m = mage(w)
		T.settle(w)
		set(m)
		w:advance(DELAY + 60)
		ok(not up(m), "never " .. name)
		eq(bird(m).TryMageTip(), false, "TryMageTip says no " .. name)
		T.clean(w)
	end
	blocked("in a fight", function(m)
		m.env.InCombatLockdown = function() return true end
		m.env.UnitAffectingCombat = function() return true end
	end)
	blocked("in an instance", function(m) m.env.IsInInstance = function() return true, "party" end end)
	blocked("in a raid", function(m) m.env.IsInRaid = function() return true end end)
	blocked("during a ride", function(m)
		m.W.ride = { status = "requested", driver = "anita", driverName = "Anita", dest = "Stormwind", price = 5000 }
	end)
	blocked("with a summon waiting", function(m)
		m.env.C_SummonInfo = m.env.C_SummonInfo or {}
		m.env.C_SummonInfo.GetSummonConfirmTimeLeft = function() return 100 end
	end)
	blocked("with an Eats order", function(m)
		m.W.Eats.MyOrder = function() return { state = "waiting", at = 1 } end -- stub: an order waiting for its Mage
	end)
	blocked("with the Wuber window open", function(m) m.W.UI.Toggle(true) end)
	-- shown, then a fight starts: it goes
	local w = T.newWorld()
	local m = mage(w)
	T.settle(w)
	w:advance(DELAY + 10)
	ok(up(m), "shown")
	m.env.InCombatLockdown = function() return true end
	m.env.UnitAffectingCombat = function() return true end
	m:fire("PLAYER_REGEN_DISABLED")
	w:advance(0.5)
	ok(not up(m), "a fight takes it away")
	T.clean(w)
end)

test("mage tip: never over the window or another card, and clear of the big round button", function()
	if not T.HAVE_UI then return end
	-- another Wuber card on screen: it waits
	do
		local w = T.newWorld()
		local m = mage(w)
		T.settle(w)
		local news = m.env.CreateFrame("Frame", "WuberNewsCard", m.env.UIParent)
		news:SetSize(300, 120)
		news:SetPoint("CENTER")
		news:Show()
		w:advance(DELAY + 30)
		ok(not up(m), "waits while the What's new card is up")
		news:Hide()
		w:advance(10)
		ok(up(m), "comes once the other card has gone")
		T.clean(w)
	end
	for _, name in ipairs({ "WuberNextStopCard", "WuberHelperNudgeCard", "WuberHelperCopyBox", "WuberEatsOfferCard", "WuberTipCard" }) do
		local w = T.newWorld()
		local m = mage(w)
		T.settle(w)
		local other = m.env.CreateFrame("Frame", name, m.env.UIParent)
		other:SetSize(260, 90)
		other:SetPoint("TOP", m.env.UIParent, "TOP", 0, -140)
		other:Show()
		w:advance(DELAY + 30)
		ok(not up(m), "waits while " .. name .. " is up")
		T.clean(w)
	end
	-- a card that comes after it, or the window opening: the Mage tip goes
	do
		local w = T.newWorld()
		local m = mage(w)
		T.settle(w)
		w:advance(DELAY + 10)
		ok(up(m), "shown")
		local other = m.env.CreateFrame("Frame", "WuberNextStopCard", m.env.UIParent)
		other:SetSize(260, 90)
		other:SetPoint("TOP", m.env.UIParent, "TOP", 0, -140)
		other:Show()
		w:advance(2)
		ok(not up(m), "goes when another card comes")
		T.clean(w)
	end
	do
		local w = T.newWorld()
		local m = mage(w)
		T.settle(w)
		w:advance(DELAY + 10)
		ok(up(m), "shown")
		m.W.UI.Toggle(true)
		w:advance(0.5)
		ok(not up(m), "goes when the Wuber window opens")
		T.clean(w)
	end
	-- the big round button where the card would go: the card is placed clear of it
	do
		local w = T.newWorld()
		local m = mage(w, { screenW = 1365, screenH = 768 })
		T.settle(w)
		local big = m.env.CreateFrame("Button", "WuberDriveButton", m.env.UIParent)
		big:SetSize(120, 120)
		big:SetPoint("TOP", m.env.UIParent, "TOP", 0, -120)
		big:Show()
		w:advance(DELAY + 10)
		local c = card(m)
		ok(c and up(m), "shown")
		ok(c and not overlaps(c, big), "clear of the big round button")
		T.clean(w)
	end
end)

test("mage tip: the card fits its words in every language at the smallest and largest window", function()
	if not T.HAVE_UI then return end
	for _, loc in ipairs({ "enUS", "deDE", "koKR", "ruRU", "frFR" }) do
		for _, size in ipairs({ { 1024, 768 }, { 2560, 1440 } }) do
			local w = T.newWorld()
			local m = mage(w, { locale = loc, screenW = size[1], screenH = size[2] })
			T.settle(w)
			w:advance(DELAY + 10)
			local c = card(m)
			ok(c and up(m), loc .. " shown")
			if c then
				m:clickOn(c.how)
				w:advance(0.3)
				local top, bottom = c:GetTop(), c:GetBottom()
				for _, part in ipairs({ c.text, c.line, c.guide, c.box, c.setUp }) do
					if H.visible(part) then
						ok(part:GetTop() <= top + 0.5 and part:GetBottom() >= bottom - 0.5, loc .. ": a part stays inside the card")
						ok(part:GetLeft() >= c:GetLeft() - 0.5 and part:GetRight() <= c:GetRight() + 0.5, loc .. ": a part stays inside the card's width")
					end
				end
				ok(not overlaps(c.setUp, c.box), loc .. ": the box and Set it up do not overlap")
				ok(not overlaps(c.line, c.guide), loc .. ": the guide line is under the line")
				ok(c:GetLeft() >= 0 and c:GetTop() <= m.env.UIParent:GetHeight() + 0.5, loc .. ": on screen")
			end
			T.clean(w)
		end
	end
end)

test("mage tip: switching the setting off while the window is closed takes the card away", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = mage(w)
	T.settle(w)
	w:advance(DELAY + 10)
	ok(up(m), "the card is up")
	ok(not m.W.UI.IsShown(), "the Wuber window is closed (so only the setting can take the card away)")
	m.W.db.mageTip = false
	m.W.Fire("SETTINGS", "mageTip")
	w:advance(0.5)
	ok(not up(m), "the card is gone")
	T.clean(w)
	-- another setting changing leaves it be
	local w2 = T.newWorld()
	local m2 = mage(w2)
	T.settle(w2)
	w2:advance(DELAY + 10)
	ok(up(m2), "the card is up")
	m2.W.Fire("SETTINGS", "somethingElse")
	w2:advance(0.5)
	ok(up(m2), "another setting leaves it be")
	T.clean(w2)
end)

test("mage tip: never the word free, in any language", function()
	if not T.HAVE_UI then return end
	local keys = { "You're a Mage. Riders need your food and water.", "Deliver it with Wuber Eats: riders order from you, and you set your own fee.",
		"Set it up", "How it works", "Watch the 3-minute guide: wuber.io/mage", "Mage tip" }
	for _, loc in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local w = T.newWorld()
		local m = mage(w, { locale = loc })
		T.settle(w)
		for _, k in ipairs(keys) do
			local text = m.W.L[k]
			ok(type(text) == "string" and text ~= "", loc .. ": a text for " .. k)
			if type(text) == "string" then ok(not text:lower():find("free", 1, true), loc .. ": no free in " .. k) end
		end
		T.clean(w)
	end
end)
