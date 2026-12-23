-- Module: UI.Settings.Panel
-- Purpose: The shell of Settings and of Help: the pages that slide over the window, their heads and scrolls, which section shows, how
--   they open and close; and the Help page itself ("How Wuber finds drivers").
-- Options page: at login one plain frame "WuberOptionsPage" (a line and an "Open Wuber settings" button) goes into the
--   game's Options > AddOns list (Settings.RegisterCanvasLayoutCategory, else InterfaceOptions_AddCategory, else nothing).
--   The button opens Wuber's own settings beside the game's window; it never closes or hooks the game's window, and in
--   combat it only says so. Mod.optionsFrame() returns the page (nil when the client has no such list).
-- API: UI.LayoutSettings, UI.UpdateSettings, UI.BuildSettings, UI.OpenSettings, UI.CloseSettings,
--   UI.SettingsShown, UI.HelpShown, UI.OpenHelp, UI.CloseHelp,
--   UI.ScrollHelp, UI.HasOpenMap, UI.HELP_TITLE, UI.HELP, UI.HELP_FOOTER (the text of the Help page)
-- Internals: SECTIONS, SectionShows, sectionRanges, Data ("help"), Acts (every click of the shell), wideLayout, foldBuild, foldLayout,
--   helpWide, helpLayout, viewLayout, search, openSection, openResult, back, selectSection, sectionMove, pagesOf, mayTravel, coverTab,
--   pushedShown, coverSoon, panelMove, syncGlassBackdrop, helpTitle, linesFor, placePara, paragraph, creditsInfo, creditsText,
--   layoutCredits, optionsFrame (many also under their old names on UI.Settings.Pages, below);
--   sets UI.Settings.Rows.syncStarterNote (the notes under the starter list's row and the check's row)
-- One page at a time (3.0.0): on the glass nothing lies under a page that would show through it. Folded, Settings and Help come in from
--   the right in place of the tab (or Help in place of Settings) and what was there comes back from the left (A.Push, A.PopPage, single);
--   a section takes the place of the Settings home the same way. The 2.9 handset (a /reload straight after an update) has a painted
--   wall behind each page: there the page travels over the tab, which dims. All of it inside st.pages, a frame the size of the window
--   that cuts them off. In combat the swap is at once (opts.secure). Unfolded, or when the call itself opens the window, a page
--   slides in a little. A move ends first on a fold, a close, a new open.
-- st.open: Settings is open, also while Help stands in its place (its panel is hidden then).
-- Unfolded: the search box and the list of sections on the left (UI.Settings.Find), the chosen section's name and rows on the right
--   (the scroll area shows only that section's range); a search shows its matches there instead. Help takes the whole pane.
-- Folded (round 9, G1): a Settings home (the search box and a row per section, each with what
--   it is set to); a tap opens just that section, with the back arrow to the home. st.view is
--   "home" | "results" | "section"; st.query what is typed. UI.OpenSettings(where): where = a
--   section key ("riding", "driving", "map", "sound", "window"; "drive" and "bell" = Driving)
--   opens that section, else the home.
-- Uses: UI.Settings.Rows, UI.Settings.Find, UI.Settings.Pages, UI.Kit
-- Later: UI.Tips (ShowAgain, else ShowNow: Help's "Show a tip" row), UI.Fold (Register, IsUnfolded: the unfolded layout),
--   UI.Bug (UI.Bug.Open: the "Report a bug" rows), UI.Settings.ThemePicker (the page This window; loads before, named here because a
--   file list from before 2.9.0 has no such file until the game restarts: Settings then opens without that page)
-- Events: listens Listen SETTINGS (advanced, glass, theme), THEME, RESIZE, OnLogin (the options page); fires SETTINGS, PAGE (open, close, help)
-- Standalone: no
-- Test: tests/ui/settings/panel_test.lua
-- From: UI_Settings.lua 583-1259 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Settings.Panel", { "UI.Settings.Rows", "UI.Settings.Find", "UI.Settings.Pages", "UI.Kit" })
local PagesMod = W.Mod("UI.Settings.Pages")
local RowsMod = W.Mod("UI.Settings.Rows")
local LookMod = W.modules["UI.Settings.ThemePicker"] and W.Mod("UI.Settings.ThemePicker") or {} -- (none after a /reload with a file list from before 2.9.0)
local FindMod = W.Mod("UI.Settings.Find")
local KitMod = W.Mod("UI.Kit")
local INNER = RowsMod.INNER
local N = RowsMod.N
local PAD = RowsMod.PAD
local S = RowsMod.S
local TOP_H = RowsMod.TOP_H
local WIN_W = RowsMod.WIN_W
local btn = PagesMod.btn
local call = RowsMod.call
local db = RowsMod.db
local dopts = PagesMod.dopts
local isWarlock = RowsMod.isWarlock
local badgeMotion = PagesMod.badgeMotion
local safeScript = RowsMod.safeScript
local st = RowsMod.st
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI
-- WIDE: the unfolded page: a list navW wide (its own margin at the left included), the rows' pane right of it
local WIDE = { clipTop = 48, clipBottom = 6, navW = 232, paneX = 232, paneW = KitMod.WIDE_W - 232 }
local GUARD = 0.4 -- how long what slid in under the mouse takes no click
local HELP_X = 14 -- a card's words start this far in, and end this far before its right edge
local help = { scroll = 0, scrollTarget = 0 }
st.help = help

local function cjk() return W.Locale and W.Locale.Code and (W.Locale.Code() == "zhCN" or W.Locale.Code() == "zhTW") or false end
local function showIf(f, on)
	if on then f:Show() else f:Hide() end
end
local function windowPage(makePage) if LookMod.buildWindowPage then LookMod.buildWindowPage(makePage) end end
-- the window is glass: no page has a wall of its own (else: the painted 2.9 handset)
local function onGlass()
	local phone = KitMod.ui.phone
	return phone ~= nil and phone.glass ~= nil
end

---------------------------------------------------------------------------
-- A page's scroll: s is st (Settings; its range is one section's) or help
---------------------------------------------------------------------------
local function inRange(s, y)
	local lo = s.scrollMin or 0
	return math.max(lo, math.min(math.max(lo, s.scrollMax or 0), y))
end
-- (not T.PlaceOnce: the sections' files move the content too)
local function place(s)
	s.content:ClearAllPoints()
	s.content:SetPoint("TOPLEFT", s.clip, "TOPLEFT", 0, s.scroll)
end
-- glides to y; now: is there at once
local function scrollTo(s, y, now)
	s.scrollTarget = inRange(s, y)
	if now then s.scroll = s.scrollTarget place(s) end
end
-- the range or the page changed by d: what is seen stays in view, inside the range
local function scrollKeep(s, d)
	s.scrollTarget = inRange(s, (s.scrollTarget or 0) + (d or 0))
	s.scroll = inRange(s, (s.scroll or 0) + (d or 0))
	place(s)
end
local function scrolls(clip, content, s)
	s.clip, s.content = clip, content
	Try(clip, "SetClipsChildren", true)
	clip:EnableMouseWheel(true)
	safeScript(clip, "OnMouseWheel", function(_, delta) scrollTo(s, s.scrollTarget - (tonumber(delta) or 0) * 70) end)
	T.EdgeFade(clip, { content = content, source = function()
		local lo = s.scrollMin or 0
		return (s.scroll or 0) - lo, (s.scrollMax or 0) - lo
	end })
	safeScript(clip, "OnUpdate", function(_, elapsed)
		if s.scroll == s.scrollTarget then return end
		local y = s.scroll + (s.scrollTarget - s.scroll) * math.min(1, (elapsed or 0) * 14)
		if math.abs(y - s.scrollTarget) < 0.5 then y = s.scrollTarget end
		s.scroll = y
		place(s)
	end)
end

---------------------------------------------------------------------------
-- The pages frame and its moves
---------------------------------------------------------------------------

-- (design 2, N) Settings and Help live in one frame the size of the window that cuts its children off (a page on its way in from the
-- right is never drawn outside the window). st.under is an empty stand-in for "the tab underneath" on the painted handset: A.Push dims
-- it (the black cover) and hides IT at the end, so the real tab is never hidden or moved there.
function Mod.pagesOf(win)
	local c = st.pages
	if not c then
		c = CreateFrame("Frame", nil, win)
		c:SetAllPoints(win)
		c:SetFrameLevel((tonumber(win:GetFrameLevel()) or 1) + 3)
		Try(c, "SetClipsChildren", true)
		c.noEdgeFade = W.L["the pages' frame, not a list"]
		st.pages = c
		if onGlass() then -- (as the tabs' rooms in UI.Window: no black fill behind a page that slides, the glass is what lies there)
			c.wuberPageBacking = c:CreateTexture(nil, "BACKGROUND")
			c.wuberPageBacking:Hide()
			c.wuberPageBacking.Show = function() end
		end
		local u = CreateFrame("Frame", nil, c)
		u:SetAllPoints(c)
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

-- (the painted handset) a living theme's backdrop on the page steps aside while the tab under it is hidden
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

-- (run 1, a) the open tab's own page is hidden while Settings or Help is there (Window.lua UI.CoverTab): its frames could draw over it
-- (screenshot 164940: Trips over the Settings rows), and on the glass it would show through
function Mod.coverTab(on)
	if type(UI.CoverTab) == "function" then W.Safe("cover tab", UI.CoverTab, on) end
	Mod.syncGlassBackdrop()
end
function Mod.pushedShown() return (st.panel ~= nil and st.panel:IsShown()) or UI.HelpShown() end
-- covered once the page has arrived; a timer as well, for a move that never finished
function Mod.coverSoon(ui)
	if W.After then W.After(T.MOTION.page + 0.1, function() if ui.settingsOpen and Mod.pushedShown() then Mod.coverTab(true) end end) end
end

-- what stands in the page's place when it goes: Settings under Help, or nothing of ours (the tab)
local function below(panel) return panel ~= st.panel and st.open and st.panel or nil end
-- on the painted handset the page travels over what is there, and Settings goes once Help lies over it
local function coverBelow(under)
	if W.After then W.After(T.MOTION.page + 0.05, function() if st.open and UI.HelpShown() then under:Hide() end end) end
end

-- Folded: the page comes in from the right (push) or goes. secure: the tab may hold a secure overlay, so in combat the swap is at once;
-- the overlays are laid again when the move ends.
function Mod.panelMove(ui, panel, push)
	local under, glass = below(panel), onGlass()
	local opts = { clip = st.pages, width = WIN_W, secure = true, single = glass or nil, onDone = function()
		if push and ui.settingsOpen and panel:IsShown() then Mod.coverTab(true) end
		if not UI.ReleaseSlots("settings") and UI.SyncSecure then UI.SyncSecure() end
	end }
	UI.HoldSlots("settings", T.MOTION.page + 0.02)
	if push then
		if glass then Mod.coverTab(true) elseif under then coverBelow(under) end
		return A.Push(panel, glass and under or not glass and st.under or nil, opts)
	end
	if not glass and under then under:Show() end
	-- (the tab's room, not its body: a page of the tab's own may be what comes back)
	return A.PopPage(panel, glass and (under or UI.GetTab(ui.tab):GetParent()) or st.under, opts)
end

-- a page of ours comes; travels: folded, over a window that was open already
local function arrive(ui, panel, travels, there)
	if travels then
		if there then Mod.coverTab(true) else Mod.panelMove(ui, panel, true) end
	else
		local under = below(panel)
		if under and onGlass() then under:Hide() elseif under then coverBelow(under) end
		A.SlideIn(panel, 40, 0.24)
		Mod.coverTab(true)
	end
	Mod.coverSoon(ui)
end
-- and goes; at once: nothing moves
local function leave(ui, panel, atOnce)
	local under = below(panel)
	if atOnce or not panel:IsShown() then
		panel:Hide()
		if under then under:Show() end
	elseif Mod.mayTravel(ui, ui.win:IsShown()) then
		Mod.panelMove(ui, panel, false)
	elseif onGlass() then -- (two pages would show through each other while one fades)
		panel:Hide()
		if under then A.SlideIn(under, -24, 0.2) end
	else
		if under then under:Show() end
		A.SlideOut(panel, 40, 0.18)
	end
end

-- (design 2, N) folded, a section comes in from the right in place of the Settings home; on the way back
-- (Mod.back) the home comes in from the left in place of the section. Only one of the two is on screen (opts.single).
function Mod.sectionMove(push)
	local home = st.find and st.find.home
	local ui = UI.state
	if st.wide or not (home and st.clip and st.pages and ui and ui.win and st.panel:IsVisible()) then return end
	local opts = { clip = st.pages, width = WIN_W, secure = true, single = true, onDone = function() UI.LayoutSettings() end }
	if push then A.Push(st.clip, home, opts) else A.PopPage(st.clip, home, opts) end
end

-- What slid in under the mouse by a click takes no click for a moment: the second half of a double click would press whatever row came
-- to lie there. An invisible frame over the rows; the head and the wide list stay free, the wheel goes through.
local function guard()
	local g = st.guard
	if not g then
		g = CreateFrame("Frame", nil, st.panel)
		g:SetFrameLevel((N(st.panel:GetFrameLevel()) or 0) + 100)
		g:EnableMouse(true)
		g.wuberNoTip = true
		st.guard = g
	end
	g:ClearAllPoints()
	g:SetPoint("TOPLEFT", st.panel, "TOPLEFT", st.wide and WIDE.paneX or 0, -WIDE.clipTop)
	g:SetPoint("BOTTOMRIGHT", st.panel, "BOTTOMRIGHT", 0, 0)
	g:Show()
	local mine = {}
	st.guardFor = mine
	W.After(GUARD, function() if st.guardFor == mine then g:Hide() end end)
end

---------------------------------------------------------------------------
-- Paragraphs that show every line, the Options page, Help's words, the credits
---------------------------------------------------------------------------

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
	Try(fs, "SetNonSpaceWrap", cjk()) -- (text fit) Chinese has no spaces: the game may wrap between its characters, as T.Para does
	Try(fs, "SetJustifyV", "TOP")
	fs:SetText(text)
	local e = { fs = fs, parent = parent, x = x, text = text, pxName = px }
	help.texts[#help.texts + 1] = e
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
-- the credits under the footer's line: a head, how many drivers, and the names in a small list of their own that scrolls -> their height
function Mod.layoutCredits()
	local info = Mod.creditsInfo()
	if info and not st.creditsBox then
		st.creditsHead = T.Text(st.winFoot, "caption", "glow", "CENTER", "regular")
		st.creditsHead:SetWidth(INNER)
		st.creditsCount = T.Text(st.winFoot, "caption", "teal", "CENTER", "bold")
		st.creditsCount:SetWidth(INNER)
		st.creditsBox = T.Scroll(st.winFoot, { colour = "panel", size = 14, lift = 8 })
		st.credits = T.Text(st.creditsBox.content, "caption", "muted", "CENTER", "regular")
		st.credits:SetWidth(INNER - 8)
		Try(st.credits, "SetWordWrap", true)
		st.credits:SetPoint("TOP", st.creditsBox.content, "TOP", 0, -2)
	end
	if not st.creditsBox then return 0 end
	for _, part in ipairs({ st.creditsHead, st.creditsCount, st.creditsBox, st.credits }) do showIf(part, info) end
	if not info then return 0 end
	local y, over = 0, st.about
	local function height(fs, least) return math.max(N(Try(fs, "GetStringHeight")) or 0, least) end
	local function under(part, gap, h)
		T.PlaceOnce(part, "TOP", over, "BOTTOM", 0, -gap)
		over, y = part, y + gap + h
	end
	st.creditsHead:SetText(info.head)
	under(st.creditsHead, 10, height(st.creditsHead, 14))
	showIf(st.creditsCount, info.count)
	if info.count then
		st.creditsCount:SetText(info.count)
		under(st.creditsCount, 4, height(st.creditsCount, 14))
	end
	st.credits:SetText(info.body)
	local lines = math.max(N(T.ParaLines(info.body, "caption", "regular", INNER - 8)) or 0, 1 + select(2, info.body:gsub("\n", "")))
	local contentH = height(st.credits, 14 * lines) + 6
	local boxH = math.min(88, math.max(24, contentH))
	st.creditsBox:SetSize(INNER, boxH)
	st.creditsBox:SetContentHeight(contentH)
	Try(st.creditsBox, "EnableMouseWheel", contentH > boxH)
	under(st.creditsBox, 6, boxH)
	return y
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
	local d = Mod.Data("starter")
	st.notes = st.notes or {}
	local changed1, starterBelow = setRowNote(st.controls and st.controls["starter"], "starterNoteText", d.starter)
	local changed2, checkBelow = setRowNote(st.controls and st.controls["check"], "checkNoteText", d.check)
	st.notes.helperList = d.list and starterBelow or nil
	st.notes.helperOutdated = d.outdated and (d.onStarter and starterBelow or checkBelow) or nil
	return changed1 or changed2
end
RowsMod.syncStarterNote = syncStarterNote

-- the old names (these stood in UI.Settings.Pages, which loads before this file)
for _, name in ipairs({ "helpTitle", "pagesOf", "mayTravel", "syncGlassBackdrop", "coverTab", "pushedShown", "coverSoon", "panelMove", "sectionMove", "linesFor",
	"optionsFrame", "placePara", "paragraph", "creditsInfo", "creditsText", "layoutCredits", "SECTIONS", "sectionRanges" }) do PagesMod[name] = Mod[name] end

-- [data]
local function role() return type(W.Drive) == "table" and type(W.Drive.Role) == "function" and call(W.Drive.Role) or nil end
-- Driving shows for a Warlock, for any class that runs a service or helps in a crew, and (HUNT-23) for anyone who came from the Drive
-- tab's cog. The other sections always show.
function Mod.SectionShows(key)
	if key ~= "driving" or isWarlock() or st.showDriving then return true end
	local r = role()
	return r == "helper" or r == "driver"
end

-- the notes under two rows: the Wuber Helper's list of names (under "List me in Wuber's starter list"), and that the Helper is out of
-- date (there too; under "Check my game" for who does not see that row)
local function starterNotes()
	local out, hl = {}, type(W.HelperListInfo) == "function" and call(W.HelperListInfo) or nil
	if type(hl) == "table" and hl.count then
		local checked = type(hl.checked) == "number" and hl.checked > 0
		local hhmm = type(date) == "function" and date("%H:%M", checked and hl.checked or hl.made) or "00:00"
		out.list = checked
			and W.Lf("Wuber list: %d names from the Wuber Helper, checked %s. Type /reload to load a newer one.", hl.count, hhmm)
			or W.Lf("Wuber list: %d names from the Wuber Helper, loaded %s. Type /reload to load a newer one.", hl.count, hhmm)
	end
	out.outdated = type(W.HelperOutdated) == "function" and call(W.HelperOutdated) == true and W.L["Your Wuber Helper is out of date: wuber.io/helper"] or nil
	out.onStarter = Mod.isAdvanced() and Mod.SectionShows("driving")
	local both = out.onStarter and out.outdated
	out.starter = out.list and both and (out.list .. "\n" .. both) or out.list or both or nil
	out.check = not out.onStarter and out.outdated or nil
	return out
end

function Mod.address() return S(W.UPDATE_URL) or "" end
function Mod.playerKey() return W.myKey end
function Mod.isAdvanced() return type(W.Advanced) == "function" and W.Advanced() == true end

-- Mod.Data("help")    -> { title, lines = the page's sentences (the first one large), address = { title, boxTip, note, url }, rows = { { id, title, sub,
--   label, buttonTip, act } ... }, footer, note }
-- Mod.Data("starter") -> { starter, check = the words under those two rows, or nil; list, outdated, onStarter = what they are made of }
function Mod.Data(arg)
	if arg == "starter" then return starterNotes() end
	local out = { title = UI.HELP_TITLE, lines = {}, footer = UI.HELP_FOOTER,
		note = W.L["/wuber netreport: a network report to copy and share (counts only, no names)"],
		-- the note that says a newer Wuber is out opens Help here: say how to turn it off (the typed command)
		address = { title = W.L["Where to get Wuber"], url = Mod.address(),
			boxTip = W.L["Click the box, then press Ctrl+C to copy the address."],
			note = W.L["To stop the note that says a newer Wuber is out, type /wuber updates off."] } }
	for i, one in ipairs(UI.HELP) do out.lines[i] = one.text end
	out.rows = {
		{ id = "tip", act = "tip", title = W.L["Tips"], sub = W.L["A short hint on the Ride tab."], label = W.L["Show a tip"],
			buttonTip = W.L["Shows a short Wuber tip again on the Ride tab."] },
		{ id = "bug", act = "bug", title = W.L["Something not working?"], sub = W.L["Make a report to copy. Nothing is sent."], label = W.L["Report a bug"],
			buttonTip = W.L["Opens a short report to copy. Other players' names are left out and nothing is sent: you paste it in the comments on Wuber's CurseForge page."] },
		{ id = "feedback", act = "feedback", title = W.L["Got an idea?"], sub = W.L["Tell us what would make Wuber better."], label = W.L["Send feedback"],
			buttonTip = W.L["Send an idea or feedback from inside the game. The Wuber Helper delivers it."] },
	}
	return out
end

-- [acts]
-- every click of the shell (the home, the list, the matches, the heads, Help). What a click puts under the mouse is guarded.
Mod.Acts = {
	open = function(key) Mod.openSection(key) guard() return true end,
	-- a section of the wide list
	pick = function(key)
		if (st.query or "") ~= "" then Mod.search("") end
		Mod.selectSection(key)
		return true
	end,
	result = function(m) Mod.openResult(m) guard() return true end,
	search = function(text) Mod.search(text) return true end,
	searchAway = function() Mod.search("") guard() return true end,
	back = function() Mod.back() return true end,
	help = function() return UI.OpenHelp("settings") end,
	helpBack = function() UI.CloseHelp() return true end,
	tip = function() return Mod.showTip() end,
	bug = function() Mod.openBug() return true end,
	feedback = function() Mod.openFeedback() return true end,
}

-- [draw]
---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------

-- a page over the window's tab: from the top of the screen down to the tab bar; its back chevron on the line of the window's x
local function newPage(win, lift, tip, act)
	local p = CreateFrame("Frame", nil, Mod.pagesOf(win))
	p:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
	p:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, UI.TABBAR_H or TOP_H)
	p:SetFrameLevel(win:GetFrameLevel() + lift)
	p:EnableMouse(true)
	if not onGlass() then -- the painted handset's wall, cut in nine: it grows with the window
		local v = (1 - TOP_H / KitMod.WIN_H) * (840 / 1024)
		p.bg = T.Tex(p, "winbg", "BACKGROUND")
		p.bg:SetAllPoints(p)
		p.bg:SetTexCoord(0, 504 / 512, 0, v)
		p.slices = KitMod.threeSlice(p.bg, p, T.MEDIA .. "winbg", "BACKGROUND", 0, 504 / 512, 0, v, 0, 0, KitMod.BODY_H)
	end
	p:Hide()
	local back = T.RoundButton(p, "back", 32, "card")
	back:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -12)
	safeScript(back, "OnClick", function() UI.Act(Mod, act) end)
	T.Tip(back, W.L["Back"], tip)
	if UI.HeadPush then
		UI.HeadPush(p)
		p:HookScript("OnShow", function() pcall(UI.HeadPush) end)
		p:HookScript("OnHide", function() pcall(UI.HeadPush) end)
	end
	return p, back
