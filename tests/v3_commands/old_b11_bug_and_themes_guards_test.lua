-- Cases taken out of tests/mutation/b11_bug_and_themes_guards_test.lua when version 3 was split up: they look at the screens of the part "commands" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return text:find(part, 1, true) ~= nil end

local function setupBugWorld(nErrors, nAddons, nSettings)
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	for i = 1, nErrors do
		W.Error("b11e" .. i, "err_" .. i .. "_" .. string.rep("x", 120))
	end
	local names = {}
	for i = 1, nAddons do names[i] = string.format("OtherAddonName%02d", i) end
	r.env.C_AddOns = {
		GetNumAddOns = function() return #names end,
		GetAddOnInfo = function(i) return names[i] end,
		IsAddOnLoaded = function() return true end,
	}
	local n = 0
	while n < nSettings do
		n = n + 1
		W.DEFAULTS["b11Set" .. n] = 0
		W.db["b11Set" .. n] = 1
	end
	return w, W
end

-- (3.0.0) The text is made by UI.BugText and only the log in it gives way; each case below guards for that cut what it guarded for the old one.
local CUT = "%((%d+) older lines left out%)"

-- guards the order of the cut: what goes is taken from the end of the log, so the newest rows stay
test("mutation b11 bug: a partial cut removes the older rows and keeps the newer ones", function()
	local w, W = setupBugWorld(0, 0, 40)
	for i = 1, 100 do W.Log("b11.row-" .. i, "why") end
	W.Mod("UI.BugText").TEXT_MAX = #W.UI.Bug.Report() - 1000
	local text = W.UI.Bug.Report()
	ok(text:find(CUT), "report was trimmed")
	ok(has(text, "b11.row-100 why"), "the newest row stays")
	ok(not has(text, "b11.row-1 why"), "the oldest row is trimmed first")
	ok(has(text, "b11Set1=1") and has(text, "b11Set40=1"), "no changed setting goes")
	W.lastError = nil
	T.clean(w)
end)

-- guards the head of what was cut away whole
test("mutation b11 bug: the head and the log's own line stay even when every row of it is cut", function()
	local w, W = setupBugWorld(2, 0, 20)
	W.Mod("UI.BugText").TEXT_MAX = 1
	local text = W.UI.Bug.Report()
	ok(text:find(CUT), "report was trimmed")
	ok(not text:find("\n%d%d:%d%d:%d%d "), "all rows were cut")
	ok(has(text, "\nLog (UTC, newest first"), "the log's own line stays")
	ok(has(text, "Settings that differ: ") and has(text, "b11Set20=1") and has(text, "err_2_") and has(text, "\nNetwork figures:\n"), "and all that is not the log")
	W.lastError = nil
	T.clean(w)
end)

-- guards the place where it stops: as soon as the text fits, no row more goes
test("mutation b11 bug: trimming stops as soon as report fits under cap without cutting errors", function()
	local w, W = setupBugWorld(2, 0, 40)
	for i = 1, 100 do W.Log("b11.row-" .. i, "why") end
	local Mod = W.Mod("UI.BugText")
	local cap = #W.UI.Bug.Report() - 1000
	Mod.TEXT_MAX = cap
	local text = W.UI.Bug.Report()
	ok(text:find(CUT), "report was trimmed")
	ok(#text <= cap, "it fits: " .. #text)
	ok(#text > cap - 350, "and no row more went than had to: " .. #text .. " of " .. cap)
	ok(has(text, "err_2_"), "newest error stays")
	ok(has(text, "err_1_"), "older error stays")
	W.lastError = nil
	T.clean(w)
end)

-- guards the count: the cap is in characters, and a letter of several bytes may not cost more than one
test("mutation b11 bug: UTF-8 multi-byte characters never make the text longer than the cap counts", function()
	local w, W = setupBugWorld(1, 0, 0)
	W.Error("b11utf", string.rep("\226\128\148", 60) .. " err_u")
	local text = W.UI.Bug.Report()
	ok(not text:find("[\128-\255]"), "one byte a letter: what is counted is what the page counts")
	ok(has(text, "? err_u"), "the words round them are kept")
	ok(not text:find(CUT), "and nothing was cut for them")
	ok(has(text, "err_1_"), "error line is kept")
	W.lastError = nil
	T.clean(w)
end)
