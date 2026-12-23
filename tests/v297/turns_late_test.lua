-- 2.9.7: a driver opens, or does a /reload, while another one is on a ride they told of before. Their whisper tells it, so the
-- newcomer stands in as all the others expect: nobody is left without a whisper for the hour, and nobody gets two. Loaded by
-- tests/run.lua with its helper table T; lua tests/run.lua "turns late"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- n drivers; the first one has a ride on the way when the last one opens (or reloads)
local function scene(n, reload)
	local w, cs = T.newWorld({ seed = 1 }), {}
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	for i = 1, n do cs[i] = T.driver(w, "Dri" .. string.char(96 + i) .. " Ashvale", { spot = "Orgrimmar", version = "2.9.7" }) end
	T.settle(w)
	local function open(c)
		local o = c.W.Drive.opts()
		o.autoInvite, o.watchPublic, o.awayGuard = true, true, false
		ok(c.W.Drive.SetOpen(true), c.player.name .. " opens")
	end
	for i = 1, reload and n or n - 1 do open(cs[i]) end
	w:advance(400)
	local a = cs[1]
	w:addBot("Rita Rider", { spot = "Ratchet", faction = a.player.faction })
	w:botWhisper("Rita Rider", a, "summon Orgrimmar")
	w:advance(20)
	ok(a.W.Drive.Busy(), "setup: a ride is on the way")
	if reload then
		cs[n] = w:reload(cs[n])
		cs[n].W.VERSION = "2.9.7"
	else
		open(cs[n])
	end
	w:advance(40)
	local names = {}
	for i = 1, 16 do names[i] = "Ask" .. string.char(96 + i) .. "aa Test" end
	local function round(tag)
		local two, none = 0, 0
		for _, name in ipairs(names) do
			if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = a.player.faction }) end
			w:chatFrom(name, "WTB summon to Orgrimmar", "CHANNEL", "Trade", a.player.faction)
			w:advance(9)
			local k = #w:whispersTo(name, "reply")
			if k > 1 then two = two + 1 elseif k == 0 then none = none + 1 end
		end
		eq(two, 0, tag .. ": askers with two whispers")
		eq(none, 0, tag .. ": askers with none")
	end
	round("during the ride")
	a.W.Drive.MarkPaid(a.W.Drive.customers["rita rider"])
	w:advance(35)
	round("asked again after it")
	T.clean(w)
end

test("turns late: two drivers, one opens during the ride of the other: one whisper for each asker", function() scene(2) end)
test("turns late: three drivers, one opens during the ride of another: one whisper for each asker", function() scene(3) end)
test("turns late: a free driver does a /reload during the ride of the other: one whisper for each asker", function() scene(2, true) end)
