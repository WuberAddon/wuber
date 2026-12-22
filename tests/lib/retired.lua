-- tests/lib/retired.lua: the old tests a version 3 part has taken away (tools/v3/README.md).
--
--   local live = dofile(dir .. "/lib/retired.lua")(dir, H.listFiles)
--   for _, part in ipairs(live({ "ui/bug_test", ... })) do ... end
--
-- tests/run.lua names many old test files one by one. Fifteen branches that each take some away would all edit those lines and
-- clash. So a branch deletes the file and names it in its own list, tests/v3_<part>/retired.txt, one a line:
--   tests/ui/bug_test.lua  tests/v3_cards/bug_test.lua catches the same
-- live() leaves out a name only when it is on such a list AND its file is gone. A named file that is missing without a word still
-- stops the run, and one that is on a list but still there still runs. (tools/v3/owners.py asks for the reason.)
return function(dir, listFiles)
	local retired = {}
	for _, path in ipairs(listFiles(dir)) do
		if path:match("([^/\\]+)$"):find("^v3_") then
			local f = io.open(path .. "/retired.txt", "rb")
			if f then
				for line in (f:read("*a") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
					local name = line:match("^tests/(%S+)%.lua%s+%S")
					if name then retired[name] = true end
				end
				f:close()
			end
		end
	end
	return function(names)
		local out = {}
		for _, name in ipairs(names) do
			local f = io.open(dir .. "/" .. name .. ".lua", "rb")
			if f then f:close() end
			if f or not retired[name] then out[#out + 1] = name end
		end
		return out
	end
end
