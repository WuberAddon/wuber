-- 2.9.8: who stands in for a driver with a ride on the way, when the drivers do not all hear one another on the channel: they opened
-- one after another, or speak on different channel names. One whisper for each asker. Loaded by tests/run.lua with its helper
-- table T; lua tests/run.lua "turns groups"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- n drivers open gap s after one another; the first m are not heard on the first five channel names; the driver who takes a
-- ride is the last one, or (muted = true) the first
local function scene(n, gap, m, wait, muted, closes)
	local w, cs = T.newWorld({ seed = 1 }), {}
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	for i = 1, n do cs[i] = T.driver(w, "Dri" .. string.char(96 + i) .. " Ashvale", { spot = "Orgrimmar", version = "2.9.8" }) end
	T.settle(w)
	for _, c in ipairs(cs) do
		c.W.Drive.opts().autoInvite, c.W.Drive.opts().watchPublic = true, true
		ok(c.W.Drive.SetOpen(true), c.player.name .. " opens")
		w:advance(gap)
	end
	w:advance(35)
	for i = 1, m do for k = 1, 5 do w:muteChannel(cs[1].W.Mod("Net.Channels").Name(k), cs[i], true) end end
	w:advance(wait)
	if m > 0 and wait > 1000 then ok(cs[1].W.CHANNEL ~= cs[n].W.CHANNEL, "setup: they speak on two names by then") end
	local b = muted and cs[1] or cs[n]
	w:addBot("Rita Rider", { spot = "Ratchet", faction = b.player.faction })
	w:botWhisper("Rita Rider", b, "summon Orgrimmar")
	w:advance(28)
	ok(b.W.Drive.Busy(), "setup: a ride is on the way")
	local names = {}
	for i = 1, 24 do names[i] = "Ask" .. string.char(97 + i % 26) .. "aa Test" end
	local function round(tag)
		local two, none = 0, 0
		for _, name in ipairs(names) do
			if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = b.player.faction }) end
			w:chatFrom(name, "WTB summon to Orgrimmar", "CHANNEL", "Trade", b.player.faction)
			w:advance(9)
			local k = #w:whispersTo(name, "reply")
			if k > 1 then two = two + 1 elseif k == 0 then none = none + 1 end
		end
		eq(two, 0, tag .. ": askers with two whispers")
		return none
	end
	local during = round("during the ride")
	b.W.Drive.MarkPaid(b.W.Drive.customers["rita rider"])
	w:advance(5)
	if closes then b.W.Drive.SetOpen(false) end
	w:advance(30)
	local after = round("asked again after it")
	T.clean(w)
	return during, after
end

test("turns groups: five drivers who opened a second apart: one whisper for each asker at once, also when the busy one closes", function()
	local during, after = scene(5, 1, 0, 0, false, true)
	eq(during, 0, "askers with none during the ride")
	eq(after, 0, "askers with none in the end")
end)

for _, case in ipairs({ { 4, 2, 420 }, { 4, 2, 1500, true }, { 5, 2, 420, true }, { 5, 2, 640 }, { 5, 3, 1500 } }) do
	local n, m, wait, muted = case[1], case[2], case[3], case[4]
	test(("turns groups: %d drivers, %d of them heard on other channel names only, %d s after it began, %s has the ride: one whisper for each asker"):format(
		n, m, wait, muted and "one of those" or "another"), function()
		local _, after = scene(n, 1, m, wait, muted, true)
		-- (while they are on their way from one name to the next a few hear nothing: when in doubt, no whisper)
		ok(after <= (wait == 420 and 5 or 0), after .. " askers with none in the end")
	end)
end
