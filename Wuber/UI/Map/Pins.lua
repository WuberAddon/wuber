-- Module: UI.Map.Pins
-- Purpose: A driver's pin on the world map: what it shows (Mod.Data, Mod.Tip), what a click does (Mod.Acts), its drawing (a small portal
--   that turns, a rim in the colour of its state, a ring with a light running round it, crown, medal, badge, heart), and the small price
--   tag the flight map uses too.
-- API: (none)
-- Internals: Acts, CanvasMetrics, Data, Draw, NewPin, PORTAL_TURN, Paint, Place, PriceTag, Ring, SetLevels, StopCreator, StopPulse, Tip,
--   Tooltip
-- Uses: UI.Map.Base
-- Later: (none)
-- Events: listens Listen SETTINGS, On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED; fires (none)
-- Standalone: no
-- Test: tests/ui/map/pins_test.lua
-- Also tested in: tests/v3_maps/data_test.lua, tests/v24/aura_test.lua, tests/fx/portal_pin_spin_test.lua
-- From: Map.lua 382-863 (Wuber 2.2.1); drawn anew in 3.0.0
--
local _, W = ...
local Mod = W.Module("UI.Map.Pins", { "UI.Map.Base" })
local BaseMod = W.Mod("UI.Map.Base")
local BadgeInfo = BaseMod.BadgeInfo
local CREATOR_SCALE = BaseMod.CREATOR_SCALE
local Canvas = BaseMod.Canvas
local Driver = BaseMod.Driver
local ClickOver = BaseMod.ClickOver
local IsFav = BaseMod.IsFav
local MEDIA = BaseMod.MEDIA
local NewFrame = BaseMod.NewFrame
local OnMap = BaseMod.OnMap
local PIN = BaseMod.PIN
local Pic = BaseMod.Pic
local ScaleTo = BaseMod.ScaleTo
local Seed = BaseMod.Seed
local Text = BaseMod.Text
local call = BaseMod.call
local plainIcon = BaseMod.plainIcon
local T, FX = W.Theme, W.FX

---------------------------------------------------------------------------
-- Where a pin stands
---------------------------------------------------------------------------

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
	out.strength = glow > 0 and out.lit and math.min(1, 0.12 + 0.88 * glow) or 0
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
-- [draw]
local PORTAL_TURN = 4 -- (2.6.0, the maintainer: "All of them 4s") seconds for one turn, anticlockwise

-- A colour on the map, by its name here. PALE: how strong that part is.
local function Tint(t, role, alpha)
	local r, g, b = OnMap(role)
	t:SetVertexColor(r, g, b, alpha or 1)
end

---------------------------------------------------------------------------
-- The ring: a thin line round a driver's pin, or round a flight point, with a light that runs along it anticlockwise. It is hollow: on
-- the flight map the game's own flight point stands in it.
---------------------------------------------------------------------------
-- Ring(host, inner) -> ring: ring.frame is inner + 24 wide (inner: what stands in it). ring:Start() shows it and lets the light run while
-- things may move (Effects Full, no Reduce motion, no fight), else it is shown still, without the light; ring:Stop(), ring:Hide(),
-- ring:Turning(), ring:SetSize(inner), ring:SetTone("open" | "gold" | "plain").
local RING_ROOM = 24
local TONE = { open = { "accent", 0.95 }, gold = { "gold", 1 }, plain = { "off", 0.6 } } -- the line's colour and strength
local rings = setmetatable({}, { __mode = "k" })
local lights = setmetatable({}, { __mode = "k" }) -- the frame a map's pins stand on -> all their lights, turned by one script

local Ring = {}
Ring.__index = Ring
function Ring:SetSize(inner)
	inner = tonumber(inner) or PIN
	if inner <= 0 then inner = PIN end
	self.size = inner
	local line = inner + RING_ROOM - 5
	self.frame:SetSize(inner + RING_ROOM, inner + RING_ROOM)
	self.outline:SetSize(line + 2, line + 2)
	self.line:SetSize(line, line)
	self.light:SetSize(line, line)
