-- Real-click probes (via Client:clickOn) for Rider Wrapped, InFlight, and HomeMap.
-- Note: Wuber/UI/Commands.lua has no visible clickable controls of its own (only a hidden SecureActionButtonTemplate probe for W.SelfTest).
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isShown(f)
	return f ~= nil and f.IsShown ~= nil and f:IsShown() == true
end

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 1. Wuber/UI/Rider/Wrapped.lua
---------------------------------------------------------------------------

local function seedWrappedRides(ctx, monthsBack)
	local W = ctx.W
	local now = ctx.c.env.date("*t")
	local y, m = now.year, now.month
	W.db.rides = {}
	for k = 1, (monthsBack or 1) do
		m = m - 1
		if m < 1 then m = 12; y = y - 1 end
		local base = ctx.c.env.time({ year = y, month = m, day = 15, hour = 12, min = 0, sec = 0 })
		for i = 1, 3 do
			W.db.rides[#W.db.rides + 1] = {
				dest = i == 1 and "Orgrimmar" or (i == 2 and "Ratchet" or "Undercity"),
				from = "Crossroads",
				driver = "Mia Runner",
				price = 5000,
				at = base + i * 3600,
				saved = 180,
				stars = 5,
			}
		end
	end
end

local function openTrips(ctx, wide)
	local W = ctx.W
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Trips")
	if wide then
		W.db.fold = { v = 1, pages = { trips = true }, narrow = false }
	else
		W.db.fold = { v = 1, pages = {}, narrow = true }
	end
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	ctx.w:advance(0.5)
end

