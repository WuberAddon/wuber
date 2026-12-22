-- tools/affected/chunks.lua: cuts a Lua 5.1 file into its functions, for tools/affected/record.lua and select.lua.
--
--   local C = dofile("tools/affected/chunks.lua")
--   C.functions(text)    -> { { key, hash, at, words }, ... }   1 = the main chunk, then every function in the order they open
--   C.statements(words)  -> { { hash, names, field, owners, words, given }, ... }   the statements of the main chunk (functions(text)[1].words)
--   C.instrument(text, first) -> the text with a marker at the start of every function (ids first, first + 1, ...), the same list
--   C.partFile(part) -> the path of a test file from the root; C.partOf(path) -> its part, or nil; C.isAddon(path)
--   C.hash(text)         -> 5 characters; C.fileHash(text): the same, line ends as "\n" whatever the checkout did
--
-- key   where the function sits: the path of names from the main chunk ("main/UI.Draw/local row#1"); a function with no name is
--       counted among its neighbours, so two anonymous functions that change places both change
-- hash  of the key and the function's own words: comments and spaces do not count, a function inside it counts only as its key.
--       So a changed function changes its own hash and nobody else's, and a new or renamed one also changes the hash of the
--       function (or main chunk) it stands in
-- A statement of the main chunk that only gives names a value ("local GAP = 4", "function UI.Draw()", "T.list = { ... }") has
-- names: a change to it can only be felt where one of those names is written. field = the names live in a table, so every file can
-- write them (a local's only its own file); owners = that table's own name; given[i] = word i is only the name that gets the value
-- (in "W.GAP = GAP" the first GAP, not the second: that one is a use of another GAP). Every other statement (a call, an if, a value that comes
-- from a call) has names = nil: it does something while the addon loads, so a change to it can be felt anywhere.
-- The marker is ("").__ran[id]=1; on the function's own line, so line numbers stay. A string finds __ran through the string
-- metatable, whatever global table the function runs in, and it needs no local and no upvalue.
local C = {}

local floor, byte, sub, find = math.floor, string.byte, string.sub, string.find
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-_"

-- a polynomial hash in doubles (Lua 5.1 has no bit operators): the state stays under 2^45, so state * 257 is exact
local P = 35184372088777 -- the largest prime under 2^45 that ends in 777: any large prime does
function C.hash(text)
	local h, n = 5381, #text
	for i = 1, n, 64 do
		local b = { byte(text, i, i + 63 < n and i + 63 or n) }
		for j = 1, #b do h = (h * 257 + b[j] + 1) % P end
	end
	local out = {}
	for i = 1, 5 do
		local d = h % 64
		out[i] = sub(DIGITS, d + 1, d + 1)
		h = floor(h / 64)
	end
	return table.concat(out)
end
function C.fileHash(text) return C.hash((text:gsub("\r\n", "\n"))) end

local OPENS = { ["function"] = true, ["do"] = true, ["then"] = false, ["if"] = true, ["repeat"] = true }

-- one pass over the text: calls word(kind, s, e) for every token that is not a comment or a space
local function lex(text, token)
	local i, n = 1, #text
	if sub(text, 1, 1) == "#" then i = (find(text, "\n", 1, true) or n) + 1 end -- (as loadfile skips a first line "#...")
	while true do
		i = find(text, "%S", i)
		if not i then return end
		local c = sub(text, i, i)
		local s, e = find(text, "^[%a_][%w_]*", i)
		if s then token("name", s, e)
		elseif c == "-" and sub(text, i, i + 1) == "--" then
			local eq = text:match("^%-%-%[(=*)%[", i)
			if eq then
				local _, ce = find(text, "]" .. eq .. "]", i, true)
				e = ce or n
			else e = (find(text, "\n", i, true) or n + 1) - 1 end
		elseif c == "\"" or c == "'" then
			e = i + 1
			while true do
				local d = sub(text, e, e)
				if d == c or d == "" then break end
				e = e + (d == "\\" and 2 or 1)
			end
			token("string", i, e)
		elseif c == "[" and find(text, "^%[=*%[", i) then
			local eq = text:match("^%[(=*)%[", i)
			local _, ce = find(text, "]" .. eq .. "]", i, true)
			e = ce or n
			token("string", i, e)
		elseif find(c, "%d") or (c == "." and find(text, "^%.%d", i)) then
			s, e = find(text, "^0[xX]%x+", i)
			if not s then
				s, e = find(text, "^[%d%.]+", i)
				local _, e2 = find(text, "^[eE][%+%-]?%d+", e + 1)
				e = e2 or e
			end
			token("number", i, e)
		else
			s, e = find(text, "^%.%.%.", i)
			if not s then s, e = find(text, "^%.%.", i) end
			if not s then s, e = find(text, "^[=~<>]=", i) end
			e = e or i
			token("sign", i, e)
		end
		i = e + 1
	end
end

-- the functions; each: key, words (its own tokens), at (where the marker goes)
local function parse(text)
	local main = { key = "main", words = {}, kids = {}, at = 1 }
	if sub(text, 1, 1) == "#" then main.at = (find(text, "\n", 1, true) or #text) + 1 end
	local list, fn = { main }, main
	local stack = {} -- the open blocks; a function's entry is the function, the others are true
	local heading -- the function whose name or parameters are being read
	local paren = 0
	local last = {} -- the last few tokens outside headings, for "x.y = function" and "local x = function"
	local function openFunction()
		local f = { words = {}, kids = {}, up = fn, name = nil }
		-- "a.b = function", "local a = function", "{ a = function": the name in front of the sign
		if last[#last] == "=" then
			local j, name = #last - 1, {}
			while j >= 1 and (last[j]:find("^[%a_]") or last[j] == "." or last[j] == ":") and not last[j]:find("^local$") do
				table.insert(name, 1, last[j])
				j = j - 1
				if last[j + 1]:find("^[%a_]") and last[j] ~= "." and last[j] ~= ":" then break end
			end
			if #name > 0 then f.name = "=" .. table.concat(name) end
		end
		f.isLocal = last[#last] == "local"
		return f
	end
	local function named(f)
		local base = (f.isLocal and "local " or "") .. (f.name or "fn")
		local up = f.up
		up.kids[base] = (up.kids[base] or 0) + 1
		local own = base .. "#" .. up.kids[base]
		f.key = up.key .. "/" .. own
		up.words[#up.words + 1] = "<" .. own .. ">"
	end
	lex(text, function(kind, s, e)
		local w = sub(text, s, e)
		if heading then
			if w == "(" and paren == 0 then
				if heading.header then heading.name = heading.header end
				named(heading)
				paren = 1
				heading.words[1] = "("
			elseif paren == 1 then
				heading.words[#heading.words + 1] = w
				if w == ")" then
					heading.at = e + 1
					list[#list + 1] = heading
					fn, heading, paren, last = heading, nil, 0, {}
				end
			else heading.header = (heading.header or "") .. w end
			return
		end
		if kind == "name" then
			if w == "function" then
				heading = openFunction()
				stack[#stack + 1] = heading
				return
			elseif OPENS[w] then stack[#stack + 1] = true
			elseif w == "end" or w == "until" then
				local top = table.remove(stack)
				if top == nil then error("an \"" .. w .. "\" too many") end
				if top ~= true then -- a function ends
					fn = top.up
					last = { ")" }
					return
				end
			end
		end
		fn.words[#fn.words + 1] = w
		last[#last + 1] = w
		if #last > 24 then table.remove(last, 1) end
	end)
	if #stack > 0 or heading then error("a block is not closed") end
	return list
end

function C.functions(text)
	local out = {}
	for i, f in ipairs(parse(text)) do
		out[i] = { key = f.key, hash = C.hash(f.key .. "\n" .. table.concat(f.words, "\n")), at = f.at, words = f.words }
	end
	return out
end

local KEYWORD = {}
for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while"):gmatch("%a+") do KEYWORD[w] = true end
C.KEYWORD = KEYWORD
local VALUE = { ["end"] = true, ["true"] = true, ["false"] = true, ["nil"] = true }
local function isName(w) return find(w, "^[%a_]") ~= nil and not KEYWORD[w] end
local function isFn(w) return find(w, "^<.+#%d+>$") ~= nil end -- (chunks.lua's own mark for a function inside)
local function isString(w) return find(w, "^[\"']") ~= nil or find(w, "^%[=*%[") ~= nil end
-- the token can be the last one of an expression
local function closes(w)
	return isName(w) or VALUE[w] or isFn(w) or isString(w) or find(w, "^%.?%d") ~= nil or w == ")" or w == "]" or w == "}" or w == "..."
end
-- calls that only work a value out
local PURE = { ["W.Mod"] = true, tonumber = true, tostring = true, select = true, unpack = true }
local function pureCall(words, i) -- words[i] opens a call: its name is in front
	local j, name = i - 1, {}
	while j >= 1 and (isName(words[j]) or words[j] == ".") do
		if isName(words[j]) and #name > 0 and name[1] ~= "." then break end
		table.insert(name, 1, words[j])
		j = j - 1
	end
	local n = table.concat(name)
	return PURE[n] or find(n, "^math%.") ~= nil or find(n, "^string%.") ~= nil
end

function C.statements(words)
	local list, cur = {}, nil
	local block, nest = 0, 0
	local prev
	for _, w in ipairs(words) do
		local starts = isName(w) or isFn(w) or w == "local" or w == "if" or w == "for" or w == "while" or w == "do" or w == "repeat" or w == "return" or w == "break"
		if w == "do" and cur and (cur[1] == "for" or cur[1] == "while") and block == 1 and not cur.body then
			cur.body = true -- the "do" of a for or while: its block is already counted
			starts = false
			block = block - 1
		end
		if w == ";" and block == 0 and nest == 0 then cur, prev = nil, nil
		else
			if block == 0 and nest == 0 and starts and (cur == nil or closes(prev)) then
				cur = {}
				list[#list + 1] = cur
			end
			if not cur then cur = {} list[#list + 1] = cur end
			cur[#cur + 1] = w
			if w == "(" or w == "{" or w == "[" then nest = nest + 1
			elseif w == ")" or w == "}" or w == "]" then nest = nest - 1
			elseif w == "if" or w == "do" or w == "repeat" then block = block + 1
			elseif (w == "for" or w == "while") and block == 0 then block = block + 1
			elseif w == "end" or w == "until" then
				block = block - 1
				if w == "until" and block == 0 then cur.tail = true end
			end
			prev = w
		end
	end
	local out = {}
	for i, st in ipairs(list) do
		local s = { hash = C.hash(table.concat(st, "\n")), words = st }
		out[i] = s
		local names, owners, at, field, given = {}, {}, 1, false, {}
		if isFn(st[1]) and #st == 1 then -- function A.b:c()
			local path = st[1]:match("^<(.-)#%d+>$")
			names[1], owners[1] = path:match("([%a_][%w_]*)$"), path:match("([%a_][%w_]*)[%.:][%a_][%w_]*$")
			field, at = true, nil
		elseif st[1] == "local" and st[2] and isFn(st[2]) then
			names[1] = st[2]:match("^<local (.-)#%d+>$")
			if #st == 2 then at = nil else at = false end
		elseif st[1] == "local" then
			at = 2
			while st[at] and isName(st[at]) do
				names[#names + 1], given[at] = st[at], true
				at = st[at + 1] == "," and at + 2 or at + 1
			end
			if st[at] == nil then at = nil elseif st[at] ~= "=" then at = false end
		elseif isName(st[1]) then -- a.b.c, d.e = ...
			while st[at] do
				local own, last, lastAt = nil, nil, nil
				while st[at] and (isName(st[at]) or st[at] == "." or st[at] == "[") do
					if st[at] == "[" then -- a.b["c"]: whoever writes the table's name can feel it
						local depth = 0
						repeat
							if st[at] == "[" then depth = depth + 1 elseif st[at] == "]" then depth = depth - 1 end
							at = at + 1
						until depth == 0 or not st[at]
						at, lastAt = at - 1, nil -- (the table's own name is used, not given)
					elseif isName(st[at]) then own, last, lastAt = last, st[at], at end
					at = at + 1
				end
				names[#names + 1], owners[#owners + 1] = last, own
				if lastAt then given[lastAt] = true end
				if st[at] ~= "," then break end
				at = at + 1
			end
			field = true
			if st[at] ~= "=" then at = false end
		else at = false end
		if at then -- the value: worked out without running anything?
			for j = at + 1, #st do
				local w, before = st[j], st[j - 1]
				if (w == "(" or w == "{" or isString(w)) and closes(before) and not VALUE[before] and not pureCall(st, j) then at = false break end
				if KEYWORD[w] and not VALUE[w] and w ~= "and" and w ~= "or" and w ~= "not" then at = false break end
			end
		end
		if at ~= false and #names > 0 then s.names, s.field, s.owners, s.given = names, field, owners, given end
	end
	return out
end

function C.instrument(text, first)
	local list = C.functions(text)
	local out, from = {}, 1
	for i, f in ipairs(list) do
		out[#out + 1] = sub(text, from, f.at - 1)
		out[#out + 1] = " (\"\").__ran[" .. (first + i - 1) .. "]=1;"
		from = f.at
	end
	out[#out + 1] = sub(text, from)
	return table.concat(out), list
end

-- A test file ("part", the name tests/run.lua --files= takes) and its path. A feature's test lives in the feature's own folder
-- (docs/FEATURES.md): "features/BagMarks/bagmarks_test" is Wuber/Features/BagMarks/tests/bagmarks_test.lua, a test and no addon code.
function C.partFile(part)
	local folder, name = part:match("^features/([%w_]+)/(.+)$")
	return folder and ("Wuber/Features/%s/tests/%s.lua"):format(folder, name) or "tests/" .. part .. ".lua"
end
function C.partOf(rel)
	local folder, name = rel:match("^Wuber/Features/([%w_]+)/tests/(.+)%.lua$")
	if folder then return "features/" .. folder .. "/" .. name end
	return not rel:find("^tests/lib/") and rel:match("^tests/(.+)%.lua$") or nil
end
function C.isAddon(rel)
	return rel:find("%.lua$") and (rel:find("^Wuber/") or rel:find("^lab/")) and not rel:find("^Wuber/Features/[%w_]+/tests/") and true or false
end

return C
