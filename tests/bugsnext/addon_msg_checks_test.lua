-- Tests for alert window gating, escape code stripping in logs, multi-peer flight values, and session table pruning.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function countKeys(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

test("addon msg checks: Bell ignores BH and BE when AlertWindow is off", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	eq(r.W.Drive.AlertWindow(), false, "control: AlertWindow is off by default")
	r:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~OtherSvc~bob~Bob~2.9.0", "WHISPER", "Bob")
	r:fire("CHAT_MSG_ADDON", "WUBERT", "BE~1~Bob~Bob: hello", "WHISPER", "Bob")
	w:advance(1)
	local b = r.W.db and r.W.db.drive and r.W.db.drive.bell
	eq(b and #b.team or 0, 0, "team stays empty when AlertWindow is off")
	eq(r.W.Drive.bell.heard, 0, "no alert heard when AlertWindow is off")
	ok(not (r.env.WuberBell and r.env.WuberBell:IsShown()), "banner stays hidden when AlertWindow is off")
	T.clean(w)
end)

test("addon msg checks: Bell requires own driver on first BH and bounds stranger hints", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = r.W.Drive
	DR.SetAlertWindow(true)
	DR.BellForget()
	-- Unlisted sender on empty team is ignored
	r:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~OtherSvc~bob~Bob~2.9.0", "WHISPER", "Bob")
	eq(#r.W.db.drive.bell.team, 0, "unlisted sender not added to empty team")
	-- Own driver is accepted
	local origBookOwn = DR.BookOwn
	DR.BookOwn = function(k) return k == "bea jones" end -- stub: mark Bea Jones as own driver for pairing test
	r:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~MySvc~bea jones~Bea Jones~2.9.0", "WHISPER", "Bea Jones")
	DR.BookOwn = origBookOwn
	eq(#r.W.db.drive.bell.team, 1, "own driver accepted into team")
	-- Sending 70 distinct unknown senders caps strangerHint at 64 so earliest sender prints again
	local prints = {}
	local origPrint = r.W.Print
	r.W.Print = function(s, ...) -- stub: capture printed hint lines alongside real Print
		local msg = tostring(s)
		if msg:find("not one of your crew", 1, true) then
			prints[#prints + 1] = msg
		end
		return origPrint(s, ...)
	end
	for i = 1, 70 do
		local who = "Other" .. i
		r:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~Svc~" .. who:lower() .. "~" .. who .. "~2.9.0", "WHISPER", who)
	end
	local beforeRepeat = #prints
	-- Other1 was evicted once strangerHint exceeded 64, so repeating Other1 prints again
	r:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~Svc~other1~Other1~2.9.0", "WHISPER", "Other1")
	r.W.Print = origPrint
	eq(#prints, beforeRepeat + 1, "stranger hint cache evicts oldest entries past cap")
	T.clean(w)
end)

test("addon msg checks: Careful and Bug strip all pipe escape codes and BattleTags", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = d.W.Drive
	local Bug = d.W.UI.Bug
	DR.ClearUnsure()
	local raw = "lf sum |TInterface\\Icons\\INV_Misc_Coin_01:512:512|t |Aatlas:16:16|a |K123|k |Hitem:1234|h[Sword]|h |n |Hbroken contact Hero#1234"
	ok(DR.RecordUnsure(raw, "unclear", "Dan Miller"), "RecordUnsure accepts line")
	local list = DR.UnsureLog()
	eq(#list, 1, "one unsure line recorded")
	local saved = list[1]
	ok(not saved:find("|", 1, true), "UnsureLog line has no pipe characters: " .. saved)
	ok(saved:find("[Sword]", 1, true) ~= nil, "hyperlink display text preserved: " .. saved)
	ok(not saved:find("Hero#1234", 1, true), "BattleTag scrubbed from UnsureLog: " .. saved)
	ok(saved:find("<battletag>", 1, true) ~= nil, "BattleTag replaced with placeholder: " .. saved)

	-- Bug.ImproveReport and Bug.Report also strip all pipe escape sequences and BattleTags
	local imp = Bug.ImproveReport()
	ok(not imp:find("|", 1, true), "ImproveReport has no pipe characters")
	ok(not imp:find("Hero#1234", 1, true), "ImproveReport scrubs BattleTag")

	local scrubbed = Bug.ScrubNames("whisper Player#98765 for sum")
	ok(not scrubbed:find("Player#98765", 1, true), "ScrubNames scrubs BattleTag: " .. scrubbed)
	ok(scrubbed:find("<battletag>", 1, true) ~= nil, "ScrubNames uses battletag placeholder: " .. scrubbed)

	local rep = Bug.Report("test |Ttex:64:64|t |Aatl:16:16|a |K99|k |n |Hbad User#4321")
	ok(not rep:find("|T", 1, true) and not rep:find("|A", 1, true) and not rep:find("|K", 1, true), "Bug.Report strips escape codes")
	ok(not rep:find("User#4321", 1, true), "Bug.Report scrubs BattleTag")
	T.clean(w)
end)

test("addon msg checks: FlightMerge protects multi-peer shared values and caps FLY.vouch", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local W = r.W
	W.db.flights = {}
	W.FLY.vouch = {}
	local now = r.env.time()
	local key = "H|" .. W.NormPlace("Orgrimmar") .. "|" .. W.NormPlace("Crossroads")

	-- Two peers vouch for 500c
	ok(W.FlightMerge("H", "Orgrimmar", "Crossroads", 500, nil, now - 3600, "PeerA"), "first peer sets 500")
	ok(W.FlightMerge("H", "Orgrimmar", "Crossroads", 500, nil, now - 3600, "PeerB"), "second peer vouches 500")
	eq(W.db.flights[key].n, 2, "two peers recorded")

	-- A single peer with a newer timestamp must NOT overwrite a multi-peer entry
	eq(W.FlightMerge("H", "Orgrimmar", "Crossroads", 9999, nil, now, "PeerC"), false, "single peer cannot overwrite multi-peer entry")
	eq(W.db.flights[key].c, 500, "multi-peer price preserved")

	-- Three peers (> oldN) can still update it
	eq(W.FlightMerge("H", "Orgrimmar", "Crossroads", 600, nil, now, "PeerD"), false, "1 peer for 600 does not overwrite")
	eq(W.FlightMerge("H", "Orgrimmar", "Crossroads", 600, nil, now, "PeerE"), false, "2 peers for 600 does not overwrite 2-peer recent entry")
	eq(W.FlightMerge("H", "Orgrimmar", "Crossroads", 600, nil, now, "PeerF"), true, "3 peers for 600 overwrites 2-peer entry")
	eq(W.db.flights[key].c, 600, "3-peer value stored")

	-- FLY.vouch distinct values per route are bounded
	for i = 1, 30 do
		W.FlightMerge("H", "Orgrimmar", "Crossroads", 1000 + i, nil, now, "Spam" .. i)
	end
	local vk = key .. "|c"
	ok(countKeys(W.FLY.vouch[vk]) <= 16, "FLY.vouch distinct values per route capped: " .. countKeys(W.FLY.vouch[vk]))
	T.clean(w)
end)

test("addon msg checks: inactive whisper handlers skip timers and Requests prunes session maps", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local W = r.W

	-- Count W.After calls when not driving and bell is inactive
	local afterCalls = 0
	local origAfter = W.After
	W.After = function(delay, fn) -- stub: count W.After calls while forwarding to real timer
		afterCalls = afterCalls + 1
		return origAfter(delay, fn)
	end
	r:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 50s", "Dan Miller")
	r:fire("CHAT_MSG_WHISPER", "hello there", "Bea Jones")
	W.After = origAfter
	eq(afterCalls, 0, "no W.After timers scheduled on whispers when inactive")

	-- When driving, repeated WTB whispers from the same sender within 2s schedule only one timer
	local origBeacon = W.DriverBeacon
	W.DriverBeacon = function() return { dest = "Ratchet", mapID = 1413, price = 5000, service = "Test", state = "open", team = "1", seats = 1 } end -- stub: simulate active driver beacon without full shift setup
	local wtbCalls = 0
	W.After = function(delay, fn) -- stub: count 2s whisper timers while forwarding to real timer
		if delay == 2 then wtbCalls = wtbCalls + 1 end
		return origAfter(delay, fn)
	end
	r:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 50s", "Dan Miller")
	r:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 50s", "Dan Miller")
	r:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 50s", "Dan Miller")
	W.After = origAfter
	W.DriverBeacon = origBeacon
	eq(wtbCalls, 1, "duplicate WTB whispers from same sender deduplicated to one timer")

	-- Requests.lua prunes lastR entries older than 60s in tickIncoming
	local ReqMod = W.Mod("Net.Requests")
	ReqMod.lastR["old rider"] = W.Now() - 65
	ReqMod.lastR["fresh rider"] = W.Now() - 10
	ReqMod.tickIncoming()
	eq(ReqMod.lastR["old rider"], nil, "stale lastR entry pruned by tickIncoming")
	ok(ReqMod.lastR["fresh rider"] ~= nil, "fresh lastR entry kept by tickIncoming")
	T.clean(w)
end)
