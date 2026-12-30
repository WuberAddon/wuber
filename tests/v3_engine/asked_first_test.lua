-- tests/v3_engine/asked_first_test.lua: riders who asked you themselves come first.
--   the line      in Wuber, by whisper and in a chat this window reads come before riders only another window of the crew has heard;
--                 among themselves each keeps the order they came in. The place a rider is told, and the riders a new booking waits for,
--                 go by the same order (Drive/Queue.lua DR.AskOrder)
--   both ways     one row, counted as asked themselves, whichever came first
--   the place     who has been invited or is in the group is not passed by somebody who comes later
--   the limit     a rider only the crew heard is invited by itself twice in five minutes, then they are a row for one click
--   nothing slower  with nobody asking directly, up to twenty a minute from one window are taken as before
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "asked first"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT, PRICE = "Undercity", 50000
local ASK = "summon to undercity pls"
local DAN, EVE, FAY, GIL, HAL = "Dan Miller", "Eve Moss", "Fay Reed", "Gil Stone", "Hal West"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana (a Warlock) drives and leads (o.lead: Cal leads); Bea (a Mage) only clicks, Cal is the crew's second Warlock. o.own: Ana
-- marked Bea as her own window ("all": Cal too)
local function crew(o)
	o = o or {}
	local class = { [ANA] = "WARLOCK", [BEA] = "MAGE", [CAL] = "WARLOCK" }
	local w, c = H.NewWorld({}), {}
	for _, me in ipairs({ ANA, BEA, CAL }) do
		local list = {}
		for _, n in ipairs({ ANA, BEA, CAL }) do
			if n ~= me then list[#list + 1] = { name = n, role = class[n] == "WARLOCK" and "lock" or "helper", app = true } end
		end
		c[me] = w:addClient(me, { spot = SPOT, class = class[me], shards = 10, saved = { Wuber = { chars = { [key(me)] = {
			crew = list, captain = me == ANA and "" or ANA, wizard = true, price = PRICE,
			bookOwn = o.own and me == ANA and { [key(BEA)] = true, [key(CAL)] = o.own == "all" or nil } or nil } } } } })
	end
	for _, n in ipairs({ DAN, EVE, FAY, GIL, HAL }) do w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = o.joins == true }) end
	w:group(o.lead and { o.lead, ANA, BEA } or { ANA, BEA, CAL })
	w:advance(15)
	for _, me in ipairs({ ANA, BEA, CAL }) do
		local opts = c[me].W.Drive.opts()
		opts.watchPublic, opts.autoInvite, opts.autoPublic, opts.inviteCap = true, true, true, 20
	end
	local A = c[ANA].W.Drive
	A.SetPrice(PRICE)
	ok(A.SetOpen(true), "setup: Ana opens")
	w:advance(8)
	return w, A, c
end

-- the group is full (true), or takes riders again
local function full(A, on) A.opts().maxGroup = on and 3 or 5 end

local line = 0
local function chat(client, who)
	line = line + 1
	client:fire("CHAT_MSG_CHANNEL", "WTB summon to Undercity", who, "", "Trade - City", "", "", 0, 2, "Trade", 0, line, "Player-1-00" .. line)
end
local function whisper(client, who, text)
	line = line + 1
	client:fire("CHAT_MSG_WHISPER", text or ASK, who, "", "", who, "", 0, 0, "", 0, line, "Player-1-00" .. line)
end
local function app(w, client, who, id) w:inject(who, "R~1~" .. id .. "~" .. SPOT .. "~" .. PRICE .. "~0~0~" .. client.W.VERSION, "WHISPER", client) end

