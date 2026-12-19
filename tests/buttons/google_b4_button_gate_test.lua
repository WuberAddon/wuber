-- tests/buttons/google_b4_button_gate_test.lua: single tour-screen control coverage gate.
-- Reads coverage from tests/buttons/effects.lua (E.groups + E.screenRules) and tests/buttons/probes/*.lua,
-- checks row shape on every probe file (moved here from google_b4_{driver,rest,rider}_probes_test.lua),
-- and ensures no probe row points to a control that is gone.
local T = ...
local H = T.H
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
local Eff = dofile(T.dir .. "/buttons/effects.lua")
local GF = dofile(T.dir .. "/lib/gatefix.lua") -- (tools/update-gates.sh tour-probes rewrites the rows this gate reports)

local function isSettingsControl(screen, id)
	if not (screen:match("^settings") or screen:match("^simple_settings")) then
		return false
	end
	return id:match("@Rows%.lua$") ~= nil
		or id:match("@Panel%.lua$") ~= nil
		or id:match("@Find%.lua$") ~= nil
		or id:match("@Pages%.lua$") ~= nil
end

-- Files where (id, srcMatch) must be unique across the whole file (not just per screen).
local UNIQUE_BY_ID = { ["driver.lua"] = true, ["rider.lua"] = true }

local function loadProbes(probesDir, checkShape)
	local probed, rows, shapeErrors = {}, {}, {}
	for _, path in ipairs(H.listFiles(probesDir, "lua")) do
		if not path:match("[/\\]TODO%.lua$") then
			local list = assert(loadfile(path))()
			local file = path:match("([^/\\]+)$")
			if type(list) == "table" then
				local seenKey = {}
				for i, row in ipairs(list) do
					if type(row) ~= "table" then
						if checkShape then shapeErrors[#shapeErrors + 1] = file .. "[" .. i .. "]: row is not a table" end
					else
						if checkShape then
							if not row.id or not row.on then
								shapeErrors[#shapeErrors + 1] = file .. "[" .. i .. "]: missing id or on"
							else
								local k = UNIQUE_BY_ID[file]
									and (row.id .. "::" .. (row.srcMatch or ""))
									or (row.on .. "::" .. row.id .. "::" .. (row.srcMatch or ""))
								if seenKey[k] then
									shapeErrors[#shapeErrors + 1] = file .. ": duplicate probe row for " .. k
								end
								seenKey[k] = true
								if row.skip ~= nil then
									if type(row.skip) ~= "string" or row.skip == "" then
										shapeErrors[#shapeErrors + 1] = file .. ": skip row needs non-empty reason: " .. k
									end
								else
									if type(row.does) ~= "string" or row.does == "" then
										shapeErrors[#shapeErrors + 1] = file .. ": probe row needs non-empty does: " .. k
									end
									if type(row.check) ~= "function" then
										shapeErrors[#shapeErrors + 1] = file .. ": probe row needs check function: " .. k
									end
								end
							end
						end
						if row.id and row.on then
							probed[row.on] = probed[row.on] or {}
							probed[row.on][row.id] = true
							rows[#rows + 1] = { id = row.id, on = row.on, file = file }
						end
					end
				end
			end
		end
	end
	return probed, rows, shapeErrors
end

-- (speed) the tour's screens in B4_PARTS parts, each walked in a world of its own, so the shard plan can spread them. Together
-- the parts make every check the single walk made: each screen's controls against tests/buttons/effects.lua and the probe rows,
-- and each probe row against the controls of its own screen (part 1 also checks probe row shapes and rows whose screen is not
-- in the tour at all).
local B4_PARTS = 5
for part = 1, B4_PARTS do
T.test("b4 button gate: every tour control is in effects.lua or probes and no probe row is stale (part " .. part .. " of " .. B4_PARTS .. ")", function()
	local probesDir = T.dir .. "/buttons/probes"
	local probed, probeRows, shapeErrors = loadProbes(probesDir, part == 1)
	if part == 1 then
		T.ok(#shapeErrors == 0, #shapeErrors .. " probe row shape error(s):\n  " .. table.concat(shapeErrors, "\n  "))
	end

	local ctx = Lib.newWorld()
	local shownScreens, skippedScreens, seenOnScreen = {}, {}, {}
	local missing = {}

	local list, all = Lib.part(ctx, part, B4_PARTS)
	local mine, tourIds = {}, {}
	for _, s in ipairs(all) do tourIds[s.id] = true end
	for _, s in ipairs(list) do mine[s.id] = true end
	for _, s in ipairs(list) do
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
						local covered = Eff.tourCovered(s.id, ctl.id, Lib.groupOf, probed)
						if not covered then
							missing[#missing + 1] = ctl.id .. " (on " .. s.id .. ")"
							GF.note("tour-probes", "todo-add", s.id, ctl.id)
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

	table.sort(missing)
	table.sort(gone)
	T.ok(#missing == 0, #missing .. " control(s) missing from tests/buttons/effects.lua (or tests/buttons/probes/*.lua):\n  " .. table.concat(missing, "\n  ") .. GF.hint("tour-probes"))
	T.ok(#gone == 0, #gone .. " probe row(s) with control gone:\n  " .. table.concat(gone, "\n  ") .. GF.hint("tour-probes"))
	T.eq(#ctx.w.errors, 0, "no Lua errors during b4 button gate walk")
end)
end
