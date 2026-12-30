-- tests/v3_slots_console/data_test.lua: what the row over the big button, the scroll warnings and the raid page say, as plain data (Mod.Data
-- of UI.Driver.State, UI.Driver.Console and UI.Driver.Raid), without a page. Each waits until its module has a Mod.Data and is a plain test
-- from then on. The views and their names are said at the head of each module.
-- Loaded by tests/run.lua.
local T = ...
local eq, ok = T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local STATE, CONSOLE, RAID = "UI.Driver.State", "UI.Driver.Console", "UI.Driver.Raid"
local S = X.scene
local DAN, EVE = S.rider("Dan Miller", "joined"), S.rider("Eve Moss", "waiting", { tries = 1 })

-- the view of each state, one after the other, in one window
local function each(states, mod, arg, fn)
	local s = X.drawn({})
	for _, st in ipairs(states) do
		s.g.data = st[2]
		S.data(s.g)
		fn(st, X.data(s.d, mod, arg), s)
	end
	s:done()
end
-- an offer as one word: "-" none, "off" there but refused (and it must say why), else its act
local function word(o)
	if o == nil then return "-" end
	if o.off then
		ok(type(o.off) == "string" and o.off ~= "", tostring(o.label) .. ": a button that is off says why")
		return "off"
	end
	ok(type(o.act) == "string", tostring(o.label) .. ": an offer names its act")
	return o.act
end

-- the row of buttons: go, close, pause, advert, pick (Warlocks), skip, gift
local ROWS = {
	{ "closed", { closed = true }, "open - off off - - -" },
	{ "closed, the crew is not here", { closed = true, short = true }, "off - off off - - -" },
	{ "open", {}, "- close pause advert - - -" },
	{ "open, the advert waits", { advert = "wait" }, "- close pause off - - -" },
	{ "open, a clicker left", { auto = "crew", advert = "crew" }, "- close pause off - - -" },
	{ "paused", { paused = true }, "- close resume advert - - -" },
	{ "a rider is next", { next = DAN }, "- close pause advert - skip -" },
	{ "the summon is out", { next = EVE }, "- close pause advert - - gift" },
	{ "one of my crew is next", { next = S.rider("Nia Walker", "waiting", { crewRide = true, tries = 1 }) }, "- close pause advert - skip -" },
	{ "a clicker's window", { helper = true }, "- - - - - - -" },
	{ "raid, stopped", { raid = {} }, "open - off - warlocks - -" },
	{ "raid, stopped, no lead", { raid = { lead = false } }, "off - off - warlocks - -" },
	{ "raid, running", { raid = { run = true } }, "- close pause - warlocks - -" },
	{ "raid, paused", { raid = { run = true, paused = true } }, "- close resume - warlocks - -" },
}

X.view(STATE, "slots-console data: which buttons the row has in every state, and that each one that is off says why", function()
	each(ROWS, STATE, { view = "row" }, function(st, d)
		local got = {}
		for i, k in ipairs({ "go", "close", "pause", "advert", "pick", "skip", "gift" }) do got[i] = word(d and d[k]) end
		eq(table.concat(got, " "), st[3], st[1])
	end)
end)

X.view(STATE, "slots-console data: Skip and Gift ride carry the rider they are about", function()
	each({ { "skip", { next = DAN }, "skip", DAN }, { "gift", { next = EVE }, "gift", EVE } }, STATE, { view = "row" }, function(st, d)
		local o = d[st[3]]
		eq(type(o.arg) == "table" and o.arg.key or o.arg, st[4].key, st[1] .. ": who")
		-- (a tooltip is asked for when it opens: a function that answers lines of { words, colour })
		local tip = {}
		for i, line in ipairs(o.tip()) do tip[i] = line[1] end
		ok(table.concat(tip, "\n"):find(st[4].name:match("^%S+"), 1, true), st[1] .. ": the tooltip names them")
	end)
end)

X.view(STATE, "slots-console data: the state's word, and in a fight the word of the fight", function()
	each({
		{ "closed", { closed = true }, "Closed" }, { "open", {}, "Open" }, { "paused", { paused = true }, "Paused" }, { "away", { auto = "away" }, "Paused" },
		{ "last ride", { last = 2 }, "Last ride: 2 riders to go" }, { "helper", { helper = true }, "Mia Runner's crew" },
		{ "raid stopped", { raid = {} }, "Stopped" }, { "raid running", { raid = { run = true } }, "Running" },
	}, STATE, { view = "state" }, function(st, d) eq(d.word, st[3], st[1]) end)
end)

