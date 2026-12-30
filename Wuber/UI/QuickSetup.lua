-- Module: UI.QuickSetup
-- Purpose: "Choose your look" in a few short steps: the look, the theme, a living skin, and how much moves. Each choice shows at once.
-- API: UI.QuickSetup (Open, Close, IsShown, ShouldShow, ApplyMotion), Mod.Data, Mod.Acts
-- Internals: motionNow, finishSetup, buildFrame, makeStep, draw
-- Uses: UI.Kit
-- Later: UI.Settings.ThemePicker (the pictures and their names), FX.Living.Particles (via W.FX.Living)
-- Events: On PLAYER_REGEN_DISABLED; fires SETTINGS, THEME
-- Standalone: yes
-- Test: tests/theme/living_themes_test.lua, tests/v3_look/quick_test.lua
-- From: living-themes
--
local _, W = ...
local Mod = W.Module("UI.QuickSetup", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local T = W.Theme or {}
local Try = T.Try
local UI = W.UI or {}
W.UI = UI
local safeScript = KitMod.safeScript

local QS = {}
UI.QuickSetup = QS

local MOTION_PRESETS = {
	{ value = "full", label = "Full", tip = "Everything moves.", intensity = "medium", reduce = false },
	{ value = "calm", label = "Calm", tip = "A little movement.", intensity = "low", reduce = false },
	{ value = "still", label = "Off", tip = "Nothing moves.", intensity = "off", reduce = true },
}

local qsFrame
local at = 1 -- the step that shows
local plain -- the theme that was on when a living skin was picked here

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

local function pick() return W.Mod("UI.Settings.ThemePicker") end
local function glassWindow() return T.GlassWindow() == true or T.HasArt() == true end -- (this card can come before the window was ever opened)

-- [data]
local function motionNow()
	local d = db()
	if d.reduceMotion == true or d.particleIntensity == "off" then return "still" end
	return d.particleIntensity == "low" and "calm" or "full"
end
-- the theme without a living skin: the one that is on, else the one before the skin, else the first
local function plainTheme(themes)
	local out = themes.choices[1]
	for _, ch in ipairs(themes.choices) do if ch.value == plain then out = ch end end
	for _, ch in ipairs(themes.choices) do if ch.value == themes.value then out = ch end end
	return { value = out.value, label = out.label, sub = out.desc }
end
-- the steps in their order: { id, title, sub, choices, value }; plain: a choice in words over the pictures
function Mod.Data()
	local picker = pick()
	local looks, themes, skins = picker.LookChoices(), picker.ThemeChoices(), picker.SkinChoices()
	for _, list in ipairs({ looks, themes, skins }) do
		for _, ch in ipairs(list.choices) do ch.tip = W.L["Click to preview this look right away."] end
	end
	local motion = {}
	for i, m in ipairs(MOTION_PRESETS) do motion[i] = { value = m.value, label = W.L[m.label], sub = W.L[m.tip] } end
	local steps = {
		{ id = "theme", title = W.L["Theme"], choices = themes.choices, value = themes.value },
		{ id = "skins", title = W.L["Moving looks"], choices = skins.choices, value = skins.value, plain = plainTheme(themes) },
		{ id = "motion", title = W.L["Movement"], choices = motion, value = motionNow(), colorblind = db().colorblind == true },
	}
	-- (the window is glass only after the restart that brings its pictures: until then a look would change little)
	if glassWindow() then table.insert(steps, 1, { id = "looks", title = W.L["Choose your look"], choices = looks.choices, value = looks.value }) end
	steps[1].sub = W.L["Pick a style and how much motion you like."]
	return { steps = steps }
end

-- [acts]
function QS.ApplyMotion(preset)
	local d = db()
	local chosen = MOTION_PRESETS[1]
	for i = 1, #MOTION_PRESETS do
		if MOTION_PRESETS[i].value == preset then
			chosen = MOTION_PRESETS[i]
			break
		end
	end
	d.particleIntensity = chosen.intensity
	d.reduceMotion = chosen.reduce
	if W.Fire then
		W.Fire("SETTINGS", "particleIntensity")
		W.Fire("SETTINGS", "reduceMotion")
	end
	local fx = W.FX
	local parts = (type(fx) == "table" and type(fx.Particles) == "table" and fx.Particles)
		or (type(fx) == "table" and type(fx.Living) == "table" and type(fx.Living.Particles) == "table" and fx.Living.Particles)
		or nil
	if parts and type(parts.SetIntensity) == "function" then
		pcall(parts.SetIntensity, chosen.intensity)
	end
	return chosen.value
end

local function finishSetup(skip)
	db().quickSetupDone = true
	QS.Close()
	if not skip then UI.Toast(W.L["Look saved. Change it anytime in Settings."], "info") end
	W.Fire("SETTINGS", "quickSetupDone")
end
Mod.Acts = {
	looks = function(a) T.SetLook(a.value) end,
	theme = function(a) T.SetTheme(a.value) end,
	skins = function(a)
		local now = T.ThemeId()
		for _, id in ipairs(T.THEME_ORDER) do if id == now then plain = id end end
		T.SetTheme(a.value)
	end,
	motion = function(a) QS.ApplyMotion(a.value) end,
	colorblind = function(a)
		db().colorblind = a.on and true or false
		W.Fire("SETTINGS", "colorblind")
		T.ApplyTheme(T.ThemeId(), true)
	end,
	next = function(a)
		if at >= a.steps then return finishSetup(false) end
		at = at + 1
	end,
	back = function() at = math.max(1, at - 1) end,
	skip = function() finishSetup(true) end,
}
-- every act answers true
for name, fn in pairs(Mod.Acts) do
	Mod.Acts[name] = function(a) return fn(a) ~= false end
end

-- [draw]
local FRAME_W, PAD, TOP, FOOT, MAIN = 408, 16, 68, 84, 44
local INNER = FRAME_W - PAD * 2
local LOW = -300 -- the card stands on this line under the middle of the screen, so its buttons stay where they are from step to step

local draw
local function act(name, arg)
	UI.Act(Mod, name, arg)
	if qsFrame and qsFrame:IsShown() then draw() end
end

local function rowPaint(b)
	b.bg:SetColor(T.Look(b.on and "picked.fill" or b.hover and "raised.fill" or "plain.fill"), T.Look(b.on and "picked.alpha" or b.hover and "raised.alpha" or "plain.alpha"))
	b.ring:SetShown(b.on == true)
end
-- a choice in words: its name and what it means. row:Say(choice) -> its height
-- (the box of a line of words has its spare room under them: with more air over the box than under it the words stand in the middle)
local OVER, BETWEEN, BELOW = 16, 1, 8
local function wordRow(parent, onPick)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	b.bg = T.Rounded(b, "card", nil, "BACKGROUND", 0)
	b.ring = T.Edge(b, "accent", nil, "OVERLAY", 1, 2)
	b.label = T.Para(b, "body", "white", INNER - 32, "bold")
	b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 16, -OVER)
	b.sub = T.Para(b, "sub", "muted", INNER - 32, "regular")
	function b.Say(self, ch)
		self.value = ch.value
		local h = OVER + self.label:SetPara(ch.label)
		self.sub:SetPoint("TOPLEFT", self, "TOPLEFT", 16, -(h + BETWEEN))
		h = math.ceil(h + BETWEEN + self.sub:SetPara(ch.sub) + BELOW)
		self:SetSize(INNER, h)
		return h
	end
	safeScript(b, "OnEnter", function(self) self.hover = true rowPaint(self) end)
	safeScript(b, "OnLeave", function(self) self.hover = nil rowPaint(self) end)
	safeScript(b, "OnClick", function(self) onPick(self.value) end)
	T.Press(b, { fill = b.bg })
	return b
