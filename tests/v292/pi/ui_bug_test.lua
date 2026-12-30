local T = ...
local test = T.test

test("v292 pi Bug.Report anonymises names from db.chars, blocklist, and oops.players", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)
	local W = c.W
	W.db.chars = W.db.chars or {}
	W.db.chars["Altbob - Realm"] = {}
	W.Drive.db = W.Drive.db or {}
	W.Drive.db.blocklist = W.Drive.db.blocklist or {}
	W.Drive.db.blocklist["anita"] = { name = "Anita" }
	W.Drive.db.oops = W.Drive.db.oops or {}
	W.Drive.db.oops.players = W.Drive.db.oops.players or {}
	W.Drive.db.oops.players["Oopsie"] = true

	W.Error("test", "Altbob saw Anita and Oopsie")
	W.lastError = nil
	local text = W.UI.Bug.Report()
	T.ok(not text:find("Altbob", 1, true), "alt name from db.chars should be anonymised")
	T.ok(not text:find("Anita", 1, true), "blocked player name should be anonymised")
	T.ok(not text:find("Oopsie", 1, true), "oops player name should be anonymised")
	T.ok(text:find("player1 saw player2 and player3", 1, true), "replaced names should become labels: " .. text)
	T.clean(w)
end)
