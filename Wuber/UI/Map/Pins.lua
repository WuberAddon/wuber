-- Module: UI.Map.Pins
-- Purpose: Map pin widgets: tooltip, placing, levels, pulse, aura ring, crown/badge, creator sparkle, the portal
--   mark's turn, Paint.
-- API: (none)
-- Internals: AURA, Aura, CanvasMetrics, NewPin, PORTAL_TURN, Paint, Place, PortalSpin, SetLevels, StopCreator,
--   StopPortalSpin, StopPulse, Tooltip
-- Uses: UI.Map.Base
-- Later: (none)
-- Events: listens Listen SETTINGS; fires (none)
-- Standalone: no
-- Test: tests/ui/map/pins_test.lua
-- From: Map.lua 382-863 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Map.Pins", { "UI.Map.Base" })
local BaseMod = W.Mod("UI.Map.Base")
local AMBER = BaseMod.AMBER
local Accent = BaseMod.Accent
local BRIGHT = BaseMod.BRIGHT
local BadgeInfo = BaseMod.BadgeInfo
local CREATOR_SCALE = BaseMod.CREATOR_SCALE
local Canvas = BaseMod.Canvas
local Driver = BaseMod.Driver
local ClickOver = BaseMod.ClickOver
local FILL = BaseMod.FILL
local GOLD = BaseMod.GOLD
local IsFav = BaseMod.IsFav
local MEDIA = BaseMod.MEDIA
local NewFrame = BaseMod.NewFrame
local PAUSED = BaseMod.PAUSED
local PIN = BaseMod.PIN
local ScaleTo = BaseMod.ScaleTo
local Seed = BaseMod.Seed
local Text = BaseMod.Text
local call = BaseMod.call
local hex = BaseMod.hex
local plainIcon = BaseMod.plainIcon

---------------------------------------------------------------------------
-- Three-colour aura ring (shared by world map pins and flight map markers)
---------------------------------------------------------------------------

local AURA = {
	violet = { 0.62, 0.42, 1.00 },
	gold = { 1.00, 0.82, 0.20 },
	teal = { 0.20, 0.85, 0.80 },
	outline = { 0.05, 0.04, 0.10, 0.90 },
}
local AURA_COLOURS = { AURA.violet, AURA.gold, AURA.teal }
local AURA_ANGLES = { 0, math.rad(120), math.rad(240) }
local AURA_PERIODS = { -14, 10, -18 }
local TWO_PI = math.pi * 2
local auras = setmetatable({}, { __mode = "k" })

local function FxLevel()
	local Th = W.Theme
	if type(Th) == "table" and type(Th.FxLevel) == "function" then
		local ok, lvl = pcall(Th.FxLevel)
		if ok and type(lvl) == "string" then return lvl end
	end
	local v = W.db and W.db.fx
	if v == "off" or v == "light" then return v end
	return "full"
end

local AuraMT = {}
AuraMT.__index = AuraMT

function AuraMT:Show()
	self.frame:Show()
	self.up = true
end

function AuraMT:Hide()
	-- (2.8.2) already put down by Hide and not brought up since (only Show and Start do): a busy or paused driver's ring is
	-- not stopped and hidden again on every repaint
	if self.up == false then return end
	self.up = false
	self:Stop()
	self.frame:Hide()
end

local function ApplyAuraSizes(frame, outline, arcs, inner)
	local px = W.Num(inner) or PIN
	if px <= 0 then px = PIN end
	local r = px / 2 + 9
	local outlineSize = 2 * (r + 3)
	local violetSize = 2 * r / 0.81
	frame:SetSize(outlineSize, outlineSize)
	outline:SetSize(outlineSize, outlineSize)
	for i = 1, 3 do
		local s = violetSize - (i - 1) * 6
		arcs[i]:SetSize(s, s)
	end
	return px
end

local function ResetArcs(arcs)
	for i = 1, 3 do
		local arc = arcs[i]
		if arc.SetRotation then pcall(arc.SetRotation, arc, AURA_ANGLES[i]) end
	end
end

function AuraMT:SetSize(inner)
	self.size = ApplyAuraSizes(self.frame, self.outline, self.arcs, inner)
end

function AuraMT:SetGold(on)
	on = on and true or false
	if self.gold == on then return end
	self.gold = on
	local g = on and ((W.Theme and W.Theme.C and W.Theme.C.gold) or GOLD) or nil
	for i = 1, 3 do
		local c = g or AURA_COLOURS[i]
		self.arcs[i]:SetVertexColor(c[1], c[2], c[3], 1)
	end
end

function AuraMT:Start()
	local full = FxLevel() == "full"
	-- already up and turning (or still) as asked: nothing to show, hide or reset (every way down goes through Stop,
	-- which clears wantTurn: the frame's OnHide, the host's OnHide, Hide)
	if self.wantTurn and self.turning == full then return end
	self.wantTurn = true
	self.frame:Show()
	self.up = true
	if full then
		self.turning = true
		self.driver:Show()
	else
		self.turning = false
		self.driver:Hide()
		ResetArcs(self.arcs)
	end
end

function AuraMT:Stop()
	self.wantTurn = false
	self.turning = false
	self.driver:Hide()
end

function AuraMT:Turning()
	return self.turning == true
end

