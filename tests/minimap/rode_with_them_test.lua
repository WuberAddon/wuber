-- Proof tests for W.RodeWith and the driver tooltip line ("You rode with them once" / "%d times").
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:addBot(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK" })
	w:addBot(T.BOB, { spot = "Orgrimmar", class = "MAGE" })
	T.settle(w)
	return w, r, r.W, r.W.Plates
end

test("rode with them: W.RodeWith returns 0, 1 and 7 from saved totals", function()
	local w, r, W = world()
	local bob = W.Key(T.BOB)
	eq(type(W.RodeWith), "function", "W.RodeWith exists")
	eq(W.RodeWith(nil), 0, "nil key returns 0")
	eq(W.RodeWith(bob), 0, "no saved rides returns 0")
	W.db.totals.drivers[bob] = { name = T.BOB, n = 0 }
	eq(W.RodeWith(bob), 0, "0 saved rides returns 0")
	W.db.totals.drivers[bob] = { name = T.BOB, n = 1 }
	eq(W.RodeWith(bob), 1, "1 saved ride returns 1")
	W.db.totals.drivers[bob] = { name = T.BOB, n = 7 }
	eq(W.RodeWith(bob), 7, "7 saved rides returns 7")
	T.clean(w)
end)

test("rode with them: tooltip line wording for 0, 1 and 3 rides, and never for a heard seller", function()
	local w, r, W, P = world()
	local bob, anita = W.Key(T.BOB), W.Key(T.ANITA)

	-- Heard seller (not in W.drivers), even with past rides: no tooltip line
	W.heard = W.heard or {}
	W.heard[bob] = { name = T.BOB, text = "wts summon", at = 100 }
	W.db.totals.drivers[bob] = { name = T.BOB, n = 3 }
	eq(P.TooltipLine(bob), nil, "heard seller gets no tooltip line")

	-- Driver with 0 rides: no "You rode with them" line
	W.drivers[bob] = { badge = "bolt", price = 5000, dest = "Undercity" }
	W.db.totals.drivers[bob] = nil
	local text = P.TooltipLine(bob)
	ok(text and not text:find("You rode with them", 1, true), "0 rides: no rode-with-them line")

	-- Driver with 1 ride: "You rode with them once"
	W.db.totals.drivers[bob] = { name = T.BOB, n = 1 }
	text = P.TooltipLine(bob)
	ok(text and text:find("\nYou rode with them once", 1, true), "1 ride: 'You rode with them once', got: " .. tostring(text))

	-- Driver with 3 rides: "You rode with them 3 times"
	W.db.totals.drivers[bob] = { name = T.BOB, n = 3 }
	text = P.TooltipLine(bob)
	ok(text and text:find("\nYou rode with them 3 times", 1, true), "3 rides: 'You rode with them 3 times', got: " .. tostring(text))

	-- Founder returns early without the rode-with-them line
	W.db.totals.drivers[anita] = { name = T.ANITA, n = 4 }
	text = P.TooltipLine(anita)
	ok(text and not text:find("You rode with them", 1, true), "founder: no rode-with-them line")

	T.clean(w)
end)
