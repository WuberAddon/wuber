-- Module: Drive.Ready
-- Purpose: Guild, blocklist, ready-to-drive checks (DR.Readiness), provider hand-off, the once-a-second
--   DR.Tick.
-- API: DR.WasCrew, DR.WasMine, DR.NONPAY_REASON, DR.DriverDecides, DR.OwesNothing (3.0.0), DR.BlockEntry, DR.Blacklist, DR.Unblacklist, DR.BlockedList, DR.LeftEarlyList,
--   DR.BlockLeftEarly, DR.DismissLeftEarly (a rider who left before the summon: the Block row), DR.NonPayer,
--   DR.Refuse, DR.BlockedAskToast, DR.Readiness, DR.Ready, DR.FirstShiftTicks, DR.Tick
-- Internals: (none)
-- Uses: Drive.Service
-- Later: Drive.Danger, Drive.Cut, (DR.DangerTick, DR.CutTick from DR.Tick),
--   Drive.Mail (DR.MailOwes from DR.NonPayer: the rider is listed as owing and may be told "you can still pay by mail"),
--   Drive.Net (DR.TakesFare), Drive.Queue (DR.leftUnpaid: the "Left after the summon" row DR.NonPayer adds)
-- Events: listens Listen PROVIDER, Listen DRIVE_STATE; fires DRIVE_BLOCKED, SETTINGS
-- Standalone: no
-- Test: tests/drive/ready_test.lua
-- From: Drive_Service.lua 603-939 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("Drive.Ready", { "Drive.Service" })
local ServiceMod = W.Mod("Drive.Service")
local myKey, o = ServiceMod.myKey, ServiceMod.o
local DR = W.Drive

---------------------------------------------------------------------------
-- The guild ({guild} in messages)
---------------------------------------------------------------------------

-- (DR.Guild lives in Drive_Chat only: review #25 - this copy added brackets)

---------------------------------------------------------------------------
-- Blocked players
---------------------------------------------------------------------------
-- W.db.drive.blocklist[key] = { reason, at }. Account-wide, shared by the crew.

DR.NONPAY_REASON = "you left without paying last time"
local askedToastAt = {} -- [key] = GetTime() of last blocked-for-not-paying toast

local function stamp()
	local ok, d = pcall(date, "%d %b")
	return ok and type(d) == "string" and d or ""
end

function DR.BlockEntry(key)
	local list = DR.db and DR.db.blocklist
	local v = key and list and list[key]
	if not v then return nil end
	if type(v) == "table" then
		if type(v.reason) ~= "string" then v.reason = "" end
		-- a numeric date (an epoch, read by DR.BlockedList) stays as its digits; anything else that is no text is blank
		if type(v.at) == "number" then v.at = tostring(math.floor(v.at))
		elseif type(v.at) ~= "string" then v.at = "" end
		return v
	end
	local e = { reason = type(v) == "string" and v or "", at = "" }
	list[key] = e
	return e
end

-- (2.9.15) Who was ever in a crew of this account (W.db.drive.mates): the player's own other characters above all. Wuber never puts
-- one of them on the block list by itself. "mine": on my own list; "seen": in a crew I joined; "out": I took them off my list; "left": they left it.
-- (3.0.0) W.db.drive.matesOf: on whose list, of the characters of this account; what one of them had is no crew of another one.
function DR.WasCrew(key, add, char)
	local d = key and DR.db
	if not d or type(d.mates) ~= "table" and not add then return false end
	if type(d.mates) ~= "table" then d.mates = {} end
	if add and not (add == "seen" and d.mates[key]) then d.mates[key] = add end
	if add == "mine" then
		if type(d.matesOf) ~= "table" then d.matesOf = {} end
		if type(d.matesOf[key]) ~= "table" then d.matesOf[key] = {} end
		d.matesOf[key][char or W.myKey or ""] = true
	end
	return d.mates[key] or false
end

-- Whether they were on this character's own list, not taken off it and not gone by themselves. (Saved before 3.0.0, and on no list now:
-- nobody knows whose, and it counts.)
function DR.WasMine(key)
	if DR.WasCrew(key) ~= "mine" then return false end
	local of = type(DR.db.matesOf) == "table" and DR.db.matesOf[key]
	return type(of) ~= "table" or of[W.myKey] == true
end

local function forNotPaying(reason) return type(reason) == "string" and reason:find(DR.NONPAY_REASON, 1, true) ~= nil end

-- A crew offer from a name on the block list: may it be shown? Only when Wuber put them there itself for not paying (an own
-- character that was summoned). Whom the player blocked stays unheard. After a No only an old crew member may ask again.
function DR.BlockedMayAsk(key)
	local e = DR.BlockEntry(key)
	return type(e) == "table" and not e.no and not e.hand and forNotPaying(e.reason)
end

