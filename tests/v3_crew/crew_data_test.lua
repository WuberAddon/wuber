-- Version 3, the crew page as data (UI.Driver.Crew, Mod.Data): every state of the page, with the window never opened.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local DOT = " \194\183 "

local function crew(a, used) return C.data(a, C.crewMod(a), { page = C.crewMod(a).page }, used) end

test("v3 crew data: a Warlock alone sees just herself, can add and set up, and has nothing to leave", function()
	local w, a = C.driver()
	local d = crew(a)
	eq(d.title, "Your crew") eq(d.captain, true)
	eq(d.back.label, "Back") eq(d.back.act, "back")
	eq(d.intro, nil, "nothing is left to say: the rows tell who still has to say yes")
	eq(d.membersHead, "In your crew") eq(#d.members, 1)
	eq(d.members[1].title, "Just you") eq(d.members[1].icon, "summon")
	eq(d.members[1].sub, "You need two others in your group to click the portal before you can open.")
	eq(d.members[1].offer, nil) eq(d.members[1].own, nil)
	eq(d.stations, nil) eq(d.othersHead, nil) eq(#d.others, 0) eq(d.ownNote, nil) eq(d.leave, nil)
	eq(d.add.act, "add") eq(d.add.hint, "Name or Name-Realm") eq(d.add.max, 48)
	eq(d.setup.label, "Run the setup again") eq(d.setup.act, "setup")
	ok(not a.W.Driver.ui, "no Drive page was built to answer")
	T.clean(w)
end)

test("v3 crew data: alone, another class clicks the portal; so does a Warlock too low to summon", function()
	local w, a = C.driver({ class = "MAGE" })
	local d = crew(a)
	eq(d.members[1].icon, "click") eq(d.members[1].sub, "Clicks the portal")
	T.clean(w)
	w, a = C.driver({ level = 5, knowsRitual = false })
	d = crew(a)
	eq(d.members[1].icon, "click") eq(d.members[1].tip, "Any other class: clicks the portal.")
	T.clean(w)
end)

test("v3 crew data: a member's line gives the news, red only when it is bad; the role only without news", function()
	local w, a, W, DR = C.driver()
	C.stubCrew(a, {
		{ name = "Ben Oak", role = "helper" },
		{ name = "Fay Moss", role = "lock" },
		{ name = "Gil Reed", role = "lock", shards = 1 },
		{ name = "Hal Birch", role = "lock", shards = 7, captain = true },
		{ name = "Ida Fern", role = "helper", app = false, silent = true, captain = true },
		{ name = "Jon Pike", role = "lock", silent = true, here = false },
		{ name = "Kim Vale", role = "helper", silent = true },
		{ name = "Lou Marsh", role = "helper" },
		{ name = "Moe Hill", role = "helper", app = false, silent = true },
		{ name = "Ned Ford", role = "helper", app = false, silent = true },
		{ name = "Oda Reed", role = "helper", app = false, silent = true },
	})
	DR.CrewOffline = function(k) return k == "lou marsh" end
	-- three taken without Wuber whose Wuber was heard since: waiting for their Yes, said no, not asked yet
	for _, k in ipairs({ "moe hill", "ned ford", "oda reed" }) do DR.apps[k] = { name = k } end
	DR.offers["moe hill"] = { state = "waiting" }
	DR.offers["ned ford"] = { state = "no" }
	local d = crew(a)
	local want = {
		{ "Ben Oak", "Clicks the portal", nil, "click" },
		{ "Fay Moss", "Summons and clicks", nil, "summon" },
		{ "Gil Reed", "1 shard", nil, "summon" },
		{ "Hal Birch", "driver" .. DOT .. "7 shards", nil, "summon" },
		{ "Ida Fern", "driver" .. DOT .. "clicks by hand", nil, "click" },
		{ "Jon Pike", "not heard lately" .. DOT .. "not in your group", "bad", "summon" },
		{ "Kim Vale", "not heard lately", "bad", "click" },
		{ "Lou Marsh", "offline", "bad", "click" },
		{ "Moe Hill", "Waiting", nil, "click" },
		{ "Ned Ford", "Said no", "bad", "click" },
		{ "Oda Reed", "Clicks the portal", nil, "click" },
	}
	eq(#d.members, #want, "one card each, never me")
	for i, r in ipairs(want) do
		local it = d.members[i]
		eq(it.title, r[1]) eq(it.sub, r[2], r[1]) eq(it.subTone, r[3], r[1] .. "'s colour") eq(it.icon, r[4], r[1])
		eq(it.offer.label, "Remove") eq(it.offer.act, "remove") eq(it.offer.arg.key, C.key(r[1]))
	end
	T.clean(w)
end)

-- (3.0.0) one on a trial account has Wuber: it hears, and can send nothing. This window can't tell them from somebody without it.
test("v3 crew data: a clicker taken with Add anyway clicks by hand: never red for it, and no text says that they have no Wuber", function()
	local w, a, W, DR = C.driver()
	C.stubCrew(a, {
		{ name = "Ida Fern", role = "helper", app = false, silent = true },
		{ name = "Jon Pike", role = "helper", app = false, silent = true, here = false },
		{ name = "Kim Vale", role = "helper", app = false, silent = true },
		{ name = "Lou Marsh", role = "lock", app = false, silent = true },
		{ name = "Moe Hill", role = "helper", app = false, silent = true },
		{ name = "Ned Ford", role = "helper" },
	})
	DR.CrewOffline = function(k) return k == "kim vale" end
	DR.apps["moe hill"] = { name = "moe hill" } -- (heard since: theirs does talk)
	local BY_HAND = "Their Wuber can't talk to yours, or they don't have it. They still count as a clicker: they click the portal themselves."
	local want = {
		{ "clicks by hand", nil, BY_HAND },
		{ "clicks by hand" .. DOT .. "not in your group", "bad", BY_HAND },
		{ "clicks by hand" .. DOT .. "offline", "bad", BY_HAND },
		{ "no Wuber", "bad", "A Warlock: summons and clicks the portal." }, -- (it decides that they are asked in chat)
		{ "Clicks the portal", nil, "Any other class: clicks the portal." },
		{ "Clicks the portal", nil, "Any other class: clicks the portal." },
	}
	for _ = 1, 2 do -- (the rows are used again: the words of one draw don't stay for the next)
		local d = crew(a)
		for i, r in ipairs(want) do
			local it = d.members[i]
			eq(it.sub, r[1], it.title) eq(it.subTone, r[2], it.title .. "'s colour") eq(it.tip, r[3], it.title .. "'s tooltip")
		end
	end
	T.clean(w)
end)

test("v3 crew data: a member sees the captain's name, no buttons on the cards, and one way out with a second click", function()
	local w, a, W = C.driver({ captain = T.BEA, crew = { { T.BEA, "lock" }, { T.CAL } }, group = { T.BEA, T.CAL } })
	W.SetAdvanced(true)
	local d = crew(a)
	eq(d.captain, false)
	eq(d.intro, "You're in Bea Jones's crew: you get the call to click the portal, and their invites are accepted for you.")
	eq(C.titles(d.members), "Bea Jones, Cal Brown")
	for _, it in ipairs(d.members) do eq(it.offer, nil, it.title .. " can't be removed by a member") end
	ok(d.members[1].sub:find("^driver"), "the captain is marked: " .. d.members[1].sub)
	eq(d.others, nil) eq(d.othersHead, nil) eq(d.add, nil) eq(d.split, nil) eq(d.setup, nil)
	eq(d.leave.label, "Leave this crew") eq(d.leave.sure, "Click again to leave") eq(d.leave.act, "leave")
	T.clean(w)
end)

test("v3 crew data: stations show with two or more places: ready, a friend needed, away, off; only the captain has switches", function()
	local w, a, W, DR = C.driver()
	local list = {
		{ place = "Orgrimmar", open = true, ready = true, summoners = { "bea jones" }, helpers = { "x", "y" } },
		{ place = "Undercity", open = true, ready = false, summoners = { "ann lock", "cal brown" }, helpers = { "z" } },
		{ place = "Ratchet", open = false, away = true, summoners = {}, helpers = {} },
		{ place = "Everlook", open = false, off = true, ready = true, summoners = { "dan rider" }, helpers = {} },
		{ place = "Gadgetzan", open = false, summoners = { "eve moss" }, helpers = {} },
	}
	DR.Stations = function() return list end
	local st = crew(a).stations
	eq(st.head, "Stations") eq(st.note, "one price for all")
	local want = {
		{ "Orgrimmar", "Bea Jones + 2 clickers" .. DOT .. "ready", "good", nil, true },
		{ "Undercity", "Ann Lock, Cal Brown + 1 clicker" .. DOT .. "riders bring a clicker", "muted", nil, true },
		{ "Ratchet", "no summoner" .. DOT .. "away", "off", "muted", true },
		{ "Everlook", "Dan Rider" .. DOT .. "off", "off", "muted", false },
		{ "Gadgetzan", "Eve Moss" .. DOT .. "off", "off", "muted", false },
	}
	eq(#st.list, #want)
	for i, r in ipairs(want) do
		local it = st.list[i]
		eq(it.id, r[1]) eq(it.title, r[1]) eq(it.sub, r[2]) eq(it.dot, r[3], r[1]) eq(it.tone, r[4], r[1])
		eq(it.switch.on, r[5], r[1] .. "'s switch") eq(it.switch.arg.on, not r[5], "a click asks for the other way")
		eq(it.switch.arg.place, r[1])
	end
	eq(st.list[1].tip, "A summoner and two more to click the portal are there.")
	eq(st.list[2].tip, "Fewer than three there: riders are asked to bring a friend to click the portal.")
	DR.IsCaptain = function() return false end
	for _, it in ipairs(crew(a).stations.list) do eq(it.switch, nil, "a member has no switch for " .. it.title) end
	list = { list[1] }
	eq(crew(a).stations, nil, "one place: no card")
	T.clean(w)
end)

test("v3 crew data: people in the group and names added by hand, with the button their answer needs", function()
	local names = { "Ben Oak", "Cal Brown", "Dan Pike", "Eve Moss" }
	local w, a, W, DR = C.driver({ group = names, classes = { ["Cal Brown"] = "WARLOCK" } })
	DR.offers["cal brown"] = { state = "waiting" }
	DR.offers["dan pike"] = { state = "no" }
	DR.offers["eve moss"] = { name = "Eve Moss", at = 0, state = "noapp" }
	local Mod = C.crewMod(a)
	Mod.Acts.open()
	Mod.page.extra = { { name = "Ben Oak", key = "ben oak" }, { name = "Gus Reed", key = "gus reed" } }
	local d = crew(a)
	eq(d.othersHead, "In your group")
	local want = {
		-- (3.0.0: who stands here is taken with one click, whatever they answered)
		{ "Ben Oak", "Clicks the portal", nil, "Add", "take" },
		{ "Cal Brown", "Waiting", nil, "Add", "take" },
		{ "Dan Pike", "Said no", "bad", "Add", "take" },
		{ "Eve Moss", "No Wuber?", "bad", "Add", "take" },
		{ "Gus Reed", "Clicks the portal", nil, "Add", "ask" },
	}
	eq(#d.others, #want, "a name added by hand who is in the group stands there once: " .. C.titles(d.others))
	for _, r in ipairs(want) do
		local it = C.find(d.others, C.key(r[1]))
		eq(it.title, r[1]) eq(it.sub, r[2]) eq(it.subTone, r[3], r[1]) eq(it.offer.label, r[4]) eq(it.offer.act, r[5])
		eq(it.offer.arg.name, r[1])
	end
	eq(C.find(d.others, "cal brown").icon, "summon")
	C.click(C.crewMod(a), C.find(d.others, "eve moss").offer)
	eq(DR.CrewEntry("eve moss").role, "helper") -- (a Mage clicks)
	-- a name added by hand who joined the crew leaves this list
	DR.SetCrewMember("Gus Reed", "helper", true)
	d = crew(a)
	eq(C.find(d.others, "gus reed"), nil) ok(C.find(d.members, "gus reed"), "and stands in the crew")
	T.clean(w)
end)

test("v3 crew data: Fair split only for a captain with Advanced on; the casters' part only by clicks", function()
	local w, a, W, DR = C.driver()
	W.SetAdvanced(false)
	eq(crew(a).split, nil, "Simple: no Fair split")
	W.SetAdvanced(true)
	local s = crew(a).split
	eq(s.head, "Fair split") eq(s.rule.title, "How the shift's gold is split") eq(s.rule.value, "clicks") eq(s.rule.act, "splitRule")
	eq(s.rule.choices[1].label, "By clicks") eq(s.rule.choices[2].label, "Equal")
	eq(s.caster.title, "Warlocks' part") eq(s.caster.value, 40) eq(s.caster.label, "40%") eq(s.caster.act, "casterPart")
	DR.SetOpt("cutCaster", 65)
	eq(crew(a).split.caster.label, "65%")
	DR.SetOpt("cutRule", "equal")
	s = crew(a).split
	eq(s.rule.value, "equal") eq(s.caster, nil)
	T.clean(w)
end)

test("v3 crew data: the my window switch: with Wuber only, as saved, also while notes are not shared", function()
	local w, a, W, DR = C.driver({ crew = { { T.BEA, "lock" }, { T.CAL, "helper", false } }, group = { T.BEA, T.CAL } })
	local d = crew(a)
	local own = C.find(d.members, "bea jones").own
	eq(own.label, "This is my own character") eq(own.on, false) eq(own.arg.on, true)
	eq(C.find(d.members, "cal brown").own, nil, "nobody without Wuber")
	ok(d.ownNote and d.ownNote:find("^Share customer notes"), "the note under the cards")
	DR.SetBookOwn("bea jones", true)
	own = C.find(crew(a).members, "bea jones").own
	eq(own.on, true) eq(own.arg.on, false)
	DR.SetOpt("shareNotes", false)
	d = crew(a)
	-- (2.9.6) the mark also says whose settings this window follows: the switch stays, only the words about the notes go
	own = C.find(d.members, "bea jones").own
	eq(own and own.on, true) eq(d.ownNote, nil)
	T.clean(w)
end)

test("v3 crew data: Streaming hide names: no word on the page has a real name", function()
	local w, a, W, DR = C.driver({ captain = T.BEA, crew = { { T.BEA, "lock" }, { T.CAL } }, group = { T.BEA, T.CAL } })
	W.db.streamHide = true
	local function words(v, at)
		for k, x in pairs(v) do
			if type(x) == "table" and k ~= "arg" then words(x, at .. "." .. tostring(k))
			elseif type(x) == "string" and k ~= "id" and k ~= "key" and k ~= "name" then
				ok(not (x:find("Bea") or x:find("Cal ")), at .. "." .. k .. " says " .. x)
			end
		end
	end
	words(crew(a), "data")
	DR.LeaveCrew()
	words(crew(a), "data")
	eq(crew(a).members[1].title, "Just you", "alone she is still herself, not a numbered driver")
	T.clean(w)
end)

test("v3 crew data: a used table keeps each person's own table by id and drops what no longer applies", function()
	local w, a, W, DR = C.driver({ crew = { { T.BEA, "lock" }, { T.CAL } }, group = { T.BEA, T.CAL, "Dan Pike" } })
	local Mod = C.crewMod(a)
	local out = Mod.Data({})
	local cal = C.find(out.members, "cal brown")
	DR.DropCrewMember("bea jones")
	eq(Mod.Data({}, out), out, "the same table is answered")
	eq(out.members[1], cal, "Cal moved up and kept his table")
	eq(#out.members, 1) ok(C.find(out.others, "bea jones"), "Bea is someone to add again")
	crew(a, out)
	W.Char().captain = T.BEA
	crew(a, out)
	eq(out.add, nil) eq(out.others, nil) ok(out.leave, "the same table as a member")
	T.clean(w)
end)

test("v3 crew data: the portal has a dot for each clicker in the group who is online, and the words count the same", function()
	local w, a, W, DR = C.driver({ crew = { { T.BEA, "lock" }, { T.CAL, "helper" }, { "Hal Birch", "helper" } }, group = { T.BEA, T.CAL, "Hal Birch" } })
	local Mod = C.crewMod(a)
	local d = C.data(a, Mod, {})
	eq(d.state, "Crew ready")
	eq(d.portal.dots .. "/" .. d.portal.of .. "/" .. d.portal.open, "2/2/1", "never more dots than are needed")
	local here = 2
	DR.CrewHere = function() return here end
	d = C.data(a, Mod, {})
	eq(d.state .. " " .. d.portal.dots, "1 clicker to go 1")
	ok(d.portal.open < 1)
	here = 1
	eq(C.data(a, Mod, {}).state, "2 clickers to go")
	here = 0 -- (while she is being summoned herself)
	d = C.data(a, Mod, {})
	eq(d.state .. " " .. d.portal.dots, "2 clickers to go 0")
	DR.Mode = function() return "raid" end
	eq(C.data(a, Mod, {}).state, nil, "in a raid the raid clicks")
	T.clean(w)
end)
