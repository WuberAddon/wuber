-- Wuber 2.4, Simple and Advanced shell: window size, tabs, minimap tooltip, tips and guide. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function tipOf(c, f)
	local gt = c.env.GameTooltip
	H.state[gt].tipLines = {}
	H.state[f].scripts.OnEnter(f)
	local text = table.concat(H.state[gt].tipLines or {}, " | ")
	H.state[f].scripts.OnLeave(f)
	return text
end

local function tabButtons(ui)
	local out = {}
	for _, tab in ipairs(ui.tabs) do out[tab.name] = tab.button end
	return out
end

test("v24 simple shell: a Mage has Ride, Trips and Drive in Simple as in Advanced (3.0.0), a third of the bar each", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	local W = r.W
	W.db.coach = true
	W.Eats.SetOn(false) -- (the Eats tab goes with it: this checks the Drive rule on a bar of three)
	W.UI.Toggle(true)
	w:advance(3)
	local ui = W.UI.state
	local btns = tabButtons(ui)
	eq(W.Advanced(), false, "in Simple")
	ok(btns.Ride:IsVisible() and btns.Trips:IsVisible(), "Ride and Trips visible")
	ok(#r:findText("^Drive$") > 0 and btns.Drive:IsVisible(), "and Drive")
	ok(math.abs(btns.Ride:GetWidth() - 120) < 0.5, "Ride is a third wide")
	ok(math.abs(btns.Trips:GetWidth() - 120) < 0.5, "Trips is a third wide")
	ok(math.abs(btns.Drive:GetWidth() - 120) < 0.5, "Drive is a third wide")

	eq(W.UI.Show("drive"), true, "UI.Show('drive') opens it in Simple")
	eq(ui.tab, "Drive", "on Drive tab")
	for _, on in ipairs({ true, false }) do
		W.SetAdvanced(on)
		w:advance(0.5)
		eq(ui.tab, "Drive", "switching the mode leaves the player on the tab")
		ok(btns.Drive:IsVisible(), "and the tab in the bar")
	end
	T.clean(w)
end)

test("v24 simple shell: Warlock in Simple sees the Drive tab", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { simple = true })
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	ok(#d:findText("^Drive$") > 0, "Drive tab visible for Warlock in Simple")
	eq(d.W.UI.Show("drive"), true, "UI.Show('drive') opens Drive for Warlock in Simple")
	eq(d.W.UI.state.tab, "Drive", "on Drive tab")
	T.clean(w)
end)

test("v24 simple shell: a crew offer that comes and goes leaves a Mage's Drive tab alone (3.0.0)", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	local W = r.W
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(3)
	ok(#r:findText("^Drive$") > 0, "Drive tab there before the crew offer")

	W.Drive.pendingOffers = W.Drive.pendingOffers or {}
	local offer = {
		captain = T.ANITA,
		key = "anita lift",
		name = T.ANITA,
		cut = 25,
		at = r.env.GetTime(),
		expires = r.env.GetTime() + 60,
	}
	W.Drive.pendingOffers["anita lift"] = offer
	W.Fire("DRIVE_OFFER", "anita lift", offer)
	w:advance(0.5)
	ok(#r:findText("^Drive$") > 0, "while it waits")
	eq(W.UI.Show("drive"), true, "UI.Show('drive') works while offer waits")
	eq(W.UI.state.tab, "Drive", "on Drive tab")

	W.Drive.pendingOffers["anita lift"] = nil
	W.Fire("DRIVE_OFFER", "anita lift")
	w:advance(0.5)
	eq(W.UI.state.tab, "Drive", "the offer is gone, the player stays on the tab")
	ok(#r:findText("^Drive$") > 0, "and it stays in the bar")
	T.clean(w)
end)

test("v24 simple shell: Simple stays phone-sized without Wide button and preserves WuberDB.fold", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	r.wide = true
	T.settle(w)
	local W = r.W
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(3)
	local wf = r.env.WuberFrame
	local foldBtn = W.UI.state.phone.fold
	eq(wf:GetWidth(), 360, "Simple window stays 360 wide on a wide screen")
	eq(W.UI.Fold.IsUnfolded(), false, "not unfolded in Simple")
	ok(not foldBtn:IsShown(), "Wide button hidden in Simple")
	eq(r.env.WuberDB.fold, nil, "WuberDB.fold stays nil in Simple")

	W.SetAdvanced(true)
	w:advance(1)
	eq(wf:GetWidth(), 720, "unfolds to 720 in Advanced")
	ok(foldBtn:IsVisible(), "Wide/Narrow button shows in Advanced")
	eq(r.env.WuberDB.fold, nil, "WuberDB.fold still nil after SetAdvanced(true)")

	W.db.fold = { v = 1, pages = { trips = "closed" }, narrow = false }
	W.SetAdvanced(false)
	w:advance(1)
	eq(wf:GetWidth(), 360, "folds back to 360 in Simple")
	ok(not foldBtn:IsShown(), "Wide button hidden again in Simple")
	eq(W.UI.WindowWide(), true, "saved Wide pages choice still reads true")
	eq(r.env.WuberDB.fold.narrow, false, "fold.narrow untouched after SetAdvanced(false)")
	eq(r.env.WuberDB.fold.pages.trips, "closed", "fold.pages untouched after SetAdvanced(false)")

	W.SetAdvanced(true)
	w:advance(1)
	eq(wf:GetWidth(), 720, "wide again after returning to Advanced")
	eq(r.env.WuberDB.fold.narrow, false, "fold.narrow untouched after returning to Advanced")
	eq(r.env.WuberDB.fold.pages.trips, "closed", "fold.pages untouched after returning to Advanced")
	T.clean(w)
end)

test("v24 simple shell: the minimap tooltip says what a right-click does, in Simple too (3.0.0: the Drive tab is always there)", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	local btn = r.W.UI.state.minimap
	local simpleTip = tipOf(r, btn)
	ok(simpleTip:find("Left-click: open or close. Drag: move.", 1, true) ~= nil, "Simple tooltip has open/close and drag")
	ok(simpleTip:find("Right-click: sell summons with Wuber", 1, true) ~= nil, "Simple tooltip has Right-click")

	r.W.SetAdvanced(true)
	local advTip = tipOf(r, btn)
	ok(advTip:find("Right-click", 1, true) ~= nil, "Advanced tooltip has Right-click")
	T.clean(w)
end)

test("v24 simple shell: tips leave out advanced tips in Simple and restore them in Advanced", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	local Tips = r.W.UI.Tips or r.W.Mod("UI.Tips")
	local hidden = { world_view = true, bounty = true, passphrase = true, trips_wrapped = true }
	local simpleIds = {}
	for _, tip in ipairs(Tips.Eligible()) do
		simpleIds[tip.id] = true
		ok(not hidden[tip.id], "Simple Eligible excludes " .. tip.id)
	end
	ok(simpleIds.fly_or_summon, "Simple Eligible keeps fly_or_summon")

	r.W.SetAdvanced(true)
	local advIds = {}
	for _, tip in ipairs(Tips.Eligible()) do advIds[tip.id] = true end
	ok(advIds.bounty, "Advanced Eligible includes bounty again")
	ok(advIds.passphrase and advIds.trips_wrapped, "Advanced Eligible includes passphrase and trips_wrapped")
	T.clean(w)
end)

test("v24 simple shell: the guide in Simple for a Mage counts all 5 tips, the one at the Drive tab too (3.0.0)", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true, saved = { Wuber = { coach = false } } })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.ReplayCoach() -- (Help > Replay: since 3.0.0 the guide comes only when it is asked for)
	w:advance(3)
	ok(#r:findText("Tip 1 of 5") > 0, "first guide step says Tip 1 of 5")
	r:clickText("Next")
	w:advance(0.3)
	ok(#r:findText("Tip 2 of 5") > 0, "second step says Tip 2 of 5")
	r:clickText("Next")
	w:advance(0.3)
	ok(#r:findText("Tip 3 of 5") > 0, "third step says Tip 3 of 5")
	r:clickText("Next")
	w:advance(0.3)
	ok(#r:findText("Tip 4 of 5") > 0, "fourth step says Tip 4 of 5")
	r:clickText("Next")
	w:advance(0.3)
	ok(#r:findText("Tip 5 of 5") > 0, "fifth step says Tip 5 of 5")
	ok(#r:findText("Got it") > 0, "last step button says Got it")
	T.clean(w)
end)
