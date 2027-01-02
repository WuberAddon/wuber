-- Round 28, group N (REC-01 part 1): /wuber why, and the Why lines of Skip the bird (UI.Bird). (The
-- login tip's, the first-open guide's and the milestone card's lines went in 3.0.0: nothing of theirs waits any more.)
-- For each rule: the world in that state, the surface really not shown, and the line naming that rule.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local WHY = {
	{ "UI.Bird", "Why" }, { "UI.Driver.Customers", "WhyInvite" }, { "UI.Rider.Home", "WhyUsual" },
	{ "UI.Rider.Home", "WhyBounty" },
}

-- every surface says nil, except the ones in over (name .. "." .. fn = function)
local function stubAll(W, over)
	for _, e in ipairs(WHY) do
		local m = W.Mod(e[1])
		m[e[2]] = over[e[1] .. "." .. e[2]] or function() return nil end
	end
end

-- the chat lines printed since mark
local function printed(c, mark)
	local out = {}
	for i = mark + 1, #c.chatLines do out[#out + 1] = tostring(c.chatLines[i]) end
	return out
end
local function has(lines, text)
	for _, l in ipairs(lines) do if l:find(text, 1, true) then return true end end
	return false
end
local function index(lines, text)
	for i, l in ipairs(lines) do if l:find(text, 1, true) then return i end end
	return nil
end

local function rider(w, saved, opts)
	opts = opts or {}
	local c = T.rider(w, T.TESTCHAR, { saved = saved or { Wuber = { coach = true } }, version = opts.version,
		screenW = opts.screenW, screenH = opts.screenH })
	w:advance(2)
	return c, c.W
end

---------------------------------------------------------------------------
-- The command
---------------------------------------------------------------------------

test("r28 REC-01: /wuber why with nothing hidden says Nothing is hidden right now.", function()
	local w = T.newWorld()
	local c, W = rider(w)
	stubAll(W, {})
	local mark = #c.chatLines
	W.SlashCommand("why")
	local lines = printed(c, mark)
	eq(#lines, 1, "one line: " .. table.concat(lines, " / "))
	ok(has(lines, "Nothing is hidden right now."), "the nothing line")
	T.clean(w)
end)

test("r28 REC-01: /wuber why lists each hidden thing under the top line, in the list's order", function()
	local w = T.newWorld()
	local c, W = rider(w)
	stubAll(W, {
		["UI.Rider.Home.WhyBounty"] = function() return "Your wish: not in combat." end,
		["UI.Rider.Home.WhyUsual"] = function() return "Your usual: nobody is open at Undercity." end,
		["UI.Bird.Why"] = function() return "Skip the bird: no flight map is open." end,
	})
	local mark = #c.chatLines
	W.SlashCommand("why")
	local lines = printed(c, mark)
	eq(#lines, 4, "top line and three: " .. table.concat(lines, " / "))
	ok(lines[1]:find("Hidden right now, and why:", 1, true), "the top line first")
	ok(index(lines, "Skip the bird") == 2 and index(lines, "Your usual") == 3 and index(lines, "Your wish") == 4,
		"in the list's order: " .. table.concat(lines, " / "))
	T.clean(w)
end)

test("r28 REC-01: surfaces with no Why function (group O's, absent) are skipped silently", function()
	local w = T.newWorld()
	local c, W = rider(w)
	stubAll(W, { ["UI.Bird.Why"] = function() return "Skip the bird: no flight map is open." end })
	W.Mod("UI.Driver.Customers").WhyInvite = nil
	W.Mod("UI.Rider.Home").WhyUsual = nil
	W.Mod("UI.Rider.Home").WhyBounty = 42 -- not a function
	W.Mod("UI.Moments").WhyMilestone = nil
	local mark = #c.chatLines
	W.SlashCommand("why")
	local lines = printed(c, mark)
	eq(#lines, 2, "top line and one: " .. table.concat(lines, " / "))
	ok(has(lines, "Skip the bird: no flight map is open."), "the bird line")
	T.clean(w)
end)
