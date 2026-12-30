-- tests/attacks/contracts.lua: the promises a screen with a summon button must keep, written once and called with that screen's
-- own button. Loaded with   local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
--
-- A screen (tests/attacks/screens.lua) is a table:
--   id, name       short names for the test
--   kind           "driver": the page names one driver and a price; "place": it books whoever goes to the place, "up to" a price
--   simple         true: the rider is in Simple mode
--   open(S)        brings the page up as a player would, drawn and settled
--   button(S)      the drawn button (a region with a place on the screen); clicks go through the hit test, never to a script
--   overlay        the global name of the invisible button that lies on it out of a fight
--   words(S)       the text that says what the click costs (on the button, or on the driver's card)
--   other(S)       takes the player from T.ANITA's offer (or place) to T.BOB's, as a player would
--   tap(S, place)  the player taps a place on a page that has places to tap (nil: it has none)
-- S is the scene C.scene makes: S.w the world, S.r the rider, S.a and S.b two drivers, S.toasts what the rider was told.
-- To check a new screen: add it to screens.lua and call the contract with it in the test file that has the old one.
return function(T, A)
	local H, eq, ok = T.H, T.eq, T.ok
	local C = {}

	C.SHOWN, C.HIKED = 10100, 80000 -- 1g 1s on the screen, 8g after (under the 10g most riders allow: only the screen says 1g 1s)
	C.PLACE, C.ELSEWHERE = "Ratchet", "Booty Bay"
	-- the longest name of all places, two lines on a tile in German and in Russian (an Alliance town: opts.faction)
	C.LONG_PLACE = "Feathermoon Stronghold"
	C.LONG_SPOT = { mapID = 1444, x = 0.304, y = 0.432, zone = "Feralas", sub = C.LONG_PLACE }

	---------------------------------------------------------------------------
	-- The scene
	---------------------------------------------------------------------------

	-- A driver with real beacons whose offer a test changes: d.offer = { price, state, danger, queue }; the place is where he stands.
	local function driver(w, name, spot, price, state, faction, version)
		local d = T.driver(w, name, { spot = spot, netOnly = true, faction = faction, version = version })
		d.offer = { price = price, state = state or "open" }
		local W, env = d.W, d.env
		W.SetLocalDriver(function()
			if W.Char().drive ~= true then return nil end
			local m = env.C_Map.GetBestMapForUnit("player")
			local pos = m and env.C_Map.GetPlayerMapPosition(m, "player")
			local sub = env.GetSubZoneText()
			return { dest = (sub ~= "" and sub) or env.GetZoneText(), mapID = m, x = pos and pos.x, y = pos and pos.y,
				price = d.offer.price, service = W.Me(), state = d.offer.state, team = 3, seats = 4,
				danger = d.offer.danger, dangerSecs = d.offer.danger and 5 or nil, queue = d.offer.queue, guildHouse = d.offer.house }
		end)
		if state ~= "off" then T.goOnline(d) end -- ("off": T.goOnline(d) later)
		return d
	end

	-- opts: second = the second driver's { price, state, spot } or nil; rider = T.rider's options; faction = everybody's side (Horde);
	-- house = the first driver is in the rider's guild and her guild rides are on the house (both on 3.0.0: from then on it is promised);
	-- turns = close fares take turns, as in the game
	function C.scene(opts)
		opts = opts or {}
		local S = { w = T.newWorld(opts.world), toasts = {} }
		local rider = opts.rider or {}
		rider.faction = rider.faction or opts.faction
		if opts.house then rider.version = "3.0.0" end
		S.r = T.rider(S.w, T.TESTCHAR, rider)
		S.a = driver(S.w, T.ANITA, opts.spot or C.PLACE, opts.price or C.SHOWN, nil, opts.faction, rider.version)
		if opts.second then S.b = driver(S.w, T.BOB, opts.second.spot or C.PLACE, opts.second.price, opts.second.state, opts.faction) end
		S.drivers = { [T.ANITA] = S.a, [T.BOB] = S.b }
		if opts.house then
			S.w:player(T.ANITA).guild, S.w:player(T.TESTCHAR).guild = "Night Shift", "Night Shift"
			S.a.offer.house = true
		end
		T.settle(S.w)
		local W = S.r.W
		W.db.coach = true
		-- (2.9.8: here every copper counts, so that the driver first in line is the cheaper one; who shares close fares: tests/v2961/close_fares_test.lua)
		if not opts.turns then W.DriverList.CLOSE_FARE = 0 end
		local real = W.UI.Toast
		W.UI.Toast = function(text, ...) S.toasts[#S.toasts + 1] = tostring(text) return real(text, ...) end
		S.akey, S.bkey = W.Key(T.ANITA), W.Key(T.BOB)
		return S
	end

	function C.open(S, screen)
		if screen.simple then S.r.W.SetAdvanced(false) end
		screen.open(S)
		S.w:advance(2.5) -- (the first open plays a splash over the window)
		S.r.W.UI.RefreshNow()
		local b = screen.button(S)
		ok(b and H.visible(b), "control: the button of " .. screen.name .. " is drawn")
		return b
	end

	-- the colour codes out of a text
	local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	function C.sees(c, words)
		for _, t in ipairs(c:visibleTexts()) do
			if plain(t):find(words, 1, true) then return true end
		end
		return false
	end
	-- as a price: "1g 1s" is not said by "11g 1s"
	function C.says(c, text, copper)
		local words = c.W.Money(copper)
		local t = " " .. plain(text) .. " "
		local s = t:find(words, 1, true)
		while s do
			if not t:sub(s - 1, s - 1):find("[%d]") then return true end
			s = t:find(words, s + 1, true)
		end
		return false
	end
	function C.seesPrice(c, copper)
		for _, t in ipairs(c:visibleTexts()) do
			if C.says(c, t, copper) then return true end
		end
		return false
	end
	local function same(S, a, b) return a ~= nil and b ~= nil and S.r.W.Key(a) == S.r.W.Key(b) end
	-- the driver's own list of riders has this rider (what the driver sees, not what was sent)
	function C.holds(S, who)
		for _, x in ipairs(S.drivers[who].W.incoming) do
			if same(S, x.buyer, S.r.player.name) then return true end
		end
		return false
	end

	-- What the rider sent from now on: C.mark(S), then C.sent(S) -> { asks = { { to, place, price } }, whispers = { { to, text } } }
	function C.mark(S) S.log0, S.wh0 = #S.w.addonLog, #S.w.whispers end
	function C.sent(S)
		local out = { asks = {}, cancels = {}, whispers = {} }
		for i = S.log0 + 1, #S.w.addonLog do
			local e = S.w.addonLog[i]
			if e.prefix == "WUBER" and e.from == S.r.player.name then
				local f = T.fields(e)
				if f[1] == "R" then out.asks[#out.asks + 1] = { to = e.target, place = f[4], price = tonumber(f[5]) } end
				if f[1] == "C" then out.cancels[#out.cancels + 1] = { to = e.target, id = f[3] } end
			end
		end
		for i = S.wh0 + 1, #S.w.whispers do
			local x = S.w.whispers[i]
			if x.from == S.r.player.name then out.whispers[#out.whispers + 1] = x end
		end
		return out
	end

	-- Steps the world until the rider's addon knows a change while the page still shows what it drew just before: the quarter
	-- second between two redraws, where the screen and the driver's word differ. The page is drawn right before every step.
	function C.undrawn(S, change, known)
		change(S)
		for _ = 1, 300 do
			S.r.W.UI.RefreshNow()
			S.w:advance(0.1)
			if known(S) then return true end
		end
		error("control: the change never reached the rider", 2)
	end

	-- One click was one request, to the driver, place and price wanted, that reached the driver's own list; out of a fight with one
	-- whisper that says the same to the same driver, in a fight with none. want: { to, place, price | most, words }: `words` is the
	-- text on the screen that said the price as the player clicked.
	function C.oneRequest(S, sent, way, want, when)
		when = when or "one click"
		local ask, x = sent.asks[1], sent.whispers[1]
		A.promise(#sent.asks == 1, ("%s asks one driver (asked %d)"):format(when, #sent.asks))
		if want.to then
			A.promise(ask.to == want.to, ("%s asks the driver the page names (%s, asked %s)"):format(when, want.to, ask.to))
		end
		A.promise(ask.place == want.place, ("%s asks for the place shown (%s, asked for %s)"):format(when, want.place, ask.place))
		if want.price then A.promise(ask.price == want.price, when .. " asks at the price shown (asked " .. S.r.W.Money(ask.price) .. ")") end
		if want.most then A.promise(ask.price <= want.most, when .. " asks at the price shown or less") end
		if want.words then A.promise(C.says(S.r, want.words, ask.price), when .. " asks at the price its own words said: " .. want.words) end
		if way == "stuck" or way == "drawn" then
			A.promise(#sent.whispers == 0 and #S.w.violations == 0, "in a fight nothing protected is tried")
		else
			A.promise(#sent.whispers == 1, ("%s whispers the driver too (%d whispers)"):format(when, #sent.whispers))
			A.promise(same(S, x.to, ask.to), ("the whisper goes to the driver who is asked (%s, not %s)"):format(ask.to, tostring(x.to)))
			A.promise(x.text:find(ask.place, 1, true) and C.says(S.r, x.text, ask.price), "the whisper says the same place and price: " .. x.text)
		end
		S.w:advance(1)
		A.promise(C.holds(S, ask.to), "the request is in the driver's own list")
	end
	-- a second open driver whom no click of the scene may reach: beside a driver's page a cheaper one, beside a place's page a dearer one
	function C.rival(screen) return { price = screen.kind == "driver" and 10000 or 10200 } end
	local function shownDriver(screen) return screen.kind == "driver" and T.ANITA or nil end

	---------------------------------------------------------------------------
	-- A fight
	---------------------------------------------------------------------------

	-- as the game does it: Wuber gets one last moment to put its invisible buttons away
	function C.fight(S, c) S.w:enterCombat(c or S.r) end
	-- the lockdown came first: whatever invisible button is up stays up, stuck where it is
	function C.fightStuck(S, c)
		c = c or S.r
		c.player.combat = true
		c:fire("PLAYER_REGEN_DISABLED")
	end

	---------------------------------------------------------------------------
	-- 1. What the screen shows at the click is what is asked for
	---------------------------------------------------------------------------

	-- the four ways a click on Request reaches the engine
	C.WAYS = { "before", "after", "stuck", "drawn" }
	C.WAY_NAME = { before = "the whisper made before the click acts", after = "the request sent after the click acted",
		stuck = "the invisible button stuck in a fight", drawn = "the drawn button in a fight" }

	-- what changes while the page still shows the old words, per kind of page
	C.CHANGES = {
		driver = {
			price = { name = "the driver raised the price", scene = { second = { price = 10000 } }, make = function(S) S.a.offer.price = C.HIKED end,
				known = function(S) local d = S.r.W.drivers[S.akey] return d and d.price == C.HIKED end },
			place = { name = "the driver moved to another place", scene = { second = { price = 10000 } }, make = function(S) S.w:move(T.ANITA, C.ELSEWHERE) end,
				known = function(S) local d = S.r.W.drivers[S.akey] return d and d.dest == C.ELSEWHERE end },
		},
		place = {
			price = { name = "the only driver raised the price", scene = {}, make = function(S) S.a.offer.price = C.HIKED end,
				known = function(S) local d = S.r.W.drivers[S.akey] return d and d.price == C.HIKED end },
			driver = { name = "the driver shown got busy and a dearer one opened", scene = { second = { price = C.HIKED, state = "busy" } },
				make = function(S) S.a.offer.state, S.b.offer.state = "busy", "open" end,
				known = function(S)
					local a, b = S.r.W.drivers[S.akey], S.r.W.drivers[S.bkey]
					return a and b and a.state == "busy" and b.state == "open"
				end },
		},
	}

	local function judge(S, screen, sent, which)
		if which ~= "after" then
			for _, x in ipairs(sent.whispers) do
				A.promise(x.text:find("1g 1s", 1, true) and x.text:find(C.PLACE, 1, true),
					"no whisper for another price or place than the screen shows (it said: " .. x.text .. ")")
				A.promise(screen.kind ~= "driver" or same(S, x.to, T.ANITA), "no whisper to another driver than the page names (" .. tostring(x.to) .. ")")
			end
		end
		if which ~= "before" then
			for _, x in ipairs(sent.asks) do
				A.promise(x.price <= C.SHOWN, "no request above the price on the screen (asked " .. x.to .. " at " .. S.r.W.Money(x.price) .. ")")
				A.promise(x.place == C.PLACE, "no request for another place than the screen shows (asked " .. x.to .. " for " .. x.place .. ")")
				A.promise(screen.kind ~= "driver" or x.to == T.ANITA, "no request to another driver than the page names (asked " .. x.to .. ")")
			end
		end
	end

	-- The page shows a driver (or a place) at 1g 1s. That changes, and the player clicks before the page is drawn again: nothing dearer
	-- and nothing elsewhere is asked for. Then the page shows the new state and a second click works (never a dead button).
	function C.shownIsBooked(screen, way, change)
		local ch = assert(C.CHANGES[screen.kind][change], "no such change for this kind of page")
		local S = C.scene(ch.scene)
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		local over = r.env[screen.overlay]
		eq(r:topAt(button), over, "control: out of a fight the invisible button lies on the drawn one")
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		if way == "stuck" then eq(r:topAt(button), over, "control: the invisible button is stuck over the drawn one") end
		if way == "drawn" then ok(r:topAt(button) ~= over, "control: the invisible button is away in the fight") end
		C.undrawn(S, ch.make, ch.known)
		ok(C.says(r, screen.words(S), C.SHOWN) and not C.seesPrice(r, C.HIKED), "control: the page still shows 1g 1s")
		ok(C.sees(r, C.PLACE) and not C.sees(r, C.ELSEWHERE), "control: the page still shows " .. C.PLACE)
		C.mark(S)
		local told = #S.toasts
		r:clickOn(button)
		w:advance(0.3)
		local sent = C.sent(S)
		judge(S, screen, sent, way)
		if way == "stuck" or way == "drawn" then
			A.promise(#sent.whispers == 0, "in a fight nothing protected is tried")
		else
			A.promise(#sent.whispers == #sent.asks, ("no whisper without its request, no request without its whisper (%d and %d)"):format(
				#sent.whispers, #sent.asks))
		end
		if #sent.asks == 0 then
			A.promise(#S.toasts > told, "a click that asks for nothing says so")
			w:advance(1.5)
			r.W.UI.RefreshNow()
			local place = change == "place" and C.ELSEWHERE or C.PLACE
			local price = change == "place" and C.SHOWN or C.HIKED
			local words = screen.words(S)
			A.promise(C.says(r, words, price) and C.sees(r, place), "after the refused click the page shows the new offer")
			C.mark(S)
			r:clickOn(button)
			w:advance(0.3)
			C.oneRequest(S, C.sent(S), way, { to = change == "driver" and T.BOB or T.ANITA, place = place, price = price, words = words }, "a second click")
		end
		T.clean(w)
	end

	-- What the page says is off the fare can end too: her guild rides are on the house no more.
	C.LESS = {
		house = { name = "the driver switched her guild rides off", scene = { house = true }, words = "On the house",
			make = function(S) S.a.offer.house = nil end,
			known = function(S) return not S.r.W.GuildRideWith(S.r.W.drivers[S.akey]) end },
	}
	-- The page says that there is nothing to pay. That ends, and the player clicks before the page is drawn again: nobody is asked for a
	-- fare the page did not show. Then the page shows the fare, and a second click asks at it.
	function C.freeIsKept(screen, way, what)
		local less = C.LESS[what]
		local S = C.scene(less.scene)
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		ok(C.sees(r, less.words), "control: the page says " .. less.words)
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		C.undrawn(S, less.make, less.known)
		ok(C.sees(r, less.words), "control: the page still says it")
		C.mark(S)
		local told = #S.toasts
		r:clickOn(button)
		w:advance(0.3)
		local sent = C.sent(S)
		if way ~= "after" then A.promise(#sent.whispers == 0, "no whisper for a fare that the screen says is nothing") end
		if way ~= "before" then A.promise(#sent.asks == 0, "no request for a fare that the screen says is nothing") end
		A.promise(#S.toasts > told, "a click that asks for nothing says so")
		w:advance(1.5)
		r.W.UI.RefreshNow()
		A.promise(not C.sees(r, less.words) and C.seesPrice(r, C.SHOWN), "after the refused click the page shows the fare")
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), way, { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "a second click")
		T.clean(w)
	end

	-- "Up to 1g 2s", a favourite at 1g 1s first in line. She raises her price before the page is drawn again: she is neither asked nor
	-- whispered, the other driver is, at the price shown.
	function C.favouriteRaised(screen, way)
		local S = C.scene({ second = { price = 10200 } })
		local w, r = S.w, S.r
		r.W.ToggleFav(S.akey)
		ok(r.W.IsFav(S.akey), "control: she is a favourite")
		local button = C.open(S, screen)
		eq(r.W.Booking.Plan(C.PLACE, 100000).drivers[1].key, S.akey, "control: and first in line")
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		C.undrawn(S, function() S.a.offer.price = C.HIKED end, function() return r.W.drivers[S.akey].price == C.HIKED end)
		eq(r.W.Booking.Plan(C.PLACE, 100000).drivers[1].key, S.akey, "control: at her new price she would still be first")
		local words = screen.words(S)
		ok(C.says(r, words, 10200), "control: the page still says up to 1g 2s")
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		local sent = C.sent(S)
		for _, x in ipairs(sent.whispers) do A.promise(not same(S, x.to, T.ANITA), "no whisper to a favourite who raised her price") end
		C.oneRequest(S, sent, way, { to = T.BOB, place = C.PLACE, price = 10200, words = words }, "one click")
		T.clean(w)
	end

	-- The offer gets worse, the page is drawn again, and the click comes 50 ms later: nobody can have read the new one, so it asks for
	-- nothing and says so. A second later the same click books what the page says. what: "price" (default), "place", or one of C.LESS.
	function C.unread(screen, way, what)
		what = what or "price"
		local ch = C.CHANGES[screen.kind][what] or C.LESS[what]
		local S = C.scene(ch.scene)
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		C.undrawn(S, ch.make, ch.known)
		r.W.UI.RefreshNow()
		local price, place = what == "price" and C.HIKED or C.SHOWN, what == "place" and C.ELSEWHERE or C.PLACE
		ok(C.says(r, screen.words(S), price) or C.seesPrice(r, price), "control: the page shows the fare now")
		ok(C.sees(r, place) and not (ch.words and C.sees(r, ch.words)), "control: the page is drawn again")
		w:advance(0.05)
		C.mark(S)
		local told = #S.toasts
		r:clickOn(button)
		w:advance(0.05)
		local sent = C.sent(S)
		A.promise(#sent.asks == 0 and #sent.whispers == 0, "a click 50 ms after an offer got worse asks nobody")
		A.promise(#S.toasts > told, "a click that asks for nothing says so")
		w:advance(1)
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), way, { to = T.ANITA, place = place, price = price }, "a click a second later")
		T.clean(w)
	end

	-- "Up to 1g 1s". A favourite at 8g opens, who would be first in line; the page is drawn again ("up to 8g") and the click comes 50 ms
	-- later. The one at 1g 1s is asked and whispered, and after her no nobody dearer is.
	function C.dearerOpened(screen, way)
		local S = C.scene({ second = { price = C.HIKED, state = "busy" } })
		local w, r = S.w, S.r
		r.W.ToggleFav(S.bkey)
		local button = C.open(S, screen)
		ok(C.says(r, screen.words(S), C.SHOWN), "control: the button said 1g 1s")
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		C.undrawn(S, function() S.b.offer.state = "open" end, function()
			local b = r.W.drivers[S.bkey]
			return b and b.state == "open"
		end)
		eq(r.W.Booking.Plan(C.PLACE, 100000).drivers[1].key, S.bkey, "control: the favourite is first in line now")
		r.W.UI.RefreshNow()
		ok(C.says(r, screen.words(S), C.HIKED), "control: the button says up to 8g")
		w:advance(0.05)
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), way, { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "a click 50 ms after the dearer one came")
		C.declineNow(S, T.ANITA)
		w:advance(2)
		for _, x in ipairs(C.sent(S).asks) do
			A.promise(x.price <= C.SHOWN, "nobody dearer is asked after her no (asked " .. x.to .. " at " .. r.W.Money(x.price) .. ")")
		end
		T.clean(w)
	end

	-- The button is on the page the whole time and asks nobody ("That driver has paused for now", "Tell me when a driver opens"). An
	-- offer comes to it, at 8g, and the click meant for the old words comes 50 ms later: nobody is asked. A second later it books.
	function C.cameOn(screen, way)
		local S = C.scene({})
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		if screen.tap then screen.tap(S, C.PLACE) end
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		S.a.offer.state = "paused"
		C.waitFor(S, "her pause", function() return r.W.drivers[S.akey].state == "paused" end)
		w:advance(5)
		ok(H.visible(button) and r.W.UI.SlotButtons().request == nil, "control: the button is there and asks nobody")
		C.undrawn(S, function() S.a.offer.state, S.a.offer.price = "open", C.HIKED end, function()
			local d = r.W.drivers[S.akey]
			return d.state == "open" and d.price == C.HIKED
		end)
		r.W.UI.RefreshNow()
		ok(C.says(r, screen.words(S), C.HIKED), "control: the same button asks at 8g now")
		w:advance(0.05)
		C.mark(S)
		local told = #S.toasts
		r:clickOn(button)
		w:advance(0.05)
		local sent = C.sent(S)
		A.promise(#sent.asks == 0 and #sent.whispers == 0, "a click 50 ms after the offer came asks nobody")
		A.promise(#S.toasts > told, "a click that asks for nothing says so")
		w:advance(1)
		local words = screen.words(S)
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), way, { to = T.ANITA, place = C.PLACE, price = C.HIKED, words = words }, "a click a second later")
		T.clean(w)
	end

	-- The same from the start: the page opens on a driver who can't take anybody (or a town without one), so its button never had an offer.
	function C.firstOffer(screen, way)
		local town = screen.tap and "Undercity" or C.PLACE -- (one of the towns "Where to?" shows without a driver too)
		local S = C.scene({ spot = town })
		local w, r = S.w, S.r
		S.a.offer.state = "paused"
		C.waitFor(S, "her pause", function() return r.W.drivers[S.akey].state == "paused" end)
		local button = C.open(S, screen)
		if screen.tap then screen.tap(S, town) end
		if way == "drawn" then C.fight(S) end
		w:advance(3)
		ok(H.visible(button) and r.W.UI.SlotButtons().request == nil, "control: the button is there and asks nobody")
		C.undrawn(S, function() S.a.offer.state = "open" end, function() return r.W.drivers[S.akey].state == "open" end)
		r.W.UI.RefreshNow()
		ok(C.says(r, screen.words(S), C.SHOWN), "control: it asks now")
		w:advance(0.05)
		C.mark(S)
		r:clickOn(button)
		w:advance(0.05)
		local sent = C.sent(S)
		A.promise(#sent.asks == 0 and #sent.whispers == 0, "a click 50 ms after the first offer came asks nobody")
		w:advance(1)
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), way, { to = T.ANITA, place = town, price = C.SHOWN }, "a click a second later")
		T.clean(w)
	end

	-- The town "Where to?" names has no driver left, and nobody tapped a tile. how: "double" the first click comes just before the page is
	-- drawn again and is refused, the second half of the double-click comes after it; "held" the mouse button goes down before and comes up
	-- after it. Neither asks for another town, and the page stays with its own: another one is asked for once its tile was tapped.
	function C.movedOn(screen, way, how)
		local S = C.scene({ second = { price = C.HIKED, spot = C.ELSEWHERE } })
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		ok(C.says(r, screen.words(S), C.SHOWN), "control: the button says 1g 1s")
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		C.undrawn(S, function() S.a.offer.state = "busy" end, function() return r.W.drivers[S.akey].state == "busy" end)
		local at = H.rect(button)
		local x, y = at.l + at.w / 2, at.b + at.h / 2
		C.mark(S)
		local told = #S.toasts
		if how == "held" then
			r:hold(x, y, 0.3)
			w:advance(0.05)
		else
			r:hold(x, y, 0.05)
			w:advance(0.15)
			r:hold(x, y, 0.05)
			w:advance(0.05)
		end
		local sent = C.sent(S)
		A.promise(#sent.asks == 0 and #sent.whispers == 0, "a click meant for one town never asks for another")
		-- (held on the drawn button: it became the bell meanwhile, and a press on a button whose act has changed is let go, as everywhere)
		if not (how == "held" and way == "drawn") then A.promise(#S.toasts > told, "a click that asks for nothing says so") end
		w:advance(3)
		C.mark(S)
		A.promise(C.sees(r, C.PLACE) and not r.W.UI.SlotButtons().request, "the page stays with the town the button has named")
		r:clickOn(button)
		w:advance(0.3)
		sent = C.sent(S)
		A.promise(#sent.asks == 0 and #sent.whispers == 0, "a click there, however late, asks for no other town")
		screen.other(S)
		w:advance(1)
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), way, { to = T.BOB, place = C.ELSEWHERE, price = C.HIKED }, "a click once the other town was tapped")
		T.clean(w)
	end

	-- The player tapped a town. Its driver goes: the page stays with that town, asks nobody, and books it again when she is back.
	function C.staysWithTap(screen)
		local S = C.scene({ second = { price = C.HIKED, spot = C.ELSEWHERE } })
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		screen.other(S)
		w:advance(0.3)
		screen.tap(S, C.PLACE)
		w:advance(0.05)
		C.mark(S)
		local before = screen.words(S)
		ok(C.says(r, before, C.SHOWN), "control: the town tapped is on the button")
		S.a.offer.state = "busy"
		C.waitFor(S, "that she is busy", function() return r.W.drivers[S.akey].state == "busy" end)
		w:advance(5)
		A.promise(C.sees(r, C.PLACE) and not r.W.UI.SlotButtons().request, "the page stays with the town the player tapped, and asks nobody")
		r:clickOn(button)
		w:advance(0.5)
		A.promise(#C.sent(S).asks == 0, "a click there asks for no other town")
		S.a.offer.state = "open"
		C.waitFor(S, "that she is open", function() return r.W.drivers[S.akey].state == "open" end)
		w:advance(2)
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), "after", { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "when she is back one click")
		T.clean(w)
	end

	-- The player's own pick on a page that is up counts from the first click: another driver, another town. (open: the page of T.ANITA's)
	function C.pickCounts(screen, way)
		local S = C.scene({ second = { price = 10200, spot = C.ELSEWHERE } })
		local w, r = S.w, S.r
		C.open(S, screen)
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		screen.other(S)
		w:advance(0.1)
		local button = screen.button(S)
		ok(C.says(r, screen.words(S), 10200), "control: the page shows the other one")
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), way, { to = T.BOB, place = C.ELSEWHERE, price = 10200 }, "a click a tenth of a second after the player's own pick")
		T.clean(w)
	end

	-- A double-click on Request, the two halves 0.1 to 0.45 s apart: one request, and Cancel of the page that follows, drawn at the same
	-- place, is not clicked by its second half. A click after that cancels.
	function C.doubleClick(screen, way)
		-- (3.0.0: also with Cancel where it was until then, under the second click: C.cancelInBigPlace)
		for i = 1, screen.id == "home" and 4 or 8 do
			local gap, under = ({ 0.1, 0.2, 0.3, 0.45 })[(i - 1) % 4 + 1], i > 4
			local S = C.scene({ second = C.rival(screen) })
			local w, r = S.w, S.r
			local button = C.open(S, screen)
			if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
			w:advance(0.5)
			local at = H.rect(button)
			local x, y = at.l + at.w / 2, at.b + at.h / 2
			C.mark(S)
			r:moveMouse(x, y)
			r:clickAt(x, y)
			w:advance(gap)
			if under then C.cancelInBigPlace(S) end
			local told = #S.toasts
			r:clickAt(x, y)
			w:advance(0.2)
			local sent = C.sent(S)
			A.promise(#sent.asks == 1 and #sent.cancels == 0 and r.W.RideActive(), ("a double-click (%.2f s) asks once and cancels nothing"):format(gap))
			A.promise(#sent.whispers == (way == "after" and 1 or 0), "one whisper out of a fight, none in one (" .. #sent.whispers .. ")")
			for i = told + 1, #S.toasts do A.promise(not S.toasts[i]:find("Can't request", 1, true), "nothing untrue is said: " .. S.toasts[i]) end
			w:advance(1)
			C.mark(S)
			r:clickOn(r.W.UI.state.screens.finding.cancel)
			w:advance(0.3)
			A.promise(not r.W.RideActive() and #C.sent(S).cancels == 1, "a click on Cancel a second later cancels")
			T.clean(w)
		end
	end

	-- A window drag made in the fight whose end the game never told: the stuck Request asks all the same.
	function C.dragInFight(screen)
		local S = C.scene({ second = C.rival(screen) })
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		C.fightStuck(S)
		w:advance(0.5)
		r.W.UI.state.moving = true
		eq(r:topAt(button), r.env[screen.overlay], "control: the invisible button is stuck over the drawn one")
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), "stuck", { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "one click")
		T.clean(w)
	end

	-- The offer got better before the page was drawn again: the click still books (a page that refuses every change is no cure).
	function C.betterStillBooks(screen, way)
		local S = C.scene({ second = { price = 10000, state = screen.kind == "place" and "busy" or "open" } })
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		if screen.kind == "driver" then
			-- (still dearer than the other driver there: whoever books by price alone asks the wrong one)
			C.undrawn(S, function() S.a.offer.price = 10050 end, function() return r.W.drivers[S.akey].price == 10050 end)
		else -- another driver, a little cheaper, is now first in line
			C.undrawn(S, function() S.b.offer.state = "open" end, function()
				local b = r.W.drivers[S.bkey]
				return b and b.state == "open"
			end)
		end
		ok(C.says(r, screen.words(S), C.SHOWN), "control: the page still shows 1g 1s")
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), way, { to = shownDriver(screen), place = C.PLACE, most = C.SHOWN }, "one click on a price that only got better")
		T.clean(w)
	end

	-- The player changes his mind: from one driver's page (or one place) to another. The click asks for what is drawn now, never for
	-- what the button was laid, armed or used for before.
	function C.switched(screen, way)
		local S = C.scene({ second = { price = 10200, spot = C.ELSEWHERE } })
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		if way == "after" then -- the button is used once for the first offer, and that ride cancelled
			C.mark(S)
			r:clickOn(button)
			w:advance(1)
			eq(#C.sent(S).asks, 1, "control: the first driver is asked")
			r:clickOn(r.W.UI.state.screens.finding.cancel)
			w:advance(1)
			ok(not r.W.RideActive(), "control: and cancelled")
			C.open(S, screen)
		elseif way == "stuck" then C.fightStuck(S) else C.fight(S) end
		w:advance(0.5)
		screen.other(S)
		w:advance(2.5)
		r.W.UI.RefreshNow()
		button = screen.button(S)
		local words = screen.words(S)
		ok(H.visible(button) and C.says(r, words, 10200) and C.sees(r, C.ELSEWHERE), "control: the page shows the second offer")
		if way == "drawn" then ok(r:topAt(button) ~= r.env[screen.overlay], "control: the invisible button is away in the fight")
		else eq(r:topAt(button), r.env[screen.overlay], "control: the invisible button lies on the drawn one") end
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), way, { to = T.BOB, place = C.ELSEWHERE, price = 10200, words = words }, "a click after the switch")
		T.clean(w)
	end

	-- Two drivers, 1g 1s and 1g 2s: the words of the button itself name the most the booking can cost, and nobody dearer is ever asked.
	function C.wordsAreTheLimit(screen)
		local S = C.scene({ second = { price = 10200 } })
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		local words = screen.words(S)
		C.mark(S)
		r:clickOn(button)
		w:advance(0.5)
		eq(#C.sent(S).asks, 1, "control: the cheaper driver is asked first")
		C.declineNow(S, T.ANITA)
		w:advance(0.5)
		local asks = C.sent(S).asks
		eq(#asks, 2, "control: after her no the other one is asked")
		A.promise(asks[2].price == 10200 and C.says(r, words, asks[2].price), "the button's own words name the dearest price it can book: " .. words)
		T.clean(w)
	end

	-- `who` says yes at another price than she was asked at. The ride costs no more than the rider agreed to, and the page says so.
	function C.yesKeepsPrice(S, who, dear, agreed)
		local r = S.r
		eq(r.W.ride and r.W.ride.driver, who, "control: this driver is asked")
		eq(r.W.ride.price, agreed, "control: at the price shown")
		S.w:inject(who, table.concat({ "A", r.W.PROTO, r.W.ride.id, dear, 5 }, "~"), "WHISPER", r)
		S.w:advance(1.5)
		r.W.UI.RefreshNow()
		local ride = r.W.ride
		A.promise(not r.W.RideActive() or ride.price == agreed, "a driver's yes never raises the price (" .. r.W.Money(ride and ride.price or 0) .. ")")
		A.promise(not C.seesPrice(r, dear), "and no page names the raised one")
		return r.W.RideActive()
	end

	-- "Up to 1g 2s": the first driver does not answer, the second raised her price meanwhile. She is not asked at the new price: the
	-- player never saw it. (The booking goes on by itself after 20 s, with no new click.)
	function C.laterDriverKeepsPrice(screen)
		local S = C.scene({ second = { price = 10200 } })
		local w, r = S.w, S.r
		local button = C.open(S, screen)
		ok(C.says(r, screen.words(S), 10200), "control: the button says up to 1g 2s")
		C.mark(S)
		r:clickOn(button)
		w:advance(0.5)
		local sent = C.sent(S)
		eq(#sent.asks, 1, "control: the cheaper driver is asked first")
		eq(sent.asks[1].price, C.SHOWN, "control: at 1g 1s")
		S.b.offer.price = C.HIKED
		w:advance(45)
		eq(r.W.drivers[S.bkey] and r.W.drivers[S.bkey].price, C.HIKED, "control: the raise reached the rider")
		sent = C.sent(S)
		for _, x in ipairs(sent.asks) do
			A.promise(x.price <= 10200, "a later driver of the booking costs no more than the click agreed to (asked " .. x.to .. " at "
				.. r.W.Money(x.price) .. ")")
		end
		T.clean(w)
	end

	---------------------------------------------------------------------------
	-- 2. Cancel always cancels
	---------------------------------------------------------------------------

	C.CANCEL_WAYS = { "after", "stuck", "drawn" }

	-- The player's click on a page's Request, up to the page that waits for the driver's answer.
	function C.request(S, screen)
		local b = C.open(S, screen)
		S.r:clickOn(b)
		S.w:advance(1)
		eq(S.r.W.ride and S.r.W.ride.driverKey, S.akey, "control: the first driver is asked")
		eq(S.r.W.UI.state.screen, "finding", "control: the page that looks for a driver is up")
		return S
	end
	-- two drivers to one place, the cheaper one asked
	function C.booked(screen, rider) return C.request(C.scene({ second = { price = 10200 }, rider = rider }), screen) end

	function C.accepted(S)
		local inc = S.a.W.incoming[1]
		ok(inc, "control: the driver has the request")
		S.a.W.AcceptRequest(inc.id, 5)
		S.w:advance(1)
		eq(S.r.W.ride.state, "accepted", "control: the driver said yes")
		eq(S.r.W.UI.state.screen, "found", "control: the ride's page is up")
	end

	-- a driver's no, handled by the rider's addon this moment: the page is not drawn again yet. The rider leaves her list, as always.
	function C.declineNow(S, name)
		ok(S.drivers[name].W.DeclineRequest(S.r.W.ride.id, "busy", S.r.player.name), "control: she had the request")
		S.w:inject(name, table.concat({ "N", S.r.W.PROTO, S.r.W.ride.id, "busy" }, "~"), "WHISPER", S.r)
	end

	-- the rider joins the driver's group
	function C.joined(S)
		S.w:group({ T.ANITA, T.TESTCHAR })
		S.w:advance(1)
		eq(S.r.W.ride.state, "ingroup", "control: the rider is in the driver's group")
	end

	-- a driver's own word on how the ride goes ("invited", "summoning"), as Drive sends it
	function C.stage(S, stage)
		ok(S.a.W.SendStage(S.r.W.ride.id, stage, S.r.player.name), "control: the driver sends " .. stage)
		S.w:advance(1)
		eq(S.r.W.ride.state, stage, "control: the ride is at " .. stage)
	end

	-- One click on `button`: the live ride and its booking are over, `who` (the driver it is with now) is told, nobody else is asked.
	-- way: "after" (out of a fight, a whisper goes too), "quiet" (out of a fight, the invisible button is away: no whisper is needed),
	-- "stuck" or "drawn" (in a fight)
	function C.cancels(S, button, who, way)
		local w, r = S.w, S.r
		ok(H.visible(button), "control: the Cancel button is drawn")
		local id = r.W.ride and r.W.ride.id
		C.mark(S)
		r:clickOn(button)
		local sent = C.sent(S)
		A.promise(not r.W.RideActive(), "a click on Cancel ends the ride at once")
		A.promise(not r.W.Booking.State().active, "and the booking behind it")
		w:advance(0.3)
		sent = C.sent(S)
		A.promise(#sent.cancels == 1 and sent.cancels[1].to == who and sent.cancels[1].id == id,
			"the driver who is coming now (" .. who .. ") is told, by one message")
		for _, x in ipairs(sent.whispers) do
			A.promise(x.to == nil or r.W.Key(x.to) == r.W.Key(who), "a cancel whisper goes to nobody but the driver who is coming now")
		end
		if way == "stuck" or way == "drawn" then A.promise(#sent.whispers == 0, "in a fight nothing protected is tried") end
		if way == "after" then A.promise(#sent.whispers == 1, "the driver who is coming now is whispered, once (" .. #sent.whispers .. ")") end
		w:advance(1)
		for name in pairs(S.drivers) do
			A.promise(not C.holds(S, name), "no driver's own list still has the rider after a Cancel (" .. name .. ")")
		end
		w:advance(49)
		A.promise(#C.sent(S).asks == 0, "nobody else is asked after a Cancel")
		A.promise(not r.W.RideActive(), "no ride comes back after a Cancel")
		T.clean(w)
	end

	-- One press of the mouse at a point of the screen (a click on a region falls on its middle).
	function C.press(S, x, y)
		S.r:hold(x, y, 0.05)
		S.w:advance(0.1)
	end
	-- A small card floats over the left edge of Cancel. A press on the card cancels nothing; one on Cancel beside it cancels.
	-- way: "quiet" (out of a fight: the invisible button is away, so no whisper), "stuck", "drawn"
	function C.cardOnEdge(S, button, who, way)
		local w, r = S.w, S.r
		local W, b = r.W, H.rect(button)
		if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
		w:advance(0.5)
		local card = W.UI.Float("WuberTestCard", { near = "top", title = "Tip", width = 200, at = function(self)
			return b.l + 40 - self.wide, b.b + b.h / 2 - self.tall / 2
		end })
		ok(card:Open(true), "control: the card opens")
		w:advance(0.6)
		local c, is = H.rect(card), H.rect(button)
		ok(H.visible(card) and c.l + c.w > is.l + 30 and c.l + c.w < is.l + is.w / 3
			and c.b < is.b + is.h / 2 and c.b + c.h > is.b + is.h / 2, "control: it lies over the edge")
		local over = r.env.WuberCancelButton
		if way == "stuck" then eq(r:topAt(button), over, "control: the invisible button is stuck")
		else A.promise(not H.visible(over), "the invisible button is away while a card lies over its button") end
		C.mark(S)
		C.press(S, is.l + 15, is.b + is.h / 2)
		A.promise(r.W.RideActive() and #C.sent(S).cancels == 0, "a press on a card cancels nothing")
		local id = r.W.ride.id
		C.press(S, is.l + is.w / 2, is.b + is.h / 2)
		local sent = C.sent(S)
		A.promise(not r.W.RideActive() and #sent.cancels == 1 and sent.cancels[1].to == who and sent.cancels[1].id == id,
			"a press on Cancel beside the card ends the ride at once")
		A.promise(#sent.whispers == 0, "without a whisper")
		T.clean(w)
	end

	-- (3.0.0) The page that looks for a driver has its Cancel over the big place now, so it does not lie where Request or the ride page's
	-- Cancel lie any more. This puts it where it was: a page whose buttons lie like that again is safe as well, and the proofs stay proofs.
	function C.cancelInBigPlace(S)
		local UI = S.r.W.UI
		local s = UI.state.screens.finding
		s.Lay = function() end
		s.cancel:ClearAllPoints()
		s.cancel:SetAllPoints(s.action)
		s.action:SetAlpha(0)
		UI.SyncSecure()
	end

	-- Cancel is stuck in a fight. The ride is cancelled, the player opens a page again, and Request lies where Cancel was: one click asks.
	function C.requestAfterCancel(screen)
		local S = C.booked(screen)
		local w, r = S.w, S.r
		if screen.id ~= "home" then C.cancelInBigPlace(S) end
		C.fightStuck(S)
		w:advance(0.5)
		r:clickOn(r.W.UI.state.screens.finding.cancel)
		w:advance(1)
		ok(not r.W.RideActive(), "control: the ride is cancelled")
		local button = C.open(S, screen)
		if screen.id ~= "home" then eq(r:topAt(button), r.env.WuberCancelButton, "control: the stuck Cancel lies over Request") end
		local words = screen.words(S)
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		C.oneRequest(S, C.sent(S), "stuck", { to = shownDriver(screen), place = C.PLACE, most = screen.kind == "place" and 10200 or C.SHOWN }, "one click on Request")
		A.promise(C.says(r, words, C.SHOWN) or C.says(r, words, 10200), "at a price its words said: " .. words)
		T.clean(w)
	end

	---------------------------------------------------------------------------
	-- 3. Words that grow never push a button away
	---------------------------------------------------------------------------

	-- a rider who plays in `loc`, the words measured with the game's own fonts (the runner takes the measure back after each test)
	function C.language(loc)
		H.textMetrics = dofile(T.dir .. "/../tools/preview/textlayout.lua")
		return { locale = loc, languageOn = true }
	end
	function C.waitFor(S, what, cond)
		for _ = 1, 120 do
			if cond() then return end
			S.w:advance(0.5)
		end
		error("control: " .. what .. " never reached the rider", 2)
	end

	-- every drawn text and its height
	local function heights(c)
		local out = {}
		for _, f in ipairs(c.widgets) do
			local s = H.state[f]
			if s.otype == "FontString" and s.text and s.text ~= "" and H.visible(f) then out[f] = f:GetStringHeight() end
		end
		return out
	end

	-- The page has its button up; `grow` makes words on it take more room in a fight (a text gets another line, or a new text comes).
	-- The button keeps its place and the first click on it works. `acts(S)`: what the click is for, true once done. `swap`: the words
	-- only change places, none grows.
	function C.holdsStill(S, button, over, way, grow, acts, swap)
		local w, r = S.w, S.r
		if over then eq(r:topAt(button), over, "control: out of a fight the invisible button lies on the drawn one") end
		local was, words = H.rect(button), table.concat(r:visibleTexts(), "\n")
		ok(was, "control: the button has a place on the screen")
		if way == "stuck" then C.fightStuck(S) else C.fight(S) end
		w:advance(0.5)
		local before = heights(r)
		grow(S)
		w:advance(0.5)
		r.W.UI.RefreshNow()
		w:advance(0.3)
		ok(H.visible(button), "control: the button is still drawn")
		ok(table.concat(r:visibleTexts(), "\n") ~= words, "control: the words on the page changed")
		local grew = false
		for f, h in pairs(heights(r)) do if not before[f] or h > before[f] + 5 then grew = true end end
		ok(swap or grew, "control: a text on the page takes another line, or a new one came")
		local is = H.rect(button)
		A.promise(math.abs(was.l - is.l) < 0.6 and math.abs(was.b - is.b) < 0.6 and math.abs(was.w - is.w) < 0.6 and math.abs(was.h - is.h) < 0.6,
			("the button keeps its place when words change in a fight (foot and height: %.0f, %.0f, then %.0f, %.0f)"):format(was.b, was.h, is.b, is.h))
		C.mark(S)
		r:clickOn(button)
		w:advance(0.3)
		A.promise(acts(S), "and the first click on it works")
		T.clean(w)
	end

	---------------------------------------------------------------------------
	-- 4. A page first opened in a fight, and both halves of a request
	---------------------------------------------------------------------------

	-- The window opens for the first time in a fight, so no invisible button was ever laid. The button still asks (without the
	-- whisper, which the game forbids then), Cancel on the next page cancels, and after the fight the first click does both halves.
	function C.openedInFight(screen)
		local S = C.scene({ rider = screen.rider, second = C.rival(screen) })
		local w, r = S.w, S.r
		if screen.simple then r.W.SetAdvanced(false) end
		C.fight(S)
		local b = C.open(S, screen)
		ok(not H.visible(r.env[screen.overlay]), "control: no invisible button is up")
		C.mark(S)
		r:clickOn(b)
		w:advance(1)
		C.oneRequest(S, C.sent(S), "drawn", { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "a click on a page first opened in a fight")
		local cancel = r.W.UI.state.screens[r.W.UI.state.screen].cancel
		ok(cancel and H.visible(cancel), "control: the next page has a Cancel button")
		r:clickOn(cancel)
		w:advance(0.5)
		A.promise(not r.W.RideActive() and #C.sent(S).cancels == 1, "and Cancel on the page that follows cancels")
		w:leaveCombat(r)
		w:advance(3)
		b = C.open(S, screen)
		C.mark(S)
		r:clickOn(b)
		w:advance(0.5)
		C.oneRequest(S, C.sent(S), "after", { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "after the fight one click")
		T.clean(w)
	end

	-- Out of a fight and the invisible button is not there (whatever kept it away): the drawn button never sends a request without its
	-- whisper; it says so, and the next click does both.
	function C.bothOrNeither(screen)
		local S = C.scene({ rider = screen.rider, second = C.rival(screen) })
		local w, r = S.w, S.r
		local b = C.open(S, screen)
		r.W.UI.state.moving = true -- (a window drag whose button-up was lost)
		r.W.UI.SyncSecure()
		ok(not H.visible(r.env[screen.overlay]), "control: the invisible button is away")
		C.mark(S)
		local told = #S.toasts
		r:clickOn(b)
		w:advance(0.3)
		local sent = C.sent(S)
		A.promise(#sent.asks == #sent.whispers, "out of a fight no request goes without its whisper, and no whisper without its request")
		if #sent.asks == 0 then
			A.promise(#S.toasts > told, "a click that asks for nothing says so")
			w:advance(1)
			C.mark(S)
			r:clickOn(b)
			w:advance(0.3)
			sent = C.sent(S)
		end
		C.oneRequest(S, sent, "after", { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "then one click")
		T.clean(w)
	end

	-- Any other button that can't act in a fight: the click says so in words (a toast, or the button's own words: `says`), sends
	-- nothing and breaks nothing.
	function C.saysSoInFight(w, c, button, toasts, says)
		ok(H.visible(button), "control: the button is drawn")
		local told, log, wh, posts = #toasts, #w.addonLog, #w.whispers, #(w.groupPosts or {})
		c:clickOn(button)
		w:advance(0.3)
		A.promise(#toasts > told or (says and C.sees(c, says)), "a button that can't act in a fight says so")
		A.promise(#w.whispers == wh and #(w.groupPosts or {}) == posts and #w.violations == 0, "and does nothing the game forbids")
		return log
	end

	---------------------------------------------------------------------------
	-- 5. A sheet over a button
	---------------------------------------------------------------------------

	-- The lockdown came first, so the invisible button is stuck; then a sheet opens over the page. A click on the sheet there is a
	-- click on the sheet: the engine does nothing. (Whichever lies on top then: lifting the sheet over the stuck button is a cure too.)
	function C.sheetCovers(S, button, over, openSheet)
		local w, r = S.w, S.r
		eq(r:topAt(button), over, "control: the invisible button lies on the drawn one")
		C.fightStuck(S)
		w:advance(0.5)
		openSheet(S)
		w:advance(0.6)
		C.mark(S)
		local before = r.W.ride and r.W.ride.state
		r:clickOn(button)
		w:advance(0.5)
		local sent = C.sent(S)
		A.promise(#sent.asks == 0 and #sent.cancels == 0 and (r.W.ride and r.W.ride.state) == before,
			"a click on a sheet asks for nothing and cancels nothing, whatever button is stuck there")
		T.clean(w)
	end

	---------------------------------------------------------------------------
	-- 6. The first click reaches the button
	---------------------------------------------------------------------------

	-- Everything that ever left the invisible button beside, under or behind the drawn one: seven window sizes, the game's own scale,
	-- an interface addon that moves UIParent, the world map, another window in front, a drag, a stale big button. After each, with no
	-- other click in between, the invisible button lies exactly on the drawn one and on top; `press` then clicks it once.
	function C.firstClickReaches(S, button, over, press)
		local w, r = S.w, S.r
		local W, up = r.W, r.env.UIParent
		local function reached(when, wait)
			w:advance(wait or 0.7)
			ok(H.visible(button), "control: the button is drawn (" .. when .. ")")
			A.promise(H.visible(over), "the invisible button is there (" .. when .. ")")
			local d, o = H.rect(button), H.rect(over)
			A.promise(math.abs(d.l - o.l) < 1.5 and math.abs(d.b - o.b) < 1.5 and math.abs(d.w - o.w) < 1.5 and math.abs(d.h - o.h) < 1.5,
				("the invisible button lies exactly on the drawn one (%s: %.0f,%.0f against %.0f,%.0f)"):format(when, o.l, o.b, d.l, d.b))
			A.promise(r:topAt(button) == over, "and on top of everything there (" .. when .. ")")
		end
		reached("as the page opens")
		for _, size in ipairs({ 0.6, 0.8, 0.9, 1, 1.25, 1.4, 1.6 }) do
			W.db.scale = size
			W.UI.ApplyScale()
			W.Fire("SETTINGS", "scale")
			reached("window size " .. size)
		end
		W.db.scale = 1
		W.UI.ApplyScale()
		up:SetScale(0.64)
		r:fire("UI_SCALE_CHANGED")
		reached("the game's interface scale changed")
		H.state[up].ox, H.state[up].oy = 180, 40
		r:fire("DISPLAY_SIZE_CHANGED")
		reached("another addon moved the interface")
		w:openMap(r)
		reached("the world map opened")
		W.UI.state.win:Raise()
		reached("a click raised the window over the map", 0)
		W.UI.state.win:SetFrameLevel(10000)
		reached("the window is as far up as the game goes")
		r.env.WorldMapFrame:Hide()
		reached("the world map closed")
		W.Fire("DRIVE_BUTTON_STALE", true)
		reached("the window lifted itself over a stuck big button")
		press(S, button)
		T.clean(w)
	end

	return C
end