end
function Ring:Paint()
	local tone = TONE[self.tone]
	Tint(self.line, tone[1], tone[2])
end
function Ring:SetTone(tone)
	if self.tone == tone then return end
	self.tone, self.gold = tone, tone == "gold"
	self:Paint()
end
local function lightsOf(ring, make)
	local on = ring.host:GetParent() or ring.host
	if not lights[on] and make then lights[on] = T.Animate.SpinSet(PORTAL_TURN, false, { fxOff = true }) end
	return lights[on], on
end
function Ring:Dark()
	self.turning = false
	self.light:Hide() -- (a light that stands still looks like a smudge)
	if self.set then self.set:Remove(self.light) end
end
function Ring:Start()
	local turn = self.tone ~= "plain" and T.MayMove() == "full"
	-- already up and turning (or still) as asked: nothing to show again (every way down goes through Stop, which clears wantTurn)
	if self.wantTurn and self.turning == turn then return end
	self.wantTurn = true
	self.frame:Show()
	self.up = true
	if turn then
		self.turning = true
		local set, on = lightsOf(self, true)
		self.set = set
		set:Add(self.light, on)
		self.light:Show()
	else
		self:Dark()
	end
end
function Ring:Stop()
	self.wantTurn = false
	self:Dark()
end
function Ring:Hide()
	-- (2.8.2) already put down by Hide and not brought up since: a busy or paused driver's ring is not hidden again on every repaint
	if self.up == false then return end
	self.up = false
	self:Stop()
	self.frame:Hide()
end
function Ring:Turning() return self.turning == true end

local function NewRing(host, inner)
	local frame = NewFrame("Frame", host)
	frame:SetPoint("CENTER", host, "CENTER", 0, 0)
	frame:EnableMouse(false)
	local ring = setmetatable({ frame = frame, host = host, tone = "open", gold = false, turning = false, wantTurn = false }, Ring)
	ring.outline = Pic(frame, "wave", "ring", nil, "BACKGROUND", 0) -- (a dark line round it: the map may be snow)
	ring.outline:SetVertexColor(0, 0, 0, 0.7)
	ring.line = Pic(frame, "wave", "ring", nil, "ARTWORK", 0) -- (a fine line with a soft light on its inner side)
	ring.light = Pic(frame, "sweep", "arc", nil, "ARTWORK", 1)
	ring.light:SetVertexColor(1, 1, 1, 1)
	ring.light:Hide()
	ring:SetSize(inner)
	ring:Paint()
	T.OnTheme(frame, function() ring:Paint() end)
	frame:SetScript("OnHide", function() ring:Stop() end)
	host:HookScript("OnHide", function() ring:Stop() end)
	rings[ring] = true
	return ring
end
local function RingsAgain()
	for ring in pairs(rings) do
		if ring.wantTurn and ring.frame:IsShown() then ring:Start() end
	end
end

---------------------------------------------------------------------------
-- The price tag: a small piece of glass with a price, under a chosen pin and beside a flight point
---------------------------------------------------------------------------
-- PriceTag(parent, kind, swirl) -> tag: a "Frame" or a "Button" (tag.text), made bare and parented after. swirl: a small portal stands
-- before the price. tag:Say(words) -> its width; tag:Lit(on): its edge in the accent, under the mouse.
local TAG = { h = 20, pad = 9, least = 34, swirl = 14, gap = 5 }
local function PriceTag(parent, kind, swirl)
	local tag = NewFrame(kind or "Frame", parent)
	tag:SetSize(TAG.least, TAG.h)
	tag.surface = T.Surface(tag, "float")
	tag.text = T.Text(tag, "sub", "fare", "CENTER", "bold")
	local before = 0
	if swirl then
		tag.swirl = FX.Portal(tag, TAG.swirl, { disc = true, turn = PORTAL_TURN })
		if tag.swirl then
			tag.swirl:SetPoint("LEFT", tag, "LEFT", 3, 0)
			before = 3 + TAG.swirl + TAG.gap - TAG.pad
		end
	end
	tag.text:SetPoint("CENTER", tag, "CENTER", before / 2, 0)
	function tag:Say(words)
		if self.said ~= words then
			self.said = words
			self.text:SetText(words)
			self.w = math.max(TAG.least, math.ceil(T.FitWidth(self.text, words) + 2 * TAG.pad + before))
			self:SetWidth(self.w)
		end
		return self.w
	end
	function tag:Lit(on)
		if on then self.surface.edge:Even("accent", 1) else self.surface:SetKind("float") end
	end
	return tag
