-- Module: UI.Rider.Ride
-- Purpose: The Driver-found screen (accepted to paying: steps, invite, portal, arrived, pay) and
--   UI.DoAction. (design 4, C) A back chevron at its top left (s.back) shows Home with the tabs; the ride carries on.
--   (2.6.0 look) When you pay, the status bar sits in the pay card right under the tip row and the card fits it.
--   Also the Finding screen (the request waits for its answer: the countdown and Cancel request).
-- API: UI.DoAction, UI.FlexText, UI.RitualText
-- Internals: buildFound, buildFinding, leaveRow, invitePending, buildKitchen, kitchenTick, passTick, verAtLeast, founderLook,
--   fitHeader (Mod.fitHeader), Mod.crewWait (2.5.2: the summon waits for a clicker), s.payRows (the pay card's rows)
-- Uses: UI.Kit, UI.Secure, UI.Rider.HomeMap, UI.Rider.Confirm, UI.Rider.Booking
-- Later: UI.Share (the share pill's registration, at run time)
-- Events: listens Listen RITUAL; fires (none)
-- Standalone: no
-- Test: tests/ui/rider/ride_test.lua
-- From: UI.lua 2945-3672 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Rider.Ride", { "UI.Kit", "UI.Secure", "UI.Rider.HomeMap", "UI.Rider.Confirm", "UI.Rider.Booking" })

local KitMod = W.Mod("UI.Kit")
local SecureMod = W.Mod("UI.Secure")
local HomeMapMod = W.Mod("UI.Rider.HomeMap")
local ConfirmMod = W.Mod("UI.Rider.Confirm")
local Booking = W.Mod("UI.Rider.Booking")
local INNER = KitMod.INNER
local N = KitMod.N
local PAD = KitMod.PAD
local REQUEST_TIMEOUT = KitMod.REQUEST_TIMEOUT
local RIDE_RANK = KitMod.RIDE_RANK
local S = KitMod.S
local duration = KitMod.duration
local ui = KitMod.ui
local WIN_W = KitMod.WIN_W
local call = KitMod.call
local cancellable = KitMod.cancellable
local clamp = KitMod.clamp
local inCombat = KitMod.inCombat
local inGroup = KitMod.inGroup
local inGroupWith = KitMod.inGroupWith
local money = KitMod.money
local now = KitMod.now
local ordinal = KitMod.ordinal
local rideView = KitMod.rideView
local safeScript = KitMod.safeScript
local setShown = KitMod.setShown
local buildMapPanel = HomeMapMod.buildMapPanel
local updateMap = HomeMapMod.updateMap
local leaveGroup = ConfirmMod.leaveGroup
local tierChip = ConfirmMod.tierChip
local T = W.Theme
local noGlow = T.NoGlow -- (design round 1) the shared no-op glow, Theme.Widgets
local A = T.Animate
local Try = T.Try
local UI = W.UI

-- (design 4, A2) the portal still is drawn square (its soft edge fades to clear, so no square shows) and LARGE: the room the
-- hidden tab bar left. max/min: the size's limits; top: clear of the dark header bar; gap: under it, before the headline;
-- base: the size at which the headline keeps its old place (everything under it moves by size - base); foot: kept free
-- between the last live card and the link; first: before the first fit. min: the size wanted (the tests); a page too full for it
-- gets the largest that fits. The size is worked out from the room each time (Ride.fitHero), never typed per state.
-- (design 4, lead) top is 24, not 8: the rider's own "you" dot of the map strip stands between the header bar and the
-- picture (4 under the bar, 14 high, 6 clear above the picture), so nothing is hidden to make the picture fit; base follows
-- (44 = 60 less the 16 the picture moved down), so the headline is still 8 under the picture.
local PORTAL = { max = 200, min = 104, top = 24, gap = 8, base = 44, foot = 6, first = 88 }
local PORTAL_TURN = 8 -- seconds for one full turn (the approved preview)
local STEPS = W.LWords(function() return { W.L["Accepted"], W.L["Invite"], W.L["Portal"], W.L["Arrived"], W.L["Pay"] } end)
local REACHED = { accepted = 1, invited = 2, ingroup = 2, summoning = 3, portal = 3, arrived = 4, paying = 5, done = 5 }
local STEP_X0, STEP_GAP = 34, 73
local STEP_LABEL_GAP = 10 -- the least room between two step words

-- How far each step's word moves from under its node (0 for words that fit): a word never leaves the window (3 from
-- each side) and keeps STEP_LABEL_GAP from the next ("Angenommen" ran into "Einladen"): T.FlowSpread places them from each
-- other's edges. Each word is measured as the game draws it (T.FlowNeed of its label, labels[i]; else the font table), so
-- Russian, Korean and Chinese move too. fits = false: the words together are wider than the window (they take two lines).
function Mod.stepLabelOffsets(names, labels)
	local widths, centres = {}, {}
	for i, name in ipairs(names) do
		centres[i] = STEP_X0 + (i - 1) * STEP_GAP
		local m = labels and labels[i] and type(T.FlowNeed) == "function" and T.FlowNeed(labels[i]) or nil
		if not m or m <= 0 then
			m = (type(T.MeasureText) == "function" and N(T.MeasureText(name, "caption", "medium")) or 0) * 1.06
		end
		widths[i] = m
	end
	-- (a /reload after the update, Theme/Flow.lua not loaded yet: the words stay under their nodes until the restart)
	if type(T.FlowSpread) ~= "function" then
		local dx = {}
		for i = 1, #names do dx[i] = 0 end
		return dx, true
	end
	return T.FlowSpread(widths, centres, { gap = STEP_LABEL_GAP, edge = 3, lo = 0, hi = WIN_W })
end
-- (design 3) with no second line under the live title (display, about 34 high) the steps row rises by this much, not more:
-- it keeps 8 under the title's bottom (the title's top is HEAD_H + 78, the steps are HEAD_H + 144 with a line)
local NO_SUB_LIFT = 24
-- (design 4, C) the back chevron at the top left, as on the pushed pages (Confirm's size, place and tooltip): Back
-- shows Home with the tabs and leaves the ride alone (UI.Show("home")); the black pill opens this page again. left:
-- where the level chip's room (live look) and the warning (pay look) start, 8 after it; the title (pay look) follows
-- it by 12; row: what the chevron's row adds to the live look's dark bar (the route has the row under it).
local BACK = { size = 36, x = 16, y = 10, gap = 8, title = 12, row = 36, tip = {} }
BACK.left = BACK.x + BACK.size + BACK.gap
W.LWords(function() BACK.tip[1], BACK.tip[2] = W.L["Back"], W.L["Back to the list of drivers."] end)
-- (round 13, I16) the dark bar over the portal: the route and the level chip. (design 4, C) Two rows now: the back
-- chevron, the level chip and the window's x, then the route with the whole width to itself; the page has the room
-- (the tab bar is away while it shows), and neither the route nor the chip gives way to the chevron.
local HEAD_H = 44 + BACK.row

-- (round 13, I16) the route and the level chip share the bar. (design 4, C) Each has a row: the route the lower one,
-- as wide as the page's content; the chip the upper one, between the back chevron and the window's x. A chip that
-- is wider than that room says just the level ("Silver"); when that still doesn't fit, it steps aside (the pay look
-- shows it by the title).
-- (design 2, C) the bar ends before the window's x. A ride under way shows the x alone, as the mockup draws it:
-- the cog steps aside while this screen shows (UI.HeadPush; Settings is a tab away).
local function headRight() return (UI.HeadRoom and N(UI.HeadRoom("x")) or 48) + 4 end
local function fitHeader(s, rv)
	local route, chip = s.route, s.tier
	route:SetMaxWidth(INNER)
	route:Update(rv.dest)
	if not chip:IsShown() then return end
	local room = WIN_W - BACK.left - headRight()
	if (N(chip:GetWidth()) or 90) <= room then return end
	local t = math.max(0, math.min(3, math.floor(type(W.Tier) == "function" and N(call(W.Tier)) or 0)))
	local look = T.TIER[t]
	if t >= 1 and look then chip:SetChip(type(W.TierName) == "function" and S(call(W.TierName, t)) or look.name, look.colour) end
	if (N(chip:GetWidth()) or 90) > room then chip:Hide() end
end
Mod.fitHeader = fitHeader

-- A group invite is waiting in the game's invite box (and Wuber didn't accept it for you).
local function invitePending(rv)
	if rv and rv.raw and W.Plain(rv.raw.autoAccepted) == true and inGroup() then return false end
	if type(StaticPopup_FindVisible) ~= "function" then return true end
	return call(StaticPopup_FindVisible, "PARTY_INVITE") ~= nil
end

-- A trade window is open (the Found screen then says exactly what to type).
local function tradeOpen()
	if W.tradeOpen then return true end
	local f = TradeFrame
	if type(f) ~= "table" or type(f.IsShown) ~= "function" then return false end
	return W.Plain(call(f.IsShown, f)) == true
end

local function foundTexts(rv)
	local who, dest, price = rv.short, W.PlaceLabel(rv.dest), money(UI.PayTotal(rv)) -- (dest is shown only: the label)
	local payto = rv.payto or who
	local st = rv.state
	if rv.portalUp then
		local blank = rv.raw and W.Plain(rv.raw.summonNoName) == true
		local sub = blank and W.Lf("%s is summoning you to %s", rv.summoner or who, dest) or W.Lf("Ready to teleport to %s", dest)
		return W.L["The portal is up"], sub,
			W.L["Accept the summon"], W.L["Click Accept summon below, or Accept on the game's summon window."]
	elseif st == "accepted" then
		local eta = rv.etaAt and math.max(0, math.ceil(rv.etaAt - now())) or rv.eta
		local invite = (eta and eta > 0) and W.Lf("A group invite is on its way in about %s s.", eta) or W.L["A group invite is on its way shortly."]
		return W.Lf("%s accepted", who), invite,
			W.L["Keep this window handy"], W.Lf("Accept the invite when it comes. You'll be summoned to %s.", dest)
	elseif st == "invited" then
		return W.Lf("%s invited you", who), W.L["Join the group to be summoned."],
			W.L["Accept the invite"], W.Lf("Click Accept invite below to join %s's group.", who)
	elseif st == "ingroup" then
		return W.L["You're in the group"], rv.summonFailed and W.L["Summon didn't go through, the driver is trying again"] or "",
			W.L["Stay put"], W.L["Accept the portal when it pops up."]
	elseif st == "summoning" then
		return W.L["Your summon is under way"], rv.finishing and W.L["The driver's summon is finishing..."] or W.Lf("Your portal to %s is coming.", dest),
			W.L["Almost there"], W.L["When the summon window shows, accept it."]
	elseif st == "arrived" then
		return W.L["You've arrived"], W.Lf("Welcome to %s.", dest),
			(rv.payto and W.Lf("Pay %s %s", payto, price) or W.Lf("Trade %s %s", who, price)),
			W.Lf("%s opens a trade. Put %s in and accept.", payto, price)
	elseif st == "paying" then
		return W.L["Time to pay"], (rv.payto and W.Lf("Put %s in the trade window for %s.", price, payto) or W.Lf("Put %s in the trade window.", price)),
			(rv.payto and W.Lf("Pay %s %s", payto, price) or W.Lf("Trade %s %s", who, price)), W.Lf("Put %s in the trade window and click Trade.", price)
	end
	return W.L["On the way"], "", "", ""
end

---------------------------------------------------------------------------
-- Round 8: the live portal tracker (5.10), the passphrase (5.7), the founder's gold
-- ring (5.13) and the arrival share line (5.12)
---------------------------------------------------------------------------

-- "2.3.0" >= "2.2.1"
local function verAtLeast(v, want)
	if type(W.VerAtLeast) ~= "function" then error("UI.Rider.Ride: W.VerAtLeast missing") end
	return W.VerAtLeast(v, want)
end
Mod.verAtLeast = verAtLeast

-- The tracker's line for the ride's last G (W.ride.ritual = { phase, tapped, need, caster }):
-- text, tapped, need; nil when there is nothing live to say.
function UI.RitualText(rv)
	local r = rv and rv.raw
	local g = r and r.ritual
	if type(g) ~= "table" then return nil end
	local phase = S(g.phase)
	local tapped, need = math.max(0, math.min(9, N(g.tapped) or 0)), math.max(0, math.min(9, N(g.need) or 2))
	local caster = S(g.caster) and W.ShowName(S(g.caster), "driver") or rv.short
	if phase == "q" or phase == "w" then -- (2.5.2: w, the summon waits for a clicker; the line under the title says so)
		local pos = N(rv.position)
		return W.L["In the queue"] .. ((pos and pos >= 1) and (" · " .. ordinal(pos)) or ""), 0, need
	elseif phase == "t" then
		return W.Lf("%s is getting ready", caster), 0, need
	elseif phase == "c" then
		return W.L["Opening rift..."], 0, need
	elseif phase == "h" then
		return W.Lf("Opening rift... %s/%s clickers tapped", tapped, need), tapped, need
	elseif phase == "s" then
		-- (2.7.0) no offer after the wait ("no summon here" went): stop saying "accept it"
		if rv.unheard and not rv.portalUp then return W.L["The driver's summon is finishing..."], need, need end
		return W.L["Summon sent - accept it!"], need, need
	elseif phase == "f" then
		return W.L["The rift closed - trying again"], 0, need
	end
	return nil
end

