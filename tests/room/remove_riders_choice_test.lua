-- Proof tests for 2.6.3 step 17e: "Remove riders after the thanks": At once, When full or Off.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA = "Ana Smith"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function makeDriver(opts)
	opts = opts or {}
	local w = H.NewWorld({ restricted = true })
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = opts.saved })
	w:advance(15)
	local DR = a.W.Drive
	if opts.maxGroup then DR.opts().maxGroup = opts.maxGroup end
	ok(DR.SetOpen(true), "driver opened")
	w:advance(3)
	return w, a, DR
end

local function addGroupBots(w, a, names)
	local groupNames = { ANA }
	for _, n in ipairs(names) do
		w:addBot(n, { spot = SPOT })
		groupNames[#groupNames + 1] = n
	end
	w:group(groupNames)
	w:advance(1)
	return groupNames
end

local function addRider(DR, name, state, extra)
	local k = key(name)
	local now = DR.W and DR.W.Now() or 100
	local c = {
		key = k, name = name, state = state, order = extra and extra.order or 1,
		at = extra and extra.at or now, price = 5000,
		paid = (state == "done" or state == "paid") and 5000 or 0,
		paidAt = extra and extra.paidAt, doneAt = extra and extra.doneAt,
		thanked = extra and extra.thanked, kicks = extra and extra.kicks,
		kickedAt = extra and extra.kickedAt, station = SPOT,
	}
	DR.customers[k] = c
	return c
end

local function openDriving(w, c)
	c.W.SetAdvanced(true)
	c.W.db.coach = true
	c.W.UI.OpenSettings("drive")
	w:advance(1)
	return c.W.UI.settings
end

test("17e: At once removes paid rider in the thank-you click even when group of 3 is not full and nobody waits", function()
	local w, a, DR = makeDriver()
	addGroupBots(w, a, { "Bob Two", "Cal Three" }) -- group of 3 (max 5), not full, nobody waiting
	DR.opts().kickAfter = true
	DR.opts().kickNow = true
	addRider(DR, "Bob Two", "paid", { order = 1, paidAt = a.W.Now() - 2, thanked = false })

	local plan = DR.Plan()
	local mt = plan.macrotext or ""
	ok(mt:find("/w Bob-Two", 1, true), "click thanks Bob Two: " .. tostring(mt))
	ok(mt:find("/uninvite Bob Two", 1, true), "At once also uninvites Bob Two in the same click: " .. tostring(mt))
	T.clean(w)
end)

test("17e: At once removes rider paid 61s ago unthanked, caps at 2 per click, respects 8s cooldown, never removes crew", function()
	local w, a, DR = makeDriver({
		saved = { Wuber = { chars = { ["ana smith"] = { crew = { { name = "Crew One", role = "lock", app = true } }, wizard = true } } } }
	})
	addGroupBots(w, a, { "Crew One", "Bob Two", "Cal Three", "Dan Four" })
	DR.opts().kickAfter = true
	DR.opts().kickNow = true
	local t0 = a.W.Now()

	-- Crew member marked done: must NEVER be removed
	addRider(DR, "Crew One", "done", { order = 1, paidAt = t0 - 120, doneAt = t0 - 100, thanked = true })
	-- Paid 61s ago, never thanked (suppress whisper by setting whisperMode = "off" so thanking[key] is false)
	DR.opts().whisperMode = "off"
	addRider(DR, "Bob Two", "paid", { order = 2, paidAt = t0 - 61, thanked = false })
	-- Done, recently kicked 5s ago: must NOT be tried again yet
	addRider(DR, "Cal Three", "done", { order = 3, paidAt = t0 - 50, doneAt = t0 - 40, thanked = true, kicks = 1, kickedAt = t0 - 5 })
	-- Done, ready to kick
	addRider(DR, "Dan Four", "done", { order = 4, paidAt = t0 - 30, doneAt = t0 - 20, thanked = true })

	local plan = DR.Plan()
	local mt = plan.macrotext or ""
	ok(not mt:find("/uninvite Crew One", 1, true), "crew member never removed: " .. tostring(mt))
	ok(mt:find("/uninvite Bob Two", 1, true), "rider paid 61s ago without thanks is removed: " .. tostring(mt))
	ok(not mt:find("/uninvite Cal Three", 1, true), "rider removed 5s ago is not tried again: " .. tostring(mt))
	ok(mt:find("/uninvite Dan Four", 1, true), "second eligible rider removed: " .. tostring(mt))

	-- Now test cap of at most 2 removals per click (make Cal Three eligible by advancing 4s -> 9s since kick)
	w:advance(4)
	local plan2 = DR.Plan()
	local mt2 = plan2.macrotext or ""
	local kicks = 0
	for _ in mt2:gmatch("/uninvite ") do kicks = kicks + 1 end
	eq(kicks, 2, "at most 2 removals per click when 3 eligible riders exist: " .. tostring(mt2))
	ok(not mt2:find("/uninvite Crew One", 1, true), "crew still never removed: " .. tostring(mt2))
	T.clean(w)
end)

test("17e: Off never uninvites in step 3 even when kickNow is true or group is full with waiting rider", function()
	local w, a, DR = makeDriver()
	local riders = { "Bob Two", "Cal Three", "Dan Four", "Eve Five" }
	addGroupBots(w, a, riders)
	local t0 = a.W.Now()
	for i, n in ipairs(riders) do
		addRider(DR, n, "done", { order = i, paidAt = t0 - 70, doneAt = t0 - 65, thanked = true })
	end
	DR.Request("Fay Six", "whisper", "summon")

	-- Off with kickNow = false
	DR.opts().kickAfter = false
	DR.opts().kickNow = false
	local plan1 = DR.Plan()
	ok(not (plan1.macrotext or ""):find("/uninvite", 1, true), "Off (kickNow=false) never uninvites: " .. tostring(plan1.macrotext))

	-- Off with kickNow = true (e.g. after /wuber drive kick off)
	DR.opts().kickNow = true
	local plan2 = DR.Plan()
	ok(not (plan2.macrotext or ""):find("/uninvite", 1, true), "Off (kickNow=true) never uninvites: " .. tostring(plan2.macrotext))
	T.clean(w)
end)

test("17e: saved kickAfter = true with no kickNow shows At once in Settings (3.0.0)", function()
	local w, a, DR = makeDriver({
		saved = { Wuber = { drive = { opts = { kickAfter = true } } } }
	})
	local st = openDriving(w, a)
	local seg = st.controls["drive.kickAfter"]
	ok(seg and seg.buttons and #seg.buttons == 3, "drive.kickAfter is a 3-way segmented control")
	eq(seg.value, "now", "saved kickAfter=true without kickNow selects the default, At once")
	eq(seg.buttons[1].label:GetText(), "At once", "first segment is At once")
	eq(seg.buttons[2].label:GetText(), "When full", "second segment is When full")
	eq(seg.buttons[3].label:GetText(), "Off", "third segment is Off")
	T.clean(w)
end)

test("17e: clicking the three real segments sets, saves, and sends one CFG per click; /wuber drive kick syncs control", function()
	local w, a, DR = makeDriver()
	local st = openDriving(w, a)
	local seg = st.controls["drive.kickAfter"]
	ok(seg and seg.buttons and #seg.buttons == 3, "3-way segmented control exists")
	eq(seg.value, "now", "starts on At once (3.0.0)")
	a:scrollIntoView(seg)
	a:clickOn(seg.buttons[2])
	w:advance(0.5)
	eq(seg.value, "full", "control: on When full before the clicks are counted")

	local cfgCount = 0
	local origSend = DR.SendConfig
	DR.SendConfig = function(...)
		cfgCount = cfgCount + 1
		return origSend(...)
	end

	-- Click At once
	cfgCount = 0
	a:scrollIntoView(seg)
	a:clickOn(seg.buttons[1])
	w:advance(0.5)
	eq(seg.value, "now", "segment shows At once")
	eq(DR.opts().kickAfter, true, "At once sets kickAfter=true")
	eq(DR.opts().kickNow, true, "At once sets kickNow=true")
	eq(cfgCount, 1, "one click on At once sends exactly ONE CFG")

	-- Click Off
	cfgCount = 0
	a:clickOn(seg.buttons[3])
	w:advance(0.5)
	eq(seg.value, "off", "segment shows Off")
	eq(DR.opts().kickAfter, false, "Off sets kickAfter=false")
	eq(DR.opts().kickNow, false, "Off sets kickNow=false")
	eq(cfgCount, 1, "one click on Off sends exactly ONE CFG")

	-- Click When full
	cfgCount = 0
	a:clickOn(seg.buttons[2])
	w:advance(0.5)
	eq(seg.value, "full", "segment shows When full")
	eq(DR.opts().kickAfter, true, "When full sets kickAfter=true")
	eq(DR.opts().kickNow, false, "When full sets kickNow=false")
	eq(cfgCount, 1, "one click on When full sends exactly ONE CFG")

	-- /wuber drive kick off updates control to Off; /wuber drive kick on returns to When full
	a:slash("/wuber drive kick off")
	w:advance(0.5)
	a.W.UI.UpdateSettings()
	eq(DR.opts().kickAfter, false, "/wuber drive kick off sets kickAfter=false")
	eq(seg.value, "off", "control reflects /wuber drive kick off")

	a:slash("/wuber drive kick on")
	w:advance(0.5)
	a.W.UI.UpdateSettings()
	eq(DR.opts().kickAfter, true, "/wuber drive kick on sets kickAfter=true")
	eq(seg.value, "full", "control reflects /wuber drive kick on")

	T.clean(w)
end)

test("17e: crew follows captain At once/When full/Off via CFG (2/1/0), crew click changes nothing, leaving restores own", function()
	local w = H.NewWorld({ restricted = true })
	local cap = w:addClient("Cap One", { spot = SPOT, class = "WARLOCK", shards = 10,
		saved = { Wuber = { chars = { ["cap one"] = { crew = { { name = "Crew Two", role = "click", app = true } }, wizard = true } } } } })
	local crew = w:addClient("Crew Two", { spot = SPOT, class = "MAGE",
		saved = { Wuber = { chars = { ["crew two"] = { captain = "Cap One", wizard = true } }, drive = { opts = { kickAfter = false, kickNow = false } } } } })
	w:group({ "Cap One", "Crew Two" })
	w:advance(15)

	local capDR, crewDR = cap.W.Drive, crew.W.Drive
	ok(capDR.SetOpen(true), "captain opened")
	w:advance(3)

	local stCap = openDriving(w, cap)
	local stCrew = openDriving(w, crew)
	local capSeg = stCap.controls["drive.kickAfter"]
	local crewSeg = stCrew.controls["drive.kickAfter"]
	ok(capSeg and crewSeg, "both windows have drive.kickAfter segmented control")

	-- Captain clicks At once -> sends CFG with "2" -> crew opts & control update to At once
	cap:scrollIntoView(capSeg)
	crew:scrollIntoView(crewSeg)
	cap:clickOn(capSeg.buttons[1])
	w:advance(3)
	eq(crewDR.opts().kickAfter, true, "crew receives kickAfter=true for At once")
	eq(crewDR.opts().kickNow, true, "crew receives kickNow=true for At once")
	crew.W.UI.UpdateSettings()
	eq(crewSeg.value, "now", "crew control shows At once")

	-- Crew clicking Off changes nothing and snaps back to captain's At once
	crew:clickOn(crewSeg.buttons[3])
	w:advance(0.5)
	eq(crewDR.opts().kickAfter, true, "crew click did not change kickAfter")
	eq(crewDR.opts().kickNow, true, "crew click did not change kickNow")
	eq(crewSeg.value, "now", "crew control stays on At once")

	-- Captain clicks When full -> sends CFG with "1" -> crew becomes When full
	cap:clickOn(capSeg.buttons[2])
	w:advance(3)
	eq(crewDR.opts().kickAfter, true, "CFG '1' sets crew kickAfter=true")
	eq(crewDR.opts().kickNow, false, "CFG '1' sets crew kickNow=false")
	crew.W.UI.UpdateSettings()
	eq(crewSeg.value, "full", "crew control shows When full")

	-- Captain clicks Off -> sends CFG with "0" -> crew becomes Off
	cap:clickOn(capSeg.buttons[3])
	w:advance(3)
	eq(crewDR.opts().kickAfter, false, "CFG '0' sets crew kickAfter=false")
	eq(crewDR.opts().kickNow, false, "CFG '0' sets crew kickNow=false")
	crew.W.UI.UpdateSettings()
	eq(crewSeg.value, "off", "crew control shows Off")

	-- Crew leaves -> own kickAfter/kickNow restored (was false/false)
	cap:clickOn(capSeg.buttons[1])
	w:advance(3)
	eq(crewDR.opts().kickNow, true, "crew is on At once before leaving")
	crewDR.LeaveCrew()
	w:advance(1)
	eq(crewDR.opts().kickAfter, false, "leaving crew restores own kickAfter")
	eq(crewDR.opts().kickNow, false, "leaving crew restores own kickNow")
	T.clean(w)
end)
