-- One public chat line and one whisper to a driver cost no more than they did on 2.6.5.
-- Flight places (more towns to try on every word) pushed the costliest chat line from 258,800 to 289,900 instructions and
-- the costliest whisper from 279,400 to 306,100 (the meter of tests/lib/runmeter.lua, the player paths of
-- tests/speed/runs.lua). The cost is the holding of each word of a line against every place name (Drive.Places' near,
-- nearWord and the scan of a line), each pair first counting both words' letters. The limits below are what 2.6.5
-- cost through the same meter and the same scene; the budget table (tests/speed/runs.lua) is not touched.
-- (Real time and garbage, 2.7.0 review: the instruction meter does not see work done inside string functions, so a way
-- of counting that builds new strings and patterns for each word and name looked cheap and made more garbage than the
-- plain count. The fourth test holds the garbage: hearing words makes no new strings or tables per name, and a burst
-- of lines makes less than the plain count did: 160 lines of new words, 284 KB before this change's letter pass
-- and its reuse of the tables a line is read with, 1,444 KB with the string-built pattern, 177 KB now; the guard run
-- (WUBER_SURFACE=1) wraps calls and makes about 370, so the limit sits between that and the pattern's.)
-- The second test holds the answer of nearWord to the plain rule: a word is near a name when the edit distance
-- between them is within the name's typo allowance. The third holds the edit distance itself (Core.Places'
-- EditDistance, which the cost went out of) to 2.6.5's answers for 20,000 made-up pairs.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local M = dofile(T.dir .. "/lib/runmeter.lua")(H)
local Scenes = dofile(T.dir .. "/speed/scenes.lua")

-- what the same two runs cost on the 2.6.5 addon (lua5.1 tools/script-runs.lua --addon <the v2.6.5 Wuber folder>)
local OLD_WHISPER, OLD_CHAT = 279400, 258800

local function name2(prefix, i) return prefix .. string.char(96 + (i % 26) + 1) .. string.char(96 + math.floor(i / 26) + 1) end

