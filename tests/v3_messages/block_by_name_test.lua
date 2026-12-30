-- Version 3, UI.Driver.Messages: a name typed into the Blocked page goes on the list with a click on Block. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function page()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	d.W.UI.Toggle(true)
	d.W.UI.SelectTab("Drive")
	d.W.UI.ShowDrive("blocked")
	w:advance(1)
	return w, d, d.W.UI.drive.screens.blocked, d.W.Drive
end
local function typed(w, d, s, name)
	d:type(s.search.edit, name, false)
	w:advance(0.2)
end

test("v3 blocked page: a typed name is blocked with a click, the box is empty again, and Unblock takes it off", function()
	local w, d, s, DR = page()
	ok(s.add:IsVisible(), "Block stands beside the box") ok(s.add.inactive, "nothing typed: nothing to click")
	d:clickOn(s.add) eq(#DR.BlockedList(), 0)
	typed(w, d, s, "  zed CARTER ")
	ok(not s.add.inactive, "a name: Block can be clicked")
	d:clickOn(s.add)
	w:advance(1)
	local e = DR.BlockEntry("zed carter")
	ok(e, "on the list") eq(e.reason, "blocked by hand") eq(e.hand, true)
	eq(s.search:Text(), "") ok(s.add.inactive)
	eq(s.rows.list[1].name:GetText(), "Zed Carter")
	d:clickOn(s.rows.list[1].btn)
	w:advance(1)
	eq(DR.BlockEntry("zed carter"), nil)
	T.clean(w)
end)

test("v3 blocked page: a blocked name's whisper gets no place in the line", function()
	local w, d, s, DR = page()
	typed(w, d, s, "Zed Carter")
	d:clickOn(s.add)
	w:advance(1)
	w:chatFrom("Zed Carter", "summon to undercity please", "WHISPER")
	w:advance(3)
	eq(DR.customers["zed carter"], nil)
	T.clean(w)
end)

test("v3 blocked page: Block stays off for what is no name, the player, the crew and somebody on the list", function()
	local w, d, s, DR = page()
	DR.AddPlainHelper("Bea Jones")
	DR.Blacklist("Mia Stone", "")
	for _, no in ipairs({ "", " ", "z", "12", "Zed1", "<Zed>", "Zed|cff", T.ANITA, "bea jones", "MIA STONE" }) do
		typed(w, d, s, no)
		ok(s.add.inactive, "'" .. no .. "' is off")
	end
	for _, yes in ipairs({ "Zed", "Zed Carter", "Jean-Luc Picard", "Søren Ærø", "Мия Стоун" }) do
		typed(w, d, s, yes)
		ok(not s.add.inactive, "'" .. yes .. "' can be blocked")
	end
	T.clean(w)
end)

test("v3 blocked page: with nobody blocked the card says to type a name above and click Block", function()
	local w, _, s, DR = page()
	for _, auto in ipairs({ true, false }) do
		DR.SetOpt("autoBlock", auto)
		s.update()
		w:advance(0.2)
		ok(s.empty:IsVisible())
		eq(s.empty.text:GetText():match("^[^.]+%."), "Type a name above and click Block.")
		ok(s.empty:GetTop() < s.search:GetBottom(), "the box is above the card")
	end
	T.clean(w)
end)

test("v3 blocked page: a search without a hit has its title level with the buttons, and the box stays where it was", function()
	local w, d, s, DR = page()
	-- nobody on the list: the title stands alone, level with the buttons; the first letter moves nothing
	local alone, empty = s.title:GetTop(), s.search:GetTop()
	local function level() return math.abs(s.title:GetTop() - alone) < 0.01 end
	ok(math.abs((s.title:GetTop() + s.title:GetBottom()) - (s.back:GetTop() + s.back:GetBottom())) < 5, "about the middle of the buttons")
	typed(w, d, s, "zed")
	ok(s.noMatch:IsVisible()) ok(level(), "nobody blocked, a name typed")
	eq(s.search:GetTop(), empty, "the box stays under the letters")
	typed(w, d, s, "")
	-- one player on the list: the count goes, the box stays
	DR.Blacklist("Mia Stone", "")
	s.update()
	w:advance(0.2)
	local listed = s.search:GetTop()
	ok(not level(), "the title and the count under it share the row")
	for _ = 1, 2 do
		typed(w, d, s, "zed")
		ok(s.noMatch:IsVisible()) ok(level(), "no hit: the title is level with the buttons")
		eq(s.search:GetTop(), listed, "the box stays under the letters")
		typed(w, d, s, "mia")
		ok(s.rows.list[1]:IsVisible()) eq(s.search:GetTop(), listed)
	end
	-- the last one unblocked: the page of an empty list again
	d:clickOn(s.rows.list[1].btn)
	w:advance(1)
	ok(level()) eq(s.search:GetTop(), listed)
	typed(w, d, s, "")
	ok(s.empty:IsVisible()) ok(level()) eq(s.search:GetTop(), empty)
	T.clean(w)
end)
