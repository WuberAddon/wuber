-- Wuber Lab Bar, More, Network test (lab/WuberLabBar/NetTest.lua): the panel opens, every button runs without an
-- error, and the lines are saved for the report.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq

local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(BAR_DIR .. "/NetTest.lua") then
	test("lab network test panel: not found (skipped)", function() end)
	return
end

test("lab network test: every button runs, lines are saved, other channels' notices are not kept", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK" })
	T.settle(w)
	local chunk = assert(loadfile(BAR_DIR .. "/NetTest.lua"))
	setfenv(chunk, c.env)
	chunk("WuberLabBar", {})
	local P = c.env.WuberLabNetTest
	P.Toggle()
	ok(c.env.WuberLabNetTestFrame:IsShown(), "the panel opens")
	local names = {}
	for name in pairs(P.actions) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		local okRun, err = pcall(P.actions[name])
		ok(okRun, name .. ": " .. tostring(err))
		w:advance(12)
	end
	local saved = c.env.WuberLabBarDB.netCheck
	ok(#saved > #names / 2, "lines are saved")
	local before = #saved
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "", "", "1. General", "", 0, 1, 1, "General")
	eq(#saved, before, "another channel's notice is not kept")
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "BANNED", "", "", "5. WuberCheckA", "", 0, 0, 5, "WuberCheckA")
	eq(#saved, before + 1, "a notice about the test channel is kept")
	eq(#(c.errors or {}), 0, "no errors")
end)
