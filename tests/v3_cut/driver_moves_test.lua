-- Version 3, the cut of the driver files: code moved between UI/Driver/State, Build, Draw, Console and Decide, nothing else changed.
-- What a move can leave behind, and no other test sees:
--   * a file that takes a helper from the module it now needs, while its own old copy still stands further down: the top half of
--     the file calls the one and the rest the other, so a later change to either reaches half the file
--   * a list that names a line by file and number, when a later move makes that file shorter: the number points at nothing
--   * the raid controls' Warlocks pill: the text fit scan cannot read its box (its width is the Advertise pill's, set while the row
--     is built), so its words are measured here, on the built row, in every language
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local root = H.root

local FILES = { "State", "Build", "Draw", "Console", "Decide" }

local function read(rel) return assert(T.readFile(root .. "/" .. rel), rel):gsub("\r\n", "\n") end

-- the names a file declares at its top level (a line that starts with "local"), declared before: { "<name> (lines a and b)" }
local function declaredTwice(src)
	local first, out, n = {}, {}, 0
	for line in (src .. "\n"):gmatch("(.-)\n") do
		n = n + 1
		local names = line:match("^local function ([%w_]+)") or line:gsub("%s*%-%-.*$", ""):match("^local ([%w_, ]+)=?")
		for name in (names or ""):gmatch("[%w_]+") do
			if first[name] and name ~= "_" then out[#out + 1] = ("%s (lines %d and %d)"):format(name, first[name], n) end
			first[name] = n
		end
	end
	return out
end

test("v3 cut driver: each driver file declares a top-level name once (a taken helper is not declared again further down)", function()
	-- the reading itself: a second declaration is seen, a local of a function and another name are not
	eq(table.concat(declaredTwice("local a, show = X.a, X.show\nlocal function f()\n\tlocal show = 1\nend\nlocal function show(x) end\nlocal b"), ", "),
		"show (lines 1 and 5)", "a helper taken from a module and declared again")
	local bad = {}
	for _, name in ipairs(FILES) do
		for _, d in ipairs(declaredTwice((read("Wuber/UI/Driver/" .. name .. ".lua")))) do bad[#bad + 1] = name .. ".lua: " .. d end
	end
	eq(#bad, 0, "declared twice:\n  " .. table.concat(bad, "\n  "))
end)

test("v3 cut driver: every source line the text fit known list names stands in its file", function()
	-- how long each file of the addon is; a name two folders share counts as its longest
	local long = {}
	for path in read("Wuber/Wuber.toc"):gmatch("[^\n]+") do
		path = path:match("^%s*([^#%s][^\n]-%.lua)%s*$")
		if path then
			path = path:gsub("\\", "/")
			local name = path:match("([^/]+)$")
			local _, n = read("Wuber/" .. path):gsub("\n", "\n")
			long[name] = math.max(long[name] or 0, n)
		end
	end
	ok((long["State.lua"] or 0) > 100, "control: the files are read")
	local bad, seen = {}, 0
	for loc, keys in pairs(dofile(root .. "/tests/locale/fit_known.lua").sweep) do
		for key in pairs(keys) do
			local name, at = key:match(" | ([%w_]+%.lua):(%d+)")
			if name then
				seen = seen + 1
				if tonumber(at) > (long[name] or 0) then
					bad[#bad + 1] = ("%s | %s (%s has %s lines)"):format(loc, key, name, tostring(long[name] or "no"))
				end
			end
		end
	end
	table.sort(bad)
	ok(seen > 0, "control: the list names source lines")
	eq(#bad, 0, "lines that are not there; the layout check of that screen and language prints the key to write "
		.. "(lua5.1 tools/layout-check.lua --languages-only --locales <xxYY> --screen <shot>):\n  " .. table.concat(bad, "\n  "))
end)

local LOCALES = { "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

test("v3 cut driver: the raid controls' Warlocks pill has Advertise's place and holds its word whole in every language", function()
	local TL = dofile(root .. "/tools/preview/textlayout.lua")
	for _, loc in ipairs(LOCALES) do
		local w = T.newWorld()
		w:setLocale(loc)
		local a = T.driver(w, T.ANITA, { spot = "Undercity" })
		w:advance(15)
		T.openDrive(a)
		a.W.UI.ShowDrive("console")
		w:advance(1)
		a.W.Drive.SetMode("raid")
		w:advance(1)
		a.W.Driver.RefreshNow()
		w:advance(1)
		local v = a.W.Driver.ui.console
		ok(v.pick:IsVisible() and not v.advert:IsVisible(), loc .. ": Warlocks shows and Advertise does not")
		eq(v.pick:GetWidth(), v.advert:GetWidth(), loc .. ": it has Advertise's width")
		local word, label = a.W.L["Warlocks"], v.pick.label
		eq(label.wuberText, word, loc .. ": its word")
		-- the word in the label's full font with the row's own margin (1.08), in the label's room: this pill's label is held 10
		-- from each side, not half the pill's height
		local probe = a.W.Theme.Text(a.env.UIParent, "body", "white", "LEFT", label.wuberWeight or "medium")
		a.W.Theme.SetFont(probe, label.wuberBase, label.wuberWeight or "medium")
		local path, px = probe:GetFont()
		probe:Hide()
		local need, room = TL.width(path, px, word) * 1.08, label:GetRight() - label:GetLeft()
		ok(room > 40 and room < v.pick:GetWidth(), loc .. ": control: the label's room lies inside the pill")
		ok(need > 0 and need <= room, ("%s: '%s' needs %.0f of %.0f"):format(loc, word, need, room))
		T.clean(w)
	end
end)
