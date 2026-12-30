-- Module: UI.Stow.Stage
-- Purpose: Stowaways: the game page. It draws what Stow.Games says (Give it a lift, Repeat the address), the creature with its eyes
--   on the cursor, and the payoff. Its one OnUpdate exists only while a game or the payoff is on screen and nobody is fighting;
--   Reduce motion changes nothing here (the maintainer, 14 Dec 2026).
--   (3.0.0) A new coat only: where everything stands, how it moves and when are as they were. Mod.Data is the finished card.
-- API: Mod.Data, Mod.Acts, Stow.OpenStage, Stow.ShowDemo, Stow.HideDemo, Stow.Duration
-- Internals: WORDS, TITLE, RUNES, SIZE, BASE, RING, DOTS, page, extraOf, at, geometry, drawLift, drawAddress, ground, buildParts, buildCard,
--   paintCard, dress, say, face, look, draw, handle, tick, halt, run, pause, resume, finish, payTick, payoff, leave, buildPage, setup
-- Uses: Stow.Core, Stow.Data, Stow.Timetable, Stow.List, Stow.Games, UI.Stow.Card
-- Later: UI.Window (UI.AddPage, UI.Show), UI.Stow.List (Stow.OpenList), FX.Effects (W.FX.Play, W.FX.Portal)
-- Events: listens On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED, Listen STOW; fires (none)
-- Standalone: no
-- Test: tests/ui/stow/stage_test.lua
-- From: new in Wuber 2.7.0
--
local _, W = ...
local Stow = W.Mod("Stow.Core")
local Mod = W.Module("UI.Stow.Stage", { "Stow.Core", "Stow.Data", "Stow.Timetable", "Stow.List", "Stow.Games", "UI.Stow.Card" })
if not Stow.ENABLED then return end
local T = W.Theme
local UI = W.UI
local Art = W.Mod("UI.Stow.Card")

local WORDS = W.LWords(function() return {
	hit = W.L["Hit!"],
	perfect = W.L["Perfect!"],
	miss = W.L["Missed"],
	eased = W.L["It giggles. Let's make it easier."],
	fight = W.L["Paused: you are in a fight"],
	carry = W.L["Click to carry on"],
	picked = W.L["Picked up!"],
	clean = W.L["Clean pickup"],
	another = W.L["Wait. There is another one."],
	pick = W.L["Pick it up"],
	list = W.L["Passenger list"],
} end)
local TITLE = W.LWords(function() return { lift = W.L["Give it a lift"], address = W.L["Repeat the address"] } end)

-- the four runes: each its own shape, colour (in the art) and note, so colour is never the only cue
local RUNES = {
	{ art = "badge_star", note = "fare1" },
	{ art = "badge_moon", note = "fare3" },
	{ art = "badge_flame", note = "fare5" },
	{ art = "badge_bolt", note = "fare7" },
}
local SIZE = { lift = 96, address = 112 }
local BASE = 34                 -- lift: the pad's lowest middle, above the area's foot
local RING, DOTS = 62, 24       -- lift: the ring round the creature

local page                      -- the page, made at the first game

-- [data]
-- m:ss for a game's time
function Stow.Duration(seconds)
	local s = math.floor((W.Num(seconds) or 0) + 0.5)
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- the double booking: a second one at the same spot, once the first is picked up
local function extraOf(spot, day)
	local spots, today, now = Stow.Today()
	if not spots or today ~= day then return nil end
	local extra
	for _, slot in ipairs(Stow.Visible(spots, now)) do
		if slot.surprise and slot.after == spot.id and not Stow.Got(day, slot.id) then extra = slot end
	end
	return extra
end

-- Mod.Data(done) -> the finished card. done: { spot, day, demo, clean, best, entry (as saved now) }
--   { creature, head, joined, count, clean, best, said, another, extra (that spot), pick, list (offers) }
function Mod.Data(done)
	local c, n, of = Stow.BY_ID[done.spot.creature], Stow.Count()
	local extra = not done.demo and extraOf(done.spot, done.day) or nil
	return { creature = c, head = WORDS.picked, joined = W.Lf("%s joined your Passenger list", c.name), count = W.Lf("%d of %d picked up", n, of),
		clean = done.clean and WORDS.clean or nil, best = done.best and W.Lf("Best time: %s", Stow.Duration(done.best)) or nil,
		-- (entry.n counts this one: first, second, first)
		said = Stow.PickedLine(c.id, done.entry and tonumber(done.entry.n)), another = extra and WORDS.another or nil, extra = extra,
		pick = extra and Stow.Here(extra).here and { label = WORDS.pick, act = "surprise", style = "primary", tipTitle = WORDS.pick } or nil,
		list = { label = WORDS.list, act = "list", arg = c.id, style = "dark", tipTitle = WORDS.list } }
