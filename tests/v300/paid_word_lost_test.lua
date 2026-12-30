-- 3.0.0: the rider pays the captain, and the one message that says so to the crew is lost. The Warlock who summoned them does not ask for
-- the fare a second time and holds nothing against them when they leave; who did leave owing is still blocked, as before.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local BEA, CAL = "Bea Jones", "Cal Brown"
local KEY = P.key(P.RIDER)

-- Ana (the captain) and Bea, windows of one player; Bea has summoned the rider, who has landed. lose: Ana's PAIDs do not get through
local function landed()
	local w = T.newWorld()
	local cs = P.crew(w, { P.DRIVER, BEA }, { CAL }, { before = function(all)
		for _, c in ipairs(all) do
			for _, m in ipairs(all) do if m ~= c then c.W.Drive.SetBookOwn(P.key(m.player.name), true) end end
		end
	end })
	local a, b = cs[1], cs[2]
	w:advance(3)
	local lost, real = { n = 0 }, w.sendAddon
	function w:sendAddon(client, prefix, text, ...)
		if client == a and prefix == a.W.Drive.TPREFIX and text:find("^PAID~") then lost.n = lost.n + 1 return 0 end
		return real(self, client, prefix, text, ...)
	end
	local r = P.rider(w)
	r.W.db.autoLeave = false
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(2)
	P.cast(w, b, P.RIDER)
	P.portal(w, cs[3], a)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	P.wait(w, 10, "Bea's window opens the trade", function() return r.player.trade end)
	w:tradeCancel(r.player)
	w:advance(1)
	eq(P.rowState(b, P.RIDER), "arrived", "control: Bea's window has them landed")
	return w, a, b, r, lost
end
local function paysAna(w, a, r, lost)
	P.pay(w, a, r, 10000)
	eq(lost.n, 1, "control: the word of it is lost")
	eq(P.row(a, P.RIDER).paid, 10000, "control: Ana has the fare")
end
local function blocked(c) return c.W.Drive.BlockEntry(KEY) end

test("v300 paid the captain, and the word of it is lost: leaving, they are blocked nowhere and owe nothing", function()
	local w, a, b, r, lost = landed()
	paysAna(w, a, r, lost)
	w:leave(P.RIDER)
	w:advance(30)
	eq(blocked(b), nil, "not on Bea's list") eq(blocked(a), nil, "nor on Ana's")
	eq(#b.W.Drive.LeftUnpaidList(), 0, "nothing for Bea to decide") eq(#a.W.Drive.LeftUnpaidList(), 0, "nor for Ana")
	eq(b.W.Drive.session.copper, 10000, "Bea's window has counted the gold, once")
	eq(b.W.Drive.session.rides, 1, "and the ride")
	eq(a.W.Drive.session.copper, 10000, "Ana's as before") eq(a.W.Drive.session.rides, 1)
	T.clean(w)
end)

test("v300 left without paying anybody: blocked in both windows, as before", function()
	local w, a, b = landed()
	w:leave(P.RIDER)
	w:advance(30)
	ok(blocked(b), "on Bea's list") ok(blocked(a), "and on Ana's")
	T.clean(w)
end)

test("v300 a second ride left unpaid is not taken for the first one, which was paid", function()
	local w, a, b, r, lost = landed()
	paysAna(w, a, r, lost)
	w:advance(30)
	w:leave(P.RIDER)
	w:advance(5)
	r.W.ClearRide()
	w:move(P.RIDER, "Orgrimmar")
	w:advance(60)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(2)
	P.cast(w, b, P.RIDER)
	P.portal(w, CAL, a)
	P.takeSummon(w, r)
	P.wait(w, 10, "landed again", function() return P.rowState(b, P.RIDER) == "arrived" end)
	w:leave(P.RIDER)
	w:advance(30)
	ok(blocked(b), "on Bea's list for it")
	T.clean(w)
end)

test("v300 paid the captain, and the word of it is lost: a block by the driver's own click stays", function()
	local w, a, b, r, lost = landed()
	paysAna(w, a, r, lost)
	w:leave(P.RIDER)
	w:advance(3)
	b.W.Drive.Blacklist(P.RIDER, "rude", false, nil, false, true)
	w:advance(30)
	ok(blocked(b), "on Bea's list") ok(blocked(a), "and on Ana's")
	T.clean(w)
end)
