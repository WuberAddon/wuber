-- tests/v3_slots/covers_test.lua: UI.Cover, UI.Covered, UI.HoldSlots, UI.ReleaseSlots and a click on an invisible button that a
-- fight left behind (UI/Secure.lua), and the big summon button's place under a cover. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots/setup.lua")(T)
local C = X.C

local function requestScene(opts)
	local S = X.scene(opts)
	S.b = X.button(S)
	S.UI.Slot("request", S.b, S.offer)
	X.settle(S)
	S.over = S.env.WuberRequestButton
	ok(H.visible(S.over), "control: the invisible button is up")
	return S
end

test("covers: a frame over the button takes the invisible one away, and it is back as soon as the place is clear", function()
	local S = requestScene()
	local card = X.cover(S, 280, 290)
	ok(H.visible(S.over), "a frame nobody told of covers nothing")
	eq(S.UI.Covered(S.b), false, "nor by the question")
	S.UI.Cover(card, true)
	eq(S.UI.Covered(S.b), true, "covered")
	ok(not H.visible(S.over), "the invisible button is away at once")
	S.UI.Cover(card, true)
	S.UI.Cover(card, true)
	card:Hide()
	eq(S.UI.Covered(S.b), false, "a hidden frame covers nothing, though it was told of three times")
	ok(H.visible(S.over), "back at once")
	card:Show()
	eq(S.UI.Covered(S.b), true, "shown again: covered again")
	S.UI.Cover(card, false)
	S.UI.Cover(card, false)
	eq(S.UI.Covered(S.b), false, "told off")
	ok(H.visible(S.over), "back")
	T.clean(S.w)
end)

test("covers: beside the button, behind it, or around it (a sheet with its own button) is no cover", function()
	local S = requestScene()
	local beside = X.cover(S, 501, 290)
	S.UI.Cover(beside, true)
	eq(S.UI.Covered(S.b), false, "beside it")
	local behind = X.cover(S, 280, 290)
	S.b:SetFrameLevel(80)
	S.UI.Cover(behind, true)
	eq(S.UI.Covered(S.b), false, "behind it")
	ok(H.visible(S.over), "the invisible button stays")
	local sheet = X.cover(S, 600, 400, 400, 200, 60)
	local own = X.button(S, 650, 450, sheet)
	S.UI.Cover(sheet, true)
	eq(S.UI.Covered(own), false, "a sheet never covers its own button")
	local upper = X.cover(S, 640, 440, 400, 200, 200)
	S.UI.Cover(upper, true)
	eq(S.UI.Covered(own), true, "a second one above it does")
	T.clean(S.w)
end)

