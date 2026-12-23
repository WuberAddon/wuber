-- tests/attacks/list_test.lua: keeps the safety tests of this folder honest. None can go missing, be skipped or be left without a
-- proof: every attack below has a test, every green one has a break that turns it red, every known red has a change that turns it
-- green, and every one of those changes still fits today's source. Run through tests/run.lua.
local T = ...
if os.getenv("WUBER_PROVE") == "1" then return end -- (that run is the proof itself: tests/lib/attacks.lua)
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local FILES = {} -- every test file of this folder but this one
for _, path in ipairs(H.listFiles(T.dir .. "/attacks", "lua")) do
	local name = path:match("([%w_]+)_test%.lua$")
	if name and name ~= "list" then FILES[#FILES + 1] = name end
end

-- "a b" and "x y" -> every pair a-x a-y b-x b-y
local EXPECTED = {
	{ "shown-page-price shown-page-place shown-place-price shown-place-driver shown-home-price shown-home-driver", "before after stuck drawn" },
	{ "better-page better-place better-home", "after stuck drawn" },
	{ "later limit", "place home" },
	{ "came-page came-place came-home double-page double-place dearer-place dearer-home", "after stuck drawn" },
	{ "double-home", "stuck" },
	{ "unread-page-place unread-page-house unread-page-cover", "after stuck drawn" },
	{ "moved-double moved-held pick-page pick-home raincheck-off raincheck-switch", "after stuck drawn" },
	{ "first-page first-place first-home", "after drawn" },
	{ "moved-tapped", "home" },
	{ "drag", "page place home" },
	{ "switch-page switch-place switch-home", "after stuck drawn" },
	{ "shown-page-house shown-page-cover", "before after stuck drawn" },
	{ "favourite-place favourite-home unread-page unread-place unread-home", "after stuck drawn" },
	{ "yes-dearer", "page page-fight place next" },
	{ "driver-fights", "asked cancelled" },
	{ "cancel-hop cancel-ask cancel-ride cancel-yes cancel-silent cancel-invited cancel-ingroup cancel-summoning", "after stuck drawn" },
	{ "cancel", "moved sliding next-page next-place next-home later-stuck later-drawn" },
	{ "words-request-de words-moved-de words-place-de words-finding-de words-ride-de words-joined-de words-home-de words-tiles-de "
		.. "words-request-ru words-moved-ru words-place-ru words-finding-ru words-ride-ru words-joined-ru words-home-ru words-tiles-ru", "stuck drawn" },
	{ "fresh", "page place home go heard share" },
	{ "halves", "page place home" },
	{ "request-next", "page place home" },
	{ "edge-cancel", "quiet stuck drawn" },
	{ "sheet", "page place cancel share" },
	{ "big-sheet big-card", "calm fight" },
	{ "reach", "page place home cancel-finding cancel-found" },
	{ "row", "opens ride" },
	{ "status", "look tried" },
	{ "big-gone", "shut open" },
	{ "ask", "price-10000 price-15000 price-20000 served books-nothing hands-over hands-over-tried zone" },
	{ "rings", "ask tile moved" },
	{ "reload", "ride" },
}

-- the attacks the files of this folder really register: id -> how often
local function registered()
	ok(#FILES >= 10, "the test files of tests/attacks: " .. #FILES)
	local seen = {}
	local spy = setmetatable({ test = function(name)
		local id = name:match("^attack ([%w%-]+)")
		ok(id, "a test here that is no attack: " .. name)
		seen[id] = (seen[id] or 0) + 1
	end }, { __index = T })
	for _, file in ipairs(FILES) do assert(loadfile(T.dir .. "/attacks/" .. file .. "_test.lua"))(spy) end
	return seen
end

test("attacks list: every attack has its test, once, and no test is missing from the list", function()
	local seen = registered()
	local n = 0
	for _, row in ipairs(EXPECTED) do
		for a in row[1]:gmatch("%S+") do
			for b in row[2]:gmatch("%S+") do
				local id = a .. "-" .. b
				eq(seen[id], 1, "tests for attack " .. id)
				seen[id], n = nil, n + 1
			end
		end
	end
	eq(next(seen), nil, "an attack that is not in EXPECTED here")
	ok(n >= 180, "attacks: " .. n)
end)

test("attacks list: no safety test is put off or skipped", function()
	for _, file in ipairs(FILES) do
		local text = T.readFile(T.dir .. "/attacks/" .. file .. "_test.lua")
		ok(text, "missing: tests/attacks/" .. file .. "_test.lua")
		for _, word in ipairs({ "pending", "HAVE_UI", "T.test(", "os.getenv", "needUI" }) do
			ok(not text:find(word, 1, true), "tests/attacks/" .. file .. "_test.lua has \"" .. word .. "\": a safety test always runs, through A.attack")
		end
	end
end)

test("attacks list: every known red is a real attack with its reason, its step and a way to go green", function()
	local seen = registered()
	local fixed, broken = {}, {}
	for _, entry in ipairs(A.breaks) do
		for _, id in ipairs(entry.proves) do
			ok(seen[id], "\"" .. entry.name .. "\" names an attack that does not exist: " .. id)
			if entry.fix then fixed[id] = true else broken[id] = true end
		end
	end
	for id, red in pairs(A.red) do
		ok(seen[id], "a known red without a test: " .. id)
		ok(red.why and red.broken and red.broken ~= "" and type(red.step) == "number", id .. " says why, which promise breaks and which step mends it")
		if red.waits then
			ok(seen[red.waits] and not A.red[red.waits] and broken[red.waits], id .. " waits for a screen: " .. red.waits
				.. " must run the same contract, green and proven, on today's nearest one")
		else
			ok(fixed[id], id .. " has no `fix` entry in tests/attacks/breaks.lua: nothing shows that the test can go green")
		end
	end
	for id in pairs(seen) do
		if not A.red[id] then ok(broken[id], id .. " is green and has no entry in tests/attacks/breaks.lua: nothing shows that it can go red") end
	end
end)

test("attacks list: every change of tests/attacks/breaks.lua still fits the addon's source", function()
	for _, entry in ipairs(A.breaks) do
		local done = {}
		for _, e in ipairs(entry.edits) do
			if not done[e.file] then
				done[e.file] = true
				local was = A.source(e.file)
				local text, why = A.changed(entry, e.file, was)
				ok(text, tostring(why) .. ". The code moved: make the same change to the new code, then run bash tests/attacks/prove.sh")
				ok(text ~= was, entry.name .. " changes nothing in " .. e.file)
				ok(loadstring(text, "@" .. e.file), entry.name .. ": " .. e.file .. " does not parse")
			end
		end
	end
end)

test("attacks list: version 3 is not released with a known red", function()
	local toc = T.readFile(H.ADDONS.Wuber .. "/Wuber.toc")
	local major, rest = toc:match("## Version:%s*(%d+)%.([^\r\n]*)")
	ok(major, "the version in Wuber.toc")
	if tonumber(major) >= 3 and not rest:find("%a") then eq(next(A.red), nil, "known reds left in " .. major .. "." .. rest) end
end)

test("attacks list: a known red passes only on its own bug, and goes red when the bug is fixed", function()
	local fn
	local spy = setmetatable({ test = function(_, body) fn = body end }, { __index = T })
	local B = dofile(T.dir .. "/lib/attacks.lua")(spy)
	B.red = { bug = { broken = "the price shown" } }
	local function outcome(id, body)
		B.attack(id, "x", body)
		local won, err = pcall(fn)
		return won, tostring(err)
	end
	eq(outcome("bug", function() B.promise(false, "the price shown is asked") end), true, "its own bug: green")
	local won, err = outcome("bug", function() end)
	ok(not won and err:find("FIXED", 1, true), "the bug is gone: red, and it says what to do")
	won, err = outcome("bug", function() B.promise(false, "another thing") end)
	ok(not won and err:find("another promise broke", 1, true), "another promise breaks: red")
	won, err = outcome("bug", function() ok(false, "control: the price shown") end)
	ok(not won and err:find("another reason", 1, true), "the scene does not build: red")
	eq(outcome("sound", function() end), true, "an attack that is not in the list passes when its body does")
	eq(outcome("sound", function() B.promise(false, "the price shown") end), false, "and fails when a promise breaks")
end)