end

-- (E3b-05 / D3-10) "Settings" stands large on the page under the header, the hint under it. A folded section has its name in the
-- header beside the back arrow; unfolded the section's name is over its rows (st.paneTitle).
function Mod.headTitle()
	local sub = not st.wide and st.view == "section"
	T.SetFont(st.title, sub and "heading" or "display", "bold")
	if sub then T.PlaceOnce(st.title, "LEFT", st.back, "RIGHT", 12, 0) else T.PlaceOnce(st.title, "TOPLEFT", st.making or st.panel, "TOPLEFT", PAD, -48) end
end

-- (3.0.0) Settings is made in parts, one page a part: all of it in one go was by far the longest run of the window's first open. The
-- window makes it ready one part a frame (UI.BuildSettings(win, true)); who wants it sooner gets the parts still missing at once.
-- st.panel, by which everyone knows that Settings is there, is set as the last part begins; until then it is st.making.
local making -- { i = the part begun last, makePage = } while it is being made
local function makeHead(win)
	st.controls, st.fields, st.sliders, st.chain, st.frameTop = {}, {}, {}, {}, {}
	st.creditsHead, st.creditsCount, st.creditsBox, st.credits, st.creditsFor = nil, nil, nil, nil, nil
	st.lastBadge, st.lastReduce, st.guard, st.paneFit = nil, nil, nil, nil
	local p, back = newPage(win, 40, function()
		if not st.wide and st.view ~= "home" then return W.L["Back to Settings: every section and the search."] end
		return W.L["Close Settings. Changes are saved as you make them."]
	end, "back")
	st.making, st.back = p, back
	st.builtKey = Mod.playerKey() -- (the name the name-based rows were built for: founder crown, Pioneer switch)
	st.title = T.Text(p, "display", "white", "LEFT", "bold")
	st.title:SetText(W.L["Settings"])
	st.hint = T.Text(p, "caption", "muted", "LEFT", "regular")
	st.hint:SetPoint("TOPLEFT", st.title, "BOTTOMLEFT", 0, -4)
	st.hint:SetText(W.L["Hover over anything for help"])
	st.paneTitle = T.Text(p, "heading", "white", "LEFT", "bold")
	st.paneTitle:SetPoint("LEFT", p, "TOPLEFT", WIDE.paneX + PAD + 4, -28)
	st.paneTitle:SetPoint("RIGHT", p, "TOPRIGHT", -((UI.HeadRoom and N(UI.HeadRoom("most")) or 152) + 8), -28)
	st.paneTitle:Hide()
	Mod.headTitle()
	-- the rows' scroll: one section's range at a time (folded and unfolded), soft edges (S6). One level for good, made before its
	-- rows: above the Fold's side pane (empty for Settings); never changed after, so rows that set their own levels stay on top
	local clip = CreateFrame("Frame", nil, p)
	clip:SetFrameLevel((N(p:GetFrameLevel()) or 0) + 10)
	clip:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -WIDE.clipTop)
	clip:SetSize(WIN_W, KitMod.BodyH() - WIDE.clipTop - WIDE.clipBottom)
	local c = CreateFrame("Frame", nil, clip)
	c:SetSize(WIN_W, 900)
	c:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0)
	scrolls(clip, c, st)
	function making.makePage(page, adv)
		local f = CreateFrame("Frame", nil, c)
		f:SetSize(WIN_W, 10)
		f.page, f.adv = page, adv and true or false
		st.chain[#st.chain + 1] = f
		return f
	end
end
local function makeLast()
	st.panel, st.making = st.making, nil
	FindMod.build(st.panel)
	st.helpRow = st.find.help
	syncStarterNote()
	UI.LayoutSettings()
	-- the unfolded layout: registered with the window, built on the first unfold
	local F = UI.Fold
	if type(F) == "table" and type(F.Register) == "function" then
		F.Register("settings", { build = Mod.foldBuild, layout = Mod.foldLayout })
	end
end
-- the pages stand in this order, each made by its section's own file
local PARTS = {
	makeHead,
	function() RowsMod.buildRidingPage(making.makePage) end,
	function() PagesMod.buildDrivingPage(making.makePage) end,
	function() RowsMod.buildMapPage(making.makePage) RowsMod.buildSoundPage(making.makePage) end,
	function() windowPage(making.makePage) end, -- (a file list from before 2.9.0 has no ThemePicker.lua until the game restarts)
	function() RowsMod.buildCheckPage(making.makePage) RowsMod.buildAboutPage(making.makePage) end,
	makeLast,
}
local function buildPart(win)
	making = making or { i = 0 }
	local i = making.i + 1
	making.i = i -- (a part that fails is not tried again: the others still come)
	local ok, err = pcall(PARTS[i], win)
	if i == #PARTS then making = nil end
	if not ok then error(err, 0) end
end
local function build(win)
	repeat buildPart(win) until not making
end

-- Places the sections' pages one under the other (Driving only for who drives; Advanced pages only in Advanced; the check's results grow
-- the window section), each in the middle of the pane.
function UI.LayoutSettings()
	if not st.panel then return end
	local driving, adv = Mod.SectionShows("driving"), Mod.isAdvanced()
	if st.winChk then
		local wy = st.winBase or 0
		-- (the results stand close to the footer's line: a long card and that line fit the view together, UI.Settings.Rows viewCheck)
		local res = st.results and st.results:IsShown() and (N(st.results:GetHeight()) or 60)
		st.winChk.baseH = wy + (res and res + 4 or 6)
	end
	if st.winFoot and Mod.creditsChanged() then
		T.PlaceOnce(st.about, "TOP", st.winFoot, "TOP", 0, -8)
		st.winFoot.baseH = Mod.layoutCredits() + 60
	end

	-- (#295) a page of rows placed by hand is as tall as its lowest card really stands: a note that wraps at a big Wuber size makes a
	-- card taller than the y its builder counted, and the page under it lay 3 px inside it
	for _, pg in ipairs({ st.drive, st.driveAdv, st.winSec }) do
		local need = 0
		for _, g in ipairs(st.groups or {}) do
			if g.topY and g:GetParent() == pg then need = math.max(need, g.topY + (N(g:GetHeight()) or 0)) end
		end
		if need > 0 and (need + 6 > (N(pg.baseH) or 0) or pg ~= st.driveAdv) then pg.baseH = need + 6 end
	end

	local top, paneW = 0, st.wide and WIDE.paneW or WIN_W
	st.frameTop = {}
	for _, fr in ipairs(st.chain or {}) do
		st.frameTop[fr] = top
		if (fr.page ~= "driving" or driving) and (not fr.adv or adv or (st.showWorth and fr == st.ridingAdv)) then
			local h = N(fr.baseH) or 0
			fr:SetHeight(h)
			T.PlaceOnce(fr, "TOPLEFT", st.content, "TOPLEFT", math.floor((paneW - (N(fr:GetWidth()) or WIN_W)) / 2), -top)
			fr:Show()
			top = top + h
		else
			fr:Hide()
		end
	end
	st.driveTop = st.frameTop[st.drive] or 0
	st.restTop = st.frameTop[st.winChk] or 0
	st.content:SetSize(paneW, top)
	st.contentH = top
	return Mod.viewLayout()
end

---------------------------------------------------------------------------
-- The views (G1): the home, a search's matches, one section
---------------------------------------------------------------------------

-- where a row asked for by name lies: "bell" the alert character, "worth" My time is worth, "eats" Wuber Eats
local function rowPlace(where)
	local top = st.frameTop or {}
	if where == "bell" then return (top[st.driveAdv] or st.driveTop or 0) + (st.bellY or 0) - 8 end
	if where == "worth" then return (top[st.ridingAdv] or 0) + (st.worthY or 0) - 8 end
	return (top[st.riding] or 0) + (st.eatsY or 0) - 8
end

-- the chosen section: the scroll area's height and range are that section's
function Mod.wideLayout()
	local list = Mod.sectionRanges()
	local cur
	for _, r in ipairs(list) do
		if r.key == st.sec then cur = r end
	end
	cur = cur or list[1]
	if not cur then return FindMod.paintList() end
	st.sec = cur.key
	FindMod.paintList()
	local h = math.max(10, math.min(cur.bottom - cur.top, KitMod.BodyH() - WIDE.clipTop - WIDE.clipBottom))
	st.clip:SetHeight(h)
	local was = st.secShown == cur.key and st.scrollMin or nil
	st.scrollMin, st.scrollMax = cur.top, math.max(cur.top, cur.bottom - h)
	if was then return scrollKeep(st, cur.top - was) end
	st.secShown = cur.key
	-- the Alert character link asked for its row a moment ago: the window unfolding must not undo that
	local bell = cur.key == "driving" and st.bellUntil and (N(GetTime()) or 0) <= st.bellUntil
	st.bellUntil = nil
	scrollTo(st, bell and rowPlace("bell") or cur.top, true)
end

-- what shows for st.view: unfolded there is no home (the list is always there: a section shows)
function Mod.viewLayout()
	local wide = st.wide == true
	local view = st.view or "home"
	if wide and view == "home" then view = "section" end
	showIf(st.clip, view == "section")
	FindMod.place(view, wide, WIDE)
	showIf(st.hint, wide or view == "home")
	Mod.headTitle()
	if wide or view == "section" then Mod.wideLayout() else FindMod.paintList() end
	local name = W.L["Settings"]
	for _, sec in ipairs(SECTIONS) do if sec[1] == st.sec then name = sec[2] end end
	st.title:SetText(not wide and view == "section" and name or W.L["Settings"])
	st.paneTitle:SetText(name)
	showIf(st.paneTitle, wide and view == "section")
end

-- picks a section (the list's rows, tests)
function Mod.selectSection(key)
	st.sec = S(key) or st.sec
	st.view = "section"
	UI.LayoutSettings()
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

-- one section (a home row, the list, OpenSettings(where)), from its top
-- (design 2, N) quiet: no move (OpenSettings(where) and a search match open the section in place)
function Mod.openSection(key, quiet)
	local fromHome = st.view == "home"
	A.StopPage(st.pages)
	st.sec = S(key) or st.sec
	st.view = "section"
	st.secShown = nil
	UI.LayoutSettings()
	if fromHome and not quiet then Mod.sectionMove(true) end
end

-- a match: its section, scrolled to it, with a brief highlight
function Mod.openResult(m)
	if type(m) ~= "table" then return end
	local box = st.find and st.find.box
	if box and box.edit:HasFocus() then pcall(box.edit.ClearFocus, box.edit) end
	if m.adv then -- (it needs Advanced mode: to that switch)
		Mod.search("")
		if st.wide then
			Mod.openSection("window", true)
			local ctl = st.controls and st.controls.advanced
			return FindMod.flash(ctl and ctl.row)
		end
		st.view = "home"
		UI.LayoutSettings()
		st.find.home:ScrollTo(0, true)
		return FindMod.flash(st.find.advQuick)
	end
	Mod.openSection(m.key, true)
	-- (2.3.2, S2) snapped at once, then once more a frame later, when the folded layout has its range
	local function snap() scrollTo(st, (N(m.y) or 0) - 4, true) end
	snap()
	local at = st.scrollTarget
	if W.After then W.After(0.05, function() if st.view == "section" and st.sec == m.key and st.scrollTarget == at then snap() end end) end -- not over a scroll made since
	FindMod.flash(m.rec and m.rec.frame)
end

-- the back arrow: folded, a section goes back to the home (or the matches); else it closes
function Mod.back()
	if not st.wide and st.view == "section" then
		A.StopPage(st.pages)
		st.view = (st.query or "") ~= "" and "results" or "home"
		UI.LayoutSettings()
		if st.view == "home" then Mod.sectionMove(false) end -- (design 2, N) the section leaves to the right
	elseif not st.wide and st.view == "results" then
		Mod.search("")
	else
		UI.CloseSettings()
	end
end

-- the wide list (made on the first unfold; parented to the panel, hidden while folded)
function Mod.foldBuild(holder)
	if not st.panel then return end
	FindMod.buildList(st.panel, WIDE.navW - PAD)
	st.holder = holder
end

-- the pages in the pane's width. A section that still has a page placed by hand (WIN_W wide) keeps its other pages that wide too: cards
-- of two widths under each other look broken
local function fitPages(width)
	if st.paneFit == width then return end
	st.paneFit = width
	RowsMod.FitPages(width)
	if width == WIN_W then return end
	local made, byHand = {}, {}
	for _, p in ipairs(st.made or {}) do made[p.frame] = true end
	for _, fr in ipairs(st.chain) do if not made[fr] and fr ~= st.winFoot then byHand[fr.page] = true end end
	for _, p in ipairs(st.made or {}) do if byHand[p.frame.page] then p:Fit(WIN_W) end end
end

-- folded: a section fills the page; unfolded: the list left, the section right
function Mod.foldLayout(unfolded)
	if not (st.panel and st.nav) then return end
	A.StopPage(st.pages) -- (design 2, N) a fold or unfold ends a page's move first
	st.wide = unfolded and true or false
	st.clip:ClearAllPoints()
	st.clip:SetPoint("TOPLEFT", st.panel, "TOPLEFT", st.wide and WIDE.paneX or 0, -WIDE.clipTop)
	st.clip:SetWidth(st.wide and WIDE.paneW or WIN_W)
	fitPages(st.wide and WIDE.paneW or WIN_W)
	st.secShown = nil
	showIf(st.nav, st.wide)
	UI.LayoutSettings()
	if UI.HelpShown() then Mod.helpWide(st.wide) end
end

---------------------------------------------------------------------------
-- "How Wuber finds drivers": a page in plain words (from Settings, Home's empty state and
-- the status bar's signal bars), so a short or empty list never looks like a broken addon.
---------------------------------------------------------------------------

-- the box with the address: a click marks all of it, what is typed goes away again
local function addressBox(parent, d)
	local now = Mod.address
	local box = T.Field(parent, INNER - HELP_X * 2, 32, { max = 120, size = "caption", get = now })
	box:SetText(d.url)
	local edit = box.edit
	edit:SetAutoFocus(false)
	edit:ClearAllPoints()
	edit:SetPoint("TOPLEFT", box, "TOPLEFT", 10, 0)
	edit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -10, 0)
	local function whole(typed)
		local wrong = (S(edit:GetText()) or "") ~= now()
		if wrong then edit:SetText(now()) end
		if wrong or not typed then Try(edit, "HighlightText") end
	end
	Try(edit, "HookScript", "OnEditFocusGained", function() pcall(whole) end)
	Try(edit, "HookScript", "OnMouseUp", function() pcall(whole) end)
	Try(box, "HookScript", "OnMouseUp", function() Try(edit, "SetFocus") pcall(whole) end)
	Try(edit, "HookScript", "OnTextChanged", function(_, userInput) if userInput then pcall(whole, true) end end)
	safeScript(edit, "OnEscapePressed", function(self) Try(self, "ClearFocus") end)
	box:EnableMouse(true)
	T.Tip(box, d.title, d.boxTip)
	T.Tip(edit, d.title, d.boxTip)
	return box
end

local function buildHelp(win)
	local d = Mod.Data("help")
	help.texts, help.cards, help.bodies = {}, {}, {}
	local backTip = W.L["Back to where you were."]
	help.panel, help.back = newPage(win, 60, backTip, "helpBack")
	local p = help.panel
	-- (design 2, C) the title ends before the window's buttons (the fold button and the x): its words go on a second line when they do
	-- not fit beside them; its right end follows the panel's real width (r52 F013: all of the buttons' room, and 8 more)
	help.titleRoom = (UI.HeadRoom and N(UI.HeadRoom("most")) or 152)
	help.title = T.Text(p, "heading", "white", "LEFT", "bold")
	Try(help.title, "SetWordWrap", true)
	local clip = CreateFrame("Frame", nil, p)
	clip:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -WIDE.clipTop)
	clip:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, WIDE.clipBottom)
	local c = CreateFrame("Frame", nil, clip)
	c:SetSize(WIN_W, 900)
	c:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0)
	scrolls(clip, c, help)

	-- the first sentence large on the page, the others in one card with a thin line between them
	help.list = T.Card(c, INNER, 60, { kind = "plain" })
	for i, text in ipairs(d.lines) do
		local f = CreateFrame("Frame", nil, i == 1 and c or help.list)
		f:SetSize(INNER, 60)
		help.cards[i] = f
		help.bodies[i] = select(2, Mod.paragraph(f, 0, text, i == 1 and "heading" or "sub", i == 1 and "white" or "muted", i == 1 and "medium" or "regular", INNER - HELP_X * 2, HELP_X))
		if i > 2 then
			local line = T.Line(f, "hair", nil, "ARTWORK")
			line:SetPoint("TOPLEFT", f, "TOPLEFT", HELP_X, 0)
			line:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
		end
	end
	help.urlCard = T.Card(c, INNER, 60, { kind = "plain" })
	help.urlHead = select(2, Mod.paragraph(help.urlCard, 0, d.address.title, "body", "white", "bold", INNER - HELP_X * 2, HELP_X))
	help.urlBox = addressBox(help.urlCard, d.address)
	help.urlNote = select(2, Mod.paragraph(help.urlCard, 0, d.address.note, "caption", "muted", "regular", INNER - HELP_X * 2, HELP_X))
	help.rows = T.RowGroup(c, INNER)
	for _, it in ipairs(d.rows) do
		local r = help.rows:Row({ title = it.title, sub = it.sub, right = "button", value = it.label, tip = { title = it.label, body = it.buttonTip },
			onClick = function() UI.Act(Mod, it.act) end })
		help[it.id .. "Row"], help[it.id] = r, r.button
	end
	help.footer = select(2, Mod.paragraph(c, 0, d.footer, "caption", "muted", "regular", INNER, PAD))
	help.netNote = select(2, Mod.paragraph(c, 0, d.note, "caption", "muted", "regular", INNER, PAD))
