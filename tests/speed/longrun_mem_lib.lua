-- tests/speed/longrun_mem_lib.lua: shared 6-hour memory & churn simulation for Wuber 2.8.1.
-- Used by tests/speed/longrun_mem_*_test.lua (one file per role so CI shards run them in parallel).
-- Measures live Lua memory floor (collectgarbage("count") after full GC every 10 simulated minutes)
-- and exact idle garbage churn (KB/min with GC stopped for a 1-minute probe each interval).
-- Gates per role:
--   1. Floor growth from hour 1 (60 min) to hour 6 (360 min) < 1024 KB.
--   2. Mean idle garbage rate (hours 1..6) < 1100 KB/min (2.9.4 measured 1012 here, 2.9.5 1020; hosted runs read about 5 more).
local M = {}

M.FLOOR_GROWTH_LIMIT_KB = 1024
M.IDLE_RATE_LIMIT_KB_MIN = 1100
M.DEFAULT_TOTAL_MIN = tonumber(os.getenv("WUBER_LONGRUN_MINUTES") or "") or 360 -- 6 hours
M.INTERVAL_MIN = 10
M.RELOAD_AT_MIN = 181 -- hour 3 (non-multiple of INTERVAL_MIN=10 so it runs inside the loop)
M.FRAME_STEP = tonumber(os.getenv("WUBER_LONGRUN_FRAMESTEP") or "") or 1.0

local ZONES = {
	{ name = "Orgrimmar", mapID = 1454 },
	{ name = "Undercity", mapID = 1458 },
	{ name = "Thunder Bluff", mapID = 1456 },
	{ name = "Ratchet", mapID = 1413 },
	{ name = "Booty Bay", mapID = 1434 },
	{ name = "Gadgetzan", mapID = 1446 },
}

local CHAT_LINES = {
	"WTB summon to Booty Bay 5g",
	"LF lock for Ratchet summon please",
	"Selling Mage water and food at Org bank",
	"LFM UBRS need tank and healer",
	"Anyone heading to Gadgetzan?",
	"WTB summon to Dire Maul East",
	"WTS Enchant Crusader",
	"LFG RFC need dps",
	"Anyone seen the zeppelin to Undercity?",
	"WTB summon to Thunder Bluff",
}

local TOWNS = {
	"orgrimmar", "undercity", "thunder bluff", "crossroads",
	"camp mojache", "booty bay", "gadgetzan", "ratchet",
}

local DRIVER_NAMES = {
	"Drva Lift1", "Drvb Lift2", "Drvc Lift3", "Drvd Lift4",
	"Drve Lift5", "Drvf Lift6", "Drvg Lift7", "Drvh Lift8",
	"Drvi Lift9", "Drvj Lift10", "Drvk Lift11", "Drvl Lift12",
}

local MAGE_NAMES = {
	"Maga Water1", "Magb Water2", "Magc Water3",
	"Magd Water4", "Mage Water5", "Magf Water6",
}

local CHATTER_NAMES = {}
for i = 1, 30 do
	CHATTER_NAMES[i] = "Chat" .. i .. " Town"
end

local function fullGC()
	collectgarbage("collect")
	collectgarbage("collect")
	return collectgarbage("count")
end

local function safeCall(fn, ...)
	if type(fn) == "function" then return pcall(fn, ...) end
end

local function fireZone(c, zone)
	if not (c and c.alive and c.player) then return end
	c.player.zone = zone.name
	c.player.subzone = zone.name
	c.player.mapID = zone.mapID
	c:fire("ZONE_CHANGED_NEW_AREA")
end

local function fireRoster(c)
	if not (c and c.alive) then return end
	c:fire("GROUP_ROSTER_UPDATE")
end

local function setupRoleClient(w, T, role, c)
	local W = c.W
	if W.db then
		W.db.coach = true
		W.db.openMapHint = true
	end
	safeCall(function() if W.Char then W.Char().wizard = true end end)
	if role == "driver" then
		T.goOnline(c, { price = 5000 })
		safeCall(W.UI and W.UI.Toggle, true)
		safeCall(W.UI and W.UI.SelectTab, "Drive")
	elseif role == "rider" then
		safeCall(W.UI and W.UI.Toggle, true)
		safeCall(W.UI and W.UI.SelectTab, "Ride")
	elseif role == "clicker" then
		safeCall(W.UI and W.UI.Toggle, true)
	elseif role == "mage_eats" then
		safeCall(function()
			if W.Eats then
				W.Eats.SignUp()
				W.Eats.SetDelivering(true)
			end
		end)
		safeCall(W.UI and W.UI.Toggle, true)
	elseif role == "idle_city" then
		safeCall(W.UI and W.UI.Toggle, false)
	end
	return c
