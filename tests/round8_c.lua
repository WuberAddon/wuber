-- Round 8 (Wuber 2.3.0), agent C (rider): the folded rider UI of every new feature, on the
-- Net/Drive stubs (W.Bounty, W.Passphrase, W.FounderSummon replaced per test).
-- Test names start "r8 c:". Loaded by run.lua with the module tests' helpers.
--   Two clients (SPEC7 8.2, "r8 c e2e:"): the PvP warning on Confirm from a real beacon, the
--     passphrase on Found matching the driver's, the live tracker from real G messages, a bounty served -> the toast.
--   Unfolded pages: ride, confirm (and Finding), trips, settings (and Help): what
--     moves into the side pane, what stays, folding back exactly, no new frames the second time,
--     PAGE from Settings.
--   Confirm: the dial (and the pill's words under it), the route header, the PvP card per level,
--     all of it inside 544 with the Request pill clear.
--   Found: the live tracker per phase (pips by alpha), the passphrase (2.3.0 drivers only), the
--     founder's gold ring, the PvP line, the arrival share; Done/Sorry: share once.
--   Home: the bounty empty state, Pin, chip.
--   Moments: the bounty's "now summons" toast. Settings: the new rows.

local T = ...
local SI = "s" -- (design 1 H: money is letters, "23s", no coin icons)
local function G(s) return "|cfff9c53e" .. s .. "|r" end -- (design 1 P) an amount beside a time is gold letters
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H) -- (3.0.0: Home's parts by their old names)
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean

local MIA = "Mia Runner"
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end
local function R(f) return H.rect(f) end
local function inside(a, b, slack)
	slack = slack or 0.5
	return a.l >= b.l - slack and a.l + a.w <= b.l + b.w + slack and a.b >= b.b - slack and a.b + a.h <= b.b + b.h + slack
end
local function apart(a, b)
	return a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5
end

-- media other agents add (G: shield.tga, fx/runes_gold.tga): until they land in this branch, a
-- missing one is forgiven here (only these two names)
local function forgiveArt(w)
	for path in pairs(w.missingFiles) do
		if path:match("shield$") or path:match("runes_gold$") then w.missingFiles[path] = nil end
	end
end

local function riderWorld()
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local t0 = r.env.GetTime()
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = t0, queue = 0, ver = "2.3.0" }
	w:addBot(MIA) -- (she answers: a whisper to nobody would take her off the list)
	r.W.FlightCost = function() return 2300, 1 end
	r.W.TravelSaved = function() return 540 end
	-- the folded layouts (the Fold would open every page on this screen by itself)
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	return w, r
end

local function withRide(w, r, state, extra)
	local ride = { id = "r8", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = state,
		at = r.env.GetTime(), payee = MIA, payto = "Mia", service = "Mia's Rides" }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.Fire("RIDE")
end

local function show(w, r, screen, key)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Show(screen, key)
	w:advance(1.5)
	return r.W.UI.state.screens[screen]
end

---------------------------------------------------------------------------
-- Confirm
---------------------------------------------------------------------------

test("r8 c: confirm - the dial with its words, the route header, all inside the page", function()
	local w, r = riderWorld()
	r.W.DestHere = function() return "Orgrimmar", { name = "Orgrimmar", kind = "city" } end
	local s = show(w, r, "confirm", "mia runner")
	ok(H.visible(s.dial), "the dial: " .. texts(r))
	eq(s.dial.verdict.wuberText, "Summon wins by about 9 min", "the verdict")
	ok(has(r, "Net " .. G("27" .. SI) .. " vs flying", true), "the pill's words under it: " .. texts(r))
	ok(H.visible(s.route) and s.route.from.wuberText == "Orgrimmar" and s.route.to.wuberText == "Undercity", "the route header")
	ok(apart(R(s.route), R(s.back)), "clear of the back button")
	ok(inside(R(s.dial), R(s.column)), "the dial inside the page")
	ok(H.visible(r.env.WuberRequestButton), "the secure Request button over its pill")
	-- no flying data: the old look
	r.W.FlightCost = function() return nil end
	r.W.TravelSaved = function() return nil end
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.dial), "no dial without data")
	clean(w)
end)

test("r8 c: confirm - PvP card per level; dial + PvP fit 544", function()
	local w, r = riderWorld()
	local d = r.W.drivers["mia runner"]
	d.danger, d.dangerSecs = 2, 120
	local s = show(w, r, "confirm", "mia runner")
	forgiveArt(w)
	ok(H.visible(s.danger), "the danger card")
	eq(s.danger.head.wuberText, "Danger at the landing spot", "head")
	eq(s.danger.body.wuberText, "Mia's crew fought enemy players 2 min ago. You may land in a fight.", "level 2")
	ok(has(r, "Pay 50s when you land", true), "what to pay: " .. texts(r))
	ok(apart(R(s.route), R(s.title)) and apart(R(s.route), R(s.back)), "the route header clear")
	-- every block inside the sheet, above the Request pill, none on another
	local req = R(s.request)
	local blocks = { s.dial, s.card, s.danger }
	for i, f in ipairs(blocks) do
		ok(H.visible(f), "block " .. i .. " shown")
		ok(inside(R(f), R(s.column)), "block " .. i .. " inside the page")
		ok(R(f).b >= R(s.pay).b + R(s.pay).h - 0.5 and R(s.pay).b >= req.b + req.h - 0.5, "block " .. i .. " above how you pay and Request")
		for j = i + 1, #blocks do ok(apart(R(f), R(blocks[j])), "blocks " .. i .. " and " .. j .. " apart") end
	end
	ok(inside(R(s.column), R(s.frame)), "the page inside the window")
	-- level 1
	d.danger, d.dangerSecs = 1, 30
	r.W.UI.Refresh(true)
	w:advance(1)
	eq(s.danger.body.wuberText, "Enemy players were seen near the summon spot.", "level 1")
	-- the beacon's raw "l:s" form
	d.danger, d.dangerSecs = "2:300", nil
	r.W.UI.Refresh(true)
	w:advance(1)
	eq(s.danger.body.wuberText, "Mia's crew fought enemy players 5 min ago. You may land in a fight.", "D field 18 form")
	d.danger = 0
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.danger), "level 0: no card")
	forgiveArt(w)
	clean(w)
