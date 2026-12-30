-- Version 3, the riding screen: a click meant for what was there a moment ago does nothing that costs. The page changes under the mouse at
-- every step of a ride, and Wuber's window comes up by itself at the landing: for half a second no button that has just appeared under the
-- mouse ends the ride, adds five gold, changes the tip, cancels or accepts. After that half second every button works with one click.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local words = S.words

-- the player's mouse is on `button` of state `from`; the ride goes on to `to`; the click falls `after` seconds later -> the acts done
local function late(from, button, to, after)
	local w, c = S.scene(from)
	local x, y = S.spot(c, button)
	c:moveMouse(x, y)
	w:advance(0.5)
	local did = S.watch(c)
	S.goOn(w, c, to)
	w:advance(after)
	c:clickAt(x, y)
	w:advance(0.2)
	eq(#w.errors, 0, tostring(w.errors[1]))
	return table.concat(did, ", "), c, w, x, y
end

-- { from, the button under the mouse, to, the acts that click may do }
local STEPS = {
	{ "asked", words.cancelAsk, "accepted", "cancel" },
	{ "accepted", words.cancel, "invited", "cancel" },
	{ "invited", words.invite, "joining", "" },
	{ "invited", words.invite, "ingroup", "" },
	{ "own_group", "Leave group", "invited", "" },
	{ "casting", words.cancel, "one_tap", "cancel" },
	{ "two_taps", words.cancel, "portal", "" }, -- (no Cancel while the summon box is up)
	{ "portal", words.summon, "failed", "" },
	{ "portal", words.summon, "arrived", "" },
	{ "wrong_map", words.cancel, "arrived", "" },
	{ "two_taps", words.cancel, "arrived", "" },
	{ "arrived", words.finish, "part_paid", "ask end" },
	{ "arrived", words.baller, "part_paid_tip", "ask baller" },
}
for _, s in ipairs(STEPS) do
	test(("v3 riding stray click: on \"%s\" when %s turns to %s"):format(s[2], s[1], s[3]), function()
		local did = late(s[1], s[2], s[3], 0.3)
		ok(did == "" or did == s[4], ("the click did \"%s\", it may do only \"%s\""):format(did, s[4]))
	end)
end

-- Wuber opens by itself at the landing. The mouse may lie anywhere: on each of the page's buttons in turn.
local COSTS = { { words.finish, "ask end" }, { words.baller, "ask baller" }, { "20%", "tip 20" } }
local function openedByItself(button, after)
	local w, c = S.scene("arrived") -- where will it be?
	local x, y = S.spot(c, button)
	T.H.release()
	w, c = S.scene("portal", { shut = true })
	S.goOn(w, c, "arrived")
	c.W.UI.OpenForPay("arrived")
	local t = 0
	while not (S.look(c).page == "pay" and S.P.sees(c, button)) do
		w:advance(0.05)
		t = t + 0.05
		ok(t < 5, "control: the window opens by itself")
	end
	local did = S.watch(c)
	w:advance(after)
	x, y = S.spot(c, button)
	c:clickAt(x, y)
	w:advance(0.2)
	return table.concat(did, ", ")
end
for _, b in ipairs(COSTS) do
	test("v3 riding stray click: Wuber opens by itself at the landing, the mouse lay where \"" .. b[1] .. "\" comes up", function()
		local did = openedByItself(b[1], 0.3)
		ok(did == "", "a click 0.3 s after the window came up did \"" .. did .. "\"")
	end)
	test("v3 riding stray click: a second later \"" .. b[1] .. "\" works with one click", function()
		eq(openedByItself(b[1], 1.2), b[2])
	end)
end

test("v3 riding stray click: a double-click on BALLER MODE or on a tip leaves what one click or none would leave", function()
	local w, c = S.scene("arrived")
	local x, y = S.spot(c, words.baller)
	c:clickAt(x, y)
	w:advance(0.15)
	c:clickAt(x, y)
	w:advance(0.5)
	local total = S.look(c).total
	ok(total == 5000 or total == 55000, "the sum is one of the two: " .. tostring(total))
	eq(S.look(c).baller, total == 5000 and "off" or "on", "the button says which")
	x, y = S.spot(c, "20%")
	c:clickAt(x, y)
	w:advance(0.15)
	c:clickAt(x, y)
	w:advance(0.5)
	eq(c.W.db.tipPct, 20)
	eq(S.look(c).total, total + 1000)
end)

test("v3 riding stray click: Share, which posts to the group, comes half a second after the page at the landing", function()
	local w, c = S.scene("portal")
	S.goOn(w, c, "arrived")
	local share = c.W.UI.state.screens.found.share
	local t = 0
	while S.look(c).page ~= "pay" do
		w:advance(0.05)
		t = t + 0.05
		ok(t < 5, "control: the page changes")
	end
	w:advance(0.25)
	ok(not S.visible(share), "nobody has read the page yet")
	w:advance(0.6)
	ok(S.visible(share), "now it is there")
end)

-- A stranger's trade takes the tips, BALLER MODE and Share off the page. When it shuts they come up anew, under a mouse that lay on nothing.
local function strangerGone(button)
	local w, c = S.scene("stranger")
	if button then ok(not S.P.sees(c, button), "control: it is not there under the warning") end
	w:advance(1)
	w:tradeCancel(c)
	local t = 0
	while S.look(c).note or not S.P.sees(c, words.baller) do
		w:advance(0.05)
		t = t + 0.05
		ok(t < 5, "control: the page is as before")
	end
	return w, c, S.watch(c)
end
for _, b in ipairs({ COSTS[2], COSTS[3] }) do
	test("v3 riding stray click: a stranger's trade shuts and \"" .. b[1] .. "\" comes up under the mouse: no click for half a second, then one is enough", function()
		local w, c, did = strangerGone(b[1])
		w:advance(0.1)
		local x, y = S.spot(c, b[1])
		c:clickAt(x, y)
		w:advance(0.1)
		eq(table.concat(did, ", "), "", "too early")
		ok(S.P.sees(c, "One moment - click again"), "the player hears why")
		w:advance(0.5)
		c:clickAt(x, y)
		w:advance(0.2)
		eq(table.concat(did, ", "), b[2], "half a second later")
	end)
end
test("v3 riding stray click: a stranger's trade shuts: Share waits half a second too, End ride, which stood there all the time, does not", function()
	local w, c, did = strangerGone()
	local share = c.W.UI.state.screens.found.share
	w:advance(0.1)
	ok(not S.visible(share), "nobody has read the page yet")
	local x, y = S.spot(c, words.finish)
	c:clickAt(x, y)
	w:advance(0.1)
	eq(table.concat(did, ", "), "ask end")
	T.H.release()
	w, c = strangerGone()
	w:advance(1)
	ok(S.visible(c.W.UI.state.screens.found.share), "then Share is there")
end)

test("v3 riding stray click: a double-click on Custom opens the choice and picks nothing", function()
	local w, c = S.scene("arrived")
	local did = S.watch(c)
	local x, y = S.spot(c, "Custom")
	c:clickAt(x, y)
	w:advance(0.15)
	ok(S.P.sees(c, "75%"), "control: every tip is there now")
	c:clickAt(x, y)
	w:advance(0.2)
	eq(table.concat(did, ", "), "")
	eq(c.W.db.tipPct, 0)
	w:advance(0.5)
	x, y = S.spot(c, "75%")
	c:clickAt(x, y)
	w:advance(0.15)
	c:clickAt(x, y) -- (BALLER MODE may lie here now: the choice is short again)
	w:advance(0.2)
	eq(table.concat(did, ", "), "tip 75")
end)

test("v3 riding stray click: the summon is there: a click in the first half second is told to come again, redraws do not make it wait longer", function()
	local w, c = S.scene("two_taps")
	local did = S.watch(c)
	S.goOn(w, c, "portal")
	w:advance(0.1)
	local x, y = S.spot(c, words.summon)
	c:clickAt(x, y)
	eq(table.concat(did, ", "), "", "too early")
	ok(S.P.sees(c, "One moment - click again"), "the player hears why")
	for _ = 1, 6 do
		w:advance(0.1)
		c.W.UI.Refresh(true)
	end
	c:clickAt(x, y)
	eq(table.concat(did, ", "), "summon", "after it one click is enough")
end)

test("v3 riding stray click: the warning about the wrong place comes a moment after the summon: it is read first, and one that comes and goes does not hold the button again", function()
	local w, c = S.scene("portal")
	w:advance(1)
	local did, wrong = S.watch(c), false
	c.W.SummonerMapOK = function()
		if wrong then return false, wrong end
		return true, "Undercity"
	end
	local function turn(where)
		wrong = where
		c.W.Fire("RIDE")
		w:advance(0.1)
		eq(S.look(c).note, where ~= false, "control: the warning")
	end
	local x, y = S.spot(c, words.summon)
	turn("Durotar")
	c:clickAt(x, y)
	eq(table.concat(did, ", "), "", "nobody has read the warning yet")
	ok(S.P.sees(c, "One moment - click again"), "the player hears why")
	for _ = 1, 3 do
		turn(false)
		turn("Durotar")
	end
	turn(false)
	turn("The Barrens")
	c:clickAt(x, y)
	eq(table.concat(did, ", "), "summon", "half a second after the first warning the summon can be accepted, whatever comes and goes")
end)

test("v3 riding stray click: the next summon of the same ride has its own half second for a warning", function()
	local w, c = S.scene("wrong_map")
	w:advance(1)
	local map = c.W.SummonerMapOK
	S.goOn(w, c, "failed")
	w:advance(1)
	ok(not S.look(c).act, "control: the summon is gone")
	S.goOn(w, c, "portal")
	w:advance(1)
	local did = S.watch(c)
	c.W.SummonerMapOK = map
	c.W.Fire("RIDE")
	w:advance(0.1)
	ok(S.look(c).note, "control: the warning")
	local x, y = S.spot(c, words.summon)
	c:clickAt(x, y)
	eq(table.concat(did, ", "), "", "too early")
	w:advance(0.5)
	c:clickAt(x, y)
	eq(table.concat(did, ", "), "summon")
end)

-- As a rule Wuber puts its invisible buttons away in the moment before a fight. When the lockdown is faster, the invisible Cancel stays
-- where Cancel was until the fight is over. What is drawn there by then must still work, and no click may be lost without a word.
local function stuck(c)
	c.player.combat = true
	c:fire("PLAYER_REGEN_DISABLED")
end
test("v3 riding stray click: landed in a fight, the invisible Cancel left behind: every button of the pay page still takes its click", function()
	local costs = { { "20%", "tip 20" }, { words.baller, "ask baller" }, { words.finish, "ask end" }, { "Pay Mia 50s", "trade" } }
	for _, b in ipairs(costs) do
		local w, c = S.scene("two_taps")
		local over = c.env.WuberCancelButton
		ok(S.visible(over), "control: the invisible Cancel lies on Cancel")
		stuck(c)
		w:advance(0.5)
		S.goOn(w, c, "arrived")
		w:advance(1.5)
		ok(S.visible(over), "control: a fight leaves it there")
		local did = S.watch(c)
		local x, y = S.spot(c, b[1])
		c:clickAt(x, y)
		w:advance(0.3)
		eq(table.concat(did, ", "), b[2], "one click on \"" .. b[1] .. "\" in the fight")
		T.clean(w)
		T.H.release()
	end
end)

for _, way in ipairs({ "put away", "stuck" }) do
	test("v3 riding stray click: the summon comes in a fight (the invisible button " .. way .. "): Accept summon and Cancel both answer a click, neither does the other's act", function()
		-- (Cancel is drawn beside the summon only while the summoner is in the wrong place; else a click where it stood does nothing)
		for _, b in ipairs({ { words.summon, "" }, { words.cancel, "cancel", wrong = true }, { words.cancel, "", gone = true } }) do
			local w, c = S.scene("two_taps")
			if way == "stuck" then stuck(c) else w:enterCombat(c) end
			w:advance(0.5)
			eq(S.visible(c.env.WuberCancelButton), way == "stuck", "control: the invisible Cancel")
			local x, y
			if b.gone then x, y = S.spot(c, b[1]) end
			S.goOn(w, c, "portal")
			if b.wrong then
				c.W.SummonerMapOK = function() return false, "Durotar" end
				c.W.Fire("RIDE")
			end
			w:advance(1.5)
			local did = S.watch(c)
			if b.gone then ok(not S.P.sees(c, b[1]), "control: no Cancel is drawn") else x, y = S.spot(c, b[1]) end
			c:clickAt(x, y)
			w:advance(0.3)
			eq(table.concat(did, ", "), b[2], "one click on \"" .. b[1] .. "\" in the fight")
			if b[1] == words.summon then ok(S.P.sees(c, "Leave combat first"), "the player hears why") end
			T.clean(w)
			T.H.release()
		end
	end)
end
