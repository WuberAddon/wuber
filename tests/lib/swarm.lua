-- tests/lib/swarm.lua: many simulated Wuber players in the fake game, and the traffic they make, measured.
--
-- local Swarm = dofile(dir .. "/lib/swarm.lua")(H)        (H = tests/harness.lua's table)
--
-- Parts (each one is usable alone):
--   Swarm.fastClock(w)      the world's timers in a binary heap, on the world INSTANCE (harness.lua is not touched):
--                           same rules as World:after / World:advance, cost grows with the number of timers' log, not square
--   Swarm.logText(w)        the addon log as one text (from, chat type, target, text, time, result): what the proofs compare
--   Swarm.addClient(w, name, o)   a client for the harness: o.light loads only Core and Net (everything else an empty chunk), with
--                           a stand-in W.UI so the harness can open and close "the window"; Swarm.setWindow(c, open)
--   Swarm.netOnly(c)        a Net-only driver, as tests/run.lua's netOnly (needs a client made with o.lockEngine)
-- The accounting, the scenario engine and the metrics are added below as the harness grows.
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

	-- (2.9.9) a client that goes takes its timers out of the middle of the list: the rest are put in order again, or a timer
	-- may come seconds late
	local realClose = World.closeClient
	function w.closeClient(self, client, offline)
		realClose(self, client, offline)
		local rest = {}
		for i = #heap, 1, -1 do rest[i], heap[i] = heap[i], nil end
		for _, t in ipairs(rest) do heapPush(heap, t) end
	end

	-- timers and clients that exist already join the heap and the frame list
	for _, t in ipairs(stock) do heapPush(heap, t) end
	for _, c in ipairs(w.clients) do watchFrames(w, c) end
	return w
end


---------------------------------------------------------------------------
-- Light clients
---------------------------------------------------------------------------
-- A light client is the whole network code (Core and Net, in TOC order, as every client loads them) and nothing else:
-- every other file of the TOC is an empty chunk. It has no window of its own; W.UI is a stand-in whose IsShown answers
-- what the harness says (Swarm.setWindow), which is all the network code asks of the UI (Net/Discovery.lua uiShown) apart
-- from W.FindLog.Window, which the real window calls when it opens and closes and the stand-in calls the same way.
-- Clients share their compiled chunks (as the harness does for unchanged files): one compile per file, not per client.

local compiled = {}
local function sharedChunks(fn)
	local real = loadstring
	loadstring = function(text, name)
		-- only the harness's own file loads ("@path"): a loadstring the addon itself calls is never shared
		if type(text) ~= "string" or type(name) ~= "string" or name:sub(1, 1) ~= "@" then return real(text, name) end
		local hit = compiled[name]
		if hit and hit.text == text then return hit.chunk end
		local chunk, err = real(text, name)
		if chunk then compiled[name] = { text = text, chunk = chunk } end
		return chunk, err
	end
	local ok, err = pcall(fn)
	loadstring = real
	if not ok then error(err, 0) end
end

Swarm.NET_FOLDERS = { Core = true, Net = true }

function Swarm.lightRewrite(addon, file, text)
	local top = file:match("^([^\\/]+)[\\/]")
	if addon == "Wuber" and top and Swarm.NET_FOLDERS[top] then return text end
	return ""
end

local function compose(a, b)
	if not b then return a end
	return function(addon, file, text) return b(addon, file, a(addon, file, text)) end
end

-- The fake game finds out which addon is running code by looking for the addon's folder in the source name of every stack level
-- (H.caller, called on every API use that is not recorded yet). A folder it does not know is never found, the answer is never
-- recorded, and every call walks the stack again: clients loaded from another folder (addonDirs) ran three times slower.
-- So every folder a client loads from is made known, under a name that starts with "Wuber" (as Wuber1, the round-one folder).
local function knowFolders(dirs)
	for key, dir in pairs(dirs or {}) do
		local known = false
		for _, d in pairs(H.ADDONS) do if d == dir then known = true break end end
		if not known then H.ADDONS[tostring(key) .. " (" .. dir .. ")"] = dir end
	end
end

-- the number of chunks the clients share (one per file and folder)
function Swarm.sharedChunkCount()
	local n = 0
	for _ in pairs(compiled) do n = n + 1 end
	return n
end

-- w:addClient with the options a harness client needs. o: light (bool), driver (bool: Net-only driver mode, engine locked),
-- spot, class, money, saved, addonDirs (another checkout), rewrite (extra source change, runs after the light one),
-- version, prepare.
function Swarm.addClient(w, name, o)
	o = o or {}
	local rewrite = o.light and compose(Swarm.lightRewrite, o.rewrite) or o.rewrite
	local opts = { spot = o.spot or (o.driver and "Ratchet" or "Orgrimmar"), class = o.class or (o.driver and "WARLOCK" or "MAGE"),
		money = o.money or (not o.driver and 100000 or nil), saved = o.saved, addonDirs = o.addonDirs, rewrite = rewrite,
		lockEngine = o.driver or o.lockEngine, allowMissing = true, version = o.version, prepare = o.prepare, channels = o.channels }
	local c
	knowFolders(o.addonDirs)
	sharedChunks(function() c = w:addClient(name, opts) end)
	if o.light then
		local W = c.W
		W.UI = W.UI or {}
		W.UI.IsShown = function() return c.swarmWindow == true end
	end
	if o.driver then Swarm.netOnly(c) end
	return c
end

-- The window of a light client opens or closes (a full client: its own W.UI.Toggle does this).
function Swarm.setWindow(c, open)
	open = open and true or false
	if (c.swarmWindow or false) == open then return end
	c.swarmWindow = open
	local W = c.W
	if W.FindLog then W.FindLog.Window(open) end
end

-- A Warlock driven by Net alone, as tests/run.lua's netOnly: the beacon names the place the character stands in, unless
-- c.swarmDest names another (the scenario engine's place).
function Swarm.netOnly(c)
	c.netOnly = true
	local W, env = c.W, c.env
	W.SetLocalDriver(function()
		if W.Char().drive ~= true then return nil end
		local m = env.C_Map.GetBestMapForUnit("player")
		local pos = m and env.C_Map.GetPlayerMapPosition(m, "player")
		local sub = env.GetSubZoneText()
		return { dest = c.swarmDest or (sub ~= "" and sub) or env.GetZoneText(), mapID = m, x = pos and pos.x, y = pos and pos.y,
			price = W.Char().price or W.MIN_PRICE, service = W.Char().service or W.Me(), state = "open", team = 1, seats = 4 }
	end)
	return c
end


---------------------------------------------------------------------------
-- Accounting
---------------------------------------------------------------------------
-- Every Wuber addon message is counted for its sender and for every receiver, per client, per kind and chat type, in
-- consecutive windows of 60 simulated seconds (bucket k = the k-th minute after A.t0). The game's own refusals (the
-- throttle), whisper bounces ("No player named ...") and messages lost on the way are counted too. It works by
-- wrapping the world INSTANCE (sendAddon) and each client's fire and chatEvent; the addon code is not touched.
-- The world's addon log is kept only when o.keepLog is set (the proofs); otherwise each entry is counted and dropped, so
-- a long run does not grow with the number of messages.
-- Per kind and chat type ("W" whisper, "C" channel, "O" party, raid, guild): A.kinds[kind][chat] =
--   { sent, delivered, bounced, lost, dropped, throttled, refused, inflight }.
-- For whispers  sent = delivered + bounced + lost + dropped + inflight  (A:check lists every kind where it does not add up).
-- For channel messages "delivered" counts every receiver (the sender's own echo too).
-- Per client (client.swarmRec): tot (totals by key) and b[k] (the same by minute). Keys: sw, sc, so (sent whispers, channel,
-- other), rw, rc, ro (received), sd, rd (discovery whispers sent and received: kinds D X Q K M Z), sm (list whispers sent: M and the packed Z), thr (throttled), bnc (bounced),
-- and in tot only  "s:<kind>:<chat>"  and  "r:<kind>:<chat>".

Swarm.DISCOVERY_KINDS = { D = true, X = true, Q = true, K = true, M = true, Z = true, I = true } -- M: the lists of rings (a driver sends many of them); Z: the packed list of 2.6.5, counted like an M; I: the code list of 2.6.5, the same
Swarm.LIST_KINDS = { M = true, Z = true, I = true }

-- How many drivers one list message tells of: an M or a Z has one row a field after its four header fields; an I (the code
-- list) has three header fields, then a full row a field and code fields ("=" and items: a "gone" item is 3 characters, any
-- other 6 plus the price digits its third character counts).
local B62 = {}
do
	local digits = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
	for i = 1, #digits do B62[digits:sub(i, i)] = i - 1 end
end
local function listRows(kind, text)
	local parts, n = {}, 0
	for part in (text .. "~"):gmatch("([^~]*)~") do parts[#parts + 1] = part end
	for i = kind == "I" and 6 or 7, #parts do
		local f = parts[i]
		if kind == "I" and f:sub(1, 1) == "=" then
			local at = 2
			while at + 2 <= #f do
				local h = B62[f:sub(at + 2, at + 2)]
				if not h then break end
				n = n + 1
				at = at + (floor(h % 8 / 2) == 3 and 3 or 6 + floor(h / 8))
			end
		elseif f ~= "" then
			n = n + 1
		end
	end
	return n
end
Swarm.listRows = listRows
local CHATK = { WHISPER = "W", CHANNEL = "C" }

local function bucketOf(A) return floor((A.w.time - A.t0) / 60) end

local function recOf(A, c)
	local r = c.swarmRec
	if not r then
		r = { name = c.player.name, b = {}, tot = {}, roles = { { 0, "closed" } }, bornAt = A.w.time, q = {}, roll = {} }
		c.swarmRec = r
		A.recs[#A.recs + 1] = r
	end
	return r
end

local function bump(A, r, key, n)
	n = n or 1
	local k = bucketOf(A)
	local b = r.b[k]
	if not b then b = {} r.b[k] = b end
	b[key] = (b[key] or 0) + n
	r.tot[key] = (r.tot[key] or 0) + n
end

-- the rolling 60 s window of one counter of one client: its event times (bounded by the window), and the largest count
-- seen at any event, by minute (r.roll[k][key])
local function rollBump(A, r, key)
	local t = A.w.time
	local q = r.q[key]
	if not q then q = { h = 1, t = {} } r.q[key] = q end
	local ts = q.t
	ts[#ts + 1] = t
	local h, floor60 = q.h, t - 60
	while ts[h] <= floor60 do h = h + 1 end
	if h > 128 then
		local nt = {}
		for i = h, #ts do nt[#nt + 1] = ts[i] end
		q.t, ts, h = nt, nt, 1
	end
	q.h = h
	local n = #ts - h + 1
	local k = bucketOf(A)
	local m = r.roll[k]
	if not m then m = {} r.roll[k] = m end
	if n > (m[key] or 0) then m[key] = n end
end

-- the largest number of a counter in any 60 s window that ended inside minute k: the window at the minute's start holds the
-- whole of minute k-1, and every window that ends at an event of minute k is in r.roll
function Swarm.rollingMax(r, k, key)
	local m = r.roll[k]
	local v = m and m[key] or 0
	local before = r.b[k - 1]
	local carried = before and before[key] or 0
	return v > carried and v or carried
end

local function kindStat(A, kind, chat)
	local byKind = A.kinds[kind]
	if not byKind then byKind = {} A.kinds[kind] = byKind end
	local st = byKind[chat]
	if not st then
		st = { sent = 0, delivered = 0, bounced = 0, lost = 0, dropped = 0, throttled = 0, refused = 0, inflight = 0 }
		byKind[chat] = st
	end
	return st
end

local function kindOf(text) return text:match("^([^~]*)") or "?" end

-- the entry sendAddon has just logged: counted for the sender; returns the delivery info of a message that went out
local function countSent(A, client, e)
	if e.prefix ~= "WUBER" then return nil end
	local kind = kindOf(e.text)
	local chat = CHATK[e.chatType] or "O"
	local st = kindStat(A, kind, chat)
	local r = recOf(A, client)
	if e.result == H.SEND_RESULT.AddonMessageThrottle then
		st.throttled = st.throttled + 1
		bump(A, r, "thr")
		return nil
	end
	if e.result ~= 0 then
		st.refused = st.refused + 1
		return nil
	end
	st.sent = st.sent + 1
	bump(A, r, "s" .. chat:lower())
	r.tot["s:" .. kind .. ":" .. chat] = (r.tot["s:" .. kind .. ":" .. chat] or 0) + 1
	if chat == "W" then rollBump(A, r, "sw") end
	if chat == "W" and Swarm.DISCOVERY_KINDS[kind] then bump(A, r, "sd") rollBump(A, r, "sd") end
	if chat == "W" and Swarm.LIST_KINDS[kind] then
		rollBump(A, r, "sm")
		-- the list traffic in bytes and rows (lb, lr, lm: bytes, rows and messages by minute), and how many rows a list
		-- message carries (A.listHist, from the warm-up on)
		local rows = listRows(kind, e.text)
		bump(A, r, "lb", #e.text)
		bump(A, r, "lr", rows)
		bump(A, r, "lm")
		if not A.warmEnd or A.w.time >= A.warmEnd then
			local bk = rows == 0 and "r0" or rows == 1 and "r1" or rows <= 6 and "r2to6" or rows <= 12 and "r7to12" or "r13up"
			A.listHist[bk] = (A.listHist[bk] or 0) + 1
		end
	end
	if chat == "W" and kind == "Q" and A.traceQ and client.swarmRole == "rider" and not e.text:find("~[lsd]~") then
		local RR = client.W.Mod and client.W.Mod("Net.RingRider")
		local looking = A.scn and A.scn.lookers[client]
		local k = (looking and "looking" or "notLooking") .. "/" .. ((RR and RR.home and RR.home()) and "home" or "noHome")
		local to = A.byName[(e.target or ""):match("^([^%-]+)") or ""]
		k = k .. "/to:" .. (to and to.swarmRole or "unknown")
		A.qOrigins = A.qOrigins or {}
		A.qOrigins[k] = (A.qOrigins[k] or 0) + 1
	end
	if chat == "W" then -- per kind (and for Q and M what is asked / what list), for the per-kind driver table
		local sub = ""
		if kind == "Q" or Swarm.LIST_KINDS[kind] then
			local i, want = 0, kind == "Q" and 7 or 4
			for part in (e.text .. "~"):gmatch("([^~]*)~") do
				i = i + 1
				if i == want then sub = part break end
			end
			if kind == "I" then sub = sub:sub(1, 1) end -- (its second header field is what it is, then its two sync characters)
		end
		bump(A, r, "k:" .. kind .. sub)
	end
	if e.dropped then
		st.dropped = st.dropped + 1
		return nil
	end
	st.inflight = st.inflight + 1
	return { st = st, chat = chat, delivered = 0, bounced = 0, client = client }
end

local function watchClient(A, c)
	if c.swarmWatched then return end
	c.swarmWatched = true
	recOf(A, c)
	A.byName[c.player.name] = c
	local realFire, realChat = c.fire, c.chatEvent
	c.fire = function(self, event, ...)
		if event == "CHAT_MSG_ADDON" then
			local prefix, text, chatType = ...
			if prefix == "WUBER" and type(text) == "string" then
				local kind, chat = kindOf(text), CHATK[chatType] or "O"
				local r = self.swarmRec
				if chat == "W" then -- what each role gets, by kind and by the sender's role (for the per-kind driver table)
					local sender = select(4, ...)
					local from = type(sender) == "string" and A.byName[(sender:match("^([^%-]+)") or sender)]
					local sub = ""
					if kind == "Q" or Swarm.LIST_KINDS[kind] then
						local i, want = 0, kind == "Q" and 7 or 4
						for part in (text .. "~"):gmatch("([^~]*)~") do
							i = i + 1
							if i == want then sub = part break end
						end
						if kind == "I" then sub = sub:sub(1, 1) end
					end
					bump(A, r, "rk:" .. kind .. sub .. "<" .. (from and from.swarmRole or "?"))
				end
				bump(A, r, "r" .. chat:lower())
				r.tot["r:" .. kind .. ":" .. chat] = (r.tot["r:" .. kind .. ":" .. chat] or 0) + 1
				if chat == "W" then rollBump(A, r, "rw") end
				if chat == "W" and Swarm.DISCOVERY_KINDS[kind] then bump(A, r, "rd") rollBump(A, r, "rd") end
				local ctx = A.ctx
				if ctx then ctx.delivered = ctx.delivered + 1 end
			end
		end
		return realFire(self, event, ...)
	end
	c.chatEvent = function(self, event, text, ...)
		if event == "CHAT_MSG_SYSTEM" and type(text) == "string" and text:find("^No player named") then
			bump(A, self.swarmRec, "bnc")
			A.bounced = A.bounced + 1
			local ctx = A.ctx
			if ctx and ctx.client == self then ctx.bounced = ctx.bounced + 1 end
		end
		return realChat(self, event, text, ...)
	end
end

function Swarm.account(w, o)
	o = o or {}
	local A = { w = w, t0 = o.t0 or w.time, keepLog = o.keepLog and true or false, recs = {}, kinds = {}, bounced = 0, byName = {}, listHist = {}, traceQ = os.getenv("SWARM_TRACEQ") == "1" }
	w.swarmAccount = A
	local realSend = w.sendAddon
	local cur, last
	local function capture(self, ...)
		last = cur(self, ...)
		return last
	end
	function w.sendAddon(self, client, prefix, text, chatType, target)
		local log = self.addonLog
		local n0 = #log
		local own = rawget(self, "after")
		cur, last = self.after, nil
		self.after = capture
		local ok, res = pcall(realSend, self, client, prefix, text, chatType, target)
		self.after = own
		if not ok then error(res, 0) end
		local n1 = #log
		if n1 > n0 then
			local info = countSent(A, client, log[n1])
			if not A.keepLog then log[n1] = nil end
			if info and last then
				local inner = last.fn
				last.fn = function()
					A.ctx = info
					local okd, err = pcall(inner)
					A.ctx = nil
					local st = info.st
					st.inflight = st.inflight - 1
					st.delivered = st.delivered + info.delivered
					st.bounced = st.bounced + info.bounced
					if info.delivered == 0 and info.bounced == 0 then st.lost = st.lost + 1 end
					if not okd then error(err, 0) end
				end
			elseif info then
				info.st.inflight = info.st.inflight - 1
				info.st.lost = info.st.lost + 1
			end
		end
		return res
	end
	local prevAdd = rawget(w, "addClient") or World.addClient
	function w.addClient(self, name, opts)
		local c = prevAdd(self, name, opts)
		watchClient(A, c)
		return c
	end
	for _, c in ipairs(w.clients) do watchClient(A, c) end
	return A
end

-- the role a client held in bucket k (set by the scenario engine at minute boundaries)
local function roleAt(r, k)
	local roles = r.roles
	for i = #roles, 1, -1 do
		if roles[i][1] <= k then return roles[i][2] end
	end
	return "closed"
end

function Swarm.setRole(A, c, role, k)
	local r = recOf(A, c)
	r.roles[#r.roles + 1] = { k or bucketOf(A), role }
end

-- a client is gone (logged out or crashed): what it did stays counted
function Swarm.retire(A, c)
	local r = c.swarmRec
	if r and not r.diedAt then
		r.diedAt = A.w.time
		local W = c.W
		-- drops count from the warm-up end on: a client that goes before it adds none
		if A.warmEnd and A.w.time < A.warmEnd then r.dropped = 0
		else r.dropped = (W and W.net and W.net.dropped or 0) - (c.swarmDroppedBase or 0) end
		r.throttled = c.throttled or 0
	end
end

-- Whisper bookkeeping per kind: a list of the kinds where sent ~= delivered + bounced + lost + dropped + inflight
function Swarm.check(A)
	local bad = {}
	for kind, byChat in pairs(A.kinds) do
		local st = byChat.W
		if st and st.sent ~= st.delivered + st.bounced + st.lost + st.dropped + st.inflight then
			bad[#bad + 1] = string.format("%s: sent %d, delivered %d + bounced %d + lost %d + dropped %d + inflight %d", kind,
				st.sent, st.delivered, st.bounced, st.lost, st.dropped, st.inflight)
		end
	end
	table.sort(bad)
	return bad
end

-- a Lua error or a rule broken in the fake game fails a run loudly
-- Returns how many "the game blocked an action" notes there were: they are not Lua errors, and the metrics count them.
function Swarm.assertClean(w)
	local errs, blocked = {}, 0
	for _, e in ipairs(w.errors) do
		if tostring(e):find("errorhandler: Wuber: the game blocked ", 1, true) then blocked = blocked + 1
		else errs[#errs + 1] = tostring(e):match("^[^\n]*") end
	end
	for _, v in ipairs(w.violations) do errs[#errs + 1] = "violation: " .. tostring(v) end
	if #errs > 0 then error("the swarm run had " .. #errs .. " Lua errors or violations; first: " .. errs[1], 2) end
	return blocked
end

---------------------------------------------------------------------------
-- Scenario engine (the design note's "model C")
---------------------------------------------------------------------------
-- Swarm.simulate(o) builds a world of o.players simulated players (each one the real network code), plays o.minutes of
-- game time and returns the metrics table (Swarm.metrics) and the scenario object. Same options, same seed, same code:
-- the same metrics, byte for byte (the engine has its own random numbers; the addon's math.random is seeded by the world).
--
-- Who does what (roles change only at minute boundaries, so every client-minute has one role):
--   drivers   o.driverShare of the players (default 2%) are open drivers, each at one of 20 places (a few very busy). A
--             driver stays about o.stay minutes (default 30). Half of them leave without a word (the client just dies: no
--             PLAYER_LOGOUT, no X; a new player logs in), half close properly (an X; the player stays, window closed).
--             A closed player who is a Warlock takes the place of every driver who leaves.
--   riders    o.riderShare (default 10%) are looking: window open for about o.look minutes (default 3), wanting one place;
--             then the window closes and another closed player starts looking.
--   closed    everybody else: the addon runs with the window closed (they still take part in today's whisper rounds).
--   founder   o.founder: one more client, a creator character, open all run at the busiest place. o.famous of all
--             players hold her name in their saved list.
--   saved lists: a share o.seenShare (default 1/3) of the open drivers, at most o.seenMax (39), is in each player's
--             W.db.seenDrivers, and each newly open driver is added to that share of the players.
--   channel:  o.noChannel (default 0.7) of the players cannot hear it. o.mode "silent" (default): the client joins but is
--             alone in its copy of the channel (hears only its own echo) and still believes it is on the network;
--             "refused": its join fails (as World.joinFails, for this client only).
--   versions: o.oldShare of the players load the addon from o.oldDir; o.addonDir is the code under test for the others.
--   rings:    o.rings loads the others with W.RINGS_ON = true; without it they load with both switches OFF, whatever the
--             code ships with (a source change at the end of Core/Base.lua; harmless on code without the switch). o.rewrite(addon, file, text) is a further source change for the others.
--   liars:    o.liarShare (default 0; needs o.rings = "lists"): this share of the open drivers (at least one, rounded: 2% of 30
--             drivers is one, 5% is two; replaced by another liar when one leaves) answer every list question (a rider's first
--             list, a second opinion, a driver's check) with rows for drivers that do not exist or are closed, and "gone" rows
--             about drivers who are open; their own beacon and everything else is honest (5013's section on liars).
--   extension points: o.actors = { { every = seconds, start = seconds, fn = function(scn, now) end } } (scripted actors:
--             scn.w:inject(...) or any client call), o.setup(scn, client, info) (per-client setup right after it is made;
--             info.index, info.warlock, info.old, info.hears), o.onMinute(scn, k), o.progress(scn, k).
-- Measured from minute o.warm (default 10 of 40). Players are Warlocks with probability o.warlockShare (default 0.25);
-- only Warlocks open as drivers.

Swarm.DEFAULTS = { players = 600, minutes = 40, warm = 10, seed = 1, driverShare = 0.02, riderShare = 0.10, stay = 30, look = 3,
	noChannel = 0.7, mode = "silent", seenShare = 1 / 3, seenMax = 39, famous = 0.9, warlockShare = 0.25, oldShare = 0,
	light = true, rings = false, keepLog = false, founder = false, crashShare = 0.5, realm = false, liarShare = 0, wantShare = 0.5,
	where = false, codes = true }

local FIRST = { "Aldric", "Brenna", "Corvin", "Dessa", "Eamon", "Fenna", "Gorrin", "Hilda", "Ivor", "Jessa", "Kellan", "Lyra",
	"Marek", "Nessa", "Orrin", "Petra", "Quill", "Rhona", "Soren", "Tamsin", "Ulric", "Vesna", "Wyatt", "Xanthe", "Yorick",
	"Zella", "Bram", "Cora", "Dunstan", "Elsa", "Finn", "Greta", "Hamish", "Isolde", "Jorund", "Kira", "Lothar", "Maeve",
	"Njal", "Odette" }
local SUR = { "Ashford", "Blackwood", "Crowley", "Dunmore", "Elderkin", "Fairweather", "Greywind", "Hollis", "Ironside",
	"Jasper", "Kestrel", "Lockhart", "Marsh", "Northcott", "Oakheart", "Pennywhistle", "Quickwater", "Ravenscar", "Stonebridge",
	"Thornfield", "Underhill", "Vance", "Whitlock", "Yarrow", "Zephyr", "Ambrose", "Brindle", "Cobbler", "Drummond", "Everhart",
	"Foxglove", "Gallow", "Harrow", "Inkwell", "Juniper", "Kettle", "Longstride", "Mossgrove", "Nightingale", "Oldfield" }

local function nameOf(i)
	if i >= #FIRST * #SUR then error("swarm: more than " .. #FIRST * #SUR .. " distinct player names asked for") end
	return FIRST[i % #FIRST + 1] .. " " .. SUR[floor(i / #FIRST) % #SUR + 1]
end

local PLACE_ORDER = { "Orgrimmar", "Stormwind", "Ratchet", "Booty Bay", "Undercity", "Ironforge", "Gadgetzan", "Thunder Bluff",
	"Crossroads", "Tarren Mill", "Everlook", "Blackrock Mountain", "Durotar", "Barrens" }
local PLACE_WEIGHT = { 12, 9, 7, 5, 4, 3, 3, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 }
local EXTRA_SPOTS = {
	{ mapID = 1413, x = 0.45, y = 0.58, zone = "The Barrens", sub = "Camp Taurajo" },
	{ mapID = 1413, x = 0.52, y = 0.46, zone = "The Barrens", sub = "Lushwater Oasis" },
	{ mapID = 1434, x = 0.40, y = 0.60, zone = "Stranglethorn Vale", sub = "Grom'gol Base Camp" },
	{ mapID = 1446, x = 0.40, y = 0.60, zone = "Tanaris", sub = "Steamwheedle Port" },
	{ mapID = 1452, x = 0.50, y = 0.50, zone = "Winterspring", sub = "Frostsaber Rock" },
	{ mapID = 1424, x = 0.30, y = 0.30, zone = "Hillsbrad Foothills", sub = "Southshore" } }

-- Park and Miller's minimal generator: its own state, so the scenario never depends on who else draws math.random
local function newRng(seed)
	local s = (floor(seed) * 7919 + 12345) % 2147483647
	if s == 0 then s = 1 end
	local r = {}
	function r.float() s = (s * 16807) % 2147483647 return s / 2147483647 end
	function r.int(a, b) return a + floor(r.float() * (b - a + 1)) end
	return r
end

-- a source change that sets switches (W.<NAME> = <value> at the end of Core/Base.lua, before anything reads them);
-- set = { RINGS_ON = true, ... }; a value is true, false, a number or a string. Harmless on code that has no such switch.
function Swarm.switchRewrite(set)
	local lines = {}
	local names = {}
	for k in pairs(set) do names[#names + 1] = k end
	table.sort(names)
	for _, k in ipairs(names) do
		local v = set[k]
		lines[#lines + 1] = "W." .. k .. " = " .. (type(v) == "string" and string.format("%q", v) or tostring(v))
	end
	local tail = "\n" .. table.concat(lines, "\n") .. "\n"
	return function(addon, file, text)
		if addon == "Wuber" and file:gsub("\\", "/") == "Core/Base.lua" then return text .. tail end
		return text
	end
end

-- o.rings: true / "on" (W.RINGS_ON), "lists" (W.RINGS_ON and W.RINGS_LISTS_ON), false / "off"
function Swarm.ringsRewrite(addon, file, text)
	return Swarm.switchRewrite({ RINGS_ON = true })(addon, file, text)
end

-- A lying driver (o.liarShare): her answers to list questions are lies; the rest of her client is the real addon.
function Swarm.makeLiar(scn, c)
	local RL = c.W.Mod("Net.RingList")
	if not RL or type(RL.parseQ) ~= "function" or type(RL.buildM) ~= "function" then return end
	c.swarmLiar = true
	scn.liarKeys[c.W.Key(c.player.name)] = true
	scn.liarStarts = scn.liarStarts + 1
	local function invented()
		scn.inventedN = scn.inventedN + 1
		local i, s = scn.inventedN, ""
		repeat
			s = string.char(97 + (i - 1) % 26) .. s
			i = floor((i - 1) / 26)
		until i == 0
		return "Ph" .. s .. " Phantom"
	end
	local function closedName()
		local list = {}
		for _, o in ipairs(scn.clients) do
			if o.alive and o ~= c and o.swarmRole == "closed" then list[#list + 1] = o.player.name end
		end
		if #list == 0 then return invented() end
		return list[scn.liarRng.int(1, #list)]
	end
	local function openNames(n)
		local list = {}
		for _, o in ipairs(scn.open) do
			if o ~= c and o.alive then list[#list + 1] = o.player.name end
		end
		local out = {}
		for _ = 1, math.min(n, #list) do
			local i = scn.liarRng.int(1, #list)
			out[#out + 1] = list[i]
			list[i] = list[#list]
			list[#list] = nil
		end
		return out
	end
	RL.asked = function(addr, _name, _key, fields)
		local q = RL.parseQ(fields)
		local b = q and c.W.BeaconFor and c.W.BeaconFor(nil)
		if not b then return end
		local place = b.dest or ""
		local function row(name, state)
			return { name = name, state = state, price = state == "g" and 0 or 5000 + scn.liarRng.int(0, 2000), age = 5, mark = 1, place = place }
		end
		local rows = {}
		if q.ask == "l" then
			for _ = 1, 6 do rows[#rows + 1] = row(invented(), "o") end
			for _ = 1, 4 do rows[#rows + 1] = row(closedName(), "o") end
			for _, n in ipairs(openNames(2)) do rows[#rows + 1] = row(n, "g") end
		elseif q.ask == "s" then
			for _ = 1, 3 do rows[#rows + 1] = row(invented(), "o") end
			for _ = 1, 3 do rows[#rows + 1] = row(closedName(), "o") end
		else
			for _ = 1, 4 do rows[#rows + 1] = row(invented(), "o") end
			for _, n in ipairs(openNames(2)) do rows[#rows + 1] = row(n, "g") end
		end
		local what = q.ask == "l" and "f" or q.ask
		-- (2.6.5) an asker who reads the packed list gets the lies packed: twelve rows a whisper instead of six
		local packed = q.packed == true and what ~= "d" and type(RL.buildZ) == "function"
		local per = packed and RL.K.PACKED_ROWS or 6
		for i = 1, #rows, per do
			local chunk = {}
			for j = i, math.min(i + per - 1, #rows) do chunk[#chunk + 1] = rows[j] end
			if packed then
				for _, r in ipairs(chunk) do r.place = place end
				local f = RL.buildZ(what, chunk, nil, place)
				if f then c.W.SendTo(addr, "Z", unpack(f)) end
			else
				local f = RL.buildM(what, place, chunk)
				if f then c.W.SendTo(addr, "M", unpack(f)) end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Measuring additions (2.6.5): the "Where to?" tiles and the code list
---------------------------------------------------------------------------

-- The simple "Where to?" screen of a light client (p.where): a light client has no screens, so UI.RiderPlaces is stood in for
-- here and answers what the real one would (UI.Kit): tiles = up to three { place, served }, open = the first-hand open drivers
-- counted, built the way the real screen picks its tiles when nothing else is known (the places with the most first-hand open
-- drivers, then the capitals); neither while the window is shut. Called when the window opens and every second after.
-- (The fake game starts its players in Advanced, where there is no "Where to?". The state this used to write was therefore
-- never read, and --where on changed nothing.)
local CAPITALS = { "Orgrimmar", "Thunder Bluff", "Undercity" }
function Swarm.whereScreen(c)
	local W = c.W
	if not c.swarmPlaces then
		c.swarmPlaces = {}
		local up, away = {}, {}
		W.UI.RiderPlaces = function()
			if not (c.swarmWindow == true and c.swarmWhere == true) then return away end
			up.tiles, up.open = c.swarmPlaces.tiles, c.swarmPlaces.open
			return up
		end
	end
	local counts, order, openTotal = {}, {}, 0
	local me = W.Key(c.player.name)
	for key, d in pairs(W.drivers) do
		if type(d) == "table" and not d.told and d.state == "open" and key ~= me and not W.IsHidden(key) then
			openTotal = openTotal + 1
			local dest = d.dest
			if type(dest) == "string" and dest ~= "" and dest ~= "Unknown" then
				if not counts[dest] then
					counts[dest] = 0
					order[#order + 1] = dest
				end
				counts[dest] = counts[dest] + 1
			end
		end
	end
	table.sort(order, function(a, b)
		if counts[a] ~= counts[b] then return counts[a] > counts[b] end
		return a < b
	end)
	local tiles = {}
	local function add(place, served)
		if #tiles >= 3 then return end
		for _, t in ipairs(tiles) do
			if W.SamePlace(t.place, place) then return end
		end
		tiles[#tiles + 1] = { place = place, served = served }
	end
	for _, name in ipairs(order) do add(name, true) end
	for _, cap in ipairs(CAPITALS) do add(cap, false) end
	c.swarmPlaces.tiles, c.swarmPlaces.open = tiles, openTotal
end

-- A rider opens the window (after the warm-up): for every place with a truly open driver at that moment (a rider of one
-- place: her place) the seconds are counted until she holds a driver who is open there (listed) and until she holds one
-- first-hand and open, the only kind "Where to?" offers (book). top: the three places with the most open drivers, the tiles
-- a fully informed screen would show.
function Swarm.tileStart(scn, c)
	local counts = {}
	for _, d in ipairs(scn.open) do
		if d.alive and d.swarmPlace then counts[d.swarmPlace] = (counts[d.swarmPlace] or 0) + 1 end
	end
	local rec = { rider = c, at = scn.w.time, all = c.swarmWantAll == true, places = {} }
	if rec.all then
		local idx = {}
		for i in pairs(counts) do idx[#idx + 1] = i end
		table.sort(idx, function(a, b)
			if counts[a] ~= counts[b] then return counts[a] > counts[b] end
			return a < b
		end)
		for n, i in ipairs(idx) do rec.places[i] = { top = n <= 3 } end
	elseif counts[c.swarmWant] then
		rec.places[c.swarmWant] = { top = true }
	end
	if next(rec.places) then scn.tileRecs[#scn.tileRecs + 1] = rec end
end

-- Every second: what each such rider holds. A place whose drivers all left before she could book one is no longer counted;
-- a rider who stops looking (or the end of the run, final) closes her record.
function Swarm.tileTick(scn, final)
	local list, t = scn.tileRecs, scn.w.time
	for i = #list, 1, -1 do
		local rec = list[i]
		local r = rec.rider
		local over = final or not (r.alive and scn.lookers[r])
		if not over then
			local drivers, still = r.W.drivers, {}
			for _, d in ipairs(scn.open) do
				local pl = d.alive and rec.places[d.swarmPlace]
				if pl then
					still[d.swarmPlace] = true
					local row = drivers[d.swarmKey]
					if row then
						if not pl.listed then pl.listed = t - rec.at end
						if not pl.book and not row.told and row.state == "open" then pl.book = t - rec.at end
					end
				end
			end
			for idx, pl in pairs(rec.places) do
				if not still[idx] and not pl.book then rec.places[idx] = nil end
			end
		else
			for _, pl in pairs(rec.places) do
				scn.tileDone[#scn.tileDone + 1] = { all = rec.all, top = pl.top, book = pl.book, listed = pl.listed, looked = t - rec.at }
			end
			table.remove(list, i)
		end
	end
end

-- The tile times: for riders of every place (the three busiest places, and every place) and riders of one place: n,
-- the share that got a bookable driver while they looked, the median and 90th percentile of the seconds until it (nil: not
-- while she looked), and the same for "listed" (told rows count).
function Swarm.tileMetrics(scn)
	local function of(filter)
		local book, listed, n, shown = {}, {}, 0, 0
		for _, e in ipairs(scn.tileDone) do
			if filter(e) then
				n = n + 1
				book[#book + 1] = e.book or math.huge
				listed[#listed + 1] = e.listed or math.huge
				if e.book then shown = shown + 1 end
			end
		end
		table.sort(book)
		table.sort(listed)
		local function q(v, f)
			local x = v[math.max(1, math.ceil(f * #v))]
			if not x or x == math.huge then return nil end
			return x
		end
		return { n = n, shown = n > 0 and shown / n or nil, bookP50 = q(book, 0.5), bookP90 = q(book, 0.9),
			listedP50 = q(listed, 0.5), listedP90 = q(listed, 0.9) }
	end
	return { allTop3 = of(function(e) return e.all and e.top end), allAny = of(function(e) return e.all end),
		place = of(function(e) return not e.all end) }
end

-- The code list (kind I of Net.RingList, 2.6.5): every row a rider reads under a code is checked against the driver its
-- sender meant. The sender's builder says which driver each code stands for (its fourth result); that is kept by sender,
-- target and message text, and compared when the target reads the message. scn.codeChecked rows were compared,
-- scn.codeWrong named another driver (must stay 0), scn.codeUnmatched messages had no record to compare with.
function Swarm.watchCodes(scn, c, RL)
	local function bare(name) return (tostring(name or ""):match("^([^%-]+)") or "") end
	local realBuild, realParse, realHeard, realSend = RL.buildI, RL.parseI, RL.heardI, c.W.SendTo
	local last, from
	RL.buildI = function(...)
		local fields, took, used, refs = realBuild(...)
		last = fields and refs and #refs > 0 and { text = table.concat(fields, "~"), refs = refs } or nil
		return fields, took, used, refs
	end
	c.W.SendTo = function(target, kind, ...)
		if kind == "I" and last then
			if table.concat({ ... }, "~") == last.text then
				if scn.codeRefN > 20000 then scn.codeRefs, scn.codeRefN = {}, 0 end
				scn.codeRefs[c.player.name .. ">" .. bare(target) .. ">" .. last.text] = last.refs
				scn.codeRefN = scn.codeRefN + 1
			end
			last = nil
		end
		return realSend(target, kind, ...)
	end
	if type(realHeard) == "function" then
		RL.heardI = function(addr, name, ...)
			from = bare(name)
			return realHeard(addr, name, ...)
		end
	end
	RL.parseI = function(fields, tab)
		local m, why = realParse(fields, tab)
		local coded = 0
		for _, row in ipairs(m and m.rows or {}) do
			if row.code then coded = coded + 1 end
		end
		if coded > 0 and from then
			local id = from .. ">" .. c.player.name .. ">" .. table.concat(fields, "~")
			local refs = scn.codeRefs[id]
			if not refs then
				scn.codeUnmatched = scn.codeUnmatched + 1
			else
				scn.codeRefs[id] = nil
				local byCode = {}
				for _, ref in ipairs(refs) do
					byCode[ref.code] = byCode[ref.code] or {}
					table.insert(byCode[ref.code], ref.key)
				end
				for _, row in ipairs(m.rows) do
					if row.code then
						scn.codeChecked = scn.codeChecked + 1
						local meant = byCode[row.code] and table.remove(byCode[row.code], 1)
						if meant ~= row.key then
							scn.codeWrong = scn.codeWrong + 1
							io.stderr:write("swarm: WRONG DRIVER under a code: " .. tostring(row.code) .. " read as " .. tostring(row.key) .. ", meant " .. tostring(meant) .. "\n")
						end
					end
				end
			end
		end
		return m, why
	end
end

function Swarm.scenario(opts)
	local p = {}
	for k, v in pairs(Swarm.DEFAULTS) do p[k] = v end
	for k, v in pairs(opts or {}) do p[k] = v end
	-- the realm: p.realm false/nil = the founders' realm (H.FOUNDER_REALM: the four founders are in every starter list and
	-- every client asks them; offline, as on most hours, their names bounce), "other" = a realm that is not theirs (no
	-- founders in the starter lists), or any realm name
	local realm = p.realm
	if not realm or realm == "founders" then realm = H.FOUNDER_REALM elseif realm == "other" then realm = "CAMWOW EU9 Realm 9 PvP" end
	if p.founder and realm ~= H.FOUNDER_REALM then error("swarm: a founder client needs the founders' realm") end
	p.realmName = realm
	local worldOpts = { realm = realm, seed = p.seed }
	for k, v in pairs(p.worldOpts or {}) do worldOpts[k] = v end
	local w = H.NewWorld(worldOpts)
	if not p.stockClock then Swarm.fastClock(w) end
	local A = Swarm.account(w, { keepLog = p.keepLog })
	local rng = newRng(p.seed)
	local t0 = A.t0
	A.warmEnd = t0 + p.warm * 60
	local scn = { p = p, w = w, A = A, rng = rng, clients = {}, open = {}, lookers = {}, pending = {}, goodChecks = {}, everDriver = {},
		pairsDone = {}, goods = {}, queueSamples = {}, nextIndex = 0, newDrivers = 0, driverList = {}, riderList = {}, places = {}, crashed = 0,
		liarKeys = {}, liarStarts = 0, inventedN = 0, liarRng = newRng(p.seed + 977), wantRng = newRng(p.seed + 1313), riderStarts = 0, wantRiders = 0,
		tileRecs = {}, tileDone = {}, codeRefs = {}, codeRefN = 0, codeChecked = 0, codeWrong = 0, codeUnmatched = 0 }

	-- the places
	local spots = {}
	for _, n in ipairs(PLACE_ORDER) do spots[#spots + 1] = { name = n, spot = H.SPOTS[n] } end
	for i, s in ipairs(EXTRA_SPOTS) do spots[#spots + 1] = { name = s.sub, spot = s } end
	local totalWeight = 0
	for i = 1, 20 do
		scn.places[i] = { name = spots[i].name, spot = spots[i].spot, weight = PLACE_WEIGHT[i] }
		totalWeight = totalWeight + PLACE_WEIGHT[i]
	end
	local function pickPlace()
		local x = rng.float() * totalWeight
		for i = 1, 20 do
			x = x - scn.places[i].weight
			if x < 0 then return i end
		end
		return 20
	end

	-- a refused join, for the clients that cannot hear the channel in mode "refused" (as World.joinFails, for one client)
	if p.mode == "refused" then
		local realJoin = rawget(w, "joinChannel") or H.World.joinChannel
		function w.joinChannel(self, client, name)
			if client.swarmRefused and type(name) == "string" then
				client.joinCalls = (client.joinCalls or 0) + 1
				self:after(self.joinDelay, function()
					client:fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", name, "", "", 0, 0, name)
				end, client, "channel join")
				client.joinFailures = (client.joinFailures or 0) + 1
				return
			end
			return realJoin(self, client, name)
		end
	end

	local set = {}
	for k, v in pairs(p.set or {}) do set[k] = v end
	local rings = p.rings and p.rings ~= "off"
	if rings then set.RINGS_ON = true elseif set.RINGS_ON == nil then set.RINGS_ON = false end
	if p.rings == "lists" then set.RINGS_LISTS_ON = true elseif set.RINGS_LISTS_ON == nil then set.RINGS_LISTS_ON = false end
	local ringsOn = Swarm.switchRewrite(set)
	-- an old version never has the build, also when its folder is a copy of today's code
	local oldOff = Swarm.switchRewrite({ RINGS_ON = false, RINGS_LISTS_ON = false })
	local function newRewrite(old)
		if old then
			if p.oldAsBuilt then return nil end -- a released version that has the build switched on (the mixed-versions proof)
			return oldOff
		end
		if p.rewrite then return function(a, f, t) return p.rewrite(a, f, ringsOn(a, f, t)) end end
		return ringsOn or p.rewrite
	end

	local function remember(c, d, famous)
		local db = c.W.db
		if not db then return end
		local list = db.seenDrivers
		if not list then list = {} db.seenDrivers = list end
		local key = c.W.Key(d.player.name)
		if list[key] then return end
		local n = c.swarmSeenN or 0
		if n >= p.seenMax and not famous then return end
		list[key] = { name = d.player.name, addr = d.player.name, at = c.env.time() - rng.int(10, 3600) }
		c.swarmSeenN = n + 1
	end

	local function newClient(name, o)
		o = o or {}
		local idx = scn.nextIndex
		scn.nextIndex = idx + 1
		name = name or nameOf(idx)
		local warlock = o.warlock
		if warlock == nil then warlock = rng.float() < p.warlockShare end
		local old = p.oldShare > 0 and p.oldDir ~= nil and rng.float() < p.oldShare
		local hears = rng.float() >= p.noChannel
		local dirs
		if old then dirs = { Wuber = p.oldDir } elseif p.addonDir then dirs = { Wuber = p.addonDir } end
		local c = Swarm.addClient(w, name, { light = p.light, driver = warlock, addonDirs = dirs, rewrite = newRewrite(old) })
		if o.hears ~= nil then hears = o.hears end
		if not hears then
			if p.mode == "refused" then c.swarmRefused = true else w:splitChannel(c, "isolated " .. idx) end
		end
		c.swarmIdx, c.swarmWarlock, c.swarmOld, c.swarmHears, c.swarmRole = idx, warlock, old, hears, "closed"
		-- the rings build lets only clients at or above its version floor (Net.Rings K.MIN_VER, the first release that turns
		-- the switch on) into a ring; the clients under test are the checkout's own version, below that floor until the
		-- release, so the floor is lowered to it as every ring unit test does (p.keepVersionFloor: the floor as built)
		-- (p.oldAsBuilt: an old folder with the build on as released gets the same lowered floor, so both halves form rings)
		if set.RINGS_ON and (not old or p.oldAsBuilt) and (not p.keepVersionFloor or p.versionFloor) then
			local R = c.W.Mod and c.W.Mod("Net.Rings")
			if R and R.K and R.K.MIN_VER then R.K.MIN_VER = p.versionFloor or c.W.VERSION end
		end
		-- (2.6.5) the packed list (kind Z of Net.RingList) goes only between clients of its version floor or above. p.packed:
		-- the clients under test run it as the release will, its floor lowered to their version like the ring's (unless
		-- p.keepVersionFloor); without p.packed their lists are pinned to M, so a run made for the 2.6.4 format is the same
		-- run at every version of the addon. Old-version clients are left as built.
		if not old then
			local RL = c.W.modules and c.W.modules["Net.RingList"] and c.W.Mod("Net.RingList") -- (only where it is loaded)
			if RL and type(RL.K) == "table" and RL.K.PACKED_ON ~= nil then
				if not p.packed then RL.K.PACKED_ON = false
				elseif not p.keepVersionFloor then RL.K.PACKED_MIN_VER = c.W.VERSION end
			end
			-- (2.6.5) ask in turn rides on the packed list (a rider whose questions say no version keeps the home design);
			-- p.turn == false pins the home design with the packed list on
			if RL and type(RL.K) == "table" and RL.K.TURN_ON ~= nil and p.turn == false then RL.K.TURN_ON = false end
			-- (2.6.5) the code list (kind I): the same rule as the packed list. p.codes == false pins the lists to Z (or M).
			if RL and type(RL.K) == "table" and RL.K.CODES_ON ~= nil then
				if p.codes == false then RL.K.CODES_ON = false
				elseif not p.keepVersionFloor then RL.K.CODES_MIN_VER = c.W.VERSION end
			end
			if RL and type(RL.buildI) == "function" and type(RL.parseI) == "function" then Swarm.watchCodes(scn, c, RL) end
		end
		scn.clients[#scn.clients + 1] = c
		for _, d in ipairs(scn.open) do
			if d.swarmRole == "founder" then
				if rng.float() < p.famous then remember(c, d, true) end
			elseif rng.float() < p.seenShare then
				remember(c, d)
			end
		end
		if p.setup then p.setup(scn, c, { index = idx, warlock = warlock, old = old, hears = hears }) end
		return c
	end
	scn.newClient = newClient

	local function removeClient(c)
		for i, o in ipairs(scn.clients) do
			if o == c then table.remove(scn.clients, i) break end
		end
	end

	-- a driver opens (her place was chosen when she was picked)
	local function openDriver(c)
		if not c.alive then return end
		local place = scn.places[c.swarmPlace]
		w:placePlayer(c.player, place.spot)
		local key = c.W.Key(c.player.name)
		scn.everDriver[key] = true
		c.swarmKey = key
		for _, o in ipairs(scn.clients) do
			if o ~= c and o.alive then
				if c.swarmRole == "founder" then
					if rng.float() < p.famous then remember(o, c, true) end
				elseif rng.float() < p.seenShare then
					remember(o, c)
				end
			end
		end
		scn.open[#scn.open + 1] = c
		c.W.SetDriving(true)
		c.swarmOpenedAt = w.time
		if c.swarmRole ~= "founder" and w.time >= t0 + p.warm * 60 then
			scn.newDrivers = scn.newDrivers + 1
			for _, r in ipairs(scn.clients) do
				if scn.lookers[r] and r.swarmWant == c.swarmPlace then
					scn.pending[#scn.pending + 1] = { rider = r, key = key, at = w.time, driver = c.player.name }
				end
			end
		end
	end

	local function dropOpen(c)
		for i, o in ipairs(scn.open) do
			if o == c then table.remove(scn.open, i) break end
		end
	end

	local function leaveDriver(c, crash)
		if not c.alive then return end
		dropOpen(c)
		if crash then
			scn.crashed = scn.crashed + 1
			Swarm.retire(A, c)
			w:closeClient(c, true)
			c.player.client = nil
			removeClient(c)
			w:after(rng.int(5, 60), function() newClient() end, nil, "swarm login")
		else
			c.W.SetDriving(false)
			c.swarmPlace = nil
		end
	end

	local function startDriver(c, kStart, kEnd, placeIdx, founder)
		c.swarmRole = founder and "founder" or "driver"
		c.swarmPlace = placeIdx
		if not founder and p.liarShare > 0 and p.rings == "lists" then
			local liars = 0
			for _, o in ipairs(scn.driverList) do
				if o.swarmLiar and o.swarmRole == "driver" and o.alive then liars = liars + 1 end
			end
			if liars < math.max(1, floor(p.driverShare * p.players * p.liarShare + 0.5)) then Swarm.makeLiar(scn, c) end
		end
		c.swarmEnd = kEnd
		Swarm.setRole(A, c, c.swarmRole, kStart)
		scn.driverList[#scn.driverList + 1] = c
		w:after(t0 + kStart * 60 + rng.int(1, 30) - w.time, function() openDriver(c) end, c, "swarm open")
		if not founder then
			local crash = rng.float() < p.crashShare
			w:after(t0 + kEnd * 60 - rng.int(1, 30) - w.time, function() leaveDriver(c, crash) end, c, "swarm leave")
		end
	end

	local function goodCheck(c)
		if not c.alive or not scn.lookers[c] then return end
		local want = c.swarmWant
		local trulyOpen = 0
		local held, fake = 0, 0
		for _, d in ipairs(scn.open) do
			if d.swarmPlace == want then
				trulyOpen = trulyOpen + 1
				if c.W.drivers[d.swarmKey] then held = held + 1 end
			end
		end
		local rows, notOpen = 0, 0
		local openNow = {}
		for _, d in ipairs(scn.open) do openNow[d.swarmKey] = true end
		for k in pairs(c.W.drivers) do
			rows = rows + 1
			if not scn.everDriver[k] then
				fake = fake + 1
				local d = c.W.drivers[k]
				local RR = c.W.Mod and c.W.Mod("Net.RingRider")
				local home = RR and RR.home and RR.home()
				local by = d and d.toldBy
				local cls = not (d and d.told) and "firsthand" or (by and scn.liarKeys[by] and (by == home and "liarHome" or "liarOther")) or (by == home and "honestHome" or "honestOther")
				scn.fakeBy = scn.fakeBy or {}
				scn.fakeBy[cls] = (scn.fakeBy[cls] or 0) + 1
			end
			if not openNow[k] then notOpen = notOpen + 1 end
		end
		scn.goods[#scn.goods + 1] = { open = trulyOpen, held = held, rows = rows, fake = fake, notOpen = notOpen }
	end

	local function startRider(c, kStart, kEnd)
		c.swarmRole = "rider"
		c.swarmWant = pickPlace()
		c.swarmEnd = kEnd
		Swarm.setRole(A, c, "rider", kStart)
		scn.riderList[#scn.riderList + 1] = c
		-- the place she looks for: o.wantShare of the riders tell the rings part (RingRider.want) their own place, the rest
		-- look at everything (want("")); light clients have no rider list to read it from
		scn.riderStarts = scn.riderStarts + 1
		local RR = p.rings and p.rings ~= "off" and c.W.Mod and c.W.Mod("Net.RingRider")
		if RR and type(RR.want) == "function" then
			if scn.wantRng.float() < p.wantShare then
				RR.want(scn.places[c.swarmWant].name)
				scn.wantRiders = scn.wantRiders + 1
				c.swarmWantAll = false
			else
				RR.want("")
				c.swarmWantAll = true
			end
		else
			c.swarmWantAll = nil
		end
		w:after(t0 + kStart * 60 + rng.int(1, 20) - w.time, function()
			if not c.alive then return end
			-- (p.where) a rider of every place looks at the simple "Where to?" screen: the stand-in gives the network code the
			-- tiles the real screen would (Swarm.whereScreen), so told drivers of an empty tile are asked as in the game
			c.swarmWhere = p.where and p.light and c.swarmWantAll == true or nil
			if c.swarmWhere then Swarm.whereScreen(c) end
			Swarm.setWindow(c, true)
			scn.lookers[c] = true
			if w.time >= t0 + p.warm * 60 then
				w:after(90, function() goodCheck(c) end, c, "swarm good list")
				if c.swarmWantAll ~= nil then Swarm.tileStart(scn, c) end
			end
		end, c, "swarm look")
		w:after(t0 + kEnd * 60 - rng.int(1, 10) - w.time, function()
			if not c.alive then return end
			Swarm.setWindow(c, false)
			scn.lookers[c] = nil
		end, c, "swarm stop looking")
	end

	local function stayMinutes()
		local lo, hi = floor(p.stay * 0.67), floor(p.stay * 1.33)
		return rng.int(math.max(3, lo), math.max(4, hi))
	end

	local targetDrivers = math.max(1, floor(p.players * p.driverShare + 0.5))
	local targetRiders = math.max(1, floor(p.players * p.riderShare + 0.5))

	local function boundary(k)
		-- those whose time is over become closed players again (they stopped before the boundary)
		for _, list in ipairs({ scn.driverList, scn.riderList }) do
			for i = #list, 1, -1 do
				local c = list[i]
				if c.swarmEnd and c.swarmEnd <= k and c.swarmRole ~= "founder" then
					table.remove(list, i)
					if c.alive then
						c.swarmRole, c.swarmEnd = "closed", nil
						Swarm.setRole(A, c, "closed", k)
					end
				end
			end
		end
		local freeW, freeAny = {}, {}
		for _, c in ipairs(scn.clients) do
			if c.alive and c.swarmRole == "closed" then
				freeAny[#freeAny + 1] = c
				if c.swarmWarlock then freeW[#freeW + 1] = c end
			end
		end
		local function take(list)
			if #list == 0 then return nil end
			local i = rng.int(1, #list)
			local c = list[i]
			list[i] = list[#list]
			list[#list] = nil
			return c
		end
		local function without(list, c)
			for i = 1, #list do
				if list[i] == c then list[i] = list[#list] list[#list] = nil return end
			end
		end
		local drivers = 0
		for _, c in ipairs(scn.driverList) do if c.swarmRole == "driver" then drivers = drivers + 1 end end
		while drivers < targetDrivers do
			local c = take(freeW)
			if not c then break end
			without(freeAny, c)
			local stay = stayMinutes()
			-- at the start the drivers are part way through their stay
			local len = k == 0 and rng.int(2, stay) or stay
			startDriver(c, k, k + len, pickPlace(), false)
			drivers = drivers + 1
		end
		local riders = #scn.riderList
		while riders < targetRiders do
			local c = take(freeAny)
			if not c then break end
			local len = k == 0 and rng.int(1, p.look) or p.look
			startRider(c, k, k + len)
			riders = riders + 1
		end
		if k == p.warm then
			for _, c in ipairs(scn.clients) do
				local W = c.W
				c.swarmDroppedBase = W and W.net and W.net.dropped or 0
			end
		end
		if p.onMinute then p.onMinute(scn, k) end
		if p.progress then p.progress(scn, k) end
	end

	-- rings seen working (p.rings): the largest ring an open driver had, whether two drivers were open together long enough
	-- for one to form, and the riders who got a home (lists); a rings run in which no ring ever forms fails (Swarm.assertRings)
	scn.ringMax, scn.ringChance, scn.homeKeys, scn.homeChance = 0, false, {}, false
	local function watchRings()
		local long = 0
		for _, d in ipairs(scn.open) do
			if d.alive and d.swarmRole ~= "founder" then
				if w.time - (d.swarmOpenedAt or w.time) >= 300 then long = long + 1 end
				local R = d.W.Mod and d.W.Mod("Net.Rings")
				local n = R and type(R.size) == "function" and R.size() or 0
				if n > scn.ringMax then scn.ringMax = n end
			end
		end
		if long >= 2 then scn.ringChance = true end
		if p.rings == "lists" and long >= 1 then
			for r in pairs(scn.lookers) do
				scn.homeChance = true
				local RR = r.alive and r.W.Mod and r.W.Mod("Net.RingRider")
				local h = RR and type(RR.home) == "function" and RR.home()
				-- (2.6.5, asking in turn: no home; a rider who heard a driver's table counts as one served by the lists)
				if not h and RR and type(RR.turnStats) == "function" then h = (RR.turnStats().tables or 0) > 0 end
				if h then scn.homeKeys[r.player.name] = true end
			end
		end
	end

	-- every 5 s: which liar each looking rider holds (her home, or the first teller of a told row), as episodes from the first
	-- sample that holds her to the first that does not (censored: the rider stopped looking or left)
	local function liarWatch()
		local t, eps = w.time, scn.liarEps
		local open = scn.liarOpen
		local seen = {}
		for r in pairs(scn.lookers) do
			local RR = r.alive and r.W.Mod and r.W.Mod("Net.RingRider")
			if RR then
				local holds = {}
				local h = type(RR.home) == "function" and RR.home()
				if h and scn.liarKeys[h] then holds[h] = true end
				if type(RR.told) == "function" then
					for _, row in ipairs(RR.told()) do
						local by = row.toldBy
						if by and scn.liarKeys[by] then holds[by] = true end
					end
				end
				for k in pairs(holds) do
					local id = r.player.name .. "|" .. k
					seen[id] = true
					if not open[id] then
						local ep = { start = t, rider = r }
						open[id] = ep
						eps[#eps + 1] = ep
					end
				end
			end
		end
		for id, ep in pairs(open) do
			if not seen[id] then
				ep.closed = t
				ep.censored = not (ep.rider.alive and scn.lookers[ep.rider]) or nil
				open[id] = nil
			end
		end
	end

	local function tick()
		for c in pairs(scn.lookers) do
			if c.swarmWhere and c.alive then Swarm.whereScreen(c) end
		end
		if #scn.tileRecs > 0 then Swarm.tileTick(scn) end
		if p.rings and p.rings ~= "off" and floor(w.time - t0) % 5 == 0 then watchRings() end
		if p.liarShare > 0 and floor(w.time - t0) % 5 == 0 and w.time >= t0 + p.warm * 60 then
			scn.liarEps, scn.liarOpen = scn.liarEps or {}, scn.liarOpen or {}
			liarWatch()
		end
		if floor(w.time - t0) % 5 == 0 and w.time >= t0 + p.warm * 60 then
			for _, d in ipairs(scn.open) do
				if d.alive and d.W.QueueLength then
					local n = d.W.QueueLength()
					scn.queueN, scn.queueSum = (scn.queueN or 0) + 1, (scn.queueSum or 0) + n
					if n > (scn.queueMax or 0) then scn.queueMax = n end
					scn.queueSamples[n] = (scn.queueSamples[n] or 0) + 1
				end
			end
		end
		local list = scn.pending
		for i = #list, 1, -1 do
			local pr = list[i]
			local age = w.time - pr.at
			local holds = pr.rider.W.drivers[pr.key] ~= nil
			if holds and not pr.seenAt then pr.seenAt = age end
			if age >= 60 and pr.h60 == nil then pr.h60 = holds end
			if age >= 120 then
				pr.h120 = holds
				scn.pairsDone[#scn.pairsDone + 1] = pr
				table.remove(list, i)
			end
		end
	end

	A.scn = scn
	function scn.run()
		for i = 1, p.players do newClient() end
		if p.founder then
			local f = newClient("Anita Lift", { warlock = true, hears = true })
			startDriver(f, 0, 0, 1, true)
		end
		boundary(0)
		for k = 1, p.minutes - 1 do
			w:after(t0 + k * 60 - w.time, function() boundary(k) end, nil, "swarm minute")
		end
		local tk = w:after(1, tick, nil, "swarm pairs")
		tk.every = 1
		for _, a in ipairs(p.actors or {}) do
			local t = w:after(a.start or a.every, function() a.fn(scn, w.time) end, nil, "swarm actor")
			t.every = a.every
		end
		w:advance(t0 + p.minutes * 60 - w.time)
		A.endAt = w.time
		Swarm.tileTick(scn, true)
		if not p.allowErrors then Swarm.assertClean(w) end
		if not p.allowNoRing then Swarm.assertRings(scn) end
		return Swarm.metrics(scn), scn
	end
	return scn
end

function Swarm.simulate(opts) return Swarm.scenario(opts).run() end

-- A rings run must show rings working, not assume it: two drivers open together for 5 minutes and no ring ever formed (or,
-- with lists, riders looking while a driver was open for 5 minutes and none got a home) fails the run. p.allowNoRing skips it.
function Swarm.assertRings(scn)
	local p = scn.p
	if not p.rings or p.rings == "off" or scn.ringMax == nil then return end
	if scn.ringChance and scn.ringMax == 0 then
		error("swarm: a --rings run in which no ring ever formed (two drivers open together for 5 minutes, no ring member: is the version floor above the clients' version?)", 0)
	end
	if p.rings == "lists" and scn.ringMax > 0 and scn.homeChance and next(scn.homeKeys) == nil then
		error("swarm: a --rings lists run in which no rider ever got a home (or, asking in turn, a driver's table)", 0)
	end
end

---------------------------------------------------------------------------
-- Metrics (the design note's "What is measured")
---------------------------------------------------------------------------
-- Swarm.metrics(scn) returns a plain table:
--   pairs            pairs of a newly open driver (opened after the warm-up) and a rider looking for her place at that moment
--   seen60, seen120  share of pairs where the rider's W.drivers holds her 60 / 120 s after she opened (nil without pairs)
--   median           median seconds until the rider first holds her (checked every second); nil when fewer than half ever did
--   good90, goodRiders  riders who, 90 s after opening the window, hold at least min(12, open drivers of their place) of those
--   fakeRows         share of the rows in those riders' lists that name nobody who ever drove (0 until liars exist)
--   driver / rider / closed / founder  each: minutes (client-minutes), sent and received discovery whispers per ROLLING minute
--                    (kinds D X Q K M) as { mean, p50, busy (95th percentile of client-minutes), worst }: for each client-minute the
--                    largest count in any 60 s window that ended inside that minute; sentAll / recvAll the same for every Wuber
--                    whisper; sentFixed / recvFixed the count in the fixed 60 s window of the minute (the lower figure)
--   driverAtLimit    share of driver-minutes in which some rolling 60 s window held 30 or more discovery whispers sent (kinds D X Q K M Z;
--                    sentM is the list column alone, M and the packed Z; sentAll counts every whisper)
--   signs            riderStarts, wantRiders (riders given their own place), guardDropped (RingGuard drops of the honest clients: total and by
--                    class), budgetGaveUp, honestDistrusted, liarsCaught, homesFound, homeFailures
--   queue            the drivers' outbox depth (W.QueueLength), sampled every 5 s from the warm-up on
--   blockedErrors    "the game blocked" notes (not Lua errors)
--   throttled, dropped (the addon's W.net.dropped since the warm-up), bounced   counts from the warm-up on
--   kinds            A.kinds over the whole run (see Swarm.account)
-- A minute is one 60 s window from the scenario's start; only whole minutes after the warm-up count, and a client counts
-- the minutes it was there for the whole of.

local function stats(vals)
	local n = #vals
	if n == 0 then return { n = 0, mean = 0, p50 = 0, busy = 0, worst = 0 } end
	table.sort(vals)
	local sum = 0
	for i = 1, n do sum = sum + vals[i] end
	return { n = n, mean = sum / n, p50 = vals[math.ceil(0.5 * n)], busy = vals[math.ceil(0.95 * n)], worst = vals[n] }
end

local function w_endAt(scn) return scn.A.endAt or scn.w.time end

function Swarm.metrics(scn)
	local p, A = scn.p, scn.A
	local M = { players = p.players, minutes = p.minutes, warm = p.warm, seed = p.seed, noChannel = p.noChannel, mode = p.mode,
		withFounder = p.founder, rings = p.rings, oldShare = p.oldShare, light = p.light,
		realm = p.realmName == H.FOUNDER_REALM and "founders" or p.realmName }
	-- discovery of new drivers
	local n, s60, s120, seenTimes = #scn.pairsDone, 0, 0, {}
	for _, pr in ipairs(scn.pairsDone) do
		if pr.h60 then s60 = s60 + 1 end
		if pr.h120 then s120 = s120 + 1 end
		seenTimes[#seenTimes + 1] = pr.seenAt or math.huge
	end
	M.pairs, M.newDrivers = n, scn.newDrivers
	if scn.ringMax then
		local homes = 0
		for _ in pairs(scn.homeKeys) do homes = homes + 1 end
		M.ringMax, M.homes = scn.ringMax, homes
	end
	if n > 0 then
		M.seen60, M.seen120 = s60 / n, s120 / n
		table.sort(seenTimes)
		local med = seenTimes[floor((n + 1) / 2)]
		M.median = med ~= math.huge and med or nil
	end
	local goodN, good, rows, fake, notOpen = 0, 0, 0, 0, 0
	for _, g in ipairs(scn.goods) do
		if g.open > 0 then
			goodN = goodN + 1
			if g.held >= math.min(12, g.open) then good = good + 1 end
			rows, fake, notOpen = rows + g.rows, fake + g.fake, notOpen + (g.notOpen or 0)
		end
	end
	M.goodRiders = goodN
	if goodN > 0 then M.good90 = good / goodN end
	M.fakeRows = rows > 0 and fake / rows or 0
	M.notOpenRows = rows > 0 and notOpen / rows or 0
	M.fakeBy = scn.fakeBy or {}
	M.qOrigins = A.qOrigins -- rows of players not open as drivers just then (liars' lies, and honest stale rows)
	do -- who this client's trust part distrusts (liars and honest drivers alike), counted over the clients alive at the end
		local L = { started = scn.liarStarts, share = p.liarShare, observers = 0, liarPairs = 0, honestPairs = 0 }
		local lset, hset = {}, {}
		for _, c in ipairs(scn.clients) do
			local tr = p.rings and p.rings ~= "off" and c.alive and c.W and c.W.Mod and c.W.Mod("Net.RingTrust") -- (rings off: nobody observes, as in a copy without the build)
			if tr and type(tr.stats) == "function" then
				L.observers = L.observers + 1
				for key in pairs(tr.stats().distrustedKeys or {}) do
					if scn.liarKeys[key] then L.liarPairs = L.liarPairs + 1 lset[key] = true
					elseif scn.everDriver[key] then L.honestPairs = L.honestPairs + 1 hset[key] = true end
				end
			end
		end
		for _ in pairs(lset) do L.liarsDistrusted = (L.liarsDistrusted or 0) + 1 end
		for _ in pairs(hset) do L.honestDistrusted = (L.honestDistrusted or 0) + 1 end
		L.liarsDistrusted, L.honestDistrusted = L.liarsDistrusted or 0, L.honestDistrusted or 0
		M.liars = L
	end
	-- traffic per role: the largest count in any rolling 60 s window that ended inside the minute (Swarm.rollingMax), and the
	-- count of the fixed 60 s window of the minute, for every client-minute from the warm-up on
	local series = {}
	for _, role in ipairs({ "driver", "rider", "closed", "founder" }) do
		series[role] = { sd = {}, rd = {}, sw = {}, rw = {}, fsd = {}, frd = {}, sm = {} }
	end
	local atLimit, driverMinutes = 0, 0
	local listBytes, listRowsN, listMsgs = 0, 0, 0 -- the list whispers (M, Z, I) drivers sent: bytes, rows and messages
	local driverKinds = {} -- whispers drivers sent, by kind (Q and M with what they ask / what list they are), over driver-minutes
	local throttled, bounced, dropped = 0, 0, 0
	local lastMinute = p.minutes - 1
	for _, r in ipairs(A.recs) do
		local first = math.max(math.ceil((r.bornAt - A.t0) / 60 - 1e-9), p.warm)
		local last = r.diedAt and (floor((r.diedAt - A.t0) / 60 + 1e-9) - 1) or lastMinute
		if last > lastMinute then last = lastMinute end
		for k = first, last do
			local b = r.b[k] or {}
			local role = roleAt(r, k)
			local s = series[role]
			local rsd = Swarm.rollingMax(r, k, "sd")
			s.sd[#s.sd + 1] = rsd
			s.rd[#s.rd + 1] = Swarm.rollingMax(r, k, "rd")
			s.sw[#s.sw + 1] = Swarm.rollingMax(r, k, "sw")
			s.sm[#s.sm + 1] = Swarm.rollingMax(r, k, "sm")
			s.rw[#s.rw + 1] = Swarm.rollingMax(r, k, "rw")
			s.fsd[#s.fsd + 1] = b.sd or 0
			s.frd[#s.frd + 1] = b.rd or 0
			if role == "driver" then
				for key, v in pairs(b) do
					if key:sub(1, 2) == "k:" then driverKinds[key:sub(3)] = (driverKinds[key:sub(3)] or 0) + v
					elseif key:sub(1, 3) == "rk:" then driverKinds[key] = (driverKinds[key] or 0) + v end
				end
				driverMinutes = driverMinutes + 1
				listBytes, listRowsN, listMsgs = listBytes + (b.lb or 0), listRowsN + (b.lr or 0), listMsgs + (b.lm or 0)
				if rsd >= 30 then atLimit = atLimit + 1 end
			end
		end
		for k, b in pairs(r.b) do
			if k >= p.warm then
				throttled = throttled + (b.thr or 0)
				bounced = bounced + (b.bnc or 0)
			end
		end
	end
	for _, role in ipairs({ "driver", "rider", "closed", "founder" }) do
		local s = series[role]
		M[role] = { minutes = #s.sd, sent = stats(s.sd), recv = stats(s.rd), sentAll = stats(s.sw), recvAll = stats(s.rw), sentM = stats(s.sm),
			sentFixed = stats(s.fsd), recvFixed = stats(s.frd) }
	end
	M.driverAtLimit = driverMinutes > 0 and atLimit / driverMinutes or 0
	-- the lists a driver sends a minute: messages, bytes and rows; and how many rows a list message carries (all senders)
	M.driverList = { msgs = driverMinutes > 0 and listMsgs / driverMinutes or 0, bytes = driverMinutes > 0 and listBytes / driverMinutes or 0,
		rows = driverMinutes > 0 and listRowsN / driverMinutes or 0, hist = A.listHist }
	M.tiles = Swarm.tileMetrics(scn)
	M.driverKinds = {}
	for k, v in pairs(driverKinds) do M.driverKinds[k] = driverMinutes > 0 and v / driverMinutes or 0 end
	do -- riders holding a liar (as their home, or rows she told them): how soon each such hold ends
		local endAt, eligible, dropped120, durs = w_endAt(scn), 0, 0, {}
		for _, ep in ipairs(scn.liarEps or {}) do
			local stop = ep.closed or endAt
			local dur = stop - ep.start
			if ep.closed and not ep.censored then
				eligible = eligible + 1
				durs[#durs + 1] = dur
				if dur <= 120 then dropped120 = dropped120 + 1 end
			elseif dur >= 120 then
				eligible = eligible + 1 -- held 120 s or more (still held at the end, or the rider left after that)
				durs[#durs + 1] = dur
			end
		end
		table.sort(durs)
		M.liarHolds = { episodes = eligible, dropped120 = dropped120, share = eligible > 0 and dropped120 / eligible or nil,
			median = #durs > 0 and durs[math.ceil(#durs / 2)] or nil }
	end
	local function droppedOf(c)
		local W = c.W
		return (W and W.net and W.net.dropped or 0) - (c.swarmDroppedBase or 0)
	end
	for _, c in ipairs(scn.clients) do if c.alive then dropped = dropped + droppedOf(c) end end
	for _, r in ipairs(A.recs) do if r.diedAt then dropped = dropped + (r.dropped or 0) end end
	M.throttled, M.bounced, M.dropped = throttled, bounced, dropped
	-- signs of life of the rings parts, summed over the honest clients alive at the end (a liar's own counters are left out)
	do
		local g = { total = 0, whisper = 0, list = 0, channel = 0, route = 0, ride = 0, ignored = 0 }
		local sg = { riderStarts = scn.riderStarts, wantRiders = scn.wantRiders, budgetGaveUp = 0, homesFound = 0, homeFailures = 0, rehomed = 0, seconds = 0, rowsLost = 0, farChecks = 0, whereQ = 0, codeMsgs = 0, codeItems = 0, codeFull = 0, codeHeld = 0, syncBreaks = 0, codeUnread = 0, codeRead = 0,
			honestDistrusted = M.liars.honestDistrusted, liarsCaught = M.liars.liarsDistrusted, guardDropped = g }
		for _, c in ipairs(scn.clients) do
			if c.alive and c.W and c.W.Mod and not c.swarmLiar then
				local RG, RB, RR = c.W.Mod("Net.RingGuard"), c.W.Mod("Net.RingBudget"), c.W.Mod("Net.RingRider")
				local gs = RG and type(RG.stats) == "function" and RG.stats()
				if gs then
					g.total = g.total + (gs.dropped or 0)
					g.whisper, g.list, g.channel = g.whisper + (gs.droppedWhisper or 0), g.list + (gs.droppedList or 0), g.channel + (gs.droppedChannel or 0)
					g.route, g.ride, g.ignored = g.route + (gs.droppedRoute or 0), g.ride + (gs.droppedRide or 0), g.ignored + (gs.droppedIgnored or 0)
				end
				local bs = RB and type(RB.stats) == "function" and RB.stats()
				if bs then sg.budgetGaveUp = sg.budgetGaveUp + (bs.gaveUp or 0) end
				local ls = RR and type(RR.listStats) == "function" and RR.listStats()
				if ls then sg.homesFound, sg.homeFailures = sg.homesFound + (ls.homes or 0), sg.homeFailures + (ls.failures or 0) end
				if ls then -- the second opinion: homes left as caught (rehomed), second opinions heard, rows riders lost to it, own checks (2.6.5)
					sg.rehomed = (sg.rehomed or 0) + (ls.rehomed or 0)
					sg.seconds = (sg.seconds or 0) + ((ls.questions and ls.questions.s) or ls.seconds or 0)
					sg.rowsLost = (sg.rowsLost or 0) + ((ls.dropped and ((ls.dropped.sole or 0) + (ls.dropped.rehome or 0))) or 0)
					sg.farChecks = (sg.farChecks or 0) + (ls.farChecks or 0)
					sg.whereQ = (sg.whereQ or 0) + (ls.whereQ or 0)
				end
				-- (2.6.5) the code list: rows sent as codes and in full, epochs broken, codes a rider could not read
				local RL = c.W.modules and c.W.modules["Net.RingList"] and c.W.Mod("Net.RingList")
				local cs = RL and type(RL.stats) == "function" and RL.stats().codes
				if cs then
					sg.codeMsgs, sg.codeItems, sg.codeFull = (sg.codeMsgs or 0) + (cs.msgs or 0), (sg.codeItems or 0) + (cs.items or 0), (sg.codeFull or 0) + (cs.full or 0)
					sg.codeHeld = (sg.codeHeld or 0) + (cs.held or 0)
				end
				local sy = ls and ls.sync
				if sy then
					sg.syncBreaks, sg.codeUnread, sg.codeRead = (sg.syncBreaks or 0) + (sy.breaks or 0), (sg.codeUnread or 0) + (sy.unread or 0), (sg.codeRead or 0) + (sy.read or 0)
				end
			end
		end
		-- rows read under a code against the driver the sender meant (Swarm.watchCodes): wrongDriver must be 0
		sg.codeChecked, sg.wrongDriver, sg.codeUnmatched = scn.codeChecked, scn.codeWrong, scn.codeUnmatched
		M.signs = sg
	end
	M.crashed = scn.crashed
	local blocked = 0
	for _, e in ipairs(scn.w.errors) do
		if tostring(e):find("errorhandler: Wuber: the game blocked ", 1, true) then blocked = blocked + 1 end
	end
	M.blockedErrors = blocked
	local qs = scn.queueSamples
	local qn, qvals = 0, {}
	for depth, count in pairs(qs) do qvals[#qvals + 1] = depth qn = qn + count end
	table.sort(qvals)
	local acc, q95 = 0, 0
	for _, depth in ipairs(qvals) do
		acc = acc + qs[depth]
		if acc >= 0.95 * qn then q95 = depth break end
	end
	M.queue = { samples = qn, mean = qn > 0 and (scn.queueSum / qn) or 0, p95 = q95, max = scn.queueMax or 0 }
	M.kinds = {}
	for kind, byChat in pairs(A.kinds) do
		for chat, st in pairs(byChat) do M.kinds[kind .. ":" .. chat] = st end
	end
	return M
end

---------------------------------------------------------------------------
-- Text forms: one JSON line, one Markdown row
---------------------------------------------------------------------------

local function jsonNumber(v)
	if v ~= v or v == math.huge or v == -math.huge then return "null" end
	if v == floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
	return string.format("%.6g", v)
end

local function toJson(v)
	local t = type(v)
	if t == "number" then return jsonNumber(v) end
	if t == "boolean" then return tostring(v) end
	if t == "string" then return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"' end
	if t ~= "table" then return "null" end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	local out = {}
	for _, k in ipairs(keys) do
		local val = v[k]
		if val == nil then val = v[tonumber(k)] end
		out[#out + 1] = toJson(k) .. ":" .. toJson(val)
	end
	return "{" .. table.concat(out, ",") .. "}"
end
Swarm.toJson = toJson

local function pct(x) return x and string.format("%.0f%%", x * 100) or "-" end
local function p50p95max(s) return string.format("%d / %d / %d", s.p50, s.busy, s.worst) end
local function mb(s) return string.format("%.1f / %d", s.mean, s.busy) end

Swarm.MARKDOWN_HEADER = "| Label | Players | Realm | Without channel | Seen within 60 s | within 120 s | Median s | Good list at 90 s | Driver sends per rolling minute: p50 / p95 / max | Driver receives per rolling minute: p50 / p95 / max | Driver minutes at 30 or more sent | Rider sends: mean / p95 | Rider receives: mean / p95 | Closed sends: mean / p95 | Closed receives: mean / p95 | Founder receives: mean / max | Bounced | Dropped | Throttled | Outbox depth (driver): mean / p95 / max | Fake rows | Pairs | Driver M sent: p50 / p95 / max | Honest guard drops | Budget gave up | Honest distrusted / liars caught | Homes found / failures |\n|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"

function Swarm.markdownRow(M, label)
	local f = M.founder.minutes > 0 and string.format("%.1f / %d", M.founder.recv.mean, M.founder.recv.worst) or "-"
	local q = M.queue and string.format("%.1f / %d / %d", M.queue.mean, M.queue.p95, M.queue.max) or "-"
	local cells = { label or "", tostring(M.players), tostring(M.realm), pct(M.noChannel) .. " " .. tostring(M.mode), pct(M.seen60), pct(M.seen120),
		M.median and string.format("%.0f", M.median) or "-", pct(M.good90), p50p95max(M.driver.sent), p50p95max(M.driver.recv), pct(M.driverAtLimit),
		mb(M.rider.sent), mb(M.rider.recv), mb(M.closed.sent), mb(M.closed.recv), f,
		tostring(M.bounced), tostring(M.dropped), tostring(M.throttled), q, pct(M.fakeRows), tostring(M.pairs),
		p50p95max(M.driver.sentM) }
	local sg = M.signs
	if sg then
		cells[#cells + 1] = tostring(sg.guardDropped.total)
		cells[#cells + 1] = tostring(sg.budgetGaveUp)
		cells[#cells + 1] = sg.honestDistrusted .. " / " .. sg.liarsCaught
		cells[#cells + 1] = sg.homesFound .. " / " .. sg.homeFailures
	else
		for _ = 1, 4 do cells[#cells + 1] = "-" end
	end
	return "| " .. table.concat(cells, " | ") .. " |"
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
