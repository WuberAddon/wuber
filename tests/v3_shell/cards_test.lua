-- (3.0.0) The flat cards of 2.6.0 while the window is glass: "Heard in chat" and "Your usual", and the Drive console's cards.
-- The window tells the shared parts that it is glass (T.GlassWindow), and from then on a flat card is the look table's "plain" one:
-- a thin fill and a faint line, in dark and light themes and after a hover. On the 2.9 handset: tests/look260/flat_cards_test.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function near(a, b) return math.abs((a or -1e9) - (b or 1e9)) < 0.02 end

local function filled(Th, card, tok, alpha, what)
	ok(card and H.visible(card.card or card), what .. ": it shows")
	eq(card.bg.colour, tok, what .. ": its fill")
	local R, G, B, A = Th.RGB(tok, alpha)
	ok(next(card.bg.parts) ~= nil, what .. ": it has a fill")
	for k, t in pairs(card.bg.parts) do
		ok(H.visible(t), what .. ": fill part " .. tostring(k) .. " shows")
		local r, g, b, a = t:GetVertexColor()
		ok(near(r, R) and near(g, G) and near(b, B) and near(a or 1, A), ("%s: fill part %s is drawn as asked: %.2f, not %.2f"):format(what, tostring(k), a or 1, A))
	end
end
local function plain(Th, card, what)
	filled(Th, card, Th.Look("plain.fill"), Th.Look("plain.alpha"), what)
	ok(Th.Look("plain.alpha") > 0 and Th.Look("plain.alpha") < 0.5, what .. ": and what is behind it is seen through it")
end
local function lined(Th, card, what)
	ok(card.edge and card.edge.parts, what .. ": it has a line")
	eq(card.edge.colour, Th.Look("plain.border"), what .. ": the line's colour")
	for k, t in pairs(card.edge.parts) do ok(H.visible(t), what .. ": line part " .. tostring(k) .. " shows") end
end

local function drv(env, name, dest, price)
	return { name = name, key = name:lower(), short = name, dest = dest, price = price, state = "open", team = 3,
		service = name .. "'s Rides", heard = env.GetTime(), queue = 0 }
end

for _, theme in ipairs({ "classic", "daylight", "parchment" }) do
test("v3 shell cards: Heard in chat, Your usual and a driver under the mouse are the look's plain cards: " .. theme, function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local W, UI, Th = c.W, c.W.UI, c.W.Theme
	W.db.heardSellers, W.db.coach, W.db.tipsOn = true, true, false
	local list = { drv(c.env, "Mia", "Thunder Bluff", 12000), drv(c.env, "Zed", "Undercity", 7500) }
	UI.Drivers = function() return list end
	UI.Driver = function(key) for _, d in ipairs(list) do if d.key == key then return d end end end
	W.Usual = function() return { dest = "Thunder Bluff", driverKey = "mia" } end
	W.AlreadyAt = function() return nil end
	Th.SetTheme(theme)
	UI.Toggle(true)
	w:advance(3)
	w:chatFrom("Dan Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade")
	w:advance(3)
	UI.Refresh(true)
	w:advance(2)
	local s = UI.state.screens.home
	ok(Th.GlassWindow(), "control: the window is glass")
	-- the drivers stand on the window itself; the one under the mouse lies on the plain card
	local row = UI.state.cards["zed"]
	ok(H.visible(row) and s.rows.bg == nil and not (row.card and row.card:IsShown()), "a driver at rest has no card")
	c:hoverOn(row)
	local lit = row.card and row.card.wuberSurface
	ok(lit and H.visible(row.card), "the driver under the mouse has one")
	plain(Th, { bg = lit.fill, IsShown = function() return true end, card = row.card }, "the driver under the mouse")
	lined(Th, lit, "the driver under the mouse")
	c:moveMouse(1, 1)
	ok(not row.card:IsShown(), "and none again when it has left")
	local u = s.usual
	plain(Th, u, "Your usual")
	if not c:onScreen(u) then c:scrollIntoView(u) end
	eq(c:hoverOn(u), u, "the mouse is over Your usual")
	eq(u.bg.colour, "hover", "it lights up")
	c:moveMouse(1, 1)
	plain(Th, u, "Your usual, left again")
	eq(u.edge.colour, "accent", "with its own accent line, and no second one")
	UI.Drivers = function() return {} end
	UI.Refresh(true)
	w:advance(1)
	plain(Th, s.heardRows, "Heard in chat")
	lined(Th, s.heardRows, "Heard in chat")
	T.clean(w)
end)
end

test("v3 shell cards: the Drive console's cards have the look's line and no fill of their own", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, Th = a.W, a.W.Drive, a.W.Theme
	local queue = { { name = "Dan Rider", key = "dan rider", state = "joined", source = "whisper", at = 0, price = 5000, paid = 0 } }
	DR.Shards = function() return 12 end
	DR.Sorted = function() return queue end
	DR.customers = { ["dan rider"] = queue[1] }
	DR.IsOpen = function() return true end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	for _ = 1, 3 do
		W.Driver.RefreshNow()
		w:advance(1)
	end
	local v = W.Driver.ui.console
	ok(Th.GlassWindow(), "control: the window is glass")
	local function clear(card, what)
		filled(Th, card, "panel", 0, what)
		lined(Th, card, what)
	end
	for _, id in ipairs({ "classic", "daylight" }) do
		Th.SetTheme(id)
		w:advance(1)
		plain(Th, v.qcards[1], id .. ", the queue card")
		lined(Th, v.qcards[1], id .. ", the queue card")
		plain(Th, v.business, id .. ", Your business")
		lined(Th, v.business, id .. ", Your business")
	end
	queue, DR.customers = {}, {}
	W.Driver.RefreshNow()
	w:advance(1)
	-- (3.0: drawn anew, UI.Driver.Build)
	eq(v.stayCard.surface.kind, "plain", "the waiting-room card is one of the look's plain cards")
	plain(Th, v.stayCard, "the waiting-room card")
	lined(Th, v.stayCard.surface, "the waiting-room card")
	DR.IsOpen = function() return false end
	W.Driver.RefreshNow()
	w:advance(1)
	ok(H.visible(v.empty) and v.empty.bg == nil and v.empty.surface == nil, "the empty queue is a portal on the glass, with no card of its own")
	T.clean(w)
end)
