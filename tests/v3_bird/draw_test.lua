-- Version 3, UI.Bird: the card beside the flight map as a player uses it: what a click opens, what the x does, where it stands and when it goes.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local said = assert(loadfile(T.dir .. "/v3_bird/said.lua"))()

local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }

local function rider(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o or { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = { ["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime() } }
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	return w, r, W, W.Mod("UI.Bird")
end

-- what the page that opened asks for first counts as the player's own pick: UI.Picked was said in the click, before the page
local function order(W)
	local seen = {}
	local picked, show = W.UI.Picked, W.UI.Show
	W.UI.Picked = function(...) seen[#seen + 1] = "picked " .. tostring((...)) return picked(...) end
	W.UI.Show = function(page, what, ...) seen[#seen + 1] = page .. " " .. tostring(what) return show(page, what, ...) end
	return seen
end

test("v3 bird: Book and the card itself open that driver's page, say so first, and ask nobody", function()
	for _, part in ipairs({ "book", "hit" }) do
		local w, r, W, Mod = rider()
		w:openTaxiMap(r, NODES)
		w:advance(0.5)
		local c = Mod.Card()
		eq(said(c), "Summon 30 sec Fly about 9 min Mia · Tarren Mill · 50s")
		local seen, sent = order(W), #w.addonLog
		local at = H.rect(c)
		if part == "hit" then r:clickAt(at.l + 40, at.b + at.h - 30) else r:clickOn(c.book) end
		w:advance(1)
		eq(table.concat(seen, ", ", 1, 2), "picked request, confirm mia runner", part)
		eq(W.UI.state.confirmKey, "mia runner") ok(not H.visible(c), "the card is gone")
		ok(r.env.TaxiFrame:IsShown(), "the flight map stays")
		eq(#w.addonLog, sent, "nothing was sent")
		T.clean(w)
	end
end)

test("v3 bird: the x puts the card away for that flight map; the next one has its card", function()
	local w, r, W, Mod = rider()
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	local c = Mod.Card()
	ok(H.visible(c), "it shows")
	r:clickOn(c.x)
	w:advance(6)
	ok(not H.visible(c), "put away with its x: not again on this map")
	w:closeTaxiMap(r)
	w:advance(1)
	w:openTaxiMap(r, NODES)
	w:advance(1)
	ok(H.visible(c), "the next flight map has it")
	T.clean(w)
end)

test("v3 bird: nothing comes without a flight map: not at a dock with a driver across the water, nor where a guide sends the player", function()
	local w, r, W, Mod = rider({ spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	W.drivers["mia runner"].dest = "Undercity"
	W.Heading.Best = function() return { place = "Undercity", since = r.env.GetTime() } end
	local function onScreen()
		local n = 0
		for _, kid in ipairs({ r.env.UIParent:GetChildren() }) do if H.visible(kid) then n = n + 1 end end
		return n
	end
	local before = onScreen()
	r.player.mapID, r.player.x, r.player.y, r.player.subzone, r.player.zone = 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar"
	r:fire("ZONE_CHANGED")
	W.Fire("DRIVERS")
	for _ = 1, 8 do
		w:advance(5)
		eq(onScreen(), before, "nothing comes up")
	end
	eq(Mod.Card(), nil, "and no card was built")
	T.clean(w)
end)

test("v3 bird: a flight map that goes without a word takes the card along, and it never jumps first, also when Wuber opens or turns a page then", function()
	for _, then_ in ipairs({ "nothing", "window", "page" }) do
		local w, r, W, Mod = rider()
		w:openTaxiMap(r, NODES)
		w:advance(0.5)
		local c = Mod.Card()
		local at = H.rect(c)
		r.env.TaxiFrame:SetScript("OnHide", nil) -- (this script tells the game, which sends TAXIMAP_CLOSED)
		r.env.TaxiFrame:Hide()
		ok(H.visible(c), "no event came")
		if then_ == "window" then W.UI.Toggle(true) elseif then_ == "page" then W.Fire("PAGE", "home") end
		for _ = 1, 15 do
			w:advance(0.1)
			if H.visible(c) then
				local now = H.rect(c)
				ok(math.abs(now.l - at.l) < 1 and math.abs(now.b - at.b) < 1, then_ .. ": it stays where it was until it is gone")
			end
		end
		ok(not H.visible(c), "gone within a second or so")
		T.clean(w)
	end
end)

test("v3 bird: a card that can't be built says why once; the look a second later adds no error of its own", function()
	local w, r, W, Mod = rider()
	W.UI.Float = function() error("no card today") end
	w:openTaxiMap(r, NODES)
	for _, secs in ipairs({ 0.5, 3 }) do
		w:advance(secs)
		eq(Mod.Card(), nil)
		ok(tostring(W.lastError):find("no card today", 1, true), "the real error, not " .. tostring(W.lastError))
	end
	W.lastError = nil
	T.clean(w)
end)

test("v3 bird: who and where on one line while it fits; else a line each, without the dot", function()
	local w, r, W, Mod = rider()
	local d = W.drivers["mia runner"]
	for _, x in ipairs({ { "Mia Runner", "Tarren Mill", "Mia · Tarren Mill" }, { "Wolfgangbert Runner", "Light's Hope Chapel", "Wolfgangbert\nLight's Hope Chapel" },
		{ "Mia Runner", "Tarren Mill", "Mia · Tarren Mill" } }) do
		d.name, d.dest = x[1], x[2]
		w:openTaxiMap(r, NODES)
		w:advance(0.5)
		eq(Mod.Card().sub:GetText(), x[3])
		w:closeTaxiMap(r)
		w:advance(0.5)
	end
	T.clean(w)
end)

test("v3 bird: the words never lie on the portal, on each other, on the x or on a button, short or long", function()
	local w, r, W, Mod = rider()
	local function apart(c, what)
		local parts = { c.text, c.against, c.sub, c.fare, c.head.portal, c.x, c.book }
		local all = H.rect(c)
		for i, a in ipairs(parts) do
			if H.visible(a) then
				local p = H.rect(a)
				ok(p.l >= all.l - 0.5 and p.b >= all.b - 0.5 and p.l + p.w <= all.l + all.w + 0.5 and p.b + p.h <= all.b + all.h + 0.5, what .. ": part " .. i .. " is on the card")
				for j = i + 1, #parts do
					local q = parts[j]
					if H.visible(q) then
						q = H.rect(q)
						ok(p.l + p.w <= q.l + 0.5 or q.l + q.w <= p.l + 0.5 or p.b + p.h <= q.b + 0.5 or q.b + q.h <= p.b + 0.5, what .. ": parts " .. i .. " and " .. j .. " are apart")
					end
				end
			end
		end
	end
	for _, place in ipairs({ "Tarren Mill", "Light's Hope Chapel", "Feathermoon Stronghold" }) do
		for _, cant in ipairs({ false, true }) do
			local d = W.drivers["mia runner"]
			d.dest, d.name, d.price = place, "Wolfgangbert Runner", 125000
			W.FlightUnreachable = function() return cant end
			w:openTaxiMap(r, NODES)
			w:advance(0.6)
			ok(H.visible(Mod.Card()), place)
			apart(Mod.Card(), place .. (cant and ", no flight" or ""))
			w:closeTaxiMap(r)
			w:advance(0.3)
		end
	end
	T.clean(w)
end)

test("v3 bird: with Wuber's window open the card is clear of it and of the flight map, also in the gap between the two", function()
	for _, left in ipairs({ false, 893 }) do -- where the window opens by itself, and moved to the right of the map
		local w, r, W, Mod = rider()
		W.UI.Toggle(true)
		w:advance(2)
		local win = W.UI.state.win
		if left then
			win:ClearAllPoints()
			win:SetPoint("TOPLEFT", r.env.UIParent, "BOTTOMLEFT", left * r.env.UIParent:GetEffectiveScale() / win:GetEffectiveScale(), 740)
		end
		w:openTaxiMap(r, NODES)
		w:advance(1)
		local c = Mod.Card()
		ok(c and H.visible(c), "it shows")
		local at = H.rect(c)
		for name, f in pairs({ map = r.env.TaxiFrame, window = W.UI.state.phone or win }) do
			local q = H.rect(f)
			ok(at.l >= q.l + q.w - 0.5 or at.l + at.w <= q.l + 0.5 or at.b >= q.b + q.h - 0.5 or at.b + at.h <= q.b + 0.5,
				("the card at %d to %d is clear of the %s at %d to %d"):format(at.l, at.l + at.w, name, q.l, q.l + q.w))
		end
		T.clean(w)
	end
end)

-- (the game sends no OnHide for a card put away while the whole interface is hidden: Alt-Z, a cinematic)
test("v3 bird: the flight map closed with the interface hidden: the next flight map has its card", function()
	local w, r, W, Mod = rider()
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(H.visible(Mod.Card()), "up")
	r.env.UIParent:Hide()
	w:advance(0.5)
	r.env.TaxiFrame:Hide()
	r:fire("TAXIMAP_CLOSED")
	w:advance(1)
	r.env.UIParent:Show()
	w:advance(1)
	ok(not H.visible(Mod.Card()), "gone with its map") eq(W.UI.OtherCardUp(), nil, "nothing waits for it")
	w:openTaxiMap(r, NODES)
	w:advance(1)
	ok(H.visible(Mod.Card()), "there again: " .. tostring(Mod.Why()))
	T.clean(w)
end)

-- One card at a flight map: this one, and only while a driver beats the flight (until 24 Dec UI.Rider.FlightMap had one of its own). The nine sizes of the layout sweep, with
-- the big button and the chat where the game has them: the card stands where it stands when it was never disturbed.
local function atSize(px, py, ui, scale)
	local w, r, W, Mod = rider({ class = "WARLOCK", screenW = px / py * 768 / ui, screenH = 768 / ui, physW = px, physH = py })
	W.db.coach, W.db.scale, W.db.hints = true, scale, nil
	W.Drive.SetScale(scale)
	W.Drive.SetOpen(true)
	local chat = r.env.DEFAULT_CHAT_FRAME
	chat:ClearAllPoints()
	chat:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", 32, 95)
	chat:SetSize(430, 120)
	W.drivers["mia runner"].short, W.drivers["mia runner"].price = "Wolfgangbert", 1234567 -- (the longest words)
	w:advance(2)
	return w, r, W, Mod
end
for _, at in ipairs({ { 2662, 2089, 0.7353 }, { 1920, 1080, 1 }, { 3840, 2160, 1 } }) do
	test(("v3 bird: one card at a flight map, and none without an offer, at %dx%d"):format(at[1], at[2]), function()
		for _, scale in ipairs({ 1, 1.5, 2.2 }) do
			local tag = ("size %s: "):format(scale)
			local w, r, W, Mod = atSize(at[1], at[2], at[3], scale)
			w:openTaxiMap(r, NODES)
			w:advance(1)
			ok(H.visible(Mod.Card()), tag .. "this card came by itself")
			local alone = H.rect(Mod.Card())
			w:advance(3)
			ok(H.visible(Mod.Card()) and r.env.WuberFlightCard == nil, tag .. "one card")
			local still = H.rect(Mod.Card())
			ok(math.abs(still.l - alone.l) < 0.5 and math.abs(still.b - alone.b) < 0.5, tag .. "where it was")
			T.clean(w)
			-- nobody to offer: the map stands alone. A driver who comes while it is open brings the card, once asked
			w, r, W, Mod = atSize(at[1], at[2], at[3], scale)
			local drivers = W.drivers
			W.drivers = {}
			w:openTaxiMap(r, NODES)
			w:advance(1)
			ok(not (Mod.Card() and H.visible(Mod.Card())) and r.env.WuberFlightCard == nil, tag .. "no offer, no card")
			W.drivers = drivers
			local sent = #w.addonLog
			ok(Mod.Show(), tag .. "this card comes")
			ok(H.visible(Mod.Card()), tag .. "one card, at once")
			eq(#w.addonLog, sent, tag .. "nothing was sent")
			local came = H.rect(Mod.Card())
			ok(math.abs(came.l - alone.l) < 0.5 and math.abs(came.b - alone.b) < 0.5, tag .. "where it stands alone")
			w:closeTaxiMap(r)
			w:advance(1)
			W.drivers = {}
			w:openTaxiMap(r, NODES)
			w:advance(1)
			ok(not H.visible(Mod.Card()), tag .. "and none at the next flight map without an offer")
			T.clean(w)
		end
	end)
end
