-- Version 3, the crew setup as data (UI.Driver.Wizard, Mod.Data): the one page and "Who summons?" in every state, with the window never opened.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local DOT = " \194\183 "

local function wiz(a, used) return C.data(a, C.wizardMod(a), { page = C.wizardMod(a).page }, used) end
-- the setup opened (arg 3: at "Who summons?"), then what a test wants remembered
local function open(a, arg, page)
	local Mod = C.wizardMod(a)
	Mod.Acts.open(arg)
	for k, v in pairs(page or {}) do Mod.page[k] = v end
	return Mod
end

-- the names on the page and what stands under each, with its button: "Bea Jones: Joined; Cal Brown: Waiting"
local function rows(d)
	local out = {}
	for i, it in ipairs(d.people) do out[i] = it.title .. ": " .. it.sub .. (it.offer and " [" .. it.offer.label .. "]" or "") end
	return T.list(out, "; ")
end

test("v3 crew setup data: nobody there: what is missing, and the one button invites them", function()
	local w, a, W = C.driver()
	W.SetAdvanced(false)
	local d = wiz(a)
	eq(d.title, nil, "a page with no way back has no title") eq(d.step, 1)
	eq(d.head, "You need 2 clickers") eq(d.text, "Invite friends or your own characters to your group.")
	eq(#d.people, 0) eq(d.main.label, "Invite a friend") eq(d.main.act, "invite") eq(d.main.off, nil)
	eq(d.second, nil, "one button") eq(d.back, nil, "Simple: this page is the Drive tab, there is nothing to go back to")
	eq(d.portal.of, 2) eq(d.portal.dots, 0)
	W.SetAdvanced(true)
	eq(wiz(a).back.act, "back", "Advanced: the console is behind it") eq(wiz(a).title, "Your crew")
	ok(not a.W.Driver.ui, "no Drive page was built to answer")
	T.clean(w)
end)

test("v3 crew setup data: two there: Start carries exactly the two who are drawn", function()
	local w, a = C.driver({ group = { T.BEA, T.CAL } })
	local d = wiz(a)
	eq(d.head, "You're ready to drive!") eq(d.text, "1g to Orgrimmar\nWuber invites and whispers riders for you.", "the price stands there before the first Start")
	eq(rows(d), "Bea Jones: Clicks the portal; Cal Brown: Clicks the portal", "no button beside whom Start takes along")
	eq(d.main.label, "Start") eq(d.main.act, "start") eq(T.list(d.main.arg, ","), "bea jones,cal brown") eq(d.second, nil)
	eq(d.portal.dots, 2)
	ok(d.main.tip:find("they click the portal and never pay", 1, true), "it says what they become")
	T.clean(w)
end)

test("v3 crew setup data: one there: one is missing, and it is counted", function()
	local w, a = C.driver({ group = { T.BEA } })
	local d = wiz(a)
	eq(d.head, "You need 1 clicker") eq(d.main.label, "Invite a friend") eq(d.main.act, "invite") eq(d.portal.dots, 1)
	T.clean(w)
end)

test("v3 crew setup data: short words under each name; Add only for who is not taken along: a rider, one who said no", function()
	local w, a, W, DR = C.driver({ group = { "Ben Oak", "Cal Brown", "Dan Pike", "Eve Moss", "Fay Reed", "Gus Pike" }, classes = { ["Ben Oak"] = "WARLOCK" },
		crew = { { "Hal Birch", "lock" }, { "Ida Fern", "helper", false } } })
	-- (seven are no party: there the button takes along only who was in this crew before)
	for _, k in ipairs({ "ben oak", "cal brown", "eve moss", "gus pike" }) do DR.WasCrew(k, "mine") end
	DR.offers["eve moss"] = { state = "noapp" }
	DR.offers["fay reed"] = { state = "no" }
	DR.offers["gus pike"] = { state = "waiting" }
	DR.IsRider = function(k) return k == "dan pike" and "maybe" or nil end
	local real = DR.HelpersHere
	DR.HelpersHere = function() -- stub: Dan is a rider here
		local out = {}
		for _, p in ipairs(real()) do if p.key ~= "dan pike" then out[#out + 1] = p end end
		return out
	end
	local d = wiz(a)
	eq(rows(d), "Hal Birch: Joined; Ida Fern: Joined; Ben Oak: Summons and clicks; Cal Brown: Clicks the portal; Dan Pike: Rider? [Add];"
		.. " Eve Moss: No Wuber?; Fay Reed: Said no [Add]; Gus Pike: Waiting")
	eq(T.list(d.main.arg, ","), "ben oak,cal brown,eve moss,gus pike", "and Start takes exactly those without a button")
	eq(d.people[5].offer.act, "take") eq(d.people[5].offer.arg.key, "dan pike") eq(d.people[7].offer.act, "take")
	T.clean(w)
end)

test("v3 crew setup data: more than four who could come: Start takes nobody along, so each has Add", function()
	local w, a = C.driver({ group = { "Ben Oak", "Cal Brown", "Dan Pike", "Eve Moss", "Fay Reed" } })
	local d = wiz(a)
	eq(#d.keys, 0) eq(d.main.act, "raid", "a raid: its own summons") eq(#d.people, 5)
	for _, it in ipairs(d.people) do eq(it.offer and it.offer.label, "Add", it.title) end
	T.clean(w)
end)

test("v3 crew setup data: another class needs a Warlock; a Warlock too low for the spell can click", function()
	local w, a = C.driver({ class = "MAGE", group = { T.BEA, T.CAL } })
	local d = wiz(a)
	eq(d.head, "You need a Warlock") eq(d.text, "Invite a Warlock to your group.") eq(d.main.label, "Invite a friend")
	eq(d.main.act, "invite") eq(d.main.off, nil) eq(d.portal.dots, 0, "no light without one")
	T.clean(w)
	w, a = C.driver({ class = "MAGE", group = { T.BEA, T.CAL }, classes = { [T.BEA] = "WARLOCK" } })
	eq(wiz(a).main.label, "Start", "one of them is a Warlock")
	T.clean(w)
	w, a = C.driver({ knowsRitual = false, group = { T.BEA, T.CAL } })
	d = wiz(a)
	eq(d.head, "No summoning spell on this Warlock") eq(d.main.label, "Invite a friend") eq(d.main.act, "invite")
	T.clean(w)
end)

test("v3 crew setup data: \"Who summons?\" opens only where this window chooses", function()
	local w, a, _, DR = C.driver()
	open(a, 3)
	eq(wiz(a).step, 1, "the switch is off")
	DR.SetOpt("chooseCaster", true)
	open(a, 3)
	eq(wiz(a).step, 3, "on")
	T.clean(w)
end)

test("v3 wizard data: who summons, alone: she is the main caster, nothing to order", function()
	local w, a, W, DR = C.driver({ shards = 3 })
	DR.SetOpt("chooseCaster", true)
	open(a, 3)
	local d = wiz(a)
	eq(d.head, "Who summons?")
	eq(d.title, "Your crew", "the heading does not say the same words again")
	eq(#d.summoners, 1)
	local me = d.summoners[1]
	eq(me.title, "You (Anita Lift)") eq(me.sub, "summons first" .. DOT .. "3 shards") eq(me.subTone, "good") eq(me.num, 1) eq(me.icon, nil)
	eq(me.switch.label, "Summons") eq(me.switch.on, true) eq(me.switch.arg.on, false) eq(me.up, nil) eq(me.down, nil)
	eq(d.warn, nil) eq(d.anyone, nil)
	eq(d.main.label, "Done") eq(d.main.act, "done") eq(d.main.tip, "Finish the setup and go back to your console. Press Open there to take riders.")
	T.clean(w)
end)

test("v3 wizard data: who summons, with a crew: the order in words, the arrows, no Wuber, not heard, not ticked", function()
	local w, a, W, DR = C.driver({ shards = 2 })
	DR.SetOpt("chooseCaster", true)
	C.stubCrew(a, { { name = "Bea Jones", role = "lock", shards = 1 }, { name = "Cal Brown", role = "lock", app = false, shards = 4 },
		{ name = "Dan Pike", role = "lock", silent = true }, { name = "Zoe Hart", role = "lock" }, { name = "Amy Lark", role = "lock", silent = true }, { name = "Eve Moss" } })
	DR.Summoners = function() return { "bea jones", a.W.myKey, "cal brown", "dan pike" } end
	W.Char().caster = ""
	open(a, 3)
	local d = wiz(a)
	local want = {
		{ "Bea Jones", "summons first" .. DOT .. "1 shard", 1, false, true },
		{ "You (Anita Lift)", "summons second" .. DOT .. "2 shards", 2, true, true },
		{ "Cal Brown", "summons third" .. DOT .. "no Wuber", 3, true, true },
		{ "Dan Pike", "summons 4th" .. DOT .. "not heard lately", 4, true, false },
		{ "Amy Lark", "not heard lately", nil, false, false },
		{ "Zoe Hart", "Tick to summon", nil, false, false },
	}
	eq(#d.summoners, #want, C.titles(d.summoners))
	for i, r in ipairs(want) do
		local it = d.summoners[i]
		eq(it.title, r[1]) eq(it.sub, r[2]) eq(it.num, r[3], r[1]) eq(it.switch.on, r[3] ~= nil, r[1]) eq(it.icon, not r[3] and "summon" or nil)
		eq(it.up ~= nil, r[4], r[1] .. " up") eq(it.down ~= nil, r[5], r[1] .. " down")
	end
	eq(d.summoners[2].up.label, "Earlier") eq(d.summoners[2].up.arg.by, -1) eq(d.summoners[2].up.arg.past, "bea jones")
	eq(d.summoners[2].down.label, "Later") eq(d.summoners[2].down.arg.past, "cal brown")
	ok(d.summoners[3].tip:find("^Your Wuber can't hear theirs: when it's their turn, your big button asks them")) ok(d.summoners[1].tip:find("^A Warlock with Wuber"))
	eq(d.anyone.label, "Whoever clicks first") eq(d.anyone.on, false) eq(d.anyone.arg.on, true)
	W.Char().caster = "-"
	eq(wiz(a).anyone.on, true) eq(wiz(a).anyone.arg.on, false)
	T.clean(w)
end)

test("v3 wizard data: who summons, another class: no Warlock in the crew, then one who is not ticked", function()
	local w, a, _, DR = C.driver({ class = "MAGE" })
	DR.SetOpt("chooseCaster", true)
	open(a, 3)
	local d = wiz(a)
	eq(#d.summoners, 0)
	eq(d.warn, "No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here.")
	eq(d.main.tip, "Finish the setup. Nobody is ticked to summon yet: your console will ask you to choose.")
	C.stubCrew(a, { { name = "Bea Jones", role = "lock" } })
	d = wiz(a)
	eq(#d.summoners, 1) eq(d.warn, "Tick at least one Warlock.")
	T.clean(w)
end)

test("v3 wizard data: who summons follows the crew while it is open: a Yes comes in, one who leaves goes, own ticks stay", function()
	local w, a, W, DR = C.driver()
	DR.SetOpt("chooseCaster", true)
	local locks, now = {}, {}
	C.stubCrew(a, locks)
	DR.Summoners = function() return now end
	local function order(d)
		local out = {}
		for _, it in ipairs(d.summoners) do if it.num then out[it.num] = it.id end end
		return T.list(out, ",")
	end
	-- nothing saved: me, then every Warlock of the crew as they join
	open(a, 3)
	eq(order(wiz(a)), W.myKey)
	locks[1] = { name = "Bea Jones", role = "lock" }
	eq(order(wiz(a)), W.myKey .. ",bea jones")
	-- a saved order: the engine adds and removes, an own tick it does not know stays
	now = { W.myKey }
	local Mod = open(a, 3)
	eq(order(wiz(a)), W.myKey, "a saved order is not added to")
	Mod.page.order = { "bea jones", W.myKey }
	eq(order(wiz(a)), "bea jones," .. W.myKey, "the driver's own")
	locks[2] = { name = "Cal Brown", role = "lock" }
	now = { W.myKey, "cal brown" }
	eq(order(wiz(a)), "bea jones," .. W.myKey .. ",cal brown", "a Yes is ticked at the end")
	now = {}
	eq(order(wiz(a)), "bea jones", "taken out by the engine; the own tick stays")
	table.remove(locks, 1)
	eq(order(wiz(a)), "", "no longer in the crew")
	T.clean(w)
end)

test("v3 wizard data: Streaming hide names: no word of any step has a real name", function()
	local w, a, W, DR = C.driver({ crew = { { T.BEA, "lock" } }, group = { T.BEA, T.CAL } })
	W.db.streamHide = true
	DR.offers["cal brown"] = { state = "noapp" }
	local function words(v, at)
		for k, x in pairs(v) do
			if type(x) == "table" and k ~= "arg" then words(x, at .. "." .. tostring(k))
			elseif type(x) == "string" and k ~= "id" and k ~= "name" then -- (name: whom a row is about, never drawn)
				ok(not (x:find("Bea") or x:find("Cal ")), at .. "." .. k .. " says " .. x)
			end
		end
	end
	open(a)
	words(wiz(a), "the setup")
	DR.SetOpt("chooseCaster", true)
	open(a, 3)
	words(wiz(a), "who summons")
	T.clean(w)
end)
