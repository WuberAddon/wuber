-- The raid marker on a summoned rider ("Mark the player being summoned", 2.9.5 to 2.9.11) is gone: the client restricts
-- SetRaidTarget, and Wuber called it from the cast's own events, never from a click. Nothing in Wuber sets, clears or reuses a
-- marker any more and the switch is not shown. A player who has it saved on keeps the saved value; nothing reads it.
-- The fake game answers a restricted call outside a click as the game does (tests/lib/restricted.lua).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local DAN, EVA = "Dan Miller", "Eva West"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

-- the player's own file has the switch on, as 2.9.5 to 2.9.11 saved it
local function savedOn(w, c)
	c.W.Drive.opts().summonMarker = true
	c = w:reload(c)
	w:advance(1)
	eq(c.W.Drive.opts().summonMarker, true, "the saved value is still there after a reload")
	return c
end

-- every refusal the game sent this client, and every try at a raid marker (the calls still go to the fake game)
local function watch(c)
	local seen = { refused = 0, tries = 0 }
	local f = c.env.CreateFrame("Frame")
	for _, e in ipairs({ "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED" }) do f:RegisterEvent(e) end
	f:SetScript("OnEvent", function() seen.refused = seen.refused + 1 end)
	c.env.GetRaidTargetIndex = function() return nil end -- stub: the fake game has no reader: nobody wears a marker
	local real = c.env.SetRaidTarget
	ok(type(real) == "function", "the fake game has SetRaidTarget")
	c.env.SetRaidTarget = function(...) seen.tries = seen.tries + 1 return real(...) end
	return seen
end

local function press(c)
	local b = c.env.WuberDriveButton
	ok(b and H.visible(b), c.player.name .. ": the big button")
	return c:clickOn(b)
end

local function party(on)
	local w = H.NewWorld({ restricted = true })
	local names = { ANA, BEA, CAL }
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(ANA, names, ANA) } })
	w:addClient(BEA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(BEA, names, ANA) } })
	w:addClient(CAL, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(CAL, names, ANA) } })
	w:group(names)
	w:advance(1)
	if on then ana = savedOn(w, ana) end
	ana.W.Drive.SetOpen(true)
	w:advance(2)
	return w, ana
end

local function rideFor(w, c, rider)
	w:addBot(rider)
	w:botWhisper(rider, c, "summon pls")
	w:advance(3.5)
	ok(c.W.Drive.units[key(rider)], rider .. " joined the party")
	press(c)
	w:advance(1)
	ok(c.W.Drive.cast, "the summon of " .. rider .. " is under way")
end

-- Every place the old marker was set, cleared, put off or used again, each in a scene of its own: the switch is saved on, Dan's
-- summon is under way, then `body` runs; the game must have refused nothing and nobody may have tried a marker.
local function scene(name, body)
	test("drive.marker: saved on, " .. name, function()
		local w, ana = party(true)
		local seen = watch(ana)
		rideFor(w, ana, DAN)
		body(w, ana, ana.W.Drive)
		w:advance(1)
		eq(seen.refused, 0, "the game refused nothing")
		eq(seen.tries, 0, "no raid marker was tried")
		T.clean(w)
	end)
end

scene("a summon starts from the big button", function() end)

scene("the rider lands", function(w, _, DR)
	DR.CastFinish(true)
	w:advance(0.5)
	DR.SetState(DR.customers[key(DAN)], "arrived")
end)

scene("the ride is over", function(w, _, DR)
	DR.CastFinish(true)
	w:advance(0.5)
	DR.Remove(DR.customers[key(DAN)], "done")
end)

scene("the rider leaves the group", function(w, _, DR)
	DR.CastFinish(true)
	w:leave(DAN)
end)

scene("the ride ends in a fight and the fight ends later", function(w, ana, DR)
	DR.CastFinish(true)
	w:enterCombat(ana)
	DR.Remove(DR.customers[key(DAN)], "done")
	w:advance(1)
	w:leaveCombat(ana)
end)

