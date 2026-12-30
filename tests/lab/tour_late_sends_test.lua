-- tests/lab/tour_late_sends_test.lua (3.0.0): what the Lab's tour starts, and the game runs after its end, sends nothing.
-- Twice one of Wuber's own timers, started while the tour showed made-up people, came due after the tour had put the senders
-- back (tour_round_test, tour_eats_ask_test: one name each was shut for it). Now every timer born in a tour finds them shut.
-- And while the tour has Wuber's window open, Wuber joins no channel for it.
-- Skipped with one passing note when the Lab isn't there. Wuber Lab is never shipped.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoCheck.lua") then
	test("lab tour late: Wuber Lab's AutoCheck.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local ME, SOMEONE = "Anita Lift", "Bob Stone"
local JOINS = { "JoinTemporaryChannel", "JoinChannelByName", "JoinPermanentChannel" }

local function client(w, spot)
	local c = w:addClient(ME, { spot = spot or "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	c.joins = {}
	for _, n in ipairs(JOINS) do
		local real = c.env[n]
		c.env[n] = function(name, ...) c.joins[#c.joins + 1] = tostring(name) return real(name, ...) end
	end
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	w:advance(70) -- (what Wuber does in its first minute is over)
	return c
end

-- everything this client sent to that name, or with that word in it, since the marks
local LOGS = { "addonLog", "whispers", "chatPosts", "invites" }
local function marks(w) local m = {} for _, k in ipairs(LOGS) do m[k] = #(w[k] or {}) end return m end
local function sent(w, m)
	local out = {}
	for _, k in ipairs(LOGS) do
		for i = m[k] + 1, #(w[k] or {}) do
			local e = w[k][i]
			local to = tostring(e.target or e.to)
			if e.from == ME and (to:find(SOMEONE, 1, true) or to:find("BobStone", 1, true) or tostring(e.text):find("LATE", 1, true)) then
				out[#out + 1] = k .. " " .. to .. " " .. tostring(e.text)
			end
		end
	end
	return out
end

local function autoOn(c, w)
	local L = c.ns.WuberLab
	local started, why = L.AutoStart({ words = { "home_gf" } })
	ok(started, "the Auto check started: " .. tostring(why))
	w:advance(1)
	ok(L.AutoRunning(), "the Auto check runs")
	return L
end

-- the ways to a player that a timer of Wuber's may take
local function speak(c, word)
	local W, env = c.W, c.env
	W.SendTo(SOMEONE, "Q", word)
	W.Drive.Whisper(SOMEONE, "BE", word)
	W.Drive.CrewWhisper(SOMEONE, "BE", word)
	W.Invite(SOMEONE)
	W.Try("invite", env.C_PartyInfo.InviteUnit, SOMEONE)
	W.Try("chat", function() env.C_ChatInfo.SendChatMessage(word, "WHISPER", nil, SOMEONE) end)
end

test("lab tour late: a timer born while the Auto check runs sends nothing after it, nor does the timer it starts", function()
	local w = newWorld()
	local c = client(w)
	local W = c.W
	local names = { "SendTo", "SendChannel", "Invite", "Try", "After", "Every", "WhisperRound" }
	local before = {}
	for _, n in ipairs(names) do before[n] = W[n] end
	local whisper, tryLine = W.Drive.Whisper, W.Drive.TryLine
	local ran, m = {}, marks(w)
	W.After(6, function() ran.old = true end) -- (from before the check: an ordinary timer)
	local L = autoOn(c, w)
	W.After(3, function()
		ran.first = true
		speak(c, "LATE one")
		W.After(2, function() ran.second = true speak(c, "LATE two") end)
	end)
	local tick = 0
	local ticker = W.Every(4, function() tick = tick + 1 if tick <= 3 then speak(c, "LATE tick") end end)
	L.AutoStop("the test")
	ok(not L.AutoRunning(), "the Auto check stopped")
	for _, n in ipairs(names) do ok(W[n] == before[n], "W." .. n .. " is Wuber's own again") end
	w:advance(20)
	ok(ran.old and ran.first and ran.second and tick >= 3, "every timer ran")
	for _, n in ipairs(names) do ok(W[n] == before[n], "W." .. n .. " is Wuber's own after the late timers too") end
	ok(W.Drive.Whisper == whisper and W.Drive.TryLine == tryLine, "the driver's senders are back too")
	eq(table.concat(sent(w, m), " | "), "", "what the check left behind sent")
	ticker:Cancel()
	clean(w)
end)

test("lab tour late: what Wuber starts after the check is sent, and so is a timer from before it", function()
	local w = newWorld()
	local c = client(w)
	local W = c.W
	local m = marks(w)
	W.After(8, function() W.Drive.Whisper(SOMEONE, "BE", "LATE before") end)
	local L = autoOn(c, w)
	L.AutoStop("the test")
	W.After(1, function() W.Drive.Whisper(SOMEONE, "BE", "LATE after") end)
	w:advance(15)
	local all = table.concat(sent(w, m), " | ")
	ok(all:find("LATE before", 1, true), "the timer from before the check: " .. all)
	ok(all:find("LATE after", 1, true), "the timer from after the check: " .. all)
	clean(w)
end)

test("lab tour late: a late timer that breaks is reported once, and the senders are back", function()
	local w = newWorld()
	local c = client(w)
	local W = c.W
	local L = autoOn(c, w)
	local said
	W.After(2, function() error("LATE broke") end)
	L.AutoStop("the test")
	local send, err = W.SendTo, W.Error
	W.Error = function(where, e) said = (said or "") .. tostring(e) end
	w:advance(5)
	W.Error = err
	ok(said and said:find("LATE broke", 1, true), "Wuber heard of the error: " .. tostring(said))
	ok(W.SendTo == send, "W.SendTo is Wuber's own")
	clean(w)
end)

-- a rider whose window is open and who hears nobody looks for drivers on more of Wuber's channels: real joins
test("lab tour late: Wuber joins no channel because the Auto check has its window open", function()
	local function world()
		local w = newWorld({ seed = 7 })
		w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
		return w, client(w)
	end
	local w, c = world()
	local n = #c.joins
	c.W.UI.Show("home")
	w:advance(60)
	ok(#c.joins > n, "setup: a player's own open window does join more channels: " .. (#c.joins - n))
	-- the same minute with the check's pages in the window
	w, c = world()
	n = #c.joins
	local L = c.ns.WuberLab
	local started, why = L.AutoStart({ words = { "home", "ride", "confirm" } })
	ok(started, "the Auto check started: " .. tostring(why))
	local open = 0
	for _ = 1, 100 do
		w:advance(1)
		if c.W.UI.IsShown() then open = open + 1 end
	end
	ok(L.AutoRunning() and open >= 60, "it still runs, and the window was open for a minute: " .. open)
	eq(table.concat(c.joins, ", ", n + 1), "", "joined while the Auto check has the window open")
	L.AutoStop("the test")
	clean(w)
end)

-- the page of a driver who goes somewhere Wuber knows no flight price to asks that driver: by whisper, past W.SendTo
test("lab tour late: no made-up driver is asked what a flight costs, in the check or after it", function()
	local w = newWorld()
	local c = client(w, "Orgrimmar") -- (the check's own driver goes to Undercity)
	local L, m = c.ns.WuberLab, marks(w)
	local started, why = L.AutoStart({ words = { "confirm" }, exact = true })
	ok(started, "the Auto check started: " .. tostring(why))
	for _ = 1, 240 do if not L.AutoRunning() then break end w:advance(0.5) end
	ok(not L.AutoRunning() and not L.lastAuto.reason, "it ran to its end")
	w:advance(90)
	local out = {}
	for i = m.addonLog + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ME and e.chatType == "WHISPER" and e.target ~= ME then out[#out + 1] = tostring(e.target) .. " " .. e.text end
	end
	eq(table.concat(out, " | "), "", "whispered to made-up people")
	clean(w)
end)
