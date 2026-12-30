-- A portal finished after the caster's /reload, with one player on the version before (a rider, or the other Warlock): the same as
-- with everybody on this one (tests/v300/summon_went_out_test.lua). Needs the released version, so not every copy can run it.
local T = ...
local test = T.test
local G = dofile(T.dir .. "/lib/went_out.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local BEFORE = "v2.9.12"

-- fn(world); old: { [name] = true } who run the version before. While they do, the fake game must know their files as an addon's
-- (tests/lib/twin.lua, withOld), and must not look for their pictures.
local H = T.H
local function play(old, fn)
	if not old then return fn(T.newWorld()) end
	local dir, why = release(BEFORE)
	if not dir then print("SKIP v2912 summon went out, " .. BEFORE .. ": " .. tostring(why)) return end
	local w = T.newWorld()
	local add, before, check = w.addClient, H.ADDONS.WuberBefore, H.checkFile
	w.addClient = function(self, name, o)
		local own = {}
		for k, v in pairs(o or {}) do own[k] = v end
		if old[name] then own.addonDirs = { Wuber = dir } end
		return add(self, name, own)
	end
	H.ADDONS.WuberBefore = dir
	H.checkFile = function(client, ...)
		if client.addonDirs and client.addonDirs.Wuber == dir then return true end
		return check(client, ...)
	end
	local good, err = xpcall(function() fn(w) end, function(e) return type(e) == "string" and debug.traceback(e, 2) or e end)
	H.ADDONS.WuberBefore, H.checkFile = before, check
	if not good then error(err, 0) end
end

for _, case in ipairs({ { "a rider", G.P.RIDER }, { "the other Warlock", G.P.SECOND } }) do
	for _, late in ipairs({ 0, 1, 4 }) do
		test(("v2912 summon went out: a /reload in it, the portal is done %d s later (%s with %s): said once, paid once"):format(late, case[1], BEFORE), function()
			play({ [case[2]] = true }, function(w)
				G.reloadedSummon(w, late)
				T.clean(w)
			end)
		end)
	end
end
