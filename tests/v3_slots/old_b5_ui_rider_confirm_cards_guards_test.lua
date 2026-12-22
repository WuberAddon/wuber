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

-- guards Wuber/UI/Rider/Confirm.lua:129 (cmp ==->~=: stackCard removes wrong block instead of s.pay on overflow)
-- guards Wuber/UI/Rider/Confirm.lua:130 (drop statement: stackCard leaves s.pay in blocks on overflow)
-- guards Wuber/UI/Rider/Confirm.lua:132 (drop statement: stackCard leaves s.pay visible on overflow)
test("mutation b5 ui rider confirm: stackCard hides and removes how-you-pay when confirm sheet overflows", function()
	local w, d, r = setupRiderAndDriver({ screenW = 800, screenH = 600 })
	r.W.db.adv = true
	local origInGroup = r.W.InGroup
	local origDanger = r.W.UI.DangerOf
	local origRC = r.W.Raincheck
	local origFlight = r.W.TravelSaved
	r.W.InGroup = function() return true end
	r.W.UI.DangerOf = function() return 2, 30 end
	-- Raincheck must be nil so s.pay is added to blocks and then removed on overflow
	r.W.Raincheck = nil
	r.W.TravelSaved = function() return 600, "flight", true end
	local drv = r.W.drivers[d.W.myKey]
	if drv then
		drv.dest = "Orgrimmar " .. string.rep("Gate ", 20)
		drv.flight = 50000
		drv.service = "Anita Express Summons One Two Three Four"
		drv.note = "Note 1\nNote 2\nNote 3\nNote 4"
	end
	local s = openConfirm(w, r, d.W.myKey)
	s.wide = false
	r.W.UI.Refresh(true)
	eq(s.pay:IsShown(), false, "s.pay hidden (cardTop=" .. tostring(s.cardTop) .. ", wide=" .. tostring(s.wide) .. ")")
	eq(s.dial:IsShown(), true, "s.dial stays shown (not removed by ~=)")
	-- s.warn must be right after s.pvp (not shifted down by s.pay's height)
	local _, _, _, _, yPvp = s.pvp:GetPoint(1)
	local _, _, _, _, yWarn = s.warn:GetPoint(1)
	ok(yPvp and yWarn and (yPvp - yWarn) < 80, "s.warn is not pushed down by removed s.pay block")

	r.W.InGroup = origInGroup
	r.W.UI.DangerOf = origDanger
	r.W.Raincheck = origRC
	r.W.TravelSaved = origFlight
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Confirm.lua:391 (return -> nil: Request tooltip returns nil out of combat)
test("mutation b5 ui rider confirm: Request button tooltip describes whisper and pay-after-arrival out of combat", function()
	local w, d, r = setupRiderAndDriver()
	local s = openConfirm(w, r, d.W.myKey)
	local body = hoverBody(r, s.request)
	ok(body:find("Whispers the driver and sends your request.", 1, true) ~= nil, "tooltip body present: " .. tostring(body))
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Confirm.lua:1073 (drop statement: aboutCard leaves block in blocks when it does not fit)
test("mutation b5 ui rider confirm: aboutCard removes its block when it does not fit", function()
	local w, d, r = setupRiderAndDriver()
	r.W.db.adv = true
	local drv = r.W.UI.Driver(d.W.myKey)
	local s = openConfirm(w, r, d.W.myKey)
	local ConfMod = r.W.Mod("UI.Rider.Confirm")
	ConfMod.aboutBuild(s.card)
	s.wide = true
	local blocks = {
		{ frame = s.dial, h = 88 },
		{ frame = s.card.row, h = 56 },
		{ frame = s.pvp, h = 64 },
		{ frame = s.rc, h = 44 },
		{ frame = s.warn, h = 90 },
	}
	ConfMod.wideBlocks(s, blocks, drv, 50000, "save", true, false)
	eq(#blocks, 5, "unfit aboutCard block is removed from blocks")
	T.clean(w)
end)
