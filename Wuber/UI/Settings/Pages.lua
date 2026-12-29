-- Module: UI.Settings.Pages
-- Purpose: The pages frame that Settings and Help are pushed into, the moves of a page and of a section, and the
--   small helpers split out of UI.Settings.Panel (a pure move, no change in what anything does).
-- API: UI.HELP_TITLE, UI.HELP, UI.HELP_FOOTER (the text of the Help page)
-- Internals: Mod.SECTIONS, Mod.sectionRanges, Mod.paragraph, Mod.placePara, Mod.creditsText, Mod.creditsInfo, Mod.layoutCredits, Mod.pagesOf, Mod.mayTravel, Mod.coverTab, Mod.pushedShown, Mod.coverSoon, Mod.panelMove, Mod.sectionMove,
--   Mod.helpTitle, Mod.timeFormat, Mod.scaleNow, Mod.badgeMotion, Mod.linesFor, Mod.optionsFrame, Mod.realmTypeRow, Mod.syncRealmType, Mod.SetRealmTypePickerOpen, Mod.winHeightRow, Mod.syncWinHeight, Mod.sizeRow, Mod.syncSizes, Mod.fxRow, Mod.soundPackRow, Mod.syncSoundPack, buildOptionsPage
-- Pages (design 2, N): st.pages is one frame the size of the window that cuts its children off; Settings, Help and
--   a section are pushed into it (A.Push) and popped (A.PopPage). In combat the swap is at once (opts.secure).
-- Options page: at login one plain frame "WuberOptionsPage" goes into the game's Options > AddOns list when the client
--   has such a list; its button opens Wuber's own settings. Mod.optionsFrame() returns the page (nil without a list).
-- Uses: UI.Settings.Rows, UI.Kit
-- Later: UI.Settings.Panel (UI.OpenSettings is called through UI at run time), UI.Fold (IsUnfolded)
-- Events: listens OnLogin (the options page); fires (none)
-- Standalone: no
-- Test: tests/ui/settings/pages_test.lua
-- From: UI.Settings.Panel (Wuber 2.4.2)
--
local _, W = ...
local Mod = W.Module("UI.Settings.Pages", { "UI.Settings.Rows", "UI.Kit" })
local RowsMod = W.Mod("UI.Settings.Rows")
local KitMod = W.Mod("UI.Kit")
local N = RowsMod.N
local PAD = RowsMod.PAD
local INNER = RowsMod.INNER
local WIN_W = RowsMod.WIN_W
local call = RowsMod.call
local db = RowsMod.db
local isWarlock = RowsMod.isWarlock
local safeScript = RowsMod.safeScript
local st = RowsMod.st
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

local REALM_TYPE_LABELS = { PvE = "PvE", PvP = "PvP", RP = "RP", RPPvP = "RP-PvP", HC = "Hardcore" }
local REALM_TYPES = {
	{ id = "PvE", label = "PvE" },
	{ id = "PvP", label = "PvP" },
	{ id = "RP", label = "RP" },
	{ id = "RPPvP", label = "RP-PvP" },
	{ id = "HC", label = "Hardcore" },
}

local function formatRuleset(rs)
	if type(rs) ~= "string" then return nil end
	local reg, typ = rs:match("^([A-Z]+)%-(.+)$")
	if not (reg and typ) then return rs end
	return W.Lf("%s %s", W.L[reg], W.L[REALM_TYPE_LABELS[typ] or typ])
end

local function realmTypeDesc()
	local rs = type(W.Ruleset) == "function" and RowsMod.call(W.Ruleset) or nil
	if not rs then return W.L["Not known"] end
	local label = formatRuleset(rs)
	if type(W.RulesetChosen) == "function" and RowsMod.call(W.RulesetChosen) == true then
		return W.Lf("%s · Set by you.", label)
	end
	return label
end

function Mod.syncRealmType()
	local r = st.realmTypeRow
	if not r then return end
	local rs = type(W.Ruleset) == "function" and RowsMod.call(W.Ruleset) or nil
	local chosen = rs ~= nil and type(W.RulesetChosen) == "function" and RowsMod.call(W.RulesetChosen) == true
	if r.SetSub then r:SetSub(realmTypeDesc()) end
	-- 2.7.1: whenever the game names no realm type, so a wrong remembered one can be put right
	local named = type(W.NamedRuleset) == "function" and RowsMod.call(W.NamedRuleset) or nil
	local canChoose = (rs == nil) or chosen or named == nil
	if r.button then
		r.button:SetShown(canChoose)
		if canChoose and r.SetValue then
			r:SetValue(rs == nil and W.L["Choose"] or W.L["Change"])
		end
	end
end

function Mod.SetRealmTypePickerOpen() end

