-- A player report (2.5.0): "8 warlocks and the clickers, but as soon as I log out it pauses". The crew rule (2.4.8)
-- counts the people in the runner's group who can click the portal: the runner and the crew members in the group who
-- are online (Drive.Service DR.CrewHere). These tests pin what happens for a big crew: a clicker or a Warlock who logs
-- out leaves plenty to click, a crew member in another group never counts, and when the runner logs out the service
-- goes on from a crew Warlock's window only if that Warlock leads the group (only the leader can invite).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local RUN = "Ana Smith"
local LOCKS = { "Bea Jones", "Cat Green", "Dan Miller", "Eve Stone", "Fay Woods", "Gus Hill", "Hal Moss" }
local CLICK = { "Ivy Lake", "Jon Reed" }
local SPOT = "Undercity"

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

-- the runner (a Warlock) with 7 crew Warlocks who run Wuber and one crew clicker without it (8: the most a crew holds),
-- one more clicker in the group who is not on the crew list; 10 in a raid, the runner leads and opens
local function setup()
	local w = T.newWorld()
	local crew, summ = {}, { RUN }
	for _, n in ipairs(LOCKS) do
		crew[#crew + 1] = { name = n, role = "lock", app = true }
		summ[#summ + 1] = n
	end
	crew[#crew + 1] = { name = CLICK[1], role = "helper", app = false }
	local a = w:addClient(RUN, { spot = SPOT, class = "WARLOCK", crewRule = true,
		saved = { Wuber = { coach = true, chars = { [key(RUN)] = { wizard = true, captain = "", runner = true, summoners = summ, crew = crew } } } } })
	for _, n in ipairs(LOCKS) do
		w:addClient(n, { spot = SPOT, class = "WARLOCK", crewRule = true,
			saved = { Wuber = { coach = true, chars = { [key(n)] = { wizard = true, captain = RUN, crew = { { name = RUN, role = "lock", app = true } } } } } } })
	end
	for _, n in ipairs(CLICK) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	local names = { RUN }
	for _, n in ipairs(LOCKS) do names[#names + 1] = n end
	for _, n in ipairs(CLICK) do names[#names + 1] = n end
	local g = w:group(names)
	w:advance(10)
	ok(a.W.Drive.SetOpen(true), "control: the runner opens with the whole crew in the raid")
	w:advance(10)
	return w, a, g
end

-- the windows that tell riders about the service now: { [name] = beacon state }
local function listed(w)
	local out, n = {}, 0
	for _, name in ipairs({ RUN, unpack(LOCKS) }) do
		local c = w:clientOf(name)
		local b = c and c.alive and c.W.Drive.NetBeacon() or nil
		if b then out[name], n = b.state, n + 1 end
	end
	return out, n
end

-- the runner logs out: the game keeps the character in the raid, offline
local function runnerLogsOut(w, a, g)
	w:logout(a)
	w:rosterChanged(g)
	w:advance(10)
end

local function leadTo(w, g, name)
	g.leader = name
	w:rosterChanged(g)
	for _, n in ipairs(LOCKS) do
		local c = w:clientOf(n)
		if c and c.alive then c:fire("PARTY_LEADER_CHANGED") end
	end
	w:advance(10)
end

local function hasText(c, want)
	for t in pairs(H.drawnTextSet(c)) do
		if type(t) == "string" and t:find(want, 1, true) then return true end
	end
	return false
end

test("crew logout report 1: with 8 Warlocks and clickers, a clicker or a Warlock logging out does not pause the runner", function()
	local w, a, g = setup()
	local DR = a.W.Drive
	eq(DR.CrewHere(), 9, "the runner, 7 crew Warlocks and the crew clicker (the clicker off the crew list never counts)")
	w:player(CLICK[1]).online = false
	w:rosterChanged(g)
	w:advance(3)
	eq(DR.CrewHere(), 8, "the crew clicker who went offline no longer counts")
	w:logout(w:clientOf(LOCKS[7]))
	w:rosterChanged(g)
	w:advance(3)
	eq(DR.CrewHere(), 7, "the Warlock who logged out no longer counts")
	eq(DR.CrewShort(), false, "7 can still click: the crew is complete")
	eq(DR.AutoPauseReason(), nil, "not paused")
	eq(listed(w)[RUN], "open", "the runner is still listed as open")
	T.clean(w)
end)

test("crew logout report 2: crew Warlocks in another group never count, as they cannot click this portal", function()
	local w = T.newWorld()
	local crew = { { name = LOCKS[1], role = "lock", app = true }, { name = LOCKS[2], role = "lock", app = true } }
	local a = w:addClient(RUN, { spot = SPOT, class = "WARLOCK", crewRule = true,
		saved = { Wuber = { chars = { [key(RUN)] = { wizard = true, captain = "", runner = true, crew = crew } } } } })
	for i = 1, 2 do
		w:addClient(LOCKS[i], { spot = SPOT, class = "WARLOCK", crewRule = true,
			saved = { Wuber = { chars = { [key(LOCKS[i])] = { wizard = true, captain = RUN, crew = { { name = RUN, role = "lock", app = true } } } } } } })
	end
	for _, n in ipairs(CLICK) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ RUN, LOCKS[1], CLICK[1] })
	w:group({ LOCKS[2], CLICK[2] })
	w:advance(5)
	local DR = a.W.Drive
	eq(DR.CrewHere(), 2, "the runner and the crew Warlock in the group; the one in the other group does not count")
	eq(DR.CrewShort(), true, "short: Open needs 3")
	local okOpen, why = DR.SetOpen(true)
	eq(okOpen, false, "Open refused")
	eq(why, "crew", "for the crew")
	T.clean(w)
end)

test("crew logout report 3: the runner logs out and the game gives the lead to a crew Warlock: that window goes on", function()
	local w, a, g = setup()
	runnerLogsOut(w, a, g)
	leadTo(w, g, LOCKS[1])
	local on, n = listed(w)
	eq(n, 1, "one window tells riders")
	eq(on[LOCKS[1]], "open", "the crew Warlock who leads now is listed as open")
	local DR = w:clientOf(LOCKS[1]).W.Drive
	eq(DR.CrewShort(), false, "the logged-out runner does not count, the 6 Warlocks and the clicker still do")
	eq(DR.AutoPauseReason(), nil, "no crew pause")
	T.clean(w)
end)

test("crew logout report 4: the lead goes to a clicker without Wuber: nothing is listed and the Drive screen says why", function()
	local w, a, g = setup()
	runnerLogsOut(w, a, g)
	leadTo(w, g, CLICK[2])
	local _, n = listed(w)
	eq(n, 0, "nobody can invite, so no window is listed")
	local c = w:clientOf(LOCKS[1])
	eq(c.W.Drive.CanInvite(), false, "only the leader can invite")
	eq(c.W.Drive.AutoPauseReason(), nil, "not the crew pause: the crew is complete")
	T.openDrive(c)
	c.W.UI.ShowDrive("console")
	w:advance(1)
	ok(hasText(c, "Jon leads the group: only the leader can invite."), "the crew Warlock's Drive screen names who leads")
	T.clean(w)
end)

test("crew logout report 5: while the logged-out runner still leads, nothing is listed (nobody online can invite)", function()
	-- (the Drive screen of the crew Warlocks says "Open - waiting for riders" here and gives no reason; see the report)
	local w, a, g = setup()
	runnerLogsOut(w, a, g)
	local _, n = listed(w)
	eq(n, 0, "no window is listed while an offline runner leads")
	eq(w:clientOf(LOCKS[1]).W.Drive.CrewShort(), false, "and it is not the crew rule: the crew is complete")
	T.clean(w)
end)
