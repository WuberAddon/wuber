-- Module: UI.Driver.Decide
-- Purpose: (2.8.0) "You Drive, You Decide": a short first-time setup for drivers, a little roleplay quiz, ONE story a page:
--   whisper back to public requests, also answer Mage portal requests, invite riders who whisper, offers below the
--   driver's price, what to do with a rider who leaves without paying, what a summon needs (two clickers) and where they
--   come from (two info pages), what to do while the clickers are offline, where the driver window goes (its drag grip),
--   and a last page that lists what was chosen. Every page has a square slot for a picture at the top (D.SETUP_ART, empty
--   until the art exists: no entry, no slot, no gap). Each question page shows the
--   answers with today's default marked "(recommended)" and the player's current choice in violet, a small Back, the
--   page count and the setting's exact name in Settings (or the tab to find an info page in). An answer sets the same setting Settings does (DR.SetOpt plus
--   the SETTINGS event), so there is one source of truth. The first page has Start and "Skip: I'm happy with the
--   defaults"; the x counts as Skip. Once per character (W.Char().youDecide = D.SETUP_VERSION); drivers who drove before
--   the update see it once too. Nothing is sent while it shows: the first Open waits until it ends (then driving
--   starts), and a driver who is already open when it comes (after a login, or "Run the setup again") is paused until
--   then (W.Char().youDecideHeld, so a logout keeps it right).
--   Also the WUBER HOUR 4:15 pop-up card (2.9.1): when it may come, the card, its three answers.
-- API: D.SetupDue, D.ShowSetup, D.SetupShown, D.SetupDone, D.SetupPage, D.SETUP_VERSION, D.SETUP_ART, D.ShowWuberHourCard,
--   D.CanShowWuberHourPop, D.WuberHourPopBlock, D.WuberHourPopCard, D.WuberHourPopShown, D.ShowWuberHourPop, D.HideWuberHourPop,
--   D.CheckWuberHourPop
-- Internals: CARD_W, PAD, pages, build, layout, answer, finish, atLogin, lift, placeCard (above the Wuber window, never across
--   the handset's edge); Mod.tourShow, Mod.tourHide, Mod.coveredBy (the layout scenes, the in-game screen checks); wuberHourOn (event -> the pop-up's handler, called by UI.Driver.State)
-- Uses: UI.Driver.State, UI.Driver.Screens
-- Later: UI.Driver.State (D.SetOnline, D.Role, D.Refresh at run time), Drive.Service (DR.SetOpt, DR.SetPaused,
--   DR.IsPaused, DR.IsOpen), Drive.Core (DR.OPT_DEFAULTS), UI.Settings.Panel (UI.UpdateSettings at run time), UI.Kit (UI.MayOpen,
--   UI.OtherCardUp, UI.ToastShowing, UI.InCinematic, rideActive), UI.WhatsNew (PlaceBeside)
-- Events: listens Listen SETTINGS, Listen WUBER_HOUR_DUE, login; fires SETTINGS (drive.<key>, as Settings does)
-- Standalone: no
-- Test: tests/youdecide/you_decide_test.lua, tests/youdecide/over_drive_tab_test.lua
--
local _, W = ...
local Mod = W.Module("UI.Driver.Decide", { "UI.Driver.State", "UI.Driver.Screens" })
local StateMod = W.Mod("UI.Driver.State")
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
		for _, fs in ipairs({ f.line, f.note, f.where, f.sums[1], f.sums[2], f.sums[3], f.sums[4], f.sums[5], f.sums[6] }) do
			if fs:IsShown() and T.Try(fs, "IsTruncated") == true then return again() end
		end
		for _, b in ipairs({ f.answers[1], f.answers[2], f.answers[3], f.start, f.skip, f.back, f.finish }) do
			if b:IsShown() and T.Try(b.label, "IsTruncated") == true then return again() end
		end
	end)
end

D.SETUP_VERSION = 1
-- page id ("start": the first page) -> texture path (Wuber/Media/drive/<page id>.tga, 128 x 128, made by
-- tools/art/make_drive_art.py). An entry shows the page's picture in its slot at the top; with none the slot is hidden and
-- takes no room.
D.SETUP_ART = D.SETUP_ART or {}
for _, id in ipairs({ "start", "reply", "portals", "invite", "price", "leavers", "clickers-what", "clickers-where",
	"clickers-none", "window", "ready" }) do
	D.SETUP_ART[id] = D.SETUP_ART[id] or (T.MEDIA .. "drive\\" .. id)
end

local CARD_W = 440
local PAD = 18
local INNER = CARD_W - 2 * PAD
local ANSWER_H = 40
local FOOT_H = 30
local TITLE_H = 24
local SAMPLE_H = 24
local ART = 72 -- the picture slot's side: it fits the smallest screen (a page is about 400 tall with it)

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

