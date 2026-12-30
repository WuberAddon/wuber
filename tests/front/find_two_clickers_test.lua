-- 2.6.2 step 10a2, on one page since 3.0.0: [Invite my crew]; another class is told what is missing; Ready card "2 clickers to go" and
-- Open refusal buttons. (24 Dec: nothing looks for strangers any more: the second button opens the Crew page)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(c, text) return #c:findText(text, false, true) > 0 end

local function wiz(w, d, arg)
	d.W.Driver.ShowScreen("wizard", arg)
	w:advance(1)
	return d.W.Driver.ui.subs.wizard
end

local function setupWarlock(opts)
	opts = opts or {}
	local w = T.newWorld()
	local crew = {}
	for _, m in ipairs(opts.crew or {}) do
		crew[#crew + 1] = { name = m[1], role = m[2] or "helper", app = m[3] ~= false }
	end
	local key = T.ANITA:lower()
	local saved = { Wuber = { chars = { [key] = { captain = "", wizard = opts.wizard, crew = crew } } } }
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", saved = saved })
	if opts.crewRule then d.crewRule = true end
	if opts.guild then w:player(T.ANITA).guild = opts.guild end
	for _, m in ipairs(opts.crew or {}) do
		w:addBot(m[1], { spot = "Orgrimmar", class = m[2] == "lock" and "WARLOCK" or "MAGE" })
	end
	if opts.group then w:group(opts.group) end
	T.settle(w)
	T.openDrive(d)
	return w, d, d.W, d.W.Driver, d.W.Drive
end

-- the "Crew" button beside "Invite my crew" (the console has a line of that name as well, which leads to the same page)
local function service(d)
	local inv, best = d:findText("Invite my crew", false, true)[1], nil
	for _, fs in ipairs(d:findText("Crew", false, true)) do
		if fs:GetText() == "Crew" and math.abs(fs:GetTop() - inv:GetTop()) < 12 then best = fs:GetParent() end
	end
	return best
end

test("find two clickers: Invite my crew invites the missing saved crew members", function()
	local w, d, _, D, DR = setupWarlock({ crewRule = true, crew = { { T.BEA, "helper", false }, { "Cal Brown", "helper", false } } })
	D.ShowScreen("console")
	w:advance(1)
	ok(has(d, "Invite my crew"), "Invite my crew button is shown")

	local invBefore = #(w.invites or {})
	d:clickText("Invite my crew")
	eq(#w.invites, invBefore + 2, "one click invites the two who are missing")
	eq(w.invites[invBefore + 1].to, T.BEA, "the first missing crew member")
	eq(w.invites[invBefore + 2].to, "Cal Brown", "and the second")
	w:advance(0.1)
	eq(d.chatBox, nil, "nothing to type")

	-- Other branch: when all saved crew are already in the group, chatBox is not overwritten
	local button = DR.CrewRefusalButtons()[1]
	eq(button.label, "Invite my crew", "control")
	w:group({ T.ANITA, T.BEA, "Cal Brown" })
	w:advance(0.5)
	button.run()
	w:advance(0.1)
	eq(d.chatBox, nil, "all crew in group: does not open /invite in chat box")
	eq(#w.invites, invBefore + 2, "all crew in group: nobody is invited")
	ok(has(d, "All saved crew members are already in your group"), "all crew in group: toast explains")
	T.clean(w)
end)

test("find two clickers: another class sees what is missing without clicking", function()
	local w = T.newWorld()
	local d = T.rider(w, T.TESTCHAR)
	w:advance(15)
	T.openDrive(d)
	wiz(w, d)
	ok(has(d, "You need a Warlock"), "what is missing stands on the page")
	ok(has(d, "Invite a friend"), "with the button that brings one")
	T.clean(w)
end)

test("find two clickers: Ready card says clickers to go with Invite my crew and Crew; Open refusal has both buttons", function()
	local w, d, W, D, DR = setupWarlock({ crewRule = true, wizard = true, crew = { { T.BEA, "helper", false }, { "Cal Brown", "helper", false } } })
	local lines = DR.Readiness()
	local shortLine
	for _, l in ipairs(lines) do
		if l.ok == false and l.text == "2 clickers to go" then shortLine = l end
	end
	ok(shortLine ~= nil, "Ready card has '2 clickers to go' when 0 clickers in group")
	ok(type(shortLine.fixes) == "table" and #shortLine.fixes == 2, "Ready line has 2 fix buttons")
	eq(shortLine.fixes[1].label, "Invite my crew", "first button is Invite my crew")
	eq(shortLine.fixes[2].label, "Crew", "second button is Crew")

	-- Singular branch: 1 clicker in group -> "1 clicker to go"
	w:group({ T.ANITA, T.BEA })
	w:advance(0.5)
	DR.SyncRoster()
	local oneLine
	for _, l in ipairs(DR.Readiness()) do
		if l.ok == false and l.text == "1 clicker to go" then oneLine = l end
	end
	ok(oneLine ~= nil, "Ready card has '1 clicker to go' when 1 clicker in group")

	-- Refused Open with "crew" returns the same two buttons
	local okOpen, why, btns = DR.SetOpen(true)
	eq(okOpen, false, "Open refused when crew short")
	eq(why, "crew", "refusal reason is crew")
	ok(type(btns) == "table" and #btns == 2, "SetOpen returns the 2 refusal buttons")
	eq(btns[1].label, "Invite my crew", "refusal button 1 is Invite my crew")
	eq(btns[2].label, "Crew", "refusal button 2 is Crew")

	-- Clicking refusal buttons works
	local n = #w.invites
	btns[1].run()
	w:advance(0.1)
	eq(#w.invites, n + 1, "refusal Invite my crew invites the one who is missing")
	eq(w.invites[n + 1].to, "Cal Brown")
	btns[2].run()
	w:advance(1)
	ok(d.W.Driver.ui.subs.crew.frame:IsVisible(), "refusal Crew opens the Crew page")
	T.clean(w)
end)

test("find two clickers: Ready card renders both Invite my crew and Crew buttons on screen", function()
	local w, d, W, D = setupWarlock({ crewRule = true, wizard = true, crew = { { T.BEA, "helper", false }, { "Cal Brown", "helper", false } } })
	D.ShowScreen("console")
	w:advance(0.5)
	ok(has(d, "2 clickers to go"), "Ready card shows 2 clickers to go")
	ok(has(d, "Invite my crew"), "Ready card renders Invite my crew button")
	ok(has(d, "Crew"), "Ready card renders Crew button")
	d:clickOn(service(d))
	w:advance(1)
	ok(d.W.Driver.ui.subs.crew.frame:IsVisible(), "clicking Crew on Ready card opens the Crew page")
	T.clean(w)
end)

test("find two clickers: refused Open toast shows both Invite my crew and Crew buttons", function()
	local w, d, W, D = setupWarlock({ crewRule = true, wizard = true, crew = { { T.BEA, "helper", false }, { "Cal Brown", "helper", false } } })
	W.UI.Toggle(false)
	w:advance(0.2)
	local res = D.SetOnline(true)
	eq(res, false, "SetOnline refused when crew short")
	w:advance(0.2)
	ok(W.UI.ToastShowing(), "refusal toast is shown")
	ok(has(d, "Invite my crew"), "refusal toast shows Invite my crew button")
	ok(has(d, "Crew"), "refusal toast shows Crew button")
	d:clickText("Crew")
	w:advance(1)
	ok(d.W.Driver.ui.subs.crew.frame:IsVisible(), "clicking Crew on refusal toast opens the Crew page")
	T.clean(w)
end)

test("find two clickers: multi-button toast anchors text TOPLEFT+TOPRIGHT with TOP justifyV, line fallback height, and restores MIDDLE on reuse", function()
	local w, d, W = setupWarlock({ crewRule = true, wizard = true })
	W.UI.Toggle(false)
	w:advance(0.2)

	local longMsg = "You need 2 more clickers in your group before going open to summon riders safely."
	local t = W.UI.Toast(longMsg, "warn", nil, true, {
		{ label = "Invite my crew", fn = function() end },
		{ label = "Crew", fn = function() end },
	})
	ok(t ~= nil, "multi-button toast created")
	eq(t.text:GetJustifyV(), "TOP", "multi-button toast text uses TOP vertical justification")

	local hasTopLeft = false
	for i = 1, t.text:GetNumPoints() do
		local pt, rel, relPt, x, y = t.text:GetPoint(i)
		if pt == "TOPLEFT" and rel == t.card and relPt == "TOPLEFT" and x == 55 and y == -12 then hasTopLeft = true end
	end
	ok(hasTopLeft, "multi-button toast text anchored TOPLEFT (55, -12)")
	-- (3.0.0: a width of its own in place of the second anchor)
	ok(t.text:GetWidth() > 100 and 55 + t.text:GetWidth() <= t.card:GetWidth() - 14 + 0.5, ("multi-button toast text ends 14 before the card's right edge: %.1f of %.1f"):format(t.text:GetWidth(), t.card:GetWidth()))

	-- Unbounded-width line fallback when GetStringHeight returns 0
	local origGetStringHeight = t.text.GetStringHeight
	t.text.GetStringHeight = function() return 0 end
	w:advance(5) -- expire first toast back to pool
	local t2 = W.UI.Toast(longMsg .. " Extra words to wrap even further across lines.", "warn", nil, true, {
		{ label = "Invite my crew", fn = function() end },
		{ label = "Crew", fn = function() end },
	})
	ok(t2 ~= nil, "second multi-button toast created")
	ok((t2:GetHeight() or 0) > 80, "multi-button toast grows beyond 80 px using line fallback when GetStringHeight is 0, got " .. tostring(t2:GetHeight()))
	t2.text.GetStringHeight = origGetStringHeight

	-- Pooled toast reused for a plain 0-button toast restores MIDDLE vertical justification
	w:advance(5)
	local t3 = W.UI.Toast("Plain follow-up toast", "info", nil, true)
	ok(t3 ~= nil, "plain toast created")
	-- (3.0.0: the words' place says where they stand, not their justification)
	local _, _, _, _, y = t3.text:GetPoint(1)
	local off = -y + t3.text:GetStringHeight() / 2 - t3.card:GetHeight() / 2
	ok(math.abs(off) <= 2, "plain toast: its words stand in the middle again on a pooled frame, off by " .. off)
	T.clean(w)
end)