end

local function injectMinuteTraffic(w, c, role, minute, proto, idleProbe)
	local di = ((minute - 1) % #DRIVER_NAMES) + 1
	local mi = ((minute - 1) % #MAGE_NAMES) + 1
	local ci = ((minute - 1) % #CHATTER_NAMES) + 1
	local zone = ZONES[((minute - 1) % #ZONES) + 1]
	local town = TOWNS[((minute - 1) % #TOWNS) + 1]

	-- 1. Driver addon beacons on CHANNEL (2 per minute)
	for j = 0, 1 do
		local dname = DRIVER_NAMES[((di + j - 1) % #DRIVER_NAMES) + 1]
		local dz = ZONES[((minute + j - 1) % #ZONES) + 1]
		local price = 4000 + ((minute + j) % 10) * 500
		local msg = "B~" .. proto .. "~1~" .. dz.name .. "~" .. price .. "~1~1~0"
		w:inject(dname, msg, "CHANNEL", c, c.W.PREFIX)
	end

	-- 2. Eats courier broadcast every minute (realistic 1-min Eats beacon)
	do
		local mname = MAGE_NAMES[mi]
		local msg = "E~1~e1~1~H~40~20~" .. (2000 + (minute % 5) * 1000) .. "~" .. zone.mapID .. "~" .. (minute % 4) .. "~77~64~64"
		w:inject(mname, msg, "CHANNEL", c, c.W.PREFIX)
	end

	-- 3. Busy city channel lines (Trade / LookingForGroup / General)
	local lineCount = (role == "idle_city") and 6 or 3
	for j = 0, lineCount - 1 do
		local who = CHATTER_NAMES[((ci + j * 3 - 1) % #CHATTER_NAMES) + 1]
		local line = CHAT_LINES[((minute + j) % #CHAT_LINES) + 1]
		local chan = (j % 3 == 0) and "Trade" or (j % 3 == 1) and "LookingForGroup" or "General"
		c:fire("CHAT_MSG_CHANNEL", line, who, "", "2. " .. chan, who, "", 2, 2, chan, 0, minute * 10 + j)
	end

	-- 4. Role-specific whispers / addon traffic (paused during the idle churn probe)
	if not idleProbe and (role == "driver" or role == "clicker") then
		local asker = CHATTER_NAMES[ci]
		w:inject(asker, "Q~" .. proto .. "~0", "WHISPER", c, c.W.PREFIX)
		if minute % 2 == 0 then
			local other = TOWNS[((minute + 3) % #TOWNS) + 1]
			local flight = "F~" .. proto .. "~H~" .. town .. ":" .. other .. ":" .. (100 + minute % 500) .. ":" .. (minute % 300) .. ":"
			w:inject(asker, flight, "WHISPER", c, c.W.PREFIX)
		end
		if minute % 3 == 0 then
			w:inject(asker, "K~" .. proto .. "~" .. CHATTER_NAMES[((ci + 4) % #CHATTER_NAMES) + 1], "WHISPER", c, c.W.PREFIX)
		end
	elseif role == "mage_eats" then
		if minute % 5 == 0 then
			local buyer = CHATTER_NAMES[ci]
			w:inject(buyer, "Wuber Eats: can I grab 2 stacks of water?", "WHISPER", c)
		end
	elseif role == "rider" then
		if minute % 5 == 0 then
			safeCall(function()
				if c.W.UI and c.W.UI.RefreshNow then c.W.UI.RefreshNow() end
			end)
		end
	end

	-- 5. Periodic roster changes (every 5 min)
	if minute % 5 == 0 then
		fireRoster(c)
	end

	-- 6. Periodic zone changes (every 10 min)
	if minute % 10 == 0 then
		fireZone(c, zone)
	end

	-- 7. Occasional tab switches for rider/driver
	if minute % 15 == 0 and c.W.UI then
		if role == "rider" then
			safeCall(c.W.UI.SelectTab, (minute % 30 == 0) and "Ride" or "Trips")
		elseif role == "driver" then
			safeCall(c.W.UI.SelectTab, (minute % 30 == 0) and "Drive" or "Ride")
		end
	end
end

function M.run(T, role)
	local H = T.H
	local totalMin = M.DEFAULT_TOTAL_MIN
	local interval = M.INTERVAL_MIN
	local tWall0 = os.clock()

	local w = H.NewWorld({ frameStep = M.FRAME_STEP })
	local isMage = (role == "mage_eats")
	local class = isMage and "MAGE" or "WARLOCK"
	local c = w:addClient("Test " .. role, {
		spot = "Orgrimmar",
		class = class,
		money = 1000000,
		screenW = 1920,
		screenH = 1080,
		addons = { "Wuber" },
	})

	-- Fixed bot pool so harness memory does not grow across 6 hours
	for _, name in ipairs(DRIVER_NAMES) do w:addBot(name) end
	for _, name in ipairs(MAGE_NAMES) do w:addBot(name) end
	for _, name in ipairs(CHATTER_NAMES) do w:addBot(name) end

	w:advance(15)
	setupRoleClient(w, T, role, c)
	w:advance(10)

	local proto = tostring(c.W.PROTO or 1)
	local floorStart = fullGC()
	local floorH1, floorH6 = nil, nil
	local peakKB = floorStart
	local idleSum, idleCount, idleMax = 0, 0, 0
	local floors = {}

	local minute = 0
	while minute < totalMin do
		-- Run (interval - 1) minutes with normal GC active
		for _ = 1, interval - 1 do
			if minute >= totalMin then break end
			minute = minute + 1
			if minute == M.RELOAD_AT_MIN then
				c = w:reload(c)
				w:advance(10)
				setupRoleClient(w, T, role, c)
				proto = tostring(c.W.PROTO or 1)
			end
			injectMinuteTraffic(w, c, role, minute, proto)
			w:advance(60)
		end

		-- Measure 1-minute idle/steady churn probe with GC stopped
		if minute < totalMin then
			minute = minute + 1
			fullGC()
			collectgarbage("stop")
			local beforeProbe = collectgarbage("count")
			injectMinuteTraffic(w, c, role, minute, proto, true)
			w:advance(60)
			local afterProbe = collectgarbage("count")
			collectgarbage("restart")

			local rate = math.max(0, afterProbe - beforeProbe)
			if afterProbe > peakKB then peakKB = afterProbe end
			if minute >= 60 then
				idleSum = idleSum + rate
				idleCount = idleCount + 1
				if rate > idleMax then idleMax = rate end
			end
		end

		local floorNow = fullGC()
		if floorNow > peakKB then peakKB = floorNow end
		floors[minute] = floorNow
		if minute == 60 then floorH1 = floorNow end
		if minute == totalMin then floorH6 = floorNow end

		-- Clear unbounded test-harness event/chat/sound history buffers between intervals
		-- (not Wuber tables; tests/harness.lua appends to these forever).
		if c then
			c.fired = {}
			c.removedChannels = {}
			c.chatLines = {}
			c.chatShown = {}
			c.sounds = {}
		end
	end

	-- Fallback if run with WUBER_LONGRUN_MINUTES < 60 (smoke test)
	if not floorH1 then floorH1 = floorStart end
	if not floorH6 then floorH6 = floors[minute] or fullGC() end
	local idleAvg = (idleCount > 0) and (idleSum / idleCount) or 0
	local growth = floorH6 - floorH1
	local wall = os.clock() - tWall0

	T.clean(w)

	local summary = string.format(
		"LONGRUN role=%-10s min=%d h1=%.1fKB h6=%.1fKB growth=%.1fKB peak=%.1fKB idle_avg=%.1fKB/m idle_max=%.1fKB/m wall=%.2fs",
		role, totalMin, floorH1, floorH6, growth, peakKB, idleAvg, idleMax, wall
	)
	print(summary)

	return {
		role = role,
		totalMin = totalMin,
		floorStart = floorStart,
		floorH1 = floorH1,
		floorH6 = floorH6,
		growth = growth,
		peakKB = peakKB,
		idleAvg = idleAvg,
		idleMax = idleMax,
		wall = wall,
		summary = summary,
		growthPass = growth < M.FLOOR_GROWTH_LIMIT_KB,
		idlePass = idleAvg < M.IDLE_RATE_LIMIT_KB_MIN,
	}
end

return M