function Mod.realmTypeRow(parent, y)
	local r, open, picker, regSeg, selRegion
	local function setOpen(want)
		open = want and true or false
		if open then
			local cur = type(W.Ruleset) == "function" and RowsMod.call(W.Ruleset) or nil
			selRegion = (type(cur) == "string" and cur:match("^([A-Z]+)%-")) or "EU"
			if not picker then
				local w = RowsMod.INNER - 28
				picker = CreateFrame("Frame", nil, r)
				picker:SetSize(w, 102)
				regSeg = RowsMod.segmented(picker, {
					{ value = "EU", label = W.L["EU"] },
					{ value = "US", label = W.L["US"] },
				}, selRegion, function(v) selRegion = v end, w, 28)
				regSeg:SetPoint("TOPLEFT", picker, "TOPLEFT", 0, -2)
				regSeg.buttonsByVal = { EU = regSeg.buttons[1], US = regSeg.buttons[2] }
				st.controls.realmTypeRegion = regSeg
				local cols, gap, btnH = 3, 6, 28
				local btnW = math.floor((w - gap * (cols - 1)) / cols)
				local typeBtns = {}
				for i, t in ipairs(REALM_TYPES) do
					local colIdx = (i - 1) % cols
					local rowIdx = math.floor((i - 1) / cols)
					local tb = T.Pill(picker, W.L[t.label], "dark", btnW, btnH)
					tb:SetPoint("TOPLEFT", picker, "TOPLEFT", colIdx * (btnW + gap), -(36 + rowIdx * (btnH + gap)))
					tb.fill:SetColor("raised")
					tb:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
					safeScript(tb, "OnClick", function()
						if type(W.SetRuleset) == "function" then RowsMod.call(W.SetRuleset, selRegion .. "-" .. t.id) end
						setOpen(false)
						Mod.syncRealmType()
						if type(UI.UpdateSettings) == "function" then UI.UpdateSettings() end
					end)
					typeBtns[t.id] = tb
				end
				st.controls.realmTypeTypes = typeBtns
				st.controls.realmTypePicker = picker
			elseif regSeg and regSeg.SetValue then
				regSeg:SetValue(selRegion, true)
			end
		end
		if picker then picker:SetShown(open) end
		r.below = open and picker or nil
		if r.group then r.group:Layout() end
		if type(UI.LayoutSettings) == "function" then UI.LayoutSettings() end
	end
	Mod.SetRealmTypePickerOpen = setOpen
	local realmTip = W.L["The game no longer names your realm. Choose the realm type your character plays on, so Wuber shows drivers and Pioneer Drivers from your own world."]
	r, y = RowsMod.row(parent, y, W.L["Realm type"], realmTypeDesc(), realmTip,
		nil, nil, { right = "button", value = W.L["Choose"], onClick = function() setOpen(not open) end })
	st.realmTypeRow = r
	st.controls.realmTypeBtn = r.button
	Mod.syncRealmType()
	return y
end

function Mod.syncWinHeight()
	local seg = st.controls.winHeight
	if not seg then return end
	local v = db().winHeight == "tall" and "tall" or "normal"
	if seg.value ~= v and seg.SetValue then seg:SetValue(v, true) end
end

-- (2.9.0) "Size": the window's size by name, as the size card asks it (UI.SetSize); one click, the window changes at once.
-- The Window size slider under it stays for any size between.
function Mod.sizeRow(parent, y)
	local sizeTip = W.L["Small, Medium and Large are fixed sizes, and the game's own UI scale makes them smaller or bigger with the rest of your interface. Fit my screen picks a size for your screen by itself."]
	local fitTip = W.L["A size made for your screen by itself."]
	local sr
	sr, y = RowsMod.row(parent, y, W.L["Size"], W.L["Small, Medium, Large, or a size made for your screen."], sizeTip, 84)
	local seg = RowsMod.segmented(sr, {
		{ value = "small", label = W.L["Small"], tip = sizeTip },
		{ value = "medium", label = W.L["Medium"], tip = sizeTip },
		{ value = "large", label = W.L["Large"], tip = sizeTip },
		{ value = "fit", label = W.L["Fit my screen"], tip = fitTip },
	}, UI.SizeChoice and UI.SizeChoice() or "fit", function(v)
		if UI.SetSize then UI.SetSize(v) end
	end, INNER - 12, 30, { byLabel = true, pad = 6 })
	seg:SetPoint("BOTTOMLEFT", sr, "BOTTOMLEFT", 6, 12)
	seg.row = sr
	st.controls.sizeChoice = seg
	return y
end

-- (2.9.0) the sizes by name show the saved ones (the window's, the driving window's), wherever they were set; the slider too
function Mod.syncSizes()
	local c = st.controls or {}
	if c.sizeChoice and UI.SizeChoice and c.sizeChoice.value ~= UI.SizeChoice() then c.sizeChoice:SetValue(UI.SizeChoice()) end
	local dsz = c["drive.miniSize"]
	if dsz and UI.DriveSizeChoice and dsz.value ~= UI.DriveSizeChoice() then dsz:SetValue(UI.DriveSizeChoice()) end
	if c.scale and not c.scale.pending and Mod.scaleNow and math.abs((c.scale.value or 0) - Mod.scaleNow()) > 0.001 then c.scale:Set(Mod.scaleNow()) end