end

-- [acts]
Mod.Acts = {
	surprise = function() return (Stow.Safe("surprise", function() if page.extra then Stow.OpenStage(page.extra, page.day) end end)) end,
	list = function(id) return (Stow.Safe("list", function() if type(Stow.OpenList) == "function" then Stow.OpenList(id) end end)) end,
}

-- [draw]
local function tex(f, file, sub)
	local t = f:CreateTexture(nil, "ARTWORK", nil, sub)
	if file then t:SetTexture(T.MEDIA .. file) end
	return t
end

local function at(f, area, x, y)
	f:ClearAllPoints()
	f:SetPoint("CENTER", area, "BOTTOMLEFT", x, y)
end

local function geometry(s)
	local w, h = tonumber((s.area:GetWidth())) or 0, tonumber((s.area:GetHeight())) or 0
	if w <= 0 then w = 360 end
	if h <= 0 then h = 420 end
	return w, h
end

local function drawLift(s)
	local g = s.game
	local w, h = geometry(s)
	local k = math.max(0.4, (h - BASE - SIZE.lift / 2 - 44) / 336)
	local cx, cy = w / 2, BASE + g.creature * 388 * k
	local py = BASE + g.pad * 388 * k
	at(s.creature, s.area, cx, cy)
	at(s.pad, s.area, cx, py)
	at(s.glow, s.area, cx, py)
	s.glow:SetAlpha(g.held and 0.9 or 0.4)
	s.creatureX, s.creatureY = cx, cy
	local lit = math.floor(g.progress * DOTS + 1e-6)
	for i = 1, DOTS do
		local a = (i - 1) / DOTS * 2 * math.pi
		at(s.ring[i], s.area, cx + math.sin(a) * RING, cy + math.cos(a) * RING)
		local on = i <= lit
		if on ~= s.ringOn[i] then
			s.ringOn[i] = on
			s.ring[i].dot:SetVertexColor(T.RGB(on and "gold" or "white", on and 1 or 0.22))
		end
	end
end

local function drawAddress(s)
	local g = s.game
	local w, h = geometry(s)
	s.creatureX, s.creatureY = w / 2, h / 2 - 12
	at(s.creature, s.area, s.creatureX, s.creatureY)
	local corners = { { 64, h - 92 }, { w - 64, h - 92 }, { 64, 52 }, { w - 64, 52 } }
	local hint = g:hint()
	for i = 1, 4 do
		local b = s.runes[i]
		local p = corners[g.place[i]]
		at(b, s.area, p[1], p[2])
		local state = g.lit == i and "lit" or hint == i and "hint" or "rest"
		if state ~= b.state then
			b.state = state
			b.glow:SetShown(state ~= "rest")
			b.glow:SetAlpha(state == "lit" and 0.9 or 0.45)
			b.art:SetSize(state == "lit" and 72 or 58, state == "lit" and 72 or 58)
			b.art:SetAlpha(state == "lit" and 1 or 0.6)
		end
	end
end

