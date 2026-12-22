-- Version 3, UI.Driver.Draw: Mod.Data for every view of the Drive tab's page, and what its buttons do. The window is never built
-- here (the fix, filter and toast acts are pressed on the real page in screen_test). Loaded by tests/run.lua with its helpers T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = assert(loadfile("tests/v3_consolebody/scene.lua"))()

-- a driver at Undercity whose engine answers what d says (tests/v3_consolebody/scene.lua) -> W, look(view, arg), Mod, player
local function driver(d, o)
	local w = T.newWorld(o)
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(5)
	S.data({ W = a.W, data = d or {} })
	local Mod = a.W.Mod("UI.Driver.Draw")
	local function look(view, arg, out)
		arg = arg or {}
		arg.view, arg.at = view, arg.at or 1000
		return Mod.Data(arg, out)
	end
	return a.W, look, Mod, a, w
end
local function ids(list)
	local out = {}
	for i, it in ipairs(list or {}) do out[i] = tostring(it.id) end
	return table.concat(out, " ")
end
local function has(text, part) ok(type(text) == "string" and text:find(part, 1, true), part .. " in: " .. tostring(text)) end
local LEAVER = { name = "Dan Rider", key = "dan rider", due = 5000, at = 1 }
local LINE = { ok = false, text = "Your group is full", fix = { label = "Make room", run = function() end } }

test("v3 page data: the facts, each with its tone, and nothing without news", function()
	local _, look = driver({ danger = { 1 }, streak = { 4, true }, shift = 12, praise = "That's your 25th rider tonight.", pioneer = 7 })
	local d = look("facts", { calm = true })
	eq(ids(d.list), "danger streak shift praise pioneer")
	eq(d.list[1].text, "Danger nearby · riders are warned")
	eq(d.list[1].tone, "danger1")
	has(d.list[1].tip, "never stops a booking for it")
	eq(d.list[5].text, "Pioneer Driver No. 7")
	eq(ids(look("facts", {}).list), "danger streak shift pioneer", "no praise over a card")
	local _, none = driver({})
	eq(none("facts", { calm = true }), nil)
	local _, fight = driver({ danger = { 2, 120 } })
	d = fight("facts")
	eq(d.list[1].tone, "danger2")
	has(d.list[1].tip, "fought enemy players 2 min ago.")
end)

test("v3 page data: raid summons hide the driver's own facts", function()
	local _, look = driver({ raid = true, danger = { 2, 60 }, streak = { 4, true }, shift = 12 })
	eq(look("facts", { calm = true }), nil)
end)

test("v3 page data: the channel note waits while the page tells who can see you", function()
	local note = "Wuber isn't on its channel. It keeps trying; whispers still work."
	local _, closed = driver({ closed = true, note = note })
	eq(closed("channel").text, note)
	local _, open = driver({ note = note })
	eq(open("channel"), nil, "while Open the reach line says it")
	local _, raid = driver({ closed = true, raid = true, note = note })
	eq(raid("channel"), nil)
	local _, fine = driver({ closed = true })
	eq(fine("channel"), nil)
end)

test("v3 page data: listed where you stand", function()
	local _, look = driver({ chosen = "Orgrimmar" })
	has(look("chosen").text, "go to Orgrimmar")
	local _, helper = driver({ chosen = "Orgrimmar", helper = true })
	eq(helper("chosen"), nil)
end)

