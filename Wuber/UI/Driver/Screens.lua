-- Module: UI.Driver.Screens
-- Purpose: Shared kit for the driver's other screens: helpers, UI.drive state, Screen/label/para/Pool
--   builders.
-- API: W.Drive, W.Driver, D.screens, UI.drive
-- Internals: Char, INNER, PAD, Pool, Screen, WIDTH, call, dr, inCombat, money, nameOf, now, opts, para,
--   safeScript, setShown, short, st, toast
-- Uses: UI.Kit
-- Later: UI.Window (UI.Page)
-- Events: (none)
-- Standalone: no
-- Test: tests/ui/driver/screens_test.lua
-- From: UI_Drive.lua 1-163 (Wuber 2.2.1)
--
-- Wuber: the driver's other screens (2.0), shown over the Drive tab's console (Driver.lua):
--   the crew wizard (three steps, clicks only), the Crew screen, the Messages editor (live
--   preview exactly as DR.Text writes it), the Blocked list, the Earnings screen (tiles, a
--   24-hour bar chart, best hours, the 7 x 24 heatmap), the price and place sheet, the row menu,
--   the old summoning addon's retire card, the end-of-shift card, the crew-offer consent card, and the floating mini console under the big
--   button. Plus the driver's toasts (DRIVE_ALERT, DRIVE_BLOCKED, DRIVE_PAID).
-- Everything reads DR.* nil-guarded; nothing is secure; nothing scales text.
--
-- UI.ShowDrive(screen, arg)  "console", "wizard", "crew", "messages", "blocked", "earnings", "sheet"
-- UI.CrewOffer(fromName, service)   the consent card (also on DRIVE_OFFER)
-- UI.DriveSlot()             the big button's slot while the console shows, else nil
-- UI.DriveSummary()          one line for the minimap tooltip
-- UI.DriveWantsClick()       the big button has a click for you

local _, W = ...
local Mod = W.Module("UI.Driver.Screens", { "UI.Kit" })
local T = W.Theme
local function wrapH(n, size) return n * T.DrawnSize(size) + (n - 1) * T.Spacing(size) end -- n wrapped lines, spacing between them
local A = T.Animate
local Try = T.Try
local UI = W.UI

W.Drive = W.Drive or {}
local DR = W.Drive
local D = W.Driver or {}
W.Driver = D
D.screens = D.screens or {}

local K = D.kit or {}
local WIDTH, PAD = 360, 10
local INNER = WIDTH - PAD * 2

local S, N = W.Str, W.Num

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(fn, ...)
	if not ok then
		W.Error("drive screens", a)
		return nil
	end
	return a, b, c, d
end
local function dr(name, ...) return call(DR[name], ...) end
local function now() return N(call(GetTime)) or 0 end
local function money(c) return W.Money(N(c) or 0) end
-- (2.7.1) every name drawn goes through W.ShowName ("Streaming: hide names"): a customer is a rider, a crew member a driver
local function short(n) return W.ShowName(S(n) or "?", "rider") end
local function crewName(n) return W.ShowName(S(n) or "?", "driver", "full") end -- crew characters often share a first name
local function setShown(f, on) if on then f:Show() else f:Hide() end end
local function inCombat() return call(W.InCombat) == true end
local function toast(text, kind, onClick, direct)
	if UI and type(UI.Toast) == "function" then return call(UI.Toast, text, kind, onClick, direct) end
end
local function safeScript(frame, script, fn)
	frame:SetScript(script, function(...)
		local ok, err = pcall(fn, ...)
		if not ok then W.Error("drive " .. script, err) end
	end)
end
local function Char()
	if not W.myKey or type(W.Char) ~= "function" then return nil end
	local ok, c = pcall(W.Char)
	if ok and type(c) == "table" then return c end
	return nil
end
local function opts()
	local o = dr("opts")
	return type(o) == "table" and o or {}
