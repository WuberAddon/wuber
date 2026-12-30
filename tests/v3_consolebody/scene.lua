-- What the declared screens of the Drive tab's page (tests/gallery/screens/consolebody*.lua) share: a made-up driver whose engine
-- answers what the state says. Every answer is given at the engine's own names, so the page is drawn as the game draws it.
-- S.data(g) reads g.data:
--   simple, closed, paused, raid, helper, wizard (false: no crew set up), riders = { rider, ... }, stations = { station, ... },
--   crew = { member, ... }, turns, shards, owing, left, ready = { line, ... }, ticks, danger = { level, seconds ago }, streak = { days,
--   today }, shift (minutes left), raidCard, hour, praise, pioneer, chosen, note, finder ("listed", "open", "still"), community,
--   today = { rides, copper }, rank = { rung, n }, avg, record, helped, hours, places, asked, soon (minutes to the busy hour), blocked, filter
local S = {}

function S.rider(name, state, o)
	local c = { name = name, key = name:lower(), state = state, source = "whisper", at = 0, price = 20000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

S.CREW = {
	{ name = "Mia Runner", key = "mia runner", role = "lock", app = true, here = true, shards = 9 },
	{ name = "Nia Walker", key = "nia walker", role = "helper", app = true, here = true },
}

local function always(v) return function() return v end end

function S.data(g)
	local d, W = g.data or {}, g.W
	local DR, D = W.Drive, W.Driver
	local me = W.myKey
	W.SetAdvanced(not d.simple)
	local ch = W.Char()
	ch.wizard = d.wizard ~= false
	ch.crew = { { name = "Mia Runner", role = "lock", app = true }, { name = "Nia Walker", role = "helper", app = true } }
	W.db.holdTip = not d.coach
	local riders = d.riders or {}
	DR.customers = {}
	for _, c in ipairs(riders) do DR.customers[c.key] = c end
	DR.Sorted = always(riders)
	DR.IsOpen, DR.IsPaused = always(not d.closed), always(d.paused == true)
	DR.Shards = always(d.shards or 14)
	DR.LeftUnpaidList, DR.LeftEarlyList = always(d.owing or {}), always(d.left or {})
	DR.DangerLevel = function() if d.danger then return d.danger[1], d.danger[2] end return 0 end
	DR.BusySoon = always(d.soon)
	DR.Streak = function() if d.streak then return d.streak[1], d.streak[2] end return 0, false end
	DR.ChosenMismatch = always(d.chosen)
	DR.BlockedList = always(d.blocked or {})
	DR.FirstShiftTicks = always(d.ticks)
	local crew = d.crew or S.CREW
	DR.Crew = function()
		local out = { { name = W.Me(), key = me, role = "lock", app = true, here = true, shards = d.shards or 14, me = true } }
		for _, m in ipairs(crew) do out[#out + 1] = m end
		return out
	end
	DR.MainCaster = function() return d.turns and me or nil end
	DR.CastOrder = always(d.turns and { me, "mia runner" } or { me })
	DR.MayCast = function() return true, d.turns and "mia runner" or nil end
	if d.stations then DR.Stations = always(d.stations) end
	DR.Readiness = always(d.ready or {})
	if d.raid then
		DR.Mode = always("raid")
		DR.CanRunRaid = function() return d.lead ~= false, d.lead == false and W.L["You need lead or assist"] or nil end
		DR.Summoners = always(d.noLock and {} or { me })
	end
	if d.helper then D.Role = always("helper") end
	D.SetupDue = always(d.setup == true and d.closed == true) -- (the setup was not seen yet)
	D.ShowRaidCard, D.ShowWuberHourCard = always(d.raidCard == true), always(d.hour == true)
	if D.WuberHourPopShown then D.WuberHourPopShown = always(false) end
	if d.shift then D.ShiftTimerText = function() return W.Plural(d.shift, "Open for %d more minute", "Open for %d more minutes"), "muted" end end
	if d.praise then D.PraiseLine = always(W.L[d.praise]) end
	if d.pioneer then
		W.Theme.PioneerLook = always("driver")
		W.PioneerNo = always(d.pioneer)
	end
	W.ChannelNote = function() return d.note and W.L[d.note] or nil end
	if d.finder then
		local GF = W.GroupFinder
		GF.On, GF.MyListing, GF.StillListed = always(true), always(d.finder ~= "open"), always(d.finder == "still")
	end
	W.CommunityAvailable, W.CommunityMember = always(d.community == true), always(false)
	if d.community then W.OnFounderRuleset, W.CommunityInvite = always(true), always(77) end -- (the page shows nothing of either)
	W.Bounty.Demand = always(d.demand or {})
	W.BusyZones.Summary = always(d.asked)
	W.DriverList.PlaceSummary = always(d.places or {})
	W.DestHere = always("Undercity")
	D.Today = function() local t = d.today or { 0, 0 } return t[1], t[2] end
	DR.SummonAvg = function() if d.avg then return d.avg, 34, 12 end end
	DR.AutoRecordText = always(d.record and W.Lf("Auto-invites: %d sent, %d marked wrong", 24, 1) or nil)
	if d.hours then -- a week of evenings
		local heat = {}
		for day = 0, 6 do
			for hour = 18, 23 do heat[#heat + 1] = { wday = day, hour = hour, rides = 1 + (day * hour) % 5, asks = 3, open = 3600, copper = 9000 * (1 + (day + hour) % 6) } end
		end
		DR.Heatmap = always(heat)
		D.TopWindow = always(19)
	end
	DR.RidersHelped = function() if d.helped then return d.helped[1], d.helped[2] end return 0, 0 end
	if d.rank then
		local rung = d.rank[1]
		local here, nxt = W.RANKS[rung], W.RANKS[rung + 1]
		DR.RankInfo = always({ rung = rung, title = here.title, n = d.rank[2], nextAt = nxt and nxt.at, toNext = nxt and nxt.at - d.rank[2] })
	end
end

function S.open(g)
	g.UI.SelectTab("Drive")
	g.UI.ShowDrive("console")
	g.wait(1)
	local d, v = g.data or {}, g.W.Driver.ui.console
	if d.filter then
		v.stationFilter = d.filter
		g.W.Driver.RefreshNow()
	end
	g.wait(1.5)
	if d.see then
		local part = type(d.see) == "function" and d.see(v, g) or v[d.see]
		if part and part:IsShown() then g.c:scrollIntoView(part) end
		g.wait(0.5)
	end
end

function S.console(g) return g.W.Driver.ui.console end

return S
