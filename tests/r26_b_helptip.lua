-- Round 26 B: /wuber tips calls UI.Tips.ShowAgain; Help's Replay starts the guide.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function open()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	return w, r, r.W
end

test("r26 B: Help has no Show a tip row (3.0.0): /wuber tips calls UI.Tips.ShowAgain once", function()
	local w, r, W = open()
	local n, s = 0, 0
	local m = W.Mod("UI.Tips")
	m.ShowAgain = function() n = n + 1 return true end
	m.ShowNow = function() s = s + 1 end
	W.UI.OpenHelp("settings")
	w:advance(1)
	eq(W.UI.settings.help.tip, nil, "no such button")
	eq(#r:findText("Show a tip", false, true), 0, "nor the words")
	r.env.SlashCmdList.WUBER("tips")
	eq(n, 1, "ShowAgain called once"); eq(s, 0, "ShowNow not used")
end)

test("r26 B: a tip that cannot come is said in chat", function()
	local w, r, W = open()
	local m = W.Mod("UI.Tips")
	m.ShowAgain = function() return false, "combat" end
	local said = #r.chatLines
	r.env.SlashCmdList.WUBER("tips")
	eq(#r.chatLines, said + 1, "one line")
	ok(r.chatLines[#r.chatLines]:find("No tip now: try again out of combat.", 1, true), tostring(r.chatLines[#r.chatLines]))
end)

test("r26 B: Help's Replay shuts Settings and starts the guide on Ride's Home, also for a player who has read it", function()
	local w, r, W = open()
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(3)
	ok(not W.UI.state.coaching, "it does not come by itself")
	W.UI.OpenHelp("settings")
	w:advance(1)
	local btn = W.UI.settings.help.coach
	ok(btn and btn:GetScript("OnEnter"), "the button, with a tooltip")
	r:scrollIntoView(btn)
	w:advance(1)
	r:clickOn(btn)
	w:advance(3)
	local ui = W.UI.state
	ok(not ui.settingsOpen, "Settings is shut")
	eq(ui.tab, "Ride") eq(ui.screen, "home")
	ok(ui.coach and ui.coach:IsVisible(), "the guide shows")
	ok(#r:findText("Tip 1 of 5") > 0, "from the first tip")
end)
