-- 2.6.2 step 10a2: "Just me" opens "Find two clickers", [Invite my crew], [Ask my guild],
-- non-Warlock greyed "Just me" reason on screen, Ready card "2 clickers to go" and Open refusal buttons.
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

test("find two clickers: Warlock Just me opens Find two clickers showing who can click now from W.Clickers", function()
	local w, d, W = setupWarlock({ crewRule = true })
	-- Add an available clicker on the Clickers board
	local clicker = T.rider(w, "Mia Clicker", { spot = "Orgrimmar", class = "MAGE", faction = d.player.faction })
	T.settle(w)
	ok(clicker.W.Clickers.Available(true), "control: clicker is available")
	w:advance(2)

	local wz = wiz(w, d)
	d:clickText("Just me")
	w:advance(0.2)
	d:clickText("^Next$", { pattern = true })
	w:advance(1)
	eq(wz.step, 2, "Just me opens step 2 (Find two clickers) instead of skipping to step 3")
	ok(has(d, "Find two clickers"), "Find two clickers title is shown")
	ok(has(d, "Mia Clicker"), "available clicker from W.Clickers is listed")

	-- [Find clickers] switches to the Clickers tab
	ok(wz.findClickers and wz.findClickers:IsShown(), "Find clickers button is shown")
	d:clickOn(wz.findClickers)
	w:advance(0.2)
	eq(W.UI.state.tab, "Clickers", "Find clickers opens the Clickers tab")

	-- Empty branch: when no clickers are on the board, shows the empty message
	clicker.W.Clickers.Available(false)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(0.2)
	wz = wiz(w, d)
	d:clickText("Just me")
	w:advance(0.2)
	d:clickText("^Next$", { pattern = true })
	w:advance(1)
	eq(wz.step, 2, "still opens Find two clickers when board is empty")
	ok(has(d, "No clickers on the board right now"), "empty branch shows empty message")
	T.clean(w)
end)

