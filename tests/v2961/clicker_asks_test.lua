-- 2.9.8: a rider a crew window hears (public chat, a portal ask, a whisper) is invited by the leader's window by itself, whether or
-- not that window is marked "My own window": under the driver's own switches and limits, at the driver's own fare. Everything else
-- such a window may not change stays so (tests/crew/own_windows_296_test.lua).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "298 clicker asks"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, CAL, KIM, LEE = "Ana Smith", "Cal Brown", "Kim Stone", "Lee Marsh"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT, PRICE = "Undercity", 50000
local ASK, PORT = "WTB summon to Undercity", "WTB portal to Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana drives and leads; Cal, a Mage, and Kim (o.kim: her class) are her crew and run Wuber; Lee runs Wuber too, stands in the
-- group and is nobody's crew. o.own: Ana marked Cal and Kim as her own windows. o.auto: "invite people from public chat" is on.
local function crew(o)
	o = o or {}
	local class = { [ANA] = "WARLOCK", [CAL] = "MAGE", [KIM] = o.kim or "ROGUE" }
	local w, c = H.NewWorld({}), {}
	for _, me in ipairs({ ANA, CAL, KIM }) do
		local list = {}
		for _, n in ipairs({ ANA, CAL, KIM }) do
			if n ~= me then list[#list + 1] = { name = n, role = class[n] == "WARLOCK" and "lock" or "helper", app = true } end
		end
		c[me] = w:addClient(me, { spot = SPOT, class = class[me], shards = 10, saved = { Wuber = { chars = { [key(me)] = {
			crew = list, captain = me == ANA and "" or ANA, wizard = true, price = PRICE,
			bookOwn = o.own and me == ANA and { [key(CAL)] = true, [key(KIM)] = true } or nil } } } } })
	end
	c[LEE] = w:addClient(LEE, { spot = SPOT, class = "WARLOCK" })
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = false }) end
	w:group({ ANA, CAL, KIM, LEE })
	w:advance(15)
	local A = c[ANA].W.Drive
	local said, print = {}, c[ANA].W.Print
	c[ANA].W.Print = function(text, ...) said[#said + 1] = tostring(text) return print(text, ...) end
	for _, me in ipairs({ ANA, CAL, KIM }) do c[me].W.Drive.opts().watchPublic = true end
	A.opts().autoInvite, A.opts().autoPublic, A.opts().answerPortals = true, o.auto ~= false, true
	A.SetPrice(PRICE)
	ok(A.SetOpen(true), "setup: Ana opens")
	w:advance(8)
	ok(c[CAL].W.Drive.Selling() and c[KIM].W.Drive.Selling(), "setup: the clickers' windows are open")
	local function marks()
		local n = 0
		for _, t in ipairs(said) do if t:find("is not marked as your own window", 1, true) then n = n + 1 end end
		return n
	end
	return w, A, c, marks
end

local line = 0
local function hears(client, who, text)
	line = line + 1
	client:fire("CHAT_MSG_CHANNEL", text or ASK, who, "", "Trade - City", "", "", 0, 2, "Trade", 0, line, "Player-1-00" .. line)
end

local function invited(w, who)
	local n = 0
	for _, i in ipairs(w.invites) do if not who or key(i.to) == key(who) then n = n + 1 end end
	return n
end
local function whispered(w, who)
	local n = 0
	for _, x in ipairs(w.whispers) do if key(tostring(x.to)) == key(who) then n = n + 1 end end
	return n
end
local function state(D, who) local r = D.customers[key(who)] return r and r.state or "gone" end

test("298 clicker asks: a public request only a clicker hears is invited by itself, marked or not", function()
	for _, own in ipairs({ false, true }) do
		local tag = own and "marked: " or "not marked: "
		local w, A, c, marks = crew({ own = own })
		hears(c[CAL], DAN)
		w:advance(4)
		eq(state(A, DAN), "invited", tag .. "Dan's row")
		eq(invited(w, DAN), 1, tag .. "one invite")
		eq(w.invites[#w.invites].from, ANA, tag .. "from the leader")
		eq(A.customers[key(DAN)].price, PRICE, tag .. "the driver's fare")
		eq(A.customers[key(DAN)].relayFrom, "public", tag .. "heard in public chat")
		eq(whispered(w, DAN), 0, tag .. "an invited rider gets no whisper back")
		hears(c[KIM], DAN)
		hears(c[CAL], DAN)
		w:advance(6)
		eq(invited(w, DAN), 1, tag .. "heard by the other clicker too, and again: still one")
		eq(marks(), 0, tag .. "nothing is said about marking a window")
		T.clean(w)
	end
end)

test("298 clicker asks: driver and clicker hear the same line, in both orders: invited once, never left as a lead", function()
	for _, text in ipairs({ ASK, PORT }) do
		for _, first in ipairs({ "driver", "clicker", "clicker, and at once" }) do
			local tag = text .. ", first the " .. first .. ": "
			local w, A, c, marks = crew()
			if first == "driver" then
				hears(c[ANA], DAN, text)
				hears(c[CAL], DAN, text)
				hears(c[KIM], DAN, text)
			else
				hears(c[CAL], DAN, text)
				if first == "clicker" then w:advance(2) end
				hears(c[ANA], DAN, text)
			end
			w:advance(6)
			eq(invited(w, DAN), 1, tag .. "one invite")
			eq(state(A, DAN), "invited", tag .. "the row")
			ok(whispered(w, DAN) <= 1, tag .. "one whisper at most: " .. whispered(w, DAN))
			eq(A.customers[key(DAN)].price, PRICE, tag .. "the fare")
			eq(marks(), 0, tag .. "nothing said")
			T.clean(w)
		end
	end
end)

test("298 clicker asks: with public invites off the rider is listed and whispered back once, as when the driver hears them", function()
	for _, own in ipairs({ false, true }) do
		for _, first in ipairs({ "clicker", "both clickers", "driver" }) do
			local tag = (own and "marked, " or "not marked, ") .. first .. ": "
			local w, A, c, marks = crew({ own = own, auto = false })
			if first == "driver" then hears(c[ANA], DAN) end
			hears(c[CAL], DAN)
			if first == "both clickers" then hears(c[KIM], DAN) end
			w:advance(4)
			eq(state(A, DAN), "lead", tag .. "listed")
			eq(invited(w, DAN), 0, tag .. "not invited")
			eq(whispered(w, DAN), 1, tag .. "whispered back once")
			eq(w:whispersTo(DAN, "reply")[1].text, A.ReplyText(SPOT, A.EffectivePrice()), tag .. "the usual words")
			w:advance(15)
			hears(c[KIM], DAN)
			w:advance(4)
			eq(whispered(w, DAN), 1, tag .. "asked again: no second whisper within the hour")
			eq(marks(), 0, tag .. "nothing said")
			T.clean(w)
		end
	end
end)

test("298 clicker asks: a portal ask only a clicker hears: invited and whispered once; with public invites off listed and whispered", function()
	for _, own in ipairs({ false, true }) do
		for _, auto in ipairs({ true, false }) do
			local tag = (own and "marked, " or "not marked, ") .. (auto and "invites on: " or "invites off: ")
			local w, A, c = crew({ own = own, auto = auto })
			hears(c[CAL], DAN, PORT)
			hears(c[KIM], DAN, PORT)
			w:advance(5)
			eq(state(A, DAN), auto and "invited" or "lead", tag .. "the row")
			eq(invited(w, DAN), auto and 1 or 0, tag .. "invites")
			eq(whispered(w, DAN), 1, tag .. "one whisper")
			eq(A.customers[key(DAN)].portalAsk, SPOT, tag .. "known as a portal ask")
			T.clean(w)
		end
	end
	local w, A, c = crew()
	A.opts().answerPortals = false
	hears(c[CAL], DAN, PORT)
	w:advance(5)
	eq(state(A, DAN), "gone", "answer portal asks is off: not listed")
	eq(invited(w) + whispered(w, DAN), 0, "nothing goes out")
	T.clean(w)
end)

test("298 clicker asks: a whisper a crew window passes on is invited, from a Warlock and from any other class", function()
	for _, kim in ipairs({ "WARLOCK", "ROGUE" }) do
		local w, A, c, marks = crew({ kim = kim, auto = false }) -- (public invites off: a whisper is no public ask)
		if kim == "WARLOCK" then w:botWhisper(DAN, c[KIM], "summon to undercity pls") else c[KIM].W.Drive.Send("ASK", DAN, "", SPOT, PRICE) end
		w:advance(5)
		eq(invited(w, DAN), 1, kim .. ": invited once")
		eq(state(A, DAN), "invited", kim .. ": the row")
		eq(A.customers[key(DAN)].relayFrom, "whisper", kim .. ": heard as a whisper")
		eq(marks(), 0, kim .. ": nothing said")
		T.clean(w)
	end
end)

test("298 clicker asks: the older kind of public ask is invited too", function()
	local w, A, c = crew()
	c[CAL].W.Drive.Send("ASK", DAN, "pub", SPOT, PRICE)
	w:advance(4)
	eq(invited(w, DAN), 1, "invited")
	T.clean(w)
end)

test("298 clicker asks: the driver's own switches, pause, block list and holds decide", function()
	-- the invite switch off: listed for one click
	local w, A, c = crew()
	A.opts().autoInvite = false
	hears(c[CAL], DAN)
	w:advance(8)
	eq(invited(w), 0, "invite switch off: nobody invited")
	eq(state(A, DAN), "lead", "listed")
	A.Invite(A.customers[key(DAN)])
	w:advance(3)
	eq(invited(w, DAN), 1, "one click invites")
	T.clean(w)
	-- the driver's Pause: waits, and goes out after Resume
	w, A, c = crew()
	A.SetPaused(true)
	w:advance(1)
	hears(c[CAL], DAN)
	w:advance(8)
	eq(invited(w), 0, "paused: nobody invited")
	A.SetPaused(false)
	w:advance(5)
	eq(invited(w, DAN), 1, "after Resume")
	T.clean(w)
	-- away, on a flight or in an instance: ignored, as what the driver's own window hears
	w, A, c = crew()
	local why = A.AutoPauseReason
	A.AutoPauseReason = function() return "away" end
	hears(c[CAL], DAN)
	w:advance(5)
	eq(state(A, DAN), "gone", "away: ignored")
	A.AutoPauseReason = why
	-- closed
	A.SetOpen(false)
	c[CAL].W.Drive.Send("ASK", DAN, "public", SPOT, PRICE, SPOT)
	w:advance(5)
	eq(state(A, DAN), "gone", "closed: ignored")
	eq(invited(w), 0, "nobody invited")
	T.clean(w)
	-- blocked, not served for now, and one who left two invites unanswered
	w, A, c = crew()
	A.db.blocklist[key(DAN)] = { at = 1, why = "rude" }
	local hold = A.ServeHold
	A.ServeHold = function(n) return key(tostring(n)) == key(EVE) and 1 or hold(n) end
	A.missed["fay reed"] = { at = c[ANA].env.GetTime(), till = c[ANA].env.GetTime() + 600 }
	for _, who in ipairs({ DAN, EVE, "Fay Reed" }) do hears(c[CAL], who) end
	w:advance(8)
	eq(state(A, DAN), "gone", "blocked: not even listed")
	eq(state(A, EVE), "lead", "not served for now: listed")
	eq(state(A, "Fay Reed"), "lead", "two invites unanswered: listed")
	eq(invited(w), 0, "nobody invited")
	eq(whispered(w, DAN) + whispered(w, EVE), 0, "nobody whispered")
	T.clean(w)
end)

test("298 clicker asks: the driver's invites a minute hold, the others wait in the queue and follow", function()
	local w, A, c = crew()
	A.opts().inviteCap = 3
	A.MaxGroup = function() return 40 end
	A.opts().oneAtATime = false
	A.InRaid = function() return true end
	local names = {}
	for i = 1, 5 do
		names[i] = "Dan" .. string.char(96 + i) .. " Miller"
		w:addBot(names[i], { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = false })
	end
	for _, n in ipairs(names) do hears(c[CAL], n) end
	w:advance(30)
	eq(invited(w), 3, "three in the first minute")
	for _, n in ipairs(names) do ok(state(A, n) == "invited" or state(A, n) == "queued", n .. " is no lead: " .. state(A, n)) end
	w:advance(45)
	eq(invited(w), 5, "the others in the next")
	T.clean(w)
end)

test("298 clicker asks: the fare in the ask is not the driver's; a crew Warlock's row counts as before", function()
	for _, kim in ipairs({ "ROGUE", "WARLOCK" }) do
		for _, how in ipairs({ "", "public", "pub", "port" }) do
			for _, fare in ipairs({ 6000, 90000 }) do
				local tag = kim .. ", '" .. how .. "', " .. fare .. ": "
				local w, A, c = crew({ kim = kim })
				c[KIM].W.Drive.Send("ASK", DAN, how, SPOT, fare, SPOT)
				w:advance(4)
				local r = A.customers[key(DAN)]
				eq(r and r.state, "invited", tag .. "invited")
				eq(r.price, kim == "WARLOCK" and fare or PRICE, tag .. "the fare")
				eq(r.agreed, nil, tag .. "no deal of the driver's")
				if kim == "ROGUE" then
					c[KIM].W.Drive.Send("ASK", DAN, how, SPOT, fare, SPOT)
					w:advance(2)
					eq(r.price, PRICE, tag .. "said again: the fare stays")
				end
				T.clean(w)
			end
		end
	end
	-- listed only: the driver's fare too
	local w, A, c = crew({ auto = false })
	c[CAL].W.Drive.Send("ASK", DAN, "public", SPOT, 6000, SPOT)
	w:advance(3)
	eq(A.customers[key(DAN)].price, PRICE, "a listed rider: the driver's fare")
	eq(w:whispersTo(DAN, "reply")[1].text, A.ReplyText(SPOT, A.EffectivePrice()), "and the whisper names it")
	T.clean(w)
end)

test("298 clicker asks: twenty riders a minute from one crew window, as many as a driver can set to invite; more are listed", function()
	local w, A, c, marks = crew()
	eq(A.CREW_ASKS, 20, "the limit")
	A.SetOpt("inviteCap", 999)
	ok(A.CREW_ASKS >= A.opts().inviteCap, "never under the most invites a minute a driver can choose")
	A.SetPaused(true) -- (only who is taken counts here)
	local function name(i) return "Dan" .. string.char(96 + i) .. " Miller" end
	for i = 1, 21 do
		c[CAL].W.Drive.Send("ASK", name(i), "public", SPOT, PRICE, SPOT)
		c[CAL].W.Drive.Send("ASK", name(i), "public", SPOT, PRICE, SPOT)
		w:advance(2.1)
	end
	w:advance(1)
	for i = 1, 20 do eq(state(A, name(i)), "queued", name(i)) end
	eq(state(A, name(21)), "lead", "the next one in the same minute waits for a click")
	c[KIM].W.Drive.Send("ASK", name(22), "public", SPOT, PRICE, SPOT)
	w:advance(1)
	eq(state(A, name(22)), "queued", "the other clicker has a count of her own")
	w:advance(61)
	c[CAL].W.Drive.Send("ASK", name(23), "public", SPOT, PRICE, SPOT)
	w:advance(1)
	eq(state(A, name(23)), "queued", "a minute later")
	eq(marks(), 0, "nothing said")
	T.clean(w)
end)

test("298 clicker asks: settings, price, pause, texts and block list from a clicker that is not marked still do nothing", function()
	local w, A, c = crew()
	local C, ch = c[CAL].W.Drive, A.char()
	local service, mode = ch.service, A.opts().whisperMode
	A.Blacklist(EVE, "rude")
	hears(c[CAL], DAN)
	w:advance(4)
	eq(state(A, DAN), "invited", "setup: Dan is invited")
	C.Send("CFG", 0, 6000, 9, 0, "off", "Orgrimmar", "", "sell", 0, 0, 0)
	C.Send("SVC", "Moonlit Rides", "taxi", "-", "")
	C.Send("TPL", "thanks", "Thank you and see you soon")
	C.Send("PAU", 1)
	C.Send("BLK", key(DAN), "rude", "")
	C.Send("UBL", key(EVE))
	C.Send("DROP", DAN)
	w:advance(8)
	-- and the same from a leading clicker
	c[ANA].env.C_PartyInfo.PromoteToLeader(CAL)
	w:advance(2)
	C.Send("CFG", 0, 6000, 9, 0, "off", "Orgrimmar", "", "sell", 0, 0, 0)
	C.Send("SVC", "Moonlit Rides", "taxi", "-", "")
	C.Send("PAU", 1)
	w:advance(8)
	eq(ch.price, PRICE, "the price")
	eq(ch.drive, true, "open")
	eq(ch.paused == true, false, "not paused")
	eq(ch.service, service, "the service name")
	eq(A.opts().whisperMode, mode, "how whispers leave")
	eq(A.db.templates.thanks, nil, "the texts")
	eq(A.db.blocklist[key(DAN)], nil, "nobody blocked")
	ok(A.db.blocklist[key(EVE)], "nobody unblocked")
	eq(state(A, DAN), "invited", "nobody taken off the list")
	T.clean(w)
end)

test("298 clicker asks: somebody in the group who is not in the crew gets nobody invited, nor does a crew member who left the group", function()
	local w, A, c = crew()
	c[LEE].env.C_ChatInfo.SendAddonMessage("WUBERT", table.concat({ "ASK", "1", DAN, "public", SPOT, tostring(PRICE), SPOT }, "~"), "PARTY")
	c[LEE].env.C_ChatInfo.SendAddonMessage("WUBERT", table.concat({ "ASK", "1", EVE, "", SPOT, tostring(PRICE) }, "~"), "PARTY")
	w:advance(5)
	eq(state(A, DAN), "gone", "a public ask: not listed")
	eq(state(A, EVE), "gone", "a whisper: not listed")
	-- (the same words from a clicker of the crew count: the message above is a well-made one)
	c[CAL].env.C_ChatInfo.SendAddonMessage("WUBERT", table.concat({ "ASK", "1", DAN, "public", SPOT, tostring(PRICE), SPOT }, "~"), "PARTY")
	w:advance(4)
	eq(invited(w, DAN), 1, "control: from the crew")
	w:leave(KIM)
	w:advance(2)
	A.Apply("ASK", key(KIM), EVE, "public", SPOT, PRICE, SPOT)
	A.Apply("ASK", key(LEE), EVE, "public", SPOT, PRICE, SPOT)
	w:advance(5)
	eq(invited(w, EVE), 0, "no invite")
	T.clean(w)
end)
