-- The cards of UI/InFlight.lua, which come by themselves: the offer in the air, the two Helper cards, the web address to copy, the
-- Mage tip and the question about the realm's type.

-- g.data: view, and for view "flight": name, dest, price, avg (how long a summon takes them), left; "nudge": status, fix; "mage": how;
-- "realm": claims (what others here said)
local function data(g)
	local W, d = g.W, g.data
	W.HelperStatus = function() return d.status or "none" end
	if d.view == "flight" then
		local driver = { name = d.name or "Mia Runner", key = (d.name or "Mia Runner"):lower(), dest = d.dest or "Tarren Mill", price = d.price or 5000,
			state = "open", team = 3, service = "Mia's Rides", avgSummon = d.avg, heard = g.env.GetTime() }
		W.drivers = { [driver.key] = driver }
		W.OnTaxi = function() return true end
		W.FlightLeft = function() return d.left or 270, driver.dest end
	elseif d.view == "mage" then
		W.Eats.IsOn, W.Eats.IsMage, W.Eats.SignedUp = function() return true end, function() return true end, function() return false end
		W.Eats.CanMake = function() return 20 end
	elseif d.view == "realm" then
		W.Ruleset = function() return nil end
		W.RealmClaims = function() return d.claims or {} end
	end
end

local function open(g)
	local W, d = g.W, g.data
	local Bird = W.Mod("UI.Bird")
	if d.view == "flight" then
		W.Mod("UI.InFlight").Check()
	elseif d.view == "copy" then
		g.UI.ShowHelperCopy()
	elseif d.view == "nudge" then
		W.db.helperNudgeOff, W.db.helperNudgeAt = false, nil
		g.wait(65)
		if d.fix then g.click(Bird.HelperCard().primary) end
	elseif d.view == "helper" then
		Bird.ShowGetHelper(nil, true)
	elseif d.view == "mage" then
		Bird.TryMageTip(true)
		if d.how then g.click(Bird.MageTipCard().how) end
	elseif d.view == "realm" then
		Bird.TryRealmAsk(true)
	end
	g.wait(3)
end

return {
	id = "inflight",
	title = "The offer in the air, the Helper cards, the Mage tip, the realm question",
	side = "rider",
	spot = "Undercity",
	files = { "UI/InFlight.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 45 },
	data = data,
	open = open,
	frame = function(g)
		local Bird, view = g.W.Mod("UI.Bird"), g.data.view
		if view == "flight" then return g.W.Mod("UI.InFlight").Card()
		elseif view == "copy" then return g.UI.HelperCopyBox()
		elseif view == "nudge" then return Bird.HelperCard()
		elseif view == "helper" then return Bird.GetHelperCard()
		elseif view == "mage" then return Bird.MageTipCard() end
		return Bird.RealmAskCard()
	end,
	states = {
		{ id = "air", title = "in the air, an open driver where it lands", data = { view = "flight" }, shows = { "Book", "Don't show" }, words = { folded = 20 } },
		{ id = "air_long", title = "a long place, a slow driver, a dear fare",
			data = { view = "flight", name = "Wolfgangbert Runner", dest = "Light's Hope Chapel", avg = 150, left = 900, price = 1234567 }, shows = { "Book" },
			words = { folded = 20 } },
		{ id = "nudge", title = "after login, no Helper", data = { view = "nudge" }, shows = { "Get it", "Not now", "Don't show again" } },
		{ id = "stale", title = "the Helper stands still", data = { view = "nudge", status = "stale" }, shows = { "How to fix", "Not now" } },
		{ id = "fix", title = "How to fix was clicked", data = { view = "nudge", status = "stale", fix = true }, shows = { "Not now" } },
		{ id = "helper", title = "after some summons or rides, no Helper", data = { view = "helper" }, shows = { "Get it", "Not now", "Don't show again" } },
		{ id = "copy", title = "the web address to copy", data = { view = "copy" }, shows = { "Get Wuber Helper" } },
		{ id = "mage", title = "a Mage who could deliver", data = { view = "mage" }, shows = { "Set it up", "How it works" } },
		{ id = "mage_how", title = "How it works was clicked", data = { view = "mage", how = true }, shows = { "Set it up" } },
		{ id = "realm", title = "which server type", data = { view = "realm" }, shows = { "Not now", "PvP" } },
		{ id = "realm_guess", title = "others here say PvP", data = { view = "realm", claims = { A = "EU-PvP", B = "EU-PvP" } }, shows = { "Not now" } },
	},
}
