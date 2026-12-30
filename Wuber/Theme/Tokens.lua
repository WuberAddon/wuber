-- Module: Theme.Tokens
-- Purpose: media paths, fonts, sizes, palette (T.C, T.Hex, T.RGB), T.Try, text and fonts (T.SetFont, T.Text,
--   T.Fit, T.MeasureText), textures, nine-slices, pill fills, T.Card, themes, the look table and readable glass.
-- API: W.Theme, T.MEDIA, T.FONTS, T.FONT, T.SIZE, T.WEIGHT, T.SCALE, T.Snap, T.READABLE, T.DrawnSize, T.Hex, T.C, T.C.open, T.C.green, T.RGB, T.RAMP, T.RampRGB, T.Code, T.THEMES, T.THEME_ORDER, T.DEFAULT_THEME, T.ThemeId, T.ThemeInfo, T.ApplyTheme, T.SetTheme, T.OnTheme, T.RegisterBackdrop, T.SetBackdropHidden,
--   T.Try, T.allText, T.RefreshTextUnder, T.RefreshOne, T.RefreshText, T.RefreshTextSoon, T.RefreshPending, T.RefreshWaiting, T.Resized, T.scaleHost,
--   T.REFRESH_CHUNK (script time: a refresh sets the hidden strings again a few each frame), T.RefreshShown, T.layoutHold, T.HoldLayout,
--   T.LayoutsHeld (speed: the refreshes lay each list card out once), T.textEpoch, T.FONT_WAIT, T.WatchFont,
--   T.SetFont, T.LEADING, T.Spacing, T.WorldText, T.OwnFont, T.MeasureText, T.TextWidth, T.LookAgain,
--   T.FIT, T.fitFails, T.GameWidth, T.FitWidth, T.Box, T.Reserve, T.ReservePending, T.FitReport, T.Fit, T.Lines, T.Text, T.ATLAS, T.SetIcon, T.Tex, T.Icon, T.Circle, Slice:SetColor, Slice:SetShown, Slice:SetAlpha,
--   T.NineSlice, T.Rounded, Pill3:SetColor, Pill3:SetHeight, Pill3:SetShown, T.PillFill, T.Card, T.CORNER,
--   T.SHARE_SHORT, T.SHARE_TALL, T.ScreenSize, T.Roomy, T.ScreenShare ((2.6.5) the share of a small game window a big piece may take),
--   T.GLASS_MAX, T.GLASS_DEFAULT, T.glassK, T.IsLiving, T.GlassSetting, T.GlassPercent, T.Glass, T.RefreshGlass, T.SetGlass ((2.9.1) Glass: see-through card fills under a living skin),
--   T.Look, T.LOOKS, T.LOOK_ORDER, T.DEFAULT_LOOK, T.IsKind ((3.0.0) the look table: how the parts are drawn, by name),
--   T.SetLook, T.LookId, T.LookInfo, T.LookRange, T.SetLookValue, T.SaveLook, T.DropLook (the look a character wears, and the player's own),
--   T.Contrast, T.GlassWindow (words that read on glass), T.Surface, Shape:SetColor, Shape:Fit, Surface:Paint, Surface:SetKind,
--   Surface:SetShown (a card kind drawn on any frame), T.ART, T.PICTURES, T.HasArt, T.SheetAt, T.PixelScale (the new pictures),
--   T.Edge, T.Wash (a thin line or a fill of the look's corner on any frame), Shape:Fade, T.Hairline, T.Glyph (cut to the pixel)
-- Internals: hex, MISSING, method, drawn, Mod.FONT_W (the width table), Mod.ACCENT_W, Mod.follow, laid, fade, newShape, softShadow, refitAll
-- Uses: (none)
-- Later: (none)
-- Events: listens login, On PLAYER_ENTERING_WORLD, On PLAYER_REGEN_ENABLED, On UI_SCALE_CHANGED, On DISPLAY_SIZE_CHANGED; fires FONT_READY, TEXT_SCALE
-- Standalone: no
-- Test: tests/theme/tokens_test.lua
-- From: Theme.lua 1-504 (Wuber 2.2.1)
--
-- Wuber: the look. Colours, fonts, the generated textures in Media/, and small builders
-- (cards, pill buttons, chips, icons) plus animation helpers, shared by UI.lua, Map.lua and
-- Driver.lua so every screen looks the same. Nothing here talks to the network.

local _, W = ...
local Mod = W.Module("Theme.Tokens", {})

local T = {}
W.Theme = T

T.MEDIA = "Interface\\AddOns\\Wuber\\Media\\"
-- Inter (SIL Open Font License, Media/fonts/OFL.txt): three Latin-only files with equal-width digits, made by
-- tools/fonts/make_inter.py from Inter's release. Arial Narrow if it can't be loaded.
T.FONTS = {
	regular = T.MEDIA .. "fonts\\Inter-Regular.ttf",
	medium = T.MEDIA .. "fonts\\Inter-Medium.ttf",
	bold = T.MEDIA .. "fonts\\Inter-Bold.ttf",
}
T.FONT = "Fonts\\ARIALN.TTF"
-- (localisation) Inter is Latin-only: on a Russian, Korean or Chinese client the text takes the client's own font
-- (W.Locale.font, Core/Locale.lua), and Inter stays off (T.poppins = false: measured by the game, as with Arial).
if W.Locale and type(W.Locale.font) == "string" then
	T.FONT = W.Locale.font
	T.poppins = false
end
-- (design round 3) Seven text sizes and no others. A call site names one ("body"), never a number.
-- small and price are older names for sub and title, kept for callers.
T.SIZE = { hero = 40, display = 28, title = 22, heading = 17, body = 14, sub = 12, caption = 11, small = 12, price = 22 }
-- the weight each size gets unless asked otherwise
T.WEIGHT = {
	hero = "bold", display = "bold", title = "bold", heading = "bold", price = "bold",
	body = "medium", caption = "medium", sub = "regular", small = "regular",
}
-- The scale, smallest first. A number that still reaches the theme (a computed size, a label T.Fit shrinks,
-- an older caller) is drawn and measured at the scale size T.Snap gives it: up to 11 is 11 (the floor),
-- 12 is 12, 13 to 15 is 14, 16 to 19 is 17, 20 to 23 is 22, 24 to 34 is 28, anything larger is 40.
T.SCALE = { 11, 12, 14, 17, 22, 28, 40 }
local SNAP_UPTO = { 11, 12, 15, 19, 23, 34 }
local snapped = {} -- (the few sizes asked for are asked for again and again)
function T.Snap(px)
	local at = snapped[px]
	if at then return T.SCALE[at] end
	px = tonumber(px)
	if not px then return T.SIZE.body end
	at = #T.SCALE
	for i = 1, #SNAP_UPTO do
		if px <= SNAP_UPTO[i] then at = i break end
	end
	snapped[px] = at
	return T.SCALE[at]
end

---------------------------------------------------------------------------
-- Colours: { r, g, b, a }
---------------------------------------------------------------------------

local function hex(h, a)
	return {
		tonumber(h:sub(1, 2), 16) / 255,
		tonumber(h:sub(3, 4), 16) / 255,
		tonumber(h:sub(5, 6), 16) / 255,
		a or 1,
	}
end
T.Hex = hex

-- the author's logo: night-sky violet and gold. Names are roles, so every screen stays in step.
T.C = {
	black = hex("0B0B16"),       -- the window: deep night
	nightTop = hex("141228"),    -- the top of the window's gradient
	panel = hex("181630"),       -- sheets and panels
	card = hex("211E3B"),        -- cards, rows, fields, chips at rest
	hover = hex("2A2748"),       -- card2: a card under the mouse or pressed (the same colour as raised)
	line = hex("333154"),        -- lines and dividers
	raised = hex("2A2748"),      -- card2: a switch that is off, step dots, the second button
	white = hex("F2EEFF"),       -- main text
	ink = hex("1D1B31"),         -- text on gold and on violet (never white on violet: 2.8 to 1)
	muted = hex("ABA5C9"),       -- secondary text: lavender grey (S12: a touch brighter than 9A93B8)
	accent = hex("A974F5"),      -- violet, ONE colour under three names: what is chosen, progress, links
	glow = hex("A974F5"),        -- the same violet ("Open", highlights)
	magenta = hex("A974F5"),     -- the same violet (once the hot edge of glows)
	teal = hex("33E0CC"),        -- the Pioneer Driver badge only
	gold = hex("F9C53E"),        -- prices and the one main button of a screen (and the Founder badge)
	goldLight = hex("FFD866"),
	goldPress = hex("E0AE2E"),
	goldDeep = hex("B1873F"),    -- no longer drawn by the theme (the name stays for old callers)
	amber = hex("F9A23E"),       -- the driver's big button and the VIG badge / tooltip line; a warning is red
	off = hex("8B83AC"),         -- paused, off (4.5:1 on a card)
	offText = hex("8F89AD"),     -- S12: a disabled button's label (readable on a card, still quiet)
	red = hex("FF5C7A"),         -- errors and warnings (the one warning colour)
	shadow = hex("000000", 0.6),
}
T.C.open = T.C.glow
T.C.green = T.C.glow -- "open" was green once: it is violet now
T.C.helperRed = T.C.red
T.C.helperAmber = T.C.amber
T.C.helperGreen = hex("33E07A")

-- A colour by name or table -> r, g, b, a. Unknown: white.
function T.RGB(c, alpha)
	if c == false then return 1, 1, 1, 0 end -- (a look's "no line": nothing to see, at whatever strength)
	if type(c) == "string" then c = T.C[c] end
	if type(c) ~= "table" then c = T.C.white end
	return c[1] or 1, c[2] or 1, c[3] or 1, alpha or c[4] or 1
end

-- (design round 4, F) the chart ramp: ONE violet from faint to strong for every bar and square (an amount is
-- not a price, so no gold). Each step is the violet token at that strength over the card colour, opaque, so a
-- chart square is the same colour on any card. T.RampRGB(i) = r, g, b of step i (1 faintest .. #T.RAMP strongest).
T.RAMP = { 0.32, 0.52, 0.74, 1.0 } -- (on glass a fainter first step looks like the empty ones)
function T.RampRGB(i)
	local a = T.RAMP[math.max(1, math.min(#T.RAMP, math.floor(tonumber(i) or 1)))]
	local c, v = T.C.card, T.C.accent
	return c[1] + (v[1] - c[1]) * a, c[2] + (v[2] - c[2]) * a, c[3] + (v[3] - c[3]) * a
end

-- "|cffRRGGBB" for inline colour codes
function T.Code(c)
	local r, g, b = T.RGB(c)
	return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

---------------------------------------------------------------------------
-- Calling a method the client may not have (never raises)
---------------------------------------------------------------------------

local function invoke(obj, method, ...)
	local f = obj[method]
	if type(f) ~= "function" then return nil end
	return f(obj, ...)
end

function T.Try(obj, method, ...)
	if obj == nil then return nil end
	local ok, a, b, c, d = pcall(invoke, obj, method, ...)
	if ok then return a, b, c, d end
	return nil
end
local Try = T.Try

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------

local function fontSize(size)
	size = T.SIZE[size] or size -- (a name, or a number as it is)
	local at = snapped[size]
	return at and T.SCALE[at] or T.Snap(tonumber(size) or T.SIZE.body)
end

-- S12 (round 9): the smallest text drawn a notch larger, in this one place. Every size the code
-- asks for (and remembers, and fits with) stays the size it asked for; only the drawn and
-- measured size of text under T.READABLE.under px grows by T.READABLE.by (so 9 draws at 10, 10
-- at 11; 11 and up as asked). T.DrawnSize(size) answers it.
-- (design round 3) Every size is on the scale now and the scale starts at 11, so nothing is under 11 and the
-- notch adds nothing; the name and T.DrawnSize stay for callers.
T.READABLE = { under = 11, by = 1 }
local function drawn(px)
	local r = T.READABLE
	local under = r and r.under
	if under and px < under then return px + (r.by or 0) end
	return px
end
function T.DrawnSize(size) return drawn(fontSize(size)) end

-- (design round 1) Line spacing: the gap between the lines of a wrapped label is T.LEADING x its drawn size,
-- in whole units (13 gets 4, 11 gets 3). T.SetFont sets it on every label. A label of n lines is
-- n x T.DrawnSize(size) + (n - 1) x T.Spacing(size) tall; one line is as tall as it was.
T.LEADING = 0.3
function T.Spacing(size) return math.floor(drawn(fontSize(size)) * T.LEADING + 0.5) end

local MISSING = {}
local function method(obj, name, ...)
	local f = obj[name]
	if type(f) ~= "function" then return MISSING end
	return f(obj, ...)
end

-- Whether fs now has the font (GetFont says so where the client has it).
local function setFile(fs, path, px)
	local ok, res = pcall(method, fs, "SetFont", path, px, "")
	if not ok or res == MISSING or res == false then return false end
	local okGet, file = pcall(method, fs, "GetFont")
	if okGet and file ~= MISSING then return file ~= nil end
	return true
end

-- Every Wuber font string (weak), for T.RefreshText.
T.allText = setmetatable({}, { __mode = "k" })

-- RefreshTextUnder(frame): RefreshText for the strings inside one frame only.
-- (speed, job 2749) Re-setting many labels at once (the refreshes below) holds the list cards' layout (Theme.Forms,
-- Group:Layout asks T.HoldLayout) until the end: each card is laid out once with its final words, not once per label
-- it holds (40 rows on Home were 2 x 40 full card layouts per refresh). What is drawn at the end is the same.
T.layoutHold = 0
local held = { list = {}, set = {} }
function T.HoldLayout(group)
	if T.layoutHold <= 0 or group == nil then return false end
	if not held.set[group] then
		held.set[group] = true
		held.list[#held.list + 1] = group
	end
	return true
end
T.textEpoch = 0 -- (speed) counts the text refreshes: a list row laid out before one is laid out again (Forms rowLayout)
local function layoutsHeld(fn, ...)
	if T.layoutHold <= 0 then T.textEpoch = T.textEpoch + 1 end
	T.layoutHold = T.layoutHold + 1
	local ok, err = pcall(fn, ...)
	T.layoutHold = T.layoutHold - 1
	if T.layoutHold <= 0 then
		T.layoutHold = 0
		local list = held.list
		held.list, held.set = {}, {}
		for _, g in ipairs(list) do
			if type(g.Layout) == "function" then pcall(g.Layout, g) end
		end
	end
	if not ok then error(err, 0) end
end
T.LayoutsHeld = layoutsHeld

-- Text set before the game had loaded the addon font (built while hidden, at login) can be drawn at a
-- tiny size and stays that way until it is set again. RefreshText re-applies each string's
-- font and text: run when the window first shows, and shortly after.
function T.RefreshOne(fs)
		local px, weight = fs.wuberPx, fs.wuberWeight
		if px then
			local wasFitting = fs.wuberFitting
			fs.wuberFitting = true
			pcall(T.SetFont, fs, px, weight)
			fs.wuberFitting = wasFitting
			-- (a box being typed in is not written anew: its cursor would jump to the end. T.Field does it when the cursor leaves)
			if type(fs.HasFocus) == "function" and Try(fs, "HasFocus") == true then fs.wuberStale = true return end
			fs.wuberStale = nil
			local ok, text = pcall(fs.GetText, fs)
			if ok and type(text) == "string" and text ~= "" then
				local set = fs.SetText
				pcall(set, fs, "")
				fs.wuberText = nil
				pcall(set, fs, text)
			end
		end
end

-- (script time) Setting a string's font and words again is the costliest thing a refresh does, and the game stops a
-- script that runs too long in one go. So a refresh of many strings sets the ones on screen again at once (what the
-- player sees is right at the same moment as before) and the hidden ones a few each frame (T.REFRESH_CHUNK), each once
-- however often it was asked for. Nothing is skipped: every string asked for is set again within a few frames.
T.REFRESH_CHUNK = 40
local later = { list = {}, set = setmetatable({}, { __mode = "k" }), head = 1, tail = 0, running = false }
local function drainLater()
	later.running = false
	local n = 0
	while later.head <= later.tail and n < T.REFRESH_CHUNK do
		local fs = later.list[later.head]
		later.list[later.head] = nil
		later.head = later.head + 1
		if fs and later.set[fs] then
			later.set[fs] = nil
			T.RefreshOne(fs)
			n = n + 1
		end
	end
	if later.head > later.tail then
		later.list, later.head, later.tail = {}, 1, 0
	elseif not later.running then
		later.running = true
		W.After(0, T.RefreshPending)
	end
end
-- RefreshPending(): the next few strings a refresh left for later (runs by itself each frame until none is left).
function T.RefreshPending() layoutsHeld(drainLater) end
-- how many strings still wait for their refresh (tests, /wuber perf)
function T.RefreshWaiting()
	local n = 0
	for _ in pairs(later.set) do n = n + 1 end
	return n
end
-- one string: at once when it is on screen (or nothing can run later), else in its turn
local function refreshSoon(fs)
	local ok, shown = pcall(fs.IsVisible, fs)
	if (ok and shown) or type(W.After) ~= "function" then
		later.set[fs] = nil
		T.RefreshOne(fs)
		return
	end
	if later.set[fs] then return end
	later.set[fs] = true
	later.tail = later.tail + 1
	later.list[later.tail] = fs
	if not later.running then
		later.running = true
		W.After(0, T.RefreshPending)
	end
end

-- (script time) the strings inside the frame are found by walking down from it (its own regions and its children's),
-- not by asking every Wuber string for its parents: a card that slid in used to cost a walk over all of Wuber's text.
local function packed(ok, ...) return ok, select("#", ...), { ... } end
local function eachTextUnder(frame, fn, depth)
	if T.allText[frame] then fn(frame) end
	if depth > 40 or type(frame.GetRegions) ~= "function" then return end
	local ok, n, list = packed(pcall(frame.GetRegions, frame))
	if ok then
		for i = 1, n do
			local r = list[i]
			if r and T.allText[r] then fn(r) end
		end
	end
	if type(frame.GetChildren) ~= "function" then return end
	ok, n, list = packed(pcall(frame.GetChildren, frame))
	if ok then
		for i = 1, n do
			if type(list[i]) == "table" then eachTextUnder(list[i], fn, depth + 1) end
		end
	end
end
local function refreshUnder(frame)
	if type(frame) ~= "table" then return end
	eachTextUnder(frame, refreshSoon, 0)
end
function T.RefreshTextUnder(frame)
	if not frame then return end
	layoutsHeld(refreshUnder, frame)
end

local function refreshAll()
	for fs in pairs(T.allText) do T.RefreshOne(fs) end
end
function T.RefreshText() layoutsHeld(refreshAll) end
-- (2.9.0, any size) T.Resized(frame): a Wuber window was given another scale (a size picked in the size card or in Settings,
-- the driving window's size, a button fitted beside the phone). A label is fitted to its room by the game's own answer at
-- the size it is drawn at (T.Fit), and that answer is another at another size: every label under the frame is fitted
-- again (the ones on screen at once, the hidden ones a few each frame), and TEXT_SCALE tells the pages whose rows are laid
-- out from measured widths to measure again (as FONT_READY does when the font arrives). No frame: the game's own UI scale
-- or window changed, so every Wuber label.
local refitAll -- (the shapes: below)
function T.Resized(frame)
	T.scaleEpoch = (T.scaleEpoch or 0) + 1 -- (how often: what was worked out at a scale is good while it stands)
	refitAll()
	if frame then T.RefreshTextUnder(frame) else T.RefreshTextSoon() end
	if W.Fire then W.Fire("TEXT_SCALE", frame) end
end
-- RefreshTextSoon(): RefreshText with the hidden strings left for the next frames (the window's first opens).
local function refreshAllSoon()
	for fs in pairs(T.allText) do refreshSoon(fs) end
end
function T.RefreshTextSoon() layoutsHeld(refreshAllSoon) end

-- RefreshShown(): RefreshText for the strings on screen now only (cheap).
local function refreshShown()
	for fs in pairs(T.allText) do
		local ok, shown = pcall(fs.IsVisible, fs)
		if ok and shown then T.RefreshOne(fs) end
	end
end
function T.RefreshShown() layoutsHeld(refreshShown) end

-- (BRIEF18, the author's clue) The game loads the addon font (Inter) a moment after login. Text set before then keeps a
-- layout made with another font's widths until it is set again ("tap Res..." on the floating
-- button, which shows from login; it came right only when the window's first open re-set it). A
-- probe string in Inter says when the game measures Inter as Inter: then every Wuber string
-- is set again (T.RefreshText), once, the shown ones once more a moment later, and FONT_READY
-- fires. Loaded already at login (a /reload): nothing to do. Never told within upto seconds: the
-- shown strings are set again once. FONT_WAIT.near: how close to Inter's own widths counts.
-- The probe's words: in Inter Regular they are 0.501 of the size a letter (143.3 wide at 22), in Arial Narrow
-- 0.382 (109.3 at 22: 24% narrower, six times FONT_WAIT.near), so the two are never mistaken; size is one of the seven.
-- (2.9.1) Each weight is its own file, and the game loads each by itself: Bold can come seconds after Regular.
-- The 2.9.1 login (the window built on first open) left a card's "Read more" as the first Bold words,
-- set while Bold was loading and never set again: a gold button with no words. So every weight has its own probe
-- (FONT_WAIT.weights, sharing one hidden frame), and the strings are set again when any late one arrives. A weight is
-- late when its probe returns 0/nil or measures more than FONT_WAIT.narrower below its own Inter width: Arial Narrow,
-- the stand-in while a file loads, is 24% (Regular) to 27% (Bold) narrower, while the three Inter weights are within 5%.
T.FONT_WAIT = { every = 0.5, upto = 30, again = 1, near = 0.04, narrower = 0.15, probe = "uruuru uruuru", size = 22,
	weights = { "regular", "medium", "bold" } }
local fontProbeFrame
local fontProbes = {}
local function probeWidth(weight)
	local wt = T.FONT_WAIT
	weight = weight or "regular"
	local fs = fontProbes[weight]
	if not fs then
		if not fontProbeFrame then
			local ok, f = pcall(CreateFrame, "Frame", nil, UIParent)
			if not ok or type(f) ~= "table" then return nil end
			f:Hide()
			fontProbeFrame = f
		end
		fs = fontProbeFrame:CreateFontString(nil, "OVERLAY")
		if type(fs) ~= "table" then return nil end
		fontProbes[weight] = fs
	end
	-- Set Arial Narrow as baseline before Inter so a cold client whose Inter font is not ready yet
	-- measures Arial Narrow instead of 0 (returning nil and falsely looking ready).
	setFile(fs, T.FONT, math.floor(wt.size * 1.12 + 0.5))
	pcall(method, fs, "SetFont", T.FONTS[weight], wt.size, "")
	pcall(method, fs, "SetText", "")
	pcall(method, fs, "SetText", wt.probe)
	local got = tonumber(Try(fs, "GetStringWidth"))
	if not got or got <= 0 then return nil end
	return got
end
local function near(a, b) return a and b and math.abs(a - b) <= b * T.FONT_WAIT.near end
-- WatchFont(): from login (W.OnLogin); true when every Inter weight was there at once.
function T.WatchFont()
	local wt = T.FONT_WAIT
	local late = {}
	for _, weight in ipairs(wt.weights or { "regular" }) do
		if T.FONTS[weight] then
			local want = T.MeasureText(wt.probe, wt.size, weight) / 1.03
			local first = probeWidth(weight)
			if fontProbes[weight] and (not first or first < want * (1 - wt.narrower)) then
				late[#late + 1] = { weight = weight, want = want, first = first }
			end
		end
	end
	if #late == 0 then return true end
	local waited = 0
	local function tick()
		waited = waited + wt.every
		local arrived = false
		for i = #late, 1, -1 do
			local l = late[i]
			local got = probeWidth(l.weight)
			if near(got, l.want) or (got and l.first and not near(got, l.first)) or (got and not l.first and got >= l.want * (1 - wt.narrower)) then
				table.remove(late, i)
				arrived = true
			elseif got and not l.first then
				l.first = got
			end
		end
		if arrived then
			T.RefreshText()
			W.After(wt.again, T.RefreshShown)
			if W.Fire then W.Fire("FONT_READY") end
		end
		if #late == 0 then return end
		if waited >= wt.upto then
			T.RefreshShown()
		else
			W.After(wt.every, tick)
		end
	end
	W.After(wt.every, tick)
	return false
end
W.OnLogin(function() T.WatchFont() end)

-- Arial Narrow first (always there), then Inter on top. This client's SetFont returns false
-- for addon fonts even when they load (other addons' .ttf fonts show fine in game), so its
-- answer isn't trusted: if Inter really fails, the string keeps Arial Narrow.
-- T.poppins = false (e.g. /run Wuber.Theme.poppins=false) turns the addon font off
-- (the switch keeps its older name: it was made for the font Wuber used before Inter).
-- An EditBox made with no template shares one font object with the chat box, so a font call on it can
-- change what the player types in chat. T.OwnFont gives the box a font object of its own (named Wuber...,
-- copied from the box's current font) before its first T.SetFont. Nothing happens where the client lacks
-- CreateFont. Safe to call twice.
local ownFontCount = 0
function T.OwnFont(eb)
	if type(eb) ~= "table" or eb.wuberOwnFont or type(CreateFont) ~= "function" then return false end
	ownFontCount = ownFontCount + 1
	local okMake, obj = pcall(CreateFont, "WuberEditFont" .. ownFontCount)
	if not okMake or type(obj) ~= "table" then return false end
	local okGet, path, size, flags = pcall(method, eb, "GetFont")
	if okGet and path ~= MISSING and path then pcall(method, obj, "SetFont", path, size, flags or "") end
	local okSet, res = pcall(method, eb, "SetFontObject", obj)
	if not okSet or res == MISSING then return false end
	eb.wuberOwnFont = obj
	return true
end

-- The unchanged-SetText/SetWidth skips (T.Text): fontDirty = the font or line count changed since the last fit;
-- fitRoom = the room that fit used (none: it took a path that never skips).
local fontDirty = setmetatable({}, { __mode = "k" })
local fitRoom = setmetatable({}, { __mode = "k" })

-- (3.0.0) T.FaceFor(fs, text): THE place that keeps another player's name out of empty boxes. The font of Wuber's text (Inter; on a Russian,
-- Korean or Chinese client that client's own) does not have the letters of every script a name can be written in: words with such
-- letters are drawn in a font of the game's own that has them, all of the label, at the size the eye takes for the same; the label goes
-- back to its usual font with its next words. -> the words to draw: text itself, or, where one label holds names of two scripts no
-- single font has, those left over as a neutral word (Core/Locale.lua: ScriptFont, Drawable). Every T.Text label, every label
-- given its font by T.SetFont and every box to type in comes through here. Nothing sent, saved or whispered does.
-- fs.wuberFace: the game's font the label is drawn in now (nil: the usual one).
local FACE_LOOK = W.Locale and W.Locale.look or "[\198-\225\227-\244]"
local FACE_ARIAL = 1.05 -- (Arial Narrow's small letters are then as tall as Inter's: 0.519 and 0.546 of their size)
local faceSeen = {}
local function faceSize(path, draw)
	if T.poppins == false then return math.floor(draw * 1.12 + 0.5) end -- (as big as that client's own text)
	return path == "Fonts\\ARIALN.TTF" and math.floor(draw * FACE_ARIAL + 0.5) or draw
end
T.FaceSize = faceSize
local function faceOf(text)
	if not W.Locale or not text:find(FACE_LOOK) then return nil end
	return W.Locale.ScriptFont(text, T.poppins == false and T.FONT or nil)
end
-- the labels in that font only: another label has a size its page picked for it, which stays
local function eachInFace(path)
	for fs in pairs(T.allText) do if fs.wuberFace == path then refreshSoon(fs) end end
end
local function faceReady(path)
	layoutsHeld(eachInFace, path)
	if W.Fire then W.Fire("TEXT_SCALE") end -- (the pages measure those words again)
end
function T.FaceFor(fs, text)
	if text == "" then return text end
	local path, lacks = faceOf(text)
	for _ = 1, 3 do -- (a font the game will not set is struck off: the next best)
		if path == fs.wuberFace then break end
		local was = fs.wuberFitting
		fs.wuberFace, fs.wuberFitting = path, true
		T.SetFont(fs, fs.wuberPx, fs.wuberWeight)
		fs.wuberFitting = was
		if path == fs.wuberFace then break end
		path, lacks = faceOf(text)
	end
	if path and not faceSeen[path] then
		-- (the first words in a font are measured before the game has it loaded: they are looked at once more)
		faceSeen[path] = true
		W.After(T.FONT_WAIT.again, function() faceReady(path) end)
	end
	if path or lacks then return W.Locale.Drawable(text, path, lacks, T.FONT) end
	return text
end
-- a label made without T.Text (its SetText is the game's own): its words come through T.FaceFor too
local function facedSetText(self, text, ...)
	if type(text) == "string" and (self.wuberFace or text:find(FACE_LOOK)) then text = T.FaceFor(self, text) end
	return self.wuberRawSetText(self, text, ...)
end
local making = false -- (T.Text: its label has a SetText of its own)

function T.SetFont(fs, size, weight)
	local px = fontSize(size)
	if type(size) == "string" and not weight then weight = T.WEIGHT[size] end
	-- remembered for fitting: the size asked for (base) and the size drawn now
	if type(fs) == "table" then
		if not fs.wuberPx and not making and type(fs.SetText) == "function" and type(fs.GetStringWidth) == "function" then
			fs.wuberRawSetText, fs.SetText = fs.SetText, facedSetText
		end
		fs.wuberPx, fs.wuberWeight = px, weight or "medium"
		if not fs.wuberFitting then
			fs.wuberBase, fs.wuberPicked = px, (fs.wuberPicked or 0) + 1 -- (counted: Theme.Flow sees a size that is picked anew)
			fontDirty[fs] = true
		end
		T.allText[fs] = true
		-- (a snap list watching this text asks its lines again: Theme/Forms.lua)
		if T.WordsMoved then T.WordsMoved(fs) end
	end
	-- Arial Narrow runs small next to Inter: a touch larger keeps the layout
	local draw = (type(fs) == "table" and fs.wuberFlat) and px or drawn(px)
	local face = type(fs) == "table" and fs.wuberFace or nil
	if face and not setFile(fs, face, faceSize(face, draw)) then
		W.Locale.FontGone(face)
		fs.wuberFace, face = nil, nil
	end
	if not face and not setFile(fs, T.FONT, math.floor(draw * 1.12 + 0.5)) then
		local font = GameFontNormal or GameFontHighlight
		if font then
			-- GameFontNormal carries yellow text colour in the real client: preserve the string's own
			-- colour around SetFontObject (via the raw setter when wrapped, so pill ownColour stays clean).
			local cr, cg, cb, ca = Try(fs, "GetTextColor")
			Try(fs, "SetFontObject", font)
			if type(cr) == "number" and type(cg) == "number" and type(cb) == "number" then
				local rawSet = type(fs) == "table" and fs.wuberRawSetTextColor
				if type(rawSet) == "function" then
					pcall(rawSet, fs, cr, cg, cb, ca)
				else
					Try(fs, "SetTextColor", cr, cg, cb, ca)
				end
			end
		end
	end
	if T.poppins ~= false and not face then
		pcall(method, fs, "SetFont", T.FONTS[weight or "medium"] or T.FONTS.medium, draw, "")
	end
	-- (design round 1) wrapped lines get air: set with the font, so a refit at another size keeps it in step
	Try(fs, "SetSpacing", math.floor(draw * T.LEADING + 0.5))
	-- no shadow on text inside the phone; text over the game world (T.WorldText) keeps one
	if type(fs) == "table" and fs.wuberWorld then
		Try(fs, "SetShadowOffset", 1, -1)
		Try(fs, "SetShadowColor", 0, 0, 0, 0.45)
	else
		Try(fs, "SetShadowOffset", 0, 0)
		Try(fs, "SetShadowColor", 0, 0, 0, 0)
	end
end

-- WorldText(fs): for text drawn straight over the game world, with no Wuber fill behind it (the floating
-- button's words, the alert banner): a soft black shadow, kept through every later T.SetFont. Returns fs.
function T.WorldText(fs)
	if type(fs) ~= "table" then return fs end
	fs.wuberWorld = true
	Try(fs, "SetShadowOffset", 1, -1)
	Try(fs, "SetShadowColor", 0, 0, 0, 0.45)
	return fs
end

-- Inter's advance widths (characters 32..126, in thousandths of the font size, the ten digits one width), from the
-- shipped font files by tools/preview/fontmetrics.py --tokens (never typed by hand; tests/d3/d3_a_font_test.lua reads
-- the files and compares): text is measured before the game has the font loaded (GetStringWidth answers
-- with Arial Narrow's narrower widths until then, which cut the text short with "...").
local INTER_W = {
	regular = { 281, 288, 466, 633, 642, 982, 644, 300, 365, 365, 501, 662, 288, 460, 288, 360, 648, 648, 648, 648, 648, 648, 648, 648, 648, 648, 288, 302, 662, 662, 662, 511, 966, 690, 654, 730, 722, 601, 590, 746, 743, 269, 571, 672, 565, 903, 753, 765, 639, 765, 644, 642, 646, 744, 690, 985, 682, 679, 629, 365, 360, 365, 471, 456, 323, 562, 612, 571, 612, 583, 370, 613, 591, 242, 242, 549, 242, 876, 591, 600, 612, 612, 376, 528, 327, 591, 562, 818, 546, 562, 552, 426, 333, 426, 662 },
	medium = { 267, 304, 495, 639, 646, 993, 653, 313, 369, 369, 521, 667, 303, 462, 303, 370, 648, 648, 648, 648, 648, 648, 648, 648, 648, 648, 303, 315, 667, 667, 667, 527, 982, 709, 657, 733, 722, 603, 589, 748, 745, 272, 575, 688, 565, 913, 756, 767, 642, 769, 648, 646, 653, 740, 709, 1003, 701, 696, 641, 369, 370, 369, 477, 463, 337, 568, 618, 577, 618, 587, 379, 620, 602, 252, 252, 559, 252, 888, 602, 604, 618, 618, 387, 539, 340, 602, 575, 829, 557, 575, 559, 440, 346, 440, 667 },
	bold = { 237, 338, 552, 649, 655, 1016, 672, 339, 377, 377, 559, 679, 334, 468, 334, 388, 646, 646, 646, 646, 646, 646, 646, 646, 646, 646, 334, 343, 679, 679, 679, 560, 1016, 747, 662, 740, 722, 607, 587, 750, 747, 281, 584, 719, 565, 932, 762, 771, 648, 777, 657, 655, 667, 732, 747, 1038, 738, 731, 664, 377, 388, 377, 487, 476, 365, 581, 630, 588, 630, 596, 398, 632, 623, 271, 271, 580, 271, 913, 623, 613, 630, 630, 407, 560, 366, 623, 600, 850, 580, 602, 573, 469, 372, 469, 679 },
}
-- one character that isn't plain ASCII: Inter's average small accented letter (U+00DF..00FF, mean of the three weights)
local ACCENT_W = 561
Mod.FONT_W, Mod.ACCENT_W = INTER_W, ACCENT_W
-- (speed) each weight's width of every byte, worked out once: a plain ASCII letter its Inter width, the lead byte of a
-- Chinese, Japanese or Korean character a full square, the lead byte of another non-ASCII character ACCENT_W, anything
-- else (control bytes, a character's other bytes) nothing; the measure below adds one lookup per byte
local BYTE_W = {}
for _, tbl in pairs(INTER_W) do
	local bw = {}
	for b = 0, 255 do
		local v = 0
		if b >= 32 and b <= 126 then v = tbl[b - 31]
		elseif b >= 0xE3 and b <= 0xED then v = 1000
		elseif b >= 0xC0 then v = ACCENT_W end
		bw[b] = v
	end
	BYTE_W[tbl] = bw
end
local byte, find = string.byte, string.find

-- MeasureText(text, size, weight): how wide the text is in Inter (UI units), a little generous.
-- (the sum of a text's letter widths never changes: kept per weight, so a label redrawn every second with the same
-- words is not added up again letter by letter. 600 texts at most, so a clock's texts cannot pile up: 300 new ones, and the 300
-- before them, which go when the new ones are full. A text that is asked for again comes over to the new ones, so what is on the
-- screen stays known: thrown away whole at 600, a page with more words than that was added up from nothing at every look.)
local sums, before, sumCount = {}, {}, 0
local function plainText(text) -- without the game's own codes: a colour takes no room, a picture as much as two W
	if not text:find("|", 1, true) then return text end
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "WW"))
end
local function measureAt(text, px, weight)
	text = tostring(text or "")
	local tbl = INTER_W[weight or "medium"] or INTER_W.medium
	local kept = sums[tbl]
	local sum = kept and kept[text]
	if sum then return sum * px / 1000 * 1.03 end
	sum = before[tbl] and before[tbl][text]
	if not sum then
		local plain = plainText(text)
		local bw = BYTE_W[tbl] -- (localisation: a Chinese, Japanese or Korean character a full square, another non-ASCII one ACCENT_W)
		sum = 0
		for i = 1, #plain do sum = sum + bw[byte(plain, i)] end
	end
	if sumCount >= 300 then before, sums, sumCount, kept = sums, {}, 0, nil end
	if not kept then
		kept = {}
		sums[tbl] = kept
	end
	kept[text] = sum
	sumCount = sumCount + 1
	return sum * px / 1000 * 1.03
end
function T.MeasureText(text, size, weight)
	if type(size) == "string" and not weight then weight = T.WEIGHT[size] end
	return measureAt(text, drawn(fontSize(size)), weight)
end

-- TextWidth(fs, text): the room a font string's text needs (the wider of the game's answer
-- and Inter's own measure, so a label sized by it is never cut short).
function T.TextWidth(fs, text)
	local got = tonumber(Try(fs, "GetStringWidth")) or 0
	if T.poppins == false or not (type(fs) == "table" and fs.wuberPx) then return got end
	text = text or fs.wuberText or Try(fs, "GetText") or ""
	return math.max(got, T.MeasureText(text, fs.wuberPx, fs.wuberWeight))
end

-- T.LookAgain(owner, fn): whoever made a new text calls this with a table of its own. Where the game's own font is used (Russian, Korean,
-- Chinese) its first answer for a new text is a narrower font's: fn() runs a moment later, once for all the texts made till then.
function T.LookAgain(owner, fn)
	if T.poppins ~= false then return end
	owner.newTexts = (owner.newTexts or 0) + 1
	if owner.newTexts > 1 then return end
	W.After(0.2, function()
		local more = owner.newTexts > 1
		owner.newTexts = nil
		fn()
		if more then T.LookAgain(owner, fn) end
	end)
end

-- the width a label has: its anchors' (two or more points), else the width it was given (2.6.0: no per-label spare; a
-- word the game draws wider than measured is fixed by the game's own answer, realFit below)
local function roomOf(fs)
	local n = tonumber(Try(fs, "GetNumPoints")) or 0
	if n >= 2 then
		local hasL, hasR = false, false
		for i = 1, n do
			local p = Try(fs, "GetPoint", i)
			if type(p) == "string" then
				if p:find("LEFT", 1, true) then hasL = true end
				if p:find("RIGHT", 1, true) then hasR = true end
			end
		end
		if hasL and hasR then
			-- laid out (both edges known): the room between them
			local l, r = tonumber(Try(fs, "GetLeft")), tonumber(Try(fs, "GetRight"))
			if l and r and r > l then return r - l end
		end
	end
	local r = fs.wuberRoom
	if r and r > 0 then return r end
	return nil
end

-- (3.0.0, speed) wordSum[1..n]: the letter widths of each word of a text added up (as measureAt adds them); returns n and a space's
-- width. A line's width is the sum of its words and the spaces between them, so no beginning of a line is made, measured or kept:
-- those filled the table above to its 600 again and again. The list is used again at every call.
local wordSum = {}
local function splitWords(text, weight)
	local bw = BYTE_W[INTER_W[weight or "medium"] or INTER_W.medium]
	text = plainText(tostring(text or ""))
	local n, inside = 0, false
	for i = 1, #text do
		local b = byte(text, i)
		if b == 32 or b >= 9 and b <= 13 then
			inside = false
		else
			if not inside then
				n, inside = n + 1, true
				wordSum[n] = 0
			end
			wordSum[n] = wordSum[n] + bw[b]
		end
	end
	return n, bw[32]
end

-- how many lines the words take in room, drawn at exactly px (S12: the notch never adds a line)
local function lineCount(text, px, weight, room)
	local count, space = splitWords(text, weight)
	local n, cur = 1, nil
	for i = 1, count do
		local try = cur and cur + space + wordSum[i] or wordSum[i]
		-- (measured as drawn, without MeasureText's 3% of room to spare: a near-full line stays one line)
		if cur and try * px / 1000 * 1.03 / 1.03 > room then n, cur = n + 1, wordSum[i] else cur = try end
	end
	return n
end

-- whether the words fit on `lines` lines of `room`
local function wraps(text, px, weight, room, lines)
	local count, space = splitWords(text, weight)
	local at = drawn(fontSize(px))
	local n, cur = 1, nil
	for i = 1, count do
		local word = wordSum[i]
		if word * at / 1000 * 1.03 > room then return false end
		local try = cur and cur + space + word or word
		if try * at / 1000 * 1.03 <= room then
			cur = try
		else
			n, cur = n + 1, word
			if n > lines then return false end
		end
	end
	return true
end

-- (text fit) THE FIT RULE, half one: a label may be bound to the box that has to hold it (T.Box). T.Fit then runs one
-- ladder for it and stops at the first step that holds the words: 1 fits at full size (nothing changes); 2 the box grows
-- between its min (the width the call site gave) and its max (given, else the parent's width less T.FIT.side each side),
-- from its anchor; 3 at max the words wrap where two lines are allowed, and a tall box grows in height (onGrow is called
-- on every change of size); 4 smaller sizes, as far as T.Fit always went; 5 still cut: a line in T.fitFails (T.FitReport). Needed width =
-- the wider of the game's unwrapped answer (a hidden probe label in the label's own font) and the Inter table, times
-- T.FIT.margin. Every language runs the same ladder, English too (2.6.0, text fit group 6). A
-- locked box (T.Reserve), a protected one, one another frame is placed off (a row) and any box in combat is never resized.
-- A box shrinks back only when its words change.
T.FIT = { margin = 1.08, side = 16, steps = 4, step = 0.06, keep = 200, asks = 3 }
T.fitFails = {}
local Box = {}
-- (2.9.0, any size) the effective scale a frame or a label is drawn at (a label that cannot say: its parent's), or nil
local function scaleOf(o)
	if type(o) ~= "table" then return nil end
	local e = tonumber((Try(o, "GetEffectiveScale")))
	if not e then
		local p = Try(o, "GetParent")
		e = type(p) == "table" and tonumber((Try(p, "GetEffectiveScale"))) or nil
	end
	return e and e > 0 and e or nil
end
-- the game's width for text in fs's font (or in the font of size/weight), unwrapped, from one hidden label
-- (2.9.0, any size) asked at the size the words are drawn at. The game lands every letter on whole screen pixels, so the
-- same words are a little wider or narrower (in the label's own units) at another size of its window: a width asked at
-- the screen's scale was the width of another size, and at Small or 60% words sized by it were cut. The hidden label's
-- frame takes the effective scale of fs, else of `at` (a frame or label of the window the words will stand in), else of
-- the phone's window (T.scaleHost, set by UI.Window), before it is asked.
function Box.probe(fs, text, px, weight, at)
	local p = Box.fs
	if not p then
		local ok, f = pcall(CreateFrame, "Frame", nil, UIParent)
		if not ok or type(f) ~= "table" then return 0 end
		f:Hide()
		p = f:CreateFontString(nil, "OVERLAY")
		Try(p, "SetWordWrap", false)
		Box.fs, Box.host, Box.hostScale = p, f, 1
	end
	local want, s = scaleOf(fs) or scaleOf(at) or scaleOf(T.scaleHost), 1
	if want and want == Box.want and Box.epoch == T.scaleEpoch then s = Box.hostScale
	elseif want then
		local ue = scaleOf(UIParent)
		if ue then s = want / ue end
	end
	Box.want, Box.epoch = want, T.scaleEpoch
	if math.abs(s - (Box.hostScale or 1)) > 0.0001 and Box.host then
		Box.hostScale = s
		pcall(method, Box.host, "SetScale", s)
	end
	local path, size, flags
	local face = faceOf(text)
	if fs and face == fs.wuberFace then path, size, flags = Try(fs, "GetFont") end
	if not path and face then
		path, size = face, faceSize(face, drawn(px))
	elseif not path then
		path, size = T.FONT, math.floor(drawn(px) * 1.12 + 0.5)
		if T.poppins ~= false then path, size = T.FONTS[weight or "medium"] or T.FONTS.medium, drawn(px) end
	end
	-- (speed) a row that breaks its words into lines asks for one longer piece after another: the font is set once for them, and
	-- again in the next frame (it may have arrived since)
	local t = GetTime()
	flags = flags or ""
	if t ~= Box.fontAt or path ~= Box.path or size ~= Box.px or flags ~= Box.flags then
		local ok, res = pcall(method, p, "SetFont", path, size, flags)
		Box.fontAt = ok and res ~= MISSING and res ~= false and t or nil
		Box.path, Box.px, Box.flags = path, size, flags
	end
	pcall(method, p, "SetText", text)
	local got = tonumber(Try(p, "GetStringWidth")) or 0
	pcall(method, p, "SetText", "") -- (whoever looks for words on the screen does not find them here)
	return got
end
-- (2.9.0, any size) T.GameWidth(fs[, text]): the game's own unwrapped width of the label's words in its font as it stands, at the
-- size the label is drawn at (0 when it cannot say). For a row that sizes a label from the width table (T.MeasureText) plus a
-- spare: at a small window size the game can draw the words wider than the spare covers.
function T.GameWidth(fs, text)
	if type(fs) ~= "table" then return 0 end
	text = tostring(text or fs.wuberText or Try(fs, "GetText") or "")
	if text == "" then return 0 end
	return Box.probe(fs, text, tonumber(fs.wuberPx) or T.SIZE.body, fs.wuberWeight)
end
-- T.FitWidth(fs, text[, size, weight, at]): the width the rule gives words (fs's own font and base size, or the size and weight given),
-- as the game draws them at the size of fs's window (no fs: of `at`'s, a frame or label there; neither: the phone's window)
function T.FitWidth(fs, text, size, weight, at)
	text = tostring(text or "")
	if text == "" then return 0 end
	local px = fs and tonumber(fs.wuberPx) or fontSize(size)
	weight = fs and fs.wuberWeight or weight or (type(size) == "string" and T.WEIGHT[size]) or "medium"
	local game = Box.probe(fs, text, px, weight, at)
	local base = fs and tonumber(fs.wuberBase) or px
	return math.max(game * base / px, T.MeasureText(text, base, weight)) * T.FIT.margin
end
-- anchored on both its a and b sides (then that side follows its anchors, never a number)
function Box.pinned(f, a, b)
	local n = tonumber(Try(f, "GetNumPoints")) or 0
	local hasA, hasB = false, false
	for i = 1, n do
		local p = Try(f, "GetPoint", i)
		if type(p) == "string" then
			if p:find(a, 1, true) then hasA = true end
			if p:find(b, 1, true) then hasB = true end
		end
	end
	return hasA and hasB
end
function Box.frozen(box)
	local f = box.frame
	if box.locked or (type(InCombatLockdown) == "function" and InCombatLockdown()) then return true end
	return Try(f, "IsProtected") == true or (not box.free and Box.leans(f))
end
-- the largest width: given, else the parent's less its side padding; a kept box (grow = false, or sized later by its
-- caller: that site's own number stands until its screen is moved to the rule) and a box with no parent width keep min
function Box.max(box)
	if box.keep then return box.min end
	local f = box.frame
	local parent = Try(f, "GetParent")
	local pw = tonumber((Try(parent, "GetWidth"))) or 0
	local most = box.max or (pw > 0 and pw - 2 * T.FIT.side) or box.min
	-- (a frame grows from its anchor) never past the parent's edge, less its side padding, on the side it grows to
	local fl, fr = tonumber((Try(f, "GetLeft"))), tonumber((Try(f, "GetRight")))
	local pl, pr = tonumber((Try(parent, "GetLeft"))), tonumber((Try(parent, "GetRight")))
	local p = Try(f, "GetPoint", 1)
	if fl and fr and pl and pr and type(p) == "string" then
		local toR, toL = (pr - T.FIT.side) - fr, fl - (pl + T.FIT.side)
		local room = p:find("LEFT", 1, true) and toR or (p:find("RIGHT", 1, true) and toL or 2 * math.min(toR, toL))
		most = math.min(most, fr - fl + math.max(0, room))
	end
	return math.max(box.min, most)
end
-- another frame or label of the same parent is placed off this one: growing would push it (a row: the 2.6.0 flow)
function Box.leans(f)
	local parent = Try(f, "GetParent")
	if not parent then return false end
	for _, how in ipairs({ "GetChildren", "GetRegions" }) do
		-- (every one of them: T.Try hands back four values at most)
		local list = type(parent[how]) == "function" and { pcall(parent[how], parent) } or { false }
		for i = 2, list[1] and #list or 1 do
			local o = list[i]
			if o ~= f then
				for i = 1, tonumber(Try(o, "GetNumPoints")) or 0 do
					local _, rel = Try(o, "GetPoint", i)
					if rel == f then return true end
				end
			end
		end
	end
	return false
end
function Box.size(box, how, v)
	local f = box.frame
	local was = tonumber((Try(f, how == "SetWidth" and "GetWidth" or "GetHeight")))
	if was and math.abs(was - v) < 0.5 then return end
	box.sizing = true
	pcall(method, f, how, v)
	box.sizing = nil
	if box.onGrow then pcall(box.onGrow, f, box) end
end
-- the room around the words: from the label's own left and right points on the frame (a site may move them), else box.pad
function Box.pad(fs, box)
	local l, r
	for i = 1, tonumber(Try(fs, "GetNumPoints")) or 0 do
		local p, rel, _, x = Try(fs, "GetPoint", i)
		if rel == box.frame and type(p) == "string" then
			if p:find("LEFT", 1, true) then l = tonumber(x) end
			if p:find("RIGHT", 1, true) then r = tonumber(x) end
		end
	end
	if l and r then box.pad = math.max(0, l - r) end
	return box.pad
end
-- steps 2 and 3: the box takes the width its words need (min..max), then the lines and, if tall, the height
function Box.fit(fs, box)
	local f = box.frame
	Box.pad(fs, box)
	local text = fs.wuberText or ""
	local need = T.FitWidth(fs, text)
	-- not placed yet (a call site sets its points after it is made): sized once it is, a moment later.
	-- (2.9.1) Also wait when a frame is pinned on both sides inside an unplaced ancestor (GetLeft() is nil
	-- and real WoW measures width 0): fitting into a 1-unit room shrank the label to floor size with wrap on,
	-- and a later font restore without rewriting text left an empty layout on login cards.
	local unplaced = not box.free and (tonumber(Try(f, "GetNumPoints")) or 0) == 0
	local unmeasured = not unplaced and Box.pinned(f, "LEFT", "RIGHT") and Try(f, "GetLeft") == nil
	fs.wuberBoxWait = (unplaced or unmeasured) or nil
	if unplaced or unmeasured then
		-- (a few asks only: a frame never placed must not ask every frame; it is fitted when shown, or at its next SetText)
		fs.wuberBoxAsks = (fs.wuberBoxAsks or 0) + 1
		if fs.wuberBoxAsks > T.FIT.asks and not fs.wuberBoxShow then
			fs.wuberBoxShow = true
			pcall(f.HookScript, f, "OnShow", function()
				fs.wuberBoxAsks = nil
				T.Fit(fs)
			end)
		end
		if not fs.wuberBoxAsk and fs.wuberBoxAsks <= T.FIT.asks then
			fs.wuberBoxAsk = true
			W.After(0, function()
				fs.wuberBoxAsk = nil
				T.Fit(fs)
			end)
		end
		local gw = tonumber((Try(f, "GetWidth")))
		fs.wuberBoxRoom = math.max(1, ((gw and gw > 0) and gw or box.min) - box.pad)
		return
	end
	fs.wuberBoxAsks = nil
	local frozen = Box.frozen(box)
	local fw = tonumber((Try(f, "GetWidth")))
	local width = (fw and fw > 0) and fw or box.min
	local raw = need / T.FIT.margin
	if not frozen and not Box.pinned(f, "LEFT", "RIGHT") then
		-- step 1: words that fit the width they were given (by the game's measure and Inter's) keep it; else the margin
		width = raw <= box.min - box.pad and box.min or math.max(box.min, math.min(math.ceil(need + box.pad), Box.max(box)))
		Box.size(box, "SetWidth", width)
	end
	fs.wuberBoxRoom = math.max(1, width - box.pad)
	-- a label that keeps its own room (a pill's) follows the box; any other reads its anchors, as always
	if fs.wuberRoom then fs.wuberRoom = fs.wuberBoxRoom end
	local two = box.lines >= 2 and raw > fs.wuberBoxRoom
	if two then fs.wuberLines = math.max(tonumber(fs.wuberLines) or 1, box.lines) end
	if box.tall and not frozen and not Box.pinned(f, "TOP", "BOTTOM") then
		Box.size(box, "SetHeight", two and (box.minH + T.DrawnSize(fs.wuberBase) + T.Spacing(fs.wuberBase)) or box.minH)
	end
end
-- the game still cuts the words: the box grows a step at a time (at most T.FIT.steps) before the words shrink
function Box.grow(fs, box)
	local f = box.frame
	if Box.frozen(box) or Box.pinned(f, "LEFT", "RIGHT") then return true end
	local maxW = Box.max(box)
	local grew = false
	for i = 1, T.FIT.steps do
		local w = tonumber((Try(f, "GetWidth"))) or maxW
		if w >= maxW then return not grew or Try(fs, "IsTruncated") == true end
		if i > 1 and Try(fs, "IsTruncated") ~= true then return false end
		w = math.min(maxW, math.ceil(w * (1 + T.FIT.step)))
		Box.size(box, "SetWidth", w)
		grew = true
		fs.wuberBoxRoom = math.max(1, w - box.pad)
		if fs.wuberRoom then fs.wuberRoom = fs.wuberBoxRoom end
	end
	return Try(fs, "IsTruncated") == true
end
-- step 5: a label still cut is one line in T.fitFails (text, label, need, room); a label that fits again leaves it
function Box.check(fs)
	local text = fs.wuberText or ""
	local game = Try(fs, "IsTruncated")
	local room = fs.wuberBoxRoom
	local need = text ~= "" and T.FitWidth(fs, text) or 0
	local bad = game == true
	if game == nil and room then bad = need > room * ((fs.wuberWrapped and 2) or 1) end
	local e, list = fs.wuberFail, T.fitFails
	if bad then
		if not e then
			e = {}
			fs.wuberFail = e
			if #list < T.FIT.keep then list[#list + 1] = e end
		end
		e.text, e.label, e.need, e.room = text, fs, need, room
	elseif e then
		for i = #list, 1, -1 do if list[i] == e then table.remove(list, i) end end
		fs.wuberFail = nil
	end
end
-- T.FitReport() -> the labels the rule could not fit, as { text, label, need, room } (a copy of T.fitFails)
function T.FitReport()
	local out = {}
	for i, e in ipairs(T.fitFails) do out[i] = e end
	return out
end
-- T.Box(label, frame, { min = w, max = nil, pad = h, lines = 1 or 2, tall = bool, grow = false, flow = bool, onGrow = fn(frame, box) })
-- -> box: binds a label to the frame that holds it (min: the frame's width now; pad: the room around the words, the
-- frame's height now; grow = false: never wider than min). A width a caller later gives the frame is kept as it is (min
-- and max; the label is fitted at its next SetText, as always); T.GrowPill opens it again.
function T.Box(fs, frame, opts)
	if type(fs) ~= "table" or type(frame) ~= "table" then return nil end
	opts = opts or {}
	local box = fs.wuberBox or {}
	box.frame = frame
	local optMin = tonumber(opts.min)
	local gw = tonumber((Try(frame, "GetWidth")))
	box.min = (optMin and optMin > 0 and optMin) or (box.min and box.min > 0 and box.min) or (gw and gw > 0 and gw) or 0
	box.minH = box.minH or tonumber((Try(frame, "GetHeight"))) or 0
	box.max = tonumber(opts.max)
	box.pad = tonumber(opts.pad) or box.pad or box.minH
	box.lines = tonumber(opts.lines) or box.lines or 1
	box.tall = opts.tall and true or nil
	box.onGrow = opts.onGrow
	if opts.grow == false then box.keep = true end
	-- flow: the frames placed off this one follow its edge (a field anchored to its side), so it may grow though they lean on it
	if opts.flow then box.free = true end
	fs.wuberBox = box
	if not frame.wuberBoxWatch then
		frame.wuberBoxWatch = true
		for _, how in ipairs({ "SetWidth", "SetHeight", "SetSize" }) do
			local raw = frame[how]
			if type(raw) == "function" then
				frame[how] = function(self, a, b, ...)
					local bx = type(self.label) == "table" and self.label.wuberBox or box
					if not bx.sizing then
						local na, nb = tonumber(a), tonumber(b)
						if how ~= "SetHeight" and na and na > 0 then bx.min, bx.keep = na, true end
						if how == "SetHeight" and na and na > 0 then bx.minH = na end
						if how == "SetSize" and nb and nb > 0 then bx.minH = nb end
					end
					return raw(self, a, b, ...)
				end
			end
		end
	end
	T.Fit(fs)
	return box
end
-- T.Reserve(pill, texts): sizes the pill's box once for the widest of every label it can show (at build, out of a
-- fight, in the session's language, English too: a click-protected overlay lies on these pills), then locks it: no
-- later SetLabel resizes it, in combat or out. It grows from its anchor up to the box's largest width (Box.max, once
-- its host has a width; a width the call site set, or a row placed off it, stands), with T.FIT.reserve to spare: a locked box never gets the game's
-- own second look (realFit's grow), so it keeps a little room for the game drawing a word wider than measured. A tall
-- pill (two lines) grows only for words that do not wrap onto its two lines.
-- A call in a fight (or on a protected pill) sizes nothing then: the pill is held at its build width and kept, with
-- its words, in Box.pending; at the fight's end (PLAYER_REGEN_ENABLED, or the next out-of-fight call of
-- T.ReservePending) it is sized once, as it would have been out of the fight. Never resized in a fight.
T.FIT.reserve = 1.03
Box.pending = setmetatable({}, { __mode = "k" }) -- pill -> its words, waiting for the fight's end
function T.ReservePending()
	if next(Box.pending) == nil then return end
	if type(InCombatLockdown) == "function" and InCombatLockdown() then return end
	local list = Box.pending
	Box.pending = setmetatable({}, { __mode = "k" })
	for b, texts in pairs(list) do
		-- (the label may have been shrunk in the fight: it is measured at its own size, as at an out-of-fight build)
		local fs = type(b) == "table" and b.label
		if type(fs) == "table" and fs.wuberBase and fs.wuberPx ~= fs.wuberBase then pcall(T.SetFont, fs, fs.wuberBase, fs.wuberWeight) end
		pcall(T.Reserve, b, texts)
	end
end
if type(W.On) == "function" then W.On("PLAYER_REGEN_ENABLED", function() T.ReservePending() end) end
-- (2.9.0, any size) the game's own UI scale or window changed: every Wuber window is drawn at another size, so every label
-- is fitted again (T.Resized), once for a run of such events (a game window dragged by its edge sends many)
if type(W.On) == "function" then
	local pending = false
	local function gameResized()
		if pending then return end
		pending = true
		W.After(0.2, function()
			pending = false
			T.Resized()
		end)
	end
	W.On("UI_SCALE_CHANGED", gameResized)
	W.On("DISPLAY_SIZE_CHANGED", gameResized)
end
function T.Reserve(b, texts)
	local fs = type(b) == "table" and b.label
	if type(fs) ~= "table" then return b end
	local box = fs.wuberBox or T.Box(fs, b)
	if not box then return b end
	local fight = type(InCombatLockdown) == "function" and InCombatLockdown()
	if type(texts) == "table" and (fight or Try(b, "IsProtected") == true) then
		Box.pending[b] = texts
	elseif type(texts) == "table" then
		Box.pending[b] = nil
		box.locked = nil
		Box.pad(fs, box)
		local width = tonumber((Try(b, "GetWidth"))) or box.min
		-- a tall pill (two lines) keeps its width for words that wrap onto its lines, with the same spare
		local wrapRoom = (width - box.pad) / (T.FIT.margin * T.FIT.reserve)
		local need = 0
		for _, t in ipairs(texts) do
			t = tostring(t or "")
			if not (box.lines >= 2 and fs.wuberBase and wraps(t, fs.wuberBase, fs.wuberWeight, wrapRoom, box.lines)) then
				need = math.max(need, tonumber((T.FitWidth(fs, t))) or 0)
			end
		end
		local want = math.ceil(need * T.FIT.reserve + box.pad)
		if want > width and not Box.pinned(b, "LEFT", "RIGHT") and (box.free or not Box.leans(b)) then
			-- (a host not laid out yet has no width: the words decide, unless the site set the width itself)
			local pw = tonumber((Try(Try(b, "GetParent"), "GetWidth"))) or 0
			local most = pw > 0 and Box.max(box) or (box.keep and box.min) or box.max or want
			local to = math.min(want, most)
			if to > width then
				Box.size(box, "SetWidth", to)
				box.min, width = to, to
			end
		end
		fs.wuberBoxRoom = math.max(1, width - box.pad)
		if fs.wuberRoom then fs.wuberRoom = fs.wuberBoxRoom end
	end
	box.locked = true
	local keep = fs.wuberText or ""
	fs.wuberText = nil
	fs:SetText(keep)
	return b
end

local function nextSmaller(px, low)
	if px <= low then return nil end
	local cur = T.Snap(px)
	for p = px - 1, math.floor(low), -1 do
		local s = T.Snap(p)
		if s < cur then return s end
	end
	return nil
end

-- (20 Nov hotfix) the game's own answer wins: our widths are estimates, and when the game still cuts the
-- text ("Advertis...", "tap Res..."), wrap a two-line label and shrink until the game says it fits
local function realFit(fs, box)
	if fs.wuberFitting or not fs.wuberBase or Try(fs, "IsTruncated") ~= true then return end
	local weight = fs.wuberWeight
	fs.wuberFitting = true
	if box and not Box.grow(fs, box) then fs.wuberFitting = false return end
	local two = (fs.wuberLines or 1) >= 2
	local wrappedNow = false
	if two and not fs.wuberShrinkFirst then
		Try(fs, "SetWordWrap", true)
		fs.wuberWrapped = true
		wrappedNow = true
	end
	local low = fs.wuberMin or math.max(drawn(8) >= 9 and 8 or 9, math.floor(fs.wuberBase * 0.8))
	local px = tonumber(fs.wuberPx) or fs.wuberBase
	local needAfter = two and fs.wuberShrinkFirst and not fs.wuberWrapped
	local nxt = nextSmaller(px, low)
	local trunc = not wrappedNow or ((nxt or needAfter) and Try(fs, "IsTruncated") == true)
	while nxt and trunc do
		px = nxt
		pcall(T.SetFont, fs, px, weight)
		nxt = nextSmaller(px, low)
		trunc = (nxt or needAfter) and Try(fs, "IsTruncated") == true or false
	end
	-- (T.FitOrWrap) one line at the smallest size still cut: two lines, from full size again
	if needAfter and trunc then
		if px ~= fs.wuberBase then pcall(T.SetFont, fs, fs.wuberBase, weight) end
		Try(fs, "SetWordWrap", true)
		fs.wuberWrapped = true
		px = fs.wuberBase
		nxt = nextSmaller(px, low)
		while nxt and Try(fs, "IsTruncated") == true do
			px = nxt
			pcall(T.SetFont, fs, px, weight)
			nxt = nextSmaller(px, low)
		end
	end
	fs.wuberFitting = false
end

-- Fit(fs): a one-line label whose text is wider than its room gets a smaller size (down to
-- 80%, never below 9) instead of "..."; a label allowed two lines (T.Lines(fs, 2)) wraps
-- first. Runs by itself on SetText and SetWidth of every T.Text label.
-- (design round 3) The smaller size is the next one down the scale (a body label goes 14, 12, 11; a
-- caption has nowhere to go: its frame must hold it), because T.SetFont and T.MeasureText snap alike.
local wholeQueue, wholePending = {}, false
local function flushWhole()
	wholePending = false
	local q = wholeQueue
	wholeQueue = {}
	for fs in pairs(q) do
		fs.wuberWholeAsk = nil
		-- (each on its own, as with a timer each: one label's error must not leave the rest without their hover)
		local ok, err = pcall(function() if not fs.wuberWhole and T.CutOneLine(fs) then T.WholeOnHover(fs) end end)
		if not ok then W.Error("fit", err) end
	end
end

function T.Fit(fs)
	if type(fs) ~= "table" or fs.wuberFitting or not fs.wuberBase then return end
	fontDirty[fs], fitRoom[fs] = nil, nil
	-- (text fit) a label bound to its box (T.Box) runs the ladder in every language, also in the client's own font
	-- (Russian, Korean, Chinese: measured by the game); every other label is fitted as before
	local box = fs.wuberBox
	local live = box ~= nil
	if (T.poppins == false or fs.wuberFace) and not live then
		-- (2.6.0, one code path) the client's own font: Inter's table cannot measure it, so the game's own answer fits the
		-- label: back to full size on one line, then a label allowed more lines wraps and one still cut shrinks (realFit)
		if fs.wuberWrapOn and not fs.wuberLines then return end
		fs.wuberFitting = true
		if fs.wuberPx ~= fs.wuberBase then pcall(T.SetFont, fs, fs.wuberBase, fs.wuberWeight) end
		if fs.wuberLines then Try(fs, "SetWordWrap", false) end
		fs.wuberWrapped = false
		fs.wuberFitting = false
		realFit(fs, nil)
		return
	end
	-- a label its maker lets wrap already has room (more lines); leave its size alone
	if fs.wuberWrapOn and not fs.wuberLines then
		-- S12: drawn a notch up only when that adds no line (a wrapped label's layout keeps)
		local base, flat = fs.wuberBase, nil
		local room = drawn(base) ~= base and roomOf(fs)
		if room and lineCount(fs.wuberText or "", drawn(base), fs.wuberWeight, room) > lineCount(fs.wuberText or "", base, fs.wuberWeight, room) then
			flat = true
		end
		if fs.wuberPx ~= base or fs.wuberFlat ~= flat then
			fs.wuberFlat = flat
			fs.wuberFitting = true
			pcall(T.SetFont, fs, fs.wuberBase, fs.wuberWeight)
			fs.wuberFitting = false
		end
		return
	end
	if live then
		fs.wuberFitting = true
		local ok, err = pcall(Box.fit, fs, box)
		fs.wuberFitting = false
		if not ok then W.Error("fit", err) end
	end
	local text = fs.wuberText or ""
	local base, weight = fs.wuberBase, fs.wuberWeight
	local room = roomOf(fs)
	-- (2.9.1) its box cannot be measured yet (Box.fit): no room to fit into until it can, so nothing is shrunk or wrapped
	if fs.wuberBoxWait then room = nil end
	fitRoom[fs] = room
	local px, wrap = base, false
	-- (2.4 fix round 3, stage A) a label allowed more lines (T.Lines, or SetMaxLines of 2 or more) wraps first,
	-- at full size; it shrinks only when its lines still do not hold the text, and then only as far as they do
	local lines = fs.wuberLines or ((tonumber(fs.wuberMaxLines) or 0) >= 2 and fs.wuberMaxLines) or 1
	local shrinkFirst = fs.wuberShrinkFirst and lines >= 2
	if room and text ~= "" and T.MeasureText(text, base, weight) > room then
		if lines >= 2 and not shrinkFirst and wraps(text, base, weight, room, lines) then
			wrap = true
		else
			-- never drawn below 9 (S12 draws small sizes a notch up, so the floor is asked for in drawn px)
			local low = fs.wuberMin or math.max(drawn(8) >= 9 and 8 or 9, math.floor(base * 0.8))
			if shrinkFirst then
				-- (T.FitOrWrap) one line at a smaller size first; still too long at the smallest: two lines from full size
				while T.MeasureText(text, px, weight) > room do
					local nxt = nextSmaller(px, low)
					if not nxt then break end
					px = nxt
				end
				if T.MeasureText(text, px, weight) > room then
					px = base
					while not wraps(text, px, weight, room, lines) do
						local nxt = nextSmaller(px, low)
						if not nxt then break end
						px = nxt
					end
					wrap = true
				end
			elseif lines >= 2 then
				while not wraps(text, px, weight, room, lines) do
					local nxt = nextSmaller(px, low)
					if not nxt then break end
					px = nxt
				end
				wrap = T.MeasureText(text, px, weight) > room
			else
				while T.MeasureText(text, px, weight) > room do
					local nxt = nextSmaller(px, low)
					if not nxt then break end
					px = nxt
				end
			end
		end
	end
	-- (2.9.0, any size) a label allowed two lines whose words the width table says fit one, though not by much: the game's own
	-- width at the size this label is drawn at on screen (the probe: letters land on whole screen pixels, wider at some window
	-- sizes) says whether they take the second line. Word wrap is on either way (below); this makes fs.wuberWrapped, which
	-- callers size their rows by, say what the game draws, from the first paint on
	if not wrap and px == base and lines >= 2 and not shrinkFirst and room and text ~= "" then
		local est = T.MeasureText(text, base, weight)
		if est <= room and est > room * 0.85 and Box.probe(nil, text, base, weight, fs) > room then wrap = true end
	end
	local wasFlat = fs.wuberFlat
	fs.wuberFlat = nil
	fs.wuberFitting = true
	if px ~= fs.wuberPx or wasFlat then pcall(T.SetFont, fs, px, weight) end
	-- (20 Nov hotfix) a label allowed two lines keeps word wrap on even when our estimate says one line
	-- fits: the game draws some strings wider than the estimate, and with wrap off it cut them ("tap Res...")
	if fs.wuberLines or lines >= 2 then Try(fs, "SetWordWrap", wrap or (lines >= 2 and not shrinkFirst)) end
	fs.wuberFitting = false
	fs.wuberWrapped = wrap
	if not fs.wuberBoxWait then realFit(fs, live and box or nil) end
	-- (2.9.0, any size) the estimate said one line and word wrap stayed on (above): the game's own count says whether the label
	-- took a second line after all (its letters land on whole screen pixels, wider at some window sizes), so a caller that sizes
	-- a row by fs.wuberWrapped sizes it for what is drawn
	if not fs.wuberWrapped and (fs.wuberLines or lines >= 2) and not shrinkFirst and (tonumber(Try(fs, "GetNumLines")) or 1) >= 2 then
		fs.wuberWrapped = true
	end
	if live and not fs.wuberBoxWait then pcall(Box.check, fs) end
	-- (design round 4) still one line and cut: hovering it will show the whole text (T.WholeOnHover, Theme.Forms)
	-- (the game's answer can come before the label is laid out, and a hook set now would not survive the widget's own
	-- SetScript): so a label our measure finds too wide is looked at again a moment later, once it is laid out
	if not fs.wuberWhole and not fs.wuberWholeAsk and not wrap and lines < 2 and T.WholeOnHover
		and room and text ~= "" and T.MeasureText(text, px, weight) > room then
		fs.wuberWholeAsk = true
		wholeQueue[fs] = true
		if not wholePending then
			wholePending = true
			W.After(0, flushWhole)
		end
	end
end

-- Lines(fs, n): the label may wrap onto n lines (2) when its text is too long for one.
function T.Lines(fs, n)
	fs.wuberLines = n
	T.Fit(fs)
	return fs
end

-- FitOrWrap(fs): one line while a slightly smaller size holds the words; two lines only when they would still be cut.
-- Set once on the label: every later SetText (and SetWidth) is fitted the same way; fs.wuberWrapped says which it took.
-- (2.6.0, text fit group 6: was UI.FitOrWrap, which each caller ran again after every SetText)
function T.FitOrWrap(fs)
	if type(fs) ~= "table" or not fs.wuberBase then return fs end
	fs.wuberShrinkFirst = true
	return T.Lines(fs, 2)
end

-- A font string: size is a name from T.SIZE ("heading", "body", "caption", ...); a number is snapped to the scale;
-- weight "regular", "medium" or "bold" (default from T.WEIGHT, else medium).
-- Text too wide for its width shrinks a little (T.Fit) rather than being cut short.
function T.Text(parent, size, colour, justify, weight, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	making = true
	T.SetFont(fs, size, weight)
	making = false
	fs:SetTextColor(T.RGB(colour or "white"))
	fs:SetJustifyH(justify or "LEFT")
	Try(fs, "SetJustifyV", "MIDDLE")
	Try(fs, "SetWordWrap", false)
	local setText, setWidth, setWrap, setMax = fs.SetText, fs.SetWidth, fs.SetWordWrap, fs.SetMaxLines
	if type(setMax) == "function" then
		-- (2.4 fix round 3) T.Fit knows the lines a label may take
		fs.SetMaxLines = function(self, n, ...)
			self.wuberMaxLines = tonumber(n)
			fontDirty[self] = true
			return setMax(self, n, ...)
		end
	end
	if type(setWrap) == "function" then
		fs.SetWordWrap = function(self, on)
			setWrap(self, on)
			if not self.wuberFitting then
				self.wuberWrapOn = on and true or false
				T.Fit(self)
			end
		end
	end
	if type(setText) == "function" and type(setWidth) == "function" then
		-- The skips below never trust a remembered value alone: the string itself is asked too, so a write that went
		-- past these two (SetSize, a raw or formatted write, a screen setting wuberRoom) is put right.
		local getText, getWidth = fs.GetText, fs.GetWidth
		fs.SetText = function(self, text)
			local t = text ~= nil and tostring(text) or ""
			if t == self.wuberText and not fontDirty[self] and getText(self) == t then return end
			if self.wuberFace or find(t, FACE_LOOK) then
				t = T.FaceFor(self, t)
				text = t
			end
			setText(self, text)
			self.wuberText = t
			T.Fit(self)
		end
		fs.SetWidth = function(self, w)
			local nw = tonumber(w)
			-- only a label whose room is this number: a box or two anchors can have moved since the last fit
			if nw and self.wuberRoom == nw and fitRoom[self] == nw and not fontDirty[self] and not self.wuberBox
				and (tonumber(Try(self, "GetNumPoints")) or 0) < 2 and getWidth(self) == nw then
				return
			end
			setWidth(self, w)
			self.wuberRoom = nw
			T.Fit(self)
		end
	end
	return fs
end

---------------------------------------------------------------------------
-- Textures
---------------------------------------------------------------------------

-- Small static icons packed into Media/icons.tga (512x512, 2 px padding round each).
T.ATLAS = {
	battery = { 274 / 512, 338 / 512, 446 / 512, 478 / 512 },
	bell = { 2 / 512, 66 / 512, 2 / 512, 66 / 512 },
	bug = { 70 / 512, 134 / 512, 2 / 512, 66 / 512 },
	chat = { 138 / 512, 202 / 512, 2 / 512, 66 / 512 },
	check = { 206 / 512, 270 / 512, 2 / 512, 66 / 512 },
	click = { 274 / 512, 338 / 512, 2 / 512, 66 / 512 },
	clock = { 342 / 512, 406 / 512, 2 / 512, 66 / 512 },
	close = { 274 / 512, 306 / 512, 410 / 512, 442 / 512 },
	coin = { 410 / 512, 474 / 512, 2 / 512, 66 / 512 },
	crown = { 2 / 512, 66 / 512, 70 / 512, 134 / 512 },
	gear = { 70 / 512, 134 / 512, 70 / 512, 134 / 512 },
	gift = { 138 / 512, 202 / 512, 70 / 512, 134 / 512 },
	heart = { 206 / 512, 270 / 512, 70 / 512, 134 / 512 },
	heart_outline = { 274 / 512, 338 / 512, 70 / 512, 134 / 512 },
	lock = { 342 / 512, 406 / 512, 70 / 512, 134 / 512 },
	minimap = { 410 / 512, 474 / 512, 70 / 512, 134 / 512 },
	ms_10 = { 70 / 512, 134 / 512, 138 / 512, 202 / 512 },
	ms_100 = { 274 / 512, 338 / 512, 138 / 512, 202 / 512 },
	ms_25 = { 138 / 512, 202 / 512, 138 / 512, 202 / 512 },
	ms_5 = { 2 / 512, 66 / 512, 138 / 512, 202 / 512 },
	ms_50 = { 206 / 512, 270 / 512, 138 / 512, 202 / 512 },
	ms_calendar = { 342 / 512, 406 / 512, 138 / 512, 202 / 512 },
	ms_car = { 410 / 512, 474 / 512, 138 / 512, 202 / 512 },
	ms_clock = { 2 / 512, 66 / 512, 206 / 512, 270 / 512 },
	ms_flame = { 70 / 512, 134 / 512, 206 / 512, 270 / 512 },
	ms_heart = { 138 / 512, 202 / 512, 206 / 512, 270 / 512 },
	ms_hourglass = { 206 / 512, 270 / 512, 206 / 512, 270 / 512 },
	ms_moon = { 274 / 512, 338 / 512, 206 / 512, 270 / 512 },
	ms_pin = { 342 / 512, 406 / 512, 206 / 512, 270 / 512 },
	ms_portal = { 410 / 512, 474 / 512, 206 / 512, 270 / 512 },
	ms_tile_extra = { 2 / 512, 66 / 512, 274 / 512, 338 / 512 },
	ms_tile_lock = { 70 / 512, 134 / 512, 274 / 512, 338 / 512 },
	ms_tile_night = { 138 / 512, 202 / 512, 274 / 512, 338 / 512 },
	ms_tile_place = { 206 / 512, 270 / 512, 274 / 512, 338 / 512 },
	ms_tile_ride = { 274 / 512, 338 / 512, 274 / 512, 338 / 512 },
	ms_tile_time = { 342 / 512, 406 / 512, 274 / 512, 338 / 512 },
	note = { 410 / 512, 474 / 512, 274 / 512, 338 / 512 },
	phone_glyph = { 2 / 512, 66 / 512, 342 / 512, 406 / 512 },
	question = { 70 / 512, 134 / 512, 342 / 512, 406 / 512 },
	ride = { 138 / 512, 202 / 512, 342 / 512, 406 / 512 },
	search = { 310 / 512, 342 / 512, 410 / 512, 442 / 512 },
	shield = { 206 / 512, 270 / 512, 342 / 512, 406 / 512 },
	soulshard = { 274 / 512, 338 / 512, 342 / 512, 406 / 512 },
	speaker = { 342 / 512, 406 / 512, 342 / 512, 406 / 512 },
	star = { 346 / 512, 378 / 512, 410 / 512, 442 / 512 },
	star_outline = { 382 / 512, 414 / 512, 410 / 512, 442 / 512 },
	summon = { 410 / 512, 474 / 512, 342 / 512, 406 / 512 },
	trophy = { 2 / 512, 66 / 512, 410 / 512, 474 / 512 },
	wheel = { 70 / 512, 134 / 512, 410 / 512, 474 / 512 },
}

function T.SetIcon(tex, name, flipX)
	local c = T.ATLAS[name]
	local ok
	if c then
		ok = tex:SetTexture(T.MEDIA .. "icons")
		if flipX then
			tex:SetTexCoord(c[2], c[1], c[3], c[4])
		else
			tex:SetTexCoord(c[1], c[2], c[3], c[4])
		end
	else
		ok = tex:SetTexture(T.MEDIA .. name)
		if flipX then
			tex:SetTexCoord(1, 0, 0, 1)
		else
			tex:SetTexCoord(0, 1, 0, 1)
		end
	end
	return ok
end

function T.Tex(parent, name, layer, sub)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	T.SetIcon(t, name)
	return t
end

-- A white glyph from Media (summon, ride, check, star, close, back, search, ...), tinted.
function T.Icon(parent, name, size, colour, layer)
	local t = T.Tex(parent, name, layer or "OVERLAY")
	t:SetSize(size or 16, size or 16)
	t:SetVertexColor(T.RGB(colour or "white"))
	return t
end

function T.Circle(parent, size, colour, layer, sub)
	local t = T.Tex(parent, "circle", layer or "ARTWORK", sub)
	Try(t, "SetSnapToPixelGrid", false) -- (each edge put on a pixel by itself, a small one comes out as an egg)
	Try(t, "SetTexelSnappingBias", 0)
	t:SetSize(size or 16, size or 16)
	t:SetVertexColor(T.RGB(colour or "white"))
	return t
end

-- Nine textures from one square source, so a rounded shape stretches to any size.
-- c: the corner part of the texture (0..0.5); px: the corner's size on screen;
-- out: how far the shape reaches outside the frame (shadows).
local NINE = {
	TL = { 0, "c", 0, "c" }, T = { "c", "1-c", 0, "c" }, TR = { "1-c", 1, 0, "c" },
	L = { 0, "c", "c", "1-c" }, M = { "c", "1-c", "c", "1-c" }, R = { "1-c", 1, "c", "1-c" },
	BL = { 0, "c", "1-c", 1 }, B = { "c", "1-c", "1-c", 1 }, BR = { "1-c", 1, "1-c", 1 },
}

local function nineAt(c) -- (worked out once for each c)
	local all = NINE[c]
	if not all then
		all = {}
		for k, tc in pairs(NINE) do
			if type(k) == "string" then
				all[k] = {}
				for i, x in ipairs(tc) do all[k][i] = x == "c" and c or x == "1-c" and 1 - c or x end
			end
		end
		NINE[c] = all
	end
	return all
end

local Slice = {}
Slice.__index = Slice
function Slice:SetColor(c, alpha)
	local r, g, b, a = T.RGB(c, alpha)
	-- (2.9.1) a card's fill marked glass (T.Glass) lets this much of a living skin's backdrop through; its words never fade
	if self.glass then a = (tonumber(a) or 1) * (T.glassK or 1) end
	for _, t in pairs(self.parts) do t:SetVertexColor(r, g, b, a) end
	self.colour, self.alpha = c, alpha
end
function Slice:SetShown(shown)
	for _, t in pairs(self.parts) do
		if shown then t:Show() else t:Hide() end
	end
end
function Slice:SetAlpha(a)
	for _, t in pairs(self.parts) do t:SetAlpha(a) end
end

-- anchor: lay the slices round another region (they still belong to frame, so they draw at
-- frame's level: the phone's shadow sits under the window and round the whole handset).
-- whole: a plain fill whose middle reaches from side to side, so it needs no strip at the left and the right (seven textures).
function T.NineSlice(frame, name, px, c, layer, sub, out, anchor, whole)
	out = out or 0
	layer, sub, name = layer or "BACKGROUND", sub or 0, T.MEDIA .. name
	local p = {}
	local s = setmetatable({ parts = p }, Slice)
	for k, tc in pairs(nineAt(c)) do
		if not (whole and (k == "L" or k == "R")) then
			local t = frame:CreateTexture(nil, layer, nil, sub)
			t:SetTexture(name)
			t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
			p[k] = t
		end
	end
	local to = anchor or frame
	p.TL:SetSize(px, px)
	p.TL:SetPoint("TOPLEFT", to, "TOPLEFT", -out, out)
	p.TR:SetSize(px, px)
	p.TR:SetPoint("TOPRIGHT", to, "TOPRIGHT", out, out)
	p.BL:SetSize(px, px)
	p.BL:SetPoint("BOTTOMLEFT", to, "BOTTOMLEFT", -out, -out)
	p.BR:SetSize(px, px)
	p.BR:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", out, -out)
	p.T:SetPoint("TOPLEFT", p.TL, "TOPRIGHT")
	p.T:SetPoint("BOTTOMRIGHT", p.TR, "BOTTOMLEFT")
	p.B:SetPoint("TOPLEFT", p.BL, "TOPRIGHT")
	p.B:SetPoint("BOTTOMRIGHT", p.BR, "BOTTOMLEFT")
	if whole then
		p.M:SetPoint("TOPLEFT", p.TL, "BOTTOMLEFT")
		p.M:SetPoint("BOTTOMRIGHT", p.BR, "TOPRIGHT")
		return s
	end
	p.L:SetPoint("TOPLEFT", p.TL, "BOTTOMLEFT")
	p.L:SetPoint("BOTTOMRIGHT", p.BL, "TOPRIGHT")
	p.R:SetPoint("TOPLEFT", p.TR, "BOTTOMLEFT")
	p.R:SetPoint("BOTTOMRIGHT", p.BR, "TOPRIGHT")
	p.M:SetPoint("TOPLEFT", p.TL, "BOTTOMRIGHT")
	p.M:SetPoint("BOTTOMRIGHT", p.BR, "TOPLEFT")
	return s
end

-- A rounded fill on frame. (3.0.0) radius is obeyed. It is the corner of the shape that is drawn: a number (an outline one
-- unit outside a corner of 12 asks for 13), or the name of a look's value ("float.radius": it follows the look). Nothing, or
-- T.CORNER.radius, is the frame's own corner: that of the first rounded shape on it, else the app's. So an edge laid on a
-- card always fits the card. (That very number on a card with another corner: ask by name, "plain.radius".) On a pill
-- (T.PillFill) it is always the pill's corner, whatever is asked: that one changes with the pill's height, so no number fits it.
-- A corner is never more than half the frame's height. It follows the frame when it is sized later (OnSizeChanged, OnShow).
-- out: how far the fill reaches outside the frame (an outline): its corners are that much larger. A shape that must keep a
-- radius of its own whatever its size (the handset, the driver's big button) uses T.NineSlice itself.
-- how: "line" the thin line round the shape in place of the fill; "whole" a fill of seven textures (T.NineSlice); "late" a fill that
-- starts clear (a row under the mouse): it has no textures before it first gets a colour that can be seen.
-- T.CORNER.radius reads the look table; window: the corner of the window art (Media/winbg.tga), for what must lie inside it
-- (a sheet's dim); small: a frame lower than this cannot hold the app's corner; round: up to here a pill is fully round.
T.CORNER = setmetatable({ small = 28, round = 32, window = 7 }, { __index = function(_, k)
	if k == "radius" then return type(T.Look) == "function" and T.Look("plain.radius") or 14 end
end })
local pillCorner -- (the corner of a pill over T.CORNER.round high)
local function cornerFor(s, h)
	h = tonumber(h)
	if s.pill then return math.min(s.pill.capsule and h and h / 2 or pillCorner(s.pill), h and h > 0 and h / 2 or 999) end -- (a pill's own fill)
	local pill = s.host.wuberPill -- (the corner it is drawn with now: its round caps, or its rectangle's corner)
	local r
	if pill and h and h > 0 then
		if pill.v3 then r = math.min(pill.capsule and h / 2 or pillCorner(pill), h / 2)
		else r = (pill.capsule and pill.parts[1] or pill.rect.parts.TL):GetWidth() end
	end
	r = r or s.asked or s.host.wuberCorner or T.CORNER.radius
	if type(r) == "string" then r = tonumber(T.Look(r)) or 14 end
	r = r + s.reach
	if h and h > 0 then r = math.min(r, h / 2 + s.reach) end
	return r
end
-- (a caller that typed 14 means the app's one corner, which is the look's now, whatever look was on when the card was made)
local APP = 14
-- what a shape on frame asks for: nil the frame's own corner, else a name or a number (without its reach outside)
local function askCorner(s, frame, radius)
	s.host = frame
	if type(radius) == "string" then s.asked = radius
	elseif tonumber(radius) and radius ~= T.CORNER.radius and radius - s.reach ~= APP then s.asked = math.max(0, radius - s.reach) end
	if s.asked and not frame.wuberCorner then frame.wuberCorner = s.asked end
end
local TOPS, MIDS, FEET = { "TL", "T", "TR" }, { "L", "M", "R" }, { "BL", "B", "BR" }
local CORNERS = { "TL", "TR", "BL", "BR" }
local function setCorners(s, px)
	for _, k in ipairs(CORNERS) do s.parts[k]:SetSize(px, px) end
end
-- a pill or a surface got another corner: what lies on it (T.Rounded) takes that one too
local function refitRings(on)
	for _, ring in ipairs(on.rings or {}) do pcall(ring.refit) end
end
local function lateRounded(frame, colour, radius, layer, sub, out)
	local e = setmetatable({ parts = {}, colour = colour }, Slice)
	function e.SetColor(self, c, alpha)
		self.colour, self.alpha = c, alpha
		if self.shape then return self.shape:SetColor(c, alpha) end
		local r, g, b, a = T.RGB(c, alpha)
		if a <= 0 then return end
		self.shape = T.Rounded(frame, alpha and { r, g, b, a } or c, radius, layer, sub, out)
		self.parts = self.shape.parts
		if alpha then self.shape.colour, self.shape.alpha = c, alpha end
		if self.hidden then Slice.SetShown(self, false) end
	end
	function e.SetShown(self, shown)
		self.hidden = not shown
		Slice.SetShown(self, shown)
	end
	e:SetColor(colour)
	return e
end
function T.Rounded(frame, colour, radius, layer, sub, out, how)
	if how == "late" then return lateRounded(frame, colour, radius, layer, sub, out) end
	local ask = { reach = tonumber(out) or 0 }
	askCorner(ask, frame, radius)
	local s = T.NineSlice(frame, how == "line" and "rounded_edge" or "rounded", cornerFor(ask, Try(frame, "GetHeight")), 0.25,
		layer or "BACKGROUND", sub or 0, out, nil, how == "whole")
	s.host, s.asked, s.reach = frame, ask.asked, ask.reach
	s:SetColor(colour or "card")
	local function fit(_, _, h)
		local px = cornerFor(s, h or Try(frame, "GetHeight"))
		if px == s.px then return end
		s.px = px
		setCorners(s, px)
	end
	s.refit = fit
	fit()
	local on = frame.wuberPill or frame.wuberSurface
	if on then
		on.rings = on.rings or {}
		on.rings[#on.rings + 1] = s
	end
	Try(frame, "HookScript", "OnSizeChanged", fit)
	Try(frame, "HookScript", "OnShow", function() fit() end)
	return s
end

-- A pill fill (fully round ends) on frame; the caps are half the frame's height.
-- (Design 1) Fully round only up to T.CORNER.round (32) high: a taller one is a rounded rectangle with
-- the app's one corner, or (3.0.0) the one asked for: radius, a number or the name of a look's value ("primary.radius").
-- It has a nine-slice of its own, s.rect, made when first needed; s.capsule says which shape
-- shows. SetHeight chooses, so a fill sized later changes shape with it.
local Pill3 = {}
Pill3.__index = Pill3
-- (3.0.0) T.AfterFade(frame, key, fn): W.Safe(fn, key) once no fade runs on frame or round it any more, the next frame at the earliest.
-- The game does not take another strength (alpha) for a picture while an Alpha animation runs round it, and does not catch up later: what
-- gets another strength must be painted once more. One waiting fn for each key; after four seconds it runs whatever still plays.
do
	local waits, seen, sweeper = {}, {}, nil
	local function plays(...)
		for i = 1, select("#", ...) do
			local ag = select(i, ...)
			if Try(ag, "IsPlaying") == true then
				for _, a in ipairs({ Try(ag, "GetAnimations") }) do
					if Try(a, "GetObjectType") == "Alpha" then return true end
				end
			end
		end
		return false
	end
	local function groupsOf(frame) return plays(frame:GetAnimationGroups()) end
	local function fades(frame)
		if type(frame) ~= "table" then return false end
		if seen[frame] == nil then
			local ran, on = pcall(groupsOf, frame)
			seen[frame] = ran and on or fades(Try(frame, "GetParent"))
		end
		return seen[frame]
	end
	local function sweep(self, elapsed)
		for k in pairs(seen) do seen[k] = nil end
		local over
		for key, w in pairs(waits) do
			w.left = w.left - (tonumber(elapsed) or 0)
			if w.left <= 0 or not fades(w.frame) then
				over = over or {}
				over[key] = w
			end
		end
		for key, w in pairs(over or {}) do
			waits[key] = nil
			W.Safe("after a fade", w.fn, key)
		end
		if next(waits) == nil then self:Hide() end
	end
	-- T.Fades(frame): does one run on it or round it now?
	function T.Fades(frame)
		for k in pairs(seen) do seen[k] = nil end
		return fades(frame)
	end
	function T.AfterFade(frame, key, fn)
		local w = waits[key]
		if w then
			w.frame, w.fn, w.left = frame, fn, 4
			return
		end
		waits[key] = { frame = frame, fn = fn, left = 4 }
		if not sweeper then
			sweeper = CreateFrame("Frame", nil, UIParent)
			sweeper:SetScript("OnUpdate", sweep)
		end
		sweeper:Show()
	end
end
function pillCorner(self)
	local o = self.outer -- (T.PillInside: it lies in that one, 2 units from its edge: the two bends run beside each other)
	if o then return math.max(2, (o.art and o.art.px or o.capsule and (tonumber(Try(o.frame, "GetHeight")) or 0) / 2 or pillCorner(o)) - 2) end
	local r = self.radius
	if type(r) == "string" then r = T.Look(r) end
	return tonumber(r) or T.CORNER.radius
end
local function pillShow(self)
	local on = not self.hidden
	if on and self.v3 and not self.art then return self:SetColor(self.colour, self.alpha) end -- (it is made now)
	for _, t in ipairs(self.parts) do
		if on and (self.capsule or self.art) then t:Show() else t:Hide() end
	end
	if self.rect and not self.art then self.rect:SetShown(on and not self.capsule) end
end
local pillShapeOf -- a pill's fill with the new pictures (below, with the other shapes)
local function pillAgain(self) self:SetColor(self.colour, self.alpha) end
function Pill3:SetColor(c, alpha)
	local r, g, b, a = T.RGB(c, alpha)
	-- (2.9.1) a pill fill marked glass (T.Glass) lets a living skin's backdrop through; its words never fade
	if self.glass then a = (tonumber(a) or 1) * (T.glassK or 1) end
	if self.v3 and not self.art then -- (nothing of it can be seen: no pictures for it yet)
		self.colour, self.alpha = c, alpha
		if self.hidden or (tonumber(a) or 1) <= 0 then return end
		pillShapeOf(self, self.tall)
	end
	for _, t in ipairs(self.parts) do t:SetVertexColor(r, g, b, a) end
	if self.rect and not self.art then self.rect:SetColor(c, alpha) end
	self.colour, self.alpha = c, alpha
	if self.art and self.drawn ~= a then
		if self.drawn then T.AfterFade(self.frame, self, pillAgain) end
		self.drawn = a
	end
end
function Pill3:SetHeight(h, real) -- (real: its frame's own height, where the caller has just asked)
	h = tonumber(h) or 0
	if self.v3 then -- (one shape for both: only its corner differs)
		-- (a button's fill has its style's corner in self.radius: the look says up to which height it is fully round all the same)
		self.tall, self.capsule = h, h <= (self.radius and T.Look("pill.round") or T.CORNER.round) and not self.outer
		self.rect = not self.capsule and self.art or nil
		if self.art then
			local was = self.art.pixels
			self.art:Fit(h, real)
			if was ~= self.art.pixels then refitRings(self) end -- (a button's style got another corner: its edge and its shine too)
		end
		return
	end
	self.parts[1]:SetWidth(h / 2)
	self.parts[3]:SetWidth(h / 2)
	local capsule = h <= T.CORNER.round
	if not capsule and not self.rect then
		self.rect = T.NineSlice(self.frame, "rounded", pillCorner(self), 0.25, self.layer, self.sub)
		if self.glass and type(T.Glass) == "function" then T.Glass(self.rect) end
		self.rect:SetColor(self.colour or "card", self.alpha)
	end
	if capsule ~= self.capsule then
		self.capsule = capsule
		pillShow(self)
	end
end
function Pill3:SetShown(shown)
	self.hidden = not shown
	pillShow(self)
end

-- hidden: made hidden (the chosen part of a choice that is not the one): it gets its pictures when it first shows, as a clear one does.
function T.PillFill(frame, colour, h, layer, sub, radius, hidden)
	local s = setmetatable({ parts = {}, frame = frame, layer = layer or "BACKGROUND", sub = sub or 0, radius = radius }, Pill3)
	if T.HasArt() then
		s.v3, s.hidden = true, hidden
		s:SetHeight(tonumber(h) or 32)
		s:SetColor(colour or "card")
		if not (frame.wuberPill or frame.wuberCorner) then frame.wuberPill = s end
		return s
	end
	local coords = { { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }
	for i = 1, 3 do
		local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
		t:SetTexture(T.MEDIA .. "pill")
		t:SetTexCoord(coords[i][1], coords[i][2], 0, 1)
		s.parts[i] = t
	end
	local l, m, r = s.parts[1], s.parts[2], s.parts[3]
	l:SetPoint("TOPLEFT", frame, "TOPLEFT")
	l:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT")
	r:SetPoint("TOPRIGHT", frame, "TOPRIGHT")
	r:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
	m:SetPoint("TOPLEFT", l, "TOPRIGHT")
	m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
	s:SetColor(colour or "card")
	s:SetHeight(h or 32)
	if hidden then s:SetShown(false) end
	if not (frame.wuberPill or frame.wuberCorner) then frame.wuberPill = s end
	return s
end

---------------------------------------------------------------------------
-- Card: one flat rounded panel
---------------------------------------------------------------------------

-- (3.0.0) The new pictures (Media/v3: every corner and line at every size, in screen pixels; T.ART says where). They come with
-- a restart of the game only, so nothing may draw with them before this says they are there: the older pictures do until then.
T.PICTURES = 0 -- (none yet: Theme/Pictures.lua, a new file, says which there are)
function T.HasArt() return (tonumber(T.PICTURES) or 0) >= 3 end

-- how many screen pixels one unit takes inside frame
function T.PixelScale(frame)
	local ok, _, tall = pcall(GetPhysicalScreenSize)
	tall = ok and tonumber(tall) or 0
	local k = (tonumber(Try(frame, "GetEffectiveScale")) or 1) * (tall > 0 and tall or 768) / 768
	return k > 0 and k or 1
end

-- T.SheetAt(kind, px) -> the picture of that kind nearest to px screen pixels: { n =, x =, y =, w =, h = } in the pixels of
-- its sheet (T.ART.sheet wide). Only the pictures somebody asked for get a table: all the sizes of the few kinds a login
-- draws were 90 KB. (Kept under the size asked for, a number, and under the picture's own size, the word in T.ART.)
local sheets = {}
function T.SheetAt(kind, px)
	local list = sheets[kind]
	if not list then list = {} sheets[kind] = list end
	local best = list[px]
	if best then return best end
	local art, name, off = tostring(T.ART[kind]), nil, nil
	for size in art:gmatch("(%d+)=") do
		local by = math.abs(tonumber(size) - px)
		if not off or by < off then name, off = size, by end
	end
	if not name then return nil end
	best = list[name]
	if not best then
		local x, y, w, h = art:match("%f[%d]" .. name .. "=(%d+),(%d+),?(%d*),?(%d*)")
		local n, wide = tonumber(name), T.ART.sheet
		x, y = tonumber(x), tonumber(y)
		best = { n = n, x = x, y = y, w = tonumber(w) or n, h = tonumber(h) or n,
			x0 = x / wide, x1 = (x + n) / wide, y0 = y / wide, y1 = (y + n) / wide } -- (as SetTexCoord takes them)
		list[name] = best
	end
	list[px] = best
	return best
end

local fadeLow, fadeHigh -- two colour objects, used again and again
local function fade(t, r, g, b, a, r2, g2, b2, a2) -- from the lower end to the upper
	if type(CreateColor) == "function" and t.SetGradient then
		if not fadeLow then fadeLow, fadeHigh = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1) end
		t:SetVertexColor(1, 1, 1, 1) -- (or the colour it had before lies in the gradient too)
		fadeLow:SetRGBA(r, g, b, a)
		fadeHigh:SetRGBA(r2, g2, b2, a2)
		if pcall(t.SetGradient, t, "VERTICAL", fadeLow, fadeHigh) then return end
	end
	t:SetVertexColor((r + r2) / 2, (g + g2) / 2, (b + b2) / 2, (a + a2) / 2)
end

-- A card's own fill, or the thin line round it (line): a Slice with corners cut to the pixel once the new pictures are there.
-- shape.low: its strength at the foot, for a line that catches the light at the top. shape:Fade(top, low): from one colour at its upper
-- end to another at its foot, each a name or a table with its strength; SetColor makes it one colour again.
-- A line's straight sides are as wide as its corners and lie edge to edge with them (T.NineSlice's own places), and the line is in the
-- picture. The game puts each edge of a texture on a whole pixel by itself: a side of its own, one pixel thin, could come out as none or
-- two on a card that stands between two pixels, or a pixel beside the bend. Edges that are the same number go to the same pixel. And a
-- card in the middle of something often stands exactly half way between two pixels, where the last digit of a sum would send its left edge
-- one way and the right end of its corner the other: so the whole shape stands a hair (a hundredth of a unit) to the right and up.
local plainNine = T.NineSlice -- (surfaces paint these themselves: see T.ApplyTheme)
local Shape = {}
Shape.__index = Shape
Shape.SetShown, Shape.SetAlpha = Slice.SetShown, Slice.SetAlpha
local function paintShape(self)
	local r, g, b, a = T.RGB(self.colour, self.alpha)
	local p, low = self.parts, self.low
	if self.strong ~= a then -- (strong: how strong it was painted last; a part's drawn says whether it is on show)
		local late = false
		if self.strong and self.host then
			T.AfterFade(self.host, self, self.Repaint)
			late = low == nil and not self.foot and not self.faded and T.Fades(self.host)
		end
		if late then a = self.strong else self.strong = a end -- (its colour now, its strength when it is taken)
	end
	if low == nil and not self.foot and not self.faded then
		for _, t in pairs(p) do t:SetVertexColor(r, g, b, a) end
		return
	end
	self.faded = true -- a picture that had a gradient once is always given one: the two do not mix
	local fr, fg, fb, fa = r, g, b, low or a
	if self.foot then fr, fg, fb, fa = T.RGB(self.foot, self.footAlpha) end
	-- (how tall it is now: one that was made before it was placed would have corners and sides in another shade than its middle)
	local tall = tonumber(Try(self.host, "GetHeight")) or 0
	local k = math.min(0.5, self.px / math.max(1, tall > 0 and tall or self.tall))
	if p.M and self.art then fade(p.M, fr, fg, fb, fa, r, g, b, a) end -- (it reaches from the upper edge to the lower)
	local r1, g1, b1, a1 = r + (fr - r) * k, g + (fg - g) * k, b + (fb - b) * k, a + (fa - a) * k
	local r2, g2, b2, a2 = fr + (r - fr) * k, fg + (g - fg) * k, fb + (b - fb) * k, fa + (a - fa) * k
	for i = 1, 3 do
		local top, m, foot = p[TOPS[i]], p[MIDS[i]], p[FEET[i]]
		if top then fade(top, r1, g1, b1, a1, r, g, b, a) end
		if m and not (self.art and i == 2) then fade(m, r2, g2, b2, a2, r1, g1, b1, a1) end
		if foot then fade(foot, fr, fg, fb, fa, r2, g2, b2, a2) end
	end
end
Shape.Repaint = paintShape
function Shape:SetColor(c, alpha)
	self.colour, self.alpha, self.foot = c, alpha, nil
	paintShape(self)
end
function Shape:Fade(top, low, alpha, lowAlpha)
	self.colour, self.alpha, self.foot, self.footAlpha = top, alpha, low, lowAlpha
	paintShape(self)
end
local allShapes = setmetatable({}, { __mode = "k" })
local agreed = {} -- scale -> true, and at: the moment (scaleStill)
local newShape
do
-- With the new pictures a shape has no more of them than it needs (a page of settings has three hundred pills): four corners, a
-- fill's middle from the upper edge to the lower, a line's upper and lower side. The left and the right side come when there is room between
-- the corners. Where that is less than two pixels a fill needs none: a corner's picture goes on that far under its bend. (A line has
-- them for any part of a pixel: a corner drawn a hair taller would blur its upper side.)
local MORE = 2 -- (tools/art/make_v3_art.py: PAD)
local floor, min, max = math.floor, math.min, math.max
local function plainPiece(t) -- (a plain strip: from the sheet's white block)
	local q, one = T.SheetAt("white", 16), 1 / T.ART.sheet
	t:SetTexCoord(q.x0 + 4 * one, q.x0 + 12 * one, q.y0 + 4 * one, q.y0 + 12 * one)
end
local function sideOf(s, k, up, low)
	local t = s.host:CreateTexture(nil, s.layer, nil, s.sub)
	t:SetTexture(T.MEDIA .. "v3\\" .. s.file)
	if not s.line then plainPiece(t) end
	t:SetPoint("TOPLEFT", up, "BOTTOMLEFT")
	t:SetPoint("BOTTOMRIGHT", low, "TOPRIGHT")
	if s.colour then
		t:SetVertexColor(up:GetVertexColor())
		t:SetAlpha(up:GetAlpha())
		if not up:IsShown() then t:Hide() end
	end
	s.parts[k] = t
	if s.pill then s.pill.parts[#s.pill.parts + 1] = t end
end
local function fileOf(line, wide, k) -- the kind and the sheet
	if not line then return "corner", "corner" end
	local thick = math.max(1, math.min(4, math.floor(k * (wide or 1) + 0.5)))
	return "edge" .. thick, thick > 2 and "edge_thick" or "edge"
end
local function fitArt(self, h, real, k)
	k = k or T.PixelScale(self.host)
	local px = floor(cornerFor(self, h) * k + 0.5)
	if h > 0 then px = min(px, floor(h * k / 2 + 0.01)) end
	if self.pill then -- (a pill is told its height, and its frame may have another)
		real = tonumber(real) or tonumber(self.host:GetHeight()) or 0
		self.real = real > 0 and real or nil
		if real > 0 then px = min(px, floor(real * k / 2 + 0.01)) end
	else
		real = h
	end
	if px < 2 then px = 2 end
	local rest, p, line = real > 0 and real * k - 2 * px or 99, self.parts, self.line -- rest: the pixels between an upper corner and a lower one
	local sides = p.L ~= nil or rest >= (line and 0.01 or MORE)
	if sides or rest < 0 then rest = 0 end
	if px == self.pixels and rest == self.rest and k == self.scale and self.wide == self.drawnWide and (p.L or not sides)
		and (h == self.tall or not self.faded) then return end
	self.pixels, self.rest, self.scale, self.tall, self.drawnWide = px, rest, k, h, self.wide
	local kind, file = "corner", "corner"
	if line then kind, file = fileOf(line, self.wide, k) end
	if file ~= self.file then
		self.file = file
		for _, t in pairs(p) do t:SetTexture(T.MEDIA .. "v3\\" .. file) end
	end
	local TL, TR, BL, BR = p.TL, p.TR, p.BL, p.BR
	if sides and not p.L then
		sideOf(self, "L", TL, BL)
		sideOf(self, "R", TR, BR)
	end
	local q, size = T.SheetAt(kind, px), px / k
	local x0, x1, y0, y1 = q.x0, q.x1, q.y0, q.y1
	local yTop, tall = y1, size
	if rest > 0 then yTop, tall = y0 + (y1 - y0) * (px + floor(rest + 0.5)) / px, (px + rest) / k end
	TL:SetSize(size, tall) TR:SetSize(size, tall) BL:SetSize(size, size) BR:SetSize(size, size)
	TL:SetTexCoord(x0, x1, y0, yTop) TR:SetTexCoord(x1, x0, y0, yTop)
	BL:SetTexCoord(x0, x1, y1, y0) BR:SetTexCoord(x1, x0, y1, y0)
	if line then -- the straight sides: the row of pixels next to the bend, where it is upright, all along
		local one = 1 / T.ART.sheet
		local u0, u1, v0, v1 = x1 + 0.49 * one, x1 + 0.51 * one, y1 + 0.49 * one, y1 + 0.51 * one
		p.T:SetTexCoord(u0, u1, y0, yTop) p.B:SetTexCoord(u0, u1, y1, y0)
		if p.L then p.L:SetTexCoord(x0, x1, v0, v1) p.R:SetTexCoord(x1, x0, v0, v1) end
	end
	self.px = size
	if self.faded then paintShape(self) end
end
-- the corner for the frame as it is now
function Shape:Fit(h, real, k)
	h = tonumber(h) or tonumber(Try(self.host, "GetHeight")) or 0
	if self.art then return fitArt(self, h, real, k) end
	local r = cornerFor(self, h)
	if r == self.wants and (h == self.tall or not self.faded) then return end
	self.wants, self.tall, self.px = r, h, r
	setCorners(self, r)
	if self.faded then paintShape(self) end
end
-- A shape that shows or gets another size is asked whether it still has the scale it was cut at. A page shows dozens in one moment, all of one window: when one that was cut
-- at a scale still stands at it, the others of that scale do too. (A window that gets another scale says so itself: T.Resized.)
local function scaleStill(s)
	local k, now = s.scale, GetTime()
	if now ~= agreed.at then agreed = { at = now } end
	if k and not agreed[k] then
		local is = T.PixelScale(s.host)
		if is == k then agreed[k] = true end
		k = is
	end
	return k
end
local function artParts(frame, line, layer, sub, file)
	local path = T.MEDIA .. "v3\\" .. file
	local TL, TR = frame:CreateTexture(nil, layer, nil, sub), frame:CreateTexture(nil, layer, nil, sub)
	local BL, BR = frame:CreateTexture(nil, layer, nil, sub), frame:CreateTexture(nil, layer, nil, sub)
	TL:SetTexture(path) TR:SetTexture(path) BL:SetTexture(path) BR:SetTexture(path)
	TL:SetPoint("TOPLEFT", frame, "TOPLEFT", 0.01, 0.01) TR:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0.01, 0.01)
	BL:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0.01, 0.01) BR:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0.01, 0.01)
	local p = { TL = TL, TR = TR, BL = BL, BR = BR }
	local m = frame:CreateTexture(nil, layer, nil, sub)
	m:SetTexture(path)
	m:SetPoint("TOPLEFT", TL, "TOPRIGHT")
	if line then
		local b = frame:CreateTexture(nil, layer, nil, sub)
		b:SetTexture(path)
		m:SetPoint("BOTTOMRIGHT", TR, "BOTTOMLEFT")
		b:SetPoint("TOPLEFT", BL, "TOPRIGHT") b:SetPoint("BOTTOMRIGHT", BR, "BOTTOMLEFT")
		p.T, p.B = m, b
	else
		m:SetPoint("BOTTOMRIGHT", BR, "BOTTOMLEFT")
		plainPiece(m)
		p.M = m
	end
	return { parts = p, art = true, file = file, layer = layer, sub = sub }
end
-- one pair of scripts for all the shapes of a frame (a button has four)
local function hostSized(frame, _, h)
	if h == frame.wuberSizedH then return end -- (only wider or narrower: the corners stay)
	frame.wuberSizedH = h
	for _, s in ipairs(frame.wuberShapes) do
		if s.pill then s:Fit(s.tall, h, scaleStill(s)) else s:Fit(h, nil, scaleStill(s)) end -- (a pill is told its height: SetHeight)
	end
end
local function hostShown(frame)
	for _, s in ipairs(frame.wuberShapes) do s:Fit(s.pill and s.tall or nil, s.real, scaleStill(s)) end
end
function newShape(frame, radius, line, layer, sub, pill, tall, wide)
	local art = T.HasArt()
	local k, s
	if art then
		k = T.PixelScale(frame)
		local _, file = fileOf(line, wide, k)
		s = artParts(frame, line, layer, sub, file)
	else
		s = plainNine(frame, line and "rounded_edge" or "rounded", 14, 0.25, layer, sub)
	end
	setmetatable(s, Shape)
	s.reach, s.line, s.wide, s.tall, s.px = 0, line, wide, 0, 14
	allShapes[s] = true
	if pill then
		local p = s.parts
		s.pill, s.host = pill, frame
		pill.parts = { p.TL, p.M, p.TR, p.BL, p.BR }
	else
		askCorner(s, frame, radius)
	end
	if line and not art then -- (a line has no middle)
		s.parts.M:Hide()
		s.parts.M = nil
	end
	s:Fit(tall, nil, k)
	s.colour = "card"
	local all = frame.wuberShapes
	if all then all[#all + 1] = s
	else
		frame.wuberShapes = { s }
		Try(frame, "HookScript", "OnSizeChanged", hostSized)
		Try(frame, "HookScript", "OnShow", hostShown)
	end
	return s
end
end
function pillShapeOf(pill, h)
	local s = newShape(pill.frame, nil, false, pill.layer, pill.sub, pill, h)
	pill.art, pill.rect = s, not pill.capsule and s or nil
end

-- T.Edge(frame, colour, radius, layer, sub, wide) -> a thin line round frame, the corner cut to the pixel: that of the card or the pill
-- it lies on (radius as in T.Rounded). wide: 1 unit when left out. T.Wash(frame, colour, radius, layer, sub) -> the same as a fill.
-- Both take SetColor(c, alpha), Fade(top, low, alpha, lowAlpha), SetShown, SetAlpha.
-- Every line of the shared parts is one of these: a line from a picture that is stretched comes out thick, thin and grey.
local function laid(frame, colour, radius, layer, sub, line, wide)
	if not T.HasArt() then -- (until the restart that brings the new pictures)
		local old = T.Rounded(frame, colour, radius, layer, sub, nil, line and "line" or nil)
		if line then
			old.parts.M:Hide()
			old.parts.M = nil
		end
		old.Fade = function(e, top, _, alpha) e:SetColor(top, alpha) end
		return old
	end
	local s = newShape(frame, radius, line, layer or "BACKGROUND", sub or 0, nil, nil, wide)
	s.refit = function() s:Fit() end
	s:SetColor(colour or "line")
	local on = frame.wuberPill or frame.wuberSurface
	if on then
		on.rings = on.rings or {}
		on.rings[#on.rings + 1] = s
	end
	Mod.follow(s)
	return s
end
function T.Edge(frame, colour, radius, layer, sub, wide) return laid(frame, colour, radius, layer, sub, true, wide) end
function T.Wash(frame, colour, radius, layer, sub) return laid(frame, colour, radius, layer, sub, false) end

-- a line between two rows (a T.Line): a whole number of the player's pixels tall, or it is one thick here and two thick there
-- (again by itself when the window or its scale changes)
local hairs = setmetatable({}, { __mode = "k" })
function T.Hairline(t, frame)
	hairs[t] = frame or hairs[t]
	local k = T.PixelScale(hairs[t])
	local h = math.max(1, math.floor(k + 0.5)) / k
	if math.abs((tonumber(t:GetHeight()) or 0) - h) > 0.001 then t:SetHeight(h) end
	return t
end
-- T.Glyph(parent, name, size, colour, layer) -> one of the new small signs ("back", "next", "chev", "close", "play", "pause" ...: T.ART),
-- cut to the pixel; size is what is drawn. Until the new pictures are there it is the older picture of that name.
local glyphs = setmetatable({}, { __mode = "k" })
local function fitGlyph(t)
	local k = T.PixelScale(glyphs[t])
	local q, wide = T.SheetAt(t.wuberGlyph, t.wuberGlyphSize * k), T.ART.sheet
	t:SetTexCoord(q.x / wide, (q.x + q.w) / wide, q.y / wide, (q.y + q.h) / wide)
	t:SetSize(q.w / k, q.h / k)
end
function T.Glyph(parent, name, size, colour, layer)
	local t = T.Icon(parent, name, size, colour, layer)
	if T.HasArt() and T.ART[name] then
		glyphs[t], t.wuberGlyph, t.wuberGlyphSize = parent, name, size or 16
		t:SetTexture(T.MEDIA .. "v3\\glyph")
		fitGlyph(t)
	else
		t:SetSize((size or 16) * 1.5, (size or 16) * 1.5) -- (the older ones have air round them)
	end
	return t
end
-- the player's window or a scale changed: a corner of as many pixels as before is another size now
function refitAll()
	agreed.at = nil
	for t in pairs(glyphs) do pcall(fitGlyph, t) end
	for s in pairs(allShapes) do pcall(s.Fit, s, s.pill and s.tall or nil) end
	for t in pairs(hairs) do pcall(T.Hairline, t) end
end

-- T.Surface(frame, kind, layer, sub) -> s: draws frame as one of the look's card kinds (plain raised alert warn gold vig founder
-- sheet float): its fill, the thin line round it, its shadow. A change of look or theme paints it again by itself. A frame has one
-- surface: asked again, the same one takes the new kind (so a paint function may simply call this).
-- s.fill, s.edge, s.shadow (nil while the kind has none): SetColor, SetShown, SetAlpha. What a caller coloured or hid stays so
-- through every theme and look, until s:SetKind(kind) gives all three back to the look. s:SetShown(shown): the whole surface.
local surfaces = setmetatable({}, { __mode = "k" })
local Part = setmetatable({}, { __index = Shape })
Part.__index = Part
local function showPart(p)
	local on = not (p.off or p.idle or p.of.hidden)
	if on == p.drawn then return end
	p.drawn = on
	Slice.SetShown(p, on)
end
function Part:SetColor(c, alpha)
	local of = self.of
	-- (a caller that asked the look for this very colour gives the card nothing of its own: it goes on following the look)
	if type(c) == "table" and self == of.fill and c == T.Look(of.kind .. ".fill") and (alpha or 1) == T.Look(of.kind .. ".alpha") then
		self.own = nil
		return of:Paint()
	end
	self.own = true
	Shape.SetColor(self, c, alpha)
	if self == of.edge and self.idle then
		self.idle = nil
		showPart(self)
	end
end
function Part:Fade(...)
	self.own = true
	Shape.Fade(self, ...)
end
function Part:SetShown(shown)
	self.off = not shown
	showPart(self)
end
-- a line in the caller's colour, as strong at the foot as at the top, whatever the card's kind says
function Part:Even(c, alpha)
	self.even, self.low = true, nil
	self:SetColor(c, alpha)
end
local function partOf(s, slice)
	slice.of, slice.drawn = s, true
	return setmetatable(slice, Part)
end
-- The soft shadow of a floating card. The picture is one corner: 66 units outside the edge, 110 along it, for a box that size and up; a
-- smaller box gets it that much smaller. It falls a little: drawn whole a step lower, for the card hides what lies under it.
local SOFT = { out = 66, deep = 110, fall = 16, span = 176 }
local function fitShadow(self)
	local w, h = tonumber(Try(self.host, "GetWidth")) or 0, tonumber(Try(self.host, "GetHeight")) or 0
	if w <= 0 or h <= 0 or w == self.w and h == self.h then return end
	self.w, self.h = w, h
	local p, k = self.parts, math.min(1, math.min(w, h) / SOFT.deep)
	local out, fall, u, v = SOFT.out * k, SOFT.fall * k, math.min(SOFT.deep * k, w / 2), math.min(SOFT.deep * k, h / 2)
	local u1, v1 = math.min(0.999, (out + u) / (SOFT.span * k)), math.min(0.999, (out + v) / (SOFT.span * k))
	for i, at in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local t, right, low = p[CORNERS[i]], i % 2 == 0, i > 2
		t:SetSize(out + u, out + v)
		t:SetPoint(at, self.host, at, right and out or -out, (low and -out or out) - fall)
		t:SetTexCoord(right and u1 or 0, right and 0 or u1, low and v1 or 0, low and 0 or v1)
	end
	p.T:SetTexCoord(u1, u1, 0, v1) p.B:SetTexCoord(u1, u1, v1, 0)
	p.L:SetTexCoord(0, u1, v1, v1) p.R:SetTexCoord(u1, 0, v1, v1)
	p.M:SetTexCoord(u1, u1, v1, v1) -- (as dark as what is round it: without it a paler oblong shone through the middle of a tall glass card)
end
local function softShadow(frame, layer, sub)
	if not T.HasArt() then return plainNine(frame, "shadow", 26, 31 / 64, layer, sub, 10) end
	local s = plainNine(frame, "v3\\shadow", 26, 0.25, layer, sub)
	s.host, s.Fit = frame, fitShadow
	s:Fit()
	Try(frame, "HookScript", "OnSizeChanged", function() s:Fit() end)
	Try(frame, "HookScript", "OnShow", function() s:Fit() end)
	return s
end
local Surface = {}
Surface.__index = Surface
function Surface:Paint()
	local k, fill = self.kind, self.fill
	fill:Fit()
	local low = T.Look(k .. ".low")
	if fill.own then paintShape(fill)
	elseif low then Shape.Fade(fill, T.Look(k .. ".fill"), low, T.Look(k .. ".alpha"), T.Look(k .. ".alpha"))
	else Shape.SetColor(fill, T.Look(k .. ".fill"), T.Look(k .. ".alpha")) end
	showPart(fill)
	local border, e = T.Look(k .. ".border"), self.edge
	if not e then -- (in a look without a line too: it is there for the caller, and one the caller colours shows in every look)
		e = partOf(self, newShape(self.frame, k .. ".radius", true, self.layer, self.sub + 1))
		self.edge = e
	end
	e.asked, e.low, e.wide = k .. ".radius", not e.even and T.Look(k .. ".borderLow") or nil, T.Look(k .. ".borderWide")
	e:Fit()
	local foot = border and T.Look(k .. ".borderFoot")
	if e.own then paintShape(e)
	elseif foot then Shape.Fade(e, border, foot, T.Look(k .. ".borderAlpha"), e.low)
	else Shape.SetColor(e, border, T.Look(k .. ".borderAlpha")) end
	e.idle = not border and not e.own
	showPart(e)
	local dark, d = T.Look(k .. ".shadow") or 0, self.shadow
	if dark > 0 and not d then
		d = partOf(self, softShadow(self.frame, self.layer, math.max(-8, self.sub - 3)))
		self.shadow = d
	end
	if d then
		if d.own then Shape.SetColor(d, d.colour, d.alpha) else Shape.SetColor(d, d.Fit == fitShadow and T.Look("win.shadow") or "shadow", dark) end
		d.idle = dark <= 0
		showPart(d)
	end
end
function Surface:SetKind(kind)
	if not T.IsKind(kind) then
		W.Error("T.Surface", "no card kind is called " .. tostring(kind))
		kind = "plain"
	end
	local fill, edge, shadow = self.fill, self.edge, self.shadow
	fill.own, fill.off = nil, nil
	if edge then edge.own, edge.off, edge.even = nil, nil, nil end
	if shadow then shadow.own, shadow.off = nil, nil end
	self.kind, fill.asked, self.frame.wuberCorner = kind, kind .. ".radius", kind .. ".radius"
	self:Paint()
	refitRings(self)
end
function Surface:SetShown(shown)
	self.hidden = not shown
	self:Paint()
end
function T.Surface(frame, kind, layer, sub)
	local s = frame.wuberSurface
	if s then
		s.hidden = nil
	else
		s = setmetatable({ frame = frame, layer = layer or "BACKGROUND", sub = sub or -4 }, Surface)
		s.fill = partOf(s, newShape(frame, "plain.radius", false, s.layer, s.sub))
		surfaces[s], frame.wuberSurface = true, s
	end
	s:SetKind(kind or "plain")
	return s
end

-- the line round a card whose caller typed its colour. It is drawn when the card is first seen: a card built at login under
-- a closed window holds no pictures for it until then.
local function typedEdge(frame, colour)
	local e = setmetatable({ parts = {} }, Slice)
	e.colour = colour
	function e.SetColor(self, c, alpha)
		self.colour, self.alpha = c, alpha
		if self.line then self.line:SetColor(c, alpha) end
	end
	function e.SetShown(self, shown)
		self.hidden = not shown
		Slice.SetShown(self, shown)
	end
	function e.SetAlpha(self, a)
		self.seen = a
		Slice.SetAlpha(self, a)
	end
	local function make()
		if e.made then return end
		e.made = true
		e.line = T.Edge(frame, { T.RGB(e.colour, e.alpha) }, nil, "BACKGROUND", -3) -- (its own strength from the start: see Row:Wash)
		e.parts = e.line.parts
		e:SetColor(e.colour, e.alpha)
		if e.seen then Slice.SetAlpha(e, e.seen) end
		if e.hidden then Slice.SetShown(e, false) end
	end
	if Try(frame, "IsVisible") == true or type(frame.HookScript) ~= "function" then make() else frame:HookScript("OnShow", make) end
	return e
end

-- T.Card(parent, w, h, opts): one flat fill with rounded corners. (3.0.0) opts are obeyed:
--   kind = "gold"   one of the look's card kinds (T.Surface): colour, corner, line and shadow come from the look, and win over
--                   the typed values below. card.surface is the surface, card:SetKind(kind) changes it.
--   without a kind  colour ("card"), radius (T.CORNER.radius), border (a colour's name: a thin line; default none),
--                   shadow (true or its strength; default none)
--   solid           never see-through (T.Glass): a toast, a tip, a modal sheet
-- card.bg is the fill (card.bg:SetColor("line")). card.shadow (unless opts.shadow == false) and card.border (when opts.border
-- is given) are there for callers too; they draw nothing where none was asked for.
local allTyped -- the typed edges, for a new theme (below)
function T.Card(parent, w, h, opts)
	opts = opts or {}
	local f = CreateFrame("Frame", nil, parent)
	if w and h then f:SetSize(w, h) end
	if opts.kind then
		local s = T.Surface(f, opts.kind)
		f.surface, f.bg, f.border = s, s.fill, s.edge
		f.shadow = s.shadow or setmetatable({ parts = {} }, Slice)
		function f.SetKind(self, kind)
			s:SetKind(kind)
			self.border, self.shadow = s.edge, s.shadow or self.shadow
		end
		return f
	end
	local dark = opts.shadow == true and 0.6 or tonumber(opts.shadow)
	if dark then
		f.shadow = T.NineSlice(f, "shadow", 26, 31 / 64, "BACKGROUND", -7, 10)
		f.shadow:SetColor("shadow", dark)
	elseif opts.shadow ~= false then f.shadow = setmetatable({ parts = {} }, Slice) end
	f.bg = T.Rounded(f, opts.colour or "card", opts.radius, "BACKGROUND", -4)
	if opts.border then
		if type(opts.border) == "table" or T.C[opts.border] then
			f.border = typedEdge(f, opts.border)
			allTyped[f.border] = true
		else f.border = setmetatable({ parts = {} }, Slice) end -- (an old name that is no colour)
	end
	-- (2.9.1) Glass: the fill only (never the card's alpha, so its words stay whole); opts.solid = true for a toast, a
	-- tip or a modal sheet, which always stay solid
	if not opts.solid and type(T.Glass) == "function" then T.Glass(f.bg) end
	-- (2.9.0) a card given a fixed night colour (the tip card, toasts, the Drive page's "What you need") keeps it in a
	-- dark look; in a light look it takes the look's card colour, since its words follow the look (dark ink on a night
	-- fill was unreadable in Daylight)
	local col = opts.colour
	if type(col) == "table" and type(T.OnTheme) == "function" and (0.2126 * (col[1] or 0) + 0.7152 * (col[2] or 0) + 0.0722 * (col[3] or 0)) < 0.3 then
		local fixed = { col[1], col[2], col[3], col[4] or 1 }
		local function paint()
			if type(T.IsLight) == "function" and T.IsLight() then
				local r, g, b = T.RGB("card")
				f.bg:SetColor({ r, g, b, fixed[4] }, fixed[4])
			else
				f.bg:SetColor(fixed, fixed[4])
			end
		end
		paint()
		T.OnTheme(f, paint)
	end
	return f
end

-- exports (REFACTOR-MAP section 2)
Mod.hex, Mod.MISSING, Mod.method = hex, MISSING, method

---------------------------------------------------------------------------
-- Themes and live recolouring (appended here so earlier line numbers stay fixed)
---------------------------------------------------------------------------

T.C.well = hex("090913")
T.DEFAULT_THEME = "classic"
T.THEME_ORDER = { "classic", "daylight", "night", "fel", "ember", "contrast", "parchment", "ocean", "rose" }
T.THEMES = W.LWords(function() return {
	classic = {
		id = "classic", name = W.L["Classic"], desc = W.L["Night-sky violet and gold."],
		c = {
			black = hex("0B0B16"), nightTop = hex("141228"), panel = hex("181630"), card = hex("211E3B"),
			hover = hex("2A2748"), line = hex("333154"), raised = hex("2A2748"), well = hex("090913"),
			white = hex("F2EEFF"), ink = hex("1D1B31"), muted = hex("ABA5C9"),
			accent = hex("A974F5"), glow = hex("A974F5"), magenta = hex("A974F5"),
			teal = hex("33E0CC"), gold = hex("F9C53E"), goldLight = hex("FFD866"),
			goldPress = hex("E0AE2E"), goldDeep = hex("B1873F"), amber = hex("F9A23E"),
			off = hex("8B83AC"), offText = hex("8F89AD"), red = hex("FF5C7A"),
			shadow = hex("000000", 0.6),
		},
	},
	daylight = {
		id = "daylight", name = W.L["Daylight"], desc = W.L["Bright paper cards with dark ink."],
		c = {
			black = hex("EEF0F6"), nightTop = hex("F7F8FC"), panel = hex("E4E7F0"), card = hex("FFFFFF"),
			hover = hex("E9ECF5"), line = hex("C5CADB"), raised = hex("DDE1EE"), well = hex("F2F4FA"),
			white = hex("181A24"), ink = hex("FFFFFF"), muted = hex("4E5368"),
			accent = hex("6D3FD6"), glow = hex("6D3FD6"), magenta = hex("6D3FD6"),
			teal = hex("08685F"), gold = hex("8E5C00"), goldLight = hex("8C5B00"),
			goldPress = hex("734900"), goldDeep = hex("704800"), amber = hex("8F4C00"),
			off = hex("585D72"), offText = hex("5E6378"), red = hex("C41E3A"),
			shadow = hex("000000", 0.25),
		},
	},
	night = {
		id = "night", name = W.L["Night"], desc = W.L["Deep charcoal with cool ice-blue highlights."],
		c = {
			black = hex("07080C"), nightTop = hex("0E1118"), panel = hex("11141D"), card = hex("181C28"),
			hover = hex("222838"), line = hex("2C3347"), raised = hex("222838"), well = hex("0A0C12"),
			white = hex("EEF2FA"), ink = hex("0D1018"), muted = hex("9FAAC2"),
			accent = hex("66B2FF"), glow = hex("66B2FF"), magenta = hex("66B2FF"),
			teal = hex("33E0CC"), gold = hex("F5C242"), goldLight = hex("FFD66B"),
			goldPress = hex("D9A626"), goldDeep = hex("A8802C"), amber = hex("F59E3D"),
			off = hex("8591AA"), offText = hex("8C97B0"), red = hex("FF637D"),
			shadow = hex("000000", 0.7),
		},
	},
	fel = {
		id = "fel", name = W.L["Fel"], desc = W.L["Dark obsidian with Warlock fel-green highlights."],
		c = {
			black = hex("08110E"), nightTop = hex("0F1D17"), panel = hex("11201A"), card = hex("182B23"),
			hover = hex("21392F"), line = hex("2D4A3E"), raised = hex("21392F"), well = hex("09130F"),
			white = hex("EBF7F1"), ink = hex("0B1712"), muted = hex("9BC2B1"),
			accent = hex("3CE08E"), glow = hex("3CE08E"), magenta = hex("3CE08E"),
			teal = hex("45E6D8"), gold = hex("F9C53E"), goldLight = hex("FFD866"),
			goldPress = hex("E0AE2E"), goldDeep = hex("B1873F"), amber = hex("F9A23E"),
			off = hex("82A898"), offText = hex("89B0A0"), red = hex("FF6B7E"),
			shadow = hex("000000", 0.65),
		},
	},
	ember = {
		id = "ember", name = W.L["Ember"], desc = W.L["Warm charcoal-brown with copper and amber highlights."],
		c = {
			black = hex("120B08"), nightTop = hex("1E130E"), panel = hex("211611"), card = hex("2B1D17"),
			hover = hex("38261E"), line = hex("4D362B"), raised = hex("38261E"), well = hex("0E0806"),
			white = hex("FFF3EB"), ink = hex("1C100B"), muted = hex("D4B8A8"),
			accent = hex("F28C52"), glow = hex("F28C52"), magenta = hex("F28C52"),
			teal = hex("4CD9C4"), gold = hex("FFC94D"), goldLight = hex("FFDA7A"),
			goldPress = hex("E0A82E"), goldDeep = hex("B3822B"), amber = hex("FFA347"),
			off = hex("B59684"), offText = hex("BD9E8C"), red = hex("FF6B78"),
			shadow = hex("000000", 0.65),
		},
	},
	contrast = {
		id = "contrast", name = W.L["Contrast"], desc = W.L["Pure black surfaces with maximum-contrast text."],
		c = {
			black = hex("000000"), nightTop = hex("050508"), panel = hex("0A0A10"), card = hex("12121A"),
			hover = hex("1E1E2B"), line = hex("5A5A78"), raised = hex("1E1E2B"), well = hex("000000"),
			white = hex("FFFFFF"), ink = hex("000000"), muted = hex("D8D8EC"),
			accent = hex("7CE8FF"), glow = hex("7CE8FF"), magenta = hex("7CE8FF"),
			teal = hex("59FFE8"), gold = hex("FFE14D"), goldLight = hex("FFEB85"),
			goldPress = hex("E6C32E"), goldDeep = hex("B89B24"), amber = hex("FFB84D"),
			off = hex("A8A8C2"), offText = hex("B0B0CA"), red = hex("FF6E88"),
			shadow = hex("000000", 0.85),
		},
	},
	parchment = {
		id = "parchment", name = W.L["Parchment"], desc = W.L["Warm paper surfaces with rich brown ink."],
		c = {
			black = hex("F3E9D7"), nightTop = hex("FAF3E6"), panel = hex("EADCC5"), card = hex("FFF9EE"),
			hover = hex("EFE1C9"), line = hex("CDBB9E"), raised = hex("E5D4B8"), well = hex("F7EFE1"),
			white = hex("2E1E12"), ink = hex("FFF9EE"), muted = hex("5C4633"),
			accent = hex("7C4A1E"), glow = hex("7C4A1E"), magenta = hex("7C4A1E"),
			teal = hex("0D685E"), gold = hex("855400"), goldLight = hex("825200"),
			goldPress = hex("6B4200"), goldDeep = hex("694100"), amber = hex("8C4900"),
			off = hex("624C39"), offText = hex("624C39"), red = hex("B3242E"),
			shadow = hex("2E1E12", 0.22),
		},
	},
	ocean = {
		id = "ocean", name = W.L["Ocean"], desc = W.L["Deep blue-teal with crisp seafoam highlights."],
		c = {
			black = hex("06131A"), nightTop = hex("0B202B"), panel = hex("0D2430"), card = hex("133140"),
			hover = hex("1B4154"), line = hex("26556B"), raised = hex("1B4154"), well = hex("050F15"),
			white = hex("E8F7FA"), ink = hex("06131A"), muted = hex("9AC6D4"),
			accent = hex("38D9D9"), glow = hex("38D9D9"), magenta = hex("38D9D9"),
			teal = hex("5CEBD4"), gold = hex("F5C542"), goldLight = hex("FFD96E"),
			goldPress = hex("D9A826"), goldDeep = hex("A8822C"), amber = hex("FFA647"),
			off = hex("84B2C2"), offText = hex("8BB8C7"), red = hex("FF6B81"),
			shadow = hex("000000", 0.65),
		},
	},
	rose = {
		id = "rose", name = W.L["Rose"], desc = W.L["Soft pink paper with deep plum ink."],
		c = {
			black = hex("F7E8EE"), nightTop = hex("FDF3F7"), panel = hex("EFD9E2"), card = hex("FFF7FA"),
			hover = hex("F2DEE6"), line = hex("D6B6C4"), raised = hex("EAD1DC"), well = hex("FAF0F4"),
			white = hex("331528"), ink = hex("FFF7FA"), muted = hex("693B56"),
			accent = hex("9E2A6B"), glow = hex("9E2A6B"), magenta = hex("9E2A6B"),
			teal = hex("0A6B66"), gold = hex("8A5400"), goldLight = hex("875200"),
			goldPress = hex("704300"), goldDeep = hex("6E4200"), amber = hex("944800"),
			off = hex("6E405B"), offText = hex("6E405B"), red = hex("B81D45"),
			shadow = hex("331528", 0.22),
		},
	},
} end)
T.activeTheme = T.DEFAULT_THEME

local rgbLast = { token = nil, alpha = nil, r = nil, g = nil, b = nil, a = nil }
local function rgbMatches(r, g, b, a)
	if not rgbLast.token then return false end
	if math.abs((r or 0) - rgbLast.r) > 0.001 or math.abs((g or 0) - rgbLast.g) > 0.001 or math.abs((b or 0) - rgbLast.b) > 0.001 then
		return false
	end
	if a ~= nil and math.abs(a - rgbLast.a) > 0.001 then return false end
	return true
end

-- (2.9.0) the token (and alpha) the last T.RGB call answered, when r, g, b, a are its answer; else nil. Lets a widget
-- that stores a colour given to it (a pill's own label colour) store the name too, so a new look repaints it.
function T.LastToken(r, g, b, a)
	if rgbMatches(r, g, b, a) then return rgbLast.token, rgbLast.alpha end
	return nil
end

local origRGB = T.RGB
function T.RGB(c, alpha)
	local tok = type(c) == "string" and T.C[c] and c or nil
	local r, g, b, a = origRGB(c, alpha)
	if tok then
		rgbLast.token, rgbLast.alpha, rgbLast.r, rgbLast.g, rgbLast.b, rgbLast.a = tok, alpha, r, g, b, a
	else
		rgbLast.token = nil
	end
	return r, g, b, a
end

---------------------------------------------------------------------------
-- (3.0.0) Looks: how the parts are drawn. A theme is their colour, a look is their shape.
---------------------------------------------------------------------------

-- Colours named by what they say, beside the older names: for WORDS and small signs. Each starts from an older name's colour and
-- is made just as much brighter (darker in a light theme) as it takes to read on glass, so it has a table of its own; paintGlass
-- does that again after every change of theme, look or the colour-blind switch. A filled part (a dot, a bar, a button) takes the
-- older name or one of the look's fills. quiet: small secondary words. link: words that are a button by themselves.
local ROLES = {} -- role -> the older name
for from, roles in pairs({
	gold = { "fare", "owed", "founder" }, amber = { "vig", "danger1" }, red = { "danger2", "warn", "bad" },
	glow = { "good", "waiting", "link" }, accent = { "crossing" }, teal = { "coupon" }, muted = { "quiet" },
}) do
	local c = T.C[from]
	for _, role in ipairs(roles) do
		ROLES[role] = from
		T.C[role] = { c[1], c[2], c[3], 1 }
	end
end
-- the chart's four steps (T.RampRGB): worked out from the theme's card and accent, so again after every theme change
T.C.ramp1, T.C.ramp2, T.C.ramp3, T.C.ramp4 = { 0, 0, 0, 1 }, { 0, 0, 0, 1 }, { 0, 0, 0, 1 }, { 0, 0, 0, 1 }
local function paintRamp()
	for i = 1, 4 do
		local c = T.C["ramp" .. i]
		c[1], c[2], c[3] = T.RampRGB(i)
	end
end
paintRamp()

-- The values of a look. What is not named in a look of its own (BUILT below) is this. Kinds of value:
--   a colour      a name of T.C; { of = name, by = lighter } for a shade of one (T.Look works it out from the theme of that
--                 moment); or fixed numbers
--   .border       a colour, or false for none; .borderLow its strength at the foot (it catches the light at the top)
--   .alpha .borderAlpha .shadow .shade   strength, 0 (none) to 1
--   .radius .h gap. pad. frame corner    units; glass portal   percent
-- The colours that lie on glass are not here: paintGlass works them out for the theme and the look in force, from what the
-- look's surfaces are made of (MADE below).
-- Sizes and gaps are the same in all four looks: a look never moves a button.
local SHARED = {
	-- card kinds. plain: a row or card at rest; picked: the one that is chosen; raised: a step out of the page; alert: a danger to act
	-- on; warn: something to know first; gold: money; sheet: slides over the page inside the window; float: stands by itself (a pop-up,
	-- the tab strip); field: a box to type in; typing: the one box that has the keyboard.
	-- .text: the words that name the card (a warning's red head). Its other words are white, quiet or a role as everywhere.
	-- .low: the fill's colour at its foot (false: one colour all over). .borderFoot: the line's; .borderWide: its thickness in units
	["plain.radius"] = 14, ["plain.text"] = "white", ["plain.border"] = "white", ["plain.borderAlpha"] = 0.16, ["plain.borderLow"] = 0.05, ["plain.shadow"] = 0,
	["raised.radius"] = 14, ["raised.text"] = "white", ["raised.border"] = "white", ["raised.borderAlpha"] = 0.20, ["raised.borderLow"] = 0.06, ["raised.shadow"] = 0,
	["alert.radius"] = 14, ["alert.border"] = "red", ["alert.borderAlpha"] = 1, ["alert.borderLow"] = 0.7, ["alert.shadow"] = 0,
	["warn.radius"] = 14, ["warn.border"] = "red", ["warn.borderAlpha"] = 0.7, ["warn.borderLow"] = 0.35, ["warn.shadow"] = 0,
	["gold.radius"] = 14, ["gold.border"] = "gold", ["gold.borderAlpha"] = 0.8, ["gold.borderLow"] = 0.35, ["gold.shadow"] = 0,
	["vig.radius"] = 14, ["vig.border"] = "gold", ["vig.borderAlpha"] = 0.95, ["vig.borderLow"] = 0.6, ["vig.shadow"] = 0,
	["founder.radius"] = 14, ["founder.border"] = "gold", ["founder.borderAlpha"] = 0.45, ["founder.borderLow"] = 0.12, ["founder.shadow"] = 0,
	["picked.radius"] = 14, ["picked.text"] = "white", ["picked.border"] = "accent", ["picked.borderAlpha"] = 1, ["picked.borderLow"] = 1, ["picked.borderWide"] = 1.5, ["picked.shadow"] = 0,
	-- sheet.dim: over the page behind it
	["sheet.text"] = "white", ["sheet.borderAlpha"] = 0.4, ["sheet.borderLow"] = 0.12, ["sheet.borderFoot"] = "accent", ["sheet.shadow"] = 0,
	["float.radius"] = 20, ["float.text"] = "white", ["float.borderAlpha"] = 0.5, ["float.borderLow"] = 0.6, ["float.borderFoot"] = "accent", ["float.shadow"] = 0.6,
	["field.radius"] = 12, ["field.text"] = "white", ["field.border"] = "white", ["field.borderAlpha"] = 0.16, ["field.borderLow"] = 0.10, ["field.shadow"] = 0,
	["typing.radius"] = 12, ["typing.text"] = "white", ["typing.border"] = "accent", ["typing.borderAlpha"] = 1, ["typing.borderLow"] = 1, ["typing.borderWide"] = 1.5, ["typing.shadow"] = 0,

	-- the window: its frame, the light line on it, the island at the top. From paintGlass, each a colour with its strength:
	--   win.top win.low   the glass, from its upper to its lower end
	--   win.sheen         the shine, an ellipse from its middle near the top left corner (8% in), 84% of the glass wide, 32% high
	--   win.halo          the portal's light, round, nothing left 220 units from its middle; words stay 100 units from that
	--   text.shade        under the words, over everything that moves, wherever words can stand
	--   win.shadow        round the window, at the strength win.shade
	-- and win.living, how strong a living theme's layers are here (of their own .alpha), and win.radius, the outside corner
	["win.edge"] = { 7 / 255, 6 / 255, 13 / 255, 1 }, ["win.edgeLight"] = { 1, 1, 1, 0.85 }, ["win.grain"] = 0.022,
	-- the island is dark in every theme, so what stands on it has fixed colours too: island.text its words, island.tag the short
	-- word at its end (the theme's own words are dark in a light theme). island.fill comes from paintGlass
	["island.radius"] = 12,
	["island.text"] = { 242 / 255, 238 / 255, 1, 1 }, ["island.tag"] = { 249 / 255, 197 / 255, 62 / 255, 1 },

	-- buttons. pill.round: one up to this many units high is fully round, whatever its style's radius
	-- primary.shine: the light on its upper half and on its upper edge. primary.day...: the same bright gold in a light theme, with dark
	-- words (the theme's own gold is there the brown of a price that must read on white). DAYS below gives it to every main button
	["pill.round"] = 32,
	["primary.day"] = { 247 / 255, 191 / 255, 56 / 255 }, ["primary.dayHover"] = { 1, 206 / 255, 86 / 255 }, ["primary.dayPress"] = { 226 / 255, 170 / 255, 40 / 255 }, ["primary.dayText"] = { 0.15, 0.09, 0.02 },
	["primary.shine"] = 0.5, ["primary.fill"] = "gold", ["primary.hover"] = "goldLight", ["primary.press"] = "goldPress", ["primary.text"] = "ink", ["primary.radius"] = 12, ["primary.border"] = false,
	["dark.text"] = "white", ["dark.radius"] = 12, ["dark.border"] = { of = "accent", alpha = 0.22 },
	["ghost.text"] = "link", ["ghost.radius"] = 12, ["ghost.border"] = false,
	["danger.radius"] = 12, ["danger.border"] = { of = "red", alpha = 0.45 },
	["violet.fill"] = "accent", ["violet.hover"] = { of = "accent", by = 0.04 }, ["violet.press"] = { of = "accent", by = -0.03 }, ["violet.text"] = "ink", ["violet.radius"] = 12, ["violet.border"] = false,
	["off.text"] = "quiet",
	-- the line between two rows of a card
	["hair.line"] = { of = "accent", alpha = 0.22 },
	["tabbar.line"] = { of = "accent", alpha = 0.22 },

	-- the world map: a flight's line, a crossing's (boat, zeppelin), the way of your ride, the ring round a pin, a bounty's coin.
	-- map.here map.other map.unknown (paintGlass): what the picture of the land is multiplied with where you look, elsewhere, and
	-- where nothing is known
	["map.flight"] = { of = "accent", alpha = 0.45 }, ["map.crossing"] = { of = "accent", alpha = 0.85 }, ["map.route"] = "accent",
	["map.ring"] = "accent", ["map.coin"] = { 0.8, 0.82, 0.88, 1 },

	-- sizes. row.h: a row with one line (words make it taller)
	["gap.small"] = 4, ["gap.usual"] = 8, ["gap.big"] = 12, ["pad.page"] = 18, ["pad.card"] = 12,
	["row.h"] = 44, ["main.h"] = 46, ["pill.h"] = 44,
}
local KINDS = { plain = true, picked = true, field = true, typing = true, raised = true, alert = true, warn = true, gold = true, vig = true, founder = true, sheet = true, float = true }
for kind in pairs(KINDS) do
	for name, usual in pairs({ low = false, borderFoot = false, borderWide = 1 }) do
		if SHARED[kind .. "." .. name] == nil then SHARED[kind .. "." .. name] = usual end
	end
end
function T.IsKind(kind) return KINDS[kind] == true end

-- What a player may change, and to what. glass: how much of the world shows through the window (its top is lower where a theme's
-- words would stop reading, T.LookRange); frame: its thickness; corner: of the glass inside the frame; portal: the light the
-- portal throws on the glass; island: always, only while a ride runs, or off; clock: the line with the time; places: how "Where
-- to?" shows them.
local CHANGE = {
	glass = { from = 0, to = 35, step = 1 }, portal = { from = 0, to = 100, step = 5 },
	frame = { stops = { 0, 3, 5, 7, 9 } }, corner = { stops = { 6, 12, 18, 26, 34, 36, 44 } },
	island = { words = { always = true, ride = true, off = true } }, places = { words = { list = true, cards = true } },
	clock = { switch = true },
}
-- The four built-in looks, id -> values; what is not named here is SHARED's. Then the player's own (their base's values under
-- their own changes). Never write into one: T.SetLookValue. What is worked out from the theme and the look together (win.radius,
-- sheet.radius, every colour on glass) is in none of them: only T.Look has it, for the look that is on.
--   mix    the picked one: a thin frame, clear glass, cards of tinted glass with a lit edge, softly rounded
--   phone  a solid device: a thick frame, a dark (or paper) screen, solid cards and a solid tab strip, flat buttons, no glow
--   glass  a pane and nothing else: no frame, frosted cards with a bright edge, everything very round, a see-through island
--   slab   one flat piece: no frame, no lines round the cards, small corners; only what is chosen or dangerous has an edge
-- Two more tables lie in each, under keys that are no names (T.Look never answers them): MADE, what its surfaces are made of, and
-- DAYS, the values it has instead in a light theme (none: only the main button's).
T.LOOK_ORDER = { "mix", "phone", "glass", "slab" }
T.DEFAULT_LOOK = "mix"
local MADE, DAYS = {}, {}
-- MADE is a text, one recipe a line (as tables they would hold thirty KB from the login on; read when a look is painted):
--   name   from toward 22 toward 16 @45 > foot | the same in a light theme
-- the colour "from", 22 percent of the way to the next one, then 16 to the one after; @ how solid, in percent (none: wholly).
-- > the colour at the foot. | the recipe in a light theme (none: the same). The names are paintGlass's: high low (the glass's own
-- upper and lower colour), base (between them), card raised panel well (the theme's), paper night black (fixed), and any colour
-- of T.C. What a look does not name is made as in The Mix. No surface is ever brighter (in a light theme darker) than words allow.
-- win: the window. top low: its glass; sheen, shade: how strong the shine and the shadow round it are
-- sheet, float: what lies over the page or stands by itself. track: what a slider, a bar, a switch or a set of choices runs in
-- (track.solid may lie on a map: little shows through)
local MIX = [[
win.top      high accent 10 | high
win.low      low
win.sheen    white @16
win.shade    black @60
plain        base white 22 accent 16 @45 | high accent 6 @48
raised       base white 22 accent 22 @70 | raised @55
picked       base accent 50 @55 | high accent 30 @55
field        night @42 | high accent 4 black 5 @70
alert        base red 22 @90 | high red 13 @90
warn         base red 14 @70 | high red 8 @70
gold         base gold 20 @70 | high gold 12 @70
vig          base gold 14 @90 | high gold 8 @90
founder      base gold 7 @60 | high gold 4 @60
sheet        high accent 16 @98.5 > low high 25 | high accent 4 @98.5 > low
float        high accent 16 @96 > low high 25 | high accent 4 @96 > low
dark.fill    base accent 30 @50 | high accent 18 @50
dark.hover   base accent 42 @60 | high accent 25 @60
dark.press   base accent 52 @70 | high accent 31 @70
ghost.hover  base glow 18 @50 | high glow 11 @50
ghost.press  base glow 28 @60 | high glow 17 @60
danger.fill  base red 8 @75 | high red 5 @75
danger.hover base red 16 @82 | high red 10 @82
danger.press base red 24 @90 | high red 14 @90
off.fill     base white 14 @60 | high white 10 @60
track.fill   base white 34 @45 | high black 18 @60
track.solid  base white 10 @92 | high white 7 @92
tabbar.fill  night @25 | high accent 8 @50
tabbar.pick  base accent 45 @60 | high accent 27 @60
island.fill  black]]
local recipes
do
	local read = setmetatable({}, { __mode = "v" }) -- text -> name -> { from, toward, how far, ..., a =, low = the foot, day = } (let go when memory is wanted)
	local function recipe(text)
		local up, foot = text:match("^(.-)>(.*)$")
		local r = { a = 1, low = foot and recipe(foot) }
		for word in (up or text):gmatch("%S+") do
			if word:sub(1, 1) == "@" then r.a = tonumber(word:sub(2)) / 100
			else r[#r + 1] = tonumber(word) and tonumber(word) / 100 or word end
		end
		return r
	end
	function recipes(text)
		local all = read[text]
		if all then return all end
		all = {}
		for line in text:gmatch("[^\n]+") do
			local name, usual, day = line:match("^%s*(%S+)([^|]*)|?(.*)$")
			if name then
				all[name] = recipe(usual)
				all[name].day = day ~= "" and recipe(day) or nil
			end
		end
		if text ~= MIX then setmetatable(all, { __index = recipes(MIX) }) end
		read[text] = all
		return all
	end
end
local BUILT = {
	mix = { glass = 22, frame = 5, corner = 34, portal = 75, island = "always", clock = true, places = "list", [MADE] = MIX },
	phone = { glass = 0, frame = 9, corner = 36, portal = 0, island = "always", clock = true, places = "cards",
		["win.grain"] = 0, ["pill.round"] = 0,
		["plain.radius"] = 10, ["raised.radius"] = 10, ["alert.radius"] = 10, ["warn.radius"] = 10, ["gold.radius"] = 10, ["vig.radius"] = 10,
		["founder.radius"] = 10, ["picked.radius"] = 10, ["field.radius"] = 10, ["typing.radius"] = 10, ["float.radius"] = 24,
		["primary.radius"] = 10, ["dark.radius"] = 10, ["ghost.radius"] = 10, ["danger.radius"] = 10, ["violet.radius"] = 10,
		["plain.borderAlpha"] = 0.09, ["plain.borderLow"] = 0.09, ["raised.borderAlpha"] = 0.12, ["raised.borderLow"] = 0.12,
		["alert.borderLow"] = 1, ["warn.borderLow"] = 0.7, ["gold.borderAlpha"] = 0.6, ["gold.borderLow"] = 0.6, ["vig.borderLow"] = 0.95, ["founder.borderAlpha"] = 0.35, ["founder.borderLow"] = 0.35,
		["field.borderAlpha"] = 0.12, ["field.borderLow"] = 0.12, ["sheet.borderAlpha"] = 0.12, ["sheet.borderLow"] = 0.12, ["sheet.borderFoot"] = false,
		-- (a card that stands by itself has the device's own dark frame)
		["float.border"] = { 7 / 255, 6 / 255, 13 / 255, 1 }, ["float.borderAlpha"] = 1, ["float.borderLow"] = 1, ["float.borderFoot"] = false, ["float.borderWide"] = 3, ["float.shadow"] = 0.7,
		["primary.shine"] = 0, ["dark.border"] = false, ["danger.border"] = false,
		["hair.line"] = { of = "white", alpha = 0.10 }, ["tabbar.line"] = { of = "white", alpha = 0.10 },
		[DAYS] = { ["plain.borderAlpha"] = 0.12, ["plain.borderLow"] = 0.12, ["field.borderAlpha"] = 0.22, ["field.borderLow"] = 0.22 },
		[MADE] = [[
win.top      low high 45 | low panel 70
win.low      low | panel
win.sheen    white @5
win.shade    black @70
plain        card
raised       raised | card accent 5
picked       card accent 34 | card accent 20
field        well | card
alert        card red 24 | card red 13
warn         card red 13 | card red 7
gold         card gold 18 | card gold 12
vig          card gold 13 | card gold 8
founder      card gold 6 | card gold 4
sheet        card
float        card
dark.fill    raised white 8 | card accent 16
dark.hover   raised white 16 | card accent 24
dark.press   raised accent 30 | card accent 30
ghost.hover  raised | card accent 10
ghost.press  raised accent 16 | card accent 16
danger.fill  card red 16 | card red 8
danger.hover card red 22 | card red 12
danger.press card red 28 | card red 16
off.fill     card white 6 | panel card 50
track.fill   raised white 8 | panel black 10
track.solid  well | panel card 50
tabbar.fill  panel | card
tabbar.pick  raised accent 10 | card accent 16]] },
	glass = { glass = 30, frame = 0, corner = 26, portal = 25, island = "ride", clock = true, places = "cards",
		["win.edgeLight"] = { 1, 1, 1, 1 }, ["win.grain"] = 0.030, ["pill.round"] = 60,
		["plain.radius"] = 20, ["raised.radius"] = 20, ["alert.radius"] = 20, ["warn.radius"] = 20, ["gold.radius"] = 20, ["vig.radius"] = 20,
		["founder.radius"] = 20, ["picked.radius"] = 20, ["field.radius"] = 20, ["typing.radius"] = 20, ["float.radius"] = 26,
		["primary.radius"] = 23, ["dark.radius"] = 23, ["ghost.radius"] = 23, ["danger.radius"] = 23, ["violet.radius"] = 23,
		["plain.borderAlpha"] = 0.42, ["plain.borderLow"] = 0.12, ["raised.borderAlpha"] = 0.55, ["raised.borderLow"] = 0.16,
		["alert.borderLow"] = 0.45, ["warn.borderAlpha"] = 0.95, ["warn.borderLow"] = 0.5, ["gold.borderAlpha"] = 1, ["gold.borderLow"] = 0.5, ["founder.borderAlpha"] = 0.7, ["founder.borderLow"] = 0.25,
		["picked.border"] = { of = "accent", by = 0.12 }, ["picked.borderWide"] = 1, ["typing.borderWide"] = 1, ["field.borderAlpha"] = 0.34, ["field.borderLow"] = 0.12,
		["sheet.borderAlpha"] = 0.70, ["sheet.borderLow"] = 0.30, ["float.borderAlpha"] = 0.75, ["float.borderLow"] = 0.45, ["float.shadow"] = 0.45,
		["primary.shine"] = 0.9, ["dark.border"] = { of = "white", alpha = 0.30 }, ["danger.border"] = { of = "red", alpha = 0.70 },
		["hair.line"] = { of = "white", alpha = 0.16 }, ["tabbar.line"] = { of = "white", alpha = 0.26 },
		-- (white glass has no brighter edge than itself: there the edge is a thin violet one)
		[DAYS] = { ["plain.border"] = "accent", ["plain.borderAlpha"] = 0.30, ["plain.borderLow"] = 0.12, ["raised.border"] = "accent", ["raised.borderAlpha"] = 0.40, ["raised.borderLow"] = 0.16,
			["field.border"] = "accent", ["field.borderAlpha"] = 0.30, ["dark.border"] = { of = "accent", alpha = 0.35 },
			["hair.line"] = { of = "accent", alpha = 0.20 }, ["tabbar.line"] = { of = "accent", alpha = 0.22 } },
		[MADE] = [[
win.shade    black @45
plain        base white 32 accent 14 @55 | paper @62
raised       base white 40 accent 12 @72 | paper accent 6 @75
picked       base white 10 accent 62 @60 | paper accent 26 @70
field        base white 30 accent 12 @45 | paper @72
alert        base red 36 @72 | paper red 22 @74
warn         base red 26 @50 | paper red 10 @62
gold         base gold 30 @50 | paper gold 14 @62
vig          base gold 26 @66 | paper gold 14 @75
founder      base gold 14 white 10 @50 | paper gold 8 @66
sheet        high accent 22 @95 > low high 45 | paper @95 > high
float        high accent 22 @84 > low high 45 | paper @88 > high
dark.fill    base white 34 @50 | paper @66
dark.hover   base white 46 @60 | paper @85
dark.press   base white 30 accent 40 @70 | paper accent 16 @85
ghost.hover  base white 30 @45 | paper @66
ghost.press  base white 24 glow 24 @60 | paper glow 12 @75
danger.fill  base red 20 @50 | paper red 6 @66
danger.hover base red 30 @62 | paper red 12 @75
danger.press base red 40 @75 | paper red 18 @85
off.fill     base white 20 @40 | paper @40
track.fill   base white 46 @50 | high black 10 accent 10 @55
tabbar.fill  base white 20 accent 16 @34 | paper @60
tabbar.pick  base white 42 accent 20 @70 | paper accent 12 @85
island.fill  night @72]] },
	slab = { glass = 3, frame = 0, corner = 18, portal = 60, island = "off", clock = false, places = "list",
		["win.edgeLight"] = { 1, 1, 1, 0.42 }, ["win.grain"] = 0, ["island.radius"] = 6, ["pill.round"] = 0,
		["plain.radius"] = 6, ["raised.radius"] = 6, ["alert.radius"] = 6, ["warn.radius"] = 6, ["gold.radius"] = 6, ["vig.radius"] = 6,
		["founder.radius"] = 6, ["picked.radius"] = 6, ["field.radius"] = 6, ["typing.radius"] = 6, ["float.radius"] = 12,
		["primary.radius"] = 6, ["dark.radius"] = 6, ["ghost.radius"] = 6, ["danger.radius"] = 6, ["violet.radius"] = 6,
		["plain.border"] = false, ["raised.border"] = false, ["warn.border"] = false, ["gold.border"] = false, ["founder.border"] = false, ["field.border"] = false,
		["alert.borderLow"] = 1, ["vig.borderLow"] = 0.95, ["picked.borderWide"] = 2, ["typing.borderWide"] = 2,
		["sheet.borderAlpha"] = 0.22, ["sheet.borderLow"] = 0.22, ["sheet.borderFoot"] = false, ["float.borderAlpha"] = 0.26, ["float.borderLow"] = 0.26, ["float.borderFoot"] = false,
		["primary.shine"] = 0.2, ["dark.border"] = false, ["danger.border"] = false,
		["hair.line"] = { of = "accent", alpha = 0.18 }, ["tabbar.line"] = { of = "accent", alpha = 0.18 },
		[MADE] = [[
win.sheen    white @10
win.shade    black @50
plain        base accent 27 @68 | high accent 14 @85
raised       base accent 36 @88 | high accent 18 @90
picked       base accent 30 @85 | high accent 20 @90
field        night @60 | high accent 5 black 5 @90
alert        base red 34 | high red 18
warn         base red 26 | high red 13
gold         base gold 26 | high gold 18
vig          base gold 18 | high gold 12
founder      base gold 12 | high gold 8
sheet        base accent 8 | high
float        base accent 8 | high
dark.fill    base accent 36 @90 | high accent 20 @90
dark.hover   base accent 44 @95 | high accent 26 @95
dark.press   base accent 52 | high accent 32
danger.fill  base red 18 | high red 10
danger.hover base red 24 | high red 14
danger.press base red 30 | high red 18
off.fill     base white 10 @90 | high white 10 @90
track.fill   base accent 34 @75 | high accent 22 @85
track.solid  base accent 14 | high accent 10
tabbar.fill  low @0 | paper @0
tabbar.pick  base accent 42 @80 | high accent 20 @85
island.fill  night accentDeep 50]] },
}
T.LOOKS = {}
do
	-- the main button is one gold everywhere: also on a card that opens before the window ever did
	local day = {}
	for part, bright in pairs({ fill = "day", hover = "dayHover", press = "dayPress", text = "dayText" }) do day["primary." .. part] = SHARED["primary." .. bright] end
	for id, v in pairs(BUILT) do
		v[DAYS] = setmetatable(v[DAYS] or {}, { __index = day })
		T.LOOKS[id] = setmetatable(v, { __index = SHARED })
	end
end
local lookNow = T.DEFAULT_LOOK -- the look in force

-- a shade's numbers under the theme of this moment, written into its own table (no garbage: buttons ask at every repaint)
local function shadeNow(v)
	local c, by = T.C[v.of], v.by or 0
	for i = 1, 3 do v[i] = math.max(0, math.min(1, c[i] + by)) end
	v[4] = v.alpha or c[4] or 1
	return v
end

-- Readable glass. The world shows through the window, so for the theme and the look in force this works out the worst colour that
-- can ever lie behind a word (pure snow behind light words, pure night behind dark ones, with the shine at the top, the portal's
-- light and the brightest spot of all three moving layers of a living theme on it, and a card on that). Then, as little as it
-- takes: the quiet words get brighter, gold leans to white by a third at most, a soft shade in the glass's own colour
-- ("text.shade") goes under the words, above everything that moves, and the coloured words get brighter too. Every card and
-- button colour is one no brighter than that worst place, so whatever reads there reads on all of them.
local WORKED = {} -- name -> colour or number, rewritten in place
local glassTop = 35 -- the most glass this theme can take
local NEED = 4.7 -- 4.5 to 1 is the rule; the rest is room for rounding
local SHADE_TOP = 0.52 -- a thicker shade than this would hide the moving colours: the slider stops there
local function linear(v)
	v = math.max(0, math.min(1, v))
	return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
end
local function shine(c) return 0.2126 * linear(c[1]) + 0.7152 * linear(c[2]) + 0.0722 * linear(c[3]) end
-- how well one colour reads on another, 1 to 21 (4.5 is the rule for words); colours as T.RGB takes them, without see-through
function T.Contrast(a, b)
	a, b = shine(type(a) == "string" and T.C[a] or a), shine(type(b) == "string" and T.C[b] or b)
	if a < b then a, b = b, a end
	return (a + 0.05) / (b + 0.05)
end
local function toward(a, b, k) return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k } end
local function put(name, c, alpha)
	local t = WORKED[name]
	if not t then
		t = {}
		WORKED[name] = t
	end
	t[1], t[2], t[3], t[4] = c[1], c[2], c[3], alpha or 1
end
-- a colour made readable on back: brighter first in its own hue and then paler, in a light theme darker. most: how far (1: all the way),
-- but on until it has this contrast (least)
local function readable(c, back, light, most, least)
	if T.Contrast(c, back) >= NEED then return { c[1], c[2], c[3] } end
	local best = math.max(c[1], c[2], c[3], 0.01)
	local full = light and c or { c[1] / best, c[2] / best, c[3] / best }
	local out
	for i = 0, 20 do
		local k = i / 20
		if k > (most or 1) + 0.001 and T.Contrast(out, back) >= (least or 0) then break end
		out = toward(full, light and { 0, 0, 0 } or { 1, 1, 1 }, k)
		if T.Contrast(out, back) >= NEED then break end
	end
	return out
end
-- where words can stand in a window (from its top left, of 360 x 640). The portal's light fades out from its middle at 180, 160;
-- a page with a portal keeps its words 100 units and more away from that.
local SPOTS = { { 29, 4 }, { 29, 21 }, { 104, 57 }, { 180, 57 }, { 29, 100 }, { 80, 160 }, { 180, 260 }, { 180, 360 }, { 29, 480 }, { 180, 620 } }

local function quietWords() -- (the older pages' "muted" on glass)
	local m, q = T.C.muted, T.C.quiet
	m[1], m[2], m[3] = q[1], q[2], q[3]
end
local function paintGlass()
	local C, look = T.C, T.LOOKS[lookNow] or T.LOOKS[T.DEFAULT_LOOK]
	local light, sk = T.IsLight(), T.IsLiving() and T.Skins.Get(T.activeTheme) or nil
	local white, black = { 1, 1, 1 }, { 0, 0, 0 }
	local made = recipes(look[MADE])
	-- the glass's own colours: the violet of the night (or the theme's card, where that is richer), darker at the foot
	local low = C.black
	local high = (sk or T.activeTheme == T.DEFAULT_THEME) and C.nightTop or C.card
	local own = { high = high, low = low, base = light and high or toward(low, high, 0.6), paper = white, black = black,
		night = { 8 / 255, 5 / 255, 22 / 255 }, accentDeep = toward(black, C.accent, 0.30) }
	local function from(name) return own[name] or C[name] end
	-- a recipe's colour, how solid it is, and the recipe (MADE)
	local function mixed(r)
		if light and r.day then r = r.day end
		local c = from(r[1])
		for i = 2, #r, 2 do c = toward(c, from(r[i]), r[i + 1]) end
		return { c[1], c[2], c[3] }, r.a, r
	end
	local top, foot = mixed(made["win.top"]), mixed(made["win.low"])
	local _, sheen = mixed(made["win.sheen"])
	local _, thrown = mixed(made["win.shade"])
	local shade = light and toward(high, white, 0.5) or toward(toward(low, C.accent, 0.05), high, 0.35)
	local gleam = { 230 / 255, 215 / 255, 1 }
	local gleamA, haloA, living = light and 0 or sheen, 0.30 * (0.80 + 0.27 * look.portal / 100), light and 0.80 or 0.85
	local layers = {}
	for i, l in ipairs(sk and type(sk.materialLayers) == "table" and sk.materialLayers or {}) do
		local at = T.ART.layer[T.activeTheme .. "_" .. i]
		local s = at and at.spot or { 1, 1, 1, 0.6 }
		layers[#layers + 1] = { s, s[4] * (tonumber(l.alpha) or 1) * living }
	end
	local function worse(a, b) return light and shine(a) < shine(b) or not light and shine(a) > shine(b) end
	-- the worst of the glass at this much see-through, without a shade
	local function behind(glass)
		local op, worst = 1 - glass / 100, nil
		local topA, lowA = math.min(1, light and op + 0.04 or op), math.min(1, light and op + 0.08 or op + 0.05)
		for _, at in ipairs(SPOTS) do
			local x, y = at[1], at[2]
			local f = y / 640
			local c = toward(light and black or white, toward(top, foot, f), topA + (lowA - topA) * f)
			local d = (((x - 29) / 302) ^ 2 + (y / 206) ^ 2) ^ 0.5
			if gleamA > 0 and d < 1 then c = toward(c, gleam, gleamA * (1 - d)) end
			for _, l in ipairs(layers) do
				local n = toward(c, l[1], l[2])
				if worse(n, c) then c = n end
			end
			d = ((x - 180) ^ 2 + (y - 160) ^ 2) ^ 0.5 / 220
			if d < 1 then
				local n = toward(c, C.accent, haloA * (1 - d))
				if worse(n, c) then c = n end
			end
			if not worst or worse(c, worst) then worst = c end
		end
		return worst, topA, lowA
	end
	local palest = toward(C.white, C.muted, light and 1 or 0.15)
	-- do the quiet words and gold read on this? And the thinnest shade with which they do on the glass. (No card makes it worse: it
	-- is never brighter than the glass's worst place, in a light theme never darker.)
	local function reads(on) return T.Contrast(palest, on) >= NEED and T.Contrast(readable(C.gold, on, light, 0.30), on) >= NEED end
	local function shadeFor(glass)
		if reads(glass) then return 0 end
		local a, b = 0, 1
		for _ = 1, 9 do
			local m = (a + b) / 2
			if reads(toward(glass, shade, m)) then b = m else a = m end
		end
		return b
	end
	-- the slider's end: the most glass whose shade is not too thick
	glassTop = CHANGE.glass.to
	if shadeFor((behind(glassTop))) > SHADE_TOP then
		local a, b = 0, glassTop
		while b - a > 1 do
			local m = math.floor((a + b) / 2)
			if shadeFor((behind(m))) > SHADE_TOP then b = m else a = m end
		end
		glassTop = a
	end
	local glass = math.min(look.glass, glassTop)
	local bare, topA, lowA = behind(glass)
	local shadeA = shadeFor(bare)
	local on = toward(bare, shade, shadeA)
	-- a solid card hides the glass, so it may be brighter than the glass is, as far as words read on it
	local calmer = light and white or low
	for _, kind in ipairs({ "plain", "raised" }) do
		local c, a = mixed(made[kind])
		if a >= 1 then
			for _ = 1, 20 do
				if reads(c) then break end
				c = toward(c, calmer, 0.08)
			end
			if worse(c, on) then on = c end
		end
	end
	-- (on: the worst place a word can stand)

	-- the words
	local k = light and 0.8 or 0.55
	while k > 0 and T.Contrast(toward(C.white, C.muted, k), on) < NEED do k = k - 0.05 end
	local RED_LEAST = 3.06 -- (3 and room for rounding) a warning at the one brightest place of the glass over a white world
	for role, was in pairs(ROLES) do
		-- (an accent word may stand on the accent's own tint: a driver's letter on its disc. A warning on dark glass stays red: it
		-- pales by a third at most, as long as it keeps RED_LEAST at the worst place)
		local red = was == "red" and not light
		local c = role == "quiet" and toward(C.white, C.muted, math.max(0, k))
			or readable(C[was], was == "accent" and toward(on, C.accent, 0.18) or on, light, red and 0.35 or nil, red and RED_LEAST or nil)
		local t = C[role]
		t[1], t[2], t[3], t[4] = c[1], c[2], c[3], 1
	end
	if T.glassWindow then quietWords() end

	-- the window
	put("win.top", top, topA) put("win.low", foot, lowA)
	put("win.sheen", gleam, gleamA) put("win.halo", C.accent, haloA)
	put("win.shadow", light and { 40 / 255, 30 / 255, 80 / 255 } or { 4 / 255, 2 / 255, 16 / 255 })
	WORKED["win.shade"], WORKED["win.living"] = thrown * (light and 0.7 or 1), living
	WORKED["win.radius"], WORKED["sheet.radius"] = look.corner + look.frame, look.corner
	put("text.shade", shade, shadeA)

	-- a surface, as pale as words allow: every word that reads at the worst place (strong: only the full-strength words) reads on
	-- it too. Too bright a one goes toward the glass's own dark (in a light theme toward white) and keeps its see-through. Gives
	-- back what then lies behind its words.
	local ink = shine(C.white) + 0.05
	local limits = { [false] = shine(on), [true] = light and ink * NEED - 0.05 or ink / NEED - 0.05 }
	local function surface(name, strong)
		local c, a, r = mixed(made[name])
		local limit, out = limits[strong == true], nil
		for _ = 1, 60 do
			out = toward(on, c, a)
			-- (the colour itself too: on top of another card there is more of it)
			if light and math.min(shine(out), shine(c)) >= limit or not light and math.max(shine(out), shine(c)) <= limit then break end
			c = toward(c, calmer, 0.05)
		end
		if KINDS[name] then
			put(name .. ".fill", c)
			WORKED[name .. ".alpha"] = a
			if r.low then put(name .. ".low", (mixed(r.low))) else WORKED[name .. ".low"] = false end
		else put(name, c, a) end
		return out
	end
	-- a card in a colour, and that colour for the words that name it: they need to read on this card only, so they keep more of it
	local function coloured(kind, words) put(kind .. ".text", readable(words, surface(kind), light)) end
	surface("plain") surface("raised") surface("picked") surface("field")
	WORKED["typing.fill"], WORKED["typing.alpha"], WORKED["typing.low"] = WORKED["field.fill"], WORKED["field.alpha"], WORKED["field.low"]
	coloured("alert", C.red) coloured("warn", C.red) coloured("gold", C.gold) coloured("vig", C.goldLight) coloured("founder", C.gold)
	surface("sheet") surface("float")
	put("sheet.dim", { 4 / 255, 2 / 255, 16 / 255 }, light and 0.5 or 1) -- (at half its strength: T.Sheet)
	put("sheet.border", light and C.accent or white)
	if look["float.border"] == nil then put("float.border", light and C.accent or white) else WORKED["float.border"] = nil end -- (or the look's own)
	-- the buttons that let the glass through
	for _, name in ipairs({ "off.fill", "track.solid", "ghost.hover", "ghost.press", "tabbar.fill" }) do surface(name) end
	for _, name in ipairs({ "dark.fill", "dark.hover", "dark.press", "tabbar.pick", "track.fill" }) do surface(name, true) end
	local dangerOn
	for _, name in ipairs({ "danger.fill", "danger.hover", "danger.press" }) do
		local c = surface(name)
		if not dangerOn or worse(c, dangerOn) then dangerOn = c end
	end
	put("danger.text", readable(C.red, dangerOn, light))
	put("off.solid", toward(own.base, C.white, 0.04)) -- (on the older pages, until the window is glass)
	put("ghost.fill", C.glow, 0)
	local isle, isleA = mixed(made["island.fill"])
	put("island.fill", isle, isleA)
	-- the land of the world map: the theme's violet (or red, or green), bleached; on a light page it is a light picture
	local land = toward(C.accent, white, light and 0.85 or 0.45)
	for name, k in pairs({ here = light and 1 or 0.80, other = light and 0.92 or 0.62, unknown = light and 0.80 or 0.48 }) do
		put("map." .. name, { land[1] * k, land[2] * k, land[3] * k })
	end
end

-- T.Look(name) -> the value in force, the player's own change first. A colour comes as something T.RGB and every SetColor take: a
-- name where it can (painted again with a new theme by itself), else a table of numbers. Those are the theme's of this moment: ask
-- again at each paint (T.OnTheme, which a change of look calls too), never keep them. A name no look has: nil and a Wuber error,
-- so it fails a test, and in the game the page round it is still drawn.
function T.Look(name)
	if not WORKED["text.shade"] then paintGlass() end -- (asked before the login)
	local v = WORKED[name]
	if v == nil then
		local look = T.LOOKS[lookNow] or T.LOOKS[T.DEFAULT_LOOK]
		v = look[DAYS][name]
		if v == nil or not T.IsLight() then v = look[name] end
	end
	if v == nil then
		W.Error("T.Look", "no value is called " .. tostring(name))
		return nil
	end
	if name == "glass" then return math.min(v, glassTop) end
	if type(v) == "table" and v.of then return shadeNow(v) end
	return v
end

-- T.LookRange(name) -> { from =, to =, step = } or { stops = { ... } } or { words = { word = true } } or { switch = true }: what the
-- player may set it to. Glass ends where the theme in force can take no more. nil: not theirs to change.
function T.LookRange(name)
	local r = CHANGE[name]
	if not r then return nil end
	if name == "glass" then return { from = r.from, to = glassTop, step = r.step } end
	return r
end
-- the nearest value the player may set, or nil when it is no such thing at all
local function allowed(name, v)
	local r = CHANGE[name]
	if not r then return nil end
	if r.switch then
		if type(v) == "boolean" then return v end
		return nil
	end
	if r.words then return type(v) == "string" and r.words[v] and v or nil end
	v = tonumber(v)
	if not v or v ~= v then return nil end
	if r.stops then
		local best = r.stops[1]
		for _, s in ipairs(r.stops) do if math.abs(s - v) < math.abs(best - v) then best = s end end
		return best
	end
	return math.max(r.from, math.min(name == "glass" and glassTop or r.to, r.from + math.floor((v - r.from) / r.step + 0.5) * r.step))
end

-- The player's own looks: WuberDB.looks = { own = { [id] = { title =, of = a built-in look, set = { name = value }, n = } },
-- pick = { [character] = id }, last = the last number given out }. Nothing older reads it, and nothing older changes.
local MOST = 20 -- so many named looks
local function saved(write)
	local db = W.db
	local s = type(db) == "table" and db.looks or nil
	if type(s) ~= "table" then
		s = {}
		if write and type(db) == "table" then db.looks = s end
	end
	if type(s.own) ~= "table" then s.own = {} end
	if type(s.pick) ~= "table" then s.pick = {} end
	s.last = tonumber(s.last) or 0
	return s
end
local function me()
	local key = W.myKey
	if (not key or key == "?") and type(W.Char) == "function" then pcall(W.Char) key = W.myKey end
	return key and key ~= "?" and key or nil
end
local function cleanTitle(title)
	if type(title) ~= "string" then return nil end
	title = title:gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	return title ~= "" and title or nil
end
-- T.LOOKS and T.LOOK_ORDER again from what is saved: the four, then the player's own in the order they were made. Saved data can
-- be old, broken or typed by hand: what is not a value a player may set is left out.
local function readOwn()
	local s = saved()
	for id in pairs(T.LOOKS) do if not BUILT[id] then T.LOOKS[id] = nil end end
	for i = #T.LOOK_ORDER, 5, -1 do T.LOOK_ORDER[i] = nil end
	local list = {}
	for id, own in pairs(s.own) do
		if type(id) == "string" and not BUILT[id] and type(own) == "table" then
			if not BUILT[own.of] then own.of = T.DEFAULT_LOOK end
			local set, clean = type(own.set) == "table" and own.set or {}, {}
			local limit = glassTop
			glassTop = CHANGE.glass.to -- (a number saved under another theme is kept)
			for name in pairs(CHANGE) do clean[name] = allowed(name, set[name]) end
			glassTop = limit
			own.set, own.title, own.n = clean, cleanTitle(own.title), tonumber(own.n) or 0
			T.LOOKS[id] = setmetatable(clean, { __index = T.LOOKS[own.of] })
			list[#list + 1] = id
		else s.own[id] = nil end
	end
	table.sort(list, function(a, b)
		local x, y = s.own[a].n, s.own[b].n
		if x ~= y then return x < y end
		return a < b
	end)
	for _, id in ipairs(list) do T.LOOK_ORDER[#T.LOOK_ORDER + 1] = id end
end
function T.LookId() return lookNow end
-- T.LookInfo(id) -> { id =, own = true when it is the player's, title = its name (nil: a built-in one, or not named yet), of = the
-- built-in look it started from }; nil: no such look. (Back to normal is T.SetLook(info.of).)
function T.LookInfo(id)
	id = id or lookNow
	if BUILT[id] then return { id = id, own = false, of = id } end
	local own = T.LOOKS[id] and saved().own[id]
	if not own then return nil end
	return { id = id, own = true, title = own.title, of = own.of }
end
-- everything drawn from the look, again. This paints the whole addon, as a new theme does: a slider asks when it rests (T.Slider
-- does by itself), not at each step.
local function relook(same)
	local was = T.glassK
	T.ApplyTheme(T.activeTheme, true, same)
	if W.Fire then
		W.Fire("SETTINGS", "look")
		if T.glassK ~= was then W.Fire("SETTINGS", "glass") end -- (the older cards' Glass is the look's: T.GlassSetting)
	end
end
-- a change needs the saved settings: before the login there are none
local function canSave(who)
	if type(W.db) == "table" then return true end
	W.Error(who, "asked before the saved settings are there")
	return false
end
-- T.SetLook(id) -> id: puts a look on, and this character keeps it. An unknown id changes nothing and answers nil.
function T.SetLook(id)
	if not T.LOOKS[id] then
		W.Error("T.SetLook", "no look is called " .. tostring(id))
		return nil
	end
	local who = me()
	if who then saved(true).pick[who] = id ~= T.DEFAULT_LOOK and id or nil end
	if id ~= lookNow then
		lookNow = id
		relook()
	end
	return id
end
local function newOwn(title, of, set)
	local s = saved(true)
	-- an unnamed copy that no character wears any more is not kept
	local worn = { [lookNow] = true }
	for _, id in pairs(s.pick) do worn[id] = true end
	for id, own in pairs(s.own) do if not worn[id] and not (type(own) == "table" and own.title) then s.own[id] = nil end end
	s.last = s.last + 1
	local id = "own" .. s.last
	local copy = {}
	for name in pairs(CHANGE) do copy[name] = rawget(set, name) end
	s.own[id] = { title = title, of = of, set = copy, n = s.last }
	readOwn()
	return id
end
-- T.SetLookValue(name, value) -> the value now in force (the nearest that is allowed); value nil: back to the built-in look's. On a
-- built-in look it first makes the player's own copy (not named yet) and puts that on. nil: not something a player may change.
function T.SetLookValue(name, value)
	local v = allowed(name, value)
	if not CHANGE[name] or v == nil and value ~= nil then
		W.Error("T.SetLookValue", tostring(name) .. " cannot be " .. tostring(value))
		return nil
	end
	if v ~= nil and v == T.Look(name) then return v end
	if not canSave("T.SetLookValue") then return nil end
	local info = T.LookInfo()
	local base = T.LOOKS[info.of]
	if v == nil then v = base[name] end
	if v == T.LOOKS[lookNow][name] then return T.Look(name) end
	if not info.own then
		local id = newOwn(nil, info.of, {})
		local who = me()
		if who then saved(true).pick[who] = id end
		lookNow = id
	end
	local set = saved().own[lookNow].set
	if v == base[name] then set[name] = nil else set[name] = v end
	relook()
	return T.Look(name)
end
-- T.SaveLook(title) -> id: keeps what is on now under this name and wears it. The same name again writes over that look. nil and
-- "title" (no name) or "full" (MOST names are kept already).
function T.SaveLook(title)
	title = cleanTitle(title)
	if not title then return nil, "title" end
	if not canSave("T.SaveLook") then return nil end
	local s, info = saved(), T.LookInfo()
	local set, named, same = T.LOOKS[lookNow], 0, nil
	for id, own in pairs(s.own) do
		if own.title then named = named + 1 end
		if own.title == title then same = id end
	end
	local mine = info.own and s.own[lookNow]
	if same == lookNow then return same end
	if not same and named >= MOST then return nil, "full" end
	if same then
		local copy = {}
		for name in pairs(CHANGE) do copy[name] = rawget(set, name) end
		if not info.own then copy = {} end
		s.own[same].of, s.own[same].set = info.of, copy
		readOwn()
		return T.SetLook(same)
	end
	if mine and not mine.title then -- the copy that was just being changed gets the name
		mine.title = title
		if W.Fire then W.Fire("SETTINGS", "look") end
		return lookNow
	end
	return T.SetLook(newOwn(title, info.of, info.own and set or {}))
end
-- T.DropLook(id) -> true: the player's own look is gone; whoever wore it wears the built-in look it started from.
function T.DropLook(id)
	local info = T.LookInfo(id)
	if not id or not info or not info.own then return false end
	local s = saved()
	for who, worn in pairs(s.pick) do
		if worn == id then s.pick[who] = info.of ~= T.DEFAULT_LOOK and info.of or nil end
	end
	s.own[id] = nil
	local worn = lookNow == id
	if worn then lookNow = info.of end
	readOwn()
	if worn then relook() elseif W.Fire then W.Fire("SETTINGS", "look") end
	return true
end
-- T.GlassWindow(on): the window's part says that the window really is glass now (T.HasArt). From then on the older pages' quiet
-- words ("muted") take the readable colour too. Asked without a word it only answers.
function T.GlassWindow(on)
	if on ~= nil and (on and true or false) ~= (T.glassWindow or false) then
		T.glassWindow = on and true or nil
		-- (speed) theme and look are what they were at the login, so the colours are not worked out once more in the middle of the
		-- first opening: only the quiet words get another one
		local same = on and WORKED["text.shade"] ~= nil
		if same then quietWords() end
		relook(same)
	end
	return T.glassWindow == true
end

local allIcons = setmetatable({}, { __mode = "k" })
local allSlices = setmetatable({}, { __mode = "k" })
Mod.follow = function(s) allSlices[s] = true end -- (T.Edge: painted again with a new theme)
allTyped = setmetatable({}, { __mode = "k" })
local glassSlices = setmetatable({}, { __mode = "k" })
local allPills = setmetatable({}, { __mode = "k" })
local allRepaint = setmetatable({}, { __mode = "k" })
local allBackdrops = setmetatable({}, { __mode = "k" })
-- Both tables are keyed by frame, and pairs() walks them in memory-address order. A backdrop makes its fill texture the
-- first time it is painted, so a theme switch must walk them in the order they were registered (the same widgets in the
-- same order on every run), not in address order.
local regSeq, regCount = setmetatable({}, { __mode = "k" }), 0
local function stamp(key)
	regCount = regCount + 1
	regSeq[key] = regCount
end
local function inOrder(tbl)
	local list = {}
	for key, val in pairs(tbl) do list[#list + 1] = { key, val, regSeq[key] or 0 } end
	table.sort(list, function(a, b) return a[3] < b[3] end)
	return list
end

-- Words in the theme's two violets: on glass each is drawn in the colour made from it that reads there (ROLES). A fill, a dot and a
-- picture keep the violet, and gold and red words are money and danger as they are.
local WORDS = { glow = "link", accent = "crossing" }
local function wordRGB(token, alpha) return origRGB(T.glassWindow and WORDS[token] or token, alpha) end
local origText = T.Text
function T.Text(parent, size, colour, justify, weight, layer)
	local fs = origText(parent, size, colour, justify, weight, layer)
	local col = colour or "white"
	if type(col) == "string" and T.C[col] then
		fs.wuberColor = col
		if T.glassWindow and WORDS[col] then fs:SetTextColor(wordRGB(col)) end
	end
	local rawSetColor = fs.SetTextColor
	if type(rawSetColor) == "function" then
		fs.wuberRawSetColor = rawSetColor
		fs.SetTextColor = function(self, r, g, b, a)
			if rgbMatches(r, g, b, a) then
				self.wuberColor, self.wuberAlpha = rgbLast.token, rgbLast.alpha
				if T.glassWindow and WORDS[self.wuberColor] then return rawSetColor(self, wordRGB(self.wuberColor, self.wuberAlpha)) end
			else
				self.wuberColor, self.wuberAlpha = nil, nil
			end
			return rawSetColor(self, r, g, b, a)
		end
	end
	return fs
end

local function trackVertex(t, col)
	if type(t) ~= "table" then return end
	if type(col) == "string" and T.C[col] then t.wuberColor = col end
	local rawSet = t.SetVertexColor
	if type(rawSet) == "function" then
		t.wuberRawSetVertex = rawSet
		t.SetVertexColor = function(self, r, g, b, a)
			if rgbMatches(r, g, b, a) then
				self.wuberColor, self.wuberAlpha = rgbLast.token, rgbLast.alpha
			else
				self.wuberColor, self.wuberAlpha = nil, nil
			end
			return rawSet(self, r, g, b, a)
		end
	end
	allIcons[t] = true
end

local origIcon = T.Icon
function T.Icon(parent, name, size, colour, layer)
	local t = origIcon(parent, name, size, colour, layer)
	trackVertex(t, colour or "white")
	return t
end

local origCircle = T.Circle
function T.Circle(parent, size, colour, layer, sub)
	local t = origCircle(parent, size, colour, layer, sub)
	trackVertex(t, colour or "white")
	return t
end

local origNineSlice = T.NineSlice
function T.NineSlice(frame, name, px, c, layer, sub, out, anchor, whole)
	local s = origNineSlice(frame, name, px, c, layer, sub, out, anchor, whole)
	allSlices[s] = true
	return s
end

local origPillFill = T.PillFill
function T.PillFill(frame, colour, h, layer, sub, radius, hidden)
	local s = origPillFill(frame, colour, h, layer, sub, radius, hidden)
	allPills[s] = true
	return s
end

local paintBackdrop
-- one texture's vertical gradient, bottom colour c0 to top colour c1 (a plain colour where the client has none)
local function gradientOn(t, c0, c1)
	Try(t, "SetVertexColor", 1, 1, 1, 1)
	local ok = false
	if type(CreateColor) == "function" and t.SetGradient then
		ok = pcall(t.SetGradient, t, "VERTICAL", CreateColor(c0[1], c0[2], c0[3], 1), CreateColor(c1[1], c1[2], c1[3], 1))
	end
	if not ok and t.SetGradientAlpha then
		ok = pcall(t.SetGradientAlpha, t, "VERTICAL", c0[1], c0[2], c0[3], 1, c1[1], c1[2], c1[3], 1)
	end
	if not ok then Try(t, "SetVertexColor", (c0[1] + c1[1]) / 2, (c0[2] + c1[2]) / 2, (c0[3] + c1[3]) / 2, 1) end
end

local function mix(a, b, k) return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k } end

-- (2.9.0, the phone keeps its shape) a backdrop that replaces rounded art (the handset's screen) is drawn rounded
-- too: the "rounded" nine-slice at the art's corner size, each row given its own part of the gradient, so the
-- corners never stick out of the handset as a square fill did.
local function paintRound(bd, bottomC, topC)
	local s = bd.roundFill
	if not s then
		local a = CreateFrame("Frame", nil, bd.frame)
		a:SetPoint("TOPLEFT", bd.frame, "TOPLEFT", 0, bd.top or 0)
		a:SetPoint("BOTTOMRIGHT", bd.frame, "BOTTOMRIGHT", 0, bd.bottom or 0)
		Try(a, "EnableMouse", false)
		s = origNineSlice(bd.frame, "rounded", bd.round[1], bd.round[2], bd.layer or "BACKGROUND", bd.sub or -4, 0, a)
		bd.roundFill, bd.roundAnchor = s, a
		a:HookScript("OnSizeChanged", function()
			if bd.roundOn then paintBackdrop(bd) end
		end)
	end
	local h = tonumber(bd.roundAnchor:GetHeight()) or 0
	local px = bd.round[1]
	local lo, hi = 0, 1
	if h > px * 2 then lo, hi = px / h, 1 - px / h end
	local cLo, cHi = mix(bottomC, topC, lo), mix(bottomC, topC, hi)
	local p = s.parts
	gradientOn(p.BL, bottomC, cLo) gradientOn(p.B, bottomC, cLo) gradientOn(p.BR, bottomC, cLo)
	gradientOn(p.L, cLo, cHi) gradientOn(p.M, cLo, cHi) gradientOn(p.R, cLo, cHi)
	gradientOn(p.TL, cHi, topC) gradientOn(p.T, cHi, topC) gradientOn(p.TR, cHi, topC)
	s:SetShown(true)
	bd.roundOn = true
end

function paintBackdrop(bd)
	local classic = T.activeTheme == T.DEFAULT_THEME
	if type(bd.showArt) == "function" then
		pcall(bd.showArt, classic)
	elseif type(bd.art) == "table" then
		for _, t in ipairs(bd.art) do
			if t and t.SetShown then pcall(t.SetShown, t, classic) end
		end
	end
	if classic or bd.hidden then
		if bd.fill then pcall(bd.fill.Hide, bd.fill) end
		if bd.roundFill then bd.roundFill:SetShown(false) bd.roundOn = false end
		return
	end
	if bd.round then
		local br, bg, bb = T.RGB("black")
		local tr, tg, tb = T.RGB("nightTop")
		paintRound(bd, { br, bg, bb }, { tr, tg, tb })
		return
	end
	local f = bd.fill
	if not f then
		f = bd.frame:CreateTexture(nil, bd.layer or "BACKGROUND", nil, bd.sub or -4)
		f:SetPoint("TOPLEFT", bd.frame, "TOPLEFT", 0, bd.top or 0)
		f:SetPoint("BOTTOMRIGHT", bd.frame, "BOTTOMRIGHT", 0, bd.bottom or 0)
		bd.fill = f
	end
	local br, bg, bb = T.RGB("black")
	local tr, tg, tb = T.RGB("nightTop")
	Try(f, "SetColorTexture", 1, 1, 1, 1)
	local ok = false
	if type(CreateColor) == "function" and f.SetGradient then
		Try(f, "SetVertexColor", 1, 1, 1, 1)
		ok = pcall(f.SetGradient, f, "VERTICAL", CreateColor(br, bg, bb, 1), CreateColor(tr, tg, tb, 1))
	end
	if not ok and f.SetGradientAlpha then
		ok = pcall(f.SetGradientAlpha, f, "VERTICAL", br, bg, bb, 1, tr, tg, tb, 1)
	end
	if not ok then
		if not pcall(f.SetColorTexture, f, br, bg, bb, 1) then
			Try(f, "SetVertexColor", br, bg, bb, 1)
		end
	end
	f:Show()
end

function T.SetBackdropHidden(frame, hidden)
	local bd = frame and allBackdrops[frame]
	if not bd then return false end
	local want = hidden and true or false
	if bd.hidden == want then return true end
	bd.hidden = want
	paintBackdrop(bd)
	return true
end

function T.OnTheme(obj, fn)
	if obj ~= nil and type(fn) == "function" then
		stamp(obj)
		allRepaint[obj] = fn
	end
end

function T.RegisterBackdrop(frame, opts)
	if not frame then return nil end
	opts = opts or {}
	local bd = {
		frame = frame, art = opts.art, showArt = opts.showArt,
		top = opts.top or 0, bottom = opts.bottom or 0, round = opts.round,
		layer = opts.layer or "BACKGROUND", sub = opts.sub or -4,
	}
	stamp(frame)
	allBackdrops[frame] = bd
	if T.activeTheme ~= T.DEFAULT_THEME then paintBackdrop(bd) end
	return bd
end

function T.ThemeId(id)
	if id == nil then
		local db = W.db
		id = type(db) == "table" and db.theme or nil
	end
	if type(id) == "string" and T.THEMES[id] then return id end
	return T.DEFAULT_THEME
end

function T.ThemeInfo(id)
	return T.THEMES[T.ThemeId(id)]
end

local function takeColours(id)
	local th = T.THEMES[id]
	T.activeTheme = id
	local src = th.c
	if type(T.Skins) == "table" and type(T.Skins.ResolveColors) == "function" then
		local resolved = T.Skins.ResolveColors(id)
		if type(resolved) == "table" then src = resolved end
	end
	for k, col in pairs(src) do
		local dst = T.C[k]
		if type(dst) == "table" then
			dst[1], dst[2], dst[3], dst[4] = col[1], col[2], col[3], col[4]
		else
			T.C[k] = { col[1], col[2], col[3], col[4] }
		end
	end
	if not src.border then
		local ln = T.C.line
		T.C.border = { ln[1], ln[2], ln[3], ln[4] }
	end
	if not src.particle then
		local gl = T.C.glow
		T.C.particle = { gl[1], gl[2], gl[3], gl[4] }
	end
	T.C.open = T.C.glow
	T.C.green = T.C.glow
	T.C.helperRed = T.C.red
	T.C.helperAmber = T.C.amber
	T.C.helperGreen = hex(T.IsLight(id) and "0D7A3E" or "33E07A") -- (on paper the bright one can hardly be seen)
	paintRamp()
	paintGlass()
end
-- same: the colours in force are right as they are, everything is only painted again (T.GlassWindow)
function T.ApplyTheme(id, force, same)
	id = T.ThemeId(id)
	if id == T.activeTheme and not force then return id end
	if not same then takeColours(id) end
	T.glassK = 1 - T.GlassPercent(id) / 100
	local worked = {} -- (what was painted with a colour paintGlass worked out is painted again too)
	for _, v in pairs(WORKED) do if type(v) == "table" then worked[v] = true end end
	for s in pairs(allSlices) do
		if s.Repaint then pcall(s.Repaint, s)
		elseif type(s.colour) == "string" and T.C[s.colour] or worked[s.colour or 0] then pcall(s.SetColor, s, s.colour, s.alpha)
		elseif s.glass and s.colour ~= nil then pcall(s.SetColor, s, s.colour, s.alpha) end
		-- (a corner named by the look, or the app's own one, which is the look's too)
		if s.refit and type(s.asked or s.host and s.host.wuberCorner or "") == "string" then pcall(s.refit) end
	end
	for e in pairs(allTyped) do if type(e.colour) == "string" then pcall(e.SetColor, e, e.colour, e.alpha) end end
	for p in pairs(allPills) do
		if type(p.radius or "") == "string" then
			if p.v3 then p:SetHeight(p.tall) elseif p.rect then setCorners(p.rect, pillCorner(p)) end -- (up to which height it is round is the look's too)
			refitRings(p)
		end
		if type(p.colour) == "string" and T.C[p.colour] or worked[p.colour or 0] then pcall(p.SetColor, p, p.colour, p.alpha)
		elseif p.glass and p.colour ~= nil then pcall(p.SetColor, p, p.colour, p.alpha) end
	end
	for t in pairs(allIcons) do
		if type(t.wuberColor) == "string" and T.C[t.wuberColor] then
			local fn = t.wuberRawSetVertex or t.SetVertexColor
			if type(fn) == "function" then pcall(fn, t, T.RGB(t.wuberColor, t.wuberAlpha)) end
		end
	end
	for fs in pairs(T.allText) do
		if type(fs.wuberColor) == "string" and T.C[fs.wuberColor] then
			local fn = fs.wuberRawSetColor or fs.SetTextColor
			if type(fn) == "function" then pcall(fn, fs, wordRGB(fs.wuberColor, fs.wuberAlpha)) end
		end
	end
	for s in pairs(surfaces) do pcall(s.Paint, s) end
	for _, e in ipairs(inOrder(allBackdrops)) do paintBackdrop(e[2]) end
	for _, e in ipairs(inOrder(allRepaint)) do pcall(e[2], e[1]) end
	return id
end

-- (2.9.1) Glass (Settings > This window, only while a living skin is on): 0 to 40 percent of a living skin's drifting
-- backdrop shows through the cards' and rows' fills (T.Card, T.RowGroup, T.FlatCard; never a toast, tip or modal sheet:
-- opts.solid). Only the fill's colour alpha is multiplied (T.glassK), never a frame's alpha, so no word fades. The
-- default look and the older themes always draw their cards solid (0 percent).
T.GLASS_MAX, T.GLASS_DEFAULT = 40, 20
T.glassK = 1
-- a living skin of the registry (T.Skins) is id, or the look now
function T.IsLiving(id)
	id = id or T.activeTheme
	local sk = T.Skins
	if type(id) ~= "string" or type(sk) ~= "table" or type(sk.Get) ~= "function" then return false end
	local ok, def = pcall(sk.Get, id)
	return ok and type(def) == "table"
end
-- the saved Glass setting (0..40, whole), whatever the look.
-- (3.0.0) Once the window itself is glass (T.GlassWindow) there is one Glass, the look's: these functions read and set that one, and
-- the older setting stays in the saved file as it was. Its end is then T.LookRange("glass").to, not T.GLASS_MAX.
function T.GlassSetting()
	if T.glassWindow then return T.Look("glass") end
	local db = W.db
	local g = tonumber(type(db) == "table" and db.glass or nil) or T.GLASS_DEFAULT
	if g ~= g then g = T.GLASS_DEFAULT end
	g = math.floor(g + 0.5)
	if g < 0 then g = 0 elseif g > T.GLASS_MAX then g = T.GLASS_MAX end
	return g
end
-- the Glass that shows in look id (the look now): the setting under a living skin, else 0
function T.GlassPercent(id)
	if not T.IsLiving(id) then return 0 end
	return T.GlassSetting()
end
-- mark a fill slice as glass (or solid when on == false); it is painted again at once; returns it
function T.Glass(slice, on)
	if type(slice) ~= "table" then return slice end
	if on == false then
		slice.glass = nil
		glassSlices[slice] = nil
		if type(slice.rect) == "table" then
			slice.rect.glass = nil
			glassSlices[slice.rect] = nil
		end
	else
		slice.glass = true
		glassSlices[slice] = true
		if type(slice.rect) == "table" then
			slice.rect.glass = true
			glassSlices[slice.rect] = true
		end
	end
	if slice.colour ~= nil and type(slice.SetColor) == "function" then pcall(slice.SetColor, slice, slice.colour, slice.alpha) end
	return slice
end
-- after the Glass setting changed: every glass fill painted again (nothing else); returns the new multiplier
function T.RefreshGlass()
	local k = 1 - T.GlassPercent() / 100
	if k == T.glassK then return k end
	T.glassK = k
	for s in pairs(glassSlices) do
		if s.glass and s.colour ~= nil then pcall(s.SetColor, s, s.colour, s.alpha) end
	end
	return k
end
-- set the saved Glass percent (0..40, default 20), repaint glass slices, and notify listeners
function T.SetGlass(pct)
	pct = tonumber(pct)
	if pct ~= pct then pct = nil end
	if T.glassWindow then return T.SetLookValue("glass", pct) or T.GlassSetting() end -- (nothing: the built-in look's)
	if pct == nil then pct = T.GLASS_DEFAULT end
	pct = math.floor(pct + 0.5)
	if pct < 0 then pct = 0 elseif pct > T.GLASS_MAX then pct = T.GLASS_MAX end
	local db = W.db
	if type(db) == "table" then db.glass = pct end
	T.RefreshGlass()
	if W.Fire then W.Fire("SETTINGS", "glass") end
	return pct
end

local LIGHT_THEMES = { daylight = true, parchment = true, rose = true, daylight_deluxe = true }
function T.IsLight(id)
	id = T.ThemeId(id or T.activeTheme)
	local th = T.THEMES[id]
	if type(th) == "table" and th.isLight ~= nil then return th.isLight == true end
	return LIGHT_THEMES[id] == true
end

function T.SetTheme(id)
	id = T.ThemeId(id)
	local db = W.db
	if type(db) == "table" then db.theme = id end
	T.ApplyTheme(id, true)
	if W.Fire then
		W.Fire("THEME", id)
		W.Fire("SETTINGS", "theme")
	end
	return id
end

-- the look this character picked becomes the one in force; true when that is another one than before
local pickRead = false
local function wearPick()
	local who = me()
	if not who then return false end
	pickRead = true
	local id = saved().pick[who]
	if not id or not T.LOOKS[id] or id == lookNow then return false end
	lookNow = id
	return true
end
-- (the player's name can be unknown at login: asked again once the world is loaded, as Core.Runtime does)
W.On("PLAYER_ENTERING_WORLD", function()
	if not pickRead and wearPick() then relook() end
end)
W.OnLogin(function()
	readOwn()
	wearPick()
	-- (3.0.0) painted again in Classic too when the colours are not the file's own: the colour-blind choice was lost at each login
	paintGlass()
	T.ApplyTheme(T.ThemeId(), lookNow ~= T.DEFAULT_LOOK or type(W.db) == "table" and W.db.colorblind == true)
end)

---------------------------------------------------------------------------
-- (2.6.5) Small game windows: the share of the screen a big piece may take
---------------------------------------------------------------------------

-- The screen is UIParent after the UI scale (1280x720 and 1366x768 windows at UI scale 1 are 768 units tall; a 1080p
-- screen at UI scale 0.71 is 1080). A short screen (SHARE_SHORT units tall or less) gives each piece its small share,
-- a tall one (SHARE_TALL or more) its big share, which is set so big screens keep the sizes they always had.
local SHARE_SHORT, SHARE_TALL = 800, 1080
T.SHARE_SHORT, T.SHARE_TALL = SHARE_SHORT, SHARE_TALL

-- The screen's width and height (UIParent after the UI scale), each nil when not known.
function T.ScreenSize()
	local ok, sw, sh = pcall(function() local u = UIParent return u:GetWidth(), u:GetHeight() end)
	if not ok then return nil, nil end
	return W.Num(sw), W.Num(sh)
end

-- 0 on a short screen, 1 on a tall one, in between on the ones between; nil when the screen's size is not known.
function T.Roomy()
	local _, h = T.ScreenSize()
	if not h or h <= 0 then return nil end
	return math.max(0, math.min(1, (h - SHARE_SHORT) / (SHARE_TALL - SHARE_SHORT)))
end

-- The largest scale at which a box w x h (in its own units at scale 1) takes no more than its share of the screen:
-- small = { share of the width, share of the height } on a short screen, big = the same on a tall one (nil: small).
-- nil when the screen's size is not known (the caller keeps the size it had).
function T.ScreenShare(w, h, small, big)
	local sw, sh = T.ScreenSize()
	w, h = W.Num(w), W.Num(h)
	if not (sw and sh and w and h) or sw <= 0 or sh <= 0 or w <= 0 or h <= 0 or type(small) ~= "table" then return nil end
	big = type(big) == "table" and big or small
	local k = T.Roomy() or 0
	local shareW = small[1] + (big[1] - small[1]) * k
	local shareH = small[2] + (big[2] - small[2]) * k
	return math.min(shareW * sw / w, shareH * sh / h)
end

---------------------------------------------------------------------------
-- (3.0.0) The new pictures: where each one lies in its sheet
---------------------------------------------------------------------------

-- The pictures of version 3: where each corner, line and sign lies in its sheet, and the ladders. Written by
-- tools/art/make_v3_art.py --lua; made again whenever the pictures are.
T.ART = {
	disc = { 512, 512, 362, 512, 256, 256, 180, 256, 128, 128, 90, 128, 64, 64, 44, 64, 32, 32, 22, 32 }, -- content, picture
	runes = { 1024, 1024, 724, 1024, 512, 512, 362, 512, 256, 256, 180, 256, 128, 128 }, -- content, picture
	swirl = { 512, 512, 362, 512, 256, 256, 180, 256, 128, 128, 90, 128, 64, 64, 44, 64, 32, 32 }, -- content, picture
	streak = { 512, 512, 362, 512, 256, 256, 180, 256, 128, 128, 90, 128, 64, 64, 44, 64, 32, 32 }, -- content, picture
	hole = { 0.8, 512, 0.8, 256, 0.8, 128, 0.8, 64, 0.566, 512, 0.566, 256, 0.566, 128, 0.566, 64, 0.375, 512, 0.375, 256, 0.375, 128, 0.375, 64 }, -- how much of the picture is hole, picture
	sheet = 1024,
	-- corner: size=x,y
	white = "16=866,812",
	corner = "2=17,857 3=10,857 4=2,857 5=1010,812 6=1000,812 7=989,812 8=977,812 9=964,812 10=950,812 11=935,812 12=919,812 13=902,812 14=884,812 15=847,812 16=827,812 17=806,812 18=784,812 19=761,812 20=737,812 21=712,812 22=686,812 23=659,812 24=631,812 25=602,812 26=572,812 27=541,812 28=509,812 29=476,812 30=442,812 31=407,812 32=371,812 33=334,812 34=296,812 35=257,812 36=217,812 37=176,812 38=134,812 39=91,812 40=47,812 41=2,812 42=937,749 43=890,749 44=842,749 45=793,749 46=743,749 47=692,749 48=640,749 49=587,749 50=533,749 51=478,749 52=422,749 53=365,749 54=307,749 55=248,749 56=188,749 57=127,749 58=65,749 59=2,749 60=925,672 61=860,672 62=794,672 63=727,672 64=659,672 65=590,672 66=520,672 67=449,672 68=377,672 69=304,672 70=230,672 71=155,672 72=79,672 73=2,672 74=926,583 75=847,583 76=767,583 77=686,583 78=604,583 79=521,583 80=437,583 81=352,583 82=266,583 83=179,583 84=91,583 85=2,583 86=857,484 87=766,484 88=674,484 89=581,484 90=487,484 91=392,484 92=296,484 93=199,484 94=101,484 95=2,484 96=838,376 97=737,376 98=635,376 99=532,376 100=428,376 101=323,376 102=217,376 103=110,376 104=2,376 105=910,259 106=800,259 107=689,259 108=577,259 109=464,259 110=350,259 111=235,259 112=119,259 113=2,259 114=856,134 115=737,134 116=617,134 117=496,134 118=374,134 119=251,134 120=127,134 121=2,134 122=779,2 123=652,2 124=524,2 125=395,2 126=265,2 127=134,2 128=2,2",
	-- edge: size=x,y
	edge1 = "2=401,766 3=387,766 4=371,766 5=344,766 6=314,766 7=281,766 8=245,766 9=206,766 10=164,766 11=119,766 12=71,766 13=20,766 14=977,735 15=920,735 16=860,735 17=797,735 18=731,735 19=662,735 20=590,735 21=515,735 22=437,735 23=356,735 24=272,735 25=185,735 26=95,735 27=2,735 28=919,694 29=820,694 30=718,694 31=613,694 32=505,694 33=394,694 34=280,694 35=163,694 36=43,694 37=968,644 38=884,644 39=755,644 40=667,644 41=577,644 42=439,644 43=345,644 44=249,644 45=102,644 46=2,644 47=879,586 48=723,586 49=617,586 50=509,586 51=344,586 52=232,586 53=118,586 54=930,521 55=812,521 56=692,521 57=509,521 58=385,521 59=259,521 60=67,521 61=896,449 62=764,449 63=630,449 64=494,449 65=356,449 66=216,449 67=74,449 68=908,371 69=762,371 70=614,371 71=464,371 72=312,371 73=158,371 74=2,371 75=822,287 76=662,287 77=500,287 78=336,287 79=170,287 80=2,287 81=792,197 82=620,197 83=446,197 84=270,197 85=92,197 86=932,102 87=750,102 88=566,102 89=380,102 90=192,102 91=2,102 92=790,2 93=596,2 94=400,2 95=202,2 96=2,2",
	edge2 = "3=394,766 4=379,766 5=353,766 6=324,766 7=292,766 8=257,766 9=219,766 10=178,766 11=134,766 12=87,766 13=37,766 14=995,735 15=939,735 16=880,735 17=818,735 18=753,735 19=685,735 20=614,735 21=540,735 22=463,735 23=383,735 24=300,735 25=214,735 26=125,735 27=33,735 28=951,694 29=853,694 30=752,694 31=648,694 32=541,694 33=431,694 34=318,694 35=202,694 36=83,694 37=2,694 38=926,644 39=798,644 40=711,644 41=622,644 42=485,644 43=392,644 44=297,644 45=151,644 46=52,644 47=930,586 48=775,586 49=670,586 50=563,586 51=399,586 52=288,586 53=175,586 54=2,586 55=871,521 56=752,521 57=570,521 58=447,521 59=322,521 60=131,521 61=2,521 62=830,449 63=697,449 64=562,449 65=425,449 66=286,449 67=145,449 68=2,449 69=835,371 70=688,371 71=539,371 72=388,371 73=235,371 74=80,371 75=901,287 76=742,287 77=581,287 78=418,287 79=253,287 80=86,287 81=877,197 82=706,197 83=533,197 84=358,197 85=181,197 86=2,197 87=841,102 88=658,102 89=473,102 90=286,102 91=97,102 92=886,2 93=693,2 94=498,2 95=301,2 96=102,2",
	lip = "5=362,766 6=334,766 7=303,766 8=269,766 9=232,766 10=192,766 11=149,766 12=103,766 13=54,766 14=2,766 15=958,735 16=900,735 17=839,735 18=775,735 19=708,735 20=638,735 21=565,735 22=489,735 23=410,735 24=328,735 25=243,735 26=155,735 27=64,735 28=983,694 29=886,694 30=786,694 31=683,694 32=577,694 33=468,694 34=356,694 35=241,694 36=123,694 39=841,644 42=531,644 45=200,644 48=827,586 51=454,586 54=60,586 57=631,521 60=195,521",
	-- edge_thick: size=x,y
	edge3 = "4=170,725 5=152,725 6=132,725 7=110,725 8=86,725 9=60,725 10=32,725 11=2,725 12=990,690 13=956,690 14=920,690 15=882,690 16=842,690 17=800,690 18=756,690 19=710,690 20=662,690 21=612,690 22=560,690 23=506,690 24=450,690 25=392,690 26=332,690 27=270,690 28=206,690 29=140,690 30=72,690 31=2,690 32=926,643 33=852,643 34=776,643 35=698,643 36=618,643 37=536,643 38=452,643 39=366,643 40=278,643 41=188,643 42=96,643 43=2,643 44=899,586 45=801,586 46=701,586 47=599,586 48=495,586 49=389,586 50=281,586 51=171,586 52=59,586 53=921,521 54=805,521 55=687,521 56=567,521 57=445,521 58=321,521 59=195,521 60=67,521 61=896,449 62=764,449 63=630,449 64=494,449 65=356,449 66=216,449 67=74,449 68=908,371 69=762,371 70=614,371 71=464,371 72=312,371 73=158,371 74=2,371 75=822,287 76=662,287 77=500,287 78=336,287 79=170,287 80=2,287 81=792,197 82=620,197 83=446,197 84=270,197 85=92,197 86=932,102 87=750,102 88=566,102 89=380,102 90=192,102 91=2,102 92=790,2 93=596,2 94=400,2 95=202,2 96=2,2",
	edge4 = "5=161,725 6=142,725 7=121,725 8=98,725 9=73,725 10=46,725 11=17,725 12=1006,690 13=973,690 14=938,690 15=901,690 16=862,690 17=821,690 18=778,690 19=733,690 20=686,690 21=637,690 22=586,690 23=533,690 24=478,690 25=421,690 26=362,690 27=301,690 28=238,690 29=173,690 30=106,690 31=37,690 32=962,643 33=889,643 34=814,643 35=737,643 36=658,643 37=577,643 38=494,643 39=409,643 40=322,643 41=233,643 42=142,643 43=49,643 44=947,586 45=850,586 46=751,586 47=650,586 48=547,586 49=442,586 50=335,586 51=226,586 52=115,586 53=2,586 54=863,521 55=746,521 56=627,521 57=506,521 58=383,521 59=258,521 60=131,521 61=2,521 62=830,449 63=697,449 64=562,449 65=425,449 66=286,449 67=145,449 68=2,449 69=835,371 70=688,371 71=539,371 72=388,371 73=235,371 74=80,371 75=901,287 76=742,287 77=581,287 78=418,287 79=253,287 80=86,287 81=877,197 82=706,197 83=533,197 84=358,197 85=181,197 86=2,197 87=841,102 88=658,102 89=473,102 90=286,102 91=97,102 92=886,2 93=693,2 94=498,2 95=301,2 96=102,2",
	-- glyph: size=x,y and ,wide,tall where it is not square
	back = "6=528,823 7=458,823 8=262,823 9=176,823 10=26,823 11=928,805 12=648,805 13=530,805 14=328,805 15=194,805 16=804,783 17=635,783 18=341,783 19=154,783 20=659,758 21=454,758 22=100,758 23=884,730 24=300,730 26=826,698 28=94,698 30=564,664 32=714,626 34=112,626 36=198,586 38=538,544 40=450,498 44=870,444 48=324,444 52=822,382 56=246,382 60=612,310",
	next = "6=536,823 7=467,823 8=272,823 9=187,823 10=38,823 11=941,805 12=662,805 13=545,805 14=344,805 15=211,805 16=822,783 17=654,783 18=361,783 19=175,783 20=681,758 21=477,758 22=124,758 23=909,730 24=326,730 26=854,698 28=124,698 30=596,664 32=748,626 34=148,626 36=236,586 38=578,544 40=492,498 44=916,444 48=374,444 52=876,382 56=304,382 60=674,310",
	chev = "6=544,823 7=476,823 8=282,823 9=198,823 10=50,823 11=954,805 12=676,805 13=560,805 14=360,805 15=228,805 16=840,783 17=673,783 18=381,783 19=196,783 20=703,758 21=500,758 22=148,758 23=934,730 24=352,730 26=882,698 28=154,698 30=628,664 32=782,626 34=184,626 36=274,586 38=618,544 40=534,498 44=962,444 48=424,444 52=930,382 56=362,382 60=736,310",
	close = "6=552,823 7=485,823 8=292,823 9=209,823 10=62,823 11=967,805 12=690,805 13=575,805 14=376,805 15=245,805 16=858,783 17=692,783 18=401,783 19=217,783 20=725,758 21=523,758 22=172,758 23=959,730 24=378,730 26=910,698 28=184,698 30=660,664 32=816,626 34=220,626 36=312,586 38=658,544 40=576,498 44=2,498 48=474,444 52=2,444 56=420,382 60=798,310",
	play = "6=560,823 7=494,823 8=302,823 9=220,823 10=74,823 11=980,805 12=704,805 13=590,805 14=392,805 15=262,805 16=876,783 17=711,783 18=421,783 19=238,783 20=747,758 21=546,758 22=196,758 23=984,730 24=404,730 26=938,698 28=214,698 30=692,664 32=850,626 34=256,626 36=350,586 38=698,544 40=618,498 44=48,498 48=524,444 52=56,444 56=478,382 60=860,310",
	pause = "6=568,823 7=503,823 8=312,823 9=231,823 10=86,823 11=993,805 12=718,805 13=605,805 14=408,805 15=279,805 16=894,783 17=730,783 18=441,783 19=259,783 20=769,758 21=569,758 22=220,758 23=2,758 24=430,730 26=966,698 28=244,698 30=724,664 32=884,626 34=292,626 36=388,586 38=738,544 40=660,498 44=94,498 48=574,444 52=110,444 56=536,382 60=922,310",
	signal = "10=626,823,10,5 12=576,823,12,6 14=512,823,14,7 16=322,823,16,8 18=242,823,18,9 20=98,823,20,10 22=2,823,22,11 24=732,805,24,12 26=620,805,26,13 28=424,805,28,14 30=296,805,30,15 32=912,783,32,16 34=749,783,34,17 36=461,783,36,18 38=280,783,38,19 40=791,758,40,20 42=592,758,42,21 44=244,758,44,22 46=27,758,46,23 48=456,730,48,24 50=248,730,50,25 52=2,730,52,26 54=770,698,54,27 56=274,698,56,28 58=34,698,58,29 60=756,664,60,30 62=500,664,62,31 64=918,626,64,32 66=646,626,66,33 68=328,626,68,34 70=40,626,70,35 72=426,586,72,36 74=122,586,74,37 76=778,544,76,38 78=458,544,78,39 80=702,498,80,40 82=366,498,82,41",
	battery = "10=638,823,10,4 12=590,823,12,6 14=340,823,14,8 16=356,823,16,8 18=374,823,18,8 20=120,823,20,10 22=758,805,22,12 24=782,805,24,12 26=808,805,26,12 28=454,805,28,14 30=946,783,30,16 32=978,783,32,16 34=2,805,34,16 36=499,783,36,18 38=833,758,38,20 40=873,758,40,20 42=915,758,42,20 44=290,758,44,22 46=506,730,46,24 48=554,730,48,24 50=604,730,50,24 52=56,730,52,26 54=332,698,54,28 56=388,698,56,28 58=446,698,58,28 60=818,664,60,30 62=2,664,62,32 64=66,664,64,32 66=132,664,66,32 68=398,626,68,34 70=500,586,70,36 72=572,586,72,36 74=646,586,74,36 76=856,544,76,38 78=784,498,78,40 80=864,498,80,40 82=2,544,82,40",
	battfill = "10=650,823,10,4 12=604,823,12,6 14=394,823,14,8 16=410,823,16,8 18=428,823,18,8 20=142,823,20,10 22=836,805,22,12 24=860,805,24,12 26=886,805,26,12 28=484,805,28,14 30=38,805,30,16 32=70,805,32,16 34=104,805,34,16 36=537,783,36,18 38=959,758,38,20 40=2,783,40,20 42=44,783,42,20 44=336,758,44,22 46=656,730,46,24 48=704,730,48,24 50=754,730,50,24 52=110,730,52,26 54=506,698,54,28 56=562,698,56,28 58=620,698,58,28 60=880,664,60,30 62=200,664,62,32 64=264,664,64,32 66=330,664,66,32 68=468,626,68,34 70=722,586,70,36 72=794,586,72,36 74=868,586,74,36 76=934,544,76,38 78=86,544,78,40 80=166,544,80,40 82=248,544,82,40",
	cap = "16=140,805 17=785,783 18=575,783 19=320,783 20=88,783 21=636,758 22=382,758 23=75,758 24=806,730 26=164,730 28=680,698 30=942,664 32=398,664 34=538,626 36=944,586 38=2,586 40=332,544 44=140,498 48=624,444 52=164,444 56=594,382 60=2,382 64=352,310 68=74,310 72=822,222 76=590,222 80=346,222 84=90,222 88=776,120 92=496,120 96=204,120 100=878,2 104=562,2 108=234,2 112=120,2 116=2,2",
	dot = "4=662,823 6=618,823 8=448,823 10=164,823 12=914,805 14=514,805 16=158,805 18=595,783 20=110,783 22=406,758 24=832,730 26=192,730 28=710,698 30=974,664 32=432,664 34=574,626 36=982,586 38=42,586 40=374,544 42=278,498 44=186,498 46=774,444 48=674,444 50=272,444 52=218,444 54=710,382 56=652,382 58=126,382 60=64,382 62=484,310 64=418,310 66=284,310 68=144,310 70=2,310 72=896,222 74=746,222 76=668,222 78=510,222 80=428,222 82=262,222 84=176,222 86=2,222 88=866,120 90=684,120 92=590,120 94=400,120 96=302,120 98=104,120 100=2,120 102=774,2 104=668,2 106=454,2 108=344,2",
	hoop = "16=176,805 18=615,783 20=132,783 22=430,758 24=858,730 26=220,730 28=740,698 30=2,698 32=466,664 34=610,626 36=2,626 38=82,586 40=416,544 42=322,498 44=232,498 46=822,444 48=724,444 54=766,382 58=186,382 62=548,310 68=214,310",
	-- mark: size=x,y
	mark_bolt = "8=288,689 9=939,675 10=543,675 11=114,675 12=673,659 13=178,659 14=671,641 15=110,641 16=522,621 18=872,597 20=146,597 22=366,571 24=524,542 27=578,510 30=542,474 34=362,434 38=47,389 43=552,294 48=898,188 54=64,126 60=2,2",
	mark_star = "8=298,689 9=950,675 10=555,675 11=127,675 12=687,659 13=193,659 14=687,641 15=127,641 16=540,621 18=892,597 20=168,597 22=390,571 24=550,542 27=607,510 30=574,474 34=398,434 38=87,389 43=597,294 48=948,188 54=120,126 60=64,2",
	mark_flame = "8=308,689 9=961,675 10=567,675 11=140,675 12=701,659 13=208,659 14=703,641 15=144,641 16=558,621 18=912,597 20=190,597 22=414,571 24=576,542 27=636,510 30=606,474 34=434,434 38=127,389 43=642,294 48=2,244 54=176,126 60=126,2",
	mark_moon = "8=318,689 9=972,675 10=579,675 11=153,675 12=715,659 13=223,659 14=719,641 15=161,641 16=576,621 18=932,597 20=212,597 22=438,571 24=602,542 27=665,510 30=638,474 34=470,434 38=167,389 43=687,294 48=52,244 54=232,126 60=188,2",
	mark_crystal = "8=328,689 9=983,675 10=591,675 11=166,675 12=729,659 13=238,659 14=735,641 15=178,641 16=594,621 18=952,597 20=234,597 22=462,571 24=628,542 27=694,510 30=670,474 34=506,434 38=207,389 43=732,294 48=102,244 54=288,126 60=250,2",
	mark_skull = "8=338,689 9=994,675 10=603,675 11=179,675 12=743,659 13=253,659 14=751,641 15=195,641 16=612,621 18=972,597 20=256,597 22=486,571 24=654,542 27=723,510 30=702,474 34=542,434 38=247,389 43=777,294 48=152,244 54=344,126 60=312,2",
	mark_car = "8=348,689 9=1005,675 10=615,675 11=192,675 12=757,659 13=268,659 14=767,641 15=212,641 16=630,621 18=992,597 20=278,597 22=510,571 24=680,542 27=752,510 30=734,474 34=578,434 38=287,389 43=822,294 48=202,244 54=400,126 60=374,2",
	mark_pin = "8=358,689 9=2,689 10=627,675 11=205,675 12=771,659 13=283,659 14=783,641 15=229,641 16=648,621 18=2,621 20=300,597 22=534,571 24=706,542 27=781,510 30=766,474 34=614,434 38=327,389 43=867,294 48=252,244 54=456,126 60=436,2",
	mark_heart = "8=368,689 9=13,689 10=639,675 11=218,675 12=785,659 13=298,659 14=799,641 15=246,641 16=666,621 18=22,621 20=322,597 22=558,571 24=732,542 27=810,510 30=798,474 34=650,434 38=367,389 43=912,294 48=302,244 54=512,126 60=498,2",
	mark_learner = "8=378,689 9=24,689 10=651,675 11=231,675 12=799,659 13=313,659 14=815,641 15=263,641 16=684,621 18=42,621 20=344,597 22=582,571 24=758,542 27=839,510 30=830,474 34=686,434 38=407,389 43=957,294 48=352,244 54=568,126 60=560,2",
	mark_cabbie = "8=388,689 9=35,689 10=663,675 11=244,675 12=813,659 13=328,659 14=831,641 15=280,641 16=702,621 18=62,621 20=366,597 22=606,571 24=784,542 27=868,510 30=862,474 34=722,434 38=447,389 43=2,344 48=402,244 54=624,126 60=622,2",
	mark_chauffeur = "8=398,689 9=46,689 10=675,675 11=257,675 12=827,659 13=343,659 14=847,641 15=297,641 16=720,621 18=82,621 20=388,597 22=630,571 24=810,542 27=897,510 30=894,474 34=758,434 38=487,389 43=47,344 48=452,244 54=680,126 60=684,2",
	mark_founder = "8=408,689 9=57,689 10=687,675 11=270,675 12=841,659 13=358,659 14=863,641 15=314,641 16=738,621 18=102,621 20=410,597 22=654,571 24=836,542 27=926,510 30=926,474 34=794,434 38=527,389 43=92,344 48=502,244 54=736,126 60=746,2",
	mark_night_shift = "8=418,689 9=68,689 10=699,675 11=283,675 12=855,659 13=373,659 14=879,641 15=331,641 16=756,621 18=122,621 20=432,597 22=678,571 24=862,542 27=955,510 30=958,474 34=830,434 38=567,389 43=137,344 48=552,244 54=792,126 60=808,2",
	mark_surge_pricing = "8=428,689 9=79,689 10=711,675 11=296,675 12=869,659 13=388,659 14=895,641 15=348,641 16=774,621 18=142,621 20=454,597 22=702,571 24=888,542 27=984,510 30=990,474 34=866,434 38=607,389 43=182,344 48=602,244 54=848,126 60=870,2",
	mark_five_stars = "8=438,689 9=90,689 10=723,675 11=309,675 12=883,659 13=403,659 14=911,641 15=365,641 16=792,621 18=162,621 20=476,597 22=726,571 24=914,542 27=2,542 30=2,510 34=902,434 38=647,389 43=227,344 48=652,244 54=904,126 60=932,2",
	mark_rift_captain = "8=448,689 9=101,689 10=735,675 11=322,675 12=897,659 13=418,659 14=927,641 15=382,641 16=810,621 18=182,621 20=498,597 22=750,571 24=940,542 27=31,542 30=34,510 34=938,434 38=687,389 43=272,344 48=702,244 54=960,126 60=2,64",
	mark_shard_baron = "8=458,689 9=112,689 10=747,675 11=335,675 12=911,659 13=433,659 14=943,641 15=399,641 16=828,621 18=202,621 20=520,597 22=774,571 24=966,542 27=60,542 30=66,510 34=974,434 38=727,389 43=317,344 48=752,244 54=2,188 60=64,64",
	mark_portal_tycoon = "8=468,689 9=123,689 10=759,675 11=348,675 12=925,659 13=448,659 14=959,641 15=416,641 16=846,621 18=222,621 20=542,597 22=798,571 24=992,542 27=89,542 30=98,510 34=2,474 38=767,389 43=362,344 48=802,244 54=58,188 60=126,64",
	mark_closet_captain = "8=478,689 9=134,689 10=771,675 11=361,675 12=939,659 13=463,659 14=975,641 15=433,641 16=864,621 18=242,621 20=564,597 22=822,571 24=2,571 27=118,542 30=130,510 34=38,474 38=807,389 43=407,344 48=852,244 54=114,188 60=188,64",
	mark_grand_summoner = "8=488,689 9=145,689 10=783,675 11=374,675 12=953,659 13=478,659 14=991,641 15=450,641 16=882,621 18=262,621 20=586,597 22=846,571 24=28,571 27=147,542 30=162,510 34=74,474 38=847,389 43=452,344 48=902,244 54=170,188 60=250,64",
	mark_rift_lord = "8=498,689 9=156,689 10=795,675 11=387,675 12=967,659 13=493,659 14=1007,641 15=467,641 16=900,621 18=282,621 20=608,597 22=870,571 24=54,571 27=176,542 30=194,510 34=110,474 38=887,389 43=497,344 48=952,244 54=226,188 60=312,64",
	mark_astral_cablord = "8=508,689 9=167,689 10=807,675 11=400,675 12=981,659 13=508,659 14=2,659 15=484,641 16=918,621 18=302,621 20=630,597 22=894,571 24=80,571 27=205,542 30=226,510 34=146,474 38=927,389 43=542,344 48=2,294 54=282,188 60=374,64",
	mark_owns_fleet = "8=518,689 9=178,689 10=819,675 11=413,675 12=995,659 13=523,659 14=18,659 15=501,641 16=936,621 18=322,621 20=652,597 22=918,571 24=106,571 27=234,542 30=258,510 34=182,474 38=967,389 43=587,344 48=52,294 54=338,188 60=436,64",
	mark_hourglass = "8=528,689 9=189,689 10=831,675 11=426,675 12=1009,659 13=538,659 14=34,659 15=518,641 16=954,621 18=342,621 20=674,597 22=942,571 24=132,571 27=263,542 30=290,510 34=218,474 38=2,434 43=632,344 48=102,294 54=394,188 60=498,64",
	mark_calendar = "8=538,689 9=200,689 10=843,675 11=439,675 12=2,675 13=553,659 14=50,659 15=535,641 16=972,621 18=362,621 20=696,597 22=966,571 24=158,571 27=292,542 30=322,510 34=254,474 38=42,434 43=677,344 48=152,294 54=450,188 60=560,64",
	mark_clock = "8=548,689 9=211,689 10=855,675 11=452,675 12=16,675 13=568,659 14=66,659 15=552,641 16=990,621 18=382,621 20=718,597 22=990,571 24=184,571 27=321,542 30=354,510 34=290,474 38=82,434 43=722,344 48=202,294 54=506,188 60=622,64",
	mark_knowledge = "8=558,689 9=222,689 10=867,675 11=465,675 12=30,675 13=583,659 14=82,659 15=569,641 16=2,641 18=402,621 20=740,597 22=2,597 24=210,571 27=350,542 30=386,510 34=326,474 38=122,434 43=767,344 48=252,294 54=562,188 60=684,64",
	mark_portal = "8=568,689 9=233,689 10=879,675 11=478,675 12=44,675 13=598,659 14=98,659 15=586,641 16=20,641 18=422,621 20=762,597 22=26,597 24=236,571 27=379,542 30=418,510 34=362,474 38=162,434 43=812,344 48=302,294 54=618,188 60=746,64",
	mark_chevron1 = "8=578,689 9=244,689 10=891,675 11=491,675 12=58,675 13=613,659 14=114,659 15=603,641 16=38,641 18=442,621 20=784,597 22=50,597 24=262,571 27=408,542 30=450,510 34=398,474 38=202,434 43=857,344 48=352,294 54=674,188 60=808,64",
	mark_chevron2 = "8=588,689 9=255,689 10=903,675 11=504,675 12=72,675 13=628,659 14=130,659 15=620,641 16=56,641 18=462,621 20=806,597 22=74,597 24=288,571 27=437,542 30=482,510 34=434,474 38=242,434 43=902,344 48=402,294 54=730,188 60=870,64",
	mark_chevron3 = "8=598,689 9=266,689 10=915,675 11=517,675 12=86,675 13=643,659 14=146,659 15=637,641 16=74,641 18=482,621 20=828,597 22=98,597 24=314,571 27=466,542 30=514,510 34=470,474 38=282,434 43=947,344 48=452,294 54=786,188 60=932,64",
	mark_shades = "8=608,689 9=277,689 10=927,675 11=530,675 12=100,675 13=658,659 14=162,659 15=654,641 16=92,641 18=502,621 20=850,597 22=122,597 24=340,571 27=495,542 30=546,510 34=506,474 38=322,434 43=2,389 48=502,294 54=842,188 60=2,126",
	-- mark_big: size=x,y
	mark_big_bolt = "126=2,2",
	mark_big_star = "126=130,2",
	mark_big_flame = "126=258,2",
	mark_big_moon = "126=386,2",
	mark_big_crystal = "126=514,2",
	mark_big_skull = "126=642,2",
	mark_big_car = "126=770,2",
	mark_big_pin = "126=2,130",
	mark_big_heart = "126=130,130",
	mark_big_learner = "126=258,130",
	mark_big_cabbie = "126=386,130",
	mark_big_chauffeur = "126=514,130",
	mark_big_founder = "126=642,130",
	mark_big_night_shift = "126=770,130",
	mark_big_surge_pricing = "126=2,258",
	mark_big_five_stars = "126=130,258",
	mark_big_rift_captain = "126=258,258",
	mark_big_shard_baron = "126=386,258",
	mark_big_portal_tycoon = "126=514,258",
	mark_big_closet_captain = "126=642,258",
	mark_big_grand_summoner = "126=770,258",
	mark_big_rift_lord = "126=2,386",
	mark_big_astral_cablord = "126=130,386",
	mark_big_owns_fleet = "126=258,386",
	mark_big_hourglass = "126=386,386",
	mark_big_calendar = "126=514,386",
	mark_big_clock = "126=642,386",
	mark_big_knowledge = "126=770,386",
	mark_big_portal = "126=2,514",
	mark_big_chevron1 = "126=130,514",
	mark_big_chevron2 = "126=258,514",
	mark_big_chevron3 = "126=386,514",
	mark_big_shades = "126=514,514",
	-- the moving layers: file, then the colour to multiply it by, then the cover at its strongest spot
	layer = {
		arcane_plasma_1 = { "layer_arcane_plasma_1", 0.555, 0.312, 1.000, spot = { 0.555, 0.312, 1.000, 0.656 } },
		arcane_plasma_2 = { "layer_arcane_plasma_2_own", 1.000, 1.000, 1.000, spot = { 0.816, 0.616, 1.000, 0.698 } },
		arcane_plasma_3 = { "layer_arcane_plasma_3_own", 1.000, 1.000, 1.000, spot = { 0.910, 0.804, 1.000, 0.635 } },
		fel_fire_1 = { "layer_fel_fire_1", 0.206, 1.000, 0.619, spot = { 0.206, 1.000, 0.619, 0.488 } },
		fel_fire_2 = { "layer_fel_fire_2", 0.319, 1.000, 0.654, spot = { 0.319, 1.000, 0.654, 0.693 } },
		fel_fire_3 = { "layer_fel_fire_3_own", 1.000, 1.000, 1.000, spot = { 0.765, 1.000, 0.537, 0.620 } },
		molten_1 = { "layer_molten_1", 1.000, 0.247, 0.115, spot = { 1.000, 0.247, 0.115, 0.616 } },
		molten_2 = { "layer_molten_2", 1.000, 0.549, 0.241, spot = { 1.000, 0.549, 0.241, 0.741 } },
		molten_3 = { "layer_molten_3", 1.000, 0.794, 0.379, spot = { 1.000, 0.794, 0.379, 0.659 } },
		frost_1 = { "layer_frost_1", 0.195, 0.705, 1.000, spot = { 0.195, 0.705, 1.000, 0.556 } },
		frost_2 = { "layer_frost_2", 0.484, 0.851, 1.000, spot = { 0.484, 0.851, 1.000, 0.678 } },
		frost_3 = { "layer_frost_3_own", 1.000, 1.000, 1.000, spot = { 0.871, 0.965, 1.000, 0.600 } },
		liquid_gold_1 = { "layer_liquid_gold_1", 1.000, 0.690, 0.118, spot = { 1.000, 0.690, 0.118, 0.622 } },
		liquid_gold_2 = { "layer_liquid_gold_2_own", 1.000, 1.000, 1.000, spot = { 1.000, 0.843, 0.396, 0.678 } },
		liquid_gold_3 = { "layer_liquid_gold_3_own", 1.000, 1.000, 1.000, spot = { 1.000, 0.961, 0.733, 0.612 } },
		shadow_1 = { "layer_shadow_1", 0.690, 0.400, 1.000, spot = { 0.690, 0.400, 1.000, 0.577 } },
		shadow_2 = { "layer_shadow_2_own", 1.000, 1.000, 1.000, spot = { 0.812, 0.514, 1.000, 0.639 } },
		shadow_3 = { "layer_shadow_3", 0.901, 0.702, 1.000, spot = { 0.901, 0.702, 1.000, 0.502 } },
		midnight_neon_1 = { "layer_midnight_neon_1_own", 1.000, 1.000, 1.000, spot = { 1.000, 0.306, 0.847, 0.540 } },
		midnight_neon_2 = { "layer_midnight_neon_2", 0.243, 0.928, 1.000, spot = { 0.243, 0.928, 1.000, 0.600 } },
		midnight_neon_3 = { "layer_midnight_neon_3_own", 1.000, 1.000, 1.000, spot = { 1.000, 0.492, 0.909, 0.515 } },
		daylight_deluxe_1 = { "layer_daylight_deluxe_1", 0.824, 0.576, 0.000, spot = { 0.824, 0.576, 0.000, 0.247 } },
		daylight_deluxe_2 = { "layer_daylight_deluxe_2", 0.822, 0.567, 0.000, spot = { 0.822, 0.567, 0.000, 0.314 } },
		daylight_deluxe_3 = { "layer_daylight_deluxe_3", 0.811, 0.558, 0.000, spot = { 0.811, 0.558, 0.000, 0.345 } },
		colorblind_safe_1 = { "layer_colorblind_safe_1_own", 1.000, 1.000, 1.000, spot = { 0.359, 0.768, 1.000, 0.527 } },
		colorblind_safe_2 = { "layer_colorblind_safe_2", 0.441, 0.799, 1.000, spot = { 0.441, 0.799, 1.000, 0.565 } },
		colorblind_safe_3 = { "layer_colorblind_safe_3", 1.000, 0.847, 0.190, spot = { 1.000, 0.847, 0.190, 0.528 } },
	},
}
