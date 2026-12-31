-- 3.0.4: the driver gives a ride away, and it can't be taken back any more. A rider with a booking in Wuber hears it from their own Wuber, as
-- before. Everybody else gets one whisper in the driver's name (Drive.AutoLines, DR.TellGift). The driver's chat says that the gift
-- was given, and that the rider was told only when a message went.
-- lua5.1 tests/run.lua --files=v304/gift_told_test
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local DAN, LOCK, BEA, HOME = G.DAN, G.LOCK, G.BEA, G.HOME
local WORDS = "This trip is on me, Dan - nothing to pay. Enjoy!"
local GIVEN, TOLD = "Gift given: Dan Moss pays nothing for this ride.", "Gift given: Dan Moss pays nothing for this ride, and has been told."

-- the lines about a gift in this window's chat, from now on
local function listen(c)
	local lines, real = {}, c.W.Print
	c.W.Print = function(text, ...)
		text = tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		if text:find("Gift given", 1, true) then lines[#lines + 1] = text end
		return real(text, ...)
	end
	return function() return table.concat(lines, "|") end
end
local function scene(o)
	o = o or {}
	o.guild, o.set = o.guild or false, o.set or false
	local s = G.scene(o)
	s.said = listen(s.d)
	return s
end
-- what Dan was whispered about the gift: how many, and how the last one went ("auto": by itself, "macro": the big button's click)
local function gifts(s, words)
	local n, how = 0, nil
	for _, x in ipairs(s.w:whispersTo(DAN)) do if x.text == (words or WORDS) then n, how = n + 1, x.how end end
	return n, how
end
local function give(s) ok(s.d.W.Driver.GiveRide(G.row(s)), "the driver's click on Gift") end
local function press(s)
	local b = s.d.env.WuberDriveButton
	ok(b and H.visible(b), "the big button is there")
	s.d:clickOn(b)
	s.w:advance(1)
end
-- (a T.Wash is no frame: its middle)
local function shines(r) return r.gold ~= nil and r.gold.parts.M:IsShown() end
local function clean(s)
	eq(#(s.w.violations or {}), 0, "no rule of the game or of Wuber's own is broken: " .. tostring((s.w.violations or {})[1]))
	T.clean(s.w)
end

test("v304 gift told: a rider who whispered, without Wuber: one whisper once Undo is over, and the driver's chat says that they were told", function()
	local s = scene()
	local c = G.join(s)
	s.w:advance(5)
	give(s)
	s.w:advance(4.5)
	eq(gifts(s), 0, "not while it can be taken back")
	eq(s.said(), "", "nor a line for the driver")
	s.w:advance(1)
	local n, how = gifts(s)
	eq(n, 1, "one whisper") eq(how, "auto", "by itself")
	eq(s.said(), TOLD)
	eq(c.state, "joined", "control: their own whisper starts nothing")
	eq(#s.DR.Sorted(), 1, "and makes no new row")
	G.cast(s)
	s.w:move(DAN, HOME)
	s.w:advance(60)
	eq(gifts(s), 1, "never again on this ride")
	eq(s.said(), TOLD, "one line")
	G.free(s, "a gift")
	clean(s)
end)

test("v304 gift told: with Hide names on the whisper has the rider's own name", function()
	local s = scene()
	s.d.W.db.streamHide = true
	ok(s.d.W.StreamOn(), "control: Hide names is on")
	G.join(s)
	s.w:advance(5)
	give(s)
	s.w:advance(6)
	ok(not s.d.W.ShowName(DAN, "rider"):find("Dan", 1, true), "control: the screen says a number")
	eq(gifts(s), 1, "their name, not a number")
	clean(s)
end)

test("v304 gift told: the greeting named the price before, the main case: they hear that there is nothing to pay", function()
	local s = scene()
	G.join(s)
	s.DR.MarkSent(G.row(s), "greet") -- (the click that greets and casts)
	G.cast(s)
	ok(G.row(s).greeted, "control: greeted")
	give(s)
	s.w:advance(5.5)
	eq(gifts(s), 1)
	clean(s)
end)

test("v304 gift told: they land within the seconds, or stand there and owe: told at once, and after Undo", function()
	for _, before in ipairs({ true, false }) do
		local s = scene({ opts = { autoTrade = false } })
		G.join(s)
		G.cast(s)
		if before then give(s) end
		s.w:move(DAN, HOME)
		s.w:advance(3)
		if not before then
			eq(G.row(s).state, "arrived", "control: landed, and owes")
			give(s)
			eq(gifts(s), 0)
			s.w:advance(5.5)
		end
		eq(gifts(s), 1, before and "as they land" or "after Undo")
		clean(s)
	end
end)

test("v304 gift told: taken back: nobody hears anything", function()
	local s = scene()
	G.join(s)
	give(s)
	s.w:advance(4)
	eq(s.DR.GiftUndo(G.row(s)), true)
	s.w:advance(60)
	eq(gifts(s), 0) eq(s.said(), "")
	give(s)
	s.w:advance(6)
	eq(gifts(s), 1, "control: given again, and kept")
	clean(s)
end)

test("v304 gift told: a rider with Wuber who whispered hears it like anybody; one who booked gets no whisper, only their own Wuber's message", function()
	local s = scene({ wuber = true })
	s.w:botWhisper(DAN, s.d, "summon pls")
	s.w:advance(6)
	if not s.r.W.InGroup() and s.w:player(DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
	local c = G.row(s)
	eq(c and c.state, "joined", "control: in the group") eq(c.wuberRide, nil, "control: no booking")
	give(s)
	s.w:advance(6)
	eq(gifts(s), 1, "whispered") eq(s.said(), TOLD)
	clean(s)

	s = scene({ wuber = true })
	G.join(s)
	give(s)
	s.w:advance(6)
	eq(s.r.W.ride.gifted, true, "their Wuber knows")
	s.w:advance(30)
	eq(gifts(s), 0, "booked: no whisper")
	eq(s.said(), TOLD, "the driver reads that they were told")
	clean(s)
end)

test("v304 gift told: a greeting in Wuber's own words says that the ride is free: no whisper on top; the driver's own words say the fare: the whisper goes", function()
	for _, own in ipairs({ false, true }) do
		local s = scene()
		if own then ok(s.DR.SetTemplate("greet", "Hello {name}, your summon is on its way, it is {price}."), "the driver's own greeting") end
		local c = G.join(s)
		give(s)
		s.w:advance(1)
		eq(s.DR.Text("greet", c):find("The ride is free.", 1, true) ~= nil, not own, "control: what it says")
		s.DR.MarkSent(c, "greet")
		eq(c.giftHeld, nil, "control: the greeting settled it")
		s.w:advance(30)
		eq(gifts(s), own and 1 or 0)
		eq(s.said(), TOLD)
		clean(s)
	end
end)

test("v304 gift told: whispers off: none, not even on a click, and the driver's line claims nothing", function()
	local s = scene({ opts = { whisperMode = "off" } })
	G.join(s)
	give(s)
	s.w:advance(6)
	eq(gifts(s), 0) eq(s.said(), GIVEN)
	eq(G.owed(s):find("gift", 1, true), nil, "nor does the button offer it")
	s.DR.SetOpt("whisperMode", "macro")
	s.w:advance(30)
	eq(gifts(s), 0, "nor later, when they are on again")
	clean(s)
end)

test("v304 gift told: whispers by hand: the big button puts it into the chat box, and it goes with the driver's Enter", function()
	local s = scene({ opts = { whisperMode = "box" } })
	local c = G.join(s)
	give(s)
	s.w:advance(10)
	eq(gifts(s), 0, "nothing by itself") eq(s.said(), GIVEN)
	eq(G.owed(s), "gift", "the button has it")
	local line
	s.DR.ChatBox = function(text) line = text return true end
	s.DR.OpenBox(c, "gift")
	ok(line and line:find(WORDS, 1, true), "in the chat box: " .. tostring(line))
	eq(G.owed(s), "gift", "still owed until it is sent")
	s.d:fire("CHAT_MSG_WHISPER_INFORM", WORDS, DAN)
	eq(G.owed(s), "", "sent: once")
	clean(s)
end)

-- (the words in the box are those of the moment it was filled, whatever the ride costs by the Enter)
for _, x in ipairs({ { "with the fare", 2, false }, { "with the fare", 8, false }, { "as a free ride's", 2, true }, { "as a free ride's", 8, true } }) do
	test(("v304 gift told: whispers by hand: the greeting stands in the chat box %s, and Enter comes %d s after the click on Gift"):format(x[1], x[2]), function()
		local s = scene({ opts = { whisperMode = "box" } })
		local c, line = G.join(s), nil
		s.DR.ChatBox = function(text) line = text return true end
		if x[3] then give(s) end
		s.DR.OpenBox(c, "greet")
		eq(line:find("The ride is free.", 1, true) ~= nil, x[3], "control: what stands in the box: " .. line)
		if not x[3] then give(s) end
		s.w:advance(x[2])
		s.d:fire("CHAT_MSG_WHISPER_INFORM", (line:gsub("^/%S+%s+%S+%s+", "")), DAN)
		ok(c.greeted, "control: the greeting counts as sent")
		s.w:advance(30)
		if x[3] then
			eq(G.owed(s), "", "they have heard it: nothing more to say")
			if x[2] < 5 then eq(s.said(), TOLD) end
		else
			eq(s.said(), GIVEN, "the driver's line claims nothing")
			eq(G.owed(s), "gift", "the button has the gift whisper")
			s.DR.OpenBox(c, "gift")
			ok(line:find(WORDS, 1, true), "in the chat box: " .. line)
			s.d:fire("CHAT_MSG_WHISPER_INFORM", WORDS, DAN)
			eq(G.owed(s), "", "sent: once")
		end
		eq(gifts(s), 0, "and nothing by itself")
		clean(s)
	end)
end

test("v304 gift told: a greeting that was put into the chat box twice and never sent told them nothing: the gift is still to be said", function()
	local s = scene({ opts = { whisperMode = "box" } })
	local c = G.join(s)
	give(s)
	s.DR.ChatBox = function() return true end
	for _ = 1, 3 do s.DR.OpenBox(c, "greet") end
	eq(c.giftHeld, nil, "control: given up, and settled")
	eq(s.said(), GIVEN, "nothing claimed")
	eq(G.owed(s), "gift")
	clean(s)
end)

test("v304 gift told: somebody who never whispered (added by hand): never by itself, the big button's click has it", function()
	local s = scene()
	s.DR.Request(DAN, "manual")
	s.w:advance(6)
	local c = G.row(s)
	eq(c and c.state, "joined", "control: in the group")
	c.greeted = true
	give(s)
	s.w:advance(12)
	eq(gifts(s), 0, "not by itself") eq(s.said(), GIVEN)
	eq(G.owed(s), "gift")
	press(s)
	local n, how = gifts(s)
	eq(n, 1, "with the click") eq(how, "macro")
	eq(G.owed(s), "", "once")
	clean(s)
end)

test("v304 gift told: in a fight it waits, and goes once after it", function()
	local s = scene()
	G.join(s)
	give(s)
	s.w:enterCombat(s.d)
	s.w:advance(10)
	eq(gifts(s), 0) eq(s.said(), GIVEN, "final, and nobody was told yet")
	s.w:leaveCombat(s.d)
	s.w:advance(4)
	eq(gifts(s), 1) eq(s.said(), GIVEN .. "|" .. TOLD)
	s.w:advance(30)
	eq(gifts(s), 1)
	clean(s)
end)

test("v304 gift told: they have left the group: no whisper after them", function()
	local s = scene()
	G.join(s)
	G.cast(s)
	give(s)
	s.w:leave(DAN)
	s.w:advance(30)
	eq(gifts(s), 0)
	eq(G.row(s), nil, "control: off the list")
	clean(s)
end)

test("v304 gift told: a /reload while Undo is there: told once afterwards; a /reload after it: not a second time", function()
	for _, held in ipairs({ true, false }) do
		local s = scene()
		G.join(s)
		give(s)
		s.w:advance(held and 2 or 6)
		eq(gifts(s), held and 0 or 1, "control")
		s.d = s.w:reload(s.d)
		s.DR = s.d.W.Drive
		local said = listen(s.d)
		s.w:advance(40)
		eq(G.row(s) and G.row(s).gifted, true, "control: still their gift")
		eq(gifts(s), 1, held and "after the /reload" or "only the one before it")
		eq(said(), held and TOLD or "")
		s.d = s.w:reload(s.d)
		s.w:advance(40)
		eq(gifts(s), 1, "and never again")
		clean(s)
	end
end)

test("v304 gift told: two windows of one crew: only the one whose driver clicked tells the rider; a booked one hears it from the window they booked with", function()
	for i, clicks in ipairs({ LOCK, BEA, BEA }) do
		local booked = i == 3
		local w = H.NewWorld({})
		local function saved(me, other)
			return { Wuber = { chars = { [G.key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = me == LOCK and "" or LOCK, wizard = true, frontDoor = true, price = G.FARE } } } }
		end
		local a = w:addClient(LOCK, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(LOCK, BEA), version = G.VER })
		local b = w:addClient(BEA, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(BEA, LOCK), version = G.VER })
		local r
		if booked then
			r = w:addClient(DAN, { spot = G.FAR, class = "MAGE", money = 1000000, version = G.VER })
			r.W.Char().frontDoor = true
		else
			w:addBot(DAN, { spot = G.FAR, class = "MAGE", acceptsInvites = true, money = 1000000 })
		end
		w:group({ LOCK, BEA })
		w:advance(15)
		a.W.Drive.SetOpen(true)
		w:advance(8)
		if booked then ok(r.W.RequestRide(G.key(LOCK)), "booked") else w:botWhisper(DAN, a, "summon pls") end
		w:advance(8)
		if booked and not r.W.InGroup() and w:player(DAN).pendingInvite then r.env.AcceptGroup() w:advance(3) end
		local s = { w = w, d = clicks == LOCK and a or b }
		s.DR = s.d.W.Drive
		local other = clicks == LOCK and b or a
		local mine, theirs = listen(s.d), listen(other)
		eq(G.row(s) and G.row(s).state, "joined", "control: both windows list him")
		give(s)
		w:advance(12)
		eq(other.W.Drive.customers[G.key(DAN)].gifted, true, "control: the other window knows")
		eq(theirs(), "", "its chat says nothing")
		if booked then
			eq(r.W.ride.gifted, true, "his Wuber knows")
			eq(gifts(s), 0) eq(mine(), GIVEN, "this window did not tell him itself")
			eq(G.owed(s), "", "nor has it anything to send")
		elseif clicks == LOCK then
			eq(gifts(s), 1, "the window he whispered") eq(mine(), TOLD)
		else
			-- (Bea was never asked: Wuber sends nothing by itself to somebody who did not write to that window)
			eq(gifts(s), 0) eq(mine(), GIVEN)
			eq(G.owed(s), "gift", "her big button has it")
		end
		for _, p in ipairs(other.W.Drive.Pending()) do ok(p.kind ~= "gift", "the other window has nothing to send") end
		clean(s)
	end
end)

test("v304 gift told: a guild ride on the house is no gift of the driver's: no whisper, no line", function()
	local s = scene({ wuber = true, guild = G.OURS, set = true })
	G.join(s)
	s.w:advance(20)
	eq(G.row(s).gifted, true, "control: free")
	eq(gifts(s), 0) eq(s.said(), "")
	clean(s)
end)

test("v304 gift told: the words in every language fit a whisper, keep the name, and no Wuber reads them as a request", function()
	for _, loc in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local s = scene({ locale = loc ~= "enUS" and loc or nil })
		local c = G.join(s)
		local line = s.DR.Text("gift", c)
		ok(line:find("Dan", 1, true) and not line:find("{", 1, true), loc .. ": " .. line)
		ok(#line <= s.DR.TEXT_MAX, loc .. ": " .. #line .. " bytes")
		eq(line == WORDS, loc == "enUS", loc .. ": in the driver's language")
		eq(s.DR.Classify(line), "other", loc)
		give(s)
		s.w:advance(6)
		eq(gifts(s, line), 1, loc)
		clean(s)
	end
end)

test("v304 gift told: the row: a golden gift at the click, and a golden light over the row as soon as it is final; nothing moves", function()
	for _, wide in ipairs({ false, true }) do
		local s = scene()
		G.join(s)
		if wide then s.d.W.db.unfolded = true end
		T.openDrive(s.d)
		s.d.W.UI.ShowDrive("console")
		s.w:advance(1)
		local function row()
			s.d.W.Driver.RefreshNow()
			for _, r in ipairs(s.d.W.Driver.ui.console.rows) do if r.c == G.row(s) and r:IsVisible() then return r end end
		end
		local r = row()
		ok(not shines(r), "no light on an ordinary ride")
		local h, x = r:GetHeight(), r.more:GetLeft()
		s.d:clickOn(r.give)
		s.w:advance(0.5)
		r = row()
		ok(r.given:IsVisible() and not shines(r), "given, Undo still there")
		s.w:advance(5)
		r = row()
		ok(r.given:IsVisible() and shines(r), "final: the row shines")
		eq(r:GetHeight(), h, "no higher")
		ok(math.abs(r.more:GetLeft() - x) < 0.6, "Options has not moved")
		G.row(s).gifted = nil
		r = row()
		ok(not shines(r), "gone with the gift")
		clean(s)
	end
end)
