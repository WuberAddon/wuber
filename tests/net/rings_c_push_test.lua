-- Tests of K.PUSH_HOLD (Net.Rings): when a changed beacon signature goes to the ring targets. Only WHEN a D goes changes; the
-- messages are today's. Opening (and closing) never wait.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ANITA, BOB, ANA = T.ANITA, T.BOB, T.ANA
local SPOT = "Ratchet"

local function rings(c) return c.W.Mod("Net.Rings") end

local function ringDriver(w, name)
	local c = R.driver(w, name, { netOnly = true, rewrite = R.on, spot = SPOT })
	w:splitChannel(c, "copy " .. name)
	rings(c).K.MIN_VER = c.W.VERSION
	return c
end

local function know(c, names)
	local stamp = c.env.time()
	for _, n in ipairs(names) do
		if n ~= c.player.name then c.W.db.seenDrivers[c.W.Key(n)] = { name = n, addr = n, at = stamp - 10 } end
	end
end

-- three drivers who hold each other first-hand; Anita is cs[1]; nobody is a rider
local function world(hold)
	local w = T.newWorld({ seed = 7 })
	local names = { ANITA, BOB, ANA }
	local cs = {}
	for i, n in ipairs(names) do
		cs[i] = ringDriver(w, n)
		know(cs[i], names)
	end
	T.settle(w)
	rings(cs[1]).K.PUSH_HOLD = hold
	for _, c in ipairs(cs) do T.goOnline(c) end
	w:advance(60)
	for _, c in ipairs(cs) do
		local riders = c.W.Mod("Net.Base").fb.riders
		for k in pairs(riders) do riders[k] = nil end
	end
	return w, cs
end

-- the ring's own pushes of Anita since the start of the scenario (stats counts each D the ring offered)
local function pushes(c) return rings(c).stats().pushes end

test("rings c push: hold 0 pushes a change to every target at once (today's behaviour)", function()
	local w, cs = world(0)
	local p0 = pushes(cs[1])
	cs[1].W.Char().price = 7000
	w:advance(5)
	eq(pushes(cs[1]) - p0, 2, "one D to each of the two targets within 5 s")
	eq(rings(cs[1]).stats().errors, 0, "no error")
	T.clean(w)
end)

test("rings c push: hold 10, two changes 4 s apart give one push round, 10 s after the second", function()
	local w, cs = world(10)
	local p0 = pushes(cs[1])
	cs[1].W.Char().price = 7000
	w:advance(4)
	cs[1].W.Char().price = 8000
	w:advance(5)
	eq(pushes(cs[1]) - p0, 0, "nothing went while the signature was still moving (9 s)")
	w:advance(8)
	local n1 = pushes(cs[1]) - p0
	ok(n1 >= 1 and n1 <= 2, "one push round once it was stable (" .. n1 .. "; a target who asked meanwhile is told by the answer)")
	for i = 2, 3 do eq(cs[i].W.drivers[cs[i].W.Key(ANITA)].price, 8000, "target " .. i .. " holds the last price") end
	w:advance(30)
	eq(pushes(cs[1]) - p0, n1, "and no second round")
	eq(rings(cs[1]).stats().errors, 0, "no error")
	T.clean(w)
end)

test("rings c push: hold 10, a signature that never settles goes after 2 x hold at most", function()
	local w, cs = world(10)
	local p0 = pushes(cs[1])
	for i = 1, 6 do
		cs[1].W.Char().price = 7000 + i * 100
		w:advance(4)
	end
	ok(pushes(cs[1]) - p0 >= 2, "pushed within 24 s although it kept changing")
	T.clean(w)
end)

test("rings c push: hold 10, going online is still told at once", function()
	local w = T.newWorld({ seed = 7 })
	local names = { ANITA, BOB, ANA }
	local cs = {}
	for i, n in ipairs(names) do
		cs[i] = ringDriver(w, n)
		know(cs[i], names)
	end
	T.settle(w)
	rings(cs[1]).K.PUSH_HOLD = 10
	T.goOnline(cs[2])
	T.goOnline(cs[3])
	w:advance(60)
	local p0 = pushes(cs[1])
	T.goOnline(cs[1])
	w:advance(8)
	ok(pushes(cs[1]) - p0 >= 2, "her D reached both ring members within 8 s of opening")
	T.clean(w)
end)
