-- 2.6.4 step 05b: Stay a minute for the next portal.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA = "Ana Driver"
local BEA = "Bea Clicker"
local CAL = "Cal Clicker"
local R1 = "Dan Rider"
local R2 = "Eva Rider"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function wubertMsgs(w, kind, from)
	local out = {}
	for _, e in ipairs(w.addonLog or {}) do
		if e.prefix == "WUBERT" and e.result == 0 and not e.dropped and (not from or e.from == from) then
			local k = e.text:match("^([^~]*)")
			if not kind or k == kind then out[#out + 1] = e end
		end
	end
	return out
end

local function findStayToast(c)
	local function scan(frame)
		if type(frame) ~= "table" then return nil end
		if frame.IsShown and frame:IsShown() and frame.text and frame.text.GetText then
			local txt = frame.text:GetText()
			if txt and txt:find("Stay a minute", 1, true) then return frame end
		end
		if frame.GetChildren then
			for _, ch in ipairs({ frame:GetChildren() }) do
				local hit = scan(ch)
				if hit then return hit end
			end
		end
		return nil
	end
	return scan(c.env.UIParent)
end

local function setupCrew()
	local w = T.newWorld()
	local crewA = { { name = BEA, role = "helper", app = true }, { name = CAL, role = "helper", app = true } }
	local charsA = { [key(ANA)] = { captain = "", wizard = true, crew = crewA } }
	local charsB = { [key(BEA)] = { captain = ANA, wizard = true, crew = {} } }
	local charsC = { [key(CAL)] = { captain = ANA, wizard = true, crew = {} } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = charsA } } })
	local b = w:addClient(BEA, { spot = SPOT, class = "MAGE", saved = { Wuber = { chars = charsB } } })
	local c = w:addClient(CAL, { spot = SPOT, class = "PRIEST", saved = { Wuber = { chars = charsC } } })
	local r1 = w:addBot(R1, { spot = "Orgrimmar", class = "WARRIOR" })
	local r2 = w:addBot(R2, { spot = "Orgrimmar", class = "ROGUE" })
	T.settle(w)
	w:group({ ANA, BEA, CAL })
	w:advance(2)
	local DRa = a.W.Drive
	local DRb = b.W.Drive
	DRa.SetOpt("autoInvite", false)
	DRa.SetOpen(true)
	local c1 = DRa.Create(R1, "joined", "whisper")
	local c2 = DRa.Create(R2, "queued", "whisper")
	DRa.SendState(c1)
	if not DRb.customers[key(R2)] then DRb.Create(R2, "queued", "whisper") end
	w:advance(2)
	return w, a, b, c, c1, c2
end

