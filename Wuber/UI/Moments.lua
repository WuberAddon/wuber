-- Module: UI.Moments
-- Purpose: the cards that come by themselves: a milestone or level (UI.Celebrate, UI.ShowNextPop), the driver's new title, first fare and
--   Pioneer Driver claim (UI.RankCard), a raincheck offered (UI.RaincheckOffer). Ride toasts and the minimap flash on RIDE (on arrival
--   with a fare due it asks UI.OpenForPay, from UI.Rider.Pay, to open the app on the pay screen), favourite/watch online toasts, the
--   note that another addon accepts summons by itself (AS).
-- API: UI.MilestoneIcon, UI.MilestoneTile, UI.MilestoneInfo, UI.ShowNextPop, UI.Celebrate, UI.RaincheckOffer, UI.RaincheckDate, UI.RankCard, UI.FirstFareCard, UI.PioneerClaimCard
-- Internals: Mod.Data, Mod.Acts, Mod.Held (why no card may come now), Mod.GameAsks, moment, bring, tell, stepAside, onRide
-- Uses: UI.Kit (UI.Float), UI.Rider.Ride
-- Later: UI.Share, UI.Rider.Trips (Medal), UI.Tips (NoteTabAsked), FX.Effects (FX.Portal, FX.TitleEmblem), FX.Moments (FX.MomentHeld)
-- Events: listens login, RIDE, MILESTONE, FAV_ONLINE, WATCH_HIT, BOUNTY, RAINCHECK, DRIVE_NEWS, DRIVE, MAYOPEN_CLOSED, On PLAYER_REGEN_ENABLED; fires (none);
--   gives Mod.popCount()
--   (the accessor UI.Window reads pops through), Mod.WhyMilestone() (/wuber why: a held card's reason)
-- Standalone: no
-- Test: tests/v3_moments/data_test.lua, tests/v3_moments/cards_test.lua, tests/ui/moments_test.lua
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

-- puts a card away, set by the drawing below: away.medal(), away.news(), away.offer(id): only while it shows that one; away.claim(): on to
-- the claim's second page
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

-- "25 Nov"
function UI.RaincheckDate(at)
	at = N(at)
	if not at or type(date) ~= "function" then return nil end
	local shownDate = W.Locale and W.Locale.ShortDate and W.Locale.ShortDate(at)
	if shownDate then return shownDate end
	local ok, text = pcall(date, "%d %b", at)
	if ok and type(text) == "string" then return (text:gsub("^0", "")) end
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
-- pay card and the strip ask for.
function Mod.RideNote(rv, due)
	local who, dest, price = rv.short, W.PlaceLabel(rv.dest), money(rv.price)
	if rv.portalUp then return W.Lf("Accept the summon to %s!", dest), "summon" end
	if rv.state == "accepted" then return W.Lf("%s accepted - %s to %s", who, price, dest), "found" end
	if rv.state == "invited" then
		if rv.raw and W.Plain(rv.raw.autoAccepted) == true then return W.Lf("Joining %s's group", who), "info" end
		return W.Lf("%s invited you. Accept the invite.", who), "info"
	end
	if rv.state == "arrived" then return W.Lf("You've arrived in %s", dest), "found" end
	if rv.state == "paying" then return W.Lf("Trade %s %s", rv.payto or who, due and due > 0 and money(due) or price), "info" end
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
	if bounty then return W.Lf("%s now summons to %s · %s. Your bounty ended.", d.short, place, price) end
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
		return "[Wuber] " .. myShortName() .. " just took their first Wuber fare (" .. money(x.copper) .. ")."
	end
	local n, title = x.n, x.title or "New title"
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

-- A milestone or a rider level. One card for all that came at once: the others are counted on it.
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
		out.kicker, out.title, out.sub = W.L["Level up"], W.Lf("You're a %s rider!", name), W.Lf("Drivers now see you as a %s rider.", name)
	else
		out.kicker, out.title, out.sub = W.L["Milestone"], W.Lf("%s unlocked!", S(m.name) or id), S(m.desc) or ""
	end
	if others > 0 then out.sub = out.sub .. " " .. W.Plural(others, "Plus %d more milestone.", "Plus %d more milestones.") end
	out.tipTitle, out.tip = W.L["Nice one!"], W.L["Click to see your trips and milestones."]
end

-- A new title of the driver, their first fare. (A title is an English id from W.RANKS, compared and posted in English: translated only here.)
local function titleInto(out, x)
	out.kicker, out.title, out.sub = W.L["New title"], W.L[x.title or "New title"], W.Lf("%s verified summons", x.n)
	out.rung, out.founder, out.top = x.rung, mine("IsCreator"), x.rung >= (W.TOP_RANK_RUNG or 9)
	out.shareTip = W.L["Posts one line in guild chat, on this click: your new title and your verified summons. Party or raid chat when you have no guild. Once for each title."]
end
local function fareInto(out, x)
	out.kicker = W.L["First fare!"]
	out.title = W.Lf("%s from %s", money(x.copper), x.who and W.ShowName(x.who, "rider") or "Rider")
	out.sub = W.Lf("%s \194\183 %s of %s to %s", W.L[x.title], x.n, x.nextAt, W.L[x.nextTitle])
	out.share = x.nextAt > 0 and math.min(1, x.n / x.nextAt) or nil
	out.shareTip = W.L["Posts one line in guild chat, on this click: your first Wuber fare. Party or raid chat when you have no guild. Once per character."]
end

-- The Pioneer Driver claim: the question, and after "Show my claim" what the driver takes a picture of (with the whole name).
local function claimInto(out, x, open)
	out.kicker = W.L["Pioneer Driver"]
	if not open then
		out.title, out.sub = W.Plural(x.n, "%d confirmed summon.", "%d confirmed summons."), W.L["You can claim a Pioneer Driver place."]
		out.claim = { label = W.L["Show my claim"], act = "claim" }
		return
	end
	local rs = type(W.Ruleset) == "function" and S(call(W.Ruleset)) or nil
	out.title = S(W.myName) or myShortName()
	out.ruleset = rs and rs ~= "" and W.Lf("Realm type: %s", rs) or W.L["Realm type: not known. Please write it in your post."]
	out.count = W.Plural(x.n, "Confirmed summon: %d", "Confirmed summons: %d")
	out.when = type(date) == "function" and date("%Y-%m-%d") or ""
	out.note = W.L["Post a picture of this card in the Wuber Discord's pioneers channel."]
end

-- A raincheck a driver offers: one summon at no charge. It counts only once the driver's Wuber has heard the Accept.
local function offerInto(out, rc)
	local id = S(rc.id)
	local cover, untilDay = N(rc.cover), UI.RaincheckDate(rc.expires)
	out.id, out.who = id, S(rc.driver) and W.ShowName(S(rc.driver), "driver") or S(rc.service) or W.L["Your driver"]
	out.kicker, out.title = W.L["Raincheck"], W.Lf("%s offers a raincheck", out.who)
	if cover and untilDay then out.sub = W.Lf("One summon at no charge, up to %s, until %s.", money(cover), untilDay)
	elseif cover then out.sub = W.Lf("One summon at no charge, up to %s.", money(cover))
	elseif untilDay then out.sub = W.Lf("One summon at no charge, until %s.", untilDay)
	else out.sub = W.L["One summon at no charge."] end
	out.yes = { label = W.L["Accept"], act = "accept", arg = { id = id, who = out.who },
		tip = W.L["Your next summon from this crew costs nothing, up to the amount shown. Nothing is paid back in gold."] }
	out.no = { label = W.L["No thanks"], act = "decline", arg = id, tip = W.L["Turn it down. Nothing changes."] }
end

local VIEW = {
	medal = function(out, arg) medalInto(out, arg.id, arg.ids) end,
	title = function(out, arg) titleInto(out, arg.news) end,
	firstFare = function(out, arg) fareInto(out, arg.news) end,
	claim = function(out, arg) claimInto(out, arg.news, arg.open) end,
	raincheck = function(out, arg) offerInto(out, arg.offer) end,
}
-- Mod.Data(arg, out) -> out: kicker, title, sub (the words of every card, large to small) and what its kind has besides.
--   arg.view  "medal" { id, ids }; "title", "firstFare" { news }; "claim" { news, open }; "raincheck" { offer }. news: Drive.Rank's own
function Mod.Data(arg, out)
	out = out or {}
	for k in pairs(out) do out[k] = nil end
	out.view = arg.view
	VIEW[arg.view](out, arg)
	return out
end

-- The newest raincheck offer that waits for an answer, or nil.
function Mod.NextOffer()
	local R = W.Raincheck
	local list = type(R) == "table" and call(R.Mine) or nil
	local answered = ui.rcSeen or {}
	for _, rc in ipairs(type(list) == "table" and list or {}) do
		local id = type(rc) == "table" and S(rc.id)
		if id and S(rc.state) == "offered" and not answered[id] then return rc end
	end
	return nil
end

-- [acts]

Mod.Acts = {}

-- the card of a milestone was clicked: Wuber on its Trips tab
function Mod.Acts.trips()
	away.medal()
	UI.Toggle(true)
	if ui.settingsOpen and UI.CloseSettings then UI.CloseSettings(true) end -- (it would stay up over the Trips tab)
	UI.SelectTab("Trips")
	-- the tap asked for Trips: the first-open login tip must not move the phone to Home
	local tips = W.Mod("UI.Tips")
	if type(tips) == "table" and type(tips.NoteTabAsked) == "function" then tips.NoteTabAsked() end
	return true
end

-- A click on the note about a driver, or its Ride button: that driver's page. It asks nobody; the page's own button does.
function Mod.Acts.driver(key)
	if not key then return false, "gone" end
	UI.Picked("request") -- (the player's own pick, so the page's first click counts)
	UI.Show("confirm", key)
	return true
end

-- "Show my claim": the card says who, where and how many. Nothing is sent: the driver takes a picture.
function Mod.Acts.claim()
	away.claim()
	return true
end

-- The line for the guild was posted: not a second time, and the card goes
function Mod.Acts.shared(x)
	news("NewsShared", x)
	away.news()
	return true
end

-- The answer to a raincheck offer goes to its driver, for the offer that was drawn. What came of an Accept is said when Net.Raincheck
-- knows it (the RAINCHECK listener below); one that could not be sent (three held already) leaves the offer open.
local function answered(id)
	ui.rcSeen = ui.rcSeen or {}
	ui.rcSeen[id] = true
end
function Mod.Acts.accept(offer)
	local R, id = W.Raincheck, type(offer) == "table" and offer.id
	if not id or type(R) ~= "table" then away.offer() return false, "gone" end
	local sent = call(R.Accept, id)
	if sent then
		answered(id)
		ui.rcKept = ui.rcKept or {}
		ui.rcKept[id] = offer.who or W.L["this crew"]
	else
		UI.Toast(W.L["Couldn't answer right now"], "warn")
	end
	away.offer(id)
	if sent then return true end
	return false, "unsent"
end
function Mod.Acts.decline(id)
	local R = W.Raincheck
	if not id or type(R) ~= "table" then away.offer() return false, "gone" end
	call(R.Decline, id)
	answered(id)
	away.offer(id)
	return true
end

-- [draw]

-- a moment's card, the portal at its top and what stands in it; an offer's card, its smaller portal and the medal in that; and how
-- long the picture waits for the portal, how wide the light behind it is
local CARD = { wide = 312, portal = 136, medal = 76, badge = 70, offer = 310, small = 58, gift = 34, pop = 0.15, light = 160 }

local medalCard -- a milestone or a level
local rankCard  -- the driver's news: a new title, the first fare, the Pioneer Driver claim
local offerFrame, offerCard -- a raincheck offered: the sheet in the open window, the card while it is shut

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

-- what stands in the portal: a medal with a glyph, a title's emblem, the Pioneer Driver badge. One of them at a time
local MAKE = {
	medal = function(c) return W.Mod("UI.Rider.Trips").Medal(c.spot, CARD.medal) end,
	emblem = function(c) return W.FX.TitleEmblem(c.spot, CARD.medal, CARD.medal) end,
	badge = function(c) return T.PioneerBadge(c.spot, "driver", CARD.badge) end,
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
-- the gold tile: a VIG's milestones, the first fare
local function goldTile(t)
	T.SetIcon(t, "ms_tile_ride")
	t:SetTexture(T.MEDIA .. "fx\\marks_gold")
	t:SetTexCoord(W.FX.FrameCoords("marks_gold", 6))
	return true
end
local function medal(c, tile, glyph, gold)
	local m = stand(c, "medal")
	m.paint = gold and tile:sub(1, 8) == "ms_tile_" and goldTile or nil
	m:SetMedal(tile, glyph, true)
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
	if not c:Open() then return false end
	if not new then return true end
	c.since = now()
	if c.portal then c.portal:Set({ open = 1 }) end
	if c.hero then A.Pop(c.hero, 0.5, CARD.pop) end
	if light and T.FxLevel() ~= "off" then W.Safe("FX milestone", W.FX.Play, light, c.spot, { size = CARD.light }) end
	return true
end

-- A card can come under a mouse that is clicking the world. For the first half second, and again when another offer takes the place of
-- the one that was read, none of its answers can be pressed: a frame lies over the card's foot, over the whole sheet in the window (a
-- click beside that one closes it). UI.Cover is told, so the invisible button that posts to the guild isn't there either.
local HUSH = 0.5
local function hush(c, head)
	local over, h = head and c or c.column.foot, c.hush
	if not over then return end
	if not h then
		h = CreateFrame("Frame", nil, over) -- (not in the body's view: that clips, and the game ranks what is in it by its level)
		h:SetPoint("TOPLEFT", over, "TOPLEFT", 0, -(head or 0))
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

-- A milestone or a level. The whole card is one button. (Drawn over everything: a card that rises later must not take its tap.)
local function buildMedal()
	local c = moment("WuberMilestoneCard", { what = "milestone", near = "top", layer = "TOOLTIP", onClose = function() W.After(0.3, UI.ShowNextPop) end })
	safeScript(c, "OnMouseUp", function(self, button)
		if button ~= "LeftButton" or now() - (self.since or 0) < 0.4 then return end -- (it came under a mouse that was clicking the world)
		UI.Act(Mod, "trips")
	end)
	T.Tip(c, function() return c.data and c.data.tipTitle end, function() return c.data and c.data.tip end)
	return c
end
local function drawMedal(d)
	medalCard = medalCard or buildMedal()
	local c = medalCard
	ui.pop = c
	medal(c, d.tile or "ms_tile_ride", d.icon, d.gold)
	words(c, d)
	-- (2.6.5) the light round a ride milestone is gold for the founder as well as for a VIG
	local gold = d.gold or (type(W.FX.RiderGold) == "function" and W.FX.RiderGold())
	if c.portal then c.portal:Set({ colour = gold and "fare" or false }) end
	if not bring(c, gold and "milestone_gold" or "milestone") then return nil end
	if (N(c:GetFrameLevel()) or 0) < 900 then c:SetFrameLevel(900) end
	return c
end
function away.medal() if medalCard then medalCard:Close() end end

-- The driver's news. c.view: "title", "firstFare" or "claim"; c.news: the engine's own piece of news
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
	claim = function(c)
		stand(c, "badge")
		return "coupon", "milestone"
	end,
}
local function buildNews()
	local c = moment("WuberTitleCard", { what = "rank", near = "window", onClose = function() W.After(0.3, UI.RankCard) end })
	c.tail = CreateFrame("Frame", nil, c.column.body) -- (some air between the words and the button)
	c.tail:SetSize(1, 2)
	c.bar = c.column:Add(T.Bar(c.column.body, CARD.wide - 2 * T.Look("pad.card"), 4, "fare"), { gap = "gap.big" })
	-- the claim's second page: what the driver takes a picture of
	c.count = c.line("body", "white", "medium", "gap.big")
	c.ruleset = c.line("sub", "white", "regular", "gap.small")
	c.when = c.line("sub", "quiet", "regular", "gap.small")
	c.note = c.line("caption", "quiet", "regular", "gap.big")
	c.column:Add(c.tail, { gap = "gap.small" })
	-- the brag pill: the same dark pill every share pill is, never a colour of its own
	c.pill = T.Pill(c.column.foot, W.L["Tell the guild"], "dark", 140)
	c.claimBtn = goldPill(c.column.foot, 140)
	c.column:Foot(c.pill)
	c.column:Foot(c.claimBtn)
	c.pill:Hide()
	UI.Share.Register(c.pill, function() return c.news and c.view ~= "claim" and Mod.GuildLine(c.news) or nil end, {
		label = W.L["Tell the guild"], guild = true, onShared = function() UI.Act(Mod, "shared", c.news) end })
	-- the claim, from its question to its page (UI.PioneerClaimCard returns this card)
	function c.showDetails(self) if self.view == "claim" and not self.opened then UI.Act(Mod, "claim") end end
	return c
end
local function paintNews(c, d)
	words(c, d)
	c.bar:SetShown(d.share ~= nil)
	if d.share then
		c.bar:SetValue(0)
		c.bar:SetValue(d.share, T.MayMove(c) ~= "off")
	end
	c.count:SetText(d.count or "")
	c.ruleset:SetText(d.ruleset or "")
	c.when:SetText(d.when or "")
	c.note:SetText(d.note or "")
	c.claimBtn:SetShown(d.claim ~= nil)
	if d.claim then c.claimBtn:Offer(d.claim, Mod) end
	if d.shareTip then T.Tip(c.pill, W.L["Tell the guild"], d.shareTip) end
	UI.Share.Sync() -- (shows the pill, or not: no guild and no group, or the line was posted)
end
local function drawNews(view, x)
	rankCard = rankCard or buildNews()
	local c = rankCard
	c.view, c.news, c.opened = view, x, nil
	local d = Mod.Data({ view = view, news = x })
	local colour, light = HERO[view](c, d)
	if c.portal then c.portal:Set({ colour = colour }) end
	paintNews(c, d)
	if not bring(c, light) then return nil end
	hush(c)
	return c
end
function away.news() if rankCard then rankCard:Close() end end
function away.claim()
	local c = rankCard
	if not (c and c.open and c.view == "claim") then return end
	c.opened = true
	paintNews(c, Mod.Data({ view = "claim", news = c.news, open = true }))
	c.column:Layout()
end

-- A raincheck offered: a small portal with the present in it, who offers what beside it, and the two answers
local function offerParts(f)
	local h = CreateFrame("Frame", nil, f.column.body)
	h.portal = W.FX.Portal(h, CARD.small, { ring = true })
	h.medal = W.Mod("UI.Rider.Trips").Medal(h, CARD.gift)
	h.medal:SetMedal("ms_tile_ride", "gift", true)
	h.medal:SetFrameLevel((N(h:GetFrameLevel()) or 0) + 6)
	h.words = CreateFrame("Frame", nil, h)
	local col, gap = T.Column(h.words, { pad = 0, gap = "gap.small", width = CARD.offer }), T.Look("gap.big")
	f.head = T.Text(col.body, "heading", "white", "LEFT", "bold")
	f.sub = T.Text(col.body, "sub", "quiet", "LEFT", "regular")
	col:Add(f.head)
	col:Add(f.sub)
	function h.Fit(_, width)
		local wide = width - CARD.small - gap
		local tall = col:Fit(wide)
		local all = math.max(CARD.small, tall)
		h:SetHeight(all)
		h.words:SetSize(wide, tall)
		T.PlaceOnce(h.words, "TOPLEFT", h, "TOPLEFT", CARD.small + gap, -math.floor((all - tall) / 2))
		if h.portal then T.PlaceOnce(h.portal, "LEFT", h, "LEFT", 0, 0) end
		T.PlaceOnce(h.medal, "CENTER", h, "LEFT", CARD.small / 2, 0)
		return all + 4 -- (the tail of a "g" in the last line, over the buttons)
	end
	f.column:Add(h)
	f.hero = h
	-- the home map's location pill steps aside while it shows (HomeMap reads ui.rcOffer)
	local function redraw()
		UI.Refresh(true)
		if not W.InCombat() then W.Safe("secure", UI.SyncSecure) end
	end
	f:HookScript("OnShow", redraw)
	f:HookScript("OnHide", redraw)
	return f
end

-- (E3b-09) the room under the raincheck sheet: the tab bar's height, or 0 while the bar is away (the live ride page)
local function sheetFoot() return UI.TabsHidden() and 0 or UI.TABBAR_H or 56 end

-- (E3b-01) the holder is the whole screen from the window's top down to the tab bar (or the foot): the dim lies over
-- the page whole, the header zone too, so no page row is cut by the sheet's edge; the dim's header strip takes no
-- mouse (T.Sheet opts.head), so the header's buttons stay usable
local function placeOffer(f)
	f.foot = sheetFoot()
	f.holder:ClearAllPoints()
	f.holder:SetPoint("TOPLEFT", f.host, "TOPLEFT", 0, 0)
	f.holder:SetPoint("BOTTOMRIGHT", f.host, "BOTTOMRIGHT", 0, f.foot)
end

local function buildOffer()
	-- a holder above everything the window draws (home cards sit in a higher strata than the window itself)
	local holder = CreateFrame("Frame", nil, ui.win)
	holder:SetFrameStrata("FULLSCREEN_DIALOG")
	holder:SetFrameLevel(400)
	local f = T.Sheet(holder, nil, W.L["Raincheck"], { head = UI.HEAD_H or 56 })
	f.host, f.holder = ui.win, holder
	placeOffer(f)
	-- (design 2) the sheet rests on the tab bar (or the foot while the bar is away) and the tabs stay free; a tab
	-- click closes the offer as its x would
	local tab
	holder:SetScript("OnUpdate", function()
		if not f.open then tab = nil return end
		if f.foot ~= sheetFoot() then placeOffer(f) end
		if tab == nil then tab = ui.tab or false end
		if (ui.tab or false) ~= tab then tab = nil f:Close() end
	end)
	offerParts(f)
	f.yes, f.no = f:MainButton(""), f:Link("")
	return f
end

local function buildOfferCard()
	local f = UI.Float("WuberRaincheckCard", { what = "raincheck", near = "top", width = CARD.offer, title = W.L["Raincheck"] })
	offerParts(f)
	f.close = f.x
	f.yes, f.no = goldPill(f.column.foot, 120), T.Pill(f.column.foot, "", "dark", 90)
	f.column:Foot(f.column:Row({ f.yes, f.no }, { fill = f.yes }))
	return f
end

local function drawOffer(d)
	local inApp = ui.win ~= nil and ui.win:IsShown() == true
	if inApp and not (offerFrame and offerFrame.host == ui.win) then offerFrame = buildOffer() end
	if not inApp then offerCard = offerCard or buildOfferCard() end
	local f, second = inApp and offerFrame or offerCard, inApp and offerCard or offerFrame
	if second and second.open then second:Close(true) end
	local other = f.id ~= d.id
	f.data, f.id, f.who = d, d.id, d.who
	f.head:SetText(d.title)
	f.sub:SetText(d.sub)
	f.yes:Offer(d.yes, Mod)
	f.no:Offer(d.no, Mod)
	ui.rcOffer = f
	if f.open and f:IsShown() then
		f.column:Layout()
		if other then hush(f, inApp and (UI.HEAD_H or 56)) end
		return f
	end
	if f.hero.portal then f.hero.portal:Set({ open = 0 }) end
	if inApp then
		placeOffer(f)
		f:Open()
	else
		f.column:Layout()
		if not f:Open() then return nil end
	end
	if f.hero.portal then f.hero.portal:Set({ open = 1 }) end
	hush(f, inApp and (UI.HEAD_H or 56))
	return f
end
-- (only while the card still shows that offer: answering can bring the next one on it)
function away.offer(id)
	local f = ui.rcOffer
	if f and (id == nil or f.id == id) then f:Close() end
end

-- [end]

---------------------------------------------------------------------------
-- Ride toasts and the minimap flash
---------------------------------------------------------------------------

-- (2.7.0) a gifted ride (Net.Rides): the paid flash (FX.Moments) and one line saying who gave it
local function giver(r) return W.ShowName(r.driver or "", "driver") end
W.Listen("GIFTED", function(r)
	-- (2.8.2) a guild ride on the house: said as that, not as a gift
	if type(r) == "table" and r.guildRide then UI.Toast(W.Lf("%s's guild ride: on the house", giver(r)), "paid") return end
	UI.Toast(W.Lf("%s gifted you this ride!", giver(r)), "paid")
end)
W.Listen("GIFT_NOPAY", function(r) UI.Toast(W.Lf("No need to pay: %s gifted this ride", giver(r)), "warn") end)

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

-- RIDE (UI.Window calls it): a toast that cannot be drawn stops nothing after it, so paying never waits for one
local function onRide()
	local rv = rideView()
	if not rv or not rideMoved(rv) then return end
	W.Safe("ride toast", function()
		local text, kind = Mod.RideNote(rv, rv.state == "paying" and UI.PayTotal and UI.PayTotal(rv) or nil)
		if text then UI.Toast(text, kind) end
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

-- Mod.Held(what) -> why that card may not come now, or nil: "combat", "cast", "loading", "cinematic" (FX.MomentHeld), "game" (one of its
-- windows asks something), "ride" (a ride not ended: a milestone and the driver's news wait for it), or what UI.MayOpen(what) says.
function Mod.Held(what)
	local why = W.FX.MomentHeld()
	if why then return why end
	if Mod.GameAsks() then return "game" end
	if what ~= "raincheck" then
		local rv = rideView()
		if rv and not ENDED[rv.state] then return "ride" end
	end
	local okNow, reason = UI.MayOpen(what)
	if not okNow then return reason or "other" end
	return nil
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
-- The cards that come by themselves: a milestone, the driver's news, a raincheck offered. (FX.Moments plays the ride's own effects.)
---------------------------------------------------------------------------

local function isUp(f) return f ~= nil and f.open == true end

-- A card on the screen goes away, not seen: it comes again when Mod.Held says so. For a cinematic (at once), a fight, and when the game
-- itself asks something (Accept summon, a trade): nothing of ours lies there then. The sheet in the open window stays with its window.
local pops = {}
local function stepAside(atOnce)
	if isUp(medalCard) then
		table.insert(pops, 1, medalCard.arg) -- (its 7 seconds are void)
		medalCard.token = nil
		if atOnce then medalCard:Hide() else medalCard:Close() end
		again("medal", UI.ShowNextPop)
	end
	if isUp(rankCard) then
		news("NewsUnseen", rankCard.news)
		if atOnce then rankCard:Hide() else rankCard:Close() end
	end
	if isUp(offerCard) then
		if atOnce then offerCard:Hide() else offerCard:Close() end
		again("offer", UI.RaincheckOffer)
	end
end
W.Listen("MAYOPEN_CLOSED", function(reason) stepAside(reason == "cinematic") end)
local watching
local function watch()
	if watching then return end
	watching = true
	W.After(0.5, function()
		watching = nil
		if not (isUp(medalCard) or isUp(rankCard) or isUp(offerCard)) then return end
		if Mod.GameAsks() then return stepAside() end
		watch()
	end)
end

function UI.ShowNextPop()
	if isUp(medalCard) or #pops == 0 then return end
	if Mod.Held("milestone") then return again("medal", UI.ShowNextPop) end
	local arg = table.remove(pops, 1)
	local c = drawMedal(Mod.Data(arg))
	if not c then
		table.insert(pops, 1, arg)
		return again("medal", UI.ShowNextPop)
	end
	W.Sound(888) -- the level-up fanfare
	local token = {}
	c.arg, c.token = arg, token
	W.After(7, function() if c.token == token then away.medal() end end)
	watch()
end

-- Celebrate(mainId, ids): the MILESTONE event. One card: a level-up wins, other new
-- milestones are mentioned on it.
function UI.Celebrate(mainId, ids)
	mainId = S(mainId)
	if not mainId then return end
	pops = { { view = "medal", id = mainId, ids = ids } } -- one pop slot: the newest wins
	UI.ShowNextPop()
	UI.Refresh()
end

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
	local function open() UI.Act(Mod, "driver", d.key) end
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
	UI.Toast(text, kind, open, nil, nil, still)
end
-- The rider's bounty ended because a driver serves the place now (Net.Bounty: BOUNTY("mine", nil,
-- "served", driverName, place)): one toast, whichever of this and WATCH_HIT comes first (W.Bounty.TellServed).
W.Listen("BOUNTY", function(kind, b, why, who, place)
	if kind ~= "mine" then return end
	if not b and why == "served" and S(place) and call(W.Bounty and W.Bounty.TellServed, place) ~= false then
		UI.Toast(W.Lf("%s now summons to %s. Your bounty ended.", S(who) and W.ShowName(S(who), "driver") or W.L["A driver"], W.PlaceLabel(place)), "watch")
	end
	UI.Refresh(true)
end)
W.Listen("FAV_ONLINE", function(driver, count) onlineToast("fav", driver, count) end)
W.Listen("WATCH_HIT", function(driver, count) onlineToast("watch", driver, count) end)

