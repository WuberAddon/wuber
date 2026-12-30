-- The shared pieces on today's narrow Confirm page: whatever the card of "Fly or summon" needs, the page still says what to trade and
-- when, and looks calm: said once, air round everything, the same space between all blocks. In the shipped fonts' real widths.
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
	-- ("time is gold" switched on, for a place the rider can fly to: since 3.0.0 no card of its own on this page)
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
		ahead = c.ahead, avgSummon = 45, service = "Mia's Rides", danger = c.danger, dangerSecs = c.danger and 130, note = c.note, heard = r.env.GetServerTime() }
	W.TravelSaved = function() return c.fly, "same continent", c.timed == true end
	W.FlightTime = function() return c.fly, c.timed and "own" or "est" end
	W.FlightCost = function() return c.coins, true, 1 end
	W.FlightRoute = function() return nil end
	W.OwnWay = function() return c.gold and { state = "known" } or nil end
	W.UI.Toggle(true) w:advance(3)
	W.UI.Show("confirm", KEY) w:advance(3)
	return w, r, W, W.UI.state.screens.confirm
end

for _, loc in ipairs({ false, "deDE", "ruRU", "koKR", "zhCN" }) do
	test("v3 riderparts: the narrow Confirm page says what to trade and when, " .. (loc or "enUS"), function() inRealWords(T, function()
		for _, c in ipairs(CASES) do
			local w, r, W, s = page(loc or nil, c)
			local what = (loc or "enUS") .. " " .. c[1] .. ": "
			ok(not s.wide and H.visible(s.dial), what .. "control: the narrow page with its card")
			local words = W.Lf("Pay %s when you land", W.UI.Money and W.UI.Money(c.price) or W.Mod("UI.Kit").money(c.price))
			ok(#r:findText(words) > 0, what .. "'" .. words .. "' is not on the page: " .. T.list(r:visibleTexts()):sub(1, 1500))
			-- and nothing that stands in the sheet reaches the Request button or another card
			local button, last = H.rect(s.request), nil
			local boxes = {}
			-- (3.0.0: how you pay stands with the button in the page's foot, which nothing goes under: what is too tall scrolls over it)
			for _, f in ipairs({ s.dial, s.card, s.about, s.gold }) do
				if f and H.visible(f) then boxes[#boxes + 1] = H.rect(f) end
			end
			table.sort(boxes, function(a, b) return a.b > b.b end)
			for _, b in ipairs(boxes) do
				ok(not last or b.b + b.h <= last.b + 0.5, what .. "two cards on each other: " .. b.b + b.h - (last and last.b or 0))
				last = b
			end
			local over = H.rect(s.pay).b + H.rect(s.pay).h - last.b
			ok(H.rect(s.pay).b >= button.b + button.h, what .. "how you pay reaches the Request button")
			ok(over <= 0 or s.column.full > s.column:GetHeight() + over - 1, what .. "a card is " .. over .. " under the foot and the page does not scroll that far")
			T.clean(w)
		end
	end) end)
end

-- cheap and dear, with "time is gold" and without, nobody and two riders before you
local CALM = {
	{ "4g", fly = 240, timed = true, coins = 2300, price = 40000, twice = true },
	{ "4g, two ahead", fly = 540, timed = true, coins = 2300, price = 40000, ahead = 2, twice = true },
	{ "50s", fly = 540, timed = true, coins = 2300, price = 5000 },
	{ "50s, two ahead", fly = 540, timed = true, coins = 2300, price = 5000, ahead = 2 },
	{ "gold, 9g", fly = 540, timed = true, coins = 2300, price = 90000, gold = true, twice = true },
	{ "gold, 9g, two ahead", fly = 540, timed = true, coins = 2300, price = 90000, gold = true, ahead = 2, twice = true },
	{ "gold, 50s", fly = 540, timed = true, coins = 2300, price = 5000, gold = true },
}

for _, loc in ipairs({ false, "deDE", "ruRU" }) do
	test("v3 riderparts: the narrow Confirm page is calm, " .. (loc or "enUS"), function() inRealWords(T, function()
		for _, c in ipairs(CALM) do
			local w, r, W, s = page(loc or nil, c)
			local what = (loc or "enUS") .. " " .. c[1] .. ": "
			local function top(f) local x = H.rect(f) return x.b + x.h end
			local function low(f) return H.rect(f).b end
			local Th = r.W.Theme
			-- the comparison says one thing once; its tooltip still has both
			local dial = s.dial
			local line = dial.line:GetText() or ""
			if c.twice then
				-- (3.0.0: the page takes the line away, so its words are read from the tooltip)
				ok(line == "" or not dial.line:IsShown(), what .. "said twice: " .. tostring(dial.verdict:GetText()) .. " / " .. line)
				ok(tostring(dial.data.tip):find(W.Lf("Net %s vs flying", "\1"):match("^(.-)\1"), 1, true), what .. "the tooltip lost it: " .. tostring(dial.data.tip))
			else ok(line ~= "" and dial.line:IsShown(), what .. "the line that says something new is gone") end
			-- the same space inside the cards, over and under their words
			for i, p in ipairs({ { dial, dial.sides[1][1] }, { s.about, s.about.title } }) do
				if H.visible(p[1]) then ok(top(p[1]) - top(p[2]) >= (i == 1 and 11 or 7), what .. "card " .. i .. " is tight at the top: " .. top(p[1]) - top(p[2])) end
			end
			-- air between all parts and over what is pinned to the foot
			local boxes = {}
			for _, f in ipairs({ s.title, s.sub, s.card, s.signs, dial, s.gold, s.about, s.pay, s.request }) do if H.visible(f) then boxes[#boxes + 1] = f end end
			table.sort(boxes, function(a, b) return low(a) > low(b) end)
			for i = 2, #boxes do
				local gap = low(boxes[i - 1]) - top(boxes[i])
				ok(gap >= 3, what .. "part " .. i .. " only " .. gap .. " under the one before it")
			end
			ok(math.abs(low(s.request) - low(s.frame) - Th.Look("pad.page")) < 0.6, what .. "the button is not at the page's foot: " .. low(s.request) - low(s.frame))
			-- the driver's line and the comparison agree on the riders before you
			local says = tostring(s.sub:GetText())
			if c.ahead then
				local two = W.Lf("%d ahead of you", 2)
				ok(says:find(two, 1, true), what .. "the driver's line: " .. says)
				ok(dial.data.sumTime == two, what .. "the comparison: " .. tostring(dial.data.sumTime))
				ok(not says:find(W.Lf("usually %s", ""):gsub("%s+$", ""), 1, true), what .. "a wait is promised: " .. says)
			end
			T.clean(w)
		end
	end) end)
end

-- (23 Dec) a hidden portal still "grew" by the room that was left, so the page was laid out once more at every redraw
test("v3 riderparts: a page too full for its portal is not laid out anew when nothing on it changed", function() inRealWords(T, function()
	local w, _, W, s = page(nil, { "full", fly = 1500, coins = 4550, price = 90050, gold = true, danger = 2, note = "Portal by the bank, two clickers here" })
	ok(not s.spot:IsShown(), "control: the portal gave its place")
	local high, n, lay = s.spot:GetHeight(), 0, s.column.Layout
	s.column.Layout = function(...) n = n + 1 return lay(...) end
	for _ = 1, 3 do W.UI.RefreshNow() end
	s.column.Layout = lay
	ok(s.spot:GetHeight() == high, "the hidden portal went from " .. high .. " to " .. s.spot:GetHeight())
	ok(n == 3, "three redraws, " .. n .. " times laid out")
	T.clean(w)
end) end)
