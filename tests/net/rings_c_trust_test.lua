-- Rings 2.6.5 timing rules (rings-c): when and how often the 2.6.4 messages go, never what they mean. A home the second opinion caught
-- loses her sole rows at once; a rider checks a home no second driver can vouch for by her own plain questions; a lighthouse does not hand
-- pulled (provisional) rows to riders; and the Q and M on the wire keep the 2.6.4 format.
-- Helpers are the same as in rings_trust_test.lua (a real lighthouse with scripted drivers, a real rider with a scripted home).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SPOT = "Ratchet"
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5

local function alpha(i)
	local s = ""
	repeat
		s = string.char(96 + (i - 1) % 26 + 1) .. s
		i = math.floor((i - 1) / 26)
	until i == 0
	return s
end
local function dname(i) return "Dr" .. alpha(i) .. " Test" end
local function rname(i) return "Ri" .. alpha(i) .. " Rider" end
local function gname(i) return "Gh" .. alpha(i) .. " Ghost" end

local function dText(c, price, state, dest)
	return "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. c.W.VERSION
end

local function lighthouse(w, name)
	local c = R.driver(w, name or T.BOB, { netOnly = true, rewrite = R.onLists, spot = SPOT })
	w:splitChannel(c, "copy " .. c.player.name)
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	T.settle(w)
	T.goOnline(c)
	return c, c.W.Mod("Net.RingList"), c.W.Mod("Net.RingTrust")
end

local function bot(w, name, spot)
	if not w:player(name) then w:addBot(name, { spot = spot or SPOT }) end
end

local function member(w, c, name, price, state, dest)
	bot(w, name)
	w:inject(name, dText(c, price, state, dest), "WHISPER", c)
end

local function ring(w, c, n, price0)
	for i = 1, n do
		member(w, c, dname(i), (price0 or 6000) + i * 100)
		w:advance(1)
	end
end

local function ask(w, c, from, place, what, codes)
	bot(w, from)
	w:inject(from, c.W.Encode("Q", "1", "", "", place or "", what, codes or ""), "WHISPER", c)
end

local function mText(c, what, place, rows, unknown)
	local f = c.W.Mod("Net.RingList").buildM(what, place, rows, unknown)
	return c.W.Encode("M", unpack(f))
end

local function mrow(name, state, price, age, mark)
	return { name = name, state = state or "open", price = price or 6000, age = age or 5, mark = mark == nil and 1 or mark }
end

local function listsTo(w, c, to, what)
	local out = {}
	for _, e in ipairs(w:messages("M", c.player.name, "WHISPER")) do
		if e.target and e.target:lower() == to:lower() then
			local kind, _, f = c.W.Decode(e.text)
			local m = kind == "M" and c.W.Mod("Net.RingList").parseM(f) or nil
			if m and (not what or m.what == what) then out[#out + 1] = { m = m, text = e.text, f = f, at = e.at } end
		end
	end
	return out
end

local function rowNames(lists)
	local out = {}
	for _, l in ipairs(lists) do
		for _, r in ipairs(l.m.rows) do out[#out + 1] = r.name end
	end
	return out
end

local function has(list, name)
	for _, n in ipairs(list) do
		if n == name then return true end
	end
	return false
end

local function answers(w, c, script)
	local seen = #w.addonLog
	local RL = c.W.Mod("Net.RingList")
	return function()
		local log = w.addonLog
		for i = seen + 1, #log do
			local e = log[i]
			if e.from == c.player.name and e.chatType == "WHISPER" and e.result == 0 and e.text:match("^Q~") and e.target then
				local _, _, f = c.W.Decode(e.text)
				local q = RL.parseQ(f)
				if q and q.ask == "d" and script[e.target] then
					local rows = script[e.target]()
					if rows then w:inject(e.target, mText(c, "d", "", rows), "WHISPER", c) end
				end
			end
		end
		seen = #log
	end
end

local function run(w, seconds, step, done)
	for _ = 1, seconds do
		w:advance(1)
		if step then step() end
		if done and done() then return true end
	end
	return done and done() or false
end

local function whispersBy(w, from, name)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.chatType == "WHISPER" and e.result == 0 and e.target and e.target:lower() == name:lower() then n = n + 1 end
	end
	return n
end

---------------------------------------------------------------------------
-- The rider's half: a real rider, her home a scripted bot
---------------------------------------------------------------------------

local LH, LH2, SO = "Lig Housea", "Lig Houseb", "Sec Opinion"

local function riderWorld(seed, known)
	local w = T.newWorld({ seed = seed + SEED - 5 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	local stamp = r.env.time()
	for i, name in ipairs(known) do
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i, place = SPOT }
		w:addBot(name, { spot = SPOT })
	end
	T.settle(w)
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r
end

local function rQs(w, r)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", r.player.name, "WHISPER")) do
		local _, _, f = r.W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] ~= "" and f[5] or nil, text = m.text }
	end
	return out
end

local function rD(w, r, name, price, state)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. SPOT .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
end

local function rM(w, r, from, what, rows, unknown, place)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	local fields = r.W.Mod("Net.RingList").buildM(what, place or SPOT, rows, unknown)
	w:inject(from, r.W.Encode("M", unpack(fields)), "WHISPER", r)
end

local function rrow(name, state, price) return { name = name, state = state or "o", price = price or 6000, age = 5, mark = 1 } end

local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

-- seconds forward: every question the rider sends to a name in alive is answered with that driver's D (and an empty f for a list
-- question); hook(question) / hook(nil, second) let a test react
local function serve(w, r, alive, seconds, hook)
	local seen = #rQs(w, r)
	for i = 1, seconds do
		w:advance(1)
		local qs = rQs(w, r)
		for j = seen + 1, #qs do
			local to = qs[j].to
			if alive[to] then
				rD(w, r, to, alive[to])
				if qs[j].ask == "l" then rM(w, r, to, "f", {}) end
			end
			if hook then hook(qs[j]) end
		end
		seen = #qs
		if hook then hook(nil, i) end
	end