test("find two clickers: Invite my crew opens chat box with /invite <name> for missing saved crew members", function()
	local w, d = setupWarlock({ crew = { { T.BEA, "helper", false }, { "Cal Brown", "helper", false } } })
	local wz = wiz(w, d)
	d:clickText("Just me")
	w:advance(0.2)
	d:clickText("^Next$", { pattern = true })
	w:advance(1)
	eq(wz.step, 2, "on Find two clickers")
	ok(wz.inviteCrew and wz.inviteCrew:IsShown(), "Invite my crew button is shown")

	local invBefore = #(w.invites or {})
	d:clickOn(wz.inviteCrew)
	w:advance(0.1)
	eq(d.chatBox, "/invite " .. T.BEA, "first click fills chat box with /invite for first missing crew member")
	eq(#(w.invites or {}), invBefore, "does not call W.Invite when CREWINVITE is not proven")

	d:clickOn(wz.inviteCrew)
	w:advance(0.1)
	eq(d.chatBox, "/invite Cal Brown", "second click fills chat box with /invite for second missing crew member")

	-- Other branch: when all saved crew are already in the group, chatBox is not overwritten
	d.chatBox = nil
	w:group({ T.ANITA, T.BEA, "Cal Brown" })
	w:advance(0.5)
	d:clickOn(wz.inviteCrew)
	w:advance(0.1)
	eq(d.chatBox, nil, "all crew in group: does not open /invite in chat box")
	ok(has(d, "All saved crew members are already in your group"), "all crew in group: toast explains")
	T.clean(w)
end)

test("find two clickers: Ask my guild sends one guild line per click via WuberShareButton, not twice in 10 minutes", function()
	local w, d, W = setupWarlock({ guild = "Test Guild" })
	local wz = wiz(w, d)
	d:clickText("Just me")
	w:advance(0.2)
	d:clickText("^Next$", { pattern = true })
	w:advance(1)
	eq(wz.step, 2, "on Find two clickers")
	W.UI.RefreshNow()

	local sb = d.env.WuberShareButton
	ok(wz.askGuild and wz.askGuild:IsShown(), "Ask my guild pill is shown when in a guild")
	ok(sb and sb:IsShown(), "secure WuberShareButton is shown over Ask my guild")

	d:clickOn(sb)
	w:advance(0.2)
	eq(#(w.guildPosts or {}), 1, "one guild line sent on click")
	W.UI.RefreshNow()
	ok(not sb:IsShown(), "WuberShareButton hides during 10-minute cooldown")

	-- Within 10 minutes (599s): still on cooldown
	w:advance(598)
	W.UI.RefreshNow()
	ok(not sb:IsShown(), "still hidden before 10 minutes have passed")
	eq(#(w.guildPosts or {}), 1, "no second guild line sent within 10 minutes")

	-- After 10 minutes (600s+): available again
	w:advance(5)
	W.UI.RefreshNow()
	ok(sb:IsShown(), "Ask my guild available again after 10 minutes")
	d:clickOn(sb)
	w:advance(0.2)
	eq(#(w.guildPosts or {}), 2, "second guild line sent after 10 minutes")

	-- Other branch: not in a guild -> Ask my guild is hidden
	w:player(T.ANITA).guild = nil
	W.UI.RefreshNow()
	ok(not wz.askGuild:IsShown(), "Ask my guild hidden when not in a guild")
	T.clean(w)
end)

test("find two clickers: non-Warlock greyed Just me shows its reason under its title on screen", function()
	local w = T.newWorld()
	local d = T.rider(w, T.TESTCHAR)
	w:advance(15)
	T.openDrive(d)
	wiz(w, d)
	ok(has(d, "You need a Warlock to cast: pick one in the next step."), "non-Warlock sees the reason under Just me without clicking")
	T.clean(w)
end)

test("find two clickers: Ready card says clickers to go with Invite my crew and Find clickers; Open refusal has both buttons", function()
	local w, d, W, D, DR = setupWarlock({ crewRule = true, wizard = true, crew = { { T.BEA, "helper", false }, { "Cal Brown", "helper", false } } })
	local lines = DR.Readiness()
	local shortLine
	for _, l in ipairs(lines) do
		if l.ok == false and l.text == "2 clickers to go" then shortLine = l end
	end
	ok(shortLine ~= nil, "Ready card has '2 clickers to go' when 0 clickers in group")
	ok(type(shortLine.fixes) == "table" and #shortLine.fixes == 2, "Ready line has 2 fix buttons")
	eq(shortLine.fixes[1].label, "Invite my crew", "first button is Invite my crew")
	eq(shortLine.fixes[2].label, "Find clickers", "second button is Find clickers")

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
	eq(btns[2].label, "Find clickers", "refusal button 2 is Find clickers")

	-- Clicking refusal buttons works
	btns[1].run()
	w:advance(0.1)
	eq(d.chatBox, "/invite Cal Brown", "refusal Invite my crew fills /invite for missing member")
	btns[2].run()
	w:advance(0.1)
	eq(W.UI.state.tab, "Clickers", "refusal Find clickers opens Clickers tab")
	T.clean(w)
end)

test("find two clickers: Ready card renders both Invite my crew and Find clickers buttons on screen", function()
	local w, d, W, D = setupWarlock({ crewRule = true, wizard = true, crew = { { T.BEA, "helper", false }, { "Cal Brown", "helper", false } } })
	D.ShowScreen("console")
	w:advance(0.5)
	ok(has(d, "2 clickers to go"), "Ready card shows 2 clickers to go")
	ok(has(d, "Invite my crew"), "Ready card renders Invite my crew button")
	ok(has(d, "Find clickers"), "Ready card renders Find clickers button")
	d:clickText("Find clickers")
	w:advance(0.1)
	eq(W.UI.state.tab, "Clickers", "clicking Find clickers on Ready card opens Clickers tab")
	T.clean(w)
end)

test("find two clickers: refused Open toast shows both Invite my crew and Find clickers buttons", function()
	local w, d, W, D = setupWarlock({ crewRule = true, wizard = true, crew = { { T.BEA, "helper", false }, { "Cal Brown", "helper", false } } })
	W.UI.Toggle(false)
	w:advance(0.2)
	local res = D.SetOnline(true)
	eq(res, false, "SetOnline refused when crew short")
	w:advance(0.2)
	ok(W.UI.ToastShowing(), "refusal toast is shown")
	ok(has(d, "Invite my crew"), "refusal toast shows Invite my crew button")
	ok(has(d, "Find clickers"), "refusal toast shows Find clickers button")
	d:clickText("Find clickers")
	w:advance(0.1)
	eq(W.UI.state.tab, "Clickers", "clicking Find clickers on refusal toast opens Clickers tab")
	T.clean(w)
end)

test("find two clickers: guildless Warlock in a group does not see Ask my guild or post to party/raid", function()
	local w, d, W, D = setupWarlock({ crew = { { T.BEA, "helper", false } }, group = { T.ANITA, T.BEA } })
	local wz = wiz(w, d)
	d:clickText("Just me")
	w:advance(0.2)
	d:clickText("^Next$", { pattern = true })
	w:advance(1)
	eq(wz.step, 2, "on Find two clickers")
	ok(not wz.askGuild:IsShown(), "Ask my guild hidden when guildless even in a group")
	ok(not (d.env.WuberShareButton and d.env.WuberShareButton:IsShown()), "WuberShareButton hidden when guildless in a group")
	ok(not has(d, "Ask my guild"), "Ask my guild text not shown when guildless")

	w:player(T.ANITA).guild = "Test Guild"
	D.RefreshNow()
	W.UI.RefreshNow()
	ok(wz.askGuild:IsShown(), "Ask my guild shown once in a guild")
	ok(d.env.WuberShareButton and d.env.WuberShareButton:IsShown(), "WuberShareButton shown once in a guild")
	d:clickOn(d.env.WuberShareButton)
	w:advance(0.2)
	eq(#(w.guildPosts or {}), 1, "guild line sent when in a guild")
	T.clean(w)
end)

test("find two clickers: entering and leaving step 2 syncs WuberShareButton immediately without RefreshNow", function()
	local w, d = setupWarlock({ guild = "Test Guild" })
	local wz = wiz(w, d)
	d:clickText("Just me")
	w:advance(0.1)
	d:clickText("^Next$", { pattern = true })
	w:advance(0.1)
	eq(wz.step, 2, "entered step 2")
	w:advance(0.5) -- (while the step slides in no button that acts lies where the player clicks: the slot docks as it stands)
	local sb = d.env.WuberShareButton
	ok(wz.askGuild:IsShown(), "Ask my guild pill shown")
	ok(sb and sb:IsShown(), "WuberShareButton docks immediately on entering step 2 without RefreshNow")
	ok(math.abs((sb:GetTop() or 0) - (wz.askGuild:GetTop() or -999)) < 2, "WuberShareButton is positioned over Ask my guild")

	wz.onBack()
	w:advance(0.1)
	eq(wz.step, 1, "left step 2")
	ok(not sb:IsShown(), "WuberShareButton hides immediately on leaving step 2 without RefreshNow")
	T.clean(w)
end)

test("find two clickers: multi-button toast anchors text TOPLEFT+TOPRIGHT with TOP justifyV, line fallback height, and restores MIDDLE on reuse", function()
	local w, d, W = setupWarlock({ crewRule = true, wizard = true })
	W.UI.Toggle(false)
	w:advance(0.2)

	local longMsg = "You need 2 more clickers in your group before going open to summon riders safely."
	local t = W.UI.Toast(longMsg, "warn", nil, true, {
		{ label = "Invite my crew", fn = function() end },
		{ label = "Find clickers", fn = function() end },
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
		{ label = "Find clickers", fn = function() end },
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
