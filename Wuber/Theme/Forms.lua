-- Module: Theme.Forms
-- Purpose: building blocks of every screen: T.Line, T.Field, T.EdgeFade, T.Scroll, T.Sheet, T.ListButton, T.Para,
--   T.Tag, T.AlertCard, and the list row (design 2): T.RowGroup, group:Row, T.RowHeading. (2.6.0 look) T.FlatCard: the one
--   flat-card look (the fill in the colour of the surface under it, a 1 px "line" edge). T.EdgeFade is the one look for every clipped list (soft top/bottom edges and a thin
--   scroll bar shown while the list can scroll). (3.0.0) T.ItemRow, the row of a driver, a rider, a trip or a crew member, and
--   T.List, rows of data that keep their place.
-- API: T.SoftDisc, T.ItemRow, ItemRow:Set, ItemRow:Fit, ItemRow:Clean, ItemRow:Again, T.List, List:Set, List:Fit, List:Row, List:Again, T.Line, T.Outline, Outline:SetColor, Outline:SetAlpha, Outline:SetShown, T.Field, T.EdgeFade, T.Scroll, T.Sheet, T.SheetCard, T.ListButton, T.ParaLines, T.ParaFit, T.Para, T.Tag, T.AlertCard,
--   T.CutOneLine, T.WholeOnHover, T.RowGroup, T.FlatCard, Group:Row, Group:Layout, Group:LayoutNow, T.RowHeading, T.ROW, Row:SetTitle, Row:SetSub, Row:SetValue, Row:SetShown, Row:Wash, Row:Unwash, Group:Fit
--   T.WholeOnHover(fs, owner): hovering the owner (default: the nearest mouse-taking ancestor up to 3 up, else a hover-only frame over the label) shows the whole text of a one-line label that is cut at that moment, as the first words of the tip card, before the owner's own T.Tip words; T.Fit sets it on every label it finds cut.
-- Internals: wholeOwner, WHOLE_MAX_H, fadeTex, paintFade, measure, BAR, barTex, amounts, paintBar, ROW, rowRoom, rowLayout, rowTip, routed, dress, reduced, FIT, MOT, easeOut, easeIn, run, finish, onGlass, sheetSkin, sheetBed, bedOf, columnIn, watchSight, asKind, toneOf, asks, turned, setControl, fitChip, lay, inView, stay, cue
-- Uses: Theme.Widgets
-- Later: UI.Window (UI.HeadAbove, run time: a sheet with opts.head lifts the header's buttons over its dim while it is up),
--   UI.Secure (UI.Cover: a sheet covers the buttons under it), Theme.Stack (T.TextHeight, T.LineExtra, T.Column, T.Changed,
--   T.Forget), Theme.Flow (T.FitPart, Mod.Need), FX.Effects (the medal and GLOW UP pictures of a chip)
-- Events: listens FONT_READY, TEXT_SCALE; fires (none)
-- Standalone: no
-- Test: tests/theme/forms_test.lua
-- From: Theme.lua 1616-2004 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("Theme.Forms", { "Theme.Widgets" })
local WidgetsMod = W.Mod("Theme.Widgets")
local moved, near, longest, linesIn = WidgetsMod.Moved, WidgetsMod.Near, WidgetsMod.Longest, WidgetsMod.LinesIn
local most, inPlace, relay, tell = WidgetsMod.Most, WidgetsMod.InPlace, WidgetsMod.Relay, WidgetsMod.Tell

local T = W.Theme
local Try = T.Try
local A = T.Animate

---------------------------------------------------------------------------
-- Round four (the driver's screens): fields, scroll areas, bottom sheets, thin lines
---------------------------------------------------------------------------

-- T.Line(parent, colour, alpha, layer): a 1 px texture (place it with SetPoint). colour "hair": the line between two rows, a whole
-- number of the player's pixels tall (T.Hairline), on glass in the look's own colour for it ("hair.line").
local function paintHair(t) t:SetColorTexture(T.RGB(T.GlassWindow() and T.Look("hair.line") or "line")) end
function T.Line(parent, colour, alpha, layer)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	local col = colour or "line"
	if col == "hair" then
		paintHair(t)
		T.OnTheme(t, paintHair)
		return T.Hairline(t, parent)
	end
	local r, g, b, a = T.RGB(col, alpha)
	if not pcall(t.SetColorTexture, t, r, g, b, a) then
		t:SetTexture(T.MEDIA .. "circle")
		t:SetVertexColor(r, g, b, a)
	end
	if type(col) == "string" and T.C[col] and type(T.OnTheme) == "function" then
		t.wuberColor, t.wuberAlpha = col, alpha
		T.OnTheme(t, function(self)
			local cr, cg, cb, ca = T.RGB(self.wuberColor, self.wuberAlpha)
			if not pcall(self.SetColorTexture, self, cr, cg, cb, ca) then
				self:SetVertexColor(cr, cg, cb, ca)
			end
		end)
	end
	return t
end

-- T.Outline(frame, colour, thick): a flat thin outline round a frame (four lines, no glow): the ring round the
-- thing a tip is about. o:SetColor(c, a), o:SetAlpha(a), o:SetShown(on).
local Outline = {}
Outline.__index = Outline
function Outline:SetColor(c, alpha)
	local r, g, b, a = T.RGB(c, alpha)
	for _, t in ipairs(self.parts) do
		if not pcall(t.SetColorTexture, t, r, g, b, a) then t:SetVertexColor(r, g, b, a) end
		t.wuberColor, t.wuberAlpha = c, alpha -- (what the line takes again with another theme)
	end
	self.colour, self.alpha = c, alpha
end
function Outline:SetAlpha(a)
	for _, t in ipairs(self.parts) do t:SetAlpha(a) end
end
function Outline:SetShown(shown)
	for _, t in ipairs(self.parts) do
		if shown then t:Show() else t:Hide() end
	end
end
function T.Outline(frame, colour, thick)
	thick = thick or 2
	local o = setmetatable({ parts = {} }, Outline)
	for i = 1, 4 do o.parts[i] = T.Line(frame, colour or "accent", nil, "OVERLAY") end
	local top, bottom, left, right = o.parts[1], o.parts[2], o.parts[3], o.parts[4]
	top:SetPoint("TOPLEFT", frame, "TOPLEFT")
	top:SetPoint("TOPRIGHT", frame, "TOPRIGHT")
	top:SetHeight(thick)
	bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
	bottom:SetHeight(thick)
	left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -thick)
	left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, thick)
	left:SetWidth(thick)
	right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -thick)
	right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, thick)
	right:SetWidth(thick)
	o.colour = colour or "accent"
	if type(T.OnTheme) == "function" then
		T.OnTheme(o, function(self)
			self:SetColor(self.colour, self.alpha)
		end)
	end
	return o
end

-- (3.0.0) paint(glass) now, and again when the window becomes glass or stops being it (T.GlassWindow): the older cards and the
-- sheets are drawn as before until then, and as a card kind of the look from then on. One paint for each owner, the last given.
-- The soft disc behind an icon of the same colour (disc.wuberTone, else violet), or behind a letter (disc.wuberLetter). A letter has to
-- read over snow in the brightest themes too: its disc shines as much and hides more of what is behind the glass.
function T.SoftDisc(disc)
	local tone = disc.wuberTone or "accent"
	if disc.wuberLetter and not T.IsLight() then
		local r, g, b = T.RGB(tone)
		disc:SetVertexColor(r * 0.6, g * 0.6, b * 0.6, 0.30)
	else
		disc:SetVertexColor(T.RGB(tone, 0.18))
	end
	if disc.wuberLetter and not disc.wuberWatched then -- (no plain token any more, so another theme has to ask here again)
		disc.wuberWatched = true
		T.OnTheme(disc, T.SoftDisc)
	end
end
local softDisc = T.SoftDisc
local function onGlass(owner, paint)
	local was = T.GlassWindow()
	owner.glassKey = owner.glassKey or {}
	paint(was)
	if T.Fades(owner) then T.AfterFade(owner, owner.glassKey, function() paint(T.GlassWindow()) end) end -- (what must not be seen would stay solid)
	T.OnTheme(owner.glassKey, function()
		if T.GlassWindow() == was then return end
		was = not was
		paint(was)
	end)
end

