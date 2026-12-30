-- The hands and eyes of the riding screen's tests. Not a test file itself.
--   local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
--   S.scene(id)       -> w, c: a rider alone in a game, a made-up ride (rides.lua) on the page, the page at rest
--   S.look(c)         -> what the page says, whatever it looks like (see below), read from UI.Rider.Ride's Mod.Data
--   S.words           -> the words on the buttons, in one place: whoever changes a word of the page changes it here
--   S.watch(c)        -> the list of acts done from now on: "summon", "invite", "cancel", "end", "baller", "tip 20", "leave";
--                        "ask end" (End ride with the fare open: the first click), "trade" (Pay opens the trade), "ask baller" (BALLER MODE off: the first click)
--   S.landed(w, o)    -> d, r: a real ride with a real driver, landed, not paid (tests/oldnew/lib.lua does the clicks)
return function(T)
	local S = {}
	local H, ok, eq = T.H, T.ok, T.eq
	local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
	local Rides = dofile(T.dir .. "/v3_slots_riding/rides.lua")
	S.P, S.Rides = P, Rides

	S.words = { ask = "Summon me", cancelAsk = "Cancel request", cancel = "Cancel ride", finish = "End ride", unpaid = "End without paying %s?", summon = "Accept summon", invite = "Accept invite",
		baller = "BALLER MODE", ballerYes = "Tip %s on top?", none = "No tip", custom = "Custom", share = "Share", free = "Nothing to pay" }

	local function visible(f) return f ~= nil and H.visible(f) end
	S.visible = visible

	-- "3g 17s" -> copper; nil when no sum is in it
	function S.copper(text)
		local n
		for num, unit in tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gmatch("(%d+)([gsc])") do
			n = (n or 0) + tonumber(num) * (unit == "g" and 10000 or unit == "s" and 100 or 1)
		end
		return n
	end

	---------------------------------------------------------------------------
	-- Made-up rides
	---------------------------------------------------------------------------

	-- a rider with the window open on state st (its id or the state itself); o.shut: the window stays shut; o.locale: the game's language
	function S.scene(st, o)
		o = o or {}
		if type(st) == "string" then st = Rides.get(st) end
		local w = T.newWorld()
		if o.locale then w:setLocale(o.locale) end
		local c = T.rider(w, "Pat Rider", { screenW = 1365, screenH = 768, money = 10000000, locale = o.locale, languageOn = o.locale ~= nil or nil,
			prepare = o.locale and function(env) env.GetLocale = function() return o.locale end end or nil })
		w:advance(12)
		c.W.db.coach, c.W.db.sizeAsked = true, true
		c.W.Char().wizard = true
		if not o.shut then c.W.UI.Toggle(true) w:advance(2) end
		S.put(w, c, st, o)
		return w, c
	end

	function S.put(w, c, st, o)
		o = o or {}
		if type(st) == "string" then st = Rides.get(st) end
		Rides.before(w, c, st)
		if not o.shut then c.W.UI.Show(st.page == "finding" and "finding" or "found") end
		w:advance(1)
		Rides.later(w, c, st)
		w:advance(1)
		if st.custom then c:clickOn(c:findText("^" .. c.W.L[Rides.CUSTOM] .. "$")[1]) end
		w:advance(1)
	end

	-- the same ride goes on: the fields of another state are put on it, as a message of the driver would
	function S.goOn(w, c, st)
		if type(st) == "string" then st = Rides.get(st) end
		local r = c.W.ride
		for _, k in ipairs({ "ritual", "summonUp", "summonFailed", "finishing", "position", "eta", "etaAt", "autoAccepted" }) do r[k] = nil end
		for k, v in pairs(st.ride) do r[k] = v end
		c.popups.PARTY_INVITE = st.invite and { which = "PARTY_INVITE" } or nil
		if r.state == "portal" then c.W.SummonerMapOK = function() return true, "Undercity" end end
		if r.state == "arrived" then
			r.arrivedAt, r.summonAccepted = c.env.GetServerTime(), true
			w:placePlayer(c.player, "Undercity")
		end
		c.W.Fire("RIDE")
	end

	---------------------------------------------------------------------------
	-- What the page says. act: what a click on the main button does now ("summon", "invite", "leave") or false; cancel, finish: the ride can
	-- be cancelled, ended; leave: a button to leave the group; total: copper to type now, to: who gets it, tips: the choice of tips is there,
	-- baller: "on", "off" or false; trade: the page speaks of the open trade; note: a warning; share: the arrival can be shared; taps: "1/2";
	-- row: what stands beside the driver, "50s | Pay when you land"
	---------------------------------------------------------------------------

	local function page(c, Mod)
		local d = Mod.Data()
		local main, pay = d.main or {}, d.pay
		local out = { page = d.step == "finding" and "finding" or pay and "pay" or "riding", act = not main.off and main.act or false, cancel = d.cancel ~= nil, finish = d.finish ~= nil,
			label = main.label, note = d.note ~= nil, share = d.share ~= nil, taps = d.taps and d.taps.done .. "/" .. d.taps.need or nil }
		out.leave = out.act == "leave" or d.leave ~= nil
		out.row = d.driver and (d.driver.price or "") .. " | " .. (d.driver.note or "") or nil
		if pay then
			out.total, out.to, out.tips = pay.total, pay.line and pay.line:match("Pay .+$") or d.driver.name, #(pay.tips or {}) > 0
			out.baller = pay.baller and (pay.baller.on and "on" or "off") or false
			out.trade, out.typed = pay.typed ~= nil, pay.typed
		end
		return out
	end

	function S.look(c) return page(c, c.W.Mod("UI.Rider.Ride")) end

	-- the words under the trade window -> the text, copper to type, over (the red line's text); nil when nothing of Wuber's is there
	function S.strip(c)
		local f = Rides.strip(c)
		if not (f and visible(f.words)) then return nil end
		local text = f.label:GetText()
		local g, s = text:match("(%d+) in gold"), text:match("(%d+) in silver")
		return { text = text, copper = (g or s) and (tonumber(g or 0) * 10000 + tonumber(s or 0) * 100) or 0,
			over = f.overpay and visible(f.overpay) and f.overpay.text:GetText() or nil }
	end
	-- the red words in its place, under a trade that is not the driver's
	function S.wrong(c)
		local f = Rides.strip(c)
		return f and f.wrong and visible(f.wrong) and f.wrong.text:GetText() or nil
	end

	---------------------------------------------------------------------------
	-- Clicks
	---------------------------------------------------------------------------

	-- what is done from now on, by name, however it is reached
	function S.watch(c)
		local did, W, UI = {}, c.W, c.W.UI
		local function on(t, name, say)
			local real = t[name]
			ok(type(real) == "function", "control: " .. name .. " is there")
			t[name] = function(...)
				did[#did + 1] = type(say) == "function" and say(...) or say
				return real(...)
			end
		end
		on(W, "EndRide", "end")
		on(W, "CancelRide", "cancel")
		on(W, "ToggleBaller", "baller")
		on(W, "AcceptSummon", "summon")
		on(W, "AcceptInvite", "invite")
		local acts = W.Mod("UI.Rider.Ride").Acts
		on(acts, "askEnd", "ask end")
		on(acts, "openTrade", "trade")
		on(acts, "askBaller", "ask baller")
		on(UI, "SetTipPct", function(p) return "tip " .. tostring(p) end)
		return did
	end

	-- the middle of the button with these words
	function S.spot(c, english)
		local fs = P.sees(c, english) or error(('"%s" is not on the page (%s)'):format(english, T.list(c:visibleTexts())), 2)
		local r = H.rect(fs)
		return r.l + r.w / 2, r.b + r.h / 2
	end

	---------------------------------------------------------------------------
	-- Real rides
	---------------------------------------------------------------------------

	-- a driver with two clickers and a rider of theirs, landed, no trade open. o: driver (P.driver's), rider (P.rider's), tip, before(d, r)
	S.FARE = 10000 -- one gold: version 3's lowest fare
	function S.landed(w, o)
		o = o or {}
		local d, r = P.driver(w, nil, o.driver or { price = S.FARE }), P.rider(w, nil, o.rider)
		T.settle(w)
		d.W.Drive.SetOpt("autoTrade", false) -- (the trade is opened by the test, when it says so)
		r.W.db.tipPct = o.tip or 0
		Rides.tradeWindow(r)
		if o.before then o.before(d, r) end
		P.open(w, d)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		if o.asked then o.asked(d, r) end
		P.finish(w, d, r)
		if r.player.trade then w:tradeCancel(r) w:advance(1) end
		if not o.shut then P.window(w, r) end
		return d, r
	end

	-- the rider's window after a /reload
	function S.reload(w, r)
		r = w:reload(r)
		Rides.tradeWindow(r)
		w:advance(10)
		return r
	end

	-- gold through the trade that is open or opens now: typed by the rider, accepted by both. who: the other side
	function S.give(w, who, r, copper)
		if not r.player.trade then ok(w:openTrade(who, r), "the trade opens") end
		w:advance(1)
		w:typeTradeMoney(r.player, math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100)
		w:advance(0.5)
		w:tradeAccept(r)
		w:advance(0.3)
		w:tradeAccept(who)
		w:advance(2)
	end

	-- BALLER MODE on: the first click asks, the second one takes it
	function S.baller(w, c)
		P.clickWords(c, S.words.baller)
		w:advance(0.8)
		P.clickWords(c, S.words.ballerYes)
	end

	-- "End ride" with the fare open: the first click asks, the second one ends it
	function S.finish(w, c)
		P.clickWords(c, S.words.finish)
		w:advance(0.8)
		P.clickWords(c, S.words.unpaid)
	end

	-- the sums on the rider's side: the purse, what the ride counts, whether it is over and paid
	function S.books(r)
		local x = r.W.ride or {}
		return { purse = r.player.money, counted = x.paidSoFar or 0, paid = x.paid, state = x.state, unpaid = x.unpaid }
	end

	return S
end
