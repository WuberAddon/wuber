-- tests/v3_slots_request/setup.lua: scenes for the pages that ask for a summon (UI/Rider/Confirm.lua). A rider, one or two real
-- drivers, and the page as the player reaches it. No page's own field is read here: a button is found by the slot it holds or by its
-- words, so the same tests judge the drawing of 2.9 and the new one.
return function(T)
	local H, ok, eq = T.H, T.ok, T.eq
	local A = dofile(T.dir .. "/lib/attacks.lua")(T)
	local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
	local P = dofile(T.dir .. "/lib/player.lua")(T)
	local X = { A = A, C = C, P = P }
	-- a fault that is known, or a thing that is not built yet: tests/lib/known_red.lua. Red the day it is mended.
	X.waits = dofile(T.dir .. "/lib/known_red.lua")(T)

	-- as C.scene; toasts are kept in S.toasts
	function X.scene(opts)
		local S = C.scene(opts)
		S.UI, S.W, S.env = S.r.W.UI, S.r.W, S.r.env
		return S
	end

	-- the parts of the page under the mouse -----------------------------------
	local function parentOf(f) return H.state[f].parent end
	local function inside(f, frame)
		while f do
			if f == frame then return true end
			f = parentOf(f)
		end
		return false
	end
	X.inside = inside
	-- the smallest button on the page that names `line` as a whole line and isn't the slot's own
	function X.pick(S, line)
		local page, best, size = P.page(S.r), nil, nil
		local slot = S.UI.SlotButtons().request
		for _, f in ipairs(S.r.widgets) do
			if H.state[f].otype == "Button" and f ~= slot and H.visible(f) and inside(f, page) and P.says(S.r, line, f) then
				local r = H.rect(f)
				if not size or r.w * r.h < size then best, size = f, r.w * r.h end
			end
		end
		return best
	end
	function X.middle(f)
		local r = H.rect(f)
		return r.l + r.w / 2, r.b + r.h / 2
	end

	-- the pages ---------------------------------------------------------------
	-- open(S): as the player gets there. kind "driver": one driver at her price; "place": any driver at or under the price it says.
	-- button(S): the slot's button, nil while it asks nobody
	local function slot(S) return S.UI.SlotButtons().request end
	local function up(S)
		S.w:advance(2.5) -- (the first open plays a splash over the window)
		S.UI.RefreshNow()
		S.w:advance(0.6)
	end
	X.up = up
	X.PAGES = {
		{ id = "driver", kind = "driver", open = function(S) S.UI.Show("confirm", S.akey) up(S) end },
		{ id = "place", kind = "place", open = function(S) S.UI.Show("place", C.PLACE) up(S) end },
		{ id = "where", kind = "place", tiles = true, open = function(S)
			S.W.SetAdvanced(false)
			S.UI.Show("home")
			up(S)
			S.r:clickOn(X.pick(S, S.W.PlaceLabel(C.PLACE)) or error("control: no tile for " .. C.PLACE, 0))
			S.w:advance(1)
		end },
	}
	function X.button(S)
		return slot(S) or error("control: no button on the screen asks for a summon (" .. tostring(S.UI.state.screen) .. ")", 2)
	end
	-- way "stuck": the game keeps the invisible button up to the end of the fight; a press on it asks nobody
	function X.asksNobody(S, what, way)
		ok(slot(S) == nil, what .. ": a button still asks for a summon")
		local over = S.env.WuberRequestButton
		if way == "stuck" then return X.nobody((X.click(S, over)), what .. ": a press on the stuck button") end
		ok(not H.visible(over), what .. ": the invisible button is still up")
	end

	-- a click, and what went out by it ----------------------------------------
	-- way "calm", "stuck" (the invisible button was up when the fight began), "drawn" (the game let Wuber take it away)
	X.WAYS = { "calm", "stuck", "drawn" }
	function X.fight(S, way)
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		S.w:advance(0.6)
	end
	-- one press at a point -> { asks = { { to, place, price } }, cancels, whispers }, what the rider was told
	function X.press(S, x, y, wait)
		C.mark(S)
		for i = #S.toasts, 1, -1 do S.toasts[i] = nil end
		S.r:moveMouse(x, y)
		S.r:clickAt(x, y)
		S.w:advance(wait or 0.3)
		return C.sent(S), S.toasts[#S.toasts]
	end
	function X.click(S, b, wait)
		local x, y = X.middle(b)
		return X.press(S, x, y, wait)
	end
	function X.nobody(sent, what)
		eq(#sent.asks, 0, what .. ": asked " .. tostring(sent.asks[1] and sent.asks[1].to))
		eq(#sent.whispers, 0, what .. ": whispered " .. tostring(sent.whispers[1] and sent.whispers[1].text))
	end
	-- exactly one request for what the page said: want { to, place, price }, or most in place of price; says: how the whisper ends when it does
	-- not name that price ("for 0g": a guild ride on the house, whose request still carries the driver's usual fare)
	function X.one(S, sent, want, what, fight)
		eq(#sent.asks, 1, what .. ": one driver is asked (the rider was told: " .. tostring(S.toasts[#S.toasts]) .. ")")
		local ask = sent.asks[1]
		if want.to then eq(ask.to, want.to, what .. ": the driver") end
		eq(ask.place, want.place, what .. ": the place")
		if want.price then eq(ask.price, want.price, what .. ": the price") end
		if want.most then ok(ask.price <= want.most, what .. ": " .. ask.price .. " is more than the page said") end
		eq(#sent.whispers, fight and 0 or 1, what .. ": whispers")
		if not fight then
			local x = sent.whispers[1]
			ok(S.W.Key(x.to) == S.W.Key(ask.to), what .. ": the whisper goes to " .. tostring(x.to))
			local said
			if want.says then said = x.text:sub(-#want.says - 1) == " " .. want.says else said = C.says(S.r, x.text, ask.price) end
			ok(x.text:find(ask.place, 1, true) and said, what .. ": the whisper says something else: " .. x.text)
		end
		eq(#S.w.violations, 0, what .. ": nothing protected is tried")
	end

	-- the drivers -------------------------------------------------------------
	-- the driver changes something; the rider's addon has heard of it, the page is drawn just before
	function X.learn(S, change, known)
		C.undrawn(S, change, known)
	end
	function X.priced(S, copper)
		return function() S.a.offer.price = copper end, function() return S.W.drivers[S.akey] and S.W.drivers[S.akey].price == copper end
	end
	function X.state(S, who, key, state)
		return function() who.offer.state = state end, function() return S.W.drivers[key] and S.W.drivers[key].state == state end
	end

	-- made-up drivers (states.lua): a rider alone in the world, and what the gallery calls g ---------------------------------------
	function X.made(data)
		local w = T.newWorld()
		-- (they are in the game, or the whisper bounces and Wuber takes them off its list)
		for _, name in ipairs({ "Mia Runner", "Nia Walker", "Tal Venn", "Dan Seller", "Bob Stone" }) do w:addBot(name, { spot = "Ratchet", class = "WARLOCK" }) end
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
		T.settle(w)
		w:advance(10)
		local S = { w = w, r = r, W = r.W, UI = r.W.UI, env = r.env, toasts = {} }
		S.W.db.coach, S.W.db.sizeAsked = true, true
		if S.W.Char then S.W.Char().frontDoor = true S.W.Char().wizard = true end
		local real = S.UI.Toast
		S.UI.Toast = function(text, ...) S.toasts[#S.toasts + 1] = tostring(text) return real(text, ...) end
		local g = { W = S.W, UI = S.UI, env = S.env, data = data, view = "folded" }
		function g.wait(secs) w:advance(secs) end
		function g.click(b) r:clickOn(b) end
		return S, g
	end
	-- every line on the page
	function X.lines(S, frame)
		local out = {}
		frame = frame or P.page(S.r)
		for _, f in ipairs(S.r.widgets) do
			local s = H.state[f]
			if s.otype == "FontString" and s.text and s.text ~= "" and H.visible(f) and inside(f, frame) then out[#out + 1] = P.plain(s.text) end
		end
		return out
	end
	-- one of the lines on this button is this entry (Words: tests/gallery/words.lua)
	function X.saysOn(S, b, entry, Words)
		for _, line in ipairs(X.lines(S, b)) do if Words.is(S.W, entry, line) then return true end end
		return false
	end
	-- the smallest button on the page with this entry on it, greyed or not
	function X.pickLine(S, entry, Words)
		local page, best, size = P.page(S.r), nil, nil
		for _, f in ipairs(S.r.widgets) do
			if H.state[f].otype == "Button" and H.visible(f) and inside(f, page) and X.saysOn(S, f, entry, Words) then
				local r = H.rect(f)
				if not size or r.w * r.h < size then best, size = f, r.w * r.h end
			end
		end
		return best
	end
	return X
end
