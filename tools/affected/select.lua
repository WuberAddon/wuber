-- tools/affected/select.lua: which test files can a change have touched? Reads tests/fixtures/affected-map.txt.
--
--   lua5.1 tools/affected/select.lua [--map=<file>] [--root=<checkout>] [--out=<file>] [--why] [--explain=<part>,<part>]
--       prints "affected: all: <why>" or "affected: <n> of <m> test files", and with --out writes "all" or one part a line
--       (the names tests/run.lua --files= takes). --why adds a line for each cause. Exit 0; 2 = could not tell (run everything)
--   lua5.1 tools/affected/select.lua --times=<listing> --out=<file>   the recorded times (tests/fixtures/test-times.txt) of the tests
--       in a listing (WUBER_LIST_PARTS=1 tests/run.lua), for tests/run.lua --times=
--   lua5.1 tools/affected/select.lua --join N <folder>          makes the map from N records of tools/affected/record.lua
--
-- The rule: a test file is left out only when nothing it used on the day of the map differs today, in this checkout as it is
-- (committed or not; git is not asked). So a map that is some days old is still right: it only picks more. What makes a part run:
--   * it is new, or its own text changed, or it is a safety test (tests/safety-tests.txt), or it cannot be judged (it starts
--     another program, or a test in it failed while the map was made);
--   * a function of the addon or the Lab that ran in it changed (comments and spaces do not count);
--   * a name given a value while a file loads changed ("local GAP = 4", a new "function UI.X"), and a function that writes that name
--     ran in it, or the part or a helper of it writes the name;
--   * a statement that does something while a file loads changed (W.On(...), an if): every part that loaded the file;
--   * a file it read, or a helper it names, or a folder it listed changed;
--   * it measures memory, and anything at all changed in the addon (code that never runs takes room too; a test that measures only
--     time or steps depends on the functions that ran, like any other).
-- And everything runs when: there is no map, or it is damaged; the test machinery or Wuber.toc changed; a file a
-- test looked for is there now, or one it found is gone; or a file cannot be read or cut up. (A change to this tool, the workflows or the
-- safety list means everything too: pick.sh asks git, so that a mended tool needs no new map.)
local self = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/")
local toolDir = self:match("^(.*)/[^/]*$") or "."
local C = dofile(toolDir .. "/chunks.lua")
local M = {}
M.FORMAT = "affected-map 1"
M.MAP = "tests/fixtures/affected-map.txt"
M.SAFETY = "tests/safety-tests.txt"

