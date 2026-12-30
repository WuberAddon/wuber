-- Module: UI.Bird
-- Purpose: "Skip the bird": when the flight map opens and an open driver's summon beats flying, a
--   small card beside the map (never over it), once per open, with Open Wuber.
-- API: Mod.Data, Mod.Acts, Mod.Kept, Mod.Message, Mod.Pick, Mod.Card, Mod.Layout, Mod.Place, Mod.Show, Mod.Open, Mod.Hide, Mod.Why;
--   set by UI.InFlight, which holds that row's code (the names stay here): Mod.RealmAskWhy, Mod.RealmAskCard, Mod.RealmAskPick (2.8.2)
--   Why(): nil, or the line /wuber why prints for a hidden card ("Skip the bird: ..."); read-only.
--   (3.0.0) The cards "Skip the boat" at a dock and "Next stop" are gone: nothing but the flight map brings a card of this file.
-- Internals: mapFrame, divide, versus, buildHead, build, paint, stay, drawCard, watch
-- Uses: UI.Kit
-- Later: Theme.Stack (T.Column, T.Changed), FX.Effects (FX.Portal), UI.Secure (UI.Picked), UI.Rider.Cards (Shown, Acts.open)
-- Events: listens On TAXIMAP_OPENED, On TAXIMAP_CLOSED, Listen DRIVERS, Listen FLIGHTMAP_SHOWN (the map frame's OnShow, from Core.Flights)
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
local UI = W.UI

local CHECK = 1
local MIN_BACK = 60 -- the card is only worth showing when the summon gives at least a minute back
-- the wait a summon takes off the flight: the same for every driver (W.SUMMON_SECS), so nobody is named or left out for what
-- they say about their own speed
local function summonSecs() return N(W.SUMMON_SECS) or 30 end

-- the game's flight map that is showing (TaxiFrame, else the newer FlightMapFrame)
local function mapFrame()
	for _, f in ipairs({ TaxiFrame or false, FlightMapFrame or false }) do
		if type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true then return f end
	end
	return nil
end

-- What the card shows now: the argument of Mod.Data. Only the rules under [end] and the acts change it.
--   view "flight"; key, name, place and price of the driver; cantFly, or wait, cost, secs, back, about
Mod.Kept = { card = {} }

-- puts the card away, set by the drawing below: away.card(now); now: without the fade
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

-- "Can't fly to Ratchet? Mia summons there · 1g." -> the question, and what follows it without the fare: that one stands by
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
-- where), fare, titleTip and tip (the whole card), and the button: book. arg: Mod.Kept.card.
function Mod.Data(arg, out)
	out = out or {}
	local place, name = W.PlaceLabel(S(arg.place)) or "", S(arg.name) or ""
	out.view, out.key, out.place, out.fare = arg.view, arg.key, arg.place, money(arg.price)
	out.against, out.line, out.titleTip, out.tip, out.book = nil, nil, nil, nil, nil
	out.titleTip = W.L["Skip the bird"]
	local flightTip = W.L["Book this summon instead of flying. The flight map stays open."]
	out.book = { label = W.L["Book"], act = "book", arg = arg.key, style = "primary", tip = flightTip }
	if arg.cantFly then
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

-- what the card last said of its driver (UI.Rider.Cards, Mod.Shown): the page that opens says it first when that is not true any more
local said
local function note(k, new) -- (new: the card has just come, so nothing on it has changed)
	if not k.key then return end
	local d = UI.Driver(k.key)
	said = W.Mod("UI.Rider.Cards").Shown(said, { key = k.key, price = math.max(0, N(k.price) or 0), dest = k.place, raw = d and d.raw })
	if new then said.newAt = nil end
end

