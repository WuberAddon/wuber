-- 3.0.0, Core.Log: the one log behind "Bug report". What it keeps and for how long: through a /reload, a login, an update and a damaged saved
-- file; never more than its room; a repeat is a count; and nothing in it that a player wrote. Loaded by tests/run.lua with its helper table T.
-- (Which word is reached by which test: log_words_test.lua. What the report says: bugtext_test.lua, log_faults_test.lua.)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA = "Ana Smith", "Bea Jones"

local function start(name, opts)
	local w = T.newWorld()
	local c = T.rider(w, name or ANA, opts)
	T.settle(w)
	return w, c, c.W, c.W.Mod("Core.Log")
end
-- the rows of one event, the newest first
local function rows(c, ev, char)
	local out = {}
	for _, r in ipairs(c.W.Mod("Core.Log").rows()) do if r.ev == ev and (not char or r.char == char) then out[#out + 1] = r end end
	return out
end
-- how many bytes the saved file has of a value (every text and number once, as the game writes it)
local function bytes(v)
	if type(v) ~= "table" then return #tostring(v) + 4 end
	local n = 4
	for k, x in pairs(v) do n = n + #tostring(k) + 6 + bytes(x) end
	return n
end

test("log: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Core.Log", "tests/v3_shell/log_test.lua", {
		["W.Log"] = "function", ["W.LogState"] = "function", ["W.LogPlace"] = "function", ["W.LogRefused"] = "function",
	})
	ok(W, "loaded")
	T.clean(w)
end)