-- the tracker card: one line and a pip per clicker (lit by alpha, never scale)
local function buildKitchen(f)
	local k = T.Card(f, INNER, 36, { colour = { 0.17, 0.12, 0.27, 1 }, radius = 18, shadow = false })
	k.icon = T.Icon(k, "portal", 18, "glow", "ARTWORK")
	k.icon:SetPoint("LEFT", k, "LEFT", 14, 0)
	k.text = T.Text(k, "sub", "white", "LEFT", "bold")
	k.text:SetPoint("LEFT", k.icon, "RIGHT", 9, 0)
	k.text:SetWidth(INNER - 100)
	T.Lines(k.text, 2)
	k.pips = {}
	for i = 1, 2 do
		local pip = T.Circle(k, 12, "glow", "ARTWORK")
		pip:SetPoint("RIGHT", k, "RIGHT", -14 - (2 - i) * 18, 0)
		pip:SetAlpha(0.25)
		k.pips[i] = pip
	end
	k:EnableMouse(true)
	T.Tip(k, W.L["The summon, live"], W.L["Your driver's Wuber says how the summon is going: the caster, then each helper's click on the portal."])
	k:Hide()
	return k
end

local function kitchenTick(s, rv)
	local k = s.kitchen
	if not W.Advanced() then
		if k:IsShown() then k:Hide() end
		return false
	end
	local text, tapped, need
	if rv and rv.rank >= RIDE_RANK.accepted and rv.rank < RIDE_RANK.arrived then text, tapped, need = UI.RitualText(rv) end
	if not text then
		if k:IsShown() then k:Hide() end
		return false
	end
	-- a longer line wraps, never cut (two lines allowed: T.Lines at build)
	k.text:SetText(text)
	for i, pip in ipairs(k.pips) do
		local lit = i <= (tapped or 0)
		setShown(pip, i <= (need or 2))
		local want = lit and 1 or 0.25
		if pip.want ~= want then
			pip.want = want
			if T.FxLevel() == "off" or not k:IsVisible() then
				pip:SetAlpha(want)
			else
				T.Tween(pip, N(pip:GetAlpha()) or 0.25, want, function(p, v) p:SetAlpha(v) end)
			end
		end
	end
	if not k:IsShown() then A.FadeIn(k, 0.2) end
	return true
end

