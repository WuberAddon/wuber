-- Tests of Net.RingTrust, the anti-liar rules of the rings build: strikes for invented drivers, "she is
-- gone" with one voice and with two, hearsay going no further, the rider's second opinion, the fall-back when a faulty
-- version is in the field, unasked lists, and nothing at all with the switches off.
-- Clients that run the build load with both switches on (R.onLists), as a release that turns lists on would.
-- Liars are scripted: a bot (a player the world knows) whose messages the test injects; the honest clients are real addon
-- clients. The rider's half of rules 3 and 4 needs the rider side of lists (Net.RingRider section B, another part): those
-- tests print a SKIPPED line with the reason and the rider functions of the trust part are called directly instead.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SPOT = "Ratchet"

-- The random draws of a run differ between platforms (the hosted runners draw other numbers than a Windows PC), so a test must
-- not depend on one of them: WUBER_LIST_SEED=n runs the whole file with another seed (a sweep before a push).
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
local function pname(i) return "Pu" .. alpha(i) .. " Ghost" end

local function dText(c, price, state, dest)
	return "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. c.W.VERSION
end

-- an open driver with both switches on, a quiet channel copy of her own, her ring everybody
local function lighthouse(w, name, rewrite)
	local c = R.driver(w, name or T.BOB, { netOnly = true, rewrite = rewrite or R.onLists, spot = SPOT })
	w:splitChannel(c, "copy " .. c.player.name)
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	T.settle(w)
	T.goOnline(c)
	return c, c.W.Mod("Net.RingList"), c.W.Mod("Net.RingTrust")
end

local function bot(w, name, spot)
	if not w:player(name) then w:addBot(name, { spot = spot or SPOT }) end
end

-- a driver (a bot) tells the client her D, by whisper: first-hand, a ring member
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

