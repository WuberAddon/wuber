-- The two buttons on "Left before the summon" do two different things: Dismiss only puts the card away. A Dismiss that blocked the rider
-- would say nothing and turn them away for good.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local RIDER = "Dan Moss"

test("gaps 300: Dismiss on a rider who left before the summon puts the row away, blocks nobody, and the rider is served again", function()
	local w = T.newWorld({ incomingSummon = true })
	local d = w:addClient(T.ANITA, { spot = "Undercity", class = "WARLOCK" })
	for _, name in ipairs({ "Bob Helper", "Bo Second" }) do w:addBot(name, { spot = "Undercity" }) end
	w:group({ T.ANITA, "Bob Helper", "Bo Second" })
	w:advance(1)
	local DR, key = d.W.Drive, d.W.Key(RIDER)
	DR.SetOpen(true)
	d.W.Driver.Toggle(true)
	w:advance(2)
	w:addBot(RIDER, { spot = "Orgrimmar", acceptsSummon = false })
	w:botWhisper(RIDER, d, "summon pls")
	w:advance(4)
	eq(DR.Find(RIDER) and DR.Find(RIDER).state, "joined", "the rider joined")
	w:leave(RIDER)
	w:advance(2)
	local card = d.W.Driver.ui.console.leftEarly
	local row = card and H.visible(card) and card.rows[1]
	ok(row and row.key == key and H.visible(row.dismiss), "the row and its Dismiss button")
	d:clickOn(row.dismiss)
	w:advance(1)
	eq(#DR.LeftEarlyList(), 0, "the row is gone")
	ok(not H.visible(card), "and the card with it")
	eq(DR.BlockEntry(key), nil, "nobody is blocked")
	for _, e in ipairs(DR.BlockedList()) do ok(e.key ~= key, "not on the Blocked list") end
	w:botWhisper(RIDER, d, "summon pls")
	w:advance(4)
	eq(DR.Find(RIDER) and DR.Find(RIDER).state, "joined", "the next time they ask they are served")
	T.clean(w)
end)
