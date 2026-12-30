-- The quiet rules (2.8): one answer, W.QuietWhy, decides when news may come (a favourite or a watched place online, an advert that
-- is due; a possible buyer heard in chat has its own rule, away_driver_test.lua): not in a fight, a loading screen, a dungeon or while away; never as a pile; never over
-- a toast that matters now. A summon that is ready and a rider who asked always get through.
-- Everything is read off the screen, and clicked with c:clickOn.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)

local MIA, ZED, KAI = "Mia is online", "A driver to Ratchet is online", "Kai is online"

local function sees(c, part)
	for _, txt in ipairs(c:visibleTexts()) do
		if txt:find(part, 1, true) then return true end
	end
	return false
end

local function count(list, id, from)
	local n = 0
	for i = (from or 0) + 1, #list do if list[i] == id then n = n + 1 end end
	return n
end

local function rider()
	local w, c = L.settled()
	w:advance(1)
	w:advance(5)
	return w, c
end

local function driver()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60 })
	w:advance(15)
	c.W.Drive.SetOpen(true)
	w:advance(10)
	return w, c
end

-- each reason for quiet: how the player gets into it and out again
local QUIET = {
	{ "combat", function(w, c) w:enterCombat(c) end, function(w, c) w:leaveCombat(c) end },
	{ "instance", function(_, c) c.player.instance = "party" end, function(_, c) c.player.instance = nil end },
	{ "away", function(_, c) c.player.afk = true end, function(_, c) c.player.afk = nil end },
	{ "loading", function(_, c) c:fire("PLAYER_LEAVING_WORLD") end, function(_, c) c:fire("PLAYER_ENTERING_WORLD", false, false) end },
}

for _, q in ipairs(QUIET) do
	test("quiet rules: news waits, without a sound, and shows after it: " .. q[1], function()
		local w, c = rider()
		eq(c.W.QuietWhy(), nil, "control: nothing holds news back")
		q[2](w, c)
		w:advance(0.1)
		eq(c.W.QuietWhy(), q[1], "the reason")
		local n = #c.sounds
		c.W.UI.Toast(ZED, "watch")
		w:advance(3)
		ok(not sees(c, ZED), "not on screen")
		eq(count(c.sounds, c.W.SOUND.found, n), 0, "no sound")
		q[3](w, c)
		w:advance(q[1] == "loading" and 6.5 or 2)
		ok(sees(c, ZED), "on screen afterwards")
		eq(count(c.sounds, c.W.SOUND.found, n), 1, "one sound with it")
		T.clean(w)
	end)

	test("quiet rules: a summon that is ready gets through with its sound: " .. q[1], function()
		local w, c = rider()
		q[2](w, c)
		w:advance(0.1)
		local n = #c.sounds
		c.W.UI.Toast("Accept the summon to Orgrimmar!", "summon")
		w:advance(0.3)
		ok(sees(c, "Accept the summon to Orgrimmar!"), "on screen at once")
		eq(count(c.sounds, c.W.SOUND.ready, n), 1, "with its sound")
		T.clean(w)
	end)
end

test("quiet rules: after a fight the two newest notes show one after the other with one sound, not a pile", function()
	local w, c = rider()
	w:enterCombat(c)
	local n = #c.sounds
	c.W.UI.Toast("First place online", "watch")
	c.W.UI.Toast("Second place online", "watch")
	c.W.UI.Toast("Third place online", "watch")
	w:advance(2)
	w:leaveCombat(c)
	local first, second, third
	local both, longest = 0, 0
	for _ = 1, 40 do
		w:advance(0.5)
		local b, d = sees(c, "Second place online"), sees(c, "Third place online")
		first, second, third = first or sees(c, "First place online"), second or b, third or d
		both = b and d and both + 1 or 0
		longest = math.max(longest, both)
	end
	ok(not first, "the oldest is left out")
	ok(second and third, "the two newest were on screen")
	ok(longest <= 1, "never side by side (one may still be fading as the next slides in)")
	eq(count(c.sounds, c.W.SOUND.found, n), 1, "one sound for both")
	T.clean(w)
end)

test("quiet rules: the same news twice in a fight shows once", function()
	local w, c = rider()
	w:enterCombat(c)
	c.W.UI.Toast(ZED, "watch")
	c.W.UI.Toast(ZED, "watch")
	w:leaveCombat(c)
	local times, was = 0, false
	for _ = 1, 50 do
		w:advance(0.5)
		local is = sees(c, ZED)
		if is and not was then times = times + 1 end
		was = is
	end
	eq(times, 1, "once")
	T.clean(w)
end)

test("quiet rules: news does not push \"Accept the summon\" off the screen; it comes after it", function()
	local w, c = rider()
	c.W.UI.Toast("Accept the summon to Orgrimmar!", "summon")
	w:advance(0.5)
	c.W.UI.Toast(MIA, "favonline")
	w:advance(1)
	ok(sees(c, "Accept the summon to Orgrimmar!"), "the summon is still on screen")
	ok(not sees(c, MIA), "the news waits")
	w:advance(6)
	ok(sees(c, MIA), "and then shows")
	T.clean(w)
end)

