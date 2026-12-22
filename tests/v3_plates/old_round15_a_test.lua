-- Cases taken out of tests/round15_a.lua when version 3 was split up: they look at the screens of the part "plates" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local S = H.state
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

local RIDER_TIP = "Pioneer: one of Wuber's first riders"
local DAN, EVE, FARRA = "Dan Rider", "Eve Night", "Farra Way"

-- this client's fake lists (EU-PvE, the harness's ruleset); returns the restorer
local function fake(c, riders, drivers)
	local W = c.W
	local shipped = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = riders or {} }, drivers = { ["EU-PvE"] = drivers or {} } }
	return function() W.PIONEERS = shipped end
end

test("r15 a: nameplates - the Pioneer variant over a listed player (no mouse), its tooltip line; the founder keeps the crown", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	w:addBot(ANITA, { spot = "Orgrimmar" })
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:addBot("Zed Ox", { spot = "Orgrimmar" })
	local r = T.rider(w)
	r.cvars.nameplateShowFriends = "1"
	local restore = fake(r, { DAN, ANITA }, {})
	T.settle(w)
	r:showPlate(DAN)
	r:showPlate(ANITA)
	r:showPlate("Zed Ox")
	w:advance(2.5)
	-- (merged with agent B) FX.Emblem's emblem floats above the badge: set it aside, the badge is the one frame
	local on, em = {}, nil
	for _, f in ipairs(r:onPlate(DAN)) do
		if f.orb and f.halo and f.ring then em = f else on[#on + 1] = f end
	end
	ok(em, "the emblem over Dan too (FX.Emblem)")
	eq(#on, 1, "one badge frame over Dan")
	eq(on[1].plateKind, "pioneer", "the Pioneer variant")
	eq(on[1].kind, "rider")
	ok(not S[on[1]].mouse, "no mouse")
	eq(#S[on[1]].points, 1, "one anchor")
	eq(#r:onPlate("Zed Ox"), 0, "nothing over others")
	local an = r:onPlate(ANITA)
	eq(#an, 1) eq(an[1].plateKind, "crown", "the founder keeps the crown")
	local function has(lines, pat) for _, l in ipairs(lines) do if l:find(pat, 1, true) then return l end end end
	ok(has(r:hover(DAN), RIDER_TIP), "Dan's tooltip line: " .. list(r:hover(DAN)))
	eq(has(r:hover("Zed Ox"), "Pioneer"), nil, "none for others")
	eq(has(r:hover(ANITA), "Pioneer"), nil, "the founder: no Pioneer line")
	-- the lists emptied: the sweep drops the frame
	restore()
	w:advance(2.5)
	eq(#r:onPlate(DAN), 0, "dropped once the lists are empty")
	T.clean(w)
end)
