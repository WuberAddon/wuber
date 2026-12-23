-- Driver: what the Drive tab's page tells its driver above the riders (UI/Driver/Draw.lua): what is missing, who left, one-time
-- offers and short lines.
local S = dofile("tests/v3_consolebody/scene.lua")
local FOLDED = { "folded" }
local function fix(label) return { label = label, run = function() end } end
local function L(g, key) return g.W.L[key] end
-- (the engine gives its lines translated: so do these)
local function ready(lines)
	return function(g)
		local out = {}
		for i, l in ipairs(lines) do
			local fixes = {}
			for j, label in ipairs(l.fixes or {}) do fixes[j] = fix(L(g, label)) end
			out[i] = { ok = false, text = L(g, l[1]), fix = fixes[1], fixes = #fixes > 1 and fixes or nil }
		end
		return out
	end
end
local function data(g)
	if g.data and g.data.lines then g.data.ready = ready(g.data.lines)(g) end
	S.data(g)
end
local LEFT = { { key = "cal", name = "Cal Rider", at = 0, why = "left" }, { key = "dan", name = "Dan Hill", at = 0, why = "declined" } }
local OWES = { { key = "tom", name = "Tom Marsh", due = 20000 } }

return {
	id = "consolebody_cards",
	title = "Drive tab: what needs the driver",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Draw.lua" },
	parent = "window",
	views = FOLDED,
	words = { folded = 190 },
	data = data,
	open = S.open,
	frame = S.console,
	states = {
		{ id = "ready_one", title = "one thing missing", data = { closed = true, lines = { { "Choose who summons", fixes = { "Choose" } } } }, shows = { "Choose who summons" } },
		{ id = "ready_many", title = "several things, two ways out", data = { closed = true, wizard = false, lines = {
			{ "Your old summoning addon is still on: it drives until you switch it off." },
			{ "You lead the group: only the leader can invite riders.", fixes = { "Choose", "Crew" } } } }, shows = { "Your crew isn't set up yet" } },
		{ id = "ready_raid", title = "raid mode, no lead and nobody picked", data = { closed = true, raid = true, lead = false, noLock = true }, shows = { "You need lead or assist" } },
		{ id = "owing", title = "a rider left without paying", data = { owing = OWES }, shows = { "Left after the summon", "Block", "Dismiss" } },
		{ id = "left", title = "two riders left before the summon", data = { left = LEFT }, shows = { "Left before the summon", "Block", "Dismiss" } },
		{ id = "raid_card", title = "the raid is in, open to everyone?", data = { closed = true, raidCard = true }, shows = { "Raid summons are done. Open to everyone for 15 minutes?", "Open for 15 minutes", "Not now" } },
		{ id = "hour", title = "WUBER HOUR today", data = { hour = true }, shows = { "WUBER HOUR at 4:20", "Join today", "Not today" } },
		{ id = "danger", title = "enemy players near", data = { danger = { 1, 60 }, streak = { 4, true }, shift = 25 }, shows = { "Danger nearby · riders are warned" } },
		{ id = "danger_fight", title = "a fight, the streak still open", data = { danger = { 2, 120 }, streak = { 4, false } }, shows = { "Danger nearby · riders are warned" } },
		{ id = "lines", title = "a good evening", data = { streak = { 12, true }, shift = 25, praise = "That's your 25th rider tonight.", pioneer = 7 }, shows = { "Pioneer Driver No. %d" } },
		{ id = "chosen", title = "listed where he stands, not where he chose", data = { chosen = "Orgrimmar" }, shows = { "You're listed where you stand: go to %s to be listed there" } },
		{ id = "note", title = "closed, not on the channel", data = { closed = true, note = "Wuber isn't on its channel. It keeps trying; whispers still work." }, shows = { "Wuber isn't on its channel. It keeps trying; whispers still work." } },
		{ id = "finder", title = "Group Finder, not listed", data = { finder = "open" }, shows = { "Riders" } },
		{ id = "finder_listed", title = "Group Finder, listed", data = { finder = "listed" }, shows = { "Riders" } },
		{ id = "finder_still", title = "Group Finder, closed but still listed", data = { closed = true, finder = "still" }, shows = { "Riders" } },
		{ id = "join", title = "an invitation to the community", data = { join = true, see = "comm" }, shows = { "Join the Wuber community", "Join" } },
		{ id = "join_failed", title = "the invitation could not be taken", data = { join = "fails", see = "comm" }, after = function(g)
			g.click(g.W.Driver.ui.console.comm.join)
			g.wait(1)
		end, shows = { "Open Guild & Communities (J) to accept" } },
		{ id = "hint", title = "the community's quiet line", data = { hint = true, see = "commHint" }, shows = { "Tip: join the Wuber community for more visibility" } },
	},
}
