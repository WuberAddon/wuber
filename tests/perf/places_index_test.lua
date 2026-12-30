-- tests/perf/places_index_test.lua: a chat line's words are looked up among the place names, not each name held against each word.
-- DR.Mentions reads every public line that may ask for a summon. It walked the whole place list for every word of the line; now
-- the names are found by the word, or by the number of words and letters of a run of words (Drive.Places' scanList).
--   1. The answer is the same: 1,500 made-up lines against the plain rule, written out below as the walk had it.
--   2. The cost: instructions a line, each line new and its words known.
--   3. No table is made for a word that names nothing.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function client()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	return w, d
end

local OWN_WORD = {}
for w in ("stock stack stacks socks sticks shocks smocks stocky stockt blackmail blackman blackmage blackcap"):gmatch("%a+") do OWN_WORD[w] = true end

-- the walk: every name of every entry but skip, against every word and run of words
local function walk(W, words, skip)
	local DR, others = W.Drive, {}
	for _, entry in ipairs(DR.PLACES) do
		for i = 2, entry ~= skip and #entry or 0 do
			local n = entry[i]
			local _, spaces = n:gsub(" ", "")
			local nw, limit, spelt = spaces + 1, W.TyposAllowed(#n), n:gsub(" ", "")
			for at = 1, #words do
				local dist
				if at + nw - 1 <= #words then
					local run = table.concat(words, " ", at, at + nw - 1)
					if run == n then
						dist = 0
					elseif limit > 0 and #run >= 4 and not (nw == 1 and OWN_WORD[run]) then
						local far = DR.Distance(run, n, limit)
						if far <= limit then dist = far end
					end
				end
				if not dist and nw > 1 and limit > 0 and #words[at] >= 4 and not OWN_WORD[words[at]] then
					local far = DR.Distance(words[at], spelt, limit)
					if far <= limit then dist = far end
				end
				if dist then
					local taken = false
					for j, x in ipairs(others) do
						if x.at == at then
							taken = true
							if dist < x.dist or dist == 0 and x.dist == 0 and #n > #x.name then others[j] = { at = at, name = n, entry = entry, dist = dist } end
						end
					end
					if not taken then others[#others + 1] = { at = at, name = n, entry = entry, dist = dist } end
				end
			end
		end
	end
	return others
end

local seed = 4711
local function rnd(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
local PLAIN = { "summon", "to", "from", "the", "wtb", "wts", "lf", "need", "stack", "stocks", "gold", "please", "anyone", "tank", "healer", "for", "at",
	"5g", "black", "blackmail", "forest", "mount", "north", "camp", "bay", "running", "thunder", "western", "grove", "city", "stone", "valley" }

local function line(names)
	local words = {}
	for _ = 1, 2 + rnd(7) do
		if rnd(3) == 1 then
			local s = names[rnd(#names)]
			if rnd(2) == 1 then -- a typo
				local at, c = rnd(#s), string.char(96 + rnd(26))
				local kind = rnd(4)
				s = kind == 1 and s:sub(1, at - 1) .. s:sub(at + 1) or kind == 2 and s:sub(1, at) .. c .. s:sub(at + 1)
					or kind == 3 and s:sub(1, at - 1) .. c .. s:sub(at + 1) or (s:gsub(" ", ""))
			end
			for x in s:gmatch("%S+") do words[#words + 1] = x end
		else
			words[#words + 1] = PLAIN[rnd(#PLAIN)]
		end
	end
	return words
end

local function allNames(DR)
	local names = {}
	for _, entry in ipairs(DR.PLACES) do for i = 2, #entry do names[#names + 1] = entry[i] end end
	return names
end

local function show(list)
	local out = {}
	for _, m in ipairs(list) do out[#out + 1] = m.at .. "=" .. m.name .. "/" .. tostring(m.entry and m.entry[1]) .. "/" .. m.dist end
	return table.concat(out, ", ")
end

test("places index: a line names the same places, in the same order, as holding every name against every word", function()
	local w, d = client()
	local W = d.W
	local DR = W.Drive
	local names, found = allNames(DR), 0

	DR.Dest = function() return "Nowhere At All" end -- no name of the driver's own takes a place away here
	local nicks = {}
	for k, v in pairs(W.NICKS) do nicks[k] = v W.NICKS[k] = nil end
	for n = 1, 1500 do
		local words = line(names)
		local _, others = DR.Mentions(words)
		local want = walk(W, words, nil)
		found = found + #want
		if show(others) ~= show(want) then eq(show(others), show(want), "line " .. n .. ": " .. table.concat(words, " ")) end
	end
	for k, v in pairs(nicks) do W.NICKS[k] = v end
	ok(found > 2000, "places named in the made-up lines: " .. found)
	T.clean(w)
end)

local LINES = { "wtb summon to %s 5g pst", "anyone summon to %s please", "need a lock for summon at %s now", "lf warlock port me to %s from org",
	"selling summons all day cheap and fast whisper me", "can someone summon two of us to %s for the quest thanks" }

test("places index: a line about a summon is read in under 40,000 Lua instructions, and hardly any garbage", function()
	local w, d = client()
	local DR = d.W.Drive
	local towns = { "ratchet", "gadgetzan", "orgrimmar", "booty bay", "kargath", "everlook" }
	local lines = {}
	for i, l in ipairs(LINES) do
		for j, t in ipairs(towns) do
			local words = {}
			for x in (l:gsub("%%s", t) .. " " .. (i * 10 + j)):gmatch("%S+") do words[#words + 1] = x end
			lines[#lines + 1] = words
		end
	end
	for _, words in ipairs(lines) do DR.Mentions(words) end
	collectgarbage("collect")
	collectgarbage("stop")
	local ops, kb = 0, collectgarbage("count")
	debug.sethook(function() ops = ops + 100 end, "", 100)
	for _, words in ipairs(lines) do DR.Mentions(words) end
	debug.sethook()
	kb = collectgarbage("count") - kb
	collectgarbage("restart")
	print(("places index: %d instructions and %.2f KB a line"):format(ops / #lines, kb / #lines))
	ok(ops / #lines < 40000, "instructions a line: " .. ops / #lines)
	ok(kb / #lines < 6, "KB a line: " .. kb / #lines)
	T.clean(w)
end)
