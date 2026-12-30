-- Module: Drive.Log
-- Purpose: Earnings log and stats (was Drive_Log.lua).
-- API: W.Drive, DR.Log, DR.LogRide, DR.LogTeamRide, DR.LogRaid, DR.RaidCount, DR.LogAsk, DR.LogNet,
--   DR.LogRivals, DR.Rivals, DR.LogTick, DR.ResetStats, DR.RestoreStats, DR.ResetEarnings, DR.Stats, DR.DayStart, DR.LogSince, DR.LogTotals, DR.Hours,
--   DR.BestHours, DR.TryHours, DR.BusySoon, DR.DrivenSoFar, DR.ServerDay, DR.Streak, DR.TonightRides, DR.IsBestNight, DR.EarningsRecords,
--   DR.WDAYS, DR.Heatmap, DR.RideCount, DR.RecentRides, DR.RidersHelped, DR.ShiftCheck, DR.ShiftSummary,
--   DR.LogReport, DR.LogPrune, DR.SummonAvg (FEAT-01: the usual summon time of the last 20 whole rides; 2.6.0: the
--   median, so one slow ride does not move it),
--   DR.CountAuto, DR.CountWrong, DR.AutoRecord, DR.AutoRecordText,
--   DR.CountRide (a full fare from a rider who left the group a moment ago: Drive.Queue's applyPaid),
--   DR.LogGuildLanded (3.0.0: the 0g line of a guild ride known as one only after landing: Drive.Book),
--   DR.LogRating, DR.RatingSummary, DR.MedalStats, DR.LogThankYou, DR.HearThank, DR.RecentThanks,
--   DR.MoreGold (3.0.0: the lines that hold more gold for a ride another line began), DR.RiderLines, DR.RiderKeys, DR.RidesCut,
--   DR.LogRewritten (3.0.2),
--   DR.RidesEdits (2.8.2: how many rides lines were rewritten in place, for Core.Wrapped's memory)
-- Internals: (none)
-- Uses: (none)
-- Later: Drive.Book (DR.RideTimes)
-- Events: listens Listen DRIVE_RAID_DONE, Listen DRIVE_PAID, Listen DRIVE_BACK, Listen DRIVE_STATE, Listen DRIVE_PAID,
--   Listen DRIVE_STATE, Listen DRIVE_LOG, Listen DRIVE_STATE, Listen SETTINGS, login; fires DRIVE_LOG, DRIVE_EARNINGS_RESET,
--   DRIVE_NEWS ("firstFare")
-- Standalone: no
-- Test: tests/round4.lua, tests/drive/guild_rides_test.lua, tests/v300/g2_button_money_test.lua
-- From: Drive_Log.lua 1-754 (Wuber 2.2.1)
--
-- Wuber 2.0 · Drive_Log.lua (agent D): the driver's earnings log and stats.
--
-- Kept in W.db.drive.log (account-wide: one account = one game window for a multiboxer),
-- written to disk at logout or /reload. The line formats are the old summon log's, so
-- tools\heatmap.js reads both:
--   rides   one line per payment this window took:    "time,copper,name,dest,how,price"
--           (how: t = traded, m = marked paid by hand; price: the fare charged - 2.0 adds it,
--           so a tip is copper - price)
--   team    one line per payment a crew mate took:     "time,copper,name,dest,cashier,payee"
--           (for the in-game crew view only; the tool reads each account's own rides; 2.1 adds
--           payee = the summoner the rider was to pay, and logs here the rides a runner marks
--           paid for a summoner without Wuber)
--           (2.9.13) both have a seventh field: "1" = the payment is a ride's first, "h" = the same for a ride on the
--           house, "0" = more gold for a ride that was paid before. An older Wuber reads the first six and writes no more:
--           a line without it is a guess by the clock (ONE_RIDE).
--   raid    raiders summoned in raid mode (free), by local hour
--   asks    one line per buyer seen in public chat:    "time,want,name,where,dest,text"
--           (want: match, noplace, unclear, elsewhere; where: m = market channels, o = other)
--   open    minutes open (open and not paused), by local hour "2026111719"
--   seen    minutes the game ran with the engine active, by local hour
--   wreq    Wuber ride requests this window received, by local hour
--   wdec    ... and of those, the ones it declined
--   rivals  the most other Wuber drivers (not the crew) online at once, by local hour
-- Beside the log: W.db.drive.summons, the summon times of the last 20 whole rides (DR.SummonAvg).
-- Each window logs only what it saw or took; the tool adds payments, takes the longest open
-- time of any window per hour and counts a buyer several windows saw once.
--
-- Stats: W.db.drive.stats (lifetime, this account's payments) and DR.session (this session,
-- the whole crew), kept from DRIVE_PAID and DRIVE_STATE (A's Apply never touches them).

local ADDON, W = ...
W.Module("Drive.Log", {})
W.Drive = W.Drive or {}
local DR = W.Drive

-- Caps (2.2, review #27: a smaller WuberDB, so logout and /reload stay quick): rides keep the
-- earnings history; crew lines and public asks are only for the recent views. The hourly maps
-- keep 120 days.
local MAX_LINES = { rides = 10000, team = 2500, asks = 2500, ratings = 500, thanks = 50 }
local MAX_DAYS = 120
local MAX_HOURS = 24 * MAX_DAYS
DR.LOG_MAX_LINES, DR.LOG_MAX_DAYS = MAX_LINES, MAX_DAYS
local LISTS = { "rides", "team", "asks", "ratings", "thanks" }
local MAPS = { "open", "seen", "wreq", "wdec", "rivals", "raid" }
local MINUTE = 60
local THANKS_DAYS = 30
local THANKS_WINDOW = 120
local THANKS_MAX = 80
local inSession = {} -- [key] = { at, copper }: what DR.session.copper has of a rider's gold (a payment marked by hand is not in it), for gold that goes back
local recentPaid = {} -- [key] = now() of their last payment, for a thank-you within THANKS_WINDOW (older rows go at the next payment)

local function now()
	if type(time) == "function" then
		local ok, t = pcall(time)
		if ok and type(t) == "number" then return t end
	end
	return math.floor(GetTime())
end

-- (memory and speed pass) The hour key of a time, remembered by its quarter hour: every second of a quarter hour has the
-- same date and hour in every time zone (offsets, and their summer changes, fall on quarter hours). The driver console asks
-- for the hour of every ask in the log (up to 2,000) on each redraw: now one date() a quarter hour instead. At most
-- BUSY_SOON_DAYS of quarter hours are kept (the most one look needs), then the memory starts again.
local HOUR_KEYS_MAX = 28 * 96
local hourKeys, hourKeysN = {}, 0
local function hourKey(t)
	if type(t) ~= "number" then return date("%Y%m%d%H", t) end
	local q = math.floor(t / 900)
	local k = hourKeys[q]
	if k == nil then
		k = date("%Y%m%d%H", t)
		if hourKeysN >= HOUR_KEYS_MAX then hourKeys, hourKeysN = {}, 0 end
		hourKeys[q], hourKeysN = k, hourKeysN + 1
	end
	return k
end

-- epoch seconds of an hour key ("2026111719" -> 19:00 that day, local time)
local function keyTime(k)
	local y, mo, d, h = tostring(k):match("^(%d%d%d%d)(%d%d)(%d%d)(%d%d)$")
	if not y then return nil end
	local ok, t = pcall(time, { year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = 0, sec = 0 })
	if ok and type(t) == "number" then return t end
	return nil
end

local function driveDB()
	local db = W.db
	if type(db) ~= "table" then return nil end
	if type(db.drive) ~= "table" then
		if DR.InitDB then
			local ok = pcall(DR.InitDB)
			if not ok or type(db.drive) ~= "table" then return nil end
		else
			db.drive = { v = 1 }
		end
	end
	return db.drive
end

local function log()
	local d = driveDB()
	if not d then return nil end
	local l = d.log
	if type(l) ~= "table" then
		l = {}
		d.log = l
	end
	l.v = 1
	for _, k in ipairs(LISTS) do if type(l[k]) ~= "table" then l[k] = {} end end
	for _, k in ipairs(MAPS) do if type(l[k]) ~= "table" then l[k] = {} end end
	return l
end

local function stats()
	local d = driveDB()
	if not d then return nil end
	local s = d.stats
	if type(s) ~= "table" then
		s = {}
		d.stats = s
	end
	for _, k in ipairs({ "rides", "copper", "tips" }) do s[k] = tonumber(s[k]) or 0 end
	return s
end

local function session()
	DR.session = type(DR.session) == "table" and DR.session or {}
	local s = DR.session
	for _, k in ipairs({ "rides", "copper", "tips" }) do s[k] = tonumber(s[k]) or 0 end
	return s
end

function DR.Log()
	return log() or { v = 1, rides = {}, team = {}, asks = {}, ratings = {}, thanks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {}, raid = {} }
end

-- No commas, bars or line breaks inside a field.
local function field(v, max)
	v = tostring(v or ""):gsub("[,\r\n|]", " "):gsub("%s+", " ")
	v = v:gsub("^ ", ""):gsub(" $", "")
	if max and #v > max then v = v:sub(1, max) end
	return v
end

local cutOf = setmetatable({}, { __mode = "k" }) -- [a list of the log] = lines trimmed off its front this session (readFrom)
local function trim(list, max, resetKey)
	local over = #list - max
	if over <= 0 then return end
	cutOf[list] = (cutOf[list] or 0) + over
	-- one move, not one table.remove per line (each of those shifts the whole list)
	local n = #list
	for i = 1, n - over do list[i] = list[i + over] end
	for i = n - over + 1, n do list[i] = nil end
	if resetKey then
		local d = W.db and W.db.drive
		local r = type(d) == "table" and type(d.log) == "table" and d.log.earningsReset
		if type(r) == "table" and tonumber(r[resetKey]) then
			r[resetKey] = math.max(0, tonumber(r[resetKey]) - over)
		end
	end
end

local function push(list, line, max, resetKey)
	list[#list + 1] = line
	trim(list, max or MAX_LINES.rides, resetKey)
end

-- (2.9.2) True when a ride/team log line at index `idx` (timestamp `at`) predates the last earnings reset.
-- Uses line index (maintained by trim()) so even rides logged in the same second as the reset sort accurately.
local function isBeforeEarningsReset(r, nKey, idx, at)
	if type(r) ~= "table" then return false end
	local rn = tonumber(r[nKey])
	if rn ~= nil then return idx <= rn end
	local rat = tonumber(r.at)
	return rat ~= nil and at <= rat
end

local function destNow()
	if DR.Dest then
		local ok, d = pcall(DR.Dest)
		if ok and type(d) == "string" and d ~= "" then return d end
	end
	if W.DestHere then
		local ok, d = pcall(W.DestHere)
		if ok and type(d) == "table" then d = d.name end
		if ok and type(d) == "string" then return d end
	end
	return ""
end

local function copperOf(v) return math.max(0, math.floor(tonumber(v) or 0)) end

local medalVer, medalCache = 0, nil
local mine = false -- (this file says DRIVE_LOG itself: what it changed in place is counted, ridesEdits)
local function changed()
	medalVer = medalVer + 1
	medalCache = nil
	mine = true
	W.Fire("DRIVE_LOG")
	mine = false
end

---------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------

-- (2.9.13) What a payment is to its rider's ride (the seventh field, above). c.paid has this payment in it already, and the
-- row is not "paid" yet when it is the ride's first. A payment from somebody not on the list is no ride.
-- (3.0.0) onHouse: nothing was owed for the ride, so gold on it is a present. A gift that is still held is none once the fare is paid
-- in full (Drive.Book, DR.GiftPaid).
local function onHouse(c)
	return type(c) == "table" and (c.guildHouse or c.gifted and not (c.giftHeld and copperOf(c.paid) >= copperOf(c.price))) and true or false
end
local function rideMark(c, copper, price)
	if type(c) ~= "table" or c.crewRide then return "0" end
	if copperOf(c.paid) > copper or c.state == "paid" or c.state == "done" then return "0" end
	return (copperOf(price) <= 0 or onHouse(c)) and "h" or "1"
end

local function marked(line, mark) return mark and (line .. "," .. mark) or line end

function DR.LogRide(copper, name, how, price, mark)
	local l = log()
	if not l then return end
	copper = copperOf(copper)
	price = copperOf(price)
	push(l.rides, marked(table.concat({ now(), copper, field(name, 40), field(destNow(), 40), how == "m" and "m" or "t", price }, ","), mark), MAX_LINES.rides, "ridesN")
	changed()
	if copper > 0 and W.CheckMilestones then W.Safe("milestones", W.CheckMilestones) end
end

-- (2.8.2) A guild ride on the house (c.guildHouse, "Guild rides on the house"): ONE rides line for the whole ride,
-- "time,copper,name,dest,g,0" (how g: a guild ride, the fare 0, so all gold on it is a tip). Written with 0g when
-- the rider lands; a trade on the ride (a tip, BALLER MODE's +5g) rewrites that line's gold instead of adding a
-- second ride. The lifetime and session ride counts take the ride once. Returns whether it wrote.
local GUILD_LOOK = 200 -- how far back the line is looked for when a tip comes (a busy shift writes far fewer)
local ridesEdits = 0 -- (lines rewritten in place: the log's length and ends stay, Core.Wrapped's memory asks this)
function DR.RidesEdits() return ridesEdits end
local function logGuildRide(c, copper)
	local l = log()
	if not l or type(c) ~= "table" then return false end
	copper = copperOf(copper)
	local old = type(c.guildLine) == "string" and c.guildLine or nil
	local at, was = nil, 0
	if old then
		for i = #l.rides, math.max(1, #l.rides - GUILD_LOOK), -1 do
			if l.rides[i] == old then at = i break end
		end
		was = at and (tonumber(old:match("^%d+,(%d+),")) or 0) or 0
	end
	local line
	if at and copper > 0 and isBeforeEarningsReset(l.earningsReset, "ridesN", at, now()) then
		at, was = nil, 0 -- a post-reset tip on a pre-reset guild ride logs after the cutoff
	end
	if at then
		line = old:gsub("^(%d+),%d+,", "%1," .. (was + copper) .. ",", 1)
		l.rides[at] = line
		ridesEdits = ridesEdits + 1
	else
		line = table.concat({ now(), copper, field(c.name, 40), field(destNow(), 40), "g", 0 }, ",")
		push(l.rides, line, MAX_LINES.rides, "ridesN")
	end
	c.guildLine = line
	if not c.guildCounted then
		c.guildCounted = true
		local cashier = c.cashier and W.Key(c.cashier)
		local me = W.Key(W.Me())
		local st = stats()
		if st and (cashier == nil or cashier == me) then st.rides = st.rides + 1 end
		if DR.session then DR.session.rides = (tonumber(DR.session.rides) or 0) + 1 end
	end
	changed()
	return true
end
DR.LogGuildRide = logGuildRide

function DR.LogTeamRide(copper, name, cashierKey, payeeKey, mark)
	local l = log()
	if not l then return end
	push(l.team, marked(table.concat({ now(), copperOf(copper), field(name, 40), field(destNow(), 40), field(cashierKey, 40),
		field(payeeKey or cashierKey, 40) }, ","), mark), MAX_LINES.team, "teamN")
	changed()
end

-- Ratings (2.6.2): keep rider ratings ("time,stars,rideId,buyer"), at most 500 lines,
-- refusing a rideId already seen in the last 50 lines so a /reload cannot double-count it.
function DR.LogRating(rideId, buyer, stars)
	rideId = field(rideId, 60)
	local who = field(buyer, 40)
	stars = tonumber(stars)
	if rideId == "" or who == "" or not stars then return false end
	stars = math.floor(stars)
	if stars < 1 or stars > 5 then return false end
	local l = log()
	if not l then return false end
	local list = l.ratings
	local from = math.max(1, #list - 49)
	for i = from, #list do
		local line = list[i]
		if type(line) == "string" then
			local _, _, rid = line:match("^([^,]+),([^,]+),([^,]+),")
			if rid == rideId then return false end
		end
	end
	push(list, table.concat({ now(), stars, rideId, who }, ","), MAX_LINES.ratings)
	changed()
	if stars >= 5 and W.CheckMilestones then W.Safe("milestones", W.CheckMilestones) end
	return true
end

-- Returns average (one decimal) and count of logged ratings, or nil, 0 when empty.
function DR.RatingSummary()
	local l = log()
	local list = l and l.ratings
	if type(list) ~= "table" or #list == 0 then return nil, 0 end
	local sum, n = 0, 0
	for i = 1, #list do
		local line = list[i]
		if type(line) == "string" then
			local s = tonumber(line:match("^[^,]+,([^,]+),"))
			if s and s >= 1 and s <= 5 then
				sum = sum + s
				n = n + 1
			end
		end
	end
	if n == 0 then return nil, 0 end
	return math.floor((sum / n) * 10 + 0.5) / 10, n
end

-- Thank-yous kept (2.6.4): last five whispers from riders after a paid ride, kept 30 days on this PC only.
local function cleanThank(text)
	text = tostring(text or "")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	text = text:gsub("|H[^|]*|h(.-)|h", "%1")
	text = text:gsub("|T[^|]*|t", "")
	return W.Clean(text, THANKS_MAX)
end

local function pruneThanks(list)
	if type(list) ~= "table" then return end
	local cutoff = now() - THANKS_DAYS * 86400
	local out = {}
	for i = 1, #list do
		local e = list[i]
		if type(e) == "table" and (tonumber(e.at) or 0) >= cutoff then
			out[#out + 1] = e
		end
	end
	trim(out, MAX_LINES.thanks)
	for i = 1, #list do list[i] = nil end
	for i = 1, #out do list[i] = out[i] end
end

function DR.LogThankYou(sender, text)
	local s = W.Str(sender)
	local raw = W.Str(text)
	if not s or not raw then return false end
	local cleaned = cleanThank(raw)
	if cleaned == "" then return false end
	local short = W.Short(s)
	if short == "" or short == "?" then return false end
	local l = log()
	if not l then return false end
	local rs = type(W.Ruleset) == "function" and W.Ruleset() or nil
	l.thanks[#l.thanks + 1] = { at = now(), name = short, text = cleaned, ruleset = rs }
	pruneThanks(l.thanks)
	changed()
	return true
end

function DR.RecentThanks(limit)
	limit = tonumber(limit) or 5
	local l = log()
	local list = l and l.thanks
	if type(list) ~= "table" or #list == 0 or limit <= 0 then return {} end
	local cutoff = now() - THANKS_DAYS * 86400
	local out = {}
	for i = #list, 1, -1 do
		local e = list[i]
		if type(e) == "table" and (tonumber(e.at) or 0) >= cutoff
			and (type(W.SeenHere) ~= "function" or W.SeenHere(e)) then
			local name = W.Str(e.name)
			local text = W.Str(e.text)
			if name and text then
				out[#out + 1] = { at = e.at, name = name, text = text }
				if #out >= limit then break end
			end
		end
	end
	return out
end

-- Raid mode (2.1): one raider summoned (free). Counted once per raider per 10 minutes.
local raidSeen = {}
function DR.LogRaid(name)
	local l = log()
	local k = W.Key(name)
	if not l or not k then return end
	if (DR.CrewRideKey and DR.CrewRideKey(k)) then return end -- (2.7.0) a crew ride counts for nothing
	local t = now()
	if raidSeen[k] and t - raidSeen[k] < 600 then return end
	raidSeen[k] = t
	local hk = hourKey(t)
	l.raid[hk] = (tonumber(l.raid[hk]) or 0) + 1
	changed()
end

-- Raiders summoned since `since` (epoch seconds; default: the last 6 hours, "tonight", as the console says).
function DR.RaidCount(since)
	local l = log()
	if not l then return 0 end
	since = tonumber(since) or (now() - 6 * 3600)
	local from, n = hourKey(since), 0
	for hk, m in pairs(l.raid) do
		if tostring(hk) >= from then n = n + (tonumber(m) or 0) end
	end
	return n
end

-- A raider landed after a summon (A fires it in every window; the caster's window also counts
-- its own END in raid mode, in case the event never comes).
W.Listen("DRIVE_RAID_DONE", function(name) DR.LogRaid(name) end)

local WANTS = { match = true, noplace = true, unclear = true, elsewhere = true }
function DR.LogAsk(want, name, text, inMarket)
	local l = log()
	if not l or not WANTS[want] then return end
	push(l.asks, table.concat({ now(), want, field(name, 40), inMarket and "m" or "o", field(destNow(), 40), field(text, 100) }, ","), MAX_LINES.asks)
	changed()
end

-- A Wuber request this window received ("wreq") or declined ("wdec"), this hour.
function DR.LogNet(kind)
	local l = log()
	if not l or (kind ~= "wreq" and kind ~= "wdec") then return end
	local k = hourKey(now())
	l[kind][k] = (tonumber(l[kind][k]) or 0) + 1
end

-- Other Wuber drivers online right now: the most seen this hour is kept.
function DR.LogRivals(n)
	local l = log()
	n = tonumber(n)
	if not l or not n then return end
	local k = hourKey(now())
	l.rivals[k] = math.max(tonumber(l.rivals[k]) or 0, math.max(0, math.floor(n)))
end

---------------------------------------------------------------------------
-- The minute: seen, open, rivals
---------------------------------------------------------------------------

local function locked()
	if not DR.Lock then return false end
	local ok, why = pcall(DR.Lock)
	return ok and why ~= nil
end

local function active()
	if locked() then return false end
	if DR.Active then
		local ok, on = pcall(DR.Active)
		return ok and on == true
	end
	return false
end

local function isOpen()
	-- selling only: raid summons (free) are not open hours in the heatmap
	local open = DR.Selling or DR.IsOpen
	if open then
		local ok, on = pcall(open)
		if ok then on = on == true else on = false end
		if not on then return false end
	else
		local c = W.Char and W.Char()
		if not (c and c.drive == true) then return false end
	end
	if DR.IsPaused then
		local ok, p = pcall(DR.IsPaused)
		if ok and p then return false end
	else
		local c = W.Char and W.Char()
		if c and c.paused then return false end
	end
	return true
end

local function isCrewKey(k)
	if not DR.IsCrewKey then return false end
	local ok, yes = pcall(DR.IsCrewKey, k)
	return ok and yes == true
end

-- How many drivers other than me and my crew are on Wuber now.
function DR.Rivals()
	if W.RINGS_ON then return W.Mod("Net.RingRider").rivals(isCrewKey) end -- rings
	local n = 0
	local me = W.Key(W.Me())
	for key, d in pairs(W.drivers or {}) do
		if type(d) == "table" and key ~= me and not isCrewKey(key) then n = n + 1 end
	end
	return n
end

local lastMinute -- GetTime() of the last minute counted

local function minute()
	local l = log()
	if not l then return end
	local k = hourKey(now())
	l.seen[k] = (tonumber(l.seen[k]) or 0) + 1
	if isOpen() then l.open[k] = (tonumber(l.open[k]) or 0) + 1 end
	DR.LogRivals(DR.Rivals())
	changed()
end

-- Called once a second by DR.Tick (and every few seconds by our own ticker, in case the
-- engine's tick isn't running): a minute is counted once 60 s have passed.
function DR.LogTick()
	-- (the engine's tick and our own ticker both call this; a minute is counted once)
	if DR.ShiftCheck then DR.ShiftCheck() end
	if not active() then
		lastMinute = nil
		return
	end
	local t = GetTime()
	if not lastMinute then
		lastMinute = t
		return
	end
	if t - lastMinute < MINUTE then return end
	lastMinute = lastMinute + MINUTE
	if t - lastMinute >= MINUTE then lastMinute = t end -- a long freeze: one minute, not many
	minute()
end

---------------------------------------------------------------------------
-- Stats from the engine's events
---------------------------------------------------------------------------

local function findCustomer(name)
	if not (DR.Find and name) then return nil end
	local ok, c = pcall(DR.Find, name)
	if ok and type(c) == "table" then return c end
	return nil
end

local THANK_REQUEST_WORDS = {
	wtb = true, lf = true, lfs = true, lfg = true, need = true, want = true,
	buying = true, pay = true, paying = true, pls = true, plz = true, please = true,
	can = true, could = true, anyone = true, anybody = true, someone = true, somebody = true,
	inv = true, invite = true,
}
local THANK_WORDS = {
	ty = true, thx = true, thanks = true, thank = true, tyvm = true, tysm = true, tysvm = true,
	cheers = true, appreciate = true, appreciated = true,
	fast = true, quick = true, quickie = true, great = true, best = true, awesome = true,
	amazing = true, nice = true, good = true, smooth = true, clean = true, clutch = true,
	legend = true, lifesaver = true, saved = true, love = true, loved = true,
}

local function looksLikeThank(text)
	if type(DR.WuberLine) == "function" and DR.WuberLine(text) then return false end
	local cleaned = cleanThank(text)
	if cleaned == "" or cleaned:find("?", 1, true) then return false end
	local praised = false
	for w in cleaned:lower():gmatch("%a+") do
		if THANK_REQUEST_WORDS[w] then return false end
		if THANK_WORDS[w] then praised = true end
	end
	return praised
end

function DR.HearThank(text, sender)
	if locked() then return false end
	local s, raw = W.Str(sender), W.Str(text)
	if not s or not raw then return false end
	local key = W.Key(s)
	local me = W.myKey or W.Key(W.Me())
	if not key or key == me then return false end
	local paid = recentPaid[key]
	local okWindow = false
	if paid then
		local dt = now() - paid
		okWindow = dt >= 0 and dt <= THANKS_WINDOW
	else
		local c = findCustomer(s)
		local cPaid = c and tonumber(c.paidAt)
		if cPaid then
			local payee = DR.PayeeKey and DR.PayeeKey(c) or nil
			local isMine = (c.cashier == nil or c.cashier == me) and (payee == nil or payee == me)
			if isMine then
				local gt = type(W.Now) == "function" and W.Now() or GetTime()
				local dt = gt - cPaid
				okWindow = dt >= 0 and dt <= THANKS_WINDOW
			end
		end
	end
	if not okWindow then return false end
	if type(DR.Classify) == "function" and DR.Classify(raw) == "request" and not looksLikeThank(raw) then return false end
	return DR.LogThankYou(s, raw)
end

-- the ride rows that are counted already (countRide, below)
local counted = setmetatable({}, { __mode = "k" })

-- gold counted from a hand mark, per ride row, still to be covered by a later trade (HUNT-45)
local handPaid = setmetatable({}, { __mode = "k" })

-- This character's first fare: gold this window took in a trade, by a driver without a title yet. Kept for its card (DR.FirstFareNews,
-- Drive.Rank). Before the ride is counted below: the medal of that ride waits behind the card, not in front of it.
W.Listen("DRIVE_PAID", function(name, copper, _, _, mine, how)
	copper = W.Num(copper) or 0
	if not mine or how == "m" or copper <= 0 or DR.Role() ~= "driver" then return end -- (a clicker who takes the gold drives nobody)
	local ch = W.Char()
	if type(ch) ~= "table" or ch.firstFareSeen or type(ch.firstFare) == "table" then return end
	if type(DR.RankInfo) == "function" and (W.Num(DR.RankInfo().rung) or 1) >= 2 then return end
	ch.firstFare = { copper = copper, who = W.Str(name) or "Rider" }
	W.Fire("DRIVE_NEWS", "firstFare")
end)

-- DRIVE_PAID: name, copper, tip, cashierKey, mine, how ("t" traded | "m" by hand), price
-- (A keeps DR.session; D keeps the lifetime stats and the log lines)
W.Listen("DRIVE_PAID", function(name, copper, tip, cashierKey, mine, how, price)
	local payer, came = W.Key(name), copperOf(copper)
	if payer and how ~= "m" and came > 0 then
		local t, had = now(), inSession[payer]
		for k, e in pairs(inSession) do if t - e.at > 3600 then inSession[k] = nil end end -- (nothing goes back after an hour)
		inSession[payer] = { at = t, copper = came + (had and t - had.at <= 3600 and had.copper or 0) }
	end
	if locked() then return end
	copper = copperOf(copper)
	tip = copperOf(tip)
	-- (3.0.0: whoever left a moment ago pays for the ride they left with, as Drive.Queue's applyPaid counts it)
	local key, c = W.Key(name), findCustomer(name)
	if DR.PaidRow then c = DR.PaidRow(c, key) end
	local gone = not c and key and DR.recentLeft and DR.recentLeft[key]
	if gone and GetTime() - gone.at <= DR.LEFT_KEEP then c = gone.c end
	if price == nil and c then price = c.price end
	local byHand = how == "m"
	if c and not c.crewRide and not byHand and onHouse(c) then tip = copper end
	local payee = c and DR.PayeeKey and DR.PayeeKey(c) or nil
	local me = W.myKey or W.Key(W.Me())
	-- marked paid for the summoner who got the gold (no Wuber there): their ride and their gold, not mine
	local theirs = mine and byHand and payee and payee ~= me and not DR.FareOpen(c) -- (3.0.0: nobody saw who cast them: who marks it had it)
	local st = stats()
	if mine and st and not theirs then
		local pk = W.Key(name)
		if pk then
			-- (long session) a payment is only read for a thank-you within THANKS_WINDOW: older ones go, so a long shift keeps
			-- no row for every rider who ever paid
			local t = now()
			for k, at in pairs(recentPaid) do
				if t - at > THANKS_WINDOW then recentPaid[k] = nil end
			end
			recentPaid[pk] = t
		end
		-- a ride marked paid by hand counts its gold too; a later trade for the same ride only counts
		-- what the hand mark did not already cover (HUNT-45)
		local credit = copper
		if c and byHand then
			handPaid[c] = (handPaid[c] or 0) + copper
		elseif c and handPaid[c] then
			local cover = math.min(handPaid[c], copper)
			handPaid[c] = handPaid[c] - cover
			credit = copper - cover
			if handPaid[c] <= 0 then handPaid[c] = nil end
		end
		st.copper = st.copper + credit
		if not byHand then st.tips = st.tips + tip end
	end
	local mark = rideMark(c, copper, price)
	if theirs then
		if c then counted[c] = true end -- (3.0.0) their ride: not one of mine when the row reaches "paid"
		DR.LogTeamRide(copper > 0 and copper or copperOf(price), (c and c.name) or name, payee, payee, mark)
	elseif mine and c and c.guildHouse and not byHand then
		logGuildRide(c, copper) -- (2.8.2) a tip on a guild ride: the ride's one line, its gold raised
	elseif mine then
		if c and c.wuberHour == true and not c.crewRide and (not DR.Mode or DR.Mode() ~= "raid") and (copper > 0 or (tonumber(c.paid) or 0) > 0) then
			local l = log()
			if l then l.wuberHour = true; medalCache = nil end
		end
		DR.LogRide(copper, (c and c.name) or name, byHand and "m" or "t", price, mark)
	else
		DR.LogTeamRide(copper, (c and c.name) or name, cashierKey, payee, mark)
	end
end)

-- DRIVE_BACK: key, copper, by (3.0.0): gold a rider paid before their ride went back to them in a trade. It is taken off their newest
-- lines, mine or the crew's (a line without gold goes: there was no ride), and off this account's gold as far as it was here. When
-- a crew mate handed it back (by), my own lines stay: that gold was not in them. The session loses only what it had counted.
W.Listen("DRIVE_BACK", function(key, copper, by)
	local l = log()
	if locked() or not l then return end
	local e = inSession[key]
	local known = e and math.min(e.copper, copper) or 0
	if e then e.copper = e.copper - known end
	session().copper = math.max(0, session().copper - known)
	for _, list in ipairs((by == nil or by == W.myKey) and { l.rides, l.team } or { l.team }) do
		local mine = list == l.rides
		for i = #list, math.max(1, #list - GUILD_LOOK), -1 do
			local at, had, who, rest = tostring(list[i]):match("^(%d+),(%d+),([^,]*)(,.*)$")
			local how = rest and mine and rest:match("^,[^,]*,([^,]*)")
			if copper <= 0 or at and now() - tonumber(at) > 3600 then break end
			if at and W.Key(who) == key and tonumber(had) > 0 and how ~= "g" and how ~= "m"
				and not isBeforeEarningsReset(l.earningsReset, mine and "ridesN" or "teamN", i, tonumber(at)) then
				local off = math.min(tonumber(had), copper)
				copper = copper - off
				if off < tonumber(had) then list[i] = at .. "," .. (tonumber(had) - off) .. "," .. who .. rest else table.remove(list, i) end
				ridesEdits = ridesEdits + 1
				local st = mine and stats()
				if st then st.copper = math.max(0, st.copper - off) end
			end
		end
	end
	changed()
end)

-- a ride counts once, when its rider reaches "paid" (on the cashier's account for the lifetime),
-- or, for a rider who left the group a moment ago and then paid in full (a row that never reaches
-- "paid"), when Drive.Queue counts it in the session (DR.CountRide)
local function countRide(c)
	if type(c) ~= "table" or counted[c] or c.crewRide or c.guildCounted or locked() then return end -- (2.8.2: counted when it landed)
	counted[c] = true
	local me = W.Key(W.Me())
	local cashier = c.cashier and W.Key(c.cashier)
	if cashier == nil or cashier == me then
		local st = stats()
		if st then st.rides = st.rides + 1 end
		if c.wuberHour == true and (not DR.Mode or DR.Mode() ~= "raid") then
			local l = log()
			if l and not l.wuberHour then
				l.wuberHour = true
				medalCache = nil
				if W.CheckMilestones then W.Safe("milestones", W.CheckMilestones) end
			end
		end
	end
	changed()
end
function DR.CountRide(c) countRide(c) end
-- (2.8.2) a guild ride on the house is finished when its rider lands (summoned here, not walked): its 0g line
local function guildLanded(c)
	if type(c) ~= "table" or not c.guildHouse or c.guildLine or c.crewRide or locked() then return end
	if c.state ~= "arrived" or c.walked or (tonumber(c.tries) or 0) <= 0 then return end
	logGuildRide(c, 0)
end
DR.LogGuildLanded = guildLanded -- (3.0.0) Drive.Book: the rider was known as a guild member only after landing
W.Listen("DRIVE_STATE", guildLanded)

W.Listen("DRIVE_STATE", function(c, was)
	if type(c) ~= "table" then return end
	-- the same row back below paid is a new ride (a repeat rider): it counts again
	if (counted[c] or handPaid[c]) and DR.Rank and DR.Rank(c.state) < DR.Rank("paid") then counted[c] = nil handPaid[c] = nil end
	if c.state ~= "paid" then return end
	countRide(c)
end)

-- "Reset counts" (Earnings): the lifetime and session counts, not the log.
-- (decisions N) Returns what it took away, { ever = { rides, copper, tips }, session = { ... }, n = how many of the six
-- were not zero }, for DR.RestoreStats (Earnings' Undo).
function DR.ResetStats()
	local st = stats()
	local s = session()
	local removed = { ever = { rides = 0, copper = 0, tips = 0 }, session = { rides = s.rides, copper = s.copper, tips = s.tips }, n = 0 }
	if st then
		removed.ever = { rides = st.rides, copper = st.copper, tips = st.tips }
		st.rides, st.copper, st.tips = 0, 0, 0
	end
	for _, part in ipairs({ removed.ever, removed.session }) do
		for _, k in ipairs({ "rides", "copper", "tips" }) do if part[k] ~= 0 then removed.n = removed.n + 1 end end
	end
	s.rides, s.copper, s.tips = 0, 0, 0
	removed.inSession, inSession = inSession, {}
	changed()
	return removed
end

-- (decisions N) Undo of DR.ResetStats: adds back exactly what it took away (a ride counted since stays counted).
function DR.RestoreStats(removed)
	if type(removed) ~= "table" then return false end
	local st, s = stats(), session()
	for _, k in ipairs({ "rides", "copper", "tips" }) do
		if st and type(removed.ever) == "table" then st[k] = st[k] + (tonumber(removed.ever[k]) or 0) end
		if type(removed.session) == "table" then s[k] = s[k] + (tonumber(removed.session[k]) or 0) end
	end
	for k, e in pairs(removed.inSession or {}) do
		local had = inSession[k]
		inSession[k] = { at = math.max(e.at, had and had.at or 0), copper = e.copper + (had and had.copper or 0) }
	end
	changed()
	return true
end

-- (2.9.2) "Reset my earnings" (Settings > Driving): zeroes ONLY money totals while keeping ride counts,
-- streaks, badges, titles, log lines and every other saved field intact. Sends nothing over the network.
function DR.ResetEarnings()
	local d = W.db and W.db.drive
	if type(d) == "table" then
		if type(d.stats) == "table" then
			d.stats.copper, d.stats.tips = 0, 0
		end
		local l = d.log
		if type(l) == "table" then
			local rn = type(l.rides) == "table" and #l.rides or 0
			local tn = type(l.team) == "table" and #l.team or 0
			if rn > 0 or tn > 0 or l.earningsReset ~= nil then
				l.earningsReset = { at = now(), ridesN = rn, teamN = tn }
			end
		end
	end
	if type(DR.session) == "table" then
		DR.session.copper, DR.session.tips = 0, 0
		inSession = {}
	end
	if type(DR.ResetCutGold) == "function" then
		pcall(DR.ResetCutGold)
	elseif type(d) == "table" and type(d.log) == "table" then
		local l = d.log
		if type(l.shift) == "table" and type(l.shift.cut) == "table" then l.shift.cut.gold = 0 end
		if type(l.cut) == "table" then
			for _, e in ipairs(l.cut) do
				if type(e) == "table" then e.gold = 0 end
			end
		end
	end
	changed()
	W.Fire("DRIVE_EARNINGS_RESET")
	return true
end

function DR.Stats()
	local st, s = stats() or { rides = 0, copper = 0, tips = 0 }, session()
	return { rides = st.rides, copper = st.copper, tips = st.tips }, { rides = s.rides, copper = s.copper, tips = s.tips }
end

---------------------------------------------------------------------------
-- The summon time (FEAT-01): how long a ready driver's summon takes, request to arrival
---------------------------------------------------------------------------
-- W.db.drive.summons = { { total = s, cast = s }, ... }, newest last, at most 20: whole seconds from
-- the rider's request to their arrival, and from the cast start to the arrival, of a ride this window
-- saw whole. The markers on the rider's row: c.sumAt = GetTime() at the DRIVE_STATE to "queued" (the
-- moment they asked; a lead listed earlier counts from then), set only while the driver was ready
-- (selling, not paused, no ride under way, nobody queued ahead); c.castAt (the CAST fact); c.sumArr =
-- c.arrivedAt when this window saw them arrive (DR.QueueTick sets it before the state; a crew window's
-- ST has none yet); c.sumHand = a payment marked by hand. A ride counts once, at "paid", when request
-- <= cast <= arrival, it was summoned (tries, not walked), paid by trade and still selling (raid
-- summons are no rides). A row back after a /reload has no c.sumAt (never saved): it gives nothing.
-- While the test addon's test mode is on (DR.SimHooks is set) the cast and the arrival are stood in
-- for: no request is marked and nothing is added, so a ride that crosses the mode gives nothing too.
local SUMMON = { KEEP = 20, MIN = 3, MAX = 900 }

local function summonReady(c)
	if DR.SimHooks ~= nil then return false end
	if not (DR.Selling and DR.Selling()) or type(DR.Busy) ~= "function" then return false end
	if DR.IsPaused and DR.IsPaused() then return false end
	if DR.Busy() then return false end
	for _, other in pairs(DR.customers or {}) do
		if other ~= c and other.state == "queued" then return false end
	end
	return true
end

local function addSummon(total, cast)
	total, cast = math.floor(total + 0.5), math.floor(cast + 0.5)
	if total < 1 or total > SUMMON.MAX or cast < 0 or cast > total then return end
	local d = driveDB()
	if not d then return end
	if type(d.summons) ~= "table" then d.summons = {} end
	local list = d.summons
	list[#list + 1] = { total = total, cast = cast }
	while #list > SUMMON.KEEP do table.remove(list, 1) end
	changed()
end

W.Listen("DRIVE_PAID", function(name, copper, tip, cashierKey, mine, how)
	if how ~= "m" then return end
	local c = findCustomer(name)
	if c then c.sumHand = true end
end)

W.Listen("DRIVE_STATE", function(c, was)
	if type(c) ~= "table" or not DR.Rank then return end
	local rank, wasRank, paid = DR.Rank(c.state), DR.Rank(was), DR.Rank("paid")
	-- a new row, a lead, or the row back for another ride: no marks from before
	if was == nil or was == "lead" or was == "done" or (wasRank >= paid and rank < paid) then
		c.sumAt, c.sumArr, c.sumHand = nil, nil, nil
	end
	if c.state == "queued" then
		c.sumAt, c.sumArr, c.sumHand = nil, nil, nil
		if W.loggedIn and not locked() and summonReady(c) then c.sumAt = GetTime() end
	elseif c.state == "arrived" then
		local at = tonumber(c.arrivedAt)
		c.sumArr = (at and not c.walked and wasRank < rank) and at or nil
	elseif c.state == "paid" and c.sumAt then
		local req, cast, arr = c.sumAt, tonumber(c.castAt), c.sumArr
		c.sumAt = nil
		if DR.SimHooks ~= nil then return end
		if not (cast and arr) or c.sumHand or c.walked or (tonumber(c.tries) or 0) < 1 then return end
		if req > cast or cast > arr or locked() or not (DR.Selling and DR.Selling()) then return end
		addSummon(arr - req, arr - cast)
	end
end)

-- The middle value of a list of numbers (sorted in place); with an even count the mean of the two middle ones.
local function median(list)
	table.sort(list)
	local n = #list
	if n % 2 == 1 then return list[(n + 1) / 2] end
	return (list[n / 2] + list[n / 2 + 1]) / 2
end

-- The usual summon of the kept rides (the last 20), whole seconds: total (request to arrival), cast (cast start to
-- arrival), count; total and cast are nil until there are 3. (2.6.0) The median of each, not the mean: one slow
-- ride no longer drags "Usually about 45 sec" up. The name and D field 21 stay as they were. Never a made-up number.
function DR.SummonAvg()
	local d = driveDB()
	local list = (d and type(d.summons) == "table") and d.summons or nil
	if not list or #list < SUMMON.MIN then return nil, nil, list and #list or 0 end
	local totals, casts = {}, {}
	for i = math.max(1, #list - SUMMON.KEEP + 1), #list do
		local s = list[i]
		local t = type(s) == "table" and tonumber(s.total) or nil
		local k = type(s) == "table" and tonumber(s.cast) or nil
		if t and k and t >= 1 and t <= SUMMON.MAX and k >= 0 and k <= t then
			totals[#totals + 1], casts[#casts + 1] = t, k
		end
	end
	local n = #totals
	if n < SUMMON.MIN then return nil, nil, n end
	return math.floor(median(totals) + 0.5), math.floor(median(casts) + 0.5), n
end

---------------------------------------------------------------------------
-- The careful record (2.4, p2): auto-invites sent and those marked wrong
---------------------------------------------------------------------------

local function careful(write)
	local d = driveDB()
	if not d then return nil end
	local k = d.careful
	if type(k) ~= "table" then
		if not write then return nil end
		k = { auto = 0, wrong = 0 }
		d.careful = k
	end
	local a = math.max(0, math.floor(tonumber(k.auto) or 0))
	local w = math.max(0, math.floor(tonumber(k.wrong) or 0))
	if write then k.auto, k.wrong = a, w end
	return k, a, w
end

local function bumpCareful(field)
	if DR.SimHooks ~= nil then return end -- the test addon's pretend rides are no part of the record
	local k = careful(true)
	if not k then return end
	k[field] = k[field] + 1
	changed()
end

function DR.CountAuto(c) bumpCareful("auto") end
function DR.CountWrong(c) bumpCareful("wrong") end

function DR.AutoRecord()
	local k, a, w = careful(false)
	if not k then return 0, 0 end
	return a, w
end

function DR.AutoRecordText()
	local auto, wrong = DR.AutoRecord()
	if auto <= 0 then return nil end
	-- (one whole key for each count form: "1 auto-invite · 0 wrong", "2 auto-invites · 1 wrong")
	return W.Plural(auto, "%d auto-invite · %d wrong", "%d auto-invites · %d wrong", wrong)
end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------

-- When the day of t began on this computer's clock. The game says it: on the two days a year on which the clocks change, t less the
-- hours on the clock is an hour off. That sum is what is left when the game gives nothing, or no time of that day.
function DR.DayStart(t)
	t = tonumber(t) or now()
	local ok, d = pcall(date, "*t", t)
	if not ok or type(d) ~= "table" then return t - t % 86400 end
	local start
	ok, start = pcall(time, { year = d.year, month = d.month, day = d.day, hour = 0 })
	if ok and type(start) == "number" and start <= t and t - start < 90000 then return start end -- (at most 25 hours ago)
	return t - ((tonumber(d.hour) or 0) * 3600 + (tonumber(d.min) or 0) * 60 + (tonumber(d.sec) or 0))
end

-- `days`: "today" (or 0, or 1) = since local midnight; else the last N days.
local function sinceOf(days)
	local t = now()
	if days == nil or days == "today" or tonumber(days) == nil or tonumber(days) <= 1 then return DR.DayStart(t) end
	return t - math.floor(tonumber(days)) * 86400
end
DR.LogSince = sinceOf

-- (3.0.0) The lines that hold more gold for a ride another line began (a fare paid in two trades, a tip in a second one, a trade
-- after the ride was marked paid by hand), taken by this account or by the crew: { [the list] = { [line number] = { cover (copper
-- the hand mark counted already), tip (what this gold is over the fare), gold (true: a line before it had gold) } } }. Only a line
-- that says so itself ("0"), and only this long after that rider's last line: "0" is written for somebody not on the list as well.
-- Worked out once, and again when a line came (a guild ride's line is raised in place: no such ride has a "0" line).
local ONE_RIDE = 1800 -- payments this close together are one ride, as far as a line without the seventh field can tell

-- (3.0.2) A long history is read once, then only its new lines. A payment, a buyer's ask in public chat and the minute's tick each had
-- all of up to 12,500 lines read again, by five readers: with 9,000 rides in the log 10 MB of garbage and a stutter every time.
-- A reader keeps a mark for each list it reads. readFrom(mark, list) -> the first line it has not read, and how many of those it read
-- went off the front since (line numbers fell by that); 1 and nil: read all of it (another list, sorted anew, a line changed in place).
local function readFrom(mark, list)
	local n, cut = #list, cutOf[list] or 0
	local gone = cut - (mark.cut or 0)
	local at = (mark.n or 0) - gone -- where the last line it read stands now
	local from = 1
	if mark.list == list and mark.edits == ridesEdits and at >= 0 and at <= n and (at == 0 or list[at] == mark.last) then
		from = at + 1
	else
		gone = nil
	end
	mark.list, mark.edits, mark.cut, mark.n, mark.last = list, ridesEdits, cut, n, list[n]
	return from, gone
end

-- The lines of one rider: prev[line] is that rider's line before it (0: none), last[key] their newest. Lines are counted from the first
-- one of this session, so a trimmed log moves none.
local chains = { rides = { mark = {} }, team = { mark = {} } }
local function chained(which, list)
	local s = chains[which]
	local from, gone = readFrom(s.mark, list)
	local cut = s.mark.cut
	if not gone then s.prev, s.last = {}, {} end
	for id = cut - (gone or 0) + 1, cut do s.prev[id] = nil end
	for i = from, #list do
		local who = tostring(list[i]):match("^[^,]*,[^,]*,([^,]*)") -- (an old line may end with the name)
		local k = who and who ~= "" and W.Key(who)
		if k then s.prev[cut + i], s.last[k] = s.last[k] or 0, cut + i end
	end
	return s, cut
end

-- (3.0.2) How many ride lines, mine and the crew's, went off the front of the log this session.
function DR.RidesCut()
	local l = log()
	return l and (cutOf[l.rides] or 0) + (cutOf[l.team] or 0) or 0
end
-- (3.0.2) The numbers of a rider's lines in the log: in rides and in team, each the oldest first.
function DR.RiderLines(k)
	local l, out = log(), { {}, {} }
	if not l or not k then return out[1], out[2] end
	for at, which in ipairs({ "rides", "team" }) do
		local s, cut = chained(which, l[which])
		local mine, id = out[at], s.last[k]
		while id and id > cut do mine[#mine + 1], id = id - cut, s.prev[id] end
		for i = 1, math.floor(#mine / 2) do mine[i], mine[#mine + 1 - i] = mine[#mine + 1 - i], mine[i] end
	end
	return out[1], out[2]
end
-- The key of everybody with a line in the log.
function DR.RiderKeys()
	local l, out = log(), {}
	for _, which in ipairs(l and { "rides", "team" } or {}) do
		local s, cut = chained(which, l[which])
		for k, id in pairs(s.last) do if id > cut then out[k] = true end end
	end
	return out
end

-- What is known of the lines of one rider that hold more gold (DR.MoreGold), as { [the list] = { [line number] = ... } }.
local function moreOf(who, rides, team)
	local of, out = {}, { [rides] = {}, [team] = {} }
	local mineAt, teamAt = DR.RiderLines(W.Key(who))
	for _, list in ipairs({ rides, team }) do
		for _, i in ipairs(list == rides and mineAt or teamAt) do
			local at, copper, name, how, price, mark = tostring(list[i]):match("^(%d+),(%d+),([^,]*),[^,]*,?([^,]*),?([^,]*),?([^,]*)")
			if name == who then
				local mine = list == rides -- (a crew line names cashier and payee there)
				of[#of + 1] = { list = list, i = i, seq = #of, at = tonumber(at), copper = tonumber(copper), hand = mine and how == "m",
					price = mine and tonumber(price) or 0, more = mark == "0" }
			end
		end
	end
	table.sort(of, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		if a.more ~= b.more then return b.more end
		return a.seq < b.seq
	end)
	local last, got, hand, price
	for _, x in ipairs(of) do
		local goesOn = x.more and last ~= nil and x.at - last <= ONE_RIDE
		if not goesOn then got, hand, price = 0, 0, 0 end
		last, price = x.at, math.max(price, x.price)
		local cover = x.hand and 0 or math.min(hand, x.copper)
		hand = x.hand and hand + x.copper or hand - cover
		local now = got + x.copper - cover
		if goesOn then
			out[x.list][x.i] = { cover = cover, gold = got > 0, tip = price > 0 and math.max(0, now - price) - math.max(0, got - price) or 0 }
		end
		got = now
	end
	return out, of
end

local more = { rides = {}, team = {}, names = {}, redone = 0 } -- names: the riders with a "0" line; redone: times an older line's answer changed
-- whether a line before `from` has another answer now
local function answersMoved(was, is, from)
	for i, x in pairs(was) do
		local y = is[i]
		if i < from and not (y and x.cover == y.cover and x.gold == y.gold and x.tip == y.tip) then return true end
	end
	for i in pairs(is) do if i < from and not was[i] then return true end end
	return false
end
function DR.MoreGold()
	local l = log()
	if not l then return {} end
	local rides, team = l.rides, l.team
	local fromR, goneR = readFrom(more.rides, rides)
	local fromT, goneT = readFrom(more.team, team)
	local was, anew = more.out, goneR ~= 0 or goneT ~= 0 or not more.out
	if not anew and fromR > #rides and fromT > #team then return was end
	if anew then more.names = {} end
	local look -- the riders to work out (again)
	for _, list in ipairs({ rides, team }) do
		for i = anew and 1 or list == rides and fromR or fromT, #list do
			local line = tostring(list[i])
			local who
			if line:byte(-1) == 48 and line:byte(-2) == 44 then -- ",0"
				who = line:match("^%d+,%d+,([^,]+),[^,]*,[^,]*,[^,]*,0$")
				if who then more.names[who] = true end
			end
			if not who and not anew and next(more.names) then
				who = line:match("^%d+,%d+,([^,]*)")
				if who and not more.names[who] then who = nil end
			end
			if who then
				look = look or {}
				look[who] = true
			end
		end
	end
	if not look and not anew then return was end
	-- (a new table whenever an answer is another one: Core.Wrapped asks that)
	local out = { [rides] = {}, [team] = {} }
	for _, list in ipairs(anew and {} or { rides, team }) do for i, x in pairs(was[list]) do out[list][i] = x end end
	for who in pairs(look or {}) do
		local new, of = moreOf(who, rides, team)
		for _, x in ipairs(of) do out[x.list][x.i] = new[x.list][x.i] end
	end
	-- (a list whose own lines moved is read anew by everybody who asks about it)
	if goneR == 0 and answersMoved(was[rides], out[rides], fromR) or goneT == 0 and answersMoved(was[team], out[team], fromT) then more.redone = more.redone + 1 end
	more.out = out
	return out
end
-- Somebody else says the log changed: any line may be another one now, so all of it is read anew.
W.Listen("DRIVE_LOG", function() if not mine then ridesEdits = ridesEdits + 1 end end)

-- Where the lines from `since` on begin: every line was written after the one before it, so the place is found in a few looks. 1 (read
-- them all) for a list that is not in the order of time or has a line without one.
local order = setmetatable({}, { __mode = "k" }) -- [list] = { mark, fine, at }
local function lineAt(line) return tonumber((tostring(line):match("^(%d+),"))) end
local function firstSince(list, since)
	local o = order[list]
	if not o then o = { mark = {} } order[list] = o end
	local from, gone = readFrom(o.mark, list)
	if not gone then o.fine, o.at = true, 0 end
	for i = from, #list do
		if not o.fine then break end
		local at = lineAt(list[i])
		if at and at >= o.at then o.at = at else o.fine = false end
	end
	if not o.fine then return 1 end
	local lo, hi = 1, #list + 1
	while lo < hi do
		local mid = math.floor((lo + hi) / 2)
		if lineAt(list[mid]) >= since then hi = mid else lo = mid + 1 end
	end
	return lo
end

-- each ride line: at, copper, name, dest, how, price (price 0 when an old line has none), and what DR.MoreGold knows of it.
-- When `reset` and `resetKey` are passed, lines predating the earnings reset report copper = 0.
local function eachRide(list, since, fn, reset, resetKey, from)
	local goOn = DR.MoreGold()[list] or {}
	for idx = from or since > 0 and firstSince(list, since) or 1, #list do
		local at, copper, rest = tostring(list[idx]):match("^(%d+),(%d+),(.*)$")
		at = tonumber(at)
		if at and at >= since then
			local parts = {}
			for f in (rest .. ","):gmatch("([^,]*),") do parts[#parts + 1] = f end
			local c = tonumber(copper) or 0
			local more = goOn[idx]
			if more then c = c - more.cover end
			if resetKey and isBeforeEarningsReset(reset, resetKey, idx, at) then c = 0 end
			fn(at, c, parts, more, idx)
		end
	end
end

local function tipOf(copper, parts, more)
	if more then return math.min(copper, more.tip) end
	if parts[3] == "g" or parts[5] == "h" then return copper end -- (2.8.2) a guild ride on the house, (3.0.0) any ride on it: gold is a tip
	local price = tonumber(parts[4] or "")
	if not price or price <= 0 then return 0 end
	return math.max(0, copper - price)
end

-- Totals since `since` (epoch seconds). scope "me" (default): this account's payments;
-- "crew": the crew's payments too (team lines).
function DR.LogTotals(since, scope)
	local l = log()
	local t = { copper = 0, tips = 0, rides = 0, asks = 0, match = 0, open = 0, wreq = 0, wdec = 0, rivals = 0 }
	if not l then return t end
	since = tonumber(since) or 0
	eachRide(l.rides, since, function(_, copper, parts, more)
		t.copper, t.rides = t.copper + copper, t.rides + (more and 0 or 1)
		t.tips = t.tips + tipOf(copper, parts, more)
	end, l.earningsReset, "ridesN")
	if scope == "crew" then
		eachRide(l.team, since, function(_, copper, _, more)
			t.copper, t.rides = t.copper + copper, t.rides + (more and 0 or 1)
		end, l.earningsReset, "teamN")
	end
	for i = firstSince(l.asks, since), #l.asks do
		local at, want = tostring(l.asks[i]):match("^(%d+),(%a+),")
		if at and tonumber(at) >= since then
			t.asks = t.asks + 1
			if want == "match" then t.match = t.match + 1 end
		end
	end
	local from = hourKey(since)
	for _, k in ipairs({ "open", "wreq", "wdec" }) do
		for hk, m in pairs(l[k]) do
			if tostring(hk) >= from then t[k] = t[k] + (tonumber(m) or 0) end
		end
	end
	for hk, m in pairs(l.rivals) do
		if tostring(hk) >= from then t.rivals = math.max(t.rivals, tonumber(m) or 0) end
	end
	return t
end

-- (3.0.0) What the log knows of this account's driving so far: { rides (paid ones, the crew's too), days (with a paid ride), first (the
-- first of them, "2026-11-20", or nil) }. Days are UTC. The log holds the last 10,000 rides.
function DR.DrivenSoFar()
	local out, l, seen, first = { rides = 0, days = 0 }, log(), {}, nil
	if not l then return out end
	local goOn = DR.MoreGold()
	for _, list in ipairs({ l.rides, l.team }) do
		for i, line in ipairs(list) do
			local at = tonumber((tostring(line):match("^(%d+),")))
			if at then
				local day = math.floor(at / 86400)
				if not seen[day] then seen[day], out.days = true, out.days + 1 end
				if not first or at < first then first = at end
				if not goOn[list][i] then out.rides = out.rides + 1 end
			end
		end
	end
	local s = stats()
	out.rides = math.max(out.rides, s and tonumber(s.rides) or 0)
	out.first = first and date("!%Y-%m-%d", first) or nil
	return out
end

-- the hour (0..23) and the weekday (0 = Sunday) of a time, read from its hour key: the weekday of a calendar date is
-- worked out (Sakamoto's rule, the Gregorian calendar), not asked of the client
local MONTH_SHIFT = { 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 }
local function hourOf(at) return tonumber(hourKey(at):sub(9, 10)) end
local function wdayOf(at)
	local k = hourKey(at)
	local y, m, d = tonumber(k:sub(1, 4)), tonumber(k:sub(5, 6)), tonumber(k:sub(7, 8))
	if not (y and m and d and MONTH_SHIFT[m]) then return tonumber(date("%w", at)) end
	if m < 3 then y = y - 1 end
	return (y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) + MONTH_SHIFT[m] + d) % 7
end

-- By hour of day (0..23, local) over the period: gold, rides, open minutes, asks.
function DR.Hours(days, scope)
	local out = {}
	for h = 0, 23 do out[h] = { copper = 0, rides = 0, open = 0, asks = 0 } end
	local l = log()
	if not l then return out end
	local since = sinceOf(days)
	local function ride(at, copper, _, more)
		local b = out[hourOf(at)]
		b.copper, b.rides = b.copper + copper, b.rides + (more and 0 or 1)
	end
	eachRide(l.rides, since, ride, l.earningsReset, "ridesN")
	if scope == "crew" then eachRide(l.team, since, ride, l.earningsReset, "teamN") end
	for i = firstSince(l.asks, since), #l.asks do
		local at = lineAt(l.asks[i])
		if at and at >= since then
			local b = out[hourOf(at)]
			b.asks = b.asks + 1
		end
	end
	local from = hourKey(since)
	for hk, m in pairs(l.open) do
		hk = tostring(hk)
		if hk >= from then
			local h = tonumber(hk:sub(9, 10))
			if out[h] then out[h].open = out[h].open + (tonumber(m) or 0) end
		end
	end
	return out
end

-- weekday+hour slots over the period: { [wday*24+hour] = { wday, hour, copper, rides, open, asks } }
local function slots(days, scope)
	local l = log()
	local out = {}
	if not l then return out end
	local since = sinceOf(days)
	local function slot(wday, hour)
		local i = wday * 24 + hour
		local s = out[i]
		if not s then
			s = { wday = wday, hour = hour, copper = 0, rides = 0, open = 0, asks = 0, closedAsks = 0 }
			out[i] = s
		end
		return s
	end
	local function ride(at, copper, _, more)
		local s = slot(wdayOf(at), hourOf(at))
		s.copper, s.rides = s.copper + copper, s.rides + (more and 0 or 1)
	end
	eachRide(l.rides, since, ride, l.earningsReset, "ridesN")
	if scope == "crew" then eachRide(l.team, since, ride, l.earningsReset, "teamN") end
	for i = firstSince(l.asks, since), #l.asks do
		local at = lineAt(l.asks[i])
		if at and at >= since then
			local s = slot(wdayOf(at), hourOf(at))
			s.asks = s.asks + 1
			if (tonumber(l.open[hourKey(at)]) or 0) <= 0 then s.closedAsks = s.closedAsks + 1 end -- nobody open that hour
		end
	end
	local from = hourKey(since)
	for hk, m in pairs(l.open) do
		local at = tostring(hk) >= from and keyTime(hk)
		if at then
			local s = slot(wdayOf(at), hourOf(at))
			s.open = s.open + (tonumber(m) or 0)
		end
	end
	return out
end

local ENOUGH = 30 -- open minutes a slot needs before its rate means anything
local BUSY_SOON_DAYS = 28
local BUSY_SOON_MIN_DAYS = 3
local BUSY_SOON_MIN_RATE = 2
local BUSY_SOON_RATIO = 1.5

local function isWeekend(wday) return wday == 0 or wday == 6 end

-- (2.6.3, 263-D11) Minutes until the coming hour when the driver's own log shows it gets busy:
-- same coming hour and weekday/weekend in the last 28 days with >=3 days of >=30 min watched,
-- >=2 asks or requests per watched hour, and >=1.5x the current hour's rate. Returns nil otherwise.
function DR.BusySoon()
	local l = log()
	if not l then return nil end
	local t = now()
	local curH, curW = hourOf(t), wdayOf(t)
	local curM = tonumber(date("%M", t)) or 0
	local tNext = t + 3600
	local nextH, nextW = hourOf(tNext), wdayOf(tNext)
	local curWk, nextWk = isWeekend(curW), isWeekend(nextW)
	local since = t - BUSY_SOON_DAYS * 86400
	local from = hourKey(since)

	local asksByHk = {}
	for _, line in ipairs(l.asks or {}) do
		local at = tonumber(tostring(line):match("^(%d+),"))
		if at and at >= since then
			local hk = hourKey(at)
			asksByHk[hk] = (asksByHk[hk] or 0) + 1
		end
	end

	local seenKeys = {}
	for hk in pairs(l.seen or {}) do
		hk = tostring(hk)
		if hk >= from then seenKeys[hk] = true end
	end
	for hk in pairs(l.open or {}) do
		hk = tostring(hk)
		if hk >= from then seenKeys[hk] = true end
	end

	local nextDays, nextMin, nextEvents = 0, 0, 0
	local curMin, curEvents = 0, 0
	for hk in pairs(seenKeys) do
		local at = keyTime(hk)
		if at and at >= since then
			local h, w = hourOf(at), wdayOf(at)
			local wk = isWeekend(w)
			local watched = math.max(tonumber(l.seen and l.seen[hk]) or 0, tonumber(l.open and l.open[hk]) or 0)
			local ev = (asksByHk[hk] or 0) + (tonumber(l.wreq and l.wreq[hk]) or 0)
			if h == nextH and wk == nextWk and watched >= ENOUGH then
				nextDays = nextDays + 1
				nextMin = nextMin + watched
				nextEvents = nextEvents + ev
			end
			if h == curH and wk == curWk and watched > 0 then
				curMin = curMin + watched
				curEvents = curEvents + ev
			end
		end
	end

	if nextDays < BUSY_SOON_MIN_DAYS or nextMin <= 0 then return nil end
	local nextRate = nextEvents / (nextMin / 60)
	if nextRate < BUSY_SOON_MIN_RATE then return nil end
	local curRate = curMin > 0 and (curEvents / (curMin / 60)) or 0
	if nextRate + 1e-9 < BUSY_SOON_RATIO * curRate then return nil end
	local mins = 60 - curM
	if mins < 1 then mins = 1 elseif mins > 60 then mins = 60 end
	return mins
end

local function serverNow()
	local fn = rawget(_G, "GetServerTime")
	if type(fn) == "function" then
		local ok, t = pcall(fn)
		if ok and type(t) == "number" then return t end
	end
	return now()
end

local function serverDayNum(sec)
	return math.floor((tonumber(sec) or serverNow()) / 86400)
end

-- (2.6.3, 263-D12) Current server day index (server epoch day), or the day of `sec`.
function DR.ServerDay(sec)
	return serverDayNum(sec)
end

-- (2.6.3, 263-D12) Consecutive server days with at least one paid fare (copper > 0).
-- Returns streakDays, hasToday (true when today has a paid fare; false when the streak
-- ended yesterday and one fare today keeps it; 0, false when yesterday was missed).
-- (3.0.2) The days with a paid fare are kept, and only the log's new lines are looked at: this is asked at every line of the log.
local paid = { rides = {}, team = {} }
function DR.Streak(atSec)
	local l = log()
	if not l then return 0, false end
	local today = serverDayNum(atSec)
	DR.MoreGold() -- (first: it may give an older line another answer)
	local fromR, goneR = readFrom(paid.rides, l.rides)
	local fromT, goneT = readFrom(paid.team, l.team)
	if goneR ~= 0 or goneT ~= 0 or paid.redone ~= more.redone then paid.days, paid.redone, fromR, fromT = {}, more.redone, 1, 1 end
	if fromR <= #l.rides or fromT <= #l.team then
		local function mark(at, copper) if copper > 0 then paid.days[serverDayNum(at)] = true end end
		eachRide(l.rides, 0, mark, nil, nil, fromR)
		eachRide(l.team, 0, mark, nil, nil, fromT)
	end
	local hasToday = paid.days[today] == true
	local d, n = hasToday and today or today - 1, 0
	while paid.days[d] do n, d = n + 1, d - 1 end
	return n, hasToday
end

-- (2.6.3, 263-D12) Paid rides logged on the current server day (this account and crew).
local tonightCache
function DR.TonightRides(atSec)
	local l = log()
	if not l then return 0 end
	local today = serverDayNum(atSec)
	local nr, nt = #l.rides, #l.team
	local lr, lt = l.rides[nr], l.team[nt]
	local c = tonightCache
	if c and c.l == l and c.today == today and c.nr == nr and c.nt == nt and c.lr == lr and c.lt == lt and c.edits == ridesEdits and c.cut == DR.RidesCut() then
		return c.n
	end
	local n = 0
	local since = today * 86400
	local function count(at, copper, _, more)
		if copper > 0 and not (more and more.gold) and serverDayNum(at) == today then n = n + 1 end
	end
	eachRide(l.rides, since, count)
	eachRide(l.team, since, count)
	tonightCache = { l = l, today = today, nr = nr, nt = nt, lr = lr, lt = lt, edits = ridesEdits, cut = DR.RidesCut(), n = n }
	return n
end

-- (2.6.4, 06b) All-time and current-shift paid rides from this account's own log (account-wide, like trips).
-- (3.0.2: the total is kept and only new lines are added to it; the shift's are read from its start on)
local helped = { mark = {} }
function DR.RidersHelped()
	local l = log()
	if not l then return 0, 0 end
	local sh = l.shift
	local openShift = type(sh) == "table" and tonumber(sh.start) and not sh.stop
	local shiftStart = openShift and tonumber(sh.start) or nil
	local goOn = DR.MoreGold()[l.rides]
	local function countFrom(from, since)
		local n = 0
		for i = from, #l.rides do
			local at, copper = tostring(l.rides[i]):match("^(%d+),(%d+),")
			if (tonumber(copper) or 0) > 0 and not (goOn[i] and goOn[i].gold) and (not since or tonumber(at) >= since) then n = n + 1 end
		end
		return n
	end
	local from, gone = readFrom(helped.mark, l.rides)
	if gone ~= 0 or helped.redone ~= more.redone then helped.total, helped.redone, helped.tonight, from = 0, more.redone, nil, 1 end
	if from <= #l.rides or helped.start ~= shiftStart then helped.tonight = nil end
	helped.total = helped.total + countFrom(from)
	if not helped.tonight then helped.start, helped.tonight = shiftStart, shiftStart and countFrom(firstSince(l.rides, shiftStart), shiftStart) or 0 end
	return helped.total, helped.tonight
end

-- (2.6.3, 263-D12) True when tonight's paid total strictly beats every earlier server day
-- in the log (requires at least one earlier paid day in the log).
function DR.IsBestNight(sum)
	local l = log()
	if not l then return false end
	local refSec = (type(sum) == "table" and tonumber(sum.stop)) or serverNow()
	local today = serverDayNum(refSec)
	local byDay = {}
	local function add(at, copper)
		if copper > 0 then
			local d = serverDayNum(at)
			if d <= today then byDay[d] = (byDay[d] or 0) + copper end
		end
	end
	eachRide(l.rides, 0, add, l.earningsReset, "ridesN")
	eachRide(l.team, 0, add, l.earningsReset, "teamN")
	local todayCopper = byDay[today] or 0
	if type(sum) == "table" then
		local sc = (tonumber(sum.copper) or 0) + (tonumber(sum.crewCopper) or 0)
		if sc > todayCopper then todayCopper = sc end
	end
	if todayCopper <= 0 then return false end
	local prevBest, hasPrev = 0, false
	for d, c in pairs(byDay) do
		if d ~= today and c > 0 then
			hasPrev = true
			if c > prevBest then prevBest = c end
		end
	end
	return hasPrev and todayCopper > prevBest
end

-- (2.6.3, 08c) All-time totals and best shift (highest-earning calendar day) from the log.
-- scope "me" (default): this account's rides; "crew": includes team lines.
-- Returns { copper, rides, bestCopper, bestAt } (bestCopper = 0, bestAt = nil when no paid rides).
function DR.EarningsRecords(scope)
	local l = log()
	local out = { copper = 0, rides = 0, bestCopper = 0, bestAt = nil }
	if not l then return out end
	local byDay = {}
	local function add(at, copper, _, more)
		out.copper = out.copper + copper
		out.rides = out.rides + (more and 0 or 1)
		if copper > 0 then
			local dk
			if type(date) == "function" then
				local ok, k = pcall(date, "%Y%m%d", at)
				if ok and type(k) == "string" then dk = k end
			end
			dk = dk or tostring(math.floor(at / 86400))
			local d = byDay[dk]
			if not d then
				d = { copper = 0, at = at }
				byDay[dk] = d
			end
			d.copper = d.copper + copper
			if at > d.at then d.at = at end
		end
	end
	eachRide(l.rides, 0, add, l.earningsReset, "ridesN")
	if scope == "crew" then eachRide(l.team, 0, add, l.earningsReset, "teamN") end
	for _, d in pairs(byDay) do
		if d.copper > out.bestCopper or (d.copper == out.bestCopper and out.bestAt and d.at > out.bestAt) then
			out.bestCopper = d.copper
			out.bestAt = d.at
		end
	end
	return out
end

-- The best weekday+hour slots by gold per open hour (at least 30 open minutes):
-- { { wday, hour, perHour, rides, open } }, best first.
function DR.BestHours(days, n)
	local list = {}
	for _, s in pairs(slots(days)) do
		if s.open >= ENOUGH then
			list[#list + 1] = { wday = s.wday, hour = s.hour, perHour = math.floor(s.copper / (s.open / 60) + 0.5), rides = s.rides, open = s.open }
		end
	end
	table.sort(list, function(a, b)
		if a.perHour ~= b.perHour then return a.perHour > b.perHour end
		if a.wday ~= b.wday then return a.wday < b.wday end
		return a.hour < b.hour
	end)
	local out = {}
	for i = 1, math.min(n or 3, #list) do out[i] = list[i] end
	return out
end

-- Slots where buyers asked while you were closed (asks in an hour with no open minutes) and
-- you were open under 30 minutes in all ("try these"): { { wday, hour, asks, open } }, most asks first.
function DR.TryHours(days, n)
	local list = {}
	for _, s in pairs(slots(days)) do
		if s.closedAsks > 0 and s.open < ENOUGH then
			list[#list + 1] = { wday = s.wday, hour = s.hour, asks = s.closedAsks, open = s.open, perHour = 0, rides = s.rides }
		end
	end
	table.sort(list, function(a, b)
		if a.asks ~= b.asks then return a.asks > b.asks end
		if a.wday ~= b.wday then return a.wday < b.wday end
		return a.hour < b.hour
	end)
	local out = {}
	for i = 1, math.min(n or 3, #list) do out[i] = list[i] end
	return out
end

DR.WDAYS = { [0] = "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }

-- The in-game heatmap (2.2, review #28): a 7 x 24 grid over the last `days` days (default 28,
-- at most the 120 the log keeps). grid[wday][hour] (wday 0 = Sunday as DR.WDAYS, hour 0..23,
-- local time) = { wday, hour, copper, rides, open (minutes), asks, perHour (copper per open
-- hour, nil under 30 open minutes) }. Also grid.max (the best perHour), grid.days, grid.copper.
-- scope "crew" adds the crew's payments (team lines).
function DR.Heatmap(days, scope)
	days = math.max(1, math.min(MAX_DAYS, math.floor(tonumber(days) or 28)))
	local grid = { days = days, max = 0, copper = 0, rides = 0 }
	for wd = 0, 6 do
		grid[wd] = {}
		for h = 0, 23 do grid[wd][h] = { wday = wd, hour = h, copper = 0, rides = 0, open = 0, asks = 0 } end
	end
	for _, sl in pairs(slots(days, scope)) do
		local cell = grid[sl.wday] and grid[sl.wday][sl.hour]
		if cell then
			cell.copper, cell.rides, cell.open, cell.asks = sl.copper, sl.rides, sl.open, sl.asks
			grid.copper, grid.rides = grid.copper + sl.copper, grid.rides + sl.rides
			if sl.open >= ENOUGH then
				cell.perHour = math.floor(sl.copper / (sl.open / 60) + 0.5)
				if cell.perHour > grid.max then grid.max = cell.perHour end
			end
		end
	end
	return grid
end

-- How many rides `name` took with this window before (2.2, review #19: the queue row's "3rd
-- ride with you"). Paid rides in the log (this window's and, with a crew, the crew's lines),
-- by key; two payments of one ride (a short trade, then the rest) are one ride. The ride going
-- on now is not counted: lines from after the rider joined this queue are left out.
-- (3.0.0) The times come from the customer book's index of the log (Drive.Book, DR.RideTimes), which reads the log again only when a line of
-- it changed: a buyer's ask, a rating and the minute's tick fire DRIVE_LOG too.
-- The time of a log line with what its seventh field says in the fraction (one number a line: the log has 12,500), and
-- whether such a line begins a ride. last: the time of the rider's line before it.
local MARK_AT = { ["1"] = 0.25, h = 0.5, ["0"] = 0.75 }
function DR.RideAt(at, mark) return at + (MARK_AT[mark] or 0) end
function DR.RideBegins(at, last)
	if not last then return true end
	local mark = at % 1
	if mark == 0 then return at - last > ONE_RIDE end
	return mark < 0.75
end

-- lines from this log time on belong to the ride going on now (nil: the rider is not in the queue)
local function rideCutoff(k)
	local c = DR.customers and DR.customers[k]
	if not c then return nil end
	return tonumber(c.since) or (now() - ONE_RIDE) -- (no stamp: restored after a /reload)
end

function DR.RideCount(name)
	local k = type(name) == "string" and W.Key(name)
	if not k then return 0 end
	local times = DR.RideTimes(k)
	if not times then return 0 end
	local before = rideCutoff(k)
	local n, last = 0, nil
	for _, at in ipairs(times) do
		if before and at >= before then break end
		if DR.RideBegins(at, last) then n = n + 1 end
		last = at
	end
	return n, last
end

-- The last `limit` (default 5) of those rides, newest first (#837: the tooltip on the queue row's ride count).
-- Grouped as DR.RideCount counts them. -> { total, rides = { { at, dest, paid, price, tip }, ... }, avgTip }.
-- price and tip are nil when no line of the ride says the fare (a crew mate's line, an old line); avgTip is
-- over the listed rides that have a tip, or nil when none says the fare. Reads this rider's lines (DR.RiderLines).
-- The answer is kept until the log changes (the tooltip asks on every hover):
-- DRIVE_LOG throws it away, and a log whose lists are other tables or another length is read again.
local recentKept, recentRides, recentTeam, recentRideN, recentTeamN = {}, nil, nil, 0, 0
W.Listen("DRIVE_LOG", function() recentKept = {} end)
-- (3.0.2) The lines were put in another order or some went from the middle (Drive.Core merges the old addon's log): nothing kept holds. The
-- ends of the lists do not always tell it: a doubled line that goes and an older one that comes leave length and last line as they were.
function DR.LogRewritten()
	ridesEdits, medalVer = ridesEdits + 1, medalVer + 1
	recentKept = {}
end

function DR.RecentRides(name, limit)
	local out = { total = 0, rides = {} }
	local k = type(name) == "string" and W.Key(name)
	local l = log()
	if not k or not l then return out end
	local before = rideCutoff(k)
	if recentRides ~= l.rides or recentTeam ~= l.team or recentRideN ~= #l.rides or recentTeamN ~= #l.team then
		recentKept = {}
		recentRides, recentTeam, recentRideN, recentTeamN = l.rides, l.team, #l.rides, #l.team
	end
	local r = type(l.earningsReset) == "table" and l.earningsReset or nil
	local rSig = r and (tostring(r.at or "") .. ":" .. tostring(r.ridesN or "") .. ":" .. tostring(r.teamN or "")) or ""
	-- (one answer for each rider: without a stamp `before` is another one every second)
	local keep = k .. "|" .. tostring(limit or 5) .. "|" .. rSig
	local had = recentKept[keep]
	if had and had.before == before then return had.out end
	local lines = {}
	local ridesAt, teamAt = DR.RiderLines(k)
	for _, list in ipairs({ l.rides, l.team }) do
		local mine = list == l.rides -- "name,dest,how,price"; a team line has no how or price
		local nKey = mine and "ridesN" or "teamN"
		for _, idx in ipairs(mine and ridesAt or teamAt) do
			local at, copper, rest = tostring(list[idx]):match("^(%d+),(%d+),(.*)$")
			local who = rest and rest:match("^([^,]*)")
			at = tonumber(at)
			if at and who ~= "" and W.Key(who) == k and not (before and at >= before) then
				local p = {}
				for f in (rest .. ","):gmatch("([^,]*),") do p[#p + 1] = f end
				local preReset = isBeforeEarningsReset(l.earningsReset, nKey, idx, at)
				lines[#lines + 1] = { at = at, key = DR.RideAt(at, p[5]), seq = #lines, copper = preReset and 0 or (tonumber(copper) or 0), dest = p[2] or "",
					how = (mine and not preReset) and p[3] or nil, price = (mine and not preReset) and tonumber(p[4] or "") or nil,
					house = mine and not preReset and (p[3] == "g" or p[5] == "h") }
			end
		end
	end
	table.sort(lines, function(a, b)
		if a.key ~= b.key then return a.key < b.key end -- (within one second: the line that begins the ride first)
		return a.seq < b.seq
	end)
	local all, ride = {}, nil
	for _, x in ipairs(lines) do
		if DR.RideBegins(x.key, ride and ride.last) then
			ride = { at = x.at, dest = "", paid = 0, hand = 0 }
			all[#all + 1] = ride
		end
		ride.last = x.at
		if ride.dest == "" then ride.dest = x.dest end
		if x.price and x.price > 0 then ride.price = math.max(ride.price or 0, x.price) end
		if x.house then ride.house = true end
		if ride.house then ride.price = 0 end -- (2.8.2) a guild ride, (3.0.0) a gift: the fare is 0, all gold a tip
		-- gold marked paid by hand, then traded, is the same gold (as the lifetime stats count it)
		if x.how == "m" then
			ride.hand, ride.paid = ride.hand + x.copper, ride.paid + x.copper
		else
			local cover = math.min(ride.hand, x.copper)
			ride.hand, ride.paid = ride.hand - cover, ride.paid + x.copper - cover
		end
	end
	out.total = #all
	local sum, known = 0, 0
	for i = #all, math.max(1, #all - (limit or 5) + 1), -1 do
		local r = all[i]
		local tip = r.price and math.max(0, r.paid - r.price) or nil
		if tip then sum, known = sum + tip, known + 1 end
		out.rides[#out.rides + 1] = { at = r.at, dest = r.dest, paid = r.paid, price = r.price, tip = tip }
	end
	if known > 0 then out.avgTip = math.floor(sum / known + 0.5) end
	recentKept[keep] = { before = before, out = out }
	return out
end

-- A rider's first sight in this window, in log time (RideCount leaves their ride out).
W.Listen("DRIVE_STATE", function(c, was)
	-- (not while logging in: a customer restored then keeps no stamp, so the /reload fallback applies)
	if type(c) == "table" and was == nil and not c.since and W.loggedIn then c.since = now() end
end)

-- The shift: from opening (selling) to closing. DR.ShiftSummary() (2.2, review #20: the
-- card when the driver closes) -> { start, stop, open (seconds), rides, copper, tips,
-- crewRides, crewCopper, bestHour (0..23 or nil), bestCopper }, or nil before any shift.
-- After closing it describes the shift that just ended; while open, the shift so far.
local function shiftDB()
	local l = log()
	if not l then return nil end
	if type(l.shift) ~= "table" then l.shift = {} end
	return l.shift
end

local function selling()
	local fn = DR.Selling or DR.IsOpen
	if not fn then return false end
	local ok, on = pcall(fn)
	return ok and on == true
end

local function pausedNow()
	local fn = DR.IsPaused
	if not fn then return false end
	local ok, p = pcall(fn)
	return ok and p == true
end

local function shiftCheck()
	local sh = shiftDB()
	if not sh or locked() then return end
	local on, t = selling(), now()
	if on and not (sh.start and not sh.stop) then
		sh.start, sh.stop, sh.seen = t, nil, t
		sh.pausedSecs, sh.pauseAt = 0, nil
	elseif on and t - (tonumber(sh.seen) or sh.start) > 120 then
		-- the game was shut while open and this is hours later: the old shift ended when it was
		-- last seen open; a fresh one starts now (the offline hours are not open time)
		sh.start, sh.stop, sh.seen = t, nil, t
		sh.pausedSecs, sh.pauseAt = 0, nil
	elseif on then
		sh.seen = t
		-- time spent paused inside the shift does not count as open
		if pausedNow() then
			sh.pauseAt = sh.pauseAt or t
		elseif sh.pauseAt then
			sh.pausedSecs = (tonumber(sh.pausedSecs) or 0) + math.max(0, t - sh.pauseAt)
			sh.pauseAt = nil
		end
	elseif sh.start and not sh.stop then
		-- closed: now, or when it was last seen open (the game was shut while open)
		local seen = tonumber(sh.seen) or sh.start
		sh.stop = (t - seen > 120) and seen or t
	end
end
DR.ShiftCheck = shiftCheck
W.Listen("SETTINGS", function(what)
	if what == nil or what == "drive" or what == "paused" then shiftCheck() end
end)

function DR.ShiftSummary()
	shiftCheck()
	local sh = shiftDB()
	local l = log()
	if not (sh and l and sh.start) then return nil end
	local start, stop = sh.start, sh.stop or now()
	local out = { start = start, stop = stop, open = 0, rides = 0, copper = 0, tips = 0,
		crewRides = 0, crewCopper = 0, bestCopper = 0 }
	local paused = tonumber(sh.pausedSecs) or 0
	if sh.pauseAt then paused = paused + math.max(0, stop - sh.pauseAt) end
	out.open = math.max(0, stop - start - paused)
	local byHour = {}
	-- (3.0.0) the last riders still pay after closing: that gold is this shift's, as in Fair split (Drive.Cut, LATE_GOLD)
	local last = sh.stop and stop + 900 or stop
	local function inShift(at) return at >= start and at <= last end
	eachRide(l.rides, start, function(at, copper, parts, more)
		if inShift(at) then
			out.rides, out.copper = out.rides + (more and 0 or 1), out.copper + copper
			out.tips = out.tips + tipOf(copper, parts, more)
			if copper > 0 then
				local h = hourOf(at)
				byHour[h] = (byHour[h] or 0) + copper
			end
		end
	end, l.earningsReset, "ridesN")
	eachRide(l.team, start, function(at, copper, _, more)
		if inShift(at) then
			out.crewRides, out.crewCopper = out.crewRides + (more and 0 or 1), out.crewCopper + copper
			if copper > 0 then
				local h = hourOf(at)
				byHour[h] = (byHour[h] or 0) + copper
			end
		end
	end, l.earningsReset, "teamN")
	for h, copper in pairs(byHour) do
		if copper > out.bestCopper or (copper == out.bestCopper and out.bestHour and h < out.bestHour) then
			out.bestHour, out.bestCopper = h, copper
		end
	end
	return out
end

-- /wuber drive log: this account's takings today and over seven days.
function DR.LogReport()
	for _, row in ipairs({ { "today", "today" }, { W.L["last 7 days"], 7 } }) do
		local s = DR.LogTotals(sinceOf(row[2]))
		local hours = s.open / 60
		-- no takings read 0c, never W.Money's "free"
		local function pay(c) return math.floor((tonumber(c) or 0) + 0.5) > 0 and W.Money(c) or "0c" end
		local rate = hours >= 0.1 and (" = " .. W.Lf("%s per open hour", pay(s.copper / hours))) or ""
		W.Print(W.Lf("%s, this window: %d rides, %s in %.1f open hours%s; %d riders seen (%d for %s).", row[1], s.rides,
			pay(s.copper), hours, rate, s.asks, s.match, destNow() ~= "" and destNow() or W.L["your place"]))
	end
	W.Print(W.L["The heatmap (gold per open hour, by weekday and hour) is in the Drive tab: Earnings."])
end

---------------------------------------------------------------------------
-- Login: prune, and a ticker in case the engine's own tick isn't running
---------------------------------------------------------------------------

-- An hourly map keeps its last MAX_DAYS days, and never more than MAX_HOURS keys.
local function prune(map)
	local oldest = hourKey(now() - MAX_DAYS * 86400)
	local keys = {}
	for k in pairs(map) do
		local hk = tostring(k)
		if hk < oldest or not hk:match("^%d%d%d%d%d%d%d%d%d%d$") then map[k] = nil else keys[#keys + 1] = hk end
	end
	if #keys <= MAX_HOURS then return end
	table.sort(keys)
	for i = 1, #keys - MAX_HOURS do map[keys[i]] = nil end
end

local function serverTzOffset()
	local fn = rawget(_G, "GetGameTime")
	if type(fn) ~= "function" or type(date) ~= "function" then return 0 end
	local ok, sh, sm = pcall(fn)
	sh, sm = tonumber(sh), tonumber(sm)
	if not (ok and sh and sm) then return 0 end
	local t = now()
	local lh, lm = tonumber(date("%H", t)), tonumber(date("%M", t))
	if not (lh and lm) then return 0 end
	local diff = ((sh * 60 + sm) - (lh * 60 + lm)) % 1440
	if diff > 720 then diff = diff - 1440 end
	return diff * 60
end

local function openCount(open)
	if type(open) ~= "table" then return 0 end
	local n = 0
	for _, v in pairs(open) do if (tonumber(v) or 0) > 0 then n = n + 1 end end
	return n
end

-- (2.6.4, step 06a) Driver medal stats read from the account's own log (nothing sent).
local function noFacts()
	return { paidRides = 0, hasShift = false, maxShift = 0, hasTip = false, fiveStars = false,
		riders = 0, nightShift = false, farPost = false, places = 0, rushHour = false }
end
local function gaveFive(ratings)
	for _, line in ipairs(ratings) do
		local s = type(line) == "string" and tonumber(line:match("^[^,]+,([^,]+),"))
		if s and s >= 5 then return true end
	end
	return false
end
-- (3.0.2) What the log's rides say is kept (facts), and only new lines are read: this is asked at every payment.
local facts = { mark = {} }
local function medalStats()
	local l = log()
	if not l then return noFacts() end
	local rides = type(l.rides) == "table" and l.rides or {}
	local ratings = type(l.ratings) == "table" and l.ratings or {}
	local sh = type(l.shift) == "table" and l.shift or nil
	local shStart = sh and tonumber(sh.start) or nil
	local shStop = shStart and tonumber(sh.stop) or nil
	local offset = serverTzOffset()
	local ridesN, lastRide = #rides, rides[#rides]
	local ratingsN, lastRating = #ratings, ratings[#ratings]
	local c = medalCache
	if c and c.l == l and c.ver == medalVer and c.ridesN == ridesN and c.lastRide == lastRide
		and c.ratingsN == ratingsN and c.lastRating == lastRating
		and c.sh == sh and c.shStart == shStart and c.shStop == shStop and c.offset == offset
		and (c.out.hasShift or c.openN == openCount(l.open)) then
		return c.out
	end
	local goOn = DR.MoreGold()[rides]
	local s, cut = chained("rides", rides)
	local from, gone = readFrom(facts.mark, rides)
	if gone ~= 0 or facts.redone ~= more.redone or facts.offset ~= offset then
		facts.redone, facts.offset, from = more.redone, offset, 1
		facts.out, facts.places, facts.hours, facts.times = noFacts(), {}, {}, {}
	end
	local out, places, times = facts.out, facts.places, facts.times
	-- whether an older line of the same rider is a paid ride too
	local function rodeBefore(idx)
		local id = s.prev[cut + idx]
		while id and id > cut do
			local x = goOn[id - cut]
			local copper = tonumber((tostring(rides[id - cut]):match("^%d+,(%d+),"))) or 0
			if not (x and x.gold) and copper - (x and x.cover or 0) > 0 then return true end
			id = s.prev[id]
		end
		return false
	end
	eachRide(rides, 0, function(at, copper, parts, more, idx)
		if copper <= 0 then return end
		if not out.hasTip and tipOf(copper, parts, more) > 0 then out.hasTip = true end
		if more and more.gold then return end -- (its ride is counted)
		out.paidRides = out.paidRides + 1
		if not out.rushHour then times[#times + 1] = at end
		local rname = parts[1]
		if rname and rname ~= "" and W.Key(rname) and not rodeBefore(idx) then out.riders = out.riders + 1 end
		local place = parts[2]
		if place and place ~= "" and not places[place] then
			places[place] = true
			if not out.farPost and W.PlaceFamily then
				local fam = W.PlaceFamily(place)
				if fam ~= nil and fam ~= "city" then out.farPost = true end
			end
			local pk = W.PlaceKey and W.PlaceKey(place)
			if pk and pk ~= "" and not places["key:" .. pk] then
				places["key:" .. pk] = true
				out.places = out.places + 1
			end
		end
		if type(date) == "function" then
			if not out.nightShift then
				local h = hourOf(at + offset)
				if h and h >= 0 and h < 5 then out.nightShift = true end
			end
			facts.hours[hourKey(at)] = true
		end
	end, nil, nil, from)
	if not out.rushHour and #times >= 3 then
		table.sort(times)
		for i = 1, #times - 2 do
			if times[i + 2] - times[i] <= 1200 then out.rushHour, facts.times = true, {} break end
		end
	end
	local all = out
	out = {}
	for k, v in pairs(all) do out[k] = v end
	-- the shift, and the hours the driver was open, are another answer every time
	if shStart then
		local shEnd = shStop or now()
		eachRide(rides, shStart, function(at, copper, _, more)
			if copper > 0 and at <= shEnd and not (more and more.gold) then out.maxShift = out.maxShift + 1 end
		end)
	end
	out.hasShift = out.maxShift >= 1
	if not out.hasShift and type(l.open) == "table" then
		for hk in pairs(facts.hours) do
			if (tonumber(l.open[hk]) or 0) > 0 then out.hasShift = true break end
		end
	end
	out.fiveStars = gaveFive(ratings)
	medalCache = {
		l = l, ver = medalVer, ridesN = ridesN, lastRide = lastRide,
		ratingsN = ratingsN, lastRating = lastRating,
		sh = sh, shStart = shStart, shStop = shStop, offset = offset,
		openN = out.hasShift and -1 or openCount(l.open), out = out,
	}
	return out
end

-- (2.9.0) the medal facts, with GLOW UP's highest tier ever (glowTop, 0..4: W.Char().glow.top, kept by Drive.Glow)
-- read fresh on every call (the facts above are cached; the tier is not in the log)
-- (3.0.0) noRides: without what stands in the rides themselves, up to 10,000 lines read at every payment, once no medal needs them any more
function DR.MedalStats(noRides)
	local out
	if noRides then
		out = noFacts()
		out.fiveStars = gaveFive(DR.Log().ratings)
	else
		out = medalStats()
	end
	local okC, c = pcall(W.Char)
	local g = okC and type(c) == "table" and c.glow or nil
	out.glowTop = type(g) == "table" and math.max(0, math.floor(tonumber(g.top) or 0)) or 0
	local l = log()
	out.wuberHour = type(l) == "table" and l.wuberHour == true or false
	return out
end

-- What login does to the log (also for tests): old hours and lines over the caps go.
function DR.LogPrune()
	local l = log()
	if not l then return end
	for _, k in ipairs(MAPS) do prune(l[k]) end
	for _, k in ipairs(LISTS) do trim(l[k], MAX_LINES[k], (k == "rides" or k == "team") and (k .. "N") or nil) end
	pruneThanks(l.thanks)
end

W.OnLogin(function()
	DR.LogPrune()
	W.Every(5, DR.LogTick)
	W.After(1, function()
		local db = W.db
		if type(db) == "table" and db.driveMedalsFor ~= "2.6.4" then
			db.driveMedalsFor = "2.6.4"
			if W.CheckMilestones then W.Safe("milestones", W.CheckMilestones, true) end
		end
	end)
end)
