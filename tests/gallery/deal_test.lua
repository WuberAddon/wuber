-- tools/layout-check.lua --deal N: a run cut into N processes takes every shot the whole run takes, once, and finds the same. A share that
-- is missing, answered twice, or was dealt another list is no answer at all.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local root = T.dir .. "/.."
local LUA = arg and arg[-1] or "lua5.1"
local function q(s) return '"' .. s .. '"' end
local function lines(path)
	local f = assert(io.open(path, "rb"))
	local text = f:read("*a")
	f:close()
	return text
end

test("layout deal: every declared screen is in exactly one share, whatever the number of shares", function()
	local keep = { H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD }
	local untag
	local good, why = pcall(function()
		local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
		local tag = E.tag
		E.tag = function(...) untag = tag(...) return untag end
		local Run = assert(loadfile(root .. "/tests/layout/run.lua"))(H, E, root)
		local size, all = {}, 0
		for _, s in ipairs(Run.Declared.shots()) do size[s.decl.id] = (size[s.decl.id] or 0) + #s.views all = all + #s.views end
		ok(all > 1000, "control: there are many: " .. all)
		for n = 1, 9 do
			local shares, seen, sum, least, most = Run.deal(n), {}, 0, math.huge, 0
			eq(#shares, n, "as many shares as asked")
			for k, mine in ipairs(shares) do
				local load = k == 1 and Run.TOUR_COST or 0
				for id in pairs(mine) do
					ok(size[id], id .. " is a declared screen")
					ok(not seen[id], id .. " is in one share only")
					seen[id], sum, load = true, sum + size[id], load + size[id]
				end
				least, most = math.min(least, load), math.max(most, load)
			end
			eq(sum, all, n .. " shares together: every shot")
			if n == 4 then ok(most - least <= all / 20, "and four are about even: " .. least .. " to " .. most) end
		end
	end)
	if type(untag) == "function" then untag() end
	H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD = keep[1], keep[2], keep[3]
	if not good then error(why, 0) end
end)

test("layout deal: shares that are not the whole run are no answer", function()
	local new = dofile(root .. "/tests/layout/deal.lua")
	-- three declared shots, two shares: the first has the tour
	local function judge(change)
		local J = new(2)
		J.expect("run")
		local said = { { "1/2", 1, 2, 3, 1, "here" }, { "2/2", 2, 2, 3, 2, "-" } }
		local took = { "a.x/folded", "b.x/folded", "b.y/folded" }
		if change then change(said, took, J) end
		for _, s in ipairs(said) do J.says("run", unpack(s)) end
		for _, s in ipairs(took) do J.took("run", s) end
		return (J.problems())[1]
	end
	eq(judge(), nil, "control: a whole run")
	local function bad(want, change)
		local why = judge(change)
		ok(why and why:find(want, 1, true), want .. ": " .. tostring(why))
	end
	bad("1 of its 2 shares answered", function(said, took) said[2] = nil took[3], took[2] = nil, nil end)
	bad("0 of its 2 shares answered", function(said, took) said[1], said[2] = nil, nil took[3], took[2], took[1] = nil, nil, nil end)
	bad("answered twice", function(said) said[3] = said[2] end)
	bad("share 2/2 answered as 1/2", function(said) said[2][2] = 1 end)
	bad("different lists", function(said) said[2][4] = 4 end)
	bad("taken by two shares", function(_, took) took[3] = took[1] end)
	bad("took 2 of the 3", function(_, took) took[3] = nil end)
	bad("the tour ran in 0 shares", function(said) said[1][6] = "-" end)
	bad("the tour ran in 2 shares", function(said) said[2][6] = "here" end)
	bad("the tour ran in 0 shares", function(said) said[1][6] = "none" end)
	eq(judge(function(said) said[1][6], said[2][6] = "none", "none" end), nil, "only declared screens were asked for: no tour")
end)

test("layout deal: half of the shares, the other half on another runner: each half proves its own and writes down what it took", function()
	local new = dofile(root .. "/tests/layout/deal.lua")
	local function half(a, b, said, took)
		local J = new(4, a, b)
		J.expect("run")
		for _, s in ipairs(said) do J.says("run", unpack(s)) end
		for _, s in ipairs(took) do J.took("run", s) end
		return (J.problems())[1], J.record()
	end
	local one = { { "1/4", 1, 4, 3, 0, "here" }, { "2/4", 2, 4, 3, 1, "-" } }
	local two = { { "3/4", 3, 4, 3, 1, "-" }, { "4/4", 4, 4, 3, 1, "-" } }
	local why, record = half(1, 2, one, { "a" })
	eq(why, nil, "the first half")
	eq(table.concat(record, "|"), "SHARE\trun\t1\t4\t3\t0\there|SHARE\trun\t2\t4\t3\t1\t-|TRIED\trun\ta", "what tools/ci-layout-join.py reads")
	eq((half(3, 4, two, { "b", "c" })), nil, "the second half: the tour is the first one's")
	local function bad(want, ...)
		local w = half(...)
		ok(w and w:find(want, 1, true), want .. ": " .. tostring(w))
	end
	bad("1 of its 2 shares answered", 3, 4, { two[1] }, { "b" })
	bad("took 1 of the 3", 3, 4, two, { "b" })
	bad("not for here", 1, 2, { one[1], two[1] }, { "b" })
	bad("the tour ran in 0 shares", 1, 2, { { "1/4", 1, 4, 3, 0, "-" }, one[2] }, { "a" })
	bad("the tour ran in 1 shares", 3, 4, { { "3/4", 3, 4, 3, 1, "here" }, two[2] }, { "b", "c" })
end)

test("layout deal: the same shots and the same problems, whole or in three processes or in two halves", function()
	local out = {}
	for _, how in ipairs({ "", " --deal 3 --jobs 3", " --deal 4 --shares 1-2 --jobs 2", " --deal 4 --shares 3-4 --jobs 2" }) do
		local list = root .. "/tests/out/deal-test" .. (how == "" and "-whole" or "-dealt") .. ".txt"
		local cmd = q(LUA) .. " " .. q(root .. "/tools/layout-check.lua") .. " --config 1920x1080@1 --all --known --words --screen plates.,bird.,overpay.,news_line."
			.. how .. " --shots " .. q(list) .. " 2>&1"
		if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end
		local p = assert(io.popen(cmd))
		local text = p:read("*a")
		p:close()
		local found = {}
		for l in text:gmatch("[^\r\n]+") do if l:find(" | ", 1, true) or l:find("^WORDS ") or l:find("^GAUNTLET") then found[#found + 1] = l end end
		table.sort(found)
		out[#out + 1] = { text = text, shots = lines(list), found = table.concat(found, "\n") }
		os.remove(list)
	end
	local whole, dealt = out[1], out[2]
	local halves = {}
	for l in (out[3].shots .. out[4].shots):gmatch("[^\n]+") do halves[#halves + 1] = l end
	table.sort(halves)
	eq(table.concat(halves, "\n") .. "\n", whole.shots, "the two halves together: the same shots, each once")
	local _, n = whole.shots:gsub("\n", "")
	ok(n >= 8, "control: some shots: " .. n)
	eq(dealt.shots, whole.shots, "the same shots, each once")
	eq(dealt.found, whole.found, "the same problems, exceptions and words")
	ok(dealt.text:find(("dealt: 1 runs onto 3 shares, %d declared shots taken, each once"):format(n), 1, true), "and it says so:\n" .. dealt.text:sub(-600))
	ok(whole.text:find("GAUNTLET layout result=pass", 1, true), "control: the whole run is clean:\n" .. whole.text:sub(-600))
end)