end
-- "dan rider" -> "Dan Rider" (blocked entries are keys)
local function nameOf(key)
	key = S(key) or "?"
	return (key:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

local st = { screens = {} }
UI.drive = st

---------------------------------------------------------------------------
-- A screen over the console: back, title, a scroll area, an optional fixed bottom bar
---------------------------------------------------------------------------

-- opts.bigTitle (E3b-05): the title is the page's own heading, display size (28), drawn on the page under the
-- header bar's back chevron instead of beside it; the scroll area starts below it (s.scrollY is where). Other
-- screens keep the small title in the header bar.
-- (3.0.0) a cover of UI.Page (UI/Window.lua): the page, its ground, the way back and the header zone are that one's; these pages
-- still place their own parts, so the title and the small words stand where they always stood.
local function Screen(parent, title, bottom, opts)
	local s = {}
	local big = type(opts) == "table" and opts.bigTitle == true
	s.scrollY = 50
	local page = UI.Page(parent, {
		big = big, plain = true, tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function()
			if not (s.onBack and s.onBack()) then D.ShowScreen("console") end
			return true -- (D.ShowScreen moves the page)
		end,
	})
	local f = page.frame
	s.page, s.frame, s.back, s.title, s.right = page, f, page.back, page.title, page.small
	local FXM = W.FX and W.FX.Motion
	if f.bg and FXM and type(FXM.GlassBed) == "function" then
		FXM.GlassBed("driver_screen_" .. tostring(title or ""), f, { sub = 1 })
	end
	function s.Wide(on)
		page:Wide(on)
		s.bgWide = page.wide
	end
	if big then
		local th = math.ceil(T.DrawnSize("display")) + 6
		s.title:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 4, -46)
		s.title:SetWidth(INNER - 8)
		s.title:SetHeight(th)
		s.scrollY = 46 + th + 2
	else
		s.title:SetPoint("LEFT", s.back, "RIGHT", 12, 0)
		s.title:SetWidth(196)
	end
	s.title:SetText(title or "")
	-- the small words that stood at the right of the back row (where the window's x now is) sit under the title,
	-- and the title goes up a little while there are any
	s.right:SetPoint("TOPLEFT", s.back, "TOPRIGHT", 12, -20)
	s.right:SetWidth(196)
	local rightSet = s.right.SetText
	s.right.SetText = function(self, t)
		rightSet(self, t)
		if big then return end
		s.title:ClearAllPoints()
		s.title:SetPoint("LEFT", s.back, "RIGHT", 12, (S(t) or "") ~= "" and 7 or 0)
	end
	s.scroll = T.Scroll(f, { lift = 8 }) -- (design 2) a small lift: its soft edges and bar stay under Settings and Help when they open over this page
	s.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -s.scrollY)
	s.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, bottom or 6)
	s.content = s.scroll.content
	if bottom then
		s.bar = CreateFrame("Frame", nil, f)
		s.bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
		s.bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
		s.bar:SetHeight(bottom)
		local line = T.Line(s.bar, "line", 0.8)
		line:SetHeight(1)
		line:SetPoint("TOPLEFT", s.bar, "TOPLEFT", PAD, 0)
		line:SetPoint("TOPRIGHT", s.bar, "TOPRIGHT", -PAD, 0)
	end
	return s
end

-- a section label ("PICK YOUR CREW") at y on parent; returns the next y
local function label(parent, y, text, colour)
	local h = T.Text(parent, "caption", colour or "glow", "LEFT", "bold")
	h:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD + 4, -y)
	h:SetWidth(INNER - 8)
	h:SetText(text)
	return y + 20, h
end

-- (text fit group 6) a paragraph the game says is cut (a client font's lines run wider and taller than counted) takes a line
-- more at a time, three at most, as tall as the game's own height for them
local function growCut(self, t, n, px, plainSet)
	while (self.paraMore or 0) < 3 and Try(self, "IsTruncated") == true do
		self.paraMore = (self.paraMore or 0) + 1
		local step = math.max(T.DrawnSize(px) + T.Spacing(px), math.ceil((T.SIZE[px] or tonumber(px) or T.SIZE.body) * 1.6))
		Try(self, "SetMaxLines", n + 1 + self.paraMore)
		self.paraH = self.paraH + step
		self:SetHeight(self.paraH)
		plainSet(self, t)
		local h = tonumber(Try(self, "GetStringHeight")) or 0
		if h + 2 > self.paraH then
			self.paraH = math.ceil(h) + 2
			self:SetHeight(self.paraH)
			plainSet(self, t)
		end
	end
end

-- a paragraph that wraps; its height follows the text it is given (nothing cut off)
local function para(parent, px, colour, width)
	local fs = T.Para(parent, px, colour or "muted", width)
	local plainSet = fs.SetText
	fs.SetText = function(self, t)
		-- (#267) a further 5% of room: this paragraph is laid out at small pixel sizes where the game's whole-pixel glyphs run wider still
		local n = T.ParaLines(t, px, "regular", width / 1.05)
		Try(self, "SetMaxLines", n + 1)
		-- one line as it was; each further line adds the label's own step (drawn size and spacing), as T.Para does
		local one = math.ceil((T.SIZE[px] or tonumber(px) or T.SIZE.body) * 1.32 + 1) + 2
		self.paraH = math.max(one + (n - 1) * (T.DrawnSize(px) + T.Spacing(px)), wrapH(n, px))
		self:SetHeight(self.paraH)
		self.wuberParaText = t
		self.paraMore = 0
		plainSet(self, t)
		-- (text fit group 6) the game's own answer: a client font (Russian, Korean, Chinese) can draw wider than the count
		-- above; while it says the words are cut, the paragraph takes a line more (a few at most)
		-- the game's own height for its lines (a client font's line is taller than Inter's): a line more each time, three at most
		growCut(self, t, n, px, plainSet)
		-- the game answers a new font and size with Arial Narrow's widths for a moment (it is loading it): asked again then
		if type(W.After) == "function" then
			W.After(0.1, function() if self.wuberParaText == t then growCut(self, t, n, px, plainSet) end end)
		end

	end
	return fs
end

-- rows reused from a pool: pool.get(i) -> row (made by maker(parent) the first time)
local function Pool(parent, maker)
	local p = { list = {} }
	function p.get(i)
		local r = p.list[i]
		if not r then
			r = maker(parent)
			p.list[i] = r
		end
		return r
	end
	function p.hideFrom(n)
		for i = n + 1, #p.list do p.list[i]:Hide() end
	end
	return p
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.Char = Char
Mod.INNER = INNER
Mod.PAD = PAD
Mod.Pool = Pool
Mod.Screen = Screen
Mod.WIDTH = WIDTH
Mod.call = call
Mod.dr = dr
Mod.inCombat = inCombat
Mod.money = money
Mod.nameOf = nameOf
Mod.now = now
Mod.opts = opts
Mod.para = para
Mod.safeScript = safeScript
Mod.setShown = setShown
Mod.short, Mod.crewName = short, crewName
Mod.st = st
Mod.toast = toast
