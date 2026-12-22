-- Cases taken out of tests/buttons/b15_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "recap" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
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

test("buttons b15 Wrapped: story right/left halves navigate slides", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	seedWrappedRides(ctx, 1)
	openTrips(ctx, false)
	local Wrapped = W.Mod("UI.Rider.Wrapped")
	local months = Wrapped.Months()
	ok(Wrapped.Open(months[1].year, months[1].month), "Wrapped story opened")
	ctx.w:advance(0.6) -- (3.0.0: the first moment belongs to the click that opened it)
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
