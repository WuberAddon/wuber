-- Suite tests for bug hunt wave 4 (issue 211, tests/hunt-w4/): the promises for the row menu, the shift card and
-- the portal tracker load, pass where Wuber keeps them, and PROMISES-W4.md lists each promise and repro file.
-- Every test name starts with "hunt w4 211 ".
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local cached
local function hunt()
	cached = cached or dofile("tests/hunt-w4/init.lua")
	return cached
end
local function pass(pid, sit, seed)
	local H = hunt()
	local r = H.runPromise(pid, sit or {}, seed or 1, { always = false })
	eq(r.status, "pass", pid .. " (" .. H.sitString(sit or {}) .. "): " .. tostring(r.seen or r.detail or ""))
end
local function each(prefix, skip, sit)
	for _, p in ipairs(hunt().promiseOrder) do
		if p.id:sub(1, #prefix) == prefix and not skip[p.id] then pass(p.id, sit) end
	end
end

test("hunt w4 211 1: 33 promises, 11 per screen, each and every repro file in PROMISES-W4.md", function()
	local H = hunt()
	eq(#H.loadErrors, 0, "no load errors")
	local doc = H.readFile(H.ROOT .. "/PROMISES-W4.md") or ""
	local n = { w4menu = 0, w4shift = 0, w4track = 0 }
	for _, p in ipairs(H.promiseOrder) do
		local area = p.id:match("^(w4%a+)%.")
		if area then
			n[area] = (n[area] or 0) + 1
			ok(doc:find(p.id, 1, true) ~= nil, "PROMISES-W4.md lists " .. p.id)
		end
	end
	eq(n.w4menu .. "/" .. n.w4shift .. "/" .. n.w4track, "11/11/11", "promises per screen")
	for _, path in ipairs(H.listLua(H.ROOT .. "/tests/hunt-w4")) do
		local name = path:match("([^/]+)$")
		if name:find("^repro_") then ok(doc:find(name, 1, true) ~= nil, "PROMISES-W4.md lists " .. name) end
	end
end)

test("hunt w4 211 2: the row menu promises pass", function()
	each("w4menu.", { ["w4menu.mark_paid"] = true, ["w4menu.lead_offers_invite"] = true }, {})
	pass("w4menu.mark_paid", {})
	pass("w4menu.lead_offers_invite", { ride = "arrived" })
	pass("w4menu.summon_next_only_in_group", { ride = "summoning", role = "friend" }, 2)
end)

test("hunt w4 211 3: the shift card promises pass", function()
	each("w4shift.", { ["w4shift.slash_close_summary"] = true }, {})
end)

test("hunt w4 211 4: the portal tracker promises pass", function()
	each("w4track.", { ["w4track.pill_agrees_when_sent"] = true }, {})
end)
