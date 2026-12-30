-- Cases taken out of tests/probes2/b20_button_probes_test.lua when version 3 was split up: they look at the screens of the part "drivers" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...

local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local BASE_BEACON = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.4.9", "", "0", "1", "", "1" }

local function injectBeacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE_BEACON) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	if o.note then
		for i = 19, 24 do f[i] = "" end
		f[25] = o.note
	end
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.4)
end

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if tostring(t):find(needle, 1, true) then return true end
	end
	return false
end

local function assertTopmost(c, region, label, allowOverlay)
	ok(isVisible(region), label .. ": region is visible")
	local r = H.rect(region)
	ok(r and r.w > 0 and r.h > 0, label .. ": region has positive rect")
	local cx, cy = r.l + r.w / 2, r.b + r.h / 2
	local taker = c:frameAt(cx, cy)
	ok(taker ~= nil, label .. ": frameAt found a topmost frame")
	if allowOverlay and taker == allowOverlay then
		return taker
	end
	ok(taker == region or Lib.isUnder(taker, region),
		label .. ": topmost frame at centre is " .. Lib.describe(taker) .. ", expected " .. Lib.describe(region))
	return taker
end

-- (3.0.0: the rows as they stand on the screen, from the top; a paused driver's row is one of them)
local function rowOrder(W)
	local rows = {}
	for key, card in pairs(W.UI.state.cards or {}) do
		if isVisible(card) then
			rows[#rows + 1] = { key = key, y = H.rect(card).b }
		end
	end
	table.sort(rows, function(a, b)
		if a.y ~= b.y then return a.y > b.y end
		return a.key < b.key
	end)
	local out = {}
	for i, r in ipairs(rows) do out[i] = r.key end
	return table.concat(out, ",")
end

local function openRiderHome(ctx)
	local W, w = ctx.W, ctx.w
	W.db.coach = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.EndCoach()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	w:advance(0.8)
	W.UI.Refresh(true)
	w:advance(0.6)
	return dofile(T.dir .. "/v3_home/named.lua")(W)
end

test("probes2 b20 ListBar: Open now chip hides non-free drivers and Show button restores them", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.listButtons = true -- (2.8.1) the Sort and Open now chips are off by default: Settings, Riding turns them on
	injectBeacon(w, "Open One", { price = 5000, state = "open" })
	injectBeacon(w, "Busy One", { price = 5100, state = "busy", queue = 2 })
	injectBeacon(w, "Paused One", { price = 5200, state = "paused" })
	injectBeacon(w, "Full One", { price = 5300, seats = 0 })

	local s = openRiderHome(ctx)
	local freeBtn = s.listBar and s.listBar.free
	local LB = W.Mod("UI.Rider.ListBar")
	assertTopmost(c, freeBtn, "Open now chip")
	eq(LB.FreeOnly(), false, "Open now starts off")
	eq(rowOrder(W), "open one,full one,busy one,paused one", "all four drivers shown")

	c:clickOn(freeBtn)
	w:advance(0.6)
	eq(LB.FreeOnly(), true, "clicking Open now turned filter on")
	eq(rowOrder(W), "open one", "only open free driver remains")
	ok(hasText(c, "3 busy drivers hidden \194\183 Show"), "screen shows 3 busy drivers hidden · Show")

	dofile(T.dir .. "/v3_home/named.lua")(W)
	local showBtn = s.listFoot and s.listFoot.show
	c:scrollIntoView(showBtn)
	w:advance(0.3)
	assertTopmost(c, showBtn, "3 busy drivers hidden · Show button")
	c:clickOn(showBtn)
	w:advance(0.6)
	eq(LB.FreeOnly(), false, "clicking Show turned Open now off")
	ok(not hasText(c, "busy drivers hidden"), "hidden count line cleared")
	eq(rowOrder(W), "open one,full one,busy one,paused one", "all four drivers shown again")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
