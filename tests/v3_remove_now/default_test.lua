-- "Remove riders after the thanks" is "At once" for everybody who has not chosen otherwise (3.0.0): the driver's thank-you click takes the rider
-- out of the group too (Wuber/Drive/Plan.lua, step 3). What was saved moves over once (Wuber/Drive/Core.lua, d.removeV). A summon that can go
-- now goes first, a shift never stays open for somebody who can't be removed (DR.LastRideOwed), and who is no finished rider stays.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)
local ANA, BOB, CAM, DAN, EVE = S.ANA, S.BOB, S.CAM, S.DAN, S.EVE

local function choice(d) return d.W.Mod("UI.Settings.Pages").Value("drive.kickAfter") end
local function choose(d, v) ok(d.W.UI.Act(d.W.Mod("UI.Settings.Pages"), "set", { id = "drive.kickAfter", value = v }) ~= false, "control: chosen: " .. v) end
local function inGroup(w, name) return w:player(name).group ~= nil end
-- the lines of the next click, and where a line that starts so stands in them (nil: not there)
local function lines(DR) return DR.Plan().macrotext or "" end
local function at(DR, start) return ("\n" .. lines(DR)):find("\n" .. start, 1, true) end
local function out(name) return "/uninvite " .. name end
-- name has landed and paid; the thanks wait for the click
local function paid(w, d, DR, name)
	S.bring(w, d, name)
	DR.Do("PAID", name, DR.Due(S.row(d, name)))
	w:advance(1)
	eq(S.state(d, name), "paid", "control: " .. name .. " has paid")
end
local function crewStays(w)
	ok(inGroup(w, BOB) and inGroup(w, CAM), "the clickers stay in the group")
end

test("remove at once: a new player has At once", function()
	local w, d, DR = S.start()
	eq(DR.opts().kickAfter, true)
	eq(DR.opts().kickNow, true)
	eq(choice(d), "now", "Settings says so")
	T.clean(w)
end)

test("remove at once: a saved When full moves over once; When full chosen after that is kept over a /reload", function()
	local w, d, DR = S.start({ opts = { kickAfter = true, kickNow = false } })
	eq(DR.opts().kickNow, true, "the old default moved over")
	eq(choice(d), "now")
	choose(d, "full")
	d = w:reload(d)
	w:advance(3)
	eq(d.W.Drive.opts().kickAfter, true)
	eq(d.W.Drive.opts().kickNow, false, "the player's own choice stands")
	eq(choice(d), "full")
	T.clean(w)
end)

test("remove at once: a saved Off stays Off, also after a /reload", function()
	local w, d = S.start({ opts = { kickAfter = false, kickNow = false } })
	eq(choice(d), "off")
	d = w:reload(d)
	w:advance(3)
	eq(choice(d), "off")
	eq(d.W.Drive.opts().kickNow, false)
	T.clean(w)
end)

test("remove at once: in somebody's crew the captain's When full stays in use, and the member's own old default moves over", function()
	for _, own in ipairs({ true, false }) do
		local w = T.newWorld()
		local d = w:addClient(ANA, { spot = S.SPOT, class = "WARLOCK", saved = { Wuber = { drive = { opts = { kickAfter = true, kickNow = false } },
			chars = { [S.key(ANA)] = { captain = BOB, wizard = true, crew = {}, crewOwn = { price = 20000, kickAfter = own, kickNow = false } } } } } })
		w:advance(3)
		local DR = d.W.Drive
		eq(DR.opts().kickNow, false, "the captain's choice")
		DR.RestoreOwnConfig()
		eq(choice(d), own and "now" or "off", "back on their own")
		T.clean(w)
	end
end)

