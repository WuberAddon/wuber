-- tests/v3_slots_request/order_test.lua: whom the button of a place asks first, on both pages that have one, and that the page has said
-- that driver's fare. All go by the price, where fares close to the cheapest count as one and take turns (Net/DriverList.lua, "offer"): what
-- a driver says of themselves moves nobody.
-- Run through tests/run.lua.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C = X.C
local BOB = "Bob Stone"

-- two drivers alike, the second at their own price; o.waiting: one rider waits for them; o.turn: whose turn it is for this rider among close
-- fares ("a", "b"); o.claim: they say of themselves all there is to say, the gold mark of an older release too
-- -> who was asked, at what price, what the button and the page said before the click
local function first(page, copper, o)
	o = o or {}
	local S = X.scene({ second = { price = copper }, turns = true })
	local function claim()
		if not o.claim then return end
		local said = T.msgs(S.w, "D", BOB)
		local f = T.fields(said[#said])
		for i = #f + 1, 36 do f[i] = "" end
		f[27], f[36] = "1", "1" -- (fields 25 and 34: the mark, and that they hold a proof of it)
		S.w:inject(BOB, table.concat(f, "~"), "CHANNEL")
		local row = S.W.drivers[S.bkey]
		row.rank, row.speed = 9999, 20
		S.W.Fire("DRIVERS")
	end
	claim()
	if o.waiting then
		S.b.offer.queue = 1
		S.w:advance(30)
		eq(S.W.drivers[S.bkey].queue, 1, page.id .. ": control: the driver says that somebody waits")
	end
	if o.turn then S.W.TieRank = function(k) return (k == S.bkey) == (o.turn == "b") and 1 or 2 end end
	S.W.Fire("DRIVERS")
	page.open(S)
	claim() -- (again: the driver's own word since then named no count)
	S.UI.RefreshNow()
	local b = X.button(S)
	local said = {}
	for _, f in ipairs(S.r.widgets) do
		if T.H.state[f].otype == "FontString" and T.H.visible(f) and X.inside(f, b) then said[#said + 1] = f:GetText() or "" end
	end
	said = table.concat(said, " ")
	local texts = S.r:visibleTexts()
	if o.claim then eq(S.W.drivers[S.bkey].rank, 9999, page.id .. ": control: the claim stands at the click") end
	local sent = X.click(S, b, 0.6)
	eq(#sent.asks, 1, page.id .. ": control: one driver is asked")
	local who, price = sent.asks[1].to, sent.asks[1].price
	-- (the button says the highest fare of the drivers it may ask, one after the other, and the page the fare of who is asked first)
	local most, shown = math.max(copper, C.SHOWN), false
	ok(C.says(S.r, said, most), page.id .. ": the button said the most it may cost: " .. said)
	local from = page.tiles and S.W.Lf("from %s", S.W.Money(price)) or S.W.Money(price)
	for _, t in ipairs(texts) do shown = shown or t:find(from, 1, true) ~= nil and C.says(S.r, t, price) end
	ok(shown, page.id .. ": the fare of who is asked stood on the page: " .. from)
	eq(S.W.Booking.State().maxCopper, most, page.id .. ": and the booking keeps to what the button said")
	T.clean(S.w)
	return who, price
end

test("slots-request order: a place's button asks by the price, and each in their turn among close fares", function()
	for _, i in ipairs({ 2, 3 }) do
		for _, c in ipairs({ { 25000, "b" }, { C.SHOWN + 100, "a" }, { C.SHOWN + 100, "b", true }, { C.SHOWN, "a" }, { C.SHOWN, "b", true } }) do
			local who, price = first(X.PAGES[i], c[1], { turn = c[2] })
			eq(who .. " " .. price, c[3] and BOB .. " " .. c[1] or T.ANITA .. " " .. C.SHOWN, X.PAGES[i].id .. ": the other asks " .. c[1] .. ", turn " .. c[2])
		end
	end
end)

test("slots-request order: a driver with a rider waiting goes by the price like everybody", function()
	for _, i in ipairs({ 2, 3 }) do
		local who, price = first(X.PAGES[i], C.SHOWN + 100, { waiting = true })
		eq(who .. " " .. price, T.ANITA .. " " .. C.SHOWN, X.PAGES[i].id .. ": the other has somebody waiting")
	end
end)

test("slots-request order: a claimed mark and claimed numbers move nobody: the cheaper driver is asked first", function()
	for _, i in ipairs({ 2, 3 }) do
		for _, copper in ipairs({ 25000, C.SHOWN + 100 }) do -- (far dearer; close, where it is the first one's turn)
			local who, price = first(X.PAGES[i], copper, { claim = true, turn = "a" })
			eq(who .. " " .. price, T.ANITA .. " " .. C.SHOWN, X.PAGES[i].id .. ": the other claims it all")
		end
	end
end)

test("slots-request order: of two close fares the driver whose turn it is is asked, and the page says that driver's own fare", function()
	for _, i in ipairs({ 2, 3 }) do
		for _, copper in ipairs({ C.SHOWN + 100, 15000 }) do
			local who, price = first(X.PAGES[i], copper, { turn = "b" })
			eq(who .. " " .. price, BOB .. " " .. copper, X.PAGES[i].id .. ": the dearer one's turn")
			who, price = first(X.PAGES[i], copper, { turn = "a" })
			eq(who .. " " .. price, T.ANITA .. " " .. C.SHOWN, X.PAGES[i].id .. ": the cheaper one's turn")
		end
	end
end)

test("slots-request order: a place's button asks the cheaper of two drivers first when their fares are not close", function()
	for _, i in ipairs({ 2, 3 }) do
		for _, copper in ipairs({ 25000, 19000 }) do -- (not close to the first one's fare: nobody's turn)
			local who, price = first(X.PAGES[i], copper, { turn = "b" })
			eq(who .. " " .. price, T.ANITA .. " " .. C.SHOWN, X.PAGES[i].id .. ": the other asks " .. copper)
		end
	end
end)
