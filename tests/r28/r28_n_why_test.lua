-- Round 28, group N (REC-01 part 1): /wuber why, and the Why lines of the login tip card (UI.Tips),
-- Skip the bird (UI.Bird), the first-open guide (UI.Coach) and the update notice (Net.Update).
-- For each rule: the world in that state, the surface really not shown, and the line naming that rule.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local WHY = {
	{ "UI.Tips", "Why" }, { "UI.Bird", "Why" }, { "UI.Driver.Customers", "WhyInvite" }, { "UI.Rider.Home", "WhyUsual" },
	{ "UI.Rider.Home", "WhyBounty" }, { "UI.Coach", "Why" }, { "Net.Update", "Why" }, { "UI.Moments", "WhyMilestone" },
	{ "UI.WhatsNew", "Why" },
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
		["Net.Update.Why"] = function() return "Update notice: not in combat." end,
		["UI.Tips.Why"] = function() return "Login tip: not in combat." end,
		["UI.Bird.Why"] = function() return "Skip the bird: no flight map is open." end,
	})
	local mark = #c.chatLines
	W.SlashCommand("why")
	local lines = printed(c, mark)
	eq(#lines, 4, "top line and three: " .. table.concat(lines, " / "))
	ok(lines[1]:find("Hidden right now, and why:", 1, true), "the top line first")
	ok(index(lines, "Login tip") == 2 and index(lines, "Skip the bird") == 3 and index(lines, "Update notice") == 4,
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

---------------------------------------------------------------------------
-- Net.Update.Why: the update notice
---------------------------------------------------------------------------

local function upd(saved)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = saved, version = "2.3.0" })
	T.settle(w)
	return w, r, r.W, r.W.Mod("Net.Update")
end
local NEWER = function() return { Wuber = { coach = true, newer = { ver = "2.3.1", at = H.EPOCH } } } end

test("r28 REC-01: update notice: nothing known says nothing; known and shown says already shown", function()
	local w, r, W, Mod = upd({ Wuber = { coach = true } })
	eq(Mod.Why(), nil, "no newer version known")
	local w2, r2, W2, Mod2 = upd(NEWER())
	w2:advance(30)
	ok(Mod2.shown(), "control: the notice showed")
	eq(Mod2.Why(), "Update notice: already shown this session (Wuber 2.3.1 is out).", "the line")
	T.clean(w)
	T.clean(w2)
end)

test("r28 REC-01: update notice off, in combat, while summoning: not shown, Why names each", function()
	local saved = NEWER()
	saved.Wuber.updateNotes = false
	local w, r, W, Mod = upd(saved)
	w:advance(30)
	ok(not Mod.shown(), "off: not shown")
	eq(Mod.Why(), "Update notice: off (type /wuber updates on).", "off")
	T.clean(w)
	local w2, r2, W2, Mod2 = upd(NEWER())
	w2:enterCombat(r2)
	w2:advance(30)
	ok(not Mod2.shown(), "combat: not shown")
	eq(Mod2.Why(), "Update notice: not in combat.", "combat")
	w2:leaveCombat(r2)
	local DR = W2.Drive
	DR.Busy = function() return true end
	eq(Mod2.Why(), "Update notice: not while you are summoning.", "summoning")
	w2:advance(30)
	ok(not Mod2.shown(), "summoning: not shown")
	T.clean(w2)
end)
