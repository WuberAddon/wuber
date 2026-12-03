-- Clickers wanted (2.5.0): the H kind has its own place in the send queue: a queued D, Q or W is never replaced,
-- reordered or dropped by it. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("clickers queue: an H never replaces a queued D, Q or W; everything goes out in order", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	w:advance(30)
	local start = #w.addonLog
	-- the burst: four messages at once, the rest wait in the queue
	for i = 1, 4 do W.SendTo("Bea Jones", "B", "r" .. i) end
	W.SendChannel("D", "Undercity", 0, 1, 1, 5000, "", "open", "", 4, "H")
	W.SendChannel("H", "A", "Stratholme", 0, 2, "H", 30)
	W.SendChannel("Q", "0")
	W.SendChannel("H", "A", "Gadgetzan", 0, 1, "H", 29)
	W.SendChannel("W", "Gadgetzan", 6000, "H", 30)
	w:advance(20)
	local kinds = {}
	for i = start + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.prefix == "WUBER" and e.chatType == "CHANNEL" and (e.target == nil or type(e.target) == "number") then
			kinds[#kinds + 1] = e.text:match("^([^~]*)") .. (e.text:match("^H~1~A~([^~]*)") or "")
		end
	end
	local seq = table.concat(kinds, ",")
	ok(seq:find("D", 1, true), "the D went out: " .. seq)
	ok(seq:find("Q", 1, true), "the Q went out: " .. seq)
	ok(seq:find("W", 1, true), "the W went out: " .. seq)
	eq(select(2, seq:gsub("H", "")), 1, "the two H became one (they share their own key): " .. seq)
	ok(seq:find("HGadgetzan", 1, true), "the newer H replaced the older one: " .. seq)
	ok(seq:find("D", 1, true) < seq:find("H", 1, true), "the D went before the H: " .. seq)
	T.clean(w)
end)
