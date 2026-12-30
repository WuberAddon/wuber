-- A Warlock who is new and has no crew: the big window and the small one name the same next thing to do, it can be clicked, and no grey Open
-- stands alone on either.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function start(simple, group)
	local w = T.newWorld()
	local d = w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", shards = 5, simple = simple, crewRule = true,
		saved = { Wuber = { advanced = not simple } } })
	if group then
		for _, n in ipairs({ "Annika Axe", "Borisa Oak" }) do w:addBot(n, { spot = "Ratchet", class = "MAGE" }) end
		w:group({ T.ANITA, "Annika Axe", "Borisa Oak" })
	end
	T.settle(w)
	d.W.SetAdvanced(not simple)
	d.W.UI.Toggle(true)
	w:advance(2)
	d.W.UI.SelectTab("Drive")
	w:advance(2)
	return w, d
end
local function wizard(d) return d.W.Mod("UI.Driver.Wizard").view end
local function openPill(d)
	local v = d.W.Driver.ui and d.W.Driver.ui.console
	return v and v.open and H.visible(v.open) or false
end
-- the small window beside the big button, the phone shut
local function small(w, d)
	d.W.Drive.Button.KeepClosed(true)
	d.W.UI.Toggle(false)
	w:advance(2)
	local m = d.env.WuberDriveMini
	ok(m and m:IsVisible(), "control: the small window shows")
	return m
end

for _, simple in ipairs({ true, false }) do
	local mode = simple and "Simple" or "Advanced"
	test("v300 first step: " .. mode .. ", nobody here: both windows say how to get clickers, with a button that can be clicked", function()
		local w, d = start(simple)
		eq(d.W.Drive.CrewStops(), true, "control: Open would be refused")
		local b = wizard(d).main
		eq(b.label:GetText(), "Invite a friend")
		ok(H.visible(b) and not b.inactive, "the big window's button is live")
		ok(not openPill(d), "no grey Open beside it")
		local m = small(w, d)
		eq(m.close.label.wuberText, "Crew", "the small window: the same step")
		ok(not m.close.inactive, "and live")
		d:clickOn(m.close)
		w:advance(1)
		eq(d.W.UI.state.tab, "Drive")
		ok(d.W.Mod("UI.Driver.Crew") and #d:findText("Your crew", false, true) + #d:findText("Crew", false, true) > 0, "the crew page, where their own characters and friends are added")
		T.clean(w)
	end)

	test("v300 first step: " .. mode .. ", two friends stand here: both windows take them along", function()
		local w, d = start(simple, true)
		local b = wizard(d).main
		eq(b.label:GetText(), "Start")
		ok(H.visible(b) and not b.inactive, "the big window's button is live")
		ok(not openPill(d), "no grey Open beside it")
		local m = small(w, d)
		eq(m.close.label.wuberText, "Add to crew", "the small window: the same two")
		ok(not m.close.inactive, "and live")
		d:clickOn(m.close)
		w:advance(1)
		eq(d.W.Drive.CrewStops(), false, "they are the crew now")
		T.clean(w)
	end)
end
