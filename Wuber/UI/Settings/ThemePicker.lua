-- Module: UI.Settings.ThemePicker
-- Purpose: Settings > Look and size: the look (four, and the player's own), the theme (each drawn as a small picture of the window), the living
--   skins (the same picture, moving), the window's size, streaming, the language and the realm type; and the 20-second
--   /wuber theme test showcase.
-- API: UI.ThemePicker (RunTest, StopTest, IsTesting, Sync, SyncGlass, PreviewHost, GlassRow, GlassSlider), Mod.Data, Mod.Value, Mod.Acts,
--   Mod.LookChoices, Mod.ThemeChoices, Mod.SkinChoices, Mod.LookName, Mod.Grid, Mod.Material, Mod.Sample (UI.QuickSetup draws with these),
--   Mod.buildWindowPage (UI.Settings.Panel calls it), Mod.syncSizes, Mod.syncRealmType, Mod.SetRealmTypePickerOpen
-- Internals: getSkinList, getSkinInfo, skinColors, startDriver, stopDriver, onDriverUpdate, startTest, stopTest, onTestUpdate,
--   recipeOf, valueOf, newPicture, drawnFrom, newCell, liven, snapshot, putBack, lookRows, windowRows, widePages, MAKERS
-- Uses: UI.Settings.Rows, UI.Kit
-- Later: Theme.Skins.Registry (via W.Theme.Skins), FX.Living.Motion & FX.Living.Particles (via W.FX.Living), UI.Fold (Reset, Apply)
-- Events: listens On PLAYER_REGEN_DISABLED, Listen THEME, SETTINGS; fires SETTINGS, THEME
-- Standalone: yes
-- Test: tests/theme/living_themes_test.lua, tests/v3_look/page_test.lua
-- From: living-themes
--
local _, W = ...
local Mod = W.Module("UI.Settings.ThemePicker", { "UI.Settings.Rows", "UI.Kit" })
local RowsMod = W.Mod("UI.Settings.Rows")
local KitMod = W.Mod("UI.Kit")
local T = W.Theme or {}
local Try = T.Try
local UI = W.UI or {}
W.UI = UI

local N = RowsMod.N or KitMod.N
local safeScript = RowsMod.safeScript

local TP = {}
UI.ThemePicker = TP

local TEST_DURATION = 20.0
local sin, cos, floor, max, min = math.sin, math.cos, math.floor, math.max, math.min

local INTENSITY_CHOICES = {
	{ value = "off", label = "Off", tip = "No ambient particles." },
	{ value = "low", label = "Low", tip = "A few subtle particles." },
	{ value = "medium", label = "Medium", tip = "Balanced skin particles." },
	{ value = "high", label = "High", tip = "Rich particle trails." },
}

local TEST_STAGES = {
	{ start = 0,  stop = 4,  title = "Liquid button fill" },
	{ start = 4,  stop = 8,  title = "Breathing button & portal swirl" },
	{ start = 8,  stop = 12, title = "Driver accept & rolling counter" },
	{ start = 12, stop = 16, title = "Paid burst & ready flash" },
	{ start = 16, stop = 20, title = "Particle showcase" },
}

-- Shared picker state (zero per-frame allocations)
local pickerHost
local pickerDriver
local pickerActive = false
local pickerTime = 0
local pickerAcc = 0 -- time since the previews last moved
local PICKER_STEP = 1 / 20 -- the mini previews move 20 times a second: small shapes, a third of the work of every frame
local miniCards = {}

-- Shared 20s showcase state
local testFrame
local testRunning = false
local testTime = 0
local testLastStage = 0
local testLastSec = -1
local testLastNum = -1

local function db()
	if type(W.db) == "table" then return W.db end
	if type(W.InitDB) == "function" then
		local ok, d = pcall(W.InitDB)
		if ok and type(d) == "table" then return d end
	end
	return {}
end

local function inCombat()
	if type(W.InCombat) == "function" then
		local ok, v = pcall(W.InCombat)
		if ok and v == true then return true end
	end
	return type(InCombatLockdown) == "function" and InCombatLockdown() == true
end

local function reduceMotion()
	if db().reduceMotion == true then return true end
	if type(T.ReduceMotion) == "function" then
		local ok, v = pcall(T.ReduceMotion)
		if ok and v == true then return true end
	end
	return false
end

local function intensityLevel()
	local v = db().particleIntensity
	if v == "off" or v == "low" or v == "medium" or v == "high" then return v end
	return "medium"
end

-- Reduce motion ON and particle Intensity "Off" each mean fully still: nothing in the picker or the showcase moves.
local function stillMode()
	return reduceMotion() or intensityLevel() == "off"
end

-- one of Wuber's animations (Theme/Anim.lua keeps a frame's groups in frame.wuberAnims) is playing on this frame or
-- one it sits in: the window's opening fade, the fold. While an Alpha animation plays the game drops a change of a
-- texture's alpha, so the previews neither move nor are made then.
local function animatingUp(frame)
	local f, depth = frame, 0
	while f and depth < 12 do
		local list = f.wuberAnims
		if type(list) == "table" then
			for _, ag in pairs(list) do
				local okP, playing = pcall(ag.IsPlaying, ag)
				if okP and playing then return true end
			end
		end
		depth = depth + 1
		f = type(f.GetParent) == "function" and f:GetParent() or nil
	end
	return false
end

local function intensityFactor(level)
	if level == "off" then return 0 end
	if level == "low" then return 0.35 end
	if level == "high" then return 1.0 end
	return 0.65
end

local function getSkinList()
	local sk = T.Skins
	if type(sk) == "table" and type(sk.Order) == "function" then
		local ok, list = pcall(sk.Order)
		if ok and type(list) == "table" and #list > 0 then return list end
	end
	if type(T.THEME_ORDER) == "table" and #T.THEME_ORDER > 0 then return T.THEME_ORDER end
	return { "classic" }
end

local function getSkinInfo(id)
	local sk = T.Skins
	if type(sk) == "table" and type(sk.Get) == "function" then
		local ok, info = pcall(sk.Get, id)
		if ok and type(info) == "table" then return info end
	end
	if type(T.THEMES) == "table" and type(T.THEMES[id]) == "table" then return T.THEMES[id] end
	return nil
end

local function skinColors(info)
	if type(info) ~= "table" then return nil end
	if type(info.c) == "table" then return info.c end
	if type(info.colors) == "table" then return info.colors end
	if type(info.tokens) == "table" then return info.tokens end
	return nil
end

local function colorRGB(c, dr, dg, db2)
	if type(c) == "table" then
		return c[1] or dr, c[2] or dg, c[3] or db2
	end
	return dr, dg, db2
end

local function skinMaterialPath(sid, info)
	local sk = T.Skins
	if type(sk) == "table" and type(sk.MaterialStyle) == "function" then
		local ok, ms = pcall(sk.MaterialStyle, sid)
		if ok and type(ms) == "table" and type(ms.path) == "string" then
			return ms.path, ms.alpha or 0.5, ms.anim or "swirl"
		end
	end
	if type(info) == "table" and type(info.materialTex) == "string" then
		return "Interface\\AddOns\\Wuber\\Media\\skins\\" .. info.materialTex, info.materialAlpha or 0.5, info.materialAnim or "swirl"
	end
	return nil, 0.5, "swirl"
end

local function motionAPI()
	local fx = W.FX
	return (type(fx) == "table" and type(fx.Motion) == "table" and fx.Motion) or nil
end

local function particlesAPI()
	local fx = W.FX
	if type(fx) == "table" and type(fx.Particles) == "table" then return fx.Particles end
	if type(fx) == "table" and type(fx.Living) == "table" and type(fx.Living.Particles) == "table" then
		return fx.Living.Particles
	end
	return nil
end

local function applyStillMini(mc, factor)
	if mc.glow then mc.glow:SetAlpha(0.18) end
	if mc.swirl then mc.swirl:SetAlpha(0.45) end
	if mc.matTex then
		mc.matTex:SetAlpha(mc.matAlpha or 0.45)
		if mc.matTex.SetTexCoord then mc.matTex:SetTexCoord(0, 1, 0, 1) end
	end
	if mc.borderGlow then mc.borderGlow:SetAlpha(0.28) end
	if mc.runner then mc.runner:SetAlpha(0) end
	local dots = mc.dots
	if dots then
		local show = factor > 0 and not reduceMotion()
		for j = 1, #dots do
			dots[j]:SetAlpha(show and 0.35 or 0)
		end
	end
end

local function stopDriver()
	pickerActive = false
	if pickerDriver then
		pickerDriver:SetScript("OnUpdate", nil)
		pickerDriver:Hide()
	end
end

-- Single shared OnUpdate for all live mini Ride-screen previews: ZERO allocations.
local function onDriverUpdate(_, elapsed)
	if not pickerHost or not pickerHost:IsVisible() then
		stopDriver() -- (hidden: nothing to draw; the next show starts it again)
		return
	end
	if animatingUp(pickerHost) then return end -- (a fade plays: the game would not draw these alpha changes)
	if inCombat() or stillMode() then
		local factor = intensityFactor(intensityLevel())
		for i = 1, #miniCards do
			applyStillMini(miniCards[i], factor)
		end
		stopDriver()
		return
	end
	pickerAcc = pickerAcc + (elapsed or 0)
	if pickerAcc < PICKER_STEP then return end
	pickerTime = pickerTime + pickerAcc
	pickerAcc = 0
	-- scrolled away, or another part of Settings is open: nothing is drawn, and the clock waits
	local view = RowsMod.st.clip
	local top, bottom = N(pickerHost:GetTop()), N(pickerHost:GetBottom())
	local upper, lower = view and N(view:GetTop()), view and N(view:GetBottom())
	if top and bottom and upper and lower and (top < lower or bottom > upper) then return end
	local t = pickerTime
	local factor = intensityFactor(intensityLevel())
	local showDots = factor > 0
	for i = 1, #miniCards do
		local mc = miniCards[i]
		local phase = t + i * 0.7
		-- Breathing button glow (alpha only)
		if mc.glow then
			mc.glow:SetAlpha(0.12 + 0.28 * (0.5 + 0.5 * sin(phase * 2.2)))
		end
		-- Portal swirl behind logo (non-text texture alpha & offset drift)
		if mc.swirl then
			mc.swirl:SetAlpha(0.35 + 0.45 * (0.5 + 0.5 * cos(phase * 2.4)))
			if mc.swirl.SetRotation then
				mc.swirl:SetRotation(phase * 1.4)
			end
		end
		-- Material subtle UV drift (per-skin texture animation, zero GC)
		if mc.matTex and mc.matTex.SetTexCoord then
			local mode = mc.matAnim
			if mode == "slosh" then
				local sx = sin(phase * 1.4) * 0.05
				mc.matTex:SetTexCoord(sx, 1 + sx, 0, 1)
			elseif mode == "flame_lick" or mode == "smoke_drift" then
				local sy = (phase * 0.08) % 1.0
				mc.matTex:SetTexCoord(0, 1, sy, 1 + sy)
			elseif mode == "sun_sweep" then
				local sx = (phase * 0.05) % 1.0
				mc.matTex:SetTexCoord(sx, 1 + sx, 0, 1)
			elseif mode == "neon_flicker" then
				local fl = (sin(phase * 13.7) > 0.7) and 0.35 or 1.0
				mc.matTex:SetAlpha((mc.matAlpha or 0.5) * fl)
			else
				local d = sin(phase * 0.9) * 0.03
				mc.matTex:SetTexCoord(d, 1 + d, -d, 1 - d)
			end
		end
		-- Mini animated border breathing glow + a light along the straight part of the upper edge, then of the lower one
		if mc.borderGlow then
			mc.borderGlow:SetAlpha(0.22 + 0.36 * (0.5 + 0.5 * sin(phase * 1.9)))
		end
		if mc.runner and mc.w then
			local d = (phase * 0.84) % 2.0
			local low = d >= 1
			if low then d = d - 1 end
			local x = mc.bend + d * (mc.w - 2 * mc.bend)
			mc.runner:SetPoint("CENTER", mc.mini, "TOPLEFT", low and mc.w - x or x, low and 1 - mc.h or -1)
			mc.runner:SetAlpha(0.75 * sin(d * 3.14159)) -- (it comes and goes: nothing jumps from one edge to the other)
		end
		-- Pre-allocated mini particles
		local dots = mc.dots
		if dots then
			for j = 1, #dots do
				local d = dots[j]
				if showDots then
					local dp = (phase * (0.45 + j * 0.17) + j * 0.33) % 1.0
					local dx = 8 + ((i * 19 + j * 27) % max(10, mc.w - 20)) + sin(dp * 6.28318) * 3
					local dy = -6 - (1.0 - dp) * 24
					d:SetPoint("TOPLEFT", mc.mini, "TOPLEFT", dx, dy)
					d:SetAlpha(sin(dp * 3.14159) * 0.75 * factor)
				else
					d:SetAlpha(0)
				end
			end
		end
	end