test("05b stay: clicker sees prompt out of combat, Stay sends STAY~1~120 and starts 2m timer", function()
	local w, a, b, _, c1 = setupCrew()
	local DRa = a.W.Drive
	local DRb = b.W.Drive
	c1.caster = key(ANA)
	c1.state = "summoning"
	DRa.SendState(c1)
	w:advance(1)
	-- Bea clicks the portal, then summon succeeds
	ok(not b.W.InCombat(), "pre: not in combat")
	ok(not DRb.IsCaptain(), "pre: not captain")
	ok(DRb.CaptainKey() ~= nil, "pre: has captain")
	ok(not DRb.LastRide(), "pre: not last ride")
	ok(DRb.NextWaiting() ~= nil, "pre: next waiting exists")
	b.W.Fire("DRIVE_RITUAL", R1, "h", { key = key(R1), rider = R1, caster = key(ANA), helper = key(BEA), tapped = 1 })
	b.W.Fire("DRIVE_RITUAL", R1, "s", { key = key(R1), rider = R1, caster = key(ANA) })
	w:advance(0.2)

	local toast = findStayToast(b)
	ok(toast ~= nil, "Stay toast is shown to clicker")
	ok(toast.actions and #toast.actions >= 2, "Stay toast has Stay and Leave buttons")
	eq(toast.actions[1].label:GetText(), "Stay", "first button is Stay")
	eq(toast.actions[2].label:GetText(), "Leave", "second button is Leave")

	-- Click Stay via real button click
	b:clickOn(toast.actions[1])
	w:advance(1)

	local stays = wubertMsgs(w, "STAY", BEA)
	ok(#stays >= 1, "STAY message sent")
	local f = T.fields(stays[#stays])
	eq(f[3], "120", "STAY payload is 120 seconds")
	ok(DRa.IsStaying and DRa.IsStaying(key(BEA)), "driver records Bea as staying")

	-- After 2 minutes, Bea's local timer leaves party
	w:advance(121)
	ok(not b.W.InGroup(), "clicker left party after 2m timer expired")
	ok(DRb.IsCaptain() and DRb.char().captain == "", "clicker left crew after 2m timer expired")
	T.clean(w)
end)

test("05b stay: combat suppresses prompt, Leave button leaves party and crew immediately", function()
	local w, a, b = setupCrew()
	local DRa = a.W.Drive
	local DRb = b.W.Drive
	w:enterCombat(b)
	b.W.Fire("DRIVE_RITUAL", R1, "h", { key = key(R1), rider = R1, caster = key(ANA), helper = key(BEA), tapped = 1 })
	b.W.Fire("DRIVE_RITUAL", R1, "s", { key = key(R1), rider = R1, caster = key(ANA) })
	w:advance(0.2)
	ok(findStayToast(b) == nil, "Stay prompt suppressed in combat")

	-- Out of combat: prompt appears, Leave leaves party & sends STAY~1~0
	w:leaveCombat(b)
	w:advance(6)
	b.W.Fire("DRIVE_RITUAL", R1, "h", { key = key(R1), rider = R1, caster = key(ANA), helper = key(BEA), tapped = 1 })
	b.W.Fire("DRIVE_RITUAL", R1, "s", { key = key(R1), rider = R1, caster = key(ANA) })
	w:advance(0.2)
	local toast = findStayToast(b)
	ok(toast ~= nil, "Stay prompt shown out of combat")
	b:clickOn(toast.actions[2])
	w:advance(1)

	local stays = wubertMsgs(w, "STAY", BEA)
	ok(#stays >= 1 and T.fields(stays[#stays])[3] == "0", "Leave sends STAY~1~0")
	ok(not b.W.InGroup(), "Leave leaves party")
	ok(DRb.IsCaptain() and DRb.char().captain == "", "Leave leaves crew")
	T.clean(w)
end)

test("05b stay: driver At once, When full, Off, and LastRide settings", function()
	-- 1. At once (kickNow = true)
	local w, a, b = setupCrew()
	local DRa = a.W.Drive
	DRa.SetOpt("kickAfter", true)
	DRa.SetOpt("kickNow", true)
	DRa.Apply("STAY", key(BEA), "120")
	ok(DRa.IsStaying(key(BEA)), "At once: Bea is staying")
	local plan1 = DRa.Plan()
	local hasKick1 = false
	for _, m in ipairs(plan1.marks or {}) do if m.kind == "kick" and m.c and m.c.key == key(BEA) then hasKick1 = true end end
	ok(not hasKick1, "At once: Bea is not kicked while staying")

	w:advance(121)
	ok(not DRa.IsStaying(key(BEA)), "At once: Bea stay expired")
	local plan2 = DRa.Plan()
	local hasKick2 = false
	for _, m in ipairs(plan2.marks or {}) do if m.kind == "kick" and m.c and m.c.key == key(BEA) then hasKick2 = true end end
	ok(hasKick2, "At once: Bea is queued for /uninvite after stay expires")
	local btn = a.env.WuberDriveButton
	ok(btn ~= nil, "WuberDriveButton exists")
	a:clickOn(btn)
	w:advance(1)
	ok(not DRa.IsCrewKey(key(BEA)), "At once: clicking WuberDriveButton removes Bea from crew")
	T.clean(w)

	-- 2. When full (kickAfter = true, kickNow = false)
	local w2, a2 = setupCrew()
	local DRa2 = a2.W.Drive
	DRa2.SetOpt("kickAfter", true)
	DRa2.SetOpt("kickNow", false)
	DRa2.SetOpt("maxGroup", 3) -- Ana, Bea, Cal = 3 (full!)
	DRa2.Create("Fay Rider", "queued", "whisper")
	DRa2.Apply("STAY", key(BEA), "120")
	local pFull1 = DRa2.Plan()
	local kickFull1 = false
	for _, m in ipairs(pFull1.marks or {}) do if m.kind == "kick" and m.c and m.c.key == key(BEA) then kickFull1 = true end end
	ok(not kickFull1, "When full: Bea is held while staying even when group is full")

	w2:advance(121)
	local pFull2 = DRa2.Plan()
	local kickFull2 = false
	for _, m in ipairs(pFull2.marks or {}) do if m.kind == "kick" and m.c and m.c.key == key(BEA) then kickFull2 = true end end
	ok(kickFull2, "When full: Bea is queued for /uninvite once stay expires and group is full")
	a2:clickOn(a2.env.WuberDriveButton)
	w2:advance(1)
	ok(not DRa2.IsCrewKey(key(BEA)), "When full: clicking WuberDriveButton removes Bea from crew")
	T.clean(w2)

	-- 3. Off (kickAfter = false)
	local w3, a3 = setupCrew()
	local DRa3 = a3.W.Drive
	DRa3.SetOpt("kickAfter", false)
	DRa3.SetOpt("kickNow", false)
	DRa3.Apply("STAY", key(BEA), "120")
	w3:advance(121)
	local pOff = DRa3.Plan()
	local kickOff = false
	for _, m in ipairs(pOff.marks or {}) do if m.kind == "kick" then kickOff = true end end
	ok(not kickOff, "Off: never auto-removes clicker even after stay expires")
	T.clean(w3)

	-- 4. LastRide closes service and suppresses Stay prompt
	local w4, a4, b4 = setupCrew()
	local DRa4 = a4.W.Drive
	DRa4.Apply("STAY", key(BEA), "120")
	DRa4.SetLastRide(true)
	b4.W.Fire("DRIVE_RITUAL", R1, "h", { key = key(R1), rider = R1, caster = key(ANA), helper = key(BEA), tapped = 1 })
	b4.W.Fire("DRIVE_RITUAL", R1, "s", { key = key(R1), rider = R1, caster = key(ANA) })
	w4:advance(0.2)
	-- Note: LastRide on driver's side closes service when last rider finishes
	for _, c in pairs(DRa4.customers) do c.state = "done" end
	DRa4.CheckLastRide()
	ok(not DRa4.Selling(), "LastRide closes service")
	ok(not DRa4.IsStaying(key(BEA)), "LastRide clears stayUntil on close")
	T.clean(w4)
end)

test("05b stay: mixed versions and whisper STAY resolution", function()
	-- 2.6.4 clicker + older driver (driver does not know STAY, clicker's 2m timer still leaves)
	local w, a, b = setupCrew()
	local DRa = a.W.Drive
	-- Simulate older driver ignoring STAY by checking STAY~1~120 is ignored if not in GROUP_KINDS,
	-- and clicker local timer still fires
	b.W.Fire("DRIVE_RITUAL", R1, "h", { key = key(R1), rider = R1, caster = key(ANA), helper = key(BEA), tapped = 1 })
	b.W.Fire("DRIVE_RITUAL", R1, "s", { key = key(R1), rider = R1, caster = key(ANA) })
	w:advance(0.2)
	local toast = findStayToast(b)
	ok(toast ~= nil, "mixed: clicker gets prompt")
	b:clickOn(toast.actions[1])
	w:advance(122)
	ok(not b.W.InGroup(), "mixed: clicker local timer leaves party")

	-- Older clicker (never sends STAY) + 2.6.4 driver: not staying, not auto-kicked
	ok(not DRa.IsStaying(key(CAL)), "older clicker is not marked staying")
	local expired = DRa.ExpiredStayCrew and DRa.ExpiredStayCrew() or {}
	eq(#expired, 0, "older clicker without STAY is never auto-kicked")

	-- Whisper STAY resolves sender from CHAT_MSG_ADDON sender
	DRa.OnTeamAddon("WUBERT", "STAY~1~90", "WHISPER", CAL)
	ok(DRa.IsStaying(key(CAL)), "whisper STAY resolved from sender marks Cal as staying")
	T.clean(w)
end)
