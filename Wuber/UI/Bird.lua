-- Module: UI.Bird
-- Purpose: "Skip the bird": when the flight map opens and an open driver's summon beats flying, a
--   small card beside the map (never over it), once per open, with Open Wuber.
-- API: Mod.Data, Mod.Acts, Mod.Kept, Mod.Message, Mod.Pick, Mod.Card, Mod.Layout, Mod.Place, Mod.Show, Mod.Open, Mod.Hide, Mod.Why, Mod.ShowDock,
--   Mod.DismissDock, Mod.NextStopCard, Mod.TryNextStop, Mod.HideNextStop, Mod.QuietNextStop;
--   set by UI.InFlight, which holds these cards' code (their names stay here): Mod.HelperCard, Mod.ShowHelperNudge, Mod.HideHelperNudge,
--   Mod.MageTipCard, Mod.TryMageTip, Mod.HideMageTip, Mod.MageTipWhy, Mod.MageTipSetUp, Mod.MageTipHow,
--   Mod.RealmAskCard, Mod.TryRealmAsk, Mod.HideRealmAsk, Mod.RealmAskWhy, Mod.RealmAskPick, Mod.RealmAskWanted (2.8.2)
--   Mod.GetHelperCard, Mod.ShowGetHelper, Mod.HideGetHelper, Mod.GetHelperWhy
--   Why(): nil, or the line /wuber why prints for a hidden card ("Skip the bird: ..."); read-only.
-- Internals: mapFrame, divide, versus, buildHead, build, paint, stay, drawCard, drawNext, watch
-- Uses: UI.Kit
-- Later: Theme.Stack (T.Column, T.Changed), FX.Effects (FX.Portal), UI.Secure (UI.Picked), UI.InFlight (its MAYOPEN_CLOSED and PAGE handlers also put the
--   Next stop card away: Mod.HideNextStop)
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
-- the four questions a card asks before it comes (UI.Kit has them: UI.InFlight's cards use them too)
local inRaidOrInstance, summonWaiting = KitMod.inRaidOrInstance, KitMod.summonWaiting
local raidSummonActive, drivingNow = KitMod.raidSummonActive, KitMod.drivingNow
local T = W.Theme
local UI = W.UI

local CHECK = 1
local DOCK_POLL, DOCK_TTL, ARRIVAL_COOLDOWN, GUIDE_NEAR_YARDS = 5, 60, 60, 2500
local MIN_BACK = 60 -- the card is only worth showing when the summon gives at least a minute back
-- the wait a summon takes off the flight is UI.SummonWait(d): the driver's own average when they send one, else W.SUMMON_SECS; the same number the Fly or summon card uses for that driver

-- the game's flight map that is showing (TaxiFrame, else the newer FlightMapFrame)
local function mapFrame()
	for _, f in ipairs({ TaxiFrame or false, FlightMapFrame or false }) do
		if type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true then return f end
	end
	return nil
end

-- What the two cards show now: the argument of Mod.Data for each. Only the rules under [end] and the acts change it.
--   card  view "flight" (beside the flight map) or "dock" (at a boat or a zeppelin); key, name, place and price of the driver;
--         flight: cantFly, or wait, cost, secs, back, about; dock: kind, dockKey (which dock and place the x keeps quiet)
--   next  view "next": name, place, price, wait
Mod.Kept = { card = {}, next = {} }

-- puts a card away, set by the drawing below: away.card(now), away.next(now); now: without the fade
local away = {}

-- [data]

-- A time that ends in a full stop itself ("30 Sek.") at the end of a sentence: one stop, not two.
local function oneStop(text)
	return (text:gsub("([^%.])%.%.([^%.])", "%1.%2"):gsub("([^%.])%.%.$", "%1."))
end

-- The card's words: the summon's price, the flight's gold and time, and what the summon really
-- costs once the flight money is saved (or that it saves gold, when the flight costs more).
function Mod.Message(d, info)
	local function ab(x) return info.about and W.Lf("about %s", x) or x end
	local s = W.Lf("Skip the bird: %s summons to %s for %s. Flying is %s and %s. ", d.short, W.PlaceLabel(d.dest), money(d.price), ab(money(info.cost)), ab(duration(info.secs)))
	local diff = (N(d.price) or 0) - info.cost
	local back = ab(duration(info.back or info.secs))
	if diff > 0 then
		s = s .. W.Lf("%s - %s = really %s, and %s back.", money(d.price), money(info.cost), ab(money(diff)), back)
	elseif diff == 0 then
		s = s .. W.Lf("The summon costs the same as flying, and %s back.", back)
	else
		s = s .. W.Lf("The summon saves %s of gold, and %s back.", ab(money(-diff)), back)
	end
	return oneStop(s)
end

-- "Skip the boat? Mia summons to Ratchet · 1g." -> the question, and what follows it without the fare: that one stands by
-- itself. A sentence of another shape is the question whole (nothing is lost, only not divided).
local function divide(text)
	local _, stop = text:find("?", 1, true)
	local _, wide = text:find(string.char(239, 188, 159), 1, true) -- (the Chinese files' question mark. Built here: matched, never drawn)
	if wide and (not stop or wide < stop) then stop = wide end
	if not stop then return text end
	return text:sub(1, stop), text:sub(stop + 1):match("^%s*(.+) · ")
end

-- "Summon %s. Fly %s." -> its two halves, each with its own time and without the full stop. One sentence where a language
-- does not write it as two.
local function versus(summon, fly)
	local one, two = W.L["Summon %s. Fly %s."]:match("^(.-%%s)%.%s*(.-%%s)%.?$")
	local stop = string.char(227, 128, 130) -- (the Chinese files' full stop. Built here: matched, never drawn)
	if not one then one, two = W.L["Summon %s. Fly %s."]:match("^(.-%%s)" .. stop .. "%s*(.-%%s)" .. stop .. "?$") end
	if not one then return oneStop(W.Lf("Summon %s. Fly %s.", summon, fly)) end
	return one:format(summon), two:format(fly)
end

local function seconds(n) return W.Lf("%s sec", math.floor(n + 0.5)) end

-- Mod.Data(arg, out) -> out: title (the one large line), against (flight: what it is measured against), line (who and
-- where), fare, titleTip and tip (the whole card), and the buttons: book, or summon and quiet. arg: one of Mod.Kept.
function Mod.Data(arg, out)
	out = out or {}
	local place, name = W.PlaceLabel(S(arg.place)) or "", S(arg.name) or ""
	out.view, out.key, out.place, out.fare = arg.view, arg.key, arg.place, money(arg.price)
	out.against, out.line, out.titleTip, out.tip, out.book, out.summon, out.quiet = nil, nil, nil, nil, nil, nil, nil
	if arg.view == "next" then
		local wait = N(arg.wait) or 30
		local time = wait < 60 and seconds(wait) or W.Lf("about %s", duration(wait))
		out.title = divide(W.Lf("Next stop %s? %s · %s · %s", place, name, out.fare, time))
		out.line = name .. " · " .. time
		out.summon = { label = W.L["Summon me"], act = "summon", arg = arg.place, style = "primary",
			tip = W.Lf("Opens Wuber on %s: its drivers, cheapest first.", place) }
		local quietTip = W.L["Closes this card. You can turn these off in Settings, Riding."]
		out.quiet = { label = W.L["Not now"], act = "quiet", arg = arg.place, style = "dark", tip = quietTip }
		return out
	end
	out.titleTip = W.L["Skip the bird"]
	local flightTip = W.L["Book this summon instead of flying. The flight map stays open."]
	out.book = { label = W.L["Book"], act = "book", arg = arg.key, style = "primary", tip = flightTip }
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

-- [acts]

-- Nothing here books, asks or sends: the page that opens shows the driver and the price as they are then, and its own button asks.
Mod.Acts = {}

-- Book, and the card itself: the booking page of the driver the card showed. The game's flight map stays open.
function Mod.Acts.book(key)
	away.card()
	if not key then return false, "gone" end
	if UI.Toggle and not (UI.IsShown and UI.IsShown()) then UI.Toggle(true) end
	UI.Picked("request") -- (the player's own pick, so the page's first click counts)
	UI.Show("confirm", key)
	return true
end

-- Summon me: the booking page of the place
function Mod.Acts.summon(place)
	away.next(true)
	if not place then return false, "gone" end
	UI.Picked("request")
	UI.Show("place", place)
	return true
end

-- the x of the card at a dock: that place is not offered there again this session
function Mod.Acts.dismiss(dockKey)
	Mod.DismissDock(dockKey)
	return true
end

-- Not now, and the x: this place is quiet for the session, and every place for a while
function Mod.Acts.quiet(place)
	Mod.QuietNextStop(place)
	away.next()
	return true
end

-- [draw]

local CARD_W, PORTAL = 300, 58
local FLIGHT_W = 258 -- (on the usual screen Wuber's window stands 274 right of the game's flight map: the card fits between them)
local X_ROOM = 20 -- what the first line leaves free for the x
local WORDS = { "title", "against", "line", "fare", "key", "place", "titleTip", "tip" }

-- The portal, and beside it the words: the large line, what it is measured against, then who and where with the fare. It
-- starts at the card's top edge, beside the x; c.air holds its room in the column of UI.Float.
local function buildHead(c)
	local pad, gap = T.Look("pad.card"), T.Look("gap.usual")
	local h = CreateFrame("Frame", nil, c.card)
	h:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -pad)
	h.portal = W.FX.Portal(h, PORTAL, { ring = true })
	h.words = CreateFrame("Frame", nil, h)
	local col = T.Column(h.words, { pad = 0, gap = "gap.small", width = CARD_W })
	local free = CreateFrame("Frame", nil, col.body)
	free:SetSize(X_ROOM, 1)
	c.text = T.Text(col.body, "heading", "white", "LEFT", "bold")
	c.against = T.Text(col.body, "body", "quiet", "LEFT", "medium")
	local who = CreateFrame("Frame", nil, col.body)
	c.sub = T.Text(who, "sub", "white", "LEFT", "medium")
	c.sub:SetPoint("TOPLEFT", who, "TOPLEFT", 0, 0)
	-- (a line of two halves that does not fit breaks at its dot, and the dot goes)
	function who.Fit(_, width)
		local line = c.wuberShown and c.wuberShown.line or ""
		if who.flowNeed and who.flowNeed > width then line = line:gsub(" · ", "\n", 1) end
		if c.sub:GetText() ~= line then c.sub:SetText(line) end
		return T.FitPart(c.sub, width)
	end
	c.who = who
	c.fare = T.Text(col.body, "heading", "fare", "RIGHT", "bold")
	col:Add(col:Row({ c.text, free }, { fill = c.text, gap = 0 }))
	col:Add(c.against)
	col:Add(col:Row({ who, c.fare }, { fill = who, gap = "gap.small" }))
	c.air = CreateFrame("Frame", nil, c.column.body)
	c.air:SetSize(1, 1)
	local above = pad + c.x:GetHeight() - 4 -- (how far under the portal's top the column's first part stands)
	function c.air.Fit()
		local wide = c.wide - 2 * pad - PORTAL - gap
		local tall = col:Fit(wide)
		-- (a fare that did not fit beside the words has a line of its own, and starts where they do)
		c.fare:SetJustifyH(select(4, c.fare:GetPoint(1)) == 0 and "LEFT" or "RIGHT")
		local all = math.max(PORTAL, tall)
		h:SetSize(c.wide - 2 * pad, all)
		h.words:SetSize(wide, tall)
		T.PlaceOnce(h.words, "TOPLEFT", h, "TOPLEFT", PORTAL + gap, -math.floor((all - tall) / 2))
		if h.portal then T.PlaceOnce(h.portal, "LEFT", h, "LEFT", 0, 0) end
		return math.max(1, all - above)
	end
	c.column:Add(c.air)
	c.head = h
end

local function build(name, near, onClose, at)
	local c = UI.Float(name, { what = "bird", near = near, at = at, width = CARD_W, onClose = onClose,
		closeTip = W.L["Closes this card. You can turn these off in Settings, Riding."] })
	buildHead(c)
	return c
end

local function paint(c, d)
	if T.Changed(c, d, WORDS) then
		c.text:SetText(d.title)
		c.against:SetText(d.against or "")
		c.against:SetShown(d.against ~= nil)
		c.sub:SetText(d.line or "")
		-- (as narrow as its longest word and no narrower: in Chinese and Korean a line may break anywhere, also in the driver's name)
		local least = 0
		for word in (d.line or ""):gmatch("%S+") do least = math.max(least, T.FitWidth(c.sub, word)) end
		c.who.flowNeed, c.who.flowMin = T.FitWidth(c.sub, d.line or ""), least
		c.fare:SetText(d.fare)
	end
	if c.book then c.book:Offer(d.book, Mod) end
	if c.summon then
		c.summon:Offer(d.summon, Mod)
		c.notNow:Offer(d.quiet, Mod)
	end
	c.wide = d.view == "flight" and FLIGHT_W or CARD_W
	c.column:Layout()
end

-- the flight and the dock card (one frame): beside the flight map, or at the top middle; and the Next stop card
local card, nextCard

-- a card comes on the screen, or is drawn again where it is. The portal opens with it.
local function bring(c)
	local new = not c.open
	if new and c.head.portal then c.head.portal:Set({ open = 0 }) end
	if not Mod.Place(c) then return false end
	if new and c.head.portal then c.head.portal:Set({ open = 1 }) end
	return true
end

-- the flight map went without a word: the card stands still for the moment until watch() puts it away
local function stay(c)
	if Mod.Kept.card.view ~= "flight" or not c.open or mapFrame() then return nil end
	return c:GetLeft() - UIParent:GetLeft(), c:GetBottom() - UIParent:GetBottom()
end

-- the whole card is one button: it does what Book does
local function buildCard()
	local c = build("WuberBirdCard", function() return Mod.Kept.card.view == "flight" and mapFrame() or nil end, function(byPlayer)
		if byPlayer then UI.Act(Mod, "dismiss", Mod.Kept.card.dockKey) end
	end, stay)
	c.book = T.Pill(c.column.foot, "", "primary", 120)
	c.column:Foot(c.book)
	c.hit = CreateFrame("Button", nil, c.card)
	c.hit:SetPoint("TOPLEFT", c, "TOPLEFT")
	c.hit:SetPoint("BOTTOMRIGHT", c.book, "TOPRIGHT", T.Look("pad.card"), 0)
	c.hit:SetFrameLevel(c.card:GetFrameLevel()) -- (under the x and Book)
	c.hit:RegisterForClicks("LeftButtonUp")
	safeScript(c.hit, "OnClick", function() UI.Act(Mod, "book", c.wuberShown.key) end)
	T.Tip(c.hit, function() return c.wuberShown.titleTip end, function() return c.wuberShown.tip end)
	return c
end

local out = { card = {}, next = {} }
local function drawCard()
	card = card or buildCard()
	paint(card, Mod.Data(Mod.Kept.card, out.card))
	return bring(card)
end

local function drawNext()
	if not nextCard then
		local c = build("WuberNextStopCard", "top", function(byPlayer)
			if byPlayer then UI.Act(Mod, "quiet", Mod.Kept.next.place) end
		end)
		c.summon = T.Pill(c.column.foot, "", "primary", 150)
		c.notNow = T.Pill(c.column.foot, "", "dark", 90)
		c.column:Foot(c.column:Row({ c.summon, c.notNow }, { fill = c.summon }))
		nextCard = c
	end
	paint(nextCard, Mod.Data(Mod.Kept.next, out.next))
	return bring(nextCard)
end

-- off the screen: with its fade, or at once
local function put(c, atOnce)
	if not c then return end
	if atOnce then c:Hide() else c:Close() end
end
function away.card(atOnce) put(card, atOnce) end
function away.next(atOnce) put(nextCard, atOnce) end

-- [end]

function Mod.Card() return card end
function Mod.NextStopCard() return nextCard end

-- The card's size with the words it has now: width, height.
function Mod.Layout(c)
	c.column:Layout()
	return c.wide, c.tall
end

-- Puts a card where it belongs (UI.Float finds the place): the flight card right of the map, else left of it, else below
-- it, on the screen, clear of the big button and its console, and where there is room of the window, the What's new card and
-- the minimap; a layer below the map's, or above what it can't stand clear of. false: there is no room beside the map.
function Mod.Place(c) return (c:Open(true)) end

---------------------------------------------------------------------------
-- "Skip the bird": when it comes and when it goes
---------------------------------------------------------------------------

local shownThisOpen, placeTried
local cardToken -- the look once a second at the card that shows now
local dockShownKeys, dockDismissedKeys, dockZoneKey, dockPollToken, startDockPoll = {}, {}
local lastDockState, recentArrival

-- what the card shows from now on: one table for every offer, so nothing of the last one stays
local function keep(offer)
	local k = Mod.Kept.card
	for name in pairs(k) do k[name] = nil end
	for name, v in pairs(offer) do k[name] = v end
end

-- once a second while the card is up: gone() says when it goes. (That the big button or a toast came over it is looked
-- after by UI.Float.) Started before the card opens, so it looks first: a map that is gone takes the card with it.
local function watch(gone)
	local token = {}
	cardToken = token
	local function look()
		if cardToken ~= token then return end
		if not (card and card.open) then cardToken = nil return end -- (none: it could not be built)
		if gone() then return Mod.Hide() end
		W.After(CHECK, look)
	end
	W.After(CHECK, look)
end

-- the x at a boat or a zeppelin: this place is not offered here again this session
function Mod.DismissDock(key)
	if key then dockDismissedKeys[key] = true end
end

function Mod.Hide()
	cardToken = nil
	away.card()
end

-- (Book, and the click on the card)
function Mod.Open() return UI.Act(Mod, "book", Mod.Kept.card.key) end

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

-- Shows the card for this open if everything allows it; returns true when shown.
function Mod.Show()
	if shownThisOpen or not W.db or W.db.birdTip == false then return false end
	-- the common rules for opening by itself (combat, a cinematic, just logged in): second return "wait"
	if not UI.MayOpen("bird") then return false, "wait" end
	-- only a ride still before the summon lands blocks it (arrived, paying, done, ended do not)
	local rv = KitMod.rideView()
	if rideActive(rv) and (rv.rank or 0) < KitMod.RIDE_RANK.arrived then return false end
	if not mapFrame() then return false end
	local d, info = Mod.Pick()
	if not d then return false end
	placeTried = true
	-- (the card of a dock goes first: one under the mouse stays where it is, and that may be on the map)
	if card and card.open and Mod.Kept.card.view == "dock" then away.card(true) end
	keep({ view = "flight", key = d.key, name = S(d.short), place = S(d.dest), price = d.price, cantFly = info.cantFly,
		wait = UI.SummonWait(d), cost = info.cost, secs = info.secs, back = info.back, about = info.about })
	-- no timed hide (the player reads at their own pace); a light check only so the card is never left
	-- on screen once the flight map is gone without TAXIMAP_CLOSED
	watch(function() return not mapFrame() end)
	if not drawCard() then
		cardToken = nil
		return false
	end
	shownThisOpen = true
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
	if card and Mod.Kept.card.view == "flight" then
		cardToken = nil
		away.card(true)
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

function Mod.ShowDock(force)
	if not W.db or W.db.birdTip == false then return false end
	if mapFrame() then return false end
	if not UI.MayOpen("bird") then return false, "wait" end
	local rv = KitMod.rideView()
	if rideActive(rv) and (rv.rank or 0) < KitMod.RIDE_RANK.arrived then return false end
	local d, dest, kind, spot, dockKey = dockMatch()
	if not d or not dockKey then return false end
	if not force and (dockDismissedKeys[dockKey] or dockShownKeys[dockKey]) then return false end
	local k = Mod.Kept.card
	if not force and card and card.open and k.view == "dock" and k.dockKey == dockKey then return false end
	keep({ view = "dock", key = d.key, name = S(d.short), place = S(dest), price = d.price, kind = kind, dockKey = dockKey })
	dockShownKeys[dockKey] = true
	local shownAt = GetTime()
	watch(function() return mapFrame() or GetTime() - shownAt >= DOCK_TTL or not inSpot(spot) end)
	return drawCard()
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
		lastShownAt = -1000,
		quietUntil = -1000,
		lastSummonAt = -1000,
		lastSummonRideId = nil,
		shownAt = {}, -- the times of the last NEXT_STOP_HOUR cards, oldest first
		shownPlaces = {}, -- place key -> when it showed this session (at most once per destination)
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

	-- Not now, and the x
	function Mod.QuietNextStop(place)
		if place then ns.dismissed[placeKey(place)] = true end
		ns.quietUntil = math.max(ns.quietUntil, GetTime() + NEXT_STOP_DISMISS_QUIET)
	end

	function Mod.HideNextStop(immediate)
		ns.token = nil
		away.next(immediate)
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
		if (card and card:IsShown()) or (nextCard and nextCard:IsShown()) then return false end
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

		local k = Mod.Kept.next
		k.view, k.name, k.place, k.price = "next", S(d.short) or (S(d.name) and W.ShowName(S(d.name), "driver")) or "", entry.place, d.price
		k.wait = type(UI.SummonWait) == "function" and N(call(UI.SummonWait, d)) or nil
		if not k.wait or k.wait ~= k.wait or k.wait <= 0 then k.wait = W.SUMMON_SECS or 30 end
		if not drawNext() then return false end
		ns.lastShownAt = nowT
		ns.shownPlaces[pk] = nowT
		ns.shownAt[#ns.shownAt + 1] = nowT
		if #ns.shownAt > NEXT_STOP_HOUR then table.remove(ns.shownAt, 1) end
		local token = {}
		ns.token = token
		W.After(NEXT_STOP_TTL, function()
			if ns.token == token then Mod.HideNextStop() end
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
		local c = nextCard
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
