-- A player report (2.5.0): "why does the window have to be open the whole time, when I click on the minimap icon it
-- doesn't close as long as I host". Hosting does not need the window: a click on the minimap button closes it while
-- open, and what stays on screen is the floating big button with its mini list (Drive.Button, UI.Driver.Mini), which
-- the summons need a real click on. Settings: "Big button on screen" - "Only in Wuber" hides it with the window.
-- Every click here goes through the topmost frame where the minimap button is drawn (Client:click).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA = "Ana Smith"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

-- a Warlock runner, open, the window up on the Drive tab (the big button docked in its slot)
local function setup()
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK",
		saved = { Wuber = { chars = { [key(ANA)] = { wizard = true, captain = "", runner = true } } } } })
	T.settle(w)
	ok(a.W.Drive.SetOpen(true), "control: open")
	w:advance(2)
	a.W.UI.Toggle(true)
	w:advance(2.5)
	a:clickText("Drive")
	w:advance(2)
	ok(a.env.WuberFrame:IsVisible(), "control: the window is up")
	eq(a.W.Drive.Button.Floating(), false, "control: the big button is docked in the Drive tab")
	return w, a
end

local function clickMinimap(w, a)
	a:click(a.env.WuberMinimapButton) -- fails if anything else is on top there
	w:advance(1.5)
end

test("minimap while hosting 1: a click on the minimap button closes the window; the floating big button and its list stay", function()
	local w, a = setup()
	clickMinimap(w, a)
	ok(not a.env.WuberFrame:IsShown(), "the window is closed")
	ok(a.W.Drive.IsOpen(), "still open to riders: hosting does not need the window")
	ok(a.W.Drive.Button.Floating(), "the big button floats now")
	ok(a.env.WuberDriveButton:IsVisible(), "the floating big button is on screen")
	ok(a.env.WuberDriveMini and a.env.WuberDriveMini:IsVisible(), "with its mini list under it")
	clickMinimap(w, a)
	ok(a.env.WuberFrame:IsVisible(), "a second click opens the window again")
	clickMinimap(w, a)
	ok(not a.env.WuberFrame:IsShown(), "and a third closes it")
	T.clean(w)
end)

test("minimap while hosting 2: in combat the click closes the window too; the docked button is only made invisible", function()
	local w, a = setup()
	w:enterCombat(a)
	w:advance(0.5)
	clickMinimap(w, a)
	ok(not a.env.WuberFrame:IsShown(), "the window is closed in combat")
	eq(a.env.WuberDriveButton:GetAlpha(), 0, "the secure button cannot move or hide in a fight: it is made invisible")
	w:leaveCombat(a)
	w:advance(1.5)
	ok(a.W.Drive.Button.Floating(), "after the fight it floats")
	eq(a.env.WuberDriveButton:GetAlpha(), 1, "and is seen again")
	T.clean(w)
end)

test("minimap while hosting 3: with Big button on screen set to Only in Wuber, nothing stays after the window closes", function()
	local w, a = setup()
	a.W.Drive.Button.SetShown(false)
	w:advance(1)
	clickMinimap(w, a)
	ok(not a.env.WuberFrame:IsShown(), "the window is closed")
	ok(not a.env.WuberDriveButton:IsVisible(), "no floating big button")
	ok(not (a.env.WuberDriveMini and a.env.WuberDriveMini:IsVisible()), "no mini list")
	ok(a.W.Drive.IsOpen(), "still open to riders")
	T.clean(w)
end)
