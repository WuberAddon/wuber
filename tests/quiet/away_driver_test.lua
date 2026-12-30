-- An open driver who is away from the keyboard, on purpose not paused ("Pause driving when I am away, ..." off), hears every
-- person who wants a ride: being away holds back news, never a buyer. A line in public chat and a stranger joining the raid
-- stay quiet in a fight and in a dungeon; a whisper, a rider on the list, the portal call and a payment never do.
-- Real chat lines, whispers and joins; the sounds are the ones the fake game was asked to play.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function sees(c, part)
	for _, txt in ipairs(c:visibleTexts()) do
		if txt:find(part, 1, true) then return true end
	end
	return false
end

-- how often a sound played since the last mark
local function ear(c)
	local from = #c.sounds
	return function(which)
		local n = 0
		for i = from + 1, #c.sounds do
			if c.sounds[i] == c.W.SOUND[which] then n = n + 1 end
		end
		return n
	end
end

-- autoPause: the setting "Pause driving when I am away, in an instance or on a flight"
local function driver(autoPause)
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = c.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, false
	DR.SetOpt("autoPause", autoPause)
	ok(DR.SetOpen(true), "open")
	w:advance(10)
	return w, c, DR
end

local function away(w, c, on)
	c.player.afk = on or nil
	c:fire("PLAYER_FLAGS_CHANGED", "player")
	w:advance(0.5)
end

local function trade(w, c, name, text)
	w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = c.player.faction })
	w:chatFrom(name, text or "WTB summon to Orgrimmar", "CHANNEL", "Trade", c.player.faction)
	w:advance(0.5)
end

local function whisper(w, c, name)
	w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = c.player.faction })
	w:botWhisper(name, c, "summon pls")
	w:advance(0.5)
end

