-- Cases taken out of tests/r28/r28_n_why_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
-- (3.0.0: the lines of the login tip and of the first-open guide went with them: neither waits for anything any more.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local WHY = {
	{ "UI.Bird", "Why" }, { "UI.Driver.Customers", "WhyInvite" }, { "UI.Rider.Home", "WhyUsual" },
	{ "UI.Rider.Home", "WhyBounty" }, { "Net.Update", "Why" },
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

local function rider(w, saved, opts)
	opts = opts or {}
	local c = T.rider(w, T.TESTCHAR, { saved = saved or { Wuber = { coach = true } }, version = opts.version,
		screenW = opts.screenW, screenH = opts.screenH })
	w:advance(2)
	return c, c.W
end

test("r28 REC-01: a surface whose Why throws is skipped and the others still print", function()
	local w = T.newWorld()
	local c, W = rider(w)
	stubAll(W, {
		["UI.Bird.Why"] = function() error("boom") end,
		["Net.Update.Why"] = function() return "Update notice: not during a ride." end,
	})
	local mark = #c.chatLines
	W.SlashCommand("why")
	local lines = printed(c, mark)
	eq(#lines, 2, "top line and one: " .. table.concat(lines, " / "))
	ok(has(lines, "Update notice: not during a ride."), "the other line prints")
	ok(not has(lines, "boom"), "the error is not printed")
	T.clean(w)
end)
