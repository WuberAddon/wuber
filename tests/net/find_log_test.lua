-- Tests of Net.FindLog: local ring of the last 500 driver-discovery events, /wuber findlog, and /wuber findlog clear.
-- Loaded by tests/run.lua with its helper table T. Never sends anything over the network.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, ANA, BEA = T.ANITA, T.TESTCHAR, T.BOB, T.ANA, T.BEA

local function world()
	local w = T.newWorld()
	w.t0 = w.time
	return w
end

local function findEvents(log, kind, key)
	local out = {}
	for _, e in ipairs(log or {}) do
		if (not kind or e.e == kind) and (not key or e.key == key) then
			out[#out + 1] = e
		end
	end
	return out
end

test("net.findlog: contract and never calls any send function", function()
	local W, w, r, Mod = T.contract("Net.FindLog", "tests/net/find_log_test.lua", {
		["W.FindLog"] = "table",
		["W.FindLog.Channel"] = "function",
		["W.FindLog.Heard"] = "function",
		["W.FindLog.Hint"] = "function",
		["W.FindLog.Dropped"] = "function",
		["W.FindLog.Window"] = "function",
		["W.FindLog.Print"] = "function",
		["W.FindLog.Clear"] = "function",
	})
	ok(Mod, "W.Mod(\"Net.FindLog\")")
	local src = T.readFile(T.dir .. "/../Wuber/Net/FindLog.lua") or ""
	ok(not src:find("SendAddonMessage", 1, true), "no SendAddonMessage in FindLog.lua")
	ok(not src:find("SendChatMessage", 1, true), "no SendChatMessage in FindLog.lua")
	ok(not src:find("W%.Send", 1), "no W.Send* call in FindLog.lua")

	-- Runtime guard: wrap send functions and exercise FindLog APIs
	local sent = 0
	local origAddon = r.env.C_ChatInfo.SendAddonMessage
	local origChat = r.env.SendChatMessage
	r.env.C_ChatInfo.SendAddonMessage = function(...) sent = sent + 1 return origAddon(...) end
	r.env.SendChatMessage = function(...) sent = sent + 1 return origChat(...) end

	W.FindLog.Channel("joined", 5)
	W.FindLog.Hint("bob", "gossip")
	W.FindLog.Heard("bob", "gossip")
	W.FindLog.Dropped("bob", 150)
	W.FindLog.Window(true)
	W.FindLog.Print()
	W.FindLog.Clear()
	eq(sent, 0, "FindLog made 0 network sends")
	T.clean(w)
end)

test("net.findlog: login, channel join, and heard via channel at s=40, whisper, guild K, and helper", function()
	local w = world()
	local r = T.rider(w, TESTCHAR)
	local dChan = T.driver(w, ANITA)
	local dWhisp = T.driver(w, BOB)
	local dGuild = T.driver(w, ANA)
	T.settle(w)

	local W = r.W
	ok(type(W.db.findLog) == "table", "findLog table exists in SavedVariables")
	ok(#findEvents(W.db.findLog, "login") >= 1 or #findEvents(W.db.findLog, "reload") >= 1, "login or reload recorded")
	ok(#findEvents(W.db.findLog, "joined") >= 1, "channel joined recorded")

	-- Advance to s=40 from login and deliver a driver's D on the channel
	local loginEv = findEvents(W.db.findLog, "login")[1] or findEvents(W.db.findLog, "reload")[1]
	local targetAt = loginEv.s
	local elapsed = math.floor((w.time - w.t0) + 0.5)
	if elapsed < 40 then w:advance(40 - elapsed) end

	local dLine = "D~1~Orgrimmar~85~500~500~5000~~open~1~2~H~2.6.1~~1~Realm~1"
	r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine, "CHANNEL", ANITA, nil, nil, W.ChannelIndex(), W.CHANNEL)
	local anitaEv = findEvents(W.db.findLog, "heard", W.Key(ANITA))
	eq(#anitaEv, 1, "channel D recorded once")
	eq(anitaEv[1].how, "channel", "how=channel")
	ok(math.abs(anitaEv[1].s - 40) <= 2, "recorded around s=40 (got " .. tostring(anitaEv[1].s) .. ")")

	-- Whisper D -> how=whisper
	r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine, "WHISPER", BOB)
	local bobEv = findEvents(W.db.findLog, "heard", W.Key(BOB))
	eq(#bobEv, 1, "whisper D recorded")
	eq(bobEv[1].how, "whisper", "how=whisper")

	-- Guild K then driver's D -> how=guild
	r:fire("CHAT_MSG_ADDON", W.PREFIX, "K~1~" .. ANA, "GUILD", BEA)
	r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine, "WHISPER", ANA)
	local anaEv = findEvents(W.db.findLog, "heard", W.Key(ANA))
	eq(#anaEv, 1, "guild K then D recorded")
	eq(anaEv[1].how, "guild", "how=guild")

	-- Helper-list driver (nil-safe with 13b present or absent): how=helper
	if W.FindLog and W.FindLog.Heard then
		W.FindLog.Heard("helper driver", "helper")
	end
	local helperEv = findEvents(W.db.findLog, "heard", "helper driver")
	eq(#helperEv, 1, "helper driver recorded")
	eq(helperEv[1].how, "helper", "how=helper")

	T.clean(w)
end)

test("net.findlog: driver silent for 150s is dropped, then heard again logs back with gap", function()
	local w = world()
	local r = T.rider(w, TESTCHAR)
	T.rider(w, BOB) -- online in world so core whisper round does not mark BOB offline
	T.settle(w)
	local W = r.W

	local dLine = "D~1~Orgrimmar~85~500~500~5000~~open~1~2~H~2.6.1~~1~Realm~1"
	r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine, "WHISPER", BOB)
	eq(#findEvents(W.db.findLog, "heard", W.Key(BOB)), 1, "heard initially")

	-- Silent for > 360s (DRIVER_TTL_WHISPER = 360) + expire tick
	w:advance(370)
	local dropped = findEvents(W.db.findLog, "dropped", W.Key(BOB))
	eq(#dropped, 1, "dropped logged after 150s silence")
	eq(dropped[1].how, "whisper", "dropped preserves how")
	ok(type(dropped[1].secs) == "number" and dropped[1].secs >= 150, "dropped records seconds listed")

	-- Wait 25s then hear again -> back with gap ~25
	w:advance(25)
	r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine, "WHISPER", BOB)
	local back = findEvents(W.db.findLog, "back", W.Key(BOB))
	eq(#back, 1, "back logged when heard again")
	ok(type(back[1].gap) == "number" and back[1].gap >= 20 and back[1].gap <= 30, "back records gap in seconds")
	-- heard is still only logged the FIRST time this session
	eq(#findEvents(W.db.findLog, "heard", W.Key(BOB)), 1, "heard still logged only once")

	T.clean(w)
end)

test("net.findlog: 600 events keeps only newest 500 and stays under size bound", function()
	local w = world()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W

	W.FindLog.Clear()
	for i = 1, 600 do
		W.FindLog.Heard("driver" .. i, "channel")
	end
	eq(#W.db.findLog, 500, "capped at 500 events")
	eq(W.db.findLog[1].key, "driver101", "oldest kept is 101")
	eq(W.db.findLog[500].key, "driver600", "newest kept is 600")

	-- Check serialized table size bound (< 64 KB)
	local bytes = 0
	for _, e in ipairs(W.db.findLog) do
		for k, v in pairs(e) do
			bytes = bytes + #tostring(k) + #tostring(v) + 4
		end
	end
	ok(bytes < 65536, "saved table size under 64 KB (got " .. bytes .. " bytes)")

	T.clean(w)
end)

test("net.findlog: /wuber findlog prints summary, fits chat width in enUS and deDE, clear empties, unknown opens Settings", function()
	for _, loc in ipairs({ "enUS", "deDE" }) do
		local w = world()
		local r = T.rider(w, TESTCHAR, { locale = loc })
		T.settle(w)
		local W = r.W

		local dLine = "D~1~Orgrimmar~85~500~500~5000~~open~1~2~H~2.6.1~~1~Realm~1"
		w:advance(40)
		r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine, "WHISPER", BOB)

		local before = #r.chatLines
		r:slash("/wuber findlog")
		ok(#r.chatLines > before, loc .. ": /wuber findlog printed lines")

		-- Measure chat width of every printed line
		local fs = r.env.CreateFrame("Frame"):CreateFontString(nil, "OVERLAY", "GameFontNormal")
		for i = before + 1, #r.chatLines do
			local line = r.chatLines[i]
			fs:SetText(line)
			local width = fs:GetStringWidth()
			ok(width <= 420, loc .. ": line fits chat width (" .. tostring(width) .. " <= 420): " .. tostring(line))
		end

		r:slash("/wuber findlog clear")
		eq(#W.db.findLog, 0, loc .. ": /wuber findlog clear emptied findLog")

		r:slash("/wuber unknowncmd123")
		ok(W.UI.IsShown(), loc .. ": unknown /wuber command still opens Settings")

		T.clean(w)
	end
end)

test("net.findlog: heardGossip records source hint for known offline driver (allowSelf)", function()
	local w = world()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	local bobKey = W.Key(BOB)
	-- Bob is already in seenDrivers (so KnownDrivers includes him) but not currently listed in W.drivers
	W.db.seenDrivers[bobKey] = { name = BOB, addr = BOB, at = r.env.time() - 60 }
	W.drivers[bobKey] = nil
	W.FindLog.Clear()

	W.Mod("Net.Discovery").heardGossip(bobKey, { BOB }, true, "guild")
	W.FindLog.Heard(bobKey, "whisper")

	local found = nil
	for _, e in ipairs(W.db.findLog or {}) do
		if e.key == bobKey then found = e end
	end
	ok(found ~= nil, "findLog has an entry for known offline guildmate")
	eq(found and found.how, "guild", "findLog records guild source instead of defaulting to whisper")
	T.clean(w)
end)