end

---------------------------------------------------------------------------
-- The pin
---------------------------------------------------------------------------

local LEVEL = { ring = 1, pulse = 1, body = 2, portal = 3, deco = 3, heart = 4, sparkle = 5, tag = 6 } -- over the pin's own (the glow: 0)
local function Raise(pin, f, by)
	if f and pin.level and not plainIcon[f] and f.SetFrameLevel then pcall(f.SetFrameLevel, f, pin.level + by) end
end
local function SetLevels(pin, level)
	if pin.level == level then return end
	pin.level = level
	pin:SetFrameLevel(level)
	Raise(pin, pin.aura, 0)
	Raise(pin, pin.auraRing.frame, LEVEL.ring)
	for name, by in pairs(LEVEL) do Raise(pin, pin[name], by) end
	for _, f in ipairs(pin.glints) do Raise(pin, f, LEVEL.sparkle) end
	for _, list in ipairs({ pin.crowns or {}, pin.topMedals or {}, pin.badges }) do
		for _, f in pairs(list) do Raise(pin, f, LEVEL.heart) end
	end
end

-- (playtest) one soft ring every 3 s, like the Waiting for riders ring
local PULSE_PERIOD = 3
local ringing = setmetatable({}, { __mode = "k" }) -- the pins whose ring plays (Reduce motion stops them)
local function StartPulse(pin)
	if pin.pulsing or T.ReduceMotion() then return end
	pin.pulsing, ringing[pin] = true, true
	pin.pulse:Show()
	pin.pulseAnim:Play()
end
local function StopPulse(pin)
	if not pin.pulsing then return end
	pin.pulsing, ringing[pin] = false, nil
	pin.pulseAnim:Stop()
	pin.pulse:Hide()
end

local function Fades(frame, loop, ...) -- alpha steps, one after another: { from, to, seconds, smooth }
	local ag = frame:CreateAnimationGroup()
	if loop then ag:SetLooping("REPEAT") end
	for i, step in ipairs({ ... }) do
		local a = ag:CreateAnimation("Alpha")
		a:SetFromAlpha(step[1])
		a:SetToAlpha(step[2])
		a:SetDuration(step[3])
		if step[4] then a:SetSmoothing(step[4]) end
		a:SetOrder(i)
	end
	return ag
end
local function Layer(pin) -- a frame of the pin's own size, in its middle
	local f = NewFrame("Frame", pin)
	f:SetSize(PIN, PIN)
	f:SetPoint("CENTER", pin, "CENTER", 0, 0)
	return f
end

