-- tests/lib/srctext.lua: read the repository's own source as text without pinning a line number.
-- A test that names a place in the code names it by what the line says (a unique statement text), so a line that
-- only moves fails nothing; a line whose statement changes or goes fails loudly, naming the text it looked for.
--   S.find(rel, text[, after]) -> n, line | nil, why: the one line of rel (repo-relative) that holds text (plain);
--     with after, the first line holding text below the one line that holds after (for a statement written twice).
--   S.line(...) -> n (errors where S.find says why); S.at(...) -> "rel:n"; S.src(...) -> the Lua pattern of the
--     fake game's widget source tag (lcSrc, "Window.lua:833"): "Window%.lua:833%f[%D]". S.src never throws (a probe
--     file is read while the suite loads): a missing statement gives a pattern that matches no control and names why.
--   S.pieces(src) -> the string literals and comments of Lua source, in order: { kind = "string"|"comment", text, line }.
--   S.version() -> W.VERSION as Wuber/Core/Base.lua says it; S.release() -> its x.y.z part (no "-dev").
local S = {}

local me = debug.getinfo(1, "S").source:gsub("^@", "")
local root = me:gsub("[/\\]?tests[/\\]lib[/\\]srctext%.lua$", "")
S.root = (root == "" or root == me) and "." or root

local cache = {}
local function linesOf(rel)
	if cache[rel] then return cache[rel] end
	local f = io.open(S.root .. "/" .. rel, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	local out = {}
	for l in (s:gsub("\r", "") .. "\n"):gmatch("([^\n]*)\n") do out[#out + 1] = l end
	cache[rel] = out
	return out
end
S.lines = linesOf

function S.find(rel, text, after)
	local ls = linesOf(rel)
	if not ls then return nil, "cannot read " .. tostring(rel) end
	local from = 1
	if after then
		local n, why = S.find(rel, after)
		if not n then return nil, "the landmark: " .. why end
		from = n + 1
	end
	local hits = {}
	for i = from, #ls do
		if ls[i]:find(text, 1, true) then
			hits[#hits + 1] = i
			if after then break end
		end
	end
	if #hits == 0 then return nil, rel .. " has no line holding: " .. text end
	if #hits > 1 then return nil, rel .. " has " .. #hits .. " lines holding (lines " .. table.concat(hits, ", ") .. "): " .. text end
	return hits[1], ls[hits[1]]
end

function S.line(rel, text, after)
	local n, why = S.find(rel, text, after)
	if not n then error("srctext: " .. why, 2) end
	return n
end

function S.at(rel, text, after) return rel .. ":" .. S.line(rel, text, after) end

local function esc(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
function S.src(rel, text, after)
	local n, why = S.find(rel, text, after)
	if not n then return "%z" .. esc("srctext: " .. why) end
	local base = rel:match("([^/]+)$"):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	return base .. ":" .. n .. "%f[%D]"
end

-- the string literals and comments of Lua source (code tokens such as names and keywords are left out)
function S.pieces(src)
	local out, i, n, line = {}, 1, #src, 1
	local function add(kind, text, at) out[#out + 1] = { kind = kind, text = text, line = at } end
	local function adv(to) -- count the line breaks from i up to (not including) to
		local _, k = src:sub(i, to - 1):gsub("\n", "")
		line = line + k
		i = to
	end
	while i <= n do
		local ch = src:sub(i, i)
		if ch == "-" and src:sub(i, i + 1) == "--" then
			local at = line
			local long = src:match("^%-%-%[(=*)%[", i)
			if long then
				local s0 = i + 4 + #long
				local a, e = src:find("%]" .. long .. "%]", s0)
				add("comment", src:sub(s0, (a or n + 1) - 1), at)
				adv((e or n) + 1)
			else
				local e = src:find("\n", i, true) or (n + 1)
				add("comment", src:sub(i + 2, e - 1), at)
				adv(e)
			end
		elseif ch == '"' or ch == "'" then
			local at, j, buf = line, i + 1, {}
			while j <= n do
				local c2 = src:sub(j, j)
				if c2 == "\\" then
					buf[#buf + 1] = src:sub(j, j + 1)
					j = j + 2
				elseif c2 == ch or c2 == "\n" then
					break
				else
					buf[#buf + 1] = c2
					j = j + 1
				end
			end
			add("string", table.concat(buf), at)
			adv(j + 1)
		elseif ch == "[" and src:match("^%[=*%[", i) then
			local at = line
			local long = src:match("^%[(=*)%[", i)
			local s0 = i + 2 + #long
			local a, e = src:find("%]" .. long .. "%]", s0)
			add("string", src:sub(s0, (a or n + 1) - 1), at)
			adv((e or n) + 1)
		else
			local nx = src:find("[%-\"'%[]", i + 1) or (n + 1)
			adv(nx)
		end
	end
	return out
end

-- true when text holds word as a whole word (letters on neither side), any case
function S.hasWord(text, word)
	return text:lower():find("%f[%a]" .. word:lower() .. "%f[%A]") ~= nil
end

function S.version()
	local ls = assert(linesOf("Wuber/Core/Base.lua"), "cannot read Wuber/Core/Base.lua")
	for _, l in ipairs(ls) do
		local v = l:match('^W%.VERSION%s*=%s*"([^"]+)"')
		if v then return v end
	end
	error("srctext: Wuber/Core/Base.lua sets no W.VERSION")
end

function S.release() return (S.version():match("^(%d+%.%d+%.%d+)")) end

return S
