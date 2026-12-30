-- 3.0.0 "Block driver": a rider who never wants to see a driver again says so with one click, on the driver's page, on the page after a ride
-- or in the menu of the driver's row, without Advanced mode. The driver is gone everywhere, the same place takes it back, nobody is told.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local MIA, BOB = "Mia Runner", "Bob Stone"
local KEY = "mia runner"

local function words(b) return b and b:IsVisible() and (b.label.wuberText or b.label:GetText()) or nil end
-- a rider who never saw a setting, the window open on the whole list: Mia and Bob go to Ratchet, Mia is the cheaper one
local function rider(o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1365, screenH = 768, simple = true, saved = o.saved })
	w:advance(15)
	local W = r.W
	eq(W.Advanced(), false, "control: Advanced is off")
	W.db.coach, W.db.suggestions, W.db.openMapHint = true, false, true
	r.env.GetMoney = function() return 10000000 end
	local function hear(name, price)
		local key = W.Key(name)
		local d = { name = name, key = key, dest = "Ratchet", price = price, state = "open", team = 3, crew = 3, queue = 0, service = name:match("^%S+") .. "'s Rides", heard = r.env.GetTime() }
		if W.db.hidden[key] then W.hiddenDrivers[key] = d else W.drivers[key] = d end
	end
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	hear(MIA, 10000)
	hear(BOB, 10500)
	W.UI.Toggle(true)
	W.UI.Show("home")
	W.UI.HomeView("list")
	W.Fire("DRIVERS")
	W.UI.Refresh(true)
	w:advance(1)
	return w, r, W
end
local function plan(W)
	local out = {}
	for _, e in ipairs((W.Booking.Plan("Ratchet", 100000) or {}).drivers or {}) do out[#out + 1] = e.key end
	table.sort(out)
	return table.concat(out, ",")
end
local function listed(W, key)
	for _, d in ipairs(W.UI.Drivers()) do if d.key == key then return true end end
	return false
end
local function mias(W) return W.UI.state.cards[KEY] end
-- everything that leaves this window from here on: count()
local function outbox(r)
	local n = 0
	for _, at in ipairs({ { r.env.C_ChatInfo, "SendAddonMessage" }, { r.env, "SendChatMessage" }, { r.env.C_ChatInfo, "SendChatMessage" } }) do
		local real = at[1] and at[1][at[2]]
		if real then at[1][at[2]] = function(...) n = n + 1 return real(...) end end
	end
	return function() return n end
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v300 block driver: one click on the driver's page, then the same button is Undo", function()
	local w, r, W = rider()
	eq(plan(W), "bob stone,mia runner", "control: Summon me may pick either")
	W.ToggleFav(KEY)
	r:clickOn(mias(W))
	w:advance(1)
	local s = W.UI.state.screens.confirm
	eq(words(s.block), "Block driver")
	local x = s.block:GetCenter()
	local sent = outbox(r)
	r:clickOn(s.block)
	eq(sent(), 0, "nothing is sent by the click")
	w:advance(1)
	eq(W.db.hidden[KEY], true, "in the list 2.9 saved hidden drivers in")
	eq(plan(W), "bob stone", "Summon me never picks them, a favourite neither")
	eq(listed(W, KEY), false, "not in the list")
	eq(W.UI.state.screen, "confirm", "the page stays")
	eq(words(s.block), "Undo")
	eq(s.sub.wuberText or s.sub:GetText(), "Mia is blocked")
	eq(words(s.request), "See all drivers", "the big button asks nobody")
	ok(math.abs(s.block:GetCenter() - x) < 1, "Undo stands where the first button stood")
	r:clickOn(s.block)
	w:advance(1)
	eq(W.db.hidden[KEY], nil)
	eq(plan(W), "bob stone,mia runner", "back")
	eq(words(s.block), "Block driver")
	ok(words(s.request):find("Summon me", 1, true), "and can be asked again: " .. tostring(words(s.request)))
	eq(W.IsFav(KEY), true, "still a favourite")
	done(w)
end)

test("v300 block driver: a double-click neither blocks on the way in nor takes a block back", function()
	local w, r, W = rider()
	r:clickOn(mias(W))
	w:advance(0.1)
	local s = W.UI.state.screens.confirm
	ok(H.visible(s.block), "control: the page is up")
	r:clickOn(s.block)
	w:advance(0.1)
	eq(W.HiddenByMe(KEY), false, "the second half of the click that opened the page")
	w:advance(1)
	r:clickOn(s.block)
	w:advance(0.1)
	r:clickOn(s.block)
	w:advance(1)
	eq(W.HiddenByMe(KEY), true, "blocked, and not undone by the same double-click")
	done(w)
end)

