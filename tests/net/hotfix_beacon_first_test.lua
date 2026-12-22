-- Tests for 2.6.3 fix step 01: channel beacon is never kept waiting by whispers,
-- and send-result counter in W.net.results.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB = T.ANITA, T.BOB

local function channelMsgs(w, from, kind)
	local out = {}
	local pat = "^" .. kind .. "~"
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.prefix == "WUBER" and e.chatType == "CHANNEL" and e.text and e.text:find(pat) then
			out[#out + 1] = e
		end
	end
	return out
end

local function sentBy(w, from)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.prefix == "WUBER" then n = n + 1 end
	end
	return n
end

local function floodQs(w, d, seconds, perSec, prefix)
	local id = 0
	for s = 1, seconds do
		for _ = 1, perSec do
			id = id + 1
			local name = (prefix or "QBot") .. id
			w:addBot(name)
			w:inject(name, "Q~1~0", "WHISPER", d)
		end
		w:advance(1)
	end
end

test("hotfix 01: open driver under 10 Q/s whisper flood sends channel D beacons on time without blowing budget", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(1)
	local mark = #w.addonLog
	local baseSent = sentBy(w, ANITA)

	floodQs(w, d, 220, 10, "FloodA")

	local ds = {}
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ANITA and e.prefix == "WUBER" and e.chatType == "CHANNEL" and e.text and e.text:find("^D~") then
			ds[#ds + 1] = e
		end
	end
	ok(#ds >= 3, "at least 3 channel D beacons sent in 220 s under whisper flood (got " .. #ds .. ")")
	for i = 2, #ds do
		local gap = ds[i].at - ds[i - 1].at
		ok(gap <= 75, "beacon gap <= 75 s (got " .. string.format("%.1f", gap) .. " s)")
	end
	local totalSent = sentBy(w, ANITA) - baseSent
	ok(totalSent <= 230, "220 s send count does not exceed outbox budget (got " .. totalSent .. ")")
	T.clean(w)
end)

test("hotfix 01: stopping driving under queued fallback whispers sends channel X within 5 s", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	w:addBot(BOB, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d)
	w:advance(1)
	local TM = d.W.Mod("Net.Transport")
	d.chatLock = true
	for i = 1, 10 do
		eq(TM.enqueue("WHISPER", BOB, "D", "D~1~fb" .. i, nil), true, "fallback " .. i .. " queued")
	end
	local mark = #w.addonLog
	local tStop = w.time
	d.W.SetDriving(false)
	d.chatLock = false
	w:advance(5)
	local xs = {}
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ANITA and e.prefix == "WUBER" and e.chatType == "CHANNEL" and e.text and e.text:find("^X~") then
			xs[#xs + 1] = e
		end
	end
	ok(#xs >= 1, "channel X sent within 5 s under queued fallback whispers")
	if xs[1] then
		ok(xs[1].at - tStop <= 5, "channel X delay <= 5 s (got " .. string.format("%.2f", xs[1].at - tStop) .. " s)")
	end
	T.clean(w)
end)

test("hotfix 01: with no whispers, channel beacons keep 50-70 s cadence", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(1)
	local mark = #w.addonLog
	w:advance(220)
	local ds = {}
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ANITA and e.prefix == "WUBER" and e.chatType == "CHANNEL" and e.text and e.text:find("^D~") then
			ds[#ds + 1] = e
		end
	end
	ok(#ds >= 3, "at least 3 beacons in 220 s with no whispers (got " .. #ds .. ")")
	for i = 2, #ds do
		local gap = ds[i].at - ds[i - 1].at
		ok(gap >= 50 and gap <= 70, "quiet beacon gap is 50-70 s (got " .. string.format("%.1f", gap) .. " s)")
	end
	T.clean(w)
end)

test("hotfix 01: ride whisper S goes first, channel beacon second, fallback whispers after", function()
	local w = T.newWorld()
	local r = T.rider(w, ANITA)
	w:addBot(BOB, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(5)
	local TM = r.W.Mod("Net.Transport")
	r.chatLock = true
	for i = 1, 10 do
		eq(TM.enqueue("WHISPER", BOB, "D", "D~1~fb" .. i, nil), true, "fallback whisper " .. i .. " queued")
	end
	eq(r.W.SendChannel("D", "Orgrimmar", 1454, 1, 0, 0, 0, "open"), true, "channel D queued")
	eq(r.W.SendTo(BOB, "S", "ride1"), true, "ride whisper S queued")

	local mark = #w.addonLog
	r.chatLock = false
	w:advance(20)
	local sent = {}
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ANITA and e.prefix == "WUBER" then sent[#sent + 1] = e end
	end
	ok(#sent >= 12, "all 12 messages sent (got " .. #sent .. ")")
	ok(sent[1] and sent[1].chatType == "WHISPER" and sent[1].text:find("^S~"), "ride whisper S went first")
	ok(sent[2] and sent[2].chatType == "CHANNEL" and sent[2].text:find("^D~"), "channel D beacon went second")
	ok(sent[3] and sent[3].chatType == "WHISPER" and sent[3].text:find("^D~"), "fallback whisper went third")
	T.clean(w)
end)

test("hotfix 01: channel beacon is not dropped when 12 fallback whispers are queued", function()
	local w = T.newWorld()
	local r = T.rider(w, ANITA)
	w:addBot(BOB, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(5)
	local TM = r.W.Mod("Net.Transport")
	r.chatLock = true
	for i = 1, 12 do
		eq(TM.enqueue("WHISPER", BOB, "K", "K~1~k" .. i, nil), true, "fallback K " .. i .. " queued")
	end
	eq(TM.enqueue("WHISPER", BOB, "K", "K~1~k13", nil), false, "13th fallback whisper dropped at MAX_LOW")
	eq(r.W.SendChannel("D", "Orgrimmar", 1454, 1, 0, 0, 0, "open"), true, "channel D beacon is never dropped for crowding")
	eq(r.W.SendChannel("X"), true, "channel X beacon is never dropped for crowding")
	T.clean(w)
end)

test("hotfix 01: W.net.results counts send results including throttle 3, error, and extra chat types without altering sends", function()
	local w = T.newWorld()
	local r = T.rider(w, ANITA)
	w:addBot(BOB, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(5)

	r.W.net.results = { CHANNEL = {}, WHISPER = {} }
	eq(r.W.SendChannel("D", "Orgrimmar", 1454, 1, 0, 0, 0, "open"), true, "channel D queued")
	eq(r.W.SendTo(BOB, "S", "w1"), true, "whisper 1 queued")
	eq(r.W.SendTo(BOB, "S", "w2"), true, "whisper 2 queued")
	w:advance(5)
	eq(r.W.net.results.CHANNEL["0"], 1, "one channel send counted under 0")
	eq(r.W.net.results.WHISPER["0"], 2, "two whisper sends counted under 0")

	local realSend = r.env.C_ChatInfo.SendAddonMessage
	local calls = 0
	r.env.C_ChatInfo.SendAddonMessage = function(prefix, text, chatType, target)
		calls = calls + 1
		if calls == 1 then return 3 end
		return realSend(prefix, text, chatType, target)
	end
	local mark = #w.addonLog
	eq(r.W.SendTo(BOB, "S", "w3"), true, "throttled whisper queued")
	w:advance(5)
	eq(r.W.net.results.WHISPER["3"], 1, "throttled result 3 counted under '3'")
	eq(r.W.net.results.WHISPER["0"], 3, "retried whisper succeeded and counted under '0'")
	local w3Sent = false
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ANITA and e.text and e.text:find("w3", 1, true) then w3Sent = true end
	end
	ok(w3Sent, "throttled message was still sent later")

	-- Extra chat type gets its own row on first use; false return counts under "false", pcall error counts under "error"
	r.env.C_ChatInfo.SendAddonMessage = function() return false end
	local TM = r.W.Mod("Net.Transport")
	eq(TM.enqueue("GUILD", nil, "Q", "Q~1~0", nil), true, "guild false-return message queued")
	w:advance(1)
	ok(type(r.W.net.results.GUILD) == "table", "unlisted chat type gets its own row")
	eq(r.W.net.results.GUILD["false"], 1, "false return counted under 'false'")

	r.env.C_ChatInfo.SendAddonMessage = function() error("boom") end
	eq(TM.enqueue("GUILD", nil, "Q", "Q~1~0", nil), true, "guild error message queued")
	w:advance(1)
	eq(r.W.net.results.GUILD["error"], 1, "pcall error counted under 'error'")
	r.env.C_ChatInfo.SendAddonMessage = realSend
	T.clean(w)
end)

test("hotfix 01 (a): rider keeps flooded driver listed without a single gap for 10 simulated minutes", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	local r = T.rider(w, BOB)
	T.settle(w)
	T.goOnline(d)
	w:advance(2)
	ok(r.W.drivers[r.W.Key(ANITA)] ~= nil, "rider sees driver initially")

	local gaps = 0
	for s = 1, 600 do
		for k = 1, 10 do
			local name = "RFlood" .. ((s - 1) * 10 + k)
			w:addBot(name)
			w:inject(name, "Q~1~0", "WHISPER", d)
		end
		w:advance(1)
		if not r.W.drivers[r.W.Key(ANITA)] then gaps = gaps + 1 end
	end
	eq(gaps, 0, "driver stayed listed on rider for all 600 s with 0 gaps")
	T.clean(w)
end)

test("hotfix 01 (b): driver who goes busy, mid-summon, or back to open stays listed with the right status", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	local r = T.rider(w, BOB)
	T.settle(w)
	T.goOnline(d)
	w:advance(2)
	local key = r.W.Key(ANITA)
	ok(r.W.drivers[key] ~= nil, "driver listed")
	eq(r.W.drivers[key].state, "open", "initial state is open")

	d.W.Drive.SetOpt("takeNextRider", false) -- (off, one ride makes a driver busy)
	local origBusy = d.W.Drive.Busy
	d.W.Drive.Busy = function() return true end
	d.W.SendBeacon()
	w:advance(6)
	ok(r.W.drivers[key] ~= nil, "driver still listed while busy")
	eq(r.W.drivers[key].state, "busy", "state updated to busy")

	d.W.Drive.Busy = origBusy
	d.W.SendBeacon()
	w:advance(6)
	ok(r.W.drivers[key] ~= nil, "driver still listed when back to open")
	eq(r.W.drivers[key].state, "open", "state updated to open")
	T.clean(w)
end)

test("hotfix 01 (c): rider keeps channel driver past 1 missed beacon and drops after 150 s silence", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	local r = T.rider(w, BOB)
	T.settle(w)
	T.goOnline(d)
	w:advance(2)
	local key = r.W.Key(ANITA)
	ok(r.W.drivers[key] ~= nil, "driver listed")

	-- Silence the driver by isolating her channel (no X sent)
	w:splitChannel(d, "silent")
	w:advance(100)
	ok(r.W.drivers[key] ~= nil, "driver still listed after 100 s (1 missed beacon)")
	w:advance(60)
	eq(r.W.drivers[key], nil, "driver dropped after 150 s+ silence")
	T.clean(w)
end)
