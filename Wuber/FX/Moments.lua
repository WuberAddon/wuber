-- Module: FX.Moments
-- Purpose: when effects play: the ride's screen moments, paid/rating bursts, combat and loading stops, the
--   W.SendStage hook.
-- API: FX.OnRide, FX.OnPaid, FX.OnDrivePaid, FX.FareRun, FX.OnRating, FX.OnDriveRitual (gold portal on a founder's or VIG's own cast), FX.OnVig,
--   FX.OnBaller, FX.StopBaller, FX.OnGoalCheck, FX.PlayThanks, FX.RiderGold (2.6.5: Tonight's goal, the thanks after a ride),
--   FX.OnGlow, FX.GlowBadge, FX.GlowSign, FX.GlowCoords, FX.GLOW_CELLS (2.9.0 GLOW UP: the moment and the atlas's cells), FX.MomentHeld (3.0.0)
-- Internals: Mod.markRestored (called by Net.Inbox before the ride is restored); Mod.bookingTaken, Mod.thanksWatch,
--   Mod.thanksTry, Mod.thanksStop, Mod.ThanksRun, Mod.THANKS_HOLD (2.6.5); Mod.StopVig, Mod.StopBaller, Mod.BallerRun, Mod.BallerCard;
--   Mod.GlowRun, Mod.GlowCard, Mod.GlowPending, Mod.StopGlow, Mod.GLOW_MOMENT (2.9.0); Mod.PLAY_IN_CALM, Mod.Motion (3.0.0)
-- Uses: (none)
-- Later: (none)
-- Events: listens Listen RIDE, Listen DRIVE_RITUAL, Listen DRIVE_GLOW, Listen RATING, Listen PAID, Listen DRIVE_PAID, Listen SETTINGS, On
--   PLAYER_LEAVING_WORLD, On PLAYER_ENTERING_WORLD, On PLAYER_REGEN_DISABLED, On GROUP_ROSTER_UPDATE, On
--   PLAYER_REGEN_ENABLED, login; fires (none); wraps
--   W.SendStage at load (hookSendStage, allow-listed)
-- Standalone: no
-- Test: tests/fx/moments_test.lua
-- From: FX.lua 1079-1217 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("FX.Moments", {})

local FX = W.FX

local function clock() return W.Num(GetTime()) or 0 end

---------------------------------------------------------------------------
-- May a moment start now, and does it move
---------------------------------------------------------------------------

local loading = false   -- between PLAYER_LEAVING_WORLD and PLAYER_ENTERING_WORLD

-- this player casts or channels something (a summon, a hearthstone): the game's bar is what they look at
local function casting()
	for _, name in ipairs({ "UnitCastingInfo", "UnitChannelInfo" }) do
		local ask = rawget(_G, name)
		if type(ask) == "function" then
			local ok, spell = pcall(ask, "player")
			if ok and type(spell) ~= "nil" then return true end -- (its type: a value the game keeps secret is a cast too)
		end
	end
	return false
end

-- FX.MomentHeld() -> why no big moment may start now ("combat", "loading", "cinematic", "cast"), or nil. The cards of UI.Moments ask it
-- too. The rider's own portal, beam and arrival and the light of a caster's own summon do not ask for a cast: they are that cast.
function FX.MomentHeld()
	if W.InCombat() then return "combat" end
	if loading then return "loading" end
	if FX.CinematicPlaying and FX.CinematicPlaying() then return "cinematic" end
	if casting() then return "cast" end
	return nil
end

-- THE OWNER'S OPEN QUESTION, in this one place: do the big moments play while the effects are set to Calm (saved as "light")?
-- false, as in 2.9: a still picture of the thanks and the beam, a short calm GLOW UP, BALLER MODE and crown, and no burst behind them.
Mod.PLAY_IN_CALM = false

-- how a big moment is shown now: "full" (it plays), "still" (calm, nothing moves) or "off" (Effects are off: nothing at all)
function Mod.Motion()
	if W.db and W.db.fx == "off" then return "off" end
	local mode = FX.Mode() -- (Reduce motion reads "off")
	if mode == "full" or mode == "light" and Mod.PLAY_IN_CALM then return "full" end
	return "still"
end

-- the light of a moment over the whole screen. FX.Fullscreen keeps still in Calm by itself: when the answer above is yes it plays all the same
local function burst(name, opts)
	if Mod.PLAY_IN_CALM and FX.Mode() == "light" then return FX.Play(name, UIParent, opts) end
	return FX.Fullscreen(name, opts)
end

---------------------------------------------------------------------------
-- The ride's screen moments (rider) and the driver's bursts
---------------------------------------------------------------------------

local seen = {}         -- [rideId .. ":" .. state] = true: each moment once
local pendingArrival = nil
local portalHandle = nil
local AFTER_ARRIVED = { arrived = true, paying = true, done = true }
local beamOnPortal -- (2.6.5) beamed up: set below

-- founder's or VIG's gold summon (Net.Portal decides; any doubt or a missing check: violet)
local function isGold(r, what)
	local f = W.GoldSummon or W.FounderSummon
	if type(f) ~= "function" then return false end
	local ok, res = pcall(f, r, what)
	return ok and res == true
end

local pendingGold = false
local driverGold = {} -- [rideId] = true: the arrival's summoner was a founder or VIG (kept for the thanks, after the group)

-- (2.6.5) the rider's own moments (arrival, thanks, ride milestones) are gold too when the rider is a VIG or a founder
function FX.RiderGold()
	local me = W.myKey or (type(W.Me) == "function" and W.Me()) or nil
	if me == nil then return false end
	for _, f in ipairs({ "IsVig", "IsCreator" }) do
		if type(W[f]) == "function" then
			local ok, res = pcall(W[f], me)
			if ok and res == true then return true end
		end
	end
	return false
end

local function playArrival()
	pendingArrival = nil
	if portalHandle then
		pcall(portalHandle.Stop, portalHandle, true)
		portalHandle = nil
	end
	-- the name stays "arrival" (gold is an option) so FX.Fullscreen hooks see the moment by its name
	burst("arrival", pendingGold and { gold = true } or nil)
	pendingGold = false
end

local function scheduleArrival(gold)
	pendingArrival = true
	pendingGold = gold == true
	if loading then return end -- PLAYER_ENTERING_WORLD plays it
	W.After(0.05, function()
		if pendingArrival and not loading then playArrival() end
	end)
end

function FX.OnRide(r)
	if type(r) ~= "table" then
		if portalHandle then
			pcall(portalHandle.Stop, portalHandle)
			portalHandle = nil
		end
		return
	end
	local id = tostring(W.Plain(r.id) or "?")
	local state = W.Str(r.state)
	if not state then return end
	local booked = Mod.bookingTaken()
	if state == "accepted" or booked then
		-- (2.6.5) a driver found (the ride accepted), or the booking taken (W.Booking): once per ride, never both
		local key = id .. ":accepted"
		if not seen[key] then
			seen[key] = true
			burst(booked and "booking" or "found")
		end
	end
	if state == "done" then Mod.thanksWatch(r) end
	if state == "portal" then
		local key = id .. ":portal"
		if not seen[key] then
			seen[key] = true
			portalHandle = burst("portal_open", { loop = true, hold = 3, gold = isGold(r) or nil })
		end
		beamOnPortal(r, id) -- (2.6.5) beamed up
	elseif AFTER_ARRIVED[state] then
		if portalHandle then
			pcall(portalHandle.Stop, portalHandle)
			portalHandle = nil
		end
		local key = id .. ":arrived"
		if not seen[key] then
			seen[key] = true
			local byDriver = isGold(r, "arrival") -- the arrival also needs the game's own summoner
			driverGold[id] = byDriver or nil
			scheduleArrival(byDriver or FX.RiderGold())
		end
	elseif portalHandle then
		-- the summon expired or the ride ended: let the portal fade away
		pcall(portalHandle.Stop, portalHandle)
		portalHandle = nil
	end
end

-- The founder's or VIG's own cast: when the cast watcher says they are casting for a rider
-- (DRIVE_RITUAL phase "c", caster = me) the gold portal opens on their own screen too. data.caster, when
-- given, must be me (a key, or "me"/true); a missing caster means the watcher's own cast. Net.Portal
-- decides (W.GoldSummon{own}; any doubt: nothing).
-- Once per ride (data.ride, else the rider's name).
local castSeen = {}
function FX.OnDriveRitual(name, phase, data)
	if phase ~= "c" then return nil end
	local f = W.GoldSummon or W.FounderSummon
	if type(f) ~= "function" then return nil end
	local who = type(data) == "table" and data.caster or nil
	if who == true or who == "me" then who = nil end
	local okF, gold = pcall(f, { own = true, caster = who ~= nil and W.Plain(who) or nil })
	if not okF or gold ~= true then return nil end
	local ride = type(data) == "table" and W.Plain(data.ride) or nil
	local key = tostring(ride or W.Plain(name) or "?")
	if castSeen[key] then return nil end
	castSeen[key] = true
	-- ownRandom: 2.2.3 played nothing here, so this must not shift the shared random numbers
	return burst("portal_open", { loop = false, gold = true, ownRandom = true })
end

local paidSeen = {}
-- the same buyer (short name, any case) paid just now: one payment is never two bursts
local function shortWho(n)
	n = W.Plain(n)
	if type(n) ~= "string" or n == "" then return nil end
	return W.Key(n)
end
-- Two spellings of one rider: equal keys, or a bare first name ("Ed", from a stage hook) against
-- the same first name carrying a realm or surname tail ("Ed-Realm" reads as "ed realm").
local function samePayer(who)
	local was = FX.paidWho
	if was == nil or who == nil or was == who then return true end
	if not was:find(" ", 1, true) then return was == who:match("^(%S+)") end
	if not who:find(" ", 1, true) then return who == was:match("^(%S+)") end
	return false
end
function FX.OnPaid(id, buyer)
	local key = tostring(W.Plain(id) or "?")
	if paidSeen[key] then return end
	paidSeen[key] = true
	local t = clock()
	local who = shortWho(buyer)
	if FX.paidAt and t - FX.paidAt < 5 and samePayer(who) then return end -- DRIVE_PAID just burst for it
	FX.paidAt, FX.paidWho = t, who
	burst("paid")
end

local FARE_LADDER = { "fare1", "fare2", "fare3", "fare4", "fare5", "fare6", "fare7", "fare8" }
local FARE_RUN_GAP = 600 -- 10 minutes between fares ends the run

local function driverSoundOn()
	local db = W.db
	if not (db and db.sound ~= false) then return false end
	return db.driverSounds ~= "off"
end

function FX.FareRun()
	local n = FX.fareRun or 0
	if n < 2 or not FX.fareRunAt then return 0 end
	local t = clock()
	if t - FX.fareRunAt >= FARE_RUN_GAP then return 0 end
	return n
end

-- DRIVE_PAID (review #20): a trade this window took (Trade-chat and whisper buyers, and crew
-- cashier windows, never reach W.SendStage) gets the coin burst too; a generous tip gets the
-- bigger shower. Once per payment, never twice with the SendStage burst (5 s apart).
-- name, copper, tip, cashierKey, mine, how ("t" traded | "m" marked by hand)
function FX.OnDrivePaid(name, copper, tip, cashierKey, mine, how)
	copper, tip = W.Num(copper) or 0, W.Num(tip) or 0
	if not mine or how ~= "t" or copper <= 0 then return nil end
	local t = clock()
	local who = shortWho(name)
	if FX.paidAt and t - FX.paidAt < 5 and samePayer(who) then return nil end -- (another rider's payment still bursts)
	FX.paidAt, FX.paidWho = t, who
	local which = tip > 0 and "coins" or "paid"
	FX.lastDrivePaid = which
	if not (W.db and W.db.driverSounds == "off") then
		burst(which)
	end
	if FX.fareRunAt and t - FX.fareRunAt < FARE_RUN_GAP then
		FX.fareRun = (FX.fareRun or 0) + 1
	else
		FX.fareRun = 1
	end
	FX.fareRunAt = t
	if driverSoundOn() then
		W.Sound(tip > 0 and "tip" or "coin")
		W.Sound(FARE_LADDER[math.min(FX.fareRun, #FARE_LADDER)])
	end
	return which
end

-- (2.6.5) five stars: the five-star moment (the big-fare art stays the tip's)
function FX.OnRating(id, name, stars)
	if W.Num(stars) == 5 then burst("fivestar") end
end

-- (2.6.5) W.Booking turned "accepted" since the last RIDE: the booking was taken (true once per booking)
local bookingWas = nil
function Mod.bookingTaken()
	local B = W.Booking
	if type(B) ~= "table" or type(B.State) ~= "function" then return false end
	local ok, st = pcall(B.State)
	local status = ok and type(st) == "table" and st.status or nil
	local taken = status == "accepted" and bookingWas ~= "accepted"
	bookingWas = status
	return taken
end

-- (2.6.5) Tonight's goal reached: the payment that carried the night's earnings over the goal (W.Driver.ShiftGoalState,
-- read once the shift summary has the payment), once a goal a day.
local goalSeen = {}
function FX.OnGoalCheck(copper)
	local D = W.Driver
	if type(D) ~= "table" or type(D.ShiftGoalState) ~= "function" then return nil end
	local ok, st = pcall(D.ShiftGoalState)
	if not ok or type(st) ~= "table" or st.reached ~= true then return nil end
	local earned, goal = W.Num(st.earned) or 0, W.Num(st.goal) or 0
	if goal <= 0 or earned - (W.Num(copper) or 0) >= goal then return nil end -- reached before this payment
	local day = date and date("%Y-%m-%d") or "?"
	local key = day .. ":" .. goal
	if goalSeen[key] then return nil end
	goalSeen[key] = true
	return burst("goal")
end
local function goalAfterPaid(name, copper, tip, cashierKey, mine, how)
	if not mine or (W.Num(copper) or 0) <= 0 then return end
	local total = (W.Num(copper) or 0)
	W.After(0.6, function()
		local okG, err = pcall(FX.OnGoalCheck, total)
		if not okG then W.Error("fx goal", err) end
	end)
end

---------------------------------------------------------------------------
-- (2.6.5) Thanks for riding: on the RIDER's screen once the ride is over and they have left the driver's group (a
-- free coupon ride: the smaller version). The closing portal (one of the moment's variations), "Thanks for riding
-- with Wuber" and the driver's name, for a few seconds, before the ride's own rating card. Once per ride, never in
-- combat (waits for it to end, a minute at most), click-through; Reduce motion (or Light) shows the still frame;
-- effects off shows nothing.
---------------------------------------------------------------------------

local THANKS_HOLD = 2.6       -- seconds on screen
local THANKS_WAIT = 600       -- the rider may stay grouped this long after the ride; then no thanks
local thanksSeen, thanksPending = {}, nil
local thanksCard, thanksRun = nil, nil
Mod.THANKS_HOLD = THANKS_HOLD

local function thanksStop()
	thanksRun = nil
	if thanksCard then
		thanksCard:SetScript("OnUpdate", nil)
		thanksCard:Hide()
	end
end
Mod.thanksStop = thanksStop

local function buildThanks()
	local card = CreateFrame("Frame", nil, UIParent)
	pcall(card.SetFrameStrata, card, "LOW")
	pcall(card.SetFrameLevel, card, 4)
	pcall(card.EnableMouse, card, false)
	card:SetSize(400, 400)
	card:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	card:Hide()
	local art = card:CreateTexture(nil, "ARTWORK")
	art:SetPoint("CENTER", card, "CENTER", 0, 0)
	card.art = art
	local T = W.Theme
	local title, who
	if T and type(T.Para) == "function" and type(T.Text) == "function" then
		title = T.Para(card, "title", "white", 360, "bold") -- wraps: a long language's thanks takes two lines
		pcall(title.SetJustifyH, title, "CENTER")
		who = T.Text(card, "heading", "muted", "CENTER", "medium")
	else
		title = card:CreateFontString(nil, "OVERLAY")
		title.SetPara = title.SetText
		who = card:CreateFontString(nil, "OVERLAY")
	end
	title:SetPoint("TOP", art, "BOTTOM", 0, 6)
	who:SetPoint("TOP", title, "BOTTOM", 0, -4)
	card.title, card.who = title, who
	return card
end

local function thanksArt(card, book, frame, gold)
	local info = FX.BookInfo(book)
	local sheet = info and FX.SheetInfo(info.sheet)
	if not sheet then return end
	local ok = pcall(card.art.SetTexture, card.art, "Interface\\AddOns\\Wuber\\Media\\fx\\" .. sheet.file)
	if ok then pcall(card.art.SetBlendMode, card.art, "ADD") end
	card.art:SetTexCoord(FX.FrameCoords(info.sheet, info.first + frame))
	local c = gold and FX.AD_GOLD or info.tint or FX.AD_VIOLET
	card.art:SetVertexColor(c[1], c[2], c[3], 1)
end

-- Plays it now (the checks are the caller's). forced: a variation number (tests, previews); byDriver: the summoner was
-- a founder or VIG. Returns the run or nil.
function FX.PlayThanks(r, forced, byDriver)
	if type(r) ~= "table" then return nil end
	local fxSetting = W.db and W.db.fx
	if fxSetting == "off" then return nil end
	local still = Mod.Motion() ~= "full"
	local coupon = (W.Num(r.price) or 0) <= 0
	local slot = coupon and "thanks_coupon" or "thanks"
	local n = FX.Variant(slot, forced)
	local book = FX.ResolveBook(slot, n)
	local info = FX.BookInfo(book)
	if not info then return nil end
	thanksCard = thanksCard or buildThanks()
	local card = thanksCard
	local h = W.Num(UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 768
	if h <= 0 then h = 768 end
	local gold = byDriver == true or FX.RiderGold()
	local size = math.floor(math.min(h * 0.42, 340) * (coupon and 0.72 or 1) + 0.5)
	card.art:SetSize(size, size)
	card.title:SetPara(W.L["Thanks for riding with Wuber"])
	local name = W.Plain(r.driver)
	name = type(name) == "string" and W.ShowName(name, "driver") or ""
	card.who:SetText(name)
	local run = { start = clock(), book = book, info = info, still = still, coupon = coupon, variant = n, gold = gold }
	thanksRun = run
	thanksArt(card, book, still and (info.still or 0) or 0, gold)
	card:SetAlpha(still and 1 or 0)
	card:Show()
	card:SetScript("OnUpdate", function()
		if thanksRun ~= run then return end
		local t = clock() - run.start
		if t >= THANKS_HOLD then thanksStop() return end
		if run.still then return end
		local fr = math.min(info.count - 1, math.floor(t * info.fps))
		if fr ~= run.frame then
			run.frame = fr
			thanksArt(card, book, fr, gold)
		end
		local a = math.min(1, t / 0.15, (THANKS_HOLD - t) / 0.4)
		card:SetAlpha(math.max(0, a))
	end)
	return run
end
function Mod.ThanksRun() return thanksRun end
function Mod.ThanksCard() return thanksCard end

local thanksTry
function thanksTry()
	local p = thanksPending
	if not p then return end
	local r = p.ride
	local t = clock()
	if t - p.at > THANKS_WAIT or loading then
		if t - p.at > THANKS_WAIT then thanksPending = nil end
		return
	end
	if r.driverKey and type(W.InGroupWith) == "function" and W.InGroupWith(r.driverKey) then return end -- still with the driver
	if p.combatAt and t - p.combatAt > 60 then thanksPending = nil return end
	if W.InCombat() then
		p.combatAt = p.combatAt or t
		return -- PLAYER_REGEN_ENABLED tries again
	end
	if FX.MomentHeld() then -- (a cast, a cinematic: tried again when it is over)
		if not p.waits then
			p.waits = true
			W.After(0.5, function() p.waits = nil thanksTry() end)
		end
		return
	end
	thanksPending = nil
	local ok, err = pcall(FX.PlayThanks, r, nil, p.gold)
	if not ok then W.Error("fx thanks", err) end
end
Mod.thanksTry = thanksTry

-- A ride that reached "done" after arriving (not removed, never a ride that failed): watched until the rider is out of
-- the driver's group.
function Mod.thanksWatch(r)
	if type(r) ~= "table" or r ~= W.ride then return end
	local id = tostring(W.Plain(r.id) or "?")
	if thanksSeen[id] then return end
	if not W.Num(r.arrivedAt) or r.removed or r.unpaid then return end
	thanksSeen[id] = true
	thanksPending = { ride = r, at = clock(), gold = driverGold[id] or isGold(r, "arrival") }
	thanksTry()
end

---------------------------------------------------------------------------
-- (2.6.5, moment 12) Beamed up: as the summon arrives (the ride's "portal" stage, the moment FX.OnRide opens the
-- portal), a column of light comes down onto the RIDER's own character and lifts them. An addon cannot anchor to the
-- player's model, so it is a short screen moment: the beam centred across the screen, its top on the screen's top,
-- BEAM_H of the screen high, which puts the art's foot (FX.BEAM_FOOT = 87.9% down the frame) at 57% of the screen
-- from the top: where the game's default camera stands the player's feet (the character is drawn just below the
-- middle of the screen). A tall narrow column still reads right when the camera is zoomed or tilted: it always
-- passes through the middle of the screen where the character is. Once per ride, never in combat (combat stops it
-- at once), not during a cinematic or a loading screen; Reduce motion (or Light) shows the brightest frame still;
-- effects off shows nothing. Gold when the rider is a founder or a VIG, or the summon is a gold one (W.GoldSummon).
-- Its own card (like the thanks), so the portal under it keeps playing.
---------------------------------------------------------------------------

local BEAM_H = 0.652          -- of the screen's height
local beam = { card = nil, run = nil, seen = {} }
Mod.BEAM_H = BEAM_H

local function beamStop()
	beam.run = nil
	if beam.card then
		beam.card:SetScript("OnUpdate", nil)
		beam.card:Hide()
	end
end
Mod.beamStop = beamStop

-- the rider's own look, or the summon's (any doubt: violet)
local function beamGold(r)
	return FX.RiderGold() or isGold(r)
end
Mod.beamGold = beamGold

local function beamFrame(art, info, frame)
	art:SetTexCoord(FX.FrameCoords(info.sheet, info.first + frame))
end

-- Plays it now (the caller checked once-per-ride). Returns the run or nil.
function FX.PlayBeam(r, opts)
	if type(r) ~= "table" then return nil end
	if W.db and W.db.fx == "off" then return nil end
	local held = FX.MomentHeld()
	if held and held ~= "cast" then return nil end
	local info = FX.BookInfo("beam")
	local sheet = info and FX.SheetInfo(info.sheet)
	if not sheet then return nil end
	local still = Mod.Motion() ~= "full"
	if not beam.card then
		local card = CreateFrame("Frame", nil, UIParent)
		pcall(card.SetFrameStrata, card, "LOW")
		pcall(card.SetFrameLevel, card, 3) -- over the portal (level 1), under the thanks card
		pcall(card.EnableMouse, card, false)
		card:Hide()
		card.art = card:CreateTexture(nil, "ARTWORK")
		card.art:SetAllPoints(card)
		beam.card = card
	end
	local card = beam.card
	local h = W.Num(UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 768
	if h <= 0 then h = 768 end
	local bh = math.floor(h * BEAM_H + 0.5)
	card:ClearAllPoints()
	card:SetPoint("TOP", UIParent, "TOP", 0, 0)
	card:SetSize(math.floor(bh / 2 + 0.5), bh)
	local okT = pcall(card.art.SetTexture, card.art, "Interface\\AddOns\\Wuber\\Media\\fx\\" .. sheet.file)
	if okT then pcall(card.art.SetBlendMode, card.art, "ADD") end
	local gold
	if type(opts) == "table" and opts.gold ~= nil then gold = opts.gold == true else gold = beamGold(r) end -- (the preview forces it)
	local c = gold and { 0.976, 0.773, 0.243 } or info.tint or FX.AD_VIOLET
	card.art:SetVertexColor(c[1], c[2], c[3], 1)
	local dur = info.count / info.fps
	local run = { start = clock(), still = still, gold = gold, dur = dur, info = info, card = card }
	beam.run = run
	beamFrame(card.art, info, still and (info.still or 0) or 0)
	local peak = 0.85
	card:SetAlpha(still and peak or 0)
	card:Show()
	card:SetScript("OnUpdate", function()
		if beam.run ~= run then return end
		local t = clock() - run.start
		if t >= dur then beamStop() return end
		if run.still then return end
		local fr = math.min(info.count - 1, math.floor(t * info.fps))
		if fr ~= run.frame then
			run.frame = fr
			beamFrame(card.art, info, fr)
		end
		card:SetAlpha(peak * math.max(0, math.min(1, t / 0.1, (dur - t) / 0.2)))
	end)
	return run
end
function Mod.BeamRun() return beam.run end

-- the ride's summon arrived: once per ride
beamOnPortal = function(r, id)
	local key = id .. ":beam"
	if beam.seen[key] then return end
	beam.seen[key] = true
	local ok, err = pcall(FX.PlayBeam, r)
	if not ok then W.Error("fx beam", err) end
end

---------------------------------------------------------------------------
-- The VIG celebration: plays once when unlocked (replay = true to replay without saving).
-- Never in combat, never scales text or any ancestor of text.
---------------------------------------------------------------------------

local vigCard, vigRun, vigQueued = nil, nil, false

local function clamp01(x) if x < 0 then return 0 elseif x > 1 then return 1 end return x end
local function setAlpha(f, a) if f and f.SetAlpha then f:SetAlpha(a) end end

local function ensureSelfAfterVig()
	if not (W.Plates and type(W.Plates.EnsureSelf) == "function") then return end
	if type(W.InCombat) == "function" and W.InCombat() then
		if type(W.AfterCombat) == "function" then
			W.AfterCombat(function()
				if W.Plates and type(W.Plates.EnsureSelf) == "function" then pcall(W.Plates.EnsureSelf) end
			end)
		end
	else
		pcall(W.Plates.EnsureSelf)
	end
end

local function stopVigCard()
	if vigRun then
		local run = vigRun
		vigRun = nil
		if run.handle then pcall(run.handle.Stop, run.handle, true) end
		if run.selfCrown then
			run.selfCrown.alphaHold = nil
			setAlpha(run.selfCrown, 1)
		end
		if not run.replay and not run.selfShown and type(W.db) == "table" and W.db.vig == true then
			ensureSelfAfterVig()
		end
	end
	if vigCard then
		vigCard:SetScript("OnUpdate", nil)
		vigCard:Hide()
	end
end

local function buildVigCard(h)
	local T = W.Theme
	local card = CreateFrame("Frame", nil, UIParent)
	pcall(card.SetFrameStrata, card, "LOW")
	pcall(card.SetFrameLevel, card, 5)
	pcall(card.EnableMouse, card, false)
	card:SetAllPoints(UIParent)
	card:Hide()
	local halo = card:CreateTexture(nil, "BACKGROUND", nil, -2)
	pcall(halo.SetTexture, halo, "Interface\\AddOns\\Wuber\\Media\\glow")
	pcall(halo.SetBlendMode, halo, "BLEND")
	halo:SetVertexColor(0, 0, 0, 1)
	card.halo = halo
	local calmGlow = card:CreateTexture(nil, "BACKGROUND", nil, -1)
	pcall(calmGlow.SetTexture, calmGlow, "Interface\\AddOns\\Wuber\\Media\\fx\\parts")
	calmGlow:SetTexCoord(0, 128 / 512, 0, 128 / 256)
	pcall(calmGlow.SetBlendMode, calmGlow, "ADD")
	calmGlow:SetVertexColor(0.976, 0.773, 0.243, 1)
	calmGlow:Hide()
	card.calmGlow = calmGlow
	local crown = FX.Crown(card, math.floor(h * 0.22 + 0.5), "vig", "goldBig")
	card.crown = crown
	local streak = card:CreateTexture(nil, "OVERLAY", nil, 2)
	pcall(streak.SetTexture, streak, "Interface\\AddOns\\Wuber\\Media\\fx\\parts")
	streak:SetTexCoord(256 / 512, 384 / 512, 0, 128 / 256)
	pcall(streak.SetBlendMode, streak, "ADD")
	streak:SetVertexColor(1, 0.93, 0.70, 1)
	streak:Hide()
	card.streak = streak
	local kickerSize = (T and T.SIZE and T.SIZE.title) or 22
	local heroSize = (T and T.SIZE and T.SIZE.hero) or 40
	local kicker, title
	if T and type(T.Text) == "function" then
		kicker = T.Text(card, kickerSize, "amber", "CENTER", "bold")
		title = T.Text(card, heroSize, "goldLight", "CENTER", "bold")
	else
		kicker = card:CreateFontString(nil, "OVERLAY")
		title = card:CreateFontString(nil, "OVERLAY")
	end
	kicker:SetText(W.L["VIG"])
	title:SetText(W.L["Very Important Geezer"])
	card.kicker, card.title = kicker, title
	return card
end

local function stepVig(self)
	local run = vigRun
	if not run then
		self:SetScript("OnUpdate", nil)
		self:Hide()
		return
	end
	local t = clock() - run.start
	local h, cy, cs = run.h, run.cy, run.cs
	local kickerY = cy - cs * 0.5 - 34
	local titleY = kickerY - 50
	if run.calm then
		if t >= 3.7 then
			stopVigCard()
			return
		end
		local a = 1
		if t < 0.3 then a = clamp01(t / 0.3)
		elseif t > 3.3 then a = clamp01((3.7 - t) / 0.4) end
		setAlpha(self, a)
		return
	end
	if t >= 3.6 then
		stopVigCard()
		return
	end
	-- dark halo: 0.05..0.45 fade to 0.5
	if t >= 0.05 then
		setAlpha(self.halo, 0.5 * clamp01((t - 0.05) / 0.4))
		self.halo:Show()
	else
		setAlpha(self.halo, 0)
	end
	-- crown drop & settle
	if self.crown then
		if t < 0.10 then
			setAlpha(self.crown, 0)
		else
			setAlpha(self.crown, clamp01((t - 0.10) / 0.12))
			local off = 0
			if t < 0.55 then
				local s = clamp01((t - 0.10) / 0.45)
				off = 0.62 * h * (1 - s * s)
			elseif t < 1.05 then
				local u = t - 0.55
				off = -0.055 * cs * math.sin(math.pi * u / 0.22) * math.exp(-7 * u)
			end
			self.crown:ClearAllPoints()
			self.crown:SetPoint("CENTER", self, "CENTER", 0, cy + off)
		end
	end
	-- landing moment at 0.55 s: sound + chat once
	if t >= 0.55 and not run.landed then
		run.landed = true
		if type(W.Sound) == "function" then pcall(W.Sound, 888) end
		if type(W.Print) == "function" then pcall(W.Print, W.L["You are now a Very Important Geezer."]) end
	end
	-- kicker "VIG": 0.72..0.97 fade in + slide up 10
	if t >= 0.72 then
		local s = clamp01((t - 0.72) / 0.25)
		setAlpha(self.kicker, s)
		self.kicker:ClearAllPoints()
		self.kicker:SetPoint("CENTER", self, "CENTER", 0, kickerY - 10 * (1 - s))
	else
		setAlpha(self.kicker, 0)
	end
	-- title "Very Important Geezer": 0.85..1.15 fade in + slide up 14
	if t >= 0.85 then
		local s = clamp01((t - 0.85) / 0.30)
		setAlpha(self.title, s)
		self.title:ClearAllPoints()
		self.title:SetPoint("CENTER", self, "CENTER", 0, titleY - 14 * (1 - s))
	else
		setAlpha(self.title, 0)
	end
	-- light streak: 1.40..2.10
	if t >= 1.40 and t <= 2.10 then
		local s = clamp01((t - 1.40) / 0.70)
		setAlpha(self.streak, 0.9 * math.sin(math.pi * s))
		self.streak:ClearAllPoints()
		self.streak:SetPoint("CENTER", self, "CENTER", -250 + 500 * s, titleY - 9)
		self.streak:Show()
	else
		self.streak:Hide()
	end
	-- own gold crown fades in at 3.10 s
	if t >= 3.10 and not run.selfShown then
		run.selfShown = true
		if W.Plates and type(W.Plates.EnsureSelf) == "function" then pcall(W.Plates.EnsureSelf) end
		local sc = W.Plates and type(W.Plates.SelfCrown) == "function" and W.Plates.SelfCrown() or nil
		if sc then
			sc.alphaHold = true
			run.selfCrown = sc
		end
	end
	if run.selfCrown then
		if t < 3.10 then
			setAlpha(run.selfCrown, 0)
		else
			setAlpha(run.selfCrown, clamp01((t - 3.10) / 0.30))
		end
	end
	-- card fade out: 3.15..3.60
	if t >= 3.15 then
		setAlpha(self, clamp01((3.60 - t) / 0.45))
	else
		setAlpha(self, 1)
	end
end

local function playVig(replay)
	if not replay and W.db and W.db.vigSeen == true then return end
	if W.InCombat() then
		if not replay and not vigQueued and type(W.AfterCombat) == "function" then
			vigQueued = true
			W.AfterCombat(function()
				vigQueued = false
				FX.OnVig()
			end)
		end
		return
	end
	if not replay and FX.MomentHeld() then -- (a cast, a cinematic, a loading screen: a second later again)
		if not vigQueued then
			vigQueued = true
			W.After(1, function()
				vigQueued = false
				FX.OnVig()
			end)
		end
		return
	end
	if not replay and type(W.db) == "table" then W.db.vigSeen = true end
	stopVigCard()
	local h = W.Num(UIParent and UIParent.GetHeight and UIParent:GetHeight())
	if not h or h <= 0 then h = 768 end
	local cy, cs = h * 0.16, math.floor(h * 0.22 + 0.5)
	if not vigCard then vigCard = buildVigCard(h) end
	local card = vigCard
	local textW = math.max(320, math.floor(h * 0.9))
	card.kicker:SetWidth(textW)
	card.title:SetWidth(textW)
	card.kicker:SetText(W.L["VIG"])
	card.title:SetText(W.L["Very Important Geezer"])
	card.halo:SetSize(h * 1.25, h * 0.95)
	card.halo:ClearAllPoints()
	card.halo:SetPoint("CENTER", card, "CENTER", 0, cy - h * 0.07)
	card.streak:SetSize(h * 0.34, h * 0.05)
	card.streak:Hide()
	if card.crown and card.crown.SetCrownSize then card.crown:SetCrownSize(cs) end
	local handle = nil
	if Mod.Motion() == "full" then
		handle = burst("vig", { size = h * 0.66, y = cy, ownRandom = true })
	end
	local calm = handle == nil
	local kickerY = cy - cs * 0.5 - 34
	local titleY = kickerY - 50
	vigRun = { start = clock(), h = h, cy = cy, cs = cs, calm = calm, handle = handle, replay = replay }
	if calm then
		setAlpha(card.halo, 0.5)
		card.halo:Show()
		card.calmGlow:SetSize(h * 0.8, h * 0.8)
		card.calmGlow:ClearAllPoints()
		card.calmGlow:SetPoint("CENTER", card, "CENTER", 0, cy)
		setAlpha(card.calmGlow, 0.32)
		card.calmGlow:Show()
		if card.crown then
			if card.crown.SetStill then pcall(card.crown.SetStill, card.crown, true) end
			card.crown.pos = 0
			setAlpha(card.crown, 1)
			card.crown:ClearAllPoints()
			card.crown:SetPoint("CENTER", card, "CENTER", 0, cy)
			card.crown:Show()
		end
		setAlpha(card.kicker, 1)
		card.kicker:ClearAllPoints()
		card.kicker:SetPoint("CENTER", card, "CENTER", 0, kickerY)
		setAlpha(card.title, 1)
		card.title:ClearAllPoints()
		card.title:SetPoint("CENTER", card, "CENTER", 0, titleY)
		setAlpha(card, 0)
		card:Show()
		if type(W.Sound) == "function" then pcall(W.Sound, 888) end
		if type(W.Print) == "function" then pcall(W.Print, W.L["You are now a Very Important Geezer."]) end
		if not replay and W.Plates and type(W.Plates.EnsureSelf) == "function" then pcall(W.Plates.EnsureSelf) end
	else
		card.calmGlow:Hide()
		setAlpha(card.halo, 0)
		card.halo:Show()
		if card.crown then
			if card.crown.SetStill then pcall(card.crown.SetStill, card.crown, false) end
			setAlpha(card.crown, 0)
			card.crown:ClearAllPoints()
			card.crown:SetPoint("CENTER", card, "CENTER", 0, cy + 0.62 * h)
			card.crown:Show()
		end
		setAlpha(card.kicker, 0)
		setAlpha(card.title, 0)
		if not replay and W.Plates and type(W.Plates.SelfCrown) == "function" then
			local sc = W.Plates.SelfCrown()
			if sc and sc.selfKind == "vig" then
				sc.alphaHold = true
				vigRun.selfCrown = sc
				setAlpha(sc, 0)
			end
		end
		setAlpha(card, 0)
		card:Show()
	end
	card:SetScript("OnUpdate", function(self)
		local ok, err = pcall(stepVig, self)
		if not ok then
			W.Error("fx vig", err)
			stopVigCard()
		end
	end)
end

function FX.OnVig(replay)
	local ok, err = pcall(playVig, replay == true)
	if not ok then W.Error("fx vig", err) end
end
Mod.StopVig = stopVigCard
function Mod.VigCard() return vigCard end

---------------------------------------------------------------------------
-- (2.8.1) The BALLER MODE celebration: modeled on VIG, lands the 32-frame
-- 3D rotating Gold Aviator Shades with the golden burst, "BALLER MODE",
-- and "+5g". Never in combat, never scales text or any ancestor of text.
---------------------------------------------------------------------------

local baller = { COLS = 8, ROWS = 4, FRAMES = 32, DU = 1 / 8, DV = 1 / 4, SPIN = 1.2, DUR = 2.2, CALM_DUR = 0.6 }

local function ballerSetFrame(card, idx)
	if not (card and card.shades) then return end
	idx = idx % baller.FRAMES
	if card.shadesFrame == idx then return end
	card.shadesFrame = idx
	local col = idx % baller.COLS
	local row = math.floor(idx / baller.COLS)
	local u0 = col * baller.DU
	local v0 = row * baller.DV
	card.shades:SetTexCoord(u0, u0 + baller.DU, v0, v0 + baller.DV)
end

local function stopBallerCard()
	if baller.run then
		local run = baller.run
		baller.run = nil
		if run.handle then pcall(run.handle.Stop, run.handle, true) end
	end
	if baller.card then
		baller.card:SetScript("OnUpdate", nil)
		baller.card:Hide()
	end
end

local function buildBallerCard()
	local T = W.Theme
	local card = CreateFrame("Frame", nil, UIParent)
	pcall(card.SetFrameStrata, card, "LOW")
	pcall(card.SetFrameLevel, card, 5)
	pcall(card.EnableMouse, card, false)
	card:SetAllPoints(UIParent)
	card:Hide()
	local halo = card:CreateTexture(nil, "BACKGROUND", nil, -2)
	pcall(halo.SetTexture, halo, "Interface\\AddOns\\Wuber\\Media\\glow")
	pcall(halo.SetBlendMode, halo, "BLEND")
	halo:SetVertexColor(0, 0, 0, 1)
	card.halo = halo
	local calmGlow = card:CreateTexture(nil, "BACKGROUND", nil, -1)
	pcall(calmGlow.SetTexture, calmGlow, "Interface\\AddOns\\Wuber\\Media\\fx\\parts")
	calmGlow:SetTexCoord(0, 128 / 512, 0, 128 / 256)
	pcall(calmGlow.SetBlendMode, calmGlow, "ADD")
	calmGlow:SetVertexColor(0.976, 0.773, 0.243, 1)
	calmGlow:Hide()
	card.calmGlow = calmGlow
	local shades = card:CreateTexture(nil, "ARTWORK", nil, 1)
	pcall(shades.SetTexture, shades, W.BALLER_SHADES_TEX or "Interface\\AddOns\\Wuber\\Media\\fx\\baller_shades")
	card.shades = shades
	ballerSetFrame(card, 0)
	local streak = card:CreateTexture(nil, "OVERLAY", nil, 2)
	pcall(streak.SetTexture, streak, "Interface\\AddOns\\Wuber\\Media\\fx\\parts")
	streak:SetTexCoord(256 / 512, 384 / 512, 0, 128 / 256)
	pcall(streak.SetBlendMode, streak, "ADD")
	streak:SetVertexColor(1, 0.93, 0.70, 1)
	streak:Hide()
	card.streak = streak
	local kickerSize = (T and T.SIZE and T.SIZE.title) or 22
	local subSize = (T and T.SIZE and T.SIZE.hero) or 40
	local kicker, subline
	if T and type(T.Text) == "function" then
		kicker = T.Text(card, kickerSize, "amber", "CENTER", "bold")
		subline = T.Text(card, subSize, "goldLight", "CENTER", "bold")
	else
		kicker = card:CreateFontString(nil, "OVERLAY")
		subline = card:CreateFontString(nil, "OVERLAY")
	end
	kicker:SetText(W.L["BALLER MODE"])
	subline:SetText("+5g")
	card.kicker, card.subline = kicker, subline
	return card
end

local function stepBaller(self)
	local run = baller.run
	if not run then
		self:SetScript("OnUpdate", nil)
		self:Hide()
		return
	end
	local t = clock() - run.start
	local h, cy, cs = run.h, run.cy, run.cs
	local kickerY = cy - cs * 0.5 - 30
	local subY = kickerY - 46
	if run.calm then
		if t >= baller.CALM_DUR then
			stopBallerCard()
			return
		end
		ballerSetFrame(self, 0)
		local a = 1
		if t < 0.15 then a = clamp01(t / 0.15)
		elseif t > 0.40 then a = clamp01((baller.CALM_DUR - t) / 0.20) end
		setAlpha(self, a)
		return
	end
	if t >= baller.DUR then
		stopBallerCard()
		return
	end
	-- dark halo: 0.03..0.33 fade to 0.48
	if t >= 0.03 then
		setAlpha(self.halo, 0.48 * clamp01((t - 0.03) / 0.30))
		self.halo:Show()
	else
		setAlpha(self.halo, 0)
	end
	-- 32-frame 3D rotating shades drop & settle
	if self.shades then
		local frame = math.floor((t / baller.SPIN) * baller.FRAMES) % baller.FRAMES
		ballerSetFrame(self, frame)
		if t < 0.05 then
			setAlpha(self.shades, 0)
		else
			setAlpha(self.shades, clamp01((t - 0.05) / 0.12))
			local off = 0
			if t < 0.40 then
				local s = clamp01((t - 0.05) / 0.35)
				off = 0.55 * h * (1 - s * s)
			elseif t < 0.85 then
				local u = t - 0.40
				off = -0.055 * cs * math.sin(math.pi * u / 0.20) * math.exp(-7 * u)
			end
			self.shades:ClearAllPoints()
			self.shades:SetPoint("CENTER", self, "CENTER", 0, cy + off)
		end
	end
	-- kicker "BALLER MODE": 0.45..0.70 fade in + slide up 10 (no Scale on text)
	if t >= 0.45 then
		local s = clamp01((t - 0.45) / 0.25)
		setAlpha(self.kicker, s)
		self.kicker:ClearAllPoints()
		self.kicker:SetPoint("CENTER", self, "CENTER", 0, kickerY - 10 * (1 - s))
	else
		setAlpha(self.kicker, 0)
	end
	-- gold subline "+5g": 0.58..0.85 fade in + slide up 14 (no Scale on text)
	if t >= 0.58 then
		local s = clamp01((t - 0.58) / 0.27)
		setAlpha(self.subline, s)
		self.subline:ClearAllPoints()
		self.subline:SetPoint("CENTER", self, "CENTER", 0, subY - 14 * (1 - s))
	else
		setAlpha(self.subline, 0)
	end
	-- golden light streak: 0.95..1.55
	if t >= 0.95 and t <= 1.55 then
		local s = clamp01((t - 0.95) / 0.60)
		setAlpha(self.streak, 0.9 * math.sin(math.pi * s))
		self.streak:ClearAllPoints()
		self.streak:SetPoint("CENTER", self, "CENTER", -220 + 440 * s, subY - 6)
		self.streak:Show()
	else
		self.streak:Hide()
	end
	-- card fade out: 1.75..2.20
	if t >= 1.75 then
		setAlpha(self, clamp01((baller.DUR - t) / 0.45))
	else
		setAlpha(self, 1)
	end
end

local function playBaller()
	if FX.MomentHeld() or Mod.Motion() == "off" then return end
	stopBallerCard()
	local h = W.Num(UIParent and UIParent.GetHeight and UIParent:GetHeight())
	if not h or h <= 0 then h = 768 end
	local cy, cs = h * 0.16, math.floor(h * 0.22 + 0.5)
	if not baller.card then baller.card = buildBallerCard() end
	local card = baller.card
	local textW = math.max(320, math.floor(h * 0.9))
	card.kicker:SetWidth(textW)
	card.subline:SetWidth(textW)
	card.kicker:SetText(W.L["BALLER MODE"])
	card.subline:SetText("+5g")
	card.halo:SetSize(h * 1.15, h * 0.85)
	card.halo:ClearAllPoints()
	card.halo:SetPoint("CENTER", card, "CENTER", 0, cy - h * 0.06)
	card.shades:SetSize(cs, cs)
	card.shadesFrame = nil
	ballerSetFrame(card, 0)
	card.streak:SetSize(h * 0.34, h * 0.05)
	card.streak:Hide()
	local handle = nil
	if Mod.Motion() == "full" then
		handle = burst("vig", { size = h * 0.66, y = cy, ownRandom = true })
	end
	local calm = handle == nil
	local kickerY = cy - cs * 0.5 - 30
	local subY = kickerY - 46
	baller.run = { start = clock(), h = h, cy = cy, cs = cs, calm = calm, handle = handle }
	if calm then
		setAlpha(card.halo, 0.45)
		card.halo:Show()
		card.calmGlow:SetSize(h * 0.75, h * 0.75)
		card.calmGlow:ClearAllPoints()
		card.calmGlow:SetPoint("CENTER", card, "CENTER", 0, cy)
		setAlpha(card.calmGlow, 0.32)
		card.calmGlow:Show()
		ballerSetFrame(card, 0)
		setAlpha(card.shades, 1)
		card.shades:ClearAllPoints()
		card.shades:SetPoint("CENTER", card, "CENTER", 0, cy)
		card.shades:Show()
		setAlpha(card.kicker, 1)
		card.kicker:ClearAllPoints()
		card.kicker:SetPoint("CENTER", card, "CENTER", 0, kickerY)
		setAlpha(card.subline, 1)
		card.subline:ClearAllPoints()
		card.subline:SetPoint("CENTER", card, "CENTER", 0, subY)
		setAlpha(card, 0)
		card:Show()
	else
		card.calmGlow:Hide()
		setAlpha(card.halo, 0)
		card.halo:Show()
		setAlpha(card.shades, 0)
		card.shades:ClearAllPoints()
		card.shades:SetPoint("CENTER", card, "CENTER", 0, cy + 0.55 * h)
		card.shades:Show()
		setAlpha(card.kicker, 0)
		setAlpha(card.subline, 0)
		setAlpha(card, 0)
		card:Show()
	end
	card:SetScript("OnUpdate", function(self)
		local ok, err = pcall(stepBaller, self)
		if not ok then
			W.Error("fx baller", err)
			stopBallerCard()
		end
	end)
end

function FX.OnBaller()
	local ok, err = pcall(playBaller)
	if not ok then W.Error("fx baller", err) end
end
FX.StopBaller = stopBallerCard
Mod.StopBaller = stopBallerCard
Mod.BallerRun = function() return baller.run end
Mod.BallerCard = function() return baller.card end

---------------------------------------------------------------------------
-- (2.9.0) GLOW UP: the screens' atlas (W.GLOW.TEX, 256 x 64, tools/make_media.py --glowup) and its cells, so no other
-- file types a texcoord. FX.GlowBadge(texture, tier) puts a tier's badge (1..4: the five stars as a little crown, drawn at
-- 32 px, shown at 18 to 26 px) on a texture; FX.GlowSign(texture, state) the five-star sign ("off" | "lit" | "baller":
-- dark, gold, white-gold; 2:1). (The over-head stars are FX.Nameplates' own sheets, W.GLOW.ART.)
-- Both set the texture, its texcoords and a plain vertex colour; they return true, or false for an unknown tier/state.
---------------------------------------------------------------------------

-- [name] = { x, y, w, h } in atlas pixels (the atlas is GLOW_W x GLOW_H)
local GLOW_W, GLOW_H = 256, 64
FX.GLOW_CELLS = {
	sign_off = { 0, 0, 64, 32 }, sign_lit = { 64, 0, 64, 32 }, sign_baller = { 128, 0, 64, 32 },
	badge1 = { 0, 32, 32, 32 }, badge2 = { 32, 32, 32, 32 }, badge3 = { 64, 32, 32, 32 }, badge4 = { 96, 32, 32, 32 },
	chevron = { 192, 0, 32, 16 }, -- (the pay card's up arrow, white: tinted in code)
}

-- left, right, top, bottom of a named cell (nil for an unknown name)
function FX.GlowCoords(name)
	local c = FX.GLOW_CELLS[name]
	if not c then return nil end
	return c[1] / GLOW_W, (c[1] + c[3]) / GLOW_W, c[2] / GLOW_H, (c[2] + c[4]) / GLOW_H
end

local GLOW_SIGN_CELL = { off = "sign_off", lit = "sign_lit", baller = "sign_baller" }
local GLOW_BADGE_CELL = { "badge1", "badge2", "badge3", "badge4" }

local function glowCell(tex, name)
	if type(tex) ~= "table" or not name then return false end
	local tx = W.GLOW and W.GLOW.TEX or "Interface\\AddOns\\Wuber\\Media\\fx\\glow_ui"
	pcall(tex.SetTexture, tex, tx)
	pcall(tex.SetTexCoord, tex, FX.GlowCoords(name))
	pcall(tex.SetVertexColor, tex, 1, 1, 1, 1)
	return true
end

function FX.GlowBadge(tex, tier)
	return glowCell(tex, GLOW_BADGE_CELL[tonumber(tier) or 0])
end

function FX.GlowSign(tex, state)
	return glowCell(tex, GLOW_SIGN_CELL[state or ""])
end

---------------------------------------------------------------------------
-- (2.9.0) The GLOW UP moment, modelled on FX.OnBaller: FX.OnGlow(info, driverShortName). info = { side = "rider" |
-- "driver", tier = 1..4, wasTier = 0..4, up = true|nil, baller = true|nil }. A tier-up: the kicker (GLOW UP, or BALLER
-- GLOW UP) fades in and slides up 12 px with its line under it, both on one solid panel (no effect runs behind words),
-- the new tier's badge over it; gone by 2.0 s; the tier's sound (LIT and GLOWING bronze, BLAZING silver, SUPERNOVA
-- gold; W.db.sound, never in combat or an instance: W.QuietWhy). The driver also gets a gold toast (title and the
-- progress line), sent at once when the tier rises, outside the moment (GM.driverToast: never lost when the moment gives up). A rider's ride that keeps the tier: its line as a small toast only. No Scale on any frame with text;
-- Reduce motion or effects Light/Off: one 0.6 s fade. Never in combat; it waits its turn behind the paid flash, the
-- thanks and the BALLER card, and never opens over another Wuber card (UI.MayOpen); it gives up after GM.WAIT s.
-- The driver's side listens to DRIVE_GLOW here (why "tip"/"baller" with tier > wasTier); the rider's comes from Net.Rides.
---------------------------------------------------------------------------

local GM = { card = nil, run = nil, pending = nil, waiting = false, WAIT = 30, RETRY = 0.5, PAID_HOLD = 1.6, SLIDE = 12,
	DUR = 2.0, CALM = 0.6, BADGE = 56, SOUND = { "glow_up_bronze", "glow_up_bronze", "glow_up_silver", "glow_up_gold" } }

local function glowName(tier)
	local n = W.GLOW and W.GLOW.NAMES[tier]
	return n and W.L[n] or ""
end

-- the tier's sound (a tier-up on the driver's own screen and the paying rider's only)
function GM.sound(tier)
	local db = W.db
	local play = rawget(_G, "PlaySoundFile")
	if not (type(db) == "table" and db.sound and type(play) == "function") then return false end
	if W.QuietWhy() then return false end
	local name = GM.SOUND[tier]
	if not name then return false end
	return pcall(play, "Interface\\AddOns\\Wuber\\Media\\sound\\" .. name .. ".ogg", db.soundMaster == true and "Master" or "SFX")
end

function GM.stop()
	GM.run = nil
	local card = GM.card
	if card then
		if card.show then card.show:Stop() end
		if card.calm then card.calm:Stop() end
		card:Hide()
	end
end

function GM.build()
	local T = W.Theme
	local card = CreateFrame("Frame", nil, UIParent)
	pcall(card.SetFrameStrata, card, "LOW")
	pcall(card.SetFrameLevel, card, 5)
	pcall(card.EnableMouse, card, false)
	card:SetSize(420, 150)
	card:Hide()
	local glow = card:CreateTexture(nil, "BACKGROUND")
	pcall(glow.SetTexture, glow, "Interface\\AddOns\\Wuber\\Media\\glow")
	pcall(glow.SetBlendMode, glow, "ADD")
	glow:SetVertexColor(0.976, 0.773, 0.243, 0.6)
	glow:SetSize(GM.BADGE * 2, GM.BADGE * 2)
	glow:SetPoint("CENTER", card, "TOP", 0, -GM.BADGE / 2)
	card.glow = glow
	local badge = card:CreateTexture(nil, "ARTWORK")
	badge:SetSize(GM.BADGE, GM.BADGE)
	badge:SetPoint("TOP", card, "TOP", 0, 0)
	card.badge = badge
	-- the words sit on a solid panel under the badge (the glow ends above it)
	local panel = CreateFrame("Frame", nil, card)
	pcall(panel.EnableMouse, panel, false)
	panel:SetPoint("TOP", badge, "BOTTOM", 0, -6)
	panel:SetSize(320, 70)
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(panel)
	if not pcall(bg.SetColorTexture, bg, 0.07, 0.07, 0.09, 0.96) then
		pcall(bg.SetTexture, bg, "Interface\\AddOns\\Wuber\\Media\\rounded")
		bg:SetVertexColor(0.07, 0.07, 0.09, 0.96)
	end
	panel.bg = bg
	local kicker, line
	if T and type(T.Text) == "function" then
		kicker = T.Text(panel, "title", "amber", "CENTER", "bold")
		line = T.Text(panel, "heading", "white", "CENTER", "medium")
	else
		kicker = panel:CreateFontString(nil, "OVERLAY")
		line = panel:CreateFontString(nil, "OVERLAY")
	end
	kicker:SetPoint("TOP", panel, "TOP", 0, -10)
	line:SetPoint("TOP", kicker, "BOTTOM", 0, -6)
	card.panel, card.kicker, card.line = panel, kicker, line
	-- fade in and slide up GM.SLIDE px (Alpha and Translation only: this frame holds text), gone by GM.DUR
	local g = card:CreateAnimationGroup()
	local a = g:CreateAnimation("Alpha")
	a:SetFromAlpha(0) a:SetToAlpha(1) a:SetDuration(0.25) a:SetOrder(1)
	local tr = g:CreateAnimation("Translation")
	tr:SetOffset(0, GM.SLIDE) tr:SetDuration(0.25) tr:SetOrder(1) tr:SetSmoothing("OUT")
	a = g:CreateAnimation("Alpha")
	a:SetFromAlpha(1) a:SetToAlpha(0) a:SetDuration(0.4) a:SetStartDelay(GM.DUR - 0.25 - 0.4) a:SetOrder(2)
	g:SetToFinalAlpha(true)
	g:SetScript("OnFinished", GM.stop)
	card.show = g
	-- the calm one: one GM.CALM s fade
	g = card:CreateAnimationGroup()
	a = g:CreateAnimation("Alpha")
	a:SetFromAlpha(0) a:SetToAlpha(1) a:SetDuration(0.15) a:SetOrder(1)
	a = g:CreateAnimation("Alpha")
	a:SetFromAlpha(1) a:SetToAlpha(0) a:SetDuration(0.2) a:SetStartDelay(GM.CALM - 0.15 - 0.2) a:SetOrder(2)
	g:SetToFinalAlpha(true)
	g:SetScript("OnFinished", GM.stop)
	card.calm = g
	return card
end

-- what holds the moment back now (nil: it may play)
function GM.blocked()
	local held = FX.MomentHeld()
	if held then return held end
	if thanksRun or baller.run then return "card" end
	if FX.paidAt and clock() - FX.paidAt < GM.PAID_HOLD then return "paid" end
	local UI = W.UI
	if UI and type(UI.MayOpen) == "function" and not UI.MayOpen("milestone") then return "other" end
	return nil
end

function GM.play(p)
	local info, name = p.info, p.name
	local tier = info.tier
	GM.stop()
	GM.card = GM.card or GM.build()
	local card = GM.card
	local tierName = glowName(tier)
	FX.GlowBadge(card.badge, tier)
	card.kicker:SetText(info.baller and W.L["BALLER GLOW UP"] or W.L["GLOW UP"]) -- the card grows to the kicker (kw below), like a toast
	local line
	if info.side == "driver" then
		line = W.Lf("You're %s", tierName)
	else
		line = W.Lf("Your tip took %s to %s", name or "", tierName)
	end
	card.line:SetText(line)
	local kw = tonumber((pcall(card.kicker.GetStringWidth, card.kicker) and card.kicker:GetStringWidth())) or 0
	local lw = tonumber((pcall(card.line.GetStringWidth, card.line) and card.line:GetStringWidth())) or 0
	local kh = tonumber((pcall(card.kicker.GetStringHeight, card.kicker) and card.kicker:GetStringHeight())) or 22
	local lh = tonumber((pcall(card.line.GetStringHeight, card.line) and card.line:GetStringHeight())) or 16
	card.panel:SetSize(math.max(240, math.ceil(math.max(kw, lw)) + 40), math.ceil(kh + lh) + 26)
	local h = W.Num(UIParent and UIParent.GetHeight and UIParent:GetHeight())
	if not h or h <= 0 then h = 768 end
	card:ClearAllPoints()
	card:SetPoint("TOP", UIParent, "CENTER", 0, math.floor(h * 0.30) - GM.SLIDE)
	local calm = Mod.Motion() ~= "full"
	GM.run = { start = clock(), info = info, calm = calm, line = line }
	card:SetAlpha(0)
	card:Show()
	if calm then card.calm:Play() else card.show:Play() end
	GM.sound(tier)
	return GM.run
end

-- the driver's gold toast (title and the progress line), sent at once from GM.queue, OUTSIDE the moment: a moment that
-- waits behind a card that holds the screen (the realm-type question, UI.MayOpen) and gives up after GM.WAIT s never
-- takes the toast with it; toasts never wait for those cards
function GM.driverToast(info)
	local DR = W.Drive
	local okN, nextLine = false, nil
	if type(DR) == "table" and type(DR.GlowNext) == "function" and type(DR.GlowInfo) == "function" then
		okN, nextLine = pcall(function() return DR.GlowNext(DR.GlowInfo()) end)
	end
	if not okN or type(nextLine) ~= "string" then nextLine = nil end
	local text = W.Lf("GLOW UP: you're %s", glowName(info.tier)) .. (nextLine and ("\n" .. nextLine) or "")
	if W.UI and type(W.UI.Toast) == "function" then W.UI.Toast(text, "paid") return true end
	return false
end

function GM.try()
	GM.waiting = false
	local p = GM.pending
	if not p then return end
	-- (2.9.5) a talk with an NPC that hides the interface (UI.NpcWindowUp) does not use up the wait
	if W.UI and type(W.UI.NpcWindowUp) == "function" and W.UI.NpcWindowUp() then p.at = clock() end
	if clock() - p.at > GM.WAIT then GM.pending = nil return end
	if GM.blocked() then
		GM.waiting = true
		W.After(GM.RETRY, GM.try)
		return
	end
	GM.pending = nil
	local ok, err = pcall(GM.play, p)
	if not ok then W.Error("fx glow", err) GM.stop() end
end

function GM.queue(info, name)
	if type(info) ~= "table" then return nil end
	local tier = tonumber(info.tier)
	if not tier or tier < 1 or tier > 4 then return nil end
	if info.side == "rider" and not info.up then
		-- the same tier: the line as a small toast only (no kicker, no sound)
		local text = W.Lf("Your tip keeps %s %s", name or "", glowName(tier))
		if W.UI and type(W.UI.Toast) == "function" then W.UI.Toast(text, "paid") end
		return "toast"
	end
	if info.side == "driver" then GM.driverToast(info) end -- (never lost with a moment that gives up)
	GM.pending = { info = info, name = name, at = clock() }
	if not GM.waiting then GM.try() end
	return "queued"
end

function FX.OnGlow(info, driverShortName)
	local ok, res = pcall(GM.queue, info, driverShortName)
	if not ok then W.Error("fx glow", res) return nil end
	return res
end
Mod.GlowRun = function() return GM.run end
Mod.GlowCard = function() return GM.card end
Mod.GlowPending = function() return GM.pending end
Mod.StopGlow = GM.stop
Mod.GLOW_MOMENT = GM

-- the driver's own tier-up (Drive.Glow fires DRIVE_GLOW only while "Show my GLOW UP" is on)
W.Listen("DRIVE_GLOW", function(tier, was, why)
	tier, was = tonumber(tier) or 0, tonumber(was) or 0
	if (why == "tip" or why == "baller") and tier > was then
		FX.OnGlow({ side = "driver", tier = tier, wasTier = was, up = true, baller = why == "baller" or nil })
	end
end)

W.Listen("RIDE", function(r) FX.OnRide(r) end)
W.Listen("RATING", function(id, name, stars) FX.OnRating(id, name, stars) end)
W.Listen("PAID", function(id) FX.OnPaid(id) end) -- if NET ever fires it
W.Listen("GIFTED", function(r) FX.OnPaid("gift:" .. tostring(r.id)) end) -- (2.7.0) the approved paid flash
W.Listen("DRIVE_RITUAL", function(...) FX.OnDriveRitual(...) end)
W.Listen("DRIVE_PAID", function(...) FX.OnDrivePaid(...) end)
W.Listen("DRIVE_PAID", goalAfterPaid) -- (2.6.5) Tonight's goal
W.On("GROUP_ROSTER_UPDATE", function() if thanksPending then thanksTry() end end) -- (2.6.5) the rider left the driver's group
W.On("PLAYER_REGEN_ENABLED", function() if thanksPending then W.After(0.5, thanksTry) end end)
-- Effects (fx) or Reduce motion (FX.Mode reads "off" while it is on): every flipbook on screen takes the new mode now
W.Listen("SETTINGS", function(key)
	if key == nil or key == "fx" or key == "reduceMotion" then FX.Refresh() end
end)

W.On("PLAYER_LEAVING_WORLD", function() loading = true end)
W.On("PLAYER_ENTERING_WORLD", function()
	loading = false
	stopBallerCard()
	if pendingArrival then
		W.After(0.3, function()
			if pendingArrival and not loading then playArrival() end
		end)
	end
	if type(W.db) == "table" and W.db.vig == true and not W.db.vigSeen then
		W.After(0.3, function()
			if not loading and type(W.db) == "table" and W.db.vig == true and not W.db.vigSeen then FX.OnVig() end
		end)
	end
end)
W.On("PLAYER_REGEN_DISABLED", function()
	FX.StopAll(true)
	stopVigCard()
	stopBallerCard()
	thanksStop()
	beamStop()
	GM.stop() -- (2.9.0) the GLOW UP moment: never in combat (a waiting one tries again after it)
end)

-- The driver's "paid" stage goes out through W.SendStage (Driver.lua and WuberAPI.Status
-- both call it): a small burst on the driver's screen once per ride.
local function hookSendStage()
	local orig = W.SendStage
	if type(orig) ~= "function" or FX.sendStageHooked then return end
	FX.sendStageHooked = true
	W.SendStage = function(id, stage, buyer, ...)
		local a, b, c = orig(id, stage, buyer, ...)
		if stage == "paid" and a then
			local ok, err = pcall(FX.OnPaid, id, buyer)
			if not ok then W.Error("fx paid", err) end
		end
		return a, b, c
	end
end
hookSendStage()

-- a ride restored after /reload must not replay its moments. Net.Inbox calls this just before it restores
-- the ride (its login handler runs before this module's, and the restore fires RIDE at once).
function Mod.markRestored()
	local saved = W.db and W.db.ride
	if type(saved) == "table" and saved.id ~= nil then
		local id = tostring(saved.id)
		if saved.state == "portal" or AFTER_ARRIVED[saved.state] then seen[id .. ":portal"] = true beam.seen[id .. ":beam"] = true end -- (a ride only asked for still plays its portal later)
		if AFTER_ARRIVED[saved.state] then seen[id .. ":arrived"] = true end
		if saved.state ~= "requesting" then seen[id .. ":accepted"] = true end
		if saved.state == "done" then thanksSeen[id] = true end -- (a thanks never comes back with a /reload)
	end
end

W.OnLogin(function()
	hookSendStage()
	Mod.markRestored()
end)
