-- The text fit gate's slot test and coverage ratchet (no screen needed; seconds).
-- SLOTS: every kit call in Wuber/ with a literal key gets its box from the call: T.Pill(parent, W.L["..."], style, w, h),
-- T.MainButton(parent, W.L["..."]) (the window's width less the main button's sides) and T.Segmented's choices
-- ({ label = W.L["..."] } with the width and height of the call; opts.byLabel: the words share the width). The width and
-- height are read from the call: a number, or a name the file sets (local NAME = ..., XMod.INNER, T.MAIN.h). A call whose
-- box cannot be read that way is not a slot (the coverage count below has it). Each slot is measured at the box's LARGEST
-- size by the kit's rule (T.Box/T.Fit in Theme/Tokens.lua; scanSource below says how it is read): a pill grows from its
-- typed width up to its parent's width less T.FIT.side each side and never past the parent's edge on the side it grows to;
-- a pill the kit never grows (reserved for a secure overlay, leaned on, pinned at both sides, sized later by its caller),
-- a main button and a segment keep their typed width; the words may shrink to the kit's floor (80%, never under the drawn
-- 9). The label's room is that width less the pill's height (T.Pill's side padding). English is not measured here.
-- For each of the nine languages the translation (the client's own W.L, so a missing line is the English) is measured
-- with the fake game's metrics (tools/preview/textlayout.lua, the font the kit gives that language and that size) and the
-- languages pass's margin (8% Latin, 15% the stand-in fonts: tools/layout-check.lua FitKnown.STRETCH): one line, or two
-- where the pill is 34 high or more, at the shrink floor at the least. A slot that does not fit is a failure, unless tests/locale/fit_known.lua lists it
-- (slots[locale]["<file> | <key>"]); a listed slot that fits FAILS ("now fits: take it off the list").
-- COVERAGE: the keys of the language files that are not drawn in the layout sweep (fit_coverage.txt's "drawn" lines),
-- not in a slot and not only used by a self-sizing kind (a tooltip, a chat line, a paragraph, a row) are counted; the
-- count may only fall (fit_coverage.txt's "count" line). While version 3 is built, the unused data half of a page's file is not
-- read for "only used by" (skipDataHalves below says when, and what ends it). A drawn paragraph joined from several keys by a blank line (the
-- What's new card's lines) draws each of them.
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

-- (the kit's largest size) the name a pill is kept in on its line: "v.open = T.Pill(" -> "v.open" (nil when none)
local function pillVar(src, pos)
	local before = src:sub(1, pos - 1):match("([^\n]*)$") or ""
	return before:match("([%w_%.]+)%s*=%s*$")
end
local function esc(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
-- every "<name>:SetPoint(...)" of a file: { who = name, a = { its argument texts } }
local function setPoints(src)
	local out = {}
	for who, pos in src:gmatch("([%w_%.]+):SetPoint()%(") do
		local a = callArgs(src, pos)
		if a then out[#out + 1] = { who = who, a = a } end
	end
	return out
end
-- a pill the kit never grows, and why (nil: it grows up to its largest size, T.Box in Theme.Tokens):
-- "reserved": T.Reserve'd, or registered with UI.Share (reserved there): a secure overlay lies on it; measured at its typed
--   size (the reserved size is decided in the game and is never smaller), but for one that is a part of a column's row (col:Row({ ... })):
--   nothing is placed off it by hand there, so T.Reserve widens it for its widest words; "secure": the Request and Cancel overlays' pills
--   (scr.request, scr.cancel of a Ride screen: UI.Secure's overlayTarget); "sized": its caller sets its width later (the box
--   keeps that number); "leaned": another frame of its parent is placed off it (a row: frozen; its own parts, var.x, are
--   not: the kit looks only at the parent's frames); "pinned": anchored on its left and right.
--   T.GrowPill(pill), or T.Box(pill.label, pill, { ..., flow = true }) (the frames placed off it follow its edge), frees a
--   pill of the last three.
-- A pill that takes another frame's width (followsWidth) is not measured here at all: its typed width is never drawn.
local function fixedWhy(rel, src, var, pts)
	if not var then return nil end
	local v = "%f[%w_%.]" .. esc(var)
	local row = src:match(":Row%(({[^{}]-" .. v .. "%f[^%w_%.][^{}]*})")
	if row and src:find("T%.Reserve%(%s*" .. esc(var) .. "%s*,") then return nil end
	if src:find("T%.Reserve%(%s*" .. esc(var) .. "%s*[,%)]") or (src:find("T%.Reserve%(") and src:find("{%s*" .. esc(var) .. "%s*,%s*{")) then return "reserved" end
	if src:find("Share%.Register%s*,%s*" .. esc(var) .. "%s*,") or src:find("Share%.Register%(%s*" .. esc(var) .. "%s*,") then return "reserved" end
	if rel:find("^UI/Rider/") and (var == "s.request" or var == "s.cancel") then return "secure" end
	local free = src:find("T%.GrowPill%(%s*" .. esc(var) .. "%s*%)") ~= nil
		or src:find("T%.Box%(%s*" .. esc(var) .. "%.label%s*,%s*" .. esc(var) .. "%s*,%s*{[^}]-flow%s*=%s*true") ~= nil
	if free then return nil end
	if src:find(v .. ":SetWidth%(") or src:find(v .. ":SetSize%(") then return "sized" end
	local left, right = false, false
	for _, p in ipairs(pts) do
		if p.who == var then
			local pt = trim(p.a[1] or "")
			if pt:find("LEFT") then left = true end
			if pt:find("RIGHT") then right = true end
		elseif trim(p.a[2] or "") == var and not tostring(p.who or ""):find("^" .. esc(var) .. "%.") then
			return "leaned"
		end
	end
	if left and right then return "pinned" end
	return nil
end
-- a pill given the width another frame has at that moment (pill:SetWidth(other:GetWidth())): the number typed in its call is never
-- drawn and the real one cannot be read from the source, so it is no slot; a test that builds its page measures its words
-- (the raid controls' Warlocks pill, which has Advertise's width: tests/v3_cut/driver_moves_test.lua)
local function followsWidth(src, var)
	return var ~= nil and src:find("%f[%w_%.]" .. esc(var) .. ":SetWidth%(%s*[%w_%.]+:GetWidth%(%)%s*%)") ~= nil
end
-- how far the pill's edge on its anchor's side stands from its parent's same edge, and that side ("LEFT"/"RIGHT"),
-- followed through sibling pills of the file (widths: their typed widths); nil when it cannot be read
local function edgeGap(var, parent, pts, widths, ev, depth)
	if depth > 4 or not var then return nil end
	for _, p in ipairs(pts) do
		if p.who == var then
			local pt = unquote(trim(p.a[1] or "")) or ""
			local side = pt:find("RIGHT") and "RIGHT" or (pt:find("LEFT") and "LEFT") or nil
			if not side or #p.a < 3 then return nil end
			local rel, rp = trim(p.a[2] or ""), unquote(trim(p.a[3] or "")) or ""
			local x = #p.a >= 4 and ev(p.a[4]) or 0
			if not x then return nil end
			local off = side == "RIGHT" and -x or x
			if rel == parent and rp:find(side) then return off, side end
			local other = side == "RIGHT" and "LEFT" or "RIGHT"
			if widths[rel] and rp:find(other) then
				local g, s2 = edgeGap(rel, parent, pts, widths, ev, depth + 1)
				if g and s2 == side then return g + widths[rel] + off, side end
			end
			return nil
		end
	end
	return nil
end
-- the width of a pill's parent: the file's own "<parent>:SetWidth(n)" or ":SetSize(n, ...)", else the window's pane
local function parentWidth(src, parent, ev, winW)
	if parent ~= "" then
		for pos in src:gmatch("%f[%w_%.]" .. esc(parent) .. ":SetWidth()%(") do
			local a = callArgs(src, pos)
			local n = a and ev(a[1])
			if n then return n end
		end
		for pos in src:gmatch("%f[%w_%.]" .. esc(parent) .. ":SetSize()%(") do
			local a = callArgs(src, pos)
			local n = a and ev(a[1])
			if n then return n end
		end
	end
	return winW
end

-- the slots of one file's source: { file, line, key, kind, w, h, pad, size, weight, room (typed), maxW (the kit's largest
-- width), how (why it is that size), lines, share = { keys } (byLabel), total, totalMax, english }, and the keys of calls
-- that hold a literal key but whose box could not be read (unsized). The largest size follows the kit (T.Box, Theme.Tokens):
-- a pill grows from its typed width up to its parent's width less T.FIT.side each side, and never past the parent's edge
-- on the side it grows to (its anchor's side, read through sibling pills of the file); a fixed pill (fixedWhy) keeps its
-- typed width; a main button is anchored at both sides (it wraps, never grows); a segment never grows (grow = false); a
-- byLabel set grows to hold its words, here up to its parent's inner width. Not read statically: a parent the file does
-- not size (taken as the window's pane, WIN_W) and an anchor chain the file does not show (taken as the parent's inner width).
local function scanSource(rel, src, W, slots, unsized)
	local T = W.Theme
	local KitMod = W.Mod("UI.Kit")
	local winW = (type(KitMod) == "table" and tonumber(KitMod.WIN_W)) or 360
	local side = (type(T.FIT) == "table" and tonumber(T.FIT.side)) or 16
	local ev = evaluator(src, W)
	local pts = setPoints(src)
	local widths = {}
	for pos in src:gmatch("()T%.Pill%(") do
		local a = callArgs(src, pos + 6)
		local var = pillVar(src, pos)
		if a and var then widths[var] = ev(a[4] or "") end
	end
	local function lineAt(p) local n = 1 for _ in src:sub(1, p):gmatch("\n") do n = n + 1 end return n end
	local function add(key, english, kind, w, h, pos, extra)
		local line = lineAt(pos)
		-- (a box with no room of its own, as the square Cancel at the main button's height, is sized later: not a typed box)
		if not (w and h) or w - h < 8 then unsized[key] = true return end
		local size, weight = pillText(h)
		local s = { file = rel, line = line, key = key, english = english, kind = kind, w = w, h = h, pad = h, size = size, weight = weight,
			room = w - h, maxW = w, how = "typed", lines = h >= 34 and 2 or 1 }
		for k, v in pairs(extra or {}) do s[k] = v end
		slots[#slots + 1] = s
	end
	for pos in src:gmatch("()T%.Pill%(") do
		local a = callArgs(src, pos + 6)
		local key, how, _, text = literalKey(a and a[2])
		if key then
			slots.calls = (slots.calls or 0) + 1
			local w, h = ev(a[4] or ""), ev(a[5] or "")
			local var = pillVar(src, pos)
			if followsWidth(src, var) then w = nil end
			local fixed = fixedWhy(rel, src, var, pts)
			local extra = { var = var, how = fixed }
			if w and not fixed then
				local parent = trim(a[1] or "")
				local pw = parentWidth(src, parent, ev, winW)
				local most = pw - 2 * side
				local gap = edgeGap(var, parent, pts, widths, ev, 0)
				if gap then most = math.min(most, pw - gap - side) end
				extra.maxW, extra.how = math.max(w, most), "grows"
			end
			add(key, how == "LC" and text or key, "pill", w, h, pos, extra)
		end
	end
	for pos in src:gmatch("()T%.MainButton%(") do
		local a = callArgs(src, pos + 12)
		local key, how, _, text = literalKey(a and a[2])
		if key then slots.calls = (slots.calls or 0) + 1 end
		if key then add(key, how == "LC" and text or key, "main", winW - 2 * T.MAIN.side, T.MAIN.h, pos, { size = "body", weight = "bold", how = "pinned" }) end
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
					local inner = parentWidth(src, trim(a[1] or ""), ev, winW) - 2 * side
					for _, k in ipairs(keys) do
						local bw = (width - 4) / #keys
						add(k, k, byLabel and "segments" or "segment", bw, ph, pos,
							byLabel and { share = keys, total = width - 4, totalMax = math.max(width, inner) - 4, how = "grows" } or { how = "kept" })
					end
				end
			end
		end
	end
end

local function scan(W)
	local slots, unsized = {}, {}
	for _, rel in ipairs(wuberFiles()) do
		if rel:find("^UI/") or rel:find("^Drive/") then
			local src = readAll(root .. "/Wuber/" .. rel)
			if src then scanSource(rel, src, W, slots, unsized) end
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
-- the font the kit gives a label of size/weight on that client: at its own size, or (low) at the kit's shrink floor
-- (T.Fit: 80% of the size, never under the drawn 9; T.SetFont snaps it to the scale)
local function fontOf(loc, W, size, weight, low)
	local k = loc .. size .. weight .. (low and "low" or "")
	if not fontCache[k] then
		local T2 = W.Theme
		local fs = T2.Text(client(loc).c.env.UIParent, size, "white", "CENTER", weight)
		if low then
			local base = tonumber(fs.wuberBase) or 12
			local floor = fs.wuberMin or math.max(T2.DrawnSize(8) >= 9 and 8 or 9, math.floor(base * 0.8))
			T2.SetFont(fs, floor, weight)
		end
		local path, px = fs:GetFont()
		fontCache[k] = { path, px }
	end
	return fontCache[k][1], fontCache[k][2]
end

-- does a slot's translation fit on this client at the kit's largest size of its box, at the shrink floor at the least?
-- true, or false and what it needs
local function fits(loc, W, s)
	local path, px = fontOf(loc, W, s.size, s.weight)
	local lowPath, lowPx = fontOf(loc, W, s.size, s.weight, true)
	TL.STRETCH = 1 + (FitKnown.STRETCH[loc] or 0) / 100
	local text = words(W, s)
	local okF, why
	if s.share then
		local sum, low = 0, 0
		for _, k in ipairs(s.share) do
			sum = sum + TL.width(path, px, W.L[k]) + s.h + 2
			low = low + TL.width(lowPath, lowPx, W.L[k]) + s.h + 2
		end
		local most = s.totalMax or s.total
		okF = low <= most + 0.5
		why = ("the %d segments need %.0f (%.0f at the smallest size) of %.0f at the largest"):format(#s.share, sum, low, most)
	else
		local room = (s.maxW or s.w) - (s.pad or s.h)
		local lay = TL.layout(lowPath, lowPx, text, { width = room, wrap = s.lines > 1, maxLines = s.lines })
		okF = not lay.truncated
		why = ('"%s" needs %.0f (%.0f at the smallest size), room %.0f x %d line(s) at the largest (%s)'):format(text, TL.width(path, px, text),
			TL.width(lowPath, lowPx, text), room, s.lines, s.how or "typed")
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

test("text fit slots: the scan finds the kit's slots with their typed boxes (Stop 90x28, Reset to default 150x34, a main button)", function()
	local sc = slotsOnce()
	local by = {}
	for _, s in ipairs(sc.slots) do by[slotKey(s)] = s end
	-- (3.0.0: the pills of the guide and of the flight map card take their words from Mod.Data, so they are no typed slots)
	local stop = by["UI/Settings/ThemePicker.lua | Stop"]
	ok(stop, "the theme picker's Stop pill is a slot")
	eq(stop and stop.w, 90, "Stop width") eq(stop and stop.h, 28, "Stop height") eq(stop and stop.lines, 1, "one line under 34 high")
	local reset = by["UI/Driver/Messages.lua | Reset to default"]
	ok(reset, "Messages' Reset to default pill is a slot")
	eq(reset and reset.w, 150, "Reset width") eq(reset and reset.lines, 2, "two lines at 34 high")
	ok(by["UI/Rider/Confirm.lua | Summon me"] and by["UI/Rider/Confirm.lua | Summon me"].kind == "main", "Summon me is a main button slot")
	-- The scan is not blind: it reads every pill and main button that has its words in the call, counted here by the plain text of the files.
	-- (3.0.0: 2.9 had 116 slots. Version 3's pages say their buttons' words as data, and such a word is no slot: it has to be on a shot of
	-- the sweep, or it counts as not covered below. So the number of slots says nothing any more, but no call may be missed.)
	local calls = 0
	for _, rel in ipairs(wuberFiles()) do
		if rel:find("^UI/") or rel:find("^Drive/") then
			local src = readAll(root .. "/Wuber/" .. rel) or ""
			for _, call in ipairs({ "T%.Pill%(", "T%.MainButton%(" }) do
				for _ in src:gmatch(call .. "[^,\n]*,%s*W%.LC?[%[%(]%s*\"") do calls = calls + 1 end
			end
		end
	end
	eq(sc.slots.calls, calls, "pills and main buttons read")
	ok(#sc.slots > calls / 2, ("most of the %d calls have a box that can be read, got %d slots"):format(calls, #sc.slots))
	-- the scan misses none: each pill typed on one line with its words and its two numbers is a slot, whatever else is one
	-- (3.0.0: before it "at least 60 slots" alone: the new pages take their words from Mod.Data, so fewer are typed with each page)
	ok(#sc.slots >= 24, "at least 24 slots, got " .. #sc.slots) -- (25 until the drivers' setup became one page that takes its words from Mod.Data; 28 since the cards that came by themselves are gone; 45 until Settings, Driving, Customers and the driver's sheets were drawn anew)
	local typed, missed = 0, {}
	for _, rel in ipairs(wuberFiles()) do
		if rel:find("^UI/") or rel:find("^Drive/") then
			for key, wide, high in readAll(root .. "/Wuber/" .. rel):gmatch('T%.Pill%([^\n]-,%s*W%.L%["([^"\n]*)"%],%s*"%w+",%s*(%d+),%s*(%d+)') do
				if tonumber(wide) - tonumber(high) >= 8 then
					typed = typed + 1
					if not by[rel .. " | " .. key] then missed[#missed + 1] = rel .. " | " .. key end
				end
			end
		end
	end
	eq(table.concat(missed, "; "), "", "every typed pill is a slot")
	ok(typed >= 4 and #sc.slots >= typed, "typed pills were found (" .. typed .. " of " .. #sc.slots .. " slots)")
end)

test("text fit slots: a pill is measured at its largest size, not its typed width (German words that need more than was typed)", function()
	local sc = slotsOnce()
	local W, seen = client("deDE").W, 0
	for _, s in ipairs(sc.slots) do
		if s.how == "grows" and not s.share and s.maxW > s.w and not fits("deDE", W, setmetatable({ maxW = s.w }, { __index = s })) then
			if fits("deDE", W, s) then seen = seen + 1 end
		end
	end
	-- (a client lives for one test: the next test makes its own)
	forget()
	ok(seen > 0, "some pill of the addon holds its German words only at its largest size")
end)

test("text fit slots: the largest size, read from a source the way the kit sizes boxes: a free pill grows to its parent's edge, a leaned, reserved or pinned one keeps its typed width", function()
	local src = "\n" .. table.concat({
		'local host = CreateFrame("Frame", nil, UIParent)',
		'host:SetSize(300, 100)',
		'local a = T.Pill(host, W.L["Skip tips"], "ghost", 90, 28)',
		'a:SetPoint("RIGHT", host, "RIGHT", -12, 0)',
		'local b = T.Pill(host, W.L["Skip tips"], "ghost", 90, 28)',
		'b:SetPoint("RIGHT", a, "LEFT", -4, 0)',
		'local c = T.Pill(host, W.L["Skip tips"], "ghost", 90, 28)',
		'T.Reserve(c, { W.L["Skip tips"] })',
		'local d = T.Pill(host, W.L["Skip tips"], "ghost", 90, 28)',
		'd:SetPoint("LEFT", host, "LEFT", 10, 0)',
		'd:SetPoint("RIGHT", host, "RIGHT", -10, 0)',
		'local e = T.Pill(host, W.L["Skip tips"], "ghost", 90, 28)',
		'local f = T.Pill(host, W.L["Warlocks"], "ghost", 90, 28)',
		'f:SetWidth(a:GetWidth())',
		'local g = T.Pill(host, W.L["Advertise"], "ghost", 90, 28)',
		'g:SetWidth(120)',
		'local h = T.Pill(host, W.L["Skip tips"], "ghost", 90, 28)',
		'T.Reserve(h, { W.L["Skip tips"] })',
		'host.line = col:Row({ e, h }, { breaks = true })',
	}, "\n")
	local slots, unsized = {}, {}
	scanSource("UI/Synthetic.lua", src, client(nil).W, slots, unsized)
	local by = {}
	for _, s in ipairs(slots) do by[s.var] = s end
	eq(#slots, 7, "seven slots")
	-- f: its width is another pill's, read while the page is built: its typed 90 is never drawn, so it is no slot
	eq(by.f, nil, "f (another pill's width) is not a slot") eq(unsized["Warlocks"], true, "its key is one whose box cannot be read")
	eq(by.g and by.g.how, "sized", "g is given a number later") eq(by.g and by.g.maxW, 90, "g is measured at its typed 90")
	-- a: b is placed off it (a row: the kit never grows it); b grows left from a, up to the parent's left edge less 16
	eq(by.a and by.a.how, "leaned", "a is leaned on") eq(by.a and by.a.maxW, 90, "a keeps 90")
	eq(by.b and by.b.how, "grows", "b grows") eq(by.b and by.b.maxW, 300 - (12 + 90 + 4) - 16, "b: to the parent's left edge less 16")
	eq(by.c and by.c.how, "reserved", "c is reserved (a secure overlay's pill)") eq(by.c and by.c.maxW, 90, "c keeps 90")
	eq(by.h and by.h.how, "grows", "h is reserved too, but a part of a column's row: it is widened for its words") eq(by.h and by.h.maxW, 300 - 2 * 16, "h: the parent's inner width")
	eq(by.d and by.d.how, "pinned", "d is anchored at both sides") eq(by.d and by.d.maxW, 90, "d keeps 90")
	eq(by.e and by.e.maxW, 300 - 2 * 16, "e: the parent's inner width")
	-- the German words (about 128 wide) do not fit 90 less 28, and fit b's 178 less 28
	local W = client("deDE").W
	local okA = fits("deDE", W, by.a)
	local okB, whyB = fits("deDE", W, by.b)
	local okC = fits("deDE", W, by.c)
	forget()
	ok(not okA, "a (typed 90) does not hold the German words")
	ok(okB, "b (largest 178) holds them: " .. tostring(whyB))
	ok(not okC, "c (reserved at its typed 90) is not grown")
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

-- every key of the language files (translated or not yet: "-- L[...]"), without the retired ones under "No longer in the code"
local function allKeys()
	local src = assert(readAll(root .. "/Wuber/Locales/deDE.lua"), "Wuber/Locales/deDE.lua")
	src = src:sub(1, (src:find("-- No longer in the code", 1, true) or 0) - 1)
	local keys, n = {}, 0
	for q in src:gmatch('\n%s*%-?%-?%s*L%[("[^\n]-")%]%s*=') do
		local k = unquote(q)
		if k and not keys[k] then keys[k] = true n = n + 1 end
	end
	return keys, n
end

---------------------------------------------------------------------------
-- (version 3, while it is built) The data half of a page that nothing draws yet
---------------------------------------------------------------------------
-- A page's file gets a data half ("-- [data]" ... "-- [end]": its words and its acts, no drawing) before its new drawing is
-- made. A word that today's drawing shows as a tooltip then stands in the file twice, and nothing can say yet how the second
-- one will be shown. So those lines, and only those, are not read as a use of a word: today's drawing in the same file counts
-- as it always did, and a word that stands in a data half alone is not covered. This ends by itself, at whichever comes first:
--   the file gets its "-- [draw]" mark: every line of it counts again;
--   drawing code uses the data half without that mark: a fault, and the coverage test is red;
--   the addon's version is 3.0.0 or higher: every file that would still be skipped is a fault.

-- a line without its comment and with every quoted text emptied
local function codeOf(line)
	line = line:gsub("\\.", ""):gsub('"[^"]*"', '""'):gsub("'[^']*'", "''")
	return (line:gsub("%-%-.*$", ""))
end
-- code uses name as a word of its own (not a field, a longer word, nor the name of a field that is being set)
local function usesWord(code, name)
	for a, b in code:gmatch("()%f[%w_]" .. name .. "%f[^%w_]()") do
		local before = code:sub(1, a - 1)
		if not before:find("[%.:]$") or before:find("%.%.$") then
			if not (before:find("[{,]%s*$") and code:sub(b):find("^%s*=[^=]")) then return true end
		end
	end
	return false
end
-- code hands the whole module on (UI.Act(Mod, ...), button:Offer(offer, Mod), { mod = Mod }), or reads the field from it
local function takes(code, mod, names)
	for before, after in code:gmatch("([%w_]*%s*[%(,=]%s*)%f[%w_]" .. mod .. "%f[^%w_]()") do
		if not before:find("^type%s*%(") and not before:find("^OnTheme%s*%(") and code:sub(after):find("^%s*[,%)}]") then return mod .. " itself" end
	end
	for field in code:gmatch("%f[%w_]" .. mod .. "[%.:]([%w_]+)") do
		if names[field] then return mod .. "." .. field end
	end
	return nil
end

-- files: { { rel =, src = }, ... }; version: the TOC's. Gives the same list with the data halves nobody draws taken out, the
-- names of the files that lost lines, and the faults.
local function skipDataHalves(files, version)
	local out, skipped, faults, halves = {}, {}, {}, {}
	for i, f in ipairs(files) do
		local lines, first, last, drawn = {}, nil, nil, false
		for line in (f.src .. "\n"):gmatch("(.-)\r?\n") do
			lines[#lines + 1] = line
			if line:find("^%s*%-%- %[draw%]") then drawn = true end
			if line:find("^%-%- %[data%]") and not first then first = #lines end
			if line:find("^%-%- %[end%]") and first and not last then last = #lines end
		end
		local h = { rel = f.rel, lines = lines }
		if first and last and not drawn then
			h.first, h.last = first, last
			h.module = f.src:match('W%.Module%(%s*"([^"]+)"')
			h.names, h.locals = {}, {}
			for n = first, last do
				local code = codeOf(lines[n])
				local name = code:match("function%s+Mod[%.:]([%w_]+)")
				if name then h.names[name] = true end
				if code:find("^%s*Mod%.[%w_%.,%s]-=[^=]") then
					for field in code:match("^(.-)=[^=]"):gmatch("Mod%.([%w_]+)") do h.names[field] = true end
				end
				name = code:match("^local%s+function%s+([%w_]+)")
				if name then h.locals[name] = true
				else
					for one in (code:match("^local%s+([%w_,%s]+)") or ""):gmatch("[%w_]+") do h.locals[one] = true end
				end
			end
			skipped[#skipped + 1] = f.rel
			local major = tonumber(tostring(version):match("^(%d+)"))
			if not major or major >= 3 then
				faults[#faults + 1] = ("%s: version %s, and its data half still has no \"-- [draw]\" mark"):format(f.rel, tostring(version))
			end
		end
		halves[i] = h
	end
	local function inside(h, n) return h.first ~= nil and n >= h.first and n <= h.last end
	-- who uses a skipped half: the rest of its own file, or another file (another skipped half may)
	for _, h in ipairs(halves) do
		if h.first then
			for _, g in ipairs(halves) do
				local alias = {}
				if g == h then alias.Mod = true
				elseif h.module then
					for _, line in ipairs(g.lines) do
						if line:find('W.Mod("' .. h.module .. '")', 1, true) then
							local name = line:match("([%w_]+)%s*=%s*W%.Mod%(")
							if name then alias[name] = true end
						end
					end
				end
				local direct = h.module and g ~= h and 'W.Mod("' .. h.module .. '")'
				if g == h or next(alias) or direct then
					for n, line in ipairs(g.lines) do
						if not inside(g, n) and (g == h or next(alias) or line:find(direct, 1, true)) then
							local code, how = codeOf(line), nil
							if direct then -- W.Mod("UI.Driver.Crew").Data(...), without a name of its own
								local a, b = line:find(direct, 1, true)
								local field = a and line:sub(b + 1):match("^[%.:]([%w_]+)")
								if field and h.names[field] and not line:sub(1, a - 1):find("--", 1, true) then how = field end
							end
							for name in pairs(alias) do how = how or takes(code, name, h.names) end
							if g == h and n > h.last then
								for name in pairs(h.locals) do if not how and usesWord(code, name) then how = name end end
							end
							if how then
								faults[#faults + 1] = ("%s:%d uses %s of the data half of %s, which has no \"-- [draw]\" mark"):format(g.rel, n, how, h.rel)
							end
						end
					end
				end
			end
		end
	end
	for i, h in ipairs(halves) do
		local src = files[i].src
		if h.first then
			local kept = {}
			for n, line in ipairs(h.lines) do if not inside(h, n) then kept[#kept + 1] = line end end
			src = table.concat(kept, "\n")
		end
		out[i] = { rel = h.rel, src = src }
	end
	return out, skipped, faults
end

-- every Wuber file but the languages, and the TOC's version
local function sources()
	local files = {}
	for _, rel in ipairs(wuberFiles()) do
		if not rel:find("^Locales/") then files[#files + 1] = { rel = rel, src = readAll(root .. "/Wuber/" .. rel) or "" } end
	end
	return files, (readAll(root .. "/Wuber/Wuber.toc") or ""):match("## Version:%s*(%S+)")
end

-- self-sizing: every use of the key in Wuber/ is a tooltip, a chat line, a paragraph or a row
local SELF = { "Tip", "Tooltip", "AddLine", "AddDoubleLine", "Print", "print", "Chat", "Whisper", "Say", "Para", "Lines%(", "Row", "row", "Toast", "toast", "say%(", "Lf%(", "button[123]%s*=" }
-- (3.0.0) Version 3 says a page's tooltips as data: tip = W.L["..."], x.tipTitle, x.tip = W.L["..."], W.L["..."], tip = { W.L["..."] };
-- the page hands them to T.Tip later, so no line names both the words and the tooltip. tipWords(line) -> { [the W of each W.L, W.Lf,
-- W.Plural in it that is (part of) the value of such a field] = true }. Only that value: a label beside it on the line is not in it.
local TIPS = { tip = true, tipTitle = true }
-- (the message about a rider's tip has that name too: Drive/Cast.lua, UI/Driver/Messages.lua. Its words are no tooltip.)
local RIDERS_TIP = { ["thanks for the tip"] = true, ["when they pay more than your price"] = true }
local function tipWords(line)
	local out, i = {}, 1
	-- level: one bracket, or the line itself. names: the fields a "=" of this level gives values to; at: which of them; from: the outer level's
	local level = { inTip = false }
	local function inTip()
		if level.names then return TIPS[level.names[level.at]] == true end
		return level.inTip
	end
	while i <= #line do
		local ch = line:sub(i, i)
		if ch == '"' or ch == "'" then
			i = i + 1
			while i <= #line and line:sub(i, i) ~= ch do i = i + (line:sub(i, i) == "\\" and 2 or 1) end
		elseif line:sub(i, i + 1) == "--" then break
		elseif ch == "{" or ch == "(" or ch == "[" then
			level = { outer = level, inTip = inTip(), start = i, list = ch == "{" }
		elseif ch == "}" or ch == ")" or ch == "]" then level = level.outer or { inTip = false }
		elseif ch == "," then
			if level.list then level.names = nil elseif level.names then level.at = level.at + 1 end
			if level.list then level.start = i end
		elseif ch == ";" then level.names, level.start = nil, i
		elseif ch == "=" and not line:sub(i + 1, i + 1):find("=") and not line:sub(i - 1, i - 1):find("[=~<>]") and (level.list or not level.outer) then
			-- the names before it: one in a table, "a.b, c.d" in a statement
			local names = {}
			local left = line:sub((level.start or 0) + 1, i - 1):gsub("%b()", ""):gsub("%b[]", "")
			for one in (left .. ","):gmatch("([^,]*),") do names[#names + 1] = one:match("([%w_]+)%s*$") or "" end
			level.names, level.at = names, 1
		elseif line:find("^W%.L", i) or line:find("^W%.Plural%(", i) then
			if inTip() then out[i] = true end
		else
			local word = line:match("^%a[%w_]*", i)
			if word then
				if not level.outer and (word == "then" or word == "do" or word == "end" or word == "else" or word == "return") then
					level.names, level.start = nil, i + #word - 1
				end
				i = i + #word - 1
			end
		end
		i = i + 1
	end
	return out
end
local function selfSizing(files)
	local uses = {}
	for _, f in ipairs(files) do
		for line in f.src:gmatch("[^\n]+") do
			if line:find('W%.L[fC]?[%[%(]') or line:find('W%.Plural%(') then
				local selfLine = false
				for _, p in ipairs(SELF) do if line:find(p) then selfLine = true break end end
				-- (a key with \" in it is read whole: the quotes inside it do not end it)
				local flat = line:gsub('\\"', "\1")
				local tips = selfLine and {} or tipWords(flat)
				for pos, q in flat:gmatch('()W%.Lf?%[?%(?%s*("[^"]*")') do
					local k = unquote((q:gsub("\1", '\\"')))
					if k then
						local u = uses[k] or { all = 0, self = 0 }
						u.all = u.all + 1
						if selfLine or tips[pos] and not RIDERS_TIP[k] then u.self = u.self + 1 end
						uses[k] = u
					end
				end
				for pos, one, many in flat:gmatch('()W%.Plural%([^,]+,%s*("[^"]*"),%s*("[^"]*")') do
					for _, q in ipairs({ one, many }) do
						local k = unquote((q:gsub("\1", '\\"')))
						if k then
							local u = uses[k] or { all = 0, self = 0 }
							u.all = u.all + 1
							if selfLine or tips[pos] then u.self = u.self + 1 end
							uses[k] = u
						end
					end
				end
			end
			-- (2.9.15) a line said to other players (DR.SaidLf, or a file's own saidLf round it) is a chat line. Either quote mark, and
			-- a quote mark with a backslash in it does not end the key.
			for q in line:gsub("\\'", "\1"):gsub('\\"', "\2"):gmatch("[Ss]aidLf%(%s*((['\"]).-%2)") do
				local k = unquote((q:gsub("\1", "\\'"):gsub("\2", '\\"')))
				if k then
					local u = uses[k] or { all = 0, self = 0 }
					u.all, u.self = u.all + 1, u.self + 1
					uses[k] = u
				end
			end
		end
	end
	local out = {}
	for k, u in pairs(uses) do if u.all > 0 and u.self == u.all then out[k] = true end end
	-- (2.7.0) Stowaways keeps its lines in tables and draws them later with T.Para (wraps and grows): paragraphs, though
	-- the line that names the key does not say so. A key also used outside these files keeps the rule above.
	local para, other = {}, {}
	for _, f in ipairs(files) do
		local into = f.rel:find("^UI/Stow/") and para or other
		local src = f.src
		if into == other then -- outside Stowaways only a use that is not self-sizing counts (a settings row is)
			local kept = {}
			for line in src:gmatch("[^\n]+") do
				local selfLine = false
				for _, p in ipairs(SELF) do if line:find(p) then selfLine = true break end end
				if not selfLine then kept[#kept + 1] = line end
			end
			src = table.concat(kept, "\n")
		end
		for q in src:gmatch('W%.L%[%s*("[^\n]-")%s*%]') do
			local k = unquote(q)
			if k then into[k] = true end
		end
		for one, many in src:gmatch('W%.Plural%([^,\n]+,%s*("[^"\n]*"),%s*("[^"\n]*")') do
			into[unquote(one)], into[unquote(many)] = true, true
		end
	end
	for k in pairs(para) do if not other[k] then out[k] = true end end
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

-- the keys that are neither drawn, nor in a slot, nor self-sizing, sorted
local function uncoveredOf(keys, drawn, inSlot, selfK)
	local uncovered = {}
	for k in pairs(keys) do
		if not (drawn[k] or inSlot[k] or selfK[k]) then uncovered[#uncovered + 1] = k end
	end
	table.sort(uncovered)
	return uncovered
end

test("text fit coverage: keys neither drawn in the sweep, nor in a slot, nor self-sizing may only fall (fit_coverage.txt)", function()
	local keys, nKeys = allKeys()
	local sc = slotsOnce()
	local inSlot = {}
	for _, s in ipairs(sc.slots) do inSlot[s.key] = true end
	local files, skipped, faults = skipDataHalves(sources())
	local selfK = selfSizing(files)
	local cov = readCoverage() or { drawn = {} }
	local labels = os.getenv("WUBER_FIT_LABELS")
	if labels and labels ~= "" then
		-- regenerate the drawn keys from a --collect-labels file, then write fit_coverage.txt with the new count
		local rows = dofile(labels)
		local texts = {}
		for _, r in ipairs(rows) do
			local t = (tostring(r.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
			texts[#texts + 1] = t
			-- (2.5.1) a paragraph joined from several keys by a blank line (the What's new card's lines) draws each of them
			if t:find("\n\n", 1, true) then
				for part in (t .. "\n\n"):gmatch("(.-)\n\n") do if part ~= "" then texts[#texts + 1] = part end end
			end
			-- (2.8.2) a tip card's text joins its keys line by line (the signal bars' tip): each line is drawn
			if t:find("\n", 1, true) then
				for part in (t .. "\n"):gmatch("(.-)\n") do if part ~= "" then texts[#texts + 1] = part end end
			end
		end
		cov.drawn = {}
		for k in pairs(keys) do
			local pat = patternOf(k)
			for _, t in ipairs(texts) do
				if t == k or t:find(pat) then cov.drawn[k] = true break end
			end
		end
	end
	local uncovered = uncoveredOf(keys, cov.drawn, inSlot, selfK)
	local n = #uncovered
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
	if #skipped > 0 then print("text fit coverage: no drawing yet, so the data half is not read as a use of its words: " .. table.concat(skipped, ", ")) end
	eq(table.concat(faults, "\n  "), "", "a data half that is not read must be one that nothing draws")
	ok(n <= (cov.count or -1), ("%d keys are not covered, the ratchet says at most %d: a new key outside the sweep, the slots and the self-sizing kinds; show it on a shot or in a slot (first ones: %s)")
		:format(n, cov.count or -1, table.concat({ unpack(uncovered, 1, math.min(8, #uncovered)) }, " | ")))
	if n < (cov.count or 0) then print(("text fit coverage: %d keys uncovered, the file says %d: lower its count line to %d"):format(n, cov.count, n)) end
end)

test("text fit coverage: a tooltip said as data is self-sizing, and the label beside it on the line is not", function()
	-- the words of a line that count as a tooltip's, in their order
	local function tips(line)
		local out, found = {}, tipWords(line)
		for pos, q in line:gmatch('()W%.L[%w]*[%[%(]%s*("[^"]*")') do if found[pos] then out[#out + 1] = unquote(q) end end
		for pos, one in line:gmatch('()W%.Plural%([^,]+,%s*("[^"]*")') do if found[pos] then out[#out + 1] = unquote(one) end end
		return table.concat(out, "|")
	end
	for line, want in pairs({
		['out.tip = W.L["More of it"]'] = "More of it",
		['b.off, b.tipTitle, b.tip = W.L["Not now"], W.L["Title"], W.Lf("Wait %d s", n)'] = "Title|Wait %d s",
		['b.title, b.tip = f(a, W.L["Not now"]), W.L["More of it"]'] = "More of it",
		['{ label = W.L["Label"], tip = W.L["More of it"], sub = W.L["Under it"] },'] = "More of it",
		['{ label = W.L["Label"], tip = { W.L["Title"], W.L["More of it"] }, W.L["After it"] }'] = "Title|More of it",
		['row({ tip = on and W.L["On"] or W.Plural(n, "%d friend", "%d friends"), title = W.L["Label"] }, W.L["Other"])'] = "On|%d friend",
		['if x.tip == W.L["Same"] then x.tip = W.L["More of it"] else x.line = W.L["Drawn"] end'] = "More of it",
		['x.tip = nil; x.line = W.L["Drawn"]'] = "",
		['out.tips = W.L["10% tip"] out.tipped = W.L["Tipped"]'] = "",
		['x.line = "tip = " .. W.L["Drawn"] -- tip = W.L["Said"]'] = "",
	}) do eq(tips(line), want, line) end
	-- and in the count: the tooltip's words need no slot, the label's do
	local selfK = selfSizing({ { rel = "UI/Other.lua", src = 'o.label, o.tip = W.L["Label"], W.L["More of it"]\nlist = { tip = W.L["thanks for the tip"] }\n' } })
	eq(selfK["More of it"], true) eq(selfK["Label"], nil) eq(selfK["thanks for the tip"], nil, "a message about a tip")
end)

test("text fit coverage: a data half that nothing draws is left out, and only as long as nothing draws it", function()
	local keys = { ["Out for lunch"] = true, ["Brand new"] = true }
	local TODAY = 'local Mod = W.Module("UI.Driver.Lunch", {})\nlocal function paint(f)\n\tT.Tip(f, W.L["Out for lunch"])\nend\n'
	local HALF = '-- [data]\nlocal function words()\n\treturn W.L["Out for lunch"]\nend\nfunction Mod.Data(arg, out)\n\tout.line = words()\n\treturn out\nend\n'
		.. 'function Mod.SheetData(arg, out)\n\treturn out\nend\n-- [acts]\nMod.Acts = {}\n-- [end]\n'
	-- count, files left out, faults of a small addon: Lunch.lua and, when given, a second file
	local function look(lunch, second, version)
		local files, skipped, faults = skipDataHalves({ { rel = "UI/Driver/Lunch.lua", src = lunch }, { rel = "UI/Other.lua", src = second or "" } }, version or "2.9.5")
		local left = uncoveredOf(keys, { ["Brand new"] = (lunch .. (second or "")):find("Brand new", 1, true) == nil }, {}, selfSizing(files))
		return table.concat(left, "|"), table.concat(skipped, "|"), table.concat(faults, "|")
	end
	local function is(why, left, skipped, fault, ...)
		local l, s, f = look(...)
		eq(l, left, why .. ": the words that are not covered")
		eq(s, skipped, why .. ": the files left out")
		if fault then ok(f:find(fault, 1, true), why .. ": a fault says \"" .. fault .. "\" (" .. f .. ")") else eq(f, "", why .. ": no fault") end
	end
	local LUNCH = "UI/Driver/Lunch.lua"
	is("no data half", "", "", nil, TODAY)
	is("a data half nothing draws", "", LUNCH, nil, TODAY .. HALF)
	is("the same with a [draw] mark", "Out for lunch", "", nil, TODAY .. HALF:gsub("%-%- %[end%]", "-- [draw]\n-- [end]"))
	is("the same with a [draw] mark after the end", "Out for lunch", "", nil, TODAY .. HALF .. "-- [draw]\n")
	is("no end mark", "Out for lunch", "", nil, TODAY .. HALF:gsub("%-%- %[end%]\n", ""))
	is("today's drawing gets a new word, before the half", "Brand new", LUNCH, nil, TODAY .. 'title:SetText(W.L["Brand new"])\n' .. HALF)
	is("today's drawing gets a new word, after the half", "Brand new", LUNCH, nil, TODAY .. HALF .. 'title:SetText(W.L["Brand new"])\n')
	is("a new word in the data half alone", "Brand new", LUNCH, nil, TODAY .. HALF:gsub("return out", 'out.new = W.L["Brand new"] return out', 1))
	is("another file's drawing gets a new word", "Brand new", LUNCH, nil, TODAY .. HALF, 'title:SetText(W.L["Brand new"])\n')
	-- the half is used, and no mark says so
	is("its Data is called", "", LUNCH, "uses Mod.Data", TODAY .. HALF .. "local d = Mod.Data()\n")
	is("its Data is called before the half", "", LUNCH, "uses Mod.Data", TODAY .. "local function late() return Mod.Data() end\n" .. HALF)
	is("a sheet's data is called", "", LUNCH, "uses Mod.SheetData", TODAY .. HALF .. "local d = Mod.SheetData()\n")
	is("a helper of the half is called", "", LUNCH, "uses words", TODAY .. HALF .. "title:SetText(words())\n")
	is("the module is handed to the kit", "", LUNCH, "uses Mod itself", TODAY .. HALF .. 'UI.Act(Mod, "back")\n')
	is("another file calls it", "", LUNCH, "UI/Other.lua:2 uses LunchMod.Data", TODAY .. HALF, 'local LunchMod = W.Mod("UI.Driver.Lunch")\nlocal d = LunchMod.Data()\n')
	is("another file hands it to the kit", "", LUNCH, "UI/Other.lua:2 uses LunchMod itself", TODAY .. HALF, 'local LunchMod = W.Mod("UI.Driver.Lunch")\nb:Offer(o, LunchMod)\n')
	is("another file calls it without a name of its own", "", LUNCH, "UI/Other.lua:1 uses Data", TODAY .. HALF, 'local d = W.Mod("UI.Driver.Lunch").Data()\n')
	is("another data half may use it", "", LUNCH .. "|UI/Other.lua", nil, TODAY .. HALF,
		'local Mod = W.Module("UI.Other", {})\nlocal LunchMod = W.Mod("UI.Driver.Lunch")\n-- [data]\nfunction Mod.Data() return LunchMod.Data() end\n-- [end]\n')
	is("only named in a comment or a text", "", LUNCH, nil, TODAY .. HALF .. 'local s = "Mod.Data()" -- Mod.Data(arg), words()\n')
	-- the release
	is("version 3.0.0", "", LUNCH, "version 3.0.0", TODAY .. HALF, nil, "3.0.0")
	is("version 3.0.0, no data half", "", "", nil, TODAY, nil, "3.0.0")
	is("version 10.1", "", LUNCH, "version 10.1", TODAY .. HALF, nil, "10.1")
	is("a version that cannot be read", "", LUNCH, "version ", TODAY .. HALF, nil, "?")
end)

test("text fit coverage: in the addon itself, a file with a data half still counts today's drawing", function()
	local keys, cov, inSlot = allKeys(), readCoverage(), {}
	for _, s in ipairs(slotsOnce().slots) do inSlot[s.key] = true end
	local files, version = sources()
	local function count(change)
		local list, hit = {}, nil
		for i, f in ipairs(files) do
			list[i] = f
			if not hit and f.src:find("\n-- [data]", 1, true) and not f.src:find("\n-- [draw]", 1, true) then
				hit = f.rel
				if change then list[i] = { rel = f.rel, src = change(f.src) } end
			end
		end
		local kept, _, faults = skipDataHalves(list, version)
		return #uncoveredOf(keys, cov.drawn, inSlot, selfSizing(kept)), hit, #faults
	end
	local n, rel, bad = count()
	if not rel then return end -- (every page is drawn from its data half: nothing is left out any more)
	-- a word that only counts as covered because it is a tooltip everywhere
	local kept = skipDataHalves(files, version)
	local selfK, word = selfSizing(kept), nil
	for k in pairs(selfK) do
		if keys[k] and not cov.drawn[k] and not inSlot[k] and not k:find('["\\\n%%]') and (not word or k < word) then word = k end
	end
	ok(word, "a word covered as a tooltip alone")
	eq(bad, 0, rel .. " as it is: no fault")
	eq((count(function(src) return src .. '\nlocal function title(f) f:SetText(W.L["' .. word .. '"]) end\n' end)), n + 1, rel .. ": drawn elsewhere too, the word is not covered")
	local _, _, used = count(function(src) return src .. "\nlocal d = Mod.Data()\n" end)
	eq(used, 1, rel .. ": its Data called without the mark is one fault")
end)

for _, cl in pairs(clients) do if T.clean then pcall(T.clean, cl.w) end end