function DR.BlockedSaidNo(key)
	local e = DR.BlockEntry(key)
	if type(e) == "table" and not DR.WasCrew(key) then e.no = true end
end

W.OnLogin(function() -- (the crews saved before 2.9.15; one the player took off a list stays "out", one who left "left")
	local function keep(name, how, char)
		local k = W.Key(name)
		local was = DR.WasCrew(k)
		if was ~= "out" and was ~= "left" then DR.WasCrew(k, how, char) end
	end
	for char, c in pairs(type(W.db) == "table" and type(W.db.chars) == "table" and W.db.chars or {}) do
		if type(c) == "table" then
			if type(c.captain) == "string" and c.captain ~= "" then keep(c.captain, "seen") end
			for _, m in ipairs(type(c.crew) == "table" and c.crew or {}) do
				if type(m) == "table" and type(m.name) == "string" then keep(m.name, c.captain == "" and "mine" or "seen", char) end
			end
		end
	end
end)

-- Blocks a player (or changes the reason). `remote`: a crew window said; `auto`: for not paying; `clicked`: that, by the driver's
-- own click. Returns key, new.
function DR.Blacklist(name, reason, remote, at, auto, clicked)
	local key = W.Key(name)
	if not key or DR.IsCrewKey(key) or not DR.db then return nil end
	if (auto or remote) and not clicked and forNotPaying(reason) and DR.WasCrew(key) then W.Log("blocked.not-added", "was-in-my-crew", key) return nil end
	local c = DR.customers[key]
	if c then key = c.key end
	local had = DR.BlockEntry(key)
	reason = W.Clean((reason and reason ~= "") and reason or (had and had.reason) or "", 80)
	DR.db.blocklist[key] = { reason = reason, at = W.Clean(at or (had and had.at) or stamp(), 20),
		no = type(had) == "table" and had.no or nil, hand = clicked or not auto and not remote or type(had) == "table" and had.hand or nil }
	if c and DR.customers[key] == c then
		if DR.units[key] then DR.ignored[key] = true end
		DR.Remove(c, "blocked")
	end
	if not had then W.Log("blocked.added", auto and "left-without-paying" or remote and "crew-window" or "my-click", key) end
	if not remote then DR.Send("BLK", key, reason, DR.db.blocklist[key].at) end
	if not had then W.Fire("DRIVE_BLOCKED", (c and c.name) or name, reason, auto == true, remote == true) end
	DR.Changed()
	return key, not had
end

-- Unblocks a player. Somebody of exactly that name goes alone: "Mia" is a whole name too, and does not take "Mia Runner" along. A name
-- nobody on the list has is a first name typed into the command: every blocked name that starts with it. remote: a crew window said,
-- it names one.
function DR.Unblacklist(name, remote)
	local key = W.Key(name)
	if not key or not DR.db then return 0 end
	local n, one = 0, remote or DR.db.blocklist[key] ~= nil
	for k in pairs(DR.db.blocklist) do
		if k == key or not one and k:match("^(%S+)") == key then
			DR.db.blocklist[k] = nil
			DR.refusals[k] = nil
			askedToastAt[k] = nil
			if DR.scrollAbuse then DR.scrollAbuse[k] = nil end
			n = n + 1
			W.Log("blocked.taken-off", remote and "crew-window" or "my-click", k)
			if not remote then DR.Send("UBL", k) end
		end
	end
	if DR.scrollAbuse then DR.scrollAbuse[key] = nil end
	DR.Changed()
	return n
end

local MONTHS = { jan = 1, feb = 2, mar = 3, apr = 4, may = 5, jun = 6, jul = 7, aug = 8, sep = 9, oct = 10, nov = 11, dec = 12 }

local function daySerial(y, m, d)
	if m <= 2 then y, m = y - 1, m + 9 else m = m - 3 end
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	return era * 146097 + yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + math.floor((153 * m + 2) / 5) + d - 1
end