-- Book, and the card itself: the booking page of the driver the card showed. The game's flight map stays open.
function Mod.Acts.book(key)
	away.card()
	if not key then return false, "gone" end
	if UI.Toggle and not (UI.IsShown and UI.IsShown()) then UI.Toggle(true) end
	local d = UI.Driver(key)
	if d and d.state ~= "paused" then -- (a paused one's page asks nobody)
		local Cards = W.Mod("UI.Rider.Cards")
		return Cards.Acts.open(Cards.StillShown(said, d))
	end
	UI.Picked("request") -- (the player's own pick, so the page's first click counts)
	UI.Show("confirm", key)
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
	local above = c.x:GetHeight() + 4 -- (so Book stands the usual gap under the words, as on every card)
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
	c.book:Offer(d.book, Mod)
	c.wide = FLIGHT_W
	c.column:Layout()
end

-- the one card: beside the flight map
local card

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
	if not c.open or mapFrame() then return nil end
	local cl, cb = N((call(c.GetLeft, c))), N((call(c.GetBottom, c)))
	local ul, ub = N((call(UIParent.GetLeft, UIParent))), N((call(UIParent.GetBottom, UIParent)))
	if not (cl and cb and ul and ub) then return nil end
	return cl - ul, cb - ub
end

-- the whole card is one button: it does what Book does
local function buildCard()
	local c = UI.Float("WuberBirdCard", { what = "bird", near = function() return mapFrame() end, at = stay, width = CARD_W,
		closeTip = W.L["Closes this card. You can turn these off in Settings, Riding."] })
	buildHead(c)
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

local out = {}
local function drawCard()
	card = card or buildCard()
	out = Mod.Data(Mod.Kept.card, out)
	paint(card, out)
	note(Mod.Kept.card, not card.open)
	return bring(card)
end

-- off the screen: with its fade, or at once
local function put(c, atOnce)
	if not c then return end
	if atOnce then c:Hide() else c:Close() end
end
function away.card(atOnce) put(card, atOnce) end

-- [end]

function Mod.Card() return card end

-- The card's size with the words it has now: width, height.
function Mod.Layout(c)
	c.column:Layout()
	return c.wide, c.tall
end

-- Puts a card where it belongs (UI.Float finds the place): the flight card right of the map, else left of it, else below
-- it, on the screen, clear of the big button and its console, and where there is room of the window and
-- the minimap; a layer below the map's, or above what it can't stand clear of. false: there is no room beside the map.
function Mod.Place(c) return (c:Open(true)) end

---------------------------------------------------------------------------
-- "Skip the bird": when it comes and when it goes
---------------------------------------------------------------------------

local shownThisOpen, placeTried
local cardToken -- the look once a second at the card that shows now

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

function Mod.Hide()
	cardToken = nil
	away.card()
end

-- (3.0.0) The driver on the card changed the fare: it says the new one. One who has gone, paused or drives elsewhere: the card goes.
local function again()
	if not (card and card.open and cardToken) then return end
	local k = Mod.Kept.card
	local d = UI.Driver(k.key)
	if not d or d.state == "paused" or S(d.dest) ~= k.place then return Mod.Hide() end
	if d.price == k.price then return end
	k.price = d.price
	drawCard()
end
W.Listen("DRIVERS", function() W.Safe("bird", again) end)

-- (Book, and the click on the card)
function Mod.Open() return UI.Act(Mod, "book", Mod.Kept.card.key) end

-- The driver worth suggesting: open, not you, flying there is known from here and the summon
-- beats flying by at least a minute (the flight less a summon's wait, summonSecs, is MIN_BACK or more, so the
-- card's time back is never "under a minute"); W.PickBefore, the most prominent, then the cheapest. Returns d, info or nil.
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
				local wait = summonSecs()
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
	keep({ view = "flight", key = d.key, name = S(d.short), place = S(d.dest), price = d.price, cantFly = info.cantFly,
		wait = summonSecs(), cost = info.cost, secs = info.secs, back = info.back, about = info.about })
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
	if gate == "quiet" then return W.L["Skip the bird: off. No pop-ups is on in Settings, Riding."] end -- a Chat line (/wuber why)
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
	local open, unknown, longest, longestSecs
	for _, d in ipairs(UI.Drivers() or {}) do
		if type(d) == "table" and d.state == "open" and d.key ~= myKey() then
			open = true
			local dest = S(d.dest)
			local cost = dest and type(W.FlightCost) == "function" and N((call(W.FlightCost, nil, dest))) or nil
			local secs
			if cost and type(W.FlightTime) == "function" then secs = N((call(W.FlightTime, nil, dest))) end
			if cost and not secs and type(W.TravelSaved) == "function" then secs = N((call(W.TravelSaved, dest))) end
			if cost and secs then
				if not longestSecs or secs > longestSecs then longest, longestSecs = dest, secs end
			elseif dest and not unknown then
				unknown = dest
			end
		end
	end
	if not open then return W.L["Skip the bird: no driver is open."] end
	if longest then
		local how = longestSecs < 60 and W.L["under a minute"] or W.Lf("about %s", duration(longestSecs))
		if longestSecs <= summonSecs() then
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
		local _, why = Mod.Show()
		if why == "wait" and mapFrame() then W.After(CHECK, function() tryShow(token) end) end
	end)
end

local function mapOpened()
	shownThisOpen, placeTried = false, false
	openToken = openToken + 1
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
	if card then
		cardToken = nil
		away.card(true)
	end
end)
W.Listen("MAYOPEN_CLOSED", function()
	if card and card.open then
		cardToken = nil
		away.card(true)
	end
end)