end
-- how much moves: one row for each
local function motionStep(f, box, step)
	f.motionButtons = {}
	local y = 0
	for i, mp in ipairs(step.choices) do
		local b = wordRow(box, function(v) act("motion", { value = v }) end)
		b:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -y)
		y = y + b:Say(mp) + 8
		f.motionButtons[i] = b
	end
	local words = T.Para(box, "body", "white", INNER - 64, "bold")
	words:SetPoint("TOPLEFT", box, "TOPLEFT", 16, -(y + 14))
	local h = words:SetPara(W.L["Colourblind colours"])
	local sub = T.Para(box, "sub", "muted", INNER - 80, "regular")
	sub:SetPoint("TOPLEFT", box, "TOPLEFT", 16, -(y + 14 + h + BETWEEN))
	h = h + BETWEEN + sub:SetPara(W.L["Stronger contrast and clear colour pairs."])
	f.cbBtn = T.Toggle(box, false, function(on) act("colorblind", { on = on }) end)
	f.cbBtn:SetPoint("RIGHT", box, "TOPRIGHT", -12, -(y + 10 + h / 2))
	T.Tip(f.cbBtn, W.L["Colourblind colours"], W.L["Switches to clearer high-contrast colours."])
	function box.Sync(_, step)
		for _, b in ipairs(f.motionButtons) do
			b.on = b.value == step.value
			rowPaint(b)
		end
		if f.cbBtn.on ~= step.colorblind then f.cbBtn:SetOn(step.colorblind) end
	end
	function box.Fit() return math.ceil(y + 14 + h + 6) end
	T.OnTheme(box, function() for _, b in ipairs(f.motionButtons) do rowPaint(b) end end)
