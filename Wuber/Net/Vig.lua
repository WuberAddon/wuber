-- Module: Net.Vig
-- Purpose: other players' VIG marks (2.9.6): a claim ("1" in a D's field 25 or a Q's field 3) counts only with the proof
--   for that name; carries the proofs (kind VG), asks for a missing one, and says which driver is left out of my lists;
--   also (2.9.9) a driver whose own D does not fit the version it names, or names none, and one on a fixed list.
-- API: W.VigHeard, W.VigProven, W.VigOther, W.VigHides, W.VigShow,
--   NETK.{VIG_SINCE,VIG_ASKS,VIG_ASKS_ALL,VIG_ASK_GAP,VIG_ANSWER,VIG_GRACE,VIG_CHECK_GAP,VIG_TEXTS,VIG_CHECKS,VIG_CHANNEL,
--   VIG_PUBLIC,VIG_WAITERS,VIG_SERVED,VIG_REPLY,VIG_PER_MIN,VIG_MARKS,VIG_KEPT,VIG_KEPT_FOR,VIG_BUSY_WAIT,FIT_GAP,FIT_SAME,FIT_KEEP}
-- Internals: fit (every D that takes a row: Net.Beacons heardBeacon), unfit, NOT_OFFERED (tests), heard (a VG), echo (my own VG
--   came back on the channel: Net.Inbox), asked (a whispered Q), tick (from Net.Inbox, every second), stamp, marks, reset (tests)
-- Uses: Net.Base, Net.Transport, Net.Beacons, Net.Discovery
-- Later: Core.Proof (W.ProofCheck, PUBLIC, Sha256), Drive.Cast (DR.RitualBusy), Net.Raincheck (ForDriver), Net.Channels (room)
-- Events: listens (none); fires (none); sets Net.Beacons.sentD, Net.Beacons.anyMarked, Net.Channels.proofFirst
-- Standalone: no
-- Test: tests/net/vig_test.lua, tests/v299/version_fit_test.lua, tests/v299/not_listed_test.lua
-- From: new (2.9.6)
--
-- VG: format "2", a stamp, the proof in pieces of 60 letters. A proof is public once it is sent: it counts only for the player
-- the game names as the message's sender, never for a name in a message. The stamp is a sum over the proof, the sender's own
-- name, the public key and the world they know: when mine differs (cut short, another name for them, a newer key, somebody
-- who takes another world for theirs) a failed check says nothing. In doubt there is no gold and the driver is listed like
-- everybody. Left out, for this session, is only a driver of 2.9.6 or newer, whose name can be read in one way only
-- (W.VigSpelling), who claims the mark in their own D, and whose proof is wrong or who has none after three answered questions
-- (judge; a proof that was lost on the way is never held against them). Never the driver of my own ride. Nobody is told,
-- nothing more is sent to them, and nothing of it is saved.
-- (2.9.19) Saved is only a proof that checked out, with its sender, for the world it was checked in (W.db.vigKept, kept): when
-- that same sender claims the mark again after a /reload or a login, the saved text is checked again as if it had just come,
-- and nobody has to be asked. The saved text itself is never believed: one that fails is forgotten and means nothing more, the
-- driver is asked as if nothing had been saved.
-- (2.9.19) Several riders who wait for my proof get one on the channel (give): it is public anyway, and one message serves all.
-- A proof is for one world: while mine is not known (W.RulesetKnown) none is checked. What was judged before stays as it is until
-- another world is known: then all of it goes.
-- A mark belongs to one sender, the address whose proof checked out (by). W.Key drops a realm, so two senders can share a key:
-- then the other one's messages change nothing of the mark, and nobody under that key is ever left out.
-- A check is one sum of about a millisecond: one at a time, a second apart, never in combat, while I cast or while my own
-- summon runs; a crew mate's summon is waited out for NETK.VIG_BUSY_WAIT s at most (busy).

local _, W = ...
local Mod = W.Module("Net.Vig", { "Net.Base", "Net.Transport", "Net.Beacons", "Net.Discovery" })
local BaseMod, TransportMod = W.Mod("Net.Base"), W.Mod("Net.Transport")
local BeaconsMod, DiscoveryMod = W.Mod("Net.Beacons"), W.Mod("Net.Discovery")
local NETK, fb, now, myKey = BaseMod.NETK, BaseMod.fb, BaseMod.now, BaseMod.myKey

