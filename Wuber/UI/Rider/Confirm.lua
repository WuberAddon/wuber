-- Module: UI.Rider.Confirm
-- Purpose: every page that asks for a summon: a driver's page, a place's page, Ride home's "Where to?" and "Ask for a summon" (a wish pinned
--   for a place nobody goes to), the answer to that wish, the raid's own summons, and the wish pinned by itself after a ride nobody took.
-- API: UI.HelpingTip, UI.BOUNTY_PICKS, UI.BOUNTY_NOTE, UI.BountyMine, UI.BountyPlace, UI.PinBounty, UI.CancelBounty
-- Internals: Mod.Data (what a page says and offers, by view: driver, place, where, ask, answer, raid), Mod.Acts (what its buttons do), Mod.askedFor, Mod.Listening (4.2.1),
--   Mod.Forget, Mod.Typed (Cards' and the chat command's), againLine, aboutLines, minutesLeft, buildConfirm, Mod.side with foldBuild, foldLayout and sideUpdate (the wide window's map,
--   the Finding page has it too), pickWhereTiles, buildWhere, updateWhere, leaveGroup (UI.Rider.Booking's, for the Done page)
-- Uses: UI.Kit, UI.Secure, UI.Rider.HomeMap, UI.Rider.Cards, UI.Rider.Home, UI.Rider.Booking
-- Sets: ui.confirmKey, ui.placeName, ui.manual, ui.bountyRequested; the block "ask" on Home (UI.Block)
-- Later: UI.Rider.Ride (buildPage, buildDriver, paintDriver: the page both screens are made of), UI.Rider.Pay (wordsOf), UI.Fold (Register: the wide
--   "confirm" page), UI.Rider.WorldMap (Build, Show, Wanted), UI.Rider.ListBar
-- Events: listens DRIVE_RAID, BOUNTY; fires (none)
-- Standalone: no
-- Test: tests/ui/rider/confirm_test.lua
--   and tests/v3_slots_request/: whom, where to and at what price each button asks, read off the button the player sees
--
-- What a click on Request agrees to is what the page says: Data gives the driver, the place and the price once, for the words and for UI.Slot alike.
-- The invisible button that sends the request is UI.Secure's; it stays in the page on the left when the window is wide.
--
local _, W = ...
local Mod = W.Module("UI.Rider.Confirm", { "UI.Kit", "UI.Secure", "UI.Rider.HomeMap", "UI.Rider.Cards", "UI.Rider.Home", "UI.Rider.Booking" })
local KitMod = W.Mod("UI.Kit")
local SecureMod = W.Mod("UI.Secure")
local HomeMapMod = W.Mod("UI.Rider.HomeMap")
local CardsMod = W.Mod("UI.Rider.Cards")
local HomeMod = W.Mod("UI.Rider.Home")
local Booking = W.Mod("UI.Rider.Booking")
local INNER = KitMod.INNER
local N = KitMod.N
local PAD = KitMod.PAD
local S = KitMod.S
local call = KitMod.call
local duration = KitMod.duration
local inCombat = KitMod.inCombat
local money = KitMod.money
local ordinal = KitMod.ordinal
local now = KitMod.now
local rideView = KitMod.rideView
local safeScript = KitMod.safeScript
local ui = KitMod.ui
local BLOCK_TEXT = SecureMod.BLOCK_TEXT
local placeBlock = SecureMod.placeBlock
local placeMaxCopper, landsAt = SecureMod.placeMaxCopper, SecureMod.landsAt -- (4.2.1, landsAt: where the rider really lands)
local requestBlock = SecureMod.requestBlock
local needWords, needTip = SecureMod.needWords, SecureMod.needTip
local requestMacro = SecureMod.requestMacro
local HORDE_CAPITALS, ALLIANCE_CAPITALS = HomeMod.HORDE_CAPITALS, HomeMod.ALLIANCE_CAPITALS
local usualPlace = HomeMod.usualPlace
local leaveGroup = Booking.leaveGroup
local T = W.Theme
local Try = T.Try
local UI = W.UI

local function samePlace(a, b)
	return a ~= nil and b ~= nil and (call(W.SamePlace, a, b) == true or a:lower() == b:lower())
end
-- whether a driver with this destination takes riders who ask for `place` (2.9.8: one at a new entrance in a city takes the city's too)
local function goesTo(dest, place)
	return dest ~= nil and place ~= nil and (call(W.GoesTo, dest, place) == true or dest:lower() == place:lower())
end

UI.BOUNTY_PICKS = { 10000, 15000, 20000 } -- (3.0.0) from W.MIN_PRICE, the least a rider can offer
W.LWords(function() UI.BOUNTY_NOTE = W.L["Nothing is paid now. You pay when you land."] end)
-- what the data half asks of other files' word functions
local function noteOf(d)
	local LB = W.Mod("UI.Rider.ListBar") -- (loaded after this file)
	return LB and LB.NoteOf and LB.NoteOf(d) or nil
end

-- [data]
-- A sum beside a time is drawn in gold, so that "23s" is never read as seconds: \1 and \2 stand round it, the drawing puts the colour in.
local function sum(copper) return "\1" .. money(copper) .. "\2" end

-- a flat copy of what the engine answered: numbers, words, yes and no
local function plain(t)
	if type(t) ~= "table" then return nil end
	local out = {}
	for k, v in pairs(t) do
		local kind = type(v)
		if kind == "number" or kind == "string" or kind == "boolean" then out[k] = v end
	end
	return out
end

-- (2.7.0) In a driver's group without having ridden with them: most likely there to click. The Request button's
-- tooltip says so before asking (the request still goes: a driver serves anyone in the group who is not clicking).
function UI.HelpingTip(key)
	if not key or not W.InGroupWith(key) then return nil end
	local r = W.ride
	if r and r.driverKey == key and (r.state == "arrived" or r.state == "paid" or r.state == "done") then return nil end
	local d = UI.Driver(key)
	return W.Lf("You're helping %s right now", d and d.short or W.ShowName(key, "driver")) .. "\n"
		.. W.L["Leave their group first, then ask for a ride."]
end

-- the rides with this driver in the trips kept
local function ridesWith(d)
	local n = 0
	local trips = (W.db and type(W.db.rides) == "table") and W.db.rides or {}
	for _, t in ipairs(trips) do
		if type(t) == "table" and (S(t.driverKey) == d.key or (S(t.driver) and W.Key(S(t.driver)) == d.key)) then n = n + 1 end
	end
	return n
end
-- (I29) "10th ride with Mia" for a returning rider, else nil
function Mod.againLine(d)
	if type(d) ~= "table" or not d.key then return nil end
	local n = ridesWith(d)
	if n < 1 then return nil end
	return W.Lf("%s ride with %s", ordinal(n + 1), tostring(d.short or d.who or ""))
end

-- "About this driver": rides with you (the trips kept), the fare against the usual one to that
-- place (3 or more drivers go there; those heard first-hand, while there is one: W.OwnWordRows), who clicks the portal. Unknown
-- lines are left out.
function Mod.aboutLines(d)
	local lines = {}
	local n = ridesWith(d)
	lines[1] = n == 0 and W.Lf("Your first ride with %s", d.short) or W.Lf("%s ride with %s", ordinal(n + 1), d.short)
	local prices, there = {}, {}
	for _, o in ipairs(UI.Drivers()) do
		if N(o.price) and samePlace(o.dest, d.dest) then there[#there + 1] = o end
	end
	for _, o in ipairs(W.OwnWordRows(there)) do prices[#prices + 1] = N(o.price) end
	local price = N(d.price)
	if price and #prices >= 3 then
		table.sort(prices)
		local usual = prices[math.floor((#prices + 1) / 2)]
		local diff = price - usual
		if math.abs(diff) < 100 then
			lines[#lines + 1] = W.Lf("The usual fare to %s (%s)", W.PlaceLabel(d.dest), money(usual))
		elseif diff < 0 then
			lines[#lines + 1] = W.Lf("%s under the usual %s to %s", money(-diff), money(usual), W.PlaceLabel(d.dest))
		else
			lines[#lines + 1] = W.Lf("%s over the usual %s to %s", money(diff), money(usual), W.PlaceLabel(d.dest))
		end
	end
	local team = N(d.team) -- (nil: crew unknown, a told row: no line)
	if team then lines[#lines + 1] = (team >= 3 or d.onCall) and W.L["No clickers needed"] or W.L["Bring clickers"] end
	return lines
end

-- "Summon is 5 min faster · Net 27s vs flying", the line under the dial; nil: nothing known
local function savingsLine(info, total)
	-- (2.7.0) no flight path there: the dial and the card below say it, never a flight price or "faster"
	if not info or info.own and info.own.state == "walk" then return nil end
	-- (round 9, S1) the same time as the dial's verdict: the flying saved less the wait for the summon
	local sec = N(info.flySecs) and N(info.timeSaved) or nil
	-- (round 12, item 5) under "Flying wins" / "About the same" a bare "3 min faster" read as if flying were the faster one: the line
	-- names the summon then; when the summon wins, the verdict already states the time
	local _, benefit = Booking.Score(info)
	local parts = {}
	if sec and sec > 0 and (N(benefit) or 0) < 1000 then
		parts[1] = info.flyAbout and W.Lf("Summon is about %s faster", duration(sec)) or W.Lf("Summon is %s faster", duration(sec))
	end
	-- (round 13, I14) by boat or zeppelin from here: no flight price to set against the fare
	local cost = N(info.flightCost)
	if info.crossing and (cost or 0) <= 0 then cost = nil end
	if cost and total > 0 then
		parts[#parts + 1] = total > cost and W.Lf("Net %s vs flying", sum(total - cost)) or W.Lf("Saves %s vs flying", sum(cost - total))
	end
	return parts[1] and table.concat(parts, " · ") or nil
end

-- the way there by yourself against the summon, for the dial and the time-is-gold card (Booking); nil: nothing known
local function against(d, total, wait)
	local info = Booking.DialInfo(d, total, wait and { wait = wait } or nil)
	if info then info.own = plain(info.own) end
	return info
end

-- The button that asks. It has no act: a click on it is the slot's (UI.Slot), which is told the same key, place and price as these words
-- say. off: why it asks nobody now.
-- (a tooltip's words: they wrap there and need no room on the page. Their own line each: tests/locale/fit_slots_test.lua reads it so)
local function asTip(words) return words end
local function askButton(label, off, tip) return { label = label, off = off, tipTitle = W.L["Summon me"], tip = tip } end
-- (3.0.0: with them in a group the page's big button is the one that helps, Leave group: Mod.Data)
local GROUPED = W.LWords(function() return { text = W.L["You're in a group. Leave it so the driver can invite you."] } end)
local function grouped()
	return { text = GROUPED.text, offer = { label = W.L["Leave group"], act = "leaveGroup",
		tipTitle = W.L["Leave group"], tip = W.L["Leave your group so the driver can invite you to theirs."] } }
end
local function backOffer() return { label = W.L["Back"], act = "back", tipTitle = W.L["Back"], tip = W.L["Back to the list of drivers."] } end

local function allOffer() return { label = W.L["See all drivers"], act = "drivers", tipTitle = W.L["See all drivers"], tip = asTip(W.L["Back to the list of drivers."]) } end

local Views = {}

-- the last driver a page was asked for: when they go, the page still says whose it was
local seen = {}
function Mod.Forget() seen.key, seen.driver = nil, nil end

-- { view = "driver", key = }: one driver, at their price.
--   title, line       "Summon to Ratchet", who comes along and how long it usually takes
--   to                the place, for the route in the header; nil: the player is there, or the driver has left
--   driver            { name, service, key, crown, price, note, tone, tip }, as Riding's row (UI.Rider.Ride)
--   fav, rank, glow, again, note, hour, danger, dial, about: what else there is to say, each nil without it
--   block             "Block driver", or the way back once that is done (UI.Rider.Cards ToBlock); nil during a ride
--   pay               how it is paid; stop: what is in the way instead, and the button that helps ({ text, offer })
--   goes              "To Ratchet", on the button (or right over it) while a click on it asks for that ride (4.2.1: a wrong place is seen before the click)
--   ask, slot, why    the button; what the slot is told, nil when it asks nobody; the reason's code (BLOCK_TEXT)
function Views.driver(arg, out)
	local key = S(arg.key)
	local d = UI.Driver(key)
	local blocked = W.HiddenByMe(key) -- (3.0.0: by the button on this page; it stays, with the way back on that same button)
	local gone = d == nil and not blocked
	if d then seen.key, seen.driver = key, d elseif seen.key == key then d = seen.driver end
	out.back = backOffer()
	if not d then
		out.title, out.why = W.L["This driver went offline"], "gone"
		if blocked then
			local h = W.hiddenDrivers[key]
			local who = h and S(h.name) and W.ShowName(h.name, "driver") or W.L["That driver"]
			out.title, out.why, out.block = W.Lf("%s is blocked", who), "blocked", CardsMod.ToBlock(key)
		end
		out.ask = allOffer()
		out.portal = { open = 0, power = 0.35, rune = 0.3 }
		return
	end
	local adv, price = W.Advanced() == true, N(d.price) or 0
	local why = blocked and "blocked" or gone and "gone" or requestBlock(d.key)
	out.why = why
	out.title = W.Lf("Summon to %s", W.PlaceLabel(d.dest))
	out.to = why ~= "here" and not gone and d.dest or nil

	-- who comes along, what they are doing
	local line = {}
	local chip, tone = CardsMod.chipFor(d)
	if d.team and d.team >= 3 then chip = tone == "glow" and W.L["Ready to summon"] or chip -- (open, with nobody in line)
	elseif d.team and not d.onCall then line[1] = W.Plural(3 - d.team, "Bring %d clicker", "Bring %d clickers") end
	if gone then line = {} else line[#line + 1] = chip end -- (the button says that they left)
	out.line = blocked and W.Lf("%s is blocked", d.short or d.who or d.name) or table.concat(line, " · ")

	-- (2.8.2) a driver whose guild rides are on the house, and we are in that guild: no fare shown, none to tip on
	local house = call(W.GuildRideWith, d) == true
	local crown = d.creator and "creator" or nil
	local name = d.who or d.name
	local under = d.service ~= name and d.service or nil
	local title = d.summoner and W.Format(W.LC("driver name", "%s summons"), d.summoner) or d.creator and W.L["Founder"] or nil
	if title then under = under and under .. " · " .. title or title end
	local tip = W.Lf("%s summons you to %s.", name, W.PlaceLabel(d.dest))
	if d.team and d.team >= 3 then tip = tip .. " " .. W.L["You need no clickers."]
	elseif d.team and not d.onCall then
		tip = tip .. " " .. W.Plural(3 - d.team, "Bring %d friend to click the portal.", "Bring %d friends to click the portal.")
	end
	out.driver = { name = name, service = under, key = d.key, crown = crown, tone = house and "good" or "fare", tip = tip,
		price = house and W.L["On the house"] or money(price) }
	out.portal = { open = why and 0 or 0.12, power = why and 0.45 or 0.9, rune = why and 0.4 or 0.85, colour = crown and "founder" or false }
	out.fav = { key = d.key, name = d.name, on = CardsMod.isFav(d.key) == true }
	local rank = N(d.rank)
	rank = rank and rank >= 1 and math.floor(rank) or nil
	if rank and type(W.RankOf) == "function" then
		local rung, words = call(W.RankOf, rank)
		if words then
			local top = rung ~= nil and rung >= (W.TOP_RANK_RUNG or 9)
			out.rank = { number = rank, rung = rung, title = W.L[words], founder = d.creator == true, top = top,
				text = W.L[words] .. " · " .. rank,
				tip = asTip(W.Plural(rank, "%d verified summon. A summon is verified when a rider who asked through Wuber arrives by it.", "%d verified summons. A summon is verified when a rider who asked through Wuber arrives by it.")) }
		end
	end
	out.glow = type(UI.GlowBadgeTier) == "function" and UI.GlowBadgeTier(d.key) or nil
	out.block = CardsMod.ToBlock(d.key)
	out.again = adv and not out.rank and Mod.againLine(d) or nil -- (beside the driver's rank it would take a second line: "About this driver" says it then)
	out.note = noteOf(d)
	if d.wuberHour == true and (N(d.price) or 0) <= (W.WUBER_HOUR_PRICE or 6700) then -- (above the hour's price its mark counts for nothing)
		out.hour = { kind = "gold", title = W.L["WUBER HOUR"],
			tip = asTip(W.L["67s cap and half-price BALLER MODE (2g 50s) locked in when your ride is accepted."]) }
	end
	local level, secs = UI.DangerOf(d)
	local head, body = UI.DangerLine(level, secs, d.short)
	if head then
		out.danger = { head = head, body = body, level = level, tipTitle = W.L["Danger at the landing spot"],
			tip = asTip(W.L["Wuber saw a fight or enemy players near where you'll land. You can still book; be ready."]) }
	end
	if adv then
		local total = house and 0 or price + UI.TipFor(price, UI.TipPct())
		local info = against(d, total)
		if info then
			out.dial = info
			info.line = savingsLine(info, total)
		end
		local lines = Mod.aboutLines(d)
		if out.again then table.remove(lines, 1) end
		if lines[1] then
			out.about = { title = W.L["About this driver"], sub = table.concat(lines, "\n"),
				tip = asTip(W.L["Your rides with this driver (the trips Wuber keeps) and their fare against other drivers to the same place."]) }
		end
	end

	-- how it is paid
	local pay
	if house then
		pay = W.L["On the house (guild): nothing to pay, no trade."]
	else
		pay = price > 0 and W.Lf("Pay %s when you land", money(price)) or nil
	end
	if d.seats == 0 and pay then pay = pay .. W.L[" · group full"] end
	out.pay = not gone and not blocked and pay and { text = pay, tipTitle = asTip(W.L["How you pay"]),
		tip = asTip(W.L["Nothing now. After the summon your driver opens a trade: you type the gold yourself and click Trade."]) } or nil

	-- the button, and what is in its way
	local fare = house and W.L["On the house"] or money(price)
	local label = W.Lf("Summon me · %s", fare)
	if why == "here" then
		local place = tostring(call(W.AlreadyAt, d.dest) or d.dest)
		label = W.Lf("You're already in %s.", place)
		out.stop = { text = W.Lf("This driver summons to %s, where you are now. Go back and pick a driver going somewhere else.", place) }
	elseif why then
		label = why == "purse" and needWords(W.DriverList.Lacks(d) or price) or BLOCK_TEXT[why] or W.L["Can't request"]
		if why == "group" then out.stop = grouped() end
	elseif inCombat() then
		label = W.Lf("Summon me · %s (in combat: no whisper)", fare)
	elseif d.state == "busy" then
		label = W.Lf("Summon me · %s (busy)", fare)
	end
	local ask = why == "purse" and needTip() or UI.HelpingTip(key)
	if not ask and inCombat() then
		ask = W.L["Sends your request now. The chat whisper can't be sent in combat; the driver still gets it."]
	elseif not ask then
		local _, whisper = requestMacro(d.key, d)
		ask = W.L["Whispers the driver and sends your request. You pay after you arrive."]
			.. (whisper and "\n\n" .. W.Lf("Whispers: \"%s\"", whisper) or "")
	end
	out.ask = askButton(label, why and label, ask)
	if blocked then out.ask = allOffer() end
	-- (4.2.1, goes: the place, in words on the button)
	if not why then out.slot, out.goes = { key = d.key, price = d.price, place = d.dest, house = house }, W.Lf("To %s", W.PlaceLabel(d.dest)) end
end

-- how many drivers are open there, whether they can be asked now or not; and how many go there but are busy
local function openAt(place)
	local n, busy = 0, 0
	for _, d in ipairs(UI.Drivers()) do
		if d.key ~= W.myKey and call(W.IsHidden, d.key) ~= true and goesTo(d.dest, place) then
			if d.state == "busy" then busy = busy + 1
			elseif d.state == "open" then n = n + 1 end
		end
	end
	return n, busy
end

-- How long after the login drivers are still answering for the first time (the first round goes out within ten seconds, one name a
-- second, Net.Discovery). Until then, and while Wuber is off its channel, "nobody" is more than it knows.
local LISTEN = 30
local loginAt = nil
W.OnLogin(function() loginAt = now() end)
local function listening()
	local note = W.ChannelNote and W.ChannelNote() or nil
	local left, yet = loginAt and LISTEN - (now() - loginAt) or 0, W.NotListenedYet()
	return note ~= nil or left > 0 or yet or not KitMod.onNetwork() or W.AskingDrivers ~= nil and W.AskingDrivers(), note, left > 0 and left or yet and 2 or nil -- (AskingDrivers: 2.9.15)
end

-- "Tell me when a driver opens", or that it is on already (a tick on violet, as on Ride home): the alert there is (W.ToggleWatch), by the
-- player's own click. place: a place, or W.WATCH_ANY
local function watchOffer(place)
	local on, title, tip = UI.IsWatching(place) == true, asTip(W.L["Tell me when a driver comes online"]), Booking.bellTip({ place = place })
	return { label = on and W.L["We'll tell you when one's online"] or W.L["Tell me when a driver opens"], act = "watch", arg = place, on = on,
		icon = on and "check" or "bell", style = on and "violet" or "primary",
		tipTitle = tip and title or nil, tip = tip or title }
end

-- (3.0.0) The driver whom a place's button asks first when every driver it could ask gives this rider a guild ride on the house: by
-- name, and after a no or no answer only others who do the same (W.Booking.Start), for the words promise it and the next driver to come
-- there need not. nil: a ride there may cost something.
local function houseAt(plan)
	local first = plan and plan.drivers and plan.drivers[1]
	if not first then return nil end
	for _, e in ipairs(plan.drivers) do if not W.GuildRideWith(W.drivers[e.key]) then return nil end end
	return UI.Driver(first.key)
end
-- (3.0.0) The driver a place's button asks first gives this rider the ride on the house, others there charge: the button says both, "Free,
-- or up to 4g": the highest fare of the others. It is a booking up to that price, as any other of a place: they are asked when the first one can't.
local function houseFirst(plan)
	local first = plan and plan.drivers and plan.drivers[1]
	return first ~= nil and W.GuildRideWith(first.driver) == true
end
-- (4.2.1) What the drivers of a plan ask: the lowest and the highest fare, and the lowest one a headline may say (never a very low one beside others:
-- W.DriverList.Quiet). One rule for every page that names a price. free: the whole ride there is on the house (houseAt). Else the fare of a guild ride
-- is left out: this rider would not pay it, and "up to 9g" must not come from a ride that is free for them.
local function fares(plan, free)
	local lo, hi, lead
	for _, e in ipairs(plan and plan.drivers or {}) do
		if free or not W.GuildRideWith(e.driver) then
			local p = N(e.price) or 0
			lo, hi = math.min(lo or p, p), math.max(hi or p, p)
			if not e.quiet then lead = math.min(lead or p, p) end
		end
	end
	return lo, hi, lead or lo
end
local function houseTo(hi) return W.Lf("Free, or up to %s", money(hi)) end
local function houseSlot(d, place) return { key = d.key, price = d.price, place = d.dest, house = true, others = place } end

-- { view = "place", place = }: any open driver at or under the price on the button. The fields are the driver's page's.
function Views.place(arg, out)
	local place = S(arg.place)
	local why, plan = placeBlock(place)
	local count = plan and plan.count or 0
	local free = not why and houseAt(plan) or nil
	local lo, hi, lead = fares(plan, free) -- (4.2.1: the prices this rider may really pay)
	if not why and not hi then why = "nobody" end
	local both = not why and not free and houseFirst(plan)
	local lands = landsAt(plan, place) -- (4.2.1: the page names the place where the rider lands: an entrance nearby, when the first driver stands there)
	local label = W.PlaceLabel(lands)
	out.back, out.why = backOffer(), why
	out.title = W.Lf("Summon to %s", label)
	local open, busy = 0, 0
	if count == 0 and why and why ~= "here" then open, busy = openAt(place) end
	if why ~= "nobody" then count = math.max(count, open) end -- (in a group: they are there, only not for the player yet)
	out.to = why ~= "here" and lands or nil
	out.line = not why and W.L["Wuber picks the best open driver."] or nil
	local none = why == "nobody" -- (or they may not have answered yet)
	local wait, note, left
	if none then wait, note, left = listening() end
	out.look = left -- (the page looks again when this has run out)
	local who = W.L["Nobody summons there right now"]
	if count > 0 then who = W.Plural(count, "%d open driver", "%d open drivers")
	elseif none then who = busy > 0 and W.Lf("No driver is open to %s right now.", label) or wait and W.L["Searching..."] or who end
	-- (nobody: a sentence under the big words, no driver's row with nobody in it. There already: no driver is looked for)
	if count == 0 and why ~= "here" then out.line = who end
	out.driver = count > 0 and why ~= "here" and { name = who,
		tone = free and "good" or "fare", price = free and W.L["On the house"] or both and houseTo(hi) or hi and (lead == hi and money(hi) or money(lead) .. " - " .. money(hi)) or nil } or nil
	out.portal = { open = why and 0 or 0.12, power = why and 0.45 or 0.9, rune = why and 0.4 or 0.85, colour = false }
	-- (2.7.0 time is gold) the trip against this character's own way there, at the highest price of the drivers listed
	if why ~= "here" and W.TIMEGOLD_ON then
		local info = hi and against({ dest = lands, price = hi }, free and 0 or hi, W.SUMMON_SECS) or nil -- (4.2.1, lands: the way to where they really land)
		if not info then
			local own = plain(call(W.OwnWay, lands)) -- (4.2.1, lands: as above)
			if own and own.state == "unchecked" then info = { own = own } end
		end
		out.gold = Booking.Gold(info, { place = true })
	end
	local words
	if why == "here" then
		words = W.Lf("You're already in %s.", tostring(call(W.AlreadyAt, place) or place))
	elseif why then
		words = why == "purse" and needWords(plan.need) or BLOCK_TEXT[why] or W.L["Can't request"]
		if why == "group" then
			out.stop = grouped()
		elseif none then
			out.stop = { text = note or W.L["Drivers show up here the moment they go online."] }
		end
	else
		words = free and W.Lf("Summon me · %s", W.L["On the house"]) or both and W.Lf("Summon me · %s", houseTo(hi))
			or lo == hi and W.Lf("Summon me · %s", money(hi)) or W.Lf("Summon me · up to %s", money(hi))
		out.slot = free and houseSlot(free, place) or { place = place, max = hi, lands = lands } -- (4.2.1, lands: the click is for that landing place only)
		out.goes = W.Lf("To %s", label)
	end
	if why ~= "nobody" and why ~= "here" then
		out.pay = { text = free and W.L["On the house (guild): nothing to pay, no trade."] or W.L["Pay by trade after you arrive"],
			tipTitle = asTip(W.L["How you pay"]),
			tip = asTip(W.L["Nothing now. After the summon your driver opens a trade: you type the gold yourself and click Trade."]) }
	end
	out.ask = none and watchOffer(place) or askButton(words, why and words, why == "purse" and needTip() or inCombat() and W.L["Sends your request now. The chat whisper can't be sent in combat; the driver still gets it."]
		or W.L["Whispers the driver and sends your request. You pay after you arrive."])
end

-- where the ride goes that is being asked for (the side pane beside Finding); nil: the player is there
function Mod.askedFor()
	local rv = rideView()
	local d = rv and UI.Driver(rv.driverKey) or nil
	return rv and not (d and requestBlock(d.key) == "here") and rv.dest or nil
end

---------------------------------------------------------------------------
-- "Where to?" (Ride home's first view): four places, Summon me and the way to the whole list
---------------------------------------------------------------------------
-- (3.0.2) One tile is marked when the page opens (unasked): where the player usually goes, else the first with a driver.
-- kept = { place, slot, opens, here }: the place that stays on the button, with its tile: the one the player tapped, until another is tapped; or
-- the one the button has named without a tap, until the window is opened anew (opens); here: tapped by a player who stood there. only = {
-- place, slot, opens, at }: the one the button names though it is not the player's usual one, before it is kept (updateWhere). slot[place]: where its tile stood when
-- the page was last drawn (opens: in which opening of the window). (2.9.9) said[place] = KitMod.ReadPrice: the price there while its tile
-- shows; high[place]: what its button would say, nil while the tile is grey
local where = { kept = nil, slot = {}, said = {}, high = {} }
local function keptPlace()
	local k = where.kept
	return k and samePlace(k.place, ui.wherePlace) and (not k.opens or k.opens == (ui.opens or 0)) and k or nil
end
-- (3.0.0) What the player typed, when "Where to?" comes after it: that place keeps a tile as if it had been tapped, without a driver too.
-- After words that are no one place ("dm", a zone, a name) nothing is marked until a tile is tapped or the window is opened anew. (Somebody
-- typed "everlook", went back, and the button named the town of their last rides.)
function Mod.Typed(name)
	local p = S(name) and call(W.FindPlace, name) or nil
	if type(p) == "table" and p.kind ~= "zone" and call(W.PlaceUsable, name) ~= false then
		ui.wherePlace, where.kept, where.words = name, { place = name, slot = where.slot[name] or 3, here = call(W.AlreadyAt, name, true) ~= nil }, nil
	else
		ui.wherePlace, where.kept, where.words = nil, nil, ui.opens or 0
	end
end
-- { [slot] = place }: the tiles that had a driver when the page was last drawn. They stand still until the window is opened anew.
local function standing()
	local at = {}
	if where.opens == (ui.opens or 0) then
		for place, i in pairs(where.slot) do if where.high[place] then at[i] = place end end
	end
	return at
end

local function bookable(d)
	return type(d) == "table" and d.state == "open" and (not W.myKey or d.key ~= W.myKey) and call(W.IsHidden, d.key) ~= true
end
-- (2.9.6, 2.9.8) What a tile says after "from": the fare of the driver the button would ask first there (W.Booking.Plan), so the
-- words and the click agree; without a plan the fare to name among the open ones (W.LowerFare). And the highest of the drivers it
-- would ask: the price the button would say there. Third (3.0.0): the one asked first gives the ride on the house (houseFirst): its tile
-- says no gold, so none has been read there.
local function fromPrice(place, open)
	local plan = type(W.Booking) == "table" and type(W.Booking.Plan) == "function" and call(W.Booking.Plan, place, placeMaxCopper(place)) or nil
	local _, high = fares(plan) -- (4.2.1: without the fare of a guild ride that costs this rider nothing)
	local first, house = N((plan and plan.drivers and plan.drivers[1] or open).price) or 0, houseFirst(plan)
	return first, house and 0 or high or first, house
end
-- -> the tiles, how many drivers are open, and the places they can be summoned to now (reach)
-- (3.0.0) A driver to the town the player stands in is none for them: not counted, and no fare on its tile.
local function pickWhereTiles(all, kept)
	local counts, lowest, order, openTotal, here = {}, {}, {}, 0, {}
	for _, d in ipairs(all or {}) do
		local dest = bookable(d) and (S(d.dest) or "") or nil
		if dest and here[dest] == nil then here[dest] = call(W.AlreadyAt, dest) ~= nil end
		if dest and (not here[dest] or call(W.AlreadyAt, dest, d) == nil) then -- (in that zone, but far from this driver)
			openTotal = openTotal + 1
			if dest ~= "" and dest ~= "Unknown" then
				local p = type(W.FindPlace) == "function" and call(W.FindPlace, dest) or nil
				local name = type(p) == "table" and S(p.name) or dest
				if not counts[name] then counts[name], order[#order + 1] = 0, name end
				counts[name] = counts[name] + 1
				if W.LowerFare(d, lowest[name]) then lowest[name] = d end
			end
		end
	end
	table.sort(order, function(a, b)
		if counts[a] ~= counts[b] then return counts[a] > counts[b] end
		return a < b
	end)
	local reach = {}
	for _, name in ipairs(order) do
		if call(W.PlaceUsable, name) ~= false and call(W.AlreadyAt, name, true) == nil then reach[#reach + 1] = name end
	end
	local picks, taken = {}, {}
	local function addPlace(place)
		if not place or #picks >= 3 or call(W.PlaceUsable, place) == false then return end -- (2.7.0: never another faction's own town)
		for _, k in ipairs(taken) do if samePlace(k, place) then return end end
		taken[#taken + 1] = place
		local open = lowest[place]
		if not open then for name, d in pairs(lowest) do if goesTo(name, place) then open = d break end end end
		local low, high, free
		if open then low, high, free = fromPrice(place, open) end
		picks[#picks + 1] = { place = place, minPrice = low, high = high, free = free }
	end
	local at = standing()
	if kept then at[kept.slot] = kept.place end
	for i = 1, 3 do
		addPlace(at[i])
		local pk = picks[#picks]
		if pk and pk.place == at[i] and not pk.minPrice then picks[#picks], taken[#taken] = nil, nil end -- (its driver has gone)
	end
	if type(CardsMod.forYouVisible) == "function" then
		for _, it in ipairs(CardsMod.forYouVisible()) do addPlace(it.place) end
	end
	addPlace(usualPlace())
	for _, name in ipairs(order) do addPlace(name) end
	for _, cap in ipairs(call(W.Faction) == "A" and ALLIANCE_CAPITALS or HORDE_CAPITALS) do addPlace(cap) end
	-- (3.0.0) the place that stays keeps its tile where it was, without a driver too: the page never goes on to another town by itself. And
	-- the only place there is a driver to has one, whatever drives to where the player stands
	local must = kept and kept.place or #reach == 1 and reach[1] or nil
	if must then
		local has = false
		for _, pk in ipairs(picks) do if samePlace(pk.place, must) then has = true end end
		if not has then
			picks[3] = nil
			addPlace(must)
		end
	end
	-- (3.0.0) and so does a tile with a driver: only a grey one that nobody tapped gives its slot to another place
	local out, put, n = {}, {}, 1
	for i = 1, #picks do
		for _, pk in ipairs(picks) do
			if at[i] and not put[pk] and not out[i] and samePlace(pk.place, at[i]) then out[i], put[pk] = pk, true end
		end
	end
	for _, pk in ipairs(picks) do
		if not put[pk] then
			while out[n] do n = n + 1 end
			out[n] = pk
		end
	end
	return out, openTotal, reach
end
-- The tile that is marked without a tap, or nil: where the player usually goes, else (3.0.2, the maintainer: as before 3.0.0, one press on
-- "Summon me") the first one with a driver. Never the town the player stands in. The button says the town and the fare.
local function unasked(picks, reach)
	local usual, only = usualPlace(), #reach == 1 and reach[1] or nil
	for i, place in ipairs({ usual or only, only }) do
		for _, pk in ipairs(picks) do
			if pk.minPrice and samePlace(pk.place, place) and call(W.AlreadyAt, place) == nil then return pk, usual and i == 1 and "my-usual-town" or "the-only-town-with-a-driver" end
		end
	end
	for _, pk in ipairs(picks) do
		if pk.minPrice and call(W.AlreadyAt, pk.place, true) == nil then return pk, "the-first-town-with-a-driver" end
	end
	return nil
end

-- { view = "where", all = the drivers heard }: count (trouble: it says why nobody can be asked), tiles { place, title, sub, grey, on },
-- place (the one picked, nil: none yet, and then ask only asks for it), served, pay { two lines }, stop, ask, slot, why
function Views.where(arg, out)
	local all = arg.all or UI.Drivers()
	-- (a driver only told of by others is no choice here)
	if W.RINGS_ON then local kept = {} for _, d in ipairs(all) do if not W.Mod("Net.RingRider").isTold(W.drivers[d.key]) then kept[#kept + 1] = d end end all = kept end -- rings
	local picks, open, reach = pickWhereTiles(all, keptPlace())
	local note = W.ChannelNote and W.ChannelNote() or nil -- (2.8: off Wuber's own channel)
	out.open, out.trouble = open, note ~= nil
	if W.RINGS_ON then out.rings = true end -- rings
	-- (3.0.0: Wuber has not listened yet; 2.9.15: drivers another one told of are being asked)
	local asking = open == 0 and note == nil and (W.NotListenedYet() or W.AskingDrivers and W.AskingDrivers()) or false
	out.asking = asking
	out.count = note or asking and W.L["Searching..."] or open == 0 and W.L["No driver is open right now."] or W.Plural(open, "%d driver open right now", "%d drivers open right now")
	local on
	for _, pk in ipairs(picks) do if not on and samePlace(pk.place, ui.wherePlace) then on = pk end end
	if not on and where.words ~= (ui.opens or 0) then on, out.chose = unasked(picks, reach) end -- (chose: why, for the log)
	out.tiles = {}
	for i, pk in ipairs(picks) do
		out.tiles[i] = { place = pk.place, title = W.PlaceLabel(pk.place), sub = pk.free and W.L["On the house"] or pk.minPrice and W.Lf("from %s", money(pk.minPrice)) or asking and "" or W.L["no driver yet"],
			grey = pk.minPrice == nil, on = pk == on, high = pk.high }
	end
	local place = on and on.place or nil
	out.place, out.served = place, on ~= nil and on.minPrice ~= nil
	-- (3.0.0) nobody can be asked from here: the button says what it does, it opens the list
	local list = { label = W.L["See all drivers"], act = "all", tip = W.L["Show every driver online."] }
	local quiet = UI.ListenWords() -- (3.0.0: a window that only hears the others)
	if open > 0 and W.ListenOnly() then
		list.style = "dark"
		out.ask, out.why = list, "nonet"
		out.pay = quiet and { quiet, "" } or nil
		return
	elseif open > 0 and W.net and W.net.cantSend then
		list.style = "dark"
		out.ask, out.why = list, "nonet"
		out.pay = { W.L["Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show."], "" }
		return
	end
	if not place and #reach > 0 then
		out.pay = { W.L["Wuber picks the best open driver."], " \n " } -- (the room of the second line stays, so that nothing moves at the tap)
		out.ask, out.why = { label = W.L["Choose a place"], off = W.L["Choose a place"], tip = W.L["Wuber picks the best open driver."] }, "pick"
		return
	end
	if not out.served then -- (nobody is open anywhere: the first who comes, wherever they go)
		out.ask, out.why = watchOffer(open > 0 and place or W.WATCH_ANY), "watch"
		if quiet then out.pay = { quiet, "" } end
		return
	end
	local why, plan = placeBlock(place)
	local free = not why and houseAt(plan) or nil
	local both = not why and not free and houseFirst(plan)
	local lo, hi = fares(plan, free) -- (4.2.1: the prices this rider may really pay)
	if not lo then -- (nobody can be asked now: what the open drivers there cost)
		for _, d in ipairs(all) do
			local p = bookable(d) and goesTo(d.dest, place) and (N(d.price) or 0) or nil
			if p and p <= placeMaxCopper(place) then lo, hi = math.min(lo or p, p), math.max(hi or p, p) end
		end
	end
	if why == "purse" then hi = lo end -- (none of them can be paid: the lowest fare is what the rider needs)
	local lands = landsAt(plan, place) -- (4.2.1: the big button names the place where the rider lands)
	local price = free and W.L["On the house"] or hi and (lo == hi and not both and money(hi) or W.Lf("up to %s", money(hi))) or ""
	out.pay = { W.L["Wuber picks the best open driver."],
		free and W.L["On the house (guild): nothing to pay, no trade."] or W.Lf("Pay %s when you land", price) }
	out.ask = { label = W.L["Summon me"], foot = W.Lf("to %s · %s", W.PlaceLabel(lands), both and houseTo(hi) or price), tipTitle = W.L["Summon me"],
		tip = W.L["Whispers the driver and sends your request. You pay after you arrive."] }
	if why then
		out.why, out.ask.off = why, BLOCK_TEXT[why] or W.L["Can't request"]
		if why == "group" then -- (3.0.0) the big button is the one that helps
			out.stop = grouped()
			out.ask, out.stop.offer = out.stop.offer, nil
			out.ask.style = "primary"
		end
		if why == "purse" then
			local need = needWords(plan.need)
			out.ask.label, out.ask.off, out.ask.tip = need, need, needTip()
		end
	else
		out.slot = free and houseSlot(free, place) or { place = place, max = hi, lands = lands } -- (4.2.1, lands: the click is for that landing place only)
	end
end

---------------------------------------------------------------------------
-- Want-to-go bounties (SPEC7 5.3, rider side): when nobody summons to a searched place, pin a bounty (a wish, never a payment) so
-- drivers see it. The wire and the rules (one active, 30 min, ends when you book or a driver starts serving it) are W.Bounty's.
---------------------------------------------------------------------------
local BOUNTY_TTL = 30 * 60

-- the rider's active bounty: { place, copper, at, sends } or nil
function UI.BountyMine()
	local B = W.Bounty
	if type(B) ~= "table" or type(B.Mine) ~= "function" then return nil end
	local b = call(B.Mine)
	if type(b) ~= "table" or not S(b.place) then return nil end
	return b
end

-- A searched place a bounty can be pinned for: a known place (not a zone) no open driver serves.
function UI.BountyPlace(place, all)
	place = S(place)
	if not place then return nil end
	local B = W.Bounty
	if type(B) == "table" and type(B.Place) == "function" then
		place = S(call(B.Place, place))
		if not place then return nil end
	end
	local p = call(W.ExactPlace, place)
	if type(p) ~= "table" or p.kind == "zone" or not S(p.name) then return nil end
	for _, d in ipairs(all or UI.Drivers()) do
		if d.state == "open" and goesTo(d.dest, p.name) then return nil end
	end
	return p.name
end

local function minutesLeft(b)
	local t = type(time) == "function" and time() or 0
	local left = N(b.left) or ((N(b.at) or t) + BOUNTY_TTL - t)
	return math.max(1, math.ceil(left / 60))
end

-- the amount the player picked for the next one, or typed (own): it stays while they look at other places
local wish = { copper = UI.BOUNTY_PICKS[1], own = false, mine = nil, at = nil }

-- the towns of a zone somebody typed, for this side
local function townsOf(zone)
	local z = call(W.ExactPlace, zone)
	if type(z) ~= "table" or z.kind ~= "zone" then return nil end
	local out = {}
	for _, p in ipairs(W.PLACES or {}) do
		if (p.kind == "town" or p.kind == "city") and p.zone == z.name and call(W.PlaceUsable, p) ~= false then out[#out + 1] = p.name end
	end
	return out[1] and out or nil
end

-- (3.0.0) A zone with one town for this side is that town: "Winterspring" is Everlook. Anything else is what it is.
function Mod.OnlyTown(name)
	local towns = name and townsOf(name)
	return towns and #towns == 1 and towns[1] or name
end

-- { view = "ask", place = what was typed, all = the drivers heard }: a wish for a place nobody goes to.
--   place, up       the place, and whether the wish that is out is for it (nil: nothing to ask here)
--   picks, own      the amounts, and the button for an amount of the player's own; box: that is picked, with a box to type it in
--                   (type: just now, by a click)
--   towns           for a zone: its towns, each { label, act, arg }, under the question in note
--   ask             the button that sends it, with the place and the amount it says
function Views.ask(arg, out)
	local typed, all = S(arg.place), arg.all or UI.Drivers()
	local place = typed and UI.BountyPlace(typed, all)
	local towns = not place and typed and townsOf(typed) or nil
	if towns and #towns == 1 then place, towns = UI.BountyPlace(towns[1], all), nil end -- (3.0.0: nothing to choose)
	if place and call(W.AlreadyAt, place) ~= nil then place = nil end
	if not place then
		if towns then
			out.zone, out.note, out.towns = W.PlaceLabel(typed), W.L["Which town?"], {}
			for i, name in ipairs(towns) do out.towns[i] = { label = W.PlaceLabel(name), act = "town", arg = name } end
		end
		return
	end
	local mine = UI.BountyMine()
	out.place, out.label, out.note = place, W.PlaceLabel(place), UI.BOUNTY_NOTE
	out.up = mine ~= nil and samePlace(mine.place, place)
	local live = out.up and N(mine.copper) or nil
	local copper = live or wish.copper
	local picked = false
	out.picks = {}
	for i, c in ipairs(UI.BOUNTY_PICKS) do
		local on = c == copper and (live ~= nil or not wish.own)
		picked = picked or on
		out.picks[i] = { label = money(c), act = "amount", arg = c, on = on, off = live and not on and W.L["Already asked"] or nil,
			tipTitle = W.Lf("Offer %s", money(c)), tip = asTip(W.L["What you'd like to pay for a summon there. Drivers see it; nothing is paid now."]) }
	end
	out.own = { label = W.L["Custom"], act = "amount", arg = "own", on = not picked, off = live and picked and W.L["Already asked"] or nil,
		tipTitle = asTip(W.L["Your own amount"]), tip = asTip(W.L["What you'd like to pay for a summon there. Drivers see it; nothing is paid now."]) }
	out.box, out.mine = not live and wish.own, wish.mine and W.Money(wish.mine) or nil -- (the box and the button say the same amount)
	out.type = out.box and now() - (wish.at or 0) < 0.5 -- (just picked: the player may type at once. Never when the page only comes back)
	if live then return end
	out.ask = { label = W.L["Ask for a summon"] .. (copper and " \194\183 " .. money(copper) or ""), act = "pin", arg = { place = place, copper = copper },
		off = not copper and asTip(W.L["Type an amount like 1g 20s or 3g, then press Enter."]) or nil, -- (said in a toast at a click)
		tipTitle = W.L["Ask for a summon"],
		tip = W.Lf("Drivers nearby see that you want %s for about %s for 30 minutes. %s", out.label, money(copper or 0), UI.BOUNTY_NOTE) }
end

-- { view = "answer", place = what is searched }: somebody goes to the place the player asked for, since they asked.
--   item            the row that says who (T.ItemRow's fields); nil: nobody came
--   ask, slot, why  the button that asks this driver, as on their own page
local answer = { place = nil, key = nil, at = nil } -- (at: since when; it is news for as long as a wish stands)
function Views.answer(arg, out)
	local news = answer.key and now() - (answer.at or 0) < BOUNTY_TTL
	local d = news and samePlace(S(arg.place), answer.place) and UI.Driver(answer.key) or nil
	if not (d and d.state == "open" and goesTo(d.dest, answer.place)) then return end
	Views.driver({ key = d.key }, out)
	local stop = out.stop
	out.item = { kind = "gold", icon = "summon", title = W.Lf("%s goes there now.", out.driver.name),
		sub = stop and stop.text or out.pay and out.pay.text, price = out.driver.price, offer = stop and stop.offer or nil, tip = out.driver.tip }
end

-- (3.0.0) the button says where to: over it stand other drivers, who go elsewhere and want gold
function Mod.RaidLabel(info) return S(info.place) and W.Lf("Summon me to %s", info.place) or W.L["Summon me"] end
-- { view = "raid" }: the raid leader runs summons and the player is not on the list yet, or is.
--   queued, ask     the button: to ask, or to take it back
function Views.raid(_, out)
	local info = UI.RaidHere()
	if not info then return end
	out.queued = info.queued == true
	out.ask = out.queued and { label = W.L["Cancel request"], act = "raidCancel",
		tipTitle = asTip(W.L["Cancel my request"]), tip = asTip(W.L["Takes you off your raid's summon list."]) }
		or { label = Mod.RaidLabel(info), act = "raidAsk",
		tip = asTip(W.L["Your raid leader runs summons at no charge for the raid with Wuber. Ask here instead of typing in raid chat."]) }
end

-- Mod.Data({ view = "driver" | "place" | "where" | "ask" | "answer" | "raid", ... }, out) -> out: all that page says and offers, as plain data.
-- It reads and changes nothing. ask is the page's button, slot what UI.Slot("request", ...) is told with it, why the code when nil.
function Mod.Data(arg, out)
	out = out or {}
	for k in pairs(out) do out[k] = nil end
	Views[arg.view](arg, out)
	if out.why == "group" and out.stop and (arg.view == "driver" or arg.view == "place") then
		out.ask = out.stop.offer
		out.ask.style, out.stop.offer = "primary", nil
	end
	return out
end

-- [acts]
-- the wish of the page "ask": place and copper as the button said them
function UI.PinBounty(place, copper)
	local B = W.Bounty
	copper = N(copper)
	if not (place and copper and copper > 0) or type(B) ~= "table" or type(B.Pin) ~= "function" then return false, "amount" end
	-- (Net.Bounty also watches the place: the "now summons" toast tells you when someone serves it)
	local ok, why = call(B.Pin, place, copper)
	if ok then
		UI.Toast(W.Lf("Drivers see you want %s", W.PlaceLabel(place)), "watch", nil, true) -- (the answer to the click: never held back)
	else
		local WHY = { served = W.L["Someone summons there now: book them"], ride = W.L["Not during a ride"], place = W.L["Pick a town or city"] }
		UI.Toast(WHY[S(why) or ""] or W.L["Couldn't ask right now"], "warn")
	end
	UI.Refresh(true)
	if ok then return true end
	return false, S(why) or "refused"
end

function UI.CancelBounty()
	local B = W.Bounty
	local ok = type(B) == "table" and type(B.Cancel) == "function" and call(B.Cancel)
	if ok then UI.Toast(W.L["Drivers don't see it any more"], "info") end
	UI.Refresh(true)
	return ok and true or false
end

-- The wish that is pinned by itself when nobody could take the ride (UI.Rider.Done): once in 30 minutes for a place
local SELF_PIN_GAP = 30 * 60
local function selfPinStore()
	local holder = type(W.db) == "table" and W.db or ui
	if type(holder.selfPinAt) ~= "table" then holder.selfPinAt = {} end
	return holder.selfPinAt
end
local function pinFor(place)
	if not S(place) then return false, "place" end
	if inCombat() then return false, "combat" end
	if call(W.InInstance) == true then return false, "inside" end
	local k = S(call(W.PlaceKey, place)) or place:lower()
	local store, t = selfPinStore(), type(time) == "function" and time() or 0
	if store[k] and t - (N(store[k]) or 0) < SELF_PIN_GAP then return false, "again" end
	if UI.BountyMine() then return false, "pinned" end
	local B = W.Bounty
	if type(B) ~= "table" or type(B.Pin) ~= "function" then return false, "off" end
	local ok, why = call(B.Pin, place, UI.BOUNTY_PICKS[1] or W.MIN_PRICE)
	if not ok then return false, S(why) or "refused" end
	store[k] = t
	return true
end

-- The raid's own summons. The runner answers a moment after the press: until then the page still says that nobody asked, and a
-- double-click must not ask, and then take it back.
local raid = { queued = false, askedAt = nil, since = 0 }
local AGAIN = 1
local function raidQueued()
	local info = UI.RaidHere()
	local on = info ~= nil and info.queued == true
	if on ~= raid.queued then raid.queued, raid.since = on, now() end
	return info, on
end
local function raidCancel()
	local _, on = raidQueued()
	if not on then return false, "notqueued" end
	call(W.Drive.RaidCancel)
	raid.askedAt = nil
	raidQueued()
	UI.Toast(W.L["You're off the summon list"], "info")
	UI.Refresh(true)
	return true
end
local function raidAsk()
	local info, on = raidQueued()
	if on then
		-- (Home's "Cancel request" runs this act too, until it offers raidCancel. It is that button only when the page has said for a
		-- while that the player is on the list; a press sooner is the second half of the one that asked.)
		if now() - raid.since >= AGAIN then return raidCancel() end
		return false, "early"
	end
	if raid.askedAt and now() - raid.askedAt < AGAIN then return false, "early" end
	local ok, why
	if info then ok, why = call(W.Drive.RaidAsk) end
	if not ok then
		UI.Toast(S(why) or W.L["Couldn't ask right now"], "warn")
		UI.Refresh(true)
		return false, info and "refused" or "nobody"
	end
	raid.askedAt = now()
	UI.Toast(W.Lf("Asked %s's Warlocks for a summon", W.ShowName(info.runner, "driver")), "found")
	UI.Refresh(true)
	return true
end
-- the runner's answer, or a leader who starts or stops: the page says it at once
W.Listen("DRIVE_RAID", function()
	raidQueued()
	UI.Refresh()
end)

-- the wish ended because somebody goes there now: the page names them as long as that place is on it
W.Listen("BOUNTY", function(kind, mine, why, who, place)
	if kind ~= "mine" then return end
	answer.place, answer.key = nil, nil
	if not mine and why == "served" and S(who) and S(place) then answer.place, answer.key, answer.at = place, W.Key(who), now() end
end)

Mod.Acts = {
	back = function() UI.Show("home") return true end,
	-- a driver's page came up. What flying there costs, if we don't know: the driver is asked (shared flight prices, 2.2.1). (AUD-134)
	-- For a driver who has gone, nothing is kept of what the page said before.
	opened = function(key)
		UI.Picked("request") -- (every way here is a click of the player's, also when the page was up already for another driver or place)
		if key and type(W.AskFlight) == "function" then call(W.AskFlight, key) end
		if key and not UI.Driver(key) then Mod.Forget() end
		return true
	end,
	leaveGroup = Booking.Acts.leave,
	drivers = function() -- from the page of a driver who has gone: to the whole list
		UI.HomeView("list")
		UI.Show("home")
		return true
	end,
	-- Where to?
	tile = function(place)
		if not S(place) then return false, "place" end
		ui.wherePlace, where.kept = place, { place = place, slot = where.slot[place] or 3, here = call(W.AlreadyAt, place, true) ~= nil }
		UI.Picked("request", where.high[place] and where.said[place].Read(place) or nil)
		UI.Refresh(true)
		return true
	end,
	watch = Booking.Acts.watch,
	-- the whole list, ready to type a place
	list = function()
		UI.HomeView("list")
		UI.RefreshNow()
		local home = ui.screens and ui.screens.home
		local edit = home and home.search and home.search.edit
		if edit then edit.SetFocus(edit) end
		return true
	end,
	all = function()
		UI.HomeView("list")
		UI.Refresh(true)
		return true
	end,
	-- Ask for a summon
	amount = function(copper)
		wish.own = copper == "own"
		wish.at = now()
		if wish.own then wish.copper = wish.mine else wish.copper = N(copper) end
		UI.Refresh(true)
		return true
	end,
	-- (3.0.0) an amount of the player's own is never under the least that can be offered or over the most: the button says what is really pinned
	typed = function(text)
		local copper = W.ParseMoney(S(text) or "")
		wish.mine = copper and copper > 0 and math.min(W.Mod("Net.Base").NETK.MAX_PRICE, math.max(W.MIN_PRICE, copper)) or nil
		wish.own, wish.copper = true, wish.mine
		UI.Refresh(true)
		return true
	end,
	pin = function(arg) return UI.PinBounty(arg.place, arg.copper) end,
	unpin = function()
		if UI.CancelBounty() then return true end
		return false, "none"
	end,
	town = function(place)
		ui.bountyRequested = true
		UI.SetSearch(place)
		return true
	end,
	pinFor = pinFor,
	block = function(key) return CardsMod.Acts.block(key) end,
	unblock = function(key) return CardsMod.Acts.unblock(key) end,
	raidAsk = raidAsk,
	raidCancel = raidCancel,
}
-- (3.0.0) A page that says "Searching..." while nobody is listed looks again by itself: nothing is fired when Wuber has listened long enough.
local looking = false
function Mod.LookAgain()
	if looking then return end
	looking = true
	W.After(2, function()
		looking = false
		if ui.screen == "home" and UI.IsShown() then UI.Refresh(true) end
	end)
end

-- (the window is opened anew: what the page had marked by itself is no choice of the player's)
local function forget()
	local k = where.kept
	if k and k.opens and k.opens ~= (ui.opens or 0) then
		if samePlace(k.place, ui.wherePlace) then ui.wherePlace = nil end
		where.kept = nil
	end
	-- (3.0.0) the player has arrived there: the place is no choice any more, and until the next opening the page makes none by itself
	k = ui.wherePlace and keptPlace() or nil
	if ui.wherePlace and call(W.AlreadyAt, ui.wherePlace, true) == nil then
		if k then k.here = nil end
	elseif ui.wherePlace and not (k and k.here) then
		ui.wherePlace, where.kept, where.words = nil, nil, ui.opens or 0
	end
end
-- for the bug report: which place the button names, and who chose it
local function notePlace(d)
	local k = keptPlace()
	if d.place then W.LogState("where.button", k and (k.opens and "named-before" or "tapped-by-me") or d.chose or "left-over-from-the-page-before", nil, W.LogPlace(d.place)) end
end
-- [draw]
-- sign: the pictures beside the driver's words. back: where the header row's Back ends. route: its words, at most. portal: with less than this left for the portal, "About this driver" steps aside.
-- beside: what a driver's row has beside its words, the disc and two gaps.
-- ground: how far the gold under the founder's row reaches past it (UI.Rider.Ride buildDriver).
local SIZE = { sign = 18, back = 58, route = 248, portal = 100, map = 196, ground = 8, beside = 62 }

-- A button that is a slot and now and then has an act of its own ("Tell me when a driver opens") gets its click here, before UI.Slot listens
-- to it: b:Offer's first act sets the click anew, and what listened to the old one hears nothing more.
local function ownClick(b)
	b:Offer({ label = "", act = "back" }, Mod)
	b:Offer(nil)
	return b
end
-- the data's \1 and \2: a sum in the look's gold
local function gilded(words) return words and (words:gsub("\1", T.Code("gold")):gsub("\2", "|r")) or nil end

-- Words on a button that are wider than its line: the second line starts where the words have a pause, at a bracket or a dot, and not
-- with whatever had no room on the first ("19g 34s" and "56c"). Second (4.2.1): whether one line has room for them all.
local function atPause(fs, words, room)
	if T.FitWidth(fs, words) <= room then return words, true end
	local cut, n = words:gsub(" %(", "\n(", 1)
	if n == 0 then cut = words:gsub(" · ", " ·\n", 1) end
	return cut, false
end

-- a place in a row for a picture that is made the first time it is wanted
local function sign(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(SIZE.sign, SIZE.sign)
	f:Hide()
	return f
end

-- the heart and its word; a click on either is one. (The heart's own button has 4 of air round it, which stands outside this part, and the
-- word its bare width: so the gap to the next sign is the same as between any two.)
local function buildFav(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.heart = CardsMod.heartButton(f, SIZE.sign)
	f.word = T.Text(f, "sub", "quiet", "LEFT", "medium")
	f.word:SetText(W.L["Favourite"])
	local air = (f.heart:GetWidth() - SIZE.sign) / 2
	f.heart:SetPoint("LEFT", f, "LEFT", -air, 0)
	f.word:SetPoint("LEFT", f.heart, "RIGHT", 0, 0)
	function f.flowNeed() return SIZE.sign + (f.word:IsShown() and air + math.ceil(T.TextWidth(f.word)) or 0) end
	function f.Fit(self, w)
		self:SetSize(w, f.heart:GetHeight())
		f.heart:SetHitRectInsets(0, SIZE.sign + air - w, 0, 0)
		return self:GetHeight()
	end
	return f
end

local function paintRank(s, rank)
	local FX = W.FX
	local id = rank and rank.rung and FX and FX.TitleForRung and FX.TitleForRung(rank.rung, rank.founder) or nil
	if id and not s.medal.art and FX.TitleEmblem then
		s.medal.art = FX.TitleEmblem(s.medal, SIZE.sign, SIZE.sign)
		if s.medal.art then s.medal.art:SetPoint("CENTER", s.medal, "CENTER", 0, 0) end
	end
	if id and s.medal.art and s.medal.id ~= id then
		s.medal.id = id
		s.medal.art:SetTitle(id)
	end
	s.medal:SetShown(id ~= nil and s.medal.art ~= nil)
	if rank then s.rank:SetBadge(rank.text, rank.top and "fare" or "muted") end
	s.rank:SetShown(rank ~= nil)
end

-- The page of one driver, or of a place any open driver may take the player to: Riding's page (UI.Rider.Ride) before the ride. The
-- portal, the big words, the driver and the fare; then what else there is to say, each a part that takes no room without words; and
-- under it, always in the same place, how you pay and the one button. What is too tall the portal gives, then the page scrolls.
-- s.map is in the wide window's side pane (Mod.foldBuild); the narrow page has none.
local function buildConfirm(body)
	local Ride = W.Mod("UI.Rider.Ride")
	local still = UI.Still(Mod) -- (3.0.0: the second half of a double-click, on the driver's row or on Block driver itself, presses nothing here)
	local s = Ride.buildPage(body, true)
	local f, c, d = s.frame, s.column, s.data
	-- (design 2) a pushed page: the back chevron, its own top row and the window's x; the cog steps aside while it shows
	UI.HeadPush(f)
	f:HookScript("OnShow", function() pcall(UI.HeadPush) end)
	f:HookScript("OnHide", function() pcall(UI.HeadPush) end)

	s.hour = c:Add(T.ItemRow(c.body, { mod = Mod }), { gap = "gap.big" })
	s.card = c:Add(Ride.buildDriver(c.body), { gap = 20 })
	s.card:EnableMouse(true)
	T.Tip(s.card, function() return d.driver and d.driver.tip and d.driver.name end, function()
		local tip = d.driver and d.driver.tip
		if tip and s.about.aside and d.about then tip = tip .. "\n\n" .. d.about.sub end -- (what the page had no room for)
		if tip and s.aside then
			local lines = { s.dial.data and s.dial.data.verdict, s.dial.data and s.dial.data.line }
			for _, row in ipairs(d.gold and d.gold.rows or {}) do lines[#lines + 1] = row.text end
			tip = tip .. "\n\n" .. table.concat(lines, "\n")
		end
		return tip
	end)
	local under = { gap = 0 }
	under.h = SIZE.ground
	s.air = c:Add(CreateFrame("Frame", nil, c.body), under) -- (under a row on gold, so that nothing touches the gold)
	-- (right under the driver: on the fullest page it is the last that may be out of sight)
	s.danger = c:Add(T.AlertCard(c.body, INNER, 62), { gap = "gap.big" })
	s.danger:EnableMouse(true)
	T.Tip(s.danger, function() return d.danger and d.danger.tipTitle end, function() return d.danger and d.danger.tip end)
	s.danger:Hide()
	s.fav, s.medal, s.rank, s.glow, s.again = buildFav(c.body), sign(c.body), T.Badge(c.body, "", "muted"), sign(c.body), T.Chip(c.body, "", "muted")
	s.rank:EnableMouse(true)
	T.Tip(s.rank, function() return d.rank and d.rank.title end, function() return d.rank and d.rank.tip end)
	s.again:EnableMouse(true)
	T.Tip(s.again, W.L["Rides with this driver"], W.L["Counted from the trips Wuber keeps on this account."])
	s.block = T.Pill(c.body, "", "ghost", 100, 28) -- (as bare as Favourite beside it, away from the big button; the same button takes it back)
	T.Reserve(s.block, { W.L["Block driver"], W.L["Undo"] })
	s.signs = c:Row({ s.fav, s.medal, s.rank, s.glow, s.again, s.block }, { align = "CENTER", breaks = true, gap = "gap.usual" })
	local wordsOf = W.Mod("UI.Rider.Pay").wordsOf -- (lines about as long as each other: no word alone on the last)
	s.note = wordsOf(c.body, "sub", "quiet", "CENTER", "regular")
	local noteFit = s.note.Fit
	function s.note.Fit(self, w) -- (it may be the last on the page, whose edge would cut the tails of its letters)
		local tall = noteFit(self, w) + 3
		self:SetHeight(tall)
		return tall
	end
	c:Add(s.note, { gap = "gap.usual" })
	s.dial = c:Add(Booking.Dial(c.body, INNER, 88), { gap = "gap.big" })
	s.gold = c:Add(Booking.GoldCard(c.body, INNER), { gap = "gap.usual" })
	s.about = c:Add(T.ItemRow(c.body, { mod = Mod }), { gap = "gap.usual" })
	for _, part in ipairs({ s.hour, s.card, s.signs, s.note, s.danger, s.dial, s.gold, s.about }) do c.soft[#c.soft + 1] = part end

	-- The foot: what is in the way and the button that helps, or how you pay; and Request, the lowest part, whose place never moves
	s.stop = c:Foot(wordsOf(c.foot, "sub", "waiting", "CENTER", "medium"))
	s.help = c:Foot(T.Pill(c.foot, "", "dark", nil, 34), { gap = "gap.usual" })
	s.pay = c:Foot(wordsOf(c.foot, "sub", "quiet", "CENTER", "medium", function() return d.pay and d.pay.tipTitle end, function() return d.pay and d.pay.tip end))
	s.goes = c:Foot(wordsOf(c.foot, "heading", "white", "CENTER", "bold"), { gap = "gap.small" }) -- (4.2.1: the place, where the button has no line for it)
	s.request = c:Foot(ownClick(T.MainButton(c.foot, W.L["Summon me"])), { gap = "gap.usual" })
	-- (room for two lines from the start: in a fight it says more, and the invisible button over it can't follow a taller one)
	s.request:SetHeight(math.max(T.MAIN.h, math.ceil(T.TextHeight(s.request.label, 2)) + 16))
	-- (4.2.1) the place is the button's second line, and the larger one: where to is read before the click, so that nobody asks for a ride to the wrong
	-- place. Its words "Summon me" and the fare move up for it. When they need both lines, or the place is too long for one, it stands right over the
	-- button instead.
	-- (most redraws change nothing here: as long as the words and their heights are the same, nothing is measured or placed again)
	local go, lift, said, over, laid = s.request, nil, nil, nil, {}
	go.place = T.Text(go, "heading", "ink", "CENTER", "bold")
	local function tall(fs) return math.ceil(math.max(T.TextHeight(fs, 1), N(fs:GetStringHeight()) or 0)) end
	-- oneLine: the button's own words need no second line (atPause)
	local function goesTo(place, oneLine)
		if said ~= (place or "") then
			said = place or ""
			go.place:SetText(said)
		end
		-- (each as tall as its letters are in this language, the two in the middle of the button, with the air they have on "Where to?")
		local above, below, high = tall(go.label), tall(go.place), go:GetHeight()
		if laid.place == said and laid.oneLine == oneLine and laid.above == above and laid.below == below and laid.high == high then return end
		laid.place, laid.oneLine, laid.above, laid.below, laid.high = said, oneLine, above, below, high
		local inside = place ~= nil and oneLine and above + 3 + below <= high - 4 and T.FitWidth(go.place, place) <= INNER - 24
		go.place:SetShown(inside)
		local up = not inside and place or nil
		if over ~= up then
			over = up
			s.goes:Say(up)
		end
		go.place:SetPoint("CENTER", go, "CENTER", 0, -math.floor(above / 2) - 2)
		local by = inside and math.ceil(below / 2) + 1 or 0
		if lift ~= by then
			lift = by
			go.label:SetPoint("LEFT", go, "LEFT", T.MAIN.h / 2, by)
			go.label:SetPoint("RIGHT", go, "RIGHT", -T.MAIN.h / 2, by)
		end
	end

	-- (it starts with the least portal: this page is mostly too full for a big one, and would be laid out once more to shrink it)
	s.spot:SetHeight(s.least)
	if s.portal then s.portal:SetSize(s.least, s.least) end
	-- What is too tall for the page the portal gives. Before it gets small "About this driver" steps aside; when even the least portal is
	-- too much that goes, and "About this driver" may have its room: so all there is to say about this summon is seen without scrolling. On a
	-- page fuller than that the comparison gives its scale. Where that is not enough it steps aside, with the card of a place's page, and the
	-- portal may have its room: a warning, the signs and the driver's words are enough for one page, and the row's tooltip says the rest.
	local lay = s.Lay
	local function fill()
		lay()
		local room = N(c:GetHeight()) or 0
		if room < 1 then return end
		local about, spot, gap = s.about, s.spot, T.Look("gap.usual")
		if about:IsShown() then about.cost = about:GetHeight() + gap end
		local dial, gold = s.dial, s.gold
		if s.aside then
			s.aside = nil
			dial:SetShown(dial.data ~= nil)
			gold:SetShown(d.gold ~= nil)
			lay()
		end
		-- (all of it as if nothing had stepped aside, so the same page always comes out the same)
		local full = c.full + (dial.brief and dial:IsShown() and dial.saved or 0)
		local free = room - full + (spot:IsShown() and spot:GetHeight() + gap or 0) + (about:IsShown() and about.cost or 0)
		local cost = d.about and about.cost
		local portal = free >= s.least + gap
		local words = cost ~= nil and free >= cost + (portal and SIZE.portal + gap or 0)
		if spot:IsShown() ~= portal or about:IsShown() ~= words then
			spot:SetShown(portal)
			about:SetShown(words)
			lay()
		end
		about.aside = cost ~= nil and not words
		-- Too tall still: the comparison gives its scale, so that the last lines are not out of sight
		local brief = dial:IsShown() and free < 0
		if brief ~= (dial.brief == true) then
			local high = dial:GetHeight()
			dial.brief = brief
			lay()
			dial.saved = brief and high - dial:GetHeight() or nil
		end
		free = free + (brief and dial.saved or 0)
		if free < 0 and (dial:IsShown() or gold:IsShown()) then
			if dial:IsShown() then free = free + dial:GetHeight() + T.Look("gap.big") end
			if gold:IsShown() then free = free + gold:GetHeight() + gap end
			s.aside = true
			dial:Hide()
			gold:Hide()
			spot:SetShown(free >= s.least + gap)
			lay()
		end
	end
	function s.Lay()
		local Flow = W.Mod("Theme.Flow")
		Flow.Steady(true)
		fill()
		Flow.Steady()
	end

	-- the route in the middle of the header row, but clear of the window's buttons at the right (a narrow window has one more here)
	local free
	local row = s.head:GetHeight()
	local function head(to)
		free = KitMod.WIN_W - UI.HeadRoom()
		s.route:SetMaxWidth(math.min(SIZE.route, free - T.Look("gap.small") - SIZE.back))
		s.head:Lay(to)
		-- (names too long to stand side by side there: the big words name the place in full, and the row stays one row)
		s.route:SetShown(not s.route.stacked)
		if s.route.stacked then
			s.head:SetHeight(row)
			return
		end
		local w = N(s.route:GetWidth()) or 0
		local left = math.max(SIZE.back, math.min((KitMod.WIN_W - w) / 2, free - T.Look("gap.usual") - w))
		local _, _, _, _, y = s.route:GetPoint(1)
		T.PlaceOnce(s.route, "TOP", s.head, "TOP", math.floor(left + (w - KitMod.WIN_W) / 2), y)
	end

	-- (the window shows its fold button, or another word on it, after the page has drawn itself)
	local function headAgain()
		if d.to and f:IsVisible() and free ~= KitMod.WIN_W - UI.HeadRoom() then head(d.to) end
	end

	-- shows a part that is drawn by :Set, or hides it
	local function put(part, item)
		if item then part:Set(item) end
		part:SetShown(item ~= nil)
	end

	local ask = {}
	function s.update()
		local place = not ui.confirmKey and ui.placeName or nil
		ask.view, ask.key, ask.place = place and "place" or "driver", ui.confirmKey, place
		Mod.Data(ask, d)
		s.back:Offer(d.back, Mod)
		s.route:SetShown(d.to ~= nil)
		if d.to then head(d.to) end
		W.After(0, headAgain)
		if s.portal then s.portal:Set(d.portal) end
		s.title:SetText(d.title)
		local mark = W.Mod("Theme.Flow").mark
		if s.titleSays ~= d.title or s.titleAt ~= mark then
			s.titleSays, s.titleAt = d.title, mark
			-- (a long place in big letters takes three lines and the portal's room: it is a size smaller, and two)
			T.SetFont(s.title, "display", "bold")
			T.FitPart(s.title, INNER)
			if (N(s.title:GetNumLines()) or 1) > 2 then T.SetFont(s.title, "title", "bold") end
		end
		s.sub:SetText(d.line or "")
		put(s.hour, d.hour)
		s.card:SetShown(d.driver ~= nil)
		s.air:SetShown(d.driver ~= nil and d.driver.crown ~= nil)
		if d.driver then
			-- (a sum with words, or from and to, can be too long to stand beside "2 open drivers": it goes under it, whole)
			local who, sum = d.driver, place and d.driver.price
			if sum and not who.big and T.FitWidth(s.card.name, who.name) + T.FitWidth(s.card.price, sum) > INNER - SIZE.beside then
				who.service, who.price = T.Code(who.tone) .. sum .. "|r", nil
			end
			Ride.paintDriver(s.card, d.driver)
			-- (2.9.2) a driver of the top rank has a gold name
			if not d.driver.crown then s.card.name:SetTextColor(T.RGB(d.rank and d.rank.top and "fare" or "white")) end
			local badge = T.ShowPioneer(s.card, "pioneer", d.driver.key and T.PioneerLook(d.driver.key), 16, s.card.face, true, d.driver.key)
			if badge then T.PlaceOnce(badge, "CENTER", s.card.disc, "BOTTOMRIGHT", -3, 3) end
		end
		s.fav:SetShown(d.fav ~= nil)
		if d.fav then
			s.fav.heart.key, s.fav.heart.name = d.fav.key, d.fav.name
			s.fav.heart:SetFav(d.fav.on)
		end
		-- (3.0.0: beside the ride count or the rank and Block driver the heart stands without its word, or they would take a second line and "About this driver" its room)
		s.fav.word:SetShown(d.again == nil and d.rank == nil or d.block == nil)
		if s.blockSays ~= (d.block and d.block.act) then still:Moved() end
		s.blockSays = d.block and d.block.act
		s.block:Offer(d.block, still)
		paintRank(s, d.rank)
		if d.glow and not s.glow.art then
			s.glow.art = UI.GlowBadgeFrame(s.glow, SIZE.sign)
			s.glow.art:SetPoint("CENTER", s.glow, "CENTER", 0, 0)
		end
		s.glow:SetShown(s.glow.art ~= nil and s.glow.art:SetTier(d.glow) == true)
		s.again:SetShown(d.again ~= nil)
		if d.again then s.again:SetChip(d.again, "muted") end
		-- (a long rank says it alone: its medal would push Block driver to a second line)
		local wide = 0
		for _, part in ipairs({ s.fav, s.medal, s.rank, s.glow, s.again, s.block }) do
			if part:IsShown() then wide = wide + (W.Mod("Theme.Flow").Need(part)) + T.Look("gap.usual") end
		end
		wide = wide - T.Look("gap.usual")
		if wide > INNER and wide - SIZE.sign - T.Look("gap.usual") <= INNER then s.medal:Hide() end
		s.note:Say(d.note)
		s.danger:SetShown(d.danger ~= nil)
		if d.danger then
			s.danger:SetAlert(d.danger.head, d.danger.body)
			local tone = d.danger.level >= 2 and "red" or "amber" -- amber for enemies seen, red for a fight
			s.danger.ring:SetVertexColor(T.RGB(tone))
			s.danger.mark:SetTextColor(T.RGB(tone))
			s.danger.head:SetTextColor(T.RGB(tone))
		end
		if d.dial then d.dial.line = gilded(d.dial.line) end
		s.dial:Set(d.dial)
		-- ("Flying is 3g 77s cheaper, 3 min slower" and "Summon is 3 min faster · Net 3g 77s vs flying" are one thing: the tooltip has the second)
		if d.dial and s.dial.data and s.dial.data.again then s.dial.data.line = nil end
		s.gold:Set(d.gold)
		put(s.about, d.about)
		-- (words it had no room for: hidden again before it is measured, unless they are new ones)
		local said = d.about and d.about.sub
		if s.about.aside and s.about.said == said then s.about:Hide() end
		s.about.said = said

		s.stop:Say(d.stop and d.stop.text)
		s.help:Offer(d.stop and d.stop.offer, Mod)
		s.pay:Say(not d.stop and d.pay and d.pay.text or nil)
		-- what a click on Request agrees to is what these words say: UI.Slot is told the same driver, place and price
		local oneLine = true -- (4.2.1: then the place has the button's second line, goesTo)
		if d.ask and d.ask.label then d.ask.label, oneLine = atPause(s.request.label, d.ask.label, INNER - T.MAIN.h) end
		s.request:Offer(d.ask, Mod)
		goesTo(d.goes, oneLine)
		if d.look and not s.looks then
			s.looks = true
			W.After(d.look + 0.1, function()
				s.looks = nil
				if f:IsVisible() then UI.Refresh(true) end
			end)
		end
		UI.Slot("request", s.request, d.slot, not (d.ask and d.ask.act) and d.why or nil) -- (Leave group does something: no reason why not)
		s.Lay()
		Mod.sideUpdate()
	end

	function s.enter(key)
		ui.manual = "confirm"
		if not ui.placeName then ui.confirmKey = key or ui.confirmKey end
		still:Moved()
		UI.Act(Mod, "opened", ui.confirmKey)
	end

	-- the unfolded page (Finding shares it)
	Mod.side.conf = s
	UI.Fold.Register("confirm", { build = Mod.foldBuild, layout = Mod.foldLayout })
	return s
end

---------------------------------------------------------------------------
-- The wide window (UI.Fold "confirm", also Finding): the page left, the trip on the map right
---------------------------------------------------------------------------
local side = { holder = nil, conf = nil, dest = nil }
Mod.side = side

-- the map of the side pane, made when it is first opened: the drivers, the way there, and a glowing portal where it ends
local function buildMap(holder)
	local m = HomeMapMod.buildMapPanel(holder, SIZE.map, SIZE.map)
	m.strip = true
	m.net:Hide()
	m.zone:Hide()
	local pin = CreateFrame("Frame", nil, m.dots)
	pin:SetSize(46, 54)
	pin.halo = T.Tex(pin, "glow", "BACKGROUND")
	pin.halo:SetSize(96, 96)
	pin.halo:SetPoint("CENTER", pin, "TOP", 0, -23)
	pin.halo:SetVertexColor(T.RGB("accent", 0.9))
	Try(pin.halo, "SetBlendMode", "ADD")
	pin.tail = T.Circle(pin, 10, "glow", "ARTWORK")
	pin.tail:SetPoint("BOTTOM", pin, "BOTTOM", 0, 0)
	pin.disc = T.Circle(pin, 46, "glow", "ARTWORK", 1)
	pin.disc:SetPoint("TOP", pin, "TOP", 0, 0)
	pin.art = T.Tex(pin, "portal", "OVERLAY")
	pin.art:SetSize(40, 40)
	pin.art:SetPoint("CENTER", pin.disc, "CENTER")
	pin:Hide()
	m.destPin = pin
	return m
end

function Mod.foldBuild(holder)
	side.holder = holder
	if side.conf and not side.conf.map then side.conf.map = buildMap(holder) end
end

-- the side pane for the page's driver, or the ride that is being asked for: the route on the map, Here or World
function Mod.sideUpdate()
	local s = side.conf
	if not (s and s.wide and s.map and side.holder) then return end
	local dest
	if ui.screen == "finding" then dest = Mod.askedFor() else dest = s.data.to end
	s.map.routeDest = dest
	if s.map:IsVisible() then HomeMapMod.updateMap(s.map, UI.Drivers()) end
	-- (round 12, item 9) World first, else the rider's last pick on Here/World (WorldMap.Wanted)
	local World = W.Mod("UI.Rider.WorldMap")
	if side.dest ~= (dest or false) and World and World.Show then
		side.dest = dest or false
		World.Show(World.Wanted and World.Wanted() or "world", { holder = side.holder, route = dest and { to = dest } or false, focus = dest or false })
	end
end

function Mod.foldLayout(unfolded, holder)
	local s = side.conf
	if not s then return end
	s.wide = unfolded and true or false
	if s.wide then
		if not s.map then Mod.foldBuild(holder) end
		HomeMapMod.Dock(s.map, holder)
		local World = W.Mod("UI.Rider.WorldMap")
		if World and World.Build then World.Build(holder, { here = s.map }) end
	end
	side.dest = nil
	Mod.sideUpdate()
	UI.Refresh(true)
end

---------------------------------------------------------------------------
-- "Where to?": Home's first view
---------------------------------------------------------------------------
-- Its parts stand line under line here, and Home shares the height of its page out between them (shareWhere there): w.heading, w.count,
-- w.grid with w.tiles, w.go (the gold button: go.title and go.sub are its two lines), w.pay1 and w.pay2 under it, w.allBtn.
local TILE = { w = math.floor((INNER - 8) / 2), least = 54, x = 12, y = 10, line = 3, gap = 8 }

local function words(parent, size, colour, justify, weight, w)
	local fs = T.Text(parent, size, colour, justify, weight)
	fs:SetWidth(w)
	Try(fs, "SetWordWrap", true)
	Try(fs, "SetMaxLines", 0)
	return fs
end
local function high(fs) return math.max(math.ceil(T.TextHeight(fs, 1)), math.ceil(N(fs:GetStringHeight()) or 0)) end

-- the gold button draws its own two lines (Home moves them); what else an offer does it does as any pill
local GO = {
	words = function(b, title, foot)
		b.title:SetText(title)
		b.sub:SetText((atPause(b.sub, foot, INNER - 24))) -- (4.2.1: only the first of its two answers, the words)
		b.sub:SetShown(foot ~= "")
	end,
	off = function(b) b:Repaint() end,
}

-- (3.0.0) The tiles change places as drivers come and go: a tap picks the place the player saw there, the one of the mouse down, or the
-- one that stood there until a moment ago (was, since), and that place keeps the tile. slot: which of the three
local function buildTile(grid, slot)
	local t = CreateFrame("Button", nil, grid)
	t:SetSize(TILE.w, TILE.least)
	t:RegisterForClicks("LeftButtonUp")
	t.surface = T.Surface(t, "plain", "BACKGROUND", 0) -- (the look draws the card: fill, line and corner)
	t.bg, t.edge = t.surface.fill, t.surface.edge
	t.title = words(t, "body", "white", "LEFT", "bold", TILE.w - 2 * TILE.x)
	t.title:SetPoint("TOPLEFT", t, "TOPLEFT", TILE.x, -TILE.y)
	t.sub = words(t, "sub", "quiet", "LEFT", "regular", TILE.w - 2 * TILE.x)
	t.sub:SetPoint("TOPLEFT", t.title, "BOTTOMLEFT", 0, -TILE.line)
	T.Press(t, { fill = t.bg })
	function t.Seen(self) return self.was and now() - self.since < 0.6 and self.was or self.place end
	t:HookScript("OnMouseDown", function(self) self.down = self:Seen() end)
	safeScript(t, "OnClick", function(self)
		local place = self.down or self:Seen()
		self.down = nil
		if self.somewhere then return UI.Act(Mod, "list") end
		if not place then return end
		where.slot[place], self.was, self.place = slot, nil, place -- (the second half of a double-click picks the same)
		UI.Act(Mod, "tile", place)
	end)
	function t.Need(self) return math.max(TILE.least, 2 * TILE.y + TILE.line + high(self.title) + high(self.sub)) end
	return t
end
local function paintTile(t, d)
	t.place, t.grey, t.selected = d.place, d.grey, d.on
	if d.place then
		where.said[d.place] = where.said[d.place] or KitMod.ReadPrice(samePlace)
		where.high[d.place] = d.high
		where.said[d.place].Say(d.place, d.high)
	end
	t.title:SetText(d.title)
	t.title:SetTextColor(T.RGB(d.grey and "quiet" or "white"))
	t.sub:SetText(d.sub)
	t.sub:SetShown(d.sub ~= "") -- (while Wuber still listens it says nothing of a town)
	local kind = d.on and "picked" or "plain"
	-- (a press may have left its own colour on the fill)
	if t.surface.kind ~= kind or t.bg.own and not t.wuberPressed then t.surface:SetKind(kind) end
end

-- s: Home's screen table, where w is s.where
local function buildWhere(s, sheet)
	local w = CreateFrame("Frame", nil, sheet)
	w:SetPoint("TOPLEFT", sheet, "TOPLEFT", 0, -14)
	w:SetPoint("BOTTOMRIGHT", sheet, "BOTTOMRIGHT", 0, 0)
	safeScript(w, "OnHide", function()
		if ui.armedPlace and ui.armedPlace.button == w.go then UI.ArmPlaceRequest(nil) end
	end)
	w.data = {}
	w.heading = T.Text(w, "heading", "white", "LEFT", "bold")
	w.heading:SetPoint("TOPLEFT", w, "TOPLEFT", PAD, -8)
	w.heading:SetWidth(INNER)
	w.heading:SetText(W.L["Where to?"])
	T.FitOrWrap(w.heading)
	w.count = words(w, "sub", "quiet", "LEFT", "regular", INNER)
	w.count:SetPoint("TOPLEFT", w.heading, "BOTTOMLEFT", 0, -5)
	w.grid, w.tiles = CreateFrame("Frame", nil, w), {}
	w.grid:SetSize(INNER, 120)
	w.grid:SetPoint("TOPLEFT", w.count, "BOTTOMLEFT", 0, -6)
	for i = 1, 4 do w.tiles[i] = buildTile(w.grid, i) end
	w.tiles[4].somewhere = true
	local go = T.Pill(w, "", "primary", INNER, 52)
	w.go = go
	go:SetPoint("TOPLEFT", w.grid, "BOTTOMLEFT", 0, -6)
	go.label:Hide()
	go.title = words(go, "body", "ink", "CENTER", "bold", INNER - 24)
	go.title:SetPoint("TOP", go, "TOP", 0, -8)
	go.sub = words(go, "heading", "ink", "CENTER", "bold", INNER - 24) -- (4.2.1: the place is the largest thing on the button, so that a wrong one is seen before the click)
	go.sub:SetPoint("TOP", go.title, "BOTTOM", 0, -2)
	ownClick(T.TakesOffers(go, GO))
	w.pay1, w.pay2 = words(w, "sub", "quiet", "CENTER", "regular", INNER), words(w, "sub", "quiet", "CENTER", "regular", INNER)
	w.pay1:SetPoint("TOP", go, "BOTTOM", 0, -4)
	w.pay2:SetPoint("TOP", w.pay1, "BOTTOM", 0, -2)
	-- the button that helps when something is in the way: in the place of the second line, which is then two empty lines
	w.help = T.Pill(w, "", "dark", 160, 28)
	w.help:SetPoint("CENTER", w.pay2, "CENTER", 0, -2)
	w.allBtn = T.Pill(w, W.L["See all drivers"], "ghost", 220, 24)
	w.allBtn:SetPoint("BOTTOM", w, "BOTTOM", 0, 4)
	w.allBtn.label:SetTextColor(T.RGB("glow"))
	safeScript(w.allBtn, "OnClick", function() UI.Act(Mod, "all") end)
	w:Hide()
	return w
end

-- (3.0.0) The only town with a driver (3.0.2: or the first one) is kept once it has stood on the button this long (seconds): right after a login the first driver who is
-- heard would else decide for a player who has not read the page yet. gone: that driver goes to another town now: it is kept at once, for the
-- button never goes on to a town the player has not read.
local STOOD = 2
local function keepOnly(gone)
	local o = where.only
	if not o or ui.wherePlace or o.opens ~= (ui.opens or 0) then
		where.only = nil
	elseif gone or now() - o.at >= STOOD then
		ui.wherePlace, where.kept, where.only = o.place, { place = o.place, slot = o.slot, opens = o.opens }, nil
	end
end

local function updateWhere(s, all)
	local w = s.where
	forget()
	keepOnly()
	local d = Mod.Data({ view = "where", all = all }, w.data)
	-- (3.0.2: but the player's usual town takes the button in those first seconds: its driver may be heard a moment after the others)
	if where.only and d.place and not samePlace(where.only.place, d.place) and d.chose ~= "my-usual-town" then
		keepOnly(true)
		d = Mod.Data({ view = "where", all = all }, d)
	end
	if d.asking then Mod.LookAgain() end
	local only = d.chose == "the-only-town-with-a-driver" or d.chose == "the-first-town-with-a-driver"
	if not only then where.only = nil
	elseif not (where.only and samePlace(where.only.place, d.place)) then where.only = { place = d.place, slot = 3, opens = ui.opens or 0, at = now() } end
	ui.wherePlace, w.selectedPlace = not only and d.place or nil, d.place
	notePlace(d)
	if d.rings then -- (what the page counts and shows, for Net.Discovery and UI.RiderPlaces)
		ui.whereTiles, ui.whereOpen = {}, d.open
		for i, t in ipairs(d.tiles) do ui.whereTiles[i] = { place = t.place, served = not t.grey } end
	end
	w.count:SetTextColor(T.RGB(d.trouble and "gold" or "quiet"))
	w.count:SetText(d.count)
	w.countGap = (d.trouble or T.FitWidth(w.count, d.count) > INNER - 60) and 10 or 5 -- (clear of the window's buttons: a long line reaches them, in French, Spanish and Portuguese also the one that nobody is open)
	w.count:SetPoint("TOPLEFT", w.heading, "BOTTOMLEFT", 0, -w.countGap)
	local opened = where.opens ~= (ui.opens or 0)
	where.slot, where.opens = {}, ui.opens or 0
	for i = 1, 3 do
		local t = w.tiles[i]
		local new = d.tiles[i] and d.tiles[i].place
		if opened then
			t.was = nil -- (what stood there before the window was shut is not what the player saw)
		elseif t.place and new and not samePlace(t.place, new) then
			t.was, t.since = t.place, now()
		end
		t:SetShown(d.tiles[i] ~= nil)
		if d.tiles[i] then
			paintTile(t, d.tiles[i])
			where.slot[t.place] = i
			if t.selected and only then where.only.slot = i
			elseif t.selected and d.served and not keptPlace() then where.kept = { place = t.place, slot = i, opens = ui.opens or 0 } end
		else
			t.place = nil
		end
	end
	paintTile(w.tiles[4], { title = W.L["Somewhere else"], sub = W.L["search"] })
	-- (as tall as their words; Home gives them more)
	local h1, h2 = w.tiles[1]:Need(), w.tiles[4]:Need()
	if d.tiles[2] then h1 = math.max(h1, w.tiles[2]:Need()) end
	if d.tiles[3] then h2 = math.max(h2, w.tiles[3]:Need()) end
	for i, t in ipairs(w.tiles) do
		t:SetSize(TILE.w, i <= 2 and h1 or h2)
		t:SetPoint("TOPLEFT", w.grid, "TOPLEFT", i % 2 == 1 and 0 or TILE.w + TILE.gap, i <= 2 and 0 or -(h1 + TILE.gap))
	end
	w.grid:SetHeight(h1 + TILE.gap + h2)

	local go, stop = w.go, d.stop
	go.place, go.grey = d.place, not d.served
	go:Offer(d.ask, Mod)
	go.title:SetTextColor(go.label:GetTextColor())
	go.sub:SetTextColor(go.label:GetTextColor())
	go:SetHeight((d.ask.foot or d.why == "pick") and math.max(52, 18 + high(go.title) + high(go.sub)) or math.max(46, 20 + high(go.title)))
	w.pay1:SetText(stop and stop.text or d.pay and d.pay[1] or "")
	w.pay2:SetText(stop and (stop.offer and " \n " or "") or d.pay and d.pay[2] or "")
	w.pay1:SetShown(d.pay ~= nil)
	w.pay2:SetShown(d.pay ~= nil)
	w.help:Offer(stop and stop.offer, Mod)
	w.allBtn:SetShown(d.ask.act ~= "all") -- (the big button is that)
	if stop and stop.offer then w.help:SetWidth(math.min(INNER * 0.68, math.ceil(T.FitWidth(w.help.label, stop.offer.label)) + 40)) end
	-- what a click on it agrees to is what it says
	if d.slot and not d.slot.key then
		UI.ArmPlaceRequest(go, d.slot.place, d.slot.max, d.slot.lands) -- (4.2.1, lands: and only for the landing place it names)
	elseif d.slot then -- (a driver by name: houseAt. In one step: what the player has just picked is said once)
		if ui.armedPlace and ui.armedPlace.button == go then ui.armedPlace = nil else UI.ArmPlaceRequest(nil) end
		UI.Slot("request", go, d.slot)
	else
		-- (it is there and asks nobody: an offer that comes to it has to be read first. No reason is told of one with an act of its own: a click
		-- on it would say that reason after its act, "Leave your group first" to who has just left)
		UI.ArmPlaceRequest(nil)
		UI.Slot("request", go, nil, not d.ask.act and d.why or nil)
	end
end

---------------------------------------------------------------------------
-- Ask for a summon: a block on Ride home (UI.Block), where Home's order has "ask"
---------------------------------------------------------------------------
-- A place was typed and nobody goes there: what to offer, and the button that sends the wish; for a zone its towns. Later, when somebody
-- goes there: who, with the button that asks them.
UI.Block("home", "ask", {
	Data = function(home, out)
		out = Mod.Data({ view = "answer", place = Mod.OnlyTown(home.place) }, out)
		if out.item then return out end
		local empty = home.empty
		local typed = home.ask and home.ask.place or empty and not empty.own and home.place or nil
		Mod.Data({ view = "ask", place = typed, all = home.all }, out)
		return (out.place or out.towns) and out or nil
	end,
	Build = function(parent)
		local c = T.Column(parent, { pad = 0 })
		c:Hide() -- (a box that is made where the player can see it takes the keyboard at once)
		c.row = c:Add(T.ItemRow(c.body, { left = "icon", right = { "price", "button" }, mod = Mod }))
		c.picks, c.towns = {}, {}
		for i = 1, #UI.BOUNTY_PICKS + 1 do c.picks[i] = T.Pill(c.body, "", "dark", nil, 32) end
		c:Grid(c.picks, { cols = #c.picks, gap = "gap.small" })
		c.box = c:Add(T.Field(c.body, INNER, 32, { max = 14, placeholder = "e.g. 3g", size = "caption", onCommit = function(text)
			UI.Act(Mod, "typed", text)
			if wish.mine then c.box:SetText(W.Money(wish.mine)) end -- (as the button says it)
		end }), { gap = "gap.small" })
		T.Tip(c.box.edit, W.L["Your own amount"], W.L["Type an amount like 1g 20s or 3g, then press Enter."])
		c.note = c:Add(T.Text(c.body, "sub", "quiet", "CENTER", "regular"), { gap = "gap.usual" })
		c.softParts = { c.row, c.box, c.note } -- (what Home pales at the page's edge)
		for _, b in ipairs(c.picks) do c.softParts[#c.softParts + 1] = b end
		return c
	end,
	Foot = function(parent) return ownClick(T.MainButton(parent, W.L["Ask for a summon"])) end,
	Paint = function(c, d, foot)
		local function chosen(b, o)
			if o then o.style = o.on and "violet" or "dark" end
			b:Offer(o, Mod)
		end
		if d.item then c.row:Set(d.item) end
		c.row:SetShown(d.item ~= nil)
		for i, b in ipairs(c.picks) do chosen(b, d.picks and (d.picks[i] or d.own) or nil) end
		local came = d.box and not c.box:IsShown()
		c.box:SetShown(d.box == true)
		if came then c.box:SetText(d.mine or "") end
		if came and d.type then Try(c.box.edit, "SetFocus") end
		for i = #c.towns + 1, #(d.towns or c.towns) do 
			c.towns[i] = c:Add(T.Pill(c.body, "", "dark", nil, 32), { gap = "gap.small" })
			c.softParts[#c.softParts + 1] = c.towns[i]
		end
		for i, b in ipairs(c.towns) do b:Offer(d.towns and d.towns[i], Mod) end
		c.note:SetText(d.note or "")
		c.note:SetShown(d.place ~= nil or d.towns ~= nil)
		if foot then
			-- (one button for the wish and for the driver: while it says the wish, the slot is told that it asks nobody)
			foot:Offer(d.ask, Mod)
			if d.slot or foot.asks then UI.Slot("request", foot, d.slot, d.why) end
			foot.asks = d.slot ~= nil
		end
	end,
})
-- [end]

-- internals other modules use (bound at load by later modules, or called late)
Mod.buildConfirm, Mod.minutesLeft = buildConfirm, minutesLeft
Mod.pickWhereTiles, Mod.buildWhere, Mod.updateWhere = pickWhereTiles, buildWhere, updateWhere -- (Home)
Mod.leaveGroup = leaveGroup -- (Done asks for it here)
Mod.Listening = listening -- (4.2.1: the ride's page must not say that nobody else goes there while Wuber can't know it yet. UI.Rider.Ride)
