-- Round 25 T2: /wuber tips. Since 3.0.0 a tip comes only when it is asked for: "Login tips" is no switch any more, so the command only shows
-- one, and Settings has no such row.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local W = r.W
	local calls = {}
	local m = W.Mod("UI.Tips")
	m.ShowAgain = function() calls[#calls + 1] = "again" return true end
	m.ShowNow = function() calls[#calls + 1] = "now" return true end
	return w, r, W, calls
end

test("r25 B: /wuber tips shows one, whatever stands after it, and writes no switch", function()
	local _, _, W, calls = setup()
	local before = W.db.tipsOn
	W.SlashCommand("tips")
	eq(table.concat(calls, " "), "again")
	W.SlashCommand("tips off")
	eq(table.concat(calls, " "), "again again")
	eq(W.db.tipsOn, before, "nothing is turned off")
end)

test("r25 B: /wuber tips says why none comes, and without UI.Tips it does nothing", function()
	local w, r, W = setup()
	local m = W.Mod("UI.Tips")
	m.ShowAgain = function() return false, "combat" end
	local said = #r.chatLines
	W.SlashCommand("tips")
	eq(#r.chatLines, said + 1, "one line")
	ok(r.chatLines[#r.chatLines]:find("No tip now: try again out of combat.", 1, true), tostring(r.chatLines[#r.chatLines]))
	m.ShowAgain, m.ShowNow = nil, nil
	W.SlashCommand("tips")
	w:advance(1)
	eq(#r.chatLines, said + 1, "nothing")
end)

test("r25 B: Settings has no Login tips switch, nor its search words; Help has Replay", function()
	local w, r = setup()
	r.env.SlashCmdList.WUBER("settings")
	w:advance(1)
	local st = r.W.UI.settings
	eq(st.controls.tips, nil, "no switch")
	for _, e in ipairs(st.index or {}) do ok(e.label ~= "Login tips", "not in the search") end
	eq(r.W.Mod("UI.Settings.Rows").KEYWORDS["Login tips"], nil, "no words for it")
	r.W.UI.OpenHelp("settings")
	w:advance(1)
	ok(st.help.coach, "it is in Help")
end)
