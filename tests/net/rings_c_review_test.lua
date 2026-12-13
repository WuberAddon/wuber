-- Rings 2.6.5 review round: a rider whose home is a 2.6.4 lighthouse (it keeps a subscription 150 s, the 2.6.5 rider renews every
-- 200 s) sees the lapse - the home answers a renewal with an f, a live subscription is answered with a c or nothing - renews that home
-- every 100 s and resyncs once; a driver who left during the lapse is not kept alive by the home's answers. And the two rules of the
-- second opinion and the self-check that the review asked to be pinned.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SPOT = "Ratchet"
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5
local LH = "Lig Housea"

local function rQs(w, r)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", r.player.name, "WHISPER")) do
		local _, _, f = r.W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] ~= "" and f[5] or nil, text = m.text }
	end
	return out
end

local function rD(w, r, name, price)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. SPOT .. "~1413~500~500~" .. (price or 6000) .. "~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
end

local function rM(w, r, from, what, rows)
	local fields = r.W.Mod("Net.RingList").buildM(what, SPOT, rows, nil)
	w:inject(from, r.W.Encode("M", unpack(fields)), "WHISPER", r)
end

local function rrow(name) return { name = name, state = "o", price = 6000, age = 5, mark = 1 } end
local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

-- A rider whose home is a scripted lighthouse that keeps a subscription subKeep seconds. A list question of a rider with no live
-- subscription is answered with an f (the rows her codes lack, or an empty f); a live one with a c of the rows lacking (nothing
-- when none lack). drivers: the names the home holds now (a function, so a test can let one leave).
local function world(seed, subKeep, drivers)
	local w = T.newWorld({ seed = seed + SEED - 5 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	r.W.db.seenDrivers[r.W.Key(LH)] = { name = LH, addr = LH, at = r.env.time() - 11, place = SPOT }
	w:addBot(LH, { spot = SPOT })
	for _, n in ipairs(drivers()) do w:addBot(n, { spot = SPOT }) end
	T.settle(w)
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	local RL = r.W.Mod("Net.RingList")
	local home = { lastAt = nil, questions = {}, fs = 0, cs = 0, mDelay = 0, pending = {} }
	local seen = #rQs(w, r)
	-- (home.mDelay > 0: her M follows her D that many seconds later, so a tick of the rider runs between the two)
	local function sendM(what, rows)
		if home.mDelay > 0 then home.pending[#home.pending + 1] = { at = w.time + home.mDelay, what = what, rows = rows }
		else rM(w, r, LH, what, rows) end
	end
	function home.run(seconds)
		for _ = 1, seconds do
			w:advance(1)
			local keep = {}
			for _, p in ipairs(home.pending) do
				if w.time >= p.at then rM(w, r, LH, p.what, p.rows) else keep[#keep + 1] = p end
			end
			home.pending = keep
			local qs = rQs(w, r)
			for j = seen + 1, #qs do
				local q = qs[j]
				if q.to == LH and q.ask == "l" then
					local t = w.time
					local pq = RL.parseQ(q.fields)
					home.questions[#home.questions + 1] = { at = t, empty = #pq.list == 0 }
					local live = home.lastAt and t - home.lastAt <= subKeep
					home.lastAt = t
					local rows = {}
					for _, n in ipairs(drivers()) do
						local d = listed(r, n)
						local have = d and RL.code(r.W.Key(n), d.state, d.price, d.toldPlace ~= nil and d.toldPlace or d.dest)
						if not (have and pq.codes[have]) then rows[#rows + 1] = rrow(n) end
					end
					rD(w, r, LH)
					if not live then
						home.fs = home.fs + 1
						sendM("f", rows)
					elseif #rows > 0 then
						home.cs = home.cs + 1
						sendM("c", rows)
					end
				end
			end
			seen = #qs
		end
	end
	return w, r, home
end

local function gaps(home)
	local out = {}
	for i = 2, #home.questions do out[#out + 1] = home.questions[i].at - home.questions[i - 1].at end
	return out
end

local A, B, C = "Ra Aone", "Rb Btwo", "Rc Cthree"

test("rings c review: a 2.6.4 home (subscription kept 150 s) is seen to drop me: renewed every 100 s, asked once with no codes, and a driver who left in the lapse goes", function()
	local gone = false
	local w, r, home = world(31, 150, function() return gone and { A, B } or { A, B, C } end)
	local Mod = r.W.Mod("Net.RingRider")
	home.run(30)
	eq(Mod.home(), r.W.Key(LH), "she is home")
	ok(listed(r, C) ~= nil, "Cthree is listed")
	-- the first renewal (about 200 s) finds the subscription lapsed (150 s): the driver left meanwhile, and the new subscription says nothing of her
	gone = true
	home.run(250)
	eq(Mod.listStats().lapsed, 1, "the lapse was seen once")
	home.run(300)
	eq(Mod.listStats().lapsed, 1, "and once only: the shorter renewal keeps the subscription alive")
	local g = gaps(home)
	local short = 0
	for i = 3, #g do ok(g[i] <= 115, "renewal " .. i .. " at " .. g[i] .. " s") short = short + 1 end
	ok(short >= 2, "several renewals at the short rhythm")
	local resync = 0
	for i = 2, #home.questions do if home.questions[i].empty then resync = resync + 1 end end
	eq(resync, 1, "one question with no codes (the resync)")
	ok(listed(r, C) == nil, "the driver who left in the lapse is gone from the list")
	ok(listed(r, A) ~= nil and listed(r, B) ~= nil, "the others stay")
	eq(Mod.home(), r.W.Key(LH), "the home is kept")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings c review: a 2.6.4 home whose M comes a few seconds after her D (a tick takes the D as the answer): the lapse still brings the resync and the driver who left goes", function()
	local gone = false
	local w, r, home = world(34, 150, function() return gone and { A, B } or { A, B, C } end)
	home.mDelay = 2
	local Mod = r.W.Mod("Net.RingRider")
	home.run(30)
	eq(Mod.home(), r.W.Key(LH), "she is home")
	ok(listed(r, C) ~= nil, "Cthree is listed")
	gone = true
	home.run(400)
	eq(Mod.listStats().lapsed, 1, "the lapse was seen once")
	local resync = 0
	for i = 2, #home.questions do if home.questions[i].empty then resync = resync + 1 end end
	eq(resync, 1, "one question with no codes (the resync)")
	ok(listed(r, C) == nil, "the driver who left in the lapse is gone from the list")
	ok(listed(r, A) ~= nil and listed(r, B) ~= nil, "the others stay")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings c review: a 2.6.5 home (subscription kept 260 s) never lapses: no resync and renewals stay about 200 s", function()
	local w, r, home = world(32, 260, function() return { A, B, C } end)
	local Mod = r.W.Mod("Net.RingRider")
	home.run(800)
	eq(Mod.listStats().lapsed, 0, "no lapse seen")
	local g = gaps(home)
	ok(#g >= 3, "several renewals")
	for i, v in ipairs(g) do ok(v >= 170 and v <= 230, "renewal " .. i .. " at " .. v .. " s") end
	local empties = 0
	for i = 2, #home.questions do if home.questions[i].empty then empties = empties + 1 end end
	eq(empties, 0, "no question with no codes")
	ok(listed(r, A) ~= nil and listed(r, C) ~= nil, "her rows stay")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The lighthouse's second opinion and the rider's self-check
---------------------------------------------------------------------------

local function lighthouse(w, name)
	local c = R.driver(w, name or T.BOB, { netOnly = true, rewrite = R.onLists, spot = SPOT })
	w:splitChannel(c, "copy " .. c.player.name)
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	T.settle(w)
	T.goOnline(c)
	return c, c.W.Mod("Net.RingList")
end

test("rings c review: a second opinion does not report a driver held only as a pulled row unknown (the home's honest row is not a lie)", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	RL.K.PROV_CHECK_AFTER = 100000
	local function bot(n) if not w:player(n) then w:addBot(n, { spot = SPOT }) end end
	local function member(n, price)
		bot(n)
		w:inject(n, "D~1~" .. SPOT .. "~1413~500~500~" .. price .. "~~open~1~0~~" .. c.W.VERSION, "WHISPER", c)
	end
	for i = 1, 3 do member("Dr" .. string.char(96 + i) .. " Test", 6000 + i * 100) w:advance(1) end
	local Z = "Zed Peer"
	bot(Z)
	local told = false
	local seen = #w.addonLog
	local function step()
		for i = seen + 1, #w.addonLog do
			local e = w.addonLog[i]
			if e.from == c.player.name and e.chatType == "WHISPER" and e.result == 0 and e.text:match("^Q~") and e.target then
				local _, _, f = c.W.Decode(e.text)
				local q = RL.parseQ(f)
				if q and q.ask == "d" and e.target == "Dra Test" and not told then
					told = true
					local m = RL.buildM("d", "", { { name = Z, state = "open", price = 6500, age = 4, mark = 1 } }, nil)
					w:inject(e.target, c.W.Encode("M", unpack(m)), "WHISPER", c)
				end
			end
		end
		seen = #w.addonLog
	end
	for _ = 1, 300 do
		w:advance(1)
		if w.time % 15 < 1 then for i = 1, 3 do member("Dr" .. string.char(96 + i) .. " Test", 6000 + i * 100) end end
		step()
		if #RL.provisional() > 0 then break end
	end
	local prov = RL.provisional()
	eq(#prov, 1, "Zed Peer is provisional")
	local zcode = RL.code(c.W.Key(Z), prov[1].state, prov[1].price, prov[1].place)
	local bogus = RL.code(c.W.Key("Zz Nobody"), "open", 6000, SPOT)
	bot("Ri Second")
	w:inject("Ri Second", c.W.Encode("Q", "1", "", "", "", "s", zcode .. bogus), "WHISPER", c)
	w:advance(8)
	local sec
	for _, e in ipairs(w:messages("M", c.player.name, "WHISPER")) do
		if e.target and e.target:lower() == "ri second" then
			local kind, _, f = c.W.Decode(e.text)
			local m = kind == "M" and RL.parseM(f) or nil
			if m and m.what == "s" then sec = m end
		end
	end
	ok(sec ~= nil, "a second opinion went out")
	if sec then
		local has = {}
		for _, u in ipairs(sec.unknown) do has[u] = true end
		ok(has[bogus], "a name nobody knows is reported unknown")
		ok(not has[zcode], "a driver held only as a pulled row is not reported unknown")
	end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings c review: the rider's own check picks only rows the home gave as heard within 60 s", function()
	local w = T.newWorld({ seed = 33 + SEED - 5 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	r.W.db.seenDrivers[r.W.Key(LH)] = { name = LH, addr = LH, at = r.env.time() - 11, place = SPOT }
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	local TR = r.W.Mod("Net.RingTrust")
	local picks = {}
	local realFn = TR.selfAudit
	TR.selfAudit = function(homeKey, flagged)
		local copy = {}
		for k in pairs(flagged or {}) do copy[r.W.drivers[k] and r.W.drivers[k].name or k] = true end
		picks[#picks + 1] = copy
		return realFn(homeKey, flagged)
	end
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	rD(w, r, LH)
	local fresh, stale = { "Fa One", "Fb Two" }, { "Sa One", "Sb Two", "Sc Three" }
	local rows = {}
	for _, n in ipairs(fresh) do w:addBot(n, { spot = SPOT }) rows[#rows + 1] = { name = n, state = "o", price = 6000, age = 10, mark = 1 } end
	for _, n in ipairs(stale) do w:addBot(n, { spot = SPOT }) rows[#rows + 1] = { name = n, state = "o", price = 6000, age = 200, mark = 1 } end
	rM(w, r, LH, "f", rows)
	for _ = 1, 150 do
		w:advance(1)
		rD(w, r, LH)
		if #picks > 0 then break end
	end
	eq(#picks, 1, "one self-check")
	local p = picks[1] or {}
	for _, n in ipairs(fresh) do ok(p[n], n .. " (heard 10 s ago) may be picked") end
	for _, n in ipairs(stale) do ok(not p[n], n .. " (heard 200 s ago) is not picked") end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)
