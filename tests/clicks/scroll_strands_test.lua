-- Scrolling strands an invisible button (attack 1) and a button half outside its list. The invisible buttons hang on UIParent at a place given in numbers: the
-- drawn button scrolls away, the invisible one stays until UI.SyncSecure lays it again. Every click here is the player's: a point on the screen,
-- whatever is on top there (tests/lib/overlays.lua). The promise: a message goes only to the one whose button is drawn under the mouse.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local O = dofile(T.dir .. "/lib/overlays.lua")
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)
local clean = C.clean

-- a rider on Home with six sellers heard in chat (a list longer than its view; four fit since the page got shorter in 3.0.0), the first one's Whisper pill scrolled in
local function heard(opts)
	opts = opts or {}
	opts.sellers = opts.sellers or C.SIX_SELLERS
	local w, c, s = C.heard(opts)
	ok((c.W.UI.state.scrollMax or 0) > 128, "the list is longer than its view")
	return w, c, s
end

-- the same with six of them: only then does the list's edge cut a pill at some notches (3.0.0: the page has no "Drive with Wuber" button any more, so the list
-- has more room, and with four every notch leaves whole pills)
local function six(lang)
	local o = lang[2] and C.language(lang[2]) or {}
	o.sellers = C.SIX_SELLERS
	return heard(o)
end

local function middle(f) local r = H.rect(f) return r.l + r.w / 2, r.b + r.h / 2 end
-- the seller whose Whisper pill the player sees at a point, or nil
local function drawnAt(c, s, x, y)
	for _, row in ipairs(s.heardPool) do
		local r = row:IsShown() and H.rect(row.button)
		if r and x >= r.l and x <= r.l + r.w and y >= r.b and y <= r.b + r.h and c:onScreen(row.button) then return row.heardKey end
	end
end

-- the list to a stop where its lower edge cuts a pill in half (a scrollbar stops anywhere, and where the notches stop follows how long the words are)
local function cutOne(c, s)
	local ui, view = c.W.UI.state, H.rect(s.clip)
	for _, row in ipairs(s.heardPool) do
		local r = row:IsShown() and H.rect(row.button)
		local to = r and ui.scroll - (r.b + r.h / 2 - view.b)
		if to and to > 0 and to < ui.scrollMax then return s.column.scroll:ScrollTo(to) end
	end
end

-- a Mage who delivers, the card with "Advertise deliveries" on Home: a click on it posts a line in a public channel
local mage = C.mage
local function posts(w) return #(w.chatPosts or {}) end