-- "Passphrase: Violet Otter" once in the driver's group,
-- only when the driver shows it (round 9: the driver's "Show ride passphrase", off by default;
-- the flag is cached on the ride, W.ride.showPass, so the line stays when the driver's entry goes).
local function passTick(s, rv)
	local words
	if rv and rv.rank >= RIDE_RANK.ingroup and rv.rank < RIDE_RANK.arrived and type(W.Passphrase) == "function" then
		if rv.raw and rv.raw.showPass == true then words = S(call(W.Passphrase, rv.id, W.myKey)) end
	end
	setShown(s.pass, words ~= nil)
	setShown(s.passHit, words ~= nil)
	if words then s.pass:SetText(W.Lf("Passphrase: %s", T.Code("white") .. words .. "|r")) end
	s.passWords = words
end

-- the gold rune ring for a founder's or VIG's summon (W.GoldSummon; any doubt: violet)
local function founderLook(hero, rv)
	local fn = W.GoldSummon or W.FounderSummon
	local gold = rv and type(fn) == "function" and call(fn, rv.raw) == true or false
	if hero.gold == gold then return end
	hero.gold = gold
	if hero.runesSet then hero.runes:SetTexture(T.MEDIA .. (gold and "fx\\runes_gold" or "fx\\runes")) end
	hero.runes:SetVertexColor(T.RGB(gold and "gold" or "glow"))
	hero.runes:SetAlpha(gold and 0.55 or 0.4) -- strength by region alpha, never the colour's
	hero.glow:SetVertexColor(T.RGB(gold and "gold" or "accent", 0.9))
	-- the same still, desaturated and tinted with the gold token (design 4, A)
	Try(hero.art, "SetDesaturated", gold)
	hero.art:SetVertexColor(T.RGB(gold and "gold" or "white"))
end

-- The arrival share line (5.12): "Summoned to Undercity by Anita with Wuber - 9 min saved."
-- (the time only when known; a time worked out, not timed, says about). No price, no link, no "gold".
function UI.FlexText(rv)
	if not rv or not S(rv.dest) then return nil end
	local who = rv.summoner or rv.short
	local line = "Summoned to " .. rv.dest .. " by " .. who .. " with Wuber"
	local saved = N(rv.saved)
	if saved and saved >= 60 then
		local how = rv.raw and S(rv.raw.savedHow)
		local about = not (how == "own" or how == "shared")
		line = line .. " - " .. (about and "about " or "") .. duration(saved) .. " saved"
	end
	line = line .. "."
	if type(W.SentenceSpam) == "function" and call(W.SentenceSpam, line) then return nil end
	return W.Clean(line, 240)
end

-- Found (accepted to paying). Two looks (the author's picks):
--   on the way (03 v1): a live portal over the top, the title and line centred, the steps,
--     the driver, then one amber safety card when the summoner is somewhere else, and the
--     big Accept summon;
--   arrived (04 v1): the title over the map strip, the steps, then the pay card: TYPE IN TRADE
--     WINDOW, the exact silver big and gold, the fare and tip, the tip buttons (No tip, 10%,
--     20%, Custom: the stops 0 to 100%), what flying would have cost; then a status pill with a
--     spinner until the trade opens. A stranger's trade puts the amber card over the title.
--     (2.6.0 look) what flying would have cost sits under the fare line, and the status pill (s.action) sits in the
--     card 10 under the tip row, the card ending 14 under it (s.payRows), End ride just under the card: no empty
--     room between the tips and the status.
-- (arcane fx) the arcane pack on the Driver-found screen. Everything is made the first time it is wanted (no sheet is
-- loaded before), click-through, and on frames of its own with no text (W.FX keeps Light / Off / Reduce motion still,
-- and the rift never plays in combat or on Light):
--   the summoning circle behind the portal picture while the summon is cast and the portal is open (it draws itself,
--     then turns; Light and Off show its resting seal);
--   the dimensional rift tearing open once over the portal when it opens (Full only, never in combat);
--   the hourglass of stars left of the portal while the driver is on the way (accepted, invited, in the group);
--   the portal key right of the portal when the portal is ready to take.
-- Each piece is wholly inside or wholly clear of every other box on the page: the circle, the rift, the hourglass and
-- the key lie in click-through boxes that cut them off (FX.Clip) under the dark header bar and above the headline, the
-- hourglass and key just clear of the circle and the rift either side.
local CIRCLE_STATES = { summoning = true, portal = true }
local WAIT_STATES = { accepted = true, invited = true, ingroup = true }
-- the portal's fx box: from under the dark header bar to just above the headline, the page's width; cuts off what it holds
local function arcaneBox(s, parent)
	local FXm = W.FX
	if not (FXm and type(FXm.Clip) == "function") then return parent end
	local box = FXm.Clip(parent)
	box:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, -(HEAD_H + 2))
	box:SetPoint("TOPRIGHT", s.frame, "TOPRIGHT", 0, -(HEAD_H + 2))
	box:SetPoint("BOTTOM", s.hero.art, "BOTTOM", 0, -(PORTAL.gap - 2))
	return box
end
local function arcaneBook(parent, name, size)
	local FXm = W.FX
	if not (FXm and type(FXm.Flipbook) == "function") then return nil end
	local ok, b = pcall(FXm.Flipbook, parent, name, size)
	return ok and b or nil
end
local function arcaneUpdate(s, rv)
	local FXm = W.FX
	if not FXm or not rv then return end
	local hero, art = s.hero, s.hero and s.hero.art
	if not art then return end
	local live = s.mode == "live"
	local st = rv.state
	local aw = N(art:GetWidth()) or PORTAL.first
	if aw <= 0 then aw = PORTAL.first end
	-- the summoning circle, behind the portal picture
	local wantCircle = live and CIRCLE_STATES[st] == true
	if wantCircle and not s.circle then
		s.backBox = s.backBox or arcaneBox(s, s.head) -- behind the portal picture
		if s.backBox ~= s.head then s.backBox:SetFrameLevel(math.max(N(s.head:GetFrameLevel()) or 0, (N(hero:GetFrameLevel()) or 1) - 1)) end
		s.circle = arcaneBook(s.backBox, "summon_loop", aw)
		if s.circle then
			s.circle:SetPoint("CENTER", art, "CENTER", 0, 0)
			s.circle:SetFrameLevel(math.max(N(s.backBox:GetFrameLevel()) or 0, (N(hero:GetFrameLevel()) or 1) - 1))
			s.circle:Hide()
			s.circle.onDone = function(b) pcall(b.SetBook, b, "summon_loop") end
		end
	end
	if s.circle then
		if wantCircle then
			s.circle:SetSize(aw * 1.25, aw * 1.25)
			if not s.circle:IsShown() then
				s.circle.done = false
				s.circle:SetBook(FXm.Mode() == "full" and "summon_build" or "summon_loop")
				s.circle:Show()
			end
		else
			s.circle:Hide()
		end
	end
	-- the rift, once a ride, as the portal opens while the page watches: a page that first sees the ride at the portal
	-- (built after a /reload) does not tear it open again
	local seenBefore = s.arcaneId == rv.id and s.arcaneSt ~= nil and s.arcaneSt ~= "portal"
	s.arcaneId, s.arcaneSt = rv.id, st
	s.frontBox = s.frontBox or arcaneBox(s, hero) -- over the portal picture
	if live and st == "portal" and seenBefore and s.riftFor ~= rv.id then
		s.riftFor = rv.id
		local inCombat = type(W.InCombat) == "function" and W.InCombat() == true
		if FXm.Mode() == "full" and not inCombat and type(FXm.Play) == "function" then
			if not s.riftHost then
				s.riftHost = CreateFrame("Frame", nil, s.frontBox)
				s.riftHost:SetSize(1, 1)
				s.riftHost:SetPoint("CENTER", art, "CENTER", 0, 0)
				Try(s.riftHost, "EnableMouse", false)
			end
			pcall(FXm.Play, "dimensional_rift", s.riftHost, { size = aw * 1.3, level = 4 })
		end
	end
	-- the hourglass (waiting) and the portal key (ready), either side of the portal, clear of the rift (1.3 x the
	-- picture) and the circle (1.25 x) round it
	local side = math.ceil(aw * 0.15) + 6
	local wantGlass = live and WAIT_STATES[st] == true
	if wantGlass and not s.glass then
		s.glass = arcaneBook(s.frontBox, "hourglass", 34)
	end
	if s.glass then
		s.glass:ClearAllPoints()
		s.glass:SetPoint("RIGHT", art, "LEFT", -side, 0)
		setShown(s.glass, wantGlass)
	end
	local wantKey = live and st == "portal"
	if wantKey and not s.key then
		s.key = arcaneBook(s.frontBox, "portal_key", 38)
	end
	if s.key then
		s.key:ClearAllPoints()
		s.key:SetPoint("LEFT", art, "RIGHT", side, 0)
		setShown(s.key, wantKey)
	end
end

local function buildFound(body)
	local s = { frame = CreateFrame("Frame", nil, body) }
	local f = s.frame
	f:SetAllPoints(body)
	f:Hide()
	if UI.HeadPush then
		UI.HeadPush(f)
		f:HookScript("OnShow", function() pcall(UI.HeadPush) end)
		f:HookScript("OnHide", function() pcall(UI.HeadPush) end)
	end
	-- the map strip behind the title: you, the drivers, and the route to where you're going
	s.map = buildMapPanel(f, 156, 156)
	s.map.strip = true
	-- (design 4, X2) the dark header bar is two rows tall: the you dot stands 4 clear under its lower edge (half its 14, then 4)
	s.map.meMin = HEAD_H + 2 + 4 + 7
	s.map.zone:Hide()
	s.map.net:Hide()
	s.map:SetAlpha(0.85)
	local head = CreateFrame("Frame", nil, f)
	head:SetAllPoints(f)
	head:SetFrameLevel(s.map:GetFrameLevel() + 12)
	s.head = head

	-- the live portal (on the way): a glow, a slow rune ring and the portal flipbook
	-- (a flat ring, as seen from the side: sized, never scale-animated; the flipbook turns it)
	-- (round 13, I16: under the dark header bar, clear of the route and the level chip)
	local hero = CreateFrame("Frame", nil, head)
	hero:SetSize(220, PORTAL.first)
	hero:SetPoint("TOP", f, "TOP", 0, -(HEAD_H + 2 + PORTAL.top)) -- (design 4, A2) the picture's top is PORTAL.top under the dark header bar, clear of the you dot
	hero.glow = noGlow() -- (design 1) the portal has no glow behind it; founderLook still colours it
	-- the rune ring is an effect sheet: its file is set the first time the portal shows (lazy)
	hero.runes = hero:CreateTexture(nil, "ARTWORK")
	hero.runes:SetSize(224, 80)
	hero.runes:SetPoint("CENTER", hero, "CENTER")
	hero.runes:SetVertexColor(T.RGB("glow"))
	hero.runes:SetAlpha(0.4)
	Try(hero.runes, "SetBlendMode", "ADD")
	-- (design 4, A) the portal is ONE still picture (media/portal_still, made by tools/art/still.py) that the game
	-- turns in place: one full turn every PORTAL_TURN seconds, anticlockwise (A.Spin works the angle out from the
	-- clock). A founder's summon is the same picture, desaturated and tinted gold. No flipbook, no second file.
	hero.runes:Hide() -- the flat rune ring does not sit behind a round picture
	hero.art = hero:CreateTexture(nil, "ARTWORK", nil, 1)
	hero.art:SetSize(PORTAL.first, PORTAL.first) -- Ride.fitHero sets the size from the room
	hero.art:SetPoint("TOP", hero, "TOP", 0, 0)
	hero.art:SetTexture(T.MEDIA .. "portal_still")
	hero.art:SetBlendMode("BLEND")
	hero.spin = A.Spin(hero.art, PORTAL_TURN, false)
	-- Reduce motion (or effects off) stops the turn: the picture stands upright; it turns again when the switch goes off
	hero:SetScript("OnUpdate", function()
		local still = (T.ReduceMotion and T.ReduceMotion()) or (T.FxLevel and T.FxLevel() == "off")
		if still then
			if hero.spin.driver and hero.spin.driver:IsShown() then hero.spin:Stop() end
			Try(hero.art, "SetRotation", 0)
		elseif hero.spin.driver and not hero.spin.driver:IsShown() then
			hero.spin:Start()
		end
	end)
	s.hero = hero

	s.title = T.Text(head, "title", "white", "LEFT", "bold")
	s.title:SetWidth(INNER - 100)
	s.sub = T.Text(head, "body", "muted", "LEFT", "regular")
	s.sub:SetWidth(INNER)
	Try(s.sub, "SetWordWrap", true)
	-- (round 13, I16) the route and the level chip on a dark bar of their own above the portal:
	-- never on its bright glow, the route's start never cut to "Or..."
	local bar = CreateFrame("Frame", nil, head)
	bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	bar:SetHeight(HEAD_H + 2) -- (design 2, C) the window's buttons lie on it, whole
	bar:SetFrameLevel((N(hero:GetFrameLevel()) or 0) + 6)
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints(bar)
	bar.bg:SetColorTexture(0.07, 0.06, 0.13, 0.97)
	bar.fade = T.Tex(bar, "fade", "BACKGROUND", 1)
	bar.fade:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
	bar.fade:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, 0)
	bar.fade:SetHeight(10)
	bar.fade:SetVertexColor(0.07, 0.06, 0.13, 0.9)
	s.bar = bar
	s.tier = tierChip(head)
	s.tier:SetPoint("TOPRIGHT", f, "TOPRIGHT", -headRight(), -24)
	s.tier:SetFrameLevel((N(bar:GetFrameLevel()) or 0) + 2)

	-- the progress line
	local prog = CreateFrame("Frame", nil, head)
	prog:SetSize(WIN_W, 50)
	prog:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -100)
	s.prog = prog
	-- a dark band under the stepper: the map's route dots never run behind its labels
	prog.fade = T.Tex(prog, "fade", "BACKGROUND", -3)
	prog.fade:SetPoint("BOTTOMLEFT", prog, "TOPLEFT", 0, -2)
	prog.fade:SetPoint("BOTTOMRIGHT", prog, "TOPRIGHT", 0, -2)
	prog.fade:SetHeight(22)
	prog.fade:SetVertexColor(T.RGB("black", 0.96))
	prog.band = prog:CreateTexture(nil, "BACKGROUND", nil, -3)
	prog.band:SetColorTexture(T.RGB("black", 0.96))
	prog.band:SetPoint("TOPLEFT", prog, "TOPLEFT", 0, -2)
	prog.band:SetPoint("BOTTOMRIGHT", prog, "BOTTOMRIGHT", 0, 0)
	local track = prog:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(T.RGB("line"))
	track:SetHeight(3)
	track:SetPoint("LEFT", prog, "TOPLEFT", STEP_X0, -8)
	track:SetWidth(STEP_GAP * 4)
	s.fill = prog:CreateTexture(nil, "BORDER")
	s.fill:SetTexture(T.MEDIA .. "hgrad")
	s.fill:SetHeight(4)
	s.fill:SetPoint("LEFT", prog, "TOPLEFT", STEP_X0, -8)
	s.fill:SetWidth(1)
	s.fillCur, s.fillTarget = 0, 0
	s.nodes = {}
	for i, name in ipairs(STEPS) do
		local n = CreateFrame("Frame", nil, prog)
		n:SetSize(16, 16)
		n:SetPoint("CENTER", prog, "TOPLEFT", STEP_X0 + (i - 1) * STEP_GAP, -8)
		n.dot = T.Circle(n, 14, "line", "ARTWORK")
		n.dot:SetPoint("CENTER", n, "CENTER")
		n.pulse = A.Pulse(n, { size = 34, colour = "magenta", alpha = 0.6, period = 1.6, rings = 2, start = false })
		n.label = T.Text(prog, "caption", "muted", "CENTER", "medium")
		n.label:SetText(name)
		s.nodes[i] = n
	end
	-- (text fit, rows that flow) a longer word in another language: the words move apart until each is inside the window and
	-- STEP_LABEL_GAP from the next (words that fit stay put); when even that cannot hold them, each word takes two lines in its own
	-- step's room
	local labels = {}
	for i, n in ipairs(s.nodes) do labels[i] = n.label end
	local stepDx, stepFits = Mod.stepLabelOffsets(STEPS, labels)
	for i, n in ipairs(s.nodes) do
		if not stepFits then
			n.label:SetWidth(STEP_GAP - STEP_LABEL_GAP)
			T.Lines(n.label, 2)
			stepDx[i] = 0
		end
		n.label:SetPoint("TOP", n, "BOTTOM", stepDx[i] or 0, -12) -- (ING-09) the pulse ring reaches 9 under the node: the words start clear of it
	end

	-- the driver
	local card = T.Card(f, INNER, 66, { colour = "card", radius = 16 })
	card.avatar = T.Circle(card, 44, "accent", "ARTWORK")
	card.avatar:SetPoint("LEFT", card, "LEFT", 14, 0)
	card.glyph = T.Icon(card, "summon", 24, "ink", "OVERLAY")
	card.glyph:SetPoint("CENTER", card.avatar, "CENTER")
	card.name = T.Text(card, "body", "white", "LEFT", "bold")
	card.name:SetPoint("TOPLEFT", card, "TOPLEFT", 70, -15)
	card.name:SetWidth(160)
	card.service = T.Text(card, "sub", "muted", "LEFT", "regular")
	card.service:SetPoint("TOPLEFT", card, "TOPLEFT", 70, -37)
	card.service:SetWidth(160)
	card.price = T.Text(card, "title", "gold", "RIGHT", "bold")
	card.price:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -13)
	card.dest = T.Text(card, "caption", "muted", "RIGHT", "regular")
	card.dest:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -39)
	card.dest:SetWidth(90)
	s.card = card

	-- your place in the driver's queue and a live countdown
	local q = T.Card(f, INNER, 36, { colour = { 0.17, 0.12, 0.27, 1 }, radius = 18, shadow = false })
	q.icon = T.Icon(q, "clock", 18, "glow", "ARTWORK")
	q.icon:SetPoint("LEFT", q, "LEFT", 14, 0)
	q.text = T.Text(q, "sub", "white", "LEFT", "bold")
	q.text:SetPoint("LEFT", q.icon, "RIGHT", 9, 0)
	q.text:SetWidth(INNER - 110)
	q.clock = T.Text(q, "body", "white", "RIGHT", "bold")
	q.clock:SetPoint("RIGHT", q, "RIGHT", -16, 0)
	q:EnableMouse(true)
	T.Tip(q, W.L["Your place in line"], W.L["Riders ahead of you are summoned first. The time counts down as the driver works through the line."])
	q:Hide()
	s.queue = q

	-- what to do now (on the way, before the portal)
	local tip = T.Card(f, INNER, 70, { colour = "panel", radius = 16, shadow = false, border = "line" })
	tip.head = T.Text(tip, "body", "white", "LEFT", "bold")
	tip.head:SetPoint("TOPLEFT", tip, "TOPLEFT", 16, -14)
	tip.head:SetWidth(INNER - 32)
	tip.body = T.Text(tip, "sub", "muted", "LEFT", "regular")
	tip.body:SetPoint("TOPLEFT", tip.head, "BOTTOMLEFT", 0, -5)
	tip.body:SetWidth(INNER - 32)
	Try(tip.body, "SetWordWrap", true)
	Try(tip.body, "SetMaxLines", 2)
	s.tip = tip

	-- the amber safety card: the map check before Accept summon (review #26: a warning, never a
	-- block), or a stranger's trade while you pay
	s.alert = T.AlertCard(head, INNER, 72)
	s.alert:EnableMouse(true)
	T.Tip(s.alert, function() return s.alertTitle end, function() return s.alertTip end, "ANCHOR_TOP")
	s.alert:Hide()
	-- round 8: the route header (live look), the live tracker, the passphrase, the share pill
	s.route = Booking.RouteHeader(head, INNER - 120)
	s.route:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(BACK.y + BACK.size + 2)) -- (design 4, C) the row under the chevron
	s.route:SetFrameLevel((N(s.bar:GetFrameLevel()) or 0) + 2)
	s.back = T.RoundButton(head, "back", BACK.size, "card")
	s.back:SetPoint("TOPLEFT", f, "TOPLEFT", BACK.x, -BACK.y)
	s.back:SetFrameLevel((N(s.bar:GetFrameLevel()) or 0) + 3)
	safeScript(s.back, "OnClick", function() UI.Show("home") end)
	T.Tip(s.back, BACK.tip[1], BACK.tip[2])
	s.kitchen = buildKitchen(f)
	s.pass = T.Text(f, "caption", "white", "CENTER", "medium")
	s.pass:SetPoint("TOP", f, "TOP", 0, -(HEAD_H + 350))
	s.pass:SetWidth(INNER)
	s.pass:Hide()
	s.passHit = CreateFrame("Frame", nil, f)
	s.passHit:SetAllPoints(s.pass)
	s.passHit:EnableMouse(true)
	T.Tip(s.passHit, W.L["Passphrase"], W.L["Your driver sees the same words."])
	s.passHit:Hide()
	-- (text fit group 6) as wide as its word needs (the game's measure: the client's font too), 92 at least; T.Reserve below sizes it
	-- again for both its words
	local shareW = math.max(92, math.ceil(N((T.FitWidth(nil, W.L["Share"], "sub", "medium"))) or 0) + 30)
	s.share = T.Pill(head, W.L["Share"], "dark", shareW, 30)
	s.share:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -((UI.HEAD_ROW or 44) + 4)) -- (design 2, C) under the window's buttons (the chip's corner)
	-- (text fit) the secure share overlay lies on it: sized once for both its words and locked (T.Reserve), growing left
	if type(T.Reserve) == "function" then T.Reserve(s.share, { W.L["Share"], W.L["Share after combat"] }) end
	safeScript(s.share, "OnClick", function()
		-- only reached when the secure share button isn't over it (combat, not grouped)
		UI.Toast(inCombat() and W.L["Share after combat"] or W.L["Join a group to share"], "info")
	end)
	T.Tip(s.share, W.L["Share"], function() return s.shareLine and W.Lf("Posts to your group: \"%s\"", s.shareLine) or W.L["Posts one line to your party."] end)
	s.share:Hide()
	if UI.Share and type(UI.Share.Register) == "function" then
		pcall(UI.Share.Register, s.share, function() return W.Advanced() and s.shareLine or nil end, { label = W.L["Share"], onShared = function()
			local rv = rideView()
			if rv then ui.flexShared = ui.flexShared or {} ui.flexShared[rv.id] = true end
			s.shareLine = nil
			UI.Refresh(true)
		end })
	end

	-- the pay card (arrived)
	local pc = T.Card(f, INNER, 216, { colour = "card", radius = 20, border = "line" })
	pc:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -160)
	pc.kicker = T.Text(pc, "caption", "muted", "CENTER", "bold")
	pc.kicker:SetPoint("TOP", pc, "TOP", 0, -18)
	pc.kicker:SetText(W.L["Type in trade window"])
	pc.big = T.Text(pc, "hero", "gold", "CENTER", "bold")
	pc.big:SetPoint("TOP", pc, "TOP", 0, -34)
	pc.big:SetWidth(INNER - 24)
	pc.sub = T.Text(pc, "sub", "muted", "CENTER", "regular")
	pc.sub:SetPoint("TOP", pc, "TOP", 0, -102)
	pc.sub:SetWidth(INNER - 28)
	T.FitOrWrap(pc.sub) -- (REV-r30-1) the longest part-payment line: smaller, or two lines, never cut
	pc.band = pc:CreateTexture(nil, "BACKGROUND", nil, 2)
	pc.band:SetColorTexture(T.RGB("black", 0.18))
	pc.band:SetPoint("TOPLEFT", pc, "TOPLEFT", 1, -126)
	pc.band:SetPoint("TOPRIGHT", pc, "TOPRIGHT", -1, -126)
	pc.band:SetHeight(1)
	pc.flight = T.Text(pc, "caption", "muted", "CENTER", "regular")
	pc.flight:SetPoint("TOP", pc, "TOP", 0, -198)
	pc.flight:SetWidth(INNER - 24)
	T.FitOrWrap(pc.flight) -- (HUNT-138) a long line wraps, never ends in dots
	pc:EnableMouse(true)
	T.Tip(pc, W.L["What to type"], W.L["When the trade opens, type this much in the trade window's money box yourself and click Trade. "]
		.. W.L["The game only lets you put gold in a trade."])
	-- (round 20, B7) a stranger's trade: the card is dimmed under the warning. A separate shaded card
	-- that is Shown/Hidden on every tick (a texture's alpha set at build did not take in the client)
	pc.dim = T.Card(pc, INNER, 216, { colour = { 0.06, 0.05, 0.14, 0.7 }, radius = 20, shadow = false, solid = true })
	pc.dim:SetAllPoints(pc)
	pc.dim:SetFrameLevel(pc:GetFrameLevel() + 30)
	pc.dim:Hide()
	pc:Hide()
	s.pay = pc

	-- the tip buttons: a rounded key with one or two lines, violet when chosen
	local KEY_W, KEY_H, KEY_GAP = (INNER - 28 - 3 * 8) / 4, 52, 8
	-- (2.6.0 look) the card's rows stack from the line under the amount: what flying would have cost, the band, the tip
	-- keys (or the Custom stops), then the status bar (s.action) 10 under them, the card ending 14 under the bar. band: the
	-- band's place at the least; flightGap: the gap over the flying line; keys: band to keys; status: rows to the bar; side: the
	-- keys' and the bar's inset; foot: under the bar; pick: the Custom stops' height and how far over the keys they start
	s.payRows = { band = 126, flightGap = 6, keys = 10, ballerGap = 8, ballerH = 34, status = 10, side = 14, foot = 14, pick = 84, pickUp = 6, tipY = 136 }
	local function tipKey(parent, w, h)
		local b = CreateFrame("Button", nil, parent)
		b:SetSize(w, h)
		b.edge = T.Rounded(b, "line", 13, "BACKGROUND", 0, 1)
		b.bg = T.Rounded(b, "panel", 12, "BACKGROUND", 1)
		b.top = T.Text(b, "body", "white", "CENTER", "bold")
		b.top:SetWidth(w - 8)
		b.bottom = T.Text(b, "caption", "white", "CENTER", "regular")
		b.bottom:SetWidth(w - 8)
		-- (text fit) the keys stand side by side in a row of fixed width: the box never widens a key (grow = false); in another
		-- language its words wrap ("No tip": two lines) or shrink, also in the client's own font (Russian, Korean, Chinese)
		T.Box(b.top, b, { min = w, pad = 8, lines = 2, grow = false })
		T.Lines(b.top, 2) -- "No tip" in a longer language wraps, never cut
		-- (text fit) the amount under it: a step smaller first, then two lines ("(+1g" over "24s)"), never cut, in the client's
		-- own font too; the words reach the key's edges less 2 (the key's round corners are far above and below the line)
		b.bottom:SetWidth(w - 4)
		T.FitOrWrap(b.bottom)
		b:RegisterForClicks("LeftButtonUp")
		function b.Paint(self, top, bottom, on)
			self.on = on and true or false
			self.top:SetText(top or "")
			self.bottom:SetText(bottom or "")
			self.top:ClearAllPoints()
			if bottom and bottom ~= "" then
				-- (a two-line amount: the pair moves apart so the top word stays clear of it)
				local two = self.bottom.wuberWrapped and not self.top.wuberWrapped
				self.top:SetPoint("CENTER", self, "CENTER", 0, two and 13 or 8)
				self.bottom:ClearAllPoints()
				self.bottom:SetPoint("CENTER", self, "CENTER", 0, -9)
				self.bottom:Show()
			else
				self.top:SetPoint("CENTER", self, "CENTER", 0, 0)
				self.bottom:Hide()
			end
			self.bg:SetColor(self.on and "glow" or (self.hover and "hover" or "panel"))
			self.edge:SetColor(self.on and "glow" or "line")
			local tc = self.on and "ink" or "white"
			self.top:SetTextColor(T.RGB(tc))
			self.bottom:SetTextColor(T.RGB(self.on and "ink" or "muted"))
		end
		safeScript(b, "OnEnter", function(self) self.hover = true if not self.on then self.bg:SetColor("hover") end end)
		safeScript(b, "OnLeave", function(self) self.hover = nil if not self.on then self.bg:SetColor("panel") end end)
		T.Press(b, { fill = b.bg })
		return b
	end
	s.tipKeys = {}
	for i = 1, 4 do
		local b = tipKey(pc, KEY_W, KEY_H)
		b:SetPoint("TOPLEFT", pc, "TOPLEFT", 14 + (i - 1) * (KEY_W + KEY_GAP), -136)
		b.pct = UI.TIP_QUICK[i]
		safeScript(b, "OnClick", function(self)
			if self.pct then
				s.picking = false
				UI.SetTipPct(self.pct)
			else
				s.picking = not s.picking
				UI.Refresh(true)
			end
		end)
		s.tipKeys[i] = b
	end
	T.Tip(s.tipKeys[1], W.L["No tip"], W.L["Pay the fare only. You can always tip next time."])
	T.Tip(s.tipKeys[2], W.L["10% tip"], W.L["Add 10% for your Warlock, rounded up to whole silver. Wuber remembers your choice."])
	T.Tip(s.tipKeys[3], W.L["20% tip"], W.L["Add 20% for your Warlock, rounded up to whole silver. Wuber remembers your choice."])
	T.Tip(s.tipKeys[4], W.L["Custom tip"], W.L["Pick any tip from 0 to 100%, rounded up to whole silver. Wuber remembers your choice."])
	-- Custom: every stop, 0 to 100% (buttons built lazily the first time Custom is opened)
	local pick = CreateFrame("Frame", nil, pc)
	pick:SetPoint("TOPLEFT", pc, "TOPLEFT", 10, -130)
	pick:SetPoint("TOPRIGHT", pc, "TOPRIGHT", -10, -130)
	pick:SetHeight(84)
	pick:SetFrameLevel((N(pc:GetFrameLevel()) or 0) + 6)
	pick:EnableMouse(true)
	pick.keys = {}
	pick:Hide()
	s.pick = pick
	-- 2.8.1 BALLER MODE button (per ride, off until pressed; +5g flat tip; press again to undo before trade)
	local bBtn = T.Pill(pc, W.L["BALLER MODE"], "dark", INNER - 28, s.payRows.ballerH)
	bBtn:SetFrameLevel((N(pc:GetFrameLevel()) or 0) + 5)
	bBtn.edge = T.Edge(bBtn, "gold", nil, "BACKGROUND", 3) -- (a line: a filled one shows through a glass button, gold under gold words)
	bBtn:EnableMouse(true)
	bBtn:RegisterForClicks("LeftButtonUp")
	function bBtn.Paint(self, on, wuberHour)
		self.on = on and true or false
		self.wuberHour = wuberHour and true or false
		self:SetLabel(W.L["BALLER MODE"])
		self:SetStyle(self.on and "primary" or "dark")
		if self.edge then self.edge:SetColor("gold") end
		-- (off: the look's gold for words. On: the style's own words, which are dark on the bright gold of a light theme too)
		if self.label and not self.on then self.label:SetTextColor(T.RGB("fare")) end
		if self.wuberHour then
			if not self.whOld then
				self.whOld = T.Text(self, "caption", "muted", "LEFT")
				self.whStrike = self:CreateTexture(nil, "OVERLAY")
				self.whStrike:SetHeight(1.5)
				self.whNew = T.Text(self, "caption", "fare", "LEFT", "bold")
				local fl = CreateFrame("Frame", nil, self)
				fl:SetAllPoints(self)
				fl:EnableMouse(false)
				fl.bg = T.Rounded(fl, "gold", 12, "OVERLAY", 0)
				fl:SetAlpha(0)
				fl:Hide()
				self.whFlash = fl
				local ag = fl:CreateAnimationGroup()
				local a = ag:CreateAnimation("Alpha")
				a:SetFromAlpha(0)
				a:SetToAlpha(0.24)
				a:SetDuration(0.75)
				Try(ag, "SetLooping", "BOUNCE")
				self.whFlashAg = ag
			end
			local oldTxt = money(W.BALLER_TIP or 50000)
			local newTxt = money(W.BALLER_HOUR_TIP or 25000)
			self.whOld:SetText(oldTxt)
			self.whNew:SetText(newTxt)
			local sr, sg, sb = self.label:GetTextColor()
			if self.on then self.whOld:SetTextColor(sr, sg, sb) else self.whOld:SetTextColor(T.RGB("muted")) end
			self.whOld:SetAlpha(self.on and 0.7 or 0.9)
			self.whNew:SetTextColor(sr, sg, sb)
			if self.whStrike.SetColorTexture then self.whStrike:SetColorTexture(sr, sg, sb, 0.95)
			elseif self.whStrike.SetTexture then self.whStrike:SetTexture(sr, sg, sb, 0.95) end
			local lw = N(Try(self.label, "GetStringWidth")) or N(T.MeasureText(W.L["BALLER MODE"], "body", "bold")) or 90
			local ow = N(Try(self.whOld, "GetStringWidth")) or N(T.MeasureText(oldTxt, "caption")) or 18
			local nw = N(Try(self.whNew, "GetStringWidth")) or N(T.MeasureText(newTxt, "caption", "bold")) or 40
			local tot = lw + 8 + ow + 6 + nw
			if self.label then
				self.label:ClearAllPoints()
				self.label:SetPoint("CENTER", self, "CENTER", -(tot - lw) / 2, 0)
			end
			self.whOld:ClearAllPoints()
			self.whOld:SetPoint("LEFT", self.label, "RIGHT", 8, 0)
			self.whStrike:ClearAllPoints()
			self.whStrike:SetPoint("LEFT", self.whOld, "LEFT", -1, 0)
			self.whStrike:SetPoint("RIGHT", self.whOld, "RIGHT", 1, 0)
			self.whNew:ClearAllPoints()
			self.whNew:SetPoint("LEFT", self.whOld, "RIGHT", 6, 0)
			self.whOld:Show()
			self.whStrike:Show()
			self.whNew:Show()
			local reduced = (T.ReduceMotion and T.ReduceMotion() == true) or (W.db and W.db.reduceMotion == true)
			local whActive = type(W.WuberHourWindow) == "function" and W.WuberHourWindow() == "active"
			if not self.on and whActive then
				self.whFlash:Show()
				if reduced then
					if self.whFlashAg then Try(self.whFlashAg, "Stop") end
					self.whFlash:SetAlpha(0.24)
				else
					if not (self.whFlashAg and Try(self.whFlashAg, "IsPlaying")) then Try(self.whFlashAg, "Play") end
				end
			else
				if self.whFlashAg then Try(self.whFlashAg, "Stop") end
				self.whFlash:Hide()
			end
		else
			if self.label then
				self.label:ClearAllPoints()
				self.label:SetPoint("CENTER", self, "CENTER", 0, 0)
			end
			if self.whOld then self.whOld:Hide() end
			if self.whStrike then self.whStrike:Hide() end
			if self.whNew then self.whNew:Hide() end
			if self.whFlashAg then Try(self.whFlashAg, "Stop") end
			if self.whFlash then self.whFlash:Hide() end
		end
	end
	T.Tip(bBtn, W.L["BALLER MODE"], function()
		if bBtn.wuberHour then
			return W.L["WUBER HOUR half-price BALLER MODE: add a flat +2g 50s tip to your trade and earn the Silver Badge, Gold Aviator Shades, and 3 GLOW UP bars. Press again to undo before trading."] -- Tooltip
		end
		return W.L["Add a flat +5g tip to your trade and earn the Silver Badge and Gold Aviator Shades. Press again to undo before trading."]
	end)
	bBtn:Hide()
	s.ballerBtn = bBtn
	-- (2.9.0) GLOW UP: the five-star sign at the BALLER row's right end (the tip keys fill their own row), a tooltip only
	s.glowSign = type(UI.GlowSignFrame) == "function" and UI.GlowSignFrame(pc) or nil
	-- Short (<2s) Wuber-branded gold/swagger animation on the pay card (texture-only, no text, no Scale, mouse-off)
	local bFx = CreateFrame("Frame", nil, pc)
	bFx:SetAllPoints(pc)
	bFx:SetFrameLevel((N(pc:GetFrameLevel()) or 0) + 8)
	bFx:EnableMouse(false)
	bFx.dur = 1.4
	bFx.gen = 0
	bFx.glow = T.Rounded(bFx, "gold", 20, "OVERLAY", 0)
	bFx.glow:SetAlpha(0.28)
	bFx:Hide()
	s.ballerFx = bFx
	function s.playBallerFx()
		if not bFx or not pc:IsShown() then return false end
		local reduced = T.ReduceMotion and T.ReduceMotion() == true
		bFx.dur = reduced and 0.4 or 1.4
		bFx.gen = (bFx.gen or 0) + 1
		local myGen = bFx.gen
		bFx.lastPlayed = (type(GetTime) == "function" and N(GetTime())) or 1
		bFx:Show()
		bFx:SetAlpha(0)
		local ag = bFx.wuberBallerAg
		if not ag then
			ag = bFx:CreateAnimationGroup()
			bFx.wuberBallerAg = ag
			local aIn = ag:CreateAnimation("Alpha")
			aIn:SetOrder(1)
			aIn:SetFromAlpha(0)
			aIn:SetToAlpha(1)
			local aOut = ag:CreateAnimation("Alpha")
			aOut:SetOrder(2)
			aOut:SetFromAlpha(1)
			aOut:SetToAlpha(0)
			bFx.wuberBallerIn, bFx.wuberBallerOut = aIn, aOut
			Try(ag, "SetScript", "OnFinished", function() if bFx.gen == myGen then bFx:Hide() end end)
		else
			Try(ag, "Stop")
		end
		bFx.wuberBallerIn:SetDuration(reduced and 0.15 or 0.22)
		bFx.wuberBallerOut:SetDuration(reduced and 0.25 or 0.45)
		bFx.wuberBallerOut:SetStartDelay(reduced and 0 or 0.73)
		Try(ag, "SetScript", "OnFinished", function() if bFx.gen == myGen then bFx:Hide() end end)
		Try(ag, "Play")
		if W.After then
			W.After(bFx.dur + 0.05, function() if bFx and bFx.gen == myGen then bFx:Hide() end end)
		end
		return true
	end
	safeScript(bBtn, "OnClick", function()
		if type(UI.ToggleBaller) ~= "function" then return end
		local ok, on = UI.ToggleBaller()
		if ok and on then
			s.playBallerFx()
			if W.FX and type(W.FX.OnBaller) == "function" then W.FX.OnBaller() end
		elseif ok and not on then
			if W.FX and type(W.FX.StopBaller) == "function" then W.FX.StopBaller() end
		end
	end)
	local function ensurePick()
		if pick.built then return end
		pick.built = true
		pick.bg = T.Rounded(pick, "hover", 14, "BACKGROUND", 0)
		local PW = (INNER - 20 - 12 - 4 * 6) / 5
		for i, pct in ipairs(UI.TIP_STOPS) do
			local b = tipKey(pick, PW, 34)
			local col, rowN = (i - 1) % 5, math.floor((i - 1) / 5)
			b:SetPoint("TOPLEFT", pick, "TOPLEFT", 6 + col * (PW + 6), -6 - rowN * 38)
			b.pct = pct
			if pct == 0 then
				T.Tip(b, W.L["No tip"], W.L["Leave no tip. Wuber remembers your choice."])
			else
				T.Tip(b, W.Lf("%d%% tip", pct), W.Lf("Add %d%% for your Warlock, rounded up to whole silver. Wuber remembers your choice.", pct))
			end -- (AU24-33)
			safeScript(b, "OnClick", function(self)
				s.picking = false
				UI.SetTipPct(self.pct)
			end)
			pick.keys[i] = b
		end
	end

	function s.tipTick(rv)
		local want = rv and (rv.state == "arrived" or rv.state == "paying") and (rv.price or 0) > 0
			and not (rv.raw and (rv.raw.paid or rv.raw.unpaid))
		-- (2.8.2) a guild ride on the house: no tip keys (no fare to tip on), BALLER MODE alone
		local guild = rv and (rv.state == "arrived" or rv.state == "paying") and UI.GuildRide and UI.GuildRide(rv)
			and not (rv.raw and (rv.raw.paid or rv.raw.unpaid)) or false
		local price = rv and N(rv.price) or 0
		local pct = UI.TipPct()
		local custom = pct ~= 0 and pct ~= 10 and pct ~= 20
		local showCustom = W.Advanced() or custom
		if not showCustom then s.picking = false end
		local cols = showCustom and 4 or 3
		local kw = (INNER - 28 - (cols - 1) * KEY_GAP) / cols
		for i, b in ipairs(s.tipKeys) do
			local show = want and (i < 4 or showCustom)
			if show then
				b:SetSize(kw, KEY_H)
				b.top:SetWidth(kw - 8)
				b.bottom:SetWidth(kw - 8)
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", pc, "TOPLEFT", 14 + (i - 1) * (kw + KEY_GAP), -s.payRows.tipY)
			end
			if b.pct then
				local t = UI.TipFor(price, b.pct)
				b:Paint(b.pct == 0 and W.L["No tip"] or (b.pct .. "%"), b.pct > 0 and ("(+" .. money(t) .. ")") or nil, pct == b.pct)
			else
				if custom then
					b:Paint(pct .. "%", "(+" .. money(UI.TipFor(price, pct)) .. ")", true)
				else
					b:Paint(W.L["Custom"], nil, s.picking)
				end
			end
			setShown(b, show)
		end
		local showPick = want and showCustom and s.picking
		if want then
			ensurePick()
			for _, b in ipairs(s.pick.keys) do
				b:Paint(b.pct == 0 and W.L["None"] or (b.pct .. "%"), nil, b.pct == pct)
			end
			s.pick:ClearAllPoints()
			s.pick:SetPoint("TOPLEFT", pc, "TOPLEFT", 10, -(s.payRows.tipY - s.payRows.pickUp))
			s.pick:SetPoint("TOPRIGHT", pc, "TOPRIGHT", -10, -(s.payRows.tipY - s.payRows.pickUp))
		end
		if want or guild then
			local ballerOn = type(UI.BallerOn) == "function" and UI.BallerOn(rv) == true
			local raw = rv and type(rv.raw) == "table" and rv.raw or nil
			local isWH = (raw and raw.wuberHour == true) or (rv and rv.wuberHour == true)
			bBtn:Paint(ballerOn, isWH)
			-- (2.9.0) the sign takes the row's right end: the button gives up exactly its width (no word is shortened)
			local gs, gUp = nil, false
			if s.glowSign and not showPick and type(UI.GlowSignState) == "function" then gs, gUp = UI.GlowSignState(rv) end
			local signOn = gs ~= nil and s.glowSign:Paint(gs, gUp) == true
			if s.glowSign and not signOn then s.glowSign:Paint(nil) end
			local signW = signOn and ((N(s.glowSign:GetWidth()) or 0) + UI.GLOW_SIGN.rowGap) or 0
			bBtn:ClearAllPoints()
			bBtn:SetPoint("TOPLEFT", s.endRide, "BOTTOMLEFT", 0, -s.payRows.ballerGap)
			bBtn:SetPoint("TOPRIGHT", s.endRide, "BOTTOMRIGHT", -signW, -s.payRows.ballerGap)
			bBtn:SetFrameLevel((N(pc:GetFrameLevel()) or 0) + 5)
			if signOn then
				s.glowSign:ClearAllPoints()
				s.glowSign:SetPoint("LEFT", bBtn, "RIGHT", UI.GLOW_SIGN.rowGap, 0)
				s.glowSign:SetFrameLevel((N(pc:GetFrameLevel()) or 0) + 5)
			end
		end
		local showBtn = (want and not showPick) or guild
		if s.glowSign and not showBtn then s.glowSign:Paint(nil) end
		if not showBtn then
			if bBtn.whFlashAg then Try(bBtn.whFlashAg, "Stop") end
			if bBtn.whFlash then bBtn.whFlash:Hide() end
		end
		setShown(bBtn, showBtn)
		setShown(s.pick, showPick)
		return want
	end

	-- one line over the button: kept for the tooltip of the map check (the card says it now)
	s.action = T.MainButton(f, "") -- (Design 2) the one main button's place
	-- (its level over the page's own: the page is raised after it is built, so the live look goes back to that lift)
	s.actionLift = (N(s.action:GetFrameLevel()) or 0) - (N(f:GetFrameLevel()) or 0)
	safeScript(s.action, "OnClick", function(self)
		if self.inactive or not self.what then return end
		UI.DoAction(self.what)
	end)
	-- a spinner while Wuber waits (the trade, the invite, the portal)
	s.spin = T.Icon(s.action, "arc", 22, "glow", "OVERLAY")
	s.spin:Hide()
	s.cancel = T.Pill(f, W.L["Cancel ride"], "ghost", INNER, 40)
	s.cancel:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, T.MAIN.foot + T.MAIN.h + 8) -- a link above the main button
	s.cancel.label:SetTextColor(T.RGB("muted"))
	-- (AU24-17, as AUD-190) once part or all of the fare is paid, "Nothing to pay" would be wrong
	T.Tip(s.cancel, W.L["Cancel ride"], function()
		local rv = rideView()
		local raw = rv and type(rv.raw) == "table" and rv.raw or {}
		if (N(raw.paid) or 0) > 0 or (N(raw.paidSoFar) or 0) > 0 then
			return W.L["Stop this ride before the summon. You have already paid some or all of the fare."]
		end
		return W.L["Stop this ride before the summon. Nothing to pay."]
	end, "ANCHOR_TOP")
	-- after arriving (no trade came, or paid another way): end the ride here
	s.endRide = T.Pill(f, W.L["End ride"], "ghost", INNER, 40)
	s.endRide:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, T.MAIN.foot + T.MAIN.h + 8)
	s.endRide.label:SetTextColor(T.RGB("muted"))
	safeScript(s.endRide, "OnClick", function()
		if type(W.EndRide) == "function" then call(W.EndRide, "rider") end
	end)
	T.Tip(s.endRide, W.L["End ride"], W.L["Finish this ride without paying through Wuber, e.g. if you already paid or the driver waived it."], "ANCHOR_TOP")
	s.endRide:Hide()
	T.Tip(s.action, function(self) return self.label:GetText() end, function(self)
		if self.what == "summon" then return W.L["Accepts the summon: you're on your way."] end
		if self.what == "invite" then return W.L["Joins the driver's group so they can summon you."] end
		if self.what == "pay" then return W.L["Puts the cursor in the trade's money box and tells you exactly what to type. The game only lets you put gold in a trade yourself."] end
		if self.what == "leave" then return W.L["Leave your group so the driver can invite you."] end
		return W.L["Wuber follows each step for you."]
	end, "ANCHOR_TOP")

	-- (design 4, A2) where a live-look item sits: it sat n under the header zone before the portal grew; now it is
	-- s.drop lower (the portal's size less its old room), and still rises by NO_SUB_LIFT when there is no second line
	-- (plain: the title and its line, which do not rise). The pay look keeps the old places (drop 0).
	s.drop = PORTAL.first - PORTAL.base
	local function liveY(n, plain)
		local live = s.mode == "live"
		local lift = (not plain and live and not s.sub:IsShown()) and NO_SUB_LIFT or 0
		-- (2.5.2) a second line that wraps (the crew wait line, s.subExtra): what is under it moves down by as much
		local push = (not plain and live and s.sub:IsShown()) and (s.subExtra or 0) or 0
		-- (text fit) a title the client's font draws taller (s.titleDrop): its second line and all under it move down by as much
		if live and n >= 110 then push = push + (s.titleDrop or 0) end
		return -(HEAD_H + n + (live and s.drop or 0) + push) + lift
	end

	-- the two looks: "live" (on the way) or "pay" (arrived)
	function s.layout(mode)
		if s.mode == mode then return end
		s.mode = mode
		local live = mode == "live"
		setShown(hero, live)
		s.map:SetAlpha(live and 0.3 or 0.85)
		s.title:ClearAllPoints()
		s.sub:ClearAllPoints()
		if live then
			T.SetFont(s.title, "display", "bold")
			s.title:SetJustifyH("CENTER")
			s.title:SetWidth(INNER)
			s.title:SetPoint("TOP", f, "TOP", 0, liveY(78, true))
			s.sub:SetJustifyH("CENTER")
			s.sub:SetPoint("TOP", f, "TOP", 0, liveY(110, true))
			prog:ClearAllPoints()
			prog:SetPoint("TOPLEFT", f, "TOPLEFT", 0, liveY(144, true))
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(192, true))
		else
			T.SetFont(s.title, "title", "bold")
			s.title:SetJustifyH("LEFT")
			s.title:SetWidth(WIN_W - BACK.x - BACK.size - BACK.title - headRight())
			s.title:SetPoint("LEFT", s.back, "RIGHT", BACK.title, 0)
			s.sub:SetJustifyH("LEFT")
			s.sub:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -54)
			prog:ClearAllPoints()
			prog:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -102)
		end
		setShown(prog.fade, not live)
		setShown(prog.band, not live)
		if live and not hero.runesSet then
			hero.runes:SetTexture(T.MEDIA .. (hero.gold and "fx\\runes_gold" or "fx\\runes"))
			hero.runesSet = true
		end
		setShown(s.route, live)
		setShown(s.bar, live)
		-- (2.6.0 look) the status bar: at the window's foot on the way; in the pay card, under the tip row, when you pay
		-- (placed by s.update), over the card and under its dimming; End ride just under the card
		s.action:ClearAllPoints()
		s.endRide:ClearAllPoints()
		if live then
			s.action:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", T.MAIN.side, T.MAIN.foot)
			s.action:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -T.MAIN.side, T.MAIN.foot)
			s.action:SetFrameLevel((N(f:GetFrameLevel()) or 0) + s.actionLift)
			s.endRide:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, T.MAIN.foot + T.MAIN.h + 8)
		else
			s.action:SetPoint("TOPLEFT", s.pay, "TOPLEFT", s.payRows.side, -s.payRows.tipY)
			s.action:SetPoint("TOPRIGHT", s.pay, "TOPRIGHT", -s.payRows.side, -s.payRows.tipY)
			s.action:SetFrameLevel((N(s.pay:GetFrameLevel()) or 0) + 4)
			s.endRide:SetPoint("TOPLEFT", s.pay, "BOTTOMLEFT", 0, -8)
		end
		s.action:SetHeight(T.MAIN.h)
		s.tier:ClearAllPoints()
		-- (design 2, C) live: in the bar's upper row, left of the window's buttons; else under them, beside the second line
		if live then
			s.tier:SetPoint("RIGHT", f, "TOPRIGHT", -headRight(), -(BACK.y + BACK.size / 2)) -- (design 4, C) on the chevron's line
		else
			s.tier:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -((UI.HEAD_ROW or 44) + 4))
		end
	end

	function s.enter()
		s.reached = nil
		s.picking = false
		if s.mode ~= "pay" then A.Pop(card, 0.34) end
	end

	function s.leaveScreen()
		for _, n in ipairs(s.nodes) do n.pulse:Stop() end
		if s.spin.wuberSpin then s.spin.wuberSpin:Stop() end
		-- (AUD-114: hidden, so the next update shows it again and restarts the spin)
		s.spin:Hide()
		s.mode = nil
	end

	function s.update()
		local rv = rideView()
		if not rv then return end
		local paying = rv.state == "arrived" or rv.state == "paying"
		s.layout(paying and "pay" or "live")
		local title, sub, headText, tipText = foundTexts(rv)
		-- (2.5.2) the summon waits while the driver logs in a clicker (G phase w): say why, with no time promised
		if Mod.crewWait(rv) then sub = W.Lf("%s is relogging a clicker, so there is a short wait. Your summon starts when they're ready.", rv.short) end
		if rv.raw and W.Plain(rv.raw.waitingOut) == true and rv.rank < RIDE_RANK.summoning then
			sub = W.L["Your driver will wait until you're out."]
		end
		if rv.state == "invited" and not invitePending(rv) and (not rv.raw or W.Plain(rv.raw.autoAccepted) ~= false) then
			headText, tipText = W.L["Joining the group"], W.Lf("Wuber accepted %s's invite for you.", rv.short)
		end
		-- the pay look has no driver card: the line under the title says who summoned you
		if paying and rv.summoner then sub = sub .. " " .. W.Lf("Summoned by %s.", rv.summoner) end
		local trade = paying and tradeOpen()
		local open = trade and UI.PayTotal(rv) > 0 -- (2.8.2: a guild ride has no fare, but BALLER MODE's +5g is still typed)
		s.title:SetText(title)
		s.sub:SetText(sub)
		setShown(s.sub, sub ~= "")
		-- (fix round, ING-09/5) in the pay look the line under the title stops short of the map strip's rider dot (at the
		-- middle) and wraps, rather than hiding the dot
		-- (text fit) and short of the share pill at the right (sized for its longest words: "Share after combat" in Spanish
		-- reaches past the middle)
		local shareX = WIN_W - PAD - (N(s.share:GetWidth()) or 92) - 8 - PAD
		local payMid = (INNER + 2 * PAD) / 2 - 32 - PAD
		local subY = 54
		if s.mode == "pay" and shareX < 126 then
			-- (text fit) wide Share pill (deDE/ptBR): sit below the pill (-48..-78) so long words never clip beside it
			subY = 82
			s.sub:ClearAllPoints()
			s.sub:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -subY)
			s.sub:SetWidth(math.min(INNER, payMid))
		else
			if s.mode == "pay" then
				s.sub:ClearAllPoints()
				s.sub:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -54)
			end
			s.sub:SetWidth(s.mode == "pay" and math.min(INNER, payMid, shareX) or INNER)
		end
		-- (2.5.2) the crew wait line wraps: what is under it moves down by what passes one line (21: the room above the step
		-- nodes' rings) and the portal takes the rest of the room (stackBottom); every other line keeps its place
		local wraps = s.mode == "live" and s.sub:IsShown() and Mod.crewWait(rv)
		s.subExtra = wraps and math.max(0, math.ceil((N(s.sub:GetStringHeight()) or 0) - 21)) or 0
		-- (text fit) the client's own font (Chinese, Korean, Russian) draws the big title taller than the typed 32 between the
		-- two lines allows: the second line starts under the title's real bottom and what is under it moves down as much
		-- (Inter keeps the typed places)
		s.titleDrop = 0
		if s.mode == "live" and T.poppins == false and s.sub:IsShown() then
			s.titleDrop = math.max(0, math.ceil(78 + (N(s.title:GetStringHeight()) or 0) + 2 - 110))
			-- (and its own line, taller than the 21 above the step nodes' rings, pushes them down as a wrapped line does)
			s.subExtra = math.max(s.subExtra, math.ceil((N(s.sub:GetStringHeight()) or 0) - 21))
		end
		if paying then
			-- (#30) the narrow line can wrap to three: the step bar moves down with it, the words stay whole
			local subH = s.sub:IsShown() and (N(s.sub:GetStringHeight()) or 0) or 0
			local progY = math.max(102, subY + subH + 6)
			prog:ClearAllPoints()
			prog:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -progY)
			-- (text fit) the pay card starts under the step bar's real bottom (a line that wrapped to three, Russian), never over it
			s.pay:ClearAllPoints()
			s.pay:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -math.max(160, progY + (N(prog:GetHeight()) or 50) + 4))
		end
		if not paying then
			-- (text fit) the client's own font (Chinese, Korean, Russian) draws the big title taller than the typed 32 between the
			-- two lines allows: the second line starts under the title's real bottom (Inter keeps the typed places)
			if (s.titleDrop or 0) > 0 then
				s.sub:ClearAllPoints()
				s.sub:SetPoint("TOP", f, "TOP", 0, liveY(110, true))
			end
			prog:ClearAllPoints()
			prog:SetPoint("TOPLEFT", f, "TOPLEFT", 0, liveY(144))
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(192))
		end
		s.tip.head:SetText(headText)
		s.tip.body:SetText(tipText)
		card.name:SetText(rv.who)
		local crew = type(rv.raw) == "table" and rv.raw.crewRide -- (2.7.0) said on the second line: no fare to show
		card.service:SetText(crew and W.L["Crew ride"] or rv.summoner and W.Lf("Summoned by %s", rv.summoner) or (rv.service or W.L["Wuber driver"]))
		s.tier:Update()
		founderLook(hero, rv)
		if not paying then fitHeader(s, rv) end
		if s.map:IsVisible() then updateMap(s.map, UI.Drivers()) end
		local creator = rv.driverKey and type(W.IsCreator) == "function" and call(W.IsCreator, rv.driverKey) == true
		local vig = not creator and rv.driverKey and type(W.IsVig) == "function" and call(W.IsVig, rv.driverKey) == true
		if creator then
			if not card.crown then card.crown = T.Crown(card, 22, rv.driverKey) end
			card.crown:ClearAllPoints()
			card.crown:SetPoint("CENTER", card.avatar, "TOP", 0, 1)
			card.crown:Show()
			if card.vigCrown then card.vigCrown:Hide() end
		elseif vig then
			if not card.vigCrown then card.vigCrown = T.Crown(card, 22, rv.driverKey, "gold") end
			card.vigCrown:ClearAllPoints()
			card.vigCrown:SetPoint("CENTER", card.avatar, "TOP", 0, 1)
			card.vigCrown:Show()
			if card.crown then card.crown:Hide() end
		else
			if card.crown then card.crown:Hide() end
			if card.vigCrown then card.vigCrown:Hide() end
		end
		local CM = W.Mod("UI.Rider.Cards")
		if CM and type(CM.paintVigSurface) == "function" then
			card.vigOpts = card.vigOpts or {
				base = "card", fillSub = -2,
				title = card.name,
				subs = { card.service, card.dest },
				price = card.price,
			}
			CM.paintVigSurface(card, vig == true, card.vigOpts)
		end
		card.avatar:SetVertexColor(T.RGB((creator or vig) and "goldDeep" or "accent"))
		-- (2.8.2) a guild ride: no fare in the row's small fare slot (the words do not fit it; the toast and the pay card say it)
		card.price:SetText((crew or (UI.GuildRide and UI.GuildRide(rv))) and ""
			or (type(rv.raw) == "table" and rv.raw.gifted) and W.L["Gift"] or money(rv.price)) -- (the fare of the card's driver row: it sizes itself)
		-- (text fit) the place takes the room the driver's line leaves beside it (its typed 90 at the least), as the game draws both
		local serviceW = math.min(160, math.ceil(N(card.service:GetStringWidth()) or 160))
		card.dest:SetWidth(math.max(90, INNER - 16 - 70 - 8 - serviceW))
		card.dest:SetText(W.Lf("to %s", W.PlaceLabel(rv.dest)))
		-- (2.9.0, any size) the place stands under the fare's real line: 39 down as built, lower where the fare's line is taller
		-- than the 26 that leaves it (the Korean and Chinese fonts: the place stood across the fare's foot at the larger window sizes)
		-- (the Latin fonts' line, 26.4, keeps the 39, to the unit)
		local destY = 39 + math.max(0, math.ceil((N(Try(card.price, "GetStringHeight")) or 0) - 26.5))
		if card.destY ~= destY then
			card.destY = destY
			card.dest:ClearAllPoints()
			card.dest:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -destY)
		end
		setShown(card, not paying)
		-- progress
		local reached = REACHED[rv.state] or 1
		s.fillTarget = (reached - 1) * STEP_GAP
		for i, n in ipairs(s.nodes) do
			local done = i <= reached
			n.dot:SetVertexColor(T.RGB(done and (i == reached and "white" or "glow") or "line"))
			n.label:SetTextColor(T.RGB(done and "white" or "muted"))
			if i == reached and rv.state ~= "done" then
				if not n.pulse.running then n.pulse:Start() end
			elseif n.pulse.running then
				n.pulse:Stop()
			end
		end
		if s.reached and reached > s.reached then
			A.Pop(s.nodes[reached], 0.3)
			if not paying then A.SlideUp(tip, 12, 0.25) end
		end
		s.reached = reached
		arcaneUpdate(s, rv) -- (arcane fx) after the step bar's target is known
		-- the pay card
		local payTo = rv.payto or rv.short
		if paying then
			local total = UI.PayTotal(rv)
			local rcLine = UI.RaincheckLine and UI.RaincheckLine(rv)
			local rcCover, rcTaken = nil, nil
			if UI.RaincheckCover then rcCover, rcTaken = UI.RaincheckCover(rv) end
			local due = rv.price or 0
			local ballerOn = type(UI.BallerOn) == "function" and UI.BallerOn(rv) == true
			local tipC = (due > 0 and UI.TipFor(due) or 0) + (ballerOn and W.BallerTipFor(rv) or 0)
			local paidC = (type(rv.raw) == "table" and tonumber(rv.raw.paidSoFar)) or 0 -- part already paid: say what is left
			pc.big:SetText(total > 0 and money(total) or W.L["Nothing to pay"])
			-- (2.8.2) a guild ride on the house: no fare, BALLER MODE's tip only when it is on
			local guildRide = UI.GuildRide and UI.GuildRide(rv)
			-- (with nothing to trade the words stand alone: no one to pay; a tip names who takes it)
			pc.sub:SetText(guildRide and (tipC <= 0 and W.L["On the house (guild)"] or (W.L["On the house (guild)"] .. " + " .. W.Lf("%s tip", money(tipC))
				.. " · " .. ((rv.payto and rv.payto ~= rv.short) and W.Lf("Pay %s", rv.payto) or rv.who)))
				or (rcLine and rcCover) and (rcLine .. " · " .. ((rv.payto and rv.payto ~= rv.short) and W.Lf("Pay %s", rv.payto) or rv.who))
				or (((paidC > 0 and paidC < due) and W.Lf("%s left of %s", money(due - paidC), money(due)) or W.Lf("%s fare", money(rv.price or 0)))
				.. (tipC > 0 and (" + " .. W.Lf("%s tip", money(tipC))) or "")
				.. " · " .. ((rv.payto and rv.payto ~= rv.short) and W.Lf("Pay %s", rv.payto) or rv.who)))
			local subTop = pc.sub.wuberWrapped and 96 or 102
			pc.sub:SetPoint("TOP", pc, "TOP", 0, -subTop)
			local fl = (not (rv.raw and (rv.raw.paid or rv.raw.unpaid))) and UI.FlightLine(rv, nil, nil, true) or nil -- (round 9, S18: coin icons)
			if fl then
				pc.flight:SetText(fl)
			end
			setShown(pc.flight, fl ~= nil)
			-- (2.6.0 look) the rows from the line under the amount down; the status bar right under the keys, the card ends under it
			local R = s.payRows
			local y = subTop + (N(pc.sub:GetStringHeight()) or 16)
			if fl then
				pc.flight:ClearAllPoints()
				pc.flight:SetPoint("TOP", pc, "TOP", 0, -(y + R.flightGap))
				y = y + R.flightGap + (N(pc.flight:GetStringHeight()) or 14)
			end
			local bandY = math.max(R.band, math.floor(y + 9 + 0.5))
			pc.band:SetPoint("TOPLEFT", pc, "TOPLEFT", 1, -bandY)
			pc.band:SetPoint("TOPRIGHT", pc, "TOPRIGHT", -1, -bandY)
			R.tipY = bandY + R.keys
			local want = s.tipTick(rv)
			local rows = want and (R.tipY + (s.picking and (R.pick - R.pickUp) or KEY_H)) or bandY
			local a = s.action
			a:ClearAllPoints()
			a:SetPoint("TOPLEFT", pc, "TOPLEFT", R.side, -(rows + R.status))
			a:SetPoint("TOPRIGHT", pc, "TOPRIGHT", -R.side, -(rows + R.status))
			pc:SetHeight(rows + R.status + T.MAIN.h + R.foot)
			if not pc:IsShown() then A.SlideUp(pc, 18, 0.3) end
		else
			s.picking = false
			s.tipTick(nil)
			pc:Hide()
		end
		-- the context button
		local a = s.action
		a.what = nil
		local spin = false
		-- (HUNT-27: r.grouped is never set anywhere, so ask the roster itself)
		local grouped = rv.rank < RIDE_RANK.ingroup and inGroup() and not inGroupWith(rv.driverKey)
		-- (HUNT-82: a free ride has no price to type, but a stranger's trade is still warned about)
		local stranger = trade and UI.TradePartnerOK(rv) == false
		if grouped then
			a:SetLabel(W.L["Leave your group first"])
			a:SetStyle("dark")
			a:SetActive(true)
			a.what = "leave"
		elseif rv.portalUp then
			a:SetLabel(W.L["Accept summon"])
			a:SetStyle("primary")
			a:SetActive(true)
			a.what = "summon"
		elseif rv.state == "invited" and invitePending(rv) then
			a:SetLabel(W.L["Accept invite"])
			a:SetStyle("primary")
			a:SetActive(true)
			a.what = "invite"
		elseif open and not stranger then
			a:SetLabel(W.Lf("Type %s, click Trade", money(UI.PayTotal(rv))))
			a:SetStyle("primary")
			a:SetActive(false)
		elseif paying and UI.GuildRide and UI.GuildRide(rv) and UI.PayTotal(rv) <= 0 then
			-- (2.8.2) a guild ride on the house: nothing to wait for (BALLER MODE on: the trade wait below)
			a:SetLabel(W.L["Nothing to pay"])
			a:SetStyle("dark")
			a:SetActive(false)
		elseif rv.state == "invited" and (not rv.raw or W.Plain(rv.raw.autoAccepted) ~= false) then
			a:SetLabel(W.Lf("Joining %s's group...", rv.short))
			a:SetStyle("dark")
			a:SetActive(false)
			spin = true
		else
			local waiting = {
				accepted = W.L["Waiting for the invite"], ingroup = W.L["Waiting for the portal"],
				summoning = W.L["Summon on its way"], arrived = W.Lf("Waiting for %s to trade", payTo),
				paying = W.Lf("Waiting for %s to trade", payTo), -- (round 13, I18: was cut at "open tra...")
			}
			a:SetLabel(waiting[rv.state] or W.L["On the way"])
			a:SetStyle("dark")
			a:SetActive(false)
			spin = true
		end
		-- the label moves right a little to make room for the spinner, so the two sit centred
		a.label:SetPoint("LEFT", a, "LEFT", spin and 50 or 26, 0)
		a.label:SetPoint("RIGHT", a, "RIGHT", spin and -26 or -26, 0)
		if spin then
			-- the label in white on the dark pill, the spinner just left of its words
			a.label:SetTextColor(T.RGB("white"))
			local w = math.min((N(a:GetWidth()) or (INNER + 4)) - 84, T.TextWidth(a.label))
			s.spin:ClearAllPoints()
			s.spin:SetPoint("CENTER", a, "CENTER", 12 - w / 2 - 17, 0)
			if not s.spin:IsShown() then
				s.spin:Show()
				if T.FxLevel() ~= "off" then A.Spin(s.spin, 1.2, true) end
			end
		elseif s.spin:IsShown() then
			s.spin:Hide()
			if s.spin.wuberSpin then s.spin.wuberSpin:Stop() end
		end
		setShown(s.cancel, cancellable(rv))
		UI.Slot("cancel", s.cancel, cancellable(rv) and {} or nil) -- (3.0.0) its click too
		setShown(s.endRide, paying)
		-- the arrival share (once per ride, never a price); UI.Share shows the pill when grouped
		-- (AUD-116: no Share pill over a stranger's-trade warning)
		s.shareLine = (W.Advanced() and paying and not stranger and not (ui.flexShared and ui.flexShared[rv.id])) and UI.FlexText(rv) or nil
		s.queueTick()
		passTick(s, rv)
		s.noteTick(rv, stranger)
	end

	-- the amber card, and what sits under the driver: the queue, else what to do now
	function s.noteTick(rv, stranger)
		local head, bodyText
		local mapOK, where
		if rv.portalUp and type(W.SummonerMapOK) == "function" then mapOK, where = call(W.SummonerMapOK, rv.raw) end
		if mapOK == false then
			-- the map check (review #26): a warning card, never a block
			where = S(where)
			head = where and W.Lf("Summoner is in %s", where) or W.L["Check before accepting"]
			bodyText = where and W.Lf("Not %s - check before accepting", rv.dest)
				or W.Lf("Nobody in this group seems to be in %s.", rv.dest)
			s.alertTitle = W.L["Check before you accept"]
			s.alertTip = (where and W.Lf("Careful: your summoner is in %s, not %s.", where, rv.dest)
				or W.Lf("Careful: nobody in this group seems to be in %s.", rv.dest))
				.. " " .. W.L["The summon may take you somewhere else. Read where the game's summon window says before you accept."]
		elseif not stranger and rv.rank < RIDE_RANK.arrived then
			-- PvP near the summon spot (5.6): the higher of the live tracker's level and the driver's
			-- beacon (HUNT-33: the tracker only hears danger with the next phase message)
			local g = rv.raw and rv.raw.ritual
			local level, secs = UI.DangerOf(UI.Driver(rv.driverKey))
			if type(g) == "table" and (N(g.danger) or 0) > level then level, secs = N(g.danger), nil end
			local dh, db = UI.DangerLine(level, secs, rv.short)
			if dh then
				head, bodyText = dh, db
				s.alertTitle = W.L["Danger at the landing spot"]
				s.alertTip = db .. " " .. W.L["Accepting is still up to you."]
			end
		end
		if not head and stranger then
			local npc = S(call(W.UnitName, "npc"))
			local who = npc and W.ShowName(npc, "rider") or W.Short(W.L["Someone"])
			head = W.Lf("%s isn't your driver", who)
			bodyText = W.Lf("Don't pay this trade: pay %s.", rv.payto or rv.short)
			s.alertTitle = W.L["Not your driver"]
			s.alertTip = W.Lf("%s isn't your driver or their crew. Cancel this trade and wait for %s.", who, rv.payto or rv.short)
		end
		-- the pay card is dimmed while a stranger's trade is warned about (never offered as a way to pay)
		setShown(s.pay.dim, stranger and head ~= nil and s.mode == "pay")
		local al = s.alert
		if head then
			al:SetAlert(head, bodyText)
			s.alertHead = true
			s.placeStack()
			if not al:IsShown() then A.FadeIn(al, 0.15) end
		else
			s.alertHead = false
			if al:IsShown() then al:Hide() end
			s.placeStack()
		end
		-- the title steps aside for the card while you pay
		local cover = head ~= nil and s.mode == "pay"
		s.title:SetAlpha(cover and 0 or 1)
		s.sub:SetAlpha(cover and 0 or 1)
		-- (round 9, S14) the map strip's glowing rider dot sits right under the card: hidden with it
		-- (design 3) and in the pay look when the line under the title reaches over it (it stands left, the dot at the middle)
		-- (design 4, P1) the rider dot is hidden when the dark header bar would cover any of it (it sat half under the bar's
		-- lower edge at the top middle: a grey half disc); the route and the pins say the rest
		local under = false
		if s.map.me and s.map.me:IsShown() then
			local top, edge = N(s.map.me:GetTop()), N(s.bar:GetBottom())
			under = top ~= nil and edge ~= nil and top > edge
		end
		if s.map.me then s.map.me:SetAlpha((cover or under or s.mode == "live") and 0 or 1) end
		-- (round 9, C7) the tier chip also steps aside for the arrival Share pill (same corner)
		s.tier:SetAlpha((cover or (s.shareLine ~= nil and inGroup())) and 0 or 1)
		-- on the way: the queue, else what to do now (never with the safety card or the portal)
		local live = s.mode == "live"
		-- the live tracker takes the slot from the queue line and the hint
		local kShown = live and not head and kitchenTick(s, rv)
		if not kShown and s.kitchen:IsShown() then s.kitchen:Hide() end
		if kShown then
			s.kitchen:ClearAllPoints()
			s.kitchen:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(270))
			if s.queue:IsShown() then s.queue:Hide() end
		end
		local qShown = live and s.queue:IsShown()
		local showTip = live and not head and not kShown and not rv.portalUp and not qShown and (S(s.tip.head.wuberText) or "") ~= ""
		tip:ClearAllPoints()
		tip:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(270))
		setShown(tip, showTip)
		s.fitHero()
	end

	-- the amber card sits at the queue line's spot, so with the queue line up it moves one line lower
	-- (and the passphrase line below it); neither is dropped or shortened
	-- (design 2) on the pay look the card is at the top, where the window's x is: it ends 8 before the x and is as
	-- high as its words need at that width (the head may take a second line; nothing is cut)
	local function alertSize(pay)
		local al = s.alert
		local w = pay and (WIN_W - BACK.left - headRight() - 4) or INNER
		al:SetWidth(w)
		al.head:SetWidth(w - 76)
		al.body:SetWidth(w - 76)
		local h = 72
		if pay then
			local hl = T.ParaLines(S(al.head.wuberText) or "", "body", "bold", w - 76)
			local bl = T.ParaLines(S(al.body.wuberText) or "", "caption", "regular", w - 76)
			h = h + (hl - 1) * 18 + math.max(0, bl - 2) * 15
		end
		Try(al.head, "SetWordWrap", pay and true or false)
		Try(al.body, "SetMaxLines", pay and 0 or 2)
		al:SetHeight(h)
	end

	function s.placeStack()
		local al = s.alert
		if not s.alertHead then
			s.pass:ClearAllPoints()
			s.pass:SetPoint("TOP", f, "TOP", 0, liveY(350))
			return
		end
		al:ClearAllPoints()
		alertSize(s.mode == "pay")
		if s.mode == "pay" then
			al:SetPoint("TOPLEFT", f, "TOPLEFT", BACK.left, -12)
			s.pass:ClearAllPoints()
			s.pass:SetPoint("TOP", f, "TOP", 0, -(HEAD_H + 350))
			return
		end
		local both = q:IsShown()
		al:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(both and 312 or 270))
		s.pass:ClearAllPoints()
		s.pass:SetPoint("TOP", f, "TOP", 0, liveY(both and 394 or 350))
	end

	-- (design 4, A2) the portal's size from the room. Everything live sat at its old place; the picture takes the room above
	-- (its top PORTAL.top under the dark bar, the headline PORTAL.gap under it) and all of it moves down by size - PORTAL.base. The room
	-- is what lies between the lowest live card (the card, queue, tip or tracker, the amber card, the passphrase) and the link
	-- above the main button: the size is as large as that allows, at most PORTAL.max. When the page is too full for PORTAL.min
	-- (the amber card with a queue line and more) it is the largest that fits, so nothing overlaps: no text shrinks and none is cut.
	local function stackBottom()
		local lift = s.sub:IsShown() and 0 or NO_SUB_LIFT
		local low = 192 + (N(card:GetHeight()) or 66)
		local function seen(top, fr, h) if fr:IsShown() then low = math.max(low, top + (N(fr:GetHeight()) or h)) end end
		seen(270, q, 36)
		seen(270, tip, 70)
		seen(270, s.kitchen, 36)
		local both = q:IsShown()
		if s.alertHead then seen(both and 312 or 270, s.alert, 72) end
		seen(s.alertHead and (both and 394 or 350) or 350, s.pass, 16)
		return low - lift + (s.sub:IsShown() and (s.subExtra or 0) or 0) + (s.titleDrop or 0)
	end

	-- with the portal up the map strip is hidden altogether: its picture, shade, pins, route and you dot go clear
	-- (alpha 0, so a Show from the map never brings one back)
	local stripFaded = {}
	local function stripHide(on)
		local m = s.map
		local a = on and 0 or 1
		local function fade(fr)
			if fr and type(fr.SetAlpha) == "function" then
				if on then
					stripFaded[fr] = true
				elseif not stripFaded[fr] then
					return
				end
				fr:SetAlpha(a)
			end
		end
		fade(m.hero)
		for _, ch in ipairs({ m:GetChildren() }) do
			if ch == m.dots then
				for _, d in ipairs({ m.dots:GetChildren() }) do fade(d) end
			else
				fade(ch)
			end
		end
		if not on then stripFaded = {} end
	end

	function s.fitHero()
		if s.mode ~= "live" then
			if s.portalUp then
				s.portalUp, s.map.noPulse = false, false
				stripHide(false)
				if s.map.me and s.mode == "pay" and s.alertHead then s.map.me:SetAlpha(0) end
				s.map:SetAlpha(0.85)
				if s.map.me and s.map.me:IsShown() then s.map.me.pulse:Start() end
			end
			return
		end
		local h = N(f:GetHeight()) or 0
		local room = h - (T.MAIN.foot + T.MAIN.h + 8 + (N(s.cancel:GetHeight()) or 40)) - HEAD_H -- N of the link's top
		local fit = h > 0 and math.floor(room - PORTAL.foot - stackBottom() + PORTAL.base) or PORTAL.first
		local size = math.min(PORTAL.max, math.max(PORTAL.base, fit))
		if size ~= s.portalPx then
			s.portalPx = size
			hero:SetSize(220, size)
			hero.art:SetSize(size, size)
		end
		local me = s.map.me
		-- while the portal shows it is the only focus: the whole map strip (including the you dot and its pulse) is hidden
		local up = hero:IsShown() and hero.art:IsShown()
		if up ~= (s.portalUp or false) then
			s.portalUp = up
			s.map.noPulse = up
			if me and up then me.pulse:Stop() end
			s.map:SetAlpha(0.85)
			if not up then stripHide(false) end
		end
		if up then stripHide(true) end -- every pass: a pin, the route, or the dot that came back since stays clear
		local drop = size - PORTAL.base
		if drop == s.drop then return end
		s.drop = drop
		s.title:ClearAllPoints()
		s.title:SetPoint("TOP", f, "TOP", 0, liveY(78, true))
		s.sub:ClearAllPoints()
		s.sub:SetPoint("TOP", f, "TOP", 0, liveY(110, true))
		prog:ClearAllPoints()
		prog:SetPoint("TOPLEFT", f, "TOPLEFT", 0, liveY(144))
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(192))
		q:ClearAllPoints()
		q:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(270))
		tip:ClearAllPoints()
		tip:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(270))
		s.kitchen:ClearAllPoints()
		s.kitchen:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(270))
		s.placeStack()
	end

	-- "You're 2nd in line · about 1 min", counting down between the driver's updates
	function s.queueTick()
		local rv = rideView()
		local pos = rv and rv.position
		if not W.Advanced() and s.kitchen:IsShown() then s.kitchen:Hide() end
		if not pos or pos < 1 or rv.rank >= RIDE_RANK.summoning or rv.rank < RIDE_RANK.accepted or s.kitchen:IsShown() then
			if q:IsShown() then q:Hide() end
			s.placeStack()
			s.fitHero()
			return
		end
		local r = rv.raw
		local eta = N(r.eta)
		local left
		if N(r.etaAt) then
			left = N(r.etaAt) - now()
		elseif eta then
			local sig = pos .. ":" .. eta .. ":" .. tostring(rv.id)
			if s.qSig ~= sig then s.qSig, s.qAt = sig, now() end
			left = eta - (now() - s.qAt)
		end
		local where = pos == 1 and W.L["You're next"] or W.Lf("You're %s in line", ordinal(pos))
		if left and Mod.crewWait(rv) then left = nil end -- (2.5.2) no countdown while the summon waits for a clicker
		-- (status truth) a countdown that ran out over a minute ago promises nothing more: the place alone, no 0:00
		if left and left < -60 then left = nil end
		if left then
			left = math.max(0, math.floor(left + 0.5))
			local when = left <= 0 and W.L["any moment now"] or (left < 60 and W.L["under a minute"] or W.Lf("about %d min", math.ceil(left / 60)))
			q.text:SetText(where .. " · " .. when)
			q.clock:SetText(("%d:%02d"):format(math.floor(left / 60), left % 60))
		else
			q.text:SetText(where)
			q.clock:SetText("")
		end
		q:ClearAllPoints()
		q:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, liveY(270))
		if not q:IsShown() then
			A.FadeIn(q, 0.25)
			tip:Hide()
		end
		s.placeStack()
		s.fitHero()
	end

	function s.frameTick(elapsed)
		s.qAcc = (s.qAcc or 1) + (elapsed or 0)
		if s.qAcc >= 0.25 then
			s.qAcc = 0
			s.queueTick()
		end
		if s.fillCur ~= s.fillTarget then
			local k = math.min(1, (elapsed or 0) * 6)
			local v = s.fillCur + (s.fillTarget - s.fillCur) * k
			if math.abs(v - s.fillTarget) < 0.5 then v = s.fillTarget end
			s.fillCur = v
			s.fill:SetWidth(math.max(1, v))
		end
	end
	return s
