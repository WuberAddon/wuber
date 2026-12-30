-- tests/v3_slots_request/price_read_test.lua: a dearer price that was drawn a moment before the click is never booked. A place's Request
-- button ("Where to?" and the place's page) asks at most what it has said for two seconds; a click before that asks nobody, says so
-- once, and the next one is for the price then on the button. The same out of a fight, in one with the invisible button left where it
-- was, and in one where Wuber could take it away. One rule: KitMod.ReadPrice in UI/Secure.lua (placePrice). (An order of food: tests/v3_slots_eats/order_test.lua.)
-- Run through tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C = X.C
local LOW, HIGH = 10000, 90000
local CHANGED = "Their price has just changed."

-- the button says this price; heard and drawn no longer ago than one step
local function says(S, copper)
	local b = X.button(S)
	for _, line in ipairs(X.lines(S, b)) do if C.says(S.r, line, copper) then return true end end
	return false
end
local function drawn(S, copper)
	S.a.offer.price = copper
	for _ = 1, 1200 do
		if says(S, copper) then return end
		S.w:advance(0.05)
	end
	error("control: the button never said " .. S.W.Money(copper), 2)
end

for _, page in ipairs(X.PAGES) do
	if page.kind == "place" then
		for _, way in ipairs(X.WAYS) do
			test(("slots-request price read: %s, %s: a dearer price drawn just before the click asks nobody and is told; the next click is for it"):format(page.id, way), function()
				for _, gap in ipairs({ 0, 0.3, 0.9, 1.7 }) do
					local S = X.scene({ price = LOW })
					page.open(S)
					S.w:advance(2.5)
					X.fight(S, way)
					ok(says(S, LOW), "control: the button says 1g")
					drawn(S, HIGH)
					if gap > 0 then S.w:advance(gap) end
					local sent, said = X.click(S, X.button(S))
					X.nobody(sent, gap .. " s after 9g was drawn")
					eq(said, CHANGED, "the player is told")
					eq(S.W.Booking.State().active, false, "nothing is booked")
					S.w:advance(0.7)
					X.one(S, X.click(S, X.button(S)), { place = C.PLACE, price = HIGH }, "the next click", way ~= "calm")
					T.clean(S.w)
				end
			end)
			test(("slots-request price read: %s, %s: a dearer price that has stood there for two seconds books at the first click"):format(page.id, way), function()
				local S = X.scene({ price = LOW })
				page.open(S)
				S.w:advance(2.5)
				X.fight(S, way)
				drawn(S, HIGH)
				S.w:advance(2.1)
				X.one(S, X.click(S, X.button(S)), { place = C.PLACE, price = HIGH }, "one click", way ~= "calm")
				T.clean(S.w)
			end)
		end
		test(("slots-request price read: %s: clicked again and again while the price climbs, no request is dearer than what stood there for two seconds"):format(page.id), function()
			local S = X.scene({ price = LOW })
			page.open(S)
			S.w:advance(2.5)
			local d, key, copper = nil, S.akey, LOW
			for i = 1, 12 do
				copper = copper + 5000
				d = S.W.drivers[key]
				d.price = copper
				S.UI.RefreshNow()
				S.w:advance(0.1)
				local sent = X.click(S, X.button(S), 0.05)
				if #sent.asks > 0 then
					-- (told once at a price, the next click after 0.6 s is for the price then shown: never one drawn after the words)
					ok(sent.asks[1].price < copper, "click " .. i .. ": asked at " .. sent.asks[1].price .. ", drawn 0.1 s before")
					break
				end
				S.w:advance(0.35)
			end
			T.clean(S.w)
		end)
	end
end

test("slots-request price read: where: a price that rose as the tile was tapped is told first, and the words on the tile are what counts", function()
	for _, late in ipairs({ false, true }) do
		local S = X.scene({ price = LOW, second = { price = 10200, spot = "Undercity" } })
		X.PAGES[3].open(S)
		local tile = X.pick(S, S.W.PlaceLabel("Undercity")) or error("control: no second tile", 0)
		S.w:advance(2.5)
		S.W.drivers[S.bkey].price = HIGH
		if late then S.UI.RefreshNow() S.w:advance(0.1) end
		S.r:clickOn(tile)
		S.w:advance(0.6)
		ok(says(S, HIGH), "control: the button says 9g")
		local sent, said = X.click(S, X.button(S))
		X.nobody(sent, "0.6 s after the tap")
		eq(said, CHANGED, "the player is told")
		T.clean(S.w)
	end
end)