end

local function startDriver()
	if #miniCards == 0 or not pickerHost then return end
	if not pickerHost:IsVisible() then
		stopDriver() -- (hidden: its show starts it)
		return
	end
	if animatingUp(pickerHost) then
		-- a fade plays: look again a tenth of a second later (the fade is short)
		stopDriver()
		if type(W.After) == "function" then W.After(0.1, function() if pickerHost and pickerHost:IsVisible() then startDriver() end end) end
		return
	end
	if inCombat() or stillMode() then
		local factor = intensityFactor(intensityLevel())
		for i = 1, #miniCards do
			applyStillMini(miniCards[i], factor)
		end
		stopDriver()
		return
	end
	if not pickerDriver then
		pickerDriver = CreateFrame("Frame", nil, pickerHost)
	end
	pickerActive = true
	pickerAcc = PICKER_STEP -- the first frame draws
	pickerDriver:SetScript("OnUpdate", onDriverUpdate)
	pickerDriver:Show()
end

-- a skin's name for a preview card's caption: a hyphenated name wider than the caption's room ("Colourblind-Safe") breaks
-- after its hyphen onto the second line (the game wraps at spaces only, so a space goes after the hyphen; a caption has
-- no smaller size to take)
local function captionName(text, room)
	text = tostring(text or "")
	if not text:find("-", 1, true) then return text end
	if (tonumber(T.FitWidth(nil, text, "caption", "medium")) or 0) <= room then return text end
	return (text:gsub("%-%s*", "- ", 1)) -- (a space, not a newline: the caption wraps there, and a control's name stays one line)
end
Mod.captionName = captionName

local function glassValue()
	if type(T.GlassSetting) == "function" then return T.GlassSetting() end
	local g = tonumber(db().glass) or 20
	return max(0, min(40, floor(g + 0.5)))
end

local function livingOn()
	if type(T.IsLiving) == "function" then return T.IsLiving() == true end
	return false
end

---------------------------------------------------------------------------
-- A small picture of the window: a look (with a bit of the world behind it) or a theme (the window alone)
---------------------------------------------------------------------------

-- What a look is made of when it is not the one that is on: T.Look answers only for that one, so its recipe is read here and mixed
-- with a theme's colours (tests/v3_look/page_test.lua holds these against T.Look with each look on).
local function recipeOf(look, name)
	for k, v in pairs(T.LOOKS[look] or {}) do
		if type(k) == "table" and type(v) == "string" then
			local r = ("\n" .. v):match("\n%s*" .. name:gsub("%.", "%%.") .. "%s+([^\n]*)")
			if r then return r end
		end
	end
	return look ~= T.DEFAULT_LOOK and recipeOf(T.DEFAULT_LOOK, name) or nil
end
local function valueOf(id, name, light)
	if light then
		for k, v in pairs(T.LOOKS[T.LookInfo(id).of]) do
			if type(k) == "table" and type(v) == "table" and v[name] ~= nil then return v[name] end
		end
	end
	return T.LOOKS[id][name]
end
local function toward(a, b, k) return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k } end

-- Mod.Sample(look, theme) -> the colours and measures of a picture
function Mod.Sample(id, theme)
	theme = theme or T.ThemeId()
	local entry = T.THEMES[theme] or {}
	local own, light = theme ~= T.ThemeId() and entry.c or T.C, T.IsLight(theme)
	local function c(name) return own[name] or T.C[name] end
	local high = (entry.isSkin or theme == T.DEFAULT_THEME) and c("nightTop") or c("card")
	local fixed = { high = high, low = c("black"), base = light and high or toward(c("black"), high, 0.6), paper = { 1, 1, 1 }, black = { 0, 0, 0 },
		night = { 8 / 255, 5 / 255, 22 / 255 } }
	fixed.accentDeep = toward(fixed.black, c("accent"), 0.30)
	-- "from toward 22 toward 16 @45": a colour and how solid it is
	local function mix(name)
		local usual, day = recipeOf(id, name):match("^([^|]*)|?(.*)$")
		local out, to, a = nil, nil, 1
		for word in (light and day ~= "" and day or usual):match("^[^>]*"):gmatch("%S+") do
			if word:sub(1, 1) == "@" then a = tonumber(word:sub(2)) / 100
			elseif tonumber(word) then out = toward(out, to, tonumber(word) / 100)
			elseif out then to = fixed[word] or c(word)
			else out = fixed[word] or c(word) end
		end
		return { out[1], out[2], out[3], a }
	end
	local function colour(name)
		local v = valueOf(id, name, light)
		if type(v) == "string" then v = c(v) elseif type(v) == "table" and v.of then v = c(v.of) end
		return v and { v[1], v[2], v[3], 1 } or nil
	end
	local glass = id == T.LookId() and T.Look("glass") or T.LOOKS[id].glass
	local s = { glass = glass, frame = T.LOOKS[id].frame, corner = T.LOOKS[id].corner, portal = T.LOOKS[id].portal, island = T.LOOKS[id].island,
		clock = T.LOOKS[id].clock, places = T.LOOKS[id].places, light = light,
		top = mix("win.top"), card = mix("plain"), isle = mix("island.fill"), rim = colour("win.edge"), line = colour("plain.border"),
		cardRadius = T.LOOKS[id]["plain.radius"], button = colour("primary.fill"), buttonRadius = T.LOOKS[id]["primary.radius"],
		word = c("white"), quiet = c("muted"), accent = c("accent"), glow = c("glow"), teal = c("teal"), panel = c("panel"), gold = c("gold") }
	s.top[4] = 1 - glass / 100
	if s.line then s.line[4] = valueOf(id, "plain.borderAlpha", light) end
	return s
end

local function flat(frame, layer, sub) return frame:CreateTexture(nil, layer, nil, sub or 0) end
local function shape(s, r, c, a)
	s.asked = r
	s.refit()
	s:SetColor(c, a)
end

local Picture = {}
-- scene: the world shows round the window and through it; else the window fills the picture
local function newPicture(parent, scene)
	local p = CreateFrame("Frame", nil, parent)
	for k, v in pairs(Picture) do p[k] = v end
	p.scene = scene
	if scene then
		p.sky = T.Wash(p, "panel", 10, "BACKGROUND", 0)
		-- two moons, each half behind the window
		p.moon, p.far = T.Circle(p, 10, "goldLight", "BORDER", 0), T.Circle(p, 10, "teal", "BORDER", 0)
	end
	p.win = CreateFrame("Frame", nil, p)
	p.glass = CreateFrame("Frame", nil, p.win)
	p.bg = T.Wash(p.glass, "panel", 10, "BACKGROUND", 0)
	-- (the frame lies over the glass, which reaches a little under it: under the glass a thin one was seen only where the rounding let it)
	p.edge = CreateFrame("Frame", nil, p.win)
	p.edge:SetAllPoints(p.win)
	p.edge:SetFrameLevel((p.glass:GetFrameLevel() or 1) + 2)
	p.rim = T.Edge(p.edge, "black", 10, "ARTWORK", 0, 2)
	p.rest = CreateFrame("Frame", nil, p.edge) -- (a line is four pixels wide at most: a thick frame is two of them)
	p.rim2 = T.Edge(p.rest, "black", 10, "ARTWORK", 0, 2)
	p.halo = flat(p.glass, "BORDER", 2)
	p.halo:SetTexture(T.MEDIA .. "skins\\glow_halo")
	p.portal = T.Circle(p.glass, 10, "accent", "ARTWORK", 0)
	p.hole = T.Circle(p.glass, 6, "black", "ARTWORK", 1)
	p.clock, p.title = flat(p.glass, "ARTWORK"), flat(p.glass, "ARTWORK")
	p.isle = CreateFrame("Frame", nil, p.glass)
	p.isle.bg = T.Wash(p.isle, "black", 4, "BACKGROUND", 0)
	p.main = CreateFrame("Frame", nil, p.glass)
	p.main.bg = T.Wash(p.main, "gold", 4, "BACKGROUND", 0)
	p.cards = {}
	p:Card(1)
	return p
end
function Picture:Card(i)
	local b = self.cards[i]
	if not b then
		b = CreateFrame("Frame", nil, self.glass)
		b.bg, b.line = T.Wash(b, "card", 4, "BACKGROUND", 0), T.Edge(b, "line", 4, "BORDER", 0)
		b.name, b.price = flat(b, "ARTWORK"), flat(b, "ARTWORK")
		self.cards[i] = b
	end
	return b
