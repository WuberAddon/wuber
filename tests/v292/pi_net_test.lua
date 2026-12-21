local T = ...

for _, path in ipairs(T.H.listFiles(T.dir .. "/v292/pi", "lua")) do
	if path:match("[/\\]net_[^/\\]+_test%.lua$") then
		assert(loadfile(path))(T)
	end
end
