-- "On the network" means "can whisper" (2.6.5). A channel the game refuses is given up (Net.Base barChannel) and the whisper
-- rounds carry the network meanwhile, for hours. Before this change seven places read "not in the channel" as "no network"
-- and told the player so although whispers worked: the amber "Network offline" chip on the rider's map; "Can't reach the
-- Wuber network. Leave a chat channel, then type /reload." on an empty driver list; zero signal bars; the bounty offer
-- refused with "Bounty offers: Wuber can't reach its network."; the driver's "You're not on the Wuber network yet, so riders
-- can't see you ..."; "Ping drivers" answering "You're not on the Wuber network yet." (and the toast "Can't reach the network
-- right now"); the hidden "Your usual: ... - nobody's there right now" hint. A channel that is simply not joined (no give-up)
-- still says so, as before (tests/r33/r33_o3_earlyopen_test.lua).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

-- every channel send of c to a refused (deaf) join is answered 7, as in the game
local function refuseSendsWhileDeaf(w, c)
	local realSend = w.sendAddon
	function w.sendAddon(self, client, prefix, text, chatType, target)
		if client == c and chatType == "CHANNEL" then
			for _, ch in ipairs(c.player.channels) do
				if ch.deaf and ch.index == tonumber(target) then
					self.addonLog[#self.addonLog + 1] = { from = c.player.name, prefix = prefix, text = text, chatType = chatType,
						target = target, at = self.time, result = 7 }
					return 7
				end
			end
		end
		return realSend(self, client, prefix, text, chatType, target)
	end
end

local function shows(c, text)
	for _, s in ipairs(c:visibleTexts()) do
		if s:find(text, 1, true) then return true end
	end
	return false
end

local function saidPlain(c, text)
	for _, line in ipairs(c.chatLines) do
		if line:find(text, 1, true) then return true end
	end
	return false
end

-- c until the game's refusals made it give the channel up
local function givenUp(w, c, what)
	local start = w.time
	while w.time - start < 300 and not c.W.Mod("Net.Base").barred() do w:advance(1) end
	ok(c.W.Mod("Net.Base").barred(), what .. ": the channel is given up")
	eq(c.W.OnNetwork(), false, what .. ": not in the channel (Net keeps that meaning)")
end

