-- Module: UI.Bird
-- Purpose: "Skip the bird": when the flight map opens and an open driver's summon beats flying, a
--   small card beside the map (never over it), once per open, with Open Wuber.
-- API: Mod.Data, Mod.Kept, Mod.Pick, Mod.Card, Mod.Layout, Mod.Place, Mod.Show, Mod.Hide, Mod.Why, Mod.NextStopCard, Mod.TryNextStop, Mod.HideNextStop;
--   set by UI.InFlight, which holds these cards' code (their names stay here): Mod.HelperCard, Mod.ShowHelperNudge, Mod.HideHelperNudge,
--   Mod.MageTipCard, Mod.TryMageTip, Mod.HideMageTip, Mod.MageTipWhy, Mod.MageTipSetUp, Mod.MageTipHow,
--   Mod.RealmAskCard, Mod.TryRealmAsk, Mod.HideRealmAsk, Mod.RealmAskWhy, Mod.RealmAskPick, Mod.RealmAskWanted (2.8.2)
--   Mod.GetHelperCard, Mod.ShowGetHelper, Mod.HideGetHelper, Mod.GetHelperWhy
--   Why(): nil, or the line /wuber why prints for a hidden card ("Skip the bird: ..."); read-only.
-- Internals: mapFrame, buildCard, onOpen
-- Uses: UI.Kit
-- Later: UI.InFlight (its MAYOPEN_CLOSED and PAGE handlers also put the Next stop card away: Mod.HideNextStop)
-- Events: listens On TAXIMAP_OPENED, On TAXIMAP_CLOSED, On ZONE_CHANGED, On ZONE_CHANGED_INDOORS,
--   On ZONE_CHANGED_NEW_AREA, On PLAYER_ENTERING_WORLD, Listen FLIGHTMAP_SHOWN (the map frame's OnShow,
--   from Core.Flights); for the Next stop card also Listen DRIVERS, SETTINGS, RIDE, On PLAYER_REGEN_ENABLED,
--   On CINEMATIC_STOP, On PLAYER_DEAD, On PLAYER_ALIVE, On PLAYER_UNGHOST, the window's OnShow and OnHide and W.Heading.OnChange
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
-- the placing of cards and the four questions they ask (UI.Kit has them: UI.InFlight's cards use them too)
local DOCK_TOP_Y = KitMod.DOCK_TOP_Y
local aboveStrata, strataRank, lowerStrata = KitMod.aboveStrata, KitMod.strataRank, KitMod.lowerStrata
local rectOf, hits, bigPieces = KitMod.rectOf, KitMod.hits, KitMod.bigPieces
local coveredByBig, liftOverToasts, placeTop = KitMod.coveredByBig, KitMod.liftOverToasts, KitMod.placeTop
local inRaidOrInstance, summonWaiting = KitMod.inRaidOrInstance, KitMod.summonWaiting
local raidSummonActive, drivingNow = KitMod.raidSummonActive, KitMod.drivingNow
local T = W.Theme
local A = T.Animate
local UI = W.UI

-- What the two cards show now: the argument of Mod.Data for each. Only the rules under [end] and the acts change it.
--   card  view "flight" (beside the flight map) or "dock" (at a boat or a zeppelin); key, name, place and price of the driver;
--         flight: cantFly, or wait, cost, secs, back, about; dock: kind, dockKey (which dock and place the x keeps quiet)
--   next  view "next": name, place, price, wait
Mod.Kept = { card = {}, next = {} }

-- [data]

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

-- "Skip the boat? Mia summons to Ratchet · 1g." -> the question, and what follows it without the fare: that one stands by
-- itself. A sentence of another shape is the question whole (nothing is lost, only not divided).
local function divide(text)
	local _, stop = text:find("?", 1, true)
	local _, wide = text:find("\239\188\159", 1, true) -- (the question mark of the Chinese files)
	if wide and (not stop or wide < stop) then stop = wide end
	if not stop then return text end
	return text:sub(1, stop), text:sub(stop + 1):match("^%s*(.+) · ")
end

-- "Summon %s. Fly %s." -> its two halves, each with its own time and without the full stop. One sentence where a language
-- does not write it as two.
local function versus(summon, fly)
	local one, two = W.L["Summon %s. Fly %s."]:match("^(.-%%s)%.%s*(.-%%s)%.?$")
	if not one then one, two = W.L["Summon %s. Fly %s."]:match("^(.-%%s)\227\128\130%s*(.-%%s)\227\128\130?$") end
	if not one then return W.Lf("Summon %s. Fly %s.", summon, fly) end
	return one:format(summon), two:format(fly)
end

local function seconds(n) return W.Lf("%s sec", math.floor(n + 0.5)) end

-- Mod.Data(arg, out) -> out: title (the one large line), against (flight: what it is measured against), line (who and
-- where), fare, tipTitle and tip (the whole card), and the buttons: book, or summon and quiet. arg: one of Mod.Kept.
function Mod.Data(arg, out)
	out = out or {}
	local place, name = W.PlaceLabel(S(arg.place)) or "", S(arg.name) or ""
	out.view, out.key, out.place, out.fare = arg.view, arg.key, arg.place, money(arg.price)
	out.against, out.line, out.tipTitle, out.tip, out.book, out.summon, out.quiet = nil, nil, nil, nil, nil, nil, nil
	if arg.view == "next" then
		local wait = N(arg.wait) or 30
		local time = wait < 60 and seconds(wait) or W.Lf("about %s", duration(wait))
		out.title = divide(W.Lf("Next stop %s? %s · %s · %s", place, name, out.fare, time))
		out.line = name .. " · " .. time
		out.summon = { label = W.L["Summon me"], act = "summon", arg = arg.place, style = "primary",
			tip = W.Lf("Opens Wuber on %s: its drivers, cheapest first.", place) }
		out.quiet = { label = W.L["Not now"], act = "quiet", arg = arg.place, style = "dark",
			tip = W.L["Closes this card. You can turn these off in Settings, Riding."] }
		return out
	end
	out.tipTitle = W.L["Skip the bird"]
	out.book = { label = W.L["Book"], act = "book", arg = arg.key, style = "primary",
		tip = arg.view == "flight" and W.L["Book this summon instead of flying. The flight map stays open."] or nil }
	if arg.view == "dock" then
		local boat = arg.kind ~= "by zeppelin"
		out.title, out.line = divide(W.Lf(boat and "Skip the boat? %s summons to %s · %s." or "Skip the zeppelin? %s summons to %s · %s.", name, place, out.fare))
		out.tip = W.Lf("You can book a summon to %s instead of waiting.", place)
		out.book.tip = out.tip
	elseif arg.cantFly then
		out.title, out.line = divide(W.Lf("Can't fly to %s? %s summons there · %s.", place, name, out.fare))
		out.tip = W.Lf("You have not discovered the flight to %s yet. Click to book a summon instead.", place)
	else
		local wait, fly = N(arg.wait) or 30, N(arg.secs) or 60
		out.title, out.against = versus(wait < 60 and seconds(wait) or W.Lf("about %s", duration(wait)),
			fly < 60 and W.L["about 1 min"] or W.Lf("about %s", duration(fly)))
		out.line = name .. " · " .. place
		out.tip = W.L["A Wuber driver summons there faster than the flight. Click to book."] .. "\n\n"
			.. Mod.Message({ short = name, dest = arg.place, price = arg.price }, arg)
	end
	return out
end

-- [end]

local W_, H_, GAP, CHECK = 220, 74, 8, 1
local DOCK_POLL, DOCK_TTL, ARRIVAL_COOLDOWN, GUIDE_NEAR_YARDS = 5, 60, 60, 2500
local MIN_BACK = 60 -- the card is only worth showing when the summon gives at least a minute back
-- the wait a summon takes off the flight is UI.SummonWait(d): the driver's own average when they send one, else W.SUMMON_SECS; the same number the Fly or summon card uses for that driver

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

-- The driver worth suggesting: open, not you, flying there is known from here and the summon
-- beats flying by at least a minute (the flight less that driver's summon wait, UI.SummonWait, is MIN_BACK or more, so the
-- card's time back is never "under a minute"); the most prominent, then the cheapest. Returns d, info or nil.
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
			if info and (not best or info.glow > bestInfo.glow or (info.glow == bestInfo.glow and d.price < best.price)) then
				best, bestInfo = d, info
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

local SHIFT, MAX_SHIFTS = KitMod.CARD_SHIFT, 60 -- how far the card slides along the map's edge, step by step, to get clear of the big button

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
			if not best or glow > bestGlow or (glow == bestGlow and d.price < best.price) then
				best, bestGlow = d, glow
			end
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
							if pd and pd <= GUIDE_NEAR_YARDS and (not nearDist or pd < nearDist) then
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
									if pd == nearDist and nearD then
										local ng = UI.Prominence and N((select(1, UI.Prominence(nearD)))) or 0
										local dg = UI.Prominence and N((select(1, UI.Prominence(drv)))) or 0
										better = dg > ng or (dg == ng and drv.price < nearD.price)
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

local function placeDock(c)
	placeTop(c, Mod.Layout(c))
end

function Mod.ShowDock(force)
	if not W.db or W.db.birdTip == false then return false end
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
		return not W.db or W.db.nextStop == false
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
