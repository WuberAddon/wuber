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
	-- before any answer: a slow server, 2 s for a message (slower, and from 3.0.0 on the cancel is said once more: tests/v2931/cancel_test.lua)
	P.request(w, r, P.DRIVER, function() w.latency = 2 end)
	eq(P.state(r), "requesting", "no answer yet")
	P.cancel(w, r)
	w:advance(10)
	w.latency = nil
	if r.player.pendingInvite then r.env.DeclineGroup() end -- (2.9.6: a box of the driver's that is still open counts for the next request)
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
	{ "from 3.0.0 on no driver hears a cancel", "Net/Rides.lua", 'W.SendTo(r.addr, "C", r.id)\n\tlocal begun',
		'if not W.VerAtLeast(W.VERSION, "3.0.0") then W.SendTo(r.addr, "C", r.id) end\n\tlocal begun' },
})

X.same("the rider cancels in the group, during the cast, at the portal", function(w)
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
	eq(r.player.money, 500000, "nothing was paid")
end, "R 3, C 3, A 3, S:invited 3, S:summoning, WUBERT.CAST, WUBERT.END")

X.same("the rider wants out with the summon box up", function(w)
	local d, r = open(w)
	grouped(w, r)
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "the summon box", function() return r.player.pendingSummon end)
	-- (3.0.0) with the box up there is no Cancel on the page: taken after a cancel the summon would end with no pay page and a fare owed. The way
	-- out is Decline in the box: at the same moment the driver hears the same C, with an "n" for the no (allowed.lua)
	if r.addonDirs and r.addonDirs.Wuber == T.H.ADDONS.WuberBefore then
		-- (what its button does, without the whisper "Sorry, I have to cancel" that went with the click: Decline is the game's own button and carries none)
		if not r.W.UI.IsShown() then r.W.UI.Toggle(true) end
		w:advance(1)
		r.W.CancelRide()
		r.env.C_SummonInfo.CancelSummon()
		w:advance(1)
		ok(not r.W.RideActive(), "the cancel ended the ride: " .. tostring(P.state(r)))
	else
		if not r.W.UI.IsShown() then r.W.UI.Toggle(true) end
		w:advance(1)
		ok(not P.sees(r, "Cancel request", "Cancel ride"), "no Cancel beside the summon box")
		r.env.C_SummonInfo.CancelSummon()
		w:advance(1)
		ok(not r.W.RideActive(), "Decline ended the ride: " .. tostring(P.state(r)))
	end
	P.over(w, d, r)
	eq(r.player.money, 500000, "nothing was paid")
end, "R, C, A, S:invited, S:summoning, S:portal, WUBERT.CAST, WUBERT.END")
