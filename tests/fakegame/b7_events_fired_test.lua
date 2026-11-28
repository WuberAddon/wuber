-- Tests: every event in H.KNOWN_EVENTS that Wuber listens to fires its handler when fired through the fake.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- Minimal valid arguments for events whose handlers expect non-nil parameters.
local ARGS = {
	ADDON_LOADED = { "Wuber" },
	CHAT_MSG_ADDON = { "WUBER", "PING", "WHISPER", "Mia Runner" },
	CHAT_MSG_CHANNEL = { "hello", "Mia Runner", "", "", "", "", 0, 1, "General" },
	CHAT_MSG_CHANNEL_NOTICE = { "YOU_JOINED", "", "", "", "", "", 0, 1, "General" },
	CHAT_MSG_CHANNEL_NOTICE_USER = { "OWNER_CHANGED", "Mia Runner", "", "", "", "", 0, 1, "General" },
	CHAT_MSG_GUILD = { "hello", "Mia Runner" },
	CHAT_MSG_PARTY = { "hello", "Mia Runner" },
	CHAT_MSG_PARTY_LEADER = { "hello", "Mia Runner" },
	CHAT_MSG_RAID = { "hello", "Mia Runner" },
	CHAT_MSG_RAID_LEADER = { "hello", "Mia Runner" },
	CHAT_MSG_SAY = { "hello", "Mia Runner" },
	CHAT_MSG_SYSTEM = { "Mia Runner joins the party." },
	CHAT_MSG_WHISPER = { "summon please", "Mia Runner" },
	CHAT_MSG_WHISPER_INFORM = { "on my way", "Mia Runner" },
	CHAT_MSG_YELL = { "hello", "Mia Runner" },
	NAME_PLATE_UNIT_ADDED = { "nameplate1" },
	NAME_PLATE_UNIT_REMOVED = { "nameplate1" },
	PARTY_INVITE_REQUEST = { "Mia Runner" },
	TRADE_ACCEPT_UPDATE = { 0, 0 },
	UI_ERROR_MESSAGE = { 1, "Test error" },
	UI_INFO_MESSAGE = { 1, "Test info" },
	UNIT_SPELLCAST_CHANNEL_START = { "player", "cast1", 698 },
	UNIT_SPELLCAST_CHANNEL_STOP = { "player", "cast1", 698 },
	UNIT_SPELLCAST_FAILED = { "player", "cast1", 698 },
	UNIT_SPELLCAST_INTERRUPTED = { "player", "cast1", 698 },
	UNIT_SPELLCAST_SENT = { "player", "target", "cast1", 698 },
	UNIT_SPELLCAST_START = { "player", "cast1", 698 },
	UNIT_SPELLCAST_SUCCEEDED = { "player", "cast1", 698 },
}

test("fakegame b7: every H.KNOWN_EVENTS event Wuber listens to runs its handler when fired", function()
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)

	local known = {}
	for ev in pairs(H.KNOWN_EVENTS) do known[#known + 1] = ev end
	table.sort(known)

	local listened, notListened = {}, {}
	local listenersByEvent = {}
	for _, ev in ipairs(known) do
		local frames = {}
		for _, f in ipairs(c.frames) do
			if f.IsEventRegistered and f:IsEventRegistered(ev) then
				frames[#frames + 1] = f
			end
		end
		if #frames > 0 then
			listened[#listened + 1] = ev
			listenersByEvent[ev] = frames
		else
			notListened[#notListened + 1] = ev
		end
	end

	ok(#listened > 30, "Wuber listens to >30 H.KNOWN_EVENTS (got " .. #listened .. ")")
	ok(#notListened > 0, "some H.KNOWN_EVENTS are not listened to by Wuber (" .. #notListened .. ")")

	local fired = {}
	local hooked = {}
	for _, frames in pairs(listenersByEvent) do
		for _, f in ipairs(frames) do
			if not hooked[f] then
				hooked[f] = true
				f:HookScript("OnEvent", function(_, ev)
					fired[ev] = (fired[ev] or 0) + 1
				end)
			end
		end
	end

	local err0 = #w.errors
	for _, ev in ipairs(listened) do
		local a = ARGS[ev]
		if a then
			c:fire(ev, unpack(a))
		else
			c:fire(ev)
		end
	end

	local missed = {}
	for _, ev in ipairs(listened) do
		if (fired[ev] or 0) < 1 then missed[#missed + 1] = ev end
	end
	eq(#missed, 0, "all listened H.KNOWN_EVENTS fired their handler (missed: " .. table.concat(missed, ", ") .. ")")
	eq(#w.errors, err0, "no Lua errors firing listened events: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
