-- tools/update-gates.lua: rewrites the rows of the bookkeeping gates (tools/gates.lua) so a failure is one command, not a hand edit.
-- Lua 5.1. Run from the repository root (tools/update-gates.sh does that):
--   lua5.1 tools/update-gates.lua [<gate id> ...] [--raise] [--list] [--help]
--   no id: every gate that has an update. --list: the gates and what each rewrites.
--   --raise: the guess ratchet may go UP (only when a new API row really is a guess; say why in the pull request).
-- What it does, per gate:
--   click-ratchet   lua5.1 tools/click-ratchet.lua --update (lowers tests/click-ratchet.txt; never raises it)
--   guess-ratchet   recounts evidence = "guess" rows per family into tests/fixtures/client/guess-ratchet.txt (lower only, or --raise)
--   api-ledger      runs the API gate with WUBER_GATE_FINDINGS set; a called API with no row gets a stub row (evidence "guess",
--                   "TODO" in fake and source: finish it by hand), a row no longer called is removed
--   tour-probes     runs the b4 button gate and the three b4 probe gates the same way; a control with no row gets a TODO.lua line
--                   (button gate) or a skip row saying "no probe yet" (probe files), a row whose control is gone is removed, a TODO
--                   line that is now probed is removed. A row that both lost its control and has a new unmatched control of the same
--                   id (its srcMatch moved) is left alone and reported: fix its srcMatch by hand, never lose a real probe.
--   b20-probes      tour controls with no probe get a TODO.lua line; a dynamic button or a Settings row is reported (a real probe)
-- Then it prints what changed and what is left for a person; read the diff before you commit it. Exit 0: nothing left by hand;
-- 1: something is left (listed); 2: a bad argument or a file it could not rewrite safely (nothing written for that file).
-- As a library (tests/fakegame/gate_scope_test.lua): local U = dofile("tools/update-gates.lua"); U.rows(text), U.removeRows(text, rows),
-- U.appendRows(text, rowsText), U.ratchetText(text, counts, raise), U.family(name).
local U = {}
local WIN = package.config:sub(1, 1) == "\\"

local function slurp(p) local f = io.open(p, "rb") if not f then return nil end local s = f:read("*a") f:close() return s end
local function spit(p, s) local f = assert(io.open(p, "wb")) f:write(s) f:close() end

---------------------------------------------------------------------------
-- Row files: "return { {row}, {row}, ... }" with code before it (helpers) allowed
---------------------------------------------------------------------------

-- walks Lua text, skipping strings and comments; calls on(ch, i) for every other character
local function walk(text, from, on)
	local i, n = from, #text
	while i <= n do
		local c = text:sub(i, i)
		if c == "-" and text:sub(i, i + 1) == "--" then
			local lvl = text:match("^%-%-%[(=*)%[", i)
			if lvl then
				local close = text:find("]" .. lvl .. "]", i, true)
				i = (close or n) + #lvl + 2
			else
				local nl = text:find("\n", i, true)
				i = nl or n + 1
			end
		elseif c == '"' or c == "'" then
			local j = i + 1
			while j <= n do
				local d = text:sub(j, j)
				if d == "\\" then j = j + 2
				elseif d == c or d == "\n" then break
				else j = j + 1 end
			end
			if on(c, i, j) == false then return end
			i = j + 1
		elseif c == "[" and text:match("^%[=*%[", i) then
			local lvl = text:match("^%[(=*)%[", i)
			local close = text:find("]" .. lvl .. "]", i, true)
			i = (close or n) + #lvl + 2
		else
			if on(c, i) == false then return end
			i = i + 1
		end
	end
end

-- the value of a string literal that starts at i (or nil)
local function literalAt(text, i)
	local q = text:sub(i, i)
	if q ~= '"' and q ~= "'" then return nil end
	local j = i + 1
	while j <= #text do
		local d = text:sub(j, j)
		if d == "\\" then j = j + 2 elseif d == q then break else j = j + 1 end
	end
	local f = loadstring("return " .. text:sub(i, j))
	if not f then return nil end
	local ok, v = pcall(f)
	return ok and v or nil