---------------------------------------------------------------------------
-- A raincheck offered: a sheet in the open window, a card at the top of the screen while it is shut.
---------------------------------------------------------------------------

-- Shows the newest raincheck offer the rider hasn't answered (W.Raincheck.Mine(), state "offered").
function UI.RaincheckOffer()
	local rc = Mod.NextOffer()
	if not rc then return nil end
	local f = not Mod.Held("raincheck") and drawOffer(Mod.Data({ view = "raincheck", offer = rc })) or nil
	if f then watch() else again("offer", UI.RaincheckOffer) end
	return f
end

-- (round 34) an Accept the driver got: "kept"; one lost ("No player named"): "offer" again, the card comes back
W.Listen("RAINCHECK", function(op, id)
	local who = ui.rcKept and id and ui.rcKept[id]
	if who and (op == "kept" or op == "offer") then
		ui.rcKept[id] = nil
		if op == "kept" then
			UI.Toast(W.Lf("Raincheck kept: one summon at no charge from %s", who), "found")
		else
			if ui.rcSeen then ui.rcSeen[id] = nil end
			UI.Toast(W.L["Couldn't answer right now"], "warn")
		end
	end
	UI.RaincheckOffer()
end)

-- a /reload or a login inside the offer's 30 minutes: the saved offer comes back once (the event above fired before)
local offerLoginDone
W.On("PLAYER_ENTERING_WORLD", function()
	if offerLoginDone then return end
	offerLoginDone = true
	W.After(5, function() W.Safe("raincheckLogin", UI.RaincheckOffer) end)
end)

