-- 3.0.0, Wuber Eats: an open driver orders food and stays free to invite riders; a Mage who waits for a driver makes no group of their
-- own; "Your orders aren't getting through" goes with the first answer; nothing to pay is said in the player's own language.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local R = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local ROWS = { { item = "w", stacks = 1 } }

local function deliver(m)
	m:setBag(X.WATER, 200) m:setBag(X.FOOD, 200)
	m.W.Eats.SignUp() m.W.Eats.SetDelivering(true)
end

for _, open in ipairs({ true, false }) do
	test("v300 a Warlock on their own orders food, " .. (open and "open as a driver: no group, and a rider is still invited" or "closed: the Mage's invite is taken as before"), function()
		local w = H.NewWorld({ tradeOrder = "real" })
		local d = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK", shards = 25, money = 5000000, saved = { Wuber = { chars = {
			["ana smith"] = { crew = {}, captain = "", wizard = true, price = 20000 } } } } })
		local m = E.mage(w, "Mia Baker")
		T.settle(w)
		deliver(m)
		w:advance(3)
		local DR, key = d.W.Drive, d.W.Key("Mia Baker")
		if open then ok(DR.SetOpen(true), "control: open") w:advance(20) end
		local id = d.W.Eats.PlaceOrder(key, ROWS)
		ok(id, "control: ordered")
		w:advance(2)
		ok(m.W.Eats.AcceptOrder(id), "control: the Mage says yes")
		w:advance(3)
		eq(d.W.Eats.MyOrder().state, "accepted", "the order is on either way")
		eq(d.W.InGroupWith(key), not open, "in the Mage's group")
		if open then
			w:addBot("Ben Walker", { spot = "Undercity", class = "ROGUE" })
			w:botWhisper("Ben Walker", d, "summon pls")
			w:advance(8)
			local c = DR.customers["ben walker"]
			ok(c and c.state ~= "queued", "the rider is invited: " .. tostring(c and c.state))
		end
		T.clean(w)
	end)
end

for _, waits in ipairs({ true, false }) do
	test("v300 a Mage says yes to an order " .. (waits and "while they wait for their own driver: no group of their own, and the driver's invite works" or "with no ride: the buyer is invited as before"), function()
		local S = X.scene()
		X.order(S)
		if waits then R.put(S.w, S.m, "accepted") S.w:advance(1) end
		local mia = S.w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
		eq(S.m.W.RideActive(), waits, "control")
		ok(S.m.W.Eats.AcceptOrder(S.id), "the Mage says yes")
		eq(S.m.W.Eats.InviteBlock(S.id), waits and "ride" or nil, "why no invite goes out")
		S.w:advance(2)
		eq(S.m.W.InGroupWith(S.m.W.Key(X.BUYER)), not waits, "with the buyer")
		if waits then
			S.w:invite(mia, X.MAGE)
			S.w:advance(2)
			eq(S.m.W.InGroupWith(S.m.W.Key("Mia Runner")), true, "in the driver's group")
		end
		T.clean(S.w)
	end)
end

for _, how in ipairs({ "yes", "no" }) do
	test("v300 three Mages gave no answer, the fourth says " .. how .. ": the page no longer says that orders do not get through", function()
		local w = T.newWorld({ tradeOrder = "real" })
		local names, mages = { T.ANA, T.CAL, "Mirelle", "Dorna" }, {}
		for i, n in ipairs(names) do mages[i] = E.mage(w, n) end
		local b = T.rider(w, T.BEA, { class = "WARRIOR", money = 5000000 })
		T.settle(w)
		for _, m in ipairs(mages) do deliver(m) end
		w:advance(3)
		local Eb = b.W.Eats
		for i = 1, 3 do
			ok(Eb.PlaceOrder(b.W.Key(names[i]), ROWS), "control: order " .. i)
			w:advance(Eb.EATS.ANSWER_WAIT + 2)
		end
		b.W.UI.Show("Eats")
		w:advance(2)
		ok(X.says(b, "getting through"), "control: it says so after three")
		w:advance(170)
		local id = Eb.PlaceOrder(b.W.Key(names[4]), ROWS)
		ok(id, "control: order 4")
		w:advance(1)
		if how == "yes" then ok(mages[4].W.Eats.AcceptOrder(id)) else ok(mages[4].W.Eats.DeclineOrder(id)) end
		w:advance(3)
		eq(Eb.Silent(), false, "orders get through")
		ok(not X.says(b, "getting through"), "the page: " .. X.words(b))
		T.clean(w)
	end)
end

test("v300 nothing to pay is said in the player's language, and stays English where W.Money goes into chat", function()
	local w = T.newWorld()
	w:setLocale("deDE")
	local r = T.rider(w, T.BEA)
	T.settle(w)
	local W = r.W
	eq(W.MoneyShown(0), "kostenlos", "on a screen")
	eq(W.MoneyShown(nil), "kostenlos", "nothing said")
	eq(W.MoneyShown(15000), W.Money(15000), "a fare reads as ever")
	eq(W.Money(0), "free", "in chat")
	eq(W.Mod("UI.Kit").money(0), "kostenlos", "what the pages use")
	local o = { role = "buyer", state = "accepted", fee = 0 }
	ok(W.Eats.ByHandText(o):find("kostenlos", 1, true), "what a buyer types: " .. W.Eats.ByHandText(o))
	T.clean(w)
end)
