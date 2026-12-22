-- The Wuber of the last main commit merged in (tests/lib/baseline.lua), which the other tests of this folder play against:
-- it is the right commit, it is that commit's own code, a shallow clone gets it by itself, and when it cannot be had the
-- tests fail. Loaded by tests/run.lua with its table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local Base = X.Base
local WINDOWS = package.config:sub(1, 1) == "\\"

local function sh(cmd)
	local p = io.popen(cmd .. " 2>&1")
	local out = p and p:read("*a") or ""
	if p then p:close() end
	return (out:gsub("%s+$", ""))
end
local function scratch()
	return T.dir:gsub("\\", "/") .. "/out/baseline-test-" .. tostring({}):gsub("%W", "") .. os.time()
end
local function drop(dir)
	os.execute(WINDOWS and ('rmdir /s /q "' .. dir:gsub("/", "\\") .. '" 2>nul') or ('rm -rf "' .. dir .. '"'))
end

test("baseline: tests/fixtures/baseline-main.txt names the last main commit merged into this branch", function()
	local wrong = Base.stale()
	if wrong then error(wrong, 0) end
end)

test("baseline: the old Wuber is that commit's own code, and a window given it runs it and nothing of this tree", function()
	eq(Base.damaged(), nil, "every file as git has it")
	ok(Base.version():match("^%d+%.%d+%.%d+"), "its version: " .. Base.version())
	X.withOld(function()
		-- X.world's addClient checks which folder the public functions of each window come from
		local w = X.world({ [T.ANITA] = "old", [T.BOB] = "new" }, { version = "own" })
		local old, new = T.driver(w), T.driver(w, T.BOB)
		T.settle(w)
		eq(old.W.VERSION, Base.version(), "the old window's version")
		eq(new.W.VERSION, (T.readFile(H.ADDONS.Wuber .. "/Core/Base.lua")):match('\nW%.VERSION = "([^"\r\n]+)"'), "the new window's version")
		w:reload(old)
		w:advance(5)
		eq(w:player(T.ANITA).client.side, "old", "still the old Wuber after a /reload")
		T.clean(w)
	end)
end)

test("baseline: a clone of one commit, as the hosted checks make it, fetches the old Wuber by itself", function()
	local dir = scratch()
	local root = (T.dir .. "/.."):gsub("\\", "/")
	Base.dir() -- (on a hosted check this very clone is shallow: it has the commit now)
	sh('git init -q --bare "' .. dir .. '/far.git"')
	sh('git -C "' .. dir .. '/far.git" remote add origin "' .. sh('git -C "' .. root .. '" rev-parse --absolute-git-dir') .. '"')
	-- a server with two commits: an empty one, checked out, and the old one, known only by its id
	sh('git -C "' .. dir .. '/far.git" fetch -q --depth=1 origin ' .. Base.sha .. ":refs/hidden/old")
	local tree = sh('git -C "' .. dir .. '/far.git" mktree <' .. (WINDOWS and "nul" or "/dev/null"))
	local tip = sh('git -C "' .. dir .. '/far.git" -c user.name=t -c user.email= commit-tree ' .. tree .. " -m tip")
	sh('git -C "' .. dir .. '/far.git" update-ref refs/heads/main ' .. tip)
	local near = dir .. "/near.git"
	sh('git init -q --bare "' .. near .. '"')
	sh('git -C "' .. near .. '" remote add origin ../far.git')
	sh('git -C "' .. near .. '" fetch -q --depth=1 origin refs/heads/main:refs/heads/main')
	local good, err = pcall(function()
		eq(sh('git -C "' .. near .. '" rev-parse --is-shallow-repository'), "true", "a shallow clone")
		ok(sh('git -C "' .. near .. '" cat-file -t ' .. Base.sha) ~= "commit", "without the old commit, tip " .. tip)
		local B = dofile(T.dir .. "/lib/baseline.lua")(T, { root = near, home = dir .. "/unpacked", sha = Base.sha })
		eq(B.version(), Base.version(), "unpacked from what was fetched")
		eq(B.damaged(), nil, "whole")
		eq(sh('git -C "' .. near .. '" rev-parse --is-shallow-repository'), "true", "still shallow")
	end)
	drop(dir)
	if not good then error(err, 0) end
end)

test("baseline: when the old Wuber cannot be had, asking for it is an error, not a skip", function()
	local dir = scratch()
	sh('git init -q --bare "' .. dir .. '/empty.git"')
	local B = dofile(T.dir .. "/lib/baseline.lua")(T, { root = dir .. "/empty.git", home = dir .. "/unpacked" })
	local good, err = pcall(B.dir)
	local half = H.exists(dir .. "/unpacked/" .. B.sha .. "/complete.txt")
	drop(dir)
	eq(good, false, "no error")
	ok(tostring(err):find("could not be fetched", 1, true), "it says why: " .. tostring(err))
	eq(half, false, "nothing left behind that a later run would take for the old Wuber")
end)

test("baseline: a clone whose origin/main is old is brought up to date before the line is judged; without a network it says so", function()
	local dir = scratch()
	local far, near = dir .. "/far.git", dir .. "/near.git"
	local nothing = WINDOWS and "nul" or "/dev/null"
	local function far_(args) return sh('git -C "' .. far .. '" -c user.name=t -c user.email= ' .. args) end
	local function near_(args) return sh('git -C "' .. near .. '" -c user.name=t -c user.email= ' .. args) end
	sh('git init -q --bare "' .. far .. '"')
	local tree = far_("mktree <" .. nothing)
	local old = far_("commit-tree " .. tree .. " -m old")
	local new = far_("commit-tree " .. tree .. " -p " .. old .. " -m new")
	far_("update-ref refs/heads/main " .. new)
	sh('git init -q --bare "' .. near .. '"')
	near_("symbolic-ref HEAD refs/heads/work")
	near_("remote add origin ../far.git")
	near_("fetch -q --no-tags origin refs/heads/main")
	local function branch() -- (main's newest merged in, and the clone's own idea of main still the one before)
		near_("update-ref refs/heads/work " .. near_("commit-tree " .. tree .. " -p " .. new .. " -m work"))
		near_("update-ref refs/remotes/origin/main " .. old)
	end
	local function stale(sha) return dofile(T.dir .. "/lib/baseline.lua")(T, { root = near, home = dir .. "/unpacked", sha = sha }).stale() end
	local good, err = pcall(function()
		eq(#old == 40 and #new == 40, true, "two commits: " .. old .. " " .. new)
		branch()
		eq(stale(new), nil, "the right line")
		branch()
		ok((stale(old) or ""):find("Write this commit into[^\n]*\n" .. new), "the old line is told the new one: " .. tostring(stale(old)))
		branch()
		near_("remote set-url origin ../gone.git")
		ok((stale(new) or ""):find("could not be fetched", 1, true), "no network: " .. tostring(stale(new)))
	end)
	drop(dir)
	if not good then error(err, 0) end
end)