local function Tooltip(pin)
	-- (design 4) Wuber's own tip card (T.TipShow: a frame under UIParent, never under the game's map)
	local d = Driver(pin.key)
	if not d then return end
	local title, lines = Tip({ d = d, creator = pin.creator, rank = pin.rank })
	for i = #lines, 1, -1 do
		if lines[i].pioneer then
			-- a Pioneer: the shipped list only (Theme.Widgets' T.PioneerLook; a founder: none), in the theme's Pioneer colour
			local look = T.PioneerLook(pin.key)
			local spec = look and T.PIONEER[look]
			if spec then lines[i] = { spec.tip, spec.colour } else table.remove(lines, i) end
		end
	end
	T.TipShow(pin, title, lines, "ANCHOR_RIGHT")
end

-- what a pin may do on a click, with the game's Gamepad UI on too
local function OnPinClick(pin)
	W.Safe("map pin", function()
		if not pin.data or not pin.data.can then return end
		T.TipHide(pin)
		W.UI.Act(Mod, "open", pin.key)
	end)
end

local function NewPin(parent)
	local pin = NewFrame("Button", parent)
	pin:SetSize(PIN, PIN)
	pin:EnableMouse(true)
	pin:RegisterForClicks("LeftButtonUp")
	pin:SetScript("OnHide", function(self) W.Safe("map pin", self.auraRing.Hide, self.auraRing) end)

	-- behind it: the glow, stronger for cheaper open drivers; the creator's breathes
	pin.aura = Layer(pin)
	pin.auraGlow = Pic(pin.aura, "glow", "glow", PIN * 3.4, "BACKGROUND", 0)
	pin.breathe = Fades(pin.aura, true, { 0.6, 1, 1.1, "IN_OUT" }, { 1, 0.6, 1.1, "IN_OUT" })
	pin.aura:Hide()

	-- the ring with the light, while the driver is open
	pin.auraRing = NewRing(pin, PIN)
	pin.auraRing:Hide()

	-- the soft ring that runs outwards (the creator, and the driver of your ride)
	pin.pulse = Layer(pin)
	pin.pulseRing = Pic(pin.pulse, "wave", "ring", PIN, "ARTWORK", 0)
	local ag = pin.pulse:CreateAnimationGroup()
	ag:SetLooping("REPEAT")
	local grow = ag:CreateAnimation("Scale")
	ScaleTo(grow, 0.8, 2.4)
	grow:SetDuration(PULSE_PERIOD)
	grow:SetSmoothing("OUT")
	local fade = ag:CreateAnimation("Alpha")
	fade:SetFromAlpha(0.8)
	fade:SetToAlpha(0)
	fade:SetDuration(PULSE_PERIOD)
	fade:SetSmoothing("OUT")
	pin.pulse:Hide()
	pin.pulseAnim, pin.pulsePeriod = ag, PULSE_PERIOD

	-- the pin itself: a soft shadow, a dark line, the rim in the colour of its state, the portal in its dark disc
	local body = Layer(pin)
	pin.body = body
	local shadow = Pic(body, "discglow", "shadow", PIN * 1.75, "BACKGROUND", 0)
	shadow:SetPoint("CENTER", body, "CENTER", 0, -1.5)
	shadow:SetVertexColor(0, 0, 0, 0.6)
	pin.halo = Pic(body, "wave", "ring", PIN + 9, "BORDER", 0) -- the chosen driver
	pin.halo:Hide()
	Pic(body, nil, "circle", PIN + 2, "BORDER", 1):SetVertexColor(0, 0, 0, 0.85)
	pin.edge = Pic(body, nil, "circle", PIN, "ARTWORK", 0)
	pin.fill = Pic(body, nil, "circle", PIN - 3, "ARTWORK", 1)
	pin.fill:SetVertexColor(0, 0, 0, 1)
	pin.portal = FX.Portal(body, PIN - 3, { disc = true, turn = PORTAL_TURN })
	if pin.portal then
		pin.portal:SetPoint("CENTER", body, "CENTER", 0, 0)
	else -- (it could not be made: the summon sign, which never turns)
		pin.glyph = T.Icon(body, "summon", PIN * 0.6, { 1, 1, 1, 1 }, "OVERLAY")
		pin.glyph:SetPoint("CENTER", body, "CENTER", 0, 0)
	end

	-- on it: the creator's gold ring and two glints, the favourite's heart
	pin.deco = Layer(pin)
	pin.goldRing = Pic(pin.deco, "wave", "ring", PIN + 6, "ARTWORK", 0)
	pin.goldRing:Hide()
	local heart = NewFrame("Frame", pin.deco)
	heart:SetSize(12, 12)
	heart:SetPoint("CENTER", pin, "TOPLEFT", 2, -2)
	Pic(heart, nil, "circle", 14, "ARTWORK", 0):SetVertexColor(0, 0, 0, 0.85)
	T.Icon(heart, "heart", 9, { 1, 0.36, 0.6, 1 }, "OVERLAY"):SetPoint("CENTER", heart, "CENTER", 0, 0)
	heart:Hide()
	pin.heart, pin.deco.heart = heart, heart
	pin.badges = {} -- badge id -> its frame (W.FX.Badge) or plain icon
	pin.sparkle, pin.glints = Layer(pin), {}
	for i, at in ipairs({ { 0.62, 0.55 }, { -0.6, -0.42 } }) do
		local g = NewFrame("Frame", pin.sparkle)
		g:SetSize(16, 16)
		g:SetPoint("CENTER", pin.sparkle, "CENTER", at[1] * PIN, at[2] * PIN)
		Pic(g, "spark", "glow", 16, "OVERLAY", 0):SetVertexColor(1, 0.95, 0.78, 1)
		g:SetAlpha(0) -- (dark until its turn)
		g.anim = Fades(g, true, { 0, 0, i == 1 and 0.3 or 1.4 }, { 0, 1, 0.35 }, { 1, 0, 0.55 }, { 0, 0, i == 1 and 1.4 or 0.3 })
		pin.glints[i] = g
	end
	pin.sparkle:Hide()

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
			T.TipHide(self)
		end)
	end)
	if W.GamepadUI() then ClickOver(pin, OnPinClick) -- (PST-01 B: no click script then)
	else
		pin:SetScript("OnClick", function(self)
			OnPinClick(self)
		end)
	end
	T.OnTheme(pin, function(self)
		self.rimSet, self.glowHue = nil, nil
		if self.data then Mod.Draw(self, self.data) end
	end)
	pin:Hide()
	return pin
