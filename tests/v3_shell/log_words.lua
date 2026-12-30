-- Every event and reason word the bug report's log can have (Core.Log), read out of the source, and tests/v3_shell/log_words.txt: the test file
-- that reaches each. A word nobody has reached is a line nobody has ever seen in a report. log_words_test.lua holds the list to the source.
--   lua5.1 tests/v3_shell/log_words.lua list              what the source can say
--   WUBER_LOG_WORDS=<file> lua5.1 tests/run.lua --files=...     notes what those tests reach
--   lua5.1 tests/v3_shell/log_words.lua take <file>       takes that into the list; what no longer is in the source goes
--   lua5.1 tests/v3_shell/log_words.lua missing           what no test reaches yet
-- In a word, * stands for what the code puts there (a state, a code), ? for a whole word out of a variable.
local M = {}

local function read(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a"):gsub("\r\n", "\n")
	f:close()
	return s
end

-- the first two arguments of the call whose "(" is just before `i`
local function arguments(text, i)
	local depth, args, from, quote = 1, {}, i, nil
	while depth > 0 and i <= #text do
		local c = text:sub(i, i)
		if quote then
			if c == "\\" then i = i + 1 elseif c == quote then quote = nil end
		elseif c == '"' or c == "'" then quote = c
		elseif c == "(" or c == "[" or c == "{" then depth = depth + 1
		elseif c == ")" or c == "]" or c == "}" then
			depth = depth - 1
			if depth == 0 then args[#args + 1] = text:sub(from, i - 1) end
		elseif c == "," and depth == 1 then
			args[#args + 1] = text:sub(from, i - 1)
			from = i + 1
		end
		i = i + 1
	end
	return args[1] or "", args[2] or ""
end

-- is the end of `before` inside brackets that are only the tail of a word, "ride." .. (done and "x" or "y"), or a call's: tostring(how or "x")
local function inside(before)
	local depth = 0
	for i = #before, 1, -1 do
		local c = before:sub(i, i)
		if c == ")" then depth = depth + 1
		elseif c == "(" then
			if depth == 0 then return before:sub(1, i - 1):find("%.%.%s*$") ~= nil or before:sub(1, i - 1):find("[%w_]$") ~= nil end
			depth = depth - 1
		end
	end
	return false
end

-- the words an expression can be: its texts that are a value (not compared with, not handed to a function)
local function words(expr)
	local out, i = {}, 1
	while i <= #expr do
		local c = expr:sub(i, i)
		if c == '"' then
			local e = i + 1
			while expr:sub(e, e) ~= '"' do e = e + (expr:sub(e, e) == "\\" and 2 or 1) end
			local word, before, after = expr:sub(i + 1, e - 1), expr:sub(1, i - 1):gsub("%s+$", ""), expr:sub(e + 1):gsub("^%s+", "")
			local compared = before:find("[=~]=$") or after:find("^[=~]=")
			local handed = before:find("[%w_][%(%[]$") or before:find(",$") or after:find("^,") or after:find("^%]") or after:find("^%)?:")
			if not compared and not handed and not inside(before) then out[#out + 1] = (before:find("%.%.$") and "*" or "") .. word .. (after:find("^%.%.") and "*" or "") end
			i = e
		end
		i = i + 1
	end
	if #out == 0 then out[1] = "?" end
	return out
end

-- { { ev, why, file } }, sorted; files: { { rel, path } }
function M.source(files)
	local out, seen = {}, {}
	for _, f in ipairs(files) do
		if f[1] ~= "Core/Log.lua" and not f[1]:find("^Locales/") then
			local text = ("\n" .. read(f[2])):gsub("\n%s*%-%-[^\n]*", "\n")
			local at = 1
			while true do
				local s, e = text:find("W%.Log%w*%(", at)
				if not s then break end
				at = e + 1
				local call = text:sub(s, e - 1)
				if call == "W.Log" or call == "W.LogState" then
					local ev, why = arguments(text, e + 1)
					if not why:find("^%s*false%s*$") then
						local as, bs = words(ev), words(why)
						-- (both hang on the same question, `ok and "a" or "b"` and `ok and "c" or d`: then only a with c, and b with d)
						local together = #as == 2 and ev:match('^%s*(.-) and "') == why:match('^%s*(.-) and "')
						for i, a in ipairs(as) do
							for j, b in ipairs(bs) do
								if together then b = i == 1 and bs[1] or bs[2] or "?" end
								if (not together or j == 1) and not seen[a .. " " .. b] then
									seen[a .. " " .. b] = true
									out[#out + 1] = { a, b, f[1] }
								end
							end
						end
					end
				end
			end
		end
	end
	table.sort(out, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
	return out
end

local function fits(pattern, word)
	if pattern == "?" then return true end
	return word:find("^" .. pattern:gsub("[%-%.%+%%%[%]%(%)%?%^%$]", "%%%0"):gsub("%*", ".*") .. "$") ~= nil
end
function M.fits(p, ev, why) return fits(p[1], ev) and fits(p[2], why) end

-- the list: ["ev why"] = test file
function M.list(path)
	local out, f = {}, io.open(path, "rb")
	if not f then return out end
	f:close()
	for line in read(path):gmatch("[^\n]+") do
		local pair, test = line:match("^([^#%s]%S* %S+)  (%S+)")
		if pair then out[pair] = test end
	end
	return out
end

if arg and tostring(arg[0]):find("log_words%.lua$") then
	local here = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]*$") or "."
	local root, listPath = here .. "/../../Wuber", here .. "/log_words.txt"
	local files = {}
	for line in read(root .. "/Wuber.toc"):gmatch("[^\n]+") do
		local rel = line:match("^%s*([^#%s].-%.lua)%s*$")
		if rel then rel = rel:gsub("\\", "/") files[#files + 1] = { rel, root .. "/" .. rel } end
	end
	local all, have = M.source(files), M.list(listPath)
	if arg[1] == "list" then for _, p in ipairs(all) do print(p[1] .. " " .. p[2] .. "  " .. p[3]) end
	elseif arg[1] == "missing" then
		local n = 0
		for _, p in ipairs(all) do if not have[p[1] .. " " .. p[2]] then n = n + 1 print(p[1] .. " " .. p[2] .. "  " .. p[3]) end end
		print(n .. " of " .. #all)
	elseif arg[1] == "take" and arg[2] then
		local got = {}
		for line in read(arg[2]):gmatch("[^\n]+") do
			local ev, why, test = line:match("^(%S+) (%S+)  (%S+)$")
			if ev then got[#got + 1] = { ev, why, test } end
		end
		local lines = {}
		for _, p in ipairs(all) do
			local pair = p[1] .. " " .. p[2]
			local test = have[pair]
			for _, g in ipairs(got) do
				if test then break end
				if M.fits(p, g[1], g[2]) then test = g[3] end
			end
			if test then lines[#lines + 1] = pair .. "  " .. test end
		end
		local f = assert(io.open(listPath, "wb"))
		f:write("# <event> <reason>  <the test file that reaches it>: made by tests/v3_shell/log_words.lua (its head says how), held to the source by log_words_test.lua\n",
			table.concat(lines, "\n"), "\n")
		f:close()
		print(#lines .. " of " .. #all)
	else io.stderr:write("list, missing or take <file>\n") os.exit(2) end
end

return M
