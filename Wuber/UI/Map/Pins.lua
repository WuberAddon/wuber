-- Module: UI.Map.Pins
-- Purpose: A driver's pin on the world map: what it shows (Mod.Data, Mod.Tip), what a click does (Mod.Acts), its drawing (a small portal
--   that turns, a rim in the colour of its state and a sign for busy and paused, a ring with a light running round it, crown, medal, badge,
--   heart), and the small price tag the flight map uses too. Both maps' clicks go by what the player has read (Says, Under, Press).
-- API: (none)
-- Internals: Acts, CanvasMetrics, Data, Draw, Forget, Laid, MouseOn, NewPin, PORTAL_TURN, Paint, Place, PlaceAll, Press, PriceTag, Reach, Ring,
--   Says, SetLevels, StopCreator, StopPulse, Tip, Tooltip, Under, Whose
-- Uses: UI.Map.Base
-- Later: (none)
-- Events: listens Listen SETTINGS, On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED; fires (none)
-- Standalone: no
-- Test: tests/ui/map/pins_test.lua
-- Also tested in: tests/v3_maps/data_test.lua, tests/v3_maps/under_the_mouse_test.lua, tests/v24/aura_test.lua,
--   tests/fx/portal_pin_spin_test.lua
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
local MapFit = BaseMod.MapFit
local NewFrame = BaseMod.NewFrame
local OnMap = BaseMod.OnMap
local PIN = BaseMod.PIN
local Pic = BaseMod.Pic
local ScaleTo = BaseMod.ScaleTo
local Seed = BaseMod.Seed
local Text = BaseMod.Text
local call = BaseMod.call
local plainIcon = BaseMod.plainIcon
local T, FX, UI = W.Theme, W.FX, W.UI

---------------------------------------------------------------------------
-- Where a pin stands
---------------------------------------------------------------------------

local CHOSEN_SCALE, HOVER_SCALE = 1.25, 1.15
local HIT = 20 -- a pin takes the mouse this wide at the least, also where it is drawn smaller
local TAG_DROP = 12 + 3 -- how far under the pin its price tag hangs (Draw makes it)

