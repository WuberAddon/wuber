-- Module: UI.Moments
-- Purpose: Ride toasts and minimap flash on RIDE (on arrival with a fare due it asks UI.OpenForPay,
--   from UI.Rider.Pay, to open the app on the pay screen), the milestone / level-up pop card (UI.Celebrate,
--   UI.ShowNextPop), favourite/watch online toasts, the note that another addon accepts summons by itself (AS).
-- API: UI.MilestoneIcon, UI.MilestoneTile, UI.MilestoneInfo, UI.ShowNextPop, UI.Celebrate, UI.RaincheckOffer, UI.RaincheckDate, UI.RankCard, UI.FirstFareCard, UI.PioneerClaimCard
-- Internals: onRide (rideMoved, rideToast), buildOffer, buildOfferCard, wireOffer, rankHeld, wireRank, buildRankCard
-- Uses: UI.Kit, UI.Rider.Ride
-- Later: UI.Share, UI.WhatsNew (PlaceBeside), UI.Tips (NoteTabAsked)
-- Events: listens login, RIDE, MILESTONE, FAV_ONLINE, WATCH_HIT, RAINCHECK, DRIVE_NEWS, DRIVE, On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED; fires (none);
--   gives Mod.popCount()
--   (the accessor UI.Window reads pops through), Mod.WhyMilestone() (/wuber why: a held card's reason)
-- Standalone: no
-- Test: tests/ui/moments_test.lua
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
local inCombat = KitMod.inCombat
local money = KitMod.money
local now = KitMod.now
local rideActive = KitMod.rideActive
local rideView = KitMod.rideView
local function setShown(f, on) if on then f:Show() else f:Hide() end end
local safeScript = KitMod.safeScript
local ui = KitMod.ui
local invitePending = RideMod.invitePending
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

-- puts a card away, set by the drawing below: away.medal(), away.claim() (to its second page), away.offer(id): only while it shows that one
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
		out.claim = { label = W.L["Show my claim"], act = "claim", style = "dark" }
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
	out.yes = { label = W.L["Accept"], act = "accept", arg = { id = id, who = out.who }, style = "primary",
		tip = W.L["Your next summon from this crew costs nothing, up to the amount shown. Nothing is paid back in gold."] }
	out.no = { label = W.L["No thanks"], act = "decline", arg = id, style = "dark", tip = W.L["Turn it down. Nothing changes."] }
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
-- Moments: the milestone / level-up pop card (one at a time, never in combat or during a
-- ride), favourite and watch toasts. FX.lua plays the ride's own screen effects.
---------------------------------------------------------------------------

local pops, popFrame = {}, nil

local function buildPop()
	local f = CreateFrame("Button", nil, UIParent)
	f:SetSize(310, 112)
	-- TOOLTIP: the Skip the bird card can ride that high over another card, and must not take this card's tap
	f:SetFrameStrata("TOOLTIP")
	f:SetFrameLevel(900) -- and high in it, so a card that rises later (the bird card) stays under
	f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	f.under = CreateFrame("Frame", nil, f)
	f.under:SetAllPoints(f)
	f.under:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
	f.glow = T.OuterGlow(f.under, "gold", 0.55, 18)
	f.card = T.Card(f, 310, 112, { colour = { 0.09, 0.08, 0.17, 0.98 }, radius = 20, border = "goldDeep", solid = true })
	f.card:SetAllPoints(f)
	local host = f.card -- everything sits on the card (a child frame draws over its parent)
	f.disc = CreateFrame("Frame", nil, host)
	f.disc:SetSize(68, 68)
	f.disc:SetPoint("LEFT", f, "LEFT", 18, 0)
	f.halo = T.Tex(f.disc, "glow", "BACKGROUND")
	f.halo:SetSize(130, 130)
	f.halo:SetPoint("CENTER", f.disc, "CENTER")
	f.halo:SetVertexColor(T.RGB("gold", 0.45))
	-- (2.6.0, the flat phone look) the milestone's round tile, or a level's whole medal, and one white glyph
	-- the tile's size (UI.MilestoneTile, UI.MilestoneIcon); no ring
	f.tile = T.Icon(f.disc, "ms_tile_ride", 64, "white", "ARTWORK")
	f.tile:SetPoint("CENTER", f.disc, "CENTER")
	f.icon = T.Icon(f.disc, "ms_car", 64, "white", "OVERLAY")
	f.icon:SetPoint("CENTER", f.disc, "CENTER")
	f.kicker = T.Text(host, "caption", "muted", "LEFT", "bold")
	f.kicker:SetPoint("TOPLEFT", f, "TOPLEFT", 100, -20)
	f.title = T.Text(host, "heading", "white", "LEFT", "bold")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 100, -36)
	f.title:SetWidth(196)
	f.sub = T.Text(host, "sub", "muted", "LEFT", "regular")
	f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -5)
	f.sub:SetWidth(196)
	Try(f.sub, "SetWordWrap", true)
	Try(f.sub, "SetMaxLines", 2)
	f:RegisterForClicks("LeftButtonUp")
	safeScript(f, "OnClick", function() UI.Act(Mod, "trips") end)
	T.Tip(f, W.L["Nice one!"], W.L["Click to see your trips and milestones."])
	f:Hide()
	return f
