-- Real-click probes (via Client:clickOn) for Rider Wrapped, InFlight, and HomeMap.
-- Note: Wuber/UI/Commands.lua has no visible clickable controls of its own (only a hidden SecureActionButtonTemplate probe for W.SelfTest).
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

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
