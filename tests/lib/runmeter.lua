-- tests/lib/runmeter.lua: what ONE script run of Wuber costs in the fake game.
-- The game stops a script that runs too long in one go ("script ran too long"): one event handler, one timer, one
-- OnUpdate call or one click, with everything it calls. This meter counts the work of each such run, with counters
-- only (no clock), so the numbers are the same on every machine and a test can hold a run to a written budget.
--   local M = dofile(root .. "/tests/lib/runmeter.lua")(H)
--   local sess = M.open(c)                 -- c: the client to watch (nil: every client, e.g. to watch a login)
--   sess:run("open the window", function() c.W.UI.Toggle(true) end)   -- a call made by the test stands for one run
--   w:advance(1)                           -- every run the fake game starts (events, timers, OnUpdate, scripts) is counted too
--   local r = sess:worst()                 -- the costliest run so far: { where, ops, api, new, cost }
--   sess:reset()  sess:close()             -- close puts the fake game's functions back
--   sess.deep = true                       -- each run also lists the addon functions it spent its instructions in (r.hot)
--   sess:peek()                            -- inside a run: its ops, api, new so far (to split one long run into its parts)
-- One run:
--   ops   VM instructions executed in the addon's own Lua files (Wuber/, never the Lab), sampled every M.STEP
--         instructions; the fake game's own work is not counted, and neither is the text measuring the fake game
--         borrows from the addon (in the real game that work is the client's)
--   api   calls of widget methods (SetText, SetPoint, Show, GetStringWidth ... every method of every widget class)
--   new   widgets created (frames, font strings, textures)
--   cost  one number for sorting: M.cost(r) = ops / 1000 + api + 10 * new (a thousand instructions, one widget call and
--         a tenth of a new widget weigh about the same in the real game; a guess, good for comparing, not for quoting as ms)
-- A script the fake game starts while another is running (an OnShow inside a Show) belongs to the outer run, as in the game.
return function(H)
local S = H.state
local M = { STEP = 100 }
local classes = type(H.classes) == "table" and type(H.classes.Frame) == "table" and H.classes or nil
M.ok = classes ~= nil

function M.cost(r) return r.ops / 1000 + r.api + 10 * r.new end

local function addonPath(src)
	src = tostring(src or ""):gsub("\\", "/")
	if src:find("WuberLab", 1, true) then return nil end
	return src:match("(Wuber/.*)$")
end

local kinds = setmetatable({}, { __mode = "k" })
local function isAddon(f)
	local k = kinds[f]
	if k == nil then
		local i = debug.getinfo(f, "S")
		k = i ~= nil and i.what ~= "C" and addonPath(i.source) ~= nil
		kinds[f] = k
	end
	return k
end

local cur -- the run being counted now
local open -- the session that is open (one at a time)

local Sess = {}
Sess.__index = Sess

local function widgetCount(sess)
	if sess.c then return #sess.c.widgets end
	local n = 0
	for _, c in ipairs(sess.w and sess.w.clients or {}) do n = n + #c.widgets end
	return n
end

local function begin(sess, where)
	cur = { where = where, ops = 0, api = 0, new = 0, client = sess.c, w0 = widgetCount(sess), hot = sess.deep and {} or nil }
	return cur
end
local function finish(sess, r)
	cur = nil
	r.ops = r.ops * M.STEP
	r.new = widgetCount(sess) - r.w0
	r.w0, r.client = nil, nil
	r.cost = M.cost(r)
	if r.hot then
		-- (sess.deep) the addon functions the run spent its instructions in: { { where = "Wuber/..:line", ops = n } }, most first
		local list = {}
		for f, n in pairs(r.hot) do
			local i = debug.getinfo(f, "S")
			list[#list + 1] = { where = (addonPath(i.source) or "?") .. ":" .. tostring(i.linedefined), ops = n * M.STEP }
		end
		table.sort(list, function(a, b) if a.ops ~= b.ops then return a.ops > b.ops end return a.where < b.where end)
		for i = #list, 9, -1 do list[i] = nil end
		r.hot = list
	end
	sess.n = sess.n + 1
	local runs = sess.runs
	runs[#runs + 1] = r
	-- keep the costliest 40 (a long scene makes thousands of small runs)
	if #runs > 80 then
		table.sort(runs, function(a, b) return a.cost > b.cost end)
		for i = #runs, 41, -1 do runs[i] = nil end
	end
	return r
end

-- M.open(c, w): c the client to watch, or nil with w (the world) to watch every client
function M.open(c, w)
	if open then error("runmeter: a session is open already", 2) end
	if not M.ok then error("runmeter: the harness's widget classes were not found", 2) end
	local sess = setmetatable({ c = c, w = w or (c and c.world), runs = {}, n = 0, saved = {}, borrowed = 0 }, Sess)
	open = sess
	-- every widget method counts as one call (tail calls: no extra stack level, the fake's own checks see the same callers)
	for _, cls in pairs(classes) do
		for name, f in pairs(cls) do
			if type(f) == "function" and type(name) == "string" and name:match("^%u") then
				sess.saved[#sess.saved + 1] = { cls, name, f }
				cls[name] = function(self, ...)
					local r = cur
					if r then
						local s = S[self]
						if s and (r.client == nil or s.client == r.client) then r.api = r.api + 1 end
					end
					return f(self, ...)
				end
			end
		end
	end
	-- every run the fake game starts: events, timers, OnUpdate and the other scripts all go through H.protect
	sess.protect = H.protect
	local protect = H.protect
	H.protect = function(world, client, where, fn, ...)
		if cur or (sess.c and client ~= sess.c) or (not sess.c and world ~= sess.w) then return protect(world, client, where, fn, ...) end
		local r = begin(sess, where)
		local ok = protect(world, client, where, fn, ...)
		finish(sess, r)
		return ok
	end
	-- the fake game answers a text's width with the addon's own measure: that work is the client's in the real game
	local th = c and c.W and c.W.Theme
	if type(th) == "table" and type(th.MeasureText) == "function" then
		local measure = th.MeasureText
		sess.theme, sess.measure = th, measure
		th.MeasureText = function(...)
			local i = debug.getinfo(2, "S")
			if not (i and i.what == "C") then return measure(...) end -- the addon's own call
			sess.borrowed = sess.borrowed + 1
			local a = measure(...)
			sess.borrowed = sess.borrowed - 1
			return a
		end
	end
	debug.sethook(function()
		local r = cur
		if not r or sess.borrowed > 0 then return end
		local i = debug.getinfo(2, "f")
		if i and isAddon(i.func) then
			r.ops = r.ops + 1
			if r.hot then r.hot[i.func] = (r.hot[i.func] or 0) + 1 end
		end
	end, "", M.STEP)
	return sess
end

-- a call the test makes itself, as one run (a click's handler, a slash command)
function Sess:run(where, fn, ...)
	if cur then return fn(...) end
	local r = begin(self, where)
	local ok, err = pcall(fn, ...)
	finish(self, r)
	if not ok then error(err, 0) end
	return r
end

-- the run going on now, so far: ops, api, new (for a breakdown of one long run by its parts); zeros outside a run
function Sess:peek()
	local r = cur
	if not r then return 0, 0, 0 end
	return r.ops * M.STEP, r.api, widgetCount(self) - r.w0
end

-- the costliest run so far (by: "cost" (default), "ops", "api" or "new"); nil when nothing ran
function Sess:worst(by)
	by = by or "cost"
	local best
	for _, r in ipairs(self.runs) do
		if not best or r[by] > best[by] then best = r end
	end
	return best
end

-- the costliest n runs, costliest first
function Sess:top(n)
	local list = {}
	for _, r in ipairs(self.runs) do list[#list + 1] = r end
	table.sort(list, function(a, b) return a.cost > b.cost end)
	for i = #list, (n or 5) + 1, -1 do list[i] = nil end
	return list
end

function Sess:reset() self.runs, self.n = {}, 0 end

function Sess:close()
	if open ~= self then return end
	debug.sethook()
	cur, open = nil, nil
	for _, x in ipairs(self.saved) do x[1][x[2]] = x[3] end
	self.saved = {}
	H.protect = self.protect
	if self.theme then self.theme.MeasureText = self.measure end
end

function M.line(r)
	if not r then return "nothing ran" end
	return ("%d instructions, %d widget calls, %d new widgets (%s)"):format(r.ops, r.api, r.new, tostring(r.where))
end

return M
end