end

-- (H24-07) Help's page at a pane width w (folded 360, unfolded 720): the cards, their words, the address box and the end
-- rows run from the 16 margin to the 16 margin, the words wrap again to it, and the page height (so the scroll range)
-- follows.
function Mod.helpLayout(w)
	if not help.content then return end
	local c, inner = help.content, w - PAD * 2
	local tw = inner - HELP_X * 2
	c:SetWidth(w)
	-- the first sentence
	local first = help.cards[1]
	T.PlaceOnce(first, "TOPLEFT", c, "TOPLEFT", PAD, -16)
	first:SetSize(inner, Mod.placePara(help.bodies[1], 0, tw))
	local y = 16 + first:GetHeight() + 24
	-- the others
	T.PlaceOnce(help.list, "TOPLEFT", c, "TOPLEFT", PAD, -y)
	local ly = 0
	for i = 2, #help.cards do
		local card = help.cards[i]
		T.PlaceOnce(card, "TOPLEFT", help.list, "TOPLEFT", 0, -ly)
		card:SetSize(inner, Mod.placePara(help.bodies[i], 12, tw) + 12)
		ly = ly + card:GetHeight()
	end
	help.list:SetSize(inner, ly)
	y = y + ly + 24
	-- the address
	help.urlY = y
	T.PlaceOnce(help.urlCard, "TOPLEFT", c, "TOPLEFT", PAD, -y)
	local uy = Mod.placePara(help.urlHead, 14, tw) + 8
	help.urlBox:SetWidth(tw)
	T.PlaceOnce(help.urlBox, "TOPLEFT", help.urlCard, "TOPLEFT", HELP_X, -uy)
	uy = Mod.placePara(help.urlNote, uy + 32 + 10, tw) + 14
	help.urlCard:SetSize(inner, uy)
	y = y + uy + 24
	-- a tip, a bug, an idea
	T.PlaceOnce(help.rows, "TOPLEFT", c, "TOPLEFT", PAD, -y)
	y = y + help.rows:Fit(inner) + 24
	y = Mod.placePara(help.footer, y, inner) + 10
	y = Mod.placePara(help.netNote, y, inner) + 16
	c:SetHeight(y)
	help.height = y
