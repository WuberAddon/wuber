-- What the declared screens of the driver's own row share (tests/gallery/screens/slots_console*.lua, slots_raid.lua): a made-up driver whose
-- engine answers what the state says. Every answer is given at the engine's own names, so the page is drawn as the game draws it, by today's
-- drawing and by the new one.
-- S.data(g) reads g.data:
--   simple, closed, short (the crew is not in the group), paused, auto ("away" "flight" "instance" "crew"), helper, me (a class other than
--   Warlock is told in the declaration), pioneer (its number)
--   last (riders to go on a last ride), clock (15, 30, 60), left (minutes until the shift ends)
--   price, dest, places (2 or more: one price for so many places), hour (WUBER HOUR), today = { rides, copper }, shards
--   advert: "ready" "due" "wait" "channel" "crew" "spam" "combat"
--   plan = { title, sub, color, size }: what the big button says. next: the rider that Skip or Gift ride is about, S.rider(...)
--   raid = { run, lead (false: neither lead nor assist), locks = { member }, queue = { raider }, away = { raider }, tonight, paused }
--   warn = { S.warning(kind, name, more) }: the scroll warnings
-- S.fight(g): a fight begins, with the button where it lay (a state's `after`).
local S = {}

local function always(v) return function() return v end end
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
S.key = key

function S.rider(name, state, more)
	local c = { name = name, key = key(name), state = state or "joined", source = "whisper", at = 0, order = 1, price = 20000, paid = 0, tries = 0 }
	for k, v in pairs(more or {}) do c[k] = v end
	return c
end

-- kind: "casting" (Kick & Block), "autokick" (kicked by the engine), "hopped" (came by the scroll), "early" (came without a summon)
function S.warning(kind, name, fee) return { kind = kind, name = name, key = key(name), fee = fee } end

function S.raider(name, more)
	local r = { name = name, key = key(name), order = 1, at = 0, class = "WARRIOR" }
	for k, v in pairs(more or {}) do r[k] = v end
	return r
end

S.CREW = {
	{ name = "Mia Runner", key = "mia runner", role = "lock", app = true, here = true, shards = 9 },
	{ name = "Nia Walker", key = "nia walker", role = "helper", app = true, here = true },
}
S.PLANS = {
	waiting = { title = "Open · waiting for riders", sub = "", color = "idle" },
	paused = { title = "Paused", sub = "Click here to take riders again", color = "wait" },
}

local AD = { channel = "2. Trade", index = 2, macro = "/2 [Wuber] Summons to Undercity 2g", text = "[Wuber] Summons to Undercity 2g" }

local function adverts(W, DR, D, kind)
	local why = { wait = { "wait", 700 }, channel = { "channel" }, spam = { "spam" }, crew = { "crew" }, combat = { "combat" } }
	local no = why[kind]
	W.AdvertPlan = function()
		if no then return nil, no[1], no[2] end
		return AD
	end
	D.realPlan = D.realPlan or D.AdvertPlan -- (one window may be given one state after the other)
	D.AdvertPlan = kind == "crew" and function() return nil, "crew" end or D.realPlan
	DR.NextAd, DR.AdvertText = always(nil), always(nil)
	DR.AdvertDue, DR.WuberHourAdvertDue = always(kind == "due"), always(false)
end

local function scrolls(DR, list)
	DR.scrollAbuse = {}
	for _, x in ipairs(list) do
		if x.kind == "early" then
			DR.customers[x.key] = S.rider(x.name, "joined", { class = "MAGE", arrivedWithoutSummon = true, arrivedWarn = "this Mage arrived without a summon" })
		else
			DR.scrollAbuse[x.key] = { key = x.key, name = x.name, at = 0, hopFeeDue = x.fee or 5000, kickPending = x.kind == "casting",
				status = x.kind == "hopped" and "hopped with a scroll" or "casting scroll" }
		end
	end
end

-- a real group round the driver, so that the engine finds the crew, the Mages of the warnings and the raiders where they should be
local function gather(g, d)
	local names, w = { g.c.player.name }, g.w
	local function add(name, class, spot)
		if w:player(name) == nil then w:addBot(name, { class = class or "MAGE", spot = spot or "Undercity" }) end
		names[#names + 1] = name
	end
	if not d.short then for _, m in ipairs(S.CREW) do add(m.name, m.role == "lock" and "WARLOCK" or "MAGE") end end
	if d.next and not d.next.crewRide then add(d.next.name, "ROGUE", "Orgrimmar") end
	for _, x in ipairs(d.warn or {}) do add(x.name, "MAGE", "Orgrimmar") end
	if d.raid then for i = 1, 6 do add("Lou Raider" .. string.char(96 + i), "WARRIOR") end end
	if #names > 1 then w:group(names) end
end

function S.data(g)
	local d, W = g.data or {}, g.W
	gather(g, d)
	local DR, D = W.Drive, W.Driver
	W.SetAdvanced(not d.simple)
	local ch = W.Char()
	ch.wizard, ch.welcomed = true, true
	ch.crew = { { name = "Mia Runner", role = "lock", app = true }, { name = "Nia Walker", role = "helper", app = true } }
	ch.shiftMinutes = d.clock or 0
	W.db.holdTip = true
	if D.SetupDue then D.SetupDue = always(false) end

	-- open, closed, paused
	local open = not d.closed
	if d.raid then open = d.raid.run == true end
	DR.IsOpen = always(open)
	DR.IsPaused = always(d.paused == true or (d.raid and d.raid.paused == true) or false)
	DR.AutoPauseReason = always(d.auto)
	DR.CrewStops, DR.CrewShort = always(d.short == true or d.auto == "crew"), always(d.short == true or d.auto == "crew")
	DR.IsCaptain = always(not d.helper)
	DR.LastRide = always(d.last ~= nil)
	DR.UnfinishedCount, DR.LastRideOwed = always(d.last or 0), always(0)
	DR.Readiness = always({})
	D.realRole, DR.realRole = D.realRole or D.Role, DR.realRole or DR.Role
	D.Role, DR.Role, ch.captain = D.realRole, DR.realRole, ""
	if d.helper then
		D.Role, DR.Role = always("helper"), always("helper")
		ch.captain = "Mia Runner"
	elseif g.c.player.class ~= "WARLOCK" then
		D.Role, DR.Role = always("driver"), always("driver")
		DR.Summoners = always({ "mia runner" })
	end
	ch.shiftEndsAt = d.left and g.env.time() + d.left * 60 - 5 or 0

	-- the crew, the fare, the day
	DR.Crew = function()
		local out = { { name = W.Me(), key = W.myKey, role = "lock", app = true, here = true, shards = d.shards or 14, me = true } }
		if not d.short then for _, m in ipairs(S.CREW) do out[#out + 1] = m end end
		return out
	end
	DR.Shards = always(d.shards or 14)
	DR.WuberHourActive = always(d.hour == true)
	ch.price = d.price or 10000 -- (nobody drives for less than 1g)
	DR.EffectivePrice = always(d.price or 10000)
	W.DestHere = always(d.dest or "Undercity")
	local stations = {}
	for i = 1, d.places or 1 do stations[i] = { place = ({ d.dest or "Undercity", "Orgrimmar", "Ratchet" })[i], open = true, people = 3, locks = 1 } end
	DR.Stations = always(stations)
	DR.MultiStation = always(#stations > 1)
	D.Today = function() local t = d.today or { 0, 0 } return t[1], t[2] end
	if d.pioneer then
		W.Theme.PioneerLook = always("driver")
		W.PioneerNo = always(d.pioneer)
	end

	-- the riders: only the one the next click is about, and those the warnings name
	DR.customers = {}
	if d.next then DR.customers[d.next.key] = d.next end
	DR.Sorted = function()
		local out = {}
		if d.next then out[1] = d.next end
		return out
	end
	DR.SkipTarget = function() if d.next then return d.next, d.next.state end end
	scrolls(DR, d.warn or {})
	adverts(W, DR, D, d.advert or "ready")

	-- what the big button says
	local p = d.plan or (d.paused and S.PLANS.paused) or S.PLANS.waiting
	if d.closed then p = { title = "Closed", sub = d.short and DR.CREW_LINE or "Click here to start taking riders", color = "off" } end
	if d.helper then p = { title = "Wait here", sub = d.closed and "your driver is closed right now" or "click the portal when it opens" } end
	local plan = { marks = {}, title = W.L[p.title], sub = p.sub, color = p.color, titleSize = p.size }
	if p.who then plan.title = W.Lf(p.title, unpack(p.who)) end
	if p.sub and p.sub ~= "" then plan.sub = W.L[p.sub] or p.sub end
	DR.Plan = function() return plan end

	DR.realMode = DR.realMode or DR.Mode
	DR.Mode = DR.realMode
	if d.raid then S.raid(g, d.raid) end
	-- (nothing of consolebody's: its cards have scenes of their own)
	D.ShowRaidCard, D.ShowWuberHourCard = always(false), always(false)
	DR.LeftUnpaidList, DR.LeftEarlyList, DR.DangerLevel = always({}), always({}), always(0)
	W.Bounty.Demand, W.BusyZones.Summary = always({}), always(nil)
	W.CommunityAvailable = always(false)
end

function S.raid(g, r)
	local W = g.W
	local DR = W.Drive
	DR.Mode = always("raid")
	DR.RaidOn = always(r.run == true)
	DR.CanRunRaid = function()
		if r.lead == false then return false, W.L["You need lead or assist in your raid"] end
		return true
	end
	local names, all = {}, {}
	for i, m in ipairs(r.locks or S.CREW) do
		if m.role == "lock" then names[#names + 1] = m.key all[#all + 1] = m end
	end
	DR.Summoners, DR.RaidWarlocks = always(names), always(all)
	for i, x in ipairs(r.queue or {}) do x.order = i end
	DR.RaidQueue, DR.NotHere = always(r.queue or {}), always(r.away or {})
	DR.RaidCount = always(r.tonight or 0)
	DR.MayCast = always(#names > 0, names[1])
end

function S.open(g)
	g.UI.SelectTab("Drive")
	g.UI.ShowDrive("console")
	g.wait(1.5)
end

-- a fight begins: the big button is emptied and locked where it lies
function S.fight(g)
	g.w:enterCombat(g.c)
	g.wait(0.6)
end

function S.frame(g) return g.W.Driver.ui.console end

return S
