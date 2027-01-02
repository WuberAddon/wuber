-- Module: UI.Rider.Ride
-- Purpose: the rider's own ride on the page: Finding your driver (the request waits for its answer) and Riding, from the driver's yes
--   to the fare: one portal that opens step by step, the big words, the driver and the price, and one big button.
-- API: UI.DoAction, UI.FlexText, UI.RitualText, Mod.Data (what the page says, as plain values), Mod.Acts (what a click does),
--   Mod.Ticking, Mod.PayMoved (3.0.0: near enough for a trade), Mod.crewWait (2.5.2: the summon waits for a clicker), Mod.verAtLeast, Mod.invitePending, Mod.buildFound, Mod.buildFinding,
--   Mod.otherInvite, Mod.otherInviteWords, Mod.otherGroupLine (2.9.6: another player's invite, another group)
-- Internals: buildPage (what both pages are made of), buildDriver, buildTaps, buildBaller, showRider, stallInto (4.2.1: a wait that leads nowhere,
--   W.RideStalled of Net.Rides: the page says so, and its big button offers another driver)
-- Uses: UI.Kit, UI.Secure, UI.Rider.Confirm, UI.Rider.Booking, UI.Rider.Pay
-- Later: UI.Rider.Done (NextBest), UI.Rider.Cards (Shown, ReadFirst, Acts.open), UI.Share (the Share button's registration), UI.Rider.Trips (Scrolling), FX.Effects (the portal), FX.Moments (BALLER MODE), at run time
-- Events: listens Listen RITUAL, Listen WUBER_HOUR_CHANGED; fires (none)
-- Standalone: no
-- Test: tests/ui/rider/ride_test.lua
-- From: UI.lua 2945-3672 (Wuber 2.2.1), drawn anew in 3.0.0
--
-- Until the landing Cancel is a small button over the big one, and never under it. "Pay Mia 1g" (3.0.0) opens the
-- trade with who takes the fare, from the player's own click; only the player can put gold in a trade, so the page then says what to type. The page as a player sees and clicks it: tests/v3_slots_riding/.

local _, W = ...
local Mod = W.Module("UI.Rider.Ride", { "UI.Kit", "UI.Secure", "UI.Rider.Confirm", "UI.Rider.Booking", "UI.Rider.Pay" })

local KitMod = W.Mod("UI.Kit")
local ConfirmMod = W.Mod("UI.Rider.Confirm")
local Booking = W.Mod("UI.Rider.Booking")
local PayMod = W.Mod("UI.Rider.Pay")
local INNER = KitMod.INNER
local N = KitMod.N
local REQUEST_TIMEOUT = KitMod.REQUEST_TIMEOUT
local RIDE_RANK = KitMod.RIDE_RANK
local S = KitMod.S
local duration = KitMod.duration
local ui = KitMod.ui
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
local FlowMod = W.Mod("Theme.Flow")
local T = W.Theme
local UI = W.UI

---------------------------------------------------------------------------
-- What only the game's own windows know (asked by the data half, kept outside its marks)
---------------------------------------------------------------------------

-- (2.9.6) Somebody else's group invite is open in the game's box while the ride waits for its own (Net.Rides): their name, or nil.
-- soon: also in the first seconds, while a teammate's invite may still turn out to be the ride's.
local function otherInvite(rv, soon)
	local raw = rv and rv.raw
	if type(raw) ~= "table" or rv.rank >= RIDE_RANK.ingroup or type(W.InviteBox) ~= "function" then return nil end
	local whose, name = W.InviteBox(raw)
	if whose ~= "other" or not (soon or raw.otherInvite) then return nil end
	-- (a driver heard as paused may have lost the lead of their own group: whoever of the crew has it now invites for them, also
	-- one who only clicks, whom the driver does not name. Then nobody is called a stranger; there is still no button for it)
	if not soon then
		local d = W.HeardDriver(raw.driverKey)
		if d and d.state == "paused" then return nil end
	end
	return S(name)
end
Mod.otherInvite = otherInvite

-- The ride's own group invite is waiting in the game's invite box (and Wuber didn't accept it for you).
local function invitePending(rv)
	if rv and rv.raw and W.Plain(rv.raw.autoAccepted) == true and inGroup() then return false end
	if otherInvite(rv, true) then return false end
	if type(StaticPopup_FindVisible) ~= "function" then return true end
	-- (3.0.0) after a /reload the game shows no box for the driver's invite that still waits: Wuber's button is the way in
	if rv and type(rv.raw) == "table" and type(W.InviteBox) == "function" then
		local whose, _, old = W.InviteBox(rv.raw)
		if whose == "ride" and old then return true end
	end
	return call(StaticPopup_FindVisible, "PARTY_INVITE") ~= nil
end

-- The invite is gone and Wuber did not accept it: closed by hand, too long ago before a /reload (the game does not show it again), or (2.9.6)
-- somebody else's is in the box. No group is coming before the driver invites anew.
local function inviteLost(rv)
	return rv.state == "invited" and (W.Plain(rv.raw.restored) == true or W.Plain(rv.raw.autoAccepted) == false or otherInvite(rv, true) ~= nil)
		and not inGroup() and not invitePending(rv)
end

-- A trade window is open (the page then says exactly what to type).
local function tradeOpen()
	if W.tradeOpen then return true end
	local f = TradeFrame
	if type(f) ~= "table" or type(f.IsShown) ~= "function" then return false end
	return W.Plain(call(f.IsShown, f)) == true
end

-- the player stands in a group that is not the driver's (3.0.0: known only once the game has a name for everybody in it)
local function elsewhere(rv)
	if not inGroup() or inGroupWith(rv.driverKey) then return false end
	local others = 0
	for _ in pairs(W.GroupKeys(KitMod.myKey())) do others = others + 1 end
	return others + 1 >= (N(call(GetNumGroupMembers)) or 0)
end

-- [data]
-- "2.3.0" >= "2.2.1"
function Mod.verAtLeast(v, want) return W.VerAtLeast(v, want) end

-- what the player opened on the page itself, for the ride with this id: the choice of every tip; unpaid: the question before a ride ends
-- with its fare open; baller: the question before BALLER MODE puts its gold on top. A question nobody answers goes away again, so that a click much later never answers it.
local opened = { tips = nil, unpaid = nil, baller = nil, asks = 0 }
-- the summon just taken here: { id, untilAt }. Its button rests until the loading screen; still here after TAKES seconds, it is back.
local took
local TAKES = 6

-- out[name], emptied: its table is used again
local function part(out, name)
	local t = out[name]
	if type(t) ~= "table" then
		t = {}
		out[name] = t
	end
	for k in pairs(t) do t[k] = nil end
	return t
end

-- (2.5.2) the driver's last G says the summon waits for a clicker to log in (phase w), before the summon starts
-- (Drive.Kitchen sends w only while it is so).
function Mod.crewWait(rv)
	local g = rv and rv.raw and rv.raw.ritual
	return type(g) == "table" and g.phase == "w" and (N(rv.rank) or 0) < RIDE_RANK.summoning
end

-- The driver's Wuber says how the summon goes (its last G, W.ride.ritual): phase, how many tapped, how many are needed, who casts
local function ritualOf(rv)
	local g = rv and rv.raw and rv.raw.ritual
	if type(g) ~= "table" then return nil end
	local need = math.max(0, math.min(9, N(g.need) or 2))
	-- (two Warlocks: a message that names nobody is about the one who is to be paid, if the ride knows them already)
	local caster = S(g.caster) and W.ShowName(S(g.caster), "driver") or rv.payto or rv.short
	return S(g.phase), math.max(0, math.min(9, N(g.tapped) or 0)), need, caster
end

-- Where the ride is for the page: its state, but a summon is under way as soon as the driver's Wuber says so. (Its message about the
-- summon and the one about the ride come one after the other, and the page must not say two things at once.)
local UNDER_WAY = { t = true, c = true, h = true, s = true }
local function stageOf(rv)
	-- (2.9.6) the driver's invite was turned away by somebody else's: it comes again
	if rv.state == "invited" and (rv.raw.otherInvite and not rv.raw.inviter or rv.raw.otherGroup) then return "accepted" end
	if rv.state == "ingroup" and not rv.summonFailed and UNDER_WAY[ritualOf(rv) or ""] then return "summoning" end
	return rv.state
end

-- The same in words: text, tapped, need; nil when there is nothing live to say.
function UI.RitualText(rv)
	local phase, tapped, need, caster = ritualOf(rv)
	if phase == "q" or phase == "w" then -- (2.5.2: w, the summon waits for a clicker; the line under the title says so)
		local pos = N(rv.position)
		return W.L["In the queue"] .. ((pos and pos >= 1) and (" · " .. ordinal(pos)) or ""), 0, need
	elseif phase == "t" then
		return W.Lf("%s is getting ready", caster), 0, need
	elseif phase == "c" then
		return W.L["Opening rift..."], 0, need
	elseif phase == "h" then
		return W.Lf("Opening rift... %s/%s clickers clicked", tapped, need), tapped, need
	elseif phase == "s" then
		-- (2.7.0) no offer after the wait ("no summon here" went): stop saying "accept it"
		if rv.unheard and not rv.portalUp then return W.L["The driver's summon is finishing..."], need, need end
		return W.L["Summon sent - accept it!"], need, need
	elseif phase == "f" then
		return W.L["The portal closed - trying again"], 0, need
	end
	return nil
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

-- (4.2.1) A wait that leads nowhere: no invite, a line that does not move, or a group in which nobody summons the player (W.RideStalled). The page says it
-- plainly and offers a way on. out.stall, or nil while all is well:
--   why      "next" (no invite), "line" (it does not move) or "summon" (none came)
--   key      the next best driver to the same place, never this ride's own
--   soon     no other driver is known yet, but Wuber has only just begun to listen (after a /reload): then nobody can say that there is none
--   grouped  the player is in the driver's group, which that click leaves for them
local function stallInto(out, rv)
	local why = rv.rank < RIDE_RANK.arrived and not rv.portalUp and type(W.RideStalled) == "function" and call(W.RideStalled, rv.raw) or nil
	if not why then
		out.stall = nil
		return
	end
	local s, best = part(out, "stall"), W.Mod("UI.Rider.Done").NextBest
	local d = best and call(best, rv)
	s.why, s.key, s.grouped = why, d and d.key or nil, inGroup() or nil
	s.soon = not d and call(ConfirmMod.Listening) == true or nil
end

function Mod.dead() return call(W.Drive.Dead, "player") == true end

-- The page's big words and the line under them.
local function wordsInto(out, rv)
	local st, who, dest, raw = stageOf(rv), rv.short, W.PlaceLabel(rv.dest), rv.raw
	local phase, _, _, caster = ritualOf(rv)
	local title, line
	if rv.portalUp then
		title = W.L["The portal is up"]
		line = W.Plain(raw.summonNoName) == true and W.Lf("%s is summoning you to %s", rv.summoner or who, dest) or W.Lf("Ready to teleport to %s", dest)
	elseif st == "requesting" then
		title, line = W.L["Finding your driver"], W.Lf("Waiting for %s to accept...", who)
	elseif st == "accepted" then
		-- (3.0.0: the line about the queue has the clock; the time stands here only while no place in it is known)
		local eta = (rv.position or 0) < 1 and (rv.etaAt and math.max(0, math.ceil(rv.etaAt - now())) or rv.eta) or nil
		title = W.Lf("%s accepted", who)
		-- (from a minute and a half on in minutes, rounded up as the line about the queue does)
		line = (eta and eta >= 90) and W.Lf("A group invite is on its way in about %d min.", math.ceil(eta / 60)) or (eta and eta > 0) and W.Lf("A group invite is on its way in about %s s.", eta) or W.L["A group invite is on its way shortly."]
	elseif st == "invited" then
		title = W.Lf("%s invited you", who)
		line = invitePending(rv) and W.L["Join the group to be summoned."] or W.L["Joining the group"]
		if inviteLost(rv) then line = W.Lf("Accept the invite when it comes. You'll be summoned to %s.", dest)
		elseif W.Plain(raw.autoAccepted) == true and not invitePending(rv) then line = W.Lf("Wuber accepted %s's invite for you.", who) end
	elseif st == "ingroup" then
		title = W.L["You're in the group"]
		line = rv.summonFailed and W.L["Summon didn't go through, the driver is trying again"] or W.Advanced() and phase == "f" and UI.RitualText(rv) or W.L["Stay put"] .. " · " .. W.L["Click Accept when the summon comes."]
	elseif st == "summoning" then
		title = (phase == "c" or phase == "h") and W.L["Portal opening"] or W.L["Your summon is under way"]
		line = rv.finishing and W.L["The driver's summon is finishing..."] or W.Lf("Your portal to %s is coming.", dest)
		if W.Advanced() and not rv.finishing and (phase == "t" or phase == "s" or phase == "f") then line = UI.RitualText(rv) or line end
	elseif st == "arrived" or st == "paying" then
		title = st == "arrived" and W.L["You've arrived"] or W.L["Time to pay"]
		line = W.Lf("Welcome to %s.", dest)
		if rv.summoner then line = line .. " " .. W.Lf("Summoned by %s.", rv.summoner) end
	else
		title, line = W.L["On the way"], ""
	end
	if Mod.crewWait(rv) then line = W.Lf("%s needs a moment. Your summon starts when they're ready.", caster) end
	local stall = out.stall
	if stall then -- (4.2.1) what the player has not got, instead of the words that promise it, and what they can do
		title = stall.why == "summon" and W.L["No summon has come yet"] or stall.why == "next" and W.L["No invite has come yet"] or W.L["This line isn't moving"]
		line = (stall.key or stall.soon) and W.L["You can keep waiting or try another driver."] or W.Lf("Nobody else goes to %s right now. You can keep waiting or cancel.", dest)
	end
	out.dead = Mod.dead()
	if out.dead and rv.rank < RIDE_RANK.arrived then line = W.L["Come back to life first."] end -- (3.0.0: no summon reaches the dead)
	out.title, out.line = title, line
end

local STEP_AT = { requesting = 1, accepted = 2, invited = 2, ingroup = 2, summoning = 3, portal = 4, arrived = 5, paying = 5, done = 5 }
local STEPS = W.LWords(function() return { W.L["Finding a driver"], W.L["Accepted"], W.L["Portal opening"], W.L["Portal open"], W.L["Arrived"] } end)

-- who drives, what it costs
local function driverInto(out, rv)
	local d, raw = part(out, "driver"), rv.raw
	d.name, d.key, d.by = rv.who, rv.driverKey, rv.summoner
	d.crew, d.gift, d.guild = raw.crewRide == true, W.Plain(raw.gifted) == true, UI.GuildRide(rv)
	-- (3.0.0) Until the driver's yes is here, what their card said: the invite can come before it. The yes names the fare, or that there is none.
	if not raw.tookAt and not raw.restored and W.GuildRideWith(W.drivers[rv.driverKey]) then d.guild = true end
	d.service = d.crew and W.L["Crew ride"] or rv.summoner and W.Lf("Summoned by %s", rv.summoner) or rv.service or W.L["Wuber driver"]
	d.crown = rv.driverKey and W.IsCreator(rv.driverKey) == true and "creator" or nil
	if d.guild then
		d.price = W.L["On the house"]
	elseif d.gift then
		d.price = W.L["Gift"]
	elseif not d.crew and rv.price then
		-- (the crew may have had gold before the summon: only what is still owed is asked for)
		local paid = N(raw.paidSoFar) or 0
		if paid < rv.price then
			d.price, d.note = money(rv.price - paid), W.L["Pay when you land"]
		else
			d.price, d.tone = W.L["Nothing to pay"], "good"
			d.note = paid > 0 and W.Lf("Paid %s to %s", money(paid), rv.payto or rv.short) or nil
		end
	end
	d.tone = d.tone or (d.guild or d.gift) and "good" or "fare"
end

-- Where the portal is on its way: open, power, rune, sweep, spin, hot, dots, of and colour go straight into its Set.
local function portalInto(out, rv)
	local p, st = part(out, "portal"), stageOf(rv)
	local phase, tapped, need = ritualOf(rv)
	if phase == "s" then tapped = need end
	p.sweep, p.spin, p.hot, p.dots, p.of = false, 1, 0, 0, 0
	if rv.portalUp then
		p.open, p.power, p.rune, p.spin, p.hot = 1, 1.5, 1, 2.2, 1
	elseif st == "requesting" then
		p.open, p.power, p.rune, p.sweep = 0, 0.75, 0.55, true
	elseif st == "arrived" or st == "paying" then
		p.open, p.power, p.rune, p.spin = 1, 0.9, 0.85, 0.8
	elseif st ~= "summoning" or phase == "f" then
		p.open, p.power, p.rune = 0.12, 0.9, 0.85
	elseif not tapped or tapped < 1 then
		p.open, p.power, p.rune = 0.35, 0.9, 0.92
	elseif tapped < need then
		p.open, p.power, p.rune = 1, 1, 1
	else
		p.open, p.power, p.rune, p.spin, p.hot = 1, 1.25, 1, 1.8, 0.35
	end
	-- the clickers, while they are asked (the full view only)
	local asked = W.Advanced() and rv.rank < RIDE_RANK.arrived and (phase == "t" or phase == "c" or phase == "h" or phase == "s") and need > 0
	if asked then
		p.dots, p.of = math.min(tapped, need), need
		local taps = part(out, "taps")
		taps.done, taps.need, taps.label, taps.text = p.dots, need, W.L["Clickers"], W.Lf("%s of %s have clicked", p.dots, need)
	else
		out.taps = nil
	end
	-- the summon of Wuber's maker is gold (any doubt: the theme's own colour)
	p.colour = W.GoldSummon(rv.raw) == true and "founder" or false
end

-- "You're 2nd in line" and the clock, counting down between the driver's updates. Asked four times a second.
local function queueInto(out, rv)
	local pos = rv.position
	if pos and pos < 1 then pos = nil end
	local waits = pos ~= nil or W.Advanced() and ritualOf(rv) == "q" -- (the driver's Wuber may say so without the place in it)
	if not waits or rv.rank >= RIDE_RANK.summoning or rv.rank < RIDE_RANK.accepted or stageOf(rv) == "summoning" then
		out.queue = nil
		return
	end
	local q = part(out, "queue")
	if not pos then
		q.text = W.L["In the queue"]
		return
	end
	local left = rv.etaAt and rv.etaAt - now() or nil
	if not left and rv.eta then -- (a time without its end: from when it was first heard)
		local heard = pos .. ":" .. rv.eta .. ":" .. tostring(rv.id)
		if out.etaHeard ~= heard then out.etaHeard, out.etaFrom = heard, now() end
		left = rv.eta - (now() - out.etaFrom)
	end
	q.text = pos == 1 and W.L["You're next"] or W.Lf("You're %s in line", ordinal(pos))
	-- (2.5.2) no countdown while the summon waits for a clicker. One that ran out over a minute ago promises nothing more.
	if not left or left < -60 or Mod.crewWait(rv) then return end
	left = math.max(0, math.floor(left + 0.5))
	q.left = left
	if left <= 0 then q.text = q.text .. " · " .. W.L["any moment now"] end -- (3.0.0: else the clock alone says it)
	q.clock = ("%d:%02d"):format(math.floor(left / 60), left % 60)
end

-- The booking of a place (W.Booking.State), while it runs
local function booking()
	local B = W.Booking
	local bs = type(B) == "table" and B.ON and call(B.State) or nil
	return type(bs) == "table" and bs.active and bs or nil
end
-- how long the driver has to answer: 40 seconds, 120 by whisper (Net.Rides), each driver of a booking 20. sameWait: only the clock
-- moved (that is asked in every frame, and must not ask the booking each time)
local function waitInto(out, rv, sameWait)
	if rv.state ~= "requesting" then
		out.wait = nil
		return
	end
	local limit = sameWait and out.wait and out.wait.limit or nil
	local w = part(out, "wait")
	w.limit = limit or booking() and (N(W.Mod("Net.Base").NETK.BOOK_STEP) or 20) or rv.raw.noAddon and 120 or REQUEST_TIMEOUT
	w.left = clamp(rv.at and w.limit - (now() - rv.at) or w.limit, 0, w.limit)
	w.share, w.text = w.left / w.limit, math.ceil(w.left) .. " s"
end

-- A place was asked for: who answered what so far, and who is asked now.
local function triesInto(out, bs)
	local lines, no = {}, {}
	for _, d in ipairs(bs.declined or {}) do if d.key then no[d.key] = d end end
	local at = bs.asking
	for _, d in ipairs(bs.list or {}) do
		if at and d.key == at.key then break end
		lines[#lines + 1] = no[d.key] and W.Lf("%s · declined", W.ShowName(no[d.key].name or d.name, "driver", "as"))
			or W.Lf("%s · no answer", W.ShowName(d.name, "driver", "as"))
	end
	while #lines > 3 do table.remove(lines, 1) end -- (2.9.6: a booking may ask six: the last three, or the page grows too long)
	if bs.asking and not out.dead then out.line = W.Lf("Asking %s...", W.ShowName(bs.asking.name, "driver", "as")) end
	out.tries = #lines > 0 and table.concat(lines, "\n") or nil
	out.late = bs.lateInvite == true and W.L["That invite is from a driver who answered too late."] or nil
end

-- (2.9.6) The words about another player's open invite, for the page and the toast: head, line.
function Mod.otherInviteWords(rv, name)
	return W.Lf("%s isn't your driver", W.ShowName(name, "rider")), W.Lf("Answer the open group invite first. Then %s can invite you.", rv.short)
end

-- (2.9.6) The rider sits in another group, so no invite can reach them (Net.Rides): the line for the page and the toast, or nil.
function Mod.otherGroupLine(rv)
	if not (rv and rv.raw and rv.raw.otherGroup) or rv.rank >= RIDE_RANK.ingroup then return nil end
	return W.Lf("You're in a group. Leave it so %s can invite you.", rv.short)
end

-- What the player has to be warned about before they click. Never a block.
local function noteInto(out, rv, stranger)
	local kind, head, body, title, tip
	if rv.state == "requesting" then
		if elsewhere(rv) then kind, body = "group", W.Lf("You're in a group. Leave it so %s can invite you.", rv.short) end
	elseif stranger then
		local npc, payTo = S(call(W.UnitName, "npc")), rv.payto or rv.short
		local who = npc and W.ShowName(npc, "rider") or W.Short(W.L["Someone"])
		kind, head, body = "stranger", W.Lf("%s isn't your driver", who), W.Lf("Don't pay this trade: pay %s.", payTo)
		title, tip = W.L["Not your driver"], W.Lf("%s isn't your driver or their crew. Cancel this trade and wait for %s.", who, payTo)
	elseif rv.rank < RIDE_RANK.arrived then
		local mapOK, where
		if rv.portalUp then mapOK, where = call(W.SummonerMapOK, rv.raw) end
		if mapOK == false then -- the map check (review #26)
			local dest = W.PlaceLabel(rv.dest)
			where = S(where)
			kind, head = "map", where and W.Lf("Summoner is in %s", where) or W.L["Check before accepting"]
			body = where and W.Lf("Not %s - check before accepting", dest) or W.Lf("Nobody in this group seems to be in %s.", dest)
			title = W.L["Check before you accept"]
			tip = (where and W.Lf("Careful: your summoner is in %s, not %s.", where, dest) or W.Lf("Careful: nobody in this group seems to be in %s.", dest))
				.. " " .. W.L["The summon may take you somewhere else. Read where the game's summon window says before you accept."]
		else
			-- enemies near the summon spot (5.6): the higher of the live message's level and the driver's own
			local g, level, secs = rv.raw.ritual, UI.DangerOf(UI.Driver(rv.driverKey))
			if UI.DangerOn() and type(g) == "table" and (N(g.danger) or 0) > level then level, secs = N(g.danger), nil end
			head, body = UI.DangerLine(level, secs, rv.short)
			if head then
				kind, title = "danger", head
				tip = body .. " " .. W.L["Accepting is still up to you."]
			end
		end
		-- (2.9.6) what keeps the driver's invite away counts for more than any of these
		local other, grouped = otherInvite(rv), Mod.otherGroupLine(rv)
		if grouped then
			kind, head, body, title, tip = "elsewhere", W.L["Leave your group first"], grouped, W.L["Leave your group first"], grouped
		elseif other then
			kind, title, head, body = "other", W.L["Not your driver"], Mod.otherInviteWords(rv, other)
			tip = body
		end
	end
	if not kind then
		out.note = nil
		return
	end
	local n = part(out, "note")
	n.kind, n.head, n.body, n.tipTitle, n.tip = kind, head, body, title, tip
end

local function click(rv, act) return { id = rv.id, act = act } end

-- (3.0.0) Who takes the fare, as the game shows them in the group: whom the driver named to be paid, else the driver, else who cast the
-- summon. Only somebody of the ride (W.RideTrader). -> their unit, their name; nil: none of them is in the group.
local function payeeUnit(rv)
	local r, units = rv.raw, {}
	for _, group in ipairs({ "party", "raid" }) do
		for i = 1, group == "party" and 4 or call(IsInRaid) == true and 40 or 0 do
			local unit = group .. i
			local key = W.Key(W.UnitName(unit))
			if key and key ~= W.myKey and not units[key] then units[key] = unit end
		end
	end
	for _, who in ipairs({ S(r.payee) or false, S(r.driverKey) or false, S(r.summonedBy) or false, S(r.summoner) or false }) do
		local key = who and W.Key(who)
		if key and units[key] and W.RideTrader(r, key) then return units[key], W.ShowName(W.UnitName(units[key]), "driver") end
	end
end
-- Can the player open the trade with them? "pay"; "far": too far away for a trade; nil: no (the page then waits for their trade).
local function payWay(rv)
	if type(InitiateTrade) ~= "function" or W.IsBlocked("trade-open") then return nil end
	local unit, name = payeeUnit(rv)
	if not unit then return nil end
	-- (2: a trade. In a fight the game may refuse the question, and there is no trade then anyway)
	local far = not inCombat() and type(CheckInteractDistance) == "function" and W.Plain(call(CheckInteractDistance, unit, 2)) == false
	return far and "far" or "pay", name, unit -- (the game does not say: the click finds out)
end
-- the page looks again while it waits: the two stand near each other now, or do not any more
function Mod.PayMoved(out)
	local rv = rideView()
	if not (rv and out.pay and out.pay.asks and rv.id == out.id) then return false end
	local way, name = payWay(rv)
	return way ~= out.pay.way or name ~= out.pay.who
end

-- What there is to pay, and the choice of a tip. The sum is worked out once, by UI.PayTotal: the page, its big sentence and the
-- strip under the trade window all say this one.
local function payInto(out, rv, trade, okPartner, food)
	local p, raw = part(out, "pay"), rv.raw
	local total, due, guild = PayMod.Total(rv), rv.price or 0, UI.GuildRide(rv)
	local baller = UI.BallerOn(rv) == true
	local tip = (due > 0 and UI.TipFor(due) or 0) + (baller and W.BallerTipFor(rv) or 0)
	local to = rv.payto and rv.payto ~= rv.short and " · " .. W.Lf("Pay %s", rv.payto) or "" -- (the sum stands beside the driver's name)
	p.total, p.to = total, rv.payto or rv.short
	-- (the driver's row shows it, where the price stood until now)
	local d = out.driver
	d.service = d.crew and d.service or nil -- (the line under the title says who summoned, and the page has enough to read)
	d.price, d.note, d.big, d.tone = total > 0 and money(total) or W.L["Nothing to pay"], total > 0 and not food and W.L["to pay now"] or nil, total > 0, total > 0 and "fare" or "good"
	local paid = N(raw.paidSoFar) or 0
	if guild then
		-- (with nothing to trade the words stand under "Nothing to pay": no one to pay; a tip names who takes it)
		if tip <= 0 then d.note = W.L["On the house (guild)"] else p.line = W.L["On the house (guild)"] .. " + " .. W.Lf("%s tip", money(tip)) .. to end
	elseif tip > 0 or paid > 0 or to ~= "" then -- (the bare fare, paid to the driver: the row above says it all)
		p.line = ((paid > 0 and paid < due) and W.Lf("%s left of %s", money(due - paid), money(due)) or W.Lf("%s fare", money(due)))
			.. (tip > 0 and " + " .. W.Lf("%s tip", money(tip)) or "") .. to
	end
	local over = raw.paid or raw.unpaid
	p.flight = not over and W.Advanced() and UI.FlightLine(rv, nil, nil, true) or nil -- (its sums in gold letters)
	p.typed = trade and okPartner == true and total > 0 and total or nil -- (the game may name the partner a moment late: nothing to type until then)
	p.open = not over and due > 0 and paid < due -- (the fare itself is not paid)
	p.asks = not over and not trade and not food and total > 0
	if p.asks then p.way, p.who = payWay(rv) end
	p.tips = {}
	if not over and due > 0 then
		local pct, all = UI.TipPct(), opened.tips == rv.id
		local own = pct ~= 0 and pct ~= 10 and pct ~= 20
		local function add(label, n)
			local c = click(rv, "tip")
			c.pct = n
			p.tips[#p.tips + 1] = { label = label, foot = not all and n > 0 and "+" .. money(UI.TipFor(due, n)) or nil, pct = n, on = n == pct and not baller, act = "tip", arg = c,
				tipTitle = n == 0 and W.L["No tip"] or W.Lf("%d%% tip", n),
				tip = n == 0 and W.L["Pay the fare only. You can always tip next time."]
					or W.Lf("Add %d%% for your Warlock, rounded up to whole silver. Wuber remembers your choice.", n) }
		end
		p.custom = all
		for _, n in ipairs(all and UI.TIP_STOPS or UI.TIP_QUICK) do add(n == 0 and (all and W.L["None"] or W.L["No tip"]) or n .. "%", n) end
		if not all and (own or W.Advanced()) then
			p.tips[#p.tips + 1] = { label = own and pct .. "%" or W.L["Custom"], foot = own and "+" .. money(UI.TipFor(due, pct)) or nil, on = own and not baller, act = "tips",
				arg = click(rv, "tips"), tipTitle = W.L["Custom tip"], tip = W.L["Pick any tip from 0 to 100%, rounded up to whole silver. Wuber remembers your choice."] }
		end
	end
	if not over and not p.custom and (due > 0 or guild) then
		local hour = raw.wuberHour == true or rv.wuberHour == true
		-- (3.0.0) it names what it adds, and the first click only asks: nobody takes real gold on top for the way to pay
		local asks = not baller and opened.baller == rv.id
		local act = (baller or asks) and "baller" or "askBaller"
		p.baller = { label = asks and W.Lf("Tip %s on top?", money(hour and W.BALLER_HOUR_TIP or W.BALLER_TIP)) or W.L["BALLER MODE"], asks = asks,
			on = baller, hour = hour, lit = hour and not baller and not asks and W.WuberHourWindow() == "active", act = act, arg = click(rv, act),
			was = hour and money(W.BALLER_TIP) or nil, now = (hour and "" or "+") .. money(hour and W.BALLER_HOUR_TIP or W.BALLER_TIP),
			quiet = p.way ~= "pay", -- (3.0.0: it stands out only beside the gold Pay button, never where the page's own step is a sentence)
			tip = hour and W.L["WUBER HOUR half-price BALLER MODE: add a flat +2g 50s tip to your trade and earn the Silver Badge, Gold Aviator Shades, and 3 GLOW UP bars. Press again to undo before trading."] -- Tooltip
				or W.L["Add a flat +5g tip to your trade and earn the Silver Badge and Gold Aviator Shades. Press again to undo before trading."] }
		p.baller.arg.on = baller
		local sign, up = UI.GlowSignState(rv)
		if sign then p.sign = { state = sign, up = up } end
	end
end

-- The page's one big button, or, without an act, the sentence that stands in its place.
local function mainInto(out, rv, stranger)
	local m, st, pay = part(out, "main"), stageOf(rv), out.pay
	m.tip, m.style = W.L["Wuber follows each step for you."], "ghost"
	if rv.rank < RIDE_RANK.ingroup and elsewhere(rv) then -- (3.0.0) no invite can reach them: the big button is the one that helps
		m.label, m.act, m.style, m.tip = W.L["Leave group"], "leave", "primary", W.L["Leave your group so the driver can invite you."]
	elseif st == "requesting" then
		m.icon, m.label = "arc", W.Lf("Asking %s...", rv.short)
	elseif rv.portalUp then
		if took and took.id == rv.id and now() < took.untilAt then m.icon, m.label = "arc", W.L["On the way"] return end
		m.label, m.act, m.style, m.tip = W.L["Accept summon"], "summon", "primary", W.L["Accepts the summon: you're on your way."]
		if out.note and out.note.kind == "map" then m.style = "ghost" end -- (3.0.0: the summoner is not where the ride goes. It still accepts)
	elseif st == "invited" and invitePending(rv) then
		m.label, m.act, m.style, m.tip = W.L["Accept invite"], "invite", "primary", W.L["Joins the driver's group so they can summon you."]
	elseif out.stall and (out.stall.key or out.stall.soon) then -- (4.2.1) an offer beside the wait: not in the gold of a step that is to be taken
		m.label, m.act, m.style = W.L["Try another driver"], "another", "dark"
		m.tip = W.L["Cancels this ride and shows the next driver to the same place. Nothing to pay."]
			.. (out.stall.grouped and " " .. W.L["Leaves the driver's group for you."] or "")
	elseif out.stall then -- (4.2.1) nobody else goes there: the bell, as on the page of a place that no driver is open to
		local on = UI.IsWatching(rv.dest) == true
		m.label, m.act, m.style, m.icon = on and W.L["We'll tell you when one's online"] or W.L["Tell me when a driver opens"], "bell", "dark", on and "check" or "bell"
		m.tip = Booking.bellTip({ place = rv.dest })
	elseif pay and pay.typed then
		local left = PayMod.ClickLeft(pay.typed)
		m.label = left or W.Lf("Type %s, click Trade", money(pay.typed))
		m.tip = (left and "" or W.L["When the trade opens, type this much in the trade window's money box yourself and click Trade. "]) .. W.L["The game only lets you put gold in a trade."]
	elseif pay and UI.GuildRide(rv) and pay.total <= 0 then
		m.label = W.L["Nothing to pay"]
	elseif pay and pay.way == "pay" then
		m.label, m.act, m.style = W.Lf("Pay %s %s", pay.who, money(pay.total)), "openTrade", "primary"
		m.tip = W.Lf("Opens a trade with %s. You type %s there yourself, then click Trade.", pay.who, money(pay.total))
	elseif pay and pay.way == "far" then
		m.label, m.tip = W.Lf("Go to %s to pay", pay.who), W.Lf("Too far away for a trade. Walk up to %s.", pay.who)
	else
		m.icon = "arc"
		if pay then m.label = W.Lf("Waiting for %s to trade", pay.to)
		elseif st == "invited" and not inviteLost(rv) then m.label = W.Lf("Joining %s's group...", rv.short)
		elseif st == "accepted" or st == "invited" then m.label = W.L["Waiting for the invite"]
		elseif st == "ingroup" then m.label = W.L["Waiting for the portal"]
		elseif st == "summoning" then
			-- (the line under the title says that the driver finishes; the driver's own word that it was sent stands here, until no summon came)
			m.label = W.Advanced() and rv.finishing and not rv.unheard and ritualOf(rv) == "s" and UI.RitualText(rv) or W.L["Summon on its way"]
		else m.label = W.L["On the way"] end
	end
	if m.act then m.arg = click(rv, m.act) end
end

-- the other buttons
local function buttonsInto(out, rv, landed)
	local raw = rv.raw
	-- (3.0.0) Not while the game's summon box is up: taken there after a cancel, the summon would end with no pay page and a fare owed. Decline
	-- in the box ends the ride on both sides. With the summoner in the wrong place it stays: that ride is not to be taken.
	if cancellable(rv) and (not rv.portalUp or out.note and out.note.kind == "map") then
		local c = part(out, "cancel")
		if rv.state == "requesting" then
			c.label, c.tip, c.style = W.L["Cancel request"], W.L["Take back your request. Nothing to pay."], "ghost"
		else
			-- (AU24-17, as AUD-190) once part or all of the fare is paid, "Nothing to pay" would be wrong
			local gone = (N(raw.paid) or 0) > 0 or (N(raw.paidSoFar) or 0) > 0
			c.label, c.tip = W.L["Cancel ride"], gone and W.L["Stop this ride before the summon. You have already paid some or all of the fare."]
				or W.L["Stop this ride before the summon. Nothing to pay."]
			c.style = out.note and out.note.kind == "map" and "dark" or "ghost"
		end
	else
		out.cancel = nil
	end
	-- after arriving (no trade came, or paid another way): end the ride here. With the fare open the first click only asks.
	local open = out.pay and out.pay.open
	if open and opened.unpaid == rv.id then
		out.finish = { label = W.Lf("End without paying %s?", rv.payto or rv.short), act = "endRide", arg = click(rv, "endRide"),
			tip = W.Lf("%s has not had the fare. Click again only if you paid another way or the driver waived it.", rv.payto or rv.short) }
		return
	end
	out.finish = landed and { label = W.L["End ride"], act = open and "askEnd" or "endRide", arg = click(rv, open and "askEnd" or "endRide"),
		tip = W.L["Finish this ride without paying through Wuber, e.g. if you already paid or the driver waived it."] } or nil
	out.back = rv.state ~= "requesting" and { label = W.L["Back"], act = "back", tip = W.L["Back to the list of drivers."] } or nil
end

function Mod.Data(_, out)
	out = out or {}
	local rv = rideView()
	if not rv then
		for k in pairs(out) do out[k] = nil end
		return out
	end
	local landed = rv.state == "arrived" or rv.state == "paying"
	local trade = landed and tradeOpen()
	-- (HUNT-82: a free ride has no price to type, but a stranger's trade is still warned about)
	local okPartner, partner
	if trade then okPartner, partner = UI.TradePartnerOK(rv) end
	local food = okPartner == false and PayMod.FoodTrade(partner) ~= nil -- (not this ride's trade: the fare is not to be typed now)
	if food then trade = false end
	local stranger = trade and okPartner == false
	if opened.tips ~= rv.id or not landed then opened.tips = nil end
	if opened.baller ~= rv.id or not landed or UI.BallerOn(rv) == true then opened.baller = nil end
	if opened.unpaid ~= rv.id or not landed or trade and not opened.trade then opened.unpaid = nil end -- (a trade that opens answers it)
	opened.trade = trade
	if not rv.portalUp then took = nil end -- (a newer summon has its button at once)
	out.id, out.step, out.at, out.steps = rv.id, rv.state == "requesting" and "finding" or rv.state, rv.portalUp and 4 or STEP_AT[stageOf(rv)] or 1, STEPS
	-- (before the summon the route starts where the rider stands, and follows; landed, where they were when they asked)
	local from = S(rv.raw.from) or S(rv.raw.fromZone)
	out.from, out.to = landed and from and not W.SamePlace(from, rv.dest) and from or nil, rv.dest
	stallInto(out, rv) -- (4.2.1: before the words and the button, which go by it)
	wordsInto(out, rv)
	out.tries, out.late = nil, nil
	local bs = rv.state == "requesting" and booking()
	if bs then triesInto(out, bs) end
	driverInto(out, rv)
	portalInto(out, rv)
	queueInto(out, rv)
	waitInto(out, rv)
	noteInto(out, rv, stranger)
	-- "Passphrase: Violet Otter" in the driver's group, only when the driver shows it, and under it what it is for (3.0.0: on the page itself)
	local words = rv.rank >= RIDE_RANK.ingroup and not landed and rv.raw.showPass == true and S(call(W.Passphrase, rv.id, W.myKey)) or nil
	out.pass = words and W.Lf("Passphrase: %s", words) .. "\n" .. W.L["Your driver sees the same words."] or nil
	if landed then payInto(out, rv, trade, okPartner, food) else out.pay = nil end
	mainInto(out, rv, stranger)
	buttonsInto(out, rv, landed)
	-- the arrival share, once a ride, never beside a stranger's trade
	out.share = W.Advanced() and landed and not stranger and not (ui.flexShared and ui.flexShared[rv.id]) and UI.FlexText(rv) or nil
	return out
end

-- only what a clock moves: the place in the line and the time a driver has to answer
function Mod.Ticking(out)
	local rv = rideView()
	if not rv or rv.id ~= out.id then return false end
	queueInto(out, rv)
	waitInto(out, rv, true)
	return true
end

-- [acts]
local ASKS = 10
local function asked(which, id)
	opened.unpaid, opened.baller, opened.asks = nil, nil, opened.asks + 1 -- (one question at a time)
	opened[which] = id
	local mine = opened.asks
	if id then
		W.After(ASKS, function()
			if opened.asks ~= mine then return end
			opened[which] = nil
			UI.Refresh(true)
		end)
	end
	UI.Refresh(true)
end

-- Is the ride still the one the button was drawn for, and may it still be done? (arg nil: UI.DoAction, asked by code)
local function still(arg, may)
	if arg == nil then return true end
	local rv = rideView()
	if rv and rv.id == arg.id and may(rv) then return true end
	UI.Refresh(true)
	return false
end
local function hasLanded(rv) return rv.state == "arrived" or rv.state == "paying" end

local function hidePopup(which, flag)
	if type(StaticPopup_FindVisible) == "function" then
		local dialog = call(StaticPopup_FindVisible, which)
		if type(dialog) == "table" and flag then dialog[flag] = 1 end
	end
	if type(StaticPopup_Hide) == "function" then pcall(StaticPopup_Hide, which) end
end

-- one line about this ride went to the group: once is enough
function Mod.shared(id)
	if id then
		ui.flexShared = ui.flexShared or {}
		ui.flexShared[id] = true
	end
	UI.Refresh(true)
end

Mod.Acts = {
	summon = function(arg)
		if not still(arg, function(rv) return rv.portalUp end) then return false, "changed" end
		if inCombat() then
			UI.Toast(W.L["Leave combat first"], "warn")
			return false, "fight"
		end
		if type(W.AcceptSummon) == "function" then
			local ok, line = call(W.AcceptSummon)
			if not ok then UI.Toast(S(line) or W.L["Click Accept on the summon window"], "warn")
			elseif W.ride then
				took = { id = arg and arg.id or W.Plain(W.ride.id), untilAt = now() + TAKES }
				W.After(TAKES + 0.1, function() UI.Refresh(true) end)
			end
		else
			local fn = type(C_SummonInfo) == "table" and C_SummonInfo.ConfirmSummon
			if type(fn) == "function" and pcall(fn) then
				if W.ride then W.ride.summonNoName = nil end
				hidePopup("CONFIRM_SUMMON")
			else
				UI.Toast(W.L["Click Accept on the summon window"], "warn")
			end
		end
		UI.Refresh(true)
		return true
	end,
	invite = function(arg)
		if not still(arg, function(rv) return rv.state == "invited" end) then return false, "changed" end
		if type(W.AcceptInvite) == "function" then
			local ok, line = call(W.AcceptInvite)
			if not ok then UI.Toast(S(line) or W.L["Click Accept on the invite window"], "warn") end
		elseif type(AcceptGroup) == "function" and pcall(AcceptGroup) then
			-- hiding the popup without this flag would decline the invite
			hidePopup("PARTY_INVITE", "inviteAccepted")
			W.After(0.2, function() hidePopup("PARTY_INVITE", "inviteAccepted") end)
		else
			UI.Toast(W.L["Click Accept on the invite window"], "warn")
		end
		UI.Refresh(true)
		return true
	end,
	leave = function(arg)
		if not still(arg, elsewhere) then return false, "changed" end
		Booking.leaveGroup()
		UI.Refresh(true)
		return true
	end,
	-- (4.2.1) "Try another driver", out of a wait that leads nowhere: one click cancels this ride, leaves the driver's group and opens the page of the
	-- next driver to the same place (or the place itself, while no driver there is known yet). Nobody is asked before the player's click on that page.
	-- The wait is looked at once more: when the invite or the summon has just come, the click does nothing.
	another = function(arg)
		local rv, s = rideView(), {}
		if rv then stallInto(s, rv) end
		local stall = s.stall
		if not (stall and (stall.key or stall.soon) and (arg == nil or rv.id == arg.id)) then
			UI.Refresh(true)
			return false, "changed"
		end
		if inCombat() then
			UI.Toast(W.L["Leave combat first"], "warn")
			return false, "fight"
		end
		if call(W.CancelRide) ~= true then
			UI.Refresh(true)
			return false, "changed"
		end
		if stall.grouped then Booking.leaveGroup() end
		local dest = rv.dest
		UI.Dismiss(true) -- (the ride that is over: no page says goodbye to it)
		if not stall.key then
			UI.Show("place", dest)
			return true
		end
		local Cards, d = W.Mod("UI.Rider.Cards"), UI.Driver(stall.key)
		local ok, why = Cards.Acts.open(d and Cards.Shown(nil, d) or { key = stall.key })
		if ok and UI.state.screen == "confirm" then Cards.ReadFirst("moved") end -- (Request lies where this button was: the second press of a double-click asks nobody)
		return ok, why
	end,
	-- (4.2.1) nobody else goes there: a note when a driver opens, on and off. The ride goes on
	bell = function(arg)
		if not still(arg, function(rv) return rv.rank < RIDE_RANK.arrived end) then return false, "changed" end
		local rv = rideView()
		if not rv then return false, "changed" end
		UI.ToggleWatch(rv.dest)
		UI.Refresh(true)
		return true
	end,
	-- a tip in percent; Wuber keeps it for later rides
	tip = function(arg)
		if not still(arg, hasLanded) then return false, "changed" end
		opened.tips = nil
		return UI.SetTipPct(arg.pct)
	end,
	-- every tip there is, or the short choice again
	tips = function(arg)
		if not still(arg, hasLanded) then return false, "changed" end
		opened.tips = opened.tips ~= arg.id and arg.id or nil
		UI.Refresh(true)
		return true
	end,
	askBaller = function(arg)
		if not still(arg, hasLanded) then return false, "changed" end
		asked("baller", arg and arg.id or nil)
		return true
	end,
	-- (2.8.1) the flat tip of five gold, for this ride only: the driver hears it at once
	baller = function(arg)
		if not still(arg, hasLanded) then return false, "changed" end
		-- (3.0.0: the second click of a double-click finds the button as it was. What is off is never put on by a click that took it off)
		if arg and arg.on ~= nil and arg.on ~= UI.BallerOn() then
			UI.Refresh(true)
			return false, "changed"
		end
		opened.baller = nil
		return UI.ToggleBaller()
	end,
	-- the trade with who takes the fare. The game lets nobody else put the gold in: the rider types it (the page says how much)
	openTrade = function(arg)
		if not still(arg, function(rv) return hasLanded(rv) and not tradeOpen() end) then return false, "changed" end
		if inCombat() then
			UI.Toast(W.L["Leave combat first"], "warn")
			return false, "fight"
		end
		opened.unpaid = nil
		local way, name, unit = payWay(rideView())
		local ok = way == "pay" and W.Try("trade-open", InitiateTrade, unit)
		UI.Refresh(true)
		if not ok then return false, way == "far" and "far" or "gone" end
		return true, name
	end,
	-- the fare is open: asked once before the ride ends without it
	askEnd = function(arg)
		if not still(arg, hasLanded) then return false, "changed" end
		asked("unpaid", arg and arg.id or nil)
		return true
	end,
	endRide = function(arg)
		if not still(arg, hasLanded) then return false, "changed" end
		call(W.EndRide, "rider")
		return true
	end,
	back = function()
		UI.Show("home") -- (the ride carries on)
		return true
	end,
	-- where to put the gold and what to type (UI.DoAction only: the page says it by itself)
	pay = function()
		if inCombat() then
			UI.Toast(W.L["Leave combat first"], "warn")
			return false, "fight"
		end
		local ok, line = call(W.PayFare)
		if ok then
			local total = UI.PayTotal(rideView())
			if total > 0 then line = PayMod.ClickLeft(total) or W.FareSteps(total) end
			if S(line) then UI.Toast(line, "found") end
		else
			UI.Toast(S(line) or W.L["Put the fare in the trade window and click Trade"], "warn")
		end
		UI.Refresh(true)
		return true
	end,
}
-- [draw]
-- portal, least: how wide the portal is with room to spare, and on a full page (it gives way first). route: the most the route takes
-- between Back and the window's x. step: the marks of the five steps. disc: the driver's.
local SIZE = { baller = 34, portal = 220, least = 78, route = 248, step = 22, disc = 38, gap = 12, crown = 18, share = 118 }
local CLEAR = 8 -- the page starts this much inside the header row, whose words are lower than it is
-- The portal's light on the window's glass (UI.Halo) gets weaker in a straight line from its middle to its edge. Words beside it read
-- when they are this far from the middle (tests/v3_foundation/glass_table_test.lua); nearer ones get as much less light of it.
local LIGHT = { edge = 220, words = 100, band = 170 }
local lightOf -- the page whose portal lights the glass now

local function width(fs) return fs:IsShown() and T.FitWidth(fs, fs.wuberText or "") or 0 end

-- A click belongs to what the player could read when they clicked. Nobody reads faster than this, so for so long after a change a click
-- does nothing and says so: on the big button after its job changed, and on every button of the pay page after it came up (it does so by
-- itself at the landing, under a mouse that was somewhere else) or after its keys changed places.
local UNREAD = 0.5
-- the acts of the page, behind that wait: ready() -> the time from which a click counts
local function behind(ready)
	return { Acts = setmetatable({}, { __index = function(_, name)
		local act = Mod.Acts[name]
		return act and function(arg)
			if now() < ready() then
				UI.Toast(W.L["One moment - click again"], "info")
				return false, "early"
			end
			return act(arg)
		end
	end }) }
end

-- The header row: where the ride goes. On Riding it stands in the middle between Back and the window's x, on Finding at the left.
local function buildHead(f, back)
	local h = CreateFrame("Frame", nil, f)
	h:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	h:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	h.route = Booking.RouteHeader(h, back and SIZE.route or INNER)
	h.route:SetBare(true)
	if back then
		h.back = T.RoundButton(h, "back", 32, "card") -- (as large as the window's x across from it)
		h.back:SetPoint("CENTER", h, "TOPLEFT", 32, -UI.HEAD_H / 2)
	end
	if not back then h.route:SetPoint("TOPLEFT", h, "TOPLEFT", T.Look("pad.page"), -14) end -- (so it stops before the buttons at the right)
	h:SetHeight(UI.HEAD_H - CLEAR) -- (a page without a route keeps the row for its buttons)
	function h.Lay(self, to, from)
		local route = self.route
		if from then route:Set(from, to) else route:Update(to) end
		local high = route:GetHeight()
		local top = math.max(6, (UI.HEAD_H - high) / 2)
		if back then T.PlaceOnce(route, "TOP", self, "TOP", 0, -top) else T.PlaceOnce(route, "TOPLEFT", self, "TOPLEFT", T.Look("pad.page"), -top) end
		self:SetHeight(math.max(UI.HEAD_H, high + top + 4) - CLEAR)
	end
	return h
end

-- What both pages are made of: the header row, a column with the portal, the big words and the line under them, and a pinned foot.
local function buildPage(body, back, dots)
	local s = { frame = CreateFrame("Frame", nil, body) }
	local f = s.frame
	f:SetAllPoints(body)
	f:Hide()
	s.head, s.least = buildHead(f, back), SIZE.least
	s.route, s.back = s.head.route, s.head.back
	local view = CreateFrame("Frame", nil, f)
	view:SetPoint("TOPLEFT", s.head, "BOTTOMLEFT", 0, 0)
	view:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	local c = W.Mod("UI.Rider.Trips").Scrolling(view, { foot = true, cue = true })
	s.column, s.spot = c, CreateFrame("Frame", nil, c.body)
	s.spot:SetHeight(SIZE.portal)
	c:Add(s.spot)
	s.portal = W.FX.Portal(s.spot, SIZE.portal, { ring = true, dots = dots })
	if s.portal then s.portal:SetPoint("CENTER", s.spot, "CENTER", 0, 0) end
	s.title = c:Add(T.Text(c.body, "display", "white", "CENTER", "bold"), { gap = "gap.usual" })
	s.sub = c:Add(T.Text(c.body, "body", "quiet", "CENTER", "regular"), { gap = "gap.small" })
	for _, part in ipairs({ s.spot, s.title, s.sub }) do c.soft[#c.soft + 1] = part end
	local soften = c.onScroll
	function c.onScroll()
		soften()
		s.light()
	end
	-- A portal nobody can see stands still. The glass is lit where the portal stands, and the dark layer behind words steps back there: from the row over the portal to the
	-- words under it, and never further than the part of the page that scrolls, as the header's words stay where they are.
	function s.light()
		if not f:IsVisible() then return end
		if not s.portal or not c:InView(s.spot) then
			if s.portal then s.portal:Stop() end
			lightOf = nil
			UI.Halo()
			return
		end
		s.portal:Play()
		local win, spot, body = UI.state.win, s.spot, c.scroll or c
		local zero, high = N(win:GetTop()) or 0, spot:GetHeight()
		local top = zero - (N(spot:GetTop()) or 0)
		local from, to = math.max(top, zero - (N(body:GetTop()) or 0)), math.min(top + high, zero - (N(body:GetBottom()) or 0))
		local y = top + high / 2
		local near = clamp(math.min(y - from, to - y), 0, LIGHT.words)
		-- (in a light theme a low gap in the layer would be a grey band across the page: a small portal goes without)
		if high < LIGHT.band and T.IsLight() then from, to = nil, nil end
		lightOf = s
		UI.Halo((N(spot:GetLeft()) or 0) + spot:GetWidth() / 2 - (N(win:GetLeft()) or 0), y,
			(LIGHT.edge - LIGHT.words) / (LIGHT.edge - near), from, to)
	end
	f:HookScript("OnShow", function() s.light() end)
	f:HookScript("OnHide", function()
		if lightOf == s then
			lightOf = nil
			UI.Halo()
		end
	end)
	-- The big words and the line under them (the step of five is the five marks alone): what needs two lines breaks where it reads well,
	-- and no word stands alone on the second. -> true: they stand otherwise than before
	function s.Say()
		local was, below = s.title.wuberText, s.sub.wuberText
		s.title:SetText(PayMod.TwoLines(s.title, s.data.title or "", N(s.title:GetWidth()) or 0))
		s.sub:SetText(PayMod.TwoLines(s.sub, s.data.line or "", N(s.sub:GetWidth()) or 0))
		s.said = true
		return s.title.wuberText ~= was or s.sub.wuberText ~= below
	end
	-- the column is laid out; what is too tall for the page, the portal gives
	function s.Lay()
		c:Layout()
		if s.said and s.Say() then c:Layout() end -- (the first time the page shows its width is known only now)
		local room, high = N(c:GetHeight()) or 0, s.spot:GetHeight()
		if room < 1 then return end
		-- too tall even with the least portal: before a tip scrolls away the five marks go (all are lit by then), then the line about flying
		if s.data.pay then
			for _, part in ipairs({ s.steps, s.flight }) do
				if part:IsShown() and c.full - high + SIZE.least > room then
					part:Hide()
					c:Layout()
				end
			end
		end
		-- (a portal that is hidden takes no room and has none to give: a page without one would be laid out again at every redraw)
		local want = s.spot:IsShown() and math.floor(clamp(high + room - c.full, SIZE.least, SIZE.portal)) or high
		if want ~= high then
			s.spot:SetHeight(want)
			if s.portal then s.portal:SetSize(want, want) end
			c:Layout()
		end
		c:Soften()
		s.light()
	end
	s.data = {}
	return s
end

-- Who drives and what it costs: the driver's disc, two lines beside it and two at the right edge. Words wrap, a sum never does.
local function buildDriver(parent)
	local r = CreateFrame("Frame", nil, parent)
	-- (the row of Wuber's maker lies on a gold card, as wide as the page's other cards, its words inside)
	r.ground = CreateFrame("Frame", nil, r)
	r.ground:SetAllPoints(r)
	r.ground:Hide()
	local face = CreateFrame("Frame", nil, r)
	face:SetFrameLevel(r.ground:GetFrameLevel() + 2)
	r.face = face
	r.disc = T.Circle(face, SIZE.disc, "accent", "ARTWORK")
	r.disc:SetPoint("LEFT", face, "LEFT", 0, 0)
	r.glyph = T.Icon(face, "wheel", 24, "ink", "OVERLAY")
	r.glyph:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.name, r.service = T.Text(face, "heading", "white", "LEFT", "bold"), T.Text(face, "sub", "quiet", "LEFT", "regular")
	r.price, r.note = T.Text(face, "title", "fare", "RIGHT", "bold"), T.Text(face, "sub", "quiet", "RIGHT", "regular")
	r.big = T.Text(face, "display", "fare", "RIGHT", "bold")
	function r.Fit(self, wide)
		local x = SIZE.disc + SIZE.gap
		local side, air = 0, 0
		if self.ground:IsShown() then side, air = SIZE.gap, 8 end
		local w = wide - 2 * side
		T.PlaceOnce(face, "TOPLEFT", self, "TOPLEFT", side, -air)
		-- (the name keeps its one line when the note under the sum can do with two, and always its longest word)
		local name, least = FlowMod.Need(self.name)
		local room, note = w - x - SIZE.gap, width(self.note)
		local large = self.large
		-- (a long sum beside a long name: a size smaller. The big one may be hidden since the last time: it is measured all the same, or the
		-- row would change its mind, and its height, at every redraw)
		if large and T.FitWidth(self.big, self.big.wuberText or "") > room - least - 6 then
			large = false
			self.price:SetText(self.big:GetText())
		end
		self.big:SetShown(large)
		self.price:SetShown(not large)
		local sum = large and self.big or self.price
		local over = least > room - width(sum) -- (no room beside the sum for the name's longest word: the name has the first line for itself)
		if not over then note = math.min(note, room - (room - name < note * 0.6 and least or name)) end
		local right = math.min(w * 0.55, math.max(width(sum), note))
		local left = math.max(1, w - x - (right > 0 and right + SIZE.gap or 0))
		right = math.max(1, right)
		local a1, a2 = T.FitPart(self.name, over and w - x or left), (self.service:GetText() or "") ~= "" and T.FitPart(self.service, left) or -2 -- (none: no gap for it either)
		local b1, b2 = T.FitPart(sum, right), Booking.Evenly(self.note, right)
		local h = math.max(SIZE.disc, a1 + 2 + a2, (over and a1 + 2 or 0) + b1 + 2 + b2)
		local y1, y2 = over and 0 or -(h - a1 - 2 - a2) / 2, over and -a1 - 2 or -(h - b1 - 2 - b2) / 2
		if not over and math.abs(a2 - b2) < 1 then -- (the two small ones stand on one line: the less tall side comes down to the other)
			if a1 > b1 then y2 = y1 - a1 + b1 else y1 = y2 - b1 + a1 end
		end
		T.PlaceOnce(self.name, "TOPLEFT", face, "TOPLEFT", x, y1)
		T.PlaceOnce(self.service, "TOPLEFT", face, "TOPLEFT", x, y1 - a1 - 2)
		T.PlaceOnce(sum, "TOPRIGHT", face, "TOPRIGHT", 0, y2)
		T.PlaceOnce(self.note, "TOPRIGHT", face, "TOPRIGHT", 0, y2 - b1 - 2)
		face:SetSize(w, h)
		self:SetSize(wide, h + 2 * air)
		return h + 2 * air
	end
	return r
end
local DRIVER_FIELDS = { "name", "service", "key", "crown", "price", "note", "tone", "big" }
local function paintDriver(r, d)
	if not T.Changed(r, d, DRIVER_FIELDS) then return end
	r.name:SetText(d.name or "")
	r.service:SetText(d.service or "")
	r.large = d.big == true
	r.big:SetText(d.big and d.price or "") -- (Fit shows one of the two)
	r.price:SetText(not d.big and d.price or "")
	-- (words are as big as the name beside them, a sum is bigger)
	if d.tone == "good" then T.SetFont(r.price, "heading", "bold") else T.SetFont(r.price, "title", "bold") end
	r.big:SetTextColor(T.RGB(d.tone))
	r.price:SetTextColor(T.RGB(d.tone))
	r.note:SetText(d.note or "")
	-- the crown of Wuber's maker, on the disc
	r.crowns = r.crowns or {}
	if d.crown and not r.crowns[d.crown] then
		r.crowns[d.crown] = T.Crown(r.face, SIZE.crown, d.key)
		r.crowns[d.crown]:SetPoint("CENTER", r.disc, "TOP", 0, -3)
	end
	for which, crown in pairs(r.crowns) do crown:SetShown(which == d.crown) end
	r.ground:SetShown(d.crown ~= nil)
	if d.crown then T.Surface(r.ground, "founder") end
	r.name:SetTextColor(T.RGB("white"))
	r.service:SetTextColor(T.RGB("quiet"))
	r.disc:SetVertexColor(T.RGB(d.crown and "goldDeep" or "accent"))
end

-- the five steps as short marks: the ones done, this one, the ones to come
local function buildSteps(parent, data)
	local row = CreateFrame("Frame", nil, parent)
	local gap = 5
	row:SetHeight(3)
	for i = 1, #STEPS do
		local m = CreateFrame("Frame", nil, row)
		m:SetSize(SIZE.step, 3)
		m:SetPoint("CENTER", row, "CENTER", (i - (#STEPS + 1) / 2) * (SIZE.step + gap), 0)
		m.fill = T.PillFill(m, "line", 3, "ARTWORK")
		row[i] = m
	end
	-- (three units are too few for a mouse)
	row:EnableMouse(true)
	row:SetHitRectInsets(0, 0, -8, -8)
	T.Tip(row, function() return data.at and W.Lf("%s of %s", data.at, #data.steps) end, function() return data.at and data.steps[data.at] end)
	return row
end
local function paintSteps(row, at)
	if row.at == at then return end
	row.at = at
	for i, m in ipairs(row) do m.fill:SetColor(i <= at and "accent" or "line") end
end

-- the clickers: how many have clicked the portal, in words and as the portal's own dots
local function buildTaps(parent, portal)
	local r = CreateFrame("Frame", nil, parent)
	r.label, r.count = T.Text(r, "body", "white", "LEFT", "bold"), T.Text(r, "sub", "quiet", "RIGHT", "regular")
	r.dots = portal and portal.dotRow
	if r.dots then
		r.dots:SetParent(r)
		r.dots:ClearAllPoints()
		r.dots:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	end
	function r.Fit(self, w)
		local at = self.dots and self.dots:GetWidth() + SIZE.gap or 0
		local right = width(self.count)
		local h = math.max(12, T.FitPart(self.label, math.max(1, w - at - right - SIZE.gap)))
		T.FitPart(self.count, math.max(1, right))
		T.PlaceOnce(self.label, "LEFT", self, "LEFT", 0, 0)
		T.PlaceOnce(self.count, "RIGHT", self, "RIGHT", -at, 0)
		self:SetSize(w, h)
		return h
	end
	r:EnableMouse(true)
	T.Tip(r, W.L["The summon, live"], W.L["How the summon is going: first the Warlock, then each clicker's click."])
	r:Hide()
	return r
end

-- The rider steps out of the portal at the landing (effects on Full, never in a fight): the game's own picture of the character
local function showRider(s, on)
	on = on and s.portal ~= nil and T.MayMove(s.frame) == "full"
	local m = s.rider
	if on and not m then
		local ok, made = pcall(CreateFrame, "PlayerModel", nil, s.spot)
		if not ok then return end
		m = made
		m:EnableMouse(false)
		m:SetPoint("TOP", s.portal, "TOP", 0, -4)
		m:SetPoint("BOTTOM", s.portal, "BOTTOM", 0, 2)
		m:SetFrameLevel(s.portal:GetFrameLevel() + 6)
		s.rider = m
	end
	if m and on then m:SetWidth(s.portal:GetWidth() * 0.9) end
	if m and on ~= (s.riderOn or false) then
		s.riderOn = on
		m:SetShown(on)
		if on then
			T.Try(m, "SetUnit", "player")
			T.Try(m, "SetPortraitZoom", 0)
			T.Try(m, "SetCamDistanceScale", 1.05)
			T.Try(m, "SetRotation", 0.35)
			T.Try(m, "SetAnimation", 67) -- (a wave; it stands still after it)
		end
	end
	if s.portal then s.portal:Set({ dim = on and 0.45 or 0 }) end
end

-- One tip to choose: its share of the fare, and under it what that is in gold
local KEY = {
	words = function(b, words, foot)
		b.top:SetText(words)
		b.foot:SetText(foot)
		b.foot:SetShown(foot ~= "")
	end,
}
local function buildKey(parent)
	local b = CreateFrame("Button", nil, parent)
	b.wuberTipBeside = ui.win -- (beside the window: beside the key it would lie over the sum, the other keys and what Wuber waits for)
	b.surface = T.Surface(b, "plain")
	b.top, b.foot = T.Text(b, "body", "white", "CENTER", "medium"), T.Text(b, "caption", "quiet", "CENTER", "regular")
	function b.Fit(self, w)
		-- (one word stays whole, in Chinese too, where the game may break it anywhere: a size smaller where it is too wide)
		local words = self.top.wuberText or ""
		if self.sized ~= words or self.sizedW ~= w then
			if self.small then T.SetFont(self.top, "body", "medium") end
			self.sized, self.sizedW, self.small = words, w, not words:find(" ", 1, true) and width(self.top) > w - 8
			if self.small then T.SetFont(self.top, "sub", "medium") end
		end
		local a = T.FitPart(self.top, w - 8)
		local foot = self.foot:IsShown() and T.FitPart(self.foot, w - 4) + 1 or 0
		self.words = a + foot
		self:SetSize(w, math.max(self.least or 46, self.words + 10))
		self:Centre()
		return self:GetHeight()
	end
	-- (a key as tall as the tallest of its row keeps its words in the middle)
	function b.Centre(self)
		local top = -((self:GetHeight() or 0) - (self.words or 0)) / 2
		T.PlaceOnce(self.top, "TOP", self, "TOP", 0, top)
		T.PlaceOnce(self.foot, "BOTTOM", self, "BOTTOM", 0, -top)
	end
	b:HookScript("OnSizeChanged", b.Centre)
	function b.flowNeed(self) return math.max(width(self.top), width(self.foot)) + 8 end
	function b.flowMin(self) return select(2, FlowMod.Need(self.top)) + 8 end
	function b.SetOn(self, on)
		self.on = on
		self.surface:SetKind(on and "picked" or self.over and "raised" or "plain")
	end
	b:HookScript("OnEnter", function(self)
		self.over = true
		self:SetOn(self.on)
	end)
	b:HookScript("OnLeave", function(self)
		self.over = nil
		self:SetOn(self.on)
	end)
	T.Press(b, {})
	return T.TakesOffers(b, KEY)
end

-- BALLER MODE: a small button under the big one, gold only once it is chosen. Behind its name what it adds; while WUBER HOUR makes it
-- cheaper the usual price struck out, then the one of now
local function buildBaller(parent)
	local b = T.Pill(parent, W.L["BALLER MODE"], "dark", nil, SIZE.baller)
	b.edge = T.Edge(b, "gold", nil, "BACKGROUND", 3) -- (a line: a filled one shows through a glass button, gold under gold words)
	b.deal = CreateFrame("Frame", nil, b)
	b.deal:Hide()
	b.whOld, b.whNew = T.Text(b.deal, "caption", "muted", "LEFT"), T.Text(b.deal, "caption", "fare", "LEFT", "bold")
	b.whStrike = b.deal:CreateTexture(nil, "OVERLAY")
	b.whOld:SetPoint("LEFT", b.deal, "LEFT", 0, 0)
	b.whStrike:SetHeight(1.5)
	b.whStrike:SetPoint("LEFT", b.whOld, "LEFT", -1, 0)
	b.whStrike:SetPoint("RIGHT", b.whOld, "RIGHT", 1, 0)
	-- the hour's own light: it swells and sinks while the hour runs and the offer is not taken
	b.whFlash = CreateFrame("Frame", nil, b)
	b.whFlash:SetAllPoints(b)
	b.whFlash:SetAlpha(0.14)
	b.whFlash:Hide()
	b.whFlash.fill = T.PillFill(b.whFlash, "gold", SIZE.baller, "BACKGROUND", 1)
	local ag = b.whFlash:CreateAnimationGroup()
	local swell = ag:CreateAnimation("Alpha")
	swell:SetFromAlpha(0.04)
	swell:SetToAlpha(0.24)
	swell:SetDuration(0.75)
	T.Try(ag, "SetLooping", "BOUNCE")
	b.whFlashAg = ag
	function b.Deal(self, o)
		self.on, self.wuberHour = o.on, o.hour
		-- (off: the look's gold for words. On: the style's own words, which are dark on bright gold in a light theme too)
		if not o.on then self.label:SetTextColor(T.RGB("fare")) end
		self.edge:SetShown(o.on or o.hour)
		self.deal:SetShown(not o.asks)
		T.PlaceOnce(self.label, "CENTER", self, "CENTER", 0, 0)
		if not o.asks then
			local was = o.was or ""
			self.whOld:SetText(was)
			self.whStrike:SetShown(was ~= "")
			T.PlaceOnce(self.whNew, "LEFT", self.deal, "LEFT", was ~= "" and T.FitWidth(self.whOld, was) + 6 or 0, 0)
			self.whNew:SetText(o.now)
			local r, g, bl = self.label:GetTextColor()
			self.whNew:SetTextColor(r, g, bl)
			self.whStrike:SetColorTexture(r, g, bl, 0.95)
			if o.on then self.whOld:SetTextColor(r, g, bl) else self.whOld:SetTextColor(T.RGB("muted")) end
			local words, deal = width(self.label), (was ~= "" and T.FitWidth(self.whOld, was) + 6 or 0) + T.FitWidth(self.whNew, o.now)
			T.PlaceOnce(self.label, "CENTER", self, "CENTER", -(deal + 8) / 2, 0)
			self.deal:SetSize(deal, 14)
			T.PlaceOnce(self.deal, "LEFT", self, "CENTER", (words - deal - 8) / 2 + 8, 0)
		end
		self.whFlash:SetShown(o.lit)
		if o.lit and T.MayMove(self) ~= "off" then T.Try(ag, "Play") else T.Try(ag, "Stop") end
	end
	return b
end

-- The big place without an act is a sentence and no button: the mouse goes through it, and a small wheel turns before it while Wuber waits.
function Mod.sentence(s, main, colour)
	s.action:EnableMouse(main.act ~= nil)
	if not main.act then s.action.label:SetTextColor(T.RGB(colour or "white")) end
	s.spin = s.action.sign
	if s.spin then
		-- (4.2.1) only the wheel of a sentence turns, not the bell of a button
		if main.icon and not main.act and T.MayMove(s.action) ~= "off" then T.Animate.Spin(s.spin, 1.2, true) elseif s.spin.wuberSpin then s.spin.wuberSpin:Stop() end
	end
end

-- Riding, from the driver's yes to the fare
local function buildFound(body)
	local s = buildPage(body, true, 2)
	local f, c, d = s.frame, s.column, s.data
	-- (the cog steps aside while this page shows: the header row has Back and the x alone)
	UI.HeadPush(f)
	f:HookScript("OnShow", function() pcall(UI.HeadPush) end)
	f:HookScript("OnHide", function() pcall(UI.HeadPush) end)

	s.steps = c:Add(buildSteps(c.body, d), { gap = "gap.big" })
	s.alert = c:Add(T.AlertCard(c.body, INNER, 62), { gap = "gap.big" })
	s.alert:EnableMouse(true)
	T.Tip(s.alert, function() return d.note and d.note.tipTitle end, function() return d.note and d.note.tip end, "ANCHOR_TOP")
	s.alert:Hide()
	s.card = c:Add(buildDriver(c.body), { gap = 20 })
	s.payLine = c:Add(T.Text(c.body, "sub", "quiet", "RIGHT", "regular"), { gap = "gap.small" })
	s.flight = c:Add(T.Text(c.body, "caption", "quiet", "RIGHT", "regular"), { gap = 2 })
	s.hair = c:Add(CreateFrame("Frame", nil, c.body), { gap = "gap.big" })
	s.hair:SetHeight(1)
	s.hair.line = T.Line(s.hair, "hair")
	s.hair.line:SetPoint("TOPLEFT", s.hair, "TOPLEFT", 0, 0)
	s.hair.line:SetPoint("TOPRIGHT", s.hair, "TOPRIGHT", 0, 0)
	s.queueText, s.queueClock = T.Text(c.body, "body", "white", "LEFT", "bold"), T.Text(c.body, "body", "white", "RIGHT", "bold")
	s.queue = c:Add(c:Row({ s.queueText, s.queueClock }, { fill = s.queueText }), { gap = "gap.big" })
	s.queue:EnableMouse(true)
	T.Tip(s.queue, W.L["Your place in line"], W.L["Riders ahead of you are summoned first. The time counts down as the driver works through the line."])
	s.queue:Hide()
	s.taps = c:Add(buildTaps(c.body, s.portal), { gap = "gap.big" })
	s.pass = c:Add(PayMod.wordsOf(c.body, "caption", "quiet", "LEFT", "medium"), { gap = "gap.big" })

	-- the fare: the tips, every tip there is, BALLER MODE and the sign of GLOW UP
	T.Tip(s.card, W.L["What to type"], W.L["When the trade opens, type this much in the trade window's money box yourself and click Trade. "]
		.. W.L["The game only lets you put gold in a trade."])
	s.tipKeys, s.tipStops = {}, {}
	local function keysIn(list, from, n)
		for i = from, n do list[i] = buildKey(c.body) end
		return list
	end
	s.tips = c:Add(c:Grid(keysIn(s.tipKeys, 1, 4), { cols = 4 }), { gap = "gap.big" })
	s.pick = CreateFrame("Frame", nil, c.body) -- (its ten keys are made when somebody first asks for them)
	s.pick.column = T.Column(s.pick, { pad = 0 })
	c:Add(s.pick, { gap = "gap.big" })
	s.pick:Hide()
	s.tier = Booking.tierChip(c.body)
	s.tierRow = c:Row({ s.tier }, { align = "CENTER", gap = "gap.usual" })
	s.card.wuberTipBeside = ui.win -- (as buildKey: the page's words stay free)

	for _, part in ipairs({ s.steps, s.alert, s.card, s.payLine, s.flight, s.hair, s.queue, s.taps, s.pass, s.tips, s.pick, s.tierRow }) do
		c.soft[#c.soft + 1] = part
	end

	-- Share: one line to the group, once a ride, in the header row where the route stood until the landing. (Its invisible button is
	-- UI.Share's, which shows and hides it.)
	s.share = T.Pill(s.head, W.L["Share"], "dark", SIZE.share, 30)
	s.share:SetPoint("CENTER", f, "TOP", 0, -UI.HEAD_H / 2)
	s.share:HookScript("OnShow", function() s.route:Hide() end)
	s.share:HookScript("OnHide", function() s.route:SetShown(d.pay == nil or d.from ~= nil) end)
	T.Box(s.share.label, s.share, { max = SIZE.route }) -- (long words shrink: the pill never reaches the back arrow)
	T.Reserve(s.share, { W.L["Share"], W.L["Share after combat"] })
	safeScript(s.share, "OnClick", function() -- (only reached when that button isn't over it)
		UI.Toast(W.InCombat() and W.L["Share after combat"] or W.L["Join a group to share"], "info")
	end)
	T.Tip(s.share, W.L["Share"], function() return s.shareLine and W.Lf("Posts to your group: \"%s\"", s.shareLine) or W.L["Posts one line to your party."] end)
	s.share:Hide()
	pcall(UI.Share.Register, s.share, function() return s.shareLine end, { label = W.L["Share"], onShared = function() Mod.shared(d.id) end })

	-- The foot: Cancel or End ride, small and quiet, over the one big button. That button is gold when there is something to do, and
	-- otherwise only a sentence. It never moves, and nothing but the page's own step changes it.
	s.cancel = c:Foot(T.Pill(c.foot, W.L["Cancel ride"], "ghost", nil, 34))
	s.endRide = c:Foot(T.Pill(c.foot, W.L["End ride"], "ghost", nil, 34))
	-- (a fight that comes faster than Wuber leaves the invisible Cancel where Cancel was, and that takes every click there: for this
	-- ride End ride then stands one row higher)
	s.cancel.wuberTipBeside, s.endRide.wuberTipBeside = ui.win, ui.win
	s.lift = c:Foot(CreateFrame("Frame", nil, c.foot))
	s.lift:SetHeight(34)
	s.lift:Hide()
	s.action = c:Foot(T.MainButton(c.foot, ""), { gap = "gap.small" })
	-- (3.0.0) after the landing BALLER MODE stands under the big button and smaller, and the sign of GLOW UP beside it. When a stranger's
	-- trade or the choice of every tip takes it off the page its room stays, so nothing else moves. lift2: the row for the invisible
	-- Cancel, which lies there then.
	s.lift2 = c:Foot(CreateFrame("Frame", nil, c.foot), { gap = "gap.small" })
	s.lift2:SetHeight(T.MAIN.h)
	s.lift2:Hide()
	s.ballerBtn = buildBaller(c.foot)
	s.glowSign = UI.GlowSignFrame(c.foot)
	s.ballerRow = c:Foot(c:Row({ s.ballerBtn, s.glowSign }, { fill = s.ballerBtn }), { gap = "gap.small" })
	s.ballerRow:Hide()
	s.under = c:Foot(CreateFrame("Frame", nil, c.foot), { gap = "gap.small" })
	s.under:SetHeight(SIZE.baller)
	s.under:Hide()
	s.ballerBtn.wuberTipBeside, s.glowSign.wuberTipBeside = ui.win, ui.win

	-- when a click counts again: on the pay page, on what a stranger's trade took off it (the tips, BALLER MODE, Share), and on the big button
	s.payAt, s.keysAt, s.mainAt, s.endAt, s.tipAt = 0, 0, 0, 0, 0
	local function keysReady() return math.max(s.payAt, s.keysAt) end
	local onBaller = behind(function() return math.max(keysReady(), s.tipAt) end)
	local onEnd, onKeys, onMain = behind(function() return math.max(s.payAt, s.endAt) end), behind(keysReady), behind(function() return math.max(s.payAt, s.mainAt) end)
	local function comeUp(which)
		s[which] = now() + UNREAD
		W.After(UNREAD, function() if f:IsVisible() then UI.Refresh(true) end end) -- (Share comes when the page can be read)
	end
	f:HookScript("OnShow", function() if d.pay then comeUp("payAt") end end)

	-- the fare, once for the portal's gold: BALLER MODE lights it up for a moment
	function s.playBallerFx()
		if not s.portal then return false end
		s.flash = (s.flash or 0) + 1
		local mine = s.flash
		s.portal:Set({ colour = "founder" })
		W.After(1.4, function() if s.flash == mine then s.portal:Set({ colour = d.portal and d.portal.colour or false }) end end)
		return true
	end

	local function paintPay(pay)
		local on = pay ~= nil and not (d.note and d.note.kind == "stranger")
		s.payLine:SetText(PayMod.TwoLines(s.payLine, on and pay.line or "", INNER))
		local flight = on and pay.flight or ""
		s.flight:SetText(T.FitWidth(s.flight, flight) > INNER and flight:gsub(" · ", "\n") or flight) -- (its two sums whole, each on its own line)
		s.flight:SetShown(on and pay.flight ~= nil)
		local keys = on and pay.tips or {}
		local all = on and pay.custom or false
		if all and not s.tipStops[1] then s.pick.column:Grid(keysIn(s.tipStops, 1, #keys), { cols = 5, gap = "gap.small" }) end
		s.tips:SetShown(not all and #keys > 0)
		s.pick:SetShown(all)
		for i, b in ipairs(all and s.tipStops or s.tipKeys) do
			local key = keys[i]
			if all then b.least = 36 end
			b:Offer(key, onKeys)
			b.pct = key and key.pct
			b:SetOn(key ~= nil and key.on == true)
		end
		local baller = on and pay.baller or nil
		s.ballerRow:SetShown(baller ~= nil)
		s.under:SetShown(pay ~= nil and baller == nil)
		if baller then
			baller.style = baller.on and "primary" or baller.quiet and not baller.asks and "ghost" or "dark"
			if s.ballerDoes == "askBaller" and baller.act == "baller" then comeUp("tipAt") end -- (its question has to be read)
			s.ballerDoes = baller.act
			s.ballerBtn:Offer(baller, onBaller)
			s.ballerBtn:Deal(baller)
			s.glowSign:Paint(pay.sign and pay.sign.state, pay.sign and pay.sign.up)
			if baller.on and s.ballerId == d.id and not s.ballerWas then s.playBallerFx() end -- (switched on just now)
			s.ballerId, s.ballerWas = d.id, baller.on
		end
	end

	function s.paintClock()
		s.queueClock:SetText(d.queue and d.queue.clock or "")
		s.queueText:SetText(PayMod.TwoLines(s.queueText, d.queue and d.queue.text or "", INNER - width(s.queueClock) - SIZE.gap))
		s.queue:SetShown(d.queue ~= nil)
	end

	function s.update()
		Mod.Data(nil, d)
		if not d.id then return end
		local pay, main, stranger = d.pay, d.main, d.note ~= nil and d.note.kind == "stranger"
		local paying, does = pay and d.id .. (pay.custom and " all tips" or "") or nil, main.act and d.id .. " " .. main.act or nil
		if paying and paying ~= s.paying then comeUp("payAt") end
		if paying and s.strange and not stranger then comeUp("keysAt") end -- (End ride stood there all the time)
		local ends = d.finish and d.finish.act or nil
		if ends ~= s.ends and ends == "endRide" and paying == s.paying then comeUp("endAt") end -- (the question has to be read)
		s.ends = ends
		if does ~= s.does then s.mainAt, s.warned = now() + UNREAD, nil end
		-- (the game may name the summoner a moment after its box: the warning is read before the summon is taken. Once a summon: a
		-- warning that comes and goes must not hold the button again and again)
		if d.note and d.note.kind == "map" and not s.warned then s.mainAt, s.warned = now() + UNREAD, true end
		s.paying, s.does, s.strange = paying, does, stranger
		s.head:Lay(d.to, d.from)
		s.route:SetShown(not s.share:IsShown() and (pay == nil or d.from ~= nil))
		s.Say()
		paintSteps(s.steps, d.at)
		s.steps:Show()
		if s.portal then s.portal:Set(d.portal) end
		showRider(s, pay ~= nil and not stranger)
		s.alert:SetShown(d.note ~= nil)
		if d.note then s.alert:SetAlert(d.note.head, d.note.body) end
		paintDriver(s.card, d.driver)
		s.card:SetShown(not stranger)
		s.card:EnableMouse(pay ~= nil)
		s.hair:SetShown(d.taps ~= nil or d.queue ~= nil or d.pass ~= nil or pay ~= nil and not stranger)
		s.taps:SetShown(d.taps ~= nil)
		if d.taps then
			s.taps.label:SetText(d.taps.label)
			s.taps.count:SetText(d.taps.text)
		end
		s.pass:Say(d.pass)
		s.paintClock()
		paintPay(pay)
		s.tier:Update()
		s.tierRow:SetShown(s.tier:IsShown() and pay == nil)

		s.shareLine = now() >= keysReady() and d.share or nil
		s.back:Offer(d.back, Mod)
		s.cancel:Offer(d.cancel)
		UI.Slot("cancel", s.cancel, d.cancel and {} or nil)
		local left = UI.secure and UI.secure.cancel
		if pay and left and W.InCombat() and left:IsVisible() then s.lifted = d.id end
		local lifted, low = pay ~= nil and s.lifted == d.id, s.ballerRow:IsShown() or s.under:IsShown()
		s.lift:SetShown(lifted and not low)
		s.lift2:SetShown(lifted and low)
		s.endRide:Offer(d.finish, onEnd)
		s.action:Offer(main, onMain)
		Mod.sentence(s, main, pay and pay.typed and "fare")
		c:Blocks("ride", UI.rideExtras or {}) -- (what other files put last in the part that scrolls: an order of Wuber Eats on its way)
		s.Lay()
	end

	function s.leaveScreen()
		if s.spin and s.spin.wuberSpin then s.spin.wuberSpin:Stop() end
		showRider(s, false)
	end

	function s.frameTick(elapsed)
		s.since = (s.since or 1) + (elapsed or 0)
		if s.since < 0.25 then return end
		s.since = 0
		if d.pay and Mod.PayMoved(d) or not d.pay and d.dead ~= Mod.dead() then return UI.Refresh(true) end
		if not d.queue then return end
		if not Mod.Ticking(d) then return end
		local row = s.queue
		local shown, high = row:IsShown(), row:GetHeight()
		s.paintClock()
		-- (the page is laid out again only when the line goes or its words need another height)
		if row:IsShown() ~= shown or shown and math.abs(row:Fit(row:GetWidth()) - high) > 0.5 then s.Lay() end
	end
	return s
end

-- Finding your driver: the request waits for its answer (its map in the wide window is Confirm's)
local function buildFinding(body)
	local s = buildPage(body, false)
	local c, d = s.column, s.data
	s.bar = T.Bar(c.body, INNER, 4, "accent")
	c:Add(s.bar, { gap = 20 })
	s.left = c:Add(T.Text(c.body, "caption", "quiet", "CENTER", "medium"), { gap = "gap.small" })
	s.tries = c:Add(T.Text(c.body, "sub", "quiet", "CENTER", "regular"), { gap = "gap.big" })
	s.group = c:Add(T.Text(c.body, "sub", "danger1", "CENTER", "medium"), { gap = "gap.big" })
	s.lateInvite = c:Add(T.Text(c.body, "sub", "waiting", "CENTER", "medium"), { gap = "gap.big" })
	s.tier = Booking.tierChip(c.body)
	s.tierRow = c:Row({ s.tier }, { align = "CENTER" })
	for _, part in ipairs({ s.bar, s.left, s.tries, s.group, s.lateInvite, s.tierRow }) do c.soft[#c.soft + 1] = part end
	-- (3.0.0: as on Riding, a small and quiet Cancel, and in the big place the sentence that says what Wuber does, or the button that helps)
	s.cancel = c:Foot(T.Pill(c.foot, W.L["Cancel request"], "ghost", nil, 34))
	s.action, s.mainAt = c:Foot(T.MainButton(c.foot, ""), { gap = "gap.small" }), 0
	local onMain = behind(function() return s.mainAt end)

	function s.paintClock()
		if not d.wait then return end
		s.bar:SetValue(d.wait.share)
		s.left:SetText(d.wait.text)
	end

	function s.update()
		Mod.Data(nil, d)
		if not d.id then return end
		s.head:Lay(d.to)
		s.Say()
		if s.portal then s.portal:Set(d.portal) end
		s.tries:SetText(d.tries or "")
		s.group:SetText(PayMod.TwoLines(s.group, d.note and d.note.body or "", INNER))
		s.group:SetShown(d.note ~= nil)
		s.lateInvite:SetText(d.late or "")
		s.lateInvite:SetShown(d.late ~= nil)
		s.cancel:Offer(d.cancel)
		UI.Slot("cancel", s.cancel, d.cancel and {} or nil)
		local does = d.main.act
		if does ~= s.does then s.does, s.mainAt = does, now() + UNREAD end
		s.action:Offer(d.main, onMain)
		Mod.sentence(s, d.main)
		s.tier:Update()
		s.tierRow:SetShown(s.tier:IsShown())
		s.paintClock()
		c:Blocks("finding", UI.rideExtras or {})
		s.Lay()
		ConfirmMod.sideUpdate()
	end

	function s.leaveScreen() if s.spin and s.spin.wuberSpin then s.spin.wuberSpin:Stop() end end

	function s.frameTick()
		if Mod.Ticking(d) then s.paintClock() end
	end
	return s
end
-- [end]

-- What the buttons of the page do, by name ("invite", "summon", "leave", "pay"; any other does nothing). Runs from the click.
function UI.DoAction(what)
	local act = type(what) == "string" and Mod.Acts[what]
	if act then act() else UI.Refresh(true) end
end

-- the live tracker moved on (Net.Portal's G): redraw the page
W.Listen("RITUAL", function() UI.Refresh(true) end)
-- WUBER HOUR begins or ends: BALLER MODE's light comes or goes (a ride agreed on in the hour keeps its half price)
W.Listen("WUBER_HOUR_CHANGED", function() UI.Refresh(true) end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.buildFound = buildFound
Mod.buildPage, Mod.buildDriver, Mod.paintDriver = buildPage, buildDriver, paintDriver -- (UI.Rider.Confirm: the page before the ride)
Mod.buildFinding = buildFinding
Mod.invitePending = invitePending
