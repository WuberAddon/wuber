-- What Wuber puts over heads (FX/Nameplates.lua, FX/Emblem.lua): the game's friendly nameplates stand in the world, and so does your
-- own character in the middle of the screen. Never the window: it is shut in all of these. (No "shows": the layout check leaves out words
-- that stand in the game world. The name over a head is measured in tests/v3_overhead/colours_test.lua.)
local function who(g, i) return "nameplate" .. i end
local function heard(g, name, more)
	local key = g.W.Key(name)
	local d = { name = name, short = name, key = key, dest = "Undercity", price = 12500, state = "open", team = 3, crew = 3, queue = 0,
		at = g.W.Now(), seen = g.W.Now(), heard = g.W.Now(), ver = g.W.GLOW.VER }
	for k, v in pairs(more or {}) do d[k] = v end
	if d.glow then d.glowTier = g.W.GlowTier(d.glow) end
	g.W.drivers[key] = d
	return key
end
-- these players stand here, side by side; their plates come with the button in Settings, and its message goes before the picture
local function walk(g, names)
	for i, name in ipairs(names) do
		g.w:addBot(name)
		g.c:showPlate(name, { index = i })
	end
	g.W.Plates.TurnOnFriendlyPlates()
	g.W.Fire("DRIVERS")
	g.wait(12)
end
local function pioneers(g)
	local kinds = { [g.W.Key("Ria Pine")] = "rider", [g.W.Key("Dee Wheel")] = "driver" }
	g.W.PIONEERS = { riders = { ["EU-PvE"] = { "Ria Pine" } }, drivers = { ["EU-PvE"] = { "Dee Wheel" } } }
	g.W.PioneerKind = function(name) return kinds[g.W.Key(name)] end -- (the made-up player's realm has no list)
end

return {
	id = "plates",
	title = "Over heads",
	side = "rider",
	files = { "FX/Nameplates.lua", "FX/Emblem.lua" },
	parent = function(g) return g.env.UIParent end,
	views = { "folded" },
	open = function(g)
		g.UI.Toggle(false)
		g.wait(1)
	end,
	frame = function(g)
		local P = g.W.Plates
		if g.state == "own" or g.state == "own_supernova" then return P.GlowSelf() end
		if g.state == "glow" then return P.GlowHolder(who(g, 1)) end
		if g.state == "portal" then return (P.CastPortal()) end
		if g.state == "beam" then return (P.Beam()) end
		if g.state == "emblems" then return g.W.Emblem.SelfHolder() end
		return P.TopRankHolder(who(g, 1))
	end,
	states = {
		{ id = "marks", title = "a top driver's name, a driver's badge, the founder", after = function(g)
			g.W.OnFounderRuleset = function() return true end
			heard(g, "Mia Runner", { rank = 99999, badge = "star" })
			heard(g, "Bob Stone", { badge = "bolt" })
			walk(g, { "Mia Runner", "Bob Stone", "Anita Lift" })
		end },
		{ id = "shades", title = "BALLER shades, over a name and by themselves", after = function(g)
			heard(g, "Mia Runner", { rank = 99999, badge = "star" })
			g.W.BallerMark("Mia Runner", "2", g.W.WallNow() + 5000)
			g.W.BallerMark("Bob Stone", "2", g.W.WallNow() + 5000)
			walk(g, { "Mia Runner", "Bob Stone" })
		end },
		{ id = "glow", title = "GLOW UP: LIT, GLOWING, BLAZING, SUPERNOVA", after = function(g)
			for i, bars in ipairs({ "1", "3", "6", "X" }) do heard(g, "Glow" .. ("abcd"):sub(i, i), { glow = bars }) end
			g.W.Plates.GLOW.dirty = true
			walk(g, { "Glowa", "Glowb", "Glowc", "Glowd" })
		end },
		{ id = "own", title = "your own head, BLAZING", after = function(g)
			g.W.Drive.GlowTierNow = function() return 3, 6 end -- (made up: open as a driver, on the road)
			g.W.Drive.Selling = function() return true end
			g.W.Fire("DRIVE_GLOW", 3, 3, "state")
			g.wait(2)
		end },
		{ id = "own_supernova", title = "your own head, SUPERNOVA", after = function(g)
			g.W.Drive.GlowTierNow = function() return 4, 10 end
			g.W.Drive.Selling = function() return true end
			g.W.Fire("DRIVE_GLOW", 4, 4, "state")
			g.wait(2)
		end },
		{ id = "portal", title = "the Warlock who casts for you", after = function(g)
			walk(g, { "Mia Runner" })
			g.W.Plates.CastPortalOn(g.W.Key("Mia Runner"), false)
			g.wait(1)
		end },
		{ id = "beam", title = "a rider is beamed up", after = function(g)
			-- (it lasts 1.8 s and the gallery waits for a screen that stands still: this one is held in its middle)
			walk(g, { "Bob Stone" })
			local P = g.W.Plates
			local key = g.W.Key("Bob Stone")
			P.BeamOn(key, nil, false)
			g.wait(0.7)
			local now = g.env.GetTime
			local run = select(4, P.Beam())
			local age = now() - run.start
			g.W.Every(0.02, function() run.start = now() - age end)
		end },
		{ id = "emblems", title = "the Pioneers' emblems, and one over your own head", after = function(g)
			pioneers(g)
			walk(g, { "Ria Pine", "Dee Wheel" })
			g.W.Emblem.Preview(true, "driver")
			g.wait(1)
		end },
	},
}
