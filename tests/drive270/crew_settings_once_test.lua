-- A captain who comes after a crew Warlock: the crew window asked for the crew's settings when nobody could answer and never asks
-- again, so the captain's window sends them by itself, once (CFG and SVC, Drive.Team settingsFor). Without it her button said
-- "Closed" and she took nobody.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA = "Ana Smith", "Bea Jones"
local BOB, CAM = "Bob Helper", "Cam Helper"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- (3.0.0) Bob and Cam say nothing: the captain's window tells the group once for them whose clickers they are, and its settings
-- (Drive/Team.lua, silentLook). That is one CFG more after each of the captain's logins, and none later.
local QUIET = 1

-- yesterday's crew, as both characters saved it: Ana the captain (open, both summon), Bea hers
local function savedCrew(me)
	local captain = me == ANA
	return { Wuber = {
		chars = { [key(me)] = {
			crew = {
				{ name = captain and BEA or ANA, role = "lock", app = true },
				{ name = BOB, role = "helper", app = false },
				{ name = CAM, role = "helper", app = false },
			},
			captain = captain and "" or ANA,
			wizard = true,
			summoners = captain and { ANA, BEA } or nil,
			drive = captain and true or nil,
		} },
	} }
end

local function login(w, name, saved)
	return w:addClient(name, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved or savedCrew(name), allowMissing = true })
end

-- what this window hears from the crew: heard.CFG, heard.SVC, ... and when the first came
local function listen(w, c)
	local heard = { first = {} }
	c.W.On("CHAT_MSG_ADDON", function(prefix, text, ch)
		if prefix ~= "WUBERT" or ch == "WHISPER" then return end
		local kind = tostring(text):match("^([^~]*)")
		heard[kind] = (heard[kind] or 0) + 1
		heard.first[kind] = heard.first[kind] or w.time
	end)
	return heard
end

local function world()
	local w = H.NewWorld({})
	w.helperEvents = false
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = FAR, class = "ROGUE" }) end
	return w
end

local function knows(bea, ana, why)
	eq(bea.W.Drive.TakesNext(), true, why .. ": she knows the next rider setting")
	eq(table.concat(bea.W.Drive.CastOrder(), ","), key(ANA) .. "," .. key(BEA), why .. ": and who summons, in the captain's order")
	eq(table.concat(ana.W.Drive.CastOrder(), ","), key(ANA) .. "," .. key(BEA), why .. ": the same on the captain's window")
	ok(bea.W.Drive.Plan().title ~= "Closed", why .. ": her button does not say Closed")
end

-- Bea with two clickers first, then Ana logs in and joins them
local function captainLate()
	local w = world()
	local bea = login(w, BEA)
	w:group({ BEA, BOB, CAM })
	w:advance(5)
	local heard = listen(w, bea)
	local ana = login(w, ANA)
	w:join(bea.player, ana.player)
	return w, ana, bea, heard
end

test("crew settings: the captain logs in after the crew Warlock and joins: she takes the second rider", function()
	local w, ana, bea = captainLate()
	w:advance(10)
	knows(bea, ana, "the captain came last")
	for _, n in ipairs({ DAN, EVE }) do
		w:join(bea.player, w:player(n))
		w:advance(1)
		ana.W.Drive.Do("ADD", n)
	end
	w:advance(5)
	ana.W.Drive.Button.Refresh()
	ana:clickOn(ana.env.WuberDriveButton)
	w:advance(2)
	eq(ana.W.Drive.Plan().title, "Summoning Dan")
	eq(bea.W.Drive.Plan().title, "Summon Eve")
	T.clean(w)
end)

test("crew settings: they go once, not with every hello, and not in the first seconds after the login", function()
	local w, ana, bea, heard = captainLate()
	local from = w.time
	w:advance(10)
	eq(heard.CFG, 1 + QUIET, "one CFG, and the one for the quiet clickers")
	eq(heard.SVC, 1, "one SVC")
	ok(heard.first.CFG - from >= 5, "not in the first 5 seconds (" .. (heard.first.CFG - from) .. ")")
	w:advance(120)
	ok(heard.HI >= 8, "she said hello again and again (" .. tostring(heard.HI) .. ")")
	eq(heard.CFG, 1 + QUIET, "still the same two minutes later")
	eq(heard.SVC, 1, "still one SVC")
	eq(heard.BLK or heard.TPL, nil, "and no whole sync")
	w:join(bea.player, w:player(DAN)) -- (a roster change is no new meeting)
	w:advance(40)
	eq(heard.CFG, 1 + QUIET, "a rider joining sends nothing more")
	knows(bea, ana, "two minutes later")
	T.clean(w)
end)

test("crew settings: the captain disconnects and comes back; she has what the captain changed meanwhile", function()
	local w, ana, bea, heard = captainLate()
	w:advance(20)
	local saved = w:logout(ana)
	w:advance(40)
	saved.Wuber.chars[key(ANA)].price = 70000
	local before = heard.CFG
	ana = login(w, ANA, saved)
	w:advance(20)
	knows(bea, ana, "back after a disconnect")
	eq(bea.W.Drive.char().price, 70000, "the captain's price")
	eq(heard.CFG, before + 1 + QUIET, "once for the return")
	w:advance(60)
	eq(heard.CFG, before + 1 + QUIET, "and not again")
	T.clean(w)
end)

test("crew settings: the captain is kicked and back within two minutes: what changed meanwhile comes with the return, once", function()
	local w, ana, bea, heard = captainLate()
	w:advance(20)
	w:leave(ANA, "removed")
	w:advance(5)
	ana.W.Drive.TakesNext = function() return false end -- stub: her Wuber is older than 3.0.0 and she switched it off (alone: nobody hears it)
	w:advance(60)
	eq(bea.W.Drive.TakesNext(), true, "she cannot know yet")
	local cfg, svc = heard.CFG, heard.SVC
	w:join(bea.player, ana.player)
	w:advance(20)
	eq(bea.W.Drive.TakesNext(), false, "she has the changed setting")
	eq(heard.CFG, cfg + 1, "one CFG for the return")
	eq(heard.SVC, svc + 1, "one SVC")
	w:advance(60)
	eq(heard.CFG, cfg + 1, "and not again")
	T.clean(w)
end)

test("crew settings: both come back at the same time: she has them, from one sync", function()
	local w, ana, bea = captainLate()
	w:advance(20)
	local sa, sb = w:logout(ana), w:logout(bea)
	w:advance(30)
	ana, bea = login(w, ANA, sa), login(w, BEA, sb)
	local heard = listen(w, bea)
	w:advance(20)
	knows(bea, ana, "both back at once")
	w:advance(60)
	eq(heard.CFG, 1 + QUIET, "one CFG (the sync she asked for), none on top")
	eq(heard.SVC, 1, "one SVC")
	T.clean(w)
end)

test("crew settings: a crew window that joins its captain gets the sync it asks for and nothing on top", function()
	local w = world()
	local ana = login(w, ANA)
	w:group({ ANA, BOB, CAM })
	w:advance(5)
	local bea = login(w, BEA)
	local heard = listen(w, bea)
	w:join(ana.player, bea.player)
	w:advance(60)
	knows(bea, ana, "she came last")
	eq(heard.CFG, 1 + QUIET, "one CFG")
	eq(heard.SVC, 1, "one SVC")
	T.clean(w)
end)
