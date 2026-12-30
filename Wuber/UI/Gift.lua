-- Module: UI.Gift
-- Purpose: (3.0.0) the rider's surprise when the driver gives them the ride: a present comes out of Wuber's portal and bursts, the fare is
--   struck out, "FREE" on a gold ribbon, who gave it and what it saved. It plays over the game's screen beside Wuber's window; with the
--   window shut a small one stands where the toasts come. It takes no click, opens nothing, and goes by itself. And what that ride saved,
--   for the page after it (UI.Rider.Done).
-- API: (none)
-- Internals: Mod.Data (its words), Mod.Held (why it may not come now), Mod.Play, Mod.Stop, Mod.Up, Mod.Near, Mod.Card, Mod.Run, Mod.TAKE, Mod.TAKES, Mod.MARK,
--   Mod.Is (the driver's own gift), Mod.Saved (what it saved), Mod.Told (its line for the guild was used)
-- Uses: UI.Kit, UI.Toasts, FX.Moments (Motion, ScreenCard, Light)
-- Later: (none)
-- Events: listens GIFTED, RIDE, On PLAYER_REGEN_DISABLED, login; fires (none)
-- Saved: W.db.giftSaved = { id = the ride's, saved = copper or nil, told = true or nil }: the last gifted ride, what it would have cost
-- Standalone: no
-- Test: tests/v3_moments/gift_test.lua
-- From: new in 3.0.0
--
-- A gift is a surprise of the driver's own click. A guild ride on the house is known before the ride: it does not come here.
-- It never stands over the summon box, the trade window or a fight: it waits for the end of them, as long as the ride is still the player's
-- last one. A gift taken back (the ride has its fare again) takes it off the screen at once, or it never comes.
-- One clock (T.Glide) sets every part from the time alone, so nothing is made while it plays; no words are ever scaled.
local _, W = ...
local Mod = W.Module("UI.Gift", { "UI.Kit", "UI.Toasts", "FX.Moments" })
local KitMod = W.Mod("UI.Kit")
local MomentsMod = W.Mod("FX.Moments")
local N, S, call, now, ui = KitMod.N, KitMod.S, KitMod.call, KitMod.now, KitMod.ui
local money = KitMod.money
local T = W.Theme
local UI = W.UI
local FX = W.FX
local Try = T.Try

---------------------------------------------------------------------------
-- What the ride would have cost: the gift itself comes with the fare gone, so it is noted at every word about the ride before that
---------------------------------------------------------------------------

local fare = { id = nil, due = nil }
local function noteFare(r)
	if type(r) ~= "table" or r ~= W.ride or r.gifted or r.crewRide or r.guildRide then return end
	local left = (N(r.price) or 0) - (N(r.paidSoFar) or 0)
	fare.id, fare.due = r.id, left > 0 and left or nil
end

-- Mod.Saved(ride id) -> copper the driver's gift saved the player on that ride, or nil (not known, or no gift)
function Mod.Saved(id)
	local kept = W.db and W.db.giftSaved
	if type(kept) ~= "table" or id == nil or kept.id ~= id then return nil end
	local copper = N(kept.saved)
	return copper and copper > 0 and copper or nil
end

-- a gift the player did not know of before: the driver's own click
local function surprise(r) return type(r) == "table" and W.Plain(r.gifted) == true and not r.guildRide and not r.crewRide end

Mod.Is = surprise
-- Mod.Told(ride id[, true]) -> whether the player has had its line for the guild in the chat box; true: they have
function Mod.Told(id, used)
	local kept = W.db and W.db.giftSaved
	if type(kept) ~= "table" or kept.id ~= id then
		if not (used and id and W.db) then return false end
		kept = { id = id } -- (a gift nothing was noted of, from before an update: what it saved stays unknown)
		W.db.giftSaved = kept
	end
	if used then kept.told = true end
	return kept.told == true
end

---------------------------------------------------------------------------
-- May it come now
---------------------------------------------------------------------------

local function shown(name)
	local f = rawget(_G, name)
	return type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true
end

-- why it waits: a fight, a loading screen, a cinematic, a cast, the summon box or another question of the game's, a trade, another moment, a
-- toast, the world map or a card of Wuber's; nil: now
function Mod.Held()
	local why = FX.MomentHeld()
	if why then return why end
	if W.ride and W.ride.summonUp then return "summon" end
	for i = 1, 4 do if shown("StaticPopup" .. i) then return "popup" end end
	if W.tradeOpen or shown("TradeFrame") then return "trade" end
	if MomentsMod.BallerRun() or MomentsMod.GlowRun() then return "moment" end
	if UI.IsShown() ~= true and UI.ToastShowing() then return "toast" end -- (the small one stands in their place)
	local may, reason = UI.MayOpen("gift")
	return not may and (reason or "other") or nil
end

local function chime() W.Sound("milestone") end

-- [data]
-- Mod.Data(r, out) -> out: who ("Mia gave you this ride"), was ("3g", the fare that is struck out; nil: not known), free, saved ("You saved 3g")
function Mod.Data(r, out)
	out = out or {}
	local copper = Mod.Saved(r.id)
	out.who = W.Lf("%s gave you this ride", W.ShowName(S(r.driver) or "", "driver"))
	out.free = W.L["FREE"]
	out.was = copper and money(copper) or nil
	out.saved = copper and W.Lf("You saved %s", money(copper)) or nil
	return out
end

-- [draw]
---------------------------------------------------------------------------
-- The parts
---------------------------------------------------------------------------

-- the take that plays (the owner picked the portal, 26 Dec): "box" the present bursts open; "portal" it comes out of Wuber's portal; "wrap" the card itself is the
-- present and its paper tears. "small": the window is shut
Mod.TAKES = { "box", "portal", "wrap" }
Mod.TAKE = "portal"

local MEDIA = "Interface\\AddOns\\Wuber\\Media\\"
local GOLD, VIOLET, WHITE, DARK = { 1, 0.80, 0.30 }, { 0.58, 0.36, 1 }, { 1, 1, 1 }, { 0, 0, 0 } -- (light: the same in every theme)
local INK = { 0.23, 0.09, 0.02 } -- (words on the gold ribbon)
local BLOOM, RING, STREAK = { 0, 0.25, 0, 0.5 }, { 0.25, 0.5, 0, 0.5 }, { 0.5, 0.75, 0, 0.5 } -- of fx/parts
-- fx/gift, 512 x 512 (tools/make_gift_media.py): x, y, w, h
local CELL = { body = { 0, 0, 256, 224 }, lid = { 256, 0, 256, 128 }, bow = { 256, 128, 256, 160 }, fan = { 0, 224, 256, 288 }, coin = { 256, 352, 96, 96 },
	curl1 = { 256, 288, 64, 64 }, curl2 = { 320, 288, 64, 64 }, slip1 = { 384, 288, 64, 64 }, slip2 = { 448, 288, 64, 64 }, spool = { 352, 352, 160, 96 }, tail = { 256, 448, 96, 64 } }
-- the shut present, from the middle of its body: where the lid's and the bow's middles are, and the light's foot
local LID, BOW, FAN = 48, 102, 196
local MARK = {
	SECONDS = 8,     -- all of it, on the player's clock; the last FADE it fades
	STILL = 8.75,    -- the still card
	PACE = 1.6,      -- how much slower than the takes' own seconds it plays (BURST and READ, and all in PLAY, count in those)
	FADE = 0.3,
	BURST = 0.75,    -- the present opens (the sound)
	READ = 1.7,      -- from here on it was seen: a fight or a summon box ends it for good, before that it comes again
	WAIT = 600,      -- seconds it waits for its turn; then a toast says it
	EVERY = 0.5,
	TRIES = 3,
}
Mod.MARK = MARK

local sin, cos, abs, pi, floor, max, min = math.sin, math.cos, math.abs, math.pi, math.floor, math.max, math.min
local function part(t, from, seconds) -- how far on, 0 .. 1
	local k = (t - from) / seconds
	if k < 0 then return 0 elseif k > 1 then return 1 end
	return k
end
local function out(k) local r = 1 - k return 1 - r * r * r end
local function over(k) local r = k - 1 return 1 + 2.7 * r * r * r + 1.7 * r * r end -- (a little too far, and back)

local function pic(f, layer, sub, cell, blend, c)
	local x = CELL[cell]
	local t = MomentsMod.Light(f, layer, sub, "fx\\gift", { x[1] / 512, (x[1] + x[3]) / 512, x[2] / 512, (x[2] + x[4]) / 512 }, blend or "BLEND", c or WHITE)
	t.w, t.h = x[3], x[4]
	return t
end
local function put(t, x, y, w, h, a)
	t:SetPoint("CENTER", t.at, "CENTER", x, y)
	t:SetSize(max(0.1, w), max(0.1, h))
	t:SetAlpha(a)
end

-- what flies when it bursts: the same every time. (Its own numbers: the shared random ones stay as they were.)
local BITS = { "coin", "curl1", "slip2", "coin", "curl2", "slip1", "coin", "slip2" }
local function makeBits(f, many, size, fade) -- fade: when they begin to go, seconds after the burst
	local list, seed = {}, 7
	local function rnd(a, b)
		seed = (seed * 16807) % 2147483647
		return a + (b - a) * (seed / 2147483647)
	end
	for i = 1, many do
		local kind = BITS[(i - 1) % #BITS + 1]
		local b = pic(f, "OVERLAY", i % 7, kind)
		local lean = (i - 0.5) / many * 2 - 1 -- (evenly to both sides)
		b.at, b.vx, b.vy, b.spin, b.from = f, (lean * 250 + rnd(-40, 40)) * size, rnd(230, 430) * size, rnd(7, 15), rnd(0, 6)
		b.big = (kind == "coin" and rnd(20, 30) or rnd(24, 34)) * max(0.62, size)
		list[i] = b
	end
	list.fall, list.fade = 620 * size, fade or 0.95
	return list
end
local function flyBits(list, u, x, y)
	local fade = 1 - part(u, list.fade, 0.3)
	for i = 1, #list do
		local b = list[i]
		if u <= 0 or fade <= 0 then b:SetAlpha(0)
		else
			local air = u * (1 - 0.18 * u)
			put(b, x + b.vx * air, y + b.vy * air - list.fall * u * u / 2, b.big, b.big * (0.2 + 0.8 * abs(cos(b.from + b.spin * u))), fade)
		end
	end
end

-- the light behind it: a soft dark first, so that gold can be read over snow; two stars of rays that turn against each other; the flash
local function makeLight(c, f)
	c.dark = MomentsMod.Light(f, "BACKGROUND", -6, "glow", nil, "BLEND", DARK)
	c.haze = MomentsMod.Light(f, "BACKGROUND", -5, "fx\\parts", BLOOM, "ADD", VIOLET)
	c.rays = MomentsMod.Light(f, "BACKGROUND", -4, "fx\\rays", nil, "ADD", GOLD)
	c.rays2 = MomentsMod.Light(f, "BACKGROUND", -3, "fx\\rays", nil, "ADD", VIOLET)
	c.ring = MomentsMod.Light(f, "BORDER", 1, "fx\\parts", RING, "ADD", GOLD)
	c.flash = MomentsMod.Light(f, "OVERLAY", 7, "fx\\parts", BLOOM, "ADD", { 1, 0.93, 0.72 })
	for _, t in ipairs({ c.dark, c.haze, c.rays, c.rays2, c.ring, c.flash }) do t.at = f end
end
local function shine(c, t, x, y, size)
	local u = t - MARK.BURST
	local on = part(u, 0, 0.12)
	put(c.dark, x, y, size * 1.9, size * 1.7, 0.62 * part(t, 0, 0.25))
	put(c.haze, x, y, size * 1.7, size * 1.7, 0.35 * part(t, 0.05, 0.3) + 0.5 * on)
	local wide = size * (0.9 + 1.3 * out(part(u, 0, 0.5)))
	put(c.rays, x, y, wide, wide, on * (1 - 0.25 * part(u, 0.5, 1)))
	put(c.rays2, x, y, wide * 0.86, wide * 0.86, on * (1 - 0.25 * part(u, 0.5, 1)))
	c.rays:SetRotation(0.22 * u)
	c.rays2:SetRotation(1.1 - 0.3 * u)
	local go = part(u, 0, 0.45)
	put(c.ring, x, y, size * (0.3 + 1.7 * out(go)), size * (0.3 + 1.7 * out(go)), u > 0 and 0.8 * (1 - go) or 0)
	put(c.flash, x, y, size * 1.5, size * 1.5, u > -0.04 and 0.95 * part(u, -0.04, 0.05) * (1 - part(u, 0.02, 0.3)) or 0)
end

-- the present: s its size (1: the picture's own), up how far the lid has risen, off how far it is gone, flat how much it is squashed
local function makeBox(c, f)
	c.fan = pic(f, "ARTWORK", 3, "fan", "ADD", { 1, 0.86, 0.46 })
	c.body = pic(f, "ARTWORK", 2, "body")
	c.lid, c.bow = pic(f, "ARTWORK", 4, "lid"), pic(f, "ARTWORK", 5, "bow")
	for _, t in ipairs({ c.fan, c.body, c.lid, c.bow }) do t.at = f end
end
local function setBox(c, x, y, s, up, off, flat, a, light)
	local w, h = 1 + 0.6 * flat, 1 - flat
	local foot = y - 104 * s * flat
	put(c.body, x, foot, c.body.w * s * w, c.body.h * s * h, a)
	put(c.lid, x + 95 * s * off, foot + (LID * h + up) * s, c.lid.w * s * w, c.lid.h * s * h * (1 - 0.45 * off), a * (1 - part(off, 0.55, 0.45)))
	put(c.bow, x + 105 * s * off, foot + (BOW * h + up * 1.06) * s, c.bow.w * s * w, c.bow.h * s * h, a * (1 - part(off, 0.55, 0.45)))
	put(c.fan, x, foot + FAN * s, c.fan.w * s, c.fan.h * s, a * light)
end
-- how the shut present shakes: twice, the second time harder
local function shake(t, from)
	local u = t - from
	if u <= 0 or u >= 0.4 then return 0, 0 end
	local hard = u < 0.16 and 0.55 * sin(pi * u / 0.16) or u > 0.2 and sin(pi * (u - 0.2) / 0.2) or 0
	return hard * sin(u * 62), hard
end

---------------------------------------------------------------------------
-- The words: who gave it, the fare struck out beside FREE, what it saved. On one plate of the look's own glass, as wide as they are
---------------------------------------------------------------------------

local SPEC = {
	box = { who = "heading", was = "title", free = "hero", saved = "body", side = 30, top = 16, least = 190, art = 168 },
	portal = { who = "heading", was = "title", free = "hero", saved = "body", side = 28, top = 13, least = 180, art = 214, ribbon = true },
	wrap = { who = "heading", was = "title", free = "hero", saved = "body", side = 84, top = 34, least = 170, art = 46 },
	small = { who = "sub", was = "sub", free = "title", saved = "caption", side = 18, top = 9, least = 120, art = 0, pic = 62 },
}
local GAP = 12 -- between the fare and FREE

local function makeWords(c, k)
	local p = CreateFrame("Frame", nil, c)
	pcall(p.EnableMouse, p, false)
	p.glass = T.Card(p, 100, 60, { kind = "float", solid = true })
	p.glass:SetAllPoints(p)
	if p.glass.border and p.glass.border.Even then p.glass.border:Even("gold", 0.9) end
	p.words = CreateFrame("Frame", nil, p.glass)
	p.words:SetAllPoints(p)
	local side = k.pic and "LEFT" or "CENTER"
	p.who = T.Text(p.words, k.who, "white", side, "bold")
	p.saved = T.Text(p.words, k.saved, "quiet", side, "medium")
	-- the fare and FREE in one row: on the plate, or on the ribbon over the portal
	p.row = CreateFrame("Frame", nil, k.ribbon and c.band or p.words)
	p.was = T.Text(p.row, k.was, k.ribbon and INK or "quiet", "CENTER", "bold")
	p.free = T.Text(p.row, k.free, k.ribbon and INK or "goldLight", "CENTER", "bold")
	p.cut = p.row:CreateTexture(nil, "OVERLAY", nil, 7)
	p.cut:SetColorTexture(0.93, 0.22, 0.26, 1)
	p.edge = CreateFrame("Frame", nil, c)
	p.edge:SetFrameLevel(p.glass:GetFrameLevel() + 6)
	p.glint = MomentsMod.Light(p.edge, "OVERLAY", 2, "fx\\parts", STREAK, "ADD", { 1, 0.93, 0.70 })
	return p
end

-- d's words, laid out: the plate's size, where the row's two parts end up
local function layWords(p, k, d, high)
	p.who:SetText(d.who)
	p.free:SetText(d.free)
	p.was:SetText(d.was or "")
	p.saved:SetText(d.saved or "")
	local most = high * 0.62
	local wasW = d.was and math.ceil(T.FitWidth(p.was, d.was)) or 0
	local freeW = math.ceil(T.FitWidth(p.free, d.free))
	local rowW = freeW + (d.was and wasW + GAP or 0)
	local wide = max(k.least, k.ribbon and 0 or rowW, math.ceil(T.FitWidth(p.who, d.who)), math.ceil(T.FitWidth(p.saved, d.saved or "")))
	wide = min(wide, max(most, k.ribbon and 0 or rowW))
	local rowH = T.TextHeight(p.free, 1)
	local left = k.pic and k.pic + 14 or k.side
	local y = k.top
	local function line(fs, gap)
		if (fs:GetText() or "") == "" then fs:Hide() return end
		local h = T.FitPart(fs, wide)
		fs:SetWidth(wide)
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", p, "TOPLEFT", left, -y)
		fs:Show()
		y = y + h + gap
	end
	line(p.who, k.pic and 2 or k.ribbon and not d.saved and 0 or 7) -- (nothing under it: as much room below as above)
	p.row:SetSize(rowW, rowH)
	p.row:ClearAllPoints()
	if k.ribbon then p.row:SetPoint("CENTER", p.row:GetParent(), "CENTER", 0, 0)
	else
		p.row:SetPoint(k.pic and "TOPLEFT" or "TOP", p, k.pic and "TOPLEFT" or "TOP", k.pic and left or 0, -y)
		y = y + rowH + (k.pic and 2 or 7)
	end
	line(p.saved, 0)
	p.wide, p.high = wide + left + (k.pic and 18 or k.side), y + k.top
	p:SetSize(p.wide, p.high)
	-- from the row's left edge: the middle of each part
	p.has, p.rowW, p.wasW = d.was ~= nil, rowW, wasW
	p.wasEnd, p.freeEnd = wasW / 2, rowW - freeW / 2
	p.wasFrom = k.pic and p.wasEnd or rowW / 2
	p.cutH = max(2, floor(rowH / 14 + 0.5))
	p.sayAt, p.freeA = nil, nil
end

-- the fare is there, a line goes through it, it steps aside and FREE comes. u: seconds since the words came; nothing in it is scaled
local function sayPrice(p, u)
	local come = p.has and 0.46 or 0.05
	if p.has then
		local go = out(part(u, 0.36, 0.18))
		p.was:SetPoint("CENTER", p.row, "LEFT", p.wasFrom + (p.wasEnd - p.wasFrom) * go, 0)
		p.was:SetAlpha(part(u, 0, 0.1) * (1 - 0.3 * go))
		local k = out(part(u, 0.18, 0.12))
		p.cut:SetPoint("LEFT", p.was, "CENTER", -p.wasW / 2 - 3, 0)
		p.cut:SetSize(max(0.1, (p.wasW + 6) * k), p.cutH)
		p.cut:SetAlpha(k > 0 and 1 or 0)
	else
		p.was:SetAlpha(0)
		p.cut:SetAlpha(0)
	end
	local f = part(u, come, 0.16)
	p.free:SetPoint("CENTER", p.row, "LEFT", p.freeEnd, -9 * (1 - out(f)))
	p.free:SetAlpha(f)
	-- the light along the plate's upper edge as FREE lands
	local g = part(u, come, 0.6)
	p.glint:SetPoint("CENTER", p, "TOP", p.wide * (g - 0.5) * 0.8, 0)
	p.glint:SetSize(p.wide * 0.6, 18)
	p.glint:SetAlpha(g > 0 and g < 1 and 0.95 * sin(pi * g) or 0)
end
local function plateAt(p, c, y, k)
	p:SetPoint("TOP", c, "TOP", 0, -y - 12 * (1 - k))
	p:SetAlpha(k)
end

---------------------------------------------------------------------------
-- The takes. BUILD[take](c, k): its parts; PLAY[take](c, t): how all of it stands t seconds in (nothing else moves it)
---------------------------------------------------------------------------

local BUILD, PLAY = {}, {}

-- 1. The present drops, shakes twice, bursts: the lid flies, light and gold come out, the words slide out from under it
BUILD.box = function(c)
	makeLight(c, c.art)
	makeBox(c, c.art)
	c.bits = makeBits(c.art, 18, 1)
end
PLAY.box = function(c, t)
	local s, y = 0.6, -34
	local fall = part(t, 0, 0.18)
	local u = t - MARK.BURST
	local dx, hard = shake(t, 0.3)
	local flat = t < 0.3 and 0.14 * sin(pi * part(t, 0.18, 0.12)) or u < 0 and 0.10 * part(t, MARK.BURST - 0.08, 0.08) or -0.06 * sin(pi * part(u, 0, 0.16))
	local off = part(u, 0, 0.5)
	shine(c, t, 0, 0, 170)
	setBox(c, 5 * dx, y + 70 * (1 - fall * fall), s, u > 0 and 330 * out(off) or 12 * hard, off, flat, part(t, 0, 0.1), u > 0 and 0.95 - 0.3 * part(u, 0.3, 0.8) or 0.55 * hard)
	flyBits(c.bits, u, 0, 0)
	plateAt(c.words, c, SPEC.box.art, out(part(u, 0.04, 0.2)))
	sayPrice(c.words, u - 0.1)
end

-- 2. Wuber's portal opens, the present comes out of it, and in its place a gold ribbon with the price
BUILD.portal = function(c)
	makeLight(c, c.art)
	c.portal = FX.Portal(c, 206, { ring = true })
	c.portal:SetPoint("CENTER", c.art, "CENTER", 0, 0)
	c.front = CreateFrame("Frame", nil, c)
	c.front:SetAllPoints(c.art)
	c.front:SetFrameLevel(c.portal:GetFrameLevel() + 8)
	makeBox(c, c.front)
	c.bits = makeBits(c.front, 20, 1.05, 0.55) -- (gone before they fall over the words under it)
	c.flash:SetParent(c.front)
	c.band = CreateFrame("Frame", nil, c)
	c.band:SetFrameLevel(c.front:GetFrameLevel() + 2)
	c.band:SetPoint("CENTER", c.art, "CENTER", 0, 0)
	c.band:SetSize(10, 60)
	c.tailL, c.tailR = pic(c.band, "BACKGROUND", 1, "tail"), pic(c.band, "BACKGROUND", 1, "tail")
	c.tailR:SetTexCoord(352 / 512, 256 / 512, 448 / 512, 1)
	c.ribbon = pic(c.band, "ARTWORK", 1, "spool")
	c.tailL.at, c.tailR.at, c.ribbon.at = c.band, c.band, c.band
end
PLAY.portal = function(c, t)
	local u = t - MARK.BURST
	shine(c, t, 0, 0, 205)
	if not c.opened then c.opened = true c.portal:Set({ open = 1, colour = false, hot = false }) end -- (once a run)
	if u >= 0 and not c.gilded then c.gilded = true c.portal:Set({ colour = "founder", hot = 1 }) end
	local come = part(t, 0.12, 0.26)
	local dx, hard = shake(t, 0.36)
	local size = 0.5 * (come < 1 and max(0.02, over(come)) or 1) * (1 + 0.35 * part(u, -0.02, 0.1))
	setBox(c, 5 * dx, -14 + 6 * hard, size, 12 * hard + 60 * part(u, 0, 0.1), 0, 0, part(t, 0.12, 0.06) * (1 - part(u, 0.03, 0.09)), 0.6 * hard)
	flyBits(c.bits, u, 0, 10)
	local k = out(part(u, 0.08, 0.2))
	local wide = c.words.rowW + 56
	put(c.ribbon, 0, 0, wide * k, 116, k > 0 and 1 or 0)
	local tail = part(u, 0.22, 0.12)
	put(c.tailL, -wide / 2 - 10 * tail, -11, 84, 77, tail)
	put(c.tailR, wide / 2 + 10 * tail, -11, 84, 77, tail)
	plateAt(c.words, c, SPEC.portal.art, out(part(u, 0.12, 0.2)))
	sayPrice(c.words, u - 0.2)
end

-- 3. The card itself is wrapped: the bow springs off and the paper tears open to both sides; FREE was inside
local PAPER = { cap = 64, edge = 190, out = 5 } -- of the 512 pixels across: the outer end, where the torn part begins; how far it lies over the card
BUILD.wrap = function(c)
	makeLight(c, c.art)
	c.front = CreateFrame("Frame", nil, c)
	c.front:SetPoint("CENTER", c.words, "CENTER", 0, 0)
	c.front:SetFrameLevel(c.words.glass:GetFrameLevel() + 8)
	c.paper = {}
	for side = 1, 2 do
		local v0, v1 = (side - 1) / 2, side / 2
		for i, x in ipairs({ { 0, PAPER.cap }, { PAPER.cap, PAPER.edge }, { PAPER.edge, 286 } }) do
			local l, r = x[1] / 512, x[2] / 512
			if side == 2 then l, r = 1 - r, 1 - l end
			local t = MomentsMod.Light(c.front, "ARTWORK", 1, "fx\\wrap", { l, r, v0 + 0.001, v1 - 0.001 }, "BLEND", WHITE)
			t.px, t.at = x[2] - x[1], c.front
			c.paper[(side - 1) * 3 + i] = t
		end
	end
	-- (the ribbon down the middle lies over the tear: the same picture, turned by its corners)
	c.down = pic(c.front, "ARTWORK", 3, "spool")
	c.down.at = c.front
	local x0, x1, y0, y1 = 360 / 512, 504 / 512, 376 / 512, 424 / 512
	c.down:SetTexCoord(x0, y1, x1, y1, x0, y0, x1, y0)
	c.bow = pic(c.front, "OVERLAY", 1, "bow")
	c.bow.at = c.front
	c.bits = makeBits(c.art, 20, 1.1) -- (behind the card: it throws them up over its edge, and none crosses the words)
	c.flash:SetParent(c.front)
end
PLAY.wrap = function(c, t)
	local p, u = c.words, t - MARK.BURST
	local fall = part(t, 0, 0.18)
	local dx, hard = shake(t, 0.3)
	local w, h = p.wide + 2 * PAPER.out, p.high + 2 * PAPER.out
	local x, y = 5 * dx, 60 * (1 - fall * fall) + 5 * hard
	shine(c, t, 0, 0, 200)
	p:SetPoint("TOP", c, "TOP", 0, -SPEC.wrap.art)
	p:SetAlpha(u > -0.02 and 1 or 0)
	local a, open = part(t, 0, 0.1), over(part(u, 0, 0.34))
	local per = w / 512
	for side = 1, 2 do
		local dir, i = side == 1 and -1 or 1, (side - 1) * 3
		local cap, mid, edge = c.paper[i + 1], c.paper[i + 2], c.paper[i + 3]
		-- (the outer end and the torn edge keep their width; the paper between them goes)
		local capW, edgeW = cap.px * per, edge.px * per
		local midW = max(0.1, mid.px * per * (1 - min(1, open)))
		local more = 7 * max(0, open - 1) * -1
		put(cap, x + dir * (w / 2 - capW / 2), y, capW, h, a)
		put(mid, x + dir * (w / 2 - capW - midW / 2), y, midW, h, open < 1 and a or 0)
		put(edge, x + dir * (w / 2 - (capW + midW) * (1 - 0.72 * part(u, 0, 0.34)) - edgeW / 2 * (1 - 0.22 * part(u, 0, 0.34)) + more), y, edgeW * (1 - 0.22 * part(u, 0, 0.34)), h, a)
	end
	local untie = part(u, -0.1, 0.1)
	put(c.down, x, y, 40, h * (1 - untie), untie < 1 and a or 0)
	-- the bow jumps, and comes to rest on the card's upper edge
	local hop = part(u, -0.08, 0.42)
	put(c.bow, x, y + 4 + (h / 2 - 2) * out(hop) + 34 * sin(pi * hop), 122, 76, a)
	flyBits(c.bits, u, 0, 10)
	sayPrice(p, u - 0.12)
end

-- The small one, while Wuber is shut: the same present at the left end of a slim card
BUILD.small = function(c)
	makeLight(c, c.art)
	c.front = CreateFrame("Frame", nil, c)
	c.front:SetPoint("CENTER", c.words, "LEFT", SPEC.small.pic / 2 + 5, 0)
	c.front:SetSize(SPEC.small.pic, SPEC.small.pic)
	c.front:SetFrameLevel(c.words.glass:GetFrameLevel() + 8)
	makeBox(c, c.front)
	c.bits = makeBits(c.art, 12, 0.5)
	c.flash:SetParent(c.front)
end
PLAY.small = function(c, t)
	local u = t - MARK.BURST
	local dx, hard = shake(t, 0.3)
	local off = part(u, 0, 0.5)
	shine(c, t, -c.words.wide / 2 + 36, 0, 74)
	setBox(c, 3 * dx, -7, 0.235, u > 0 and 150 * out(off) or 14 * hard, off, u < 0 and 0.1 * part(t, MARK.BURST - 0.08, 0.08) or 0, 1, u > 0 and 0.95 - 0.3 * part(u, 0.3, 0.8) or 0.5 * hard)
	flyBits(c.bits, u, -c.words.wide / 2 + 36, 0)
	plateAt(c.words, c, SPEC.small.art, out(part(t, 0, 0.16)))
	c.words.saved:SetAlpha(part(u, 0.5, 0.16))
	sayPrice(c.words, u - 0.05)
end

---------------------------------------------------------------------------
-- One card for each take, made when it first plays
---------------------------------------------------------------------------

local cards, run = {}, nil

local function build(take)
	local c, k = MomentsMod.ScreenCard(6), SPEC[take]
	c.take = take
	c.art = CreateFrame("Frame", nil, c)
	if k.ribbon then
		BUILD[take](c)
		c.words = makeWords(c, k)
	else
		c.words = makeWords(c, k)
		BUILD[take](c)
	end
	return c
end

local function boxOf(f, ue)
	if type(f) ~= "table" or not W.Plain(Try(f, "IsVisible")) then return nil end
	local l, b, w, h = Try(f, "GetLeft"), Try(f, "GetBottom"), Try(f, "GetWidth"), Try(f, "GetHeight")
	local e = N(Try(f, "GetEffectiveScale"))
	l, b, w, h = N(l), N(b), N(w), N(h)
	if not (l and b and w and h and e) then return nil end
	local k = e / ue
	return { l * k, (l + w) * k, b * k, (b + h) * k }
end
-- where the large one stands: high in the middle of the screen, or beside Wuber's window when that is there; clear of the action bars and
-- the chat. nil: there is no room for it, so the small one comes
local function place(w, h)
	local sw, sh, ue = N(Try(UIParent, "GetWidth")), N(Try(UIParent, "GetHeight")), N(Try(UIParent, "GetEffectiveScale"))
	if not (sw and sh and ue and ue > 0) then return nil end
	local win = boxOf(ui.win, ue)
	local y = min(sh - h - 24, sh * 0.58 - h * 0.42)
	local spots = { sw / 2 - w / 2 }
	if win then
		local left, right = win[1] - 18 - w, win[2] + 18
		if sw - win[2] < win[1] then spots[2], spots[3] = left, right else spots[2], spots[3] = right, left end -- (the side with more room first)
	end
	for _, x in ipairs(spots) do
		if x >= 8 and x + w <= sw - 8 and not (win and x < win[2] and x + w > win[1] and y < win[4] and y + h > win[3]) then return x + w / 2 - sw / 2, y + h - sh end
	end
	return nil
end

function Mod.Stop()
	if not run then return end
	local c = run.card
	run = nil
	T.GlideStop(c)
	c:Hide()
end
function Mod.Up() return run ~= nil end
function Mod.Card() return run and run.card or nil end
function Mod.Run() return run end

local function step(c, k)
	local r = run
	if not r or r.card ~= c then return end
	if k >= 1 then return end -- (the end is ended()'s; one cut short by a fight comes here with 1 as well)
	local real = k * MARK.SECONDS
	local t = real / MARK.PACE
	r.at = t
	if not r.rang and t >= MARK.BURST then
		r.rang = true
		chime()
	end
	PLAY[c.take](c, t)
	c:SetAlpha(1 - part(real, MARK.SECONDS - MARK.FADE, MARK.FADE))
end

local queue -- (below)
local function ended(c)
	local r = run
	if not r or r.card ~= c then return end
	Mod.Stop()
	if r.at < MARK.READ then queue(r.ride, r.tries) end -- (a fight, a loading screen: nobody has read it yet)
end

-- Plays it now, whatever may hold it back (that is Mod.Held's). take: one of Mod.TAKES or "small"; nil: the picked one, the small one while the
-- window is shut. -> its card, or nil: the player has the effects off
function Mod.Play(r, take, tries)
	local how = MomentsMod.Motion()
	if how == "off" then return nil end
	Mod.Stop()
	local high = N(Try(UIParent, "GetHeight")) or 768
	local open = UI.IsShown() == true
	take = take or open and Mod.TAKE or "small"
	local c, k, x, y
	for _, try in ipairs({ take, "small" }) do
		if try == "small" and open and UI.ToastShowing() then return nil, "toast" end
		c, k = cards[try] or build(try), SPEC[try]
		cards[try] = c
		layWords(c.words, k, Mod.Data(r, c.data), high)
		local p = c.words
		c:SetSize(max(p.wide, k.art, k.ribbon and p.rowW + 168 or 0), p.high + k.art)
		c.art:SetSize(k.ribbon and c:GetWidth() or max(1, k.art), max(1, k.art))
		c.art:ClearAllPoints()
		if try == "wrap" or try == "small" then c.art:SetPoint("CENTER", p, "CENTER", 0, 0) else c.art:SetPoint("TOP", c, "TOP", 0, 0) end
		if c.front and try == "wrap" then c.front:SetSize(p.wide, p.high) end
		if try == "small" then x, y = UI.ToastPlace() else x, y = place(c:GetWidth(), c:GetHeight()) end
		if x then break end
	end
	c:ClearAllPoints()
	c:SetPoint("TOP", UIParent, "TOP", x or 0, y or -120)
	c.opened, c.gilded = nil, nil
	local mine = { ride = r, card = c, at = 0, tries = (tries or 0) + 1, still = how ~= "full" or nil }
	run = mine
	if mine.still then
		-- all of it at once, as it ends up, and nothing moves
		PLAY[c.take](c, (MARK.SECONDS - MARK.FADE) / MARK.PACE)
		c:SetAlpha(1)
		mine.at = MARK.READ
		c:Show()
		chime()
		W.After(MARK.STILL, function() if run == mine then Mod.Stop() end end)
		return c
	end
	PLAY[c.take](c, 0)
	c:SetAlpha(1)
	c:Show()
	T.Glide(c, MARK.SECONDS, step, ended, "NONE")
	return c
end

-- [end]

---------------------------------------------------------------------------
-- When it comes
---------------------------------------------------------------------------

local pending, polling, seen = nil, false, {}

-- it has nothing to say any more: the gift was taken back, the ride was called off, or another ride began
local GONE = { cancelled = true, declined = true, failed = true, timeout = true }
local function over_(r) return r ~= W.ride or not surprise(r) or GONE[r.state] == true end

local function look()
	polling = false
	local p = pending
	if not p then return end
	if over_(p.ride) then pending = nil return end
	local late = now() - p.at > MARK.WAIT
	if not late and Mod.Held() then
		polling = true
		W.After(MARK.EVERY, look)
		return
	end
	pending = nil
	local ok, card, why = pcall(Mod.Play, p.ride, nil, p.tries)
	if not ok then W.Error("gift", card) Mod.Stop() end
	if not late and ok and not card and why == "toast" then
		pending = p
		polling = true
		W.After(MARK.EVERY, look)
		return
	end
	if late or not (ok and card) then -- (effects off, or no moment for it in ten minutes: the same in a line)
		if late then Mod.Stop() end
		UI.Toast(W.Lf("%s gifted you this ride!", W.ShowName(S(p.ride.driver) or "", "driver")), "paid")
	end
end
function queue(r, tries)
	if (tries or 0) >= MARK.TRIES then return end
	pending = { ride = r, tries = tries, at = now() }
	if not polling then
		polling = true
		W.After(0, look)
	end
end

-- it plays or is about to: the page after the ride keeps its own fanfare quiet
function Mod.Near() return run ~= nil or pending ~= nil end

W.Listen("GIFTED", function(r)
	if not surprise(r) or seen[r.id] then return end
	seen[r.id] = true
	if W.db then W.db.giftSaved = { id = r.id, saved = fare.id == r.id and fare.due or nil } end
	queue(r)
end)

W.Listen("RIDE", function(r)
	noteFare(r)
	if type(r) == "table" and r.id and seen[r.id] and not W.Plain(r.gifted) then -- (taken back: another gift may come)
		seen[r.id] = nil
		if W.db and type(W.db.giftSaved) == "table" and W.db.giftSaved.id == r.id then W.db.giftSaved = nil end
	end
	if pending and over_(pending.ride) then pending = nil end
	local up = run and run.ride
	if not up then return end
	if over_(up) then Mod.Stop() return end
	if up.summonUp then -- the summon box is there: it makes room, and comes again if nobody has read it yet
		local at, tries = run.at, run.tries
		Mod.Stop()
		if at < MARK.READ then queue(up, tries) end
	end
end)

local function interrupt()
	if not run then return end
	if run.still then Mod.Stop() else T.GlideStop(run.card, true) end
end
W.On("PLAYER_REGEN_DISABLED", interrupt)
W.Listen("MAYOPEN_CLOSED", interrupt)
W.On("TRADE_SHOW", interrupt)

W.OnLogin(function() noteFare(W.ride) end)
UI.Gate("gift", { up = Mod.Up, skip = { login = true } })