NETK.VIG_SINCE = "2.9.6"  -- an older driver cannot hold a proof: never asked for one, never left out
NETK.VIG_ASKS = 3         -- questions for a proof to one driver, a session (one they answered while their proof did not come is not counted)
NETK.VIG_ASKS_ALL = 6     -- ... and with those, whatever the answers
NETK.VIG_ASK_GAP = 180    -- seconds between two of them (after each one that was not counted this much longer)
NETK.VIG_ANSWER = 60      -- a D whispered this soon after the question is its answer
NETK.VIG_GRACE = 20       -- ... and the proof may come this long after that D
NETK.VIG_CHECK_GAP = 5    -- a failed proof is checked again after this many seconds before it counts
NETK.VIG_TEXTS = 5        -- different proofs read from one player, a session
NETK.VIG_CHECKS = 20      -- checks for all players together in a minute (and one a second)
NETK.VIG_CHANNEL = 300    -- my proof follows a D on the channel at most once in this many seconds
NETK.VIG_PUBLIC = 30      -- ... for riders who wait for it at most once in this many
NETK.VIG_WAITERS = 2      -- ... when this many wait (one alone: a whisper; one who could not be whispered for 10 s counts as enough)
NETK.VIG_SERVED = 600     -- who waited for one on the channel and asks again within this many seconds gets a whisper
NETK.VIG_REPLY = 60       -- ... goes to the same player at most once in this many
NETK.VIG_PER_MIN = 12     -- ... and to all players together at most this often in a minute
NETK.VIG_MARKS = 500      -- players whose claim is kept (the oldest goes first)
NETK.VIG_KEPT = 60        -- proofs that checked out, saved for the next session (the one seen longest ago goes first)
NETK.VIG_KEPT_FOR = 5184000 -- ... for this many seconds after they were last seen to check out (60 days)
NETK.VIG_BUSY_WAIT = 60   -- a check waits this long at most for a crew mate's summon to end
NETK.FIT_GAP = 20         -- (2.9.9) seconds between the first D that does not fit its version and one that counts as the second
NETK.FIT_SAME = 60        -- ... and, for one without an order number, as long as the same text may be the first one repeated
NETK.FIT_KEEP = 700       -- ... and how long the last of them counts (a row lives 660 s at most: it is gone before)

local FORMAT, PIECE = "2", 60

-- A mark, under the key of their row: row (that key), addr (who spoke last, as the game named them), two (two senders spoke),
-- d, q (what their last D and Q claim), new (2.9.6+), sure (one spelling), held (their D says they hold a proof), serial (a
-- proof that checked out), by (whose it is), both (another sender showed the same one), text, from (the last proof read and its sender),
-- texts (sender -> how many were read), firm (a failure would count), failed, queued, checkAt, wrong, doubt (one came that says
-- nothing), asks, sent (questions in all), askAt, sentAt, due, lost (their answer said a proof is held: it is due by then),
-- missed (how often it did not come), bare (D answers without a proof), kept (text is the saved one), looked (the saved ones
-- were looked through), hide.
local marks, order, first, count = {}, {}, 1, 0
local world -- the one the marks were judged in: the last one known
local todo, spent = {}, {}               -- keys with a proof to check, the oldest first; the times of the last minute's checks
local owe, gave, sentAt = {}, {}, {}     -- who gets my proof, who got it when, and the times of the last minute
local chanAt, chanDue, loginAt
local pubAt, pubOut, served = nil, nil, {} -- the last proof put on the channel for riders who wait, since when one is on its way, who waited for one and when
local pubBad, pubFails, pubWait = nil, 0 -- when one of those did not go or did not come back, how many in a row; since when one waits for room
local busySince, keptLooked              -- since when a crew mate's summon holds the checks up; the saved proofs were tidied this session
local sane, wanted                       -- whether the check itself works here (nil: not tried yet), and somebody hangs on it

local function markOf(key, make)
	local m = marks[key]
	if m or not make then return m end
	if count >= NETK.VIG_MARKS then
		marks[order[first]] = nil
		order[first], first, count = nil, first + 1, count - 1
	end
	m = { row = key, asks = 0, bare = 0, texts = {} }
	marks[key], order[first + count], count = m, key, count + 1
	return m
end

local function claims(m)
	if m.d ~= nil then return m.d end
	return m.q == true
end

-- One sender, also when the game writes the space in their name as a "-".
local function same(a, b)
	if a == b or not (a and b) then return a == b end
	return a:lower():gsub("[%s%-]+", "-") == b:lower():gsub("[%s%-]+", "-")
end

local function judge(m)
	local out = m.d == true and m.new == true and m.sure == true and m.serial == nil and not m.two
		and (m.wrong == true or (m.bare >= NETK.VIG_ASKS and not m.held and not m.doubt))
	if out and sane == nil then wanted = true end
	m.hide = out and sane == true and type(W.ProofCheck) == "function"
	if m.hide then BeaconsMod.anyMarked = true end
end

-- The row lies where W.IsHidden says: among the drivers, or aside with the hidden ones.
local function settle(m)
	local key, from, to = m.row, W.hiddenDrivers, W.drivers
	if W.IsHidden(key) then from, to = to, from end
	local d = from[key]
	if not d then return end
	from[key] = nil
	if to == W.hiddenDrivers then to[key] = to[key] or d elseif not to[key] then BeaconsMod.list(key, d) end -- (2.9.15: asked like any other)
	W.DriversChanged()
