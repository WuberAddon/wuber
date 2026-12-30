-- 2.9.6, what the VIG mark costs the network: a busy world of 12 drivers and 8 riders (real network code, light clients), once
-- without any mark and once with three real marks and three false ones among the drivers. The marks may add what their own
-- limits allow and nothing else, a false one causes no lasting traffic, and no rider waits longer for the first driver.
--   lua5.1 tests/run.lua --files=v296/busy_world_test
--   WUBER_BUSY_SEEDS=1,2,3 WUBER_BUSY_MINUTES=30 WUBER_BUSY_SAY=1 ... (other worlds, longer, and the numbers)
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local V = dofile(T.dir .. "/lib/vig.lua")

local REAL = { "Vig Lock", "Pop Lock", "Bob Stone" }
local FALSE = { "Cy Plain", "Dee Plain", "Eve Plain" } -- the flag alone; somebody else's proof; a proof cut short
local OTHERS = { "Fay Plain", "Gus Plain", "Hal Plain", "Ida Plain", "Jon Plain", "Kay Plain" }
local MINUTES, RIDERS = tonumber(os.getenv("WUBER_BUSY_MINUTES")) or 22, 8
local LATE = 4 * 60 -- the end of the run, when every question has been asked or given up

local function fields(text)
	local f = {}
	for v in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
	return f
end

local function busy(seed, marks)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	Swarm.fastClock(w)
	local function client(name, o)
		local c = Swarm.addClient(w, name, o)
		c.W.VERSION = "2.9.6"
		V.use(c.W)
		return c
	end
	local drivers, riders, first = {}, {}, {}
	for n, list in ipairs({ REAL, FALSE, OTHERS }) do
		for i, name in ipairs(list) do
			local d = client(name, { light = true, driver = true })
			if marks and n == 1 then ok(V.unlock(d.W), name) end
			if marks and n == 2 then
				local text = i == 2 and V.proof("Dan Miller") or i == 3 and V.proof("Dan Miller"):sub(1, 100) or nil
				d.W.VigFlag = function() return "1" end
				d.W.VigProof = function() return text end
			end
			drivers[#drivers + 1] = d
			w:advance(2)
			ok(d.W.SetDriving(true) ~= false, name .. " is online")
		end
	end
	w:advance(60)
	-- the riders come one after the other and keep the window open
	local start = w.time
	for i = 1, RIDERS do
		w:after(5 + (i - 1) * 20, function()
			local r = client("Rider " .. ("ABCDEFGH"):sub(i, i) .. "x", { light = true })
			riders[i] = r
			Swarm.setWindow(r, true)
			local opened = w.time
			local function look()
				if #r.W.DriversSorted() > 0 then first[i] = w.time - opened return end
				w:after(0.5, look)
			end
			w:after(0.5, look)
		end)
	end
	w:advance(MINUTES * 60)
	local o = { w = w, drivers = drivers, riders = riders, first = first, start = start, CHANNEL = 0, WHISPER = 0, kinds = {}, asks = {}, proofs = {}, late = {} }
	for _, m in ipairs(w:messages()) do
		if m.at >= start and o[m.chatType] then
			local f = fields(m.text)
			local what = f[1] == "Q" and f[13] == "1" and "Q for a proof" or f[1]
			o[m.chatType] = o[m.chatType] + 1
			local k = what .. " " .. m.chatType
			o.kinds[k] = (o.kinds[k] or 0) + 1
			if what == "Q for a proof" then
				local pair = m.from .. " -> " .. m.target
				o.asks[pair] = (o.asks[pair] or 0) + 1
			elseif k == "VG CHANNEL" then
				o.proofs[m.from] = (o.proofs[m.from] or 0) + 1
			end
			if m.at >= start + MINUTES * 60 - LATE and (what == "Q for a proof" or k == "VG WHISPER") then
				o.late[#o.late + 1] = m.from .. " -> " .. m.target .. " " .. f[1]
			end
		end
	end
	return o
end

local function mean(list)
	local sum, most = 0, 0
	for i = 1, RIDERS do
		sum, most = sum + list[i], math.max(most, list[i])
	end
	return sum / RIDERS, most
end

for seed in (os.getenv("WUBER_BUSY_SEEDS") or "1"):gmatch("%d+") do
	test("296 busy world: three real marks and three false ones cost no more than their limits, and no rider waits (world " .. seed .. ")", function()
		local plain, marked = busy(tonumber(seed), false), busy(tonumber(seed), true)
		local K = marked.drivers[1].W.Mod("Net.Base").NETK
		if os.getenv("WUBER_BUSY_SAY") then
			for i, o in ipairs({ plain, marked }) do
				local list = {}
				for k, n in pairs(o.kinds) do list[#list + 1] = k .. " " .. n end
				table.sort(list)
				print(("world %s, %s: channel %.1f a minute, whispers %.1f a minute, first driver %.1f s on average, %.1f s at most | %s | late: %s"):format(seed,
					i == 1 and "no marks" or "3 real + 3 false", o.CHANNEL / MINUTES, o.WHISPER / MINUTES, select(1, mean(o.first)), select(2, mean(o.first)),
					table.concat(list, ", "), table.concat(o.late, ", ")))
			end
		end
		-- what the marks send: their own limits, and nothing by whisper that nobody asked for
		local asked = 0
		for pair, n in pairs(marked.asks) do
			asked = asked + n
			ok(n <= K.VIG_ASKS, pair .. ": asked " .. n .. " times")
		end
		for from, n in pairs(marked.proofs) do ok(n <= math.floor(MINUTES * 60 / K.VIG_CHANNEL) + 1, from .. ": " .. n .. " proofs on the channel") end
		ok(asked > 0 and next(marked.proofs) ~= nil, "the marks were asked for and proven")
		ok((marked.kinds["VG WHISPER"] or 0) <= asked, "a proof by whisper only when asked")
		eq(table.concat(marked.late, ", "), "", "nothing is asked or proven by whisper at the end: a false mark causes no lasting traffic")
		-- (a question is answered with the driver's D, and with the proof by a driver who has one)
		local own = { CHANNEL = marked.kinds["VG CHANNEL"] or 0, WHISPER = 2 * asked + (marked.kinds["VG WHISPER"] or 0) }
		-- everything else is as busy as without them (a tenth: the two worlds draw other random numbers)
		for _, chat in ipairs({ "CHANNEL", "WHISPER" }) do
			ok(marked[chat] - own[chat] <= plain[chat] * 1.1, ("%s: %d without the marks' own, %d in the plain world"):format(chat, marked[chat] - own[chat], plain[chat]))
		end
		for i = 1, RIDERS do
			ok(plain.first[i] and marked.first[i], "rider " .. i .. " lists a driver in both worlds")
			ok(marked.first[i] <= plain.first[i], ("rider %d lists the first driver after %.1f s, %.1f s without marks"):format(i, marked.first[i], plain.first[i]))
		end
		-- and the marks did what they are for
		local r = marked.riders[RIDERS]
		for _, name in ipairs(REAL) do eq(r.W.IsVig(name), true, name .. " in gold") end
		eq(r.W.IsHidden(FALSE[2]), false, "the wrong proof: listed like everybody else (3.0.1)")
		for _, name in ipairs(FALSE) do eq(r.W.IsVig(name), false, name) end
	end)
end
