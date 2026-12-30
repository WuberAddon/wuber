-- Design round 4, group A: the Ride screen's portal turns in place, anticlockwise; Reduce motion and Effects off stop it; a founder's
-- summon is the same picture in gold. (3.0.0: W.FX.Portal draws it, tests/v3_foundation/portal_test.lua; here it is asked on the page.)
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local TWO_PI = 2 * math.pi
local STILL = "portal_still" -- (what the page draws until the game was restarted: the new pictures are not there yet)

local function stateOf(opts)
	opts = opts or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	if opts.setup then opts.setup(r) end
	w:advance(15)
	r.W.ride = { id = "d4a", driver = opts.driver or "Mia Runner", driverKey = (opts.driver or "mia runner"):lower(), dest = "Undercity",
		price = 5000, state = "portal", at = r.env.GetTime(), payee = "Mia Runner", payto = "Mia", service = "Mia's Rides" }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.UI.Show("found")
	w:advance(3)
	return w, r, r.W.UI.state.screens.found
end

local function turned(tex) return (tex:GetRotation() or 0) % TWO_PI end


test("d4 a: the Ride screen's portal is Wuber's own portal, no flipbook", function()
	local w, r, s = stateOf()
	ok(T.H.visible(s.portal) and s.portal.swirl and s.portal.swirl:IsShown(), "it shows")
	eq(s.portal:GetWidth(), s.portal:GetHeight(), "as wide as it is high")
	local still = s.portal.swirl:GetTextureFilePath()
	local u = { s.portal.swirl:GetTexCoord() }
	w:advance(1)
	eq(s.portal.swirl:GetTextureFilePath(), still, "one picture")
	eq(table.concat({ s.portal.swirl:GetTexCoord() }, " "), table.concat(u, " "), "and no pages of a flipbook")
	T.clean(w)
end)

test("d4 a: the portal turns anticlockwise and never jumps back", function()
	local w, r, s = stateOf()
	local art = s.portal.swirl
	-- the game draws a positive SetRotation anticlockwise: the angle only grows
	local all = 0
	for i = 1, 80 do
		local before = turned(art)
		w:advance(0.25)
		local d = (turned(art) - before) % TWO_PI
		ok(d > 0 and d < 1, "step " .. i .. ": turns forward a little, got " .. d)
		all = all + d
	end
	ok(all > TWO_PI, "control: it went over the full turn")
	T.clean(w)
end)

test("d4 a: Reduce motion stops the turn and it turns again when the switch goes off", function()
	local w, r, s = stateOf()
	local art = s.portal.swirl
	local a = art:GetRotation()
	w:advance(1)
	ok(math.abs(art:GetRotation() - a) > 0.01, "control: it turns")
	r.W.db.reduceMotion = true
	w:advance(1.5)
	a = art:GetRotation()
	w:advance(3)
	eq(art:GetRotation(), a, "it stands still with Reduce motion on")
	ok(T.H.visible(s.portal), "and is still there")
	r.W.db.reduceMotion = false
	w:advance(2)
	a = art:GetRotation()
	w:advance(1)
	ok(math.abs(art:GetRotation() - a) > 0.01, "turning again when the switch is off")
	T.clean(w)
end)

test("d4 a: effects off stops the turn the same way", function()
	local w, r, s = stateOf()
	local art = s.portal.swirl
	r.W.db.fx = "off"
	w:advance(1.5)
	local a = art:GetRotation()
	w:advance(2)
	eq(art:GetRotation(), a, "it stands still with effects off")
	ok(T.H.visible(s.portal), "and is still there")
	T.clean(w)
end)

test("d4 a: a founder's summon is the same portal in gold", function()
	local w, r, s = stateOf()
	eq(s.portal.role, "accent", "a ride: the theme's colour")
	local file = s.portal.swirl:GetTextureFilePath()
	local v = { s.portal.swirl:GetVertexColor() }
	T.clean(w)
	local w2, r2, s2 = stateOf({ setup = function(rr) rr.W.FounderSummon = function() return true end end })
	eq(s2.portal.swirl:GetTextureFilePath(), file, "founder: the same picture")
	eq(s2.portal.role, "founder", "founder: in gold")
	local c = { s2.portal.swirl:GetVertexColor() }
	ok(c[1] > c[3] and math.abs(c[1] - v[1]) + math.abs(c[2] - v[2]) + math.abs(c[3] - v[3]) > 0.2, "founder: really drawn so")
	T.clean(w2)
end)

local function slurp(path)
	local h = io.open(path, "rb")
	if not h then return nil end
	local s = h:read("*a")
	h:close()
	return s
end

test("d4 a: portal_still.tga is 512 x 512, 32-bit, and its corners are clear", function()
	local d = slurp(T.dir .. "/../Wuber/Media/" .. STILL .. ".tga")
	ok(d, "the file exists")
	if not d then return end
	local function u16(i) return d:byte(i) + d:byte(i + 1) * 256 end
	local kind = d:byte(3)
	ok(kind == 2 or kind == 10, "true colour (uncompressed or RLE)")
	local w, h, bpp = u16(13), u16(15), d:byte(17)
	eq(w, 512, "512 wide")
	eq(h, 512, "512 high")
	eq(bpp, 32, "32 bits")
	local px
	if kind == 2 then
		eq(#d, 18 + 512 * 512 * 4, "the file size")
		px = d:sub(19)
	else
		local out, len, pos, n = {}, 0, 19 + d:byte(1), #d
		while len < 512 * 512 * 4 and pos <= n do
			local b = d:byte(pos)
			pos = pos + 1
			local run = b >= 128
			local cnt = (run and (b - 128) or b) + 1
			if run then
				local p = d:sub(pos, pos + 3)
				pos = pos + 4
				for _ = 1, cnt do out[#out + 1] = p end
			else
				local bytes = cnt * 4
				out[#out + 1] = d:sub(pos, pos + bytes - 1)
				pos = pos + bytes
			end
			len = len + cnt * 4
		end
		px = table.concat(out)
		eq(#px, 512 * 512 * 4, "decoded pixel size")
	end
	local function alpha(x, y) return px:byte((y * 512 + x) * 4 + 4) end
	for _, p in ipairs({ { 0, 0 }, { 511, 0 }, { 0, 511 }, { 511, 511 } }) do
		eq(alpha(p[1], p[2]), 0, "corner " .. p[1] .. "," .. p[2] .. " is fully transparent")
	end
	ok(alpha(256, 256) > 200, "the middle is opaque")
end)