end

local function Plain(pin, file, size)
	local t = T.Icon(pin.deco, file, size, "white", "OVERLAY")
	plainIcon[t] = true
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
		if type(FX.Crown) == "function" then
			local ok, f = pcall(FX.Crown, pin.deco, 22, seed, look)
			if ok and type(f) == "table" then c = f end
		end
		if not c then c = Plain(pin, "star", 14) Tint(c, "gold") end
		Raise(pin, c, LEVEL.heart)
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
	if not m and type(FX.Flipbook) == "function" then
		local ok, f = pcall(FX.Flipbook, pin.deco, "title_" .. id, 18)
		if ok and type(f) == "table" then
			Raise(pin, f, LEVEL.heart)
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
		if type(FX.Badge) == "function" then
			local ok, f = pcall(FX.Badge, pin.deco, want, 14, gold)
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
		Raise(pin, b, LEVEL.heart)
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
	pin.sparkle:Show()
	for _, g in ipairs(pin.glints) do g.anim:Play() end
	pin.breathe:Play()
end
local function StopCreator(pin)
	if not pin.creatorOn then return end
	pin.creatorOn = false
	pin.goldRing:Hide()
	for _, g in ipairs(pin.glints) do g.anim:Stop() end
	pin.sparkle:Hide()
	pin.breathe:Stop()
	HideCrown(pin)
end

-- how a pin looks in each state: the rim's colour and strength, how far the portal is open, how far it steps back, the pin's own strength
local STATE = {
	open = { rim = "accent", strong = 1, open = 1, dim = 0, alpha = 1 },
	quiet = { rim = "muted", strong = 0.55, open = 0.7, dim = 0.5, alpha = 1 },
	busy = { rim = "amber", strong = 1, open = 0.25, dim = 0.6, alpha = 1 },
	paused = { rim = "off", strong = 0.6, open = 0, dim = 1, alpha = 0.7 },
}

