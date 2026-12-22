-- Cases taken out of tests/round8_d.lua when version 3 was split up: they look at the screens of the part "messages" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean

-- a driver with the console open; o.queue = the customers, o.shards = my shards (nil: unknown)
local function console(o)
	o = o or {}
	local w = newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local cs = o.queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return o.closed ~= true end
	DR.Shards = function() return o.shards end
	if o.crew then DR.Crew = function() return o.crew end end
	if o.prepare then o.prepare(a, W, DR) end
	-- (2.3) the harness screen is 1920 wide: the console unfolds by itself unless told not to
	if o.wide then
		a.wide = true -- the harness keeps old tests folded unless they opt in
		W.db.coach = true
		W.UI.WindowWide(true)
	elseif W.UI and W.UI.WindowWide then
		W.UI.WindowWide(false)
	end
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, DR
end

local function shownRows(rows)
	local n = 0
	for _, r in ipairs(rows) do if r:IsShown() then n = n + 1 end end
	return n
end

test("r8 driver: fold - Messages unfolded: the list left, the editor right; the draft survives a fold", function()
	local w, a, W, DR = console({ wide = true })
	local D, UI = W.Driver, W.UI
	D.ShowScreen("messages")
	w:advance(1)
	eq(UI.Fold.Page(), "messages", "the messages page")
	ok(UI.Fold.IsUnfolded(), "unfolded")
	local s = W.UI.drive.screens.messages
	local e = s.editor
	eq(shownRows(s.rows), #s.rows, "every message listed")
	ok(T.H.visible(e), "the editor shows")
	ok(e ~= s.foldEd and e:GetParent() ~= s.content, "in the side pane")
	ok(e:GetLeft() >= s.rows[1]:GetRight(), "right of the list")
	local pane = UI.Fold.Pane()
	eq(math.floor(e.field:GetLeft() - pane:GetLeft() + 0.5), 18, "the field 18 from the pane's left")
	ok(math.abs(pane:GetRight() - e.field:GetRight() - 18) < 0.5, "and 18 from its right")
	ok(not s.foldEd:IsShown(), "the folded editor is hidden")
	eq(s.kind, "greet", "the first one is chosen")
	eq(e.when.wuberText, "Greeting · sent when you start their summon.", "the editor says which")
	eq(s.title.wuberText, "Messages", "the title stays")
	-- pick another: the editor follows, the list stays
	a:clickOn(s.rows[2])
	w:advance(0.5)
	eq(s.kind, "price", "Price chosen")
	eq(shownRows(s.rows), #s.rows, "the list stays")
	ok(e.when.wuberText:find("^Price"), e.when.wuberText)
	e.field:SetText("{price}, ask away")
	s.preview()
	-- fold: the editor comes back over the list with the draft
	UI.Fold.Toggle()
	w:advance(1)
	ok(not UI.Fold.IsUnfolded(), "folded")
	e = s.editor
	eq(e, s.foldEd, "the folded editor")
	ok(T.H.visible(e), "shows")
	eq(shownRows(s.rows), 0, "folded editor: no list")
	eq(s.title.wuberText, "Price", "titled")
	eq(e.field:Text(), "{price}, ask away", "the draft kept")
	-- Back folded: the list
	a:clickOn(s.back)
	w:advance(0.5)
	eq(s.kind, nil, "back to the list")
	eq(shownRows(s.rows), #s.rows, "the list")
	ok(not e:IsShown(), "no editor")
	clean(w)
end)