end

-- addr speaks under this mark's key. False: the mark is somebody else's.
local function speaks(m, addr)
	if m.addr and not m.two and not same(m.addr, addr) then
		m.two = true
		judge(m)
		settle(m)
	end
	m.addr = addr
	return m.by == nil or same(m.by, addr)
end

local function part()
	return W.modules["Core.Proof"] and W.Mod("Core.Proof") or nil
end

-- W.ProofCheck says false for a wrong proof and for a failure of its own alike. So before anybody is left out it has to solve
-- one sum of which the answer is known whatever the key: s = 2^340 - 1, whose cube is still below any key.
local ABC = "\186\120\22\191\143\1\207\234\65\65\64\222\93\174\34\35\176\3\97\163\150\23\122\156\180\16\255\97\242\0\21\173"
local function solves()
	local P = part()
	local hash = P and P.Sha256
	if type(hash) ~= "function" or hash("abc") ~= ABC then return false end
	local cube = ("0" .. ("f"):rep(84) .. "d" .. ("0"):rep(84) .. "2" .. ("f"):rep(85)):gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end)
	P.Sha256 = function(s) local i = s:byte(-1) return cube:sub(i * 32 + 1, i * 32 + 32) end
	local ok, serial = pcall(W.ProofCheck, "999999." .. ("A"):rep(114) .. ("_"):rep(56) .. "8", "wuber")
	P.Sha256 = hash
	return ok and serial == 999999
end
local function trySane()
	local ok, yes = pcall(solves)
	sane, wanted = ok and yes, nil
	for _, m in pairs(marks) do judge(m) settle(m) end
end

---------------------------------------------------------------------------
-- What the others ask
---------------------------------------------------------------------------

