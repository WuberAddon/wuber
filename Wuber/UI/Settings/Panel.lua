-- Module: UI.Settings.Panel
-- Purpose: Settings panel build, layout and update (UI.BuildSettings/OpenSettings/CloseSettings) and the
--   "How Wuber finds drivers" help page.
-- Options page: at login one plain frame "WuberOptionsPage" (a line and an "Open Wuber settings" button) goes into the
--   game's Options > AddOns list (Settings.RegisterCanvasLayoutCategory, else InterfaceOptions_AddCategory, else nothing).
--   The button opens Wuber's own settings beside the game's window; it never closes or hooks the game's window, and in
--   combat it only says so. Mod.optionsFrame() returns the page (nil when the client has no such list).
-- API: UI.LayoutSettings, UI.UpdateSettings, UI.BuildSettings, UI.OpenSettings, UI.CloseSettings,
--   UI.SettingsShown, UI.HelpShown, UI.OpenHelp, UI.CloseHelp,
--   UI.ScrollHelp, UI.HasOpenMap, UI.HELP_TITLE, UI.HELP, UI.HELP_FOOTER (the text of the Help page)
-- Internals: SECTIONS, sectionRanges, wideLayout, buildNav, foldLayout, helpWide, helpLayout, viewLayout, search,
--   openSection, openResult, back, selectSection, sectionMove, pagesOf, mayTravel, coverTab, pushedShown, coverSoon, panelMove,
--   syncGlassBackdrop, helpTitle, linesFor, placePara, paragraph, creditsInfo, creditsText, layoutCredits, optionsFrame
--   (these from pagesOf on, SECTIONS, sectionRanges and sectionMove also under their old names on UI.Settings.Pages);
--   sets UI.Settings.Rows.syncStarterNote (the notes under the starter list's row and the check's row)
-- (design 2, N) Folded, Settings and Help are pages pushed in from the right (A.Push) and popped by their back
-- chevron (A.PopPage), inside st.pages (a frame the size of the window that cuts them off); a section is pushed
-- over the Settings home the same way. In combat the swap is at once (opts.secure). Unfolded, or when the call
-- itself opens the window, they keep the short slide. A move ends first on a fold, a close, a new open.
-- Unfolded: the search box and a narrow section list on the left (in the panel), the
-- chosen section's rows on the right (the scroll area shows only that section's range); a search
-- shows its matches on the right instead. Help unfolded (H24-07): the page takes the whole pane and wraps again; (older: contents list left, the text right);
-- the part being read is lit in the list as you scroll or click (2.3.2, I31).
-- Folded (round 9, G1): a Settings home (the search box and a card per section, each with what
-- it is set to); a tap opens just that section, with the back arrow to the home. st.view is
-- "home" | "results" | "section"; st.query what is typed. UI.OpenSettings(where): where = a
-- section key ("riding", "driving", "map", "sound", "window"; "drive" and "bell" = Driving)
-- opens that section, else the home.
-- Uses: UI.Settings.Rows, UI.Settings.ThemePicker, UI.Settings.Find, UI.Settings.Pages, UI.Kit
-- Later: UI.Tips (ShowAgain, else ShowNow: Help's "Show a tip" row), UI.Fold (Register, IsUnfolded: the unfolded layout), FX.Emblem (W.Emblem.Active,
--   W.Emblem.Mine, W.Emblem.Sweep: the Pioneer emblem rows), UI.Bug (UI.Bug.Open: the "Report a bug" rows)
-- Events: listens Listen SETTINGS (advanced, glass, theme), THEME, RESIZE, OnLogin (the options page); fires SETTINGS, PAGE (open, close, help)
-- Standalone: no
-- Test: tests/ui/settings/panel_test.lua
-- From: UI_Settings.lua 583-1259 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Settings.Panel", { "UI.Settings.Rows", "UI.Settings.ThemePicker", "UI.Settings.Find", "UI.Settings.Pages", "UI.Kit" })
local PagesMod = W.Mod("UI.Settings.Pages")
local RowsMod = W.Mod("UI.Settings.Rows")
local LookMod = W.Mod("UI.Settings.ThemePicker")
local FindMod = W.Mod("UI.Settings.Find")
local KitMod = W.Mod("UI.Kit")
local INNER = RowsMod.INNER
local N = RowsMod.N
local PAD = RowsMod.PAD
local S = RowsMod.S
local TOP_H = RowsMod.TOP_H
local WIN_W = RowsMod.WIN_W
local btn = PagesMod.btn
local buildDriving = PagesMod.buildDriving
local buildDriving2 = PagesMod.buildDriving2
local buildDriving3 = PagesMod.buildDriving3
local keyRow = PagesMod.keyRow
local optToggle = PagesMod.optToggle
local buildRiding8 = RowsMod.buildRiding8
local buildWindow8 = RowsMod.buildWindow8
local buttonRow = RowsMod.buttonRow
local call = RowsMod.call
local db = RowsMod.db
local dopts = PagesMod.dopts
local hiddenCount = RowsMod.hiddenCount
local inCombat = RowsMod.inCombat
local isWarlock = RowsMod.isWarlock
local row = RowsMod.row
local runCheck = RowsMod.runCheck
local safeScript = RowsMod.safeScript
local section = RowsMod.section
local set = RowsMod.set
local st = RowsMod.st
local toggleRow = RowsMod.toggleRow
local turnOnPlates = RowsMod.turnOnPlates
local badgeMotion = PagesMod.badgeMotion
local scaleNow = LookMod.scaleNow
local timeFormat = PagesMod.timeFormat
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

---------------------------------------------------------------------------
-- The pages frame and its moves, the Options page, Help's words, the credits, the starter list's note
---------------------------------------------------------------------------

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

-- the old names (these stood in UI.Settings.Pages, which loads before this file)
PagesMod.helpTitle, PagesMod.pagesOf, PagesMod.mayTravel = Mod.helpTitle, Mod.pagesOf, Mod.mayTravel
PagesMod.syncGlassBackdrop, PagesMod.coverTab, PagesMod.pushedShown = Mod.syncGlassBackdrop, Mod.coverTab, Mod.pushedShown
PagesMod.coverSoon, PagesMod.panelMove, PagesMod.sectionMove = Mod.coverSoon, Mod.panelMove, Mod.sectionMove
PagesMod.linesFor, PagesMod.optionsFrame = Mod.linesFor, Mod.optionsFrame
PagesMod.placePara, PagesMod.paragraph = Mod.placePara, Mod.paragraph
PagesMod.creditsInfo, PagesMod.creditsText, PagesMod.layoutCredits = Mod.creditsInfo, Mod.creditsText, Mod.layoutCredits
PagesMod.SECTIONS, PagesMod.sectionRanges = Mod.SECTIONS, Mod.sectionRanges

local layoutCredits = Mod.layoutCredits
local coverSoon = Mod.coverSoon
local coverTab = Mod.coverTab
local paragraph = Mod.paragraph
local placePara = Mod.placePara
local mayTravel = Mod.mayTravel
local pagesOf = Mod.pagesOf
local panelMove = Mod.panelMove
local sectionMove = Mod.sectionMove

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------