test("v3 page data: what is missing, each with its way out", function()
	local W, look, Mod = driver({ ready = { { ok = true, text = "fine" }, LINE, LINE } })
	local d = look("ready")
	eq(d.title, "Ready to drive?")
	eq(#d.rows, 1, "a line that is fine and a line said twice are left out")
	eq(d.rows[1].fix1.label, "Make room")
	eq(d.rows[1].fix1.act, "fix")
	eq(type(d.rows[1].fix1.arg), "string", "the offer carries a plain id, never the function")
	eq(d.rows[1].fix2, nil)
	local ran = 0
	LINE.fix.run = function() ran = ran + 1 end
	look("ready", nil, d)
	eq(W.UI.Act(Mod, "fix", d.rows[1].fix1.arg), true)
	eq(ran, 1, "the fix that was drawn runs once")
	local _, why = W.UI.Act(Mod, "fix", "nothing like it")
	eq(why, "gone")
	eq(ran, 1)
end)

test("v3 page data: a fix with an error is told, never thrown", function()
	local W, look, Mod = driver({ ready = { { ok = false, text = "x", fix = { label = "y", run = function() error("boom") end } } } })
	local d, said = look("ready"), nil
	W.Error = function(where, err) said = where .. " " .. tostring(err) end
	local done, why = W.UI.Act(Mod, "fix", d.rows[1].fix1.arg)
	eq(done, false)
	eq(why, "error")
	has(said, "boom")
end)

test("v3 page data: three ways out at most, the crew's setup once", function()
	local function f(l) return { label = l, run = function() end } end
	local _, look = driver({ wizard = false, ready = { { ok = false, text = "Pick one", fixes = { f("a"), f("b"), f("c"), f("d") } } } })
	local d = look("ready")
	eq(#d.rows, 2)
	eq(d.rows[1].fix3.label, "c")
	eq(d.rows[2].text, "Your crew isn't set up yet")
	local _, twice = driver({ wizard = false, ready = { { ok = false, text = "No crew", fix = f("Set up my crew") } } })
	eq(#twice("ready").rows, 1, "a line that offers the setup already is enough")
end)

test("v3 page data: a raid asks for its own things", function()
	local _, look = driver({ raid = true, closed = true, lead = false, noLock = true })
	local d = look("ready")
	eq(d.title, "Ready to summon?")
	eq(d.rows[1].text, "You need lead or assist")
	eq(d.rows[2].text, "Pick who summons: tap Warlocks")
	local _, on = driver({ raid = true, lead = false, noLock = true, ready = { LINE } })
	eq(#on("ready").rows, 1, "while the summons run only the lead is told")
end)

test("v3 page data: who left, what they owe and who may go on the block list", function()
	local W, look, Mod = driver({ owing = { LEAVER }, left = { { name = "Eve Night", key = "eve night", why = "declined" }, { name = "Kai Reed", key = "kai reed" } } })
	local d = look("owing")
	eq(d.title, "Left after the summon")
	eq(d.rows[1].sub, "owes 50s")
	eq(d.rows[1].tone, "fare")
	local e = look("left")
	eq(ids(e.rows), "eve night kai reed")
	eq(e.rows[1].sub, "declined the invite before the summon")
	eq(e.rows[2].sub, "left the group before the summon")
	local did = {}
	for _, name in ipairs({ "BlockLeftUnpaid", "DismissLeftUnpaid", "BlockLeftEarly", "DismissLeftEarly" }) do
		W.Drive[name] = function(key) did[#did + 1] = name .. " " .. tostring(key) return true end
	end
	for _, o in ipairs({ d.rows[1].block, d.rows[1].dismiss, e.rows[1].block, e.rows[2].dismiss }) do eq(W.UI.Act(Mod, o.act, o.arg), true) end
	eq(table.concat(did, ", "), "BlockLeftUnpaid dan rider, DismissLeftUnpaid dan rider, BlockLeftEarly eve night, DismissLeftEarly kai reed")
	W.Drive.BlockLeftEarly = function() return false end
	local _, why = W.UI.Act(Mod, e.rows[1].block.act, e.rows[1].block.arg)
	eq(why, "gone", "someone who is no longer there is not said to be blocked")
	local _, none = driver({})
	eq(none("owing"), nil)
	eq(none("left"), nil)
end)

test("v3 page data: the raid card and WUBER HOUR", function()
	local W, look, Mod = driver({ raidCard = true, hour = true })
	local d, h, did = look("raidcard"), look("hour"), {}
	eq(d.yes.label, "Open for 15 minutes")
	eq(h.text, "WUBER HOUR at 4:20")
	W.Driver.OpenFromRaidCard = function() did[#did + 1] = "open" end
	W.Driver.DismissRaidCard = function() did[#did + 1] = "skip" end
	W.Drive.WuberHourJoinToday = function() did[#did + 1] = "join" end
	W.Drive.WuberHourSkipToday = function() did[#did + 1] = "not today" end
	for _, o in ipairs({ d.yes, d.no, h.yes, h.no }) do W.UI.Act(Mod, o.act, o.arg) end
	eq(table.concat(did, ", "), "open, skip, join, not today")
	local W2, off = driver({ hour = true })
	eq(off("raidcard"), nil)
	W2.Driver.WuberHourPopShown = function() return true end
	eq(off("hour"), nil, "its own window is up: never twice")
end)

test("v3 page data: the Group Finder card offers one thing", function()
	local W, look, Mod = driver({ finder = "open" })
	local words = W.GroupFinder.DRAFT_WORDS
	local d = look("finder")
	eq(d.text, words.notListed)
	eq(d.list.label, words.listButton)
	eq(d.remove, nil)
	W.GroupFinder.MyListing = function() return true end
	d = look("finder", nil, d)
	eq(d.text, words.listed)
	eq(d.list, nil)
	local gone = 0
	W.GroupFinder.Delist = function() gone = gone + 1 end
	eq(gone, 0, "looking never delists")
	W.UI.Act(Mod, d.remove.act)
	eq(gone, 1)
	W.GroupFinder.On = function() return false end
	W.GroupFinder.MyListing = function() error("asked with the setting off") end
	eq(look("finder", nil, d), nil)
end)

test("v3 page data: the riders, the filter and the words when there are none", function()
	local places = { { place = "Undercity", open = true, near = 3, casters = 1 }, { place = "Orgrimmar", open = true } }
	local _, look, Mod = driver({ stations = places, riders = {
		S.rider("Dan Rider", "joined", { station = "Undercity" }), S.rider("Eve Night", "queued", { station = "Undercity" }), S.rider("Kai Reed", "paid", { station = "Orgrimmar" }) } })
	local d = look("riders")
	eq(d.count, "2 in progress")
	eq(d.queued, true)
	eq(d.n, 3)
	eq(d.empty, nil)
	eq(ids(d.places), "all Undercity Orgrimmar")
	eq(d.places[1].on, true)
	d = look("riders", { filter = "Orgrimmar" }, d)
	eq(d.n, 1)
	eq(d.places[3].on, true)
	eq(d.places[1].on, false)
	eq(#Mod.Riders("Undercity"), 2)
	eq(#Mod.Riders(nil), 3)
	d = look("riders", { filter = "a place that has gone" }, d)
	eq(d.filter, nil)
	eq(d.n, 3)
end)

test("v3 page data: an empty page says why", function()
	for _, s in ipairs({
		{ {}, "waiting", "Waiting for riders" }, { { closed = true }, "closed", "You're closed" }, { { paused = true }, "paused", "Paused" },
	}) do
		local W, look = driver(s[1])
		W.Driver.StayLine = function() return nil end
		local e = look("riders").empty
		eq(e.kind, s[2])
		eq(e.title, s[3])
		eq(e.live == true, s[2] == "waiting", s[2] .. ": the portal turns only while riders can come")
	end
	local _, look = driver({ stations = { { place = "Undercity" }, { place = "Orgrimmar" } }, riders = { S.rider("Dan Rider", "joined", { station = "Undercity" }) } })
	local e = look("riders", { filter = "Orgrimmar" }).empty
	eq(e.title, "Nobody at Orgrimmar right now")
	eq(e.sub, "Tap All to see every rider")
end)

test("v3 page data: the waiting room takes the empty page's place", function()
	local W, look = driver({})
	W.Driver.StayLine = function() return "Riders come and go" end
	local d = look("riders")
	eq(d.stay, "Riders come and go")
	eq(d.empty, nil)
	has(d.stayTip, "close this window")
	W.Driver.ShowRaidCard = function() return true end
	d = look("riders", nil, d)
	eq(d.stay, nil, "not beside the raid card")
	ok(d.empty)
end)

test("v3 page data: the crew, whose turn it is and the shards once", function()
	local _, look, Mod = driver({ turns = true })
	local d = look("crew")
	eq(#d.rows, 3)
	eq(d.rows[1].name, "You")
	eq(d.rows[1].turn, false)
	eq(d.rows[2].turn, true)
	eq(d.turns, "Taking turns")
	eq(d.team, "23 shards in the team")
	has(Mod.MemberTip(d.rows[2]), "Casts the next summon.")
	local _, calm = driver({})
	eq(calm("crew").turns, nil)
	local _, alone = driver({ crew = {} })
	eq(alone("crew"), nil, "alone: nothing to say in the narrow page")
	eq(#alone("crew", { wide = true }).rows, 1)
end)

test("v3 page data: the community, asked once and never by looking", function()
	local W, look, Mod = driver({ join = "yes" })
	local asked = 0
	W.CommunityAccept = function(id) asked = asked + 1 eq(id, 77) return false end
	local d = look("join")
	eq(asked, 0)
	eq(d.join.label, "Join")
	eq(look("hint"), nil)
	local _, why = W.UI.Act(Mod, d.join.act, d.join.arg)
	eq(why, "refused")
	eq(asked, 1)
	d = look("join", nil, d)
	eq(d.join, nil, "refused: the card says how to do it by hand")
	eq(d.text, "Open Guild & Communities (J) to accept")
	local _, hint = driver({ hint = true })
	eq(hint("join"), nil)
	ok(hint("hint").text)
end)

test("v3 page data: the business rows a driver, a Simple driver and a helper have", function()
	local _, look = driver({ blocked = { {}, {} } })
	local d = look("business")
	eq(d.blockedText, "Blocked (2)")
	eq(d.messages, true)
	eq(d.advert, false)
	local _, simple = driver({ simple = true })
	d = simple("business")
	eq(d.advert, true)
	eq(d.messages, false)
	eq(d.blocked, false, "Simple: only once somebody is blocked")
	local _, helper = driver({ helper = true })
	d = helper("business")
	eq(d.crew, true)
	eq(d.messages, false)
	eq(d.blocked, false)
	eq(d.earnings, true)
end)

test("v3 page data: today's takings and the title", function()
	local _, look = driver({ today = { 14, 235000 }, avg = 45, record = true, rank = { 3, 60 } })
	local d = look("today")
	eq(d.head, "Today's takings · 14 rides")
	eq(d.gold, "23g 50s")
	eq(d.avg, "Your summons: about 45 sec")
	eq(d.record, "Auto-invites: 24 sent, 1 marked wrong")
	local r = look("rank")
	ok(r.share >= 0 and r.share <= 1)
	has(r.line, "60 summons")
	has(r.tip, "The next title comes at")
	local W, none = driver({})
	eq(none("today").gold, "0g")
	W.Drive.RankInfo = function() return nil end
	eq(none("rank"), nil)
	local _, helper = driver({ helper = true })
	eq(helper("today"), nil)
	eq(helper("best"), nil)
end)

test("v3 page data: another addon drives: its requests, newest first, six at most", function()
	local W, look = driver({})
	W.incoming = {}
	for i = 1, 8 do W.incoming[i] = { id = "r" .. i, at = i, buyer = "Dan Rider", dest = "Orgrimmar", price = 5000, state = "asked" } end
	W.Drive.Lock = function() return "rr" end
	local d = look("provider")
	eq(d.title, "Your old addon is driving")
	eq(ids(d.rows), "r8 r7 r6 r5 r4 r3")
	eq(d.rows[1].sub, "to Orgrimmar")
	eq(d.rows[1].price, "50s")
	eq(d.rows[1].state, "Asked")
	W.Drive.GuildHouseLabel = function() return "Guildie: on the house" end
	eq(look("provider", nil, d).rows[1].price, "Guildie: on the house", "a ride on the house is never told as a fare")
end)

test("v3 page data: a redraw fills the same tables and changes nothing it reads", function()
	local W, look = driver({ owing = { LEAVER }, ready = { LINE }, turns = true, riders = { S.rider("Dan Rider", "joined") }, join = "yes", finder = "open" })
	for _, view in ipairs({ "facts", "ready", "owing", "finder", "riders", "crew", "join", "business", "today" }) do
		local out = {}
		local one = look(view, nil, out)
		local rows, first = one and one.rows, one and one.rows and one.rows[1]
		local two = look(view, nil, out)
		eq(two, one, view)
		if rows then
			eq(two.rows, rows, view .. ": the same list")
			eq(two.rows[1], first, view .. ": the same row")
		end
	end
	eq(W.UI.main and W.UI.main:IsShown() or false, false, "no window was built")
end)
