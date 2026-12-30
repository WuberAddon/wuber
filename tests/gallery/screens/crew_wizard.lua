-- Driver: the crew setup, one page, and "Who summons?" of Advanced mode (UI/Driver/Wizard.lua), reached by the buttons a driver presses.
local Made = assert(loadfile("tests/v3_crew/scene.lua"))()
local function view(g) return g.W.Driver.ui.subs.wizard end
-- shown(to, less): scrolls to the part to(view), or to less(view) where the page's heading has gone then
local function shown(to, less)
	return function(g)
		local v = view(g)
		Made.reveal(g, v.column, to and to(v))
		if less and (v.head:GetTop() or 0) > (v.column.scroll:GetTop() or 0) then
			v.column.scroll:ScrollTo(0, true)
			Made.reveal(g, v.column, less(v))
		end
	end
end
local WHO = "Who summons?"
local BEA, CAL, HAL = { "Bea Jones", "lock", { shards = 12 } }, { "Cal Brown", "lock", { app = false } }, { "Hal Birch", "lock" }
local FRIENDS = { { "Dan Pike", "WARLOCK" }, { "Eve Moss", "MAGE" } }
-- (the game's own group: the page takes only who really stands in it) d.group = { { name, class } }, d.joined = { [name] = role } in the
-- crew with Wuber, d.offers = { [name] = state }, d.asks = who whispered for a summon before,
-- d.known = who was in a crew with this driver before
local function group(g, d)
	local W, DR = g.W, g.W.Drive
	local names = { W.Me() }
	for i, p in ipairs(d.group) do
		g.w:addBot(p[1], { spot = "Orgrimmar", class = p[2] })
		names[i + 1] = p[1]
	end
	g.wait(1)
	for _, name in ipairs(d.known or {}) do DR.WasCrew(Made.key(name), "mine") end
	if d.asks then g.w:botWhisper(d.asks, g.c, "summon please") g.wait(1) end
	g.w:group(names)
	g.wait(2)
	for name, role in pairs(d.joined or {}) do
		DR.SetCrewMember(name, role, true)
		DR.follows[Made.key(name)] = g.W.myKey -- (their own window has said whose crew it is in, as each hello does)
	end
	for name, state in pairs(d.offers or {}) do DR.offers[Made.key(name)] = { name = name, state = state, at = g.env.GetTime() } end
end

return {
	id = "crew_wizard",
	title = "Your crew",
	side = "driver",
	class = "WARLOCK",
	files = { "UI/Driver/Wizard.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 60 },
	data = function(g)
		local d = g.data or {}
		g.c.crewRule = true -- (the real count of who is missing)
		local ch = g.W.Char()
		ch.wizard, ch.welcomed, ch.drive, ch.driveTab = nil, nil, false, true
		if d.at then
			Made.set(g, d)
			if d.caster then ch.caster = d.caster end
			g.W.Drive.SetOpt("chooseCaster", true)
			return
		end
		g.W.SetAdvanced(false)
		if d.nolock then
			g.W.IsWarlock = function() return false end
			g.W.Drive.IsWarlock = g.W.IsWarlock
		end
		if d.group then group(g, d) end
		local DR = g.W.Drive
		if d.leader then
			DR.CanInvite = function() return false end
			DR.LedByOther = function() return Made.key(d.leader) end
			DR.LeaderOf = function() return Made.key(d.leader), d.leader end
		end
		if d.far then
			DR.Visible, DR.SameMap = function(unit) return unit ~= DR.units[Made.key(d.far)] end, function(unit) return unit ~= DR.units[Made.key(d.far)] end
		end
		if d.noshards then DR.Shards = function() return 0 end end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("wizard", g.data and g.data.at)
	end,
	frame = function(g) return view(g).frame end,
	states = {
		{ id = "alone", title = "nobody in the group", shows = { "You need %d clickers", "Invite friends or your own characters to your group.", "Invite a friend" } },
		{ id = "one", title = "one friend in the group", data = { group = { FRIENDS[2] } }, shows = { "You need %d clicker", "Eve Moss", "Invite a friend" } },
		{ id = "two", title = "two friends in the group: one click and the driver is open", data = { group = FRIENDS },
			shows = { "You're ready to drive!", { "Wuber invites and whispers riders for you.", part = true }, "Dan Pike", "Eve Moss", "Start" } },
		{ id = "leader", title = "two friends in the group, one of them leads it: Start rests", data = { group = FRIENDS, leader = "Dan Pike" },
			shows = { "Riders can't see you", "%s leads the group: only the leader can invite. Ask %s to make you leader.", "Start" } },
		{ id = "far", title = "two friends in the group, one of them far away", data = { group = FRIENDS, far = "Eve Moss" }, shows = { "You need %d clicker", "Not here", "Start" } },
		{ id = "noshards", title = "two friends in the group, no Soul Shards", data = { group = { FRIENDS[2], { "Finn Oakley", "ROGUE" } }, noshards = true },
			shows = { "No Soul Shards on this Warlock", "Drain Soul a mob as it dies to make more.", "Start" } },
		{ id = "asked", title = "what stands under a name: joined, no Wuber, said no, and one who asked for a ride", data = {
			group = { { "Bea Jones", "WARLOCK" }, { "Eve Moss", "MAGE" }, { "Finn Oakley", "ROGUE" }, { "Wolfgangbert", "WARLOCK" } },
			joined = { ["Bea Jones"] = "lock" }, offers = { ["Eve Moss"] = "waiting", ["Wolfgangbert"] = "no" }, asks = "Finn Oakley" },
			after = shown(function(v) return v.people.order[4] end), shows = { "Joined", "Waiting", "Rider?", "Said no" } },
		{ id = "raid", title = "in a raid: one button, for the raid's own summons; it takes along two the driver knows", data = {
			group = { { "Finn Oakley", "ROGUE" }, { "Gus Hill", "MAGE" }, { "Bea Jones", "WARLOCK" }, { "Eve Moss", "MAGE" }, { "Hal Birch", "WARLOCK" } },
			known = { "Bea Jones", "Hal Birch" } },
			words = { folded = 65 }, -- (Spanish; in English it is 60)
			after = shown(function(v) return v.people.order[5] end), shows = { "Raid summons", "Hal Birch", "Summons and clicks", "Add" } },
		{ id = "other", title = "another class with friends: a Warlock is missing", data = { nolock = true, group = { FRIENDS[2], { "Finn Oakley", "ROGUE" } } },
			shows = { "You need a Warlock", "Invite a Warlock to your group.", "Invite a friend" } },
		{ id = "other_alone", title = "another class alone", data = { nolock = true }, shows = { "You need a Warlock", "Invite a friend" } },
		{ id = "other_one", title = "another class with a Warlock friend", data = { nolock = true, group = { FRIENDS[1] } }, shows = { "You need %d clicker", "Dan Pike", "Invite a friend" } },
		{ id = "other_two", title = "another class with a Warlock friend and one more", data = { nolock = true, group = FRIENDS }, shows = { "You're ready to drive!", "Start" } },
		{ id = "who", title = "Advanced: the order, one without Wuber, one not ticked", data = { crew = { BEA, CAL, HAL }, chosen = { "me", "Bea Jones", "Cal Brown" }, at = 3, advanced = true },
			words = { folded = 65 }, -- (Spanish; in English it is 60)
			after = shown(function(v) return v.any end, function(v) return v.summoners.order[4] end),
			shows = { WHO, "Bea Jones", "Cal Brown", "Hal Birch", { "summons first", part = true }, "Tick to summon", "Done" } },
		{ id = "who_any", title = "Advanced: whoever clicks first", data = { crew = { BEA }, chosen = { "me", "Bea Jones" }, at = 3, caster = "-", advanced = true }, shows = { WHO, "Whoever clicks first", "Done" } },
		{ id = "who_nobody", title = "Advanced, another class: no Warlock in the crew", data = { nolock = true, at = 3, advanced = true },
			shows = { WHO, "No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here.", "Done" } },
	},
	allow = {
		{ kind = "missing", state = "alone", locale = "ruRU", key = "^\"Нужно %%d кликеров\" missing$", reason = "for 2 the page has the form Russian uses for two to four" },
	},
}