---------------------------------------------------------------------------
-- The driver's news: a new title, the first fare, the Pioneer Driver claim. One card for all three, one after the other
---------------------------------------------------------------------------

-- x: a piece of news from Drive.Rank. A new title may take the place of a claim that is on the screen: that one comes again.
local function tell(view, x)
	local why = Mod.Held("rank")
	local free = not isUp(rankCard) or view == "title" and rankCard.view == "claim"
	if why or not free or isUp(medalCard) or isUp(offerFrame) or isUp(offerCard) then
		again("news", UI.RankCard)
		return nil
	end
	if isUp(rankCard) then news("NewsUnseen", rankCard.news) end
	local f = drawNews(view, x)
	if not f then
		again("news", UI.RankCard)
		return nil
	end
	ui.rankCard = f -- (UI.MayOpen reads it: nothing else opens over it)
	news("NewsSeen", x)
	watch()
	return f
end

-- Shows the waiting new-title card if a rung >= 2 hasn't been seen yet, or the first-fare card.
function UI.RankCard()
	local x = news("TitleNews")
	if not x then return UI.FirstFareCard() end
	return tell("title", x) and rankCard or nil
end

-- Shows the waiting first-fare card once per character (never for a driver who already has a title),
-- or the Pioneer Driver claim card when nothing else is waiting.
function UI.FirstFareCard()
	local x = news("FirstFareNews")
	if not x then return UI.PioneerClaimCard() end
	return tell("firstFare", x)
