-- Tests for Net helpers that had no test of their own. Loaded by tests/run.lua (this folder is found by itself).

do
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local RR = c.W.Mod("Net.RingRider")
	local changed = 0
	local origChanged = c.W.DriversChanged
	c.W.DriversChanged = function(...)
		changed = changed + 1
		if origChanged then return origChanged(...) end
	end
	return w, c, RR, function() return changed end
end

test("heardAdvert: clears told and notifies when driver has told", function()
	local w, c, RR, changes = setup()
	c.W.drivers["Anita Lift"] = { name = "Anita Lift", told = {} }
	RR.heardAdvert("Anita Lift")
	eq(changes(), 1, "DriversChanged called once")
	local d = c.W.drivers["Anita Lift"]
	ok(not d or not d.told, "told state cleared")
	T.clean(w)
end)

test("heardAdvert: no-op when driver has no told", function()
	local w, c, RR, changes = setup()
	c.W.drivers["Anita Lift"] = { name = "Anita Lift" }
	RR.heardAdvert("Anita Lift")
	eq(changes(), 0, "DriversChanged not called")
	ok(c.W.drivers["Anita Lift"] ~= nil, "driver entry kept")
	T.clean(w)
end)

test("heardAdvert: ignores nil and missing keys", function()
	local w, _, RR, changes = setup()
	RR.heardAdvert(nil)
	RR.heardAdvert("Missing Driver")
	eq(changes(), 0, "DriversChanged not called for nil or missing key")
	T.clean(w)
end)
end