test("v300 block driver: the menu of the row works without Advanced, and its words have the way back", function()
	local w, r, W = rider()
	local row = mias(W)
	local tip = type(row.wuberTip.text) == "function" and row.wuberTip.text(row) or row.wuberTip.text
	ok(tip:find("Right-click to favourite or block.", 1, true), tip)
	r:clickOn(row, "RightButton")
	w:advance(0.5)
	r:clickText("Block driver")
	w:advance(0.5)
	eq(W.HiddenByMe(KEY), true)
	ok(not (mias(W) and mias(W):IsVisible() and mias(W).key == KEY), "the row is gone")
	eq(plan(W), "bob stone")
	ok(#r:findText("Mia is blocked", false, true) > 0, "it says so")
	r:clickText("Undo")
	w:advance(1)
	eq(W.HiddenByMe(KEY), false)
	eq(listed(W, KEY), true)
	done(w)
end)

-- the page after a ride: with whom it was booked, and who cast
local function after(state, more)
	local w, r, W = rider()
	local ride = { id = "r1", driver = MIA, driverKey = KEY, dest = "Undercity", price = 5000, paid = 5000, state = state, at = r.env.GetTime(), payee = MIA, payto = "Mia", service = "Mia's Rides" }
	for k, v in pairs(more or {}) do ride[k] = v end
	W.ride = ride
	W.Fire("RIDE")
	w:advance(1)
	return w, r, W, W.UI.state.screens
end

test("v300 block driver: on the page after a ride it is the driver who was booked, and Undo is there at once", function()
	for _, more in ipairs({ { caster = "bob stone", payee = BOB, payto = "Bob" }, { unpaid = true } }) do
		local w, r, W, screens = after("done", more)
		W.UI.Show("done")
		w:advance(2)
		local s = screens.done
		eq(words(s.block), "Block driver")
		ok(H.rect(s.block).b > H.rect(s.done).b + H.rect(s.done).h, "not beside Done")
		r:clickOn(s.block)
		w:advance(1)
		eq(W.HiddenByMe(KEY), true, "the one who was booked")
		eq(W.HiddenByMe("bob stone"), false, "not the Warlock of the crew who cast")
		eq(words(s.block), "Mia is blocked · Undo")
		r:clickOn(s.block)
		w:advance(1)
		eq(W.HiddenByMe(KEY), false)
		done(w)
	end
end)

-- (with that driver's window closed no list and no page shows them any more, and Trips has no block: this page is the only place left)
test("v300 block driver: on the page of a gifted ride too, also when the driver has closed; a press by mistake is taken back on the spot", function()
	local w, r, W, screens = after("done", { gifted = true, price = 0, paid = false })
	W.db.giftSaved = { id = "r1", saved = 5000 }
	W.db.favs[KEY] = MIA
	W.drivers[KEY] = nil
	W.Fire("DRIVERS")
	W.UI.Show("done")
	w:advance(2)
	local s = screens.done
	ok(#r:findText("Mia gave you this ride") > 0, "control: the page of a gift")
	eq(listed(W, KEY), false, "control: the driver has closed")
	eq(words(s.block), "Block driver")
	ok(H.rect(s.block).b > H.rect(s.done).b + H.rect(s.done).h, "not beside Done")
	r:clickOn(s.block)
	w:advance(0.2)
	r:clickOn(s.block)
	w:advance(1)
	eq(words(s.block), "Mia is blocked · Undo", "a double-click blocks once, and the page says what happened")
	ok(#r:findText("Mia gave you this ride") > 0, "the page stays")
	r:clickOn(s.block)
	w:advance(1)
	eq(W.HiddenByMe(KEY), false, "taken back")
	eq(words(s.block), "Block driver")
	eq(W.db.favs[KEY], MIA, "and still a favourite")
	done(w)
end)

test("v300 block driver: not while a ride goes on, on no page and in no menu", function()
	for _, state in ipairs({ "requesting", "accepted", "ingroup", "portal", "arrived", "paying" }) do
		local w, r, W = after(state)
		local d = W.Mod("UI.Rider.Confirm").Data({ view = "driver", key = "bob stone" })
		eq(d.block, nil, state)
		local ok1, why = W.UI.Act(W.Mod("UI.Rider.Cards"), "block", KEY)
		eq(ok1, false, state .. ": refused")
		eq(why, "ride")
		eq(W.HiddenByMe(KEY), false)
		done(w)
	end
end)

test("v300 block driver: somebody hidden in 2.9 stays blocked, and Settings brings everybody back", function()
	local w, r, W = rider({ saved = { Wuber = { hidden = { [KEY] = true } } } })
	eq(W.HiddenByMe(KEY), true)
	eq(plan(W), "bob stone")
	eq(listed(W, KEY), false)
	W.UI.OpenSettings("riding")
	w:advance(1)
	ok(#r:findText("Blocked drivers", false, true) > 0, "a row in Settings")
	ok(#r:findText("1 driver is blocked.", false, true) > 0)
	r:clickText("Unblock all")
	w:advance(1)
	eq(W.HiddenByMe(KEY), false)
	eq(plan(W), "bob stone,mia runner")
	-- one click unblocks everybody, so it can be taken back for a few seconds
	r:clickText("Undo")
	w:advance(1)
	eq(W.HiddenByMe(KEY), true, "Undo: blocked again")
	eq(plan(W), "bob stone")
	ok(#r:findText("1 driver is blocked.", false, true) > 0, "and the row says so")
	done(w)
end)

test("v300 block driver: a blocked favourite who opens gives no note, and hears nothing of it", function()
	for _, blocked in ipairs({ false, true }) do
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA)
		local r = T.rider(w, T.TESTCHAR, { simple = true })
		T.settle(w)
		local notes = 0
		r.W.Listen("FAV_ONLINE", function() notes = notes + 1 end)
		r.W.ToggleFav(T.ANITA)
		if blocked then eq(r.W.Mod("UI.Rider.Cards").Acts.block(r.W.Key(T.ANITA)), true) end
		T.goOnline(d)
		w:advance(5)
		eq(notes, blocked and 0 or 1, tostring(blocked))
		eq(r.W.drivers[r.W.Key(T.ANITA)] == nil, blocked, "on the map and in the lists")
		T.clean(w)
	end
end)