-- The pin's frame is as large as what is drawn round the disc (pin.want), so its card stands clear of the ring; only the disc takes the
-- mouse, and on a small map a little more (pin.hit). (What stands at the disc's edge hangs on pin.body, which keeps its size.)
local function Room(pin)
	local size = math.max(pin.want, pin.hit)
	local edge = (size - pin.hit) / 2
	if pin.room == size and pin.edgeIn == edge then return end
	pin.room, pin.edgeIn = size, edge
	pin:SetSize(size, size)
	pin:SetHitRectInsets(edge, edge, edge, edge)
end
-- The words of the price tag are never smaller than they are elsewhere, however small the pin is.
local function PlaceTag(pin)
	local tag, on = pin.tag, pin.on or 1
	if not tag then return end
	local scale = math.max(1, 1 / on)
	if (tag.wide or 1) == scale then return end
	tag.wide = scale
	tag:SetScale(scale)
	tag:ClearAllPoints()
	tag:SetPoint("TOP", pin.body, "BOTTOM", 0, -TAG_DROP / scale)
end

-- how large a pin is drawn, without the mouse on it: 1 is PIN wide. fit: MapFit's
local function Drawn(pin, fit) return fit * (pin.chosen and CHOSEN_SCALE or 1) * (pin.creator and CREATOR_SCALE or 1) end
-- size and place one pin: the size that suits the map (fit, wide: MapFit's), the same at every zoom (1 / canvas scale), centred on its spot
local function Place(pin, child, w, h, s, fit, wide)
	if not fit then fit, wide = MapFit() end
	local on = Drawn(pin, fit) * (pin.hover and HOVER_SCALE or 1)
	local scale = on / (s * wide)
	pin.fit, pin.on, pin.hit = fit / wide, on, math.max(PIN, 2 * (pin.half or 0) / on)
	Room(pin)
	PlaceTag(pin)
	pin:SetScale(scale)
	pin:ClearAllPoints()
	-- offsets are in the pin's own (scaled) units; pin.dx, pin.dy: beside its spot, in pin widths, as far on the screen at every zoom
	local step = PIN * fit / (s * wide)
	pin:SetPoint("CENTER", child, "TOPLEFT", (pin.nx * w + (pin.dx or 0) * step) / scale, -(pin.ny * h + (pin.dy or 0) * step) / scale)
end

-- PlaceAll(pins, n, child, w, h, s, fit, wide): the first n pins, each in its place. A pin drawn smaller than HIT takes the mouse a little
-- past its disc (pin.half: that half, on the screen), but no further than half the way to the next disc: no click goes to a neighbour.
local function PlaceAll(pins, n, child, w, h, s, fit, wide)
	local kx, ky, step = w * s * wide, h * s * wide, PIN * fit
	for i = 1, n do
		local pin = pins[i]
		local r = PIN / 2 * Drawn(pin, fit)
		local more = HIT / 2 - r
		for j = 1, more > 0 and n or 0 do
			local o = pins[j]
			if j ~= i then
				local far = math.max(math.abs((pin.nx - o.nx) * kx + ((pin.dx or 0) - (o.dx or 0)) * step),
					math.abs((pin.ny - o.ny) * ky + ((pin.dy or 0) - (o.dy or 0)) * step))
				more = math.min(more, (far - r - PIN / 2 * Drawn(o, fit)) / 2)
				if more <= 0 then break end
			end
		end
		pin.half = more > 0 and r + more or nil
	end
	for i = 1, n do Place(pins[i], child, w, h, s, fit, wide) end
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
-- (the world map drawn anew, after a click that could not be taken; above the marks for the same reason)
local function Again() W.Map.Refresh() end

-- [data]
-- What a pin shows, as plain data: Mod.Data({ d =, chosen =, glow =, creator = }, out) -> out (the same table again at the next
-- redraw, so a redraw of 40 pins makes no new ones). d: the driver as the engine knows them.
--   id, state ("open", "busy", "paused"), chosen, creator, vig, top (their rank is the highest), rank (or nil), rung
--   quiet    a very low price: a plain pin, nothing about it is lit (the true price still stands in its words)
--   lit      open and not quiet: the ring round it is lit; ring: that ring in gold
--   strength of the glow behind it (0: none); pulse: the soft ring that runs outwards
--   badge, fav, price (the words of the tag; only the chosen one has a tag), can (a click opens them)
--   fare (in copper), place: what the card says and the click carries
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
	out.fare, out.place = W.Num(d.price) or 0, d.dest
	out.price = out.chosen and W.Money(out.fare) or false
	out.can = state ~= "paused" and not (W.myKey and d.key == W.myKey)
	return out
end

-- The words of a pin's tip: Mod.Tip({ d = }) -> its title and its lines { words, colour }. Small on purpose, it lies over the map: who, where
-- to, how much, and the one thing more that matters most now. What the pin shows by itself (crown, medal, badge, heart) is not said again;
-- the page a click opens says the rest.
local function Tip(a)
	local d = a.d
	local name = W.ShowName(Text(d.name, "?"), "driver", "as")
	local queue, team = W.Num(d.queue), W.Num(d.team) -- (team nil: crew unknown, a told row. 3: nobody needed. Neither says a word)
	local more, colour = nil, "muted"
	if W.myKey and d.key == W.myKey then
		more = W.L["This is you"]
	elseif d.state == "paused" then
		more = W.L["Paused"]
	elseif d.state == "busy" then
		more = W.L["Busy right now"]
	elseif W.Num(d.seats) == 0 then
		more = W.L["Group full"]
	elseif queue and queue > 0 then
		more = W.Plural(math.floor(queue), "%d rider waiting", "%d riders waiting")
	elseif team and team < 3 then
		more = W.Plural(3 - math.max(1, math.floor(team)), "Bring %d clicker", "Bring %d clickers")
	else
		more, colour = W.L["Click to request"], "glow"
	end
	return ServiceOf(d, name), {
		{ W.Lf("To %s", W.PlaceLabel(Text(d.dest, "?"))), "white" },
		{ W.Money(W.Num(d.price) or 0), "gold" },
		{ more, colour },
	}
end

-- [acts]
local Acts = {}

-- several drivers of one place under one pin: the list of the place; true when it opened
function Acts.crowd(place) return W.Map.BookPlace(place) end
-- a click on a pin: Wuber opens on that driver (never a paused one, never yourself). The player picked them: the first click on the
-- button of the page that opens counts at once. said: a driver's key, or what the card under the mouse says, { key =, price =, place = }:
-- then nothing opens when the driver is dearer or goes elsewhere by now -> false, "price" or "place" (the rule of the slots).
function Acts.open(said)
	local key = said
	if type(said) == "table" then key = said.key end
	local d = Driver(key)
	if not d then return false, "gone" end
	if W.myKey and key == W.myKey then return false, "self" end
	if d.state == "paused" then return false, "paused" end
	if key ~= said then
		if (W.Num(d.price) or 0) > (said.price or 0) then return false, "price" end
		if d.dest ~= said.place then return false, "place" end
	end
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
-- What the player has read. The card of a pin, and a price tag, say who, for how much and to which place, and a click opens just that. A
-- redraw can change it under a still mouse: the card is filled again at once, and for half a second a click opens nothing, because nobody
-- can have read it yet (the rule of the slots, UI/Secure.lua). A lower price of the same driver needs no such wait.
---------------------------------------------------------------------------
-- f.says = { key =, price =, place = }: what f, a pin or a price tag, says now; till, news: until when it is unread, and what changed.
-- f.face: it can be read without the mouse on it (a price tag, the chosen driver's pin).
local UNREAD = 0.5
local STOOD = 0.1 -- the game stood still for longer than this after the redraw: the time counts from the first picture after it
local SLIP = 0.3 -- so soon after a redraw, a mouse that has not moved did not come to a pin: the pin came to the mouse
local under -- the pin or the price tag that the mouse is on
local laid = { at = -1 } -- when the pins or tags were last given their places, and where the mouse was then

local function Cursor()
	if type(GetCursorPosition) ~= "function" then return nil end
	local ok, x, y = pcall(GetCursorPosition)
	if not ok then return nil end
	return W.Num(x), W.Num(y)
end
local function Laid() laid.at, laid.x, laid.y = GetTime(), Cursor() end

local function ToRead(o, news)
	local t, wait = GetTime(), {}
	o.news, o.till, o.wait = news, t + 3, wait
	W.After(0, function()
		if o.wait == wait then o.till, o.wait = (GetTime() - t > STOOD and GetTime() or t) + UNREAD, nil end
	end)
end
local function Forget(f)
	local o = f.says
	if o then o.key, o.till, o.wait = nil, nil, nil end
end
-- Says(f, key, price, place): what f says from now on
local function Says(f, key, price, place)
	local o = f.says
	if not o then o = {} f.says = o end
	if o.key ~= nil and (f.hover or f.face) then
		local news = o.key ~= key and "driver" or (price or 0) > (o.price or 0) and "price" or o.place ~= place and "place" or nil
		if news then ToRead(o, news) end
	end
	o.key, o.price, o.place = key, price, place
end
-- Under(f, on): the mouse has come to f, or left it. MouseOn() -> the pin or tag that it is on, or nil.
local function Under(f, on)
	f.hover = on
	if not on then
		if under == f then under = nil end
		return
	end
	under = f
	if not f.face then Forget(f) end
	local x, y = Cursor()
	if f.says and x and laid.x and GetTime() - laid.at < SLIP and math.abs(x - laid.x) + math.abs(y - laid.y) < 1 then ToRead(f.says, "driver") end
end
local function MouseOn() return under end

local function News(why)
	if why == "price" then return W.L["Their price has just changed."] end
	if why == "place" then return W.L["They have just moved to another place."] end
	if why == "driver" then return W.L["That has just changed. Look again."] end
	if why == "gone" then return W.L["That driver has gone offline"] end
	if why == "paused" then return W.L["That driver has paused for now"] end
	return nil
end
-- Press(f, mod, again) -> true, or false and why: a click on f does mod's act "open" with what f says. When that is unread or not true any
-- more nothing opens: again() draws the map anew, and a line says what has changed. The next click goes by the new words.
local function Press(f, mod, again)
	local o = f.says
	local did, why = false, "gone"
	if o and o.till and GetTime() < o.till then
		why = o.news
	elseif under and under ~= f and T.TipOwner() == under then
		why = "driver" -- (the card on the screen is somebody else's)
	elseif o then
		did, why = UI.Act(mod, "open", o)
	end
	if did then return true end
	again()
	local words = News(why)
	if words then UI.Toast(words, "warn") end
	return false, why
end

-- Whose(list, data, make, drop): puts the frames of list in the order of data, so that list[i] shows data[i], the frame that data[i].id had
-- last time wherever it stood: no frame turns into somebody else's under the mouse. Who is new gets one that is free, else make(). Who has
-- gone gives theirs back, drop(frame); the one under the mouse is not handed on before the next redraw. A frame's key: whose it is.
local here = {}
local function Whose(list, data, make, drop)
	local n = #data
	for i = 1, n do here[data[i].id] = true end
	for _, f in ipairs(list) do
		if f.key ~= nil and not here[f.key] then
			f.warm = (f.hover or f.tag and f.tag.hover) and true or nil
			drop(f)
			f.key = nil
		end
	end
	for i = 1, n do
		local id, own, free = data[i].id, nil, nil
		here[id] = nil
		for j = i, #list do
			local f = list[j]
			if f.key == id then own = j break end
			if not free and f.key == nil and not f.warm then free = j end
		end
		own = own or free
		if not own then
			own = #list + 1
			list[own] = make()
		end
		list[i], list[own] = list[own], list[i]
		list[i].key = id
	end
	for _, f in ipairs(list) do f.warm = nil end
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

local LEVEL = { ring = 1, pulse = 1, body = 2, portal = 3, deco = 3, heart = 4, sign = 4, sparkle = 5, tag = 6 } -- over the pin's own (the glow: 0)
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
	for _, list in ipairs({ pin.crowns or {}, pin.topMedals or {}, pin.badges, pin.signs or {} }) do
		for _, f in pairs(list) do Raise(pin, f, LEVEL.heart) end
	end
end

-- (playtest) one soft ring every 3 s, like the Waiting for riders ring
local PULSE_PERIOD = 3
local function StartPulse(pin)
	if pin.pulsing then return end
	pin.pulsing = true
	pin.pulse:Show()
	pin.pulseAnim:Play()
end
local function StopPulse(pin)
	if not pin.pulsing then return end
	pin.pulsing = false
	pin.pulseAnim:Stop()
	pin.pulse:Hide()
end
-- the creator's glow breathes, and two glints come and go
local function SetAlive(pin, on)
	if (pin.alive or false) == on then return end
	pin.alive = on
	pin.sparkle:SetShown(on)
	for _, g in ipairs(pin.glints) do
		if on then g.anim:Play() else g.anim:Stop() end
	end
	if on then pin.breathe:Play() else pin.breathe:Stop() end
end
-- What moves on a pin by itself, now: nothing with effects off, with Reduce motion or in a fight (the glow and the gold ring stay, still).
-- Asked at every Draw, and again when one of the three changes.
local made = setmetatable({}, { __mode = "k" }) -- every pin
local function Motion(pin)
	local v = pin.data
	local may = v ~= nil and T.MayMove() ~= "off"
	if may and v.pulse then StartPulse(pin) else StopPulse(pin) end
	SetAlive(pin, may and v.creator)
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
	local d = Driver(pin.key) or pin.data and pin.data.own -- (own: your own pin, you are not in your list)
	if not d then return end
	Says(pin, d.key, W.Num(d.price) or 0, d.dest)
	local title, lines = Tip({ d = d })
	-- (3.0.2) several drivers on one spot: the card names them all, and the click opens their list. The chosen driver's pin stays theirs
	local place, all
	if not pin.chosen then place, all = BaseMod.Crowd(pin, BaseMod.pins, PIN * Drawn(pin, pin.fit or 1)) end
	pin.crowd = place
	if place then title, lines = W.Lf("To %s", W.PlaceLabel(place)), BaseMod.CrowdLines(all) end
	local words = title
	for _, line in ipairs(lines) do words = words .. "\n" .. tostring(line[2]) .. " " .. tostring(line[1]) end
	if pin.tipWords == words and T.TipOwner() == pin then return end -- (a redraw that changed nothing on it)
	pin.tipWords = words
	T.TipShow(pin, title, lines, "ANCHOR_RIGHT")
end

-- what a pin may do on a click, with the game's Gamepad UI on too
local function OnPinClick(pin)
	W.Safe("map pin", function()
		if not pin.data then return end
		if pin.hover and pin.crowd then -- (what its card says)
			if Acts.crowd(pin.crowd) then T.TipHide(pin) end
			return
		end
		if not pin.data.can then return end
		if Press(pin, Mod, Again) then T.TipHide(pin) elseif pin.hover then Tooltip(pin) end
	end)
end

-- Reach(key) -> how far the pin of this driver reaches from its middle, in the units of the map's window, also under the mouse; nil when it
-- is not drawn
local function Reach(key)
	for _, pin in ipairs(BaseMod.pins) do
		if key ~= nil and pin.key == key and pin:IsShown() then
			return pin.room / 2 * Drawn(pin, pin.fit or 1) * HOVER_SCALE
		end
	end
	return nil
end

local function NewPin(parent)
	local pin = NewFrame("Button", parent)
	made[pin] = true
	pin.want, pin.hit = PIN, PIN
	Room(pin)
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
	heart:SetPoint("CENTER", body, "TOPLEFT", 2, -2)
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
			Under(self, true)
			PlaceOne(self)
			Tooltip(self)
		end)
	end)
	pin:SetScript("OnLeave", function(self)
		W.Safe("map pin", function()
			Under(self, false)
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
		self.tipWords = nil
		if T.TipOwner() == self then Tooltip(self) end -- (its card in the new colours)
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
	local ckey = look or ""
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
	elseif type(c.SetSeed) == "function" then
		pcall(c.SetSeed, c, seed)
	end
	pin.crownWho, pin.crownLook = who, look
	if pin.crown == c then return end -- already up, in place (HideCrown clears pin.crown)
	for k, other in pairs(pin.crowns) do
		if other ~= c then pcall(other.Hide, other) end
	end
	pcall(c.ClearAllPoints, c)
	pcall(c.SetPoint, c, "BOTTOM", pin.body, "TOP", 0, -4)
	pcall(c.Show, c)
	pin.crown = c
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
		pcall(m.SetPoint, m, "BOTTOM", pin.body, "TOP", 0, -2)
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
	pcall(b.SetPoint, b, "CENTER", pin.body, "BOTTOMRIGHT", -2, 3)
	pcall(b.Show, b)
end

local function StartCreator(pin)
	if pin.creatorOn then return end
	pin.creatorOn = true
	pin.goldRing:Show()
end
local function StopCreator(pin)
	if not pin.creatorOn then return end
	pin.creatorOn = false
	pin.goldRing:Hide()
	SetAlive(pin, false)
	HideCrown(pin)
end

-- The sign on the disc: what the rim's colour alone would say. Busy: a clock. Paused: two bars. A very cheap driver has none, and no ring.
local SIGNS = {
	clock = function(f) T.Icon(f, "clock", 16, { 1, 1, 1, 1 }, "OVERLAY"):SetPoint("CENTER", f, "CENTER", 0, 0) end,
	bars = function(f)
		for side = -1, 1, 2 do
			local bar = f:CreateTexture(nil, "OVERLAY")
			bar:SetColorTexture(1, 1, 1, 1)
			bar:SetSize(3, 10)
			bar:SetPoint("CENTER", f, "CENTER", side * 3, 0)
		end
	end,
}
local function ShowSign(pin, name)
	if pin.signUp == name then return end
	pin.signUp = name
	pin.signs = pin.signs or {}
	for other, f in pairs(pin.signs) do f:SetShown(other == name) end
	if name and not pin.signs[name] then
		local f = Layer(pin)
		SIGNS[name](f)
		Raise(pin, f, LEVEL.sign)
		pin.signs[name] = f
	end
end

-- how a pin looks in each state: the rim's colour and strength, how far the portal is open, how far it steps back, the pin's own strength,
-- the sign on it
local STATE = {
	open = { rim = "accent", strong = 1, open = 1, dim = 0, alpha = 1 },
	quiet = { rim = "muted", strong = 0.55, open = 0.7, dim = 0.5, alpha = 1 },
	busy = { rim = "amber", strong = 1, open = 0.25, dim = 0.85, alpha = 1, sign = "clock" },
	paused = { rim = "off", strong = 0.6, open = 0, dim = 1, alpha = 0.7, sign = "bars" },
}

-- Draw(pin, v): the pin as its data says (Mod.Data). What is as it was is not told to the game again.
local function Draw(pin, v)
	pin.data = v
	pin.chosen, pin.creator, pin.rank = v.chosen, v.creator, v.rank
	Says(pin, v.id, v.fare, v.place)
	pin.face = v.chosen
	pin.want = PIN + (v.lit and RING_ROOM or (v.chosen or v.creator) and 10 or 0)
	Room(pin)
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
	ShowSign(pin, STATE[look].sign)
	pin.auraRing:SetTone((v.ring or gold) and "gold" or "open")
	if v.lit then pin.auraRing:Start() else pin.auraRing:Hide() end
	if not v.creator then StopCreator(pin) end
	local glow = v.strength > 0 and v.strength or false
	local hue = glow and (gold and "gold" or "accent")
	if pin.glowSet ~= glow or pin.glowHue ~= hue then
		pin.glowSet, pin.glowHue = glow, hue
		if glow then
			if pin.alive then pin.breathe:Stop() end -- (the game takes no new strength while the glow breathes)
			Tint(pin.auraGlow, hue, glow)
			if pin.alive then pin.breathe:Play() end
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
	Motion(pin)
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
				-- (#15) the ring's frame reaches 12 below the pin (half of RING_ROOM): the tag starts under it (PlaceTag: on a small map too)
				tag:SetPoint("TOP", pin.body, "BOTTOM", 0, -(12 + 3))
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
local function MoveAgain()
	RingsAgain()
	for pin in pairs(made) do Motion(pin) end
end
W.Listen("SETTINGS", function(what)
	if what == nil or what == "fx" or what == "reduceMotion" then MoveAgain() end
end)
W.On("PLAYER_REGEN_DISABLED", function() W.After(0, MoveAgain) end)
W.On("PLAYER_REGEN_ENABLED", function() W.After(0, MoveAgain) end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.Acts = Acts
Mod.CanvasMetrics = CanvasMetrics
Mod.Data = Data
Mod.Draw = Draw
Mod.Forget = Forget
Mod.Laid = Laid
Mod.MouseOn = MouseOn
Mod.NewPin = NewPin
Mod.PORTAL_TURN = PORTAL_TURN
Mod.Paint = Paint
Mod.Place = Place
Mod.PlaceAll = PlaceAll
Mod.Press = Press
Mod.PriceTag = PriceTag
Mod.Reach = Reach
Mod.Ring = NewRing
Mod.Says = Says
Mod.SetLevels = SetLevels
Mod.StopCreator = StopCreator
Mod.StopPulse = StopPulse
Mod.Tip = Tip
Mod.Tooltip = Tooltip -- the pin's card, filled (again): placing the pin is Place's
Mod.Under = Under
Mod.Whose = Whose
