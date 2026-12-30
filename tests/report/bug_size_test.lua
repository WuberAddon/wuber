-- tests/report/bug_size_test.lua: the bug report stays under a cap: only the log gives way, its oldest rows first, and a line says how
-- many; the lines at the top, the errors, the changed settings and what stands after the log stay whole.
-- Loaded by tests/run.lua with its helper table T. Scenes: 40 errors, 80 addons, 30 changed settings, a full log.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- what the page that takes a report allows (wuber.io/bug); characters the way a web page's box counts them: per character, a
-- line break as two
local CAP = 150000
local function chars(s)
	local _, cont = s:gsub("[\128-\191]", "")
	local _, breaks = s:gsub("\n", "")
	return #s - cont + breaks
end
local function has(text, part) return text:find(part, 1, true) ~= nil end

local function world(nErrors, nAddons, nSettings)
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	for i = 1, nErrors do
		W.Error("size" .. i, "error number " .. i .. " " .. string.rep("x", 150))
	end
	for i = 1, 25 do W.Fire("SIZE_EVENT_" .. i) end
	local names = {}
	for i = 1, nAddons do names[i] = string.format("SomeOtherAddonName%02d", i) end
	r.env.C_AddOns = {
		GetNumAddOns = function() return #names end,
		GetAddOnInfo = function(i) return names[i] end,
		IsAddOnLoaded = function() return true end,
	}
	local n = 0
	-- the account settings first, then the character's own
	for _, set in ipairs({ { W.db, W.DEFAULTS }, { W.Char(), W.CHAR_DEFAULTS } }) do
		local db, defaults = set[1], set[2]
		local keys = {}
		for k, v in pairs(defaults) do
			if type(v) == "boolean" or type(v) == "number" then keys[#keys + 1] = k end
		end
		table.sort(keys)
		for _, k in ipairs(keys) do
			if n < nSettings and k ~= "minimapAngle" and k ~= "advertAt" and k ~= "scale" then
				local v = defaults[k]
				if type(v) == "boolean" then db[k] = not v else db[k] = v + 1 end
				n = n + 1
			end
		end
	end
	-- the real tables hold fewer than 30 plain settings: the rest are made up here, as defaults that differ
	while n < nSettings do
		n = n + 1
		W.DEFAULTS["sizeTest" .. n] = 0
		W.db["sizeTest" .. n] = 1
	end
	return w, W, n
end

local CUT = "\n%((%d+) older lines left out%)\n"
-- the rows of the log that stand in the text
local function rowsIn(text)
	local n, inLog = 0, false
	for line in text:gmatch("[^\n]+") do
		if line:find("^Log %(") then inLog = true
		elseif line:find("^Network figures:") then break
		elseif inLog and line:find("^%d%d:%d%d:%d%d ") then n = n + 1 end
	end
	return n
end

test("bug report size: a small report is not cut and has no cut line", function()
	local w, W = world(2, 3, 2)
	local text = W.UI.Bug.Report()
	ok(chars(text) <= CAP, "within the cap")
	ok(not text:find(CUT), "no cut line")
	eq(rowsIn(text), #W.Mod("Core.Log").rows() + #(W.db.findLog or {}) - (function() -- (every row of both logs, but for Net.FindLog's own logins)
		local n = 0
		for _, e in ipairs(W.db.findLog or {}) do if e.e == "login" or e.e == "reload" or e.e == "window" then n = n + 1 end end
		return n
	end)(), "every row is in")
	ok(has(text, "error number 2"), "the errors are in")
	ok(has(text, "SomeOtherAddonName03"), "the addons are in")
	W.lastError = nil -- the errors above were made on purpose
	T.clean(w)
end)

test("bug report size: 40 errors, 80 addons, 30 settings and a full log fit the cap, and nothing but the log gives way", function()
	local w, W, n = world(40, 80, 30)
	eq(n, 30, "thirty settings changed")
	-- twice as many rows as the log keeps, each as long as a row can be
	for i = 1, 3000 do W.Log("size.row-" .. i, string.rep("why-", 22), "Somebody With A Name" .. (i % 50), string.rep("val-", 22)) end
	local Mod = W.Mod("UI.BugText")
	local text = W.UI.Bug.Report()
	ok(chars(text) <= CAP and #text <= Mod.TEXT_MAX + 200, "within the cap: " .. chars(text))
	local function stays(t, what)
		for _, part in ipairs({ "Wuber bug report\nWuber " .. W.VERSION .. "\nVerdict:\n- ", "\nGame: ", "UI scale ", "Wuber closed and folded", "\nRole: ", "\nMe: ", "\nError ",
			"error number 40", "error number 39", "error number 38", "\nSettings that differ: ", "\nOther addons: 80 loaded", "\nNetwork figures:\n", "SomeOtherAddonName80", "SIZE_EVENT_25" }) do
			ok(has(t, part), what .. ": stays: " .. part .. "\n" .. t:sub(1, 4000))
		end
		local line, k = t:match("\nSettings that differ: ([^\n]*)"), 0
		for _ in line:gmatch("%S+=%S+") do k = k + 1 end
		ok(k >= 30, what .. ": all the changed settings: " .. line)
	end
	stays(text, "a full log")
	Mod.TEXT_MAX = 9000
	local short = W.UI.Bug.Report()
	ok(#short <= 9200, "cut to less: " .. #short)
	stays(short, "cut to 9,000")
	ok(short:find(CUT), "it says that rows were left out")
	W.lastError = nil -- the errors above were made on purpose
	T.clean(w)
end)

test("bug report size: the oldest rows go first, the cut line counts what was cut", function()
	local w, W = world(0, 0, 0)
	for i = 1, 300 do W.Log("size.row-" .. i, "why", nil, i) end
	local Mod = W.Mod("UI.BugText")
	local all = rowsIn(W.UI.Bug.Report())
	ok(all >= 300, "control: all of them: " .. all)
	Mod.TEXT_MAX = 5000
	local text = W.UI.Bug.Report()
	ok(#text <= 5200, "within the cap: " .. #text)
	ok(has(text, "size.row-300 why 300"), "the newest stays")
	ok(not has(text, "size.row-1 why 1\n"), "the oldest went")
	local n = tonumber(text:match(CUT))
	eq(n and n + rowsIn(text), all, "those that are in and those that are counted are all of them")
	local first = tonumber(text:match("size%.row%-(%d+)")) -- the newest first, with no gap
	for line in text:gmatch("size%.row%-(%d+) why") do eq(tonumber(line), first, "in order") first = first - 1 end
	T.clean(w)
end)
