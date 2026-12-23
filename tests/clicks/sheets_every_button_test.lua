-- Every sheet that can lie over the window, over every invisible button Wuber has, on the page where that button is (the scenes: tests/lib/click_scenes.lua).
-- An open sheet puts every invisible button away: a click on the sheet asks, cancels, posts, whispers, kicks and targets nothing. When it is shut the button is whole
-- again and works. And no button and no sheet can be added to the addon without a scene here.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local O = dofile(T.dir .. "/lib/overlays.lua")
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)

for _, name in ipairs(O.NAMES) do
	for _, scene in ipairs(C.BUTTONS[name] or {}) do
		test("clicks sheets: every sheet over " .. scene[1] .. " takes its own clicks, and the button works again when it is shut", function()
			local S = scene[2]({})
			local w, c = S.w, S.c
			C.clean(c, "before")
			for _, s in ipairs(C.anywhere(c)) do
				s[2]()
				C.looks(w, c, s[1] .. " open")
				eq(H.visible(S.b), false, s[1] .. " open: the invisible button is away")
				C.clickSheet(S, s[1] .. " open")
				s[3]()
				w:advance(1.5)
				local all, got = O.reach(c, S.pill, S.b)
				ok(H.visible(S.pill) and all == O.ALL and got == O.ALL, s[1] .. " shut: the button is whole again (" .. got .. " of " .. all .. ")")
			end
			-- (and C.state does see what this button does)
			local before = C.state(S)
			c:clickOn(S.pill)
			w:advance(1)
			ok(C.state(S) ~= before, "a click on the button itself works")
			-- (the fake game does not know "/use item:<id>", the scroll hop's own line: the only thing it may say)
			if name == "WuberScrollHopButton" then
				eq(#w.violations, 1, "one line the fake game does not know")
				ok(w.violations[1]:find("/use item:213548", 1, true), "the scroll's own: " .. w.violations[1])
			end
			T.clean(w, { violations = name == "WuberScrollHopButton" })
		end)
	end
end

test("clicks sheets: every invisible button the addon makes has a scene here", function()
	local src = T.readFile(H.ADDONS.Wuber .. "/UI/Secure.lua")
	local known, n = {}, 0
	for _, name in ipairs(O.NAMES) do
		known[name] = true
		ok(C.BUTTONS[name] and #C.BUTTONS[name] > 0, name .. " has no scene in tests/lib/click_scenes.lua")
	end
	for name in src:gmatch('[%w_]+%("(Wuber%w+Button)"') do
		n = n + 1
		ok(known[name], name .. " is not in O.NAMES (tests/lib/overlays.lua)")
	end
	eq(n, #O.NAMES, "buttons made in UI/Secure.lua")
end)

-- where the addon builds its sheets, and the test that lays each over the buttons of its page
-- (3.0.0: the login tip and the "Have a Warlock friend?" card are no sheets now, but cards beside the window: sheets_over_test and
-- v3_cards/draw_test)
local SHEETS = {
	["UI/Bug.lua"] = { 1, "C.anywhere: one line builds both, Report a bug (also Improve Wuber and Network report) and Send feedback" },
	["UI/Moments.lua"] = { 1, "C.anywhere: Raincheck" },
	["UI/Driver/Customers.lua"] = { 1, "sheets_over_test: note, on the Drive tab" },
	["UI/Driver/Demand.lua"] = { 1, "sheets_over_test: demand, on the Drive tab" },
	["UI/Driver/Reach.lua"] = { 1, "sheets_over_test: reach, on the Drive tab" },
	["UI/Driver/Sheets.lua"] = { 6, "sheets_over_test: sheet, gflist, raidpick, menu, shift, on the Drive tab" },
	["UI/Rider/Shelf.lua"] = { 1, "not laid over one: the Trips page, where it opens, has no invisible button of its own" },
}
test("clicks sheets: every sheet the addon builds is laid over the buttons by a test", function()
	local toc = T.readFile(H.ADDONS.Wuber .. "/Wuber.toc")
	local seen = {}
	for line in toc:gmatch("[^\r\n]+") do
		local file = line:match("^%s*([^#%s].-%.lua)%s*$")
		if file then
			file = file:gsub("\\", "/")
			local n = 0
			for code in (T.readFile(H.ADDONS.Wuber .. "/" .. file) or ""):gmatch("[^\r\n]+") do
				if not code:find("^%s*%-%-") and code:find("T%.Sheet%(") and not code:find("function T%.Sheet") then n = n + 1 end
			end
			if n > 0 then
				seen[file] = true
				eq(n, SHEETS[file] and SHEETS[file][1] or 0, "sheets built in " .. file .. " (a new one: lay it over the buttons of its page in a test, then count it here)")
			end
		end
	end
	for file in pairs(SHEETS) do ok(seen[file], file .. " builds no sheet any more") end
end)
