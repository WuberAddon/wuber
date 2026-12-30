-- Module: UI.Moments
-- Purpose: what the player earned, said in one small line at the top of the open window, one at a time: a milestone or level, the driver's
--   new title, first fare and Pioneer Driver claim, a Mage's new delivery title. (3.0.0) Nothing of it comes over the game: it waits, saved, until the player opens
--   Wuber. A click on a milestone's line opens the Trips page, one on the driver's news the card with "Tell the guild" (UI.RankCard), one
--   on the Pioneer Driver claim the sheet of UI.Bug. Ride toasts and the minimap flash on RIDE (on arrival
--   with a fare due it asks UI.OpenForPay, from UI.Rider.Pay, to open the app on the pay screen), favourite/watch online toasts, the
--   note that another addon accepts summons by itself (AS). And the window itself, once: at the first login after Wuber was installed.
-- API: UI.MilestoneIcon, UI.MilestoneTile, UI.MilestoneInfo, UI.ShowNextPop, UI.Celebrate, UI.RankCard, UI.FirstFareCard, UI.PioneerClaimCard
-- Internals: Mod.Data, Mod.Acts, Mod.Held (why nothing may come now), Mod.GameAsks, moment, bring, tell, stepAside, onRide
-- Uses: UI.Kit (UI.Float), UI.Rider.Ride
-- Later: UI.Rider.Booking (bellTip, UI.AlertsOff), UI.Bug (OpenClaim), UI.Share, UI.Phone (dragFrom), UI.Rider.Cards (Shown, Acts.open), UI.Rider.Trips (Medal), FX.Effects (FX.Portal, FX.TitleEmblem), FX.Moments (FX.MomentHeld)
-- Events: listens login, RIDE, MILESTONE, FAV_ONLINE, WATCH_HIT, BOUNTY, DRIVE_NEWS, DRIVE, EATS, MAYOPEN_CLOSED, the window's OnShow and OnHide, On PLAYER_ENTERING_WORLD; fires (none)
-- Saved: W.db.milestoneNews = { { id =, ids = } or { mage = rank } }: the milestones and delivery titles not shown yet, oldest first;
--   W.db.firstOpen = the key of a new player's first character, until the window has opened for the first time
-- Standalone: no
-- Test: tests/v3_moments/data_test.lua, tests/v3_moments/cards_test.lua, tests/ui/moments_test.lua, tests/v3_first_open/first_open_test.lua
-- From: UI.lua 4122-4353 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Moments", { "UI.Kit", "UI.Rider.Ride" })
local KitMod = W.Mod("UI.Kit")
local RideMod = W.Mod("UI.Rider.Ride")
local ENDED = KitMod.ENDED
local N = KitMod.N
local RIDE_RANK = KitMod.RIDE_RANK
local S = KitMod.S
local call = KitMod.call
local driverView = KitMod.driverView
local money = KitMod.money
local now = KitMod.now
local rideActive = KitMod.rideActive
local rideView = KitMod.rideView
local safeScript = KitMod.safeScript
local ui = KitMod.ui
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

-- puts a card away, set by the drawing below: away.line(), away.news()
local away = {}

---------------------------------------------------------------------------
-- Milestones: their pictures (the Trips page and the trophy shelf ask for them too)
---------------------------------------------------------------------------

-- (2.6.0, the flat phone look) a milestone is a round tile in its family's colour (Media/ms_tile_<family>;
-- ms_tile_lock, grey, until it is earned) under ONE white glyph the tile's size (Media/ms_<glyph>: the icon
-- W.MILESTONES gives it); a rider level is its own metal medal (Media/tier_bronze, _silver, _gold), drawn whole.
local MS_FAMILY = {
	first = "ride", rides5 = "ride", rides10 = "ride", rides25 = "ride", rides50 = "ride", rides100 = "ride",
	explorer = "place", globetrotter = "place", worldwalker = "place", hoursaver = "time", daysaver = "time",
	loyal = "extra", weekend = "extra", nightowl = "night",
	-- (2.6.0) streaks and the Clicker medals are extras; the first city, town and dungeon are places
	streak3 = "extra", streak7 = "extra", click1 = "extra", click10 = "extra", click50 = "extra",
	city = "place", town = "place", dungeon = "place",
	-- (2.9.1) WUBER HOUR badges
	wuberhour_driver = "time", wuberhour_rider = "extra",
}
local TIER_MEDAL = { "tier_bronze", "tier_silver", "tier_gold" }
local MEDIA_OK = {
	ride = true, star = true, pin = true, clock = true, heart = true, summon = true, check = true,
	trophy = true, coin = true, bell = true, circle = true, radar = true,
	ms_car = true, ms_pin = true, ms_heart = true, ms_moon = true, ms_hourglass = true, ms_clock = true,
	ms_calendar = true, ms_5 = true, ms_10 = true, ms_25 = true, ms_50 = true, ms_100 = true,
	ms_flame = true, ms_portal = true, -- (2.6.0) the streaks, the Clicker medals
	ms_wuberhour_drive = true, ms_wuberhour_ride = true, -- (2.9.1) WUBER HOUR badges
}

-- The Media glyph for a milestone id (a level: its whole medal).
function UI.MilestoneIcon(id, m)
	id = S(id) or ""
	local level = tonumber(id:match("^tier(%d)$"))
	if level then return TIER_MEDAL[level] or "trophy" end
	if type(m) ~= "table" then m = UI.MilestoneInfo(id) end
	local icon = type(m) == "table" and S(m.icon)
	if icon and MEDIA_OK[icon] then return icon end
	return "star"
end

-- The round tile under a milestone's glyph: its family's colour once earned, grey before; nil for a level
-- (its medal is the whole picture).
function UI.MilestoneTile(id, earned)
	id = S(id) or ""
	if id:match("^tier%d") then return nil end
	if not earned then return "ms_tile_lock" end
	return "ms_tile_" .. (MS_FAMILY[id] or "ride")
end

function UI.MilestoneInfo(id)
	if type(W.MilestoneInfo) == "function" then
		local m = call(W.MilestoneInfo, id)
		if type(m) == "table" then return m end
	end
	if type(W.MILESTONES) == "table" then
		for _, m in ipairs(W.MILESTONES) do
			if type(m) == "table" and m.id == id then return m end
		end
	end
	return nil
end


-- [data]

-- the driver's news is the engine's (Drive.Rank, looked up at call time: it loads later); each card keeps the piece it shows
local function news(name, ...)
	local DR = W.Drive
	local fn = type(DR) == "table" and DR[name] or nil
	if type(fn) ~= "function" then return nil end
	return fn(...)
end

