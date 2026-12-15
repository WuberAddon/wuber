-- Tests of Drive.AutoReply (NeedsMageSupplies reads whole words), Drive.Queue (a supply request held as a
-- lead keeps its portal destination) and Core.Runtime (the join sound is the client's invite sound).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function setup()
	local w = H.NewWorld({})
	local a = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK", shards = 10 })
	w:advance(15)
	local DR = a.W.Drive
	local o = DR.opts()
	o.watchPublic, o.autoPublic, o.answerPortals, o.autoInvite = true, true, true, false
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	a.W.Eats = nil
	return w, a, DR
end

test("merged small: a Trade line with food or water words inside other words is no supply request", function()
	local _, a, DR = setup()
	local mod = a.W.Mod("Drive.AutoReply")
	for _, line in ipairs({
		"wtb port to org, out of fodder",
		"lf port org pewter",
		"WTB summon to Orgrimmar, selling pewter bars after",
		"port to org pls, got [Coarse Stone] for sewter",
		"lf port org, my kodo wants fodder 1g",
		"wtb port org watermelon seller here",
	}) do
		eq(mod.NeedsMageSupplies(line), false, line)
	end
end)

test("merged small: a Trade line asking for food or water, misspelled or run together, is a supply request", function()
	local _, a = setup()
	local mod = a.W.Mod("Drive.AutoReply")
	for _, line in ipairs({
		"wtb port to org and water",
		"WTB port org + Water!",
		"lf portal to org + magewater",
		"wtb port org watter",
		"wtb port org watr pls",
		"wtb port org wter",
		"wtb port org waetr",
		"wtb port org watre",
		"lf port org lvl 55 foodwater",
		"lf port org food/water",
		"wtb port org fod",
		"wtb port org foood",
		"wtb port org fodo",
		"wtb port org, 2 stacks of waters",
		"lf port org foodandwater",
		"lf port org waterpls",
		"lf port org magefood",
		"lf port org conjured water",
		"lf port org lvl55water",
	}) do
		eq(mod.NeedsMageSupplies(line), true, line)
	end
end)

test("merged small: a supply request held as a lead keeps the portal destination it asked for", function()
	local _, _, DR = setup()
	DR.PublicLine("wtb port to org and water", "Buyer Deal", true)
	local c = DR.Find("Buyer Deal")
	eq(c and c.state, "lead", "held as a lead")
	eq(c and c.portalAsk, "Orgrimmar", "the destination is on the lead")
	DR.PublicLine("wtb port to org and food", "Buyer Deal", true)
	eq(c and c.portalAsk, "Orgrimmar", "still there when the line is heard again")
end)

test("merged small: the join sound is the client's party invite sound", function()
	local _, a = setup()
	local W = a.W
	eq(a.env.SOUNDKIT.IG_PLAYER_INVITE, 880, "the fake client's constant")
	eq(W.SOUND.invite, a.env.SOUNDKIT.IG_PLAYER_INVITE, "W.SOUND.invite")
	W.db.sound = true
	local n = #a.sounds
	W.Sound("invite")
	eq(a.sounds[n + 1], a.env.SOUNDKIT.IG_PLAYER_INVITE, "played")
end)