end

local function hidePopup(which, flag)
	if type(StaticPopup_FindVisible) == "function" then
		local dialog = call(StaticPopup_FindVisible, which)
		if type(dialog) == "table" and flag then dialog[flag] = 1 end
	end
	if type(StaticPopup_Hide) == "function" then pcall(StaticPopup_Hide, which) end
end

-- The Found screen's button: "invite", "summon" or "leave". Runs from the click.
function UI.DoAction(what)
	if what == "pay" then
		if inCombat() then
			UI.Toast(W.L["Leave combat first"], "warn")
		elseif type(W.PayFare) == "function" then
			local ok, line = call(W.PayFare)
			if ok then
				local total = UI.PayTotal(rideView())
				if total > 0 then line = W.FareSteps(total) end
				if S(line) then UI.Toast(line, "found") end
			else
				UI.Toast(S(line) or W.L["Put the fare in the trade window and click Trade"], "warn")
			end
		else
			UI.Toast(W.L["Put the fare in the trade window and click Trade"], "info")
		end
	elseif what == "leave" then
		leaveGroup()
	elseif what == "invite" then
		if type(W.AcceptInvite) == "function" then
			local ok, line = call(W.AcceptInvite)
			if not ok then UI.Toast(S(line) or W.L["Click Accept on the invite window"], "warn") end
		else
			local ok = type(AcceptGroup) == "function" and pcall(AcceptGroup)
			if ok then
				-- hiding the popup without this flag would decline the invite
				hidePopup("PARTY_INVITE", "inviteAccepted")
				W.After(0.2, function() hidePopup("PARTY_INVITE", "inviteAccepted") end)
			else
				UI.Toast(W.L["Click Accept on the invite window"], "warn")
			end
		end
	elseif what == "summon" then
		if inCombat() then
			UI.Toast(W.L["Leave combat first"], "warn")
			return
		end
		if type(W.AcceptSummon) == "function" then
			local ok, line = call(W.AcceptSummon)
			if not ok then UI.Toast(S(line) or W.L["Click Accept on the summon window"], "warn") end
		else
			local fn = type(C_SummonInfo) == "table" and C_SummonInfo.ConfirmSummon
			local ok = type(fn) == "function" and pcall(fn)
			if ok then
				if W.ride then W.ride.summonNoName = nil end
				hidePopup("CONFIRM_SUMMON")
			else
				UI.Toast(W.L["Click Accept on the summon window"], "warn")
			end
		end
	end
	UI.Refresh(true)