end
-- (whole pixels of the player's screen: pictures at halves of one have a thin frame at one side and none at the other)
local function whole(v, k) return floor(v * k + 0.01) / k end
-- the picture w by h units, drawn from s (Mod.Sample)
function Picture:Draw(w, h, s)
	local wh, ww = self.scene and h - 16 or h, self.scene and floor(min(w - 24, (h - 16) * 0.80)) or w
	if self.scene then -- (the same air at both sides of the window)
		local on = T.PixelScale(self)
		ww, wh = w - 2 * whole((w - ww) / 2, on), h - 2 * whole(8, on)
	end
	local k = ww / (self.scene and 250 or 300)
	local rim = s.frame > 0 and max(1, s.frame * k) or 0
	local under = rim > 0 and 1 or 0 -- (the glass reaches a little under the frame, or the world shows between the two)
	local gw, gh = ww - 2 * (rim - under), wh - 2 * (rim - under)
	self:SetSize(w, h)
	if self.scene then
		local sky = toward(s.panel, s.glow, s.light and 0.45 or 0.50)
		self.sky:SetColor(sky)
		self.moon:SetSize(h * 0.30, h * 0.30)
		self.moon:SetPoint("CENTER", self, "CENTER", ww * 0.50, h * 0.24)
		self.moon:SetVertexColor(T.RGB(toward(sky, s.button, 0.85)))
		self.far:SetSize(h * 0.24, h * 0.24)
		self.far:SetPoint("CENTER", self, "CENTER", -ww * 0.50, -h * 0.20)
		self.far:SetVertexColor(T.RGB(toward(sky, s.teal, 0.70)))
	end
	self.win:SetSize(ww, wh)
	self.win:SetPoint("CENTER", self, "CENTER", 0, 0)
	self.glass:SetPoint("TOPLEFT", self.win, "TOPLEFT", rim - under, under - rim)
	self.glass:SetSize(gw, gh)
	shape(self.bg, s.corner * k + under, s.top, self.scene and s.top[4] or 1)
	local most = 4 / T.PixelScale(self.win)
	local first = min(rim, most)
	self.rim.wide, self.rim2.wide = max(1, first), max(1, rim - first + 0.5)
	self.round = (s.corner + s.frame) * k
	shape(self.rim, self.round, s.rim, rim > 0 and 1 or 0)
	self.rest:SetPoint("TOPLEFT", self.win, "TOPLEFT", first - 0.5, 0.5 - first)
	self.rest:SetPoint("BOTTOMRIGHT", self.win, "BOTTOMRIGHT", 0.5 - first, first - 0.5)
	shape(self.rim2, (s.corner + s.frame) * k - first, s.rim, rim > first and 1 or 0)
	-- the portal, and the light it throws on the glass
	local y, d = gh * 0.25, gh * 0.20
	self.halo:SetSize(gh * 0.80, gh * 0.80)
	self.halo:SetPoint("CENTER", self.glass, "TOP", 0, -gh * 0.42)
	self.halo:SetVertexColor(T.RGB(s.accent))
	self.haloAlpha = s.portal / 100 * 0.8
	self.halo:SetAlpha(self.haloAlpha)
	self.portal:SetSize(d, d)
	self.portal:SetPoint("CENTER", self.glass, "TOP", 0, -y)
	self.portal:SetVertexColor(T.RGB(s.accent))
	self.hole:SetSize(d * 0.62, d * 0.62)
	self.hole:SetPoint("CENTER", self.portal, "CENTER", 0, 0)
	self.hole:SetVertexColor(T.RGB(toward(s.accent, s.top, 0.75)))
	-- the island, the clock
	local pad = max(5, 20 * k)
	self.isle:SetSize(gw * 0.34, max(4, gh * 0.055))
	self.isle:SetPoint("TOP", self.glass, "TOP", 0, -max(3, 10 * k))
	self.isle:SetShown(s.island ~= "off")
	shape(self.isle.bg, 12 * k + 1, s.isle)
	self.clock:SetSize(gw * 0.12, 2)
	self.clock:SetPoint("TOPLEFT", self.glass, "TOPLEFT", max(pad, s.corner * k * 0.8), -max(5, 10 * k + gh * 0.02))
	self.clock:SetColorTexture(T.RGB(s.word, 0.8))
	self.clock:SetShown(s.clock)
	-- where to?, as a list or as cards
	self.title:SetSize(gw * 0.36, 3)
	self.title:SetPoint("TOP", self.glass, "TOP", 0, -gh * 0.41)
	self.title:SetColorTexture(T.RGB(s.word, 0.9))
	local two = s.places == "cards"
	local n, gap, top, foot = two and 2 or self.scene and 3 or 2, max(2, 8 * k), gh * 0.49, gh * 0.82
	local cw = two and (gw - 2 * pad - gap) / 2 or gw - 2 * pad
	local ch = two and foot - top - gap or (foot - top - gap * n) / n
	for i = 1, max(n, #self.cards) do
		local b = self:Card(i)
		b:SetShown(i <= n)
		if i <= n then
			b:SetSize(cw, ch)
			b:SetPoint("TOPLEFT", self.glass, "TOPLEFT", pad + (two and (i - 1) * (cw + gap) or 0), -(top + (two and 0 or (i - 1) * (ch + gap))))
			shape(b.bg, max(2, s.cardRadius * k), s.card, s.card[4])
			shape(b.line, max(2, s.cardRadius * k), s.line or s.card, s.line and s.line[4] or 0)
			b.name:SetSize(cw * (two and 0.55 or 0.40), 2)
			b.name:SetColorTexture(T.RGB(s.word, 0.75))
			b.price:SetSize(cw * (two and 0.30 or 0.14), 2)
			b.price:SetColorTexture(T.RGB(s.gold))
			b.name:ClearAllPoints()
			b.price:ClearAllPoints()
			if two then
				b.name:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 5, 9)
				b.price:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 5, 4)
			else
				b.name:SetPoint("LEFT", b, "LEFT", 5, 0)
				b.price:SetPoint("RIGHT", b, "RIGHT", -5, 0)
			end
		end
	end
	-- the one gold button
	self.main:SetSize(gw - 2 * pad, max(6, gh * 0.10))
	self.main:SetPoint("BOTTOM", self.glass, "BOTTOM", 0, max(4, 14 * k))
	shape(self.main.bg, max(2, s.buttonRadius * k), s.button)
end

