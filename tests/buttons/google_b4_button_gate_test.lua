-- tests/buttons/google_b4_button_gate_test.lua: gate ensuring every tour-screen control
-- has either a probe row in tests/buttons/probes/*.lua or a line in tests/buttons/probes/TODO.lua,
-- and that no probe row points to a control that is gone.
local T = ...
local H = T.H
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
local GF = dofile(T.dir .. "/lib/gatefix.lua") -- (tools/update-gates.sh tour-probes rewrites the rows this gate reports)

local function isSettingsControl(screen, id)
	if not (screen:match("^settings") or screen:match("^simple_settings")) then
		return false
	end
	return id:match("@Rows%.lua$") ~= nil
		or id:match("@Panel%.lua$") ~= nil
		or id:match("@Find%.lua$") ~= nil
end

local function loadProbes(probesDir)
	local probed, rows = {}, {}
	for _, path in ipairs(H.listFiles(probesDir, "lua")) do
		if not path:match("[/\\]TODO%.lua$") then
			local list = assert(loadfile(path))()
			local file = path:match("([^/\\]+)$")
			if type(list) == "table" then
				for _, row in ipairs(list) do
					if type(row) == "table" and row.id and row.on then
						probed[row.on] = probed[row.on] or {}
						probed[row.on][row.id] = true
						rows[#rows + 1] = { id = row.id, on = row.on, file = file }
					end
				end
			end
		end
	end
	return probed, rows
end

-- (speed) the tour's screens in B4_PARTS parts, each walked in a world of its own, so the shard plan can spread them. Together
-- the parts make every check the single walk made: each screen's controls against the probe rows and TODO.lua, and each probe
-- row against the controls of its own screen (part 1 also takes the rows whose screen is not in the tour at all, the TODO.lua
-- pointer and the "now probed" note).
local B4_PARTS = 5
for part = 1, B4_PARTS do
T.test("b4 button gate: every tour control has a probe row or TODO line and no probe row is stale (part " .. part .. " of " .. B4_PARTS .. ")", function()
	local probesDir = T.dir .. "/buttons/probes"
	local todo = assert(loadfile(probesDir .. "/TODO.lua"))()
	if part == 1 then
		T.ok(type(todo.settingsGate) == "string" and todo.settingsGate ~= "", "TODO.lua points to settingsGate")
		local sg = io.open(T.dir .. "/../" .. todo.settingsGate, "r")
		T.ok(sg ~= nil, "settingsGate exists: " .. tostring(todo.settingsGate))
		if sg then sg:close() end
	end

	local inTodo = {}
	for _, entry in ipairs(todo) do
		if type(entry) == "table" and entry.id and entry.screen then
			inTodo[entry.screen] = inTodo[entry.screen] or {}
			inTodo[entry.screen][entry.id] = true
		end
	end

	local probed, probeRows = loadProbes(probesDir)
	local ctx = Lib.newWorld()
	local shownScreens, skippedScreens, seenOnScreen = {}, {}, {}
	local missing = {}

	local all, mine, tourIds = Lib.screens(ctx), {}, {}
	for i, s in ipairs(all) do
		tourIds[s.id] = true
		if i > math.floor((part - 1) * #all / B4_PARTS) and i <= math.floor(part * #all / B4_PARTS) then mine[s.id] = true end
	end
	for _, s in ipairs(all) do
		if mine[s.id] then
		local okShow = Lib.show(ctx, s)
		if not okShow then
			skippedScreens[s.id] = true
		else
			shownScreens[s.id] = true
			local seen = {}
			seenOnScreen[s.id] = seen
			for _, ctl in ipairs(Lib.controls(ctx)) do
				if not seen[ctl.id] then
					seen[ctl.id] = true
					if not isSettingsControl(s.id, ctl.id) then
						local hasProbe = probed[s.id] and probed[s.id][ctl.id]
						local hasTodo = inTodo[s.id] and inTodo[s.id][ctl.id]
						if not hasProbe and not hasTodo then
							missing[#missing + 1] = ctl.id .. " (on " .. s.id .. ")"
							GF.note("tour-probes", "todo-add", s.id, ctl.id)
						end
					end
				end
			end
		end
		end
	end

	local gone = {}
	for _, row in ipairs(probeRows) do
		-- this part's screens; a row whose screen the tour does not have is gone (part 1 says so)
		if mine[row.on] or (part == 1 and not tourIds[row.on]) then
		if not skippedScreens[row.on] then
			if not (shownScreens[row.on] and seenOnScreen[row.on] and seenOnScreen[row.on][row.id]) then
				gone[#gone + 1] = row.id .. " (on " .. row.on .. ", in " .. row.file .. "): control gone"
				GF.note("tour-probes", "row-gone", row.file, row.on, row.id)
			end
		end
		end
	end

	if part == 1 then
	local nowProbed = 0
	for _, entry in ipairs(todo) do
		if type(entry) == "table" and entry.id and entry.screen then
			if probed[entry.screen] and probed[entry.screen][entry.id] then
				nowProbed = nowProbed + 1
				GF.note("tour-probes", "todo-drop", entry.screen, entry.id)
			end
		end
	end
	if nowProbed > 0 then
		print(nowProbed .. " TODO lines are now probed, remove them (bash tools/update-gates.sh tour-probes)")
	end
	end

	table.sort(missing)
	table.sort(gone)
	T.ok(#missing == 0, #missing .. " control(s) with neither a probe row nor a TODO.lua line:\n  " .. table.concat(missing, "\n  ") .. GF.hint("tour-probes"))
	T.ok(#gone == 0, #gone .. " probe row(s) with control gone:\n  " .. table.concat(gone, "\n  ") .. GF.hint("tour-probes"))
	T.eq(#ctx.w.errors, 0, "no Lua errors during b4 button gate walk")
end)
end
