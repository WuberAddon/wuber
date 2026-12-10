-- tests/lib/swarm.lua: many simulated Wuber players in the fake game, and the traffic they make, measured.
--
-- local Swarm = dofile(dir .. "/lib/swarm.lua")(H)        (H = tests/harness.lua's table)
--
-- Parts (each one is usable alone):
--   Swarm.fastClock(w)      the world's timers in a binary heap, on the world INSTANCE (harness.lua is not touched):
--                           same rules as World:after / World:advance, cost grows with the number of timers' log, not square
--   Swarm.logText(w)        the addon log as one text (from, chat type, target, text, time, result): what the proofs compare
-- The light clients, the accounting, the scenario engine and the metrics are added below as the harness grows.
-- Everything is deterministic: the same seed and the same code give the same run, byte for byte.
return function(H)
local Swarm = {}
local World = H.World
local floor = math.floor

---------------------------------------------------------------------------
-- The fast clock
---------------------------------------------------------------------------
-- Stock World:advance looks through the whole timer list for every event, so its cost grows with the square of the
-- client count. Here the timers sit in a heap ordered by (time, sequence), the same order the stock clock picks them in.
-- What stays exactly as stock: the minimum delay, repeating timers (new sequence at every repeat, "iterations"), a
-- cancelled timer or a timer of a dead client is taken off the list and skipped (the clock still moves to its time), the
-- errors are caught by H.protect, a frame (OnUpdate scripts, animations) is stepped every frameStep seconds and goes
-- before a timer due at the same instant. What is skipped: the walk over the clients' frames while no client has an
-- OnUpdate script or a playing animation (a frame then only counts: w.drawn).

local function less(a, b) return a.at < b.at or (a.at == b.at and a.seq < b.seq) end

local function heapPush(h, t)
	local n = #h + 1
	while n > 1 do
		local p = floor(n / 2)
		local parent = h[p]
		if less(t, parent) then h[n] = parent n = p else break end
	end
	h[n] = t
end

local function heapPop(h)
	local top = h[1]
	local last = h[#h]
	h[#h] = nil
	local n = #h
	if n > 0 then
		local i = 1
		while true do
			local c = i * 2
			if c > n then break end
			if c < n and less(h[c + 1], h[c]) then c = c + 1 end
			if less(h[c], last) then h[i] = h[c] i = c else break end
		end
		h[i] = last
	end
	return top
end

-- the clients that have, or ever had, an OnUpdate script or a playing animation, in the order the clients were made
local function watchFrames(w, c)
	if c.swarmSeq then return end
	w.swarmClientSeq = (w.swarmClientSeq or 0) + 1
	c.swarmSeq = w.swarmClientSeq
	local function mark()
		if c.swarmFramer then return end
		c.swarmFramer = true
		local list = w.swarmFramers
		local at = #list + 1
		for i, o in ipairs(list) do
			if o.swarmSeq > c.swarmSeq then at = i break end
		end
		table.insert(list, at, c)
	end
	local trap = { __newindex = function(t, k, v) rawset(t, k, v) mark() end }
	setmetatable(c.updaters, trap)
	setmetatable(c.playing, trap)
	if #c.updaters > 0 or next(c.playing) ~= nil then mark() end
end

function Swarm.fastClock(w)
	if w.swarmFast then return w end
	w.swarmFast = true
	local stock = w.timers
	local heap = {}
	w.timers = heap
	w.swarmFramers = {}
	local sub = { clients = w.swarmFramers, drawn = 0 }

	function w.after(self, delay, fn, client, where)
		self.seq = self.seq + 1
		-- as in the game, a timer fires on a later frame at the earliest (never at the same instant)
		local t = { at = self.time + math.max(H.MIN_TIMER, delay or 0), fn = fn, seq = self.seq, client = client, where = where or "timer" }
		heapPush(heap, t)
		return t
	end

	local realAdd = World.addClient
	function w.addClient(self, name, opts)
		local c = realAdd(self, name, opts)
		watchFrames(self, c)
		return c
	end

	local function step(self, dt)
		local fr = self.swarmFramers
		if #fr == 0 then
			self.drawn = (self.drawn or 0) + 1
			return
		end
		-- the stock frame function, on the clients that can have something to run
		for i = #fr, 1, -1 do
			if not fr[i].alive then table.remove(fr, i) end
		end
		sub.drawn = self.drawn or 0
		World.frame(sub, dt)
		self.drawn = sub.drawn
	end

	function w.advance(self, seconds)
		local target = self.time + seconds
		while true do
			local best = heap[1]
			if best and best.at > target then best = nil end
			local nextFrame = self.lastFrame + self.frameStep
			if nextFrame <= target and (not best or nextFrame <= best.at) then
				self.time = nextFrame
				self.lastFrame = nextFrame
				step(self, self.frameStep)
			elseif best then
				heapPop(heap)
				if best.at > self.time then self.time = best.at end
				if not best.cancelled and (not best.client or best.client.alive) then
					if best.every then
						self.seq = self.seq + 1
						best.at, best.seq = self.time + best.every, self.seq
						if best.iterations then
							best.iterations = best.iterations - 1
							if best.iterations > 0 then heapPush(heap, best) end
						else
							heapPush(heap, best)
						end
					end
					H.protect(self, best.client, best.where, best.fn)
				end
			else
				break
			end
		end
		self.time = target
	end

	-- timers and clients that exist already join the heap and the frame list
	for _, t in ipairs(stock) do heapPush(heap, t) end
	for _, c in ipairs(w.clients) do watchFrames(w, c) end
	return w
end

---------------------------------------------------------------------------
-- The addon log as text
---------------------------------------------------------------------------

function Swarm.logText(w)
	local out = {}
	for i, e in ipairs(w.addonLog) do
		out[i] = table.concat({ tostring(e.from), tostring(e.chatType), tostring(e.target), tostring(e.text),
			string.format("%.17g", e.at or -1), tostring(e.result), e.dropped and "dropped" or "" }, "|")
	end
	return table.concat(out, "\n")
end

return Swarm
end
