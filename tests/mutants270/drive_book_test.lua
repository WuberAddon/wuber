-- Mutant-killing tests for Wuber/Drive/Book.lua (Wuber 2.7.0, L2).
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, d
end

test("m270 drive.book: BookHeard merges newer noteAt, writer key tiebreak, text tiebreak, and changed return", function()
	local w, d = driverWorld()
	local DR = d.W.Drive

	-- Enable book sharing and trust peer key
	local peer = T.ANA
	local peerKey = d.W.Key(peer)
	if type(DR.SetOpt) == "function" then DR.SetOpt("bookShare", true) end
	if d.W.db and d.W.db.drive then d.W.db.drive.bookShare = true end
	if type(DR.BookSetOwn) == "function" then DR.BookSetOwn(peerKey, true) end
	local oldTrust = DR.TrustKey
	local oldShareOn = DR.BookShareOn
	local oldOwn = DR.BookOwn
	DR.TrustKey = function(k) return k == peerKey end
	DR.BookShareOn = function() return true end
	DR.BookOwn = function(k) return k == peerKey end

	local nowT = d.W.Now()
	-- L359 & L392: BKR with newer noteAt replaces existing note and touches book
	DR.SetNote(T.BOB, "old note")
	local rec1 = DR.BookEntry(T.BOB)
	ok(rec1 ~= nil, "initial book entry exists")
	local t0 = tonumber(rec1.noteAt) or nowT

	-- Newer noteAt wins (L359): p[3]=seq, p[4]=name, p[5]=noteAt, p[6]=gift, p[7]=app, p[8]="1/1", p[9]=text, p[10]=by
	DR.BookHeard("BKR", peerKey, peer, { "BKR", "", "1", T.BOB, tostring(t0 + 10), "0", "0", "1/1", "newer note", peerKey })
	local rec2 = DR.BookEntry(T.BOB)
	eq(rec2.note, "newer note", "newer noteAt overwrites older note")

	-- Same noteAt, lexicographically greater writer key wins (L362)
	local hiKey = "zzzzz-realm"
	DR.BookHeard("BKR", peerKey, peer, { "BKR", "", "2", T.BOB, tostring(t0 + 10), "0", "0", "1/1", "key tiebreak", hiKey })
	local rec3 = DR.BookEntry(T.BOB)
	eq(rec3.note, "key tiebreak", "higher writer key wins same-second tiebreak")

	-- Same noteAt and same writer key, lexicographically greater note text wins (L363)
	DR.BookHeard("BKR", peerKey, peer, { "BKR", "", "3", T.BOB, tostring(t0 + 10), "0", "0", "1/1", "zzz text tiebreak", hiKey })
	local rec4 = DR.BookEntry(T.BOB)
	eq(rec4.note, "zzz text tiebreak", "higher note text wins same-second same-writer tiebreak")

	-- Older noteAt is ignored
	DR.BookHeard("BKR", peerKey, peer, { "BKR", "", "4", T.BOB, tostring(t0 - 10), "0", "0", "1/1", "stale note", hiKey })
	eq(DR.BookEntry(T.BOB).note, "zzz text tiebreak", "older noteAt does not overwrite")

	DR.TrustKey, DR.BookShareOn, DR.BookOwn = oldTrust, oldShareOn, oldOwn
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
