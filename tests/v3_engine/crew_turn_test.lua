-- tests/v3_engine/crew_turn_test.lua: a rider only the crew heard gets a turn, also when riders who asked the driver keep every seat full.
--   the turn       after DR.CREW_TURN seconds nobody who came later is invited before them (Drive/Queue.lua crewTurn): in the group
--                  within a few minutes at every load, several of them too
--   the others     nobody who asked the driver earlier is passed, none is lost, and no place they are told ever goes up
--   no answer      names the crew passes on and nobody answers to: a turn after two, four and then every six minutes, and two invites each
--   kept           over a /reload and over raid summons; a driver alone and a crew of one's own windows see no change
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "crew turn"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT, PRICE = "Undercity", 50000
local EVE, FAY, GIL, HAL = "Eve Moss", "Fay Reed", "Gil Stone", "Hal West"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana (a Warlock) drives and leads, Bea (a Mage) only clicks, Cal is the crew's second Warlock: two free seats.
-- o.own: both are Ana's own windows; o.alone: Ana has no crew
local function crew(o)
	o = o or {}
	local class = { [ANA] = "WARLOCK", [BEA] = "MAGE", [CAL] = "WARLOCK" }
	local all = o.alone and { ANA } or { ANA, BEA, CAL }
	local w, c = H.NewWorld({}), {}
	for _, me in ipairs(all) do
		local list = {}
		for _, n in ipairs(all) do
			if n ~= me then list[#list + 1] = { name = n, role = class[n] == "WARLOCK" and "lock" or "helper", app = true } end
		end
		c[me] = w:addClient(me, { spot = SPOT, class = class[me], shards = 20, saved = { Wuber = { chars = { [key(me)] = {
			crew = list, captain = me == ANA and "" or ANA, wizard = true, price = PRICE,
			bookOwn = o.own and me == ANA and { [key(BEA)] = true, [key(CAL)] = true } or nil } } } } })
	end
	if not o.alone then w:group(all) end
	w:advance(15)
	for _, me in ipairs(all) do
		local opts = c[me].W.Drive.opts()
		opts.watchPublic, opts.autoInvite, opts.autoPublic, opts.inviteCap, opts.maxGroup = true, true, true, 20, #all + 2
	end
	local A = c[ANA].W.Drive
	A.SetPrice(PRICE) A.SetOpt("autoTrade", false) A.SetOpt("kickAfter", false)
	ok(A.SetOpen(true), "setup: Ana opens")
	w:advance(8)
	return w, A, c
end

local line = 0
local function whisper(client, who)
	line = line + 1
	client:fire("CHAT_MSG_WHISPER", "summon to undercity pls", who, "", "", who, "", 0, 0, "", 0, line, "Player-1-00" .. line)
end
local function bot(w, who, comes) w:addBot(who, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = comes ~= false, money = 900000 }) end
local function state(A, who) local c = A.customers[key(who)] return c and c.state or "gone" end
local function invites(w, who)
	local n = 0
	for _, i in ipairs(w.invites) do if key(i.to) == key(who) then n = n + 1 end end
	return n
