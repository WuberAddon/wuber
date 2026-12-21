-- 20261220-090904-H-Wuber-Net-Notes-lua
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle notes: AddFact must not delete an existing player's typed note when over NOTES.MAX", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)
	local Notes = c.W.Notes
	local max = Notes.NOTES.MAX

	for i = 1, max + 1 do
		local key = "p" .. i
		ok(Notes.SetText(key, "Player " .. i, "note " .. i), "SetText keeps note " .. i)
	end

	Notes.AddFact("p1", "Anita Lift", "unfinished", 0, nil, "ride-1")

	local rec = Notes.Get("p1")
	ok(rec ~= nil, "existing player with typed note is not deleted")
	eq(rec and rec.text, "note 1", "typed note text is preserved")
	T.clean(w)
end)
