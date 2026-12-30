-- tests/lib/attacks.lua: how the "you better not break summons" tests are run (tests/attacks/).
-- Loaded by a test file as   local A = dofile(T.dir .. "/lib/attacks.lua")(T)
--
-- One attack is one way a summon, a payment or a message between players could break. A.attack(id, what, body):
--   * an id that is NOT in tests/attacks/known_red.lua is an ordinary test: the body must pass;
--   * an id that IS in the list passes only while the bug is there: the body must break the very promise the entry names
--     (its `broken` words). The moment the body passes the test goes red: "fixed, take the entry out". A body that fails for
--     any other reason (a scene that no longer builds, a control, a Lua error) is red too: such a test proves nothing.
-- In a body, A.promise(cond, words) is what the player is promised; ok / eq are controls of the scene. Only a broken promise
-- counts as the bug.
--
-- The proof that a test can go red (and that a known red can go green):
--   WUBER_PROVE=1 lua5.1 tests/run.lua --files=attacks/<name>_test      (or bash tests/attacks/prove.sh for all of them)
-- runs, in place of each test, its body once per entry of tests/attacks/breaks.lua that names it: with a copy of the addon's
-- source broken in memory (nothing on disk changes) the promise must break (the very one, when the entry names it: `broken`); with a
-- `fix` entry a known red must pass.
-- tests/attacks/list_test.lua keeps the lists honest: every attack has a test, every green one a break, every entry still fits.
local H = require("harness")

local MARK = "PROMISE BROKEN: "

return function(T)
	local dir = T.dir
	local A = { MARK = MARK, dir = dir }
	local PROVE = os.getenv("WUBER_PROVE") == "1"

	A.red = dofile(dir .. "/attacks/known_red.lua")
	A.breaks = dofile(dir .. "/attacks/breaks.lua")

	function A.promise(cond, words)
		if not cond then error(MARK .. tostring(words), 2) end
	end

	local function run(body)
		local won, err = xpcall(body, function(e) return debug.traceback(tostring(e), 2) end)
		if won then return true end
		err = tostring(err)
		return false, err, err:match(MARK .. "([^\n]*)")
	end

	-- the source of one addon file with an entry's changes made; every `find` must be there exactly `times` times (default 1; "all": once or more)
	function A.changed(entry, file, text)
		for _, e in ipairs(entry.edits) do
			if e.file == file then
				local out, from, n = {}, 1, 0
				while true do
					local s, f = text:find(e.find, from, true)
					if not s then break end
					n = n + 1
					out[#out + 1] = text:sub(from, s - 1)
					out[#out + 1] = e.put
					from = f + 1
				end
				if n ~= (e.times or 1) and not (e.times == "all" and n > 0) then
					return nil, ("%s: the words to change are in %s %d times, not %s"):format(entry.name, file, n, tostring(e.times or 1))
				end
				out[#out + 1] = text:sub(from)
				text = table.concat(out)
			end
		end
		return text
	end

	local live = {} -- file -> its source while A.with runs a changed copy
	function A.source(file)
		if live[file] then return live[file] end
		local f = assert(io.open(H.ADDONS.Wuber .. "/" .. file, "r"), "no addon file " .. file)
		local text = f:read("*a")
		f:close()
		return text
	end

	-- Runs fn with the addon's source changed in memory for every client it makes. One change may run inside another.
	function A.with(entry, fn)
		local real, before, made = H.compiled, {}, {}
		for _, e in ipairs(entry.edits) do
			if not made[e.file] then
				local text = assert(A.changed(entry, e.file, A.source(e.file)))
				local chunk, err = loadstring(text, "@" .. H.ADDONS.Wuber .. "/" .. e.file)
				if not chunk then error(entry.name .. ": the changed source does not parse: " .. tostring(err), 0) end
				made[e.file], before[e.file] = text, live[e.file] or false
			end
		end
		for file, text in pairs(made) do live[file] = text end
		H.compiled = function(path, ...)
			local file = tostring(path):gsub("\\", "/"):match("/Wuber/([^/].*%.lua)$")
			if file and made[file] then return loadstring(made[file], "@" .. path) end
			return real(path, ...)
		end
		local out = { pcall(fn) }
		H.compiled = real
		for file, text in pairs(before) do live[file] = text or nil end
		if not out[1] then error(out[2], 0) end
		return unpack(out, 2)
	end

	-- the body run once with an entry's change: won, or not and its error and the promise that broke
	local function runChanged(entry, body)
		return A.with(entry, function() return run(body) end)
	end

	local function prove(id, body)
		for _, entry in ipairs(A.breaks) do
			for _, for_ in ipairs(entry.proves) do
				if for_ == id then
					T.test("proof " .. id .. " <- " .. entry.name, function()
						T.checked() -- (what comes of the changed body is the check: its promise may break before the body's first ok or eq)
						local won, err, words = runChanged(entry, body)
						if entry.fix then
							if not won then error("the fix does not turn this known red green: " .. tostring(err), 0) end
						elseif won then
							error("NOT CAUGHT: the addon is broken (" .. entry.name .. ") and the test still passes", 0)
						elseif not words then
							error("red, but not by a broken promise: " .. tostring(err), 0)
						elseif entry.broken and not words:find(entry.broken, 1, true) then
							error("another promise broke than the one the entry names (\"" .. entry.broken .. "\"): " .. words, 0)
						end
						print("      " .. (entry.fix and "turns green" or ("caught: " .. words)))
					end)
				end
			end
		end
	end

	function A.attack(id, what, body)
		if PROVE then return prove(id, body) end
		local red = A.red[id]
		if not red then return T.test("attack " .. id .. ": " .. what, body) end
		T.test("attack " .. id .. " (known red): " .. what, function()
			local won, err, words = run(body)
			if won then
				error("FIXED: this attack no longer works. Take \"" .. id .. "\" out of tests/attacks/known_red.lua, so the test guards the fix from now on.", 0)
			end
			if not words then error("a known red that fails for another reason than its bug proves nothing: " .. err, 0) end
			if not words:find(red.broken, 1, true) then
				error("another promise broke than the one tests/attacks/known_red.lua names (\"" .. red.broken .. "\"): " .. err, 0)
			end
		end)
	end

	return A
end
