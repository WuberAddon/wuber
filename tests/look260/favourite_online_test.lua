-- (2.6.0) Favourite driver online: when a driver on the rider's favourites list is heard starting to drive (open), one
-- quiet toast with their name and a Ride button (the toast style Wuber already uses; the Ride button opens that driver to
-- book). At most once per driver every 2 hours (W.db.toastAt, so a /reload does not repeat it), never in combat (held
-- until the fight ends) and never inside an instance (dropped there). A setting, on by default, in Settings > Riding
-- beside the other ride notices, found by search. Built only from the beacons Wuber already hears: nothing new is sent.
-- Before this change: test 1 failed (no Ride button, a sound), 2 failed (a second toast after 10 minutes), 3 failed
-- (a toast inside an instance), 5 and 6 failed (no setting); 4 and 7 are guards.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KEY = "anita lift"
local LABEL = "Favourite drivers online"

-- a driver (Anita) and a rider who made her a favourite; FAV_ONLINE counted on the rider
local function setup(opts)
	opts = opts or {}
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.favToasts = 0
	r.W.Listen("FAV_ONLINE", function() r.favToasts = r.favToasts + 1 end)
	if opts.fav ~= false then r.W.ToggleFav(T.ANITA) end
	return w, d, r
end

-- the driver opens; the toast is collected for 4 s
local function opens(w, d)
	T.goOnline(d)
	w:advance(2)
end

local function closes(w, d, wait)
	d.W.Driver.SetOnline(false)
	w:advance(wait or 60)
end

-- the favourite toast's text and its Ride button (a pill on the same card), or nil
local function toast(r)
	local txt = r:findText("Anita.-online")[1]
	if not txt then return nil end
	local card = txt:GetParent()
	for _, fs in ipairs(r:findText("Ride", false, true)) do
		local pill = fs:GetParent()
		if pill and pill:GetParent() == card then return txt, pill end
	end
	return txt, nil
end

test("favourite online 1: one quiet toast with the driver's name and a Ride button that opens her to book", function()
	local w, d, r = setup()
	local before = #r.sounds
	opens(w, d)
	eq(r.favToasts, 1, "one FAV_ONLINE")
	local txt, ride = toast(r)
	ok(txt ~= nil, "the toast names the driver: " .. T.list(r:visibleTexts(), " | "))
	ok(ride ~= nil, "the toast has a Ride button")
	eq(#r.sounds, before, "quiet: no sound")
	if ride then
		r:clickOn(ride)
		w:advance(1)
		local ui = r.W.UI.state
		ok(ui.win and ui.win:IsShown(), "the Ride click opened Wuber")
		eq(ui.confirmKey, KEY, "on that driver, to book")
		eq(r:findText("Anita.-online")[1], nil, "the toast went away")
	end
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("favourite online 2: at most once per driver every 2 hours, kept over a /reload", function()
	local w, d, r = setup()
	opens(w, d)
	eq(r.favToasts, 1, "the first toast")
	ok(type(r.W.db.toastAt["fav:" .. KEY]) == "number", "saved in W.db.toastAt (a /reload keeps it)")
	closes(w, d)
	opens(w, d)
	eq(r.favToasts, 1, "not again a minute later")
	closes(w, d, 600)
	opens(w, d)
	eq(r.favToasts, 1, "not again after 10 minutes either")
	closes(w, d)
	r.W.db.toastAt["fav:" .. KEY] = r.W.db.toastAt["fav:" .. KEY] - 7200 -- two hours on
	opens(w, d)
	eq(r.favToasts, 2, "again after 2 hours")
	T.clean(w)
end)

test("favourite online 3: never inside an instance (dropped, not held, nothing stamped)", function()
	local w, d, r = setup()
	r.player.instance = "party"
	opens(w, d)
	eq(r.favToasts, 0, "no toast in a dungeon")
	eq(r.W.db.toastAt["fav:" .. KEY], nil, "nothing stamped: the next time she opens can still say so")
	r.player.instance = nil
	w:advance(10)
	eq(r.favToasts, 0, "not held for later: she was already driving")
	closes(w, d)
	opens(w, d)
	eq(r.favToasts, 1, "out of the instance, the next time she opens")
	T.clean(w)
end)

test("favourite online 4: never in combat: held until the fight ends (guard)", function()
	local w, d, r = setup()
	w:enterCombat(r)
	opens(w, d)
	eq(r.favToasts, 0, "none in combat")
	w:leaveCombat(r)
	w:advance(2)
	eq(r.favToasts, 1, "after the fight")
	T.clean(w)
end)

test("favourite online 5: the setting is on by default, sits in Settings > Riding with the other ride notices, and search finds it", function()
	local w, d, r = setup()
	ok(r.W.db.favOnline ~= false, "on by default")
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.OpenSettings("riding")
	w:advance(1)
	local st = r.W.UI.settings
	local sw = st.controls.favOnline
	ok(sw ~= nil, "the switch is in Settings")
	if not sw then T.clean(w) return end
	local row = sw.row or sw:GetParent()
	eq(row.label and row.label:GetText(), LABEL, "the row's words")
	eq(sw.on, true, "the switch shows on")
	-- the Riding page, right after Flight offers (the flight master notices)
	local page, f = nil, row
	while f do
		if f == st.riding then page = f break end
		f = f:GetParent()
	end
	ok(page == st.riding, "on the Riding page")
	local at, flight
	for i, rec in ipairs(st.index) do
		if rec.label == LABEL then at = i end
		if rec.label == "Flight offers" then flight = i end
	end
	ok(at and flight and at == flight + 1, "next to Flight offers: " .. tostring(flight) .. " / " .. tostring(at))
	local Find = r.W.Mod("UI.Settings.Find")
	for _, words in ipairs({ "favourite", "favorite", "heart", "notify" }) do
		local hit = false
		for _, m in ipairs(Find.match(words)) do if m.label == LABEL then hit = true end end
		ok(hit, "search finds it by " .. words)
	end
	-- a click turns it off; a second click on again
	r:scrollIntoView(sw)
	r:clickOn(sw)
	w:advance(0.6)
	eq(r.W.db.favOnline, false, "the click turned it off (saved)")
	r:clickOn(sw)
	w:advance(0.6)
	eq(r.W.db.favOnline, true, "a second click turns it on")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("favourite online 6: setting off: no favourite toast; a watched place still tells", function()
	local w, d, r = setup()
	r.W.db.favOnline = false
	r.W.ToggleWatch("Ratchet")
	local hits = 0
	r.W.Listen("WATCH_HIT", function() hits = hits + 1 end)
	opens(w, d)
	w:advance(8)
	eq(r.favToasts, 0, "no FAV_ONLINE")
	eq(r:findText("Anita is online")[1], nil, "no favourite toast")
	eq(hits, 1, "the watched place's own toast is not this setting's")
	T.clean(w)
end)

test("favourite online 7: nothing new on the network (the rider sends the same with or without a favourite)", function()
	local function run(fav)
		local w, d, r = setup({ fav = fav })
		local before = r.sent or 0
		opens(w, d)
		w:advance(10)
		local n = (r.sent or 0) - before
		T.clean(w)
		return n
	end
	eq(run(true), run(false), "the same number of addon messages")
end)
