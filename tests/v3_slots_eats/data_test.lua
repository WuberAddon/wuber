-- Version 3, slots-eats: the made-up states (states.lua) are what the engine really says; and what Mod.Data and Mod.Acts of the three files
-- promise. The promises wait until a file has them: each is listed as pending with its reason, and runs by itself from the data half on.
-- The names of the fields and the acts are those of the plan of the job slots-eats. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local Made = assert(loadfile(T.dir .. "/v3_slots_eats/states.lua"))()
local MAGE, BUYER = T.ANA, T.BEA

local function world(class)
	local w = T.newWorld({ tradeOrder = "real" })
	local c = class == "MAGE" and E.mage(w, MAGE) or T.rider(w, BUYER, { class = "PRIEST" })
	T.settle(w)
	return w, c
end
local function keys(t, not_)
	local out = {}
	for k in pairs(t) do if not (not_ or {})[k] then out[#out + 1] = tostring(k) end end
	table.sort(out)
	return out
end
local function within(made, real, what)
	for _, k in ipairs(keys(made)) do
		ok(real[k] ~= nil, what .. ": the engine has no field " .. k .. " (it has " .. table.concat(keys(real), " ") .. ")")
		eq(type(made[k]), type(real[k]), what .. "." .. k)
	end
end

test("v3 slots eats data: the made-up Mages, orders and bags have the engine's fields, and its answers are asked by their real names", function()
	local w, m, b, id = E.accepted()
	w:advance(1)
	within(Made.MAGES[1], b.W.Eats.Couriers()[1], "a Mage")
	within(Made.mine("accepted"), b.W.Eats.Order(id), "the buyer's order")
	within(Made.offer(1, "accepted"), m.W.Eats.Order(id), "the Mage's order")
	within({ water = 1, food = 1, byHand = false, rows = {} }, m.W.Eats.Stock(), "the bags")
	within({ id = 1, kind = "water", count = 1 }, m.W.Eats.Stock().rows[1], "one kind in the bags")
	local n, ids = 0, {}
	for _, part in ipairs({ "order", "mage", "handover" }) do
		for _, s in ipairs(Made[part]) do
			n = n + 1
			ok(not ids[part .. s.id], "two states called " .. s.id)
			ids[part .. s.id] = true
			for name in pairs(s.data.says or {}) do eq(type(m.W.Eats[name]), "function", s.id .. ": Eats." .. name) end
			for _, words in ipairs(s.shows) do
				local key = type(words) == "table" and words[1] or words
				local name = key == "Miarosalind" or key == "Ann"
				ok(name or rawget(m.W.L, key) ~= nil or T.readFile(T.H.ADDONS.Wuber .. "/Locales/deDE.lua"):find(('L["%s"]'):format(key:gsub("\194\183", "\\194\\183")), 1, true)
					or T.readFile(T.H.ADDONS.Wuber .. "/Locales/deDE.lua"):find(('L["%s"]'):format(key), 1, true), s.id .. ": no such words in Wuber: " .. key)
			end
			local o = s.data.mine
			if o then ok(b.W.Eats.StatusText(o), s.id .. ": the engine has a sentence for the state " .. o.state) end
		end
	end
	for _, s in ipairs(Made.unseen) do
		ok(T.readFile(T.H.ADDONS.Wuber .. "/Locales/deDE.lua"):find(('L["%s"]'):format(s.words), 1, true), s.id .. ": no such words in Wuber: " .. s.words)
	end
	ok(n >= 60, "control: all states read: " .. n)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- What the data half promises
---------------------------------------------------------------------------
local function promise(file, name, fn)
	local src = T.readFile(T.H.ADDONS.Wuber .. "/UI/Eats/" .. file .. ".lua") or ""
	if src:find("function Mod.Data", 1, true) then return test(name, fn) end
	T.pending(name, "UI/Eats/" .. file .. ".lua has no Mod.Data yet: the data half of slots-eats (its first commit when the turn comes)", fn)
end
-- nothing but plain tables, texts, numbers and true or false; no table twice on the way down
local function plain(t, path, on)
	on = on or {}
	ok(not on[t], path .. " is inside itself")
	on[t] = true
	ok(getmetatable(t) == nil, path .. " has a metatable")
	for k, v in pairs(t) do
		local at = path .. "." .. tostring(k)
		local kind = type(v)
		if kind == "table" then plain(v, at, on) else ok(kind == "string" or kind == "number" or kind == "boolean", at .. " is a " .. kind) end
	end
	on[t] = nil
end
local function same(a, b, path)
	eq(table.concat(keys(a), " "), table.concat(keys(b), " "), path)
	for k, v in pairs(a) do
		if type(v) == "table" then same(v, b[k], path .. "." .. tostring(k)) else eq(v, b[k], path .. "." .. tostring(k)) end
	end
end
-- every offer in d: { path, offer }. An offer has an act
local function offers(d, path, out)
	out = out or {}
	if type(d.act) == "string" then out[#out + 1] = { path, d } end
	for k, v in pairs(d) do if type(v) == "table" and k ~= "arg" then offers(v, path .. "." .. tostring(k), out) end end
	return out
end
local FILES = { { "Shop", "UI.Eats.Shop", "order" }, { "Console", "UI.Eats.Console", "mage" }, { "Handover", "UI.Eats.Handover", "handover" } }
for _, f in ipairs(FILES) do
	promise(f[1], "v3 slots eats data: " .. f[2] .. ": plain data for every state, the same twice, nothing sent, and every offer has its act", function()
		for _, class in ipairs({ "PRIEST", "MAGE" }) do
			local w, c = world(class)
			local Mod = c.W.Mod(f[2])
			for _, s in ipairs(Made[f[3]]) do
				if (s.data.mage == true) == (class == "MAGE") then
					Made.install(c.W, s.data)
					local before = #T.msgs(w, "O", c.player.name)
					local arg = { role = s.data.mage and "mage" or "buyer", mode = "sheet", mage = "mia-demo", water = 1, food = 0, more = true }
					local d = Mod.Data(arg)
					if d then
						plain(d, s.id)
						same(d, Mod.Data(arg), s.id .. " asked again")
						for _, o in ipairs(offers(d, s.id)) do
							eq(type(Mod.Acts[o[2].act]), "function", o[1] .. ": the act " .. o[2].act)
							ok(type(o[2].label) == "string" and o[2].label ~= "", o[1] .. ": its words")
						end
					end
					eq(#T.msgs(w, "O", c.player.name), before, s.id .. ": looking sends nothing")
				end
			end
			T.clean(w)
		end
	end)
end

-- a buyer and a Mage who delivers for 50s, and what the order screen offers for one stack of water
local function sheet()
	local w = T.newWorld({ tradeOrder = "real" })
	local m, b = E.mage(w, MAGE), T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 60)
	m:setBag(5349, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local Mod = b.W.Mod("UI.Eats.Shop")
	local d = Mod.Data({ mode = "sheet", mage = b.W.Key(MAGE), water = 1, food = 1 })
	return w, m, b, Mod, d.order
end
promise("Shop", "v3 slots eats data: the order's offer carries the Mage, the goods and the price it says, and the act orders just that or nothing", function()
	local w, m, b, Mod, o = sheet()
	eq(o.act, "order")
	eq(o.arg.key, b.W.Key(MAGE), "the Mage")
	eq(o.arg.fee, 5000, "the price on the button")
	eq(#o.arg.rows, 2, "the goods")
	ok(o.label:find("50s", 1, true), "which its words say: " .. o.label)
	-- dearer or cheaper: what the button said is not so any more
	m.W.Eats.SetFee(5001)
	w:advance(1)
	local done, why = b.W.UI.Act(Mod, o.act, o.arg)
	eq(done, false, "one copper more than shown") eq(why, "changed")
	eq(b.W.Eats.MyOrder(), nil, "nothing ordered")
	m.W.Eats.SetFee(4000)
	w:advance(1)
	done, why = b.W.UI.Act(Mod, o.act, o.arg)
	eq(done, false, "nor for less than shown") eq(why, "changed")
	eq(b.W.Eats.MyOrder(), nil, "nothing ordered")
	m.W.Eats.SetFee(5000)
	w:advance(1)
	eq((b.W.UI.Act(Mod, o.act, o.arg)), true, "as shown: ordered")
	eq(b.W.Eats.MyOrder().fee, 5000, "at that price")
	eq((b.W.UI.Act(Mod, o.act, o.arg)), false, "and not twice")
	T.clean(w)
end)
promise("Shop", "v3 slots eats data: goods the Mage no longer has, and a Mage who stopped, are no order", function()
	local w, m, b, Mod, o = sheet()
	m:setBag(5349, 0)
	m.W.Eats.CanMake = function() return 0 end
	m.W.Eats.SetFee(4999)
	w:advance(1)
	local done, why = b.W.UI.Act(Mod, o.act, o.arg)
	eq(done, false, "the food is gone") eq(why, "changed")
	m.W.Eats.SetDelivering(false)
	w:advance(1)
	done, why = b.W.UI.Act(Mod, o.act, o.arg)
	eq(done, false, "the Mage is gone") eq(why, "mage")
	eq(b.W.Eats.MyOrder(), nil, "nothing ordered")
	w:enterCombat(b)
	done, why = b.W.UI.Act(Mod, o.act, o.arg)
	eq(done, false) eq(why, "combat", "the fight comes first")
	T.clean(w)
end)
promise("Console", "v3 slots eats data: an answer names its order: Accept and Decline of one never touch another, and an order that is gone gets no answer", function()
	local w = T.newWorld({ tradeOrder = "real" })
	local m, b, b2 = E.mage(w, MAGE), T.rider(w, BUYER, { class = "WARRIOR" }), T.rider(w, T.BOB, { class = "PRIEST" })
	T.settle(w)
	m:setBag(5350, 80)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local one = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	local two = b2.W.Eats.PlaceOrder(b2.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	local Mod = m.W.Mod("UI.Eats.Console")
	local d = Mod.Data({})
	eq(#d.orders, 2) eq(d.orders[1].id, one, "the older first") eq(d.orders[2].id, two)
	eq(d.orders[2].accept.arg, two, "the offer names its order")
	local first = d.orders[1].accept
	b.W.Eats.CancelOrder(one)
	w:advance(1)
	local done = m.W.UI.Act(Mod, first.act, first.arg)
	eq(done, false, "that order is gone")
	eq((b2.W.Eats.MyOrder() or {}).state, "waiting", "and nobody else was answered")
	T.clean(w)
end)
promise("Handover", "v3 slots eats data: Order again carries the goods and the fee of now, and says that fee", function()
	local w, m, b, id = E.accepted()
	E.trade(w, m, b)
	m.W.Eats.SetFee(990000)
	w:advance(2)
	eq((b.W.Eats.Order(id) or {}).state, "delivered", "control: delivered")
	local Mod = b.W.Mod("UI.Eats.Handover")
	local o = Mod.Data({ role = "buyer" }).again
	ok(o.label:find("99g", 1, true), "said: " .. o.label)
	eq(o.arg.fee, 990000) eq(o.arg.key, b.W.Key(MAGE)) eq(#o.arg.rows, 2)
	o.arg.fee = 5000
	local done, why = b.W.UI.Act(Mod, o.act, o.arg)
	eq(done, false, "a button that said 50s orders nothing at 99g") eq(why, "changed")
	T.clean(w)
end)
