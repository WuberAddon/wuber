-- tests/lib/flood_cost.lua: what one client's own code costs while the rest of the world talks to it.
--
-- local FloodCost = dofile(dir .. "/lib/flood_cost.lua")(H)        (H = tests/harness.lua's table)
--   local m = FloodCost.meter(w, c, { pass = "time" | "count" | "deep" })   wraps the world and the client (instances only)
--   m:start()  ...  m:stop()       only what runs between the two is counted
--   m:figures()                    a plain table (see below)
--   m:close()                      puts the harness's own functions back
--   FloodCost.heap(c)              the client's own Lua data, estimated in bytes, by where it hangs: { total, saved, by = { label = bytes } }
--
-- WHAT IS COUNTED: every piece of the client's code the fake game starts from the outside: an event handler (OnEvent), a timer
-- of the client, a frame script (OnUpdate and the others) and its chat filters. Each such start is one "slice". The other
-- clients' code is never in it: a message the client sends is handed over by a timer of the world, which is not a slice.
-- The fake game's own work inside a slice (its widgets, its checks) is in the totals; "deep" tells the two apart by file.
--
-- THE THREE PASSES (one a run; they disturb each other):
--   time    CPU ms of the slices (os.clock around each). On Windows the clock ticks in ms: a short slice reads 0 or 1, the sum
--           over thousands of slices is right. Depends on the PC and on what else runs: compare runs, do not quote game ms.
--   count   the same slices in VM instructions (a count hook that only adds) and KB allocated (the collector is stopped
--           inside a slice and started again after it). The same code and seed give the same instruction count on any PC.
--   deep    where the instructions go: every STEP instructions the running Lua function gets them (self) and every function on
--           the stack gets them once (with what it calls). Work inside a C function (string.gsub, table.sort) costs no
--           instructions: it shows in "time" only, and in deep's clock samples (ms by function, as tools/profile-tests.lua).
--
-- m:figures():
--   seconds        game seconds between start and stop
--   slices, ms, instr, kb          totals;  msPerSec, instrPerSec, kbPerSec
--   perSec = { median, p90, p99, peak }   of the per-second sums (ms in "time", instructions otherwise)
--   worst = { cost, where, at }    the dearest single slice (ms or instructions)
--   byWhere = { { where, slices, ms, instr, kb } }   by what started the slice (event name, "timer", "OnUpdate" ...), dearest first
--   fns = { { where, name, self, incl, ms } }        ("deep") functions, dearest first by self instructions
--   files = { { file, self, ms } }                   ("deep") the same by file
--   worstSlices = { { cost, where, at, fns } }       ("deep") the six dearest slices, each with the addon functions it went through
return function(H)
local FC = {}
local clock, getinfo, floor = os.clock, debug.getinfo, math.floor

FC.STEP = 1000 -- "deep": instructions between two samples
local DELIVERY = { ["addon whisper"] = true, ["addon channel"] = true, ["addon group"] = true, ["addon guild"] = true }

-- "@.../Wuber/Net/Base.lua" -> "Wuber/Net/Base.lua"; the harness and the test libraries by their place under tests/
local function shortSrc(src)
	src = tostring(src or "?"):gsub("\\", "/"):gsub("^@", "")
	return src:match("^.*/(Wuber/.+)$") or src:match("^.*/(tests/.+)$") or src:match("([^/]+)$") or src
end
FC.shortSrc = shortSrc

local function groupOf(where)
	where = tostring(where)
	local script = where:match(":(On%a+)$")
	if script then return script end
	return where
end

local function stats(list)
	local n = #list
	if n == 0 then return { n = 0, median = 0, p90 = 0, p99 = 0, peak = 0, mean = 0 } end
	local v, sum = {}, 0
	for i = 1, n do v[i] = list[i] sum = sum + list[i] end
	table.sort(v)
	local function at(q) return v[math.max(1, math.min(n, math.ceil(n * q)))] end
	return { n = n, median = at(0.5), p90 = at(0.9), p99 = at(0.99), peak = v[n], mean = sum / n }
end

local Meter = {}
Meter.__index = Meter

function FC.meter(w, c, o)
	o = o or {}
	local pass = o.pass or "time"
	if pass ~= "time" and pass ~= "count" and pass ~= "deep" then error("flood cost: pass is time, count or deep", 2) end
	local m = setmetatable({ w = w, c = c, pass = pass, on = false, ms = 0, slices = 0, kb = 0, instr = 0, where = {}, secs = {},
		fnSelf = {}, fnIncl = {}, fnMs = {}, fnName = {}, worst = 0, worstSlices = {} }, Meter)
	local depth = 0
	local step = pass == "deep" and (o.step or FC.STEP) or 100
	local cur = 0 -- instructions of the running slice
	local lastT = 0
	local fnSelf, fnIncl, fnMs, fnName = m.fnSelf, m.fnIncl, m.fnMs, m.fnName

	local function tick() cur = cur + step end
	local stamp, stampN = {}, 0
	local sliceIncl = {} -- "deep": the same as fnIncl for the running slice alone (the dearest slices keep theirs)
	local WORST = 6
	local function sample()
		cur = cur + step
		local now = clock()
		local dt = now - lastT
		lastT = now
		stampN = stampN + 1
		local level = 2
		while true do
			local i = getinfo(level, "Sn")
			if not i then break end
			if i.what ~= "C" then
				local k = i.source .. ":" .. i.linedefined
				if level == 2 or not fnName[k] then fnName[k] = fnName[k] or i.name or false end
				if level == 2 then
					fnSelf[k] = (fnSelf[k] or 0) + step
					if dt > 0 then fnMs[k] = (fnMs[k] or 0) + dt * 1000 end
				end
				if stamp[k] ~= stampN then
					stamp[k] = stampN
					fnIncl[k] = (fnIncl[k] or 0) + step
					sliceIncl[k] = (sliceIncl[k] or 0) + step
				end
			end
			level = level + 1
		end
		lastT = clock() -- (the walk above is the meter's own time, not the client's)
	end

	-- one slice: fn(...) started by the fake game for this client
	local function slice(where, fn, ...)
		depth = 1
		cur = 0
		local k0
		if pass == "count" then
			collectgarbage("stop")
			k0 = collectgarbage("count")
			debug.sethook(tick, "", step)
		elseif pass == "deep" then
			sliceIncl = {}
			lastT = clock()
			debug.sethook(sample, "", step)
		end
		local t0 = clock()
		local a, b, c2 = fn(...)
		local dt = (clock() - t0) * 1000
		local kb = 0
		if pass ~= "time" then debug.sethook() end
		if pass == "count" then
			kb = collectgarbage("count") - k0
			collectgarbage("restart")
		end
		depth = 0
		m.slices = m.slices + 1
		m.ms = m.ms + dt
		m.instr = m.instr + cur
		m.kb = m.kb + kb
		local g = groupOf(where)
		local s = m.where[g]
		if not s then s = { where = g, slices = 0, ms = 0, instr = 0, kb = 0 } m.where[g] = s end
		s.slices, s.ms, s.instr, s.kb = s.slices + 1, s.ms + dt, s.instr + cur, s.kb + kb
		local cost = pass == "time" and dt or cur
		local sec = floor(w.time)
		m.secs[sec] = (m.secs[sec] or 0) + cost
		if cost > m.worst then m.worst, m.worstWhere, m.worstAt = cost, tostring(where), w.time end
		if pass == "deep" then
			-- the dearest slices, each with the functions it went through
			local list = m.worstSlices
			if #list < WORST or cost > list[#list].cost then
				list[#list + 1] = { cost = cost, where = tostring(where), at = w.time, incl = sliceIncl }
				table.sort(list, function(x, y) return x.cost > y.cost end)
				list[WORST + 1] = nil
			end
		end
		return a, b, c2
	end

	local realProtect = H.protect
	m.realProtect = realProtect
	m.protect = function(world, client, where, fn, ...)
		if client ~= c or not m.on or depth > 0 or DELIVERY[where] then return realProtect(world, client, where, fn, ...) end
		return slice(where, realProtect, world, client, where, fn, ...)
	end
	H.protect = m.protect
	local realChat = c.chatEvent
	m.realChat = rawget(c, "chatEvent")
	c.chatEvent = function(self, ...)
		if not m.on or depth > 0 then return realChat(self, ...) end
		return slice("chat filters", realChat, self, ...)
	end
	return m
end

function Meter:start()
	self.on = true
	self.t0 = self.w.time
end

function Meter:stop()
	self.on = false
	self.t1 = self.w.time
end

function Meter:close()
	self.on = false
	if H.protect == self.protect then H.protect = self.realProtect end
	self.c.chatEvent = self.realChat
end

function Meter:figures()
	local t0, t1 = self.t0 or self.w.time, self.t1 or self.w.time
	local seconds = math.max(1e-9, t1 - t0)
	local per = {}
	for sec = floor(t0), floor(t1) - 1 do per[#per + 1] = self.secs[sec] or 0 end
	local out = { pass = self.pass, seconds = t1 - t0, slices = self.slices, ms = self.ms, instr = self.instr, kb = self.kb,
		msPerSec = self.ms / seconds, instrPerSec = self.instr / seconds, kbPerSec = self.kb / seconds, perSec = stats(per),
		worst = { cost = self.worst, where = self.worstWhere, at = self.worstAt and (self.worstAt - t0) or nil }, byWhere = {} }
	for _, s in pairs(self.where) do out.byWhere[#out.byWhere + 1] = s end
	local key = self.pass == "time" and "ms" or "instr"
	table.sort(out.byWhere, function(a, b) if a[key] ~= b[key] then return a[key] > b[key] end return a.where < b.where end)
	if self.pass == "deep" then
		local fns, files, byFile = {}, {}, {}
		for k, incl in pairs(self.fnIncl) do
			local src, line = k:match("^(.*):(%-?%d+)$")
			local file = shortSrc(src)
			local selfN = self.fnSelf[k] or 0
			fns[#fns + 1] = { where = file .. ":" .. line, name = self.fnName[k] or nil, self = selfN, incl = incl, ms = self.fnMs[k] or 0 }
			local f = byFile[file]
			if not f then f = { file = file, self = 0, ms = 0 } byFile[file] = f files[#files + 1] = f end
			f.self, f.ms = f.self + selfN, f.ms + (self.fnMs[k] or 0)
		end
		table.sort(fns, function(a, b) if a.self ~= b.self then return a.self > b.self end return a.where < b.where end)
		table.sort(files, function(a, b) if a.self ~= b.self then return a.self > b.self end return a.file < b.file end)
		out.fns, out.files = fns, files
		-- the dearest slices: { cost, where, at, fns = { { where, name, incl } } (the addon's functions, dearest first) }
		out.worstSlices = {}
		for i, s in ipairs(self.worstSlices) do
			local list = {}
			for k, incl in pairs(s.incl) do
				local src, line = k:match("^(.*):(%-?%d+)$")
				local file = shortSrc(src)
				if file:sub(1, 6) == "Wuber/" then list[#list + 1] = { where = file .. ":" .. line, name = self.fnName[k] or nil, incl = incl } end
			end
			table.sort(list, function(a, b) if a.incl ~= b.incl then return a.incl > b.incl end return a.where < b.where end)
			out.worstSlices[i] = { cost = s.cost, where = s.where, at = s.at - t0, fns = list }
		end
	end
	return out
end

---------------------------------------------------------------------------
-- The client's own data
---------------------------------------------------------------------------
-- An estimate in bytes of the Lua data the addon of client c holds, by where it hangs:
--   "saved WuberDB.<key>[.<key>]"   the saved variables (what is written to disk at logout and read at every login)
--   "W.<field>"                     a table in the addon's own table
--   "<file>:<name>"                 a table a function of that file keeps as an upvalue (a file's own "local x = {}")
-- A table or string is counted once, for the first label that reaches it (the saved variables first). The sizes are those
-- of a 64-bit Lua 5.1: 64 bytes a table, 16 an array slot, 40 a hash slot (rounded up to a power of two), 25 and its
-- length a string, 40 a function. Not counted: the game's own objects behind frames and textures, the other addons, and
-- strings shared with them. Compare two snapshots; a single figure is rough.
local SAVED_NAMES = { "WuberDB" }

function FC.heap(c)
	local w = c.world
	local seen = {}
	for _, t in ipairs({ H, H.state, w, c, c.env, _G, package.loaded, c.player }) do
		if type(t) == "table" then seen[t] = true end
	end
	local by, total, saved = {}, 0, 0
	local fnQueue, fnAt = {}, 1
	local function isAddon(fn)
		local i = getinfo(fn, "S")
		if not i or i.what == "C" then return false end
		local src = shortSrc(i.source)
		return src:sub(1, 6) == "Wuber/", src
	end
	local function walk(root)
		local bytes = 0
		local stack, n = { root }, 1
		while n > 0 do
			local v = stack[n]
			stack[n] = nil
			n = n - 1
			local t = type(v)
			if t == "string" then
				if not seen[v] then seen[v] = true bytes = bytes + 25 + #v end
			elseif t == "table" then
				if not seen[v] then
					seen[v] = true
					local arr, count = #v, 0
					for k, x in pairs(v) do
						count = count + 1
						local tk = type(k)
						if tk == "string" or tk == "table" or tk == "function" then n = n + 1 stack[n] = k end
						local tx = type(x)
						if tx == "string" or tx == "table" or tx == "function" then n = n + 1 stack[n] = x end
					end
					local hash = count - arr
					if hash < 0 then hash = 0 end
					local slots = 0
					if hash > 0 then slots = 1 while slots < hash do slots = slots * 2 end end
					bytes = bytes + 64 + 16 * arr + 40 * slots
				end
			elseif t == "function" then
				if not seen[v] then
					seen[v] = true
					if isAddon(v) then
						bytes = bytes + 40
						fnQueue[#fnQueue + 1] = v
					end
				end
			end
		end
		return bytes
	end
	local function add(label, bytes, isSaved)
		if bytes <= 0 then return end
		by[label] = (by[label] or 0) + bytes
		total = total + bytes
		if isSaved then saved = saved + bytes end
	end
	-- the saved variables, two levels of keys
	for _, name in ipairs(SAVED_NAMES) do
		local db = rawget(c.env, name)
		if type(db) == "table" then
			seen[db] = true
			for k, v in pairs(db) do
				local label = "saved " .. name .. "." .. tostring(k)
				if type(v) == "table" and not seen[v] then
					seen[v] = true
					-- (a table of many keys, as one entry a player, stays one label)
					local keys = 0
					for _ in pairs(v) do keys = keys + 1 end
					local own = 64
					for k2, v2 in pairs(v) do
						own = own + 40
						if type(k2) == "string" and not seen[k2] then seen[k2] = true own = own + 25 + #k2 end
						if type(v2) == "table" and keys <= 16 then add(label .. "." .. tostring(k2), walk(v2), true) else own = own + walk(v2) end
					end
					add(label, own, true)
				else
					add(label, walk(v) + 40, true)
				end
			end
		end
	end
	-- the addon's own table, then every table its functions keep
	local W = c.W
	if type(W) == "table" then
		seen[W] = true
		for k, v in pairs(W) do
			if type(v) == "function" then walk(v) else add("W." .. tostring(k), walk(v)) end
		end
	end
	while fnAt <= #fnQueue do
		local fn = fnQueue[fnAt]
		fnAt = fnAt + 1
		local _, src = isAddon(fn)
		local i = 1
		while true do
			local name, v = debug.getupvalue(fn, i)
			if not name then break end
			local tv = type(v)
			if tv == "table" or tv == "function" or tv == "string" then add(src .. ":" .. name, walk(v)) end
			i = i + 1
		end
	end
	return { total = total, saved = saved, by = by }
end

-- The labels that grew most between two FloodCost.heap results: { { label, from, to, grew } }, and the totals.
function FC.heapDiff(a, b)
	local rows = {}
	for label, bytes in pairs(b.by) do
		local from = a.by[label] or 0
		if bytes ~= from then rows[#rows + 1] = { label = label, from = from, to = bytes, grew = bytes - from } end
	end
	for label, bytes in pairs(a.by) do
		if b.by[label] == nil then rows[#rows + 1] = { label = label, from = bytes, to = 0, grew = -bytes } end
	end
	table.sort(rows, function(x, y) if x.grew ~= y.grew then return x.grew > y.grew end return x.label < y.label end)
	return rows, { total = b.total - a.total, saved = b.saved - a.saved }
end

return FC
end
