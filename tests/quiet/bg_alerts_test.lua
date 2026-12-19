-- (2.8.2) "Alerts in battlegrounds" (Settings, Driving; off by default). A driver asked for alerts in battlegrounds. With it on,
-- inside a battleground only (IsInInstance's second value "pvp") news is not held back for the instance: a possible buyer in
-- public chat rings and is kept on the list, a favourite or a watched place note shows. A fight still holds pop-ups back.
-- Arenas, dungeons and raids stay quiet, and nothing is ever invited or whispered by itself inside an instance.
-- Real chat lines and toasts; the sounds are the ones the fake game was asked to play.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)

local ZED = "A driver to Ratchet is online"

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

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function invitesTo(w, name)
	local n, k = 0, key(name)
	for _, inv in ipairs(w.invites) do
		if key(inv.to) == k then n = n + 1 end
	end
	return n
end

-- a settled rider; bg: the setting's value
local function rider(bg)
	local w, c = L.settled()
	L.noNews(w, c)
	c.W.db.bgAlerts = bg or nil
	w:advance(5)
	return w, c
end

-- go into an instance of this kind ("pvp", "arena", "party", "raid"); the loading screen's wait is over afterwards
local function enter(w, c, kind)
	c.player.instance = kind
	c:fire("PLAYER_LEAVING_WORLD")
	c:fire("PLAYER_ENTERING_WORLD", false, false)
	w:advance(6)
end

-- an open driver with the defaults ("Pause driving when I am away, in an instance or on a flight" on), reading public chat
local function driver(bg)
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = c.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	c.W.db.bgAlerts = bg or nil
	ok(DR.SetOpen(true), "open")
	w:advance(10)
	return w, c, DR
end

local function trade(w, c, name)
	w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = c.player.faction })
	w:chatFrom(name, "WTB summon to Orgrimmar", "CHANNEL", "Trade", c.player.faction)
	w:advance(0.5)
end

test("bg alerts: off by default, a battleground holds news back like any instance", function()
	local w, c = rider()
	eq(c.W.db.bgAlerts, nil, "off by default")
	enter(w, c, "pvp")
	eq(c.W.InBattleground(), true, "in a battleground")
	eq(c.W.QuietWhy(), "instance", "news waits")
	local n = #c.sounds
	c.W.UI.Toast(ZED, "watch")
	w:advance(3)
	ok(not sees(c, ZED), "not on screen")
	eq(count(c.sounds, c.W.SOUND.found, n), 0, "no sound")
	T.clean(w)
end)

test("bg alerts: on, inside a battleground news comes as in the open world, with its sound", function()
	local w, c = rider(true)
	enter(w, c, "pvp")
	eq(c.W.NewsHeldInside(), false, "the battleground lets news through")
	eq(c.W.QuietWhy(), nil, "nothing holds news back")
	local n = #c.sounds
	c.W.UI.Toast(ZED, "watch")
	w:advance(3)
	ok(sees(c, ZED), "on screen")
	eq(count(c.sounds, c.W.SOUND.found, n), 1, "one sound with it")
	T.clean(w)
end)

test("bg alerts: on, a fight in a battleground still holds the pop-up back until it ends", function()
	local w, c = rider(true)
	enter(w, c, "pvp")
	w:enterCombat(c)
	w:advance(0.1)
	eq(c.W.QuietWhy(), "combat", "the fight is the reason")
	c.W.UI.Toast(ZED, "watch")
	w:advance(3)
	ok(not sees(c, ZED), "not on screen in the fight")
	w:leaveCombat(c)
	w:advance(2)
	ok(sees(c, ZED), "on screen after the fight")
	T.clean(w)
end)

for _, kind in ipairs({ { "arena", "an arena" }, { "party", "a dungeon" }, { "raid", "a raid" } }) do
	test("bg alerts: on, " .. kind[2] .. " stays quiet", function()
		local w, c = rider(true)
		enter(w, c, kind[1])
		eq(c.W.InBattleground(), false, "not a battleground")
		eq(c.W.QuietWhy(), "instance", "news waits")
		local n = #c.sounds
		c.W.UI.Toast(ZED, "watch")
		w:advance(3)
		ok(not sees(c, ZED), "not on screen")
		eq(count(c.sounds, c.W.SOUND.found, n), 0, "no sound")
		T.clean(w)
	end)
end

