local T = ...
local test = T.test

test("pi282 Drive.Ready: BlockedList preserves numeric timestamps across calls", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)

	local DR = c.W.Drive
	T.ok(DR.db and DR.db.blocklist, "blocklist table exists")
	DR.db.blocklist["anita lift"] = { reason = "old block", at = 1700000000 }
	DR.db.blocklist["zeta rider"] = { reason = "new block", at = 1700100000 }

	local first = DR.BlockedList()
	T.eq(first[1].key, "zeta rider", "first call sorts newer numeric timestamp first")
	T.eq(tostring(first[1].at), "1700100000", "first call returns newer timestamp")

	local second = DR.BlockedList()
	T.eq(second[1].key, "zeta rider", "second call still sorts newer numeric timestamp first")
	T.eq(tostring(second[1].at), "1700100000", "second call keeps newer timestamp")
	T.eq(tostring(second[2].at), "1700000000", "second call keeps older timestamp")

	T.clean(w)
end)
