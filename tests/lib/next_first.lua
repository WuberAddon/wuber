-- tests/lib/next_first.lua: one Warlock window casts for a line of riders, pressed as a person presses, and every press is written down.
--
-- local N = dofile(T.dir .. "/lib/next_first.lua")(T)
-- local r = N.play({ pay = "opened" })
--   r.log      every press: { t, said (the words on the button), sub, did ("cast Eve", "trade", "thanks Dan", "nothing"...), ready }
--              ready: somebody could be summoned by this Warlock as the press came (by the world, not by Wuber's word)
--   r.casts    { who, at, over } as the world has them; r.gaps: seconds from the end of a cast to the start of the next one
--   r.wasted   presses that did not summon although somebody was ready (not counted: the first HOLD seconds after the own portal, when
--              the button lets another Warlock's word come in, DR.TurnHold); r.paid[name] copper; r.owes what this window has them owing
--
-- The game is the fake one with the measured 5 second cast. How long people take to click, answer, type and pay is MADE UP:
-- compare runs with each other. Clicks on a portal send no spell event (recorded in the game): the Soul Shard proves the summon.
return function(T)
	local H, ok = T.H, T.ok
	local Old = dofile(T.dir .. "/lib/old_ways.lua")
	local N = {}
	N.ME, N.TWO, N.THREE = "Ana Smith", "Bea Jones", "Cal Stone"
	N.RIDERS = { "Dan Miller", "Eve Moss", "Fay Reed", "Gus Hall", "Hal Finch" }
	local SPOT, FAR, FARE, CAST = "Undercity", "Orgrimmar", 10000, 5
	N.SPOT, N.FAR, N.FARE, N.HOLD = SPOT, FAR, FARE, 0.8

	local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
	N.key = key
	local function first(name) return name:match("^%S+") end
	local function copy(t) local out = {} for k, v in pairs(t) do out[k] = v end return out end

	-- o.captain: "me" (this window's own crew), "two" (this window follows Bea, who leads), "off" (the same, and Bea has a Wuber older than
	--   3.0.0 with the next rider switched off), "unheard" (the same, and Bea's Wuber never says it: an older one, or a lost message)
	-- o.set: { option = value } on the captain's window; o.mine: the same on this window; o.saved: { option = value } as an older Wuber
	--   saved it on the captain's window
	-- o.crew "bots": the two others are Mages without Wuber (else Warlock windows of the same player)
	-- o.invite: riders ask by whisper and are invited (else they are in the group and on the list from the start)
	function N.setup(o)
		o = o or {}
		local w = H.NewWorld({ throttleBurst = 1000, throttleRate = 1000 })
		w.helperEvents = false
		local lead = (o.captain or "me") == "me" and N.ME or N.TWO
		local others = o.crew == "bots" and "helper" or "lock"
		local function saved(me)
			local crew = {}
			for _, n in ipairs({ N.ME, N.TWO, N.THREE }) do
				if n ~= me then crew[#crew + 1] = { name = n, role = n == N.ME and "lock" or others, app = others == "lock" or nil } end
			end
			return { Wuber = { drive = me == lead and o.saved and { opts = copy(o.saved) } or nil, chars = { [key(me)] = { crew = crew, captain = me == lead and "" or lead, wizard = true, price = FARE,
				caster = me == lead and (o.caster or N.ME) or nil } } } }
		end
		local s = { w = w, o = o, crew = {} }
		for _, n in ipairs({ N.ME, N.TWO, N.THREE }) do
			if n == N.ME or others == "lock" then
				s.crew[n] = w:addClient(n, { spot = SPOT, class = "WARLOCK", shards = 20, saved = saved(n) })
			else
				w:addBot(n, { spot = SPOT, class = "MAGE" })
			end
		end
		s.me = s.crew[N.ME]
		s.lead = s.crew[lead]
		s.DR = s.me.W.Drive
		for i = 1, o.riders or 5 do
			w:addBot(N.RIDERS[i], { spot = FAR, class = "ROGUE", money = 500000, acceptsInvites = true, acceptsSummon = false })
		end
		local names = { lead }
		for _, n in ipairs({ N.ME, N.TWO, N.THREE }) do if n ~= lead then names[#names + 1] = n end end
		if not o.invite then for i = 1, o.riders or 5 do names[#names + 1] = N.RIDERS[i] end end
		w:group(names)
		if #names > 5 then w:player(lead).group.raid = true w:rosterChanged(w:player(lead).group) end
		w:advance(1)
		if o.captain == "unheard" then
			s.lead.W.Drive.TakeNextWire = function() return "" end -- stub: a captain whose Wuber does not say it
		end
		local L = s.lead.W.Drive
		L.SetPrice(FARE)
		for k, v in pairs(o.set or {}) do L.SetOpt(k, v) end
		for k, v in pairs(o.mine or {}) do s.DR.SetOpt(k, v) end
		if o.captain == "off" then Old.switch(s.lead, false) end
		L.SetOpen(true)
		w:advance(6)
		for i = 1, o.riders or 5 do
			if o.invite then w:botWhisper(N.RIDERS[i], s.lead, "summon to " .. SPOT .. " pls") else L.Do("ADD", N.RIDERS[i]) end
			w:advance(0.5)
		end
		w:advance(3)
		-- the real cast takes five seconds (the fake game's half second is for tests that do not look at time)
		local after = w.after
		function w:after(delay, fn, client, where)
			if where == "ritual" then delay = CAST end
			return after(self, delay, fn, client, where)
		end
		return s
	end

	function N.row(s, name) return s.DR.customers[key(name)] end

	-- Could this Warlock's next cast be on this rider, as the world stands?
	local function ready(s, name)
		local w, p, me = s.w, s.w:player(name), s.me.player
		if not p or not p.group or p.group ~= me.group or p.online == false or p.zone == me.zone or p.pendingSummon then return false end
		for _, r in pairs(w.rituals or {}) do if r.target == p then return false end end
		return not s.summoned[name]
	end
	function N.anyReady(s)
		for i = 1, s.o.riders or 5 do if ready(s, N.RIDERS[i]) then return N.RIDERS[i] end end
	end

	-- What a press did, told by the plan that was on the button as it went off
	local function did(s, plan, casts, trade)
		if s.w.casts > casts then return "cast " .. first(s.w.rituals[N.ME].target.name) end
		if plan.type == "click" then return trade and "trade" or "nothing" end
		local out = {}
		for _, m in ipairs(plan.marks or {}) do out[#out + 1] = m.kind .. " " .. first(m.c.name) end
		if plan.box then out[#out + 1] = "box " .. plan.box.kind .. " " .. first(plan.box.c.name) end
		return out[1] and table.concat(out, ", ") or "nothing"
	end

	function N.press(s)
		local b, w = s.me.env.WuberDriveButton, s.w
		local e = { t = w.time - (s.t0 or w.time), said = s.DR.Plan().title, sub = s.DR.Plan().sub, ready = N.anyReady(s), own = w.rituals and w.rituals[N.ME] and true or false }
		local plan
		local clicked = b:GetScript("PostClick")
		b:SetScript("PostClick", function(self, ...) plan = self.plan return clicked(self, ...) end)
		local casts, had = w.casts, s.me.player.trade ~= nil
		s.me:clickOn(b)
		b:SetScript("PostClick", clicked)
		e.did = did(s, plan or {}, casts, had)
		s.log[#s.log + 1] = e
		return e
	end

	-- o.every: seconds between presses (1.5); o.pay: "opened" (they wait for the trade Wuber opens), "self" (they open one at once),
	--   "never"; o.slow[name]: seconds until they accept the summon (3), false: never; o.type: seconds to type the gold (3); o.sure: seconds from then until they accept (1);
	--   o.click: seconds the two others need to be at the portal (1);
	--   o.leave: seconds after paying until they leave the group (nil: they stay); o.limit: seconds (240); o.boxes: Enter sends what is in the box
	function N.play(o)
		local s = N.setup(o)
		local w, me = s.w, s.me.player
		s.log, s.casts, s.summoned, s.t0 = {}, {}, {}, w.time
		local nextPress, riders = w.time + 0.5, {}
		local n = o.riders or 5
		for i = 1, n do riders[i] = { name = N.RIDERS[i], p = w:player(N.RIDERS[i]) } end
		local seen
		local function ritual()
			local r = w.rituals and w.rituals[N.ME]
			if r and r ~= seen then
				seen = r
				s.casts[#s.casts + 1] = { who = r.target.name, at = w.time - s.t0 }
				if s.summoned[r.target.name] then s.twice = r.target.name end
				s.summoned[r.target.name] = true
			elseif not r and seen then
				s.casts[#s.casts].over = s.casts[#s.casts].over or w.time - s.t0
			end
			return r
		end
		local function rider(r)
			local p = r.p
			if p.pendingSummon and p.zone ~= SPOT and not r.said then
				r.said = true
				local wait = (o.slow or {})[r.name]
				if wait ~= false then w:after(wait or 3, function() w:answerSummon(r.name, true) end) end
			end
			if p.zone ~= SPOT then return end
			r.here = r.here or w.time
			if r.paid or o.pay == "never" or (o.never or {})[r.name] then return end
			if p.money < 500000 then
				r.paid = w.time
				if o.leave then w:after(o.leave, function() if p.group then w:leave(r.name, "left") end end) end
				return
			end
			if not p.trade then
				r.typeAt, r.sure = nil, nil
				if o.pay == "self" and w.time - r.here >= 1 then w:openTrade(p, me) end
				return
			end
			r.typeAt = r.typeAt or w.time + (o.type or 3)
			if w.time >= r.typeAt and not r.sure then
				r.sure = w.time + (o.sure or 1)
				w:tradeMoney(p, FARE)
			elseif r.sure and w.time >= r.sure then
				r.sure = math.huge
				w:tradeAccept(p)
			end
		end
		local clicked = {}
		while w.time - s.t0 < (o.limit or 240) do
			w:advance(0.1)
			for _, r in ipairs(riders) do rider(r) end
			if s.lead.popups.CONVERT_TO_RAID then w:answerConvert(s.lead, true) end
			local r = ritual()
			-- the two others click a portal: the first two seconds after it opens, the second a second later
			if r and r.stage == "channel" then
				for i, name in ipairs({ N.TWO, N.THREE }) do
					if clicked[r] ~= true and w.rituals[N.ME] == r and not r.clicks[name] and w.time - r.t1 >= (o.click or 1) + i then
						w:clickPortal(name)
						if not w.rituals[N.ME] then s.me:fire("BAG_UPDATE_DELAYED") end
					end
				end
			end
			ritual()
			if w.time >= nextPress then
				nextPress = w.time + (o.every or 1.5)
				N.press(s)
				ritual()
				if o.each then o.each(s) end
			end
			local over = #s.casts >= n and not (w.rituals and w.rituals[N.ME])
			for _, x in ipairs(riders) do over = over and (x.paid and w.time - x.paid > 8 or o.pay == "never" and x.here and w.time - x.here > 5) end
			if over then break end
		end
		s.time = w.time - s.t0
		s.gaps, s.lost = {}, 0
		for i = 2, #s.casts do
			s.gaps[i - 1] = s.casts[i].at - (s.casts[i - 1].over or s.casts[i].at)
			s.lost = s.lost + s.gaps[i - 1]
		end
		s.wasted = 0
		for _, e in ipairs(s.log) do
			local over = -1
			for _, x in ipairs(s.casts) do if x.over and x.over <= e.t then over = x.over end end
			if e.ready and not e.own and not e.did:find("^cast") and e.t - over > N.HOLD then s.wasted = s.wasted + 1 end
		end
		s.paid, s.owes = {}, {}
		for _, x in ipairs(riders) do
			local c = N.row(s, x.name)
			s.paid[x.name] = 500000 - x.p.money
			s.owes[x.name] = c and s.DR.Due(c) or 0
		end
		return s
	end

	-- The presses in words, for a person: only those that say or do something else than the one before
	function N.tell(s, all)
		local out, last = {}, nil
		for _, e in ipairs(s.log) do
			local line = e.said .. " | " .. tostring(e.sub) .. " | " .. e.did
			if all or line ~= last then
				out[#out + 1] = ("%6.1f  %-34s %-26s %s%s"):format(e.t, e.said, e.did, e.ready and not e.own and ("[" .. first(e.ready) .. " is ready] ") or "", tostring(e.sub))
			end
			last = line
		end
		return table.concat(out, "\n")
	end
	function N.sum(s)
		local g = {}
		for i, x in ipairs(s.gaps) do g[i] = ("%.1f"):format(x) end
		local paid = 0
		for _, x in pairs(s.paid) do paid = paid + x end
		return ("casts %d, last cast starts at %.1f s, gaps %s = %.1f s, %d presses, %d wasted with somebody ready, paid %dg"):format(#s.casts,
			s.casts[#s.casts] and s.casts[#s.casts].at or -1, table.concat(g, " + "), s.lost, #s.log, s.wasted, paid / 10000)
	end
	N.ok = ok
	return N
end
