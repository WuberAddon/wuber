-- tests/v3_slots_eats/setup.lua: Mages and a buyer in their real Wuber windows, for the tests of ordering, the Mage's console and the handover.
--   local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
-- Every button is found by its words and pressed where it is drawn, and what happened is read from the messages and the order: the tests stay
-- the same while the three screens are drawn anew. Only X.card knows a field, the one Ride home's card keeps in version 3.
return function(T)
	local H, ok, eq = T.H, T.ok, T.eq
	local E = dofile(T.dir .. "/eats/lib.lua")(T)
	local X = { E = E, WATER = 5350, FOOD = 5349, MAGE = T.ANA, MAGE2 = T.CAL, BUYER = T.BEA, BUYER2 = T.BOB }

	-- (the cards of a first opening lie over the page: not these tests' matter)
	local function quiet(c)
		c.W.db.helperNudgeOff, c.W.db.coach = true, true
		c.W.Char().eatsOffer, c.W.Char().frontDoor = { bought = true }, true
	end
	-- a fee is set before Delivering: the first beacon says it
	function X.deliver(S, m, fee, water, food)
		m:setBag(X.WATER, water or 60)
		m:setBag(X.FOOD, food or 40)
		if fee then m.W.Eats.SetFee(fee) end
		m.W.Eats.SignUp()
		eq(m.W.Eats.SetDelivering(true), true, "control: the Mage delivers")
		S.w:advance(3)
	end
	-- opts: fee, water, food (the Mage's), two (a second Mage: her options), buyers (2: a second buyer), world, buyer (options)
	-- S.w, S.m, S.m2, S.b, S.b2; every window is open on the Eats tab
	function X.scene(opts)
		opts = opts or {}
		local S = { w = T.newWorld(opts.world or { tradeOrder = "real" }) }
		S.m = E.mage(S.w, X.MAGE, opts.mage)
		if opts.two then S.m2 = E.mage(S.w, X.MAGE2, opts.two) end
		S.b = T.rider(S.w, X.BUYER, opts.buyer or { class = "PRIEST", money = 5000000 }) -- (more than any fee here: tests/v3_slots_eats/purse_test.lua has the poor ones; a class with mana: water is chosen from the start, pick_test.lua has the others)
		if opts.buyers == 2 then S.b2 = T.rider(S.w, X.BUYER2, { class = "PRIEST" }) end
		for _, k in ipairs({ "m", "m2", "b", "b2" }) do if S[k] then quiet(S[k]) end end
		T.settle(S.w)
		if opts.deliver ~= false then X.deliver(S, S.m, opts.fee, opts.water, opts.food) end
		if S.m2 then X.deliver(S, S.m2, opts.two.fee, opts.two.water, opts.two.food) end
		for _, k in ipairs({ "m", "m2", "b", "b2" }) do if S[k] then X.open(S, S[k]) end end
		return S
	end
	-- /reload of one side ("b", "m" ...): the new client stands in S, its window open again
	function X.reload(S, side)
		S[side] = S.w:reload(S[side])
		quiet(S[side])
		S.w:advance(3)
		X.open(S, S[side])
	end
	-- the window stands on the Eats tab (home: on Ride home)
	function X.open(S, c, home)
		c.W.UI.Show("home")
		S.w:advance(0.5)
		if not home then
			if c.W.Eats.IsMage() then c.W.Eats.OpenMage() else c.W.UI.Show("Eats") end
		end
		S.w:advance(2.5)
	end
	function X.done(S)
		eq(#S.w.errors, 0, "no Lua errors: " .. tostring(S.w.errors[1]))
		eq(#S.w.violations, 0, "nothing the game forbids: " .. tostring(S.w.violations[1]))
		T.clean(S.w)
	end

	-- the page of Wuber Eats, or its row on Ride home, or nil while neither shows
	function X.card(c)
		local page = c.W.Mod("UI.Eats.Card").page
		if page and H.visible(page.frame) then return page.frame end
		local tab
		for _, t in ipairs(c.W.UI.state.tabs) do if t.name == "Ride" then tab = t.body end end
		local home
		local function walk(f)
			if home or not H.visible(f) then return end
			if type(rawget(f, "live")) == "table" and rawget(f, "nth") then home = f return end
			for _, kid in ipairs({ f:GetChildren() }) do walk(kid) end
		end
		if tab then walk(tab) end
		return home
	end
	local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	-- the words on the card, joined
	function X.words(c)
		local card = X.card(c)
		return card and table.concat(E.words(card), " | ") or ""
	end
	function X.says(c, words) return X.words(c):find(words, 1, true) ~= nil end
	-- the buttons on the card, from the top down, whose words begin with these. A line of words is no button
	function X.buttons(c, words)
		local card, out = X.card(c), {}
		local function walk(f)
			if not H.visible(f) then return end
			if f:GetObjectType() == "Button" and H.rect(f) then
				local said
				for _, r in ipairs({ f:GetRegions() }) do
					if type(r.GetText) == "function" and H.visible(r) and plain(r:GetText()) ~= "" then said = said or plain(r:GetText()) end
				end
				if said and said:sub(1, #words) == words then out[#out + 1] = { f = f, words = said, top = f:GetTop() } end
			end
			for _, kid in ipairs({ f:GetChildren() }) do walk(kid) end
		end
		if card then walk(card) end
		table.sort(out, function(a, b) return a.top > b.top end)
		return out
	end
	function X.button(c, words, nth)
		local b = X.buttons(c, words)[nth or 1]
		return b and b.f, b and b.words
	end
	local function aim(S, c, words, nth)
		local b, said = X.button(c, words, nth)
		local page = c.W.Mod("UI.Eats.Card").page
		if not b and words == "Back" and page and H.visible(page.frame) then b, said = page.back, "Back" end -- (the page's round arrow has no words)
		if not b then error(("no button \"%s\" on the card: %s"):format(words, X.words(c)), 3) end
		if not c:onScreen(b) then ok(c:scrollIntoView(b), "the button can be scrolled into view: " .. words) end
		local top = c:topAt(b)
		if not (top and (top == b or c:secureOver(b) == top)) then
			error(("something lies over the button \"%s\": %s"):format(words, top and tostring(top:GetDebugName()) or "nothing takes the mouse there"), 3)
		end
		local r = H.rect(b)
		return r.l + r.w / 2, r.b + r.h / 2, said
	end
	-- one press of the player's; gives back the words that stood on the button
	function X.press(S, c, words, nth)
		local x, y, said = aim(S, c, words, nth)
		c:clickAt(x, y)
		S.w:advance(0.5)
		return said
	end
	-- a double click: the second press at the same point, a moment later, whatever stands there by then
	function X.twice(S, c, words, nth, gap)
		local x, y = aim(S, c, words, nth)
		c:clickAt(x, y)
		S.w:advance(gap or 0.15)
		c:clickAt(x, y)
		S.w:advance(0.5)
	end
	-- the pointer on a button now, for a click later: press() clicks there
	function X.point(S, c, words, nth)
		local x, y, said = aim(S, c, words, nth)
		return { said = said, press = function()
			c:clickAt(x, y)
			S.w:advance(0.5)
		end }
	end

	-- the buyer opens a Mage's order screen, one stack of water chosen; name: how the name begins (default: the first Mage delivering)
	function X.sheet(S, c, name)
		c, name = c or S.b, name or X.MAGE:match("^%a+")
		if X.button(c, "Order water") then X.press(S, c, "Order water") end -- (else the list of the Mages is there already)
		if not X.button(c, "Order \194\183") or not X.says(c, name) then
			if not X.button(c, name) then X.press(S, c, "Change Mage") end
			X.press(S, c, name)
		end
		ok(X.button(c, "Order \194\183") and X.says(c, name), "control: the order screen of " .. name)
	end
	function X.order(S, c)
		c = c or S.b
		X.sheet(S, c)
		X.press(S, c, "Order \194\183")
		local o = c.W.Eats.MyOrder()
		ok(o and o.state == "waiting", "control: one order is on its way to the Mage")
		S.id = o.id
		S.w:advance(1)
		return o
	end
	function X.accepted(S)
		X.order(S)
		X.press(S, S.m, "Accept")
		S.w:advance(1)
		eq(X.state(S.b), "accepted", "control: the Mage said yes")
	end
	-- "I got it" comes when the Mage is near, as far as the buyer's Wuber knows (or two minutes after the yes)
	function X.near(S)
		for _ = 1, 20 do
			if X.button(S.b, "I got it") then break end
			S.w:advance(1)
		end
		S.w:advance(0.6)
		ok(X.button(S.b, "I got it"), "control: the Mage is there: " .. X.words(S.b))
	end
	-- the row on Ride home that says how the order stands: a click opens its page
	function X.row(S, c)
		local card = X.card(c)
		local row = card and card.live
		ok(row and H.visible(row), "control: the row is on Ride home: " .. X.words(c))
		c:clickOn(row)
		S.w:advance(1)
		ok(H.visible(c.W.Mod("UI.Eats.Card").page.frame), "the row opens the tab")
	end
	-- the way back to a ride: the Ride tab in the bottom row, which shows on the Eats tab whatever is under way
	function X.ride(S, c)
		c:clickOn(c.W.UI.state.tabs[1].button)
		S.w:advance(1)
		eq(c.W.UI.state.tab, "Ride")
	end
	function X.state(c, id)
		if id then return (c.W.Eats.Order(id) or {}).state end
		return (c.W.Eats.MyOrder() or {}).state
	end
	-- the order messages (o an order, a a yes, d a no, x an end, r a rating) one player sent
	function X.sent(S, c, sub) return E.sent(S.w, c.player.name, sub) end
	-- what a trade needs: both in one place, the stacks { id, count } by the Mage's hand, the money by the buyer's
	function X.trade(S, stacks, copper, by)
		local w, m, b = S.w, by or S.m, S.b
		ok(w:openTrade(m, b), "control: the trade window opens")
		w:advance(0.2)
		for i, s in ipairs(stacks or { { X.WATER, 20 } }) do w:tradeItem(m, i, s[1], s[2]) end
		if copper then w:typeTradeMoney(b, 0, 0, copper) end
		w:advance(0.3)
	end
	function X.both(S, by)
		S.w:tradeAccept(S.b)
		S.w:tradeAccept(by or S.m)
		S.w:advance(2)
	end
	return X
end
