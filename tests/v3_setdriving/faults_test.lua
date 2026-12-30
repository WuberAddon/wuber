-- Proofs of the review of Settings > Driving at 42bba75: each is red there and green with its patch.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local function open(before)
	local w = T.newWorld()
	local c = T.driver(w, T.BOB)
	T.settle(w)
	c.W.db.coach = true
	if before then before(c) end
	c.W.SetAdvanced(true)
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings("driving")
	w:advance(1)
	return w, c, c.W.UI.settings
end
local function press(w, c, b) ok(c:scrollIntoView(b, 200), "in view") c:clickOn(b) w:advance(0.5) end
local function typed(w, c, f, text, enter)
	c:scrollIntoView(f, 200)
	c:clickOn(f.edit)
	f.edit:SetText(text)
	if enter then f.edit:GetScript("OnEnterPressed")(f.edit) end
	w:advance(0.5)
end
local function lowOpen(c) c.W.Drive.SetOpt("skipLowOffers", false) end

test("setdriving review 1a: the lowest price says what holds now, also after words that were no price", function()
	local w, c, st = open(lowOpen)
	local low = st.controls["drive.lowestPrice"]
	typed(w, c, low, "abc", true)
	ok(low.row.subText:find("isn't a price", 1, true), "refused, and it says so")
	press(w, c, st.controls["drive.skipLowOffers"])
	ok(not low.disabled, "still usable (3.0.0)")
	eq(low.row.subText, "Empty: lower offers are skipped.")
	T.clean(w)
end)
test("setdriving review 1b: 'That isn't a price' is gone when Settings is opened again", function()
	local w, c, st = open(lowOpen)
	local low = st.controls["drive.lowestPrice"]
	typed(w, c, low, "abc", true)
	c.W.UI.CloseSettings()
	w:advance(1)
	c.W.UI.OpenSettings("driving")
	w:advance(1)
	eq(low.row.subText, "Empty: off.")
	T.clean(w)
end)
test("setdriving review 2: a price still being typed is kept when the skip switch is clicked, as in 2.9.6", function()
	local w, c, st = open(lowOpen)
	typed(w, c, st.controls["drive.lowestPrice"], "1g 50s")
	press(w, c, st.controls["drive.skipLowOffers"])
	eq(c.W.Drive.opts().skipLowOffers, true)
	eq(c.W.Char().lowestPrice, 15000)
	c.W.UI.CloseSettings()
	w:advance(1)
	eq(c.W.Drive.opts().skipLowOffers, true, "and the switch stays as it was clicked")
	T.clean(w)
end)
test("setdriving review 3: Open with my crew on call is found by its own words also while it can't be used, as in 2.9.6", function()
	local w, c = open()
	for _, words in ipairs({ "friends", "busy", "clickers nearby", "Open with my crew on call" }) do
		local hit = false
		for _, m in ipairs(c.W.Mod("UI.Settings.Find").match(words)) do hit = hit or m.label == "Open with my crew on call" end
		ok(hit, "found by " .. words)
	end
	T.clean(w)
end)