local WINDOWS = package.config:sub(1, 1) == "\\"
local function slurp(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s and (s:gsub("\r\n", "\n"))
end
local function listDir(dir)
	local p = io.popen(WINDOWS and ('dir /b "' .. dir:gsub("/", "\\") .. '" 2>nul') or ('ls -1 "' .. dir .. '" 2>/dev/null'))
	local out = {}
	if p then
		for l in p:read("*a"):gmatch("[^\r\n]+") do out[#out + 1] = l end
		p:close()
	end
	table.sort(out)
	return out
end
local function keys(t) local k = {} for x in pairs(t) do k[#k + 1] = x end table.sort(k) return k end
local isAddon, partFile = C.isAddon, C.partFile
-- a folder's names, as H.listFiles gives them (tests/out is what runs leave behind)
local function listing(root, key)
	local dir, ext = key:match("^(.*)|(.*)$")
	local out = {}
	for _, n in ipairs(listDir(root .. "/" .. dir)) do
		if (ext == "" or n:lower():match("%." .. ext:lower() .. "$")) and not (dir == "tests" and n == "out") then out[#out + 1] = n end
	end
	return C.hash(table.concat(out, "\n"))
end
-- tests/run.lua names test files in long lists: a name put in or taken out changes no other test, so the names do not count
local function runnerText(text)
	local out = {}
	for _, w in ipairs(C.functions(text)[1].words) do
		if w ~= "," and not w:find('^"[%w_%-]+/[%w_/%-]+"$') then out[#out + 1] = w end
	end
	return table.concat(out, "\n")
end
local function hashOf(rel, text)
	if rel == "tests/run.lua" then
		local fns = C.functions(text)
		local h = { C.hash(runnerText(text)) }
		for i = 2, #fns do h[i] = fns[i].hash end
		return C.hash(table.concat(h, " "))
	end
	return C.hash(text)
end
-- the lines tests/fixtures/alpha-known.txt points at: the fake game looks each up in an addon file, and it must stand there once
local function knownLines(root)
	local out = {}
	for l in ((slurp(root .. "/tests/fixtures/alpha-known.txt") or "") .. "\n"):gmatch("([^\n]*)\n") do
		local rel, text = l:gsub("%s+$", ""):match("^([^#%s]%S*) | (.+)$")
		if rel then
			local n = 0
			for line in ((slurp(root .. "/" .. rel) or "") .. "\n"):gmatch("([^\n]*)\n") do if line:find(text, 1, true) then n = n + 1 end end
			out[#out + 1] = l .. " " .. n
		end
	end
	return C.hash(table.concat(out, "\n"))
end

---------------------------------------------------------------------------
-- Sets of parts, written short: numbers as gaps in base 36, "+n" for n more in a row, "!" for all but these
---------------------------------------------------------------------------
local DIG = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
	local s = ""
	repeat local d = n % 36 s = DIG:sub(d + 1, d + 1) .. s n = (n - d) / 36 until n == 0
	return s
end
local function packSet(set, n)
	local size = 0
	for _ in pairs(set) do size = size + 1 end
	local inverse = size * 2 > n
	local out, last, i = {}, 0, 1
	while i <= n do
		if (set[i] == true) ~= inverse then
			local j = i
			while j < n and (set[j + 1] == true) ~= inverse do j = j + 1 end
			out[#out + 1] = b36(i - last) .. (j > i and "+" .. b36(j - i) or "")
			last, i = j, j
		end
		i = i + 1
	end
	return (inverse and "!" or "=") .. table.concat(out, ",")
end
local function openSet(text, n)
	local inverse, set, last = text:sub(1, 1) == "!", {}, 0
	for item in text:sub(2):gmatch("[^,]+") do
		local gap, more = item:match("^(%w+)%+?(%w*)$")
		local a = last + tonumber(gap, 36)
		local b = a + (more ~= "" and tonumber(more, 36) or 0)
		for i = a, b do set[i] = true end
		last = b
	end
	if inverse then
		local other = {}
		for i = 1, n do if not set[i] then other[i] = true end end
		return other
	end
	return set
end

---------------------------------------------------------------------------
-- Helpers a test file names: "/lib/rings.lua", "eats/lib" ... and the helpers those name
---------------------------------------------------------------------------
local function namesIn(text) -- every string of the text that ends with the name of a Lua file, without the dots and slashes before it
	local out = {}
	for s in text:gmatch('["\']([^"\'\n]*)["\']') do
		if s:find("[%w_%-]%.lua$") then out[s:gsub("\\", "/"):gsub("^[%./]+", "")] = true end
	end
	return out
end
-- the helpers such a string can mean: those whose path ends with it (or it with theirs); when none does, all of that base name
local function meant(s, sameName)
	local out = {}
	for _, h in ipairs(sameName) do
		if ("/" .. h):sub(-#s - 1) == "/" .. s or ("/" .. s):sub(-#h - 1) == "/" .. h then out[#out + 1] = h end
	end
	return #out > 0 and out or sameName
end
local function closure(root, helperFiles)
	local byBase, textNames = {}, {}
	for _, rel in ipairs(helperFiles) do
		local b = rel:match("([^/]+)%.lua$")
		if b then byBase[b] = byBase[b] or {} table.insert(byBase[b], rel) end
	end
	local function namesOf(rel)
		if textNames[rel] == nil then textNames[rel] = namesIn(slurp(root .. "/" .. rel) or "") end
		return textNames[rel]
	end
	return function(rel)
		local got, queue = {}, { rel }
		while #queue > 0 do
			for b in pairs(namesOf(table.remove(queue))) do
				for _, h in ipairs(meant(b, byBase[b:match("([^/]+)%.lua$")] or {})) do
					if h ~= rel and not got[h] then got[h] = true queue[#queue + 1] = h end
				end
			end
		end
		return got
	end
end

---------------------------------------------------------------------------
-- --join: the records of all shards -> the map
---------------------------------------------------------------------------
-- the parts in an order that puts those that ran the same functions side by side: the sets are written as runs of numbers, so the map
-- is a quarter of its size in the order of the names. Only a sample of the functions is compared; the order changes nothing else
local function neighbours(parts)
	local names, members = keys(parts), {}
	for i, name in ipairs(names) do
		for file, hs in pairs(parts[name].ran) do
			for h in pairs(hs) do
				local k = file .. " " .. h
				members[k] = members[k] or {}
				table.insert(members[k], i)
			end
		end
	end
	local distinct = {}
	for _, m in pairs(members) do distinct[table.concat(m, ",")] = m end
	local all, of, size, step = keys(distinct), {}, {}, 1
	step = math.max(1, math.floor(#all / 300))
	for i = 1, #names do of[i], size[i] = {}, 0 end
	for k = 1, #all, step do
		for _, i in ipairs(distinct[all[k]]) do table.insert(of[i], distinct[all[k]]) size[i] = size[i] + 1 end
	end
	local out, left, cur = {}, {}, 1
	for i = 1, #names do left[i] = true end
	while cur do
		out[#out + 1], left[cur] = names[cur], nil
		local common = {}
		for _, m in ipairs(of[cur]) do for _, i in ipairs(m) do common[i] = (common[i] or 0) + 1 end end
		local best, far
		for i = 1, #names do
			if left[i] then
				local d = size[cur] + size[i] - 2 * (common[i] or 0)
				if not far or d < far then best, far = i, d end
			end
		end
		cur = best
	end
	return out
end
local function join(root, n, dir)
	local parts, helpers, machinery = {}, {}, {}
	local function add(into, name, tests, flags)
		local p = into[name]
		if not p then
			p = { ran = {}, read = {}, miss = {}, there = {}, list = {}, tests = 0 }
			into[name] = p
		end
		p.tests = p.tests + (tonumber(tests) or 0)
		for f in (flags or ""):gmatch(".") do p[f] = true end
		return p
	end
	for k = 1, n do
		local path = ("%s/record-%d-of-%d.txt"):format(dir, k, n)
		local text = slurp(path)
		if not text or not text:find("\nend\n$") then error("no whole record: " .. path) end
		local cur
		for line in text:gmatch("[^\n]+") do
			local kind, a, b, c = line:match("^(%a+)\t([^\t]*)\t?([^\t]*)\t?(.*)$")
			if kind == "machinery" then machinery[a] = true
			elseif kind == "part" then cur = add(parts, a, b, c)
			elseif kind == "helper" then cur = add(helpers, a, b, c)
			elseif kind == "ran" then
				local t = cur.ran[a] or {}
				cur.ran[a] = t
				for h in b:gmatch("%S+") do t[h] = true end
			elseif kind then cur[kind][a] = true end
		end
	end
	local helperNames = {}
	for h in pairs(helpers) do if not machinery[h] then helperNames[#helperNames + 1] = h end end
	table.sort(helperNames)
	local helpersOf = closure(root, helperNames)
	local names = neighbours(parts)
	local idx, sets, setOrder = {}, {}, {}
	for i, name in ipairs(names) do idx[name] = i end
	local function setId(set)
		local text = packSet(set, #names)
		if not sets[text] then setOrder[#setOrder + 1] = text sets[text] = b36(#setOrder) end
		return sets[text]
	end
	local missing, there, reads, lists, ran = {}, {}, {}, {}, {}
	local function into(t, key, i) t[key] = t[key] or {} t[key][i] = true end
	local body = {}
	for i, name in ipairs(names) do
		local p = parts[name]
		local all = { p }
		if name ~= "run" then
			for h in pairs(helpersOf(partFile(name))) do
				all[#all + 1] = helpers[h]
				into(reads, h, i)
			end
		end
		local flags = {}
		-- "m" in a record: memory, processor time or the debug hook. Only memory is moved by code that does not run, and only a file
		-- that says collectgarbage can have asked for it (the runner's and the fake game's own calls are not recorded)
		local memory = (slurp(root .. "/" .. partFile(name)) or ""):find("collectgarbage", 1, true)
		for h in pairs(name ~= "run" and helpersOf(partFile(name)) or {}) do
			memory = memory or (slurp(root .. "/" .. h) or ""):find("collectgarbage", 1, true)
		end
		for _, q in ipairs(all) do
			for k in pairs(q.read) do into(reads, k, i) end
			for k in pairs(q.miss) do missing[k] = true end
			for k in pairs(q.there) do there[k] = true end
			for k in pairs(q.list) do into(lists, k, i) end
			if q.s then flags.s = true end
			if q.m and memory then flags.m = true end
			if q == p and q.u then flags.u = true end
		end
		if p.tests == 0 and name ~= "run" then flags.u = true end -- no test of it ran: nothing is known about it
		for file, hs in pairs(p.ran) do
			ran[file] = ran[file] or {}
			for h in pairs(hs) do into(ran[file], h, i) end
		end
		body[#body + 1] = "P\t" .. name .. "\t" .. table.concat(keys(flags))
	end
	-- the recorded test times only decide which shard a test goes to (tests/lib/shard.lua)
	machinery["tests/fixtures/test-times.txt"] = nil
	-- the list of safety tests only judges the tests on it, and those run every time
	machinery[M.SAFETY] = nil
	-- the runner looks whether each test file it names is still there (tests/lib/retired.lua): that is no reading of what stands in it
	for name in pairs(parts) do if name ~= "run" then machinery[partFile(name)] = nil end end
	-- nor does it matter to another test which old test files a part of version 3 took away: decide sees that they are gone
	local function retired(rel) return rel:find("^tests/v3_[%w_]+/retired%.txt$") ~= nil end
	for _, t in ipairs({ machinery, missing }) do for rel in pairs(t) do if retired(rel) then t[rel] = nil end end end
	machinery["tests/run.lua"], machinery["tests/harness.lua"] = true, true
	for _, m in ipairs(keys(machinery)) do
		local text = slurp(root .. "/" .. m)
		body[#body + 1] = "M\t" .. m .. "\t" .. (text and hashOf(m, text) or "-")
		reads[m] = nil
	end
	body[#body + 1] = "K\t" .. knownLines(root)
	for _, k in ipairs(keys(missing)) do body[#body + 1] = "N\t" .. k end
	for _, k in ipairs(keys(there)) do body[#body + 1] = "T\t" .. k end
	for _, k in ipairs(keys(reads)) do
		local text = slurp(root .. "/" .. k)
		body[#body + 1] = "R\t" .. k .. "\t" .. (text and C.hash(text) or "-") .. "\t" .. setId(reads[k])
	end
	for _, k in ipairs(keys(lists)) do body[#body + 1] = "L\t" .. k .. "\t" .. listing(root, k) .. "\t" .. setId(lists[k]) end
	for _, file in ipairs(keys(ran)) do if not slurp(root .. "/" .. file) then ran[file] = nil end end -- (a file a test made up)
	for _, file in ipairs(keys(ran)) do
		local fns = C.functions(slurp(root .. "/" .. file))
		local out, known = {}, {}
		for i, f in ipairs(fns) do
			known[f.hash] = true
			local set = ran[file][f.hash]
			if i == 1 then body[#body + 1] = "F\t" .. file .. "\t" .. setId(set or {})
			else out[#out + 1] = f.hash .. (set and setId(set) or "") end
		end
		-- (a test that changed the file's text before loading it ran functions the file does not have; it is down as a reader of the file)
		for h, set in pairs(ran[file]) do
			for i in pairs(known[h] and {} or set) do
				if not (reads[file] and reads[file][i]) then error("the records are not of this checkout: " .. file .. " changed since") end
			end
		end
		body[#body + 1] = "f\t" .. table.concat(out, " ")
		out = {}
		for i, st in ipairs(C.statements(fns[1].words)) do
			local own = {}
			for j, nm in ipairs(st.names or {}) do own[j] = (st.field and (st.owners[j] or "") .. "." or "") .. nm end
			out[i] = st.hash .. (st.names and "=" .. table.concat(own, ",") or "")
		end
		body[#body + 1] = "s\t" .. table.concat(out, " ")
	end
	for i, text in ipairs(setOrder) do body[#body + 1] = "S\t" .. b36(i) .. "\t" .. text end
	local text = table.concat(body, "\n") .. "\n"
	return M.FORMAT .. "\t" .. C.hash(text) .. "\n" .. text, #names
end

---------------------------------------------------------------------------
-- Reading the map
---------------------------------------------------------------------------
function M.read(text, noSum)
	if not text then return nil, "there is no map" end
	local first, rest = text:match("^([^\n]*)\n(.*)$")
	local format, sum = (first or ""):match("^(.-)\t(%S+)$")
	if format ~= M.FORMAT then return nil, "the map has another format" end
	if not noSum and C.hash(rest) ~= sum then return nil, "the map is damaged (its check sum does not fit)" end
	local map = { parts = {}, flags = {}, index = {}, machinery = {}, miss = {}, there = {}, reads = {}, lists = {}, files = {}, sets = {} }
	local cur
	for line in rest:gmatch("[^\n]+") do
		local kind, a, b, c = line:match("^(%a)\t([^\t]*)\t?([^\t]*)\t?(.*)$")
		if kind == "P" then map.parts[#map.parts + 1] = a map.flags[a] = b map.index[a] = #map.parts
		elseif kind == "M" then map.machinery[#map.machinery + 1] = { a, b }
		elseif kind == "K" then map.known = a
		elseif kind == "N" then map.miss[#map.miss + 1] = a
		elseif kind == "T" then map.there[#map.there + 1] = a
		elseif kind == "R" then map.reads[#map.reads + 1] = { a, b, c }
		elseif kind == "L" then map.lists[#map.lists + 1] = { a, b, c }
		elseif kind == "F" then cur = { file = a, main = b, fns = {}, statements = {} } map.files[#map.files + 1] = cur
		elseif kind == "f" then for h, set in a:gmatch("(%S%S%S%S%S)(%w*)") do cur.fns[#cur.fns + 1] = { h, set } end
		elseif kind == "s" then
			for item in a:gmatch("%S+") do
				local h, nm = item:match("^(%S%S%S%S%S)=?(.*)$")
				local st = { hash = h }
				if item:sub(6, 6) == "=" then
					st.names, st.owners, st.field = {}, {}, false
					for one in nm:gmatch("[^,]+") do
						local own, last = one:match("^(.-)%.([^%.]+)$")
						if last then st.field = true st.owners[#st.names + 1] = own ~= "" and own or nil end
						st.names[#st.names + 1] = last or one
					end
				end
				cur.statements[#cur.statements + 1] = st
			end
		elseif kind == "S" then map.sets[a] = b end
	end
	if #map.parts == 0 or (#map.files == 0 and not noSum) then return nil, "the map is empty" end
	return map
end

-- the statements of two lists that are not in both, in order (longest common run of hashes)
local function changedStatements(old, new)
	local a, b = 1, 0
	while old[a] and new[a] and old[a].hash == new[a].hash do a = a + 1 end
	while #old - b >= a and #new - b >= a and old[#old - b].hash == new[#new - b].hash do b = b + 1 end
	local n, m = #old - b, #new - b
	local L = {}
	for i = n + 1, a, -1 do
		L[i] = {}
		for j = m + 1, a, -1 do
			if i > n or j > m then L[i][j] = 0
			elseif old[i].hash == new[j].hash then L[i][j] = L[i + 1][j + 1] + 1
			else L[i][j] = math.max(L[i + 1][j], L[i][j + 1]) end
		end
	end
	local out, isNew, i, j = {}, {}, a, a
	while i <= n or j <= m do
		if i <= n and j <= m and old[i].hash == new[j].hash then i, j = i + 1, j + 1
		elseif j > m or (i <= n and L[i + 1][j] >= L[i][j + 1]) then out[#out + 1] = old[i] i = i + 1
		else out[#out + 1] = new[j] isNew[j] = true j = j + 1 end
	end
	return out, isNew
end

-- the names a list of tokens writes (but[i] = true: not token i), in strings too; pairs(X), next(X) and X[...] count as "pairs X" (a name nobody writes can be met there).
-- ".X" for a field (t.X, t:X()), "X" for a name on its own, both for a word in a string: a file's own GAP is not another file's t.GAP
local function wordsOf(words, but)
	local has = {}
	for i, w in ipairs(words) do
		local c = w:sub(1, 1)
		if c == '"' or c == "'" or w:find("^%[=*%[") then for n in w:gmatch("[%a_][%w_]*") do has[n], has["." .. n] = true, true end
		elseif but and but[i] then -- the name a statement gives a value is no use of it
		elseif w:find("^<") and w:find("#%d+>$") then -- a function inside: the name it is given is not a use of the name
		else
			local dot = words[i - 1] == "." or words[i - 1] == ":"
			has[dot and "." .. w or w] = true
			if words[i + 1] == "[" and w:find("^[%a_]") then has["pairs " .. w] = true end
			if (w == "pairs" or w == "next") and words[i + 1] == "(" then
				local j, last = i + 2, nil
				while words[j] and (words[j] == "." or words[j]:find("^[%a_]")) do if words[j] ~= "." then last = words[j] end j = j + 1 end
				if last then has["pairs " .. last] = true end
			end
		end
	end
	return has
end

---------------------------------------------------------------------------
-- What must run
---------------------------------------------------------------------------
-- returns { all = "why" } or { parts = { name = why }, list = { names }, total = n, causes = { text } }
-- finer (tools/affected/replay.py only): judge by the finer rules even where everything would run
function M.decide(map, root, finer)
	local function everything(why) return { all = why } end
	for _, m in ipairs(map.machinery) do
		local text = slurp(root .. "/" .. m[1])
		if not finer and (text and hashOf(m[1], text) or "-") ~= m[2] then return everything("test machinery changed: " .. m[1]) end
	end
	if not finer and knownLines(root) ~= map.known then return everything("a line tests/fixtures/alpha-known.txt points at changed") end
	for _, rel in ipairs(map.miss) do if not finer and slurp(root .. "/" .. rel) then return everything("a file a test looked for in vain is there now: " .. rel) end end
	for _, rel in ipairs(map.there) do
		-- (a map made on Linux may name a folder too: there a folder opens like a file)
		if not finer and not slurp(root .. "/" .. rel) and #listDir(root .. "/" .. rel) == 0 then return everything("a file a test found is gone: " .. rel) end
	end

	local picked, causes = {}, {}
	local n = #map.parts
	local opened = {}
	local function set(id) opened[id] = opened[id] or openSet(map.sets[id], n) return opened[id] end
	local function pick(part, why) if not picked[part] then picked[part] = why end end
	local function cause(id, why)
		if not id or id == "" then return end
		local c = 0
		for i in pairs(set(id)) do pick(map.parts[i], why) c = c + 1 end
		if c > 0 then causes[#causes + 1] = ("%5d  %s"):format(c, why) end
	end

	-- the test files there are now: new ones, changed ones, the safety tests, the ones nobody can judge
	local textOf = {}
	local function partText(name) if textOf[name] == nil then textOf[name] = slurp(root .. "/" .. partFile(name)) or false end return textOf[name] end
	local present, runner = {}, slurp(root .. "/tests/run.lua") or ""
	for name in runner:gmatch('"([%w_%-][%w_%-/]*)"') do if name ~= "harness" and partText(name) then present[name] = true end end
	for name in runner:gmatch('"/([%w_%-/]+)%.lua"') do if not name:find("^lib/") and partText(name) then present[name] = true end end
	local notAuto = {}
	for name in (runner:match("NOT_AUTO = (%b{})") or ""):gmatch("([%w_]+) = true") do notAuto[name] = true end
	notAuto.rec = nil -- (tests/run.lua takes every tests/rec/*_test.lua as well)
	for _, folder in ipairs(listDir(root .. "/tests")) do
		if not folder:find("%.") and not notAuto[folder] then
			for _, f in ipairs(listDir(root .. "/tests/" .. folder)) do
				if f:find("_test%.lua$") then present[folder .. "/" .. f:gsub("%.lua$", "")] = true end
			end
		end
	end
	for _, folder in ipairs(listDir(root .. "/Wuber/Features")) do
		for _, f in ipairs(listDir(root .. "/Wuber/Features/" .. folder .. "/tests")) do
			if f:find("_test%.lua$") then present["features/" .. folder .. "/" .. f:gsub("%.lua$", "")] = true end
		end
	end
	present.run = true
	for name in pairs(present) do if not map.index[name] then pick(name, "a new test file") end end
	for _, name in ipairs(map.parts) do
		local fl = map.flags[name]
		if fl:find("u") then pick(name, "a test in it failed, or none ran, when the map was made")
		elseif fl:find("s") then pick(name, "it starts another program") end
	end
	local safety, bad = M.safetyLines(root)
	if #bad > 0 then return everything("a safety test is not there: " .. bad[1]) end
	if not safety or #safety == 0 then return everything("no safety test is named in " .. M.SAFETY) end
	for _, l in ipairs(safety) do
		for _, name in ipairs(l.parts) do
			if not present[name] then return everything("tests/run.lua does not load the safety test " .. name) end
			pick(name, "a safety test")
		end
	end

	-- files read as they are, and folders listed
	for _, r in ipairs(map.reads) do
		local text = slurp(root .. "/" .. r[1])
		if (text and C.hash(text) or "-") ~= r[2] then
			if not isAddon(r[1]) or not text then cause(r[3], r[1] .. " changed")
			else cause(r[3], r[1] .. " changed, and is read as text") end
		end
	end
	for _, l in ipairs(map.lists) do if listing(root, l[1]) ~= l[2] then cause(l[3], "files came or went: " .. l[1]) end end

	-- the addon's own code
	local anyChange = false
	local now, mainSet = {}, {}
	local names, queue = {}, {} -- names whose value may differ: { name, file (nil = every file), owner }
	local function changedName(name, file, owner)
		local k = name .. "\0" .. (file or "") .. "\0" .. (owner or "")
		if names[k] then return end
		names[k] = true
		queue[#queue + 1] = { name = name, file = file, owner = owner }
	end
	local function statementChanged(file, st)
		if not st.names then
			cause(mainSet[file], file .. ": something it does while loading changed")
		else
			for i, nm in ipairs(st.names) do changedName(nm, not st.field and file or nil, st.field and st.owners[i] or nil) end
		end
	end
	for _, f in ipairs(map.files) do
		mainSet[f.file] = f.main
		local text = slurp(root .. "/" .. f.file)
		local ok, fns = pcall(C.functions, text or "")
		if not ok then return everything("cannot cut up " .. f.file .. ": " .. tostring(fns)) end
		if text and not loadstring(text) then return everything(f.file .. " does not compile") end
		local entry = { file = f.file, fns = fns, setOf = {}, statements = C.statements(fns[1].words), isNew = {} }
		now[#now + 1] = entry
		local have = {}
		for i = 2, #fns do have[fns[i].hash] = true end
		for _, old in ipairs(f.fns) do
			entry.setOf[old[1]] = old[2]
			if not have[old[1]] then
				anyChange = true
				cause(old[2], f.file .. ": a function that ran changed or went")
			end
		end
		for i = 2, #fns do if entry.setOf[fns[i].hash] == nil then anyChange = true end end
		local diff, isNew = changedStatements(f.statements, entry.statements)
		entry.isNew = isNew
		if #diff > 0 then anyChange = true end
		for _, st in ipairs(diff) do statementChanged(f.file, st) end
	end
	-- where a changed name is written: functions that did not change themselves, statements that run at load, tests
	local head = 1
	while queue[head] do
		local q = queue[head]
		head = head + 1
		local walk = q.owner and "pairs " .. q.owner
		-- a field of a table is met as "t.X"; one of no named table, or of _G, also on its own (a global)
		local bare, dotted = q.file or not q.owner or q.owner == "_G", not q.file
		local function has(words) return (bare and words[q.name]) or (dotted and words["." .. q.name]) or (walk and words[walk]) end
		for _, e in ipairs(now) do
			if not q.file or q.file == e.file then
				if not e.has then
					e.has, e.stHas = {}, {}
					for i = 2, #e.fns do e.has[i] = wordsOf(e.fns[i].words) end
					for i, st in ipairs(e.statements) do e.stHas[i] = wordsOf(st.words, st.given) end
				end
				for i = 2, #e.fns do
					if has(e.has[i]) then cause(e.setOf[e.fns[i].hash], ("%s: runs code that writes %s, which changed"):format(e.file, q.name)) end
				end
				for i, st in ipairs(e.statements) do
					-- ("Mod.GAP = GAP" uses the file's own GAP and hands it on under the same name: Mod.GAP may differ too)
					if not e.isNew[i] and has(e.stHas[i]) then statementChanged(e.file, st) end
				end
			end
		end
		local word = "%f[%w_]" .. q.name .. "%f[^%w_]"
		local found = 0
		for _, name in ipairs(map.parts) do
			local text = not picked[name] and partText(name)
			if text and text:find(q.name, 1, true) and text:find(word) and (not q.file or text:find("upvalue", 1, true)) then
				pick(name, "it writes " .. q.name .. ", which changed")
				found = found + 1
			end
		end
		if found > 0 then causes[#causes + 1] = ("%5d  test files that write %s, which changed"):format(found, q.name) end
	end
	-- a helper that writes a changed name: every part that names the helper
	if #queue > 0 then
		for _, r in ipairs(map.reads) do
			if r[1]:find("^tests/.*%.lua$") and not map.index[C.partOf(r[1]) or ""] then
				local text = slurp(root .. "/" .. r[1])
				for _, q in ipairs(text and queue or {}) do
					if text:find(q.name, 1, true) and text:find("%f[%w_]" .. q.name .. "%f[^%w_]") and (not q.file or text:find("upvalue", 1, true)) then
						cause(r[3], ("%s writes %s, which changed"):format(r[1], q.name))
						break
					end
				end
			end
		end
	end
	if anyChange then
		for _, name in ipairs(map.parts) do if map.flags[name]:find("m") then pick(name, "it measures memory, and the addon changed") end end
	end
	local list, total = {}, 0
	for _, name in ipairs(keys(present)) do
		total = total + 1
		if picked[name] then list[#list + 1] = name end
	end
	return { parts = picked, list = list, total = total, causes = causes, present = present }
end

-- the safety tests, line by line: { pattern, least, parts }, and the lines that name nothing ("folder/* 0" may: a folder still to come)
function M.safetyLines(root)
	local text = slurp(root .. "/" .. M.SAFETY)
	if not text then return nil, {} end
	local out, bad = {}, {}
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		line = line:gsub("#.*$", ""):gsub("%s+$", ""):gsub("^%s+", "")
		if line ~= "" then
			local pat, least = line:match("^([%w_%-/]+%*?)%s+(%d+)$")
			local l = { pattern = pat, least = tonumber(least), parts = {} }
			local folder = pat and pat:match("^(.*)/%*$")
			if folder then
				for _, f in ipairs(listDir(root .. "/tests/" .. folder)) do
					if f:find("_test%.lua$") then l.parts[#l.parts + 1] = folder .. "/" .. f:gsub("%.lua$", "") end
				end
			elseif pat and slurp(root .. "/tests/" .. pat .. ".lua") then l.parts[1] = pat end
			if not pat or (#l.parts == 0 and not (folder and l.least == 0)) or (l.least == 0 and not folder) then bad[#bad + 1] = line
			else out[#out + 1] = l end
		end
	end
	return out, bad
end
M.hashOf, M.join, M.packSet, M.openSet, M.changedStatements = hashOf, join, packSet, openSet, changedStatements

---------------------------------------------------------------------------
-- Command line (a test loads this file with dofile: arg[0] is the runner's then)
---------------------------------------------------------------------------
if not (arg and tostring(arg[0]):gsub("\\", "/"):find("affected/select%.lua$")) then return M end
local opt, plain = {}, {}
do
	local i = 1
	while arg[i] do
		local k, v = arg[i]:match("^%-%-(%a+)=(.*)$")
		if k then opt[k] = v elseif arg[i] == "--join" then opt.join = arg[i + 1] i = i + 1
		elseif arg[i]:find("^%-%-") then opt[arg[i]:sub(3)] = true else plain[#plain + 1] = arg[i] end
		i = i + 1
	end
end
local root = opt.root or "."
if opt.join then
	local ok, text, n = pcall(join, root, tonumber(opt.join), plain[1] or "tests/out/affected")
	if not ok then print("affected: FAIL: " .. tostring(text)) os.exit(1) end
	local path = opt.map or (root .. "/" .. M.MAP)
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
	print(("affected: map of %d test files, %d KB: %s"):format(n, #text / 1024, path))
	os.exit(0)
end
if opt.times then
	local want, seen = {}, {}
	for line in (slurp(opt.times) or ""):gmatch("[^\n]+") do
		local name = line:match("^PART\t[^\t]*\t(.*)$")
		if name then
			seen[name] = (seen[name] or 0) + 1
			want[seen[name] > 1 and (name .. " #" .. seen[name]) or name] = true
		end
	end
	local f = assert(io.open(assert(opt.out, "--out="), "wb"))
	local n = 0
	for line in (slurp(root .. "/tests/fixtures/test-times.txt") or ""):gmatch("[^\n]+") do
		local id = line:match("^[%d%.]+\t(.+)$")
		if id and want[id] then f:write(line, "\n") n = n + 1 end
	end
	f:close()
	print(("affected: times of %d picked tests"):format(n))
	os.exit(next(want) and 0 or 1)
end
local map, why = M.read(slurp(opt.map or (root .. "/" .. M.MAP)), opt.nosum)
local ok, r = true, nil
if map then ok, r = pcall(M.decide, map, root, opt.finer) else r = { all = why } end
if not ok then print("affected: could not tell: " .. tostring(r)) os.exit(2) end
if opt.out then
	local f = assert(io.open(opt.out, "wb"))
	f:write(r.all and "all" or table.concat(r.list, "\n"), "\n")
	f:close()
end
if r.all then print("affected: all: " .. r.all) os.exit(0) end
for name in (opt.explain or ""):gmatch("[^,]+") do print(name .. ": " .. (r.parts[name] or (r.present[name] and "left out" or "no such test file"))) end
if opt.why then
	table.sort(r.causes, function(a, b) return a > b end)
	for _, c in ipairs(r.causes) do print(c) end
end
print(("affected: %d of %d test files"):format(#r.list, r.total))