end

function away.medal()
	local f = popFrame
	if not (f and f:IsShown()) then return end
	f.token = (f.token or 0) + 1
	A.FadeOut(f, 0.15, function() W.After(0.3, UI.ShowNextPop) end)
end
function UI.ShowNextPop()
	if popFrame and popFrame:IsShown() then return end
	if #pops == 0 then return end
	if Mod.Held("milestone") then return again("medal", UI.ShowNextPop) end
	local arg = table.remove(pops, 1)
	local p = Mod.Data(arg)
	popFrame = popFrame or buildPop()
	local f = popFrame
	ui.pop = f
	-- another card at the top of the screen (What's new) must not sit over this one and take its tap
	f:Raise()
	f.kicker:SetText(p.kicker)
	f.title:SetText(p.title)
	f.sub:SetText(p.sub or "")
	local gold = p.gold
	local tileName = p.tile or "ms_tile_ride"
	T.SetIcon(f.tile, tileName)
	if gold and type(tileName) == "string" and tileName:sub(1, 8) == "ms_tile_"
		and W.FX and type(W.FX.FrameCoords) == "function" then
		f.tile:SetTexture(T.MEDIA .. "fx\\marks_gold")
		f.tile:SetTexCoord(W.FX.FrameCoords("marks_gold", 6))
	end
	if p.icon then
		T.SetIcon(f.icon, p.icon)
		setShown(f.icon, true)
	else
		f.icon:Hide()
	end
	f.data, f.arg = p, arg
	A.Pop(f, 0.45)
	A.Pop(f.disc, 0.5, 0.12)
	W.Sound(888) -- the level-up fanfare
	if T.FxLevel() ~= "off" and W.FX and type(W.FX.Play) == "function" then
		-- (2.6.5) the light round a ride milestone is gold for the founder as well as for a VIG
		local popGold = gold or (type(W.FX.RiderGold) == "function" and W.FX.RiderGold())
		local ok, err = pcall(W.FX.Play, popGold and "milestone_gold" or "milestone", f.disc, { size = 180 })
		if not ok then W.Error("FX milestone", err) end
	end
	local token = (f.token or 0) + 1
	f.token = token
	W.After(7, function()
		if f.token ~= token then return end
		A.FadeOut(f, 0.4, function() W.After(0.3, UI.ShowNextPop) end)
	end)
end

-- a cinematic closes the card on screen: not seen. It goes back to the front of the queue (its 7 seconds are void) and comes again
-- when UI.MayOpen says so.
W.Listen("MAYOPEN_CLOSED", function(reason)
	if reason ~= "cinematic" then return end
	local f = popFrame
	if f and f:IsShown() and type(f.data) == "table" then
		f.token = (f.token or 0) + 1
		table.insert(pops, 1, f.arg)
		f:Hide()
		W.After(1, UI.ShowNextPop)
	end
end)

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
-- A raincheck offered: "Anita offers a raincheck: one free summon, up to 50s, until
-- 25 Nov. Accept / No thanks". Active only once the driver's Wuber gets the Accept.
---------------------------------------------------------------------------

local offerFrame, offerCard
-- (Design 2) the offer is a sheet: inside the phone (over the whole window, so it takes the window's scale)
-- while the app is open, and the same look as a card that stands alone at the top of the screen while the app is
-- closed. Title "Raincheck", the words, "Accept" as the main button, "No thanks" as a link.
local SHEET_H = 214
local function wireOffer(f)
	local body = f.body
	f.head = T.Text(body, "heading", "white", "LEFT", "bold")
	f.head:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -4)
	f.head:SetPoint("TOPRIGHT", body, "TOPRIGHT", -16, -4)
	Try(f.head, "SetWordWrap", true)
	f.sub = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.sub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -6)
	f.sub:SetPoint("TOPRIGHT", f.head, "BOTTOMRIGHT", 0, -6)
	Try(f.sub, "SetWordWrap", true)
	Try(f.sub, "SetMaxLines", 3)
	f.yes = f:MainButton(W.L["Accept"], function() UI.Act(Mod, "accept", f.data.yes.arg) end,
		W.L["Your next summon from this crew costs nothing, up to the amount shown. Nothing is paid back in gold."])
	f.no = f:Link(W.L["No thanks"], function() UI.Act(Mod, "decline", f.data.no.arg) end, W.L["Turn it down. Nothing changes."])
	-- the home map's location pill steps aside while the sheet shows (HomeMap reads ui.rcOffer)
	safeScript(f, "OnShow", function()
		UI.Refresh(true)
		if not KitMod.inCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end)
	safeScript(f, "OnHide", function()
		if f.HeadDown then f:HeadDown() end -- (r49, E1-07) the header's buttons come down with the sheet
		UI.Refresh(true)
		if not KitMod.inCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end)
	f:Hide()
