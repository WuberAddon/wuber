-- Module: UI.Rider.Home
-- Purpose: Ride home, the first page every player sees: the drivers, and what helps while nobody drives. Mod.Data says what is shown,
--   Mod.Acts what a click does, the rest only draws.
-- API: Mod.Data, Mod.Acts, UI.RaidHere, Mod.buildHome, Mod.homeFrame, Mod.foldLayout, Mod.WhyUsual, Mod.WhyBounty (/wuber why),
--   Mod.usualHours, Mod.usualPlace, Mod.lastSeenDriver, Mod.defaultWatchPlace, Mod.HORDE_CAPITALS, Mod.ALLIANCE_CAPITALS
-- Internals: headInto, rideInto, raidInto, usualInto, missedUsual, groupInto, emptyInto, moreInto, orderInto; buildTitle, OWN, buildEmpty,
--   buildMore, soften, placePortal, showWhere, followScroll, draw; host, stand
-- Uses: UI.Kit, UI.Rider.HomeMap, UI.Rider.Cards, UI.Rider.ListBar, Theme.Flow
-- Later: UI.Rider.Booking (the bell), UI.Rider.Confirm (the bounty, "Where to?", the raid's ask), UI.Rider.Trips (Scrolling: soft edges on
--   glass), UI.Rider.WorldMap (the world beside the list), UI.Fold (the wide window), UI.Share ("Tell a Warlock"), UI.Secure (UI.Picked),
--   UI.Eats.Handover (Live: an order on its way)
-- Events: listens login, Listen SETTINGS, Listen GROUPFINDER; fires (none)
-- Standalone: no
-- Test: tests/v3_home/data_test.lua
-- Also tested in: tests/v3_home/screen_test.lua
-- From: UI.lua 1859-2470 (Wuber 2.2.1); drawn anew in 3.0.0
--
-- One column on glass. At the top, always in sight: the page's name, how many drivers there are, the search and the place chips. Under
-- them blocks (UI.Block), in the order Mod.Data gives (LISTED, NOBODY): while drivers are listed the rows come first, and nothing but
-- what is about this player now stands over them. Summons first, on every page: Wuber Eats and Explore (Stowaways, the flight map) stand
-- after all of that, at the bottom. At the foot one gold button, and only when there is one clear thing to do.
-- There is no map over the list. The wide window has the map of here, or the world, beside it.
-- ui.screens.home is s: frame, head, view, column (T.Column), clip and content (its scroll and its body), search, header, count, back, main,
-- drive, tell, corner, map (made for the wide window), where, sheet (Confirm's "Where to?" and the frame it hangs in), parts[id] (this
-- page's own blocks), data (what is drawn now), empty.moreOpen, enter, update, tick.
local _, W = ...
local Mod = W.Module("UI.Rider.Home", { "UI.Kit", "UI.Rider.HomeMap", "UI.Rider.Cards", "UI.Rider.ListBar", "Theme.Flow" })
local KitMod = W.Mod("UI.Kit")
local HomeMapMod = W.Mod("UI.Rider.HomeMap")
local CardsMod = W.Mod("UI.Rider.Cards")
local ListBarMod = W.Mod("UI.Rider.ListBar")
local FlowMod = W.Mod("Theme.Flow")
local BookingMod = W.Mod("UI.Rider.Booking") -- (loaded later)
local ConfirmMod = W.Mod("UI.Rider.Confirm") -- (loaded later)
local N, S, call, now = KitMod.N, KitMod.S, KitMod.call, KitMod.now
local money, myKey, onNetwork, ordinal = KitMod.money, KitMod.myKey, KitMod.onNetwork, KitMod.ordinal
local rideActive, rideView, RIDE_RANK = KitMod.rideActive, KitMod.rideView, KitMod.RIDE_RANK
local safeScript, setShown, ui = KitMod.safeScript, KitMod.setShown, KitMod.ui
local INNER = KitMod.INNER
local applySearch, matches = CardsMod.applySearch, CardsMod.matches
local T = W.Theme
local UI = W.UI
local A = T.Animate
-- the first seconds after login: Wuber is still joining its network (tried at once and again every 10 s), which is no trouble yet
local JOIN_GRACE = 15
local loginAt = nil
W.OnLogin(function() loginAt = now() end)
-- the bell (watch a place) is UI.Rider.Booking's, loaded after this file: asked by name when it is needed
local function isWatching(place) return BookingMod.isWatching(place) end
local function toggleWatch(place) return BookingMod.toggleWatch(place) end
local function bellTip(self) return BookingMod.bellTip(self) end

-- whether the rider already stands in this place (no bounty or "usual" offer for it)
-- d: the driver it is about, when there is one (W.AlreadyAt)
local function atHere(place, d)
	if type(W.AlreadyAt) ~= "function" then return false end
	return call(W.AlreadyAt, place, d) ~= nil
end

-- "Your usual": the most frequent destination and driver, when that driver is online.
local function usualRide()
	if type(W.Usual) ~= "function" then return nil end
	local u, k2 = call(W.Usual)
	local dest, key
	if type(u) == "table" then
		dest = S(u.dest)
		key = S(u.driverKey) or S(u.key) or (S(u.driver) and W.Key(u.driver))
	else
		dest, key = S(u), S(k2)
	end
	if not key then return nil end
	local d = UI.Driver(key)
	if not d or d.state == "paused" or d.key == myKey() then return nil end
	-- a very low fare leads nothing (W.DriverList.Quiet, the one rule for it): the big button only for a driver who really is the rider's
	-- own, two rides or more; else the driver keeps the plain row in the list
	local DL = W.DriverList
	if type(DL) == "table" and type(DL.Quiet) == "function" and call(DL.Quiet, d) == true and (type(u) ~= "table" or (N(u.count) or 0) < 2) then return nil end
	-- the card must follow the driver's place now: booking goes to d.dest, so a usual place the
	-- driver no longer serves is not offered (never "Undercity" on the card while they summon to Orgrimmar)
	if dest and d.dest and dest ~= d.dest and not (type(W.GoesTo) == "function" and call(W.GoesTo, d.dest, dest) == true) then return nil end
	-- no "Ride again" to the city the rider is standing in (WhyUsual says "you are already there")
	if atHere(d.dest or dest, d) then return nil end
	return d, d.dest or dest
end

function UI.RaidHere()
	local DRr = W.Drive
	local info = type(DRr) == "table" and call(DRr.RaidHere) or nil
	if type(info) ~= "table" or not S(info.runner) then return nil end
	return info
end

local function raidAction() return ConfirmMod.Acts.raidAsk() end -- (asks for a summon: UI.Rider.Confirm's, by name)

-- today's bounty is UI.Rider.Confirm's too
local function minutesLeft(b) return ConfirmMod.minutesLeft(b) end

-- You, open as a driver: what riders see of you, never a row you could book. A click goes to the Drive tab.
local function ownBeacon()
	local b = type(W.DriverBeacon) == "function" and call(W.DriverBeacon) or nil
	if type(b) ~= "table" or b.only then return nil end -- a private test beacon is not on the public network
	return b
end
-- the driver state as a word, and "You're <state> as a driver" (one whole text per state)
local function ownWord(state)
	if state == "busy" then return W.L["busy"] end
	if state == "paused" then return W.L["paused"] end
	return W.L["open"]
end
local function ownYoure(state)
	if state == "busy" then return W.L["You're busy as a driver"] end
	if state == "paused" then return W.L["You're paused as a driver"] end
	return W.L["You're open as a driver"]
end
local function ownPlace(b) return S(b.destShown) or S(b.dest) or W.L["somewhere"] end
local function ownSummary(b)
	return ownPlace(b) .. " · " .. money(N(b.price) or 0) .. " · " .. ownWord(b.state)
end
local function ownTip()
	return W.L["Riders see you like this, in their list and on the maps. You can't book yourself. Click to open the Drive tab."]
end

-- (round 9, Y2) When drivers are usually around, from real times only: the rider's own rides
-- (W.db.rides[].at) and the last time each driver was heard (W.db.seenDrivers[].at), one per day
-- and hour, the last 60 days. (2.3.2, B5) Only with real evidence: at least 5 sightings on at least 3
-- different days, and half of them in one 3-hour stretch: "7-10pm" (the PC's own clock; "19-22 Uhr" in German); else nil.
local function clockHour(h)
	h = h % 24
	local h12 = h % 12
	return (h12 == 0 and 12 or h12), h < 12 and "am" or "pm"
end
local function usualHours()
	local d0 = W.db
	if type(d0) ~= "table" or type(date) ~= "function" then return nil end
	local stamp = N(call(time)) or 0
	local seen, byHour, n, days, nDays = {}, {}, 0, {}, 0
	local function add(at)
		at = N(at)
		if not at or at > stamp + 3600 or stamp - at > 60 * 86400 then return end
		local t = call(date, "*t", at)
		if type(t) ~= "table" or not N(t.hour) then return end
		local k = (t.year or 0) .. "-" .. (t.yday or 0) .. "-" .. t.hour
		if seen[k] then return end
		seen[k] = true
		local dk = (t.year or 0) .. "-" .. (t.yday or 0)
		if not days[dk] then days[dk] = true nDays = nDays + 1 end
		byHour[t.hour] = (byHour[t.hour] or 0) + 1
		n = n + 1
	end
	for _, r in ipairs(type(d0.rides) == "table" and d0.rides or {}) do if type(r) == "table" and W.SeenHere(r) then add(r.at) end end
	for _, s in pairs(type(d0.seenDrivers) == "table" and d0.seenDrivers or {}) do if type(s) == "table" and W.SeenHere(s) then add(s.at) end end
	if n < 5 or nDays < 3 then return nil end
	local best, bestN = nil, 0
	for h = 0, 23 do
		local c = (byHour[h] or 0) + (byHour[(h + 1) % 24] or 0) + (byHour[(h + 2) % 24] or 0)
		if c > bestN then best, bestN = h, c end
	end
	if not best or bestN * 2 < n then return nil end
	local first, last = best, best + 2
	while not byHour[first % 24] do first = first + 1 end
	while not byHour[last % 24] do last = last - 1 end
	-- (a client whose language Wuber shows reads the 24-hour clock in its own form: "19-22 Uhr", "19h-22h")
	if W.Locale.Active() then return W.Format(W.LC("usual hours, 24-hour clock", "%d-%d"), first % 24, (last + 1) % 24) end
	local a, sa = clockHour(first)
	local b, sb = clockHour(last + 1)
	return sa == sb and (a .. "-" .. b .. sb) or (a .. sa .. "-" .. b .. sb)
end

-- The last time Wuber heard any driver (W.db.seenDrivers, kept 14 days): "3 days ago", or nil.
local function lastSeenDriver()
	local list = W.db and W.db.seenDrivers
	if type(list) ~= "table" then return nil end
	local stamp, last = N(call(time)) or 0, nil
	for _, s in pairs(list) do
		local at = type(s) == "table" and W.SeenHere(s) and N(s.at)
		if at and at <= stamp + 60 and (not last or at > last) then last = at end
	end
	if not last then return nil end
	local ago = stamp - last
	if ago < 86400 then return W.Ago(ago) end
	local days = math.floor(ago / 86400)
	return days == 1 and W.L["yesterday"] or W.Lf("%d days ago", days)
end

-- The place the rider usually goes (W.Usual: most rides), for the empty Home's watch and bounty. It counts every saved ride, so what it
-- found is kept until another ride is saved.
local kept = {}
local function usualPlace()
	local usual, rides = W.Usual, W.db and W.db.rides
	if type(usual) ~= "function" then return nil end
	local last = type(rides) == "table" and rides[#rides] or nil
	local unpaid = type(last) == "table" and last.unpaid
	if last and kept.usual == usual and kept.rides == rides and kept.last == last and kept.unpaid == unpaid then return kept.place end
	local u = call(usual, true)
	local dest = type(u) == "table" and S(u.dest) or nil
	local p = dest and type(W.FindPlace) == "function" and call(W.FindPlace, dest) or nil
	kept.usual, kept.rides, kept.last, kept.unpaid = usual, rides, last, unpaid
	kept.place = type(p) == "table" and S(p.name) or dest
	return kept.place
end
Mod.usualHours, Mod.usualPlace, Mod.lastSeenDriver = usualHours, usualPlace, lastSeenDriver

local HORDE_CAPITALS = { "Orgrimmar", "Undercity", "Thunder Bluff" }
local ALLIANCE_CAPITALS = { "Stormwind", "Ironforge", "Darnassus" }
Mod.HORDE_CAPITALS, Mod.ALLIANCE_CAPITALS = HORDE_CAPITALS, ALLIANCE_CAPITALS -- (Where to? offers them last)

local function defaultWatchPlace(seenToday)
	if type(seenToday) == "table" and seenToday[1] and S(seenToday[1].place) and not atHere(seenToday[1].place) then return seenToday[1].place end
	local caps = (type(W.Faction) == "function" and call(W.Faction) or "") == "A" and ALLIANCE_CAPITALS or HORDE_CAPITALS
	for _, cap in ipairs(caps) do if not atHere(cap) then return cap end end
	return caps[1]
end

-- the list as the Sort and Open now chips have it: the drivers in their order, and how many Open now left out
local function inOrder(list)
	if type(ListBarMod.Apply) ~= "function" then return list, 0 end
	return ListBarMod.Apply(list, true) -- (UI.Drivers has just given it in the list's order)
end

-- [data]
-- Mod.Data(arg, out): all that Ride home shows now. arg: { wide = the wide window, more = the empty list's menu is open }.
--   view                  "where" ("Where to?" shows, Confirm draws it) or "list"
--   place, text, also     what is searched (also: a second place its words name); place, text, list and wide are what the page's blocks (UI.Block) are handed
--   all, list, hidden     every driver; those this search shows, in the chosen order; how many Open now leaves out
--   title, line, lineTone the page's name and the quiet line under it
--   back, ride            offers: to "Where to?"; to the ride under way (a look at Home during it)
--   main                  the one button at the foot; main.mode "raid", "usual" or "tell"
--   bell, note, bounty, own, raid, usual, miss, group     the page's own blocks, each nil while it has nothing to say (bell, over the
--                         drivers' list of a place: only while none of them is open, or to switch it off)
--   alert                 (3.0.0) the switch of the alerts that are on, while neither bell nor main is one of them
--   ask                   { place }: a searched place nobody serves, where a bounty can be pinned
--   empty                 nobody is listed: { title, line, tipTitle, tip, own, tell, grace }; with it seen (the drivers seen today, by
--                         place), more (what else a player can do) and recruit (Wuber looks for drivers)
--   order                 the ids of the blocks from the top down
--   nobody                true: there is no driver at all, and nothing is searched
--   eats                  true while Wuber Eats has a line here: an order on its way, or this Mage delivers (ordering is in the Eats tab)
--   running               an order is on its way
--   fight                 true in a fight: the gold button of "Where to?" stays where it is
local function offer(old, label, act, arg, tipTitle, tip)
	local o = old or {}
	o.label, o.act, o.arg, o.tipTitle, o.tip = label, act, arg, tipTitle, tip
	return o
end
-- (the two that are a tooltip, on a line of their own: the text fit test knows them by it)
local function asTip(title, body) return title, body end

-- the bell's button: the place it is for, and whether it is on
local function tellTip(o)
	local tellBody = bellTip(o)
	return o.arg and o.arg ~= W.WATCH_ANY and W.Lf("Tell me when one to %s opens\n%s", W.PlaceLabel(o.arg), tellBody) or tellBody
end
local function tellOffer(old, place)
	local on = isWatching(place) == true
	local o = offer(old, on and W.L["We'll tell you when one's online"] or W.L["Tell me when a driver opens"], "watch", place,
		asTip(W.L["Tell me when a driver comes online"]))
	o.on, o.mode, o.icon = on, "tell", on and "check" or "bell"
	o.tip = o.tip or function() return tellTip(o) end
	return o
end

local function headInto(out, open)
	local rows = #out.list > 0
	if out.place and not out.byName then
		out.title = W.Lf("Drivers to %s", W.PlaceLabel(out.place))
	elseif out.searched then
		out.title = W.L["Matching drivers"]
	else
		out.title = (rows or out.hidden > 0) and W.L["Drivers online"] or W.L["Ride"]
	end
	local headLine = nil
	if rows and out.advanced then
		headLine = W.Lf("%d open · %d online", open, #out.list)
	elseif rows and open > 0 then
		headLine = W.Plural(open, "%d driver open right now", "%d drivers open right now")
	end
	out.lineTone = "quiet"
	if not onNetwork() then
		headLine, out.lineTone = W.L["Can't send"] .. (headLine and " · " .. headLine or ""), "amber"
	end
	out.line = headLine
end

-- the way back to the ride, for a player who looks at Home during it
local function rideInto(out)
	local rv = rideView()
	if not (rv and rideActive(rv)) then
		out.ride = nil
		return
	end
	local at = N(rv.position)
	local rideLabel
	if at and at >= 1 and rv.rank < RIDE_RANK.summoning and rv.rank >= RIDE_RANK.accepted then
		rideLabel = (at == 1 and W.L["You're next"] or W.Lf("You're %s in line", ordinal(at))) .. " · " .. rv.short
	else
		rideLabel = W.Lf("Your ride · %s to %s", rv.short, W.PlaceLabel(rv.dest))
	end
	out.ride = offer(out.ride, rideLabel, "ride", nil,
		asTip(W.L["Your ride"], W.L["Back to your ride's screen."]))
end

local function raidInto(out, info)
	if not info then
		out.raid = nil
		return
	end
	local r = out.raid or {}
	out.raid = r
	local locks = type(info.summoners) == "table" and #info.summoners or 0
	r.queued = info.queued and true or false
	r.kicker = W.L["Your raid · summons at no charge"]
	if r.queued then
		local at = N(info.position)
		r.title = info.state == "summoning" and W.L["Your summon is coming"] or W.L["You're on the summon list"]
		r.sub = at and (at == 1 and W.L["You're next"] or W.Lf("You're %s in line", ordinal(at))) or W.L["Click Accept when it opens"]
		r.cancel = offer(r.cancel, W.L["Cancel request"], "raidCancel", nil,
			asTip(W.L["Cancel my request"], W.L["Takes you off your raid's summon list."]))
	else
		r.title = W.Lf("Get summoned to %s", S(info.place) or W.L["the raid"])
		r.sub = W.Lf("%s runs summons", W.ShowName(info.runner, "driver")) .. (locks > 0 and " · " .. W.Plural(locks, "%d Warlock", "%d Warlocks") or "")
		r.cancel = nil
	end
	local raidTip = W.L["Your raid leader runs summons at no charge for the raid with Wuber. Ask here instead of typing in raid chat."]
	r.tip = raidTip
end

local usualShown -- (what "Ride again" says of its driver: Mod.Shown of UI.Rider.Cards)
local function usualInto(out, d, dest)
	if not d then
		out.usual = nil
		return
	end
	local u = out.usual or {}
	out.usual = u
	u.key, u.place, u.kicker = d.key, W.PlaceLabel(dest), W.L["Your usual"]
	u.sub = W.Lf("with %s", d.service) .. (d.state == "busy" and W.L[" · busy"] or "")
	usualShown = CardsMod.Shown(usualShown, d)
	u.price = usualShown.house and W.L["On the house"] or money(d.price)
	u.tip = u.sub .. "\n" .. W.L["Your most frequent ride. One click takes you straight to booking it."]
end

-- "Your usual: Undercity - nobody's there right now": only while other drivers are listed and nobody open serves that place
local function missedUsual(out, own)
	if out.searched or out.usual or own or #out.list == 0 or not onNetwork() then return nil end
	local place = usualPlace()
	if not place or atHere(place) then return nil end
	for _, d in ipairs(out.all) do
		if d.state == "open" and d.dest and (d.dest == place or (type(W.GoesTo) == "function" and call(W.GoesTo, d.dest, place) == true)) then return nil end
	end
	return W.Lf("Your usual: %s - nobody's there right now", W.PlaceLabel(place))
end

-- (Group Finder, setting groupFinder) the search row, and how many more listings name Wuber
local function groupInto(out)
	local GF = W.GroupFinder
	if not (GF and call(GF.On)) then
		out.group = nil
		return
	end
	local g, said = out.group or {}, GF.DRAFT_WORDS or {}
	out.group = g
	g.title, g.tip, g.off = said.searchButton or "", said.searchTip or "", nil
	if type(C_LFGList) ~= "table" or type(C_LFGList.Search) ~= "function" then
		g.off = said.nolfg
	elseif call(GF.Pending) then
		g.off = said.busy
	elseif call(GF.SearchCategory) == nil then
		g.off = said.nocategory
	end
	local n = N(call(GF.ExtraCount)) or 0
	g.extra = n > 0 and string.format(said.extra or "%d", n) or nil
end

-- The line under the empty list's title, the first that fits; and the hours drivers are usually around, for its tooltip.
-- grace: this soon after login the network is still being joined, which is no trouble yet.
local function emptyLine(out, own, grace)
	if own then
		return own.state == "paused" and W.L["Riders see you as paused. Open up on the Drive tab to take riders."]
			or W.Lf("Riders see you in %s for %s. No other drivers are online.", W.PlaceLabel(ownPlace(own)), money(N(own.price) or 0))
	elseif out.ask then
		return W.L["Nobody goes there yet. Drivers see what you'd like to pay."]
	elseif not onNetwork() and not grace then
		return W.L["Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show."]
	end
	local hours = not out.searched and usualHours() or nil
	local last = not out.searched and not hours and lastSeenDriver() or nil
	if hours then return W.Lf("Usually here %s", hours), hours end
	if last then return W.Lf("Last driver seen %s. Drivers appear here as soon as they open.", last) end
	if #out.all > 0 and not out.place then return nil end -- (drivers are online: the words typed name none of them)
	return W.L["Drivers show up here the moment they go online."]
end

-- "More", and what it opens: pin a bounty, ask every driver to check in, and why nobody may show
local function moreInto(out, place)
	local more = out.more or { items = {} }
	local list = more.items
	out.more, more.open = more, out.moreOpen
	more.link = offer(more.link, W.L["More"], "more", nil,
		asTip(W.L["More options"], W.L["Ask for a summon, ping drivers, or see how Wuber finds drivers."]))
	local pin = UI.ItemAt(list, 1, "pin")
	pin.icon, pin.iconTone, pin.title, pin.act, pin.arg = "coin", "gold", W.L["Ask for a summon"], "pin", place
	local mine = place == nil and UI.BountyMine() ~= nil
	pin.off = mine and W.L["Ask for a summon: you already did."] or nil
	pin.tipTitle = place and W.Lf("Ask for a summon to %s", W.PlaceLabel(place)) or W.L["Ask for a summon"]
	local placeInTip = place and W.PlaceLabel(place) or W.L["a place"]
	pin.tip = W.Lf("Tell drivers you want %s: pick what you'd pay, and drivers nearby see it for 30 minutes. %s", placeInTip, UI.BOUNTY_NOTE)
	local ping = UI.ItemAt(list, 2, "ping")
	local wait = ui.pingAt and math.ceil(20 - (now() - ui.pingAt)) or 0
	ping.icon, ping.iconTone, ping.act = "signal", "accent", "ping"
	ping.title = wait > 0 and W.Lf("Ping again in %d s", wait) or W.L["Ping drivers"]
	ping.off, ping.tipTitle, ping.tip = wait > 0 and W.Lf("You can ping again in %s s", wait) or nil, W.L["Ping drivers"], W.L["Ask every driver online to check in now, in case one was missed."]
	local why = UI.ItemAt(list, 3, "why")
	why.icon, why.iconTone, why.title, why.act, why.off = "question", "accent", W.L["Why can't I see anyone?"], "why", nil
	why.tipTitle, why.tip = asTip(why.title, W.L["How Wuber finds drivers, and what helps when the list is short."])
	UI.CutAfter(list, 3)
end

-- "Tell a Warlock" (tellPill) was pressed in the last ten minutes: it rests, and the question over it with it
local function toldLately(b) return b ~= nil and b.sharedAt ~= nil and now() - b.sharedAt < 600 end

-- Nobody is listed. own: the player is an open driver; mine: the bounty that is up; up: the place the player usually goes
local function emptyInto(out, own, mine)
	local e = out.empty or {}
	out.empty = e
	local grace = loginAt ~= nil and now() - loginAt < JOIN_GRACE
	e.grace = grace and not onNetwork() and JOIN_GRACE - (now() - loginAt) + 0.5 or nil
	local seen = not out.searched and out.nobody and not own and type(W.DriverList) == "table" and call(W.DriverList.SeenToday) or nil
	seen = type(seen) == "table" and #seen > 0 and seen or nil
	out.seen = seen and out.seen or nil
	if seen then
		out.seen = out.seen or {}
		out.seen.list = seen
		-- (sellers heard in chat stand under it, and the page moves until the first one's Whisper button is whole: with three places here the
		-- title went out of sight in the longer languages)
		local H = W.Heard
		out.seen.most = H and call(H.On) and #(call(H.List) or {}) > 0 and 1 or 3
	end
	local up = not out.searched and not own and onNetwork() and usualPlace() or nil
	if up and atHere(up) then up = nil end
	-- (a bounty: never for the place the player stands in, nor beside the own drive. A zone with one town is that town)
	-- (4.2.1) refused: the game refuses Wuber's channel names. The title of the page used to send the rider to log out, which mends nothing. Now nothing is
	-- said of it, and the page has its usual words, as Wuber still looks for drivers. A wish would reach nobody there, so none is offered
	local refused = out.refused and not own
	local ask = not own and not refused and out.place and UI.BountyPlace(ConfirmMod.OnlyTown(out.place), out.all) or nil
	if ask and atHere(ask) then ask = nil end
	out.ask = ask and { place = ask } or nil
	local asked = mine and out.place and type(W.SamePlace) == "function" and call(W.SamePlace, mine.place, ask or out.place) == true
	if own then -- (4.2.1: a refusal by the game is no title any more: it goes on with the page's usual ones)
		e.title = ownYoure(own.state)
	elseif ask then
		e.title = asked and W.Lf("Nobody summons to %s right now", W.PlaceLabel(ask)) or W.L["Ask for a summon"] .. " \194\183 " .. W.PlaceLabel(ask) -- (the place: three letters of it are enough in the box)
	elseif out.asking then -- (2.9.15: drivers another one told of are being asked: not "nobody" yet)
		e.title = W.L["Searching..."]
	elseif out.place then
		e.title = W.Lf("No drivers to %s yet", W.PlaceLabel(out.place))
	elseif out.searched then
		e.title = W.L["No drivers match that"]
	else
		e.title = seen and W.L["No driver is open right now."] or W.L["No drivers online"]
	end
	local hours
	e.line, hours = emptyLine(out, own, grace)
	if asked and ask then e.line = W.L["Drivers see you want it."] end
	e.tipTitle = hours and W.Lf("Usually here %s", hours) or nil
	local hoursTip = hours and W.Lf("You've mostly seen drivers around %s (local time). They appear here as soon as they open.", hours) or nil
	e.tip = hoursTip
	-- (what was seen today says more than that line, unless the line is about trouble. 4.2.1: a refusal by the game is none any more)
	if seen and (onNetwork() or grace) then e.line = nil end
	e.own = own and offer(e.own, ownSummary(own), "drive", nil, W.L["You're listed as a driver"], ownTip()) or nil
	-- the bell: for the place searched, else for any driver at all while there is none. (3.0.0) Words that name no place while drivers are
	-- open: the way to them. Where a price can be offered there is no bell: asking tells the player too.
	local bell, town = nil, not own and (up or defaultWatchPlace(seen)) or nil
	if not own then bell = out.place or #out.all == 0 and W.WATCH_ANY or nil end
	out.bell = nil
	if ask then -- (4.2.1: refused by the game, the page keeps its bell)
		out.main = nil
	elseif not own and not bell then
		out.main = offer(nil, W.L["See all drivers"], "clear", nil, asTip(W.L["See all drivers"], W.L["Show every driver online."]))
		out.main.mode = "all"
	else
		out.main = bell and tellOffer(out.main and out.main.mode == "tell" and out.main or nil, bell) or nil
	end
	-- More, and the hunt for drivers
	if own or ask or refused then
		out.more = nil
	else
		local target = not out.searched and town or out.place -- (words that name no place: no bounty for another one)
		moreInto(out, not mine and target and not atHere(target) and UI.BountyPlace(target, out.all) or nil)
	end
	-- (3.0.0: only with somebody to tell, for then a button stands under it)
	if out.nobody and not own and not ask and not refused and UI.Share.Hears() and not toldLately(ui.screens.home and ui.screens.home.tell) then
		local r = out.recruit or {}
		out.recruit = r
		r.line = W.L["Wuber is looking for drivers. Got a Warlock, or a friend with one?"]
		r.tellTip = W.L["Posts one line in guild or party chat asking if anyone knows a Warlock who wants to drive."]
	else
		out.recruit = nil
	end
end

-- The blocks from the top down. Everything about a summon comes first, and Wuber Eats and Explore (Stowaways, the flight map) at the bottom.
-- While drivers are listed theirs come first: only what is about this player now stands over them. Nobody listed: what can still get a ride.
-- eats_top and eats_mid are Wuber Eats too, where an order on its way says how it stands.
local LISTED = { "way", "crewask", "restart", "note", "bounty", "ask", "own", "raid", "hop", "eats_top", "sort", "rows", "bell", "alert", "miss", "foot", "foryou", "eats_mid", "hop",
	"cards", "group", "heard", "realm", "eats", "explore" }
local NOBODY = { "way", "crewask", "restart", "note", "bounty", "raid", "empty", "seen", "bell", "alert", "ask", "realm", "more", "heard", "group", "foryou", "eats_mid", "hop",
	"cards", "foot", "recruit", "eats", "explore" }
local FEW = 4 -- (with so few drivers the line about an order can stand over them and each row is still in sight)
-- an order of Wuber Eats on its way: the player's own, or one that a Mage has to answer or to bring
local LINE = {}
local function orderRuns()
	local live = W.Eats and W.Mod("UI.Eats.Handover").Live
	return type(live) == "function" and call(live, false, LINE) ~= nil
end
local function orderInto(out)
	local ids, n = out.order or {}, 0
	out.order = ids
	local kept = out.running
	local top = not out.empty and #out.list <= FEW and not (out.searched or out.raid or out.bounty)
	local place = W.Eats and W.Eats.HomeCard and (not kept and "eats" or top and "eats_top" or "eats_mid") or nil
	local hop = type(W.scrollHop) == "table" and (W.scrollHop.state == "accepted" or W.scrollHop.state == "pending")
	for _, id in ipairs(out.empty and NOBODY or LISTED) do
		local here = true
		if id == "eats" or id == "eats_top" or id == "eats_mid" then here, id = id == place, "eats" end
		-- (the hop has two places while drivers are listed: the one this player asked for is about them now, an offer is not)
		if id == "hop" and not out.empty then here = hop == (ids[n] == "raid") end
		if here then
			n = n + 1
			ids[n] = id
		end
	end
	for i = #ids, n + 1, -1 do ids[i] = nil end
end

-- does the block "eats" have a line for this page: an order, or this Mage delivers? (During a ride the ride's own pages say it)
local function eatsHere()
	local E, rv = W.Eats, rideView()
	if not (type(E) == "table" and E.CardState and E.CardState() == "on") or rv and rideActive(rv) then return false end
	return E.Delivering() == true or orderRuns() or E.MyOrder() ~= nil
end

-- (3.0.0) "Ride again" with a driver whom the purse can't pay: grey, and it says how much is needed
function Mod.payable(o, d)
	local need, Sec = W.DriverList.Lacks(d), W.Mod("UI.Secure")
	o.off = need and Sec.needWords(need) or nil
	if need then o.label, o.tip = o.off, Sec.needTip() end
end

function Mod.Data(arg, out)
	out = out or {}
	out.wide = type(arg) == "table" and arg.wide == true
	out.fight = KitMod.inCombat() == true
	out.moreOpen, out.pinNext = type(arg) == "table" and arg.more == true, type(arg) == "table" and arg.pin == true
	out.view, out.advanced = UI.HomeView(), W.Advanced() == true
	out.running, out.eats = orderRuns(), eatsHere()
	local f = ui.filter
	out.searched, out.place, out.text = f ~= nil, f and S(f.place) or nil, f and S(f.text) or nil
	out.also = f and S(f.also) or nil
	local all = UI.Drivers()
	out.all, out.nobody = all, #all == 0 and f == nil
	out.allAt = W.Now() -- (UI.Rider.ListBar takes the list of this same redraw)
	out.asking = #all == 0 and W.NotListenedYet() or W.AskingDrivers ~= nil and W.AskingDrivers() or nil -- (3.0.0: Wuber has not listened yet)
	out.crewask = W.Mod("UI.Driver.Mini").Data({ view = "waiting" }, out.crewask) -- (somebody wants this player in their crew: UI.Driver.Mini)
	out.restart = W.RestartWords and W.RestartWords() or nil -- (parts of an update wait for the next start of the game)
	if out.view == "where" then
		rideInto(out)
		out.alert = UI.AlertOffer(out.alert) -- (the page itself takes it off while its own big button is that bell)
		return out
	end
	local list, open, there = nil, 0, false -- (there: one who goes to the place searched is open)
	list, out.byName = CardsMod.found(all, f) -- (byName: some are listed for their name alone, and don't go to the place searched)
	out.list, out.hidden = inOrder(list)
	if out.place then out.list = W.DriverList.PlaceFirst(out.list, out.place) end -- (4.2.1: who is in the place itself, then who stands at an entrance near it, as in UI.Rider.ListBar)
	for _, d in ipairs(out.list) do
		if d.state == "open" then open, there = open + 1, there or matches(d, f) end
	end
	headInto(out, open)
	out.back = not out.advanced and type(W.Booking) == "table" and W.Booking.ON == true
		and offer(out.back, W.L["Back"], "back", nil, W.L["Back"], W.L["Where to?"]) or nil
	rideInto(out)
	local rows, info = #out.list > 0, UI.RaidHere()
	raidInto(out, info)
	local said, kind
	if W.ChannelNote then said, kind = W.ChannelNote() end
	out.note, out.refused = S(said), kind == "refused"
	out.noteTone = out.note and "amber" or "quiet"
	out.note = out.note or UI.ListenWords()
	if rows and out.advanced and out.place and (not there or isWatching(out.place) == true) then
		out.bell = tellOffer(out.bell, out.place)
		out.bell.label = out.bell.on and out.bell.label or W.L["Tell me when one opens"]
	else
		out.bell = nil
	end
	local mine = UI.BountyMine()
	if mine then
		out.bounty = out.bounty or {}
		out.bounty.title = W.Lf("You asked for %s · %s", W.PlaceLabel(mine.place), money(N(mine.copper) or 0))
		out.bounty.sub = W.Lf("%s min", minutesLeft(mine))
		out.bounty.down = offer(out.bounty.down, W.L["Remove"], "takeDown", nil,
			asTip(W.L["Remove"], W.L["Drivers stop seeing it."]))
		out.bounty.tip = W.Lf("Drivers see that you want this place. It ends when you book a ride, a driver starts serving it, you remove it, or after 30 minutes. %s", UI.BOUNTY_NOTE)
	else
		out.bounty = nil
	end
	local own = f == nil and ownBeacon() or nil
	if own and rows then
		out.own = out.own or {}
		out.own.title, out.own.sub, out.own.tip = ownYoure(own.state), ownSummary(own), ownTip()
	else
		out.own = nil
	end
	local ud, udest
	if f == nil then ud, udest = usualRide() end
	usualInto(out, ud, udest)
	out.miss = missedUsual(out, own)
	groupInto(out)
	-- the one button at the foot
	local main = out.main
	if out.raid and not out.raid.queued then
		out.main = offer(main and main.mode == "raid" and main or nil, ConfirmMod.RaidLabel(info), "raidAsk", nil, W.L["Summon me"],
			W.L["Same as typing 123 in raid chat. A Warlock summons you to the raid. It costs nothing."])
		out.main.mode = "raid"
	elseif out.usual then
		out.main = offer(main and main.mode == "usual" and main or nil, W.Lf("Ride again · %s · %s", out.usual.place, out.usual.price), "usual", out.usual.key,
			W.L["Your usual"], out.usual.tip)
		Mod.payable(out.main, ud)
		out.main.mode = "usual"
	elseif not (main and main.mode == "tell") then
		out.main = nil
	end
	if not rows and not out.raid and out.hidden == 0 then
		emptyInto(out, own, mine)
	else
		out.empty, out.ask, out.seen, out.more, out.recruit = nil, nil, nil, nil, nil
		if out.main and out.main.mode == "tell" then out.main = nil end
	end
	-- (3.0.0) an alert is on and nothing on the page says so: its switch
	if not (out.bell and out.bell.on or out.main and out.main.mode == "tell" and out.main.on) then
		out.alert = UI.AlertOffer(out.alert)
	else
		out.alert = nil
	end
	orderInto(out)
	return out
end

-- [acts]
Mod.Acts = {
	back = function() UI.HomeView("where") return true end,
	more = function()
		local home = ui.screens.home
		home.empty.moreOpen = not home.empty.moreOpen
		UI.Refresh(true)
		return true
	end,
	clear = function() UI.SetSearch("") return true end,
	ride = function()
		ui.peek = nil
		UI.Refresh(true)
		return true
	end,
	watch = function(place)
		if not place then return false, "place" end
		toggleWatch(place)
		return true
	end,
	alertsOff = function()
		if UI.AlertsOff() then return true end
		return false, "gone"
	end,
	takeDown = function() UI.CancelBounty() return true end,
	drive = function() UI.SelectTab("Drive") return true end,
	raidAsk = function() raidAction() return true end,
	raidCancel = function() return ConfirmMod.Acts.raidCancel() end,
	-- the driver may have moved since the page was drawn: then nothing opens and the page says what is true now
	-- (its fare too: the page then says so before its button counts, as after a click on the driver's row)
	usual = function(key)
		local d = usualRide()
		if not (d and d.key == key) then
			UI.Refresh(true)
			return false, "moved"
		end
		return CardsMod.Acts.open(CardsMod.StillShown(usualShown, d))
	end,
	pin = function(place)
		if UI.BountyMine() then
			UI.Toast(W.L["Ask for a summon: you already did."], "info")
			return false, "pinned"
		end
		if not place then -- (a bounty is for a place: the player says which one, and then the page asks for the amount)
			local home = ui.screens and ui.screens.home
			local edit = home and home.search and home.search.edit
			if home then home.pinNext = true end
			if edit then call(edit.SetFocus, edit) end
			return edit ~= nil, "place"
		end
		ui.bountyRequested = true
		applySearch(place, true)
		return true
	end,
	ping = function()
		local ok, why
		if type(W.Ping) == "function" then
			ok, why = call(W.Ping)
		elseif type(W.SendChannel) == "function" then
			call(W.SendChannel, "Q")
			ok = true
		end
		if ok then
			W.Sound("ping")
			UI.Toast(why == "recent" and W.L["Drivers were just asked - they're answering"] or W.L["Asked every driver to check in"], "info")
			ui.pingAt = now()
		elseif why == "offline" and not onNetwork() then
			UI.Toast(W.L["Can't send right now"], "warn")
		elseif tonumber(why) then
			ui.pingAt = now() - (20 - tonumber(why))
			UI.Toast(W.Lf("You can ping again in %s s", why), "info")
		else
			UI.Toast(W.L["Can't ping right now"], "warn")
		end
		UI.Refresh(true)
		return ok and true or false, why
	end,
	why = function() UI.OpenHelp("home") return true end,
	-- (only from a real click: the game wants one)
	group = function()
		local GF = W.GroupFinder
		if GF and GF.On() then GF.Search() end
		UI.Refresh(true)
		return true
	end,
	-- nobody was listed when the player looked: once for each look
	nobody = function()
		if W.HourLog then W.Safe("hour log", W.HourLog.HomeEmpty) end
		return true
	end,
}

-- [draw]
-- main, slim, small: how high the gold button, a quiet one and a link are; portal, least: how large the one is that stands where nobody is
-- listed; air: the room over and under it together; bare: what stands there without it;
-- top: the room over the title; clear, under: from the head to the list's edge (what is scrolled away ends there, not at the
-- search field), and from there to the first block
local PAGE = { main = 40, slim = 32, small = 28, portal = 148, least = 84, air = 28, bare = 12, top = 12, under = 2, clear = 6 }
local s -- Home's table (ui.screens.home): what other files and the tests read of the page

local function text(parent, size, tone, justify, weight) return T.Text(parent, size, tone, justify or "LEFT", weight or "regular") end
local function tipFrom(part, field) -- the tooltip of a part whose data says it (tipTitle, tip)
	T.Tip(part, function() local d = part.shown return d and (field and d[field] or d).tipTitle end, function() local d = part.shown return d and (field and d[field] or d).tip end)
end

-- The title and its line beside the window's buttons, the arrow back to "Where to?" before them
local function buildTitle(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.back = T.RoundButton(f, "back", PAGE.small, "card")
	f.title, f.line = text(f, "title", "white", "LEFT", "bold"), text(f, "sub", "quiet", "LEFT", "medium")
	function f.Fit(self, wide)
		local x = self.back:IsShown() and PAGE.small + T.Look("gap.usual") or 0
		self.beside = UI.HeadRoom() -- (what the window's buttons took: homeFrame looks whether they still do)
		local room = wide - x - self.beside + (s.wide and 0 or T.Look("pad.page"))
		-- (a long place: one size smaller, then on two lines. Always measured in the larger size, not as the label stands: "Drivers to Kargath"
		-- fits once it is small, so it was drawn large again, and so on: each time the head had another height and the page was laid out anew)
		local size = T.FitWidth(nil, self.title.wuberText, "title", "bold", self.title) > room and "heading" or "title"
		if self.size ~= size then
			self.size = size
			T.SetFont(self.title, size, "bold")
		end
		local h = T.FitPart(self.title, room)
		local top = math.max(0, 16 - math.floor(T.TextHeight(self.title, 1) / 2 + 0.5))
		T.PlaceOnce(self.back, "TOPLEFT", self, "TOPLEFT", 0, -2)
		T.PlaceOnce(self.title, "TOPLEFT", self, "TOPLEFT", x, -top)
		h = top + h
		if (self.line.wuberText or "") ~= "" then
			T.PlaceOnce(self.line, "TOPLEFT", self, "TOPLEFT", x, -(h + 3))
			h = h + 3 + T.FitPart(self.line, room)
		end
		h = math.max(h, UI.HEAD_ROW - PAGE.top)
		self:SetSize(wide, h)
		return h
	end
	return f
end
local function paintTitle(f, d)
	f.title:SetText(d.title)
	f.line:SetText(d.line or "")
	f.line:SetTextColor(T.RGB(d.lineTone))
	f.back:Offer(d.back, Mod)
end

---------------------------------------------------------------------------
-- The page's own blocks (UI.Block): each one draws its part of Mod.Data, and is not there while that is nil
---------------------------------------------------------------------------
local function pill(parent, h) return T.Pill(parent, "", "dark", INNER, h or PAGE.slim) end
local function bellSign(o, plain) -- the bell's two faces: a bell, or a tick on violet
	o.icon, o.style = o.on and "check" or "bell", o.on and "violet" or plain
	return o
end
-- the least width at which words need no more lines than at the full one: the lines are about even then, and no word stands alone.
-- high: how tall they are at the full width; least: narrower is not tried; measure(width) -> how tall they are there
local function evenWidth(high, least, wide, measure)
	while wide - least > 2 do
		local try = math.floor((least + wide) / 2)
		if measure(try) > high + 1 then least = try else wide = try end
	end
	return wide
end
local function lines(parent, justify) -- words in a frame of their own, as tall as they are; in the middle their lines are even
	local f = CreateFrame("Frame", nil, parent)
	local from = justify == "CENTER" and "TOP" or "TOPLEFT"
	f.text = text(f, "sub", "quiet", justify)
	f.text:SetPoint(from, f, from, 0, 0)
	function f.Fit(self, wide)
		local h = T.FitPart(self.text, wide)
		if from == "TOP" and h > T.DrawnSize("sub") * 1.6 then
			local _, word = FlowMod.Need(self.text) -- (narrower than its longest word it would be drawn smaller)
			local at = evenWidth(h, math.max(math.floor(wide / 2), word), wide, function(w) return T.FitPart(self.text, w) end)
			h = T.FitPart(self.text, at)
		end
		self:SetSize(wide, h)
		return h
	end
	return f
end

-- a small picture and words beside it, as tall as they are
local function small(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.text = text(f, "sub", "white", "LEFT")
	f.face = T.Icon(f, "phone_glyph", 16, "glow", "ARTWORK")
	f.face:SetSize(16, 16)
	function f.Fit(self, wide)
		local gap = 16 + T.Look("gap.usual")
		local w = math.min(math.ceil(T.FitWidth(self.text, self.text.wuberText, "sub", "regular")) + 2, wide - gap)
		local h = math.max(16, T.FitPart(self.text, w))
		self.text:ClearAllPoints()
		self.text:SetPoint("TOPLEFT", self, "TOPLEFT", gap, 0)
		self.face:ClearAllPoints()
		self.face:SetPoint("RIGHT", self.text, "LEFT", -T.Look("gap.usual"), 0)
		self:SetSize(wide, h)
		return h
	end
	return f
end

local OWN = {
	way = { "ride", function(parent) return pill(parent, 36) end, function(b, o)
		o.style, o.icon = "violet", "summon"
		b:Offer(o, Mod)
	end },
	note = { "note", lines, function(f, words)
		f.text:SetTextColor(T.RGB(s.data and s.data.noteTone or "amber"))
		f.text:SetText(words)
	end },
	restart = { "restart", small, function(f, words) f.text:SetText(words) end },
	crewask = { "crewask", function(parent) return W.Mod("UI.Driver.Draw").Ask.build({}, parent) end,
		function(f, d) W.Mod("UI.Driver.Draw").Ask.paint(f, d) end },
	own = { "own", function(parent)
		local row = T.ItemRow(parent, { left = "icon", right = { "chevron" } })
		row.item = { icon = "summon", kind = "raised" }
		function row.onClick() UI.Act(Mod, "drive") end
		return row
	end, function(row, d)
		local it = row.item
		it.title, it.sub, it.tip = d.title, d.sub, d.tip
		row:Set(it)
	end },
	bell = { "bell", pill, function(b, o) b:Offer(bellSign(o, "dark"), Mod) end },
	alert = { "alert", pill, function(b, o) b:Offer(o, Mod) end },
	miss = { "miss", lines, function(f, words) f.text:SetText(words) end },
	bounty = { "bounty", function(parent)
		local row = T.ItemRow(parent, { left = "icon", right = { "button" }, mod = Mod })
		row.item = { icon = "coin", iconTone = "gold", kind = "gold" }
		return row
	end, function(row, d)
		local it = row.item
		it.title, it.sub, it.offer, it.tip = d.title, d.sub, d.down, d.tip
		row:Set(it)
	end },
	raid = { "raid", function(parent)
		local row = T.ItemRow(parent, { left = "icon", right = { "button" }, mod = Mod })
		row.item = { icon = "summon", kind = "raised" }
		return row
	end, function(row, d)
		local it = row.item
		it.title, it.sub, it.offer, it.tip = d.title, d.queued and d.sub or d.sub .. "\n" .. d.kicker, d.cancel, d.tip
		row:Set(it)
	end },
	group = { "group", function(parent)
		local row = T.ItemRow(parent, { left = "icon" })
		row.item = { icon = "signal", kind = "plain" }
		function row.onClick() UI.Act(Mod, "group") end
		return row
	end, function(row, d)
		local it = row.item
		it.title, it.sub, it.off, it.tip = d.title, d.off or d.extra, d.off, d.tip
		row:Set(it)
	end },
	recruit = { "recruit", function(parent) return lines(parent, "CENTER") end, function(f, d) f.text:SetText(d.line) end },
	-- drivers seen earlier today, by place (UI.Rider.ListBar draws it)
	seen = { "seen", function(parent)
		local block = ListBarMod.BuildSeenBlock(parent, function(place) UI.Act(Mod, "watch", place) end, function(b) return tellTip({ arg = b.place }) end)
		function block.Fit(self) return self.high end
		return block
	end, function(block, d) block.high = ListBarMod.LayoutSeenBlock(block, d.list, isWatching, d.most) end },
}

-- Nobody is listed: the portal, nearly shut, while the page has the room for it; then what is so, and what helps
local function buildEmpty(parent)
	local f = CreateFrame("Frame", nil, parent)
	local c = T.Column(f, { pad = 0, gap = "gap.small" })
	f.spot = CreateFrame("Frame", nil, c.body)
	f.spot:SetHeight(PAGE.bare)
	f.portal = W.FX.Portal(f.spot, PAGE.portal, { ring = true })
	if f.portal then
		f.portal:SetPoint("CENTER", f.spot, "CENTER", 0, 0)
		f.portal:Set({ open = 0.3, dim = 0.35 })
	end
	c:Add(f.spot)
	f.title = text(c.body, "heading", "white", "CENTER", "bold")
	f.head = c:Add(c:Row({ f.title }, { fill = f.title }), { gap = "gap.usual" })
	f.words = c:Add(lines(c.body, "CENTER"), { gap = 6 })
	f.line = f.words.text
	f.own = c:Add(pill(c.body, 38), { gap = "gap.big" })
	f.words:EnableMouse(true)
	tipFrom(f.words)
	return f
end
local function paintEmpty(f, d)
	f.title:SetText(d.title)
	f.line:SetText(d.line or "")
	f.words:SetShown((d.line or "") ~= "") -- (with nothing to say it would keep its last place, and take the clicks there)
	f.words.shown = d
	f.own:Offer(d.own, Mod)
end

-- "More": a quiet link, and under it, once it is opened, what else a player can do
local MORE_FIELDS = { "icon", "iconTone", "title", "off", "act", "arg", "tipTitle", "tip" }
local function buildMore(parent)
	local f = CreateFrame("Frame", nil, parent)
	local c = T.Column(f, { pad = 0, gap = "gap.small" })
	f.link = T.Pill(c.body, "", "ghost", 96, PAGE.small)
	c:Add(c:Row({ f.link }, { align = "CENTER" }))
	f.list = c:Add(T.List(c.body, { scroll = false, gap = "gap.small", fields = MORE_FIELDS, build = function(host)
		local row = T.ItemRow(host, { left = "icon" })
		function row.onClick(self) UI.Act(Mod, self.wuberShown.act, self.wuberShown.arg) end
		T.Tip(row, function(self) return self.wuberShown and self.wuberShown.tipTitle end, function(self) return self.wuberShown.tip end)
		return row
	end, paint = function(row, it) row:Set(it) end }))
	return f
end
local function paintMore(f, d)
	f.link:Offer(d.link, Mod)
	f.list:SetShown(d.open)
	if d.open then f.list:Set(d.items) end
end
OWN.empty = { "empty", buildEmpty, paintEmpty }
OWN.more = { "more", buildMore, paintMore }

-- (it shows whenever its part of the data is there)
local function ownBlocks()
	for id, b in pairs(OWN) do
		local field, build, paint = b[1], b[2], b[3]
		UI.Block("home", id, {
			Data = function(d)
				local v = d and d[field]
				if v == nil then return nil end
				return type(v) == "table" and v or d
			end,
			Build = function(parent)
				local part = build(parent)
				s.parts[id] = part
				return part
			end,
			Paint = function(part, v) paint(part, type(v[field]) == "string" and v[field] or v) end,
		})
	end
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local function groundColour()
	local r, g, b = T.RGB(T.Look("track.solid"))
	return r, g, b, 1 -- (whole: nothing comes through, whatever the look says)
end

-- What loses its strength at the page's edges, part by part: a list's own rows, what a block names itself (softParts), else the block.
-- (Not a tall block that names nothing: it would pale as a whole.)
local TALL = 150
-- (a paused driver's row is faint by itself: near the edge it loses that much of what it has)
local function ownStrength(c)
	for _, part in ipairs(c.soft) do
		local own = part.alphaNow or part.alphaSet
		if own and part.softAlpha then
			local alpha = own * part.softAlpha
			if math.abs((N(part:GetAlpha()) or 1) - alpha) > 0.01 then part:SetAlpha(alpha) end
		end
	end
end
local function soften(c, d)
	local soft, n = c.soft, 0
	local function add(part)
		n = n + 1
		soft[n] = part
	end
	for _, part in ipairs({ c.body:GetChildren() }) do
		local own = part:IsShown() and part.softParts
		if type(own) == "function" then own = own(part) end
		if type(own) == "table" then
			for _, one in ipairs(own) do add(one) end
		elseif not part:IsShown() then
			own = nil
		elseif type(part.Row) == "function" then -- (a T.List)
			for _, driver in ipairs(d.list) do
				local row = part:Row(driver.key)
				if row then add(row) end
			end
		elseif (N(part:GetHeight()) or 0) <= TALL then
			add(part)
		else
			part:SetAlpha(1)
		end
	end
	for i = #soft, n + 1, -1 do soft[i] = nil end
	c:Soften()
	ownStrength(c)
end

-- The big portal takes the room the words leave, and is as large as that allows. Where too little is left for it, or the player has
-- something to scroll for, there is none.
local function placePortal(d)
	local f, c, size = s.parts.empty, s.column, 0
	if d.empty and f and f.portal then
		f.spot:SetHeight(1)
		c:Layout()
		local free = (N(c.scroll:GetHeight()) or 0) - (N(c.body:GetHeight()) or 0) - PAGE.air
		size = free >= PAGE.least and math.min(PAGE.portal, 4 * math.floor(free / 4)) or 0
		f.portal:SetShown(size > 0)
		if size > 0 then f.portal:SetSize(size, size) end
		f.spot:SetHeight(size > 0 and size + PAGE.air or KitMod.clamp(free + PAGE.air + 1, 1, PAGE.bare)) -- (the bare strip gives way before the last line does: Korean)
		if size > 0 then f.portal:Play() else f.portal:Stop() end
	end
end

local function showWhere(d, on)
	if on and not s.where then
		s.sheet = CreateFrame("Frame", nil, s.frame)
		s.sheet:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, 0)
		s.sheet:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 0, 0)
		s.where = ConfirmMod.buildWhere(s, s.sheet)
		-- (how low the page's own words end when they stand close together: what is to find room under them asks this)
		s.where.low = CreateFrame("Frame", nil, s.where)
		s.where.low:SetSize(INNER, 1)
		-- a tile may be see-through: each gets a solid ground of its own shape
		for _, t in ipairs(s.where.tiles) do
			local ground = (t.surface and T.Wash or T.Rounded)(t, "card", nil, "BACKGROUND", -6) -- (the tile's own corner, cut as the tile is)
			local function paint() ground:SetColor({ groundColour() }) end
			paint()
			T.OnTheme(ground, paint) -- (kept by the tile: t.ground)
			t.ground = ground
		end
	end
	if s.where then
		-- (its request goes with it)
		if not on and s.where:IsShown() and ui.armedPlace and ui.armedPlace.button == s.where.go then UI.ArmPlaceRequest(nil) end
		setShown(s.where, on)
	end
	setShown(s.head, not on)
	setShown(s.view, not on)
	if not on then
		if s.shelf then s.shelf.first = nil end -- (what opened the card's order was no click on it here: the arrow leads back to stay)
		return
	end
	ConfirmMod.updateWhere(s, d.all)
	local w = s.where
	w.row1, w.row2 = N(w.tiles[1]:GetHeight()) or 0, N(w.tiles[4]:GetHeight()) or 0 -- (what their words need, before they get more)
	UI.HeadHit()
end

-- "Where to?" is made by UI.Rider.Confirm, line under line from the top. Here its parts share the height of the page: the words stand in
-- the middle of their tiles and of the gold button, a text of two lines gets two even ones, and the room that is left goes to the tiles
-- first and then in equal parts between the tiles, the button with its words, what stands over "See all drivers" (s.shelf.over), that
-- button, and at the bottom the Explore row and Wuber Eats (s.shelf).
-- gap, close: the room between two parts as it should be, and at least; tile: how much a row of tiles may grow; under: from
-- the button to its words; edge, foot: under "See all drivers" and under Explore and Eats, when they are the page's last; near: the least
-- over and under "See all drivers" on a full page (the button is higher than its words, so it brings room of its own)
local SHARE = { gap = 16, close = 6, tile = 40, under = 8, line = 4, words = 3, edge = 4, foot = 8, near = 3 }

-- the title and the line under it in the middle of their button
local function middle(b, high)
	local gap = b.sub:IsShown() and SHARE.words or 0
	local title, sub = math.ceil(N(b.title:GetStringHeight()) or 0), gap > 0 and math.ceil(N(b.sub:GetStringHeight()) or 0) or 0
	b.title:ClearAllPoints()
	b.title:SetPoint(b == s.where.go and "TOP" or "TOPLEFT", b, b == s.where.go and "TOP" or "TOPLEFT", b == s.where.go and 0 or 12, -math.floor((high - title - gap - sub) / 2 + 0.5))
	if gap > 0 then
		b.sub:ClearAllPoints()
		b.sub:SetPoint(b == s.where.go and "TOP" or "TOPLEFT", b.title, b == s.where.go and "BOTTOM" or "BOTTOMLEFT", 0, -gap)
	end
end

-- as narrow as the text can be without one more line: its lines are even then, and no word stands alone
local function even(fs)
	local words, size = fs:GetText(), N(fs:GetStringHeight()) or 0
	if fs.evenFor == words and fs.evenHigh == size then return size end
	fs:SetWidth(INNER)
	local high = N(fs:GetStringHeight()) or 0
	local low, wide = math.floor(INNER / 2), INNER
	if high > T.DrawnSize("sub") * 1.6 then
		wide = evenWidth(high, low, wide, function(w)
			fs:SetWidth(w)
			return N(fs:GetStringHeight()) or 0
		end)
	end
	fs:SetWidth(wide)
	fs.evenFor, fs.evenHigh = words, N(fs:GetStringHeight()) or 0
	return fs.evenHigh
end

local function stands(f, y)
	f:ClearAllPoints()
	f:SetPoint("TOP", s.where, "TOP", 0, -y)
end

-- what stands over "See all drivers", while it shows, and how tall it is: the way back to a ride, an update that waits, an order on its way
local function overPart()
	local over = s.shelf and s.shelf.over
	if over and over:IsShown() then return over, N(over:GetHeight()) or 0 end
	return nil, 0
end

-- What the summon's part of the page needs: from (where the head ends) and high (the page's end), both from the page's top, and go, the
-- button with its words. w.low then stands where "See all drivers" ends, in a fight right under what is there now, else as high as it can go.
local function measure(fight)
	local w = s.where
	local top, bottom, head = N(w:GetTop()), N(w:GetBottom()), N(w.count:GetBottom())
	if not (top and bottom and head) then return end
	local words = w.pay2:IsShown() and even(w.pay1) + SHARE.line + even(w.pay2) + SHARE.under or 0
	if w.help and w.help:IsShown() then words = even(w.pay1) + SHARE.line + (N(w.help:GetHeight()) or 0) + SHARE.under end -- (the way out of a group)
	local go = (N(w.go:GetHeight()) or 0) + words
	local from = top - head
	local over, overHigh = overPart()
	local y = (fight and w.share and w.share.go or from + SHARE.close * 2 + w.row1 + 8 + w.row2) + go + SHARE.near
	if over then y = y + overHigh + SHARE.close end
	stands(w.low, y + w.allBtn:GetHeight()) -- (it is 1 tall itself, and the row stays 2 under it: together SHARE.near)
	return from, top - bottom, go
end

-- shelf: Wuber Eats, or nil. In a fight the safe button over the gold one can't move, so what is there stays where it is and what comes
-- goes to the foot of the page; "See all drivers" makes room for it, right under the words.
local function shareWhere(shelf, fight)
	local w = s.where
	local from, high, go = measure(fight)
	if not from then return end
	local shelfHigh, over, overHigh = shelf and N(shelf:GetHeight()) or 0, overPart()
	local all = N(w.allBtn:GetHeight()) or 0
	fight = fight and w.share ~= nil
	if not (fight and w.share.shelfHigh == shelfHigh and w.share.overHigh == overHigh) then
		-- (the row finds out by itself whether it has room; it asks from "See all drivers" to what stands under it)
		if shelf then stands(shelf, high - SHARE.edge - shelfHigh) end
		local row = UI.FlightMap and UI.FlightMap.WhereSlot(w, shelf, w.low, shelf and SHARE.close or SHARE.edge)
		if row and (N(row:GetWidth()) or 0) > INNER then row:SetWidth(INNER) end -- (as wide as the tiles)
		w.share = w.share or {}
		local d, rowHigh = w.share, row and N(row:GetHeight()) or 0
		local last = high - SHARE.edge - all -- (where "See all drivers" stands with nothing under it)
		if fight then
			local y = d.go + go
			local moved = d.overHigh ~= overHigh
			if moved then d.over = y + SHARE.close end
			if over then y = y + overHigh + SHARE.close end
			d.shelf = high - SHARE.edge - shelfHigh
			d.rowY = (shelf and d.shelf - SHARE.close or high - SHARE.edge) - rowHigh
			local under = (row and d.rowY or shelf and d.shelf or high + SHARE.near) - SHARE.near - all -- (the lowest it can stand)
			if moved or d.all > under then d.all = math.max(y + SHARE.near, math.min(y + SHARE.close, under)) end
		else
			local parts = 2 + (over and 1 or 0) + (row and 1 or 0) + (shelf and 1 or 0)
			local free = high - SHARE.edge - from - w.row1 - 8 - w.row2 - go - overHigh - all - rowHigh - shelfHigh
			local foot = (row or shelf) and KitMod.clamp(free - (parts + 1) * SHARE.close, 0, SHARE.foot - SHARE.edge) or 0
			local near = math.max(SHARE.near, SHARE.close - math.max(0, (parts + 1) * SHARE.close - free) / 2)
			free = free - foot
			local grow = KitMod.clamp(math.floor((free - (parts + 1) * SHARE.gap) / 2), 0, SHARE.tile)
			local head = KitMod.clamp((free - grow * 2) / (parts + 1), SHARE.close, SHARE.gap) -- (the page's name belongs to the tiles)
			local gap = math.max(SHARE.close, (free - grow * 2 - head) / parts)
			d.grid, d.h1, d.h2 = from + head, w.row1 + grow, w.row2 + grow
			d.go = d.grid + d.h1 + 8 + d.h2 + gap
			d.over = d.go + go + gap
			if near < SHARE.close then gap = near end
			d.all = over and d.over + overHigh + gap or d.go + go + gap
			d.rowY = d.all + all + gap
			d.shelf = row and d.rowY + rowHigh + math.max(gap, SHARE.close) or d.rowY
			if not (row or shelf) then d.all = last end
		end
		d.row, d.shelfHigh, d.overHigh = row, shelfHigh, overHigh
	end
	local d = w.share
	stands(w.grid, d.grid)
	w.grid:SetHeight(d.h1 + 8 + d.h2)
	for i, t in ipairs(w.tiles) do
		local high = i <= 2 and d.h1 or d.h2
		t:SetHeight(high)
		t:SetPoint("TOPLEFT", w.grid, "TOPLEFT", i % 2 == 1 and 0 or (N(t:GetWidth()) or 0) + 8, i <= 2 and 0 or -(d.h1 + 8))
		middle(t, high)
	end
	middle(w.go, N(w.go:GetHeight()) or 0)
	-- (in the colour its look gives the words on a gold button: "ink" is white in the light themes)
	w.go.title:SetTextColor(w.go.label:GetTextColor())
	w.go.sub:SetTextColor(w.go.label:GetTextColor())
	w.pay1:ClearAllPoints()
	w.pay1:SetPoint("TOP", w.go, "BOTTOM", 0, -SHARE.under)
	w.pay2:SetPoint("TOP", w.pay1, "BOTTOM", 0, -SHARE.line)
	if not fight then
		stands(w.go, d.go)
		if UI.SyncSecure then UI.SyncSecure() end
	end
	if over then stands(over, d.over) end
	stands(w.allBtn, d.all)
	if d.row and d.row:IsShown() then stands(d.row, d.rowY) end
	if shelf then stands(shelf, d.shelf) end
end

-- What Home itself has to say on "Where to?" (the plain page every player starts on). Over "See all drivers" (p.over): a ride under way,
-- the way back to it, and nothing else; an update that waits for a new start of the game, its row; the switch of an alert that is on
-- (UI.AlertOffer); an order of Wuber Eats on its way. Under
-- it, at the page's bottom (p): the line of a Mage who delivers. That page does not scroll, for its gold button is the one that asks for a summon.
local function placePart(where)
	local p = CreateFrame("Frame", nil, where)
	p:SetSize(INNER, 1)
	p:SetPoint("BOTTOM", where, "BOTTOM", 0, SHARE.foot)
	p.column = T.Column(p, { pad = 0 })
	function p.column.onHeight(_, full) p:SetHeight(math.max(1, full)) end
	return p
end
local function buildPlace(where)
	local p = placePart(where)
	p.over = placePart(where)
	local c = p.over.column
	p.way = c:Add(OWN.way[2](c.body))
	p.restart = c:Add(OWN.restart[2](c.body))
	p.crewask = c:Add(OWN.crewask[2](c.body))
	p.alert = c:Add(OWN.alert[2](c.body))
	return p
end

local function fillPlace(d)
	local w, p = s.where, s.shelf
	UI.BlockArg("home", d)
	local part = d.eats and UI.BlockPart("home", "eats", s.column.body)
	part = part and part:IsShown() and part or nil
	if not part and s.content.wuberEatsCard then s.content.wuberEatsCard:Hide() end
	local bell = w.data.ask
	local alert = not (bell and bell.act == "watch" and bell.on) and d.alert or nil
	if not (part or d.ride or d.restart or d.crewask or alert) then
		if p then
			p:Hide()
			p.over:Hide()
		end
		shareWhere(nil, d.fight)
		return
	end
	if not p then
		p = buildPlace(w)
		s.shelf = p
	end
	local running = part ~= nil and d.running
	local c = running and p.over.column or p.column
	if part and part.wuberIn ~= c then c:Add(part) end
	setShown(p, part ~= nil and not running)
	setShown(p.over, running or d.ride ~= nil or d.restart ~= nil or d.crewask ~= nil or alert ~= nil)
	p.way:SetShown(d.ride ~= nil)
	if d.ride then OWN.way[3](p.way, d.ride) end
	p.restart:SetShown(d.restart ~= nil)
	if d.restart then OWN.restart[3](p.restart, d.restart) end
	p.crewask:SetShown(d.crewask ~= nil)
	if d.crewask then OWN.crewask[3](p.crewask, d.crewask) end
	p.alert:SetShown(alert ~= nil)
	if alert then OWN.alert[3](p.alert, alert) end
	p.over.column:Layout()
	p.column:Layout()
	s.content.wuberEatsCard = part or s.content.wuberEatsCard
	shareWhere(p:IsShown() and p or nil, d.fight)
end

-- the scroll as other files know it: ui.scroll, ui.scrollMax, and ui.scrollTarget, which they may write
local function followScroll()
	local scroll = s.column.scroll
	ui.scroll, ui.scrollMax = scroll.offset or 0, scroll.max or 0
	if s.scrolled ~= ui.scrollTarget then scroll:ScrollTo(ui.scrollTarget or 0, ui.scrollTarget == 0) end
	ui.scrollTarget = scroll.target or 0
	s.scrolled = ui.scrollTarget
end

local function draw()
	if not s.frame:IsShown() then return end -- (on the way to this page the window asks twice, and the second time it is on the screen)
	local d = Mod.Data({ wide = s.wide, more = s.empty.moreOpen, pin = s.pinNext }, s.data)
	s.data = d
	-- the map beside the list, and the place searched for on the world map
	if s.wide then
		s.mapOld = not s.map:IsVisible() -- (behind "World": drawn when it is looked at)
		if not s.mapOld then HomeMapMod.updateMap(s.map, d.all) end
		if s.wideFocus ~= (d.place or false) then
			s.wideFocus = d.place or false
			W.Mod("UI.Rider.WorldMap").Show(nil, { holder = s.holder, focus = s.wideFocus })
		end
	end
	local where = d.view == "where"
	if d.asking and not where then ConfirmMod.LookAgain() end
	showWhere(d, where)
	if d.nobody and not d.asking and s.frame:IsVisible() and not ui.closing and not s.emptyLogged then
		s.emptyLogged = true
		UI.Act(Mod, "nobody")
	end
	if where then
		fillPlace(d)
		return
	end
	UI.BlockArg("home", d)
	paintTitle(s.titles, d)
	UI.BlockPart("home", "search", s.top.body) -- (not through W.L: the part's name in the code)
	s.top:Layout()
	UI.HeadHit()
	local c = s.column
	c:Blocks("home", d.order, { gap = "gap.usual" })
	if #d.list == 0 and next(ui.cards) then -- (nobody is listed: the list was not asked, and none of its rows is on the page)
		for key in pairs(ui.cards) do ui.cards[key] = nil end
	end
	if not s.content.wuberEatsCard then -- (where the tests look for it: the part itself, or what stands in it)
		for _, f in ipairs({ s.content:GetChildren() }) do s.content.wuberEatsCard = f.wuberEatsCard or f.onHome and f or s.content.wuberEatsCard end
	end
	s.main:Offer(d.main and (d.main.mode == "tell" and bellSign(d.main, "primary") or d.main), Mod)
	s.main.mode = d.main and d.main.mode
	local r = d.recruit
	setShown(s.pair, r ~= nil)
	if UI.Share then UI.Share.Sync() end
	c:Layout()
	placePortal(d)
	c:Layout()
	followScroll()
	soften(c, d)
	if d.empty and d.empty.grace and not s.graceAt then -- (joining the network is no trouble yet; say so if it stays so)
		s.graceAt = true
		W.After(d.empty.grace, function()
			s.graceAt = nil
			UI.Refresh()
		end)
	end
end

-- "Tell a Warlock": a line for guild or party. The click is the secure button's over it (UI.Share), so it lies in the pinned foot.
local function tellPill(parent)
	local b = T.Pill(parent, W.L["Tell a Warlock"], "dark", INNER, PAGE.slim)
	T.Tip(b, W.L["Tell a Warlock"], function() return s.data and s.data.recruit and s.data.recruit.tellTip end)
	b:Hide()
	if UI.Share then
		UI.Share.Register(b, function()
			if not (s.pair and s.pair:IsShown() and s.data and s.data.recruit) or toldLately(b) then return nil end
			local toChat = W.L["Know a Warlock? Wuber is looking for summon drivers on this realm."]
			return toChat
		end, { guild = true, label = W.L["Tell a Warlock"], onShared = function()
			b.sharedAt = now()
			UI.Refresh(true)
		end })
	end
	return b
end

local function buildHome(body)
	s = { frame = CreateFrame("Frame", nil, body), parts = {}, empty = { moreOpen = false } }
	local home, page = s.frame, T.Look("pad.page")
	home:SetAllPoints(body)
	safeScript(home, "OnHide", function()
		s.emptyLogged, s.empty.moreOpen, s.pinNext, ui.bountyRequested = false, false, nil, nil
	end)
	ownBlocks()
	Mod.guests()
	-- what stays: the title, its line, the search and the place chips
	s.head = CreateFrame("Frame", nil, home)
	s.head:SetPoint("TOPLEFT", home, "TOPLEFT", page, -PAGE.top)
	s.head:SetPoint("TOPRIGHT", home, "TOPRIGHT", -page, -PAGE.top)
	s.head:SetHeight(1)
	s.top = T.Column(s.head, { pad = 0, gap = "gap.usual" })
	s.titles = s.top:Add(buildTitle(s.top.body))
	s.header, s.count, s.back = s.titles.title, s.titles.line, s.titles.back
	UI.HeadControl(s.back) -- (the strip the window is dragged by ends before it: else a click on it would drag the window)
	-- (other files write into the search before the page is drawn for the first time. No driver is asked for yet: that draw comes at once)
	UI.BlockArg("home", { all = {}, list = {} })
	local find = s.top:Add(UI.BlockPart("home", "search", s.top.body)) -- (not through W.L: the same name)
	s.search, s.chips = find.search, find.chips
	-- the page itself, and its pinned foot
	s.view = CreateFrame("Frame", nil, home)
	s.view:SetPoint("TOPLEFT", s.head, "BOTTOMLEFT", -page, -PAGE.clear) -- (it scrolls away under the head: no word is ever behind the search box)
	s.head:SetFrameLevel((N(s.view:GetFrameLevel()) or 0) + 20)
	s.view:SetPoint("BOTTOMRIGHT", home, "BOTTOMRIGHT", 0, 0)
	-- (a head that gets lower after the redraw leaves the list more room: laid out again, what the new edge would cut goes soft)
	function s.top.onHeight(_, full)
		s.head:SetHeight(math.max(1, full))
		if s.column.laidW and s.view:IsVisible() then s.column:Layout() end
	end
	local c = W.Mod("UI.Rider.Trips").Scrolling(s.view, { scroll = true, foot = true, over = PAGE.under })
	s.column, s.clip, s.content = c, c.scroll, c.body
	local moved = c.onScroll
	function c.onScroll(top, max)
		moved(top, max)
		ownStrength(c)
		ui.scroll, ui.scrollMax = top, max
		ui.scrollTarget = c.scroll.target or top
		s.scrolled = ui.scrollTarget
		if UI.HeardBlock then UI.HeardBlock.Scrolled() end -- (its Whisper button follows once the page has settled)
	end
	s.main = T.Pill(c.body, "", "primary", INNER, PAGE.main)
	T.SetFont(s.main.label, "body", "bold")
	c:Foot(s.main)
	s.tell = tellPill(c.body)
	s.pair = c:Foot(c:Grid({ s.tell }, { cols = 1 }), { gap = "gap.usual" })

	function s.enter()
		ui.manual, ui.confirmKey, s.staggerNext = "home", nil, true
		A.FadeIn(s.view, T.MOTION.fade)
	end
	s.update = draw
	function s.tick() -- every 10 s while it shows: the ages in the tooltips, and a row that went quiet (130 s)
		local quiet = false
		if UI.HeardBlock then UI.HeardBlock.Tick(s) end
		for _, row in pairs(ui.cards) do
			if row.view and row.view.heard then
				row.updated = CardsMod.updatedText(row.view)
				if (CardsMod.heardText(row.view) ~= nil) ~= (row.quiet == true) then quiet = true end
			end
		end
		if quiet then UI.Refresh(true) end
	end
	UI.Fold.Register("ride", { build = function(holder) s.holder = holder end, layout = function(on, holder) Mod.foldLayout(s, on, holder) end })
	home:Hide() -- (until the window shows it)
	return s
end

-- The wide window: the list on the left as it is, the map of here or of the world on the right.
function Mod.foldLayout(page, unfolded, holder)
	s = page
	s.wide = unfolded and true or false
	if s.wide then
		if not s.map then
			s.map = HomeMapMod.buildMapPanel(s.frame)
			s.map:Hide()
			s.map:HookScript("OnShow", function(m)
				if not s.mapOld then return end
				s.mapOld = false
				HomeMapMod.updateMap(m, UI.Drivers())
			end)
		end
		HomeMapMod.Dock(s.map, holder)
		s.map:Show()
		s.wideFocus = nil
		W.Mod("UI.Rider.WorldMap").Build(holder, { here = s.map })
		HomeMapMod.updateMap(s.map, UI.Drivers())
	elseif s.map then
		HomeMapMod.Undock(s.map)
		s.map:Hide() -- (narrow: the list has the whole page)
	end
	UI.Refresh(true)
end

-- Every frame while Home shows: the window's buttons came or went since the title was laid (the fold button does so between two
-- draws), and somebody else moved the list (a new search starts at its top)
local function homeFrame(page)
	-- (3.0.0) asked of the title itself: a button that went and came back between two frames left it the button's own place
	if page.head:IsShown() and UI.HeadRoom() ~= page.titles.beside then page.top:Layout() end
	if page.column and page.view:IsShown() and page.scrolled ~= ui.scrollTarget then followScroll() end
end
Mod.buildHome, Mod.homeFrame = buildHome, homeFrame

-- [end]
---------------------------------------------------------------------------
-- The blocks of parts that draw into a frame they are given: the names heard in chat, and the cards that put themselves on a page. (Every
-- other part brings its block itself.) Each has a frame of its own.
---------------------------------------------------------------------------
local function host(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(INNER, 1)
	f.high = 0
	function f.Fit(self, wide)
		self:SetSize(wide, math.max(1, self.high))
		return self.high
	end
	return f
end
-- a part placed by hand stands in its host -> the host is this tall, or gone
local function stand(f, high, part)
	f.high = math.max(0, high or 0)
	if f.high <= 0 then f:Hide() return end
	if part then
		if part:GetParent() ~= f then part:SetParent(f) end
		part:ClearAllPoints()
		part:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
		part:Show()
	end
end
function Mod.guests()
	UI.Block("home", "heard", { Data = function(d)
		-- (it has nothing to say while a Wuber driver is open, and would go through every driver to find that out)
		if s.heardRows and s.heardRows:IsShown() then return d end
		for _, driver in ipairs(d.all) do if driver.state == "open" then return nil end end
		return d
	end, Build = host, Paint = function(f)
		local was = s.content
		s.content = f
		local h = UI.HeardBlock and UI.HeardBlock.Layout(s) or 0
		s.content = was
		f.softParts = s.heardPool
		stand(f, h, s.heardRows)
	end })
	-- the cards that put themselves on a page: the scroll's, the features'
	local function card(id, slot)
		UI.Block("home", id, { Data = function(d) return d end, Build = host, Paint = function(f) stand(f, (tonumber((slot(f))) or 0) - 8, nil) end })
	end
	card("hop", function(f)
		local hop = W.Mod("UI.Rider.ScrollHop")
		if hop.HomeSlot then return hop.HomeSlot(f, INNER, 0, 0) end
	end)
	card("cards", function(f) return W.FeatureCards("home", f, INNER, 0, 0) end)
end

function Mod.pickWhereTiles(all) return ConfirmMod.pickWhereTiles(all) end
Mod.defaultWatchPlace = defaultWatchPlace

-- (REC-01) /wuber why, read only: why "Your usual" (the card, s.update) is not on Home, or nil when it
-- shows; the first rule in s.update's order.
function Mod.WhyUsual()
	if ui.filter then return W.L["Your usual: hidden while you search."] end
	if usualRide() then return nil end
	local upl = usualPlace()
	if not upl then return W.L["Your usual: no rides yet, so no usual place."] end
	if atHere(upl) then return W.L["Your usual: you are already there."] end
	-- (REV-r28-4) name the usual driver when somebody else is open at the place
	local u, k2 = call(W.Usual)
	local key
	if type(u) == "table" then
		key = S(u.driverKey) or S(u.key) or (S(u.driver) and W.Key(u.driver))
	else
		key = S(k2)
	end
	local d = key and UI.Driver(key)
	if d and d.key ~= myKey() then
		local other = false
		for _, o in ipairs(UI.Drivers()) do
			local od = S(o.dest)
			if o.state == "open" and o.key ~= d.key and o.key ~= myKey() and od
				and (od == upl or (type(W.GoesTo) == "function" and call(W.GoesTo, od, upl) == true)) then
				other = true
				break
			end
		end
		local nm = S(d.who) or (S(d.name) and W.ShowName(S(d.name), "driver", "as")) or (S(d.key) and W.ShowName(S(d.key), "driver", "as"))
		if d.state == "paused" and nm then return W.Lf("Your usual: %s is paused right now.", nm) end
		if other and nm then return W.Lf("Your usual: %s is not open at %s right now.", nm, upl) end
	elseif not d and key then
		local nm = S(type(u) == "table" and u.driver) and W.ShowName(S(u.driver), "driver", "as") or W.ShowName(key, "driver", "as")
		for _, o in ipairs(UI.Drivers()) do
			local od = S(o.dest)
			if o.state == "open" and o.key ~= myKey() and od
				and (od == upl or (type(W.GoesTo) == "function" and call(W.GoesTo, od, upl) == true)) then
				return W.Lf("Your usual: %s is not open at %s right now.", nm, upl)
			end
		end
	end
	return W.Lf("Your usual: nobody is open at %s.", upl)
end
local BOUNTY_WHY = W.LWords(function() return {
	drive = W.L["What riders want: off in Settings."],
	served = W.L["Ask for a summon: a driver already serves that place."],
	online = W.L["Ask for a summon: drivers are online right now."],
	raid = W.L["Ask for a summon: not while your raid runs summons."],
	place = W.L["Ask for a summon: only for a town or city."],
	here = W.L["Ask for a summon: you are already there."],
	net = W.L["Ask for a summon: Wuber can't send messages right now."],
	pinned = W.L["Ask for a summon: you already did."],
	own = W.L["Ask for a summon: you are an open driver."],
} end)
-- why UI.BountyPlace said no: an open driver serves it, or it is no town or city
local function bountyMiss(place, all)
	for _, d in ipairs(all) do
		local dest = d.state == "open" and S(d.dest)
		if dest and ((type(W.GoesTo) == "function" and call(W.GoesTo, dest, place) == true) or dest:lower() == place:lower()) then
			return BOUNTY_WHY.served
		end
	end
	return BOUNTY_WHY.place
end
-- (REC-01) /wuber why, read only: why no bounty is offered on Home (the empty state's bounty card for a
-- searched place, or its "Pin a bounty for" pill for the usual place), in s.update's order; for an open
-- driver, the console's "Show what riders want" switch first. nil when an offer shows or none is due.
function Mod.WhyBounty()
	local DR, dd = W.Drive, W.db and W.db.drive
	if type(DR) == "table" and call(DR.IsOpen) == true and type(dd) == "table" and type(dd.opts) == "table"
		and dd.opts.watchBounty == false then
		return BOUNTY_WHY.drive
	end
	local f = ui.filter
	local wplace = f and S(f.place)
	local up = (not f) and usualPlace() or nil
	if not (wplace or up) then return nil end
	local all = UI.Drivers()
	for _, d in ipairs(all) do
		if matches(d, f) then return wplace and BOUNTY_WHY.served or BOUNTY_WHY.online end
	end
	if UI.RaidHere() then return BOUNTY_WHY.raid end
	if wplace then
		wplace = ConfirmMod.OnlyTown(wplace)
		local bplace = UI.BountyPlace(wplace, all)
		if not bplace then return bountyMiss(wplace, all) end
		return atHere(bplace) and BOUNTY_WHY.here or nil
	end
	if not onNetwork() then return BOUNTY_WHY.net end
	if atHere(up) then return BOUNTY_WHY.here end
	if UI.BountyMine() then return BOUNTY_WHY.pinned end
	if not UI.BountyPlace(up, all) then return bountyMiss(up, all) end
	if ownBeacon() then return BOUNTY_WHY.own end
	return nil
end
W.Listen("SETTINGS", function(key)
	if key == "advanced" or key == "groupFinder" or key == "heardSellers" then UI.Refresh(true) end
end)

-- An order begins or ends, or this Mage starts or stops: nobody else has the page drawn for it.
W.Listen("EATS", function()
	if s and s.data and UI.IsShown() and ui.screen == "home" and (eatsHere() ~= s.data.eats or orderRuns() ~= s.data.running) then UI.Refresh(true) end
end)
-- (Group Finder) a search began, ended or changed the listed drivers: the rows and the cards are drawn again
W.Listen("GROUPFINDER", function()
	if W.GroupFinder and W.GroupFinder.On() then UI.Refresh(true) end
end)
