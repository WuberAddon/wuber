-- tools/stray.lua: finds what stands where it does not belong (tests/layout/stray.lua says what is looked for).
--   lua5.1 tools/stray.lua                  every declared screen (tests/gallery/screens), each state and width: at rest, scrolled to the
--                                           middle and the end, and after the window was shut. Many minutes: give it parts
--   lua5.1 tools/stray.lua home.,trips.few  these screens or states only
--   lua5.1 tools/stray.lua --walk           the walk through the whole window alone (tests/layout/stray_walk.lua), seconds
--   --all        also what is meant to be so (tests/layout/stray_allow.lua) and why
--   --theme <id> --look <id> --window 1920x1080@1.5 --locale deDE
-- One line a problem: how often, kind, what, where, detail, the first screen it was seen on. A known fault (stray_allow.lua) is named and not counted. Exit 0 clean, 1 problems, 2 could not run.
local HERE = (arg and arg[0] or "tools/stray.lua"):gsub("\\", "/")
local root = HERE:match("^(.*)/tools/[^/]*$") or "."
package.path = root .. "/tests/?.lua;" .. package.path
local sel, opt, i = {}, {}, 1
while arg[i] do
	local a = arg[i]
	if a == "--all" or a == "--walk" then opt[a:sub(3)] = true
	elseif a:sub(1, 2) == "--" then opt[a:sub(3)] = arg[i + 1] i = i + 1
	else for x in a:gmatch("[^,]+") do sel[#sel + 1] = x end end
	i = i + 1
end
arg = { [0] = root .. "/tests/run.lua" }
local H = require("harness")
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
local Stray = assert(loadfile(root .. "/tests/layout/stray.lua"))(H, E)
local Allow = dofile(root .. "/tests/layout/stray_allow.lua")

local found, order, looks, bad = {}, {}, 0, 0
local function note(where, hits)
	for _, h in ipairs(hits) do
		local why, known = Allow.why(h, where)
		if not why or known or opt.all then
			local k = h.kind .. "\t" .. h.key
			if not found[k] then found[k] = { h = h, n = 0, where = where, why = why and (known and "known: " or "allowed: ") .. why }
				order[#order + 1] = k
				if not why then bad = bad + 1 end
			end
			found[k].n = found[k].n + 1
		end
	end
end

local broken = {}
if opt.walk then
	broken = assert(loadfile(root .. "/tests/layout/stray_walk.lua"))(H, E, Stray, root).run(note)
else
	local Run = assert(loadfile(root .. "/tests/layout/run.lua"))(H, E, root)
	local declared, own = {}, nil
	for _, s in ipairs(Run.Declared.shots()) do if #sel == 0 or Run.wanted(sel, s) then declared[#declared + 1] = "=" .. s.id end end
	-- the run opens each screen as a player does (tests/gallery/stage.lua) and asks for its problems: here it gets ours
	local stage = Run.Stage.run
	Run.Stage.run = function(shot, view, ...) own = shot.id .. "/" .. view return stage(shot, view, ...) end
	E.check = function(c)
		looks = looks + 1
		local w = c.world
		note(own, Stray.judge(c))
		local where = own
		for _, at in ipairs({ 0.5, 1 }) do
			local moved
			for _, f in ipairs(c.frames) do
				local far = H.visible(f) and type(rawget(f, "ScrollTo")) == "function" and tonumber(rawget(f, "max")) or 0
				if far > 0 then f:ScrollTo(far * at, true) moved = true end
			end
			if moved then w:advance(0.4) note(where .. ", scrolled", Stray.judge(c)) end
		end
		local UI = c.W and c.W.UI
		if UI and UI.IsShown and UI.IsShown() then
			UI.Toggle(false)
			w:advance(1)
			note(where .. ", shut", Stray.judge(c))
		end
		return {}, { texts = {}, boxes = {}, controls = {} }, nil, {}
	end
	local cw, ch, cs = tostring(opt.window or "1920x1080@1"):match("^(%d+)x(%d+)@([%d.]+)$")
	local res = Run.config({ w = tonumber(cw), h = tonumber(ch), ui = 1, scale = tonumber(cs) }, { screens = declared, release = true, locale = opt.locale,
		themes = opt.theme and { opt.theme } or nil, looks = opt.look and { opt.look } or nil })
	broken = {}
	for _, l in ipairs({ res.broken, res.errors }) do for _, b in ipairs(l) do broken[#broken + 1] = b end end
end
table.sort(order)
for _, k in ipairs(order) do
	local f = found[k]
	print(("%d\t%s\t%s\t%s\t%s%s"):format(f.n, f.h.kind, f.h.what, f.h.detail, f.where, f.why and "\t" .. f.why or ""))
end
for _, b in ipairs(broken) do print("could not run: " .. tostring(b)) end
print(("stray: %d screens looked at, %d problems%s"):format(looks, bad, #broken > 0 and ", " .. #broken .. " could not run" or ""))
os.exit(#broken > 0 and 2 or bad > 0 and 1 or 0)
