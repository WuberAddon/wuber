-- 2.6.3 step 10b: "Heard in chat" sellers shown by default when no Wuber driver is open,
-- one-time 2.6.3 migration in W.InitDB, and renamed Settings switch "Show sellers heard in chat".
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local HEADING = "Heard in chat"
local NOTE = "Not Wuber drivers. Wuber can't check what they wrote in public chat."
local SWITCH = "Show sellers heard in chat"

local function has(r, needle)
	for _, t in ipairs(r:visibleTexts()) do
		if t:find(needle, 1, true) then return t end
	end
	return nil
end

local function say(w, who, text)
	w:chatFrom(who, text, "CHANNEL", "Trade")
end

test("heard 263: new install defaults heardSellers to true and sets heardSellersFor", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	eq(r.W.DEFAULTS.heardSellers, true, "W.DEFAULTS.heardSellers is true")
	eq(r.W.db.heardSellers, true, "new install has heardSellers = true")
	eq(r.W.db.heardSellersFor, "2.6.3", "new install records heardSellersFor = 2.6.3")
	T.clean(w)
end)

test("heard 263: old saved file with heardSellers false becomes true once, then stays off across reload and second login", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	-- Simulate pre-2.6.3 SavedVariables (no heardSellersFor marker, heardSellers = false)
	r.env.WuberDB = { heardSellers = false }
	r.W.InitDB()
	eq(r.W.db.heardSellers, true, "old file false becomes true once")
	eq(r.W.db.heardSellersFor, "2.6.3", "marker written")

	-- Player switches it off; reload and second login must keep it off
	r.W.db.heardSellers = false
	r.W.InitDB()
	eq(r.W.db.heardSellers, false, "stays off over reload")
	r.W.InitDB()
	eq(r.W.db.heardSellers, false, "stays off over second login")
	T.clean(w)
end)

test("heard 263: shown when no Wuber driver is open, hidden when a Wuber driver is open", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)

	r.W.UI.Toggle(true)
	w:advance(2.5)
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	w:advance(3)
	ok(has(r, HEADING), "shown when no Wuber driver is open")
	ok(has(r, NOTE), "non-driver note shown")
	ok(has(r, "Dan Seller"), "seller row shown")

	-- Open a Wuber driver: Heard in chat hides
	T.goOnline(d)
	w:advance(3)
	eq(has(r, HEADING), nil, "hidden while a Wuber driver is open")
	eq(has(r, "Dan Seller"), nil, "seller row hidden while a Wuber driver is open")

	-- Driver pauses (no Wuber driver is open): Heard in chat shows again
	d.W.Drive.SetPaused(true)
	w:advance(3)
	ok(has(r, HEADING), "shown again when driver is paused (not open)")
	ok(has(r, "Dan Seller"), "seller row shown again when driver is paused")

	T.clean(w)
end)

test("heard 263: Settings switch is renamed; a row of Advanced mode (3.0.0)", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.SetAdvanced(false)
	eq(r.W.Advanced(), false, "starts in Simple mode")
	r.W.UI.Toggle(true)
	w:advance(1)
	r.W.UI.OpenSettings("riding")
	w:advance(1)
	ok(r.W.UI.settings.controls.heardSellers ~= nil, "heardSellers control exists")
	ok(not has(r, SWITCH), "not in Simple")
	r.W.SetAdvanced(true)
	w:advance(1)
	ok(has(r, SWITCH), "new label 'Show sellers heard in chat' is shown")
	eq(has(r, "(preview)"), nil, "no '(preview)' suffix")
	T.clean(w)
end)