end
local function waiting(A)
	local out = {}
	for _, c in ipairs(A.Sorted()) do if c.state == "queued" then out[#out + 1] = c.name:match("^%S+") end end
	return table.concat(out, " ")
end

-- A stream of riders who whisper Ana, one every `gap` seconds; each is in the group for `ride` seconds, then pays and leaves.
-- Two rides are under way and two riders wait when it starts. s.asked: rider -> when; s.came: rider -> after how many seconds in the
-- group; s.order: the riders as they came. s.A and s.client: Ana's window (another one after a /reload)
local function stream(w, A, client, gap, ride)
	local s = { asked = {}, came = {}, order = {}, n = 0, A = A, client = client }
	local left, nextAt = {}, w.time + 2 + math.floor(ride / 2) + gap
	local function ask()
		s.n = s.n + 1
		local who = "Rid" .. string.char(97 + s.n % 26) .. string.char(97 + math.floor(s.n / 26)) .. " Er"
		bot(w, who)
		s.asked[who] = w.time
		whisper(s.client, who)
	end
	function s.watch(who) s.asked[who] = w.time end
	function s.run(secs, each)
		for _ = 1, secs do
			if w.time >= nextAt then nextAt = nextAt + gap ask() end
			if each then each() end
			w:advance(1)
			for who, at in pairs(s.asked) do
				if not s.came[who] and state(s.A, who) == "joined" then
					s.came[who], s.order[#s.order + 1] = w.time - at, who
					left[who] = w.time + ride
				elseif left[who] and w.time >= left[who] then
					left[who] = nil
					s.A.Do("PAID", who, PRICE)
					w:leave(who)
				end
			end
		end
	end
	ask() ask() w:advance(2) s.run(math.floor(ride / 2))
	ask() ask() w:advance(1)
	return s
end
-- nobody who asked Ana is lost, and they came in the order they asked; nobody of the crew's came before one who had asked Ana earlier
local function fair(s)
	local last = 0
	for i, who in ipairs(s.order) do
		if who:find("^Rid") then
			ok(s.asked[who] >= last, who .. " in their order")
			last = s.asked[who]
			for k = 1, i - 1 do ok(s.order[k]:find("^Rid") or s.asked[s.order[k]] <= s.asked[who], s.order[k] .. " came before " .. who .. ", who asked Ana earlier") end
		end
	end
	for who in pairs(s.asked) do ok(s.came[who] or state(s.A, who) == "queued" or state(s.A, who) == "invited", who .. " is not lost: " .. state(s.A, who)) end
end

local LOADS = { 90, 60, 45, 30, 25 }

for _, gap in ipairs(LOADS) do
	test(("crew turn: a rider asks the driver every %d s and no seat is ever free: who only whispered the second Warlock is in the group within minutes"):format(gap), function()
		local w, A, c = crew()
		local s = stream(w, A, c[ANA], gap, 2 * gap)
		bot(w, EVE)
		s.watch(EVE) whisper(c[CAL], EVE)
		s.run(130 + 2 * gap)
		ok(s.came[EVE], ("not in %d s: %s"):format(130 + 2 * gap, state(A, EVE))) -- (two minutes, and the next ride to end)
		eq(invites(w, EVE), 1, "one invite")
		fair(s)
		T.clean(w)
	end)
end

test("crew turn: rides of a minute at every load: never longer than three minutes, and at once where a seat is free", function()
	for _, gap in ipairs(LOADS) do
		local w, A, c = crew()
		local s = stream(w, A, c[ANA], gap, 60)
		bot(w, EVE)
		s.watch(EVE) whisper(c[CAL], EVE)
		s.run(180)
		ok(s.came[EVE], ("a rider every %d s: not in three minutes"):format(gap))
		fair(s)
		T.clean(w)
	end
	local w, A, c = crew()
	bot(w, EVE) whisper(c[CAL], EVE) w:advance(3)
	eq(state(A, EVE), "joined", "nobody else asks: at once")
	T.clean(w)
end)

test("crew turn: four riders only the crew heard, at full load: all in the group within minutes, who has waited longest first", function()
	local w, A, c = crew()
	local s = stream(w, A, c[ANA], 30, 60)
	for _, who in ipairs({ EVE, FAY, GIL, HAL }) do bot(w, who) s.watch(who) whisper(c[CAL], who) s.run(1) end
	s.run(260)
	local came = {}
	for _, who in ipairs(s.order) do if not who:find("^Rid") then came[#came + 1] = who:match("^%S+") end end
	eq(table.concat(came, " "), "Eve Fay Gil Hal")
	fair(s)
	T.clean(w)
end)

test("crew turn: names nobody answers to: a turn after two, four and then every six minutes, two invites each, and the riders who asked the driver keep coming", function()
	local function drive(names)
		local w, A, c = crew()
		local s = stream(w, A, c[ANA], 30, 60)
		local from, n, tries = w.time, 0, {}
		s.run(900, function()
			if names and (w.time - from) % 60 < 20 then
				n = n + 1
				local who = "Nam" .. string.char(97 + n % 26) .. string.char(97 + math.floor(n / 26)) .. " Only"
				bot(w, who, false)
				c[BEA].W.Drive.Send("ASK", who, "", SPOT, PRICE)
			end
		end)
		local turns = 0
		for _, i in ipairs(w.invites) do
			if i.to:find("^Nam") then
				turns, tries[i.to] = turns + 1, (tries[i.to] or 0) + 1
				ok(tries[i.to] <= A.CREW_INVITES, i.to .. ": " .. tries[i.to] .. " invites")
			end
		end
		fair(s)
		T.clean(w)
		return #s.order, turns, n
	end
	local quiet = drive(false)
	local came, turns, n = drive(true)
	ok(n >= 290, "setup: " .. n .. " names")
	ok(turns >= 1 and turns <= 4, turns .. " turns in fifteen minutes")
	ok(came >= quiet * 0.75, ("%d riders came, and %d without the names"):format(came, quiet))
end)

test("crew turn: no place a rider is told goes up when somebody else gets a turn", function()
	local w, A, c = crew()
	local s = stream(w, A, c[ANA], 30, 60)
	bot(w, EVE) s.watch(EVE) whisper(c[CAL], EVE)
	local n = 0
	s.run(200, function()
		-- one with Wuber asks every 40 seconds
		if n < 5 and math.floor(w.time) % 40 == 0 then
			n = n + 1
			local who = "App" .. string.char(96 + n) .. " User"
			bot(w, who) s.watch(who)
			w:inject(who, "R~1~AppRd" .. string.char(96 + n) .. "~" .. SPOT .. "~" .. PRICE .. "~0~0~" .. c[ANA].W.VERSION, "WHISPER", c[ANA])
		end
	end)
	ok(s.came[EVE], "setup: Eve had her turn")
	local told, heard = {}, 0
	for _, e in ipairs(w.addonLog) do
		local id, place = e.text:match("^P~1~(AppRd%a)~(%d+)")
		if e.from == ANA and id then
			heard = heard + 1
			ok(tonumber(place) <= (told[id] or 99), id .. " was told " .. tostring(told[id]) .. ", then " .. place)
			told[id] = tonumber(place)
		end
	end
	ok(heard >= 5, "setup: " .. heard .. " places told")
	T.clean(w)
end)

test("crew turn: the line is the same after a reload and after raid summons, and who waits in it still gets a turn", function()
	local w, A, c = crew()
	local s = stream(w, A, c[ANA], 30, 60)
	bot(w, EVE) s.watch(EVE) whisper(c[CAL], EVE)
	s.run(60)
	local before = waiting(A)
	ok(before:find("^Rid.* Eve$"), "setup: behind those who asked Ana: " .. before)
	s.client = w:reload(c[ANA])
	s.A = s.client.W.Drive
	A = s.A
	eq(waiting(A), before, "after a /reload")
	A.SetMode("raid") w:advance(5)
	eq(waiting(A), before, "during raid summons")
	A.SetMode("sell") w:advance(1)
	if not A.IsOpen() then A.SetOpen(true) end
	s.run(180)
	ok(s.came[EVE], "Eve: " .. state(A, EVE))
	fair(s)
end)

test("crew turn: a driver alone, and one who plays the whole crew, invite in the order the riders asked", function()
	for _, o in ipairs({ { alone = true }, { own = true } }) do
		local w, A, c = crew(o)
		local s = stream(w, A, c[ANA], 30, 60)
		if o.own then bot(w, EVE) s.watch(EVE) whisper(c[CAL], EVE) end
		s.run(300)
		ok(#s.order > 6, "setup: " .. #s.order .. " riders came")
		local last = 0
		for _, who in ipairs(s.order) do ok(s.asked[who] >= last, who .. " in their order") last = s.asked[who] end
		for _, r in pairs(A.customers) do eq(r.crewOnly, nil, r.name) end
		T.clean(w)
	end
end)
