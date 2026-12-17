-- Wuber Lab Bar, "Auto test": the whole 2.6.5 two-account test by itself (developer only, never ship).
-- Both accounts press "Auto test". The Warlock is A (the driver); the other is B (the rider); Shift-click forces B.
-- A leads: it tells B which step to run by addon whisper, B answers PASS or FAIL. Both print each check in chat
-- and save it in WuberLabNetLog.auto (read with read-netlog.py).
--
-- The game blocks a reload from an addon, so the two reloads B needs (and the save at the end) are one big secure
-- button that the tester presses. Everything else runs from timers, and never in a fight. Wuber is only asked to do
-- what its own buttons and timers do (open the window, open or close as a driver); the channel calls are
-- JoinTemporaryChannel and LeaveChannelByName, which Wuber already makes from timers.

local T = WuberLabNetTest
if not T then return end

local PREFIX, MEET, FILL = "WCKF", "zzAutoTest", "zzSlot"
local TIP = "Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates."
local FIND_WITHIN, QUIET_FOR, STAYS_FOR, ROUND_MAX = 30, 180, 120, 2400
local NO_SEED_WITHIN = 60
local KEEP_RUNS = 10
-- the AFK nudge: the game logs a still character out after about 30 minutes, and an addon can't fake a key press
local NUDGE_EVERY, TEST_MINUTES, NUDGE_STOP = 480, 25, 3600
local NUDGE = "Lab: tap a key on this window now (stops the AFK logout)"
-- the rider's saved knowledge that the fresh-rider step sets aside and puts back
local FORGET = { "seenDrivers", "peers", "directory", "chanCycle", "favs", "rides" }

local listener, reloadBtn, reloadText
local gen = 0
local tips, chatLeaks = {}, {} -- the slot tip lines and channel names seen in chat, this session

local function W() return rawget(_G, "Wuber") end
local function stamp() return type(date) == "function" and date("%H:%M:%S") or "?" end
local function clock() return type(GetTime) == "function" and GetTime() or 0 end
local function say(msg) print("|cffcd7df5AT|r " .. msg) end
local function short(name) return (tostring(name):match("^[^-]+")) or tostring(name) end
local function me() return type(UnitName) == "function" and UnitName("player") or "?" end
local function inCombat() return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false end
local function epoch() return type(time) == "function" and time() or math.floor(clock()) end
local function afk() return type(UnitIsAFK) == "function" and UnitIsAFK("player") == true end
local function horde() return type(UnitFactionGroup) == "function" and UnitFactionGroup("player") == "Horde" end

-- the run's state (per character): it survives a reload
local function state()
	WuberLabBarDB = WuberLabBarDB or {}
	return WuberLabBarDB.auto
end

local function later(sec, fn)
	local mine = gen
	C_Timer.After(sec, function() if mine == gen then fn() end end)
end
-- never in a fight: the action waits until it is over
local function calm(fn)
	if inCombat() then later(5, function() calm(fn) end) else fn() end
end
-- look once a second until good() says true, at most "limit" seconds: done(true/false, seconds it took)
local function untilTrue(limit, good, done)
	local began = clock()
	local function look()
		local took = math.floor((clock() - began) * 10 + 0.5) / 10
		if good() then return done(true, took) end
		if took >= limit then return done(false, took) end
		later(1, look)
	end
	look()
end

---------------------------------------------------------------------------
-- results
---------------------------------------------------------------------------

