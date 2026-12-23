-- Driver: the Drive console's own parts, each in every state it can be in: the header, tonight's goal, the ten minutes, the waiting
-- room, the first shift, the Pioneer line and the shard count (UI/Driver/Build.lua).
local function console(d, D, DR, W)
	W.SetAdvanced(d.simple ~= true)
	local ch = W.Char()
	-- (closed, the page is shown to a driver with a crew, else "Sell summons with Wuber")
	ch.crew = { { name = "Mia Runner", role = "helper", app = false }, { name = "Nia Walker", role = "helper", app = false } }
	ch.wizard, ch.welcomed, ch.youDecide = true, true, D.SETUP_VERSION
	DR.Shards = function() return d.shards or not d.uncounted and 12 or nil end
	DR.IsOpen = function() return not d.closed end
	DR.IsPaused = function() return d.pause ~= nil end
	DR.AutoPauseReason = function() return d.pause end
	DR.CrewOnCall = function() return d.oncall == true end
	DR.CrewParked = function() return false end
	DR.LastRide = function() return false end
	DR.ChosenMismatch = function() return nil end
	DR.Readiness = function() return d.missing and { { ok = false, text = W.L["Your crew isn't set up yet"], fix = "wizard" } } or {} end
	DR.BusySoon = function() return d.busy end
	DR.FirstShiftTicks = function()
		if not d.ticks then return nil end
		local out = {}
		for i, l in ipairs({ "Crew", "Price and place", "Open", "First rider", "First fare" }) do out[i] = { id = l, label = W.L[l], done = i <= d.ticks } end
		return out
	end
	DR.ShiftSummary = function() return { start = 100, open = 1800, rides = 4, copper = d.earned or 0, crewRides = 0, crewCopper = 0, tips = 0, bestCopper = 0 } end
	DR.Stats = function() return { rides = d.pioneer and 40 or 0, copper = 0, tips = 0 }, { rides = 0, copper = 0, tips = 0 } end
	DR.RankInfo = function() return { n = 317 } end
	ch.goal, ch.pioneerRaceHidden = d.goal, d.pioneer == nil
	W.PIONEER_PLACES, W.PIONEER_LEFT = 100, d.pioneer or 0
	W.IsPioneer = function() return false end
	W.BusyZones.Summary = function() return d.asking and { riders = d.asking, asking = d.asking, checking = 0, zones = {} } or nil end
	-- (the page is about something else than getting ready: the list is a card of its own, down the page)
	if d.busyPage then W.Mod("UI.Driver.Build").hasActiveAlertOrQueue = function() return true end end
	D.StreakLine = function() return nil end
	D.PraiseLine = function() return nil end
	-- ("Can riders see you?" is another part's card: here only the mark it puts in the header while riders are on the page)
	local reach = d.reach and { level = d.reach.level, key = d.reach.level, line = W.L[d.reach.line], todo = "", more = 0 } or nil
	D.ReachState = function() return reach end
	if d.reach then W.Mod("UI.Driver.State").RidersHere = function() return true end end
	if d.ten then
		D.TenMoreInfo = function() return d.ten end
	end
end
local SEE = "YOU ARE OPEN in %s for %s"
return {
	id = "driveparts_console",
	title = "Drive console: its header, goal and cards",
	side = "driver",
	class = "WARLOCK",
	spot = "Undercity",
	files = { "UI/Driver/Build.lua" },
	words = { folded = 220, unfolded = 220 },
	data = function(g)
		local W = g.W
		W.Char().price = 10000
		console(g.data or {}, W.Driver, W.Drive, W)
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("console")
		g.wait(2)
		g.W.Driver.RefreshNow()
		g.wait(1)
	end,
	frame = function(g) return g.W.Driver.ui.console end,
	states = {
		{ id = "open", title = "open, nobody there yet", shows = { SEE, "It can take a while. That is normal.", "You can close this window. The big button stays on screen and keeps hosting." } },
		{ id = "asking", title = "open, riders asked, a goal on its way, a busy hour near", data = { asking = 5, goal = 50000, earned = 21500, busy = 12 }, shows = { SEE, { "%d riders asked for a ride in the last 10 minutes" }, "Tonight: %s", "%s of %s", "Just 10 more minutes" } },
		{ id = "reached", title = "the goal is reached, the ten minutes run", data = { goal = 50000, earned = 60000, ten = { mode = "counting", left = 432 } }, shows = { "Goal reached", "Staying %d:%02d" } },
		{ id = "tendone", title = "the ten minutes brought riders; no goal yet earned", data = { goal = 100000, ten = { mode = "done", rides = 5, copper = 15000 } }, shows = { "%s of %s", "In those ten minutes: %d riders, %s. Another ten?", "Another ten", "Close" } },
		{ id = "nobody", title = "the ten minutes brought nobody; the bag was not read yet", data = { uncounted = true, ten = { mode = "done", rides = 0, copper = 0 } }, shows = { "Nobody this time. Thanks for staying.", "Another ten", "Close" } },
		{ id = "seen", title = "open, and riders can see the driver: the green mark", data = { reach = { level = "ok", line = "Riders can see you" } }, shows = { SEE } },
		{ id = "unseen", title = "open, and the check found something: the mark warns, with what it found in place of the line", data = { reach = { level = "warn", line = "Riders see you as paused" } }, shows = { "Riders see you as paused" } },
		{ id = "crew", title = "the crew is not complete: riders cannot see the driver", data = { pause = "crew", shards = 2 }, shows = { "RIDERS CANNOT SEE YOU: crew not complete.", "Invite my crew", "Find clickers" } },
		{ id = "oncall", title = "the crew is on call: riders see the driver as busy", data = { oncall = true }, shows = { "RIDERS SEE YOU AS BUSY: crew on call", "Invite my crew" } },
		{ id = "first", title = "closed, the first shift: two of five", data = { closed = true, ticks = 2, simple = true }, views = { "folded" }, shows = { "Your first shift", "Price and place", "First fare" } },
		{ id = "firstready", title = "closed, not ready yet, with the first shift under what is missing", data = { closed = true, ticks = 1, simple = true, missing = true }, views = { "folded" }, shows = { "Ready to drive?", "Your first shift" } },
		{ id = "firstopen", title = "open, the first shift as a card of its own", data = { ticks = 3, simple = true, busyPage = true }, after = function(g) g.c:scrollIntoView(g.W.Driver.ui.console.firstShift) g.wait(1) end, views = { "folded" }, shows = { "Your first shift", "First rider" } },
		{ id = "pioneer", title = "closed, on the way to Pioneer Driver", data = { closed = true, pioneer = 82 }, after = function(g) g.c:scrollIntoView(g.W.Driver.ui.console.pioneerRace) g.wait(1) end, shows = { "Pioneer Driver: %d of %d confirmed summons." } },
	},
}