test("quiet rules: a held favourite who stopped driving meanwhile is not announced; one who still drives is, and its Ride button works", function()
	local w, c = rider()
	local W = c.W
	local rode
	local drives = { [MIA] = true, [KAI] = false }
	c.player.instance = "party"
	for _, name in ipairs({ MIA, KAI }) do
		W.UI.Toast(name, "favonline", nil, nil, { label = "Ride", fn = function() rode = name end }, function() return drives[name] end)
	end
	w:advance(1800) -- half an hour in the dungeon
	c.player.instance = nil
	w:advance(2)
	ok(sees(c, MIA), "still driving: said")
	ok(not sees(c, KAI), "gone: not said")
	c:clickText("Ride")
	eq(rode, MIA, "the Ride button on the screen takes the click")
	w:advance(15)
	ok(not sees(c, KAI), "nor later")
	T.clean(w)
end)

test("quiet rules: an advert reminder waits for the fight to end and its alert makes no noise in it; a portal call comes at once", function()
	local w, c = driver()
	local W = c.W
	w:enterCombat(c)
	local n = #c.sounds
	W.Drive.Alert("Time to advertise: click Advertise.", "advert")
	w:advance(0.5)
	ok(not sees(c, "Time to advertise"), "not in the fight")
	eq(#c.sounds, n, "and silent")
	W.Drive.Alert("Click the summoning portal - Dan is on the way!", "portal")
	w:advance(0.5)
	ok(sees(c, "Click the summoning portal"), "the portal call is on screen in the fight")
	eq(count(c.sounds, W.SOUND.alert, n), 1, "with its sound")
	w:advance(12)
	w:leaveCombat(c)
	w:advance(3)
	ok(sees(c, "Time to advertise"), "the reminder comes after the fight")
	T.clean(w)
end)

test("quiet rules: an advert reminder from minutes ago is old news and is dropped", function()
	local w, c = driver()
	w:enterCombat(c)
	c.W.UI.Toast("Time to advertise: click Advertise.", "advert")
	w:advance(180)
	w:leaveCombat(c)
	w:advance(5)
	ok(not sees(c, "Time to advertise"), "not said")
	T.clean(w)
end)

test("quiet rules: a sound marked as news makes no noise in a fight, and plays out of one", function()
	local w, c = driver()
	local W = c.W
	w:enterCombat(c)
	local n = #c.sounds
	W.Sound("lead", true)
	eq(#c.sounds, n, "silent in the fight")
	W.Sound("lead")
	eq(#c.sounds, n + 1, "control: a sound that is not news plays")
	w:leaveCombat(c)
	w:advance(1)
	n = #c.sounds
	W.Sound("lead", true)
	eq(#c.sounds, n + 1, "plays after the fight")
	T.clean(w)
end)

test("quiet rules: a rider who asks a driver gets through a fight, with the sound", function()
	local w, c = driver()
	w:enterCombat(c)
	local n = #c.sounds
	c.W.Drive.Request("Dan", "whisper", "summon pls")
	w:advance(0.3)
	ok(sees(c, "Dan asked for a summon"), "on screen in the fight")
	eq(count(c.sounds, c.W.SOUND.request, n), 1, "with its sound")
	T.clean(w)
end)

test("quiet rules: the answer to your own click comes at once in a dungeon: a favourite picked, a bounty pinned", function()
	local w, c = rider()
	c.player.instance = "party"
	w:advance(0.1)
	eq(c.W.QuietWhy(), "instance", "news waits here")
	c.W.UI.ToggleFav("Mia", "Mia")
	w:advance(0.3)
	ok(sees(c, "is a favourite"), "the favourite is confirmed")
	w:advance(8)
	c.W.UI.PinBounty("Ratchet", 5000)
	w:advance(0.3)
	ok(sees(c, "Drivers see you want"), "the bounty is confirmed")
	T.clean(w)
end)

test("quiet rules: a held driver note is said only if she still drives first-hand: not when she closed, went, or is only hearsay", function()
	for _, case in ipairs({ { "open", true }, { "closed", false }, { "gone", false }, { "told", false } }) do
		local w, c = rider()
		local W = c.W
		local key = W.Key("Zed")
		local row = { key = key, name = "Zed", addr = "Zed", state = "open", price = 4000, dest = "Ratchet", via = "WHISPER" }
		row.heard, row.whisperAt = c.env.GetTime(), c.env.GetTime()
		W.drivers[key] = row
		c.player.instance = "party"
		W.Fire("WATCH_HIT", row, 1)
		w:advance(2)
		ok(not sees(c, "A driver to Ratchet is online"), case[1] .. ": waits in the dungeon")
		if case[1] == "closed" then row.state = "closed" elseif case[1] == "gone" then W.drivers[key] = nil elseif case[1] == "told" then row.told = true end
		c.player.instance = nil
		w:advance(2)
		eq(sees(c, "A driver to Ratchet is online"), case[2], case[1])
		T.clean(w)
	end
end)
