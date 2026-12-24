-- Module: UI.Bird
-- Purpose: "Skip the bird": when the flight map opens and an open driver's summon beats flying, a
--   small card beside the map (never over it), once per open, with Open Wuber.
-- API: Mod.Pick, Mod.Card, Mod.Layout, Mod.Place, Mod.Show, Mod.Hide, Mod.Why, Mod.HelperCard, Mod.ShowHelperNudge, Mod.HideHelperNudge, Mod.NextStopCard, Mod.TryNextStop, Mod.HideNextStop,
--   Mod.MageTipCard, Mod.TryMageTip, Mod.HideMageTip, Mod.MageTipWhy, Mod.MageTipSetUp, Mod.MageTipHow,
--   Mod.RealmAskCard, Mod.TryRealmAsk, Mod.HideRealmAsk, Mod.RealmAskWhy, Mod.RealmAskPick, Mod.RealmAskWanted (2.8.2)
--   Mod.GetHelperCard, Mod.ShowGetHelper, Mod.HideGetHelper, Mod.GetHelperWhy
--   Why(): nil, or the line /wuber why prints for a hidden card ("Skip the bird: ..."); read-only.
-- Internals: mapFrame, lowerStrata, aboveStrata, buildCard, onOpen
-- Uses: UI.Kit
-- Later: (none)
-- Events: listens On TAXIMAP_OPENED, On TAXIMAP_CLOSED, On ZONE_CHANGED, On ZONE_CHANGED_INDOORS,
--   On ZONE_CHANGED_NEW_AREA, On PLAYER_ENTERING_WORLD, Listen FLIGHTMAP_SHOWN (the map frame's OnShow,
--   from Core.Flights); for the Next stop card also Listen DRIVERS, SETTINGS, MAYOPEN_CLOSED, PAGE, RIDE, On PLAYER_REGEN_ENABLED,
--   On CINEMATIC_STOP, On PLAYER_DEAD, On PLAYER_ALIVE, On PLAYER_UNGHOST, the window's OnShow and OnHide and W.Heading.OnChange;
--   for the Get Wuber Helper card also Listen DRIVE_PAID, DRIVE_RAID_DONE, DRIVE_MODE, SETTINGS ("drive"), RIDE;
--   for the realm type question also Listen SETTINGS ("ruleset"), MAYOPEN_CLOSED, RIDE, REQUESTS, DRIVE_STATE
-- Standalone: no
-- Test: tests/ui/bird_test.lua
-- From: new in Wuber 2.3.0
--
-- The common rules for opening by itself (combat, a cinematic, the first seconds after login) are UI.MayOpen("bird") (UI.Kit).
-- Not annoying: at most once per flight-map open (reset on close), and on EVERY open where a summon beats flying by at least a minute (no per-session limit); never in combat or during a
-- ride before the summon lands (a ride that arrived, is paying, done or ended does not block); never when no driver matches; never over the map (beside TaxiFrame / FlightMapFrame's
-- right edge, else its left edge, else below it; on screen, clear of MinimapCluster when it can), a strata below the map's, the mouse only on
-- the card. Setting (Riding): "Flight offers" (W.db.birdTip, default on): the only place the offers are switched off. The card has
-- no "Don't show again" link (a driver pressed it by mistake and lost every offer for good); its x closes this one card and its
-- tooltip says where to switch the offers off. The big round button (the driver's WuberDriveButton) and its console never lie over
-- the card: it is placed clear of them, and moved again when the player drags the button onto it. The card fades in 0.2 s and
-- stays until the player closes it (x, Book), takes a flight or closes the flight map (TAXIMAP_CLOSED, or a once-a-second check that the map is still shown); no timer hides it. It fades out 0.2 s. Its click opens
-- Confirm for that driver (not secure; the taxi map stays). Core.Flights keeps its own
-- TAXIMAP listeners (learning prices).

local _, W = ...
local Mod = W.Module("UI.Bird", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N = KitMod.N
local S = KitMod.S
local call = KitMod.call
local duration = KitMod.duration
local money = KitMod.money
local myKey = KitMod.myKey
local rideActive = KitMod.rideActive
local safeScript = KitMod.safeScript
local T = W.Theme
local A = T.Animate
local UI = W.UI

local W_, H_, GAP, CHECK = 220, 74, 8, 1
local DOCK_POLL, DOCK_TTL, DOCK_TOP_Y, ARRIVAL_COOLDOWN, GUIDE_NEAR_YARDS = 5, 60, -140, 60, 2500
local MIN_BACK = 60 -- the card is only worth showing when the summon gives at least a minute back
-- the wait a summon takes off the flight is UI.SummonWait(d): the driver's own average when they send one, else W.SUMMON_SECS; the same number the Fly or summon card uses for that driver
local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }

local card, shownThisOpen, placeTried
local dockShownKeys, dockDismissedKeys, dockZoneKey, dockPollToken, startDockPoll = {}, {}
local lastDockState, recentArrival

-- the game's flight map that is showing (TaxiFrame, else the newer FlightMapFrame)
local function mapFrame()
	for _, f in ipairs({ TaxiFrame or false, FlightMapFrame or false }) do
		if type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true then return f end
	end
	return nil
end

local STRATA_UP = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG", DIALOG = "FULLSCREEN",
	FULLSCREEN = "FULLSCREEN_DIALOG", FULLSCREEN_DIALOG = "TOOLTIP", TOOLTIP = "TOOLTIP" }
local function aboveStrata(strata) return STRATA_UP[strata] or "TOOLTIP" end

local function strataRank(strata)
	for i, s in ipairs(STRATA) do
		if s == strata then return i end
	end
	return 0
end

local function lowerStrata(strata)
	for i, s in ipairs(STRATA) do
		if s == strata then return STRATA[math.max(1, i - 1)] end
	end
	return "MEDIUM"
end