end

-- (E3b-09) the room under the raincheck sheet: the tab bar's height, or 0 while the bar is away (the live ride page)
local function sheetFoot()
	if type(UI.TabsHidden) == "function" and UI.TabsHidden() then return 0 end
	return UI.TABBAR_H or 56
end

-- (E3b-01) the holder is the whole screen from the window's top down to the tab bar (or the foot): the dim lies over
-- the page whole, the header zone too, so no page row is cut by the sheet's edge; the dim's header strip takes no
-- mouse (T.Sheet opts.head), so the header's buttons stay usable
local function placeOffer(f)
	local holder = f.holder
	if not (holder and ui.win) then return end
	f.foot = sheetFoot()
	holder:ClearAllPoints()
	holder:SetPoint("TOPLEFT", ui.win, "TOPLEFT", 0, 0)
	holder:SetPoint("BOTTOMRIGHT", ui.win, "BOTTOMRIGHT", 0, f.foot)
end

local function buildOffer()
	-- a holder above everything the window draws (home cards sit in a higher strata than the window itself)
	local holder = CreateFrame("Frame", nil, ui.win)
	-- (design 2) the sheet rests on the tab bar (or the foot while the bar is away) and the tabs stay free; a tab
	-- click closes the offer as its x would
	holder:SetFrameStrata("FULLSCREEN_DIALOG")
	holder:SetFrameLevel(400)
	local f = T.Sheet(holder, SHEET_H, W.L["Raincheck"], { head = UI.HEAD_H or 56 })
	f.host, f.holder = ui.win, holder
	placeOffer(f)
	local tab
	holder:SetScript("OnUpdate", function()
		if not f.open then tab = nil return end
		if f.foot ~= sheetFoot() then placeOffer(f) end
		if tab == nil then tab = ui.tab or false end
		if (ui.tab or false) ~= tab then tab = nil f:Close() end
	end)
	wireOffer(f)
	return f
end

local function buildOfferCard()
	local f = T.SheetCard(UIParent, 310, SHEET_H, W.L["Raincheck"])
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	wireOffer(f)
	return f
end

-- (only while the card still shows that offer: answering can bring the next one on it)
function away.offer(id)
	local f = ui.rcOffer
	if f and (id == nil or f.id == id) then f:Close() end
end

-- Shows the newest raincheck offer the rider hasn't answered (W.Raincheck.Mine(), state "offered").
function UI.RaincheckOffer()
	local rc = Mod.NextOffer()
	if not rc then return nil end
	if Mod.Held("raincheck") then
		again("offer", UI.RaincheckOffer)
		return nil
	end
	local win = ui.win
	local inApp = (win and win:IsShown()) and true or false
	if inApp and offerFrame and offerFrame.host ~= win then offerFrame = nil end
	local f
	if inApp then
		offerFrame = offerFrame or buildOffer()
		f = offerFrame
		if offerCard and offerCard:IsShown() then offerCard:Close(true) end
	else
		offerCard = offerCard or buildOfferCard()
		f = offerCard
		if offerFrame and offerFrame:IsShown() then offerFrame:Close(true) end
	end
	local d = Mod.Data({ view = "raincheck", offer = rc })
	f.data, f.id, f.who = d, d.id, d.who
	f.head:SetText(d.title)
	f.sub:SetText(d.sub)
	ui.rcOffer = f
	if f.holder then placeOffer(f) end
	if not (f.open and f:IsShown()) then f:Open() end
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
-- Driver ranks, part 3: the new-title card and guild brag pill
---------------------------------------------------------------------------

