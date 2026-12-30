-- Module: FX.Moments
-- Purpose: when effects play: the ride's screen moments, paid/rating bursts, combat and loading stops, the
--   W.SendStage hook.
-- API: FX.OnRide, FX.OnPaid, FX.OnDrivePaid, FX.FareRun, FX.OnRating, FX.OnDriveRitual (gold portal on a founder's or VIG's own cast), FX.OnVig,
--   FX.OnBaller, FX.StopBaller, FX.OnGoalCheck, FX.RiderGold (2.6.5: Tonight's goal, the rider's own gold),
--   FX.OnGlow, FX.GlowBadge, FX.GlowSign, FX.GlowCoords, FX.GLOW_CELLS (2.9.0 GLOW UP: the moment and the atlas's cells), FX.MomentHeld (3.0.0)
-- Internals: Mod.markRestored (called by Net.Inbox before the ride is restored); Mod.bookingTaken; Mod.StopVig, Mod.StopBaller, Mod.BallerRun, Mod.BallerCard;
--   Mod.GlowRun, Mod.GlowCard, Mod.GlowPending, Mod.StopGlow, Mod.GLOW_MOMENT (2.9.0), Mod.GlowSaid; Mod.PLAY_IN_CALM, Mod.Motion, Mod.ScreenCard, Mod.Light (3.0.0)
-- Uses: (none)
-- Later: UI.Gift (Up)
-- Events: listens Listen RIDE, Listen DRIVE_RITUAL, Listen DRIVE_GLOW, Listen RATING, Listen PAID, Listen DRIVE_PAID, Listen SETTINGS, On
--   PLAYER_LEAVING_WORLD, On PLAYER_ENTERING_WORLD, On PLAYER_REGEN_DISABLED, On
--   UNIT_SPELLCAST_START, On UNIT_SPELLCAST_CHANNEL_START, login; fires (none); wraps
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
-- too. The rider's own portal and arrival and the light of a caster's own summon do not ask for a cast: they are that cast.
function FX.MomentHeld()
	if W.InCombat() then return "combat" end
	if loading then return "loading" end
	if FX.CinematicPlaying and FX.CinematicPlaying() then return "cinematic" end
	if casting() then return "cast" end
	return nil
end

-- THE OWNER'S OPEN QUESTION, in this one place: do the big moments play while the effects are set to Calm (saved as "light")?
-- false, as in 2.9: a short calm GLOW UP, BALLER MODE and crown, and no burst behind them.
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
-- What the moments over the game's screen share. They stand on LOW, under every window, and take no click.
---------------------------------------------------------------------------

local MEDIA = "Interface\\AddOns\\Wuber\\Media\\"
local GOLD, SHINE = { 0.976, 0.773, 0.243 }, { 1, 0.93, 0.70 } -- (light, in every theme the same)

local function screenHeight()
	local h = W.Num(UIParent and UIParent.GetHeight and UIParent:GetHeight())
	return h and h > 0 and h or 768
end

local function screenCard(level)
	local card = CreateFrame("Frame", nil, UIParent)
	pcall(card.SetFrameStrata, card, "LOW")
	pcall(card.SetFrameLevel, card, level)
	pcall(card.EnableMouse, card, false)
	card:Hide()
	return card
end

-- a picture of light, or of dark: file under Media, its part of the sheet (left, right, top, bottom), ADD or BLEND
local function light(host, layer, sub, file, coords, blend, c)
	local t = host:CreateTexture(nil, layer, nil, sub)
	pcall(t.SetTexture, t, MEDIA .. file)
	if coords then t:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
	pcall(t.SetBlendMode, t, blend)
	t:SetVertexColor(c[1], c[2], c[3], 1)
	return t
end
Mod.ScreenCard, Mod.Light = screenCard, light -- (UI.Gift's card is one of them too)
local BLOOM, STREAK = { 0, 0.25, 0, 0.5 }, { 0.5, 0.75, 0, 0.5 } -- fx/parts: the round light, the streak

-- The words stand on one plate, as wide as they are, so no light ever runs behind a word. lines: { size =, tone =, weight = } from the top
-- down; plate.lines are the texts, plate:Lay(least) sizes it (least: how wide its words may stand at least). edge: a line in that colour.
-- head: the room it keeps free over its words, for a picture.
-- The plate fades and slides as a whole; nothing with words in it is ever scaled.
local PLATE = { side = 26, top = 16, gap = 4, slide = 12 }
local function newPlate(card, lines, edge, head)
	local T = W.Theme
	local p = CreateFrame("Frame", nil, card)
	pcall(p.EnableMouse, p, false)
	p.glass = T.Card(p, 100, 60, { kind = "float" })
	p.glass:SetAllPoints(p)
	if edge then p.glass.border:Even(edge, 0.9) end
	p.lines = {}
	for i, line in ipairs(lines) do p.lines[i] = T.Text(p.glass, line.size, line.tone, "CENTER", line.weight) end
	function p.Lay(self, least)
		local most = math.max(least, screenHeight() * 0.9)
		local wide, y = least, PLATE.top + (head or 0)
		for _, fs in ipairs(self.lines) do wide = math.max(wide, math.ceil(T.FitWidth(fs, fs:GetText() or ""))) end
		wide = math.min(wide, most)
		for _, fs in ipairs(self.lines) do
			local on = (fs:GetText() or "") ~= ""
			fs:SetShown(on)
			if on then
				local h = T.FitPart(fs, wide)
				fs:SetWidth(wide)
				fs:ClearAllPoints()
				fs:SetPoint("TOP", self, "TOP", 0, -y)
				y = y + h + PLATE.gap
			end
		end
		self:SetSize(wide + 2 * PLATE.side, y - PLATE.gap + PLATE.top)
	end
	return p
end

---------------------------------------------------------------------------
-- The ride's screen moments (rider) and the driver's bursts
---------------------------------------------------------------------------

local seen = {}         -- [rideId .. ":" .. state] = true: each moment once
local pendingArrival = nil
local portalHandle = nil
local AFTER_ARRIVED = { arrived = true, paying = true, done = true }

-- founder's or VIG's gold summon (Net.Portal decides; any doubt or a missing check: violet)
local function isGold(r, what)
	local f = W.GoldSummon or W.FounderSummon
	if type(f) ~= "function" then return false end
	local ok, res = pcall(f, r, what)
	return ok and res == true
end

local pendingGold = false

-- (2.6.5) the rider's own moments (arrival, ride milestones) are gold too when the rider is a VIG or a founder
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
	if state == "portal" then
		local key = id .. ":portal"
		if not seen[key] then
			seen[key] = true
			portalHandle = burst("portal_open", { loop = true, hold = 3, gold = isGold(r) or nil })
		end
	elseif AFTER_ARRIVED[state] then
		if portalHandle then
			pcall(portalHandle.Stop, portalHandle)
			portalHandle = nil
		end
		local key = id .. ":arrived"
		if not seen[key] then
			seen[key] = true
			local byDriver = isGold(r, "arrival") -- the arrival also needs the game's own summoner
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

local FARE_LADDER = { "fare1", "fare2", "fare3", "fare4", "fare5", "fare6" } -- (the next two are the ready check and the raid warning: false alarms in a trade)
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

-- the rider's gift is on the screen (UI.Gift): the other moments wait for its end
local function giftMod() return W.modules["UI.Gift"] and W.Mod("UI.Gift") or nil end
local function giftUp()
	local G = giftMod()
	return G ~= nil and G.Up() == true
end

---------------------------------------------------------------------------
-- The VIG celebration: plays once when unlocked (replay = true to replay without saving).
-- Never in combat, never scales text or any ancestor of text.
---------------------------------------------------------------------------

local vigCard, vigRun, vigQueued = nil, nil, false

local function clamp01(x) if x < 0 then return 0 elseif x > 1 then return 1 end return x end
local function setAlpha(f, a) if f and f.SetAlpha then f:SetAlpha(a) end end

-- The stage of the two that land from above (the crown, the shades): a soft dark round it, the light of the calm version, the plate with
-- its words under it and the streak of light that runs along the plate's upper edge.
local LAND = { down = 8, dark = 0.5 }
local function landing(card, lines)
	card:SetAllPoints(UIParent)
	card.halo = light(card, "BACKGROUND", -2, "glow", nil, "BLEND", { 0, 0, 0 })
	card.calmGlow = light(card, "BACKGROUND", -1, "fx\\parts", BLOOM, "ADD", GOLD)
	card.calmGlow:Hide()
	card.plate = newPlate(card, lines, "gold")
	card.shine = CreateFrame("Frame", nil, card) -- (over the plate's edge)
	card.shine:SetFrameLevel(card.plate.glass:GetFrameLevel() + 2)
	card.streak = light(card.shine, "OVERLAY", 2, "fx\\parts", STREAK, "ADD", SHINE)
	card.streak:Hide()
	return card
end
-- where the plate stands: 0 a step lower and unseen .. 1 in its place
local function landPlate(card, run, k)
	setAlpha(card.plate, k)
	card.plate:ClearAllPoints()
	card.plate:SetPoint("TOP", card, "CENTER", 0, run.cy - run.cs * 0.5 - LAND.down - PLATE.slide * (1 - k))
end
local function streakAt(card, t, from, seconds)
	local k = (t - from) / seconds
	if k < 0 or k > 1 then card.streak:Hide() return end
	setAlpha(card.streak, 0.9 * math.sin(math.pi * k))
	card.streak:ClearAllPoints()
	-- (from one round corner to the other: past them it would run on in the air)
	local way = card.plate:GetWidth() - 2 * PLATE.side - card.streak:GetWidth()
	card.streak:SetPoint("CENTER", card.plate, "TOP", math.max(0, way) * (k - 0.5), 0)
	card.streak:Show()
end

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
		if not run.replay and not run.selfShown and W.VigFlag() then
			ensureSelfAfterVig()
		end
	end
	if vigCard then
		vigCard:SetScript("OnUpdate", nil)
		vigCard:Hide()
	end
end

local function buildVigCard(h)
	local card = landing(screenCard(5), { { size = "title", tone = "amber", weight = "bold" }, { size = "hero", tone = "goldLight", weight = "bold" } })
	card.crown = FX.Crown(card, math.floor(h * 0.22 + 0.5), "vig", "goldBig")
	card.kicker, card.title = card.plate.lines[1], card.plate.lines[2]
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
		setAlpha(self.halo, LAND.dark * clamp01((t - 0.05) / 0.4))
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
	-- the plate with "VIG" and "Very Important Geezer": 0.72..1.02, and the light along its edge
	landPlate(self, run, clamp01((t - 0.72) / 0.30))
	streakAt(self, t, 1.30, 0.80)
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
	local h = screenHeight()
	local cy, cs = h * 0.16, math.floor(h * 0.22 + 0.5)
	if not vigCard then vigCard = buildVigCard(h) end
	local card = vigCard
	card.kicker:SetText(W.L["VIG"])
	card.title:SetText(W.L["Very Important Geezer"])
	card.plate:Lay(320)
	card.halo:SetSize(h * 1.25, h * 0.95)
	card.halo:ClearAllPoints()
	card.halo:SetPoint("CENTER", card, "CENTER", 0, cy - h * 0.07)
	card.streak:SetSize(math.min(h * 0.34, card.plate:GetWidth() * 0.6), h * 0.025)
	card.streak:Hide()
	if card.crown and card.crown.SetCrownSize then card.crown:SetCrownSize(cs) end
	local handle = nil
	if Mod.Motion() == "full" then
		handle = burst("vig", { size = h * 0.66, y = cy, ownRandom = true })
	end
	local calm = handle == nil
	vigRun = { start = clock(), h = h, cy = cy, cs = cs, calm = calm, handle = handle, replay = replay }
	if calm then
		setAlpha(card.halo, LAND.dark)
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
		landPlate(card, vigRun, 1)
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
		landPlate(card, vigRun, 0)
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

local baller = { COLS = 8, ROWS = 4, FRAMES = 32, DU = 1 / 8, DV = 1 / 4, SPIN = 1.2, DUR = 2.2, CALM_DUR = 3.0 } -- (CALM_DUR: a still card has to be read, 0.6 before 3.0.0)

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
	local card = landing(screenCard(5), { { size = "title", tone = "amber", weight = "bold" }, { size = "hero", tone = "goldLight", weight = "bold" } })
	card.shades = card:CreateTexture(nil, "ARTWORK", nil, 1)
	pcall(card.shades.SetTexture, card.shades, W.BALLER_SHADES_TEX or MEDIA .. "fx\\baller_shades")
	ballerSetFrame(card, 0)
	card.kicker, card.subline = card.plate.lines[1], card.plate.lines[2]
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
	if run.calm then
		if t >= baller.CALM_DUR then
			stopBallerCard()
			return
		end
		ballerSetFrame(self, 0)
		local a = 1
		if t < 0.15 then a = clamp01(t / 0.15)
		elseif t > baller.CALM_DUR - 0.20 then a = clamp01((baller.CALM_DUR - t) / 0.20) end
		setAlpha(self, a)
		return
	end
	if t >= baller.DUR then
		stopBallerCard()
		return
	end
	-- dark halo: 0.03..0.33 fade to 0.48
	if t >= 0.03 then
		setAlpha(self.halo, LAND.dark * clamp01((t - 0.03) / 0.30))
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
	-- the plate with "BALLER MODE" and "+5g": 0.45..0.75, and the light along its edge
	landPlate(self, run, clamp01((t - 0.45) / 0.30))
	streakAt(self, t, 0.90, 0.65)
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
	local h = screenHeight()
	local cy, cs = h * 0.16, math.floor(h * 0.22 + 0.5)
	if not baller.card then baller.card = buildBallerCard() end
	local card = baller.card
	card.kicker:SetText(W.L["BALLER MODE"])
	card.subline:SetText("+5g")
	card.plate:Lay(200)
	card.halo:SetSize(h * 1.15, h * 0.85)
	card.halo:ClearAllPoints()
	card.halo:SetPoint("CENTER", card, "CENTER", 0, cy - h * 0.06)
	card.shades:SetSize(cs, cs)
	card.shadesFrame = nil
	ballerSetFrame(card, 0)
	card.streak:SetSize(math.min(h * 0.34, card.plate:GetWidth() * 0.6), h * 0.025)
	card.streak:Hide()
	local handle = nil
	if Mod.Motion() == "full" then
		handle = burst("vig", { size = h * 0.66, y = cy, ownRandom = true })
	end
	local calm = handle == nil
	baller.run = { start = clock(), h = h, cy = cy, cs = cs, calm = calm, handle = handle }
	if calm then
		setAlpha(card.halo, LAND.dark)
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
		landPlate(card, baller.run, 1)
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
		landPlate(card, baller.run, 0)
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
	W.Sound("baller") -- (the answer to the player's own click, also while no card may show)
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
-- "driver", tier = 1..4, wasTier = 0..4, up = true|nil, baller = true|nil, from, sum = who paid the driver and how much }.
-- The RIDER's tier-up: the kicker (GLOW UP, or BALLER GLOW UP) fades in and slides up 12 px with its line under it, both on one plate of
-- glass (3.0.0; no effect runs behind words), over them the new tier's badge in a golden portal, on a dark disc so that its gold can be
-- read; gone by 2.0 s; the tier's sound (LIT and GLOWING bronze, BLAZING silver, SUPERNOVA gold; W.db.sound, never in combat or an
-- instance: W.QuietWhy). A ride that keeps the tier: its line as a small toast only. No Scale on any frame with text;
-- Reduce motion or effects Light/Off: it stands still for GM.CALM s, faded in and out, and goes at once when a fight or a cast begins.
-- Never in combat; it waits its turn behind the paid flash and the BALLER card, and never opens over another Wuber card (UI.MayOpen); it
-- gives up after GM.WAIT s.
-- The DRIVER's tier-up (3.0.0): one gold toast says all of it, who paid, how much and the new tier, in place of the fare's own toast
-- (UI.Driver.Mini asks Mod.GlowSaid), at once and in a fight too; the tier's sound follows the coin's. No card.
-- The driver's side listens to DRIVE_GLOW here (why "tip"/"baller" with tier > wasTier); the rider's comes from Net.Rides.
---------------------------------------------------------------------------

local GM = { card = nil, run = nil, pending = nil, waiting = false, WAIT = 30, RETRY = 0.5, PAID_HOLD = 1.6, SLIDE = 12,
	DUR = 2.0, CALM = 3.0, PORTAL = 136, DISC = 76, BADGE = 56, SOUND = { "glow_up_bronze", "glow_up_bronze", "glow_up_silver", "glow_up_gold" } }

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
		if card.out then card.out:Stop() end
		if card.calm then card.calm:Stop() end
		card:Hide()
	end
end

function GM.build()
	-- one plate: the tier's badge in a golden portal, its words under it
	local card = screenCard(5)
	card.panel = newPlate(card, { { size = "title", tone = "amber", weight = "bold" }, { size = "body", tone = "white", weight = "medium" } }, "gold", GM.PORTAL + 8)
	card.panel:SetPoint("TOP", card, "TOP", 0, 0)
	card.panel.bg = card.panel.glass
	card.kicker, card.line = card.panel.lines[1], card.panel.lines[2]
	card.portal = FX.Portal(card.panel.glass, GM.PORTAL, { ring = true })
	card.portal:SetPoint("TOP", card.panel, "TOP", 0, -PLATE.top)
	card.portal:Set({ colour = "founder" })
	-- (the stars are gold too: they stand on a dark disc of their own)
	local over = CreateFrame("Frame", nil, card.panel.glass)
	over:SetFrameLevel(card.portal:GetFrameLevel() + 6)
	over:SetAllPoints(card.portal)
	card.disc = W.Theme.Circle(over, GM.DISC, { 0.075, 0.06, 0.13 }, "ARTWORK")
	card.disc:SetPoint("CENTER", over, "CENTER", 0, 0)
	card.badge = over:CreateTexture(nil, "OVERLAY")
	card.badge:SetSize(GM.BADGE, GM.BADGE)
	card.badge:SetPoint("CENTER", over, "CENTER", 0, 0)
	-- fade in and slide up GM.SLIDE px (Alpha and Translation only: this frame holds text), gone by GM.DUR
	local g = card:CreateAnimationGroup()
	local a = g:CreateAnimation("Alpha")
	a:SetFromAlpha(0) a:SetToAlpha(1) a:SetDuration(0.25) a:SetOrder(1)
	local tr = g:CreateAnimation("Translation")
	tr:SetOffset(0, GM.SLIDE) tr:SetDuration(0.25) tr:SetOrder(1) tr:SetSmoothing("OUT")
	g:SetScript("OnFinished", function() GM.place(card, 0) end) -- (the game takes the slide back when its group ends: it stands there now)
	card.show = g
	-- (the fade out is a group of its own: while one plays, the game takes no other strength for the lights of any portal inside it)
	g = card:CreateAnimationGroup()
	a = g:CreateAnimation("Alpha")
	a:SetFromAlpha(1) a:SetToAlpha(0) a:SetDuration(0.4)
	g:SetToFinalAlpha(true)
	g:SetScript("OnFinished", GM.stop)
	card.out = g
	-- the calm one: it fades in, stands GM.CALM s in all, and fades out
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
	if baller.run or giftUp() then return "card" end
	if FX.paidAt and clock() - FX.paidAt < GM.PAID_HOLD then return "paid" end
	local UI = W.UI
	if UI and type(UI.MayOpen) == "function" and not UI.MayOpen("milestone") then return "other" end
	return nil
end

-- where it stands: below: so far under the place it comes to rest at
function GM.place(card, below)
	card:ClearAllPoints()
	card:SetPoint("TOP", UIParent, "CENTER", 0, math.floor(screenHeight() * 0.37) - below)
end

function GM.play(p)
	local info, name = p.info, p.name
	local tier = info.tier
	GM.stop()
	GM.card = GM.card or GM.build()
	local card = GM.card
	local tierName = glowName(tier)
	FX.GlowBadge(card.badge, tier)
	card.kicker:SetText(info.baller and W.L["BALLER GLOW UP"] or W.L["GLOW UP"])
	local line = W.Lf("Your tip took %s to %s", name or "", tierName)
	card.line:SetText(line)
	card.panel:Lay(200)
	card:SetSize(card.panel:GetWidth(), card.panel:GetHeight())
	local calm = Mod.Motion() ~= "full"
	GM.place(card, GM.SLIDE)
	GM.run = { start = clock(), info = info, calm = calm, line = line }
	card:SetAlpha(1) -- (the fade begins at nothing by itself)
	card.portal:Set({ open = calm and 1 or 0 })
	if calm then card.portal:Stop() else card.portal:Play() end -- (calm: it stands still, whatever else may move)
	card:Show()
	if not calm then card.portal:Set({ open = 1 }) end
	if calm then
		card.calm:Play()
	else
		card.show:Play()
		local run = GM.run
		W.After(GM.DUR - 0.4, function() if GM.run == run then card.out:Play() end end)
	end
	GM.sound(tier)
	return GM.run
end

-- the driver's gold toast: the title, the payment it came with and the progress line
function GM.driverToast(info)
	local DR = W.Drive
	local okN, nextLine = false, nil
	if type(DR) == "table" and type(DR.GlowNext) == "function" and type(DR.GlowInfo) == "function" then
		okN, nextLine = pcall(function() return DR.GlowNext(DR.GlowInfo()) end)
	end
	if not okN or type(nextLine) ~= "string" then nextLine = nil end
	local lines = { W.Lf("GLOW UP: you're %s", glowName(info.tier)) }
	local sum = W.Num(info.sum) or 0
	if sum > 0 then
		lines[2] = "+" .. W.Lf("%s from %s", W.Money(sum), W.ShowName(W.Str(info.from) or "", "rider"))
		GM.said = { from = W.Key(info.from), sum = sum, at = clock() }
	end
	lines[#lines + 1] = nextLine
	W.After(GM.PAID_HOLD, function() if not FX.MomentHeld() then GM.sound(info.tier) end end)
	if W.UI.Toast(table.concat(lines, "\n"), "paid") and sum > 0 then DR.FareTold() end
	return true
end
-- whether that toast was just asked for with this payment in it: then the fare needs none of its own
function Mod.GlowSaid(name, copper)
	local said = GM.said
	return said ~= nil and said.at == clock() and said.sum == copper and said.from == W.Key(name)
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
	if info.side == "driver" then
		GM.driverToast(info)
		return "toast"
	end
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
W.Listen("DRIVE_GLOW", function(tier, was, why, from, sum)
	tier, was = tonumber(tier) or 0, tonumber(was) or 0
	if (why == "tip" or why == "baller") and tier > was then
		FX.OnGlow({ side = "driver", tier = tier, wasTier = was, up = true, baller = why == "baller" or nil, from = from, sum = sum })
	end
end)

W.Listen("RIDE", function(r) FX.OnRide(r) end)
W.Listen("RATING", function(id, name, stars) FX.OnRating(id, name, stars) end)
W.Listen("PAID", function(id) FX.OnPaid(id) end) -- if NET ever fires it
-- (a gifted ride has its own moment: UI.Gift; until the restart that brings that file, the paid flash of before)
W.Listen("GIFTED", function(r) if not giftMod() and not r.guildRide then FX.OnPaid("gift:" .. tostring(r.id)) end end)
W.Listen("DRIVE_RITUAL", function(...) FX.OnDriveRitual(...) end)
W.Listen("DRIVE_PAID", function(...) FX.OnDrivePaid(...) end)
W.Listen("DRIVE_PAID", goalAfterPaid) -- (2.6.5) Tonight's goal
-- Effects (fx) or Reduce motion (FX.Mode reads "off" while it is on): every flipbook on screen takes the new mode now
W.Listen("SETTINGS", function(key)
	if key == nil or key == "fx" or key == "reduceMotion" then FX.Refresh() end
end)

W.On("PLAYER_LEAVING_WORLD", function() loading = true end)
W.On("PLAYER_ENTERING_WORLD", function()
	loading = false
	stopVigCard()
	stopBallerCard()
	GM.stop()
	if pendingArrival then
		W.After(0.3, function()
			if pendingArrival and not loading then playArrival() end
		end)
	end
	if type(W.db) == "table" and W.VigFlag() and not W.db.vigSeen then
		W.After(0.3, function()
			if not loading and type(W.db) == "table" and W.VigFlag() and not W.db.vigSeen then FX.OnVig() end
		end)
	end
end)
W.On("PLAYER_REGEN_DISABLED", function()
	FX.StopAll(true)
	stopVigCard()
	stopBallerCard()
	GM.stop() -- (2.9.0) the GLOW UP moment: never in combat (a waiting one tries again after it)
end)

-- (3.0.0) in Calm and with Reduce motion GLOW UP and BALLER MODE stand for 3 s, long enough to read: a cast of this player's takes them away
-- at once, as a fight does above
local function castBegins(unit)
	if W.Plain(unit) ~= "player" then return end
	if baller.run and baller.run.calm then stopBallerCard() end
	if GM.run and GM.run.calm then GM.stop() end
end
W.On("UNIT_SPELLCAST_START", castBegins)
W.On("UNIT_SPELLCAST_CHANNEL_START", castBegins)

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
		if saved.state == "portal" or AFTER_ARRIVED[saved.state] then seen[id .. ":portal"] = true end -- (a ride only asked for still plays its portal later)
		if AFTER_ARRIVED[saved.state] then seen[id .. ":arrived"] = true end
		if saved.state ~= "requesting" then seen[id .. ":accepted"] = true end
	end
end

W.OnLogin(function()
	hookSendStage()
	Mod.markRestored()
end)