-- every place is checked, then one assertion names each one that failed
local function checker()
	local misses = {}
	return function(cond, what) if not cond then misses[#misses + 1] = what end end, function(what)
		ok(#misses == 0, what .. ": " .. (#misses == 0 and "all right" or table.concat(misses, "; ")))
	end
end

local function drv(env, name, dest, price)
	return { name = name, key = name:lower(), short = name, dest = dest, price = price, state = "open", team = 3,
		service = name .. "'s Rides", heard = env.GetTime(), queue = 0 }
end

test("network means whisper 265: a rider whose channel is given up is not told the network is offline", function()
	local check, done = checker()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	r.refuseJoins = 99
	refuseSendsWhileDeaf(w, r)
	T.settle(w, 10)
	givenUp(w, r, "rider")
	local UI = r.W.UI
	-- the rider has a usual place (no driver there, nobody listed)
	r.W.Usual = function() return { dest = "Thunder Bluff", driverKey = "mia" } end
	r.W.AlreadyAt = function() return nil end
	check(r.W.Mod("UI.Kit").onNetwork(), "the screens' shared test says on the network (whispers work)")
	-- signal bars: nobody heard yet is 2 bars, not 0
	check(UI.SignalBars() >= 2, "signal bars show the network (" .. tostring(UI.SignalBars()) .. ", 0 before)")
	-- the empty list and the map chip
	UI.Toggle(true)
	w:advance(3)
	UI.Refresh(true)
	w:advance(2)
	check(not shows(r, "Can't send"), "no amber Network offline chip on the map")
	check(not shows(r, "Wuber can't send messages"), "the empty list does not say it can't reach the network")
	-- Ping drivers, the chat command and the button
	r.chatLines = {}
	r:slash("/wuber ping")
	check(not saidPlain(r, "Wuber can't send messages"), "/wuber ping does not say not on the network")
	local toasts = {}
	local realToast = UI.Toast
	UI.Toast = function(msg, ...) toasts[#toasts + 1] = tostring(msg); return realToast(msg, ...) end
	-- (3.0.0) it sits under More, which is made when it is first opened: both clicks are a player's own
	local more = UI.state.screens.home.parts.more
	ok(more and more.link and more.link:IsVisible(), "More is there")
	r:clickOn(more.link)
	w:advance(21) -- (the chat command just asked everybody: the button waits its 20 s)
	local pill = more.list:Row("ping")
	ok(pill and pill:IsVisible(), "the Ping drivers button is there")
	r:clickOn(pill)
	check(#toasts > 0, "the Ping drivers button answers")
	UI.Toast = realToast
	for _, m in ipairs(toasts) do check(m ~= "Can't send right now", "the Ping drivers button does not say it can't reach the network") end
	-- the bounty offer for the usual place, nobody listed
	local why = r.W.Mod("UI.Rider.Home").WhyBounty()
	check(why ~= "Ask for a summon: Wuber can't send messages right now.", "the bounty offer is not refused for the network (" .. tostring(why) .. ")")
	-- the usual-place hint: a driver listed elsewhere, nobody at the usual place
	local list = { drv(r.env, "Zed", "Undercity", 7500) }
	UI.Drivers = function() return list end
	UI.Driver = function(key) for _, d in ipairs(list) do if d.key == key then return d end end end
	UI.Refresh(true)
	w:advance(2)
	check(shows(r, "nobody's there right now"), "the your-usual-place hint shows")
	done("rider")
	T.clean(w)
end)

test("network means whisper 265: a driver whose channel is given up is not told riders can't see her", function()
	local check, done = checker()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	d.refuseJoins = 99
	refuseSendsWhileDeaf(w, d)
	T.settle(w, 10)
	givenUp(w, d, "driver")
	-- (the line is the chat command's own, said when no driver engine takes the command: as tests/mutation/b5_ui_commands_kit_inflight_guards_test.lua)
	d.W.Drive.Command = nil
	d.W.Drive.Active = function() return false end
	d.W.SetDriving = function() return true end
	d.W.DriverBeacon = function() return true end
	d.chatLines = {}
	d:slash("/wuber drive on")
	check(saidPlain(d, "You're online as a driver at"), "the driver is online (said: " .. table.concat(d.chatLines, " | ") .. ")")
	check(not saidPlain(d, "Wuber can't send messages"), "no line saying riders can't see her")
	done("driver")
	T.clean(w)
end)

-- (this test said "a channel never joined still says offline" until the outside review: a player whose join fails, e.g. ten
-- channels already, still whispers, so that is on the network now; only a client that cannot send addon messages at all,
-- W.net.cantSend, is offline on screen)
test("network means whisper 265: a channel never joined is on the network; an account that can't send is offline", function()
	local w = T.newWorld({ joinFails = true })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w, 60)
	eq(r.W.Mod("Net.Base").barred(), false, "not given up")
	eq(r.W.OnNetwork(), false, "not in the channel")
	eq(r.W.Mod("UI.Kit").onNetwork(), true, "on the network: whispers work")
	ok(r.W.UI.SignalBars() >= 2, "bars show the network")
	r.W.net.cantSend = true
	eq(r.W.Mod("UI.Kit").onNetwork(), false, "can't send addon messages: off the network")
	eq(r.W.UI.SignalBars(), 0, "zero bars")
	T.clean(w)
end)


-- The gap an outside review found: Net.Base barred() is false (1) in the first minutes after every login, while the
-- refused join is being repaired and before the give-up, and (2) during each quiet try after a wait (10 min, 30 min, then
-- hourly). Whispers work all that time, so the screens must not say offline in any of these windows (right after login is
-- exactly when players open Wuber). Every second from login to past the first quiet try is sampled; the seconds the
-- screens' test said offline are listed by window.
local function sampleWindows(w, c, secs)
	local base, kit = c.W.Mod("Net.Base"), c.W.Mod("UI.Kit")
	local win = { login = { n = 0 }, repair = { n = 0 }, retry = { n = 0 } }
	local wasBarred, start = false, w.time
	for _ = 1, secs do
		w:advance(1)
		local t = w.time - start
		local barred, busy = base.barred(), base.repairing()
		if barred then wasBarred = true end
		local where = busy and "repair" or (wasBarred and not barred and "retry") or (not wasBarred and t <= 120 and "login") or nil
		if where then
			local s = win[where]
			s.n = s.n + 1
			if not kit.onNetwork() then s[#s + 1] = string.format("%.0f", t) end
		end
	end
	return win
end

test("network means whisper 265: just logged in, being repaired, the quiet try after a wait: never offline on screen", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	r.refuseJoins = 99
	refuseSendsWhileDeaf(w, r)
	local win = sampleWindows(w, r, 700)
	local misses = {}
	for _, name in ipairs({ "login", "repair", "retry" }) do
		local s = win[name]
		if s.n == 0 then misses[#misses + 1] = name .. ": the window was never reached" end
		if #s > 0 then misses[#misses + 1] = name .. ": offline at second(s) " .. table.concat(s, ", ") end
	end
	ok(#misses == 0, "the screens said offline: " .. table.concat(misses, "; "))
	T.clean(w)
end)

test("network means whisper 265: Wuber opened within 30 s of logging in on a refused character shows no Network offline chip", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	r.refuseJoins = 99
	refuseSendsWhileDeaf(w, r)
	r:slash("/wuber")
	local at = {}
	for i = 1, 30 do
		w:advance(1)
		r.W.UI.Refresh(true)
		if shows(r, "Can't send") then at[#at + 1] = tostring(i) end
	end
	ok(#at == 0, "no Network offline chip in the first 30 s (shown at second(s) " .. table.concat(at, ", ") .. ")")
	T.clean(w)
end)

-- Ping drivers while the channel is being repaired or given up: the whisper questions go at once (W.Ping calls
-- W.WhisperRound("full", true) before anything else, Net/Beacons.lua), never after the 75 s silent-channel wait.
test("network means whisper 265: Ping drivers whispers the known drivers at once while the channel is repaired or given up", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	r.refuseJoins = 99
	refuseSendsWhileDeaf(w, r)
	local base = r.W.Mod("Net.Base")
	local start = w.time
	while w.time - start < 300 and not base.repairing() do w:advance(1) end
	ok(base.repairing(), "the refused join is being repaired")
	local function pingWhispers(what, name)
		base.rememberSeen(name:lower(), name, name, nil, nil, "Undercity")
		local from = #w.addonLog
		r:slash("/wuber ping")
		local n = 0
		for i = from + 1, #w.addonLog do
			local e = w.addonLog[i]
			if e.from == r.player.name and e.chatType == "WHISPER" and e.at == w.time then n = n + 1 end
		end
		ok(n > 0, what .. ": the ping whispered at once (" .. n .. " whispers in the same second)")
	end
	pingWhispers("being repaired", "Zed")
	while w.time - start < 600 and not base.barred() do w:advance(1) end
	ok(base.barred(), "the channel is given up")
	w:advance(30)
	pingWhispers("given up", "Mia")
	T.clean(w)
end)
