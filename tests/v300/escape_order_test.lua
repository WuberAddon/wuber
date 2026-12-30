-- Two cards over each other: Escape closes the one on top, then the one under it, then the window, in whatever order they went before. And
-- food for a guild member is known as that also right after a login, before the game has its guild list.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local function window()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	c.W.UI.Toggle(true) w:advance(2)
	local list = c.env.UISpecialFrames
	local at for i, n in ipairs(list) do if n == "WuberFrame" then at = i end end
	ok(at, "control: Escape closes the window")
	return w, c, function() return c.env.UISpecialFrames[at] end, #list
end

test("v300 escape order: two cards of the window: Escape takes the top one first, and the window at last, whichever went first", function()
	for _, first in ipairs({ "top", "under" }) do
		local w, c, now, n = window()
		local Theme, win = c.W.Theme, c.env.WuberFrame
		local one, two = Theme.Sheet(win, 200, "One"), Theme.Sheet(win, 200, "Two")
		one:Open() w:advance(0.5)
		eq(now(), one:GetName())
		two:Open() w:advance(0.5)
		eq(now(), two:GetName(), first .. ": the top one has Escape")
		if first == "top" then two:Close(true) eq(now(), one:GetName(), "then the one under it") one:Close(true)
		else one:Close(true) eq(now(), two:GetName(), "the top one still has it") two:Close(true) end
		eq(now(), "WuberFrame", first .. ": and the window again")
		eq(#c.env.UISpecialFrames, n, "nothing added")
		T.clean(w)
	end
end)

test("v300 escape order: a card inside a card: the window has Escape again when the outer one went first", function()
	local w, c, now = window()
	local Theme, win = c.W.Theme, c.env.WuberFrame
	local one = Theme.Sheet(win, 300, "One")
	one:Open() w:advance(0.5)
	local two = Theme.Sheet(one.body, 100, "Two")
	two:Open() w:advance(0.5)
	eq(now(), two:GetName())
	one:Close(true) w:advance(0.5)
	two:Close(true) w:advance(0.5)
	eq(now(), "WuberFrame")
	T.clean(w)
end)

test("v300 escape order: food for a guild member is known as that before the game has its guild list", function()
	local w = T.newWorld()
	local asked = 0
	local m = E.mage(w, T.ANA, { spot = { mapID = 1454, x = 0.2, y = 0.8, zone = "Orgrimmar", sub = "" }, prepare = function(env)
		env.IsInGuild = function() return true end
		env.GetNumGuildMembers = function() return 0, 0 end
		env.GetGuildInfo = function() return "Our Guild", "Member", 3, nil end
		env.C_GuildInfo = env.C_GuildInfo or {}
		env.C_GuildInfo.GuildRoster = function() asked = asked + 1 end
	end })
	local b = T.rider(w, T.BEA, { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp() m.W.Eats.SetDelivering(true) w:advance(20)
	asked = 0
	local id = b.W.Eats.PlaceOrder(b.W.Key(T.ANA), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(id and m.W.Eats.AcceptOrder(id), "control: accepted") w:advance(2)
	ok(w:player(T.BEA).group, "control: in the Mage's group for it")
	ok(asked > 0, "the game is asked for the list")
	m.W.Eats.MarkDelivered(id, "trade") w:advance(1)
	eq(m.W.Eats.TitleCount(), 0)
	T.clean(w)
end)