end
W.Listen("SETTINGS", function(key)
	if (key == "scale" or key == "miniScale") and st.panel then Mod.syncSizes() end
end)

function Mod.winHeightRow(parent, y)
	local tip = W.L["Tall makes the window taller so lists show more rows, within your screen height."]
	local hr
	hr, y = RowsMod.row(parent, y, W.L["Window height"], W.L["Taller lists show more rows."], tip, 84)
	local cur = db().winHeight == "tall" and "tall" or "normal"
	local seg = RowsMod.segmented(hr, {
		{ value = "normal", label = W.L["Normal"], tip = tip },
		{ value = "tall", label = W.L["Tall"], tip = tip },
	}, cur, function(v)
		db().winHeight = v == "tall" and "tall" or "normal"
		W.Fire("SETTINGS", "winHeight")
	end, INNER - 28, 30, { byLabel = false })
	seg:SetPoint("BOTTOMLEFT", hr, "BOTTOMLEFT", 16, 12)
	st.controls.winHeight = seg
	return y
end

-- Sound pack (Sound and effects): the game's own sounds or a pack of Wuber's (W.SOUND_PACKS). A pick plays the sound of a payment.
local function soundPack()
	local pack = db().soundPack
	return W.SOUND_PACKS[pack] and pack or "game" -- (a pack this version does not have: the game's)
end

function Mod.syncSoundPack()
	local seg = st.controls and st.controls.soundPack
	if seg and seg.value ~= soundPack() then seg:SetValue(soundPack(), true) end
end

function Mod.soundPackRow(parent, y)
	local packTip = W.L["Game: the game's own sounds. Calm: short, soft notes. Varied: a different sound for each moment. Fantasy: lutes, horns and magic. The rising notes on fares play with Game only."]
	local r
	r, y = RowsMod.row(parent, y, W.L["Sound pack"], "", packTip, 84)
	local seg = RowsMod.segmented(r, {
		{ value = "game", label = W.L["Game"], tip = W.L["The game's own sounds."] },
		{ value = "calm", label = W.L["Calm"], tip = W.L["Short, soft notes."] },
		{ value = "varied", label = W.L["Varied"], tip = W.L["A different sound for each moment."] },
		{ value = "fantasy", label = W.L["Fantasy"], tip = W.L["Lutes, horns and magic."] },
	}, soundPack(), function(v)
		RowsMod.set("soundPack", v)
		W.Sound("coin", nil, "paid")
	end, INNER - 28, 30)
	seg:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 16, 12)
	st.controls.soundPack = seg
	return y
end

-- (2.7.1) Effects (Full / Light / Off) on This window: the same W.db.fx setting as Sound and effects.
function Mod.fxRow(parent, y)
	local er; er, y = RowsMod.row(parent, y, W.L["Effects"], W.L["Portals, sparkles and celebrations."], W.L["Full: every effect. Light: no full-screen effects, still badges. Off: no effects at all. Only the minimap button still pulses, while your summon is up or the big button has a click for you."], 84)
	local fxTip1, fxTip2, fxTip3 = W.L["Every effect, full screen portals included."], W.L["Effects in the window only, still badges."], W.L["No effects. Calm and quick."]
	local fx = RowsMod.segmented(er, { { value = "full", label = W.L["Full"], tip = fxTip1 }, { value = "light", label = W.L["Light"], tip = fxTip2 }, { value = "off", label = W.L["Off"], tip = fxTip3 } }, T.FxLevel(), function(v) RowsMod.set("fx", v) end, INNER - 28, 30)
	fx:SetPoint("BOTTOMLEFT", er, "BOTTOMLEFT", 16, 12)
	st.controls.fxWindow = fx
	fx.row = er
	local tp = UI.ThemePicker
	if type(tp) == "table" and type(tp.Build) == "function" then
		local ok, ny = pcall(tp.Build, parent, y)
		if ok and type(ny) == "number" then y = ny end
	end
	return y
end