end)

test("r8 c: found - the passphrase (2.3.0 drivers only), the gold ring for a genuine founder, the PvP line", function()
	local w, r = riderWorld()
	withRide(w, r, "ingroup")
	r.W.Passphrase = function(id, key) return "Violet Otter" end
	-- round 9: shown only when the driver shows it (the flag cached on the ride, W.ride.showPass)
	r.W.ride.showPass = true
	local s = show(w, r, "found")
	ok(H.visible(s.pass) and has(r, "Violet Otter", true), "the passphrase: " .. texts(r))
	ok(has(r, "Your driver sees the same words.", true), "what it is for stands under it (3.0.0: no longer only in its tooltip)")
	-- (round 9, C10) the driver's entry expires (whisper fallback) or goes (closed): the line stays
	local entry = r.W.drivers["mia runner"]
	r.W.drivers["mia runner"] = nil
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(H.visible(s.pass), "the passphrase stays when the driver's entry goes")
	r.W.drivers["mia runner"] = entry
	-- a driver without the flag (an old one, or the setting off): hidden
	r.W.ride.showPass = nil
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.pass), "hidden without the driver's flag")
	-- founder: the ring turns gold (W.FounderSummon decides; any doubt is violet)
	r.W.ride.state, r.W.ride.summonUp = "summoning", true
	r.W.FounderSummon = function() return true end
	r.W.UI.Refresh(true)
	w:advance(1)
	forgiveArt(w)
	-- (3.0.0) one drawing of the ring, in the colour the portal is given
	local function near(name)
		local a, b, c = s.portal.runes:GetVertexColor()
		local x, y, z = r.W.Theme.RGB(name)
		return math.abs(a - x) + math.abs(b - y) + math.abs(c - z)
	end
	eq(s.data.portal.colour, "founder", "gold ring")
	ok(near("founder") < near("accent"), "and it is drawn in gold")
	r.W.FounderSummon = function() return false end
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(s.data.portal.colour == false and near("accent") < near("founder"), "violet otherwise")
	-- PvP before accepting (no map warning)
	r.W.ride.state, r.W.ride.summonUp = "ingroup", nil
	r.W.ride.ritual = { phase = "c", danger = 2, need = 2 }
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(H.visible(s.alert) and s.alert.head.wuberText == "Danger at the landing spot", "the PvP line on Found: " .. texts(r))
	forgiveArt(w)
	clean(w)
end)

---------------------------------------------------------------------------
-- Home: bounties; Moments: the bounty toast
---------------------------------------------------------------------------

test("r8 c: home - nobody serves a known place: pin a bounty; the chip; x takes it down", function()
	local w, r = riderWorld()
	local pinned, mine, cancelled
	r.W.Bounty = {
		Pin = function(place, copper) pinned = { place, copper } mine = { place = place, copper = copper, at = r.env.time() } return true end,
		Cancel = function() cancelled = true mine = nil return true end,
		Mine = function() return mine end,
		Demand = function() return {} end,
	}
	r.W.ToggleWatch = function() return true end
	r.W.db.coach = true -- (no tip card over the foot)
	local s = show(w, r, "home")
	r.W.UI.SetSearch("Gadgetzan")
	w:advance(1)
	ok(has(r, "Ask for a summon · Gadgetzan", true), "the empty state: " .. texts(r))
	ok(has(r, "Nobody goes there yet. Drivers see what you'd like to pay.", true), "the ask")
	ok(has(r, "Nothing is paid now. You pay when you land.", true), "the note")
	for _, label in ipairs({ "1g", "1g 50s", "2g", "Custom" }) do ok(has(r, "^" .. label .. "$"), "pick " .. label) end
	r:clickText("1g 50s")
	w:advance(0.5)
	r:clickText("Ask for a summon · 1g 50s")
	w:advance(1)
	eq(pinned and pinned[1], "Gadgetzan", "pinned the place")
	eq(pinned and pinned[2], 15000, "1g 50s")
	ok(has(r, "Drivers see you want it", true), "pinned: " .. texts(r))
	-- a served place: no bounty offer
	r.W.UI.SetSearch("Undercity")
	w:advance(1)
	ok(not has(r, "Nobody summons to", true), "Undercity is served")
	-- the chip on the list
	r.W.UI.SetSearch("")
	w:advance(1)
	local mineRow = s.parts.bounty
	ok(H.visible(mineRow) and mineRow.title:GetText() == "You asked for Gadgetzan · 1g 50s"
		and tostring(mineRow.sub:GetText()):find("%d+ min"), "the bounty row (a plain row, Take down as a quiet button): " .. texts(r))
	mineRow.controls[1].frame:Click()
	w:advance(1)
	ok(cancelled and not H.visible(mineRow), "Take down takes it down")
	clean(w)
end)

-- (2.3.2) Custom keeps its text: picking it again after a chip makes the state agree with the box
test("r8 c: 2.3.2 - bounty Custom: the box and the amount agree after another pick and Custom again", function()
	local w, r = riderWorld()
	local pinned
	r.W.Bounty = { Pin = function(place, copper) pinned = copper return true end, Cancel = function() return true end,
		Mine = function() return nil end, Demand = function() return {} end }
	r.W.ToggleWatch = function() return true end
	r.W.db.coach = true
	local s = show(w, r, "home")
	r.W.UI.SetSearch("Gadgetzan")
	w:advance(1)
	local function box()
		for _, f in ipairs(r.widgets) do if H.state[f].otype == "EditBox" and H.visible(f) and f ~= s.search.edit then return f end end
	end
	r:clickText("Custom")
	w:advance(0.3)
	r:type(box(), "1g 60s")
	w:advance(0.3)
	ok(r:button("Ask for a summon · 1g 60s"), "1g 60s committed: " .. texts(r))
	r:clickText("2g")
	w:advance(0.3)
	ok(r:button("Ask for a summon · 2g"), "2g: " .. texts(r))
	ok(not box(), "and the box is gone")
	r:clickText("Custom")
	w:advance(0.3)
	eq(box():GetText(), "1g 60s", "the box still shows 1g 60s")
	w:advance(0.5)
	r:clickOn(r:button("Ask for a summon · 1g 60s") or error("the amount follows it: " .. texts(r)))
	w:advance(0.5)
	eq(pinned, 16000, "pinned 1g 60s")
	clean(w)
end)

