local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, AKEY = "Testchar", "anita lift"

local function setup()
	local w = T.newWorld()
	local c = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "WARLOCK" })
	local Mod = c.W.Mod("Net.RingRider")
	return w, c, Mod
end

test("ring_sync_note: nil or unknown key is ignored without changing counters", function()
	local w, _, Mod = setup()
	local beforeUnread = Mod.L.st.syncUnread
	local beforeRead = Mod.L.st.syncRead
	Mod.syncNote(nil, "t1", 3, 1, 2)
	Mod.syncNote(AKEY, "t1", 3, 1, 2)
	eq(Mod.L.st.syncUnread, beforeUnread, "syncUnread unchanged")
	eq(Mod.L.st.syncRead, beforeRead, "syncRead unchanged")
	T.clean(w)
end)

test("ring_sync_note: matching token accumulates unread and read, coercing nil and strings", function()
	local w, _, Mod = setup()
	local s = { tok = "t1", tab = { row1 = true } }
	Mod.L.sync[AKEY] = s
	local beforeUnread = Mod.L.st.syncUnread
	local beforeRead = Mod.L.st.syncRead
	Mod.syncNote(AKEY, "t1", nil, nil, "4")
	eq(Mod.L.st.syncUnread, beforeUnread, "nil unread treated as 0")
	eq(Mod.L.st.syncRead, beforeRead + 4, "string read coerced and added")
	eq(Mod.L.sync[AKEY], s, "sync entry kept when unread and bad are 0")
	T.clean(w)
end)

test("ring_sync_note: mismatched token with unread > 0 schedules home.syncAt once", function()
	local w, _, Mod = setup()
	Mod.L.sync[AKEY] = { tok = "t1", tab = {} }
	Mod.L.home = { key = AKEY, syncAt = nil }
	Mod.syncNote(AKEY, "old-tok", 2, 0, 1)
	local scheduled = Mod.L.home.syncAt
	ok(scheduled ~= nil, "home.syncAt scheduled on mismatched token with unread > 0")
	Mod.syncNote(AKEY, "old-tok", 3, 0, 0)
	eq(Mod.L.home.syncAt, scheduled, "existing home.syncAt is not overwritten")
	T.clean(w)
end)