-- What is said about a ride that moved on: text, kind of toast; nil: nothing. due: what is left to pay with the chosen tip, the amount the
-- pay card and the strip ask for; on landing only when a trade for it is still to come.
function Mod.RideNote(rv, due)
	local who, dest, price = rv.short, W.PlaceLabel(rv.dest), money(rv.price)
	if rv.portalUp then return W.Lf("Accept the summon to %s!", dest), "summon" end
	if rv.state == "accepted" then return W.Lf("%s accepted - %s to %s", who, price, dest), "yes" end
	if rv.state == "invited" then
		if rv.raw and W.Plain(rv.raw.autoAccepted) == true then
			if UI.IsShown() and not UI.Closing() then return nil end -- (3.0.0: the open window says it)
			return W.Lf("Joining %s's group", who), "info"
		end
		if RideMod.otherInvite(rv, true) or W.InGroup() then return nil end -- (2.9.6: there is no invite of theirs to accept now)
		return W.Lf("%s invited you. Accept the invite.", who), "info"
	end
	if rv.state == "arrived" then
		-- (3.0.0: "Trade Mia 3g" follows, and the window opens on the pay page; one that is open on something else stays there)
		local away = UI.IsShown() and not UI.Closing() and (ui.tab ~= "Ride" or ui.settingsOpen == true)
		if due and due > 0 and not away then return nil end
		return W.Lf("You've arrived in %s", dest), "found"
	end
	if rv.state == "paying" and due == 0 then return nil end -- (3.0.0: a trade, but nothing to pay in it)
	if rv.state == "paying" then return W.Lf("Trade %s %s", rv.payto or who, due and due > 0 and money(due) or price), "info" end
	if rv.state == "declined" and (rv.reason == "left" or rv.reason == "disbanded" or rv.reason == "removed") then return nil end -- (the page says it)
	if rv.state == "declined" then return W.Lf("%s can't take this ride", who), "warn" end
	if rv.state == "timeout" then return W.Lf("No answer from %s", who), "warn" end
	if rv.state == "failed" then return W.L["The ride didn't work out"], "error" end
	return nil
end

-- What is said when a favourite ("fav") or a driver to a watched place ("watch") starts to drive. d: that driver, as a page shows them;
-- count: how many there are; bounty: the place is that of the rider's own bounty, which ends.
function Mod.OnlineNote(kind, d, count, bounty)
	local place, price = W.PlaceLabel(d.dest), money(d.price)
	if kind == "fav" then
		if count > 1 then return W.Lf("%s favourites online · %s %s to %s", count, d.short, price, place) end
		return W.Lf("%s is online · %s to %s", d.short, price, place)
	end
	if bounty then return W.Lf("%s now summons to %s · %s.", d.short, place, price) end
	if count > 1 then return W.Lf("%s drivers to %s are online · from %s", count, place, price) end
	return W.Lf("A driver to %s is online · %s %s", place, d.short, price)
end

local function myShortName()
	local me = S(W.myName)
	if not me and type(W.UnitName) == "function" then me = S(call(W.UnitName, "player")) end
	if me and type(W.Short) == "function" then
		local short = S(call(W.Short, me))
		if short then return short end
	end
	return me or "Driver"
end

-- The line for the guild about this piece of news, or nil once it was posted. ENGLISH ON PURPOSE: others read it.
function Mod.GuildLine(x)
	if not x or not news("NewsToShare", x) then return nil end
	if x.kind == "firstFare" then
		return "[Wuber] " .. myShortName() .. " just took their first Wuber fare (" .. W.Money(x.copper) .. ")."
	end
	local n, title = x.n, x.title or "New title" -- (not through W.L: the line for the guild is English on purpose)
	local who = myShortName()
	-- a run of four digits is refused by the line checks (a phone-number look), so 1000 is written 1,000
	n = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	if title == "Has The Knowledge" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and Has The Knowledge."
	end
	if title == "Been Busy, Mate?" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and Been Busy, Mate?"
	end
	if title == "2 Mins Away" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and is 2 Mins Away."
	end
	if title == "Free Mints" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and has Free Mints."
	end
	if title == "Knows a Shortcut" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and Knows a Shortcut."
	end
	if title == "Card Machine's Broken" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and the Card Machine's Broken."
	end
	if title == "High Mileage" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and reached High Mileage."
	end
	if title == "The Dispatcher" or title == "Lord of the Rift" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and is now " .. title .. "."
	end
	if title == "Literally Uber" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and is Literally Uber."
	end
	local art = title:match("^[AEIOUaeiou]") and "an " or "a "
	return "[Wuber] " .. who .. " has summoned " .. n .. " riders and is now " .. art .. title .. "."
end

-- the player: a VIG (their milestones are gold), and the founder (a crest of their own)
local function mine(is)
	local fn, me = W[is], W.myKey or (type(W.Me) == "function" and W.Me()) or nil
	return type(fn) == "function" and me ~= nil and call(fn, me) == true
end

-- A milestone or a rider level. One line for all that came at once: the others are counted on it.
local function medalInto(out, id, ids)
	local m, level = UI.MilestoneInfo(id) or { name = id }, tonumber(id:match("^tier(%d)$"))
	local others = 0
	for _, other in ipairs(type(ids) == "table" and ids or {}) do
		if other ~= id and not tostring(other):match("^tier") then others = others + 1 end
	end
	out.tile, out.icon, out.gold = UI.MilestoneTile(id, true), UI.MilestoneIcon(id, m), mine("VigGold")
	if level then
		out.tile, out.icon = out.icon, nil -- (a level: its medal is the whole picture)
		local name = type(W.TierName) == "function" and S(call(W.TierName, level)) or W.L["New"]
		out.title, out.sub = W.Lf("You're a %s rider!", name), W.Lf("Drivers now see you as a %s rider.", name)
	else
		out.title, out.sub = W.Lf("%s unlocked!", S(m.name) or id), S(m.desc) or ""
	end
	if others > 0 then out.sub = out.sub .. " " .. W.Plural(others, "Plus %d more milestone.", "Plus %d more milestones.") end
	out.line = out.title
	out.tip = (out.sub ~= "" and out.sub .. "\n\n" or "") .. W.L["Click to see your trips and milestones."]
end

-- A new title of the driver, their first fare. (A title is an English id from W.RANKS, compared and posted in English: translated only here.)
local function titleInto(out, x)
	out.kicker, out.title, out.sub = W.L["New title"], W.L[x.title or "New title"], W.Lf("%s verified summons", x.n)
	out.line, out.tile, out.icon = out.kicker .. " \194\183 " .. out.title, "ms_tile_ride", "trophy"
	out.rung, out.founder, out.top = x.rung, mine("IsCreator"), x.rung >= (W.TOP_RANK_RUNG or 9)
	out.shareTip = W.L["Posts one line in guild chat, on this click: your new title and your verified summons. Party or raid chat when you have no guild. Once for each title."]