-- (German and Russian: longer words, taller rows, other places for the list's edges)
for _, lang in ipairs({ { "English" }, { "German", "deDE" }, { "Russian", "ruRU" } }) do
local function opts() return lang[2] and C.language(lang[2]) or {} end

test("clicks scroll: " .. lang[1] .. ": every notch of the sellers' list, once it rests: no invisible button is left behind, and each pill wholly in view whispers its own seller", function()
	local w, c, s = six(lang)
	local ui = c.W.UI.state
	local b = c.env.WuberHeardButton
	local seen, last, way, cut = {}, nil, -1, 0
	c:wheelOn(s.clip, 1) c:wheelOn(s.clip, 1)
	for _ = 1, 24 do
		w:advance(1.5)
		clean(c, "scrolled to " .. ui.scroll)
		for _, row in ipairs(s.heardPool) do
			local all = O.reach(c, row.button, b)
			-- (wholly in view: a pill that hangs a point over the list's edge has no invisible button, though every point asked is on it)
			local pill, view = H.rect(row.button), H.rect(s.clip)
			if row:IsShown() and all == O.ALL and pill.b >= view.b and pill.b + pill.h <= view.b + view.h then
				local x, y = middle(row.button)
				c:moveMouse(x, y)
				w:advance(1.2)
				local _, got = O.reach(c, row.button, b)
				eq(got, O.ALL, "every point of " .. row.heardKey .. "'s pill reaches the invisible button at " .. ui.scroll)
				seen[row.heardKey] = true
			end
		end
		-- (3.0.0) down and up again: from the end the notches stop at other places, where the list has to settle for its own pill to be whole. The next pill
		-- can hang over the edge even then, and the mouse can go there: nothing takes the click on what the edge cuts off.
		for _, row in ipairs(s.heardPool) do
			local pill, view = row:IsShown() and H.rect(row.button), H.rect(s.clip)
			local low, high = pill and math.max(pill.b, view.b) or 0, pill and math.min(pill.b + pill.h, view.b + view.h) or 0
			local x, y = pill and pill.l + pill.w / 2, (low + high) / 2
			local top = high - low > 2 and high - low < pill.h - 1 and c:frameAt(x, y)
			if top and (top == row.button or top == b) then
				c:moveMouse(x, y)
				w:advance(1.2)
				clean(c, "the mouse on what the edge leaves of " .. row.heardKey .. "'s pill, at " .. ui.scroll)
				cut = cut + 1
			end
		end
		local turn = ui.scroll == last
		if turn and way == 1 then break end
		last = ui.scroll
		if turn then way = 1 cutOne(c, s) else c:wheelOn(s.clip, way) end
	end
	ok(cut > 0, "control: the edge cut a pill and the mouse went there")
	-- (3.0.0) the list may rest a few points before its end, where the last pill is whole: to the notch that moves nothing any more
	repeat last = ui.scroll c:wheelOn(s.clip, -1) w:advance(1.5) until ui.scroll == last
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	eq(n, 6, "all six sellers were scrolled in and pointed at")
	local x, y = middle(s.heardPool[6].button)
	c:moveMouse(x, y)
	w:advance(1.2)
	c:clickAt(x, y)
	w:advance(0.5)
	eq(#w.whispers, 1, "one whisper")
	eq(c.W.Key(w.whispers[1].to), s.heardPool[6].heardKey, "to the seller under the mouse, the last of the list")
	T.clean(w)
end)

test("clicks scroll: " .. lang[1] .. ": the Mage's advert pill wholly in the list: the invisible button lies on it at every notch", function()
	local w, m, pill, clip = mage(opts())
	local b = m.env.WuberEatsAdvertButton
	local whole = 0
	for _ = 1, 10 do
		w:advance(1.5)
		local all, got = O.reach(m, pill, b)
		if all == O.ALL then
			whole = whole + 1
			eq(got, O.ALL, "every point of the pill at " .. m.W.UI.state.scroll)
			clean(m, "scrolled to " .. m.W.UI.state.scroll)
		end
		m:wheelOn(clip, -1)
	end
	ok(whole >= 3, "the pill was wholly in view a few times (" .. whole .. ")")
	T.clean(w)
end)
end

-- How soon every button is right again after a notch, whichever way the list goes.
test("clicks scroll: 0.6 s after one notch no invisible button is left behind, whichever way the list goes", function()
	local w, c, s = heard()
	for i, way in ipairs({ -1, -1, 1, 1 }) do
		c:wheelOn(s.clip, way)
		w:advance(0.6)
		clean(c, "0.6 s after notch " .. i)
		w:advance(1.5)
	end
	T.clean(w)
end)

-- The page is redrawn at its new place within a frame or two; until the list stands still no invisible button lies in it (UI/Secure.lua listMoves; until 3.0.0 it stayed 0.4 s).
test("clicks scroll: a notch of the wheel over a Whisper pill, then a click at once: the whisper goes to the seller drawn there, not to the one who scrolled away", function()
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

for _, lang in ipairs({ { "English" }, { "German", "deDE" } }) do
test("clicks scroll: " .. lang[1] .. ": a Whisper pill half outside the sellers' list: what sticks out over the edge whispers nobody", function()
	local w, c, s = six(lang)
	local clip = H.rect(s.clip)
	local top = clip.b + clip.h
	local cut, x, y, on
	c:wheelOn(s.clip, 1) c:wheelOn(s.clip, 1)
	-- (down and up again: from the end the notches stop at other places)
	local ui, way, last = c.W.UI.state, -1, nil
	for _ = 1, 24 do
		w:advance(1.5)
		for _, row in ipairs(s.heardPool) do
			local r = row:IsShown() and H.rect(row.button)
			if r and r.b < top - 2 and r.b + r.h > top + 2 then cut, x, y, on = r, r.l + r.w / 2, (top + r.b + r.h) / 2, (top + r.b) / 2 end
			if r and not cut and r.b < clip.b - 2 and r.b + r.h > clip.b + 2 then cut, x, y, on = r, r.l + r.w / 2, (clip.b + r.b) / 2, (clip.b + r.b + r.h) / 2 end
		end
		if cut then break end
		local turn = ui.scroll == last and way == -1
		last = ui.scroll
		if turn then way = 1 cutOne(c, s) else c:wheelOn(s.clip, way) end
	end
	ok(cut, "control: the list's edge cuts a pill")
	c:moveMouse(x, on) -- (the invisible button comes to the pill under the mouse)
	w:advance(0.5)
	eq(c:frameAt(x, on), c.env.WuberHeardButton, "the part in the list is the button")
	c:clickAt(x, y)
	w:advance(0.5)
	eq(#w.whispers, 0, "a click outside the list whispered to a seller; whispers")
	c:clickAt(x, on)
	w:advance(0.5)
	eq(#w.whispers, 1, "a click on what is seen of it whispers; whispers")
	T.clean(w)
end)
end

test("clicks scroll: while the sellers' list moves no click is taken by an invisible button that was left behind", function()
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

-- (3.0.0) The advert is pinned at the foot of the page of Wuber Eats. Until then it stood in Ride home's list, whose edge could cut it in half.
test("clicks scroll: the Mage's advert pill never moves with the page that scrolls, and a click beside it posts no advert", function()
	local w, m, pill, page = mage({})
	-- an order to answer, and More open: more than the page can show at once
	local b = T.rider(w, T.BEA, { class = "WARRIOR", spot = "Orgrimmar" })
	w:advance(10)
	b.W.UI.Show("home")
	for _ = 1, 90 do
		if #b.W.Eats.Couriers() > 0 then break end
		w:advance(1)
	end
	ok(b.W.Eats.PlaceOrder(b.W.Key(T.ANA), { { item = "w", stacks = 1 } }), "control: an order")
	w:advance(2)
	m:clickOn(page.conHolder.wuberEatsConsole.more)
	w:advance(1)
	local at, before, moved = H.rect(pill), posts(w), false
	for _, way in ipairs({ -1, -1, -1, 1, 1 }) do
		local was = page.column.scroll.offset
		m:wheelOn(page.column.scroll, way)
		w:advance(1.5)
		moved = moved or page.column.scroll.offset ~= was
		local r = H.rect(pill)
		ok(r.l == at.l and r.b == at.b and r.w == at.w and r.h == at.h, "the pill stands where it stood")
		clean(m, "a notch of the page")
		m:clickAt(r.l + r.w / 2, r.b + r.h + 2)
		m:clickAt(r.l + r.w / 2, r.b - 2)
		w:advance(1)
	end
	ok(moved, "control: the page did scroll")
	eq(posts(w) == before, true, "a click beside the button posted an advert in a public channel; no post")
	T.clean(w)
end)
