-- Sound packs (Settings > Sound > Sound pack): Wuber's own sounds for the driver's and the rider's moments in place of the
-- game's. "Game" is the default and changes nothing; a file the game will not play falls back to the game's sound.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local PACKS = { "calm", "varied", "fantasy" }
local MOMENTS = { "chat_request", "ride_request", "rider_joined", "payment_ready", "paid", "tip", "big_tip", "went_online", "went_offline",
	"portal_call", "no_payment", "summon_failed", "shards_low", "no_answer", "paused", "advert_time", "wuber_hour",
	"driver_accepted", "summon_ready", "arrived" }

local function file(pack, moment)
	return "Interface\\AddOns\\Wuber\\Media\\sound\\" .. pack .. "\\" .. moment .. ".ogg"
end

local function driver()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60 })
	w:advance(1)
	return w, c, c.W
end

-- the sounds fn makes, in order
local function heard(c, fn)
	local n = #c.sounds
	fn()
	local out = {}
	for i = n + 1, #c.sounds do out[#out + 1] = c.sounds[i] end
	return out
end

test("sound pack: Game is the default and every moment keeps the game's sound", function()
	local w, c, W = driver()
	eq(W.db.soundPack, "game", "the default is the game's sounds")
	for _, moment in ipairs(MOMENTS) do
		local s = heard(c, function() W.Sound("alert", nil, moment) end)
		eq(#s, 1, moment .. ": one sound")
		eq(s[1], W.SOUND.alert, moment .. ": the game's own")
	end
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound pack: every pack has a file for every moment and none besides", function()
	local w, c, W = driver()
	for _, pack in ipairs(PACKS) do
		W.db.soundPack = pack
		for _, moment in ipairs(MOMENTS) do
			local s = heard(c, function() W.Sound("alert", nil, moment) end)
			eq(#s, 1, pack .. " " .. moment .. ": one sound")
			eq(s[1], file(pack, moment), pack .. " " .. moment .. ": the pack's file")
			local f = io.open(T.dir .. "/../Wuber/Media/sound/" .. pack .. "/" .. moment .. ".ogg", "rb")
			ok(f, pack .. " " .. moment .. ": the file is there")
			eq(f:read(4), "OggS", pack .. " " .. moment .. ": it is an Ogg file")
			f:close()
		end
	end
	local s = heard(c, function() W.Sound("click") end)
	eq(s[1], W.SOUND.click, "a sound without a moment stays the game's")
	W.db.soundPack = "gone"
	s = heard(c, function() W.Sound("alert", nil, "portal_call") end)
	eq(s[1], W.SOUND.alert, "a pack this version does not know: the game's sound")
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound pack: a file the game will not play falls back to the game's sound", function()
	local w, c, W = driver()
	W.db.soundPack = "calm"
	c.env.PlaySoundFile = function() return nil end -- (files added by an update, before the game was started again)
	local s = heard(c, function() W.Sound("alert", nil, "portal_call") end)
	eq(#s, 1, "one sound") eq(s[1], W.SOUND.alert, "the game's own")
	c.env.PlaySoundFile = function() error("refused") end
	s = heard(c, function() W.Sound("found", nil, "ride_request") end)
	eq(#s, 1, "one sound") eq(s[1], W.SOUND.found, "the game's own")
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound pack: Sounds, the Master channel and the quiet rules hold for a pack too", function()
	local w, c, W = driver()
	W.db.soundPack = "varied"
	local channel
	c.env.PlaySoundFile = function(_, ch) channel = ch return true, 1 end
	W.Sound("alert", nil, "portal_call")
	eq(channel, "SFX", "Master channel off: with the game's sound effects")
	W.db.soundMaster = true
	W.Sound("alert", nil, "portal_call")
	eq(channel, "Master", "Master channel on")
	channel = nil
	-- stub: the real one says "combat" during a fight; this test is about the sound, so there is no fight to stage
	W.QuietWhy = function() return "combat" end
	W.Sound("alert", true, "advert_time")
	eq(channel, nil, "news is held back")
	W.Sound("alert", nil, "portal_call")
	eq(channel, "Master", "what matters now is not")
	channel, W.db.sound = nil, false
	W.Sound("alert", nil, "portal_call")
	eq(channel, nil, "Sounds off: silent")
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound pack: a fare has one sound of the pack, by its tip, and no rising note", function()
	local w, c, W = driver()
	local function paid(name, tip)
		w:advance(6)
		return heard(c, function() W.Fire("DRIVE_PAID", name, 15000 + tip, tip, nil, true, "t", 15000) end)
	end
	W.db.soundPack = "calm"
	for _, x in ipairs({ { "Dan Miller", 0, "paid" }, { "Eve Stone", 2000, "tip" }, { "Cal Reed", 49999, "tip" }, { "Bea Holt", 50000, "big_tip" } }) do
		local s = paid(x[1], x[2])
		eq(#s, 1, x[3] .. ": one sound") eq(s[1], file("calm", x[3]), x[3] .. ": the pack's file")
	end
	W.db.soundPack = "game"
	local s = paid("Dan Miller", 0)
	eq(#s, 2, "Game: the coin and the rising note") eq(s[1], W.SOUND.coin, "the coin") eq(s[2], W.SOUND.fare5, "the run went on meanwhile")
	W.db.soundPack, W.db.driverSounds = "calm", "off"
	eq(#paid("Eve Stone", 0), 0, "Driver sounds off: silent")
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound pack: each driver alert plays the sound of what it is about", function()
	local w, c, W = driver()
	W.db.soundPack = "varied"
	local n = 0
	local function alert(kind, moment)
		w:advance(12)
		n = n + 1
		return heard(c, function() W.Drive.Alert("Something happened " .. n, kind, nil, moment) end)
	end
	for kind, moment in pairs({ portal = "portal_call", shards = "shards_low", nonpayer = "no_payment", raincheck = "summon_failed", away = "paused", advert = "advert_time" }) do
		local s = alert(kind)
		eq(#s, 1, kind .. ": one sound") eq(s[1], file("varied", moment), kind .. ": its own sound")
	end
	eq(alert("info", "no_answer")[1], file("varied", "no_answer"), "an alert that names its moment")
	eq(alert("advert", "wuber_hour")[1], file("varied", "wuber_hour"), "the moment it names goes before its kind")
	eq(alert("info")[1], W.SOUND.alert, "one without a moment stays the game's")
	W.db.driverSounds = "fares"
	eq(#alert("portal"), 0, "Fares only: no alert sound")
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound pack: opening, closing, a request from chat and a new rider in the raid", function()
	local w, c, W = driver()
	W.db.soundPack = "calm"
	W.Drive.opts().watchPublic = true
	W.Drive.opts().autoPublic = false
	local function has(list, moment)
		for _, x in ipairs(list) do if x == file("calm", moment) then return true end end
		return false
	end
	ok(has(heard(c, function() W.Driver.SetOnline(true) w:advance(1) end), "went_online"), "opening")
	ok(W.Drive.IsOpen(), "driver open")
	w:advance(3)
	local dest = W.Drive.Dest() or "Orgrimmar"
	w:addBot("Cal Seeker", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	ok(has(heard(c, function() w:chatFrom("Cal Seeker", "wtb summon to " .. dest, "CHANNEL", "Trade", "Horde") w:advance(1) end), "chat_request"), "a request in public chat")
	local inGroup, inRaid = W.InGroup, W.Drive.InRaid
	-- stub: both say true in a real raid; the join sound is asked for by itself here, so no raid is formed
	W.InGroup, W.Drive.InRaid = function() return true end, function() return true end
	local leads, one = W.Mod("Drive.Leads"), { key = "old rider", name = "Old Rider" }
	leads.RaidJoinSound({ one }, true, 100)
	ok(has(heard(c, function() leads.RaidJoinSound({ one, { key = "new rider", name = "New Rider" } }, true, 110) end), "rider_joined"), "a new rider in the raid")
	W.InGroup, W.Drive.InRaid = inGroup, inRaid
	ok(has(heard(c, function() W.Driver.SetOnline(false, nil, true) w:advance(1) end), "went_offline"), "closing")
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound pack: a whole ride, as the driver and the rider hear it", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", money = 500000 })
	T.settle(w)
	d.W.db.soundPack, r.W.db.soundPack = "varied", "varied"
	d.W.Drive.char().price = 10000
	T.goOnline(d)
	d.W.Drive.SetOpt("autoInvite", false) -- (with it on the invite comes at once and there is no "accepted" to hear)
	w:advance(1)
	local function count(c, moment)
		local n = 0
		for _, x in ipairs(c.sounds) do if x == file("varied", moment) then n = n + 1 end end
		return n
	end
	ok(r.W.RequestRide("anita lift"), "ride requested")
	w:advance(3)
	eq(count(d, "ride_request"), 1, "the driver hears the request")
	d.W.Drive.Do("ACCEPT", T.TESTCHAR)
	w:advance(3)
	eq(count(r, "driver_accepted"), 1, "the rider hears that it was accepted")
	if not r.W.InGroup() then w:invite(d, T.TESTCHAR) w:advance(0.5) r.env.AcceptGroup() w:advance(1) end
	w:move(T.TESTCHAR, "Orgrimmar")
	d.W.Drive.Do("ARRIVED", T.TESTCHAR)
	w:advance(3)
	eq(count(r, "arrived"), 1, "the rider hears the arrival")
	ok(w:openTrade(r, d), "trade opened")
	w:advance(0.2)
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	eq(count(d, "payment_ready"), 1, "the driver hears that the gold is in the trade")
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound pack: the rider hears the accepted ride, the summon and the arrival", function()
	local w, c, W = driver()
	W.db.soundPack = "varied"
	for kind, moment in pairs({ accepted = "driver_accepted", summon = "summon_ready", arrived = "arrived" }) do
		w:advance(8)
		local s = heard(c, function() W.UI.Toast("About " .. kind, kind) end)
		eq(#s, 1, kind .. ": one sound") eq(s[1], file("varied", moment), kind .. ": its own sound")
	end
	W.db.soundPack = "game"
	for kind, id in pairs({ accepted = W.SOUND.found, summon = W.SOUND.alert, arrived = W.SOUND.found }) do
		w:advance(8)
		eq(heard(c, function() W.UI.Toast("Again " .. kind, kind) end)[1], id, kind .. ": as before with Game")
	end
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound pack: the choice in Settings is saved, plays a sample and survives a reload", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local function open()
		if not W.UI.state or not W.UI.state.win or not W.UI.state.win:IsShown() then W.UI.Toggle(true) w:advance(1) end
		W.UI.OpenSettings("sound") w:advance(1)
		return W.UI.settings.controls.soundPack
	end
	local ctl = open()
	ok(ctl, "the control exists") eq(ctl.value, "game", "Game is chosen at first")
	for i, pack in ipairs(PACKS) do
		c:scrollIntoView(ctl.buttons[i + 1])
		local s = heard(c, function() c:clickOn(ctl.buttons[i + 1]) w:advance(0.4) end)
		eq(W.db.soundPack, pack, pack .. " is saved")
		eq(s[#s], file(pack, "paid"), pack .. " plays a sample")
	end
	c = w:reload(c)
	ctx.c, ctx.W, W = c, c.W, c.W
	ctl = open()
	eq(W.db.soundPack, "fantasy", "kept after a reload") eq(ctl.value, "fantasy", "and shown")
	W.db.soundPack = "calm"
	local quiet = heard(c, function() W.UI.UpdateSettings() end)
	eq(ctl.value, "calm", "it follows a change from elsewhere") eq(#quiet, 0, "without a sample")
	eq(#w.errors, 0, "no Lua errors")
end)