end
local function fareInto(out, x)
	out.kicker = W.L["First fare!"]
	out.title = W.Lf("%s from %s", money(x.copper), x.who and W.ShowName(x.who, "rider") or "Rider")
	out.sub = W.Lf("%s \194\183 %s of %s to %s", W.L[x.title], x.n, x.nextAt, W.L[x.nextTitle])
	out.line, out.tile, out.icon, out.gold = out.kicker .. " \194\183 " .. out.title, "ms_tile_ride", "coin", true
	out.share = x.nextAt > 0 and math.min(1, x.n / x.nextAt) or nil
	out.shareTip = W.L["Posts one line in guild chat, on this click: your first Wuber fare. Party or raid chat when you have no guild. Once per character."]
end

-- A Mage's new delivery title (Eats.Titles).
local function courierInto(out, rank)
	local Eats = W.Eats
	out.title, out.line, out.tip = Eats.TitleName(rank), Eats.TitleToast(rank), Eats.TitleTip()
	out.tile, out.icon = "ms_tile_extra", "trophy"
end

-- A Pioneer Driver place can be claimed: only its line; the claim itself is the sheet of UI.Bug.
local function claimInto(out)
	out.line, out.tile, out.icon = W.L["You can claim a Pioneer Driver place."], "ms_tile_extra", "star"
end

local VIEW = {
	medal = function(out, arg) medalInto(out, arg.id, arg.ids) end,
	courier = function(out, arg) courierInto(out, arg.rank) end,
	title = function(out, arg) titleInto(out, arg.news) end,
	firstFare = function(out, arg) fareInto(out, arg.news) end,
	claim = claimInto,
}
-- Mod.Data(arg, out) -> out: kicker, title, sub (the words of every card, large to small) and what its kind has besides; for the line in
--   the window: line, tile, icon, gold (its picture) and tip.
--   arg.view  "medal" { id, ids }; "courier" { rank }; "title", "firstFare", "claim" { news }. news: Drive.Rank's own
function Mod.Data(arg, out)
	out = out or {}
	for k in pairs(out) do out[k] = nil end
	out.view = arg.view
	VIEW[arg.view](out, arg)
	return out
end

-- [acts]

Mod.Acts = {}

-- a milestone was said: it leaves the queue
function Mod.Acts.said(entry)
	local q = W.db and W.db.milestoneNews
	for i = #(type(q) == "table" and q or {}), 1, -1 do if q[i] == entry then table.remove(q, i) end end
end

-- the line of a milestone was clicked: Wuber on its Trips tab
function Mod.Acts.trips()
	away.line(true)
	UI.Toggle(true)
	if ui.settingsOpen and UI.CloseSettings then UI.CloseSettings(true) end -- (it would stay up over the Trips tab)
	UI.SelectTab("Trips")
	return true
end

-- the switch on the note of an alert: this place's bell and the one for any driver go off
function Mod.Acts.alertOff(place) return UI.AlertsOff({ place, W.WATCH_ANY }) end

-- the line of a delivery title was clicked: the Mage's own page of Wuber Eats
function Mod.Acts.courier()
	away.line(true)
	return call(W.Eats.OpenMage) == true
end

-- the line with the driver's news was clicked: its card, beside the window
function Mod.Acts.news()
	away.line()
	return UI.RankCard() ~= nil
end

-- the x of the line: it is not said again
function Mod.Acts.dismiss(arg)
	if arg.news then news("NewsSeen", arg.news) end
	away.line(true)
	return true
end