end

-- (language rounds) a title that needs more than two lines beside the window's buttons ("Cómo encuentra Wuber a los
-- conductores" was cut at "Cómo encuentra Wu...") takes the lines it needs from the top of the page, and the page starts
-- under it. Two lines or fewer stay centred on the back arrow and the page at WIDE.clipTop.
function Mod.helpTitle(w)
	local title, p = help.title, help.panel
	if not (title and p and help.clip) then return end
	local function stand(lines)
		Try(title, "SetMaxLines", math.max(2, lines))
		title:ClearAllPoints()
		if lines > 2 then title:SetPoint("TOPLEFT", help.back, "TOPRIGHT", 12, 4) else title:SetPoint("LEFT", help.back, "RIGHT", 12, 0) end
		title:SetPoint("RIGHT", p, "TOPRIGHT", -(help.titleRoom + 8), -28)
	end
	-- (2.6.0, text fit F5) counted with the languages' margin (the game draws them wider than the table)
	local room = w - (16 + 32 + 12) - (help.titleRoom + 8)
	local lines = math.min(4, room > 40 and N(T.ParaLines(UI.HELP_TITLE or "", "heading", "bold", room, 1.12)) or 1)
	stand(lines)
	Try(title, "SetNonSpaceWrap", cjk())
	title:SetText(UI.HELP_TITLE)
	-- (text fit) the game's own answer wins: two lines it still cuts (the client's own font, Korean) take the lines it needs
	if lines <= 2 and Try(title, "IsTruncated") == true then
		Try(title, "SetMaxLines", 0)
		lines = math.min(4, math.max(3, N(Try(title, "GetNumLines")) or 3))
		stand(lines)
	end
	-- the page starts under the title's REAL bottom: its lines at their drawn size, never under the game's own height of them (Korean,
	-- Chinese and Russian lines stand taller); from the top 4 above the back arrow, or centred on the arrow 28 down
	local titleH = math.max(T.TextHeight(title, math.max(lines, N(Try(title, "GetNumLines")) or 1)), N(Try(title, "GetStringHeight")) or 0)
	help.titleLines = lines
	help.clipTop = math.max(WIDE.clipTop, math.ceil(lines > 2 and (8 + titleH + 6) or (28 + titleH / 2 + (lines > 1 and 4 or 0))))
	help.clip:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -help.clipTop)
