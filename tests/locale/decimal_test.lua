-- W.Locale.Decimal: the decimal comma of the shown language, for what is drawn only. English stays byte-identical;
-- the earnings figures ("1.7g", "2.4 h") use it; money parsing and the saved target are untouched.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("decimal comma: English returns the same text; German, French, Spanish (Spain), Portuguese, Russian write a comma; Mexico and Asia a point", function()
	local w = T.newWorld()
	local c = w:addClient("Decimal", { spot = "Orgrimmar", class = "MAGE" })
	local W = c.W
	eq(W.Locale.Decimal("1.7"), "1.7", "English")
	for _, loc in ipairs({ "deDE", "frFR", "esES", "ptBR", "ruRU" }) do
		W.Locale.Use(loc, function() end)
		eq(W.Locale.Decimal("1.7"), "1,7", loc)
		eq(W.Locale.Decimal("12"), "12", loc .. " whole number")
	end
	for _, loc in ipairs({ "esMX", "koKR", "zhCN", "zhTW" }) do
		W.Locale.Use(loc, function() end)
		eq(W.Locale.Decimal("1.7"), "1.7", loc)
	end
	W.Locale.Use("enUS")
	eq(W.Locale.Decimal("1.7"), "1.7", "English again")
	T.clean(w)
end)

test("decimal comma: the earnings figures follow the shown language; the saved target and typed gold do not", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.LogTotals = function() return { rides = 3, copper = 40000, open = 150 } end
	DR.opts().target = 100000
	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local s = W.UI.drive.screens.earnings
	s.update()
	local en = s.numbers.cells.open.words:GetText()
	ok(en:find("2.5 h", 1, true), "English: 2.5 h in the hours open: " .. en)
	W.Locale.Use("deDE", function() end)
	s.update()
	local de = s.numbers.cells.open.words:GetText()
	ok(de:find("2,5 h", 1, true), "German: 2,5 h: " .. de)
	eq(DR.opts().target, 100000, "the saved target is untouched")
	eq(W.ParseMoney("2.5g"), 25000, "typed 2.5g still parses")
	W.Locale.Use("enUS")
	s.update()
	eq(s.numbers.cells.open.words:GetText(), en, "English again, byte-identical")
	T.clean(w)
end)
