-- Wuber 3.0.0: Ctrl-click marks a rider as paid; on a grey row (somebody who was never invited) it does nothing. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local EVE = "Eve Stone"

test("v3 ctrl lead: Ctrl-click on a grey row neither invites, thanks nor marks as paid; a plain click still invites", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar", shards = 10 })
	T.settle(w)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	local DR, D = a.W.Drive, a.W.Driver
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	w:addBot(EVE, { spot = "Ratchet", acceptsInvites = false })
	w:advance(1)
	w:botWhisper(EVE, a, "LF sleeping bag summons")
	w:advance(3)
	local function row() return DR.customers["eve stone"] end
	eq(row() and row().state, "lead", "Eve is a grey row")
	a.mods.ctrl = true
	D.RowClick(row(), "LeftButton")
	w:advance(3)
	a.mods.ctrl = false
	eq(row() and row().state, "lead", "still a grey row after Ctrl-click")
	ok(not row().prepaid and (row().paid or 0) == 0, "nothing is marked as paid")
	D.RowClick(row(), "LeftButton")
	w:advance(3)
	ok(row() and row().state ~= "lead", "a plain click still invites")
	T.clean(w)
end)
