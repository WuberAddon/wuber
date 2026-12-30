-- Driver: raid summons on the Drive tab (UI/Driver/Raid.lua, its row in UI/Driver/Console.lua): Start or Close, Pause and Warlocks, the
-- Warlocks who summon, the raiders who asked, who is not here. Inventory driver-tools 6 and 7.
local S = assert(loadfile("tests/v3_slots_console/scene.lua"))()
local FOLDED = { "folded" }
local LOCKS = {
	{ name = "Pip Rider", key = "pip rider", role = "lock", app = true, here = true, shards = 14 },
	{ name = "Mia Runner", key = "mia runner", role = "lock", app = true, here = true, shards = 3 },
	{ name = "Old Zed", key = "old zed", role = "lock", app = false, here = true },
}
local function raider(name, zone, class) return S.raider(name, { zone = zone, class = class }) end
local QUEUE = { raider("Ray Ash", "Orgrimmar", "ROGUE"), raider("Dru Moss", "Tanaris", "DRUID"), raider("Lea Dorn", "Ironforge", "PRIEST") }
local LONG = {}
for i = 1, 12 do LONG[i] = raider("Raider R" .. string.char(96 + i), "Orgrimmar") end
local AWAY = { raider("Bo Green", "Orgrimmar"), raider("Cy Hill", "Darnassus", "HUNTER") }
local NOBODY = { title = "Raid summons - nobody waiting", sub = "", color = "off" }
local function running(more)
	local r = { run = true, locks = LOCKS, queue = QUEUE, away = AWAY, tonight = 9 }
	for k, v in pairs(more or {}) do r[k] = v end
	return { raid = r, plan = { title = "Summon %s", who = { "Ray" }, sub = "", color = "go" } }
end

return {
	id = "slots_raid",
	title = "Drive tab: raid summons",
	side = "driver",
	spot = "Blackrock Mountain",
	files = { "UI/Driver/Raid.lua", "UI/Driver/Console.lua", "UI/Driver/State.lua" },
	parent = "window",
	words = { folded = 130, unfolded = 190 },
	data = S.data,
	open = S.open,
	frame = S.frame,
	states = {
		{ id = "stopped", title = "stopped, Warlocks picked", data = { raid = { locks = LOCKS, away = AWAY }, plan = NOBODY },
			shows = { "Stopped", "Start", "Pause", "Warlocks" } },
		{ id = "no_lead", title = "neither lead nor assist", views = FOLDED, data = { raid = { lead = false, locks = LOCKS }, plan = NOBODY }, shows = { "Stopped", "Start", "Warlocks" } },
		{ id = "no_locks", title = "running, nobody picked to summon", views = FOLDED, data = { raid = { run = true, locks = {} }, plan = NOBODY }, shows = { "Running", "Stop", "Warlocks" } },
		{ id = "empty", title = "running, nobody asked", data = { raid = { run = true, locks = LOCKS, away = AWAY, tonight = 4 }, plan = NOBODY },
			shows = { "Running", "Stop", "Pause", "Warlocks", { "Raiders", part = true, anywhere = true } } },
		{ id = "queue", title = "three raiders asked", data = running(), shows = { "Running", { "Summon %s", anywhere = true }, "Stop", "Pause", "Warlocks", { "Raiders", part = true, anywhere = true } } },
		{ id = "long", title = "twelve raiders asked", data = running({ queue = LONG }), shows = { "Running", "Stop", "Pause", "Warlocks", { "Raiders", part = true, anywhere = true } } },
		{ id = "paused", title = "a short break", data = running({ paused = true }), shows = { "Paused", "Stop", "Resume", "Warlocks" } },
		{ id = "fight", title = "in a fight", views = FOLDED, data = running(), after = S.fight, shows = { "In combat", { "Paused during combat", anywhere = true }, "Stop", "Pause", "Warlocks" } },
	},
	allow = {
		{ kind = "clipped", state = "queue,paused", locale = "enUS,ruRU,koKR,zhCN,zhTW", words = { "Old Zed" }, reason = "the last Warlock crosses the lower edge of the side pane, which scrolls" },
		{ kind = "clipped", state = "long", locale = "deDE,frFR,esES,esMX,ptBR", words = { "asked for a summon" }, reason = "the row at the lower edge of the side pane, which scrolls" },
	},
}
