-- tools/reach-tests.lua: the OLDER tests a change can break, found by the functions it touched (Lua 5.1).
-- tools/tests-for.lua picks the tests written for a changed FILE; the light gate then missed older tests that reach a changed
-- FUNCTION through another one (17 Dec 2026: 6 of 17 pull requests passed the light gate and failed the hosted suite). Rules:
--   calls  the functions whose lines changed (a changed local or file table counts for every function of that file that uses it),
--          plus the functions anywhere in the same addon that call them: a test file that names one of them is picked, the names
--          fewest test files use first, until --budget seconds of recorded test time are spent
--   words  the words players read in the changed lines, and in the functions those lines are in ("Click here to start taking riders"): a
--          test file that has such words was written against that screen, also when it names no function of it and only clicks (30 Dec 2026:
--          a change of the big button's plan broke tests/v300/card_opens_test.lua, which reaches it by a mouse click alone). Rarest words
--          first, the words of the changed lines before the others, with a budget of their own (--budget again)
--   saved  an added line writes a saved key (db.<key> = ...) nothing wrote before: the tests of tests/upgrade/ run (a new saved
--          key must survive an old player's saved table, and a session value must not look like a setting)
--   lab    a changed lab/ file counts like a function of that name: the test files that name the file are picked too
--
--   lua5.1 tools/reach-tests.lua --diff=<git diff -U0 of Wuber/ and lab/> --tree=<list of the repository's files>
--                                [--budget=<s>] [--have=<part,part>] [--times=tests/fixtures/test-times.txt] [--why]   (from the repository root)
--   --have: parts already picked (not printed, no budget spent on them)   --why: also what the budget left out
-- Prints one line a test part, best first: "reach: <part><tab><reason>"; then "reached: ..." with the counts. It reads files
-- only and runs nothing. tools/quick-check.sh calls it for --no-map (the light gate of tools/pr-checks.sh).
local opt = {}
for _, a in ipairs(arg or {}) do
	local k, v = a:match("^%-%-(%a+)=?(.*)$")
	if k then opt[k] = v end
end
assert(opt.diff and opt.tree, "reach-tests: --diff= and --tree= are needed")
local BUDGET = tonumber(opt.budget) or 120
local UNKNOWN = 2     -- s: a test with no recorded time
local WIDE = 40       -- a name more test files use than this says nothing about the change
local CALLERS = 12    -- a function more functions call than this is a helper: its callers are not followed

local function slurp(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return (s:gsub("\r\n", "\n"))
end
local tree = {}
for p in (slurp(opt.tree) or ""):gmatch("[^\n]+") do tree[#tree + 1] = p end

-- the test parts tests/run.lua loads: the ones it names, and every *_test.lua of a folder it finds by itself
local runText = slurp("tests/run.lua") or ""
local notAuto = {}
for w in (runText:match("NOT_AUTO = (%b{})") or ""):gmatch("([%w_]+) = true") do notAuto[w] = true end
-- (named "drive/button_test", or "/lab_photo.lua" where run.lua loads one file by its path; tests/rec it walks itself)
notAuto.rec = nil
local named = {}
for w in runText:gmatch('"([%w_/%.]+)"') do named[(w:gsub("^/", ""):gsub("%.lua$", ""))] = true end
local tests = {}
for _, p in ipairs(tree) do
	local part = p:match("^tests/([%w_/]+)%.lua$")
	local feature, name = p:match("^Wuber/Features/([%w_]+)/tests/([%w_]+_test)%.lua$") -- (a feature's own tests: docs/FEATURES.md)
	if feature then
		tests[#tests + 1] = { part = "features/" .. feature .. "/" .. name, text = slurp(p) or "" }
	elseif part then
		local folder = part:match("^([%w_]+)/[%w_]+_test$")
		if (folder and not notAuto[folder]) or named[part] and part ~= "run" and part ~= "harness" and not part:find("^lib/") then
			tests[#tests + 1] = { part = part, text = slurp(p) or "" }
		end
	end
end

-- the diff: the new side's changed line numbers and the added lines of each file, and every removed line
local touched, added, removed, file = {}, {}, {}, nil
for line in (slurp(opt.diff) or ""):gmatch("[^\n]+") do
	if line:match("^%+%+%+ ") then
		file = line:match("^%+%+%+ b/(.*)$") -- (nil for a deleted file)
		if file then touched[file], added[file] = touched[file] or {}, added[file] or {} end
	elseif file and line:match("^@@") then
		local at, n = line:match("%+(%d+),?(%d*)")
		at, n = tonumber(at), tonumber(n ~= "" and n or 1)
		if n == 0 then touched[file][at] = true end -- (lines only removed: the line before them)
		for i = at, at + n - 1 do touched[file][i] = true end
	elseif file and line:sub(1, 1) == "+" then added[file][#added[file] + 1] = line:sub(2)
	elseif line:sub(1, 1) == "-" and line:sub(1, 4) ~= "--- " then removed[#removed + 1] = line:sub(2) end
end

-- the words players read in a piece of code: a literal inside W.L["..."] or W.Lf("..."), or any literal with two words in it. What stands
-- before the first %s or %d of a line with a name in it is enough; shorter than six letters says nothing
local function wordsIn(text, found)
	local function add(s, word)
		s = s:match("^(.-)%s*%%") or s
		if #s >= 6 and (word or s:find("%a+ +%a")) and not s:find("\\", 1, true) then found[s] = true end
	end
	for s in text:gmatch('W%.Lf?[%[%(]"([^"]*)"') do add(s, true) end
	for s in text:gmatch('"([^"]*)"') do add(s) end
	return found
end

-- a file's top-level blocks: { name, public, from, to, words }: functions and file-level tables and values
local function blocksOf(text)
	local blocks, cur, n = {}, nil, 0
	for line in (text .. "\n"):gmatch("(.-)\n") do
		n = n + 1
		if not cur then
			local pub = line:match("^function [%w_.]*[.:]([%w_]+)%s*%(") or line:match("^[%a_][%w_.]*%.([%w_]+)%s*=")
			local loc = line:match("^local function ([%w_]+)") or line:match("^local ([%w_]+)") or line:match("^function ([%w_]+)%s*%(")
			if pub or loc then
				cur = { name = pub or loc, public = pub ~= nil, from = n, body = {} }
				local fn = line:match("^local function ") or line:match("^function ") or line:match("=%s*function%s*%(")
				local opens = (fn and not line:match("%f[%w_]end%s*%)?%s*$")) or line:match("{%s*$") or line:match("{%s*%-%-")
				cur.one = not opens
			end
		end
		if cur then
			cur.body[#cur.body + 1] = (line:gsub("%-%-.*$", ""))
			if cur.one or (n > cur.from and line:match("^[e}]") and (line:match("^end") or line:match("^}"))) then
				cur.to, cur.words = n, {}
				for w in table.concat(cur.body, "\n"):gmatch("[%a_][%w_]*") do cur.words[w] = true end
				cur.said = wordsIn(table.concat(cur.body, "\n"), {})
				cur.body = nil
				blocks[#blocks + 1], cur = cur, nil
			end
		end
	end
	return blocks
end

local reason = {} -- name -> { level, text }
local function reach(name, level, text)
	if #name >= 4 and not reason[name] then reason[name] = { level = level, text = text } return true end
end
local said = {} -- words -> { level, text }
local function uncommented(l) return (l:gsub("%-%-.*$", "")) end
for f, ls in pairs(added) do
	if f:match("^Wuber/") and not f:match("^Wuber/Locales/") then
		for _, l in ipairs(ls) do for s in pairs(wordsIn(uncommented(l), {})) do said[s] = { level = 1, text = f:match("[^/]+$") } end end
	end
end
for _, l in ipairs(removed) do for s in pairs(wordsIn(uncommented(l), {})) do said[s] = said[s] or { level = 1, text = "a line that went" } end end
local code, blocks = {}, {} -- every Lua file of the addon and the Lab
for _, p in ipairs(tree) do
	if (p:match("^Wuber/.*%.lua$") and not p:match("^Wuber/Locales/") and not p:match("^Wuber/Features/[^/]+/tests/")) or p:match("^lab/.*%.lua$") then
		code[p] = slurp(p) or ""
		blocks[p] = blocksOf(code[p])
	end
end
for f, lines in pairs(touched) do
	local hit, queue = {}, {}
	for _, b in ipairs(blocks[f] or {}) do
		for i = b.from, b.to do
			if lines[i] then
				hit[b] = true
				queue[#queue + 1] = b
				if f:match("^Wuber/") then for s in pairs(b.said) do said[s] = said[s] or { level = 4, text = f:match("[^/]+$") .. ": " .. b.name } end end
				break
			end
		end
	end
	local at = 1
	while queue[at] do -- a changed local: every block of the file that uses it
		local b = queue[at]
		at = at + 1
		if b.public then reach(b.name, 1, f:match("[^/]+$") .. ": " .. b.name)
		else
			for _, o in ipairs(blocks[f]) do
				if not hit[o] and o.words[b.name] then hit[o] = true queue[#queue + 1] = o end
			end
		end
	end
end
do -- the callers of the touched public functions, one step out
	local first = {}
	for name, r in pairs(reason) do first[name] = r end
	for name, r in pairs(first) do
		local callers = {}
		for p, bs in pairs(blocks) do
			if code[p]:find("[.:]" .. name .. "%f[^%w_]") then
				for _, b in ipairs(bs) do if b.public and b.words[name] and b.name ~= name then callers[#callers + 1] = b.name end end
			end
		end
		if #callers <= CALLERS then for _, c in ipairs(callers) do reach(c, 2, c .. " calls " .. r.text) end end
	end
end

for f in pairs(touched) do -- lab: a changed Lab file's own name
	local base = f:match("^lab/.*/([^/]+)%.lua$")
	if base then reason[base] = { level = 1, text = f:match("[^/]+$") } end
end

local times = {}
for line in (slurp(opt.times or "tests/fixtures/test-times.txt") or ""):gmatch("[^\n]+") do
	local t, n = line:match("^([%d%.]+)\t(.*)$")
	if t then times[n] = tonumber(t) end
end
local function cost(t)
	local s, n = 0, 0
	for q, name in t.text:gmatch("%f[%w_]test%(%s*([\"'])(.-)%1") do s, n = s + (times[name] or UNKNOWN), n + 1 end
	return n > 0 and s or UNKNOWN
end

local use = {} -- name -> how many test files use it
for _, t in ipairs(tests) do
	t.names = {}
	for w in t.text:gmatch("[.:/\"']([%a_][%w_]*)") do
		if reason[w] and not t.names[w] then t.names[w] = true use[w] = (use[w] or 0) + 1 end
	end
end
local picked, out, have = {}, {}, {}
for p in (opt.have or ""):gmatch("[^,]+") do have[p] = true end
for _, t in ipairs(tests) do if have[t.part] then picked[t] = true end end
local function pick(t, why)
	if not picked[t] then picked[t] = true out[#out + 1] = t.part .. "\t" .. why return true end
end

-- saved: a db key written by an added line and written nowhere else
local newKeys = {}
for f, ls in pairs(added) do
	if f:match("^Wuber/") then
		for _, l in ipairs(ls) do
			l = l:gsub("%-%-.*$", "")
			local left = l:match("^(.-[^=~<>])=[^=]")
			for path in (left or ""):gmatch("db%.([%w_.]+)") do newKeys[path:match("[%w_]+$")] = f end
		end
	end
end
for key, f in pairs(newKeys) do
	local all, new = 0, 0
	for p, text in pairs(code) do
		if p:match("^Wuber/") then for _ in text:gmatch("db[%w_.]*%." .. key .. "%f[^%w_]") do all = all + 1 end end
	end
	for p, ls in pairs(added) do
		if p:match("^Wuber/") then for _, l in ipairs(ls) do for _ in l:gmatch("db[%w_.]*%." .. key .. "%f[^%w_]") do new = new + 1 end end end
	end
	local before = false -- (a line the change rewrote wrote or read it already)
	for _, l in ipairs(removed) do before = before or l:find("db[%w_.]*%." .. key .. "%f[^%w_]") ~= nil end
	if all <= new and not before then
		for _, t in ipairs(tests) do if t.part:match("^upgrade/") then pick(t, "saved: new saved key " .. key .. " (" .. f:match("[^/]+$") .. ")") end end
	end
end
-- words, then calls: the rarest first, each rule with the whole budget
for _, t in ipairs(tests) do
	t.said = {}
	for s in pairs(said) do if t.text:find(s, 1, true) then t.said[s] = true use[s] = (use[s] or 0) + 1 end end
end
local spent, left = 0, 0
for _, rule in ipairs({ { "words", "said", said }, { "calls", "names", reason } }) do
	local cand, used = {}, 0
	for _, t in ipairs(tests) do
		if not picked[t] then
			local best, why
			local much = 0 -- (words: a file that has several of them says more than one that has the rarest alone)
			for w in pairs(t[rule[2]]) do
				local score = use[w] * rule[3][w].level
				if use[w] <= WIDE then much = much + 1 / score end
				if use[w] <= WIDE and (not best or score < best or (score == best and w < why)) then best, why = score, w end
			end
			if best and rule[1] == "words" then best = 1 / much end
			if best then
				local s = cost(t)
				cand[#cand + 1] = { t = t, s = s, score = best * math.max(s, 1), why = why } -- (what it says about the change, per second)
			end
		end
	end
	table.sort(cand, function(a, b) if a.score ~= b.score then return a.score < b.score end return a.t.part < b.t.part end)
	for _, c in ipairs(cand) do
		local s = c.s
		if used + s <= BUDGET then
			used = used + s
			pick(c.t, ("%s: %s (%s; %d test files use it, %.1f s)"):format(rule[1], c.why, rule[3][c.why].text, use[c.why], s))
		elseif rule[1] == "calls" or not next(c.t.names) then
			left = left + 1
			if opt.why then print("left out: " .. c.t.part .. "\t" .. c.why .. " score " .. c.score .. (" %.1f s"):format(s)) end
		end
	end
	spent = spent + used
end
for _, l in ipairs(out) do print("reach: " .. l) end
print(("reached: %d test files (about %d s of recorded test time for the words and calls rules), %d left out by the budget of %d s each"):format(#out, math.ceil(spent), left, BUDGET))
