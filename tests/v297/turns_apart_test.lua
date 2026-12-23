-- 2.9.7, the turns and the channels together: one driver's words come back on a later channel name only, so the others know them by
-- whisper, and they the others. Another one has a ride on the way and closes after it: still one whisper for each asker. Loaded by tests/run.lua with
-- its helper table T; lua tests/run.lua "turns apart"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

for _, case in ipairs({ { 5, 640 }, { 5, 1500 }, { 1, 420 } }) do
	local dead, wait = case[1], case[2]
	test("turns apart: a driver heard on another channel name than the others, " .. dead .. " dead for " .. wait .. " s: one whisper for each asker, during a ride and after it", function()
		local w, cs = T.newWorld({ seed = 1 }), {}
		w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
		for i = 1, 3 do cs[i] = T.driver(w, "Dri" .. string.char(96 + i) .. " Ashvale", { spot = "Orgrimmar", version = "2.9.7" }) end
		T.settle(w)
		for _, c in ipairs(cs) do
			c.W.Drive.opts().autoInvite, c.W.Drive.opts().watchPublic = true, true
			ok(c.W.Drive.SetOpen(true), c.player.name .. " opens")
		end
		w:advance(35)
		local a, b = cs[1], cs[2]
		for i = 1, dead do w:muteChannel(a.W.Mod("Net.Channels").Name(i), a, true) end
		w:advance(wait)
		ok(wait < 1000 or a.W.CHANNEL ~= b.W.CHANNEL, "setup: she speaks on another name by then")
		w:addBot("Rita Rider", { spot = "Ratchet", faction = a.player.faction })
		w:botWhisper("Rita Rider", b, "summon Orgrimmar")
		w:advance(28)
		ok(b.W.Drive.Busy(), "setup: he has a ride on the way")
		-- askers whose turn is his
		local names, serial = {}, 0
		while #names < 20 do
			serial = serial + 1
			local name = "Ask" .. string.char(97 + serial % 26, 97 + math.floor(serial / 26) % 26) .. " Test"
			local best, whose
			for _, c in ipairs(cs) do
				local n = a.W.EvenNumber(key(name) .. "|" .. c.W.myKey)
				if not best or n < best then best, whose = n, c end
			end
			if whose == b then names[#names + 1] = name end
		end
		local function round(tag)
			local two, none = 0, 0
			for _, name in ipairs(names) do
				if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = a.player.faction }) end
				w:chatFrom(name, "WTB summon to Orgrimmar", "CHANNEL", "Trade", a.player.faction)
				w:advance(9)
				local n = #w:whispersTo(name, "reply")
				if n > 1 then two = two + 1 elseif n == 0 then none = none + 1 end
			end
			eq(two, 0, tag .. ": askers with two whispers")
			return none
		end
		round("during the ride")
		b.W.Drive.MarkPaid(b.W.Drive.customers["rita rider"])
		w:advance(5)
		b.W.Drive.SetOpen(false) -- (his last ride: from now on it is the turn of one of the two others)
		w:advance(30)
		eq(round("asked again after it"), 0, "askers with none in the end")
		T.clean(w)
	end)
end
