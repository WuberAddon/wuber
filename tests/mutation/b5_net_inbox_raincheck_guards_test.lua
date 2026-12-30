-- Mutation run guards for Wuber/Net/Inbox.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(name, spot)
	local w = T.newWorld()
	local c = T.rider(w, name or T.BEA, { spot = spot or "Orgrimmar", class = "MAGE" })
	T.settle(w)
	return w, c, c.W
end

---------------------------------------------------------------------------
-- Wuber/Net/Inbox.lua guards
---------------------------------------------------------------------------

-- guards Wuber/Net/Inbox.lua:52 (drop statement: community channel own echo does not update comm.echoAt)
-- guards Wuber/Net/Inbox.lua:69 (drop statement: community channel peer message does not update comm.othersAt)
-- guards Wuber/Net/Inbox.lua:70 (drop statement: community channel peer message does not increment comm.heard)
test("mutation b5 net inbox: community channel updates comm.echoAt on own echo and comm.othersAt/heard on peer", function()
	local w, c, W = setupClient()
	local comm = W.Mod("Net.Community").comm
	local origIsComm = W.IsCommunityChannel
	W.IsCommunityChannel = function() return true end
	comm.echoAt, comm.othersAt, comm.heard = nil, nil, 0
	-- Own echo over community channel
	c:fire("CHAT_MSG_ADDON", W.PREFIX, "Q~1~1", "CHANNEL", W.Me(), nil, nil, 9, "CommChan")
	ok(comm.echoAt ~= nil, "comm.echoAt set on own echo")
	-- Peer message over community channel
	c:fire("CHAT_MSG_ADDON", W.PREFIX, "Q~1~1", "CHANNEL", T.ANITA, nil, nil, 9, "CommChan")
	W.IsCommunityChannel = origIsComm
	ok(comm.othersAt ~= nil, "comm.othersAt set on peer message")
	eq(comm.heard, 1, "comm.heard incremented on peer message")
	T.clean(w)
end)

-- guards Wuber/Net/Inbox.lua:142 (swap or->and: CHAT_MSG_WHISPER WTB summon from self is accepted)
-- guards Wuber/Net/Inbox.lua:144 (local value -> nil: CHAT_MSG_WHISPER ignores recent lastR[key])
-- guards Wuber/Net/Inbox.lua:145 (cmp <->>=: CHAT_MSG_WHISPER drops when lastR is old or accepts when recent)
-- guards Wuber/Net/Inbox.lua:147 (cmp ==->~=: CHAT_MSG_WHISPER duplicates rider already in W.incoming)
test("mutation b5 net inbox: CHAT_MSG_WHISPER WTB skips self, recent lastR, and existing incoming rider", function()
	local w, d, W = setupClient(T.ANITA, "Orgrimmar")
	local origBeacon = W.DriverBeacon
	W.DriverBeacon = function() return { dest = "Ratchet", mapID = 1413, price = 5000, service = "Test", state = "open", team = "1", seats = 1 } end
	local lastR = W.Mod("Net.Requests").lastR
	-- 1. Self whisper and invalid-key sender must be ignored
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 50s", T.ANITA)
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 50s", "---")
	w:advance(3)
	eq(#W.incoming, 0, "self and invalid-key WTB whisper ignored")
	-- 2. Recent lastR[key] (< 30s) must be ignored
	lastR["dan miller"] = W.Now()
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 50s", "Dan Miller")
	w:advance(3)
	eq(#W.incoming, 0, "WTB whisper within 30s of R ignored")
	-- 3. Old lastR[key] (>= 30s) must be accepted
	w:advance(35)
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 50s", "Dan Miller")
	w:advance(3)
	eq(#W.incoming, 1, "WTB whisper after 30s accepted")
	local firstId = W.incoming[1].id
	-- 4. Already in W.incoming must not replace/duplicate even after lastR expires
	w:advance(5)
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 50s", "Dan Miller")
	w:advance(3)
	eq(#W.incoming, 1, "WTB whisper for existing incoming rider not duplicated")
	eq(W.incoming[1].id, firstId, "existing incoming ride id preserved")
	W.DriverBeacon = origBeacon
	T.clean(w)
end)

-- guards Wuber/Net/Inbox.lua:160 (cmp ==->~=: non-PASSWORD_CHANGED notice clears channelPassword or PASSWORD_CHANGED ignored)
test("mutation b5 net inbox: CHAT_MSG_CHANNEL_NOTICE_USER clears channelPassword only on PASSWORD_CHANGED", function()
	local w, c, W = setupClient()
	local BaseMod = W.Mod("Net.Base")
	local calls = {}
	local origCP = BaseMod.channelPassword
	BaseMod.channelPassword = function(v) calls[#calls + 1] = v end
	-- WRONG_PASSWORD or other kind must not clear password
	c:fire("CHAT_MSG_CHANNEL_NOTICE_USER", "OWNER_CHANGED", nil, nil, W.CHANNEL, "Dan Miller", nil, nil, nil, W.CHANNEL)
	eq(#calls, 0, "non-PASSWORD_CHANGED does not call channelPassword")
	c:fire("CHAT_MSG_CHANNEL_NOTICE_USER", "PASSWORD_CHANGED", nil, nil, W.CHANNEL, "Dan Miller", nil, nil, nil, W.CHANNEL)
	BaseMod.channelPassword = origCP
	eq(#calls, 1, "PASSWORD_CHANGED calls channelPassword")
	eq(calls[1], false, "channelPassword called with false")
	T.clean(w)
end)

-- guards Wuber/Net/Inbox.lua:185 (swap and->or: CLUB_ADDED calls CommunityCheck when comm.startAt is nil)
-- guards Wuber/Net/Inbox.lua:186 (drop statement: CLUB_ADDED does not fire COMMUNITY)
test("mutation b5 net inbox: CLUB_ADDED fires COMMUNITY and guards CommunityCheck with comm.startAt", function()
	local w, c, W = setupClient()
	local comm = W.Mod("Net.Community").comm
	local origCheck = W.CommunityCheck
	local checked, fired = 0, 0
	W.CommunityCheck = function() checked = checked + 1 end
	W.Listen("COMMUNITY", function() fired = fired + 1 end)
	comm.startAt = nil
	c:fire("CLUB_ADDED")
	W.CommunityCheck = origCheck
	eq(checked, 0, "CommunityCheck not called when comm.startAt is nil")
	eq(fired, 1, "COMMUNITY fired on CLUB_ADDED")
	T.clean(w)
end)

