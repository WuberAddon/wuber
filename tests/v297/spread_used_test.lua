-- 2.9.7, the stops (Net.ChannelSpread): a driver's answers on the first name take nothing from those on the stops, nor those on
-- one stop from the other stops. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 used"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver()
	local w = T.newWorld({ seed = 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = T.driver(w, "Dria Ashvale")
	T.goOnline(d, { price = 20100, wait = 1 })
	local sp = d.W.Mod("Net.ChannelSpread")
	for _ = 1, 1500 do
		w:advance(1)
		if sp.status().posts == 3 then break end
	end
	eq(sp.status().posts, 3, "setup: three stops")
	local stops = {}
	for _, e in ipairs(d.player.channels) do if sp.isName(e.name) then stops[#stops + 1] = e.name end end
	local function question(who, name, id)
		w:inject(who, d.W.Encode("Q", "", "", "", "", "", "", d.W.VERSION, id), "CHANNEL", d, nil, name)
	end
	for i = 1, 7 do w:addBot("Asker" .. string.char(96 + i) .. " Reed", { spot = "Orgrimmar", class = "MAGE" }) end
	local function heard(who, mark)
		for i = mark + 1, #w.addonLog do
			local m = w.addonLog[i]
			if m.from == d.player.name and m.chatType == "WHISPER" and m.target == who then return true end
		end
		return false
	end
	return w, d, stops, question, heard
end

test("297 used: a busy minute on the first name: a new rider on a stop still gets the driver's answer", function()
	local w, d, stops, question, heard = driver()
	for i = 1, 6 do question("Asker" .. string.char(96 + i) .. " Reed", d.W.CHANNEL, "ab" .. i .. "1") end
	w:advance(20)
	eq((d.W.Mod("Net.ChannelSlots").coldGiven(w.time)), 6, "setup: six answers on the first name")
	local mark = #w.addonLog
	question("Askerg Reed", stops[1], "zz91")
	w:advance(8)
	ok(heard("Askerg Reed", mark), "the rider on the stop hears from her")
	T.clean(w)
end)

test("297 used: six askers on one stop: a new rider on another stop of hers still gets the answer", function()
	local w, d, stops, question, heard = driver()
	local mark = #w.addonLog
	for i = 1, 6 do question("Asker" .. string.char(96 + i) .. " Reed", stops[1], "ab" .. i .. "1") w:advance(1) end
	w:advance(20)
	local n = 0
	for i = 1, 6 do if heard("Asker" .. string.char(96 + i) .. " Reed", mark) then n = n + 1 end end
	eq(n, d.W.Mod("Net.ChannelSpread").K.ANSWERS_STOP, "answers on that stop")
	mark = #w.addonLog
	question("Askerg Reed", stops[2], "zz91")
	w:advance(8)
	ok(heard("Askerg Reed", mark), "the rider on the other stop hears from her")
	T.clean(w)
end)
