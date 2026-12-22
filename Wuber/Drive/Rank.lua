-- Module: Drive.Rank
-- Purpose: a driver's rank count from VERIFIED summons (W.Char().rank = { n, seen }): the rider's own Wuber reports
--   the arrival (kind L, Net.Rides), and it counts only for an app ride this Wuber ran with a summon, never for crew,
--   once per rider per day. Nothing here is shown or sent: the beacon (Drive.Net) carries the count, UI draws it.
--   And the driver's news: a new title, the first fare, the Pioneer Driver claim. Noted and remembered here, once each
--   per character; the cards (UI.Moments) show it and say when it was seen, taken away unseen, or told to the guild.
-- API: DR.RankCount, DR.RankInfo, DR.TitleNews, DR.FirstFareNews, DR.ClaimNews, DR.NewsSeen, DR.NewsUnseen, DR.NewsToShare,
--   DR.NewsShared
-- Internals: heard, CLAIM_AT, lastTitle, act
-- Uses: (none)
-- Later: Drive.Log (notes the first fare, before it counts the ride and its medal), Drive.Core (DR.IsCrewKey), Drive.Queue (DR.NeverRider, DR.customers), Core.Stats (W.RankOf, W.DayInfo) (all through the W / DR tables at run time)
-- Events: listens Listen DRIVE_RANK; fires DRIVE_RANK, DRIVE_NEWS (kind: "title" | "firstFare" (Drive.Log) | "claim": noted and ready
--   to be shown)
-- Standalone: no
-- Test: tests/v24/rem_rank_test.lua
-- From: new in 2.4
--
local _, W = ...
local Mod = W.Module("Drive.Rank", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local str, num = W.Str, W.Num

local MAX_IDS = 100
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
	local n = num(ch.rank.n)
	if not n or n < 0 then n = 0 else n = math.floor(n) end
	ch.rank.n = n
	return ch.rank
end

local function todayDay()
	local stamp = 0
	if type(time) == "function" then
		local ok, v = pcall(time)
		if ok and type(v) == "number" then stamp = v end
	end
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
	local n = r and num(r.n) or 0
	if not n or n < 0 then return 0 end
	return math.floor(n)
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
	if r.seen[key] == today then return false end
	local oldN = r.n
	local oldRung = W.RankOf(oldN)
	local newN = oldN + 1
	r.n = newN
	for k, d in pairs(r.seen) do
		if type(d) ~= "number" or d < today then r.seen[k] = nil end
	end
	r.seen[key] = today
	rememberId(id)
	local rung, title = W.RankOf(newN)
	local rungChanged = oldRung ~= nil and rung ~= nil and rung > oldRung
	W.Fire("DRIVE_RANK", newN, rung, title, rungChanged)
	return true
end

---------------------------------------------------------------------------
-- The driver's news
---------------------------------------------------------------------------

local CLAIM_AT = 420 -- confirmed summons for a Pioneer Driver place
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

-- DR.ClaimNews() -> { kind = "claim", n } while this driver can claim a Pioneer Driver place and was not told yet, or nil
function DR.ClaimNews()
	if (num(W.PIONEER_LEFT) or 0) <= 0 then return nil end
	local ch = W.Char()
	if type(ch) ~= "table" or ch.pioneerClaimSeen then return nil end
	local n = DR.RankCount()
	if n < CLAIM_AT then return nil end
	local me = W.Me() or W.myKey
	if me and W.IsPioneer(me, "driver") == true then return nil end
	return { kind = "claim", n = n }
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
		if type(ch.rank) ~= "table" then ch.rank = { n = n or 0, seen = {} } end
		ch.rank.cardRung = rung
		W.Fire("DRIVE_NEWS", "title")
	elseif n and n >= CLAIM_AT and DR.ClaimNews() then
		W.Fire("DRIVE_NEWS", "claim")
	end
end)