end

local function helpRange()
	help.scrollMax = math.max(0, (help.height or 0) - (N(help.clip:GetHeight()) or 490))
end

-- (E3b-06, H24-07) Help in the pane's width: unfolded it takes the whole of it and lays itself out again.
function Mod.helpWide(on)
	if not help.panel then return end
	on = on and true or false
	if help.wide == on then return end
	help.wide = on
	local w = on and KitMod.WIDE_W or WIN_W
	help.clip:ClearAllPoints()
	Mod.helpTitle(w)
	if on then help.clip:SetSize(w, KitMod.BodyH() - help.clipTop - WIDE.clipBottom) else help.clip:SetPoint("BOTTOMRIGHT", help.panel, "BOTTOMRIGHT", 0, WIDE.clipBottom) end
	Mod.helpLayout(w)
	helpRange()
	scrollKeep(help)
end

-- Scrolls the page by `delta` wheel steps (tests and the mouse wheel).
function UI.ScrollHelp(delta)
	if not help.panel then return end
	helpRange()
	scrollTo(help, help.scrollTarget - (tonumber(delta) or 0) * 70)
end
-- [end]

---------------------------------------------------------------------------
-- What the settings are now, in every row
---------------------------------------------------------------------------

-- the credits are laid out again only when their width or their lists changed
function Mod.creditsChanged()
	local rs, p = type(W.Ruleset) == "function" and call(W.Ruleset) or false, type(W.PIONEERS) == "table" and W.PIONEERS or {}
	local function count(list) return rs and type(list) == "table" and list[rs] and #list[rs] or 0 end
	local now = table.concat({ tostring(p), tostring(rs), count(p.drivers), count(p.riders), N(st.winFoot:GetWidth()) or 0 }, "|")
	if st.creditsFor == now then return false end
	st.creditsFor = now
	return true
