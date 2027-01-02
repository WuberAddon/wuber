-- Driver: the small console under the big button, with the window shut (UI/Driver/Mini.lua). What a driver looks at for hours: every way
-- its own parts can stand. Its riders are drawn by UI/Driver/Rows.lua (queue_mini has every kind of them).
local NAMES = { "Dan Rider", "Eve Night", "Gus Hill", "Ivy Moss", "Cal Brown", "Zep Ash" }
local function setup(g)
	local W, d = g.W, g.data or {}
	local DR, D, ch = W.Drive, W.Driver, W.Char()
	local t = g.env.GetTime()
	W.db.holdTip, W.db.dragTipSeen, W.db.miniScale = true, d.drag ~= true, d.size
	W.SetAdvanced(d.simple ~= true)
	ch.crew = { { name = "Mia Runner", role = "helper", app = false }, { name = "Nia Walker", role = "helper", app = false } }
	ch.wizard, ch.welcomed, ch.youDecide, ch.price, ch.goal = true, true, D.SETUP_VERSION, 10000, d.goal
	local list = {}
	for i, o in ipairs(d.riders or {}) do
		local c = { name = NAMES[i], state = "joined", source = "wuber", at = t - 40 * i, price = 10000, paid = 0, order = i }
		for k, v in pairs(o) do c[k] = v end
		if c.caster == "me" then c.caster = W.myKey end
		c.key = c.name:lower()
		list[i], DR.customers[c.key] = c, c
	end
	DR.Sorted = function() return list end
	DR.CanGift = function(c) return not c.gifted and c.state ~= "paid" and c.state ~= "lead" end -- (the engine's own asks its saved list, which these are not on)
	DR.GetAppState = function() return "none" end
	DR.CanBeClicker = function(c) return c.source == "group" end
	D.CanAddRider = function(c) return c.helperOf ~= nil end
	DR.Due = function(c) return c.gifted and 0 or math.max(0, (c.price or 0) - (c.paid or 0)) end
	DR.Shards = function() return d.shards or 12 end
	DR.IsOpen = function() return d.closed ~= true end
	DR.IsPaused = function() return d.paused == true end
	DR.AutoPauseReason = function() return d.why end
	DR.CrewStops = function() return d.crewOff == true end
	DR.CrewOnCall = function() return d.oncall == true end
	DR.CrewParked = function() return false end
	DR.LastRide = function() return false end
	DR.ShiftSummary = function() return { start = 100, open = 1800, rides = 4, copper = d.earned or 0, crewRides = 0, crewCopper = 0, tips = 0, bestCopper = 0 } end
	W.BusyZones.Summary = function() return d.asking and { riders = d.asking, asking = d.asking, checking = 0, zones = {} } or nil end
	if d.closed then DR.Button.KeepClosed(true) end -- (the player's setting: the button stays while closed)
	if d.member then D.CanPause = function() return false end end
	if d.clicker then -- (somebody who said Yes to clicking for Bob)
		ch.captain = "bob"
		DR.IsCaptain = function() return false end
		DR.Role = function() return "helper" end
	end
	if d.wanted then -- (Bob's list names this Warlock, who has not said Yes yet)
		ch.crew = {}
		DR.CantSummon = function() return true end
		DR.WantedBy = function() return "bob jones", "Bob Jones" end
	end
	-- (what "Can riders see you?" finds out: the group full, no channel ...)
	D.ReachFacts = function()
		return { open = d.closed ~= true, listed = true, bstate = d.paused and "paused" or "open", seats = d.full and 0 or 3, groupSize = d.full and 5 or 2, maxGroup = 5,
			live = "WuberA", joinedLive = d.lost ~= true, limit = d.lost, echoLive = true, echoOn = "WuberA", othersLive = 30, rider = 60, age = 600, price = 10000 }
	end
	DR.ReplyChipState = nil
	if d.glow then
		W.db.glowMine = true
		DR.Selling = function() return true end
		DR.GlowInfo = function() return { tier = 2, bars = 5, left = 2460 } end
	else
		W.db.glowMine = false
	end
	W.FX.FareRun = function() return d.run or 0 end
	if d.raid then
		D.kit.RaidMode = function() return true end
		DR.Mode = function() return "raid" end
		DR.RaidQueue = function() return d.raid end
	end
end
local function open(g)
	g.UI.SelectTab("Drive")
	g.UI.ShowDrive("console")
	g.wait(1)
	g.UI.Toggle()
	g.wait(2)
	g.W.Driver.SyncMini()
	g.wait(2)
end
local ONE, TWO = { { state = "joined" } }, { { state = "joined" }, { state = "arrived" } }
local SIX = { { state = "joined" }, { state = "arrived" }, { state = "invited" }, { state = "queued" }, { state = "queued" }, { state = "queued" } }

return {
	id = "mini",
	title = "The small console over the game",
	side = "driver",
	class = "WARLOCK",
	spot = "Undercity",
	files = { "UI/Driver/Mini.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 120 },
	data = setup,
	open = open,
	frame = function(g) return g.env.WuberDriveMini end,
	states = {
		{ id = "closed", title = "closed, nobody there", data = { closed = true }, shows = { "Main window" } },
		{ id = "crewoff", title = "closed, the crew is not in the group: the button that brings them", data = { closed = true, crewOff = true }, shows = { "Invite my crew", "Main window" } },
		{ id = "waiting", title = "open, nobody there yet", data = {}, shows = { "Pause", "Stop driving", "Main window" } },
		{ id = "simple", title = "open in Simple, one rider", data = { simple = true, riders = ONE }, shows = { "Pause", "Stop driving", "Main window" } },
		{ id = "two", title = "open, a rider to summon and one who owes", data = { riders = TWO, asking = 5 }, shows = { "Pause", "Stop driving", "Main window" } },
		{ id = "by_hand", title = "open, one the driver invited by hand, one who is here already, one who came with a rider", data = { riders = { { source = "group" }, { state = "arrived", walked = true, source = "group" }, { state = "lead", helperOf = "Zep Ash", source = "group" } } }, shows = { "Pause", "Stop driving", "Main window" } },
		{ id = "underway", title = "the only rider has landed and owes", data = { riders = { { state = "arrived" } } }, shows = { "Pause", "Stop driving", "Main window" } },
		{ id = "gifted", title = "the rider in front has a gift already: Gift ride is off", data = { riders = { { state = "joined", gifted = true, price = 0 } } }, shows = { "Pause", "Stop driving", "Main window" } },
		{ id = "more", title = "more riders than it lists, a goal, a run of fares", data = { riders = SIX, goal = 50000, earned = 21500, run = 4 }, shows = { "Pause", "Stop driving", "+%d more in Wuber's Drive tab" } },
		{ id = "glow", title = "GLOW UP and the first time: Drag to move", data = { riders = ONE, glow = true, drag = true }, shows = { "Pause", "Stop driving", "Drag to move" } },
		{ id = "full", title = "the group is full: riders can't get in", data = { riders = TWO, full = true }, shows = { "Pause", "Stop driving", 'Riders see "Group full"' } },
		{ id = "lost", title = "not on the riders' channel", data = { lost = true }, shows = { "Pause", "Stop driving", "You're not on the riders' channel" } },
		{ id = "paused", title = "paused", data = { paused = true, riders = ONE }, shows = { "Resume", "Stop driving" } },
		{ id = "member", title = "a Warlock of the crew who may not pause", data = { member = true, riders = ONE }, shows = { "Warlocks pause", "Stop driving" } },
		{ id = "clicker", title = "somebody who said Yes to clicking", data = { clicker = true, simple = true, riders = ONE }, shows = { "Stop helping", "Main window" } },
		{ id = "wanted", title = "a driver's clicker who has not said Yes yet", data = { closed = true, wanted = true }, shows = { "Yes, join", "Main window" } },
		{ id = "crew", title = "the crew is short: riders cannot see the driver", data = { why = "crew", shards = 2 }, shows = { "RIDERS CANNOT SEE YOU: crew not complete.", "Invite my crew" } },
		{ id = "oncall", title = "the crew is on call", data = { oncall = true }, shows = { "RIDERS SEE YOU AS BUSY: crew on call", "Invite my crew" } },
		{ id = "raid", title = "raid summons run", data = { raid = { { name = "Dan Rider", key = "dan rider", at = 10 }, { name = "Eve Night", key = "eve night", at = 20 } } }, shows = { "Pause", "Stop" } },
		{ id = "raidoff", title = "raid summons stopped", data = { closed = true, raid = {} }, shows = { "Start" } },
		{ id = "small", title = "the small size", data = { size = 0.8, riders = TWO }, shows = { "Pause", "Stop driving" } },
		{ id = "large", title = "the large size", data = { size = 1.25, riders = TWO }, shows = { "Pause", "Stop driving" } },
	},
}