end

-- (2.5.2) the driver's last G says the summon waits for a clicker to log in (phase w), before the summon starts
-- (Drive.Kitchen sends w only while it is so). Here at the end, so the labels above keep their line numbers.
function Mod.crewWait(rv)
	local g = rv and rv.raw and rv.raw.ritual
	return type(g) == "table" and g.phase == "w" and (N(rv.rank) or 0) < RIDE_RANK.summoning
end

---------------------------------------------------------------------------
-- Screen: Finding your driver (its map pane is Confirm's: ConfirmMod.sideUpdate)
---------------------------------------------------------------------------

local function leaveRow(s, f, y)
	s.group = T.Text(f, "sub", "red", "CENTER", "medium")
	s.group:SetPoint("TOP", f, "TOP", 0, y)
	s.group:SetWidth(INNER)
	Try(s.group, "SetWordWrap", true)
	-- (a longer word: the pill's box grows it to its words, from 130)
	s.leave = T.Pill(f, W.L["Leave group"], "dark", 130, 32)
	s.leave:SetPoint("TOP", s.group, "BOTTOM", 0, -8)
	safeScript(s.leave, "OnClick", leaveGroup)
	T.Tip(s.leave, W.L["Leave group"], W.L["Leave your group so the driver can invite you to theirs."]) -- (HUNT-143) same words as the first pill
	s.group:Hide()
	s.leave:Hide()
end

local function buildFinding(body)
	local s = { frame = CreateFrame("Frame", nil, body) }
	local f = s.frame
	f:SetAllPoints(body)
	f:Hide()
	local radar = CreateFrame("Frame", nil, f)
	radar:SetSize(290, 290)
	radar:SetPoint("TOP", f, "TOP", 0, -10)
	s.radar = radar
	for i, size in ipairs({ 280, 190, 100 }) do
		local r = T.Tex(radar, "ring", "BACKGROUND", i)
		r:SetSize(size, size)
		r:SetPoint("CENTER", radar, "CENTER")
		r:SetVertexColor(1, 1, 1, 0.07)
	end
	s.sweep = T.Tex(radar, "radar_vm", "ARTWORK")
	s.sweep:SetSize(280, 280)
	s.sweep:SetPoint("CENTER", radar, "CENTER")
	s.sweep:SetVertexColor(1, 1, 1, 0.6)
	s.pulse = A.Pulse(radar, { size = 290, colour = "magenta", alpha = 0.45, period = 2.4, rings = 3, from = 0.22, start = false })
	local centre = CreateFrame("Frame", nil, radar)
	centre:SetSize(84, 84)
	centre:SetPoint("CENTER", radar, "CENTER")
	centre:SetFrameLevel(s.pulse.frame:GetFrameLevel() + 3)
	local ring = T.Circle(centre, 84, "black", "BACKGROUND")
	ring:SetPoint("CENTER", centre, "CENTER")
	local art = T.Tex(centre, "crest", "ARTWORK") -- (2.6.0) the logo's crest on the radar, not the small portal
	art:SetSize(74, 74)
	art:SetPoint("CENTER", centre, "CENTER")
	s.centre = centre
	-- (arcane fx) the wisp swarm circling behind the portal disc while the request waits: a light accent, drawn on
	-- Full only (W.FX hides it on Light / Off / Reduce motion), click-through, under the disc
	if W.FX and type(W.FX.Flipbook) == "function" then
		local okW, wisps = pcall(W.FX.Flipbook, radar, "wisp_swarm", 112)
		if okW and wisps then
			wisps:SetPoint("CENTER", radar, "CENTER", 0, 0)
			wisps:SetAlpha(0.75)
			wisps:SetFrameLevel(math.max(N(radar:GetFrameLevel()) or 1, (N(centre:GetFrameLevel()) or 2) - 1))
			s.wisps = wisps
		end
	end

	s.title = T.Text(f, "display", "white", "CENTER", "bold")
	s.title:SetPoint("TOP", f, "TOP", 0, -310)
	s.title:SetText(W.L["Finding your driver"])
	-- (a longer title: held to the window's width, then fitted; a title that fits keeps its size)
	if type(T.MeasureText) == "function" and (N(T.MeasureText(W.L["Finding your driver"], "display", "bold")) or 0) * 1.06 > INNER then s.title:SetWidth(INNER) end
	s.sub = T.Text(f, "body", "muted", "CENTER", "regular")
	s.sub:SetPoint("TOP", s.title, "BOTTOM", 0, -8)
	s.sub:SetWidth(INNER)
	Try(s.sub, "SetWordWrap", true)
	Try(s.sub, "SetMaxLines", 0)
	local track = CreateFrame("Frame", nil, f)
	track:SetSize(260, 4)
	track:SetPoint("TOP", s.sub, "BOTTOM", 0, -10)
	T.PillFill(track, "line", 4, "BACKGROUND")
	s.fill = CreateFrame("Frame", nil, track)
	s.fill:SetPoint("TOPLEFT", track, "TOPLEFT")
	s.fill:SetSize(260, 4)
	local grad = T.Tex(s.fill, "hgrad", "ARTWORK")
	grad:SetAllPoints(s.fill)
	s.left = T.Text(f, "caption", "muted", "CENTER", "regular")
	s.left:SetPoint("TOP", track, "BOTTOM", 0, -4)
	leaveRow(s, f, -424)
	s.group:ClearAllPoints()
	s.group:SetPoint("TOP", s.left, "BOTTOM", 0, -10)

	s.lateInvite = T.Text(f, "sub", "gold", "CENTER", "medium")
	s.lateInvite:SetWidth(INNER)
	Try(s.lateInvite, "SetWordWrap", true)
	s.lateInvite:SetText(W.L["That invite is from a driver who answered too late."])
	s.lateInvite:Hide()

	s.cancel = T.Pill(f, W.L["Cancel request"], "dark", T.MAIN.h, T.MAIN.h) -- (Design 2) the main button's place, a second button
	s.cancel:ClearAllPoints()
	s.cancel:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", T.MAIN.side, T.MAIN.foot)
	s.cancel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -T.MAIN.side, T.MAIN.foot)
	s.cancel:SetHeight(T.MAIN.h)
	s.lateInvite:SetPoint("BOTTOM", s.cancel, "TOP", 0, 4)
	T.Tip(s.cancel, W.L["Cancel request"], W.L["Take back your request. Nothing to pay."], "ANCHOR_TOP")
	s.tier = tierChip(f)
	s.tier:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -((UI.HEAD_ROW or 44) + 4)) -- (design 2, C) under the window's buttons
	-- the route header (5.2), top left over the radar's corner
	s.route = Booking.RouteHeader(f, INNER - 120)
	s.route:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -12)
	s.route:SetFrameLevel((N(centre:GetFrameLevel()) or 0) + 2)

	function s.enter()
		A.Pop(centre, 0.4)
		s.pulse:Start()
		A.Spin(s.sweep, 2.4, true)
	end

	function s.leaveScreen()
		s.pulse:Stop()
		if s.sweep.wuberSpin then s.sweep.wuberSpin:Stop() end
	end

	local function findingLines(bs)
		local declinedByKey = {}
		for _, dec in ipairs(bs.declined or {}) do
			if dec.key then declinedByKey[dec.key] = dec end
		end
		local parts = {}
		local curKey = (bs.accepted and bs.accepted.key) or (bs.asking and bs.asking.key)
		for _, entry in ipairs(bs.list or {}) do
			if curKey and entry.key == curKey then break end
			local dec = declinedByKey[entry.key]
			if dec then
				parts[#parts + 1] = W.Lf("Asking %s · declined", W.ShowName(dec.name or entry.name, "driver", "as"))
			else
				parts[#parts + 1] = W.Lf("Asking %s · no answer", W.ShowName(entry.name, "driver", "as"))
			end
		end
		if bs.accepted then
			parts[#parts + 1] = W.Lf("Asking %s · accepted", W.ShowName(bs.accepted.name, "driver", "as"))
		elseif bs.asking then
			parts[#parts + 1] = W.Lf("Asking %s...", W.ShowName(bs.asking.name, "driver", "as"))
		end
		return table.concat(parts, " · ")
	end

	function s.update()
		local rv = rideView()
		local who = rv and rv.short or W.L["the driver"]
		local bs = (type(W.Booking) == "table" and W.Booking.ON and type(W.Booking.State) == "function") and call(W.Booking.State) or nil
		s.bookActive = (bs and bs.active) and true or false
		if s.bookActive then
			local NetBase = W.Mod and W.Mod("Net.Base")
			local NETK = NetBase and NetBase.NETK
			s.bookLimit = (NETK and N(NETK.BOOK_STEP)) or 20
		else
			s.bookLimit = nil
		end
		if bs and bs.active then
			local lines = findingLines(bs)
			s.sub:SetText(lines ~= "" and lines or W.Lf("Waiting for %s to accept...", who))
			setShown(s.lateInvite, bs.lateInvite == true)
		else
			s.sub:SetText(W.Lf("Waiting for %s to accept...", who))
			s.lateInvite:Hide()
		end
		-- (HUNT-27: ride.grouped is never set anywhere, so ask the roster itself)
		local grouped = rv and inGroup() and not inGroupWith(rv.driverKey)
		setShown(s.group, grouped)
		setShown(s.leave, grouped)
		if grouped then s.group:SetText(W.Lf("You're in a group. Leave it so %s can invite you.", who)) end
		-- (a longer sentence takes a second line: the leave pill sits closer under it so it stays clear of the cancel button)
		local gl = grouped and (N(Try(s.group, "GetNumLines")) or 1) or 1
		if gl >= 2 or s.groupTight then
			s.groupTight = gl >= 2 or nil
			s.leave:SetPoint("TOP", s.group, "BOTTOM", 0, gl >= 2 and 0 or -8)
		end
		s.cancel:SetLabel(W.L["Cancel request"])
		UI.Slot("cancel", s.cancel, {}) -- (3.0.0) its click too
		s.tier:Update()
		if rv then
			s.route:SetMaxWidth(s.tier:IsShown() and (INNER - 120) or INNER)
			s.route:Update(rv.dest)
		end
		s.frameTick()
		ConfirmMod.sideUpdate()
	end

	function s.frameTick()
		local rv = rideView()
		local at = rv and rv.at
		local limit
		if s.bookActive then
			limit = s.bookLimit or 20
		else
			-- (FAB-08) a request that goes by whisper waits 120 s (Net.Rides), so the bar runs over that, not 40
			limit = (rv and rv.raw and rv.raw.noAddon) and 120 or REQUEST_TIMEOUT
		end
		local left = at and (limit - (now() - at)) or limit
		left = clamp(left, 0, limit)
		s.fill:SetWidth(math.max(4, 260 * left / limit))
		s.left:SetText(math.ceil(left) .. " s")
	end
	return s
end

-- the live tracker moved on (Net.Portal's G): redraw the Found screen
W.Listen("RITUAL", function() UI.Refresh(true) end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.buildFound = buildFound
Mod.buildFinding = buildFinding
Mod.invitePending = invitePending
