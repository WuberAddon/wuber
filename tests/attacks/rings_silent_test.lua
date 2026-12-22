-- tests/attacks/rings_silent_test.lua: "Where to?" finds the open drivers its home told it about by whispering them a question. That
-- code looks at the page from inside a silent pcall (Net/RingRider.lua), so moving the page would end it without a word: riders
-- would just find fewer drivers. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ok = T.ok

local SPOT, HOME, TOLD = "Ratchet", "Lig Housea", "Ann Toldone"

-- a rider on "Where to?" whose home told her of one open driver she has not heard herself; returns the questions she whispers him
local function asks()
	local w = T.newWorld({ seed = 52 })
	local r = R.rider(w) -- (the home design alone, as the other ring tests have it)
	local W = r.W
	w:splitChannel(r, "lonely")
	W.Mod("Net.Rings").K.MIN_VER = W.VERSION
	W.Mod("Net.RingRider").K.SELF_AUDIT = false -- (her check on her home is another question)
	w:addBot(HOME, { spot = SPOT })
	w:addBot(TOLD, { spot = SPOT })
	W.db.seenDrivers[W.Key(HOME)] = { name = HOME, addr = HOME, at = r.env.time() - 11, place = SPOT }
	T.settle(w)
	W.db.coach = true
	W.SetAdvanced(false)
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(4)
	ok(#r:findText("^Where to") > 0, "control: Where to? is up")
	w:inject(HOME, "D~1~" .. SPOT .. "~1413~500~500~6000~~busy~1~0~~" .. W.VERSION .. "~~~~Stormrage", "WHISPER", r)
	local list = W.Mod("Net.RingList").buildM("f", "", { { name = TOLD, state = "o", price = 5000, age = 5, mark = 1 } }, nil)
	w:inject(HOME, W.Encode("M", unpack(list)), "WHISPER", r)
	w:advance(2)
	W.UI.RefreshNow()
	local d = W.drivers[W.Key(TOLD)]
	ok(d and W.Mod("Net.RingRider").isTold(d), "control: her home told her of an open driver")
	w:advance(8)
	local n = 0
	for _, m in ipairs(T.msgs(w, "Q", r.player.name, "WHISPER")) do
		if m.target:lower() == TOLD:lower() then n = n + 1 end
	end
	return n, w, r
end

A.attack("rings-ask", "Where to? asks the open driver its home told it about", function()
	local n, w = asks()
	A.promise(n == 1, "the told driver is asked, once (" .. n .. ")")
	T.clean(w)
end)

-- The same with the page kept under another name in UI/Rider/Home.lua, as a rebuilt page will be.
A.attack("rings-moved", "the page moves in the code: the question still goes out, or an error says it does not", function()
	A.with({ name = "the page under another name", edits = {
		{ file = "UI/Rider/Home.lua", find = "s.where", put = "s.wherePart", times = "all" } } }, function()
		local n, w, r = asks()
		A.promise(n == 1 or #w.errors > 0 or r.W.lastError ~= nil, "ring discovery never stops without a word")
		if n == 1 then T.clean(w) end
	end)
end)