-- what a picture is drawn from now: another word for it, and it is drawn again
local function drawnFrom()
	local id = T.LookId()
	local words = { T.ThemeId(), id, tostring(db().colorblind), tostring(T.GlassWindow()), T.Look("glass") }
	for _, name in ipairs({ "frame", "corner", "portal", "island", "clock", "places" }) do words[#words + 1] = tostring(T.LOOKS[id][name]) end
	return table.concat(words, "|")
end

---------------------------------------------------------------------------
-- A grid of such pictures, each with its name under it: one click puts it on
---------------------------------------------------------------------------
local GRID = { gap = 8, side = 4, under = 6, foot = 6, wide = 380 }
-- Mod.Grid(parent, o) -> part: o.scene (a look with the world behind it), o.pick(value), o.columns { folded, wide }, o.made(cell, choice)
-- (once, after a cell was made), o.calm (one picture a frame for all such grids:
-- all of them in one go hold the game's picture). part:Sync({ choices = { { value, label, tip } }, value }), part:Fit(width) -> its height, part.cells.
-- The pictures are made the first time the grid is on the screen and no fade plays (many are never looked at, and the game would
-- drop the first strength of what is made inside a fade).
local Grid, drewAt = {}, nil
function Mod.Grid(parent, o)
	local part = CreateFrame("Frame", nil, parent)
	for k, v in pairs(Grid) do part[k] = v end
	part.o, part.cells, part.byId, part.choices = o, {}, {}, {}
	part:SetSize(1, 1)
	part:HookScript("OnShow", function(self) W.Safe("previews", self.Fill, self) end)
	return part
end
local function cellPaint(b)
	local fill = b.on and "picked.fill" or b.hover and "ghost.hover" or "ghost.fill"
	b.bg:SetColor(T.Look(fill), b.on and T.Look("picked.alpha") or nil)
	b.ring:SetShown(b.on == true)
end
local function newCell(part, choice)
	local b = CreateFrame("Button", nil, part)
	b:RegisterForClicks("LeftButtonUp")
	b.bg = T.Rounded(b, T.Look("ghost.fill"), 13, "BACKGROUND", 0)
	b.ring = T.Edge(b, "accent", 13, "OVERLAY", 1, 2)
	b.pic = newPicture(b, part.o.scene)
	b.label = T.Text(b, part.o.scene and "sub" or "caption", "white", "CENTER", "medium")
	Try(b.label, "SetWordWrap", true)
	Try(b.label, "SetMaxLines", 2)
	Try(b.label, "SetJustifyV", "TOP")
	safeScript(b, "OnEnter", function(self) self.hover = true cellPaint(self) end)
	safeScript(b, "OnLeave", function(self) self.hover = nil cellPaint(self) end)
	safeScript(b, "OnClick", function(self) part.o.pick(self.value) end)
	T.Press(b, { fill = b.bg, pressed = function() return T.Look("ghost.press") end })
	T.Tip(b, function() return b.name end, function() return b.tip end)
	b.value = choice.value
	if part.o.made then part.o.made(b, choice) end
	return b
end
-- made (when it can be seen), named, marked and placed
function Grid:Fill()
	if not self.w or not self:IsVisible() then return end
	if animatingUp(self) then
		if not self.waits then
			self.waits = true
			W.After(0.1, function() self.waits = nil self:Fill() end)
		end
		return
	end
	if #self.choices ~= self.counted then self:Measure() end -- (one more or one fewer: its new height is asked for right after)
	local from, n, more = drawnFrom(), #self.choices, false
	local drew = self.o.calm and drewAt == GetTime() -- (one picture a frame, whichever grid it is in)
	for i, ch in ipairs(self.choices) do
		local b = self.cells[i]
		if not b then
			if drew then more = true break end
			b = newCell(self, ch)
			self.cells[i] = b
		end
		b.value, b.name, b.tip, b.on = ch.value, ch.label, ch.tip, ch.value == self.value
		self.byId[ch.value] = b
		local col, line = (i - 1) % self.cols, floor((i - 1) / self.cols)
		b:SetSize(self.cw, self.tall[line + 1])
		T.PlaceOnce(b, "TOPLEFT", self, "TOPLEFT", col * (self.cw + self.gap), -self.tops[line + 1])
		T.PlaceOnce(b.pic, "TOPLEFT", b, "TOPLEFT", self.side, -self.side)
		b.label:SetWidth(self.cw - 4)
		b.label:SetText(captionName(ch.label, self.cw - 4))
		T.PlaceOnce(b.label, "TOP", b, "TOP", 0, -(self.side + self.ph + GRID.under))
		local want = table.concat({ from, tostring(ch.value), self.cw, self.ph }, "|")
		if b.drawn ~= want and drew then more = true
		elseif b.drawn ~= want then
			b.drawn = want
			if self.o.calm then drew, drewAt = true, GetTime() end
			b.pic:Draw(self.pw, self.ph, Mod.Sample(self.o.scene and ch.value or T.LookId(), not self.o.scene and ch.value or nil))
			if b.redrawn then b.redrawn(b) end
		end
		b:Show()
		cellPaint(b)
	end
	for i = n + 1, #self.cells do
		self.byId[self.cells[i].value] = nil
		self.cells[i]:Hide()
	end
	if self.filled then self:filled() end
	if more and not self.next then
		self.next = true
		W.After(0, function() self.next = nil W.Safe("previews", self.Fill, self) end)
	end
end
function Grid:Sync(item)
	self.choices, self.value = item.choices, item.value
	self:Fill()
end
-- how wide the pictures are and how tall each line of them is, at the width it has
function Grid:Measure()
	local w, k = self.w, T.PixelScale(self)
	self.counted, self.cols = #self.choices, self.o.columns[w >= GRID.wide and 2 or 1]
	self.gap, self.side = whole(GRID.gap, k), whole(GRID.side, k)
	self.cw = whole((w - self.gap * (self.cols - 1)) / self.cols, k)
	self.pw = self.cw - 2 * self.side
	self.ph = whole(min(self.o.scene and 150 or 104, self.pw * (self.o.scene and 0.95 or 0.86)), k)
	-- (a line of pictures has room for names of two lines only where one of its own names needs them)
	local size, h = self.o.scene and "sub" or "caption", 0
	local px = T.DrawnSize(size)
	self.tops, self.tall = {}, {}
	for line = 1, math.ceil(self.counted / self.cols) do
		local lines = 1
		for i = (line - 1) * self.cols + 1, min(line * self.cols, self.counted) do
			if (tonumber(T.FitWidth(nil, self.choices[i].label, size, "medium", self)) or 0) > self.cw - 4 then lines = 2 end
		end
		self.tops[line] = line > 1 and h + self.gap or 0
		self.tall[line] = whole(self.side + self.ph + GRID.under + px + (lines - 1) * (px + T.Spacing(size)) + GRID.foot + 1, k)
		h = self.tops[line] + self.tall[line]
	end
	return h
end
function Grid:Fit(w)
	self.w = w
	local h = self:Measure()
	self:SetSize(w, h)
	self:Fill()
	return h
end

-- Mod.Material(cell): a living skin's own material over its picture's window
function Mod.Material(cell)
	local glass = cell.pic.glass
	local path, alpha, anim = skinMaterialPath(cell.value, getSkinInfo(cell.value))
	if not path then return nil end
	local t = flat(glass, "BORDER", 1)
	t:SetPoint("TOPLEFT", glass, "TOPLEFT", 3, -3)
	t:SetPoint("BOTTOMRIGHT", glass, "BOTTOMRIGHT", -3, 3)
	pcall(t.SetTexture, t, path, "REPEAT", "REPEAT")
	alpha = min(0.85, alpha * 0.85)
	t:SetAlpha(alpha)
	return t, alpha, anim
end
-- In Settings it moves: the material drifts over the window, light runs round it, sparks rise
local function liven(cell)
	local pic, col = cell.pic, skinColors(getSkinInfo(cell.value)) or T.C
	local ac, pt = col.accent or T.C.accent, col.particle or col.glow or col.accent or T.C.accent
	local mc = { btn = cell, mini = pic, swirl = pic.halo }
	mc.matTex, mc.matAlpha, mc.matAnim = Mod.Material(cell)
	mc.borderGlow = flat(pic, "BACKGROUND")
	mc.borderGlow:SetPoint("TOPLEFT", pic, "TOPLEFT", -2, 2)
	mc.borderGlow:SetPoint("BOTTOMRIGHT", pic, "BOTTOMRIGHT", 2, -2)
	mc.borderGlow:SetTexture(T.MEDIA .. "skins\\skin_border_glow")
	mc.borderGlow:SetVertexColor(ac[1], ac[2], ac[3], 1)
	mc.borderGlow:SetAlpha(0.22)
	mc.runner = flat(pic.edge, "OVERLAY", 2)
	mc.runner:SetSize(24, 6)
	mc.runner:SetPoint("CENTER", pic, "TOPLEFT", 12, 0)
	mc.runner:SetTexture(T.MEDIA .. "skins\\border_runner")
	mc.runner:SetVertexColor(ac[1], ac[2], ac[3], 1)
	for _, t in ipairs({ mc.borderGlow, mc.runner }) do Try(t, "SetBlendMode", "ADD") end
	mc.runner:SetAlpha(0)
	mc.dots = {}
	for j = 1, 6 do
		local d = flat(pic.glass, "BORDER", 3)
		d:SetSize(2, 2)
		d:SetColorTexture(pt[1], pt[2], pt[3], 0.92)
		d:SetAlpha(0)
		mc.dots[j] = d
	end
	function cell.redrawn()
		mc.w, mc.h = pic:GetWidth(), pic:GetHeight()
		mc.bend = min(mc.w / 2, pic.round + mc.runner:GetWidth() / 2) -- (the light is a straight piece: it stays out of the corners)
	end
	miniCards[#miniCards + 1] = mc
end

---------------------------------------------------------------------------
-- /wuber theme test: 20-second living effects & particles showcase
---------------------------------------------------------------------------

local function stopTest()
	testRunning = false
	if testFrame then
		if testFrame.matFX and testFrame.matFX.Stop then pcall(testFrame.matFX.Stop, testFrame.matFX) end
		if testFrame.borderFX and testFrame.borderFX.Stop then pcall(testFrame.borderFX.Stop, testFrame.borderFX) end
		if testFrame.rollFX and testFrame.rollFX.Stop then pcall(testFrame.rollFX.Stop, testFrame.rollFX) end
		if testFrame.ctaFX and testFrame.ctaFX.Stop then pcall(testFrame.ctaFX.Stop, testFrame.ctaFX) end
		if testFrame.liqFX and testFrame.liqFX.Stop then pcall(testFrame.liqFX.Stop, testFrame.liqFX) end
		testFrame:SetScript("OnUpdate", nil)
		testFrame:Hide()
	end
end

local function onTestUpdate(_, elapsed)
	if not testRunning or not testFrame or not testFrame:IsVisible() or inCombat() then
		stopTest()
		return
	end
	if stillMode() then
		if testFrame.stageText and reduceMotion() then
			testFrame.stageText:SetText(W.L["Reduce Motion is on: static preview."])
		end
		if testFrame.progFill then
			testFrame.progFill:SetWidth(testFrame.progW)
		end
		testRunning = false
		testFrame:SetScript("OnUpdate", nil)
		return
	end

	testTime = testTime + (elapsed or 0)
	if testTime >= TEST_DURATION then
		stopTest()
		return
	end

	local t = testTime
	local frac = min(1, max(0, t / TEST_DURATION))
	if testFrame.progFill then
		testFrame.progFill:SetWidth(max(6, floor(testFrame.progW * frac)))
	end

	local secLeft = max(0, floor(TEST_DURATION - t + 0.999))
	if secLeft ~= testLastSec then
		testLastSec = secLeft
		if testFrame.timerText then
			testFrame.timerText:SetText(secLeft .. "s")
		end
	end

	local stageIdx = 1
	for i = 1, #TEST_STAGES do
		if t >= TEST_STAGES[i].start and t < TEST_STAGES[i].stop then
			stageIdx = i
			break
		end
	end
	if stageIdx ~= testLastStage then
		testLastStage = stageIdx
		if testFrame.stageText then
			testFrame.stageText:SetText(W.L[TEST_STAGES[stageIdx].title])
		end
		-- Trigger FX.Motion / FX.Particles hooks once per stage change
		local motion = motionAPI()
		local parts = particlesAPI()
		if stageIdx == 1 then
			if testFrame.rollFX and type(testFrame.rollFX.Snap) == "function" then
				pcall(testFrame.rollFX.Snap, testFrame.rollFX, 0)
			end
			if testFrame.liqFX and type(testFrame.liqFX.ShowHover) == "function" then
				pcall(testFrame.liqFX.ShowHover, testFrame.liqFX)
			end
		elseif stageIdx == 2 then
			if testFrame.ctaFX and type(testFrame.ctaFX.Start) == "function" then
				pcall(testFrame.ctaFX.Start, testFrame.ctaFX)
			end
		elseif stageIdx == 3 then
			if motion and type(motion.DriverAccept) == "function" then
				pcall(motion.DriverAccept, testFrame.slideCard, { fromY = -18, duration = 0.38 })
			end
			if testFrame.rollFX and type(testFrame.rollFX.SetValue) == "function" then
				pcall(testFrame.rollFX.SetValue, testFrame.rollFX, 100, 2.4)
			end
		elseif stageIdx == 4 then
			if motion and type(motion.PaidBurst) == "function" then
				pcall(motion.PaidBurst, testFrame.stageBox, 0, 0) -- offsets from the stage's centre
			elseif motion and type(motion.Burst) == "function" then
				pcall(motion.Burst, testFrame.stageBox, 0, 0)
			end
			if motion and type(motion.ReadyFlash) == "function" then
				pcall(motion.ReadyFlash, testFrame.card)
			elseif motion and type(motion.Flash) == "function" then
				pcall(motion.Flash, testFrame.card)
			end
			if parts and testFrame.partsFX and type(parts.Burst) == "function" then
				-- (handle, kind, count, x, y): x and y from the layer's bottom-left corner
				pcall(parts.Burst, testFrame.partsFX, "coin", 14, (testFrame.boxW or 328) * 0.5, (testFrame.boxH or 160) * 0.5)
			end
		end
	end

	-- Stage animations (NEVER Scale on any frame holding text!)
	local localT = t - TEST_STAGES[stageIdx].start
	-- Swirl & glow (non-text alpha/rotation)
	if testFrame.swirl then
		testFrame.swirl:SetAlpha((stageIdx == 2) and 0.9 or 0.4)
		if testFrame.swirl.SetRotation then
			testFrame.swirl:SetRotation(t * 2.2)
		end
	end
	-- Card slide-and-settle (horizontal offset on non-text strip)
	if testFrame.slideCard then
		local sx = 0
		if stageIdx == 3 then
			local p = min(1, localT / 1.2)
			sx = (1 - p) * (1 - p) * 60
		end
		testFrame.slideCard:ClearAllPoints()
		testFrame.slideCard:SetPoint("TOPLEFT", testFrame.stageBox, "TOPLEFT", 14 + sx, -14)
	end
	-- Number count-up (uses RollCounter when available, integer fallback otherwise)
	if stageIdx == 3 and not testFrame.rollFX then
		local val = floor(min(100, (localT / 3.0) * 100))
		if val ~= testLastNum then
			testLastNum = val
			if testFrame.countText then
				testFrame.countText:SetText(val .. "%")
			end
		end
	elseif testLastNum ~= 0 and stageIdx ~= 3 and not testFrame.rollFX then
		testLastNum = 0
		if testFrame.countText then testFrame.countText:SetText("") end
	end
	-- Ready flash / double flash (alpha overlay)
	if testFrame.flash then
		local fa = 0
		if stageIdx == 4 then
			local pulse = sin(localT * 6.28318 * 1.5)
			if pulse > 0 then fa = pulse * 0.35 end
		end
		testFrame.flash:SetAlpha(fa)
	end
	-- Pre-allocated particle burst / ambient pool (16 textures)
	local dots = testFrame.dots
	if dots then
		local boost = (stageIdx == 4 or stageIdx == 5) and 1.0 or 0.45
		local f = intensityFactor(intensityLevel())
		if f == 0 then f = 0.65 end -- Showcase still previews particles even when ambient is Off
		for j = 1, #dots do
			local d = dots[j]
			local dp = (t * (0.4 + (j % 5) * 0.14) + j * 0.0625) % 1.0
			local dx = 12 + ((j * 37) % max(20, testFrame.boxW - 24)) + sin(dp * 6.28318 + j) * 8
			local dy = -8 - (1.0 - dp) * (testFrame.boxH - 20)
			d:ClearAllPoints()
			d:SetPoint("TOPLEFT", testFrame.stageBox, "TOPLEFT", dx, dy)
			d:SetAlpha(sin(dp * 3.14159) * 0.9 * boost * f)
		end
	end
end

-- Repaints every colour the showcase set itself (stage, driver card, button, bar, flash, dots) from the active skin,
-- so a text always sits on a panel of the skin it is drawn in (the skin's own text-on-card pairs pass 4.5:1).
local function paintShowcase(f)
	local C = T.C
	if type(C) ~= "table" or not f.boxBg then return end
	local function set(tex, c, mul, a)
		if tex and c then tex:SetColorTexture(c[1] * mul, c[2] * mul, c[3] * mul, a or 1) end
	end
	f.boxBg:SetColor({ C.black[1], C.black[2], C.black[3], 1 })
	f.scBg:SetColor({ C.card[1], C.card[2], C.card[3], 1 })
	f.flash:SetColor("gold")
	f.progBg.fill:SetColor("line")
	f.progFill.fill:SetColor("accent")
	if f.swirl and f.swirl.SetVertexColor and C.accent then
		f.swirl:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.85)
	end
	if f.dots then
		for j = 1, #f.dots do
			set(f.dots[j], (j % 3 == 0) and C.gold or C.accent, 1, 0.95)
		end
	end
end

local STAGE_ROUND = 12
local function buildTestFrame()
	if testFrame then return testFrame end
	local W0, H0 = 360, 304
	local f = CreateFrame("Frame", "WuberThemeTestFrame", UIParent)
	f:SetWidth(W0)
	f:SetHeight(H0)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(130)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:HookScript("OnHide", function()
		if not inCombat() and UI and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end)
	f:Hide()

	local card = T.Card and T.Card(f, W0, H0, { colour = "panel", radius = 16, border = "accent", shadow = true, solid = true }) or f
	if card ~= f then card:SetAllPoints(f) end
	f.card = card

	local title = T.Text(card, "heading", "white", "LEFT", "bold")
	title:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -14)
	-- the title keeps clear of the countdown (right edge 62 in, about 30 wide) and the X: the card is as wide as a longer
	-- title in another language needs
	W0 = max(W0, math.ceil(T.FitWidth(title, W.L["Theme effects showcase"])) + 16 + 62 + 30 + 10)
	f:SetWidth(W0)
	title:SetWidth(W0 - 16 - 62 - 30 - 8)
	title:SetText(W.L["Theme effects showcase"])
	f.title = title

	local timerText = T.Text(card, "sub", "gold", "RIGHT", "bold")
	timerText:SetPoint("TOPRIGHT", card, "TOPRIGHT", -58, -17)
	timerText:SetText("20s")
	f.timerText = timerText

	local stopBtn = T.RoundButton(card, "close", 32, "card")
	stopBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -12)
	safeScript(stopBtn, "OnClick", stopTest)
	T.Tip(stopBtn, W.L["Stop"], W.L["Stop the effects showcase."])

	local stageText = T.Text(card, "sub", "muted", "LEFT", "medium")
	stageText:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	stageText:SetWidth(W0 - 32)
	stageText:SetText(W.L[TEST_STAGES[1].title])
	f.stageText = stageText

	-- Showcase stage box
	local boxW, boxH = W0 - 32, 160
	local box = CreateFrame("Frame", nil, card)
	box:SetWidth(boxW)
	box:SetHeight(boxH)
	box:SetPoint("TOP", card, "TOP", 0, -64)
	f.boxBg = T.Rounded(box, "black", STAGE_ROUND, "BACKGROUND", -8)
	f.stageBox = box
	f.boxW, f.boxH = boxW, boxH

	-- Particle stage: a plain frame over the stage's own fill and under the cards (which carry every text on opaque
	-- panels). The layer sits one level below it, so it can never be drawn over a text.
	local stageFx = CreateFrame("Frame", nil, box)
	stageFx:SetAllPoints(box)
	stageFx:SetFrameLevel((box:GetFrameLevel() or 1) + 3)
	local partsApi = particlesAPI()
	if partsApi and type(partsApi.Attach) == "function" then
		local okP, hP = pcall(partsApi.Attach, stageFx, {})
		if okP and hP then f.partsFX = hP end
	end

	local slideCard = CreateFrame("Frame", nil, box)
	slideCard:SetWidth(boxW - 28)
	slideCard:SetHeight(52)
	slideCard:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -14)
	if type(slideCard.SetFrameLevel) == "function" then
		slideCard:SetFrameLevel((box:GetFrameLevel() or 1) + 4)
	end
	f.scBg = T.Rounded(slideCard, "card", 10)
	f.slideCard = slideCard

	local swirl = slideCard:CreateTexture(nil, "ARTWORK")
	swirl:SetWidth(34)
	swirl:SetHeight(34)
	swirl:SetPoint("LEFT", slideCard, "LEFT", 10, 0)
	local cAcc = T.C and T.C.accent or { 0.66, 0.45, 0.96 }
	if swirl.SetTexture then
		pcall(swirl.SetTexture, swirl, "Interface\\AddOns\\Wuber\\Media\\skins\\glow_halo")
		if swirl.SetBlendMode then pcall(swirl.SetBlendMode, swirl, "ADD") end
		if swirl.SetVertexColor then pcall(swirl.SetVertexColor, swirl, cAcc[1], cAcc[2], cAcc[3], 0.85) end
	end
	f.swirl = swirl

	-- Real Wuber crest logo untouched (never tinted or recoloured)
	local logo = type(T.Tex) == "function" and T.Tex(slideCard, "crest", "ARTWORK", 2) or slideCard:CreateTexture(nil, "ARTWORK", nil, 2)
	if logo then
		if type(T.Tex) ~= "function" and logo.SetTexture then
			pcall(logo.SetTexture, logo, (T.MEDIA or "Interface\\AddOns\\Wuber\\Media\\") .. "crest")
		end
		logo:SetWidth(28)
		logo:SetHeight(28)
		logo:SetPoint("CENTER", swirl, "CENTER", 0, 0)
	end
	f.logo = logo

	local countText = T.Text(slideCard, "heading", "gold", "RIGHT", "bold")
	countText:SetPoint("RIGHT", slideCard, "RIGHT", -12, 0)
	countText:SetText("")
	f.countText = countText

	-- a real button: what moves on one is made for its shape (it is only to be looked at)
	local cta = T.Pill(box, W.L["Ride"], "primary", boxW - 28, 36)
	cta:SetPoint("BOTTOM", box, "BOTTOM", 0, 16)
	cta:SetFrameLevel((box:GetFrameLevel() or 1) + 4)
	cta:EnableMouse(false)
	local level = CreateFrame("Frame", nil, cta) -- (the liquid's line is straight: it stays out of the round corners)
	level:SetPoint("BOTTOMLEFT", cta, "BOTTOMLEFT", 14, 1)
	level:SetPoint("TOPRIGHT", cta, "TOPRIGHT", -14, -1)
	f.cta = cta

	local flash = T.Rounded(box, "gold", STAGE_ROUND, "BACKGROUND", 2)
	flash:SetAlpha(0)
	f.flash = flash

	local cGold = T.C and T.C.gold or { 0.98, 0.77, 0.24 }
	-- Pre-allocated 16 particle textures (BACKGROUND behind solid opaque cards)
	local dots = {}
	for j = 1, 16 do
		local d = box:CreateTexture(nil, "BACKGROUND", nil, 3)
		d:SetWidth(4)
		d:SetHeight(4)
		if j % 3 == 0 then
			d:SetColorTexture(cGold[1], cGold[2], cGold[3], 0.95)
		else
			d:SetColorTexture(cAcc[1], cAcc[2], cAcc[3], 0.95)
		end
		d:SetAlpha(0)
		dots[j] = d
	end
	f.dots = dots

	-- Progress bar (non-text width only)
	local progW = W0 - 32
	local function bar(w, role)
		local b = CreateFrame("Frame", nil, card)
		b:SetSize(w, 6)
		b.fill = T.PillFill(b, role, 6)
		return b
	end
	local progBg, progFill = bar(progW, "line"), bar(6, "accent")
	progBg:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 16, 56)
	progFill:SetPoint("LEFT", progBg, "LEFT", 0, 0)
	progFill:SetFrameLevel((progBg:GetFrameLevel() or 1) + 1)
	f.progBg = progBg
	f.progW, f.progFill = progW, progFill

	local doneBtn = T.Pill(card, W.L["Stop"], "dark", 90, 28)
	doneBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -16, 14)
	safeScript(doneBtn, "OnClick", stopTest)
	T.Tip(doneBtn, W.L["Stop"], W.L["Close the showcase preview."])

	-- Attach living FX handles (nil-safe)
	local motion = motionAPI()
	if motion then
		if type(motion.AttachMaterial) == "function" then
			local okM, hM = pcall(motion.AttachMaterial, box, {})
			if okM and hM then f.matFX = hM end
		end
		if type(motion.AttachBorder) == "function" then
			local okB, hB = pcall(motion.AttachBorder, card, { pad = 4, mode = "breathe" })
			if okB and hB then f.borderFX = hB end
		end
		if type(motion.RollCounter) == "function" then
			local okR, hR = pcall(motion.RollCounter, countText, 0, { fmt = "%d%%", duration = 2.4 })
			if okR and hR then f.rollFX = hR end
		end
		if type(motion.AttachLiquid) == "function" then
			local okL, hL = pcall(motion.AttachLiquid, level, { hookMouse = false })
			if okL and hL then f.liqFX = hL end
		end
		if type(motion.AttachCTA) == "function" then
			local okC, hC = pcall(motion.AttachCTA, cta, {})
			if okC and hC then f.ctaFX = hC end
		end
	end

	f:HookScript("OnHide", function()
		testRunning = false
		if f.matFX and f.matFX.Stop then pcall(f.matFX.Stop, f.matFX) end
		if f.borderFX and f.borderFX.Stop then pcall(f.borderFX.Stop, f.borderFX) end
		if f.rollFX and f.rollFX.Stop then pcall(f.rollFX.Stop, f.rollFX) end
		if f.ctaFX and f.ctaFX.Stop then pcall(f.ctaFX.Stop, f.ctaFX) end
		if f.liqFX and f.liqFX.Stop then pcall(f.liqFX.Stop, f.liqFX) end
		f:SetScript("OnUpdate", nil)
	end)

	if type(UISpecialFrames) == "table" and not W.GamepadUI() then
		local found = false
		for i = 1, #UISpecialFrames do
			if UISpecialFrames[i] == "WuberThemeTestFrame" then found = true break end
		end
		if not found then UISpecialFrames[#UISpecialFrames + 1] = "WuberThemeTestFrame" end
	end

	-- the stage, cards, bar and particle dots take the active skin's colours: now, and on every theme change
	T.OnTheme(f, function() if testFrame == f then paintShowcase(f) end end)
	paintShowcase(f)

	testFrame = f
	return f
end

function TP.RunTest()
	if inCombat() then
		if type(UI.Toast) == "function" then UI.Toast(W.L["Leave combat first"], "warn") end
		return false
	end
	local f = buildTestFrame()
	testTime = 0
	testLastStage = 0
	testLastSec = -1
	testLastNum = -1
	testRunning = true
	if f.stageText then f.stageText:SetText(W.L[TEST_STAGES[1].title]) end
	if f.timerText then f.timerText:SetText("20s") end
	if f.progFill then f.progFill:SetWidth(6) end
	paintShowcase(f)
	f.flash:SetAlpha(0)
	f:Show()
	if not stillMode() then
		local curSkin = type(T.ThemeId) == "function" and T.ThemeId() or nil
		if f.matFX and f.matFX.SetSkin and curSkin then pcall(f.matFX.SetSkin, f.matFX, curSkin) end
		if f.matFX and f.matFX.Start then pcall(f.matFX.Start, f.matFX) end
		if f.borderFX and f.borderFX.Start then pcall(f.borderFX.Start, f.borderFX) end
	end
	f:SetScript("OnUpdate", onTestUpdate)
	return true
end

TP.StopTest = stopTest
function TP.IsTesting() return testRunning end

-- Clean shutdown in combat
W.On("PLAYER_REGEN_DISABLED", function()
	stopDriver()
	stopTest()
end)

Mod.TEST_DURATION = TEST_DURATION
Mod.TEST_STAGES = TEST_STAGES
Mod.INTENSITY_CHOICES = INTENSITY_CHOICES

function Mod.scaleNow()
	local s = N(db().scale)
	if s then return s end
	local win = UI.state and UI.state.win
	return win and N(win:GetScale()) or 1
end
-- the window at its saved place and size, or (nothing saved) its usual one: the default place keeps clear of the chat box, like a first open
local function placeWindow()
	if UI.ApplyScale then UI.ApplyScale() end
	local win = UI.state and UI.state.win
	if win and not (UI.PlaceWindow and UI.PlaceWindow()) then
		win:ClearAllPoints()
		win:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
	end
end

---------------------------------------------------------------------------
-- Settings > Look and size, a page from its data (RowsMod.Page): the look, the theme, the window's size,
-- streaming, the language and the realm type, Advanced mode
---------------------------------------------------------------------------
local pageDB, set, st, call = RowsMod.db, RowsMod.set, RowsMod.st, RowsMod.call
local MIX = { "glass", "frame", "corner", "portal", "island", "clock", "places" } -- what of a look a player may change
local REALM_TYPES = { "PvE", "PvP", "RP", "RPPvP", "HC" }
local REALM_LABELS = { PvE = "PvE", PvP = "PvP", RP = "RP", RPPvP = "RP-PvP", HC = "Hardcore" }
local PARTICLE_CHOICES = INTENSITY_CHOICES
local open = {} -- mix, realm: a part of the page that is open; making: every row is made once
local past = {} -- the looks and themes before the last changes, the newest last (Undo): { row =, theme =, look =, of =, title =, set = }
local mine -- the player's unnamed look of this session: it stays in the list after another one was picked

-- what the look table says of the looks (asked only; the data half may not ask the theme itself)
local function glassWindow() return T.GlassWindow() == true end
local function lookNow() return T.LookInfo() end
local function lookList()
	local info, out = T.LookInfo(), {}
	if info.own and not info.title then mine = info.id end
	for _, id in ipairs(T.LOOK_ORDER) do
		local one = T.LookInfo(id)
		if one and (not one.own or one.title or id == info.id or id == mine) then out[#out + 1] = one end -- (else: another character's)
	end
	return out
end
local function lookValue(name) return T.LOOKS[T.LookId()][name] end
local function lookRange(name) return T.LookRange(name) end
local function themeNow() return T.ThemeId() end
local function themeList()
	local out = {}
	for _, id in ipairs(T.THEME_ORDER) do local th = T.THEMES[id] if th then out[#out + 1] = { value = id, label = th.name or id, desc = th.desc or "" } end end
	return out
end
local function skinList()
	local out = {}
	for _, id in ipairs(getSkinList()) do local s = getSkinInfo(id) out[#out + 1] = { value = id, label = W.L[s and (s.name or s.label) or id] } end
	return out
end
-- the look and the theme as they are now, to go back to
local function snapshot(from)
	local info, s = T.LookInfo(), { row = from, theme = T.ThemeId(), set = {} }
	s.look, s.of, s.title, s.own = info.id, info.of, info.title, info.own
	for _, name in ipairs(MIX) do
		local v = T.LOOKS[info.id][name]
		if v ~= T.LOOKS[info.of][name] then s.set[name] = v end
	end
	return s
end
local function putBack(s)
	if s.theme ~= T.ThemeId() then T.SetTheme(s.theme) end
	if s.dropped then T.DropLook(s.dropped) end
	local info = T.LookInfo(s.look)
	T.SetLook(info and (not s.own or info.title == s.title) and s.look or s.of)
	for _, name in ipairs(MIX) do T.SetLookValue(name, s.set[name]) end
	if s.title and T.LookInfo().title ~= s.title then T.SaveLook(s.title) end
end

-- [data]
local function percent(v) return ("%d%%"):format(tonumber(v) or 0) end

-- Mod.LookName(info): what a look is called (info as T.LookInfo gives it)
function Mod.LookName(info)
	if info.own then return info.title or W.L["My look"] end
	if info.id == "phone" then return W.L["Phone"] end
	if info.id == "glass" then return W.L["Glass"] end
	if info.id == "slab" then return W.L["One Piece"] end
	return W.L["The Mix"]
end
-- what the three rows of pictures show, for the page and for Quick setup: { choices =, value = }
function Mod.LookChoices()
	local out = {}
	for i, info in ipairs(lookList()) do out[i] = { value = info.id, label = Mod.LookName(info) } end
	return { choices = out, value = lookNow().id }
end
function Mod.ThemeChoices()
	local out = themeList()
	for _, th in ipairs(out) do
		th.tip = th.desc
	end
	return { choices = out, value = themeNow() }
end
function Mod.SkinChoices()
	local out = skinList()
	for _, s in ipairs(out) do s.tip = W.L["Live preview on a mini Ride screen. Click to apply."] end
	return { choices = out, value = themeNow() }
end

local function foldDB()
	local d = pageDB()
	return type(d.fold) == "table" and d.fold or {}
end

local function realm() return type(W.Ruleset) == "function" and call(W.Ruleset) or nil end
local function realmChosen() return type(W.RulesetChosen) == "function" and call(W.RulesetChosen) == true end
local function realmWords()
	local rs = realm()
	if not rs then return W.L["Not known"] end
	local region, kind = tostring(rs):match("^([A-Z]+)%-(.+)$")
	local label = region and W.Lf("%s %s", W.L[region], W.L[REALM_LABELS[kind] or kind]) or tostring(rs)
	return realmChosen() and W.Lf("%s · Set by you.", label) or label
end
-- it may be chosen while the game names no realm type, so a wrong remembered one can be put right (2.7.1)
local function realmFree()
	return realm() == nil or realmChosen() or not (type(W.NamedRuleset) == "function" and call(W.NamedRuleset))
end

-- how a setting of this page stands now
local VALUE = {
	advanced = function() return type(W.Advanced) == "function" and W.Advanced() == true end,
	looks = function() return lookNow().id end,
	theme = themeNow, skins = themeNow,
	particleIntensity = intensityLevel,
	sizeChoice = function() return UI.SizeChoice() end,
	winHeight = function() return pageDB().winHeight == "tall" and "tall" or "normal" end,
	foldWide = function() return foldDB().narrow and "narrow" or "auto" end,
	glass = glassValue,
	realmTypeBtn = realm,
}
for _, name in ipairs({ "colorblind", "streamHide", "streamMark", "showEnglish" }) do VALUE[name] = function() return pageDB()[name] == true end end
for _, name in ipairs({ "portal", "island", "clock", "places" }) do VALUE[name] = function() return lookValue(name) end end
-- (a frame and a corner have a few set sizes: the slider goes from one to the next)
for _, name in ipairs({ "frame", "corner" }) do
	VALUE[name] = function()
		for i, v in ipairs(lookRange(name).stops) do if v == lookValue(name) then return i end end
		return 1
	end
end
function Mod.Value(id)
	if VALUE[id] then return VALUE[id]() end
	return RowsMod.Value(id)
end

local function undoOf(id)
	return { id = "undo_" .. id, label = W.L["Undo"], act = "undo", hidden = not (past[#past] and past[#past].row == id) }
end

local function lookRows()
	local info, glass, mix = lookNow(), glassWindow(), open.mix
	local base = Mod.LookName({ id = info.of })
	local looks = Mod.LookChoices()
	local closed = not (glass and mix)
	local function stops(name, title)
		local list = lookRange(name).stops
		return { id = name, kind = "slider", title = title, act = "look", value = Mod.Value(name), min = 1, max = #list, step = 1, hidden = closed,
			format = function(v) return tostring(list[v] or "") end }
	end
	return {
		{ id = "looks", kind = "looks", title = Mod.LookName(info), choices = looks.choices, value = looks.value, hidden = not glass, extra = undoOf("looks"),
			find = W.L["theme colour color dark light daylight night classic fel ember warm contrast parchment paper ocean teal blue rose pink plum look appearance skin"] }, -- (a Row's search words: never drawn)
		{ id = "glass", kind = "glass", title = W.L["Glass"], act = "look", value = Mod.Value("glass"), max = glass and lookRange("glass").to or 40, hidden = not (glass or livingOn() or open.making) },
		{ id = "mix", kind = "button", title = W.L["My look"], label = open.mix and W.L["Done"] or W.L["Change"], act = "openMix", hidden = not glass },
		stops("frame", W.L["Frame"]),
		stops("corner", W.L["Round corners"]),
		{ id = "portal", kind = "slider", title = W.L["Portal"], act = "look", value = Mod.Value("portal"), min = 0, max = 100, step = 5, format = percent, hidden = closed },
		{ id = "island", kind = "choice", title = W.L["The island"], act = "look", value = Mod.Value("island"), hidden = closed, choices = {
			{ value = "always", label = W.L["Always"] }, { value = "ride", label = W.L["On a ride"] }, { value = "off", label = W.L["Off"] } } },
		{ id = "clock", kind = "switch", title = W.L["Clock"], act = "look", on = Mod.Value("clock"), hidden = closed },
		{ id = "places", kind = "choice", title = W.L["Where to?"], act = "look", value = Mod.Value("places"), hidden = closed, choices = {
			{ value = "list", label = W.L["List"] }, { value = "cards", label = W.L["Cards"] } } },
		{ id = "saveLook", kind = "saveLook", title = W.L["Save"], label = W.L["Save"], hint = W.L["My look"], act = "saveLook", hidden = not (glass and info.own and not info.title) },
		{ id = "mixReset", kind = "button", title = base, label = W.L["Reset"], act = "resetLook", off = not info.own and W.L["No changes to save"] or nil, extra = undoOf("mixReset"),
			hidden = not (glass and (info.own or past[#past] and past[#past].row == "mixReset")) },
		{ id = "dropLook", kind = "button", title = info.title or "", label = W.L["Remove"], act = "dropLook", hidden = not (glass and info.title) },
	}
end

-- only Advanced mode shows these, and who has changed one (RowsMod.ForAdvanced)
local MORE = { winHeight = function(r) return r.value == "tall" end, streamMark = function(r) return r.on end }
local function windowRows()
	local themes, skins = Mod.ThemeChoices(), Mod.SkinChoices()
	local particles = {}
	for i, ch in ipairs(PARTICLE_CHOICES) do particles[i] = { value = ch.value, label = W.L[ch.label], tip = W.L[ch.tip] } end
	local sizeTip = W.L["Small, Medium and Large are fixed sizes, and the game's own UI scale makes them smaller or bigger with the rest of your interface. Fit my screen picks a size for your screen by itself."]
	local particle = Mod.Value("particleIntensity")
	local tallTip = W.L["Tall makes the window taller so lists show more rows, within your screen height."]
	local more = {
		{ id = "showEnglish", kind = "switch", title = W.L["Show Wuber in English"], sub = W.L["Wuber's own text in English instead of your game's language; a change takes effect after a /reload."],
			on = Mod.Value("showEnglish"), hidden = not (type(W.Locale.Offered) == "function" and W.Locale.Offered()) }, -- (2.5.0) only on a client whose language Wuber has
		{ id = "realmTypeBtn", kind = "button", title = W.L["Server type"], sub = realmWords(), label = realm() == nil and W.L["Choose"] or W.L["Change"], act = "openRealm", hidden = not realmFree(),
			tip = W.L["The game no longer names your realm. Choose the server type your character plays on, so Wuber shows drivers and Pioneer Drivers from your own world."] },
	}
	for _, r in ipairs(RowsMod.FeatureItems("window")) do more[#more + 1] = r end
	return { groups = RowsMod.ForAdvanced({
		{ id = "look", title = W.L["Choose your look"], rows = lookRows() },
		{ id = "colours", rows = {
			{ id = "theme", kind = "themes", title = W.L["Theme"], choices = themes.choices, value = themes.value, extra = undoOf("theme"),
				tip = W.L["Changes the colours of the Wuber window at once."] },
			{ id = "skins", kind = "skins", title = W.L["Moving looks"], sub = W.L["Live animated previews."], choices = skins.choices, value = skins.value, extra = undoOf("skins"),
				tip = W.L["Pick a skin to preview it live on a mini Ride screen. Applies at once."] },
			{ id = "colorblind", kind = "switch", title = W.L["Colourblind colours"], sub = W.L["Stronger contrast and clear colour pairs."], on = Mod.Value("colorblind"),
				tip = W.L["Switches the current skin to clearer high-contrast colours."] },
		} },
		{ id = "effects", rows = {
			-- (3.0.0) "Effects" is on the page Sound and effects, once, and decides this too
			{ id = "particleIntensity", kind = "choice", title = W.L["Particle intensity"], sub = W.L["Ambient skin particles."], value = particle, choices = particles,
				tip = W.L["Choose Off, Low, Medium, or High for skin particles."], hidden = not RowsMod.OnlyChanged("particleIntensity", particle ~= "medium") },
		} },
		{ id = "size", rows = {
			{ id = "sizeChoice", kind = "choice", title = W.L["Size"], sub = W.L["Small, Medium, Large, or a size made for your screen."], value = Mod.Value("sizeChoice"), tip = sizeTip, choices = {
				{ value = "small", label = W.L["Small"], tip = sizeTip }, { value = "medium", label = W.L["Medium"], tip = sizeTip },
				{ value = "large", label = W.L["Large"], tip = sizeTip },
				{ value = "fit", label = W.L["Fit my screen"],
					tip = W.L["A size made for your screen by itself."] }, -- the row's tip
			},
				extra = { id = "resetPos", label = W.L["Reset"], act = "resetPos",
					tip = W.L["Puts the window back at its usual place and size: the middle of the screen, or beside the chat box when the middle would cover it."] } },
			{ id = "winHeight", kind = "choice", title = W.L["Window height"], value = Mod.Value("winHeight"), tip = tallTip, choices = {
				{ value = "normal", label = W.L["Normal"], tip = tallTip }, { value = "tall", label = W.L["Tall"], tip = tallTip } } },
		} },
		{ id = "stream", rows = {
			-- (2.7.1) Wuber's own windows show other players as "Rider 1", "Driver 2" (W.ShowName): nothing sent, saved or matched changes
			{ id = "streamHide", kind = "switch", title = W.L["Streaming: hide names"], sub = W.L["Other players show as Rider 1 or Driver 2 in Wuber."], on = Mod.Value("streamHide"),
				tip = W.L["On: Wuber's own windows show other players as Rider 1, Driver 2 and so on instead of their names, so a stream of your screen does not show them there. A player keeps the same number until you log out. Whispers, invites and trades still use their real names, and the game's own windows and chat do not change. Nothing about it is sent to other players. Off: names show as usual."] },
			-- (2.7.2) UI.StreamMark draws its block while in the world (it listens to SETTINGS)
			{ id = "streamMark", kind = "switch", title = W.L["Streaming: login cover marker"], sub = W.L["A tiny mark the Wuber Streamer Kit looks for."], on = Mod.Value("streamMark"),
				tip = W.L["On: while you are in the world, Wuber draws a tiny two-colour block in the top-left corner of the game. The Wuber Streamer Kit looks for it in OBS and shows your game on stream only while the block is there, so the login screen and your account name never reach your viewers. The kit's overlay hides the block. Nothing is sent to other players. Off: no block."] },
		} },
		{ id = "more", rows = more },
		{ id = "mode", rows = {
			{ id = "advanced", kind = "switch", title = W.L["Advanced mode"], sub = W.L["Every setting, and Wuber's extra tools."], on = Mod.Value("advanced"),
				tip = W.L["Advanced mode shows every setting, the wide window, crews, statistics and the other extra tools. Turning it off hides them again and changes nothing you have set."] },
		} },
	}, MORE) }
end

local function widePages()
	return { groups = { { id = "wide", rows = {
		{ id = "foldWide", kind = "choice", title = W.L["Wide pages"], sub = W.L["Some pages open out to two panes."], value = Mod.Value("foldWide"),
			tip = W.L["Auto: pages that need room (the drivers, booking, trips, settings and the Drive screens) open wide when your game window has room. Always narrow: Wuber stays phone-sized. The button at the top of the window opens or closes a page too."],
			choices = {
				{ value = "auto", label = W.L["Auto"],
					tip = W.L["Open wide where it helps, when there is room."] }, -- the row's tip
				{ value = "narrow", label = W.L["Always narrow"],
					tip = W.L["Always phone-sized."] }, -- the row's tip
			},
			extra = { id = "foldReset", label = W.L["Reset"], act = "foldReset",
				tip = W.L["Each page remembers whether you opened or closed it with the button at the top. This forgets them all: every page goes back to Auto."] } },
	} } } }
end
function Mod.Data(arg) return arg == "windowAdv" and widePages() or windowRows() end

-- [acts]
local function keep(s)
	past[#past + 1] = s
	if #past > 20 then table.remove(past, 1) end
end
local function pickTheme(from)
	return function(id)
		if id == T.ThemeId() then return end
		keep(snapshot(from))
		T.SetTheme(id)
		UI.UpdateSettings()
	end
end
-- how a setting is saved when it is not simply its own key
local SAVE = {
	advanced = function(on)
		if type(W.SetAdvanced) == "function" then W.SetAdvanced(on) end
		UI.UpdateSettings()
	end,
	looks = function(id)
		if id == T.LookId() then return end
		keep(snapshot("looks"))
		T.SetLook(id)
	end,
	theme = pickTheme("theme"), skins = pickTheme("skins"),
	colorblind = function(on)
		set("colorblind", on)
		T.ApplyTheme(T.ThemeId(), true)
	end,
	particleIntensity = function(v)
		set("particleIntensity", v)
		local parts = particlesAPI()
		if parts and type(parts.SetIntensity) == "function" then pcall(parts.SetIntensity, v) end
	end,
	sizeChoice = function(v) UI.SetSize(v) end,
	showEnglish = function(on) set("showEnglish", on or nil) end,
	streamHide = function(on)
		set("streamHide", on)
		if type(UI.Refresh) == "function" then UI.Refresh(true) end
	end,
	foldWide = function(v)
		if type(UI.WindowWide) == "function" then
			call(UI.WindowWide, v == "auto")
		else
			local d = pageDB()
			if type(d.fold) ~= "table" then d.fold = { v = 1, pages = {} } end
			d.fold.narrow = v == "narrow"
		end
		W.Fire("SETTINGS", "fold")
	end,
}

local function sayPlace()
	W.Fire("SETTINGS", "pos")
	W.Fire("SETTINGS", "scale")
end

Mod.Acts = {
	-- { id =, on = } or { id =, value = }: one setting, saved at once
	set = function(a)
		local v = a.value
		if v == nil then v = a.on and true or false end
		if SAVE[a.id] then return SAVE[a.id](v) end
		local feature = a.id:match("^feature%.(.+)$")
		if feature then return RowsMod.Acts.set(a) end
		set(a.id, v)
	end,
	-- one part of the look; the first change of a built-in one makes the player's own copy of it
	look = function(a)
		local name, v = a.id, a.value
		if v == nil then v = a.on and true or false end
		local range = T.LookRange(name)
		if range.stops then v = range.stops[v] end
		if name == "glass" and not T.GlassWindow() then T.SetGlass(v) return end -- (2.9.1: a living skin's own Glass)
		if v == T.Look(name) then return end
		keep(snapshot("mixReset"))
		T.SetLookValue(name, v)
	end,
	openMix = function() open.mix = not open.mix end,
	resetLook = function()
		local info = T.LookInfo()
		if not info.own then return end
		keep(snapshot("mixReset"))
		T.SetLook(info.of)
	end,
	saveLook = function(a)
		local named, was = {}, snapshot("mixReset")
		for _, id in ipairs(T.LOOK_ORDER) do local one = T.LookInfo(id) if one.title then named[id] = true end end
		local id, why = T.SaveLook(a.value)
		if not id then return false, why, why == "full" and W.L["You have as many looks as Wuber keeps. Remove one first."] or W.L["Type something first."] end
		was.dropped = id
		if not named[id] then keep(was) end -- (written over a look of that name: that one can't come back)
		open.mix = nil
	end,
	dropLook = function()
		local info = T.LookInfo()
		if not info.title then return end
		keep(snapshot("mixReset"))
		T.DropLook(info.id)
	end,
	undo = function()
		local s = table.remove(past)
		if s then putBack(s) end
	end,
	resetPos = function()
		local d = pageDB()
		local pos0, scale0 = d.pos, d.scale -- (decisions N) kept only in the Undo
		d.pos, d.scale = nil, nil
		sayPlace()
		local function goBack()
			d.pos, d.scale = pos0, scale0
			sayPlace()
			if inCombat() and W.AfterCombat then W.AfterCombat(placeWindow) else placeWindow() end
		end
		local function done()
			placeWindow()
			RowsMod.resetDone((pos0 ~= nil and 1 or 0) + (scale0 ~= nil and 1 or 0), goBack, W.L["Window back in its usual place"])
		end
		if not inCombat() then return done() end
		-- (HUNT-59) the window cannot move in a fight: move it after, and only then say it is back
		UI.Toast(W.L["Window moves after combat"], "info")
		if W.AfterCombat then W.AfterCombat(done) end
	end,
	-- what the reset forgets (each page's choice, Always narrow) is kept only in the Undo
	foldReset = function()
		local F, was = UI.Fold, foldDB()
		local n, pages, narrow = 0, {}, was.narrow == true
		for k, v in pairs(type(was.pages) == "table" and was.pages or {}) do pages[k] = v n = n + 1 end
		if narrow then n = n + 1 end
		if type(F) == "table" and type(F.Reset) == "function" then call(F.Reset) end
		RowsMod.resetDone(n, function()
			local f = foldDB()
			f.pages, f.narrow = pages, narrow
			if type(F) == "table" then call(F.Apply) end
			W.Fire("SETTINGS", "fold")
		end, W.L["Every page is back to Auto"])
	end,
	openRealm = function() open.realm = not open.realm end,
	setRealm = function(a)
		open.realm = nil
		if type(W.SetRuleset) == "function" then call(W.SetRuleset, a.value) end
		UI.UpdateSettings()
	end,
}
-- every act answers true, or false, a reason word and what the player reads
for name, fn in pairs(Mod.Acts) do
	Mod.Acts[name] = function(a)
		local done, why, words = fn(a)
		return done ~= false, why, words
	end
end

-- [draw]
local function shown(arg) return RowsMod.Shown(arg or "window", Mod) end
local function moving() if stillMode() then stopDriver() else startDriver() end end
-- the page as it stands now, its previews still or moving
function TP.Sync()
	local p = shown()
	if p then p:Sync() end
	moving()
end
function TP.SyncGlass() local p = shown() if p then p:Sync() end return false end

local MAKERS = {}
-- a row of pictures: a st.controls of the older kind too (buttons, byId, value, Paint, SetValue)
local function pictures(key, o)
	return function(r, item, page)
		o.pick = function(v) page:Do(item.id, "value", v) end
		local part = Mod.Grid(r, { scene = o.scene, columns = o.columns, pick = o.pick, calm = true, made = function(b, ch)
			b[key], b.swatch = ch.value, { bg = b.pic.bg, card = b.pic.cards[1].bg, accent = b.pic.portal, gold = b.pic.cards[1].price }
			if o.made then o.made(b) end
		end })
		part.filled = o.filled
		local ctl = { buttons = part.cells, byId = part.byId, row = r }
		function ctl.Paint() part:Fill() end
		function ctl.SetValue(_, v) o.pick(v) end
		st.controls[item.id] = ctl
		local sync = part.Sync
		function part.Sync(self, it) ctl.value = it.value sync(self, it) end
		if o.host then o.host(part) end
		return part
	end
end
MAKERS.looks = pictures("lookId", { scene = true, columns = { 2, 4 } })
MAKERS.themes = pictures("themeId", { columns = { 3, 3 }, host = function(part) st.themeRow = part:GetParent() end })
MAKERS.skins = pictures("skinId", { columns = { 3, 3 }, made = liven, filled = moving, host = function(part)
	pickerHost, miniCards = part, {}
	part:HookScript("OnShow", moving)
	part:HookScript("OnHide", stopDriver)
end })

-- Glass: its name and the slider only, no tooltip. Its end is where the theme's words would stop reading, so another theme may have
-- another slider (one is made for each end).
function MAKERS.glass(r, item, page)
	local part, made = CreateFrame("Frame", nil, r), {}
	r.wuberTip = nil
	function part.Sync(self, it)
		local s = made[it.max]
		if not s then
			s = T.Slider(self, page:Room(r), { min = 0, max = it.max, step = 1, value = it.value, format = percent,
				onChange = function(v) page:Do("glass", "value", v) end })
			s.holder:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
			s.row, s.get, s.put, made[it.max] = r, glassValue, function(v) return page:Do("glass", "value", v) end, s
		end
		for _, other in pairs(made) do other.holder:SetShown(other == s) end
		self.slider, st.controls.glass = s, s
		if not s.pending and s.value ~= it.value then s:Set(it.value) end
	end
	function part.Fit(self, w)
		self:SetSize(w, 24)
		return self.slider:Fit(w)
	end
	part:Sync(item)
	return part
end

-- the name of a look and the button that keeps it (Enter does too; leaving the box does not)
function MAKERS.saveLook(r, item, page)
	local part = CreateFrame("Frame", nil, r)
	local f
	local function save() page:Do("saveLook", "value", f:Text()) end
	f = T.Field(part, page:Room(r) - 90, 32, { max = 24, placeholder = item.hint, size = "sub", onEnter = save })
	f:SetPoint("LEFT", part, "LEFT", 0, 0)
	local b = T.Pill(part, item.label, "dark", RowsMod.pillW(item.label, 72, 32), 32)
	b:SetPoint("RIGHT", part, "RIGHT", 0, 0)
	safeScript(b, "OnClick", save)
	part.field, part.save, st.controls.saveLook = f, b, f
	function part.Fit(self, w)
		self:SetSize(w, 32)
		f:Fit(w - (tonumber(b:GetWidth()) or 72) - 8)
		return 32
	end
	r:HookScript("OnHide", function() f:SetText("") end)
	return part
end

-- under the Server type row: the region, then the kind, which sets it
local function realmPicker(r, _, page)
	st.realmTypeRow = r
	local part = CreateFrame("Frame", nil, r)
	local region, seg, types
	local function make()
		seg = T.Segmented(part, { { value = "EU", label = W.L["EU"] }, { value = "US", label = W.L["US"] } }, region, function(v) region = v end, page:Room(r), 30)
		seg:SetPoint("TOPLEFT", part, "TOPLEFT", 0, 0)
		seg.buttonsByVal = { EU = seg.buttons[1], US = seg.buttons[2] }
		types = {}
		for _, id in ipairs(REALM_TYPES) do
			local b = T.Pill(part, W.L[REALM_LABELS[id]], "dark", 90, 30)
			safeScript(b, "OnClick", function() UI.Act(Mod, "setRealm", { value = region .. "-" .. id }) page:Sync() end)
			types[id] = b
		end
		st.controls.realmTypeRegion, st.controls.realmTypeTypes, st.controls.realmTypePicker = seg, types, part
	end
	function part.Sync(self, it)
		self.stands = open.realm == true and not it.hidden
		self:SetShown(self.stands)
		if not self.stands then region = nil return end
		if not region then
			local now = Mod.Value("realmTypeBtn")
			region = type(now) == "string" and now:match("^([A-Z]+)%-") or "EU"
			if seg then seg:SetValue(region) else make() end
		end
	end
	function part.Fit(self, w)
		local cols, gap = 3, 8
		local bw, y, tall = floor((w - gap * (cols - 1)) / cols), seg:Fit(w) + gap, 0
		for i, id in ipairs(REALM_TYPES) do
			local col = (i - 1) % cols
			if col == 0 and i > 1 then y, tall = y + tall + gap, 0 end
			T.PlaceOnce(types[id], "TOPLEFT", self, "TOPLEFT", col * (bw + gap), -y)
			tall = max(tall, types[id]:Fit(bw))
		end
		self:SetSize(w, y + tall)
		return y + tall
	end
	return part
end
function MAKERS.button(r, item, page) return item.id == "realmTypeBtn" and realmPicker(r, item, page) or nil end

function Mod.SetRealmTypePickerOpen(want)
	open.realm = want and true or nil
	TP.Sync()
end

-- The two pages of Look and size (UI.Settings.Panel calls it with its makePage(page, advanced)); its check and footer are in UI.Settings.Rows
function Mod.buildWindowPage(makePage)
	local sec = makePage("window", false)
	st.rest, st.secY.window = sec, { sec, 0 }
	open, past = { making = true }, {}
	local p = RowsMod.Page(sec, Mod, "window", MAKERS)
	open.making = nil
	p.onPlace = function(page) st.realmY = page:RowTop("realmTypeBtn") end -- (OpenSettings("realm"))
	p:Sync()
	-- the page opens calm: nothing to undo and nothing unfolded from last time
	sec:HookScript("OnHide", function() open.mix, open.realm, past = nil, nil, {} end)
	RowsMod.Page(makePage("window", true), Mod, "windowAdv")
end

-- What the panel asks for by name. It has every page read its settings again itself (RowsMod.SyncPages), so only the previews are left.
Mod.syncRealmType = moving
function Mod.syncSizes()
	local c = st.controls or {}
	local mini = c["drive.miniSize"] -- (the driving window's size, in Driving)
	if mini and UI.DriveSizeChoice and mini.value ~= UI.DriveSizeChoice() then mini:SetValue(UI.DriveSizeChoice()) end
	if c.sizeChoice and c.sizeChoice.value ~= UI.SizeChoice() then c.sizeChoice:SetValue(UI.SizeChoice()) end
end
function TP.PreviewHost() return pickerHost end -- the Living skins row's previews, or nil before Settings is built
function TP.GlassRow() local p = shown() return p and p.rows.glass end
function TP.GlassSlider() return st.controls and st.controls.glass end

-- [end]

-- a setting of this page was changed somewhere else, or by a click here
local HERE = { look = true, glass = true, colorblind = true, fx = true, particleIntensity = true, reduceMotion = true, winHeight = true, streamHide = true, streamMark = true }
W.Listen("SETTINGS", function(key)
	if not st.panel then return end
	if key == "scale" or key == "miniScale" then Mod.syncSizes()
	elseif key == "fold" then local p = shown("windowAdv") if p then p:Sync() end
	elseif HERE[key] then TP.Sync() end
end)
W.Listen("THEME", function() if st.panel then TP.Sync() end end)