-- The place's own light on the glass: a wide soft glow in the zone's colour, inside the play area. card: how much of it is left once
-- the finished card shows (its words must read on the light of every place)
local GROUND = { size = 620, night = 0.55, day = 0.35, card = 0.3 }
local function ground(area)
	local f = CreateFrame("Frame", nil, area)
	f:SetAllPoints(area)
	f:SetFrameLevel(area:GetFrameLevel())
	T.Try(f, "SetClipsChildren", true)
	f.hold = CreateFrame("Frame", nil, f)
	f.hold:SetAllPoints(f)
	f.hold:SetFrameLevel(area:GetFrameLevel())
	f.light = tex(f.hold, "v3\\glow", -8)
	f.light:SetPoint("CENTER", f, "CENTER", 0, -20)
	f.light:SetSize(GROUND.size, GROUND.size)
	-- (in a theme's own strength; a theme put on while the game is open too)
	function f.Paint(self)
		local c = self.colour
		if c then self.light:SetVertexColor(c[1], c[2], c[3], T.IsLight() and GROUND.day or GROUND.night) end
	end
	T.OnTheme(f, f.Paint)
	return f
end

local PORTAL = 170
local function buildParts(s, area)
	s.ground = ground(area)
	s.portal = W.FX.Portal(area, PORTAL, { ring = true, turn = 6 }) or CreateFrame("Frame", nil, area)
	s.portal:SetPoint("CENTER", area, "CENTER", 0, 0)
	s.portal:Hide()
	s.glow = tex(area, "glow", 2)
	s.glow:SetSize(160, 46)
	s.pad = CreateFrame("Frame", nil, area)
	s.pad:SetSize(112, 18)
	T.PillFill(s.pad, "accent", 18, "ARTWORK", 0)
	s.ring = {}
	for i = 1, DOTS do
		local d = CreateFrame("Frame", nil, area)
		d:SetSize(8, 8)
		d.dot = T.Circle(d, 8, "line", "ARTWORK")
		d.dot:SetAllPoints(d)
		s.ring[i] = d
	end
	s.creature = Art.Creature(area, SIZE.lift)
	Art.Over(s.creature, s.portal) -- (it hops into the portal, never behind its swirl)
	-- what the game says, over all that moves: the pad reaches up to the second line
	local words = CreateFrame("Frame", nil, area)
	words:SetAllPoints(area)
	Art.Over(words, s.creature)
	s.status = T.Para(words, "body", "white", 324, "bold")
	s.status:SetPoint("TOP", area, "TOP", 0, -10)
	s.status:SetJustifyH("CENTER")
	s.runes = {}
	for i, def in ipairs(RUNES) do
		local b = CreateFrame("Button", nil, area)
		b.wuberNoTip = true
		b:SetSize(76, 76)
		b:RegisterForClicks("LeftButtonUp")
		b.bed = T.Circle(b, 76, "white", "BACKGROUND")
		b.bed:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.glow = tex(b, "glow", -1)
		b.glow:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.glow:SetSize(120, 120)
		b.glow:Hide()
		b.art = tex(b, def.art, 1)
		b.art:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.art:SetSize(58, 58)
		s.runes[i] = b
	end
	s.dots = {}
	for i = 1, 12 do
		local d = CreateFrame("Frame", nil, area)
		d:SetSize(10, 10)
		local dot = T.Circle(d, 10, i % 2 == 0 and "gold" or "glow", "OVERLAY")
		dot:SetAllPoints(d)
		d:Hide()
		s.dots[i] = d
	end
end

-- the colours of this theme and of the place (r, g, b)
local function dress(s, r, g, b)
	s.ground.colour = { r, g, b }
	s.ground:Paint()
	s.glow:SetVertexColor(T.RGB("accent"))
	for _, rune in ipairs(s.runes) do
		rune.glow:SetVertexColor(T.RGB("gold"))
		rune.bed:SetVertexColor(T.RGB("white", 0.10))
	end
end

-- The finished card: the creature in the portal, what it adds up to, and the way to the album
local CARD = { ring = 152, sticker = 96 } -- (the portal of the day's page: at that size its picture ends at the ring, clear of the words)
local function buildCard(s)
	local card = CreateFrame("Frame", nil, s.area)
	card:SetAllPoints(s.area)
	card:Hide()
	local c = T.Column(card, { pad = "pad.page", gap = "gap.small", scroll = true, foot = true })
	card.column = c
	local edge = c.scroll and c.scroll.edgeFade -- (glass has no one colour an edge could fade into)
	if edge then edge.top:SetTexture(nil) edge.bottom:SetTexture(nil) end
	card.bed = CreateFrame("Frame", nil, c.body)
	card.bed:SetHeight(CARD.ring)
	c:Add(card.bed)
	card.portal = W.FX.Portal(card.bed, CARD.ring, { ring = true })
	if card.portal then card.portal:SetPoint("CENTER", card.bed, "CENTER") end
	card.sticker = Art.Creature(card.bed, CARD.sticker)
	card.sticker:SetPoint("CENTER", card.bed, "CENTER", 0, 2)
	Art.Over(card.sticker, card.bed)
	local function line(px, colour, weight, gap)
		local fs = T.Text(c.body, px, colour, "CENTER", weight)
		Art.Over(c:Add(c:Row({ fs }, { fill = fs }), { gap = gap }), card.bed)
		return fs
	end
	card.head = line("display", "white", "bold", "gap.usual")
	card.joined = line("body", "white", "medium", 6)
	card.said = line("sub", "white", "medium", "gap.usual") -- (not in the accent: that does not read on every light)
	card.clean = line("body", "fare", "bold", "gap.usual")
	card.best = line("sub", "quiet", "medium", 6)
	card.another = line("body", "fare", "bold", "gap.usual")
	card.pick = c:Foot(T.Pill(c.foot, "", "primary", 220, T.Look("main.h")))
	card.list = c:Foot(T.Pill(c.foot, "", "dark", 220, 36))
	s.card = card
end
-- (k: how much of the portal's full size)
local function sizeRing(card, k)
	card.bed:SetHeight(CARD.ring * k)
	if card.portal then card.portal:SetScale(k) end
	card.sticker:SetScale(k)
	card.column:Layout()
end
local function paintCard(card, d)
	card.sticker:Set(d.creature, "delighted")
	for _, part in ipairs({ "head", "joined", "clean", "said", "another" }) do card[part]:SetText(d[part] or "") end
	card.best:SetText(d.best and d.best .. " \194\183 " .. d.count or d.count)
	card.pick:SetShown(d.pick ~= nil)
	card.pick:Offer(d.pick, Mod)
	card.list:Offer(d.list, Mod)
	sizeRing(card, 1)
	-- (long words: the portal gives way, so that the last line, that there is another one, needs no scrolling)
	local over = card.column.scroll.max or 0
	if over > 0 then sizeRing(card, math.max(0.6, 1 - over / CARD.ring)) end
end

-- [end]
---------------------------------------------------------------------------
-- The game: a step at a time
---------------------------------------------------------------------------

local function say(s, text, stay)
	s.statusT = stay
	s.status:SetPara(text or "")
	s.statusText = text or ""
end

local function face(s, name, stay)
	s.faceName, s.faceT = name, stay
	s.creature:Face(name)
end

-- the pupils after the cursor, while it is over Wuber
local function look(s)
	local c, win = s.creature, UI.state and UI.state.win
	local ox, oy = 0, 0
	if c:IsShown() and win and win:IsMouseOver() and type(GetCursorPosition) == "function" then
		local ok, mx, my = pcall(GetCursorPosition)
		local scale = W.Num(c:GetEffectiveScale())
		local cx, cy = c:GetCenter()
		if ok and W.Num(mx) and W.Num(my) and scale and scale > 0 and W.Num(cx) and W.Num(cy) then
			local ex, ey, r = c:Eyes()
			local dx, dy = mx / scale - cx - ex, my / scale - cy - ey
			local len = math.sqrt(dx * dx + dy * dy)
			local k = len > r and r / len or 1
			ox, oy = dx * k, dy * k
		end
	end
	if ox ~= c.ox or oy ~= c.oy then c:Look(ox, oy) end
end

local function draw(s)
	local g = s.game
	if g.kind == "lift" then return drawLift(s) end
	drawAddress(s)
	if g.lit ~= s.lit then
		s.lit = g.lit
		if g.lit and g.phase == "say" then W.Sound(RUNES[g.lit].note) end
	end
end

local halt, finish, payoff

local function handle(s, events)
	for _, e in ipairs(events) do
		if e == "hit" or e == "perfect" then
			s.hits = s.hits + 1
			W.Sound("fare" .. math.min(8, s.hits))
			say(s, e == "perfect" and WORDS.perfect or WORDS.hit, 1.0)
			face(s, "delighted", 0.7)
		elseif e == "miss" then
			s.hits = 0
			-- the creature's own line beside the cheeky face, under the game's word
			local id = s.spot.creature
			s.misses[id] = (s.misses[id] or 0) + 1
			say(s, WORDS.miss .. "\n" .. (Stow.MissLine(id, s.misses[id]) or ""), 2.2)
			face(s, "cheeky", 1.1)
		elseif e == "eased" then
			say(s, WORDS.eased, 3.5)
		elseif e == "done" then
			payoff(s)
		end
	end
end

-- a step of a running game: the rules, the words, the face, the picture, and the eyes at 30 a second
local function tick(s, dt)
	local g = s.game
	if not g or g.done or g.paused then return halt(s) end
	handle(s, g:tick(dt))
	if g.done then return end
	if s.statusT then
		s.statusT = s.statusT - dt
		if s.statusT <= 0 then say(s, "") end
	end
	if s.faceT then
		s.faceT = s.faceT - dt
		if s.faceT <= 0 then
			s.faceT = nil
			face(s, "calm")
		end
	else
		s.blinkIn = s.blinkIn - dt
		if s.blinkIn <= 0 then
			s.blinkIn = 3 + s.rng() * 3
			face(s, "blink", 0.14)
		end
	end
	draw(s)
	s.eyeT = s.eyeT + dt
	if s.eyeT >= 1 / 30 then
		s.eyeT = 0
		look(s)
	end
end

function halt(s)
	s.frame:SetScript("OnUpdate", nil)
end

local function run(s)
	local g = s.game
	if not g or g.done or g.paused or s.fight or not s.frame:IsShown() then return halt(s) end
	s.frame:SetScript("OnUpdate", function(_, dt)
		if not Stow.Safe("stage", tick, s, dt) then halt(s) end
	end)
end

local function pause(s, why)
	local g = s.game
	if g and not g.done then
		g:pause()
		say(s, why)
		s.creature:Look(0, 0)
		face(s, "calm")
		s.faceT = nil
	end
	halt(s)
end

local function resume(s)
	local g = s.game
	if not (g and g.paused and not g.done) or s.fight or W.InCombat() then return false end
	g:resume()
	say(s, "")
	run(s)
	return true
end

---------------------------------------------------------------------------
-- The payoff: the portal, the hop, the sticker (about two seconds, no input)
---------------------------------------------------------------------------

function finish(s)
	s.hint:Hide()
	s.pay = nil
	halt(s)
	s.portal:Hide()
	for i = 1, #s.dots do s.dots[i]:Hide() end
	s.creature:Hide()
	s.creature:SetAlpha(1)
	s.ground:SetAlpha(GROUND.card)
	s.card:SetAlpha(1)
	s.card:Show()
	s.card.sticker:Size(CARD.sticker)
end

local PAY = { card = 1.6 } -- seconds: the portal shuts from 1.2 until then
local function payTick(s, dt)
	local p = s.pay
	if not p then return halt(s) end
	p.t = p.t + dt
	local t = p.t
	if t >= 2 then return finish(s) end
	local w, h = geometry(s)
	local mx, my = w / 2, h / 2
	-- the portal opens, then shuts
	local open = math.min(1, t / 0.35)
	local shut = math.max(0, math.min(1, (t - 1.2) / (PAY.card - 1.2)))
	s.portal:SetScale(math.max(1, PORTAL * open * (1 - shut)) / PORTAL)
	s.portal:SetShown(shut < 1)
	-- the creature hops in
	local u = math.max(0, math.min(1, (t - 0.3) / 0.7))
	s.creature:SetShown(u < 1)
	if u < 1 then
		s.creature:Size(math.max(8, p.size * (1 - 0.75 * u)))
		s.creature:SetAlpha(1 - u * u * u)
		at(s.creature, s.area, p.x + (mx - p.x) * u, p.y + (my - p.y) * u + math.sin(u * math.pi) * 70)
		s.creature:Look(0, 0)
	end
	-- the burst as it goes through
	local b = (t - 1.0) / 0.7
	for i, dot in ipairs(s.dots) do
		local on = b > 0 and b < 1
		dot:SetShown(on)
		if on then
			local a = i / #s.dots * 2 * math.pi
			local r = 20 + 130 * b
			at(dot, s.area, mx + math.sin(a) * r, my + math.cos(a) * r)
			dot:SetAlpha(1 - b)
		end
	end
	-- the sticker slaps in, once the portal has shut: nothing moves behind words that are being read
	if t >= PAY.card then
		if not p.stamped then
			p.stamped = true
			s.card:Show()
			W.Sound("coin")
		end
		local k = math.min(1, (t - PAY.card) / 0.25)
		s.ground:SetAlpha(1 - (1 - GROUND.card) * k)
		s.card:SetAlpha(k)
		s.card.sticker:Size(CARD.sticker + 54 * (1 - k))
	end
end

function payoff(s, quiet) -- (quiet: the "done" demo, a still picture)
	halt(s)
	local g, spot = s.game, s.spot
	s.clean = g.clean
	local entry
	if not s.demo then
		entry = Stow.PickUp(spot, s.day, { seconds = g.seconds, clean = g.clean }) or Stow.Entry(spot.creature)
	end
	s.best = entry and entry.best or g.seconds
	say(s, "")
	s.pad:Hide()
	s.glow:Hide()
	for i = 1, DOTS do s.ring[i]:Hide() end
	for i = 1, 4 do s.runes[i]:Hide() end
	s.creature:Face("delighted")
	s.creature:Look(0, 0)
	s.faceT = nil
	local d = Mod.Data({ spot = s.spot, day = s.day, demo = s.demo, clean = s.clean, best = s.best, entry = entry })
	s.extra = d.extra
	paintCard(s.card, d)
	s.card:Hide()
	s.pay = { t = 0, x = s.creatureX or 180, y = s.creatureY or 200, size = SIZE[g.kind] }
	W.Sound("fare8")
	if not quiet and W.FX and W.FX.Play then W.FX.Play("milestone", s.area, { size = 220 }) end
	if s.fight or not s.frame:IsShown() then return finish(s) end
	s.hint:Hide() -- (the game is over: how it is played stands over nobody's sticker)
	-- the portal takes its picture at its full size, then opens from nothing: drawn first at a dot's size it would stay coarse while it opens
	s.portal:SetScale(1)
	s.portal:Show()
	s.portal:SetScale(1 / PORTAL)
	s.frame:SetScript("OnUpdate", function(_, dt)
		if not Stow.Safe("payoff", payTick, s, dt) then halt(s) end
	end)
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

-- away from the page (another page, a ride, the window shut): the game waits, the payoff is over
local function leave(s)
	if s.pay then return finish(s) end
	if s.game and not s.game.done then pause(s, s.fight and WORDS.fight or WORDS.carry) end
	halt(s)
end

local function buildPage()
	if page then return page end
	local body = UI.GetTab and UI.GetTab("Ride")
	if not (body and UI.AddPage) then return nil end
	local s = { hits = 0, eyeT = 0, ringOn = {}, misses = {} }
	local f = Stow.PageFrame(body, "", function()
		s.game, s.pay = nil, nil
		halt(s)
		if s.demo then Stow.HideDemo() else Stow.OpenShelf() end
	end)
	s.frame, f.wuberStage = f, s -- (wuberStage: the tests read the game through it)
	s.hint = T.Para(f, "sub", "quiet", 324)
	s.hint:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -58)
	local area = CreateFrame("Button", nil, f)
	area.wuberNoTip = true -- (the play surface: a tooltip would cover the game)
	area:RegisterForClicks("LeftButtonUp")
	s.area = area
	buildParts(s, area)
	for i, b in ipairs(s.runes) do
		b:SetScript("OnClick", function()
			Stow.Safe("rune", function()
				if resume(s) then return end
				local g = s.game
				if not g or g.paused or g.done or g.phase ~= "listen" then return end
				W.Sound(RUNES[i].note)
				handle(s, g:click(i))
				if not g.done then draw(s) end
			end)
		end)
	end
	buildCard(s)
	area:SetScript("OnMouseDown", function()
		Stow.Safe("press", function()
			if s.game and s.game.paused then
				if not resume(s) then return end
			end
			if s.game then s.game:press() end
		end)
	end)
	area:SetScript("OnMouseUp", function() Stow.Safe("release", function() if s.game then s.game:release() end end) end)
	area:SetScript("OnLeave", function() Stow.Safe("leave area", function() if s.game then s.game:release() end end) end)
	f:HookScript("OnHide", function() Stow.Safe("stage hidden", leave, s) end)
	s.leaveScreen = function() Stow.Safe("stage left", leave, s) end
	s.enter = function() run(s) end
	page = s
	UI.AddPage("stowGame", s, 3)
	return page
end

local function setup(s, spot, day, demo)
	local c = Stow.BY_ID[spot.creature]
	halt(s)
	s.spot, s.day, s.demo, s.pay, s.extra = spot, day, demo and true or false, nil, nil
	s.hits, s.eyeT, s.statusT, s.faceT, s.lit = 0, 0, nil, nil, nil
	local now = math.floor(Stow.Now() or 0)
	s.rng = Stow.Rng(now + c.col * 7919)
	s.blinkIn = 2 + s.rng() * 3
	s.game = Stow.NewGame(c.game, spot.rarity, now + c.col * 104729, { easy = Stow.Easy() })
	s.frame.title:SetText(TITLE[c.game])
	s.hint:Show()
	local h = s.hint:SetPara(c.game == "lift" and W.Lf("Hold the mouse button to raise the pad. Keep it under %s.", c.name)
		or W.L["Watch the runes, then click them in the same order."])
	s.area:ClearAllPoints()
	s.area:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, -(58 + h + 8))
	s.area:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 0, 0)
	local place = W.ExactPlace(spot.place)
	local r, g, b = Stow.ZoneColor(place and (place.zone or place.name) or spot.place)
	dress(s, r, g, b)
	s.card:Hide()
	s.ground:SetAlpha(1)
	s.portal:Hide()
	for i = 1, #s.dots do s.dots[i]:Hide() end
	local lift = c.game == "lift"
	s.pad:SetShown(lift)
	s.glow:SetShown(lift)
	for i = 1, DOTS do
		s.ring[i]:SetShown(lift)
		s.ringOn[i] = nil
	end
	for i = 1, 4 do
		s.runes[i]:SetShown(not lift)
		s.runes[i].state = nil
	end
	s.creature:Size(SIZE[c.game])
	s.creature:SetAlpha(1)
	s.creature:Set(c, "calm")
	s.creature:Show()
	say(s, "")
	if s.fight or W.InCombat() then pause(s, WORDS.fight) end
	draw(s)
end

-- Stow.OpenStage(spot, day, demo) -> the page's frame: the game for that spot (demo: nothing is ever saved)
function Stow.OpenStage(spot, day, demo)
	if not (Stow.IsOn() and type(spot) == "table" and Stow.BY_ID[spot.creature]) then return nil end
	if UI.CloseSettings and UI.state and UI.state.settingsOpen then UI.CloseSettings(true) end
	UI.Toggle(true)
	local s = buildPage()
	if not s then return nil end
	setup(s, spot, day, demo)
	UI.Show("stowGame")
	run(s)
	return s.frame
end

-- the screen shots and the automatic check: the stage with a demo creature ("lift", "address", or "done": the payoff's
-- end), never saved
function Stow.ShowDemo(kind)
	local c = Stow.BY_ID[kind == "address" and "s4" or "s1"]
	local frame = Stow.OpenStage({ id = "demo", creature = c.id, rarity = "common", place = "Ratchet", kind = "town" },
		Stow.Day(Stow.Now()) or 0, true)
	if frame and kind == "done" then
		local s = page
		s.game.done, s.game.clean, s.game.seconds = true, true, 24
		payoff(s, true)
		if s.pay then finish(s) end
	end
	return frame
end

function Stow.HideDemo()
	local s = page
	if not (s and s.demo) then return end
	s.game, s.pay = nil, nil
	halt(s)
	if s.frame:IsShown() then UI.Show("home", nil, true) end
end

W.On("PLAYER_REGEN_DISABLED", function()
	if not page then return end
	page.fight = true
	Stow.Safe("fight", function()
		if page.pay then return finish(page) end
		if page.game and not page.game.done then pause(page, WORDS.fight) end
	end)
end)

W.On("PLAYER_REGEN_ENABLED", function()
	if not page then return end
	page.fight = false
	Stow.Safe("fight over", function()
		if page.game and page.game.paused and not page.game.done then say(page, WORDS.carry) end
	end)
end)

W.Listen("STOW", function(what)
	if what ~= "off" or not page then return end
	page.game, page.pay = nil, nil
	halt(page)
	if page.frame:IsShown() then Art.Leave(page.frame, "stowGame") end
end)
