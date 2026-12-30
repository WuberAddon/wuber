-- 3.0.0: a Warlock who leads the crew stands in the riders' town, that place switched off, and the other Warlock summons to Ratchet:
-- a rider who joins beside the captain has not landed.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local CAP, LOCK, DAN = P.DRIVER, P.SECOND, P.RIDER2
local TOWN, CREW = "Orgrimmar", "Ratchet"

local function crew(w, before)
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, { before = function(list)
		w:move(CAP, TOWN)
		w:advance(5)
		if before then before(list) end
		w:advance(5)
	end })
	w:addBot(P.CLICK2, { spot = CREW, class = "MAGE" })
	w:group({ CAP, LOCK, P.CLICK1, P.CLICK2 })
	w:advance(5)
	return cs[1], cs[2]
end
local function joins(w, cap)
	w:addBot(DAN, { spot = TOWN, class = "ROGUE", money = 500000 })
	w:botWhisper(DAN, cap, "summon to ratchet pls")
	P.wait(w, 30, "Dan joins", function() return P.row(cap, DAN) and w:player(DAN).group end)
	w:advance(8)
end

test("v300 own place closed: a rider beside the captain is still to be summoned, by the other Warlock, and then has landed", function()
	local w = T.newWorld()
	local cap, lock = crew(w, function(cs) ok(cs[1].W.Drive.SetStation(TOWN, false) ~= false, "the captain's place is closed") end)
	eq(cap.W.Drive.MultiStation(), false, "one place is open")
	joins(w, cap)
	eq(P.rowState(cap, DAN), "joined", "the captain's list")
	eq(P.rowState(lock, DAN), "joined", "the Warlock's list")
	P.cast(w, lock, DAN)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 40, "Dan lands", function() return w:player(DAN).zone ~= TOWN end)
	w:advance(5)
	eq(P.rowState(cap, DAN), "arrived", "the captain's list after the landing")
	eq(P.row(cap, DAN).walked, nil, "summoned, not walked")
	T.clean(w)
end)

test("v300 own place closed: the captain stands with the crew: a rider beside them has landed, as before", function()
	local w = T.newWorld()
	local cap = crew(w, function(cs)
		w:move(CAP, CREW)
		w:advance(5)
	end)
	joins(w, cap)
	eq(P.rowState(cap, DAN), "joined", "in Orgrimmar: not landed")
	w:move(DAN, CREW)
	w:advance(3)
	ok(cap.W.Drive.ArrivedAt(P.row(cap, DAN) or {}, cap.W.Drive.units[P.key(DAN)]), "beside the crew: here")
	T.clean(w)
end)