-- The pages, in the language shown now: ten little stories, ONE a page. Each: id, kind ("ask": answers that set a
-- setting; "info": words and a Got it; "window": the grip and a Next; "ready": what was chosen, then the end), the story
-- line, an optional note, the words that say where it is (where: a tab, or "Change this any time in Settings: <name>"),
-- and for an ask page its answers (value, words, the words marked "(recommended)" for today's default) and how to read,
-- default and set the setting. "portals" only while Wuber whispers back (Settings greys it then too).
-- sum(): the line the last page shows for the page's setting.
local function ansRow(v, word) return { v, word, W.Lf("%s (recommended)", word) } end -- (a Row of the answers: drawn on a pill that sizes itself)
local function yesNo(v) return v and W.L["Yes"] or W.L["No"] end -- (drawn in the last page's Para lines)
local function pages()
	local reply, portals, invite = onOff("autoReply"), onOff("answerPortals"), onOff("autoInvite")
	local price = onOff("skipLowOffers")
	local inSettings = function(name) return W.Lf("Change this any time in Settings: %s", name) end
	-- (a row only Advanced mode shows: Settings, Driving's Advanced part, UI.Settings.Panel's driveAdv)
	local inAdvanced = function(name) return W.Lf("Change this any time in Settings (Advanced): %s", name) end
	local driveTab = W.Lf("Find this in the %s tab.", W.L["Drive"])
	return {
		{ id = "reply", kind = "ask", line = W.L["Bramble shouts in Trade: 'LF summon to Booty Bay!' You summon there. Should Wuber whisper Bramble for you?"],
			where = inAdvanced(W.L["Whisper back to public requests"]), get = reply.get, default = reply.default, set = reply.set,
			sum = function() return W.Lf("Whisper back: %s", yesNo(reply.get())) end,
			answers = { ansRow(true, W.L["Yes, whisper Bramble"]), ansRow(false, W.L["No, I'll answer myself"]) } },
		{ id = "portals", kind = "ask", needs = "autoReply",
			line = W.L["Tansy asks: 'Any Mage port to Ironforge?' You can summon her there. Offer her a summon instead?"],
			where = inAdvanced(W.L["Also answer portal requests"]), get = portals.get, default = portals.default, set = portals.set,
			sum = function() return W.Lf("Portal requests: %s", yesNo(portals.get())) end,
			answers = { ansRow(true, W.L["Yes, offer a summon"]), ansRow(false, W.L["No, only summon requests"]) } },
		{ id = "invite", kind = "ask", line = W.L["Grimble whispers you: 'Summon to Gadgetzan please!' Invite Grimble for you?"],
			where = inSettings(W.L["Invite riders who whisper me"]), get = invite.get, default = invite.default, set = invite.set,
			sum = function() return W.Lf("Invite riders: %s", yesNo(invite.get())) end,
			answers = { ansRow(true, W.L["Yes, invite Grimble"]), ansRow(false, W.L["No, I'll invite myself"]) } },
		-- (Drive.Careful: with it on, a request naming a price below the driver's own is not answered or invited; off, it is
		-- answered at the driver's own price unless "Lowest price I accept" is set)
		{ id = "price", kind = "ask", line = W.L["Parsnip the Mage offers 50s for your 1g ride. Should Wuber skip offers like that?"],
			note = W.Lf("Answered riders are asked your own price. To take less, set %s.", W.L["Lowest price I accept"]),
			where = inAdvanced(W.L["Skip requests that offer less than my price"]), get = price.get, default = price.default, set = price.set,
			sum = function() return W.Lf("Offers below my price: %s", price.get() and W.L["Skipped"] or W.L["Answered at my price"]) end,
			answers = { ansRow(true, W.L["Yes, skip offers below my price"]), ansRow(false, W.L["No, answer anyway at my price"]) } },
		{ id = "leavers", kind = "ask", line = W.L["Wick takes your summon and runs off without paying. What now?"],
			note = W.L["This is Wuber's own block list, not the game's ignore list. Every block shows Undo."],
			where = inAdvanced(W.L["Riders who leave without paying"]),
			get = function() return leaversNow(opts()) end, default = function() return leaversNow(defaults()) end, set = setLeavers,
			sum = function()
				local v = leaversNow(opts())
				return W.Lf("Riders who leave: %s", v == "tell" and W.L["Block and tell them"] or v == "quiet" and W.L["Block quietly"] or W.L["Do nothing"])
			end,
			answers = { ansRow("quiet", W.L["Block quietly"]), ansRow("tell", W.L["Block and tell them"]), ansRow("off", W.L["Do nothing"]) } },
		{ id = "clickers-what", kind = "info",
			line = W.L["Nettle the Warlock casts the portal and nobody clicks it. A summon needs two friends in your group to click it: your clickers. Riders don't count."],
			note = W.L["You can open for riders once two clickers are in your group."], where = driveTab },
		{ id = "clickers-where", kind = "info",
			line = W.Lf("Hob and Fennel will click tonight. Add them under %s: they tap Yes in their Wuber. No Wuber? %s works too. Your own other characters can click too.", W.L["Crew"], W.L["Add anyway"]),
			note = W.Lf("No friends around? Press %s on the %s tab. In %s, the raiders click.", W.L["I need clickers"], W.L["Clickers"], W.L["Raid summons"]),
			where = driveTab },
		{ id = "clickers-none", kind = "ask", line = W.L["Hob and Fennel log off for dinner. A rider is waiting. What now?"],
			note = W.L["Waiting: riders can't see you yet. Keep driving: riders see you as busy, and nothing is summoned until two clickers can click."],
			where = inAdvanced(W.L["Keep driving with clickers offline"]),
			get = function() return opts().clickersOffline == true end,
			default = function() return type(DR.OPT_LATE) == "table" and DR.OPT_LATE.clickersOffline == true end,
			set = function(v) setOpt("clickersOffline", v and true or false) end,
			sum = function() return W.Lf("Clickers offline: %s", opts().clickersOffline == true and W.L["Keep driving"] or W.L["Wait for two clickers"]) end,
			answers = { ansRow(false, W.L["Wait until two clickers are back"]), ansRow(true, W.L["Keep driving with clickers offline"]) } },
		{ id = "window", kind = "window", line = W.L["Is your driver window in the way? Grab the grip and drag it anywhere. Wuber leaves it where you put it."],
			where = inAdvanced(W.L["Lock the big button"]) },
		{ id = "ready", kind = "ready", line = W.L["You're ready to drive!"] },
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

-- the page shown now: 0 the first page, then the page's id ("reply", "portals", "invite", "price", "leavers", "clickers-what", "clickers-where", "clickers-none", "window", "ready")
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
	p.set(a[1]) -- (the answer's pill gives the click, as every pill does)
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

-- (2.8.0 fix, the maintainer's in-game test 18 Dec) Over the Wuber window. The card came in DIALOG with a 97% background, so
-- the Drive tab's big secure button (docked in the tab at FULLSCREEN_DIALOG, the console's "Closed", Open/Pause and the
-- clickers line) drew over it and the phone showed through; and it sat in the middle of the screen, half on the phone.
-- Now: FULLSCREEN_DIALOG above the window's own overlays (the docked button is the window's level + 100, the lifted head
-- buttons HEAD.above = 700, the open world map: UI.Kit OverMap), lifted again whenever the window is raised (WuberFrame is
-- toplevel: the game raises it when shown or clicked), and a fully opaque background. Placed wholly over the phone's
-- screen when it fits there, else wholly beside the handset (right, left, below, above), else made smaller to fit one of
-- those; never across the handset's edge. A card the player dragged stays where they put it.
local LIFT_STRATA = "FULLSCREEN_DIALOG"
local LIFT_FLOOR = 1000 -- above every overlay of the window at its usual levels
local LIFT_HEAD = 60 -- room above the highest overlay
local LIFT_CAP = 9900 -- levels stop at 10000: room for the card's own parts
local LIFT_OVER = { "WuberFrame", "WuberDriveButton", "WuberDriveMini", "WuberGoButton" } -- the overlays the card goes above
local EDGE = 12 -- from the handset and the screen's edge
local MIN_SCALE = 0.6

local function lift(f)
	local top = LIFT_FLOOR
	for _, name in ipairs(LIFT_OVER) do
		local o = rawget(_G, name)
		if type(o) == "table" and o ~= f and type(o.GetFrameLevel) == "function" then
			local l = N(T.Try(o, "GetFrameLevel"))
			if l and l + LIFT_HEAD > top then top = l + LIFT_HEAD end
		end
	end
	local strata, level = LIFT_STRATA, math.min(LIFT_CAP, top)
	local kit = W.Mod("UI.Kit")
	if kit and type(kit.OverMap) == "function" then
		local okm, s2, l2 = pcall(kit.OverMap, strata, level)
		if okm and s2 then strata, level = s2, math.min(LIFT_CAP, N(l2) or level) end
	end
	if f:GetFrameStrata() ~= strata then f:SetFrameStrata(strata) end
	-- (a click raised the card itself higher: kept)
	if (N(f:GetFrameLevel()) or 0) < level then f:SetFrameLevel(level) end
end

-- the Wuber window's screen and its handset (bezel, status bar, home strip), in UIParent units; nil while it is shut
local function phoneBoxes()
	local win = UI and UI.state and UI.state.win or rawget(_G, "WuberFrame")
	if not (win and win:IsShown()) then return nil end
	local ue, we = N(UIParent:GetEffectiveScale()), N(win:GetEffectiveScale())
	local l, r, b, t = N(win:GetLeft()), N(win:GetRight()), N(win:GetBottom()), N(win:GetTop())
	if not (ue and we and ue > 0 and l and r and b and t) then return nil end
	local k = we / ue
	local ph = UI.PHONE or {}
	local bz, st, hm = N(ph.bezel) or 0, N(ph.status) or 0, N(ph.home) or 0
	local screen = { l = l * k, r = r * k, b = b * k, t = t * k }
	local hand = { l = (l - bz) * k, r = (r + bz) * k, b = (b - bz - hm) * k, t = (t + bz + st) * k }
	return screen, hand, ("%.1f:%.1f:%.1f:%.1f"):format(screen.l, screen.r, screen.b, screen.t)
end

local function clampTo(v, lo, hi) if hi < lo then return (lo + hi) / 2 end return math.max(lo, math.min(hi, v)) end

-- where the card goes at scale s (its centre, UIParent units), or nil when it does not fit there
local function spot(cw, ch, s, screen, hand, sw, sh)
	local w, h = cw * s, ch * s
	-- over the phone's screen
	if w <= screen.r - screen.l - 2 * EDGE and h <= screen.t - screen.b - 2 * EDGE then
		return (screen.l + screen.r) / 2, (screen.b + screen.t) / 2
	end
	local my = clampTo((hand.b + hand.t) / 2, EDGE + h / 2, sh - EDGE - h / 2)
	local mx = clampTo((hand.l + hand.r) / 2, EDGE + w / 2, sw - EDGE - w / 2)
	local fitsH = h <= sh - 2 * EDGE
	local fitsW = w <= sw - 2 * EDGE
	if fitsH and hand.r + EDGE + w <= sw - EDGE then return hand.r + EDGE + w / 2, my end -- right
	if fitsH and hand.l - EDGE - w >= EDGE then return hand.l - EDGE - w / 2, my end -- left
	if fitsW and hand.b - EDGE - h >= EDGE then return mx, hand.b - EDGE - h / 2 end -- below
	if fitsW and hand.t + EDGE + h <= sh - EDGE then return mx, hand.t + EDGE + h / 2 end -- above
	return nil
end

local function placeCard(f)
	if not f or f.wuberMoved then return end
	local screen, hand, sig = phoneBoxes()
	-- (the card's size as layout made it; the screen's from UIParent's top right corner, its bottom left is 0, 0)
	local cw, ch = CARD_W, N(f.wuberCardH) or 300
	local sw, sh = N(UIParent:GetRight()) or 0, N(UIParent:GetTop()) or 0
	local s, x, y = 1, nil, nil
	if screen and sw > 0 and sh > 0 then
		x, y = spot(cw, ch, 1, screen, hand, sw, sh)
		-- none at full size: the largest size (down to MIN_SCALE) that fits one of them
		local try = 0.95
		while not x and try >= MIN_SCALE - 0.001 do
			x, y = spot(cw, ch, try, screen, hand, sw, sh)
			if x then s = try end
			try = try - 0.05
		end
		if not x then -- (a phone bigger than the screen) over its screen, as small as it goes
			s = MIN_SCALE
			x = clampTo((screen.l + screen.r) / 2, EDGE + cw * s / 2, sw - EDGE - cw * s / 2)
			y = clampTo((screen.b + screen.t) / 2, EDGE + ch * s / 2, sh - EDGE - ch * s / 2)
		end
	end
	local key = sig and ("%s:%.0f:%.0f:%.0f:%.0f"):format(sig, cw, ch, sw, sh) or "none"
	if f.wuberPlaced == key then return end
	f.wuberPlaced = key
	if math.abs((N(f:GetScale()) or 1) - s) > 0.001 then
		f:SetScale(s)
		if T.Resized then T.Resized(f) end -- (2.9.0, any size) its labels are fitted again at this size
	end
	f:ClearAllPoints()
	if x then
		f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
	else
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	end
end

-- while it shows: above the window again after the game raised it, and placed again when the window moved or resized
local function watchCard(f)
	local since = 0
	safeScript(f, "OnUpdate", function(self, el)
		since = since + (N(el) or 0)
		if since < 0.1 then return end
		since = 0
		lift(self)
		placeCard(self)
	end)
end
Mod.lift = lift
Mod.placeCard = placeCard
-- (the layout scene console_yd_first and the in-game screen checks) the overlay drawn over the shown card, or nil: its name, strata, level
local STRATA_RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
function Mod.coveredBy(f)
	if not (f and f:IsShown()) then return nil end
	local function key(o) return (STRATA_RANK[o:GetFrameStrata()] or 0) * 100000 + (N(o:GetFrameLevel()) or 0) end
	for _, name in ipairs(LIFT_OVER) do
		local o = rawget(_G, name)
		if type(o) == "table" and o ~= f and type(o.IsVisible) == "function" and o:IsVisible() and key(o) >= key(f) then
			return ("%s %s/%s"):format(name, tostring(o:GetFrameStrata()), tostring(o:GetFrameLevel()))
		end
	end
	return nil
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
	-- the picture slot: only where the page has art (D.SETUP_ART); with none it takes no room
	local art = type(D.SETUP_ART) == "table" and D.SETUP_ART[p and p.id or "start"] or nil
	if type(art) == "string" and art ~= "" then
		f.art.tex:SetTexture(art)
		place(f, f.art, math.floor((CARD_W - ART) / 2), y)
		f.art:Show()
		y = y + ART + 10
	else
		f.art:Hide()
	end
	-- the words of the page
	f.line:SetText(p and p.line or W.L["Welcome! A few little stories show what Wuber does for you while you drive. Your answers are settings you can change later."])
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
		local a = p and p.answers and p.answers[i]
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
	-- the last page: what was chosen, one short line each
	local shownSums = 0
	if p and p.kind == "ready" then
		for _, q in ipairs(list) do
			if q.sum and asked(q) and f.sums[shownSums + 1] then
				shownSums = shownSums + 1
				local fs = f.sums[shownSums]
				fs:SetText(q.sum())
				place(f, fs, PAD, y)
				fs:Show()
				y = y + (N(fs.wuberH) or 18) + 4
			end
		end
		y = y + 8
	end
	for i = shownSums + 1, #f.sums do f.sums[i]:Hide() end
	-- the window page: the grip as the driver window shows it
	if p and p.id == "window" then
		place(f, f.sample, math.floor((CARD_W - (N(f.sample:GetWidth()) or 60)) / 2), y)
		f.sample:Show()
		y = y + SAMPLE_H + 12
	else
		f.sample:Hide()
	end
	-- where it is: the setting in Settings, or the tab
	if p and p.where then
		f.where:SetText(p.where)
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
		-- an info page and the window page go on (Got it, Next); the last page ends (Start driving, or Done)
		local word
		if p.kind == "ready" then word = pending == "open" and W.L["Start driving"] or W.L["Done"]
		elseif p.kind == "info" then word = W.L["Got it"]
		elseif p.kind == "window" then word = W.L["Next"] end
		if word then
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
	f.wuberCardH = y
	lift(f)
	placeCard(f)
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
	f:SetFrameStrata(LIFT_STRATA)
	f:SetFrameLevel(LIFT_FLOOR)
	T.Try(f, "SetToplevel", true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	safeScript(f, "OnDragStart", function(self) if not W.InCombat() then self:StartMoving() end end)
	safeScript(f, "OnDragStop", function(self) self:StopMovingOrSizing() self.wuberMoved = true end)
	f.bg = T.Rounded(f, { 0.07, 0.07, 0.13, 1 }, 16, "BACKGROUND", 0) -- (fully opaque: nothing under it reads through)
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
	f.art = CreateFrame("Frame", nil, f)
	f.art:SetSize(ART, ART)
	f.art.tex = f.art:CreateTexture(nil, "ARTWORK")
	f.art.tex:SetAllPoints(f.art)
	f.art:Hide()
	f.sums = {}
	for i = 1, 6 do f.sums[i] = para(f, "body", "white", INNER) end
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
	safeScript(f.finish, "OnClick", function() go(1) end) -- (past the last page: ends it)
	T.Tip(f.finish, function() return f.finish.label:GetText() end, function() return step(1) == nil and W.L["Ends the setup. Nothing was sent while it was open."] or W.L["One question at a time. Nothing is sent while you answer."] end)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	watchCard(f)
	f:HookScript("OnShow", function()
		if not W.InCombat() and UI and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end)
	f:HookScript("OnHide", function()
		if not W.InCombat() and UI and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end)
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
	f.wuberMoved, f.wuberPlaced = nil, nil
	layout()
	f:Show()
	lift(f)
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
	if not c then return end
	if not D.SetupDue() then
		if c.youDecideHeld then
			c.youDecideHeld = nil
			if type(DR.SetPaused) == "function" then call(DR.SetPaused, false) end
			if type(D.Refresh) == "function" then call(D.Refresh) end
		end
		return
	end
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

---------------------------------------------------------------------------
-- WUBER HOUR 4:15 pop-up card & in-console eligibility (2.9.1)
---------------------------------------------------------------------------

do
	-- (moved whole from UI.Driver.State: its own copies of these, so a call that fails is reported as it was)
	local Char, IsWarlock, N, RaidMode = StateMod.Char, StateMod.IsWarlock, StateMod.N, StateMod.RaidMode
	local call, dr, frameShown, inCombat, safeScript = StateMod.call, StateMod.dr, StateMod.frameShown, StateMod.inCombat, StateMod.safeScript
	local WH_K = { W = 300, PAD = 16, GAP = 8, TOP = 56, BTN_H = 34, LINK_H = 26, MINH = 156, TOP_Y = -120 }
	local whPop
	local whPopLive = false
	local whPopForced = false
	local whFollowHooked = {}

	local function whPopVisible()
		return whPop ~= nil and frameShown(whPop)
	end

	local function frameVisible(f)
		if type(f) ~= "table" then return false end
		if type(f.IsVisible) == "function" then return W.Plain(call(f.IsVisible, f)) == true end
		return frameShown(f)
	end

	local function whConsoleCardVisible()
		local con = type(D.ui) == "table" and D.ui.console or nil
		return type(con) == "table" and frameVisible(con.wuberHourCard) or false
	end

	-- (2.9.1) the Drive console is on screen (it draws its own 4:15 card there, so the standalone pop-up waits)
	local function whConsoleOpen()
		local con = type(D.ui) == "table" and D.ui.console or nil
		if type(con) ~= "table" then return false end
		return frameVisible(con.wuberHourCard) or frameVisible(con.scroll)
	end

	local function whOnTaxi()
		if type(W.OnTaxi) == "function" and call(W.OnTaxi) == true then return true end
		local fn = rawget(_G, "UnitOnTaxi")
		return type(fn) == "function" and W.Plain(call(fn, "player")) == true
	end

	local function whRideActive()
		local okK, Kit = pcall(W.Mod, "UI.Kit")
		if okK and type(Kit) == "table" and type(Kit.rideActive) == "function" and call(Kit.rideActive) == true then
			return true
		end
		local B = W.Booking
		if type(B) == "table" and type(B.State) == "function" then
			local bs = call(B.State)
			if type(bs) == "table" and bs.active then return true end
		end
		return false
	end

	local function whSummonWaiting()
		local SI = rawget(_G, "C_SummonInfo")
		if type(SI) == "table" and (N(call(SI.GetSummonConfirmTimeLeft)) or 0) > 0 then return true end
		local fn = rawget(_G, "GetSummonConfirmTimeLeft")
		return (N(call(fn)) or 0) > 0
	end

	local function whSummoning()
		if type(DR.Busy) == "function" and call(DR.Busy) == true then return true end
		if type(W.incoming) == "table" and #W.incoming > 0 then return true end
		return whSummonWaiting()
	end

	local function whEligible()
		if RaidMode() or D.Role() == "helper" then return false end
		if type(DR.Lock) == "function" and call(DR.Lock) then return false end
		if type(DR.IsCaptain) == "function" and call(DR.IsCaptain) == false then return false end
		local win = type(W.WuberHourWindow) == "function" and W.WuberHourWindow() or nil
		if win ~= "pre" and win ~= "active" then return false end
		local ch = Char()
		if type(ch) ~= "table" or ch.wuberHourAuto == true then return false end
		local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
		if day == nil then return false end
		if ch.wuberHourJoinDay == day or ch.wuberHourSkipDay == day then return false end
		return true
	end

	function D.ShowWuberHourCard()
		if whPopVisible() then return false end
		return whEligible()
	end

	local function hideWhPop()
		whPopForced = false
		if not whPop then return end
		if whPop.sheet and type(whPop.sheet.Close) == "function" then whPop.sheet:Close(true) end
		whPop:Hide()
	end

	function D.WuberHourPopShown()
		return whPopVisible()
	end

	function D.HideWuberHourPop()
		whPopLive = false
		hideWhPop()
	end

	function D.CanShowWuberHourPop()
		if not IsWarlock() then return false end
		if not whEligible() then return false end
		local ch = Char()
		local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
		if type(ch) == "table" and day ~= nil and ch.wuberHourPopDay == day and not whPopLive then return false end
		return true
	end

	local function whInterrupt()
		if inCombat() or (type(W.InCombat) == "function" and call(W.InCombat) == true) then return "combat" end
		local UI = W.UI
		if type(UI) == "table" and type(UI.InCinematic) == "function" and call(UI.InCinematic) == true then return "cinematic" end
		if type(W.InBattleground) == "function" and call(W.InBattleground) == true then return "battleground" end
		if type(W.InInstance) == "function" and call(W.InInstance) == true then return "instance" end
		if whOnTaxi() then return "flight" end
		if whRideActive() then return "ride" end
		if whSummoning() then return "summoning" end
		if whConsoleCardVisible() then return "console" end
		return nil
	end

	function D.WuberHourPopBlock()
		if whConsoleOpen() then return "console" end
		local UI = W.UI
		if type(UI) == "table" and type(UI.MayOpen) == "function" then
			local okGate, gate = UI.MayOpen("wuberHour")
			if gate == "combat" or gate == "cinematic" then return gate end
			if not okGate then
				if type(W.InBattleground) == "function" and call(W.InBattleground) == true then return "battleground" end
				if type(W.InInstance) == "function" and call(W.InInstance) == true then return "instance" end
				return gate or "other"
			end
		elseif inCombat() or (type(W.InCombat) == "function" and call(W.InCombat) == true) then
			return "combat"
		end
		if type(W.InBattleground) == "function" and call(W.InBattleground) == true then return "battleground" end
		if type(W.InInstance) == "function" and call(W.InInstance) == true then return "instance" end
		if whOnTaxi() then return "flight" end
		if whRideActive() then return "ride" end
		if whSummoning() then return "summoning" end
		if type(UI) == "table" and type(UI.ToastShowing) == "function" and call(UI.ToastShowing) == true then
			return "toast"
		end
		if type(UI) == "table" and type(UI.OtherCardUp) == "function" and UI.OtherCardUp("WuberHourCard") then
			return "other"
		end
		return nil
	end

	local function layoutWhPop(c)
		if not c then return nil end
		local innerW = WH_K.W - 2 * WH_K.PAD
		local titleText = W.L["WUBER HOUR at 4:20"]
		local bodyText = W.L["67s summons for an hour, and riders see you first."]
		local joinText = W.L["Join today"]
		local skipText = W.L["Not today"]
		local everyText = W.L["Every day"]

		c.sheet:SetTitle(titleText)
		local titleRoom = WH_K.W - 48 - 56
		local nLines = math.max(1, tonumber((call(c.title.GetNumLines, c.title))) or 1)
		if type(T.ParaLines) == "function" then
			nLines = math.max(nLines, tonumber((call(T.ParaLines, titleText, "heading", "bold", titleRoom))) or 1)
		end
		local titleH = math.max(18, math.ceil(tonumber((call(c.title.GetStringHeight, c.title))) or 18))
		local top = math.max(WH_K.TOP, 17 + math.max(titleH, nLines * 22) + 12)

		c.text:SetPara(bodyText)
		local texth = tonumber(c.text.paraH) or tonumber((call(c.text.GetHeight, c.text))) or 18

		local jNeed = math.ceil((tonumber((call(T.TextWidth, c.joinBtn.label, joinText))) or 70) + WH_K.BTN_H + 8)
		local sNeed = math.ceil((tonumber((call(T.TextWidth, c.skipBtn.label, skipText))) or 70) + WH_K.BTN_H + 8)
		local sideBySide = (jNeed + WH_K.GAP + sNeed) <= innerW
		local btnBlockH
		if sideBySide then
			local halfW = math.floor((innerW - WH_K.GAP) / 2)
			local jw = math.max(halfW, jNeed)
			local sw = math.max(halfW, sNeed)
			if jw + WH_K.GAP + sw > innerW then
				jw = jNeed
				sw = innerW - WH_K.GAP - jw
			end
			c.joinBtn:SetSize(jw, WH_K.BTN_H)
			c.skipBtn:SetSize(sw, WH_K.BTN_H)
			btnBlockH = WH_K.BTN_H
		else
			c.joinBtn:SetSize(innerW, WH_K.BTN_H)
			c.skipBtn:SetSize(innerW, WH_K.BTN_H)
			btnBlockH = WH_K.BTN_H * 2 + WH_K.GAP
		end
		c.joinBtn:SetLabel(joinText)
		c.skipBtn:SetLabel(skipText)

		local eNeed = math.ceil((tonumber((call(T.TextWidth, c.everyDayBtn.label, everyText))) or 60) + WH_K.LINK_H + 16)
		local ew = math.max(110, math.min(innerW, eNeed))
		c.everyDayBtn:SetSize(ew, WH_K.LINK_H)
		c.everyDayBtn:SetLabel(everyText)

		local foot = 14 + btnBlockH + 8 + WH_K.LINK_H + 10
		local h = math.max(WH_K.MINH, top + texth + foot)
		c:SetSize(WH_K.W, h)
		c.sheet:SetSize(WH_K.W, h)
		c.sheet.card:SetSize(WH_K.W, h)
		c.sheet:ClearAllPoints()
		c.sheet:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
		c.sheet.card.topPad = top
		c.sheet.body:ClearAllPoints()
		c.sheet.body:SetPoint("TOPLEFT", c.sheet.card, "TOPLEFT", 0, -top)
		c.sheet.body:SetPoint("BOTTOMRIGHT", c.sheet.card, "BOTTOMRIGHT", 0, foot)
		c.text:ClearAllPoints()
		c.text:SetPoint("TOPLEFT", c.sheet.body, "TOPLEFT", WH_K.PAD, 0)
		c.everyDayBtn:ClearAllPoints()
		c.everyDayBtn:SetPoint("BOTTOM", c.sheet.card, "BOTTOM", 0, 10)
		if sideBySide then
			c.joinBtn:ClearAllPoints()
			c.joinBtn:SetPoint("BOTTOMLEFT", c.sheet.card, "BOTTOMLEFT", WH_K.PAD, 10 + WH_K.LINK_H + 8)
			c.skipBtn:ClearAllPoints()
			c.skipBtn:SetPoint("BOTTOMRIGHT", c.sheet.card, "BOTTOMRIGHT", -WH_K.PAD, 10 + WH_K.LINK_H + 8)
		else
			c.skipBtn:ClearAllPoints()
			c.skipBtn:SetPoint("BOTTOMLEFT", c.sheet.card, "BOTTOMLEFT", WH_K.PAD, 10 + WH_K.LINK_H + 8)
			c.joinBtn:ClearAllPoints()
			c.joinBtn:SetPoint("BOTTOMLEFT", c.skipBtn, "TOPLEFT", 0, WH_K.GAP)
		end
		return WH_K.W, h
	end

	local function placeWhPop(c)
		local w, h = layoutWhPop(c)
		local okWN, WN = pcall(W.Mod, "UI.WhatsNew")
		if okWN and type(WN) == "table" and type(WN.PlaceBeside) == "function" then
			return WN.PlaceBeside(c, w, h, WH_K.TOP_Y)
		end
		c:ClearAllPoints()
		c:SetPoint("TOP", UIParent, "TOP", 0, WH_K.TOP_Y)
		return true
	end

	local function hookWhFollow()
		local okK, Kit = pcall(W.Mod, "UI.Kit")
		local ui = okK and type(Kit) == "table" and Kit.ui or nil
		if type(ui) ~= "table" then return end
		local function again()
			if whPopVisible() then
				W.Safe("wuberHourPop", function()
					if not placeWhPop(whPop) and not whPopForced then hideWhPop() end
				end)
			end
		end
		local ph = type(ui.phone) == "table" and ui.phone or {}
		local list = { ui.top, ui.phone, ph.status, ph.island }
		for i = 1, 4 do
			local f = list[i]
			if type(f) == "table" and not whFollowHooked[f] and type(f.HookScript) == "function" then
				whFollowHooked[f] = true
				call(f.HookScript, f, "OnDragStop", again)
			end
		end
		local win = ui.win
		if type(win) == "table" and not whFollowHooked[win] and type(win.HookScript) == "function" then
			whFollowHooked[win] = true
			call(win.HookScript, win, "OnSizeChanged", again)
			call(win.HookScript, win, "OnShow", function()
				hookWhFollow()
				again()
			end)
		end
	end

	local function finishWhPop(fn)
		if not whPopVisible() then return end
		whPopLive = false
		hideWhPop()
		if type(fn) == "function" then call(fn) end
		if D.ui and type(D.Refresh) == "function" then D.Refresh(true) end
	end

	local function onWhJoin()
		finishWhPop(function() dr("WuberHourJoinToday") end)
	end

	local function onWhSkip()
		finishWhPop(function() dr("WuberHourSkipToday") end)
	end

	local function onWhEveryDay()
		finishWhPop(function() dr("WuberHourSetAuto", true) end)
	end

	local function buildWhPop()
		if whPop then return whPop end
		local c = CreateFrame("Frame", "WuberHourCard", UIParent)
		c:SetFrameStrata("FULLSCREEN_DIALOG")
		c:SetSize(WH_K.W, WH_K.MINH)
		c:SetClampedToScreen(true)
		local sc = T.SheetCard(c, WH_K.W, WH_K.MINH, "")
		sc:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
		c.sheet = sc
		-- Wuber-branded rounded gold edge (matches T.SheetCard radius 14) and untouched Wuber crest logo
		local edge = T.Rounded(sc.card, "gold", 14, "BACKGROUND", 1)
		for _, t in pairs(edge.parts) do t:SetTexture(T.MEDIA .. "rounded_edge") end
		sc.card.edge = edge
		c.edge = edge
		local topLayer = sc.card.top or sc.card
		local logo = type(T.Tex) == "function" and T.Tex(topLayer, "crest", "ARTWORK", 1) or topLayer:CreateTexture(nil, "ARTWORK", nil, 1)
		if logo then
			if type(T.Tex) ~= "function" and logo.SetTexture then
				pcall(logo.SetTexture, logo, (T.MEDIA or "Interface\\AddOns\\Wuber\\Media\\") .. "crest")
			end
			logo:SetSize(24, 24)
			logo:SetPoint("TOPLEFT", sc.card, "TOPLEFT", WH_K.PAD, -14)
		end
		c.logo = logo
		sc.title:ClearAllPoints()
		sc.title:SetPoint("TOPLEFT", sc.card, "TOPLEFT", 48, -17)
		sc.title:SetPoint("RIGHT", sc.card, "RIGHT", -56, 0)
		sc.title:SetWordWrap(true)
		c.title, c.close = sc.title, sc.close
		c.text = T.Para(sc.body, "sub", "white", WH_K.W - 2 * WH_K.PAD)
		c.joinBtn = T.Pill(topLayer, W.L["Join today"], "primary", 130, WH_K.BTN_H)
		c.skipBtn = T.Pill(topLayer, W.L["Not today"], "dark", 130, WH_K.BTN_H)
		c.everyDayBtn = T.Pill(topLayer, W.L["Every day"], "ghost", 140, WH_K.LINK_H)
		T.Tip(c.joinBtn, W.L["Join today"], W.L["67s summons for an hour, and riders see you first."])
		T.Tip(c.skipBtn, W.L["Not today"], W.L["Not today"])
		T.Tip(c.everyDayBtn, W.L["Every day"], W.L["Every day"])
		safeScript(c.joinBtn, "OnClick", onWhJoin)
		safeScript(c.skipBtn, "OnClick", onWhSkip)
		safeScript(c.everyDayBtn, "OnClick", onWhEveryDay)
		T.Press(c.close)
		safeScript(c.close, "OnClick", onWhSkip)
		T.Tip(c.close, W.L["Close"], W.L["Not today"])
		sc:HookScript("OnHide", function() c:Hide() end)
		c:HookScript("OnHide", function()
			if not inCombat() and W.UI and W.UI.SyncSecure then W.Safe("secure", W.UI.SyncSecure) end
		end)
		c:Hide()
		whPop = c
		return c
	end

	function D.WuberHourPopCard()
		return whPop or buildWhPop()
	end

	function D.ShowWuberHourPop(force)
		local c = buildWhPop()
		if not placeWhPop(c) then
			if not force then
				hideWhPop()
				return false
			end
			c:ClearAllPoints()
			c:SetPoint("TOP", UIParent, "TOP", 0, WH_K.TOP_Y)
		end
		whPopForced = force == true
		if not force then
			whPopLive = true
			local ch = Char()
			local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
			if type(ch) == "table" and day ~= nil then ch.wuberHourPopDay = day end
		end
		hookWhFollow()
		if not c:IsShown() then
			c.sheet:Open()
			c:Show()
		end
		if whConsoleCardVisible() and D.ui and type(D.Refresh) == "function" then D.Refresh(true) end
		if type(W.After) == "function" then
			W.After(0, function()
				if whPopVisible() then W.Safe("wuberHourPop", placeWhPop, whPop) end
			end)
		end
		return true
	end

	function D.CheckWuberHourPop()
		if not D.CanShowWuberHourPop() then
			whPopLive = false
			if whPopVisible() and not whPopForced then
				hideWhPop()
				if D.ui and type(D.Refresh) == "function" then D.Refresh(true) end
			end
			return false
		end
		if whPopVisible() then
			if not whPopForced and (whInterrupt() or not placeWhPop(whPop)) then
				hideWhPop()
				return false
			end
			return true
		end
		if D.WuberHourPopBlock() then
			return false
		end
		return D.ShowWuberHourPop(false)
	end

	local function whGameHid()
		if whPopVisible() and not whPopForced then
			hideWhPop()
		end
	end

	local function whWakeIfDue()
		if not whPopVisible() and type(D.CanShowWuberHourPop) == "function" and D.CanShowWuberHourPop()
			and type(D.CheckWuberHourPop) == "function" then
			D.CheckWuberHourPop()
		end
	end

	W.Listen("WUBER_HOUR_DUE", function() D.CheckWuberHourPop() end)

	-- the pop-up's answer to each event; UI.Driver.State registers them, where they always stood in each event's order
	local on = {}
	Mod.wuberHourOn = on
	on.PLAYER_REGEN_DISABLED = whGameHid
	on.PLAYER_REGEN_ENABLED = whWakeIfDue
	on.MAYOPEN_CLOSED = function(reason)
		if reason == "cinematic" or reason == "combat" then whGameHid() end
	end
	on.PLAYER_CONTROL_LOST = function()
		if whOnTaxi() then whGameHid() end
	end
	on.ZONE_CHANGED_NEW_AREA = function()
		if (type(W.InInstance) == "function" and call(W.InInstance) == true)
			or (type(W.InBattleground) == "function" and call(W.InBattleground) == true) then
			whGameHid()
		else
			whWakeIfDue()
		end
	end
	on.PLAYER_ENTERING_WORLD = function()
		if whPopVisible() and not whPopForced and (not D.CanShowWuberHourPop() or whInterrupt()) then
			whGameHid()
		else
			whWakeIfDue()
		end
	end
	on.RIDE = function()
		if whPopVisible() and whRideActive() then
			whGameHid()
		elseif not whRideActive() then
			whWakeIfDue()
		end
	end
	on.DRIVE = function()
		if whPopVisible() and not whPopForced then
			if not D.CanShowWuberHourPop() then
				whPopLive = false
				hideWhPop()
			elseif whSummoning() then
				whGameHid()
			end
		else
			whWakeIfDue()
		end
	end
	on.DRIVE_MODE = function()
		if whPopVisible() and not whPopForced and not D.CanShowWuberHourPop() then
			whPopLive = false
			hideWhPop()
		else
			whWakeIfDue()
		end
	end
	on.SETTINGS = function(key)
		if key == "wuberHourAuto" or key == "drive" then
			if whPopVisible() and not whPopForced and not D.CanShowWuberHourPop() then
				whPopLive = false
				hideWhPop()
			else
				whWakeIfDue()
			end
		end
	end
end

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
	f.wuberMoved, f.wuberPlaced = nil, nil
	layout()
	f:Show()
	lift(f)
	return true
end
function Mod.tourHide()
	if card then card:Hide() end
	page, pending = 0, nil
end
