-- tests/v3_slots_eats/told_test.lua: what each side is told while the window is shut, and when "I got it" may stand on the buyer's page.
-- An order the other side ended is said once in a note, whoever ends an order by themselves reads nothing, and "I got it" waits for the Mage
-- for as long as Wuber knows where the Mage is. Run through tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local AWAY = { mapID = 1411, x = 0.5, y = 0.8, zone = "Durotar", sub = "" }

-- every note c is shown from now on
local function notes(c)
	local out, show = {}, c.W.UI.Toast
	c.W.UI.Toast = function(text, ...)
		out[#out + 1] = tostring(text)
		return show(text, ...)
	end
	return out
end
local function shut(S, c)
	c.W.UI.Toggle()
	S.w:advance(1.5)
	ok(not c.W.UI.IsShown(), "control: the window is shut")
end

for _, e in ipairs({
	{ "c", "mcancel", "Your Mage cancelled the order" },
	{ "r", "reach", "Your Mage couldn't reach you. The order ended." },
	{ "h", "handover", "Your Mage handed the order back. Choose another Mage." },
	{ "off", "off", "Your Mage switched Eats off" },
	{ "time", "timeout", "The order ran out of time" },
}) do
	test("v3 slots eats told: the Mage ends an accepted order, the buyer's window is shut: one note says so: " .. e[2], function()
		local S = X.scene({ fee = 5000 })
		X.accepted(S)
		shut(S, S.b)
		local said, hers = notes(S.b), notes(S.m)
		if e[1] == "off" then
			S.m.W.db.eatsOff = true
			S.m.W.Fire("EATS", "off")
		elseif e[1] ~= "time" then
			S.m.W.Eats.CancelOrder(S.id, e[1])
		end
		S.w:advance(e[1] == "time" and S.b.W.Eats.TUNE.orderMax + 5 or 5)
		eq(X.state(S.b), e[2], "control: how it ended")
		eq(#said, 1, "one note: " .. table.concat(said, " | "))
		eq(said[1], e[3], "its words")
		eq(#hers, 0, "the Mage did it, or her page says it: " .. table.concat(hers, " | "))
		X.done(S)
	end)
end

test("v3 slots eats told: the buyer takes an accepted order back, the Mage's window is shut: one note says so", function()
	local S = X.scene({ fee = 5000 })
	X.accepted(S)
	shut(S, S.m)
	local said, own = notes(S.m), notes(S.b)
	X.press(S, S.b, "Cancel")
	S.w:advance(5)
	eq(X.state(S.m, S.id), "bcancel", "control: the order is over")
	eq(#said, 1, "one note: " .. table.concat(said, " | "))
	eq(said[1], "The buyer cancelled the order", "its words")
	eq(#own, 0, "the buyer pressed it: " .. table.concat(own, " | "))
	X.done(S)
end)

test("v3 slots eats told: an order she had not answered yet is taken back without a note to the Mage", function()
	local S = X.scene({ fee = 5000 })
	X.order(S)
	shut(S, S.m)
	local said = notes(S.m)
	X.press(S, S.b, "Cancel")
	S.w:advance(5)
	eq(X.state(S.m, S.id), "bcancel", "control: the order is over")
	eq(#said, 0, "nothing: " .. table.concat(said, " | "))
	X.done(S)
end)

test("v3 slots eats told: the Mage arrives, the buyer's window is shut: one note, once for each order", function()
	local S = X.scene({ fee = 5000 })
	S.w:move(X.BUYER, AWAY)
	X.accepted(S)
	shut(S, S.b)
	local said = notes(S.b)
	S.w:advance(40)
	eq(#said, 0, "on the way: nothing: " .. table.concat(said, " | "))
	S.w:move(X.MAGE, AWAY)
	S.w:advance(40)
	eq(#said, 1, "here: " .. table.concat(said, " | "))
	eq(said[1], S.b.W.Eats.TRACK_WORDS.nearby, "its words")
	-- off for a moment and back again
	S.w:move(X.MAGE, { mapID = 1411, x = 0.5, y = 0.6, zone = "Durotar", sub = "" })
	S.w:advance(40)
	S.w:move(X.MAGE, AWAY)
	S.w:advance(40)
	eq(#said, 1, "never twice: " .. table.concat(said, " | "))
	X.done(S)
end)

test("v3 slots eats told: a Mage who is near from the start: her yes is the only note", function()
	local S = X.scene({ fee = 5000 })
	X.order(S)
	shut(S, S.b)
	local said = notes(S.b)
	X.press(S, S.m, "Accept")
	S.w:advance(40)
	eq(S.b.W.Eats.TrackJoke(S.id), "nearby", "control: she is near")
	eq(#said, 1, "one note: " .. table.concat(said, " | "))
	eq(said[1], "Ana Smith accepted. Your Mage is on the way.", "its words")
	X.done(S)
end)

test("v3 slots eats told: a Mage who is known to be far away: no I got it, however long it takes; Cancel is there", function()
	for _, spot in ipairs({ AWAY, { mapID = 1458, x = 0.5, y = 0.5, zone = "Undercity", sub = "" } }) do -- (the same continent, and another)
		local S = X.scene({ fee = 5000 })
		S.w:move(X.BUYER, spot)
		S.w:advance(2)
		X.accepted(S)
		for _ = 1, 6 do
			S.w:advance(50)
			ok(not X.button(S.b, "I got it"), spot.zone .. ": " .. X.words(S.b))
		end
		ok(X.button(S.b, "Cancel"), "the way out is there")
		S.w:move(X.MAGE, spot)
		S.w:advance(40)
		ok(X.button(S.b, "I got it"), "she is here: " .. X.words(S.b))
		X.done(S)
	end
end)

test("v3 slots eats told: nobody knows where the Mage is: I got it is there two minutes after the yes", function()
	-- (the game does not tell her Wuber where she is, or does not tell the buyer's where the buyer is)
	for _, who in ipairs({ "m", "b" }) do
		local S = X.scene({ fee = 5000 })
		S.w:move(X.BUYER, AWAY)
		S.w:advance(2)
		X.order(S)
		S[who].W.MyPosition = function() return nil end
		X.press(S, S.m, "Accept")
		S.w:advance(105)
		eq(X.state(S.b), "accepted", "control: on the way")
		ok(not X.button(S.b, "I got it"), who .. ": not before: " .. X.words(S.b))
		S.w:advance(20)
		ok(X.button(S.b, "I got it"), who .. ": after two minutes: " .. X.words(S.b))
		X.done(S)
	end
end)

test("v3 slots eats told: a Mage who delivers goes on after a /reload, not after a new login, and not when she switched it off", function()
	local S = X.scene({ fee = 5000 })
	local function chat(c) return table.concat(c.chatLines, "\n") end
	eq(S.m.W.Eats.Delivering(), true, "control: she delivers")
	S.m = S.w:reload(S.m)
	eq(S.m.W.Eats.Delivering(), false, "control: not in the first moment")
	S.m = S.w:reload(S.m) -- (again at once)
	S.w:advance(5)
	eq(S.m.W.Eats.Delivering(), true, "she goes on by herself")
	ok(not chat(S.m):find("Delivering: off", 1, true), "and reads nothing of it: " .. chat(S.m))
	S.m.W.Eats.SetDelivering(false)
	S.m = S.w:reload(S.m)
	S.w:advance(5)
	eq(S.m.W.Eats.Delivering(), false, "switched off by her: it stays off")
	eq(S.m.W.Eats.SetDelivering(true), true)
	local saved = S.w:logout(S.m)
	S.w:advance(30)
	S.m = S.w:addClient(X.MAGE, { saved = saved, class = "MAGE", spot = "Undercity" })
	S.w:advance(8)
	eq(S.m.W.Eats.SignedUp(), true, "control: the same Mage")
	eq(S.m.W.Eats.Delivering(), false, "a new login begins with it off")
	X.done(S)
end)

test("v3 slots eats told: a /reload in a fight goes on after it; one who can't go on reads that it is off", function()
	local S = X.scene({ fee = 5000 })
	S.m = S.w:reload(S.m)
	local real, fight = S.m.W.InCombat, true
	S.m.W.InCombat = function(...) return fight or real(...) end
	S.w:advance(6)
	eq(S.m.W.Eats.Delivering(), false, "not in the fight")
	fight = false
	S.m:fire("PLAYER_REGEN_ENABLED")
	S.w:advance(2)
	eq(S.m.W.Eats.Delivering(), true, "after it")
	S.m = S.w:reload(S.m)
	S.m.W.Eats.IsOn = function() return false end
	S.w:advance(5)
	eq(S.m.W.Eats.Delivering(), false)
	ok(table.concat(S.m.chatLines, "\n"):find("Delivering: off", 1, true), "she is told")
end)
