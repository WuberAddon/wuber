-- tests/lab/tour_round_test.lua: while the Lab's tour or Auto check runs, Wuber's whisper rounds (W.WhisperRound, every 60 s while
-- the window is open) do not run. A round picks its names from the known drivers, which are the tour's demo drivers then (Bob
-- Stone, Mia Runner). It sends its first question at once (dropped: W.SendTo is stubbed) and the rest a step
-- apart (W.After). A round started near the end of the tour sent those later questions after the tour had put W.SendTo back:
-- a real addon whisper to a made-up name (hosted l26 lab auto coverage, part 2: "Q~1~0~~~~~~2.8.1" to Bob Stone).
-- Skipped with one passing note when the Lab isn't there. Wuber Lab is never shipped.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoCheck.lua") then
	test("lab tour round: Wuber Lab's AutoCheck.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local ME = "Anita Lift"

-- the whispers this client sent after mark, as "target: text"
local function whispersAfter(w, mark)
	local out = {}
	local log = w.addonLog or {}
	for i = mark + 1, #log do
		local e = log[i]
		if e.from == ME and e.chatType == "WHISPER" then out[#out + 1] = tostring(e.target) .. ": " .. tostring(e.text) end
	end
	return out
end

test("lab tour round: a whisper round asked while the Auto check runs sends nothing, during it or after it", function()
	local w = newWorld()
	-- (no real Mia Runner: a driver heard on the channel is not asked, and the demo drivers are Bob Stone and Mia Runner)
	local c = w:addClient(ME, { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.IsInGuild = function() return true end
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	local L, W = c.ns.WuberLab, c.W
	-- (no round before the check: the login round goes 10 s after login, so both demo drivers are askable in the check)
	w:advance(2)
	local mark = #(w.addonLog or {})
	local started, why = L.AutoStart({ words = { "home_gf" } })
	ok(started, "the Auto check started: " .. tostring(why))
	if not started then return end
	w:advance(1)
	ok(L.AutoRunning(), "the Auto check runs")
	-- the round the window's one-minute tick starts while the check runs (the demo drivers are the known ones then), and the
	-- check ends a moment later, before the round's second question is due
	W.WhisperRound("full", true)
	L.AutoStop("the test")
	ok(not L.AutoRunning(), "the Auto check stopped")
	-- a round's later questions go out a step apart: wait for all of them (the window's own round after the check asks the
	-- real contacts, which are none here)
	w:advance(20)
	local sent = whispersAfter(w, mark)
	eq(#sent, 0, "whispers sent during or after the Auto check: " .. table.concat(sent, " | "))
	clean(w)
end)
