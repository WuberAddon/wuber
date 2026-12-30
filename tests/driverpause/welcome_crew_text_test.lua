-- (2.4.8 crew-ready rule) A Warlock who has not set up driving sees the Drive tab's first page. Since 2.4.8 a driver opens only with two
-- others in the group, so the page must not promise driving alone, and then refuse Open. (3.0.0) The page is the crew setup: it says how
-- many are missing, its button finds them, and the button's tooltip says what the rule means for riders.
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

test("welcome crew text 1: the Drive tab's first page never promises driving alone", function()
	local w, a = welcome()
	local v = a.W.Mod("UI.Driver.Wizard").view
	ok(v and v.main:IsVisible(), "the page is up")
	eq(a.W.Drive.CrewShort(), true, "a Warlock on their own: the crew rule refuses Open")
	eq(#a:findText("[Aa]lone"), 0, "nothing on it says alone") eq(#a:findText("on your own"), 0)
	eq(v.head:GetText(), "You need 2 clickers", "it says how many are missing")
	eq(v.main.label:GetText(), "Invite a friend", "and the button is not Start")
	T.clean(w)
end)

test("welcome crew text 2: the button's tip says when riders see the driver, and does not say drive on your own", function()
	local w, a = welcome()
	local t = tipText(a.W.Mod("UI.Driver.Wizard").view.main)
	ok(type(t) == "string", "the button has a tip")
	ok(not tostring(t):find("on your own", 1, true), "the tip does not promise driving on your own: " .. tostring(t))
	ok(tostring(t):find("Riders don't see you until your crew is complete.", 1, true), "the tip says that the crew comes first: " .. tostring(t))
	T.clean(w)
end)
