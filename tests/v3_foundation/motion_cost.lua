-- tests/v3_foundation/motion_cost.lua: counts what the moving parts ask of the game, frame by frame (used by the tests of the
-- motion part beside it; not a test itself).
--   local C = dofile(T.dir .. "/v3_foundation/motion_cost.lua")(H)
--   local m = C.run(world, client, seconds, fps, fast) -- plays the seconds and gives, per frame:
--       m.calls   calls to the game's frames, pictures and texts (everything Wuber says to a widget)
--       m.steps   Lua steps taken in Wuber's own files
--                 (every step is looked at; fast: every 97th, for a whole window)
--       m.kb      memory Wuber leaves behind, KB in the whole run (the fake game's own is kept out)
--       m.names   method -> calls in the whole run
--   C.scripts(client, "part/of/a/path") -> how many frame scripts run now (all, or those from that file)
return function(H)
	local S = H.state
	local C = {}

	function C.run(w, c, seconds, fps, fast)
		fps = fps or 60
		local n, names = 0, {}
		local saved = {}
		for _, class in pairs(H.classes) do
			for name, fn in pairs(class) do
				if type(fn) == "function" and type(name) == "string" and name:find("^%u") then
					saved[#saved + 1] = { class, name, fn }
				end
			end
		end
		for _, x in ipairs(saved) do
			local class, name, fn = x[1], x[2], x[3]
			class[name] = function(...)
				n = n + 1
				names[name] = (names[name] or 0) + 1
				return fn(...)
			end
		end
		local frames, dt = math.floor(seconds * fps + 0.5), 1 / fps
		local function play()
			for _ = 1, frames do
				w.time = w.time + dt
				w.lastFrame = w.time
				w:frame(dt)
			end
		end
		local function putBack() for _, x in ipairs(saved) do x[1][x[2]] = x[3] end end
		local good, err = pcall(play)
		putBack()
		if not good then error(err, 0) end
		-- memory, on a run of its own: the fake game makes a table for every point and colour it is told, and one a frame for the
		-- animations it plays itself, so here it is told nothing and plays none
		local plays = c.playing
		c.playing = {}
		for _, x in ipairs(saved) do
			if x[2]:find("^Set") and x[2] ~= "SetScript" and x[2] ~= "SetShown" then x[1][x[2]] = function() end end
		end
		collectgarbage("collect")
		collectgarbage("stop")
		local kb = collectgarbage("count")
		good, err = pcall(play)
		kb = collectgarbage("count") - kb
		collectgarbage("restart")
		c.playing = plays
		putBack()
		if not good then error(err, 0) end
		-- Wuber's own Lua steps on a run of their own (the counting above would be counted too): a step counts when it is taken in
		-- one of the addon's files (the fake game's own work is not Wuber's cost)
		local steps, every = 0, fast and 97 or 1
		local lines, own = C.lines, {}
		debug.sethook(function()
			local i = debug.getinfo(2, lines and "Sl" or "S")
			local src = i and i.source
			if own[src] == nil and src then own[src] = src:gsub("\\", "/"):find("Wuber/", 1, true) ~= nil end
			if own[src] then
				steps = steps + every
				if lines then
					local at = src:match("([^/\\]+)$") .. ":" .. i.currentline
					lines[at] = (lines[at] or 0) + every
				end
			end
		end, "", every)
		play()
		debug.sethook()
		return { calls = n / frames, steps = steps / frames, kb = kb, names = names, frames = frames }
	end

	function C.scripts(c, path)
		local n = 0
		for _, f in ipairs(c.updaters or {}) do
			local s = S[f]
			local fn = s and s.scripts.OnUpdate
			if fn and H.visible(f) then
				local src = tostring(debug.getinfo(fn, "S").source):gsub("\\", "/")
				if src:find("Wuber/", 1, true) and (not path or src:find(path, 1, true)) then n = n + 1 end
			end
		end
		return n
	end

	-- C.lines = {} before a run: where the steps are taken, "file:line" -> steps in the whole run
	return C
end