do
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function countKeys(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

local function stubUnits(c, units)
	local orig = c.W.UnitName
	c.W.UnitName = function(unit)
		if units[unit] ~= nil then return units[unit] end
		return orig(unit)
	end
end

test("GroupKeys: returns empty table when solo", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local got = c.W.GroupKeys()
	eq(countKeys(got), 0, "solo player has no group keys")
	T.clean(w)
end)

test("GroupKeys: collects party members and skips except", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	stubUnits(c, {
		party1 = "Testchar",
		party2 = "Bess Driver",
	})

	local all = c.W.GroupKeys()
	eq(countKeys(all), 2, "both party members included when except is nil")
	ok(all[c.W.Key("Testchar")], "party1 key present")
	ok(all[c.W.Key("Bess Driver")], "party2 key present")

	local filtered = c.W.GroupKeys(c.W.Key("Testchar"))
	eq(countKeys(filtered), 1, "excluded party member omitted")
	ok(not filtered[c.W.Key("Testchar")], "except key absent")
	ok(filtered[c.W.Key("Bess Driver")], "non-excluded party member kept")
	T.clean(w)
end)

test("GroupKeys: collects raid members while excluding self and except", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	stubUnits(c, {
		raid1 = "Anita Lift",
		raid2 = "Testchar",
		raid3 = "Carl Rider",
	})

	local got = c.W.GroupKeys(c.W.Key("Carl Rider"))
	eq(countKeys(got), 1, "only non-self, non-excluded raid member included")
	ok(got[c.W.Key("Testchar")], "other raid member included")
	ok(not got[c.W.Key("Anita Lift")], "self excluded from raid keys")
	ok(not got[c.W.Key("Carl Rider")], "except key excluded from raid keys")
	T.clean(w)
end)
end

do
-- W.ValidBadge (Wuber/Net/Base.lua): validates and normalises badge IDs against W.BADGE_BY_ID, returning "" for anything invalid.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	return w, c.W
end

test("ValidBadge: accepts known badge IDs and normalises case", function()
	local w, W = setup()
	local id = next(W.BADGE_BY_ID)
	ok(id ~= nil, "BADGE_BY_ID has at least one entry")
	eq(W.ValidBadge(id), id, "exact badge id")
	eq(W.ValidBadge(id:upper()), id, "uppercase badge id is lowercased")
	T.clean(w)
end)

test("ValidBadge: returns empty string for unknown, empty, nil and non-string inputs", function()
	local w, W = setup()
	eq(W.ValidBadge("unknown_badge_xyz"), "", "unknown id")
	eq(W.ValidBadge(""), "", "empty string")
	eq(W.ValidBadge(nil), "", "nil input")
	eq(W.ValidBadge(123), "", "number input")
	eq(W.ValidBadge(true), "", "boolean input")
	eq(W.ValidBadge({}), "", "table input")
	T.clean(w)
end)
end

do
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("ChannelTestD returns false when not driving", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	local called = false
	c.W.SendChannelOn = function()
		called = true
		return true
	end
	eq(c.W.ChannelTestD("WuberTest"), false, "returns false when not driving")
	eq(called, false, "does not call SendChannelOn when not driving")
	T.clean(w)
end)

test("ChannelTestD forwards channel and D when driving and checks SendChannelOn result", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	c.W.SetDriving(true)

	c.W.SendChannelOn = nil
	eq(c.W.ChannelTestD("WuberTest"), false, "returns false when SendChannelOn is not a function")

	local gotName, gotTag, gotArgs
	c.W.SendChannelOn = function(name, tag, ...)
		gotName, gotTag, gotArgs = name, tag, { ... }
		return false
	end
	eq(c.W.ChannelTestD("WuberTest"), false, "returns false when SendChannelOn returns false")

	c.W.SendChannelOn = function(name, tag, ...)
		gotName, gotTag, gotArgs = name, tag, { ... }
		return true
	end
	eq(c.W.ChannelTestD("WuberTest"), true, "returns true when SendChannelOn returns true")
	eq(gotName, "WuberTest", "passes channel name")
	eq(gotTag, "D", "passes D tag")
	ok(#gotArgs > 0, "passes beacon args")

	T.clean(w)
end)
end

do
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("syncField returns nil when codes are off or key is not a string", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local R = c.W.Mod("Net.RingRider")
	local RL = c.W.Mod("Net.RingList")
	local real = RL.codesOn

	RL.codesOn = function() return false end
	eq(R.syncField("Anita Lift"), nil, "nil when codesOn is false")

	RL.codesOn = function() return true end
	eq(R.syncField(nil), nil, "nil key returns nil")
	eq(R.syncField(42), nil, "number key returns nil")
	eq(R.syncField({}), nil, "table key returns nil")
	eq(R.syncField(true), nil, "boolean key returns nil")

	RL.codesOn = real
	T.clean(w)
end)

test("syncField returns a stable string per key and distinct strings across keys", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local R = c.W.Mod("Net.RingRider")
	local RL = c.W.Mod("Net.RingList")
	local real = RL.codesOn
	RL.codesOn = function() return true end

	local a1 = R.syncField("Anita Lift")
	ok(type(a1) == "string" and #a1 > 0, "returns non-empty string for string key")

	w:advance(1)
	local a2 = R.syncField("Anita Lift")
	eq(a2, a1, "same key returns the same sync field")

	local b1 = R.syncField("Testchar")
	ok(type(b1) == "string" and #b1 > 0, "returns non-empty string for second key")
	ok(b1 ~= a1, "distinct keys get distinct sync fields")

	local e1 = R.syncField("")
	ok(type(e1) == "string" and #e1 > 0, "empty string key is accepted")

	RL.codesOn = real
	T.clean(w)
end)
end

do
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
end

do
local T = ...
local test, eq = T.test, T.eq
local TESTCHAR = T.TESTCHAR

test("mayLeaveAgain: allows two tries spaced apart, blocks immediate retry and third try, resets after window", function()
	local w = T.newWorld()
	local c = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "WARLOCK" })
	local Ch = c.W.Mod("Net.Channels")
	eq(Ch.mayLeaveAgain("TestChan"), true, "first leave allowed")
	eq(Ch.mayLeaveAgain("TestChan"), false, "immediate retry blocked")
	w:advance(300)
	eq(Ch.mayLeaveAgain("TestChan"), true, "second leave allowed after retry delay")
	w:advance(300)
	eq(Ch.mayLeaveAgain("TestChan"), false, "third leave blocked within window")
	w:advance(1800)
	eq(Ch.mayLeaveAgain("TestChan"), true, "leave allowed again after window expires")
	T.clean(w)
end)

test("mayLeaveAgain: case-insensitive per name and independent across names", function()
	local w = T.newWorld()
	local c = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "WARLOCK" })
	local Ch = c.W.Mod("Net.Channels")
	eq(Ch.mayLeaveAgain("AlphaChan"), true, "first name allowed")
	eq(Ch.mayLeaveAgain("alphachan"), false, "same name in different case shares cooldown")
	eq(Ch.mayLeaveAgain("BetaChan"), true, "different name is independent")
	T.clean(w)
end)

test("mayLeaveAgain: nil input is always allowed", function()
	local w = T.newWorld()
	local c = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "WARLOCK" })
	local Ch = c.W.Mod("Net.Channels")
	eq(Ch.mayLeaveAgain(nil), true, "nil name allowed first time")
	eq(Ch.mayLeaveAgain(nil), true, "nil name still allowed immediately")
	T.clean(w)
end)
end
