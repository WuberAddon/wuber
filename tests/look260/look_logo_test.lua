-- (2.6.0, N2) The proper logo in three places: Ride done (62 px) and the Confirm radar (74 px) draw the logo's crest
-- (Media/crest.tga, a circle cut from the brand logo by tools/art/crest.py), the Driver Build welcome (132 px) draws the
-- whole logo (Media/badge.tga, its wordmark reads at that size). No screen draws the small portal mark at 62 px or more.
-- Sizes are unchanged, so no layout moves.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep: ui/ loads by name).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ROOT = T.dir .. "/.."

-- the Media file name a texture draws ("crest", "portal" ...), or nil
local function mediaName(tex)
	local s = T.S[tex] -- the path set (GetTexture answers a file id, as the game does)
	local p = s and s.texture
	if type(p) ~= "string" then return nil end
	return p:match("[Ww]uber[\\/]Media[\\/]([%w_]+)$")
end

-- every texture region under root: { name, w, h, tex }
local function artUnder(root)
	local out, seen = {}, {}
	local function walk(f)
		if type(f) ~= "table" or seen[f] then return end
		seen[f] = true
		if type(f.GetRegions) == "function" then
			for _, rg in ipairs({ f:GetRegions() }) do
				if type(rg) == "table" and T.S[rg] then
					local n = mediaName(rg)
					if n then out[#out + 1] = { name = n, w = rg:GetWidth(), h = rg:GetHeight(), tex = rg } end
				end
			end
		end
		if type(f.GetChildren) == "function" then
			for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end
		end
	end
	walk(root)
	return out
end

local function count(list, name, size)
	local n = 0
	for _, a in ipairs(list) do
		if a.name == name and a.w == size and a.h == size then n = n + 1 end
	end
	return n
end

local function noBigPortal(list, where)
	for _, a in ipairs(list) do
		ok(not (a.name == "portal" and (a.w >= 62 or a.h >= 62)), where .. ": no portal mark drawn at " .. a.w .. " x " .. a.h)
	end
end

test("ui.look logo: the crest file is a 128 x 128 32-bit TGA with a round alpha", function()
	local t = T.readFile(ROOT .. "/Wuber/Media/crest.tga")
	ok(t, "Wuber/Media/crest.tga is in the addon")
	if not t then return end
	local w, h = t:byte(13) + t:byte(14) * 256, t:byte(15) + t:byte(16) * 256
	eq(w, 128, "width") eq(h, 128, "height")
	eq(t:byte(17), 32, "32 bits a pixel")
	eq(#t, 128 * 128 * 4 + 18, "uncompressed: w*h*4+18 bytes")
	local function alpha(x, y) -- y from the bottom (rows run bottom-up)
		return t:byte(18 + (y * w + x) * 4 + 4)
	end
	eq(alpha(0, 0), 0, "a corner is clear") eq(alpha(127, 127), 0, "the opposite corner is clear")
	eq(alpha(64, 64), 255, "the centre is opaque")
end)

test("ui.look logo: Ride done has the live portal of 3.0, not the old small picture of one", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.ride = { id = "lookdone", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "done",
		at = r.env.GetTime(), payee = "Mia Runner", payto = "Mia", service = "Mia's Rides", paid = 6000 }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.UI.Show("done")
	w:advance(3)
	local s = r.W.UI.state.screens.done
	ok(s and s.hero, "setup: the done screen and its portal")
	eq(s.hero.portal and s.hero.portal.kind, "portal", "the portal of the effects")
	local list = artUnder(s.frame)
	noBigPortal(list, "done")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.look logo: Finding your driver draws the living portal, not the small portal mark", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Booty Bay" })
	w:advance(15)
	local W = r.W
	W.UI.Toggle(true) w:advance(3)
	W.ride = { id = "lookfind", driver = "Mia Runner", driverKey = "mia runner", dest = "Ratchet", price = 5000,
		state = "requesting", at = r.env.GetTime(), service = "Mia's Rides" }
	W.UI.Show("finding") w:advance(1)
	W.UI.RefreshNow() w:advance(0.5)
	local s = W.UI.state.screens.finding
	-- (3.0.0: the radar with the crest in its middle is gone, the portal looks for the driver: a light runs round its ring)
	ok(s and s.portal and T.H.visible(s.portal), "the portal shows")
	noBigPortal(artUnder(s.frame), "Finding")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.look logo: the Drive tab's first page draws the living portal whole at 88 px, not the small portal mark", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	a.crewRule = true
	w:advance(15)
	a.W.UI.Toggle(true)
	w:advance(1)
	a.W.UI.SelectTab("Drive")
	w:advance(3)
	local v = a.W.Mod("UI.Driver.Wizard").view -- (3.0.0: the crew setup, whose portal opens as the helpers come)
	ok(v and v.main:IsVisible(), "setup: the page is up")
	local art = v.hero.portal
	ok(art and T.H.visible(art), "its picture is the living portal")
	eq(art:GetWidth(), 88, "at 88 wide") eq(art:GetHeight(), 88, "and 88 high")
	noBigPortal(artUnder(v.frame), "first page")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)
