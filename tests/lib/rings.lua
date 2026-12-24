-- tests/lib/rings.lua: helpers of the rings build (Wuber/Net/Rings.lua and the Ring* files).
-- Loaded by a test as   local R = dofile(T.dir .. "/lib/rings.lua")(T)
--
-- The switch:
--   R.on        a rewrite function for World:addClient (opts.rewrite): the client loads with the first switch ALONE
--               (W.RINGS_ON = true, W.RINGS_LISTS_ON = false), whatever
--               the code ships with (it rewrites the one definition line in Core/Base.lua and fails loudly if that line
--               is not there exactly once)
--   R.off       a rewrite function: every switch definition line set to false (the build ships ON since 2.6.4; every
--               test of the OFF path forces it with this)
--   R.strip     a rewrite function: the client loads "the addon without the build": every ring module file is an
--               empty chunk, every hook line (a line with W.RINGS_ON, not the definition line) is blank and the switches
--               are false
--   R.onAll     R.on for every switch definition line "W.RINGS_<name>ON = ..." (R.onLists is the same function)
--   R.keep      the rewrite that changes nothing (the code as it is)
--   R.compose(f, g, ...)   one rewrite that applies them in order
-- Comparing runs:
--   R.traffic(w)            one string per addon message the world saw (time, sender, chat type, target, kind, text, result)
--   R.snapshot(w)           per client: name, sorted W.drivers keys, a digest of its saved data (WuberDB)
--   R.run(scenario, rewrite, opts)    one fresh world (same seed every time), the scenario run in it
--   R.same(scenario, opts)  the scenario twice, switches forced off and stripped; .problems is empty when the two
--                           runs sent the same messages at the same times and ended with the same saved data
-- Clients that pass opts.rewrite on (T.driver and T.rider do not):
--   R.driver(w, name, opts), R.rider(w, name, opts): the same defaults as T.driver and T.rider. Their lists are pinned to
--               the 2.6.4 message M (Net.RingList K.PACKED_ON = false) unless opts.packed is set: the ring tests are the
--               tests of the frozen format, and must test it at every version of the addon (from 2.6.5 on two clients of
--               the same version would speak the packed list, kind Z; rings_265_packed_test covers that with opts.packed).
--               The code list (kind I, K.CODES_ON) is pinned off the same way unless opts.codes is set (rings_265_codes_test)
--               So is the question before a told driver is listed (2.9.15, NETK.REACH_GATE), unless opts.reach is set
-- The hook guard (tests/net/rings_switch_test.lua uses these):
--   R.isHookLine(line), R.hookProblems(path, text), R.ringFileProblems(path, text), R.loadProbe(path, text), R.wuberFiles()
return function(T)
	local R = {}

	R.RING_FILES = { "Net/Rings.lua", "Net/RingBudget.lua", "Net/RingGuard.lua", "Net/RingRider.lua", "Net/RingTurn.lua", "Net/RingList.lua",
		"Net/RingTrust.lua" }
	R.RING_MODULES = { "Net.Rings", "Net.RingBudget", "Net.RingGuard", "Net.RingRider", "Net.RingTurn", "Net.RingList", "Net.RingTrust" }
	R.DEFINITION = "W.RINGS_ON = true" -- as shipped

	local ringFile = {}
	for _, f in ipairs(R.RING_FILES) do ringFile[f] = true end
	local function norm(file) return (tostring(file):gsub("\\", "/")) end
	function R.isRingFile(file) return ringFile[norm(file)] == true end

	---------------------------------------------------------------------------
	-- Rewrites
	---------------------------------------------------------------------------

	function R.keep(_, _, text) return text end

	-- Sets the switch definition lines (whole lines "W.RINGS_<...>ON = true|false" at the start of a line) whose name
	-- matches the pattern; returns the new text and how many it found.
	local function setSwitches(text, namePattern, value)
		local count = 0
		local out = ("\n" .. text):gsub("\n(" .. namePattern .. ") = (%a+)", function(name, was)
			if was ~= "true" and was ~= "false" then return nil end
			count = count + 1
			return "\n" .. name .. " = " .. value
		end)
		return out:sub(2), count
	end

	-- The first switch ALONE: its definition line turned on, the list switch (when there is one) off.
	function R.on(addon, file, text)
		if addon ~= "Wuber" or norm(file) ~= "Core/Base.lua" then return text end
		local out, count = setSwitches(text, "W%.RINGS_ON", "true")
		if count ~= 1 then
			error("R.on: the definition line of W.RINGS_ON is in Core/Base.lua " .. count .. " times, not once", 0)
		end
		return (setSwitches(out, "W%.RINGS_LISTS_ON", "false"))
	end

	-- Every switch definition line of Core/Base.lua turned on, or off.
	local function all(value, who)
		return function(addon, file, text)
			if addon ~= "Wuber" or norm(file) ~= "Core/Base.lua" then return text end
			local out, count = setSwitches(text, "W%.RINGS_[A-Z_]*ON", value)
			if count == 0 then error(who .. ": no switch definition line in Core/Base.lua", 0) end
			return out
		end
	end
	R.onAll = all("true", "R.onAll")
	R.onLists = R.onAll
	R.off = all("false", "R.off")

	local function isDefinition(line)
		local value = line:match("^W%.RINGS_[A-Z_]*ON = (%a+)")
		return value == "true" or value == "false"
	end

	-- Hook lines become empty lines (the line numbers of every file stay the same); a ring file becomes an empty chunk.
	function R.strip(addon, file, text)
		if addon ~= "Wuber" then return text end
		local f = norm(file)
		if ringFile[f] then return "" end
		-- Core/Base.lua keeps its definition lines (the guard takes nothing else there); every other file loses every hook line
		local lines = {}
		for line in (text .. "\n"):gmatch("([^\n]*)\n") do
			if f == "Core/Base.lua" and isDefinition(line) then line = (line:gsub("= true", "= false", 1)) -- no build, so no switch on
			elseif line:find("W%.RINGS_[A-Z_]*ON") then line = "" end
			lines[#lines + 1] = line
		end
		return (table.concat(lines, "\n"))
	end

	function R.compose(...)
		local fs = { ... }
		return function(addon, file, text)
			for _, f in ipairs(fs) do text = f(addon, file, text) end
			return text
		end
	end

	---------------------------------------------------------------------------
	-- Clients that keep opts.rewrite (T.driver and T.rider drop it)
	---------------------------------------------------------------------------

	local function make(w, name, kind, opts)
		local o = {}
		for k, v in pairs(opts or {}) do o[k] = v end
		if kind == "driver" then
			o.spot = o.spot or "Ratchet"
			o.class = "WARLOCK"
			o.lockEngine = o.netOnly or o.lockEngine
		else
			o.spot = o.spot or "Orgrimmar"
			o.class = o.class or "MAGE"
			o.money = o.money or 100000
		end
		o.allowMissing = not T.HAVE_UI or o.addonDirs ~= nil
		local c = w:addClient(name or (kind == "driver" and T.ANITA or T.TESTCHAR), o)
		if not o.packed then
			-- (only where the module is loaded: asking for a module that is not there is an error at login)
			local RL = c.W and c.W.modules and c.W.modules["Net.RingList"] and c.W.Mod("Net.RingList")
			if RL and type(RL.K) == "table" and RL.K.PACKED_ON ~= nil then RL.K.PACKED_ON = false end
		end
		if not o.turn then
			-- (2.6.5, ask in turn: the ring tests are the tests of the home design, which a rider keeps when turns are off;
			-- tests/net/all_for_one_265_test.lua asks for turns with opts.turn, and opts.packed, which turns need)
			local RL = c.W and c.W.modules and c.W.modules["Net.RingList"] and c.W.Mod("Net.RingList")
			if RL and type(RL.K) == "table" and RL.K.TURN_ON ~= nil then RL.K.TURN_ON = false end
		end
		if not o.codes then
			-- (the code list, kind I, likewise: only rings_265_codes_test asks for it, with opts.codes)
			local RL = c.W and c.W.modules and c.W.modules["Net.RingList"] and c.W.Mod("Net.RingList")
			if RL and type(RL.K) == "table" and RL.K.CODES_ON ~= nil then RL.K.CODES_ON = false end
		end
		if not o.reach then
			-- (2.9.15: a told driver is listed once a whisper got there; the ring tests are the tests of the lists' own rules and tell
			-- of names nobody plays. tests/v2915/told_reach_test.lua asks for it with opts.reach)
			local B = c.W and c.W.modules and c.W.modules["Net.Base"] and c.W.Mod("Net.Base")
			if B and type(B.NETK) == "table" then B.NETK.REACH_GATE = false end
		end
		if c.W and c.W.Char and o.frontDoor ~= false then c.W.Char().frontDoor = true end
		if kind == "driver" and o.netOnly then T.netOnly(c) end
		return c
	end
	function R.driver(w, name, opts) return make(w, name, "driver", opts) end
	function R.rider(w, name, opts) return make(w, name, "rider", opts) end

	---------------------------------------------------------------------------
	-- Traffic and saved data
	---------------------------------------------------------------------------

	function R.traffic(w)
		local out = {}
		for i, e in ipairs(w.addonLog) do
			local kind = e.prefix == "WUBER" and tostring(e.text):match("^([^~]*)") or e.prefix
			out[i] = ("%.3f|%s|%s|%s|%s|%s|r=%s%s%s"):format(e.at or -1, tostring(e.from), tostring(e.chatType),
				tostring(e.target or ""), tostring(kind), tostring(e.text), tostring(e.result),
				e.channel and ("|ch=" .. e.channel) or "", e.dropped and "|dropped" or "")
		end
		return out
	end

	-- A stable text of any value: keys sorted, numbers to 14 digits, nothing left out (a function or a frame is its type).
	function R.digest(v)
		local seen, out = {}, {}
		local function put(x, depth)
			local t = type(x)
			if t == "table" then
				if seen[x] then out[#out + 1] = "<again>" return end
				if depth > 40 then out[#out + 1] = "<deep>" return end
				seen[x] = true
				local keys = {}
				for k in pairs(x) do keys[#keys + 1] = k end
				table.sort(keys, function(a, b)
					local ta, tb = type(a), type(b)
					if ta ~= tb then return ta < tb end
					if ta == "number" or ta == "string" then return a < b end
					return tostring(a) < tostring(b)
				end)
				out[#out + 1] = "{"
				for _, k in ipairs(keys) do
					put(k, depth + 1)
					out[#out + 1] = "="
					put(x[k], depth + 1)
					out[#out + 1] = ","
				end
				out[#out + 1] = "}"
			elseif t == "number" then out[#out + 1] = ("%.14g"):format(x)
			elseif t == "string" then out[#out + 1] = ("%q"):format(x)
			elseif t == "boolean" or t == "nil" then out[#out + 1] = tostring(x)
			else out[#out + 1] = "<" .. t .. ">" end
		end
		put(v, 0)
		return table.concat(out)
	end

	local function short(text)
		local h = 5381
		for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
		return ("%08x/%d"):format(h, #text)
	end
	R.shortDigest = short

	function R.snapshot(w)
		local out = {}
		for _, c in ipairs(w.clients) do
			local keys = {}
			for k in pairs(c.W and c.W.drivers or {}) do keys[#keys + 1] = k end
			table.sort(keys)
			out[#out + 1] = { name = c.player.name, drivers = table.concat(keys, ","), db = R.digest(c.env.WuberDB) }
		end
		return out
	end

	-- The first place two lists of strings differ, as one line ("" when they are the same).
	function R.firstDiff(a, b)
		for i = 1, math.max(#a, #b) do
			if a[i] ~= b[i] then
				return ("line %d of %d / %d\n  A: %s\n  B: %s"):format(i, #a, #b, tostring(a[i]), tostring(b[i]))
			end
		end
		return ""
	end

	---------------------------------------------------------------------------
	-- Running a scenario
	---------------------------------------------------------------------------

	-- scenario(world, clientOpts) -> anything (compared by digest). clientOpts = { rewrite = ..., stripped = bool } goes
	-- to R.driver / R.rider. The world is made fresh with the same seed every time.
	function R.run(scenario, rewrite, opts)
		opts = opts or {}
		local wopts = { seed = opts.seed or 42 }
		for k, v in pairs(opts.world or {}) do wopts[k] = v end
		local w = T.newWorld(wopts)
		local ret = scenario(w, { rewrite = rewrite, stripped = opts.stripped == true })
		return { world = w, traffic = R.traffic(w), clients = R.snapshot(w), result = ret, timers = #w.timers }
	end

	-- The scenario with the switches forced off, and stripped. problems: what differs, empty when nothing does.
	function R.same(scenario, opts)
		opts = opts or {}
		local off = R.run(scenario, R.off, opts)
		local stripOpts = {}
		for k, v in pairs(opts) do stripOpts[k] = v end
		stripOpts.stripped = true
		local stripped = R.run(scenario, R.compose(R.off, R.strip), stripOpts)
		local res = { off = off, stripped = stripped, problems = {} }
		local function add(text) res.problems[#res.problems + 1] = text end
		local d = R.firstDiff(off.traffic, stripped.traffic)
		if d ~= "" then add("traffic differs, " .. d) end
		for i = 1, math.max(#off.clients, #stripped.clients) do
			local a, b = off.clients[i], stripped.clients[i]
			if not a or not b then add("client " .. i .. " exists in only one run")
			else
				if a.name ~= b.name then add("client " .. i .. " is " .. a.name .. " / " .. b.name) end
				if a.drivers ~= b.drivers then add(a.name .. ": W.drivers keys differ: [" .. a.drivers .. "] / [" .. b.drivers .. "]") end
				if a.db ~= b.db then add(a.name .. ": saved data differs: " .. short(a.db) .. " / " .. short(b.db)) end
			end
		end
		if R.digest(off.result) ~= R.digest(stripped.result) then add("the scenario's own result differs") end
		if off.timers ~= stripped.timers then add("pending timers differ: " .. off.timers .. " / " .. stripped.timers) end
		return res
	end

	---------------------------------------------------------------------------
	-- The hook guard
	---------------------------------------------------------------------------

	-- Does this line mention the switch or a ring module?
	function R.mentionsRing(line)
		return line:find("RINGS_[A-Z_]*ON") ~= nil or line:find("Net[%./\\]Ring") ~= nil
	end

	local function words(code)
		-- the block words of one line: strings and the trailing comment taken out first
		code = code:gsub("%-%-[^\n]*$", "")
		code = code:gsub('"[^"\n]*"', '""'):gsub("'[^'\n]*'", "''")
		local out = {}
		for word in code:gmatch("[%a_][%w_]*") do out[#out + 1] = word end
		return out
	end

	-- A hook is ONE complete statement on one line:  if W.RINGS_ON ... end -- rings
	function R.isHookLine(line)
		local t = line:match("^%s*(.-)%s*$")
		if not (t:find("^if W%.RINGS_[A-Z_]*ON then ") or t:find("^if W%.RINGS_[A-Z_]*ON and ")) then
			return false, "does not start with 'if W.RINGS_ON then ' or 'if W.RINGS_ON and '"
		end
		if not t:find("%f[%w_]end%s*%-%-%s*rings$") then return false, "does not end with 'end -- rings'" end
		local body = t:gsub("%s*%-%-%s*rings$", "")
		-- nothing may run with the switch off: no "or" in the condition outside brackets (a and b or c is true when a is false)
		-- (strings first, then the condition: a "then" or an "or" inside a string must not move the cut)
		local plain = body:gsub('"[^"]*"', '""'):gsub("'[^']*'", "''")
		local cond = plain:match("^(.-)%f[%w_]then%f[^%w_]") or ""
		repeat local n; cond, n = cond:gsub("%b()", "") until n == 0
		if cond:find("%f[%w_]or%f[^%w_]") then return false, "an 'or' in the condition" end
		local depth, ws = 0, words(body)
		for i, word in ipairs(ws) do
			if (word == "else" or word == "elseif") and depth == 1 then return false, "an '" .. word .. "' branch could run with the switch off" end
			if word == "if" or word == "function" or word == "do" or word == "repeat" then depth = depth + 1
			elseif word == "end" or word == "until" then
				depth = depth - 1
				if depth == 0 and i < #ws then return false, "the if ... end statement closes before the end of the line" end
				if depth < 0 then return false, "an end too many" end
			end
		end
		if depth ~= 0 then return false, "the if ... end statement is not complete on this line" end
		return true
	end

	-- The problems of a file that is NOT a ring file: every line that mentions the switch or a ring module must be a hook,
	-- except the one definition line in Core/Base.lua.
	function R.hookProblems(path, text)
		local out, n = {}, 0
		path = norm(path)
		for line in (text .. "\n"):gmatch("([^\n]*)\n") do
			n = n + 1
			if R.mentionsRing(line) then
				local isDef = isDefinition(line)
				if path == "Core/Base.lua" then
					if not isDef then out[#out + 1] = ("%s:%d: Core/Base.lua takes switch definition lines only: %s"):format(path, n, line:match("^%s*(.-)%s*$")) end
				else
					local ok, why = R.isHookLine(line)
					if not ok then out[#out + 1] = ("%s:%d: %s: %s"):format(path, n, why, line:match("^%s*(.-)%s*$")) end
				end
			end
		end
		return out
	end

	-- What a ring file may never contain: anything that shows text to a player (checked on the code, comments left out).
	local SHOWN = {
		"W%.Print", "W%.Error", "W%.Tell", "W%.Sound", "CreateFrame", "%f[%w_]print%s*%(", "DEFAULT_CHAT_FRAME", "AddMessage",
		"SendChatMessage", "UIErrorsFrame", "RaidNotice", "SetText", "SetFormattedText", "UI%.Toast", "UI%.Say",
		-- the project's locale API (Core/Locale.lua): a word looked up is a word shown
		"W%.L%f[^%w_]", "W%.LC%f[^%w_]", "W%.Lf%f[^%w_]", "W%.Format%f[^%w_]", "W%.Plural%f[^%w_]", "W%.LWords%f[^%w_]",
		"W%.Locale%f[^%w_]", "W%.LocalePacks",
	}
	R.SHOWN = SHOWN
	function R.ringFileProblems(path, text)
		local out, n = {}, 0
		for line in (text .. "\n"):gmatch("([^\n]*)\n") do
			n = n + 1
			local code = line:gsub("%-%-.*$", "")
			for _, pat in ipairs(SHOWN) do
				if code:find(pat) then out[#out + 1] = ("%s:%d: shows text or looks up a word (%s): %s"):format(norm(path), n, pat, line:match("^%s*(.-)%s*$")) end
			end
		end
		return out
	end

	-- Load a ring file's text against a recording stand-in for W: it may call only W.Module and W.Mod, may not touch a global
	-- other than the plain Lua ones, and may not write into another module's table. Returns the list of problems.
	local PLAIN = { pairs = true, ipairs = true, type = true, tostring = true, tonumber = true, string = true, table = true,
		math = true, select = true, unpack = true, next = true, setmetatable = true, getmetatable = true, rawget = true,
		rawset = true, assert = true, error = true, pcall = true }
	function R.loadProbe(path, text)
		local problems = {}
		local function say(s) problems[#problems + 1] = norm(path) .. ": " .. s end
		local chunk, err = loadstring(text, "=" .. norm(path))
		if not chunk then say("does not parse: " .. tostring(err)) return problems end
		local others = {}
		local W = setmetatable({}, { __index = function(_, name)
			return function() say("calls W." .. tostring(name) .. " at load") return {} end
		end })
		W.Module = function() return {} end
		W.Mod = function(name)
			if others[name] then return others[name] end
			local t = setmetatable({}, { __newindex = function(_, k) say("writes into another module's table: " .. tostring(name) .. "." .. tostring(k)) end })
			others[name] = t
			return t
		end
		local env = setmetatable({}, { __index = function(_, k)
			if PLAIN[k] then return _G[k] end
			say("touches the global " .. tostring(k) .. " at load")
			return nil
		end, __newindex = function(_, k) say("sets the global " .. tostring(k)) end })
		setfenv(chunk, env)
		local ok, e = pcall(chunk, "Wuber", W)
		if not ok then say("stopped at load: " .. tostring(e)) end
		return problems
	end

	---------------------------------------------------------------------------
	-- The addon's files
	---------------------------------------------------------------------------

	function R.readFile(path)
		local f = io.open(path, "rb")
		if not f then return nil end
		local s = f:read("*a")
		f:close()
		return s
	end

	-- Every .lua file under Wuber/, as paths relative to it ("Net/Inbox.lua"), sorted.
	function R.wuberFiles()
		local root = T.H.ADDONS.Wuber
		local out = {}
		local function walk(dir, rel)
			for _, path in ipairs(T.H.listFiles(dir)) do
				local name = path:match("([^/\\]+)$")
				if name:find("%.lua$") then out[#out + 1] = rel .. name
				elseif not name:find("%.") then walk(path, rel .. name .. "/") end
			end
		end
		walk(root, "")
		table.sort(out)
		return out, root
	end

	return R
end
