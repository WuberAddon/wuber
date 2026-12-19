-- UI.CountFlightSaved: counts each completed, paid, quoted ride once into db.uiFlightSaved.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup(quoteFn)
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(3)
	c.W.UI.FlightQuote = quoteFn
	return w, c.W
end

test("CountFlightSaved: counts a done ride once and accumulates distinct rides", function()
	local quotes = { r1 = 1500, r2 = 2500 }
	local w, W = setup(function(rv) return quotes[rv.id], true end)
	W.db.uiFlightSaved = nil

	local r1 = { id = "r1", state = "done" }
	ok(W.UI.CountFlightSaved(r1), "first done ride is counted")
	eq(W.db.uiFlightSaved.copper, 1500, "copper equals first quote")
	ok(W.db.uiFlightSaved.ids.r1, "first ride id is recorded")

	eq(W.UI.CountFlightSaved(r1), false, "same ride id is not counted twice")
	eq(W.db.uiFlightSaved.copper, 1500, "copper unchanged on duplicate")

	local r2 = { id = "r2", state = "done" }
	ok(W.UI.CountFlightSaved(r2), "second distinct ride is counted")
	eq(W.db.uiFlightSaved.copper, 4000, "copper accumulates across rides")
	ok(W.db.uiFlightSaved.ids.r2, "second ride id is recorded")

	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("CountFlightSaved: ignores nil, non-done, unpaid, and unquoted rides", function()
	local w, W = setup(function(rv)
		if rv.id == "noquote" then return nil end
		return 1200, true
	end)
	W.db.uiFlightSaved = nil

	eq(W.UI.CountFlightSaved(nil), false, "nil ride returns false")
	eq(W.UI.CountFlightSaved({}), false, "empty ride without state returns false")
	eq(W.UI.CountFlightSaved({ id = "r1", state = "riding" }), false, "non-done ride returns false")
	eq(W.UI.CountFlightSaved({ id = "r2", state = "done", raw = { unpaid = true } }), false, "unpaid ride returns false")
	eq(W.UI.CountFlightSaved({ id = "noquote", state = "done" }), false, "unquoted ride returns false")
	eq(W.db.uiFlightSaved, nil, "rejected rides do not initialize uiFlightSaved")

	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("CountFlightSaved: recovers from malformed uiFlightSaved fields", function()
	local w, W = setup(function() return 800, true end)
	W.db.uiFlightSaved = { copper = "bad", ids = "bad" }

	ok(W.UI.CountFlightSaved({ id = "r1", state = "done" }), "counts ride despite malformed saved table")
	eq(W.db.uiFlightSaved.copper, 800, "copper resets to valid number plus cost")
	ok(W.db.uiFlightSaved.ids.r1, "ids table is repaired and records ride")

	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)