test("bg alerts: on, a buyer in Trade chat rings in a battleground and is kept, never invited or whispered", function()
	local w, c, DR = driver(true)
	enter(w, c, "pvp")
	eq(DR.AutoPauseReason(), "instance", "driving stays paused in the battleground")
	local n = #c.sounds
	trade(w, c, "Dan Miller")
	eq(count(c.sounds, c.W.SOUND.lead, n), 1, "the buyer's sound")
	local rec = DR.Find("Dan Miller")
	ok(rec ~= nil, "on the list")
	eq(rec and rec.state, "lead", "as a lead")
	w:advance(5)
	eq(invitesTo(w, "Dan Miller"), 0, "not invited")
	eq(#w:whispersTo("Dan Miller", "reply"), 0, "not whispered")
	T.clean(w)
end)

test("bg alerts: off, a buyer in Trade chat in a battleground is silent and not kept; arena and dungeon stay silent with it on", function()
	local w, c, DR = driver(false)
	enter(w, c, "pvp")
	local n = #c.sounds
	trade(w, c, "Dan Miller")
	eq(count(c.sounds, c.W.SOUND.lead, n), 0, "no sound")
	eq(DR.Find("Dan Miller"), nil, "not kept")
	eq(invitesTo(w, "Dan Miller"), 0, "not invited")
	T.clean(w)
	for _, kind in ipairs({ "arena", "party" }) do
		local w2, c2, DR2 = driver(true)
		enter(w2, c2, kind)
		local n2 = #c2.sounds
		trade(w2, c2, "Eve Stone")
		eq(count(c2.sounds, c2.W.SOUND.lead, n2), 0, kind .. ": no sound")
		eq(DR2.Find("Eve Stone"), nil, kind .. ": not kept")
		eq(invitesTo(w2, "Eve Stone"), 0, kind .. ": not invited")
		eq(#w2:whispersTo("Eve Stone", "reply"), 0, kind .. ": not whispered")
		T.clean(w2)
	end
end)

-- (review of 2.8.2) every battleground is a raid group in the real game (IsInRaid is true there)
local function raidGroup(c)
	c.player.group = { members = { c.player.name }, raid = true }
end

-- a rider watching Ratchet in a battleground (a raid group), and a driver to Ratchet coming online
local function watchInBattleground(bg)
	local w = T.newWorld()
	local d1 = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	r.W.db.bgAlerts = bg or nil
	r.W.db.watch[r.W.WatchKey("Ratchet")] = true
	local got = 0
	r.W.Listen("WATCH_HIT", function() got = got + 1 end)
	enter(w, r, "pvp")
	raidGroup(r)
	eq(r.W.InBattleground(), true, "setup: in a battleground")
	eq(r.env.IsInRaid(), true, "setup: a raid group")
	T.goOnline(d1)
	local n = 0
	while got < 1 and n < 40 do w:advance(0.5) n = n + 1 end
	return w, got
end

test("bg alerts: on, a watched place's alert comes in a battleground although a battleground is a raid group", function()
	local w, got = watchInBattleground(true)
	eq(got, 1, "the watched place's alert")
	T.clean(w)
end)

test("bg alerts: off, a watched place's alert waits in a battleground (a raid group)", function()
	local w, got = watchInBattleground(false)
	eq(got, 0, "no alert")
	T.clean(w)
end)

test("bg alerts: on, the crew not complete in a battleground still keeps a Trade buyer as a lead, nothing goes out", function()
	local w, c, DR = driver(true)
	c.crewRule = true
	enter(w, c, "pvp")
	raidGroup(c)
	eq(DR.AutoPauseReason(), "crew", "setup: the crew stops first")
	local n = #c.sounds
	trade(w, c, "Dan Miller")
	eq(count(c.sounds, c.W.SOUND.lead, n), 1, "the buyer's sound")
	local rec = DR.Find("Dan Miller")
	eq(rec and rec.state, "lead", "kept as a lead")
	w:advance(5)
	eq(invitesTo(w, "Dan Miller"), 0, "not invited")
	eq(#w:whispersTo("Dan Miller", "reply"), 0, "not whispered")
	T.clean(w)
end)

for _, bg in ipairs({ true, false }) do
	test("bg alerts: " .. (bg and "on" or "off") .. ", with the automatic pause off a battleground still never invites or whispers a Trade buyer", function()
		local w, c, DR = driver(bg)
		DR.opts().autoPause = false
		enter(w, c, "pvp")
		raidGroup(c)
		local n = #c.sounds
		trade(w, c, "Dan Miller")
		w:advance(5)
		eq(invitesTo(w, "Dan Miller"), 0, "not invited")
		eq(#w:whispersTo("Dan Miller", "reply"), 0, "not whispered")
		eq(count(c.sounds, c.W.SOUND.lead, n), bg and 1 or 0, bg and "the buyer's sound" or "no sound")
		local rec = DR.Find("Dan Miller")
		if bg then eq(rec and rec.state, "lead", "kept as a lead") else eq(rec, nil, "not kept") end
		T.clean(w)
	end)
end
