-- Module: UI.Bug
-- Purpose: "Bug report", the one way to a report (3.0.0): the first row of Settings, and the typed commands that made one before. One sheet over
--   the window (T.Sheet; the window opens first when it is closed): press Ctrl+C, paste it at Bug.PAGE; the text stands ready and selected (an
--   addon cannot fill the clipboard by itself). Nothing is ever sent from here. And "Send feedback" (Help): a few words the Wuber Helper takes along.
--   And the claim of a Pioneer Driver place (the Drive page): the same sheet with the claim's text (DR.ClaimText) and "Done".
-- API: UI.Bug, UI.Bug.Open, UI.Bug.Close, UI.Bug.Shown, UI.Bug.Report, UI.Bug.OpenClaim, UI.Bug.CloseClaim, UI.Bug.ClaimShown, UI.Bug.PAGE, UI.Bug.CLAIM_PAGE, UI.Bug.NetReport, UI.Bug.MakeNameScrubber, UI.Bug.ScrubNames, UI.Bug.OpenImprove, UI.Bug.CloseImprove, UI.Bug.ImproveShown, UI.Bug.OpenNetReport, UI.Bug.CloseNetReport, UI.Bug.NetReportShown, UI.Bug.OpenFeedback, UI.Bug.CloseFeedback, UI.Bug.FeedbackShown
-- Internals: Mod.Data, Mod.Acts
-- Uses: UI.Kit
-- Later: UI.BugText (Mod.text, Mod.netReport: the text), Core.Words (W.NameScrubber, W.ScrubNames), Drive.Button (DR.Button.Docked), Net.Counts (W.NetSample), Drive.Rank (DR.ClaimText, DR.ClaimMade)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/bug_test.lua
-- From: new in Wuber 2.3.2
--
-- UI.Bug.Report() -> the whole text (UI.BugText). UI.Bug.frame: the sheet (f.step1, f.tick, f.step2, f.copy: T.Field, f.close: the x; f.holder:
-- the frame WuberBug it sits in); UI.Bug.feedbackFrame: that of Send feedback (f.note, f.send, f.status; WuberFeedback); UI.Bug.claimFrame: the claim (as the report, and f.main; WuberClaim). Each is built on its first open.
-- (3.0.0) What they say: Mod.Data (tests/v3_commands); what they do: Mod.Acts; both are drawn by one paint. The older reports (/wuber improve,
-- /wuber netreport) are this same one: their names stay for whoever calls them.