scene("a second rider's summon follows", function(w, ana, DR)
	DR.CastFinish(true)
	w:advance(0.5)
	w:addBot(EVA)
	w:botWhisper(EVA, ana, "summon pls")
	w:advance(3.5)
	ok(DR.units[key(EVA)], "Eva joined the party")
	DR.castIntent = { name = EVA, at = ana.W.Now() }
	ana:fire("UNIT_SPELLCAST_START", "player", "cast-eva", DR.RITUAL_ID)
	ok(DR.cast, "her summon is under way")
	DR.CastFinish(true)
end)

scene("the driver pauses", function(w, _, DR)
	DR.CastFinish(true)
	DR.SetPaused(true)
	w:advance(0.5)
	DR.SetPaused(false)
end)

scene("the driver closes", function(_, _, DR)
	DR.CastFinish(true)
	DR.SetOpen(false)
end)

scene("the driver leaves the group", function(w, _, DR)
	DR.CastFinish(true)
	w:leave(ANA)
end)

test("drive.marker: saved on, raid summons: a raider's summon starts, and their row is taken off", function()
	local w = H.NewWorld({})
	local LEA, DRU = "Lea Dorn", "Dru Oak"
	w:addBot(LEA, { spot = SPOT, class = "WARRIOR" })
	local dru = w:addClient(DRU, { spot = SPOT, class = "DRUID" })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK" })
	local names = { LEA, DRU, CAL }
	for i = 1, 5 do
		local n = "Raider R" .. i
		w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR" })
		names[#names + 1] = n
	end
	w:group(names)
	cal.player.group.leader = CAL -- a raid's marker needed the lead or an assistant
	w:setAssist(DRU, true)
	cal = savedOn(w, cal)
	T.settle(w)
	ok(dru.W.Drive.SetMode("raid"))
	ok(dru.W.Drive.RaidPick(CAL, true))
	w:advance(1)
	cal.W.Drive.AnswerOffer(DRU, true)
	w:advance(3)
	ok(dru.W.Drive.SetOpen(true), "Start raid summons")
	w:advance(2)
	local seen = watch(cal)
	ok(dru.W.Drive.RaidAdd("Raider R1"), "R1 queued")
	w:advance(3)
	press(cal)
	w:advance(0.5)
	ok(cal.W.Drive.cast, "the summon is under way")
	cal.W.Drive.CastFinish(true)
	w:advance(0.5)
	ok(dru.W.Drive.RaidDrop("Raider R1", "done"), "R1's row is taken off")
	w:advance(1)
	eq(seen.refused, 0, "the game refused nothing")
	eq(seen.tries, 0, "no raid marker was tried")
	T.clean(w)
end)

test("drive.marker: the click's macro is the same with the switch saved on or off, and has no marker line", function()
	local function macro(on)
		local w, ana = party(on)
		w:addBot(DAN)
		w:botWhisper(DAN, ana, "summon pls")
		w:advance(3.5)
		press(ana)
		local text = ana.env.WuberDriveButton:GetAttribute("macrotext")
		T.clean(w)
		return text
	end
	local on, off = macro(true), macro(false)
	ok(type(on) == "string" and on:find("/target", 1, true), "a summon's macro: " .. tostring(on))
	eq(on, off, "the same macro")
	ok(not on:find("/tm", 1, true) and not on:find("targetmarker", 1, true), "no marker line")
end)

test("drive.marker: the switch is not in Settings nor in its search; its neighbours are", function()
	local w = H.NewWorld({ restricted = true })
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK" })
	w:advance(1)
	ana = savedOn(w, ana)
	ana.W.UI.Toggle(true)
	ana.W.UI.OpenSettings("drive")
	w:advance(0.5)
	local st = ana.W.UI.settings
	eq(st.controls["drive.summonMarker"], nil, "no switch")
	ok(st.controls["drive.summonCallout"], "the group chat line keeps its switch")
	ok(st.controls["drive.raidclick"], "and so does the row before it")
	local Find = ana.W.Mod("UI.Settings.Find")
	for _, word in ipairs({ "skull", "marker", "mark the player" }) do
		for _, m in ipairs(Find.match(word)) do
			ok(m.label ~= "Mark the player being summoned", "the search for " .. word .. " does not name it")
		end
	end
	eq(ana.W.Drive.opts().summonMarker, true, "the saved value is left alone")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)