test("remove at once: one click thanks the rider and takes them out, with free seats and nobody waiting", function()
	local w, d, DR = S.start({ riders = { DAN } })
	S.join(w, d, DAN)
	paid(w, d, DR, DAN)
	local before = #w:whispersTo(DAN)
	ok(at(DR, "/w ") < at(DR, out(DAN)), "the thanks come first: " .. lines(DR))
	S.says(d)
	S.click(d)
	w:advance(2)
	eq(#w:whispersTo(DAN), before + 1, "thanked")
	eq(inGroup(w, DAN), false, "out of the group")
	eq(S.row(d, DAN), nil, "off the list")
	crewStays(w)
	eq(at(DR, "/uninvite"), nil, "nobody else to remove")
	eq(#w.violations, 0, "nothing blocked")
	T.clean(w)
end)

test("remove at once: whispers through the chat box: the same click takes the rider out, and Enter still thanks them", function()
	local w, d, DR = S.start({ riders = { DAN }, opts = { whisperMode = "box" } })
	S.join(w, d, DAN)
	S.bring(w, d, DAN)
	DR.Do("PAID", DAN, DR.Due(S.row(d, DAN)))
	w:advance(1)
	local plan = DR.Plan()
	eq(plan.box and plan.box.kind, "thanks", "the thanks go into the chat box")
	ok(at(DR, out(DAN)), "and the click takes Dan out: " .. lines(DR))
	S.says(d)
	S.click(d)
	w:advance(1)
	eq(inGroup(w, DAN), false, "out of the group")
	eq(S.state(d, DAN), "paid", "the thanks are still owed")
	DR.MarkSent(S.row(d, DAN), "thanks")
	w:advance(1)
	eq(S.row(d, DAN), nil, "thanked: off the list")
	T.clean(w)
end)

test("remove at once: thanks too long for one click with the removal: the next click removes, and a waiting rider's summon goes before both", function()
	local w, d, DR = S.start()
	DR.db.templates.thanks = ("Thank you so much. "):rep(12)
	DR.MACRO_MAX = 215 -- (the longest thanks and a removal just fit into 255 for a name of 25 letters; not for one in other letters)
	S.join(w, d, DAN)
	paid(w, d, DR, DAN)
	local before = #w:whispersTo(DAN)
	ok(at(DR, "/w Dan") and not at(DR, "/uninvite"), "control: only the thanks fit: " .. lines(DR))
	-- Eve joins before that click: she is summoned first
	S.join(w, d, EVE)
	eq(at(DR, "/w Dan"), nil, "no room for the thanks beside the summon: " .. lines(DR))
	ok(at(DR, "/cast "), "the summon goes now: " .. lines(DR))
	S.says(d)
	S.click(d)
	w:advance(0.5)
	eq(S.state(d, EVE), "summoning", "Eve's summon runs")
	for _ = 1, 2 do
		S.says(d)
		S.click(d)
		w:advance(1)
	end
	eq(#w:whispersTo(DAN), before + 1, "thanked, once")
	eq(inGroup(w, DAN), false, "and removed by the click after it")
	eq(inGroup(w, EVE), true, "Eve, who is being summoned, stays")
	crewStays(w)
	T.clean(w)
end)

test("remove at once: the summon of a waiting rider stands before the thanks and the removal in the same click", function()
	local w, d, DR = S.start()
	DR.db.templates.thanks = "Thanks!"
	S.join(w, d, DAN)
	paid(w, d, DR, DAN)
	S.join(w, d, EVE)
	S.row(d, EVE).greeted = true
	local cast, thanks, gone = at(DR, "/cast "), at(DR, "/w "), at(DR, out(DAN))
	ok(cast and thanks and gone, "all three fit: " .. lines(DR))
	ok(cast < thanks and thanks < gone, "in that order: " .. lines(DR))
	eq(at(DR, out(EVE)), nil, "Eve is not removed")
	T.clean(w)
end)

test("remove at once: a removal with no room beside a summon that can't go now does not wait for it", function()
	local w, d, DR = S.start()
	S.join(w, d, DAN)
	paid(w, d, DR, DAN)
	DR.MarkSent(S.row(d, DAN), "thanks")
	S.join(w, d, EVE)
	local max = DR.MACRO_MAX
	DR.db.templates.greet = ("Hello and welcome. "):rep(8)
	local real = DR.SummonTrouble
	for room = 60, max do -- (whatever room the summon's own lines leave)
		DR.MACRO_MAX = room
		DR.SummonTrouble = function() return "mana" end
		if #out(DAN) <= room then ok(at(DR, out(DAN)), "no mana: Dan's removal is on the button at " .. room .. ": " .. lines(DR)) end
		DR.SummonTrouble = function() return nil end
		if at(DR, "/cast ") then ok(not at(DR, out(DAN)) or at(DR, "/cast ") < at(DR, out(DAN)), "the summon goes now: it stands first") end
	end
	DR.MACRO_MAX, DR.SummonTrouble = max, real
	T.clean(w)
end)

test("remove at once: Last ride closes with the click that thanks and removes", function()
	local w, d, DR = S.start({ riders = { DAN } })
	S.join(w, d, DAN)
	ok(DR.SetLastRide(true), "Last ride on")
	paid(w, d, DR, DAN)
	ok(DR.IsOpen(), "open: Dan is still to be thanked")
	S.says(d)
	S.click(d)
	w:advance(2)
	eq(inGroup(w, DAN), false)
	eq(DR.IsOpen(), false, "closed with that one click")
	eq(DR.LastRide(), false)
	crewStays(w)
	T.clean(w)
end)

test("remove at once: a timed shift that is over closes with the click that thanks and removes", function()
	local w, d, DR = S.start({ riders = { DAN } })
	S.join(w, d, DAN)
	d.W.Char().shiftEndsAt = d.env.time() - 1
	w:advance(2)
	ok(DR.LastRide() and DR.IsOpen(), "time is up: Dan is finished first")
	paid(w, d, DR, DAN)
	S.says(d)
	S.click(d)
	w:advance(2)
	eq(DR.IsOpen(), false, "closed")
	eq(d.W.Char().shiftEndsAt, 0)
	T.clean(w)
end)

test("remove at once: a shift does not stay open for a rider the game does not remove, nor for a removal nobody clicks", function()
	-- the game does nothing at "/uninvite"
	local w, d, DR = S.start({ riders = { DAN } })
	S.join(w, d, DAN)
	DR.SetLastRide(true)
	paid(w, d, DR, DAN)
	w.uninvite = function() end
	S.says(d)
	S.click(d)
	w:advance(1)
	ok(DR.IsOpen(), "a moment for the game")
	w:advance(4)
	eq(inGroup(w, DAN), true, "control: Dan could not be removed")
	eq(DR.IsOpen(), false, "closed all the same, with no click more")
	T.clean(w)
	-- another window of the crew has thanked Dan: only the removal is left here
	w, d, DR = S.start({ riders = { DAN } })
	S.join(w, d, DAN)
	DR.SetLastRide(true)
	paid(w, d, DR, DAN)
	DR.MarkSent(S.row(d, DAN), "thanks")
	w:advance(10)
	ok(DR.IsOpen(), "a while for the click")
	ok(at(DR, out(DAN)), "the button offers it")
	w:advance(60)
	eq(DR.IsOpen(), false, "then it closes by itself")
	T.clean(w)
	-- somebody who said no to the summon is not taken out for 30 seconds: the shift does not wait for that
	w, d, DR = S.start({ riders = { DAN } })
	S.join(w, d, DAN)
	DR.SetLastRide(true)
	DR.SaidNo(S.row(d, DAN))
	eq(S.state(d, DAN), "done", "control: the row says so")
	w:advance(2)
	eq(DR.IsOpen(), false, "closed")
	T.clean(w)
end)

test("remove at once: who still owes, holds a gift that can be taken back, said no, came along, clicks or is summoned again stays", function()
	local w, d, DR = S.start()
	S.join(w, d, DAN)
	w:invite(d, EVE) -- (by hand, while a rider waited)
	w:advance(5)
	S.bring(w, d, DAN)
	local dan = S.row(d, DAN)
	local function stays(name, why) eq(at(DR, out(name)), nil, why .. ": " .. lines(DR)) end
	stays(DAN, "owes the fare")
	dan.paid, dan.short = 100, true
	stays(DAN, "owes the rest")
	dan.paid, dan.short = 0, nil
	ok(DR.GiftRide(dan, true), "control: a gift")
	stays(DAN, "a gift that can be taken back")
	ok(DR.GiftUndo(dan))
	dan.refused, dan.state, dan.doneAt = true, "done", d.W.Now()
	stays(DAN, "said no a moment ago")
	dan.refused, dan.state, dan.doneAt = nil, "arrived", nil
	eq(S.row(d, EVE).cameWith, DAN, "control: a friend who came along")
	stays(EVE, "a friend added by hand")
	-- the crew, whatever their row says
	local bob = DR.Create(BOB, "done", "group")
	stays(BOB, "a clicker of the crew")
	DR.Remove(bob, "drop")
	-- paid, and asked for another ride in the group
	DR.Do("PAID", DAN, DR.Due(dan))
	w:botWhisper(DAN, d, "another summon to " .. S.SPOT .. " pls")
	w:advance(1)
	ok(S.state(d, DAN) ~= "paid" and S.state(d, DAN) ~= "done", "control: a new ride or a row to decide on: " .. tostring(S.state(d, DAN)))
	stays(DAN, "asked again")
	for _, state in ipairs({ "joined", "summoning", "waiting" }) do
		S.row(d, DAN).state = state
		stays(DAN, state)
	end
	T.clean(w)
end)

test("remove at once: a rider whose ride was a gift and who asks for another one is a rider again, not removed", function()
	local w, d, DR = S.start({ riders = { DAN } })
	S.join(w, d, DAN)
	S.bring(w, d, DAN)
	ok(DR.GiftRide(S.row(d, DAN), true), "control: a gift")
	w:advance(DR.GIFT_UNDO + 1)
	ok(at(DR, out(DAN)), "control: the button takes him out: " .. lines(DR))
	w:botWhisper(DAN, d, "thanks so much!")
	w:advance(1)
	ok(at(DR, out(DAN)), "a thank-you is no new ride")
	w:botWhisper(DAN, d, "can i get another summon to " .. S.SPOT .. " pls")
	w:advance(1)
	local c = S.row(d, DAN)
	ok(c and not c.gifted, "a new row, and no gift")
	eq(at(DR, out(DAN)), nil, "he stays: " .. lines(DR))
	T.clean(w)
end)

test("remove at once: a full group with a rider waiting: a paid rider whose thanks are another window's makes room now, as with When full", function()
	for _, now in ipairs({ true, false }) do
		local w, d, DR = S.start()
		S.join(w, d, DAN)
		paid(w, d, DR, DAN)
		DR.opts().kickNow = now
		S.row(d, DAN).cashier = S.key(BOB)
		DR.Speaks = function(k) return k ~= S.key(BOB) end
		eq(at(DR, "/w "), nil, "control: the thanks are not mine")
		eq(at(DR, out(DAN)), nil, "with free seats he has a minute")
		DR.opts().autoInvite = false
		DR.SetOpt("maxGroup", 4)
		ok(DR.Request(EVE, "whisper", "summon pls"), "control: Eve waits for a seat")
		ok(at(DR, out(DAN)), "his seat is needed: " .. lines(DR))
		crewStays(w)
		T.clean(w)
	end
end)
