-- The layout check's languages pass and its tofu / pill kinds (language simulation). A full run of tools/layout-check.lua also runs the nine
-- client languages (summary field languages=), each with its own font model; "tofu" is a shown text its font cannot draw (not valid UTF-8, or
-- a character outside the font's set); "pill" is a one-anchor label wider than its own button. This file pins:
--   * the wiring (the flag, the summary field, which languages run every shot);
--   * the tofu judge on made-up fonts lists (fails on a cut letter and on a syllable outside KS X 1001, passes on whole text);
--   * the known findings the simulation made on 4 Dec (tests/layout/allow_languages.lua): each must still be REPORTED (as known, so the gate is
--     green), and this test goes RED when one is fixed: then take its entry off allow_languages.lua and its line off the list below.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local root = H.root
local LF = dofile(root .. "/tests/lib/locale_fonts.lua")
local Tofu = dofile(root .. "/tests/layout/tofu.lua")

local function slurp(p)
	local f = assert(io.open(root .. "/" .. p, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end

test("languages pass: a full run includes the nine languages, summary field languages=, ruRU deDE zhCN with every shot", function()
	local src = slurp("tools/layout-check.lua")
	ok(src:find('--locales', 1, true) and src:find("--no-languages", 1, true), "the flags exist")
	ok(src:find("languages=%d", 1, true), "the GAUNTLET line has languages=")
	ok(src:find('local FULL_LOCALES = { ruRU = true, deDE = true, zhCN = true }', 1, true), "ruRU, deDE and zhCN run every shot")
	for _, l in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		ok(src:find('"' .. l .. '"', 1, true), l .. " is in the languages pass")
	end
	-- a full run (no filter) adds the pass; a filtered run does not
	ok(src:find("not (opt.noLanguages or opt.daylightOnly or opt.routesOnly or opt.screens or opt.files or opt.stretch or opt.locale or opt.quick", 1, true), "only an unfiltered run adds it")
	-- a problem of the pass fails like any other kind: it counts in problems=, and languages= says how many were language ones
	ok(src:find("languagesN = languagesN + 1", 1, true), "language problems are counted")
end)

test("tofu kind: a letter cut in two, and a syllable outside KS X 1001, are hits; whole text is not", function()
	local inter, ariaLn, kr = LF.INTER.medium, "Fonts\\ARIALN.TTF", "Fonts\\2002.TTF"
	local cut = ("\208\191\209\128"):sub(1, 1) .. "x"
	local hits = Tofu.judge({ { text = cut .. "ривет", path = ariaLn, size = 14 }, { text = "Wuber", path = inter, size = 14 },
		{ text = "|cff33e0ccWuber|r " .. LF.chr(0xD55C), path = kr, size = 14 }, { text = "ok " .. LF.chr(0xBDC1), path = kr, size = 14 },
		{ text = "plain", path = nil, size = 14 } }, root)
	eq(#hits, 2, "two hits")
	eq(hits[1].kind, "tofu", "kind")
	ok(hits[1].detail:find("invalid UTF%-8"), "the cut letter: " .. hits[1].detail)
	ok(hits[2].detail:find("U%+BDC1"), "the syllable KS X 1001 lacks: " .. hits[2].detail)
	eq(#Tofu.judge({ { text = "Привет", path = ariaLn, size = 14 } }, root), 0, "whole Cyrillic in ARIALN")
end)

-- the known findings: { locales, screens, a text of the report line }
local KNOWN = {
	{ "deDE", "console_open", 'label "Überspringen"', "pill: runs out of its own button", "the Skip pill (the Russian round's twin: the German round's Skip pill, Build.lua:392-398)" },
	{ "ruRU", "messages", 'title "Приветствие"', "cut: cut short", "the Messages list row title has a 4 px box (T.TextWidth is 0 off Inter)" },
	{ "ruRU", "settings_driving", "tofu: invalid UTF-8 at byte 1", "tofu: invalid UTF-8 at byte 1", "the first letter of a Settings heading is cut in two (Settings/Rows.lua:144)" },
	{ "zhCN", "earnings_heatmap", "tofu: U+2013", "tofu: U+2013", "an en dash is not in the model of ARKai_T (GB2312): a guess about the real font" },
	{ "ruRU", "home", 'line "Водители сами з', "cut: cut short", "the tip line on Home is cut short (ListBar.lua:150)" },
}

local function runCheck(locales, screens)
	local LUA = os.getenv("WUBER_LUA") or os.getenv("LUA") or "lua5.1"
	local cmd = ('"%s" "%s/tools/layout-check.lua" --locales %s --screen %s --known 2>&1'):format(LUA, root, locales, screens)
	if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end -- cmd.exe drops the outer quotes
	local p = io.popen(cmd)
	local out = p:read("*a")
	p:close()
	return out
end

test("languages pass: the known findings are still reported as known (red once one is fixed), and the run passes", function()
	local out = runCheck("deDE,ruRU,zhCN", "console_open,messages,settings_driving,earnings_heatmap,home")
	ok(out:find("GAUNTLET layout result=pass", 1, true), "the run is clean (every finding is known): " .. out:sub(-300))
	local gone = {}
	for _, k in ipairs(KNOWN) do
		local found = false
		for line in out:gmatch("[^\r\n]+") do
			if line:sub(1, 4) == k[1] and line:find(k[2], 1, true) and line:find(k[3], 1, true) and line:find(k[4], 1, true) and line:find("[known:", 1, true) then found = true break end
		end
		if not found then gone[#gone + 1] = k[1] .. " " .. k[2] .. ": " .. k[5] end
	end
	ok(#gone == 0, "no longer reported (fixed? take the entry off tests/layout/allow_languages.lua and this list):\n  " .. table.concat(gone, "\n  "))
end)

test("languages pass: an unknown language problem fails the run (languages= counts it); a bad --locales is refused", function()
	-- without the known list nothing is hidden: --all shows the allowed ones; the plain run of deDE console_open has none that fail
	local out = runCheck("deDE", "console_open")
	ok(out:find("languages=0", 1, true), "known problems do not count as languages=: " .. out:sub(-200))
	local LUA = os.getenv("WUBER_LUA") or os.getenv("LUA") or "lua5.1"
	local cmd = ('"%s" "%s/tools/layout-check.lua" --locales xx 2>&1'):format(LUA, root)
	if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end
	local p = io.popen(cmd)
	local bad = p:read("*a")
	p:close()
	ok(bad:find("--locales all|xxYY", 1, true), "a malformed locale is refused: " .. bad:sub(1, 200))
end)
