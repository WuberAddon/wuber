-- tests/lib/baseline.lua: the Wuber of the last main commit merged into this branch, read from git.
--
--   local Base = dofile(T.dir .. "/lib/baseline.lua")(T)            (T, { root =, home =, sha = }): another repository,
--                                                                   another place to unpack, another commit (its own tests)
--   Base.sha       the commit, the one line of tests/fixtures/baseline-main.txt
--   Base.dir()     a folder ".../Wuber" with that commit's addon (its code; the pictures are left out). Made on first use in
--                  tests/out/baseline/<sha>/ (not in git), then kept. ERRORS when it cannot be had: a test that needs the old
--                  version and does not get it must fail, never pass or skip. No environment variable is read.
--   Base.version() that commit's W.VERSION
--   Base.stale()   nil when the line names the commit it should, else what is wrong and the line to write
--   Base.damaged() nil when every file in the folder is the commit's own, else which one is not
--
-- A shallow clone (the hosted checks fetch one commit) does not have the commit: it is fetched from origin, that one commit
-- only. A full clone that lacks it is fetched without a depth, so it never becomes shallow.
return function(T, opts)
	opts = opts or {}
	local Base = {}
	local H = T.H
	local root = (opts.root or (T.dir .. "/..")):gsub("\\", "/")
	local home = (opts.home or (T.dir .. "/out/baseline")):gsub("\\", "/")
	local PIN = "tests/fixtures/baseline-main.txt"
	local WINDOWS = package.config:sub(1, 1) == "\\"
	local NOWHERE = WINDOWS and "2>nul" or "2>/dev/null"

	-- the command's output (its errors too unless quiet) without the line end; Lua 5.1's popen gives no exit code, so every
	-- caller looks at what came out
	local function run(cmd, quiet)
		local p = io.popen(cmd .. " " .. (quiet and NOWHERE or "2>&1"))
		if not p then return "" end
		local out = p:read("*a") or ""
		p:close()
		return (out:gsub("%s+$", ""))
	end
	local function git(args, quiet, where) return run('git -C "' .. (where or root) .. '" ' .. args, quiet) end

	local function mkdir(path)
		if WINDOWS then os.execute('mkdir "' .. path:gsub("/", "\\") .. '" 2>nul') else os.execute('mkdir -p "' .. path .. '"') end
	end
	local function rmdir(path)
		if WINDOWS then os.execute('rmdir /s /q "' .. path:gsub("/", "\\") .. '" 2>nul') else os.execute('rm -rf "' .. path .. '"') end
	end
	local function wait1() os.execute(WINDOWS and "ping -n 2 127.0.0.1 >nul" or "sleep 1") end

	local function pinned()
		local text = T.readFile(T.dir .. "/../" .. PIN) or error(PIN .. " is missing: it names the main commit to compare with", 0)
		local found
		for line in text:gmatch("[^\r\n]+") do
			if not line:match("^#") and line:match("%S") then
				if found or not line:match("^%x+$") or #line ~= 40 then error(PIN .. ": want one line with one full commit id, got: " .. line, 0) end
				found = line
			end
		end
		return found or error(PIN .. ": no commit id in it", 0)
	end
	Base.sha = opts.sha or pinned()

	local function have(sha) return git('cat-file -t "' .. sha .. ':Wuber"', true) == "tree" end

	-- the commit is not in this clone: fetch it. Several test processes may want it at once, and git lets one at a time write
	-- a shallow clone's list, so a try that loses to another waits for it; anything else (the network) is tried three times
	local function fetch(sha)
		local depth = git("rev-parse --is-shallow-repository", true) == "true" and "--depth=1 " or ""
		local said, other = "", 0
		for _ = 1, 60 do
			said = git("fetch --no-tags " .. depth .. "origin " .. sha)
			if have(sha) then return end
			if not (said:find("lock", 1, true) or said:find("shallow file has changed", 1, true)) then other = other + 1 end
			if other >= 3 then break end
			wait1()
			if have(sha) then return end
		end
		error("the old Wuber (main commit " .. sha .. ") is not in this clone and could not be fetched from origin: " .. said, 0)
	end

	-- "path blob" of every file of the commit's addon, pictures aside
	local function listed(sha)
		local out = {}
		for blob, path in (git("ls-tree -r " .. sha .. " -- Wuber", true) .. "\n"):gmatch("%d+ blob (%x+)\t([^\n]*)\n") do
			path = path:gsub("\r", "")
			if not path:find("^Wuber/Media/") then out[#out + 1] = { path = path, blob = blob } end
		end
		return out
	end

	local function complete(dir, sha)
		local f = io.open(dir .. "/complete.txt", "rb")
		if not f then return false end
		local said = f:read("*a")
		f:close()
		return said == sha
	end

	local ready
	function Base.dir()
		if ready then return ready end
		local sha = Base.sha
		local dir = home .. "/" .. sha
		if not complete(dir, sha) then
			if git("--version", true):sub(1, 11) ~= "git version" then error("git is needed to read the old Wuber (main commit " .. sha .. "), and it is not on the PATH", 0) end
			if not have(sha) then fetch(sha) end
			-- into a folder of this process's own, renamed when it is whole: another test process never sees half of it
			mkdir(home)
			local tmp = home .. "/tmp-" .. tostring({}):gsub("%W", "") .. "-" .. tostring(os.time()) .. "-" .. tostring(os.clock()):gsub("%W", "")
			mkdir(tmp)
			local said = git("-c core.autocrlf=false archive --format=tar " .. sha .. ' -- Wuber ":(exclude)Wuber/Media" | tar -x -C "' .. tmp .. '"')
			local files = listed(sha)
			if #files < 100 then error("the old Wuber: main commit " .. sha .. " lists only " .. #files .. " addon files", 0) end
			for _, f in ipairs(files) do
				if not H.exists(tmp .. "/" .. f.path) then
					rmdir(tmp)
					error("the old Wuber (main commit " .. sha .. ") did not unpack: no " .. f.path .. " (" .. said .. ")", 0)
				end
			end
			local f = assert(io.open(tmp .. "/complete.txt", "wb"))
			f:write(sha)
			f:close()
			if not os.rename(tmp, dir) then
				if not complete(dir, sha) then rmdir(dir) os.rename(tmp, dir) end -- (left half-made by an older run)
				rmdir(tmp)
			end
			if not complete(dir, sha) then error("the old Wuber could not be put at " .. dir, 0) end
		end
		ready = dir .. "/Wuber"
		return ready
	end

	function Base.version()
		local text = T.readFile(Base.dir() .. "/Core/Base.lua") or ""
		return text:match('\nW%.VERSION = "([^"\r\n]+)"') or error("the old Wuber has no W.VERSION line", 0)
	end

	-- The folder is kept between runs, so it is looked at once a suite: is every file still the commit's own?
	function Base.damaged()
		local dir = Base.dir():gsub("/Wuber$", "")
		if not have(Base.sha) then fetch(Base.sha) end
		local files = listed(Base.sha)
		if #files < 100 then return "git lists only " .. #files .. " files for " .. Base.sha end
		local names = home .. "/names-" .. tostring({}):gsub("%W", "") .. "-" .. tostring(os.time()) .. ".txt" -- (os.tmpname is the drive's root on Windows)
		local f = assert(io.open(names, "wb"))
		for _, x in ipairs(files) do f:write(dir, "/", x.path, "\n") end
		f:close()
		local out = run('git hash-object --no-filters --stdin-paths < "' .. names .. '"') -- (from here, as the folder's name is)
		os.remove(names)
		local i = 0
		for blob in (out .. "\n"):gmatch("([^\n]*)\n") do
			i = i + 1
			if files[i] and blob:gsub("%s", "") ~= files[i].blob then return files[i].path .. " is not the one of " .. Base.sha .. " (" .. blob .. ")" end
		end
		if i ~= #files then return i .. " files hashed, not " .. #files end
		return nil
	end

	-- The commit the line should name is the newest one this tree and main share: git merge-base HEAD origin/main. A shallow
	-- clone cannot tell, so the commits (no files) of both are fetched into a small repository of their own in tests/out.
	-- A pull request into main is checked as GitHub's trial merge ("Merge X into Y"): main as it is today is no part of the
	-- branch, so the branch's own end, X, is asked. Once main itself holds the pin file (this safety net is released) the
	-- line may name any older main commit.
	function Base.stale()
		local head = git("rev-parse HEAD", true)
		if #head ~= 40 then return "git cannot say what is checked out here: " .. git("rev-parse HEAD") end
		local where, main, said = root, "origin/main", ""
		if git("rev-parse --is-shallow-repository", true) == "true" then
			where = T.dir:gsub("\\", "/") .. "/out/baseline-history"
			local url = git("remote get-url origin", true)
			mkdir(where)
			git("init -q --bare", false, where)
			git('remote add origin "' .. url .. '"', true, where)
			said = git("fetch -q --no-tags --filter=tree:0 origin +refs/heads/main:refs/heads/main " .. head, false, where)
			main = "refs/heads/main"
		else
			-- (what this clone knows of main may be days old: a branch that merged a newer main would be told the older commit)
			said = git("fetch -q --no-tags origin +refs/heads/main:refs/remotes/origin/main")
		end
		local x, y = git("log -1 --format=%s " .. head, true):match("^Merge (%x+) into (%x+)$")
		if x and #x == 40 and #y == 40 and git("merge-base " .. y .. " " .. main, true, where) == y then head = x end
		local base = git("merge-base " .. head .. " " .. main, true, where)
		if #base ~= 40 then return "git cannot say which main commit was merged in last (" .. git("merge-base " .. head .. " " .. main, false, where) .. " " .. said .. ")" end
		if base == Base.sha then return nil end
		if git("cat-file -t " .. base .. ":" .. PIN, true, where) == "blob" and git("merge-base " .. Base.sha .. " " .. base, true, where) == Base.sha then return nil end
		if said ~= "" and git("merge-base " .. base .. " " .. Base.sha, true, where) == base and git("merge-base " .. Base.sha .. " " .. head, true, where) == Base.sha then
			return PIN .. " names " .. Base.sha .. ", which is newer than the main this clone knows, and main could not be fetched (" .. said .. "): fetch origin main and run this again"
		end
		return "main was merged in. Write this commit into " .. PIN .. ":\n" .. base .. "\n(it says " .. Base.sha .. ")"
	end

	return Base
end