-- Draw(pin, v): the pin as its data says (Mod.Data). What is as it was is not told to the game again.
local function Draw(pin, v)
	pin.data = v
	pin.chosen, pin.creator, pin.rank = v.chosen, v.creator, v.rank
	local look = v.state == "open" and v.quiet and "quiet" or v.state
	local gold = v.state ~= "paused" and (v.creator or v.vig or v.top)
	local rim = gold and look .. "gold" or look
	if pin.rimSet ~= rim then
		pin.rimSet = rim
		local S = STATE[look]
		Tint(pin.edge, gold and "gold" or S.rim, S.strong)
		pin.body:SetAlpha(S.alpha)
		if pin.portal then pin.portal:Set({ open = S.open, dim = S.dim, colour = gold and "founder" }) end
		if pin.glyph then pin.glyph:SetAlpha(look == "open" and 1 or 0.7) end
		Tint(pin.goldRing, "gold", 0.9)
		Tint(pin.pulseRing, gold and "gold" or "accent")
		Tint(pin.halo, gold and "gold" or "accent")
	end
	if v.pulse then StartPulse(pin) else StopPulse(pin) end
	pin.auraRing:SetTone((v.ring or gold) and "gold" or "open")
	if v.lit then pin.auraRing:Start() else pin.auraRing:Hide() end
	if not v.creator then StopCreator(pin) end
	local glow = v.strength > 0 and v.strength or false
	local hue = glow and (gold and "gold" or "accent")
	if pin.glowSet ~= glow or pin.glowHue ~= hue then
		pin.glowSet, pin.glowHue = glow, hue
		if glow then
			if pin.creatorOn then pin.breathe:Stop() end -- (the game takes no new strength while the glow breathes)
			Tint(pin.auraGlow, hue, glow)
			if pin.creatorOn then pin.breathe:Play() end
			pin.aura:Show()
		else
			pin.aura:Hide()
		end
	end
	if v.creator then
		StartCreator(pin)
		ShowCrown(pin, v)
		ShowTopMedal(pin, nil)
	elseif v.vig then
		ShowCrown(pin, v, "gold")
		ShowTopMedal(pin, nil)
	else
		HideCrown(pin)
		ShowTopMedal(pin, v.top and type(FX.TitleForRung) == "function" and FX.TitleForRung(v.rung, false) or nil)
	end
	ShowBadge(pin, v, v.vig)
	if pin.heartSet ~= v.fav then
		pin.heartSet = v.fav
		pin.heart:SetShown(v.fav)
	end
	if pin.priceSet ~= v.price then
		pin.priceSet = v.price
		if v.price then
			if not pin.tag then -- (only the chosen driver has one)
				local tag = PriceTag(pin)
				-- (#15) the ring's frame reaches 12 below the pin (half of RING_ROOM): the tag starts under it
				tag:SetPoint("TOP", pin, "BOTTOM", 0, -(12 + 3))
				pin.tag, pin.tagText = tag, tag.text
				Raise(pin, tag, LEVEL.tag)
			end
			pin.tag:Say(v.price)
			pin.tag:Show()
			pin.halo:Show()
		else
			pin.halo:Hide()
			if pin.tag then pin.tag:Hide() end
		end
	end
end
-- [end]

-- Paint(pin, d, chosen, glow, creator): one pin by itself, from the driver as the engine knows them
local arg = {}
local function Paint(pin, d, chosen, glow, creator)
	arg.d, arg.chosen, arg.glow, arg.creator = d, chosen, glow, creator
	pin.own = Data(arg, pin.own)
	Draw(pin, pin.own)
end

-- the settings, or a fight: what may move now
W.Listen("SETTINGS", function(what)
	if what ~= nil and what ~= "fx" and what ~= "reduceMotion" then return end
	RingsAgain()
	if T.ReduceMotion() then
		for pin in pairs(ringing) do StopPulse(pin) end
	end
end)
W.On("PLAYER_REGEN_DISABLED", function() W.After(0, RingsAgain) end)
W.On("PLAYER_REGEN_ENABLED", function() W.After(0, RingsAgain) end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.Acts = Acts
Mod.CanvasMetrics = CanvasMetrics
Mod.Data = Data
Mod.Draw = Draw
Mod.NewPin = NewPin
Mod.PORTAL_TURN = PORTAL_TURN
Mod.Paint = Paint
Mod.Place = Place
Mod.PriceTag = PriceTag
Mod.Ring = NewRing
Mod.SetLevels = SetLevels
Mod.StopCreator = StopCreator
Mod.StopPulse = StopPulse
Mod.Tip = Tip
Mod.Tooltip = Tooltip -- (BRIEF15, for tests: the pin's tooltip without placing it)
