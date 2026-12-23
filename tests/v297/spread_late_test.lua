-- 2.9.9, the stops (Net.ChannelSpread): a join that comes in after its leave is left later, and an account that cannot send
-- addon messages looks at none. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 late"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function spread(c) return c.W.Mod("Net.ChannelSpread") end
local function world()
	local w = T.newWorld({ seed = 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local r = T.rider(w, T.TESTCHAR)
	return w, r
end
local function shut(w, r)
	local function no(n) w.channels[n:lower()] = { name = n, members = {}, password = "x" } end
	for i = 1, 40 do no(r.W.Mod("Net.Channels").Name(i)) end
	no("WuberNet")
end
local function mine(c)
	local n = 0
	for _, e in ipairs(c.player.channels) do if spread(c).isName(e.name) then n = n + 1 end end
	return n
end

test("297 late: a join that shows only after the window closed is left within a minute or so", function()
	local w, r = world()
	w:advance(40)
	shut(w, r)
	for _, fn in ipairs({ "JoinTemporaryChannel", "JoinChannelByName" }) do
		local real = r.env[fn]
		r.env[fn] = function(name, ...)
			if not spread(r).isName(name) then return real(name, ...) end
			w:after(1.5, function() real(name) end, r, "late")
			return 0
		end
	end
	local late = 0
	for i = 1, 12 do
		r.W.UI.Show("home")
		w:advance(4 + (i * 0.37) % 9)
		r.W.UI.Toggle()
		w:advance(5)
		late = math.max(late, mine(r))
	end
	ok(late > 0, "setup: some came in late")
	w:advance(90)
	eq(mine(r), 0, "none is left")
	T.clean(w)
end)

test("297 late: an account that cannot send addon messages joins no stop once Wuber knows it", function()
	local w, r = world()
	r.addonFails = true
	w:advance(40)
	shut(w, r)
	r.W.UI.Show("home")
	for _ = 1, 120 do
		w:advance(1)
		if r.W.net.cantSend then break end
	end
	ok(r.W.net.cantSend, "setup: the game takes nothing from this account")
	local joins = spread(r).status().stats.joins
	w:advance(300)
	eq(spread(r).status().stats.joins, joins, "no join once Wuber knows it")
	eq(mine(r), 0, "stops")
	T.clean(w)
end)
