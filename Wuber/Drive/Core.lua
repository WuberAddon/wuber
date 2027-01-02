-- Module: Drive.Core
-- Purpose: Driver engine core (was Drive_Core.lua).
-- API: W.Drive, DR.SHARD_ITEM, DR.RITUAL_ID, DR.RITUAL_NAME, DR.MACRO_MAX, DR.TEXT_MAX, DR.customers,
--   DR.units, DR.peers, DR.apps, DR.session, DR.ignored, DR.helpers, DR.comm, DR.KEYWORDS,
--   DR.OPT_DEFAULTS, DR.OPT_LATE, DR.Opt, DR.CHAR_KEYS, DR.CleanOpt, DR.InitDB, DR.opts, DR.char, DR.CharOnce, DR.Changed, DR.Alert,
--   DR.PUBLIC_POPUP, DR.PUBLIC_WARNING, DR.SetAutoPublic, DR.PlacePublicWarning, DR.RestorePublicWarning,
--   DR.QuestionFront, DR.QuestionBack (a question in the game's pop-up, in front of Wuber's window),
--   DR.Lock, DR.Class, DR.IsWarlock, DR.InCrew, DR.Role, DR.Active, DR.SetRunner, DR.IsRunner,
--   DR.CaptainKey, DR.Captain, DR.IsCaptain, DR.CrewEntry, DR.IsCrewKey, DR.IsCrew, DR.TrustKey,
--   DR.SteerKey (whose word changes settings and the block list: my own windows and my captain), DR.SteerRefused,
--   DR.GoldKey (whose word counts about what a ride costs), DR.NoWarlock (the game shows another class),
--   DR.IsBellKey, DR.Crew, DR.SetCrewMember, DR.DropCrewMember, DR.AddPlainHelper, DR.AddPlainSummoner, DR.CREW_MAX,
--   DR.SummonerHasApp, DR.InRaid, DR.InGroup, DR.GroupSize, DR.IsLeader, DR.IsLeaderKey, DR.Roster,
--   DR.Visible, DR.SameMap, DR.Here, DR.Online, DR.Dead, DR.UnitClassKey, DR.Shards, DR.Ritual,
--   DR.CantSummon, DR.RITUAL_LEVEL, DR.RitualCooldown, DR.Dest, DR.MaxGroup, DR.FinishedInGroup, DR.FreeSeats, DR.MergeRetired, DR.ImportRR, DR.Snapshot,
--   DR.stayUntil, DR.IsStaying, DR.ClearStay, DR.ExpiredStayCrew, DR.ApplyStay,
--   DR.RestoreQueue, DR.on
-- Internals: (none)
-- Uses: (none)
-- Later: UI.Kit (StrataRank), Drive.Service (DR.SetOpt, DR.WhoShown, DR.RecentPaidSave/Load with the queue snapshot), Drive.Book (DR.BookOwn)
-- Saves: W.Char().queue = { at, list, paid, with }; list holds joined+ riders and (AU24-36) riders still "queued",
--   restored as queued, as old as their request is (askAge; old data has none: from the logout on).
-- Events: listens On PLAYER_LOGOUT, SPELLS_CHANGED, login; fires DRIVE, DRIVE_ALERT, DRIVE_CREW, DRIVE_REMOVED
-- Standalone: no
-- Test: tests/drive/core_test.lua
-- From: Drive_Core.lua 1-1043 (Wuber 2.2.1)
--
-- Drive_Core: the driver engine's core (Ritual Rides 1.4.1, ported into Wuber 2.0).
--
--   W.db.drive      account-wide: habits (opts), messages, blocklist, log, the button
--   W.Char()        per character: open, price, place, crew, caster, captain
--   DR.Lock()       "rr" while an old Ritual Rides drives, "provider" with a third party
--   DR.ImportRR()   RitualRidesDB -> W.db.drive / W.Char(), once per account (and character)
--   the crew        who summons with this window: consent per member (Drive_Team.lua)
--   the group       roster, leader, here, online; Soul Shards and the ritual
--
-- No function here calls another Drive file at load time: only from W.OnLogin, events,
-- timers and clicks, always nil-guarded.