end

-- the rows of a row file: { s, e (the braces), fields = { id = .., on = .., screen = .., name = .., srcMatch = <literal value or true> } },
-- plus where the returned table closes (close) and its last significant character before that (last)
function U.rows(text)
	local start = nil
	for pos in text:gmatch("()\nreturn%s*{") do start = pos + 1 end
	if text:find("^return%s*{") then start = start or 1 end
	if not start then return nil, "no 'return {' table" end
	local open = text:find("{", start, true)
	local depth, stack, rows, close, last = 0, {}, {}, nil, nil
	walk(text, open, function(c, i, j)
		if c == "{" then
			depth = depth + 1
			stack[depth] = i
		elseif c == "}" then
			if depth == 2 then rows[#rows + 1] = { s = stack[2], e = i } end
			depth = depth - 1
			if depth == 0 then close = i return false end
		end
		if depth >= 1 and not (c == "{" and depth == 1) and not c:match("%s") then last = j or i end
	end)
	if not close then return nil, "the returned table never closes" end
	for _, r in ipairs(rows) do
		local body = text:sub(r.s, r.e)
		r.fields = {}
		for _, k in ipairs({ "id", "on", "screen", "name", "srcMatch" }) do
			-- the field at the row's own level: the first "k =" before any nested "{"
			local head = body:sub(2):match("^[^{]*") or ""
			local at = head:find("%f[%w_]" .. k .. "%s*=%s*")
			if at then
				local v = head:match("%f[%w_]" .. k .. "%s*=%s*()", at)
				local lit = literalAt(body, v + 1)
				if lit ~= nil then r.fields[k] = lit elseif k == "srcMatch" then r.fields[k] = true end
			end
		end
	end
	return { rows = rows, close = close, last = last }
end

-- removes rows (as U.rows gave them) with their comma and, when the line is left empty, the whole line
function U.removeRows(text, rows)
	table.sort(rows, function(a, b) return a.s > b.s end)
	for _, r in ipairs(rows) do
		local s, e = r.s, r.e
		local after = text:match("^%s-,?[ \t]*", e + 1) or ""
		e = e + #after
		local lineStart = s
		while lineStart > 1 and text:sub(lineStart - 1, lineStart - 1):match("[ \t]") do lineStart = lineStart - 1 end
		if (lineStart == 1 or text:sub(lineStart - 1, lineStart - 1) == "\n") and text:sub(e + 1, e + 1) == "\n" then
			s, e = lineStart, e + 1
		elseif text:sub(e + 1, e + 2) == "\r\n" and (lineStart == 1 or text:sub(lineStart - 1, lineStart - 1) == "\n") then
			s, e = lineStart, e + 2
		end
		text = text:sub(1, s - 1) .. text:sub(e + 1)
	end
	return text
end

-- puts rowsText (whole lines) just before the line that closes the returned table; adds the comma the last entry lacks
function U.appendRows(text, rowsText)
	local info, err = U.rows(text)
	if not info then return nil, err end
	local at = info.close
	while at > 1 and text:sub(at - 1, at - 1):match("[ \t]") do at = at - 1 end
	if info.last and not text:sub(info.last, info.last):match("[,;{]") then
		text = text:sub(1, info.last) .. "," .. text:sub(info.last + 1)
		at = at + 1
	end
	if at > 1 and text:sub(at - 1, at - 1) ~= "\n" then rowsText = "\n" .. rowsText end
	return text:sub(1, at - 1) .. rowsText .. text:sub(at)
end

-- refuses a rewrite that no longer compiles (nothing is written then)
local function compiles(text, path)
	local f, err = loadstring(text, "@" .. path)
	return f ~= nil, err
end

---------------------------------------------------------------------------
-- The guess ratchet
---------------------------------------------------------------------------
U.FAMILIES = { "chat", "frames", "units", "world" }

function U.guessCounts(dir)
	local counts = {}
	for _, fam in ipairs(U.FAMILIES) do
		local rows = assert(dofile(dir .. "/" .. fam .. ".lua"))
		local n = 0
		for _, r in ipairs(rows) do if type(r) == "table" and r.evidence == "guess" then n = n + 1 end end
		counts[fam] = n
	end
	return counts
end

-- the store's text with the new counts; a rise is refused (listed in the second value) unless raise
function U.ratchetText(text, counts, raise)
	local refused, seen, out = {}, {}, {}
	for line in (text .. "\n"):gmatch("(.-)\r?\n") do
		local fam, num = line:match("^%s*([%a_][%w_]*)%s*=%s*(%d+)%s*$")
		if fam and counts[fam] then
			seen[fam] = true
			local n = counts[fam]
			if n > tonumber(num) and not raise then
				refused[#refused + 1] = fam .. ": " .. num .. " -> " .. n .. " (a rise: prove the guess instead, or run again with --raise and say why)"
				n = tonumber(num)
			end
			out[#out + 1] = fam .. " = " .. n
		elseif fam then
			refused[#refused + 1] = fam .. ": not a family of tests/fixtures/client/api (remove it by hand)"
			out[#out + 1] = line
		else
			out[#out + 1] = line
		end
	end
	while out[#out] == "" do out[#out] = nil end
	for _, fam in ipairs(U.FAMILIES) do if not seen[fam] and counts[fam] then out[#out + 1] = fam .. " = " .. counts[fam] end end
	return table.concat(out, "\n") .. "\n", refused
end

---------------------------------------------------------------------------
-- The API ledger
---------------------------------------------------------------------------

-- the family file a new API row goes to (a person may move it)
function U.family(name)
	if name:find("^:") then return "frames" end
	if name:find("^C_ChatInfo") or name:find("^C_Club") or name:find("Chat") or name:find("Channel") or name:find("AddonMessage")
		or name:find("^BN") or name == "AddMessage" then return "chat" end
	if name:find("^Unit") or name:find("^GetUnit") or name:find("^C_PartyInfo") or name:find("Raid") or name:find("Party")
		or name:find("Group") then return "units" end
	if name:find("Frame") or name:find("^Create") then return "frames" end
	return "world"
end

local function wuberFiles()
	local p = io.popen("git ls-files Wuber")
	local list = {}
	if p then
		for line in p:lines() do if line:match("%.lua$") then list[#list + 1] = line end end
		p:close()
	end
	return list
end

-- the first file:line that names the API and how many lines do (a stub's "first" and "calls")
local function firstUse(name, files)
	local word = name:match("([%w_]+)$")
	local first, calls = nil, 0
	for _, path in ipairs(files) do
		local n = 0
		for line in ((slurp(path) or "") .. "\n"):gmatch("(.-)\n") do
			n = n + 1
			local code = line:gsub("%-%-.*$", "")
			if code:find("%f[%w_]" .. word .. "%f[^%w_]") then
				calls = calls + 1
				first = first or (path .. ":" .. n)
			end
		end
	end
	return first or "Wuber/Wuber.toc:1", math.max(calls, 1)
end

---------------------------------------------------------------------------
-- Running a gate with findings on
---------------------------------------------------------------------------
local LUA = os.getenv("WUBER_LUA") or (arg and arg[-1]) or "lua5.1"

local function run(cmd)
	local p = assert(io.popen(WIN and ('"' .. cmd .. ' 2>&1"') or (cmd .. " 2>&1"), "r"))
	local s = p:read("*a")
	p:close()
	return s
end

local function findings(G, g)
	local path = "tests/out/gate-findings-" .. g.id .. ".tsv"
	os.execute(WIN and 'if not exist "tests\\out" mkdir "tests\\out" >nul 2>&1' or "mkdir -p tests/out")
	spit(path, "") -- (the run appends to it)
	local parts = {}
	for _, f in ipairs(g.files) do parts[#parts + 1] = G.part(f) end
	local env = WIN and ('set "WUBER_GATE_FINDINGS=' .. path .. '"&& ') or ("WUBER_GATE_FINDINGS='" .. path .. "' ")
	local out = run(env .. '"' .. LUA .. '" tests/run.lua --files=' .. table.concat(parts, ",") .. (g.updateFilter and (' "' .. g.updateFilter .. '"') or ""))
	local list = {}
	for line in (slurp(path) or ""):gmatch("[^\r\n]+") do
		local f = {}
		for v in (line .. "\t"):gmatch("(.-)\t") do f[#f + 1] = v end
		if f[1] == g.id then list[#list + 1] = f end
	end
	return list, out:match("(%d+ passed, %d+ failed[^\n]*)") or "no summary line"
end

---------------------------------------------------------------------------
-- The updates
---------------------------------------------------------------------------
local PROBES = "tests/buttons/probes/"

-- one row file: rows to drop (by matcher) and rows to add; written only when it still compiles
local function rewrite(path, drops, adds, report)
	local text = slurp(path)
	if not text then report.hand[#report.hand + 1] = path .. ": cannot read" return end
	local info, err = U.rows(text)
	if not info then report.hand[#report.hand + 1] = path .. ": " .. err return end
	local gone = {}
	for _, d in ipairs(drops) do
		local hits = {}
		for _, r in ipairs(info.rows) do if d.match(r.fields) then hits[#hits + 1] = r end end
		if #hits == 1 then gone[#gone + 1] = hits[1]
		elseif #hits == 0 then report.hand[#report.hand + 1] = path .. ": no row found for " .. d.what
		else report.hand[#report.hand + 1] = path .. ": " .. #hits .. " rows look like " .. d.what .. " (pick by hand)" end
	end
	local seen, uniq = {}, {}
	for _, r in ipairs(gone) do if not seen[r.s] then seen[r.s] = true uniq[#uniq + 1] = r end end
	local new = U.removeRows(text, uniq)
	if #adds > 0 then
		local withAdds, e2 = U.appendRows(new, table.concat(adds))
		if not withAdds then report.hand[#report.hand + 1] = path .. ": " .. e2 return end
		new = withAdds
	end
	if new == text then return end
	local good, cerr = compiles(new, path)
	if not good then report.hand[#report.hand + 1] = path .. ": the rewrite would not compile, nothing written (" .. tostring(cerr) .. ")" return end
	spit(path, new)
	report.files[#report.files + 1] = path
	report.removed = report.removed + #uniq
	report.added = report.added + #adds
end

local function todoAdds(list, kind)
	local text = slurp(PROBES .. "TODO.lua") or ""
	local have = {}
	local info = U.rows(text)
	for _, r in ipairs(info and info.rows or {}) do if r.fields.id and r.fields.screen then have[r.fields.screen .. "\0" .. r.fields.id] = true end end
	local adds, seen = {}, {}
	for _, f in ipairs(list) do
		if f[2] == kind then
			local key = f[3] .. "\0" .. f[4]
			if not have[key] and not seen[key] then
				seen[key] = true
				adds[#adds + 1] = ("\t{ id = %q, screen = %q }, -- added by tools/update-gates.sh: probe it, then remove this line\n"):format(f[4], f[3])
			end
		end
	end
	return adds
end

local UPDATE = {}

UPDATE["click-ratchet"] = function(G, g, report)
	local before = slurp("tests/click-ratchet.txt")
	local out = run('"' .. LUA .. '" tools/click-ratchet.lua --update')
	report.log[#report.log + 1] = (out:gsub("%s+$", ""))
	if out:find("FAIL") then report.hand[#report.hand + 1] = "click ratchet: a count rose; click with Client:clickOn or give the line '-- direct-click: <reason>'"
	elseif slurp("tests/click-ratchet.txt") ~= before then report.files[#report.files + 1] = "tests/click-ratchet.txt" end
end

UPDATE["guess-ratchet"] = function(G, g, report, opts)
	local store = "tests/fixtures/client/guess-ratchet.txt"
	local text = slurp(store) or ""
	local new, refused = U.ratchetText(text, U.guessCounts("tests/fixtures/client/api"), opts.raise)
	for _, r in ipairs(refused) do report.hand[#report.hand + 1] = "guess ratchet: " .. r end
	if new ~= text then spit(store, new) report.files[#report.files + 1] = store end
end

UPDATE["api-ledger"] = function(G, g, report)
	local list, summary = findings(G, g)
	report.log[#report.log + 1] = "ran the API gate: " .. summary
	local files = wuberFiles()
	local byFile = {}
	local function slot(fam) local p = "tests/fixtures/client/api/" .. fam .. ".lua" byFile[p] = byFile[p] or { drops = {}, adds = {} } return byFile[p] end
	for _, f in ipairs(list) do
		if f[2] == "row-add" then
			local name = f[3]
			local first, calls = firstUse(name, files)
			local s = slot(U.family(name))
			s.adds[#s.adds + 1] = ("\t{\n\t\tname = %q,\n\t\tcalls = %d,\n\t\tfirst = %q,\n\t\tfake = \"TODO: what the fake game does (row added by tools/update-gates.sh)\",\n"
				.. "\t\tevidence = \"guess\",\n\t\tsource = \"TODO: where this is known from (docs, a real case, or say it is a guess)\",\n\t\tbuild = nil,\n\t},\n"):format(name, calls, first)
			report.hand[#report.hand + 1] = "api ledger: finish the new row " .. name .. " (fake, evidence, source); it counts as a guess until then"
		elseif f[2] == "row-gone" then
			local name = f[4]
			local s = slot((f[3]:gsub("%.lua$", "")))
			s.drops[#s.drops + 1] = { what = "name " .. name, match = function(r) return r.name == name end }
		end
	end
	for path, s in pairs(byFile) do rewrite(path, s.drops, s.adds, report) end
end

UPDATE["tour-probes"] = function(G, g, report)
	local list, summary = findings(G, g)
	report.log[#report.log + 1] = "ran the tour probe gates: " .. summary
	-- a row whose control is "gone" while a control of the same id has no row: its srcMatch moved; never lose that probe
	local addIds, goneIds = {}, {}
	for _, f in ipairs(list) do
		if f[2] == "skip-add" then addIds[f[3] .. "\0" .. f[5]] = true end
		if f[2] == "row-gone" then goneIds[f[3] .. "\0" .. f[5]] = true end
	end
	local byFile = {}
	local function slot(p) byFile[p] = byFile[p] or { drops = {}, adds = {}, seen = {} } return byFile[p] end
	for _, f in ipairs(list) do
		local key = f[3] and f[5] and (f[3] .. "\0" .. f[5])
		if (f[2] == "skip-add" or f[2] == "row-gone") and addIds[key] and goneIds[key] then
			if f[2] == "row-gone" then
				report.hand[#report.hand + 1] = PROBES .. f[3] .. ": row " .. f[5] .. " (on " .. f[4] .. ") no longer matches its control: fix its srcMatch by hand"
			end
		elseif f[2] == "skip-add" then
			local s = slot(PROBES .. f[3])
			if not s.seen["add\0" .. f[5]] then
				s.seen["add\0" .. f[5]] = true
				s.adds[#s.adds + 1] = ("\t{ id = %q, on = %q,\n\t\tskip = \"no probe yet (added by tools/update-gates.sh): write a real probe (does + check) or give the real reason\" },\n"):format(f[5], f[4])
			end
		elseif f[2] == "row-gone" then
			local s = slot(PROBES .. f[3])
			local id, on, src = f[5], f[4], f[6]
			local k = "drop\0" .. on .. "\0" .. id .. "\0" .. tostring(src)
			if not s.seen[k] then
				s.seen[k] = true
				s.drops[#s.drops + 1] = { what = "id " .. id .. " on " .. on, match = function(r)
					if r.id ~= id or r.on ~= on then return false end
					if src and src ~= "" then return r.srcMatch == src or r.srcMatch == true end
					return r.srcMatch == nil
				end }
			end
		end
	end
	-- a control the probe gates give a skip row needs no TODO.lua line as well (the button gate counts that row as its probe)
	local skipAt, todoList = {}, {}
	for _, f in ipairs(list) do if f[2] == "skip-add" then skipAt[f[4] .. "\0" .. f[5]] = true end end
	for _, f in ipairs(list) do if not (f[2] == "todo-add" and skipAt[f[3] .. "\0" .. f[4]]) then todoList[#todoList + 1] = f end end
	local todo = slot(PROBES .. "TODO.lua")
	for _, a in ipairs(todoAdds(todoList, "todo-add")) do todo.adds[#todo.adds + 1] = a end
	for _, f in ipairs(list) do
		if f[2] == "todo-drop" then
			local screen, id = f[3], f[4]
			todo.drops[#todo.drops + 1] = { what = "TODO " .. id .. " on " .. screen, match = function(r) return r.id == id and r.screen == screen end }
		end
	end
	for path, s in pairs(byFile) do rewrite(path, s.drops, s.adds, report) end
end

UPDATE["b20-probes"] = function(G, g, report)
	local list, summary = findings(G, g)
	report.log[#report.log + 1] = "ran the b20 probe gate: " .. summary
	rewrite(PROBES .. "TODO.lua", {}, todoAdds(list, "todo-add"), report)
	for _, f in ipairs(list) do
		if f[2] == "hand" then report.hand[#report.hand + 1] = "b20 gate: needs a real probe in tests/probes2/: " .. f[3] end
	end
end
U.UPDATE = UPDATE

---------------------------------------------------------------------------
local HELP = [[
usage: lua5.1 tools/update-gates.lua [<gate id> ...] [--raise] [--list]   (from the repository root; or bash tools/update-gates.sh ...)
Rewrites the rows of the bookkeeping gates listed in tools/gates.lua, then says what changed and what is left for a person.
  no id     every gate that has an update      --list   the gates, what each rewrites, and the ones with nothing to rewrite
  --raise   the guess ratchet may go up (only for a new API row that really is a guess)
Read the diff before you commit it. Exit 0: done; 1: something is left by hand (listed); 2: bad argument.
]]

local function main(argv)
	if not io.open("tests/run.lua", "rb") then io.write("update-gates: run it from the repository root (bash tools/update-gates.sh does)\n") return 2 end
	local G = dofile("tools/gates.lua")
	local ids, opts = {}, { raise = false }
	for _, a in ipairs(argv) do
		if a == "--help" or a == "-h" then io.write(HELP) return 0
		elseif a == "--raise" then opts.raise = true
		elseif a == "--list" then
			for _, g in ipairs(G.GATES) do print(g.id .. ": " .. (g.update and g.about or ("nothing to rewrite: " .. g.noUpdate))) end
			return 0
		elseif a:find("^%-") then io.write("update-gates: unknown option " .. a .. "\n" .. HELP) return 2
		else
			local g = G.byId(a)
			if not g then io.write("update-gates: no gate " .. a .. " (--list)\n") return 2 end
			if not g.update then io.write("update-gates: " .. a .. " has nothing to rewrite: " .. g.noUpdate .. "\n") return 2 end
			ids[#ids + 1] = a
		end
	end
	if #ids == 0 then for _, g in ipairs(G.GATES) do if g.update then ids[#ids + 1] = g.id end end end
	local left, files = 0, {}
	for _, id in ipairs(ids) do
		local report = { files = {}, hand = {}, log = {}, added = 0, removed = 0 }
		UPDATE[id](G, G.byId(id), report, opts)
		for _, l in ipairs(report.log) do print(id .. ": " .. l) end
		print(("update-gates: %s: %d row(s) added, %d removed, %d file(s) written"):format(id, report.added, report.removed, #report.files))
		for _, h in ipairs(report.hand) do print("  by hand: " .. h) end
		left = left + #report.hand
		for _, f in ipairs(report.files) do files[#files + 1] = f end
	end
	if #files > 0 then print("update-gates: read the diff before you commit it: git diff -- " .. table.concat(files, " ")) end
	print(left == 0 and "update-gates: done" or ("update-gates: " .. left .. " thing(s) left by hand (above)"))
	return left == 0 and 0 or 1
end

if arg and arg[0] and arg[0]:gsub("\\", "/"):match("tools/update%-gates%.lua$") then os.exit(main(arg)) end
return U
