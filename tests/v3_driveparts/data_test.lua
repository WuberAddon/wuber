-- Version 3, UI.Driver.Build: what the parts of the Drive tab say (Mod.Data) and what their buttons do (Mod.Acts), in every state,
-- with the window never built. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part, what) ok(type(text) == "string" and text:find(part, 1, true), (what or part) .. ": " .. tostring(text)) end

-- a Warlock (or o.class) in Undercity whose window was never opened
local function driver(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", simple = o.simple, class = o.class, locale = o.locale, languageOn = o.locale and true or nil })
	w:advance(5)
	local W = a.W
	return w, a, W, W.Mod("UI.Driver.Build"), W.Driver, W.Drive
end
local function open(D, DR)
	DR.IsOpen = function() return true end -- stub: what opening takes is tests/drive's
	DR.IsPaused = function() return false end
	DR.AutoPauseReason = function() return nil end
	DR.CrewOnCall = function() return false end
end
-- words, numbers, true, false and tables of those: nothing of the engine's, no function, no frame
local function plain(v, where)
	local kind = type(v)
	if kind ~= "table" then return ok(kind == "string" or kind == "number" or kind == "boolean", where .. " is a " .. kind) end
	ok(getmetatable(v) == nil and v.GetObjectType == nil, where .. " is a plain table")
	for k, x in pairs(v) do plain(x, where .. "." .. tostring(k)) end
end
-- every table in it, so that a second call can be seen to make none
local function tables(v, into)
	into = into or {}
	if type(v) == "table" and not into[v] then
		into[v] = true
		for _, x in pairs(v) do tables(x, into) end
	end
	return into
end
local function again(Mod, arg, out)
	local was = tables(out)
	eq(Mod.Data(arg, out), out, "the same table is filled again")
	for t in pairs(tables(out)) do ok(was[t], "no new table the second time") end
	plain(out, arg.view)
end
-- it has these fields and no other
local function fields(d, names)
	local may = {}
	for _, n in ipairs(names) do may[n] = true end
	for k in pairs(d) do ok(may[k], "a field that is not in the list: " .. tostring(k)) end
end
-- every button of it leads to an act that exists
local function offers(Mod, d)
	local n = 0
	for _, x in pairs(d) do
		if type(x) == "table" and x.act then
			n = n + 1
			eq(type(Mod.Acts[x.act]), "function", "an act called " .. tostring(x.act))
			ok(type(x.label) == "string" and x.label ~= "", "its words")
		end
	end
	return n
end

test("v3 drive parts data: the shard count, enough, few and not known", function()
	local w, _, _, Mod, _, DR = driver()
	DR.Shards = function() return 12 end
	local d = Mod.Data({ view = "fuel" })
	eq(d.count, 12) eq(d.words, "12 shards") eq(d.low, false)
	has(d.tip, "Soul Shards: you 12.")
	DR.Shards = function() return 1 end
	again(Mod, { view = "fuel" }, d)
	eq(d.words, "1 shard") eq(d.low, true, "one shard is few")
	DR.Shards = function() return nil end
	Mod.Data({ view = "fuel" }, d)
	eq(d.count, nil) eq(d.words, "") eq(d.low, false)
	has(d.tip, "not known yet")
	T.clean(w)
end)

test("v3 drive parts data: the header says open, busy or not seen, and nothing while closed or paused", function()
	local w, _, W, Mod, D, DR = driver()
	local arg = { view = "open" }
	eq(Mod.Data(arg), nil, "closed: nothing")
	open(D, DR)
	W.BusyZones.Summary = function() return nil end
	local d = Mod.Data(arg)
	eq(d.kind, "open") eq(d.tone, "good") eq(d.title, "YOU ARE OPEN in Undercity for 50s")
	local sheet = D.SheetOpen
	D.SheetOpen = function() return true end
	eq(Mod.Data(arg, d), d, "a sheet lies over the main window: the driver is as open as before")
	D.SheetOpen = sheet
	eq(d.sub, nil) eq(offers(Mod, d), 0, "open needs no button")
	W.BusyZones.Summary = function() return { asking = 3 } end
	again(Mod, arg, d)
	eq(d.sub, "3 riders asked for a ride in the last 10 minutes")
	DR.CrewOnCall = function() return true end
	Mod.Data(arg, d)
	eq(d.kind, "oncall") eq(d.tone, "waiting") eq(d.sub, nil, "the last state's line is gone")
	eq(d.invite.act, "invite") eq(d.find, nil)
	DR.AutoPauseReason = function() return "crew" end
	Mod.Data(arg, d)
	again(Mod, arg, d)
	eq(d.kind, "crew") eq(d.tone, "bad") eq(d.title, "RIDERS CANNOT SEE YOU: crew not complete.")
	eq(offers(Mod, d), 2, "both ways to a crew")
	DR.AutoPauseReason = function() return "combat" end
	eq(Mod.Data(arg, d), nil, "held up by something else: nothing")
	DR.AutoPauseReason = function() return nil end
	DR.IsPaused = function() return true end
	eq(Mod.Data(arg, d), nil, "paused: nothing")
	T.clean(w)
end)

test("v3 drive parts data: tonight's goal, none, on the way and reached; and it can be set", function()
	local w, _, _, Mod, D, DR = driver()
	local arg = { view = "goal" }
	eq(Mod.Data(arg), nil, "no goal: no bar")
	eq(D.SetGoalCopper(50000), 50000)
	open(D, DR)
	DR.ShiftSummary = function() return { copper = 0 } end
	local d = Mod.Data(arg)
	eq(d.title, "Tonight: 5g") eq(d.value, "0g of 5g") eq(d.share, 0)
	DR.ShiftSummary = function() return { copper = 20000, crewCopper = 5000 } end
	again(Mod, arg, d)
	eq(d.value, "2g 50s of 5g") eq(d.share, 0.5) eq(d.reached, false)
	eq(d.goal, 50000) eq(d.earned, 25000)
	fields(d, { "title", "value", "share", "reached", "goal", "earned", "tipTitle" })
	local mode = DR.Mode
	DR.Mode = function() return "raid" end
	eq(Mod.Data(arg, d), nil, "raid summons: no goal")
	DR.Mode = mode
	DR.ShiftSummary = function() return { copper = 60000 } end
	Mod.Data(arg, d)
	eq(d.value, "Goal reached") eq(d.share, 1) eq(d.reached, true)
	eq(D.CycleGoalCopper(), 100000, "the next step") eq(D.CycleGoalCopper(true), 0, "none again")
	eq(Mod.Data(arg, d), nil)
	T.clean(w)
end)

test("v3 drive parts data: ten more minutes, offered, counting and done", function()
	local w, a, W, Mod, D, DR = driver()
	local arg = { view = "tenmore" }
	eq(Mod.Data(arg), nil, "closed: nothing")
	local yes, why = W.UI.Act(Mod, "tenMore")
	eq(yes, false) eq(why, "closed")
	open(D, DR)
	DR.BusySoon = function() return 12 end
	local d = Mod.Data(arg)
	eq(d.mode, "offer") eq(d.text, "Busy hour in 12 min") eq(d.again.label, "Just 10 more minutes") eq(d.close, nil)
	again(Mod, arg, d)
	eq((W.UI.Act(Mod, d.again.act)), true)
	Mod.Data(arg, d)
	eq(d.mode, "counting") eq(d.text, "Staying 10:00") eq(offers(Mod, d), 0, "nothing to press while it counts")
	DR.LogTotals = function() return { rides = 2, copper = 15000 } end
	eq(Mod.Data({ view = "tenmore", now = a.env.GetTime() + 700 }, d).mode, "done", "asked for later")
	eq(Mod.Data(arg, d).mode, "counting", "and now it still counts")
	w:advance(601)
	Mod.Data(arg, d)
	again(Mod, arg, d)
	eq(d.mode, "done") has(d.text, "In those ten minutes: 2 riders, 1g 50s.") eq(offers(Mod, d), 2)
	D.ClearTenMore()
	W.UI.Act(Mod, "tenMore")
	DR.LogTotals = function() return { rides = 0, copper = 0 } end
	w:advance(601)
	Mod.Data(arg, d)
	eq(d.text, "Nobody this time. Thanks for staying.")
	T.clean(w)
end)

test("v3 drive parts data: the waiting room, and whether the window may be closed", function()
	local w, _, W, Mod, D, DR = driver()
	local arg = { view = "stay" }
	eq(Mod.Data(arg), nil, "closed: nothing")
	open(D, DR)
	D.AdvertPlan = function() return false end
	W.BusyZones.Summary = function() return nil end
	local d = Mod.Data(arg)
	eq(d.text, "It can take a while. That is normal.") eq(d.more, nil)
	has(d.tip, "You can close this window.")
	D.AdvertPlan = function() return true end
	W.BusyZones.Summary = function() return { asking = 2 } end
	again(Mod, arg, d)
	eq(d.more, "2 riders looked in the last 10 minutes\nTap Advertise above to post in chat.")
	-- whatever the main window shows, the answer is the same
	local ui = D.ui
	D.ui = { console = { busy = { IsShown = function() return true end } } }
	Mod.Data(arg, d)
	D.ui = ui
	eq(d.more, "2 riders looked in the last 10 minutes\nTap Advertise above to post in chat.", "the console says it too: that is the console's business")
	arg.line = "It can take a while. That is normal.\n\nTap Advertise above to post in chat."
	Mod.Data(arg, d)
	eq(d.more, "Tap Advertise above to post in chat.", "the page's own choice of the lines")
	arg.line = nil
	W.db.drive.button = { shown = false }
	Mod.Data(arg, d)
	has(d.tip, "Keep this window open to summon.")
	DR.customers = { bob = { name = "Bob", key = "bob", state = "joined", at = 0 } }
	eq(Mod.Data(arg, d), nil, "a rider is there: no waiting room")
	T.clean(w)
end)

test("v3 drive parts data: the first shift's ticks and the Pioneer line", function()
	local w, _, W, Mod, _, DR = driver()
	DR.FirstShiftTicks = function()
		return { { id = "crew", label = "Crew", done = true }, { id = "open", label = "Open", done = false }, { id = "firstFare", label = "First fare", done = false } }
	end
	local d = Mod.Data({ view = "firstshift" })
	eq(d.place, "ready", "nothing waits for the driver: with what is missing before the first ride")
	eq(#d.rows, 3) eq(d.done, 1) eq(d.next, "open") eq(d.title, "Your first shift") eq(d.count, "1 of 3")
	eq(d.rows[1].now, false) eq(d.rows[2].now, true, "what comes next") eq(d.rows[3].now, false)
	again(Mod, { view = "firstshift" }, d)
	DR.customers = { bob = { name = "Bob", key = "bob", state = "joined", at = 0 } }
	eq(Mod.Data({ view = "firstshift" }, d).place, "card", "a rider is there: a card of its own")
	DR.customers = {}
	local mode = DR.Mode
	DR.Mode = function() return "raid" end
	eq(Mod.Data({ view = "firstshift" }, d), nil, "raid summons: nowhere")
	DR.Mode = mode
	-- a step that is new in front: every other step keeps its own table
	local crew, opened, fare = d.rows[1], d.rows[2], d.rows[3]
	DR.FirstShiftTicks = function()
		return { { id = "price", label = "Price", done = false }, { id = "crew", label = "Crew", done = true }, { id = "open", label = "Open", done = true }, { id = "firstFare", label = "First fare", done = false } }
	end
	Mod.Data({ view = "firstshift" }, d)
	eq(d.rows[1].id, "price") eq(d.rows[2], crew) eq(d.rows[3], opened) eq(d.rows[4], fare)
	eq(d.next, "price") eq(d.rows[4].now, false)
	DR.FirstShiftTicks = function() return nil end
	eq(Mod.Data({ view = "firstshift" }, d), nil, "paid once: gone")
	DR.Stats = function() return { rides = 1 } end
	DR.RankInfo = function() return { n = 317 } end
	W.PIONEER_LEFT, W.PIONEER_PLACES = 82, 100
	W.IsPioneer = function() return false end
	local p = Mod.Data({ view = "pioneer" })
	eq(p.text, "Pioneer Driver: 317 of 420 confirmed summons.") has(p.sub, "82 of 100 places") eq(p.share, 317 / 420)
	again(Mod, { view = "pioneer" }, p)
	DR.Mode = function() return "raid" end
	eq(Mod.Data({ view = "pioneer" }, p), nil, "raid summons: not there")
	DR.Mode = mode
	eq((W.UI.Act(Mod, p.close.act)), true)
	eq(Mod.Data({ view = "pioneer" }, p), nil, "put away")
	T.clean(w)
end)

test("v3 drive parts data: the welcome, for a Warlock, for any other class, and the nudge", function()
	local w, _, W, Mod = driver({ simple = true })
	local arg = { view = "welcome" }
	local ch = W.Char()
	ch.wizard, ch.welcomed, ch.drive, ch.ownServiceNudged = false, false, false, false
	W.ClickTotal = function() return 0 end
	local d = Mod.Data(arg)
	eq(d.title, "Sell summons with Wuber") eq(#d.points, 3) eq(#d.needs, 3) eq(d.go.act, "setup")
	eq(d.skip, nil, "Simple: no way round the setup") eq(d.nudge, nil)
	W.SetAdvanced(true)
	W.ClickTotal = function() return 25 end
	Mod.Data(arg, d)
	again(Mod, arg, d)
	fields(d, { "kind", "title", "sub", "points", "needTitle", "needs", "go", "skip", "nudge" })
	eq(d.skip.act, "console") eq(d.nudge.text, "You know the job. Start your own service?") eq(offers(Mod, d.nudge), 2)
	eq((W.UI.Act(Mod, d.nudge.close.act)), true)
	Mod.Data(arg, d)
	eq(d.nudge, nil, "put away")
	eq((W.UI.Act(Mod, d.skip.act)), true)
	eq(ch.welcomed, true)
	W.IsWarlock = function() return false end
	Mod.Data(arg, d)
	eq(d.kind, "other") eq(d.title, "Run a summoning service") eq(d.skip.act, "helpOnly")
	eq((W.UI.Act(Mod, d.skip.act)), true)
	T.clean(w)
end)

test("v3 drive parts data: the first shift's block shows only as a card of its own, never beside the Ready card that holds it", function()
	local w, a, W, _, _, DR = driver()
	DR.FirstShiftTicks = function() return { { id = "crew", label = "Crew", done = true }, { id = "open", label = "Open", done = false } } end
	local page = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	page:SetSize(340, 400)
	eq(#W.UI.BlockParts("drive", { "firstshift" }, page), 0, "nothing waits: the Ready card has it")
	DR.customers = { bob = { name = "Bob", key = "bob", state = "joined", at = 0 } }
	eq(#W.UI.BlockParts("drive", { "firstshift" }, page), 1, "a rider is there")
	T.clean(w)
end)