test("log: a row has its time, what, why, who and a value; the same again is a count; an answer is written when it changes", function()
	local w, c, W, Mod = start()
	local t = Mod.stamp()
	W.Log("test.one", "because", BEA, 12345)
	w:advance(7)
	W.Log("test.one", "because", BEA, 12345)
	W.Log("test.one", "because", BEA, 12345)
	local r = rows(c, "test.one")
	eq(#r, 1, "one row") eq(r[1].n, 3, "three times") eq(r[1].span, 7, "over seven seconds") eq(r[1].at, t)
	eq(r[1].why, "because") eq(r[1].who, W.Key(BEA)) eq(r[1].val, 12345)
	W.Log("test.one", "because", BEA, 5)
	eq(#rows(c, "test.one"), 2, "another value is another row")
	w:advance(700)
	W.Log("test.one", "because", BEA, 5)
	eq(#rows(c, "test.one"), 3, "after ten minutes it is a new row")
	-- a state: asked at every look, written at every change
	for _ = 1, 50 do W.LogState("test.state", "shut") end
	eq(rows(c, "test.state")[1].n, 1)
	W.LogState("test.state", "open")
	W.LogState("test.state", "shut")
	eq(#rows(c, "test.state"), 2, "shut (twice) and open")
	W.LogState("test.state", false)
	W.LogState("test.state", "shut")
	local shut
	for _, x in ipairs(rows(c, "test.state")) do if x.why == "shut" then shut = x end end
	eq(shut.n, 3, "forgotten and then the same: said once more")
	-- odd values never break it
	for _, v in ipairs({ 0 / 0, 1 / 0, -1 / 0, {}, true, false, function() end, "a\tb\nc", string.rep("x", 5000) }) do W.Log("test.odd", "why", nil, v) end
	W.Log(nil, nil, nil, nil) W.Log({}, {}, {}, {})
	for _, row in ipairs(Mod.rows()) do
		ok(type(row.at) == "number" and type(row.ev) == "string" and #row.ev <= 90 and #row.why <= 90 and #tostring(row.val) <= 90, "a plain row: " .. row.ev)
		ok(not (row.ev .. row.why .. row.who .. tostring(row.val)):find("%c"), "on one line")
	end
	T.clean(w)
end)

test("log: places are the English names of places Wuber knows; what a player typed is not kept", function()
	local w, _, W = start()
	eq(W.LogPlace("Orgrimmar"), "Orgrimmar") eq(W.LogPlace("orgrimmar"), "Orgrimmar")
	eq(W.LogPlace("behind the big tree near Bea"), "other-place")
	eq(W.LogPlace(""), nil) eq(W.LogPlace(nil), nil)
	T.clean(w)
end)

test("log: a flood of one kind is twelve rows a minute and one that counts the rest; the others keep their place", function()
	local w, c, W = start()
	W.Log("test.calm", "before")
	for i = 1, 500 do W.Log("test.flood", "same-why", "Player Number" .. i, i) end
	local r, n = rows(c, "test.flood"), 0
	eq(#r, 13, "rows")
	for _, x in ipairs(r) do n = n + x.n end
	eq(n, 500, "and every one is counted")
	eq(rows(c, "test.calm")[1].n, 1)
	w:advance(61)
	W.Log("test.flood", "same-why", BEA, 1)
	eq(rows(c, "test.flood")[1].who, W.Key(BEA), "a minute later they are written out again")
	T.clean(w)
end)

test("log: the ring never grows: 20,000 different rows fit the same room, the newest are there, the oldest are gone", function()
	local w, c, W, Mod = start()
	local most = 0
	for i = 1, 20000 do
		W.Log("ring.row" .. i % 97, "why-" .. i % 13, "Player Number" .. i % 300, i)
		if i % 500 == 0 then
			w:advance(5)
			most = math.max(most, bytes(W.db.log))
		end
	end
	local all = Mod.rows()
	ok(most < Mod.OWN + 16 * 1024, "saved at most " .. most .. " bytes")
	ok(#all >= 1000 and #all < 4000, "rows kept: " .. #all)
	eq(all[1].val, 20000, "the newest")
	for _, r in ipairs(all) do ok(r.val == "" or type(r.val) ~= "number" or not r.ev:find("^ring") or r.val > 15000, "an old one is still there: " .. tostring(r.val)) end
	local mine = W.db.log.chars[W.myKey]
	eq(#mine.live % 7, 0) ok(#mine.live <= Mod.LIVE * 7, "the open list has at most " .. Mod.LIVE .. " rows")
	T.clean(w)
end)

test("log: a row costs next to nothing: no new table, no words made", function()
	local w, _, W = start()
	for i = 1, 200 do W.Log("cost.warm", "up", "Player Number" .. i % 20, i) end
	collectgarbage("collect") collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 5000 do W.Log("cost.row", "same", "Player Number1", 7) end
	local each = (collectgarbage("count") - before) * 1024 / 5000
	collectgarbage("restart")
	ok(each < 200, "bytes of rubbish for one that is only counted: " .. each)
	T.clean(w)
end)

test("log: it is there after a /reload and after a login, with the start between; the report shows both sides", function()
	local w, c, W = start()
	W.Log("test.before", "the-reload", BEA, 1)
	local c2 = w:reload(c)
	w:advance(3)
	eq(#rows(c2, "test.before"), 1, "from before the /reload")
	eq(rows(c2, "test.before")[1].who, c2.W.Key(BEA))
	ok(rows(c2, "game.start")[1].why == "reload", "and the /reload is a row: " .. rows(c2, "game.start")[1].why)
	c2.W.Log("test.after", "the-reload")
	local saved = w:logout(c2)
	w:advance(3600)
	local c3 = T.rider(w, ANA, { saved = saved })
	T.settle(w)
	eq(#rows(c3, "test.before"), 1) eq(#rows(c3, "test.after"), 1)
	eq(rows(c3, "game.start")[1].why, "login")
	local text = c3.W.UI.Bug.Report()
	local a, b, d = text:find("test.after the-reload", 1, true), text:find("game.start reload", 1, true), text:find("test.before the-reload player1", 1, true)
	ok(a and b and d and a < b and b < d, "the newest first:\n" .. text)
	T.clean(w)
end)

-- (what the game's saved file keeps: a hole of `nil` or a function is not written, a table is a new one)
local function disk(v)
	if type(v) ~= "table" then return (type(v) == "string" or type(v) == "number" or type(v) == "boolean") and v or nil end
	local out = {}
	for k, x in pairs(v) do out[k] = disk(x) end
	return out
end

test("log: two characters of one account have their own rows in one saved log, and the report has both", function()
	local w, c, W = start(ANA)
	W.Log("test.mine", "of-ana", "Cal Brown")
	local saved = disk(w:logout(c))
	w:advance(5)
	local b = T.rider(w, BEA, { saved = saved })
	T.settle(w)
	b.W.Log("test.mine", "of-bea", "Cal Brown")
	eq(#rows(b, "test.mine"), 2)
	eq(rows(b, "test.mine", b.W.Key(BEA))[1].why, "of-bea") eq(rows(b, "test.mine", b.W.Key(ANA))[1].why, "of-ana")
	local text = b.W.UI.Bug.Report()
	ok(text:find("\n-- my other character my2 --\n", 1, true), "said whose they are:\n" .. text)
	ok(text:match("test.mine of%-bea (%w+)") and text:match("test.mine of%-bea (%w+)") == text:match("test.mine of%-ana (%w+)"), "the same player, the same label")
	T.clean(w)
end)

test("log: many characters share one room: the oldest rows of them all go first", function()
	local chars, t = {}, 1766000000
	for i = 1, 12 do
		local old = {}
		for j = 1, 6 do old[j] = "@" .. (t + i * 100000 + j * 10) .. "\n" .. string.rep("1\told.row\tchar" .. i .. "\t\t" .. string.rep("x", 60) .. "\n", 30):sub(1, -2) end
		chars["alt number" .. i] = { v = 1, at = t + i * 100000, n = 0, live = {}, old = old }
	end
	local w, c, W, Mod = start(ANA, { saved = { Wuber = { log = { v = 1, chars = chars } } } })
	local others = 0
	for key, p in pairs(W.db.log.chars) do if key ~= W.myKey then for _, s in ipairs(p.old) do others = others + #s end end end
	ok(others > 0 and others <= Mod.OTHERS, "the others together: " .. others)
	ok(W.db.log.chars["alt number12"], "the last one played is there")
	eq(W.db.log.chars["alt number1"], nil, "the one of long ago is gone")
	T.clean(w)
end)

test("log: a damaged saved file is mended, whatever is in it, and the log goes on", function()
	local key = "ana smith"
	local good = { at = 5, n = 1, live = { 1766000000, "good.row", "why", "", "", 1, 0 }, old = { "@1766000000\n1\told.good\twhy\t\t3" } }
	local bad = {
		"text", 7, true, {}, { v = 1 }, { v = 9, chars = {} }, { v = 1, chars = "x", marks = 3 },
		{ v = 1, chars = { [key] = "x", [3] = 4, other = 5 }, marks = {} },
		{ v = 1, chars = { [key] = { n = 900, live = {}, old = {} } } },
		{ v = 1, chars = { [key] = { n = 3, live = { 1, 2, 3 }, old = { 1, {}, "", "junk", "@x\n1\ta\tb", "@5\nno tabs", "@5\n1\ta", string.rep("y", 40000) } } } },
		{ v = 1, chars = { [key] = { n = 1, live = { 0 / 0, "a", "b", "c", {}, 1, 1 }, old = "z" } } },
		{ v = 1, chars = { [key] = { n = 1.5, live = 4 } }, marks = { comm = "x", [4] = {}, invite = { at = "never" } } },
	}
	for i, log in ipairs(bad) do
		local w, c, W = start(ANA, { saved = { Wuber = { log = log } } })
		W.Log("test.on", "it-goes")
		eq(#rows(c, "test.on"), 1, "case " .. i)
		ok(W.UI.Bug.Report():find("test.on it-goes", 1, true), "case " .. i .. ": the report too")
		T.clean(w)
	end
	-- and what is whole beside a damaged list stays
	local w, c = start(ANA, { saved = { Wuber = { log = { v = 1, chars = { [key] = { n = 99, live = 3, at = {}, old = { "junk", good.old[1] } }, ["bea jones"] = good } } } } })
	eq(#rows(c, "old.good"), 2) eq(#rows(c, "good.row"), 1)
	T.clean(w)
end)

test("log: an update from 2.9.14: no log yet and refusals saved by it: the one that is kept is told as one from before, the ones Wuber forgets have a line, and the old small log of the finding is read", function()
	local build
	do local w, _, W = start() build = W.Build() T.clean(w) end
	local w, c, W = start(ANA, { saved = { Wuber = { v = 4, blockedBuild = { [build] = { comm = true, trade = true } },
		findLog = { { at = 1766000000, e = "heard", key = "dan miller", how = "channel" }, { at = 1766000100, e = "dropped", key = "dan miller", secs = 400 } } } } })
	ok(W.IsBlocked("trade") and not W.IsBlocked("comm"), "control: one old mark still counts, one does not")
	local gone = rows(c, "refused.cleared")
	eq(#gone, 1) eq(gone[1].why, "by-the-update-of-wuber") eq(gone[1].val, "comm")
	eq(#rows(c, "game.start"), 1, "the log begins with this login")
	local text = W.UI.Bug.Report()
	ok(text:match("Verdict:\n([^\n]+)"):find(W.Mod("UI.BugText").REFUSED.trade[1] .. " are switched off: the game refused one before this log began, or an older Wuber had saved it", 1, true), text)
	ok(text:find("driver.off not-heard-any-more driver1", 1, true) or text:find("driver.off not-heard-any-more player1", 1, true), "the older log's rows:\n" .. text)
	T.clean(w)
end)

test("log: a refusal that no longer counts (the game got an update) goes, with a line", function()
	local w, c, W = start(ANA, { saved = { Wuber = { log = { v = 1, chars = {}, marks = { invite = { at = 1766000000, func = "InviteUnit()", n = 2 } } } } } })
	eq(next(W.db.log.marks), nil)
	local r = rows(c, "refused.cleared")
	eq(#r, 1) eq(r[1].why, "new-game-update-or-login") eq(r[1].val, "invite")
	T.clean(w)
end)

test("log: with the saved table gone it stays quiet", function()
	local w, c = start()
	eq(#rows(c, "game.start"), 1, "control: the start itself is in")
	local db = c.W.db
	c.W.db = nil
	c.W.Log("test.none", "no-saved-table")
	eq(type(c.W.Mod("Core.Log").rows()), "table")
	c.W.db = db
	T.clean(w)
end)
