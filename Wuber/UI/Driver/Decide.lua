-- Module: UI.Driver.Decide
-- Purpose: (2.8.0) "You Drive, You Decide": a short first-time setup for drivers, ONE question a page, each a real
--   scenario: whisper back to public requests, also answer Mage portal requests, invite riders who whisper, what to do
--   with a rider who leaves without paying, and where the driver window goes (its drag grip). Each page shows the
--   answers with today's default marked "(recommended)" and the player's current choice in violet, a small Back, the
--   page count and the setting's exact name in Settings. An answer sets the same setting Settings does (DR.SetOpt plus
--   the SETTINGS event), so there is one source of truth. The first page has Start and "Skip: I'm happy with the
--   defaults"; the x counts as Skip. Once per character (W.Char().youDecide = D.SETUP_VERSION); drivers who drove before
--   the update see it once too. Nothing is sent while it shows: the first Open waits until it ends (then driving
--   starts), and a driver who is already open when it comes (after a login, or "Run the setup again") is paused until
--   then (W.Char().youDecideHeld, so a logout keeps it right).
-- API: D.SetupDue, D.ShowSetup, D.SetupShown, D.SetupDone, D.SetupPage, D.SETUP_VERSION
-- Internals: CARD_W, PAD, pages, build, layout, answer, finish, atLogin; Mod.tourShow, Mod.tourHide (the layout scenes)
-- Uses: UI.Driver.Screens
-- Later: UI.Driver.State (D.SetOnline, D.Role, D.Refresh at run time), Drive.Service (DR.SetOpt, DR.SetPaused,
--   DR.IsPaused, DR.IsOpen), Drive.Core (DR.OPT_DEFAULTS), UI.Settings.Panel (UI.UpdateSettings at run time)
-- Events: listens Listen SETTINGS, login; fires SETTINGS (drive.<key>, as Settings does)
-- Standalone: no
-- Test: tests/youdecide/you_decide_test.lua
--
local _, W = ...
local Mod = W.Module("UI.Driver.Decide", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local Char, call, dr = ScreensMod.Char, ScreensMod.call, ScreensMod.dr
local safeScript = ScreensMod.safeScript
local T = W.Theme
local UI = W.UI

local DR = W.Drive
local D = W.Driver

local N = W.Num

-- a paragraph that wraps (Chinese between characters too: T.Para), its height its lines'
local function para(parent, px, colour, width)
	local fs = T.Para(parent, px, colour or "muted", width)
	local plainSet = fs.SetText
	fs.SetText = function(self, t)
		if self.wuberSetting then return plainSet(self, t) end
		self.wuberSetting = true
		local ok, h = pcall(self.SetPara, self, t)
		self.wuberSetting = nil
		if ok and tonumber(h) then
			self:SetHeight(h)
			self.wuberH = h
		end
		self.wuberAsked = t
	end
	return fs
end

local relaid -- a second layout is on its way
-- the game answers a new font and size with Arial Narrow's widths for a moment (it is loading it): a moment later, the
-- page is laid out again if the game now says any of its words are cut (Russian, Korean and Chinese fonts)
local function cutSoon(f, again)
	if relaid or type(W.After) ~= "function" then return end
	relaid = true
	W.After(0.1, function()
		relaid = nil
		if not (f and f:IsShown()) then return end
		for _, fs in ipairs({ f.line, f.note, f.where }) do
			if fs:IsShown() and T.Try(fs, "IsTruncated") == true then return again() end
		end
		for _, b in ipairs({ f.answers[1], f.answers[2], f.answers[3], f.start, f.skip, f.back, f.finish }) do
			if b:IsShown() and T.Try(b.label, "IsTruncated") == true then return again() end
		end
	end)
end

D.SETUP_VERSION = 1

local CARD_W = 440
local PAD = 18
local INNER = CARD_W - 2 * PAD
local ANSWER_H = 40
local FOOT_H = 30
local TITLE_H = 24
local SAMPLE_H = 24

local card
local page = 0 -- 0: the first page (Start / Skip); 1..: the questions, in PAGES order
local pending -- "open": an Open waits for the end (the click that brought the setup); nil: nothing waits
local pendingWait -- the waitCrew of that Open (the Clickers tab's "I need clickers")

local function opts()
	local o = type(DR.opts) == "function" and DR.opts() or nil
	return type(o) == "table" and o or {}
end

local function defaults() return type(DR.OPT_DEFAULTS) == "table" and DR.OPT_DEFAULTS or {} end

-- the same as Settings' setOpt (UI.Settings.Rows): the saved option, then the SETTINGS event its rows follow
local function setOpt(key, v)
	if type(DR.SetOpt) == "function" then
		call(DR.SetOpt, key, v)
	else
		opts()[key] = v
	end
	W.Fire("SETTINGS", "drive." .. key)
end

-- "Riders who leave without paying", read and written as Settings' three-way choice does
local function leaversNow(o)
	return o.autoBlock ~= true and "off" or (o.tellBlocked == true and "tell" or "quiet")
end
local function setLeavers(v)
	if v == "tell" then
		setOpt("autoBlock", true)
		setOpt("tellBlocked", true)
	elseif v == "quiet" then
		setOpt("autoBlock", true)
		setOpt("tellBlocked", false)
	else
		setOpt("autoBlock", false)
	end
end

local function onOff(key)
	return {
		get = function() return opts()[key] ~= false end,
		default = function() return defaults()[key] ~= false end,
		set = function(v) setOpt(key, v and true or false) end,
	}
end

-- The pages, in the language shown now. Each: id, the scenario line, an optional note, the setting's exact name in
-- Settings, its answers (value, words, the words marked "(recommended)" for today's default) and how to read, default and set it. "portals" only while Wuber whispers back
-- (Settings greys it then too); "window" has no answers: it ends the setup.
local function pages()
	local reply, portals, invite = onOff("autoReply"), onOff("answerPortals"), onOff("autoInvite")
	return {
		{ id = "reply", line = W.L["Someone in Trade chat asks for a summon to your place. Should Wuber whisper them for you?"],
			setting = W.L["Whisper back to public requests"], get = reply.get, default = reply.default, set = reply.set,
			answers = { { true, W.L["Yes, whisper them"], W.Lf("%s (recommended)", W.L["Yes, whisper them"]) }, { false, W.L["No, I'll answer them myself"], W.Lf("%s (recommended)", W.L["No, I'll answer them myself"]) } } },
		{ id = "portals", needs = "autoReply",
			line = W.L["Someone asks for a Mage portal to a place you summon to. A summon gets them there too. Answer them as well?"],
			setting = W.L["Also answer portal requests"], get = portals.get, default = portals.default, set = portals.set,
			answers = { { true, W.L["Yes, answer them too"], W.Lf("%s (recommended)", W.L["Yes, answer them too"]) }, { false, W.L["No, only summon requests"], W.Lf("%s (recommended)", W.L["No, only summon requests"]) } } },
		{ id = "invite", line = W.L["Someone whispers you for a summon. Invite them for you?"],
			setting = W.L["Invite riders who whisper me"], get = invite.get, default = invite.default, set = invite.set,
			answers = { { true, W.L["Yes, invite them"], W.Lf("%s (recommended)", W.L["Yes, invite them"]) }, { false, W.L["No, I'll invite them myself"], W.Lf("%s (recommended)", W.L["No, I'll invite them myself"]) } } },
		{ id = "leavers", line = W.L["A rider takes your summon and leaves without paying. What should Wuber do?"],
			note = W.L["This is Wuber's own block list, not the game's ignore list. Every block shows Undo."],
			setting = W.L["Riders who leave without paying"],
			get = function() return leaversNow(opts()) end, default = function() return leaversNow(defaults()) end, set = setLeavers,
			answers = { { "tell", W.L["Block and tell them"], W.Lf("%s (recommended)", W.L["Block and tell them"]) }, { "quiet", W.L["Block quietly"], W.Lf("%s (recommended)", W.L["Block quietly"]) },
				{ "off", W.L["Do nothing"], W.Lf("%s (recommended)", W.L["Do nothing"]) } } },
		{ id = "window", line = W.L["Drag the grip to put your driver window where you like it."],
			setting = W.L["Lock the big button"], answers = {} },
	}
end

-- a page is asked: "portals" only while Wuber whispers back to public requests
local function asked(p) return p.needs == nil or opts()[p.needs] ~= false end

-- the pages asked now: their numbers in pages() order, and the place of page i among them
local function askedList(list)
	local out = {}
	for i, p in ipairs(list) do if asked(p) then out[#out + 1] = i end end
	return out
end

local function raidMode() return D.kit and type(D.kit.RaidMode) == "function" and D.kit.RaidMode() == true end

-- Whether the setup is still to be shown to this character: a driver selling summons (not raid summons, not a crew
-- helper, not while another addon drives) who has not finished or skipped it.
function D.SetupDue()
	local c = Char()
	if not c or N(c.youDecide) and N(c.youDecide) >= D.SETUP_VERSION then return false end
	if dr("Lock") then return false end
	if type(D.Role) == "function" and D.Role() ~= "driver" then return false end
	if raidMode() then return false end
	return true
end

function D.SetupShown() return card ~= nil and card:IsShown() and true or false end

-- the page shown now: 0 the first page, then the page's id ("reply", "portals", "invite", "leavers", "window")
function D.SetupPage()
	if not D.SetupShown() then return nil end
	if page == 0 then return 0 end
	local p = pages()[page]
	return p and p.id or nil
end

local layout
local finish

-- the next (dir 1) or previous (dir -1) page asked from here; 0 is the first page, nil past the last
local function step(dir)
	local list = pages()
	local i = page + dir
	while i >= 1 and i <= #list and not asked(list[i]) do i = i + dir end
	if i < 1 then return 0 end
	if i > #list then return nil end
	return i
end

local function go(dir)
	local nxt = step(dir)
	if nxt == nil then return finish(true) end
	page = nxt
	layout()
	return true
end

-- an answer: the same setting Settings sets, then the next page
local function answer(i)
	local p = pages()[page]
	local a = p and p.answers and p.answers[i]
	if not a then return false end
	p.set(a[1])
	if W.Sound then W.Sound("click") end
	return go(1)
end

-- a pill's width for its words (never under w), as Settings does (UI.Settings.Rows' pillW)
-- (Russian, Korean and Chinese draw wider than Inter: 15% more, as the languages pass allows)
local function fitW(b, word, w, h)
	local need = math.ceil((N((T.MeasureText(word, "body", "bold"))) or 0) * 1.2) + h + 8
	return math.max(w, need)
end

-- a pill's words, its width w; a short pill (no second line) grows to the width the game draws its words at, up to max
local function setButton(b, word, w, max, h)
	b:SetWidth(w)
	b:SetLabel(word)
	h = h or b.wuberH or 30
	local sw = N(T.Try(b.label, "GetStringWidth")) or 0
	if h < 34 and sw > w - h then
		b:SetWidth(math.min(max or INNER, math.ceil(sw) + h + 6))
		b:SetLabel(word)
	end
	return N(b:GetWidth()) or w
end

local function place(f, frame, x, y, point)
	frame:ClearAllPoints()
	frame:SetPoint(point or "TOPLEFT", f, point or "TOPLEFT", x, -y)
end

function layout()
	local f = card
	if not f then return end
	local list = pages()
	local p = page > 0 and list[page] or nil
	local y = PAD
	-- the head: the name (the maintainer's own: never translated away), the count and the x
	f.title:SetText(W.L["You Drive, You Decide"])
	place(f, f.title, PAD, y)
	local order = askedList(list)
	local at = 0
	for k, i in ipairs(order) do if i == page then at = k end end
	if p then
		f.count:SetText(W.Lf("%d of %d", at, #order))
		f.count:Show()
	else
		f.count:Hide()
	end
	y = y + TITLE_H + 8
	-- the words of the page
	f.line:SetText(p and p.line or W.L["A few quick questions about what Wuber does for you while you drive. Each answer is a setting you can change later."])
	place(f, f.line, PAD, y)
	y = y + (N(f.line.wuberH) or 18) + 8
	if p and p.note then
		f.note:SetText(p.note)
		place(f, f.note, PAD, y)
		f.note:Show()
		y = y + (N(f.note.wuberH) or 14) + 8
	else
		f.note:Hide()
	end
	y = y + 6
	-- the answers: one pill each, the player's current choice in violet, today's default marked
	local now = p and p.get and p.get()
	local def = p and p.default and p.default()
	for i, b in ipairs(f.answers) do
		local a = p and p.answers[i]
		if a then
			local word = a[1] == def and a[3] or a[2] -- (today's default: its words with "(recommended)")
			b.value = a[1]
			b:SetStyle(a[1] == now and "violet" or "dark")
			setButton(b, word, INNER)
			place(f, b, PAD, y)
			b:Show()
			b.chosen = a[1] == now
			y = y + ANSWER_H + 8
		else
			b:Hide()
			b.value, b.chosen = nil, nil
		end
	end
	-- the window page: the grip as the driver window shows it
	if p and p.id == "window" then
		place(f, f.sample, math.floor((CARD_W - (N(f.sample:GetWidth()) or 60)) / 2), y)
		f.sample:Show()
		y = y + SAMPLE_H + 12
	else
		f.sample:Hide()
	end
	-- where it is in Settings
	if p then
		f.where:SetText(W.Lf("Change this any time in Settings: %s", p.setting))
		place(f, f.where, PAD, y)
		f.where:Show()
		y = y + (N(f.where.wuberH) or 14) + 14
	else
		f.where:Hide()
	end
	-- the foot
	if not p then
		-- the first page: Start, and beside it Skip (under it where the two do not fit one line)
		f.back:Hide()
		-- (the width the game draws the words at: Chinese and Korean draw wider than the font table says)
		local function drawnW(b, word, w)
			setButton(b, word, INNER)
			local h = b.wuberH or 34
			return math.max(fitW(b, word, w, h), math.ceil(N(T.Try(b.label, "GetStringWidth")) or 0) + h + 8)
		end
		local sw = drawnW(f.start, W.L["Start"], 110)
		local kw = drawnW(f.skip, W.L["Skip: I'm happy with the defaults"], 110)
		if sw + 10 + kw <= INNER then
			setButton(f.start, W.L["Start"], sw)
			setButton(f.skip, W.L["Skip: I'm happy with the defaults"], kw)
			place(f, f.start, PAD, y)
			place(f, f.skip, PAD + sw + 10, y)
			y = y + FOOT_H + 4
		else
			setButton(f.start, W.L["Start"], INNER)
			setButton(f.skip, W.L["Skip: I'm happy with the defaults"], INNER)
			place(f, f.start, PAD, y)
			y = y + FOOT_H + 4 + 8
			place(f, f.skip, PAD, y)
			y = y + FOOT_H + 4
		end
		f.start:Show()
		f.skip:Show()
		f.finish:Hide()
	else
		f.start:Hide()
		f.skip:Hide()
		local bw = setButton(f.back, W.L["Back"], fitW(f.back, W.L["Back"], 80, FOOT_H), math.floor(INNER / 2) - 10)
		place(f, f.back, PAD, y)
		f.back:Show()
		if p.id == "window" then
			local word = pending == "open" and W.L["Start driving"] or W.L["Done"]
			local fw = fitW(f.finish, word, 120, FOOT_H + 4)
			setButton(f.finish, word, math.min(fw, INNER - bw - 10), INNER - bw - 10)
			f.finish:ClearAllPoints()
			f.finish:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -y)
			f.finish:Show()
		else
			f.finish:Hide()
		end
		y = y + FOOT_H + 4
	end
	y = y + PAD - 4
	f:SetHeight(y)
	cutSoon(f, layout)
end

-- the x holds no words: its tooltip says what it does (a tooltip sizes itself)
local function closeTip(b)
	T.Tip(b, W.L["Close"], W.L["The same as Skip: what you answered is kept, the rest stays as it is."])
end

-- the grip as the driver window draws it (UI.Driver.Mini): six dots on a raised pill, with the words beside it
local function buildSample(f)
	local s = CreateFrame("Frame", nil, f)
	s:SetSize(22, SAMPLE_H)
	s.fill = T.Rounded(s, "raised", 8, "BACKGROUND", 0)
	for i = 0, 5 do
		local d = T.Circle(s, 3, "muted", "ARTWORK")
		d:SetPoint("CENTER", s, "CENTER", (i % 2 == 0) and -3 or 3, 6 - math.floor(i / 2) * 6)
	end
	s:Hide()
	return s
end

local function build()
	if card then return card end
	local f = CreateFrame("Frame", "WuberYouDecide", UIParent)
	f:SetSize(CARD_W, 300)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	safeScript(f, "OnDragStart", function(self) if not W.InCombat() then self:StartMoving() end end)
	safeScript(f, "OnDragStop", function(self) self:StopMovingOrSizing() end)
	f.bg = T.Rounded(f, { 0.07, 0.07, 0.13, 0.97 }, 16, "BACKGROUND", 0)
	f.title = T.Text(f, "heading", "white", "LEFT", "bold")
	f.count = T.Text(f, "caption", "muted", "RIGHT", "medium")
	f.close = CreateFrame("Button", nil, f)
	f.close:SetSize(22, 22)
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
	f.close:RegisterForClicks("LeftButtonUp")
	f.close.glyph = T.Icon(f.close, "close", 9, "muted", "ARTWORK")
	f.close.glyph:SetPoint("CENTER", f.close, "CENTER")
	T.Press(f.close)
	safeScript(f.close, "OnClick", function() finish(true) end)
	closeTip(f.close)
	f.count:SetPoint("RIGHT", f.close, "LEFT", -6, 0)
	f.count:SetWidth(90)
	f.title:SetWidth(INNER - 130)
	f.line = para(f, "body", "white", INNER)
	f.note = para(f, "caption", "muted", INNER)
	f.answers = {}
	for i = 1, 3 do
		local b = T.Pill(f, "", "dark", INNER, ANSWER_H)
		b.wuberH = ANSWER_H
		safeScript(b, "OnClick", function() answer(i) end)
		T.Tip(b, function() return b.label:GetText() end, W.L["Wuber sets this for you. Change it any time in Settings."])
		f.answers[i] = b
	end
	f.sample = buildSample(f)
	f.where = para(f, "caption", "muted", INNER)
	f.start = T.Pill(f, W.L["Start"], "primary", 110, FOOT_H + 4)
	f.start.wuberH = FOOT_H + 4
	safeScript(f.start, "OnClick", function() go(1) end)
	T.Tip(f.start, W.L["Start"], W.L["One question at a time. Nothing is sent while you answer."])
	f.skip = T.Pill(f, W.L["Skip: I'm happy with the defaults"], "dark", 110, FOOT_H + 4)
	f.skip.wuberH = FOOT_H + 4
	safeScript(f.skip, "OnClick", function() finish(true) end)
	T.Tip(f.skip, W.L["Skip: I'm happy with the defaults"], W.L["Keeps every setting as it is now. Run the setup again any time from Settings, Driving."])
	f.back = T.Pill(f, W.L["Back"], "ghost", 80, FOOT_H)
	f.back.wuberH = FOOT_H
	safeScript(f.back, "OnClick", function() go(-1) end)
	T.Tip(f.back, W.L["Back"], W.L["The page before. Your answers are kept."])
	f.finish = T.Pill(f, W.L["Done"], "primary", 120, FOOT_H + 4)
	f.finish.wuberH = FOOT_H + 4
	safeScript(f.finish, "OnClick", function() finish(true) end)
	T.Tip(f.finish, function() return f.finish.label:GetText() end, W.L["Ends the setup. Nothing was sent while it was open."])
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	f:Hide()
	card = f
	return f
end

-- the setup ends (Skip, the x, the last page): seen, saved; a driver paused for it takes riders again; the Open that
-- waited goes ahead (go = true)
function finish(goOn)
	local c = Char()
	if c then c.youDecide = D.SETUP_VERSION end
	if card then card:Hide() end
	page = 0
	local was, wait = pending, pendingWait
	pending, pendingWait = nil, nil
	if c and c.youDecideHeld then
		c.youDecideHeld = nil
		if type(DR.SetPaused) == "function" then call(DR.SetPaused, false) end
		if type(D.Refresh) == "function" then call(D.Refresh) end
	end
	if UI and type(UI.UpdateSettings) == "function" then pcall(UI.UpdateSettings) end
	if goOn and was == "open" and type(D.SetOnline) == "function" then D.SetOnline(true, wait) end
	return true
end

-- the end, from code (the tests; the setup's own Skip and x are the same)
function D.SetupDone() return finish(true) end

-- while the setup shows nothing is sent: a driver who is open (and not paused already) is paused until it ends
local function hold()
	local c = Char()
	if not c or c.youDecideHeld then return end
	if dr("IsOpen") == true and dr("IsPaused") ~= true and type(DR.SetPaused) == "function" then
		if call(DR.SetPaused, true) ~= false then c.youDecideHeld = true end
	end
end

-- Shows the setup. why: "open" (an Open waits for the end; wait: its waitCrew), "again" (Settings' "Run the setup
-- again": shown even when seen) or nil (after a login, to a driver who has not seen it)
function D.ShowSetup(why, wait)
	if why ~= "again" and not D.SetupDue() then return false end
	local f = build()
	if why == "open" then pending, pendingWait = "open", wait end
	hold()
	page = 0
	layout()
	f:Show()
	if W.Sound then W.Sound("click") end
	return true
end

-- a setting changed elsewhere (Settings, a slash command) while the setup shows: its page follows
W.Listen("SETTINGS", function(key)
	if card and card:IsShown() and type(key) == "string" and key:find("^drive%.") then layout() end
end)

-- After the update: a driver who is open at login (from before) has not seen the setup. Paused at once (nothing is
-- sent), the setup a moment later; its end takes riders again. A logout with it up keeps youDecideHeld: paused, again.
local function atLogin()
	local c = Char()
	if not c or not D.SetupDue() then return end
	local open = dr("IsOpen") == true
	if not (open or c.youDecideHeld) then return end
	hold()
	W.After(3, function()
		if W.InCombat() then
			W.AfterCombat(function() D.ShowSetup() end)
		else
			D.ShowSetup()
		end
	end)
end
W.OnLogin(function() W.Safe("you decide", atLogin) end)

Mod.build = build
Mod.layout = layout
Mod.card = function() return card end
Mod.answer = answer
-- (the layout check's scenes, tests/layout/you_decide_screens.lua, and the in-game screen checks) one page shown as it is, with
-- no setting changed, nothing held and nothing saved; tourHide puts it away again. id: 0 (the first page) or a page's id;
-- open: as when an Open waits (the last page's button says Start driving)
function Mod.tourShow(id, open)
	local f = build()
	pending = open and "open" or nil
	page = 0
	for i, p in ipairs(pages()) do if p.id == id then page = i end end
	layout()
	f:Show()
	return true
end
function Mod.tourHide()
	if card then card:Hide() end
	page, pending = 0, nil
end
