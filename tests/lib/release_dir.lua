-- The whole Wuber folder of a released version, for full clients (addonDirs = { Wuber = dir }):
--   local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
--   local dir, why = release("v2.9.5")     nil and why without git or the tag
-- Extracted once (git archive of the tag) into the system's temporary folder, kept and used again. tests/lib/real_load.lua's
-- RL.release holds the Core and Net files alone, for light clients.
return function(T)
	return function(tag)
		local repo = (T.dir .. "/.."):gsub("\\", "/")
		local p = io.popen('git -C "' .. repo .. '" rev-parse --verify --quiet "' .. tag .. '^{commit}" 2>&1')
		local rev = p and p:read("*a") or ""
		if p then p:close() end
		rev = rev:match("^(%x%x%x%x%x%x%x+)%s*$")
		if not rev then return nil, "no " .. tag .. " in this clone" end
		local tmp = (os.getenv("WUBER_RELEASE_CACHE") or os.getenv("TMPDIR") or os.getenv("TEMP") or os.getenv("TMP") or "/tmp"):gsub("\\", "/"):gsub("/+$", "")
		local dir = tmp .. "/wuber-full-" .. tag:gsub("[^%w%.%-]", "_") .. "-" .. rev:sub(1, 10)
		if not T.H.exists(dir .. "/complete") then
			-- into a folder of this program's own, then renamed: another test program never reads a half written file
			local part = dir .. "-part" .. tostring({}):gsub("%W", "") .. os.time()
			if package.config:sub(1, 1) == "\\" then os.execute('mkdir "' .. part:gsub("/", "\\") .. '" 2>nul') else os.execute('mkdir -p "' .. part .. '"') end
			os.execute('git -C "' .. repo .. '" archive ' .. rev .. ' Wuber | tar -x -C "' .. part .. '"')
			if not T.H.exists(part .. "/Wuber/Wuber.toc") then return nil, "could not extract " .. tag end
			local h = io.open(part .. "/complete", "wb")
			if h then h:write(rev, "\n") h:close() end
			if not os.rename(part, dir) and not T.H.exists(dir .. "/complete") then return part .. "/Wuber" end
		end
		return dir .. "/Wuber"
	end
end
