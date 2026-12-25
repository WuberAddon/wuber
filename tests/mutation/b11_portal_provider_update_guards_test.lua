-- Mutation guard tests for Wuber/Net/Portal.lua, Wuber/Net/Provider.lua, and Wuber/Net/Update.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, BEA, CAL = T.ANITA, T.TESTCHAR, T.BOB, T.BEA, T.CAL

local function setupClient(opts)
	local w = T.newWorld(opts and opts.world or nil)
	local c = w:addClient("Ana Smith", opts or { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W
end

-- Net.Provider

-- guards Wuber/Net/Provider.lua:27 (if cond negated: guarded pcall error handling)
-- guards Wuber/Net/Provider.lua:28 (drop statement: W.Error called when WuberAPI call errors)
-- guards Wuber/Net/Provider.lua:29 (return -> nil: guarded returns nil on error)
-- guards Wuber/Net/Provider.lua:31 (return -> nil: guarded forwards multiple return values including nil)
-- guards Wuber/Net/Provider.lua:40 (drop statement: WuberAPI.version = 3)
-- guards Wuber/Net/Provider.lua:55 (cmp ~=->==: SetDriver rejects non-table)
-- guards Wuber/Net/Provider.lua:57 (drop statement: SetDriver fires PROVIDER)
test("mutation b11 provider: WuberAPI version, SetDriver validation, error guard and multi-return", function()
	local w, c, W = setupClient()
	local API = c.env.WuberAPI
	eq(API.version, 3, "API version is 3")
	eq(W.API, API, "W.API aliases WuberAPI")

	local fired = {}
	W.Listen("PROVIDER", function(p) fired[#fired + 1] = p or "nil" end)
	eq(API.SetDriver("not-a-table"), false, "SetDriver rejects non-table")
	eq(#fired, 0, "rejected SetDriver does not fire PROVIDER")
	local drv = { name = "TestDrv" }
	eq(API.SetDriver(drv), true, "SetDriver accepts table")
	eq(fired[1], drv, "PROVIDER fired with driver")
	eq(API.SetDriver(nil), true, "SetDriver accepts nil to clear")
	eq(fired[2], "nil", "PROVIDER fired with nil")

	local origSt, origErr = W.SendStage, W.Error
	local errs = {}
	W.Error = function(where, msg) errs[#errs + 1] = { where = where, msg = msg } end
	W.SendStage = function() error("boom") end
	eq(API.Status("r1", "Buyer", "invited"), nil, "erroring call returns nil")
	eq(#errs, 1, "W.Error recorded")
	eq(errs[1].where, "WuberAPI.Status", "W.Error names method")

	W.SendStage = function() return "a", nil, "c" end
	local r1, r2, r3 = API.Status("r1", "Buyer", "invited")
	eq(r1, "a", "first return preserved")
	eq(r2, nil, "middle nil preserved")
	eq(r3, "c", "third return after nil preserved")

	W.SendStage, W.Error = origSt, origErr
	T.clean(w)
end)

-- Net.Portal

-- guards Wuber/Net/Portal.lua:63 (drop statement: outOrder tracks rides for pruning)
-- guards Wuber/Net/Portal.lua:64 (cmp >-><=: outOrder prunes oldest ride after PK.KEEP)
-- guards Wuber/Net/Portal.lua:90 (if cond negated: SendRitual rejects bad phase)
-- guards Wuber/Net/Portal.lua:92 (cmp ==->~=: SendRitual checks verByRide key)
-- guards Wuber/Net/Portal.lua:93 (drop statement: SendRitual clamps tapped)
-- guards Wuber/Net/Portal.lua:94 (drop statement: SendRitual clamps need)
-- guards Wuber/Net/Portal.lua:97 (swap or->and: SendRitual clamps danger)
-- guards Wuber/Net/Portal.lua:99 (swap and->or: SendRitual rejects different rider with same rideId)
-- guards Wuber/Net/Portal.lua:108 (cmp ==->~=: SendRitual deduplicates matching pending G)
-- guards Wuber/Net/Portal.lua:112 (swap or->and: SendRitual sends phase f immediately without waiting)
test("mutation b11 portal: SendRitual validation, clamping, dedup, immediate f, different-rider block and prune", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w)
	r.W.VERSION = "2.3.0"
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("anita lift")
	w:advance(1)
	ok(d.W.AcceptRequest(ride.id, 5), "accepted")
	w:advance(1)

	eq(d.W.SendRitual(ride.id, TESTCHAR, "z", 0, 2, ANITA, 0), false, "bad phase rejected")
	eq(d.W.SendRitual(ride.id, BOB, "t", 0, 2, ANITA, 0), false, "different rider with same rideId rejected")

	-- Clamping tapped, need, danger
	eq(d.W.SendRitual(ride.id, TESTCHAR, "t", 99, 99, ANITA, 9), true, "clamped t sent")
	w:advance(0.2)
	local last = T.msgs(w, "G", ANITA)[#T.msgs(w, "G", ANITA)].text
	eq(last, "G~1~" .. ride.id .. "~t~9~9~Anita Lift~2", "tapped/need/danger clamped")

	-- Pending dedup and immediate "f" within 1.5s
	eq(d.W.SendRitual(ride.id, TESTCHAR, "c", 1, 2, ANITA, 0), true, "c queued")
	eq(d.W.SendRitual(ride.id, TESTCHAR, "c", 1, 2, ANITA, 0), true, "duplicate pending c returns true")
	local beforeF = #T.msgs(w, "G", ANITA)
	eq(d.W.SendRitual(ride.id, TESTCHAR, "f", 1, 2, ANITA, 0), true, "f sent immediately")
	w:advance(0.1)
	eq(#T.msgs(w, "G", ANITA), beforeF + 1, "f bypassed 1.5s wait")

	-- Prune after PK.KEEP (40) distinct rides: populate 41 rides in verByRide and send G for each
	local ReqMod = d.W.Mod("Net.Requests")
	local function makeId(i)
		local a = math.floor((i - 1) / 26)
		local b = (i - 1) % 26
		return "prun" .. string.char(97 + a, 97 + b)
	end
	for i = 1, 41 do
		local rid = makeId(i)
		ReqMod.verByRide[rid] = { key = d.W.Key(TESTCHAR), ver = "2.3.0" }
		eq(d.W.SendRitual(rid, TESTCHAR, "q", 0, 2, ANITA, 0), true, "ride " .. i .. " sent")
	end
	w:advance(0.2)
	-- First ride (makeId(1)) was evicted from out, so sending same sig "q" again is treated as new (returns true)
	eq(d.W.SendRitual(makeId(1), TESTCHAR, "q", 0, 2, ANITA, 0), true, "evicted ride1 allowed to send again")
	-- Most recent ride (makeId(41)) is still tracked, so same sig returns false
	eq(d.W.SendRitual(makeId(41), TESTCHAR, "q", 0, 2, ANITA, 0), false, "kept ride41 deduplicates same sig")

	T.clean(w)
end)

-- guards Wuber/Net/Portal.lua:45 (if cond negated: casterOf handles full name with space)
-- guards Wuber/Net/Portal.lua:48 (swap and->or: casterOf matches short name against payee/driver)
-- guards Wuber/Net/Portal.lua:51 (return false->true: casterOf rejects unknown short name)
-- guards Wuber/Net/Portal.lua:132 (cmp ~=->==: G ignored on CHANNEL)
-- guards Wuber/Net/Portal.lua:135 (cmp ==->~=: G checks ride id and driverKey)
-- guards Wuber/Net/Portal.lua:137 (if cond negated: G rejects invalid phase)
-- guards Wuber/Net/Portal.lua:139 (cmp >-><=: G caps at MAX_HEARD 40 per ride)
-- guards Wuber/Net/Portal.lua:140 (drop statement: heardCount incremented)
test("mutation b11 portal: Mod.heard channel/ride/phase/cap guards and casterOf resolution", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w)
	r.W.VERSION = "2.3.0"
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("anita lift")
	w:advance(1)
	ok(d.W.AcceptRequest(ride.id, 5), "accepted")
	w:advance(1)

	-- G on CHANNEL is ignored
	w:inject(ANITA, "G~1~" .. ride.id .. "~t~0~2~Anita~0", "CHANNEL")
	w:advance(0.2)
	eq(r.W.ride.ritual, nil, "CHANNEL G ignored")

	-- G with wrong rideId or invalid phase is ignored
	w:inject(ANITA, "G~1~wrongid~t~0~2~Anita~0", "WHISPER", r)
	w:inject(ANITA, "G~1~" .. ride.id .. "~z~0~2~Anita~0", "WHISPER", r)
	w:advance(0.2)
	eq(r.W.ride.ritual, nil, "wrong id and invalid phase ignored")

	-- Short caster name matching driver's first word resolves to driverKey
	w:inject(ANITA, "G~1~" .. ride.id .. "~t~0~2~Anita~0", "WHISPER", r)
	w:advance(0.2)
	eq(r.W.ride.ritual.casterKey, "anita lift", "short name Anita resolved to driverKey")

	-- Unknown short caster name yields false -> casterKey is nil
	w:inject(ANITA, "G~1~" .. ride.id .. "~c~0~2~Stranger~0", "WHISPER", r)
	w:advance(0.2)
	eq(r.W.ride.ritual.casterKey, nil, "unknown short name yields nil")

	-- Full caster name with space resolves to W.Key(name)
	w:inject(ANITA, "G~1~" .. ride.id .. "~c~1~2~Bob Stone~0", "WHISPER", r)
	w:advance(0.2)
	eq(r.W.ride.ritual.casterKey, "bob stone", "full name with space resolved to key")

	-- MAX_HEARD = 40: we already heard 3, send 37 more to hit 40, then 41st is ignored
	for i = 4, 40 do
		w:inject(ANITA, "G~1~" .. ride.id .. "~h~" .. (i % 10) .. "~2~Anita~0", "WHISPER", r)
	end
	w:advance(0.2)
	eq(r.W.ride.ritual.phase, "h", "40th G accepted")
	w:inject(ANITA, "G~1~" .. ride.id .. "~f~0~2~Anita~0", "WHISPER", r)
	w:advance(0.2)
	eq(r.W.ride.ritual.phase, "h", "41st G ignored at MAX_HEARD")

	T.clean(w)
end)

-- Net.Update

-- guards Wuber/Net/Update.lua:84 (cmp ==->~=: saved clears nil/non-table)
-- guards Wuber/Net/Update.lua:90 (if cond negated: saved expires after FORGET)
-- guards Wuber/Net/Update.lua:157 (cmp >-><=: trust does not downgrade newer saved version)
-- guards Wuber/Net/Update.lua:158 (cmp ==->~=: trust refreshes timestamp on same version without refiring)
-- guards Wuber/Net/Update.lua:164 (drop statement: trust schedules notice)
-- guards Wuber/Net/Update.lua:174 (cmp <-><=: prune drops reports older than KEEP)
-- guards Wuber/Net/Update.lua:186 (cmp >-><=: agreed picks U.NEED-th highest version)
-- guards Wuber/Net/Update.lua:203 (drop statement: HeardVersion prunes stale reports)
-- guards Wuber/Net/Update.lua:205 (cmp >=-><: HeardVersion caps remembered players at U.MAX)
-- guards Wuber/Net/Update.lua:208 (if cond negated: HeardVersion evicts oldest report)
-- guards Wuber/Net/Update.lua:213 (drop statement: HeardVersion deletes evicted key)
-- guards Wuber/Net/Update.lua:217 (drop statement: HeardVersion increments count)
test("mutation b11 update: trust no-downgrade/refresh, agreed order, prune and U.MAX eviction, saved expiry", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR, { version = "2.3.0" })
	T.settle(w)
	local Upd = r.W.Mod("Net.Update")

	local fired = 0
	r.W.Listen("NEWER_VERSION", function() fired = fired + 1 end)

	-- Two ordinary players report 2.5.0 and 2.4.0 -> agreed is 2.4.0
	eq(r.W.HeardVersion("p1", "2.5.0"), true, "p1 heard")
	eq(r.W.NewerVersion(), nil, "one player not yet trusted")
	eq(r.W.HeardVersion("p2", "2.4.0"), true, "p2 heard")
	eq(r.W.NewerVersion(), "2.4.0", "agreed on 2nd highest (2.4.0)")
	eq(fired, 1, "NEWER_VERSION fired once")
	w:advance(6)
	eq(Upd.shown(), true, "trust schedules the line after U.SOON")

	-- (2.9.6) The founder's word stands in for the higher one; two ordinary players agreeing on a lower one do not
	eq(r.W.HeardVersion(r.W.Key(ANITA), "2.3.1"), true, "founder heard")
	eq(r.W.NewerVersion(), "2.3.1", "the founder's 2.3.1 stands in for 2.4.0")
	eq(r.W.HeardVersion(r.W.Key(ANITA), "2.4.0"), true, "founder heard again")
	eq(r.W.NewerVersion(), "2.4.0", "and 2.4.0 for that")
	eq(fired, 3, "NEWER_VERSION fired for each")
	r.W.HeardVersion("p3a", "2.3.5") r.W.HeardVersion("p3b", "2.3.5")
	eq(r.W.NewerVersion(), "2.4.0", "2.4.0 not downgraded by two players on 2.3.5")

	-- Same version heard again refreshes at without firing NEWER_VERSION
	r.W.db.newer.at = r.env.time() - 100
	local oldAt = r.W.db.newer.at
	eq(r.W.HeardVersion(r.W.Key(ANITA), "2.4.0"), true, "same version heard")
	ok(r.W.db.newer.at >= oldAt, "timestamp refreshed")
	eq(fired, 3, "NEWER_VERSION not refired for same version")

	-- Prune: advance past U.KEEP (86400s), then a new single player should not agree with stale reports
	w:advance(90000)
	eq(r.W.HeardVersion("p3", "2.3.5"), true, "p3 heard after U.KEEP")
	eq(Upd.count(), 1, "stale reports pruned, count is 1")
	eq(r.W.NewerVersion(), "2.4.0", "2.3.5 does not change 2.4.0")

	-- U.MAX (50) eviction: extra1 reports 2.9.0, then 50 more players report 2.3.5 (evicting p3 and extra1)
	eq(r.W.HeardVersion("extra1", "2.9.0"), true, "extra1 heard 2.9.0")
	for i = 2, 55 do
		r.W.HeardVersion("extra" .. i, "2.3.5")
	end
	eq(Upd.count(), 50, "count capped at U.MAX = 50")
	-- Since extra1 was deleted from heard, a single 2.9.0 report must NOT agree with extra1
	eq(r.W.HeardVersion("pnew", "2.9.0"), true, "pnew heard 2.9.0")
	eq(r.W.NewerVersion(), "2.4.0", "evicted extra1 is gone from heard")

	-- saved() expiry after U.FORGET (14 days)
	r.W.db.newer.at = r.env.time() - (15 * 86400)
	eq(r.W.NewerVersion(), nil, "expired saved version cleared")
	eq(r.W.db.newer, nil, "d.newer cleared on expiry")

	T.clean(w)
end)

-- guards Wuber/Net/Update.lua:233 (swap and->or: SETTINGS listener reschedules when updateNotes turned on)
-- guards Wuber/Net/Update.lua:241 (cmp ~=->==: Why returns nil when d.newer is not a table)
-- guards Wuber/Net/Update.lua:245 (if cond negated: Why reports already shown this session)
-- guards Wuber/Net/Update.lua:246 (if cond negated: Why reports updateNotes off)
test("mutation b11 update: Why states (nil, off, shown) and SETTINGS re-enable schedules the line", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR, { version = "2.3.0" })
	T.settle(w)
	r.W.db.updateNotes = false
	local Upd = r.W.Mod("Net.Update")
	local told = r:toldOfNewer()

	eq(Upd.Why(), nil, "Why nil when no newer version")
	eq(r.W.HeardVersion(r.W.Key(ANITA), "2.3.1"), true, "founder version heard")
	eq(r.W.NewerVersion(), "2.3.1", "newer version saved")
	eq(Upd.Why(), "Update notice: off (type /wuber updates on).", "Why reports updates off")
	-- Let HeardVersion's initial U.SOON timer fire while updateNotes is still false (waiting resets to false)
	w:advance(6)
	eq(Upd.shown(), false, "no line while updateNotes is false")

	-- Unrelated SETTINGS key must not schedule the line; updateNotes must
	r.W.db.updateNotes = true
	r.W.Fire("SETTINGS", "otherKey")
	w:advance(6)
	eq(Upd.shown(), false, "unrelated SETTINGS key does not schedule the line")

	-- Re-enable via SETTINGS: schedules the line after U.SOON (5s)
	r.W.Fire("SETTINGS", "updateNotes")
	w:advance(6)
	eq(Upd.shown(), true, "told after re-enabling updateNotes")
	eq(#told, 1, "one line")
	eq(told[1] and told[1].kind, "chat", "in the own chat window")
	eq(Upd.Why(), "Update notice: already shown this session (Wuber 2.3.1 is out).", "Why reports already shown")

	T.clean(w)
end)