-- (language rounds) a title that needs more than two lines beside the window's buttons ("Cómo encuentra Wuber a los
-- conductores" was cut at "Cómo encuentra Wu...") takes the lines it needs from the top of the page, and the cards start
-- under it. Two lines or fewer stay centred on the back arrow and the cards at WIDE.clipTop. WIDE: Panel's sizes.
function Mod.helpTitle(w, WIDE)
	local help = st.help
	local title, p, clip = help and help.title, help and help.panel, help and help.clip
	if not (title and p and clip) then return end
	local room = w - (16 + 32 + 12) - ((help.titleRoom or 152) + 8)
	-- (2.6.0, text fit F5) counted with the languages' margin (the game draws them wider than the table), so a title the
	-- game puts on three lines is never held to two and cut
	local lines = room > 40 and N(T.ParaLines(UI.HELP_TITLE or "", "heading", "bold", room, 1.12)) or 1
	local top = WIDE.clipTop
	title:ClearAllPoints()
	if lines > 2 then
		lines = math.min(lines, 4)
		Try(title, "SetMaxLines", lines)
		title:SetPoint("TOPLEFT", help.back, "TOPRIGHT", 12, 4)
		title:SetPoint("RIGHT", p, "TOPRIGHT", -(help.titleRoom + 8), -28)
	else
		Try(title, "SetMaxLines", 2)
		title:SetPoint("LEFT", help.back, "RIGHT", 12, 0)
		title:SetPoint("RIGHT", p, "TOPRIGHT", -(help.titleRoom + 8), -28)
	end
	-- (text fit) Chinese has no spaces: its title wraps between characters (T.ParaLines counts it so)
	Try(title, "SetNonSpaceWrap", W.Locale and W.Locale.Code and (W.Locale.Code() == "zhCN" or W.Locale.Code() == "zhTW") or false)
	title:SetText(UI.HELP_TITLE)
	-- (text fit) the game's own answer wins: two lines it still cuts (the client's own font, Korean) take the lines it needs
	if lines <= 2 and Try(title, "IsTruncated") == true then
		Try(title, "SetMaxLines", 0)
		lines = math.min(4, math.max(3, N(Try(title, "GetNumLines")) or 3))
		Try(title, "SetMaxLines", lines)
		title:ClearAllPoints()
		title:SetPoint("TOPLEFT", help.back, "TOPRIGHT", 12, 4)
		title:SetPoint("RIGHT", p, "TOPRIGHT", -(help.titleRoom + 8), -28)
	end
	-- (2.6.0, text fit F5) the cards start under the title's REAL bottom (T.TextHeight: its lines at its drawn size), never
	-- under a height that assumed one line: from the top 4 above the back arrow, or centred on the arrow 28 down
	local shown = math.max(lines, N(Try(title, "GetNumLines")) or 1)
	-- (a /reload with an older file list has no Theme/Stack.lua: the title's lines at its drawn size, by hand)
	local titleH = T.TextHeight and T.TextHeight(title, shown)
		or (shown * T.DrawnSize("heading") + (shown - 1) * T.Spacing("heading"))
	-- (text fit) never under the game's own height of its lines (the client's font: Korean, Chinese and Russian lines stand taller)
	titleH = math.max(titleH, N(Try(title, "GetStringHeight")) or 0)
	local bottom = lines > 2 and (8 + titleH + 6) or (28 + titleH / 2)
	top = math.max(top, math.ceil(bottom))
	help.titleLines = lines
	if top ~= WIDE.clipTop then
		clip:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -top)
		if help.wide then clip:SetHeight((WIDE.paneH or KitMod.BodyH()) - top - WIDE.clipBottom) end
	end
	help.clipTop = top
end

function Mod.timeFormat(copper)
	return W.Lf("%dg / hour", math.floor(copper / 10000 + 0.5))
end

function Mod.scaleNow()
	local s = N(db().scale)
	if s then return s end
	local win = UI.state and UI.state.win
	return win and N(win:GetScale()) or 1
end

-- (round 13, I2) a badge in the picker turns only when chosen or under the mouse; else face-on, still
function Mod.badgeMotion(b)
	local p = b and b.preview
	if p and type(p.SetStill) == "function" then pcall(p.SetStill, p, not (b.chosen or b.hover)) end
end

-- (design 2, N) Settings and Help are pages pushed over the window's tab: they live in one frame the size of the
-- window that cuts its children off (a page on its way in from the right is never drawn outside the phone).
-- st.under is an empty stand-in for "the tab underneath": A.Push dims it (the black cover) and hides IT at the end,
-- so the real tab body is never hidden or moved by Settings.
function Mod.pagesOf(win)
	local c = st.pages
	if not c then
		c = CreateFrame("Frame", nil, win)
		c:SetAllPoints(win)
		c:SetFrameLevel((tonumber(win:GetFrameLevel()) or 1) + 3)
		Try(c, "SetClipsChildren", true)
		c.noEdgeFade = W.L["the pages' frame, not a list"]
		st.pages = c
		local u = CreateFrame("Frame", nil, c)
		u:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
		u:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
		u:Hide()
		st.under = u
	end
	return c
end

-- Whether a panel may travel now: only in the folded window that was already open (unfolded, Settings and Help
-- are two panes wide: they keep the short slide they had).
function Mod.mayTravel(ui, wasShown)
	if not wasShown or st.wide then return false end
	if (N(ui.win:GetWidth()) or WIN_W) > WIN_W + 1 then return false end
	local F = UI.Fold
	if type(F) == "table" and type(F.IsUnfolded) == "function" and F.IsUnfolded() then return false end
	return true
end

-- The panel comes in from the right (push) or leaves that way (pop). opts.secure: the tab underneath may hold a
-- secure overlay, so in combat the swap is at once; the overlays are laid again when the move ends.
-- (run 1, a) the open tab's own page is hidden while a pushed page (Settings, Help) is in place (Window.lua
-- UI.CoverTab): its frames could draw over the page (screenshot 164940: Trips over the Settings rows)
function Mod.syncGlassBackdrop()
	if not (st.panel and type(T.SetBackdropHidden) == "function") then return end
	local pct = type(T.GlassPercent) == "function" and T.GlassPercent() or 0
	local uiState = KitMod.ui
	local hide = pct > 0 and uiState and uiState.tabCovered == true
	T.SetBackdropHidden(st.panel, hide)
