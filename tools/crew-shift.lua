-- tools/crew-shift.lua: plays made-up shifts of a crew (tests/lib/crew_shift.lua) and prints one line each, then the broken promises.
--   lua5.1 tools/crew-shift.lua [--seeds 1-5] [--games both,refused,ends] [--soon 0,1] [--locks 2] [--clickers 2] [--riders 6]
--                               [--next 0|1] [--faults 0|1] [--heard 0|1] [--caster -] [--steady 600] [--addon-dir <folder>] [--tsv]
-- The seconds in it are made up (see the library): they compare two versions, they do not predict the game.
local here = (arg and arg[0] or "tools/crew-shift.lua"):gsub("\\", "/")
local root = here:match("^(.*)/tools/[^/]*$") or "."
local o = { seeds = "1-5", games = "both,refused,ends", soon = "0,1", locks = "2", clickers = "2", riders = "6", next = "1", faults = "1", heard = "0" }
local i = 1
while arg[i] do
	local k = arg[i]:match("^%-%-(.+)$")
	if k == "help" or not k then
		for line in io.lines(here) do if not line:find("^%-%-") then break end print((line:gsub("^%-%- ?", ""))) end
		os.exit(k and 0 or 2)
	elseif k == "tsv" then o.tsv = true
	else i = i + 1 o[k] = arg[i] or error("a value is missing after --" .. k) end
	i = i + 1
end
package.path = root .. "/tests/?.lua;" .. package.path
arg[0] = root .. "/tests/run.lua" -- the harness finds the repository from the running script's path
local H = require("harness")
if o["addon-dir"] then H.ADDONS.Wuber = o["addon-dir"] end
local Shift = dofile(root .. "/tests/lib/crew_shift.lua")(H)
local function list(v) local t = {} for x in tostring(v):gmatch("[^,]+") do t[#t + 1] = x end return t end
local a, b = o.seeds:match("^(%d+)%-(%d+)$")
local bad, runs, kinds = 0, 0, {}
for _, game in ipairs(list(o.games)) do
	for _, soon in ipairs(list(o.soon)) do
		for seed = tonumber(a or o.seeds), tonumber(b or o.seeds) do
			local s = Shift.run({ seed = seed, game = game, soon = soon == "1", locks = tonumber(o.locks), clickers = tonumber(o.clickers), riders = tonumber(o.riders),
				next = o.next == "1", faults = o.faults == "1", heard = o.heard == "1", caster = o.caster, steady = o.steady ~= nil, limit = tonumber(o.steady), every = tonumber(o.every) })
			runs = runs + 1
			if o.tsv then
				print(table.concat({ "TSV", game, soon, o.locks, o.clickers, o.next, seed, #s.served, #s.summons, ("%.1f"):format(s.secs), #s.problems, s.refusedCasts, s.endedPortals, ("%.0f"):format(s.waited) }, "\t"))
			else print(Shift.line(s)) end
			if #s.problems > 0 then
				bad = bad + 1
				print("   " .. Shift.problemText(s):gsub("\n", "\n   "))
				local seen = {}
				for _, p in ipairs(s.problems) do if not seen[p.what] then seen[p.what] = true kinds[p.what] = (kinds[p.what] or 0) + 1 end end
			end
			H.release()
			collectgarbage()
		end
	end
end
print(("%d shifts, %d with a broken promise"):format(runs, bad))
local names = {}
for k in pairs(kinds) do names[#names + 1] = k end
table.sort(names)
for _, k in ipairs(names) do print(("  %4d  %s"):format(kinds[k], k)) end
os.exit(bad == 0 and 0 or 1)
