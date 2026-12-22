-- tests/v3_engine/channel_note_read_test.lua: W.ChannelNote() only reads. The engine's clock follows whether Wuber is off its
-- own channel, so the first screen that asks gets the right answer, and asking changes nothing.
local T = ...
local test, eq = T.test, T.eq

-- a driver whose 20 chat channels are all the player's own; the window stays shut
local function fullList()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = T.driver(w, T.ANITA, { channels = 0 })
	d.player.channels = {}
	for i = 1, 20 do d.player.channels[i] = { index = i, name = i == 1 and "General" or i == 2 and "Trade" or "Friends" .. i } end
	T.settle(w, 10)
	T.goOnline(d) -- (in use: its channel is wanted)
	return w, d, function() return (select(2, d.W.ChannelNote())) end
end

test("v3 engine: the first screen that asks about the channel gets the answer, without having asked before", function()
	local w, d, why = fullList()
	w:advance(120)
	eq(why(), "full", "asked for the first time")
	eq(why(), "full", "and again")
	for _ = 1, 4 do table.remove(d.player.channels) end
	w:advance(3)
	eq(why(), nil, "there is room again")
	T.clean(w)
end)

test("v3 engine: a fight decides about the channel line as before, whoever asked", function()
	local w, d, why = fullList()
	w:enterCombat(d)
	w:advance(120)
	eq(why(), nil, "it does not come up in a fight")
	eq(why(), nil, "however often it is asked")
	w:leaveCombat(d)
	w:advance(2)
	eq(why(), "full", "after the fight")
	w:enterCombat(d)
	w:advance(10)
	eq(why(), "full", "the next fight does not take it away")
	w:leaveCombat(d)
	T.clean(w)
end)
