-- The one calm line the window shows while Wuber cannot get on its own channel (W.ChannelNote, Net.Slots): the chat list is
-- full, or Wuber is kept off it longer than the normal wait. Every test reads the screen, as a rider and as a driver.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local FULL = "Too many chat channels for Wuber. Leave one: type /leave and its number."
local KEPT = "Wuber isn't on its channel. It keeps trying; whispers still work."
local GAME = { General = true, Trade = true, LocalDefense = true, LookingForGroup = true, Services = true }

-- Forever's world: the name walk, the slot plan, 20 channels a character
local function world()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function list(c)
	local parts = {}
	for _, ch in ipairs(c.player.channels) do parts[#parts + 1] = ch.index .. "." .. ch.name end
	return table.concat(parts, " ")
end

-- n channels, none of them Wuber's: General and Trade (unless noGame), then the player's own
local function fill(c, n, noGame)
	c.player.channels = {}
	for i = 1, n do
		local name = (not noGame and i == 1 and "General") or (not noGame and i == 2 and "Trade") or ("Friends" .. i)
		c.player.channels[i] = { index = i, name = name }
	end
end

-- how often a line stands on the screen now
local function times(c, text)
	local n = 0
	for _, s in ipairs(c:visibleTexts()) do if s:find(text, 1, true) then n = n + 1 end end
	return n
end

-- every channel name c joins and leaves from now on
local function spy(c)
	local out = { joined = {}, left = {} }
	for api, t in pairs({ JoinTemporaryChannel = out.joined, JoinChannelByName = out.joined, LeaveChannelByName = out.left }) do
		local orig = c.env[api]
		c.env[api] = function(name, ...) t[#t + 1] = tostring(name) return orig(name, ...) end
	end
	return out
end

local function onlyOurs(c, s)
	local B = c.W.Mod("Net.Base")
	for what, names in pairs(s) do
		for _, n in ipairs(names) do ok(B.isOurChannel(n), "Wuber " .. what .. " a channel that is not its own: " .. n) end
	end
end

local WHO = {
	rider = function(w, opts) return T.rider(w, TESTCHAR, opts) end,
	driver = function(w, opts) return T.driver(w, ANITA, opts) end,
}

-- c with its window open on the rider's or the driver's page (the driver is not Open: while Open the "Can riders see you?" row
-- says it instead, tests/together/together_test.lua)
local function open(w, c, who)
	T.settle(w, 10)
	if who == "driver" then c.W.Char().wizard = true end -- (the set-up is done: the tab shows the console, not "Set up driving")
	c.W.UI.Toggle(true)
	if who == "driver" then c.W.UI.SelectTab("Drive") end
	w:advance(2)
end

-- advances s seconds; neither line may show at any look
local function quiet(w, c, s, what)
	local t0 = w.time
	while w.time - t0 < s do
		w:advance(2)
		eq(times(c, FULL) + times(c, KEPT), 0, what .. ", " .. (w.time - t0) .. " s (" .. list(c) .. ")")
	end
end

for _, who in ipairs({ "rider", "driver" }) do
	test("channel note: " .. who .. ", all chat slots taken: one line says so after the normal wait, and goes once a slot is free", function()
		local w = world()
		local c = WHO[who](w, { channels = 0 })
		fill(c, 20)
		local s = spy(c)
		open(w, c, who)
		quiet(w, c, 70, "quiet during the normal wait")
		w:advance(40)
		eq(times(c, FULL), 1, "the line stands once on the screen")
		eq(times(c, KEPT), 0, "and not the other line")
		w:advance(300)
		eq(times(c, FULL), 1, "still once after five minutes")
		eq(#c.player.channels, 20, "the player's channels are untouched")
		-- the player leaves four of their own channels
		for _ = 1, 4 do table.remove(c.player.channels) end
		w:advance(3)
		eq(times(c, FULL) + times(c, KEPT), 0, "gone as soon as there is room")
		quiet(w, c, 88, "quiet while Wuber joins")
		ok(c.W.OnNetwork(), "on the channel by itself (" .. list(c) .. ")")
		onlyOurs(c, s)
		T.clean(w)
	end)

	test("channel note: " .. who .. ", a normal login and a /reload: never a line", function()
		local w = world()
		local c = WHO[who](w)
		local s = spy(c)
		open(w, c, who)
		quiet(w, c, 130, "login")
		ok(c.W.OnNetwork(), "on the channel (" .. list(c) .. ")")
		onlyOurs(c, s)
		local c2 = w:reload(c)
		local s2 = spy(c2)
		c2.W.UI.Toggle(true)
		if who == "driver" then c2.W.UI.SelectTab("Drive") end
		quiet(w, c2, 130, "/reload")
		ok(c2.W.OnNetwork(), "on the channel after the /reload (" .. list(c2) .. ")")
		onlyOurs(c2, s2)
		T.clean(w)
	end)

	test("channel note: " .. who .. " without General and Trade: no line, and Wuber does not join them", function()
		local w = world()
		local c = WHO[who](w, { channels = 0 })
		c.player.channels = {}
		local s = spy(c)
		open(w, c, who)
		quiet(w, c, 150, "no General, no Trade")
		ok(c.W.OnNetwork(), "on the channel after the wait (" .. list(c) .. ")")
		for _, ch in ipairs(c.player.channels) do ok(not GAME[ch.name], "joined " .. ch.name) end
		onlyOurs(c, s)
		T.clean(w)
	end)

	test("channel note: " .. who .. ", full list at a /reload: the line waits again, then shows once", function()
		local w = world()
		local c = WHO[who](w, { channels = 0 })
		fill(c, 20)
		open(w, c, who)
		w:advance(110)
		eq(times(c, FULL), 1, "setup: the line shows")
		local c2 = w:reload(c)
		c2.W.UI.Toggle(true)
		if who == "driver" then c2.W.UI.SelectTab("Drive") end
		quiet(w, c2, 80, "after the /reload")
		w:advance(30)
		eq(times(c2, FULL), 1, "once after the wait")
		T.clean(w)
	end)

	test("channel note: " .. who .. ", kept off the channel with room in the list: the other line after the normal wait", function()
		local w = world()
		local c = WHO[who](w)
		c.joinFails = true
		w.joinFails = true
		open(w, c, who)
		quiet(w, c, 70, "quiet during the normal wait")
		w:advance(60)
		ok(not c.W.OnNetwork(), "setup: kept off (" .. list(c) .. ")")
		eq(times(c, KEPT), 1, "the line stands once on the screen")
		eq(times(c, FULL), 0, "the list is not called full")
		T.clean(w)
	end)
end

test("channel note: it never comes up in a fight, and a fight does not take it away", function()
	local w = world()
	local c = WHO.driver(w, { channels = 0 })
	fill(c, 20)
	open(w, c, "driver")
	w:enterCombat(c)
	quiet(w, c, 150, "in the fight")
	w:leaveCombat(c)
	w:advance(3)
	eq(times(c, FULL), 1, "after the fight")
	w:enterCombat(c)
	w:advance(10)
	eq(times(c, FULL), 1, "still there in the next fight")
	w:leaveCombat(c)
	T.clean(w)
end)

test("channel note: a rider's list page (Advanced) shows it once, above the list", function()
	local w = world()
	local c = WHO.rider(w, { channels = 0 })
	fill(c, 20)
	c.W.SetAdvanced(true)
	open(w, c, "rider")
	w:advance(110)
	eq(times(c, FULL), 1, "the line")
	T.clean(w)
end)

test("channel note: the signal bars' tooltip no longer says all is well while the channel is missing", function()
	local w = world()
	local c = WHO.rider(w, { channels = 0 })
	fill(c, 20)
	open(w, c, "rider")
	w:advance(110)
	local sig = c.W.UI.state.phone.signal
	local tip = sig.wuberTip.text
	tip = type(tip) == "function" and tip(sig) or tostring(tip)
	ok(tip:find(FULL, 1, true), "the tooltip says it: " .. tip)
	ok(not tip:find("On Wuber's network", 1, true), "and not that all is well: " .. tip)
	T.clean(w)
end)