end
if type(W.Listen) == "function" then
	W.Listen("SETTINGS", function(key)
		if key == "glass" or key == "theme" or key == nil then Mod.syncGlassBackdrop() end
	end)
	W.Listen("THEME", function() Mod.syncGlassBackdrop() end)
end

function Mod.coverTab(on)
	if type(UI.CoverTab) == "function" then W.Safe("cover tab", UI.CoverTab, on) end
	Mod.syncGlassBackdrop()
end
function Mod.pushedShown()
	return (st.panel ~= nil and st.panel:IsShown()) or UI.HelpShown()
end
-- covered once the page has arrived; a timer as well, for a move that never finished
function Mod.coverSoon(ui)
	if W.After then W.After(T.MOTION.page + 0.1, function() if ui.settingsOpen and Mod.pushedShown() then Mod.coverTab(true) end end) end
end

function Mod.panelMove(ui, panel, push)
	-- the panel lies above the tab and has its own opaque fill: it travels over the tab, the cover dims the rest
	local opts = { clip = st.pages, width = WIN_W, secure = true, onDone = function()
		if push and ui.settingsOpen and panel:IsShown() then Mod.coverTab(true) end
		if ui.animUntil and ui.animUntil > (N(GetTime()) or 0) then ui.animUntil = N(GetTime()) or 0 end
		if UI.SyncSecure then UI.SyncSecure() end
	end }
	ui.animUntil = (N(GetTime()) or 0) + T.MOTION.page + 0.02
	if push then A.Push(panel, st.under, opts) else A.PopPage(panel, st.under, opts) end
end

-- (design 2, N) folded, a section comes in from the right in place of the Settings home; on the way back
-- (Mod.back) the home comes in from the left in place of the section.
function Mod.sectionMove(push)
	local home = st.find and st.find.home
	local ui = UI.state
	if st.wide or not (home and st.clip and st.pages and ui and ui.win and st.panel:IsVisible()) then return end
	-- the home and the section are siblings inside the panel: only one is on screen during the move (opts.single),
	-- over the panel's own fill; st.leaving stays nil, so a layout in the middle shows the current one only
	local opts = { clip = st.pages, width = WIN_W, secure = true, single = true, onDone = function()
		st.leaving = nil
		UI.LayoutSettings()
	end }
	if push then
		A.Push(st.clip, home, opts)
	else
		A.PopPage(st.clip, home, opts)
	end
end

-- How many lines `text` takes at px in `room` (the wider of Inter's measure and the game's).
function Mod.linesFor(fs, text, px, room)
	local n, cur = 1, ""
	local function width(t)
		local a = (type(T.MeasureText) == "function" and tonumber(T.MeasureText(t, px, "regular"))) or 0
		local b = 0
		if fs then
			local old = fs:GetText()
			fs:SetText(t)
			b = N(fs:GetStringWidth()) or 0
			fs:SetText(old)
		end
		return math.max(a, b) * 1.07 -- (#265) as T.ParaLines (Theme/Forms.lua)
	end
	for word in tostring(text):gmatch("%S+") do
		local try = cur == "" and word or (cur .. " " .. word)
		if cur ~= "" and width(try) > room then
			n, cur = n + 1, word
		else
			cur = try
		end
		-- (k4) a run with no spaces (Chinese) wider than the room breaks inside the word: a line for each room it fills
		-- (a word that fits adds nothing)
		local ww = room > 0 and width(cur) or 0
		if ww > room then n, cur = n + math.ceil(ww / room) - 1, "" end
	end
	return n
end

-- The page in the game's Options > AddOns list: one line and one button that opens Wuber's own settings.
local optionsPage
function Mod.optionsFrame() return optionsPage end

local function buildOptionsPage()
	local f = CreateFrame("Frame", "WuberOptionsPage", UIParent)
	f.name = "Wuber"
	f:SetSize(600, 200)
	f:Hide() -- the game's list shows the page when its row is chosen; until then it must never be drawn on the screen itself
	f.wuberOptionsPage = true
	f.line = T.Text(f, "body", "white", "LEFT", "regular")
	f.line:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -16)
	f.line:SetText(W.L["Wuber's settings are in Wuber's own window."])
	f.status = T.Text(f, "sub", "muted", "LEFT", "regular")
	f.status:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -88)
	f.status:SetText("")
	f.openBtn = T.Pill(f, W.L["Open Wuber settings"], "dark", RowsMod.pillW(W.L["Open Wuber settings"], 180, 32), 32)
	f.openBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -48)
	safeScript(f.openBtn, "OnClick", function()
		if InCombatLockdown and InCombatLockdown() then
			f.status:SetText(W.L["In combat. Try again when it ends."])
			return
		end
		f.status:SetText("")
		-- (run 1, a) the game's Options window stays open: Wuber comes up above it, on Settings (Window.lua raise())
		if UI.state then UI.state.overOptions = true end
		if UI.Raise then UI.Raise() end
		UI.OpenSettings()
	end)
	f:HookScript("OnShow", function() f.status:SetText("") end)
	T.Tip(f.openBtn, W.L["Open Wuber settings"], W.L["Opens Wuber's own settings window."])
	return f
