-- Module: UI.Driver.Decide
-- Purpose: (2.8.0) "You Drive, You Decide": a short first-time setup for drivers, a little roleplay quiz, ONE story a page:
--   whisper back to public requests, also answer Mage portal requests, invite riders who whisper, offers below the
--   driver's price, what to do with a rider who leaves without paying, what a summon needs (two clickers) and where they
--   come from (two info pages), what to do while the clickers are offline, where the driver window goes (its drag grip),
--   and a last page that lists what was chosen. Each question page shows the answers with today's default marked
--   "(recommended)" and the player's current choice in violet, a small Back, the page count and the setting's exact name in
--   Settings (or the tab to find an info page in). An answer sets the same setting Settings does (DR.SetOpt plus
--   the SETTINGS event), so there is one source of truth. The first page has Start and "Skip: I'm happy with the
--   defaults"; the x counts as Skip. Once per character (W.Char().youDecide = D.SETUP_VERSION); drivers who drove before
--   the update see it once too. Nothing is sent while it shows: the first Open waits until it ends (then driving
--   starts), and a driver who is already open when it comes (after a login, or "Run the setup again") is paused until
--   then (W.Char().youDecideHeld, so a logout keeps it right).
--   Also the WUBER HOUR 4:15 pop-up card (2.9.1): when it may come, the card, its three answers.
--   (3.0.0) Both are cards beside the window (UI.Float), drawn from plain data (Mod.Data), and every click is a named act
--   (Mod.Acts) that carries what was drawn: an answer for a page that is no longer shown does nothing.
-- API: D.SetupDue, D.ShowSetup, D.SetupShown, D.SetupDone, D.SetupPage, D.SETUP_VERSION, D.SETUP_ART, D.ShowWuberHourCard,
--   D.CanShowWuberHourPop, D.WuberHourPopBlock, D.WuberHourPopCard, D.WuberHourPopShown, D.ShowWuberHourPop, D.HideWuberHourPop,
--   D.CheckWuberHourPop; Mod.Data({ view = "setup" or "hour" }, out), Mod.Kept (what each shows now), Mod.Acts
-- Internals: pages, asked, resolve, step; finish, hold, atLogin; refit (its width and the height of its
--   tallest page), stand (its place, one for all pages: where the player dragged it, over the phone's screen where there is no
--   room beside it, else UI.Float's own); Mod.tourShow, Mod.tourHide, Mod.coveredBy (the layout
--   scenes, the in-game screen checks); wuberHourOn (event -> the pop-up's handler, called by UI.Driver.State)
-- Uses: UI.Driver.State, UI.Driver.Screens
-- Later: UI.Driver.State (D.SetOnline, D.Role, D.Refresh at run time), Drive.Service (DR.SetOpt, DR.SetPaused,
--   DR.IsPaused, DR.IsOpen, DR.WuberHourJoinToday, DR.WuberHourSkipToday, DR.WuberHourSetAuto), Drive.Core (DR.OPT_DEFAULTS),
--   UI.Settings.Panel (UI.UpdateSettings at run time), UI.Kit (UI.Float, UI.Act, UI.MayOpen, UI.OtherCardUp, UI.ToastShowing,
--   UI.InCinematic, rideActive, rectOf, hits, strataRank, ScreenOrigin)
-- Events: listens Listen SETTINGS, Listen WUBER_HOUR_DUE, Listen WINDOW_DRAG, login; fires SETTINGS (drive.<key>, as Settings does)
-- Standalone: no
-- Test: tests/youdecide/you_decide_test.lua, tests/youdecide/over_drive_tab_test.lua, tests/wuberhour/wuberhour_test.lua,
--   tests/v3_decide/data_test.lua, tests/v3_decide/acts_test.lua, tests/v3_decide/draw_test.lua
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

D.SETUP_VERSION = 1
-- page id ("start": the first page) -> texture path (Wuber/Media/drive/<page id>.tga, 128 x 128, made by
-- tools/art/make_drive_art.py). A page without one has no picture and no gap.
D.SETUP_ART = D.SETUP_ART or {}
for _, id in ipairs({ "start", "reply", "portals", "invite", "price", "leavers", "clickers-what", "clickers-where",
	"clickers-none", "window", "ready" }) do
	D.SETUP_ART[id] = D.SETUP_ART[id] or (T.MEDIA .. "drive\\" .. id)
end

local function opts()
	local o = type(DR.opts) == "function" and DR.opts() or nil
	return type(o) == "table" and o or {}
end

local function defaults() return type(DR.OPT_DEFAULTS) == "table" and DR.OPT_DEFAULTS or {} end

local function now() return type(GetTime) == "function" and N(GetTime()) or 0 end

local function today() return type(W.RealmDay) == "function" and W.RealmDay() or nil end

-- What each of the two shows now: the argument of its Mod.Data. Only the acts and the code under [end] change it.
--   setup  on, page ("start" or a page's id), since (when that page came), open (an Open waits for the end) and wait (its
--          waitCrew: the Clickers tab's "I need clickers"), tour (a screen check asked for this very page)
--   hour   on, day (the realm day it asks about), live (it came by itself today: after a fight it may come back), forced
Mod.Kept = { setup = { view = "setup", page = "start", since = 0 }, hour = { view = "hour" } }

-- draws the setup or the pop-up again, or puts it away (set by the drawing below)
local redraw = {}
local function again(view)
	if redraw[view] then redraw[view]() end
end

-- [data]

-- "Riders who leave without paying", read as Settings' three-way choice does
local function leaversNow(o)
	return o.autoBlock ~= true and "off" or (o.tellBlocked == true and "tell" or "quiet")
end

local function onOff(key)
	return function() return opts()[key] ~= false end, function() return defaults()[key] ~= false end
end

-- The pages, in the language shown now: ten little stories, ONE a page. Each: id, kind ("ask": answers that set a
-- setting; "info": words and a Got it; "window": the grip and a Next; "ready": what was chosen, then the end), the story
-- line, an optional note, the words that say where it is (where: a tab, or "Change this any time in Settings: <name>"),
-- and for an ask page its answers (value, words, the words marked "(recommended)" for today's default) and how to read and
-- default the setting (SET, in the acts, sets it). "portals" only while Wuber whispers back (Settings greys it then too).
-- sum(): the line the last page shows for the page's setting.
local function ansRow(v, word) return { v, word, W.Lf("%s (recommended)", word) } end -- (a Row of the answers: drawn on a pill that sizes itself)
local function yesNo(v) return v and W.L["Yes"] or W.L["No"] end -- (drawn in the last page's rows of words, which wrap)
local function pages()
	local reply, replyDef = onOff("autoReply")
	local portals, portalsDef = onOff("answerPortals")
	local invite, inviteDef = onOff("autoInvite")
	local price, priceDef = onOff("skipLowOffers")
	-- (the setting's name on a line of its own, whole, as it is written in Settings)
	local function ownLine(words) return (words:gsub(" +\n", "\n")) end
	local inSettings = function(name) return ownLine(W.Lf("Change this any time in Settings: %s", "\n" .. name)) end
	-- (a row only Advanced mode shows: Settings, Driving's Advanced part, UI.Settings.Panel's driveAdv)
	local inAdvanced = function(name) return ownLine(W.Lf("Change this any time in Settings (Advanced): %s", "\n" .. name)) end
	local driveTab = W.Lf("Find this in the %s tab.", W.L["Drive"])
	return {
		{ id = "reply", kind = "ask", line = W.L["Bramble shouts in Trade: 'LF summon to Booty Bay!' You summon there. Should Wuber whisper Bramble for you?"],
			where = inAdvanced(W.L["Whisper back to public requests"]), get = reply, default = replyDef,
			sum = function() return W.Lf("Whisper back: %s", yesNo(reply())) end,
			answers = { ansRow(true, W.L["Yes, whisper Bramble"]), ansRow(false, W.L["No, I'll answer myself"]) } },
		{ id = "portals", kind = "ask", needs = "autoReply",
			line = W.L["Tansy asks: 'Any Mage port to Ironforge?' You can summon her there. Offer her a summon instead?"],
			where = inAdvanced(W.L["Also answer portal requests"]), get = portals, default = portalsDef,
			sum = function() return W.Lf("Portal requests: %s", yesNo(portals())) end,
			answers = { ansRow(true, W.L["Yes, offer a summon"]), ansRow(false, W.L["No, only summon requests"]) } },
		{ id = "invite", kind = "ask", line = W.L["Grimble whispers you: 'Summon to Gadgetzan please!' Invite Grimble for you?"],
			where = inSettings(W.L["Invite riders who whisper me"]), get = invite, default = inviteDef,
			sum = function() return W.Lf("Invite riders: %s", yesNo(invite())) end,
			answers = { ansRow(true, W.L["Yes, invite Grimble"]), ansRow(false, W.L["No, I'll invite myself"]) } },
		-- (Drive.Careful: with it on, a request naming a price below the driver's own is not answered or invited; off, it is
		-- answered at the driver's own price unless "Lowest price I accept" is set)
		{ id = "price", kind = "ask", line = W.L["Parsnip the Mage offers 50s for your 1g ride. Should Wuber skip offers like that?"],
			note = W.Lf("Answered riders are asked your own price. To take less, set %s.", W.L["Lowest price I accept"]),
			where = inAdvanced(W.L["Skip requests that offer less than my price"]), get = price, default = priceDef,
			sum = function() return W.Lf("Offers below my price: %s", price() and W.L["Skipped"] or W.L["Answered at my price"]) end,
			answers = { ansRow(true, W.L["Yes, skip offers below my price"]), ansRow(false, W.L["No, answer anyway at my price"]) } },
		{ id = "leavers", kind = "ask", line = W.L["Wick takes your summon and runs off without paying. What now?"],
			note = W.L["This is Wuber's own block list, not the game's ignore list. Every block shows Undo."],
			where = inAdvanced(W.L["Riders who leave without paying"]),
			get = function() return leaversNow(opts()) end, default = function() return leaversNow(defaults()) end,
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

-- which page of the list is shown: the one kept, or the next one still asked (whispering back can be switched off in Settings
-- while the page about portals is up). tour: the very page, asked or not. 0: the first page
local function resolve(list, id, tour)
	for i, p in ipairs(list) do
		if p.id == id then
			while not tour and not asked(list[i]) do i = i + 1 end -- (the last page is always asked)
			return i
		end
	end
	return 0
end

-- the next (dir 1) or previous (dir -1) page asked from page i; 0 is the first page, nil past the last
local function step(list, i, dir)
	i = i + dir
	while i >= 1 and i <= #list and not asked(list[i]) do i = i + dir end
	if i < 1 then return 0 end
	return list[i] and i or nil
end

-- the buttons' tooltips
local Tip = {}
function Tip.go() return W.L["One question at a time. Nothing is sent while you answer."] end
function Tip.skip() return W.L["Keeps every setting as it is now. Run the setup again any time from Settings, Driving."] end
function Tip.answer() return W.L["Wuber sets this for you. Change it any time in Settings."] end
function Tip.back() return W.L["The page before. Your answers are kept."] end
function Tip.over() return W.L["Ends the setup. Nothing was sent while it was open."] end
function Tip.pass() return W.L["Your own price today. Wuber asks again tomorrow."] end
function Tip.every() return W.L["On: join WUBER HOUR every day from 16:20 to 17:19 realm time. Your fare caps at 67s during the hour and returns to your normal price at 17:20. Off: stay at your normal price unless you join for today."] end

-- arg: { page, open, tour }. out: page, step ("3 of 10") and at (0 to 1), art, line, note, where, grip (the window's grip is shown),
-- answers (offers; the current one violet), sums (what was chosen, on the last page), and the buttons start, skip, back, go
local function setupData(arg, out)
	local list = pages()
	local i = resolve(list, arg.page, arg.tour)
	local p = list[i]
	local id = p and p.id or "start"
	out.page, out.art = id, type(D.SETUP_ART) == "table" and D.SETUP_ART[id] or nil
	out.line = p and p.line or W.L["Welcome! A few little stories show what Wuber does for you while you drive. Your answers are settings you can change later."]
	out.note, out.where, out.grip = p and p.note, p and p.where, id == "window"
	out.step, out.at, out.answers, out.sums, out.start, out.skip, out.back, out.go = nil, nil, {}, {}, nil, nil, nil, nil
	if not p then
		out.start = { label = W.L["Start"], act = "next", arg = { page = id }, tip = Tip.go() }
		out.skip = { label = W.L["Skip: I'm happy with the defaults"], act = "skip", tip = Tip.skip() }
		return out
	end
	local n, of = 0, 0
	for k, q in ipairs(list) do
		if asked(q) then
			of = of + 1
			if k <= i then n = of end
		end
	end
	out.step, out.at = W.Lf("%d of %d", n, of), n / of
	local mine, usual = p.get and p.get(), p.default and p.default()
	for k, a in ipairs(p.answers or {}) do
		out.answers[k] = { label = a[1] == usual and a[3] or a[2], style = a[1] == mine and "violet" or "dark", act = "answer",
			arg = { page = id, value = a[1] }, tip = Tip.answer() }
	end
	if p.kind == "ready" then
		for _, q in ipairs(list) do
			if q.sum and asked(q) then out.sums[#out.sums + 1] = q.sum() end
		end
	end
	out.back = { label = W.L["Back"], act = "back", arg = { page = id }, tip = Tip.back() }
	local word, tip
	if p.kind == "ready" then
		word, tip = arg.open and W.L["Start driving"] or W.L["Done"], Tip.over()
	elseif p.kind == "info" then word, tip = W.L["Got it"], Tip.go()
	elseif p.kind == "window" then word, tip = W.L["Next"], Tip.go() end
	if word then out.go = { label = word, act = "next", arg = { page = id }, tip = tip } end
	return out
end

-- arg: { day }. out: title, text and the buttons join, skip, every
local function hourData(arg, out)
	local a = { day = arg.day }
	out.title, out.text = W.L["WUBER HOUR at 4:20"], W.L["67s summons for an hour, and riders see you first."]
	out.join = { label = W.L["Join today"], act = "join", arg = a, tip = out.text }
	out.skip = { label = W.L["Not today"], act = "pass", arg = a, tip = Tip.pass() }
	out.every = { label = W.L["Every day"], act = "every", arg = a, tip = Tip.every() }
	return out
end

local VIEWS = { setup = setupData, hour = hourData }
function Mod.Data(arg, out) return VIEWS[arg.view](arg, out or {}) end

-- [acts]
-- They answer true, or false and why: "gone" (it is no longer up), "changed" (another page, or another day, is shown than the
-- one that was drawn), "early" (the second click of a double click, on a page nobody can have read yet).

local Acts = {}
Mod.Acts = Acts
local EARLY = 0.3

-- the same as Settings' setOpt (UI.Settings.Rows): the saved option, then the SETTINGS event its rows follow
local function setOpt(key, v)
	if type(DR.SetOpt) == "function" then
		call(DR.SetOpt, key, v)
	else
		opts()[key] = v
	end
	W.Fire("SETTINGS", "drive." .. key)
end
local function setter(key) return function(v) setOpt(key, v and true or false) end end
local SET = { reply = setter("autoReply"), portals = setter("answerPortals"), invite = setter("autoInvite"), price = setter("skipLowOffers"),
	["clickers-none"] = setter("clickersOffline"),
	leavers = function(v)
		setOpt("autoBlock", v == "tell" or v == "quiet")
		if v == "tell" or v == "quiet" then setOpt("tellBlocked", v == "tell") end
	end }

-- a driver paused for the setup takes riders again
local function letGo(c)
	if not (c and c.youDecideHeld) then return end
	c.youDecideHeld = nil
	if type(DR.SetPaused) == "function" then call(DR.SetPaused, false) end
	if type(D.Refresh) == "function" then call(D.Refresh) end
end

-- the setup ends (Skip, the x, the last page): seen, saved; a driver paused for it takes riders again; the Open that
-- waited goes ahead
local function finish()
	local c, k = Char(), Mod.Kept.setup
	if c then c.youDecide = D.SETUP_VERSION end
	local open, wait = k.open, k.wait
	k.on, k.page, k.open, k.wait, k.tour = nil, "start", nil, nil, nil
	again("setup")
	letGo(c)
	if type(UI.UpdateSettings) == "function" then pcall(UI.UpdateSettings) end
	if open and type(D.SetOnline) == "function" then D.SetOnline(true, wait) end
	return true
end

-- the click belongs to the page that is shown: the list of pages and its number there, or nil and why not
local function here(arg)
	local k = Mod.Kept.setup
	if not k.on then return nil, "gone" end
	local list = pages()
	local i = resolve(list, k.page, k.tour)
	if (list[i] and list[i].id or "start") ~= arg.page then
		again("setup")
		return nil, "changed"
	end
	if now() - k.since < EARLY then return nil, "early" end
	return list, i
end

local function turn(list, i, dir)
	local to = step(list, i, dir)
	if not to then return finish() end
	local k = Mod.Kept.setup
	k.page, k.since, k.tour = to == 0 and "start" or list[to].id, now(), nil
	again("setup")
	return true
end

function Acts.next(arg)
	local list, i = here(arg)
	if not list then return false, i end
	return turn(list, i, 1)
end

function Acts.back(arg)
	local list, i = here(arg)
	if not list then return false, i end
	return turn(list, i, -1)
end

-- an answer: the same setting Settings sets, then the next page
function Acts.answer(arg)
	local list, i = here(arg)
	if not list then return false, i end
	if not SET[arg.page] then return false, "changed" end
	SET[arg.page](arg.value)
	return turn(list, i, 1)
end

function Acts.skip()
	if not Mod.Kept.setup.on then return false, "gone" end
	return finish()
end

-- the pop-up's three answers: it goes away first, the answer is given once
local function hourAct(name, ...)
	local rest = { ... }
	return function(arg)
		local k = Mod.Kept.hour
		if not k.on then return false, "gone" end
		k.on, k.live, k.forced = nil, nil, nil
		again("hour")
		local same = arg.day == today()
		if same then dr(name, unpack(rest)) end
		if D.ui and type(D.Refresh) == "function" then D.Refresh(true) end
		if not same then return false, "changed" end
		return true
	end
end
Acts.join, Acts.pass, Acts.every = hourAct("WuberHourJoinToday"), hourAct("WuberHourSkipToday"), hourAct("WuberHourSetAuto", true)

-- [draw]

local LIFT_OVER = { "WuberFrame", "WuberDriveButton", "WuberDriveMini", "WuberGoButton" } -- the overlays the setup goes above
local SETUP_W, SMALL_W, HOUR_W = 440, 312, 380 -- (440: the longest answer stands on one line in English; 312: over the phone's own screen, 328 wide on the smallest display, or where only so much is left beside it)
local ART, CREST = 96, 56
local EDGE = 12 -- from the phone and the screen's edge
local SETUP = { "page", "step", "at", "art", "line", "note", "where", "grip" }
local HOUR = { "title", "text" }

-- the grip as the driver window draws it (UI.Driver.Mini): six dots on a raised pill
local function buildGrip(parent)
	local s = CreateFrame("Frame", nil, parent)
	s:SetSize(28, 32)
	s.fill = T.Rounded(s, "raised", 8, "BACKGROUND", 0)
	for i = 0, 5 do
		local d = T.Circle(s, 4, "quiet", "ARTWORK")
		d:SetPoint("CENTER", s, "CENTER", (i % 2 == 0) and -4 or 4, 8 - math.floor(i / 2) * 8)
	end
	return s
end

-- a little air under the last words: the scrolling part ends there, and would cut the tails of their letters
local function rest(col)
	local air = CreateFrame("Frame", nil, col.body)
	air:SetSize(1, T.Look("gap.usual"))
	col:Add(air, { gap = 0 })
end

-- a slot button over the page is laid again when a card comes or goes (UI.Cover does it for every UI.Float, once it is there)
local function sync()
	if type(UI.Cover) ~= "function" and not W.InCombat() and type(UI.SyncSecure) == "function" then W.Safe("secure", UI.SyncSecure) end
end

-- UIParent's size and where its lower left corner is, in its units
local function ground()
	local ox, oy = W.Mod("UI.Kit").ScreenOrigin()
	local ue = N(UIParent:GetEffectiveScale()) or 1
	return N(UIParent:GetWidth()) or 0, N(UIParent:GetHeight()) or 0, ox / ue, oy / ue
end

-- the Wuber window's screen and its handset (bezel, status bar, home strip), from that corner; nil while it is shut
local function phoneBoxes()
	local win = UI and UI.state and UI.state.win or rawget(_G, "WuberFrame")
	if not (win and win:IsShown()) then return nil end
	local ue, we = N(UIParent:GetEffectiveScale()), N(win:GetEffectiveScale())
	local l, r, b, t = N(win:GetLeft()), N(win:GetRight()), N(win:GetBottom()), N(win:GetTop())
	if not (ue and we and ue > 0 and l and r and b and t) then return nil end
	local k = we / ue
	local ph = UI.PHONE or {}
	local bz, st, hm = N(ph.bezel) or 0, N(ph.status) or 0, N(ph.home) or 0
	local _, _, ox, oy = ground()
	local screen = { l = l * k - ox, r = r * k - ox, b = b * k - oy, t = t * k - oy }
	local hand = { l = (l - bz) * k - ox, r = (r + bz) * k - ox, b = (b - bz - hm) * k - oy, t = (t + bz + st) * k - oy }
	return screen, hand
end

local function besidePhone(hand, wide, sw) return not hand or hand.r + EDGE + wide <= sw or hand.l - EDGE - wide >= 0 end
-- how wide the setup is: the wide one where that has room beside the phone (or the phone is shut)
local function setupWidth()
	local _, hand = phoneBoxes()
	return besidePhone(hand, SETUP_W, (ground())) and SETUP_W or SMALL_W
end

-- does it lie over the big button, the small console or Post advert (one that came or moved after the setup did)?
local function overButton(c)
	local Kit = W.Mod("UI.Kit")
	local mine = Kit.rectOf(c)
	for i = 2, #LIFT_OVER do
		local o = rawget(_G, LIFT_OVER[i])
		if mine and type(o) == "table" and type(o.IsVisible) == "function" and o:IsVisible() and Kit.hits(mine, Kit.rectOf(o) or {}) then return true end
	end
	return false
end

local function within(v, most) return math.max(0, math.min(v, most)) end

-- where the setup stands (left, bottom). Its place is chosen once, with room for its tallest page (c.tall, see buildSetup), and
-- its left and top edge stay there from page to page. It looks again only when the window came, went or moved, or a button came
-- under it. nil: UI.Float finds the place, beside the window; where the phone leaves no room at its sides: whole over the phone's
-- screen, never across the phone's edge. Dragged: the left and top edge it was dragged to, moved only as far as the screen asks
local refit
local function stand(c)
	local sw, sh, ox, oy = ground()
	if c.dragged then return within(c.dragged[1], sw - c.wide), within(c.dragged[2] - c.tall, sh - c.tall) end
	local screen, hand = phoneBoxes()
	local mark = ("%.0f %.0f"):format(sw, sh)
	if hand then mark = ("%s %.0f %.0f %.0f %.0f"):format(mark, hand.l, hand.r, hand.b, hand.t) end
	if c.open and mark == c.mark and not overButton(c) then return c:GetLeft() - ox, c:GetTop() - oy - c.tall end
	c.mark = mark
	if c.open and setupWidth() ~= c.wide then W.After(0, function() if c.open and not c.dragged then refit(c) end end) end
	if besidePhone(hand, c.wide, sw) then return nil end
	return (screen.l + screen.r - c.wide) / 2, math.max(EDGE, (screen.b + screen.t - c.tall) / 2)
end

-- what this screen changes on a shared card: fill whole, edge as strong at the foot as at the top. Asked again with each theme
local function dress(c, paint)
	paint()
	T.OnTheme(c, paint)
end

local setup
local function buildSetup()
	if setup then return setup end
	local c = UI.Float("WuberYouDecide", { near = "window", at = stand, width = SETUP_W, title = W.L["You Drive, You Decide"],
		closeTip = W.L["The same as Skip: what you answered is kept, the rest stays as it is."],
		onClose = function(byPlayer)
			if byPlayer then return UI.Act(Mod, "skip") end
			Mod.Kept.setup.on = nil
		end })
	-- fully opaque, also over the Drive page (UI.Float's own fill is a little see-through)
	c.bg = c.card.surface.fill
	dress(c, function() c.bg:SetColor(T.Look("float.fill"), 1) end)
	-- UI.Float looks for a place for a card of c.tall: that of the tallest page, whichever is up. The last thing it sizes is c.card
	local setSize = c.card.SetSize
	function c.card.SetSize(self, w, h)
		setSize(self, w, h)
		c.tall = c.dragged and h or math.max(h, c.room or 0)
	end
	c.close = c.x
	-- over everything that is not a tooltip, as it was always (a driver is paused until it is answered): UI.Float asks for the layer
	-- above what it knows to be under it, and nothing lower is taken here
	local setStrata, Kit = c.SetFrameStrata, W.Mod("UI.Kit")
	function c.SetFrameStrata(self, strata)
		if Kit.strataRank(strata) < Kit.strataRank("FULLSCREEN_DIALOG") then strata = "FULLSCREEN_DIALOG" end
		setStrata(self, strata)
	end
	c:SetMovable(true)
	c:RegisterForDrag("LeftButton")
	safeScript(c, "OnDragStart", function(self) if not W.InCombat() then self:StartMoving() end end)
	safeScript(c, "OnDragStop", function(self)
		self:StopMovingOrSizing()
		local _, _, ox, oy = ground()
		self.dragged = { self:GetLeft() - ox, self:GetTop() - oy }
		self.tall = self:GetHeight()
	end)
	c:HookScript("OnShow", sync)
	c:HookScript("OnHide", sync)

	local col = c.column
	local body, foot = col.body, col.foot
	c.bar = T.Bar(body, 100, 4)
	c.count = T.Text(body, "caption", "quiet", "RIGHT", "medium")
	c.head = col:Row({ c.bar, c.count }, { fill = c.bar })
	col:Add(c.head)
	c.art = CreateFrame("Frame", nil, body)
	c.art:SetSize(ART, ART)
	c.art.tex = c.art:CreateTexture(nil, "ARTWORK")
	c.art.tex:SetAllPoints(c.art)
	col:Add(col:Row({ c.art }, { align = "CENTER" }), { gap = "gap.big" })
	c.line = T.Text(body, "body", "white", "CENTER", "medium")
	col:Add(c.line, { gap = "gap.big" })
	c.note = T.Text(body, "caption", "quiet", "CENTER")
	col:Add(c.note, { gap = "gap.big" })
	c.answers = {}
	for i = 1, 3 do
		c.answers[i] = T.Pill(body, "", "dark", SETUP_W)
		col:Add(c.answers[i], { gap = i == 1 and "pad.page" or "gap.usual" })
	end
	c.list = T.Card(body, 100, 40, { kind = "raised" })
	local lines = T.Column(c.list, { pad = "pad.card", gap = "gap.usual" })
	c.sums = {}
	for i = 1, 6 do
		c.sums[i] = T.Text(lines.body, "sub", "white", "LEFT")
		lines:Add(c.sums[i])
	end
	col:Add(c.list, { gap = "gap.big" })
	c.sample = buildGrip(body)
	col:Add(col:Row({ c.sample }, { align = "CENTER" }), { gap = "gap.big" })
	c.where = T.Text(body, "caption", "quiet", "CENTER")
	col:Add(c.where, { gap = "gap.big" })
	rest(col)

	c.start = T.Pill(foot, W.L["Start"], "primary", SETUP_W, T.Look("main.h"))
	c.skip = T.Pill(foot, W.L["Skip: I'm happy with the defaults"], "ghost", SETUP_W)
	c.back = T.Pill(foot, W.L["Back"], "ghost", 80)
	c.finish = T.Pill(foot, W.L["Done"], "primary", 160, T.Look("main.h"))
	col:Foot(c.start)
	col:Foot(c.skip, { gap = "gap.small" })
	col:Foot(col:Row({ c.back, c.finish }, { fill = c.finish, align = "CENTER" }))
	setup = c
	return c
end

local setupOut = {}
local function fillSetup(c, k)
	local d = Mod.Data(k, setupOut)
	if T.Changed(c, d, SETUP) then
		c.head:SetShown(d.step ~= nil)
		c.count:SetText(d.step or "")
		c.bar:SetValue(d.at or 0)
		c.art:SetShown(d.art ~= nil)
		c.art.tex:SetTexture(d.art)
		c.line:SetText(d.line)
		c.note:SetText(d.note or "")
		c.note:SetShown(d.note ~= nil)
		c.where:SetText(d.where or "")
		c.where:SetShown(d.where ~= nil)
		c.sample:SetShown(d.grip)
	end
	for i, b in ipairs(c.answers) do
		local o = d.answers[i]
		b:Offer(o, Mod)
		b.value, b.chosen = o and o.arg.value, o and o.style == "violet"
	end
	c.list:SetShown(#d.sums > 0)
	for i, fs in ipairs(c.sums) do
		fs:SetText(d.sums[i] or "")
		fs:SetShown(d.sums[i] ~= nil)
	end
	c.start:Offer(d.start, Mod)
	c.skip:Offer(d.skip, Mod)
	c.back:Offer(d.back, Mod)
	c.finish:Offer(d.go, Mod)
	c.column:Layout()
end
local function paintSetup()
	local k, c = Mod.Kept.setup, setup
	if not c then return end
	if not k.on then return c:Close() end
	fillSetup(c, k)
	return c
end
redraw.setup = paintSetup

-- as wide as there is room for, and c.room: how tall its tallest page is then
function refit(c)
	c.wide, c.room = setupWidth(), nil
	local tall = 0
	local function measure(id)
		fillSetup(c, { view = "setup", page = id, tour = true })
		c.column.onHeight() -- (UI.Float sizes the card by it)
		tall = math.max(tall, c:GetHeight())
	end
	measure("start")
	for _, p in ipairs(pages()) do measure(p.id) end
	c.room = tall
	paintSetup()
	if c.open then
		c.mark = nil
		c:Open(true)
	end
end

local pop
local function buildHour()
	if pop then return pop end
	local c = UI.Float("WuberHourCard", { what = "wuberHour", near = "window", width = HOUR_W, title = W.L["WUBER HOUR at 4:20"],
		closeTip = W.L["Your own price today. Wuber asks again tomorrow."],
		onClose = function(byPlayer)
			if byPlayer then return UI.Act(Mod, "pass", { day = Mod.Kept.hour.day }) end
			Mod.Kept.hour.on = nil
		end })
	c.close = c.x
	-- a golden hour: the line round it is gold, and as strong at the foot as at the top
	dress(c, function()
		local edge = c.card.surface.edge
		edge.low = 1
		edge:SetColor("gold", 1)
	end)
	c.title:SetTextColor(T.RGB("gold"))
	c:HookScript("OnShow", sync)
	c:HookScript("OnHide", sync)
	local col = c.column
	local body, foot = col.body, col.foot
	local crest = CreateFrame("Frame", nil, body)
	crest:SetSize(CREST, CREST)
	c.logo = T.Tex(crest, "crest", "ARTWORK", 1)
	c.logo:SetAllPoints(crest)
	c.text = T.Text(body, "body", "white", "LEFT")
	col:Add(col:Row({ crest, c.text }, { fill = c.text, gap = "gap.big" }))
	rest(col)
	c.joinBtn = T.Pill(foot, W.L["Join today"], "primary", 120)
	c.skipBtn = T.Pill(foot, W.L["Not today"], "dark", 120)
	c.everyDayBtn = T.Pill(foot, W.L["Every day"], "ghost", 120, 30)
	col:Foot(col:Grid({ c.joinBtn, c.skipBtn }, { cols = 2 }), { gap = "gap.big" })
	col:Foot(c.everyDayBtn, { gap = "gap.small" })
	pop = c
	return c
end

local hourOut = {}
local function paintHour()
	local k, c = Mod.Kept.hour, pop
	if not c then return end
	if not k.on then return c:Close() end
	local d = Mod.Data(k, hourOut)
	if T.Changed(c, d, HOUR) then
		c:SetTitle(d.title)
		c.text:SetText(d.text)
	end
	c.joinBtn:Offer(d.join, Mod)
	c.skipBtn:Offer(d.skip, Mod)
	c.everyDayBtn:Offer(d.every, Mod)
	c.column:Layout()
	return c
end
redraw.hour = paintHour

-- [end]

-- the setup card goes along while the window is dragged; then it looks for its place again
W.Listen("WINDOW_DRAG", function(on)
	local c, win = setup, UI.state and UI.state.win
	if not (on and c and c.open and not c.dragged and win and win:IsShown()) then return end
	local k = win:GetEffectiveScale() / c:GetEffectiveScale()
	local x, y = c:GetLeft() - win:GetLeft() * k, c:GetTop() - win:GetTop() * k
	c:ClearAllPoints()
	c:SetPoint("TOPLEFT", win, "TOPLEFT", x, y)
end)

---------------------------------------------------------------------------
-- When the setup comes, and when it is over
---------------------------------------------------------------------------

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

function D.SetupShown() return setup ~= nil and setup.open == true end

-- the page shown now: 0 the first page, then the page's id ("reply", "portals", "invite", "price", "leavers", "clickers-what", "clickers-where", "clickers-none", "window", "ready")
function D.SetupPage()
	if not D.SetupShown() then return nil end
	local list = pages()
	local p = list[resolve(list, Mod.Kept.setup.page, Mod.Kept.setup.tour)]
	return p and p.id or 0
end

-- the end, from code (the tests; the setup's own Skip and x are the same)
function D.SetupDone() return finish() end

-- while the setup shows nothing is sent: a driver who is open (and not paused already) is paused until it ends
local function hold()
	local c = Char()
	if not c or c.youDecideHeld then return end
	if dr("IsOpen") == true and dr("IsPaused") ~= true and type(DR.SetPaused) == "function" then
		if call(DR.SetPaused, true) ~= false then c.youDecideHeld = true end
	end
end

local function openAt(id, tour)
	local k = Mod.Kept.setup
	local c = buildSetup()
	k.on, k.page, k.since, k.tour = true, id, now(), tour
	c.dragged, c.mark = nil, nil
	if c.open and c.wide == setupWidth() then paintSetup() else refit(c) end
	return c:Open(true) -- (the player asked for it, or is paused until they answer: nothing holds it back)
end

-- Shows the setup. why: "open" (an Open waits for the end; wait: its waitCrew), "again" (Settings' "Run the setup
-- again": shown even when seen) or nil (after a login, to a driver who has not seen it)
function D.ShowSetup(why, wait)
	if why ~= "again" and not D.SetupDue() then return false end
	if why == "open" then Mod.Kept.setup.open, Mod.Kept.setup.wait = true, wait end
	hold()
	if why ~= "again" and D.SetupShown() then -- (Open pressed again beside it: the page and the answers stay)
		paintSetup()
		return true
	end
	return openAt("start")
end

-- a setting changed elsewhere (Settings, a slash command) while the setup shows: its page follows
W.Listen("SETTINGS", function(key)
	if D.SetupShown() and type(key) == "string" and key:find("^drive%.") then paintSetup() end
end)

-- After the update: a driver who is open at login (from before) has not seen the setup. Paused at once (nothing is
-- sent), the setup a moment later; its end takes riders again. A logout with it up keeps youDecideHeld: paused, again.
local function atLogin()
	local c = Char()
	if not c then return end
	if not D.SetupDue() then return letGo(c) end
	if not (dr("IsOpen") == true or c.youDecideHeld) then return end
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
-- When the WUBER HOUR pop-up comes and goes (2.9.1), and the Drive tab's own card
---------------------------------------------------------------------------

do
	-- (moved whole from UI.Driver.State: its own copies of these, so a call that fails is reported as it was)
	local Char, IsWarlock, N, RaidMode = StateMod.Char, StateMod.IsWarlock, StateMod.N, StateMod.RaidMode
	local call, frameShown, inCombat = StateMod.call, StateMod.frameShown, StateMod.inCombat
	local hour = Mod.Kept.hour

	local function whPopVisible() return pop ~= nil and pop.open == true end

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
		hour.on, hour.forced = nil, nil
		paintHour()
	end

	function D.WuberHourPopShown()
		return whPopVisible()
	end

	function D.HideWuberHourPop()
		hour.live = nil
		hideWhPop()
	end

	function D.CanShowWuberHourPop()
		if not IsWarlock() then return false end
		if not whEligible() then return false end
		local ch = Char()
		local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
		if type(ch) == "table" and day ~= nil and ch.wuberHourPopDay == day and not hour.live then return false end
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

	function D.WuberHourPopCard()
		return buildHour()
	end

	-- force: shown whatever it says (the in-game screen checks); it then stays until it is answered or put away
	function D.ShowWuberHourPop(force)
		local c = buildHour()
		hour.on, hour.day, hour.forced = true, today(), force == true or nil
		paintHour()
		if not c:Open(force == true) then
			hideWhPop()
			return false
		end
		if not force then
			hour.live = true
			local ch = Char()
			if type(ch) == "table" and hour.day ~= nil then ch.wuberHourPopDay = hour.day end
		end
		if whConsoleCardVisible() and D.ui and type(D.Refresh) == "function" then D.Refresh(true) end
		return true
	end

	function D.CheckWuberHourPop()
		if not D.CanShowWuberHourPop() then
			hour.live = nil
			if whPopVisible() and not hour.forced then
				hideWhPop()
				if D.ui and type(D.Refresh) == "function" then D.Refresh(true) end
			end
			return false
		end
		if whPopVisible() then
			if not hour.forced and whInterrupt() then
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

	-- (Drive.Net's tick: today's hour waits for an answer, or does no longer)
	W.Listen("WUBER_HOUR_DUE", function() D.CheckWuberHourPop() end)

	local function whGameHid()
		if whPopVisible() and not hour.forced then
			hideWhPop()
		end
	end

	local function whWakeIfDue()
		if not whPopVisible() and type(D.CanShowWuberHourPop) == "function" and D.CanShowWuberHourPop()
			and type(D.CheckWuberHourPop) == "function" then
			D.CheckWuberHourPop()
		end
	end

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
		if whPopVisible() and not hour.forced and (not D.CanShowWuberHourPop() or whInterrupt()) then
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
		if whPopVisible() and not hour.forced then
			if not D.CanShowWuberHourPop() then
				hour.live = nil
				hideWhPop()
			elseif whSummoning() then
				whGameHid()
			end
		else
			whWakeIfDue()
		end
	end
	on.DRIVE_MODE = function()
		if whPopVisible() and not hour.forced and not D.CanShowWuberHourPop() then
			hour.live = nil
			hideWhPop()
		else
			whWakeIfDue()
		end
	end
	on.SETTINGS = function(key)
		if key == "wuberHourAuto" or key == "drive" then
			if whPopVisible() and not hour.forced and not D.CanShowWuberHourPop() then
				hour.live = nil
				hideWhPop()
			else
				whWakeIfDue()
			end
		end
	end
end

---------------------------------------------------------------------------
-- For the layout scenes and the in-game screen checks
---------------------------------------------------------------------------

Mod.build, Mod.layout = buildSetup, paintSetup
Mod.card = function() return setup end
-- (the layout scene console_yd_first and the in-game screen checks) the overlay drawn over the shown card, or nil: its name, strata, level
local STRATA_RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
function Mod.coveredBy(f)
	if not (f and f:IsShown()) then return nil end
	local Kit = W.Mod("UI.Kit")
	local mine = Kit.rectOf(f)
	local function key(o) return (STRATA_RANK[o:GetFrameStrata()] or 0) * 100000 + (N(o:GetFrameLevel()) or 0) end
	for _, name in ipairs(LIFT_OVER) do
		local o = rawget(_G, name)
		if type(o) == "table" and o ~= f and type(o.IsVisible) == "function" and o:IsVisible() and key(o) >= key(f)
			and mine and Kit.hits(mine, Kit.rectOf(o) or mine) then
			return ("%s %s/%s"):format(name, tostring(o:GetFrameStrata()), tostring(o:GetFrameLevel()))
		end
	end
	return nil
end
-- (the layout check's scenes, tests/layout/you_decide_screens.lua, and the in-game screen checks) one page shown as it is, with
-- no setting changed, nothing held and nothing saved; tourHide puts it away again. id: 0 (the first page) or a page's id;
-- open: as when an Open waits (the last page's button says Start driving)
function Mod.tourShow(id, open)
	Mod.Kept.setup.open, Mod.Kept.setup.wait = open and true or nil, nil
	return openAt(id == 0 and "start" or id, true)
end
function Mod.tourHide()
	local k = Mod.Kept.setup
	k.on, k.page, k.open, k.wait, k.tour = nil, "start", nil, nil, nil
	if setup then setup:Hide() end
end