end

-- the pages placed by hand, each section's file has its own sync; the pages made from data (RowsMod.syncRiding) read theirs again
local function sync8()
	RowsMod.syncRiding()
	PagesMod.syncDriving()
	if LookMod.syncWidePages then LookMod.syncWidePages() end
	RowsMod.syncUpdates()
end
RowsMod.sync8 = sync8 -- (the old name: it stood in UI.Settings.Rows)

-- the switches of the pages placed by hand: This window's first, then Driving's
local TOGGLE_KEYS = { "advanced", "advertOnline", "starter", "groupFinder", "bgAlerts", "drive.autoInvite", "drive.guildHouse", "drive.wuberHourAuto", "drive.autoReply", "drive.autoPublic", "drive.acceptUnder", "drive.kickAfter", "drive.locked" }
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
	-- This window
	local fxLvl = T.FxLevel()
	if c.fxWindow and c.fxWindow.value ~= fxLvl then c.fxWindow:SetValue(fxLvl, true) end
	if c.scale and not c.scale.pending and LookMod.scaleNow then
		local v = LookMod.scaleNow()
		if math.abs((c.scale.value or 0) - v) > 0.001 then c.scale:Set(v) end
	end
	for _, name in ipairs({ "syncSizes", "syncRealmType", "syncWinHeight" }) do if LookMod[name] then LookMod[name]() end end
	if c.theme and type(c.theme.Paint) == "function" then c.theme.Paint() end
	-- Driving
	syncStarterNote()
	for _, f in ipairs(st.fields or {}) do f:Sync() end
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

