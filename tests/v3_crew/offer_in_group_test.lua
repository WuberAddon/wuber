-- (3.0.0) A crew offer to somebody who stands in the driver's group, and the game answers "No player named ...": they are online, so the
-- offer stays and their row on the Crew page has "Add anyway" at once; one press of it takes them in. Whoever is not in the group, or is
-- offline in it, is told as gone, as before. In a party and in a raid, over a /reload, and with the name typed with its server or without.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BOB, CAM = "Ana Smith", "Bob Helper", "Cam Helper"
local SPOT = "Undercity"
local LINE = "No answer? Press Add anyway."
local GONE = "Nobody called"
local WAITS = "The question waits on their Drive tab"

-- the game finds nobody for a crew offer to these players (w.lost[key] = true). w.late: its line is kept back in w.kept
local function losing(w)
	w.lost, w.kept, w.asked = {}, {}, 0
	local real = w.sendAddon
	function w:sendAddon(client, prefix, text, kind, target, ...)
		local k = kind == "WHISPER" and tostring(text):find("^TO~") and client.W.Key(target)
		if not (k and w.lost[k]) then return real(self, client, prefix, text, kind, target, ...) end
		w.asked = w.asked + 1
		local line = ("No player named '%s' is currently playing."):format(target)
		if w.late then w.kept[#w.kept + 1] = line else w:after(0.1, function() client:chatEvent("CHAT_MSG_SYSTEM", line) end, client, "bounce") end
		return 0
	end
end

-- Ana drives, her Crew page is open. o.group: who stands with her; o.crew: who is on her list from an evening before; o.classes;
-- o.wuber: Bob has Wuber, and his window is heard in the group
local function world(o)
	local w = T.newWorld()
	losing(w)
	local ana = T.driver(w, ANA, { spot = SPOT })
	for _, n in ipairs(o.crew or {}) do ana.W.Drive.SetCrewMember(n, "helper", true) end
	local names = { ANA }
	for _, n in ipairs(o.group or {}) do
		local at = { spot = SPOT, class = (o.classes or {})[n] or "MAGE" }
		if o.wuber and n == BOB then w:addClient(n, at) else w:addBot(n, at) end
		names[#names + 1] = n
	end
	if #names > 1 then w:group(names) end
	T.settle(w)
	T.openDrive(ana)
	ana.W.Driver.ShowScreen("crew")
	w:advance(1)
	return w, ana, ana.W.Drive
end

-- that player's row on the Crew page: the list it stands in, its line, and its button beside "Remove"
local function row(c, name)
	local s = c.W.Driver.ui.subs.crew
	for _, which in ipairs({ "members", "others" }) do
		for _, r in ipairs(s[which].list) do
			if r:IsShown() and r.person and r.person.key == c.W.Key(name) and H.visible(r) then
				for _, b in ipairs({ r.again or false, r.btn or false }) do
					if b and H.visible(b) and b.label:GetText() ~= "Remove" then return which, r.sub:GetText(), b.label:GetText(), b end
				end
				return which, r.sub:GetText(), ""
			end
		end
	end
end
local function press(w, c, name, word)
	local _, line, has, b = row(c, name)
	eq(has, word, name .. "'s button beside: " .. tostring(line))
	c:clickOn(b)
	w:advance(1)
end
local function typeName(w, c, name)
	local s = c.W.Driver.ui.subs.crew
	s.column:Reveal(s.adder)
	w:advance(0.5)
	c:type(s.adder.field.edit, name, false)
	c:clickOn(s.adder.add)
	w:advance(1)
end
local function offersAnyway(c, name, when)
	local _, line, word = row(c, name)
	eq(word, "Add anyway", when) eq(line, LINE, when)
	ok(not c:said(GONE), when .. ": nothing says that they are gone")
end
local function isIn(c, name, role)
	local m = c.W.Drive.CrewEntry(c.W.Key(name))
	ok(m, name .. " is in the crew") eq(m.role, role or "helper") eq(m.app, false)
	eq((row(c, name)), "members", "their row stands in the crew")
end

for _, typed in ipairs({ BOB, BOB .. "-Elsewhere", "Bob-Helper" }) do
	for _, wuber in ipairs({ false, true }) do
		test("crew offer in my group: the game finds nobody called " .. typed .. ": Add anyway at once, one press takes them in" .. (wuber and " (their Wuber is heard)" or ""), function()
			local w, ana, D = world({ group = { BOB, CAM }, wuber = wuber })
			local k = ana.W.Key(BOB)
			if wuber then
				D.apps[k] = D.apps[k] or { name = BOB, version = "3.0.0", at = ana.env.GetTime() }
			end
			w.lost[k] = true
			local _, _, before = row(ana, BOB)
			eq(before, "Add", "setup: not asked yet")
			typeName(w, ana, typed)
			eq(w.asked, 1, "the offer went out")
			offersAnyway(ana, BOB, "a second later")
			eq((select(3, row(ana, CAM))), "Add", "nobody else's row changes")
			w:advance(25)
			offersAnyway(ana, BOB, "and it stays")
			eq(#ana:findText(WAITS), 0, "no question waits on their screen, and none is spoken of")
			press(w, ana, BOB, "Add anyway")
			isIn(ana, BOB)
			w:advance(90)
			isIn(ana, BOB)
			ok(not ana:said(GONE), "nor does an ask that Wuber sends by itself")
			T.clean(w)
		end)
	end
end

test("crew offer in my group: in a raid too, and a Warlock comes in as one who summons", function()
	local w, ana, D = world({ group = { CAM, "Dan Pike", "Eve Moss", "Fay Oak", "Gus Hill", BOB }, classes = { [BOB] = "WARLOCK" } })
	ok(D.InRaid(), "setup: a raid")
	w.lost[ana.W.Key(BOB)] = true
	typeName(w, ana, BOB)
	offersAnyway(ana, BOB, "in the raid")
	press(w, ana, BOB, "Add anyway")
	isIn(ana, BOB, "lock")
	T.clean(w)
end)

test("crew offer in my group: a /reload keeps Add anyway, and one between the offer and the game's answer loses nothing", function()
	for _, late in ipairs({ false, true }) do
		local w, ana = world({ group = { BOB, CAM } })
		w.lost[ana.W.Key(BOB)], w.late = true, late
		typeName(w, ana, BOB)
		if late then eq((select(2, row(ana, BOB))), "Waiting", "no answer from the game yet") else offersAnyway(ana, BOB, "before") end
		ana = w:reload(ana)
		if late then
			eq(#w.kept, 1, "setup: the game's line is still to come")
			ana:chatEvent("CHAT_MSG_SYSTEM", w.kept[1])
		end
		w:advance(3)
		T.openDrive(ana)
		ana.W.Driver.ShowScreen("crew")
		w:advance(1)
		offersAnyway(ana, BOB, late and "the line came after the /reload" or "after the /reload")
		press(w, ana, BOB, "Add anyway")
		isIn(ana, BOB)
		T.clean(w)
	end
end)

test("crew offer in my group: one of my crew who is not linked: Ask again, and Add anyway as soon as the game finds nobody", function()
	local w, ana = world({ group = { BOB, CAM }, crew = { BOB } })
	w.lost[ana.W.Key(BOB)] = true
	press(w, ana, BOB, "Ask again")
	offersAnyway(ana, BOB, "a second later")
	press(w, ana, BOB, "Add anyway")
	isIn(ana, BOB)
	T.clean(w)
end)

test("crew offer in my group: Add anyway into a full crew makes room, as Add does", function()
	local crew = {}
	for _, n in ipairs({ "Ben", "Cal", "Dan", "Eve", "Fay", "Gus", "Hal", "Ida" }) do crew[#crew + 1] = n .. " Oak" end
	local w, ana, D = world({ group = { BOB, CAM }, crew = crew })
	eq(#D.char().crew, D.CREW_MAX, "setup: full")
	w.lost[ana.W.Key(BOB)] = true
	typeName(w, ana, BOB)
	offersAnyway(ana, BOB, "a second later")
	press(w, ana, BOB, "Add anyway")
	ok(D.CrewEntry(ana.W.Key(BOB)), "he is in") eq(#D.char().crew, D.CREW_MAX)
	T.clean(w)
end)

test("crew offer to somebody who is not in my group, or who went offline in it: gone, and said so, as before", function()
	for _, offline in ipairs({ false, true }) do
		local w, ana, D = world({ group = offline and { BOB, CAM } or { CAM } })
		local k = ana.W.Key(BOB)
		w.lost[k], w.late = true, true
		typeName(w, ana, BOB)
		eq(D.offers[k].state, "waiting", "asked")
		if offline then w:player(BOB).online = false end
		ana:chatEvent("CHAT_MSG_SYSTEM", w.kept[1])
		w:advance(1)
		eq(D.offers[k], nil, "the offer is gone")
		ok(ana:said("Nobody called Bob Helper is online, so that crew offer is gone."), "and it is said")
		eq((select(3, row(ana, BOB))), "Add", "their row can ask again")
		T.clean(w)
	end
end)

test("crew offers of one click: one in my group whom the game does not find is in neither number of the line about it", function()
	local w, ana, D = world({ group = { BOB, CAM } })
	w.lost[ana.W.Key(BOB)] = true
	D.OfferCrew(BOB) D.OfferCrew("Moss Runner") D.OfferCrew("Moss Walker")
	w:advance(12)
	ok(ana:said("0 of your crew got the offer; 2 are not online"), "the two who are offline")
	eq((select(3, row(ana, BOB))), "Add anyway", "he has his button")
	T.clean(w)
end)
