-- Module: Theme.Widgets
-- Purpose: pills, chips, badges, round buttons, tooltips (T.Tip, on the WuberTip card), toggles, sliders, segmented controls, bars,
--   glows, crowns, tier colours.
--   (3.0.0) A button can be given as data (b:Offer, b:SetOff, b:Say: T.TakesOffers), every part answers how tall it is at a
--   width (part:Fit), and T.MayMove says whether anything may move now.
-- API: T.PILL_STYLES, T.Press, T.PressDown, T.PressUp, T.TakesOffers, T.Pill, T.MainButton, T.MAIN, T.Chip, T.Badge, T.Legend, T.TipArea, T.RoundButton, T.TipShow, T.TipHide, T.TipOwner, T.TipHook, T.Tip, T.RefreshTip, T.SolidTip, T.Toggle, T.Slider,
--   T.Segmented, T.Bar, T.OuterGlow, T.EdgeGlow, T.StateGlow, T.FxLevel, T.MayMove, T.FxFrame, T.Crown, T.DriverBadge, T.BadgeTexture, T.SetBadgeIcon, T.TIER,
--   T.PIONEER, T.PioneerLook, T.PioneerTip, T.PioneerLabel, T.PioneerBadge, T.ShowPioneer, T.TIP_W, T.NoGlow
-- Internals: pillText, glassStyle, pillShine, pillShape, track, Mod.TIP (the tip card's numbers); Mod.Moved, Mod.Near, Mod.Stuck, Mod.Longest, Mod.LinesIn, Mod.Small,
--   Mod.SmallOwn, Mod.OwnFit, Mod.Corners, Mod.Most, Mod.InPlace, Mod.Relay, Mod.Tell (measuring and drawing, for Theme.Forms)
-- Uses: Theme.Tokens
-- Later: UI.Kit (UI.Act), UI.Toasts (UI.Toast), Theme.Forms (T.ParaLines), Theme.Stack (T.TextHeight, Column:Layout): all at run time
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/theme/widgets_test.lua
-- From: Theme.lua 1038-1277; Theme.lua 1323-1615 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("Theme.Widgets", { "Theme.Tokens" })
local TokensMod = W.Mod("Theme.Tokens")
local hex = TokensMod.hex

local T = W.Theme
local Try = T.Try

---------------------------------------------------------------------------
-- Pill buttons
---------------------------------------------------------------------------
-- T.Pill(parent, text, style, w, h): (Design 1) three kinds of button: "primary" the one main button of a
-- screen (gold, ink words), "dark" the second button (tinted, white words), "ghost" a link (no fill, the colour of links);
-- "danger" takes something away (red words). The look table has their colours. "violet" is no kind of button: it is the look of a
-- chosen option or a state that is on (violet fill, ink words; on glass the look's "picked" card, a tint with a violet edge); no action asks for it. Over T.CORNER.round (32) high a pill is a rounded
-- rectangle, else fully round (T.PillFill); no glow on hover (b.glow draws nothing). The button's own OnEnter/OnLeave/OnMouseDown/OnMouseUp draw
-- the hover and press looks: add your own with HookScript, and set OnClick as usual.
-- b:SetLabel(text), b:SetStyle(style), b:SetActive(bool) (an inactive pill looks quiet and
-- does not click), b.label, b.fill.

-- a token's colour a little lighter (by) or see-through (alpha), as a colour table
local function shade(name, by, alpha)
	local c = T.C[name]
	return { math.max(0, math.min(1, c[1] + by)), math.max(0, math.min(1, c[2] + by)), math.max(0, math.min(1, c[3] + by)), alpha or c[4] or 1 }
end

local function nothing() end

---------------------------------------------------------------------------
-- T.Press: every press answers at once (Design 1, item 6)
---------------------------------------------------------------------------
-- T.Press(frame, opts): the one press look and the one soft click of every control. Mouse down: the pressed fill
-- AT ONCE and one W.Sound("click"); mouse up, leaving or hiding: back to the resting (or hover) fill, eased over about
-- 0.16 s (T.Tween). Nothing is scaled. An inactive or disabled control (frame.inactive, frame.disabled, a disabled
-- Button, opts.inactive(frame)) is silent and unchanged. opts:
--   fill     what to paint: a slice or pill fill (SetColor) or a texture (SetVertexColor), or function(frame) giving
--            it; none: only the sound
--   rest     where it goes back to (a token, a colour table, or function(frame)); left out: the colour it had when
--            the mouse went down, which is what a screen wants (its own hover and state colours stay its own)
--   hover    with rest: the colour to go back to while the mouse is still over it
--   pressed  the pressed colour; by default card colours go to "raised", "raised"/"hover" to "line", gold to
--            "goldPress", violet and other bright fills a little darker, other dark fills a step lighter
--   paint    function(frame, pressed) for a control that paints itself (frame.wuberPressed is set meanwhile)
--   quiet    true: no sound
-- It hooks OnMouseDown, OnMouseUp, OnEnter, OnLeave and OnHide (HookScript: existing scripts stay), so call it AFTER
-- any SetScript of those on the frame, once, where the control is built; calling it again only changes opts.
-- Never call it on a secure button. A T.Pill has it built in.
local PRESSED = { card = "raised", panel = "raised", black = "raised", raised = "line", hover = "line",
	gold = "goldPress", goldLight = "goldPress" }
local function nearColour(c, name)
	local t = T.C[name]
	return math.abs(c[1] - t[1]) < 0.012 and math.abs(c[2] - t[2]) < 0.012 and math.abs(c[3] - t[3]) < 0.012
end
-- the pressed look of a resting colour (a token or a colour table)
local function pressedOf(rest)
	if type(rest) == "string" then
		if PRESSED[rest] then return PRESSED[rest] end
		if rest == "accent" or rest == "glow" or rest == "magenta" then return shade("accent", -0.08) end
		if rest == "line" then return shade("line", 0.06) end
		if not T.C[rest] then return "raised" end
		rest = T.C[rest]
	end
	if type(rest) ~= "table" then return "raised" end
	local r, g, b, a = rest[1] or 1, rest[2] or 1, rest[3] or 1, rest[4] or 1
	local c = { r, g, b, a }
	if a < 0.05 then return "raised" end -- nothing drawn at rest: the card2 fill
	if a < 0.9 then return { r, g, b, math.min(1, a + 0.14) } end -- a see-through fill: more of it
	if nearColour(c, "raised") then return "line" end
	if nearColour(c, "card") or nearColour(c, "panel") then return "raised" end
	if nearColour(c, "gold") or nearColour(c, "goldLight") then return "goldPress" end
	-- a dark fill a step lighter, a bright one (violet, white) a little darker
	local by = (0.3 * r + 0.59 * g + 0.11 * b) < 0.4 and 0.06 or -0.08
	return { math.max(0, math.min(1, r + by)), math.max(0, math.min(1, g + by)), math.max(0, math.min(1, b + by)), a }
end
local function pressValue(v, frame)
	if type(v) == "function" then
		local ok, res = pcall(v, frame)
		return ok and res or nil
	end
	return v
end
-- the colour a fill is drawn in now, as a table
local pressShown
function pressShown(fill)
	local tex = fill
	if type(fill.parts) == "table" then
		local _, part = next(fill.parts)
		tex = part
		if not tex and type(fill.rect) == "table" then return pressShown(fill.rect) end
	end
	if type(tex) ~= "table" or type(tex.GetVertexColor) ~= "function" then return nil end
	local r, g, b, a = tex:GetVertexColor()
	if type(r) ~= "number" then return nil end
	return { r, g or r, b or r, a or 1 }
end
-- paints the fill and remembers what was painted, so a release can tell when the screen painted it meanwhile
local function pressFill(fill, c)
	if type(fill.SetColor) == "function" then
		fill:SetColor(c)
	else
		fill:SetVertexColor(T.RGB(c))
	end
	fill.wuberPressColour = pressShown(fill)
end
local function pressOurs(fill)
	local c, now = fill.wuberPressColour, pressShown(fill)
	if not (c and now) then return false end
	for i = 1, 4 do
		if math.abs(c[i] - now[i]) > 0.004 then return false end
	end
	return true
end
local function pressPaint(frame, pressed)
	local o = frame.wuberPress
	if type(o) ~= "table" then return end
	if type(o.paint) == "function" then
		pcall(o.paint, frame, pressed)
		return
	end
	local fill = pressValue(o.fill, frame)
	if type(fill) ~= "table" then return end
	if pressed then
		-- where it goes back to: opts.rest / opts.hover, else the colour it had when the mouse went down (a release
		-- that was still easing back: the colour that one was going to)
		local back = fill.wuberPressBack
		T.Tween(fill, 1, 1, nothing)
		fill.wuberPressBack = nil
		frame.wuberPressFill = fill
		frame.wuberPressFrom = (back and pressOurs(fill) and back) or pressShown(fill) or "card"
		pressFill(fill, pressValue(o.pressed, frame) or pressedOf(pressValue(o.rest, frame) or frame.wuberPressFrom))
		return
	end
	fill = frame.wuberPressFill or fill
	if not pressOurs(fill) then return end -- the screen repainted it while it was down: its colour stands
	local from, kept = fill.wuberPressColour, frame.wuberPressFrom
	local function back()
		return (frame.wuberOver and pressValue(o.hover, frame)) or pressValue(o.rest, frame) or kept or "card"
	end
	fill.wuberPressBack = back()
	T.Tween(fill, 0, 1, function(f, v)
		-- the screen painted the fill itself meanwhile (a new state, the mouse left): its colour stands
		if not pressOurs(f) then
			f.wuberPressBack = nil
			error("repainted", 0)
		end
		local to = back()
		if v >= 1 then
			f.wuberPressBack = nil
			pressFill(f, to)
			return
		end
		local tr, tg, tb, ta = T.RGB(to)
		pressFill(f, { from[1] + (tr - from[1]) * v, from[2] + (tg - from[2]) * v, from[3] + (tb - from[3]) * v, from[4] + (ta - from[4]) * v })
	end)
end
local function pressOff(frame)
	if frame.inactive or frame.disabled then return true end
	local o = frame.wuberPress
	if type(o) == "table" and type(o.inactive) == "function" then
		local ok, off = pcall(o.inactive, frame)
		if ok and off then return true end
	end
	if type(frame.IsEnabled) == "function" then
		local ok, on = pcall(frame.IsEnabled, frame)
		if ok and on == false then return true end
	end
	return false
end
-- (a press that is already down does nothing more: a frame that passes its mouse down on may call both the
-- script and T.PressDown, and the player still hears one click)
local function pressDown(frame)
	local o = frame.wuberPress
	if type(o) ~= "table" or frame.wuberPressed or pressOff(frame) then return end
	frame.wuberPressed = true
	pressPaint(frame, true)
	if not o.quiet then W.Sound("click") end
end
local function pressUp(frame)
	if not frame.wuberPressed then return end
	frame.wuberPressed = nil
	pressPaint(frame, false)
end
-- T.PressDown(frame), T.PressUp(frame): the press of a control that has T.Press, for a frame lying over it that
-- passes its own mouse down and up on (a badge on a card). Safe on anything; never twice for one press.
function T.PressDown(frame)
	if type(frame) == "table" then pcall(pressDown, frame) end
end
function T.PressUp(frame)
	if type(frame) == "table" then pcall(pressUp, frame) end
end
function T.Press(frame, opts)
	if type(frame) ~= "table" or type(frame.HookScript) ~= "function" then return frame end
	if frame.wuberPressOwn then return frame end -- a T.Pill: its own scripts press and click already
	local had = frame.wuberPress
	if had and type(opts) ~= "table" then return frame end -- called again with nothing new: keep its fill
	frame.wuberPress = type(opts) == "table" and opts or {}
	if had then return frame end
	Try(frame, "HookScript", "OnMouseDown", function(self) pcall(pressDown, self) end)
	Try(frame, "HookScript", "OnMouseUp", function(self) pcall(pressUp, self) end)
	Try(frame, "HookScript", "OnEnter", function(self) self.wuberOver = true end)
	Try(frame, "HookScript", "OnLeave", function(self)
		self.wuberOver = nil
		pcall(pressUp, self)
	end)
	Try(frame, "HookScript", "OnHide", function(self)
		self.wuberOver = nil
		pcall(pressUp, self)
	end)
	return frame
end
-- The styles, read from the look table at each paint (T.Look): { bg, hover, press, text, radius, border }. A shade comes as
-- numbers of the theme of that moment, so nobody keeps one.
-- "violet": what is chosen or on (never an action): the one violet with ink words (white on violet is 2.8 to 1)
local STYLE_PART = { bg = "fill", hover = "hover", press = "press", text = "text", radius = "radius", border = "border" }
local OFF_PART = { bg = "fill", hover = "fill", press = "fill", text = "text" } -- S12: readable when disabled
-- The second button and an off one let the glass through, but are solid until the window is glass (T.GlassWindow): on the older
-- pages a glow may lie under them.
local SOLID = { dark = true }
local STYLES = {}
-- On glass a chosen pill is the look's "picked" card (a tint of the glass with a violet edge), and the main button is bright gold in a
-- light theme too. nil: the look's own value for that style.
local DAY = { bg = "primary.day", hover = "primary.dayHover", press = "primary.dayPress", text = "primary.dayText" }
local PICKED, picked = { bg = 0, hover = 0.12, press = 0.22 }, { bg = {}, hover = {}, press = {} }
local function glassStyle(name, field)
	if name == "primary" then return DAY[field] and T.IsLight() and T.Look(DAY[field]) or nil end
	if name ~= "violet" then return nil end
	if field == "text" then return "white" elseif field == "border" then return T.Look("picked.border") end
	local c = picked[field]
	if not c then return nil end
	c[1], c[2], c[3] = T.RGB(T.Look("picked.fill"))
	c[4] = math.min(1, T.Look("picked.alpha") + PICKED[field])
	return c
end
for _, name in ipairs({ "primary", "dark", "ghost", "danger", "violet", "off" }) do
	local names, solid = {}, SOLID[name] and { bg = {}, hover = {}, press = {} } or {}
	for field, part in pairs(name == "off" and OFF_PART or STYLE_PART) do names[field] = name .. "." .. part end
	STYLES[name] = setmetatable({}, { __index = function(_, field)
		local glass = T.GlassWindow() and glassStyle(name, field)
		if glass then return glass end
		-- the look's off words read over snow, so they are nearly as bright as words that are on: on a solid page the quieter ones
		if name == "off" and not T.GlassWindow() then
			if field == "text" then return "offText" elseif OFF_PART[field] then return T.Look("off.solid") end
		end
		local c, own = names[field] and T.Look(names[field]), solid[field]
		if not own or type(c) ~= "table" or T.GlassWindow() then return c end
		own[1], own[2], own[3], own[4] = c[1], c[2], c[3], 1
		return own
	end })
end
T.PILL_STYLES = STYLES

-- (Design 1) what a glow that is no longer drawn leaves behind: an object with a slice's and a texture's
-- methods (SetColor, SetAlpha, SetShown, Show, Hide, SetVertexColor, ...) that makes no texture; any
-- other method a caller uses is there too and does nothing.
local NoGlow = { __index = function() return nothing end }
local function noGlow() return setmetatable({ parts = {}, nothing = true }, NoGlow) end
-- T.NoGlow(): the bare no-op glow the UI files hand-place (takes every call, does nothing, holds no fields)
local NoOpGlow = { __index = function() return function() end end }
T.NoGlow = function() return setmetatable({}, NoOpGlow) end

---------------------------------------------------------------------------
-- (3.0.0) The one measuring rule for the parts of this file: part:Fit(width) -> height
---------------------------------------------------------------------------

local function near(a, b) return a ~= nil and b ~= nil and math.abs(a - b) < 0.5 end

-- moved(m, part, ...): m keeps what the part was last measured or drawn with. True when one of these is another one now, or
-- the size it is drawn at, its font or the look is; so a part nothing happened to is not measured again.
local looks = {}
local function put(m, k, v)
	if m[k] == v then return false end
	m[k] = v
	return true
end
local function moved(m, part, ...)
	if not looks.n then
		looks.n = 0
		T.OnTheme(looks, function(self) self.n = self.n + 1 end)
	end
	local other = put(m, "scale", Try(part, "GetEffectiveScale"))
	other = put(m, "epoch", T.textEpoch) or other
	other = put(m, "look", looks.n) or other
	for i = 1, select("#", ...) do other = put(m, i, (select(i, ...))) or other end
	return other
end

-- in a fight the game lets nobody size, show or hide a protected frame
local function stuck(f) return W.InCombat() and Try(f, "IsProtected") == true end

local CJK = "[\227-\233\239]" -- Chinese and Japanese: written without spaces, a line may end after any character
-- the room the longest word needs. room: only a word that may not fit in there is asked about (none: 0); a letter is never wider
-- than 1.25 of the size it is drawn at, so a short word needs no asking.
local function longest(fs, words, room)
	if words:find(CJK) then return 3 * T.DrawnSize(fs.wuberBase) end
	local far, short = 0, room and room / (1.25 * T.DrawnSize(fs.wuberBase)) or 0
	for word in words:gmatch("%S+") do
		if #word > short then far = math.max(far, T.FitWidth(fs, word)) end
	end
	return far
end
-- how many lines the words take in room at the label's own size, most at most
local function linesIn(fs, words, room, most)
	if words == "" then return 1 end
	local whole = T.FitWidth(fs, words) -- (with the fit rule's margin)
	if whole / T.FIT.margin <= room then return 1 end
	-- the font table counts the lines; a font it does not know (Russian, Korean) is wider or narrower than it says by this much
	local table_ = T.MeasureText(words, fs.wuberBase, fs.wuberWeight)
	local slack = table_ > 0 and math.max(T.FIT.margin, whole / table_) or T.FIT.margin
	return math.min(most or 99, math.max(2, T.ParaLines(words, fs.wuberBase, fs.wuberWeight, room, slack)))
end

-- a part that keeps its own size whatever the room (a round button, a switch)
local function ownFit(part) return tonumber(part:GetHeight()) or 0 end

-- A small part is as wide as its words (a chip, a badge, a tag). It keeps that width where there is room; where there is not
-- its words wrap and it grows. smallOwn: its words were set, this is the width they ask for. part.sideW: the room beside
-- the words, part.ownH: its height with one line.
local function smallOwn(part, width)
	part.ownW = width
	if part.narrow then
		part.narrow = nil
		part.label:SetWordWrap(false)
		part.label:SetWidth(0)
		part:SetHeight(part.ownH)
		part.fill:SetHeight(part.ownH)
	end
	part:SetWidth(width)
end
local function smallNeed(part) return part.ownW end
local function smallMin(part)
	return math.min(part.ownW, math.ceil(longest(part.label, part.label.wuberText or "") + part.sideW))
end
local function smallFit(part, width)
	if width >= part.ownW then
		if part.narrow then smallOwn(part, part.ownW) end
		return part.ownH
	end
	local fs, words = part.label, part.label.wuberText or ""
	if moved(part.small, part, width, words) or part.narrow ~= width then
		part.narrow = width
		local room = math.max(1, width - part.sideW)
		fs:SetWordWrap(true)
		fs:SetWidth(room)
		local h = math.max(part.ownH, math.ceil(T.TextHeight(fs, linesIn(fs, words, room)) + 6))
		part:SetSize(width, h)
		part.fill:SetHeight(h)
	end
	return tonumber(part:GetHeight()) or part.ownH
end
local function small(part, sideW, h)
	part.small, part.sideW, part.ownH, part.ownW = {}, sideW, h, part.ownW or sideW
	part.Fit, part.flowNeed, part.flowMin = smallFit, smallNeed, smallMin
	return part
end

-- relay(part): it asks for another size between two redraws of its page (b:Say), so all it stands in is laid out once more: the
-- columns around it (part.wuberIn, Theme.Stack), up to the T.ItemRow or the T.List that places it (part.wuberOn: it has Again).
local function relay(part)
	while part do
		if part.wuberOn then return part.wuberOn:Again(part) end
		local at = part.wuberIn
		if at and at.Layout then
			at:Layout()
			at = at.holder or at:GetParent() -- (the card it fills may stand in another column, or be a row of a list)
		end
		part = at
	end
end

-- the most that measure(fs, words, ...) answers for the words on a button and for all it may show in their place: its own, the
-- question, what it says. So it has its size from the start, and the second click finds it where the first one did.
local function most(b, measure, ...)
	local fs, a = b.label, b.wuberOffer
	local n = measure(fs, fs.wuberText or "", ...)
	if not a then return n end
	if a.label then n = math.max(n, measure(fs, a.label, ...)) end
	if a.sure then n = math.max(n, measure(fs, a.sure, ...)) end
	if a.say then n = math.max(n, measure(fs, a.say, ...)) end
	return n
end
local function inPlace(b) -- (what most() looked at, for moved)
	local a = b.wuberOffer
	if a then return a.label, a.sure, a.say end
end

---------------------------------------------------------------------------
-- (3.0.0) A button as data: Offer, SetOff, Say
---------------------------------------------------------------------------
-- T.TakesOffers(button[, how]) -> button. Every T.Pill, T.MainButton, T.RoundButton, T.ListButton and T.Toggle has these;
-- a screen calls it for a button of its own (a pin on a map: its label is then the tooltip's first line).
--   b:Offer(offer, mod)   shows the offer; nil hides the button. offer: { label, foot (a small line under it), act, arg, off
--       (why it can't be used now), tip (words, or a function asked under the mouse), sure (below), icon (a pill's: a small
--       picture before its words, b:SetSign) }; also tipTitle (the
--       tooltip's first line, else the label) and style (a pill's). A click runs UI.Act(mod, act, arg) with what was drawn: act
--       and arg are copied here, so a table that is filled again for the next redraw never changes what a click means, and a
--       click that began on another act does nothing. Without act the click is someone else's (UI.Slot) and is left alone.
--       Nothing of the offer before stays: without a style it has the one its screen gave it, without a tip the tooltip it had
--       before any offer (T.Tip).
--   b:SetOff(why)         looks off; a click still arrives and says why. nil: on again. b.inactive is true or false with it.
--   b:Say(words, upto, icon)  other words for upto seconds (2), or "fight": until the fight ends (icon: "check" for a "Saved"). Then its own words again,
--       also when b:SetLabel or b:Offer gave it new ones meanwhile. In a column, a list or a T.ItemRow it gets the room for them.
--   offer.sure = words    the first click shows them for 4 seconds and only a second one acts, 0.4 s later at the soonest: a double
--                         click is no answer. Never on a slot's button.
-- One button has one offer. What a right click did on the older pages ("Set goal" also cleared the goal) is a button of its own: nobody
-- finds a right click, and nobody is told of it.
-- A button without words (a switch, a cross) shows what it says and asks in its tooltip, or in a toast when the mouse isn't on it.
-- how: { words = function(b, words, foot, icon), off = function(b, off), run = function(b, act) -> ok }: how this kind of button
--   shows its words, shows that it is off, and runs its act. All may be left out.
local SURE_FOR, SURE_AFTER, SAY_FOR = 4, 0.4, 2
local Offers = {}

local function sameFlat(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if b[k] ~= v then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end
local function copyFlat(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = v end
	return c
end

local function tell(words)
	local U = W.UI
	if type(words) == "string" and words ~= "" and type(U) == "table" and type(U.Toast) == "function" then U.Toast(words) end
end

-- what it shows in place of its own words now: what it says, or the question
local function instead(a) return a.say or (a.armed and a.sure) or nil end

-- the tooltip: the offer's, else the one the button had before any offer (a.tipWas); and why it is off
local function ask(v, b)
	if type(v) == "function" then return v(b) end
	return v
end
local function offerTitle(b)
	local a = b.wuberOffer
	local other = not a.how.words and instead(a)
	if other then return other end
	if a.tip == nil and a.tipTitle == nil and type(a.why) ~= "string" then
		if a.tipWas then return ask(a.tipWas.title, b) end
		if a.how.words then return nil end -- (its words are on it already)
	end
	return a.tipTitle or a.label
end
local function offerTip(b)
	local a = b.wuberOffer
	local tip = ask(a.tip, b)
	if tip == nil and a.tipWas then tip = ask(a.tipWas.text, b) end
	if type(a.why) ~= "string" then return tip end
	local lines = { { a.why, "white" } }
	if type(tip) == "table" then
		for _, line in ipairs(tip) do lines[#lines + 1] = line end
	elseif tip then
		lines[2] = tip
	end
	return lines
end
-- (again whenever somebody gave the button another one meanwhile)
local function takeTip(b, a)
	local was = b.wuberTip
	if was ~= nil and was == a.ownTip then return end
	a.tipWas = was
	T.Tip(b, offerTitle, offerTip, was and was.anchor)
	a.ownTip = b.wuberTip
end
-- the tooltip under the mouse follows what the button says now
local function tipAgain(b, a)
	if not moved(a.tipSeen, b, a.label, a.tipTitle, a.tip, a.why, instead(a)) or not b.wuberTipShown then return end
	if offerTitle(b) then T.RefreshTip(b) else T.TipHide(b) end
end

local function showWords(b, a)
	local other = instead(a)
	if a.how.words then
		local sign = a.icon
		if other then sign = a.say and a.sayIcon or nil end
		return a.how.words(b, other or a.label or "", a.foot or "", sign)
	end
	tipAgain(b, a)
	if other and other ~= a.aside and not b.wuberTipShown then tell(other) end
	a.aside = other
end
local function disarm(b, a)
	if not a.armed then return end
	a.armed = nil
	showWords(b, a)
end

local function runAct(a)
	local U = W.UI
	if type(U) ~= "table" or type(U.Act) ~= "function" then
		W.Error("b:Offer", "UI.Act is not there")
		return false
	end
	return U.Act(a.mod, a.act, a.arg)
end
local function offerClick(b)
	local a = b.wuberOffer
	local from = a.down
	a.down = nil
	if b.inactive then return tell(a.why) end
	if not a.act or (from and from ~= a.turn) then return end
	if a.sure and not a.armed then
		local token = {}
		a.armed, a.armedAt, a.say = token, GetTime(), nil
		showWords(b, a)
		W.After(SURE_FOR, function() if a.armed == token then disarm(b, a) end end)
		return
	end
	if a.sure and GetTime() - a.armedAt < SURE_AFTER then return end
	disarm(b, a)
	if a.how.run then a.how.run(b, function() return runAct(a) end) else runAct(a) end
end
-- a click that is someone else's: ours only says why the button is off
local function offClick(b)
	if b.inactive then tell(b.wuberOffer.why) end
end

-- What a button was offered, made when it is first asked for. a.click: "offer" while the click is ours, "says" while it is
-- someone else's with the reason behind it; nil after anyone set another click.
local function offerOf(b)
	local a = b.wuberOffer
	if a then return a end
	local fs = b.label
	a = { how = b.wuberOfferHow or Offers, turn = 0, label = type(fs) == "table" and fs.wuberText or nil, tipSeen = {} }
	b.wuberOffer = a
	local set = b.SetScript
	a.setScript = set
	function b.SetScript(self, name, fn, ...)
		set(self, name, fn, ...)
		if name ~= "OnClick" then return end
		a.click = nil
		if self.inactive and a.why then
			self:HookScript("OnClick", offClick)
			a.click = "says"
		end
	end
	b:HookScript("OnMouseDown", function() a.down = a.turn end)
	b:HookScript("OnHide", function(self)
		a.down = nil
		disarm(self, a)
	end)
	return a
end

local function showOffer(b, a, on)
	a.shown = on
	if (b:IsShown() and true or false) == on then return end
	if stuck(b) then
		W.AfterCombat(function() showOffer(b, a, a.shown) end)
	else
		b:SetShown(on)
	end
end

function Offers.SetOff(b, why)
	local a = offerOf(b)
	why = why or nil
	local off = why ~= nil
	if a.why == why and (b.inactive and true or false) == off then return end
	a.why, b.inactive = why, off
	if off and not a.click then
		b:HookScript("OnClick", offClick)
		a.click = "says"
	end
	if off then disarm(b, a) end
	if a.how.off then a.how.off(b, off) else b:SetAlpha(off and 0.5 or 1) end
	tipAgain(b, a)
end

function Offers.Say(b, words, upto, icon)
	local a = offerOf(b)
	a.sayIcon = icon
	if words == "" or (upto == "fight" and not W.InCombat()) then words = nil end
	if words and not a.how.words then takeTip(b, a) end
	local function show(what)
		a.armed, a.say = nil, what
		showWords(b, a)
		if b:IsShown() then relay(b) end
	end
	show(words)
	if not words then return end
	local token = {}
	a.saying = token
	local function over()
		if a.saying ~= token then return end
		a.saying = nil
		show(nil)
	end
	if upto == "fight" then W.AfterCombat(over) else W.After(tonumber(upto) or SAY_FOR, over) end
end

function Offers.Offer(b, offer, mod)
	local a = offerOf(b)
	if not offer then
		if a.act ~= nil then a.turn = a.turn + 1 end
		a.act, a.arg, a.say, a.tip, a.tipTitle = nil, nil, nil, nil, nil
		disarm(b, a)
		b:SetOff(nil)
		if b.wuberTip == a.ownTip then b.wuberTip, a.ownTip, a.tipWas = a.tipWas, nil, nil end
		return showOffer(b, a, false)
	end
	if offer.sure and not offer.act then W.Error("b:Offer", "sure needs an act: a slot's button never asks twice") end
	if a.act ~= offer.act or a.mod ~= mod or not sameFlat(a.arg, offer.arg) then
		a.act, a.mod, a.arg, a.turn, a.armed = offer.act, mod, copyFlat(offer.arg), a.turn + 1, nil
	end
	a.sure = offer.act and offer.sure or nil
	if not a.sure then a.armed = nil end
	if offer.act and a.click ~= "offer" then
		a.setScript(b, "OnClick", offerClick)
		a.click = "offer"
	end
	a.label, a.foot, a.tip, a.tipTitle, a.icon = offer.label, offer.foot, offer.tip, offer.tipTitle or offer.title, offer.icon
	local style = offer.style or b.ownStyle
	if b.SetStyle and style and style ~= b.style then
		a.styling = true -- (b.ownStyle stays)
		b:SetStyle(style)
		a.styling = nil
	end
	b:SetOff(offer.off)
	showWords(b, a)
	takeTip(b, a)
	tipAgain(b, a)
	showOffer(b, a, true)
end

function T.TakesOffers(b, how)
	b.wuberOfferHow = how
	b.Offer, b.SetOff, b.Say = Offers.Offer, Offers.SetOff, Offers.Say
	return b
end

---------------------------------------------------------------------------
-- T.Pill
---------------------------------------------------------------------------

local WHITE, CLEAR = { 1, 1, 1 }, { 1, 1, 1, 0 }
local function corners(slice, px)
	if (slice.px or T.CORNER.radius) == px then return end
	slice.px = px
	local p = slice.parts
	p.TL:SetSize(px, px)
	p.TR:SetSize(px, px)
	p.BL:SetSize(px, px)
	p.BR:SetSize(px, px)
end
-- a button's edge and its light are made one frame after somebody first sees it: the window builds pages nobody has opened yet, a page of
-- settings has forty buttons, and the run that opens a page has enough to do
local pillShape
local fresh -- the buttons first seen in this frame
local function drawFresh()
	local list = fresh
	fresh = nil
	for _, b in ipairs(list) do
		b.shapeNext = nil
		if Try(b, "IsVisible") == true then -- (hidden again meanwhile: the next time)
			b.shapeSeen = true
			pcall(pillShape, b)
		end
	end
end
local function shapeSoon(b)
	if b.shapeSeen or b.shapeNext then return end
	b.shapeNext = true
	if not fresh then
		fresh = {}
		W.After(0, drawFresh)
	end
	fresh[#fresh + 1] = b
end
local function seen(b)
	if b.shapeSeen then return true end
	if not b.shapeLater then
		b.shapeLater = true
		b:HookScript("OnShow", shapeSoon)
	end
	if not b.shapeNext and Try(b, "IsVisible") == true then shapeSoon(b) end
	return false
end
-- the light on the main button, as on a thing that stands out of the glass: over its upper half and along its upper edge
local function pillShine(b, st)
	local on = b.fill.v3 and b.style == "primary" and not b.inactive and T.GlassWindow()
	local s = b.shineOver
	if not s then
		if not on or not seen(b) then return end
		s = { fill = T.Wash(b, "white", nil, "BACKGROUND", 1), line = T.Edge(b, "white", nil, "BACKGROUND", 2) }
		b.shineOver = s
	end
	local k = tonumber(T.Look("primary.shine")) or 0
	s.fill:SetShown(on) s.line:SetShown(on)
	if on then
		s.fill:Fade(WHITE, CLEAR, (b.pressed and 0.1 or 0.36) * k) s.line:Fade(WHITE, CLEAR, k)
	end
end

-- the corner and the edge the look gives a pill's style (up to T.CORNER.round high it is fully round, whatever its corner).
-- An off button keeps its style's edge at half its strength, so it is always the fainter one.
function pillShape(b)
	local st = STYLES[b.style] or STYLES.dark
	local h, line = tonumber(b:GetHeight()) or 0, st.border
	if h <= 0 then return end
	if b.fill.v3 then
		b.fill.radius = st.radius
		b.fill:SetHeight(h, h)
	elseif b.fill.rect then corners(b.fill.rect, math.min(st.radius or T.CORNER.radius, h / 2)) end
	pillShine(b, st)
	local edge, r, g, bl, strength = b.pillEdge
	if not line then
		if edge and b.edgeOn then edge:SetShown(false) end
		b.edgeOn = false
		return
	end
	if not edge and not seen(b) then return end
	r, g, bl, strength = T.RGB(line)
	if b.inactive then strength = strength / 2 end
	local wide = b.style == "violet" and T.GlassWindow() and T.Look("picked.borderWide") or nil
	if not edge then
		b.pillEdge, b.edgeOn = T.Edge(b, { r, g, bl, strength }, nil, "BACKGROUND", 1, wide), true
		return
	end
	edge.wide = wide
	edge.refit()
	edge:SetColor({ r, g, bl, strength }) -- (the same again too: the game may have dropped it, under a page that was fading in)
	if not b.edgeOn then edge:SetShown(true) end
	b.edgeOn = true
end

local function pillPaint(b)
	local st = STYLES[b.inactive and "off" or b.style] or STYLES.dark
	pillShape(b)
	local fill = st.bg
	if not b.inactive then
		if b.pressed then fill = st.press elseif b.hover then fill = st.hover end
	end
	-- a pill lit by its own pill (b.lit: tabs, Earnings periods; b.chosen: segments) keeps its
	-- fill hidden: it is not repainted (it would only be covered by the lit pill)
	if not (type(b.lit) == "table" or type(b.chosen) == "table") then b.fill:SetColor(fill) end
	-- a colour the screen gave the label itself (b.ownColour) outlives hover and press; an inactive pill uses its own
	if b.ownColour and not b.inactive then
		b.painting = true
		if b.ownToken then b.label:SetTextColor(T.RGB(b.ownToken, b.ownTokenAlpha)) else b.label:SetTextColor(unpack(b.ownColour)) end
		b.painting = nil
	else
		b.painting = true
		b.label:SetTextColor(T.RGB(st.text))
		b.painting = nil
	end
	if b.icon then b.icon:SetVertexColor(T.RGB(st.text)) end
	if b.sign then b.sign:SetVertexColor(b.label:GetTextColor()) end
	if b.footLine then b.footLine:SetTextColor(T.RGB(st.text)) end
end

-- (design round 3) a pill's label takes its size name and weight from the pill's height: 48 and up heading and
-- bold, 36 and up body, smaller sub (medium). T.Pill and T.Segmented (sizing its segments by label) both ask here.
local function pillText(h)
	if h >= 48 then return "heading", "bold" end
	if h >= 36 then return "body", "medium" end
	return "sub", "medium"
end

-- (wave 4) T.GrowPill(pill): a one-line pill whose label is too wide (a long word in another language) grows to hold it, from
-- the width it was given (the minimum), in every language (2.6.0: English too).
-- (text fit) Now a call of the fit rule (T.Box, T.Fit in Theme.Tokens): every T.Pill is bound to its label already, so this
-- only fits it again (and binds a pill made some other way).
function T.GrowPill(b)
	local h = tonumber((b:GetHeight())) or 0
	local fs = b.label
	if h >= 34 or type(fs) ~= "table" or not fs.wuberBase then return end
	-- (the caller says the pill has room: it grows now, placed or not, whatever is placed off it)
	local box = fs.wuberBox or T.Box(fs, b, { min = tonumber((b:GetWidth())) or 0, pad = h })
	if not box then return end
	box.min, box.keep, box.free = tonumber((b:GetWidth())) or box.min, nil, true
	T.Fit(fs)
end

-- (3.0.0) How a pill shows an offer, and how it is measured. air: over and under its words, foot: between the words and the
-- small line under them, lines: the most its words take (then they are drawn a little smaller).
local PILL = { air = 6, airs = 8, foot = 2, lines = 4 } -- (airs: with more than one line)

-- the room beside the words, left and right: where the label was placed
local function inset(b)
	local l, r = 0, 0
	for i = 1, tonumber(Try(b.label, "GetNumPoints")) or 0 do
		local p, _, _, x = Try(b.label, "GetPoint", i)
		if p == "LEFT" then l = tonumber(x) or 0 elseif p == "RIGHT" then r = -(tonumber(x) or 0) end
	end
	return l, r
end
-- (b.sign, the small picture before the words) They stand together in the middle: the words begin that much further right.
local SIGN = { size = 14, gap = 5 }
local function signRoom(b) return b.signName and SIGN.size + SIGN.gap or 0 end
local function placeSign(b)
	local s = b.sign
	if not (s and b.signName) then return end
	local l, r = inset(b)
	local room = math.max(1, (tonumber(b:GetWidth()) or 0) - l - r)
	local x, up = math.floor(l + (room - math.min(room, T.FitWidth(b.label, b.label.wuberText))) / 2 + 0.5) - SIGN.gap, b.wordsUp or 0
	if s.x == x and s.up == up then return end
	s.x, s.up = x, up
	s:ClearAllPoints()
	s:SetPoint("RIGHT", b, "LEFT", x, up)
end
-- the words in the middle, or a little higher with the small line under them. A pill needs 40 for both (Fit makes it so).
local function placeWords(b, wordsH, footH)
	local up = footH > 0 and (footH + PILL.foot) / 2 or 0
	if (b.wordsUp or 0) == up and b.footUnder == wordsH then return end
	local l, r = inset(b)
	local under = l - signRoom(b)
	b.wordsUp, b.footUnder = up, wordsH
	b.label:ClearAllPoints()
	b.label:SetPoint("LEFT", b, "LEFT", l, up)
	b.label:SetPoint("RIGHT", b, "RIGHT", -r, up)
	b.footLine:ClearAllPoints()
	b.footLine:SetPoint("LEFT", b, "LEFT", under, -(wordsH + PILL.foot) / 2)
	b.footLine:SetPoint("RIGHT", b, "RIGHT", -r, -(wordsH + PILL.foot) / 2)
	placeSign(b)
end
local function setSign(b, name)
	name = name or nil
	if b.signName == name then return false end
	local l, r = inset(b)
	l = l - signRoom(b)
	b.signName = name
	if name then
		if b.signIs ~= name then
			if b.sign then b.sign:Hide() end
			b.signs = b.signs or {}
			b.sign = b.signs[name] or T.Icon(b, name, SIGN.size, "white", "ARTWORK")
			b.signs[name], b.signIs = b.sign, name
		end
		b.sign:SetVertexColor(b.label:GetTextColor())
	end
	if b.sign then b.sign:SetShown(name ~= nil) b.sign.x = nil end
	b.label:ClearAllPoints()
	b.label:SetPoint("LEFT", b, "LEFT", l + signRoom(b), b.wordsUp or 0)
	b.label:SetPoint("RIGHT", b, "RIGHT", -r, b.wordsUp or 0)
	b.label.wuberRoom = math.max(1, (tonumber(b:GetWidth()) or 0) - l - r - signRoom(b))
	return true
end
local function footOf(b) return b.footLine and b.footLine:IsShown() and b.footLine.wuberText or "" end

-- its words at this width, on as many lines as they take, and the small line under them -> how tall they are together: as tall as
-- the tallest of the words it may show
local function pillWords(b, width, own)
	local fs, foot, l, r = b.label, footOf(b), inset(b)
	local room = math.max(1, width - l - r)
	local n, all = linesIn(fs, fs.wuberText or "", room, PILL.lines), most(b, linesIn, room, PILL.lines)
	local lines = math.max(n, own >= 34 and 2 or 1)
	fs.wuberBox.lines = lines
	fs.wuberLines = lines >= 2 and lines or nil
	T.Fit(fs)
	local footH = 0
	if foot ~= "" then
		local under = linesIn(b.footLine, foot, room)
		footH = T.TextHeight(b.footLine, under)
		placeWords(b, T.TextHeight(fs, n), footH)
		T.Lines(b.footLine, under)
	end
	placeSign(b)
	return T.TextHeight(fs, all) + (footH > 0 and footH + PILL.foot or 0)
end

local PILL_OFFER = {
	words = function(b, words, foot, sign)
		local same = b.label.wuberText == words
		if (sign or b.signOffered) and setSign(b, sign) then same, b.signOffered = false, sign end
		if not same then b:setWords(words) end
		if foot ~= footOf(b) then
			if not b.footLine then
				b.footLine = T.Text(b, "caption", "white", "CENTER", "regular")
				pillPaint(b)
			end
			b.footLine:SetShown(foot ~= "")
			placeWords(b, T.TextHeight(b.label, 1), foot ~= "" and T.TextHeight(b.footLine, 1) or 0)
			b.footLine:SetText(foot)
		elseif same then
			return
		end
		-- one that is measured (Fit): these words may take another number of lines than the ones before. Its size is Fit's
		if b.fitted then pillWords(b, tonumber(b:GetWidth()) or 0, b.fitted.own) end
	end,
	off = function(b) pillPaint(b) end,
}

-- a pill whose width was set once for all it can say (T.Reserve) asks for that width
local function reserved(b)
	if not b.heldW and b.label.wuberBox and b.label.wuberBox.locked then b.heldW = tonumber(b:GetWidth()) end
	return b.heldW or 0
end
local function pillFit(b, width)
	if stuck(b) then return tonumber(b:GetHeight()) or 0 end
	local fs, box, foot, m = b.label, b.label.wuberBox, footOf(b), b.fitted
	if not m then
		m = {}
		b.fitted = m
	end
	-- its own height: the look's while nobody gave it another
	local own = b.lookH and box.minH == b.madeH and T.Look(b.lookH) or box.minH
	if not moved(m, b, width, fs.wuberText, foot, own, inPlace(b), b.signName) and near(tonumber(b:GetWidth()), width) and near(tonumber(b:GetHeight()), m.height) then
		return m.height
	end
	reserved(b)
	if not near(tonumber(b:GetWidth()), width) then b:SetWidth(width) end
	box.min, box.keep = width, true -- (it has this room and no more, also when it had it already)
	m.own = own
	local words = pillWords(b, width, own)
	m.height = math.ceil(math.max(own, words + 2 * (words > T.TextHeight(fs, 1) + 1 and PILL.airs or PILL.air)))
	if not near(tonumber(b:GetHeight()), m.height) then
		box.sizing = true -- (T.Box: this height is not the one its maker gave it)
		b:SetHeight(m.height)
		box.sizing = nil
	end
	return m.height
end
-- in a row: the width its words ask for (at least the one it was made with), and the least it can do with
local function pillNeed(b)
	local fs, foot, m = b.label, footOf(b), b.asked
	if not m then
		m = {}
		b.asked = m
	end
	if moved(m, b, fs.wuberText, foot, inPlace(b), b.signName) then
		local l, r = inset(b)
		m.need = math.ceil(math.max(most(b, T.FitWidth), foot ~= "" and T.FitWidth(b.footLine, foot) or 0) + l + r)
		m.least = math.min(m.need, math.ceil(most(b, longest) + l + r))
	end
	return math.max(m.need, b.askW or 0, reserved(b))
end
local function pillMin(b)
	pillNeed(b)
	return b.asked.least
end
local function pillStands(b) b.flowNeed, b.flowMin = pillNeed, pillMin end -- (only what stands in a T.Column asks)

function T.Pill(parent, text, style, w, h, name, template)
	local asked, look = w, not h and "pill.h" or nil
	w, h = w or 140, h or T.Look("pill.h")
	local b = CreateFrame("Button", name, parent, template)
	b.askW, b.lookH, b.madeH = asked, look, look and h
	b:SetSize(w, h)
	b.style = STYLES[style] and style or "dark"
	b.ownStyle = b.style -- (the one an offer without a style has)
	b.fill = T.PillFill(b, STYLES[b.style].bg, h, "BACKGROUND", 0) -- its first alpha is its style's
	b.glow = noGlow() -- (Design 1) no glow on hover; the name stays for callers
	-- the fill follows the pill's height (capsule up to 32 high, a rounded rectangle above);
	-- re-fit the label once a pill receives its laid-out width (e.g. a 2-point button on a sheet card)
	Try(b, "HookScript", "OnSizeChanged", function(self, ww, hh)
		if type(self.fill) == "table" and type(self.fill.SetHeight) == "function" and tonumber(hh) then
			self.fill:SetHeight(hh)
			pillShape(self)
		end
		local nw = tonumber(ww)
		if nw and nw > 0 and type(self.label) == "table" and not self.label.wuberFitting then
			local box = self.label.wuberBox
			if not (box and box.sizing) then
				local nh = tonumber(hh)
				local curH = (nh and nh > 0) and nh or (tonumber((self:GetHeight())) or h)
				if curH <= 0 then curH = h end
				local room = math.max(1, nw - curH - signRoom(self))
				if not self.label.wuberRoom or math.abs(room - self.label.wuberRoom) >= 1 or self.label.wuberBoxWait then
					self.label.wuberRoom = room
					T.Fit(self.label)
				end
				placeSign(self)
			end
		end
	end)
	local labelSize, labelWeight = pillText(h)
	b.label = T.Text(b, labelSize, "white", "CENTER", labelWeight)
	b.label:SetPoint("LEFT", b, "LEFT", h / 2, 0)
	b.label:SetPoint("RIGHT", b, "RIGHT", -h / 2, 0)
	-- a long label wraps onto two lines in a tall pill, else it shrinks a little (T.Fit)
	b.label.wuberRoom = w - h
	if h >= 34 then b.label.wuberLines = 2 end
	-- (text fit) the label is bound to the pill: in another language the pill grows from w, then wraps (34 high and up)
	T.Box(b.label, b, { min = w, pad = h, lines = h >= 34 and 2 or 1 })
	b.label:SetText(text or "")
	-- remember a label colour a screen sets directly, so the next hover or press repaints with it
	local rawSetColour = b.label.SetTextColor
	b.label.wuberRawSetTextColor = rawSetColour
	function b.label.SetTextColor(fs, r, g, bl, a)
		if not b.painting then
			b.ownColour = { r, g, bl, a }
			-- (2.9.0) a colour given by name (T.RGB("muted")) is kept by name: a new look repaints it in its own colours
			b.ownToken, b.ownTokenAlpha = nil, nil
			if type(T.LastToken) == "function" then b.ownToken, b.ownTokenAlpha = T.LastToken(r, g, bl, a) end
		end
		return rawSetColour(fs, r, g, bl, a)
	end

	function b.setWords(self, t)
		local curW = tonumber((self:GetWidth()))
		local curH = tonumber((self:GetHeight()))
		local box = self.label.wuberBox
		if not curW or curW <= 0 then curW = (box and box.min and box.min > 0) and box.min or w end
		if not curH or curH <= 0 then curH = h end
		self.label.wuberRoom = math.max(1, curW - curH - signRoom(self))
		self.label:SetText(t or "")
		T.Fit(self.label)
		placeSign(self)
	end
	-- b:SetSign(name): a small picture of T.Icon before the words, in their colour ("check": Saved); nil: none
	function b.SetSign(self, name)
		if setSign(self, name) then self:setWords(self.label.wuberText) end
	end
	function b.SetLabel(self, t)
		local a = self.wuberOffer
		if a then
			a.label = t or ""
			if a.say or a.armed then return end -- (b:Say: shown when its time is over)
		end
		self:setWords(t)
	end
	function b.SetStyle(self, s)
		self.style = STYLES[s] and s or self.ownStyle
		if not (self.wuberOffer and self.wuberOffer.styling) then self.ownStyle = self.style end
		self.ownColour = nil
		pillPaint(self)
	end
	function b.SetActive(self, on)
		self.inactive = not on
		if self.wuberOffer then self.wuberOffer.why = nil end
		self.ownColour = nil
		pillPaint(self)
	end
	function b.Repaint(self) pillPaint(self) end

	b:SetScript("OnEnter", function(self)
		self.hover = true
		pcall(pillPaint, self)
	end)
	b:SetScript("OnLeave", function(self)
		self.hover, self.pressed, self.wuberPressed = nil, nil, nil
		pcall(pillPaint, self)
	end)
	-- (Design 1) the press of T.Press, in the pill's own scripts (a secure overlay forwards them, UI.Secure): the
	-- pressed fill at once and the one click; an inactive pill is silent and unchanged
	b.wuberPressOwn = true
	b.wuberPress = { paint = function(self, pressed)
		self.pressed = pressed or nil
		pillPaint(self)
	end }
	b:SetScript("OnMouseDown", function(self) pcall(pressDown, self) end)
	b:SetScript("OnMouseUp", function(self)
		self.pressed, self.wuberPressed = nil, nil
		pcall(pillPaint, self)
	end)
	b:SetScript("OnHide", function(self)
		if self.hover or self.pressed or self.wuberPressed then
			self.hover, self.pressed, self.wuberPressed = nil, nil, nil
			pcall(pillPaint, self)
		end
	end)
	pillPaint(b)
	if type(T.OnTheme) == "function" then T.OnTheme(b, pillPaint) end
	b.Fit, b.Stands = pillFit, pillStands
	return T.TakesOffers(b, PILL_OFFER)
end

-- (Design 2, item 9) T.MainButton(parent, label[, opts]): the one main button of a screen, always in the same place: a
-- T.Pill in style "primary", T.MAIN.h (46) high, T.MAIN.side (16) from each side of parent and T.MAIN.foot (12) above
-- its bottom (opts.foot overrides the 12 when something must sit under it, such as a link; opts.name, opts.template are
-- passed on). Its label is always the bold weight. It returns the T.Pill itself, so SetLabel, SetStyle, SetActive and the rest keep working. The place is set
-- here, once, when the screen is built: a secure overlay laid over it never has to follow it.
-- (3.0.0) T.MAIN.h is the look table's "main.h".
T.MAIN = setmetatable({ side = 16, foot = 12 }, { __index = function(_, k) return k == "h" and T.Look("main.h") or nil end })
function T.MainButton(parent, label, opts)
	opts = opts or {}
	local M = T.MAIN
	local pw = tonumber((parent and parent.GetWidth and parent:GetWidth())) or 0
	local initW = pw > 2 * M.side + 40 and (pw - 2 * M.side) or 300
	local b = T.Pill(parent, label, "primary", initW, M.h, opts.name, opts.template)
	b.askW, b.lookH, b.madeH = nil, "main.h", M.h
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", M.side, opts.foot or M.foot)
	b:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -M.side, opts.foot or M.foot)
	b:SetHeight(M.h)
	-- (text fit) bound with its own width as the minimum (falling back to initW while unlaid-out); anchored at both sides, so it wraps rather than grows
	local bw = tonumber((b:GetWidth()))
	T.Box(b.label, b, { min = (bw and bw > 0) and bw or initW, pad = M.h, lines = 2 })
	-- the words of the main button are bold on every screen, and stay bold through SetLabel and SetStyle
	local function bold()
		if b.label.wuberWeight ~= "bold" then T.SetFont(b.label, "body", "bold") end
	end
	bold()
	local setLabel, setStyle = b.SetLabel, b.SetStyle
	function b.SetLabel(self, t)
		bold()
		return setLabel(self, t)
	end
	function b.SetStyle(self, s)
		local r = setStyle(self, s)
		bold()
		return r
	end
	return b
end

---------------------------------------------------------------------------
-- Chips: a small coloured label with a dot ("Open", "Busy")
---------------------------------------------------------------------------

-- (design 1) At rest the chip is flat card2 with its words (and dot) in the colour given, white by default;
-- f:SetChosen(on) makes it the chosen one of a set: a violet fill with ink words.
function T.Chip(parent, text, colour)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(60, 20)
	f.fill = T.PillFill(f, "raised", 20, "BACKGROUND", 1) -- made at the alpha it keeps
	f.dot = T.Circle(f, 6, colour or "white", "ARTWORK")
	f.dot:SetPoint("LEFT", f, "LEFT", 8, 0)
	f.label = T.Text(f, "caption", colour or "white", "LEFT", "medium")
	f.label:SetPoint("LEFT", f.dot, "RIGHT", 5, 0)
	small(f, 27, 20)
	function f.SetChip(self, t, c)
		c = c or self.colour or "white"
		self.colour = c
		self.label:SetText(t or "")
		local shown = self.chosen and "ink" or c
		self.label:SetTextColor(T.RGB(shown))
		self.dot:SetVertexColor(T.RGB(shown))
		self.fill:SetColor(self.chosen and "accent" or "raised")
		local width = T.TextWidth(self.label, t or "")
		if width <= 0 then width = #(t or "") * 6 end
		smallOwn(self, math.floor(width + 27))
	end
	function f.SetChosen(self, on)
		self.chosen = on and true or nil
		self:SetChip(self.label:GetText(), self.colour)
	end
	f:SetChip(text, colour or "white")
	return f
end

-- A badge with an outline (no dot): T.Badge(parent, "No clickers needed", colour). Grey ("muted") unless the caller
-- names a colour: gold is for a price, the main button and the Founder badge, so only a caller can ask for it.
function T.Badge(parent, text, colour)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(60, 18)
	f.fill = T.PillFill(f, colour or "muted", 18, "BACKGROUND", 0)
	local parts, er, eg, eb = {}, T.RGB(colour or "muted")
	-- (made at its strength: in a page that fades in the game takes no other one later)
	for _, t in pairs(T.Edge(f, { er, eg, eb, 0.9 }, nil, "BORDER").parts) do parts[#parts + 1] = t end
	f.edge = parts
	f.label = T.Text(f, "caption", colour or "muted", "CENTER", "bold")
	f.label:SetPoint("CENTER", f, "CENTER", 0, 0)
	small(f, 18, 18)
	local function paint(self)
		local r, g, b = T.RGB(self.colour)
		for _, p in ipairs(self.edge) do p:SetVertexColor(r, g, b, 0.9) end
		self.fill:SetColor({ r, g, b, 0.1 })
	end
	function f.SetBadge(self, t, c)
		c = c or self.colour or "muted"
		self.colour = c
		self.label:SetText(t or "")
		self.label:SetTextColor(T.RGB(c))
		paint(self)
		local width = T.TextWidth(self.label, t or "")
		if width <= 0 then width = #(t or "") * 6 end
		smallOwn(self, math.floor(width + 18))
	end
	f:SetBadge(text, colour or "muted")
	T.OnTheme(f, paint) -- (its edge and fill are shades of the colour, which no theme repaints by itself)
	return f
end

-- (3.0.0) T.Legend(parent, words, colour[, sign]) -> f: what a colour on a map or in a chart means: a small swatch and its word,
-- quiet. sign: nil or "circle" a dot, "line" a flight's or a route's line, "bar" a chart's square, else the name of an icon.
-- f:SetLegend(words, colour). A part for a row (c:Row) like T.Chip.
local SWATCH = { line = { 14, 2 }, bar = { 9, 9 }, circle = { 8, 8 } }
function T.Legend(parent, words, colour, sign)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(60, 16)
	local plain, size = sign == "line" or sign == "bar", SWATCH[sign or "circle"] or { 12, 12 }
	f.swatch = plain and f:CreateTexture(nil, "ARTWORK") or not SWATCH[sign or "circle"] and T.Icon(f, sign, 12, "white", "ARTWORK")
		or T.Circle(f, 8, "white", "ARTWORK")
	f.swatch:SetSize(size[1], size[2])
	f.swatch:SetPoint("LEFT", f, "LEFT", 0, 0)
	f.label = T.Text(f, "caption", "quiet", "LEFT", "regular")
	f.label:SetPoint("LEFT", f, "LEFT", size[1] + 5, 0)
	f.fill = { SetHeight = function() end } -- (small sizes a chip's fill with it: a swatch keeps its size)
	small(f, size[1] + 5, 16)
	local function paint(self)
		if plain then self.swatch:SetColorTexture(T.RGB(self.colour)) else self.swatch:SetVertexColor(T.RGB(self.colour)) end
	end
	function f.SetLegend(self, t, c)
		self.colour = c or self.colour or "accent"
		self.label:SetText(t or "")
		paint(self)
		smallOwn(self, math.ceil(T.FitWidth(self.label, t or "") + self.sideW))
	end
	f:SetLegend(words, colour)
	T.OnTheme(f, paint)
	return f
end

---------------------------------------------------------------------------
-- A round icon button (close, back)
---------------------------------------------------------------------------

-- (its label is the tooltip's first line)
local ROUND_OFFER = { off = function(b, off) b.glyph:SetVertexColor(T.RGB(off and "offText" or "white")) end }
-- (its disc at rest: the colour it was made with, but the quiet ones are a tint of the glass there)
local QUIET = { card = true, raised = true, panel = true, line = true }
local function roundRest(bg)
	local colour, glass = bg.wuberRound.discColour, T.GlassWindow()
	if glass and QUIET[colour] then bg:SetVertexColor(T.RGB(T.Look("plain.fill"), T.Look("plain.alpha"))) else bg:SetVertexColor(T.RGB(colour)) end
end
function T.RoundButton(parent, glyph, size, colour)
	size = size or 32
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.bg, b.discColour = T.Circle(b, size, colour or "card", "BACKGROUND"), colour or "card"
	b.bg:SetPoint("CENTER", b, "CENTER")
	if T.HasArt() and T.ART[glyph] then b.glyph = T.Glyph(b, glyph, size * 0.4, "white", "ARTWORK")
	else b.glyph = T.Icon(b, glyph, math.floor(size * 0.6), "white", "ARTWORK") end
	b.glyph:SetPoint("CENTER", b, "CENTER")
	b.bg.wuberRound = b
	roundRest(b.bg)
	T.AfterFade(b, b.bg, roundRest) -- (made while its page fades in it would stay a solid disc)
	T.OnTheme(b.bg, roundRest)
	-- (the real client's GetTexture() gives a file id, never the name: pages find a back arrow by this flag)
	if glyph == "back" then b.wuberBackArrow = true end
	b:SetScript("OnEnter", function(self) self.bg:SetVertexColor(T.RGB(T.GlassWindow() and T.Look("ghost.hover") or "hover")) end)
	function b.Rest(self) roundRest(self.bg) end -- (its disc at rest: whoever gave it another colour puts it back with this)
	b:SetScript("OnLeave", b.Rest)
	T.Press(b, { fill = b.bg })
	b.Fit = ownFit
	return T.TakesOffers(b, ROUND_OFFER)
end

---------------------------------------------------------------------------
-- Tooltips: Wuber's own tip card (WuberTip): T.TipShow, T.TipHide, T.TipOwner, T.Tip(frame, title, text)
---------------------------------------------------------------------------
-- (design 4, item 17) Every Wuber tip is drawn on ONE frame of Wuber's own, "WuberTip", made when the first tip
-- shows: a small card2 card with the app's one corner, never see-through, on the TOOLTIP strata, parented to
-- UIParent (never to a frame of the game's map). The title is "body" medium white; each line under it is "sub"
-- regular in the muted grey unless it names another colour token. Text wraps at TIP.wrap (wider only for one long
-- word) with TIP.pad around it. The card holds text, so it is never scaled: it fades in (TIP.fade; Reduce motion:
-- there at once) and hides at once. It never takes the mouse. The game's own tooltip is not used and not changed.
--
-- It stands BESIDE its owner, never on it: the side the caller prefers first (anchor), then right, left, above,
-- below, TIP.clear away; the first side where it lies wholly on the screen wins. If none does it takes the side
-- with the most room and is moved back onto the screen.
--
-- T.TipShow(owner, title, lines, anchor) -> the card, or nil (no title). lines: nil, one string, or a list whose
--   entries are a string or { text, "token" }. anchor: one of the game's ANCHOR_ names, read as a preference
--   (ANCHOR_RIGHT right, ANCHOR_LEFT left, ANCHOR_TOP... above, ANCHOR_BOTTOM... below; none: right).
-- T.TipHide(owner): hides the card if it is owner's (owner nil: whoever's it is).
-- (3.0.0) owner.wuberTipBeside = a frame around it, such as the window: right and left are then that frame's sides, level with the owner. For
--   a page whose buttons fill its width: there a card beside a button lies over the words next to it.
-- T.TipOwner() -> the frame whose tip shows now, or nil.
-- A frame may also carry frame.wuberWholes (set by T.WholeOnHover, Theme.Forms): see showTip. T.TipHook(frame) hooks it.
-- The card: card.owner, card.side ("right", "left", "above", "below"), card.title, card.lines (font strings).
--
-- T.Tip(frame, title, text, anchor): a short title and one plain sentence on what the thing does. title and text
-- may be functions (called on each mouse-over, returning the text). Hooks OnEnter/OnLeave, so call
-- it AFTER any SetScript("OnEnter"/"OnLeave") on the frame. Calling it again only changes the
-- words. Returns the frame.

local function tipValue(v, frame)
	if type(v) == "function" then
		local ok, res = pcall(v, frame)
		if ok then return res end
		return nil
	end
	return v
end

-- wrap: the widest a tip's text gets; pad: around the text; clear: between the card and its owner; fade: seconds;
-- settle: when a shown card measures itself again, in seconds (the game has a new string's font a moment late; the first: the next
-- picture). Not at every picture: one measure of a card of eight lines sets a text 24 times. next: a card so soon after another does not fade
local TIP = { wrap = 240, pad = 12, clear = 8, fade = 0.14, settle = { 0, 0.1, 0.3, 0.6 }, next = 0.3 }
Mod.TIP = TIP
-- about the widest a tip gets (the card's width with a full line)
T.TIP_W = TIP.wrap + 2 * TIP.pad
local TIP_PREFER = {
	ANCHOR_RIGHT = "right", ANCHOR_LEFT = "left", ANCHOR_TOP = "above", ANCHOR_TOPLEFT = "above",
	ANCHOR_TOPRIGHT = "above", ANCHOR_BOTTOM = "below", ANCHOR_BOTTOMLEFT = "below", ANCHOR_BOTTOMRIGHT = "below",
}
local TIP_ORDER = { "right", "left", "above", "below" }

local function uiNum(v)
	v = W.Plain and W.Plain(v) or v
	return type(v) == "number" and v or nil
end

-- frame's box in UIParent units ({ l, r, t, b }), and the screen's width and height
local function tipBox(f)
	local ui = UIParent
	if not ui then return nil end
	local l, r = uiNum(Try(f, "GetLeft")), uiNum(Try(f, "GetRight"))
	local t, b = uiNum(Try(f, "GetTop")), uiNum(Try(f, "GetBottom"))
	local fe, ue = uiNum(Try(f, "GetEffectiveScale")), uiNum(Try(ui, "GetEffectiveScale"))
	local sw, sh = uiNum(Try(ui, "GetWidth")), uiNum(Try(ui, "GetHeight"))
	if not (l and r and t and b and fe and ue and sw and sh) or ue <= 0 then return nil end
	local k = fe / ue
	return { l = l * k, r = r * k, t = t * k, b = b * k }, sw, sh
end

local function within(v, lo, hi)
	if hi < lo then return lo end
	return math.max(lo, math.min(hi, v))
end

-- the card (w x h) on that side of the box o: its left and bottom, and whether it lies wholly on the screen there.
-- Beside the owner its top is level with the owner's; above or below it starts at the owner's left (ANCHOR_TOP and
-- ANCHOR_BOTTOM: centred; ANCHOR_TOPRIGHT: ends at its right). Along the owner's edge it is kept on the screen,
-- which never moves it onto the owner.
local function tipAt(side, o, w, h, sw, sh, anchor)
	local l, b
	if side == "right" or side == "left" then
		l = side == "right" and o.r + TIP.clear or o.l - TIP.clear - w
		b = within(o.t - h, 0, sh - h)
		return l, b, l >= 0 and l + w <= sw
	end
	o = o.own or o
	b = side == "above" and o.t + TIP.clear or o.b - TIP.clear - h
	if anchor == "ANCHOR_TOP" or anchor == "ANCHOR_BOTTOM" then
		l = (o.l + o.r) / 2 - w / 2
	elseif anchor == "ANCHOR_TOPRIGHT" then
		l = o.r - w
	else
		l = o.l
	end
	return within(l, 0, sw - w), b, b >= 0 and b + h <= sh
end

local function placeTip(card)
	local w, h = card.w or 0, card.h or 0
	local o, sw, sh = tipBox(card.owner)
	card:ClearAllPoints()
	card.side = nil
	card.at = o -- where the owner was when the card was placed (tipTick follows it)
	if not o then
		card:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		return
	end
	local around = card.owner.wuberTipBeside
	around = around and tipBox(around)
	if around then o = { l = math.min(o.l, around.l), r = math.max(o.r, around.r), t = o.t, b = o.b, own = o } end
	local first = TIP_PREFER[card.anchor or ""] or TIP_ORDER[1]
	local l, b, fits = tipAt(first, o, w, h, sw, sh, card.anchor)
	local side = fits and first or nil
	for i = 1, #TIP_ORDER do
		if side then break end
		l, b, fits = tipAt(TIP_ORDER[i], o, w, h, sw, sh, card.anchor)
		if fits then side = TIP_ORDER[i] end
	end
	if not side then
		-- no side holds it whole: the side with the most room to spare, moved back onto the screen
		local spare = { right = sw - o.r - w, left = o.l - w, above = sh - o.t - h, below = o.b - h }
		side = first
		for i = 1, #TIP_ORDER do
			if spare[TIP_ORDER[i]] > spare[side] then side = TIP_ORDER[i] end
		end
		l, b = tipAt(side, o, w, h, sw, sh, card.anchor)
		l, b = within(l, 0, sw - w), within(b, 0, sh - h)
	end
	card.side = side
	card:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", math.floor(l + 0.5), math.floor(b + 0.5))
end

-- the widest line of the words, and their widest single word: by Inter's own measure, and for the two winners by
-- the game's answer too (a probe label of the same font, never shown), so a word the game draws wider is not cut
local function tipWidths(card, words, size, weight)
	local line, word, lineText, wordText = 0, 0, "", ""
	for part in (words .. "\n"):gmatch("(.-)\n") do
		local w = T.MeasureText(part, size, weight)
		if w > line then line, lineText = w, part end
		for one in part:gmatch("%S+") do
			w = T.MeasureText(one, size, weight)
			if one:find(CJK) then w = math.min(w, TIP.wrap) end -- (a sentence without spaces: it wraps between its characters)
			if w > word then word, wordText = w, one end
		end
	end
	local probe = card.probe[size]
	if probe then
		probe:SetText(wordText)
		-- half a unit a letter on top: the game puts every letter on a whole pixel, which a long word adds up
		word = math.max(word, uiNum(Try(probe, "GetStringWidth")) or 0) + 0.5 * #wordText
		if wordText:find(CJK) then word = math.min(word, TIP.wrap) end
		if line <= TIP.wrap then
			probe:SetText(lineText)
			line = math.max(line, uiNum(Try(probe, "GetStringWidth")) or 0)
		end
		probe:SetText("")
	end
	return line, word
end

-- the card as large as its words need: every text TIP.wrap wide at most (one long word: as wide as the word)
local function sizeTip(card)
	local shown = card.shown
	local line, word = 0, 0
	for i = 1, #shown do
		local fs = shown[i]
		local l, wd = tipWidths(card, fs.words, fs.size, fs.weight)
		line, word = math.max(line, l), math.max(word, wd)
	end
	local textW = math.ceil(math.max(math.min(line, TIP.wrap), word)) + 1
	local gap = T.Spacing("sub")
	local y = TIP.pad
	for i = 1, #shown do
		local fs = shown[i]
		Try(fs, "SetNonSpaceWrap", fs.words:find(CJK) ~= nil)
		fs:SetWidth(textW)
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", TIP.pad, -y)
		local h = math.max(uiNum(Try(fs, "GetStringHeight")) or 0, T.DrawnSize(fs.size))
		y = y + math.ceil(h) + (i < #shown and gap or 0)
	end
	card.w, card.h = textW + 2 * TIP.pad, y + TIP.pad
	card:SetSize(card.w, card.h)
end

local function hideCard(card)
	if type(T.GlideStop) == "function" then T.GlideStop(card) end
	local owner = card.owner
	card.owner, card.goneAt = nil, GetTime()
	card:Hide()
	if type(owner) == "table" and owner.wuberTipShown then owner.wuberTipShown = nil end
end

-- every frame while it shows: gone when the owner it was shown for is no longer visible; measured again a few times
-- (TIP.settle), for the font may still be loading; placed again when the owner has moved
local function tipTick(card, elapsed)
	local owner = card.owner
	if not owner or (card.ownerSeen and Try(owner, "IsVisible") == false) then
		hideCard(card)
		return
	end
	card.age = (card.age or 0) + (tonumber(elapsed) or 0)
	local w, h = card.w, card.h
	local due = TIP.settle[card.settled + 1]
	if due and card.age >= due then
		while due and card.age >= due do -- (a slow picture: once for all that are due)
			card.settled = card.settled + 1
			due = TIP.settle[card.settled + 1]
		end
		sizeTip(card)
	end
	-- the owner moved or changed size under it (a page slid in, a list scrolled): beside it again
	local o, was = tipBox(owner), card.at
	local moved = o and (not was or math.abs(o.l - was.l) + math.abs(o.r - was.r) + math.abs(o.t - was.t) + math.abs(o.b - was.b) > 0.5)
	if moved or card.w ~= w or card.h ~= h then placeTip(card) end
end

local function tipText(card, size, weight)
	local fs = card:CreateFontString(nil, "OVERLAY")
	if size == "body" then T.SetFont(fs, "body", weight) else T.SetFont(fs, "sub", weight) end
	fs.size, fs.weight = size, weight
	fs:SetJustifyH("LEFT")
	Try(fs, "SetJustifyV", "TOP")
	Try(fs, "SetWordWrap", true)
	return fs
end

local tipCard
local function tipFrame()
	if tipCard then return tipCard end
	if not UIParent then return nil end
	local card = CreateFrame("Frame", "WuberTip", UIParent)
	card:Hide()
	card:SetSize(TIP.wrap, 40)
	card:SetFrameStrata("TOOLTIP")
	Try(card, "SetClampedToScreen", true)
	Try(card, "EnableMouse", false)
	-- (design 4, P1) a one-pixel edge in the line token round the fill: the same rounded picture one pixel larger, under it
	card.edge = T.Rounded(card, "line", T.CORNER.radius, "BACKGROUND", -1, 1)
	card.fill = T.Rounded(card, "raised", T.CORNER.radius)
	local edge, fill = card.edge, card.fill
	local function paint() -- (on glass: a small floating card like the others)
		local glass = T.GlassWindow()
		if glass and not card.surface then card.surface = T.Surface(card, "float", "BACKGROUND", -2) end
		if card.surface then card.surface:SetShown(glass) end
		edge:SetShown(not glass)
		fill:SetShown(not glass)
		card.fill = glass and card.surface.fill or fill
		for _, fs in ipairs(card.shown or {}) do fs:SetTextColor(T.RGB(fs.hue)) end -- (the theme changed under the mouse)
	end
	paint()
	T.OnTheme(edge, paint)
	card.title = tipText(card, "body", "medium")
	card.lines, card.shown = {}, {}
	card.probe = { body = tipText(card, "body", "medium"), sub = tipText(card, "sub", "regular") }
	for _, probe in pairs(card.probe) do
		Try(probe, "SetWordWrap", false)
		probe:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
		probe:Hide()
	end
	card:SetScript("OnUpdate", function(self, elapsed) pcall(tipTick, self, elapsed) end)
	tipCard = card
	return card
end

local function tipFade(card, k) card:SetAlpha(k) end

function T.TipShow(owner, title, lines, anchor)
	if not owner or type(title) ~= "string" or title == "" then return nil end
	local card = tipFrame()
	if not card then return nil end
	local again = card:IsShown()
	-- (the mouse goes from one thing to the next: the card is simply there, it does not blink)
	local next = card.goneAt ~= nil and GetTime() - card.goneAt < TIP.next
	if card.owner and card.owner ~= owner and card.owner.wuberTipShown then card.owner.wuberTipShown = nil end
	card.owner, card.anchor = owner, anchor
	card.ownerSeen = Try(owner, "IsVisible") == true -- gone later when the owner stops being visible (tipTick)
	local shown = {}
	card.title.words = title
	card.title:SetText(title)
	card.title.hue = "white"
	card.title:SetTextColor(T.RGB(card.title.hue))
	shown[1] = card.title
	if type(lines) == "string" then lines = { lines } end
	local n = 0
	for _, line in ipairs(type(lines) == "table" and lines or {}) do
		local words, colour = line, nil
		if type(line) == "table" then words, colour = line[1], line[2] end
		if type(words) == "string" and words ~= "" then
			n = n + 1
			local fs = card.lines[n]
			if not fs then
				fs = tipText(card, "sub", "regular")
				card.lines[n] = fs
			end
			fs.words = words
			fs:SetText(words)
			fs.hue = type(colour) == "string" and T.C[colour] and colour or "muted"
			fs:SetTextColor(T.RGB(fs.hue))
			fs:Show()
			shown[#shown + 1] = fs
		end
	end
	for i = n + 1, #card.lines do card.lines[i]:Hide() end
	card.shown = shown
	sizeTip(card)
	placeTip(card)
	card.age, card.settled = 0, 0
	card:Show()
	if not again then
		if type(T.Glide) == "function" and not next and not (type(T.ReduceMotion) == "function" and T.ReduceMotion()) then
			T.Glide(card, TIP.fade, tipFade)
		else
			if type(T.GlideStop) == "function" then T.GlideStop(card) end
			card:SetAlpha(1)
		end
	end
	return card
end

function T.TipHide(owner)
	local card = tipCard
	if card and (owner == nil or card.owner == owner) then hideCard(card) end
end

function T.TipOwner()
	local card = tipCard
	if card and card:IsShown() then return card.owner end
	return nil
end

-- (round 13) Once made the game's tooltip solid for the tips Wuber built on it. Every tip is the card now, which
-- is always solid, and the game's tooltip is left as the game draws it: this does nothing. The name stays.
function T.SolidTip() end

-- (design 4, quick win 7) frame.wuberWholes: the one-line labels (font strings) T.WholeOnHover registered on this frame.
-- The ones that are cut at this moment come FIRST in the card, whole (the first is the title, the others lines in
-- white), then the owner's own title (unless it is the same words) and its text. A frame with no T.Tip of its own
-- shows just the whole words, and nothing when none is cut.
local function showTip(frame)
	local tip = frame.wuberTip
	local title, text, anchor
	if tip then title, text, anchor = tipValue(tip.title, frame), tipValue(tip.text, frame), tip.anchor end
	if type(title) ~= "string" or title == "" then title = nil end
	local lines = {}
	if type(frame.wuberWholes) == "table" and type(T.CutOneLine) == "function" then
		local wholes = {}
		for _, fs in ipairs(frame.wuberWholes) do
			if Try(fs, "IsShown") ~= false and (tonumber(Try(fs, "GetAlpha")) or 1) > 0.01 and T.CutOneLine(fs) then
				wholes[#wholes + 1] = Try(fs, "GetText")
			end
		end
		if #wholes > 0 then
			for i = 2, #wholes do lines[#lines + 1] = { wholes[i], "white" } end
			if title and title ~= wholes[1] then lines[#lines + 1] = { title, "white" } end
			title = wholes[1]
		end
	end
	if not title then return end
	if type(text) == "string" and text ~= "" then
		lines[#lines + 1] = text
	elseif type(text) == "table" then
		for _, line in ipairs(text) do lines[#lines + 1] = line end
	end
	if T.TipShow(frame, title, lines, anchor) then frame.wuberTipShown = true end
end

local function hideTip(frame)
	if frame.wuberTipShown then
		frame.wuberTipShown = nil
		T.TipHide(frame)
	end
end

-- T.TipHook(frame): the tip's three hooks on frame, once, with no words of its own (T.Tip calls it; T.WholeOnHover
-- uses it so a frame with only whole labels shows the card too).
function T.TipHook(frame)
	if not frame or frame.wuberTipHooked or type(frame.HookScript) ~= "function" then return end
	frame.wuberTipHooked = true
	pcall(frame.HookScript, frame, "OnEnter", function(self) pcall(showTip, self) end)
	pcall(frame.HookScript, frame, "OnLeave", function(self) pcall(hideTip, self) end)
	pcall(frame.HookScript, frame, "OnHide", function(self) pcall(hideTip, self) end)
end

function T.Tip(frame, title, text, anchor)
	if not frame then return nil end
	frame.wuberTip = { title = title, text = text, anchor = anchor }
	T.TipHook(frame)
	return frame
end

-- (3.0.0) T.TipArea(parent, title, text[, over]) -> f: a tooltip on plain words or a picture in a card (over; else all of parent):
-- something the mouse can find where there is no button. It only looks: a click goes to what lies under it. Never over a button.
function T.TipArea(parent, title, text, over)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints(over or parent)
	T.Tip(f, title, text)
	local through = type(f.SetMouseClickEnabled) == "function" -- (else no tooltip rather than a dead spot)
	f:EnableMouse(through)
	if through then f:SetMouseClickEnabled(false) end -- (last: a game that turns the mouse on with the tooltip's script would have the click back)
	return f
end

-- The tip again, now (its words changed while the mouse is over it).
function T.RefreshTip(frame)
	if frame and frame.wuberTipShown then pcall(showTip, frame) end
end

---------------------------------------------------------------------------
-- Controls: Toggle, Slider, Segmented, Bar
---------------------------------------------------------------------------

-- Words or a glyph on a violet fill are ink, never white (white on violet is 2.8 to 1). onViolet(fill): is this fill
-- the theme's violet, drawn solid? litText(fill, text): the text colour to use on that fill.
local function onViolet(fill)
	if type(fill) == "string" then fill = T.C[fill] end
	local v = T.C.accent
	if type(fill) ~= "table" or (fill[4] or 1) < 0.9 then return false end
	return math.abs(fill[1] - v[1]) < 0.01 and math.abs(fill[2] - v[2]) < 0.01 and math.abs(fill[3] - v[3]) < 0.01
end
local function litText(fill, text)
	if onViolet(fill) then return "ink" end
	return text
end

-- what a slider, a bar or a set of choices runs in: on glass a quiet tint of it, on the older pages the "line" colour
local function paintTrack(pill) pill:SetColor(T.GlassWindow() and T.Look("track.fill") or "line") end
local function track(pill)
	paintTrack(pill)
	T.OnTheme(pill, paintTrack)
	return pill
end

-- T.Toggle(parent, on, onChange(on, t)): a 44 x 24 switch, violet when on, card2 when off. t:SetOn(on, animate), t.on.
-- (3.0.0) onChange may answer false: the change was refused and the switch goes back. As an offer (t:Offer) offer.on says
-- how it stands; the act gets offer.arg, so that holds what the click sets, and an act that answers false puts it back too.
-- t.onTurn(on): a click turned it, and nobody refused (for the row it stands in).
local function turn(t, change)
	local was = t.on
	t:SetOn(not was, true)
	if change() == false and t.on ~= was then t:SetOn(was, true) end
	if t.on ~= was and t.onTurn then t.onTurn(t.on) end
end
local TOGGLE_OFFER = {
	off = function(t) t:Repaint() end,
	run = turn,
}
local function toggleOffer(t, offer, mod)
	if offer and (offer.on and true or false) ~= t.on then t:SetOn(offer.on, true) end
	Offers.Offer(t, offer, mod)
	if not offer and t.wuberOffer.click == "offer" then t:SetScript("OnClick", t.ownClick) end -- (its own onChange again)
end
function T.Toggle(parent, on, onChange)
	local t = CreateFrame("Button", nil, parent)
	t:SetSize(44, 24)
	t.track = T.PillFill(t, "raised", 24, "ARTWORK", 0)
	t.knob = T.Circle(t, 18, "white", "OVERLAY")
	t.on = on and true or false
	t.pos = t.on and 1 or 0
	local function place(self, v)
		self.pos = v
		self.knob:ClearAllPoints()
		self.knob:SetPoint("CENTER", self, "LEFT", 12 + 20 * v, 0)
	end
	local function paint(self)
		-- pressed (T.Press): the violet a little darker, the off track a step lighter
		if not self.on and T.GlassWindow() then
			local r, g, b, a = T.RGB(T.Look("track.fill"))
			self.track:SetColor({ r, g, b, a * (self.inactive and 0.6 or self.wuberPressed and 2 or self.hover and 1.5 or 1) })
		elseif self.inactive then
			self.track:SetColor(self.on and shade("accent", 0, 0.35) or "raised")
		elseif self.wuberPressed then
			self.track:SetColor(self.on and shade("accent", -0.08) or shade("line", 0.06))
		else
			self.track:SetColor(self.on and "accent" or (self.hover and "line" or "raised"))
		end
		if T.GlassWindow() and T.IsLight() then self.knob:SetVertexColor(1, 1, 1, self.inactive and 0.7 or 1) -- ("white" is the ink there)
		else self.knob:SetVertexColor(T.RGB(self.inactive and "offText" or self.on and "white" or "muted")) end
	end
	t.Repaint = paint
	function t.SetOn(self, v, animate)
		self.on = v and true or false
		paint(self)
		local target = self.on and 1 or 0
		-- Not animated: still end any slide that is running, or it carries the knob to the old side.
		if animate then T.Tween(self, self.pos, target, place) else T.Tween(self, target, target, place) end
	end
	t:RegisterForClicks("LeftButtonUp")
	function t.ownClick(self)
		if self.inactive then return end
		W.Safe("toggle", turn, self, function() return onChange and onChange(self.on, self) end)
	end
	t:SetScript("OnClick", t.ownClick)
	t:SetScript("OnEnter", function(self) self.hover = true pcall(paint, self) end)
	t:SetScript("OnLeave", function(self) self.hover = nil pcall(paint, self) end)
	T.Press(t, { paint = function(self) paint(self) end }) -- the click is the press's, on mouse down
	t:SetOn(t.on)
	if type(T.OnTheme) == "function" then T.OnTheme(t, paint) end
	t.Fit = ownFit
	T.TakesOffers(t, TOGGLE_OFFER)
	t.Offer = toggleOffer
	return t
end

-- T.Slider(parent, width, opts): opts { min, max, step, value, onChange(v), format(v) -> text (only words: it is asked to measure too),
-- show(v) (the value drawn elsewhere as well),
-- live (default true: a drag commits 0.3 s after it rests; false: only when let go),
-- labelW (the value's room on the right, default 60; a long value such as "every 15 min" gives it more) }.
-- A real Slider (the game drags its thumb), drawn as a track, a violet fill, a knob and the
-- value on the right. The mouse wheel steps it only once it was clicked, until the mouse leaves
-- (before that the wheel scrolls the page). s:Set(v) changes it without onChange.
-- (3.0.0) s.holder is the frame to place, in a column too (s.holder:Fit): the value gets the room its widest words need, up to 60 percent.
function T.Slider(parent, width, opts)
	opts = opts or {}
	local lo, hi, step = opts.min or 0, opts.max or 1, opts.step or 0
	local labelW = tonumber(opts.labelW) or 60
	local trackW = width - labelW - 4
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, 24)
	local s = CreateFrame("Slider", nil, holder)
	s:SetSize(trackW, 24)
	s:SetPoint("LEFT", holder, "LEFT", 0, 0)
	Try(s, "SetOrientation", "HORIZONTAL")
	s:SetMinMaxValues(lo, hi)
	if step > 0 then
		Try(s, "SetValueStep", step)
		Try(s, "SetObeyStepOnDrag", true)
	end
	s.holder = holder
	s.track = CreateFrame("Frame", nil, s)
	s.track:SetSize(trackW, 6)
	s.track:SetPoint("LEFT", s, "LEFT", 0, 0)
	track(T.PillFill(s.track, "line", 6, "ARTWORK", 0))
	s.fill = CreateFrame("Frame", nil, s.track)
	s.fill:SetPoint("LEFT", s.track, "LEFT", 0, 0)
	s.fill:SetSize(6, 6)
	s.fillTex = T.PillFill(s.fill, "accent", 6, "ARTWORK", 1)
	-- S8 (round 9): the knob on a frame of its own above the track and its fill (child frames
	-- draw over their parent's textures, so the fill used to cut across a knob drawn on s)
	s.top = CreateFrame("Frame", nil, s)
	s.top:SetAllPoints(s)
	s.top:SetFrameLevel((tonumber(Try(s.fill, "GetFrameLevel")) or 0) + 1)
	s.halo = noGlow() -- (design 1) no halo round the knob
	s.knob = T.Circle(s.top, 18, "white", "OVERLAY")
	local function paintKnob() s.knob:SetVertexColor(T.RGB(T.GlassWindow() and T.IsLight() and "accent" or "white")) end -- ("white" is the ink there)
	paintKnob()
	T.OnTheme(s.knob, paintKnob)
	-- the game's own thumb (what you drag): the same white knob
	local thumb = s:CreateTexture(nil, "OVERLAY", nil, 1)
	thumb:SetTexture(T.MEDIA .. "circle")
	thumb:SetSize(18, 18)
	Try(s, "SetThumbTexture", thumb)
	s.thumb = thumb
	s.label = T.Text(holder, "sub", "white", "RIGHT", "bold")
	s.label:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
	s.label:SetWidth(labelW)
	local function snap(v)
		v = tonumber(v) or lo
		if step and step > 0 then v = lo + math.floor((v - lo) / step + 0.5) * step end
		if v < lo then v = lo elseif v > hi then v = hi end
		return v
	end
	local function paint(self, v)
		self.value = v
		local f = (hi > lo) and (v - lo) / (hi - lo) or 0
		local x = 9 + f * (trackW - 18)
		self.knob:ClearAllPoints()
		self.knob:SetPoint("CENTER", self.track, "LEFT", x, 0)
		self.halo:ClearAllPoints()
		self.halo:SetPoint("CENTER", self.knob, "CENTER")
		self.fill:SetWidth(math.max(6, x))
		self.label:SetText(opts.format and opts.format(v) or tostring(v))
		if opts.show then opts.show(v) end
	end
	local function commit(self)
		self.pending = nil
		if self.committed == self.value then return end
		self.committed = self.value
		if opts.onChange then
			local ok, err = pcall(opts.onChange, self.value, self)
			if not ok then W.Error("slider", err) end
		end
	end
	-- Set(v): show v without telling anyone
	function s.Set(self, v)
		v = snap(v)
		self.quiet = true
		pcall(self.SetValue, self, v)
		self.quiet = nil
		self.committed = v
		paint(self, v)
	end
	s:SetScript("OnValueChanged", function(self, v, userInput)
		local ok, err = pcall(function()
			v = snap(v)
			paint(self, v)
			if self.quiet then return end
			local token = {}
			self.pending = token
			if userInput and opts.live == false then return end -- on let go
			W.After(userInput and 0.3 or 0.05, function()
				if self.pending == token then commit(self) end
			end)
		end)
		if not ok then W.Error("slider", err) end
	end)
	-- the wheel steps a slider only after it was clicked (or dragged), until the mouse
	-- leaves it. Until then the slider takes no wheel, so the game sends the wheel to the page under
	-- it and the page scrolls: a wheel that passes over a slider never changes it.
	local function wheelOn(self, on)
		self.wheelOn = on and true or nil
		Try(self, "EnableMouseWheel", on and true or false)
	end
	wheelOn(s, false)
	s:SetScript("OnMouseWheel", function(self, delta)
		if not self.wheelOn then return end
		local d = (step and step > 0) and step or (hi - lo) / 20
		pcall(self.SetValue, self, snap((self.value or lo) + (tonumber(delta) or 0) * d))
	end)
	s:SetScript("OnMouseDown", function(self) wheelOn(self, true) end)
	s:SetScript("OnMouseUp", function(self)
		if self.pending then commit(self) end
	end)
	s:SetScript("OnEnter", function(self) self.halo:SetVertexColor(T.RGB("accent", 0.5)) end)
	s:SetScript("OnLeave", function(self) self.halo:SetVertexColor(T.RGB("accent", 0.25)) end)
	s:Set(opts.value or lo)
	Try(s, "HookScript", "OnLeave", function(self) wheelOn(self, false) end)
	local m, room = {}, labelW
	function s.Fit(self, w)
		local words = self.label.wuberText or ""
		if not moved(m, self, w, words) then return 24 end
		for _, v in ipairs({ words, opts.format and opts.format(lo) or lo, opts.format and opts.format(hi) or hi }) do
			room = math.max(room, math.ceil(T.FitWidth(self.label, tostring(v)))) -- (never less again: the track holds still under the mouse)
		end
		local had = labelW
		labelW = math.min(room, math.floor(w * 0.6))
		if had == labelW and self.laidW == w and near(tonumber(self:GetWidth()), trackW) then return 24 end -- (measured again, the same)
		self.laidW, width, trackW = w, w, w - labelW - 4
		holder:SetWidth(w)
		self:SetWidth(trackW)
		self.track:SetWidth(trackW)
		self.label:SetWidth(labelW)
		paint(self, self.value)
		return 24
	end
	function holder.Fit(_, w) return s:Fit(w) end
	holder.flowMin = 160
	return s
end

-- T.Segmented(parent, choices, value, onChange(value), width, height): a pill split into
-- choices ({ { value =, label =, tip = } }); the chosen one is violet with ink words. s:SetValue(v), s:Paint().
-- the chosen part is lit by its own opaque pill (b.chosen), shown or hidden; the parts'
-- own fills stay hidden. In the game a fill kept its alpha when the choice changed while it was not
-- drawn (a clear part stayed clear, a lit one turned solid white). Looks: s.onStyle (a T.PILL_STYLES
-- name; "chosen" by default, which is no pill style but the look below) and s.litFor(b) (a colour for the lit pill)
-- and s.onText (its words' colour); the other parts have muted words, white under the mouse. (design 1) Whatever
-- the caller asks, words on a violet lit pill are ink.
local SEG_CHOSEN = { bg = "accent", hover = "accent", press = "accent", text = "ink" }
local function segPaint(s)
	local st = STYLES[s.onStyle] or SEG_CHOSEN
	for _, b in ipairs(s.buttons) do
		local on = b.value == s.value
		b.fill:SetShown(false)
		b.chosen:SetShown(on)
		local lit
		if on then
			lit = s.litFor and s.litFor(b)
			if not lit then lit = b.pressed and st.press or (b.hover and st.hover or st.bg) end
			-- a violet look (the old "violet" pill style has its own hover and press shades): the one violet
			if st.bg == "accent" then lit = "accent" end
			b.chosen:SetColor(lit)
		end
		b.label:SetTextColor(T.RGB(on and litText(lit, s.onText or st.text) or (b.hover and "white" or "muted")))
	end
end

-- T.Segmented(parent, choices, value, onChange, width, height, opts): opts.byLabel = true sizes the segments by
-- their labels (each one's text plus its pill padding, the spare width shared evenly) instead of equal widths,
-- so a long label is not cut beside short ones; opts.pad overrides the horizontal padding per side (default ph/2).
-- opts.quiet = true: the dark track of a control that lies on a map or a picture.
-- (3.0.0) s:Fit(width): equal parts while every label fits its own, else each as wide as its label needs, else one under
-- the other (their words may wrap there), so nothing is ever cut.
local function segFit(s, width)
	local n, ph, side, gap = #s.buttons, s.partH, s.sidePad, 4
	local words = ""
	for i, b in ipairs(s.buttons) do words = words .. "\1" .. (b.label.wuberText or "") end
	if not moved(s.fitted, s, width, words) and near(tonumber(s:GetWidth()), width) then return s.fitted.height end
	local need, sum, most, inner = {}, 0, 0, width - 4
	for i, b in ipairs(s.buttons) do
		need[i] = math.ceil(T.FitWidth(b.label, b.label.wuberText or "")) + 2 * side + 2
		sum, most = sum + need[i], math.max(most, need[i])
	end
	local stacked, x, y = sum > inner, 2, 2
	-- (measured again after every text refresh; where all ask for what they asked before, nothing is moved)
	local laid = not stacked and width .. "|" .. ph .. "|" .. table.concat(need, "|") or nil
	if laid and s.laid == laid and near(tonumber(s:GetWidth()), width) then return s.fitted.height end
	s.stacked, s.laid = stacked, laid
	for i, b in ipairs(s.buttons) do
		b:ClearAllPoints()
		if stacked then
			b:SetPoint("TOPLEFT", s, "TOPLEFT", 2, -y)
			y = y + b:Fit(inner) + gap
		else
			local w = most * n <= inner and inner / n or need[i] + (inner - sum) / n
			b:SetPoint("LEFT", s, "LEFT", x, 0)
			b:SetHeight(ph)
			b:SetWidth(w)
			x = x + w
		end
		b.chosen:SetHeight(b:GetHeight())
	end
	local h = stacked and y - gap + 2 or ph + 4
	s.fitted.height = h
	s:SetSize(width, h)
	s.bg:SetHeight(h)
	for _, b in ipairs(s.buttons) do b.chosen:SetHeight(b:GetHeight()) end -- (its corner is the track's)
	return h
end
local function segNeed(s)
	local sum, most = 4, 0
	for _, b in ipairs(s.buttons) do
		local w = math.ceil(T.FitWidth(b.label, b.label.wuberText or "")) + 2 * s.sidePad + 2
		sum, most = sum + w, math.max(most, math.ceil(longest(b.label, b.label.wuberText or "")) + 2 * s.sidePad + 6)
	end
	return sum, most
end
function T.Segmented(parent, choices, value, onChange, width, height, opts)
	height = height or 30
	local s = CreateFrame("Frame", nil, parent)
	s:SetSize(width, height)
	s.bg = track(T.PillFill(s, "line", height, "BACKGROUND", 0))
	if type(T.OnTheme) == "function" then T.OnTheme(s, segPaint) end
	s.buttons = {}
	local n = #choices
	local bw = (width - 4) / math.max(1, n)
	local ph = height - 4 -- the pill's own label size (T.Pill) and its padding of half its height each side
	local sidePad = (type(opts) == "table" and tonumber(opts.pad)) or (ph / 2)
	local stacked, gap = false, 4
	local widths = {}
	if type(opts) == "table" and opts.byLabel then
		local need, sum = {}, 0
		for i, ch in ipairs(choices) do
			need[i] = (tonumber(T.MeasureText(ch.label, pillText(ph))) or 0) * 1.05 + sidePad * 2 + 2
			sum = sum + need[i]
		end
		-- (text fit) each segment also asks the game's measure (T.FitWidth), and the set grows to hold them (every language)
		do
			sum = 0
			for i, ch in ipairs(choices) do
				need[i] = math.max(need[i], (tonumber(T.FitWidth(nil, ch.label, pillText(ph))) or 0) + sidePad * 2 + 2)
				sum = sum + need[i]
			end
			if sum > width - 4 then
				if opts.stackIfTight then
					stacked = true
					local sh = 4 + n * ph + math.max(0, n - 1) * gap
					s:SetSize(width, sh)
					s.bg:SetHeight(sh)
				else
					width = math.ceil(sum + 4)
					s:SetWidth(width)
				end
			end
		end
		if not stacked then
			local spare = (width - 4 - sum) / math.max(1, n)
			for i = 1, n do widths[i] = spare >= 0 and need[i] + spare or need[i] * (width - 4) / sum end
		end
	end
	local x = 2
	for i, ch in ipairs(choices) do
		local bw_i = stacked and (width - 4) or (widths[i] or bw)
		local b = T.Pill(s, ch.label, "ghost", bw_i, ph)
		if sidePad ~= ph / 2 then
			b.label:ClearAllPoints()
			b.label:SetPoint("LEFT", b, "LEFT", sidePad, 0)
			b.label:SetPoint("RIGHT", b, "RIGHT", -sidePad, 0)
			b.label.wuberRoom = bw_i - sidePad * 2
			b.label:SetText(ch.label or "")
		end
		-- (text fit) a segment never grows into its neighbour: its box is its own width (it wraps, shrinks or reports)
		T.Box(b.label, b, { min = bw_i, grow = false, pad = sidePad * 2 })
		if stacked then
			b:SetPoint("TOPLEFT", s, "TOPLEFT", 2, -(2 + (i - 1) * (ph + gap)))
		else
			b:SetPoint("LEFT", s, "LEFT", x, 0)
			x = x + bw_i
		end
		b.value = ch.value
		b:HookScript("OnClick", function(self)
			if s.value == self.value then return end
			s:SetValue(self.value)
			if onChange then
				local ok, err = pcall(onChange, self.value, s)
				if not ok then W.Error("choice", err) end
			end
		end)
		if ch.tip then T.Tip(b, ch.label, ch.tip) end
		b.fill:SetShown(false)
		b.chosen = T.PillFill(b, "accent", height - 4, "BACKGROUND", 0, nil, true)
		b.chosen.outer = s.bg
		b.chosen:SetHeight(b:GetHeight())
		for _, ev in ipairs({ "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp" }) do
			b:HookScript(ev, function() pcall(segPaint, s) end)
		end
		s.buttons[i] = b
	end
	s.onStyle = "chosen"
	if type(opts) == "table" and opts.quiet then
		local function paintQuiet(bg) bg:SetColor(T.GlassWindow() and T.Look("track.solid") or "panel") end
		paintQuiet(s.bg)
		T.OnTheme(s.bg, paintQuiet)
		s.onStyle = "violet"
	end
	s.partH, s.sidePad, s.fitted, s.Fit = ph, sidePad, {}, segFit
	function s.Stands(self) -- (only in a T.Column's row: what it asks for, and one label under the other)
		self.flowNeed = function() return (segNeed(self)) end
		self.flowMin = function() return (select(2, segNeed(self))) end
	end
	function s.Paint(self) segPaint(self) end
	function s.SetValue(self, v)
		self.value = v
		for _, b in ipairs(self.buttons) do
			b:SetStyle(b.value == v and self.onStyle or "ghost")
		end
		segPaint(self)
	end
	s:SetValue(value)
	return s
end

-- T.Bar(parent, width, height, colour): a progress bar, violet unless a colour is given; b:SetValue(0..1, animate).
function T.Bar(parent, width, height, colour)
	height = height or 8
	local b = CreateFrame("Frame", nil, parent)
	b:SetSize(width, height)
	track(T.PillFill(b, "line", height, "BACKGROUND", 0))
	b.fill = CreateFrame("Frame", nil, b)
	b.fill:SetPoint("LEFT", b, "LEFT", 0, 0)
	b.fill:SetSize(height, height)
	b.fillTex = T.PillFill(b.fill, colour or "accent", height, "ARTWORK", 0)
	b.shine = noGlow() -- (design 1) a flat fill: no shine across the bar
	b.cur = 0
	local function apply(self, v)
		self.cur = v
		self.fill:SetWidth(math.max(height, width * v))
		if v <= 0 then self.fill:Hide() else self.fill:Show() end
	end
	function b.SetValue(self, v, animate)
		v = tonumber(v) or 0
		if v < 0 then v = 0 elseif v > 1 then v = 1 end
		if animate then T.Tween(self, self.cur, v, apply) else T.Tween(self, v, v, apply) end
	end
	function b.SetColor(self, c) self.fillTex:SetColor(c) end
	function b.Fit(self, w)
		if not near(w, width) then
			width = w
			self:SetWidth(w)
			apply(self, self.cur)
		end
		return height
	end
	b:SetValue(0)
	return b
end

---------------------------------------------------------------------------
-- Glow and effects helpers (prominence)
---------------------------------------------------------------------------

-- (Design 1) No coloured glow: both helpers draw nothing. They still return an object with the methods
-- their callers use (g:SetColor(c, a), g:SetAlpha(a), g:SetShown(on)), which makes no texture.
function T.OuterGlow(frame, colour, alpha, reach)
	return noGlow()
end

function T.EdgeGlow(frame, colour, alpha)
	return noGlow()
end

-- (Design 1) The one glow that is still drawn: the driver's big button tells its state by the colour of its
-- outer glow, and that button keeps today's look until its own redesign. Nothing else may call this.
-- g:SetColor(c, a), g:SetAlpha(a), g:SetShown(on).
function T.StateGlow(frame, colour, alpha, reach)
	reach = reach or 14
	local g = T.NineSlice(frame, "shadow", 26, 31 / 64, "BACKGROUND", -7, reach)
	for _, t in pairs(g.parts) do Try(t, "SetBlendMode", "ADD") end
	g:SetColor(colour or "accent", alpha or 0.5)
	return g
end

-- The effects setting: "full", "light" or "off".
function T.FxLevel()
	if T.ReduceMotion and T.ReduceMotion() then return "off" end -- (#305) Reduce motion: no moving effects
	local v = W.db and W.db.fx
	if v == "off" or v == "light" then return v end
	return "full"
end

-- (3.0.0) T.MayMove([frame]) -> "full", "calm" or "off": may anything move, glow or play here now? One question that counts
-- the effects setting, Reduce motion, a fight, and whether frame is on screen at all.
function T.MayMove(frame)
	local level = T.FxLevel()
	if level == "off" or W.InCombat() or (frame ~= nil and Try(frame, "IsVisible") ~= true) then return "off" end
	return level == "light" and "calm" or "full"
end

-- A frame from W.FX (fn = "Crown", "Badge" or "Flipbook"), else nil. Never raises.
function T.FxFrame(fn, ...)
	local fx = W.FX
	if type(fx) ~= "table" or type(fx[fn]) ~= "function" then return nil end
	local ok, f = pcall(fx[fn], ...)
	if not ok then
		W.Error("FX." .. fn, f)
		return nil
	end
	if type(f) == "table" and type(f.SetPoint) ~= "function" and type(f.frame) == "table" then f = f.frame end
	if type(f) ~= "table" or type(f.SetPoint) ~= "function" then return nil end
	return f
end

-- The creator's or VIG's crown at size on parent: W.FX.Crown, else the plain crown glyph in gold.
-- Returns a frame (pos it with SetPoint).
function T.Crown(parent, size, seed, look)
	local f = T.FxFrame("Crown", parent, size, seed, look)
	if f then return f end
	f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.icon = T.Icon(f, "crown", size, "gold", "ARTWORK")
	f.icon:SetPoint("CENTER", f, "CENTER")
	f.plain = true
	return f
end

-- The still, face-on icon of a badge id: Media\badge_<id> (64 x 64, full colour, one small file that
-- loads at once), or nil for an id that is not in W.BADGES. on a driver card the
-- spinning sheet could be caught edge-on or still loading and read as a plain white blob.
function T.BadgeTexture(id)
	if type(id) ~= "string" or id == "" then return nil end
	local list = type(W.BADGES) == "table" and W.BADGES or {}
	for _, b in ipairs(list) do
		if type(b) == "table" and b.id == id then return T.MEDIA .. (W.Str(b.texture) or ("badge_" .. id)) end -- Media/badge_<id>.tga (tests/fx/badge_test.lua checks every file)
	end
	return nil
end

-- T.SetBadgeIcon(tex, id[, gold]) -> drawn: the still icon of a badge id on a texture; gold: the VIG's gold one when there is.
function T.SetBadgeIcon(tex, id, gold)
	local path = T.BadgeTexture(id)
	if not path then return false end
	local fx = W.FX
	if gold and type(fx) == "table" and type(fx.BADGE_IDS) == "table" and type(fx.FrameCoords) == "function" then
		for n, bid in ipairs(fx.BADGE_IDS) do
			if bid == id then
				tex:SetTexture(T.MEDIA .. "fx\\marks_gold")
				tex:SetTexCoord(fx.FrameCoords("marks_gold", n - 1))
				return true
			end
		end
	end
	tex:SetTexture(path)
	tex:SetTexCoord(0, 1, 0, 1)
	return true
end

-- A driver badge (W.BADGES id) at size on parent. still: the face-on icon (T.BadgeTexture) and no
-- effect sheet (driver cards); else W.FX.Badge (spins), else the same icon, else a plain star token.
-- gold: the VIG gold sheet cell (marks_gold.tga) when true.
function T.DriverBadge(parent, id, size, still, gold)
	if type(id) ~= "string" or id == "" then return nil end
	local useGold = gold == true
	local path = T.BadgeTexture(id)
	local f = not (still and path) and T.FxFrame("Badge", parent, id, size, useGold) or nil
	if f then return f end
	if path then
		f = CreateFrame("Frame", nil, parent)
		f:SetSize(size, size)
		f.icon = f:CreateTexture(nil, "ARTWORK")
		f.icon:SetAllPoints(f)
		T.SetBadgeIcon(f.icon, id, useGold)
		f.plain = true
		return f
	end
	f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.disc = T.Circle(f, size, "panel", "ARTWORK")
	f.disc:SetPoint("CENTER", f, "CENTER")
	f.icon = T.Icon(f, "star", math.floor(size * 0.62), "glow", "OVERLAY")
	f.icon:SetPoint("CENTER", f, "CENTER")
	f.plain = true
	return f
end

---------------------------------------------------------------------------
-- Pioneers: Wuber's first riders and drivers, from the shipped lists only (W.PioneerKind).
-- Cosmetic: a small pin disc by the name and one tooltip line. The founder look wins: a founder
-- gets no Pioneer badge. With the shipped (empty) lists nothing is ever made.
---------------------------------------------------------------------------

T.PIONEER = W.LWords(function() return {
	rider = { tip = W.L["Pioneer: one of Wuber's first riders"], word = W.L["Pioneer"], colour = "glow" },
	driver = { tip = W.L["Pioneer Driver: one of Wuber's first drivers"], word = W.L["Pioneer Driver"], colour = "teal" },
} end)

-- "rider", "driver" or nil for a name or key: the Pioneer look to show (a founder: nil).
function T.PioneerLook(nameOrKey)
	if nameOrKey == nil or type(W.PioneerKind) ~= "function" then return nil end
	local ok, kind = pcall(W.PioneerKind, nameOrKey)
	if not ok or (kind ~= "rider" and kind ~= "driver") then return nil end
	local okc, founder = pcall(W.IsCreator, nameOrKey)
	if okc and founder == true then return nil end
	return kind
end

-- Tooltip line for a Pioneer, including claim number when listed for a driver.
function T.PioneerTip(nameOrKey, kind)
	kind = kind or T.PioneerLook(nameOrKey)
	local spec = kind and T.PIONEER[kind] or nil
	if not spec then return nil end
	if kind == "driver" and nameOrKey ~= nil and type(W.PioneerNo) == "function" then
		local ok, no = pcall(W.PioneerNo, nameOrKey)
		if ok and type(no) == "number" and no > 0 then
			return W.Lf("Pioneer Driver No. %d: one of Wuber's first drivers", no)
		end
	end
	return spec.tip
end

-- Short label for a Pioneer, including claim number when listed for a driver.
function T.PioneerLabel(nameOrKey, kind)
	kind = kind or T.PioneerLook(nameOrKey)
	local spec = kind and T.PIONEER[kind] or nil
	if not spec then return nil end
	if kind == "driver" and nameOrKey ~= nil and type(W.PioneerNo) == "function" then
		local ok, no = pcall(W.PioneerNo, nameOrKey)
		if ok and type(no) == "number" and no > 0 then
			return W.Lf("Pioneer Driver No. %d", no)
		end
	end
	return spec.word
end

-- A Pioneer badge (kind "rider" / "driver") at size: a dark disc, a ring and the Wuber pin in the
-- kind's colour, with its tooltip. mouse: takes the mouse (its own tooltip; off on rows and pins,
-- whose tooltip has the line). b:SetKind(kind, nameOrKey) repaints it.
function T.PioneerBadge(parent, kind, size, mouse)
	size = size or 16
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.disc = T.Circle(f, size, "panel", "ARTWORK")
	f.disc:SetPoint("CENTER", f, "CENTER")
	f.ring = T.Icon(f, "ring", size, "white", "ARTWORK") -- (T.Icon: a theme repaints it, as it does the pin)
	Try(f.ring, "SetDrawLayer", "ARTWORK", 1)
	f.ring:SetPoint("CENTER", f, "CENTER")
	f.icon = T.Icon(f, "pin", math.floor(size * 0.62), "white", "OVERLAY")
	f.icon:SetPoint("CENTER", f, "CENTER")
	function f.SetKind(self, k, nameOrKey)
		local look = T.PIONEER[k] or T.PIONEER.rider
		self.kind = T.PIONEER[k] and k or "rider"
		self.pioneerKey = nameOrKey
		self.pioneerNo = self.kind == "driver" and nameOrKey ~= nil and type(W.PioneerNo) == "function" and W.PioneerNo(nameOrKey) or nil
		self.ring:SetVertexColor(T.RGB(look.colour))
		self.icon:SetVertexColor(T.RGB(look.colour))
		self.tipText = T.PioneerTip(nameOrKey, self.kind) or look.tip
	end
	f:SetKind(kind)
	f:EnableMouse(mouse == true)
	T.Tip(f, function(self) return self.tipText end)
	return f
end

-- Shows the Pioneer badge owner[field] for kind (made on first use, repainted when the kind
-- or player key changes), or hides it (kind nil). Returns the badge when shown. The caller places it.
function T.ShowPioneer(owner, field, kind, size, parent, mouse, nameOrKey)
	local b = owner[field]
	if not T.PIONEER[kind or ""] then
		if b then b:Hide() end
		return nil
	end
	if not b then
		b = T.PioneerBadge(parent or owner, kind, size, mouse)
		owner[field] = b
		if nameOrKey ~= nil then b:SetKind(kind, nameOrKey) end
	else
		local no = kind == "driver" and nameOrKey ~= nil and type(W.PioneerNo) == "function" and W.PioneerNo(nameOrKey) or nil
		if b.kind ~= kind or b.pioneerKey ~= nameOrKey or b.pioneerNo ~= no then
			b:SetKind(kind, nameOrKey)
		end
	end
	b:Show()
	return b
end

-- Rider levels: 1 Bronze, 2 Silver, 3 Gold. medal: the level's own medal in Media (2.6.0, the flat phone look).
T.TIER = W.LWords(function() return {
	[0] = { name = W.L["New rider"], colour = "muted" },
	{ name = W.L["Bronze"], colour = hex("D08A55"), from = 3, medal = "tier_bronze" },
	{ name = W.L["Silver"], colour = hex("C9CEDF"), from = 10, medal = "tier_silver" },
	{ name = W.L["Gold"], colour = "gold", from = 25, medal = "tier_gold" },
} end)

-- for Theme.Forms (it asks for them when a part is measured)
Mod.Moved, Mod.Near, Mod.Stuck, Mod.Longest, Mod.LinesIn = moved, near, stuck, longest, linesIn
Mod.Most, Mod.InPlace, Mod.Relay, Mod.Tell = most, inPlace, relay, tell
Mod.Small, Mod.SmallOwn, Mod.OwnFit, Mod.Corners = small, smallOwn, ownFit, corners
