-- Cases taken out of tests/mutation/b15_rider_ui_guards_test.lua when version 3 was split up: they look at the screens of the part "recap" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

---------------------------------------------------------------------------
-- Wuber/UI/Rider/Wrapped.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/Wrapped.lua:81 (cmp <=-> >: lastMonth wraps January to previous December)
-- guards Wuber/UI/Rider/Wrapped.lua:95 (cmp >-> <: Due returns nil after day 10)
-- guards Wuber/UI/Rider/Wrapped.lua:99 (cmp >=-> <: Due returns nil once MarkSeen recorded)
-- guards Wuber/UI/Rider/Wrapped.lua:101 (cmp <-> >: Due requires at least 3 rides)
test("mutation b15 wrapped Due enforces day<=10, year wrap, 3+ rides, and MarkSeen", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local WrapMod = W.Mod("UI.Rider.Wrapped")
	local CW = W.Mod("Core.Wrapped")

	local origDate = r.env.date
	local origMonth = CW.Month
	local askedY, askedM
	local fakeRides = 4
	CW.Month = function(y, m)
		askedY, askedM = y, m
		return { name = "December", rides = fakeRides, places = 2, saved = 300 }
	end

	r.env.date = function() return { year = 2026, month = 1, day = 5 } end
	W.db.wrapped = { shared = {} }
	local y, m = WrapMod.Due()
	eq(y, 2025, "January wraps to previous year")
	eq(m, 12, "January wraps to December")
	eq(askedY, 2025, "Core.Wrapped.Month called with 2025")
	eq(askedM, 12, "Core.Wrapped.Month called with 12")

	fakeRides = 2
	eq(WrapMod.Due(), nil, "fewer than 3 rides is not due")
	fakeRides = 4

	r.env.date = function() return { year = 2026, month = 1, day = 11 } end
	eq(WrapMod.Due(), nil, "day > 10 is not due")

	r.env.date = function() return { year = 2026, month = 1, day = 5 } end
	WrapMod.MarkSeen(2025, 12)
	eq(WrapMod.Due(), nil, "already-seen month is not due")

	r.env.date = origDate
	CW.Month = origMonth
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Wrapped.lua:129 (cmp >=-> <: ShareText includes saved time only when >= 60s)
-- guards Wuber/UI/Rider/Wrapped.lua:160 (cmp >-> <: Slides includes Behind the portal only when driver.rides > 0)
test("mutation b15 wrapped ShareText time threshold and Slides driver slide gating", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local WrapMod = r.W.Mod("UI.Rider.Wrapped")

	local shortText = WrapMod.ShareText({ name = "October", rides = 3, saved = 30, topDriver = "Mia" })
	ok(shortText and not has(shortText, "saved"), "saved < 60s omitted from ShareText")

	local longText = WrapMod.ShareText({ name = "October", rides = 3, saved = 180, topDriver = "Mia" })
	ok(longText and has(longText, "saved"), "saved >= 60s included in ShareText")

	local noDr = WrapMod.Slides({ name = "October", rides = 3, places = 2, saved = 120 })
	local withDr = WrapMod.Slides({ name = "October", rides = 3, places = 2, saved = 120, driver = { rides = 2, gold = 50000 } })
	eq(#withDr, #noDr + 1, "driver slide added when driver.rides > 0")
	eq(withDr[5].kicker, "Behind the portal", "driver slide kicker is Behind the portal")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Wrapped.lua:343 (cmp <-> >: summary shareLine respects 60s SHARE_GAP)
-- guards Wuber/UI/Rider/Wrapped.lua:501 (cmp <-> >: Next advances within slide bounds)
-- guards Wuber/UI/Rider/Wrapped.lua:506 (cmp >-> <: Prev moves back within slide bounds)
test("mutation b15 wrapped Next, Prev bounds and summary shareLine cooldown", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local WrapMod = W.Mod("UI.Rider.Wrapped")
	local CW = W.Mod("Core.Wrapped")

	UI.Toggle(true)
	w:advance(1)
	UI.SelectTab("Trips")

	local origMonth = CW.Month
	CW.Month = function()
		return { name = "October", rides = 4, places = 2, saved = 300, topDriver = "Mia" }
	end

	W.db.wrapped = { shared = {} }
	ok(WrapMod.Open(2026, 10), "Wrapped story opens")
	local st = WrapMod.Story()
	eq(st.index, 1, "starts on slide 1")
	WrapMod.Prev()
	eq(st.index, 1, "Prev on slide 1 stays on slide 1")
	WrapMod.Next()
	eq(st.index, 2, "Next advances to slide 2")
	WrapMod.Prev()
	eq(st.index, 1, "Prev returns to slide 1")

	for _ = 1, #st.slides do WrapMod.Next() end
	eq(st.index, #st.slides, "Next stops at last slide")
	ok(st.shareLine ~= nil, "summary slide has shareLine when not recently shared")

	W.db.wrapped.shared["2026-10"] = r.env.time() - 10
	WrapMod.Prev()
	WrapMod.Next()
	eq(st.shareLine, nil, "summary slide suppresses shareLine within 60s SHARE_GAP")

	WrapMod.Close()
	CW.Month = origMonth
	T.clean(w)
end)