local function blockSortKey(at, nowDays, nowY)
	local num = type(at) == "number" and at or (type(at) == "string" and at:match("^%s*(%d+)%s*$") and tonumber(at)) or nil
	if num then
		if num < 100000000 or type(date) ~= "function" then return nil end
		local ok, dt = pcall(date, "*t", num)
		if not (ok and type(dt) == "table" and tonumber(dt.year) and tonumber(dt.month) and tonumber(dt.day)) then return nil end
		local frac = ((tonumber(dt.hour) or 0) * 3600 + (tonumber(dt.min) or 0) * 60 + (tonumber(dt.sec) or 0)) / 86400
		return daySerial(tonumber(dt.year), tonumber(dt.month), tonumber(dt.day)) + frac
	end
	if type(at) ~= "string" then return nil end
	local s = at:match("^%s*(.-)%s*$")
	if not s or s == "" then return nil end
	local ys, ms, ds = s:match("^(%d%d%d%d)[%-/](%d%d?)[%-/](%d%d?)$")
	if ys then
		local y, m, d = tonumber(ys), tonumber(ms), tonumber(ds)
		if y and m and d and m >= 1 and m <= 12 and d >= 1 and d <= 31 then return daySerial(y, m, d) end
		return nil
	end
	local d2, m2, y2 = s:match("^(%d%d?)%s+(%a+)%.?%s+(%d%d%d%d)$")
	if d2 then
		local d, m, y = tonumber(d2), MONTHS[m2:sub(1, 3):lower()], tonumber(y2)
		if d and m and y and d >= 1 and d <= 31 then return daySerial(y, m, d) end
		return nil
	end
	local d3, m3 = s:match("^(%d%d?)%s+(%a+)%.?$")
	if not d3 then m3, d3 = s:match("^(%a+)%.?%s+(%d%d?)$") end
	local d, m = tonumber(d3), m3 and MONTHS[m3:sub(1, 3):lower()] or nil
	if d and m and d >= 1 and d <= 31 then
		for y = nowY + 1, nowY - 1, -1 do
			local ser = daySerial(y, m, d)
			if ser <= nowDays + 1 then return ser end
		end
	end
	return nil
end

