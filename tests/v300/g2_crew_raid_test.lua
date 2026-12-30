-- 3.0.0: raid summons. Leaving the group ends what the crew ran there for that window; the end of a summon cast before the raid's still
-- counts; a raider's window follows only somebody who may run them.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local SPOT, LEA, DRU, CAL, RAY, RA = "Blackrock Mountain", "Lea Dorn", "Dru Oak", T.CAL, "Ray Ash", "Raider Ra"
local key = P.key

-- Dru (a Druid, assist) runs raid summons with Cal; Ray has Wuber and is in no crew
local function raid()
	local w = T.newWorld()
	w:addBot(LEA, { spot = SPOT, class = "WARRIOR" })
	local dru = w:addClient(DRU, { spot = SPOT, class = "DRUID" })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK", shards = 20 })
	local names = { LEA, DRU, CAL, RAY }
	for i = 1, 4 do
		names[#names + 1] = "Raider R" .. string.char(96 + i)
		w:addBot(names[#names], { spot = "Orgrimmar", class = "WARRIOR" })
	end
	local ray = T.rider(w, RAY, { spot = "Orgrimmar" })
	w:group(names)
	w:setAssist(DRU, true)
	T.settle(w)
	local DD = dru.W.Drive
	ok(DD.SetMode("raid"))
	ok(DD.RaidPick(CAL, true))
	w:advance(1)
	cal.W.Drive.AnswerOffer(DRU, true)
	w:advance(3)
	ok(DD.SetOpen(true), "Start")
	w:advance(20)
	ok(DD.RaidAdd(RA))
	w:advance(3)
	return w, dru, cal, ray
end

test("v300 raid crew: a crew Warlock who leaves the raid is free to sell again, and follows the raid when back in it", function()
	local w, _, cal = raid()
	local DR = cal.W.Drive
	eq(DR.RaidOn(), true, "control")
	w:leave(CAL)
	w:advance(10)
	eq(DR.Mode(), "sell")
	eq(DR.RaidOn(), false)
	eq(DR.IsOpen(), false)
	w:join(w:player(LEA), w:player(CAL))
	w:advance(25)
	eq(DR.RaidOn(), true, "back in the raid")
	ok(DR.raidRows[key(RA)], "with its list")
	T.clean(w)
end)

test("v300 crew: a clicker who leaves the group is not open by themselves, and follows the crew when back", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	local m = w:addClient("May Frost", { spot = "Undercity", class = "MAGE" })
	w:addBot("Pat One", { spot = "Undercity", class = "ROGUE" })
	w:group({ T.ANITA, "May Frost", "Pat One" })
	T.settle(w)
	a.W.Drive.OfferCrew("May Frost")
	w:advance(4)
	m.W.Drive.AnswerOffer(T.ANITA, true)
	w:advance(5)
	ok(a.W.Drive.SetOpen(true), "open")
	w:advance(5)
	eq(m.W.Drive.IsOpen(), true, "control: the crew is open")
	w:leave("May Frost")
	w:advance(5)
	eq(m.W.Drive.IsOpen(), false, "alone")
	w:join(w:player(T.ANITA), w:player("May Frost"))
	w:advance(15)
	eq(m.W.Drive.IsOpen(), true, "back with the crew")
	T.clean(w)
end)

for _, done in ipairs({ "1", "0" }) do
	test("v300 raid: a summon still being cast when the raid's begin " .. (done == "1" and "goes out: the rider's row waits for them" or "breaks off: the rider's row does not wait"), function()
		local w = T.newWorld()
		local d, r = P.driver(w), P.rider(w)
		T.settle(w)
		P.open(w, d)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		P.cast(w, d, P.RIDER)
		P.wait(w, 10, "being cast", function() return P.rowState(d, P.RIDER) == "summoning" end)
		local DR = d.W.Drive
		ok(DR.SetMode("raid"))
		eq(P.rowState(d, P.RIDER), "summoning", "control")
		DR.Apply("END", d.W.myKey, P.RIDER, done)
		eq(P.rowState(d, P.RIDER), done == "1" and "waiting" or "joined")
		T.clean(w)
	end)
end

test("v300 raid: a raider's window follows the leader or an assistant, and nobody else who says that they run raid summons", function()
	local w, dru, _, ray = raid()
	local DR = ray.W.Drive
	ok(DR.raidRows[key(RA)], "control: Ray sees the list")
	local function says(from, mode, ...)
		DR.OnTeamAddon("WUBERT", table.concat({ "HI", 1, "3.0.0", 5, 0, 0, 0, "L", "WARLOCK", "", "", mode, "", "1", "-" }, "~"), "RAID", from)
		for _, text in ipairs({ ... }) do DR.OnTeamAddon("WUBERT", text, "RAID", from) end
	end
	local stop = "CFG~1~0~10000~5~0~off~~~sell~0"
	says("Raider Rb", "R", stop)
	ok(DR.raidRows[key(RA)], "the list stays")
	eq((DR.RaidHere() or {}).runner, DRU, "and whose it is")
	w:setAssist("Raider Rb", true)
	w:advance(1)
	says("Raider Rb", "R", stop)
	eq(DR.raidRows[key(RA)], nil, "control: an assistant's word counts")
	-- the game does not tell who assists: as they say
	dru.W.Drive.RaidDrop(RA) w:advance(2)
	ok(dru.W.Drive.RaidAdd(RA)) w:advance(3)
	local none = function() end
	ray.env.UnitIsGroupAssistant, ray.env.UnitIsRaidOfficer, ray.env.GetRaidRosterInfo = none, none, none
	eq(DR.MayRun(key("Raider Rc")), true)
	T.clean(w)
end)
