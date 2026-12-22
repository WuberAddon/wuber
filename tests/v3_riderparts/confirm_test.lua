-- The shared pieces on today's narrow Confirm page: whatever the card of "Fly or summon" needs, the page still says what to trade and
-- when. In the shipped fonts' real widths, in English, German and Russian.
local T = ...
local test, ok, H = T.test, T.ok, T.H
local inRealWords = dofile(T.dir .. "/v3_riderparts/realwords.lua")
local KEY = "mia runner"

-- fly: seconds, timed: flown before (else worked out), coins: what the flight costs, price: the fare, worth: an hour of your time
local CASES = {
	{ "dear, my time is cheap", fly = 1500, coins = 4550, price = 90050, worth = 20000 },
	{ "9g", fly = 540, coins = 2350, price = 90000 },
	{ "5g", fly = 720, coins = 4635, price = 50000 },
	{ "3g 25s", fly = 540, coins = 2350, price = 32500 },
	{ "9g, a timed flight", fly = 540, timed = true, coins = 2300, price = 90000 },
	-- (the "time is gold" card is there for every place the rider can fly to)
	{ "gold, dear, my time is cheap", fly = 1500, coins = 4550, price = 90050, worth = 20000, gold = true },
	{ "gold, 9g", fly = 540, coins = 2350, price = 90000, gold = true },
	{ "gold, 5g", fly = 720, coins = 4635, price = 50000, gold = true },
	{ "gold, 3g 25s", fly = 540, coins = 2350, price = 32500, gold = true },
	{ "gold, 50s", fly = 540, coins = 2350, price = 5000, gold = true },
	{ "gold, 9g, a timed flight", fly = 540, timed = true, coins = 2300, price = 90000, gold = true },
}

local function page(loc, c)
	local w = T.newWorld()
	if loc then w:setLocale(loc) end
	local r = loc and w:addClient("Wuber Rocks", { spot = "Orgrimmar", class = "MAGE", locale = loc, languageOn = true }) or T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w) w:advance(10)
	T.needUI(r)
	local W = r.W
	W.SetAdvanced(true)
	W.TIMEGOLD_ON = c.gold == true
	W.db.coach, W.db.timeValue = true, c.worth or 100000
	W.db.fold = { v = 1, pages = {}, narrow = true }
	W.drivers[KEY] = { name = "Mia Runner", key = KEY, dest = "Ratchet", price = c.price, state = "open", team = 3, crew = 3, queue = 0,
		avgSummon = 45, service = "Mia's Rides", heard = r.env.GetServerTime() }
	W.TravelSaved = function() return c.fly, "same continent", c.timed == true end
	W.FlightTime = function() return c.fly, c.timed and "own" or "est" end
	W.FlightCost = function() return c.coins, true, 1 end
	W.FlightRoute = function() return nil end
	W.OwnWay = function() return c.gold and { state = "known" } or nil end
	W.UI.Toggle(true) w:advance(3)
	W.UI.Show("confirm", KEY) w:advance(3)
	return w, r, W, W.UI.state.screens.confirm
end

for _, loc in ipairs({ false, "deDE", "ruRU" }) do
	test("v3 riderparts: the narrow Confirm page says what to trade and when, " .. (loc or "enUS"), function() inRealWords(T, function()
		for _, c in ipairs(CASES) do
			local w, r, W, s = page(loc or nil, c)
			local what = (loc or "enUS") .. " " .. c[1] .. ": "
			ok(not s.wide and H.visible(s.dial), what .. "control: the narrow page with its card")
			local words = W.Lf("Trade %s after you arrive", W.UI.Money and W.UI.Money(c.price) or W.Mod("UI.Kit").money(c.price))
			ok(#r:findText(words) > 0, what .. "'" .. words .. "' is not on the page: " .. T.list(r:visibleTexts()):sub(1, 1500))
			-- and nothing that stands in the sheet reaches the Request button or another card
			local button, last = H.rect(s.request), nil
			local boxes = {}
			for _, f in ipairs({ s.dial, s.card.row, W.Mod("UI.Rider.Confirm").side.about or false, s.gold, s.pay }) do
				if f and H.visible(f) then boxes[#boxes + 1] = H.rect(f) end
			end
			table.sort(boxes, function(a, b) return a.b > b.b end)
			for _, b in ipairs(boxes) do
				ok(not last or b.b + b.h <= last.b + 0.5, what .. "two cards on each other")
				last = b
			end
			ok(last.b >= button.b + button.h, what .. "a card reaches the Request button")
			T.clean(w)
		end
	end) end)
end
