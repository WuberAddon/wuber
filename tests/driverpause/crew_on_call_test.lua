-- (2.6.2) "Open with my crew on call" (DR.Opt("crewOnCall"), off by default): a driver whose clickers are
-- friends nearby can open without two clickers in the group. Riders see the driver as busy ("crew on call: a short
-- extra wait"), never open; summons are held until two clickers are in the group; the Drive screen names whom to
-- invite; Last ride still wins; CFG field 13 carries "2" (or "3" with
-- clickersOffline) so 2.5.1-2.6.1 crew windows read it as off.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Rider"
local SPOT = "Undercity"
local LABEL = "Open with my crew on call"
local NEED_CREW_TIP = "Save two crew members in Crew first."
local INVITE_LINE = "Crew on call: invite Bea Jones, Cal Brown when a rider is waiting."
local CHIP_TEXT = "Busy · crew on call: a short extra wait"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function setup(opts)
	opts = opts or {}
	local crew = opts.crew
	if crew == nil then
		crew = { { name = BEA, role = "lock", app = false }, { name = CAL, role = "lock", app = false } }
	end
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", crewRule = true, saved = { Wuber = { coach = true, chars = chars } } })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "WARLOCK" }) end
	local b
	if opts.withCrewClient then
		b = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", crewRule = true, saved = { Wuber = { chars = {
			[key(BEA)] = { captain = ANA, wizard = true, crew = { { name = ANA, role = "lock", app = true }, { name = CAL, role = "lock", app = false } } } } } } })
	end
	T.settle(w)
	w:advance(2)
	return w, a, a.W.Drive, b
end

local function hasText(a, want)
	for t in pairs(H.drawnTextSet(a)) do
		if type(t) == "string" and t:find(want, 1, true) then return true end
	end
	return false
end

-- (3.0.0) a driver's row says "Busy" where the long words find no room, and its tooltip has them whole
local function rowSays(a, want)
	if hasText(a, want) then return true end
	for _, f in ipairs(a.frames) do
		local t = f.wuberTip
		if type(t) == "table" and H.visible(f) and hasText(a, "Busy") then
			local text = type(t.text) == "function" and t.text(f) or t.text
			if type(text) == "string" and text:find(want, 1, true) then return true end
		end
	end
	return false
end

local function openSettingsRow(w, a)
	a.W.SetAdvanced(true)
	if not (a.W.UI.state and a.W.UI.state.win and a.W.UI.state.win:IsShown()) then
		a.W.UI.Toggle(true)
		w:advance(1)
	end
	a.W.UI.OpenSettings("driving")
	w:advance(1)
	return a.W.UI.settings.controls["drive.crewOnCall"]
end

local function clickSetting(w, a)
	local sw = openSettingsRow(w, a)
	ok(sw ~= nil, "the setting is in the Driving settings")
	if not sw then return nil end
	a:scrollIntoView(sw)
	a:clickOn(sw)
	w:advance(0.6)
	return sw
end

local function openByClick(w, a, DR)
	T.openDrive(a)
	T.clickGo(a)
	w:advance(2)
	ok(DR.IsOpen(), "the Open click opened the driver")
end

local function cast(plan)
	return type(plan.macrotext) == "string" and plan.macrotext:find("/cast", 1, true) ~= nil
end

