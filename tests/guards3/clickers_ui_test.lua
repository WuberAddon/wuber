-- Guard tests for UI.Clickers (2.5.0): the Clickers tab and the Crew page card, clicked through the topmost frame.
-- Lines no older clickers test protected (issue 238, the mutation audit). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- A Warlock driver ANA whose crew is short (2 of 3 in the group) and a Wuber player DAN (a Mage) elsewhere.
local function setup()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	return w, a, d
end

-- guards Wuber/UI/Clickers.lua:55, :74, :129, :130, :133, :140, :143, :263, :270
test("guards3 238 ui 1: the board tab follows the asks by itself: rows, empty line, ages, the Offered button and its toast", function()
	local w, a, d = setup()
	d.W.UI.Toggle(true)
	ok(d.W.UI.SelectTab("Clickers"), "the tab opens")
	w:advance(1)
	local b = d.W.UI.ClickersBoard.Board()
	ok(b and b.empty:IsVisible(), "the empty board says so")
	a.W.Clickers.Ask(true)
	w:advance(5)
	local row = b.rows[1]
	ok(row and row:IsVisible(), "the row shows without the tab being opened again")
	ok(not b.empty:IsVisible(), "the empty line is hidden while a row shows")
	local function age() return tostring(row.below:IsVisible() and row.below.lines[1]:IsVisible() and row.below.lines[1]:GetText()) end
	ok(age():find("just now", 1, true), "a few seconds old reads just now: " .. age())
	w:advance(70)
	ok(age():find("1 min ago", 1, true), "the age is drawn again while the tab shows: " .. age())
	local toasts = 0
	local realToast, realSend = d.W.UI.Toast, d.W.SendTo
	d.W.UI.Toast = function() toasts = toasts + 1 end
	d.W.SendTo = function() return nil end
	d:clickOn(row.button)
	eq(toasts, 0, "no toast when the offer did not go")
	d.W.SendTo = realSend
	d:clickOn(row.button)
	d.W.UI.Toast = realToast
	eq(toasts, 1, "the toast when the offer went")
	eq(row.button.label:GetText(), d.W.UI.ClickersBoard.WORDS.offered, "the button says Offered")
	eq(row.button.inactive, true, "and is inactive")
	local heard = d.W.Mod("Net.Clickers").heard
	heard("Eve Two-Realm", "Eve Two", key("Eve Two"), { "A", "Stratholme", "0", "2", "H", "30" }, "CHANNEL")
	w:advance(1)
	ok(b.rows[2] and b.rows[2]:IsVisible(), "a second Warlock: a second row")
	local eve = b.rows[1] == row and b.rows[2] or b.rows[1]
	heard("Eve Two-Realm", "Eve Two", key("Eve Two"), { "E", "H" }, "CHANNEL")
	w:advance(1)
	ok(b.rows[1] == row and row:IsVisible() and not eve:IsVisible() and #b.rows == 1, "one stopped asking: the row no longer used is hidden")
	a.W.Clickers.Ask(false)
	w:advance(3)
	ok(not row:IsVisible(), "the Warlock stopped asking: the row is hidden")
	ok(not b.group:IsVisible(), "no rows: the group is hidden")
	ok(b.empty:IsVisible(), "the empty line again")
	T.clean(w)
end)

-- guards Wuber/UI/Clickers.lua:182, :217, :225, :246
test("guards3 238 ui 2: the Crew page card: its switch shows the ask, Add to crew drops that offer, a held ask still shows", function()
	local w, a = setup()
	a.W.UI.Toggle(true)
	T.openDrive(a)
	a.W.Driver.ShowScreen("crew")
	w:advance(1)
	local s = a.W.Driver.ui and a.W.Driver.ui.screens and a.W.Driver.ui.screens.crew
	s = s or (a.W.Mod("UI.Driver.Screens").st.screens.crew)
	local function draw() if s and s.update then s.update() end end
	eq(a.W.Clickers.Ask(true), true, "asking (not through the switch)")
	local heard = a.W.Mod("Net.Clickers").heard
	heard(DAN .. "-Realm", DAN, key(DAN), { "O", "H" }, "WHISPER")
	heard("Eve Two-Realm", "Eve Two", key("Eve Two"), { "O", "H" }, "WHISPER")
	w:advance(1)
	draw()
	local card = s and s.clickersCard
	ok(card and card:IsVisible(), "the card shows")
	eq(card and card.toggle.on, true, "its switch shows the ask")
	ok(card.rows[1] and card.rows[1]:IsVisible() and card.rows[2] and card.rows[2]:IsVisible(), "two offers")
	local first, second = card.rows[1], card.rows[2]
	ok(a:scrollIntoView(card.rows[1].btn), "the button scrolls into view")
	a:clickOn(card.rows[1].btn)
	w:advance(1)
	draw()
	eq(#a.W.Clickers.Offers(), 1, "Add to crew dropped that offer")
	eq(#card.rows, 1, "one row is left") eq(card.rows[1], second, "the other offer's") ok(not first:IsVisible(), "the row no longer used is hidden")
	local DR = a.W.Drive
	local busy = DR.Busy
	DR.Busy = function() return true end
	draw()
	DR.Busy = busy
	ok(card:IsVisible(), "a ride holds the ask: the card still shows so it can be switched off")
	T.clean(w)
end)