-- A click on the note about a driver, or its Ride button: that driver's page. It asks nobody; the page's own button does.
-- shown: the driver's key, or what the note said (Mod.Shown of UI.Rider.Cards): the page says it first when that is not true any more.
function Mod.Acts.driver(shown)
	local key = shown
	if type(shown) == "table" then key = shown.key end
	if not key then return false, "gone" end
	local d = UI.Driver(key)
	if d and d.state ~= "paused" then -- (a paused one's page asks nobody)
		local Cards = W.Mod("UI.Rider.Cards")
		return Cards.Acts.open(Cards.StillShown(type(shown) == "table" and shown or nil, d))
	end
	UI.Picked("request") -- (the player's own pick, so the page's first click counts)
	UI.Show("confirm", key)
	return true
end

-- The line for the guild was posted: not a second time, and the card goes
function Mod.Acts.shared(x)
	news("NewsShared", x)
	away.news()
	return true
end

-- [draw]

-- a moment's card, the portal at its top and what stands in it; and how
-- long the picture waits for the portal, how wide the light behind it is
local CARD = { wide = 312, portal = 136, medal = 76, pop = 0.15, light = 160 }

local line      -- the small line in the open window: a milestone or a level, or the driver's news
local rankCard  -- the driver's news, from a click: a new title, the first fare

-- One card in the middle of which stands a portal with what was earned in it, and under it what it is: a small line, a large one, a
-- quiet one. (The portal starts at the card's own top edge, beside the x; c.air holds its room in the column of UI.Float.)
local function moment(name, opts)
	opts.width = CARD.wide
	local c = UI.Float(name, opts)
	local pad, body = T.Look("pad.card"), c.column.body
	c.spot = CreateFrame("Frame", nil, c.card)
	c.spot:SetSize(CARD.portal, CARD.portal)
	c.spot:SetPoint("TOP", c, "TOP", 0, -pad)
	c.close = c.x
	c.portal = W.FX.Portal(c.spot, CARD.portal, { ring = true })
	if c.portal then c.portal:SetPoint("CENTER", c.spot, "CENTER") end
	c.air = CreateFrame("Frame", nil, body)
	c.air:SetSize(1, math.max(1, CARD.portal - c.x:GetHeight() + 4))
	c.column:Add(c.air)
	function c.line(size, tone, weight, gap)
		local fs = T.Text(body, size, tone, "CENTER", weight)
		c.column:Add(fs, { gap = gap })
		return fs
	end
	c.kicker = c.line("sub", "quiet", "medium", "gap.small")
	-- (the words stand over the light that plays round the picture, never under it)
	body:SetFrameLevel((N(c.spot:GetFrameLevel()) or 0) + 12)
	-- (the large line, one size smaller where it would need a second line)
	c.bigs = { c.line("display", "white", "bold", "gap.small"), c.line("title", "white", "bold", "gap.small") }
	c.sub = c.line("sub", "quiet", "regular", "gap.usual")
	return c
end

-- what stands in the portal: a medal with a glyph or a title's emblem. One of them at a time
local MAKE = {
	medal = function(c) return W.Mod("UI.Rider.Trips").Medal(c.spot, CARD.medal) end,
	emblem = function(c) return W.FX.TitleEmblem(c.spot, CARD.medal, CARD.medal) end,
}
local function stand(c, what)
	c.stands = c.stands or {}
	local f = c.stands[what] or MAKE[what](c)
	c.stands[what] = f
	for name, other in pairs(c.stands) do if name ~= what then other:Hide() end end
	if f and not f.placed then
		f.placed = true
		f:SetPoint("CENTER", c.spot, "CENTER")
		f:SetFrameLevel((N(c.spot:GetFrameLevel()) or 0) + 6) -- (over the portal's own lights)
	end
	c.hero = f
	if f then f:Show() end
	return f
end
-- the main button of a card that can come before Wuber's window was opened once: nobody has said yet that the new pictures are on, and a
-- light theme's gold would be brown (as in UI/Toasts.lua)
local function goldPill(parent, width)
	if T.HasArt() then T.GlassWindow(true) end
	return T.Pill(parent, "", "primary", width)
end
-- the gold tile: some milestones, the first fare
local function goldTile(t)
	T.SetIcon(t, "ms_tile_ride")
	t:SetTexture(T.MEDIA .. "fx\\marks_gold")
	t:SetTexCoord(W.FX.FrameCoords("marks_gold", 6))
	return true
end
local function paintMedal(m, tile, glyph, gold)
	m.paint = gold and tile:sub(1, 8) == "ms_tile_" and goldTile or nil
	m:SetMedal(tile, glyph, true)
end
local function medal(c, tile, glyph, gold)
	local m = stand(c, "medal")
	paintMedal(m, tile, glyph, gold)
	c.tile, c.icon = m.tile, m.glyph
end

local function words(c, d)
	local room = c.wide - 2 * T.Look("pad.card")
	local at = T.FitWidth(c.bigs[1], d.title) <= room and 1 or 2
	for i, fs in ipairs(c.bigs) do
		fs:SetText(i == at and d.title or "")
		fs:SetTextColor(T.RGB(d.top and "gold" or "white"))
	end
	c.head = c.bigs[at]
	c.kicker:SetText(d.kicker)
	c.sub:SetText(d.sub or "")
	c.data = d
end

-- A card comes on the screen, or is drawn again where it is: the portal opens, what was earned pops into it, light behind it. (No words
-- are ever scaled. Reduce motion: all of it stands there from the start.)
local function bring(c, light)
	local new = not c.open
	if new and c.portal then c.portal:Set({ open = 0 }) end
	c.column:Layout()
	if not c:Open(true) then return false end
	if not new then return true end
	c.since = now()
	if c.portal then c.portal:Set({ open = 1 }) end
	if c.hero then A.Pop(c.hero, 0.5, CARD.pop) end
	if light and T.FxLevel() ~= "off" then W.Safe("FX milestone", W.FX.Play, light, c.spot, { size = CARD.light }) end
	return true
end

-- A card can come under a mouse that is clicking the world. For the first half second none of its answers can be
-- pressed: a frame lies over the card's foot. UI.Cover is told, so the invisible button that posts to the guild isn't there either.
local HUSH = 0.5
local function hush(c)
	local over, h = c.column.foot, c.hush
	if not over then return end
	if not h then
		h = CreateFrame("Frame", nil, over) -- (not in the body's view: that clips, and the game ranks what is in it by its level)
		h:SetPoint("TOPLEFT", over, "TOPLEFT", 0, 0)
		h:SetPoint("BOTTOMRIGHT", over, "BOTTOMRIGHT", 0, 0)
		h:EnableMouse(true)
		h.wuberNoTip = true
		h:Hide()
		c.hush = h
		if type(UI.Cover) == "function" then UI.Cover(h, true) end
	end
	h:SetFrameLevel(math.min(10000, (N(over:GetFrameLevel()) or 0) + 60))
	local token = {}
	h.token = token
	h:Show()
	W.After(HUSH, function() if h.token == token then h:Hide() end end)
end

-- The line at the top of the open window, over its status line: a small picture, a few words, an x. The whole line is one button.
local CLICK = { medal = "trips", courier = "courier" } -- what a click on the line does (the driver's news: its card)
local LINE = { wide = 344, side = 10, high = 32, pic = 22, x = 20, gap = 8, up = 4, secs = 8, read = 3 }
-- (its place: the middle of the island. A look without a status line has less room above the page's buttons: there it stands right
-- over the window, inside the screen)
local function placeLine(f)
	local wide = math.min(LINE.wide, (N(ui.win:GetWidth()) or LINE.wide) - 2 * LINE.side)
	local room = wide - LINE.pic - LINE.x - 4 * LINE.gap
	local high = math.max(LINE.high, math.ceil(T.FitPart(f.words, room)) + 8)
	f:SetSize(wide, high)
	f.card:SetSize(wide, high)
	f:ClearAllPoints()
	if T.Look("clock") then f:SetPoint("TOP", ui.phone.island, "CENTER", 0, LINE.high / 2) -- (a second line of words grows it downwards: over it is the window's edge)
	else f:SetPoint("BOTTOM", ui.phone.status, "TOP", 0, LINE.up) end
end
local function buildLine()
	local f = CreateFrame("Button", "WuberNewsLine", ui.win)
	f:SetFrameLevel((N(ui.phone.status:GetFrameLevel()) or 0) + 20)
	f.card = T.Card(f, LINE.wide, LINE.high, { kind = "float", solid = true })
	f.card:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.pic = W.Mod("UI.Rider.Trips").Medal(f.card, LINE.pic)
	f.pic:SetPoint("LEFT", f, "LEFT", LINE.gap, 0)
	f.words = T.Text(f.card, "sub", "white", "LEFT", "medium")
	f.words:SetPoint("LEFT", f, "LEFT", LINE.gap * 2 + LINE.pic, 0)
	f.x = T.RoundButton(f.card, "close", LINE.x, "card")
	f.x:SetPoint("RIGHT", f, "RIGHT", -LINE.gap, 0)
	T.Tip(f.x, W.L["Close"])
	safeScript(f.x, "OnClick", function() if f.open then UI.Act(Mod, "dismiss", f.arg) end end)
	Try(f, "SetClampedToScreen", true)
	f:RegisterForClicks("LeftButtonUp")
	safeScript(f, "OnClick", function(self) if self.open then UI.Act(Mod, CLICK[self.arg.view] or "news") end end)
	T.Tip(f, function() return f.data.title end, function() return f.data.tip or W.L["Click to see more."] end, "ANCHOR_BOTTOM")
	W.Mod("UI.Phone").dragFrom(f) -- (the window is moved by its status line, which is under this)
	T.OnTheme(f, function(self) if self.open then placeLine(self) end end)
	f:Hide()
	return f
end
local function drawLine(arg)
	line = line or buildLine()
	local d = Mod.Data(arg)
	line.arg, line.data, line.open = arg, d, true
	ui.pop = line
	paintMedal(line.pic, d.tile or "ms_tile_ride", d.icon, d.gold)
	line.words:SetText(d.line)
	placeLine(line)
	A.FadeIn(line, 0.2)
	A.Pop(line.pic, 0.5, CARD.pop)
	return line
end
-- done: a milestone is not shown again (so too when it stood there long enough to read)
function away.line(done)
	if not (line and line.open) then return end
	done = done or line.token ~= nil and line.read == line.token
	if done and line.arg.entry then Mod.Acts.said(line.arg.entry) end
	line.open, line.token = nil, nil
	if line:IsVisible() then A.FadeOut(line, 0.2) else line:Hide() end
	W.After(0.5, UI.ShowNextPop)
end

-- The driver's news. c.view: "title" or "firstFare"; c.news: the engine's own piece of news
local HERO = {
	title = function(c, d)
		local id = W.FX.TitleForRung(d.rung, d.founder)
		local e = id and stand(c, "emblem")
		if e then e:SetTitle(id, false) end
		return d.top and "fare" or false, d.top and "milestone_gold" or "milestone"
	end,
	firstFare = function(c)
		medal(c, "ms_tile_ride", "coin", true)
		return "fare", "milestone_gold"
	end,
}
local function buildNews()
	local c = moment("WuberTitleCard", { what = "rank", near = "window", onClose = function() W.After(0.3, UI.ShowNextPop) end })
	c.tail = CreateFrame("Frame", nil, c.column.body) -- (some air between the words and the button)
	c.tail:SetSize(1, 2)
	c.bar = c.column:Add(T.Bar(c.column.body, CARD.wide - 2 * T.Look("pad.card"), 4, "fare"), { gap = "gap.big" })
	c.column:Add(c.tail, { gap = "gap.small" })
	-- the brag pill: the same dark pill every share pill is, never a colour of its own
	c.pill = T.Pill(c.column.foot, W.L["Tell the guild"], "dark", 140)
	c.column:Foot(c.pill)
	c.pill:Hide()
	UI.Share.Register(c.pill, function() return c.news and Mod.GuildLine(c.news) or nil end, {
		label = W.L["Tell the guild"], guild = true, onShared = function() UI.Act(Mod, "shared", c.news) end })
	-- (UI.Share shows and hides it by itself, as a group or a guild comes and goes: the card is laid out again, or it would lie on the words)
	for _, ev in ipairs({ "OnShow", "OnHide" }) do c.pill:HookScript(ev, function() if c.open then c.column:Layout() end end) end
	return c
end
local function paintNews(c, d)
	words(c, d)
	c.bar:SetShown(d.share ~= nil)
	if d.share then
		c.bar:SetValue(0)
		c.bar:SetValue(d.share, T.MayMove(c) ~= "off")
	end
	if d.shareTip then T.Tip(c.pill, W.L["Tell the guild"], d.shareTip) end
	UI.Share.Sync() -- (shows the pill, or not: no guild and no group, or the line was posted)
end
local function drawNews(view, x)
	rankCard = rankCard or buildNews()
	local c = rankCard
	c.view, c.news = view, x
	local d = Mod.Data({ view = view, news = x })
	local colour, light = HERO[view](c, d)
	if c.portal then c.portal:Set({ colour = colour }) end
	paintNews(c, d)
	if not bring(c, light) then return nil end
	hush(c)
	return c
end
function away.news() if rankCard then rankCard:Close() end end

-- [end]

---------------------------------------------------------------------------
-- Ride toasts and the minimap flash
---------------------------------------------------------------------------

-- (2.7.0) a gifted ride (Net.Rides): one line saying who gave it
local function giver(r) return W.ShowName(r.driver or "", "driver") end
W.Listen("GIFTED", function(r)
	-- (2.8.2) a guild ride on the house: said as that, not as a gift
	if type(r) == "table" and r.guildRide then UI.Toast(W.Lf("%s's guild ride: on the house", giver(r)), "paid") return end
	W.Print(W.Lf("%s gifted you this ride!", giver(r))) -- (3.0.0: the chat keeps it; the surprise is gone after 3 seconds)
	if W.modules["UI.Gift"] then return end -- (3.0.0) the surprise has a moment of its own (this line until the restart that brings its file)
	UI.Toast(W.Lf("%s gifted you this ride!", giver(r)), "paid")
end)
W.Listen("GIFT_NOPAY", function(r) UI.Toast(W.Lf("No need to pay: %s gifted this ride", giver(r)), "warn") end)

-- (3.0.0) Landed on a ride that was given before: no fare is due, so no window opens on the pay page. Without a page on the screen that says
-- who gave it, a toast does. A gift after the landing has its surprise now (its fare is noted after the ride is over).
local function giftLanded(rv)
	local G, kept = W.modules["UI.Gift"] and W.Mod("UI.Gift"), W.db and W.db.giftSaved
	if rv.state ~= "done" or not G or not G.Is(rv.raw) or rv.raw.restored or type(kept) ~= "table" or kept.id ~= rv.id or G.Near() then return nil end
	if UI.IsShown() and not UI.Closing() and ui.tab == "Ride" and not ui.settingsOpen then return nil end
	return W.Lf("%s gifted you this ride!", giver(rv.raw)), "paid"
end

-- What a change of the ride DOES, apart from what is said about it. Returns true when the ride really moved on.
local function rideMoved(rv)
	-- the flight cost is quoted while the rider is still where they booked from
	if rideActive(rv) and rv.rank <= RIDE_RANK.ingroup then UI.FlightQuote(rv) end
	if rv.state == "done" then UI.CountFlightSaved(rv) end
	local seen = ui.toasted[rv.id]
	local mark = rv.state .. (rv.portalUp and "+portal" or "")
	if seen == mark then return false end
	ui.toasted[rv.id] = mark
	ui.peek = nil -- the ride moved on: back to its screen
	return true
end

-- The driver said yes: heard once a ride, whatever comes first of it (the yes, the invite, or the group that Wuber joined by itself).
local asking -- the ride this client asked for, until then
local function hearYes(rv)
	if rv.state == "requesting" then
		asking = rv.id
	elseif asking ~= nil then
		if asking == rv.id and rideActive(rv) then W.Sound("yes") end
		asking = nil
	end
end

-- What keeps the driver's invite from the rider, said when it begins (the ride itself does not move on by it).
local function sayKeptOut(rv)
	-- (2.9.6) somebody else's group invite keeps the driver's out: said once for each of them
	local other = rideActive(rv) and RideMod.otherInvite(rv)
	if other and rv.raw.otherTold ~= other then
		rv.raw.otherTold = other
		local head, line = RideMod.otherInviteWords(rv, other)
		UI.Toast(head .. ". " .. line, "warn")
	end
	-- (2.9.6) and another group of their own does too
	local grouped = rideActive(rv) and RideMod.otherGroupLine(rv)
	if grouped and not rv.raw.groupLineTold then UI.Toast(grouped, "warn") end
	rv.raw.groupLineTold = grouped and true or nil
end

-- RIDE (UI.Window calls it): a toast that cannot be drawn stops nothing after it, so paying never waits for one
local asked -- the toast that asked for something last: to accept the summon, or for the fare
local function onRide()
	local rv = rideView()
	if rv and rv.raw then W.Safe("ride toast", sayKeptOut, rv) end
	if not rv or not rideMoved(rv) then return end
	hearYes(rv)
	W.Safe("ride toast", function()
		local due = UI.PayTotal and (rv.state == "paying" or rv.state == "arrived" and UI.TradeToCome()) and UI.PayTotal(rv) or nil
		local text, kind = Mod.RideNote(rv, due)
		if not text then text, kind = giftLanded(rv) end
		if asked and asked ~= text then UI.ToastGone(asked) end -- (landed, paid, or given away: it asks no longer)
		if text then UI.Toast(text, kind) end
		asked = (rv.portalUp or rv.state == "paying") and text or nil
	end)
	-- something still due: the app opens on the pay screen (UI.Rider.Pay; once per ride, not in combat)
	if rv.state == "arrived" and not rv.portalUp and UI.OpenForPay then UI.OpenForPay("arrived") end
	UI.FlashMinimap(rv.portalUp and not (ui.win and ui.win:IsShown()))
end


-- (2.9.5) Another addon that accepts summons by itself. Wuber never does that, so a rider who switched "Auto-accept my driver's
-- invite" off to check the fare is still taken along by it. While that addon's own switch is really on, one calm note says so and
-- where to switch it off: once a ride is booked (or, if that comes first, when the summon is up), after the ride's own notes, once
-- per addon (W.db.summonTold: the character it was said to; said again only after that character has seen its switch off).
-- Read only: nothing of theirs is ever changed.
local AS = { WAIT = 5, SEEN = 4, TRIES = 90, LOGIN = 10, loginAt = nil, on = false }
-- (a plain pcall: another addon's error is not written down as ours)
function AS.ask(fn, ...)
	if type(fn) ~= "function" then return nil end
	local fine, v = pcall(fn, ...)
	if fine then return W.Plain(v) end
	return nil
end
function AS.loaded(name)
	return AS.ask((type(C_AddOns) == "table" and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded, name) == true
end
-- isOn() -> true, false (its switch is off) or nil (not here, or not to be told)
AS.list = {
	-- (accepts at once out of a fight, else when it ends; it stands down while the game's gamepad screens are on)
	{ id = "naowh", name = "Naowh Forever", path = "/naowh > Dungeons & Groups > Group Tools > Accept Summons", isOn = function()
		if not AS.loaded("NaowhForever_QoL") then return nil end
		local ns = rawget(_G, "NaowhForever")
		local q = type(ns) == "table" and ns.QoLSettings
		local get = type(q) == "table" and q.Get
		local all, sw = AS.ask(get, "enabled"), AS.ask(get, "acceptSummons")
		if all == false or sw == false then return false end
		if all ~= true or sw ~= true or AS.ask(ns.GamepadStandDown) == true then return nil end
		return true
	end },
	-- (accepts 10 seconds after the summon came; its saved table holds the switch as it was at login)
	{ id = "leatrix", name = "Leatrix Plus", path = "/ltp > Automation > Accept summon", isOn = function()
		if not AS.loaded("Leatrix_Plus") then return nil end
		local d = rawget(_G, "LeaPlusDB")
		local v = type(d) == "table" and W.Plain(d.AutoAcceptSummon) or nil
		if v == "On" then return true elseif v == "Off" then return false end
		return nil
	end },
}
-- the first addon the rider has not been told about, or nil
function AS.next()
	local db = W.db
	if type(db) ~= "table" or db.autoAccept ~= false then return nil end
	local told = type(db.summonTold) == "table" and db.summonTold or {}
	for _, a in ipairs(AS.list) do
		local on = AS.ask(a.isOn)
		-- (not when the addon is only missing on this character, nor for another character: Naowh Forever keeps a profile for each)
		if on == false and told[a.id] == W.Me() then told[a.id] = nil end
		if on == true and not told[a.id] then return a end
	end
	return nil
end
-- a ride is booked and the rider has not travelled yet
function AS.due()
	local rv = rideView()
	return rv ~= nil and rideActive(rv) and rv.rank >= RIDE_RANK.accepted and rv.rank < RIDE_RANK.arrived
		and not (rv.raw and rv.raw.summonAccepted)
end
function AS.told(a)
	if type(W.db.summonTold) ~= "table" then W.db.summonTold = {} end
	W.db.summonTold[a.id] = W.Me()
end
function AS.step(left)
	local a = left > 0 and AS.due() and AS.next() or nil
	if not a then AS.on = false return end
	-- (never over the ride's own notes, nor where nobody can see it)
	local t
	if not UI.ToastShowing() and not UI.NpcWindowUp() and UI.MayOpen("toastnow") then
		t = UI.Toast(W.Lf("%s accepts summons for you. To check the fare first, switch that off: %s", a.name, a.path), "autosummon",
			function() AS.told(a) UI.Toggle(true) end)
	end
	if type(t) ~= "table" then W.After(1, function() AS.step(left - 1) end) return end
	t.tip = W.L["Click to open Wuber."]
	local text = t.message
	-- told only when it stayed up long enough to read (a ride note may take its place)
	W.After(AS.SEEN, function()
		if t.message == text and W.Plain(Try(t, "IsShown")) == true then AS.told(a) end
		AS.step(left - AS.SEEN)
	end)
end
W.OnLogin(function() AS.loginAt = now() end)
W.Listen("RIDE", function()
	if AS.on or not AS.loginAt or now() - AS.loginAt < AS.LOGIN then return end
	if not (AS.due() and AS.next()) then return end
	AS.on = true
	W.After(AS.WAIT, function() AS.step(AS.TRIES) end)
end)

---------------------------------------------------------------------------
-- When a card may come. One question for all of them
---------------------------------------------------------------------------

-- the game's own windows whose buttons take a summon, trade or pay: no card comes while one is open
local GAME_ASKS = { "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4", "TradeFrame", "SendMailFrame" }
function Mod.GameAsks()
	for _, name in ipairs(GAME_ASKS) do
		local f = rawget(_G, name)
		if type(f) == "table" and W.Plain(Try(f, "IsVisible")) == true then return true end
	end
	return false
end

-- Mod.Held() -> why nothing may be said in the open window now, or nil: "combat", "cast", "loading", "cinematic" (FX.MomentHeld), "game" (one
-- of its windows asks something), "shut" (no window), "npc", "ride" (a ride not ended: its own state stands there), "splash", "guide".
function Mod.Held()
	local why = W.FX.MomentHeld()
	if why then return why end
	if Mod.GameAsks() then return "game" end
	if not UI.IsShown() then return "shut" end
	if UI.NpcWindowUp() then return "npc" end -- (the interface is hidden: nobody would see it)
	if ui.splashing or ui.splash and not ui.splashed then return "splash" end
	if ui.coaching then return "guide" end
	local rv = rideView()
	return rv and not ENDED[rv.state] and "ride" or nil
end

-- asked again in a second, once however many ask
local waiting = {}
local function again(name, ask)
	if waiting[name] then return end
	waiting[name] = true
	W.After(1, function()
		waiting[name] = nil
		ask()
	end)
end

---------------------------------------------------------------------------
-- When they come and go: the line in the window, its card. (FX.Moments plays the ride's own effects.)
---------------------------------------------------------------------------

local function isUp(f) return f ~= nil and f.open == true end

-- A card on the screen goes away, not seen: it comes again when Mod.Held says so. For a cinematic (at once), a fight, and when the game
-- itself asks something (Accept summon, a trade): nothing of ours lies there then.
local function newsAside(atOnce)
	if not isUp(rankCard) then return end
	news("NewsUnseen", rankCard.news)
	if atOnce then rankCard:Hide() else rankCard:Close() end
end
local function stepAside(atOnce)
	away.line()
	newsAside(atOnce)
end
W.Listen("MAYOPEN_CLOSED", function(reason) stepAside(reason == "cinematic") end)
W.On("TRADE_SHOW", function() stepAside() end) -- (paying: at once, not with the next look)
local watching
local function watch()
	if watching then return end
	watching = true
	W.After(0.5, function()
		watching = nil
		if not isUp(rankCard) then return end
		if Mod.GameAsks() then return stepAside() end
		watch()
	end)
end

-- What is to be said next in the window: the oldest milestone not shown yet, else the driver's news (Drive.Rank keeps what was seen).
local NEWS = { { "title", "TitleNews" }, { "firstFare", "FirstFareNews" }, { "claim", "ClaimNews" } }
local function nextLine()
	local q = W.db and W.db.milestoneNews
	while type(q) == "table" and q[1] ~= nil do
		local e = q[1]
		if type(e) == "table" and S(e.id) then return { view = "medal", id = S(e.id), ids = e.ids, entry = e } end
		local E, rank = W.Eats, type(e) == "table" and N(e.mage)
		if rank and type(E) == "table" and type(E.TitleToast) == "function" and E.TitleToast(rank) then return { view = "courier", rank = rank, entry = e } end
		table.remove(q, 1)
	end
	for _, n in ipairs(NEWS) do
		local x = news(n[2])
		if x then return { view = n[1], news = x } end
	end
	return nil
end

local rung = setmetatable({}, { __mode = "k" }) -- the milestones that were heard

-- The next piece of news in the open window, if there is one and the moment is right. A milestone's line stays 8 seconds (longer under the
-- mouse) and counts as shown after 3; the driver's news stays until it is clicked or put away.
function UI.ShowNextPop()
	if not UI.IsShown() or isUp(line) or isUp(rankCard) then return end
	local arg = nextLine()
	if not arg then return end
	local why = Mod.Held()
	if why then
		if why ~= "shut" and why ~= "ride" then again("line", UI.ShowNextPop) end -- (the end of a ride is an event of its own)
		return
	end
	local token = {}
	drawLine(arg).token = token
	if not arg.entry then return end
	if arg.view == "medal" and not rung[arg.entry] then -- (once, also when the line comes again)
		rung[arg.entry] = true
		W.Sound("milestone", true)
	end
	W.After(LINE.read, function() if line.token == token and line:IsVisible() then line.read = token end end)
	local function over()
		if line.token ~= token then return end
		if W.Plain(line:IsMouseOver()) == true then return W.After(2, over) end
		away.line(true)
	end
	W.After(LINE.secs, over)
end

-- Celebrate(mainId, ids): the MILESTONE event, one line for all that came at once: a level-up wins, other new milestones are counted on it.
local function keep(entry)
	if not W.db then return end
	if type(W.db.milestoneNews) ~= "table" then W.db.milestoneNews = {} end
	table.insert(W.db.milestoneNews, entry)
	UI.ShowNextPop()
	UI.Refresh()
end
function UI.Celebrate(mainId, ids)
	mainId = S(mainId)
	if mainId then keep({ id = mainId, ids = ids }) end
end
W.Listen("EATS", function(what, rank) if what == "title" and N(rank) then keep({ mage = N(rank) }) end end)
-- the buyer's food is here
W.Listen("EATS", function(what, id)
	if what ~= "delivered" then return end
	local o = W.Eats.Order(id)
	if o and o.role == "buyer" then W.Sound("served") end
end)
-- WUBER HOUR begins: one bell, whoever rings it first (the driver's own note about it comes in the same moment). News: the quiet rules hold.
-- For somebody who is driving it is a driver's sound: "Driver sounds" on Fares only or Off keeps it silent, as it does that note.
local belledAt
function UI.HourBell()
	local DR, only = W.Drive, W.db and W.db.driverSounds
	if (only == "fares" or only == "off") and type(DR) == "table" and call(DR.IsOpen) == true then return end
	if belledAt and now() - belledAt < 5 then return end
	belledAt = now()
	W.Sound("hour", true)
end
W.Listen("WUBER_HOUR_CHANGED", function(_, new) if new == "active" then UI.HourBell() end end)

-- the window opens: what waits is said in it. It closes, or a ride begins: the line goes with it, and the driver's card with the ride
W.OnLogin(function()
	local win = ui.win
	if not win or type(win.HookScript) ~= "function" then return end
	win:HookScript("OnShow", function() W.After(0.6, UI.ShowNextPop) end)
	win:HookScript("OnHide", function() if isUp(line) then away.line() end end)
end)
W.Listen("RIDE", function()
	local rv = rideView()
	local on = rv and not ENDED[rv.state]
	if on then newsAside() end
	if not isUp(line) then return UI.ShowNextPop() end
	if on then away.line() end
end)

W.Listen("MILESTONE", function(mainId, ids) UI.Celebrate(mainId, ids) end)

-- Favourites and watched places coming online (Net merges them and keeps the rate limits).
local function onlineToast(kind, driver, count)
	local d = driverView(driver)
	if not d then return end -- (a fight no longer drops it: UI.Toast holds a background toast until UI.MayOpen says yes)
	count = N(count) or 1
	local bounty
	if kind ~= "fav" then
		-- a pinned bounty's place is served now: say so, once (Net.Bounty knows the place, and whether it was said); the bounty ends
		local B = W.Bounty
		bounty = B and call(B.IsFor, d.dest)
		if bounty and call(B.TellServed, bounty) == false then return end
	end
	local text = Mod.OnlineNote(kind, d, count, bounty ~= nil and bounty ~= false)
	local said = W.Mod("UI.Rider.Cards").Shown(nil, d)
	said.newAt = nil -- (the note stays as it came)
	local function open() UI.Act(Mod, "driver", said) end
	-- held back (a fight, a dungeon): said later only if the driver still drives
	local function still()
		local row = type(W.drivers) == "table" and W.drivers[d.key]
		local v = driverView(row)
		return v ~= nil and v.state == "open" and not row.told -- (a told row is hearsay: it announces nobody)
	end
	if kind == "fav" then
		-- (2.6.0) a favourite started driving: one quiet toast with a Ride button that opens the driver to book
		UI.Toast(text, "favonline", open, nil, { label = W.L["Ride"], tip = W.L["Click to see this driver and book a ride."], fn = open }, still)
		return
	end
	-- (3.0.0) the alert's own switch is on it: the bell that rang, of the place or of any driver
	local rang = UI.IsWatching(d.dest) and d.dest or UI.IsWatching(W.WATCH_ANY) and W.WATCH_ANY or nil
	local off = rang and { label = W.L["Turn alert off"], tip = W.Mod("UI.Rider.Booking").bellTip({ place = rang }), quiet = true,
		fn = function() UI.Act(Mod, "alertOff", d.dest) end }
	UI.Toast(text, kind, open, nil, off, still)
end
-- The rider's bounty ended because a driver serves the place now (Net.Bounty: BOUNTY("mine", nil,
-- "served", driverName, place)): one toast, whichever of this and WATCH_HIT comes first (W.Bounty.TellServed).
W.Listen("BOUNTY", function(kind, b, why, who, place)
	if kind ~= "mine" then return end
	if not b and why == "served" and S(place) and call(W.Bounty and W.Bounty.TellServed, place) ~= false then
		UI.Toast(W.Lf("%s now summons to %s.", S(who) and W.ShowName(S(who), "driver") or W.L["A driver"], W.PlaceLabel(place)), "watch")
	end
	UI.Refresh(true)
end)
W.Listen("FAV_ONLINE", function(driver, count) onlineToast("fav", driver, count) end)
W.Listen("WATCH_HIT", function(driver, count) onlineToast("watch", driver, count) end)

---------------------------------------------------------------------------
-- The driver's news: a new title, the first fare. One card for both, from a click on the line in the window; and the Pioneer Driver claim
---------------------------------------------------------------------------

-- x: a piece of news from Drive.Rank
local function tell(view, x)
	local f = drawNews(view, x)
	if not f then return nil end
	ui.rankCard = f -- (UI.MayOpen reads it: nothing else opens over it)
	news("NewsSeen", x)
	watch()
	return f
end

-- Shows the waiting new-title card if a rung >= 2 hasn't been seen yet, or the first-fare card.
function UI.RankCard()
	local x = news("TitleNews")
	if not x then return UI.FirstFareCard() end
	return tell("title", x)
end

-- Shows the waiting first-fare card once per character (never for a driver who already has a title),
-- or the Pioneer Driver claim when nothing else is waiting.
function UI.FirstFareCard()
	local x = news("FirstFareNews")
	if not x then return UI.PioneerClaimCard() end
	return tell("firstFare", x)
end

-- Opens the sheet with the Pioneer Driver claim while there is one to make (DR.ClaimNews): its line in the window was clicked. -> the sheet,
-- or nil. The line is then said no more; the Claim button on the Drive page stays (DR.ClaimDue).
function UI.PioneerClaimCard()
	local x = news("ClaimNews")
	if not x or not UI.Bug.OpenClaim() then return nil end
	news("NewsSeen", x)
	return UI.Bug.claimFrame
end

for _, ev in ipairs({ "DRIVE_NEWS", "DRIVE" }) do W.Listen(ev, function() UI.ShowNextPop() end) end

---------------------------------------------------------------------------
-- The one time the window opens by itself: Ride home, at the first login of a player who never had Wuber (no saved data on the account),
-- in the first quiet moment. W.db.firstOpen names the character it is still due for and is cleared before it opens, or once the player
-- has opened Wuber. A login that never gets quiet leaves it for that character's next one; a /reload never opens it.
---------------------------------------------------------------------------
local FIRST_QUIET = 5 -- seconds without a break in which nothing else is going on (so also the time after the login)
-- the game's windows that are not in its own places for windows (GetUIPanel tells those)
local GAME_WINDOWS = { "GameMenuFrame", "SettingsPanel", "FlightMapFrame", "TaxiFrame", "GossipFrame", "QuestFrame", "MerchantFrame", "MailFrame",
	"BankFrame", "AuctionHouseFrame", "AddonList", "ContainerFrameCombinedBags", "ContainerFrame1" }
local function gameWindowUp()
	for _, place in ipairs({ "left", "center", "right", "doublewide", "fullscreen" }) do
		if call(rawget(_G, "GetUIPanel"), place) then return true end
	end
	for _, name in ipairs(GAME_WINDOWS) do
		local f = rawget(_G, name)
		if type(f) == "table" and W.Plain(Try(f, "IsVisible")) == true then return true end
	end
	return Mod.GameAsks()
end
UI.Gate("first", { up = function() return false end, calm = true, offer = true })
local function firstOpen(quiet)
	if UI.Opens() > 0 then W.db.firstOpen = nil end
	if not W.db.firstOpen then return end
	local free = UI.MayOpen("first") and not W.InInstance() and not W.OnTaxi() and not gameWindowUp()
	quiet = free and quiet + 1 or 0
	if quiet <= FIRST_QUIET then return W.After(1, function() firstOpen(quiet) end) end
	W.db.firstOpen = nil
	UI.Show("home", nil, true)
end
W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin)
	if W.Plain(isInitialLogin) ~= true then return end
	if W.freshInstall then W.db.firstOpen = W.myKey end
	if W.db.firstOpen and W.db.firstOpen == W.myKey then firstOpen(0) end
end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.onRide = onRide
