-- The same messages as main: rides that do not happen because the rider cancels, at every stage from the
-- first second to the summon box. Side by side: tests/lib/twin.lua.
-- Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function open(w, o)
	local d, r = P.driver(w, P.DRIVER, o), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	return d, r, d.W.Drive
end

-- asked and in the driver's group
local function grouped(w, r)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(1)
end

X.same("the rider cancels before the driver answers, in the queue, with the invite up", function(w)
	local d, r = open(w)
	-- before any answer: a slow server, 4 s for a message
	P.request(w, r, P.DRIVER, function() w.latency = 4 end)
	eq(P.state(r), "requesting", "no answer yet")
	P.cancel(w, r)
	w:advance(10)
	w.latency = nil
	P.over(w, d, r)
	-- in the queue: the driver invites by hand
	d.W.Drive.SetOpt("autoInvite", false)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "accepted")
	w:advance(3)
	eq(P.rowState(d, P.RIDER), "queued", "in the queue")
	P.cancel(w, r)
	P.over(w, d, r)
	-- invited, and the rider's own box is up: the rider accepts invites by hand
	d.W.Drive.SetOpt("autoInvite", true)
	r.W.db.autoAccept = false
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "accepted")
	w:advance(3)
	ok(r.player.pendingInvite and not r.player.group, "the invite is up")
	P.cancel(w, r)
	r.env.DeclineGroup()
	P.over(w, d, r)
end, "R 3, C 3, A 2, P, S:invited", nil, {
	{ "from 3.0.0 on no driver hears a cancel", "Net/Rides.lua", 'W.SendTo(r.addr, "C", r.id)\n\treturn finish(r, "cancelled")',
		'if not W.VerAtLeast(W.VERSION, "3.0.0") then W.SendTo(r.addr, "C", r.id) end\n\treturn finish(r, "cancelled")' },
})

X.same("the rider cancels in the group, during the cast, at the portal, with the summon box up", function(w)
	local d, r = open(w)
	grouped(w, r)
	P.cancel(w, r)
	P.over(w, d, r)
	grouped(w, r)
	P.cast(w, d, P.RIDER)
	P.cancel(w, r)
	P.over(w, d, r)
	grouped(w, r)
	P.cast(w, d, P.RIDER)
	w:advance(3)
	ok(w:clickPortal(P.CLICK1), "one clicker clicks the portal")
	w:advance(1)
	P.cancel(w, r)
	w:cancelRitual(P.DRIVER)
	P.over(w, d, r)
	grouped(w, r)
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "the summon box", function() return r.player.pendingSummon end)
	P.cancel(w, r)
	r.env.C_SummonInfo.CancelSummon()
	P.over(w, d, r)
	eq(r.player.money, 500000, "nothing was paid")
end, "R 4, C 4, A 4, S:invited 4, S:summoning 2, S:portal, WUBERT.CAST 2, WUBERT.END 2")