local RANK_SHEET_H = 176
local CLAIM_SHEET_H = 160
local CLAIM_OPEN_H = 228
local rankCard, claimCard

local function rankHeld()
	local why = Mod.Held("rank")
	if why then return why end
	if popFrame and popFrame:IsShown() then return "pop" end
	if (offerFrame and offerFrame:IsShown()) or (offerCard and offerCard:IsShown()) then return "offer" end
	if (rankCard and rankCard:IsShown()) or (claimCard and claimCard:IsShown()) then return "rank" end
	return nil
end

local function wireRank(f)
	local body = f.body
	f.head = T.Text(body, "heading", "white", "LEFT", "bold")
	f.head:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -4)
	f.head:SetPoint("TOPRIGHT", body, "TOPRIGHT", -16, -4)
	Try(f.head, "SetWordWrap", true)
	f.sub = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.sub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -6)
	f.sub:SetPoint("TOPRIGHT", f.head, "BOTTOMRIGHT", 0, -6)
	Try(f.sub, "SetWordWrap", true)
	Try(f.sub, "SetMaxLines", 2)
	-- the brag pill: the same dark pill every share pill is (T.Pill), never a colour of its own
	-- (124 at least; the kit's box grows it for longer words, as the share pills are)
	local p = T.Pill(body, W.L["Tell the guild"], "dark", 124, 30)
	p:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -14)
	p:Hide()
	f.pill = p
	local Sh = UI.Share
	if type(Sh) == "table" and type(Sh.Register) == "function" then
		call(Sh.Register, p, function() return Mod.GuildLine(f.news) end, {
			label = W.L["Tell the guild"],
			guild = true,
			onShared = function()
				news("NewsShared", f.news)
				p:Hide()
				f:Close()
			end,
		})
	end
	safeScript(f, "OnShow", function() UI.Refresh(true) end)
	safeScript(f, "OnHide", function()
		UI.Refresh(true)
		-- the window may be shut: its refresh would not put the share overlay away from the closed card
		if type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
		W.After(0.3, UI.RankCard)
	end)
	f:Hide()
end

local function buildRankCard()
	local f = T.SheetCard(UIParent, 310, RANK_SHEET_H, W.L["New title"])
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	wireRank(f)
	return f
end

-- the New title card stands beside the phone like the What's new card: clear of Wuber's window, the floating big
-- button and the mini console (UI.WhatsNew's PlaceBeside); where there is no such room it keeps the top of the screen
local function placeRank(f, h)
	local NewsMod = W.Mod("UI.WhatsNew")
	local ok, placed = false, false
	if type(NewsMod) == "table" and type(NewsMod.PlaceBeside) == "function" then
		ok, placed = pcall(NewsMod.PlaceBeside, f, 310, h or RANK_SHEET_H, -84)
	end
	if not (ok and placed) then
		f:ClearAllPoints()
		f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	end
end

-- while it shows: the phone or the big button moved under it, so it stands beside them again
local function watchRank(token)
	local f = (rankCard and rankCard:IsShown() and rankCard) or (claimCard and claimCard:IsShown() and claimCard) or nil
	if token ~= ui.rankWatch or not f then return end
	placeRank(f, f:GetHeight())
	if f == rankCard and type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
	W.After(1, function() watchRank(token) end)
end

-- Shows the waiting new-title card if a rung >= 2 hasn't been seen yet, or the first-fare card.
function UI.RankCard()
	local x = news("TitleNews")
	if not x then return UI.FirstFareCard() end
	if claimCard and claimCard:IsShown() then
		news("NewsUnseen", claimCard.news)
		claimCard:Close(true)
	end
	if rankHeld() then again("news", UI.RankCard) return nil end
	local d = Mod.Data({ view = "title", news = x })
	rankCard = rankCard or buildRankCard()
	ui.rankCard = rankCard -- (UI.MayOpen reads it: nothing else opens over the title card)
	local f = rankCard
	f.news = x
	f:SetTitle(d.kicker)
	f.head:SetTextColor(T.RGB(d.top and "gold" or "white"))
	local FXm, rung, founder = W.FX, d.rung, d.founder
	local emblemId = rung >= 6 and type(FXm) == "table" and type(FXm.TitleForRung) == "function" and FXm.TitleForRung(rung, founder) or nil
	if emblemId and not f.emblem and type(FXm.TitleEmblem) == "function" then
		f.emblem = FXm.TitleEmblem(f.body, 34, 34)
		if f.emblem then f.emblem:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -16, -4) end
	end
	if f.emblem then
		if emblemId then
			f.emblem:SetTitle(emblemId, false)
			f.head:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -58, -4)
		else
			f.emblem:Hide()
			f.head:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -16, -4)
		end
	end
	f.head:SetText(d.title)
	f.sub:SetText(d.sub)
	T.Tip(f.pill, W.L["Tell the guild"], d.shareTip)
	news("NewsSeen", x)
	local Sh = UI.Share
	if type(Sh) == "table" and type(Sh.Sync) == "function" then call(Sh.Sync) end
	placeRank(f)
	if not (f.open and f:IsShown()) then f:Open() end
	ui.rankWatch = (ui.rankWatch or 0) + 1
	local token = ui.rankWatch
	W.After(1, function() watchRank(token) end)
	if type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
	return f
