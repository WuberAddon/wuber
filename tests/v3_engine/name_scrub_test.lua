-- tests/v3_engine/name_scrub_test.lua: taking players' names out of a text is a rule of the engine (Core/Words.lua), not of the bug
-- report's sheet. The list of requests Wuber was unsure about (Drive/Careful.lua) asked the sheet for it: with that file rebuilt or
-- missing, nothing was kept, or worse, what was kept could go out as it was.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(1)
	return w, d, d.W, d.W.Drive
end

test("v3 engine: a request Wuber was unsure about is kept without names, also when there is no bug report sheet", function()
	local w, _, W, DR = driver()
	W.UI.Bug = nil
	eq(DR.RecordUnsure("dan miller here, need a ride with Cal-Forever pls", "unclear", "Dan Miller"), true, "kept")
	local log, clean = DR.UnsureLog()
	eq(clean, true, "and the reader is told the names are out")
	eq(log[1], "<name> here, need a ride with <name> pls", "no name in it")
	eq(DR.RecordUnsure("asked by eve: ride?", "unclear", "Someone Else"), true, "a line with a name nobody here knows yet")
	eq(DR.UnsureLog()[2], "asked by eve: ride?", "control: not known")
	DR.RecordUnsure("ride pls", "unclear", "Eve Hill")
	eq(DR.UnsureLog()[2], "asked by <name>: ride?", "known now: taken out when the list is read")
	T.clean(w)
end)

test("v3 engine: W.ScrubNames and W.NameScrubber: known names, their spellings, a name with a realm, a battletag", function()
	local w, _, W = driver()
	eq(W.ScrubNames("add Dan#98765 for sum", "Dan Miller"), "add <name> for sum", "no number left behind")
	eq(W.ScrubNames("Dan-Miller, dan miller and Danny", "Dan Miller"), "<name>, <name> and Danny", "every spelling, whole words only")
	eq(W.ScrubNames("ask Zed-Argent about Alt-1"), "ask <name> about Alt-1", "a realm behind it, and what only looks like one")
	eq(W.ScrubNames("whisper Player#98765 for sum"), "whisper <battletag> for sum", "a battletag")
	eq(W.ScrubNames(""), "", "nothing")
	eq(W.ScrubNames(nil), "", "no text at all")
	local scrub = W.NameScrubber({ "Dan Miller", "Cal Hart" }, { ["Bea Jones"] = true }, true)
	eq(scrub("Bea Jones, Cal, Bea and Anita"), "player 1, player 2, player 1 and me", "numbered: the same player keeps the number")
	eq(scrub("Dan and Zed-Argent"), "player 3 and player 4", "it goes on counting")
	eq(scrub("Cal and Yan-Argent", true), "player 2 and Yan-Argent", "known names only")
	T.clean(w)
end)

test("v3 engine: the bug report's own names for it still work, and say the same", function()
	local w, _, W = driver()
	local Bug = W.UI.Bug
	for _, s in ipairs({ "add Dan#98765 for sum", "ask Zed-Argent about Alt-1", "Anita Lift and Eve", "" }) do
		eq(Bug.ScrubNames(s, "Dan Miller", { Eve = true }), W.ScrubNames(s, "Dan Miller", { Eve = true }), "ScrubNames: " .. s)
		eq(Bug.MakeNameScrubber("Dan Miller", { Eve = true })(s), W.NameScrubber("Dan Miller", { Eve = true })(s), "MakeNameScrubber: " .. s)
	end
	T.clean(w)
end)

test("v3 engine: no engine file asks the bug report's sheet", function()
	local files, root = T.H.tocFiles("Wuber")
	local n = 0
	for _, file in ipairs(files) do
		file = file:gsub("\\", "/")
		if not file:find("^UI/") then
			local f = assert(io.open(root .. "/" .. file, "rb"))
			local text = f:read("*a"):gsub("%-%-[^\n]*", "")
			f:close()
			n = n + 1
			for _, name in ipairs({ "UI.Bug", "MakeNameScrubber" }) do ok(not text:find(name, 1, true), file .. " names " .. name) end
		end
	end
	ok(n > 80, "control: the engine's files were read (" .. n .. ")")
end)
