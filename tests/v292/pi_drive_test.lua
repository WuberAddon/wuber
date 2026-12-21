local T = ...
local sub = T.dir .. "/v292/pi"
for _, path in ipairs(T.H.listFiles(sub, "lua")) do
	if path:match("[/\\]drive_[^/\\]+_test%.lua$") then
		assert(loadfile(path))(T)
	end
end