local _, W = ...
local Mod = W.Module("UI.Bug", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local call = KitMod.call
local T = W.Theme
local Try = T.Try
local UI = W.UI

local Bug = {}
UI.Bug = Bug

-- Where a report goes, each in one place: another address needs no new translation.
Bug.PAGE = "wuber.io/bug"
Bug.CLAIM_PAGE = "wuber.io/pioneer"

-- Names leave a text by the engine's rule (W.NameScrubber, Core.Words); these two names of it stay for whoever uses them.
function Bug.MakeNameScrubber(extra, extraSet) return W.NameScrubber(extra, extraSet) end
function Bug.ScrubNames(text, extra, extraSet) return W.ScrubNames(text, extra, extraSet) end

-- The text, made afresh. (UI.BugText is not there after an update without a restart: the head alone then says what to know.)
local function textMod() return W.modules["UI.BugText"] and W.Mod("UI.BugText") or nil end
function Bug.Report()
	local M = textMod()
	return M and M.text() or "Wuber bug report\nWuber " .. tostring(W.VERSION or "?") .. "\nVerdict:\n- an update is only half there, the game must be restarted\nDo this: close the game fully and start it again; a /reload is not enough.\n"
end
function Bug.NetReport()
	local M = textMod()
	return M and M.netReport() or nil
end

---------------------------------------------------------------------------
-- Send feedback (2.6.4, 09a): saved locally to WuberDB.feedback for Wuber Helper
---------------------------------------------------------------------------

local FEEDBACK_MAX = 500
local FEEDBACK_KEEP = 5
local FEEDBACK_TTL = 30 * 86400

local function trimUtf8(s, maxChars)
	if #s <= maxChars then return s end
	local count, i, n = 0, 1, #s
	while i <= n do
		local b = s:byte(i)
		if b < 128 or b >= 192 then
			count = count + 1
			if count > maxChars then return s:sub(1, i - 1) end
		end
		i = i + 1
	end
	return s
end

local function trimmed(raw)
	if type(raw) ~= "string" then return "" end
	return (raw:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function saveFeedback(raw)
	local text = trimmed(raw)
	if text == "" then return false end
	text = trimUtf8(text, FEEDBACK_MAX)
	local now = type(time) == "function" and time() or 0
	local id = string.format("%d-%06d", now, math.random(100000, 999999))
	if type(WuberDB) ~= "table" then WuberDB = {} end
	if type(WuberDB.feedback) ~= "table" then WuberDB.feedback = {} end
	local list = WuberDB.feedback
	while #list >= FEEDBACK_KEEP do table.remove(list, 1) end
	list[#list + 1] = { id = id, at = now, ver = W.VERSION, text = text }
	return true
end

local function pruneFeedback()
	local db = type(WuberDB) == "table" and WuberDB or nil
	local list = db and type(db.feedback) == "table" and db.feedback or nil
	if not list or #list == 0 then return end
	local sent = {}
	local raw = rawget(_G, "WuberHelperData")
	if type(raw) == "table" then
		local okIds, ids = pcall(function() return raw.feedbackSent end)
		if okIds and type(ids) == "string" then
			for id in ids:gmatch("[^,%s]+") do sent[id] = true end
		end
	end
	local now = type(time) == "function" and time() or 0
	local cutoff = now - FEEDBACK_TTL
	local kept = {}
	for _, e in ipairs(list) do
		if type(e) == "table" and type(e.id) == "string" and not sent[e.id] then
			local at = tonumber(e.at)
			if not at or at >= cutoff then kept[#kept + 1] = e end
		end
	end
	db.feedback = kept
end

W.OnLogin(function()
	if type(W.After) == "function" then W.After(5, pruneFeedback) end
end)

---------------------------------------------------------------------------
-- The sheets
---------------------------------------------------------------------------
-- (#952) The big Drive button while it is docked in the Drive tab's slot (FULLSCREEN_DIALOG, win + 100), else nil: a sheet at
-- DIALOG would sit under that docked button ("Open · waiting for riders") instead of covering the Drive tab whole.
local function dockedButton()
	local DR = W.Drive
	local B = type(DR) == "table" and DR.Button or nil
	local up = type(B) == "table" and type(B.Docked) == "function" and call(B.Docked) == true
		and DR.button ~= nil and call(DR.button.IsShown, DR.button) == true
	return up and DR.button or nil
end

-- [data]

local function onMac()
	local f = rawget(_G, "IsMacClient")
	return type(f) == "function" and W.Plain(f()) == true
end

-- what each sheet says, by mode; arg.note: what the player has typed; arg.copied: the copy keys were pressed on this text
local SAY = {}

function SAY.bug(out, arg)
	out.title = W.L["Bug report"]
	out.step1 = onMac() and W.L["1. Press Cmd+C"] or W.L["1. Press Ctrl+C"]
	out.step2 = W.Lf("2. Paste it at %s", Bug.PAGE)
	out.copied, out.report = arg.copied == true, arg.report
end

function SAY.claim(out, arg)
	out.title = W.L["Pioneer Driver"]
	out.step1 = onMac() and W.L["1. Press Cmd+C"] or W.L["1. Press Ctrl+C"]
	out.step2 = W.Lf("2. Paste it at %s", Bug.CLAIM_PAGE)
	out.copied, out.report = arg.copied == true, arg.report
	out.main = out.main or {}
	out.main.label, out.main.act = W.L["Done"], "claimed"
	out.main.tip = W.L["Press this once you have pasted it there. The Claim button goes away."]
end

function SAY.feedback(out, arg)
	out.title = W.L["Send feedback"]
	out.ask, out.askTitle = W.L["What would make Wuber better?"], W.L["Send feedback"]
	out.askTip = W.L["Send an idea or feedback from inside the game. The Wuber Helper delivers it."]
	out.under = W.L["The Wuber Helper sends it after you log out or /reload. Only your words and your Wuber version are sent."]
	out.sent = arg.sent and W.L["Sent next time the Wuber Helper runs."] or nil
	out.main = out.main or {}
	out.main.label = W.L["Send"]
	out.main.tip = W.L["Send an idea or feedback from inside the game. The Wuber Helper delivers it."]
	out.main.act, out.main.arg = "send", arg.note
	out.main.off = trimmed(arg.note) == "" and W.L["Type something first."] or nil
end

-- Mod.Data({ mode =, report =, copied =, note =, sent = }, out) -> out. mode "bug": title, step1, step2 (the lines), copied (a tick at the first),
-- report (the text to copy). mode "feedback" (note: the words typed so far; sent: they were saved a moment ago): title, ask (over the box to type in)
-- with askTitle and askTip, under (the line below), sent, main (the button). mode "claim": as "bug", and main.
local WORDS = { "title", "step1", "step2", "copied", "report", "ask", "askTitle", "askTip", "under", "sent" }
function Mod.Data(arg, out)
	out = out or {}
	for _, k in ipairs(WORDS) do out[k] = nil end
	out.mode = arg.mode
	SAY[arg.mode](out, arg)
	return out
end

-- [acts]

local function claimText() return W.Drive.ClaimText() end
local kept = 0 -- how many were kept since login: the sheet that sees another number clears its box
-- send(text): keeps the words for the Wuber Helper; false, "empty" when there are none.
Mod.Acts = {
	send = function(text)
		if not saveFeedback(text) then return false, "empty" end
		kept = kept + 1
		return true
	end,
	-- the player has pasted the claim: its button on the Drive page goes, and the sheet
	claimed = function()
		local ok, why = W.Drive.ClaimMade()
		Bug.CloseClaim()
		local D = W.Driver
		if type(D) == "table" and type(D.RefreshNow) == "function" then D.RefreshNow() end
		return ok, why
	end,
}
W.On("PLAYER_REGEN_DISABLED", function() if Mod.letGo then Mod.letGo() end end) -- (a fight: the keys are the game's)

-- [draw]

-- Two sheets over the whole window (T.Sheet): WuberBug, as tall as the page, for the report, and WuberFeedback, as tall as what is in it. Each sits in
-- a holder of that name, which Escape closes; the holder only shows while its sheet does.

-- (E3b-09) the room under the sheet: the tab bar's height, or 0 while the bar is away (the live ride page)
local function sheetFoot()
	if UI.TabsHidden() then return 0 end
	return UI.TABBAR_H
end

-- (H24-02) a page's big title (display size, from 47 below the window's top) can straddle the header zone's foot: the card
-- then starts under that title's foot, so its edge never cuts the title in two. No such title: the card starts at the foot.
local function titleDrop(f)
	local win = f.win
	local wt = tonumber(win:GetTop())
	if not wt then return 0 end -- (nothing has a place yet)
	local head, drop, seen = UI.HEAD_H, 0, {}
	local function walk(fr, depth)
		if seen[fr] or fr == f.holder or depth > 8 then return end
		seen[fr] = true
		for _, r in ipairs({ fr:GetRegions() }) do
			local size = r.GetFont and select(2, r:GetFont())
			local shown = r.GetText and r:GetText() and r:GetText() ~= "" and (r.IsVisible and r:IsVisible())
				and (tonumber(size) or 0) >= T.SIZE.display
			local t, b = shown and tonumber(r:GetTop()), shown and tonumber(r:GetBottom())
			if t and b then
				t, b = wt - t, wt - b
				if t < head - 0.5 and b > head + 0.5 and b - head > drop then drop = b - head end
			end
		end
		for _, c in ipairs({ fr:GetChildren() }) do walk(c, depth + 1) end
	end
	walk(win, 0)
	return math.ceil(drop)
end

-- (E3b-01) the holder is the whole screen from the window's top down to the tab bar (or the foot): the dim lies over
-- the page whole, the header zone too, so no page row is cut by the sheet's edge; the dim's header strip takes no
-- mouse (T.Sheet opts.head), so the header's buttons (fold, x, Wide, back) stay usable
-- (3.0.0) In the wide window the card is no wider than reads well and stands in the middle; the dim still covers the whole page.
local READS = 520
local function place(f)
	f.foot, f.wide = sheetFoot(), f.win:GetWidth()
	f.side = math.max(0, math.floor((f.wide - READS) / 2))
	if not f.run then -- (while it moves, its next step puts it there)
		f.card:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
		f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	end
	f.holder:ClearAllPoints()
	f.holder:SetPoint("TOPLEFT", f.win, "TOPLEFT", 0, 0)
	f.holder:SetPoint("BOTTOMRIGHT", f.win, "BOTTOMRIGHT", 0, f.foot)
	if f.whole then f.drop = titleDrop(f) end -- (it reads the whole window: once for a place, never for a key that is typed)
end

-- The layer that lies over `frame` (with its own parts, `above` levels high) and over what `strata` and `level` say already. The game
-- stops at level 10000: too near to it the sheet takes the next layer up, with its own levels whole.
local TOP = 9800
local function over(strata, level, frame, above)
	local theirs = call(frame.GetFrameStrata, frame)
	local rank, mine = KitMod.StrataRank(theirs), KitMod.StrataRank(strata)
	if rank < mine then return strata, level end
	local need = (tonumber((call(frame.GetFrameLevel, frame))) or 0) + above
	if rank > mine then strata = theirs end
	if need > level then level = need end
	if level > TOP and strata ~= "TOOLTIP" then strata, level = "TOOLTIP", 400 end
	return strata, math.min(level, TOP)
end

-- (run 2) the sheet is drawn over the window's own page, and over the game's world map too: the window rides at
-- FULLSCREEN_DIALOG while the map is open (UI.Raise), so a sheet left at DIALOG sat under the window's page and the map.
-- (R49-7) DIALOG otherwise, so a floating Drive button stays over the dim. (#952) While the Drive button is docked in the Drive
-- tab's slot (FULLSCREEN_DIALOG, win + 100), the sheet lies over that too: level 400 (below lifted header buttons at 700 and a
-- floating button at 800), more only when a click or a raised map has put the window itself that high (its parts end at win + 86).
local function sheetLayer(win)
	local strata, level = over("DIALOG", 400, win, 90)
	local docked = dockedButton()
	if docked then strata, level = over(strata, level, docked, 20) end
	return strata, level
end
local function followWindow(f)
	local want, level = sheetLayer(f.win)
	level = math.min(level, TOP)
	if f.holder:GetFrameStrata() ~= want or f.holder:GetFrameLevel() ~= level then
		f.holder:SetFrameStrata(want)
		f.holder:SetFrameLevel(level)
		local sl = level + 50
		if f:GetFrameLevel() ~= sl then
			f:SetFrameLevel(sl)
			f.dim:SetFrameLevel(sl)
			f.catch:SetFrameLevel(sl)
		end
	end
end

-- the page's height for a report, its own for the feedback; the parts follow (T.Column)
local HEAD = 44 -- (a sheet's head with a title of one line, as T.Sheet has it for one that is as tall as what is in it)
local function layout(f)
	f.laidW = f.card:GetWidth()
	if f.FitColumn then return f.FitColumn() end
	f:SetSheetHeight(math.max(300, f.win:GetHeight() - UI.HEAD_H - f.foot - f.drop))
	f.card.topPad = HEAD + math.ceil(T.LineExtra(f.title))
	f.card.layFoot()
	f.column:Layout()
end

-- the whole text selected, its first lines in sight
local function selectAll(f)
	local eb = f.copy.edit
	pcall(eb.SetFocus, eb)
	pcall(eb.SetCursorPosition, eb, 0)
	pcall(eb.HighlightText, eb)
end
-- the box lets go of the keyboard
local function letGo(f)
	local field = f.note or f.copy
	if field then pcall(field.edit.ClearFocus, field.edit) end
end

local function words(fs, text)
	fs:SetText(text or "")
	fs:SetShown(text ~= nil)
end

local FIELDS = { "mode", "title", "step1", "step2", "copied", "report", "ask", "askTitle", "askTip", "under", "sent", "main" }
local function paint(f)
	local d = Mod.Data(f.arg, f.data)
	f.data = d
	if T.Changed(f, d, FIELDS) then
		f:SetTitle(d.title)
		if f.copy then
			words(f.step1, d.step1)
			words(f.step2, d.step2)
			f.tick:SetShown(d.copied)
			if f.copy.holds ~= d.report then
				f.copy.holds = d.report
				f.copy:SetText(d.report)
			end
			if f.main then f.main:Offer(d.main, Mod) end
		else
			words(f.noteLbl, d.ask)
			words(f.info, d.under)
			words(f.status, d.sent)
			f.tick:SetShown(d.sent ~= nil)
			f.main:Offer(d.main, Mod)
		end
	end
	layout(f)
end

-- what a box is for, and the words round it
local function head(parent)
	return T.Text(parent, "body", "white", "LEFT", "bold")
end
local function small(parent)
	return T.Text(parent, "sub", "quiet", "LEFT", "regular")
end

-- A box of several lines, a quiet step out of the sheet: as tall as its words, so none is ever cut or out of sight; the sheet scrolls.
-- opts: as T.Field has them.
local INSET, AIR = 10, 8 -- (T.Field's own room beside and over the words of such a box)
local function box(f, least, opts)
	opts.multi, opts.colour = true, "raised"
	local field = T.Field(f.column.body, 200, least, opts)
	field.hint:SetTextColor(T.RGB("quiet"))
	Try(field.inner, "SetClipsChildren", true)
	-- how many lines the box makes of one line of the text
	local function wraps(line, room)
		local n = T.ParaLines(line, opts.size, "medium", room)
		for word in line:gmatch("%S+") do -- (one that is wider than the box goes on in the next line)
			if #word > 20 then n = n + math.floor(T.MeasureText(word, opts.size, "medium") * 1.07 / room) end
		end
		return n
	end
	function field.Fit(self, width)
		if self:GetWidth() ~= width then self:SetWidth(width) end
		local lines, room = 0, math.max(1, width - 2 * INSET)
		for line in (self:Text() .. "\n"):gmatch("([^\n]*)\n") do lines = lines + wraps(line, room) end
		local h = math.max(least, math.ceil(T.TextHeight(self.edit, lines)) + 2 * AIR)
		self:SetHeight(h)
		return h
	end
	return field
end

-- the box the player types in: what is typed is data, so each key draws the sheet again
local function noteField(f, height, max, hint)
	local field
	field = box(f, height, { max = max, size = "sub", placeholder = hint,
		onChange = function(text)
			f.arg.note, f.arg.sent = text, nil
			local tall = field:GetHeight()
			paint(f)
			if field:GetHeight() > tall then f.column:Reveal(field) end -- (the line being typed stays in sight)
		end,
		onEscape = function() f:Close(nil, true) end })
	T.Tip(field.edit, function() return f.data.askTitle end, function() return f.data.askTip end)
	return field
end

-- One sheet over this window. whole: as tall as the page.
local function newSheet(name, whole)
	local win = KitMod.ui.win
	local holder = CreateFrame("Frame", name, win)
	local strata, level = sheetLayer(win)
	holder:SetFrameStrata(strata)
	holder:SetFrameLevel(level)
	holder:Hide()
	local f = T.Sheet(holder, whole and 300 or nil, "", { head = UI.HEAD_H })
	f.win, f.holder, f.whole = win, holder, whole
	-- the sheet gives its card a place at every step it moves; this keeps the card's room at both sides (place)
	local put = f.card.SetPoint
	function f.card.SetPoint(self, point, to, at, x, y)
		return put(self, point, to, at, point == "BOTTOMLEFT" and f.side or -f.side, y)
	end
	f.side = 0
	if whole then
		T.Lines(f.title, 2)
		f.column = T.Column(f.body, { pad = 16, scroll = true }) -- (16: where the sheet's title and button stand)
	end
	-- the soft edges of what scrolls, in the sheet's own colour
	f.shades = {}
	local function shade() f.column.scroll.edgeFade:SetColour(T.GlassWindow() and T.Look("sheet.fill") or "panel") end
	T.OnTheme(f.shades, shade)
	shade()
	place(f)
	-- a tab click closes the sheet as its x would
	local tab
	holder:SetScript("OnUpdate", function()
		if not f.open then tab = nil return end
		if f.foot ~= sheetFoot() or f.wide ~= win:GetWidth() then place(f) layout(f) end -- (or it opened wide or folded)
		if f.laidW ~= f.card:GetWidth() then layout(f) end -- (it folded while the sheet slid in: the card got its width a step later)
		followWindow(f) -- the map opened or shut while the sheet is up: the window moved a layer
		if tab == nil then tab = KitMod.ui.tab or false end
		if (KitMod.ui.tab or false) ~= tab then tab = nil f:Close(nil, true) end
	end)
	-- hidden any way (Close, Escape, with the window): it is gone, and does not come back with the window
	holder:SetScript("OnHide", function()
		f.open = false
		f:Hide()
		letGo(f)
		call(UI.SyncSecure)
	end)
	f:HookScript("OnHide", function() holder:Hide() end)
	f.onClose = function() letGo(f) end
	if type(UISpecialFrames) == "table" and not W.GamepadUI() then table.insert(UISpecialFrames, name) end -- (PST-01 B)
	return f
end

-- the report: Bug.frame (.step1, .tick, .step2, .copy, .close, .mode, .holder); and the claim, Bug.claimFrame, with .main too
local REPORT_LEAST = 120 -- the least height of the box with the report; it takes what the page leaves
local function reportSheet(claim)
	local at = claim and "claimFrame" or "frame"
	local f = Bug[at]
	if f and f.win == KitMod.ui.win then return f end
	f = newSheet(claim and "WuberClaim" or "WuberBug", true)
	Bug[at] = f
	if claim then f.main = f:MainButton("") end
	local body = f.column.body
	f.step1, f.step2 = T.Text(body, "title", "white", "LEFT", "bold"), T.Text(body, "title", "white", "LEFT", "bold")
	f.tick = T.Icon(body, "check", 20, "glow")
	-- (its height is the page's, never the text's: a long log is not measured line by line)
	f.copy = T.Field(body, 200, REPORT_LEAST, { multi = true, colour = "raised", size = "caption", max = 0,
		get = function() return f.data and f.data.report or "" end,
		-- read-only: anything typed or pasted puts the report back, all selected
		onChange = function() f.copy:SetText(f.data.report) selectAll(f) end,
		onEscape = function() f:Close(nil, true) end })
	Try(f.copy.edit, "SetMaxBytes", 0)
	local eb = f.copy.edit
	-- only whole lines are seen: the box is as tall as the page leaves it, and its last line was cut through the middle
	local lines, probe = CreateFrame("Frame", nil, f.copy.inner), T.Text(f.copy, "caption", "white")
	probe:SetText("A\nA")
	local two = tonumber(probe:GetStringHeight()) or 0
	probe:SetText("A")
	-- (a line of the game's own Chinese or Korean font is taller than its size)
	local step = math.max(T.DrawnSize("caption") + T.Spacing("caption"), two - (tonumber(probe:GetStringHeight()) or 0))
	probe:Hide()
	lines:SetPoint("TOPLEFT", f.copy, "TOPLEFT", 0, -8)
	lines:SetPoint("TOPRIGHT", f.copy, "TOPRIGHT", 0, -8)
	Try(lines, "SetClipsChildren", true)
	eb:SetParent(lines)
	local function fit(_, _, h) lines:SetHeight(math.max(1, math.floor(((tonumber(h) or 0) - 16 + T.Spacing("caption")) / step)) * step) end
	f.copy:HookScript("OnSizeChanged", fit)
	fit(nil, nil, f.copy:GetHeight())
	f.lines = lines
	local function whole(self) pcall(self.HighlightText, self) end
	-- the copy keys reach the box that has the keyboard. (Only while it has it: a frame that listens for keys may keep them from the game.)
	local function key(_, k)
		local held = rawget(_G, onMac() and "IsMetaKeyDown" or "IsControlKeyDown")
		if k ~= "C" or type(held) ~= "function" or W.Plain(held()) ~= true or f.arg.copied then return end
		f.arg.copied = true
		paint(f)
	end
	eb:HookScript("OnEditFocusGained", function(self) whole(self) self:SetScript("OnKeyDown", key) end)
	eb:HookScript("OnEditFocusLost", function(self) self:SetScript("OnKeyDown", nil) end)
	eb:HookScript("OnMouseUp", whole)
	T.Tip(eb, function() return f.data.title end, function() return f.data.step1 end)
	local c = f.column
	c:Row({ f.step1, f.tick }, { gap = "gap.usual" })
	-- (the tick right behind the words, not behind the room they were given; also when the column lays itself out again: a theme, a font)
	local lay = c.Layout
	function c.Layout(self, width)
		local tall, full = lay(self, width)
		if f.tick:IsShown() and (tonumber(f.step1:GetNumLines()) or 1) < 2 then
			T.PlaceOnce(f.tick, "LEFT", f.step1, "LEFT", math.ceil(tonumber(f.step1:GetStringWidth()) or 0) + 8, 0)
		end
		return tall, full
	end
	c:Add(f.step2)
	c:Add(f.copy, { fill = true, gap = "gap.big" })
	return f
end

-- Send feedback: Bug.feedbackFrame (.noteLbl, .note, .info, .status, .send, .close, .holder)
local function feedbackSheet()
	local f = Bug.feedbackFrame
	if f and f.win == KitMod.ui.win then return f end
	f = newSheet("WuberFeedback")
	Bug.feedbackFrame = f
	f.noteLbl, f.info = head(f.column.body), small(f.column.body)
	f.main = f:MainButton("")
	f.note = noteField(f, 140, FEEDBACK_MAX)
	f.status = T.Text(f.column.body, "sub", "good", "LEFT", "bold")
	f.tick = T.Icon(f.column.body, "check", 16, "glow") -- (it was kept: the one sign of it, so not by the words alone)
	f.send = f.main
	f.send:Offer({ label = W.L["Send"], act = "send" }, Mod) -- (the first offer brings the click; what comes after it hangs on that)
	local seen = kept
	f.send:HookScript("OnClick", function()
		if seen == kept then return end
		seen = kept
		f.note:SetText("")
		f.arg.note, f.arg.sent = "", true
		paint(f)
	end)
	local c = f.column
	c:Add(f.noteLbl)
	c:Add(f.note)
	c:Add(f.info, { gap = "gap.big" })
	c:Row({ f.tick, f.status }, { gap = "gap.usual", fill = f.status })
	return f
end

local function isUp(f) return f ~= nil and f.open == true and f.holder:IsShown() == true end

-- on the screen, over the window as it stands now. up: it is there already
local function show(f, up, draw)
	place(f)
	followWindow(f)
	draw(f)
	f.column.scroll:ScrollTo(0, true)
	if not up then
		f:Open()
		f.holder:Show()
	end
	call(UI.SyncSecure)
end

-- Opens one of them; the window opens first when it is closed, and another sheet closes. The report is made afresh and selected (Ctrl+C copies
-- it), the feedback's box has the keyboard.
local FRAMES = { bug = "frame", feedback = "feedbackFrame", claim = "claimFrame" }
local function open(mode)
	local feedback = mode == "feedback"
	for m, at in pairs(FRAMES) do if m ~= mode and isUp(Bug[at]) then Bug[at]:Close(true) end end
	local report = mode == "claim" and claimText() or not feedback and Bug.Report() or nil -- (first: what it says is from before the window opened)
	local ui = KitMod.ui
	if not (ui.win and ui.win:IsShown()) then call(UI.Toggle, true) end
	if not ui.winBuilt then return false end
	local f = feedback and feedbackSheet() or reportSheet(mode == "claim")
	local up = isUp(f)
	f.mode, f.arg = mode, { mode = mode, note = "", report = report }
	letGo(f)
	if f.note then f.note:SetText("") end
	show(f, up, paint)
	-- (not in a fight: the keys that move and cast would go into the box. A click in it gives it the keyboard)
	if not W.InCombat() then
		if feedback then pcall(f.note.edit.SetFocus, f.note.edit) else selectAll(f) end
	end
	return true
end
function Mod.letGo()
	for _, at in pairs(FRAMES) do if Bug[at] then letGo(Bug[at]) end end
end

function Bug.Open() return open("bug") end
function Bug.OpenFeedback() return open("feedback") end
function Bug.OpenClaim() return open("claim") end

function Bug.Shown() return isUp(Bug.frame) end
function Bug.FeedbackShown() return isUp(Bug.feedbackFrame) end
function Bug.ClaimShown() return isUp(Bug.claimFrame) end

function Bug.Close(instant)
	if Bug.frame then Bug.frame:Close(instant) end
end
Bug.OpenImprove, Bug.ImproveShown, Bug.CloseImprove = Bug.Open, Bug.Shown, Bug.Close
Bug.OpenNetReport, Bug.NetReportShown, Bug.CloseNetReport = Bug.Open, Bug.Shown, Bug.Close
function Bug.CloseClaim(instant)
	if Bug.claimFrame then Bug.claimFrame:Close(instant) end
end
function Bug.CloseFeedback(instant)
	if Bug.feedbackFrame then Bug.feedbackFrame:Close(instant) end
end
-- [end]