end

-- Shows the waiting first-fare card once per character (never for a driver who already has a title),
-- or the Pioneer Driver claim card when nothing else is waiting.
function UI.FirstFareCard()
	local x = news("FirstFareNews")
	if not x then return UI.PioneerClaimCard() end
	if rankHeld() then again("news", UI.RankCard) return nil end
	local d = Mod.Data({ view = "firstFare", news = x })
	rankCard = rankCard or buildRankCard()
	ui.rankCard = rankCard
	local f = rankCard
	f.news = x
	f:SetTitle(d.kicker)
	f.head:SetTextColor(T.RGB("white"))
	if f.emblem then
		f.emblem:Hide()
		f.head:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -16, -4)
	end
	f.head:SetText(d.title)
	f.sub:SetText(d.sub)
	T.Tip(f.pill, W.L["Tell the guild"], d.shareTip)
	news("NewsSeen", x)
	local Sh = UI.Share
	if type(Sh) == "table" and type(Sh.Sync) == "function" then call(Sh.Sync) end
	placeRank(f)
	if not (f.open and f:IsShown()) then f:Open() end
	ui.rankWatch = (ui.rankWatch or 0) + 1
	local token = ui.rankWatch
	W.After(1, function() watchRank(token) end)
	if type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
	return f
end