X.view(STATE, "slots-console data: the fare and the day's take, each once", function()
	each({
		{ "1g", { price = 10000 }, "1g to Undercity" }, { "two places", { price = 15000, places = 2 }, "1g 50s to 2 places" },
	}, STATE, { view = "fare" }, function(st, d) eq(X.P.plain(d.text), st[3], st[1]) end)
end)

X.view(CONSOLE, "slots-console data: a scroll warning for each Mage, and one Kick & Block that names who it takes out", function()
	local warn = S.warning
	each({
		{ "none", {}, "", nil },
		{ "one casts", { warn = { warn("casting", "Cora Frost") } }, "casting cora frost", "cora frost" },
		{ "two cast", { warn = { warn("casting", "Cora Frost"), warn("casting", "Dora Vale") } }, "casting cora frost, casting dora vale", "cora frost" },
		{ "no kick for the others", { warn = { warn("hopped", "Cora Frost"), warn("autokick", "Dora Vale"), warn("early", "Edda Snow") } },
			"hopped cora frost, autokick dora vale, early edda snow", nil },
	}, CONSOLE, { view = "scroll" }, function(st, d)
		local got = {}
		for i, it in ipairs(d and d.list or {}) do
			got[i] = it.kind .. " " .. it.key
			for _, k in ipairs({ "block", "unblock", "dismiss", "ask" }) do
				local o = it[k]
				if o then eq(type(o.arg) == "table" and o.arg.key or o.arg, it.key, st[1] .. ": " .. k .. " is about the player of its own warning") end
			end
		end
		eq(table.concat(got, ", "), st[3], st[1])
		local kick = d and d.kick
		eq(kick and kick.key, st[4], st[1] .. ": the kick")
		if kick then ok(kick.who:find(kick.name:match("^%S+"), 1, true), st[1] .. ": the words beside its button name them: " .. kick.who) end
	end)
end)

X.view(CONSOLE, "slots-console data: the big button's place has words of its own whenever no button lies there", function()
	each({
		{ "open", {}, "Open · waiting for riders" }, { "closed", { closed = true }, "Closed" },
		{ "a rider", { next = DAN, plan = { title = "Summon %s", who = { "Dan" }, sub = "", color = "go" } }, "Summon Dan" },
	}, CONSOLE, { view = "place" }, function(st, d) eq(d.title, st[3], st[1]) end)
	local s = X.drawn({})
	S.fight(s.g)
	eq(X.data(s.d, CONSOLE, { view = "place" }).title, "Paused during combat", "in a fight")
	s:done()
end)

X.view(RAID, "slots-raid data: the raiders who asked, who is not here, and + only while the summons run", function()
	local queue, away = { S.raider("Ray Ash"), S.raider("Dru Moss") }, { S.raider("Bo Green", { zone = "Orgrimmar" }) }
	each({
		{ "stopped", { raid = { queue = queue, away = away } }, "off" }, { "running", { raid = { run = true, queue = queue, away = away } }, "queue" },
	}, RAID, { view = "raid" }, function(st, d)
		eq(d.count, 2, st[1] .. ": how many asked")
		eq(#d.away, 1, st[1] .. ": who is not here")
		eq(word(d.away[1].add), st[3], st[1] .. ": the +")
	end)
end)

for _, m in ipairs({ { STATE, { "row", "state", "fare" } }, { CONSOLE, { "scroll", "place" } }, { RAID, { "raid" } } }) do
	X.view(m[1], "slots-console data: asking " .. m[1] .. " changes nothing, makes nothing after the first time, and fills the table it is given", function()
		local s = X.drawn({ next = DAN, warn = { S.warning("casting", "Cora Frost") }, raid = m[1] == RAID and { run = true } or nil })
		local make, made = s.env.CreateFrame, 0
		s.env.CreateFrame = function(...) made = made + 1 return make(...) end
		for _, view in ipairs(m[2]) do
			local before = s:state()
			local out = {}
			local M = s.d.W.Mod(m[1])
			if not M.Data then X.data(s.d, m[1], { view = view }) end
			local first = M.Data({ view = view }, out)
			eq(first, out, view .. ": the table it was given")
			eq(M.Data({ view = view }, out), out, view .. ": again")
			eq(s:state(), before, view .. ": nothing happened")
		end
		eq(made, 0, "no frame was made")
		s.env.CreateFrame = make
		s:done()
	end)
end