-- A claim heard from the player themselves. name: as the game gave it; row: the driver's row for a D (nil: a Q); held: its field 34.
function W.VigHeard(name, flag, row, held)
	local key, says = row and row.key or W.Key(name), flag == "1"
	if not key or W.Key(key) ~= key then return end -- (a name with a second "-" and a realm: its row's key reads as another name)
	local m = markOf(key, says)
	if not m or not (row and row.viaComm) and not speaks(m, row and row.addr or name) then return end
	local t = now()
	local whispered = row ~= nil and row.via == "WHISPER"
	-- (on the channel the proof follows within seconds when it is due, but most of the time it is not: a short wait, and not every
	-- listener asks at once)
	if says and not m.askAt then m.askAt = t + (whispered and 5 + math.random() * 10 or 8 + math.random() * 12) end
	if not row then
		m.q = says
	elseif row.viaComm then
		m.q = m.q or says -- (that channel crosses worlds, somebody else may have this name: a reason to ask, no more)
	else
		m.d, m.held, m.new = says, held == "1", W.VerAtLeast(row.ver, NETK.VIG_SINCE)
		m.sure = select(2, W.VigSpelling(row.addr))
		if whispered and m.sentAt then
			-- (their answer: without a proof it counts against the claim; with one that then does not come, the question was lost
			-- in a crowd and is not counted)
			if says and m.new and t - m.sentAt <= NETK.VIG_ANSWER then m[m.held and "lost" or "due"] = t + NETK.VIG_GRACE end
			m.sentAt = nil
		end
		judge(m) -- (Net.Beacons puts the row in its place right after this)
	end
end

-- Whether this player's mark is proven. The row shown under the name must be that of the proof's sender: the gold leads to nobody else.
function W.VigProven(nameOrKey)
	local key = W.Key(nameOrKey)
	local m = marks[key]
	if not (m and m.serial and claims(m)) then return false end
	local d = W.HeardDriver(nameOrKey) or W.HeardDriver(key)
	return d == nil or d.addr == nil or same(d.addr, m.by)
end

-- Whether a D or X under this key comes from somebody else than the proven VIG whose row is listed and fresh: it must not take
-- that row (Net.Inbox). Not when both showed the same proof (then nobody's word is worth more), and never
-- for the driver of my own ride.
function W.VigOther(key, addr)
	local m = marks[key]
	if not (m and m.by) or m.both or same(m.by, addr) or not claims(m) then return false end
	local d, r = W.drivers[key], W.ride
	return d ~= nil and same(d.addr, m.by) and now() - (d.heard or 0) <= NETK.DRIVER_TTL and not (type(r) == "table" and r.driverKey == key)
end

---------------------------------------------------------------------------
-- (2.9.9) A D that does not fit the version it names
---------------------------------------------------------------------------
-- Two pairs are judged, because neither can come from any release:
--   field 34 "1" (I hold the proof) beside a version from before 2.9.6. The D of those releases ends at field 33 or earlier,
--   and what fills field 34 (W.VigProof) is in the same file as W.VERSION, so an update caught half way cannot mix the two.
--   (Field 33 is not judged: for some days copies existed that sent it and still said 2.9.0.)
--   field 11 (the version) empty beside a field 26 or 27 (its number, its place on the channels; both new in 2.6.5). Every
--   release names itself in every D, a fixed text. Only W.Encode could take it out, by cutting every text to nothing: then the
--   state (field 7) is empty too. A version that is strange, cut or unknown is not "none": listed.
-- Both halves are read from one and the same message, never from the row, which may hold older words.
-- Left out is a driver whose newest D does not fit when an earlier one did not either: another message by its order number
-- (one without a number: by its text, and the same text again after NETK.FIT_SAME s), NETK.FIT_GAP s or more before, and none
-- that fits in between. Any D that fits, or that leaves a doubt, ends it at once, and so does an error here. Only the driver's
-- own D counts, under a name that can be nobody else's; not the community's channel, which crosses worlds, and not a D that
-- takes no row (the other faction, another server type, a fare below the lowest: somebody else of that name). My own ride and
-- a raincheck they gave me stay as they are. Nothing is saved, sent or said.

-- the releases it is certain for, by their exact text: each numbers its D (field 26), none has a field 34
local NO_PROOF = {}
for ver in ("2.6.5 2.7.0 2.7.1 2.7.2 2.7.3 2.7.4 2.7.5 2.7.6 2.8.0 2.8.1 2.8.2 2.9.0 2.9.1 2.9.2 2.9.3 2.9.4 2.9.5"):gmatch("%S+") do NO_PROOF[ver] = true end
local unfit = {} -- key -> { n (order number), text (instead of one), first, at (when the first and the last one came), out }: only who sent such a D

local function number(v) return v ~= nil and v:find("^%d+$") ~= nil and (W.Int(v) or 0) > 0 end

local function misfits(f)
	if #f > 34 then return false end -- (more than any release sends: newer than this copy)
	local ver = f[11]
	if ver == "" then return (f[7] or "") ~= "" and (number(f[26]) or number(f[27])) end
	return f[34] == "1" and NO_PROOF[ver] == true and number(f[26])
end

-- The fixed list: characters left out in the same way, from their first own D on. An entry is
--   ["<the first 32 hex digits of the SHA-256 of 'offer~<side>~<world>~<key>'>"] = "<where they play>"
-- side is the D's own (field 10, "A" or "H"); key is W.Key(name); world is written as in Net.Counts, the ruleset ("EU-PvE") or
-- a server's number, one entry for each: the number of the server the D names, else my own ruleset, else my own server's number.
-- Where they play is what is known of it, as field 32 writes it: "B6939", realm type and server, or the type alone, "B".
-- A name is there once on a server, but servers of one realm type share the channels, and the game names no server with a
-- sender. So whatever the D says of where it is from has to fit: a server (field 32) the very same one, a realm type (field 29)
-- the same, and a realm's name (field 15) fits none. Then it is another player of that name, and listed. Where a server is known
-- the D has to name it: many copies name none (all from before 2.9.0, later ones while their realm type isn't known). Where
-- only the type is known, a D that says nothing counts as theirs: another player of the same name and side who says nothing is
-- left out with them.
Mod.NOT_OFFERED = {}
local hashes, nHashes = {}, 0 -- [form] = its hash (worked out once a session)

local function onList(key, f)
	local list = Mod.NOT_OFFERED
	if next(list) == nil then return false end
	local server, kind = f[32] or "", f[29] or ""
	if (f[15] or "") ~= "" then return false end
	local world = server:match("^%u(%d+)$")
	if server == "" then world = W.RulesetSure() or W.ServerId() end
	if not world then return false end
	local form = "offer~" .. (f[10] or "") .. "~" .. world .. "~" .. key
	if not hashes[form] then
		if nHashes >= NETK.VIG_MARKS then hashes, nHashes = {}, 0 end
		hashes[form] = part().Sha256(form):sub(1, 16):gsub(".", function(c) return ("%02x"):format(c:byte()) end)
		nHashes = nHashes + 1
	end
	local where = list[hashes[form]]
	if type(where) ~= "string" or not where:find("^%u%d*$") then return false end
	if #where > 1 and server ~= where then return false end -- (it names no server: perhaps another player of the name)
	return (server == "" or server == where) and (kind == "" or kind == where:sub(1, 1))
end

function Mod.fit(key, addr, f, viaComm)
	local o = unfit[key]
	unfit[key] = nil -- (whatever happens below: listed)
	local fine, fixed = pcall(onList, key, f)
	fixed = fine and fixed
	if not fixed and not misfits(f) then return end
	if viaComm or not addr:find("^[A-Za-z]+ [A-Za-z]+$") then unfit[key] = o return end -- (perhaps somebody else of that name: no word either way)
	local n, t = number(f[26]) and W.Int(f[26]) or 0, now()
	local text = n == 0 and table.concat(f, "~") or nil
	if fixed then
		o, BeaconsMod.anyMarked = { n = n, text = text, first = t, out = true }, true
	elseif not o then
		o = { n = n, text = text, first = t }
	else
		local another = n > o.n
		if text then another = text ~= o.text or t - o.first >= NETK.FIT_SAME end
		if another and t - o.first >= NETK.FIT_GAP then o.out, BeaconsMod.anyMarked = true, true end
	end
	o.at = t
	unfit[key] = o
end

local function leftOut(key)
	local o = unfit[key]
	if not (o and o.out) or now() - o.at > NETK.FIT_KEEP then return false end
	local R = W.Raincheck
	if type(R) ~= "table" or type(R.ForDriver) ~= "function" then return true end
	local fine, theirs = pcall(R.ForDriver, key)
	return fine and theirs == nil
end

-- Whether this driver is left out of what offers drivers to a rider. Asked by W.IsHidden, which every list asks.
function W.VigHides(key)
	key = W.Key(key)
	local m = marks[key]
	if not (m and m.hide) and not leftOut(key) then return false end
	local r = W.ride
	return not (type(r) == "table" and W.Key(r.driverKey) == key) -- (my ride goes on as it is until it is cleared)
end

---------------------------------------------------------------------------
-- Proofs heard
---------------------------------------------------------------------------

local function stamp(text, key)
	local P = part()
	local s, h = table.concat({ FORMAT, text, W.Key(key) or "", tostring(P and P.PUBLIC), tostring(W.RulesetKnown()) }, ":"), 0
	for i = 1, #s do h = (h * 131 + s:byte(i)) % 2147483647 end
	return ("%d"):format(h % 1000000000)
end

-- (2.9.19) Proofs that checked out, for the next session: W.db.vigKept[world][key] = { p = the proof, by = its sender as the
-- game named them, at = time() when it last checked out }. NETK.VIG_KEPT of them at most, each for NETK.VIG_KEPT_FOR s. Whatever
-- stands there is only a text to be checked again (look): anything of another shape counts as nothing and goes at the next tidy.
local Kept = {}

function Kept.shape(e)
	return type(e) == "table" and type(e.p) == "string" and #e.p <= 178 and e.p:find("^%d+%.[%w_%-]+$") ~= nil
		and type(e.by) == "string" and #e.by <= 80 and type(e.at) == "number"
end

-- Drops what has no shape or is too old, then the ones seen longest ago until NETK.VIG_KEPT are left.
function Kept.tidy()
	local db = W.db
	if type(db) ~= "table" or db.vigKept == nil then return end
	if type(db.vigKept) ~= "table" then db.vigKept = nil return end
	local wall, rows = time(), {}
	for world, of in pairs(db.vigKept) do
		if type(world) ~= "string" or type(of) ~= "table" then
			db.vigKept[world] = nil
		else
			for key, e in pairs(of) do
				local age = Kept.shape(e) and type(key) == "string" and wall - e.at
				if age and age >= -86400 and age <= NETK.VIG_KEPT_FOR then rows[#rows + 1] = { of = of, key = key, at = e.at } else of[key] = nil end
			end
		end
	end
	table.sort(rows, function(a, b) return a.at > b.at end)
	for i = NETK.VIG_KEPT + 1, #rows do rows[i].of[rows[i].key] = nil end
	for world, of in pairs(db.vigKept) do
		if next(of) == nil then db.vigKept[world] = nil end
	end
	if next(db.vigKept) == nil then db.vigKept = nil end
end

-- The saved proof of this key in this world, when that same sender speaks under it now.
function Kept.of(here, key, addr)
	local all = type(W.db) == "table" and W.db.vigKept
	local of = type(all) == "table" and all[here]
	local e = type(of) == "table" and of[key]
	if Kept.shape(e) and same(e.by, addr) then return e.p end
end

-- (2.9.20, the rider's turns) Whether a proof of this driver's is saved for the world I am in. It gives nobody a mark: only their own D
-- claims it, and the saved text is checked then.
function Mod.saved(key)
	local here, all = W.RulesetKnown(), type(W.db) == "table" and W.db.vigKept
	local of = type(all) == "table" and here and all[here]
	return type(of) == "table" and Kept.shape(of[key]) or false
end

function Kept.put(here, key, text, by)
	local db = W.db
	if type(db) ~= "table" or type(here) ~= "string" or type(by) ~= "string" or #by > 80 then return end
	if type(db.vigKept) ~= "table" then db.vigKept = {} end
	if type(db.vigKept[here]) ~= "table" then db.vigKept[here] = {} end
	local new = db.vigKept[here][key] == nil
	db.vigKept[here][key] = { p = text, by = by, at = time() }
	if new then Kept.tidy() end
end

function Kept.drop(here, key)
	local all = type(W.db) == "table" and W.db.vigKept
	local of = type(all) == "table" and all[here]
	if type(of) == "table" then of[key] = nil end
end

local function revoked(text)
	local n = tonumber(text:match("^%d+"))
	if W.VIG_REVOKED[n or 0] == true then return true end
	for _, v in ipairs(W.VIG_REVOKED) do
		if v == n then return true end
	end
	return false
end

function Mod.heard(addr, _, key, f, _, viaComm)
	if type(W.ProofCheck) ~= "function" or W.Key(key) ~= key then return end
	local m = markOf(key, not viaComm)
	if not m then return end
	local theirs = viaComm or speaks(m, addr)
	local text = (f[3] or "") .. (f[4] or "") .. (f[5] or "")
	if m.kept and not m.serial then
		if viaComm then return end -- (the saved one of ours is checked first)
		m.text, m.from, m.kept = nil, nil, nil -- (one that comes now is read as if nothing were saved)
	end
	if m.serial then
		if not theirs and text == m.text then m.both = true end
		return
	end
	if f[1] ~= FORMAT or #text > 178 or #(text:match("^%d+%.([%w_%-]+)$") or "") ~= 171 then
		if not viaComm then m.doubt = true end
		return
	end
	if m.d == nil and not viaComm then m.q = true end -- (a rider shows their proof to the driver they book)
	-- (few over the community: another world's player of this name must not use up what is read from ours)
	local read = m.texts[addr] or 0
	if m.text == text and same(m.from, addr) or read >= (viaComm and 2 or NETK.VIG_TEXTS) then return end
	m.text, m.from, m.texts[addr], m.far, m.failed = text, addr, read + 1, viaComm, nil
	m.firm = select(2, W.VigSpelling(addr)) and not viaComm and f[2] == stamp(text, key)
	m.checkAt = now()
	if not m.queued then m.queued, todo[#todo + 1] = true, key end
end

-- Whether the game shows a cast or a channel of my own (a portal I click is one).
local function casting()
	for _, name in ipairs({ "UnitCastingInfo", "UnitChannelInfo" }) do
		local fn = rawget(_G, name)
		if type(fn) == "function" then
			local ok, spell = pcall(fn, "player")
			if ok and W.Str(spell) then return true end
		end
	end
	return false
end

-- Now is no time for a sum: a fight, a cast of my own, the summon I wait for, or one I cast. A crew mate's summon (I stand by
-- as a clicker) is waited out too, but at a busy portal one follows the other all evening: after NETK.VIG_BUSY_WAIT s without a
-- pause the sum is done between two clicks (it takes about a millisecond).
local function busy(t)
	local r, DR = W.ride, W.Drive
	if W.InCombat() or type(r) == "table" and (r.state == "summoning" or r.state == "portal") or casting() then return true end
	if type(DR) ~= "table" or type(DR.RitualBusy) ~= "function" then busySince = nil return false end
	local ok, who, caster = pcall(DR.RitualBusy)
	if not (ok and who ~= nil) then busySince = nil return false end
	if caster == nil or caster == myKey() then return true end
	busySince = busySince or t
	return t - busySince < NETK.VIG_BUSY_WAIT
end

-- One check. A proof is wrong only when it failed twice, seconds apart.
local function checkOne(t)
	for i = 1, #todo do
		local key = todo[i]
		local m = marks[key]
		if not (m and m.queued) then table.remove(todo, i) return end -- (dropped while it waited, perhaps claimed anew since)
		if t >= m.checkAt then
			table.remove(todo, i)
			spent[#spent + 1] = t
			local fine, serial = pcall(W.ProofCheck, m.text, (W.VigSpelling(m.from)))
			if fine and serial then
				m.serial, m.by, m.wrong, m.doubt = serial, m.from, nil, nil
				if not m.far then pcall(Kept.put, world, key, m.text, m.from) end
			elseif m.kept then
				m.text, m.from, m.kept = nil, nil, nil -- (the saved one counts no more: they are asked as if nothing had been saved)
				pcall(Kept.drop, world, key)
			elseif m.far then
				m.text = nil -- (over the community: perhaps another world's player of this name)
			elseif not fine or not m.firm or revoked(m.text) then
				m.doubt = true
			elseif not m.failed then
				m.failed, m.checkAt, todo[#todo + 1] = true, t + NETK.VIG_CHECK_GAP, key
				return
			else
				m.wrong = true
			end
			m.queued = nil
			judge(m)
			settle(m)
			W.DriversChanged()
			return
		end
	end
end

---------------------------------------------------------------------------
-- Asking for a proof
---------------------------------------------------------------------------

-- An ordinary whispered Q with field 11 "1", booked like every Q: their D comes as always, their proof after it.
local function ask(key, m, d, t)
	local q = BeaconsMod.qArgs()
	for i = 1, 10 do q[i] = q[i] or "" end
	q[11] = "1"
	if not W.SendTo(d.addr, "Q", unpack(q, 1, 11)) then return end
	fb.qAt[key], fb.qAddr[key], fb.qSent[#fb.qSent + 1] = t, d.addr, t
	m.asks, m.sent, m.sentAt, m.askAt = m.asks + 1, (m.sent or 0) + 1, t, t + NETK.VIG_ASK_GAP * (1 + (m.missed or 0))
	m.due, m.lost = nil, nil
end

-- The proof saved for this sender in an earlier session, if there is one: it waits for its check like one that just came.
local function recall(m, t)
	m.looked = true
	if m.two or not m.addr then return end
	local fine, text = pcall(Kept.of, world, m.row, m.addr)
	if not (fine and text) or #(text:match("^%d+%.([%w_%-]+)$") or "") ~= 171 then return end
	m.text, m.from, m.kept, m.far, m.failed, m.firm, m.checkAt = text, m.addr, true, nil, nil, false, t
	if not m.queued then m.queued, todo[#todo + 1] = true, m.row end
end

local function look(t)
	local UI = W.UI
	local may = type(W.ProofCheck) == "function" and not W.net.cantSend and not W.RideActive() and not W.InInstance() and not W.InCombat()
		and type(UI) == "table" and type(UI.IsShown) == "function" and UI.IsShown() == true
	for key, m in pairs(marks) do
		if m.due and t >= m.due then
			m.due = nil
			if not m.text then m.bare = m.bare + 1 judge(m) end
		end
		if m.lost and t >= m.lost then
			m.lost = nil
			if not (m.text or m.serial) then
				m.asks, m.missed = math.max(0, m.asks - 1), (m.missed or 0) + 1
				-- (the first time: the proof for all who waited went by on a channel name I do not hear, or the whispered one got
				-- lost. Asked again soon, she whispers it, but the same player only once in VIG_REPLY s: a question sooner than
				-- that is dropped. Her answer came VIG_GRACE s ago; a second miss waits the long gap)
				if m.missed == 1 then m.askAt = math.min(m.askAt or t, t - NETK.VIG_GRACE + NETK.VIG_REPLY + 5 + math.random() * 5) end
			end
		end
		if m.hide then settle(m) end
		if world and not m.looked and claims(m) and not (m.serial or m.text) then recall(m, t) end
		local d = may and claims(m) and not (m.serial or m.text or m.doubt or m.due or m.lost) and m.asks < NETK.VIG_ASKS
			and (m.sent or 0) < NETK.VIG_ASKS_ALL and t >= m.askAt and W.drivers[m.row]
		if d and not d.told and d.addr and W.VerAtLeast(d.ver, NETK.VIG_SINCE) and t - (fb.qAt[m.row] or -100) >= 10
			and not BaseMod.away(m.row, t) and DiscoveryMod.capLeft(fb.qSent, t, NETK.Q_CAP, 70) > 0 and TransportMod.kRoom() then
			ask(m.row, m, d, t)
			may = false -- (one a second)
		end
	end
end

---------------------------------------------------------------------------
-- My own proof
---------------------------------------------------------------------------

local function send(addr)
	local text = W.VigProof()
	if not text then return false end
	local a, b, c = text:sub(1, PIECE), text:sub(PIECE + 1, PIECE * 2), text:sub(PIECE * 2 + 1, PIECE * 3)
	if addr then return W.SendTo(addr, "VG", FORMAT, stamp(text, myKey()), a, b, c) end
	return W.SendChannel("VG", FORMAT, stamp(text, myKey()), a, b, c)
end

function Mod.asked(addr, key, f)
	if f[11] == "1" and W.VigProof() then owe[key] = { addr = addr, at = now() } end
end

-- The driver I just asked for a ride gets my proof too (they never ask a rider for it).
function W.VigShow(d)
	if type(d) == "table" and d.addr and W.VerAtLeast(d.ver, NETK.VIG_SINCE) and W.VigProof() then
		owe[d.key] = { addr = d.addr, at = now() }
	end
end

BeaconsMod.sentD = function()
	if not chanDue and now() - (chanAt or -NETK.VIG_CHANNEL) >= NETK.VIG_CHANNEL and W.VigProof() then
		chanDue = now() + 2 + math.random() * 3
	end
end

-- (2.9.19) Several wait for my proof: one on the channel serves them all, NETK.VIG_PUBLIC s apart at least. The one that
-- follows my D now and then (chanDue) goes the same way. Whether it went is known only when it comes back to me (Mod.echo):
-- then all who waited have it. Somebody who waited for one and asks again did not hear it (another channel name of ours, not
-- in it yet): a whisper, as ever. The channel has room for six messages a minute and a busy driver's D fills them: the proof
-- waits up to 30 s for a place, which the D leaves to it after the first 10 s (Net.Channels proofFirst). When there was
-- none, or it did not go or did not come back within 10 s, everybody is whispered as ever until the next one may be tried:
-- after NETK.VIG_PUBLIC s, twice as long after each one more that failed, NETK.VIG_CHANNEL s at most.
-- Returns whether those who wait are left to the one on the channel, on its way or soon due.
local function failed(t)
	pubOut, pubWait, pubBad, pubFails = nil, nil, t, pubFails + 1
end
local function public(t)
	if pubOut and t - pubOut >= 10 then failed(t) end
	for key, at in pairs(served) do
		if t - at >= NETK.VIG_SERVED then served[key] = nil end
	end
	if chanDue and t - (chanAt or -NETK.VIG_CHANNEL) < NETK.VIG_CHANNEL then chanDue = nil end -- (one went meanwhile: enough)
	if pubBad and t - pubBad < math.min(NETK.VIG_PUBLIC * 2 ^ (pubFails - 1), NETK.VIG_CHANNEL) then return false end
	if pubOut then return true end
	local n, oldest = 0, t
	for key, o in pairs(owe) do
		if not (gave[key] or served[key]) and t - o.at >= 2 and t - o.at <= 120 then n, oldest = n + 1, math.min(oldest, o.at) end
	end
	local waiting = n >= NETK.VIG_WAITERS or t - oldest >= 10
	if not (waiting or chanDue and t >= chanDue) then pubWait = nil return false end
	if t - (pubAt or -NETK.VIG_PUBLIC) < NETK.VIG_PUBLIC then return waiting end
	local CH = W.Mod("Net.Channels")
	if type(CH.room) == "function" and not CH.room(true) then
		pubWait = pubWait or t
		if t - pubWait >= 30 then failed(t) return false end
		if t - pubWait >= 10 then CH.proofFirst = t + 5 end -- (her D first: the proof asks for a place only after 10 s)
		return waiting
	end
	pubAt, pubWait, chanDue = t, nil, nil -- (whatever becomes of it: the gap holds)
	CH.proofFirst = t + 5 -- (there is room: it is the proof's until it has left the outbox)
	if send() then pubOut = t else CH.proofFirst = nil failed(t) end
	return pubOut ~= nil
end

-- My own proof came back on the channel: who waited for it has it.
function Mod.echo()
	local t = now()
	chanAt, pubOut, pubBad, pubFails = t, nil, nil, 0
	W.Mod("Net.Channels").proofFirst = nil
	for key in pairs(owe) do
		if not served[key] then owe[key], served[key] = nil, t end
	end
end

local function give(t)
	for key, at in pairs(gave) do
		if t - at >= NETK.VIG_REPLY then gave[key] = nil end
	end
	local held = public(t)
	for key, o in pairs(owe) do
		if gave[key] or t - o.at > 120 then
			owe[key] = nil
		elseif not (held and not served[key]) and t - o.at >= 2 and TransportMod.kRoom() and DiscoveryMod.capLeft(sentAt, t, NETK.VIG_PER_MIN, 60) > 0 then
			owe[key] = nil -- (2 s: my D, the answer itself, goes first)
			if send(o.addr) then gave[key], sentAt[#sentAt + 1] = t, t end
			return
		end
	end
end

-- Once, to somebody whose mark came from an old code.
local function news(t)
	local db = W.db
	if type(db) ~= "table" or db.vig ~= true or db.vigAsked or t - loginAt < 20 or W.InCombat() then return end
	db.vigAsked = true
	if W.VigProof() then return end
	W.Print(W.L["Your VIG mark needs a new code, made for this character. Ask for it where you got the first one."])
end

function Mod.tick()
	local t = now()
	loginAt = loginAt or t
	if not keptLooked and t - loginAt >= 20 and not W.InCombat() then
		keptLooked = true
		pcall(Kept.tidy) -- (once a session: the old ones go)
	end
	news(t)
	give(t)
	for key, o in pairs(unfit) do
		if o.out then settle({ row = key }) end -- (my ride with them ended, or a raincheck was used)
	end
	if next(marks) == nil then return end
	local here = W.RulesetKnown()
	if world and here and here ~= world then -- (another one was picked: what was judged in the old one says nothing here)
		for _, m in pairs(marks) do m.hide = nil settle(m) end
		marks, order, first, count, todo, sane, wanted = {}, {}, 1, 0, {}, nil, nil
	end
	world = here or world
	if here and (wanted or todo[1]) and not busy(t) then
		if wanted then
			trySane()
		elseif DiscoveryMod.capLeft(spent, t, NETK.VIG_CHECKS, 60) > 0 then
			checkOne(t)
		end
	end
	look(t)
end

Mod.stamp = stamp
function Mod.marks() return marks end
function Mod.unfit() return unfit end
function Mod.reset()
	marks, order, first, count, todo, spent, sane, wanted, world = {}, {}, 1, 0, {}, {}, nil, nil, nil
	owe, gave, sentAt, chanAt, chanDue = {}, {}, {}, nil, nil
	pubAt, pubOut, pubBad, pubFails, pubWait, served, busySince, keptLooked = nil, nil, nil, 0, nil, {}, nil, nil
	unfit, hashes, nHashes = {}, {}, 0
end
