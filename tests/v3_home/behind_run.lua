-- Looks at declared screens (tests/gallery/screens) for a portal that is drawn over, or shines through, what a player reads or presses:
--   lua5.1 tests/v3_home/behind_run.lua home. trips. [--looks mix,glass|all] [--themes classic,daylight] [--on 1920x1080@1] [--root <another tree>] [--few 6]
-- Without a screen: every screen drawn by a file that calls W.FX.Portal; --few N: of each only N states, spread over its list. A line for each find; the last line says how many shots, with how
-- many portals on screen, and how many finds. Exit code 1: there are finds, or a screen could not run.
local here = arg[0]:gsub("\\", "/"):match("^(.*)/tests/v3_home/") or "."
local o = { screens = {}, on = "1920x1080@1", root = here }
do
	local i = 1
	while arg[i] do
		local key = arg[i]:match("^%-%-(%a+)$")
		if key then o[key], i = arg[i + 1], i + 2 else o.screens[#o.screens + 1], i = arg[i], i + 1 end
	end
end
local root = o.root:gsub("\\", "/")
local shell = arg
arg = { [0] = root .. "/tests/run.lua" }
package.path = root .. "/tests/?.lua;" .. package.path
local H = require("harness")
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
local Behind = dofile(here .. "/tests/v3_home/behind.lua")
local Run = assert(loadfile(root .. "/tests/layout/run.lua"))(H, E, root)
arg = shell

local function list(text) local out = {} for x in tostring(text):gmatch("[^,]+") do out[#out + 1] = x end return #out > 0 and out or nil end
local looks, themes = o.looks and (o.looks == "all" and { "mix", "phone", "glass", "slab" } or list(o.looks)), o.themes and list(o.themes)

-- the screens a portal's callers draw
local function callers()
	local out, seen = {}, {}
	for _, d in ipairs(Run.Declared.list()) do
		for _, file in ipairs(d.files or {}) do
			local f = io.open(root .. "/Wuber/" .. file, "r")
			local text = f and f:read("*a") or ""
			if f then f:close() end
			if text:find("FX%.Portal%(") and not seen[d.id] then seen[d.id] = true out[#out + 1] = d.id .. "." end
		end
	end
	return out
end
local screens = #o.screens > 0 and o.screens or callers()
if tonumber(o.few) then
	local few, of = {}, {}
	for _, shot in ipairs(Run.Declared.shots()) do
		local id = shot.id:match("^(.-%.)")
		for _, x in ipairs(screens) do if x == id then of[id] = of[id] or {} of[id][#of[id] + 1] = "=" .. shot.id end end
	end
	for _, id in ipairs(screens) do
		local all, n = of[id] or {}, tonumber(o.few)
		for i = 1, math.min(n, #all) do few[#few + 1] = all[#all <= n and i or 1 + math.floor((i - 1) * (#all - 1) / math.max(1, n - 1))] end
	end
	screens = few
end

local shots, with, finds, seen = 0, 0, 0, {}
E.check = function(c) -- (this look only: the layout check has its own run)
	shots = shots + 1
	local n = #Behind.portals(H, E, c)
	if n > 0 then with = with + 1 end
	local hits = Behind.hits(H, E, c)
	return hits, {}, 0, {}
end
local w, h, scale = o.on:match("^(%d+)x(%d+)@([%d%.]+)$")
local res = Run.config({ w = tonumber(w), h = tonumber(h), ui = 1, scale = tonumber(scale) }, { screens = screens, looks = looks, themes = themes })
for _, x in ipairs(res.hits) do
	if x.kind == "behind" then
		finds = finds + 1
		local line = table.concat({ x.shot, x.look or "", x.theme or "", x.what, x.detail }, " | ")
		if not seen[line] then seen[line] = true print("BEHIND " .. line) end
	end
end
for _, b in ipairs(res.broken) do print("BROKEN " .. tostring(b)) end
print(("behind: %s: %d shots, %d with a portal, %d finds, %d broken"):format(#screens > 12 and #screens .. " screens" or table.concat(screens, " "), shots, with, finds, #res.broken))
os.exit((finds > 0 or #res.broken > 0) and 1 or 0)
