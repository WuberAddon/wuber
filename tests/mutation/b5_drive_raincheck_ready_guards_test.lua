-- Mutation run guards for Wuber/Drive/Ready.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupDriver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, a, a.W.Drive
end


---------------------------------------------------------------------------
-- Wuber/Drive/Ready.lua guards
---------------------------------------------------------------------------

-- guards Wuber/Drive/Ready.lua:80 (drop statement: Unblacklist leaves blocklist entry)
-- guards Wuber/Drive/Ready.lua:81 (drop statement: Unblacklist leaves refusal entry)
-- guards Wuber/Drive/Ready.lua:82 (drop statement: Unblacklist leaves askedToastAt throttle)
-- guards Wuber/Drive/Ready.lua:134 (swap and->or: BlockedAskToast crashes on nil name)
-- guards Wuber/Drive/Ready.lua:135 (cmp ~=->==: BlockedAskToast fails on non-blocked rider)
test("mutation b5 drive ready: Unblacklist clears blocklist, refusals, and ask-toast throttle; BlockedAskToast handles nil and non-blocked", function()
	local w, a, DR = setupDriver()
	eq(DR.BlockedAskToast(nil), false, "nil name returns false cleanly")
	eq(DR.BlockedAskToast("Not Blocked"), false, "non-blocked rider returns false")
	DR.Blacklist("Dan Miller", DR.NONPAY_REASON .. " (50s)", true)
	DR.refusals["dan miller"] = { name = "Dan Miller", key = "dan miller", reason = "test", at = a.W.Now() }
	ok(DR.BlockedAskToast("Dan Miller"), "first ask toast succeeds")
	eq(DR.BlockedAskToast("Dan Miller"), false, "second ask toast within 60s throttled")
	eq(DR.Unblacklist("Dan Miller", true), 1, "Unblacklist removes 1 entry")
	eq(a.W.db.drive.blocklist["dan miller"], nil, "blocklist cleared")
	eq(DR.refusals["dan miller"], nil, "refusals cleared")
	-- Re-block immediately: askedToastAt was cleared by Unblacklist so toast fires again
	DR.Blacklist("Dan Miller", DR.NONPAY_REASON .. " (50s)", true)
	ok(DR.BlockedAskToast("Dan Miller"), "ask toast fires again after Unblacklist cleared throttle")
	T.clean(w)
end)

-- guards Wuber/Drive/Ready.lua:163 (cmp ==->~=: Readiness skips provider lock message)
test("mutation b5 drive ready: Readiness reports provider lock when DR.Lock returns provider", function()
	local w, a, DR = setupDriver()
	local origLock = DR.Lock
	DR.Lock = function() return "provider" end
	local lines = DR.Readiness()
	DR.Lock = origLock
	local found = false
	for _, l in ipairs(lines) do
		if l.ok == false and l.text:find("Another addon drives for Wuber now", 1, true) then found = true end
	end
	eq(found, true, "provider lock line present in Readiness")
	T.clean(w)
end)

-- guards Wuber/Drive/Ready.lua:181 (swap and->or: Choose summoner fix crashes when W.UI is nil)
test("mutation b5 drive ready: Readiness Choose summoner fix handles nil W.UI cleanly", function()
	local w = T.newWorld()
	local r = T.rider(w, T.BEA, { spot = "Orgrimmar", class = "MAGE" })
	T.settle(w)
	local DR = r.W.Drive
	DR.SetRunner(true)
	DR.SetOpt("chooseCaster", true) -- (3.0.0: a choice, off by default)
	local lines = DR.Readiness()
	local fixFn
	for _, l in ipairs(lines) do
		if l.text == "Choose who summons" and l.fix then fixFn = l.fix[2] end
	end
	ok(fixFn ~= nil, "Choose who summons fix found")
	local origUI = r.W.UI
	r.W.UI = nil
	fixFn()
	r.W.UI = origUI
	T.clean(w)
end)

-- guards Wuber/Drive/Ready.lua:258 (swap and->or: Readiness stations line mishandles off/unready flags)
-- guards Wuber/Drive/Ready.lua:260 (drop statement: Readiness omits Stations summary line)
test("mutation b5 drive ready: Readiness lists multi-station summary with open/ready flags", function()
	local w, a, DR = setupDriver()
	local origStations = DR.Stations
	DR.Stations = function()
		return {
			{ place = "Orgrimmar", open = true, ready = true },
			{ place = "Ratchet", open = false, ready = false },
		}
	end
	local lines = DR.Readiness()
	DR.Stations = origStations
	local stText
	for _, l in ipairs(lines) do
		if l.text:find("^Stations: ") then stText = l.text end
	end
	eq(stText, "Stations: Orgrimmar, Ratchet (off) - riders bring a clicker.", "multi-station summary formatted")
	T.clean(w)
end)

-- guards Wuber/Drive/Ready.lua:298 (cmp ==->~=: Readiness marks whisperMode off as ok=nil instead of false)
-- guards Wuber/Drive/Ready.lua:299 (return -> nil: Readiness returns nil)
-- guards Wuber/Drive/Ready.lua:304 (cmp ==->~=: Ready returns true when a line has ok=false)
-- guards Wuber/Drive/Ready.lua:306 (return true->false: Ready returns false when all lines pass)
test("mutation b5 drive ready: Ready reflects Readiness ok=false on whisperMode off and true when ready", function()
	local w, a, DR = setupDriver()
	a.W.Char().wizard = true
	DR.opts().whisperMode = "macro"
	DR.opts().needShards = false
	ok(DR.Ready(), "Ready returns true when all lines pass")
	DR.opts().whisperMode = "off"
	eq(DR.Ready(), false, "Ready returns false when whisperMode is off")
	T.clean(w)
end)