local function build(win)
	st.controls, st.fields, st.sliders, st.chain, st.frameTop = {}, {}, {}, {}, {}
	st.creditsHead, st.creditsCount, st.creditsBox, st.credits = nil, nil, nil, nil
	st.creditsW, st.creditsRs, st.creditsP, st.creditsDn, st.creditsRn = nil, nil, nil, nil, nil
	st.hiddenShown, st.lastHidden, st.lastOpenMap, st.lastBadge, st.lastReduce = nil, nil, nil, nil, nil
	local p = CreateFrame("Frame", nil, pagesOf(win))
	-- (design 2, C) from the top of the screen down to the tab bar (as high as before): the back chevron and the
	-- title are in the header zone, left of the window's x
	p:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
	p:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, UI.TABBAR_H or TOP_H)
	p:SetFrameLevel(win:GetFrameLevel() + 40)
	p:EnableMouse(true)
	p.bg = T.Tex(p, "winbg", "BACKGROUND")
	p.bg:SetAllPoints(p)
	p.bg:SetTexCoord(0, 504 / 512, 0, (1 - TOP_H / KitMod.WIN_H) * (840 / 1024))
	-- 3x3 slice: unfolded the panel is 720 wide, tall it grows vertically; at 360x600 it draws as before
	p.slices = KitMod.threeSlice(p.bg, p, T.MEDIA .. "winbg", "BACKGROUND", 0, 504 / 512, 0, (1 - TOP_H / KitMod.WIN_H) * (840 / 1024), 0, 0, KitMod.BODY_H)
	p:Hide()
	st.panel = p
	st.builtKey = W.myKey -- the name the name-based rows (founder crown, Pioneer switch) were built for

	local back = T.RoundButton(p, "back", 32, "card")
	back:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -12) -- on the line of the window's x (the header zone's middle)
	safeScript(back, "OnClick", function() Mod.back() end)
	st.back = back
	if UI.HeadPush then
		UI.HeadPush(p)
		p:HookScript("OnShow", function() pcall(UI.HeadPush) end)
		p:HookScript("OnHide", function() pcall(UI.HeadPush) end)
	end
	T.Tip(back, W.L["Back"], function()
		if not st.wide and st.view ~= "home" then return W.L["Back to Settings: every section and the search."] end
		return W.L["Close Settings. Changes are saved as you make them."]
	end)
	local title = T.Text(p, "display", "white", "LEFT", "bold")
	title:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -48)
	title:SetText(W.L["Settings"])
	st.title = title
	-- (E3b-05 / D3-10) root "Settings" sits large on the page below the header; the hint sits under it.
	-- Folded section sub-pages still show their section name in the header bar beside the back arrow.
	local hint = T.Text(p, "caption", "muted", "LEFT", "regular")
	hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
	hint:SetText(W.L["Hover over anything for help"])
	st.hint = hint
	function Mod.headTitle()
		local sub = not st.wide and st.view == "section"
		T.SetFont(title, sub and "heading" or "display", "bold")
		title:ClearAllPoints()
		if sub then
			title:SetPoint("LEFT", back, "RIGHT", 12, 0)
		else
			title:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -48)
		end
	end
	Mod.headTitle()

	-- the rows' scroll: one section's range at a time (folded and unfolded), soft edges (S6)
	local clip = CreateFrame("Frame", nil, p)
	-- one level for good, made before its rows: above the Fold's side pane (empty for Settings) when
	-- unfolded; never changed after, so rows that set their own levels (the sliders' knobs) stay on top
	clip:SetFrameLevel((N(p:GetFrameLevel()) or 0) + 10)
	clip:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -48)
	clip:SetSize(WIN_W, KitMod.BodyH() - 48 - 6)
	Try(clip, "SetClipsChildren", true)
	clip:EnableMouseWheel(true)
	safeScript(clip, "OnMouseWheel", function(_, delta)
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, st.scrollTarget - (tonumber(delta) or 0) * 70))
	end)
	st.clip = clip
	local c = CreateFrame("Frame", nil, clip)
	c:SetSize(WIN_W, 900)
	c:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0)
	st.content = c
	T.EdgeFade(clip, { content = c, source = function()
		local lo = st.scrollMin or 0
		return (st.scroll or 0) - lo, (st.scrollMax or 0) - lo
	end })
	safeScript(clip, "OnUpdate", function(_, elapsed)
		if st.scroll == st.scrollTarget then return end
		local k = math.min(1, (elapsed or 0) * 14)
		local y = st.scroll + (st.scrollTarget - st.scroll) * k
		if math.abs(y - st.scrollTarget) < 0.5 then y = st.scrollTarget end
		st.scroll = y
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, y)
	end)

	local function makePage(page, adv)
		local f = CreateFrame("Frame", nil, c)
		f:SetSize(WIN_W, 10)
		f.page = page
		f.adv = adv and true or false
		st.chain[#st.chain + 1] = f
		return f
	end

	-- Riding: always shown
	local riding = makePage("riding", false)
	st.riding = riding
	st.secY = { riding = { riding, 0 } }
	local y = section(riding, 6, W.L["Riding"])
	y = buildRiding8(riding, y)
	y = RowsMod.buildOverHead(riding, y) -- (2.8.2) BALLER shades, (2.9.0) GLOW UP: the over-head rows (UI.Settings.Rows)
	local hiddenBtn, hiddenRowFrame
	y, hiddenBtn, hiddenRowFrame = buttonRow(riding, y, "hidden", W.L["Hidden drivers"], W.L["Drivers you chose to hide."],
		W.L["In Advanced mode, right-click a driver's card to hide them. This shows every hidden driver again."], W.L["Show all"], function()
			local n = 0
			if type(W.ShowAllDrivers) == "function" then
				n = N(call(W.ShowAllDrivers)) or 0
			else
				n = hiddenCount()
				set("hidden", {})
			end
			UI.Toast(n > 0 and W.Plural(n, "%d driver is back", "%d drivers are back") or W.L["No hidden drivers"], "info")
			UI.UpdateSettings()
		end)
	st.hiddenRow = hiddenBtn
	st.hiddenRowFrame = hiddenRowFrame
	st.ridingGroup = hiddenRowFrame and hiddenRowFrame.group
	riding.baseH = y + 6

	-- Riding: Advanced (no heading)
	local ridingAdv = makePage("riding", true) st.ridingAdv = ridingAdv
	y = RowsMod.buildRidingAdv(ridingAdv, 6)
	y = toggleRow(ridingAdv, y, "autoAccept", W.L["Auto-accept my driver's invite"], W.L["Only the driver you booked, or the Mage bringing your Wuber Eats order; nobody else."],
		W.L["When the driver you booked, or the Mage bringing your Wuber Eats order, invites you, Wuber joins their group for you. Invites from anyone else are left alone."],
		function() return db().autoAccept ~= false end, function(on) set("autoAccept", on) end)
	y = toggleRow(ridingAdv, y, "autoLeave", W.L["Leave the driver's group after I pay"], W.L["A few seconds after your payment has gone through."],
		W.L["Leaves the driver's group by itself a few seconds after you've paid (never in combat)."],
		function() return db().autoLeave ~= false end, function(on) set("autoLeave", on) end)
	local r st.worthY = RowsMod.thankRows(ridingAdv, y) -- (OpenSettings("worth"): the "worth it" line's link)
	r, y = row(ridingAdv, st.worthY, W.L["My time is worth"], W.L["for time saved"], W.TIMEGOLD_ON and W.L["What an hour of your time is worth, in gold. Wuber uses it to tell you if a fare is worth it, before you book. It's your number: set it how you like."]
		or W.L["Wuber shows how much flying each summon saves. This turns that time into gold, so you can see if a fare is worth it."], "slider") st.worthRow = r
	local worth = T.Slider(r, INNER - 28, {
		min = 10000, max = 1000000, step = 10000, value = N(db().timeValue) or 100000, format = timeFormat, labelW = 100,  onChange = function(v) set("timeValueSet", true) set("timeValue", v) end,
	})
	worth.holder:SetPoint("TOPLEFT", r.below, "TOPLEFT", 0, 0)
	T.Tip(worth, W.L["My time is worth"], W.L["Drag to set how much an hour of your time is worth, from 1g to 100g."])
	st.controls.timeValue = worth
	y = RowsMod.sendingRow(ridingAdv, y) -- (decisions N) what Wuber sends, and how much
	ridingAdv.baseH = y + 6

	-- Driving (Warlocks only): always shown (no heading)
	local drive = makePage("driving", false)
	st.drive = drive
	st.secY.driving = { drive, 0 }
	local dy = PagesMod.youDecideRow(drive, 6) -- (2.8.0) "You Drive, You Decide" asked again, at the top of Driving
	dy = optToggle(drive, dy, "autoInvite", W.L["Invite riders who whisper me"], W.L["Whispers and Wuber app requests."],
		W.L["Invites whisperers and app requests, 1.5 s apart. A place you don't summon to waits in your list. Off: click a name to invite."])
	st.notes = st.notes or {}
	dy, st.notes.autoInvite = RowsMod.noteUnder(st.controls["drive.autoInvite"], dy, RowsMod.NOTES.inviteNote, true) -- (quick wins; 2.8.0 its mark)
	dy = toggleRow(drive, dy, "advertOnline", W.L["Post an advert when I go online"], W.L["One line in public chat, by the same click."],
		W.L["Opening also posts one advert line in public chat. At most once every 15 minutes. Never in combat, never without your click. Change the words in Messages."],
		function() return db().advertOnline ~= false end, function(on) set("advertOnline", on) end)
	local br
	br, dy = row(drive, dy, W.L["Your badge"], W.L["On your card, pin and over your head."],
		W.L["A badge riders see next to your name. Pick one, or none. A founder has the crown in place of none: it shows on the card when no other badge is picked, and it can't be given to anyone else."], 94)
	st.badges = {}
	local badges = type(W.BADGES) == "table" and W.BADGES or {}
	local choices = { { id = "", name = W.L["None"] } }
	for _, b in ipairs(badges) do
		if type(b) == "table" and S(b.id) then choices[#choices + 1] = b end
	end
	-- (r54 B) a founder's crown is the automatic choice, picked by default: it replaces None (the crown shows
	-- unless a badge is picked, so None would be a lie). Picking it clears the saved badge ("").
	-- It comes from W.IsCreator on the player's own character; nobody else gets the tile.
	local mine = W.myKey or (W.UnitName and W.Key and W.Key(W.UnitName("player")))
	if type(W.IsCreator) == "function" and mine and W.IsCreator(mine) == true then
		choices[1] = { id = "", founder = true, name = W.L["Founder (automatic)"] }
		st.founderPick = true
	else
		st.founderPick = nil
	end
	st.badgeRow = br
	-- every badge whole: the last one's ring ends inside the row (wraps to a second row if needed)
	local size = 36
	local room = INNER - 28 - 4 -- the ring is 4 wider than the badge
	local perRow = math.max(1, math.min(#choices, math.floor((room - size) / (size + 6)) + 1))
	local gap = perRow > 1 and math.min(44, (room - size) / (perRow - 1)) or 0
	local rows = math.ceil(#choices / perRow)
	if rows > 1 then dy = dy + RowsMod.grow(br, (rows - 1) * (size + 8)) end
	-- (decisions H) the chosen badge's name, in words, under the badges (UI.UpdateSettings writes it)
	local nameH = 16
	dy = dy + RowsMod.grow(br, nameH)
	st.badgeName = T.Text(br, "caption", "muted", "LEFT", "regular")
	st.badgeName:SetPoint("BOTTOMLEFT", br, "BOTTOMLEFT", 16, 10)
	st.badgeName:SetWidth(INNER - 32)
	for i, b in ipairs(choices) do
		local bbtn = CreateFrame("Button", nil, br)
		bbtn:SetSize(size, size)
		local col, line = (i - 1) % perRow, math.floor((i - 1) / perRow)
		bbtn:SetPoint("BOTTOMLEFT", br, "BOTTOMLEFT", 16 + col * gap, 12 + nameH + (rows - 1 - line) * (size + 8))
		bbtn.bg = T.Circle(bbtn, size, "panel", "BACKGROUND")
		bbtn.bg:SetPoint("CENTER", bbtn, "CENTER")
		bbtn.ring = T.Tex(bbtn, "ring", "BORDER")
		bbtn.ring:SetSize(size + 4, size + 4)
		bbtn.ring:SetPoint("CENTER", bbtn, "CENTER")
		bbtn.ring:SetVertexColor(T.RGB("glow"))
		bbtn.ring:Hide()
		-- the ring of a badge not chosen: its own texture, shown or hidden
		bbtn.ringOff = T.Tex(bbtn, "ring", "BORDER")
		bbtn.ringOff:SetSize(size + 4, size + 4)
		bbtn.ringOff:SetPoint("CENTER", bbtn, "CENTER")
		-- one colour call: the game drops a second change of a texture's alpha made while the window's opening fade plays
		if b.founder then bbtn.ringOff:SetVertexColor(T.RGB("gold", 0.35)) else bbtn.ringOff:SetVertexColor(T.RGB("line", 0.6)) end
		if b.founder then
			-- the founder tile is always on, in its own dim gold (never the chosen ring)
			bbtn.founder = true
			bbtn.preview = T.Crown(bbtn, size - 6, "settings")
			bbtn.preview:SetPoint("CENTER", bbtn, "CENTER")
		elseif b.id == "" then
			bbtn.icon = T.Icon(bbtn, "close", 16, "muted", "ARTWORK")
			bbtn.icon:SetPoint("CENTER", bbtn, "CENTER")
		else
			bbtn.preview = T.DriverBadge(bbtn, b.id, size - 6)
			if bbtn.preview then
				bbtn.preview:SetPoint("CENTER", bbtn, "CENTER")
				-- (round 13, I2) face-on and still, so each can be told apart (spinning, they were caught
				-- edge-on as thin sticks); the chosen one turns, and one under the mouse (UI.UpdateSettings)
				if type(bbtn.preview.SetStill) == "function" then pcall(bbtn.preview.SetStill, bbtn.preview, true) end
			end
		end
		bbtn.id = b.founder and "\0founder" or b.id
		bbtn.badgeName = S(b.name) or b.id
		bbtn:RegisterForClicks("LeftButtonUp")
		safeScript(bbtn, "OnEnter", function(self) self.hover = true badgeMotion(self) end)
		safeScript(bbtn, "OnLeave", function(self) self.hover = nil badgeMotion(self) end)
		T.Press(bbtn)
		safeScript(bbtn, "OnClick", function(self)
			local ch = type(W.Char) == "function" and call(W.Char)
			if type(ch) ~= "table" then return end
			ch.badge = self.founder and "" or self.id -- the crown tile: no pick, the crown shows by itself
			W.Fire("SETTINGS", "badge")
			if type(W.SendBeacon) == "function" then call(W.SendBeacon) end
			A.Pop(self, 0.3)
			UI.UpdateSettings()
		end)
		if b.founder then
			T.Tip(bbtn, W.L["Founder (automatic)"], W.L["Your founder's crown. It always shows on your pin and over your head. Pick it to show it on your card too, in place of another badge. It can't be given to anyone else."])
		else
			T.Tip(bbtn, S(b.name) or b.id, b.id == "" and W.L["No badge."] or W.Lf("Show the %s badge to riders.", S(b.name) or b.id))
		end
		st.badges[#st.badges + 1] = bbtn
	end
	dy = keyRow(drive, dy)
	-- (2.8.2) Guild rides on the house: off by default; Drive.Net checks the guild roster as each ride is taken
	dy = optToggle(drive, dy, "guildHouse", W.L["Guild rides on the house"], W.L["Riders from your own guild pay nothing. Everyone else pays your normal price."])
	dy = PagesMod.resetEarningsRow(drive, dy)
	st.driveH = dy + 6
	drive.baseH = st.driveH
	pcall(drive.SetHeight, drive, st.driveH)
	-- Driving: Advanced
	local driveAdv = makePage("driving", true)
	st.driveAdv = driveAdv
	dy = 6
	dy = buildDriving(driveAdv, dy)
	dy = buildDriving2(driveAdv, dy)
	dy = buildDriving3(driveAdv, dy)
	driveAdv.baseH = dy + 6
	pcall(driveAdv.SetHeight, driveAdv, driveAdv.baseH)
	-- Map: always shown
	local map = makePage("map", false)
	st.secY.map = { map, 0 }
	y = section(map, 6, W.L["Map"])
	y = toggleRow(map, y, "mapPins", W.L["Drivers on the world map"],
		UI.HasOpenMap() and W.L["Best with OpenMap: installed"] or W.L["Best with OpenMap: not installed"],
		W.L["Pins show drivers, prices and your route on the world map; click one to book. Best with OpenMap; works without it."],
		function() return db().mapPins ~= false end, function(on) set("mapPins", on) end)
	st.mapRow = st.rows[#st.rows]
	y = toggleRow(map, y, "minimap", W.L["Minimap button"], W.L["The Wuber button by the minimap."],
		W.L["Shows the Wuber button by the minimap. /wuber always opens the window too."],
		function() return not db().minimapHidden end, function(on) set("minimapHidden", not on) end)
	map.baseH = y + 6

	-- Map: Advanced (Pioneer only)
	local emblem = W.Emblem
	local emblemActive = type(emblem) == "table" and emblem.Active()
	if emblemActive and emblem.Mine() then
		local mapAdv = makePage("map", true)
		y = 6
		y = toggleRow(mapAdv, y, "myEmblem", W.L["Show my Pioneer emblem"], W.L["Over your head, for you and others."],
			W.L["You are one of Wuber's Pioneers, so others with Wuber see a spinning emblem over your head. Turn this off to hide it, for you and for them."],
			function() return db().myEmblem ~= false end, function(on) set("myEmblem", on) W.Safe("emblem", emblem.Sweep) end)
		mapAdv.baseH = y + 6
	end

	-- Sound and effects (no Advanced rows)
	local sound = makePage("sound", false)
	st.secY.sound = { sound, 0 }
	y = section(sound, 6, W.L["Sound"])
	y = toggleRow(sound, y, "sound", W.L["Sounds"], W.L["Pings, chimes and the summon alert."], W.L["Plays a sound when a driver accepts, when the summon is up, and on milestones."], function() return db().sound ~= false end, function(on) set("sound", on) end)
	local masterTip = W.L["Wuber's sounds then follow the game's Master volume."]
	y = toggleRow(sound, y, "soundMaster", W.L["Play Wuber sounds on the Master channel"], W.L["Heard with the game's Sound Effects off."], masterTip, function() return db().soundMaster == true end, function(on) set("soundMaster", on) end)
	local dsTip = W.L["All: fare chimes, rising run notes and request alerts. Fares only: coin chime and rising notes on fares. Off: silent."]
	local dsr; dsr, y = row(sound, y, W.L["Driver sounds"], W.L["Coin chime and rising notes on every fare."], dsTip, 84)
	local dsTip1, dsTip2, dsTip3 = W.L["Fare chimes, rising notes and request alerts."], W.L["Coin chime and rising notes on fares only."], W.L["No driver sounds or flashes. Toasts still show."]
	local ds = RowsMod.segmented(dsr, { { value = "all", label = W.L["All"], tip = dsTip1 }, { value = "fares", label = W.L["Fares only"], tip = dsTip2 }, { value = "off", label = W.L["Off"], tip = dsTip3 } }, (db().driverSounds == "fares" or db().driverSounds == "off") and db().driverSounds or "all", function(v) set("driverSounds", v) end, INNER - 28, 30)
	ds:SetPoint("BOTTOMLEFT", dsr, "BOTTOMLEFT", 16, 12); st.controls.driverSounds = ds
	local leadTip = W.L["Plays again when that player asks again. Needs Driver sounds on All."]
	y = toggleRow(sound, y, "leadSound", W.L["Zensunim ping"], W.L["A sound when a new chat request arrives."], leadTip, function() return db().leadSound ~= false end, function(on) set("leadSound", on) end)
	y = section(sound, y + 4, W.L["Effects"])
	local er; er, y = row(sound, y, W.L["Effects"], W.L["Portals, sparkles and celebrations."], W.L["Full: every effect. Light: no full-screen effects, still badges. Off: no effects at all. Only the minimap button still pulses, while your summon is up or the big button has a click for you."], 84)
	local fx = RowsMod.segmented(er, { { value = "full", label = W.L["Full"], tip = W.L["Every effect, full screen portals included."] }, { value = "light", label = W.L["Light"], tip = W.L["Effects in the window only, still badges."] }, { value = "off", label = W.L["Off"], tip = W.L["No effects. Calm and quick."] } }, T.FxLevel(), function(v) set("fx", v) end, INNER - 28, 30)
	fx:SetPoint("BOTTOMLEFT", er, "BOTTOMLEFT", 16, 12); st.controls.fx = fx
	-- (design 2) pages and sheets fade in place instead of sliding (Theme.Anim's T.ReduceMotion reads it)
	y = toggleRow(sound, y, "reduceMotion", W.L["Reduce motion"], "", W.L["Nothing slides, grows, pulses or turns. Pages and sheets fade in place instead."], function() return db().reduceMotion == true end, function(on) set("reduceMotion", on and true or false) end)
	local emblemsOn = type(W.Emblem) == "table" and type(W.Emblem.Active) == "function" and W.Emblem.Active() == true
	y = toggleRow(sound, y, "plates", W.L["Badges over heads"],
		emblemsOn and W.L["Crowns, badges and Pioneer emblems over nameplates."] or W.L["Crowns and badges over nameplates."],
		emblemsOn and W.L["Shows badges, crowns and Pioneer emblems (violet riders, teal drivers) over heads. Needs friendly nameplates on. Not in dungeons or raids."]
		or W.L["Shows driver badges (and the founders' crown) above players' heads. Needs friendly nameplates on."],
		function() return db().plates ~= false and db().emblems ~= false end,
		function(on) on = on and true or false; set("plates", on); set("emblems", on); if type(W.Emblem) == "table" and type(W.Emblem.Sweep) == "function" then W.Safe("emblem", W.Emblem.Sweep) end end)
	-- (2.9.0) Christmas hat: Santa hat over Wuber players' heads on 24 & 25 Dec (on by default)
	y = toggleRow(sound, y, "xmasHat", W.L["Christmas hat"], W.L["On 24 and 25 Dec."],
		W.L["On: a Santa hat appears over every Wuber player's head on Christmas Eve and Christmas Day. Off: your usual badges and emblems show instead."],
		function() return db().xmasHat ~= false end,
		function(on) set("xmasHat", on and true or false) end)
	st.sound = sound
	st.soundBaseY = y
	-- a full-width button: the game's friendly nameplates (needed for the badges over heads)
	local plates = T.Pill(sound, W.L["Turn on friendly nameplates"], "dark", INNER, 38)
	plates:SetPoint("TOPLEFT", sound, "TOPLEFT", PAD, -(y + 8))
	plates.fill:SetColor("raised")
	plates:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(plates, "OnClick", turnOnPlates)
	T.Tip(plates, W.L["Turn on friendly nameplates"], W.L["Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads. Out of combat only."])
	RowsMod.index(plates, W.L["Turn on friendly nameplates"], "", W.L["Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads."])
	st.controls.nameplates = plates
	st.platesBtn = plates
	local showPlatesBtn = not RowsMod.friendlyPlatesOn()
	plates:SetShown(showPlatesBtn)
	sound.baseH = y + (showPlatesBtn and (8 + 38 + 8) or 0) + 6

	-- This window: always shown
	local winSec = makePage("window", false)
	st.winSec = winSec
	st.rest = winSec
	st.secY.window = { winSec, 0 }
	y = section(winSec, 6, W.L["This window"])
	y = toggleRow(winSec, y, "advanced", W.L["Advanced mode"], W.L["Every setting, and Wuber's extra tools."],
		W.L["Advanced mode shows every setting, the wide window, crews, statistics and the other extra tools. Turning it off hides them again and changes nothing you have set."],
		function() return type(W.Advanced) == "function" and W.Advanced() == true end,
		function(on)
			if type(W.SetAdvanced) == "function" then W.SetAdvanced(on) end
			UI.UpdateSettings()
		end)
	local wr if LookMod.sizeRow then y = LookMod.sizeRow(winSec, y) end -- (2.9.0) Size: Small / Medium / Large / Fit my screen
	wr, y = row(winSec, y, W.L["Window size"], W.L["let go to apply"],
		W.L["Makes the Wuber window bigger or smaller."], "slider")
	y = y + RowsMod.grow(wr, 4)
	local resetW = RowsMod.pillW(W.L["Reset"], 64, 26) -- (k4) as wide as its words need, 64 at least
	local sizeSlider = T.Slider(wr, INNER - 28 - resetW - 10, {
		min = 0.6, max = 1.6, step = 0.05, value = scaleNow(),
		format = function(v) return math.floor(v * 100 + 0.5) .. "%" end,
		onChange = function(v) set("scale", v) end, live = false,
	})
	sizeSlider.holder:SetPoint("LEFT", wr.below, "LEFT", 0, 0)
	T.Tip(sizeSlider, W.L["Window size"], W.L["Drag to make the window bigger or smaller."])
	st.controls.scale = sizeSlider
	local resetBtn = T.Pill(wr, W.L["Reset"], "dark", resetW, 26)
	resetBtn:SetPoint("RIGHT", wr.below, "RIGHT", 0, 0)
	resetBtn.fill:SetColor("raised")
	resetBtn:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(resetBtn, "OnClick", function()
		local d = db()
		local pos0, scale0 = d.pos, d.scale -- (decisions N) kept only in the Undo
		d.pos, d.scale = nil, nil
		W.Fire("SETTINGS", "pos")
		W.Fire("SETTINGS", "scale")
		local function putBack()
			d.pos, d.scale = pos0, scale0
			W.Fire("SETTINGS", "pos")
			W.Fire("SETTINGS", "scale")
			st.controls.scale:Set(scaleNow())
			local function place()
				if UI.ApplyScale then UI.ApplyScale() end
				if UI.PlaceWindow then UI.PlaceWindow() end
			end
			if inCombat() and W.AfterCombat then W.AfterCombat(place) else place() end
		end
		local function moveBack()
			local wwin = UI.state and UI.state.win
			if wwin then
				if UI.ApplyScale then UI.ApplyScale() end
				-- the default place keeps clear of the chat box, like a first open
				if not (UI.PlaceWindow and UI.PlaceWindow()) then
					wwin:ClearAllPoints()
					wwin:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
				end
			end
			RowsMod.resetDone((pos0 ~= nil and 1 or 0) + (scale0 ~= nil and 1 or 0), putBack, W.L["Window back in its usual place"])
		end
		st.controls.scale:Set(scaleNow())
		if inCombat() then
			-- (HUNT-59) the window cannot move in a fight: move it after, and only then say it is back
			UI.Toast(W.L["Window moves after combat"], "info")
			if W.AfterCombat then W.AfterCombat(moveBack) end
		else
			moveBack()
		end
	end)
	T.Tip(resetBtn, W.L["Reset"], W.L["Puts the window back at its usual place and size: the middle of the screen, or beside the chat box when the middle would cover it."])
	st.controls.resetPos = resetBtn
	y = LookMod.winHeightRow(winSec, y) y = RowsMod.streamRow(winSec, y) y = RowsMod.streamMarkRow(winSec, y) y = RowsMod.themeRow(winSec, y) y = RowsMod.languageRow(winSec, y) y = LookMod.fxRow(winSec, y) y = LookMod.realmTypeRow(winSec, y) winSec.baseH = y + 6 -- (2.5.0) the language row: none on an English client

	-- This window: Advanced (Wide pages), then Check my game and its results card in a frame of their own,
	-- so the check is the last row of the page in both modes, directly above the footer
	local winAdv = makePage("window", true)
	y = 6
	y = buildWindow8(winAdv, y)
	winAdv.baseH = y + 6

	local winChk = makePage("window", false)
	st.winChk = winChk
	y = 6
	st.checkRowY = y
	y = buttonRow(winChk, y, "check", W.L["Check my game"], W.L["See what your game supports."],
		W.L["Tests the game features Wuber uses (drawing, the map, the network, summons) and lists the results."], W.L["Check"], runCheck)
	y = y + 6 -- the results card sits clear of the last group
	st.checkY = y
	local res = T.Card(winChk, INNER, 60, { colour = "panel", radius = 12, shadow = false, border = "line" })
	res:SetPoint("TOPLEFT", winChk, "TOPLEFT", PAD, -y)
	res.head = T.Text(res, "caption", "white", "LEFT", "bold")
	res.head:SetPoint("TOPLEFT", res, "TOPLEFT", 14, -14)
	res.head:SetWidth(INNER - 28)
	Try(res.head, "SetWordWrap", true)
	res:Hide()
	st.results = res
	st.winBase = y
	winChk.baseH = y + 6

	-- This window: footer (About + Pioneers credits)
	local winFoot = makePage("window", false)
	st.winFoot = winFoot
	st.about = T.Text(winFoot, "caption", "muted", "CENTER", "regular")
	st.about:SetWidth(INNER)
	Try(st.about, "SetWordWrap", true)
	st.about:SetText(RowsMod.aboutText())
	winFoot.baseH = 60

	-- the search and the folded home (UI.Settings.Find); "How Wuber finds drivers" is the home's
	-- last card (unfolded: the list's Help link)
	FindMod.build(p)
	st.helpRow = st.find.help
	if type(RowsMod.syncStarterNote) == "function" then RowsMod.syncStarterNote() end
	UI.LayoutSettings()
	-- the unfolded layout: registered with the window, built on the first unfold
	local F = UI.Fold
	if type(F) == "table" and type(F.Register) == "function" then
		F.Register("settings", { build = Mod.foldBuild, layout = Mod.foldLayout })
	end
end

-- Places the sections (Driving only for Warlocks; Advanced frames only in Advanced; the check's results grow the window section).
function UI.LayoutSettings()
	if not st.panel then return end
	local warlock = isWarlock()
	-- (HUNT-23) opened from the Drive tab's gear: Driving shows to anyone
	if st.showDriving then warlock = true end
	-- any class that runs a service or helps in a crew
	local role = (not warlock and W.Drive and type(W.Drive.Role) == "function") and call(W.Drive.Role) or nil
	if role == "helper" or role == "driver" then warlock = true end
	local adv = type(W.Advanced) == "function" and W.Advanced() == true

	if st.hiddenRowFrame and st.ridingGroup and st.riding then
		local showHid = hiddenCount() > 0
		if st.hiddenShown ~= showHid then
			st.hiddenShown = showHid
			st.hiddenRowFrame:SetShown(showHid)
			st.riding.baseH = (N(st.ridingGroup.topY) or 6) + (N(st.ridingGroup:Layout()) or 0) + 6
		end
	end
	if st.sound and st.platesBtn then
		local showBtn = not RowsMod.friendlyPlatesOn()
		st.platesBtn:SetShown(showBtn)
		st.sound.baseH = (st.soundBaseY or 0) + (showBtn and (8 + 38 + 8) or 0) + 6
	end
	if st.winChk then
		local wy = st.winBase or 0
		if st.results and st.results:IsShown() then wy = wy + (N(st.results:GetHeight()) or 60) + 8 end
		st.winChk.baseH = wy + 6
	end
	if st.winFoot then
		local cw, rs = N(st.winFoot:GetWidth()) or 0, type(W.Ruleset) == "function" and call(W.Ruleset) or false
		local p = type(W.PIONEERS) == "table" and W.PIONEERS or false
		local dp = p and rs and type(p.drivers) == "table" and p.drivers[rs] or false
		local rp = p and rs and type(p.riders) == "table" and p.riders[rs] or false
		local dn, rn = dp and #dp or 0, rp and #rp or 0
		if st.creditsW ~= cw or st.creditsRs ~= rs or st.creditsP ~= p or st.creditsDn ~= dn or st.creditsRn ~= rn then
			st.creditsW, st.creditsRs, st.creditsP, st.creditsDn, st.creditsRn = cw, rs, p, dn, rn
			st.about:ClearAllPoints(); st.about:SetPoint("TOP", st.winFoot, "TOP", 0, -8)
			st.winFoot.baseH = (layoutCredits() or 0) + 60
		end
	end

	-- (#295) a Driving page is as tall as its lowest card really stands: a note that wraps at a big Wuber size makes a card taller
	-- than the y its builder counted, and the page under it (Advanced Driving's first heading) lay 3 px inside it
	for _, pg in ipairs({ st.drive, st.driveAdv, st.winSec }) do
		local need = 0
		for _, g in ipairs(st.groups or {}) do
			if g.topY and g:GetParent() == pg then need = math.max(need, g.topY + (N(g:GetHeight()) or 0)) end
		end
		if need + 6 > (N(pg.baseH) or 0) or pg == st.winSec or pg == st.drive then
			if need > 0 then pg.baseH = need + 6 end
		end
	end

	local top = 0
	st.frameTop = {}
	for _, fr in ipairs(st.chain or {}) do
		local show = (fr.page ~= "driving" or warlock) and (not fr.adv or adv or (st.showWorth and fr == st.ridingAdv))
		if show then
			local h = N(fr.baseH) or 0
			fr:SetHeight(h)
			fr:ClearAllPoints()
			fr:SetPoint("TOPLEFT", st.content, "TOPLEFT", 0, -top)
			fr:Show()
			st.frameTop[fr] = top
			top = top + h
		else
			fr:Hide()
			st.frameTop[fr] = top
		end
	end
	st.driveTop = st.frameTop[st.drive] or 0
	st.restTop = st.frameTop[st.winChk] or 0
	st.content:SetHeight(top)
	st.contentH = top
	return Mod.viewLayout()
end

-- every section's rows show their saved values: each section's file has its own sync
local function sync8()
	RowsMod.syncRiding()
	PagesMod.syncDriving()
	if LookMod.syncWidePages then LookMod.syncWidePages() end
	RowsMod.syncUpdates()
end
RowsMod.sync8 = sync8 -- (the old name: it stood in UI.Settings.Rows)

local TOGGLE_KEYS = { "advanced", "mapPins", "plates", "ballerShades", "ballerOthers", "glowMine", "glowOthers", "xmasHat", "myEmblem", "minimap", "sound", "soundMaster", "leadSound", "autoAccept", "autoLeave", "thankWhisper", "advertOnline", "starter", "reduceMotion", "groupFinder", "showDriverNotes", "listButtons", "heardSellers", "thankSellers", "acceptSeller", "onlyWhenOpened", "nextStop", "clickersBoard", "mageTip", "bgAlerts", "drive.autoInvite", "drive.guildHouse", "drive.wuberHourAuto", "drive.autoReply", "drive.autoPublic", "drive.acceptUnder", "drive.kickAfter", "drive.locked" }
-- The controls show the saved values (something else may have changed them).
function UI.UpdateSettings()
	if not st.panel then return end
	local c = st.controls
	for _, key in ipairs(TOGGLE_KEYS) do
		local t = c[key]
		if t and t.get then
			local on = t.get() and true or false
			if t.on ~= on then t:SetOn(on) end
		end
	end
	local fxLvl = T.FxLevel() if c.fx and c.fx.value ~= fxLvl then c.fx:SetValue(fxLvl, true) end if c.fxWindow and c.fxWindow.value ~= fxLvl then c.fxWindow:SetValue(fxLvl, true) end
	local dsVal = (db().driverSounds == "fares" or db().driverSounds == "off") and db().driverSounds or "all"
	if c.driverSounds and c.driverSounds.value ~= dsVal then c.driverSounds:SetValue(dsVal) end
	if c.timeValue and not c.timeValue.pending then
		local v = N(db().timeValue) or 100000
		if c.timeValue.value ~= v then c.timeValue:Set(v) end
	end
	if c.scale and not c.scale.pending then
		local v = scaleNow()
		if math.abs((c.scale.value or 0) - v) > 0.001 then c.scale:Set(v) end
	end if LookMod.syncSizes then LookMod.syncSizes() end if c.theme and type(c.theme.Paint) == "function" then c.theme.Paint() end if LookMod.syncRealmType then LookMod.syncRealmType() end if LookMod.syncWinHeight then LookMod.syncWinHeight() end
	local n = hiddenCount()
	if st.hiddenRow and st.lastHidden ~= n then
		st.lastHidden = n
		st.hiddenRow:SetActive(n > 0)
		st.hiddenRow:SetLabel(n > 0 and W.L["Show all"] or W.L["None"])
		local parent = st.hiddenRow:GetParent()
		if parent and parent.desc then parent.desc:SetText(n > 0 and W.Plural(n, "%d driver is hidden.", "%d drivers are hidden.") or W.L["In Advanced mode, right-click a card to hide a driver."]) end
	end
	-- the map row says whether OpenMap is installed
	local mr = st.mapRow
	if mr and mr.desc then
		local has = UI.HasOpenMap()
		if st.lastOpenMap ~= has then
			st.lastOpenMap = has
			mr.desc:SetText(has and W.L["Best with OpenMap: installed"] or W.L["Best with OpenMap: not installed"])
			mr.desc:SetTextColor(T.RGB("muted"))
		end
	end
	-- Driving
	if type(RowsMod.syncStarterNote) == "function" then RowsMod.syncStarterNote() end
	for _, f in ipairs(st.fields or {}) do f:Sync() end
	FindMod.summaries()
	for _, sl in ipairs(st.sliders or {}) do
		if sl.get and not sl.pending then
			local v = N(call(sl.get))
			if v and sl.value ~= v then sl:Set(v) end
		end
	end
	local seg = c["drive.whisperMode"]
	if seg then
		local m = S(dopts().whisperMode) or "auto"
		if m == "macro" then m = "auto" end
		if seg.value ~= m then seg:SetValue(m) end
	end
	local lv = c["drive.leavers"]
	if lv then
		local o = dopts()
		local v = o.autoBlock ~= true and "off" or (o.tellBlocked == true and "tell" or "quiet")
		if lv.value ~= v then lv:SetValue(v) end
	end
	local onScr = c["drive.onScreen"]
	if onScr then
		local b = btn()
		local v = b.shown == false and "wuber" or (b.keepClosed == true and "always" or "waiting")
		if onScr.value ~= v then onScr:SetValue(v) end
	end
	if st.keyRow then
		local k = S(btn().key)
		st.keyRow.desc:SetText(k and W.Format(W.LC("key", "On %s"), k) or W.L["None set"])
	end
	sync8()
	local ch = type(W.Char) == "function" and call(W.Char)
	local badge = type(ch) == "table" and S(ch.badge) or ""
	local rm = type(T.ReduceMotion) == "function" and T.ReduceMotion() == true or false
	if st.lastBadge ~= badge or st.lastReduce ~= rm then
		st.lastBadge, st.lastReduce = badge, rm
		local chosenName
		for _, b in ipairs(st.badges or {}) do
			local on = (b.founder and badge == "") or b.id == badge -- the crown tile (id "") is on while no badge is picked
			b.ring:SetShown(on); b.ringOff:SetShown(not on)
			b.bg:SetVertexColor(T.RGB(on and "raised" or "panel")); b.chosen = on
			if on then chosenName = b.badgeName end
			badgeMotion(b)
		end
		if st.badgeName then st.badgeName:SetText(chosenName or "") end
		if st.badgeRow and st.founderPick then
			st.badgeRow.desc:SetText(badge == "" and W.L["Founder (automatic): the crown shows on your card."] or W.L["Your badge shows on your card. Pick the crown to show it again."])
		end
	end
	UI.LayoutSettings()
end

W.Listen("SETTINGS", function(key)
	if (key == "advanced" or key == "ruleset" or key == "fx" or key == "reduceMotion") and st.panel then
		if key == "advanced" and (st.query or "") ~= "" and st.find then FindMod.paint(st.query) end
		UI.UpdateSettings()
	end
end)

function UI.BuildSettings(win)
	if st.panel or not W.modules["UI.Settings.Pages"] then return end -- no Pages.lua yet (a reload after an update): the restart notice covers it
	build(win)
end

function UI.OpenSettings(where)
	local ui = UI.state
	local winMod = W.Mod and W.Mod("UI.Window"); if ui and not ui.winBuilt and winMod and type(winMod.buildWindow) == "function" then winMod.buildWindow() end
	if not (ui and ui.win) then return false end
	-- built while the game gave no player name ("?"), and the name is known now: build again so the
	-- founder crown tile and the Pioneer switch are there (the old page stays hidden, unused)
	-- (not once the wide page's left list exists: the fold keeps that holder, and a new page would come up without it)
	if st.panel and st.builtKey == "?" and W.myKey and W.myKey ~= "?" and not st.nav then
		st.panel:Hide()
		st.panel, st.nav, st.index = nil, nil, {}
	end
	if not st.panel then build(ui.win) end
	-- Help sits above Settings: close it so the page asked for is the one shown
	if UI.HelpShown() then UI.CloseHelp(true) end
	-- (run 1, a) a window still zooming shut counts as shut: it opens again (else it goes, and Settings with it)
	local wasShown = ui.win:IsShown() and not ui.closing and true or false
	local wasOpen = st.panel:IsShown() and true or false
	A.StopPage(st.pages)
	if not wasShown and UI.Toggle then UI.Toggle(true) end
	ui.settingsOpen = true
	if UI.UpdateStatusBar then W.Safe("status bar", UI.UpdateStatusBar) end -- the ride pill's click now shows the ride
	if UI.PaintGear then UI.PaintGear(true) end -- (design 1, K) the cog is white, never gold
	-- a fresh start: no search, the home (or the section asked for)
	st.query = ""
	st.showDriving, st.showWorth = (where == "drive" or where == "bell"), where == "worth" -- (showWorth: its row shows in Simple mode too)
	if st.find then st.find.box:SetText("") FindMod.paint("") end
	st.view = "home"
	UI.UpdateSettings()
	-- "drive": the Driving section; "bell": its alert character row; "eats": the Wuber Eats row in Riding; "worth": "My time is worth"; a section key: that section
	local key = (where == "drive" or where == "bell") and "driving" or ((where == "eats" or where == "worth") and "riding") or S(where)
	local shown = false
	for _, r in ipairs(Mod.sectionRanges()) do
		if r.key == key then shown = true end
	end
	if shown then
		Mod.openSection(key, true)
	end
	local function rowScroll()
		if where == "bell" then st.bellUntil = (N(GetTime()) or 0) + 5 end
		local y = where == "bell" and ((st.frameTop and st.frameTop[st.driveAdv] or st.driveTop or 0) + (st.bellY or 0))
			or where == "worth" and ((st.frameTop and st.frameTop[st.ridingAdv] or 0) + (st.worthY or 0)) or ((st.frameTop and st.frameTop[st.riding] or 0) + (st.eatsY or 0))
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, y - 8)); st.scroll = st.scrollTarget
		st.content:ClearAllPoints()
		st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
		if where == "worth" then FindMod.flash(st.worthRow) end
	end
	if shown and (where == "bell" or where == "eats" or where == "worth") then rowScroll() end
	ui.animUntil = (N(GetTime()) or 0) + 0.3
	if UI.SyncSecure then UI.SyncSecure() end
	W.Fire("PAGE")
	-- (design 2, N) folded, Settings is a page pushed in from the right; unfolded (the PAGE above unfolds the
	-- window) or with the window just opened it keeps its short slide
	if mayTravel(ui, wasShown) then
		if not wasOpen then panelMove(ui, st.panel, true) else coverTab(true) end
	else
		A.SlideIn(st.panel, 40, 0.24)
		coverTab(true)
	end
	coverSoon(ui)
	-- the page layout (wide window) puts the section back to its top: scroll to the row again
	UI.Refresh(true)
	if shown and (where == "bell" or where == "eats" or where == "worth") then rowScroll() end
	return true
end

function UI.CloseSettings(instant)
	local ui = UI.state
	if ui and UI.HelpShown() then UI.CloseHelp(true) end
	if not (ui and st.panel) then return end
	-- the search box lets go of the keyboard
	local box = st.find and st.find.box
	if box and box.edit:HasFocus() then pcall(box.edit.ClearFocus, box.edit) end
	ui.settingsOpen = false
	if UI.UpdateStatusBar then W.Safe("status bar", UI.UpdateStatusBar) end -- the ride pill takes no click on the ride's own screen
	coverTab(false) -- (run 1, a) back to the page Settings came from: it shows under the page that leaves
	if UI.PaintGear then UI.PaintGear(false) end
	ui.animUntil = (N(GetTime()) or 0) + 0.25
	-- (design 2, N) the back chevron pops the page (folded); a move still running ends first
	A.StopPage(st.pages)
	if instant or not st.panel:IsShown() then
		st.panel:Hide()
	elseif mayTravel(ui, ui.win:IsShown()) then
		panelMove(ui, st.panel, false)
	else
		A.SlideOut(st.panel, 40, 0.18)
	end
	W.Fire("PAGE")
	UI.Refresh(true)
end

function UI.SettingsShown() return st.panel ~= nil and st.panel:IsShown() end

---------------------------------------------------------------------------
-- "How Wuber finds drivers": a page in plain words (from Settings, Home's empty state and
-- the status bar's signal bars), so a short or empty list never looks like a broken addon.
---------------------------------------------------------------------------

local HELP_PX, HELP_HEAD_PX = "caption", "body"
-- (design round 1) the headings carry no picture any more: the words start at the card's margin (14) and
-- run to the right margin; each card measures its text (paragraph) so its height follows
local HELP_X = 14
local HELP_TEXT_W = INNER - 28

local help = { scroll = 0, scrollTarget = 0 }
st.help = help

-- (2.3.2, R3) "Report a bug" (Settings and Help): UI.Bug's window
function Mod.openBug()
	local b = UI.Bug
	if type(b) == "table" and type(b.Open) == "function" then call(b.Open) end
end

function Mod.openFeedback()
	local b = UI.Bug
	if type(b) == "table" and type(b.OpenFeedback) == "function" then call(b.OpenFeedback) end
end

local function buildHelp(win)
	help.texts = {}
	local p = CreateFrame("Frame", nil, pagesOf(win))
	p:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0) -- (design 2, C) as Settings: from the top down to the tab bar
	p:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, UI.TABBAR_H or TOP_H)
	p:SetFrameLevel(win:GetFrameLevel() + 60)
	p:EnableMouse(true)
	p.bg = T.Tex(p, "winbg", "BACKGROUND")
	p.bg:SetAllPoints(p)
	p.bg:SetTexCoord(0, 504 / 512, 0, (1 - TOP_H / KitMod.WIN_H) * (840 / 1024))
	p.slices = KitMod.threeSlice(p.bg, p, T.MEDIA .. "winbg", "BACKGROUND", 0, 504 / 512, 0, (1 - TOP_H / KitMod.WIN_H) * (840 / 1024), 0, 0, KitMod.BODY_H)
	p:Hide()
	help.panel = p

	local back = T.RoundButton(p, "back", 32, "card")
	back:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -12)
	safeScript(back, "OnClick", function() UI.CloseHelp() end)
	T.Tip(back, W.L["Back"], W.L["Back to where you were."])
	help.back = back
	if UI.HeadPush then
		UI.HeadPush(p)
		p:HookScript("OnShow", function() pcall(UI.HeadPush) end)
		p:HookScript("OnHide", function() pcall(UI.HeadPush) end)
	end
	local title = T.Text(p, "heading", "white", "LEFT", "bold")
	title:SetPoint("LEFT", back, "RIGHT", 12, 0)
	-- (design 2, C) the title ends before the window's buttons (the fold button and the x): its words go on a
	-- second line when they do not fit beside them
	-- (r52 F013) all of the buttons' room, with no 40 given back: the words stop 8 before the fold button
	help.titleRoom = (UI.HeadRoom and N(UI.HeadRoom("most")) or 152)
	-- the right end follows the panel's real width (a window that stays narrow while Help believes it is unfolded
	-- would otherwise put the words under the buttons)
	title:SetPoint("RIGHT", p, "TOPRIGHT", -(help.titleRoom + 8), -28)
	Try(title, "SetWordWrap", true)
	Try(title, "SetMaxLines", 2)
	title:SetText(UI.HELP_TITLE)
	help.title = title

	local clip = CreateFrame("Frame", nil, p)
	clip:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -48)
	clip:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 6)
	Try(clip, "SetClipsChildren", true)
	clip:EnableMouseWheel(true)
	safeScript(clip, "OnMouseWheel", function(_, delta)
		help.picked = nil
		help.scrollTarget = math.max(0, math.min(help.scrollMax or 0, help.scrollTarget - (tonumber(delta) or 0) * 70))
	end)
	help.clip = clip
	T.EdgeFade(clip, { source = function() return help.scroll or 0, help.scrollMax or 0 end }) -- S6
	local c = CreateFrame("Frame", nil, clip)
	c:SetSize(WIN_W, 900)
	c:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0)
	help.content = c
	safeScript(clip, "OnUpdate", function(_, elapsed)
		if help.scroll == help.scrollTarget then return end
		local k = math.min(1, (elapsed or 0) * 14)
		local y = help.scroll + (help.scrollTarget - help.scroll) * k
		if math.abs(y - help.scrollTarget) < 0.5 then y = help.scrollTarget end
		help.scroll = y
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, y)
	end)

	help.cards, help.heads, help.bodies = {}, {}, {}
	for i, sec in ipairs(UI.HELP) do
		local card = T.Card(c, INNER, 60, { colour = "card", radius = 12, shadow = false })
		help.cards[i] = card
		if sec.title and sec.title ~= "" then
			local _, e = paragraph(card, 12, i .. ". " .. sec.title, HELP_HEAD_PX, "white", "bold", HELP_TEXT_W, HELP_X)
			help.heads[i] = e
		end
		local _, e = paragraph(card, 12, sec.text, HELP_PX, "muted", "regular", HELP_TEXT_W, HELP_X)
		help.bodies[i] = e
	end
	local urlCard = T.Card(c, INNER, 60, { colour = "card", radius = 12, shadow = false })
	local _, urlHead = paragraph(urlCard, 12, W.L["Where to get Wuber"], HELP_HEAD_PX, "white", "bold", HELP_TEXT_W, HELP_X)
	help.urlHead = urlHead
	local url = S(W.UPDATE_URL) or ""
	local urlBox = T.Field(urlCard, INNER - 16, 30, {
		max = 120, size = "caption",
		get = function() return S(W.UPDATE_URL) or "" end,
	})
	urlBox:SetText(url)
	local ueb = urlBox.edit
	ueb:SetAutoFocus(false)
	ueb:ClearAllPoints()
	ueb:SetPoint("TOPLEFT", urlBox, "TOPLEFT", 10, 0)
	ueb:SetPoint("BOTTOMRIGHT", urlBox, "BOTTOMRIGHT", -10, 0)
	local function selectUrl(self)
		local u = S(W.UPDATE_URL) or ""
		if (S(self:GetText()) or "") ~= u then self:SetText(u) end
		Try(self, "HighlightText")
	end
	Try(ueb, "HookScript", "OnEditFocusGained", function(self) pcall(selectUrl, self) end)
	Try(ueb, "HookScript", "OnMouseUp", function(self) pcall(selectUrl, self) end)
	Try(urlBox, "HookScript", "OnMouseUp", function()
		Try(ueb, "SetFocus")
		pcall(selectUrl, ueb)
	end)
	Try(ueb, "HookScript", "OnTextChanged", function(self, userInput)
		if not userInput then return end
		local u = S(W.UPDATE_URL) or ""
		if (S(self:GetText()) or "") ~= u then
			self:SetText(u)
			Try(self, "HighlightText")
		end
	end)
	safeScript(ueb, "OnEscapePressed", function(self) Try(self, "ClearFocus") end)
	urlBox:EnableMouse(true)
	T.Tip(urlBox, W.L["Where to get Wuber"], W.L["Click the box, then press Ctrl+C to copy the address."])
	T.Tip(ueb, W.L["Where to get Wuber"], W.L["Click the box, then press Ctrl+C to copy the address."])
	-- the note that says a newer Wuber is out opens here: say how to turn it off (the typed command)
	local _, urlNote = paragraph(urlCard, 12, W.L["To stop the note that says a newer Wuber is out, type /wuber updates off."], "caption", "muted", "regular", HELP_TEXT_W, HELP_X)
	help.urlNote = urlNote
	help.urlCard = urlCard
	help.urlBox = urlBox
	local _, footE = paragraph(c, 0, UI.HELP_FOOTER, "caption", "muted", "regular", INNER, PAD)
	help.footer = footE
	local function helpRow(prefix, headText, bodyText, btnText, tipText, onClick)
		local r = T.Card(c, INNER, 60, { colour = "card", radius = 12, shadow = false })
		local _, h = paragraph(r, 12, headText, HELP_HEAD_PX, "white", "bold", INNER - 140, 14)
		local _, b = paragraph(r, 12, bodyText, HELP_PX, "muted", "regular", INNER - 140, 14)
		local w = RowsMod.pillW(btnText, 112, 30)
		local btn = T.Pill(r, btnText, "dark", w, 30)
		btn:SetPoint("RIGHT", r, "RIGHT", -10, 0)
		btn.fill:SetColor("raised")
		btn:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
		safeScript(btn, "OnClick", onClick)
		T.Tip(btn, btnText, tipText)
		help[prefix .. "Row"], help[prefix .. "Head"], help[prefix .. "Body"] = r, h, b
		help[prefix .. "W"], help[prefix] = w, btn
	end
	helpRow("tip", W.L["Tips"], W.L["A short hint on the Ride tab."], W.L["Show a tip"], W.L["Shows a short Wuber tip again on the Ride tab."], function() Mod.showTip() end)
	helpRow("bug", W.L["Something not working?"], W.L["Make a report to copy. Nothing is sent."], W.L["Report a bug"], W.L["Opens a short report to copy. Other players' names are left out and nothing is sent: you paste it in the comments on Wuber's CurseForge page."], function() Mod.openBug() end)
	helpRow("feedback", W.L["Got an idea?"], W.L["Tell us what would make Wuber better."], W.L["Send feedback"], W.L["Send an idea or feedback from inside the game. The Wuber Helper delivers it."], function() Mod.openFeedback() end)
	help.netNote = select(2, paragraph(c, 0, W.L["/wuber netreport: a network report to copy and share (counts only, no names)"], "caption", "muted", "regular", INNER, PAD))
	Mod.helpLayout(WIN_W)
end

-- (H24-07) Help's page at a pane width w (folded 360, unfolded 720): the cards, their words, the address box and the end
-- rows run from the 16 margin to the 16 margin, the words wrap again to it, and the page height (so the scroll range)
-- follows. Run at the build and by helpWide; the same flow at 360 as the page always had.
function Mod.helpLayout(w)
	if not help.content then return end
	local inner = w - PAD * 2
	local tw, rw = inner - 28, inner - 140
	local c = help.content
	help.layoutW = w
	c:SetWidth(w)
	local y = 6
	help.tops = {}
	for i, card in ipairs(help.cards) do
		help.tops[i] = y
		card:SetWidth(inner)
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		local cy = 12
		if help.heads[i] then cy = placePara(help.heads[i], cy, tw) + 4 end
		cy = placePara(help.bodies[i], cy, tw)
		card:SetHeight(cy + 12)
		y = y + cy + 12 + 8
	end
	local urlCard = help.urlCard
	help.urlY = y
	urlCard:SetWidth(inner)
	urlCard:ClearAllPoints()
	urlCard:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	local uy = placePara(help.urlHead, 12, tw)
	help.urlBox:SetWidth(inner - 16)
	help.urlBox:ClearAllPoints()
	help.urlBox:SetPoint("TOPLEFT", urlCard, "TOPLEFT", 8, -(uy + 6))
	local noteY = placePara(help.urlNote, uy + 6 + 30 + 8, tw)
	urlCard:SetHeight(noteY + 12)
	y = y + noteY + 12 + 8
	y = placePara(help.footer, y + 4, inner) + 16
	local function row(card, head, body, pw)
		local rw = rw - math.max(0, (pw or 112) - 112) -- (k4) a wider pill takes its extra width from the words' room
		card:SetWidth(inner)
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		local by = placePara(head, 12, rw)
		by = placePara(body, by + 2, rw)
		local h = math.max(56, by + 12)
		card:SetHeight(h)
		return h
	end
	local function pillW(btn, w) return math.max(w or 112, btn and btn.GetWidth and tonumber(btn:GetWidth()) or 0) end
	y = y + row(help.tipRow, help.tipHead, help.tipBody, pillW(help.tip, help.tipW)) + 8
	help.tops[#help.cards + 1] = y -- the bug row
	y = y + row(help.bugRow, help.bugHead, help.bugBody, pillW(help.bug, help.bugW)) + 8
	help.tops[#help.cards + 2] = y -- the feedback row
	y = placePara(help.netNote, y + row(help.feedbackRow, help.feedbackHead, help.feedbackBody, pillW(help.feedback, help.feedbackW)) + 12, inner) + 16 -- (netreport's line)
	c:SetHeight(y)
	help.height = y
end

-- Help's "Show a tip": UI.Tips.ShowAgain, else ShowNow (both looked up at run time).
function Mod.showTip()
	local tips = W.Mod("UI.Tips")
	local fn = tips and (tips.ShowAgain or tips.ShowNow)
	if type(fn) ~= "function" then return false end
	local ok, shown, why = pcall(fn)
	if not ok then return false end
	if shown == false then
		-- same wording as /wuber tips (UI.Commands) for the general case
		local say = {
			combat = W.L["No tip now: try again out of combat."],
			ride = W.L["No tip now: try again after your ride."],
			none = W.L["You have seen every tip."],
		}
		W.Print(say[why] or W.L["Tips are on. The next one shows when you open Wuber."])
		return false, why
	end
	return true
end

local function helpScrollMax()
	local clipH = N(help.clip:GetHeight()) or 490
	help.scrollMax = math.max(0, (help.height or 0) - clipH)
	return help.scrollMax
end

function UI.HelpShown() return help.panel ~= nil and help.panel:IsShown() end

-- Opens the page (from "settings", "home" or "status"). Returns true when it shows.
-- Settings' scroll bar holder: hidden while Help covers Settings (its level is above Help's)
-- (decisions N2) The rows go too, once Help has come in (st.underHelp): Help covers the whole window, and a section taller
-- than the list would sit under it cut at the list's edge with no soft edge. They are back the moment Help closes.
function Mod.settingsBar(on)
	local fd = st.clip and st.clip.edgeFade
	if fd and fd.holder then fd.holder:SetShown(on and true or false) end
	st.helpToken = (st.helpToken or 0) + 1
	if on then
		if st.underHelp then
			st.underHelp = nil
			if st.clip and (st.wide == true or st.view == "section" or st.leaving == st.clip) then st.clip:Show() end
		end
	else
		local token = st.helpToken
		W.After(T.MOTION.page + 0.05, function()
			if st.helpToken ~= token or not (st.clip and UI.HelpShown()) then return end
			st.underHelp = true
			st.clip:Hide()
		end)
	end
	-- the search results' own scroll bar and soft edges (Find) sit above Help just the same
	local rs = st.find and st.find.results
	local rf = rs and rs.edgeFade
	if rf and rf.holder then rf.holder:SetShown(on and true or false) end
	local cf = st.creditsBox and st.creditsBox.edgeFade
	if cf and cf.holder then cf.holder:SetShown(on and true or false) end
end

function UI.OpenHelp(from, where)
	if not W.modules["UI.Settings.Pages"] then return false end
	local ui = UI.state
	local winMod = W.Mod and W.Mod("UI.Window"); if ui and not ui.winBuilt and winMod and type(winMod.buildWindow) == "function" then winMod.buildWindow() end
	if not (ui and ui.win) then return false end
	if not help.panel then buildHelp(ui.win) end
	if help.urlBox then help.urlBox:Sync() end
	help.from = from
	help.scroll, help.scrollTarget, help.picked = 0, 0, nil
	help.content:ClearAllPoints()
	help.content:SetPoint("TOPLEFT", help.clip, "TOPLEFT", 0, 0)
	ui.helpOpen = true
	Mod.settingsBar(false) -- Settings' scroll bar would draw over Help (REV-r26-1)
	ui.settingsOpen = true -- the window's other screens and the secure buttons step aside
	local wasShown = ui.win:IsShown() and not ui.closing and true or false
	local wasOpen = help.panel:IsShown() and true or false
	A.StopPage(st.pages)
	if not wasShown and UI.Toggle then UI.Toggle(true) end
	Mod.helpWide(UI.Fold and UI.Fold.IsUnfolded and UI.Fold.IsUnfolded())
	helpScrollMax()
	-- where = "address": scrolled to "Where to get Wuber" (the newer-version note)
	if where == "address" and help.urlY then
		local y = math.max(0, math.min(help.scrollMax or 0, help.urlY - 6))
		help.scroll, help.scrollTarget = y, y
		help.content:ClearAllPoints()
		help.content:SetPoint("TOPLEFT", help.clip, "TOPLEFT", 0, y)
	end
	ui.animUntil = (N(GetTime()) or 0) + 0.3
	if UI.SyncSecure then UI.SyncSecure() end
	W.Fire("PAGE")
	-- (design 2, N) folded, Help is a page pushed in from the right (as Settings is)
	if mayTravel(ui, wasShown) then
		if not wasOpen then panelMove(ui, help.panel, true) else coverTab(true) end
	else
		A.SlideIn(help.panel, 40, 0.24)
		coverTab(true)
	end
	coverSoon(ui)
	UI.Refresh(true)
	return true
end

-- Back to where it was opened from (Settings stays open under it).
function UI.CloseHelp(instant)
	local ui = UI.state
	if not (ui and help.panel) then return end
	local b = UI.Bug
	if type(b) == "table" and type(b.CloseFeedback) == "function" then call(b.CloseFeedback, instant) end
	ui.helpOpen = false
	Mod.settingsBar(true)
	ui.animUntil = (N(GetTime()) or 0) + 0.25
	A.StopPage(st.pages) -- (design 2, N) a move still running ends first (Settings under it is then in its final state)
	ui.settingsOpen = st.panel ~= nil and st.panel:IsShown()
	if not ui.settingsOpen then coverTab(false) end -- (run 1, a) no Settings under Help: the tab shows again
	if instant or not help.panel:IsShown() then
		help.panel:Hide()
	elseif mayTravel(ui, ui.win:IsShown()) then
		panelMove(ui, help.panel, false)
	else
		A.SlideOut(help.panel, 40, 0.18)
	end
	W.Fire("PAGE")
	UI.Refresh(true)
end

-- Scrolls the page by `delta` wheel steps (tests and the mouse wheel).
function UI.ScrollHelp(delta)
	if not help.panel then return end
	help.picked = nil
	helpScrollMax()
	help.scrollTarget = math.max(0, math.min(help.scrollMax or 0, help.scrollTarget - (tonumber(delta) or 0) * 70))
end

---------------------------------------------------------------------------
-- Unfolded: the sections left, the chosen section's rows right. The
-- scroll area moves into the Fold's side pane and shows only that section's range; folded it
-- goes back exactly as it was. Help unfolded: its contents list left, the text right.
---------------------------------------------------------------------------

-- S11 (round 9): the list is a narrow column (navW); the chosen section's rows sit centred in the
-- rest of the 720 (clipX), above the Fold's side pane
local WIDE = { top = 52, navTop = 144, rowH = 44, gap = 4, clipTop = 48, clipBottom = 6,
	navW = 232, clipX = 296 }
local sectionRanges = Mod.sectionRanges

local function showIf(f, on)
	if on then f:Show() else f:Hide() end
end

-- the list on the left: which section shows, the selected one with an accent bar
local function paintNav(list)
	local nav = st.nav
	if not nav then return end
	local shown = {}
	for _, r in ipairs(list) do shown[r.key] = true end
	local y = WIDE.navTop
	for _, b in ipairs(nav.rows) do
		local on = shown[b.key] == true
		showIf(b, on)
		if on then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", st.panel, "TOPLEFT", PAD, -y)
			y = y + WIDE.rowH + WIDE.gap
			local sel = b.key == st.sec and st.view ~= "results"
			showIf(b.bar, sel)
			b.bg:SetColor(sel and "raised" or "card")
			b.label:SetTextColor(T.RGB(sel and "white" or "muted"))
		end
	end
	nav.help:ClearAllPoints()
	nav.help:SetPoint("TOPLEFT", st.panel, "TOPLEFT", PAD, -(y + 8))
	nav.bug:ClearAllPoints()
	nav.bug:SetPoint("TOPLEFT", st.panel, "TOPLEFT", PAD, -(y + 8 + WIDE.rowH + WIDE.gap))
end

-- the chosen section in the side pane: the scroll area's height and range are that section's
function Mod.wideLayout()
	local list = sectionRanges()
	local cur
	for _, r in ipairs(list) do
		if r.key == st.sec then cur = r end
	end
	cur = cur or list[1]
	paintNav(list)
	if not cur then return end
	st.sec = cur.key
	local room = KitMod.BodyH() - WIDE.clipTop - WIDE.clipBottom
	local h = math.max(10, math.min(cur.bottom - cur.top, room))
	st.clip:SetHeight(h)
	local prevMin = st.secMin
	st.scrollMin = cur.top
	st.scrollMax = math.max(cur.top, cur.bottom - h)
	if st.secShown ~= cur.key then
		st.secShown = cur.key
		st.secMin = cur.top
		st.scrollTarget, st.scroll = cur.top, cur.top
		st.content:ClearAllPoints()
		st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
		-- the Alert character link asked for its row a moment ago: the window unfolding must not undo that
		if cur.key == "driving" and st.bellUntil and (N(GetTime()) or 0) <= st.bellUntil then
			local y = (st.frameTop and st.frameTop[st.driveAdv] or st.driveTop or 0) + (st.bellY or 0)
			st.scrollTarget = math.max(st.scrollMin, math.min(st.scrollMax, y - 8))
			st.scroll = st.scrollTarget
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
		end
		st.bellUntil = nil
	elseif prevMin and prevMin ~= cur.top then
		local d = cur.top - prevMin
		st.secMin = cur.top
		st.scrollTarget = math.max(st.scrollMin, math.min(st.scrollMax, (st.scrollTarget or cur.top) + d))
		st.scroll = math.max(st.scrollMin, math.min(st.scrollMax, (st.scroll or cur.top) + d))
		st.content:ClearAllPoints()
		st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
	end
	st.scrollTarget = math.max(st.scrollMin, math.min(st.scrollMax, st.scrollTarget))
	if (st.scroll or 0) < st.scrollMin or (st.scroll or 0) > st.scrollMax then
		st.scroll = math.max(st.scrollMin, math.min(st.scrollMax, st.scroll or st.scrollMin))
		st.content:ClearAllPoints()
		st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
	end
end

-- picks a section (the list's rows, tests)
function Mod.selectSection(key)
	st.sec = S(key) or st.sec
	st.view = "section"
	UI.LayoutSettings()
end

---------------------------------------------------------------------------
-- The views (G1): the home, a search's matches, one section
---------------------------------------------------------------------------

local function secLabel(key)
	for _, sec in ipairs(SECTIONS) do
		if sec[1] == key then return sec[2] end
	end
	return W.L["Settings"]
end

-- what shows for st.view: unfolded there is no home (the list is always there: a section shows)
function Mod.viewLayout()
	local wide = st.wide == true
	local view = st.view or "home"
	if wide and view == "home" then view = "section" end
	showIf(st.clip, (view == "section" or st.leaving == st.clip) and not st.underHelp) -- (decisions N2) not under Help
	FindMod.place(view, wide, WIDE)
	-- (design 2, N) the page on its way out stays shown until its move ends (a refresh must not take it away)
	if st.leaving and st.find and st.leaving == st.find.home then st.leaving:Show() end
	st.title:SetText((not wide and view == "section") and secLabel(st.sec) or W.L["Settings"])
	showIf(st.hint, wide or view == "home")
	Mod.headTitle()
	if wide or view == "section" then return Mod.wideLayout() end
	paintNav(sectionRanges())
end

-- what is typed in the search box (the box, its x, Esc, Clear, tests)
function Mod.search(text)
	local q = tostring(text or "")
	if not q:find("%S") then q = "" end
	st.query = q
	local box = st.find and st.find.box
	if box and box:Text() ~= q then box:SetText(q) end
	if q ~= "" then
		st.view = "results"
	elseif st.view == "results" then
		st.view = "home"
	end
	FindMod.paint(q)
	UI.LayoutSettings()
end

-- one section (a home card, the list, OpenSettings(where)), from its top
-- (design 2, N) quiet: no move (OpenSettings(where) and a search match open the section in place)
function Mod.openSection(key, quiet)
	local fromHome = st.view == "home"
	A.StopPage(st.pages)
	st.sec = S(key) or st.sec
	st.view = "section"
	st.secShown = nil
	UI.LayoutSettings()
	if fromHome and not quiet then sectionMove(true) end
end

-- a match: its section, scrolled to it, with a brief highlight
function Mod.openResult(m)
	if type(m) ~= "table" then return end
	local box = st.find and st.find.box
	if box and box.edit:HasFocus() then pcall(box.edit.ClearFocus, box.edit) end
	if m.adv then
		st.query = ""
		if box and box:Text() ~= "" then box:SetText("") end
		FindMod.paint("")
		if st.wide then
			Mod.openSection("window", true)
			local advCtl = st.controls and st.controls.advanced
			FindMod.flash(advCtl and advCtl.row)
		else
			st.view = "home"
			UI.LayoutSettings()
			if st.find and st.find.home then st.find.home:ScrollTo(0, true) end
			FindMod.flash(st.find and st.find.advQuick)
		end
		return
	end
	Mod.openSection(m.key, true)
	-- (2.3.2, S2) snapped at once, then once more a frame later, when the folded layout has its range
	local snapped
	local function snap()
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, (N(m.y) or 0) - 4))
		st.scroll = st.scrollTarget
		snapped = st.scrollTarget
		st.content:ClearAllPoints()
		st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
	end
	snap()
	if W.After then W.After(0.05, function() if st.view == "section" and st.sec == m.key and (snapped == nil or st.scrollTarget == snapped) then snap() end end) end -- not over a scroll made since
	FindMod.flash(m.rec and m.rec.frame)
end

-- the back arrow: folded, a section goes back to the home (or the matches); else it closes
function Mod.back()
	if not st.wide and st.view == "section" then
		A.StopPage(st.pages)
		st.view = (st.query or "") ~= "" and "results" or "home"
		UI.LayoutSettings()
		if st.view == "home" then sectionMove(false) end -- (design 2, N) the section leaves to the right
	elseif not st.wide and st.view == "results" then
		Mod.search("")
	else
		UI.CloseSettings()
	end
end

local function navRow(parent, key, label, tip, w)
	w = w or INNER
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, WIDE.rowH)
	b:RegisterForClicks("LeftButtonUp")
	b.key = key
	b.bg = T.Rounded(b, "card", 12, "BACKGROUND", 0)
	b.bar = b:CreateTexture(nil, "ARTWORK")
	b.bar:SetColorTexture(T.RGB("accent"))
	b.bar:SetSize(3, WIDE.rowH - 16)
	b.bar:SetPoint("LEFT", b, "LEFT", 6, 0)
	b.label = T.Text(b, "body", "muted", "LEFT", "medium")
	b.label:SetPoint("LEFT", b, "LEFT", 18, 0)
	b.label:SetWidth(w - 36)
	b.label:SetText(label)
	T.Press(b, { fill = b.bg })
	T.Tip(b, label, tip)
	return b
end

-- the left list (made on the first unfold; parented to the panel, hidden while folded)
function Mod.foldBuild(holder)
	if not st.panel then return end
	local nav = CreateFrame("Frame", nil, st.panel)
	nav:SetAllPoints(st.panel)
	nav:Hide()
	nav.rows = {}
	for _, sec in ipairs(SECTIONS) do
		local b = navRow(nav, sec[1], sec[2], sec[3], WIDE.navW - PAD)
		safeScript(b, "OnClick", function(self)
			if (st.query or "") ~= "" then Mod.search("") end
			Mod.selectSection(self.key)
		end)
		nav.rows[#nav.rows + 1] = b
	end
	nav.help = navRow(nav, "help", W.L["Help: finding drivers"], W.L["How Wuber finds drivers: why you might see few or none, and what helps."], WIDE.navW - PAD)
	-- a link, never styled as the chosen section (S11): no accent bar, a ? icon
	nav.help.label:SetTextColor(T.RGB("glow"))
	nav.help.bar:Hide()
	nav.help.mark = T.Text(nav.help, "body", "glow", "RIGHT", "bold")
	nav.help.mark:SetPoint("RIGHT", nav.help, "RIGHT", -14, 0)
	nav.help.mark:SetText("?")
	-- (k4) a longer name stops before the ? and may take a second line; English fits as it is and keeps its width
	do
		local room = WIDE.navW - PAD - 36 - 16
		if (tonumber(T.MeasureText(nav.help.label.wuberText or "", "body", "medium")) or 0) * 1.05 > room then
			nav.help.label:SetWidth(room)
			T.Lines(nav.help.label, 2)
			Try(nav.help.label, "SetWordWrap", true)
			nav.help.label:SetHeight((N(nav.help.label:GetHeight()) or 19) * 2) -- a fixed height is a line limit: room for the two lines
		end
	end
	safeScript(nav.help, "OnClick", function() UI.OpenHelp("settings") end)
	-- the bug report, a link under Help
	nav.bug = navRow(nav, "bug", W.L["Report a bug"], W.L["Opens a short report to copy. Nothing is sent."], WIDE.navW - PAD)
	nav.bug.label:SetTextColor(T.RGB("glow"))
	nav.bug.bar:Hide()
	safeScript(nav.bug, "OnClick", function() Mod.openBug() end)
	st.nav = nav
	st.holder = holder
end

-- folded: the long scroll in the panel, as today; unfolded: the list left, the section right
function Mod.foldLayout(unfolded, holder)
	if not (st.panel and st.nav) then return end
	A.StopPage(st.pages) -- (design 2, N) a fold or unfold ends a page's move first
	st.wide = unfolded and true or false
	local clip = st.clip
	clip:ClearAllPoints()
	local x = 0
	if st.wide then x = WIDE.clipX end
	clip:SetParent(st.panel)
	clip:SetPoint("TOPLEFT", st.panel, "TOPLEFT", x, -WIDE.clipTop)
	clip:SetWidth(WIN_W)
	st.secShown = nil
	if st.wide then st.nav:Show() else st.nav:Hide() end
	UI.LayoutSettings()
	if UI.HelpShown() then Mod.helpWide(st.wide) end
end

-- (E3b-06, H24-07) Help unfolded: no contents list; Help takes the whole unfolded pane and lays itself out again.
function Mod.helpWide(on)
	local p = help.panel
	if not p then return end
	on = on and true or false
	if help.wide == on then return end
	help.wide = on
	local clip = help.clip
	clip:ClearAllPoints()
	clip:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -WIDE.clipTop)
	local w = on and KitMod.WIDE_W or WIN_W
	if on then
		clip:SetSize(w, KitMod.BodyH() - WIDE.clipTop - WIDE.clipBottom)
	else
		clip:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, WIDE.clipBottom)
	end
	-- (H24-07) the title's lines (language rounds), the whole pane: the page, its cards and words, the title's room, the scroll range
	Mod.helpTitle(w, WIDE) Mod.helpLayout(w)
	help.scrollTarget = math.max(0, math.min(help.scrollMax or 0, help.scrollTarget or 0))
	helpScrollMax()
	help.scrollTarget = math.min(help.scrollTarget, help.scrollMax)
	if help.scroll > help.scrollMax then help.scroll = help.scrollMax end
	help.content:ClearAllPoints()
	help.content:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, help.scroll)
end

-- Whether OpenMap is loaded (its API table is there).
function UI.HasOpenMap() return type(OpenMapAPI) == "table" end

W.Listen("RESIZE", function()
	if st.panel then UI.LayoutSettings() end
	if not (help.panel and help.clip) then return end
	if help.wide then help.clip:SetHeight(KitMod.BodyH() - (help.clipTop or WIDE.clipTop) - WIDE.clipBottom) end
	helpScrollMax()
	help.scrollTarget = math.max(0, math.min(help.scrollMax or 0, help.scrollTarget or 0))
	if (help.scroll or 0) > (help.scrollMax or 0) then
		help.scroll = help.scrollMax or 0; help.content:ClearAllPoints(); help.content:SetPoint("TOPLEFT", help.clip, "TOPLEFT", 0, help.scroll)
	end
end)
