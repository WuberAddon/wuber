local T = ...
local test, ok = T.test, T.ok
local ANITA, R1, R2 = T.ANITA, "Dan Rider", "Eva Rider"
local NOBODY = "No driver heard there right now"

test("pitrickle drawWhere keeps full rider count when asks add to a bounty place", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Undercity", simple = false,
		saved = { Wuber = { chars = { [ANITA:lower()] = { captain = "", wizard = true, crew = {} } } } } })
	for _, r in ipairs({ R1, R2 }) do w:addBot(r, { spot = "Orgrimmar", class = "WARRIOR" }) end
	T.settle(w)
	d.wide = false
	d.W.db.coach = true
	d.W.Char().frontDoor = true
	if d.W.UI.WindowWide then d.W.UI.WindowWide(false) end
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)
	ok(d.W.Drive.IsOpen() ~= true, "not open")

	-- One rider pins a bounty for Gadgetzan; a second rider whispers an ask for Gadgetzan.
	w:inject(R1, "W~1~Gadgetzan~6000~H~30", "CHANNEL")
	w:inject(R2, "R~1~evarid~Gadgetzan~5000", "WHISPER", d)
	w:advance(2)
	d.W.Driver.RefreshNow()

	local txt = "\n" .. table.concat(d:visibleTexts(), "\n") .. "\n"
	ok(txt:find("\n" .. NOBODY .. "\n", 1, true) ~= nil, "where-to-drive line shown: " .. txt)
	ok(txt:find("2 riders want Gadgetzan", 1, true) ~= nil, "full 2-rider count shown instead of only 1-rider bounty line: " .. txt)
	T.clean(w)
end)
