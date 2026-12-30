-- What stands at the foot of the Mage's page changes by itself: the click that was already on its way posts nothing and answers nobody unread.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local function posts(S, name)
	local n, last = 0, nil
	for _, p in ipairs(S.w.chatPosts or {}) do if p.from == name and p.kind == "CHANNEL" then n, last = n + 1, p.text end end
	return n, last
end

test("v3 eats moved: the buyer takes the order back 0.1 s before the Mage clicks Target Bea: nothing is posted in public chat", function()
	local S = X.scene({ fee = 5000 })
	X.accepted(S)
	S.m:setTarget(nil)
	S.w:advance(1)
	local at = X.point(S, S.m, "Target ")
	eq(at.said, "Target Bea Jones", "control")
	eq(posts(S, X.MAGE), 0, "control: nothing posted yet")
	S.b.W.Eats.CancelOrder(S.id)
	S.w:advance(0.4)
	eq(S.m.W.Eats.ActiveOrder(), nil, "control: the order is gone on the Mage's side")
	at.press()
	local n, line = posts(S, X.MAGE)
	eq(n, 0, "posted in public: " .. tostring(line))
	T.clean(S.w)
end)

-- every button on the Mage's page: its words and its middle
local function buttons(c)
	local out = {}
	for _, b in ipairs(X.buttons(c, "")) do
		local r = H.rect(b.f)
		if c:onScreen(b.f) then out[#out + 1] = { words = b.words, x = r.l + r.w / 2, y = r.b + r.h / 2, l = r.l, w = r.w, h = r.h } end
	end
	return out
end
local function sentAll(S)
	return ("a%d d%d x%d"):format(#X.sent(S, S.m, "a"), #X.sent(S, S.m, "d"), #X.sent(S, S.m, "x"))
end

for _, with in ipairs({ false, true }) do
	test("v3 eats moved: a new order arrives 0.1 s before the Mage clicks something else: the new buyer is not answered unread" .. (with and ", with one on the way" or ""), function()
		local probe = X.scene({ buyers = 2 })
		local function start(S)
			if with then
				X.accepted(S)
				S.m:setTarget(nil)
				S.w:advance(1)
			end
		end
		start(probe)
		local n = #buttons(probe.m)
		T.clean(probe.w)
		local bad = {}
		for i = 1, n do
			local S = X.scene({ buyers = 2 })
			start(S)
			local b = buttons(S.m)[i]
			X.sheet(S, S.b2)
			for _, part in ipairs({ -0.4, 0, 0.4 }) do
				local px = b.x + part * b.w
				S.px = S.px or {}
				S.px[#S.px + 1] = px
			end
			local before = sentAll(S)
			S.m:moveMouse(S.px[1], b.y)
			S.w:advance(0.3)
			X.press(S, S.b2, "Order \194\183")
			local id = S.b2.W.Eats.MyOrder().id
			S.w:advance(0.2)
			if (S.m.W.Eats.Order(id) or {}).state == "waiting" then
				S.m:clickAt(S.px[1], b.y)
				S.w:advance(0.4)
				if S.m.W.Eats.Order(id).state ~= "waiting" then bad[#bad + 1] = b.words .. " -> " .. S.m.W.Eats.Order(id).state end
			end
			T.clean(S.w)
		end
		eq(table.concat(bad, "; "), "", "answered unread")
	end)
end