end

-- the living skins under the plain theme: with none picked the theme is what is on, and a click on it takes a skin off again
local function skinStep(f, box, grid)
	local row = wordRow(box, function(v) act("skins", { value = v }) end)
	row:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
	f.plainBtn, f.skinButtons, box.cells, box.byId = row, grid.cells, grid.cells, grid.byId
	local top = 0
	function box.Sync(_, step)
		top = row:Say(step.plain) + 8
		row.on = step.value == step.plain.value
		rowPaint(row)
		grid:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -top)
		grid:Sync(step)
	end
	function box.Fit(self, w)
		local h = top + grid:Fit(w)
		self:SetHeight(h)
		return h
	end
	T.OnTheme(box, function() rowPaint(row) end)
end

local function makeStep(f, step)
	local box
	if step.id == "motion" then
		box = CreateFrame("Frame", nil, f.card)
		motionStep(f, box, step)
	else
		local skins = step.id == "skins"
		local host = skins and CreateFrame("Frame", nil, f.card)
		box = pick().Grid(host or f.card, { scene = step.id == "looks", columns = step.id == "looks" and { 2, 2 } or { 3, 3 }, pick = function(v) act(step.id, { value = v }) end,
			made = function(b)
				if skins then b.skinId = b.value pick().Material(b) end
			end })
		if host then
			skinStep(f, host, box)
			box = host
		end
	end
	box:SetPoint("TOPLEFT", f.card, "TOPLEFT", PAD, -TOP)
	box:SetSize(INNER, 1)
	return box
end

