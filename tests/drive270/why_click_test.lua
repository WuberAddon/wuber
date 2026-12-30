-- Two Warlocks in one crew: a Warlock who is told CLICK THE PORTAL instead of taking the next rider reads why, in one short reason
-- after the click itself; /wuber debug says the same with the number of crew clickers counted here. In the crew of a driver with an
-- older Wuber who has the next rider off, only /wuber debug tells: the button reads as before (3.0.0: nobody can change it here).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local Old = dofile(T.dir .. "/lib/old_ways.lua")
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA = "Ana Smith", "Bea Jones"
local BOB, CAM = "Bob Helper", "Cam Helper"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT, FAR = "Undercity", "Orgrimmar"
local CLICK = "right-click the portal (Ana is casting)"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana drives, Bea is the second Warlock, Bob and Cam stand there. opts: off (Ana has an older Wuber with it off), crew (the clickers
-- who are in the crew; default both), summoners (Ana's saved list), caster, shards (Bea's), version (Ana's window says so), before(w, ana, bea)
local function portalUp(opts)
	local w = H.NewWorld({ locale = opts.locale })
	w.helperEvents = false
	if opts.locale then w:setLocale(opts.locale) end
	local crewed = opts.crew or { BOB, CAM }
	local function saved(me)
		local crew = { { name = me == ANA and BEA or ANA, role = "lock", app = true } }
		for _, n in ipairs(crewed) do crew[#crew + 1] = { name = n, role = "helper", app = false } end
		return { Wuber = { chars = { [key(me)] = { crew = crew, captain = me == ANA and "" or ANA, wizard = true,
			summoners = me == ANA and opts.summoners or nil, caster = me == ANA and opts.caster or nil } } } }
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(ANA),
		prepare = opts.prepareAna })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = opts.shards or 10, saved = saved(BEA) })
	if opts.version then ana.W.WireVersion = function() return opts.version end end -- stub: an older Wuber's version on the wire
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = FAR, class = "ROGUE" }) end
	w:group({ ANA, BEA, BOB, CAM, DAN, EVE })
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	if opts.off then Old.switch(ana, false) end
	w:advance(3)
	for _, n in ipairs({ DAN, EVE }) do ana.W.Drive.Do("ADD", n) w:advance(0.5) end
	w:advance(6)
	if opts.before then opts.before(w, ana, bea) end
	ana.W.Drive.Button.Refresh()
	ana:clickOn(ana.env.WuberDriveButton)
	w:advance(2)
	return w, ana, bea
end

local function reads(c, why, note)
	local p = c.W.Drive.Plan()
	eq(p.title, "CLICK THE PORTAL", note)
	eq(p.sub, CLICK .. (why and (" · " .. why) or ""), note)
	c.W.Drive.Button.Refresh()
	eq(c.env.WuberDriveButton.sub.wuberText, p.sub, "the button shows it")
end

local function debugSays(c, count, why)
	local t = table.concat(c.W.Drive.PortalFactLines(), "\n")
	ok(t:find(("Crew clickers counted here: %d."):format(count), 1, true), t)
	ok(t:find("Why click and not the next rider: " .. why, 1, true), t)
end

test("why click: only one clicker is in the crew, the other is only in the group", function()
	local w, _, bea = portalUp({ crew = { BOB } })
	reads(bea, "only 1 clicker from your crew is here, two are needed")
	debugSays(bea, 1, "only 1 clicker from your crew is here, two are needed")
	w:move(BOB, FAR)
	w:advance(1)
	reads(bea, "no clicker from your crew is here, two are needed")
	debugSays(bea, 0, "no clicker from your crew is here, two are needed")
	T.clean(w)
end)

test("why click: the crew leader has an older Wuber and it off there: the button claims nothing; switched on by the leader: the next rider", function()
	local w, ana, bea = portalUp({ off = true })
	reads(bea, nil)
	debugSays(bea, 2, "the crew leader has an older Wuber that takes one rider after the other")
	Old.switch(ana, true)
	w:advance(2)
	eq(bea.W.Drive.Plan().title, "Summon Eve")
	debugSays(bea, 2, "nothing stands in the way")
	T.clean(w)
end)

test("why click: the crew leader's Wuber is older than the setting (only when its version was heard)", function()
	local w, _, bea = portalUp({ off = true, version = "2.7.4" })
	reads(bea, nil)
	debugSays(bea, 2, "the crew leader's Wuber is older than 2.7.5")
	bea.W.Drive.peers[key(ANA)].version = "?"
	debugSays(bea, 2, "the crew leader has an older Wuber that takes one rider after the other")
	T.clean(w)
end)

test("why click: nothing heard of the crew leader's settings yet: nothing is claimed on the button, /wuber debug says so", function()
	local w, _, bea = portalUp({ off = true })
	bea.W.Drive.ClearTakeNext()
	reads(bea, nil)
	debugSays(bea, 2, "the crew leader's settings were not heard yet")
	T.clean(w)
end)

test("why click: she is not ticked to summon", function()
	local why = 'you are not ticked under "Who summons?"'
	-- (3.0.0: the ticks rule only with "Choose who summons" on)
	local w, ana, bea = portalUp({ before = function(w, a) a.W.Drive.SetOpt("chooseCaster", true) a.W.Drive.SetSummoners({ key(ANA) }) w:advance(3) end })
	reads(bea, why)
	debugSays(bea, 2, why)
	ana.W.Drive.AddSummoner(BEA)
	w:advance(2)
	eq(bea.W.Drive.Plan().title, "Summon Eve", "ticked: the next rider")
	T.clean(w)
end)