local function buildClaimCard()
	local f = T.SheetCard(UIParent, 310, CLAIM_SHEET_H, W.L["Pioneer Driver"])
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	local body = f.body
	f.head = T.Text(body, "heading", "white", "LEFT", "bold")
	f.head:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -4)
	f.head:SetPoint("TOPRIGHT", body, "TOPRIGHT", -16, -4)
	Try(f.head, "SetWordWrap", true)
	f.sub = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.sub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -6)
	f.sub:SetPoint("TOPRIGHT", f.head, "BOTTOMRIGHT", 0, -6)
	Try(f.sub, "SetWordWrap", true)
	local p = T.Pill(body, W.L["Show my claim"], "dark", 140, 30)
	p:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -14)
	safeScript(p, "OnClick", function() UI.Act(Mod, "claim") end)
	f.claimBtn = p
	f.who = T.Text(body, "sub", "white", "LEFT", "bold")
	f.who:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -4)
	f.who:SetPoint("TOPRIGHT", body, "TOPRIGHT", -16, -4)
	f.who:Hide()
	f.ruleset = T.Text(body, "sub", "white", "LEFT", "regular")
	f.ruleset:SetPoint("TOPLEFT", f.who, "BOTTOMLEFT", 0, -4)
	f.ruleset:SetPoint("TOPRIGHT", f.who, "BOTTOMRIGHT", 0, -4)
	Try(f.ruleset, "SetWordWrap", true)
	f.ruleset:Hide()
	f.count = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.count:SetPoint("TOPLEFT", f.ruleset, "BOTTOMLEFT", 0, -4)
	f.count:SetPoint("TOPRIGHT", f.ruleset, "BOTTOMRIGHT", 0, -4)
	f.count:Hide()
	f.when = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.when:SetPoint("TOPLEFT", f.count, "BOTTOMLEFT", 0, -4)
	f.when:SetPoint("TOPRIGHT", f.count, "BOTTOMRIGHT", 0, -4)
	f.when:Hide()
	f.note = T.Text(body, "caption", "muted", "LEFT", "regular")
	f.note:SetPoint("TOPLEFT", f.when, "BOTTOMLEFT", 0, -8)
	f.note:SetPoint("TOPRIGHT", f.when, "BOTTOMRIGHT", 0, -8)
	Try(f.note, "SetWordWrap", true)
	f.note:Hide()
	-- as tall as its words (two lines where they are longer), never less than it was
	local function promptHeight(self)
		local width = self:GetWidth() - 32
		return math.max(CLAIM_SHEET_H, self.card.topPad + 4 + T.FitPart(self.head, width) + 6 + T.FitPart(self.sub, width) + 14 + p:GetHeight() + 14)
	end
	function f.showPrompt(self)
		self.who:Hide()
		self.ruleset:Hide()
		self.count:Hide()
		self.when:Hide()
		self.note:Hide()
		local d = Mod.Data({ view = "claim", news = self.news })
		self.head:SetText(d.title)
		self.sub:SetText(d.sub)
		setShown(self.head, true)
		setShown(self.sub, true)
		setShown(self.claimBtn, true)
		self:SetHeight(promptHeight(self))
	end
	function f.showDetails(self)
		self:SetHeight(CLAIM_OPEN_H)
		self.head:Hide()
		self.sub:Hide()
		self.claimBtn:Hide()
		local d = Mod.Data({ view = "claim", news = self.news, open = true })
		self.who:SetText(d.title)
		self.ruleset:SetText(d.ruleset)
		self.count:SetText(d.count)
		self.when:SetText(d.when)
		self.note:SetText(d.note)
		setShown(self.who, true)
		setShown(self.ruleset, true)
		setShown(self.count, true)
		setShown(self.when, true)
		setShown(self.note, true)
		placeRank(self, CLAIM_OPEN_H)
	end
	safeScript(f, "OnShow", function() UI.Refresh(true) end)
	safeScript(f, "OnHide", function()
		UI.Refresh(true)
		W.After(0.3, UI.RankCard)
	end)
	f:Hide()
	return f
end

function away.claim() if claimCard and claimCard:IsShown() then claimCard:showDetails() end end

-- Shows the Pioneer Driver claim card, once per character, while there is a claim (DR.ClaimNews).
function UI.PioneerClaimCard()
	local x = news("ClaimNews")
	if not x then return nil end
	if rankHeld() then again("news", UI.RankCard) return nil end
	claimCard = claimCard or buildClaimCard()
	ui.rankCard = claimCard
	claimCard.news = x
	claimCard:showPrompt()
	news("NewsSeen", x)
	placeRank(claimCard, claimCard:GetHeight())
	if not (claimCard.open and claimCard:IsShown()) then claimCard:Open() end
	ui.rankWatch = (ui.rankWatch or 0) + 1
	local token = ui.rankWatch
	W.After(1, function() watchRank(token) end)
	return claimCard
end

-- a cinematic closes the title card: not seen (what was saved before is put back), and it comes again when UI.MayOpen says so
W.Listen("MAYOPEN_CLOSED", function(reason)
	if reason ~= "cinematic" then return end
	local f = claimCard and claimCard:IsShown() and claimCard or rankCard and rankCard:IsShown() and rankCard or nil
	if not f then return end
	news("NewsUnseen", f.news)
	f:Close(true)
end)

W.Listen("DRIVE_NEWS", function()
	UI.RankCard()
end)

W.Listen("DRIVE", function()
	UI.RankCard()
end)

-- the pill's words and its overlay follow a fight even when the window is shut (the window's refresh does nothing then)
local function rankSync()
	if not (rankCard and rankCard:IsShown()) then return end
	local Sh = UI.Share
	if type(Sh) == "table" and type(Sh.Sync) == "function" then call(Sh.Sync) end
	if type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
end
W.On("PLAYER_REGEN_DISABLED", function() W.After(0.5, rankSync) end)
W.On("PLAYER_REGEN_ENABLED", function()
	rankSync()
	W.After(1, UI.RankCard)
end)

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
	if popFrame and popFrame:IsShown() then return POP_WHY.up end
	local why = Mod.Held("milestone")
	return why and POP_WHY[why] or nil
end