-- (round 9, C8) the bounty chip and the empty state never overlap
test("r8 c: round 9 C8 - a bounty up for a place nobody serves: the chip sits above the empty state", function()
	local w, r = riderWorld()
	local mine = { place = "Gadgetzan", copper = 5000, at = r.env.time() }
	r.W.Bounty = { Mine = function() return mine end, Cancel = function() return true end, Demand = function() return {} end }
	local s = show(w, r, "home")
	r.W.UI.SetSearch("Gadgetzan")
	w:advance(1)
	local mineRow, empty = s.parts.bounty, s.parts.empty
	ok(H.visible(mineRow) and H.visible(empty.title), "the row and the empty state: " .. texts(r))
	ok(apart(R(mineRow), R(empty.title)), "the row clear of the title")
	ok(apart(R(mineRow), R(empty.line)), "the row clear of the line under it")
	-- no bounty: the empty state back at the top
	mine = nil
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(mineRow), "no row")
	local top = R(s.clip).h + R(s.clip).b - (R(empty).h + R(empty).b)
	ok(top > -0.5 and top < 24, "the empty state at the list's top: " .. top)
	clean(w)
end)

-- (round 9, Y2) nobody online: say so, when drivers are usually around (real times only), the bell
-- (3.0.0: for any driver, that one to the usual place too) and a bounty for the rider's usual place
test("r8 c: round 9 Y2 - the empty Home: usual hours from real times, the bell and a bounty for the usual place", function()
	local w, r = riderWorld()
	local W = r.W
	W.drivers = {}
	W.Bounty = { Mine = function() return nil end, Demand = function() return {} end }
	local watched
	W.ToggleWatch = function(place) watched = place return true end
	-- a new rider: the plain line, no bell or bounty (no place to offer)
	W.db.rides, W.db.seenDrivers = {}, {}
	local s = show(w, r, "home")
	local e = parts(r.env)(s)
	ok(H.visible(e.page), "the empty state")
	eq(e.title:GetText(), "No drivers online", "plainly: nobody online")
	eq(e.line:GetText(), "Drivers show up here the moment they go online.", "no times made up")
	ok(H.visible(e.watch) and not H.visible(e.bountyGo), "default watch button shows, bounty hidden until More")
	-- rides in the evenings (19:00-21:59 on four days): "7-10pm"
	local stamp = r.env.time()
	for i = 1, 5 do
		local d = r.env.date("*t", stamp - i * 86400)
		d.hour, d.min = 19 + (i % 3), 15
		W.db.rides[i] = { dest = "Undercity", driver = MIA, driverKey = "mia runner", price = 5000, at = os.time(d), saved = 600 }
	end
	W.RebuildTotals()
	W.UI.Refresh(true)
	w:advance(1)
	eq(e.line:GetText(), "Usually here 7-10pm", "the usual hours")
	eq(s.data.empty.tip, "You've mostly seen drivers around 7-10pm (local time). They appear here as soon as they open.", "the long words are its tooltip")
	ok(H.visible(e.watch) and e.watch.label:GetText() == "Tell me when a driver opens" and s.data.main.arg == W.WATCH_ANY, "the bell for any driver: " .. texts(r))
	ok(W.WatchFits({ dest = "Undercity" }, W.WATCH_ANY), "the usual place is among them")
	ok(H.visible(e.more), "More link shows")
	if W.UI.EndCoach then W.UI.EndCoach(); w:advance(0.5) end
	r:clickOn(e.more)
	w:advance(0.5)
	ok(H.visible(e.bountyGo) and e.bountyGo.title:GetText() == "Ask for a summon" and e.bountyGo.wuberShown.arg == "Undercity", "a bounty for it")
	ok(H.visible(e.ping) and H.visible(e.why), "ping and why stay under More")
	for _, f in ipairs({ e.title, e.line, e.more, e.bountyGo, e.ping, e.why }) do
		ok(inside(R(f), R(s.clip)), "inside the list (folded): " .. tostring(f.GetText and f:GetText() or (f.title and f.title:GetText()) or "More"))
	end
	ok(R(e.watch).b + R(e.watch).h <= R(s.clip).b + 0.5 and inside(R(e.watch), R(s.frame)), "the main button under it, inside the page")
	r:clickOn(e.watch)
	w:advance(0.5)
	eq(watched, W.WATCH_ANY, "the bell watches for any driver")
	r:clickOn(e.bountyGo)
	w:advance(1)
	eq(W.UI.state.filter and W.UI.state.filter.place, "Undercity", "the bounty pill opens that place")
	ok(has(r, "Nobody goes there yet. Drivers see what you'd like to pay.", true) and r:button("Ask for a summon · 1g"), "its bounty card: " .. texts(r))
	W.UI.SetSearch("")
	w:advance(1)
	-- no pattern (rides spread over the day) but drivers seen: when Wuber last saw one
	for i = 1, 5 do
		local d = r.env.date("*t", stamp - i * 86400)
		d.hour = i * 4
		W.db.rides[i].at = os.time(d)
	end
	W.db.seenDrivers = { ["mia runner"] = { name = MIA, at = stamp - 2 * 86400 - 60 } }
	W.UI.Refresh(true)
	w:advance(1)
	eq(e.line:GetText(), "Last driver seen 2 days ago. Drivers appear here as soon as they open.", "last seen, from real data")
	-- (2.3.2, B5) five sightings but all on two days: no guess
	for i = 1, 5 do
		local d = r.env.date("*t", stamp - (i % 2 + 1) * 86400)
		d.hour, d.min = 19 + (i % 3), 15
		W.db.rides[i].at = os.time(d)
	end
	W.UI.Refresh(true)
	w:advance(1)
	ok(not (e.line:GetText() .. tostring(s.data.empty.tip)):find("mostly seen", 1, true), "two days are not a pattern: " .. e.line:GetText())
	-- (2.3.2, B5) three days but only four sightings: no guess either
	W.db.rides[5] = nil
	W.db.seenDrivers = {}
	for i = 1, 4 do
		local d = r.env.date("*t", stamp - i * 86400)
		d.hour, d.min = 19 + (i % 3), 15
		W.db.rides[i].at = os.time(d)
	end
	W.UI.Refresh(true)
	w:advance(1)
	ok(not (e.line:GetText() .. tostring(s.data.empty.tip)):find("mostly seen", 1, true), "four sightings are not a pattern")
	clean(w)
end)

