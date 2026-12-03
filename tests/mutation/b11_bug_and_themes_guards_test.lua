-- Mutation run guards for newest bug report and theme features:
-- Wuber/UI/Bug.lua (#205), Wuber/Theme/Tokens.lua (#181, #207).
-- Loaded by tests/run.lua with its helper table T.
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

-- guards Wuber/UI/Bug.lua:403 (drop statement: CUT_FROM_END trims changed settings from the end first)
test("mutation b11 bug: partial settings trim removes later settings and keeps earlier ones", function()
	local w, W = setupBugWorld(0, 0, 40)
	local text = W.UI.Bug.Report(string.rep("a", 2150))
	ok(has(text, "Trimmed to fit:"), "report was trimmed")
	ok(has(text, "changed settings"), "cut line mentions changed settings")
	ok(has(text, "b11Set1 = 1"), "earliest changed setting stays")
	ok(not has(text, "b11Set40 = 1"), "last changed setting is trimmed first")
	W.lastError = nil
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:415 (cmp ==->~=: keep flag preserves Changed settings header when all settings are cut)
test("mutation b11 bug: Changed settings header stays even when every changed setting line is cut", function()
	local w, W = setupBugWorld(2, 0, 20)
	local text = W.UI.Bug.Report(string.rep("w", 2300))
	ok(has(text, "Trimmed to fit:"), "report was trimmed")
	ok(not has(text, "b11Set1 = 1"), "all changed setting lines were cut")
	ok(has(text, "Changed settings:"), "Changed settings header stays")
	W.lastError = nil
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:420 (cmp <=->>: trimming stops once size + reserve <= cap without cutting errors)
test("mutation b11 bug: trimming stops as soon as report fits under cap without cutting errors", function()
	local w, W = setupBugWorld(2, 0, 40)
	local text = W.UI.Bug.Report(string.rep("a", 1900))
	ok(has(text, "Trimmed to fit:"), "report was trimmed")
	ok(has(text, "changed settings"), "settings were trimmed")
	ok(has(text, "err_2_"), "newest error stays")
	ok(has(text, "err_1_"), "older error stays once trimming reaches cap")
	W.lastError = nil
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:377 (return -> nil: charCount counts UTF-8 multi-byte characters as 1 each)
test("mutation b11 bug: UTF-8 multi-byte characters count as one character each against the cap", function()
	local w, W = setupBugWorld(1, 0, 0)
	-- 800 3-byte UTF-8 em-dashes = 2400 bytes, but only 800 characters (well under CAP=3000)
	local note = string.rep("\226\128\148", 800)
	local text = W.UI.Bug.Report(note)
	ok(not has(text, "Trimmed to fit:"), "800 UTF-8 characters fit under CAP without trimming")
	ok(has(text, "err_1_"), "error line is kept")
	W.lastError = nil
	T.clean(w)
end)

-- guards Wuber/Theme/Tokens.lua:1136 (local value -> nil: ApplyTheme mutates T.C colour tables in place for new themes)
-- guards Wuber/Theme/Tokens.lua:1171 (cmp ==->~=: SetTheme persists new theme id in W.db.theme)
test("mutation b11 themes: SetTheme updates T.C tables in place and persists new theme ids", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local Tkn = W.Theme

	local blackRef = Tkn.C.black
	local gotTheme, gotSetting
	W.Listen("THEME", function(id) gotTheme = id end)
	W.Listen("SETTINGS", function(k) if k == "theme" then gotSetting = true end end)

	for _, id in ipairs({ "ember", "contrast", "parchment", "ocean", "rose" }) do
		gotTheme, gotSetting = nil, nil
		eq(Tkn.SetTheme(id), id, "SetTheme returns " .. id)
		eq(W.db.theme, id, "W.db.theme persisted for " .. id)
		eq(gotTheme, id, "THEME event fired for " .. id)
		ok(gotSetting, "SETTINGS event fired for " .. id)
		local info = Tkn.ThemeInfo(id)
		ok(info and info.c and info.c.black, "ThemeInfo has palette for " .. id)
		eq(Tkn.C.black, blackRef, "T.C.black table reference preserved in place for " .. id)
		ok(math.abs(blackRef[1] - info.c.black[1]) < 0.001, "T.C.black[1] updated for " .. id)
	end
	T.clean(w)
end)
