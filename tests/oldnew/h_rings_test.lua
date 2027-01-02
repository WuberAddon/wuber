-- The same messages as main: ring discovery. Drivers at three places and riders who look, all with the rings as shipped:
-- who asks whom, the lists, a driver who pauses, one who changes the price, one who logs off, one who crashes.
-- Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

X.same("rings: eight drivers at three places and two riders find each other; one driver logs off, one crashes", function(w)
	local ds, names = {}, { "Ada Lock", "Bo Lock", "Cy Lock", "Di Lock", "Ed Lock", "Fi Lock", "Gil Lock", "Hap Lock" }
	local spots = { "Ratchet", "Gadgetzan", "Crossroads" }
	for i, n in ipairs(names) do
		ds[i] = P.driver(w, n, { spot = spots[(i - 1) % 3 + 1], price = 10000 + i * 100, clickerNames = { n:match("^%a+") .. " One", n:match("^%a+") .. " Two" } })
	end
	-- (4.2.1) A driver whom a question leaves silent says its own row at once (tests/v421/own_row_test.lua). Main does not, and every later message moves
	-- with it. So that one is switched off here, and all the others must be the same bytes.
	for _, d in ipairs(ds) do
		local K = d.W.Mod("Net.ChannelSlots").K
		if K.OWN_FEW then K.OWN_FEW = 0 end
	end
	T.settle(w)
	for _, d in ipairs(ds) do
		P.open(w, d)
		w:advance(5)
	end
	local r1, r2 = P.rider(w, P.RIDER), P.rider(w, P.RIDER2)
	w:advance(15)
	P.look(r1)
	P.idle(w, 30)
	P.look(r2)
	P.wait(w, 180, "the rider lists all eight", function()
		local n = 0
		for _, m in ipairs(names) do local d = r1.W.drivers[P.key(m)] if d and d.state == "open" then n = n + 1 end end
		return n == #names
	end)
	-- changes long after she asked
	P.idle(w, 70)
	ds[3].W.Drive.SetPaused(true)
	ds[4].W.Drive.SetPrice(14000)
	P.idle(w, 60)
	eq(r1.W.drivers[P.key("Cy Lock")].state, "paused", "the change is heard")
	w:closeClient(ds[2], true)
	w:closeClient(ds[5], false)
	P.idle(w, 200)
	eq(r1.W.drivers[P.key("Bo Lock")] ~= nil and r1.W.drivers[P.key("Bo Lock")].state == "open", false, "a driver who logged off is not offered")
end, "D 8, Q 10, K 4, Z 4, D:paused", { advanced = true })