-- (2.3.2, B6) the city you stand in is never offered as a bounty
test("r8 c: 2.3.2 B6 - no bounty offer for the place you stand in", function()
	local w, r = riderWorld()
	local W = r.W
	W.drivers = {}
	W.Bounty = { Mine = function() return nil end, Demand = function() return {} end }
	W.db.rides = {}
	for i = 1, 3 do W.db.rides[i] = { dest = "Undercity", driver = MIA, driverKey = "mia runner", price = 5000, at = r.env.time() - i * 86400, saved = 600 } end
	W.RebuildTotals()
	local s = show(w, r, "home")
	local e = parts(r.env)(s)
	if W.UI.EndCoach then W.UI.EndCoach(); w:advance(0.5) end
	r:clickOn(e.more)
	w:advance(0.5)
	ok(H.visible(e.bountyGo) and e.bountyGo.wuberShown.arg == "Undercity", "away from Undercity: the offer is there")
	W.AlreadyAt = function(place) return place == "Undercity" and "Undercity" or nil end
	W.UI.Refresh(true)
	w:advance(1)
	ok(H.visible(e.bountyGo) and e.bountyGo.wuberShown.arg ~= "Undercity", "standing in Undercity: no bounty offer for Undercity")
	clean(w)
end)

-- (2.3.2, B4) open as a driver: Home says so, what riders see, a tap goes to the Drive tab; never bookable
test("r8 c: 2.3.2 B4 - Home while open as a driver: the line, what riders see, a chip with others, a tap to Drive", function()
	local w, r = riderWorld()
	local W = r.W
	local UI = W.UI
	W.drivers = {}
	W.Bounty = { Mine = function() return nil end, Demand = function() return {} end }
	W.db.rides, W.db.seenDrivers = {}, { ["mia runner"] = { name = MIA, at = r.env.time() - 11 * 3600 } }
	W.DriverBeacon = function() return { dest = "Orgrimmar", destShown = "Orgrimmar", price = 5000, state = "open", service = "Anita's Rides", team = 1, seats = 0, queue = 0 } end
	local s = show(w, r, "home")
	local e = parts(r.env)(s)
	ok(H.visible(e.page), "the empty state")
	eq(e.title:GetText(), "You're open as a driver", "the title")
	ok(H.visible(e.own) and e.own.label:GetText() == "Orgrimmar · 50s · open", "what riders see: " .. tostring(e.own.label:GetText()))
	local line = e.line:GetText()
	ok(line:find("Riders see you in Orgrimmar for 50s", 1, true), "the line: " .. line)
	ok(not line:find("last saw", 1, true) and not line:find("Last driver", 1, true), "no 'last saw a driver'")
	ok(not H.visible(e.ping) and not H.visible(e.watch) and not H.visible(e.bountyGo), "no ping, bell or bounty")
	ok(e.own.wuberTip, "a tooltip")
	-- a tap goes to the Drive tab
	local went
	UI.SelectTab = function(name) went = name return true end
	e.own:Click()
	eq(went, "Drive", "tap -> Drive tab")
	-- paused
	W.DriverBeacon = function() return { dest = "Orgrimmar", price = 5000, state = "paused", service = "A", team = 1, seats = 0, queue = 0 } end
	UI.Refresh(true)
	w:advance(1)
	eq(e.title:GetText(), "You're paused as a driver", "paused")
	-- another driver listed too: a chip, the list, never a card for yourself
	W.DriverBeacon = function() return { dest = "Orgrimmar", destShown = "Orgrimmar", price = 5000, state = "open", service = "A", team = 1, seats = 0, queue = 0 } end
	W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(e.page), "not the empty state")
	local own = s.parts.own
	ok(H.visible(own) and own.title:GetText() == "You're open as a driver" and own.sub:GetText() == "Orgrimmar · 50s · open", "the row: " .. tostring(own.title:GetText()) .. " / " .. tostring(own.sub:GetText()))
	ok(own.wuberTip, "the row's tooltip")
	went = nil
	own:Click()
	eq(went, "Drive", "the row -> Drive")
	local n = 0
	for _, c in pairs(UI.state.cards) do if c.key then n = n + 1 end end
	eq(n, 1, "one card: Mia's, never you")
	-- not driving: nothing
	W.DriverBeacon = function() return nil end
	UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(own), "no row when not driving")
	clean(w)
end)

