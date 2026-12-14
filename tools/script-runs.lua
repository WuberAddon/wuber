-- tools/script-runs.lua: what Wuber's costliest single script runs cost in the fake game.
--
--   lua5.1 tools/script-runs.lua [--addon <dir>] [--budget]     (from the repo or a worktree)
--
-- The game stops a script that runs too long in one go ("script ran too long"). This plays the player paths of
-- tests/speed/runs.lua (login, the window's opens and closes, every tab and page, list redraws, bursts of whispers and
-- public chat, toasts, the search for a place clear of the action bars) and prints, for each, its costliest single run:
-- addon instructions, widget calls, widgets made (tests/lib/runmeter.lua), its budget and how much of it is used.
-- Counters only, no clock: the same numbers on every machine. --addon <dir> measures another copy of the addon (the
-- folder must be named Wuber); --budget prints a Runs.BUDGET table at one and a half times the measured numbers.
local here = (arg and arg[0] or "tools/script-runs.lua"):gsub("\\", "/"):match("^(.*)/[^/]*$") or "."
local root = here .. "/.."
local addonDir, budget
do
	local i = 1
	while arg[i] do
		if arg[i] == "--addon" then addonDir = arg[i + 1] i = i + 1
		elseif arg[i] == "--budget" then budget = true
		elseif arg[i] == "--help" or arg[i] == "-h" then print("usage: lua5.1 tools/script-runs.lua [--addon <dir>] [--budget]") os.exit(0)
		end
		i = i + 1
	end
end
package.path = root .. "/tests/?.lua;" .. package.path
arg[0] = root .. "/tests/run.lua" -- the harness finds the repository from the running script's path
local H = require("harness")
if addonDir then H.ADDONS.Wuber = (addonDir:gsub("\\", "/"):gsub("/+$", "")) end
local M = dofile(root .. "/tests/lib/runmeter.lua")(H)
if not M.ok then io.stderr:write("script-runs: the harness's widget classes were not found\n") os.exit(2) end
local Runs = dofile(root .. "/tests/speed/runs.lua")
local out = Runs.play(H, M)

local function up(n, step) return math.ceil(n * 1.5 / step) * step end
if budget then
	print("Runs.BUDGET = {")
	for _, p in ipairs(out) do
		print(("\t%s = { ops = %d, api = %d, new = %d },"):format(p.id, math.max(100000, up(p.r.ops, 50000)), math.max(500, up(p.r.api, 500)), math.max(20, up(p.r.new, 50))))
	end
	print("}")
	os.exit(0)
end
print("the costliest single script run of each path (tests/speed/runs.lua); used = the largest share of its budget")
print(("| %-16s | %10s | %7s | %5s | %7s | %5s | %s"):format("path", "ops", "api", "new", "cost", "used", "what (the run)"))
local over = 0
for _, p in ipairs(out) do
	local r, b = p.r, Runs.BUDGET[p.id]
	local used = "-"
	if b then
		local u = math.max(r.ops / math.max(1, b.ops), r.api / math.max(1, b.api), r.new / math.max(1, b.new))
		used = ("%d%%"):format(math.floor(u * 100 + 0.5))
		if u > 1 then over = over + 1 end
	end
	print(("| %-16s | %10d | %7d | %5d | %7.0f | %5s | %s (%s)"):format(p.id, r.ops, r.api, r.new, r.cost, used, p.label, tostring(r.where)))
end
print(("errors in the fake game: %d; paths over their budget: %d"):format(out.errors or 0, over))
os.exit((over > 0 or (out.errors or 0) > 0) and 1 or 0)