test("crew on call 1: off by default, requires two saved crew, and toggles when ready", function()
	local w, a, DR = setup()
	eq(DR.Opt("crewOnCall"), false, "off by default")
	local sw = clickSetting(w, a)
	if sw then
		local row = sw.row or sw:GetParent()
		eq(row.label:GetText(), LABEL, "the row's words")
		eq(sw.inactive or false, false, "enabled with two saved crew") -- (3.0.0: a switch that can't be used is inactive, and says why)
		eq(DR.Opt("crewOnCall"), true, "the click turned it on")
		eq(sw.on, true, "the switch shows on")
		a:clickOn(sw)
		w:advance(0.6)
		eq(DR.Opt("crewOnCall"), false, "a second click turns it off")
	end
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("crew on call 2: fewer than two saved crew: row is greyed with tip and Open is refused", function()
	local w, a, DR = setup({ crew = { { name = BEA, role = "lock", app = false } } })
	local sw = openSettingsRow(w, a)
	ok(sw ~= nil, "the setting is in the Driving settings")
	if sw then
		eq(sw.inactive, true, "greyed with fewer than two saved crew")
		local row = sw.row or sw:GetParent()
		local tipText = type(row.wuberTip.text) == "function" and row.wuberTip.text(row) or row.wuberTip.text
		eq(tipText, NEED_CREW_TIP, "the greyed tip says to save two crew members first")
	end
	DR.SetOpt("crewOnCall", true)
	local okOpen, why = DR.SetOpen(true)
	eq(okOpen, false, "Open is still refused with fewer than two saved crew")
	eq(why, "crew", "refused for crew")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("crew on call 3: two saved crew not in group: Open works, busy beacon, rider queued, Drive line, chip, then two join", function()
	local w, a, DR = setup()
	clickSetting(w, a)
	openByClick(w, a, DR)
	eq(DR.AutoPauseReason(), nil, "not paused")
	local b = DR.NetBeacon()
	eq(b and b.state, "busy", "beacon is busy, never open")
	eq(b and b.team, 1, "team is 1")
	eq(DR.Plan().sub, INVITE_LINE, "Drive plan names the saved crew to invite")

	local r = T.rider(w, DAN, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(3)
	r.W.Ping()
	w:advance(8)
	local d = r.W.drivers[key(ANA)]
	eq(d and d.state, "busy", "rider sees driver as busy")
	ok(d and d.team < 3, "rider sees team < 3")
	eq(d and d.onCall, true, "rider sees onCall")
	r.W.UI.Toggle(true)
	w:advance(1)
	ok(rowSays(r, CHIP_TEXT), "rider card chip says crew on call: a short extra wait")

	local ride = r.W.RequestRide(key(ANA))
	ok(ride ~= nil, "rider's request is accepted")
	w:advance(10)
	local rk = next(DR.customers)
	local c = rk and DR.customers[rk]
	eq(c and c.state, "joined", "rider is taken into the group")
	local plan = DR.Plan()
	ok(not cast(plan), "CrewHold holds the summon while crew is short")
	eq(plan.sub, INVITE_LINE, "waiting Drive line still names the crew to invite")

	-- Two clickers join: hold ends and summon steps run as usual
	w:join(w:player(ANA), w:player(BEA))
	w:join(w:player(ANA), w:player(CAL))
	w:advance(2)
	plan = DR.Plan()
	ok(plan.summon ~= nil and cast(plan), "two clickers joined: summon runs as usual")
	eq(DR.CrewHold(), false, "two clickers joined: CrewHold ended")
	eq(DR.NetBeacon() and DR.NetBeacon().team, 3, "team is now 3")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("crew on call 4: Find clickers is allowed while on call", function()
	local w, a, DR = setup()
	clickSetting(w, a)
	openByClick(w, a, DR)
	local can, why = a.W.Clickers.CanAsk()
	eq(can, true, "Find clickers allowed while on call: " .. tostring(why))
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("crew on call 5: Last ride on plus on call: no new rider is taken", function()
	local w, a, DR = setup()
	clickSetting(w, a)
	openByClick(w, a, DR)
	local r1 = T.rider(w, DAN, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(3)
	r1.W.Ping()
	w:advance(8)
	r1.W.RequestRide(key(ANA))
	w:advance(8)
	DR.SetLastRide(true)
	w:advance(1)
	eq(DR.LastRide(), true, "Last ride is on")

	local r2 = T.rider(w, "Eve Rider", { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(3)
	r2.W.Ping()
	w:advance(8)
	r2.W.RequestRide(key(ANA))
	w:advance(8)
	local count = 0
	for _ in pairs(DR.customers) do count = count + 1 end
	eq(count, 1, "no second rider is taken while Last ride is on")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("crew on call 6: CFG field 13 carries '2' for on-call so older 2.5.1-2.6.1 crew windows read it as off", function()
	local w, a, DR = setup()
	eq(DR.ClickersOfflineWire(), "", "both off: empty wire")
	DR.SetOpt("crewOnCall", true)
	eq(DR.ClickersOfflineWire(), "2", "crewOnCall only: wire is '2'")
	-- Simulate a 2.5.1-2.6.1 crew window that only treats v == "1" as on
	local oldHeard = (DR.ClickersOfflineWire() == "1")
	eq(oldHeard, false, "older crew window reads '2' as off")
	DR.SetOpt("clickersOffline", true)
	eq(DR.ClickersOfflineWire(), "3", "both on: wire is '3'")
	local oldHeardBoth = (DR.ClickersOfflineWire() == "1")
	eq(oldHeardBoth, false, "older crew window reads '3' as off")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("crew on call 7: crew window follows captain's on-call CFG and clears when turned off", function()
	local w, a, DR, b = setup({ withCrewClient = true })
	w:group({ ANA, BEA })
	w:advance(2)
	DR.SetOpt("crewOnCall", true)
	w:advance(2)
	eq(b.W.Drive.CrewHold(), true, "crew window holds when captain is on call")
	eq(b.W.Drive.CrewParked(), true, "crew window is parked when captain is on call")
	DR.SetOpt("crewOnCall", false)
	w:advance(2)
	eq(b.W.Drive.CrewHold(), false, "crew window stops holding when turned off")
	eq(b.W.Drive.char().crewOnCallFrom, nil, "crewOnCallFrom is cleared when turned off")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("crew on call 8: rider Cards and Confirm hide bring-helpers/friends when onCall and team < 3, keep when not onCall", function()
	local w, a, DR = setup()
	clickSetting(w, a)
	openByClick(w, a, DR)

	local r = T.rider(w, DAN, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(3)
	r.W.Ping()
	w:advance(8)

	local d = r.W.drivers[key(ANA)]
	eq(d and d.onCall, true, "rider sees onCall")
	ok(d and d.team < 3, "rider sees team < 3")

	-- 1. onCall = true, team = 1: Cards and Confirm must NOT show Bring 2 clickers
	r.W.UI.Toggle(true)
	w:advance(1)
	ok(rowSays(r, CHIP_TEXT), "onCall card shows crew on call chip")
	ok(not hasText(r, "Bring 2 clickers") and not hasText(r, "helper"), "onCall card does not show Bring 2 clickers")

	r.W.UI.Show("confirm", key(ANA))
	w:advance(1)
	ok(not hasText(r, "Bring 2 clickers"), "onCall Confirm does not show Bring 2 clickers")
	local confirm = r.W.UI.state and r.W.UI.state.screens and r.W.UI.state.screens.confirm
	local row = confirm and confirm.card -- (3.0.0: the driver's row itself)
	ok(row ~= nil and row.wuberTip ~= nil, "Confirm driver row has tooltip")
	if row and row.wuberTip then
		local tip = type(row.wuberTip.text) == "function" and row.wuberTip.text(row) or row.wuberTip.text
		ok(type(tip) == "string" and not tip:find("Bring 2 friends to click the portal.", 1, true),
			"onCall Confirm tooltip does not tell rider to bring friends")
	end

	-- 2. onCall = false/nil, team = 1: normal short-crew driver still shows Bring 2 clickers
	local shortKey = "zoe short"
	r.W.drivers[shortKey] = {
		key = shortKey,
		name = "Zoe Short",
		short = "Zoe",
		service = "Zoe's Summons",
		dest = "Undercity",
		price = 50000,
		team = 1,
		state = "open",
		heard = r.W.Now and r.W.Now() or 1000,
		seats = 4,
	}
	r.W.UI.Show("home")
	w:advance(1)
	ok(hasText(r, "Bring 2 clickers"), "normal short-crew card still shows Bring 2 clickers")

	r.W.UI.Show("confirm", shortKey)
	w:advance(1)
	ok(hasText(r, "Bring 2 clickers"), "normal short-crew Confirm still shows Bring 2 clickers")
	if row and row.wuberTip then
		local tip = type(row.wuberTip.text) == "function" and row.wuberTip.text(row) or row.wuberTip.text
		ok(type(tip) == "string" and tip:find("Bring 2 friends to click the portal.", 1, true) ~= nil,
			"normal short-crew Confirm tooltip still tells rider to bring 2 friends")
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
