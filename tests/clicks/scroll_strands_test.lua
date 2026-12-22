-- Scrolling strands an invisible button (attack 1) and a button half outside its list. The invisible buttons hang on UIParent at a place given in numbers: the
-- drawn button scrolls away, the invisible one stays until UI.SyncSecure lays it again. Every click here is the player's: a point on the screen,
-- whatever is on top there (tests/lib/overlays.lua). The promise: a message goes only to the one whose button is drawn under the mouse.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local O = dofile(T.dir .. "/lib/overlays.lua")
local red = dofile(T.dir .. "/lib/known_red.lua")(T)
local SELLERS = { "Dan Seller", "Bea Seller", "Cal Seller", "Eve Seller" }

local function clean(c, when)
	local f = O.faults(c)
	ok(#f == 0, "a click goes to the wrong thing " .. when .. ": " .. table.concat(f, "; "))
end

-- a rider on Home with four sellers heard in chat (a list longer than its view), the first one's Whisper pill scrolled in
local function heard()
	local w = T.newWorld()
	T.driver(w, T.ANITA)
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	c.W.db.heardSellers = true
	c.W.db.coach = true
	for _, n in ipairs(SELLERS) do w:addBot(n, { class = "WARLOCK" }) end
	c.W.UI.Toggle(true)
	w:advance(2.5)
	for _, n in ipairs(SELLERS) do w:chatFrom(n, "WTS summons to Undercity 2g", "CHANNEL", "Trade") w:advance(0.5) end
	w:advance(3)
	local s = c.W.UI.state.screens.home
	ok(s.heardPool and s.heardPool[4] and s.heardPool[4]:IsShown(), "four sellers are listed")
	ok((c.W.UI.state.scrollMax or 0) > 128, "the list is longer than its view")
	ok(c:scrollIntoView(s.heardPool[1].button), "the first Whisper pill can be scrolled in")
	w:advance(1.5)
	return w, c, s
end

local function middle(f) local r = H.rect(f) return r.l + r.w / 2, r.b + r.h / 2 end
-- the seller whose Whisper pill the player sees at a point, or nil
local function drawnAt(c, s, x, y)
	for _, row in ipairs(s.heardPool) do
		local r = row:IsShown() and H.rect(row.button)
		if r and x >= r.l and x <= r.l + r.w and y >= r.b and y <= r.b + r.h and c:onScreen(row.button) then return row.heardKey end
	end
end

test("clicks scroll: every notch of the sellers' list, once it rests: no invisible button is left behind, and each pill wholly in view whispers its own seller", function()
	local w, c, s = heard()
	local ui = c.W.UI.state
	local b = c.env.WuberHeardButton
	local seen, last = {}, nil
	c:wheelOn(s.clip, 1) c:wheelOn(s.clip, 1)
	for _ = 1, 12 do
		w:advance(1.5)
		clean(c, "at " .. ui.scroll)
		for _, row in ipairs(s.heardPool) do
			local all = O.reach(c, row.button, b)
			if row:IsShown() and all == 21 then
				local x, y = middle(row.button)
				c:moveMouse(x, y)
				w:advance(1.2)
				local _, got = O.reach(c, row.button, b)
				eq(got, 21, "every point of " .. row.heardKey .. "'s pill reaches the invisible button at " .. ui.scroll)
				seen[row.heardKey] = true
			end
		end
		if ui.scroll == last then break end
		last = ui.scroll
		c:wheelOn(s.clip, -1)
	end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	eq(n, 4, "all four sellers were scrolled in and pointed at")
	local x, y = middle(s.heardPool[4].button)
	c:clickAt(x, y)
	w:advance(0.5)
	eq(#w.whispers, 1, "one whisper")
	eq(c.W.Key(w.whispers[1].to), s.heardPool[4].heardKey, "to the seller under the mouse, the last of the list")
	T.clean(w)
end)

-- The page is redrawn at its new place within a frame or two, but the invisible button waits 0.4 s (HeardRows.lua HB.Scrolled).
red("clicks scroll: a notch of the wheel over a Whisper pill, then a click at once: the whisper goes to the seller drawn there, not to the one who scrolled away",
	{ fails = "the whisper went to eve seller, but the button drawn under the mouse is cal seller's",
		turns = "when the overlay is put away as the list starts to move (UI/Rider/HeardRows.lua HB.Scrolled)" }, function()
	local w, c, s = heard()
	local x, y = middle(s.heardPool[1].button)
	c:moveMouse(x, y)
	w:advance(0.3)
	c:wheel(x, y, -1)
	w:advance(0.2)
	local drawn = drawnAt(c, s, x, y)
	ok(drawn and drawn ~= s.heardPool[1].heardKey, "another seller's pill is under the mouse now (" .. tostring(drawn) .. ")")
	c:clickAt(x, y)
	w:advance(0.5)
	for _, m in ipairs(w.whispers) do
		local to = c.W.Key(m.to)
		ok(to == drawn, "the whisper went to " .. to .. ", but the button drawn under the mouse is " .. drawn .. "'s")
	end
	T.clean(w)
end)

red("clicks scroll: while the sellers' list moves no click is taken by an invisible button that was left behind",
	{ fails = "WuberHeardButton takes the click on", turns = "when the overlay is put away as the list starts to move (UI/Rider/HeardRows.lua HB.Scrolled)" }, function()
	local w, c, s = heard()
	for _, way in ipairs({ -1, 1, 1 }) do
		c:wheelOn(s.clip, way)
		for i = 1, 12 do
			w:advance(0.05)
			clean(c, ("%.2f s after the wheel"):format(i * 0.05))
		end
		w:advance(1.5)
	end
	T.clean(w)
end)

-- a Mage who delivers, the card with "Advertise deliveries" on Home: a click on it posts a line in a public channel
local function mage()
	local E = dofile(T.dir .. "/eats/lib.lua")(T)
	local w = T.newWorld()
	local m = E.mage(w, T.ANA)
	T.settle(w)
	m.W.db.coach = true
	m.W.db.sizeAsked = true
	m.W.Char().frontDoor = true
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	m.W.UI.Toggle(true)
	w:advance(4)
	local pill = m.W.Eats.AdvertTarget()
	ok(pill and H.visible(pill), "the Advertise deliveries pill is drawn")
	return w, m, pill, m.W.UI.state.screens.home.clip
end
local function posts(w) return #(w.chatPosts or {}) end

test("clicks scroll: the Mage's advert pill wholly in the list: the invisible button lies on it at every notch", function()
	local w, m, pill, clip = mage()
	local b = m.env.WuberEatsAdvertButton
	local whole = 0
	for _ = 1, 10 do
		w:advance(1.5)
		local all, got = O.reach(m, pill, b)
		if all == 21 then
			whole = whole + 1
			eq(got, 21, "every point of the pill at " .. m.W.UI.state.scroll)
			clean(m, "at " .. m.W.UI.state.scroll)
		end
		m:wheelOn(clip, -1)
	end
	ok(whole >= 3, "the pill was wholly in view a few times (" .. whole .. ")")
	T.clean(w)
end)

red("clicks scroll: the Mage's advert pill half outside the list: what sticks out over the edge posts no advert",
	{ fails = "outside the list posted an advert in a public channel", turns = "when Eats.AdvertTarget asks for the list's edges as the other overlays do (UI/Eats/Console.lua)" }, function()
	local w, m, pill, clip = mage()
	local edge = H.rect(clip)
	edge = edge.b + edge.h
	for _ = 1, 10 do
		local r = H.rect(pill)
		if r.b < edge and r.b + r.h > edge + 2 then break end
		m:wheelOn(clip, -1)
		w:advance(1.5)
	end
	local r = H.rect(pill)
	ok(r.b < edge and r.b + r.h > edge + 2, "the list's top edge cuts the pill")
	local before = posts(w)
	m:clickAt(r.l + r.w / 2, (edge + r.b + r.h) / 2)
	w:advance(1)
	eq(posts(w) == before, true, "a click on the heading, outside the list posted an advert in a public channel; no post")
	T.clean(w)
end)
