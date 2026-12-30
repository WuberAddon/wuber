-- 3.0.0: coupons and rainchecks are gone. What an older Wuber saved of them is taken out at the first login, without a word; a rider
-- whose ride one of them covered as the driver updated in the middle of it still owes nothing. And what lived in those files and is no
-- part of them works as before: "no summon here" from a rider's own Wuber (kind V), and the rides just paid by trade (DR.recentPaid).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAY = 86400

test("v300 no coupons: the saved books of an older Wuber are gone after a login, the rest stays, and nothing is said", function()
	local w = T.newWorld()
	local c = w:addClient(P.DRIVER, { spot = P.SPOT, class = "WARLOCK", shards = 5, saved = { Wuber = {
		coupons = { list = { ["dan miller"] = { state = "available", name = "Dan Miller" } } },
		rainchecks = { abcd1234 = { state = "active", driverKey = "bob stone", cover = 10000, expires = 1 } },
		rcFailed = { ABCDEF = { driverKey = "bob stone" } },
		favs = { ["bob stone"] = true },
		drive = { iou = { abcd1234 = { state = "active", rider = "dan miller", cover = 10000 } }, iouDay = { n = 1 }, floorAt = 5,
			blocklist = { ["bad man"] = { name = "Bad Man", at = 1 } } },
	} } })
	T.settle(w)
	local db = c.W.db
	for _, k in ipairs({ "coupons", "rainchecks", "rcFailed" }) do eq(db[k], nil, k) end
	for _, k in ipairs({ "iou", "iouDay", "floorAt" }) do eq(db.drive[k], nil, "drive." .. k) end
	ok(db.favs and db.favs["bob stone"], "a favourite stays")
	ok(db.drive.blocklist["bad man"], "the block list stays")
	eq(#c:findText("raincheck", false, true) + #c:findText("coupon", false, true), 0, "nothing is said on the screen")
	for _, line in ipairs(c.chatLines) do ok(not tostring(line):lower():find("raincheck") and not tostring(line):lower():find("coupon"), "nor in the chat: " .. tostring(line)) end
	T.clean(w)
end)

-- a row as 2.9 saved it: with a coupon, with a raincheck for the whole fare, and with one for half of it
for _, x in ipairs({ { "a coupon", { coupon = "available", price = 0, fullFare = 10000 }, 0 },
	{ "a raincheck for the whole fare", { voucher = "abcd1234", cover = 10000, fullFare = 10000, price = 0, wuberPrice = 0 }, 0 },
	{ "a raincheck for half of it", { voucher = "abcd1234", cover = 5000, fullFare = 10000, price = 5000, wuberPrice = 5000 }, 5000 } }) do
	test("v300 no coupons: the driver updates while a rider is in the group on " .. x[1] .. ": what they were told is due stays", function()
		local w = T.newWorld()
		local d, r = P.driver(w), P.rider(w)
		T.settle(w)
		P.open(w, d)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		w:advance(3)
		local n = 0
		d = w:reload(d, { throughDisk = function(saved)
			for _, ch in pairs(type(saved) == "table" and saved.chars or {}) do
				for _, row in ipairs(ch.queue and ch.queue.list or {}) do
					n = n + 1
					for k, v in pairs(x[2]) do row[k] = v end
				end
			end
			return saved
		end })
		eq(n, 1, "control: the row is in the saved queue")
		d.clickers = { P.CLICK1, P.CLICK2 }
		w:advance(5)
		local row = P.row(d, P.RIDER)
		eq(d.W.Drive.Due(row), x[3], "due")
		P.cast(w, d, P.RIDER)
		P.portal(w, P.CLICK1, P.CLICK2)
		P.takeSummon(w, r)
		w:advance(5)
		row = P.row(d, P.RIDER)
		eq(row and d.W.Drive.Due(row) or 0, x[3], "due after they landed")
		if x[3] == 0 then
			w:leave(P.RIDER)
			P.idle(w, 60)
			eq(d.W.Drive.BlockEntry(P.key(P.RIDER)), nil, "not blocked")
			eq(d.W.Drive.owing[P.key(P.RIDER)], nil, "owes nothing")
		end
		T.clean(w)
	end)
end

test("v300 no coupons: \"no summon here\" still reaches the driver's queue, by whisper only and three times for one ride at most", function()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	local M, Q = d.W.Mod("Net.Requests"), d.W.Mod("Drive.Queue")
	local heard = {}
	local was = Q.unheard
	Q.unheard = function(_, _, key, f) heard[#heard + 1] = key .. " " .. f[1] end
	for _ = 1, 5 do
		r.W.SendTo(P.DRIVER, "V", "nosummon", "ABCDEF")
		w:advance(2)
	end
	eq(table.concat(heard, ","), ("%s ABCDEF,"):rep(3):format(P.key(P.RIDER), P.key(P.RIDER), P.key(P.RIDER)):sub(1, -2), "three of five")
	M.heard(P.RIDER, P.RIDER, P.key(P.RIDER), { "nosummon", "GHIJKL" }, "CHANNEL")
	M.heard(P.RIDER, P.RIDER, P.key(P.RIDER), { "nosummon", "12" }, "WHISPER")
	M.heard(P.RIDER, P.RIDER, P.key(P.RIDER), { "nosummon" }, "WHISPER")
	eq(#heard, 3, "not from the channel, and not without a ride")
	M.heard(P.RIDER, P.RIDER, P.key(P.RIDER), { "nosummon", "GHIJKL" }, "WHISPER")
	eq(#heard, 4, "another ride counts for itself")
	Q.unheard = was
	T.clean(w)
end)

test("v300 no coupons: the rides paid by trade are kept over a /reload: the last 20, none a day old, and only what is needed of them", function()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	local DR, t = d.W.Drive, d.env.time()
	local list = {}
	for i = 1, 25 do list[i] = { ride = "RIDE" .. string.char(64 + i) .. "A", key = "rider " .. string.char(96 + i), paidAt = t - 100 + i, junk = {} } end
	list[#list + 1] = { ride = "OLDONE", key = "old one", paidAt = t - DAY }
	list[#list + 1] = { ride = "NOTIME", key = "no time" }
	list[#list + 1] = "junk"
	DR.RecentPaidLoad(list)
	eq(#DR.recentPaid, 20, "the last 20")
	eq(DR.recentPaid[20].ride, "RIDEYA", "the newest")
	for _, e in ipairs(DR.RecentPaidSave()) do
		eq(e.junk, nil, "plain facts only")
		ok(e.ride ~= "OLDONE" and e.ride ~= "NOTIME", "neither a day old nor without a time")
	end
	eq(DR.IsRider("rider y"), "maybe", "who has just paid may be a rider")
	eq(DR.IsRider("old one"), nil, "and nobody else")
	T.clean(w)
end)
