-- tests/lib/oldcommit.lua: a commit or a release tag of this repository, for a test that plays an old Wuber.
--
--   local rev = dofile(T.dir .. "/lib/oldcommit.lua")(repo, "v2.6.3")      a tag, or a commit's full 40 characters
--
-- Gives the commit's full id. The hosted suite checks out one commit and no tag: what is not there is fetched from origin, that one
-- commit only. It ERRORS when the commit cannot be had: a test that needs the old version and does not get it must fail, never pass.
-- (tests/lib/baseline.lua does the same for the main commit tests/oldnew/ compares with.)
return function(repo, name)
	repo = repo:gsub("\\", "/")
	local isTag = not name:match("^%x+$")
	assert(isTag or #name == 40, "tests/lib/oldcommit.lua: a commit is named by all of its 40 characters")
	local function git(args)
		local p = io.popen('git -C "' .. repo .. '" ' .. args .. " 2>&1")
		if not p then return "" end
		local out = p:read("*a") or ""
		p:close()
		return (out:gsub("%s+$", ""))
	end
	local function have()
		local rev = git('rev-parse --verify --quiet "' .. (isTag and "refs/tags/" .. name or name) .. '^{commit}"')
		-- (a full id is echoed whether the commit is there or not: ask for its files)
		return #rev == 40 and rev:match("^%x+$") and git('cat-file -t "' .. rev .. ':Wuber"') == "tree" and rev or nil
	end
	local rev = have()
	if rev then return rev end
	local depth = git("rev-parse --is-shallow-repository") == "true" and "--depth=1 " or "" -- (a full clone never becomes shallow)
	local what = isTag and "refs/tags/" .. name .. ":refs/tags/" .. name or name
	local said, other = "", 0
	-- several test processes may want it at once, and git lets one at a time write a shallow clone's list: a try that loses waits
	for _ = 1, 60 do
		said = git("fetch --no-tags " .. depth .. "origin " .. what)
		rev = have()
		if rev then return rev end
		if not (said:find("lock", 1, true) or said:find("shallow file has changed", 1, true)) then other = other + 1 end
		if other >= 3 then break end
		os.execute(package.config:sub(1, 1) == "\\" and "ping -n 2 127.0.0.1 >nul" or "sleep 1")
	end
	error("the old Wuber " .. name .. " is not in this clone and could not be fetched from origin: " .. said, 0)
end
