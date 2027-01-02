-- The Drive tab: selling summons (drive), the crew on call with riders waiting (oncall), the raid (raid)
local S = assert(loadfile("tests/v3_slots_console/scene.lua"))()
local function rider(g, name, state, ago, more)
	local r = S.rider(name, state, { at = g.env.GetTime() - ago, price = 15000 })
	for k, v in pairs(more or {}) do r[k] = v end
	return r
end
local function raider(g, name, class, zone, ago) return S.raider(name, { class = class, zone = zone, state = "queued", tries = 0, asked = g.env.GetTime() - ago, at = g.env.GetTime() - ago }) end
return {
	id = "web_drive", title = "Drive", side = "driver", spot = "Undercity", files = { "UI/Driver/Console.lua" }, parent = "window", views = { "folded" },
	data = function(g)
		local W, d = g.W, g.data
		local DR, D = W.Drive, W.Driver
		if d.raid then
			local q = {}
			for i, r in ipairs({ { "Ray Ash", "ROGUE", "Orgrimmar", 64 }, { "Dru Moss", "DRUID", "Tanaris", 52 }, { "Lea Dorn", "PRIEST", "Undercity", 41 }, { "Finn Oak", "HUNTER", "Ratchet", 33 },
				{ "Gus Hill", "WARRIOR", "Orgrimmar", 25 }, { "Eve Night", "MAGE", "Thunder Bluff", 12 } }) do q[i] = raider(g, r[1], r[2], r[3], r[4]) end
			d.raid.queue = q
		end
		if d.next then d.next = rider(g, "Dan Miller", "joined", 75, { app = true }) end
		S.data(g)
		if d.queue then
			local list = {}
			if d.next then list[1] = d.next end
			for _, q in ipairs(d.queue) do list[#list + 1] = rider(g, q[1], q[2], q[3], { app = true }) end
			for i, r in ipairs(list) do r.order = i DR.customers[r.key] = r end
			DR.Sorted = function() return list end
			DR.SyncRoster = function() end
		end
		D.ReachState = function() return { level = "ok", key = "ok", line = W.L["Riders can see you"], todo = "", more = 0 } end
		W.Mod("UI.Driver.State").RidersHere = function() return true end
		if d.oncall then
			DR.CrewOnCall, DR.CrewParked = function() return true end, function() return false end
			DR.AutoPauseReason = function() return nil end
			D.ReachState = function() return nil end
			DR.Crew = function() return { { name = W.Me(), key = W.myKey, role = "lock", app = true, here = true, shards = 14, me = true }, { name = "Nia Walker", key = "nia walker", role = "helper", app = true, here = false }, { name = "Bob Stone", key = "bob stone", role = "helper", app = true, here = false } } end
		end
	end,
	open = function(g) S.open(g) g.c:moveMouse(0, 0) g.wait(1) end,
	frame = S.frame,
	states = {
		{ id = "drive", data = { price = 15000, next = true, queue = { { "Eve Night", "invited", 50 }, { "Gus Hill", "queued", 31 } }, plan = { title = "Summon %s", who = { "Dan" }, sub = "", color = "go" } }, shows = { "Stop driving" } },
		{ id = "oncall", data = { price = 15000, oncall = true, today = { 9, 145000 }, queue = { { "Dan Miller", "joined", 50 }, { "Eve Night", "invited", 31 }, { "Gus Hill", "queued", 12 } },
			plan = { title = "%s is in the group", who = { "Dan" }, sub = "Crew on call: invite Nia Walker, Bob Stone when a rider is waiting.", color = "wait" } }, shows = { "Stop driving" } },
		{ id = "raid", data = { dest = "Blackrock Mountain", raid = { run = true, tonight = 9, away = {}, locks = {
			{ name = "Pip Rider", key = "pip rider", role = "lock", app = true, here = true, shards = 14 }, { name = "Nia Walker", key = "nia walker", role = "lock", app = true, here = true, shards = 11 } } },
			plan = { title = "Summon %s", who = { "Ray" }, sub = "", color = "go" } }, shows = { "Running" } },
	},
}
