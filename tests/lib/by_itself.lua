-- tests/lib/by_itself.lua: what of Wuber's stands on the game's own screen now (3.0.0: nothing opens by itself).
--   local up = assert(loadfile(T.dir .. "/lib/by_itself.lua"))(T)
--   local done = up.begin()       before the world is made: every frame made from now on knows whose code made it; done() at the end
--   local seen = up.watch(c)      from now on; seen.new() -> the names of what came up since, one string ("" = nothing)
-- A frame counts when Wuber made it, it hangs on the game's screen itself (or on nothing) and a player sees it: shown up to its last parent,
-- not see-through, with a picture or words in it. What stood there when the watch began does not count, nor does what moves with it.
local T = ...
local H = T.H
local S = H.state
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)
local M = {}

function M.begin() return E.tag({ Wuber = H.ADDONS.Wuber }) end

local function drawn(c, f)
	for _, o in ipairs(c.frames) do
		if o == f or E.isAncestor(f, o) then
			for _, r in ipairs({ o:GetRegions() }) do
				if H.visible(r) and (r:GetEffectiveAlpha() or 0) > 0.05 then return true end
			end
		end
	end
	return false
end

-- name -> true
function M.up(c)
	local out = {}
	for _, f in ipairs(c.frames) do
		local s = S[f]
		if (s.parent == nil or s.parent == c.env.UIParent) and E.tagOf(f) == "Wuber" and H.visible(f) and drawn(c, f) then
			out[E.nameOf(f)] = true
		end
	end
	return out
end

function M.watch(c, may)
	local was, came = M.up(c), {}
	local w = { came = came }
	function w.look()
		for name in pairs(M.up(c)) do
			if not was[name] and not (may and may[name]) then came[name] = true end
		end
	end
	function w.new()
		w.look()
		local list = {}
		for name in pairs(came) do list[#list + 1] = name end
		table.sort(list)
		return table.concat(list, ", ")
	end
	-- time goes by, and it is looked at every half second
	function w.advance(world, secs)
		for _ = 1, math.ceil(secs * 2) do
			world:advance(0.5)
			w.look()
		end
	end
	return w
end

return M