end

W.OnLogin(function()
	local api, oldAdd = _G["Settings"], _G["InterfaceOptions_AddCategory"]
	local hasNew = type(api) == "table" and type(api.RegisterCanvasLayoutCategory) == "function"
		and type(api.RegisterAddOnCategory) == "function"
	local hasOld = type(oldAdd) == "function"
	if optionsPage or not (hasNew or hasOld) then return end
	local f = buildOptionsPage()
	local done
	if hasNew then
		done = pcall(function()
			local cat = api.RegisterCanvasLayoutCategory(f, "Wuber")
			api.RegisterAddOnCategory(cat)
		end)
	else
		done = pcall(oldAdd, f)
	end
	if done then optionsPage = f else f:Hide() end
end)

-- Each paragraph: its font string, room, lines and the height it was given (for the tests'
-- measure check: nothing is cut off).
-- (H24-07) placePara puts a paragraph at y in room and measures it; Help runs it again when the pane's width changes.
function Mod.placePara(e, y, room)
	local fs, text, px = e.fs, e.text, e.pxName
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", e.parent, "TOPLEFT", e.x, -y)
	fs:SetWidth(room)
	Try(fs, "SetMaxLines", 0)
	local lines = Mod.linesFor(fs, text, px, room)
	local num = T.SIZE[px] or tonumber(px) or T.SIZE.body -- the number, for the height maths only
	-- (design 3, P) n lines are n x the drawn size + (n - 1) x the line gap tall (T.DrawnSize, T.Spacing), plus the 2 of padding
	-- and never under what the wrap helper's own line box (1.2 x the size a line) says, so one line is never clipped
	local function heightOf(n) return math.max(n * T.DrawnSize(px) + (n - 1) * T.Spacing(px) + 2, math.ceil(n * num * 1.2)) end
	local h
	if T.ParaFit then
		-- (text fit) the game's own answer decides the lines (T.ParaFit): the client's own font (Russian, Chinese) may draw
		-- more lines, or taller ones, than the estimate
		lines, h = T.ParaFit(fs, lines, heightOf)
	else
		h = heightOf(lines)
		fs:SetHeight(h)
		Try(fs, "SetMaxLines", lines + 1)
	end
	e.px, e.room, e.lines, e.h = num, room, lines, h
	return y + h
end