test("why click: no Soul Shards, then shards but the summon on cooldown", function()
	local w, _, bea = portalUp({ shards = 0 })
	reads(bea, "no Soul Shards on this Warlock")
	debugSays(bea, 2, "no Soul Shards on this Warlock")
	bea.player.shards = 5
	local cd = 60
	bea.W.Drive.RitualCooldown = function() return cd end -- stub: the game's cooldown, set by hand
	reads(bea, "your summon is on cooldown")
	debugSays(bea, 2, "your summon is on cooldown")
	cd = 0
	eq(bea.W.Drive.Plan().title, "Summon Eve")
	T.clean(w)
end)

test("why click: the one the driver can change first: too few clickers before an empty bag", function()
	local w, _, bea = portalUp({ shards = 0, crew = { BOB } })
	reads(bea, "only 1 clicker from your crew is here, two are needed")
	T.clean(w)
end)

test("why click: off with the crew leader and too few clickers: the line is as it was, word for word; /wuber debug has the count", function()
	local w, _, bea = portalUp({ off = true, crew = { BOB } })
	reads(bea, nil)
	debugSays(bea, 1, "the crew leader has an older Wuber that takes one rider after the other")
	T.clean(w)
end)

test("why click: a saved switch of an older Wuber on this window changes nothing: on or off, the button claims nothing", function()
	for _, v in ipairs({ true, false }) do
		local w, _, bea = portalUp({ off = true, before = function(_, _, b) b.W.Drive.opts().takeNextRider = v end })
		reads(bea, nil)
		T.clean(w)
	end
end)

test("why click: a whisper that is due keeps its place in the line: the reason is left to /wuber debug", function()
	local w, _, bea = portalUp({ crew = { BOB } })
	local DR = bea.W.Drive
	DR.Pending = function() return { { c = DR.customers[key(EVE)], kind = "price" } } end -- stub: a price whisper due right now
	local sub = DR.Plan().sub
	ok(sub:find("also", 1, true), sub)
	ok(not sub:find("clicker from your crew", 1, true), sub)
	T.clean(w)
end)

test("why click: stream mode hides the crew leader's name", function()
	local w, _, bea = portalUp({ crew = { BOB } })
	bea.W.StreamOn = function() return true end -- stub: streaming names hidden
	local sub = bea.W.Drive.Plan().sub
	ok(sub:find("only 1 clicker from your crew is here", 1, true), sub)
	ok(not sub:find("Ana", 1, true), sub)
	T.clean(w)
end)

test("why click: /wuber debug on a Warlock alone: no reason, no error", function()
	local w = H.NewWorld({})
	local c = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 3 })
	w:advance(2)
	debugSays(c, 0, "no other Warlock in your crew")
	T.clean(w)
end)

-- Every reason on the real button, in every language, after the click line with a name of 12 letters: nothing cut, never under the caption size
-- (English: at the line's own size), and the line is at its own size again with the next words.
-- (measured as the layout check's languages pass does: the shipped fonts' metrics at 1920x1080, the languages' own stretch)
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local FitKnown = assert(loadfile(H.root .. "/tools/layout-check.lua"))("--fit-lib")
local function realText(loc)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX = 1080 / 768
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	TL.STRETCH = FitKnown.STRETCH[loc] and (1 + FitKnown.STRETCH[loc] / 100) or 1
	if loc ~= "enUS" then TL.LF.installCaseModel() end
	return function()
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
	end
end

for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("why click: " .. loc .. ": every reason fits the button, floating and docked", function()
		local undo = realText(loc)
		local okT, err = pcall(function()
		local w = T.newWorld()
		w:setLocale(loc)
		local d = T.driver(w, T.ANITA, { spot = SPOT, screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080 })
		w:advance(15)
		local W, DR = d.W, d.W.Drive
		local b, Th = d.env.WuberDriveButton, W.Theme
		local LONG = "Bartholomewz"
		local click = W.Lf("right-click the portal (%s is casting)", LONG)
		local bad, seen = {}, {}
		local function look(where)
			for _, id in ipairs(DR.WHY_IDS) do
				local why = DR.PortalWhyLine(id)
				ok(type(why) == "string" and why ~= "", id .. " has words")
				seen[why] = true
				local sub = click .. " · " .. why
				local real = DR.Plan
				DR.Plan = function() return { marks = {}, color = "alert", title = W.L["CLICK THE PORTAL"], sub = sub, subMin = "caption" } end -- stub: the words alone, one reason at a time
				DR.Button.Refresh()
				DR.Plan = real
				local px = b.sub.wuberPx or b.sub.wuberBase
				if px < Th.SIZE.caption or loc == "enUS" and px < Th.SIZE.body then bad[#bad + 1] = where .. " " .. id .. ": shrunk to " .. px .. ": " .. sub end
				if b.sub:IsTruncated() then bad[#bad + 1] = where .. " " .. id .. ": cut: " .. sub end
			end
		end
		look("floating")
		T.openDrive(d)
		look("docked")
		DR.Button.Refresh()
		eq(b.sub.wuberMin, Th.SIZE.body, "the next words: the line's own size again")
		eq(#bad, 0, "\n" .. table.concat(bad, "\n"))
		local n = 0
		for _ in pairs(seen) do n = n + 1 end
		eq(n, #DR.WHY_IDS, "each reason has its own words")
		if loc ~= "enUS" then
			for _, id in ipairs(DR.WHY_IDS) do
				local t = DR.PortalWhyLine(id)
				for _, en in ipairs({ "your crew", "you are not", "Soul Shards", "on cooldown" }) do
					ok(not t:find(en, 1, true), "translated: " .. t)
				end
			end
		end
		T.clean(w)
		end)
		undo()
		if not okT then error(err, 0) end
	end)
end
