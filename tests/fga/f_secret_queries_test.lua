-- fga f (a global defined twice): canaccessvalue was built in tests/harness.lua (not rawequal(v, SECRET)) and again in
-- tests/lib/fake_lfglist.lua (v ~= SECRET). Same answer today; one spelling changes and they part. One definition now, and the four
-- secret questions (issecretvalue, canaccessvalue, issecrettable, canaccesstable) agree with each other.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H

local NAMES = { "issecretvalue", "canaccessvalue", "issecrettable", "canaccesstable" }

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

-- failed before: canaccessvalue was assigned in harness.lua and in lib/fake_lfglist.lua
test("fga f secret queries: each of the four is defined once for a client", function()
	local paths = { T.dir .. "/harness.lua" }
	for _, p in ipairs(H.listFiles(T.dir .. "/lib", "lua")) do paths[#paths + 1] = p end
	for _, name in ipairs(NAMES) do
		local total, where = 0, {}
		for _, p in ipairs(paths) do
			local n = count(p, name)
			if n > 0 then total = total + n where[#where + 1] = p:match("([^/\\]+)$") .. " x" .. n end
		end
		eq(total, 1, name .. " assigned " .. total .. " times (" .. table.concat(where, ", ") .. ")")
	end
end)

test("fga f secret queries: canaccessvalue is the opposite of issecretvalue for a secret, a plain value and nil", function()
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "MAGE", addons = { "Wuber" } })
	local env = c.env
	for _, v in ipairs({ H.SECRET, "text", 5, true, false }) do
		eq(env.canaccessvalue(v), not env.issecretvalue(v), "canaccessvalue vs issecretvalue for " .. type(v))
	end
	eq(env.canaccessvalue(nil), true, "nil is accessible")
	eq(env.issecretvalue(nil), false, "nil is not secret")
	eq(env.canaccesstable({}), true, "a table is accessible")
	eq(env.issecrettable({}), false, "a table is not secret")
end)
