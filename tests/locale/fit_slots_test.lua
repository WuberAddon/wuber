-- The text fit gate's slot test and coverage ratchet (no screen needed; seconds).
-- SLOTS: every kit call in Wuber/ with a literal key gets its box from the call: T.Pill(parent, W.L["..."], style, w, h),
-- T.MainButton(parent, W.L["..."]) (the window's width less the main button's sides) and T.Segmented's choices
-- ({ label = W.L["..."] } with the width and height of the call; opts.byLabel: the words share the width). The width and
-- height are read from the call: a number, or a name the file sets (local NAME = ..., XMod.INNER, T.MAIN.h). A call whose
-- box cannot be read that way is not a slot (the coverage count below has it). Before the kit's fit rule (the design's
-- group 1) the box is the typed width; the label's room is the pill's width less its height (T.Pill's side padding).
-- For each of the nine languages the translation (the client's own W.L, so a missing line is the English) is measured
-- with the fake game's metrics (tools/preview/textlayout.lua, the font the kit gives that language and that size) and the
-- languages pass's margin (8% Latin, 15% the stand-in fonts: tools/layout-check.lua FitKnown.STRETCH): one line, or two
-- where the pill is 34 high or more. A slot that does not fit is a failure, unless tests/locale/fit_known.lua lists it
-- (slots[locale]["<file> | <key>"]); a listed slot that fits FAILS ("now fits: take it off the list").
-- COVERAGE: the keys of the language files that are not drawn in the layout sweep (fit_coverage.txt's "drawn" lines),
-- not in a slot and not only used by a self-sizing kind (a tooltip, a chat line, a paragraph, a row) are counted; the
-- count may only fall (fit_coverage.txt's "count" line).
-- WUBER_FIT_SEED=<file>: also writes every failing slot as a fit_known.lua line there (to seed the list; read them first).
-- Regenerate the drawn keys (after a sweep that shows new screens):
--   lua5.1 tools/layout-check.lua --quick --collect-labels tests/out/fit-labels.lua
--   WUBER_FIT_LABELS=tests/out/fit-labels.lua lua5.1 tests/run.lua "text fit coverage"   (writes fit_coverage.txt)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local root = H.root

local FitKnown = assert(loadfile(root .. "/tools/layout-check.lua"))("--fit-lib")
local KNOWN = dofile(root .. "/tests/locale/fit_known.lua")
local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local COVERAGE = root .. "/tests/locale/fit_coverage.txt"

local function readAll(path)
	local fh = io.open(path, "rb")
	if not fh then return nil end
	local s = fh:read("*a")
	fh:close()
	return s
end

-- the Wuber files of the TOC (paths under Wuber/, "/" separators)
local function wuberFiles()
	local toc = assert(readAll(root .. "/Wuber/Wuber.toc"), "Wuber.toc")
	local out = {}
	for line in toc:gmatch("[^\r\n]+") do
		local p = line:match("^%s*([^#%s][^\r\n]-%.lua)%s*$")
		if p then out[#out + 1] = (p:gsub("\\", "/")) end
	end
	return out
end

-- the arguments of a call whose "(" is at position i: a list of the top-level argument texts, and the position after ")"
local function callArgs(src, i)
	local args, depth, start, j = {}, 0, i + 1, i + 1
	while j <= #src do
		local ch = src:sub(j, j)
		if ch == '"' or ch == "'" then
			local k = j + 1
			while k <= #src do
				local c2 = src:sub(k, k)
				if c2 == "\\" then k = k + 1 elseif c2 == ch then break end
				k = k + 1
			end
			j = k
		elseif ch == "-" and src:sub(j, j + 1) == "--" then
			local e = src:find("\n", j, true) or #src
			j = e
		elseif ch == "(" or ch == "{" or ch == "[" then depth = depth + 1
		elseif ch == ")" or ch == "}" or ch == "]" then
			if depth == 0 then
				args[#args + 1] = src:sub(start, j - 1)
				return args, j + 1
			end
			depth = depth - 1
		elseif ch == "," and depth == 0 then
			args[#args + 1] = src:sub(start, j - 1)
			start = j + 1
		end
		j = j + 1
	end
	return nil
end

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local function unquote(q) local f = loadstring("return " .. q) return f and f() end
-- a literal key: W.L["..."] -> key, text key; W.LC("ctx", "...") -> "ctx: ...", the English
local function literalKey(a)
	a = trim(a or "")
	local q = a:match('^W%.L%[%s*("[^"]*")%s*%]$')
	if q then return unquote(q), "L" end
	local c, t = a:match('^W%.LC%(%s*("[^"]*")%s*,%s*("[^"]*")%s*%)$')
	if c then return unquote(c) .. ": " .. unquote(t), "LC", unquote(c), unquote(t) end
	return nil
end

-- the value of a width or height expression in a file, on a loaded client (nil when it cannot be read)
local function evaluator(src, W)
	local MODS = {}
	for name, mod in src:gmatch('local%s+([%w_]+)%s*=%s*W%.Mod%(%s*"([^"]+)"%s*%)') do MODS[name] = mod end
	local cache, env = {}, nil
	local function value(expr, depth)
		if depth > 6 then return nil end
		local f = loadstring("return " .. expr)
		if not f then return nil end
		setfenv(f, env(depth))
		local okE, v = pcall(f)
		if okE then return v end
		return nil
	end
	env = function(depth)
		return setmetatable({}, { __index = function(_, name)
			if name == "math" then return math end
			if name == "T" then return W.Theme end
			if MODS[name] then return W.Mod(MODS[name]) end
			if cache[name] ~= nil then return cache[name] end
			-- a name the file assigns again (NAME = ..., A, NAME = ...) is worked out at run time (measured): not a typed box
			for lhs in src:gmatch("\n%s*([%w_,%s]-)%s*=[^=]") do
				if not lhs:find("^local") then
					for n in lhs:gmatch("[%w_]+") do if n == name then error("computed " .. name) end end
				end
			end
			-- local A, NAME, B = x, y, z (the first such line in the file)
			for names, rhs in src:gmatch("\n%s*local%s+([%w_,%s]-)%s*=%s*([^\n]+)") do
				local list, idx = {}, nil
				for n in names:gmatch("[%w_]+") do list[#list + 1] = n if n == name then idx = #list end end
				if idx then
					rhs = rhs:gsub("%s*%-%-.*$", "")
					local parts = callArgs("(" .. rhs .. ")", 1)
					local part = parts and parts[idx]
					local v = part and value(part, depth + 1)
					cache[name] = v
					return v
				end
			end
			error("unknown " .. name)
		end })
	end
	return function(expr) local v = value(expr, 0) return type(v) == "number" and v or nil end
end

-- the pill's label size and weight (Theme/Widgets.lua pillText)
local function pillText(h)
	if h >= 48 then return "heading", "bold" end
	if h >= 36 then return "body", "medium" end
	return "sub", "medium"
end

-- every slot: { file, line, key, kind, w, h, size, weight, room, lines, share = { keys } (byLabel), english }
-- and the keys of calls that hold a literal key but whose box could not be read (unsized)
local function scan(W)
	local slots, unsized = {}, {}
	local T = W.Theme
	local KitMod = W.Mod("UI.Kit")
	local winW = (type(KitMod) == "table" and tonumber(KitMod.WIN_W)) or 360
	for _, rel in ipairs(wuberFiles()) do
		if rel:find("^UI/") or rel:find("^Drive/") then
			local src = readAll(root .. "/Wuber/" .. rel)
			if src then
				local ev = evaluator(src, W)
				local function lineAt(p) local n = 1 for _ in src:sub(1, p):gmatch("\n") do n = n + 1 end return n end
				local function add(key, english, kind, w, h, pos, extra)
					local line = lineAt(pos)
					-- (a box with no room of its own, as the square Cancel at the main button's height, is sized later: not a typed box)
					if not (w and h) or w - h < 8 then unsized[key] = true return end
					local size, weight = pillText(h)
					local s = { file = rel, line = line, key = key, english = english, kind = kind, w = w, h = h, size = size, weight = weight,
						room = w - h, lines = h >= 34 and 2 or 1 }
					for k, v in pairs(extra or {}) do s[k] = v end
					slots[#slots + 1] = s
				end
				for pos in src:gmatch("()T%.Pill%(") do
					local a = callArgs(src, pos + 6)
					local key, how, _, text = literalKey(a and a[2])
					if key then add(key, how == "LC" and text or key, "pill", ev(a[4] or ""), ev(a[5] or ""), pos) end
				end
				for pos in src:gmatch("()T%.MainButton%(") do
					local a = callArgs(src, pos + 12)
					local key, how, _, text = literalKey(a and a[2])
					if key then add(key, how == "LC" and text or key, "main", winW - 2 * T.MAIN.side, T.MAIN.h, pos, { size = "body", weight = "bold" }) end
				end
				for pos in src:gmatch("()T%.Segmented%(") do
					local a = callArgs(src, pos + 11)
					if a and a[2] then
						local keys = {}
						for q in a[2]:gmatch('label%s*=%s*W%.L%[%s*("[^"]*")%s*%]') do keys[#keys + 1] = unquote(q) end
						local width, height = ev(a[5] or ""), ev(a[6] or "")
						local byLabel = a[7] and a[7]:find("byLabel%s*=%s*true") ~= nil
						if #keys > 0 then
							if not (width and height) then
								for _, k in ipairs(keys) do unsized[k] = true end
							else
								local ph = height - 4
								for _, k in ipairs(keys) do
									local bw = (width - 4) / #keys
									add(k, k, byLabel and "segments" or "segment", bw, ph, pos, byLabel and { share = keys, total = width - 4 } or nil)
								end
							end
						end
					end
				end
			end
		end
	end
	return slots, unsized
end

local clients = {}
local function client(loc)
	local id = loc or "enUS"
	if clients[id] then return clients[id] end
	local w = T.newWorld()
	local c = w:addClient("Fitter", { spot = "Orgrimmar", class = "WARLOCK", money = 100000, locale = loc, languageOn = loc ~= nil, allowMissing = not T.HAVE_UI })
	w:advance(1)
	clients[id] = { w = w, c = c, W = c.W }
	return clients[id]
end

local TL = dofile(root .. "/tools/preview/textlayout.lua")
-- the words of a key on a client, and its font there
local function words(W, s)
	if s.key:find(": ", 1, true) and s.english ~= s.key then return W.LC(s.key:match("^(.-): "), s.english) end
	return W.L[s.key]
end
local fontCache = {}
local function fontOf(loc, W, size, weight)
	local k = loc .. size .. weight
	if not fontCache[k] then
		local fs = W.Theme.Text(client(loc).c.env.UIParent, size, "white", "CENTER", weight)
		local path, px = fs:GetFont()
		fontCache[k] = { path, px }
	end
	return fontCache[k][1], fontCache[k][2]
end

-- does a slot's translation fit on this client? true, or false and what it needs
local function fits(loc, W, s)
	local path, px = fontOf(loc, W, s.size, s.weight)
	TL.STRETCH = 1 + (FitKnown.STRETCH[loc] or 0) / 100
	local text = words(W, s)
	local okF, why
	if s.share then
		local sum = 0
		for _, k in ipairs(s.share) do sum = sum + TL.width(path, px, W.L[k]) + s.h + 2 end
		okF = sum <= s.total + 0.5
		why = ("the %d segments need %.0f of %.0f"):format(#s.share, sum, s.total)
	else
		local lay = TL.layout(path, px, text, { width = s.room, wrap = s.lines > 1, maxLines = s.lines })
		okF = not lay.truncated
		why = ('"%s" needs %.0f, room %.0f x %d line(s)'):format(text, TL.width(path, px, text), s.room, s.lines)
	end
	TL.STRETCH = 1
	return okF, why
end

-- drop the clients and fonts made so far (a test that measures makes its own; a client lives for one test)
local function forget()
	for _, cl in pairs(clients) do if T.clean then pcall(T.clean, cl.w) end end
	clients, fontCache = {}, {}
end

local function slotKey(s) return s.file .. " | " .. s.key end

local scanned
local function slotsOnce()
	if not scanned then
		local cl = client(nil)
		-- (UIParent of that client for T.Text)
		local slots, unsized = scan(cl.W)
		scanned = { slots = slots, unsized = unsized }
	end
	return scanned
end

test("text fit slots: the scan finds the kit's slots with their typed boxes (Skip tips 90x28, Reset to default 150x34, a main button)", function()
	local sc = slotsOnce()
	local by = {}
	for _, s in ipairs(sc.slots) do by[slotKey(s)] = s end
	local skip = by["UI/Coach.lua | Skip tips"]
	ok(skip, "the Coach's Skip tips pill is a slot")
	eq(skip and skip.w, 90, "Skip tips width") eq(skip and skip.h, 28, "Skip tips height") eq(skip and skip.lines, 1, "one line under 34 high")
	local reset = by["UI/Driver/Messages.lua | Reset to default"]
	ok(reset, "Messages' Reset to default pill is a slot")
	eq(reset and reset.w, 150, "Reset width") eq(reset and reset.lines, 2, "two lines at 34 high")
	ok(by["UI/Rider/Confirm.lua | Request summon"] and by["UI/Rider/Confirm.lua | Request summon"].kind == "main", "Request summon is a main button slot")
	ok(#sc.slots >= 60, "at least 60 slots, got " .. #sc.slots)
end)

test("text fit slots: a pill is measured at its largest size, not its typed width (the German words in the Coach's 90-wide Skip tips)", function()
	local sc = slotsOnce()
	local skip
	for _, s in ipairs(sc.slots) do if slotKey(s) == "UI/Coach.lua | Skip tips" then skip = s end end
	ok(skip, "the Coach's Skip tips pill is a slot")
	if not skip then return end
	local okF, why = fits("deDE", client("deDE").W, skip)
	-- (a client lives for one test: the next test makes its own)
	forget()
	ok(okF, "deDE Skip tips fits the pill at its largest size: " .. tostring(why))
end)

test("text fit slots: every slot fits in the nine languages with the margin, or is on the known list (and still fails)", function()
	local sc = slotsOnce()
	local bad, seed = {}, {}
	local known = KNOWN.slots or {}
	local present = {}
	for _, s in ipairs(sc.slots) do present[slotKey(s)] = true end
	for _, loc in ipairs(NINE) do
		local W = client(loc).W
		local failing = {}
		for _, s in ipairs(sc.slots) do
			local okF, why = fits(loc, W, s)
			local k = slotKey(s)
			if not okF then
				if not failing[k] then failing[k] = why end
			end
		end
		local list = known[loc] or {}
		for k, why in pairs(failing) do
			seed[#seed + 1] = ("\t\t[%q] = %q,"):format(k, loc .. ": " .. why)
			if not list[k] then bad[#bad + 1] = loc .. " | " .. k .. " | does not fit: " .. why end
		end
		for k in pairs(list) do
			if not present[k] then bad[#bad + 1] = loc .. " | " .. k .. " | on the known list but no such slot (moved or renamed: fix the key)"
			elseif not failing[k] then bad[#bad + 1] = loc .. " | " .. k .. " | " .. FitKnown.NOW_FITS .. " (tests/locale/fit_known.lua slots)" end
		end
	end
	local seedFile = os.getenv("WUBER_FIT_SEED")
	if seedFile and seedFile ~= "" then
		table.sort(seed)
		local fh = io.open(seedFile, "wb")
		if fh then fh:write(table.concat(seed, "\n") .. "\n") fh:close() end
	end
	table.sort(bad)
	eq(#bad, 0, "slots:\n  " .. table.concat(bad, "\n  "))
end)

---------------------------------------------------------------------------
-- The coverage ratchet
---------------------------------------------------------------------------

-- every key of the language files (translated or not yet: "-- L[...]")
local function allKeys()
	local src = assert(readAll(root .. "/Wuber/Locales/deDE.lua"), "Wuber/Locales/deDE.lua")
	local keys, n = {}, 0
	for q in src:gmatch('\n%s*%-?%-?%s*L%[("[^\n]-")%]%s*=') do
		local k = unquote(q)
		if k and not keys[k] then keys[k] = true n = n + 1 end
	end
	return keys, n
end

-- self-sizing: every use of the key in Wuber/ is a tooltip, a chat line, a paragraph or a row
local SELF = { "Tip", "Tooltip", "AddLine", "AddDoubleLine", "Print", "print", "Chat", "Whisper", "Say", "Para", "Lines%(", "Row", "row", "Toast", "toast", "Lf%(" }
local function selfSizing()
	local uses = {}
	for _, rel in ipairs(wuberFiles()) do
		if not rel:find("^Locales/") then
			local src = readAll(root .. "/Wuber/" .. rel) or ""
			for line in src:gmatch("[^\n]+") do
				if line:find('W%.L[fC]?[%[%(]') then
					local selfLine = false
					for _, p in ipairs(SELF) do if line:find(p) then selfLine = true break end end
					for q in line:gmatch('W%.Lf?%[?%(?%s*("[^"]*")') do
						local k = unquote(q)
						if k then
							local u = uses[k] or { all = 0, self = 0 }
							u.all = u.all + 1
							if selfLine then u.self = u.self + 1 end
							uses[k] = u
						end
					end
				end
			end
		end
	end
	local out = {}
	for k, u in pairs(uses) do if u.all > 0 and u.self == u.all then out[k] = true end end
	return out
end

local function patternOf(key)
	local p = key:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	p = p:gsub("%%%%%%%%", "%%"):gsub("%%%%[%d%$]*[%-%d%.]*[sdif]", ".-")
	return "^" .. p .. "$"
end

local function readCoverage()
	local s = readAll(COVERAGE)
	if not s then return nil end
	local cov = { drawn = {}, count = nil }
	for line in s:gmatch("[^\r\n]+") do
		local k, v = line:match("^(%a+)\t(.*)$")
		if k == "count" then cov.count = tonumber(v)
		elseif k == "drawn" then cov.drawn[v] = true end
	end
	return cov
end

test("text fit coverage: keys neither drawn in the sweep, nor in a slot, nor self-sizing may only fall (fit_coverage.txt)", function()
	local keys, nKeys = allKeys()
	local sc = slotsOnce()
	local inSlot = {}
	for _, s in ipairs(sc.slots) do inSlot[s.key] = true end
	local selfK = selfSizing()
	local cov = readCoverage() or { drawn = {} }
	local labels = os.getenv("WUBER_FIT_LABELS")
	if labels and labels ~= "" then
		-- regenerate the drawn keys from a --collect-labels file, then write fit_coverage.txt with the new count
		local rows = dofile(labels)
		local texts = {}
		for _, r in ipairs(rows) do texts[#texts + 1] = (tostring(r.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
		cov.drawn = {}
		for k in pairs(keys) do
			local pat = patternOf(k)
			for _, t in ipairs(texts) do
				if t == k or t:find(pat) then cov.drawn[k] = true break end
			end
		end
	end
	local uncovered, n = {}, 0
	for k in pairs(keys) do
		if not (cov.drawn[k] or inSlot[k] or selfK[k]) then n = n + 1 uncovered[#uncovered + 1] = k end
	end
	if labels and labels ~= "" then
		local drawn = {}
		for k in pairs(cov.drawn) do drawn[#drawn + 1] = k end
		table.sort(drawn)
		local fh = assert(io.open(COVERAGE, "wb"))
		fh:write("# The text fit gate's coverage ratchet (tests/locale/fit_slots_test.lua): the number of keys of the language files that are not\n")
		fh:write("# drawn in the layout sweep, not in a slot and not only used by a self-sizing kind (tooltip, chat line, paragraph, row).\n")
		fh:write("# The test fails when the count rises. Lower it when it falls. \"drawn\" lines: the keys the English sweep drew (written by\n")
		fh:write("# WUBER_FIT_LABELS=<a layout-check --collect-labels file> lua5.1 tests/run.lua \"text fit coverage\"). " .. nKeys .. " keys in all.\n")
		fh:write("count\t" .. n .. "\n")
		for _, k in ipairs(drawn) do fh:write("drawn\t" .. k:gsub("[\r\n\t]", " ") .. "\n") end
		fh:close()
		cov.count = n
	end
	ok(cov.count, "tests/locale/fit_coverage.txt has a count line")
	table.sort(uncovered)
	ok(n <= (cov.count or -1), ("%d keys are not covered, the ratchet says at most %d: a new key outside the sweep, the slots and the self-sizing kinds; show it on a shot or in a slot (first ones: %s)")
		:format(n, cov.count or -1, table.concat({ unpack(uncovered, 1, math.min(8, #uncovered)) }, " | ")))
	if n < (cov.count or 0) then print(("text fit coverage: %d keys uncovered, the file says %d: lower its count line to %d"):format(n, cov.count, n)) end
end)

for _, cl in pairs(clients) do if T.clean then pcall(T.clean, cl.w) end end