function DR.BlockedList(filter)
	local out = {}
	if not DR.db or type(DR.db.blocklist) ~= "table" then return out end
	local q = W.Str(filter) and W.Str(filter):match("^%s*(.-)%s*$") or ""
	q = q ~= "" and q:lower() or nil
	local qSp = q and q:gsub("%-+", " ") or nil
	local nowDays, nowY = daySerial(2026, 12, 12), 2026
	if type(date) == "function" then
		local ok, dt = pcall(date, "*t", type(time) == "function" and W.Num(time()) or nil)
		if ok and type(dt) == "table" and tonumber(dt.year) and tonumber(dt.month) and tonumber(dt.day) then
			nowY = tonumber(dt.year)
			nowDays = daySerial(nowY, tonumber(dt.month), tonumber(dt.day))
		end
	end
	for k, raw in pairs(DR.db.blocklist) do
		local rawNumAt = type(raw) == "table" and W.Num(raw.at) or nil
		local rawName = type(raw) == "table" and W.Str(raw.name) or nil
		local e = DR.BlockEntry(k)
		local hit = not q or k:find(q, 1, true) ~= nil or (qSp ~= q and k:find(qSp, 1, true) ~= nil)
			or (rawName ~= nil and rawName:lower():find(q, 1, true) ~= nil)
		if e and hit then
			local at = (rawNumAt and rawNumAt >= 100000000 and rawNumAt) or e.at or ""
			out[#out + 1] = { key = k, name = rawName, reason = e.reason or "", at = at, _sort = blockSortKey(at, nowDays, nowY) }
		end
	end
	table.sort(out, function(a, b)
		if a._sort ~= b._sort then
			if a._sort == nil then return false end
			if b._sort == nil then return true end
			return a._sort > b._sort
		end
		return a.key < b.key
	end)
	for i = 1, #out do out[i]._sort = nil end
	return out
end

-- (left before the summon) Drive.Queue's DR.leftEarly: riders who left the group or declined the invite before the
-- summon, newest first; over DR.LEFT_EARLY_KEEP s old, back on the list or blocked: not listed.
function DR.LeftEarlyList()
	local out, now = {}, GetTime()
	for k, e in pairs(DR.leftEarly) do
		if now - (e.at or 0) > DR.LEFT_EARLY_KEEP then
			DR.leftEarly[k] = nil
		elseif not DR.customers[k] and not (DR.BlockEntry and DR.BlockEntry(k)) then
			out[#out + 1] = e
		end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return (a.key or "") < (b.key or "")
	end)
	return out
end

-- The driver's Block on that row: the same block as a rider row's (reason "blocked by hand"). Returns true when blocked.
function DR.BlockLeftEarly(key)
	local e = key and DR.leftEarly[key]
	if not e then return false end
	DR.leftEarly[key] = nil
	local blocked = DR.Blacklist and DR.Blacklist(e.name, "blocked by hand")
	DR.Changed()
	return blocked ~= nil
end

function DR.DismissLeftEarly(key)
	if not key or not DR.leftEarly[key] then return false end
	DR.leftEarly[key] = nil
	DR.Changed()
	return true
end

-- The people of the crew about (in the group, or heard in the last 45 s) who only click the portal or whose class nobody
-- knows: keys, or nil. Not a window marked "My own window", the captain or a crew Warlock (DR.TakesFare): they take fares.
local function othersAbout()
	local out
	for _, m in ipairs(DR.Crew()) do
		if not m.me and m.key and (m.here or not m.silent) and not (DR.TakesFare and DR.TakesFare(m.key, m.warlock)) then
			out = out or {}
			out[#out + 1] = m.key
		end
	end
	return out
end

-- [customer] = othersAbout() as that rider landed (they may be gone when the rider leaves); forgotten with the row
local aboutAt = setmetatable({}, { __mode = "k" })
W.Listen("DRIVE_STATE", function(c)
	if type(c) == "table" and c.state == "arrived" and DR.db then aboutAt[c] = othersAbout() end
end)

-- (3.0.0) Whether a rider who left owing is the driver's to decide on (a row, no block by itself): they were of the crew, or somebody who
-- only clicks was about. Second: who that is.
function DR.DriverDecides(c)
	local others = othersAbout() or aboutAt[c]
	return DR.WasCrew(c.key) or others ~= nil, others -- (2.9.15: one of the crew)
end

-- A rider who was summoned and left with money owed. Never blocked when the payee has no
-- Wuber (nobody could watch them pay): the runner is told instead. Nor when somebody who only clicks was about
-- (othersAbout): the rider may have paid them, so the driver gets the "Left after the summon" row (Block / Dismiss) and
-- decides. Blocked or not, the rider can still pay by mail (Drive.Mail): they go on its list, and the driver's next click
-- may tell them how. (3.0.0) The driver decides as well about a member of their guild while guild rides are on the house (c.spared).
function DR.NonPayer(c)
	local due = DR.Due(c)
	if due <= 0 then return end
	if DR.MailOwes then DR.MailOwes(c, due) end
	local decides, others = DR.DriverDecides(c)
	decides = decides or c.spared == true
	local blind = c.payeeBlind or (c.caster and not DR.SummonerHasApp(c.caster))
	if blind then others = nil end
	c.heldAgainst = {} -- (what DR.OwesNothing takes back)
	if o().autoBlock and not blind and not decides then
		local key, new = DR.Blacklist(c.name, DR.NONPAY_REASON .. " (" .. W.Money(due) .. ")", false, nil, true)
		if new then
			c.heldAgainst.reason = DR.BlockEntry(key).reason
			-- (3.0.0) in this driver's own chat window alone: the red toast has gone by the time they look for it
			W.Print(W.Lf("%s left without paying %s. Undo the block on the Drive tab.", W.ShowName(c.name, "rider", "as"), W.Money(due)))
		end
	else
		if o().autoBlock and not blind and decides and c.key and DR.leftUnpaid and not DR.BlockEntry(c.key) then
			DR.leftUnpaid[c.key] = { key = c.key, name = c.name, due = due, at = GetTime(), c = c }
			DR.Changed()
		end
		local ask = blind and c.caster and (" " .. W.Lf("Ask %s if they paid.", DR.WhoShown(c.caster)))
			or (others and #others == 1 and (" " .. W.Lf("Ask %s if they paid.", DR.WhoShown(others[1])))) or ""
		DR.Alert(W.Lf("%s left without paying %s.", W.ShowName(c.name, "rider"), W.Money(due)) .. ask, "nonpayer")
	end
end

-- (3.0.0) The ride c that its rider left with costs nothing after all: a guild ride on the house, and the game named them in the guild
-- only after they had left. What Wuber noted against them for it by itself goes again: the decision it waits with, the "left after the
-- summon" row, the mail record and its whisper, and the block. A block by the driver's own hand, or for another reason, stays.
function DR.OwesNothing(c)
	local k, held = c.key, c.heldAgainst
	W.Log("pay.owing", "a-guild-ride-on-the-house-after-all", k)
	c.heldAgainst = nil
	for _, list in ipairs({ DR.owing, DR.leftUnpaid }) do if list[k] and list[k].c == c then list[k] = nil end end
	if held and DR.MailForgive then DR.MailForgive(k, c.mailDue) end
	local e = held and held.reason and DR.BlockEntry(k)
	if e and not e.hand and e.reason == held.reason then DR.Unblacklist(k) end
	DR.Changed()
end

-- A blocked player who asks again is told why not, once in ten minutes.
function DR.Refuse(name, text)
	local key = W.Key(name)
	local e = key and DR.BlockEntry(key)
	if not e or not o().tellBlocked then return end
	if DR.Classify(text or "") ~= "request" then return end
	local r = DR.refusals[key]
	local now = GetTime()
	if r and now - r.at < 600 then return end
	-- (a block without a reason: Wuber's own words are put in when the whisper is made, in the language other players are written
	-- to, Drive.Chat's DR.Text; nothing translated is kept here)
	DR.refusals[key] = { name = DR.CleanName(name) or name, key = key, reason = e.reason, noReason = e.reason == "" or nil, at = now }
	DR.Changed()
end

-- (2.4.4) A rider blocked for not paying who asks for a summon again: toast the driver at most once a minute.
function DR.BlockedAskToast(name)
	local key = W.Key(name)
	local e = key and DR.BlockEntry(key)
	if type(e) ~= "table" or type(e.reason) ~= "string" then return false end
	if not e.reason:find(DR.NONPAY_REASON, 1, true) then return false end
	local now = (type(GetTime) == "function" and GetTime()) or 0
	local last = askedToastAt[key]
	if last and now - last < 60 then return false end
	askedToastAt[key] = now
	local who = W.ShowName(DR.CleanName(name) or name, "rider")
	if not who or who == "" then return false end
	DR.Alert(W.Lf("%s asked again: blocked for not paying.", who), "nonpayer")
	return true
end

---------------------------------------------------------------------------
-- Ready to drive
---------------------------------------------------------------------------

local function showWizard()
	local UI = W.UI
	if UI and UI.ShowDrive then UI.ShowDrive("wizard") end
end

-- { { ok = true|false|nil (information), text, fix = { label, run }, about = "crew" (it says that crew is missing) } }
function DR.Readiness()
	local out = {}
	local function add(ok, text, fix, fixes, about) out[#out + 1] = { ok = ok, text = text, fix = fix, fixes = fixes, about = about } end
	local ch = DR.char()
	local lock = DR.Lock()
	if lock == "rr" then add(false, W.L["Your old summoning addon is still on: it drives until you switch it off."]) end
	if lock == "provider" then add(false, W.L["Another addon drives for Wuber now."]) end
	if DR.WantedBy() then return out end -- (3.0.0) another driver's clicker: nothing here is theirs to put right
	local runner = DR.Role() == "driver" and ch.captain == ""
	-- (3.0.0) a Warlock in the crew of somebody who is not here, perhaps from another evening, and with nobody of that crew: whose it is, and
	-- the way out of it. Who only clicks waits for their captain: for them one stray click would be the end of it (the Crew page asks twice)
	local away = DR.IsWarlock() and ch.captain ~= "" and W.Key(ch.captain) or nil
	if away and (DR.units[away] or DR.CrewHere() > 1) then away = nil end
	if away then
		add(false, W.Lf("You're in %s's crew", W.ShowName(ch.captain, "driver", "full")), { label = W.L["Leave this crew"],
			tip = W.L["You stop helping this driver."], run = function()
				if DR.CaptainKey() == away and not DR.IsCaptain() then DR.LeaveCrew() end
			end })
	end
	if not DR.IsWarlock() and not runner then
		add(ch.captain ~= "", ch.captain ~= "" and W.Lf("In %s's crew: you click the portal.", W.ShowName(ch.captain, "driver", "full"))
			or W.L["Set up driving to run a summoning service with a Warlock friend."])
		local _, to = DR.LeadTarget()
		if to then
			local who = W.ShowName(to, "driver", "full")
			add(false, W.Lf("Make %s the leader: only the leader can invite.", who), { W.Lf("Make %s leader", who), function() DR.HandLead(true) end })
		end
		return out
	end

	-- who summons: a runner who is no Warlock must pick a Warlock
	local chosen = DR.Summoners()
	if runner and not DR.IsWarlock() and #chosen == 0 and DR.Mode() ~= "raid" and not DR.ChoosesCaster() then
		add(false, W.L["You need a Warlock"], { W.L["Add"], showWizard })
	elseif runner and not DR.IsWarlock() and #chosen == 0 then
		add(false, W.L["Choose who summons"], { W.L["Choose"], function()
			local UI = W.UI
			if UI and UI.ShowDrive then UI.ShowDrive("wizard", 3) end
		end })
	end
	if DR.Mode() == "raid" and runner then
		local okRaid, why = DR.CanRunRaid()
		if not okRaid then add(false, why) end
	end
	if #chosen > 0 and runner then
		local parts = {}
		for _, k in ipairs(chosen) do
			local s = DR.WhoShown(k)
			local peer = DR.peers[k]
			if k == myKey() then
				local n = DR.Shards()
				s = s .. " " .. tostring(n or "?")
			elseif not DR.SummonerHasApp(k) then
				s = W.Lf("%s (no Wuber)", s)
			elseif peer and (peer.shards or -1) >= 0 then
				s = s .. " " .. peer.shards
			end
			if k ~= myKey() and not DR.units[k] then s = W.Lf("%s - not in your group", s) end
			parts[#parts + 1] = s
		end
		add(nil, W.Lf("Summoners: %s.", table.concat(parts, ", ")))
	end

	-- the crew
	local crew = DR.Crew()
	local here, heard, members = 0, 0, #crew - 1
	local now = GetTime()
	for i = 2, #crew do
		local m = crew[i]
		if m.here and not DR.CrewOffline(m.key) then here = here + 1 end -- (2.4.8) an offline member cannot click: not counted, as for Open
		if m.app and m.here and DR.peers[m.key] and now - (DR.peers[m.key].at or 0) <= 45 then heard = heard + 1 end
	end
	if not ch.wizard and members == 0 then
		-- Raid mode picks its Warlocks with the Warlocks pill, not the crew wizard
		if DR.Mode() ~= "raid" then
			add(false, W.L["Crew not set up yet: who summons with you?"], { W.L["Set up my crew"], showWizard })
		end
	elseif members == 0 or away then
		-- (2.4.8) no "Driving alone" any more: Open needs the crew (the line below)
	else
		-- (3.0.0) no "invite them" while somebody who could click stands here: the line below names them and has the button
		-- (3.0.0) two clickers beside the Warlock are enough: who else is saved in the crew and not here, or not heard, is no fault then
		local enough = runner and DR.Mode() ~= "raid" and DR.CrewHere() >= DR.CREW_NEED
		local function whole(ok) if not ok and enough then return nil end return ok end
		if here >= members or not DR.CrewGuests() then
			add(whole(here >= members), here >= members and W.Lf("Crew: all %s in your group.", members)
				or W.Lf("Crew: %s of %s in your group - invite them.", here, members), here < members and { W.L["Crew"], function()
					local UI = W.UI
					if UI and UI.ShowDrive then UI.ShowDrive("crew") end
				end } or nil, nil, "crew")
		end
		local apps = 0
		for i = 2, #crew do if crew[i].app and crew[i].here then apps = apps + 1 end end
		if apps > 0 then
			add(whole(heard >= apps), heard >= apps and W.L["Hearing Wuber from all of them."]
				or W.Lf("%s of %s have Wuber on", heard, apps))
		end
	end

	-- (2.4.8) Open needs 2 others in the group to click the portal (sell mode, the runner)
	if runner and DR.Mode() ~= "raid" and DR.CrewShort() then
		local need = math.max(1, (DR.CREW_NEED or 3) - DR.CrewHere())
		local guests = DR.CrewGuests()
		local line = DR.CrewParkedLine() or DR.CrewWaitLine() or guests and guests.line or W.Plural(need, "%d clicker to go", "%d clickers to go")
		local btns = DR.CrewRefusalButtons and DR.CrewRefusalButtons() or nil
		add(false, line, btns and btns[1] or { W.L["Crew"], function()
			local UI = W.UI
			if UI and UI.ShowDrive then UI.ShowDrive("crew") end
		end }, btns, "crew")
	end

	-- the spell and the shards (a Warlock who summons)
	local summons = DR.IsWarlock() and not DR.OnlyClicks() and #chosen == 0
	for _, k in ipairs(chosen) do if k == myKey() then summons = true end end
	if summons then
		local spell, known, early = DR.Ritual()
		if known or not early then -- (early: the spellbook may not be loaded yet: say nothing)
			add(known, known and W.L["Knows the summoning spell."] or W.L["The summoning spell isn't known yet: a Warlock trainer teaches it at level 20."])
		end
		local shards = DR.Shards()
		if o().needShards then
			add(shards ~= nil and shards > 0, shards == nil and W.L["The Soul Shard count can't be read."]
				or (shards > 0 and W.Plural(shards, "%d Soul Shard (one per summon).", "%d Soul Shards (one per summon).")
				or W.L["No Soul Shards: Drain Soul a mob as it dies to make one."]))
		end
	end

	-- several stations
	local stations = DR.Stations and DR.Stations() or {}
	if #stations >= 2 then
		local parts = {}
		for _, st in ipairs(stations) do
			local item = st.place
			if not st.open then item = W.Lf("%s (off)", item) end
			if not st.ready then item = W.Lf("%s - riders bring a clicker", item) end
			parts[#parts + 1] = item
		end
		add(nil, W.Lf("Stations: %s.", table.concat(parts, ", ")))
	end

	-- who casts
	local order = DR.CastOrder()
	if #order > 1 and DR.IsWarlock() and DR.Mode() ~= "raid" and not DR.ChoosesCaster() then
		-- (3.0.0) every Warlock summons: a word only while none of them can
		local any = false
		for _, k in ipairs(order) do any = any or DR.CanCast(k) == true end
		if not any then
			local _, why = DR.CanCast(order[1])
			add(false, W.Lf("Nobody can summon now (%s %s).", DR.WhoShown(order[1]), tostring(why)))
		end
	elseif #order > 1 and DR.IsWarlock() then
		local main = DR.MainCaster()
		if main then
			local _, turn = DR.MayCast()
			local okMain, why = DR.CanCast(main)
			if okMain then
				add(true, W.Lf("%s summons first. The others help.", DR.WhoShown(main)))
			elseif turn and DR.CanCast(turn) then
				add(true, W.Lf("%s %s: %s summons instead.", DR.WhoShown(main), why, DR.WhoShown(turn)))
			else
				add(false, W.Lf("Nobody can summon now (%s %s).", DR.WhoShown(main), tostring(why)))
			end
		else
			add(nil, W.L["Whoever clicks first summons."], { W.L["I summon"], function() DR.SetCaster(W.myName or "") end })
		end
	end

	if W.InGroup() then
		if DR.CanInvite() then
			add(nil, DR.IsLeader() and W.L["You lead the group: this window invites riders."]
				or W.L["Another window leads and invites; this one helps."])
		elseif DR.Mode() ~= "raid" then -- raid summons never invite, so the lead does not matter
			local lk, lname = DR.LeaderOf()
			local who = lname and W.ShowName(lname, "driver", "full") or W.L["Someone else"]
			add(false, W.Lf("%s leads the group: only the leader can invite. Ask %s to make you leader.", who, who))
		end
	end
	local mode = DR.ChatMode and DR.ChatMode() or o().whisperMode
	local how = ({
		macro = W.L["Whispers go out when you click the big button."],
		box = W.L["Whispers go in the chat box: Enter sends each one."],
		off = W.L["Whispers are off: riders are told nothing."],
	})[mode] or W.L["Whispers go out when you click the big button."]
	if mode == "off" then add(false, how) else add(nil, how) end
	return out
end

function DR.Ready()
	for _, line in ipairs(DR.Readiness()) do
		if line.ok == false then return false end
	end
	return true
end

-- (2.6.4) Five ticks for a driver whose lifetime paid rides are 0: Crew, Price and place,
-- Open, First rider, First fare. Nil once a fare has been paid (or for raid/helper).
function DR.FirstShiftTicks()
	if not DR.on or DR.Role() ~= "driver" or DR.Mode() == "raid" or not DR.IsCaptain() then return nil end
	local d = W.db and W.db.drive
	local statsRides = type(d) == "table" and type(d.stats) == "table" and (tonumber(d.stats.rides) or 0) or 0
	local logRides = type(d) == "table" and type(d.log) == "table" and type(d.log.rides) == "table" and #d.log.rides or 0
	if statsRides > 0 or logRides > 0 then return nil end
	local ch = DR.char()
	local crewOk = not (DR.IsCaptain() ~= false and DR.CrewStops() == true)
	local price = tonumber(ch and ch.price) or 0
	local minPrice = W.MIN_PRICE or 5000
	local dest = DR.Dest and DR.Dest() or ""
	local pricePlaceOk = price >= minPrice and dest ~= "" and dest ~= "our spot"
	local openOk = DR.IsOpen and DR.IsOpen() == true or false
	local riderOk = false
	if type(DR.customers) == "table" then
		for _, c in pairs(DR.customers) do
			if type(c) == "table" and c.state ~= "lead" then
				riderOk = true
				break
			end
		end
	end
	if not riderOk and type(d) == "table" and type(d.log) == "table" and type(d.log.wreq) == "table" and next(d.log.wreq) ~= nil then
		riderOk = true
	end
	return {
		{ id = "crew",       label = W.L["Crew"],            done = crewOk },
		{ id = "pricePlace", label = W.L["Price and place"], done = pricePlaceOk },
		{ id = "open",       label = W.L["Open"],            done = openOk },
		{ id = "firstRider", label = W.L["First rider"],     done = riderOk },
		{ id = "firstFare",  label = W.L["First fare"],      done = false },
	}
end

---------------------------------------------------------------------------
-- A third-party provider: the engine steps aside
---------------------------------------------------------------------------

W.Listen("PROVIDER", function(provider)
	if type(provider) ~= "table" and type(W.provider) ~= "table" then return end
	if DR.char().drive and DR.Role() == "driver" and DR.on then
		DR.char().drive = false
		W.Log("drive.closed", "another-addon-drives")
		DR.SendConfig()
		W.Fire("SETTINGS", "drive")
		if not DR.providerTold then
			DR.providerTold = true
			DR.Alert(W.L["Another addon now drives for Wuber: your driving is closed."], "info")
		end
		DR.Changed()
	end
end)

---------------------------------------------------------------------------
-- Once a second
---------------------------------------------------------------------------

local function call(name, ...)
	local f = DR[name]
	if type(f) == "function" then W.Safe("drive " .. name, f, ...) end
end

-- (2.8.2) whether a crew window went silent or was heard again (45 s, as Drive.Core's DR.Crew marks it) or told a new
-- Soul Shard count since the last tick: the idle console is redrawn for that at once, not at its slow 30 s redraw.
-- Makes no table (two kept maps by key).
local crewSilent, crewShards = {}, {}
local function crewMoved(now)
	local moved = false
	local peers = type(DR.peers) == "table" and DR.peers or nil
	if peers then
		for k, p in pairs(peers) do
			local silent = now - (tonumber(p.at) or 0) > 45
			if crewSilent[k] ~= silent then crewSilent[k], moved = silent, true end
			local sh = tonumber(p.shards) or -1
			if crewShards[k] ~= sh then crewShards[k], moved = sh, true end
		end
	end
	for k in pairs(crewSilent) do
		if not (peers and peers[k]) then crewSilent[k], crewShards[k], moved = nil, nil, true end
	end
	return moved
end

-- (3.0.3) Closed, and a rider in the group whose ride is not over: the big button still serves them (Drive.Plan), so it is redrawn as while open
local function stillServes()
	for key, c in pairs(DR.customers or {}) do
		if type(c) == "table" and c.state ~= "lead" and c.state ~= "done" and DR.units[key] then return true end
	end
	return false
end

function DR.Tick()
	if not DR.on or not DR.db then return end
	local now = GetTime()
	if DR.FlushComm then DR.FlushComm() end
	if DR.OfferTick then DR.OfferTick() end
	if not DR.Active() then return end
	if DR.OwingTick then DR.OwingTick(now) end
	-- HI every 15 s; every 20 s with five or more crew windows (SPEC4 2.3: the WUBERT budget)
	local hiEvery = (#DR.char().crew + 1 >= 5) and 20 or 15
	if W.InGroup() and now - (DR.lastHi or -100) >= hiEvery then DR.Hello() end
	DR.SyncRoster()
	-- (no DR.HandLead from this timer; PromoteToLeader only from a click, see
	-- DR.LeadFix)
	call("CastWatch", now)
	call("LogTick")
	-- 2.3.0: PvP danger, the cut ledger's shift
	call("DangerTick", now)
	call("CutTick", now)
	-- round 9: the customer book's sync to my own crew windows (Drive.Book)
	call("BookTick", now)
	-- 2.6.1: expire stale ScrollHop abuse entries
	call("ScrollHopTick", now)
	if DR.IsWarlock() then
		local cd = DR.RitualCooldown() > 0
		if W.InGroup() and cd ~= (DR.lastCd or false) then DR.Hello() end
		DR.ShardsChanged()
	end
	if DR.Mode() == "raid" and (DR.RaidOn() or DR.IsOpen()) then
		-- raid summons: no invites, adverts, trades or riders' clocks
		call("RaidTick", now)
		if DR.QueueTick then DR.QueueTick(now, true) end -- (3.0.0) a rider on the way when the raid began still lands
		call("PumpChat")
		DR.Changed()
		return
	end
	local openNow = type(DR.IsOpen) == "function" and DR.IsOpen() == true or false
	local pausedNow = type(DR.IsPaused) == "function" and DR.IsPaused() == true or false
	local modeNow = type(DR.Mode) == "function" and DR.Mode() or nil
	local stateChanged = openNow ~= DR.lastTickOpen or pausedNow ~= DR.lastTickPaused or modeNow ~= DR.lastTickMode
	DR.lastTickOpen, DR.lastTickPaused, DR.lastTickMode = openNow, pausedNow, modeNow
	local pulsing = type(DR.button) == "table" and DR.button.pulse and DR.button.pulse:IsPlaying() == true
	local crewNews = crewMoved(now)
	if not DR.Selling() then
		if DR.QueueTick then DR.QueueTick(now, true) end -- (3.0.0) a rider on the way when I closed still lands
		if DR.StayedNext and DR.StayedNext() then DR.PumpInvites() end -- (3.0.3) one who had paid by then is still invited
		-- closed: the console only needs the odd redraw, and one at once when the crew goes silent or its shards change
		if stateChanged or pulsing or crewNews or stillServes() or now - (DR.lastIdleDraw or -100) >= 30 then
			DR.lastIdleDraw = now
			DR.Changed()
		end
		return
	end
	if DR.QueueTick then DR.QueueTick(now) end
	DR.CheckAdvert()
	DR.PumpInvites()
	call("PumpChat")
	call("PumpTrade")
	local hasActive = stateChanged or pulsing or crewNews
		or (type(DR.moved) == "table" and next(DR.moved) ~= nil)
		or (type(DR.refusals) == "table" and next(DR.refusals) ~= nil)
	if not hasActive and type(DR.customers) == "table" then
		for _, c in pairs(DR.customers) do
			if type(c) == "table" and c.state ~= "lead" and c.state ~= "done" then
				hasActive = true
				break
			end
		end
	end
	if not hasActive and type(DR.GetAppOwed) == "function" then
		local buf = DR.owedScratch
		if not buf then buf = {}; DR.owedScratch = buf end
		for i = #buf, 1, -1 do buf[i] = nil end
		DR.GetAppOwed(buf)
		if buf[1] ~= nil then hasActive = true end
	end
	if hasActive or now - (DR.lastIdleDraw or -100) >= 30 then
		DR.lastIdleDraw = now
		DR.Changed()
	end
end