-- The driver worth suggesting: open, not you, flying there is known from here and the summon
-- beats flying by at least a minute (the flight less that driver's summon wait, UI.SummonWait, is MIN_BACK or more, so the
-- card's time back is never "under a minute"); W.PickBefore (a VIG first), the most prominent, then the cheapest. Returns d, info or nil.
function Mod.Pick()
	local best, bestInfo
	for _, d in ipairs(UI.Drivers()) do
		if d.state == "open" and d.key ~= myKey() then
			local info
			if d.dest and type(W.FlightUnreachable) == "function" and W.FlightUnreachable(d.dest) then
				local glow = UI.Prominence and select(1, UI.Prominence(d)) or 0
				info = { cantFly = true, glow = N(glow) or 0 }
			else
				local cost = type(W.FlightCost) == "function" and N((call(W.FlightCost, nil, d.dest))) or nil
				local secs, src = nil, nil
				if cost and type(W.FlightTime) == "function" then secs, src = call(W.FlightTime, nil, d.dest) end
				secs = N(secs)
				if cost and not secs and type(W.TravelSaved) == "function" then secs, src = N((call(W.TravelSaved, d.dest))), "est" end
				local wait = UI.SummonWait(d)
				if cost and secs and secs - wait >= MIN_BACK then
					local glow = UI.Prominence and select(1, UI.Prominence(d)) or 0
					info = { cost = cost, secs = secs, back = secs - wait, about = S(src) ~= "own" and S(src) ~= "shared", glow = N(glow) or 0 }
				end
			end
			if info then
				local first = best and W.PickBefore(d, best)
				if first == nil then first = not best or info.glow > bestInfo.glow or (info.glow == bestInfo.glow and W.OrderPrice(d) < W.OrderPrice(best)) end
				if first then best, bestInfo = d, info end
			end
		end
	end
	return best, bestInfo
end

local function buildCard()
	local c = CreateFrame("Button", nil, UIParent)
	c:SetSize(W_, H_)
	c:SetClampedToScreen(true)
	c.card = T.Card(c, W_, H_, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
	c.card:SetAllPoints(c)
	c.icon = T.Icon(c.card, "summon", 18, "glow", "ARTWORK")
	c.icon:SetPoint("TOPLEFT", c, "TOPLEFT", 10, -10)
	c.text = T.Text(c.card, "caption", "white", "LEFT", "medium")
	c.text:SetPoint("TOPLEFT", c, "TOPLEFT", 34, -8)
	c.text:SetWidth(W_ - 60)
	T.Lines(c.text, 4) -- never cut: a long wait or flight wraps
	c.sub = T.Text(c.card, "caption", "muted", "LEFT", "regular")
	c.sub:SetPoint("TOPLEFT", c.text, "BOTTOMLEFT", 0, -2)
	c.sub:SetWidth(W_ - 60)
	T.Lines(c.sub, 4) -- a long name or place wraps
	c.open = T.Pill(c.card, W.L["Book"], "primary", 76, 22)
	c.open:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 34, 7)
	safeScript(c.open, "OnClick", function() Mod.Open() end)
	T.Tip(c.open, W.L["Book"], W.L["Book this summon instead of flying. The flight map stays open."])
	c.x = CreateFrame("Button", nil, c.card)
	c.x:SetSize(22, 22)
	c.x:SetPoint("TOPRIGHT", c, "TOPRIGHT", -3, -3)
	c.x:RegisterForClicks("LeftButtonUp")
	c.x.glyph = T.Icon(c.x, "close", 9, "muted", "ARTWORK")
	c.x.glyph:SetPoint("CENTER", c.x, "CENTER")
	T.Press(c.x)
	safeScript(c.x, "OnClick", function()
		if c.dockMode and c.dockKey then dockDismissedKeys[c.dockKey] = true end
		Mod.Hide()
	end)
	-- the x closes this one card; the offers are switched off in Settings, Riding, only (there is no link on the card)
	T.Tip(c.x, W.L["Close"], W.L["Closes this card. You can turn these off in Settings, Riding."])
	c:RegisterForClicks("LeftButtonUp")
	T.Press(c)
	safeScript(c, "OnClick", function() Mod.Open() end)
	c.tipBody = W.L["A Wuber driver summons there faster than the flight. Click to book."]
	T.Tip(c, W.L["Skip the bird"], function(self) return self.tipBody end)
	c:Hide()
	return c
end

function Mod.Card() return card end

-- Sizes the card from its real contents: the words, and the Book pill alone on the bottom row under them. Returns width, height.
function Mod.Layout(c)
	-- (text fit) Book's width: its box widens it for a longer word, so the card counts the width the kit gives it
	-- (its word's measure plus its height), even before Book has been fitted; 76 at least
	local pillW, left, pad = 76, 34, 10
	local ol = c.open.label
	if ol and ol.wuberBox then
		local need = N(call(T.FitWidth, ol, ol.wuberText or "")) or 0
		pillW = math.max(pillW, N(call(c.open.GetWidth, c.open)) or 0, math.ceil(need + (N(call(c.open.GetHeight, c.open)) or 22)))
	end
	local w, h = math.max(W_, left + pillW + pad), H_
	c:SetSize(w, h)
	c.card:SetSize(w, h)
	c.text:SetWidth(w - 60)
	c.sub:SetWidth(w - 60)
	-- the card follows the two lines: taller if either wraps (11pt text is about 13 high)
	local th1 = N(call(c.text.GetStringHeight, c.text)) or 0
	local lh = 13
	if th1 <= 0 then th1 = lh end
	-- no second line (the boat and zeppelin cards): no room kept for it
	local th = th1
	local sub = S(call(c.sub.GetText, c.sub)) or ""
	if sub ~= "" then
		local th2 = N(call(c.sub.GetStringHeight, c.sub)) or 0
		if th2 <= 0 then th2 = lh end
		th = th + 2 + th2
	end
	h = math.max(h, math.ceil(th) + 8 + 8 + 29)
	c:SetSize(w, h)
	c.card:SetSize(w, h)
	c.open:ClearAllPoints()
	c.open:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", left, 7)
	return w, h
end

-- a frame's rectangle in UIParent units (l, r, t, b) or nil when it has none
local function rectOf(f)
	if type(f) ~= "table" or type(f.GetLeft) ~= "function" then return nil end
	local l, r, t, b = N(call(f.GetLeft, f)), N(call(f.GetRight, f)), N(call(f.GetTop, f)), N(call(f.GetBottom, f))
	if not (l and r and t and b) then return nil end
	local fs, us = N(call(f.GetEffectiveScale, f)) or 1, N(call(UIParent.GetEffectiveScale, UIParent)) or 1
	local k = us > 0 and fs / us or 1
	return { l = l * k, r = r * k, t = t * k, b = b * k }
end

local function hits(x, y)
	return x.l < y.r and y.l < x.r and x.b < y.t and y.b < x.t
end

-- the big round button (the driver's WuberDriveButton) and its console, while they show: { frame, rect } for each.
-- Whatever the player dragged them onto, no part of the card may lie under them.
local BIG_PIECES = { "WuberDriveButton", "WuberDriveMini" }
local function bigPieces()
	local out = {}
	for _, name in ipairs(BIG_PIECES) do
		local f = rawget(_G, name)
		if type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true then
			local r = rectOf(f)
			if r then out[#out + 1] = { frame = f, rect = r } end
		end
	end
	return out
end

-- true when the big button or its console lies over any part of the card
local function coveredByBig(c)
	local cr = rectOf(c)
	if not cr then return false end
	for _, o in ipairs(bigPieces()) do
		if hits(cr, o.rect) then return true end
	end
	return false
end

-- (cards clear) a Wuber toast (UI.Toast: FULLSCREEN_DIALOG, and it takes clicks) lying over the card, as one does just after
-- the driver goes online: the card is drawn above it, so its x and its buttons still take the click. Called where the card is
-- placed and from each card's once-a-second check (a toast that comes after the card). The card is not moved for a toast: a
-- toast is gone in seconds, the card's place is not.
local function liftOverToasts(c)
	local list = type(UI.ToastFrames) == "function" and UI.ToastFrames() or nil
	if type(list) ~= "table" then return end
	local cr = rectOf(c)
	if not cr then return end
	for _, t in ipairs(list) do
		local r = type(t) == "table" and type(t.IsShown) == "function" and W.Plain(call(t.IsShown, t)) == true and rectOf(t)
		if r and hits(cr, r) then
			local up = aboveStrata(S(call(t.GetFrameStrata, t)) or "FULLSCREEN_DIALOG")
			local level = (N(call(t.GetFrameLevel, t)) or 1) + 20
			local cs = S(call(c.GetFrameStrata, c)) or "HIGH"
			if strataRank(up) > strataRank(cs) then
				c:SetFrameStrata(up)
				c:SetFrameLevel(level)
			elseif up == cs and (N(call(c.GetFrameLevel, c)) or 0) < level then
				c:SetFrameLevel(level)
			end
		end
	end
end

local SHIFT, MAX_SHIFTS = 24, 60 -- how far the card slides along the map's edge, step by step, to get clear of the big button

-- Puts the card beside the map, fully on screen and clear of the minimap cluster: right of the
-- map, else left of it, else below it; a spot over MinimapCluster is skipped (if every spot
-- would, the first that fits the screen is used). Returns false when none fits the screen.
function Mod.Place(c, map)
	local m = rectOf(map)
	if not m then return false end
	local screenW, screenH = N(UIParent:GetWidth()) or 0, N(UIParent:GetHeight()) or 0
	local cw, ch = Mod.Layout(c)
	local top = screenH > 0 and math.min(m.t, screenH) or m.t
	top = math.max(top, ch)
	local mini
	local mc = _G["MinimapCluster"]
	if type(mc) == "table" and type(mc.IsShown) == "function" and W.Plain(call(mc.IsShown, mc)) == true then mini = rectOf(mc) end
	local below = m.l
	if below + cw > screenW then below = screenW - cw end
	local spots = {
		{ ok = m.r + GAP + cw <= screenW, l = m.r + GAP, t = top, pt = "TOPLEFT", rel = "TOPRIGHT", x = GAP },
		{ ok = m.l - GAP - cw >= 0, l = m.l - GAP - cw, t = top, pt = "TOPRIGHT", rel = "TOPLEFT", x = -GAP },
		{ ok = m.b - GAP - ch >= 0 and below >= 0, l = below, t = m.b - GAP, pt = "TOPLEFT", rel = "BOTTOMLEFT", x = below - m.l, y = -GAP },
	}
	-- the Wuber window and the What's new card, when open: a spot clear of them is preferred (the card stays clickable)
	-- (the What's new card, when up, is the same: it sits in a high strata, so a card under it cannot be clicked)
	local others = {}
	for _, fr in ipairs({ UI.state and UI.state.win or false, _G["WuberNewsCard"] or false }) do
		if type(fr) == "table" and type(fr.IsShown) == "function" and W.Plain(call(fr.IsShown, fr)) == true then
			local r = rectOf(fr)
			if r then others[#others + 1] = { frame = fr, rect = r } end
		end
	end
	local function box(sp) return { l = sp.l, r = sp.l + cw, t = sp.t, b = sp.t - ch } end
	local function coveredBy(sp)
		for _, o in ipairs(others) do if hits(box(sp), o.rect) then return o end end
		return nil
	end
	-- the big button: a spot under it is not used while any spot clear of it exists
	local bigs = bigPieces()
	local function underBig(sp)
		local b = box(sp)
		for _, o in ipairs(bigs) do if hits(b, o.rect) then return true end end
		return false
	end
	local function choose(list, clearOfBig)
		local pick, firstFit, clearOfMini
		for _, sp in ipairs(list) do
			if sp.ok and not (clearOfBig and underBig(sp)) then
				firstFit = firstFit or sp
				if not (mini and hits(box(sp), mini)) then
					clearOfMini = clearOfMini or sp
					if not coveredBy(sp) then pick = sp break end
				end
			end
		end
		return pick or clearOfMini or firstFit
	end
	local pick = choose(spots, #bigs > 0)
	if not pick and #bigs > 0 then
		-- every place beside the map is under the big button: slide along the map's edges, nearest first
		local slid = {}
		local topMax = screenH > 0 and screenH or top
		for k = 1, MAX_SHIFTS do
			local d = k * SHIFT
			for _, dir in ipairs({ -1, 1 }) do
				local t = top + dir * d
				if t >= ch and t <= topMax then
					slid[#slid + 1] = { ok = m.r + GAP + cw <= screenW, l = m.r + GAP, t = t, pt = "TOPLEFT", rel = "TOPRIGHT", x = GAP }
					slid[#slid + 1] = { ok = m.l - GAP - cw >= 0, l = m.l - GAP - cw, t = t, pt = "TOPRIGHT", rel = "TOPLEFT", x = -GAP }
				end
				local l = below + dir * d
				if l >= 0 and l + cw <= screenW then
					slid[#slid + 1] = { ok = m.b - GAP - ch >= 0, l = l, t = m.b - GAP, pt = "TOPLEFT", rel = "BOTTOMLEFT", x = l - m.l, y = -GAP }
				end
			end
		end
		pick = choose(slid, true)
	end
	-- (no spot at all is clear of the big button: the card goes where it fits and is drawn above the button, so every control on it can be clicked)
	pick = pick or choose(spots, false)
	if not pick then return false end
	c:ClearAllPoints()
	c:SetPoint(pick.pt, map, pick.rel, pick.x, pick.y or (pick.t - m.t))
	c:SetFrameStrata(lowerStrata(S(map:GetFrameStrata()) or "HIGH"))
	-- no spot clear of them: draw the card above them, so every button on it can be clicked
	local strata, level
	local raise = {}
	for _, o in ipairs(others) do raise[#raise + 1] = o end
	for _, o in ipairs(bigs) do raise[#raise + 1] = o end
	for _, o in ipairs(raise) do
		if hits(box(pick), o.rect) then
			local fr = o.frame
			local s = S(call(fr.GetFrameStrata, fr)) or "FULLSCREEN_DIALOG"
			local up = aboveStrata(s)
			-- the strata ABOVE theirs: the window is Toplevel, so a click inside it raises its level (not its strata)
			if not strata or strataRank(up) > strataRank(strata) then strata = up end
			level = math.max(level or 0, (N(call(fr.GetFrameLevel, fr)) or 1) + 20)
		end
	end
	if strata then
		c:SetFrameStrata(strata)
		c:SetFrameLevel(level)
	end
	liftOverToasts(c)
	return true
end

function Mod.Hide()
	if card and card:IsShown() then
		card.token = nil
		card.dockMode = nil
		card.dockKey = nil
		A.FadeOut(card, 0.2)
	end
end

function Mod.Open()
	local key = card and card.key
	Mod.Hide()
	if not key then return end
	if UI.Toggle and not (UI.state and UI.state.win and UI.state.win:IsShown()) then UI.Toggle(true) end
	UI.Show("confirm", key)
end

-- The card's words: the summon's price, the flight's gold and time, and what the summon really
-- costs once the flight money is saved (or that it saves gold, when the flight costs more).
function Mod.Message(d, info)
	local function ab(x) return info.about and W.Lf("about %s", x) or x end
	local s = W.Lf("Skip the bird: %s summons to %s for %s. Flying is %s and %s. ", d.short, W.PlaceLabel(d.dest), money(d.price), ab(money(info.cost)), ab(duration(info.secs)))
	local diff = (N(d.price) or 0) - info.cost
	local back = ab(duration(info.back or info.secs))
	if diff > 0 then
		return s .. W.Lf("%s - %s = really %s, and %s back.", money(d.price), money(info.cost), ab(money(diff)), back)
	elseif diff == 0 then
		return s .. W.Lf("The summon costs the same as flying, and %s back.", back)
	end
	return s .. W.Lf("The summon saves %s of gold, and %s back.", ab(money(-diff)), back)
end

-- Shows the card for this open if everything allows it; returns true when shown.
function Mod.Show()
	if shownThisOpen or not W.db or W.db.birdTip == false then return false end
	-- the common rules for opening by itself (combat, a cinematic, just logged in): second return "wait"
	if not UI.MayOpen("bird") then return false, "wait" end
	-- only a ride still before the summon lands blocks it (arrived, paying, done, ended do not)
	local rv = KitMod.rideView()
	if rideActive(rv) and (rv.rank or 0) < KitMod.RIDE_RANK.arrived then return false end
	local map = mapFrame()
	if not map then return false end
	local d, info = Mod.Pick()
	if not d then return false end
	card = card or buildCard()
	placeTried = true
	card.dockMode = nil
	card.dockKey = nil
	if info.cantFly then
		card.text:SetText(W.Lf("Can't fly to %s? %s summons there · %s.", W.PlaceLabel(S(d.dest)) or "", S(d.short) or "", money(d.price)))
		card.sub:SetText("")
		card.tipBody = W.Lf("You have not discovered the flight to %s yet. Click to book a summon instead.", W.PlaceLabel(S(d.dest)) or "")
	else
		local wait = N(UI.SummonWait(d)) or 30
		local sumText = wait < 60 and W.Lf("%s sec", math.floor(wait + 0.5)) or W.Lf("about %s", duration(wait))
		local flySecs = N(info.secs) or 60
		local flyText = flySecs < 60 and W.L["about 1 min"] or W.Lf("about %s", duration(flySecs))
		card.text:SetText(W.Lf("Summon %s. Fly %s.", sumText, flyText))
		card.sub:SetText((S(d.short) or "") .. " · " .. (W.PlaceLabel(S(d.dest)) or "") .. " · " .. money(d.price))
		card.tipBody = W.L["A Wuber driver summons there faster than the flight. Click to book."] .. "\n\n" .. Mod.Message(d, info)
	end
	if not Mod.Place(card, map) then return false end
	shownThisOpen = true
	card.key = d.key
	A.FadeIn(card, 0.2)
	local token = {}
	card.token = token
	-- no timed hide (the player reads at their own pace); a light check only so the card is never left
	-- on screen once the flight map is gone without TAXIMAP_CLOSED
	local function watch()
		if card.token ~= token then return end
		local mf = mapFrame()
		if not mf then Mod.Hide() return end
		-- the player dragged the big button onto the card: the card moves clear of it
		if coveredByBig(card) then Mod.Place(card, mf) end
		liftOverToasts(card)
		W.After(CHECK, watch)
	end
	W.After(CHECK, watch)
	return true
end

-- /wuber why: nil while the card shows (or no rule hides it), else one line naming the first of
-- Mod.Show's rules that hides it; Mod.Pick's per-driver rules name the driver nearest to passing.
-- Read-only (it never builds, places or shows the card).
function Mod.Why()
	if card and card:IsShown() then return nil end
	if shownThisOpen then return W.L["Skip the bird: already shown for this flight map."] end
	if not W.db then return nil end
	if W.db.birdTip == false then return W.L["Skip the bird: off. Turn Flight offers on in Settings, Riding."] end
	local _, gate = UI.MayOpen("bird")
	if gate == "quiet" then return W.L["Skip the bird: off. Only when I open it is on in Settings, Riding."] end -- a Chat line (/wuber why)
	if gate == "combat" then return W.L["Skip the bird: not in combat."] end
	if gate == "cinematic" then return W.L["Skip the bird: not during a cinematic."] end
	if gate == "login" then return W.L["Skip the bird: shows a few seconds after login."] end
	local rv = KitMod.rideView()
	if rideActive(rv) and (rv.rank or 0) < KitMod.RIDE_RANK.arrived then return W.L["Skip the bird: your ride is waiting for its summon."] end
	if not mapFrame() then return W.L["Skip the bird: no flight map is open."] end
	if Mod.Pick() then
		-- until Mod.Show has tried to place the card (the 0.1 s after the map opens) nothing is known about room
		if not placeTried then return nil end
		return W.L["Skip the bird: no room beside the flight map."]
	end
	-- why no driver passed Mod.Pick: the longest known flight, else the first unknown one
	local open, unknown, longest, longestSecs, longestWait
	for _, d in ipairs(UI.Drivers() or {}) do
		if type(d) == "table" and d.state == "open" and d.key ~= myKey() then
			open = true
			local dest = S(d.dest)
			local cost = dest and type(W.FlightCost) == "function" and N((call(W.FlightCost, nil, dest))) or nil
			local secs
			if cost and type(W.FlightTime) == "function" then secs = N((call(W.FlightTime, nil, dest))) end
			if cost and not secs and type(W.TravelSaved) == "function" then secs = N((call(W.TravelSaved, dest))) end
			if cost and secs then
				local wait = UI.SummonWait(d)
				if not longestSecs or secs > longestSecs then
					longest, longestSecs, longestWait = dest, secs, wait
				elseif secs == longestSecs and wait < longestWait then
					longestWait = wait
				end
			elseif dest and not unknown then
				unknown = dest
			end
		end
	end
	if not open then return W.L["Skip the bird: no driver is open."] end
	if longest then
		local how = longestSecs < 60 and W.L["under a minute"] or W.Lf("about %s", duration(longestSecs))
		if longestSecs <= longestWait then
			return W.Lf("Skip the bird: the flight to %s is %s, shorter than a summon's wait.", W.PlaceLabel(longest), how)
		end
		return W.Lf("Skip the bird: the flight to %s is %s, so a summon gives under a minute back.", W.PlaceLabel(longest), how)
	end
	if unknown then return W.Lf("Skip the bird: Wuber does not know the flight from here to %s yet.", W.PlaceLabel(unknown)) end
	return nil
end

-- one try for this open of the flight map; held by a common rule (UI.MayOpen), it looks again each second while
-- that map stays open
local openToken = 0
local function tryShow(token)
	if token ~= openToken then return end
	W.Safe("bird", function()
		local offered, why = Mod.Show()
		if not offered and why ~= "wait" and UI.FlightMap then UI.FlightMap.TryCard() end
		if why == "wait" and mapFrame() then W.After(CHECK, function() tryShow(token) end) end
	end)
end

local function mapOpened()
	shownThisOpen, placeTried = false, false
	openToken = openToken + 1
	dockPollToken = (dockPollToken or 0) + 1
	local token = openToken
	W.After(0.1, function() tryShow(token) end)
end
W.On("TAXIMAP_OPENED", function()
	-- (the map's OnShow, see Core.Flights, may have opened it a moment ago: one open, not two)
	local at = W.FlightMapShownAt
	if type(at) == "number" and at > 0 and GetTime() - at < 1 then return end
	mapOpened()
end)
-- the real client showed the flight map without TAXIMAP_OPENED (recorder, run 1): Core.Flights tells us
W.Listen("FLIGHTMAP_SHOWN", mapOpened)
W.On("TAXIMAP_CLOSED", function()
	shownThisOpen, placeTried = false, false
	openToken = openToken + 1
	if card and not card.dockMode then
		card.token = nil
		card:Hide()
	end
	startDockPoll()
end)

---------------------------------------------------------------------------
-- "Skip the boat" / "Skip the zeppelin": dock and tower offer
---------------------------------------------------------------------------

local function crossingHasMap(mapID, faction)
	for _, c in ipairs(W.CROSSINGS or {}) do
		if faction == "" or c[faction] then
			if (c.a and c.a.mapID == mapID) or (c.b and c.b.mapID == mapID) then return true end
		end
	end
	return false
end

local function inSpot(spot)
	if not spot or (W.InInstance and W.InInstance()) then return false end
	local mapID, x, y = W.MyPosition()
	if mapID ~= spot.mapID or not (x and y) then return false end
	local rc, rx, ry = W.WorldPos(mapID, x, y)
	local sc, sx, sy = W.WorldPos(spot.mapID, spot.x, spot.y)
	if not (rc and sc and rc == sc) then return false end
	local dx, dy = rx - sx, ry - sy
	return math.sqrt(dx * dx + dy * dy) <= (N(spot.r) or 60)
end

local function makeDockKey(crossingIdx, side, dest)
	local norm = type(W.NormPlace) == "function" and W.NormPlace(dest) or string.lower(S(dest) or "")
	return tostring(crossingIdx) .. ":" .. tostring(side) .. ":" .. norm
end

local function placeContinent(name)
	local p = W.ExactPlace(name)
	if not p then return nil end
	return (W.PlaceWorld(p))
end

local function pickBestDriver(matchFn, excludedPlace)
	local best, bestGlow
	local me = myKey()
	for _, d in ipairs(UI.Drivers() or {}) do
		if d.state == "open" and d.key ~= me and d.dest
			and not (excludedPlace and W.SamePlace(d.dest, excludedPlace))
			and matchFn(d) then
			local glow = UI.Prominence and N((select(1, UI.Prominence(d)))) or 0
			local first = best and W.PickBefore(d, best)
			if first == nil then first = not best or glow > bestGlow or (glow == bestGlow and W.OrderPrice(d) < W.OrderPrice(best)) end
			if first then best, bestGlow = d, glow end
		end
	end
	return best
end

local function bestDriverFor(dest, excludedPlace)
	return pickBestDriver(function(d)
		return W.SamePlace(d.dest, dest)
	end, excludedPlace)
end

local function bestFarDriver(farCont, excludedPlace, extraFn)
	if not farCont then return nil end
	return pickBestDriver(function(d)
		return placeContinent(d.dest) == farCont and (not extraFn or extraFn(d))
	end, excludedPlace)
end

local function activeArrival()
	if not recentArrival then return nil end
	if GetTime() - recentArrival.at >= ARRIVAL_COOLDOWN then
		recentArrival = nil
		return nil
	end
	local stillIn = recentArrival.spot and inSpot(recentArrival.spot) or false
	if not stillIn then
		recentArrival.leftSpot = true
	elseif recentArrival.leftSpot then
		recentArrival = nil
		return nil
	end
	return recentArrival
end

local function headingPlaces()
	local out, seen = {}, {}
	local function add(entry)
		if type(entry) ~= "table" then return end
		local p = S(entry.place)
		if not p or p == "" then return end
		local k = string.lower(p)
		if not seen[k] then
			seen[k] = true
			out[#out + 1] = p
		end
	end
	if type(W.Heading) == "table" then
		if type(W.Heading.Best) == "function" then
			add(call(W.Heading.Best))
		end
		if type(W.Heading.Targets) == "function" then
			local list = call(W.Heading.Targets)
			if type(list) == "table" then
				for i = 1, #list do add(list[i]) end
			end
		end
	end
	return out
end

local function guideMatchesPlace(placeName, targetPlace)
	if not (placeName and targetPlace) then return false end
	if W.SamePlace(placeName, targetPlace) then return true end
	local p = W.ExactPlace and W.ExactPlace(placeName) or nil
	local tp = W.ExactPlace and W.ExactPlace(targetPlace) or nil
	if p and tp then
		if p.zone and (W.SamePlace(p.zone, tp.name) or (tp.zone and W.SamePlace(p.zone, tp.zone))) then
			return true
		end
		if tp.zone and W.SamePlace(tp.zone, p.name) then
			return true
		end
	end
	return false
end

local function headingArrivingAt(crossingDest)
	if type(W.Heading) ~= "table" or type(W.Heading.Arriving) ~= "function" then return false end
	local ok, arriving, fromPlace = pcall(W.Heading.Arriving, crossingDest)
	if not ok or W.Plain(arriving) ~= true then return false end
	local stop = S(fromPlace)
	if stop and crossingDest then return W.SamePlace(stop, crossingDest) end
	return true
end

local function placeDist(nameA, nameB)
	local pa, pb = W.ExactPlace(nameA), W.ExactPlace(nameB)
	if not (pa and pb) then return nil end
	local ac, ax, ay = W.PlaceWorld(pa)
	local bc, bx, by = W.PlaceWorld(pb)
	if not (ac and bc and ac == bc) then return nil end
	local dx, dy = ax - bx, ay - by
	return math.sqrt(dx * dx + dy * dy)
end

local function dockMatch()
	if W.InInstance and W.InInstance() then return nil end
	local mapID, x, y = W.MyPosition()
	if not (mapID and x and y) then return nil end
	local rc, rx, ry = W.WorldPos(mapID, x, y)
	if not (rc and rx and ry) then return nil end
	local arr = activeArrival()
	local excluded = arr and arr.fromPlace or nil
	local faction = W.Faction and W.Faction() or ""
	local spots = {}
	if W.CROSSINGS then
		for i = 1, #W.CROSSINGS do
			local c = W.CROSSINGS[i]
			if faction == "" or c[faction] then
				for side = 1, 2 do
					local spot, dest, otherSpot
					if side == 1 then spot, dest, otherSpot = c.a, c[2], c.b
					else spot, dest, otherSpot = c.b, c[1], c.a end
					if spot and spot.mapID == mapID then
						local sc, sx, sy = W.WorldPos(spot.mapID, spot.x, spot.y)
						if sc == rc then
							local dx, dy = rx - sx, ry - sy
							local dist = math.sqrt(dx * dx + dy * dy)
							if dist <= (N(spot.r) or 60)
								and not (arr and arr.crossingIdx == i and arr.side == side)
								and not headingArrivingAt(dest) then
								local farCont = placeContinent(dest)
								if not farCont and otherSpot then
									farCont = (W.WorldPos(otherSpot.mapID, otherSpot.x, otherSpot.y))
								end
								spots[#spots + 1] = { idx = i, side = side, spot = spot, dest = dest, kind = c[3], dist = dist, farCont = farCont }
							end
						end
					end
				end
			end
		end
	end
	if #spots == 0 then return nil end
	table.sort(spots, function(a, b)
		if a.dist ~= b.dist then return a.dist < b.dist end
		if a.idx ~= b.idx then return a.idx < b.idx end
		return a.side < b.side
	end)
	local guides = headingPlaces()
	if #guides > 0 then
		-- Tier 1: exact guide match (direct crossing dest preferred over far-side driver)
		for g = 1, #guides do
			local gp = guides[g]
			for s = 1, #spots do
				local sp = spots[s]
				if guideMatchesPlace(sp.dest, gp) then
					local d = bestDriverFor(sp.dest, excluded)
					if d then
						return d, sp.dest, sp.kind, sp.spot, makeDockKey(sp.idx, sp.side, sp.dest), sp.idx, sp.side
					end
				end
			end
			for s = 1, #spots do
				local sp = spots[s]
				if sp.farCont and sp.farCont ~= rc then
					local d = bestFarDriver(sp.farCont, excluded, function(drv)
						return guideMatchesPlace(drv.dest, gp)
					end)
					if d then
						local fp = W.ExactPlace(d.dest)
						local dn = fp and fp.name or d.dest
						return d, dn, sp.kind, sp.spot, makeDockKey(sp.idx, sp.side, dn), sp.idx, sp.side
					end
				end
			end
		end
		-- Tier 2: nearby same-continent far-side driver matching the guide zone (e.g. Undercity for Silverpine Forest)
		local nearD, nearDest, nearSp, nearDist
		for g = 1, #guides do
			local gp = guides[g]
			local gc = placeContinent(gp)
			if gc and gc ~= rc then
				for s = 1, #spots do
					local sp = spots[s]
					if sp.farCont and sp.farCont == gc then
						local d = bestDriverFor(sp.dest, excluded)
						if d then
							local pd = placeDist(d.dest, gp)
							local own = nearD and W.OwnWordFirst(d, nearD)
							if pd and pd <= GUIDE_NEAR_YARDS and (not nearDist or own or (own == nil and pd < nearDist)) then
								nearD, nearDest, nearSp, nearDist = d, sp.dest, sp, pd
							end
						end
						local me = myKey()
						for _, drv in ipairs(UI.Drivers() or {}) do
							if drv.state == "open" and drv.key ~= me and drv.dest
								and not (excluded and W.SamePlace(drv.dest, excluded))
								and placeContinent(drv.dest) == sp.farCont then
								local pd = placeDist(drv.dest, gp)
								if pd and pd <= GUIDE_NEAR_YARDS then
									local better = not nearDist or pd < nearDist
									local own = nearD and W.OwnWordFirst(drv, nearD) -- (2.9.6: heard first-hand goes first, however near)
									if own ~= nil then better = own end
									if own == nil and pd == nearDist and nearD then
										local ng = UI.Prominence and N((select(1, UI.Prominence(nearD)))) or 0
										local dg = UI.Prominence and N((select(1, UI.Prominence(drv)))) or 0
										better = W.PickBefore(drv, nearD)
										if better == nil then better = dg > ng or (dg == ng and W.OrderPrice(drv) < W.OrderPrice(nearD)) end
									end
									if better then
										local fp = W.ExactPlace(drv.dest)
										nearD, nearDest, nearSp, nearDist = drv, (fp and fp.name or drv.dest), sp, pd
									end
								end
							end
						end
					end
				end
				if nearD then
					return nearD, nearDest, nearSp.kind, nearSp.spot, makeDockKey(nearSp.idx, nearSp.side, nearDest), nearSp.idx, nearSp.side
				end
			end
		end
	end
	-- Tier 3: direct crossing destination (nearest tower first)
	for s = 1, #spots do
		local sp = spots[s]
		local d = bestDriverFor(sp.dest, excluded)
		if d then
			return d, sp.dest, sp.kind, sp.spot, makeDockKey(sp.idx, sp.side, sp.dest), sp.idx, sp.side
		end
	end
	-- Tier 4: any open far-side driver (nearest tower first)
	for s = 1, #spots do
		local sp = spots[s]
		if sp.farCont and sp.farCont ~= rc then
			local fd = bestFarDriver(sp.farCont, excluded)
			if fd then
				local fp = W.ExactPlace(fd.dest)
				local dn = fp and fp.name or fd.dest
				return fd, dn, sp.kind, sp.spot, makeDockKey(sp.idx, sp.side, dn), sp.idx, sp.side
			end
		end
	end
	return nil
end

-- where the dock card goes: top middle, else the nearest place on the screen clear of the big button and its console
-- (offsets from UIParent's TOP; nil when nothing is under the button or the screen's size is not known)
local function dockOffset(cw, ch)
	local bigs = bigPieces()
	local sw, sh = N(call(UIParent.GetWidth, UIParent)) or 0, N(call(UIParent.GetHeight, UIParent)) or 0
	if #bigs == 0 or sw <= 0 or sh <= 0 then return nil end
	local function free(x, y)
		local b = { l = sw / 2 + x - cw / 2, r = sw / 2 + x + cw / 2, t = sh + y, b = sh + y - ch }
		if b.l < 0 or b.r > sw or b.t > sh or b.b < 0 then return false end
		for _, o in ipairs(bigs) do if hits(b, o.rect) then return false end end
		return true
	end
	if free(0, DOCK_TOP_Y) then return nil end
	local best, bestD
	local maxX, minY = (sw - cw) / 2, ch - sh
	local x = -maxX
	while x <= maxX + 0.01 do
		local y = DOCK_TOP_Y
		while y >= minY - 0.01 do
			local d = x * x + (y - DOCK_TOP_Y) * (y - DOCK_TOP_Y)
			if (not bestD or d < bestD) and free(x, y) then best, bestD = { x, y }, d end
			y = y - SHIFT
		end
		y = DOCK_TOP_Y + SHIFT
		while y <= 0 do
			local d = x * x + (y - DOCK_TOP_Y) * (y - DOCK_TOP_Y)
			if (not bestD or d < bestD) and free(x, y) then best, bestD = { x, y }, d end
			y = y + SHIFT
		end
		x = x + SHIFT
	end
	return best
end

-- a card of cw x ch at the top middle (the dock card, the Next stop card): clear of the big button and its console (dockOffset), drawn
-- above the window, the What's new card, the big pieces and a toast where it still lies under them
local function placeTop(c, cw, ch)
	local off = dockOffset(cw, ch)
	c:ClearAllPoints()
	c:SetPoint("TOP", UIParent, "TOP", off and off[1] or 0, off and off[2] or DOCK_TOP_Y)
	c:SetFrameStrata("HIGH")
	local cr = rectOf(c)
	if not cr then return end
	local strata, level
	for _, fr in ipairs({ UI.state and UI.state.win or false, _G["WuberNewsCard"] or false, bigPieces()[1] and bigPieces()[1].frame or false, bigPieces()[2] and bigPieces()[2].frame or false }) do
		if type(fr) == "table" and type(fr.IsShown) == "function" and W.Plain(call(fr.IsShown, fr)) == true then
			local r = rectOf(fr)
			if r and hits(cr, r) then
				local s = S(call(fr.GetFrameStrata, fr)) or "FULLSCREEN_DIALOG"
				local up = aboveStrata(s)
				if not strata or strataRank(up) > strataRank(strata) then strata = up end
				level = math.max(level or 0, (N(call(fr.GetFrameLevel, fr)) or 1) + 20)
			end
		end
	end
	if strata then
		c:SetFrameStrata(strata)
		c:SetFrameLevel(level)
	end
	liftOverToasts(c)
end

local function placeDock(c)
	placeTop(c, Mod.Layout(c))
end

-- (2.7.7) the same top-middle place for another module's self-appearing card (UI.Eats.Offer): clear of the big round button
-- and its console, drawn above the window and a toast; and its once-a-second checks
function UI.PlaceCardTop(c, cw, ch) placeTop(c, cw, ch) end
function UI.LiftCardOverToasts(c) liftOverToasts(c) end
function UI.CardCoveredByBig(c) return coveredByBig(c) end

function Mod.ShowDock(force)
	if not W.db or W.db.birdTip == false or UI.Gone("dock") then return false end
	if mapFrame() then return false end
	if not UI.MayOpen("bird") then return false, "wait" end
	local rv = KitMod.rideView()
	if rideActive(rv) and (rv.rank or 0) < KitMod.RIDE_RANK.arrived then return false end
	local d, dest, kind, spot, dockKey = dockMatch()
	if not d or not dockKey then return false end
	if not force and (dockDismissedKeys[dockKey] or dockShownKeys[dockKey]) then return false end
	if not force and card and card:IsShown() and card.dockMode and card.dockKey == dockKey then return false end
	card = card or buildCard()
	local fmt = (kind == "by zeppelin") and "Skip the zeppelin? %s summons to %s · %s." or "Skip the boat? %s summons to %s · %s."
	card.text:SetText(W.Lf(fmt, S(d.short) or "", W.PlaceLabel(S(dest)) or "", money(d.price)))
	card.sub:SetText("")
	card.tipBody = W.Lf("You can book a summon to %s instead of waiting.", W.PlaceLabel(S(dest)) or "")
	placeDock(card)
	dockShownKeys[dockKey] = true
	card.key = d.key
	card.dockMode = true
	card.dockKey = dockKey
	A.FadeIn(card, 0.2)
	local token = {}
	card.token = token
	local shownAt = GetTime()
	local function watch()
		if card.token ~= token then return end
		if mapFrame() or GetTime() - shownAt >= DOCK_TTL or not inSpot(spot) then Mod.Hide() return end
		-- the player dragged the big button onto the card: the card moves clear of it
		if coveredByBig(card) then placeDock(card) end
		liftOverToasts(card)
		W.After(CHECK, watch)
	end
	W.After(CHECK, watch)
	return true
end

local function currentZoneKey()
	local z = type(GetZoneText) == "function" and S(call(GetZoneText)) or ""
	local sz = type(GetSubZoneText) == "function" and S(call(GetSubZoneText)) or ""
	return (z or "") .. "\0" .. (sz or "")
end

local function updateArrival(resetVisit)
	local mapID, x, y = W.MyPosition()
	if not (mapID and x and y) then return end
	local rc, rx, ry = W.WorldPos(mapID, x, y)
	if not (rc and rx and ry) then return end
	activeArrival()
	local faction = W.Faction and W.Faction() or ""
	local now = GetTime()
	local hitIdx, hitSide, hitDest, hitSpot, hitRank, hitDist
	if not (W.InInstance and W.InInstance()) and W.CROSSINGS then
		for i = 1, #W.CROSSINGS do
			local c = W.CROSSINGS[i]
			if faction == "" or c[faction] then
				for side = 1, 2 do
					local spot = side == 1 and c.a or c.b
					local dest = side == 1 and c[2] or c[1]
					local otherSpot = side == 1 and c.b or c.a
					if spot and spot.mapID == mapID then
						local sc, sx, sy = W.WorldPos(spot.mapID, spot.x, spot.y)
						if sc == rc then
							local dx, dy = rx - sx, ry - sy
							local dist = math.sqrt(dx * dx + dy * dy)
							if dist <= (N(spot.r) or 60) then
								-- prefer the opposite end of the last crossing, then a crossing linking back to the previous continent
								local rank = 0
								if resetVisit and lastDockState then
									if lastDockState.crossingIdx == i and lastDockState.side and lastDockState.side ~= side then
										rank = 2
									elseif lastDockState.cont and rc ~= lastDockState.cont then
										local dc = placeContinent(dest)
										if not dc and otherSpot then dc = (W.WorldPos(otherSpot.mapID, otherSpot.x, otherSpot.y)) end
										if dc == lastDockState.cont then rank = 1 end
									end
								end
								if not hitRank or rank > hitRank or (rank == hitRank and dist < hitDist) then
									hitIdx, hitSide, hitDest, hitSpot, hitRank, hitDist = i, side, dest, spot, rank, dist
								end
							end
						end
					end
				end
			end
		end
	end
	if resetVisit and lastDockState then
		local diffCont = lastDockState.cont and rc ~= lastDockState.cont
		local oppEnd = hitIdx and lastDockState.crossingIdx == hitIdx and lastDockState.side and lastDockState.side ~= hitSide
		if hitIdx and (diffCont or oppEnd) then
			recentArrival = {
				crossingIdx = hitIdx,
				side = hitSide,
				fromPlace = hitDest,
				spot = hitSpot,
				at = now,
				leftSpot = false,
			}
		elseif diffCont and not hitIdx then
			recentArrival = nil
		end
	end
	if hitIdx then
		lastDockState = {
			cont = rc,
			crossingIdx = hitIdx,
			side = hitSide,
			dest = hitDest,
			at = now,
		}
	elseif not lastDockState or lastDockState.cont ~= rc then
		lastDockState = { cont = rc, at = now }
	end
end

local function pollDock(token)
	if token ~= dockPollToken or not W.db or W.db.birdTip == false then return end
	local mapID = W.MyPosition()
	local faction = W.Faction and W.Faction() or ""
	if not (mapID and crossingHasMap(mapID, faction)) then return end
	updateArrival(false)
	W.Safe("bird_dock", function()
		Mod.ShowDock()
	end)
	if token == dockPollToken then
		W.After(DOCK_POLL, function() pollDock(token) end)
	end
end

startDockPoll = function()
	dockPollToken = (dockPollToken or 0) + 1
	if not W.db or W.db.birdTip == false then return end
	local token = dockPollToken
	pollDock(token)
end

local function onZoneEvent(resetVisit)
	updateArrival(resetVisit)
	local zk = currentZoneKey()
	if resetVisit or zk ~= dockZoneKey then
		dockZoneKey = zk
		dockShownKeys = {}
	end
	startDockPoll()
end
W.On("ZONE_CHANGED", function() onZoneEvent(false) end)
W.On("ZONE_CHANGED_INDOORS", function() onZoneEvent(false) end)
W.On("ZONE_CHANGED_NEW_AREA", function() onZoneEvent(true) end)
W.On("PLAYER_ENTERING_WORLD", function() onZoneEvent(true) end)
W.Listen("SETTINGS", function(key)
	if key == "birdTip" then startDockPoll() end
end)

local function onHeadingDockChange()
	if not W.db or W.db.birdTip == false then return end
	local mapID = W.MyPosition()
	local faction = W.Faction and W.Faction() or ""
	if mapID and crossingHasMap(mapID, faction) then
		W.Safe("bird_dock", function() Mod.ShowDock() end)
	end
end

---------------------------------------------------------------------------
-- Helper copy box & login nudge card (2.6.3 step 16)
---------------------------------------------------------------------------

local HELPER_URL = "wuber.io/helper"
local HELPER_DELAY = 60
local HELPER_COOLDOWN = 3 * 86400

local copyBox, helperCard, helperShownSession, helperLoginAt, helperWinHooked, helperCopyWinHooked

local function makeCloseBtn(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(22, 22)
	b:RegisterForClicks("LeftButtonUp")
	b.glyph = T.Icon(b, "close", 9, "muted", "ARTWORK")
	b.glyph:SetPoint("CENTER", b, "CENTER")
	T.Press(b)
	safeScript(b, "OnClick", onClick)
	return b
end

local function makeNeverLink(parent, label, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(98, 18)
	b:RegisterForClicks("LeftButtonUp")
	b.label = T.Text(b, "caption", "muted", "RIGHT", "regular")
	b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
	T.Box(b.label, b, { min = 76, pad = 0, grow = false })
	b.label:SetText(label)
	T.Press(b)
	safeScript(b, "OnClick", onClick)
	return b
end

local function buildCopyBox()
	local f = CreateFrame("Frame", "WuberHelperCopyBox", UIParent)
	local boxW = 280
	f:SetSize(boxW, 114)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f.card = T.Card(f, boxW, 114, { colour = { 0.09, 0.08, 0.17, 0.98 }, radius = 14, border = "accent", solid = true })
	f.card:SetAllPoints(f)
	f.title = T.Text(f.card, "body", "white", "LEFT", "bold")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
	f.title:SetWidth(boxW - 44)
	T.Lines(f.title, 1); f.title:SetText(W.L["Get Wuber Helper"])
	f.x = makeCloseBtn(f.card, function() f:Hide() end)
	f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
	T.Tip(f.x, W.L["Close"])
	f.hint = T.Text(f.card, "caption", "muted", "LEFT", "regular")
	f.hint:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
	f.hint:SetWidth(boxW - 28)
	T.Lines(f.hint, 2); f.hint:SetText(W.L["Press Ctrl+C to copy, then paste in your browser."])
	local box = T.Field(f.card, 252, 28, { max = 64, size = "body", get = function() return HELPER_URL end })
	box:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 14)
	box:SetText(HELPER_URL)
	local eb = box.edit
	T.Tip(eb, W.L["Get Wuber Helper"], W.L["Press Ctrl+C to copy, then paste in your browser."])
	eb:SetAutoFocus(false)
	local function selectUrl(self)
		if (S(self:GetText()) or "") ~= HELPER_URL then self:SetText(HELPER_URL) end
		pcall(self.HighlightText, self)
	end
	pcall(eb.HookScript, eb, "OnEditFocusGained", function(self) pcall(selectUrl, self) end)
	pcall(eb.HookScript, eb, "OnMouseUp", function(self) pcall(selectUrl, self) end)
	pcall(eb.HookScript, eb, "OnTextChanged", function(self, userInput)
		if userInput then pcall(selectUrl, self) end
	end)
	safeScript(eb, "OnEscapePressed", function(self)
		pcall(self.ClearFocus, self)
		f:Hide()
	end)
	f.box = box
	f.edit = eb
	local special = rawget(_G, "UISpecialFrames")
	if type(special) == "table" and not (type(W.GamepadUI) == "function" and W.GamepadUI()) then
		local there
		for _, n in ipairs(special) do if n == "WuberHelperCopyBox" then there = true end end
		if not there then table.insert(special, "WuberHelperCopyBox") end
	end
	f:Hide()
	return f
end

function UI.HelperCopyBox() return copyBox end

function UI.HideHelperCopy()
	if copyBox and copyBox:IsShown() then copyBox:Hide() end
end

function UI.ShowHelperCopy()
	copyBox = copyBox or buildCopyBox()
	if not helperCopyWinHooked and UI.state and UI.state.win and type(UI.state.win.HookScript) == "function" then
		helperCopyWinHooked = true
		pcall(UI.state.win.HookScript, UI.state.win, "OnHide", function() UI.HideHelperCopy() end)
	end
	copyBox.edit:SetText(HELPER_URL)
	copyBox:Show()
	pcall(copyBox.edit.SetFocus, copyBox.edit)
	pcall(copyBox.edit.HighlightText, copyBox.edit)
	return copyBox
end

local function inRaidOrInstance()
	if W.InInstance() then return true end
	local isi = rawget(_G, "IsInInstance")
	if type(isi) == "function" then
		local ok, inside, kind = pcall(isi)
		if ok then
			inside, kind = W.Plain(inside), W.Plain(kind)
			if inside == true or kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena" or kind == "scenario" then
				return true
			end
		end
	end
	local fn = rawget(_G, "IsInRaid")
	return type(fn) == "function" and W.Plain(call(fn)) == true
end

local function summonWaiting()
	local SI = rawget(_G, "C_SummonInfo")
	local fn = type(SI) == "table" and SI.GetSummonConfirmTimeLeft or rawget(_G, "GetSummonConfirmTimeLeft")
	return (N(call(fn)) or 0) > 0
end

local function raidSummonActive()
	if type(UI.RaidHere) == "function" and type(call(UI.RaidHere)) == "table" then return true end
	local DR = W.Drive
	return type(DR) == "table" and type(DR.RaidHere) == "function" and type(call(DR.RaidHere)) == "table"
end

local function drivingNow()
	local b = type(W.DriverBeacon) == "function" and call(W.DriverBeacon) or nil
	if type(b) == "table" and not b.only and b.state ~= "off" then return true end
	local DR = W.Drive
	if type(DR) ~= "table" then return false end
	if DR.active == true or DR.open == true then return true end
	if type(DR.IsOpen) == "function" and W.Plain(call(DR.IsOpen)) == true then return true end
	if type(DR.Selling) == "function" and W.Plain(call(DR.Selling)) == true then return true end
	if type(DR.RaidOn) == "function" and W.Plain(call(DR.RaidOn)) == true then return true end
	if type(DR.State) == "function" then
		local st = W.Plain(call(DR.State))
		if st == "open" or st == "busy" or st == "paused" then return true end
	end
	return false
end

local function helperStatusNow()
	return type(W.HelperStatus) == "function" and W.HelperStatus() or "mac"
end

function Mod.HelperCard() return helperCard end

function Mod.HideHelperNudge()
	if helperCard and helperCard:IsShown() then
		A.FadeOut(helperCard, 0.2)
	end
end

local function layoutHelperCard(c, showPrimary)
	local pad = 14
	local pw1, pw2 = 0, 0
	if showPrimary then
		c.primary:Show()
		T.GrowPill(c.primary)
		pw1 = N(call(c.primary.GetWidth, c.primary)) or 76
	else
		c.primary:Hide()
	end
	T.GrowPill(c.notNow)
	pw2 = N(call(c.notNow.GetWidth, c.notNow)) or 76
	local fs = c.never.label
	local lw = N(call(fs.GetStringWidth, fs)) or 98
	if fs.wuberBox then
		lw = math.max(lw, N(call(T.FitWidth, fs, fs.wuberText or "")) or 0)
	end
	lw = math.max(98, math.ceil(lw) + 4)
	c.never:SetSize(lw, 18)
	c.never.label:SetWidth(lw)
	local pillsW = showPrimary and (pw1 + 8 + pw2) or pw2
	local w = math.max(300, pad + pillsW + 14 + lw + pad)
	local stacked = false
	if w > 340 then
		stacked = true
		w = math.max(300, pad + pillsW + pad, pad + lw + pad)
	end
	c.title:SetWidth(w - 44)
	c.body:SetWidth(w - pad * 2)
	local th = N(call(c.body.GetStringHeight, c.body)) or 26
	if th < 26 then th = 26 end
	local h = math.max(122, math.ceil(th) + 84 + (stacked and 22 or 0))
	c:SetSize(w, h)
	c.card:SetSize(w, h)
	if showPrimary then
		c.primary:ClearAllPoints()
		c.primary:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", pad, stacked and 32 or 12)
		c.notNow:ClearAllPoints()
		c.notNow:SetPoint("LEFT", c.primary, "RIGHT", 8, 0)
	else
		c.notNow:ClearAllPoints()
		c.notNow:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", pad, stacked and 32 or 12)
	end
	c.never:ClearAllPoints()
	c.never:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -12, stacked and 8 or 15)
end

local function buildHelperCard()
	local toast = CreateFrame("Frame", "WuberHelperNudgeCard", UIParent)
	toast:SetSize(300, 126)
	toast:SetPoint("TOP", UIParent, "TOP", 0, -18)
	toast:SetFrameStrata("DIALOG")
	toast:SetClampedToScreen(true)
	toast:EnableMouse(true)
	toast.card = T.Card(toast, 290, 126, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
	toast.card:SetAllPoints(toast)
	toast.title = T.Text(toast.card, "body", "white", "LEFT", "bold")
	toast.title:SetPoint("TOPLEFT", toast, "TOPLEFT", 14, -12)
	toast.title:SetText(W.L["Find drivers faster"])
	toast.x = makeCloseBtn(toast.card, function() Mod.HideHelperNudge() end)
	toast.x:SetPoint("TOPRIGHT", toast, "TOPRIGHT", -5, -5)
	T.Tip(toast.x, W.L["Close"], W.L["Hide this card. It can come back after 3 days."]) -- (HELPER_COOLDOWN runs from the show)
	toast.body = T.Text(toast.card, "caption", "muted", "LEFT", "regular")
	toast.body:SetPoint("TOPLEFT", toast.title, "BOTTOMLEFT", 0, -6)
	toast.body:SetWidth(262)
	T.Lines(toast.body, 4)
	toast.primary = T.Pill(toast.card, W.L["Get it"], "primary", 104, 24) -- (its tip follows its words: ShowHelperNudge)
	toast.primary:SetPoint("BOTTOMLEFT", toast, "BOTTOMLEFT", 14, 12)
	toast.notNow = T.Pill(toast.card, W.L["Not now"], "dark", 76, 24)
	toast.notNow:SetPoint("LEFT", toast.primary, "RIGHT", 8, 0)
	safeScript(toast.notNow, "OnClick", function() Mod.HideHelperNudge() end)
	T.Tip(toast.notNow, W.L["Not now"], W.L["Hide this card. It can come back after 3 days."])
	toast.never = makeNeverLink(toast.card, W.L["Don't show again"], function()
		if W.db then W.db.helperNudgeOff = true end
		Mod.HideHelperNudge()
	end)
	toast.never:SetPoint("BOTTOMRIGHT", toast, "BOTTOMRIGHT", -12, 15)
	T.Tip(toast.never, W.L["Don't show again"], W.L["Hide this card. You won't see it again."])
	toast:Hide()
	return toast
end

function Mod.ShowHelperNudge()
	if helperShownSession then return false end
	if not W.db or W.db.tipsOn == false or W.db.helperNudgeOff == true then return false end
	local nowUnix = time()
	if type(W.db.helperNudgeAt) == "number" and nowUnix - W.db.helperNudgeAt < HELPER_COOLDOWN then return false end
	local hs = helperStatusNow()
	if hs ~= "none" and hs ~= "stale" then return false end
	if not helperLoginAt or (GetTime() - helperLoginAt) < HELPER_DELAY then return false end
	if InCombatLockdown() or inRaidOrInstance() or rideActive(KitMod.rideView()) then return false end
	if UI.IsShown and UI.IsShown() then return false end
	if not UI.MayOpen("helperNudge") then return false end
	helperCard = helperCard or buildHelperCard()
	local toast = helperCard
	toast.title:SetText(W.L["Find drivers faster"])
	if hs == "none" then
		toast.body:SetText(W.L["The Wuber Helper finds open drivers on every layer in seconds."])
		toast.primary:SetLabel(W.L["Get it"])
		T.Tip(toast.primary, W.L["Get Wuber Helper"], W.L["Shows the web address so you can copy it."])
		safeScript(toast.primary, "OnClick", function()
			Mod.HideHelperNudge()
			UI.ShowHelperCopy()
		end)
	else
		toast.body:SetText(W.L["Your Wuber Helper isn't updating. Is it running?"])
		toast.primary:SetLabel(W.L["How to fix"])
		T.Tip(toast.primary, W.L["How to fix"], W.L["Shows how to get it running again."])
		safeScript(toast.primary, "OnClick", function()
			toast.body:SetText(W.L["Make sure it is running (look for its icon by your clock), then type /reload."])
			layoutHelperCard(toast, false)
		end)
	end
	layoutHelperCard(toast, true)
	helperShownSession = true
	W.db.helperNudgeAt = nowUnix
	if not helperWinHooked and UI.state and UI.state.win and type(UI.state.win.HookScript) == "function" then
		helperWinHooked = true
		pcall(UI.state.win.HookScript, UI.state.win, "OnShow", function()
			if helperCard and helperCard:IsShown() then helperCard:Hide() end
		end)
	end
	A.FadeIn(toast, 0.2)
	return true
end

W.Listen("MAYOPEN_CLOSED", function()
	if helperCard and helperCard:IsShown() then
		helperCard:Hide()
	end
	UI.HideHelperCopy()
	if Mod.HideNextStop then Mod.HideNextStop(true) end
	if Mod.HideGetHelper then Mod.HideGetHelper(true) end
end)

W.Listen("PAGE", function()
	if helperCard and helperCard:IsShown() and UI.IsShown and UI.IsShown() then
		helperCard:Hide()
	end
	UI.HideHelperCopy()
	if Mod.HideNextStop and UI.IsShown and UI.IsShown() then
		local nc = Mod.NextStopCard and Mod.NextStopCard()
		if nc and nc:IsShown() then Mod.HideNextStop(true) end
	end
	if Mod.HideGetHelper and UI.IsShown and UI.IsShown() then
		local st = UI.state
		if type(st) == "table" and not st.settingsOpen and st.tab == "Ride"
			and (st.screen == "found" or st.screen == "confirm" or st.screen == "finding" or st.screen == "pay" or st.screen == "arrived" or st.screen == "place") then
			Mod.HideGetHelper(true)
		end
	end
end)

W.OnLogin(function()
	helperLoginAt = GetTime()
	W.After(HELPER_DELAY, function()
		local deadline = GetTime() + 600
		local function tryNudge()
			if helperShownSession or UI.Gone("helperNudge") then return end
			if not W.db or W.db.tipsOn == false or W.db.helperNudgeOff == true then return end
			if type(W.db.helperNudgeAt) == "number" and time() - W.db.helperNudgeAt < HELPER_COOLDOWN then return end
			local hs = helperStatusNow()
			if hs ~= "none" and hs ~= "stale" then return end
			if Mod.ShowHelperNudge() then return end
			local left = deadline - GetTime()
			if left <= 0 then return end
			if not UI.MayOpen("helperNudge") then
				UI.WhenMayOpen("helperNudge", tryNudge, { key = "helperNudge", every = 2, max = left })
			else
				W.After(2, tryNudge)
			end
		end
		tryNudge()
	end)
end)

---------------------------------------------------------------------------
-- "Next stop" self-appearing card (2.6.3 step 05d, upgraded 2.9.x)
-- Once per destination per session: at once when the step changes, or, when no driver was open there or the card could not
-- show (a fight, the window open, a cinematic, an instance or battleground, dead or a ghost, riding, driving, a waiting or
-- raid summon, a quiet cooldown), as soon as that clears while the step is still the current one. Nothing polls: driver news,
-- the end of a fight or cinematic, the window closing, a loading screen, living again, drive state changes and a heading
-- change ask again through one timer (never two). Opening the window, dying, combat, driving or a waiting summon takes a
-- card on screen away. Not now silences that destination for the session and starts a 15-minute global quiet cooldown.
-- Finishing a summon starts a 10-minute post-summon quiet cooldown. Clicking Summon me opens the normal booking screen;
-- nothing is booked or sent automatically.
-- Setting (Riding): "Next stop rides" (W.db.nextStop, default on).
---------------------------------------------------------------------------
do
	local NEXT_STOP_COOLDOWN = 300 -- between any two cards (5 min)
	local NEXT_STOP_DISMISS_QUIET = 900 -- global quiet after clicking Not now (15 min)
	local NEXT_STOP_AFTER_SUMMON = 600 -- global quiet after a summon completes (10 min)
	local NEXT_STOP_HOUR = 5 -- cards in any hour (a guide that hops from town to town gave 10 without it)
	local NEXT_STOP_TTL = 60
	local NEXT_STOP_LOGIN = 10 -- a step named this soon after login (or a /reload) is a saved one, never a new step
	local NEXT_STOP_MARK = 600 -- an arrow or pin older than this only marks a spot (as in Net.Heading)
	local NEXT_STOP_SETTLE = 5 -- from an event to the look: gathers bursts, and lets a fight really be over
	local NEXT_STOP_MIN_SAVED = 120 -- must save at least 2 minutes when travel time is known

	local ns = {
		card = nil,
		lastShownAt = -1000,
		quietUntil = -1000,
		lastSummonAt = -1000,
		lastSummonRideId = nil,
		shownAt = {}, -- the times of the last NEXT_STOP_HOUR cards, oldest first
		shownPlaces = {}, -- place key -> when it showed this session (at most once per destination)
		ranOut = {}, -- place -> how often its card ran out unused
		loginAt = nil,
		waiting = false, -- the one timer is running
		dismissed = {},
		lastForYouPlace = nil,
		lastForYouRes = nil,
	}

	local function placeKey(place)
		if type(W.NormPlace) == "function" then
			return W.NormPlace(place)
		end
		return tostring(place or ""):lower()
	end

	local function maxCopper()
		local g = tonumber(W.db and W.db.bookMaxGold)
		if not g or g ~= g then g = 10 end
		g = math.max(1, math.min(20, math.floor(g + 0.5)))
		return g * 10000
	end

	local function openDriverFor(place)
		if not (type(W.Booking) == "table" and W.Booking.ON == true and type(W.Booking.Plan) == "function") then
			return nil
		end
		local plan = call(W.Booking.Plan, place, maxCopper())
		local first = plan and plan.drivers and plan.drivers[1]
		local d = first and (first.driver or first) or nil
		if d and d.state ~= nil and d.state ~= "open" then return nil end
		return d
	end

	local function driverShort(d)
		return S(d.short) or (S(d.name) and W.ShowName(S(d.name), "driver")) or ""
	end

	local function waitText(d)
		local wait = type(UI.SummonWait) == "function" and N(call(UI.SummonWait, d)) or nil
		if not wait or wait ~= wait or wait <= 0 then wait = W.SUMMON_SECS or 30 end
		if wait < 60 then return string.format("~%ds", math.floor(wait + 0.5)) end
		return string.format("~%dm", math.max(1, math.floor(wait / 60 + 0.5)))
	end

	local function repaintNextStopCard(c)
		if not c then return end
		if c.card and c.card.bg and type(c.card.bg.SetColor) == "function" then
			c.card.bg:SetColor("card", 1)
		end
		if c.edge and type(c.edge.SetColor) == "function" then
			c.edge:SetColor("accent", 1)
		end
		if c.icon and type(c.icon.SetVertexColor) == "function" then
			c.icon:SetVertexColor(T.RGB("glow"))
		end
		if c.text and type(c.text.SetTextColor) == "function" then
			c.text:SetTextColor(T.RGB("white"))
		end
		if c.summon and type(c.summon.SetStyle) == "function" then
			c.summon:SetStyle("primary")
		end
		if c.notNow and type(c.notNow.SetStyle) == "function" then
			c.notNow:SetStyle("dark")
		end
	end

	function Mod.NextStopCard()
		return ns.card
	end

	function Mod.HideNextStop(immediate)
		local c = ns.card
		if not c then return end
		c.token = nil
		c.place = nil
		if c:IsShown() then
			if immediate then
				c:Hide()
			else
				A.FadeOut(c, 0.2)
			end
		end
	end

	local function pillNeed(b, minW)
		local fs = b.label
		local h = N(call(b.GetHeight, b)) or 24
		local fit = fs and N(call(T.FitWidth, fs, fs.wuberText or "")) or 0
		return math.max(minW, N(call(b.GetWidth, b)) or 0, math.ceil(fit + h + 4))
	end

	local function layoutNextStopCard(c)
		local left, pad, gap = 34, 12, 8
		local pw1 = pillNeed(c.summon, 124)
		local pw2 = pillNeed(c.notNow, 76)
		c.summon:SetWidth(pw1)
		c.notNow:SetWidth(pw2)
		local w = math.max(240, left + pw1 + gap + pw2 + pad)
		local stacked = false
		if w > 340 then
			stacked = true
			w = math.max(240, left + pw1 + pad, left + pw2 + pad)
		end
		c.text:SetWidth(w - left - pad)
		local th = N(call(c.text.GetStringHeight, c.text)) or 26
		if th < 26 then th = 26 end
		local btnH = stacked and (24 + 6 + 24 + 10) or (24 + 10)
		local h = math.max(82, math.ceil(th) + 10 + 10 + btnH)
		c:SetSize(w, h)
		c.card:SetSize(w, h)
		c.summon:ClearAllPoints()
		c.notNow:ClearAllPoints()
		if stacked then
			c.summon:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", left, 10 + 24 + 6)
			c.notNow:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", left, 10)
		else
			c.summon:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", left, 10)
			c.notNow:SetPoint("LEFT", c.summon, "RIGHT", gap, 0)
		end
		T.GrowPill(c.summon)
		T.GrowPill(c.notNow)
		-- (cards clear) top middle, else the nearest place clear of the big button and its console, as the dock card
		placeTop(c, w, h)
	end

	local function buildNextStopCard()
		local f = CreateFrame("Frame", "WuberNextStopCard", UIParent)
		f:SetSize(260, 88)
		f:SetPoint("TOP", UIParent, "TOP", 0, DOCK_TOP_Y)
		f:SetFrameStrata("HIGH")
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f.card = T.Card(f, 260, 88, { colour = "card", radius = 14, border = "accent", solid = true })
		f.card:SetAllPoints(f)
		f.edge = T.Rounded(f, "accent", (T.CORNER and T.CORNER.radius or 14) + 1, "BACKGROUND", -5, 1)
		f.icon = T.Icon(f.card, "summon", 18, "glow", "ARTWORK")
		f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -10)
		f.text = T.Text(f.card, "caption", "white", "LEFT", "medium")
		f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 34, -10)
		f.text:SetWidth(214)
		T.Lines(f.text, 4)
		f.summon = T.Pill(f.card, W.L["Summon me"], "primary", 136, 24)
		f.summon:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 34, 10)
		safeScript(f.summon, "OnClick", function()
			local place = f.place
			Mod.HideNextStop(true)
			if place and type(UI.Show) == "function" then
				UI.Show("place", place)
			end
		end)
		f.notNow = T.Pill(f.card, W.L["Not now"], "dark", 76, 24)
		f.notNow:SetPoint("LEFT", f.summon, "RIGHT", 8, 0)
		safeScript(f.notNow, "OnClick", function()
			if f.place then
				ns.dismissed[placeKey(f.place)] = true
			end
			ns.quietUntil = math.max(ns.quietUntil, GetTime() + NEXT_STOP_DISMISS_QUIET)
			Mod.HideNextStop()
		end)
		repaintNextStopCard(f)
		f:Hide()
		return f
	end

	-- the first moment another card may show
	local function nextAllowedAt()
		local at = math.max(ns.lastShownAt + NEXT_STOP_COOLDOWN, ns.quietUntil, ns.lastSummonAt + NEXT_STOP_AFTER_SUMMON)
		if #ns.shownAt >= NEXT_STOP_HOUR then at = math.max(at, ns.shownAt[1] + 3600) end
		return at
	end

	local function switchedOff()
		return not W.db or W.db.nextStop == false or UI.Gone("nextStop")
	end

	-- dead, or a ghost on the way back to the body: nobody can be summoned then
	local function dead()
		return call(rawget(_G, "UnitIsDeadOrGhost"), "player") == true
	end

	-- an event that may have cleared the way: look once, a little later (or when the gap is over). One timer at most; what
	-- blocks for longer (a fight, the window, an instance, driving, a waiting summon) arms none, because its end is an event of its own
	local function lookSoon()
		if ns.waiting or switchedOff() or W.InCombat() or InCombatLockdown() or inRaidOrInstance() or dead()
			or drivingNow() or summonWaiting() or raidSummonActive() then return end
		if UI.IsShown and UI.IsShown() then return end
		ns.waiting = true
		W.After(math.max(NEXT_STOP_SETTLE, nextAllowedAt() - GetTime()), function()
			ns.waiting = false
			W.Safe("next_stop", function() Mod.TryNextStop() end)
		end)
	end

	function Mod.TryNextStop(force)
		if not (type(W.Booking) == "table" and W.Booking.ON == true) then return false end
		if W.net and W.net.cantSend then return false end
		local bs = type(W.Booking.State) == "function" and call(W.Booking.State) or nil
		if (bs and bs.active) or rideActive(KitMod.rideView()) then return false end
		if summonWaiting() or raidSummonActive() then return false end
		if not force and drivingNow() then return false end
		if switchedOff() then return false end
		if W.InCombat() or InCombatLockdown() or inRaidOrInstance() or dead() then return false end
		if UI.IsShown and UI.IsShown() then return false end
		if not UI.MayOpen("bird") then return false end
		if (card and card:IsShown()) or (ns.card and ns.card:IsShown()) then return false end
		local nowT = GetTime()
		if not force then
			if not ns.loginAt or nowT < nextAllowedAt() then return false end
		end
		if not (type(W.Heading) == "table" and type(W.Heading.Best) == "function") then return false end
		local entry = call(W.Heading.Best, openDriverFor, true) -- (2.9.5) true: a pin the player put on the map is no ask for a ride
		if type(entry) ~= "table" or not S(entry.place) then return false end
		if not force and type(W.TravelSaved) == "function" then
			local saved = N(call(W.TravelSaved, entry.place))
			if saved and saved < NEXT_STOP_MIN_SAVED then return false end
		end
		if not force then
			if nowT - ns.loginAt < NEXT_STOP_LOGIN then return false end
			if type(entry.since) ~= "number" or entry.since ~= entry.since then return false end
			if entry.since - ns.loginAt < NEXT_STOP_LOGIN then return false end
			if entry.mark and nowT - entry.since > NEXT_STOP_MARK then return false end
		end
		local pk = placeKey(entry.place)
		if not force then
			if ns.dismissed[pk] or ns.shownPlaces[pk] then return false end
		end
		local d = openDriverFor(entry.place)
		if not d then return false end

		local c = ns.card or buildNextStopCard()
		ns.card = c
		c.place = entry.place
		c.text:SetText(W.Lf("Next stop %s? %s · %s · %s", W.PlaceLabel(entry.place) or entry.place, driverShort(d), money(d.price), waitText(d)))
		repaintNextStopCard(c)
		layoutNextStopCard(c)
		ns.lastShownAt = nowT
		ns.shownPlaces[pk] = nowT
		ns.shownAt[#ns.shownAt + 1] = nowT
		if #ns.shownAt > NEXT_STOP_HOUR then table.remove(ns.shownAt, 1) end
		A.FadeIn(c, 0.2)
		local token = {}
		c.token = token
		-- (cards clear) the driver dragged the big button onto the card, or a toast came over it: as the dock card, once a second
		local function watch()
			if c.token ~= token then return end
			if coveredByBig(c) then layoutNextStopCard(c) end
			liftOverToasts(c)
			W.After(CHECK, watch)
		end
		W.After(CHECK, watch)
		W.After(NEXT_STOP_TTL, function()
			if c.token == token then
				ns.ranOut[pk] = (ns.ranOut[pk] or 0) + 1
				Mod.HideNextStop()
			end
		end)
		return true
	end

	W.OnLogin(function()
		ns.loginAt = GetTime()
		if type(W.Heading) == "table" and type(W.Heading.OnChange) == "function" then
			W.Heading.OnChange(function()
				W.Safe("bird_dock", onHeadingDockChange)
				W.Safe("next_stop", function()
					if not Mod.TryNextStop() then lookSoon() end
				end)
			end)
		end
		local win = UI.state and UI.state.win
		if win and type(win.HookScript) == "function" then
			pcall(win.HookScript, win, "OnHide", function() W.Safe("next_stop", lookSoon) end)
			-- never over the open window, whatever page it opens on (PAGE is only sent when the page changes)
			pcall(win.HookScript, win, "OnShow", function() W.Safe("next_stop", Mod.HideNextStop, true) end)
		end
		-- the readers' first look, so the step saved from last time is known as old and the next one as new
		lookSoon()
	end)
	W.Listen("DRIVERS", lookSoon)
	W.Listen("THEME", function()
		if ns.card then repaintNextStopCard(ns.card) end
	end)
	W.Listen("SETTINGS", function(key)
		if key ~= "nextStop" then return end
		if switchedOff() then Mod.HideNextStop() else lookSoon() end
	end)
	W.Listen("DRIVE_MODE", function()
		if drivingNow() then Mod.HideNextStop(true) else lookSoon() end
	end)
	W.Listen("DRIVE_STATE", function()
		if drivingNow() then Mod.HideNextStop(true) end
	end)
	for _, ev in ipairs({ "PLAYER_REGEN_ENABLED", "CINEMATIC_STOP", "PLAYER_ENTERING_WORLD" }) do
		W.On(ev, lookSoon)
	end
	W.On("PLAYER_DEAD", function() Mod.HideNextStop(true) end)
	W.On("PLAYER_REGEN_DISABLED", function() Mod.HideNextStop(true) end)
	W.On("CONFIRM_SUMMON", function() Mod.HideNextStop(true) end)
	-- alive again (a released ghost sends PLAYER_ALIVE too: still dead, no look). A moment later, when the game's answer is sure
	for _, ev in ipairs({ "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
		W.On(ev, function() W.After(1, lookSoon) end)
	end

	if type(W.ForYou) == "function" then
		local origForYou = W.ForYou
		W.ForYou = function(...)
			local res = origForYou(...)
			if not W.InCombat() and type(res) == "table" and res ~= ns.lastForYouRes then
				ns.lastForYouRes = res
				local nextPlace = nil
				for i = 1, #res do
					local it = res[i]
					if type(it) == "table" and (it.kind == "next" or (it.kind == "handin" and it.next == true)) then
						nextPlace = S(it.place)
						break
					end
				end
				if nextPlace ~= ns.lastForYouPlace then
					ns.lastForYouPlace = nextPlace
					if nextPlace then
						W.Safe("next_stop_fy", function() Mod.TryNextStop() end)
					end
				end
			end
			return res
		end
	end

	W.Listen("RIDE", function(r)
		local rv = type(r) == "table" and r or KitMod.rideView()
		if type(rv) == "table" and (rv.state == "arrived" or rv.state == "paying" or rv.state == "done") then
			local rid = rv.id or rv
			if rid ~= ns.lastSummonRideId then
				ns.lastSummonRideId = rid
				ns.lastSummonAt = GetTime()
			end
			Mod.HideNextStop(true)
			return
		end
		local c = ns.card
		if not (c and c:IsShown()) then return end
		local bs = type(W.Booking) == "table" and type(W.Booking.State) == "function" and call(W.Booking.State) or nil
		if (bs and bs.active) or rideActive(rv) then
			Mod.HideNextStop(true)
			if bs and bs.active and type(UI.Show) == "function" then
				UI.Show("finding")
			end
		end
	end)
end

---------------------------------------------------------------------------
-- The Mage tip (2.7.7): a gentle card for a Mage who can conjure water or food (knows a Conjure spell), has not signed up as
-- a courier and has Wuber Eats on: "You're a Mage. Riders need your food and water." with Set it up (the Wuber window on the
-- Mage console, Eats.OpenMage; it ends the tip for good on that character), How it works (the guide's short address in a copy
-- box, wuber.io/mage) and the x. About MAGE_TIP_DELAY after entering the world, once a session at most, only when nothing else
-- is going on: no fight, instance or raid, no ride, booking, waiting summon, flight or Eats order, the Wuber window shut and no
-- other Wuber card up (UI.MayOpen "mageTip": last in line, and the quiet rules). Again only MAGE_TIP_AGAIN after it last
-- showed, MAGE_TIP_MAX times in all: each showing counts (the x is one time). A fight, the window, another card or a
-- cinematic takes it away. Placed as the Next stop card (placeTop: clear of the big round button, above a toast).
-- Saved (this character, W.Char().mageTip): n (times shown), at (time() it last showed), done (Set it up).
-- Setting: "Mage tip" under Wuber Eats (W.db.mageTip, default on). Nothing is sent: no whisper, chat line or sound.
---------------------------------------------------------------------------
do
	local MAGE_URL = "wuber.io/mage"
	local MAGE_TIP_DELAY = 120 -- about two minutes after entering the world
	local MAGE_TIP_AGAIN = 7 * 86400
	local MAGE_TIP_MAX = 3
	local MAGE_TIP_LOOK = 5 -- seconds between looks while something else is going on
	local MAGE_TIP_WINDOW = 1800 -- the looks stop this long after the first one (the next session tries again)
	-- a "no" that lasts the session: no more looks
	local FOR_GOOD = { ["not a Mage"] = true, ["set up"] = true, ["shown enough"] = true, ["shown this week"] = true, ["this session"] = true }

	local mt = { card = nil, shownSession = false, loginAt = nil, hooked = false }

	local function up(f) return type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true end

	local function charData()
		local okC, c = pcall(W.Char)
		return okC and type(c) == "table" and c or nil
	end

	-- the other Wuber cards that appear by themselves: UI.SELF_CARDS is the one list (Eats offer, Tip card and the rest too)
	local function otherCardUp()
		if type(UI.OtherCardUp) == "function" then return UI.OtherCardUp("WuberMageTipCard") end
		if up(card) then return "bird" end -- the flight map and dock card
		return nil
	end

	-- (shared summonWaiting helper lives above)

	-- the Mage delivers already, or an order is on the go (bought or offered)
	local function eatsBusy(Eats)
		if type(Eats.Delivering) == "function" and call(Eats.Delivering) == true then return true end
		local o = type(Eats.MyOrder) == "function" and call(Eats.MyOrder) or nil
		if type(o) == "table" and (o.state == "waiting" or o.state == "accepted") then return true end
		local offers = type(Eats.Offers) == "function" and call(Eats.Offers) or nil
		return type(offers) == "table" and next(offers) ~= nil
	end

	-- Mod.MageTipWhy(force) -> nil when the tip may show now, else the first rule that says no (force: no wait after login)
	function Mod.MageTipWhy(force)
		if not W.db or W.db.mageTip == false then return "setting" end
		local Eats = W.Eats
		if type(Eats) ~= "table" or type(Eats.IsOn) ~= "function" or call(Eats.IsOn) ~= true then return "eats off" end
		if call(Eats.IsMage) ~= true then return "not a Mage" end
		if call(Eats.SignedUp) == true then return "signed up" end
		if (N(call(Eats.CanMake, "water", true)) or 0) <= 0 and (N(call(Eats.CanMake, "food", true)) or 0) <= 0 then return "no Conjure spell" end
		local c = charData()
		if not c then return "no character" end
		local t = type(c.mageTip) == "table" and c.mageTip or {}
		if t.done then return "set up" end
		if (N(t.n) or 0) >= MAGE_TIP_MAX then return "shown enough" end
		if type(t.at) == "number" and time() - t.at < MAGE_TIP_AGAIN then return "shown this week" end
		if mt.shownSession then return "this session" end
		if not force and (not mt.loginAt or GetTime() - mt.loginAt < MAGE_TIP_DELAY) then return "login" end
		if W.InCombat() or InCombatLockdown() then return "combat" end
		if inRaidOrInstance() then return "instance" end
		if rideActive(KitMod.rideView()) then return "ride" end
		local bs = type(W.Booking) == "table" and call(W.Booking.State) or nil
		if type(bs) == "table" and bs.active then return "booking" end
		if summonWaiting() then return "summon" end
		if W.Plain(call(rawget(_G, "UnitOnTaxi"), "player")) == true then return "flight" end
		if eatsBusy(Eats) then return "order" end
		if UI.IsShown and UI.IsShown() then return "window" end
		if otherCardUp() then return "card" end
		local may, why = UI.MayOpen("mageTip")
		if not may then return why or "wait" end
		return nil
	end

	-- sizes the card from its real contents (the words wrap, the pills grow); returns width, height
	-- (2.8.0) one point, the old ones cleared first
	local function anchor(f, ...)
		f:ClearAllPoints()
		f:SetPoint(...)
	end

	local function layoutMageTip(c)
		local pad, gap = 14, 8
		local w = 300
		T.GrowPill(c.setUp)
		local pw1 = N(call(c.setUp.GetWidth, c.setUp)) or 96
		local pw2 = 0
		if c.how:IsShown() then
			T.GrowPill(c.how)
			pw2 = N(call(c.how.GetWidth, c.how)) or 96
		end
		local rowW = pw1 + (pw2 > 0 and (gap + pw2) or 0)
		local stacked = false
		if pad + rowW + pad > w then
			if pad + rowW + pad <= 360 then w = pad + rowW + pad else stacked = true end
		end
		w = math.max(w, pad + pw1 + pad, pad + pw2 + pad)
		c:SetWidth(w)
		c.card:SetWidth(w)
		-- every line wraps (T.Para, as the Eats card) and the card grows to hold it
		local function para(fs, width, text)
			fs:SetWidth(width)
			fs.paraW = width
			return N(fs:SetPara(text)) or 14
		end
		local y = 12
		-- (2.8.0) the Wuber Eats row with the gnome's head at the top (the maintainer: "make sure it's got the Wuber Eats branding on it")
		if c.brandRow then
			anchor(c.brandRow, "TOPLEFT", c, "TOPLEFT", pad, -y)
			c.brandRow:Show()
			y = y + 18 + 8
		end
		-- (2.8.0) the picture at the left (56 px), title and line beside it; the copy box and buttons stay full width
		local x, picTop = pad, y
		if c.pic then
			anchor(c.pic, "TOPLEFT", c, "TOPLEFT", pad, -y)
			c.pic:Show()
			x = pad + 56 + 10
		end
		local th = para(c.title, w - x - 34, c.words.title) -- (room for the x)
		anchor(c.title, "TOPLEFT", c, "TOPLEFT", x, -y)
		y = y + th + 4
		local lh = para(c.line, w - x - pad, c.words.line)
		anchor(c.line, "TOPLEFT", c, "TOPLEFT", x, -y)
		y = y + lh + 10
		if c.pic then y = math.max(y, picTop + 56 + 10) end
		if c.howOpen then
			local gh = para(c.guide, w - pad * 2, c.words.guide)
			c.guide:Show()
			anchor(c.guide, "TOPLEFT", c, "TOPLEFT", pad, -y)
			y = y + gh + 6
			c.box:SetWidth(w - pad * 2)
			anchor(c.box, "TOPLEFT", c, "TOPLEFT", pad, -y)
			c.box:Show()
			y = y + 28 + 10
		else
			c.guide:Hide()
			c.box:Hide()
		end
		anchor(c.setUp, "TOPLEFT", c, "TOPLEFT", pad, -y)
		if c.how:IsShown() then
			c.how:ClearAllPoints()
			if stacked then
				y = y + 24 + 6
				c.how:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
			else
				c.how:SetPoint("LEFT", c.setUp, "RIGHT", gap, 0)
			end
		end
		y = y + 24 + 12
		c:SetSize(w, y)
		c.card:SetSize(w, y)
		return w, y
	end

	local function buildMageTip()
		local f = CreateFrame("Frame", "WuberMageTipCard", UIParent)
		f:SetSize(300, 120)
		f:SetPoint("TOP", UIParent, "TOP", 0, DOCK_TOP_Y)
		f:SetFrameStrata("HIGH")
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f.card = T.Card(f, 300, 120, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
		f.card:SetAllPoints(f)
		-- (2.8.0) "Wuber Eats" with the gnome courier's head (UI.Eats.Card's Eats.Brand; none when Eats is not loaded)
		local Eats = W.Eats
		if type(Eats) == "table" and type(Eats.Brand) == "function" then
			local ok, row = pcall(Eats.Brand, f.card, 18)
			if ok and type(row) == "table" then f.brandRow = row end
		end
		-- (2.8.0) the painted Mage picture at the left of the title and line (none when Eats is not loaded)
		if type(Eats) == "table" and type(Eats.Picture) == "function" then
			local ok, pic = pcall(Eats.Picture, f.card, 56, "magetip")
			if ok and type(pic) == "table" then f.pic = pic end
		end
		f.title = T.Para(f.card, "body", "white", 252, "bold") -- drawn by a T.Para line (wraps; the card grows)
		f.line = T.Para(f.card, "sub", "muted", 272) -- drawn by a T.Para line (wraps; the card grows)
		f.guide = T.Para(f.card, "sub", "white", 272, "medium") -- drawn by a T.Para line (wraps; the card grows)
		f.x = makeCloseBtn(f.card, function() Mod.HideMageTip() end)
		f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
		T.Tip(f.x, W.L["Close"])
		f.setUp = T.Pill(f.card, W.L["Set it up"], "primary", 96, 24)
		safeScript(f.setUp, "OnClick", function() Mod.MageTipSetUp() end)
		f.how = T.Pill(f.card, W.L["How it works"], "dark", 96, 24)
		safeScript(f.how, "OnClick", function() Mod.MageTipHow() end)
		-- the address to copy, as the Helper's copy box: always the whole address, selected for Ctrl+C
		local box = T.Field(f.card, 272, 28, { max = 64, size = "body", get = function() return MAGE_URL end })
		local eb = box.edit
		eb:SetAutoFocus(false)
		local function selectUrl(self)
			if (S(self:GetText()) or "") ~= MAGE_URL then self:SetText(MAGE_URL) end
			pcall(self.HighlightText, self)
		end
		pcall(eb.HookScript, eb, "OnEditFocusGained", function(self) pcall(selectUrl, self) end)
		pcall(eb.HookScript, eb, "OnMouseUp", function(self) pcall(selectUrl, self) end)
		pcall(eb.HookScript, eb, "OnTextChanged", function(self, userInput)
			if userInput then pcall(selectUrl, self) end
		end)
		safeScript(eb, "OnEscapePressed", function(self) pcall(self.ClearFocus, self) end)
		T.Tip(box, W.L["Press Ctrl+C to copy, then paste in your browser."])
		f.box, f.edit = box, eb
		box:Hide()
		f:Hide()
		return f
	end

	function Mod.MageTipCard() return mt.card end

	function Mod.HideMageTip(immediate)
		local c = mt.card
		if not c then return end
		c.token = nil
		pcall(c.edit.ClearFocus, c.edit)
		if c:IsShown() then
			if immediate then c:Hide() else A.FadeOut(c, 0.2) end
		end
	end

	-- Set it up: the tip has done its job on this character; the Wuber window opens on the Mage console
	function Mod.MageTipSetUp()
		local c = charData()
		if c then
			local t = type(c.mageTip) == "table" and c.mageTip or {}
			t.done = true
			c.mageTip = t
		end
		Mod.HideMageTip(true)
		if UI.Toggle and not (UI.IsShown and UI.IsShown()) then UI.Toggle(true) end
		local Eats = W.Eats
		if type(Eats) == "table" then call(Eats.OpenMage) end
	end

	-- How it works: the guide line and its address to copy; the card stays
	function Mod.MageTipHow()
		local c = mt.card
		if not (c and c:IsShown()) then return end
		c.howOpen = true
		c.how:Hide()
		c.edit:SetText(MAGE_URL)
		placeTop(c, layoutMageTip(c))
		pcall(c.edit.SetFocus, c.edit)
		pcall(c.edit.HighlightText, c.edit)
	end

	function Mod.TryMageTip(force)
		if Mod.MageTipWhy(force) then return false end
		local c = mt.card or buildMageTip()
		mt.card = c
		c.words = { title = W.L["You're a Mage. Riders need your food and water."], -- drawn by a T.Para line (wraps; the card grows)
			line = W.L["Deliver it with Wuber Eats: riders order from you, and you set your own fee."], -- drawn by a T.Para line (wraps; the card grows)
			guide = W.L["Watch the 3-minute guide: wuber.io/mage"] } -- drawn by a T.Para line (wraps; the card grows)
		c.howOpen = false
		c.how:Show()
		c.edit:SetText(MAGE_URL)
		placeTop(c, layoutMageTip(c))
		mt.shownSession = true
		local data = charData()
		local t = type(data.mageTip) == "table" and data.mageTip or {}
		t.n = (N(t.n) or 0) + 1
		t.at = time()
		data.mageTip = t
		A.FadeIn(c, 0.2)
		local token = {}
		c.token = token
		-- once a second: the window, another card or a fight takes it away; the big button dragged onto it moves it; a toast
		-- over it puts it on top
		local function watch()
			if c.token ~= token or not c:IsShown() then return end
			if (UI.IsShown and UI.IsShown()) or otherCardUp() or W.InCombat() or inRaidOrInstance() then
				Mod.HideMageTip(true)
				return
			end
			if coveredByBig(c) then placeTop(c, layoutMageTip(c)) end
			liftOverToasts(c)
			W.After(CHECK, watch)
		end
		W.After(CHECK, watch)
		return true
	end

	W.OnLogin(function()
		mt.loginAt = GetTime()
		local win = UI.state and UI.state.win
		if win and type(win.HookScript) == "function" and not mt.hooked then
			mt.hooked = true
			pcall(win.HookScript, win, "OnShow", function() W.Safe("mage_tip", Mod.HideMageTip, true) end)
		end
		W.After(MAGE_TIP_DELAY, function()
			local deadline = GetTime() + MAGE_TIP_WINDOW
			local function look()
				if mt.shownSession then return end
				local why = Mod.MageTipWhy()
				if not why then
					W.Safe("mage_tip", Mod.TryMageTip)
					return
				end
				if FOR_GOOD[why] or GetTime() >= deadline then return end
				W.After(MAGE_TIP_LOOK, look)
			end
			look()
		end)
	end)
	W.Listen("MAYOPEN_CLOSED", function() Mod.HideMageTip(true) end)
	W.Listen("PAGE", function()
		if UI.IsShown and UI.IsShown() then Mod.HideMageTip(true) end
	end)
	W.Listen("SETTINGS", function(key)
		if key == "mageTip" and W.db and W.db.mageTip == false then Mod.HideMageTip(true) end
	end)
end

---------------------------------------------------------------------------
-- (2.8.2) "Which server type are you on?": the question
-- The game names no realm on WoW Forever, and Wuber knows a server's realm type from the player's pick, its memory, the
-- founders' servers or the Wuber Helper's servers table (Core.Base W.Ruleset).
-- Only when none of those knows it, the first time it matters (the player opens Wuber's window, REALM_ASK_DELAY s or
-- more after login, so other players had time to say it, and lists no driver, or the Helper's list cannot be picked
-- without the type), this card asks once per server (account-wide, W.db.realmAsked[server id]: never again there,
-- also after Not now), until it is known: a tap on the region and one on the type, in either order, set it for this server
-- (W.SetRuleset, as Settings' Realm type does). Not now or the x close it for the session. Beside the window, never
-- over it; a fight, a cinematic or an instance takes it away, unseen, and it asks again when the window next opens.
-- (2.9.9) What 3 or more other players here say, and more than twice as many as say anything else ("peers", Net.Beacons
-- W.HeardRealmClaim), is a suggestion: the card opens with that region lit and that type marked, and the player answers it.
-- What fewer say lights nothing; nor does Wuber pick a region of its own. With a region lit one tap on the type is the answer.
-- (2.9.6) The type of the Helper's one list ("helperlist") is the weakest guess: the list may be for another character. Then
-- it is asked too, also with drivers listed (VIG proofs, the channel's memory and the right Helper list hang on the answer),
-- once per character (W.Char().realmAsked). Never while a ride runs, the player's own or one they give.
-- (2.9.8) And once more, also in the same session, when others on this server say another type than the player tapped
-- (W.RulesetDoubt; W.Char().realmDoubt keeps the type they said when it was asked): theirs is marked. The same tap again stands.
---------------------------------------------------------------------------
do
	local REALM_ASK_DELAY = 60
	local REALM_TYPES = { { id = "PvE", label = "PvE" }, { id = "PvP", label = "PvP" }, { id = "RP", label = "RP" },
		{ id = "RPPvP", label = "RP-PvP" }, { id = "HC", label = "Hardcore" } }
	local ra = { card = nil, shownSession = false, loginAt = nil, wanted = false, hooked = false, region = nil, typ = nil } -- region: lit or tapped; typ: tapped while no region was

	-- the realm type, whether it is worth asking about (only the type of the Helper's one list, a guess, or in doubt), and
	-- whether it is only other players' word
	local function doubtNow() return type(W.RulesetDoubt) == "function" and call(W.RulesetDoubt) or nil end
	local function rulesetNow()
		local rs = type(W.Ruleset) == "function" and call(W.Ruleset) or nil
		local from = rs ~= nil and type(W.RulesetSource) == "function" and call(W.RulesetSource) or nil
		return rs, rs ~= nil and (from == "helperlist" or doubtNow() ~= nil), from == "peers"
	end
	local function settled()
		local rs, weak, said = rulesetNow()
		return rs ~= nil and not weak and not said
	end

	-- a ride runs: my own, or a rider I serve (or one who asks)
	local function rideNow()
		if type(W.RideActive) == "function" and call(W.RideActive) == true then return true end
		local DR = W.Drive
		if type(DR) == "table" and type(DR.Busy) == "function" and call(DR.Busy) == true then return true end
		return type(W.incoming) == "table" and #W.incoming > 0
	end

	-- once per server: W.db.realmAsked[server id] = true once the card was shown there (a fight or a loading screen that
	-- put it away unanswered clears it: asked again when the window next opens)
	local function serverNow()
		local id = type(W.ServerId) == "function" and call(W.ServerId) or nil
		return type(id) == "number" and id or nil
	end
	local function askedHere()
		local id, db = serverNow(), W.db
		local _, weak = rulesetNow()
		local doubt = doubtNow()
		if doubt then return type(db) == "table" and W.Char().realmDoubt == doubt end
		if weak then return type(db) == "table" and W.Char().realmAsked == (id or 0) end
		return id ~= nil and type(db) == "table" and type(db.realmAsked) == "table" and db.realmAsked[id] == true
	end
	local function markAsked(on)
		local id, db = serverNow(), W.db
		if type(db) ~= "table" then return end
		local doubt = doubtNow()
		if doubt then W.Char().realmDoubt = on and doubt or nil return end
		W.Char().realmAsked = on and (id or 0) or nil
		if not id then return end
		if type(db.realmAsked) ~= "table" then db.realmAsked = {} end
		db.realmAsked[id] = on and true or nil
	end

	-- the region to light first: the guess's (rulesetNow), or none; and the type to mark, when enough players here said it
	local function guessRegion()
		local doubt = doubtNow()
		if doubt then return doubt:match("^(%u%u)%-(%a+)$") end
		local rs, _, said = rulesetNow()
		local reg, typ = (rs or ""):match("^(%u%u)%-(%a+)$")
		return reg, said and typ or nil
	end

	-- it matters now: nobody is listed (the right starter names and saved drivers need the type), or the Helper's list cannot
	-- be picked without it (W.HelperStatus "elsewhere"), or it was picked by the weakest guess
	local function mattersNow()
		if select(2, rulesetNow()) then return true end
		if type(W.HelperStatus) == "function" and call(W.HelperStatus) == "elsewhere" then return true end
		local list = type(W.DriversSorted) == "function" and call(W.DriversSorted) or nil
		return type(list) ~= "table" or #list == 0
	end

	-- Mod.RealmAskWhy(force) -> nil when the question may show now, else the first rule that says no (force: no login wait,
	-- no window needed)
	function Mod.RealmAskWhy(force)
		if settled() then return "known" end
		if not W.db then return "no db" end
		if ra.shownSession then return "this session" end
		if askedHere() then return "asked here" end
		if not force and (not ra.loginAt or GetTime() - ra.loginAt < REALM_ASK_DELAY) then return "login" end
		if not force and not ra.wanted then return "not needed yet" end
		if not force and not mattersNow() then return "drivers listed" end
		if W.InCombat() or InCombatLockdown() then return "combat" end
		if inRaidOrInstance() then return "instance" end
		if rideNow() then return "ride" end
		local may, why = UI.MayOpen("realmAsk")
		if not may then return why or "wait" end
		return nil
	end

	-- one point, the old ones cleared first
	local function pin(f, ...)
		f:ClearAllPoints()
		f:SetPoint(...)
	end

	local function layoutRealmAsk(c)
		local pad, gap, w = 14, 6, 312
		local y = 12
		local th = N(c.title:SetPara(c.words.title)) or 16
		pin(c.title, "TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + th + 4
		local lh = N(c.line:SetPara(c.words.line)) or 14
		pin(c.line, "TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + lh + 10
		pin(c.region, "TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + 28 + 8
		local cols, btnH = 3, 26
		local btnW = math.floor((w - pad * 2 - gap * (cols - 1)) / cols)
		for i, t in ipairs(REALM_TYPES) do
			local b = c.types[t.id]
			local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
			b:SetWidth(btnW)
			pin(b, "TOPLEFT", c, "TOPLEFT", pad + col * (btnW + gap), -(y + row * (btnH + gap)))
		end
		-- (Not now in the free sixth place of the grid)
		c.notNow:SetWidth(btnW)
		pin(c.notNow, "TOPLEFT", c, "TOPLEFT", pad + 2 * (btnW + gap), -(y + btnH + gap))
		y = y + 2 * btnH + gap + 12
		c:SetSize(w, y)
		c.card:SetSize(w, y)
		return w, y
	end

	-- beside the window (its left side, else its right), never over it: the question is about the list in it; a side under
	-- the big round button or its console (coveredByBig) is skipped; with no free side, at the top middle as the other cards
	-- (UI.PlaceCardTop: clear of the big button, drawn above the window)
	local function placeRealmAsk(c, cw, ch)
		local win = UI.state and UI.state.win
		if win and UI.IsShown and UI.IsShown() then
			local l, r = N(call(win.GetLeft, win)), N(call(win.GetRight, win))
			local sw = N(call(UIParent.GetWidth, UIParent)) or 0
			local sides = {}
			if l and l - 12 - cw >= 0 then sides[#sides + 1] = { "TOPRIGHT", "TOPLEFT", -12 } end
			if r and sw > 0 and r + 12 + cw <= sw then sides[#sides + 1] = { "TOPLEFT", "TOPRIGHT", 12 } end
			for _, sd in ipairs(sides) do
				pin(c, sd[1], win, sd[2], sd[3], 0)
				if not coveredByBig(c) then
					c:SetFrameStrata(S(call(win.GetFrameStrata, win)) or "HIGH")
					c:SetFrameLevel((N(call(win.GetFrameLevel, win)) or 1) + 20)
					return
				end
			end
		end
		UI.PlaceCardTop(c, cw, ch)
	end

	local function markGuess(c, typ)
		for id, b in pairs(c.types) do
			b.markColour = id == typ and "accent" or "raised"
			if b.fill and b.fill.SetColor then b.fill:SetColor(b.markColour) end
		end
	end

	function Mod.RealmAskCard() return ra.card end

	function Mod.HideRealmAsk(immediate)
		local c = ra.card
		if not (c and c:IsShown()) then return end
		c.token = nil
		if immediate then c:Hide() else A.FadeOut(c, 0.2) end
	end

	-- A tap on a type: this server's realm type (W.SetRuleset: remembered for the server, never asked again there). With no
	-- region lit yet the type is marked and waits for the tap on one.
	function Mod.RealmAskPick(id)
		if not ra.region then
			ra.typ = id
			if ra.card then markGuess(ra.card, id) end
			return false
		end
		local rs = ra.region .. "-" .. tostring(id)
		local ok = type(W.SetRuleset) == "function" and call(W.SetRuleset, rs) == true
		Mod.HideRealmAsk(true)
		return ok
	end

	local function buildRealmAsk()
		local f = CreateFrame("Frame", "WuberRealmAskCard", UIParent)
		f:SetSize(312, 180)
		f:SetPoint("TOP", UIParent, "TOP", 0, DOCK_TOP_Y)
		f:SetFrameStrata("HIGH")
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f.card = T.Card(f, 312, 180, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
		f.card:SetAllPoints(f)
		f.title = T.Para(f.card, "body", "white", 312 - 28 - 24, "bold") -- drawn by a T.Para line (wraps; the card grows)
		f.line = T.Para(f.card, "sub", "muted", 312 - 28) -- drawn by a T.Para line (wraps; the card grows)
		f.x = makeCloseBtn(f.card, function() Mod.HideRealmAsk() end)
		f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
		T.Tip(f.x, W.L["Close"])
		f.region = T.Segmented(f.card, { { value = "EU", label = W.L["EU"] }, { value = "US", label = W.L["US"] } }, ra.region,
			function(v)
				ra.region = v == "US" and "US" or "EU"
				if ra.typ then Mod.RealmAskPick(ra.typ) end
			end, 312 - 28, 28)
		f.types = {}
		for _, t in ipairs(REALM_TYPES) do
			local b = T.Pill(f.card, W.L[t.label], "dark", 88, 26)
			b.fill:SetColor("raised")
			b:HookScript("OnLeave", function(self) self.fill:SetColor(self.markColour or "raised") end)
			local id = t.id
			safeScript(b, "OnClick", function() Mod.RealmAskPick(id) end)
			f.types[id] = b
		end
		f.notNow = T.Pill(f.card, W.L["Not now"], "ghost", 88, 26)
		safeScript(f.notNow, "OnClick", function() Mod.HideRealmAsk() end)
		f:Hide()
		return f
	end

	function Mod.TryRealmAsk(force)
		if Mod.RealmAskWhy(force) then return false end
		local c = ra.card or buildRealmAsk()
		ra.card = c
		local typ
		ra.region, typ = guessRegion()
		ra.typ = nil
		if c.region.SetValue then c.region:SetValue(ra.region, true) end
		markGuess(c, typ)
		c.words = { title = W.L["Which server type are you on?"], -- drawn by a T.Para line (wraps; the card grows)
			line = W.L["The game doesn't say on this server. Tap yours and Wuber remembers it here."] } -- drawn by a T.Para line (wraps; the card grows)
		placeRealmAsk(c, layoutRealmAsk(c))		ra.shownSession = true
		markAsked(true)
		A.FadeIn(c, 0.2)
		-- (no timer watches it: a type picked in Settings or known from the Helper fires SETTINGS "ruleset", a fight or a
		-- cinematic MAYOPEN_CLOSED, a loading screen PLAYER_ENTERING_WORLD: each takes it away)
		return true
	end

	-- the moment it matters: the window opens (now, or once the login wait is over while it is still open; after the
	-- first-open guide or another card in front of it has gone)
	local function wanted()
		ra.wanted = true
		if ra.shownSession or askedHere() or settled() then return end
		local wait = ra.loginAt and (REALM_ASK_DELAY - (GetTime() - ra.loginAt)) or REALM_ASK_DELAY
		if wait > 0 then
			W.After(wait + 0.5, function()
				if UI.IsShown and UI.IsShown() then W.Safe("realm ask", wanted) end
			end)
			return
		end
		if not Mod.TryRealmAsk() and not ra.shownSession then
			UI.WhenMayOpen("realmAsk", function()
				if UI.IsShown and UI.IsShown() then W.Safe("realm ask", Mod.TryRealmAsk) end
			end, { key = "realmAsk", every = 2, max = 600 })
		end
	end
	Mod.RealmAskWanted = wanted -- (tests)

	W.OnLogin(function()
		ra.loginAt = GetTime()
		local win = UI.state and UI.state.win
		if win and type(win.HookScript) == "function" and not ra.hooked then
			ra.hooked = true
			pcall(win.HookScript, win, "OnShow", function() W.Safe("realm ask", wanted) end)
		end
	end)
	W.Listen("MAYOPEN_CLOSED", function()
		local c = ra.card
		if c and c:IsShown() then
			Mod.HideRealmAsk(true)
			ra.shownSession = false -- (put away unseen: asked again when the window next opens)
			markAsked(false)
		end
	end)
	W.Listen("SETTINGS", function(key)
		if key ~= "ruleset" then return end
		if settled() then Mod.HideRealmAsk(true) return end
		if not doubtNow() or askedHere() then return end
		ra.shownSession = false -- (the question before was answered; this is another one)
		if UI.IsShown and UI.IsShown() then W.After(1, function() W.Safe("realm ask", wanted) end) end
	end)
	-- (2.9.6) a ride starts while it is open: put away unanswered, as for a fight
	local function rideStarts()
		local c = ra.card
		if c and c:IsShown() and rideNow() then
			Mod.HideRealmAsk(true)
			ra.shownSession = false
			markAsked(false)
		end
	end
	for _, ev in ipairs({ "RIDE", "REQUESTS", "DRIVE_STATE" }) do W.Listen(ev, rideStarts) end
	W.On("PLAYER_ENTERING_WORLD", function()
		local c = ra.card
		if c and c:IsShown() then
			Mod.HideRealmAsk(true)
			ra.shownSession = false -- (a loading screen, an instance perhaps: asked again when the window next opens)
			markAsked(false)
		end
	end)
end

---------------------------------------------------------------------------
-- "Get Wuber Helper" card:
--   Shown only when W.HelperStatus() == "none". Zero outbound messages.
--   Drivers first: after the 3rd completed summon on this character (>= 3), OR when a driver
--   goes open (DR.Selling()) and UI.SignalBars() <= 1.
--   Riders: after the 2nd completed paid ride (>= 2), never before (0 or 1).
--   Suppressed: once per session, in combat, in an instance/battleground/raid, over the pay card /
--   summon card / active ride / any card that needs a click (UI.MayOpen, UI.OtherCardUp), in Simple
--   mode's first ride, within 3 days of "Not now" (W.db.helperCardLaterAt), or after "Don't show
--   again" (W.db.helperCardOff).
---------------------------------------------------------------------------
do
	local GH_FRAME = "WuberGetHelperCard"
	local GH_SUMMONS_NEED = 3
	local GH_RIDES_NEED = 2
	local GH_COOLDOWN = 3 * 86400
	local gh = { card = nil, shownSession = false }

	local function namedShown(name)
		local f = rawget(_G, name)
		return type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true
	end

	local function popupShown(which)
		local fn = rawget(_G, "StaticPopup_FindVisible")
		return type(fn) == "function" and W.Plain(call(fn, which)) ~= nil
	end

	local function summonCardUp()
		local SI = rawget(_G, "C_SummonInfo")
		local siFn = type(SI) == "table" and SI.GetSummonConfirmTimeLeft or nil
		if type(siFn) == "function" and (N(call(siFn)) or 0) > 0 then return true end
		local gFn = rawget(_G, "GetSummonConfirmTimeLeft")
		if type(gFn) == "function" and (N(call(gFn)) or 0) > 0 then return true end
		if popupShown("CONFIRM_SUMMON") then return true end
		local pop = rawget(_G, "StaticPopup1")
		return type(pop) == "table" and type(pop.IsShown) == "function" and W.Plain(call(pop.IsShown, pop)) == true
			and pop.which == "CONFIRM_SUMMON"
	end

	local CLICK_SCREENS = { found = true, confirm = true, finding = true, pay = true, arrived = true, place = true }
	local function clickScreenUp()
		if type(UI.EatsLive) == "function" and W.Plain(call(UI.EatsLive)) == true then return true end
		if type(UI.ToastMatters) == "function" and W.Plain(call(UI.ToastMatters)) == true then return true end
		if not (UI.IsShown and UI.IsShown()) then return false end
		local st = UI.state
		if type(st) ~= "table" or st.settingsOpen then return false end
		if st.tab ~= "Ride" then return false end
		return st.screen ~= nil and CLICK_SCREENS[st.screen] == true
	end

	local function driverSummonsNow()
		local okC, c = pcall(W.Char)
		if not okC or type(c) ~= "table" then return 0 end
		return N(c.helperSummons) or 0
	end

	local function bumpSummon()
		local okC, c = pcall(W.Char)
		if not okC or type(c) ~= "table" then return end
		c.helperSummons = (N(c.helperSummons) or 0) + 1
	end

	local function driverSellingNow()
		local DR = W.Drive
		return type(DR) == "table" and type(DR.Selling) == "function" and W.Plain(call(DR.Selling)) == true
	end

	local function signalBarsNow()
		if type(UI.SignalBars) ~= "function" then return nil end
		return N(call(UI.SignalBars))
	end

	local function riderRidesNow()
		if type(W.Stats) ~= "function" then return 0 end
		local okS, st = pcall(W.Stats)
		if not okS or type(st) ~= "table" then return 0 end
		return N(st.rides) or 0
	end

	local function bookingActive()
		if type(W.Booking) ~= "table" or type(W.Booking.State) ~= "function" then return false end
		local bs = call(W.Booking.State)
		return type(bs) == "table" and bs.active == true
	end

	local function simpleFirstRide()
		return type(W.Advanced) == "function" and not W.Advanced() and riderRidesNow() <= 1
	end

	local function layoutGetHelperCard(c)
		local pad = 14
		T.GrowPill(c.notNow)
		local pw = N(call(c.notNow.GetWidth, c.notNow)) or 76
		local fs = c.never.label
		local lw = N(call(fs.GetStringWidth, fs)) or 98
		if fs.wuberBox then
			lw = math.max(lw, N(call(T.FitWidth, fs, fs.wuberText or "")) or 0)
		end
		lw = math.max(98, math.ceil(lw) + 4)
		local stacked = false
		local w = math.max(300, pad + pw + 14 + lw + pad)
		if w > 340 then
			stacked = true
			w = math.max(300, math.min(360, math.max(pad + pw + pad, pad + lw + pad)))
		end
		local maxLw = w - pad * 2
		if lw > maxLw then lw = maxLw end
		c.never:SetWidth(lw)
		c.never.label:SetWidth(lw)
		local neverH = N(call(c.never.label.GetStringHeight, c.never.label)) or 14
		if neverH < 14 then neverH = 14 end
		neverH = math.max(18, math.ceil(neverH))
		c.never:SetHeight(neverH)

		local y = 12
		local tw = w - pad - 30
		c.title:SetWidth(tw)
		c.title.paraW = tw
		local titleH = N(c.title:SetPara(W.L["Find drivers even when channels are busy"])) or 16
		if titleH <= 0 then titleH = 16 end
		c.title:ClearAllPoints()
		c.title:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + math.ceil(titleH) + 6

		local bw = w - pad * 2
		c.body:SetWidth(bw)
		c.body.paraW = bw
		local bodyH = N(c.body:SetPara(W.L["Wuber Helper is a free Windows app that keeps the driver list fresh on every layer."])) or 26
		if bodyH <= 0 then bodyH = 26 end
		c.body:ClearAllPoints()
		c.body:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + math.ceil(bodyH) + 8

		c.link:SetWidth(bw)
		c.link.label:SetWidth(bw)
		c.link.label.paraW = bw
		local linkH = N(c.link.label:SetPara(W.L["Get it at wuber.io/helper"])) or 14
		if linkH <= 0 then linkH = 14 end
		local linkBtnH = math.max(18, math.ceil(linkH))
		c.link:SetHeight(linkBtnH)
		c.link:ClearAllPoints()
		c.link:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + linkBtnH + 12

		c.notNow:ClearAllPoints()
		c.never:ClearAllPoints()
		if stacked then
			c.notNow:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
			y = y + 24 + 8
			c.never:SetPoint("TOPRIGHT", c, "TOPRIGHT", -pad, -y)
			y = y + neverH + 10
		else
			c.notNow:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
			local rowH = math.max(24, neverH)
			c.never:SetPoint("TOPRIGHT", c, "TOPRIGHT", -pad, -(y + math.floor((rowH - neverH) / 2)))
			y = y + rowH + 12
		end
		c:SetSize(w, y)
		c.card:SetSize(w, y)
		placeTop(c, w, y)
		if strataRank(S(call(c.GetFrameStrata, c)) or "") < strataRank("DIALOG") then
			c:SetFrameStrata("DIALOG")
		end
		liftOverToasts(c)
	end

	local function makeUrlLink(parent, onClick)
		local b = CreateFrame("Button", nil, parent)
		b:SetSize(272, 18)
		b:RegisterForClicks("LeftButtonUp")
		b.label = T.Para(b, "caption", "accent", 272, "medium")
		b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
		T.Press(b)
		safeScript(b, "OnClick", onClick)
		return b
	end

	local function buildGetHelperCard()
		local f = CreateFrame("Frame", GH_FRAME, UIParent)
		f:SetSize(300, 148)
		f:SetPoint("TOP", UIParent, "TOP", 0, DOCK_TOP_Y)
		f:SetFrameStrata("DIALOG")
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f.card = T.Card(f, 300, 148, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
		f.card:SetAllPoints(f)
		f.title = T.Para(f.card, "body", "white", 256, "bold")
		f.x = makeCloseBtn(f.card, function() Mod.HideGetHelper() end)
		f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
		T.Tip(f.x, W.L["Close"], W.L["Hide this card. It can come back the next time you log in."])
		f.body = T.Para(f.card, "caption", "muted", 272)
		f.link = makeUrlLink(f.card, function()
			Mod.HideGetHelper(true)
			UI.ShowHelperCopy()
		end)
		T.Tip(f.link, W.L["Get Wuber Helper"], W.L["Press Ctrl+C to copy, then paste in your browser."])
		f.notNow = T.Pill(f.card, W.L["Not now"], "dark", 76, 24)
		safeScript(f.notNow, "OnClick", function()
			if W.db then W.db.helperCardLaterAt = time() end
			Mod.HideGetHelper()
		end)
		T.Tip(f.notNow, W.L["Not now"], W.L["Hide this card. It can come back after 3 days."])
		f.never = makeNeverLink(f.card, W.L["Don't show again"], function()
			if W.db then W.db.helperCardOff = true end
			Mod.HideGetHelper()
		end)
		T.Lines(f.never.label, 2)
		T.Tip(f.never, W.L["Don't show again"], W.L["Hide this card. You won't see it again."])
		f:Hide()
		return f
	end

	function Mod.GetHelperCard() return gh.card end

	function Mod.HideGetHelper(immediate)
		local c = gh.card
		if not (c and c:IsShown()) then return end
		if immediate then c:Hide() else A.FadeOut(c, 0.2) end
	end

	-- nil when allowed to show, else the first blocking rule name.
	function Mod.GetHelperWhy(trigger, force)
		if helperStatusNow() ~= "none" then return "helper" end
		if not W.db then return "db" end
		if not force then
			if gh.shownSession then return "session" end
			if W.db.helperCardOff == true then return "off" end
			local laterAt = N(W.db.helperCardLaterAt)
			if laterAt and (time() - laterAt) < GH_COOLDOWN then return "later" end
		end
		if W.InCombat() or InCombatLockdown() then return "combat" end
		if inRaidOrInstance() then return "instance" end
		if rideActive(KitMod.rideView()) then return "ride" end
		if bookingActive() then return "booking" end
		if namedShown("TradeFrame") then return "trade" end
		if summonCardUp() then return "summon" end
		if popupShown("PARTY_INVITE") then return "invite" end
		if clickScreenUp() then return "clickScreen" end
		if type(UI.OtherCardUp) == "function" and UI.OtherCardUp(GH_FRAME) then return "card" end
		local may, why = UI.MayOpen("getHelper")
		if not may then return why or "other" end
		if force then return nil end
		local summons = driverSummonsNow()
		local bars = signalBarsNow()
		local quietOpen = driverSellingNow() and bars ~= nil and bars <= 1
		if trigger == "summons" then
			if summons < GH_SUMMONS_NEED then return "summons count" end
			return nil
		elseif trigger == "quiet" then
			if not driverSellingNow() then return "not open" end
			if bars == nil or bars > 1 then return "not quiet" end
			return nil
		elseif trigger == "rider" then
			if simpleFirstRide() then return "simple first ride" end
			if riderRidesNow() < GH_RIDES_NEED then return "rider count" end
			return nil
		end
		if summons >= GH_SUMMONS_NEED or quietOpen then return nil end
		if simpleFirstRide() then return "simple first ride" end
		if riderRidesNow() < GH_RIDES_NEED then return "rider count" end
		return nil
	end

	local GH_STOP_WHY = {
		helper = true, db = true, session = true, off = true, later = true,
		["summons count"] = true, ["not open"] = true, ["not quiet"] = true,
		["simple first ride"] = true, ["rider count"] = true,
	}

	function Mod.ShowGetHelper(trigger, force)
		if Mod.GetHelperWhy(trigger, force) then return false end
		gh.card = gh.card or buildGetHelperCard()
		local c = gh.card
		c.notNow:SetLabel(W.L["Not now"])
		c.never.label:SetText(W.L["Don't show again"])
		layoutGetHelperCard(c)
		if not force then gh.shownSession = true end
		A.FadeIn(c, 0.2)
		return true
	end

	local retryToken = 0
	local function triggerGetHelper(trigger)
		local why = Mod.GetHelperWhy(trigger)
		if not why then
			Mod.ShowGetHelper(trigger)
			return
		end
		if GH_STOP_WHY[why] then return end
		retryToken = retryToken + 1
		local tok = retryToken
		local deadline = GetTime() + 300
		local function retry()
			if tok ~= retryToken or gh.shownSession then return end
			local rwhy = Mod.GetHelperWhy(trigger)
			if not rwhy then
				Mod.ShowGetHelper(trigger)
				return
			end
			if GH_STOP_WHY[rwhy] or GetTime() >= deadline then return end
			W.After(2, retry)
		end
		W.After(2, retry)
	end

	W.Listen("DRIVE_PAID", function(name, copper, _, _, mine, how)
		if mine ~= true then return end
		local DR = W.Drive
		if type(DR) == "table" and type(DR.customers) == "table" and name and W.Key then
			local k = W.Key(name)
			local c = k and DR.customers[k]
			if type(c) == "table" then
				if c.crewRide then return end
				local paidNow = N(c.paid) or 0
				local price = N(c.price) or 0
				if how ~= "m" and price > 0 and paidNow > 0 then
					if paidNow < price then return end
					if (paidNow - (N(copper) or 0)) >= price then return end
				end
			end
		end
		bumpSummon()
		W.Safe("get_helper", function() triggerGetHelper("summons") end)
	end)

	W.Listen("DRIVE_RAID_DONE", function(_, claimedBy)
		if claimedBy and W.myKey and W.Key and W.Key(claimedBy) ~= W.myKey then return end
		bumpSummon()
		W.Safe("get_helper", function() triggerGetHelper("summons") end)
	end)

	local function onDriverOpen()
		if not driverSellingNow() then return end
		W.Safe("get_helper", function() triggerGetHelper("quiet") end)
	end
	W.Listen("DRIVE_MODE", onDriverOpen)
	W.Listen("SETTINGS", function(key)
		if key == "drive" then onDriverOpen() end
	end)

	W.Listen("RIDE", function(r)
		if type(r) ~= "table" or r.state ~= "done" or r.unpaid or r.crewRide then return end
		W.Safe("get_helper", function() triggerGetHelper("rider") end)
	end)
end
