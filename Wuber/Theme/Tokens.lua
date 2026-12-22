-- Module: Theme.Tokens
-- Purpose: media paths, fonts, sizes, palette (T.C, T.Hex, T.RGB), T.Try, text and fonts (T.SetFont, T.Text,
--   T.Fit, T.MeasureText), textures, nine-slices, pill fills, T.Card.
-- API: W.Theme, T.MEDIA, T.FONTS, T.FONT, T.SIZE, T.WEIGHT, T.SCALE, T.Snap, T.READABLE, T.DrawnSize, T.Hex, T.C, T.C.open, T.C.green, T.RGB, T.RAMP, T.RampRGB, T.Code, T.THEMES, T.THEME_ORDER, T.DEFAULT_THEME, T.ThemeId, T.ThemeInfo, T.ApplyTheme, T.SetTheme, T.OnTheme, T.RegisterBackdrop, T.SetBackdropHidden,
--   T.Try, T.allText, T.RefreshTextUnder, T.RefreshOne, T.RefreshText, T.RefreshTextSoon, T.RefreshPending, T.RefreshWaiting, T.Resized, T.scaleHost,
--   T.REFRESH_CHUNK (script time: a refresh sets the hidden strings again a few each frame), T.RefreshShown, T.layoutHold, T.HoldLayout,
--   T.LayoutsHeld (speed: the refreshes lay each list card out once), T.textEpoch, T.FONT_WAIT, T.WatchFont,
--   T.SetFont, T.LEADING, T.Spacing, T.WorldText, T.OwnFont, T.MeasureText, T.TextWidth,
--   T.FIT, T.fitFails, T.GameWidth, T.FitWidth, T.Box, T.Reserve, T.ReservePending, T.FitReport, T.Fit, T.Lines, T.Text, T.ATLAS, T.SetIcon, T.Tex, T.Icon, T.Circle, Slice:SetColor, Slice:SetShown, Slice:SetAlpha,
--   T.NineSlice, T.Rounded, Pill3:SetColor, Pill3:SetHeight, Pill3:SetShown, T.PillFill, T.Card, T.CORNER,
--   T.SHARE_SHORT, T.SHARE_TALL, T.ScreenSize, T.Roomy, T.ScreenShare ((2.6.5) the share of a small game window a big piece may take),
--   T.GLASS_MAX, T.GLASS_DEFAULT, T.glassK, T.IsLiving, T.GlassSetting, T.GlassPercent, T.Glass, T.RefreshGlass, T.SetGlass ((2.9.1) Glass: see-through card fills under a living skin),
--   T.Look, T.LOOKS, T.LOOK_ORDER ((3.0.0) the look table: how the parts are drawn, by name)
-- Internals: hex, MISSING, method, drawn, Mod.FONT_W (the width table), Mod.ACCENT_W
-- Uses: (none)
-- Later: (none)
-- Events: listens login, On PLAYER_REGEN_ENABLED, On UI_SCALE_CHANGED, On DISPLAY_SIZE_CHANGED; fires FONT_READY, TEXT_SCALE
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
function T.Snap(px)
	px = tonumber(px)
	if not px then return T.SIZE.body end
	for i = 1, #SNAP_UPTO do
		if px <= SNAP_UPTO[i] then return T.SCALE[i] end
	end
	return T.SCALE[#T.SCALE]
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
	if type(c) == "string" then c = T.C[c] end
	if type(c) ~= "table" then c = T.C.white end
	return c[1] or 1, c[2] or 1, c[3] or 1, alpha or c[4] or 1
end

-- (design round 4, F) the chart ramp: ONE violet from faint to strong for every bar and square (an amount is
-- not a price, so no gold). Each step is the violet token at that strength over the card colour, opaque, so a
-- chart square is the same colour on any card. T.RampRGB(i) = r, g, b of step i (1 faintest .. #T.RAMP strongest).
T.RAMP = { 0.18, 0.40, 0.65, 1.0 }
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
	if type(size) == "string" then size = T.SIZE[size] end
	return T.Snap(tonumber(size) or T.SIZE.body)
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
	if type(r) == "table" and tonumber(r.under) and px < r.under then return px + (tonumber(r.by) or 0) end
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
function T.Resized(frame)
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
-- The 2.9.1 login (the window built on first open) left the What's new card's "Read more" as the first Bold words,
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

function T.SetFont(fs, size, weight)
	local px = fontSize(size)
	if type(size) == "string" and not weight then weight = T.WEIGHT[size] end
	-- remembered for fitting: the size asked for (base) and the size drawn now
	if type(fs) == "table" then
		fs.wuberPx, fs.wuberWeight = px, weight or "medium"
		if not fs.wuberFitting then
			fs.wuberBase = px
			fontDirty[fs] = true
		end
		T.allText[fs] = true
		-- (a snap list watching this text asks its lines again: Theme/Forms.lua)
		if T.WordsMoved then T.WordsMoved(fs) end
	end
	-- Arial Narrow runs small next to Inter: a touch larger keeps the layout
	local draw = (type(fs) == "table" and fs.wuberFlat) and px or drawn(px)
	local base = setFile(fs, T.FONT, math.floor(draw * 1.12 + 0.5))
	if not base then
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
	if T.poppins ~= false then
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
local byte = string.byte

-- MeasureText(text, size, weight): how wide the text is in Inter (UI units), a little generous.
-- (the sum of a text's letter widths never changes: kept per weight, so a label redrawn every second with the same
-- words is not added up again letter by letter; forgotten whole at 600 texts, so a clock's texts cannot pile up)
local sums, sumCount = {}, 0
local function measureAt(text, px, weight)
	text = tostring(text or "")
	local tbl = INTER_W[weight or "medium"] or INTER_W.medium
	local kept = sums[tbl]
	local sum = kept and kept[text]
	if sum then return sum * px / 1000 * 1.03 end
	local raw = text
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "WW")
	sum = 0
	local bw = BYTE_W[tbl] -- (localisation: a Chinese, Japanese or Korean character a full square, another non-ASCII one ACCENT_W)
	for i = 1, #text do sum = sum + bw[byte(text, i)] end
	if sumCount >= 600 then sums, sumCount, kept = {}, 0, nil end
	if not kept then
		kept = {}
		sums[tbl] = kept
	end
	kept[raw] = sum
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

-- how many lines the words take in room, drawn at exactly px (S12: the notch never adds a line)
local function lineCount(text, px, weight, room)
	local n, cur = 1, ""
	for word in text:gmatch("%S+") do
		local try = cur == "" and word or (cur .. " " .. word)
		-- (measured as drawn, without MeasureText's 3% of room to spare: a near-full line stays one line)
		if cur ~= "" and measureAt(try, px, weight) / 1.03 > room then n, cur = n + 1, word else cur = try end
	end
	return n
end

-- whether the words fit on `lines` lines of `room`
local function wraps(text, px, weight, room, lines)
	local n, cur = 1, ""
	for word in text:gmatch("%S+") do
		if T.MeasureText(word, px, weight) > room then return false end
		local try = cur == "" and word or (cur .. " " .. word)
		if T.MeasureText(try, px, weight) <= room then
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
	local want, ue = scaleOf(fs) or scaleOf(at) or scaleOf(T.scaleHost), scaleOf(UIParent)
	local s = want and ue and want / ue or 1
	if math.abs(s - (Box.hostScale or 1)) > 0.0001 and Box.host then
		Box.hostScale = s
		pcall(method, Box.host, "SetScale", s)
	end
	local path, size, flags
	if fs then path, size, flags = Try(fs, "GetFont") end
	if not path then
		path, size = T.FONT, math.floor(drawn(px) * 1.12 + 0.5)
		if T.poppins ~= false then path, size = T.FONTS[weight or "medium"] or T.FONTS.medium, drawn(px) end
	end
	pcall(method, p, "SetFont", path, size, flags or "")
	pcall(method, p, "SetText", text)
	local got = tonumber(Try(p, "GetStringWidth")) or 0
	pcall(method, p, "SetText", "")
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
	if T.poppins == false and not live then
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
	T.SetFont(fs, size, weight)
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
function T.NineSlice(frame, name, px, c, layer, sub, out, anchor)
	out = out or 0
	local s = setmetatable({ parts = {} }, Slice)
	local function v(x)
		if x == "c" then return c elseif x == "1-c" then return 1 - c end
		return x
	end
	for k, tc in pairs(NINE) do
		local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
		t:SetTexture(T.MEDIA .. name)
		t:SetTexCoord(v(tc[1]), v(tc[2]), v(tc[3]), v(tc[4]))
		s.parts[k] = t
	end
	local p = s.parts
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
	p.L:SetPoint("TOPLEFT", p.TL, "BOTTOMLEFT")
	p.L:SetPoint("BOTTOMRIGHT", p.BL, "TOPRIGHT")
	p.R:SetPoint("TOPLEFT", p.TR, "BOTTOMLEFT")
	p.R:SetPoint("BOTTOMRIGHT", p.BR, "TOPRIGHT")
	p.M:SetPoint("TOPLEFT", p.TL, "BOTTOMRIGHT")
	p.M:SetPoint("BOTTOMRIGHT", p.BR, "TOPLEFT")
	return s
end

-- A rounded fill on frame. (Design 1) One corner size for the whole app: T.CORNER.radius (14), whatever
-- radius the caller asks for; a frame under T.CORNER.small (28) high gets half its height. The corners
-- follow the frame when it is sized later (OnSizeChanged, OnShow). out: how far the fill reaches outside
-- the frame (an outline): its corners are that much larger. A shape that must keep a radius of its own
-- (the handset, the driver's big button) uses T.NineSlice itself.
T.CORNER = { radius = 14, small = 28, round = 32, window = 7 } -- window: the corner of the window art (Media/winbg.tga), for what must lie inside it (a sheet's dim)
local function cornerFor(h, out)
	local k = T.CORNER
	h = tonumber(h)
	if h and h > 0 and h < k.small then return h / 2 + out end
	return k.radius + out
end
function T.Rounded(frame, colour, radius, layer, sub, out)
	local reach = tonumber(out) or 0
	local s = T.NineSlice(frame, "rounded", cornerFor(Try(frame, "GetHeight"), reach), 0.25, layer or "BACKGROUND", sub or 0, out)
	s:SetColor(colour or "card")
	local function fit(self, _, h)
		local px = cornerFor(h or Try(self, "GetHeight"), reach)
		if px == s.px then return end
		s.px = px
		local p = s.parts
		p.TL:SetSize(px, px)
		p.TR:SetSize(px, px)
		p.BL:SetSize(px, px)
		p.BR:SetSize(px, px)
	end
	fit(frame)
	Try(frame, "HookScript", "OnSizeChanged", fit)
	Try(frame, "HookScript", "OnShow", function(self) fit(self) end)
	return s
end

-- A pill fill (fully round ends) on frame; the caps are half the frame's height.
-- (Design 1) Fully round only up to T.CORNER.round (32) high: a taller one is a rounded rectangle with
-- the app's one corner (its own nine-slice, s.rect, made when first needed; s.capsule says which shape
-- shows). SetHeight chooses, so a fill sized later changes shape with it.
local Pill3 = {}
Pill3.__index = Pill3
local function pillShow(self)
	local on = not self.hidden
	for _, t in ipairs(self.parts) do
		if on and self.capsule then t:Show() else t:Hide() end
	end
	if self.rect then self.rect:SetShown(on and not self.capsule) end
end
function Pill3:SetColor(c, alpha)
	local r, g, b, a = T.RGB(c, alpha)
	-- (2.9.1) a pill fill marked glass (T.Glass) lets a living skin's backdrop through; its words never fade
	if self.glass then a = (tonumber(a) or 1) * (T.glassK or 1) end
	for _, t in ipairs(self.parts) do t:SetVertexColor(r, g, b, a) end
	if self.rect then self.rect:SetColor(c, alpha) end
	self.colour, self.alpha = c, alpha
end
function Pill3:SetHeight(h)
	h = tonumber(h) or 0
	self.parts[1]:SetWidth(h / 2)
	self.parts[3]:SetWidth(h / 2)
	local capsule = h <= T.CORNER.round
	if not capsule and not self.rect then
		self.rect = T.NineSlice(self.frame, "rounded", T.CORNER.radius, 0.25, self.layer, self.sub)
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

function T.PillFill(frame, colour, h, layer, sub)
	local s = setmetatable({ parts = {}, frame = frame, layer = layer or "BACKGROUND", sub = sub or 0 }, Pill3)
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
	return s
end

---------------------------------------------------------------------------
-- Card: one flat rounded panel
---------------------------------------------------------------------------
-- (Design 1) One card: a flat fill with the app's one corner (T.Rounded). No shadow, no border, no gradient,
-- whatever opts ask for. opts: { colour = "card" }; opts.radius, opts.shadow and opts.border are ignored.
-- card.bg is the fill's slice (card.bg:SetColor("line")). card.shadow (unless opts.shadow == false) and
-- card.border (when opts.border is given) are still there for callers, as slices that draw nothing.

function T.Card(parent, w, h, opts)
	opts = opts or {}
	local f = CreateFrame("Frame", nil, parent)
	if w and h then f:SetSize(w, h) end
	if opts.shadow ~= false then f.shadow = setmetatable({ parts = {} }, Slice) end
	if opts.border then f.border = setmetatable({ parts = {} }, Slice) end
	f.bg = T.Rounded(f, opts.colour or "card", T.CORNER.radius, "BACKGROUND", -4)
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

-- Colours named by what they say, beside the older names. They start as today's colours: each IS the older name's table,
-- which T.ApplyTheme rewrites in place, so it follows every theme and the colour-blind switch by itself. (One that gets a
-- colour of its own needs a table of its own first, or it would repaint the older name too.)
T.C.fare, T.C.owed, T.C.founder = T.C.gold, T.C.gold, T.C.gold
T.C.warn, T.C.bad, T.C.danger1, T.C.danger2 = T.C.red, T.C.red, T.C.amber, T.C.red
T.C.good, T.C.waiting, T.C.crossing = T.C.glow, T.C.glow, T.C.accent
T.C.vig, T.C.coupon = T.C.amber, T.C.teal
-- the chart's four steps (T.RampRGB): worked out from the theme's card and accent, so again after every theme change
T.C.ramp1, T.C.ramp2, T.C.ramp3, T.C.ramp4 = { 0, 0, 0, 1 }, { 0, 0, 0, 1 }, { 0, 0, 0, 1 }, { 0, 0, 0, 1 }
local function paintRamp()
	for i = 1, 4 do
		local c = T.C["ramp" .. i]
		c[1], c[2], c[3] = T.RampRGB(i)
	end
end
paintRamp()

-- Every value a look has, with the number the parts are drawn with today. Kinds of value:
--   a colour      a name of T.C; { of = name, by = lighter, to = name, part = 0..1, alpha = } for a shade of one (T.Look
--                 works it out from the theme of that moment); or fixed numbers, where today it is part of a picture
--   .border       a colour, or false for none
--   .alpha .borderAlpha .shadow .shade   strength, 0 (none) to 1
--   .radius .h gap. pad. frame corner    units; glass portal   percent
local TODAY = {
	-- what a player may change. corner: of the glass inside the frame; portal: the light the portal throws on the glass
	glass = 20, frame = 8, corner = 42, portal = 0,
	island = "always", -- "always", "ride" (only while one runs), "off"
	clock = true,
	places = "cards", -- "cards", "list"

	-- card kinds. plain lies flat on its sheet with a thin edge (T.FlatCard: the rows of the driver list); raised is a step
	-- lighter without one (T.Card as it is without a kind); alert is T.AlertCard. A warning, a gold and a founder's card have
	-- no surface of their own today, only their words. The VIG row's sum is still in UI.Rider.Cards (vigPalette): this is it
	-- on a dark theme, to within 0.04.
	["plain.fill"] = "panel", ["plain.alpha"] = 1, ["plain.radius"] = 14, ["plain.border"] = "line", ["plain.borderAlpha"] = 1, ["plain.shadow"] = 0,
	["raised.fill"] = "card", ["raised.alpha"] = 1, ["raised.radius"] = 14, ["raised.border"] = false, ["raised.borderAlpha"] = 0, ["raised.shadow"] = 0,
	["alert.fill"] = "hover", ["alert.alpha"] = 1, ["alert.radius"] = 14, ["alert.border"] = "red", ["alert.borderAlpha"] = 1, ["alert.shadow"] = 0,
	["warn.fill"] = "card", ["warn.alpha"] = 1, ["warn.radius"] = 14, ["warn.border"] = false, ["warn.borderAlpha"] = 0, ["warn.shadow"] = 0,
	["gold.fill"] = "card", ["gold.alpha"] = 1, ["gold.radius"] = 14, ["gold.border"] = false, ["gold.borderAlpha"] = 0, ["gold.shadow"] = 0,
	["vig.fill"] = { of = "panel", to = "gold", part = 0.14 }, ["vig.alpha"] = 0.9, ["vig.radius"] = 14, ["vig.border"] = "gold", ["vig.borderAlpha"] = 0.95, ["vig.shadow"] = 0,
	["founder.fill"] = "panel", ["founder.alpha"] = 1, ["founder.radius"] = 14, ["founder.border"] = "line", ["founder.borderAlpha"] = 1, ["founder.shadow"] = 0,
	["sheet.fill"] = "panel", ["sheet.alpha"] = 1, ["sheet.radius"] = 14, ["sheet.border"] = false, ["sheet.borderAlpha"] = 0, ["sheet.shadow"] = 0,
	["float.fill"] = "panel", ["float.alpha"] = 0.97, ["float.radius"] = 14, ["float.border"] = false, ["float.borderAlpha"] = 0, ["float.shadow"] = 0,

	-- the window. radius: its outside corner, frame and all (corner + frame); edge, edgeLight: the frame and the light line on
	-- it (the numbers the handset's picture was made with); shade: the shadow round it
	["win.radius"] = 50, ["win.edge"] = hex("07060C"), ["win.edgeLight"] = hex("C9C0EE"), ["win.shade"] = 0.75,
	["tabbar.fill"] = "panel", ["tabbar.line"] = "line",
	["island.fill"] = hex("000000"), ["island.radius"] = 10,
	["text.shade"] = 0, -- behind words

	-- buttons (a button up to T.CORNER.round high is fully round, whatever its radius)
	["primary.fill"] = "gold", ["primary.hover"] = "goldLight", ["primary.press"] = "goldPress", ["primary.text"] = "ink", ["primary.radius"] = 14, ["primary.border"] = false,
	["dark.fill"] = "raised", ["dark.hover"] = { of = "raised", by = 0.05 }, ["dark.press"] = "line", ["dark.text"] = "white", ["dark.radius"] = 14, ["dark.border"] = false,
	["ghost.fill"] = { of = "glow", alpha = 0 }, ["ghost.hover"] = { of = "glow", alpha = 0.10 }, ["ghost.press"] = { of = "glow", alpha = 0.18 }, ["ghost.text"] = "glow", ["ghost.radius"] = 14, ["ghost.border"] = false,
	["danger.fill"] = { of = "red", alpha = 0 }, ["danger.hover"] = { of = "red", alpha = 0.10 }, ["danger.press"] = { of = "red", alpha = 0.18 }, ["danger.text"] = "red", ["danger.radius"] = 14, ["danger.border"] = false,
	["violet.fill"] = "accent", ["violet.hover"] = { of = "accent", by = 0.04 }, ["violet.press"] = { of = "accent", by = -0.08 }, ["violet.text"] = "ink", ["violet.radius"] = 14, ["violet.border"] = false,
	["off.fill"] = "card", ["off.text"] = "offText",

	-- sizes. row.h: a row with one line (words make it taller)
	["gap.small"] = 4, ["gap.usual"] = 8, ["gap.big"] = 12, ["pad.page"] = 18, ["pad.card"] = 12,
	["row.h"] = 44, ["main.h"] = 46, ["pill.h"] = 44,
}

-- The four built-in looks, id -> values. Each names only what it draws differently; the rest is TODAY's. Nothing yet.
T.LOOK_ORDER = { "mix", "phone", "glass", "slab" }
local fromToday = { __index = TODAY }
T.LOOKS = {
	mix = setmetatable({}, fromToday), phone = setmetatable({}, fromToday),
	glass = setmetatable({}, fromToday), slab = setmetatable({}, fromToday),
}
local lookNow = "mix" -- the look in force

-- a shade's numbers under the theme of this moment, written into its own table (no garbage: buttons ask at every repaint)
local function shadeNow(v)
	local c, to, by = T.C[v.of], v.to and T.C[v.to], v.by or 0
	for i = 1, 3 do
		local x = c[i]
		if to then x = x + (to[i] - x) * v.part end
		v[i] = math.max(0, math.min(1, x + by))
	end
	v[4] = v.alpha or c[4] or 1
	return v
end

-- T.Look(name) -> the value in force, the player's own change first (today that is only Glass). A colour comes as something
-- T.RGB and every SetColor take: a name where it can (painted again with a new theme by itself), else a table of numbers.
-- Those are the theme's of this moment: ask again at each paint (T.OnTheme), never keep them. A name no look has: nil and a
-- Wuber error, so it fails a test, and in the game the page round it is still drawn.
function T.Look(name)
	if name == "glass" then return T.GlassSetting() end
	local v = T.LOOKS[lookNow][name]
	if v == nil then
		W.Error("T.Look", "no value is called " .. tostring(name))
		return nil
	end
	if type(v) == "table" and v.of then return shadeNow(v) end
	return v
end

local allIcons = setmetatable({}, { __mode = "k" })
local allSlices = setmetatable({}, { __mode = "k" })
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

local origText = T.Text
function T.Text(parent, size, colour, justify, weight, layer)
	local fs = origText(parent, size, colour, justify, weight, layer)
	local col = colour or "white"
	if type(col) == "string" and T.C[col] then fs.wuberColor = col end
	local rawSetColor = fs.SetTextColor
	if type(rawSetColor) == "function" then
		fs.wuberRawSetColor = rawSetColor
		fs.SetTextColor = function(self, r, g, b, a)
			if rgbMatches(r, g, b, a) then
				self.wuberColor, self.wuberAlpha = rgbLast.token, rgbLast.alpha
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
function T.NineSlice(frame, name, px, c, layer, sub, out, anchor)
	local s = origNineSlice(frame, name, px, c, layer, sub, out, anchor)
	allSlices[s] = true
	return s
end

local origPillFill = T.PillFill
function T.PillFill(frame, colour, h, layer, sub)
	local s = origPillFill(frame, colour, h, layer, sub)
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

function T.ApplyTheme(id, force)
	id = T.ThemeId(id)
	if id == T.activeTheme and not force then return id end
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
	T.C.helperGreen = T.C.helperGreen or hex("33E07A")
	paintRamp()
	T.glassK = 1 - T.GlassPercent(id) / 100
	for s in pairs(allSlices) do
		if type(s.colour) == "string" and T.C[s.colour] then pcall(s.SetColor, s, s.colour, s.alpha)
		elseif s.glass and s.colour ~= nil then pcall(s.SetColor, s, s.colour, s.alpha) end
	end
	for p in pairs(allPills) do
		if type(p.colour) == "string" and T.C[p.colour] then pcall(p.SetColor, p, p.colour, p.alpha)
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
			if type(fn) == "function" then pcall(fn, fs, T.RGB(fs.wuberColor, fs.wuberAlpha)) end
		end
	end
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
-- the saved Glass setting (0..40, whole), whatever the look
function T.GlassSetting()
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
	if pct == nil or pct ~= pct then pct = T.GLASS_DEFAULT end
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

W.OnLogin(function() T.ApplyTheme(T.ThemeId()) end)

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
