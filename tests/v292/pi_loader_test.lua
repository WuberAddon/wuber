-- Loads all 2.9.2 Pi UI proof tests under tests/v292/pi/*_test.lua.
local T = ...
local dir = T.dir .. "/v292/pi"
for _, path in ipairs(T.H.listFiles(dir, "lua")) do
	if path:match("_test%.lua$") then assert(loadfile(path))(T) end
end
