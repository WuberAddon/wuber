-- fga f (a global defined twice): UnitGUID and UnitIsPlayer were each built twice for a client, once in tests/harness.lua and once in
-- tests/lib/fakes8.lua; the later one won, so the secret-GUID mode (client.secrets.guid) and the NPC answer lived in different copies.
-- One definition each now: a secret GUID is secret, an NPC is not a player and has a Creature GUID.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H

local function count(path, name)
	local fh = io.open(path, "rb")
	if not fh then return 0 end
	local text = fh:read("*a")
	fh:close()
	local n = 0
	for line in (text .. "\n"):gmatch("(.-)\r?\n") do
		if not line:match("^%s*%-%-") and line:match("[%w_]+%." .. name .. "%s*=[^=]") then n = n + 1 end
	end
	return n
end

local function assignments(name)
	local total, where = 0, {}
	local paths = { T.dir .. "/harness.lua" }
	for _, p in ipairs(H.listFiles(T.dir .. "/lib", "lua")) do paths[#paths + 1] = p end
	for _, p in ipairs(paths) do
		local n = count(p, name)
		if n > 0 then total = total + n where[#where + 1] = p:match("([^/\\]+)$") .. " x" .. n end
	end
	return total, table.concat(where, ", ")
end

-- failed before: UnitGUID answered a plain string in secret mode (the fakes8 copy had no secret branch and was built last)
test("fga f guid: a client in secret-GUID mode gets a secret from UnitGUID", function()
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "MAGE", addons = { "Wuber" } })
	local env = c.env
	eq(env.issecretvalue(env.UnitGUID("player")), false, "control: a plain client gets a plain GUID")
	c.secrets.guid = true
	ok(env.issecretvalue(env.UnitGUID("player")), "secret mode: UnitGUID is a secret value")
end)

-- failed before: the harness copy said every unit is a player; only the later copy knew better
test("fga f guid: an NPC is not a player and has a Creature GUID, a player has a Player GUID", function()
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "MAGE", addons = { "Wuber" } })
	local boar = w:addNpc("Angry Boar", { spot = "Orgrimmar" })
	c.player.target = boar
	local env = c.env
	eq(env.UnitIsPlayer("player"), true, "the player")
	ok(tostring(env.UnitGUID("player")):find("^Player%-"), "a Player GUID")
	ok(env.UnitExists("target"), "control: the NPC is the target")
	eq(env.UnitIsPlayer("target"), false, "the NPC is no player")
	ok(tostring(env.UnitGUID("target")):find("^Creature%-"), "a Creature GUID")
end)

-- failed before: both names were assigned in harness.lua and in lib/fakes8.lua
test("fga f guid: UnitGUID and UnitIsPlayer are each defined once for a client", function()
	for _, name in ipairs({ "UnitGUID", "UnitIsPlayer" }) do
		local n, where = assignments(name)
		eq(n, 1, name .. " assigned " .. n .. " times (" .. where .. ")")
	end
end)
