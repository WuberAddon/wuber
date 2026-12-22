-- Cases taken out of tests/mutation/b5_ui_rider_confirm_cards_guards_test.lua when version 3 was split up: they look at the screens of the part "riderparts" and nothing else,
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

-- guards Wuber/UI/Rider/Confirm.lua:666 (swap and->or: tierChip tooltip breaks pluralization when 1 ride to next tier)
-- guards Wuber/UI/Rider/Confirm.lua:668 (return -> nil: tierChip tooltip returns nil at Gold tier)
test("mutation b5 ui rider confirm: tierChip tooltip formats 1-more-ride and Gold max-tier text", function()
	local w, _, r = setupRiderAndDriver()
	r.W.db.adv = true
	local tc = r.W.UI.TierChip(r.env.UIParent)
	local origTP = r.W.TierProgress
	local origTier = r.W.Tier

	-- 1 ride away from Silver (nextAt=10, rides=9 -> n=1)
	r.W.Tier = function() return 1 end
	r.W.TierProgress = function() return 1, 9, 3, 10 end
	tc:Update()
	local body1 = hoverBody(r, tc)
	ok(body1:find("1 more ride to the next level.", 1, true) ~= nil, "singular '1 more ride' text: " .. tostring(body1))

	-- Gold tier (nextAt=nil)
	r.W.Tier = function() return 3 end
	r.W.TierProgress = function() return 3, 30, 25, nil end
	tc:Update()
	local bodyMax = hoverBody(r, tc)
	ok(bodyMax:find("Drivers see your level.", 1, true) ~= nil, "max-tier tooltip text: " .. tostring(bodyMax))

	r.W.TierProgress = origTP
	r.W.Tier = origTier
	T.clean(w)
end)
