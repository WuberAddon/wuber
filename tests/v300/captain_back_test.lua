-- 3.0.0: a window that was away hears what became of the riders meanwhile: a captain whose connection was lost, while another player leads
-- the group, hears who has paid; a crew window that reloaded during a summon that failed hears that the rider is next again.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local CAP, LOCK, DAN = P.DRIVER, P.SECOND, P.RIDER2

local function crew(w)
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, {})
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	w:botWhisper(DAN, cs[1], "summon to ratchet pls")
	P.wait(w, 30, "Dan joins", function() return P.rowState(cs[1], DAN) == "joined" and P.rowState(cs[2], DAN) == "joined" end)
	w:advance(3)
	return cs[1], cs[2]
end

test("v300 captain back: the connection was lost, another Warlock leads, and the rider has paid them: nobody asks for that fare again", function()
	local w = T.newWorld()
	local cap, lock = crew(w)
	P.cast(w, lock, DAN)
	P.portal(w, cap, P.CLICK1)
	P.wait(w, 40, "Dan lands", function() return P.rowState(cap, DAN) == "arrived" and P.rowState(lock, DAN) == "arrived" end)
	-- the game hands the lead on, and the captain is back a minute later
	w:player(CAP).online = false
	w:player(CAP).group.leader = LOCK
	w:rosterChanged(w:player(CAP).group)
	w:after(10, function()
		ok(w:player(DAN).trade or w:openTrade(w:player(DAN), lock), "the trade is open") -- (the Warlock's window may have opened it)
	end)
	w:after(11, function() w:typeTradeMoney(w:player(DAN), 1, 0, 0) end)
	w:after(12, function() w:tradeAccept(w:player(DAN)) end)
	w:after(13, function() if lock.player.trade then w:tradeAccept(lock) end end)
	cap = w:reload(cap, { gap = 60 })
	w:advance(10)
	eq(w:player(CAP).group.leader, LOCK, "control: the other Warlock leads")
	eq(lock.W.Drive.Due(P.row(lock, DAN)), 0, "control: paid")
	local c = P.row(cap, DAN)
	ok(c == nil or cap.W.Drive.Due(c) == 0, "the captain's window asks for " .. tostring(c and cap.W.Drive.Due(c)))
	T.clean(w)
end)

test("v300 crew window back: the summon failed while it reloaded: the rider is next again there too", function()
	local w = T.newWorld()
	local cap, lock = crew(w)
	P.cast(w, cap, DAN)
	w:advance(3)
	eq(P.rowState(lock, DAN), "summoning", "control")
	w:after(4, function() w:cancelRitual(CAP) end)
	lock = w:reload(lock, { gap = 9 })
	w:advance(10)
	eq(P.rowState(cap, DAN), "joined", "the caster's window")
	eq(P.rowState(lock, DAN), "joined", "the window that was away")
	ok(not lock.W.Drive.Plan().title:find("PORTAL", 1, true), "sent to no portal: " .. lock.W.Drive.Plan().title)
	T.clean(w)
end)

test("v300 crew window back: the summon still runs: it stays as it is there", function()
	local w = T.newWorld()
	local cap, lock = crew(w)
	P.cast(w, cap, DAN)
	w:advance(3)
	lock = w:reload(lock, { gap = 9 })
	w:advance(10)
	eq(P.rowState(cap, DAN), "summoning", "the caster's window")
	eq(P.rowState(lock, DAN), "summoning", "the window that was away")
	T.clean(w)
end)
