-- Module: Drive.Rank
-- Purpose: a driver's rank count from VERIFIED summons (W.Char().rank = { n, seen, good, removed }): the rider's own Wuber reports
--   the arrival (kind L, Net.Rides), and it counts only for an app ride this Wuber ran with a summon, never for crew,
--   once per rider per day. (2.9.6) A saved count changed by hand is put back (settle).
--   Nothing here is shown or sent: the beacon (Drive.Net) carries the count, UI draws it.
--   And the driver's news: a new title, the first fare, the Pioneer Driver claim. Noted and remembered here, once each
--   per character; the cards (UI.Moments) show it and say when it was seen, taken away unseen, or told to the guild.
-- API: DR.RankCount, DR.RankInfo, DR.TitleNews, DR.FirstFareNews, DR.ClaimNews, DR.ClaimDue, DR.ClaimText, DR.ClaimMade, DR.NewsSeen, DR.NewsUnseen, DR.NewsToShare,
--   DR.NewsShared
-- Internals: heard, seal, CLAIM_AT, CLAIM_AGAIN, lastTitle, act
-- Uses: (none)
-- Later: Net.Counts (clock, mostEver), Drive.Log (DR.DrivenSoFar; notes the first fare, before it counts the ride and its medal), Drive.Core (DR.IsCrewKey), Drive.Queue (DR.NeverRider, DR.customers), Core.Stats (W.RankOf, W.DayInfo) (all through the W / DR tables at run time)
-- Events: listens login, Listen DRIVE_RANK; fires DRIVE_RANK, DRIVE_NEWS (kind: "title" | "firstFare" (Drive.Log) | "claim": noted and ready
--   to be shown)
-- Standalone: no
-- Test: tests/v24/rem_rank_test.lua, tests/drive/rank_seal_296_test.lua
-- From: new in 2.4
--
local _, W = ...
local Mod = W.Module("Drive.Rank", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local str, num = W.Str, W.Num

-- (2.9.6) rank.good = { n, at, used, seal }: the count after the last landing, the server's time, and a small hash over them.
-- A saved count that is another one (an older version counted on, an older file was restored, a file was damaged) is judged in
-- settle: what an honest driver can have stays, anything else goes back to the last good count.
-- rank.removed: the highest count taken away, never sent or shown, kept so that a mistake can be put right by hand.
local MAX_IDS = 100
local SPARE = { day = 60, most = 300, times = 2 }
local countedIds, countedOrder = {}, {}

local function callDR(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, v)
		return nil
	end
	return v
end

local function readRank()
	local ch = W.Char()
	return type(ch) == "table" and type(ch.rank) == "table" and ch.rank or nil
end

local function ensureRank()
	local ch = W.Char()
	if type(ch.rank) ~= "table" then ch.rank = { n = 0, seen = {} } end
	if type(ch.rank.seen) ~= "table" then ch.rank.seen = {} end
	return ch.rank
end

local function whole(v)
	v = num(v)
	return (v and v >= 0 and v < 1e10) and math.floor(v) or nil -- (nil for nan and inf)
end

local function seal(n, at, used)
	local h = 5381
	local s = string.format("wuber-count:1:%.0f:%.0f:%.0f", n, at, used)
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
	return string.format("%.0f", h)
end
Mod.seal = seal

local fit = {} -- the last row found in order (read often: compared, not hashed again)

local function noteFit(r, g)
	fit.r, fit.n, fit.at, fit.used, fit.seal = r, g.n, g.at, g.used, g.seal
end

local function keep(r, n, at, used)
	r.n = n
	r.good = { n = n, at = at, used = used, seal = seal(n, at, used) }
	noteFit(r, r.good)
end

-- the server's time (nil: none yet, or one that cannot be right), and Net.Counts
local function clock()
	local C = W.modules["Net.Counts"] and W.Mod("Net.Counts")
	return C and C.clock(), C
end

-- the row's sealed count, its time and the times spare was used; nil without a fitting seal
local function sealed(r)
	local g = type(r.good) == "table" and r.good or nil
	if not g then return nil end
	if r == fit.r and g.n == fit.n and g.at == fit.at and g.used == fit.used and g.seal == fit.seal then return g.n, g.at, g.used end
	local n, at, used = whole(g.n), whole(g.at), whole(g.used)
	if not (n and at and used and g.seal == seal(n, at, used)) then return nil end
	noteFit(r, g)
	return n, at, used
end

-- the count of this saved row; one changed by hand is put back
local function settle(r)
	local gn, at, used = sealed(r)
	local n = whole(r.n)
	local t, C = clock()
	if gn and t and gn > C.mostEver(t) then gn, at, used = nil, nil, nil end -- (nobody can have it: as if without a seal)
	if gn and n == gn then return n end
	if gn and (not n or n < gn) then
		r.n = gn
		return gn
	end
	n = n or 0
	if not t then return n end
	local most
	if gn then
		-- (a seal from the future: the server's clock was wrong once, the days are not known)
		local spare = at > t + C.BACK and SPARE.most or math.min(SPARE.most, math.max(0, math.floor((t - at) / 86400)) * SPARE.day)
		most = used < SPARE.times and gn + spare or gn
	else
		most = C.mostEver(t)
	end
	if n > most then
		r.removed = math.max(whole(r.removed) or 0, n)
		n = gn and most or 0
	end
	keep(r, n, t, (used or 0) + (gn and n > gn and 1 or 0))
	return n
end

-- the day by the server's time (3.0.0), or by this PC's while the game has none
local function todayDay()
	local stamp = clock()
	if not stamp and type(time) == "function" then
		local ok, v = pcall(time)
		if ok and type(v) == "number" then stamp = v end
	end
	stamp = stamp or 0
	if type(W.DayInfo) ~= "function" then return math.floor(stamp / 86400) end
	local ok, day = pcall(W.DayInfo, stamp)
	return ok and num(day) or math.floor(stamp / 86400)
end

local function rememberId(id)
	if countedIds[id] then return end
	countedIds[id] = true
	countedOrder[#countedOrder + 1] = id
	if #countedOrder > MAX_IDS then
		countedIds[table.remove(countedOrder, 1)] = nil
	end
end

-- Verified summon count for this character (0 when none).
function DR.RankCount()
	local r = readRank()
	if not r then return 0 end
	local ok, n = pcall(settle, r)
	return ok and n or whole(r.n) or 0
end

-- Rank summary for this character: { n, rung, title, nextAt, toNext }.
function DR.RankInfo()
	local n = DR.RankCount()
	local rung, title, nextAt = W.RankOf(n)
	return {
		n = n,
		rung = rung,
		title = title,
		nextAt = nextAt,
		toNext = nextAt and math.max(0, nextAt - n) or nil,
	}
end

-- Arrival report (kind L, 1 field: rideId) from a rider's own Wuber.
-- Counts only when all five rules hold: app ride (c.wuberRide == id), row present with a summon
-- started (c.tries >= 1) and not walked (not c.walked), real sender matches row's rider, not crew
-- or never-rider, and at most once per rider per day (and once per ride id per session).
function Mod.heard(addr, name, key, fields)
	key = W.Key(str(key))
	if not key or key == "" or key == W.myKey then return false end
	if type(fields) ~= "table" then return false end
	local id = str(fields[1])
	if not id or id == "" or #id > 24 then return false end
	if countedIds[id] then return false end
	local list = DR.customers
	local c = type(list) == "table" and list[key] or nil
	if type(c) ~= "table" then return false end
	if c.key and W.Key(c.key) ~= key then return false end
	if not c.wuberRide or c.wuberRide ~= id then return false end
	if (num(c.tries) or 0) < 1 then return false end
	if c.walked == true then return false end
	if c.crewRide then return false end
	if callDR("IsCrewKey", key) then return false end
	if callDR("NeverRider", key) then return false end
	local today = todayDay()
	if not today then return false end
	local r = ensureRank()
	for k, d in pairs(r.seen) do -- (tomorrow: the PC's time zone was changed; later than that is no day they were seen)
		if type(d) ~= "number" or d < today or d > today + 1 then r.seen[k] = nil end
	end
	if r.seen[key] then return false end
	local oldN = DR.RankCount()
	local oldRung = W.RankOf(oldN)
	local newN = oldN + 1
	r.n = newN
	local gn, at, used = sealed(r)
	at = clock() or (gn == oldN and at) -- (no server clock: under the time of the last seal, when the count before was in order)
	if at then keep(r, newN, at, gn and used or 0) end
	r.seen[key] = today
	rememberId(id)
	local rung, title = W.RankOf(newN)
	local rungChanged = oldRung ~= nil and rung ~= nil and rung > oldRung
	W.Fire("DRIVE_RANK", newN, rung, title, rungChanged)
	return true
end

W.OnLogin(function() DR.RankCount() end)

---------------------------------------------------------------------------
-- The driver's news
---------------------------------------------------------------------------

local CLAIM_AT = 420 -- confirmed summons for a Pioneer Driver place
local CLAIM_AGAIN = 14 * 86400 -- a claim that was made, but whose name is on no list after this long, may be made again
local lastTitle      -- the last new title of this session: { n, rung, title }

-- DR.TitleNews() -> the new title not shown yet: { kind = "title", rung, n, title (an English id of W.RANKS, or nil) }, or nil
function DR.TitleNews()
	local r = readRank()
	local rung = r and num(r.cardRung)
	if not rung or rung < 2 then return nil end
	rung = math.floor(rung)
	if (num(r.cardSeen) or 0) >= rung then return nil end
	local row = type(W.RANKS) == "table" and type(W.RANKS[rung]) == "table" and W.RANKS[rung] or nil
	local n, title = num(r.n), nil
	if lastTitle and lastTitle.rung == rung then
		if not n or n < lastTitle.n then n = lastTitle.n end
		title = lastTitle.title
	end
	title = title or row and str(row.title) or nil
	if not title and n then
		local _, t = W.RankOf(n)
		title = str(t)
	end
	if not n or n < 0 then n = row and num(row.at) or 0 end
	return { kind = "title", rung = rung, n = math.floor(n), title = title }
end

-- DR.FirstFareNews() -> this character's first fare, not shown yet and not for a driver who has a title:
-- { kind = "firstFare", copper, who (nil: not known), n, rung, title, nextAt, nextTitle }, or nil
function DR.FirstFareNews()
	local ch = W.Char()
	local ff = type(ch) == "table" and type(ch.firstFare) == "table" and ch.firstFare or nil
	if not ff or ch.firstFareSeen then return nil end
	local info = DR.RankInfo()
	local rung = num(info.rung) or 1
	if rung >= 2 then return nil end
	local up = type(W.RANKS) == "table" and type(W.RANKS[rung + 1]) == "table" and W.RANKS[rung + 1] or {}
	return { kind = "firstFare", copper = num(ff.copper) or 0, who = str(ff.who), n = info.n, rung = rung,
		title = str(info.title) or "Learner", nextAt = math.floor(num(info.nextAt) or num(up.at) or 10), nextTitle = str(up.title) or "Cabbie" }
end

local function today() return type(time) == "function" and num(time()) or 0 end

-- (3.0.0) DR.ClaimDue() -> the count while this driver has a Pioneer Driver place to claim, or nil: until the player says it is done
-- (DR.ClaimMade) or the name is on the list this version came with. Done but on no list two weeks later: due again, so a wrong click
-- never loses the place (who claims twice gets the same number).
function DR.ClaimDue()
	if (num(W.PIONEER_LEFT) or 0) <= 0 then return nil end
	local ch = W.Char()
	if type(ch) ~= "table" then return nil end
	local made = num(ch.pioneerClaimed)
	if made and today() - made < CLAIM_AGAIN then return nil end
	local n = DR.RankCount()
	if n < CLAIM_AT then return nil end
	local me = W.Me() or W.myKey
	if me and W.IsPioneer(me, "driver") == true then return nil end
	return n
end

-- DR.ClaimNews() -> { kind = "claim", n } while this driver can claim a Pioneer Driver place and was not told yet, or nil
function DR.ClaimNews()
	local n, ch = DR.ClaimDue(), W.Char()
	if not n or ch.pioneerClaimSeen then return nil end
	return { kind = "claim", n = n }
end

-- DR.ClaimText() -> what the player copies to the website, in plain words and always in English (the website reads it): who and where, the
-- count, and what the log holds of the driving behind it. "?": not known. Nothing is sent from here.
function DR.ClaimText()
	local so = callDR("DrivenSoFar") or {}
	return table.concat({
		"Wuber Pioneer claim 1",
		"Name: " .. W.Full(W.Me()),
		"Realm type: " .. (W.RulesetSure() or "?"),
		"Server: " .. (W.ServerId() or "?"),
		"Confirmed summons: " .. DR.RankCount(),
		"First driving day: " .. (so.first or "?"),
		"Days driven: " .. (so.days or 0),
		"Paid rides: " .. (so.rides or 0),
		"Wuber: " .. tostring(W.VERSION),
	}, "\n")
end

-- DR.ClaimMade() -> true, or false, "gone": the player says the claim is made
function DR.ClaimMade()
	local ch = W.Char()
	if type(ch) ~= "table" then return false, "gone" end
	ch.pioneerClaimed = today()
	return true
end

-- one act on a piece of news: fn[kind](news, char, rank) -> true, or nothing when there is nothing to change
local function act(fns, news)
	local ch = W.Char()
	local fn = type(news) == "table" and fns[news.kind] or nil
	if not fn or type(ch) ~= "table" then return false, "gone" end
	if fn(news, ch, readRank() or {}) then return true end
	return false, "gone"
end

-- DR.NewsSeen(news) -> true, or false, "gone": its card is on screen. Once each.
function DR.NewsSeen(news)
	return act({
		title = function(x, _, r) x.was, r.cardSeen = num(r.cardSeen), x.rung return true end,
		firstFare = function(_, ch) ch.firstFareSeen = true return true end,
		claim = function(_, ch) ch.pioneerClaimSeen = true return true end,
	}, news)
end

-- DR.NewsUnseen(news) -> true, or false, "gone": its card was taken away before it was read (a cinematic, a new title): it waits again
function DR.NewsUnseen(news)
	return act({
		title = function(x, _, r)
			if num(r.cardSeen) ~= x.rung then return end
			r.cardSeen = x.was
			return true
		end,
		firstFare = function(_, ch) ch.firstFareSeen = nil return true end,
		claim = function(_, ch) ch.pioneerClaimSeen = nil return true end,
	}, news)
end

-- DR.NewsToShare(news) -> true while the line about it for the guild was not posted: once for each title, once for the first fare
function DR.NewsToShare(news)
	local ch = W.Char()
	if type(news) ~= "table" or type(ch) ~= "table" then return false end
	if news.kind == "firstFare" then return (num(news.copper) or 0) > 0 and not ch.firstFareBrag end
	local r = readRank()
	return news.kind == "title" and (r and num(r.bragRung) or 0) < (num(news.rung) or 0)
end

-- DR.NewsShared(news) -> true, or false, "gone": the line was posted
function DR.NewsShared(news)
	return act({
		title = function(x) ensureRank().bragRung = x.rung return true end,
		firstFare = function(_, ch) ch.firstFareBrag = true return true end,
	}, news)
end

W.Listen("DRIVE_RANK", function(n, rung, title, rungChanged)
	n, rung = num(n), num(rung)
	if rungChanged == true and rung and rung >= 2 then
		rung = math.floor(rung)
		lastTitle = { n = n or 0, rung = rung, title = str(title) }
		local ch = W.Char()
		if type(ch) ~= "table" then return end
		if type(ch.rank) ~= "table" then ch.rank = { n = 0, seen = {} } end -- (2.9.6: the count is settle's to write)
		ch.rank.cardRung = rung
		W.Fire("DRIVE_NEWS", "title")
	elseif n and n >= CLAIM_AT and DR.ClaimNews() then
		W.Fire("DRIVE_NEWS", "claim")
	end
end)
