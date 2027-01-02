-- (4.2.1) Releases 2.6.3 to 4.2.0 knew a gold mark: a player who held one said so in every driver's message (D fields 25 and 34) and every
-- question (Q fields 3 and 11), and a message of its own, VG, carried the proof. This Wuber knows no such mark, and those releases go on
-- playing. What must hold beside them:
--   heard    what they claim and prove gives no look, no place in the order, no message of mine, no line in the log and no error
--   asked    a question that claims a mark and wants a proof gets what any question gets
--   saved    what an older Wuber saved of it is gone after the login, whatever it was; everything else is as it was
--   ride     a whole paid ride with them, in both directions, sends what it sends with somebody who has no mark
-- More of each: tests/net/claims_test.lua, tests/net/rider_turns_test.lua, tests/v2915/older_mark_test.lua, tests/v300/ask_order_test.lua.
-- lua5.1 tests/run.lua --files=v421/no_gold_mark_test
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local S = dofile(T.dir .. "/lib/strangers.lua")
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local CC = dofile(T.dir .. "/lib/callcount.lua")
local ME, ANA, VERA, BEN = T.TESTCHAR, "Ana Smith", "Vera Gold", "Ben Jones"
local PROOF = ("VG~1~2~1a2b3c~%s~%s~%s"):format(S.PROOF:sub(1, 60), S.PROOF:sub(61, 120), S.PROOF:sub(121))