-- the account-wide copy the reader script looks at
local function mirror()
	local s = state()
	if not s then return end
	WuberLabNetLog = type(WuberLabNetLog) == "table" and WuberLabNetLog or {}
	local all = WuberLabNetLog.auto or {}
	WuberLabNetLog.auto = all
	local mine
	for _, r in ipairs(all) do
		if r.id == s.id then mine = r end
	end
	if not mine then
		mine = { id = s.id }
		all[#all + 1] = mine
		while #all > KEEP_RUNS do table.remove(all, 1) end
	end
	mine.role, mine.me, mine.partner, mine.started, mine.ended, mine.done = s.role, me(), s.partner, s.started, s.ended, s.done
	mine.checks = s.checks
end

-- ok true: PASS, false: FAIL, nil: a note (not counted)
local function record(name, ok, detail)
	local s = state()
	if not s then return end
	local word = ok == nil and "INFO" or ok and "PASS" or "FAIL"
	local away = afk()
	if away then detail = ((detail and detail ~= "") and (detail .. " ") or "") .. "[AFK]" end
	s.checks[#s.checks + 1] = { t = stamp(), name = name, result = word, detail = detail or "", afk = away }
	local color = ok == nil and "|cffaaaaaa" or ok and "|cff66ff66" or "|cffff6666"
	say(color .. word .. "|r " .. name .. (detail and detail ~= "" and (": " .. detail) or ""))
	mirror()
end

---------------------------------------------------------------------------
-- what the steps read and do
---------------------------------------------------------------------------

local function channelNames()
	local out = {}
	if type(GetChannelList) ~= "function" then return out end
	local res = { pcall(GetChannelList) }
	if not res[1] then return out end
	for i = 2, table.maxn(res), 3 do
		if type(res[i + 1]) == "string" then out[#out + 1] = res[i + 1] end
	end
	return out
end
local function walkName(name)
	local w = W()
	local ch = w and w.Mod and w.Mod("Net.Channels")
	if ch and ch.isName then
		local ok, yes = pcall(ch.isName, name)
		if ok then return yes and true or false end
	end
	return name:lower():find("^wuber") ~= nil
end
local function wuberChannels()
	local out = {}
	for _, n in ipairs(channelNames()) do
		if walkName(n) then out[#out + 1] = n end
	end
	table.sort(out)
	return out
end
-- what a "still in a channel" failure needs to be understood: why Wuber thinks it is in use
local function stillIn(c)
	if #c == 0 then return "" end
	local text = table.concat(c, ", ")
	local w = W()
	if w and w.ChannelSlots then
		local ok, d = pcall(w.ChannelSlots)
		if ok and type(d) == "table" then text = text .. " (role " .. tostring(d.role) .. ", in use " .. tostring(d.used) .. ")" end
	end
	return text
end
local function listed(name)
	local w = W()
	local key = w and w.Key(name)
	return key ~= nil and w.drivers[key] ~= nil and not w.IsHidden(key)
end
local function openWindow(screen)
	local w = W()
	if w and w.UI and w.UI.Show then pcall(w.UI.Show, screen) end
end
local function closeWindow()
	local w = W()
	if w and w.UI and w.UI.Toggle then pcall(w.UI.Toggle, false) end
end
local function isOpen()
	local w = W()
	local dr = w and w.Drive
	return dr and dr.IsOpen and dr.IsOpen() and true or false
end
-- Wuber lets a test build open with no crew while this is on: this session only, never saved
local function crewWaiver(on)
	local w = W()
	local s = state()
	-- while it is on, Wuber answers, invites and whispers only the other account (the live network hears nothing)
	if w then w.LabCrewWaiver, w.LabCrewPartner = on or nil, on and s and s.partner or nil end
end
T.endCrewWaiver = function() crewWaiver(false) end
-- A: open or close as a driver, the way the Drive tab's button does
local function setOpen(on)
	local w = W()
	local d = w and w.Driver
	if not (d and d.SetOnline) then return false, "no driver screen in this Wuber" end
	local ok, res = pcall(d.SetOnline, on, nil, true)
	if not ok then return false, tostring(res) end
	if isOpen() ~= on then return false, "Wuber refused (" .. tostring(res) .. ")" end
	return true
end

-- (17 Dec 2026) through the Lab's guard (lab/WuberLab/ChanGuard.lua): never on a streaming character, on the live game
-- only with /lab chantests on, never a name of the game's or the player's
-- (looked up at each use: a test loads the bar without the Lab; no guard = every channel call refused)
local NO_GUARD = { allowed = function() return false end, mayTouch = function() return false end,
	join = function() return false end, leave = function() return false end }
local G = setmetatable({}, { __index = function(_, k) return (rawget(_G, "WuberLabChanGuard") or NO_GUARD)[k] end })
local function join(name) return G ~= nil and G.join(name) end
local function leave(name) return G ~= nil and G.leave(name) end

local function fillSlots(done)
	local n = math.max(0, 20 - #channelNames())
	for i = 1, n do later(0.5 * (i - 1), function() join(FILL .. i) end) end
	later(0.5 * n + 3, function()
		-- full = the game takes no more (20 channels in the real game)
		local have = #channelNames()
		join(FILL .. "x")
		later(2, function() done(#channelNames() <= have, #channelNames()) end)
	end)
end
local function freeSlots()
	local n = 0
	for _, name in ipairs(channelNames()) do
		if name:find("^" .. FILL) then n = n + 1; leave(name) end
	end
	return n
end

-- the net report: counts only; "who" are names that must not be in it
local function netReport(wantDrivers, who, done)
	local w = W()
	local bug = w and w.UI and w.UI.Bug
	if not (bug and bug.NetReport) then return done(false, "no net report in this Wuber") end
	if bug.OpenNetReport then pcall(bug.OpenNetReport) end
	later(1, function()
		local text = bug.NetReport()
		local shot = SlashCmdList and SlashCmdList.WUBERLAB
		if shot then pcall(shot, "huh auto test net report") end
		later(3, function()
			if bug.CloseFeedback then pcall(bug.CloseFeedback, true) end
			if not text then return done(false, "the report is empty") end
			local first = text:match("^[^\n]*")
			local good = first:find("WNR1 v=" .. tostring(w.VERSION), 1, true) ~= nil and first:find("chan=joined", 1, true) ~= nil
			local drivers = tonumber(first:match("drivers=(%d+)")) or 0
			if wantDrivers and drivers < 1 then good = false end
			for _, name in ipairs(who) do
				if text:find(short(name), 1, true) then return done(false, "a player name is in the report") end
			end
			done(good, first)
		end)
	end)
end

---------------------------------------------------------------------------
-- the rider's memory: set aside for the fresh-rider step, put back after it
---------------------------------------------------------------------------

local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end
-- the built-in names a cold rider whispers, emptied for this session only (a reload brings them back by itself)
local seeded
local function unseed()
	local w = W()
	if seeded or not w then return end
	seeded = { founders = w.SEED_FOUNDERS, lists = {}, club = w.CommunitySeeds, hint = w.HelperChannelHint }
	-- what a rider whispers on a cold start: W.SeedList (founders and starter names; every ruleset's when hers is
	-- unknown), W.SEED_FOUNDERS, the Wuber community's online members, and what she saved or the Helper gave her
	-- (FORGET and WuberHelperData)
	local ruleset = w.Ruleset and w.Ruleset()
	for rs, list in pairs(w.SEEDS or {}) do
		if not ruleset or rs == ruleset then seeded.lists[rs] = list end
	end
	for rs in pairs(seeded.lists) do w.SEEDS[rs] = {} end
	w.SEED_FOUNDERS = {}
	w.CommunitySeeds = function() return {} end
	w.HelperChannelHint = nil
end
local function reseed()
	local w = W()
	if not (seeded and w) then return end
	for rs, list in pairs(seeded.lists) do w.SEEDS[rs] = list end
	w.SEED_FOUNDERS, w.CommunitySeeds, w.HelperChannelHint = seeded.founders, seeded.club, seeded.hint
	seeded = nil
end

local function restore()
	reseed()
	local s = state()
	local w = W()
	if not (s and s.backup and w and w.db) then return end
	for _, k in ipairs(FORGET) do
		local old, now = s.backup[k], w.db[k]
		if k == "seenDrivers" or k == "peers" or k == "directory" then
			-- what was saved comes back; anything learned since stays
			if type(old) == "table" then
				now = type(now) == "table" and now or {}
				for key, v in pairs(old) do
					if now[key] == nil then now[key] = v end
				end
				w.db[k] = now
			end
		else
			w.db[k] = old
		end
	end
	s.backup, s.forget = nil, nil
end

-- the same, in a running session: the saved data goes into the backup (kept in the Lab bar's saved file, so an
-- abandoned run gets it back), and what Wuber holds in memory about channels and the driver is forgotten too
local function setAsideNow()
	local s, w = state(), W()
	s.backup = {}
	for _, k in ipairs(FORGET) do
		s.backup[k] = copy(w.db[k])
		w.db[k] = nil
		if k == "favs" or k == "rides" then w.db[k] = {} end
	end
end
local function forgetSession(partner)
	local w = W()
	for _, name in ipairs({ "Net.ChannelSlots", "Net.Channels" }) do
		local m = w.Mod and w.Mod(name)
		if m and m.reset then pcall(m.reset) end
	end
	local key = w.Key(partner)
	if key then w.drivers[key] = nil end
	if w.Fire then w.Fire("DRIVERS") end
end

---------------------------------------------------------------------------
-- the reload button (secure, made at login: an addon may not reload by itself)
---------------------------------------------------------------------------

local function makeReloadButton()
	if reloadBtn or inCombat() then return end
	local b = CreateFrame("Button", "WuberLabAutoReload", UIParent, "SecureActionButtonTemplate")
	b:SetSize(440, 70)
	b:SetPoint("TOP", UIParent, "TOP", 0, -140)
	-- above Wuber's window, its sheets and its cards
	b:SetFrameStrata("TOOLTIP")
	b:SetFrameLevel(1000)
	b:EnableMouse(true)
	-- acts on the mouse coming up whatever "cast on key down" says: with only an up click registered and no
	-- useOnKeyDown, a client with that setting on (the default) does nothing at all
	b:RegisterForClicks("LeftButtonUp")
	b:SetAttribute("useOnKeyDown", false)
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "/reload")
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.533, 0.247, 0.855, 1)
	reloadText = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	reloadText:SetPoint("CENTER")
	reloadText:SetTextColor(1, 1, 1)
	b:Hide()
	reloadBtn = b
end
local function askReload(why)
	calm(function()
		-- 14 Dec: no button any more; tell the tester to type /reload, again every 15 s until he does
		local function tell()
			say("TYPE /reload NOW: " .. why)
			if RaidNotice_AddMessage and RaidWarningFrame then
				RaidNotice_AddMessage(RaidWarningFrame, "TYPE /reload NOW", (ChatTypeInfo and ChatTypeInfo["RAID_WARNING"]) or { r = 1, g = 0.2, b = 0.2 })
			end
			pcall(PlaySound, (type(SOUNDKIT) == "table" and SOUNDKIT.RAID_WARNING) or 8959, "Master")
		end
		tell()
		if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(15, tell) end
	end)
end

---------------------------------------------------------------------------
-- the steps (the same list on both; by = who runs it)
---------------------------------------------------------------------------

local PLAN = {
	{ by = "A", name = "A opens as a driver", run = function(done)
		crewWaiver(true) -- two accounts cannot make a crew of 3 (a test build only, see Drive.Service)
		openWindow("drive")
		later(2, function() local ok, why = setOpen(true); done(ok, why) end)
	end },
	{ by = "B", name = "B lists the driver (within " .. FIND_WITHIN .. " s)", wait = FIND_WITHIN + 20, run = function(done, s)
		openWindow("home")
		untilTrue(FIND_WITHIN, function() return listed(s.partner) end, function(ok, took) done(ok, took .. " s") end)
	end },
	{ by = "B", name = "B closes and reopens Wuber: the driver is there within 5 s", wait = 30, run = function(done, s)
		closeWindow()
		later(5, function()
			openWindow("home")
			untilTrue(5, function() return listed(s.partner) end, function(ok, took) done(ok, took .. " s") end)
		end)
	end },
	{ by = "A", name = "A is in one or two Wuber channels", run = function(done)
		later(10, function()
			local c = wuberChannels()
			done(#c >= 1 and #c <= 2, #c > 0 and table.concat(c, ", ") or "none")
		end)
	end },
	{ by = "B", name = "B shares a Wuber channel with the driver (within 30 s)", wait = 50, arg = function() return table.concat(wuberChannels(), ",") end, run = function(done, _, arg)
		openWindow("home")
		local function shared()
			for _, n in ipairs(wuberChannels()) do
				if ("," .. arg:lower() .. ","):find("," .. n:lower() .. ",", 1, true) then return true end
			end
			return false
		end
		-- the rider joins the name her drivers name, a few seconds after she lists one
		untilTrue(30, shared, function(ok, took)
			local c = wuberChannels()
			done(ok and #c <= 2, took .. " s; B: " .. (#c > 0 and table.concat(c, ", ") or "none") .. "; A: " .. arg)
		end)
	end },
	{ by = "A", name = "A's net report", wait = 30, run = function(done, s) netReport(false, { me(), s.partner }, done) end },
	{ by = "B", name = "B's net report (a driver in it)", wait = 30, run = function(done, s) netReport(true, { me(), s.partner }, done) end },
	{ by = "A", name = "A closes as a driver", run = function(done)
		local ok, why = setOpen(false)
		closeWindow()
		done(ok, why)
	end },
	{ by = "B", name = "The closed driver leaves B's list (within 20 s)", wait = 40, run = function(done, s)
		untilTrue(20, function() return not listed(s.partner) end, function(ok, took) done(ok, took .. " s") end)
	end },
	{ by = "B", name = "The closed driver does not come back (2 minutes)", wait = STAYS_FOR + 30, run = function(done, s)
		untilTrue(STAYS_FOR, function() return listed(s.partner) end, function(back, took) done(not back, back and ("back after " .. took .. " s") or "") end)
	end },
	{ by = "B", name = "B, window closed 3 minutes: no Wuber channel", wait = QUIET_FOR + 30, run = function(done)
		closeWindow()
		later(QUIET_FOR, function()
			local c = wuberChannels()
			done(#c == 0, stillIn(c))
		end)
	end },
	{ by = "A", name = "A, closed for over 3 minutes: no Wuber channel", run = function(done)
		local c = wuberChannels()
		done(#c == 0, stillIn(c))
	end },
	{ by = "B", name = "B fills every channel slot", wait = 40, run = function(done)
		fillSlots(function(full, n) done(full, n .. " channels joined") end)
	end },
	{ by = "A", name = "A opens again", run = function(done)
		openWindow("drive")
		later(2, function() local ok, why = setOpen(true); done(ok, why) end)
	end },
	{ by = "B", name = "No free slot: B still lists the driver (within " .. FIND_WITHIN .. " s)", wait = FIND_WITHIN + 20, run = function(done, s)
		openWindow("home")
		untilTrue(FIND_WITHIN, function() return listed(s.partner) end, function(ok, took) done(ok, took .. " s") end)
	end },
	{ by = "B", name = "No free slot: Wuber takes none", run = function(done)
		later(3, function()
			local c = wuberChannels()
			done(#c == 0, #c > 0 and table.concat(c, ", ") or "")
		end)
	end },
	-- (reload 1) the slot tip, on a character that "never saw it"; the flag is put back afterwards
	{ by = "B", name = "The 0 free slots chat line shows after a reload, and is marked as shown", wait = 900, run = function(_, s)
		local c = W().Char()
		s.tipWas = c.slotTipShown or false
		c.slotTipShown = nil
		closeWindow()
		askReload("AUTO TEST: press to reload (1 of 2)")
	end, resume = function(done, s)
		if W().db.tipsOn == false then
			freeSlots()
			return done(nil, "tips are switched off in Wuber: not checked")
		end
		untilTrue(150, function() return #tips > 0 end, function(shown, took)
			local c = W().Char()
			local marked = c.slotTipShown == true
			if s.tipWas then c.slotTipShown = true end
			s.tipWas = nil
			freeSlots()
			done(shown and marked, shown and (took .. " s after login") or "the line never showed")
		end)
	end },
	-- (reload 2) a rider who has never met anyone: no saved drivers, no channel name, no Helper data
	{ by = "B", name = "A fresh rider lists the driver (within " .. FIND_WITHIN .. " s)", wait = 900, run = function(_, s)
		closeWindow()
		freeSlots()
		for _, n in ipairs(wuberChannels()) do leave(n) end
		s.forget = true -- (done at PLAYER_LOGOUT, after Wuber has written its own things)
		askReload("AUTO TEST: press to reload (2 of 2)")
	end, resume = function(done, s)
		openWindow("home")
		untilTrue(FIND_WITHIN, function() return listed(s.partner) end, function(ok, took)
			local c = wuberChannels()
			restore()
			done(ok, took .. " s; channels: " .. (#c > 0 and table.concat(c, ", ") or "none"))
		end)
	end },
	-- (the same reload) a rider with nobody to whisper at all: no saved names, no Helper, no built-in names
	{ by = "B", name = "A fresh rider with no names to whisper lists the driver (within " .. NO_SEED_WITHIN .. " s)",
		wait = NO_SEED_WITHIN + 40, run = function(done, s)
		local function out()
			for _, n in ipairs(wuberChannels()) do leave(n) end
			forgetSession(s.partner)
		end
		closeWindow()
		setAsideNow()
		unseed()
		out()
		later(5, function()
			out() -- (again: a join that was under way, and a list that arrived meanwhile)
			local before = stillIn(wuberChannels())
			openWindow("home")
			untilTrue(NO_SEED_WITHIN, function() return listed(s.partner) end, function(ok, took)
				local c = wuberChannels()
				local okId, id = pcall(GetChannelName, "WuberNet")
				local detail = took .. " s; channels: " .. (#c > 0 and table.concat(c, ", ") or "none")
					.. (before ~= "" and ("; already in " .. before .. " at the start") or "")
				restore()
				done(ok, detail .. "; WuberNet id=" .. tostring(okId and id or "?"))
			end)
		end)
	end },
	{ by = "B", name = "The switched-off channel (Horde only)", wait = 40, run = function(done)
		if not horde() then return done(nil, "Alliance characters: not run") end
		join("WuberNet")
		later(6, function()
			local function id(n)
				local ok, i = pcall(GetChannelName, n)
				return ok and tonumber(i) or 0
			end
			local c = wuberChannels()
			done(nil, "WuberNet id=" .. id("WuberNet") .. ", world id=" .. id("world") .. "; channels: " .. table.concat(c, ", "))
		end)
	end },
	{ by = "B", name = "No Wuber channel line in B's chat", run = function(done)
		done(#chatLeaks == 0, chatLeaks[1] or "")
	end },
	{ by = "B", name = "B is finished", last = true, run = function(done) done(nil, "waiting for A's Auto round") end },
	{ by = "A", name = "A closes for the Auto round", run = function(done)
		local ok, why = setOpen(false)
		closeWindow()
		done(ok, why)
	end },
	{ by = "A", name = "No Wuber channel line in A's chat", run = function(done) done(#chatLeaks == 0, chatLeaks[1] or "") end },
	{ by = "A", name = "Auto round: nothing to fix", wait = ROUND_MAX + 60, run = function(done)
		local L = rawget(_G, "WuberLab")
		local slash = SlashCmdList and SlashCmdList.WUBERLAB
		if not (L and L.AutoRunning and slash) then return done(false, "Wuber Lab isn't loaded") end
		local before = rawget(_G, "WuberLabDB") and WuberLabDB.autoCheck
		slash("round")
		later(10, function()
			untilTrue(ROUND_MAX, function() return not L.AutoRunning() end, function(ended)
				local r = rawget(_G, "WuberLabDB") and WuberLabDB.autoCheck
				if not ended then return done(false, "still running after 40 minutes") end
				if not r or r == before then return done(false, "it did not run (chat says why)") end
				local c = r.counts or {}
				-- the round is the Photo tour too: every tour screen is photographed in the same walk
				local tour = L.lastTour or {}
				record("Photo tour: screenshots taken", (tour.shots or 0) > 0 and not r.reason,
					(tour.shots or 0) .. " in World of Warcraft\\_forever_\\Screenshots")
				done(not r.reason and (c.look or 0) == 0, (r.reason and ("stopped: " .. tostring(r.reason) .. "; ") or "")
					.. (c.pass or 0) .. " passed, " .. (c.look or 0) .. " need a look")
			end)
		end)
	end },
}

---------------------------------------------------------------------------
-- the two sides
---------------------------------------------------------------------------

local function send(text, how, target)
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
	pcall(C_ChatInfo.SendAddonMessage, PREFIX, text:sub(1, 250), how, target)
end
local function whisper(text)
	local s = state()
	if s and s.partner then send(text, "WHISPER", s.partner) end
end

---------------------------------------------------------------------------
-- the AFK nudge (its own clock: it survives a reload, and the rider's goes on while the driver's Auto round runs)
---------------------------------------------------------------------------

local nudging
local function nudge()
	local s = state()
	local left = math.max(1, math.ceil(TEST_MINUTES - (epoch() - s.t0) / 60))
	pcall(PlaySound, (type(SOUNDKIT) == "table" and SOUNDKIT.READY_CHECK) or 8960, "Master")
	print("|cffcd7df5AT|r |cffffaa00>>>>>  " .. NUDGE .. "  <<<<<|r")
	print("|cffcd7df5AT|r |cffffaa00about " .. left .. " min of the test left" .. (afk() and "; this character is AFK now" or "") .. "|r")
end
local function watchIdle()
	local mine = {}
	nudging = mine
	local function look()
		local s = state()
		if nudging ~= mine or not (s and s.t0) or s.quiet then return end
		if epoch() - s.t0 > NUDGE_STOP then return end
		if epoch() - s.nudged >= NUDGE_EVERY then
			s.nudged = epoch()
			nudge()
		end
		C_Timer.After(5, look)
	end
	look()
end

local function finish()
	local s = state()
	if not s or s.done then return end
	crewWaiver(false)
	for _, m in ipairs(s.blocked or {}) do record("No blocked action", false, m) end
	if not s.blocked then record("No blocked action", true) end
	local pass, fail = 0, 0
	for _, c in ipairs(s.checks) do
		if c.result == "PASS" then pass = pass + 1 elseif c.result == "FAIL" then fail = fail + 1 end
	end
	s.done, s.ended, s.pending, s.asked = true, stamp(), nil, nil
	-- A's end is the test's end: both stop nudging. B's own checks end earlier, so it goes on until A says so
	if s.role == "A" then
		s.quiet = true
		whisper("END")
	end
	mirror()
	say("Auto test finished: " .. pass .. " PASS, " .. fail .. " FAIL")
	askReload("Auto test done: " .. pass .. " pass, " .. fail .. " fail. Press to save")
end

-- B: tell A, again until A has it
local function reply(n)
	local s = state()
	local a = s and s.answers and s.answers[n]
	if not a then return end
	local tries = 0
	local function go()
		if s.acked and s.acked[n] then return end
		tries = tries + 1
		whisper("R|" .. n .. "|" .. a)
		if tries < 12 then later(5, go) end
	end
	go()
end
local function doneAsB(n)
	return function(ok, detail)
		local s = state()
		if not s or s.asked ~= n then return end
		record(PLAN[n].name, ok, detail)
		s.answers[n] = (ok == nil and "?" or ok and "1" or "0") .. "|" .. (detail or "")
		s.asked, s.pending = nil, nil
		reply(n)
		if PLAN[n].last then later(10, finish) end
	end
end
local function runAsB(n, arg)
	local s = state()
	if s.answers[n] then
		s.acked[n] = nil
		return reply(n)
	end
	if s.asked == n then return end
	s.asked = n
	if PLAN[n].resume then s.pending = n end
	say("step " .. n .. ": " .. PLAN[n].name)
	calm(function() PLAN[n].run(doneAsB(n), s, arg or "") end)
end

-- A: the steps in order
local nextStep
local function doneAsA(n)
	return function(ok, detail)
		local s = state()
		if not s or s.at ~= n or s.done then return end
		record(PLAN[n].name, ok, detail)
		nextStep()
	end
end
nextStep = function()
	local s = state()
	s.at = s.at + 1
	local n = s.at
	local step = PLAN[n]
	if not step then return finish() end
	s.heard = nil
	if step.by == "A" then
		say("step " .. n .. ": " .. step.name)
		return calm(function() step.run(doneAsA(n), s) end)
	end
	local arg = step.arg and step.arg() or ""
	local function ask()
		if s.at ~= n or s.done then return end
		if s.heard ~= n then
			whisper("C|" .. n .. "|" .. arg)
			later(10, ask)
		end
	end
	ask()
	later(step.wait or 30, function()
		if s.at == n and not s.done then
			record(step.name, false, "no answer from B")
			nextStep()
		end
	end)
end

local function roleWord(role) return role == "A" and "the driver (A)" or "the rider (B)" end

local function met(partner)
	local s = state()
	s.partner = partner
	later(3, function() leave(MEET) end)
	say("found " .. short(partner) .. ". This is " .. roleWord(s.role) .. ". Leave both accounts alone now; type /reload only when the screen says TYPE /reload NOW.")
	mirror()
end

local function onMessage(text, sender)
	local s = state()
	if not s or short(sender) == short(me()) then return end
	local verb, rest = tostring(text):match("^(%u+)|?(.*)$")
	if verb == "HI" and s.role == "B" and not s.done then
		if rest == "B" then return say("both accounts are riders: on the Warlock press Auto test (without Shift)") end
		if not s.partner then met(sender) end
		if s.partner == sender then send("HERE|B", "WHISPER", sender) end
	elseif verb == "HI" and s.role == "A" and rest == "A" then
		say("both accounts are Warlocks: on the rider press Auto test again with Shift held")
	elseif verb == "HERE" and s.role == "A" and not s.partner and not s.done then
		met(sender)
		later(4, nextStep)
	elseif sender ~= s.partner then
		return
	elseif verb == "END" and s.role == "B" then
		s.quiet = true
	elseif verb == "C" and s.role == "B" then
		local n, arg = rest:match("^(%d+)|(.*)$")
		n = tonumber(n)
		if n and PLAN[n] then
			whisper("K|" .. n)
			runAsB(n, arg)
		end
	elseif verb == "K" and s.role == "A" then
		s.heard = tonumber(rest)
	elseif verb == "R" and s.role == "A" then
		local n, ok, detail = rest:match("^(%d+)|([01?])|(.*)$")
		n = tonumber(n)
		if not n then return end
		whisper("A|" .. n)
		if n == s.at and not s.done then
			local good = nil
			if ok ~= "?" then good = ok == "1" end
			doneAsA(n)(good, detail)
		end
	elseif verb == "A" and s.role == "B" then
		if tonumber(rest) then s.acked[tonumber(rest)] = true end
	end
end

local function register()
	if listener then return end
	listener = CreateFrame("Frame")
	listener:SetScript("OnEvent", function(_, event, a, b, c, d)
		local s = state()
		if event == "CHAT_MSG_ADDON" then
			if a == PREFIX then onMessage(b, d) end
		elseif s and not s.done and tostring(a):find("^Wuber") then
			s.blocked = s.blocked or {}
			if #s.blocked < 5 then s.blocked[#s.blocked + 1] = event .. " " .. tostring(a) .. " " .. tostring(b) end
		end
	end)
	for _, e in ipairs({ "CHAT_MSG_ADDON", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
		pcall(listener.RegisterEvent, listener, e)
	end
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
end

local function start()
	if not (G and G.allowed("Auto test")) then return say("not started: channel tests are off (lab/WuberLab/ChanGuard.lua)") end
	if inCombat() then return say("not in a fight: press Auto test again after it") end
	if not W() then return say("Wuber is not loaded") end
	if state() then restore() end
	crewWaiver(false)
	gen = gen + 1
	register()
	local okC, _, class = pcall(UnitClass, "player")
	local forced = type(IsShiftKeyDown) == "function" and IsShiftKeyDown()
	local role = (okC and class == "WARLOCK" and not forced) and "A" or "B"
	WuberLabBarDB = WuberLabBarDB or {}
	WuberLabBarDB.auto = { id = me() .. " " .. (type(date) == "function" and date("%Y-%m-%d %H:%M:%S") or clock()), role = role,
		started = type(date) == "function" and date("%Y-%m-%d %H:%M:%S") or "?", at = 0, checks = {}, answers = {}, acked = {},
		t0 = epoch(), nudged = epoch() }
	if reloadBtn and not inCombat() then reloadBtn:Hide() end
	if type(SetCVar) == "function" then pcall(SetCVar, "taintLog", "1") end
	chatLeaks = {}
	if role == "A" and isOpen() then setOpen(false) end
	join(MEET)
	watchIdle()
	mirror()
	say("Auto test started: this is " .. roleWord(role) .. ". Waiting for the other account (press Auto test there).")
	local tries = 0
	local function hello()
		local s = state()
		if not s or s.partner then return end
		tries = tries + 1
		if tries > 100 then
			leave(MEET)
			return say("the other account did not answer: press Auto test on both again")
		end
		local id = T.idOf(MEET)
		if id > 0 and role == "A" then send("HI|" .. role, "CHANNEL", id) end
		later(3, hello)
	end
	later(2, hello)
end
T.actions["Auto test"] = start

-- after a reload: go on where the rider was
local function resume()
	local s = state()
	if s and s.role == "B" and s.t0 and not s.quiet then
		register()
		watchIdle()
	end
	if not s or s.done then return end
	if s.role == "B" and s.pending and s.asked == s.pending and PLAN[s.pending] then
		local n = s.pending
		s.pending = nil
		register()
		say("Auto test goes on: " .. PLAN[n].name)
		calm(function() PLAN[n].resume(doneAsB(n), s) end)
	else
		-- a reload nobody asked for ends the run; what was set aside comes back
		restore()
		s.done = true
		mirror()
	end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_LOGOUT")
boot:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		-- the fresh rider has no Helper list either (Wuber reads it at PLAYER_LOGIN, after this)
		if name == "WuberLabBar" then
			local s = state()
			if s and s.backup and not s.done then rawset(_G, "WuberHelperData", nil) end
		end
		return
	end
	local s = state()
	local w = W()
	if event == "PLAYER_LOGOUT" then
		if s and s.forget and w and w.db then
			s.forget = nil
			s.backup = {}
			for _, k in ipairs(FORGET) do
				s.backup[k] = copy(w.db[k])
				w.db[k] = nil
			end
		end
		return
	end
	makeReloadButton()
	later(5, resume)
end)

if type(hooksecurefunc) == "function" then
	local w = W()
	if w and w.Print then
		hooksecurefunc(w, "Print", function(msg)
			if type(msg) == "string" and type(w.Lf) == "function" and msg:find(w.Lf(TIP, 0):sub(1, 24), 1, true) then tips[#tips + 1] = msg end
		end)
	end
	for i = 1, 10 do
		local f = rawget(_G, "ChatFrame" .. i)
		if f and f.AddMessage then
			hooksecurefunc(f, "AddMessage", function(_, msg)
				if type(msg) ~= "string" or msg:find("|cffcd7df5", 1, true) then return end
				for name in msg:gmatch("Wuber%a+") do
					if walkName(name) and #chatLeaks < 3 then chatLeaks[#chatLeaks + 1] = msg:sub(1, 80) end
				end
			end)
		end
	end
end