-- the driver leads a raid of strangers; the first look at the roster is done
local function raid(w, c)
	local names = { c.player.name }
	for i = 1, 5 do
		names[#names + 1] = "Raider " .. ({ "Ash", "Birch", "Cedar", "Elm", "Fir" })[i]
		w:addBot(names[#names], { spot = "Orgrimmar", faction = c.player.faction })
	end
	w:group(names)
	w:advance(5)
	ok(c.W.Drive.InRaid(), "in a raid")
end

local function joins(w, c, name)
	local p = w:player(name)
	if not p then w:addBot(name, { spot = "Orgrimmar", faction = c.player.faction }) p = w:player(name) end
	w:join(c.player, p)
	w:rosterChanged(p.group)
	w:advance(0.5)
end

test("away driver: open and not paused, a buyer in Trade chat rings while away", function()
	local w, c, DR = driver(false)
	away(w, c, true)
	eq(c.W.QuietWhy(), "away", "away for news")
	eq(DR.AutoPauseReason(), nil, "but driving")
	local heard = ear(c)
	trade(w, c, "Dan Miller")
	ok(DR.Find("Dan Miller"), "on the list")
	eq(heard("lead"), 1, "the sound")
	T.clean(w)
end)

test("away driver: open and not paused, a whisper asking for a summon sounds and shows while away", function()
	local w, c = driver(false)
	away(w, c, true)
	local heard = ear(c)
	whisper(w, c, "Dan Miller")
	eq(heard("request"), 1, "the sound")
	ok(sees(c, "Dan asked for a summon"), "on screen")
	T.clean(w)
end)

test("away driver: the portal call and a payment sound while away; low shards and the advert reminder wait", function()
	local w, c, DR = driver(false)
	away(w, c, true)
	local heard = ear(c)
	DR.Alert("Click the summoning portal - Dan is on the way!", "portal")
	eq(heard("alert"), 1, "the portal call")
	c.W.Fire("DRIVE_PAID", "Dan Miller", 10000, 2000, c.W.myKey, true, "t", 8000)
	eq(heard("tip"), 1, "the tip")
	DR.Alert("2 Soul Shards left.", "shards")
	DR.Alert("Time to advertise: click Advertise.", "advert")
	eq(heard("alert"), 1, "news stays quiet")
	T.clean(w)
end)

test("away driver: paused, a line in Trade chat is silent, by the setting and by hand; a whisper still sounds", function()
	for _, how in ipairs({ "setting", "by hand" }) do
		local w, c, DR = driver(how == "setting")
		if how == "by hand" then DR.SetPaused(true) end
		away(w, c, true)
		ok(how == "by hand" and DR.IsPaused() or DR.AutoPauseReason() == "away", how .. ": paused")
		local heard = ear(c)
		trade(w, c, "Dan Miller")
		eq(heard("lead"), 0, how .. ": silent")
		whisper(w, c, "Eve Stone")
		eq(heard("request"), 1, how .. ": who asked this driver is heard")
		T.clean(w)
	end
end)

test("away driver: a rider who is away hears no buyer in Trade chat, and news waits until they are back", function()
	local w = T.newWorld()
	local c = T.rider(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(10)
	away(w, c, true)
	local heard = ear(c)
	trade(w, c, "Dan Miller")
	c.W.UI.Toast("A driver to Ratchet is online", "watch")
	w:advance(3)
	eq(heard("lead") + heard("request"), 0, "silent")
	ok(not sees(c, "A driver to Ratchet is online"), "the news waits")
	away(w, c, false)
	w:advance(3)
	ok(sees(c, "A driver to Ratchet is online"), "and comes")
	T.clean(w)
end)

test("away driver: a buyer in Trade chat rings just after a loading screen, not in a fight or a dungeon, away or not", function()
	for _, afk in ipairs({ false, true }) do
		local w, c = driver(false)
		away(w, c, afk)
		c:fire("PLAYER_LEAVING_WORLD")
		c:fire("PLAYER_ENTERING_WORLD", false, false)
		eq(c.W.QuietWhy(), "loading", "just loaded")
		local heard = ear(c)
		trade(w, c, "Dan Miller")
		eq(heard("lead"), 1, "after loading")
		w:advance(10)
		c.player.instance = "party"
		heard = ear(c)
		trade(w, c, "Eve Stone")
		eq(heard("lead"), 0, "in a dungeon")
		c.player.instance = nil
		w:advance(10)
		w:enterCombat(c)
		heard = ear(c)
		trade(w, c, "Finn Hale")
		eq(heard("lead"), 0, "in a fight")
		-- a silent one uses up no gap between sounds
		w:leaveCombat(c)
		trade(w, c, "Gus Reed")
		eq(heard("lead"), 1, "right after the fight")
		T.clean(w)
	end
end)

test("away driver: a whisper asking for a summon sounds at once in a fight, a dungeon and after a loading screen", function()
	local INTO = {
		fight = function(w, c) w:enterCombat(c) end,
		dungeon = function(_, c) c.player.instance = "party" end,
		loading = function(_, c) c:fire("PLAYER_LEAVING_WORLD") c:fire("PLAYER_ENTERING_WORLD", false, false) end,
	}
	for name, into in pairs(INTO) do
		local w, c = driver(false)
		away(w, c, true)
		into(w, c)
		local heard = ear(c)
		whisper(w, c, "Dan Miller")
		eq(heard("request"), 1, name .. ": the sound")
		ok(sees(c, "Dan asked for a summon"), name .. ": on screen")
		T.clean(w)
	end
end)

test("away driver: someone joining the raid sounds while away", function()
	local w, c = driver(false)
	raid(w, c)
	away(w, c, true)
	local heard = ear(c)
	joins(w, c, "Dan Miller")
	eq(heard("invite"), 1, "the sound")
	T.clean(w)
end)

test("away driver: in a fight a rider on the list joining the raid sounds, a stranger does not and takes no gap", function()
	local w, c, DR = driver(false)
	raid(w, c)
	whisper(w, c, "Dan Miller")
	ok(DR.Find("Dan Miller"), "on the list")
	w:enterCombat(c)
	w:advance(2)
	local heard = ear(c)
	joins(w, c, "Eve Stone")
	eq(heard("invite"), 0, "a stranger: silent")
	joins(w, c, "Dan Miller")
	eq(heard("invite"), 1, "the rider who asked: heard")
	T.clean(w)
end)
