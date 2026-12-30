-- tests/lib/crew_shift.lua: a made-up shift of a whole crew in the fake game, with real addon copies talking to each other.
--
-- local Shift = dofile(dir .. "/lib/crew_shift.lua")(H)        (H = tests/harness.lua's table)
-- local r = Shift.run({ seed = 1, game = "both" })             one shift; r.problems is a list of broken promises (empty: all kept)
--
-- One or two Warlocks and the clickers are full Wuber windows. The riders are players without Wuber: they whisper, take the
-- invite, answer the summon box, pay in the trade window and leave. The Warlocks only ever press the big button (a real click on
-- the topmost frame), and the clickers only click a portal when their own button says so.
--
-- What nobody has measured: what the game does when a second portal is wanted. So the GAME is a setting (Shift.GAMES), and the same
-- shift is played in each of them:
--   both     two portals may be up at once, from two Warlocks
--   refused  the game refuses the second cast while a portal of the group is up
--   ends     the second cast goes through and ends the first portal
-- and, for one Warlock, when they may cast again after both clickers have clicked:
--   soon = true    at once: the channel ends with the second click, the summon box follows
--   soon = false   when the channel ends, a few seconds after the second click; a cast before that loses the summon
-- Seconds: the cast (4.4 s) and the order of the events at the end of a channel are from recordings of the real game; how fast
-- people click (never in the portal's first second), answer, pay and leave is MADE UP. Compare runs with each other, never with a clock.
-- Deterministic: the seed decides everything (a generator of its own also stands in for math.random while a shift runs, so the
-- C library of the machine does not matter).
return function(H)
local Shift = {}

Shift.GAMES = { "both", "refused", "ends" }
local CAST, FINISH, BOX = 4.4, 2.5, 120
local SPOT, FAR = "Undercity", "Orgrimmar"
local LOCKS = { "Ana Smith", "Bea Jones" }
local CLICKERS = { "Cal Brown", "Dot Green", "Eli White", "Flo Black" }
local RIDERS = { "Gus Rider", "Hal Rider", "Ivy Rider", "Jan Rider", "Kit Rider", "Lee Rider", "Max Rider", "Ned Rider", "Oda Rider",
	"Pia Rider", "Quin Rider", "Ray Rider", "Sue Rider", "Tom Rider", "Uma Rider", "Vic Rider", "Wes Rider", "Xan Rider", "Yan Rider", "Zoe Rider" }
local PRICE = 10000
Shift.LOCKS, Shift.CLICKERS, Shift.RIDERS = LOCKS, CLICKERS, RIDERS

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function generator(seed)
	local x = (seed * 7919 + 12345) % 2147483646 + 1
	return function(a, b)
		x = (x * 16807) % 2147483647
		local r = (x - 1) / 2147483646
		if r >= 1 then r = 0.999999 end
		if not a then return r end
		if not b then a, b = 1, a end
		return a + math.floor(r * (b - a + 1))
	end
end

---------------------------------------------------------------------------
-- The game's rules for portals, on this world only
---------------------------------------------------------------------------

local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

local function rules(w, s)
	w.rituals = {}
	local function fire(p, event, ...)
		if p.client and p.client.alive then p.client:fire(event, "player", ...) end
		local a = { ... }
		w:after(0.1, function() w:unitEvent(p, event, unpack(a)) end) -- the others' windows a moment later
	end
	local function stop(r) fire(r.caster, "UNIT_SPELLCAST_CHANNEL_STOP", r.guid, 698, "") end
	local function letGo(r)
		if s.heard then
			for name in pairs(r.clicks) do
				local p = w:player(name)
				fire(p, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-" .. name, 698, "")
			end
		end
	end
	-- the portal goes without a summon
	local function lose(r)
		if w.rituals[r.caster.name] ~= r then return end
		w.rituals[r.caster.name] = nil
		r.lost = true
		if r.stage == "channel" then stop(r) else fire(r.caster, "UNIT_SPELLCAST_INTERRUPTED", r.guid, 698, "") end
		letGo(r)
	end
	s.lose = lose
	local function box(r)
		local t = r.target
		if t.group ~= r.caster.group or not t.online or t.zone == SPOT then return end
		local pending = { by = r.caster, at = w.time, mapID = r.caster.mapID, x = r.caster.x, y = r.caster.y, zone = r.caster.zone, sub = r.caster.subZone }
		t.pendingSummon, t.summonAnswer = pending, nil
		s.boxes[t.name] = (s.boxes[t.name] or 0) + 1
		s.lastBox[t.name] = w.time
		w:after(BOX, function() if t.pendingSummon == pending then t.pendingSummon = nil end end)
		s.onBox(t)
	end
	local function complete(r)
		if w.rituals[r.caster.name] ~= r then return end
		local p = r.caster
		p.shards = p.shards - 1
		r.done = true
		local early = s.rnd(8) == 1 -- (recorded: 2 summons of 15 had the shard gone 0.4 s before the channel ended)
		local function bag() if p.client and p.client.alive then p.client:fire("BAG_UPDATE_DELAYED") end end
		local function over()
			if w.rituals[p.name] ~= r then return end
			w.rituals[p.name] = nil
			stop(r)
			letGo(r)
			if not early then bag() end
			s.summoned(r)
			if s.soon then w:after(FINISH, function() box(r) end) else box(r) end
		end
		if early then bag() w:after(0.4, over) else over() end
	end

	-- (a kick goes to the server first: the party's numbers do not change in the middle of a macro)
	local uninvite = w.uninvite
	function w:uninvite(...)
		local a = { ... }
		self:after(0.1, function() uninvite(self, unpack(a)) end)
	end

	function w:castBy(p, spell, client)
		local t = p.target
		local guid = "Cast-" .. (self.casts + 1)
		local mine = self.rituals[p.name]
		if mine and mine.stage == "cast" then
			fire(p, "UNIT_SPELLCAST_FAILED", guid, 698)
			return
		end
		if spell ~= self.ritualName or not t or t == p or not p.group or t.group ~= p.group or not t.online or p.shards < 1 or t.zone == p.zone then
			self.failedCasts = (self.failedCasts or 0) + 1
			s.noted("cast with no effect", (t and t.name or "nobody"))
			fire(p, "UNIT_SPELLCAST_FAILED", guid, 698)
			return
		end
		if mine then
			-- a Warlock who casts lets go of their own channel: the portal is gone
			if t.group ~= mine.target.group and mine.target.group ~= p.group then
				s.noted("a portal for somebody who left is cast over")
				lose(mine)
			elseif mine.double then
				s.noted("the one portal too many is cast over")
				lose(mine)
			elseif self.time - mine.t0 > 300 then
				s.noted("a portal nobody finished in five minutes is cast again")
				lose(mine)
			else
				s.problem("own button ended a portal", p.name .. " cast on " .. t.name .. " while " .. mine.target.name .. "'s portal " .. (count(mine.clicks) >= 2 and "was finishing" or "waited for a click"))
				lose(mine)
			end
		end
		for _, r in pairs(self.rituals) do if r.clicks[p.name] then r.clicks[p.name] = nil end end
		local other
		for _, r in pairs(self.rituals) do if r.caster ~= p and r.caster.group == p.group then other = r end end
		s.onCast(p, t, other)
		if other and s.game == "refused" then
			s.refusedCasts = s.refusedCasts + 1
			fire(p, "UNIT_SPELLCAST_FAILED", guid, 698)
			return
		end
		self.casts = self.casts + 1
		local r = { caster = p, target = t, guid = guid, clicks = {}, stage = "cast", t0 = self.time, n = self.casts }
		self.rituals[p.name] = r
		if s.double then -- (the second by name gives way: their portal is nobody's)
			(p.name > s.double.caster.name and r or s.double).double = true
			s.double = nil
		end
		self.ritual = r
		if client and client.alive then client:fire("UNIT_SPELLCAST_SENT", "player", nil, guid, 698) end
		fire(p, "UNIT_SPELLCAST_START", guid, 698)
		self:after(CAST, function()
			if self.rituals[p.name] ~= r then return end
			r.stage, r.t1 = "channel", self.time
			fire(p, "UNIT_SPELLCAST_CHANNEL_START", guid, 698)
			fire(p, "UNIT_SPELLCAST_SUCCEEDED", guid, 698)
			if s.game == "ends" then
				for _, x in pairs(self.rituals) do
					if x ~= r and x.caster.group == p.group and x.stage == "channel" then
						s.endedPortals = s.endedPortals + 1
						lose(x)
					end
				end
			end
		end)
	end

	-- who: a player; they can hold one portal, so a click on another one lets go of the first
	function s.click(p, casterName)
		local r = w.rituals[casterName]
		if not r or r.stage ~= "channel" or w.time - r.t1 < 1 or r.clicks[p.name] or count(r.clicks) >= 2 or p.group ~= r.caster.group then return false end
		for _, x in pairs(w.rituals) do
			if x ~= r and x.clicks[p.name] and count(x.clicks) < 2 then
				x.clicks[p.name] = nil
				s.problem("a clicker was sent away from a portal", p.name .. " let go of " .. x.target.name .. "'s portal")
			end
		end
		r.clicks[p.name] = true
		if s.heard then fire(p, "UNIT_SPELLCAST_CHANNEL_START", "Help-" .. p.name, 698) end
		if count(r.clicks) == 2 then
			r.full = w.time
			if s.soon then complete(r) else w:after(FINISH, function() complete(r) end) end
		end
		return true
	end
end

---------------------------------------------------------------------------
-- The shift
---------------------------------------------------------------------------

-- o: seed, game ("both", "refused", "ends"), soon, locks (1 or 2), clickers (2 to 4), riders (6), next (false: the driver has an older Wuber without the next rider), faults (late and
-- lost crew messages, people who leave...), heard (a click on a portal shows as a spell event; the recordings say it does not),
-- caster ("-": whoever clicks; nil: the main caster is the captain), limit (seconds, 1500), steady (a fixed time: no early end),
-- dry / reload / press: one named trouble at a fixed place in the shift, whatever the seed
function Shift.run(o)
	local rnd = generator(o.seed or 1)
	local s = { rnd = rnd, game = o.game or "both", soon = o.soon == true, heard = o.heard == true, boxes = {}, lastBox = {},
		refusedCasts = 0, endedPortals = 0, problems = {}, notes = {}, summons = {}, served = {}, o = o }
	local nLocks, nClick, nRide = o.locks or 2, o.clickers or 2, o.riders or 6
	local faults = o.faults ~= false
	local realRandom = math.random
	local addonRandom = generator((o.seed or 1) + 5000)
	math.random = addonRandom
	local w
	local okRun, err = pcall(function()
		w = H.NewWorld({ seed = o.seed, throttleBurst = 1000, throttleRate = 1000 })
		s.w = w
		local t0
		local said = {}
		function s.problem(what, detail)
			local id = what .. "|" .. tostring(detail)
			if said[id] then return end
			said[id] = true
			s.problems[#s.problems + 1] = { what = what, at = t0 and (w.time - t0) or 0, detail = detail }
		end
		function s.noted(what) s.notes[what] = (s.notes[what] or 0) + 1 end
		rules(w, s)

		-- the crew
		local names, riderNames = {}, {}
		for i = 1, nLocks do names[#names + 1] = LOCKS[i] end
		for i = 1, nClick do names[#names + 1] = CLICKERS[i] end
		local function saved(me)
			local crew = {}
			for i, n in ipairs(names) do
				if n ~= me then crew[#crew + 1] = { name = n, role = i <= nLocks and "lock" or "helper", app = true } end
			end
			return { Wuber = { chars = { [key(me)] = { crew = crew, captain = me == LOCKS[1] and "" or LOCKS[1], wizard = true, price = PRICE,
				caster = me == LOCKS[1] and o.caster or nil } } } }
		end
		local humans = {}
		s.facts = function(i) return humans[i].c.W.Drive.PortalFacts(), humans[i].c end -- (the window of human i: a /reload makes a new one)
		for i, n in ipairs(names) do
			local lock = i <= nLocks
			local c = w:addClient(n, { spot = SPOT, class = lock and "WARLOCK" or "MAGE", shards = lock and 40 or 0, saved = saved(n) })
			humans[i] = { name = n, c = c, p = c.player, lock = lock, at = 0 }
		end
		w:group(names)
		w:advance(1)
		local ana = humans[1]
		ana.c.W.Drive.SetPrice(PRICE)
		-- stub: a driver with a Wuber older than 3.0.0 who has it off (a newer one always goes on)
		if o.next ~= true then ana.c.W.Drive.TakesNext = function() return false end end
		ana.c.W.Drive.SetOpt("maxGroup", 10)
		ana.c.W.Drive.SetOpen(true)
		w:advance(6)

		-- late and lost crew messages (the crew's own prefix only). A message on time takes 0.1 s.
		local chaos = false
		local send, inOrder = w.sendAddon, {}
		function w:sendAddon(client, prefix, text, chatType, target)
			local was = self.latency
			if chaos and prefix == "WUBERT" and (chatType == "PARTY" or chatType == "RAID") then
				local x = rnd(100)
				if x <= 4 then
					s.noted("crew message lost")
					local after = rawget(self, "after")
					self.after = function() end -- sent, and never delivered
					local r = send(self, client, prefix, text, chatType, target)
					self.after = after
					return r
				elseif x <= 24 then self.latency = 0.1 + rnd(20) / 10 s.noted("crew message late") end
			end
			-- (one sender's messages arrive in the order they were sent: a late one holds up those behind it)
			if prefix == "WUBERT" then
				local at = math.max(self.time + (self.latency or 0.1), inOrder[client] or 0)
				inOrder[client], self.latency = at, at - self.time
			end
			local r = send(self, client, prefix, text, chatType, target)
			self.latency = was
			return r
		end

		-- the riders, and what happens to each
		local riders = {}
		local step = o.every or 8
		for i = 1, nRide do
			local n = RIDERS[i]
			riderNames[i] = n
			local p = w:addBot(n, { spot = FAR, class = "ROGUE", money = 500000, acceptsSummon = false })
			local r = { name = n, p = p, ask = (i - 1) * step + rnd(4), box = {}, at = 0, st = "new" }
			if faults then
				local x = rnd(100)
				if x <= 12 then r.box[1] = "decline"
				elseif x <= 20 then r.box[1] = "expire"
				elseif x <= 28 then r.leaves = r.ask + 10 + rnd(40)
				elseif x <= 36 then r.off = r.ask + 8 + rnd(40) r.back = r.off + 20 + rnd(30) end
			end
			riders[i] = r
		end
		s.riders = riders
		local byName = {}
		for _, r in ipairs(riders) do byName[r.name] = r end

		function s.onBox(p)
			local r = byName[p.name]
			local how = table.remove(r.box, 1) or "accept"
			r.answer = how ~= "expire" and { how = how, at = w.time + 2 + rnd(5) } or nil
			r.st = "box"
		end
		function s.summoned(x) s.summons[#s.summons + 1] = { by = x.caster.name, who = x.target.name, at = w.time - t0 } end
		function s.onCast(p, t, other)
			local r = byName[t.name]
			if not r then return s.problem("cast on somebody who is no rider", t.name) end
			if t.pendingSummon then s.problem("summoned twice", t.name .. ": " .. p.name .. " casts while the summon box is up") end
			if r.boxSoon and r.boxSoon > w.time then s.problem("summoned twice", t.name .. ": " .. p.name .. " casts while the summon is on its way") end
			for _, x in pairs(w.rituals) do
				if x.target == t and x.caster ~= p then
					-- (both pressed in the same tenth of a second: no message can be quicker. One of the two must give way at once)
					local same = w.time - x.t0 <= 0.11
					if same then s.noted("both Warlocks press on one rider in the same moment") s.ties = (s.ties or 0) + 1 s.double = x end
					if not same and not x.double then s.problem("summoned twice", t.name .. ": " .. p.name .. " casts beside " .. x.caster.name) end
				end
			end
			if other then s.overlaps = (s.overlaps or 0) + 1 end
		end
		local box0 = s.summoned
		function s.summoned(x) box0(x) if s.soon then byName[x.target.name].boxSoon = w.time + FINISH + 0.1 end end

		if faults and nLocks == 2 and (o.dry or rnd(4) == 1) then humans[2].p.shards = 1 + rnd(2) s.noted("a Warlock runs out of shards") end
		if o.dry and nLocks == 1 then ana.p.shards = 3 ana.refill = true end
		local reloadAt = faults and (o.reload or rnd(3) == 1) and (40 + rnd(60)) or nil
		local reloadWho = rnd(#humans)
		local together = o.press or (faults and nLocks == 2 and rnd(3) == 1) -- both Warlocks look at and press their button in the same instant

		local function plan(h) return h.c.W.Drive.Plan() end
		local function portalNamed(text)
			local who = tostring(text):match("%((.-) is casting%)")
			for i = 1, nLocks do
				if who and (who == LOCKS[i] or who == LOCKS[i]:match("^%S+")) then return LOCKS[i] end
			end
			return nil
		end
		local function holds(p) for _, r in pairs(w.rituals) do if r.clicks[p.name] then return r end end end

		-- one look of a crew member at their own button
		local function look(h)
			local mine = w.rituals[h.name]
			local pl = plan(h)
			if h.lock and h.p.trade and h.p.trade.accepted[h.name] ~= 1 and pl.acceptTrade or (pl.type and h.lock) then
				h.c.W.Drive.Button.Refresh()
				h.c:clickOn(h.c.env.WuberDriveButton)
				h.pressed = (h.pressed or 0) + 1
			elseif pl.title == "CLICK THE PORTAL" and not mine then
				local who = portalNamed(pl.sub)
				local r = who and w.rituals[who]
				if r and r.stage == "channel" and not r.clicks[h.name] and not (h.lock and h.c.W.Drive.cast) then s.click(h.p, who) end
			end
		end

		local function leave(r, how)
			if r.p.group then w:leave(r.name, how or "left") end
			r.p.pendingSummon = nil
		end

		local function rider(r, t)
			local p = r.p
			if r.leaves and t >= r.leaves and r.st ~= "paid" and r.st ~= "done" and p.zone ~= SPOT and not (r.answer and r.answer.how == "accept") then
				leave(r) r.st, r.gone, r.leaves = "done", true, nil
				s.noted("a rider leaves")
				return
			end
			if r.off and t >= r.off and p.zone ~= SPOT and r.st ~= "done" and not r.answer then
				r.off, p.online = nil, false
				if r.asked and p.group then r.said = true end -- (their summon box is gone: as with one who let it go by)
				s.noted("a rider goes offline")
				if p.group then w:rosterChanged(p.group) end
			end
			if not p.online then
				if t >= r.back then p.online = true if p.group then w:rosterChanged(p.group) end end
				return
			end
			if r.st == "new" and t >= r.ask then
				w:botWhisper(r.name, ana.c, "summon pls")
				r.st, r.asked = "asked", t
			elseif r.st == "asked" and not p.group and t - r.asked > 60 then
				r.st, r.ask = "new", t -- nobody invited them: they ask again
				s.noted("a rider asks again")
			elseif r.st == "box" and r.answer and w.time >= r.answer.at then
				local how = r.answer.how
				r.answer = nil
				w:answerSummon(r.name, how == "accept")
				if how ~= "accept" then s.noted("a summon is declined") r.st = "asked" r.asked = t r.said = true else r.accepted = t end
			elseif r.st == "box" and not r.answer and not p.pendingSummon and p.zone ~= SPOT then
				r.st, r.asked = "asked", t -- the box ran out
				r.said = true
				s.noted("a summon box runs out")
			elseif p.zone == SPOT and r.st ~= "paid" and r.st ~= "done" then
				if not r.here then r.here = t + 2 + rnd(5) s.served[#s.served + 1] = { who = r.name, at = t } end
				if p.trade and not r.payAt then -- (the Warlock's Wuber opened the trade)
					w:tradeMoney(p, PRICE)
					w:tradeAccept(p)
					r.payAt = t
				elseif t >= r.here and not p.trade and p.money == 500000 then
					r.payAt = nil
					local DR = ana.c.W.Drive
					local c = DR.customers[key(r.name)]
					local payee = w:player(c and c.caster and w:player(c.caster) and c.caster or s.casterOf(r.name) or ana.name)
					if not payee.trade and w:openTrade(p, payee) then
						w:tradeMoney(p, PRICE)
						w:tradeAccept(p)
						r.payAt = t
					end
				elseif p.trade and r.payAt and t - r.payAt > 40 then
					w:tradeCancel(p) r.here = t + 5
					s.noted("a trade is given up")
				end
				if p.money < 500000 then r.st, r.paidAt = "paid", t end
			elseif r.st == "paid" and t - r.paidAt > 8 then
				leave(r) r.st = "done"
			end
		end
		function s.casterOf(name)
			for i = #s.summons, 1, -1 do if s.summons[i].who == name then return s.summons[i].by end end
		end

		-- the promises that are looked at all the time: [what] = since when it is broken
		local broken, worst = {}, {}
		local function holdsFor(what, bad, secs, detail)
			if not bad then broken[what] = nil return end
			broken[what] = broken[what] or w.time
			local d = w.time - broken[what]
			worst[what] = math.max(worst[what] or 0, d)
			if d >= secs then s.problem(what:match("^[^|]*"), detail) broken[what] = math.huge end
		end
		s.waited = 0
		local function promises(dt)
			local open, need = 0, nil
			for _, r in pairs(w.rituals) do
				open = open + 1
				-- (a portal for somebody who left the party brings nobody: nobody need click it)
				if r.stage == "channel" and count(r.clicks) < 2 and not r.double and r.target.group == r.caster.group and (not need or r.t1 < need.t1) then need = r end
			end
			local free, told = 0, 0
			for _, h in ipairs(humans) do
				if not h.lock and not holds(h.p) then
					free = free + 1
					if plan(h).title == "CLICK THE PORTAL" then told = told + 1 end
				end
			end
			-- a portal that still needs a click: the free clickers are told (with one at most needed, one is enough)
			local want = need and math.min(free, 2 - count(need.clicks)) or 0
			holdsFor("a needed clicker was not told", need ~= nil and told < want, 8, need and (need.target.name .. "'s portal: " .. told .. " of " .. want .. " told"))
			-- nobody is told to click when no portal is up at all
			for _, h in ipairs(humans) do
				holdsFor("told to click with no portal up|" .. h.name, open == 0 and plan(h).title == "CLICK THE PORTAL", 8, h.name)
			end
			-- a Warlock who could cast while a rider waits: their button offers it
			local ready = 0
			for _, r in ipairs(riders) do
				local p = r.p
				if p.group and p.group == ana.p.group and p.online and p.zone ~= SPOT and not p.pendingSummon and not (r.boxSoon and r.boxSoon > w.time)
					and r.st == "asked" and not r.said then -- (who let a box go by waits until Wuber believes it is gone: as ever)
					local taken = false
					for _, x in pairs(w.rituals) do if x.target == p then taken = true end end
					if not taken then ready = ready + 1 end
				end
			end
			local idle, offered = nil, false
			for i = 1, nLocks do
				local h = humans[i]
				if not w.rituals[h.name] and h.p.shards > 0 and not h.p.trade then
					local pl = plan(h)
					idle = idle or h
					if pl.summon then offered = true end
					if pl.summon or pl.acceptTrade or (pl.type and pl.lines and pl.lines > 0) then offered = true end
				end
			end
			local may = open == 0 or (open == 1 and s.game == "both" and nLocks == 2 and nClick >= 2)
			local waiting = ready > 0 and idle ~= nil and may and not offered
			if waiting then s.waited = s.waited + dt end
			holdsFor("a rider waits while a free Warlock could cast (no portal up)", open == 0 and waiting, 8, idle and idle.name)
			holdsFor("a rider waits while the second Warlock could cast", waiting and open == 1, 5, idle and (idle.name .. " reads: " .. tostring(plan(idle).title)))
			-- (who was free, for the player's report) a Warlock who is not needed at the portal is not called to it
			for i = 1, nLocks do
				local h = humans[i]
				holdsFor("a Warlock was called to a portal that has its clickers|" .. h.name, nLocks == 2 and open == 1 and need ~= nil and need.caster ~= h.p and not w.rituals[h.name]
					and h.p.shards > 0 and not holds(h.p) and free + count(need.clicks) >= 2 and plan(h).title == "CLICK THE PORTAL", 5, h.name)
			end
		end

		t0 = w.time
		chaos = faults
		local dt = 0.25
		local limit = o.limit or 1500
		local doneAt
		while w.time - t0 < limit do
			w:advance(dt)
			local t = w.time - t0
			for _, r in ipairs(riders) do rider(r, t) end
			for _, c in ipairs({ ana.c }) do
				if c.popups.CONVERT_TO_RAID then
					ana.raidAt = ana.raidAt or t + 1.5
					if t >= ana.raidAt then ana.raidAt = nil w:answerConvert(c, true) s.noted("the party becomes a raid") end
				end
			end
			if reloadAt and t >= reloadAt then
				reloadAt = nil
				local h = humans[reloadWho]
				-- (a /reload ends the channel of who does it)
				if w.rituals[h.name] then s.lose(w.rituals[h.name]) end
				h.c = w:reload(h.c)
				h.at = t + 3
				s.noted("a /reload")
			end
			if ana.refill and ana.p.shards == 0 then ana.refillAt = ana.refillAt or t + 30 if t >= ana.refillAt then ana.p.shards, ana.refill = 40, nil ana.c:fire("BAG_UPDATE_DELAYED") end end
			if together then
				-- both decide on what they see now, then both press
				if t >= ana.at then
					ana.at = t + 1
					for i = 1, 2 do look(humans[i]) end
				end
			end
			for _, h in ipairs(humans) do
				if t >= h.at and not (together and h.lock) then
					h.at = t + 0.5 + rnd(6) / 4
					look(h)
				end
			end
			promises(dt)
			if o.watch then o.watch(s, humans, t) end
			local all = true
			for _, r in ipairs(riders) do if r.st ~= "done" then all = false end end
			if all and not o.steady then doneAt = doneAt or t if t - doneAt > 5 then break end end
		end
		s.secs = doneAt or (w.time - t0)

		-- the books
		-- (a ride is in the log of the window that took the gold, once; the others write it down when PAID reaches them)
		s.paid = 0
		local log = {}
		for _, h in ipairs(humans) do
			local DR, mine = h.c.W.Drive, {}
			for _, list in ipairs({ DR.Log().rides, DR.Log().team }) do
				for _, line in ipairs(list) do
					local who = tostring(line):match("^%d+,%-?%d+,([^,]*)")
					if who then mine[key(who)] = (mine[key(who)] or 0) + 1 end
				end
			end
			for k, n in pairs(mine) do log[k] = math.max(log[k] or 0, n) end
		end
		s.log = log
		for _, r in ipairs(riders) do
			local gave = 500000 - r.p.money
			if gave > 0 then s.paid = s.paid + 1 end
			if gave > PRICE then s.problem("billed twice", r.name .. " paid " .. gave) end
			if not r.gone and not o.steady then
				if gave == 0 then s.problem("a rider was lost", r.name .. " (" .. r.st .. ", zone " .. tostring(r.p.zone) .. ", " .. (r.p.group and "in the group" or "in no group") .. ")") end
			end
			if not o.steady and gave > 0 and (log[key(r.name)] or 0) ~= 1 then s.problem("a ride is not in the log once", r.name .. ": " .. (log[key(r.name)] or 0)) end
		end
		-- once the game has shown that it takes one portal at a time, Wuber keeps to that
		if s.refusedCasts > (o.mayTry or 4) + 2 * (s.ties or 0) then s.problem("kept casting though the game refuses a second portal", s.refusedCasts .. " refused casts") end
		if s.endedPortals > (o.mayTry or 2) + 2 * (s.ties or 0) then s.problem("kept ending the other Warlock's portal", s.endedPortals .. " portals ended") end
		for _, e in ipairs(w.errors) do s.problem("Lua error", tostring(e):sub(1, 300)) end
		for _, v in ipairs(w.violations) do s.problem("game rule broken", tostring(v):sub(1, 200)) end
		s.worst = worst
	end)
	math.random = realRandom
	if not okRun then error("crew shift, seed " .. tostring(o.seed) .. ": " .. tostring(err), 0) end
	return s
end

-- One line that says what happened, the same on every machine (compare two machines, or two versions)
function Shift.line(s)
	local n = {}
	for k, v in pairs(s.notes) do n[#n + 1] = k .. " " .. v end
	table.sort(n)
	return ("%s%s locks=%d clickers=%d next=%s seed=%d: %d casts, %d summons, %d arrived, %d paid, %d refused, %d ended, %.0f s, waited %.0f s [%s]"):format(
		s.game, s.soon and "+soon" or "", s.o.locks or 2, s.o.clickers or 2, s.o.next and "on" or "off", s.o.seed or 1, s.w.casts, #s.summons, #s.served, s.paid,
		s.refusedCasts, s.endedPortals, s.secs, s.waited, table.concat(n, ", "))
end

function Shift.problemText(s)
	local out = {}
	for _, p in ipairs(s.problems) do out[#out + 1] = ("%.0f s: %s: %s"):format(p.at, p.what, tostring(p.detail)) end
	return table.concat(out, "\n")
end

return Shift
end