local function waiting(A)
	local out = {}
	for _, c in ipairs(A.Sorted()) do if c.state == "queued" then out[#out + 1] = c.name:match("^%S+") end end
	return table.concat(out, " ")
end
local function state(A, who) local c = A.customers[key(who)] return c and c.state or "gone" end
local function invites(w, who)
	local n = 0
	for _, i in ipairs(w.invites) do if not who or key(i.to) == key(who) then n = n + 1 end end
	return n
end
local function invited(w) local out = {} for i, v in ipairs(w.invites) do out[i] = v.to:match("^%S+") end return table.concat(out, " ") end

test("asked first: who asked in Wuber, by whisper or in a chat you read comes before riders only the crew heard, in the line and for the invite", function()
	local w, A, c = crew()
	full(A, true)
	chat(c[BEA], DAN) w:advance(1)
	whisper(c[CAL], EVE) w:advance(1)
	whisper(c[ANA], FAY) w:advance(1)
	chat(c[ANA], GIL) w:advance(1)
	app(w, c[ANA], HAL, "HalRid") w:advance(6)
	eq(waiting(A), "Fay Gil Hal Dan Eve", "those who asked Ana, in the order they came, then the other two in theirs")
	eq(A.NextWaiting().name, FAY, "the next invite")
	eq(A.AheadCount(), 3, "a new booking waits for three")
	local place
	for _, e in ipairs(w.addonLog) do if e.from == ANA and e.target == HAL and e.text:match("^P~1~HalRid~") then place = e.text end end
	ok(place and place:match("^P~1~HalRid~3"), "Hal is told the third place: " .. tostring(place))
	A.opts().maxGroup = 10
	w:player(ANA).group.raid = true
	w:advance(20)
	eq(invited(w), "Fay Gil Hal Dan Eve", "invited in that order")
	T.clean(w)
end)

test("asked first: a rider who asks both ways has one row and counts as asked themselves, whichever came first", function()
	local ways = {
		whisper = function(_, c) whisper(c[ANA], DAN) end,
		words = function(_, c) whisper(c[ANA], DAN, "im in orgrimmar") end,
		chat = function(_, c) chat(c[ANA], DAN) end,
		app = function(w, c) app(w, c[ANA], DAN, "DanRid") end,
	}
	for how, ask in pairs(ways) do
		for _, crewFirst in ipairs({ true, false }) do
			if crewFirst or how ~= "words" then
				local tag = how .. (crewFirst and ", the crew first: " or ", the crew after: ")
				local w, A, c = crew()
				full(A, true)
				chat(c[BEA], EVE) w:advance(1)
				if crewFirst then chat(c[BEA], DAN) w:advance(1) eq(waiting(A), "Eve Dan", tag .. "setup") end
				ask(w, c) w:advance(2)
				if not crewFirst then chat(c[BEA], DAN) w:advance(2) end
				eq(waiting(A), "Dan Eve", tag .. "Dan is first")
				local n = 0
				for _, r in pairs(A.customers) do if r.name == DAN then n = n + 1 end end
				eq(n, 1, tag .. "one row")
				T.clean(w)
			end
		end
	end
end)

test("asked first: a lead you heard yourself counts as asked here when a window of the crew passes them on", function()
	local w, A, c = crew()
	full(A, true)
	whisper(c[ANA], DAN, "how much is it") w:advance(1)
	eq(state(A, DAN), "lead", "setup")
	chat(c[BEA], EVE) w:advance(1)
	chat(c[BEA], DAN) w:advance(1)
	eq(waiting(A), "Dan Eve")
	T.clean(w)
end)

test("asked first: your own second window's riders count as yours", function()
	local w, A, c = crew({ own = true })
	full(A, true)
	whisper(c[CAL], EVE) w:advance(1)
	chat(c[BEA], DAN) w:advance(1)
	whisper(c[ANA], FAY) w:advance(1)
	eq(waiting(A), "Dan Fay Eve", "Bea's window is Ana's own, Cal's is not")
	chat(c[BEA], EVE) w:advance(1)
	eq(waiting(A), "Eve Dan Fay", "and it hears Eve too: her place is the one she came at")
	T.clean(w)
end)

test("asked first: somebody who plays the whole crew: riders their own windows hear come in the order they asked and are invited as if they had asked the driver", function()
	local w, A, c = crew({ own = "all" })
	full(A, true)
	whisper(c[CAL], EVE) w:advance(1)
	whisper(c[ANA], DAN) w:advance(1)
	chat(c[BEA], FAY) w:advance(1)
	whisper(c[CAL], GIL) w:advance(1)
	whisper(c[ANA], HAL) w:advance(1)
	eq(waiting(A), "Eve Dan Fay Gil Hal", "the order they asked in, whichever window heard them")
	for _, row in pairs(A.customers) do eq(row.crewOnly, nil, row.name .. " asked the driver") end
	A.opts().maxGroup = 10
	w:player(ANA).group.raid = true
	w:advance(20)
	eq(invited(w), "Eve Dan Fay Gil Hal", "invited in that order")
	T.clean(w)
	-- one rider who sits in another group and asks every ten seconds: invited as often from every window
	local sent = {}
	for _, me in ipairs({ ANA, CAL, BEA }) do
		local w2, _, c2 = crew({ own = "all" })
		w2:addBot("Bob Friend", { spot = "Orgrimmar", class = "WARRIOR" })
		w2:group({ "Bob Friend", EVE })
		for _ = 1, 20 do
			(me == BEA and chat or whisper)(c2[me], EVE)
			w2:advance(10)
		end
		sent[me] = invites(w2, EVE)
		T.clean(w2)
	end
	ok(sent[ANA] > 2, "setup: more often than the crew's limit, " .. sent[ANA])
	eq(sent[CAL], sent[ANA], "whispers to the second Warlock")
	eq(sent[BEA], sent[ANA], "public chat at the clicker's window")
end)

test("asked first: a driver who does not lead the group: who asks them after the crew named them comes first in the leader's window too", function()
	local w, A, c = crew({ lead = CAL })
	c[CAL].W.Drive.SetOpen(true)
	w:advance(5)
	local C = c[CAL].W.Drive
	ok(C.IsLeader() and not A.IsLeader(), "setup: Cal leads")
	full(C, true) full(A, true)
	chat(c[BEA], EVE) w:advance(1)
	chat(c[BEA], DAN) w:advance(1)
	eq(waiting(C), "Eve Dan", "setup")
	for _ = 1, 3 do whisper(c[ANA], DAN) w:advance(2) end
	eq(waiting(C), "Dan Eve", "Dan asked Ana, whose crew Cal is in")
	local n = 0
	for _, e in ipairs(w.addonLog) do if e.from == ANA and e.text:match("^ASK~1~" .. DAN) then n = n + 1 end end
	eq(n, 1, "Ana's window says so once")
	T.clean(w)
end)

test("asked first: who was invited or is in the group is not passed by one who asks later", function()
	local w, A, c = crew()
	chat(c[BEA], DAN) w:advance(3)
	eq(state(A, DAN), "invited", "setup")
	c[ANA]:fire("CHAT_MSG_SYSTEM", c[ANA].env.ERR_GROUP_FULL or "Your group is already full.")
	eq(state(A, DAN), "queued", "the group was full")
	whisper(c[ANA], FAY) w:advance(1)
	eq(waiting(A), "Dan Fay", "Dan keeps the place")
	w:advance(20)
	eq(invited(w), "Dan Dan Fay", "and is invited again first")
	T.clean(w)

	w, A, c = crew({ joins = true })
	chat(c[BEA], DAN) w:advance(5)
	whisper(c[ANA], FAY) w:advance(5)
	eq(state(A, DAN) .. " " .. state(A, FAY), "joined joined", "setup: both are in the group")
	eq(A.Sorted()[1].name, DAN, "Dan is still the first to summon")
	T.clean(w)
end)

test("asked first: the order is kept over a reload", function()
	local w, A, c = crew()
	full(A, true)
	chat(c[BEA], DAN) w:advance(1)
	whisper(c[ANA], FAY) w:advance(1)
	eq(waiting(A), "Fay Dan", "setup")
	local a = w:reload(c[ANA])
	w:advance(3)
	eq(waiting(a.W.Drive), "Fay Dan")
end)

test("asked first: a rider only the crew heard is invited by itself twice in five minutes, then they are a row for one click", function()
	local w, A, c = crew()
	local busy = "Bob Friend"
	w:addBot(busy, { spot = "Orgrimmar", class = "WARRIOR" })
	w:group({ busy, DAN }) -- Dan sits in another group
	for _ = 1, 20 do chat(c[BEA], DAN) whisper(c[CAL], DAN) w:advance(10) end
	eq(invites(w, DAN), 2, "two invites in 200 seconds")
	eq(state(A, DAN), "lead", "on the list for a click")
	chat(c[BEA], EVE) w:advance(2)
	eq(invites(w, EVE), 1, "somebody else is invited as before")
	w:advance(120)
	chat(c[BEA], DAN) w:advance(3)
	eq(invites(w, DAN), 3, "five minutes later by itself again")
	-- Dan asks Ana: that is no longer the crew's word
	w:advance(60) chat(c[BEA], DAN) w:advance(3)
	local n = invites(w, DAN)
	chat(c[BEA], DAN) w:advance(3)
	eq(invites(w, DAN), n, "setup: the crew's word is used up")
	w:leave(DAN)
	whisper(c[ANA], DAN) w:advance(3)
	eq(invites(w, DAN), n + 1, "asked Ana themselves: invited")
	T.clean(w)
end)

test("asked first: an invite the full group swallowed does not count", function()
	local w, A, c = crew()
	for _ = 1, 3 do
		chat(c[BEA], DAN) w:advance(3)
		eq(state(A, DAN), "invited", "invited")
		c[ANA]:fire("CHAT_MSG_SYSTEM", c[ANA].env.ERR_GROUP_FULL or "Your group is already full.")
		w:advance(17)
	end
	eq(state(A, DAN), "invited", "and again once there is room")
	eq(invites(w, DAN), 4)
	T.clean(w)
end)

test("asked first: nothing is slower while nobody asks directly: twenty a minute from one window, each at once", function()
	local w, A, c = crew()
	eq(A.CREW_ASKS, 20)
	A.opts().maxGroup = 40
	w:player(ANA).group.raid = true
	w:advance(2)
	for i = 1, 20 do
		local n = "Rid" .. string.char(96 + i) .. " Er"
		w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true })
		chat(c[BEA], n) w:advance(2)
		ok(state(A, n) == "invited" or state(A, n) == "joined", n .. ": " .. state(A, n))
	end
	eq(invites(w), 20)
	T.clean(w)
end)
