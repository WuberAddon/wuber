-- The tour's extra shots stand in one file per part (tests/v3_<part>/tour.lua). This keeps the parts from losing one:
-- every file loads, every shot file is named once, no two entries share a place, and nothing fails without a word.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local LAYOUT = T.dir .. "/layout"

local function tour() return dofile(LAYOUT .. "/extra_screens.lua") end

test("tour: every part's list loads, and every entry has a place of its own and one way to run", function()
	local X = tour()
	local list = X.entries()
	eq(table.concat(X.errors, " | "), "", "lists that do not load")
	ok(#list >= 90, "entries: " .. #list) -- (91 until the coupons went: 75fe709; 94 until the Clickers tab and its toast went: 3fcef7f; 98 until "more room on Ride home" went with the old Ride home: 35f90cd; 97 until the card of an update went: 21e1218; 96 until the cards that came by themselves went: 03125f8; 92 until the Drive page's Join card went: 7a3b592)
	local at = {}
	for _, e in ipairs(list) do
		local who = e.part .. ", at " .. tostring(e.at)
		eq(type(e.at), "number", who)
		eq(at[e.at], nil, who .. ": the place is taken")
		at[e.at] = e.part
		ok((type(e.install) == "function") ~= (type(e.file) == "string"), who .. ": install or file, one of them")
	end
end)

test("tour: every file of shots in tests/layout is named by one part, once", function()
	local named = {}
	for _, e in ipairs(tour().entries()) do if e.file then named[e.file] = (named[e.file] or 0) + 1 end end
	local bad, n = {}, 0
	for _, path in ipairs(H.listFiles(LAYOUT, "lua")) do
		local name = path:match("[^/\\]+$")
		if (name:match("_screens%.lua$") and name ~= "extra_screens.lua") or name == "sheet_states.lua" then
			n = n + 1
			if named[name] ~= 1 then bad[#bad + 1] = name .. " (" .. (named[name] or 0) .. ")" end
			named[name] = nil
		end
	end
	for name in pairs(named) do bad[#bad + 1] = name .. " (there is no such file)" end
	eq(table.concat(bad, ", "), "", "files named never or twice")
	ok(n >= 70, "files of shots: " .. n)
end)

test("tour: on a real client every entry runs, and no shot comes twice", function()
	local lab = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
	if not H.exists(lab .. "/WuberLab.toc") then return end
	H.ADDONS.WuberLab = lab
	local w = T.newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	T.settle(w)
	local X, L = tour(), c.ns.WuberLab
	local added = X.install(L, c.W)
	eq(table.concat(X.errors, " | "), "", "entries that could not run")
	ok(#added >= 300, "shots added: " .. #added)
	local seen, twice = {}, {}
	for _, id in ipairs(added) do
		if seen[id] then twice[#twice + 1] = id end
		seen[id] = true
	end
	eq(table.concat(twice, ", "), "", "shots added twice")
	local there = {}
	for _, s in ipairs(L.PHOTO_SCREENS) do there[s.id] = true end
	for id in pairs(seen) do ok(there[id], "in the tour's list: " .. id) end
end)
