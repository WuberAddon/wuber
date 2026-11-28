-- tests/report/bug_size_test.lua: the bug report is cut to a cap in a fixed order (events, other addons, blocked actions,
-- changed settings, wrong invites, errors), the lines at the top stay, and the report ends with a line saying what was cut.
-- Loaded by tests/run.lua with its helper table T. Scenes: 40 errors, 80 addons, 30 changed settings.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the cap the report keeps to (a guess: no public CurseForge page states the length of a comment); characters the way a web
-- comment box counts them: per character, a line break as two
local CAP = 3000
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

test("bug report size: a small report is not cut and has no cut line", function()
	local w, W = world(2, 3, 2)
	local text = W.UI.Bug.Report("short note")
	ok(chars(text) <= CAP, "within the cap")
	ok(not has(text, "Trimmed to fit"), "no cut line")
	ok(has(text, "error number 2"), "the errors are in")
	ok(has(text, "SomeOtherAddonName03"), "the addons are in")
	W.lastError = nil -- the errors above were made on purpose
	T.clean(w)
end)

test("bug report size: 40 errors, 80 addons, 30 settings fit the cap, the first lines stay, the cut line is there", function()
	local w, W, n = world(40, 80, 30)
	eq(n, 30, "thirty settings changed")
	local text = W.UI.Bug.Report("The button did nothing")
	ok(chars(text) <= CAP, "within the cap: " .. chars(text) .. "\n" .. text)
	for _, part in ipairs({ "Wuber bug report", "Wuber " .. W.VERSION, "Game build: ", "UI scale: ", "Window: ", "Role: ",
		"Character: ", "Service: ", "Ride: ", "What happened:", "The button did nothing", "Changed settings:", "Other addons: 80 loaded" }) do
		ok(has(text, part), "stays: " .. part .. "\n" .. text)
	end
	local last = text:match("([^\n]+)$")
	ok(last:find("^Trimmed to fit: %d+ lines? left out %(") ~= nil, "the report ends with the cut line: " .. tostring(last))
	ok(has(last, "events"), "the events went first: " .. last)
	ok(has(last, "other addons"), "the addons went next: " .. last)
	ok(not has(text, "SIZE_EVENT_"), "no events left")
	ok(not has(text, "SomeOtherAddonName"), "no addon names left")
	-- errors are kept before the addons: the newest error is still there
	ok(has(text, "error number 40"), "the newest error stays\n" .. text)
	W.lastError = nil -- the errors above were made on purpose
	T.clean(w)
end)

test("bug report size: the oldest lines of a kind go first, the cut line counts what was cut", function()
	local w, W = world(40, 0, 0)
	-- a very long note (the box allows 500; Report takes any) and ten long errors: events and settings go, then the oldest errors
	local text = W.UI.Bug.Report(string.rep("word ", 440))
	ok(chars(text) <= CAP, "within the cap: " .. chars(text))
	ok(has(text, "error number 40"), "newest error stays")
	local n = tonumber(text:match("Trimmed to fit: (%d+) line"))
	ok(n and n >= 1, "counts the lines cut " .. chars(text) .. "\n" .. text)
	ok(has(text:match("([^\n]+)$"), "errors"), "the cut line names the errors: " .. text:match("([^\n]+)$"))
	ok(not has(text, "error number 31 "), "the oldest error went first")
	W.lastError = nil -- the errors above were made on purpose
	T.clean(w)
end)