test("place words: the costliest chat line and the costliest whisper cost what they did on 2.6.5 or less", function()
	local w, c = Scenes.world(H, {})
	local W = c.W
	W.Driver.SetOnline(true)
	w:advance(3)
	W.UI.Toggle(true)
	W.UI.SelectTab("Drive")
	w:advance(3)
	local sess = M.open(c)
	for i = 1, 20 do w:botWhisper(name2("Rider", i), c, "summon pls") end
	local whisper = sess:worst()
	sess:reset()
	w:advance(2)
	sess:reset()
	for i = 1, 50 do w:chatFrom(name2("Seller", i), "WTS summon to Undercity " .. i .. "g pst", "CHANNEL", "Trade") end
	local chat = sess:worst()
	sess:close()
	eq(#w.errors, 0, "Lua errors while the lines played")
	ok(whisper and whisper.ops <= OLD_WHISPER, "one whisper to a driver: " .. tostring(whisper and whisper.ops) .. " instructions, 2.6.5: " .. OLD_WHISPER)
	ok(chat and chat.ops <= OLD_CHAT, "one public chat line: " .. tostring(chat and chat.ops) .. " instructions, 2.6.5: " .. OLD_CHAT)
	T.clean(w)
end)

-- a small fixed generator, so the words are the same on every machine
local seed = 20270
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648 return seed % n + 1 end
local LETTERS = "abcdefghijklmnopqrstuvwxyz'"

-- a name with 0 to 3 edits (letter changed, dropped, added, two swapped)
local function mutate(name)
	local s = name
	for _ = 1, rnd(4) - 1 do
		local at, kind = rnd(#s), rnd(4)
		if kind == 1 then
			local ch = rnd(#LETTERS)
			s = s:sub(1, at - 1) .. LETTERS:sub(ch, ch) .. s:sub(at + 1)
		elseif kind == 2 and #s > 1 then
			s = s:sub(1, at - 1) .. s:sub(at + 1)
		elseif kind == 3 then
			local ch = rnd(#LETTERS)
			s = s:sub(1, at) .. LETTERS:sub(ch, ch) .. s:sub(at + 1)
		elseif at < #s then
			s = s:sub(1, at - 1) .. s:sub(at + 1, at + 1) .. s:sub(at, at) .. s:sub(at + 2)
		end
	end
	return s
end

test("place words: a word is near the same one-word place names as the plain edit distance says, for 3,000 made-up words", function()
	local w, c = Scenes.world(H, {})
	local W = c.W
	local DR, Places = W.Drive, W.Mod("Drive.Places")
	ok(type(Places.NearWord) == "function", "Drive.Places holds NearWord")
	DR.Mentions({ "warmup" }) -- (the table of one-word names is built when the first line is read)
	-- the names every word is held against: the place table's one-word-capable names with a typo allowance
	local names = {}
	for _, entry in ipairs(DR.PLACES) do
		for i = 2, #entry do
			local n = entry[i]
			if type(n) == "string" and W.TyposAllowed(#n) > 0 then names[n] = true end
		end
	end
	local list = {}
	for n in pairs(names) do list[#list + 1] = n end
	table.sort(list)
	ok(#list > 150, "names to hold a word against: " .. #list)
	local nearCount, checked = 0, 0
	for k = 1, 3000 do
		local word
		if k % 3 == 0 then
			word = mutate(list[rnd(#list)]:gsub(" ", ""))
		elseif k % 3 == 1 then
			word = mutate(list[rnd(#list)])
		else
			local len = rnd(12) + 2
			local t = {}
			for i = 1, len do local ch = rnd(26) t[i] = LETTERS:sub(ch, ch) end
			word = table.concat(t)
		end
		if #word >= 4 then
			local expect = {}
			for _, n in ipairs(list) do
				local limit, spelt = W.TyposAllowed(#n), (n:gsub(" ", ""))
				if #word - #spelt <= limit and #spelt - #word <= limit then
					local d = DR.Distance(word, spelt, limit)
					if d <= limit then expect[n] = d end
				end
			end
			local got = Places.NearWord(word)
			local same = true
			for n, d in pairs(expect) do if got[n] ~= d then same = false end end
			for n, d in pairs(got) do if expect[n] ~= d then same = false end end
			if not same then
				ok(false, "word '" .. word .. "' is near other names than the plain rule says")
				break
			end
			checked = checked + 1
			if next(expect) then nearCount = nearCount + 1 end
		end
	end
	ok(checked > 2000, "words checked: " .. checked)
	ok(nearCount > 300, "words that are near at least one name: " .. nearCount)
	T.clean(w)
end)

-- the edit distance exactly as 2.6.5 wrote it (counting b's letters out of a's on every call)
local function oldDistance()
	local ROWS = { {}, {}, {} }
	local LET = {}
	for c = 0, 255 do LET[c] = 0 end
	local function farApart(a, b, limit)
		for j = 1, #b do local c = b:byte(j) LET[c] = LET[c] + 1 end
		local alone = 0
		for i = 1, #a do
			local c = a:byte(i)
			local n = LET[c]
			if n > 0 then LET[c] = n - 1 else alone = alone + 1 end
		end
		for j = 1, #b do LET[b:byte(j)] = 0 end
		return alone > limit
	end
	return function(a, b, limit)
		local la, lb = #a, #b
		if math.abs(la - lb) > limit then return limit + 1 end
		if farApart(a, b, limit) then return limit + 1 end
		local prev2, prev, cur = ROWS[3], ROWS[1], ROWS[2]
		for j = 0, lb do prev[j] = j end
		for i = 1, la do
			cur[0] = i
			local best = i
			local ca = a:byte(i)
			for j = 1, lb do
				local cb = b:byte(j)
				local cost = ca == cb and 0 or 1
				local v = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
				if i > 1 and j > 1 and ca == b:byte(j - 1) and a:byte(i - 1) == cb then
					v = math.min(v, prev2[j - 2] + 1)
				end
				cur[j] = v
				if v < best then best = v end
			end
			if best > limit then return limit + 1 end
			prev2, prev, cur = prev, cur, prev2
		end
		return prev[lb]
	end
end

test("place words: the edit distance answers as it did on 2.6.5 for 20,000 pairs, repeated letters, odd bytes and long names included", function()
	local w, c = Scenes.world(H, {})
	local W = c.W
	local old = oldDistance()
	local alphabets = { "ab", "abc'", "abcdefg", LETTERS, "ab\195\169\200", "abc d", "aab 1", "ab\0c", "a]^-%b" }
	local checked, far = 0, 0
	for k = 1, 20000 do
		local al = alphabets[k % #alphabets + 1]
		local function word(maxLen)
			local len = rnd(maxLen + 1) - 1
			local t = {}
			for i = 1, len do local ch = rnd(#al) t[i] = al:sub(ch, ch) end
			return table.concat(t)
		end
		local a, b
		if k % 7 == 0 then
			b = word(60) -- (a name longer than the kept ones)
			a = mutate(b)
		elseif k % 5 == 0 then
			local list = W.PLACES
			local entry = list[rnd(#list)]
			b = entry[rnd(#entry)] or entry.name
			a = mutate(b)
		else
			a, b = word(14), word(14)
		end
		local limit = rnd(3) - 1
		local want, got = old(a, b, limit), W.EditDistance(a, b, limit)
		if want ~= got then
			ok(false, ("EditDistance(%q, %q, %d) is %s, 2.6.5 said %s"):format(a, b, limit, tostring(got), tostring(want)))
			break
		end
		checked = checked + 1
		if want > limit then far = far + 1 end
	end
	ok(checked == 20000, "pairs checked: " .. checked)
	ok(far > 3000 and far < 19000, "pairs over the limit (both answers were tried): " .. far)
	T.clean(w)
end)

-- a word of a chat line against a place name, over and over: no new string, table or pattern is made for a pair
test("place words: holding words against place names makes no garbage per pair, and a burst of chat lines little", function()
	local w, c = Scenes.world(H, {})
	local W = c.W
	local DR = W.Drive
	local words = { "summon", "undercity", "orgrimmar", "stormwind", "ironforge", "thunder", "bluf", "darnassis", "tarren", "mill", "booty", "gadgetzan", "selling", "portal", "cheap", "thanks" }
	local names = { "undercity", "orgrimmar", "stormwind", "ironforge", "thunderbluff", "darnassus", "gadgetzan", "ratchet", "everlook", "southshore" }
	for _, n in ipairs(names) do W.EditDistance("warmup", n, 1) end -- (a name's letters are counted the first time it is used)
	collectgarbage("collect") collectgarbage("stop")
	local g0 = collectgarbage("count")
	local calls = 0
	for _ = 1, 40 do
		for _, wd in ipairs(words) do
			for _, n in ipairs(names) do W.EditDistance(wd, n, W.TyposAllowed(#n)) calls = calls + 1 end
		end
	end
	local pairsKB = collectgarbage("count") - g0
	collectgarbage("restart")
	ok(calls == 6400, "pairs held: " .. calls)
	ok(pairsKB < 2, ("the edit distance of %d pairs made %.1f KB of garbage"):format(calls, pairsKB))
	-- 200 chat lines of words the place list has never seen, each line read once (its words first seen)
	local lines = {}
	local seed = 31337
	local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648 return seed % n + 1 end
	for i = 1, 200 do
		local t = {}
		for k = 1, 8 do
			local len, s = rnd(6) + 3, {}
			for j = 1, len do s[j] = string.char(96 + rnd(26)) end
			t[k] = table.concat(s)
		end
		lines[i] = t
	end
	DR.Mentions({ "warmup" })
	for i = 1, 40 do DR.Mentions(lines[i]) end -- (the names' letters and the tables the reading keeps are made)
	collectgarbage("collect") collectgarbage("stop")
	g0 = collectgarbage("count")
	for i = 41, 200 do DR.Mentions(lines[i]) end
	local burstKB = collectgarbage("count") - g0
	collectgarbage("restart")
	ok(burstKB < 700, ("160 chat lines made %.1f KB of garbage"):format(burstKB))
	T.clean(w)
end)
