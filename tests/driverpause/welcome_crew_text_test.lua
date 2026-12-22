-- (2.4.8 crew-ready rule) A Warlock who has not set up driving sees the Drive tab's welcome page. Since 2.4.8 a
-- driver opens only with two others in the group, so the page must not promise driving alone: its second point
-- said "Drive alone, with friends, or multibox" and the "Just open the console" tip "Skip the setup and drive on
-- your own", and then Open was refused. The point drops "alone" (its length stays one line) and the tip says two
-- others are needed.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function welcome()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	a.crewRule = true
	w:advance(15)
	a.W.UI.Toggle(true)
	w:advance(1)
	a.W.UI.SelectTab("Drive")
	w:advance(3)
	return w, a
end

local function tipText(b)
	local tip = b and b.wuberTip
	if not tip then return nil end
	if type(tip.text) == "function" then return tip.text(b) end
	return tip.text
end

test("welcome crew text 1: the Drive welcome never promises driving alone", function()
	local w, a = welcome()
	local v = a.W.Driver.ui.welcome
	ok(v and v:IsShown(), "the welcome page is up")
	eq(a.W.Drive.CrewShort(), true, "a Warlock on their own: the crew rule refuses Open")
	eq(#a:findText("Drive alone"), 0, "no point says Drive alone")
	ok(#a:findText("Drive with friends or multibox") > 0, "the point keeps friends and multiboxing, without alone")
	T.clean(w)
end)

test("welcome crew text 2: the Just open the console tip does not say drive on your own", function()
	local w, a = welcome()
	a.W.SetAdvanced(true) -- (Simple does not show a Warlock this link)
	a.W.Driver.RefreshNow()
	w:advance(1)
	local v = a.W.Driver.ui.welcome
	ok(v and v.skip and v.skip:IsVisible(), "the link shows")
	local t = tipText(v and v.skip)
	ok(type(t) == "string", "the link has a tip")
	ok(not tostring(t):find("on your own", 1, true), "the tip does not promise driving on your own: " .. tostring(t))
	ok(tostring(t):find("two others in your group", 1, true), "the tip says two others are needed: " .. tostring(t))
	T.clean(w)
end)
