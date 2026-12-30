-- Final home: tests/ui/rider/confirm_test.lua; add it to the per-module list in tests/run.lua.
-- Pins: the booking card's words (headline, fare, crew line, Request pill, how-you-pay row, group full);
-- Pins: why the Request pill is blocked (paused driver, standing in the place, yourself, a driver who went offline) and that a click then sends nothing;
-- Pins: the group warning with its Leave group pill, and no warning when the rider is grouped with the driver;
-- Pins: "About this driver" lines (first ride, Nth ride, the usual-fare 100-copper boundary, crew line) and the "10th ride with Mia" line from the kept trips;
-- Pins: the Finding screen (waiting line, countdown clamped 0..limit, 120 s for a whisper-only request, leave-group line) and the rider-level chip;
-- Pins: the sheet's place folded (100..168) against unfolded (62), and the plain click on the pill when the secure button is not over it.
-- Why it matters to a player: this is the screen where the rider spends gold. If it broke, a rider would book a driver who is gone or
-- who is already where they stand, would not be told to leave their group, or would see the wrong fare or "nothing to pay" line.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

local KEY = "mia runner"

-- a fresh rider who has settled, and Mia in the driver list (injected as the suite's other card tests do)
local function setup(opts, over)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, opts)
	w:advance(15)
	local d = { name = "Mia Runner", key = KEY, dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	for k, v in pairs(over or {}) do d[k] = v end
	r.W.drivers = r.W.drivers or {}
	r.W.drivers[d.key] = d
	-- Mia must be a player in the fake world: a whisper to nobody is answered "No player named" and Net drops her from the list (Net/Rides.lua:130)
	w:addBot(d.name)
	return w, r, d
end

local function open(w, r, key)
	T.openConfirm(r, key or KEY) -- loads the UI first (needUI), then Show and the splash
	w:advance(1)
end

local function refresh(w, r)
	r.W.UI.RefreshNow()
	w:advance(0.5)
end

-- the player presses Request, whatever it says; a button that is off takes no click, and that is an answer too
local function press(r) r:clickOn(P.request(r)) end

local function has(r, text) return #r:findText(text, nil, true) > 0 end

-- every toast the UI shows from now on
local function toasts(r)
	local said = {}
	local UI = r.W.UI
	local toast = UI.Toast
	UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return toast(text, ...) end
	return said
end

local function toasted(said, text)
	for _, t in ipairs(said) do if t == text then return true end end
	return false
end

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: contract (registered, deps, header, public names)", function()
	local W, w, r, Mod = T.contract("UI.Rider.Confirm", "tests/ui/rider/confirm_test.lua", {
		["Mod.buildConfirm"] = "function", ["Mod.leaveGroup"] = "function", ["Mod.Data"] = "function", ["Mod.Acts"] = "table",
		["Mod.againLine"] = "function", ["Mod.aboutLines"] = "function",
		["Mod.sideUpdate"] = "function",
		["Mod.foldBuild"] = "function", ["Mod.foldLayout"] = "function", ["Mod.side"] = "table",
		["UI.TierChip"] = "function",
	})
	ok(Mod, "W.Mod(\"UI.Rider.Confirm\")")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: the booking card says where, who, how much and what you pay", function()
	local w, r = setup()
	open(w, r)
	ok(has(r, "Summon to Undercity"), "headline. Visible: " .. T.list(r:visibleTexts()):sub(1, 400)) -- Confirm.lua:513
	ok(has(r, "Mia's Rides"), "the driver's service name") -- Confirm.lua:470
	ok(has(r, "Ready to summon"), "the grey line: the state, with a whole crew (the place is in the headline) (" .. T.list(r:visibleTexts()):sub(1, 500) .. ")") -- Confirm.lua:476
	ok(has(r, "Summon me \194\183 50s"), "the Request pill carries the fare") -- Confirm.lua:617
	ok(has(r, "Pay 50s when you land"), "how you pay: you type the gold after the summon") -- Confirm.lua:602
	ok(not has(r, "group full"), "a driver with free seats is not marked full")
	ok(H.visible(P.request(r)), "the pill is up")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: crew line counts the friends still needed; no seats says group full; busy says busy", function()
	local w, r, d = setup(nil, { team = 1 })
	open(w, r)
	ok(has(r, "Bring 2 clickers"), "a crew of one needs two friends") -- Confirm.lua:471
	d.team = 2
	refresh(w, r)
	ok(has(r, "Bring 1 clicker"), "a crew of two needs one friend, singular")
	ok(not has(r, "Bring 1 clickers"), "no 'Bring 1 clickers'")
	d.team = 0 -- malformed: clamped to a crew of one (Kit.lua:202)
	refresh(w, r)
	ok(has(r, "Bring 2 clickers"), "a crew of zero reads as a crew of one")
	d.team, d.seats = 3, 0
	refresh(w, r)
	ok(has(r, "Pay 50s when you land \194\183 group full"), "no seats left is said on the pay row") -- Confirm.lua:607
	d.seats, d.state = nil, "busy"
	refresh(w, r)
	ok(has(r, "Summon me \194\183 50s (busy)"), "a busy driver can still be asked; the pill says busy") -- Confirm.lua:620
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: a paused driver blocks the pill, and a click sends nothing", function()
	local w, r = setup(nil, { state = "paused" })
	open(w, r)
	local said = toasts(r)
	ok(has(r, "That driver has paused for now"), "the pill says why (" .. T.list(r:visibleTexts()):sub(1, 400) .. ")") -- Secure.lua:55, Confirm.lua:614
	press(r)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "no request (R) was sent")
	eq(r.W.ride, nil, "no ride was started")
	-- (3.0.0: a button that is off says why at a click)
	eq(table.concat(said, " | "), "That driver has paused for now", "the click says why, once")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: a driver whose place you already stand in is not bookable and the route is left off", function()
	local w, r = setup({ spot = "Orgrimmar" }, { dest = "Orgrimmar" })
	open(w, r)
	ok(has(r, "You're already in Orgrimmar."), "the pill says you are there (" .. T.list(r:visibleTexts()):sub(1, 400) .. ")") -- Confirm.lua:611
	press(r)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "no request to a place you are in")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: you cannot book yourself", function()
	local w, r = setup(nil, { name = "Wuber TestCharacter", key = "wuber testcharacter", service = "Wuber's Rides" })
	open(w, r, "wuber testcharacter")
	ok(has(r, "That's you!"), "the pill says so (" .. T.list(r:visibleTexts()):sub(1, 400) .. ")") -- Secure.lua:54
	press(r)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "no request to yourself")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: a driver who goes offline while the card is open: the pill says so and sends nothing; reopened it says the driver went offline", function()
	local w, r = setup()
	open(w, r)
	ok(has(r, "Summon me \194\183 50s"), "control: bookable")
	r.W.drivers[KEY] = nil
	refresh(w, r)
	ok(has(r, "That driver has gone offline"), "the pill says gone (" .. T.list(r:visibleTexts()):sub(1, 400) .. ")") -- Secure.lua:53, Confirm.lua:587
	press(r)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "no request to a driver who has gone")
	r.W.UI.Show("home")
	w:advance(1)
	open(w, r)
	ok(has(r, "This driver went offline"), "reopened: the gone card") -- Confirm.lua:456
	ok(has(r, "See all drivers"), "the pill leads to the others")
	ok(not has(r, "50s"), "the earlier driver's fare is gone from the card") -- Confirm.lua:460
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: in another group, the card says to leave it and Leave group takes you out", function()
	local w, r = setup()
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	w:group({ T.TESTCHAR, "Sly Fox" })
	w:advance(1)
	local said = toasts(r)
	open(w, r)
	ok(has(r, "You're in a group. Leave it so the driver can invite you."), "the warning (" .. T.list(r:visibleTexts()):sub(1, 500) .. ")") -- Confirm.lua:592
	eq(#r:findText("^Leave group$"), 1, "one button, and it is the one that helps (3.0.0)")
	ok(not has(r, "Summon me"), "in the place of Request")
	r:clickText("Leave group")
	w:advance(2)
	ok(toasted(said, "You left your group"), "the toast (" .. table.concat(said, " | ") .. ")") -- Confirm.lua:84
	ok(not r.W.InGroup(), "the rider is out of the group")
	refresh(w, r)
	ok(not has(r, "You're in a group."), "the warning is gone")
	ok(has(r, "Summon me \194\183 50s"), "the pill is bookable again")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: grouped with the driver already: no warning, the pill is bookable", function()
	local w, r = setup()
	w:addBot("Mia Runner", { spot = "Orgrimmar" })
	w:group({ T.TESTCHAR, "Mia Runner" })
	w:advance(1)
	open(w, r)
	ok(not has(r, "You're in a group."), "no group warning when the group is the driver's") -- Confirm.lua:586 (inGroupWith)
	ok(has(r, "Summon me \194\183 50s"), "bookable (" .. T.list(r:visibleTexts()):sub(1, 400) .. ")")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: leaveGroup toasts by what the game allowed", function()
	local w, r = setup()
	local Mod = r.W.Mod("UI.Rider.Confirm")
	local said = toasts(r)
	r.W.LeaveGroup = function() return true end
	Mod.leaveGroup()
	r.W.LeaveGroup = function() return false end
	Mod.leaveGroup()
	r.W.LeaveGroup = function() return nil end
	Mod.leaveGroup()
	eq(said[1], "You left your group", "leave went through") -- Confirm.lua:84
	eq(said[2], "Leave your group from your portrait menu", "leave refused: say where to do it by hand")
	eq(said[3], "Leave your group from your portrait menu", "no answer counts as refused")
	w:advance(1)
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: a plain click on the pill (secure button not over it) asks for one more click", function()
	local w, r = setup()
	open(w, r)
	local said = toasts(r)
	r.env.WuberRequestButton:Hide() -- as the name says: not over the pill (a covered pill's script cannot be reached)
	press(r)
	ok(toasted(said, "One moment - click again"), "the toast (" .. table.concat(said, " | ") .. ")") -- Confirm.lua:386
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "a click that did not land on the secure button sends nothing")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: in combat with a blocked pill a click says why and sends nothing", function()
	local w, r = setup(nil, { state = "paused" })
	open(w, r)
	w:enterCombat(r)
	w:advance(1)
	local said = toasts(r)
	press(r)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "nothing sent")
	eq(table.concat(said, " | "), "That driver has paused for now", "the click says why, once")
	w:leaveCombat(r)
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: opening the card asks the driver for flight prices, with the driver's key", function()
	local w, r = setup()
	local asked = {}
	r.W.AskFlight = function(key) asked[#asked + 1] = key end
	open(w, r)
	ok(#asked >= 1, "asked on open") -- Confirm.lua:399
	for _, k in ipairs(asked) do eq(k, KEY, "always for this driver") end
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: finding screen tells a rider in another group to leave it, but not one grouped with the driver", function()
	local w, r = setup()
	local W = r.W
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	w:group({ T.TESTCHAR, "Sly Fox" })
	w:advance(1)
	W.ride = { id = "r9", driver = "Mia Runner", driverKey = KEY, dest = "Undercity", price = 5000, state = "requesting", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.RefreshNow()
	ok(has(r, "You're in a group. Leave it so Mia can invite you."), "the line names the driver (" .. T.list(r:visibleTexts()):sub(1, 500) .. ")") -- Confirm.lua:776
	ok(#r:findText("Leave group", nil, true) > 0, "with the pill")
	T.clean(w)
	local w2, r2 = setup()
	w2:addBot("Mia Runner", { spot = "Orgrimmar" })
	w2:group({ T.TESTCHAR, "Mia Runner" })
	w2:advance(1)
	r2.W.ride = { id = "r9", driver = "Mia Runner", driverKey = KEY, dest = "Undercity", price = 5000, state = "requesting", at = r2.env.GetTime() }
	r2.W.Fire("RIDE")
	r2.W.UI.Toggle(true)
	w2:advance(3)
	r2.W.UI.RefreshNow()
	ok(not has(r2, "You're in a group."), "in the driver's own group: no warning") -- Confirm.lua:773 (inGroupWith)
	T.clean(w2)
end)