test("covers: with a card over its edge the rest of Request asks, without the whisper; the card's part asks nobody", function()
	local S = requestScene()
	S.UI.Cover(X.cover(S, 280, 290), true) -- (over the left 40 of the button)
	S.w:advance(0.2)
	local sent = X.press(S, 310, 320)
	X.asked(S, sent, 0, "a press on the card")
	sent = X.press(S, 450, 320)
	X.asked(S, sent, 1, "a press on the button beside it")
	eq(#sent.whispers, 0, "without a whisper")
	T.clean(S.w)
end)

test("covers: in a fight the stuck button asks what lies under the mouse first", function()
	local S = requestScene()
	C.fightStuck(S)
	S.UI.Cover(X.cover(S, 280, 290), true)
	ok(H.visible(S.over), "control: it is stuck")
	local sent = X.press(S, 310, 320)
	X.asked(S, sent, 0, "a press where the card lies")
	sent = X.press(S, 450, 320)
	X.asked(S, sent, 1, "a press beside it")
	eq(#sent.whispers, 0, "nothing protected in a fight")
	T.clean(S.w)
end)

test("covers: StillTrue says covered, but not to a click that reached the drawn button", function()
	local S = requestScene()
	S.UI.Cover(X.cover(S, 280, 290), true)
	local yes, why = S.UI.StillTrue("request", S.offer)
	eq(yes, false, "covered") eq(why, "covered", "why")
	eq((S.UI.StillTrue("request", S.offer, true)), true, "the click was there: nothing lay over it")
	T.clean(S.w)
end)

test("covers: a real card (UI.Float) over a slot's button takes the slot away while it is up, and gives it back", function()
	local S = requestScene()
	local card = S.UI.Float("WuberTestCard", { near = "top", title = "Tip", width = 200, at = function() return 250, 280 end })
	ok(card:Open(true), "control: open")
	X.settle(S)
	ok(not H.visible(S.over), "the invisible button is away")
	eq(S.UI.SlotButtons().request, S.b, "the drawn one is still the slot's")
	card:Close()
	X.settle(S)
	ok(H.visible(S.over), "back when it is closed")
	X.asked(S, (X.click(S, S.b)), 1, "and it asks")
	T.clean(S.w)
end)

-- holds --------------------------------------------------------------------------

test("holds: Request goes on following its button; the others wait, and the hold ends by itself", function()
	local S = X.scene()
	S.W.Error = function(where, what) S.errors[#S.errors + 1] = where .. ": " .. what end
	local a, b = X.button(S, 300, 300), X.button(S, 700, 500)
	S.UI.Slot("request", a, S.offer)
	S.UI.Slot("share", b, {}) -- (refused: share has its own call)
	S.W.Eats.TargetMacro = function() return "/target Hungry" end
	S.UI.Slot("eatsTarget", b, { key = "hungry", name = "Hungry" })
	X.settle(S)
	local target = S.env.WuberEatsTargetButton
	ok(H.visible(target), "control: Target is up")
	eq(S.UI.HoldSlots("test", 5), true, "held")
	ok(not H.visible(target), "Target waits")
	ok(H.visible(S.env.WuberRequestButton), "Request does not")
	S.w:advance(1.1)
	ok(H.visible(target), "a second at most, by itself")
	S.UI.HoldSlots("test", 1)
	S.UI.HoldSlots("another", 1)
	S.UI.ReleaseSlots("test")
	ok(not H.visible(target), "one of two let go")
	S.UI.ReleaseSlots("another")
	ok(H.visible(target), "both")
	eq(S.UI.ReleaseSlots("another"), false, "nothing left to let go")
	eq(S.UI.HoldSlots("test"), false, "seconds are needed")
	eq(S.UI.HoldSlots(nil, 1), false, "and an owner")
	ok(H.visible(target), "neither holds anything")
end)

test("holds: a hold never cuts short what another part of the window is moving", function()
	local S = X.scene()
	local ui = S.UI.state
	ui.animUntil = S.env.GetTime() + 0.6
	local was = ui.animUntil
	S.UI.HoldSlots("test", 0.2)
	eq(ui.animUntil, was, "the later end counts")
	S.UI.ReleaseSlots("test")
	eq(ui.animUntil, was, "and stays")
	S.UI.HoldSlots("test", 1)
	ok(ui.animUntil > was, "longer")
	S.UI.ReleaseSlots("test")
	eq(ui.animUntil, was, "back to the other's")
	T.clean(S.w)
end)

-- A stuck button --------------------------------------------------------------------

-- The invisible button of slot `was` is stuck where button b is, and b is `is` now.
local function pair(was, is)
	local S = X.scene()
	S.b = X.button(S)
	S.acts = {}
	local W = S.W
	W.Driver.AdvertClicked = function(which) S.acts[#S.acts + 1] = which end
	W.Eats.TargetMacro = function() return "/target Hungry" end
	W.Eats.TargetClicked = function(done) S.acts[#S.acts + 1] = "eatsTarget " .. tostring(done) end
	W.Driver.AdvertPlan = function() return nil end
	local shown = { request = S.offer, cancel = {}, go = {}, advert = {}, eatsTarget = { key = "hungry", name = "Hungry" } }
	if was == "cancel" then
		-- (Cancel's button is laid only while there is something to cancel)
		local ride = W.RequestRide(S.akey)
		ok(ride, "control: a ride")
	end
	S.UI.Slot(was, S.b, shown[was])
	X.settle(S)
	S.stuck = S.env[({ request = "WuberRequestButton", cancel = "WuberCancelButton", go = "WuberGoButton", advert = "WuberAdvertButton",
		eatsTarget = "WuberEatsTargetButton" })[was]]
	ok(H.visible(S.stuck), "control: " .. was .. " is up")
	C.fightStuck(S)
	S.b:Hide()
	if was == "cancel" then W.CancelRide() W.ClearRide() end
	S.next = X.button(S)
	if is == "cancel" then ok(W.RideActive() or W.RequestRide(S.akey), "control: a ride") end
	S.UI.Slot(is, S.next, shown[is])
	S.w:advance(1)
	eq(S.r:topAt(S.next), S.stuck, "control: the stuck button lies over the new one")
	return S
end

for _, was in ipairs({ "request", "cancel", "go", "advert", "eatsTarget" }) do
	for _, is in ipairs({ "request", "cancel", "go", "advert", "eatsTarget" }) do
		if was ~= is then
			test(("stuck: %s is stuck, %s is drawn there now: the click does what is drawn"):format(was, is), function()
				local S = pair(was, is)
				local active = S.W.RideActive()
				local sent = X.click(S, S.next)
				eq(#sent.asks, is == "request" and 1 or 0, "asks")
				eq(S.W.RideActive() == true, is == "request", "a ride (before: " .. tostring(active) .. ")")
				eq(S.acts[1], ({ go = "go", advert = "advert", eatsTarget = "eatsTarget false" })[is], "the act of the button drawn")
				eq(#S.acts, (is == "request" or is == "cancel") and 0 or 1, "and no other")
				eq(#sent.whispers, 0, "nothing protected in a fight")
				T.clean(S.w)
			end)
		end
	end
end

test("stuck: with no drawn button under the mouse it asks nobody and cancels nothing", function()
	local S = requestScene()
	C.fightStuck(S)
	S.b:Hide()
	local sent, said = X.press(S, 400, 320)
	X.asked(S, sent, 0, "a press on nothing")
	eq(said, "Can't request in combat", "said, as before 3.0.0")
	T.clean(S.w)
end)

test("stuck: the second half of a double-click never does the next page's act", function()
	local S = requestScene()
	C.fightStuck(S)
	local rec = H.rect(S.b)
	local x, y = rec.l + 100, rec.b + 20
	X.asked(S, (X.press(S, x, y)), 1, "the first half")
	S.b:Hide()
	local cancel = X.button(S)
	S.UI.Slot("cancel", cancel, {})
	local sent = X.press(S, x, y)
	ok(S.W.RideActive() and #sent.cancels == 0, "the second half does not cancel what the first asked for")
	S.w:advance(0.7)
	sent = X.press(S, x, y)
	ok(not S.W.RideActive() and #sent.cancels == 1, "a click after that does")
	-- and the other way round: Cancel twice never books
	cancel:Hide()
	S.b:Show()
	S.UI.Slot("request", S.b, S.offer)
	X.asked(S, (X.press(S, x, y)), 0, "the second half of a double-click on Cancel")
	S.w:advance(0.7)
	X.asked(S, (X.press(S, x, y)), 1, "a click after that")
	T.clean(S.w)
end)

test("stuck: a slot that is off says so and does nothing", function()
	local S = requestScene()
	C.fightStuck(S)
	S.UI.Slot("request", S.b, nil, "paused")
	local sent, said = X.click(S, S.b)
	X.asked(S, sent, 0, "a click")
	eq(said, "That driver has paused for now", "why")
	S.b:Hide()
	local cancel = X.button(S)
	S.UI.Slot("cancel", cancel, {})
	S.UI.Slot("cancel", cancel, nil)
	S.w:advance(1)
	sent, said = X.click(S, cancel)
	eq(#sent.cancels, 0, "a Cancel that is off cancels nothing")
	ok(said ~= nil, "and is not silent")
	T.clean(S.w)
end)

-- A list ----------------------------------------------------------------------------------

test("lists: a button that a list cuts off has its invisible one on the part that can be seen, and none when nothing can", function()
	local S = X.scene()
	local list = S.env.CreateFrame("Frame", nil, S.env.UIParent)
	list:SetSize(300, 100)
	list:SetPoint("BOTTOMLEFT", S.env.UIParent, "BOTTOMLEFT", 280, 320)
	list:SetClipsChildren(true)
	list:Show()
	local b = X.button(S, 300, 300, list) -- (its lower 20 stick out)
	S.W.Eats.TargetMacro = function() return "/target Hungry" end
	S.UI.Slot("eatsTarget", b, { key = "hungry", name = "Hungry" })
	X.settle(S)
	local over = S.env.WuberEatsTargetButton
	ok(H.visible(over), "it is up")
	local r = H.rect(over)
	ok(math.abs(r.b - 320) < 0.5 and math.abs(r.h - 20) < 0.5, "from the list's edge up (" .. r.b .. ", " .. r.h .. " tall)")
	list:SetPoint("BOTTOMLEFT", S.env.UIParent, "BOTTOMLEFT", 280, 600)
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", S.env.UIParent, "BOTTOMLEFT", 300, 300)
	S.UI.SyncSecure()
	ok(not H.visible(over), "scrolled out: none")
	T.clean(S.w)
end)

test("lists: from the first notch of the wheel until the list stands still its invisible button is away; it always comes back", function()
	local S = X.scene()
	local list = S.env.CreateFrame("Frame", nil, S.env.UIParent)
	list:SetSize(300, 400)
	list:SetPoint("BOTTOMLEFT", S.env.UIParent, "BOTTOMLEFT", 280, 200)
	list:EnableMouseWheel(true)
	list:Show()
	local b = X.button(S, 300, 300, list)
	local y, to = 300, 300
	list:SetScript("OnMouseWheel", function(_, delta) to = to + 60 * delta end)
	list:SetScript("OnUpdate", function()
		if y == to then return end
		y = math.abs(to - y) < 0.5 and to or y + (to - y) * 0.3
		b:SetPoint("BOTTOMLEFT", S.env.UIParent, "BOTTOMLEFT", 300, y)
	end)
	S.W.Eats.TargetMacro = function() return "/target Hungry" end
	S.UI.Slot("eatsTarget", b, { key = "hungry", name = "Hungry" })
	X.settle(S)
	local over = S.env.WuberEatsTargetButton
	ok(H.visible(over), "control: up")
	S.r:wheelOn(list, 1)
	ok(not H.visible(over), "away at once")
	for _ = 1, 40 do
		S.w:advance(0.05)
		if H.visible(over) then ok(math.abs(H.rect(over).b - H.rect(b).b) < 1, "never beside its button (" .. _ .. ": " .. H.rect(over).b .. ", " .. H.rect(b).b .. ")") end
	end
	ok(H.visible(over) and y == 360, "back, at the new place")
	S.r:wheelOn(list, 1)
	b:Hide()
	S.w:advance(1.2)
	b:Show()
	S.w:advance(0.2)
	ok(H.visible(over), "a button that went away meanwhile does not keep it off")
	T.clean(S.w)
end)

-- The big summon button -----------------------------------------------------------------

test("covers: the big summon button has no place on the Drive page while something lies over it", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(3)
	local slot = d.W.UI.DriveSlot()
	ok(slot and H.visible(slot), "control: it has a place")
	local at = H.rect(slot)
	local f = d.env.CreateFrame("Frame", nil, d.env.UIParent)
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(90)
	f:SetSize(100, 60)
	f:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", at.l + 10, at.b + 10)
	local synced = 0
	local real = d.W.Driver.SyncDock
	d.W.Driver.SyncDock = function(...) synced = synced + 1 return real(...) end
	d.W.UI.Cover(f, true)
	eq(d.W.UI.DriveSlot(), nil, "none while covered")
	ok(synced > 0, "and the button is told")
	f:Hide()
	eq(d.W.UI.DriveSlot(), slot, "back when the card is hidden")
	T.clean(w)
end)

test("covers: in a fight a card that opens over the big button stands above it, and goes back into its layer after", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	w:advance(3)
	local big = d.env.WuberDriveButton
	ok(big and H.visible(big), "control: the big button is up")
	local at = H.rect(big)
	local f = d.env.CreateFrame("Frame", nil, d.env.UIParent)
	f:SetFrameStrata("MEDIUM")
	f:SetFrameLevel(5)
	f:SetSize(at.w, at.h)
	f:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", at.l, at.b)
	f:EnableMouse(true)
	f:Hide()
	d.player.combat = true
	d:fire("PLAYER_REGEN_DISABLED")
	d.W.UI.Cover(f, true)
	f:Show()
	eq(d:topAt(big), f, "a click there reaches the card, not the summon")
	d.player.combat = false
	d:fire("PLAYER_REGEN_ENABLED")
	eq(f:GetFrameStrata(), "MEDIUM", "its own layer again")
	eq(f:GetFrameLevel(), 5, "and level")
	T.clean(w)
end)