end

-- Shows the Pioneer Driver claim card, once per character, while there is a claim (DR.ClaimNews).
function UI.PioneerClaimCard()
	local x = news("ClaimNews")
	return x and tell("claim", x) or nil
end

W.Listen("DRIVE_NEWS", function()
	UI.RankCard()
end)

W.Listen("DRIVE", function()
	UI.RankCard()
end)

W.On("PLAYER_REGEN_ENABLED", function() W.After(1, UI.RankCard) end)

W.OnLogin(function()
	UI.RankCard()
end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.onRide = onRide
-- pops is rebound (UI.Celebrate keeps one pop slot), so UI.Window reads its length through this
function Mod.popCount() return #pops end

-- (REC-01) /wuber why: the milestone / level-up card held back right now (UI.ShowNextPop's own
-- rules, read only), or nil when none waits
local POP_WHY = W.LWords(function() return {
	up = W.L["Milestone card: waits until the card on screen closes."],
	combat = W.L["Milestone card: waits until combat ends."],
	ride = W.L["Milestone card: waits until your ride ends."],
} end)
function Mod.WhyMilestone()
	if #pops == 0 then return nil end
	if isUp(medalCard) then return POP_WHY.up end
	local why = Mod.Held("milestone")
	return why and POP_WHY[why == "game" and "up" or why] or nil -- (a cast, a loading screen: a few seconds, nothing is said)
end