-- inParts: one part now and one each frame after it; without it all that is missing now
function UI.BuildSettings(win, inParts)
	if st.panel or not W.modules["UI.Settings.Pages"] then return end -- no Pages.lua yet (a reload after an update): the restart notice covers it
	if not inParts then return build(win) end
	if making then return end -- (on its way)
	local function step()
		W.Safe("settings", buildPart, win)
		if making then W.After(0, function() if making then step() end end) end
	end
	step()
end

---------------------------------------------------------------------------
-- Coming and going
---------------------------------------------------------------------------

-- the window, built when it is not there yet; nil before the login
local function window()
	local ui, winMod = UI.state, W.Mod and W.Mod("UI.Window")
	if ui and not ui.winBuilt and winMod and type(winMod.buildWindow) == "function" then winMod.buildWindow() end
	return ui and ui.winBuilt and ui or nil
end

function UI.SettingsShown() return st.panel ~= nil and st.open == true and (st.panel:IsShown() or UI.HelpShown()) end
function UI.HelpShown() return help.panel ~= nil and help.panel:IsShown() end

function UI.OpenSettings(where)
	local ui = window()
	if not ui then return false end
	if making then build(ui.win) end
	-- built while the game gave no player name ("?"), and the name is known now: build again so the
	-- founder crown tile and the Pioneer switch are there (the old page stays hidden, unused)
	-- (not once the wide page's left list exists: the fold keeps that holder, and a new page would come up without it)
	if st.panel and st.builtKey == "?" and W.myKey and W.myKey ~= "?" and not st.nav then
		st.panel:Hide()
		st.panel, st.nav, st.index = nil, nil, {}
	end
	if not st.panel then build(ui.win) end
	-- Help stands in the place of Settings: close it so the page asked for is the one shown
	if UI.HelpShown() then UI.CloseHelp(true) end
	-- (run 1, a) a window still zooming shut counts as shut: it opens again (else it goes, and Settings with it)
	local wasShown = ui.win:IsShown() and not ui.closing and true or false
	A.StopPage(st.pages) -- (first: a page on its way out is gone then, and comes in again)
	local there = st.open and st.panel:IsShown() and true or false
	st.open = true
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
	if shown then Mod.openSection(key, true) end
	local function toRow()
		if not shown or (where ~= "bell" and where ~= "eats" and where ~= "worth") then return end
		if where == "bell" then st.bellUntil = (N(GetTime()) or 0) + 5 end
		scrollTo(st, rowPlace(where), true)
		if where == "worth" then FindMod.flash(st.worthRow) end
	end
	toRow()
	UI.HoldSlots("settings", 0.3)
	W.Fire("PAGE")
	-- (design 2, N) folded, Settings is a page pushed in from the right; unfolded (the PAGE above unfolds the
	-- window) or with the window just opened it keeps its short slide
	arrive(ui, st.panel, Mod.mayTravel(ui, wasShown), there)
	-- the page layout (wide window) puts the section back to its top: scroll to the row again
	UI.Refresh(true)
	toRow()
	return true
end

function UI.CloseSettings(instant)
	local ui = UI.state
	if ui and UI.HelpShown() then UI.CloseHelp(true) end
	if not (ui and st.panel) then return end
	-- the search box lets go of the keyboard
	local box = st.find and st.find.box
	if box and box.edit:HasFocus() then pcall(box.edit.ClearFocus, box.edit) end
	st.open, ui.settingsOpen = false, false
	if UI.UpdateStatusBar then W.Safe("status bar", UI.UpdateStatusBar) end -- the ride pill takes no click on the ride's own screen
	A.StopPage(st.pages) -- (design 2, N) a move still running ends first
	Mod.coverTab(false) -- (run 1, a) back to the page Settings came from
	if UI.PaintGear then UI.PaintGear(false) end
	UI.HoldSlots("settings", 0.25)
	leave(ui, st.panel, instant)
	W.Fire("PAGE")
	UI.Refresh(true)
end

-- (2.3.2, R3) "Report a bug" (Settings and Help): UI.Bug's window
function Mod.openBug()
	local b = UI.Bug
	if type(b) == "table" and type(b.Open) == "function" then call(b.Open) end
end
function Mod.openFeedback()
	local b = UI.Bug
	if type(b) == "table" and type(b.OpenFeedback) == "function" then call(b.OpenFeedback) end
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

-- Opens the page (from "settings", "home" or "status"). Returns true when it shows.
-- where = "address": scrolled to "Where to get Wuber" (the newer-version note)
function UI.OpenHelp(from, where)
	if not W.modules["UI.Settings.Pages"] then return false end
	local ui = window()
	if not ui then return false end
	if not help.panel then buildHelp(ui.win) end
	help.urlBox:Sync()
	help.from = from
	local wasShown = ui.win:IsShown() and not ui.closing and true or false
	A.StopPage(st.pages)
	local there = ui.helpOpen and help.panel:IsShown() and true or false
	ui.helpOpen, ui.settingsOpen = true, true -- (settingsOpen: the window's other screens and the secure buttons step aside)
	if not wasShown and UI.Toggle then UI.Toggle(true) end
	Mod.helpWide(UI.Fold and UI.Fold.IsUnfolded and UI.Fold.IsUnfolded())
	helpRange()
	scrollTo(help, where == "address" and help.urlY - 6 or 0, true)
	UI.HoldSlots("settings", 0.3)
	W.Fire("PAGE")
	arrive(ui, help.panel, Mod.mayTravel(ui, wasShown), there)
	UI.Refresh(true)
	return true
end

-- Back to where it was opened from (Settings comes back when it was open).
function UI.CloseHelp(instant)
	local ui = UI.state
	if not (ui and help.panel) then return end
	local b = UI.Bug
	if type(b) == "table" and type(b.CloseFeedback) == "function" then call(b.CloseFeedback, instant) end
	ui.helpOpen = false
	A.StopPage(st.pages) -- (design 2, N) a move still running ends first
	ui.settingsOpen = st.open == true
	if not ui.settingsOpen then Mod.coverTab(false) end -- (run 1, a) no Settings under Help: the tab shows again
	UI.HoldSlots("settings", 0.25)
	leave(ui, help.panel, instant)
	W.Fire("PAGE")
	UI.Refresh(true)
end

-- Whether OpenMap is loaded (its API table is there).
function UI.HasOpenMap() return type(OpenMapAPI) == "table" end

W.Listen("RESIZE", function()
	if st.panel then UI.LayoutSettings() end
	if not help.panel then return end
	if help.wide then help.clip:SetHeight(KitMod.BodyH() - help.clipTop - WIDE.clipBottom) end
	helpRange()
	scrollKeep(help)
end)
