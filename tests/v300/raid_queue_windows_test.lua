-- 3.0.0: the queue of raid summons in two windows: a crew window that reloads is not told again to click a portal that is long up, a
-- raider's own window lists this raid only, and a claim whose channel is over runs out as any claim does.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local DRU, LEA, CAL, RAY, RA = "Dru Oak", "Lea Dorn", T.CAL, "Ray Ash", "Raider Ra"
local SPOT = "Blackrock Mountain"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function raid()
	local w = H.NewWorld({})
	w:addBot(LEA, { spot = SPOT, class = "WARRIOR" })
	local dru = w:addClient(DRU, { spot = SPOT, class = "DRUID" })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK" })
	local names = { LEA, DRU, CAL, RAY, RA, "Raider Rb", "Raider Rc" }
	for i = 5, 7 do w:addBot(names[i], { spot = "Orgrimmar", class = "WARRIOR" }) end
	local ray = T.rider(w, RAY, { spot = "Orgrimmar" })
	w:group(names)
	w:setAssist(DRU, true)
	T.settle(w)
	local D = dru.W.Drive
	ok(D.SetMode("raid"))
	ok(D.RaidPick(CAL, true))
	w:advance(1)
	cal.W.Drive.AnswerOffer(DRU, true)
	w:advance(3)
	ok(D.SetOpen(true))
	w:advance(20)
	return w, dru, cal, ray
end
local function portals(c)
	local n, DR = { 0 }, c.W.Drive
	local alert = DR.Alert
	DR.Alert = function(text, kind, ...)
		if tostring(text):find("Click the summoning portal", 1, true) then n[1] = n[1] + 1 end
		return alert(text, kind, ...)
	end
	return n
end

test("v300 raid queue: a copy of a cast that already runs lists the raider and says nothing", function()
	local w, dru, cal = raid()
	ok(dru.W.Drive.RaidAdd(RA))
	w:advance(3)
	local n = portals(dru)
	local D = dru.W.Drive
	D.RaidApply("CAST", key(CAL), false, RA, key(CAL), "s", dru.env.GetTime())
	eq(D.raidRows[key(RA)].state, "summoning", "the row follows")
	eq(D.raidRows[key(RA)].claimedBy, key(CAL))
	eq(n[1], 0, "no word of the portal")
	D.raidRows[key(RA)].state, D.raidRows[key(RA)].claimedBy = "queued", nil
	cal.W.Drive.Do("CAST", RA)
	w:advance(2)
	eq(n[1], 1, "control: a cast that begins is told")
	T.clean(w)
end)

test("v300 raid queue: a raider's own window lists who is in the raid, and itself", function()
	local w, dru, cal, ray = raid()
	local R = ray.W.Drive
	local from = key(DRU)
	R.RaidMirror("RA", from, "Somebody Else")
	eq(R.raidRows["somebody else"], nil, "not in this raid")
	R.RaidMirror("RA", from, RA)
	R.RaidMirror("RA", from, RAY)
	ok(R.raidRows[key(RA)], "a raider")
	ok(R.raidRows[key(RAY)], "and the player")
	-- the game does not name everybody yet, as in the first seconds after a login
	local roster = R.Roster
	R.Roster = function() local out = roster() out[#out] = nil return out end
	R.RaidMirror("RA", from, "Late Name")
	ok(R.raidRows["late name"], "listed while the names are not all there")
	T.clean(w)
end)

test("v300 raid queue: once the channel is over the claim runs out, and another Warlock may cast", function()
	local w, dru, cal = raid()
	local D = dru.W.Drive
	ok(D.RaidAdd(RA))
	w:advance(3)
	local now = dru.env.GetTime
	D.RaidApply("CAST", key(CAL), false, RA, key(CAL), nil, now())
	D.RaidApply("CH", key(CAL), false, RA, nil, nil, now())
	D.RaidApply("END", key(CAL), false, RA, "1", key(CAL), now())
	eq(D.raidRows[key(RA)].state, "waiting")
	w:advance(D.CLAIM_TTL + 1)
	eq(D.raidRows[key(RA)].state, "waiting", "control: still on the way")
	D.RaidApply("CAST", "zed ash", false, RA, "zed ash", nil, now())
	eq(D.raidRows[key(RA)].claimedBy, "zed ash", "the second summon counts")
	T.clean(w)
end)
