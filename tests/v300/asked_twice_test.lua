-- (3.0.0) A request that nobody answered goes out once more after 8 seconds, also behind an invite that was quicker. Whole rides in which the
-- request or its answer is lost on the way, with this Wuber and the released ones on either side: one row, one ride, one fare, whatever the
-- driver changes in between. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local KEY, FARE = P.key(P.RIDER), 10000

-- o.driver, o.rider: a released version (nil: this tree)
local function start(o)
	local w = T.newWorld()
	local function with(version, opts) return version and Old.opts(version, opts) or opts end
	local d = T.driver(w, P.DRIVER, with(o.driver, { spot = P.SPOT, shards = 20 }))
	d.clickers = {}
	for i, n in ipairs({ P.CLICK1, P.CLICK2 }) do
		w:addBot(n, { spot = P.SPOT, class = "MAGE" })
		d.clickers[i] = n
	end
	d.W.Char().wizard, d.W.Char().price = true, FARE
	local r = T.rider(w, P.RIDER, with(o.rider, { money = 500000 }))
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	return w, d, r, d.W.Drive
end
-- the rider's messages of one kind
local function sent(w, kind)
	local n = 0
	for _, e in ipairs(w.addonLog) do if e.from == P.RIDER and e.text:match("^[^~]*") == kind then n = n + 1 end end
	return n
end
local function rows(DR)
	local n = 0
	for _, c in pairs(DR.customers) do if P.key(c.name) == KEY then n = n + 1 end end
	return n
end

local LOST = {
	{ what = "the request is lost", drop = { R = 1 }, asks = 2 },
	{ what = "the answer is lost", drop = { A = 9, S = 9, P = 9 }, asks = 2 }, -- (every word of the driver in the first 7 seconds)
	{ what = "nothing is lost", drop = {}, asks = 1 },
}
local MEANWHILE = {
	{ what = "nothing else happens", go = function() end },
	{ what = "the driver asks more from now on", go = function(DR) DR.SetPrice(25000) end },
	{ what = "the driver lowers the price", go = function(DR) DR.SetPrice(FARE - 2000) end, lower = true },
	{ what = "it is the driver's last ride", go = function(DR) DR.SetLastRide(true) end },
	{ what = "a clicker without Wuber leads the group, so nobody of the crew can invite", go = function(DR, w, d)
		P.wait(w, 5, "in the group", function() return P.rowState(d, P.RIDER) == "joined" end)
		d.player.group.leader = P.CLICK1
		w:rosterChanged(d.player.group)
		w:advance(0.5)
		eq(DR.CanInvite(), false, "control: nobody can invite")
	end, back = function(w, d)
		d.player.group.leader = P.DRIVER
		w:rosterChanged(d.player.group)
		w:advance(1)
	end },
}

local function whole(o, lost, mean)
	local w, d, r, DR = start(o)
	w.drop = {}
	for k, n in pairs(lost.drop) do w.drop[k] = n end
	if o.waits then DR.SetOpt("autoInvite", false) end
	if o.rider then ok(r.W.RequestRide(P.key(P.DRIVER)), "asked") else P.request(w, r, P.DRIVER) end -- (a released version's page has its own words)
	local id, asks = r.W.ride.id, o.asks or lost.asks
	-- (the whisper of the same click, in the released version's own words: this tree's click has sent its own)
	if o.rider then w:botWhisper(P.RIDER, d, (r.W.RequestWhisper(P.key(P.DRIVER)))) end
	local from = w.time
	if not o.waits then P.reach(w, r, "invited", 5) end
	mean.go(DR, w, d)
	w:advance(math.max(0, from + 6.5 - w.time))
	eq(sent(w, "R"), 1, "control: asked once so far")
	w.drop = {}
	w:advance(14)
	eq(sent(w, "R"), asks, "how often it was asked")
	if o.waits then
		eq(P.rowState(d, P.RIDER), "queued", "control: waiting in the line")
		eq(rows(DR), 1, "one row in the line")
		DR.SetOpt("autoInvite", true)
		P.reach(w, r, "ingroup", 30)
		w:advance(3)
	end
	eq(P.state(r), "ingroup", "the rider's page: " .. tostring(r.W.ride and r.W.ride.reason))
	eq(r.W.ride.id, id, "the same ride")
	eq(rows(DR), 1, "one row")
	eq(P.rowState(d, P.RIDER), "joined")
	local due = P.row(d, P.RIDER).price
	eq(r.W.ride.price, due, "one fare on both sides")
	ok(due == FARE or mean.lower and due == FARE - 2000, "never more than what was asked for: " .. tostring(due))
	if mean.back then mean.back(w, d) end
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	w:advance(4)
	P.pay(w, d, r, due)
	P.wait(w, 20, "paid", function() return P.state(r) == "done" end)
	w:advance(30)
	eq(r.player.money, 500000 - due, "paid once")
	eq(#r.W.db.rides, 1, "one trip")
	eq(DR.session.rides, 1, "one ride in the driver's books")
	ok(rows(DR) <= 1, "no second row")
	eq(#DR.LeftUnpaidList(), 0, "nobody owes")
	eq(sent(w, "R"), asks, "not asked again and again")
	-- (a released version draws its own pictures, which its pack names and this tree may not have any more)
	local old = o.driver or o.rider
	for path in pairs(old and w.missingFiles or {}) do
		local file = path:lower():gsub("\\", "/"):match("^interface/addons/wuber/(.*)$")
		for known in pairs(Old.get(old).known) do
			if file and known:gsub("%.%w+$", "") == file:gsub("%.%w+$", "") then w.missingFiles[path] = nil break end
		end
	end
	T.clean(w)
end

for _, lost in ipairs(LOST) do
	for _, mean in ipairs(MEANWHILE) do
		test("asked twice: " .. lost.what .. ", " .. mean.what .. ": one ride, one row, one fare", function() whole({}, lost, mean) end)
	end
end
for _, version in ipairs(Old.versions) do
	for _, lost in ipairs(LOST) do
		test("asked twice: a driver with " .. version .. ", " .. lost.what .. ": one ride, one row, one fare", function() whole({ driver = version }, lost, MEANWHILE[1]) end)
	end
end
-- a rider who waits in the line: this Wuber's, and released ones, which (before 3.0.0) ask twice only there (behind an invite they never did)
for _, lost in ipairs(LOST) do
	test("asked twice: a rider in the line, " .. lost.what .. ": one ride, one row, one fare", function() whole({ waits = true }, lost, MEANWHILE[1]) end)
	for _, version in ipairs(Old.versions) do
		test("asked twice: a rider with " .. version .. " in the line, " .. lost.what .. ": one ride, one row, one fare", function() whole({ rider = version, waits = true }, lost, MEANWHILE[1]) end)
		test("asked twice: a rider with " .. version .. " invited at once, " .. lost.what .. ": one ride, one row, one fare", function() whole({ rider = version, asks = version:find("^2%.") and 1 or nil }, lost, MEANWHILE[1]) end)
	end
end
