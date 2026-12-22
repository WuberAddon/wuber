-- Version 3, the setup wizard as data (UI.Driver.Wizard, Mod.Data): every step in every state, with the window never opened.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local DOT = " \194\183 "

local function wiz(a, used) return C.data(a, C.wizardMod(a), { page = C.wizardMod(a).page }, used) end
-- the wizard opened (arg 3: at the last step), then what a test wants remembered
local function open(a, arg, page)
	local Mod = C.wizardMod(a)
	Mod.Acts.open(arg)
	for k, v in pairs(page or {}) do Mod.page[k] = v end
	return Mod
end

test("v3 wizard data: step 1 for a Warlock: three ways, none picked, Next says why it waits", function()
	local w, a = C.driver()
	local d = wiz(a)
	eq(d.title, "Set up driving") eq(d.step, 1) eq(d.steps, 3) eq(d.choice, nil)
	eq(d.back.act, "back") eq(d.back.arg, 1)
	eq(d.head, "Who summons with you?") eq(d.text, "You and two who click the portal. You can change this later.")
	local want = {
		{ "solo", "Just me", "You need two others in your group to click." },
		{ "friends", "My friends help", "They click the portal. Warlocks can summon too." },
		{ "multi", "My other characters", "Each window says yes once." },
	}
	eq(#d.choices, 3)
	for i, r in ipairs(want) do
		local it = d.choices[i]
		eq(it.id, r[1]) eq(it.offer.label, r[2]) eq(it.offer.foot, r[3]) eq(it.offer.act, "choose") eq(it.offer.arg, r[1])
		eq(it.offer.off, nil) eq(it.picked, false)
	end
	eq(d.main.label, "Next") eq(d.main.off, "Pick one of the three first") eq(d.second, nil)
	ok(not a.W.Driver.ui, "no Drive page was built to answer")
	T.clean(w)
end)

test("v3 wizard data: step 1 for another class: a Warlock must cast, so Just me is off and says so", function()
	local w, a = C.driver({ class = "MAGE" })
	open(a, nil, { choice = "solo" })
	local d = wiz(a)
	eq(d.head, "Who casts?") eq(d.text, "One Warlock casts. Two more click the portal.")
	eq(d.choices[1].offer.off, "You need a Warlock to cast: pick one in the next step.")
	eq(d.choices[2].offer.label, "A Warlock friend") eq(d.choices[3].offer.label, "My other account")
	eq(d.choice, nil, "a pick that can't be is no pick") eq(d.main.off, "Pick one of the three first")
	T.clean(w)
end)

test("v3 wizard data: it opens on the pick that fits: friends with a crew, Just me once set up, else none", function()
	local function picked(o, arg)
		local w, a = C.driver(o)
		open(a, arg)
		local d = wiz(a)
		T.clean(w)
		return d
	end
	local d = picked({ crew = { { T.CAL } } })
	eq(d.choice, "friends") eq(d.choices[2].picked, true) eq(d.main.off, nil)
	eq(picked({ chr = { wizard = true } }).choice, "solo")
	eq(picked({ chr = { wizard = true }, class = "MAGE" }).choice, nil)
	d = picked({}, 3)
	eq(d.step, 3) eq(d.choice, "friends")
end)

test("v3 wizard data: step 2, Just me: the board, or that it is empty; guild line only in a guild, once in 10 minutes", function()
	local w, a, W = C.driver()
	local Mod = open(a, nil, { step = 2, choice = "solo" })
	local d = wiz(a)
	eq(d.head, "Find two clickers")
	eq(d.text, "Two others in your group click the portal. Invite your crew, ask your guild, or find clickers on the board.")
	eq(#d.people, 0) eq(d.empty, "No clickers on the board right now.")
	eq(d.inviteCrew.act, "inviteCrew") eq(d.findClickers.act, "findClickers") eq(d.add, nil)
	eq(d.guild, nil, "no guild, no button")
	eq(d.main.label, "Next") eq(d.main.off, nil) eq(d.second, nil)
	w:player(T.ANITA).guild = "Test Guild"
	d = wiz(a)
	eq(d.guild.label, "Ask my guild") eq(d.guild.line, "Looking for 2 clickers for Warlock summons!")
	eq(d.guild.act, nil, "a share slot posts it, no act")
	Mod.Acts.guildAsked()
	eq(wiz(a).guild, nil, "asked just now")
	w:advance(599) eq(wiz(a).guild, nil, "not yet 10 minutes")
	w:advance(2) ok(wiz(a).guild, "10 minutes later")
	W.Clickers.AvailList = function() return { { key = "mia clicker", name = "Mia Clicker", place = "Ratchet" }, { key = "ned ford", name = "Ned Ford" } } end
	W.Drive.offers["ned ford"] = { state = "noapp" }
	d = wiz(a)
	eq(C.titles(d.people), "Mia Clicker, Ned Ford") eq(d.empty, nil)
	eq(d.people[1].sub, "Clicks the portal") eq(d.people[1].offer.label, "Add") eq(d.people[1].offer.act, "ask")
	eq(d.people[2].offer.label, "Add anyway") eq(d.people[2].offer.act, "addAnyway")
	T.clean(w)
end)

test("v3 wizard data: step 2 with nobody: how to get people, by kind; Send offers says what is missing, Skip is there", function()
	local w, a = C.driver()
	open(a, nil, { step = 2, choice = "friends" })
	local d = wiz(a)
	eq(d.head, "Pick your crew") eq(d.text, "People in your group now. Warlocks summon and click; anyone else clicks the portal.")
	eq(d.empty, "Nobody in your group yet. Invite your friends, then they show here. Or add a name below.")
	eq(d.main.label, "Send offers") eq(d.main.off, "Pick someone first, or add a name")
	eq(d.second.label, "Skip for now") eq(d.second.act, "next") eq(d.second.arg, 2)
	eq(d.add.act, "add") eq(d.inviteCrew, nil) eq(d.guild, nil) eq(d.findClickers, nil)
	open(a, nil, { step = 2, choice = "multi" })
	d = wiz(a)
	eq(d.text, "Your other characters in this group. Each window shows a card: tap Yes there once.")
	eq(d.empty, "Nobody in your group yet. Invite your other characters, then they show here.")
	T.clean(w)
end)

test("v3 wizard data: step 2 people: ticked at first, their answer, and Send offers carries exactly whom it asks", function()
	local names = { "Ben Oak", "Cal Brown", "Dan Pike", "Eve Moss", "Fay Reed" }
	local w, a, W, DR = C.driver({ group = names, classes = { ["Ben Oak"] = "WARLOCK" },
		crew = { { "Hal Birch", "lock" }, { "Ida Fern", "helper", false } } })
	DR.offers["dan pike"] = { state = "waiting" }
	DR.offers["eve moss"] = { state = "noapp" }
	DR.offers["fay reed"] = { state = "no" }
	open(a, nil, { step = 2, picked = { ["cal brown"] = false }, extra = { { name = "Gus Pike", key = "gus pike" } } })
	local d = wiz(a)
	local want = {
		{ "Hal Birch", "Hal Birch joined", "good" },
		{ "Ida Fern", "Ida Fern doesn't have Wuber: added as a helper without it" },
		{ "Ben Oak", "Summons and clicks", nil, true },
		{ "Cal Brown", "Clicks the portal", nil, false },
		{ "Dan Pike", "Waiting for Dan Pike to tap Yes" },
		{ "Eve Moss", "No answer: Eve Moss may not have Wuber", "bad", nil, "Add anyway" },
		{ "Fay Reed", "Fay Reed said no", "bad" },
		{ "Gus Pike", "Clicks the portal", nil, true },
	}
	eq(#d.people, #want, C.titles(d.people)) eq(d.empty, nil)
	for i, r in ipairs(want) do
		local it = d.people[i]
		eq(it.title, r[1]) eq(it.sub, r[2]) eq(it.subTone, r[3], r[1])
		eq(it.switch and it.switch.on, r[4], r[1] .. "'s switch") eq(it.offer and it.offer.label, r[5], r[1] .. "'s button")
		if it.switch then eq(it.switch.arg.on, not it.switch.on) eq(it.switch.arg.key, it.id) end
	end
	eq(T.list(d.main.arg, ","), "ben oak,dan pike,eve moss,gus pike", "ticked, and again who has not answered")
	eq(d.main.off, nil)
	-- once sent, Next is the main button and the offers can go again
	C.wizardMod(a).page.sent = true
	d = wiz(a, C.wizardMod(a).Data({ page = { step = 2, picked = {}, extra = {}, order = {}, choice = "friends" } }))
	eq(d.main.label, "Next") eq(d.main.act, "next") eq(d.second.label, "Send offers again") eq(#d.second.arg, 4)
	T.clean(w)
end)

test("v3 wizard data: step 3 alone: she is the main caster, nothing to order; the checks and the alert character", function()
	local w, a, W, DR = C.driver({ shards = 3 })
	DR.Readiness = function() return { { ok = true, text = "Soul Shards: 3" }, { ok = false, text = "2 clickers to go" }, { text = "A note" } } end
	open(a, 3)
	local d = wiz(a)
	eq(d.head, "Who summons?")
	eq(#d.summoners, 1)
	local me = d.summoners[1]
	eq(me.title, "You (Anita Lift)") eq(me.sub, "main caster" .. DOT .. "3 shards") eq(me.subTone, "good") eq(me.num, 1) eq(me.icon, nil)
	eq(me.switch.label, "Summons") eq(me.switch.on, true) eq(me.switch.arg.on, false) eq(me.up, nil) eq(me.down, nil)
	eq(d.warn, nil) eq(d.anyone, nil)
	eq(d.checksHead, "Ready to drive")
	eq(d.checks[1].icon, "check") eq(d.checks[1].tone, nil) eq(d.checks[1].tip, "Soul Shards: 3")
	eq(d.checks[2].icon, "close") eq(d.checks[2].tone, "bad") eq(d.checks[2].tip, "2 clickers to go Fix it on your console's Ready card.")
	eq(d.checks[3].icon, "star") eq(d.checks[3].iconTone, nil)
	eq(d.alert.label, "I have a second account to alert") eq(d.alert.act, "alertSettings")
	eq(d.alert.title, "Alert character", "the tooltip's own title")
	eq(d.main.label, "Done") eq(d.main.act, "done") eq(d.main.tip, "Finish the setup and go back to your console. Press Open there to take riders.")
	T.clean(w)
end)

test("v3 wizard data: step 3 with a crew: the order in words, the arrows, no Wuber, not heard, not ticked", function()
	local w, a, W, DR = C.driver({ shards = 2 })
	C.stubCrew(a, { { name = "Bea Jones", role = "lock", shards = 1 }, { name = "Cal Brown", role = "lock", app = false, shards = 4 },
		{ name = "Dan Pike", role = "lock", silent = true }, { name = "Zoe Hart", role = "lock" }, { name = "Amy Lark", role = "lock", silent = true }, { name = "Eve Moss" } })
	DR.Summoners = function() return { "bea jones", a.W.myKey, "cal brown", "dan pike" } end
	open(a, 3)
	local d = wiz(a)
	local want = {
		{ "Bea Jones", "main caster" .. DOT .. "1 shard", 1, false, true },
		{ "You (Anita Lift)", "casts second" .. DOT .. "2 shards", 2, true, true },
		{ "Cal Brown", "casts third" .. DOT .. "no Wuber", 3, true, true },
		{ "Dan Pike", "casts 4th" .. DOT .. "not heard lately", 4, true, false },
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
	ok(d.summoners[3].tip:find("^A Warlock without Wuber")) ok(d.summoners[1].tip:find("^A Warlock with Wuber"))
	eq(d.anyone.label, "Whoever clicks first") eq(d.anyone.on, false) eq(d.anyone.arg.on, true)
	W.Char().caster = "-"
	eq(wiz(a).anyone.on, true) eq(wiz(a).anyone.arg.on, false)
	T.clean(w)
end)

test("v3 wizard data: step 3 for another class: no Warlock in the crew, then one who is not ticked", function()
	local w, a = C.driver({ class = "MAGE" })
	open(a, 3)
	local d = wiz(a)
	eq(#d.summoners, 0)
	eq(d.warn, "No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here.")
	eq(d.main.tip, "Finish the setup. Nobody is ticked to summon yet: your console will ask you to choose.")
	C.stubCrew(a, { { name = "Bea Jones", role = "lock" } })
	d = wiz(a)
	eq(#d.summoners, 1) eq(d.warn, "Tick at least one Warlock: someone has to cast.")
	T.clean(w)
end)

test("v3 wizard data: step 3 follows the crew while it is open: a Yes comes in, one who leaves goes, own ticks stay", function()
	local w, a, W, DR = C.driver()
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
	open(a, nil, { step = 2, choice = "friends" })
	words(wiz(a), "step 2")
	open(a, 3)
	words(wiz(a), "step 3")
	T.clean(w)
end)
