-- (2.5.1) A CurseForge player who hosts thought the Wuber window had to stay open the whole time. It does not: the
-- minimap click closes it, and the big button (with its mini list) stays on screen and keeps hosting. The Drive tab's
-- "Waiting for riders" card now says so in one line under it. With "Big button on screen: Only in Wuber" the button
-- goes with the window, so the line says the window is needed instead. Tests 1 and 2 fail on 2.5.0 (no such line);
-- 3 is a guard (nothing is said while closed). Every check reads the texts the screen shows.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"
local STAYS = "You can close this window. The big button stays on screen and keeps hosting."
local NEEDED = "Keep this window open to summon. The big button is set to show only in Wuber."

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function shows(a, text)
	for _, t in ipairs(a:visibleTexts()) do if plain(t) == text then return true end end
	return false
end

-- a Warlock runner with a complete crew (BEA and CAL in the group), on the Drive tab
local function setup(button)
	local crew = { { name = BEA, role = "lock", app = false }, { name = CAL, role = "lock", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local saved = { Wuber = { coach = true, chars = chars } }
	if button then saved.Wuber.drive = { button = button } end
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", crewRule = true, saved = saved })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "WARLOCK" }) end
	T.settle(w)
	w:group({ ANA, BEA, CAL })
	w:advance(2)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	return w, a, a.W.Drive
end

-- opened by a click on the Drive screen's Open pill, as the player does
local function openByClick(w, a, DR)
	T.clickGo(a)
	w:advance(2)
	ok(DR.IsOpen(), "the Open click opened the driver")
	a.W.Driver.RefreshNow()
	w:advance(1)
end

local function closeWindow(w, a)
	a.W.UI.Toggle()
	w:advance(2)
	ok(not (a.W.UI.frame and a.W.UI.frame:IsShown()), "the window closed")
end

test("close window line 1: hosting with nobody waiting, the Drive tab says the window can be closed, and it can", function()
	local w, a, DR = setup()
	openByClick(w, a, DR)
	ok(shows(a, "It can take a while. That is normal."), "control: the waiting room card is up")
	ok(shows(a, STAYS), "the line under the card says the window can be closed")
	ok(not shows(a, NEEDED), "not the Only-in-Wuber line")
	closeWindow(w, a)
	ok(DR.button and DR.button:IsShown(), "the big button stays on screen with the window closed")
	ok(DR.IsOpen(), "and the service is still open (hosting)")
	T.clean(w)
end)

test("close window line 2: with 'Big button on screen: Only in Wuber' it says the window is needed instead", function()
	local w, a, DR = setup({ shown = false })
	openByClick(w, a, DR)
	ok(shows(a, NEEDED), "the line says to keep the window open")
	ok(not shows(a, STAYS), "and does not claim the button stays")
	closeWindow(w, a)
	ok(not (DR.button and DR.button:IsShown()), "the big button really goes with the window")
	T.clean(w)
end)

test("close window line 3: closed, nothing is said about closing the window", function()
	local w, a, DR = setup()
	ok(not DR.IsOpen(), "control: closed")
	ok(shows(a, "You're closed"), "control: the closed card is up")
	ok(not shows(a, STAYS) and not shows(a, NEEDED), "no window line while closed")
	T.clean(w)
end)