end

local function codeOf(r, name)
	local d = listed(r, name)
	if not d then return nil end
	return r.W.Mod("Net.RingList").code(r.W.Key(name), d.state, d.price, d.toldPlace ~= nil and d.toldPlace or d.dest)
end

-- plain questions (no list field) the rider whispered to a name
local function plainTo(w, r, name)
	local n = 0
	for _, q in ipairs(rQs(w, r)) do
		if q.to:lower() == name:lower() and not q.ask then n = n + 1 end
	end
	return n
end

---------------------------------------------------------------------------
-- Rule 1: a home the second opinion caught
---------------------------------------------------------------------------

test("rings c trust: a home the second opinion caught loses the rows only she vouches for at once; a row another informant also vouches for stays", function()
	local w, r = riderWorld(21, { LH })
	local Mod = r.W.Mod("Net.RingRider")
	local lhKey = r.W.Key(LH)
	local alive = { [LH] = 6000, [LH2] = 6300, [SO] = 6200 }
	local sole = { "Sl Aone", "Sl Btwo", "Sl Cthree", "Sl Dfour" }
	local shared = "Sh Shared"
	rD(w, r, LH)
	local rows = {}
	for i, n in ipairs(sole) do rows[i] = rrow(n, "o", 6000 + i) end
	rows[#rows + 1] = rrow(shared, "o", 6500)
	rM(w, r, LH, "f", rows)
	w:advance(2)
	eq(Mod.home(), lhKey, "she is home")
	eq(#Mod.told(), 5, "five told rows")
	rD(w, r, LH2, 6300) rD(w, r, SO, 6200)
	local answered
	local function hook(q)
		if q and q.ask == "s" and not answered then
			answered = q.to
			local unknown = {}
			for _, n in ipairs(sole) do unknown[#unknown + 1] = codeOf(r, n) end
			rM(w, r, q.to, "s", { rrow(shared, "o", 6500) }, unknown)
		end
	end
	local gone
	for _ = 1, 150 do
		serve(w, r, alive, 1, hook)
		if Mod.home() ~= lhKey then gone = true break end
	end
	ok(answered, "the second opinion was asked")
	ok(gone, "the home was caught and left")
	ok(r.W.Mod("Net.RingTrust").marked(lhKey), "she is marked")
	-- in the very second she is left (2.6.4: they stayed 150 s)
	for _, n in ipairs(sole) do ok(listed(r, n) == nil, n .. " is gone at once") end
	ok(listed(r, shared) ~= nil, "the row the second driver also vouches for stays")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Rule 2: the rider's own check of a home nobody can vouch for
---------------------------------------------------------------------------

local function selfWorld(seed, names, real)
	local w, r = riderWorld(seed, { LH })
	local TR = r.W.Mod("Net.RingTrust")
	local picks = {}
	local realFn = TR.selfAudit
	TR.selfAudit = function(homeKey, flagged)
		local copy = {}
		for k in pairs(flagged or {}) do copy[#copy + 1] = k end
		picks[#picks + 1] = { home = homeKey, keys = copy }
		return realFn(homeKey, flagged)
	end
	rD(w, r, LH)
	local rows = {}
	for i, n in ipairs(names) do
		if real then w:addBot(n, { spot = SPOT }) end
		rows[i] = rrow(n, "o", 6000 + i)
	end
	rM(w, r, LH, "f", { rows[1], rows[2], rows[3], rows[4], rows[5], rows[6] })
	w:advance(2)
	return w, r, TR, picks
end

local function ghosts()
	local names = {}
	for i = 1, 6 do names[i] = gname(i) end
	return names
end

test("rings c trust: nobody else at the place: a few of her rows are asked by my own plain whisper, unseen names first; two bounces mark the home, the rider leaves and her rows go", function()
	local names = ghosts()
	local w, r, TR, picks = selfWorld(22, names, false)
	local Mod = r.W.Mod("Net.RingRider")
	local lhKey = r.W.Key(LH)
	eq(Mod.home(), lhKey, "she is home")
	eq(#Mod.told(), 6, "six told rows")
	-- two of the names this client has seen before, four never
	local stamp = r.env.time()
	for _, i in ipairs({ 5, 6 }) do
		r.W.db.seenDrivers[r.W.Key(names[i])] = { name = names[i], addr = names[i], at = stamp - 5, place = SPOT }
	end
	local left
	for _ = 1, 150 do
		serve(w, r, { [LH] = 6000 }, 1)
		if Mod.home() ~= lhKey then left = true break end
	end
	eq(#picks, 1, "one self-check of this home")
	eq(#picks[1].keys, 4, "at most four rows, here four")
	for _, k in ipairs(picks[1].keys) do
		ok(k ~= r.W.Key(names[5]) and k ~= r.W.Key(names[6]), "a name seen before was left for later: " .. k)
	end
	local asked = 0
	for i = 1, 4 do asked = asked + math.min(1, plainTo(w, r, names[i])) end
	ok(asked >= 2, "plain whispers went to the unseen names (" .. asked .. ")")
	for i = 1, 4 do ok(plainTo(w, r, names[i]) <= 1, names[i] .. " was asked at most once") end
	ok(left, "the rider left her")
	ok(TR.marked(lhKey), "she is marked")
	for _, n in ipairs(names) do ok(listed(r, n) == nil, n .. " is gone with her") end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings c trust: an honest home whose checked drivers answer is kept, and a driver is self-checked once a session however many renewals", function()
	local names = ghosts()
	local w, r, TR, picks = selfWorld(23, names, true)
	local Mod = r.W.Mod("Net.RingRider")
	local lhKey = r.W.Key(LH)
	local alive = { [LH] = 6000 }
	for _, n in ipairs(names) do alive[n] = 6100 end
	serve(w, r, alive, 120)
	eq(#picks, 1, "her rows were self-checked")
	ok(#picks[1].keys <= 4, "at most four")
	local asked = 0
	for _, n in ipairs(names) do asked = asked + plainTo(w, r, n) end
	ok(asked >= 1 and asked <= 4, "whispers went to the checked drivers, at most four (" .. asked .. ")")
	eq(Mod.home(), lhKey, "the honest home is kept")
	ok(not TR.marked(lhKey), "not marked")
	ok(not TR.distrusted(lhKey), "not distrusted")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings c trust: a home whose checked names never answer is checked once only, however many renewals pass", function()
	local names = ghosts()
	local w, r, TR, picks = selfWorld(24, names, true) -- (real players who say nothing: no answer, no bounce)
	local Mod = r.W.Mod("Net.RingRider")
	local lhKey = r.W.Key(LH)
	serve(w, r, { [LH] = 6000 }, 560)
	eq(#picks, 1, "one self-check in 560 s, with two or more renewals")
	local asked = 0
	for _, n in ipairs(names) do asked = asked + plainTo(w, r, n) end
	ok(asked <= 4, "at most four whispers to her names (" .. asked .. ")")
	eq(Mod.home(), lhKey, "silence is no proof: she is kept")
	ok(not TR.marked(lhKey), "not marked")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Rule 3: a lighthouse gives no pulled rows to a rider
---------------------------------------------------------------------------

test("rings c trust: a lighthouse does not give pulled (provisional) rows to a rider in a list answer or a second opinion, but still checks them", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	RL.K.PROV_CHECK_AFTER = 100000 -- (provisional while the riders ask; the check is allowed after)
	ring(w, c, 3)
	local Z = "Zed Peer"
	bot(w, Z)
	local told = false
	local step = answers(w, c, { [dname(1)] = function()
		if told then return nil end
		told = true
		return { mrow(Z, "open", 6500, 4, 1) }
	end })
	run(w, 300, function() -- (a ring check goes out every 60 s: 2.6.5)
		if w.time % 15 < 1 then for i = 1, 3 do member(w, c, dname(i), 6000 + i * 100) end end
		step()
	end, function() return #RL.provisional() > 0 end)
	eq(#RL.provisional(), 1, "Zed Peer is provisional")
	ask(w, c, rname(2), "", "l", "")
	ask(w, c, rname(3), "", "s", "")
	w:advance(8)
	local lists = listsTo(w, c, rname(2), "f")
	ok(#lists >= 1, "a list answer went out")
	local names = rowNames(lists)
	ok(#names >= 1, "with rows in it")
	ok(not has(names, Z), "the pulled row is not in the list answer")
	local sec = listsTo(w, c, rname(3), "s")
	ok(#sec >= 1, "a second opinion went out")
	ok(not has(rowNames(sec), Z), "the pulled row is not in the second opinion")
	RL.K.PROV_CHECK_AFTER = 5
	run(w, 90, function()
		if w.time % 15 < 1 then for i = 1, 3 do member(w, c, dname(i), 6000 + i * 100) end end
		step()
	end)
	ok(whispersBy(w, c.player.name, Z) >= 1, "the lighthouse still checked the pulled row by her own whisper")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Rule 4: the wire format is the one of 2.6.4
---------------------------------------------------------------------------

test("rings c trust: the Q a rider sends and the M a lighthouse sends keep the 2.6.4 format (fields 4-6 of a list question, the same M fields)", function()
	local w, r = riderWorld(25, { LH })
	local RL = r.W.Mod("Net.RingList")
	serve(w, r, { [LH] = 6000 }, 3)
	local lq
	for _, q in ipairs(rQs(w, r)) do
		if q.to == LH and q.ask == "l" then lq = q break end
	end
	ok(lq, "a list question went to the home")
	if lq then
		ok(lq.text:match("^Q~%d+~%d+~~~" .. SPOT .. "~l~") ~= nil, "Q: field 4 the place, 5 the question, 6 the codes: " .. lq.text)
		eq(lq.fields[4], SPOT, "field 4 the place")
		eq(lq.fields[5], "l", "field 5 l")
		eq(type(lq.fields[6]), "string", "field 6 the codes")
		eq(r.W.Encode("Q", unpack(lq.fields)), lq.text, "it is exactly what the codec writes")
		local q = RL.parseQ(lq.fields)
		ok(q and q.ask == "l" and q.place == SPOT, "and the 2.6.4 parser reads it")
	end
	-- the lighthouse's M
	local w2 = T.newWorld({ seed = SEED })
	local c, RL2 = lighthouse(w2)
	ring(w2, c, 3)
	ask(w2, c, rname(1), "", "l", "")
	w2:advance(8)
	local lists = listsTo(w2, c, rname(1), "f")
	ok(#lists >= 1, "a list answer went out")
	for _, l in ipairs(lists) do
		eq(c.W.Encode("M", unpack(l.f)), l.text, "the M is exactly what the codec writes")
		ok(RL2.parseM(l.f) ~= nil, "and the parser reads it")
		eq(l.m.what, "f", "an f")
	end
	eq(#w.errors, 0, "no error")
	eq(#w2.errors, 0, "no error at the lighthouse")
	T.clean(w)
	T.clean(w2)
end)
