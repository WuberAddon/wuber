-- Wuber Eats' own book (#1282, Wuber/Eats/Book.lua): one line and one count per delivered order on each side, with the
-- order's fee and its stars; nothing for an order that ended another way; nothing saved before the first delivery; the
-- log holds Eats.BOOK_MAX lines while the sums go on; the week is seven days, today last.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats book"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

test("eats book: contract (registered, deps, header, public names)", function()
	local _, w = T.contract("Eats.Book", "tests/eats/book_test.lua", {
		["W.Eats.BookSum"] = "function", ["W.Eats.BookLog"] = "function", ["W.Eats.BookHas"] = "function",
		["W.Eats.BOOK_MAX"] = "number",
	})
	T.clean(w)
end)

test("eats book: a delivery is written once on each side, with its fee, and never as a ride", function()
	local w, m, b, id = E.accepted()
	ok(m.W.db.eatsBook == nil and b.W.db.eatsBook == nil, "nothing saved before a delivery")
	E.trade(w, m, b)
	eq((b.W.Eats.Order(id) or {}).state, "delivered", "the order arrived")
	for _, c in ipairs({ { m, "mage", "buyer", BUYER }, { b, "buyer", "mage", MAGE } }) do
		local Ea, side = c[1].W.Eats, c[2]
		local s = Ea.BookSum(side)
		eq(s.n, 1, side .. ": one ever")
		eq(s.fee, 5000, side .. ": the order's fee")
		eq(s.today.fee, 5000, side .. ": today")
		eq(s.week.n, 1, side .. ": this week")
		eq(#s.days, 7, side .. ": seven days")
		eq(s.days[7].n, 1, side .. ": today is the last")
		eq(Ea.BookSum(c[3]).n, 0, side .. ": nothing on the other side")
		ok(Ea.BookHas(side) and not Ea.BookHas(c[3]), side .. ": BookHas")
		local log = Ea.BookLog(side)
		eq(#log, 1, side .. ": one line")
		eq(log[1].who, c[4], side .. ": the other player")
		eq(#log[1].rows, 2, side .. ": water and food")
		eq(log[1].id, nil, side .. ": no order id saved")
		eq(log[1].map, nil, side .. ": no zone saved")
		eq(#(c[1].W.db.rides or {}), 0, side .. ": not a ride")
	end
	E.trade(w, m, b, { { 5350, 20 } })
	eq(m.W.Eats.BookSum("mage").n, 1, "a second trade with the buyer counts nothing more")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats book: the buyer's stars reach the line on both sides", function()
	local w, m, b, id = E.accepted()
	E.trade(w, m, b)
	ok(b.W.Eats.Rate(id, 4), "rated")
	w:advance(3)
	eq(b.W.Eats.BookLog("buyer")[1].stars, 4, "the buyer's line")
	eq(m.W.Eats.BookLog("mage")[1].stars, 4, "the Mage's line")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats book: a cancelled order is not written", function()
	local w, m, b, id = E.accepted()
	b.W.Eats.CancelOrder(id)
	w:advance(3)
	ok((b.W.Eats.Order(id) or {}).state ~= "accepted", "the order is over")
	ok(m.W.db.eatsBook == nil and b.W.db.eatsBook == nil, "no book")
	T.clean(w)
end)

test("eats book: the log is capped, the sums are not; old days go; broken saved data is no error", function()
	local w, m = E.accepted()
	local W = m.W
	local Ea, write = W.Eats, W.Mod("Eats.Book").write
	W.db.eatsBook = { log = "x", days = { [1] = { mage = { n = 3, fee = 3 } }, junk = 4 }, all = { mage = "y" } }
	eq(Ea.BookSum("mage").n, 0, "a broken sum reads as none")
	for i = 1, Ea.BOOK_MAX + 5 do
		write({ id = "t" .. i, role = "mage", buyerName = "Buyer" .. i, rows = { { item = "w", stacks = 1 } }, fee = 100 })
	end
	local log = Ea.BookLog("mage")
	eq(#log, Ea.BOOK_MAX, "the log's cap")
	eq(log[1].who, "Buyer" .. (Ea.BOOK_MAX + 5), "newest first")
	eq(Ea.BookSum("mage").n, Ea.BOOK_MAX + 5, "the sum goes on")
	eq(Ea.BookSum("mage").fee, (Ea.BOOK_MAX + 5) * 100, "and the money")
	ok(W.db.eatsBook.days[1] == nil and W.db.eatsBook.days.junk == nil, "old and broken days are gone")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)
