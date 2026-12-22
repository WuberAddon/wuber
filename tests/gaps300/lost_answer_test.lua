-- A driver on 2.6.4 whose list reached the rider without her own row (that whisper was lost) is asked once more, by herself, 30 seconds
-- later (Wuber/Net/RingTurn.lua, askOldAgain). Without it the rider waits for the next round, up to a minute, and no other test notices:
-- they allow the full minute, which the round just makes.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local DRIVER, TELLER, RIDER, SPOT = "Old Turner", "New Turner", T.TESTCHAR, "Ratchet"

-- lost: her own row never arrives. Returns when the rider asked her once more, in seconds after her list came.
local function scene(lost)
	local w = T.newWorld({ seed = 38 })
	for _, name in ipairs({ DRIVER, TELLER }) do w:addBot(name, { spot = SPOT }) end
	local r = R.rider(w, RIDER, { rewrite = R.onLists, packed = true, turn = true })
	w:splitChannel(r, "lonely") -- she hears nobody unless she asks
	local W, RL = r.W, r.W.Mod("Net.RingList")
	W.Mod("Net.Rings").K.MIN_VER = W.VERSION
	T.settle(w)
	local function asks()
		local out = {}
		for _, m in ipairs(T.msgs(w, "Q", RIDER, "WHISPER")) do if m.target == DRIVER then out[#out + 1] = m.at end end
		return out
	end
	local function says(name, version)
		w:inject(name, "D~1~" .. SPOT .. "~1413~500~500~6100~~open~1~0~~" .. version .. "~~~~Stormrage", "WHISPER", r)
	end
	-- a driver of today, asked for her table as the window opens, tells of the 2.6.4 driver
	says(TELLER, W.VERSION)
	w:advance(1)
	W.UI.Toggle(true)
	w:advance(3)
	w:inject(TELLER, W.Encode("Z", unpack((RL.buildZ("f", { { name = DRIVER, state = "o", price = 6100, age = 3, mark = 1 } }, nil, SPOT)))), "WHISPER", r)
	w:advance(0.1)
	local d = W.drivers[W.Key(DRIVER)]
	ok(d and d.told, "the rider knows of her second-hand")
	for _ = 1, 400 do
		if #asks() > 0 then break end
		w:advance(0.5)
	end
	local first = #asks()
	ok(first > 0, "and asks her")
	-- her answer as 2.6.4 gives it: her own row (D), then her list (M)
	if not lost then says(DRIVER, "2.6.4") end
	w:inject(DRIVER, W.Encode("M", unpack((RL.buildM("f", SPOT, { { name = TELLER, state = "o", price = 6100, age = 3, mark = 1 } })))), "WHISPER", r)
	local since = w.time
	w:advance(35)
	local all, again = asks(), {}
	for i = first + 1, #all do again[#again + 1] = all[i] - since end
	return again
end

test("gaps 300: a 2.6.4 driver whose own row was lost is asked again by herself 30 seconds on", function()
	local again = scene(true)
	eq(#again, 1, "one more question")
	ok(again[1] >= 29, "after " .. tostring(again[1]) .. " s")
end)

test("gaps 300: a 2.6.4 driver whose own row came is not asked again after 30 seconds", function()
	eq(#scene(false), 0, "no question for nothing")
end)
