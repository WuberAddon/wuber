-- A crew member who disconnects stays in the group but cannot click the portal, so since the crew rule counts only the
-- members who are online, Open is refused and an open driver pauses ("Paused: crew not complete"). The screens that
-- list the crew must agree: the Ready checklist must not tick "Crew: all 2 in your group." beside the red Open line,
-- and the Crew page must say which member is offline (a crew member without Wuber showed no news at all), so the
-- player can see what to fix.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a Warlock driver with BEA and CAL on the crew list (plain helpers), all three in one group, the crew rule on
local function setup()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { coach = true, chars = chars } } })
	a.crewRule = true
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	local g = w:group({ ANA, BEA, CAL })
	w:advance(2)
	return w, a, a.W.Drive, g
end

local function disconnect(w, g, name)
	w:player(name).online = false
	w:rosterChanged(g)
	w:advance(2)
end

local function lineOf(DR, prefix)
	for _, l in ipairs(DR.Readiness()) do
		if type(l.text) == "string" and l.text:sub(1, #prefix) == prefix then return l end
	end
	return nil
end

local function hasText(a, want)
	for t in pairs(H.drawnTextSet(a)) do
		if type(t) == "string" and t:find(want, 1, true) then return true end
	end
	return false
end

test("crew offline screens 1: the Ready checklist does not tick the crew as all in the group while one is offline", function()
	local w, a, DR, g = setup()
	local before = lineOf(DR, "Crew: ")
	ok(before and before.ok == true and before.text == "Crew: all 2 in your group.", "control: both online, ticked: " .. tostring(before and before.text))
	disconnect(w, g, CAL)
	eq(DR.CrewShort(), true, "the crew is short (only two can click)")
	local l = lineOf(DR, "Crew: ")
	ok(l ~= nil, "a crew line")
	ok(l and l.ok ~= true, "not ticked while a member is offline: " .. tostring(l and l.text))
	eq(l and l.text, "Crew: 1 of 2 in your group - invite them.", "counts only the members who can click")
	T.clean(w)
end)

test("crew offline screens 2: the Crew page says which member is offline", function()
	local w, a, DR, g = setup()
	T.openDrive(a)
	a.W.UI.ShowDrive("crew")
	w:advance(1)
	ok(not hasText(a, "offline"), "control: nobody offline")
	disconnect(w, g, CAL)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	a.W.UI.ShowDrive("crew")
	w:advance(1)
	ok(hasText(a, "offline"), "the Crew page names the disconnected member as offline")
	w:player(CAL).online = true
	w:rosterChanged(g)
	w:advance(2)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	a.W.UI.ShowDrive("crew")
	w:advance(1)
	ok(not hasText(a, "offline"), "back online: the word goes")
	local l = lineOf(DR, "Crew: ")
	eq(l and l.text, "Crew: all 2 in your group.", "and the checklist ticks the crew again")
	T.clean(w)
end)
