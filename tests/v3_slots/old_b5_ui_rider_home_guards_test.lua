-- Cases taken out of tests/mutation/b5_ui_rider_home_guards_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function openHome(opts)
	opts = opts or {}
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W = c.W
	local UI = W.UI
	W.db.coach = true
	if opts.withDriver then
		W.drivers["dan driver"] = {
			name = "Dan Driver",
			key = "dan driver",
			dest = "Gadgetzan",
			price = 5000,
			state = "open",
			team = 1,
			service = "Dan's Rides",
			heard = c.env.GetTime(),
		}
	end
	UI.Toggle(true)
	w:advance(2.5)
	local s = UI.state and UI.state.screens and UI.state.screens.home
	return w, c, W, UI, s
end

local function hoverBody(c, region)
	local enter = region:GetScript("OnEnter")
	if enter then enter(region) end
	local fs = c.env.GameTooltipTextLeft2
	local text = fs and fs:GetText()
	local leave = region:GetScript("OnLeave")
	if leave then leave(region) end
	return text
end

-- guards Wuber/UI/Rider/Home.lua:359 (local value -> nil: bounty pill x offset nil)
-- guards Wuber/UI/Rider/Home.lua:408 (return -> nil: Pin button tooltip missing)
test("mutation b5 ui rider home: bounty panel starts hidden, positions picks, and Pin tooltip describes bounty", function()
	local w, c, W, UI, s = openHome()
	-- (3.0.0: the page makes it when a place nobody serves is searched for)
	ok(not c:button("Ask for a summon · 1g"), "the bounty panel starts hidden")
	UI.SetSearch("Gadgetzan")
	w:advance(1)
	local pin = c:button("Ask for a summon · 1g")
	ok(pin, "the bounty panel is there")
	local first, last = T.H.rect((c:button("1g"))), T.H.rect((c:button("Custom")))
	local page = T.H.rect(s.column.body)
	ok(first.l >= page.l - 0.5 and last.l + last.w <= page.l + page.w + 0.5 and first.l < last.l, "the picks stand side by side on the page")
	local body = hoverBody(c, pin)
	ok(type(body) == "string" and body:find("Gadgetzan", 1, true) ~= nil, "Pin tooltip names the destination: " .. tostring(body))
	T.clean(w)
end)