-- everything that player sent: when, how, to whom, what
local function sent(w, name)
	local out = {}
	for _, e in ipairs(w:messages(nil, name)) do out[#out + 1] = ("%.1f %s %s %s"):format(e.at, e.chatType, tostring(e.target), e.text) end
	return table.concat(out, "\n")
end
local function logged(W)
	local n, real = { 0 }, W.Log
	W.Log = function(...) n[1] = n[1] + 1 return real(...) end
	return n
end

test("no gold mark: an older driver's claim and proof give no look, no place, no message, no log line and no error", function()
	local function scene(marked)
		local w = T.newWorld({ seed = 7 })
		local r = T.rider(w, ME)
		T.settle(w)
		local W = r.W
		S.knows(W)
		W.UI.Toggle(true)
		W.UI.HomeView("list")
		W.UI.Show("home")
		local lines = logged(W)
		for round = 1, 3 do
			S.hear(w, r, ANA, { ver = "3.0.3", price = 20000, order = 100 + round })
			S.hear(w, r, VERA, { ver = "3.0.3", price = 40000, order = 100 + round, flag = marked and "1", held = marked and "1" })
			S.hear(w, r, BEN, { ver = "3.0.3", price = 60000, order = 100 + round })
			for _, text in ipairs({ PROOF, "VG", "VG~1", "VG~1~2~~~~", "VG~1~" .. ("x~"):rep(60), PROOF, PROOF }) do
				if marked then w:inject(VERA, text, "WHISPER", r) w:inject(VERA, text, "CHANNEL") end
			end
			w:advance(20)
		end
		W.UI.Refresh(true)
		w:advance(1)
		local out = { sent = sent(w, ME), lines = lines[1], signs = W.Mod("Net.ChannelSlots").status().signs, order = {}, look = {} }
		for _, kind in ipairs({ "list", "best", "offer" }) do
			for _, d in ipairs(W.DriverList.Sorted(kind)) do out.order[#out.order + 1] = d.key end
		end
		for _, d in ipairs(W.UI.Drivers()) do out.look[#out.look + 1] = d.key .. ": " .. CC.look(CC.collect(W.UI.state.cards[d.key])) end
		eq(W.lastError, nil, "no error")
		eq(#w.errors, 0, tostring(w.errors[1]))
		T.clean(w)
		return out
	end
	local plain, gold = scene(false), scene(true)
	eq(#plain.look, 3, "control: three rows are drawn")
	eq(table.concat(plain.order, " ", 1, 3), "ana smith vera gold ben jones", "control: by the fare")
	eq(table.concat(gold.order, " "), table.concat(plain.order, " "), "the order")
	eq(table.concat(gold.look, "\n"), table.concat(plain.look, "\n"), "the rows as they are drawn")
	eq(gold.sent, plain.sent, "what the rider sent")
	eq(gold.lines, plain.lines, "lines in the log")
	eq(gold.signs, plain.signs, "bad signs for the channel")
end)

test("no gold mark: a question that claims one and wants a proof gets what any question gets", function()
	-- as 3.0.3 asks: along with the question for the row, or alone, holding the row already
	local plain = { "Q~1~1~~~~l~~3.0.3", "Q~1~1~~~~~~3.0.3" }
	local marked = { "Q~1~1~~1~~l~~3.0.3~~~~1", "Q~1~1~~1~~~~3.0.3~~~o1a2b~1" }
	local function scene(asks)
		local w = T.newWorld({ seed = 7 })
		local d = T.driver(w, BEN, { netOnly = true })
		w:addBot(ANA)
		T.settle(w)
		S.knows(d.W)
		T.goOnline(d)
		w:advance(40)
		for _, text in ipairs(asks) do
			w:inject(ANA, text, "WHISPER", d)
			w:advance(60)
			if asks == marked then w:inject(ANA, PROOF, "WHISPER", d) w:inject(ANA, PROOF, "CHANNEL") end
			w:advance(20)
		end
		local answers = 0
		for _, e in ipairs(w:messages("D", BEN, "WHISPER")) do if e.target:find(ANA, 1, true) then answers = answers + 1 end end
		local all = sent(w, BEN)
		eq(#w:messages("VG", BEN), 0, "no proof")
		eq(d.W.lastError, nil, "no error")
		T.clean(w)
		return all, answers
	end
	local want, n = scene(plain)
	eq(n, 2, "control: each question gets the row")
	eq((scene(marked)), want, "everything the driver sent")
end)

test("no gold mark: what an older Wuber saved of it is gone after the login, whatever it was, and nothing else has changed", function()
	local function text(v, at)
		if type(v) ~= "table" then return tostring(v) end
		local out = {}
		for k, x in pairs(v) do out[#out + 1] = tostring(k) .. "=" .. text(x) end
		table.sort(out)
		return "{" .. table.concat(out, ",") .. "}"
	end
	local function login(more)
		local w = T.newWorld({ seed = 7 })
		local saved = { favs = { ["vera gold"] = true }, advanced = true, notes = { v = 1, list = { ["vera gold"] = { name = "Vera Gold", text = "quick" } } }, minimapAngle = 77,
			chars = { [ME:lower()] = { wizard = true, price = 12000, driverNote = "hello" } } }
		for k, v in pairs(more or {}) do saved[k] = v end
		local r = T.rider(w, ME, { saved = { Wuber = saved } })
		T.settle(w)
		for k in pairs(r.W.db) do ok(not tostring(k):find("^vig"), "gone: " .. tostring(k)) end
		eq(r.W.lastError, nil, "no error")
		eq(#w.errors, 0, tostring(w.errors[1]))
		local left = text(Old.throughDisk(r.env.WuberDB))
		T.clean(w)
		return left
	end
	local plain = login()
	ok(plain:find("quick", 1, true) and plain:find("12000", 1, true) and plain:find("minimapAngle=77", 1, true), "control: the file was read")
	for what, file in pairs({
		["as it was written"] = { vig = true, vigNo = true, vigSeen = true, vigAsked = true, vigProofs = { [ME:lower()] = S.PROOF }, vigKept = { world = { ["vera gold"] = { p = S.PROOF, by = VERA, at = 1 } } } },
		["damaged"] = { vig = "x", vigNo = { 1 }, vigSeen = {}, vigAsked = 7, vigProofs = 5, vigKept = "?" },
		["damaged inside"] = { vig = { vig = {} }, vigProofs = { { 1 }, false }, vigKept = { 3, world = { 4, x = { at = "never" } } } },
	}) do eq(login(file), plain, what) end
end)

-- one paid ride, the older player with the mark or without; dv, rv: a packed release, nil: this Wuber. Gives what this Wuber whispered to the
-- older player, sorted, without what the older Wuber's own random numbers change: the ride's id, and the second a row was sent in (D field 26)
local function ride(dv, rv, marked)
	local w = T.newWorld({ seed = 7 })
	local function opts(version, o) return version and Old.opts(version, o) or o end
	local d = T.driver(w, P.DRIVER, opts(dv, { spot = P.SPOT, shards = 20 }))
	d.clickers = { P.CLICK1, P.CLICK2 }
	for _, n in ipairs(d.clickers) do w:addBot(n, { spot = P.SPOT, class = "MAGE" }) end
	d.W.Char().wizard, d.W.Char().price = true, 10000
	local r = T.rider(w, P.RIDER, opts(rv, { money = 500000 }))
	T.settle(w)
	S.knows(d.W, r.W)
	local old = dv and d or r
	if marked then
		S.claim(old.W)
		eq(old.W.VigFlag(), "1", "control: the older Wuber says it has the mark")
	end
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	w:advance(20)
	if rv then ok(r.W.RequestRide(P.key(P.DRIVER)), "asked") w:advance(1) else
		eq(r.W.UI.Driver(P.key(P.DRIVER)).mark, nil, "no mark on the row")
		P.request(w, r, P.DRIVER)
	end
	P.finish(w, d, r, 10000)
	eq(P.state(r), "done", "the ride is over")
	eq(r.player.money, 490000, "the rider paid 1g")
	eq(d.W.Drive.Stats().rides, 1, "the driver counts it")
	w:advance(30)
	local claims = 0
	for _, e in ipairs(w:messages(nil, old.player.name)) do
		local f = T.fields(e)
		if f[1] == "D" and f[27] == "1" or f[1] == "Q" and f[5] == "1" then claims = claims + 1 end
	end
	eq(claims > 0, marked, "control: the mark was claimed on the way: " .. claims)
	local own, id, out = dv and r or d, r.W.ride.id, {}
	for _, e in ipairs(w:messages(nil, own.player.name, "WHISPER")) do
		local f = T.fields(e)
		if f[1] == "D" then f[28] = "" end
		if H.key(e.target) == H.key(old.player.name) then out[#out + 1] = (table.concat(f, "~"):gsub("~" .. id, "~<id>")) end
	end
	table.sort(out)
	eq(#w:messages("VG", own.player.name), 0, "no message about the mark")
	-- (a released version draws its own pictures, which this tree may not have any more)
	for path in pairs(w.missingFiles or {}) do w.missingFiles[path] = nil end
	T.clean(w)
	return table.concat(out, "\n")
end
for _, version in ipairs({ "2.9.33", "3.0.3" }) do
	test("no gold mark: a whole paid ride with a driver on " .. version .. " who claims one: this rider sends what they send anyway", function()
		eq(ride(version, nil, true), ride(version, nil, false))
	end)
	test("no gold mark: a whole paid ride with a rider on " .. version .. " who claims one: this driver sends what they send anyway", function()
		eq(ride(nil, version, true), ride(nil, version, false))
	end)
end