function draw()
	local f, steps = qsFrame, Mod.Data().steps
	at = math.min(at, #steps)
	local step = steps[at]
	for id, box in pairs(f.steps) do if id ~= step.id then box:Hide() end end
	local box = f.steps[step.id]
	if not box then
		box = makeStep(f, step)
		f.steps[step.id] = box
	end
	box:Sync(step)
	local h = TOP + box:Fit(INNER) + FOOT
	f:SetHeight(h)
	box:Show()
	f.title:SetText(step.title)
	f.sub:SetText(step.sub or "")
	f.title:SetPoint("TOPLEFT", f.card, "TOPLEFT", PAD + 42, step.sub and -14 or -22) -- (alone it stands beside the middle of the crest)
	for i, dot in ipairs(f.dots) do
		dot:SetShown(i <= #steps)
		dot:SetPoint("BOTTOMLEFT", f.card, "BOTTOMLEFT", FRAME_W / 2 - (#steps * 14 - 8) / 2 + (i - 1) * 14, 14 + MAIN + 10) -- (as far from the buttons as from what stands over them)
		dot:SetVertexColor(T.RGB(i == at and "accent" or "off", i == at and 1 or 0.5))
	end
	f.backBtn:SetShown(at > 1)
	f.doneBtn:SetLabel(at == #steps and W.L["Looks good"] or W.L["Next"])
	f.stepCount = #steps
end

local function buildFrame()
	if qsFrame then return qsFrame end
	local f = CreateFrame("Frame", "WuberQuickSetupFrame", UIParent)
	f:SetSize(FRAME_W, 500)
	f:SetPoint("BOTTOM", UIParent, "CENTER", 0, LOW)
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(120)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:Hide()
	local card = T.Card(f, nil, nil, { kind = "float" })
	card:SetAllPoints(f)
	-- (a floating card lets a little of what is behind it through, and here a whole page of words is behind it: this one does not)
	local function solid()
		local fill, low = T.Look("float.fill"), T.Look("float.low")
		if low then card.bg:Fade(fill, low, 1, 1) else card.bg:SetColor(fill, 1) end
	end
	solid()
	T.OnTheme(card, solid)
	f.card, f.steps = card, {}

	-- the crest as it is: never tinted
	f.logo = T.Tex(card, "crest", "ARTWORK", 1)
	f.logo:SetSize(32, 32)
	f.logo:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -16)
	f.title = T.Text(card, "heading", "white", "LEFT", "bold")
	f.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + 42, -16)
	f.title:SetWidth(INNER - 90)
	f.sub = T.Text(card, "sub", "muted", "LEFT", "regular")
	f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
	f.sub:SetWidth(INNER - 90)
	Try(f.sub, "SetWordWrap", true)

	local function button(words, style, w, name, tip)
		local b = T.Pill(card, words, style, w, MAIN)
		safeScript(b, "OnClick", function() act(name, { steps = f.stepCount }) end)
		T.Tip(b, function(self) return self.label:GetText() end, tip)
		return b
	end
	f.closeBtn = T.RoundButton(card, "close", 32, "card") -- (the window's own)
	f.closeBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -16)
	safeScript(f.closeBtn, "OnClick", function() act("skip") end)
	T.Tip(f.closeBtn, W.L["Close"], W.L["Close setup and keep your current look."])
	f.skipBtn = button(W.L["Skip"], "ghost", 84, "skip", W.L["Keep the current look. Change it anytime in Settings."])
	f.skipBtn:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", PAD, 14)
	f.doneBtn = button(W.L["Looks good"], "primary", 140, "next")
	f.doneBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -PAD, 14)
	f.backBtn = button(W.L["Back"], "dark", 84, "back")
	f.backBtn:SetPoint("RIGHT", f.doneBtn, "LEFT", -8, 0)
	-- the card is as wide as its three buttons side by side, in a language with long words too
	local function wide(b, words, w) return math.max(w, math.ceil(T.FitWidth(b.label, words)) + MAIN) end -- (as a pill grows)
	local last = math.max(wide(f.doneBtn, W.L["Looks good"], 140), wide(f.doneBtn, W.L["Next"], 140))
	INNER = math.max(INNER, wide(f.skipBtn, W.L["Skip"], 84) + wide(f.backBtn, W.L["Back"], 84) + last + 20)
	FRAME_W = INNER + PAD * 2
	f:SetWidth(FRAME_W)
	f.title:SetWidth(INNER - 90)
	f.sub:SetWidth(INNER - 90)
	f.dots = {}
	for i = 1, 4 do f.dots[i] = T.Circle(card, 6, "off", "ARTWORK") end
	T.OnTheme(f, function() if f:IsShown() then draw() end end)

	local known = false
	for _, name in ipairs(UISpecialFrames or {}) do known = known or name == "WuberQuickSetupFrame" end
	if type(UISpecialFrames) == "table" and not known and not W.GamepadUI() then UISpecialFrames[#UISpecialFrames + 1] = "WuberQuickSetupFrame" end
	qsFrame = f
	return f
end
-- [end]

function QS.ShouldShow()
	local d = db()
	if d.quickSetupDone == true then return false end
	if inCombat() then return false end
	if type(UI.InCinematic) == "function" then
		local ok, cin = pcall(UI.InCinematic)
		if ok and cin == true then return false end
	end
	return true
end

-- QS.Open(step) -> true, or false (a fight, or the file with the pictures is missing). step: where it begins ("looks", "theme", "skins", "motion")
function QS.Open(step)
	if inCombat() or type((pick() or {}).Grid) ~= "function" then return false end
	local f = buildFrame()
	at = 1
	for i, s in ipairs(step and Mod.Data().steps or {}) do if s.id == step then at = i end end
	f:Show()
	draw()
	return true
end

function QS.Close(markDone)
	if markDone then db().quickSetupDone = true end
	if qsFrame then qsFrame:Hide() end
end

function QS.IsShown()
	return qsFrame ~= nil and qsFrame:IsShown() == true
end

W.On("PLAYER_REGEN_DISABLED", function()
	if qsFrame and qsFrame:IsShown() then qsFrame:Hide() end
end)

-- Skins are opt-in: nothing opens this card by itself. It opens from "/wuber theme setup" (QS.Open).

Mod.MOTION_PRESETS = MOTION_PRESETS
