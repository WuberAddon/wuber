-- Cases taken out of tests/mutation/b5_ui_rider_confirm_cards_guards_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupRiderAndDriver(opts)
	opts = opts or {}
	local w = T.newWorld({ clubs = true })
	local d = T.driver(w, T.ANITA, {
		spot = opts.spot or "Orgrimmar",
		price = opts.price or 50000,
		seats = opts.seats,
		busy = opts.busy,
	})
	local r = T.rider(w, T.DAN, { spot = "Durotar", money = 200000, screenW = opts.screenW, screenH = opts.screenH })
	w:advance(15)
	if not r.W.drivers[d.W.myKey] then
		r.W.drivers[d.W.myKey] = {
			name = d.W.myName,
			key = d.W.myKey,
			dest = opts.spot or "Orgrimmar",
			price = opts.price or 50000,
			state = opts.busy and "busy" or "open",
			seats = opts.seats ~= nil and opts.seats or 4,
			team = 1,
			service = opts.service or "Anita's Rides",
			creator = opts.creator,
			rank = opts.rank,
			heard = r.env.GetTime(),
		}
	end
	r.W.UI.Toggle(true)
	w:advance(2.5)
	r.W.UI.Refresh(true)
	return w, d, r
end

local function openConfirm(w, r, driverKey)
	local UI = r.W.UI
	UI.Show("confirm", driverKey)
	w:advance(0.5)
	return UI.state.screens.confirm
end

local function hoverBody(c, region)
	local enter = region:GetScript("OnEnter")
	ok(type(enter) == "function", "OnEnter script present")
	enter(region)
	local fs = c.env.GameTooltipTextLeft2
	local text = fs and fs:GetText() or ""
	local leave = region:GetScript("OnLeave")
	if leave then leave(region) end
	return text
end

-- guards Wuber/UI/Rider/Confirm.lua:391 (return -> nil: Request tooltip returns nil out of combat)
test("mutation b5 ui rider confirm: Request button tooltip describes whisper and pay-after-arrival out of combat", function()
	local w, d, r = setupRiderAndDriver()
	local s = openConfirm(w, r, d.W.myKey)
	local body = hoverBody(r, s.request)
	ok(body:find("Whispers the driver and sends your request.", 1, true) ~= nil, "tooltip body present: " .. tostring(body))
	T.clean(w)
end)

-- (3.0.0) The page is a column now: stackCard and wideBlocks, which chose what goes when it is full, are gone. The two cases that called
-- them ask the same of the new page: how you pay and the button always stay, and "About this driver" goes when it has no room.
local function fullest()
	local w, d, r = setupRiderAndDriver({ screenW = 800, screenH = 600 })
	r.W.db.adv = true
	r.W.UI.DangerOf = function() return 2, 30 end
	r.W.TravelSaved = function() return 600, "flight", true end
	local drv = r.W.drivers[d.W.myKey]
	drv.dest, drv.flight = "Ratchet", 50000
	drv.service = "Anita Express Summons One Two Three Four"
	drv.note = "Note 1\nNote 2\nNote 3\nNote 4"
	return w, d, r, openConfirm(w, r, d.W.myKey)
end

test("mutation b5 ui rider confirm: on a page that is too full the portal gives way, how you pay and Request stay in sight", function()
	local w, _, r, s = fullest()
	local pay, ask, page = T.H.rect(s.pay), T.H.rect(s.request), T.H.rect(s.frame)
	ok(T.H.visible(s.danger) and T.H.visible(s.dial), "the danger and the way there are on the page: it is full")
	ok(not s.spot:IsShown() or s.spot:GetHeight() < 110, "the portal gives way: " .. s.spot:GetHeight())
	ok(T.H.visible(s.pay) and T.H.visible(s.request), "how you pay and Request are on the page")
	ok(pay.b >= ask.b + ask.h - 1, "how you pay stands over the button")
	ok(ask.b >= page.b - 1 and pay.b + pay.h <= page.b + page.h, "both inside the window")
	r.W.TravelSaved = function() return nil end
	T.clean(w)
end)

test("mutation b5 ui rider confirm: About this driver goes when it does not fit, and the driver's card says it", function()
	local w, _, r, s = fullest()
	eq(s.about:IsShown(), false, "no room for it")
	ok(hoverBody(r, s.card):find("Your first ride with", 1, true) ~= nil, "its words are in the card's tooltip")
	T.clean(w) -- (the page with room for it: tests/v3_slots_request/states_test.lua)
end)