function Mod.paragraph(parent, y, text, px, colour, weight, room, x)
	local fs = T.Text(parent, px, colour, "LEFT", weight)
	Try(fs, "SetWordWrap", true)
	-- (text fit) Chinese is written without spaces: the game must be allowed to wrap between characters, as T.Para does
	-- (linesFor already counts those lines); every other language as built
	local cjk = W.Locale and W.Locale.Code and (W.Locale.Code() == "zhCN" or W.Locale.Code() == "zhTW") or false
	Try(fs, "SetNonSpaceWrap", cjk)
	Try(fs, "SetJustifyV", "TOP")
	fs:SetText(text)
	local e = { fs = fs, parent = parent, x = x, text = text, pxName = px }
	local texts = st.help.texts
	texts[#texts + 1] = e
	return Mod.placePara(e, y, room), e
end

-- (words kept in UI fields: refilled when the language changes)
W.LWords(function()
UI.HELP_TITLE = W.L["How Wuber finds drivers"]
UI.HELP = {
	{ icon = "pulse", title = "",
		text = W.L["Wuber is a radio network. Drivers call out; every Wuber on your realm hears them."] },
	{ icon = "signal", title = "",
		text = W.L["It reaches every Wuber on your realm."] },
	{ icon = "check", title = "",
		text = W.L["Whispers are the backup, so a driver may show a few seconds late. A driver's price comes only from that driver's own character."] },
	{ icon = "star", title = "",
		text = W.L["More users, more drivers. Your list grows with every ride and favourite."] },
	{ icon = "pin", title = "",
		text = W.L["Drivers: Wuber adds the [Wuber] tag to your advert for you. Other players' Wuber reads it."] },
	{ icon = "lock", title = "",
		text = W.L["Each ruleset is its own world. You only see your own."] },
	{ icon = "pin", title = "",
		text = W.L["World map: best with the free OpenMap addon."] },
	{ icon = "bell", title = "",
		text = W.L["Nobody there? Wait a minute. Tap Ping drivers. Tap Tell me."] },
}
UI.HELP_FOOTER = W.L["Nothing here is shared outside the game, and Wuber never sends anything in chat without your click, except the short auto-reply to riders who ask in public and the Messages lines you switch on (Settings can turn the auto-reply off)."]
end)

-- the credits: "Thanks to our first riders and drivers", the Pioneers' short names
-- (W.PioneerNames: the shipped lists only); nil while both lists are empty
function Mod.creditsInfo()
	local n, lines = type(W.PioneerNames) == "function" and RowsMod.call(W.PioneerNames) or nil, {}
	if type(n) ~= "table" then return nil end
	local dc = type(n.drivers) == "table" and #n.drivers or 0
	local rc = type(n.riders) == "table" and #n.riders or 0
	if dc > 0 then lines[#lines + 1] = W.Lf("Drivers: %s", table.concat(n.drivers, ", ")) end
	if rc > 0 then lines[#lines + 1] = W.Lf("Riders: %s", table.concat(n.riders, ", ")) end
	if #lines == 0 then return nil end
	return {
		head = T.Code("glow") .. W.L["Thanks to our first riders and drivers"] .. "|r",
		count = dc > 0 and W.Plural(dc, "%d Pioneer Driver", "%d Pioneer Drivers") or nil,
		body = table.concat(lines, "\n"),
	}
end

function Mod.creditsText()
	local info = Mod.creditsInfo()
	return info and (info.head .. "\n" .. info.body) or nil
end

function Mod.layoutCredits()
	local fy = 0
	local info = Mod.creditsInfo()
	if info and not st.creditsBox then
		st.creditsHead = T.Text(st.winFoot, "caption", "glow", "CENTER", "regular")
		st.creditsHead:SetWidth(INNER)
		st.creditsCount = T.Text(st.winFoot, "caption", "teal", "CENTER", "bold")
		st.creditsCount:SetWidth(INNER)
		st.creditsBox = T.Scroll(st.winFoot, { colour = "panel", size = 14, lift = 8 })
		st.creditsBox:SetWidth(INNER)
		st.credits = T.Text(st.creditsBox.content, "caption", "muted", "CENTER", "regular")
		st.credits:SetWidth(INNER - 8)
		Try(st.credits, "SetWordWrap", true)
		st.credits:SetPoint("TOP", st.creditsBox.content, "TOP", 0, -2)
	end
	if st.creditsBox then
		if info then
			st.creditsHead:SetText(info.head)
			st.creditsHead:Show()
			st.creditsHead:ClearAllPoints()
			st.creditsHead:SetPoint("TOP", st.about, "BOTTOM", 0, -10)
			local okHead, hh = pcall(st.creditsHead.GetStringHeight, st.creditsHead)
			local headH = math.max(N(okHead and hh) or 0, 14)
			fy = fy + 10 + headH
			local anchor = st.creditsHead
			if info.count then
				st.creditsCount:SetText(info.count)
				st.creditsCount:Show()
				st.creditsCount:ClearAllPoints()
				st.creditsCount:SetPoint("TOP", st.creditsHead, "BOTTOM", 0, -4)
				local okCnt, ch = pcall(st.creditsCount.GetStringHeight, st.creditsCount)
				local cntH = math.max(N(okCnt and ch) or 0, 14)
				fy = fy + 4 + cntH
				anchor = st.creditsCount
			else
				st.creditsCount:Hide()
			end
			st.credits:SetText(info.body)
			st.credits:Show()
			local okBody, bh = pcall(st.credits.GetStringHeight, st.credits)
			local paraLines = type(T.ParaLines) == "function" and N(T.ParaLines(info.body, "caption", "regular", INNER - 8)) or nil
			local lines = math.max(paraLines or 0, 1 + select(2, info.body:gsub("\n", "")))
			local contentH = math.max(N(okBody and bh) or 0, 14 * lines) + 6
			local boxH = math.min(88, math.max(24, contentH))
			st.creditsBox:SetSize(INNER, boxH)
			st.creditsBox:SetContentHeight(contentH)
			Try(st.creditsBox, "EnableMouseWheel", contentH > boxH)
			st.creditsBox:ClearAllPoints()
			st.creditsBox:SetPoint("TOP", anchor, "BOTTOM", 0, -6)
			st.creditsBox:Show()
			fy = fy + 6 + boxH
		else
			st.creditsHead:Hide()
			st.creditsCount:Hide()
			st.creditsBox:Hide()
			st.credits:Hide()
		end
	end
	return fy
end

-- the sections, top to bottom (Driving only while it shows): key, label, tip
Mod.SECTIONS = W.LWords(function() return {
	{ "riding", W.L["Riding"], W.L["Your time, invites, the flight master tip, hidden drivers."] },
	{ "driving", W.L["Driving"], W.L["For Warlocks and crews: badge, adverts, invites, trades, the shift's split."] },
	{ "map", W.L["Map"], W.L["Drivers on the world map, OpenMap, the minimap button."] },
	{ "sound", W.L["Sound and effects"], W.L["Pings, chimes and the summon alert; portals, sparkles, crowns and badges over heads."] },
	{ "window", W.L["This window"], W.L["Size, wide pages, position, tips, updates and Check my game."] },
} end)
local SECTIONS = Mod.SECTIONS

-- each shown section's range in the scroll content: { key, top, bottom }
function Mod.sectionRanges()
	local byPage = {}
	for _, fr in ipairs(st.chain or {}) do
		if fr:IsShown() then
			local t = (st.frameTop and st.frameTop[fr]) or 0
			local b = t + (N(fr.baseH) or N(fr:GetHeight()) or 0)
			local r = byPage[fr.page]
			if not r then
				byPage[fr.page] = { key = fr.page, top = t, bottom = b }
			else
				if t < r.top then r.top = t end
				if b > r.bottom then r.bottom = b end
			end
		end
	end
	local list = {}
	for _, sec in ipairs(SECTIONS) do
		local r = byPage[sec[1]]
		if r then list[#list + 1] = r end
	end
	return list
end

local function starterVisible()
	local adv = type(W.Advanced) == "function" and W.Advanced() == true
	if not adv then return false end
	if isWarlock() or st.showDriving then return true end
	local role = (W.Drive and type(W.Drive.Role) == "function") and call(W.Drive.Role) or nil
	return role == "helper" or role == "driver"
end

local function shiftBelow(pg, afterY, delta)
	if not (pg and delta ~= 0) then return end
	for _, h in ipairs(st.headings or {}) do
		if h:GetParent() == pg and h.topY and h.topY > afterY then
			h.topY = h.topY + delta
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", pg, "TOPLEFT", PAD + 16, -h.topY)
		end
	end
	for _, g in ipairs(st.groups or {}) do
		if g:GetParent() == pg and g.topY and g.topY > afterY then
			g.topY = g.topY + delta
			g.nextY = g.nextY + delta
			g:ClearAllPoints()
			g:SetPoint("TOPLEFT", pg, "TOPLEFT", PAD, -g.topY)
		end
	end
	if pg == st.driveAdv then
		if st.driveCmd and st.driveCmd.topY and st.driveCmd.topY > afterY then
			st.driveCmd.topY = st.driveCmd.topY + delta
			st.driveCmd:ClearAllPoints()
			st.driveCmd:SetPoint("TOPLEFT", pg, "TOPLEFT", PAD + 4, -st.driveCmd.topY)
		end
		if st.bellY and st.bellY > afterY then st.bellY = st.bellY + delta end
		if pg.baseH then pg.baseH = pg.baseH + delta end
	elseif pg == st.winChk then
		st.checkY = (st.checkY or 0) + delta
		st.winBase = (st.winBase or 0) + delta
		if st.results then
			st.results:ClearAllPoints()
			st.results:SetPoint("TOPLEFT", pg, "TOPLEFT", PAD, -st.checkY)
		end
	end
end

local function setRowNote(ctl, noteKey, text)
	local r = ctl and ctl.row
	if not (r and r.group) then return false, nil end
	if st[noteKey] == text then return false, r.below end
	st[noteKey] = text
	local before = N(r:GetHeight()) or 0
	if text then
		if not r.below and r._below then r.below, r._below = r._below, nil; r.below:Show() end
		if r.below then
			RowsMod.fitNoteUnderPara(r.below, text)
			r.group:Layout()
			r.group.nextY = r.group.nextY + ((N(r:GetHeight()) or before) - before)
		else
			RowsMod.noteUnder(ctl, 0, text)
		end
	elseif r.below then
		r.below:Hide(); r._below, r.below = r.below, nil; r.group:Layout()
		r.group.nextY = r.group.nextY + ((N(r:GetHeight()) or before) - before)
	end
	local delta = (N(r:GetHeight()) or before) - before
	if delta ~= 0 then shiftBelow(r.group:GetParent(), r.group.topY or 0, delta) end
	return true, text and r.below or nil
end

local function syncStarterNote()
	local hl = type(W.HelperListInfo) == "function" and call(W.HelperListInfo) or nil
	local listText
	if type(hl) == "table" and hl.count then
		local useChecked = type(hl.checked) == "number" and hl.checked > 0
		local hhmm = type(date) == "function" and date("%H:%M", useChecked and hl.checked or hl.made) or "00:00"
		listText = useChecked
			and W.Lf("Wuber list: %d names from the Wuber Helper, checked %s. Type /reload to load a newer one.", hl.count, hhmm)
			or W.Lf("Wuber list: %d names from the Wuber Helper, loaded %s. Type /reload to load a newer one.", hl.count, hhmm)
	end
	local outdated = type(W.HelperOutdated) == "function" and call(W.HelperOutdated) == true
	local outdatedText = outdated and W.L["Your Wuber Helper is out of date: wuber.io/helper"] or nil
	local onStarter = starterVisible()
	local starterText = (listText and (onStarter and outdatedText) and (listText .. "\n" .. outdatedText))
		or listText or (onStarter and outdatedText) or nil
	local checkText = (not onStarter) and outdatedText or nil
	st.notes = st.notes or {}
	local changed1, starterBelow = setRowNote(st.controls and st.controls["starter"], "starterNoteText", starterText)
	local changed2, checkBelow = setRowNote(st.controls and st.controls["check"], "checkNoteText", checkText)
	st.notes.helperList = listText and starterBelow or nil
	st.notes.helperOutdated = outdatedText and (onStarter and starterBelow or checkBelow) or nil
	return changed1 or changed2
end
RowsMod.syncStarterNote = syncStarterNote
