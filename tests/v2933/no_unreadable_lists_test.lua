-- No list of characters in the addon's code that a reader cannot read: no table entry whose key is a row of hex digits.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("no unreadable name lists: no table in the addon's code has hashes as its keys", function()
	local files, found = 0, {}
	for line in assert(io.open("Wuber/Wuber.toc")):lines() do
		local path = line:gsub("\r", ""):match("^%s*([^#%s].-%.lua)%s*$")
		if path then
			path = "Wuber/" .. path:gsub("\\", "/")
			local f = assert(io.open(path, "rb"), path)
			local text = f:read("*a")
			f:close()
			files = files + 1
			for key in text:gmatch("%[%s*[\"'](%x+)[\"']%s*%]%s*=") do
				if #key >= 16 then found[#found + 1] = path .. ": " .. key end
			end
		end
	end
	ok(files > 100, "the whole addon was read (" .. files .. " files)")
	eq(table.concat(found, "\n"), "", "entries nobody can read")
end)