-- T.Field(parent, w, h, opts): an edit box on a dark pill.
-- opts: { justify = "LEFT", max = 32, size = "body", placeholder = text, get = fn() -> text,
--         onCommit = fn(text) (Enter or focus lost, when the text changed; with get the field shows
--           get() again after, without get it keeps what was typed),
--         onChange = fn(text) (every key), onEnter = fn(text) (Enter pressed), onEscape = fn() (after Escape lets go of the keyboard),
--         multi = true (several lines, h is the box; the words follow the cursor), colour = the well's colour }
--         grows = n: a box of several lines grows with its words, from h up to n lines (in a column by itself)
--         maxBytes = n: the most the game takes of it (a chat line is counted in bytes; a letter with an accent is two): what
--           is typed past it is cut after a whole letter
-- On glass it is the look's "field": a quiet box a step out of the page, with a violet ring ("typing") only while it has the keyboard.
-- f.edit, f.hint, f:Sync() (shows get() unless typing), f:Text(), f:SetText(t), f.focused, f:Fit(width).
-- A box with no get is the caller's own (notes, the Messages editor, price, searches):
-- losing focus, Escape and Sync never touch its text, only the placeholder; the caller reads f:Text().
local function cutBytes(text, most)
	if #text <= most then return text end
	local at = most
	while at > 0 and text:byte(at + 1) >= 128 and text:byte(at + 1) < 192 do at = at - 1 end -- (the next byte is the rest of a letter)
	return text:sub(1, at)
end
-- a box that grows (opts.grows) is as tall as its words, from the height it was made with up to that many lines; any other keeps its own
local function fieldFit(f, width)
	if not near(f:GetWidth(), width) then f:SetWidth(width) end
	if not f.grows then return f.ownH or tonumber(f:GetHeight()) or 0 end
	local text, room, n = f:Text(), math.max(1, width - 2 * f.inset), 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do n = n + linesIn(f.hint, line, room) end
	local h = math.max(f.ownH, math.ceil(T.TextHeight(f.hint, math.min(f.grows, math.max(1, n))) + 16))
	if not near(f:GetHeight(), h) then f:SetHeight(h) end
	return h
end
-- the words follow the cursor in a box of several lines, or the player types where nobody sees it
local function followCursor(f, y, tall)
	local eb, view = f.edit, (tonumber(f:GetHeight()) or 0) - 16
	y, tall = -(tonumber(y) or 0), tonumber(tall) or 0
	local at = f.scrolled or 0
	if y < at then at = y elseif y + tall > at + view then at = y + tall - view end
	at = math.max(0, at)
	if at == f.scrolled then return end
	f.scrolled = at
	eb:SetPoint("TOPLEFT", f, "TOPLEFT", f.inset, at - 8)
end
function T.Field(parent, w, h, opts)
	opts = opts or {}
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	-- an inset well: darker than any card it sits on, with a thin edge (violet while typing)
	local well = opts.colour or "well"
	-- the edge on the field, the well on a child just inside it (so the edge shows round it)
	local inner = CreateFrame("Frame", nil, f)
	inner:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
	inner:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
	if opts.multi then
		f.edge = T.Rounded(f, "line", 13, "BACKGROUND", 0)
		f.bg = T.Rounded(inner, well, 12, "BACKGROUND", 0)
	else
		-- (on glass neither shows, the surface below does: they get their pictures when the window stops being glass)
		local unseen = T.GlassWindow() and true or nil
		f.edge = T.PillFill(f, "line", h, "BACKGROUND", 0, nil, unseen)
		-- (the well has the edge's shape: at 34 high a round well stood in an edge with corners)
		f.bg = T.PillFill(inner, well, h > T.CORNER.round and math.max(h - 2, T.CORNER.round + 1) or h - 2, "BACKGROUND", 0, nil, unseen)
	end
	f.inner, f.well, f.ownH, f.grows = inner, well, h, opts.multi and tonumber(opts.grows) or nil
	local eb = CreateFrame("EditBox", nil, inner)
	-- on glass every box has the look's corner, so its words begin where a row's do, in a box of one line and of many
	local function lay(inset)
		f.inset = inset
		eb:SetPoint("TOPLEFT", f, "TOPLEFT", inset, opts.multi and (f.scrolled or 0) - 8 or 0)
		eb:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, opts.multi and 8 or 0)
	end
	lay(opts.multi and 10 or math.floor(h / 2))
	eb:SetAutoFocus(false)
	Try(eb, "SetMultiLine", opts.multi and true or false)
	T.OwnFont(eb)
	T.SetFont(eb, opts.size or "body", "medium")
	eb:SetTextColor(T.RGB("white"))
	if type(T.OnTheme) == "function" then
		T.OnTheme(eb, function(self) self:SetTextColor(T.RGB("white")) end)
	end
	Try(eb, "SetJustifyH", opts.justify or "LEFT")
	if opts.multi then Try(eb, "SetJustifyV", "TOP") end
	Try(eb, "SetMaxLetters", opts.max or opts.maxBytes or 32)
	f.edit = eb
	f.hint = T.Text(inner, opts.size or "body", "off", opts.justify or "LEFT", "regular")
	f.hint:SetPoint("TOPLEFT", eb, "TOPLEFT", 0, 0)
	f.hint:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", 0, 0)
	if opts.multi then
		Try(f.hint, "SetJustifyV", "TOP")
		T.Lines(f.hint, 99)
		Try(inner, "SetClipsChildren", true)
		eb:SetScript("OnCursorChanged", function(_, _, y, _, tall) pcall(followCursor, f, y, tall) end)
	end
	local round = f.wuberPill
	onGlass(f, function(glass)
		f.wuberPill = not glass and round or nil -- (its corner is the look's then, whatever its height)
		if glass and not f.surface then f.surface = T.Surface(f, "field", "BACKGROUND", 0) end
		if f.surface then f.surface:SetShown(glass) end
		f.edge:SetShown(not glass)
		f.bg:SetShown(not glass)
		f.hint:SetTextColor(T.RGB(glass and "quiet" or "off"))
		lay(glass and 12 or opts.multi and 10 or math.floor(h / 2))
	end)
	local function ring(on)
		f.edge:SetColor(on and "accent" or "line")
		if f.surface and T.GlassWindow() then f.surface:SetKind(on and "typing" or "field") end
	end
	local function grown()
		if f.grows and f.wuberIn then relay(f) elseif f.grows then fieldFit(f, tonumber(f:GetWidth()) or 0) end
	end
	f.hint:SetText(opts.placeholder or "")
	local function current()
		if opts.get then
			local ok, t = pcall(opts.get)
			if ok and t ~= nil then return tostring(t) end
		end
		return ""
	end
	function f.Text(self) return Try(eb, "GetText") or "" end
	-- (other words: they stand at the top of the box, however far the ones before were scrolled)
	local function top()
		if not f.scrolled or f.scrolled == 0 then return end
		f.scrolled = 0
		eb:SetPoint("TOPLEFT", f, "TOPLEFT", f.inset, -8)
	end
	function f.SetText(self, t)
		top()
		eb:SetText(t or "")
		if t and t ~= "" then self.hint:Hide() elseif not self.focused then self.hint:Show() end
		grown()
	end
	function f.Sync(self)
		if self.focused then return end
		local t
		if opts.get then
			t = current()
			top()
			eb:SetText(t)
		else
			t = self:Text() -- nothing to show instead: keep what is in the box
		end
		if t == "" and (opts.placeholder or "") ~= "" then self.hint:Show() else self.hint:Hide() end
	end
	local function done(keep)
		if not f.focused then return end
		f.focused = nil
		if keep and opts.onCommit then
			local text = f:Text()
			-- with get: changed from the saved value; without: changed since focus was gained
			local was = opts.get and current() or (f.before or "")
			if text ~= was then
				local ok, err = pcall(opts.onCommit, text)
				if not ok then W.Error("field", err) end
			end
		end
		f:Sync()
	end
	eb:SetScript("OnEditFocusGained", function(self)
		f.focused = true
		f.before = f:Text()
		f.hint:Hide()
		ring(true)
		if not opts.multi then pcall(self.HighlightText, self) end
	end)
	eb:SetScript("OnEditFocusLost", function()
		ring(false)
		local ok, err = pcall(done, true)
		if not ok then W.Error("field", err) end
		if eb.wuberStale then T.RefreshOne(eb) end
	end)
	eb:SetScript("OnEnterPressed", function(self)
		if opts.multi and not opts.enterCommits then return end
		-- onEnter first: losing focus re-syncs a box with get to the saved value, so the
		-- typed text has to be used before ClearFocus
		if opts.onEnter then
			local ok, err = pcall(opts.onEnter, f:Text())
			if not ok then W.Error("field", err) end
		end
		pcall(self.ClearFocus, self)
	end)
	eb:SetScript("OnEscapePressed", function(self)
		f.focused = nil
		pcall(self.ClearFocus, self)
		f:Sync()
		if opts.onEscape then
			local ok, err = pcall(opts.onEscape)
			if not ok then W.Error("field", err) end
		end
	end)
	eb:SetScript("OnTextChanged", function(self, user)
		T.FaceFor(self, f:Text()) -- (a name typed in letters the box's font lacks)
		if not user then return end
		if opts.maxBytes then
			local typed = f:Text()
			local kept = cutBytes(typed, opts.maxBytes)
			if kept ~= typed then
				local at = tonumber(Try(self, "GetCursorPosition")) or #kept
				self:SetText(kept)
				Try(self, "SetCursorPosition", math.min(at, #kept))
			end
		end
		grown()
		if opts.onChange then
			local ok, err = pcall(opts.onChange, f:Text())
			if not ok then W.Error("field", err) end
		end
	end)
	-- a click anywhere on the pill types in it
	f:EnableMouse(true)
	f:SetScript("OnMouseDown", function() if not f.disabled then pcall(eb.SetFocus, eb) end end) -- (disabled: whoever greys the box sets it)
	-- the pill round the box shows the box's own tooltip
	local function fromEdit(key)
		return function()
			local t = eb.wuberTip
			local v = t and t[key]
			if type(v) == "function" then
				local ok, r = pcall(v, eb)
				return ok and r or nil
			end
			return v
		end
	end
	T.Tip(f, fromEdit("title"), fromEdit("text"))
	f:Sync()
	f.Fit, f.flowMin = fieldFit, math.min(w, 80)
	return f
end

-- T.EdgeFade(view, opts) (S6, round 9): the one shared look for every list that clips. view
-- clips its children (EdgeFade turns that on) and gets a soft fade at its bottom edge while there
-- is more below, and at its top edge once scrolled. opts: colour = what is behind the list (a
-- palette name or { r, g, b }; default "black", the window), size = the fade's height (24),
-- content = the frame that holds the rows (default view.content), source = fn() -> offset, max
-- (instead of measuring content against view), lift = how many frame levels above view the fades
-- sit (default 40; a list that other screens open over takes less, so its fades stay under them),
-- bar = false (no scroll bar; by default a thin one shows on the right while the list can scroll),
-- barOn = a frame that does not clip (the bar stands beside the rows, in the room at the page's side, and lies over none of them).
-- (3.0.0) It runs only while something moves, and falls asleep by itself: it wakes when the view, a frame in it or a frame in one
-- of those is placed, sized, shown or hidden, and at the wheel (fd:Wake(): now). A view with nothing in it has nothing that could wake
-- it and is asked 5 times a second. managed = true: its maker wakes it (T.Scroll).
-- Fades sit above the rows, never take the mouse and never scale. Returns fd (also view.edgeFade): fd:Update(), fd.top, fd.bottom (the two textures), fd:Shown("top" or "bottom"), fd:SetColour(c),
-- fd.track, fd.thumb (the scroll bar's textures), fd:BarShown(), fd:Bar() (places the thumb).
local fadeOf, placeOf = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }) -- a watched frame -> its fade, its own SetPoint
local function wakeFade(f)
	local fd = fadeOf[f]
	if fd then fd:Wake() end
end
local function placeWatched(f, ...)
	wakeFade(f)
	return placeOf[f](f, ...)
end
-- the frames whose place or size can change what is above and below, two levels down (a page's frame and the pages in it) -> how
-- many there are. A protected frame is left alone.
local function watchKids(fd, frame, deeper)
	local n = 0
	for _, kid in ipairs({ frame:GetChildren() }) do
		if kid ~= fd.holder then
			n = n + 1
			if not fadeOf[kid] and Try(kid, "IsProtected") ~= true then
				fadeOf[kid], placeOf[kid] = fd, kid.SetPoint
				kid.SetPoint = placeWatched
				for _, event in ipairs({ "OnSizeChanged", "OnShow", "OnHide" }) do Try(kid, "HookScript", event, wakeFade) end
			end
			if deeper then watchKids(fd, kid) end
		end
	end
	return n
end

local function fadeTex(holder, top)
	local t = holder:CreateTexture(nil, "OVERLAY", nil, 7)
	Try(t, "SetColorTexture", 1, 1, 1, 1)
	t:SetPoint(top and "TOPLEFT" or "BOTTOMLEFT", holder, top and "TOPLEFT" or "BOTTOMLEFT", 0, 0)
	t:SetPoint(top and "TOPRIGHT" or "BOTTOMRIGHT", holder, top and "TOPRIGHT" or "BOTTOMRIGHT", 0, 0)
	t:Hide()
	return t
end

-- paints a fade: solid colour at the edge, clear towards the rows (SetGradient with CreateColor, or
-- SetGradientAlpha on older clients, or a flat half-alpha band where neither exists). (3.0.0) On glass nothing has one colour
-- to fade into (T.GlassWindow): there the edge is a soft shade, no more; but on a sheet or a floating card it is that one's colour.
-- In a light theme a shade paler than its card would be a white band across it: there it is, as soft, the colour that lies there
local function bedOf(view)
	if not T.GlassWindow() then return nil end
	for _ = 1, 12 do
		local s = view.wuberSurface
		if s and (s.kind == "sheet" or s.kind == "float") then return s.kind, view end
		view = Try(view, "GetParent")
		if type(view) ~= "table" then return nil end
	end
end
-- the colour a sheet or a floating card has at an edge of the view: it goes from its fill at the top to its low at the foot
local function bedColour(view, card, bed, top)
	local fill, low = T.Look(bed .. ".fill"), T.Look(bed .. ".low")
	if not low then return fill, 0 end
	local a, b, y = tonumber(Try(card, "GetTop")), tonumber(Try(card, "GetBottom")), tonumber(Try(view, top and "GetTop" or "GetBottom"))
	local k = top and 0 or 1
	if a and b and y and a - b > 1 then k = math.floor(math.max(0, math.min(1, (a - y) / (a - b))) * 50 + 0.5) / 50 end
	local r, g, bl = T.RGB(fill)
	local r2, g2, b2 = T.RGB(low)
	return { r + (r2 - r) * k, g + (g2 - g) * k, bl + (b2 - bl) * k }, k
end
-- the colour behind a list on light glass, or on a see-through card on that. The world shines through both: a pale one is reckoned with
-- (over snow and at night the edge then misses the true colour by little)
local PALE = 0.8
local function lightBehind(view, top)
	local g = T.Look(top and "win.top" or "win.low")
	local a = g[4] or 1
	local r, gr, b = PALE + (g[1] - PALE) * a, PALE + (g[2] - PALE) * a, PALE + (g[3] - PALE) * a
	for _ = 1, 12 do
		local s = view.wuberSurface
		if s and s.kind and not s.hidden then
			local c = T.Look(s.kind .. ".alpha")
			local r2, g2, b2 = T.RGB(not top and T.Look(s.kind .. ".low") or T.Look(s.kind .. ".fill"))
			return { r + (r2 - r) * c, gr + (g2 - gr) * c, b + (b2 - b) * c }
		end
		view = Try(view, "GetParent")
		if type(view) ~= "table" then break end
	end
	return { r, gr, b }
end
-- named: the caller said what is behind the list, and that is it. The upper shade is the lighter one: nothing above it is shaded, so a
-- strong one draws a line there. (On light glass the colour is a guess, and a paler band than the glass over the hills is seen at once.)
local function paintFade(t, top, colour, bed, named, view)
	local full = 1
	if bed then colour = bed
	elseif T.GlassWindow() and not named then
		colour, full = T.IsLight() and lightBehind(view, top) or T.Look("text.shade"), top and 0.1 or 0.5
	end
	local r, g, b = T.RGB(colour or "black")
	local lo, hi = top and 0 or full, top and full or 0 -- VERTICAL: min is the bottom, max the top
	local ok = false
	if type(CreateColor) == "function" and t.SetGradient then
		Try(t, "SetVertexColor", 1, 1, 1, 1)
		ok = pcall(t.SetGradient, t, "VERTICAL", CreateColor(r, g, b, lo), CreateColor(r, g, b, hi))
	end
	if not ok and t.SetGradientAlpha then ok = pcall(t.SetGradientAlpha, t, "VERTICAL", r, g, b, lo, r, g, b, hi) end
	if not ok then Try(t, "SetVertexColor", r, g, b, 0.55 * full) end
end

-- how far content is scrolled past view's top, and how far it reaches past view's bottom
local function measure(view, content)
	if not content then return 0, 0 end
	local vt, vb = tonumber(Try(view, "GetTop")), tonumber(Try(view, "GetBottom"))
	local ct, cb = tonumber(Try(content, "GetTop")), tonumber(Try(content, "GetBottom"))
	if not (vt and vb and ct and cb) then return 0, 0 end
	return ct - vt, vb - cb
end

-- the thin scroll bar every clipped list gets with its fades: a faint track on the right
-- edge and a thumb as long as the part in view, placed by how far the list is scrolled. Shown only
-- while the list can scroll; it never takes the mouse (the wheel scrolls) and only moves, never fades.
local BAR = { w = 3, inset = 4, right = 3, minThumb = 18, beside = 8 }
local function barTex(holder, colour, alpha)
	local t = T.Line(holder, colour, alpha, "OVERLAY")
	Try(t, "SetDrawLayer", "OVERLAY", 7)
	t:SetWidth(BAR.w)
	t:Hide()
	return t
end

-- how far the list is scrolled (above), how much more is below, and the view's height
local function amounts(fd)
	local above, below
	if fd.source then
		local off, max = fd.source()
		off, max = tonumber(off) or 0, tonumber(max) or 0
		above, below = off, max - off
	else
		above, below = measure(fd.view, fd.content or fd.view.content)
	end
	return math.max(0, above), math.max(0, below), tonumber(Try(fd.view, "GetHeight")) or 0
end

local function paintBar(fd, above, below, h)
	if not fd.thumb then return end
	local range = above + below
	local track = h - BAR.inset * 2
	local show = range > 1 and track > BAR.minThumb
	if fd.barShown ~= show then
		fd.barShown = show
		fd.track:SetShown(show)
		fd.thumb:SetShown(show)
	end
	if not show then fd.barAt = nil return end
	local th = math.max(BAR.minThumb, math.floor(track * h / (h + range) + 0.5))
	local y = math.floor(BAR.inset + (track - th) * math.min(1, above / range) + 0.5)
	local at = th * 10000 + y
	if at == fd.barAt then return end
	fd.barAt = at
	fd.thumb:SetHeight(th)
	fd.thumb:ClearAllPoints()
	fd.thumb:SetPoint("TOPRIGHT", fd.holder, "TOPRIGHT", fd.barX, -y)
end

function T.EdgeFade(view, opts)
	opts = opts or {}
	Try(view, "SetClipsChildren", true)
	local holder = CreateFrame("Frame", nil, view)
	holder:SetAllPoints(view)
	local fd = { view = view, holder = holder, colour = opts.colour, size = opts.size or 24,
		content = opts.content, source = opts.source, lift = tonumber(opts.lift) or 40, wait = 0, still = 0 }
	fd.top, fd.bottom = fadeTex(holder, true), fadeTex(holder, false)
	if opts.bar ~= false then
		local on = opts.barOn or holder
		fd.barX = opts.barOn and BAR.beside or -BAR.right
		fd.track = barTex(on, "white", 0.08)
		fd.track:SetPoint("TOPRIGHT", holder, "TOPRIGHT", fd.barX, -BAR.inset)
		fd.track:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", fd.barX, BAR.inset)
		fd.thumb = barTex(on, "muted", 0.7)
	end
	function fd.SetColour(self, c)
		self.colour = c
		local bed, card = bedOf(view)
		self.bed, self.bedCard = bed, card
		local high, low
		if bed then
			high, self.bedHigh = bedColour(view, card, bed, true)
			low, self.bedLow = bedColour(view, card, bed, false)
		end
		paintFade(self.top, true, self.colour, high, c ~= nil, view)
		paintFade(self.bottom, false, self.colour, low, c ~= nil, view)
	end
	function fd.Bar(self)
		paintBar(self, amounts(self))
	end
	function fd.BarShown(self)
		return self.thumb and self.thumb:IsShown() and true or false
	end
	function fd.Shown(self, edge)
		local t = edge == "top" and self.top or self.bottom
		return t:IsShown() and true or false
	end
	-- the bar between two 0.2 s updates (it follows a smooth scroll every frame): it asks only the list's own
	-- offset (the source), and paints only when the offset or the range moved; the view's height is the one the
	-- last update read. A list with no source (T.Scroll) paints its bar itself each time it moves (place).
	function fd.Follow(self)
		if not (self.source and self.viewH) then return end
		local off, max = self.source()
		off, max = tonumber(off) or 0, tonumber(max) or 0
		if off == self.fOff and max == self.fMax then return end
		self.fOff, self.fMax = off, max
		paintBar(self, math.max(0, off), math.max(0, max - off), self.viewH)
	end
	function fd.Update(self)
		local lvl = tonumber(Try(view, "GetFrameLevel")) or 1
		if (tonumber(Try(holder, "GetFrameLevel")) or 0) ~= lvl + self.lift then Try(holder, "SetFrameLevel", lvl + self.lift) end
		local above, below, h = amounts(self)
		self.viewH = h
		self._lastAbove, self._lastBelow, self._lastH = above, below, h
		if self.source then self.fOff, self.fMax = above, above + below end
		paintBar(self, above, below, h)
		local size = math.max(4, math.min(self.size, math.floor(h / 4)))
		-- written only when they change (only this function writes the two textures' height and shown state)
		if self.fadeH ~= size then
			self.fadeH = size
			self.top:SetHeight(size)
			self.bottom:SetHeight(size)
		end
		local topOn, botOn = above > 1, below > 1
		if self.bed and (topOn or botOn) then -- (it stands elsewhere on its card now: that has another colour there)
			local _, high = bedColour(view, self.bedCard, self.bed, true)
			local _, low = bedColour(view, self.bedCard, self.bed, false)
			if high ~= self.bedHigh or low ~= self.bedLow then self:SetColour(self.colour) end
		end
		if self.topOn ~= topOn then
			self.topOn = topOn
			self.top:SetShown(topOn)
		end
		if self.botOn ~= botOn then
			self.botOn = botOn
			self.bottom:SetShown(botOn)
		end
	end
	fd:SetColour(fd.colour)
	if type(T.OnTheme) == "function" then
		T.OnTheme(fd, function(self) self:SetColour(self.colour) end)
	end
	local function onEdgeUpdate(_, elapsed)
		if fd.thumb then pcall(fd.Follow, fd) end
		fd.wait = fd.wait - (tonumber(elapsed) or 0)
		if fd.wait <= 0 then
			fd.wait = 0.2
			local prevA, prevB, prevH = fd._lastAbove, fd._lastBelow, fd._lastH
			pcall(fd.Update, fd)
			if fd.dragging or prevA ~= fd._lastAbove or prevB ~= fd._lastBelow or prevH ~= fd._lastH then
				fd.still = 0
				return
			end
			fd.still = fd.still + 1
			-- (a list whose maker does not wake it: still for two looks, 0.2 s apart, since a list says how far it reaches only after its frames are sized)
			if opts.managed or (fd.still >= 2 and watchKids(fd, view, true) > 0) then holder:SetScript("OnUpdate", nil) end
		end
	end
	function fd.Wake(self)
		self.wait, self.still = 0, 0
		if not holder:GetScript("OnUpdate") then
			holder:SetScript("OnUpdate", onEdgeUpdate)
		end
	end
	Try(view, "HookScript", "OnMouseWheel", function() fd:Wake() end)
	Try(view, "HookScript", "OnSizeChanged", function() fd:Wake() end)
	Try(view, "HookScript", "OnShow", function() fd:Wake() end)
	holder:SetScript("OnUpdate", onEdgeUpdate)
	view.edgeFade = fd
	return fd
end

-- (look 2.6, whole rows) What a list's rows are, for T.Scroll's snapping: the content's shown children and words, each as
-- { top, bottom } in content units from the content's top. A frame that holds rows of its own (T.RowGroup: snapRows) gives
-- its shown rows instead of itself; a frame that spans two or more rows stacked inside it (the card behind a list's rows) is only
-- their backdrop and gives nothing; rows that overlap are one (the words and the count on one line).
local function packKids(fr) return { fr:GetChildren() } end
local function packRegs(fr) return { fr:GetRegions() } end

local function collectRows(c, view)
	local ct = tonumber(Try(c, "GetTop"))
	if not ct then return nil, 1 end
	local atoms = {}
	local unplaced = 0 -- shown frames and words the client has not placed yet (asked again at the next s:Snap)
	-- a row's extent is its own box and the words in it that spill out of it (a label that wraps to a second line under its
	-- card's edge): a row is whole only when all its words are. A FontString's ink: its own box, and the lines that spill out of it (words drawn in the middle of a box that holds two lines)
	local function ink(r, rt, rb)
		if not (rt and rb) then
			rt, rb = tonumber(Try(r, "GetTop")), tonumber(Try(r, "GetBottom"))
		end
		if not (rt and rb) then return nil end
		local sh = tonumber(Try(r, "GetStringHeight"))
		if sh and sh > rt - rb + 0.5 then
			local pad = (sh - (rt - rb)) / 2
			rt, rb = rt + pad, rb - pad
		end
		return rt, rb
	end
	local function reach(fr, depth, t, b)
		if depth < 5 then
			local okK, kids = pcall(packKids, fr)
			if okK and kids then
				for _, k in ipairs(kids) do
					if Try(k, "IsShown") == true then t, b = reach(k, depth + 1, t, b) end
				end
			end
		end
		local okR, regs = pcall(packRegs, fr)
		if okR and regs then
			for _, r in ipairs(regs) do
				if type(r.GetText) == "function" and Try(r, "IsShown") == true and tostring(Try(r, "GetText") or "") ~= "" then
					local rt, rb = ink(r)
					if rt then t, b = math.max(t, rt), math.min(b, rb) end
				end
			end
		end
		return t, b
	end
	local add
	-- a card of two or more rows stacked in it (the riders who left, the ones who owe): its own rows are the rows
	-- (a card laid out by T.Column holds the column, and that the frame with the rows in it: a frame's only child is asked for it)
	local function stacked(fr, deep)
		local okK, kids = pcall(packKids, fr)
		local spans, shown, only = {}, 0, nil
		if okK and kids then
			for _, k in ipairs(kids) do
				if Try(k, "IsShown") == true then
					shown, only = shown + 1, k
					local kt, kb = tonumber(Try(k, "GetTop")), tonumber(Try(k, "GetBottom"))
					if kt and kb and kt - kb >= 20 then spans[#spans + 1] = { kt, kb } end
				end
			end
		end
		table.sort(spans, function(a, b) return a[1] > b[1] end)
		local n, floor = 0, nil
		for _, sp in ipairs(spans) do
			if not floor or sp[1] <= floor + 0.5 then n = n + 1 floor = sp[2] end
		end
		if shown == 1 and (deep or 0) < 2 then return stacked(only, (deep or 0) + 1) end
		return n >= 2
	end
	-- a frame taller than the whole view (a card of several rows in a short window) cannot be whole in it: its own rows and words
	-- are the rows then; so are a stacked card's when it is more than half the view (it would leave the view half empty
	-- when it did not fit under what is above it)
	local function addInside(fr, depth)
		local okK, kids = pcall(packKids, fr)
		if okK and kids then
			for _, k in ipairs(kids) do
				if Try(k, "IsShown") == true then add(k, depth + 1) end
			end
		end
		local okR, regs = pcall(packRegs, fr)
		if okR and regs then
			for _, r in ipairs(regs) do
				if type(r.GetText) == "function" and Try(r, "IsShown") == true and tostring(Try(r, "GetText") or "") ~= "" then add(r, depth + 1) end
			end
		end
	end
	function add(fr, depth)
		depth = depth or 0
		local t, b = tonumber(Try(fr, "GetTop")), tonumber(Try(fr, "GetBottom"))
		if not (t and b) then unplaced = unplaced + 1 return end
		if t - b <= 1 then return end
		if type(fr.GetText) == "function" and Try(fr, "GetObjectType") == "FontString" then
			local rt, rb = ink(fr, t, b)
			if rt then t, b = math.max(t, rt), math.min(b, rb) end
		elseif (view or 0) > 1 and depth < 3 and (t - b > view + 0.5 or (t - b > view * 0.5 and stacked(fr))) then
			addInside(fr, depth)
			return
		else
			t, b = reach(fr, 0, t, b)
		end
		atoms[#atoms + 1] = {
			top = math.floor((ct - t) * 100 + 0.5) / 100,
			bottom = math.floor((ct - b) * 100 + 0.5) / 100,
		}
	end
	local okC, kids = pcall(packKids, c)
	if okC and kids then
		for _, f in ipairs(kids) do
			if Try(f, "IsShown") == true then
				if f.snapRows and type(f.rows) == "table" then
					for _, row in ipairs(f.rows) do
						if Try(row, "IsShown") == true then add(row) end
					end
				else
					add(f)
				end
			end
		end
	end
	local okR, regs = pcall(packRegs, c)
	if okR and regs then
		for _, r in ipairs(regs) do
			if type(r.GetText) == "function" and Try(r, "IsShown") == true and tostring(Try(r, "GetText") or "") ~= "" then add(r) end
		end
	end
	local keep = {}
	for i, a in ipairs(atoms) do
		local inside = {}
		for j, b in ipairs(atoms) do
			if i ~= j and b.top >= a.top - 0.5 and b.bottom <= a.bottom + 0.5 then inside[#inside + 1] = b end
		end
		local backdrop = false
		for _, b in ipairs(inside) do
			for _, d in ipairs(inside) do
				if b.bottom <= d.top + 0.5 and b ~= d then backdrop = true end
			end
		end
		if not backdrop then keep[#keep + 1] = a end
	end
	return keep, unplaced
end

-- sorted by top, overlapping ones joined
local function joinRows(list)
	local rows = {}
	for _, r in ipairs(list or {}) do rows[#rows + 1] = { top = r.top, bottom = r.bottom } end
	table.sort(rows, function(a, b) return a.top < b.top end)
	local out = {}
	for _, r in ipairs(rows) do
		local last = out[#out]
		if last and r.top < last.bottom - 0.5 then
			last.bottom = math.max(last.bottom, r.bottom)
		else
			out[#out + 1] = r
		end
	end
	return out
end

-- (speed, whole rows) The layout-changed signal of a snap list. Reading the rows (collectRows) asks the client where every
-- shown frame and text of the content is: on the driver console, drawn again about 1.5 times a second, that was about a
-- third of a driving window's work, and almost every time the answer was the one before. So every frame and text in the
-- content is watched. Its own methods that move or size it (and add to it, or change how its words are drawn) are wrapped,
-- and each wrapper notes what it was asked for (shown or hidden too); a shown text's words are read as they are (a Theme
-- label's from what it keeps, T.Text). At s:Snap() the
-- values are held against the ones the last reading was made with (net: a Hide and a Show again in one redraw is no
-- change), and the rows are read again only when one differs: shown or hidden, an anchor or size set to another value, a
-- frame or text added or moved in, a text's words changed and so did their height (or whether there are any), a method
-- put in place of a wrapper, or the view's size. A list whose layout changed reads it at once; one whose layout did not
-- keeps the stops it would read again. s:LayoutChanged() makes the next s:Snap() read the rows whatever was noted.
-- A list that holds a protected frame, or a frame anchored to a frame outside the list, reads every time, as before.
local watchOf = setmetatable({}, { __mode = "k" }) -- an object of a watched content -> its record
local WATCH_FRAME = { "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetHeight", "SetWidth", "SetSize", "SetScale",
	"SetParent", "CreateFontString", "SetFontString", "SetFormattedText" }
local WATCH_TEXT = { "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetHeight", "SetWidth", "SetSize", "SetScale",
	"SetParent", "SetFormattedText", "SetWordWrap", "SetMaxLines", "SetSpacing",
	"SetNonSpaceWrap", "SetTextHeight", "SetIndentedWordWrap" }
local WRAP = {}
-- the record of self, noted as touched since the last reading
local function touch(self)
	local r = watchOf[self]
	if r then r.ws.pend[self] = true end
	return r
end
-- the method a wrapper stands in for: the object's own (a Theme label's SetWidth), or its kind's, which every object of the
-- kind shares (kept once per kind, not per object)
local KIND = {} -- object type -> method name -> the client's method
local function prevOf(self, r, name)
	local f = r and ((r.prev and r.prev[name]) or (r.kind and r.kind[name]))
	if f then return f end
	local kind = KIND[tostring(Try(self, "GetObjectType"))]
	return kind and kind[name] or nil
end
WRAP.Show = function(self, ...)
	local r = touch(self)
	if r then r.shown = true end
	return prevOf(self, r, "Show")(self, ...)
end
WRAP.Hide = function(self, ...)
	local r = touch(self)
	if r then r.shown = false end
	return prevOf(self, r, "Hide")(self, ...)
end
WRAP.SetShown = function(self, on, ...)
	local r = touch(self)
	if r then r.shown = on and true or false end
	return prevOf(self, r, "SetShown")(self, on, ...)
end
-- an anchor on a frame outside this list (it moves on its own): the list reads every time while it has one
local inList -- (below)
local function anchorTo(r, rel)
	if not inList(r.ws, rel) then r.ws.outside[r.obj] = true end
end
local function setAnchor(r, p, a, b, x, y)
	local pts = r.pts
	if not pts then
		pts = {}
		r.pts = pts
	end
	local o = pts[p]
	if o then
		o[1], o[2], o[3], o[4], o[5] = a, b, x, y, r.ce
	else
		pts[p] = { a, b, x, y, r.ce }
	end
	anchorTo(r, a)
end
WRAP.SetPoint = function(self, p, a, b, x, y, ...)
	local r = touch(self)
	if r then setAnchor(r, tostring(p), a, b, x, y) end
	return prevOf(self, r, "SetPoint")(self, p, a, b, x, y, ...)
end
WRAP.SetAllPoints = function(self, rel, ...)
	local r = touch(self)
	if r then setAnchor(r, "ALL", rel, ...) end
	return prevOf(self, r, "SetAllPoints")(self, rel, ...)
end
WRAP.ClearAllPoints = function(self, ...)
	local r = touch(self)
	if r then
		r.ce = r.ce + 1 -- every anchor set before is gone unless it is set again
		if not r.pts then r.pts = {} end
	end
	return prevOf(self, r, "ClearAllPoints")(self, ...)
end
WRAP.SetHeight = function(self, h, ...)
	local r = touch(self)
	if r then r.h = h end
	return prevOf(self, r, "SetHeight")(self, h, ...)
end
WRAP.SetWidth = function(self, w, ...)
	local r = touch(self)
	if r then
		if r.w ~= w then r.words = true end -- (a text's words may wrap to another number of lines)
		r.w = w
	end
	return prevOf(self, r, "SetWidth")(self, w, ...)
end
WRAP.SetSize = function(self, w, h, ...)
	local r = touch(self)
	if r then
		if r.w ~= w then r.words = true end
		r.w, r.h = w, h
	end
	return prevOf(self, r, "SetSize")(self, w, h, ...)
end
-- how the words are drawn: their height is asked at the next reading
for _, name in ipairs({ "SetFormattedText", "SetWordWrap", "SetMaxLines", "SetSpacing",
	"SetNonSpaceWrap", "SetTextHeight", "SetIndentedWordWrap" }) do
	WRAP[name] = function(self, ...)
		local r = touch(self)
		if r then r.words = true end
		return prevOf(self, r, name)(self, ...)
	end
end
-- what the frame holds, or where it hangs: read again
for _, name in ipairs({ "SetScale", "SetParent", "CreateFontString", "SetFontString" }) do
	WRAP[name] = function(self, ...)
		local r = touch(self)
		if r then r.moved = true end
		return prevOf(self, r, name)(self, ...)
	end
end

-- (Theme/Tokens.lua T.SetFont, the one way a font is set) a text drawn in another font or size: its lines are asked again
function T.WordsMoved(fs)
	local r = watchOf[fs]
	if r then
		r.words = true
		r.ws.pend[fs] = true
	end
end

-- a text's mark for the rows: whether it has words (now: they were just asked), and how tall they are drawn
local function wordsMark(fs, now)
	if now == nil then now = Try(fs, "GetText") end
	if tostring(now or "") == "" then return -1 end
	return math.floor((tonumber(Try(fs, "GetStringHeight")) or 0) * 100 + 0.5)
end

-- watch one object for the list ws (fresh: the new ones are added to it; ty: what it is, when that is known); nil when it is
-- another list's
local function watchOne(ws, obj, names, fresh, ty)
	local r = watchOf[obj]
	if r and r.ws ~= ws then return nil end -- (another list's, moved here: that one is not watched for this list)
	if not r then
		r = { ws = ws, obj = obj, names = names, ce = 0 }
		r.shown = Try(obj, "IsShown") == true
		r.cshown = r.shown
		watchOf[obj] = r
		ws.objs[obj] = r
		if fresh then fresh[#fresh + 1] = obj end
	end
	if not r.wrapped then
		-- (once: a method put in place of a wrapper later may call it, so it is never wrapped again; the list reads every
		-- time while it is there, layoutChanged). A method of the object's own is kept on its record, the client's once per kind.
		r.wrapped = true
		ty = ty or tostring(Try(obj, "GetObjectType"))
		local kind = KIND[ty]
		if not kind then
			kind = {}
			KIND[ty] = kind
		end
		r.kind = kind
		local rawget, type = rawget, type -- (this loop is the dearest part of a long list's first draw)
		for i = 1, #names do
			local name = names[i]
			local cur, wrap = obj[name], WRAP[name]
			if cur ~= wrap and type(cur) == "function" then
				local usual = kind[name]
				if (usual == cur or usual == nil) and rawget(obj, name) == nil then
					if usual == nil then kind[name] = cur end
				else
					r.prev = r.prev or {}
					r.prev[name] = cur
				end
				obj[name] = wrap
			end
		end
	end
	return r
end

-- whether rel, a frame something in the list is anchored to, is in the list. A texture of a frame in the list (a label
-- centred on its pill's fill) is watched from then on, as a text is (its own anchors are checked the same way).
local WATCH_ART = { "SetPoint", "ClearAllPoints", "SetAllPoints", "SetHeight", "SetWidth", "SetSize", "SetScale", "SetParent" }
function inList(ws, rel, depth)
	if rel == nil or rel == ws.content then return true end
	if type(rel) ~= "table" then return false end
	local q = watchOf[rel]
	if q then return q.ws == ws end
	if (depth or 0) > 4 or type(rel.GetParent) ~= "function" or type(rel.GetText) == "function" or Try(rel, "GetObjectType") ~= "Texture" then
		return false
	end
	local p = Try(rel, "GetParent")
	local pr = p ~= nil and watchOf[p]
	if not (pr and pr.ws == ws) then return false end
	watchOne(ws, rel, WATCH_ART)
	for i = 1, tonumber(Try(rel, "GetNumPoints")) or 0 do
		local okP, _, to = pcall(rel.GetPoint, rel, i)
		if okP and not inList(ws, to, (depth or 0) + 1) then ws.outside[rel] = true end
	end
	return true
end

-- watch every frame and text under c (the ones already watched are passed by); false when one cannot be (protected)
local function watchTree(ws, c)
	local fine = true
	local fresh = {}
	local function wrapOn(obj, names, ty) return watchOne(ws, obj, names, fresh, ty) end
	local function walk(f, depth, isContent)
		local known = watchOf[f]
		if not known and not isContent and Try(f, "IsProtected") then fine = false return end
		local r = wrapOn(f, isContent and { "CreateFontString" } or WATCH_FRAME)
		if not r then fine = false return end
		r.frame = true
		-- (how many it has is how many it gives: asked for by itself only where they are not fetched)
		local nr = known and (tonumber(Try(f, "GetNumRegions")) or 0) or nil
		local okR, regs = false, nil
		if not (known and r.nr == nr) then okR, regs = pcall(packRegs, f) end
		r.nr = nr or (okR and #regs) or 0
		if okR and regs then
			for _, g in ipairs(regs) do
				if type(g.GetText) == "function" then
					local gr = wrapOn(g, WATCH_TEXT, "FontString") -- (no other region has words)
					if not gr then
						fine = false
					elseif gr.mark == nil then
						gr.mark = false -- (its words are read once, by markTexts, right after this)
					end
				end
			end
		end
		local okK, kids = false, nil
		if depth < 12 then okK, kids = pcall(packKids, f) end
		r.nk = okK and #kids or tonumber(Try(f, "GetNumChildren")) or 0
		if okK then
			for _, k in ipairs(kids) do walk(k, depth + 1) end
		end
	end
	walk(c, 0, true)
	-- anchors set before it was watched: one on a frame outside the list makes the list read every time (until it is set again)
	for _, obj in ipairs(fresh) do
		if obj ~= c then
			for i = 1, tonumber(Try(obj, "GetNumPoints")) or 0 do
				local okP, _, rel = pcall(obj.GetPoint, obj, i)
				if okP and not inList(ws, rel) then ws.outside[obj] = true end
			end
		end
	end
	return fine
end

-- (at a reading) every watched text's words and mark become the ones drawn now: a text whose width comes from its anchors
-- (left and right on a row) wraps to other lines when the row, the card or the window changes width, and its own width
-- method is never called then; the mark kept from before would make a later change back to that old height look like none
local function markTexts(ws)
	for obj, r in pairs(ws.objs) do
		if r.mark ~= nil then
			local t, now = obj.wuberText, nil
			if t == nil then now = Try(obj, "GetText") t = now end
			r.text, r.words, r.mark = t, false, wordsMark(obj, now)
		end
	end
end

-- whether anything the rows are read from changed since the last reading; the values now become the ones read
local function layoutChanged(ws)
	local changed = false
	for obj in pairs(ws.pend) do
		ws.pend[obj] = nil
		local r = watchOf[obj]
		if r then
			if r.moved then changed, r.moved = true, false end
			if r.shown ~= r.cshown then changed, r.cshown = true, r.shown end
			if r.h ~= r.ch then changed, r.ch = true, r.h end
			-- (a text's width moves nothing up or down by itself: only the lines it wraps to, which its mark holds)
			if r.w ~= r.cw then
				if r.mark == nil then changed = true end
				r.cw = r.w
			end
			local pts = r.pts
			if pts then
				local cpts = r.cpts
				if not cpts then
					cpts = {}
					r.cpts = cpts
					changed = true -- (the anchors it had before the first one noted are not known)
				end
				for p, o in pairs(pts) do
					if o[5] ~= r.ce then
						pts[p] = nil -- cleared and not set again
					else
						local q = cpts[p]
						if not q then
							cpts[p] = { o[1], o[2], o[3], o[4] }
							changed = true
						elseif q[1] ~= o[1] or q[2] ~= o[2] or q[3] ~= o[3] or q[4] ~= o[4] then
							q[1], q[2], q[3], q[4] = o[1], o[2], o[3], o[4]
							changed = true
						end
					end
				end
				for p in pairs(cpts) do
					if not pts[p] then cpts[p] = nil changed = true end
				end
			end
		end
	end
	for obj, r in pairs(ws.objs) do
		-- a shown text's words as they are now, by whatever path they were set (a Theme label keeps them: T.Text)
		if r.mark ~= nil and r.shown then
			local t, now = obj.wuberText, nil
			if t == nil then now = Try(obj, "GetText") t = now end
			if t ~= r.text or r.words then
				r.text, r.words = t, false
				local m = wordsMark(obj, now)
				if m ~= r.mark then changed, r.mark = true, m end
			end
		end
		-- a frame or text added to a shown frame, or moved in from elsewhere (a hidden one's are read when it is shown)
		if r.frame and r.shown and ((tonumber(Try(obj, "GetNumChildren")) or 0) ~= r.nk or (tonumber(Try(obj, "GetNumRegions")) or 0) ~= r.nr) then
			changed = true
		end
		-- a method put in place of a wrapper (it may call the wrapper; it is not wrapped again), or the wrapper taken off: read every
		-- time. (rawget: a wrapper is a field of the object itself. Most names on the list are methods this kind of object does not
		-- have, and the client is never asked for one of those)
		for _, name in ipairs(r.names) do
			local cur = rawget(obj, name)
			if cur ~= WRAP[name] and (cur ~= nil or r.kind[name] or r.prev and r.prev[name]) then changed = true end
		end
	end
	-- an anchor outside the list that is no longer there, or whose frame is now in the list
	for obj in pairs(ws.outside) do
		local r, still = watchOf[obj], false
		local pts = r and r.pts
		if pts then
			for _, o in pairs(pts) do
				if o[5] == r.ce and not inList(ws, o[1]) then still = true end
			end
		end
		if still or not pts then changed = true else ws.outside[obj] = nil end
	end
	return changed
end

-- a snap list's watch: nil for a plain list
local function newWatch(c)
	return { content = c, objs = setmetatable({}, { __mode = "k" }), pend = setmetatable({}, { __mode = "k" }),
		outside = setmetatable({}, { __mode = "k" }), fine = false, view = nil, width = nil, again = true }
end

-- T.Scroll(parent, opts): a clipped area that scrolls its content with the mouse wheel (smoothly),
-- with T.EdgeFade's soft edges (opts: EdgeFade's colour, size and lift).
-- s.content (put things on it), s:SetContentHeight(h), s:ScrollTo(y, instant), s.offset, s.edgeFade.
-- opts.snap = true (look 2.6, whole rows): a list that never shows a row cut at its bottom or its top edge. The view's clip
-- (s.clip, inside s, which keeps its whole height) ends on the bottom of the last row that fits whole from the top
-- (the few pixels left stay empty), the page rests at the top of a row, the wheel moves a row at a time, and the last row
-- is always reachable. s:SetRows(list) gives the rows ({ top, bottom } from the content's top); s:Snap() reads them from
-- the content (collectRows; a frame taller than the whole view, or a card of stacked rows over half of it, gives its own rows
-- instead); SetRows(nil) is a plain list again.
-- A row that is still taller than the view is cut, as it must be.
-- Only the clip's own bottom edge moves (nothing is anchored to it, no frame moves or resizes), so it is as safe in a fight as out of it.
-- opts.sleeps = true (3.0.0): no OnUpdate script at all while it stands still (T.List).
local SNAP_MARGIN = 12 -- a row that starts this close to the page's top is whole at offset 0
function T.Scroll(parent, opts)
	local s = CreateFrame("Frame", nil, parent)
	Try(s, "SetClipsChildren", true)
	s:EnableMouseWheel(true)
	local snapOn = opts and opts.snap and true or false
	local clip = s
	if snapOn then
		clip = CreateFrame("Frame", nil, s)
		clip:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
		clip:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 0, 0)
		Try(clip, "SetFrameLevel", tonumber(Try(s, "GetFrameLevel")) or 1)
		Try(clip, "SetClipsChildren", true)
		s.clip = clip
	end
	local c = CreateFrame("Frame", nil, clip)
	c:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
	c:SetPoint("RIGHT", s, "RIGHT", 0, 0)
	c:SetHeight(10)
	s.content = c
	s.offset, s.target, s.max = 0, 0, 0
	local fd = T.EdgeFade(clip, { colour = opts and opts.colour, size = opts and opts.size, lift = opts and opts.lift, content = c,
		managed = true, barOn = opts and opts.barOn, source = snapOn and function() return s.offset, s.max end or nil })
	s.edgeFade = fd -- (a snap list: the fade is also on s.clip, the frame that clips)
	local rows, stops, maxStop, spare, glide
	local sleeps = opts and opts.sleeps -- (3.0.0) no OnUpdate at all while it stands still (T.List)
	local function fullH() return tonumber(Try(s, "GetHeight")) or 0 end
	-- the clip's bottom edge: spare px above the view's own bottom (0: the whole view)
	local function setSpare(n)
		n = (n and n > 0.5) and n or 0
		if n == spare then return end
		spare = n
		clip:ClearAllPoints()
		clip:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
		clip:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 0, n)
	end
	-- anchoredAt: the offset the content is anchored at (only place() moves it after this). quiet: the caller updates
	-- the fades itself right after.
	local anchoredAt = 0
	local function place(y, quiet)
		s.offset = y
		if anchoredAt ~= y then
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", s, "TOPLEFT", 0, y)
			c:SetPoint("RIGHT", s, "RIGHT", 0, 0)
			anchoredAt = y
		end
		if not quiet then pcall(fd.Update, fd) end
	end
	-- the stops: where the page may rest (the top of a row; 0 for the first), and the last one worth reaching (from there the
	-- last row is whole)
	local function build(full)
		stops = { 0 }
		for _, r in ipairs(rows) do
			if r.top > SNAP_MARGIN and r.top > stops[#stops] + 0.5 then stops[#stops + 1] = r.top end
		end
		local last = rows[#rows].bottom
		local at = #stops
		for i = 1, #stops do
			if last - stops[i] <= full + 0.5 then at = i break end
		end
		maxStop = at
		s.max = stops[at]
	end
	local function stopIndex(y)
		local at = 1
		for i = 1, maxStop do
			if stops[i] <= y + 0.5 then at = i end
		end
		return at
	end
	-- the height of the whole rows that fit from the stop y; nil: no whole row fits (the first is taller than the view)
	local function heightAt(y, full)
		local h
		for _, r in ipairs(rows) do
			if r.top >= y - 0.5 then
				if r.bottom - y <= full + 0.5 then h = r.bottom - y else break end
			end
		end
		return h
	end
	local function fitView(y)
		local full = fullH()
		local h = heightAt(y, full)
		setSpare(h and (full - h) or 0)
	end
	function s.Resnap(self)
		if not (snapOn and rows and #rows > 0) then return end
		local full = fullH()
		if full <= 1 then return end
		build(full)
		local old = self.target
		local y = stops[stopIndex(old)]
		self.target = y
		if math.abs(self.offset - old) < 0.5 then place(y, true) end
		fitView(y)
		pcall(fd.Update, fd)
	end
	function s.SetRows(self, list)
		if not snapOn then return end
		local was = rows ~= nil
		rows = list and #list > 0 and joinRows(list) or nil
		if rows then
			self:Resnap()
		elseif was then
			stops, maxStop = nil, nil
			setSpare(0)
			local view = fullH()
			self.max = math.max(0, (tonumber(Try(c, "GetHeight")) or 0) - view)
			if self.target > self.max then self:ScrollTo(self.max, true) end
			pcall(fd.Update, fd)
		end
	end
	-- the rows the list rests on now (a copy; nil with none)
	function s.Rows(self)
		if not rows then return nil end
		local out = {}
		for i, r in ipairs(rows) do out[i] = { top = r.top, bottom = r.bottom } end
		return out
	end
	-- the offsets the page can rest at, top to last (nil: not resting on rows)
	function s.Stops(self)
		if not (rows and stops) then return nil end
		local out = {}
		for i = 1, maxStop do out[i] = stops[i] end
		return out
	end
	-- (speed) the rows are read again only when the layout changed since the last reading (watch: newWatch, layoutChanged)
	local watch = snapOn and newWatch(c) or nil
	function s.Snap(self)
		if not snapOn then return end
		local full, width = fullH(), tonumber(Try(s, "GetWidth")) or 0
		local same = watch.fine and not watch.again and watch.view == full and watch.width == width
		if not layoutChanged(watch) and same then return end
		local list, unplaced = collectRows(c, full)
		-- (speed) the first time only the rows are read, which is what the page is drawn by. The watching costs as much as drawing a
		-- page and is for the next time, so it begins a frame later (or at the next s:Snap(), if that comes first).
		if not watch.begun then
			watch.begun = true
			self.rowReads = (self.rowReads or 0) + 1
			self:SetRows(list)
			W.After(0, function() if s:IsVisible() then s:Snap() end end)
			return
		end
		watch.fine = watchTree(watch, c)
		markTexts(watch)
		watch.view, watch.width = full, width
		watch.again = list == nil or (unplaced or 0) > 0
		self.rowReads = (self.rowReads or 0) + 1 -- (how many times the rows were read: the speed tests count them)
		self:SetRows(list)
	end
	-- the next s:Snap() reads the rows whatever changed (a change the watch cannot see)
	function s.LayoutChanged(self)
		if watch then watch.again = true end
	end
	function s.SetContentHeight(self, h)
		h = math.max(1, tonumber(h) or 1)
		c:SetHeight(h)
		local view = fullH()
		if view <= 0 then view = tonumber(Try(self, "GetHeight")) or h end
		if rows then self:Resnap() return end
		self.max = math.max(0, h - view)
		if self.target > self.max then self:ScrollTo(self.max, true) end
		pcall(fd.Update, fd)
	end
	function s.Refit(self)
		if rows then self:Resnap() return end
		local view = fullH()
		if view <= 1 then return end
		local h = tonumber(Try(c, "GetHeight")) or 0
		self.max = math.max(0, h - view)
		if self.target > self.max then
			self:ScrollTo(self.max, true)
		elseif self.offset > self.max then
			place(self.max, true)
		end
		pcall(fd.Update, fd)
	end
	function s.ScrollTo(self, y, instant)
		y = math.max(0, math.min(self.max or 0, tonumber(y) or 0))
		if rows and stops then
			-- the page rests at the top of a row: going down to the next one at or below y (so what was asked for shows), going up to
			-- the one at or above it
			local at = stopIndex(y)
			if y > (self.target or 0) + 0.5 and stops[at] < y - 0.5 and at < maxStop then at = at + 1 end
			y = stops[at]
			fitView(y)
		end
		self.target = y
		if instant then
			place(y)
		elseif self.offset ~= self.target then
			fd:Wake()
			if sleeps then self:SetScript("OnUpdate", glide) end
		end
	end
	s:SetScript("OnMouseWheel", function(self, delta)
		local d = tonumber(delta) or 0
		if rows and stops then
			-- a row at a time: the next stop down, the one before up
			if d ~= 0 then
				local at = math.max(1, math.min(maxStop, stopIndex(self.target) + (d < 0 and 1 or -1)))
				self:ScrollTo(stops[at])
			end
			return
		end
		self:ScrollTo(self.target - d * 60)
	end)
	-- (#839) a list refits when its size changes or it is shown again, never by asking for its height every frame
	s:SetScript("OnSizeChanged", function(self) self:Refit() end)
	s:SetScript("OnShow", function(self) self:Refit() end)
	function glide(self, elapsed)
		if self.offset == self.target then
			if sleeps then self:SetScript("OnUpdate", nil) end
			return
		end
		local k = math.min(1, (tonumber(elapsed) or 0) * 14)
		local y = self.offset + (self.target - self.offset) * k
		if math.abs(y - self.target) < 0.5 then y = self.target end
		local ok = pcall(place, y)
		if not ok then self.offset = self.target end
	end
	if not sleeps then s:SetScript("OnUpdate", glide) end
	return s
end

-- (Design 2) One look for the sheet and the card that stands alone: flat in the sheet colour ("panel"), no outline,
-- no grab handle, corner 14, a title (17 bold) at the left and the x at the right, a body, and at the foot ONE main
-- button (sheet:MainButton, 46 high, 16 from each side, 12 above the bottom) with an optional link under it.
-- dress: put the title, x, body and the two foot buttons on a card frame; close() is what the x does. grows: the title may
-- take a second line (a sheet that is as tall as what is in it).
local HEAD = { plain = 56, sub = 66, grows = 44, growsSub = 54 } -- the title's part of a sheet, without and with a line under it
local function dress(card, close, noTop, grows)
	-- the words sit on their own frame over the card when a child fill frame is used, so it never covers them
	local top = noTop and card or CreateFrame("Frame", nil, card)
	if not noTop then top:SetAllPoints(card) end
	card.top = top
	card.title = T.Text(top, "heading", "white", "LEFT", "bold")
	card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -18)
	card.title:SetPoint("RIGHT", card, "RIGHT", -56, 0)
	card.sub = T.Text(top, "caption", "muted", "LEFT", "regular")
	card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
	card.sub:SetPoint("RIGHT", card, "RIGHT", -16, 0)
	card.close = T.RoundButton(top, "close", 28, "card")
	card.close:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -12)
	card.close:SetScript("OnClick", function() W.Safe("sheet", close) end)
	T.Tip(card.close, W.L["Close"], W.L["Close this without changing anything else."])
	card.body = CreateFrame("Frame", nil, card)
	card.topPad = grows and HEAD.grows or HEAD.plain
	if grows then T.Lines(card.title, 2) end
	local function lay()
		local foot = 0
		if card.mainBtn then foot = T.MAIN.h + 2 * T.MAIN.foot end
		if card.linkBtn then foot = foot + 30 end
		if card.layFootTop == card.topPad and card.layFootFoot == foot and card.layFootMain == card.mainBtn and card.layFootLink == card.linkBtn then
			return
		end
		card.layFootTop, card.layFootFoot, card.layFootMain, card.layFootLink = card.topPad, foot, card.mainBtn, card.linkBtn
		if card.mainBtn then
			card.mainBtn:ClearAllPoints()
			card.mainBtn:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 16, 12 + (card.linkBtn and 30 or 0))
			card.mainBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -16, 12 + (card.linkBtn and 30 or 0))
		end
		if card.linkBtn then
			card.linkBtn:ClearAllPoints()
			card.linkBtn:SetPoint("BOTTOM", card, "BOTTOM", 0, 10)
		end
		card.body:ClearAllPoints()
		card.body:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -card.topPad)
		card.body:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, foot)
		if card.onRoom then card.onRoom() end -- (columnIn: the head or the foot takes another height now)
	end
	card.layFoot = lay
	function card.SetTitle(self, t, sub)
		self.title:SetText(t or "")
		self.sub:SetText(sub or "")
		self:LayTitle()
	end
	-- (3.0.0) a word beside the title that says why when the mouse is on it ("Blocked"). nil: none
	local badge
	local function placeBadge()
		local on = badge and badge:IsShown()
		local beside = on and badge:GetWidth() + 8 or 0
		card.title:SetPoint("RIGHT", card, "RIGHT", -56 - beside, 0)
		if not on then return end
		local room = (tonumber(card:GetWidth()) or 0) - 16 - 56 - beside
		local x = T.FitWidth(card.title, card.title.wuberText)
		badge:ClearAllPoints()
		badge:SetPoint("LEFT", card, "TOPLEFT", 16 + (room > 0 and math.min(x, room) or x) + 8, -18 - T.TextHeight(card.title, 1) / 2)
	end
	function card.SetBadge(_, words, colour, title, text)
		if not words and not badge then return end
		if not badge then
			badge = T.Badge(top, words, colour)
			badge:EnableMouse(true)
			card.badge = badge
			card:HookScript("OnSizeChanged", placeBadge)
		end
		badge:SetShown(words ~= nil)
		if words then
			badge:SetBadge(words, colour)
			T.Tip(badge, title or words, text)
		end
		card:LayTitle()
	end
	-- the body starts under the title, where that has two lines too
	function card.LayTitle(self)
		if badge then placeBadge() end
		local sub = (self.sub.wuberText or "") ~= ""
		if grows then
			self.topPad = (sub and HEAD.growsSub or HEAD.grows) + math.ceil(T.LineExtra(self.title))
		else
			self.topPad = sub and HEAD.sub or HEAD.plain
		end
		lay()
	end
	-- its words, click and tooltip. Asked for without any it is there for an offer, which brings its own: they are let be
	local function footButton(b, label, onClick, tip)
		if (label or "") ~= "" or onClick then
			b:SetLabel(label)
			b:SetScript("OnClick", onClick)
			T.Tip(b, label, tip or label)
		end
		lay()
		return b
	end
	-- the one gold main button at the foot; the body ends above it
	function card.MainButton(self, label, onClick, tip)
		if not self.mainBtn then
			self.mainBtn = T.MainButton(self, label) -- the same button as a screen's main button (bold words); lay() places it
			self.mainBtn:SetHeight(T.MAIN.h)
		end
		return footButton(self.mainBtn, label, onClick, tip)
	end
	-- a link (no fill, violet words) under the main button
	function card.Link(self, label, onClick, tip)
		if not self.linkBtn then
			self.linkBtn = T.Pill(self, label, "ghost", 160, 26)
		end
		return footButton(self.linkBtn, label, onClick, tip)
	end
	card.body:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -card.topPad)
	card.body:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
end

-- (3.0.0) The slots learn what lies over their buttons from here (UI.Cover), so no sheet can forget it. Told once for each
-- change: on when it opens or comes back with its page, off when it is out of sight. Nothing happens until UI.Secure has it.
local function cover(f, on)
	on = on and true or false
	if (f.wuberCovers or false) == on then return end
	f.wuberCovers = on
	local U = W.UI
	if type(U) == "table" and type(U.Cover) == "function" then W.Safe("UI.Cover", U.Cover, f, on) end
end
-- sheet.onClose(byPlayer): true for the x, a click beside the sheet and Escape, false when Wuber closed it
local function closed(f, byPlayer)
	if type(f.onClose) == "function" then W.Safe("sheet", f.onClose, byPlayer and true or false) end
end

-- (3.0.0) A sheet made without a height is as tall as what is in it: f.column (T.Column: f.column:Add, :Foot ...) stands in its
-- body and scrolls when it would be taller than room(). size(h) gives the card its height.
-- tall: always as tall as room(), whatever is in it; a part that fills (fill = true) takes what the others leave.
local function columnIn(f, card, room, size, tall)
	local col = T.Column(card.body, { pad = 16, scroll = true, foot = true, maxHeight = not tall and 1 or nil }) -- (16: where its title and buttons stand)
	f.column = col
	local function fit(shown)
		card:LayTitle()
		size(card.topPad + shown + (card.layFootFoot or 0))
	end
	if not tall then col.onHeight = fit end -- (a tall one keeps its height, whatever is in it)
	-- f:FitColumn(): asked at Open, and while it is open by itself when its title, its main button or its link takes another room.
	-- What is in the column is measured again by col:Layout().
	function f.FitColumn()
		card:LayTitle()
		if tall then
			size(room())
			col:Layout()
			return
		end
		col.maxHeight = math.max(120, room() - card.topPad - (card.layFootFoot or 0))
		fit((col:Layout(math.floor((tonumber(card:GetWidth()) or 0) + 0.05))))
	end
	function card.onRoom() if f.open then f.FitColumn() end end
end

local function reduced() return T.ReduceMotion and T.ReduceMotion() and true or false end
-- the motion tokens (Theme/Anim.lua: T.MOTION), read when a sheet moves
local function MOT() return T.MOTION or { sheetUp = 0.32, sheetDown = 0.24, fade = 0.16, reduced = 0.12 } end
local function easeOut(u) return 1 - (1 - u) * (1 - u) * (1 - u) end
local function easeIn(u) return u * u * u end

local moving = {} -- the sheets on their way up or down

-- run frame's own OnUpdate for dur seconds: step(u) with u 0..1 (eased by the caller), then done()
local function run(f, dur, step, done)
	f.run = { t = 0, dur = dur, step = step, done = done }
	moving[f] = true
	f:SetScript("OnUpdate", function(self, e)
		local r = self.run
		if not r then return end
		r.t = r.t + (tonumber(e) or 0)
		local u = math.min(1, r.t / r.dur)
		step(u)
		if u >= 1 then
			self.run, moving[self] = nil, nil
			self:SetScript("OnUpdate", nil)
			if r.done then r.done() end
		end
	end)
end
-- jump a running move to its end
local function finish(f)
	local r = f.run
	if not r then return end
	f.run, moving[f] = nil, nil
	f:SetScript("OnUpdate", nil)
	r.step(1)
	if r.done then r.done(true) end
end
-- a fight starts: what moves stands at its end before the game locks the buttons on it
W.On("PLAYER_REGEN_DISABLED", function()
	local all = {}
	for f in pairs(moving) do all[#all + 1] = f end
	for _, f in ipairs(all) do W.Safe("sheet", finish, f) end
end)

-- What every sheet does when it comes into sight and goes out of it, however that happens: with its page, by Escape, by Close.
-- It hangs on the card inside it, because a caller may put its own OnShow and OnHide on the sheet. down: what else is put back, up: what is
-- taken again when it comes back with its page.
local function watchSight(f, card, down, up)
	card:HookScript("OnShow", function()
		if not f.open then return end
		if up then up() end
		cover(f, true)
	end)
	card:HookScript("OnHide", function()
		if down then down() end
		cover(f, false)
		if f.open and not f:IsShown() then -- (Escape, or a caller that hid it)
			f.open = false
			finish(f)
			closed(f, true)
		elseif not f.open then
			finish(f) -- (it was on its way out when its page went: it is gone now, and does not come back with the page)
		end
	end)
end

-- T.Sheet(host, height, title, opts): a bottom sheet over host (a dim behind that closes it when clicked and a
-- card the full width of host, top corners 14, that rises by its own height in 0.32 s and drops in 0.24 s).
-- sheet.body (put rows on it, under the title), sheet:Open(), sheet:Close(instant), sheet:SetTitle(t, sub),
-- sheet:SetSheetHeight(h), sheet.onClose(byPlayer), sheet:MainButton(label, onClick[, tip]), sheet:Link(label, onClick[, tip]).
-- (3.0.0) height = nil: the sheet is as tall as what is in sheet.column (a T.Column in its body, with a foot of its own) and
-- never covers its host's top 40; a long title takes a second line. sheet:SetBadge(words, colour, title, text): a word beside the
-- title ("Blocked") that says why under the mouse (title, text: its tooltip); nil: none. A main button that is an offer: sheet:MainButton(""):Offer(offer, mod).
-- opts.head = n: the dim reaches over the top n of host too, but only below them does it take the mouse (a click
-- there closes the sheet), and (r49, E1-07) the window's header buttons (fold, cog, x) are lifted over the dim while the
-- sheet is up (UI.HeadAbove), so they are drawn whole and stay usable; hidden in any way it puts them back.
-- opts.width = n: where host has room beside it the card is that wide, in the middle, a little above the foot (words over a whole wide
-- window are hard to read); narrower than that it is the usual one. opts.tall = true (without a height): always as tall as the page
-- under opts.head allows, for a page of its own; a part of sheet.column that fills takes what is left.
-- opts.secure = true: the sheet holds a secure frame, so in combat it opens and closes at once. It moves by SetPoint
-- inside its own clipping frame (no Translation); Reduce motion: a 0.12 s fade in place.
local sheetCount = 0
-- the places in UISpecialFrames that sheets have taken: { { window = its own name, at = index, up = the sheets there, the last opened last } }.
-- The sheet on top has the place; whichever closes, and in whatever order, the one under it gets it, and at last the window.
local escSeats = {}
-- swapped IN PLACE (no insert or remove): Escape walks the list while a sheet hides, so the list must keep its length
local function escTake(sh)
	local name = sh.GetName and sh:GetName()
	local list = _G.UISpecialFrames
	if not name or type(list) ~= "table" then return end
	for _, seat in ipairs(escSeats) do
		for _, n in ipairs(seat.up) do if n == name then return end end
	end
	local passed = {}
	for i = 1, #list do
		local n, seat = list[i], nil
		for _, s in ipairs(escSeats) do if not seat and not passed[s] and s.up[#s.up] == n then seat = s end end
		if seat then passed[seat], seat.at = true, i end
		local window = seat and seat.window or n
		local f = type(window) == "string" and _G[window] or nil
		local up = f and Try(sh, "GetParent")
		while up and up ~= f do up = Try(up, "GetParent") end
		if f and up == f then
			if not seat then
				seat = { window = window, at = i, up = {} }
				escSeats[#escSeats + 1], passed[seat] = seat, true
			end
			seat.up[#seat.up + 1] = name
			list[i] = name
		end
	end
end
local function escGive(sh)
	local name = sh.GetName and sh:GetName()
	local list = _G.UISpecialFrames
	if not name or type(list) ~= "table" then return end
	for k = #escSeats, 1, -1 do
		local seat = escSeats[k]
		local top = seat.up[#seat.up]
		for i = #seat.up, 1, -1 do if seat.up[i] == name then table.remove(seat.up, i) end end
		if top == name then
			-- only our own sheet name is ever replaced; another addon may have shifted the slot, so look for it
			local at = list[seat.at] == name and seat.at or nil
			if not at then for i = 1, #list do if list[i] == name then at = i break end end end
			if at then list[at], seat.at = seat.up[#seat.up] or seat.window, at end
		end
		if not seat.up[1] then table.remove(escSeats, k) end
	end
end
-- a sheet's card: its own flat fill, and on glass the look's kind
local function sheetSkin(card, kind)
	local flat = card.bg
	onGlass(card, function(glass)
		if glass and not card.surface then card.surface = T.Surface(card, kind, "BACKGROUND", 0) end
		if card.surface then card.surface:SetShown(glass) end
		if glass or card.bg ~= flat then flat:SetShown(not glass) end
		card.bg = glass and card.surface.fill or flat
	end)
end
-- (a sheet's own fill is made when it is first seen, or first asked for: s.parts. Most sheets of a page are never opened, and on glass
-- none of them shows it.)
local function topParts(frame, radius, layer, sub)
	local px = radius or T.CORNER.radius
	local c = 0.25
	local coords = {
		TL = { 0, c, 0, c }, T = { c, 1 - c, 0, c }, TR = { 1 - c, 1, 0, c },
		M = { c, 1 - c, c, 1 - c },
	}
	local parts = {}
	for k, tc in pairs(coords) do
		local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
		t:SetTexture(T.MEDIA .. "rounded")
		t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
		parts[k] = t
	end
	parts.TL:SetSize(px, px)
	parts.TL:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	parts.TR:SetSize(px, px)
	parts.TR:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	parts.T:SetPoint("TOPLEFT", parts.TL, "TOPRIGHT")
	parts.T:SetPoint("BOTTOMRIGHT", parts.TR, "BOTTOMLEFT")
	parts.M:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -px)
	parts.M:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	return parts
end
local function topRounded(frame, colour, radius, layer, sub)
	local s = { colour = colour or "panel", alpha = 1, shown = true }
	local function paint(parts)
		local r, g, b, al = T.RGB(s.colour, s.alpha)
		for _, t in pairs(parts) do t:SetVertexColor(r, g, b, al) end
	end
	setmetatable(s, { __index = function(_, k)
		if k ~= "parts" then return nil end
		s.parts = topParts(frame, radius, layer, sub)
		paint(s.parts)
		if not s.shown then s:SetShown(false) end
		return s.parts
	end })
	function s.SetColor(self, col, a)
		self.colour, self.alpha = col, a or 1
		local parts = rawget(self, "parts")
		if parts then paint(parts) end
	end
	function s.SetShown(self, shown)
		self.shown = shown and true or false
		local parts = rawget(self, "parts") or self.shown and Try(frame, "IsVisible") == true and self.parts
		if parts then for _, t in pairs(parts) do t:SetShown(self.shown) end end
	end
	function s.Seen() return s.shown and s.parts end
	Try(frame, "HookScript", "OnShow", s.Seen)
	if type(T.OnTheme) == "function" then
		T.OnTheme(s, function() s:SetColor(s.colour, s.alpha) end)
	end
	return s
end
-- On glass a sheet lets a little of the page through, and beside its round lower corners there is page as well: words that scrolled there
-- showed, cut in two. So its own colour lies whole under the fill, and where it rests on the tab strip that strip's colour stands in the
-- two corners. Made and painted when the sheet opens. rests: its foot is on the page's foot (not a card in the middle, nor the window's own foot)
local function sheetBed(card, rests)
	local on = T.GlassWindow()
	if not on and not card.bedKey then return end
	if not card.bedKey then
		card.bedKey = {}
		T.OnTheme(card.bedKey, function() if Try(card, "IsVisible") == true then sheetBed(card, card.rests) end end)
	end
	card.rests = rests
	if on and T.Look("sheet.alpha") < 1 then
		card.bed = card.bed or T.Wash(card, T.Look("sheet.fill"), "sheet.radius", "BACKGROUND", -1)
		card.bed:Fade(T.Look("sheet.fill"), T.Look("sheet.low") or T.Look("sheet.fill"), 1, 1)
		card.bed:SetShown(true)
	elseif card.bed then card.bed:SetShown(false) end
	if on and rests then
		card.corners = card.corners or card:CreateTexture(nil, "BACKGROUND", nil, -2)
		card.corners:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 0, 0)
		card.corners:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
		card.corners:SetHeight(T.Look("sheet.radius"))
		local low, strip = T.Look("win.low"), T.Look("tabbar.fill")
		local a = strip[4] or 1
		card.corners:SetColorTexture(low[1] + (strip[1] - low[1]) * a, low[2] + (strip[2] - low[2]) * a, low[3] + (strip[3] - low[3]) * a, 1)
		card.corners:Show()
	elseif card.corners then card.corners:Hide() end
end
local SHEET = { aside = 24, lift = 16 } -- (opts.width: at least that much room beside the card; how far above the page's foot)
function T.Sheet(host, height, title, opts)
	local secure = type(opts) == "table" and opts.secure
	local head = type(opts) == "table" and tonumber(opts.head) or nil
	local widest = type(opts) == "table" and tonumber(opts.width) or nil
	local tall = height == nil and type(opts) == "table" and opts.tall
	sheetCount = sheetCount + 1
	-- (job 2767; #303: with opts.head too) a sheet inside a window is named so Escape can close it ALONE: while it is open it takes
	-- its window's place in UISpecialFrames (see escTake), so the first Escape closes the sheet and the next the window
	local sh = CreateFrame("Frame", "WuberSheet" .. sheetCount, host)
	sh:SetAllPoints(host)
	sh:SetFrameLevel((tonumber(Try(host, "GetFrameLevel")) or 1) + 50)
	Try(sh, "SetClipsChildren", true)
	sh:EnableMouse(true)
	-- the dim is a FRAME, and its frame alpha is what changes: in the game a texture's own SetAlpha is ignored while an
	-- Alpha animation runs over it (a page fading in as the sheet opens), so a texture dim could stay clear or stay dark
	sh.dim = CreateFrame("Frame", nil, sh)
	sh.dim:SetAllPoints(sh)
	sh.dim:SetFrameLevel(sh:GetFrameLevel())
	if head then
		-- a sheet over the whole window (opts.head) has its dim reach the window's own corners, and the window art is
		-- rounded there (about 7 units): a square fill would lay small dark corners past the art, so the fill's corners are round
		sh.dim.fill = T.NineSlice(sh.dim, "rounded", T.CORNER.window, 0.25, "BACKGROUND", 0)
		sh.dim.fill:SetColor("black", 1) -- shown at 50% (put)
		sh.dim.fill.px = T.CORNER.window
		onGlass(sh.dim, function(glass) -- (glass: the window's own corner, cut to the pixel; the older picture's soft one stood out past it)
			if glass and not sh.dim.shape then
				-- (the window's round top lies over the status line, UI.SheetTop: the shape's upper corners are cut off above the sheet)
				local on = CreateFrame("Frame", nil, sh.dim)
				on:SetFrameLevel(sh.dim:GetFrameLevel())
				on:SetPoint("TOPLEFT", sh.dim, "TOPLEFT", 0, 40)
				on:SetPoint("BOTTOMRIGHT", sh.dim, "BOTTOMRIGHT", 0, 0)
				sh.dim.low = on
				sh.dim.shape = T.Wash(on, "black", "sheet.radius", "BACKGROUND", 0)
			end
			if sh.dim.shape then sh.dim.shape:SetShown(glass) end
			sh.dim.fill:SetShown(not glass)
		end)
	else
		sh.dim.fill = T.Line(sh.dim, "black", 1, "BACKGROUND") -- shown at 50% (put)
		sh.dim.fill:SetAllPoints(sh.dim)
	end
	-- does it stand on the tab strip (a sheet with opts.head may stand on the window's own round foot)?
	local function onStrip()
		if not head then return true end
		local win = W.UI and W.UI.state and W.UI.state.win
		local foot, mine = win and tonumber((win:GetBottom())), tonumber((sh:GetBottom()))
		return foot ~= nil and mine ~= nil and mine > foot + 2
	end
	local function bed()
		local w, all = tonumber(sh.card:GetWidth()) or 0, tonumber(sh:GetWidth()) or 0
		sheetBed(sh.card, not sh.freely and onStrip() and (not head or w > all - 2)) -- (narrower than the page: the dim is beside its corners)
	end
	local function paintDim()
		local c = T.GlassWindow() and T.Look("sheet.dim") or "black"
		if head then
			-- (on the tab strip its foot is straight: the round corners are cut off under the sheet, as the upper ones are above it)
			if sh.dim.low then sh.dim.low:SetPoint("BOTTOMRIGHT", sh.dim, "BOTTOMRIGHT", 0, onStrip() and -40 or 0) end
			return (T.GlassWindow() and sh.dim.shape or sh.dim.fill):SetColor(c)
		end
		sh.dim.fill:SetColorTexture(T.RGB(c))
		-- (its foot is the glass window's round one: the card covers the last piece, and beside the card's corners nothing may show)
		sh.dim.fill:SetPoint("BOTTOMRIGHT", sh.dim, "BOTTOMRIGHT", 0, T.GlassWindow() and not widest and T.Look("sheet.radius") or 0)
	end
	sh:SetScript("OnMouseDown", function(self) W.Safe("sheet", self.Close, self, nil, true) end)
	sh.wuberNoTip = true -- a click blocker (the dim): no tooltip on empty space
	if head then
		-- the dim's top strip takes no mouse (the header's buttons are under it); the rest still blocks and closes
		sh:EnableMouse(false)
		sh.catch = CreateFrame("Frame", nil, sh)
		sh.catch:SetPoint("TOPLEFT", sh, "TOPLEFT", 0, -head)
		sh.catch:SetPoint("BOTTOMRIGHT", sh, "BOTTOMRIGHT", 0, 0)
		sh.catch:SetFrameLevel(sh:GetFrameLevel())
		sh.catch:EnableMouse(true)
		sh.catch.wuberNoTip = true
		sh.catch:SetScript("OnMouseDown", function() W.Safe("sheet", sh.Close, sh, nil, true) end)
	end
	local card = CreateFrame("Frame", nil, sh)
	local hw = tonumber((host and host.GetWidth and host:GetWidth()))
	if hw and hw > 0 then card:SetWidth(hw) end
	card:SetPoint("BOTTOMLEFT", sh, "BOTTOMLEFT", 0, 0)
	card:SetPoint("BOTTOMRIGHT", sh, "BOTTOMRIGHT", 0, 0)
	card:SetHeight(height or 300)
	card:EnableMouse(true)
	card.wuberNoTip = true
	local flat = topRounded(card, "panel", 14, "BACKGROUND", 0)
	card.bg = flat
	sheetSkin(card, "sheet")
	sh.card = card
	dress(card, function() sh:Close(nil, true) end, true, height == nil)
	sh.title, sh.sub, sh.close, sh.body = card.title, card.sub, card.close, card.body
	sh.sheetH = height or 300
	-- the header's buttons stand over the dim while the sheet is up (opts.head): lifted at Open, put back when it is hidden
	local function lift(on)
		if not head then return end
		local U = W.UI
		if type(U) == "table" and type(U.HeadAbove) == "function" then pcall(U.HeadAbove, on, sh) end
	end
	-- (3.0.0) the dim goes on over the phone's status line, which is no part of the page (UI.SheetTop)
	local function veil(k)
		local U = W.UI
		if type(U) == "table" and type(U.SheetTop) == "function" then W.Safe("UI.SheetTop", U.SheetTop, sh, sh.dim:IsShown() and k or 0) end
	end
	watchSight(sh, card, function() lift(false) escGive(sh) veil(0) end, function() lift(true) escTake(sh) veil(0.5 * (sh.at or 0)) end)
	T.OnTheme(sh, function() -- (another theme while it is up: the dim keeps the look's colour, not the token's)
		if not sh.open then return end
		paintDim()
		if sh:IsVisible() then veil(0.5 * (sh.at or 0)) end
	end)
	sh:HookScript("OnSizeChanged", function(self) if self.open and self:IsVisible() then veil(0.5 * (self.at or 0)) end end)
	if height == nil then -- (the window opened wide or folded under it)
		sh:HookScript("OnSizeChanged", function(self) if self.open then self.FitColumn() end end)
	end
	-- (from before 3.0.0: a caller with an OnHide script of its own calls this from it)
	function sh.HeadDown() lift(false) escGive(sh) cover(sh, false) end
	-- (opts.width) on a page with room to spare the card keeps that width, in the middle, a little above the page's foot
	local function narrow() return widest ~= nil and (tonumber(sh:GetWidth()) or 0) >= widest + 2 * SHEET.aside end
	local function put(p, fadeOnly)
		local free = narrow() and SHEET.lift or 0
		local y = free - (fadeOnly and 0 or (1 - p) * (sh.sheetH + free))
		if free > 0 ~= (sh.freely or false) then
			sh.freely = free > 0
			card:ClearAllPoints()
			if sh.freely then card:SetWidth(widest) end
			if sh.open then bed() end
		end
		if sh.freely then
			card:SetPoint("BOTTOM", sh, "BOTTOM", 0, y)
		else
			card:SetPoint("BOTTOMLEFT", sh, "BOTTOMLEFT", 0, y)
			card:SetPoint("BOTTOMRIGHT", sh, "BOTTOMRIGHT", 0, y)
		end
		sh.at, sh.fades = p, fadeOnly
		sh.dim:SetAlpha(0.5 * p)
		sh:SetAlpha(fadeOnly and p or 1)
		veil(0.5 * p * (fadeOnly and p or 1))
	end
	if widest then
		sh:HookScript("OnSizeChanged", function(self)
			if not self.open or narrow() == (self.freely or false) then return end
			put(self.at or 1, reduced())
			if self.FitColumn then self.FitColumn() end
		end)
	end
	function sh.SetTitle(self, t, sub) card:SetTitle(t, sub) end
	function sh.SetBadge(self, ...) card:SetBadge(...) end
	function sh.MainButton(self, ...) return card:MainButton(...) end
	function sh.Link(self, ...) return card:Link(...) end
	function sh.SetSheetHeight(self, h)
		self.sheetH = h
		card:SetHeight(h)
		if self.run then put(self.at or 0, self.fades) end -- (another height on its way: its top goes on from where it is)
	end
	if height == nil then
		columnIn(sh, card, function() return (tonumber(host:GetHeight()) or 0) - math.max(44, head and head + 8 or 0) end, -- (44: a page's header)
			function(h) sh:SetSheetHeight(h) end, tall)
	end
	local function instant() return secure and InCombatLockdown and InCombatLockdown() end
	function sh.Open(self)
		finish(self)
		self.open = true
		self:Show()
		flat.Seen()
		paintDim()
		if widest then put(self.at or 0, true) end -- (its width first: what is in it is measured by that)
		bed()
		if self.FitColumn then self.FitColumn() end
		cover(self, true)
		lift(true)
		escTake(self)
		if instant() then
			put(1)
			if self.open and self:IsVisible() and type(T.RefreshTextUnder) == "function" then pcall(T.RefreshTextUnder, self) end
			return
		end
		local fade = reduced()
		put(0, fade)
		run(self, fade and MOT().reduced or MOT().sheetUp, function(u) put(fade and u or easeOut(u), fade) end, function(aborted)
			if not aborted and self.open and self:IsVisible() and type(T.RefreshTextUnder) == "function" then pcall(T.RefreshTextUnder, self) end
		end)
	end
	function sh.Close(self, instant_, byPlayer)
		if self.run then finish(self) end
		if not self.open then return end
		self.open = false
		escGive(self) -- Escape during the drop goes to the window, not to the sheet that is leaving
		if instant_ or instant() or not self:IsVisible() then -- (nobody sees it drop while its page is away)
			self:Hide()
			lift(false)
		else
			local fade = reduced()
			run(self, fade and MOT().reduced or MOT().sheetDown, function(u) put(1 - (fade and u or easeIn(u)), fade) end, function() self:Hide() lift(false) end)
		end
		closed(self, byPlayer)
	end
	sh:SetTitle(title)
	sh:Hide()
	return sh
end

-- T.SheetCard(parent, width, height, title): the sheet's look for a card that stands alone outside the phone
-- (all four corners 14, no dim): .body, :SetTitle, :MainButton, :Link, .title, .sub, .close. :Open() rises 12 with a
-- fade (0.16 s), :Close(instant) fades out and hides; the caller places the returned frame. .onClose(byPlayer) as a sheet's.
-- (3.0.0) height = nil: as tall as what is in .column, at most three quarters of the screen (.onSize(h) after a change).
function T.SheetCard(parent, width, height, title)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width or 300, height or 200)
	local card = CreateFrame("Frame", nil, f)
	card:SetSize(width or 300, height or 200)
	card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	card:EnableMouse(true)
	card.wuberNoTip = true
	card.bg = T.Rounded(card, "panel", 14, "BACKGROUND", 0)
	sheetSkin(card, "float")
	f.card = card
	dress(card, function() f:Close(nil, true) end, nil, height == nil)
	f.title, f.sub, f.close, f.body = card.title, card.sub, card.close, card.body
	function f.SetTitle(self, t, sub) card:SetTitle(t, sub) end
	function f.SetBadge(self, ...) card:SetBadge(...) end
	function f.MainButton(self, ...) return card:MainButton(...) end
	function f.Link(self, ...) return card:Link(...) end
	local function put(p, still)
		local y = still and 0 or -12 * (1 - p)
		card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y)
		card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, y)
		f:SetAlpha(p)
	end
	if height == nil then
		columnIn(f, card, function() return (tonumber(UIParent:GetHeight()) or 768) * 0.75 end, function(h)
			if near(f:GetHeight(), h) then return end
			f:SetHeight(h)
			if type(f.onSize) == "function" then W.Safe("sheet", f.onSize, h) end
		end)
	end
	watchSight(f, card)
	function f.Open(self)
		finish(self)
		self.open = true
		self:Show()
		if self.FitColumn then self.FitColumn() end
		cover(self, true)
		local still = reduced()
		put(0, still)
		run(self, still and MOT().reduced or MOT().fade, function(u) put(u, still) end, function(aborted)
			-- (2.9.1) text built while hidden or before the font was warmed can render blank or stale in game:
			-- refresh once the card finishes fading in, visible and laid out (skip if aborted by Close).
			if not aborted and self.open and self:IsVisible() and type(T.RefreshTextUnder) == "function" then pcall(T.RefreshTextUnder, self) end
		end)
	end
	function f.Close(self, instant_, byPlayer)
		finish(self)
		if not self.open then return end
		self.open = false
		if instant_ or not self:IsVisible() then
			self:Hide()
		else
			local still = reduced()
			run(self, still and MOT().reduced or MOT().fade, function(u) put(1 - u, still) end, function() self:Hide() f:SetAlpha(1) end)
		end
		closed(self, byPlayer)
	end
	f:SetTitle(title)
	f:Hide()
	return f
end

---------------------------------------------------------------------------
-- (3.0.0) A frame drawn as a card kind of the look table (T.Surface)
---------------------------------------------------------------------------

-- f as a card of that kind: f.bg is its fill, f.edge the line round it. Again with the same kind: its own colours again.
local function asKind(f, kind)
	if f.surface then f.surface:SetKind(kind) else f.surface = T.Surface(f, kind, "BACKGROUND", 0) end
	f.cardKind, f.bg, f.edge = kind, f.surface.fill, f.surface.edge
end
-- the violet edge of the one that is picked, over whatever edge the card has
local function pickedEdge(f, on)
	if not on and not f.pickedLine then return end
	if not f.pickedLine then
		f.pickedLine = T.Edge(f, "accent", nil, "BACKGROUND", 2, 1.5) -- (nil: round the corner the card has)
	end
	f.pickedLine:SetShown(on and true or false)
end

-- T.ListButton(parent, w, h, label, sub, glyph, colour): a big labelled row (menus, sheets).
-- (3.0.0) It takes offers (the foot is its second line), b:SetPicked(on) gives it the violet edge, and b:Fit(width) wraps both
-- lines and makes it as tall as they need.
-- both its texts at this width, wrapped -> how tall each is, and the tallest of the words it may show
local function listWords(b, width)
	local fs, sub = b.label, b.sub
	local room, under = math.max(1, width - b.textX - 14), sub.wuberText or ""
	local n, k = linesIn(fs, fs.wuberText or "", room), under ~= "" and linesIn(sub, under, room) or 0
	fs.wuberBox.lines = n
	fs:SetWidth(room)
	T.Lines(fs, n)
	sub:SetWidth(room)
	T.Lines(sub, math.max(1, k))
	return T.TextHeight(fs, n), k > 0 and T.TextHeight(sub, k) + 2 or 0, T.TextHeight(fs, most(b, linesIn, room))
end
local function listPlace(b, wordsH, underH)
	T.PlaceOnce(b.label, "TOPLEFT", b, "TOPLEFT", b.textX, -math.floor((b.fitted.height - wordsH - underH) / 2))
	T.PlaceOnce(b.sub, "TOPLEFT", b.label, "BOTTOMLEFT", 0, -2)
end
-- at rest: on glass the look's own card, or its "picked" one
local function listRest(b)
	if b.surface and T.GlassWindow() then b.surface:SetKind(b.isPicked and "picked" or "plain") else b.bg:SetColor("card") end
end
local function listPicked(b, on)
	b.isPicked = on and true or nil
	pickedEdge(b, on)
	listRest(b)
end
local LIST_OFFER = {
	words = function(b, words, foot)
		if b.label.wuberText == words and b.sub.wuberText == foot then return end
		b.label:SetText(words)
		b.sub:SetText(foot)
		if b.fitted.height then listPlace(b, listWords(b, tonumber(b:GetWidth()) or 0)) end -- (measured before: Fit)
	end,
	off = function(b, off)
		b.label:SetTextColor(T.RGB(off and "offText" or b.glyphColour == "red" and "red" or "white"))
		if b.icon then b.icon:SetVertexColor(T.RGB(off and "offText" or b.glyphColour or "glow")) end
		listRest(b)
	end,
}
local function listFit(b, width)
	local m = b.fitted
	if not moved(m, b, width, b.label.wuberText or "", b.sub.wuberText or "", inPlace(b)) and near(b:GetWidth(), width) and near(b:GetHeight(), m.height) then
		return m.height
	end
	if not near(b:GetWidth(), width) then b:SetWidth(width) end
	local wordsH, underH, tallest = listWords(b, width)
	m.height = math.ceil(math.max(b.ownH, tallest + underH + 2 * 8))
	b:SetHeight(m.height)
	listPlace(b, wordsH, underH)
	return m.height
end
function T.ListButton(parent, w, h, label, sub, glyph, colour)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	b:RegisterForClicks("LeftButtonUp")
	b.bg = T.Rounded(b, "card", 12, "BACKGROUND", 0)
	local x = 14
	if glyph then
		b.disc = T.Circle(b, 30, "panel", "ARTWORK")
		b.disc:SetPoint("LEFT", b, "LEFT", 10, 0)
		b.icon = T.Icon(b, glyph, 15, colour or "glow", "OVERLAY")
		b.icon:SetPoint("CENTER", b.disc, "CENTER")
		x = 50
	end
	b.label = T.Text(b, "body", colour == "red" and "red" or "white", "LEFT", "bold")
	b.sub = T.Text(b, "caption", "muted", "LEFT", "regular")
	if sub and sub ~= "" then
		b.label:SetPoint("TOPLEFT", b, "TOPLEFT", x, -(h / 2 - 15))
		b.sub:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -2)
	else
		b.label:SetPoint("LEFT", b, "LEFT", x, 0)
	end
	b.label:SetPoint("RIGHT", b, "RIGHT", -14, 0)
	b.sub:SetPoint("RIGHT", b, "RIGHT", -14, 0)
	T.Box(b.label, b, { min = w, grow = false, pad = x + 14 }) -- (text fit) bound to the row it names (its list sizes it)
	b.label:SetText(label or "")
	b.sub:SetText(sub or "")
	b:SetScript("OnEnter", function(self) if not self.inactive then self.bg:SetColor(T.GlassWindow() and T.Look("ghost.hover") or "hover") end end)
	b:SetScript("OnLeave", listRest)
	T.Press(b, { fill = function(self) return self.bg end })
	b.textX, b.ownH, b.glyphColour, b.fitted, b.Fit, b.SetPicked = x, h, colour, {}, listFit, listPicked
	sheetSkin(b, "plain")
	if b.disc then onGlass(b.disc, function(glass) b.disc:SetVertexColor(T.RGB(glass and "accent" or "panel", glass and 0.18 or nil)) end) end
	T.TakesOffers(b, LIST_OFFER)
	local show = b.Offer
	function b.Offer(self, offer, mod) -- (offer.on: this is the one picked. An offer without it is not, unless its screen says so)
		show(self, offer, mod)
		local on = offer and offer.on
		if on ~= nil or self.pickedByOffer then self:SetPicked(on) end
		self.pickedByOffer = on ~= nil
	end
	return b
end

-- T.AtDots(fs, line, room) -> line, or, where it is wider than room, its parts ("a · b · c") on lines of their own as far as needed: it breaks
-- only between two parts, and the dot there goes. A line that comes with breaks of its own is taken one line at a time.
local DOT = " \194\183 "
function T.AtDots(fs, line, room)
	if not line:find(DOT, 1, true) then return line end
	if line:find("\n", 1, true) then return (line:gsub("[^\n]+", function(one) return T.AtDots(fs, one, room) end)) end
	if T.FitWidth(fs, line) <= room then return line end
	local lines, now, at = {}, nil, 1
	while at do
		local from, to = line:find(DOT, at, true)
		local part = line:sub(at, from and from - 1)
		local both = now and now .. DOT .. part or part
		if now and T.FitWidth(fs, both) > room then lines[#lines + 1], both = now, part end
		now, at = both, to and to + 1
	end
	lines[#lines + 1] = now
	return table.concat(lines, "\n")
end

-- T.Para(parent, size, colour, width, weight): size is a T.SIZE name; a wrapping paragraph whose height follows its text
-- (fs:SetPara(text) measures the lines, so nothing is cut off and nothing floats in a gap; fs:Breaks(): may the game break it inside a
-- word, as Chinese). The measure is a first guess:
-- after the text is set, the game is asked whether it is cut and its answer decides the lines (T.ParaFit).
-- (3.0.0, speed) A text's width is the sum of its letters, so each word is measured once and added up: a settings page asked for the width
-- of every beginning of every line before. Only a text with the game's own codes in it ("|") is still measured as it grows: a code
-- may reach over a space.
local function paraLines(text, px, weight, room, slack)
	text, slack = tostring(text or ""), slack or 1.07
	local total, plain = 0, not text:find("|", 1, true)
	local space = plain and T.MeasureText(" ", px, weight) or 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local n, cur, far = 1, "", 0
		for word in line:gmatch("%S+") do
			-- (wave 4) Chinese and Japanese have no spaces: each character may end a line, so a word holding such characters is
			-- measured piece by piece (a word without them is the one piece it always was)
			-- (every language, English too: such words typed by a player on an English client break the same way)
			local pieceList = word:find("[\227-\233\239]") and {} or nil
			if pieceList then
				local at = 1
				while at <= #word do
					local s, e = word:find("^[\227-\233\239][\128-\191]*", at)
					if not s then s, e = word:find("^[^\227-\233\239]+", at) end
					pieceList[#pieceList + 1] = word:sub(s, e)
					at = e + 1
				end
			end
			local whole = word
			for p = 1, pieceList and #pieceList or 1 do
			word = pieceList and pieceList[p] or whole
			local joined = pieceList and p > 1
			local try = plain and word or cur == "" and word or (cur .. (joined and "" or " ") .. word)
			local wide = (plain or cur ~= "") and T.MeasureText(try, px, weight) or 0
			local to = plain and cur ~= "" and far + (joined and 0 or space) + wide or wide
			-- (#265 #269 #270) 7% over the font table (was 4): the game draws small text about 6% wider than the font table (2.4.3 run 3);
			-- a spare line costs a little height, a cut line loses words
			if cur ~= "" and to * slack > room then n, cur, far = n + 1, word, wide else cur, far = try, to end
			end
		end
		total = total + n
	end
	return math.max(1, total)
end
T.ParaLines = paraLines

-- T.ParaFit(fs, lines, heightOf) -> lines, height: the game's own answer decides a paragraph's lines (the cure behind #387).
-- fs: a wrapping label with its width and its text already set; lines: Wuber's estimate (paraLines); heightOf(n): the
-- label's height for n lines. The estimate is the first guess: when the game does not say "cut", that is all (one
-- question). When it does, the game's own line count is taken; when its lines still do not fit (a font whose lines stand
-- further apart), one more line at a time, a few times. Still cut after that: a word wider than the row, which no height
-- cures, so back to the count the game gave (no empty lines for it). A client without the methods keeps the estimate.
-- tight: also the other way, for words with something close under them (a row): an estimate of more lines than the game draws leaves an
-- empty one there, so its own count is taken, as long as nothing is cut at that; and a font whose lines stand further apart than ours
-- gets the few pixels it needs, not a whole line.
local FIT = { tall = 4000, grow = 4 }
function T.ParaFit(fs, lines, heightOf, tight)
	local function hold(n)
		Try(fs, "SetMaxLines", math.ceil(n) + 1)
		local h = heightOf(n)
		fs:SetHeight(h)
		return h
	end
	local hgt = hold(lines)
	if Try(fs, "IsTruncated") ~= true then
		local drawn = tight and lines > 1 and tonumber(Try(fs, "GetNumLines")) or lines
		if drawn < 1 or drawn >= lines then return lines, hgt end
		for more = 0, 0.75, 0.25 do
			local least = hold(drawn + more)
			if Try(fs, "IsTruncated") ~= true then return drawn, least end
		end
		return lines, hold(lines)
	end
	local cap = math.max(FIT.grow, math.ceil(lines / 2))
	Try(fs, "SetMaxLines", 0)
	fs:SetHeight(FIT.tall)
	local n = tonumber(Try(fs, "GetNumLines"))
	local cut = true
	if n and n > lines then
		lines = math.floor(n)
		hold(lines)
		cut = Try(fs, "IsTruncated") == true
	else
		hold(lines)
	end
	local more, step = 0, tight and 0.25 or 1
	while cut and more < cap do
		more = more + step
		hold(lines + more)
		cut = Try(fs, "IsTruncated") == true
	end
	if cut then more = 0 end
	hgt = hold(lines + more)
	return tight and more > 0 and tonumber(Try(fs, "GetNumLines")) or lines + more, hgt
end

function T.Para(parent, px, colour, width, weight)
	local fs = T.Text(parent, px, colour or "muted", "LEFT", weight or "regular")
	fs:SetWidth(width)
	Try(fs, "SetWordWrap", true)
	Try(fs, "SetNonSpaceWrap", false)
	Try(fs, "SetJustifyV", "TOP")
	fs.paraW = width
	-- (wave 4) Chinese is written without spaces: the game must be allowed to wrap between characters (English: as built)
	function fs.Breaks(self)
		return W.Locale and W.Locale.Code and (W.Locale.Code() == "zhCN" or W.Locale.Code() == "zhTW") or self.paraBreak or false
	end
	function fs.SetPara(self, text)
		local cjk = self:Breaks()
		if cjk ~= (self.paraCJK or false) then self.paraCJK = cjk Try(self, "SetNonSpaceWrap", cjk) end
		local lines = paraLines(text, px, weight or "regular", self.paraW, self.paraSlack)
		-- one line: as it always was; each further line adds the label's own step (its drawn size and line spacing)
		local step = T.DrawnSize(px) + (tonumber(Try(self, "GetSpacing")) or T.Spacing(px))
		local one = math.ceil((T.SIZE[px] or tonumber(px) or T.SIZE.body) * 1.32 + 1) + 2
		-- the text first, then the game is asked whether the estimated lines hold it (T.ParaFit)
		self:SetText(text)
		local hgt
		lines, hgt = T.ParaFit(self, lines, function(n) return one + (n - 1) * step end, self.paraTight)
		self.paraLines, self.paraH = lines, hgt
		return hgt
	end
	return fs
end

---------------------------------------------------------------------------
-- Design round 2: the list row. Every list of Wuber is rows inside ONE card (T.RowGroup).
---------------------------------------------------------------------------

-- T.RowGroup(parent, width[, opts]) -> group: one card (the card colour, corner 14) that holds rows.
--   opts: { colour = the card's colour ("card") }. group.rows (in the order made), group.width, group.bg.
-- group:Row(opts) -> row. opts:
--   title, sub      the words: the title white, the second line grey. Both WRAP: they are never cut, never "...".
--   icon            a glyph name (Media), drawn violet in a round violet-soft disc (row.disc, row.icon); or
--   avatar          a frame the caller made (it is parented to the row and placed where the disc would be).
--   right           "chevron" (row.chevron, grey) | "switch" (row.switch, T.Toggle as it is; opts.on its start,
--                   opts.onChange(on, switch)) | "value" (row.value, grey; opts.chevron = true adds a chevron
--                   after it) | "price" (row.value, gold, bold) | "button" (row.button, ONE small second-kind
--                   button with opts.value as its words; opts.buttonW its width, else fitted) | nil.
--   value           the words of a value, price or button.
--   below           a frame the caller made (a slider, a set of segments, a field): it goes under the words,
--                   from the title's left to the row's right pad, and the row grows by its height.
--   onClick(row)    the row is pressed like every control (T.Press: the pressed fill and the one click
--                   sound on mouse down) and lights under the mouse. With right = "button" the button gets it.
--   tip             { title, body } (title defaults to the row's title): on the row and on its control.
-- (row.title:SetText, row.sub:SetText and row.value:SetText are SetTitle, SetSub and SetValue.)
-- row.title, row.sub, row.switch / row.value / row.button / row.chevron, row.textX (where the title starts),
-- row:SetTitle(t), row:SetSub(t), row:SetValue(t), row:SetShown(on) (they lay the group out again),
-- row:Wash() (a soft violet wash over the row that fades away: a search match), row:Unwash() (off at once), row.divider.
-- group:Layout() -> the card's height. A row is 44 high with one line, 56 with two, taller when its words wrap
-- or it has something below. Between shown rows a one-pixel divider in "line" that starts where the title
-- starts; none after the last shown row. A hidden row takes no room. group.onLayout(group, h) is called after.
-- T.RowHeading(parent, text[, group]) -> a quiet sentence-case heading (grey, sub size); with group it sits
-- 8 above the card, in line with the card's first words. heading.gap = 8.
-- (3.0.0) group:Fit(width) -> height: the rows at another width (they wrap again).
local ROW = { two = 56, disc = 32, textPad = 7, between = 2, title = "body", sub = "caption",
	wash = 0.18, washHold = 0.6, washFade = 0.9, button = 30, headGap = 8, belowUp = 6, clear = { 0.129, 0.118, 0.231, 0 } }
local ROW_LOOK = { one = "row.h", pad = "pad.card", gap = "gap.big" } -- (3.0.0) these are the look table's
T.ROW = setmetatable(ROW, { __index = function(_, k) return ROW_LOOK[k] and T.Look(ROW_LOOK[k]) end })

local Row = {}
local Group = {}

local function rowRoom(row)
	local right = row.rightW > 0 and (row.rightW + ROW.gap) or 0
	return math.max(40, row.group.width - row.textX - right - ROW.pad)
end

-- T.PlaceOnce(frame, point, rel, relPoint, x, y): the same as frame:ClearAllPoints() then frame:SetPoint(...), but a
-- frame that already stands exactly there (one point, the same anchor and offsets) is left alone: a redraw that
-- changes nothing then makes no layout work in the game.
function T.PlaceOnce(frame, point, rel, relPoint, x, y)
	x, y = x or 0, y or 0
	if tonumber(Try(frame, "GetNumPoints")) == 1 then
		local ok, p, r, rp, px, py = pcall(frame.GetPoint, frame, 1)
		px, py = tonumber(px), tonumber(py)
		if ok and p == point and r == rel and (rp or p) == (relPoint or point) and px and py
			and math.abs(px - x) < 0.001 and math.abs(py - y) < 0.001 then
			return false
		end
	end
	frame:ClearAllPoints()
	frame:SetPoint(point, rel, relPoint or point, x, y)
	return true
end

-- one row's height, its words placed for it. Unchanged words, room and sizes give the same height, so the answer
-- from last time stands (nothing is measured, set or placed again).
local function anchored(f) return f == nil or (tonumber(Try(f, "GetNumPoints")) or 0) > 0 end
local function rowLayout(row)
	local belowH = row.below and (tonumber(Try(row.below, "GetHeight")) or 0) or -1
	local room = rowRoom(row)
	local sig = table.concat({ row.titleText, row.subText, row.markLineText or "", room, row.textX, belowH, tostring(row.below), row.lead and 1 or 0,
		row.rightFrame and 1 or 0, T.DrawnSize(ROW.title), T.DrawnSize(ROW.sub), T.Spacing(ROW.title), T.Spacing(ROW.sub),
		T.textEpoch or 0 }, "\1") -- (a text refresh, e.g. the font arriving, lays every row out again: its words are set again)
	-- (review) and only while every part it places still stands where it put it: other code (a card's chips) may have cleared one
	if row.laySig == sig and row.layH and math.abs((tonumber(Try(row, "GetHeight")) or -1) - row.layH) < 0.001
		and anchored(row.title) and (row.subText == "" or anchored(row.sub)) and ((row.markLineText or "") == "" or anchored(row.markLine)) and anchored(row.below) and anchored(row.lead)
		and anchored(row.rightFrame) then
		return row.layH
	end
	row.laySig = nil
	row.laying = true
	local hasSub = row.subText ~= ""
	-- (3.0.0) one long word that would be cut beside the control: the control goes under the words, and they get the whole width
	local under = false
	if row.rightFrame and row.rightW > 0 and row.kind ~= "chevron" then
		local need = math.max(longest(row.title, row.titleText, room), hasSub and longest(row.sub, row.subText, room) or 0)
		if need > room then under, room = true, math.max(room, row.group.width - row.textX - ROW.pad) end
		row.title.paraBreak = need > room or nil -- (wider than even that: broken inside the word, never "...")
		row.sub.paraBreak = row.title.paraBreak
	end
	-- (2.8.0) a mark over the title (Row:SetMark): a short gold line, part of the words' height
	local mh = 0
	if row.markLine then
		if (row.markLineText or "") ~= "" then
			row.markLine.paraW = room
			row.markLine:SetWidth(room)
			mh = row.markLine:SetPara(row.markLineText) + ROW.between
			row.markLine:Show()
		else
			row.markLine:Hide()
		end
	end
	row.title.paraW, row.title.paraTight, row.sub.paraTight = room, true, true
	row.title:SetWidth(room)
	local th = row.title:SetPara(row.titleText)
	Try(row.title, "SetJustifyV", "MIDDLE") -- (its box is a little taller than its lines: the air is the same over and under them)
	local sh = 0
	if hasSub then
		row.sub.paraW = room
		row.sub.paraSlack = row.opts and row.opts.subSlack -- (a long paragraph that wraps late: a row may ask for a wider margin than the 7%)
		row.sub:SetWidth(room)
		sh = row.sub:SetPara(row.subText) + ROW.between
		row.sub:Show()
	else
		row.sub:Hide()
	end
	local words = mh + th + sh
	local top = math.max(hasSub and ROW.two or ROW.one, words + ROW.textPad * 2)
	local y = math.floor((top - words) / 2)
	if mh > 0 then T.PlaceOnce(row.markLine, "TOPLEFT", row, "TOPLEFT", row.textX, -y) end
	T.PlaceOnce(row.title, "TOPLEFT", row, "TOPLEFT", row.textX, -(y + mh))
	if hasSub then T.PlaceOnce(row.sub, "TOPLEFT", row.title, "BOTTOMLEFT", 0, -ROW.between) end
	local mid = mh > 0 and not hasSub and y + mh + th / 2 or top / 2 -- (a mark and a title alone: the switch stands level with the title)
	if under then
		T.PlaceOnce(row.rightFrame, "TOPRIGHT", row, "TOPRIGHT", -ROW.pad, -(top - ROW.textPad + ROW.between))
		top = top - ROW.textPad + ROW.between + (tonumber(Try(row.rightFrame, "GetHeight")) or 0) + ROW.pad
	end
	local h = top
	if row.below then
		local bh = tonumber(Try(row.below, "GetHeight")) or 0
		T.PlaceOnce(row.below, "TOPLEFT", row, "TOPLEFT", row.textX, -(top - ROW.belowUp))
		h = top - ROW.belowUp + bh + ROW.pad
	end
	-- the disc and the control at the right sit at the middle of the words' part
	if row.lead then
		T.PlaceOnce(row.lead, "CENTER", row, "TOPLEFT", ROW.pad + ROW.disc / 2, -mid)
	end
	if row.rightFrame and not under then
		T.PlaceOnce(row.rightFrame, "RIGHT", row, "TOPRIGHT", -ROW.pad, -mid)
	end
	row.wordsH = top
	row.under = under -- (UI.Settings.Rows: such a row's words have the whole width, whatever stands beside its switch)
	row:SetHeight(h)
	row.laying = nil
	row.laySig, row.layH = sig, h
	return h
end

function Row:SetTitle(t)
	t = tostring(t or "")
	if t == self.titleText then return end
	self.titleText = t
	self.group:Layout()
end
-- (2.8.0) a short gold line over the row's title ("You Drive, You Decide" on the settings its setup asks about);
-- "" takes it away. It wraps like the title and the row grows. (row.markLine: row.mark is a caller's own field, e.g. a badge)
function Row:SetMark(t)
	t = tostring(t or "")
	if t == (self.markLineText or "") then return end
	self.markLineText = t
	if t ~= "" and not self.markLine then self.markLine = T.Para(self, ROW.sub, "gold", 100, "bold") end
	self.group:Layout()
end
function Row:SetSub(t)
	t = tostring(t or "")
	if t == self.subText then return end
	self.subText = t
	self.group:Layout()
end
-- the words of the value, price or button at the right; the row's words get the room that is left
function Row:SetValue(t)
	t = tostring(t or "")
	if t == self.valueText then return end
	self.valueText = t
	if self.button then
		if not self.buttonFixedW then
			local bw = math.max(56, math.ceil(T.MeasureText(t, "body", "bold")) + 28)
			self.buttonMinW = bw
			if self.button.label and self.button.label.wuberBox then
				self.button.label.wuberBox.min = bw
			end
			self.button:SetWidth(bw)
			if self.button.label and self.button.label.wuberBox then
				self.button.label.wuberBox.keep = nil
			end
		end
		if self.button.label then self.button.label:SetText(t) end
		self.rightW = math.max(self.buttonMinW or 0, tonumber((self.button:GetWidth())) or 0)
	elseif self.value then
		self.valueRaw(self.value, t)
		local w = math.ceil(T.MeasureText(t, ROW.title, self.kind == "price" and "bold" or "medium")) + 2
		self.value:SetWidth(w)
		self.rightW = w + (self.chevron and 18 or 0)
		self.rightFrame:SetWidth(math.max(1, self.rightW))
	end
	self.group:Layout()
end
function Row:SetShown(on)
	on = on and true or false
	if on then self:Show() else self:Hide() end
	if self.off == not on then return end
	self.off = not on
	self.group:Layout()
end
-- a search match: a soft violet wash that holds a moment and fades away (never a solid violet card)
function Row:Wash()
	local wash = self.wash
	if not wash then
		wash = CreateFrame("Frame", nil, self)
		wash:SetAllPoints(self)
		-- (faint from its first colour on: while the page fades in the game takes no change of a strength, so a full one would stay)
		wash.fill = T.Rounded(wash, { T.C.accent[1], T.C.accent[2], T.C.accent[3], ROW.wash }, T.CORNER.radius, "BACKGROUND", 2)
		wash.fill:SetColor("accent", ROW.wash) -- (by its name: another theme repaints it)
		wash:SetScript("OnUpdate", function(w, elapsed)
			w.left = (w.left or 0) - (tonumber(elapsed) or 0)
			if w.left <= 0 then
				w.fill:SetShown(false)
				w:Hide()
				return
			end
			w.fill:SetAlpha(math.min(1, w.left / ROW.washFade))
		end)
		self.wash = wash
	end
	wash.left = ROW.washHold + ROW.washFade
	wash.fill:SetShown(true)
	wash.fill:SetAlpha(1)
	wash:Show()
end
-- the wash off at once (the search was cleared)
function Row:Unwash()
	if self.wash then
		self.wash.fill:SetShown(false)
		self.wash:Hide()
	end
end

-- row.title:SetText, row.sub:SetText and row.value:SetText are SetTitle, SetSub and SetValue: a caller that
-- holds the label and sets its words still gets a row that fits them
local function routed(row, fs, setter)
	local raw = fs.SetText
	fs.SetText = function(self, t)
		if row.laying then return raw(self, t) end
		return setter(row, t)
	end
	return raw
end

local function rowTip(frame, row, tip)
	T.Tip(frame, function() return (type(tip) == "table" and tip.title) or row.titleText end,
		type(tip) == "table" and tip.body or nil)
end

function Group:Row(opts)
	opts = opts or {}
	local group = self
	local row = CreateFrame(opts.onClick and opts.right ~= "button" and "Button" or "Frame", nil, group)
	for k, v in pairs(Row) do row[k] = v end
	row.group, row.kind, row.opts = group, opts.right, opts
	row.titleText, row.subText, row.valueText = tostring(opts.title or ""), tostring(opts.sub or ""), tostring(opts.value or "")
	row:SetWidth(group.width)
	row.textX = ROW.pad + 4
	if opts.icon then
		row.lead = CreateFrame("Frame", nil, row)
		row.lead:SetSize(ROW.disc, ROW.disc)
		row.disc = T.Circle(row.lead, ROW.disc, "accent", "ARTWORK")
		softDisc(row.disc) -- (by its name: another theme repaints it)
		T.AfterFade(row.lead, row.disc, softDisc) -- (made while its page fades in it would stay solid, and hide the icon)
		row.disc:SetPoint("CENTER", row.lead, "CENTER")
		row.icon = T.Icon(row.lead, opts.icon, 16, "accent", "OVERLAY")
		row.icon:SetPoint("CENTER", row.lead, "CENTER")
		row.textX = ROW.pad + ROW.disc + ROW.gap
	elseif opts.avatar then
		row.lead = opts.avatar
		Try(row.lead, "SetParent", row)
		row.avatar = opts.avatar
		row.textX = ROW.pad + ROW.disc + ROW.gap
	end
	row.title = T.Para(row, ROW.title, "white", 100, "bold")
	row.sub = T.Para(row, ROW.sub, "muted", 100, "regular")
	routed(row, row.title, Row.SetTitle)
	routed(row, row.sub, Row.SetSub)
	-- the control at the right
	row.rightW = 0
	local kind = opts.right
	if kind == "switch" then
		row.switch = T.Toggle(row, opts.on, function(on, t)
			if opts.onChange then return opts.onChange(on, t) end -- (false: the switch goes back)
		end)
		row.switch.row = row
		row.rightFrame, row.rightW = row.switch, 44
	elseif kind == "button" then
		local words = row.valueText
		local bw = tonumber(opts.buttonW) or math.max(56, math.ceil(T.MeasureText(words, "body", "bold")) + 28)
		row.button = T.Pill(row, words, "dark", bw, ROW.button)
		row.buttonFixedW = tonumber(opts.buttonW) ~= nil
		row.buttonMinW = bw
		row.button.row = row
		-- (text fit) the button grows from bw in another language; the row's words then get the room that is left
		T.Box(row.button.label, row.button, { min = bw, pad = ROW.button, onGrow = function(b)
			local was = row.rightW
			row.rightW = math.max(row.buttonMinW or bw, tonumber((b:GetWidth())) or bw)
			if was ~= row.rightW and type(row.group) == "table" and row.group.Layout then row.group:Layout() end
		end })
		if opts.onClick then
			row.button:SetScript("OnClick", function(b)
				if b.inactive then return end
				local ok, err = pcall(opts.onClick, row, b)
				if not ok then W.Error("row", err) end
			end)
		end
		row.rightFrame, row.rightW = row.button, math.max(bw, tonumber((row.button:GetWidth())) or bw)
	elseif kind == "chevron" or kind == "value" or kind == "price" then
		local holder = CreateFrame("Frame", nil, row)
		holder:SetSize(12, 20)
		local chev = kind == "chevron" or (kind == "value" and opts.chevron)
		if chev then
			row.chevron = T.Icon(holder, "chevron", 12, "offText", "OVERLAY")
			row.chevron:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
		end
		if kind ~= "chevron" then
			row.value = T.Text(holder, ROW.title, kind == "price" and "gold" or "muted", "RIGHT", kind == "price" and "bold" or "medium")
			row.value:SetPoint("RIGHT", holder, "RIGHT", chev and -18 or 0, 0)
			local w = math.ceil(T.MeasureText(row.valueText, ROW.title, kind == "price" and "bold" or "medium")) + 2
			row.value:SetWidth(w)
			row.value:SetText(row.valueText)
			row.valueRaw = routed(row, row.value, Row.SetValue)
			row.rightW = w + (chev and 18 or 0)
		else
			row.rightW = 12
		end
		holder:SetWidth(math.max(1, row.rightW))
		row.rightFrame = holder
	end
	if opts.below then
		row.below = opts.below
		Try(row.below, "SetParent", row)
	end
	-- the line under the row: from where the title starts to the card's edge
	row.divider = T.Line(row, "hair", nil, "ARTWORK")
	row.divider:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", row.textX, 0)
	row.divider:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
	Try(row, "EnableMouse", true)
	if opts.onClick and kind ~= "button" then
		row:RegisterForClicks("LeftButtonUp")
		row.fill = T.Rounded(row, ROW.clear, T.CORNER.radius, "BACKGROUND", 1, nil, "late")
		row:SetScript("OnEnter", function(r) r.fill:SetColor("hover") end)
		row:SetScript("OnLeave", function(r) r.fill:SetColor(ROW.clear) end)
		row:SetScript("OnClick", function(r)
			local ok, err = pcall(opts.onClick, r)
			if not ok then W.Error("row", err) end
		end)
		T.Press(row, { fill = row.fill, pressed = "line", hover = "hover", rest = ROW.clear })
	end
	if opts.tip ~= false then
		rowTip(row, row, opts.tip)
		if row.switch then rowTip(row.switch, row, opts.tip) end
		if row.button then rowTip(row.button, row, opts.tip) end
	end
	group.rows[#group.rows + 1] = row
	return row
end

function Group:Layout()
	-- (speed, job 2749) during a text refresh the card is laid out once, at its end (T.HoldLayout, Theme.Tokens)
	if T.HoldLayout and T.HoldLayout(self) then return self.height or 0 end
	return self:LayoutNow()
end

-- (speed, 2.9.0) a row just added at the card's end: lay out that row alone under the others, the same as LayoutNow
-- would place it (the rows above are where they were). Building a long Settings card row by row laid every row out
-- again for each new one; the first open of the window builds Settings in one script run.
function Group:LayoutAppended(row)
	if T.HoldLayout and T.HoldLayout(self) then return self.height or 0 end
	local rows = self.rows
	if rows[#rows] ~= row or self.wuberLaidRows ~= #rows - 1 then return self:LayoutNow() end
	if row.off then return self:LayoutNow() end
	local prev
	for i = #rows - 1, 1, -1 do if not rows[i].off then prev = rows[i] break end end
	local y = prev and (self.height or 0) or 0
	local h = rowLayout(row)
	T.PlaceOnce(row, "TOPLEFT", self, "TOPLEFT", 0, -y)
	if prev then prev.divider:Show() end
	row.divider:Hide()
	y = y + h
	self.height = y
	self.wuberLaidRows = #rows
	self:SetHeight(math.max(1, y))
	if type(self.onLayout) == "function" then pcall(self.onLayout, self, y) end
	return y
end

-- (#317) the card laid out now, even inside a text refresh: for a page that needs the card's real height to place what is under it
function Group:LayoutNow()
	local y, last, at = 0, nil, T.scaleEpoch or 0
	for _, row in ipairs(self.rows) do
		if not row.off then
			local h = rowLayout(row)
			T.PlaceOnce(row, "TOPLEFT", self, "TOPLEFT", 0, -y)
			if row.hairAt ~= at then
				row.hairAt = at
				T.Hairline(row.divider)
			end
			row.divider:Show()
			y = y + h
			last = row
		end
	end
	if last then last.divider:Hide() end
	self.height = y
	self.wuberLaidRows = #self.rows
	self:SetHeight(math.max(1, y))
	if type(self.onLayout) == "function" then pcall(self.onLayout, self, y) end
	return y
end

function Group:Fit(width)
	if not near(self.width, width) then
		self.width = width
		self:SetWidth(width)
		for _, row in ipairs(self.rows) do row:SetWidth(width) end
	end
	return self:LayoutNow()
end

function T.RowGroup(parent, width, opts)
	opts = opts or {}
	local group = CreateFrame("Frame", nil, parent)
	group:SetSize(width, 1)
	for k, v in pairs(Group) do group[k] = v end
	group.width, group.rows, group.height = width, {}, 0
	group.snapRows = true -- (whole rows) a scroll list takes this card's rows as its rows, not the card
	group.bg = T.Rounded(group, opts.colour or "card", T.CORNER.radius, "BACKGROUND", 0)
	-- (2.9.1) Glass: only the card's fill lets a living skin's backdrop through (opts.solid: never)
	if not opts.solid and type(T.Glass) == "function" then T.Glass(group.bg) end
	if not opts.colour then sheetSkin(group, "plain") end
	return group
end

-- (2.6.0 look) T.FlatCard(frame, fill, opts): the one flat-card look (Ride's driver list, the Drive console). The fill
-- (a T.Rounded slice, default frame.bg) takes the colour of the surface the card sits on: opts.surface (a token,
-- "panel") at opts.alpha (nil: the token's own; 0: see-through, for a card on the window's art, which no one token
-- matches). The card gets a 1 px edge in the "line" token (frame.edge: a T.Rounded laid on Media/rounded_edge, the
-- outline of the rounded corner only, at the card's own edge, one sublevel OVER the fill: a filled shape under the
-- fill would show through a see-through card as a solid panel); opts.edge = false keeps an edge of the card's own instead. frame.flatColour and
-- frame.flatAlpha are the rest colour a hover's OnLeave goes back to. Tokens only (every theme recolours it); no blur,
-- no shadow, no gradient. Returns frame.
function T.FlatCard(frame, fill, opts)
	opts = opts or {}
	fill = fill or frame.bg
	local colour = type(fill) == "table" and type(fill.SetColor) == "function"
	-- (2.9.1) Glass: the fill only, never the frame's alpha (opts.solid: never)
	if colour and type(T.Glass) == "function" then T.Glass(fill, opts.solid ~= true) end
	-- (a row group on glass is a surface of the look's already: that one paints itself, and its line is the card's)
	local function skinned() return T.GlassWindow() and frame.surface and frame.bg == frame.surface.fill end
	local function paintEdge(glass)
		if frame.edge and opts.edge ~= false then
			if skinned() then
				if frame.edge ~= frame.surface.edge then frame.edge:SetShown(false) end
				frame.edge = frame.surface.edge
				return
			end
			local c, alpha = T.Look("plain.border"), T.Look("plain.borderAlpha")
			if not glass then frame.edge:SetColor("line")
			elseif frame.edge.Fade then frame.edge:Fade(c, c, alpha, T.Look("plain.borderLow"))
			else frame.edge:SetColor(c, alpha) end
		end
	end
	-- (3.0.0) on glass the look table's "plain" card; what the caller names wins
	local function paint(glass)
		local mine = glass and not opts.surface
		frame.flatColour = opts.surface or mine and T.Look("plain.fill") or "panel"
		frame.flatAlpha = opts.alpha or mine and T.Look("plain.alpha") or nil
		-- (a row group on glass keeps its look's own fill: a colour its caller named is for the painted handset)
		if colour and not (opts.surface and skinned()) then (skinned() and frame.bg or fill):SetColor(frame.flatColour, frame.flatAlpha) end
		paintEdge(glass)
	end
	onGlass(frame, paint)
	frame.flatKey = frame.flatKey or {}
	T.OnTheme(frame.flatKey, function() if T.GlassWindow() then paint(true) end end) -- (another look: another strength, another line)
	if opts.edge ~= false and not frame.edge then
		local function makeEdge()
			if frame.edge then return end
			if skinned() then frame.edge = frame.surface.edge return end
			local layer, sub = "BACKGROUND", 0
			local m = type(fill) == "table" and type(fill.parts) == "table" and fill.parts.M
			if m and m.GetDrawLayer then layer, sub = m:GetDrawLayer() end
			-- (its strength from the start: under a fade, as when its page opens, the game takes no other. One that is fainter at the foot
			-- has it in its gradient: that lies on a full one)
			local glass, rest = T.GlassWindow(), "line"
			local low = glass and T.Look("plain.borderLow")
			if glass and not low then
				local r, g, b, a = T.RGB(T.Look("plain.border"), T.Look("plain.borderAlpha"))
				rest = { r, g, b, a }
			end
			frame.edge = T.Edge(frame, rest, T.CORNER.radius, layer or "BACKGROUND", math.min(7, (tonumber(sub) or 0) + 1))
			if low then paintEdge(true) end
		end
		-- (login memory) a card nobody has seen yet gets its edge the first time it shows: the cards built at login
		-- under a closed window (the Drive console's, the driver rows') do not hold nine textures each until then
		if Try(frame, "IsVisible") == true or type(frame.HookScript) ~= "function" then
			makeEdge()
		else
			frame:HookScript("OnShow", makeEdge)
		end
	end
	return frame
end

function T.RowHeading(parent, text, group)
	local h = T.Text(parent, ROW.sub, "muted", "LEFT", "regular")
	h.gap = ROW.headGap
	h:SetText(text or "")
	if group then h:SetPoint("BOTTOMLEFT", group, "TOPLEFT", ROW.pad + 4, ROW.headGap) end
	return h
end

---------------------------------------------------------------------------
-- Round seven (the author's picked mockups): solid tags and the safety card
---------------------------------------------------------------------------

-- Words or a glyph on a violet fill are ink, never white (white on violet is 2.8 to 1). onViolet(fill): is this fill
-- the theme's violet, drawn solid? litText(fill, text): the text colour to use on that fill. (The same two as in
-- Theme.Widgets: Forms has no dependency on it.)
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

-- T.Tag(parent, text, opts): a solid pill sized to its words, with an optional icon or dot
-- (the map's zone pill, the destination chips, "TIME SAVED", the stat pills).
-- opts: fill (colour, "card"), text (colour, "white"), size (a T.SIZE name, "sub"), weight ("medium"),
--   h (28), icon (a Media name), iconColour, iconSize, dot (a colour), pad (14), min (width)
-- tag:SetTag(text, fill, textColour) changes the words (and colours) and refits the width.
-- tag:SetChosen(on): the chosen one of a set (a filter chip): violet with ink words; at rest card with muted words.
-- (design 1) Words and the icon on a violet fill are always ink, whatever colour the caller asks for.
function T.Tag(parent, text, opts)
	opts = opts or {}
	local h = opts.h or 28
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(60, h)
	local fill0 = opts.fill or "card"
	f.fill = T.PillFill(f, fill0, h, "BACKGROUND", 1)
	local pad = opts.pad or 14
	local lead = pad
	if opts.icon then
		local is = opts.iconSize or math.floor(h * 0.5)
		f.icon = T.Icon(f, opts.icon, is, litText(fill0, opts.iconColour or opts.text or "white"), "ARTWORK")
		f.icon:SetPoint("LEFT", f, "LEFT", pad - 2, 0)
		lead = pad - 2 + is + 6
	elseif opts.dot then
		f.dot = T.Circle(f, 7, opts.dot, "ARTWORK")
		f.dot:SetPoint("LEFT", f, "LEFT", pad - 2, 0)
		lead = pad - 2 + 7 + 6
	end
	f.label = T.Text(f, opts.size or "sub", litText(fill0, opts.text or "white"), "LEFT", opts.weight or "medium")
	f.label:SetPoint("LEFT", f, "LEFT", lead, 0)
	f.lead, f.pad, f.minW = lead, pad, opts.min or 0
	WidgetsMod.Small(f, lead + pad, h)
	f.fillColour, f.textColour, f.iconColour = fill0, opts.text or "white", opts.iconColour or opts.text or "white"
	function f.SetTag(self, t, fill, tc)
		t = t or ""
		if fill then self.fillColour = fill self.fill:SetColor(fill) end
		if tc then self.textColour = tc end
		if fill or tc then
			self.label:SetTextColor(T.RGB(litText(self.fillColour, self.textColour)))
			if self.icon then self.icon:SetVertexColor(T.RGB(litText(self.fillColour, self.iconColour))) end
		end
		if self.label.wuberText ~= t then self.label:SetText(t) end -- (the same words are not set again)
		local tw = T.TextWidth(self.label, t)
		if not tw or tw <= 0 then tw = #t * 6 end
		WidgetsMod.SmallOwn(self, math.max(self.minW, math.floor(self.lead + tw + self.pad + 0.5)))
	end
	function f.SetChosen(self, on)
		self:SetTag(self.label:GetText(), on and "accent" or "card", on and "ink" or "muted")
	end
	f:SetTag(text)
	return f
end

-- T.AlertCard(parent, w, h): the safety card (a wrong summoner zone, a stranger's trade, PvP on the way): a dark
-- fill, a red edge, a warning sign, a bold red line and a white one. Red is the one warning colour.
-- card:SetAlert(head, body) fills it; card:SetCompact(true) is the 50 high form (no ring, smaller words).
-- (3.0.0) Its colours are the look table's "alert" card; card:Fit(width) wraps both lines, however many, and grows.
local function alertFit(f, width)
	local head, body, m = f.head.wuberText or "", f.body.wuberText or "", f.fitted
	if not moved(m, f, width, head, body, f.compact) and near(f:GetWidth(), width) and near(f:GetHeight(), m.height) then return m.height end
	local x, top, gap = f.compact and 16 or 62, f.compact and 6 or 14, f.compact and 2 or 4
	-- (a word that does not fit beside the ring gets the ring's room too)
	local bare = not f.compact and math.max(longest(f.head, head), body ~= "" and longest(f.body, body) or 0) > width - x - 14
	if bare then x = 16 end
	f.ring:SetShown(not f.compact and not bare)
	f.mark:SetShown(not f.compact and not bare)
	f.head:SetPoint("TOPLEFT", f, "TOPLEFT", x, -top)
	local room = math.max(1, width - x - 14)
	local tall = top + T.FitPart(f.head, room)
	if body ~= "" then tall = tall + gap + T.FitPart(f.body, room) end
	m.height = math.ceil(math.max(f.compact and 50 or 62, tall + top)) -- (62: the ring and its air)
	f:SetSize(width, m.height)
	return m.height
end
function T.AlertCard(parent, w, h)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	asKind(f, "alert")
	f.fitted, f.Fit = {}, alertFit
	f.ring = T.Icon(f, "ring", 34, "red", "ARTWORK") -- (T.Icon: a theme repaints it, as it does the words)
	f.ring:SetPoint("LEFT", f, "LEFT", 16, 0)
	f.mark = T.Text(f, "heading", "red", "CENTER", "bold")
	f.mark:SetPoint("CENTER", f.ring, "CENTER", 0, 1)
	f.mark:SetText("!")
	f.head = T.Text(f, "body", "red", "LEFT", "bold")
	f.head:SetPoint("TOPLEFT", f, "TOPLEFT", 62, -14)
	f.head:SetWidth(w - 76)
	f.body = T.Text(f, "caption", "white", "LEFT", "regular")
	f.body:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -4)
	f.body:SetWidth(w - 76)
	Try(f.body, "SetWordWrap", true)
	Try(f.body, "SetMaxLines", 2)
	function f.SetAlert(self, head, body)
		self.head:SetText(head or "")
		self.body:SetText(body or "")
	end
	-- (r19, F3) the same words and colours in less room: no warning ring, a smaller head and
	-- body, 50 high (folded Confirm, when the sheet is full). SetCompact(false) puts it back.
	function f.SetCompact(self, on)
		on = on and true or false
		if self.compact == on then return end
		self.compact = on
		self:SetHeight(on and 50 or h)
		for _, k in ipairs({ "ring", "mark" }) do
			if on then self[k]:Hide() else self[k]:Show() end
		end
		self.head:ClearAllPoints()
		self.head:SetPoint("TOPLEFT", self, "TOPLEFT", on and 16 or 62, on and -6 or -14)
		self.head:SetWidth(on and (w - 32) or (w - 76))
		T.SetFont(self.head, on and "sub" or "body", "bold")
		self.body:ClearAllPoints()
		self.body:SetPoint("TOPLEFT", self.head, "BOTTOMLEFT", 0, on and -2 or -4)
		self.body:SetWidth(on and (w - 32) or (w - 76))
		T.SetFont(self.body, "caption", "regular")
	end
	return f
end

---------------------------------------------------------------------------
-- Design round 4 (quick win 7): a one-line label that is cut shows its whole text on hover
---------------------------------------------------------------------------

-- T.CutOneLine(fs): is this label a one-line T.Text label that is cut right now? The game's own answer
-- (IsTruncated) when it gives one, the measured width otherwise. A label allowed more lines is never "cut" here.
function T.CutOneLine(fs)
	if type(fs) ~= "table" or type(fs.GetText) ~= "function" then return false end
	if fs.wuberWrapOn or fs.wuberWrapped or (tonumber(fs.wuberLines) or 0) >= 2 or (tonumber(fs.wuberMaxLines) or 0) >= 2 then return false end
	local text = Try(fs, "GetText")
	if type(text) ~= "string" or text == "" then return false end
	local game = Try(fs, "IsTruncated")
	if type(game) == "boolean" then return game end
	local room = tonumber(Try(fs, "GetWidth")) or 0
	return room > 0 and T.TextWidth(fs) > room + 1
end

-- T.WholeOnHover(fs, owner): hovering owner shows fs's whole text when fs is a one-line label that is cut at that
-- moment (nothing extra when it fits), on the tip card: the registered labels go in owner.wuberWholes, which T.Tip's own
-- hover reads (Theme.Widgets showTip): the whole words come first, the owner's own tip words after them. owner: a frame;
-- default the nearest ancestor of the label (the parent, at most 3 up) that takes the mouse and is no bigger than a row
-- (WHOLE_MAX_H: never the whole window), so the hover rides on a control that is already hovered and its highlight is
-- never stolen; only when there is none, a thin frame over the label that takes hovers only (never clicks: it is made
-- only where the client can say so). Secure (protected) frames are left alone. Safe to call again.
local WHOLE_MAX_H = 90

local function wholeOwner(fs, parent)
	local up = parent
	for _ = 1, 3 do
		if not up then break end
		if Try(up, "IsMouseEnabled") == true and (tonumber(Try(up, "GetHeight")) or 0) <= WHOLE_MAX_H then return up end
		up = Try(up, "GetParent")
	end
	if Try(parent, "IsProtected") == true then return nil end -- (asked before a frame is made: a cut label is looked at with every redraw)
	if type(parent.SetMouseClickEnabled) == "function" or type(parent.SetPropagateMouseClicks) == "function" then
		local owner = CreateFrame("Frame", nil, parent)
		owner:SetAllPoints(fs)
		Try(owner, "EnableMouse", true)
		Try(owner, "SetMouseClickEnabled", false)
		-- (only a client with no SetMouseClickEnabled: clicks are already off above, so they pass through without it)
		-- restricted (1.60.1) in a fight AND in a battleground or arena match out of combat: the game blocked it there with
		-- "Interface action failed because of an AddOn" (a player's report, 20 Dec 2026), so never under W.Restricted
		if type(owner.SetMouseClickEnabled) ~= "function" and not W.Restricted() then Try(owner, "SetPropagateMouseClicks", true) end
		owner.wuberWholeMouse = true
		return owner
	end
end

function T.WholeOnHover(fs, owner)
	if type(fs) ~= "table" or fs.wuberWhole or type(fs.GetParent) ~= "function" then return fs end
	local parent = Try(fs, "GetParent")
	if not owner then
		if not parent then return fs end
		owner = wholeOwner(fs, parent)
		if not owner then return fs end
	end
	if Try(owner, "IsProtected") == true or Try(parent, "IsProtected") == true or type(owner.HookScript) ~= "function" then return fs end
	fs.wuberWhole = owner
	if not owner.wuberWholes then owner.wuberWholes = {} end
	T.TipHook(owner)
	if owner.wuberWholeMouse then Try(owner, "SetMouseClickEnabled", false) end -- (again, last: as T.TipArea does)
	owner.wuberWholes[#owner.wuberWholes + 1] = fs
	return fs
end

---------------------------------------------------------------------------
-- (3.0.0) T.ItemRow: one row for a driver, a rider, a trip, a Mage or a crew member
---------------------------------------------------------------------------

-- T.ItemRow(parent, { left =, right =, mod =, air = }) -> row, a button drawn as a card.
--   left   "avatar" (a disc with the first letter of who), "badge" (the driver's badge: icon = a W.BADGES id or "crown", else
--          the letter), "icon" (a glyph, or num, in a disc), or none
--   right  an ordered list of "price" (copper or words), "value" (grey words), "heart", "stars" (0 to 5), "button" (offer),
--          "switch" (an offer with on, or a plain on), "up" and "down" (offers: two small arrows), "chevron"; or
--          { kind, field =, caption = }: that control from another field, with a word under it. What has no value is hidden.
--   mod    whose Acts its offers run (row.mod may be set later)
--   air    the least room over and under the words (7); 11: a row of three lines breathes as one of two does
-- row.below: a part of the caller's own (with Fit), under everything else while it is shown, from the words' left edge to the row's right
--   room; whoever shows or hides it counts row.layout up.
-- row:Set{ kind = a card kind ("plain"), title, tone, sub, subTone, icon, iconTone, num, who, dot (a colour), chips, price, value,
--   fav, stars, on, offer, switch, up, down, tip (words, or a function asked under the mouse), picked,
--   off (it looks dim. Why it can't be picked now: a click says so and row.onClick isn't called, as b:SetOff; true: no more than
--   dim, the click arrives) }. nil: an empty row.
--   chips: { { id, text, icon, tone, tip }, ... } under the words, wrapping. icon: a glyph, a picture of Media, "badge:<id>",
--   "title:<id>" (a medal) or "glow:<tier>" (GLOW UP). One without text is its picture alone.
-- Every word wraps; nothing is cut. Where the words would get too little room the button goes under them, then the stars, the
-- switch and the price. The button has room for its offer's question from the start, and gets it for what it says (b:Say).
-- Everything is copied: row.wuberShown is what is drawn, and what a click means (in a T.List its item).
--   row.onClick(row, mouseButton), row.onHold(row) (held for half a second: then no click), row.onHeart(row, on) and
--   row.onSwitch(row, on) (both may answer false: it goes back). A click that began on another item does nothing. What a click
--   turned stays so through another theme; the next redraw shows what the data says.
-- row:Fit(width) -> height. row:Clean(): nothing of the item before is left (T.List calls it).
do
	local ITEM = { chip = 20, chipGap = 4, chipIcon = 12, picture = 18, small = 14, between = 6, button = 30, heart = 28, least = 0.3, dim = 0.55,
		hold = 0.5, dot = 8, top = 7 }
	local FIELD = { price = "price", value = "value", heart = "fav", stars = "stars", button = "offer", switch = "switch", up = "up", down = "down" }
	local DROPS = { "button", "stars", "switch", "value", "price" }

	-- a name's first letter, whole (a letter may be several bytes)
	local function initial(who)
		local letter = tostring(who):match("^[%z\1-\127\194-\244][\128-\191]*") or ""
		return #letter == 1 and letter:upper() or letter
	end

	-- a row's words lie on glass, on any card kind: an older colour name gives way to the role that is made to read there
	local READS = { muted = "quiet", gold = "fare", amber = "vig", red = "warn", glow = "good", accent = "crossing", teal = "coupon" }
	local function toneOf(tone) return READS[tone] or tone end

	-- the width some words ask for on one line, and that of their longest word, at their own size (Theme.Flow draws a word that is
	-- wider than all the room smaller)
	local function asks(fs) return W.Mod("Theme.Flow").Need(fs) end

	-- a chip's or a badge's picture; a glyph takes the tone, a picture in full colour keeps its own -> whether it is a glyph
	local PLAIN_WHITE = { chevron = true, back = true, pin = true, ring = true, circle = true }
	local function picture(tex, name, tone)
		local what, id = tostring(name):match("^(%a+):(.+)$")
		local fx = type(W.FX) == "table" and W.FX or {}
		local done = false
		if what == "badge" then
			done = T.SetBadgeIcon(tex, id)
		elseif what == "glow" and fx.GlowBadge then
			done = fx.GlowBadge(tex, id)
		elseif what == "title" and fx.TitleSheet and fx.TitleSheet(id) then
			local sheet = fx.TitleSheet(id)
			local info = fx.SheetInfo(sheet)
			tex:SetTexture(info and T.MEDIA .. "fx\\" .. info.file)
			tex:SetTexCoord(fx.FrameCoords(sheet, fx.TitleFirst(id)))
			done = true
		elseif not what then
			T.SetIcon(tex, name)
			if T.ATLAS[name] or PLAIN_WHITE[name] then
				tex:SetVertexColor(T.RGB(tone))
				return true
			end
			done = true
		end
		tex:SetVertexColor(1, 1, 1, done and 1 or 0)
		return false
	end

	-- a small part lying on the row takes the mouse for its tooltip and passes the rest on: the row still lights, presses and
	-- is clicked under it
	local function through(f, row)
		local function pass(name) return function(_, ...) local fn = row:GetScript(name) if fn then fn(row, ...) end end end
		f:SetScript("OnEnter", pass("OnEnter"))
		f:SetScript("OnLeave", pass("OnLeave"))
		f:SetScript("OnMouseDown", pass("OnMouseDown"))
		local up = pass("OnMouseUp")
		f:SetScript("OnMouseUp", function(self, button)
			up(self, button)
			if (button == "LeftButton" or button == "RightButton") and row:IsMouseOver() then row:Click(button) end
		end)
	end

	-- a click turned the heart or a switch: the row's own copy says so too (another theme draws it again from that), and in a list
	-- the next redraw paints the row whether or not the item changed: what the engine says counts
	local function turned(row, c, on)
		local drawn = row.wuberDrawn
		if type(drawn[c.field]) == "table" then
			drawn[c.field].on = on
		elseif c.field == "switch" and drawn.switch == nil then
			drawn.on = on
		else
			drawn[c.field] = on
		end
		T.Forget(row)
	end

	-- The controls at the right. make(row, c) -> its frame; set(c, v, row) -> width, height, and true when its words are others.
	-- fit(c, width) -> height: for what may get less than the width it asked for. c.m: what it measured last.
	local CTL = {}
	local function words(size, tone, weight)
		return {
			make = function(row) return T.Text(row, size, tone, "RIGHT", weight) end,
			set = function(c, v)
				local fs = c.frame
				fs:SetText(type(v) == "number" and c.kind == "price" and W.Money(v) or tostring(v))
				fs:SetTextColor(T.RGB(tone))
				local other = moved(c.m, fs, fs.wuberText)
				if other then c.m.w, c.m.h = asks(fs), T.DrawnSize(fs.wuberBase) + 4 end
				return c.m.w, c.m.h, other
			end,
			fit = function(c, width)
				c.frame:SetJustifyH(c.drops and "LEFT" or "RIGHT")
				return T.FitPart(c.frame, width) + 4
			end,
		}
	end
	CTL.price, CTL.value = words(ROW.title, "fare", "bold"), words("sub", "quiet", "medium")
	CTL.heart = {
		make = function(row, c)
			local h = CreateFrame("Button", nil, row)
			h:SetSize(ITEM.heart, ITEM.heart)
			h.outline = T.Icon(h, "heart_outline", 16, "quiet", "ARTWORK")
			h.fill = T.Icon(h, "heart", 16, "red", "ARTWORK")
			h.outline:SetPoint("CENTER", h, "CENTER")
			h.fill:SetPoint("CENTER", h, "CENTER")
			function h.SetFav(self, on)
				self.on = on and true or false
				self.fill:SetShown(self.on)
				self.outline:SetShown(not self.on)
			end
			h:SetScript("OnEnter", function(self) self.outline:SetVertexColor(T.RGB("white")) end)
			h:SetScript("OnLeave", function(self) self.outline:SetVertexColor(T.RGB("quiet")) end)
			h:SetScript("OnClick", function(self)
				local on = not self.on
				self:SetFav(on)
				if type(row.onHeart) == "function" then
					local ran, answer = W.Safe("row", row.onHeart, row, on)
					if (not ran or answer == false) and self.on == on then return self:SetFav(not on) end
				end
				turned(row, c, self.on)
				if T.MayMove(self) ~= "off" then A.Pop(self, 0.3) end
			end)
			T.Press(h)
			T.Tip(h, W.L["Favourite"], function(self)
				if self.on then return W.L["Remove from your favourites."] end
				return W.L["Add to your favourites: we'll tell you when they come online."]
			end)
			return h
		end,
		set = function(c, v)
			c.frame:SetFav(v)
			return ITEM.heart, ITEM.heart
		end,
	}
	CTL.stars = {
		make = function(row)
			local f = CreateFrame("Frame", nil, row)
			f:SetSize(5 * 13 - 1, 12)
			f.stars = {}
			for i = 1, 5 do
				f.stars[i] = T.Icon(f, "star", 12, "gold", "ARTWORK")
				f.stars[i]:SetPoint("LEFT", f, "LEFT", (i - 1) * 13, 0)
			end
			return f
		end,
		set = function(c, v)
			local n = tonumber(v) or 0
			for i, star in ipairs(c.frame.stars) do star:SetVertexColor(T.RGB(i <= n and "gold" or "off")) end
			return 5 * 13 - 1, 12
		end,
	}
	CTL.button = {
		make = function(row)
			local b = T.Pill(row, "", "dark", nil, ITEM.button)
			b:Stands()
			b.wuberOn = row
			return b
		end,
		set = function(c, v, row)
			local b = c.frame
			b:Offer(v, row.mod)
			return b:flowNeed(), ITEM.button, moved(c.m, b, b.label.wuberText, v.foot, inPlace(b))
		end,
		fit = function(c, width) return c.frame:Fit(width) end,
	}
	CTL.switch = {
		make = function(row, c)
			local t = T.Toggle(row, false, function(on) return row.onSwitch and row.onSwitch(row, on) end)
			function t.onTurn(on) turned(row, c, on) end
			return t
		end,
		set = function(c, v, row)
			c.offered = c.offered or type(v) == "table"
			if type(v) == "table" then
				c.frame:Offer(v, row.mod)
			else
				if c.offered then c.frame:Offer(nil) end -- (an offer before it: its click, its reason and its tooltip go)
				c.offered = false
				if c.frame.on ~= (v and true or false) then c.frame:SetOn(v) end
				c.frame:Show()
			end
			return 44, 24
		end,
	}
	local function arrow(turnBy)
		return {
			make = function(row)
				local b = T.RoundButton(row, "chevron", 22, "raised")
				Try(b.glyph, "SetRotation", turnBy)
				return b
			end,
			set = function(c, v, row)
				c.frame:Offer(v, row.mod)
				return 22, 22
			end,
		}
	end
	CTL.up, CTL.down = arrow(math.pi / 2), arrow(-math.pi / 2)
	CTL.chevron = {
		make = function(row) return T.Icon(row, "chevron", 12, "offText", "ARTWORK") end,
		set = function() return 12, 12 end,
	}

	-- shows one control or hides it -> whether that changes where things stand
	local function setControl(row, c, data)
		local v = data[c.field or ""]
		if c.kind == "chevron" then v = true elseif c.kind == "switch" and v == nil and c.field == "switch" then v = data.on end
		local on = v ~= nil and v ~= ""
		if not on then
			if c.frame then c.frame:Hide() end
			if c.under then c.under:Hide() end
		else
			if not c.frame then
				c.frame = CTL[c.kind].make(row, c)
				if c.caption then
					c.under = T.Text(row, "caption", "quiet", "CENTER", "regular")
					c.under:SetText(c.caption)
				end
			end
			local w, h, words = CTL[c.kind].set(c, v, row)
			c.frame:Show()
			if c.under then
				c.under:Show()
				if moved(c.cap, c.under, c.caption) then c.cap.w = math.ceil(T.FitWidth(c.under, c.caption)) end
				w, c.capH = math.max(w, c.cap.w), 2 + T.TextHeight(c.under, 1)
			end
			if c.w ~= w or c.h ~= h or words then c.w, c.h, on = w, h, 1 end
		end
		local other = c.on ~= on
		c.on = on and true or false
		return other
	end

	local function chipAt(row, i)
		local c = row.chips[i]
		if c then return c end
		c = CreateFrame("Frame", nil, row)
		c:SetSize(ITEM.chip, ITEM.chip)
		-- (a bed that keeps the words as readable as on the card, and a thin line in their colour)
		-- (both faint from their first colour on: see Row:Wash)
		c.fill = T.PillFill(c, { T.C.black[1], T.C.black[2], T.C.black[3], 0.30 }, ITEM.chip, "BACKGROUND", 3)
		c.fill:SetColor("black", 0.30)
		c.line = T.Edge(c, { T.C.quiet[1], T.C.quiet[2], T.C.quiet[3], 0.45 }, nil, "BACKGROUND", 4)
		c.icon = T.Icon(c, "star", ITEM.chipIcon, "white", "ARTWORK")
		c.label = T.Text(c, "caption", "white", "LEFT", "bold")
		c.m = {}
		through(c, row)
		-- (one without words: its tip is the tooltip's first line)
		local function tipOf(self)
			local tip = self.tip
			if type(tip) == "function" then tip = tip(self) end
			return tip
		end
		T.Tip(c, function(self)
			local text = self.label.wuberText or ""
			if text ~= "" then return text end
			local tip = tipOf(self)
			return type(tip) == "string" and tip or nil
		end, function(self) return (self.label.wuberText or "") ~= "" and tipOf(self) or nil end)
		row.chips[i] = c
		return c
	end
	local function setChip(row, c, chip)
		local tone, text = toneOf(chip.tone or "quiet"), chip.text or ""
		local glyph = chip.icon and picture(c.icon, chip.icon, tone)
		c.icon:SetShown(chip.icon ~= nil)
		c.label:SetText(text)
		c.label:SetTextColor(T.RGB(tone))
		c.fill:SetShown(text ~= "")
		c.line:SetShown(text ~= "")
		c.line:SetColor(tone, 0.45)
		c.tip = chip.tip
		c:EnableMouse(chip.tip ~= nil)
		local size = text ~= "" and ITEM.chipIcon or (glyph and ITEM.small or ITEM.picture)
		if chip.icon then
			c.icon:SetSize(size, size)
			c.icon:ClearAllPoints()
			if text ~= "" then c.icon:SetPoint("LEFT", c, "LEFT", 7, 0) else c.icon:SetPoint("CENTER", c, "CENTER") end
		end
		local w = ITEM.chip
		if text ~= "" then
			local x = chip.icon and 7 + size + 4 or 9
			if c.textAt ~= x then
				c.textAt = x
				c.label:ClearAllPoints()
				c.label:SetPoint("LEFT", c, "LEFT", x, 0)
			end
			if moved(c.m, c, text) then c.m.w, c.words = asks(c.label), true end
			w, c.beside = x + c.m.w + 9, x + 9
		end
		c:Show()
		if c.w == w and c.on and not c.words then return false end
		c.w, c.on, c.words = w, true, nil
		return true
	end
	-- a chip at the width it gets: its words wrap where that is less than they ask for
	local function fitChip(c, width)
		local h = ITEM.chip
		if (c.label.wuberText or "") ~= "" then h = math.max(h, T.FitPart(c.label, math.max(1, width - c.beside)) + 6) end
		c:SetSize(width, h)
		c.fill:SetHeight(h)
		c.line.refit()
		return h
	end

	-- the disc at the left
	local function setLead(row, data, kind)
		local lead = row.lead
		if not lead then return end
		local name, text = nil, ""
		if data.num ~= nil then
			text = tostring(data.num)
		elseif row.left == "icon" then
			name = data.icon
		elseif row.left == "badge" and data.icon == "crown" then
			name = "crown"
		elseif row.left == "badge" and data.icon and T.BadgeTexture(data.icon) then
			name = "badge:" .. data.icon
		elseif data.who ~= nil then
			text = initial(data.who)
		end
		lead:SetShown(name ~= nil or text ~= "")
		lead.letter:SetText(text)
		lead.letter:SetTextColor(T.RGB("white"))
		lead.icon:SetShown(name ~= nil)
		local art = row.left == "badge" and name ~= nil
		lead.disc:SetShown(not art)
		lead.disc.wuberTone, lead.disc.wuberLetter = data.iconTone, name == nil
		softDisc(lead.disc)
		if not lead.disc.wuberSoft then
			lead.disc.wuberSoft = true
			T.AfterFade(lead, lead.disc, softDisc)
		end
		if name then
			if art and name ~= "crown" then
				T.SetBadgeIcon(lead.icon, data.icon, kind == "vig")
				lead.icon:SetVertexColor(1, 1, 1, 1)
			else
				picture(lead.icon, name, data.iconTone or (art and "founder") or "accent")
			end
			local size = art and (name == "crown" and 24 or ROW.disc) or 16
			lead.icon:SetSize(size, size)
		end
	end

	-- under the mouse and pressed: a plain card takes the colours of a quiet button, any other a step of its own fill
	local function paintOver(row)
		local how = row.wuberPressed and 2 or row.wuberOver and row.onClick and not row.inactive and 1 or nil
		local kind = row.cardKind
		if not how then
			row.surface:SetKind(kind)
		elseif kind == "plain" or kind == "raised" then -- (of the look's own colours)
			row.bg:SetColor(T.Look(how == 2 and "ghost.press" or "ghost.hover"))
		else
			local r, g, b = T.RGB(T.Look(kind .. ".fill"))
			local by = (T.IsLight() and -0.04 or 0.04) * how
			row.bg:SetColor({ math.max(0, math.min(1, r + by)), math.max(0, math.min(1, g + by)), math.max(0, math.min(1, b + by)), 1 }, T.Look(kind .. ".alpha"))
		end
	end

	-- everything that has a colour (again after another theme: a tone may need another step to read)
	local function paintTones(row)
		local data = row.wuberDrawn
		row.title:SetTextColor(T.RGB(toneOf(data.tone or "white")))
		row.sub:SetTextColor(T.RGB(toneOf(data.subTone or "quiet")))
	end

	-- the row's own copy of what it was given; offers and chips too, so nothing drawn changes when the data is filled again
	local function copy(v)
		if type(v) ~= "table" then return v end
		local c = {}
		for k, x in pairs(v) do c[k] = copy(x) end
		return c
	end

	local Item = {}

	function Item.Set(row, data)
		local drawn = row.wuberDrawn
		if type(data) ~= "table" then data = {} elseif data == drawn then data = copy(drawn) end
		for k in pairs(drawn) do drawn[k] = nil end
		for k, v in pairs(data) do drawn[k] = copy(v) end
		if not row.wuberListed then row.wuberShown = drawn end -- (in a T.List: the item, which T.Changed copied)
		data = drawn
		local kind = data.kind or "plain"
		local card = kind == "plain" and data.picked and "picked" or kind
		if row.cardKind ~= card then
			asKind(row, card)
		end
		local other = false
		row.title:SetText(data.title or "")
		row.sub:SetText(data.sub or "")
		paintTones(row)
		setLead(row, data, kind)
		if (row.dotOn or false) ~= (data.dot ~= nil) then
			row.dotOn, other = data.dot ~= nil, true
			if not row.dot then row.dot = T.Circle(row, ITEM.dot, "good", "ARTWORK") end
			row.dot:SetShown(row.dotOn)
		end
		if data.dot then row.dot:SetVertexColor(T.RGB(data.dot)) end
		for _, c in ipairs(row.controls) do other = setControl(row, c, data) or other end
		local chips = data.chips or {}
		for i, chip in ipairs(chips) do other = setChip(row, chipAt(row, i), chip) or other end
		for i = #chips + 1, #row.chips do
			local c = row.chips[i]
			if c.on then
				c.on, other = false, true
				c:Hide()
			end
		end
		if other then row.layout = row.layout + 1 end
		pickedEdge(row, data.picked and kind ~= "plain") -- (a plain one is the look's "picked" card)
		row.inactive = type(data.off) == "string" -- (T.Press: no press and no sound)
		local alpha = data.off and ITEM.dim or 1
		if row.alphaNow ~= alpha then
			row.alphaNow = alpha
			row:SetAlpha(alpha)
		end
		T.RefreshTip(row)
	end

	-- words at a width -> their height
	local function wordsHigh(fs, room)
		if (fs.wuberText or "") == "" then return 0 end
		return T.FitPart(fs, room)
	end

	-- the controls in a line from right to left, ending at x -> the room they took
	local function wide(row, under)
		local w = 0
		for _, c in ipairs(row.controls) do
			if c.on and (c.drops or false) == under then w = w + c.w + (w > 0 and T.Look("gap.usual") or 0) end
		end
		return w
	end
	-- one control gets a width: how tall it is there (c.tall, with the word under it)
	local function size(c, width)
		local fit = CTL[c.kind].fit
		c.wide = width
		c.partH = fit and math.max(c.h, fit(c, width)) or c.h
		c.tall = c.partH + c.capH
	end
	local function put(row, c, x, y)
		local lift = c.capH / 2
		T.PlaceOnce(c.frame, "CENTER", row, "TOPLEFT", x + c.wide / 2, -(y - lift))
		if c.under then T.PlaceOnce(c.under, "TOP", row, "TOPLEFT", x + c.wide / 2, -(y - lift + c.partH / 2 + 2)) end
	end

	-- the words under the title at this width -> their height. Several parts ("12 shards · not in your group") that need more than one line
	-- break only between two of them, and the dot there goes; one sentence gets lines about even, so that no word stands alone.
	local function subHigh(row, room)
		local fs, line = row.sub, row.subLine
		local said = T.AtDots(fs, line, room)
		if said ~= fs.wuberText then fs:SetText(said) end
		row.subSaid = said
		local h = wordsHigh(fs, room)
		if h <= T.DrawnSize(ROW.sub) * 1.6 or said:find("\n", 1, true) or said:find("|n", 1, true) then return h end
		local least, wide = math.max(math.floor(room / 2), (select(2, asks(fs)))), room
		while wide - least > 2 do
			local try = math.floor((least + wide) / 2)
			if wordsHigh(fs, try) > h + 1 then least = try else wide = try end
		end
		return wordsHigh(fs, wide)
	end

	function Item.Fit(row, width)
		if (row.sub.wuberText or "") ~= row.subSaid then row.subLine = row.sub.wuberText or "" end -- (the words as they were given)
		local m, title, sub = row.fitted, row.title.wuberText or "", row.subLine
		if not moved(m, row, width, title, sub, row.layout) and near(row:GetWidth(), width) and near(row:GetHeight(), m.height) then return m.height end
		local pad, gap = ROW.pad, T.Look("gap.usual")
		local x = pad + 4
		if row.lead then x = pad + ROW.disc + ROW.gap end
		if row.dotOn then x = x + ITEM.dot + 6 end
		-- what does not fit beside the words goes under them
		for _, c in ipairs(row.controls) do c.drops = false end
		local least = math.max(width * ITEM.least, (select(2, asks(row.title))), (select(2, asks(row.sub))))
		least = math.min(least, width - x - pad)
		local beside = wide(row, false)
		local function room() return width - x - pad - (beside > 0 and beside + gap or 0) end
		for _, kind in ipairs(DROPS) do
			for _, c in ipairs(row.controls) do
				if c.kind == kind and c.on and room() < least then
					c.drops = true
					beside = wide(row, false)
				end
			end
		end
		local space = math.max(1, room())
		local titleH, subH = wordsHigh(row.title, space), subHigh(row, space)
		local headH = titleH + (subH > 0 and subH + ROW.between or 0)
		local tallest = row.lead and ROW.disc or 0
		for _, c in ipairs(row.controls) do
			if c.on then size(c, c.drops and math.min(c.w, width - pad - x) or c.w) end
			if c.on and not c.drops then tallest = math.max(tallest, c.tall) end
		end
		-- the disc and the controls stand at the middle of the words; the chips start under all of them
		local own = subH > 0 and ROW.two or ROW.one
		local mid = math.max(own, headH + 2 * (row.air or ITEM.top), tallest + 2 * ITEM.top) / 2
		local top = mid - headH / 2
		T.PlaceOnce(row.title, "TOPLEFT", row, "TOPLEFT", x, -math.floor(top))
		if subH > 0 then T.PlaceOnce(row.sub, "TOPLEFT", row, "TOPLEFT", x, -math.floor(top + titleH + ROW.between)) end
		if row.lead then T.PlaceOnce(row.lead, "CENTER", row, "TOPLEFT", pad + ROW.disc / 2, -mid) end
		if row.dotOn then T.PlaceOnce(row.dot, "CENTER", row, "TOPLEFT", x - 6 - ITEM.dot / 2, -math.floor(top + T.DrawnSize(ROW.title) / 2 + 1)) end
		local at = width - pad - beside
		for _, c in ipairs(row.controls) do
			if c.on and not c.drops then
				put(row, c, at, mid)
				at = at + c.wide + gap
			end
		end
		local bottom = mid + math.max(headH, 0) / 2
		-- chips, as many side by side as fit; in the words' own room while a control stands beside them
		local cx, cy, right, lineH = x, bottom + ITEM.between, x + space, 0
		if cy >= mid + tallest / 2 + 2 then right = width - pad end
		for _, c in ipairs(row.chips) do
			if c.on then
				if cx > x and cx + math.min(c.w, right - x) > right then
					cx, cy, lineH = x, cy + lineH + ITEM.chipGap, 0
					if cy >= mid + tallest / 2 + 2 then right = width - pad end
				end
				local w = math.min(c.w, right - x)
				lineH = math.max(lineH, fitChip(c, w))
				T.PlaceOnce(c, "TOPLEFT", row, "TOPLEFT", cx, -cy)
				cx = cx + w + ITEM.chipGap
				bottom = cy + lineH
			end
		end
		-- and what went under the words, line by line, each line at its own middle
		if wide(row, true) > 0 then
			local y, all = math.max(bottom, mid + tallest / 2) + ITEM.between, row.controls
			local i = 1
			while i <= #all do
				local ux, lineH, last = x, 0, i
				for k = i, #all do
					local c = all[k]
					if c.on and c.drops then
						if ux > x and ux + c.wide > width - pad then break end
						ux, lineH = ux + c.wide + gap, math.max(lineH, c.tall)
					end
					last = k
				end
				ux = x
				for k = i, last do
					local c = all[k]
					if c.on and c.drops then
						put(row, c, ux, y + lineH / 2)
						ux = ux + c.wide + gap
					end
				end
				if lineH > 0 then
					bottom = y + lineH
					y = bottom + ITEM.chipGap
				end
				i = last + 1
			end
		end
		m.height = math.ceil(math.max(2 * mid, bottom + pad - 2))
		if row.below and row.below:IsShown() then
			local h = T.FitPart(row.below, width - x - pad)
			T.PlaceOnce(row.below, "TOPLEFT", row, "TOPLEFT", x, -m.height)
			m.height = math.ceil(m.height + h)
		end
		row:SetSize(width, m.height)
		return m.height
	end

	-- its button asks for another width between two redraws (b:Say): the row is laid out again, and what it stands in
	function Item.Again(row, b)
		for _, c in ipairs(row.controls) do
			if c.frame == b and c.on then c.w, row.layout = b:flowNeed(), row.layout + 1 end
		end
		if row.wuberIn or row.wuberOn then relay(row) elseif row.fitted.height then row:Fit(row:GetWidth()) end -- (placed by hand)
	end

	function Item.Clean(row)
		row.turn = (row.turn or 0) + 1 -- (a click that began on the item before does nothing)
		row.holding, row.wuberOver, row.wuberPressed = nil, nil, nil
		if row.wuberTipShown then T.TipHide(row) end
		for _, c in ipairs(row.controls) do
			if c.on and c.frame.Offer then -- (no "Sure?", no "After combat" of the one before)
				c.on = false
				c.frame:Offer(nil)
			end
		end
		paintOver(row)
	end

	function T.ItemRow(parent, opts)
		opts = opts or {}
		local row = CreateFrame("Button", nil, parent)
		for k, fn in pairs(Item) do row[k] = fn end
		row:SetSize(tonumber(parent:GetWidth()) or 1, ROW.one)
		row.air = opts.air
		row.left, row.mod, row.controls, row.chips, row.wuberDrawn, row.fitted, row.layout = opts.left, opts.mod, {}, {}, {}, {}, 0
		if opts.left then
			local lead = CreateFrame("Frame", nil, row)
			lead:SetSize(ROW.disc, ROW.disc)
			lead.disc = T.Circle(lead, ROW.disc, "accent", "ARTWORK")
			lead.disc:SetPoint("CENTER", lead, "CENTER")
			lead.icon = T.Icon(lead, "star", 16, "accent", "OVERLAY")
			lead.icon:SetPoint("CENTER", lead, "CENTER")
			lead.letter = T.Text(lead, "body", "white", "CENTER", "bold")
			lead.letter:SetPoint("CENTER", lead, "CENTER")
			row.lead = lead
		end
		row.title = T.Text(row, ROW.title, "white", "LEFT", "bold")
		row.sub = T.Text(row, ROW.sub, "quiet", "LEFT", "regular")
		for i, entry in ipairs(opts.right or {}) do
			local c = type(entry) == "table" and { kind = entry.kind or entry[1], field = entry.field, caption = entry.caption } or { kind = entry }
			if not CTL[c.kind] then error("T.ItemRow: there is no control " .. tostring(c.kind), 2) end
			c.field, c.m, c.cap, c.capH = c.field or FIELD[c.kind], {}, {}, 0
			row.controls[i] = c
		end
		asKind(row, "plain")
		T.OnTheme(row.fitted, function() -- (the row's own key: T.OnTheme keeps one function for each)
			if row.cardKind ~= "plain" or row.wuberDrawn.title then Item.Set(row, copy(row.wuberDrawn)) end
		end)
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnEnter", function(self) self.wuberOver = true paintOver(self) end)
		row:SetScript("OnLeave", function(self) self.wuberOver, self.holding = nil, nil paintOver(self) end)
		row:SetScript("OnHide", function(self) self.wuberOver, self.holding = nil, nil end)
		row:SetScript("OnMouseDown", function(self, button)
			self.downOn, self.held = self.turn or 0, nil
			if button ~= "LeftButton" or type(self.onHold) ~= "function" then return end
			local token = {}
			self.holding = token
			W.After(ITEM.hold, function()
				if self.holding ~= token or self.downOn ~= (self.turn or 0) or not self:IsVisible() then return end
				self.holding, self.held = nil, true
				T.PressUp(self)
				W.Safe("row", self.onHold, self)
			end)
		end)
		row:SetScript("OnMouseUp", function(self) self.holding = nil end)
		row:SetScript("OnClick", function(self, button)
			local from, held = self.downOn, self.held
			self.downOn, self.held, self.holding = nil, nil, nil
			if held or (from and from ~= (self.turn or 0)) then return end
			if self.inactive then return tell(self.wuberDrawn.off) end
			if type(self.onClick) == "function" then W.Safe("row", self.onClick, self, button) end
		end)
		T.Press(row, { paint = paintOver, inactive = function(self) return type(self.onClick) ~= "function" end })
		T.Tip(row, function(self)
			local d = self.wuberDrawn
			return (d.tip ~= nil or type(d.off) == "string") and d.title or nil
		end, function(self)
			local d = self.wuberDrawn
			local tip = d.tip
			if type(tip) == "function" then tip = tip(self) end
			if type(d.off) ~= "string" then return tip end
			return { { d.off, "white" }, type(tip) == "string" and tip or nil }
		end)
		return row
	end
end

---------------------------------------------------------------------------
-- (3.0.0) T.List: rows of data
---------------------------------------------------------------------------

-- T.List(parent, opts) -> l, a frame. opts:
--   build(parent) -> row   makes one row: a T.ItemRow, or any part with Fit(width)
--   paint(row, item)       draws an item on it; called only when one of its fields changed
--   fields                 every field paint or a click reads (T.Changed's rule): row.wuberShown[field] is what was drawn
--   gap                    between two rows, a size name ("gap.small")
--   scroll                 true (when left out): the list scrolls, resting on whole rows, in the height it is given: in a
--                          column c:Add(list, { fill = true }); without a height it is as tall as its rows. false: it stands in
--                          a page that scrolls and is as tall as its rows.
--   colour                 the surface behind it, for the soft edges of a list that scrolls
--   max                    the most rows it draws (l.max, may change)
--   more(n, cut) -> words  the line under the list, in a place of its own: n rows are further down; or, cut = true, all that
--                          is left is what max kept out. nil or "": no words
--   empty(parent) -> part  shown when there is nothing; made when first needed
-- l:Set(items) -> how many are shown. An item is a table with an id of its own (a player's key, a trip's number) and keeps its
--   row as long as it is there, wherever it moves; the rows in view stay where they are. A row whose item went is cleaned
--   before another takes it. l:Row(id) -> its row, or nil.
-- Nothing runs while it stands still. No slot (UI.Slot) lies in a list: a row's click opens a page or selects.
do
	local STRIP = 8 -- over and under the words of the "more" line together
	local List = {}
	local lists = {} -- every one that was made (the game never takes a frame back)

	local function release(self, id)
		local row = self.byId[id]
		self.byId[id] = nil
		row:Hide()
		if type(row.Clean) == "function" then W.Safe("T.List", row.Clean, row) end
		T.Forget(row)
		self.free[#self.free + 1] = row
	end

	local function take(self, id)
		local row = table.remove(self.free)
		if not row then
			local ran, made = W.Safe("T.List", self.opts.build, self.content)
			if not ran or type(made) ~= "table" then return nil end
			row = made
			row.wuberListed, row.wuberOn = self, self
			row:Hide()
		end
		self.byId[id] = row
		return row
	end

	-- the "more" line: again whenever the list moved or its rows did
	local function cue(self)
		local line, opts = self.line, self.opts
		if not line then return end
		local s, n = self.scroll, 0
		if s then
			local bottom = (s.target or 0) + (tonumber(s:GetHeight()) or 0) + 0.5
			for i = #self.order, 1, -1 do
				if self.spans[i].bottom <= bottom then break end
				n = n + 1
			end
		end
		local cut = n == 0 and self.left > 0
		if n > 0 or cut then n = n + self.left end
		if self.cueN == n and self.cueCut == cut then return end
		self.cueN, self.cueCut = n, cut
		local ran, words = true, nil
		if n > 0 then ran, words = W.Safe("T.List", opts.more, n, cut) end
		line:SetText(ran and words or "")
	end

	-- where each row stands, before the items change: how far the rows in view moved is asked of these
	local function inView(self)
		local s, was = self.scroll, nil
		if not s or (s.target or 0) < 0.5 then return nil end
		local top, bottom = s.target, s.target + (tonumber(s:GetHeight()) or 0)
		for i, row in ipairs(self.order) do
			local at = self.spans[i]
			if at.bottom > top + 0.5 and at.top < bottom - 0.5 then
				was = was or {}
				was[#was + 1] = { row = row, id = self.ids[i], top = at.top }
			end
		end
		return was
	end
	-- the rows that were in view stay where they were: the list moves as far as most of them did (one that went to another
	-- place takes nobody with it)
	local function stay(self, was)
		local by = {}
		for _, one in ipairs(was) do
			if self.byId[one.id] == one.row then
				for i, row in ipairs(self.order) do
					if row == one.row then by[#by + 1] = self.spans[i].top - one.top end
				end
			end
		end
		if #by == 0 then return end
		table.sort(by)
		local shift = by[math.ceil(#by / 2)]
		if math.abs(shift) >= 0.5 then self.scroll:ScrollTo(self.scroll.target + shift, true) end
	end

	-- (l.busy: when its layout began, GetTime. One of an earlier frame was broken off by the game: it does not keep the rows of the old and the
	-- new list over each other for good)
	local function laying(self) return self.busy ~= nil and self.busy == GetTime() end
	local function lay(self, width)
		if laying(self) then return self.full or 0 end
		self.busy = GetTime()
		local gap, y = T.Look(self.opts.gap or "gap.usual") or 0, 0
		if not near(self:GetWidth(), width) then self:SetWidth(width) end
		for i, row in ipairs(self.order) do
			if i > 1 then y = y + gap end
			local h = T.FitPart(row, width)
			T.PlaceOnce(row, "TOPLEFT", self.content, "TOPLEFT", 0, -y)
			local at = self.spans[i] or {}
			self.spans[i] = at
			at.top, at.bottom = y, y + h
			y = y + h
			if not row:IsShown() then row:Show() end
		end
		for i = #self.spans, #self.order + 1, -1 do self.spans[i] = nil end
		-- nothing at all
		local none = #self.order == 0
		if none and self.none == nil and self.opts.empty then
			local ran, part = W.Safe("T.List", self.opts.empty, self.content)
			self.none = ran and part or false
		end
		if self.none then
			self.none:SetShown(none)
			if none then
				y = math.ceil(T.FitPart(self.none, width))
				T.PlaceOnce(self.none, "TOPLEFT", self.content, "TOPLEFT", 0, 0)
			end
		end
		-- the room of the "more" line, as tall as it ever was at this width: words that change as the list moves move no row
		local line, strip, s = self.line, 0, self.scroll
		local view = tonumber(self:GetHeight()) or 0
		if s and (view <= 1 or near(view, self.tall)) then view = nil end -- (nobody gave it a height: it is as tall as its rows)
		if line then
			local low = self.left > 0 or (view and y > view + 0.5)
			line:SetShown(low and true or false)
			if low then
				cue(self)
				if moved(self.lineAt, line, width) then self.lineH = T.TextHeight(line, 1) end
				self.lineH = math.max(self.lineH, T.FitPart(line, width))
				strip = self.lineH + STRIP
			end
		end
		self.full = math.ceil(y + strip)
		if s then
			if not view then
				self.tall = math.max(1, self.full)
				self:SetHeight(self.tall)
			end
			if self.strip ~= strip then
				self.strip = strip
				s:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, strip)
			end
			s:SetContentHeight(math.max(1, y))
			s:SetRows(not none and self.spans or nil)
			if none and s.target > 0 then s:ScrollTo(0, true) end
			local wheel = s.max > 0
			if self.wheel ~= wheel then -- (with nothing to scroll the wheel is the page's)
				self.wheel = wheel
				s:EnableMouseWheel(wheel)
			end
		else
			self.content:SetHeight(math.max(1, y))
			self:SetHeight(math.max(1, self.full))
		end
		cue(self)
		self.busy = nil
		return self.full
	end

	local function again(self)
		local width = tonumber(self:GetWidth()) or 0
		if width > 1 and (#self.order > 0 or self.full) then lay(self, width) end
	end

	-- the measuring rule: the height all its rows take (a list that scrolls keeps the height it was given)
	function List.Fit(self, width)
		return lay(self, width)
	end

	function List.Row(self, id) return self.byId[id] end

	-- one of its rows took another height by itself
	function List.Again(self)
		if self.wuberIn then relay(self) else again(self) end
	end

	function List.Set(self, items)
		local seen, order, ids, max = self.seen, self.order, self.ids, tonumber(self.max) or math.huge
		local was, n, wrong = inView(self), 0, nil
		self.left = 0
		for id in pairs(seen) do seen[id] = nil end -- (left there when the last one was broken off)
		local new = {}
		for _, item in ipairs(items or {}) do
			local id = type(item) == "table" and item.id or nil
			if id == nil or seen[id] then
				wrong = id == nil and "an item without an id" or "two items with one id"
			elseif n < max then
				n = n + 1
				seen[id], new[n] = item, id
			else
				self.left = self.left + 1
			end
		end
		if wrong then W.Error("T.List", wrong) end
		-- (from here to the last row the order is half old, half new. Painting a row can make the game tell a size, and that asks for a layout: it
		-- showed the rows just put away again, over the new ones, and nobody ever hid them)
		self.busy = GetTime()
		for id in pairs(self.byId) do if not seen[id] then release(self, id) end end
		local shown = 0
		for i = 1, n do
			local id = new[i]
			local item, row = seen[id], self.byId[id] or take(self, id)
			seen[id] = nil
			if row then
				local ran, changed = W.Safe("T.List", T.Changed, row, item, self.opts.fields)
				if ran and changed then ran = W.Safe("T.List", self.opts.paint, row, item) end
				if ran then
					shown = shown + 1
					order[shown], ids[shown] = row, id
				else
					release(self, id) -- (never a row that shows one item and means another)
				end
			end
		end
		for i = #order, shown + 1, -1 do order[i], ids[i] = nil, nil end
		self.busy, self.cueN = nil, nil
		local width = tonumber(self:GetWidth()) or 0
		if width > 1 then
			lay(self, width)
			if was then stay(self, was) end
		end
		return shown
	end

	function T.List(parent, opts)
		if type(opts) ~= "table" or type(opts.build) ~= "function" or type(opts.paint) ~= "function" or type(opts.fields) ~= "table" then
			error("T.List needs build, paint and fields", 2)
		end
		local l = CreateFrame("Frame", nil, parent)
		for k, fn in pairs(List) do l[k] = fn end
		l:SetHeight(1)
		l.opts, l.max, l.left = opts, opts.max, 0
		l.byId, l.free, l.order, l.ids, l.spans, l.seen, l.lineAt = {}, {}, {}, {}, {}, {}, {}
		if opts.scroll ~= false then
			local s = T.Scroll(l, { colour = opts.colour, snap = true, sleeps = true, size = 10, barOn = l }) -- (whole rows: its soft edge is no taller than their air)
			s:SetPoint("TOPLEFT", l, "TOPLEFT", 0, 0)
			s:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", 0, 0)
			l.scroll, l.content = s, s.content
			local fade = s.edgeFade -- (every move of a T.Scroll ends in its fades being brought up to date)
			local update = fade.Update
			function fade.Update(self)
				update(self)
				if not laying(l) then cue(l) end
			end
		else
			l.content = CreateFrame("Frame", nil, l)
			l.content:SetPoint("TOPLEFT", l, "TOPLEFT", 0, 0)
			l.content:SetPoint("TOPRIGHT", l, "TOPRIGHT", 0, 0)
			l.content:SetHeight(1)
		end
		if opts.more then
			l.line = T.Text(l, "caption", "quiet", "CENTER", "medium")
			l.line:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", 0, STRIP / 2)
			l.line:Hide()
		end
		l:HookScript("OnSizeChanged", again)
		l:HookScript("OnShow", function(self) if not self.wuberIn then again(self) end end)
		lists[#lists + 1] = l
		return l
	end

	-- another text size or a font that came late: a list in a column is asked by it, any other lays itself out again
	local function layShown()
		for i = 1, #lists do
			local l = lists[i]
			if not l.wuberIn and l:IsVisible() then again(l) end
		end
	end
	W.Listen("FONT_READY", layShown)
	W.Listen("TEXT_SCALE", layShown)
end