test("buttons b15 Wrapped: Wrapped card opens story", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	-- Force day <= 10 so Wrapped.Due() returns last month
	local realDate = ctx.c.env.date
	ctx.c.env.date = function(fmt, t)
		if fmt == "*t" and not t then
			local d = realDate("*t")
			d.day = 5
			return d
		end
		return realDate(fmt, t)
	end
	seedWrappedRides(ctx, 1)
	W.db.wrapped = nil
	openTrips(ctx, false)
	local card = W.UI.trips and W.UI.trips.wrapCard
	ok(isVisible(card), "Wrapped card is visible on Trips")
	ctx.c:clickOn(card)
	ctx.w:advance(0.5)
	local Wrapped = W.Mod("UI.Rider.Wrapped")
	ok(Wrapped.Shown(), "clicking Wrapped card opened Wrapped story")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 Wrapped: Wrapped chip left-click opens newest month and right-click opens month before", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	seedWrappedRides(ctx, 2)
	W.db.wrapped = { seen = "9999-12", shared = {} }
	openTrips(ctx, false)
	local Wrapped = W.Mod("UI.Rider.Wrapped")
	local months = Wrapped.Months()
	ok(#months >= 2, "at least two months with rides")
	local chip = W.UI.trips and W.UI.trips.wrapChip
	ok(isVisible(chip), "Wrapped chip is visible on Trips")

	ctx.c:clickOn(chip, "LeftButton")
	ctx.w:advance(0.5)
	ok(Wrapped.Shown(), "left-clicking Wrapped chip opened story")
	local firstKey = Wrapped.Story().key
	eq(firstKey, string.format("%04d-%02d", months[1].year, months[1].month), "left-click opened newest month")

	Wrapped.Close()
	ctx.w:advance(0.2)
	ctx.c:clickOn(chip, "RightButton")
	ctx.w:advance(0.5)
	ok(Wrapped.Shown(), "right-clicking Wrapped chip opened story")
	local secondKey = Wrapped.Story().key
	eq(secondKey, string.format("%04d-%02d", months[2].year, months[2].month), "right-click opened previous month")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 Wrapped: story right/left halves navigate slides", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	seedWrappedRides(ctx, 1)
	openTrips(ctx, false)
	local Wrapped = W.Mod("UI.Rider.Wrapped")
	local months = Wrapped.Months()
	ok(Wrapped.Open(months[1].year, months[1].month), "Wrapped story opened")
	ctx.w:advance(0.3)
	local st = Wrapped.Story()
	eq(st.index, 1, "starts on slide 1")

	ok(isVisible(st.right), "right tap half is visible")
	ctx.c:clickOn(st.right)
	ctx.w:advance(0.3)
	eq(st.index, 2, "clicking right half advanced to slide 2")

	ok(isVisible(st.left), "left tap half is visible")
	ctx.c:clickOn(st.left)
	ctx.w:advance(0.3)
	eq(st.index, 1, "clicking left half returned to slide 1")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 Wrapped: Share pill on summary slide shares to party and records shared month", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	W.InGroup = function() return true end
	seedWrappedRides(ctx, 1)
	openTrips(ctx, false)
	local Wrapped = W.Mod("UI.Rider.Wrapped")
	local months = Wrapped.Months()
	ok(Wrapped.Open(months[1].year, months[1].month), "Wrapped story opened")
	local st = Wrapped.Story()
	for _ = 1, #st.slides - 1 do Wrapped.Next() end
	ctx.w:advance(0.3)
	ok(isVisible(st.share), "Share pill is visible on summary slide")
	ok(st.shareLine ~= nil, "shareLine is populated before click")
	ctx.c:clickOn(st.share)
	ctx.w:advance(0.3)
	eq(st.shareLine, nil, "clicking Share cleared shareLine")
	ok(W.db.wrapped and W.db.wrapped.shared and W.db.wrapped.shared[st.key] ~= nil, "clicking Share recorded shared month")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 Wrapped: unfolded summary row jumps to slide and summary close hides story", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	seedWrappedRides(ctx, 1)
	openTrips(ctx, true)
	local Wrapped = W.Mod("UI.Rider.Wrapped")
	local months = Wrapped.Months()
	ok(Wrapped.Open(months[1].year, months[1].month), "Wrapped story opened unfolded")
	ctx.w:advance(0.3)
	local st = Wrapped.Story()
	local sum = Wrapped.Summary()
	ok(isVisible(sum), "unfolded summary pane is visible")
	eq(st.index, 1, "starts on slide 1")

	local row3 = sum.rows and sum.rows[3]
	ok(isVisible(row3), "summary row 3 is visible")
	ctx.c:clickOn(row3)
	ctx.w:advance(0.3)
	eq(st.index, 3, "clicking summary row 3 jumped to slide 3")

	ok(isVisible(sum.close), "summary close button is visible")
	ctx.c:clickOn(sum.close)
	ctx.w:advance(0.3)
	ok(not Wrapped.Shown(), "clicking summary close hid story")
	ok(not isShown(sum), "clicking summary close hid summary pane")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 2. Wuber/UI/InFlight.lua
---------------------------------------------------------------------------

local function setupInFlightCard(ctx)
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.db.flightOffers = true
	W.db.midFlight = true
	W.UI.MayOpen = function() return true end
	W.OnTaxi = function() return true end
	W.FlightLeft = function() return 240, "Tarren Mill" end
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		short = "Mia",
		dest = "Tarren Mill",
		price = 5000,
		state = "open",
		team = 3,
		heard = c.env.GetTime(),
	}
	local InFlight = W.Mod("UI.InFlight")
	ok(InFlight.Check() == true, "InFlight.Check showed offer card")
	w:advance(0.3)
	local card = InFlight.Card()
	ok(isShown(card), "InFlight card is shown")
	return InFlight, card
end

test("buttons b15 InFlight: Book button opens confirm screen and hides card", function()
	local ctx = Lib.newWorld()
	local _, card = setupInFlightCard(ctx)
	ok(isVisible(card.book), "Book button is visible")
	ctx.c:clickOn(card.book)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Book hid InFlight card")
	eq(ctx.W.UI.state.screen, "confirm", "clicking Book opened confirm screen")
	eq(ctx.W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 InFlight: Close button hides card", function()
	local ctx = Lib.newWorld()
	local _, card = setupInFlightCard(ctx)
	ok(isVisible(card.x), "Close button is visible")
	ctx.c:clickOn(card.x)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Close hid InFlight card")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 InFlight: Don't show link disables midFlight, hides card and toasts", function()
	local ctx = Lib.newWorld()
	local _, card = setupInFlightCard(ctx)
	ok(isVisible(card.never), "Don't show link is visible")
	ctx.c:clickOn(card.never)
	ctx.w:advance(0.5)
	eq(ctx.W.db.midFlight, false, "midFlight disabled")
	ok(not isShown(card), "clicking Don't show hid InFlight card")
	local vis = table.concat(ctx.c:visibleTexts(), " | ")
	ok(vis:find("No more offers while you fly", 1, true) ~= nil, "toast confirms mid-flight offers disabled")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 3. Wuber/UI/Rider/HomeMap.lua
---------------------------------------------------------------------------

local function openHome(ctx)
	local W = ctx.W
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply() end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	ctx.w:advance(0.5)
end

test("buttons b15 HomeMap: driver pin opens confirm screen for that driver", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local mapID = c.env.C_Map.GetBestMapForUnit("player")
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		short = "Mia",
		dest = "Undercity",
		price = 5000,
		state = "open",
		team = 3,
		mapID = mapID,
		x = 0.55,
		y = 0.45,
		heard = c.env.GetTime(),
	}
	openHome(ctx)
	local m = W.UI.state and W.UI.state.screens and W.UI.state.screens.home and W.UI.state.screens.home.map
	local pin = m and m.pins and m.pins[1]
	ok(isVisible(pin), "driver pin is visible on Home map")
	c:clickOn(pin)
	ctx.w:advance(0.5)
	eq(W.UI.state.screen, "confirm", "clicking driver pin opened confirm screen")
	eq(W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 HomeMap: own driver pin switches to Drive tab", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local mapID = c.env.C_Map.GetBestMapForUnit("player")
	W.DriverBeacon = function()
		return { mapID = mapID, x = 0.52, y = 0.65 }
	end
	openHome(ctx)
	local m = W.UI.state and W.UI.state.screens and W.UI.state.screens.home and W.UI.state.screens.home.map
	local pin = m and m.ownPin
	ok(isVisible(pin), "own You pin is visible on Home map while driving")
	local taker = c:clickOn(pin)
	ctx.w:advance(0.5)
	eq(W.UI.state.tab, "Drive", "clicking own pin switched to Drive tab (taker: " .. Lib.describe(taker) .. ")")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 HomeMap: Your ride pill returns from Home peek to ride screen", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	W.ride = {
		id = "r1",
		driver = "Mia Runner",
		key = "mia runner",
		dest = "Undercity",
		price = 5000,
		state = "accepted",
		at = c.env.GetTime(),
	}
	openHome(ctx)
	W.UI.state.peek = true
	W.UI.Show("home")
	ctx.w:advance(0.5)
	local m = W.UI.state and W.UI.state.screens and W.UI.state.screens.home and W.UI.state.screens.home.map
	ok(isVisible(m and m.ride), "Your ride pill is visible on Home map while peeking")
	c:clickOn(m.ride)
	ctx.w:advance(0.5)
	eq(W.UI.state.peek, nil, "clicking Your ride cleared peek")
	eq(W.UI.state.screen, "found", "clicking Your ride returned to found screen")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
