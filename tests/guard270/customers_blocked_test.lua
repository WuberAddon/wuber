-- Guard tests for 2.6.5: Customers and Blocked (block from a record, Blocked search newest first).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverSt(d)
	return d.W.Mod("UI.Driver.Screens").st
end

test("guard270: blocking a past customer from their Customers record adds them to the blocklist and shows Unblock", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)

	-- Record a past ride for Bob so he has a customer record even when not in the live queue
	d.W.Drive.LogRide(10000, T.BOB, "t", 10000)
	T.openDrive(d)
	d.W.UI.ShowDrive("customers")
	d.W.Driver.Refresh(true)

	local st = driverSt(d)
	local cust = st.screens.customers
	ok(cust ~= nil, "Customers screen exists")
	local bobKey = d.W.Key(T.BOB)
	eq(d.W.Drive.BlockEntry(bobKey), nil, "setup: Bob is not blocked")

	-- Open Bob's customer record sheet ("note") and click Block
	ok(d.W.Driver.ShowSheet("note", { name = T.BOB }), "Customer record sheet opens for Bob")
	w:advance(0.5)
	local detail = d.W.Driver.ui.sheets.note
	ok(detail and detail.block and detail.block:IsShown(), "Customer record shows the Block button")
	d:clickOn(detail.block)
	w:advance(0.5)

	-- Confirm block in the menu sheet
	local menu = st.menu
	ok(menu and menu.doBlock and menu.doBlock:IsShown(), "Block confirmation dialog opens for past customer")
	d:clickOn(menu.doBlock)
	w:advance(0.5)

	ok(d.W.Drive.BlockEntry(bobKey) ~= nil, "Bob is now on the blocklist")
	ok(d.W.Driver.ShowSheet("note", { name = T.BOB }), "Re-open Bob's customer record")
	eq(detail.block.label:GetText(), d.W.L["Unblock"], "Customer record button switches to Unblock")
	T.clean(w)
end)

test("guard270: Blocked list orders entries newest first and filters by name", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)

	-- Seed three blocked players with distinct numeric timestamps
	d.W.Drive.db.blocklist = {
		["alpha"] = { name = "Alpha", reason = "didn't pay", at = 1700000100 },
		["bravo"] = { name = "Bravo", reason = "blocked by hand", at = 1700000300 },
		["charlie"] = { name = "Charlie", reason = "left early", at = 1700000200 },
	}

	local all = d.W.Drive.BlockedList()
	eq(#all, 3, "BlockedList returns all three entries")
	eq(all[1].key, "bravo", "newest blocked entry (Bravo) is first")
	eq(all[2].key, "charlie", "second newest (Charlie) is second")
	eq(all[3].key, "alpha", "oldest blocked entry (Alpha) is last")

	-- Filter by name (case-insensitive substring)
	local hit = d.W.Drive.BlockedList("char")
	eq(#hit, 1, "search filter narrows the Blocked list to matching names")
	eq(hit[1].key, "charlie", "search returns the matching blocked player")

	-- Verify Blocked screen search box uses BlockedList with the query
	d.W.db.coach, d.W.db.sizeAsked, d.W.Char().wizard = true, true, true
	T.openDrive(d)
	d.W.UI.ShowDrive("blocked")
	w:advance(1)
	local bl = driverSt(d).screens.blocked
	ok(bl and bl.search, "Blocked screen has a search box")
	bl.search.edit:SetText("bra")
	bl.update()
	eq(#bl.rows.list, 1, "one player is left")
	ok(bl.rows.list[1] == bl.rows:Row("bravo"), "Blocked screen shows the matching entry")
	T.clean(w)
end)

test("guard270: unblocking a blocked customer restores them so they can ride again", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)

	d.W.Drive.LogRide(10000, T.BOB, "t", 10000)
	d.W.Drive.Blacklist(T.BOB, "blocked by hand")
	local bobKey = d.W.Key(T.BOB)
	ok(d.W.Drive.BlockEntry(bobKey) ~= nil, "setup: Bob is blocked")

	T.openDrive(d)
	ok(d.W.Driver.ShowSheet("note", { name = T.BOB }), "Customer record sheet opens")
	w:advance(0.5)
	local detail = d.W.Driver.ui.sheets.note
	eq(detail.block.label:GetText(), d.W.L["Unblock"], "setup: Unblock button is shown")
	d:clickOn(detail.block)
	w:advance(0.5)

	eq(d.W.Drive.BlockEntry(bobKey), nil, "clicking Unblock removes Bob from the blocklist")
	T.clean(w)
end)