local function tickAura(self)
	local TH = W.Theme
	if TH and TH.ReduceMotion and TH.ReduceMotion() then return end -- (#305) Reduce motion: the aura stands still
	local now = type(GetTime) == "function" and (W.Num(GetTime()) or 0) or 0
	local arcs = self.arcs
	for i = 1, 3 do
		local arc = arcs[i]
		if arc.SetRotation then
			local p = AURA_PERIODS[i]
			local ap = math.abs(p)
			local turn = (now % ap) / ap
			local dir = p < 0 and -1 or 1
			arc:SetRotation(dir * turn * TWO_PI + AURA_ANGLES[i])
		end
	end
end

local function auraOnUpdate(self)
	local ok = pcall(tickAura, self)
	if not ok then self:Hide() end
end

local function Aura(host, inner)
	local frame = NewFrame("Frame", host)
	frame:SetPoint("CENTER", host, "CENTER", 0, 0)
	frame:EnableMouse(false)

	local outline = frame:CreateTexture(nil, "BACKGROUND")
	outline:SetTexture(MEDIA .. "ring")
	outline:SetPoint("CENTER", frame, "CENTER", 0, 0)
	outline:SetVertexColor(AURA.outline[1], AURA.outline[2], AURA.outline[3], AURA.outline[4])

	local arcs = {}
	for i = 1, 3 do
		local t = frame:CreateTexture(nil, "ARTWORK", nil, i)
		t:SetTexture(MEDIA .. "arc")
		t:SetPoint("CENTER", frame, "CENTER", 0, 0)
		local c = AURA_COLOURS[i]
		t:SetVertexColor(c[1], c[2], c[3], 1)
		if t.SetRotation then pcall(t.SetRotation, t, AURA_ANGLES[i]) end
		arcs[i] = t
	end

	local px = ApplyAuraSizes(frame, outline, arcs, inner)

	local driver = NewFrame("Frame", frame)
	driver:EnableMouse(false)
	driver:Hide()
	driver.arcs = arcs
	driver:SetScript("OnUpdate", auraOnUpdate)

	local aura = setmetatable({
		frame = frame,
		arcs = arcs,
		outline = outline,
		driver = driver,
		size = px,
		turning = false,
		wantTurn = false,
		gold = false,
	}, AuraMT)

	frame:SetScript("OnHide", function()
		aura:Stop()
	end)
	if host and type(host.HookScript) == "function" then
		pcall(host.HookScript, host, "OnHide", function()
			aura:Stop()
		end)
	end

	auras[aura] = true
	return aura
end

W.Listen("SETTINGS", function(what)
	if what ~= nil and what ~= "fx" then return end
	for a in pairs(auras) do
		if a.wantTurn and a.frame:IsShown() then
			a:Start()
		end
	end
end)

---------------------------------------------------------------------------
-- Pins
---------------------------------------------------------------------------

-- (a driver's own service name, cleaned for show: it stands above the marks because tools/marks.lua takes "Show" for a verb)
local function ServiceOf(d, name) return W.ShowService(Text(d.service, name), Text(d.name, "?")) end

-- [data]
-- What a pin shows, as plain data: Mod.Data({ d =, chosen =, glow =, creator = }, out) -> out (the same table again at the next
-- redraw, so a redraw of 40 pins makes no new ones). d: the driver as the engine knows them.
--   id, state ("open", "busy", "paused"), chosen, creator, vig, top (their rank is the highest), rank (or nil), rung
--   quiet    a very low price: a plain pin, nothing about it is lit (the true price still stands in its words)
--   lit      open and not quiet: the ring round it is lit; ring: that ring in gold
--   strength of the glow behind it (0: none); pulse: the soft ring that runs outwards
--   badge, fav, price (the words of the tag; only the chosen one has a tag), can (a click opens them)
local TOP_RANK = 1000 -- this many rides: the ring is gold

local function Quiet(d)
	local list = W.DriverList
	return type(list) == "table" and type(list.Quiet) == "function" and list.Quiet(d) == true
end

local function Data(a, out)
	out = out or {}
	local d = a.d
	local state = d.state
	if state ~= "open" and state ~= "busy" then state = "paused" end
	local rank = W.Num(d.rank)
	rank = rank and rank >= 1 and math.floor(rank) or nil
	local rung = rank and type(W.RankOf) == "function" and W.RankOf(rank) or nil
	out.id, out.state, out.chosen, out.creator = d.key, state, a.chosen == true, a.creator == true
	out.rank, out.rung = rank, rung
	out.top = rung ~= nil and rung >= (W.TOP_RANK_RUNG or 9)
	out.vig = not out.creator and type(W.VigGold) == "function" and W.VigGold(d.key) == true
	out.quiet = not out.creator and not out.chosen and Quiet(d)
	out.lit = state == "open" and not out.quiet
	out.ring = rank ~= nil and rank >= TOP_RANK
	local glow = W.Num(a.glow) or 0
	out.strength = glow > 0 and not out.quiet and math.min(1, 0.12 + 0.88 * glow) or 0
	out.pulse = state == "open" and (out.creator or out.chosen)
	out.badge, out.fav = d.badge, IsFav(d.key) and true or false
	out.price = out.chosen and W.Money(W.Num(d.price) or 0) or false
	out.can = state ~= "paused" and not (W.myKey and d.key == W.myKey)
	return out
end

-- The words of a pin's tip: Mod.Tip({ d =, creator =, rank = }) -> its title and its lines { words, colour }; a line { pioneer = true }
-- stands where the Pioneer's own line goes, if they are one.
local function Tip(a)
	local d, lines = a.d, {}
	local key = d.key
	local name = W.ShowName(Text(d.name, "?"), "driver", "as")
	local service = ServiceOf(d, name)
	local function add(words, colour) lines[#lines + 1] = { words, colour } end
	if service ~= name then add(name, "muted") end
	if a.creator then add(W.L["Wuber founder"], "gold") end
	lines[#lines + 1] = { pioneer = true }
	if type(W.IsVig) == "function" and W.IsVig(key) == true then add(W.L["Very Important Geezer"], "amber") end
	local badge = BadgeInfo(d.badge)
	if badge then add(W.Lf("%s badge", badge.name), "glow") end
	local rank = W.Num(a.rank ~= nil and a.rank or d.rank)
	if rank and rank >= 1 and type(W.RankOf) == "function" then
		rank = math.floor(rank)
		local rung, title = W.RankOf(rank)
		-- (the rank title is an English id from W.RANKS: translated only where drawn)
		if title then add(W.L[title] .. " · " .. rank, rung and rung >= (W.TOP_RANK_RUNG or 9) and "gold" or "white") end
	end
	if IsFav(key) then add(W.L["One of your favourites"], "glow") end
	add(W.Lf("To %s", W.PlaceLabel(Text(d.dest, "?"))), "white")
	add(W.Money(W.Num(d.price) or 0), "gold")
	if d.state == "busy" then
		add(W.L["Busy right now"], "muted")
	elseif d.state == "paused" then
		add(W.L["Paused"], "off")
	end
	local team = W.Num(d.team) -- (nil: crew unknown, a told row: no helpers line)
	if not team then
		-- nothing said
	elseif team >= 3 then
		add(W.L["No helpers needed"], "muted")
	else
		add(W.Plural(3 - math.max(1, math.floor(team)), "Bring %d helper", "Bring %d helpers"), "muted")
	end
	if W.Num(d.seats) == 0 then add(W.L["Group full"], "muted") end
	local queue = W.Num(d.queue)
	if queue and queue > 0 then
		add(W.Plural(math.floor(queue), "%d rider waiting", "%d riders waiting"), "muted")
	end
	if W.myKey and key == W.myKey then
		add(W.L["This is you"], "muted")
	elseif d.state == "paused" then
		add(W.L["Can't take requests now"], "muted")
	elseif d.state == "busy" then
		add(W.L["Click to see this driver."], "glow")
	else
		add(W.L["Click to request"], "glow")
	end
	return service, lines
end

-- [acts]
local Acts = {}
-- a click on a pin: Wuber opens on that driver (never a paused one, never yourself). The player picked them: the first click on the
-- button of the page that opens counts at once.
function Acts.open(key)
	local d = Driver(key)
	if not d or d.state == "paused" or (W.myKey and key == W.myKey) then return false, "closed" end
	if not (W.UI and type(W.UI.Show) == "function") then return false, "no window" end
	W.Sound("click")
	W.UI.Picked("request")
	W.UI.Show("confirm", key)
	return true
end
-- [end]
Mod.Data, Mod.Tip, Mod.Acts = Data, Tip, Acts

local function Tooltip(pin)
	-- (design 4) Wuber's own tip card (T.TipShow: a frame under UIParent, never under the game's map)
	local Th = W.Theme
	local d = Driver(pin.key)
	if not (type(Th) == "table" and type(Th.TipShow) == "function" and d) then return end
	local title, lines = Tip({ d = d, creator = pin.creator, rank = pin.rank })
	for i = #lines, 1, -1 do
		if lines[i].pioneer then
			-- a Pioneer: the shipped list only (Theme.Widgets' T.PioneerLook; a founder: none), in the theme's Pioneer colour
			local look = type(Th.PioneerLook) == "function" and Th.PioneerLook(pin.key) or nil
			local spec = look and type(Th.PIONEER) == "table" and Th.PIONEER[look] or nil
			if spec then lines[i] = { spec.tip, spec.colour } else table.remove(lines, i) end
		end
	end
	Th.TipShow(pin, title, lines, "ANCHOR_RIGHT")
end

-- size and place one pin: constant size on screen (1 / canvas scale), centred on its spot
local function Place(pin, child, w, h, s)
	local scale = (1 / s) * (pin.chosen and 1.25 or 1) * (pin.hover and 1.15 or 1) * (pin.creator and CREATOR_SCALE or 1)
	pin:SetScale(scale)
	pin:ClearAllPoints()
	-- offsets are in the pin's own (scaled) units
	pin:SetPoint("CENTER", child, "TOPLEFT", pin.nx * w / scale, -pin.ny * h / scale)
end

local function CanvasMetrics(child)
	local okw, w = call(child, "GetWidth")
	local okh, h = call(child, "GetHeight")
	local oks, s = call(child, "GetScale")
	w, h, s = okw and W.Num(w), okh and W.Num(h), oks and W.Num(s)
	if not (w and h and w > 0 and h > 0) then return nil end
	if not (s and s > 0) then s = 1 end
	return w, h, s
end

local function PlaceOne(pin)
	local child = Canvas()
	if not child then return end
	local w, h, s = CanvasMetrics(child)
	if w then Place(pin, child, w, h, s) end
end

local function SetLevels(pin, level)
	if pin.level == level then return end
	pin.level = level
	pin:SetFrameLevel(level)
	pin.aura:SetFrameLevel(level)
	if pin.auraRing then pin.auraRing.frame:SetFrameLevel(level + 1) end
	pin.pulse:SetFrameLevel(level + 1)
	pin.body:SetFrameLevel(level + 2)
	pin.deco:SetFrameLevel(level + 3)
	pin.heart:SetFrameLevel(level + 4)
	pin.sparkle:SetFrameLevel(level + 4)
	for _, g in ipairs(pin.glints) do g:SetFrameLevel(level + 5) end
	if pin.crowns then
		for _, c in pairs(pin.crowns) do
			if not plainIcon[c] and c.SetFrameLevel then pcall(c.SetFrameLevel, c, level + 4) end
		end
	end
	if pin.topMedals then
		for _, m in pairs(pin.topMedals) do
			if not plainIcon[m] and m.SetFrameLevel then pcall(m.SetFrameLevel, m, level + 4) end
		end
	end
	for _, b in pairs(pin.badges) do
		if not plainIcon[b] and b.SetFrameLevel then pcall(b.SetFrameLevel, b, level + 4) end
	end
	pin.tag:SetFrameLevel(level + 6)
end

-- (playtest) one soft ring every 3 s, like the Waiting for riders ring
local PULSE_PERIOD = 3

local ringing = setmetatable({}, { __mode = "k" }) -- the pins whose ring plays (Reduce motion stops them)

local function StartPulse(pin)
	if pin.pulsing then return end
	if W.Theme and W.Theme.ReduceMotion and W.Theme.ReduceMotion() then return end -- Reduce motion: no ring
	pin.pulsing = true
	ringing[pin] = true
	pin.pulse:Show()
	pin.pulseAnim:Play()
end

local function StopPulse(pin)
	if not pin.pulsing then return end
	pin.pulsing = false
	ringing[pin] = nil
	pin.pulseAnim:Stop()
	pin.pulse:Hide()
end

-- Reduce motion switched on while rings play: they stop now
W.Listen("SETTINGS", function(what)
	if (what ~= nil and what ~= "reduceMotion") or not (W.Theme and W.Theme.ReduceMotion and W.Theme.ReduceMotion()) then return end
	for pin in pairs(ringing) do StopPulse(pin) end
end)

-- (2.6.0, the maintainer: "All of them 4s") the portal mark on every driver's pin turns ANTICLOCKWISE, one turn every
-- PORTAL_TURN s, as Ride's portal does (A.Spin's angle and sense; Ride keeps its 8 s). All of them turn through ONE
-- shared driver (A.SpinSet) made under the map's canvas, so the closed map stops it and 40 pins cost one OnUpdate.
-- A pin joins when it is painted and leaves when it is hidden or released; Reduce motion or effects off: upright.
-- The summon glyph (the fallback when Media/portal is missing) never turns.
local PORTAL_TURN = 4
local portalSpin
local function PortalSpin()
	if not portalSpin then
		local A = W.Theme and W.Theme.Animate
		if not (type(A) == "table" and type(A.SpinSet) == "function") then return nil end
		portalSpin = A.SpinSet(PORTAL_TURN, false, { fxOff = true })
	end
	return portalSpin
end
local function StartPortalSpin(pin)
	if not pin.portal or pin.spinning then return end -- already in the set (StopPortalSpin takes it out)
	local s = PortalSpin()
	if s then
		s:Add(pin.glyph, pin:GetParent())
		pin.spinning = true
	end
end
local function StopPortalSpin(pin)
	pin.spinning = nil
	if portalSpin and pin.glyph then portalSpin:Remove(pin.glyph) end
end

local function NewPin(parent)
	local pin = NewFrame("Button", parent)
	pin:SetSize(PIN, PIN)
	pin:EnableMouse(true)
	pin:RegisterForClicks("LeftButtonUp")
	pin:SetScript("OnHide", function(self)
		W.Safe("map pin", function()
			if self.auraRing then self.auraRing:Hide() end
			StopPortalSpin(self) -- hidden (or the map closed): it stops turning
		end)
	end)

	-- the three-colour aura ring shown while the driver is open
	local auraRing = Aura(pin, PIN)
	auraRing:Hide()
	pin.auraRing = auraRing

	-- the soft ring that grows and fades while the driver is open
	local pulse = NewFrame("Frame", pin)
	pulse:SetSize(PIN, PIN)
	pulse:SetPoint("CENTER", pin, "CENTER", 0, 0)
	local soft = pulse:CreateTexture(nil, "BACKGROUND")
	soft:SetSize(PIN * 1.4, PIN * 1.4)
	soft:SetPoint("CENTER", pulse, "CENTER", 0, 0)
	soft:SetTexture(MEDIA .. "glow")
	Accent(soft, 0.55)
	local ring = pulse:CreateTexture(nil, "ARTWORK")
	ring:SetAllPoints(pulse)
	ring:SetTexture(MEDIA .. "ring")
	Accent(ring, 1)
	local ag = pulse:CreateAnimationGroup()
	ag:SetLooping("REPEAT")
	local grow = ag:CreateAnimation("Scale")
	ScaleTo(grow, 0.8, 2.1)
	grow:SetDuration(PULSE_PERIOD)
	grow:SetSmoothing("OUT")
	local fade = ag:CreateAnimation("Alpha")
	fade:SetFromAlpha(0.5)
	fade:SetToAlpha(0)
	fade:SetDuration(PULSE_PERIOD)
	fade:SetSmoothing("OUT")
	pulse:Hide()
	pin.pulse, pin.pulseAnim, pin.pulsePeriod = pulse, ag, PULSE_PERIOD

	-- the glow: stronger for cheaper open drivers (W.Prominence); gold and breathing for the creator
	local aura = NewFrame("Frame", pin)
	aura:SetSize(PIN, PIN)
	aura:SetPoint("CENTER", pin, "CENTER", 0, 0)
	local av = aura:CreateTexture(nil, "BACKGROUND")
	av:SetSize(PIN * 2.4, PIN * 2.4)
	av:SetPoint("CENTER", aura, "CENTER", 0, 0)
	av:SetTexture(MEDIA .. "glow")
	Accent(av, 1)
	local ag2 = aura:CreateTexture(nil, "BORDER")
	ag2:SetSize(PIN * 2.9, PIN * 2.9)
	ag2:SetPoint("CENTER", aura, "CENTER", 0, 0)
	ag2:SetTexture(MEDIA .. "glow")
	ag2:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.75)
	ag2:Hide()
	local breathe = aura:CreateAnimationGroup()
	breathe:SetLooping("REPEAT")
	local up = breathe:CreateAnimation("Alpha")
	up:SetFromAlpha(0.7)
	up:SetToAlpha(1)
	up:SetDuration(1.1)
	up:SetSmoothing("IN_OUT")
	up:SetOrder(1)
	local down = breathe:CreateAnimation("Alpha")
	down:SetFromAlpha(1)
	down:SetToAlpha(0.7)
	down:SetDuration(1.1)
	down:SetSmoothing("IN_OUT")
	down:SetOrder(2)
	aura:Hide()
	pin.aura, pin.auraViolet, pin.auraGold, pin.breathe = aura, av, ag2, breathe

	-- the pin itself
	local body = NewFrame("Frame", pin)
	body:SetAllPoints(pin)
	local shadow = body:CreateTexture(nil, "BACKGROUND")
	shadow:SetSize(PIN * 1.7, PIN * 1.7)
	shadow:SetPoint("CENTER", body, "CENTER", 0, -2)
	shadow:SetTexture(MEDIA .. "shadow")
	shadow:SetVertexColor(0, 0, 0, 0.6)
	local halo = body:CreateTexture(nil, "BORDER")
	halo:SetSize(PIN + 12, PIN + 12)
	halo:SetPoint("CENTER", body, "CENTER", 0, 0)
	halo:SetTexture(MEDIA .. "ring")
	halo:SetVertexColor(BRIGHT[1], BRIGHT[2], BRIGHT[3], 1) -- the chosen driver: a violet ring
	halo:Hide()
	local edge = body:CreateTexture(nil, "ARTWORK")
	edge:SetAllPoints(body)
	edge:SetTexture(MEDIA .. "circle")
	edge:SetVertexColor(1, 1, 1, 1)
	local fill = body:CreateTexture(nil, "OVERLAY", nil, 1)
	fill:SetSize(PIN - 4, PIN - 4)
	fill:SetPoint("CENTER", body, "CENTER", 0, 0)
	fill:SetTexture(MEDIA .. "circle")
	fill:SetVertexColor(FILL[1], FILL[2], FILL[3], 1)
	-- the face: the author's portal art, or the white summon glyph if that file isn't there
	local glyph = body:CreateTexture(nil, "OVERLAY", nil, 2)
	glyph:SetPoint("CENTER", body, "CENTER", 0, 0)
	local okp, loaded = pcall(glyph.SetTexture, glyph, MEDIA .. "portal")
	pin.portal = okp and loaded ~= false
	if pin.portal then
		glyph:SetSize(PIN - 6, PIN - 6)
	else
		W.Theme.SetIcon(glyph, "summon")
		glyph:SetSize(PIN * 0.6, PIN * 0.6)
	end
	pin.body, pin.halo, pin.fill, pin.glyph, pin.edge = body, halo, fill, glyph, edge

	-- decorations: the creator's gold ring, the favourite heart, plain crown/badge icons
	local deco = NewFrame("Frame", pin)
	deco:SetAllPoints(pin)
	local gold = deco:CreateTexture(nil, "ARTWORK")
	gold:SetSize(PIN + 6, PIN + 6)
	gold:SetPoint("CENTER", deco, "CENTER", 0, 0)
	gold:SetTexture(MEDIA .. "ring")
	gold:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
	gold:Hide()
	pin.goldRing = gold
	-- the heart: two circles and a square turned 45 degrees (no heart texture needed)
	local heart = NewFrame("Frame", deco)
	heart:SetSize(10, 10)
	heart:SetPoint("CENTER", pin, "TOPLEFT", 2, -2)
	local HEART = hex("FF5C9A")
	for i, dx in ipairs({ -2.2, 2.2 }) do
		local c = heart:CreateTexture(nil, "OVERLAY")
		c:SetTexture(MEDIA .. "circle")
		c:SetSize(6, 6)
		c:SetPoint("CENTER", heart, "CENTER", dx, 1.4)
		c:SetVertexColor(HEART[1], HEART[2], HEART[3], 1)
	end
	local sq = heart:CreateTexture(nil, "OVERLAY")
	sq:SetSize(5.6, 5.6)
	sq:SetPoint("CENTER", heart, "CENTER", 0, -0.9)
	sq:SetColorTexture(HEART[1], HEART[2], HEART[3], 1)
	if sq.SetRotation then pcall(sq.SetRotation, sq, math.rad(45)) end
	heart:Hide()
	pin.heart = heart
	pin.deco = deco
	pin.badges = {}       -- badge id -> its frame (W.FX.Badge) or plain icon
	-- the creator's sparkle: two glints that twinkle in turn
	local sparkle = NewFrame("Frame", pin)
	sparkle:SetAllPoints(pin)
	local glints = {}
	for i, at in ipairs({ { 0.62, 0.55 }, { -0.6, -0.42 } }) do
		local g = NewFrame("Frame", sparkle)
		g:SetSize(10, 10)
		g:SetPoint("CENTER", sparkle, "CENTER", at[1] * PIN, at[2] * PIN)
		local t = g:CreateTexture(nil, "OVERLAY")
		t:SetAllPoints(g)
		W.Theme.SetIcon(t, "star")
		t:SetVertexColor(1, 0.93, 0.7, 1)
		local tw = g:CreateAnimationGroup()
		tw:SetLooping("REPEAT")
		-- dark for a while (the two glints take turns), flash on, fade out
		local wait = tw:CreateAnimation("Alpha")
		wait:SetFromAlpha(0)
		wait:SetToAlpha(0)
		wait:SetDuration(i == 1 and 0.3 or 1.4)
		wait:SetOrder(1)
		local on = tw:CreateAnimation("Alpha")
		on:SetFromAlpha(0)
		on:SetToAlpha(1)
		on:SetDuration(0.35)
		on:SetOrder(2)
		local off = tw:CreateAnimation("Alpha")
		off:SetFromAlpha(1)
		off:SetToAlpha(0)
		off:SetDuration(0.55)
		off:SetOrder(3)
		local rest = tw:CreateAnimation("Alpha")
		rest:SetFromAlpha(0)
		rest:SetToAlpha(0)
		rest:SetDuration(i == 1 and 1.4 or 0.3)
		rest:SetOrder(4)
		g.anim = tw
		glints[i] = g
	end
	sparkle:Hide()
	pin.sparkle, pin.glints = sparkle, glints

	-- the price tag under the chosen driver's pin
	local tag = NewFrame("Frame", pin)
	tag:SetSize(44, 16)
	-- (#15) the aura frame reaches 12 px below the pin (ApplyAuraSizes: radius + 9, outline + 3), so the tag starts below it
	tag:SetPoint("TOP", pin, "BOTTOM", 0, -(12 + 3))
	local tl = tag:CreateTexture(nil, "BACKGROUND")
	tl:SetSize(8, 16)
	tl:SetPoint("LEFT", tag, "LEFT", 0, 0)
	tl:SetTexture(MEDIA .. "circle")
	tl:SetTexCoord(0, 0.5, 0, 1)
	tl:SetVertexColor(FILL[1], FILL[2], FILL[3], 1)
	local tr = tag:CreateTexture(nil, "BACKGROUND")
	tr:SetSize(8, 16)
	tr:SetPoint("RIGHT", tag, "RIGHT", 0, 0)
	tr:SetTexture(MEDIA .. "circle")
	tr:SetTexCoord(0.5, 1, 0, 1)
	tr:SetVertexColor(FILL[1], FILL[2], FILL[3], 1)
	local tm = tag:CreateTexture(nil, "BACKGROUND")
	tm:SetPoint("TOPLEFT", tag, "TOPLEFT", 8, 0)
	tm:SetPoint("BOTTOMRIGHT", tag, "BOTTOMRIGHT", -8, 0)
	tm:SetColorTexture(FILL[1], FILL[2], FILL[3], 1)
	local text = tag:CreateFontString(nil, "OVERLAY")
	local T = W.Theme
	if not (type(T) == "table" and type(T.SetFont) == "function" and pcall(T.SetFont, text, "caption", "bold")) then
		local okf, set = pcall(text.SetFont, text, "Fonts\\ARIALN.TTF", 11, "")
		if (not okf or set == false) and GameFontNormal then pcall(text.SetFontObject, text, GameFontNormal) end
	end
	text:SetPoint("CENTER", tag, "CENTER", 0, 0)
	text:SetTextColor(GOLD[1], GOLD[2], GOLD[3], 1)
	tag:Hide()
	pin.tag, pin.tagText = tag, text

	pin:SetScript("OnEnter", function(self)
		W.Safe("map pin", function()
			self.hover = true
			PlaceOne(self)
			Tooltip(self)
		end)
	end)
	pin:SetScript("OnLeave", function(self)
		W.Safe("map pin", function()
			self.hover = false
			PlaceOne(self)
			if W.Theme and W.Theme.TipHide then W.Theme.TipHide(self) end
		end)
	end)
	local function onPinClick(self)
		W.Safe("map pin", function()
			if not self.data or not self.data.can then return end
			if W.Theme and W.Theme.TipHide then W.Theme.TipHide(self) end
			W.UI.Act(Mod, "open", self.key)
		end)
	end
	if W.GamepadUI() then -- (PST-01 B) no click script with the Gamepad UI on: the global mouse events
		ClickOver(pin, onPinClick)
	else
		pin:SetScript("OnClick", function(self)
			onPinClick(self)
		end)
	end
	pin:Hide()
	return pin
end

local function Desaturate(t, on)
	if t.SetDesaturated then pcall(t.SetDesaturated, t, on) end
end


local function Plain(pin, file, size, colour)
	local t = pin.deco:CreateTexture(nil, "OVERLAY")
	plainIcon[t] = true
	W.Theme.SetIcon(t, file)
	t:SetSize(size, size)
	if colour then t:SetVertexColor(colour[1], colour[2], colour[3], 1) end
	return t
end

-- the spinning crown over the creator's or VIG's pin (W.FX.Crown, else a plain gold star)
local function ShowCrown(pin, v, look)
	local who = v.id
	-- (2.8.2) the same driver's crown is already up and in place (HideCrown clears pin.crown): no seed, no key, no table lookup
	if pin.crown and pin.crownWho == who and pin.crownLook == look then return end
	local seed = Seed(who)
	local ckey = (look or "") .. ":" .. tostring(seed)
	pin.crowns = pin.crowns or {}
	local c = pin.crowns[ckey]
	if not c then
		if W.FX and type(W.FX.Crown) == "function" then
			local ok, f = pcall(W.FX.Crown, pin.deco, 22, seed, look)
			if ok and type(f) == "table" then c = f end
		end
		if not c then c = Plain(pin, "star", 14, GOLD) end
		if pin.level and not plainIcon[c] and c.SetFrameLevel then pcall(c.SetFrameLevel, c, pin.level + 4) end
		pin.crowns[ckey] = c
	end
	if pin.crown == c then return end -- already up, in place (HideCrown clears pin.crown)
	for k, other in pairs(pin.crowns) do
		if other ~= c then pcall(other.Hide, other) end
	end
	pcall(c.ClearAllPoints, c)
	pcall(c.SetPoint, c, "BOTTOM", pin, "TOP", 0, -4)
	pcall(c.Show, c)
	pin.crown = c
	pin.crownWho, pin.crownLook = who, look
end

local function HideCrown(pin)
	if pin.crowns then
		for _, c in pairs(pin.crowns) do pcall(c.Hide, c) end
	end
	pin.crown = nil
end

-- (2.9.2) top-rank driver's title medal above their map pin (never replacing Founder or VIG crowns)
local function ShowTopMedal(pin, id)
	if not id then
		if pin.topMedals then
			for _, m in pairs(pin.topMedals) do pcall(m.Hide, m) end
		end
		pin.topMedalId = nil
		return
	end
	if pin.topMedalId == id and pin.topMedals and pin.topMedals[id] then return end
	pin.topMedals = pin.topMedals or {}
	local m = pin.topMedals[id]
	if not m and W.FX and type(W.FX.Flipbook) == "function" then
		local ok, f = pcall(W.FX.Flipbook, pin.deco, "title_" .. id, 18)
		if ok and type(f) == "table" then
			if pin.level and f.SetFrameLevel then pcall(f.SetFrameLevel, f, pin.level + 4) end
			pin.topMedals[id] = f
			m = f
		end
	end
	for k, other in pairs(pin.topMedals) do
		if k ~= id then pcall(other.Hide, other) end
	end
	if m then
		pcall(m.ClearAllPoints, m)
		pcall(m.SetPoint, m, "BOTTOM", pin, "TOP", 0, -2)
		pcall(m.Show, m)
		pin.topMedalId = id
	end
end

-- the driver's badge at the pin's lower right (W.FX.Badge, else W.BADGES' plain icon)
local function ShowBadge(pin, v, gold)
	local info = BadgeInfo(v.badge)
	local want = info and info.id
	local bkey = want and (want .. (gold and "_gold" or "")) or nil
	if pin.badgeUp == bkey then return end -- the same badge, already up and in place (or none, none up)
	pin.badgeUp = bkey
	for id, b in pairs(pin.badges) do
		if id ~= bkey then pcall(b.Hide, b) end
	end
	if not want then return end
	local b = pin.badges[bkey]
	if not b then
		if W.FX and type(W.FX.Badge) == "function" then
			local ok, f = pcall(W.FX.Badge, pin.deco, want, 14, gold)
			if ok and type(f) == "table" then b = f end
		end
		if not b then
			b = pin.deco:CreateTexture(nil, "OVERLAY")
			plainIcon[b] = true
			local tex = info.tex
			if not (type(tex) == "string" or type(tex) == "number") then tex = MEDIA .. "badge" end
			if not pcall(b.SetTexture, b, tex) then b:SetTexture(MEDIA .. "badge") end
			b:SetSize(14, 14)
		end
		if pin.level and not plainIcon[b] and b.SetFrameLevel then pcall(b.SetFrameLevel, b, pin.level + 4) end
		pin.badges[bkey] = b
	end
	pcall(b.ClearAllPoints, b)
	pcall(b.SetPoint, b, "CENTER", pin, "BOTTOMRIGHT", -2, 3)
	pcall(b.Show, b)
end

local function StartCreator(pin)
	if pin.creatorOn then return end
	pin.creatorOn = true
	pin.goldRing:Show()
	pin.auraGold:Show()
	pin.sparkle:Show()
	for _, g in ipairs(pin.glints) do g.anim:Play() end
	pin.breathe:Play()
end

local function StopCreator(pin)
	if not pin.creatorOn then return end
	pin.creatorOn = false
	pin.goldRing:Hide()
	pin.auraGold:Hide()
	for _, g in ipairs(pin.glints) do g.anim:Stop() end
	pin.sparkle:Hide()
	pin.breathe:Stop()
	HideCrown(pin)
end

-- Draw(pin, v): the pin as its data says (Mod.Data)
local function Draw(pin, v)
	pin.data = v
	local state = v.state
	pin.chosen, pin.creator, pin.rank = v.chosen, v.creator, v.rank
	-- the rim says the state: open bright violet, busy amber, paused grey-violet (the creator or top-rank driver: gold)
	local rim = state == "open" and BRIGHT or (state == "busy" and AMBER or PAUSED)
	if (v.creator or v.top) and state ~= "paused" then rim = GOLD end
	-- (only Paint colours the rim, the mark and the body: the same state and rim are not written again)
	if pin.rimSet ~= rim then
		pin.rimSet = rim
		pin.edge:SetVertexColor(rim[1], rim[2], rim[3], 1)
	end
	if pin.stateSet ~= state then
		pin.stateSet = state
		if state == "open" then
			pin.glyph:SetVertexColor(1, 1, 1, 1)
			if pin.portal then Desaturate(pin.glyph, false) end
			pin.body:SetAlpha(1)
		else
			pin.glyph:SetVertexColor(0.85, 0.85, 0.85, state == "paused" and 0.7 or 0.9)
			if pin.portal then Desaturate(pin.glyph, state == "paused") end
			pin.body:SetAlpha(state == "paused" and 0.65 or 1)
		end
	end
	-- the VIG look: the same mark on a gold disc (Media/portal_gold: same size, same place, same turn)
	-- (2.8.2) asked once per repaint (it looks the key up): the portal mark, the crown and the badge all use the answer
	local vigGold = v.vig
	local gold = pin.portal and vigGold
	if gold ~= (pin.goldMark == true) then
		local ok, loaded = pcall(pin.glyph.SetTexture, pin.glyph, MEDIA .. (gold and "portal_gold" or "portal"))
		if gold and not (ok and loaded ~= false) then
			pcall(pin.glyph.SetTexture, pin.glyph, MEDIA .. "portal") -- the file is not there yet (no restart): the usual mark
			gold = false
		end
		pin.goldMark = gold
	end
	-- only the creator's pin (and the chosen one) animate for ever; the rest glow still
	if v.pulse then StartPulse(pin) else StopPulse(pin) end
	if pin.auraRing then
		pin.auraRing:SetGold(v.ring)
		if v.lit then
			pin.auraRing:Start()
		else
			pin.auraRing:Hide()
		end
	end
	local glowAlpha = v.strength > 0 and v.strength or false
	if pin.glowSet ~= glowAlpha then -- (only Paint shows, hides or fades the glow)
		pin.glowSet = glowAlpha
		if glowAlpha then
			pin.aura:SetAlpha(glowAlpha)
			pin.auraViolet:SetAlpha(1)
			pin.aura:Show()
		else
			pin.aura:Hide()
		end
	end
	if v.creator then
		StartCreator(pin)
		ShowCrown(pin, v)
		ShowTopMedal(pin, nil)
	elseif vigGold then
		StopCreator(pin)
		ShowCrown(pin, v, "gold")
		ShowTopMedal(pin, nil)
	else
		StopCreator(pin)
		HideCrown(pin)
		local medalId = v.top and W.FX and type(W.FX.TitleForRung) == "function" and W.FX.TitleForRung(v.rung, false) or nil
		ShowTopMedal(pin, medalId)
	end
	ShowBadge(pin, v, vigGold)
	StartPortalSpin(pin)
	local fav = v.fav
	if pin.heartSet ~= fav then
		pin.heartSet = fav
		if fav then pin.heart:Show() else pin.heart:Hide() end
	end
	local price = v.price
	if pin.priceSet ~= price then -- (the halo and the tag: only Paint shows, hides or words them)
		pin.priceSet = price
		if price then
			pin.halo:Show()
			pin.tagText:SetText(price)
			pin.tag:SetWidth(math.max(36, #price * 6 + 18))
			pin.tag:Show()
		else
			pin.halo:Hide()
			pin.tag:Hide()
		end
	end
end

-- Paint(pin, d, chosen, glow, creator): one pin by itself, from the driver as the engine knows them
local arg = {}
local function Paint(pin, d, chosen, glow, creator)
	arg.d, arg.chosen, arg.glow, arg.creator = d, chosen, glow, creator
	pin.own = Data(arg, pin.own)
	Draw(pin, pin.own)
end

-- internals other modules use (bound at load by later modules, or called late)
Mod.AURA = AURA
Mod.Aura = Aura
Mod.CanvasMetrics = CanvasMetrics
Mod.Draw = Draw
Mod.NewPin = NewPin
Mod.PORTAL_TURN = PORTAL_TURN
Mod.Paint = Paint
Mod.PortalSpin = PortalSpin -- (for tests: the shared set the portal marks turn in, nil until a pin is painted)
Mod.Place = Place
Mod.SetLevels = SetLevels
Mod.StopCreator = StopCreator
Mod.StopPortalSpin = StopPortalSpin
Mod.StopPulse = StopPulse
Mod.Tooltip = Tooltip -- (BRIEF15, for tests: the pin's tooltip without placing it)