local _, W = ...
local Mod = W.Module("Drive.Core", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, str, num = W.Plain, W.Str, W.Num

DR.SHARD_ITEM = 6265
DR.RITUAL_ID = 698
DR.RITUAL_NAME = "Ritual of Summoning"
DR.MACRO_MAX = 255
DR.TEXT_MAX = 190

DR.customers = DR.customers or {} -- [key] = customer
DR.units = DR.units or {}         -- [key] = unit token of everyone else in my group
DR.peers = DR.peers or {}         -- [key] = crew windows heard in this group (HI)
DR.apps = DR.apps or {}           -- [key] = { class, role, version, at }: group members running Wuber
DR.session = DR.session or { rides = 0, copper = 0 }
DR.ignored = DR.ignored or {}     -- [key] = true: in the group, taken off the list by hand
DR.helpers = DR.helpers or {}     -- [key] = true: in the group, marked "Not a rider"
DR.comm = DR.comm or { sent = 0, failed = 0, heard = 0 }

---------------------------------------------------------------------------
-- Saved settings
---------------------------------------------------------------------------

DR.KEYWORDS = { "summon", "summons", "summ", "sum", "inv", "invite", "ride", "taxi" }

DR.OPT_DEFAULTS = {
	autoInvite = true, maxGroup = 0, autoAccept = true,
	-- autoPublic: off from 2.3.2; turned on only through the warning (DR.SetAutoPublic)
	watchPublic = true, autoPublic = false,
	-- (2.4, the author's yes of 21 Nov 2026) one whisper back to a clear public request for your place
	-- (Drive.AutoReply); off: such a line only waits as a lead
	autoReply = true,
	-- (#209) also count mage portal requests for your place as summon requests (same whisper, same invite) while autoReply is on
	answerPortals = true,
	-- (skip below price) a public request that names a price below yours is not invited and not whispered; on for everyone
	skipLowOffers = true,
	-- (driver auto pause) no invites or whispers while the driver is away, in an instance or on a flight; on for everyone.
	-- A runtime pause only: it never changes the saved driving on/off.
	autoPause = true,
	watchChannels = "services, trade, lookingforgroup, world, general",
	keywords = DR.KEYWORDS,
	whisperMode = "auto", autoTrade = true, acceptUnder = false, remindPay = true, kickAfter = true, kickNow = true,
	autoBlock = true, tellBlocked = false, needShards = true, lowShards = 3,
	adEvery = 15, adChannels = "services, trade, lookingforgroup", awayGuard = true,
	target = 100000, ritual = "", inviteCap = 12, inviteTimeout = 90, helpSeen = "",
	raidsum = true, raidclick = true, -- 2.1 raid summons: whisper the raider, raid line "click the portal"
}

-- 2.3.0 options: defaults InitDB never writes, so saved data from before stays
-- as it was until the player changes one. Read them with DR.Opt(key); DR.SetOpt cleans them too.
-- 2.3.0 round 9: showPass (riders see the ride passphrase; off by default, the author), shareNotes (customer
-- notes go to this driver's own crew windows, Drive.Book)
-- (localisation) writeEnglish: on a translated client, Wuber's own whispers and group lines go out in English
-- (Drive.Chat's DR.WritesEnglish; off by default, never shared with the crew)
-- (2.5.1) clickersOffline: "Keep driving with clickers offline" (Drive.Service's DR.CrewParked; off by default, power users)
-- (2.6.2) crewOnCall: "Open with my crew on call" (Drive.Service's DR.CrewParked; off by default)
-- (2.8.2) guildHouse: "Guild rides on the house" (Drive.Book's DR.GuildHouseRide; off by default, never shared with the crew)
-- (2.9.1) takeTurns: "Take turns" (Drive.Service's DR.TakesTurns: the Warlock with the most Soul Shards summons next;
-- off by default, shared with the crew in CFG field 16; 3.0.0: only while the driver chooses who summons)
-- (3.0.0) chooseCaster: "Choose who summons" (Drive.Service's DR.ChoosesCaster; off by default: every Warlock of the crew summons)
-- (3.0.0) takeNextRider, "Take the next rider while one is on the way", is no choice any more: always so (Drive.Service's DR.TakesNext;
-- riders book ahead: Drive.Net). A value saved by an older Wuber stays unread. Nor is oneAtATime, "One at a time" (DR.InitDB).
-- summonCallout: "Call out summons in group chat" (Drive.Cast's DR.SummonCalloutLine; off by default, never in instances/BGs)
-- (4.2.1) thanksAlerts: "Thank-you alerts" (Drive.Bell's DR.ThanksOnly; on by default, each window's own). Off: no alert for a rider who only says thanks
-- (2.9.12) summonMarker, "Mark the player being summoned", is gone: the client restricts raid markers. A value saved by 2.9.5 to 2.9.11 stays unread.
DR.OPT_LATE = { cutRule = "clicks", cutCaster = 40, watchBounty = true, showPass = false, shareNotes = true, writeEnglish = false,
	clickersOffline = false, crewOnCall = false, scrollProtection = true, allowScrollHop = false, scrollHopFee = 5000,
	guildHouse = false, takeTurns = false, chooseCaster = false, summonCallout = false, thanksAlerts = true,
	-- (2.8.2) who gets the "Already in a group" whisper and the "You can still pay by mail" whisper:
	-- "all" (every rider, as before), "wuber" (only a rider Wuber knows runs Wuber: DR.HasWuber) or "none".
	-- Only the whisper is filtered (Drive.Chat's DR.WhisperAllowed); the ride, the payment and the mail list are not.
	busyWhisper = "all", mailWhisper = "all" }

function DR.Opt(key)
	local o = DR.opts()
	local v = o[key]
	if v == nil then return DR.OPT_LATE[key] end
	return v
end

DR.CHAR_KEYS = {
	paused = false, dest = "", destWords = "", caster = "", captain = "", wizard = false,
	-- 2.1: "sell" | "raid"; a non-Warlock who runs the service; raid summons running
	mode = "sell", runner = false, raidRun = false, alertWindow = false,
}

local MODES = { auto = true, macro = true, box = true, off = true }

local function copyList(t)
	local out = {}
	for i, v in ipairs(t) do out[i] = v end
	return out
end

local function clampInt(v, lo, hi, def)
	v = tonumber(v)
	if not v or v ~= v then return def end
	v = math.floor(v + 0.5)
	if v < lo then v = lo elseif v > hi then v = hi end
	return v
end

-- The value of an option made sane (type, range). Shared by InitDB, SetOpt and the import.
function DR.CleanOpt(key, v)
	local def = DR.OPT_DEFAULTS[key]
	if def == nil then def = DR.OPT_LATE[key] end
	if def == nil then return nil end
	if key == "cutRule" then return (v == "equal") and "equal" or "clicks"
	elseif key == "cutCaster" then return math.floor(clampInt(v, 0, 100, def) / 5 + 0.5) * 5
	elseif key == "scrollHopFee" then return clampInt(v, W.MIN_PRICE_HEARD or 5000, 5000000, def) -- (a fee for a scroll, no fare: from 50s)
	elseif key == "keywords" then
		local list = {}
		if type(v) == "string" then
			for w in v:lower():gmatch("[%a%d]+") do if #list < 20 then list[#list + 1] = w:sub(1, 20) end end
		elseif type(v) == "table" then
			for _, w in ipairs(v) do
				w = tostring(w):lower():match("^[%a%d]+$")
				if w and #list < 20 then list[#list + 1] = w:sub(1, 20) end
			end
		end
		if #list == 0 then return copyList(DR.KEYWORDS) end
		return list
	elseif key == "whisperMode" then
		if v == "direct" then return "auto" end
		return MODES[v] and v or "auto"
	elseif key == "busyWhisper" or key == "mailWhisper" then
		return (v == "wuber" or v == "none") and v or "all"
	elseif key == "maxGroup" then
		v = tonumber(v)
		if not v or v ~= v or v < 3 then return 0 end
		return clampInt(v, 3, 40, 0)
	elseif key == "lowShards" then return clampInt(v, 0, 10, def)
	elseif key == "adEvery" then
		v = clampInt(v, 0, 60, def)
		if v > 0 and v < 15 then v = 15 end
		return v
	elseif key == "inviteCap" then return clampInt(v, 1, 20, def)
	elseif key == "inviteTimeout" then return clampInt(v, 30, 300, def)
	elseif key == "target" then return clampInt(v, 10000, 500000, def)
	elseif type(def) == "boolean" then
		if type(v) == "boolean" then return v end
		return def
	elseif type(def) == "string" then
		if type(v) ~= "string" then return def end
		return W.Clean(v, 120)
	end
	return def
end

local function newDrive()
	return {
		v = 1, opts = {}, templates = {}, blocklist = {},
		log = { v = 1, rides = {}, team = {}, asks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {} },
		stats = { rides = 0, copper = 0, tips = 0 },
		bell = { name = "", team = {}, lead = "", service = "", count = 0 },
		button = { pos = nil, scale = 1, sizeSet = false, locked = false, shown = true, key = nil, keepClosed = false },
	}
end

function DR.InitDB()
	local db = W.db or (W.InitDB and W.InitDB())
	if type(db) ~= "table" then return nil end
	local d = db.drive
	if type(d) ~= "table" then
		d = newDrive()
		db.drive = d
	end
	d.v = 1
	local fresh = newDrive()
	for _, k in ipairs({ "opts", "templates", "blocklist", "log", "stats", "bell", "button" }) do
		if type(d[k]) ~= "table" then d[k] = fresh[k] end
	end
	-- (3.0.0) the group size "One at a time", chosen in an older Wuber, is Auto
	if d.opts.oneAtATime == true then d.opts.oneAtATime, d.opts.maxGroup = false, 0 end
	if d.opts.inviteCap == 8 then d.opts.inviteCap = nil end -- (3.0.0) the old default, not a choice: the new one
	for k in pairs(DR.OPT_DEFAULTS) do
		local v = d.opts[k]
		if v == nil then
			local def = DR.OPT_DEFAULTS[k]
			d.opts[k] = type(def) == "table" and copyList(def) or def
		else
			d.opts[k] = DR.CleanOpt(k, v)
		end
	end
	local l = d.log
	l.v = 1
	for _, k in ipairs({ "rides", "team", "asks", "open", "seen", "wreq", "wdec", "rivals" }) do
		if type(l[k]) ~= "table" then l[k] = {} end
	end
	for _, k in ipairs({ "rides", "copper", "tips" }) do
		if type(d.stats[k]) ~= "number" then d.stats[k] = 0 end
	end
	local b = d.bell
	for k, def in pairs(fresh.bell) do
		if type(b[k]) ~= type(def) then b[k] = type(def) == "table" and {} or def end
	end
	local bt = d.button
	for k, def in pairs(fresh.button) do
		if def ~= nil and type(bt[k]) ~= type(def) then bt[k] = def end
	end
	if type(bt.scale) ~= "number" or bt.scale ~= bt.scale then bt.scale = 1 end
	-- 2.3.2: "Invite public chat buyers" is off by default. Up to 2.3.1 this function
	-- stored the old default (true) for every player, so a saved true can't be told from a player's
	-- own choice: there was no "changed by the player" marker. The one-time migration (d.publicV)
	-- turns every saved true off, unless d.publicChosen says the player set it after the warning
	-- (DR.SetAutoPublic writes it; nothing before 2.3.2 did). Someone who wants it back turns it
	-- on once more, through the warning. A saved false (the author's) stays false.
	if d.publicV ~= 1 then
		if d.publicChosen ~= true then d.opts.autoPublic = false end
		d.publicV = 1
	end
	-- (3.0.0) A thanked rider leaves with the same click ("At once"). The old default, "When full", was stored for every player like a
	-- choice, so it moves over once; "Off" stays, and so does what a player picks from now on. While this character is in somebody's
	-- crew the choice in use is the captain's and stays: their own one, kept aside, moves.
	if d.removeV ~= 1 then
		local chars = type(db.chars) == "table" and db.chars or {}
		local cur = W.myKey and chars[W.myKey]
		local captains = type(cur) == "table" and (cur.captain or "") ~= "" and type(cur.crewOwn) == "table"
		if d.opts.kickAfter ~= false and not captains then d.opts.kickNow = true end
		for _, ch in pairs(chars) do
			local own = type(ch) == "table" and ch.crewOwn
			if type(own) == "table" and own.kickAfter ~= false then own.kickNow = true end
		end
		d.removeV = 1
	end
	-- (3.0.0) rainchecks and coupons are gone, a gift ride does it: what an older Wuber kept of them goes
	d.iou, d.iouDay, d.floorAt = nil, nil, nil
	db.rainchecks, db.rcFailed, db.coupons = nil, nil, nil
	DR.db = d
	return d
end

---------------------------------------------------------------------------
-- Inviting public chat buyers: on only after a warning
---------------------------------------------------------------------------

DR.PUBLIC_POPUP = "WUBER_AUTO_PUBLIC"
-- (the channel names stay in the sentence: a translation names the client's own channels)
function DR.PublicWarning() return W.L["Wuber reads public chat channels (Trade, LookingForGroup, Services, World, General) and invites players who seem to want your place. It can misread messages, so set your place and stations correctly first, and expect the odd wrong invite. Turn it on?"] end
W.LWords(function() DR.PUBLIC_WARNING = DR.PublicWarning() end) -- a string other files read at use: set again when the language changes

-- (2.3.2, E1) The warning is the game's own popup, which opens at the top of the screen, over the
-- phone's back arrow, title and search, in small text. OnShow centres it on the open phone,
-- inside it. (2.3.3, H2) The popup is scaled by UIParent, not by the phone, so at a small UI scale
-- its text was still small. It is now scaled once to the phone's effective scale (popup scale =
-- phone effective scale / UIParent's) and its text set to Wuber's body size, so the text is as big
-- as the phone's body text at any UI scale. The popup frames are shared with the game: the scale
-- and font are put back when it hides (DR.RestorePublicWarning) or is placed with no phone.
-- Without an open phone it is left where the game put it.
local function bodySize()
	local TM = W.Theme
	local sz = type(TM) == "table" and type(TM.SIZE) == "table" and W.Num(TM.SIZE.body)
	return sz or 13
end

-- (3.0.0) The open world map lifts the window over the layer the game gives its pop-ups (DIALOG), and the question was asked behind
-- it. OnShow puts the pop-up in front of the window, OnHide puts it back. What it had is kept here: nothing is written on the game's frame.
local lifted = setmetatable({}, { __mode = "k" })
function DR.QuestionBack(pop)
	local o = lifted[pop]
	if not o then return false end
	lifted[pop] = nil
	pop:SetFrameStrata(o.strata)
	pop:SetFrameLevel(o.level)
	return true
end

function DR.QuestionFront(pop)
	local win, rank = rawget(_G, "WuberFrame"), W.Mod("UI.Kit").StrataRank
	if type(pop) ~= "table" or type(win) ~= "table" or not win:IsShown() or not (rank and pop.GetFrameStrata) then return false end
	local strata, level = W.Str(pop:GetFrameStrata()), W.Num(pop:GetFrameLevel())
	local over = W.Str(win:GetFrameStrata())
	if not (strata and level and over) or rank(strata) > rank(over) then return false end
	lifted[pop] = lifted[pop] or { strata = strata, level = level }
	pop:SetFrameStrata(over)
	pop:SetFrameLevel(math.min(10000, (W.Num(win:GetFrameLevel()) or 0) + 800)) -- (over the buttons that lie on the window too)
	return true
end

function DR.RestorePublicWarning(pop)
	if type(pop) ~= "table" then return false end
	DR.QuestionBack(pop)
	local o = pop.wuberPublicOrig
	if type(o) ~= "table" then return false end
	pop.wuberPublicOrig = nil
	-- (run 1, group o) the opaque backdrop and the alpha go back with the rest
	if pop.wuberBack and pop.wuberBack.Hide then pop.wuberBack:Hide() end
	if o.alpha and pop.SetAlpha then pop:SetAlpha(o.alpha) end
	if o.scale and pop.SetScale then pop:SetScale(o.scale) end
	local text = pop.text
	if type(text) == "table" and o.font and text.SetFont then text:SetFont(o.font, o.size, o.flags) end
	return true
end

function DR.PlacePublicWarning(pop)
	local phone = rawget(_G, "WuberFrame")
	if type(pop) ~= "table" or type(phone) ~= "table" or not phone:IsShown() then
		DR.RestorePublicWarning(pop)
		return false
	end
	local pw = W.Num(phone:GetWidth()) or 0
	local w = math.min(340, pw - 40)
	if w < 200 then DR.RestorePublicWarning(pop) return false end
	local text = pop.text
	if type(pop.wuberPublicOrig) ~= "table" then
		local o = { scale = W.Num(pop.GetScale and pop:GetScale()), alpha = W.Num(pop.GetAlpha and pop:GetAlpha()) }
		if type(text) == "table" and text.GetFont then o.font, o.size, o.flags = text:GetFont() end
		pop.wuberPublicOrig = o
	end
	-- the popup's scale makes one popup unit the same size on screen as one phone unit
	local pe = W.Num(phone.GetEffectiveScale and phone:GetEffectiveScale())
	local ue = W.Num(UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale())
	if pe and ue and pe > 0 and ue > 0 and pop.SetScale then pop:SetScale(pe / ue) end
	-- (run 1, group o) the game's popup (a skin may thin its backdrop) let the chips behind the phone's text show
	-- through the warning: an opaque panel behind its own words, and the popup itself fully opaque
	if pop.SetAlpha then pop:SetAlpha(1) end
	if not pop.wuberBack and pop.CreateTexture then
		local back = pop:CreateTexture(nil, "BACKGROUND", nil, -8)
		back:SetAllPoints(pop)
		back:SetColorTexture(0.07, 0.06, 0.16, 1)
		pop.wuberBack = back
	end
	if pop.wuberBack then pop.wuberBack:Show() end
	DR.QuestionFront(pop)
	pop:ClearAllPoints()
	pop:SetPoint("CENTER", phone, "CENTER", 0, 0)
	pop:SetWidth(w)
	if type(text) == "table" then
		text:SetWidth(w - 40)
		local o = pop.wuberPublicOrig
		if o.font and text.SetFont then text:SetFont(o.font, bodySize(), o.flags or "") end
		local h = W.Num(text:GetStringHeight())
		if h and h > 0 then pop:SetHeight(h + 90) end
	end
	return true
end

local publicAsk = { waiting = nil } -- the callers waiting on the warning on screen

local function putAutoPublic(on)
	local d = DR.db or DR.InitDB()
	if d then d.publicChosen = true end
	if type(DR.SetOpt) == "function" then DR.SetOpt("autoPublic", on) else DR.opts().autoPublic = on end
end

-- Turns "Invite public chat buyers" on or off; done(on) is told the result. Off happens at once.
-- On asks first (DR.PUBLIC_WARNING, Yes / Cancel; Cancel leaves it off). Returns true or false
-- when it is settled now, "asked" while the question is on screen, nil when it can't be asked
-- (then it stays off). Settings and /wuber drive market both come here.
function DR.SetAutoPublic(on, done)
	local function tell(v) if type(done) == "function" then W.Safe("public invites", done, v) end end
	if not on then
		putAutoPublic(false)
		tell(false)
		return false
	end
	if DR.opts().autoPublic == true then tell(true) return true end
	local dialogs, show = rawget(_G, "StaticPopupDialogs"), rawget(_G, "StaticPopup_Show")
	if type(dialogs) ~= "table" or type(show) ~= "function" then return nil end
	-- Asked again while the warning is up (Settings, then the slash command): the same question
	-- answers both. Registering it again would make StaticPopup_Show reuse the visible popup and
	-- call the new entry's OnCancel, so the second caller heard "off" before Yes (review #5).
	local find = rawget(_G, "StaticPopup_FindVisible")
	if publicAsk.waiting and dialogs[DR.PUBLIC_POPUP] and type(find) == "function" and find(DR.PUBLIC_POPUP) then
		publicAsk.waiting[#publicAsk.waiting + 1] = done
		return "asked"
	end
	local waiting = { done }
	publicAsk.waiting = waiting
	local function answer(v)
		if publicAsk.waiting == waiting then publicAsk.waiting = nil end
		if v then putAutoPublic(true) end
		for _, fn in ipairs(waiting) do
			if type(fn) == "function" then W.Safe("public invites", fn, v) end
		end
	end
	dialogs[DR.PUBLIC_POPUP] = {
		text = DR.PublicWarning(), button1 = W.L["Yes"], button2 = W.L["Cancel"],
		OnAccept = function() W.Safe("public invites", answer, true) end,
		OnCancel = function() W.Safe("public invites", answer, false) end,
		OnShow = function(self) W.Safe("public invites", DR.PlacePublicWarning, self) end,
		OnHide = function(self) W.Safe("public invites", DR.RestorePublicWarning, self) end,
		timeout = 0, whileDead = 1, hideOnEscape = 1, noCancelOnReuse = 1, preferredIndex = 3,
	}
	-- The game returns nil (no error) when all its popup slots are taken: that is not shown either.
	local ok, dlg = pcall(show, DR.PUBLIC_POPUP)
	if not ok or dlg == nil then publicAsk.waiting = nil return nil end
	return "asked"
end

function DR.opts()
	local d = DR.db or DR.InitDB()
	return d and d.opts or {}
end

-- This character's driver settings (W.Char(), with the engine's keys made sane).
local charHeld, charKept = 0, nil -- (DR.CharOnce: inside a pass that only reads, the first answer stands)
function DR.char()
	if charKept then return charKept end
	local c = W.Char()
	for k, def in pairs(DR.CHAR_KEYS) do
		if type(c[k]) ~= type(def) then c[k] = def end
	end
	if type(c.crew) ~= "table" then c.crew = {} end
	local bad = #c.crew > 8
	for _, m in ipairs(c.crew) do
		if type(m) ~= "table" or type(m.name) ~= "string" or (m.role ~= "lock" and m.role ~= "helper") or type(m.app) ~= "boolean" then
			bad = true
			break
		end
	end
	if bad then
		local clean = {}
		for _, m in ipairs(c.crew) do
			if type(m) == "table" and W.Key(m.name) and #clean < 8 then
				if m.role ~= "lock" and m.role ~= "helper" then m.role = "helper" end
				m.app = m.app ~= false
				clean[#clean + 1] = m
			end
		end
		c.crew = clean
	end
	-- (3.0.0) a crew member's price is what the captain asks (CFG), who may have an older Wuber: as heard, or this window would
	-- bill its riders more than they were told. Everybody else's is their own setting.
	local least = c.captain ~= "" and W.MIN_PRICE_HEARD or W.MIN_PRICE
	local price = tonumber(c.price)
	if not price or price ~= price or price < least then c.price = least end
	if c.mode ~= "sell" and c.mode ~= "raid" then c.mode = "sell" end
	-- the chosen summoners (full names, cast order) and the stations switched off
	if type(c.summoners) ~= "table" then c.summoners = {} end
	if type(c.stations) ~= "table" then c.stations = {} end
	if charHeld > 0 then charKept = c end
	return c
end

-- Runs fn(...) with the settings looked up and made sane once, not at every DR.char() inside it: for a pass that only
-- reads them (a redraw, a count over the riders heard: on a busy evening such a pass asked hundreds of times a second,
-- each time walking every default). The table is the same one, so a value written inside the pass is read back at once;
-- it is made sane again by the first DR.char() after the pass. Passes may nest; an error inside is passed on.
function DR.CharOnce(fn, ...)
	charHeld = charHeld + 1
	local ok, a, b, c = pcall(fn, ...)
	charHeld = charHeld - 1
	if charHeld <= 0 then charHeld, charKept = 0, nil end
	if not ok then error(a, 0) end
	return a, b, c
end

---------------------------------------------------------------------------
-- Changed: redraws coalesced
---------------------------------------------------------------------------

local dirty = false
function DR.Changed()
	if dirty then return end
	dirty = true
	W.After(0.05, function()
		dirty = false
		W.Fire("DRIVE")
	end)
end

-- data (optional, 2.3.0): what the alert is about, for the toast's click
function DR.Alert(text, kind, data)
	if data ~= nil then
		W.Fire("DRIVE_ALERT", text, kind or "info", data)
	else
		W.Fire("DRIVE_ALERT", text, kind or "info")
	end
end

---------------------------------------------------------------------------
-- The lock: one engine at a time
---------------------------------------------------------------------------

local rrLock = nil -- decided once at login

local function rrDriving()
	local rr = rawget(_G, "RitualRides")
	return type(rr) == "table" and rr.retired ~= true
end

function DR.Lock()
	-- (before PLAYER_LOGIN the old addon is read live: Wuber has no load-order tie to it any
	-- more, SPEC5 rrmentions; the answer is fixed at login)
	local lock = rrLock
	if lock == nil then lock = rrDriving() end
	if lock then return "rr" end
	if type(W.provider) == "table" then return "provider" end
	return nil
end

-- A character's class cannot change while the interface is loaded (another character means a reload), so one
-- readable answer after login is kept. Nothing, an error or a secret value is asked again, as is a replaced UnitClass.
local classFile, classFn
function DR.Class()
	local fn = UnitClass
	if type(fn) ~= "function" then return nil end
	if fn == classFn then return classFile end
	local ok, _, file = pcall(fn, "player")
	local token = ok and str(file) or nil
	if token and W.loggedIn then classFile, classFn = token, fn end
	return token
end

function DR.IsWarlock() return DR.Class() == "WARLOCK" end

-- Whether this character is in someone's crew (or leads one).
function DR.InCrew()
	local c = DR.char()
	return c.captain ~= "" or #c.crew > 0
end

-- "driver" (a Warlock, or since 2.1 any class that set up running the service: a "runner"),
-- "helper" (another class in someone's crew), "alert" (an alert character that heard a
-- crew), or nil.
function DR.Role()
	if DR.IsWarlock() then return "driver" end
	local c = DR.char()
	if c.captain ~= "" then return "helper" end
	if c.runner == true or #c.summoners > 0 then return "driver" end
	if #c.crew > 0 then return "helper" end
	local d = DR.db or DR.InitDB()
	if d and type(d.bell.team) == "table" and #d.bell.team > 0 then return "alert" end
	return nil
end

-- The engine may run here: no lock, and a Warlock or a crew member.
function DR.Active()
	if DR.Lock() then return false end
	local role = DR.Role()
	return role == "driver" or role == "helper"
end

-- This character runs the service (any class): it opens, prices and is the captain. A
-- non-Warlock runner needs a Warlock summoner (DR.SetSummoners) before it can open.
function DR.SetRunner(on)
	local c = DR.char()
	c.runner = on and true or false
	if c.runner then
		c.captain = ""
		if DR.RestoreOwnConfig then DR.RestoreOwnConfig() end -- (out of a crew: my own price, place and group come back)
	end
	W.Fire("DRIVE_CREW")
	DR.Changed()
	return c.runner
end

function DR.IsRunner()
	return DR.Role() == "driver" and DR.char().captain == ""
end

---------------------------------------------------------------------------
-- The crew
---------------------------------------------------------------------------

local function me() return W.myKey end

function DR.CaptainKey()
	local c = DR.char()
	if c.captain == "" then return me() end
	return W.Key(c.captain)
end
DR.Captain = DR.CaptainKey

function DR.IsCaptain() return DR.char().captain == "" end

-- The crew entry of a key, or nil.
function DR.CrewEntry(k)
	if not k then return nil end
	for _, m in ipairs(DR.char().crew) do
		if W.Key(m.name) == k then return m end
	end
	return nil
end

-- Me, a full name in my crew, or (as a member) my captain. No first-name matching.
function DR.IsCrewKey(k)
	if not k then return false end
	if k == me() then return true end
	if DR.CrewEntry(k) then return true end
	local c = DR.char()
	return c.captain ~= "" and W.Key(c.captain) == k
end

function DR.IsCrew(name) return DR.IsCrewKey(W.Key(name)) end

-- Crew whose word counts over the wire ("Add anyway" helpers without Wuber never do).
function DR.TrustKey(k)
	if not DR.IsCrewKey(k) or k == me() then return false end
	local m = DR.CrewEntry(k)
	return not m or m.app ~= false
end

-- (2.9.6) Whose word changes something here: settings, message texts, the block list, fares. Only the captain of the crew I am in, and a crew window marked "My own window" on the Crew page (DR.BookOwn).
-- (2.9.8) A rider any crew window hears is no such word: invited by my own switches and limits, Drive.Queue DR.CREW_ASKS.
-- Everybody else in the crew (DR.TrustKey) is seen, summons and clicks as before.
function DR.SteerKey(k)
	if not DR.TrustKey(k) then return false end
	local c = DR.char()
	if c.captain ~= "" and W.Key(c.captain) == k then return true end
	return type(DR.BookOwn) == "function" and DR.BookOwn(k) == true
end

-- Something from a crew member whose window is not marked was left alone: said once for each member until the next login or
-- reload. Not about somebody who is the captain of a crew of their own: that is no window of mine to mark.
local steerTold = {}
function DR.SteerRefused(k)
	if not k or steerTold[k] or not DR.TrustKey(k) or DR.CaptainToo(k) then return false end
	steerTold[k] = true
	W.Print(W.Lf("%s can't change your settings. If it is yours, open Crew and switch on \"This is my own character\".",
		DR.WhoShown(k)))
	return true
end

function DR.IsBellKey(k)
	if not k then return false end
	local d = DR.db or DR.InitDB()
	local b = d and W.Key(d.bell.name)
	return b ~= nil and k == b
end

local crewBuf, crewPool, crewSeen = {}, {}, {}
local function crewAdd(n, capKey, now, name, role, app)
	local k = W.Key(name)
	if not k or crewSeen[k] then return n end
	crewSeen[k] = true
	local peer = DR.peers[k]
	local heard = peer ~= nil
	local r = role
	if peer and peer.role == "L" then r = "lock" elseif peer and peer.role == "H" then r = "helper" end
	local warlock = r == "lock"
	if warlock and DR.CantSummon(k) then r = "helper" end
	n = n + 1
	local e = crewPool[n]
	if not e then
		e = {}
		crewPool[n] = e
	end
	e.name = (peer and peer.name) or name
	e.key = k
	e.role = r or "helper"
	e.app = app ~= false
	e.here = DR.units[k] ~= nil
	e.heard = heard
	e.shards = (r == "lock" and peer and (peer.shards or -1) >= 0) and peer.shards or nil
	e.silent = not peer or now - (peer.at or 0) > 45
	e.captain = k == capKey
	e.warlock = warlock
	e.me = nil
	crewBuf[n] = e
	return n
end

-- The crew as the UI shows it, me first:
-- { { name, key, role, app, here, heard, shards, silent, me, captain, warlock } }
-- (role: what they do here. A Warlock who cannot summon, DR.CantSummon, clicks: "helper", with warlock = true)
function DR.Crew()
	local now = GetTime()
	local c = DR.char()
	local capKey = DR.CaptainKey()
	local mk = me()
	for k in pairs(crewSeen) do crewSeen[k] = nil end
	crewSeen[mk or "?"] = true
	local e1 = crewPool[1]
	if not e1 then
		e1 = {}
		crewPool[1] = e1
	end
	local isLock = DR.IsWarlock()
	e1.name = W.myName or W.Me()
	e1.key = mk
	local role = (isLock and not DR.CantSummon(mk)) and "lock" or "helper" -- as crewAdd: no Ritual of Summoning = clicks
	e1.role = role
	e1.app = true
	e1.here = true
	e1.heard = true
	e1.shards = role == "lock" and DR.Shards() or nil -- as crewAdd: a helper row carries no shard count
	e1.silent = false
	e1.me = true
	e1.captain = capKey == mk
	e1.warlock = isLock
	crewBuf[1] = e1
	local n = 1
	if c.captain ~= "" then
		local ce = DR.CrewEntry(capKey)
		n = crewAdd(n, capKey, now, c.captain, ce and ce.role, true)
	end
	for _, m in ipairs(c.crew) do n = crewAdd(n, capKey, now, m.name, m.role, m.app) end
	for i = #crewBuf, n + 1, -1 do crewBuf[i] = nil end
	return crewBuf
end

-- The most crew members beside the captain.
DR.CREW_MAX = 8

-- Adds or updates a member (captain side and CRW). Returns the entry.
function DR.SetCrewMember(name, role, app)
	local k = W.Key(name)
	if not k or k == me() then return nil end
	local c = DR.char()
	local m = DR.CrewEntry(k)
	if not m then
		if #c.crew >= DR.CREW_MAX then return nil end
		m = { name = name }
		c.crew[#c.crew + 1] = m
	end
	m.name = name
	m.role = role == "lock" and "lock" or "helper"
	m.app = app ~= false
	DR.WasCrew(k, "mine")
	-- a crew member is never a customer
	local cust = DR.customers[k]
	if cust and not cust.crewRide then
		DR.customers[k] = nil
		W.Fire("DRIVE_REMOVED", cust, "crew")
	end
	W.Fire("DRIVE_CREW")
	DR.Changed()
	return m
end

-- Drops a member from my list (no messages; Drive_Team's RemoveCrew tells them).
function DR.DropCrewMember(k)
	local c = DR.char()
	for i, m in ipairs(c.crew) do
		if W.Key(m.name) == k then
			table.remove(c.crew, i)
			DR.peers[k] = nil
			if DR.openedBy == k then DR.openedBy = nil end
			if DR.ClearStay then DR.ClearStay(k) end
			W.Fire("DRIVE_CREW")
			DR.Changed()
			return true
		end
	end
	return false
end

-- "Add anyway": a helper without Wuber, trusted locally only (never a customer). role "L"
-- (or "lock"): a Warlock without Wuber who summons when the runner's button calls them.
function DR.AddPlainHelper(name, role)
	name = W.Clean(name, 48)
	if not W.Key(name) then return nil end
	local lock = role == "L" or role == "lock"
	local m = DR.SetCrewMember(name, lock and "lock" or "helper", false)
	if m and lock and not DR.CantSummon(W.Key(name)) then
		-- (3.0.0) on the list only while there is one to choose from; a driver who is no Warlock runs the service from now on
		if DR.Mode() == "raid" or DR.ChoosesCaster() then DR.AddSummoner(name)
		elseif DR.IsCaptain() and not DR.IsWarlock() then DR.char().runner = true end
	end
	if m and DR.offers then
		local o = DR.offers[W.Key(name)]
		if o and o.state ~= "waiting" then o.state = "yes" end -- (their card is up: their own Yes still makes them more than a plain helper)
	end
	-- the member windows learn it too (CRW carries plain helpers as P, plain summoners as S:
	-- never riders there)
	if m and DR.IsCaptain() and type(DR.SendCrew) == "function" then DR.SendCrew() end
	return m
end

function DR.AddPlainSummoner(name) return DR.AddPlainHelper(name, "L") end

-- Whether a crew member runs Wuber (a summoner without it is called in chat by the runner).
function DR.SummonerHasApp(k)
	if not k then return false end
	if k == me() then return true end
	local m = DR.CrewEntry(k)
	if m then return m.app ~= false end
	return DR.peers[k] ~= nil
end

---------------------------------------------------------------------------
-- The group
---------------------------------------------------------------------------

function DR.InRaid() return type(IsInRaid) == "function" and plain(IsInRaid()) == true end
function DR.InGroup() return W.InGroup() end

function DR.GroupSize()
	local n = type(GetNumGroupMembers) == "function" and tonumber(plain(GetNumGroupMembers())) or 0
	if not n or n < 1 then n = 1 end
	return n
end

-- Leading, or alone: this window is the one that invites.
function DR.IsLeader()
	if not W.InGroup() then return true end
	return type(UnitIsGroupLeader) == "function" and plain(UnitIsGroupLeader("player")) == true
end

-- Whether a group member (by key) leads the group.
function DR.IsLeaderKey(k)
	if not k then return false end
	if k == me() then return DR.IsLeader() end
	local unit = DR.units[k]
	if not unit or type(UnitIsGroupLeader) ~= "function" then return false end
	local ok, v = pcall(UnitIsGroupLeader, unit)
	return ok and plain(v) == true
end

local function addRosterUnit(out, mine, unit)
	local name = W.UnitName(unit)
	local key = W.Key(name)
	if key and key ~= mine then
		local class
		if type(UnitClass) == "function" then
			local ok, _, file = pcall(UnitClass, unit)
			class = ok and str(file) or nil
		end
		out[#out + 1] = { unit = unit, name = name, key = key, class = class }
	end
end

-- Everyone else in the group: { unit, name, key }.
function DR.Roster()
	local out = {}
	if DR.InRaid() then
		local mine = me()
		for i = 1, DR.GroupSize() do addRosterUnit(out, mine, "raid" .. i) end
	elseif W.InGroup() then
		local mine = me()
		local n = type(GetNumSubgroupMembers) == "function" and tonumber(plain(GetNumSubgroupMembers())) or 0
		for i = 1, (n or 0) do addRosterUnit(out, mine, "party" .. i) end
	end
	return out
end

function DR.Visible(unit)
	if not unit or type(UnitIsVisible) ~= "function" then return false end
	local ok, v = pcall(UnitIsVisible, unit)
	return ok and plain(v) == true
end

-- The same map as us (Undercity is right under the Ruins of Lordaeron). Unknown: the same.
function DR.SameMap(unit)
	local CM = rawget(_G, "C_Map")
	if not unit or type(CM) ~= "table" or type(CM.GetBestMapForUnit) ~= "function" then return true end
	local ok1, a = pcall(CM.GetBestMapForUnit, "player")
	local ok2, b = pcall(CM.GetBestMapForUnit, unit)
	a, b = ok1 and num(a) or nil, ok2 and num(b) or nil
	if not a or not b then return true end
	return a == b
end

-- DR.SimHooks (SPEC5, the test addon's shard-free test mode only): a table the test addon may set; nil in
-- normal play. Check points: SimHooks.here(unit) -> true = that rider counts as arrived;
-- SimHooks.shards(name) -> a number used as the Soul Shard count (for summoning `name`, when
-- given: the test mode stands in only for riders who run it too; nil = the real count);
-- SimHooks.castLine(line, name), SimHooks.peers() -> { [key] = name } (Drive_Net: while set,
-- this driver is off the public network and seen only by those), SimHooks.groupChat() -> true
-- when everyone in the group runs the test mode (Drive_Button: raid lines).
function DR.Here(unit)
	local sim = DR.SimHooks
	if sim and sim.here and unit then
		local ok, v = pcall(sim.here, unit)
		if ok and v == true then return true end
	end
	return DR.Visible(unit) and DR.SameMap(unit)
end

function DR.Online(unit)
	if not unit or type(UnitIsConnected) ~= "function" then return true end
	local ok, v = pcall(UnitIsConnected, unit)
	if not ok then return true end
	return plain(v) ~= false
end

-- A group member the game says is dead or a ghost. The game never shows its summon window to the dead (its
-- CONFIRM_SUMMON dialog has no whileDead), so a summon would be wasted. Unknown: not dead.
function DR.Dead(unit)
	local fn = rawget(_G, "UnitIsDeadOrGhost")
	if not unit or type(fn) ~= "function" then return false end
	local ok, v = pcall(fn, unit)
	return ok and plain(v) == true
end

-- The class file of a group member ("WARLOCK"), or nil.
function DR.UnitClassKey(k)
	local unit = k and DR.units[k]
	if not unit or type(UnitClass) ~= "function" then return nil end
	local ok, _, file = pcall(UnitClass, unit)
	return ok and str(file) or nil
end

-- (2.9.6) Whether the game itself says this group member is no Warlock; false while it says nothing (then the messages count).
function DR.NoWarlock(k)
	local class = DR.UnitClassKey(k)
	return class ~= nil and class ~= "" and class ~= "WARLOCK"
end

-- (2.9.6) Whose word counts about what a ride costs (its fare, a gift, "paid by hand"): my own windows and my
-- captain (DR.SteerKey), and the crew's Warlocks. A payment by trade counts from every crew window, as before.
function DR.GoldKey(k)
	return DR.TrustKey(k) and (DR.SteerKey(k) or not DR.NoWarlock(k))
end

---------------------------------------------------------------------------
-- Soul Shards and the ritual
---------------------------------------------------------------------------

function DR.Shards(forName)
	local sim = DR.SimHooks
	if sim and sim.shards then
		local ok, n = pcall(sim.shards, forName)
		if ok and num(n) then return num(n) end
	end
	local count = (C_Item and C_Item.GetItemCount) or rawget(_G, "GetItemCount")
	if type(count) ~= "function" then return nil end
	local ok, n = pcall(count, DR.SHARD_ITEM)
	return ok and num(n) or nil
end

local function knownSpell(name)
	if type(name) ~= "string" or name == "" then return false end
	local info = C_Spell and C_Spell.GetSpellInfo
	if type(info) ~= "function" then return false end
	local ok, found = pcall(info, name)
	if not ok then return false end
	if issecretvalue then
		local okS, is = pcall(issecretvalue, found)
		if not okS or is == true then return true end
	end
	return found ~= nil
end

-- Spellbook just after login (LRN-08): the game may not have loaded it for a few seconds, and an
-- unread book answers "no" to everything. A "no" is only believed once the book proves readable
-- (a spell every Warlock has is known) or 10 s have passed since login; before that DR.Ritual gives
-- a third value, true: "not sure yet", and the callers say nothing about it.
local BOOK_WAIT, BOOK_PROBE = 10, 686 -- (686: Shadow Bolt, a Warlock's first spell)
local loginAt, bookSig

local function bookReadable()
	local known = rawget(_G, "IsPlayerSpell") or rawget(_G, "IsSpellKnown")
	if type(known) ~= "function" then return false end
	local ok, yes = pcall(known, BOOK_PROBE)
	return ok and plain(yes) == true
end

local function bookDoubt()
	return loginAt ~= nil and GetTime() - loginAt < BOOK_WAIT and not bookReadable()
end

-- The summoning spell's name for /cast, whether this Warlock knows it, and (when not) whether
-- that "no" is too early to trust.
function DR.Ritual()
	local byId
	local getName = C_Spell and C_Spell.GetSpellName
	if type(getName) == "function" then
		local ok, n = pcall(getName, DR.RITUAL_ID)
		byId = ok and str(n) or nil
	end
	local o = DR.opts()
	-- (asked many times a minute: no table for the three names)
	local own = type(o.ritual) == "string" and o.ritual or ""
	if knownSpell(own) then return own, true end
	if knownSpell(DR.RITUAL_NAME) then return DR.RITUAL_NAME, true end
	if knownSpell(byId) then return byId, true end
	return own ~= "" and own or DR.RITUAL_NAME, false, bookDoubt() or nil
end

-- A Warlock (me, or one in my group) who cannot summon at all: the ritual is not learned. They click the portal like any other
-- class: nobody's turn, never on the "Who summons?" list, counted as a clicker. Their own Wuber says it (HI field 12); from an
-- older Wuber, or none, the level tells (a trainer teaches it at 20). Not known: false, they count as a Warlock who summons.
DR.RITUAL_LEVEL = 20
function DR.CantSummon(key)
	if not key then return false end
	if key == me() then
		if not DR.IsWarlock() then return false end
		local _, known, doubt = DR.Ritual()
		if known or not doubt then return not known end
		-- (just logged in, the book not read yet: who is too low for the spell cannot know it)
		local level = type(UnitLevel) == "function" and num(UnitLevel("player")) or 0
		return level >= 1 and level < DR.RITUAL_LEVEL
	end
	local peer = DR.peers[key]
	if peer and peer.ritual ~= nil then return peer.ritual == false end
	local unit = DR.units[key]
	if not unit or type(UnitLevel) ~= "function" then return false end
	local ok, v = pcall(UnitLevel, unit)
	local level = ok and num(v) or nil
	return level ~= nil and level >= 1 and level < DR.RITUAL_LEVEL
end

-- Ask again (2 s, 5 s, the end of the window, and SPELLS_CHANGED); screens refresh only when the answer changed.
local function askBookAgain()
	local _, known, doubt = DR.Ritual()
	local sig = known and "yes" or (doubt and "wait" or "no")
	if sig ~= bookSig then
		bookSig = sig
		W.Fire("DRIVE")
	end
end

W.On("SPELLS_CHANGED", askBookAgain)

W.OnLogin(function()
	loginAt = GetTime()
	local _, known, doubt = DR.Ritual()
	bookSig = known and "yes" or (doubt and "wait" or "no")
	for _, s in ipairs({ 2, 5, BOOK_WAIT + 0.1 }) do W.After(s, askBookAgain) end
end)

-- Seconds until this Warlock can cast the ritual again (0: ready; the GCD does not count).
function DR.RitualCooldown()
	local spell = DR.Ritual()
	local start, duration
	if C_Spell and type(C_Spell.GetSpellCooldown) == "function" then
		local ok, info = pcall(C_Spell.GetSpellCooldown, spell)
		if ok and type(plain(info)) == "table" then start, duration = num(info.startTime), num(info.duration) end
	elseif type(rawget(_G, "GetSpellCooldown")) == "function" then
		local ok, s, d = pcall(GetSpellCooldown, spell)
		if ok then start, duration = num(s), num(d) end
	end
	if not (start and duration) or duration <= 1.5 or start <= 0 then return 0 end
	return math.max(0, start + duration - GetTime())
end

---------------------------------------------------------------------------
-- The destination
---------------------------------------------------------------------------

-- The driver's set place, else where the driver stands. (3.0.0) A captain away from the one station: that station's place, as
-- the network says it (Drive.Net destHere).
function DR.Dest()
	local d = DR.char().dest
	if type(d) == "string" and d ~= "" then return d end
	local ok, name = pcall(W.DestHere)
	name = ok and str(name) or nil
	return name and DR.AwayStation() or name or "our spot"
end

-- The default max group: a party for a small crew, a raid of 10 once me + crew >= 3, 20
-- with two or more stations.
function DR.MaxGroup()
	local m = tonumber(DR.opts().maxGroup) or 0
	if m >= 3 then return math.min(40, m) end
	if DR.MultiStation and DR.MultiStation() then return 20 end
	return (#DR.char().crew + 1 >= 3) and 10 or 5
end

-- Riders in the group who are finished (arrived and paid) and can be removed right now to make room,
-- oldest finish first. Returns {} when kickAfter is off or this window is not the group leader.
function DR.FinishedInGroup()
	local out = {}
	if DR.opts().kickAfter == false or not (W.InGroup() and DR.IsLeader()) then return out end
	local t = GetTime()
	for _, c in pairs(DR.customers or {}) do
		local finished = c.state == "done" or c.state == "paid" or (c.state == "arrived" and c.gifted and not c.walked)
		if finished and not c.giftHeld and not DR.JustRefused(c) and DR.units[c.key] ~= nil and not DR.IsCrewKey(c.key) and not c.crewRide
			and (c.kicks or 0) < 3 and t - (c.kickedAt or -100) >= 8 then
			out[#out + 1] = c
		end
	end
	table.sort(out, function(a, b)
		local ta = a.doneAt or a.paidAt or a.arrivedAt or a.at or 0
		local tb = b.doneAt or b.paidAt or b.arrivedAt or b.at or 0
		if ta ~= tb then return ta < tb end
		if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
		return (a.key or "") < (b.key or "")
	end)
	return out
end

-- (2.6.4 05b) Clicker's "Stay a minute for the next portal" expiry timestamps by crew key.
DR.stayUntil = DR.stayUntil or {}

function DR.ApplyStay(from, a, now)
	if not from or from == me() or not DR.IsCrewKey(from) then return end
	local sec = tonumber(a) or 0
	if sec < 0 then sec = 0 elseif sec > 120 then sec = 120 end
	DR.stayUntil = DR.stayUntil or {}
	DR.stayUntil[from] = sec > 0 and ((now or GetTime()) + sec) or 0
	DR.Changed()
end

function DR.IsStaying(k)
	local t = k and DR.stayUntil and DR.stayUntil[k]
	return type(t) == "number" and t > GetTime()
end

function DR.ClearStay(k)
	if not DR.stayUntil then return end
	if k == nil then
		for sk in pairs(DR.stayUntil) do DR.stayUntil[sk] = nil end
	else
		DR.stayUntil[k] = nil
	end
end

-- Crew members whose [Stay] timer expired (or who sent STAY~1~0) and can be removed when kickAfter is on.
function DR.ExpiredStayCrew()
	local out = {}
	if DR.opts().kickAfter == false or not (W.InGroup() and DR.IsLeader()) then return out end
	if DR.LastRide and DR.LastRide() then return out end
	local t = GetTime()
	local stay = DR.stayUntil
	if type(stay) ~= "table" then return out end
	for _, m in ipairs(DR.char().crew or {}) do
		local k = W.Key(m.name)
		if k and DR.units[k] ~= nil and stay[k] ~= nil and t >= stay[k]
			and (m.kicks or 0) < 3 and t - (m.kickedAt or -100) >= 8 then
			out[#out + 1] = { name = m.name, key = k, kicks = m.kicks, kickedAt = m.kickedAt, entry = m }
		end
	end
	table.sort(out, function(a, b)
		local ta = stay[a.key] or 0
		local tb = stay[b.key] or 0
		if ta ~= tb then return ta < tb end
		return a.key < b.key
	end)
	return out
end

-- Seats available for taking another rider (counts freeable finished riders as free seats).
function DR.FreeSeats()
	local maxG = DR.MaxGroup and tonumber(DR.MaxGroup()) or tonumber(DR.opts().maxGroup) or 5
	if maxG < 3 then maxG = 5 end
	local size = DR.GroupSize and DR.GroupSize() or 1
	-- (4.2.1) the seats that my open invites keep
	local invited = DR.InvitedSeats and DR.InvitedSeats() or DR.Count and DR.Count("invited") or 0
	local freeable = #DR.FinishedInGroup()
	return math.max(0, maxG - size - invited + freeable)
end

---------------------------------------------------------------------------
-- The import of RitualRidesDB (once per account, and per character)
---------------------------------------------------------------------------

-- (2.3.2: not autoPublic: Ritual Rides' "on" was its default too; inviting public chat
-- buyers is turned on only through Wuber's warning)
local IMPORT_OPTS = {
	"keywords", "autoInvite", "autoAccept", "maxGroup", "inviteCap", "inviteTimeout", "autoTrade",
	"acceptUnder", "kickAfter", "watchPublic", "remindPay", "needShards", "lowShards", "adEvery",
	"adChannels", "watchChannels", "autoBlock", "tellBlocked", "ritual", "helpSeen", "whisperMode",
}
local TEMPLATE_KINDS = { advert = true, greet = true, price = true, offer = true, pay = true, thanks = true,
	tip = true, short = true, busy = true, refuse = true }

local function lineTime(line) return tonumber(tostring(line):match("^(%d+),")) or 0 end

-- Appends the lines of `from` to `into`, sorted by time, exact duplicates once.
local function mergeLines(into, from)
	if type(from) ~= "table" then return end
	local seen, all = {}, {}
	for _, line in ipairs(into) do
		if type(line) == "string" and not seen[line] then seen[line] = true all[#all + 1] = line end
	end
	for _, line in ipairs(from) do
		if type(line) == "string" and #line < 400 and not seen[line] then seen[line] = true all[#all + 1] = line end
	end
	for i, line in ipairs(all) do all[i] = { t = lineTime(line), i = i, line = line } end
	table.sort(all, function(a, b)
		if a.t ~= b.t then return a.t < b.t end
		return a.i < b.i
	end)
	for i = #into, 1, -1 do into[i] = nil end
	for i, e in ipairs(all) do into[i] = e.line end
end

local function mergeHours(into, from)
	if type(from) ~= "table" then return end
	for k, v in pairs(from) do
		v = tonumber(v)
		if type(k) == "string" and k:match("^%d%d%d%d%d%d%d%d%d%d$") and v and v == v and v >= 0 then
			into[k] = math.max(tonumber(into[k]) or 0, math.floor(v))
		end
	end
end

-- RR's blocked names into Wuber's list (entries already there are kept). `skip`: keys not to
-- take (blocked in RR at the import: unblocking one in Wuber since then stays done).
local function mergeBlocklist(rr, d, skip)
	if type(rr.blocklist) ~= "table" then return end
	for k, v in pairs(rr.blocklist) do
		local key = type(k) == "string" and W.Key(k)
		if key and d.blocklist[key] == nil and not (skip and skip[key]) then
			local reason, at = "", ""
			if type(v) == "table" then
				reason = type(v.reason) == "string" and v.reason or ""
				at = type(v.at) == "string" and v.at or ""
			elseif type(v) == "string" then
				reason = v
			end
			d.blocklist[key] = { reason = W.Clean(reason, 80), at = W.Clean(at, 20) }
		end
	end
end

local function mergeLog(rr, d)
	if type(rr.log) ~= "table" then return end
	local l = d.log
	mergeLines(l.rides, rr.log.rides)
	mergeLines(l.asks, rr.log.asks)
	if DR.LogRewritten then DR.LogRewritten() end -- (3.0.2) lines may stand elsewhere now: Drive.Log reads them all again
	for _, k in ipairs({ "open", "seen", "wreq", "wdec", "rivals" }) do mergeHours(l[k], rr.log[k]) end
end

local function rrStats(rr)
	local s = type(rr.stats) == "table" and rr.stats or {}
	local r, c = tonumber(s.rides), tonumber(s.copper)
	r = (r and r == r and r > 0) and math.floor(r) or 0
	c = (c and c == c and c > 0) and math.floor(c) or 0
	return r, c
end

local function importAccount(rr, d)
	local o = d.opts
	for _, k in ipairs(IMPORT_OPTS) do
		local v = rr[k]
		if v ~= nil then
			local ok, clean = pcall(DR.CleanOpt, k, v)
			if ok and clean ~= nil then o[k] = clean end
		end
	end
	if rr.oneAtATime == true then o.maxGroup = 0 end -- (as in DR.InitDB)
	if type(rr.templates) == "table" then
		for kind, text in pairs(rr.templates) do
			if TEMPLATE_KINDS[kind] and type(text) == "string" and text ~= "" then
				local t = W.Clean(text, DR.TEXT_MAX)
				local spam = DR.TemplateSpam or W.SentenceSpam
				local okS, why = pcall(spam, t)
				if okS and not why then d.templates[kind] = t end
			end
		end
	end
	mergeBlocklist(rr, d)
	mergeLog(rr, d)
	local r, c = rrStats(rr)
	d.stats.rides = d.stats.rides + r
	d.stats.copper = d.stats.copper + c
	local b = d.bell
	if type(rr.bell) == "string" then b.name = W.Clean(rr.bell, 48) end
	if type(rr.bellTeam) == "table" then
		for _, k in ipairs(rr.bellTeam) do
			k = type(k) == "string" and W.Key(k)
			if k and #b.team < 8 then b.team[#b.team + 1] = k end
		end
	end
	if type(rr.bellLead) == "string" then b.lead = W.Clean(rr.bellLead, 48) end
	if type(rr.bellService) == "string" then b.service = W.Clean(rr.bellService, 48) end
	local bt = d.button
	if type(rr.pos) == "table" then
		local p = {}
		for k, v in pairs(rr.pos) do
			if type(v) == "string" or type(v) == "number" then p[k] = v end
		end
		bt.pos = p
	end
	local sc = tonumber(rr.scale)
	if sc and sc == sc then bt.scale = math.max(0.5, math.min(3, sc)) end
	for _, k in ipairs({ "sizeSet", "locked", "shown" }) do
		if type(rr[k]) == "boolean" then bt[k] = rr[k] end
	end
	if type(rr.key) == "string" and rr.key ~= "" then bt.key = W.Clean(rr.key, 40) end
end

-- The team of RR: full names only (first-name entries skipped with one note).
local function rrTeam(rr)
	local names, skipped, seen = {}, 0, {}
	local function add(list)
		if type(list) ~= "table" then return 0 end
		local n = 0
		for _, name in ipairs(list) do
			local k = type(name) == "string" and W.Key(name)
			if k then
				n = n + 1
				if not k:find(" ", 1, true) then
					skipped = skipped + 1
				elseif not seen[k] then
					seen[k] = true
					names[#names + 1] = W.Clean(name, 48)
				end
			end
		end
		return n
	end
	if add(rr.team) == 0 then
		if add(rawget(_G, "RitualRides_Team")) == 0 then add(rawget(_G, "GigaLocksTeam")) end
	end
	return names, skipped
end

local function importChar(rr)
	local c = DR.char()
	local price = tonumber(rr.price)
	if price and price == price then
		c.price = math.max(W.MIN_PRICE or 5000, math.min(99999999, math.floor(price)))
	end
	-- (the old addon's default service name is never taken)
	if type(rr.service) == "string" and rr.service ~= "" and not rr.service:lower():find("ritual%s*rides") then
		local name, why = W.CleanService(rr.service, W.myName)
		if not why then c.service = name end
	end
	if type(rr.dest) == "string" then c.dest = W.Clean(rr.dest, 32) end
	if type(rr.destWords) == "string" then c.destWords = W.Clean(rr.destWords, 120) end
	if type(rr.caster) == "string" then
		-- RR: "" = whoever clicks; Wuber: "" = me, "-" = whoever clicks
		c.caster = rr.caster == "" and "-" or W.Clean(rr.caster, 48)
	end
	if type(rr.paused) == "boolean" then c.paused = rr.paused end

	c.rrChar = true
	-- a crew only for a Warlock: an alt of another class on the same account stays a rider
	if not DR.IsWarlock() then return end
	local names, skipped = rrTeam(rr)
	local mine = me()
	local crew = {}
	for _, name in ipairs(names) do
		if W.Key(name) ~= mine then crew[#crew + 1] = { name = name, role = "lock", app = true } end
	end
	if skipped > 0 then
		W.Print(W.Plural(skipped, "Your old summoning addon's team had %d first name only: left out. Add them in Drive > Crew.", "Your old summoning addon's team had %d first names only: left out. Add them in Drive > Crew."))
	end
	if #crew > 0 then
		c.crew = crew
		-- the captain: the caster if set and in the team, else the first of me + team by key
		local all = { { key = mine, name = W.myName } }
		for _, m in ipairs(crew) do all[#all + 1] = { key = W.Key(m.name), name = m.name } end
		local cap
		local want = W.Key(c.caster)
		if want then
			for _, e in ipairs(all) do
				if e.key == want then cap = e end
			end
			if not cap and not want:find(" ", 1, true) then
				local found, many = nil, false
				for _, e in ipairs(all) do
					if e.key and e.key:match("^(%S+)") == want then
						if found then many = true end
						found = e
					end
				end
				if not many then cap = found end
			end
		end
		if not cap then
			table.sort(all, function(a, b) return (a.key or "") < (b.key or "") end)
			cap = all[1]
		end
		c.captain = (cap.key == mine) and "" or (cap.name or "")
		c.wizard = true
	end
	c.rrChar = true
end

-- What RR recorded between the import and its retirement (the retire card's "Later", or
-- logging in with RR still on): the first login after RR stops driving merges it once.
-- Blocked names new since the import, log lines (duplicates once, hours the max), and the
-- stats RR added since the import's snapshot.
local function mergeRetired(rr, d)
	local imp = d.imported
	mergeBlocklist(rr, d, type(imp.rrBlocked) == "table" and imp.rrBlocked or nil)
	mergeLog(rr, d)
	if type(imp.rrStats) == "table" then
		local r, c = rrStats(rr)
		local r0, c0 = tonumber(imp.rrStats.rides) or 0, tonumber(imp.rrStats.copper) or 0
		if r > r0 then d.stats.rides = d.stats.rides + (r - r0) end
		if c > c0 then d.stats.copper = d.stats.copper + (c - c0) end
	end
end

-- What the import saw of RR (for the merge at retirement).
local function importSnapshot(rr, imp)
	local r, c = rrStats(rr)
	imp.rrStats = { rides = r, copper = c }
	local keys = {}
	for k in pairs(type(rr.blocklist) == "table" and rr.blocklist or {}) do
		local key = type(k) == "string" and W.Key(k)
		if key then keys[key] = true end
	end
	imp.rrBlocked = keys
end

-- Once, when RR stops driving (the retire click, or the first login without it driving).
function DR.MergeRetired()
	local rr = rawget(_G, "RitualRidesDB")
	local d = DR.db or DR.InitDB()
	if type(rr) ~= "table" or not d or type(d.imported) ~= "table" or d.imported.retiredMerge then return false end
	local ok, err = pcall(mergeRetired, rr, d)
	if not ok then W.Error("import", err) end
	d.imported.retiredMerge = (type(time) == "function" and time()) or 0
	return true
end

-- The old addon's per-character settings (account-wide in its saved data), kept in WuberDB
-- whenever its data is loaded: a Warlock alt that logs in after
-- the old addon was switched off still gets them. 90 days.
local SEED_KEYS = { "price", "service", "dest", "destWords", "caster", "paused" }
local SEED_KEEP = 90 * 86400

local function seedOf(rr)
	local seed = {}
	for _, k in ipairs(SEED_KEYS) do
		local v = rr[k]
		if type(v) == "string" or type(v) == "number" or type(v) == "boolean" then seed[k] = v end
	end
	local names = rrTeam(rr)
	seed.team = names
	seed.at = (type(time) == "function" and time()) or 0
	return seed
end

local function freshSeed(d)
	local imp = type(d.imported) == "table" and d.imported or nil
	local seed = imp and imp.charSeed
	if type(seed) ~= "table" then return nil end
	local t = (type(time) == "function" and time()) or 0
	if tonumber(seed.at) and t - seed.at > SEED_KEEP then return nil end
	return seed
end

-- One-time import of RitualRidesDB (or, once the old addon is switched off, of the settings
-- seed kept from it). true when anything came over.
function DR.ImportRR()
	local rr = rawget(_G, "RitualRidesDB")
	local d = DR.db or DR.InitDB()
	if not d then return false end
	if type(rr) ~= "table" then
		-- the old addon is off: its seed for a character that never imported
		local seed = freshSeed(d)
		if not seed or DR.char().rrChar == true then return false end
		local ok, err = pcall(importChar, seed)
		if not ok then W.Error("import", err) end
		DR.char().rrChar = true
		W.Fire("DRIVE_CREW")
		DR.Changed()
		return true
	end
	local did = false
	if d.imported == nil then
		local ok, err = pcall(importAccount, rr, d)
		if not ok then W.Error("import", err) end
		local rrv = rawget(_G, "RitualRides")
		local from = type(rrv) == "table" and type(rrv.VERSION) == "string" and rrv.VERSION or "1.4.1"
		d.imported = { at = (type(time) == "function" and time()) or 0, from = W.Clean(from, 12) }
		pcall(importSnapshot, rr, d.imported)
		-- imported with RR already retired: nothing more can come later
		if DR.Lock() ~= "rr" then d.imported.retiredMerge = d.imported.at end
		did = true
	elseif DR.Lock() ~= "rr" and DR.MergeRetired() then
		did = true
	end
	if type(d.imported) == "table" then
		local okS, seed = pcall(seedOf, rr)
		if okS and type(seed) == "table" then d.imported.charSeed = seed end
	end
	if DR.char().rrChar ~= true then
		local ok, err = pcall(importChar, rr)
		if not ok then
			W.Error("import", err)
			DR.char().rrChar = true
		end
		did = true
	end
	if did then
		W.Fire("DRIVE_CREW")
		DR.Changed()
	end
	return did
end

---------------------------------------------------------------------------
-- The queue snapshot (a /reload mid-ride, solo)
---------------------------------------------------------------------------

local SNAP = { "key", "name", "state", "source", "order", "paid", "price", "tries", "caster", "cashier",
	"greeted", "thanked", "reminded", "walked", "wuberRide", "wuberBuyer", "wuberLabel", "wuberPrice", "dest", "station", "wuberVer", "prepaid",
	"paidAt", "gifted", "guildGift",
	"giftTell", -- (4.2.1) the rider has still to be told of their gift, also after a /reload
	"wished", "byCrew", -- (4.2.1) they asked for a ride here, or in another window of the crew: never a clicker by one click, also after a /reload (DR.CanBeClicker)
	"crewRide", -- (2.7.0) one of the crew being summoned
	"crewOnly", -- (3.0.0) only the crew heard them: after those who asked here
	"booked", "mate", "spared", -- (3.0.0) booked through Wuber; what the game said of the rider's guild (Drive.Book)
	"stayed", -- (3.0.3) had paid when the driver pressed Stop: still invited
	"guildHouse", "guildLine", "guildCounted", -- (2.8.2) a guild ride on the house, its 0g log line, counted once
	-- (2.4 fix round, HUNT-120) an automatic invite stays one (Oops is still offered, an Oops clicked is still owed);
	-- (HUNT-126) "gone": a paid rider who has left the group (his row stays for the thanks). Old saved data has none of them.
	"auto", "autoMsg", "oops", "gone",
	-- (r54 FAB-11) the place the rider booked: without it a restored rider took whatever place the window read first
	-- after the login (the continent, "Kalimdor") and was dropped as "moved" once the real place came back
	"forPlace",
	-- (accept lower price) the price agreed in public chat and its place; old saved data has neither (the normal price)
	"agreed", "agreedFor",
	-- (3.0.0) what a lead offered while the ride costs more: they are told the price before any invite
	"lowOffer",
	-- (2.9.1) WUBER HOUR ride lock across /reload
	"wuberHour", "agreedPrice", "baller", "ballerTip",
	-- (2.9.6) a crew window says this ride is settled and the driver decides; old saved data has none
	"crewSays",
	-- (2.9.12) they called the ride off: before the summon and took one all the same (calledOff), or during it (cancelled)
	"cancelled", "calledOff",
	"saidNo", -- (3.0.0) the game says they declined the summon box
	-- (3.0.0) the place they have named since, where the driver does not go (DR.WantsElsewhere)
	"wants",
	-- (3.0.0) they said no to the summon
	"refused" }

local function saved(c)
	local s = {}
	for _, k in ipairs(SNAP) do
		local v = c[k]
		if type(v) == "string" or type(v) == "number" or type(v) == "boolean" then s[k] = v end
	end
	return s
end

local function snapshot()
	if not DR.on then return end
	local list, clock = {}, GetTime()
	for _, c in pairs(DR.customers) do
		-- (AU24-36) a rider still waiting in the queue (not invited yet) is saved too
		if DR.Rank and (DR.Rank(c.state) >= DR.Rank("joined") or c.state == "queued" or c.state == "invited") then
			local s = saved(c)
			if c.refused and DR.SaidNoSave then s.no = DR.SaidNoSave(c.key, saved) end -- (3.0.0) the ride they said no to
			-- an invited rider: how long the invite has been out, so its deadline carries over
			if c.state == "invited" then s.inviteAge = math.max(0, clock - (c.invitedAt or c.at or clock)) end
			-- (3.0.0) a waiting one: how long ago they asked, so nobody is invited long after it (DR.QUEUE_TTL)
			if c.state == "queued" then s.askAge = math.max(0, clock - (c.at or clock)) end
			-- (3.0.0) a summon on the rider's screen: how long already (DR.WAIT_TTL)
			if c.state == "waiting" then s.waitAge = math.max(0, clock - (c.endAt or c.at or clock)) end
			list[#list + 1] = s
		end
	end
	-- (r28 AUD-49b) the friends in the group who came with a rider ("came with Dan?"), in order:
	-- read back from the roster they would look like riders once that rider has arrived
	local with = {}
	for k, c in pairs(DR.customers) do
		if c.cameWith and c.state == "lead" and DR.units[k] then
			with[#with + 1] = { key = k, name = c.name, cameWith = c.cameWith, order = c.order }
		end
	end
	table.sort(with, function(x, y) return (tonumber(x.order) or 0) < (tonumber(y.order) or 0) end)
	-- 2.3.0: the rides paid by trade (DR.IsRider)
	local paid = DR.RecentPaidSave and DR.RecentPaidSave() or nil
	-- (3.0.0) who is in the group and off the list (called off, taken off by hand), and who is a friend that helps: read from the roster they
	-- would be riders to summon again. Not one who only lost the connection.
	local off
	for k in pairs(DR.units) do
		local v = DR.helpers[k] and "helper" or DR.ignored[k]
		if v == true or v == "helper" then off = off or {} off[k] = v end
	end
	local stopped = DR.StopSave and DR.StopSave(saved) or nil -- (3.0.3) turned away by a Stop a moment ago: their open invite may still be taken
	DR.char().queue = (#list > 0 or paid or off or stopped) and { at = (type(time) == "function" and time()) or 0, list = list, paid = paid,
		with = #with > 0 and with or nil, off = off, stopped = stopped } or nil
	DR.char().raidList = DR.RaidSave and DR.RaidSave() or nil -- (3.0.0) the list of raid summons
end
DR.Snapshot = snapshot

local function restore()
	local c = DR.char()
	local q = c.queue
	c.queue = nil
	if type(q) == "table" and DR.RecentPaidLoad then DR.RecentPaidLoad(q.paid) end
	if type(q) ~= "table" or type(q.list) ~= "table" then return end
	local t = (type(time) == "function" and time()) or 0
	if not tonumber(q.at) or t - q.at > 600 or t < q.at then return end
	if DR.StopLoad then DR.StopLoad(q.stopped, t - q.at) end -- (3.0.3)
	-- (r28 AUD-49) the saved riders are back on the list before the roster is read: read
	-- first, the second of them looked like a friend who "came with" the first (DROP to the crew)
	local units = {}
	local roster = DR.Roster()
	-- (3.0.0) the game does not name everybody yet: who is missing may still be here, and DR.SyncRoster looks again
	local short = W.InGroup() and #roster < DR.GroupSize() - 1
	for _, m in ipairs(roster) do units[m.key] = m.unit end
	DR.units = units
	for k, v in pairs(type(q.off) == "table" and q.off or {}) do -- (who is not in the group any more goes as the roster is read, DR.SyncRoster)
		if type(k) == "string" then DR.ignored[k], DR.helpers[k] = true, v == "helper" or nil end
	end
	local list = {} -- in the order they came (the saved list is in no order)
	for _, s in ipairs(q.list) do if type(s) == "table" then list[#list + 1] = s end end
	table.sort(list, function(x, y) return (tonumber(x.order) or 0) < (tonumber(y.order) or 0) end)
	local clock = GetTime()
	for _, s in ipairs(list) do
		local k = type(s) == "table" and W.Key(s.key)
		-- (HUNT-126) a paid rider who had already left the group when the queue was saved comes back as the live
		-- list kept him (DR.SyncRoster leaves a "gone" row alone); anybody else must still be in the group
		local waiting = s.state == "queued" -- (AU24-36) not invited yet: not in the group, back as queued, as old as it is
		local asked = waiting and (tonumber(s.askAge) or 0) + (t - q.at) or 0
		-- an invited rider who has not joined: still invited (no second invite goes out); one who joined meanwhile is joined
		local invited = s.state == "invited" and not DR.units[k or ""]
		-- (3.0.0) paid, and out of the group while there was no window: "gone" from now on, for the thanks, while a live row would be kept
		local went = k and s.state == "paid" and not (s.gone or s.thanked or short or DR.units[k]) and t - q.at <= 120
		local here = k and (waiting or invited or short or DR.units[k] or went or (s.state == "paid" and s.gone == true))
		if here and asked <= (DR.QUEUE_TTL or 900) and (not DR.IsCrewKey(k) or s.crewRide) and DR.Rank and (waiting or s.state == "invited" or DR.Rank(s.state) >= DR.Rank("joined")) and not (waiting and DR.units[k]) then
			local cust = DR.customers[k]
			if not cust and DR.Create then cust = DR.Create(s.name or k, waiting and "queued" or invited and "invited" or "joined", s.source or "group") end
			if cust then
				for _, key in ipairs(SNAP) do
					if key ~= "key" and key ~= "order" and s[key] ~= nil then cust[key] = s[key] end
				end
				if waiting then cust.state = "queued"
				elseif invited then cust.state = "invited"
				elseif DR.Rank(cust.state) < DR.Rank("joined") then cust.state = "joined" end
				if cust.state == "summoning" and (not cust.caster or cust.caster == "" or W.Key(cust.caster) == me()) then
					cust.state, cust.caster, cust.castAt, cust.endAt = "joined", nil, nil, nil
					cust.castCut = cust.wuberRide ~= nil or nil -- (Drive.Net looks a moment later whether the summon is gone)
				end
				if cust.state == "summoning" then cust.heldOver = clock end -- (3.0.0: another Warlock's; it may have ended meanwhile, Drive.Queue)
				cust.cameWith, cust.helperOf = nil, nil
				cust.at = clock - asked
				cust.inviteAge = nil
				if invited then cust.invitedAt = clock - (tonumber(s.inviteAge) or 0) end
				if went then cust.gone, cust.goneAt = true, clock end
				if cust.state == "arrived" then cust.arrivedAt = clock end
				-- (3.0.0) it goes on from there; one that is over by now has ten seconds left, to see whether it has brought them
				if cust.state == "waiting" and tonumber(s.waitAge) then
					cust.endAt = clock - math.min(math.max(0, tonumber(s.waitAge)) + (t - q.at), (DR.WAIT_TTL or 130) - 10)
				end
				if cust.guildHouse then cust.price = 0 end
				-- (3.0.0) saved by an older Wuber, with a coupon or a raincheck that covered it: they were told that nothing is owed
				if (s.coupon or s.voucher) and (tonumber(s.price) or 0) <= 0 and DR.Rank(cust.state) < DR.Rank("paid") then cust.gifted = true end
				if cust.refused then
					if DR.SaidNoLoad then DR.SaidNoLoad(k, s.no, t - q.at) end
					cust.doneAt = clock - (type(s.no) == "table" and tonumber(s.no.noAge) or 0) - (t - q.at) -- (DR.JustRefused)
				end
			end
		end
	end
	-- (r28 AUD-49b) the friends who came with a rider, still in the group, are "came with" rows
	-- again, as DR.SyncRoster makes them (only the leader decides; the crew is told, DROP).
	-- Old saved data has no such list.
	local open = DR.Selling and DR.Selling() and DR.Role() == "driver"
	if type(q.with) == "table" and open and DR.IsLeader() and DR.Create then
		for _, s in ipairs(q.with) do
			local k = type(s) == "table" and W.Key(s.key)
			local by = k and type(s.cameWith) == "string" and s.cameWith or nil
			local rider = by and DR.customers[W.Key(by)]
			-- (HUNT-126) the rider they came with may be a paid rider who has left: the question stays open
			if rider and (DR.units[rider.key] or rider.gone) and DR.units[k] and not DR.customers[k] and not DR.IsCrewKey(k)
				and not DR.ignored[k] and not (DR.NeverRider and DR.NeverRider(k)) then
				local cust = DR.Create(type(s.name) == "string" and s.name or k, "lead", "group")
				if cust then
					cust.cameWith, cust.helperOf, cust.heardBy, cust.msg = by, by, me(), nil
					if DR.Send then DR.Send("DROP", cust.name) end
				end
			end
		end
	end
	if DR.SyncRoster then DR.SyncRoster() end
	DR.Changed()
end
DR.RestoreQueue = restore

W.On("PLAYER_LOGOUT", function()
	for _, c in pairs(DR.customers or {}) do
		if c.giftHeld and DR.GiftSettle then W.Safe("gift", DR.GiftSettle, c, "later") end -- (3.0.0) nobody can take it back after this (4.2.1, "later": the rider is told after the /reload)
	end
	snapshot()
end)

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

DR.on = false

W.OnLogin(function()
	DR.InitDB()
	if DR.OopsMigrate then DR.OopsMigrate() end -- (#862) Drive.Book: a 2.6.5 Oops gets its hold
	rrLock = rrDriving()
	DR.char()
	-- (the old addon's data, or the seed kept from it: read here, at login, never at load)
	if type(rawget(_G, "RitualRidesDB")) == "table" or freshSeed(DR.db) then DR.ImportRR() end
	DR.helpSeen = DR.opts().helpSeen == W.Build()
	if rrLock then return end -- an old Ritual Rides drives: nothing of the engine runs
	DR.on = true
	if DR.StartTeam then DR.StartTeam() end
	restore() -- (r28 AUD-49) before the roster is read, so the saved riders are riders again
	if DR.SyncRoster then DR.SyncRoster() end
	if DR.RaidRestore then DR.RaidRestore() end
	if W.InGroup() and DR.Hello then DR.Hello(true) end
	W.Every(1, function() if DR.Tick then DR.Tick() end end)
	DR.Changed()
end)