local function inRealWords(fn) return function() return dofile(T.dir .. "/v3_riderparts/realwords.lua")(T, fn) end end
-- (3.0.0: at the letters' real width, as the game draws them; the fake one is wider, and the cards no longer give up their air)
test("r19 c: F3 - folded Confirm with the flight card and a danger warning: both, how-you-pay and Request all show, no overlap, and About's words are kept", inRealWords(function()
	local check = dofile(T.dir .. "/lib/listfade.lua")(H)
	local w, r = riderWorld()
	local W = r.W
	local UI = W.UI
	W.db.rides = {}
	UI.DangerOf = function() return 2, 30 end
	UI.DangerLine = function(_, _, who) return "Danger at the landing spot", "Mia's crew fought enemy players 3 min ago. You may land in a fight." end
	local s = show(w, r, "confirm", "mia runner")
	ok(not UI.Fold.IsUnfolded(), "folded")
	ok(H.visible(s.dial), "the flight card shows")
	Fit.expect(T, r, s.column, { kinds = { "inside", "truncated" } })
	ok(H.visible(s.danger) and s.danger.head:GetText() == "Danger at the landing spot" and s.danger.body:GetText():find("fought enemy players"), "danger words kept")
	-- (3.0.0: with no room for its card, "About this driver" is in the tooltip of the driver's card)
	ok(H.visible(s.about) or s.card.wuberTip.text(s.card):find("Your first ride with Mia", 1, true), "About this driver is lost: " .. texts(r))
	ok(H.visible(s.pay), "the how-you-pay row: " .. texts(r))
	ok(H.visible(s.request), "Request")
	local blocks = { s.dial, s.card, s.danger, s.pay, s.request }
	if H.visible(s.about) then blocks[#blocks + 1] = s.about end
	for i = 1, #blocks do
		for j = i + 1, #blocks do
			local p, q = R(blocks[i]), R(blocks[j])
			ok(p.b >= q.b + q.h - 0.5 or q.b >= p.b + p.h - 0.5, "blocks " .. i .. " and " .. j .. " overlap")
		end
	end
	eq(#check(r, "confirm folded squeezed"), 0, "nothing cut: " .. table.concat(check(r, "confirm folded squeezed"), "; "))
	clean(w)
end))

test("r19 c: F3 - T.AlertCard default is unchanged; SetCompact(true/false) round-trips", function()
	local w, r = riderWorld()
	local T2 = r.W.Theme
	local card = T2.AlertCard(UIParent, 300, 64)
	eq(card:GetHeight(), 64, "default height")
	card:SetCompact(true)
	eq(card:GetHeight(), 50, "compact height")
	card:SetCompact(false)
	eq(card:GetHeight(), 64, "back to full")
	ok(card.ring:IsShown(), "ring back")
	clean(w)
end)

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------

test("r8 c: settings - the new rows (flight offers, wide pages, reset; the split rule and casters' part moved to the Crew page, what riders want is typed)", function()
	local w = newWorld()
	local r = T.driver(w, "Anita Lift", {})
	w:advance(15)
	local wide, reset
	r.W.UI.WindowWide = function(on) wide = on r.W.db.fold = { v = 1, pages = {}, narrow = not on } end
	r.W.UI.Fold = r.W.UI.Fold or {}
	local oldReset = r.W.UI.Fold.Reset
	r.W.UI.Fold.Reset = function() reset = true end
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.OpenSettings()
	w:advance(1)
	local c = r.W.UI.settings.controls
	for _, key in ipairs({ "flightOffers", "foldWide", "foldReset" }) do
		ok(c[key], "control " .. key)
	end
	for _, label in ipairs({ "Flight offers", "Wide pages" }) do
		ok(#r:findText(label, true, true) > 0, label)
	end
	for _, key in ipairs({ "drive.cutRule", "drive.cutCaster" }) do
		ok(not c[key], key .. ": no longer a Settings row")
	end
	ok(c.flightOffers.on, "the offers are on by default")
	c.flightOffers:Click()
	w:advance(0.5)
	eq(r.W.db.birdTip, false, "off saves the flight master tip")
	eq(r.W.db.flightOffers, false, "off saves the offers")
	c.foldWide.buttons[2]:Click()
	w:advance(0.5)
	eq(wide, false, "Always narrow: UI.WindowWide(false)")
	c.foldWide.buttons[1]:Click()
	w:advance(0.5)
	eq(wide, true, "Auto: UI.WindowWide(true)")
	local DR = r.W.Drive
	c.foldReset:Click()
	w:advance(0.5)
	ok(reset, "UI.Fold.Reset called")
	eq(DR.Opt("watchBounty"), true, "what riders want: on by default (a typed command now)")
	r.W.UI.Fold.Reset = oldReset
	clean(w)
end)

---------------------------------------------------------------------------
-- Unfolded pages (2.9 page tests)
---------------------------------------------------------------------------

-- a rider on a wide screen (1920 x 1080), every page free to unfold; the pages' starting
-- choices can be given ("closed" keeps one folded until the button is clicked)
local function wideWorld(pages)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	r.W.FlightCost = function() return 2300, 1 end
	r.W.TravelSaved = function() return 540 end
	-- past the first-open tips (the Fold keeps every page folded while they run)
	r.W.db.coach = true
	r.W.db.fold = { v = 1, pages = pages or {}, narrow = false }
	r.W.UI.Toggle(true)
	w:advance(3)
	-- (the window's first open starts the driver list afresh: Mia comes after it)
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	w:addBot(MIA)
	r.W.Fire("DRIVERS")
	w:advance(0.5)
	return w, r
end

local function same(a, b, what)
	ok(math.abs(a.l - b.l) < 0.5 and math.abs(a.b - b.b) < 0.5 and math.abs(a.w - b.w) < 0.5 and math.abs(a.h - b.h) < 0.5,
		what .. string.format(": %.1f,%.1f %.1fx%.1f vs %.1f,%.1f %.1fx%.1f", a.l, a.b, a.w, a.h, b.l, b.b, b.w, b.h))
end

-- screen units per window unit (the window's scale), and the side pane's left edge on screen
local function unit(r) return R(r.env.WuberFrame).w / r.env.WuberFrame:GetWidth() end
local function sideLeft(r) return R(r.env.WuberFrame).l + 360 * unit(r) end
local function errs(w, r)
	return " [errors: " .. table.concat(w.errors or {}, " / ") .. ((r and r.W.lastError) and (" / last: " .. r.W.lastError) or "") .. "]"
end

-- the left (primary) pane of the window: x from its left edge to 360
local function inLeft(r, f)
	local win = R(r.env.WuberFrame)
	local a = R(f)
	return a.l >= win.l - 0.5 and a.l + a.w <= sideLeft(r) + 0.5
end

local function toggleTwice(w, UI)
	UI.Fold.Toggle() w:advance(1)
	UI.Fold.Toggle() w:advance(1)
end

test("r8 c: unfolded ride - drivers left from y 16, Home's map in the side pane under Here/World; folds back exactly", function()
	local w, r = wideWorld({ ride = "closed" })
	local UI = r.W.UI
	local s = show(w, r, "home")
	eq(UI.Fold.Page(), "ride", "the ride page")
	ok(not UI.Fold.IsUnfolded(), "folded (its choice)")
	local clipF = R(s.clip) -- (3.0.0: folded, the drivers have the whole page and there is no map strip over them)
	ok(not (s.map and H.visible(s.map)), "no map strip folded")
	local win = R(r.env.WuberFrame)
	UI.Fold.Toggle()
	w:advance(1)
	ok(UI.Fold.IsUnfolded(), "unfolded")
	eq(r.env.WuberFrame:GetWidth(), 720, "720 wide")
	ok(s.holder and s.map:GetParent() == s.holder, "Home's map is in the side pane" .. errs(w, r))
	-- (3.0.0: the map lies on a card of its own in the pane, with the page's own margin at the window's edge)
	local mapR, u = R(s.map), unit(r)
	local left, right = (mapR.l - sideLeft(r)) / u, (win.l + R(r.env.WuberFrame).w - mapR.l - mapR.w) / u
	ok(left >= 0 and left <= 24 and right >= 8 and right <= 24, ("the map stands clear in its pane: %.1f and %.1f beside it"):format(left, right))
	ok(s.map:GetWidth() >= 328 and s.map:GetHeight() >= 450, ("the map fills the pane: %.0f x %.0f"):format(s.map:GetWidth(), s.map:GetHeight()))
	ok(R(s.map).l >= sideLeft(r) - 0.5, "on the right")
	local top = ((win.b + win.h) - (R(s.header).b + R(s.header).h)) / unit(r)
	ok(top >= 8 and top <= 60, "the heading at the top of the page, no top bar: " .. top)
	ok(#r:findText("^Here$") > 0 and #r:findText("^World$") > 0, "the Here/World control: " .. texts(r))
	ok(inLeft(r, s.search) and inLeft(r, s.clip), "the search and the list stay left")
	-- back: exactly as before
	UI.Fold.Toggle()
	w:advance(1)
	ok(not UI.Fold.IsUnfolded() and not H.visible(s.map), "the map is gone with its pane")
	same(R(s.clip), clipF, "the list's rect")
	-- no new frames the second time (2.9 item 9)
	toggleTwice(w, UI)
	local n = #r.widgets
	toggleTwice(w, UI)
	eq(#r.widgets, n, "no new frames on the second unfold and fold")
	clean(w)
end)

test("r8 c: unfolded confirm - the map and About this driver right, Request left; the big dial with the pill; Finding keeps the map", function()
	local w, r = wideWorld()
	local UI = r.W.UI
	r.W.DestHere = function() return "Orgrimmar", { name = "Orgrimmar", kind = "city" } end
	r.W.db.rides = { { at = 1, driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000 } }
	local s = show(w, r, "confirm", "mia runner")
	eq(UI.Fold.Page(), "confirm", "the confirm page")
	ok(UI.Fold.IsUnfolded(), "unfolded by itself")
	local side = r.W.Mod("UI.Rider.Confirm").side
	ok(side.holder and s.map:GetParent() == side.holder, "Confirm's map in the side pane")
	-- (2.3.2, I29) About this driver never over the map; the ride count stands under the driver, so About leaves it out
	-- (3.0.0: beside the flight card its words are in the tooltip of the driver's card)
	local function about() return H.visible(s.about) and s.about.sub:GetText() or tostring(s.card.wuberTip.text(s.card)):match("\n\n(.*)$") end
	ok(not H.visible(s.about) or inLeft(r, s.about), "About this driver left, not over the map")
	ok(H.visible(s.again) and s.again.label:GetText() == "2nd ride with Mia", "rides with you, under the driver")
	eq(about(), "No clickers needed", "no fare line with fewer than 3 drivers")
	ok(H.visible(r.env.WuberRequestButton) and inLeft(r, r.env.WuberRequestButton) and inLeft(r, s.request), "Request stays left")
	ok(inLeft(r, s.card) and inLeft(r, s.column), "the booking page left")
	-- (round 9, S9) the line stays under the verdict as folded (no separate pill); one header row
	-- (back + route); no grab handle in two panes
	ok(s.dial:GetHeight() > 0, "the dial has height")
	Fit.expect(T, r, s.dial, { kinds = { "inside", "truncated" } })
	ok(has(r, "Net " .. G("27" .. SI) .. " vs flying", true) and not has(r, "9 min faster", true) and has(r, "Summon wins by about 9 min", true), "the line under the verdict: " .. texts(r))
	ok(inside(R(s.dial.line), R(s.dial)), "the line inside the dial")
	ok(apart(R(s.dial.line), R(s.dial.verdict)), "under the verdict, apart")
	local rb, rr = R(s.back), R(s.route)
	ok(math.abs((rb.b + rb.h / 2) - (rr.b + rr.h / 2)) < 0.5 and rr.l >= rb.l + rb.w, "back and route on one row")
	ok(R(s.title).b + R(s.title).h <= rb.b + 0.5, "the page under the header row")
	local blocks = { s.dial, s.card }
	for i, f in ipairs(blocks) do
		ok(R(f).b >= R(s.request).b + R(s.request).h - 0.5, "block " .. i .. " above Request")
	end
	-- three drivers to Undercity: the fare against the usual
	local t0 = r.env.GetTime()
	r.W.drivers["bea"] = { name = "Bea", key = "bea", dest = "Undercity", price = 7000, state = "open", team = 3, service = "Bea", heard = t0 }
	r.W.drivers["cal"] = { name = "Cal", key = "cal", dest = "Undercity", price = 6000, state = "open", team = 3, service = "Cal", heard = t0 }
	r.W.Fire("DRIVERS")
	UI.Refresh(true)
	w:advance(1)
	eq(about(), "10s under the usual 60s to Undercity\nNo clickers needed", "fare vs the usual")
	-- Finding: the map stays on the right
	withRide(w, r, "requesting")
	local fnd = show(w, r, "finding")
	eq(UI.Fold.Page(), "confirm", "Finding is the confirm page")
	-- (Orgrimmar to Undercity crosses the sea: World shows; Here is the docked map)
	local wmv = r.W.Mod("UI.Rider.WorldMap").cache.maps[side.holder]
	ok(UI.Fold.IsUnfolded() and s.map:GetParent() == side.holder and (H.visible(s.map) or (wmv and wmv.view and wmv.view:IsVisible())), "the map stays")
	ok(H.visible(fnd.cancel) and inLeft(r, fnd.cancel), "Cancel left")
	-- back to folded: the strip map under the sheet, the dial 88
	r.W.ride = nil
	r.W.Fire("RIDE")
	show(w, r, "confirm", "mia runner")
	UI.Fold.Toggle()
	w:advance(1)
	ok(not UI.Fold.IsUnfolded() and not H.visible(s.map), "the map is gone with its pane") -- (3.0.0: the narrow page has none)
	ok(s.dial:GetHeight() > 0, "the folded dial has height")
	Fit.expect(T, r, s.dial, { kinds = { "inside", "truncated" } })
	toggleTwice(w, UI)
	local n = #r.widgets
	toggleTwice(w, UI)
	eq(#r.widgets, n, "no new frames the second time")
	clean(w)
end)

-- (3.0.0: at the letters' real width, as the game draws them; the fake one is wider)
test("r19 c: F3 - About this driver steps aside for a full page and comes back with the room, folded and unfolded", inRealWords(function()
	local w, r = wideWorld()
	local UI = r.W.UI
	r.W.db.rides = {}
	local danger, fly = r.W.UI.DangerOf, r.W.TravelSaved
	UI.DangerOf = function() return 2, 30 end
	UI.DangerLine = function() return "Danger at the landing spot", "Mia's crew fought enemy players 3 min ago. You may land in a fight." end
	local s = show(w, r, "confirm", "mia runner")
	for _, how in ipairs({ "unfolded", "folded" }) do
		eq(UI.Fold.IsUnfolded(), how == "unfolded", how)
		ok(not H.visible(s.about), how .. ": no room for About")
		UI.DangerOf, UI.DangerLine = function() return 0, nil end, function() return nil end
		r.W.TravelSaved, r.W.FlightCost = function() end, function() end
		UI.Refresh(true)
		w:advance(1)
		ok(H.visible(s.about), how .. ": About is back: " .. texts(r))
		local gap = R(s.about.title).b - R(s.about.sub).b - R(s.about.sub).h
		ok(gap >= -2 and gap < 12, how .. ": its words right under its heading: " .. gap)
		UI.DangerOf, UI.DangerLine = function() return 2, 30 end, function() return "Danger at the landing spot", "Mia's crew fought enemy players 3 min ago. You may land in a fight." end
		r.W.TravelSaved, r.W.FlightCost = fly, function() return 2300, 1 end
		if how == "unfolded" then UI.Fold.Toggle() end
		UI.Refresh(true)
		w:advance(1)
	end
	UI.DangerOf = danger
	clean(w)
end))

---------------------------------------------------------------------------
-- Two clients over the real wire: what the rider sees
---------------------------------------------------------------------------

local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function online(c)
	if c.netOnly then ok(c.W.SetDriving(true) ~= false, "online") else ok(c.W.Driver.SetOnline(true) ~= false, "online") end
	c.world:advance(3)
end

-- Wuber on 2.3.0, the window folded and open
local function appRider(w, opts)
	local r = T.rider(w, TESTCHAR, opts or {})
	r.W.VERSION = "2.3.0"
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	return r
end

local function openApp(w, r)
	r.W.UI.Toggle(true)
	w:advance(3)
end

test("r8 c: unfolded Wrapped - the slide on the left, the month as a list on the right; a row shows its slide", function()
	local w, r = wideWorld()
	local W = r.W
	local env = r.env
	local realDate = env.date
	env.date = function(fmt, t)
		if fmt == "*t" and t == nil then return { year = 2026, month = 11, day = 3, hour = 12, min = 0, sec = 0, wday = 3 } end
		return realDate(fmt, t)
	end
	W.db.rides = {}
	for i = 1, 4 do
		W.db.rides[i] = { at = os.time({ year = 2026, month = 10, day = i, hour = 12, min = 0, sec = 0 }), dest = "Undercity",
			driver = MIA, driverKey = "mia runner", price = 5000, saved = 600 }
	end
	W.RebuildTotals()
	W.UI.SelectTab("Trips")
	w:advance(1.5)
	ok(W.UI.Fold.IsUnfolded(), "trips unfolded")
	local WR = W.Mod("UI.Rider.Wrapped")
	ok(H.visible(W.UI.trips.wrapCard), "the Wrapped card (in the side pane)")
	ok(R(W.UI.trips.wrapCard).l >= sideLeft(r) - 0.5, "on the right")
	ok(WR.Open(2026, 10), "the story opens")
	w:advance(0.5)
	local st, sum = WR.Story(), WR.Summary()
	ok(H.visible(st) and inLeft(r, st), "the slide on the left")
	ok(sum and H.visible(sum), "the month list on the right")
	ok(R(sum).l >= sideLeft(r) - 0.5, "in the side pane")
	eq(sum.rows[1].title.wuberText, "4 summons", "row 1")
	ok(#r:findText("in short", false, true) > 0, "its head: " .. texts(r))
	sum.rows[3]:Click()
	w:advance(0.5)
	eq(st.index, 3, "a row shows its slide")
	WR.Close()
	w:advance(0.5)
	ok(not H.visible(sum), "closing the story hides the list")
	-- folded: no list
	WR.Open(2026, 10)
	W.UI.Fold.Toggle()
	w:advance(1)
	ok(not W.UI.Fold.IsUnfolded() and not H.visible(sum), "folded: the slide only")
	WR.Close()
	clean(w)
end)

---------------------------------------------------------------------------
-- The app opens on the pay screen (the author's test 18 Nov #1: "Wuber didn't open for the passenger
-- when he got there"): arrived with a fare due, once per ride; not when paid or free; not in
-- combat (after it); an open window is left alone; the driver's trade opens it too.
---------------------------------------------------------------------------

local function shown(r) return r.W.UI.IsShown() == true end

test("r8 c: pay open - not when paid or free; in combat it waits for combat to end", function()
	local w, r = riderWorld()
	withRide(w, r, "arrived", { price = 0 })
	w:advance(1.5)
	ok(not shown(r), "nothing due: closed")
	withRide(w, r, "arrived", { id = "r8p", paid = true })
	w:advance(1.5)
	ok(not shown(r), "paid: closed")
	-- combat
	w:enterCombat(r)
	withRide(w, r, "arrived", { id = "r8c" })
	w:advance(2)
	ok(not shown(r), "not in combat")
	w:leaveCombat(r)
	w:advance(1.5)
	ok(shown(r), "after combat it opens")
	eq(r.W.UI.state.screen, "found", "on the pay screen")
	eq(#w.errors, 0, "no errors")
	clean(w)
end)

test("r8 c: pay open - an open window is left alone; the driver's trade opens it, a stranger's doesn't", function()
	local w, r = riderWorld()
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.SelectTab("Trips")
	w:advance(1)
	withRide(w, r, "arrived")
	w:advance(1.5)
	eq(r.W.UI.state.tab, "Trips", "the player's tab stays")
	-- closed, then the driver opens a trade
	r.W.UI.Toggle(false)
	w:advance(1.5)
	local stranger = w:addClient("Sam Stranger", { spot = "Orgrimmar", class = "MAGE" })
	local mia = w:addClient(MIA, { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)
	r.W.ride.state = "arrived"
	r.env.TradeFrame:Show()
	ok(w:openTrade(stranger, r), "a stranger's trade")
	w:advance(1)
	ok(not shown(r), "a stranger's trade doesn't open the app")
	w:tradeCancel(r)
	r.env.TradeFrame:Show()
	w:advance(0.5)
	ok(w:openTrade(mia, r), "the driver's trade")
	w:advance(1)
	ok(shown(r), "the driver's trade opens the app")
	eq(r.W.UI.state.tab, "Ride", "on the Ride tab")
	ok(r.W.UI.state.screen == "found", "the pay screen")
	clean(w)
end)

test("r8 c: unfolded maps keep their layers above the canvas (rider dot, place pill, pins); folded again too", function()
	local w, r = wideWorld()
	local W = r.W
	ok(W.UI.Fold.IsUnfolded(), "ride unfolded")
	local m = W.UI.state.screens.home.map
	local function above(mm, what)
		local c = mm.canvas:GetFrameLevel()
		ok(mm.dots:GetFrameLevel() > c, what .. ": dots " .. mm.dots:GetFrameLevel() .. ", canvas " .. c)
		ok(not mm.shade, what .. ": no dark band over the map (3.0.0)")
	end
	above(m, "ride unfolded")
	W.UI.Show("confirm", "mia runner")
	w:advance(1.5)
	local cm = W.UI.state.screens.confirm.map
	above(cm, "confirm unfolded")
	W.UI.Fold.Toggle()
	w:advance(1.5)
	ok(not W.UI.Fold.IsUnfolded(), "folded")
	above(cm, "confirm folded")
	W.UI.Show("home")
	w:advance(1.5)
	above(m, "ride folded")
	eq(#w.errors, 0, "no errors")
	clean(w)
end)

test("r8 c: Via - a route across continents is a crossing before any price is known; the side map shows World and the route", function()
	local w, r = wideWorld()
	local W = r.W
	local Booking = W.Mod("UI.Rider.Booking")
	-- no learned price (FlightCost says nothing of a boat); the route's ends: Orgrimmar (Kalimdor) -> Undercity
	W.FlightCost = function() return nil end
	W.FlightRoute = function(_, to) if to == "Undercity" then return { 23, 11 } end return { 23, 25 } end
	W.TravelSaved = function() return 540 end
	eq(Booking.Via("Undercity"), "zeppelin", "two continents, Horde flight masters: zeppelin")
	eq(Booking.Via("Crossroads"), nil, "one continent: no crossing")
	-- (round 26, item 4) the route decides the word, so the boat case is a route over a boat (Ratchet - Booty Bay)
	local zepRoute = W.FlightRoute
	W.FlightRoute = function() return { 80, 18 } end
	W.TravelSaved = function() return 540, "by boat" end
	eq(Booking.Via("Undercity"), "boat", "the travel estimate says boat")
	W.FlightRoute = zepRoute
	W.TravelSaved = function() return 540 end
	-- no route known: no crossing
	local route = W.FlightRoute
	W.FlightRoute = function() return nil end
	local pair = W.FLY and W.FLY.Pair
	if W.FLY then W.FLY.Pair = function() return nil end end
	eq(Booking.Via("Undercity"), nil, "no route: nil")
	W.FlightRoute = route
	if W.FLY then W.FLY.Pair = pair end
	-- the unfolded Confirm opens World with the route to Undercity
	W.UI.Show("confirm", "mia runner")
	w:advance(1.5)
	ok(W.UI.Fold.IsUnfolded(), "confirm unfolded")
	local CM = W.Mod("UI.Rider.Confirm")
	local wm = W.Mod("UI.Rider.WorldMap").cache.maps[CM.side.holder]
	ok(wm, "the side pane's world map")
	eq(wm.mode, "world", "World across the sea")
	eq(wm.route and wm.route.to, "Undercity", "the route to Undercity")
	eq(#w.errors, 0, "no errors")
	clean(w)
end)