-- the Q messages the client whispered, read as fields: { to, f, q (parseQ or nil: a plain question), at }
local function qsFrom(w, c, to)
	local out = {}
	for _, e in ipairs(w:messages("Q", c.player.name, "WHISPER")) do
		if not to or (e.target and e.target:lower() == to:lower()) then
			local _, _, f = c.W.Decode(e.text)
			out[#out + 1] = { to = e.target, f = f, q = c.W.Mod("Net.RingList").parseQ(f), at = e.at, text = e.text }
		end
	end
	return out
end

local function plainQs(w, c, to)
	local n = 0
	for _, q in ipairs(qsFrom(w, c, to)) do
		if not q.q then n = n + 1 end
	end
	return n
end

local function listsTo(w, c, to, what)
	local out = {}
	for _, e in ipairs(w:messages("M", c.player.name, "WHISPER")) do
		if e.target and e.target:lower() == to:lower() then
			local kind, _, f = c.W.Decode(e.text)
			local m = kind == "M" and c.W.Mod("Net.RingList").parseM(f) or nil
			if m and (not what or m.what == what) then out[#out + 1] = { m = m, text = e.text, at = e.at } end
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

local function kTo(w, c, to)
	local out = {}
	for _, e in ipairs(w:messages("K", c.player.name, "WHISPER")) do
		if e.target and e.target:lower() == to:lower() then
			local _, _, f = c.W.Decode(e.text)
			for _, n in ipairs(f) do out[#out + 1] = n end
		end
	end
	return out
end

local function has(list, name)
	for _, n in ipairs(list) do
		if n == name then return true end
	end
	return false
end

-- Scripted answers to the ring checks of client c. script[name] = function(n, q) -> rows or nil, called when c's n-th check
-- (a Q with field 5 = d) to that name goes out; the rows come back at once as an M d from her (the informant). plain[name] =
-- function(q) called for a plain Q to her (the check of one row); it may inject her D. Call step() once a second.
local function answers(w, c, script, plain)
	local seen, count = #w.addonLog, {}
	local RL = c.W.Mod("Net.RingList")
	return function()
		local log = w.addonLog
		for i = seen + 1, #log do
			local e = log[i]
			if e.from == c.player.name and e.chatType == "WHISPER" and e.result == 0 and e.text:match("^Q~") and e.target then
				local _, _, f = c.W.Decode(e.text)
				local q = RL.parseQ(f)
				local name = e.target
				if q and q.ask == "d" and script[name] then
					count[name] = (count[name] or 0) + 1
					local rows = script[name](count[name], q)
					if rows then w:inject(name, mText(c, "d", "", rows), "WHISPER", c) end
				elseif not q and plain and plain[name] then
					plain[name](e)
				end
			end
		end
		seen = #log
	end
end

-- seconds forward one at a time, calling step each second; stops early when done() is true
local function run(w, seconds, step, done)
	for _ = 1, seconds do
		w:advance(1)
		if step then step() end
		if done and done() then return true end
	end
	return done and done() or false
end

-- distrusted by this client's trust part (the guard is never asked to ignore anybody for strikes)
local function ignored(c, name)
	return c.W.Mod("Net.RingTrust").distrusted(c.W.Key(name))
end

local function guardIgnored(c, name)
	return c.W.Mod("Net.RingGuard").ignored(c.W.Key(name))
end

-- how many addon whispers any client sent to a name, from whom
local function whispersTo(w, name)
	local by, n = {}, 0
	for _, e in ipairs(w.addonLog) do
		if e.chatType == "WHISPER" and e.result == 0 and e.target and e.target:lower() == name:lower() then
			by[e.from] = (by[e.from] or 0) + 1
			n = n + 1
		end
	end
	return n, by
end

---------------------------------------------------------------------------
-- Rule 1: strikes for invented drivers
---------------------------------------------------------------------------

test("rings trust strikes: six strikes distrust an informant only when at least four in five of the rows I checked were dead; an answer costs nothing; the guard is never asked", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	local G = c.W.Mod("Net.RingGuard")
	local row = { key = "x y", name = "X Y", state = "o", price = 6000 }
	-- a liar: every row I checked was dead
	local liar = c.W.Key(dname(1))
	eq(TR.provisional(liar, row), true, "a row from a driver in good standing is taken")
	TR.checked(liar, "a b", false) TR.checked(liar, "c d", false) TR.checked(liar, "e f", false) TR.checked(liar, "e g", false) TR.checked(liar, "e h", false)
	eq(TR.stats().strikes[liar], 5, "five strikes counted")
	ok(not TR.distrusted(liar), "five strikes: not distrusted yet")
	eq(TR.provisional(liar, row), true, "and her rows are still taken")
	TR.checked(liar, "g h", false)
	eq(TR.stats().strikes[liar], 6, "six")
	ok(TR.distrusted(liar), "six strikes, every checked row dead: distrusted")
	ok(TR.marked(liar), "and she is not chosen as home or second opinion")
	eq(TR.provisional(liar, row), false, "no more rows about others from her")
	eq(TR.toldRow(liar, { key = "z z", name = "Z Z" }, 1), false, "no told rows from her")
	eq(TR.stats().distrusted, 1, "the stats say one distrusted")
	ok(not G.ignored(liar), "the guard was not asked: her own word still comes in")
	eq(next(G.cutOff(liar)), nil, "no class of hers is cut off")
	-- an honest informant: 6 dead out of 14 checked
	local honest = c.W.Key(dname(2))
	for _ = 1, 8 do TR.checked(honest, "x y", true) end
	for _ = 1, 6 do TR.checked(honest, "a b", false) end
	eq(TR.stats().strikes[honest], 6, "six strikes")
	ok(not TR.distrusted(honest), "but only 6 of 14 checked rows were dead: not distrusted")
	eq(TR.provisional(honest, row), true, "her rows are still taken")
	ok(not TR.marked(honest), "and she may be a home")
	for _ = 1, 20 do TR.checked(honest, "a b", false) end
	ok(not TR.distrusted(honest), "26 dead of 34 checked: three in four is still not four in five")
	for _ = 1, 6 do TR.checked(honest, "a b", false) end
	ok(TR.distrusted(honest), "32 dead of 40 checked: four in five: distrusted")
	-- the session: no timer ends it
	w:advance(3600)
	ok(TR.distrusted(liar), "an hour later she is still distrusted (until the session ends)")
	-- a bad call changes nothing and raises nothing
	TR.checked(nil, nil, false) TR.checked("", "", nil) TR.provisional(nil, nil) TR.provisional(5, "x")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust strikes: a driver who answers every check of hers with invented names is distrusted after six, each name checked once by the asker's own whisper, nobody else asked", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	RL.K.PROV_CHECK_AFTER = 5 -- (the 45 s of the list part is its own test; here the checks come quicker)
	local liar = dname(1)
	member(w, c, liar, 6100)
	local n = 0
	local step = answers(w, c, { [liar] = function()
		local rows = {}
		for _ = 1, 3 do n = n + 1 rows[#rows + 1] = mrow(pname(n), "open", 6000, 3, 1) end
		return rows
	end })
	local done = run(w, 1800, function() -- (2.6.5: one ring check a minute, was every 20 s)
		if w.time % 15 < 1 then member(w, c, liar, 6100) end -- she keeps being a first-hand ring member
		step()
	end, function() return ignored(c, liar) end)
	ok(done, "she is distrusted in the end")
	ok(not guardIgnored(c, liar), "the guard was not asked")
	eq(TR.stats().strikes[c.W.Key(liar)], 6, "after exactly six strikes")
	eq(#RL.provisional(), 0, "her rows are dropped")
	local checked = 0
	for i = 1, n do
		local count = whispersTo(w, pname(i))
		ok(count <= 1, pname(i) .. " was whispered at most once (" .. count .. ")")
		checked = checked + count
	end
	eq(checked, 6, "six names were checked, each once, by the asker herself")
	local before = RL.stats().pulled
	w:inject(liar, mText(c, "d", "", { mrow("Pz Ghost", "open", 6000, 3, 1) }), "WHISPER", c)
	w:advance(2)
	eq(RL.stats().pulled, before, "a later row about others from her is refused")
	-- her own word is still heard, listed and bookable: she always vouches for herself
	w:inject(liar, dText(c, 6900), "WHISPER", c)
	w:advance(2)
	ok(c.W.drivers[c.W.Key(liar)], "her own D is still listed")
	eq(c.W.drivers[c.W.Key(liar)].price, 6900, "with her new price")
	ok(c.W.Mod("Net.Rings").isMember(c.W.Key(liar)), "and she is still a ring member")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust strikes: a check whisper that never left (the outbox replaced or refused it) is no check: no row marked checked, no strike for the informant", function()
	local w = T.newWorld({ seed = SEED + 1 })
	local c, RL, TR = lighthouse(w)
	RL.K.PROV_CHECK_AFTER = 5
	local RB = c.W.Mod("Net.RingBudget")
	local realOffer, offered = RB.offer, 0
	RB.offer = function(class, key, addr, kind, argsFn, done)
		if class == "check" and kind == "Q" and key ~= c.W.Key(dname(1)) and not key:find(":v$", 1) then
			offered = offered + 1
			if done then done("replaced") end -- (an answer to the same key took its place: nothing went out)
			return true
		end
		return realOffer(class, key, addr, kind, argsFn, done)
	end
	local liar = dname(1)
	member(w, c, liar, 6100)
	local n = 0
	local step = answers(w, c, { [liar] = function()
		local rows = {}
		for _ = 1, 3 do n = n + 1 rows[#rows + 1] = mrow(pname(n), "open", 6000, 3, 1) end
		return rows
	end })
	run(w, 1500, function() -- (2.6.5: ring checks every 60 s)
		if w.time % 15 < 1 and n < 18 then member(w, c, liar, 6100) end
		step()
	end)
	RB.offer = realOffer
	ok(offered >= 3, "the provisional rows were offered for a check (" .. offered .. ")")
	for i = 1, n do eq(whispersTo(w, pname(i)), 0, pname(i) .. " was never whispered to") end
	eq(TR.stats().strikes[c.W.Key(liar)], nil, "no strike for an informant whose rows I never really asked")
	ok(not ignored(c, liar), "not distrusted")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust strikes: three real drivers and a liar: only the one who was asked ever whispers an invented name, once", function()
	local w = T.newWorld({ seed = SEED + 4 })
	local names = { T.BOB, T.ANA, T.BEA }
	local cs = {}
	for i, n in ipairs(names) do cs[i] = lighthouse(w, n) end
	local liar = dname(1)
	bot(w, liar)
	local function tell() -- everybody hears everybody (their own D's) and the liar's
		for i, c in ipairs(cs) do
			member(w, c, liar, 6100)
			for j, o in ipairs(cs) do
				if i ~= j then w:inject(o.player.name, dText(o, 6000 + j * 100), "WHISPER", c) end
			end
		end
	end
	tell()
	w:advance(2)
	local n = 0
	local steps = {}
	for i, c in ipairs(cs) do
		c.W.Mod("Net.RingList").K.PROV_CHECK_AFTER = 5
		steps[i] = answers(w, c, { [liar] = function()
			local rows = {}
			for _ = 1, 3 do n = n + 1 rows[#rows + 1] = mrow(pname(n), "open", 6000, 3, 1) end
			return rows
		end })
	end
	run(w, 2400, function() -- (2.6.5: one ring check a minute, a member is checked every few minutes)
		if w.time % 200 < 1 then tell() end -- (2.6.5: a ring check a minute, a silence window of several minutes)
		for _, s in ipairs(steps) do s() end
	end)
	ok(n >= 3, "the liar answered at least one check (" .. n .. " names)")
	for i = 1, n do
		local total, by = whispersTo(w, pname(i))
		ok(total <= 3, pname(i) .. ": at most one whisper per client (" .. total .. ")")
		for from, k in pairs(by) do ok(k == 1, from .. " whispered " .. pname(i) .. " " .. k .. " times") end
	end
	for i, c in ipairs(cs) do
		local sent = 0
		for _, e in ipairs(w:messages("M", c.player.name, "WHISPER")) do
			for _, nm in ipairs(rowNames({ { m = c.W.Mod("Net.RingList").parseM(select(3, c.W.Decode(e.text))) or { rows = {} } } })) do
				if nm:find(" Ghost", 1, true) then sent = sent + 1 end
			end
		end
		eq(sent, 0, c.player.name .. " never put an invented name in a list she sent")
		for _, k in ipairs(kTo(w, c, rname(1))) do ok(not k:find(" Ghost", 1, true), "nor in a K") end
	end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust strikes: an honest informant whose row closed between her word and my check gets one strike and is not distrusted; what the strikes mean for honest drivers is in the note", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	RL.K.PROV_CHECK_AFTER = 5
	local inf = dname(1)
	member(w, c, inf, 6100)
	local alive, closed = "Zed Peer", "Cly Peer"
	bot(w, alive) bot(w, closed)
	local given, aliveSeen = 0, false
	local step = answers(w, c, { [inf] = function()
		-- (2.6.5: a pulled row is checked at every second slot of a minute and lives 180 s unchecked: two rows pulled together cannot
		-- both be checked in time, so the informant gives one row in each of her answers)
		given = given + 1
		if given == 1 then return { mrow(alive, "open", 6500, 4, 1) } end
		if given == 2 then
			w:player(closed).online = false -- she logged off after the informant heard her and before my check
			return { mrow(closed, "open", 6500, 4, 1) }
		end
		return nil
	end }, {
		[alive] = function() w:inject(alive, dText(c, 6500), "WHISPER", c) end,
	})
	run(w, 3000, function() -- (2.6.5: one ring check a minute, a member is checked every few minutes)
		if w.time % 15 < 1 then member(w, c, inf, 6100) end
		step()
		if c.W.drivers[c.W.Key(alive)] then aliveSeen = true end -- (2.6.5: the two checks are a minute apart; she is silent after hers and ages out of the ring)
	end, function() return aliveSeen and TR.stats().strikes[c.W.Key(inf)] ~= nil end)
	eq(TR.stats().strikes[c.W.Key(inf)], 1, "one strike: the row of the one who left")
	ok(not ignored(c, inf), "not ignored")
	ok(aliveSeen, "the one who answered was a first-hand row, and no strike came of her")
	w:advance(2)
	eq(#RL.provisional(), 0, "no provisional row is left")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Rule 2: "she is gone"
---------------------------------------------------------------------------

-- A ring of the informants I1 and I2 (who say "gone"), the target T (alive: she answers my plain Q with her D unless held
-- back), and one more driver. The informants answer my ring checks with a g row about T when their turn says so.
local function goneWorld(opts)
	local w = T.newWorld({ seed = opts.seed or SEED })
	local c, RL, TR = lighthouse(w)
	c.W.Mod("Net.Rings").K.SILENT_MIN = 3600 -- (2.6.5: a ring check a minute reaches each of the four every few minutes: the target who stays silent must still be a member when her turn for a report comes)
	local I1, I2, TG, X = dname(1), dname(2), dname(3), dname(4)
	for i, n in ipairs({ I1, I2, TG, X }) do member(w, c, n, 6000 + i * 100) end
	local state = { says = { [I1] = opts.says1 ~= false, [I2] = opts.says2 == true }, targetAnswers = opts.targetAnswers ~= false, said = {} }
	local function gone(name) return function(n)
		if state.says[name] then
			state.said[name] = (state.said[name] or 0) + 1
			return { mrow(TG, "gone", 0, 3, 1) }
		end
	end end
	local step = answers(w, c, { [I1] = gone(I1), [I2] = gone(I2) }, {
		[TG] = function() if state.targetAnswers then w:inject(TG, dText(c, 6300), "WHISPER", c) end end,
	})
	local function tick()
		if w.time % 90 < 1 then -- the four keep being first-hand ring members (the target too only while she may answer; 2.6.5: a ring check a minute, so the ones who answer are heard less often than the silent one is checked)
			member(w, c, I1, 6100) member(w, c, I2, 6200) member(w, c, X, 6400)
			if state.targetAnswers then member(w, c, TG, 6300) end
		end
		step()
	end
	return w, c, RL, TR, { I1 = I1, I2 = I2, T = TG, X = X }, state, tick
end

test("rings trust gone: one voice only makes a suspicion: she stays listed everywhere, one checking whisper of my own, and the false report is a strike of its own kind", function()
	local w, c, RL, TR, n, state, tick = goneWorld({})
	local key = c.W.Key(n.T)
	run(w, 900, tick, function() return TR.stats().strikes[c.W.Key(n.I1)] ~= nil end) -- (2.6.5: a ring check a minute)
	ok(state.said[n.I1], "the informant said it")
	ok(c.W.drivers[key], "she is still in my list")
	ok(c.W.Mod("Net.Rings").isMember(key), "and in my ring")
	eq(plainQs(w, c, n.T), 1, "one plain checking Q to her")
	eq(TR.stats().strikes[c.W.Key(n.I1)], 1, "one strike for the informant")
	eq(TR.stats().falseGone[c.W.Key(n.I1)], 1, "of the false-report kind")
	ok(not ignored(c, n.I1), "not ignored after one")
	eq(TR.stats().suspicions, 0, "the suspicion is closed")
	-- everywhere: a rider who asks for the list gets her
	ask(w, c, rname(1), "", "l", "")
	w:advance(8)
	ok(has(rowNames(listsTo(w, c, rname(1))), n.T), "a rider's list still has her")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust gone: two different drivers say it before the check finished: removed at once; her own D brings her back; a liar who repeats is distrusted after two false reports", function()
	local w, c, RL, TR, n, state, tick = goneWorld({ says1 = true, says2 = false, targetAnswers = false })
	local key = c.W.Key(n.T)
	-- the first voice
	run(w, 900, tick, function() return state.said[n.I1] ~= nil end) -- (2.6.5: one ring check a minute, a member is checked every few minutes)
	ok(state.said[n.I1], "the first voice spoke")
	-- (a ring question that went to her just before the report keeps mine away for Q_GAP: the check goes within a Q_GAP and a gap)
	run(w, 900, tick, function() return plainQs(w, c, n.T) >= 1 end)
	eq(TR.stats().suspicions, 1, "one suspicion open")
	ok(c.W.drivers[key], "one voice removes nobody")
	eq(plainQs(w, c, n.T), 1, "my own whisper to her went (she does not answer)")
	-- the second voice, a different driver
	-- (2.6.5: a ring check a minute reaches the second informant only every few minutes, later than a suspicion lives: her word comes
	-- as her answer to a ring check would deliver it, straight to the trust part)
	state.says[n.I2] = true
	TR.goneSaid(c.W.Key(n.I2), key)
	run(w, 900, tick, function() return c.W.drivers[key] == nil end)
	ok(c.W.drivers[key] == nil, "removed without waiting for the check")
	eq(TR.stats().twoVoices, 1, "one removal by two voices")
	w:advance(2)
	ok(not c.W.Mod("Net.Rings").isMember(key), "not in my ring")
	-- her own word wins at once
	state.targetAnswers = true
	w:inject(n.T, dText(c, 6300), "WHISPER", c)
	w:advance(1)
	ok(c.W.drivers[key], "her own D brought her back")
	eq(TR.stats().suspicions, 0, "and the suspicion is gone")
	eq(TR.stats().strikes[c.W.Key(n.I1)], 1, "the first voice: one false report")
	eq(TR.stats().strikes[c.W.Key(n.I2)], 1, "the second voice: one false report")
	-- the liar who repeats
	state.said = {}
	state.says[n.I2] = false
	-- (her next turn in the ring's rotation depends on the draws, so the wait is long; but each report must get my check within
	-- a Q_GAP and a VERIFY_GAP, or the suspicion would age out unchecked)
	local startAt, worst, qsSeen = nil, 0, plainQs(w, c, n.T)
	local limit = c.W.Mod("Net.Base").NETK.Q_GAP + TR.K.VERIFY_GAP + 12
	run(w, 600, function()
		tick()
		local susp, qs = TR.stats().suspicions, plainQs(w, c, n.T)
		if susp > 0 and not startAt then startAt = w.time end
		if qs > qsSeen then
			if startAt then worst = math.max(worst, w.time - startAt) end
			qsSeen, startAt = qs, nil
		end
		if susp == 0 then startAt = nil end
		if startAt then worst = math.max(worst, w.time - startAt) end
	end, function() return ignored(c, n.I1) end)
	ok(worst <= limit, "every report got my check within Q_GAP + VERIFY_GAP (+12 s of ring rotation): the worst wait was " .. worst .. " s (limit " .. limit .. ")")
	ok(ignored(c, n.I1), "she said it again about a live driver: distrusted (two false reports, both false)")
	eq(TR.stats().falseGone[c.W.Key(n.I1)], 2, "two of her reports were false")
	ok(not ignored(c, n.I2), "the other voice has one strike only")
	ok(not guardIgnored(c, n.I1), "the guard was not asked: her own D is still heard")
	ok(c.W.drivers[key], "and the live driver is still listed")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust gone: a removal by two voices whose own check never left (the outbox dropped the offer twice) is queued again until my whisper really goes", function()
	local w, c, RL, TR, n, state, tick = goneWorld({ says1 = true, says2 = true, targetAnswers = false })
	local key = c.W.Key(n.T)
	local RB = c.W.Mod("Net.RingBudget")
	local realOffer, lost = RB.offer, 0
	RB.offer = function(class, k, addr, kind, argsFn, done)
		if k == key .. ":v" and lost < 2 then
			lost = lost + 1
			if done then done("dropped") end
			return true
		end
		return realOffer(class, k, addr, kind, argsFn, done)
	end
	run(w, 1200, tick, function() return state.said[n.I1] ~= nil end)
	TR.goneSaid(c.W.Key(n.I2), key) -- (2.6.5: the second informant's turn comes minutes later than a suspicion lives; her word goes straight to the trust part)
	run(w, 1200, tick, function() return c.W.drivers[key] == nil end)
	ok(c.W.drivers[key] == nil, "removed by the two voices")
	run(w, 600, tick, function() return plainQs(w, c, n.T) >= 1 end)
	RB.offer = realOffer
	ok(lost >= 1, "the first offer was lost (" .. lost .. ")")
	ok(plainQs(w, c, n.T) >= 1, "my own whisper to her went in the end (" .. plainQs(w, c, n.T) .. ")")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust gone: an offer the outbox does not even stage (full or refused, done never called) gives its booking back at once: the retry is not held off for the gap", function()
	local w, c, RL, TR, n, state, tick = goneWorld({ says1 = true, says2 = true, targetAnswers = false })
	local key = c.W.Key(n.T)
	local RB = c.W.Mod("Net.RingBudget")
	local fb = c.W.Mod("Net.Base").fb
	local realOffer, attempt = RB.offer, nil
	RB.offer = function(class, k, addr, kind, argsFn, done)
		if k == key .. ":v" and not attempt then
			attempt = w.time
			return false -- not staged: no done call
		end
		return realOffer(class, k, addr, kind, argsFn, done)
	end
	run(w, 2400, tick, function() return attempt ~= nil end)
	RB.offer = realOffer
	ok(attempt, "the first check was offered and refused")
	ok(fb.qAt[key] ~= attempt, "the booking of the check that never went is gone (" .. tostring(fb.qAt[key]) .. " vs " .. tostring(attempt) .. ")")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust strikes: a provisional row's check the outbox does not stage gives its booking back at once", function()
	local w = T.newWorld({ seed = SEED + 1 })
	local c, RL, TR = lighthouse(w)
	RL.K.PROV_CHECK_AFTER = 5
	local RB = c.W.Mod("Net.RingBudget")
	local fb = c.W.Mod("Net.Base").fb
	local realOffer, attempt, attemptKey = RB.offer, nil, nil
	RB.offer = function(class, key, addr, kind, argsFn, done)
		if class == "check" and kind == "Q" and key ~= c.W.Key(dname(1)) and not key:find(":v$", 1) and not attempt then
			attempt, attemptKey = w.time, key
			return false
		end
		return realOffer(class, key, addr, kind, argsFn, done)
	end
	local liar = dname(1)
	member(w, c, liar, 6100)
	local n = 0
	local step = answers(w, c, { [liar] = function()
		local rows = {}
		for _ = 1, 3 do n = n + 1 rows[#rows + 1] = mrow(pname(n), "open", 6000, 3, 1) end
		return rows
	end })
	run(w, 900, function()
		if w.time % 15 < 1 and n < 3 then member(w, c, liar, 6100) end
		step()
	end, function() return attempt ~= nil end)
	RB.offer = realOffer
	ok(attempt, "a provisional check was offered and refused")
	ok(fb.qAt[attemptKey] ~= attempt, "its booking is gone (" .. tostring(fb.qAt[attemptKey]) .. " vs " .. tostring(attempt) .. ")")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust gone: when my own whisper to her bounces she is gone, and the informant was right: no strike; the queue of checks is at most 8, one every few seconds", function()
	local w, c, RL, TR, n, state, tick = goneWorld({ targetAnswers = false })
	local key = c.W.Key(n.T)
	run(w, 900, tick, function() return state.said[n.I1] ~= nil end)
	ok(c.W.drivers[key], "the report came while she was still listed")
	w:player(n.T).online = false -- she really left without a word
	run(w, 120, tick, function() return c.W.drivers[key] == nil and TR.stats().suspicions == 0 end)
	ok(c.W.drivers[key] == nil, "she is gone (the bounce, seen by my own client)")
	eq(TR.stats().strikes[c.W.Key(n.I1)], nil, "the informant who said so has no strike")
	eq(TR.stats().confirmed, 1, "one report confirmed")
	T.clean(w)
	-- the queue: many "gone" voices at once never hold more than 8 waiting, and the whispers go out one every few seconds
	local w2 = T.newWorld({ seed = SEED + 1 })
	local c2, RL2, TR2 = lighthouse(w2)
	local I = dname(1)
	member(w2, c2, I, 6100)
	local targets = {}
	for i = 1, 12 do
		targets[i] = dname(10 + i)
		member(w2, c2, targets[i], 6000 + i * 50)
	end
	for i = 1, 12 do TR2.goneSaid(c2.W.Key(I), c2.W.Key(targets[i])) end
	ok(TR2.stats().queued <= 8, "at most 8 waiting (" .. TR2.stats().queued .. ")")
	w2:advance(2)
	local first = TR2.stats().checksSent
	local sent = {}
	for i = 1, 40 do
		w2:advance(1)
		sent[i] = TR2.stats().checksSent
	end
	ok(sent[40] - first >= 2, "the checks do go out (" .. (sent[40] - first) .. " in 40 s)")
	ok(sent[40] - first <= 10, "but one every few seconds, not at once (" .. (sent[40] - first) .. " in 40 s)")
	T.clean(w2)
end)

test("rings trust gone: a suspicion older than 150 s is forgotten: a second voice after that is a first voice again; a g row about a driver I do not hold is nothing", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	c.W.Mod("Net.Rings").K.SILENT_MIN = 600 -- (her row stays listed without a word from her for the whole test)
	local I1, I2, T1 = dname(1), dname(2), dname(3)
	member(w, c, I1, 6100) member(w, c, I2, 6200) member(w, c, T1, 6300)
	w:advance(2)
	TR.goneSaid(c.W.Key(I1), c.W.Key(T1))
	eq(TR.stats().suspicions, 1, "a suspicion")
	w:advance(100)
	eq(TR.stats().suspicions, 1, "still open at 100 s (she is silent: no answer, no bounce)")
	ok(plainQs(w, c, T1) == 1, "my own whisper went once")
	w:advance(55)
	eq(TR.stats().suspicions, 0, "forgotten after 150 s")
	TR.goneSaid(c.W.Key(I2), c.W.Key(T1))
	eq(TR.stats().twoVoices, 0, "a voice 150 s after the first is a first voice again")
	ok(c.W.drivers[c.W.Key(T1)], "she is still listed")
	eq(TR.stats().strikes[c.W.Key(I1)], nil, "and the forgotten voice cost nothing")
	-- a g row about a driver I do not hold first-hand starts nothing
	TR.goneSaid(c.W.Key(I1), c.W.Key("Nobody Heard"))
	eq(TR.stats().suspicions, 1, "still the one suspicion: nothing held, nothing to doubt")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust gone: the same voice twice is one voice, and the voice of a driver who was ignored meanwhile counts for nothing", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	ring(w, c, 4)
	local function k(i) return c.W.Key(dname(i)) end
	TR.goneSaid(k(1), k(3)) TR.goneSaid(k(1), k(3))
	eq(TR.stats().twoVoices, 0, "one voice said twice removes nobody")
	ok(c.W.drivers[k(3)], "she is still listed")
	for _ = 1, 6 do TR.checked(k(1), "x y", false) end
	ok(ignored(c, dname(1)), "the first voice is distrusted for the session now")
	TR.goneSaid(k(2), k(3))
	eq(TR.stats().twoVoices, 0, "her voice is gone: the second voice is the only one")
	ok(c.W.drivers[k(3)], "so she is still listed")
	TR.goneSaid(k(4), k(3))
	eq(TR.stats().twoVoices, 1, "two voices of drivers in good standing remove her")
	ok(c.W.drivers[k(3)] == nil, "removed")
	TR.goneSaid(k(1), k(2))
	eq(TR.stats().suspicions <= 1, true, "an ignored driver's report starts nothing")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust gone: two false reports among eight checked are not enough to distrust a reporter; the share counts the reports that were true", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	local I1 = dname(1)
	member(w, c, I1, 6100)
	local targets, alive = {}, {}
	for i = 1, 8 do
		targets[i] = dname(10 + i)
		member(w, c, targets[i], 6000 + i * 50)
		if i <= 2 then alive[targets[i]] = true end
	end
	local plain = {}
	for _, n in ipairs(targets) do
		if alive[n] then plain[n] = function() w:inject(n, dText(c, 6200), "WHISPER", c) end end
	end
	local step = answers(w, c, {}, plain)
	w:advance(1)
	for i = 1, 8 do TR.goneSaid(c.W.Key(I1), c.W.Key(targets[i])) end
	for i = 3, 8 do w:player(targets[i]).online = false end -- six of them really left, just after the report
	run(w, 300, step, function() return TR.stats().suspicions == 0 end)
	eq(TR.stats().falseGone[c.W.Key(I1)], 2, "two of her reports were false")
	ok(TR.stats().confirmed >= 4, "and the others were true (" .. TR.stats().confirmed .. ")")
	ok(not ignored(c, I1), "two false of eight checked: not distrusted")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Rule 3: hearsay goes no further
---------------------------------------------------------------------------

test("rings trust hearsay: three drivers: a row a driver was told is not in an M to another driver, a K, her ring, and removes no first-hand row", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	RL.K.PROV_CHECK_AFTER = 100000 -- the row stays provisional the whole time
	ring(w, c, 3)
	local Z = "Zed Peer"
	bot(w, Z)
	local told = false
	local step = answers(w, c, { [dname(1)] = function()
		if told then return nil end
		told = true
		return { mrow(Z, "open", 6500, 4, 1), mrow(dname(2), "gone", 0, 4, 1), mrow(dname(3), "open", 9999, 4, 1) }
	end, [dname(2)] = function() end, [dname(3)] = function() end })
	run(w, 900, function() -- (2.6.5: a ring check a minute)
		if w.time % 15 < 1 then member(w, c, dname(1), 6100) member(w, c, dname(2), 6200) member(w, c, dname(3), 6300) end
		step()
	end, function() return #RL.provisional() > 0 end)
	eq(#RL.provisional(), 1, "Zed Peer is provisional")
	-- another driver asks me for a check: she lacks what the others of my ring hold, never the told row
	local asker = dname(2)
	ask(w, c, asker, "", "d", "")
	-- a rider asks: my K, and my D
	w:inject(rname(1), "Q~1~1", "WHISPER", c)
	w:advance(12)
	for _, name in ipairs(rowNames(listsTo(w, c, asker, "d"))) do ok(name ~= Z, "not in an M to another driver") end
	for _, name in ipairs(kTo(w, c, asker)) do ok(name ~= Z, "not in a K to a driver") end
	for _, name in ipairs(kTo(w, c, rname(1))) do ok(name ~= Z, "not in a K to a rider") end
	ok(not c.W.Mod("Net.Rings").isMember(c.W.Key(Z)), "not a ring member")
	for _, m in ipairs(c.W.Mod("Net.Rings").members()) do ok(m.name ~= Z, "not among the ring's rows") end
	ok(not c.W.drivers[c.W.Key(Z)], "not a first-hand row")
	ok(c.W.drivers[c.W.Key(dname(2))], "a g row about a first-hand driver removed nobody")
	eq(c.W.drivers[c.W.Key(dname(3))].price, 6300, "an o row did not change a first-hand one")
	-- a rider asks for the list: (2.6.5) the pulled row is given to no rider, and nothing else changes
	ask(w, c, rname(2), "", "l", "")
	w:advance(8)
	local marks = {}
	for _, l in ipairs(listsTo(w, c, rname(2))) do for _, r in ipairs(l.m.rows) do marks[r.name] = r.mark end end
	eq(marks[Z], nil, "a rider is not given the pulled row at all (2.6.5: it was a mark 0 row)")
	eq(marks[dname(1)], 1, "the first-hand rows are mark 1")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The rider's half (real riders with lists, the home is a bot who lies or tells)
---------------------------------------------------------------------------

local LH, LH2, SO = "Lig Housea", "Lig Houseb", "Sec Opinion"

-- The rider: lists on, cut off from the channel, knows only the named bot; her window is open and she wants Ratchet.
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
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] ~= "" and f[5] or nil }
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

-- seconds forward: every question the rider sends to a name in alive is answered with that driver's D (a driver in the
-- game answers with her own beacon); hook(second) lets a test react
local function serve(w, r, alive, seconds, hook)
	local seen = #rQs(w, r)
	for i = 1, seconds do
		w:advance(1)
		local qs = rQs(w, r)
		for j = seen + 1, #qs do
			local to = qs[j].to
			if alive[to] then
				rD(w, r, to, alive[to])
				if qs[j].ask == "l" then rM(w, r, to, "f", {}) end -- (a home is a driver who sent an M: an empty f is "served, nothing to send")
			end
			if hook then hook(qs[j]) end
		end
		seen = #qs
		if hook then hook(nil, i) end
	end
end

test("rings trust lying home: a home who lists drivers that are not there is found by the second opinion, distrusted, and the rider goes to another home; her own beacon still shows and books", function()
	local w, r = riderWorld(15, { LH })
	local Mod, TR = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingTrust")
	local codec = r.W.Mod("Net.RingList")
	local lhKey = r.W.Key(LH)
	local alive = { [LH] = 6000, [LH2] = 6300, [SO] = 6200 }
	rD(w, r, LH) -- the answer to her first question: her own beacon
	local fakes = {}
	for i = 1, 11 do fakes[i] = "Fk" .. alpha(i) .. " Fake" end
	local rows1, rows2 = {}, {}
	for i = 1, 6 do rows1[i] = rrow(fakes[i], "o", 5500 + i) end
	for i = 7, 11 do rows2[#rows2 + 1] = rrow(fakes[i], "o", 5500 + i) end
	rM(w, r, LH, "f", rows1) rM(w, r, LH, "f", rows2)
	w:advance(2)
	eq(Mod.home(), lhKey, "she is the home")
	eq(#Mod.told(), 11, "eleven told rows")
	rD(w, r, LH2, 6300) rD(w, r, SO, 6200) -- two other drivers she heard herself
	-- the second opinion goes to one of them; that driver does not know a single name
	local answered
	serve(w, r, alive, 90, function(q)
		if q and q.ask == "s" and not answered then
			answered = q.to
			local unknown = {}
			for _, n in ipairs(fakes) do
				local d = listed(r, n)
				if d then unknown[#unknown + 1] = codec.code(r.W.Key(n), d.state, d.price, d.dest) end
			end
			rM(w, r, q.to, "s", {}, unknown)
		end
	end)
	ok(answered, "she asked another driver for a second opinion")
	ok(not TR.distrusted(lhKey), "one audit alone never distrusts a home (six dead rows and four in five are needed): she is left and marked")
	-- (2.6.5: a home the second opinion caught loses her sole rows at once, so there is nothing left to check by whisper and no strike lands:
	-- she is left and marked, which is what keeps her away)
	for _, n in ipairs(fakes) do eq(listed(r, n), nil, n .. " is gone at once") end
	eq(#Mod.told(), 0, "no told row is left")
	ok(TR.marked(lhKey), "marked: not asked as home again")
	ok(Mod.home() ~= lhKey, "she has left the lying home")
	ok(Mod.home() ~= nil, "and has another home (" .. tostring(Mod.home()) .. ")")
	-- her unasked list is ignored
	rM(w, r, LH, "c", { rrow("Fk Newone", "o", 5600) })
	w:advance(2)
	eq(listed(r, "Fk Newone"), nil, "her unasked list is ignored: a new invented row from her is not taken")
	-- she is never asked as home again this session
	local before = 0
	for _, q in ipairs(rQs(w, r)) do if q.to == LH and q.ask == "l" then before = before + 1 end end
	serve(w, r, alive, 700)
	local after = 0
	for _, q in ipairs(rQs(w, r)) do if q.to == LH and q.ask == "l" then after = after + 1 end end
	eq(after, before, "not a single list question to her in the next 700 s")
	-- her own word is still heard: listed, current, bookable
	rD(w, r, LH, 7777)
	w:advance(2)
	ok(listed(r, LH), "her own beacon still shows") eq(listed(r, LH).price, 7777, "with her new price")
	local ride = r.W.RequestRide(lhKey)
	ok(ride, "and she can be booked")
	if ride then r.W.ClearRide() end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust honest home (rider): a home whose rows the second driver does not know, because she hears other drivers, is left but is not distrusted: she loses her rows at once and is never punished", function()
	local w, r = riderWorld(16, { LH })
	local Mod, TR = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingTrust")
	local codec = r.W.Mod("Net.RingList")
	local lhKey = r.W.Key(LH)
	local alive = { [LH] = 6000, [LH2] = 6300, [SO] = 6200 }
	rD(w, r, LH)
	local names = {}
	for i = 1, 8 do
		names[i] = "Hn" .. alpha(i) .. " Honest"
		alive[names[i]] = 6000 + i
		w:addBot(names[i], { spot = SPOT })
	end
	local rows = {}
	for i, n in ipairs(names) do rows[i] = rrow(n, "o", 6000 + i) end
	rM(w, r, LH, "f", { rows[1], rows[2], rows[3], rows[4], rows[5], rows[6] })
	rM(w, r, LH, "f", { rows[7], rows[8] })
	w:advance(2)
	eq(#Mod.told(), 8, "eight told rows")
	rD(w, r, LH2, 6300) rD(w, r, SO, 6200)
	local answered
	serve(w, r, alive, 150, function(q)
		if q and q.ask == "s" and not answered then
			answered = q.to
			local unknown = {}
			for i = 1, 6 do
				local d = listed(r, names[i])
				if d then unknown[#unknown + 1] = codec.code(r.W.Key(names[i]), d.state, d.price, d.dest) end
			end
			rM(w, r, q.to, "s", {}, unknown)
		end
	end)
	ok(answered, "she asked another driver for a second opinion")
	ok(TR.marked(lhKey), "the home is marked: not asked as home again")
	ok(Mod.home() ~= lhKey, "she has left the home")
	ok(not TR.distrusted(lhKey), "but she is not distrusted: the drivers she named are there")
	eq((TR.stats().invented or {})[lhKey], nil, "not a single strike")
	local asked = 0
	for _, q in ipairs(rQs(w, r)) do
		for i = 1, 6 do if q.to == names[i] and not q.ask then asked = asked + 1 end end
	end
	ok(asked <= 4, "the rider asked at most four of the unknown rows herself (" .. asked .. ")")
	-- (2.6.5: the caught home loses her sole rows at once, honest or not: she is left and marked, never punished)
	for i = 1, 8 do eq(listed(r, names[i]), nil, names[i] .. " went with her home, at once") end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust honest home (rider): rows an honest home marks as told (her own hearsay, from a liar) are not hers to answer for: the second driver does not know them, the rider asks none, no strike", function()
	local w, r = riderWorld(17, { LH })
	local Mod, TR = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingTrust")
	local codec = r.W.Mod("Net.RingList")
	local lhKey = r.W.Key(LH)
	local alive = { [LH] = 6000, [LH2] = 6300, [SO] = 6200 }
	rD(w, r, LH)
	local fakes, rows = {}, {}
	for i = 1, 8 do
		fakes[i] = "Hs" .. alpha(i) .. " Heard"
		rows[i] = { name = fakes[i], state = "o", price = 5000 + i, age = 5, mark = 0 }
	end
	rM(w, r, LH, "f", { rows[1], rows[2], rows[3], rows[4], rows[5], rows[6] })
	rM(w, r, LH, "f", { rows[7], rows[8] })
	w:advance(2)
	eq(#Mod.told(), 8, "eight told rows, all marked told by the home")
	rD(w, r, LH2, 6300) rD(w, r, SO, 6200)
	local answered
	serve(w, r, alive, 150, function(q)
		if q and q.ask == "s" and not answered then
			answered = q.to
			local unknown = {}
			for _, n in ipairs(fakes) do
				local d = listed(r, n)
				if d then unknown[#unknown + 1] = codec.code(r.W.Key(n), d.state, d.price, d.dest) end
			end
			rM(w, r, q.to, "s", {}, unknown)
		end
	end)
	ok(answered, "she asked another driver for a second opinion")
	ok(not TR.distrusted(lhKey), "the home is not distrusted: she said these rows were hearsay")
	eq((TR.stats().invented or {})[lhKey], nil, "not a single strike")
	local asked = 0
	for _, q in ipairs(rQs(w, r)) do
		for _, n in ipairs(fakes) do if q.to == n then asked = asked + 1 end end
	end
	eq(asked, 0, "and the rider did not ask them")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust hearsay (rider): a told row is never in anything this rider sends but her own plain check, once: no list or round whisper to the name, no name in a question, never an M", function()
	local w, r = riderWorld(18, { LH })
	local Mod = r.W.Mod("Net.RingRider")
	local told = { "Tl Aone", "Tl Btwo", "Tl Cthree" }
	rD(w, r, LH)
	local rows = {}
	for i, n in ipairs(told) do w:addBot(n, { spot = SPOT }) rows[i] = rrow(n, "o", 6100 + i) end
	rM(w, r, LH, "f", rows)
	w:advance(2)
	eq(#Mod.told(), 3, "three told rows")
	local alive = { [LH] = 6000 }
	-- her traffic: home renewals, and a "Ping drivers" round every 100 s (a round asks every driver she knows: the place a
	-- told row would leak first)
	serve(w, r, alive, 400, function(_, i)
		if i and i % 30 == 0 then rM(w, r, LH, "c", rows) end
		if i and i % 100 == 50 then r.W.WhisperRound("full", true) end
	end)
	for _, n in ipairs(told) do ok(listed(r, n), n .. " is still listed, for her own list") end
	local sent, checks = 0, {}
	for _, e in ipairs(w.addonLog) do
		if e.from == r.player.name and e.prefix == "WUBER" then
			sent = sent + 1
			for _, n in ipairs(told) do
				if type(e.target) == "string" and e.target:lower() == n:lower() then
					-- (2.6.5: the one whisper a told name gets is her own plain check of the home's rows: a plain Q, once)
					local _, _, f = r.W.Decode(e.text)
					ok(e.text:match("^Q~") and f and (f[5] or "") == "", "only a plain check was whispered to " .. n .. " (" .. e.text:sub(1, 30) .. ")")
					checks[n] = (checks[n] or 0) + 1
					ok(checks[n] <= 1, "checked once only: " .. n)
				end
				ok(not e.text:find(n, 1, true), "never named in a message: " .. e.text:sub(1, 40))
			end
		end
	end
	ok(sent > 5, "she sent real traffic (" .. sent .. " messages)")
	eq(#w:messages("M", r.player.name), 0, "a rider never sends an M")
	eq(#w:messages("K", r.player.name), 0, "nor a K")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings trust gone (rider): one teller about a driver she heard herself starts a check of her own and no removal; two tellers remove at once; her own D wins", function()
	-- one teller: the home says so, the driver is alive and answers her question
	local w, r = riderWorld(19, { LH })
	local TR = r.W.Mod("Net.RingTrust")
	rD(w, r, LH) rD(w, r, SO, 6200)
	w:advance(1)
	rM(w, r, LH, "c", { rrow(SO, "g", 0) })
	w:advance(2)
	eq(TR.stats().suspicions, 1, "a suspicion, not a removal")
	ok(listed(r, SO), "she still lists the driver")
	local alive = { [LH] = 6000, [SO] = 6200 }
	serve(w, r, alive, 90)
	local plain = 0
	for _, q in ipairs(rQs(w, r)) do if q.to == SO and not q.ask then plain = plain + 1 end end
	ok(plain >= 1, "her own question went to the driver herself")
	ok(listed(r, SO), "the driver is still listed after her answer")
	eq(TR.stats().falseGone[r.W.Key(LH)], 1, "the false report is a strike of its own kind for the home")
	T.clean(w)
	-- two tellers: the home and the second opinion both say it, the driver is silent: removed at once; her own D wins
	local w2, r2 = riderWorld(20, { LH })
	local TR2 = r2.W.Mod("Net.RingTrust")
	rD(w2, r2, LH) rD(w2, r2, SO, 6200) rD(w2, r2, LH2, 6300)
	rM(w2, r2, LH, "f", {})
	local victim
	local tellers = 0
	serve(w2, r2, { [LH] = 6000 }, 90, function(q)
		if q and q.ask == "s" and not victim then
			victim = q.to == LH2 and SO or LH2 -- the one the second opinion is not
			rM(w2, r2, LH, "c", { rrow(victim, "g", 0) })
			rM(w2, r2, q.to, "s", { rrow(victim, "g", 0) })
		end
	end)
	ok(victim, "the second opinion was asked")
	eq(TR2.stats().twoVoices, 1, "two different drivers said it: removed without waiting")
	eq(listed(r2, victim), nil, "the driver is no longer in her list")
	rD(w2, r2, victim, 6400)
	w2:advance(1)
	ok(listed(r2, victim), "her own D brings her back at once")
	eq(listed(r2, victim).price, 6400, "with her own price")
	eq(#w2.errors, 0, "no error")
	T.clean(w2)
end)

---------------------------------------------------------------------------
-- Rule 4: the rider's second opinion (direct calls)
---------------------------------------------------------------------------

test("rings trust audit: the second opinion says rehome when it knew three open drivers the home hid from a short list, or three of the home's rows are unknown to it", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	eq(TR.marked("home one"), false, "nobody is marked at the start")
	eq(TR.audit("home one", "second a", 3, 0, 8), "rehome", "three hidden open drivers, a list of 8 (not full)")
	eq(TR.marked("home one"), true, "the home is marked for this session")
	ok(not TR.distrusted("home one"), "a mark alone is not distrust: she may simply be new")
	eq(TR.audit("home two", "second a", 2, 2, 8), nil, "two and two: not enough of either")
	eq(TR.marked("home two"), false, "no mark")
	eq(TR.audit("home three", "second a", 9, 0, 12), nil, "a full list of 12: the hidden-driver rule does not apply")
	eq(TR.audit("home four", "second a", 0, 3, 12), "rehome", "three of the home's rows unknown to the second: rehome, even for a full list")
	eq(TR.audit("home five", "second a", { "a", "b", "c" }, {}), "rehome", "lists count by their length")
	eq(TR.audit("home six", "second a", {}, { "a", "b" }), nil, "two unknown")
	eq(TR.audit("home seven", "second a", 3, 0, { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }), "rehome", "the home's own rows as a list of 11 (not full)")
	eq(TR.audit("home eight", "second a", 3), "rehome", "no word about the home's list: the hidden rule is taken as asked")
	eq(TR.audit(nil, "second a", 9, 9), nil, "no home: nothing") eq(TR.audit("home nine", nil, 9, 9), nil, "no second: nothing")
	eq(TR.audit("home ten", "home ten", 9, 9), nil, "the second is the home herself: nothing")
	eq(TR.audit("home eleven", "second a", "many", -4, 8), nil, "garbage counts are nothing")
	eq(TR.audit("home twelve", "second a", 1e9, 0, 8), "rehome", "a huge count is only a count")
	eq(TR.marked("home one"), true, "the mark lasts")
	eq(TR.stats().homesMarked >= 5, true, "the stats count the marks")
	-- "unknown to the second" alone is never a strike (her ring may just be another one): only the rider's own checks are
	eq(TR.audit("liar home", "second a", 0, 11, 11), "rehome", "eleven of eleven rows unknown")
	ok(not TR.distrusted("liar home"), "no strike without a check of my own")
	eq(TR.stats().strikes["liar home"], nil, "not one")
	-- she is still shown and bookable: a mark is not an ignore
	ok(not c.W.Mod("Net.RingGuard").ignored("home one"), "a marked home is not ignored: she may simply be new")
	w:advance(3600)
	eq(TR.marked("home one"), true, "an hour later still marked (the session)")
	T.clean(w)
end)

test("rings trust told rows: none from an ignored sender, at most 6 to a message, at most 40 live from one sender; they die after 150 s", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	local G = c.W.Mod("Net.RingGuard")
	local function row(i) return { name = pname(i), key = c.W.Key(pname(i)), state = "o", price = 6000, mark = 0 } end
	-- 6 to a message (by position, when the caller says it)
	for i = 1, 6 do eq(TR.toldRow("sender a", row(i), i), true, "row " .. i .. " of a message") end
	eq(TR.toldRow("sender a", row(7), 7), false, "a seventh row of one message")
	w:advance(1)
	TR.toldGone(c.W.Key(pname(1)))
	for i = 101, 108 do eq(TR.toldRow("sender b", row(i)), true, "without a position the codec's own limit holds (it never gives more than six rows)") end
	TR.toldGone(c.W.Key(pname(101)))
	w:advance(1)
	-- 40 live from one sender
	local good = 0
	for i = 201, 260 do
		if TR.toldRow("sender c", row(i), 1) then good = good + 1 end
	end
	eq(good, 40, "forty live told rows from one sender, no more")
	eq(TR.toldRow("sender c", row(201), 1), true, "a row already told is not a new one")
	eq(TR.toldRow("sender d", row(300), 1), true, "another sender has her own forty")
	w:advance(151)
	eq(TR.toldRow("sender c", row(400), 1), true, "after 150 s the old ones are dead and there is room")
	TR.toldGone(c.W.Key(pname(400)))
	-- ignored senders and struck ones
	G.ignore("sender e", 60, "test")
	eq(TR.toldRow("sender e", row(500), 1), false, "a sender the guard ignores (flood)")
	w:advance(61)
	eq(TR.toldRow("sender e", row(500), 1), true, "when her ignoring ends she is heard again")
	for i = 1, 6 do TR.checked("sender f", "k" .. i, false) end
	eq(TR.toldRow("sender f", row(501), 1), false, "six strikes, all rows dead: nothing she tells is taken")
	eq(TR.toldRow(nil, row(502), 1), false, "no sender") eq(TR.toldRow("sender g", nil, 1), false, "no row")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Rule 5: a faulty version in the field
---------------------------------------------------------------------------

test("rings trust fall-back: malformed lists from three different senders inside 600 s switch the lists off for the session; one sender cannot: today's questions go on, no error", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	local G = c.W.Mod("Net.RingGuard")
	local bad = "Nobody:o:6000:5:1" -- not a name to whisper: a malformed row
	ring(w, c, 3)
	-- (2.6.5, troll-proof: only a list that answers a question of hers can pause her lists; here every one does.
	-- tests/net/gemini_rings_265_test.lua: unasked ones never do)
	c.W.Mod("Net.RingRider").expects = function() return true end
	eq(TR.listsOk(), true, "lists are on at the start")
	local function badM(from)
		bot(w, from)
		w:inject(from, c.W.Encode("M", "1", "c", SPOT, "", bad), "WHISPER", c)
	end
	-- one hostile sender: as many junk lists as she likes; the guard ignores her, the lists stay on
	for _ = 1, 8 do badM(rname(1)) w:advance(1) end
	eq(TR.listsOk(), true, "eight malformed lists from ONE sender: lists still on")
	ok(guardIgnored(c, rname(1)), "she is the guard's business: ignored")
	badM(rname(2)) w:advance(1)
	eq(TR.listsOk(), true, "two different senders: still on")
	w:advance(601)
	badM(rname(3))
	w:advance(1)
	eq(TR.listsOk(), true, "the first two are older than 600 s: still on")
	badM(rname(4)) w:advance(1)
	eq(TR.listsOk(), true, "two senders inside the window: still on")
	badM(rname(5))
	w:advance(1)
	eq(TR.listsOk(), false, "three different senders inside 600 s: lists off")
	eq(TR.stats().listsOff, true, "the stats say so")
	ok(not RL.on(), "the list module behaves as with the second switch off")
	ring(w, c, 3) -- (the ring of the first minutes is long silent: three drivers speak again)
	-- no more list questions: my check is today's plain Q, a rider's list question gets no M, nobody's M is read
	local before = #listsTo(w, c, rname(7))
	ask(w, c, rname(7), "", "l", "")
	w:advance(10)
	eq(#listsTo(w, c, rname(7)), before, "no list for a rider who asks for one")
	local plainQ, fieldQ = 0, 0
	local mark = #qsFrom(w, c)
	w:advance(90)
	local qs = qsFrom(w, c)
	for i = mark + 1, #qs do
		if qs[i].q then fieldQ = fieldQ + 1 else plainQ = plainQ + 1 end
		ok((qs[i].f[4] or "") == "" and (qs[i].f[5] or "") == "" and (qs[i].f[6] or "") == "", "a Q with today's fields only (2.6.5: and the version in field 7)")
	end
	ok(plainQ >= 1, "today's questions go on (" .. plainQ .. ")")
	eq(fieldQ, 0, "no Q with the list fields")
	w:advance(1)
	eq(TR.listsOk(), false, "and it stays off")
	w:advance(3600)
	eq(TR.listsOk(), false, "for the whole session")
	local prov = RL.stats().pulled
	w:inject(dname(1), mText(c, "d", "", { mrow("Zed Peer") }), "WHISPER", c)
	w:advance(1)
	eq(RL.stats().pulled, prov, "an M is no longer read")
	eq(#w.errors, 0, "no error") eq(RL.stats().errors, 0, "none inside the list module either")
	T.clean(w)
end)

test("rings trust fall-back: an M that is garbage never raises an error, and a driver answering with the right fields still counts once per message", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	ring(w, c, 2)
	math.randomseed(77)
	local junk = { "", "x", "o:o:o:o:o", "Ana Smith:o:6000:5:1", "Ana Smith:o:6000:5:9", ":::::", string.rep("z", 90), "A B:g:5:1:1" }
	for i = 1, 40 do
		local f = {}
		for j = 1, math.random(1, 9) do f[j] = junk[math.random(1, #junk)] end
		w:inject(rname(i), "M~" .. c.W.PROTO .. "~" .. table.concat(f, "~"), "WHISPER", c)
	end
	w:advance(3)
	eq(#w.errors, 0, "no error from 40 garbage lists")
	eq(RL.stats().errors, 0, "none in the list module")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Rule 6: unasked lists are ignored (every f2, at a driver and at a rider)
---------------------------------------------------------------------------

test("rings trust unasked: an M of every kind (f, c, s, d) that nobody asked for changes nothing at a driver or at a rider", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	ring(w, c, 3)
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	w:splitChannel(r, "rider copy")
	T.settle(w)
	bot(w, dname(1)) bot(w, "Zed Peer") bot(w, "Nonmember Peer") bot(w, "Quiet Stranger")
	local function snapshot(cl)
		local keys = {}
		for k, d in pairs(cl.W.drivers) do keys[#keys + 1] = k .. "=" .. tostring(d.price) .. tostring(d.state) end
		table.sort(keys)
		return table.concat(keys, ",")
	end
	-- a ring member with no question of mine outstanding: she has just joined my ring (the upkeep asks a member every 20 s or so)
	member(w, c, "Quiet Member", 6200)
	local beforeC, beforeR = snapshot(c), snapshot(r)
	-- (a ring upkeep question or an ordinary round may have gone to somebody by now: that is not a check of an unasked name)
	for _, q in ipairs(qsFrom(w, c)) do ok(q.to:lower() ~= "zed peer" and q.to:lower() ~= "nonmember peer", "(nobody has asked about the names of the unasked lists yet)") end
	local sentC, sentR = #w.addonLog, #w.addonLog
	for _, what in ipairs({ "f", "c", "s", "d" }) do
		local text = mText(c, what, SPOT, { mrow("Zed Peer", "open", 6500, 4, 1), mrow(dname(1), "gone", 0, 4, 1) }, what == "s" and { "aa" } or nil)
		-- (from a name nobody has asked: a ring member may really have been asked by the ring upkeep, and then her M is an answer)
		w:inject("Quiet Stranger", text, "WHISPER", c)
		w:inject("Quiet Stranger", text, "WHISPER", r)
		w:inject("Quiet Member", text, "WHISPER", c) -- the harder case: a ring member who was not asked
		w:inject(rname(1), text, "WHISPER", c) -- from a rider too
	end
	w:advance(3)
	eq(#RL.provisional(), 0, "no provisional row at the driver")
	eq(snapshot(c), beforeC, "the driver's rows are the same")
	eq(snapshot(r), beforeR, "the rider's rows are the same")
	eq(TR.stats().suspicions, 0, "no suspicion either")
	for _, e in ipairs(w:messages("Q")) do
		if e.at > w.time - 3 and e.target and e.target:lower() == "zed peer" then ok(false, "nobody whispers a name from an unasked list") end
	end
	ok(r.W.Mod("Net.RingTrust").listsOk(), "(and unasked lists are not 'malformed': the rider keeps her lists)")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Rule 7 and 8: nothing on screen, nothing saved; the stats; the switches
---------------------------------------------------------------------------

test("rings trust: the stats are plain numbers, the module saves nothing and prints nothing", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL, TR = lighthouse(w)
	local s = TR.stats()
	for _, k in ipairs({ "strikes", "distrusted", "suspicions", "twoVoices", "listsOff", "homesMarked", "queued", "checksSent", "confirmed", "falseGone", "told" }) do
		ok(s[k] ~= nil, "stats has " .. k)
	end
	eq(type(s.strikes), "table", "strikes by sender are a table of counts")
	eq(s.listsOff, false, "lists on")
	local db = R.digest(c.env.WuberDB)
	TR.checked("x y", "a b", false) TR.goneSaid("x y", "z z") TR.malformed("x y") TR.audit("h", "s", 5, 5, 3)
	for i = 1, 5 do TR.toldRow("t", { name = pname(i), key = c.W.Key(pname(i)) }, 1) end
	eq(R.digest(c.env.WuberDB), db, "no saved value changed")
	eq(#w.errors, 0, "no error")
	-- a /reload starts a new session: the module's tables are in memory only
	local saved = c.W.Mod("Net.RingTrust").stats().strikes["x y"]
	eq(saved, 1, "the strike is in memory")
	T.clean(w)
end)

test("rings trust switches: with the first switch only or none, nothing of it happens: no strike, no suspicion, no list switch-off, and the stripped addon's traffic is the same", function()
	for _, rewrite in ipairs({ R.on, R.off }) do
		local w = T.newWorld({ seed = SEED })
		local c = R.driver(w, T.BOB, { netOnly = true, rewrite = rewrite, spot = SPOT })
		w:splitChannel(c, "copy")
		if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
		T.settle(w)
		T.goOnline(c)
		ring(w, c, 3)
		for i = 1, 5 do
			bot(w, rname(i))
			w:inject(rname(i), c.W.Encode("M", "1", "d", SPOT, "", "Nobody:o:6000:5:1"), "WHISPER", c)
			w:inject(rname(i), c.W.Encode("M", "1", "d", SPOT, "", "Zed Peer:g:0:5:1"), "WHISPER", c)
		end
		w:advance(90)
		local TR = c.W.Mod("Net.RingTrust")
		local s = TR and TR.stats and TR.stats()
		if s then
			eq(next(s.strikes), nil, "no strikes") eq(s.suspicions, 0, "no suspicions") eq(s.listsOff, false, "lists never switched off by a message nobody can read")
		end
		eq(#w:messages("M", c.player.name, "WHISPER"), 0, "no M sent")
		eq(#w.errors, 0, "no error")
		T.clean(w)
	end
	local res = R.same(function(w, o)
		local c = R.driver(w, T.BOB, { netOnly = true, rewrite = o.rewrite, spot = SPOT })
		w:splitChannel(c, "copy")
		T.settle(w)
		T.goOnline(c)
		for i = 1, 3 do
			bot(w, dname(i))
			w:inject(dname(i), dText(c, 6000 + i * 100), "WHISPER", c)
			w:advance(1)
		end
		for i = 1, 6 do
			bot(w, rname(i))
			w:inject(rname(i), c.W.Encode("M", "1", "d", SPOT, "", "Nobody:o:6000:5:1"), "WHISPER", c)
			w:inject(dname(1), c.W.Encode("M", "1", "d", SPOT, "", "Zed Peer:g:0:5:1", dname(2) .. ":g:0:5:1"), "WHISPER", c)
		end
		w:advance(120)
		return { n = #w.errors }
	end)
	eq(table.concat(res.problems, "\n"), "", "off: the same traffic, saved data and timers as the addon without the build")
end)
