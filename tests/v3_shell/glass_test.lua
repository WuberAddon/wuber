-- tests/v3_shell/glass_test.lua: the window as glass (UI/Phone.lua, Glass; version 3): the four looks and the 18 themes, any size,
-- scale and screen on whole pixels, the status line and the island, what may move, and the 2.9 handset until the new pictures are there.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local LOOKS = { "mix", "phone", "glass", "slab" }

local function open(opts, before)
	local w = T.newWorld()
	opts = opts or {}
	local saved = { coach = true }
	for k, v in pairs(opts.db or {}) do saved[k] = v end
	opts.saved = { Wuber = saved }
	opts.screenW, opts.screenH = opts.screenW or 1920, opts.screenH or 1080
	local c = T.rider(w, T.TESTCHAR, opts)
	if before then before(c) end
	c.W.UI.Toggle(true)
	w:advance(4)
	return w, c, c.W.UI.state
end
local function look(w, c, id)
	c.W.Theme.SetLook(id)
	w:advance(1)
end
local function ride(w, c, state, more)
	local r = { id = "r1", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = state, at = c.env.GetTime() }
	for k, v in pairs(more or {}) do r[k] = v end
	c.W.ride = state and r or nil
	c.W.UI.Refresh(true)
	w:advance(1)
end
local function near(a, b, tol, what) ok(math.abs(a - b) <= tol, what .. ": " .. tostring(a) .. " is " .. tostring(b)) end

-- every picture of the glass that shows, with its place: { t, l, b, r, t }
local function pieces(c)
	local g, out = c.W.UI.state.phone.glass, {}
	local function add(list, name)
		for _, t in ipairs(list) do
			if t:IsShown() then
				local q = H.rect(t)
				out[#out + 1] = { name = name, l = q.l, b = q.b, r = q.l + q.w, t = q.b + q.h }
			end
		end
	end
	for _, name in ipairs({ "base", "grain", "sheen", "halo", "shade" }) do add(g[name], name) end
	add(g.foot.fill, "foot")
	add(g.frame.all, "frame")
	add(g.light.all, "light")
	add(g.outline.all, "outline")
	return out
end
-- how far from a whole pixel of the screen the worst edge is
local function worstEdge(c)
	local px = c.W.Theme.PixelScale(c.env.UIParent) / c.env.UIParent:GetEffectiveScale()
	local worst, who = 0, "nothing"
	for _, p in ipairs(pieces(c)) do
		for _, side in ipairs({ "l", "b", "r", "t" }) do
			-- (H.rect answers in units of the screen, UIParent's)
			local v = p[side] * c.env.UIParent:GetEffectiveScale() * px
			local d = math.abs(v - math.floor(v + 0.5))
			if d > worst then worst, who = d, p.name .. "." .. side .. " at " .. v end
		end
	end
	return worst, who
end

test("v3 shell glass: every look has its own frame, corner, line and status line, and the page's place never moves", function()
	local w, c, ui = open()
	local g = ui.phone.glass
	ok(g, "the window is glass")
	local want = {
		mix = { frame = 5, corner = 34, clock = true, island = true }, phone = { frame = 9, corner = 36, clock = true, island = true },
		glass = { frame = 0, corner = 26, clock = true, island = false }, slab = { frame = 0, corner = 18, clock = false, island = false },
	}
	local px = 1 / c.W.Theme.PixelScale(ui.win)
	local page, phone = H.rect(ui.win), H.rect(ui.phone)
	for _, id in ipairs(LOOKS) do
		look(w, c, id)
		local x = want[id]
		near(g.fr, x.frame, px, id .. ": the frame's width")
		near(g.R, x.corner, px, id .. ": the glass's corner")
		eq(g.frame.all[1].hid, x.frame == 0, id .. ": a frame only where the look has one")
		eq(ui.phone.clock:IsVisible(), x.clock, id .. ": the clock")
		eq(ui.phone.signal:IsVisible(), x.clock, id .. ": the signal bars")
		eq(ui.phone.battery:IsVisible(), x.clock, id .. ": the battery")
		eq(ui.phone.island:IsVisible(), x.island, id .. ": the island at rest")
		local box, hull = H.rect(g.box), H.rect(g.hull)
		near(hull.l, box.l - x.frame * box.w / g.w, 0.8, id .. ": the frame lies round the glass")
		near(box.l, page.l, 0.01, id .. ": the glass begins where the page does")
		near(box.b + box.h - (page.b + page.h), g.top * box.w / g.w, 0.01, id .. ": the status line stands above the page")
		ok(id == "slab" and g.top < 15 and g.top > 5 or id ~= "slab" and g.top > 27, id .. ": how high it is: " .. g.top)
		for k, v in pairs(H.rect(ui.win)) do if type(v) == "number" then near(v, page[k], 0.001, id .. ": the page stays, " .. k) end end
		for k, v in pairs(H.rect(ui.phone)) do if type(v) == "number" then near(v, phone[k], 0.001, id .. ": the place of the handset stays, " .. k) end end
	end
	T.clean(w)
end)

test("v3 shell glass: every edge is on a whole pixel, at any size, narrow, wide and tall, on any screen", function()
	for _, screen in ipairs({ { 1920, 1080 }, { 2560, 1440 }, { 3840, 2160 }, { 1366, 768 } }) do
		local w, c, ui = open({ physW = screen[1], physH = screen[2] })
		local W, UI = c.W, c.W.UI
		for i, scale in ipairs({ 0.62, 0.8, 0.93, 1.1 }) do
			W.db.scale = scale
			UI.ApplyScale()
			look(w, c, LOOKS[i])
			for _, h in ipairs({ 600, 711, 820 }) do
				W.Mod("UI.Kit").SetWinH(h)
				w:advance(0.2)
				local d, who = worstEdge(c)
				ok(d < 0.03, ("%dx%d, scale %.2f, %s, %d high: %s"):format(screen[1], screen[2], scale, LOOKS[i], h, who))
			end
			W.Mod("UI.Kit").SetWinH(600)
		end
		c.wide = true
		UI.SelectTab("Trips")
		w:advance(2)
		if ui.win:GetWidth() > 700 then
			local d, who = worstEdge(c)
			ok(d < 0.03, "wide: " .. who)
			near(ui.phone.glass.w, ui.win:GetWidth(), 1, "the glass is as wide as the window")
		end
		T.clean(w)
	end
end)

test("v3 shell glass: the pieces of the glass cover its box once, without a gap", function()
	local w, c, ui = open()
	local g = ui.phone.glass
	for _, id in ipairs(LOOKS) do
		look(w, c, id)
		local area, l, b, r, t = 0, 1e9, 1e9, -1e9, -1e9
		for _, p in ipairs(g.base) do
			if p:IsShown() then
				local q = H.rect(p)
				area = area + q.w * q.h
				l, b, r, t = math.min(l, q.l), math.min(b, q.b), math.max(r, q.l + q.w), math.max(t, q.b + q.h)
			end
		end
		near(area, (r - l) * (t - b), 0.5, id .. ": seven pieces, one box")
		local box = H.rect(g.box)
		ok(l <= box.l + 0.01 and r >= box.l + box.w - 0.01 and b <= box.b + 0.01 and t >= box.b + box.h - 0.01, id .. ": the whole glass")
	end
	T.clean(w)
end)

test("v3 shell glass: no picture is cut by more than two masks", function()
	local cuts, class = {}, H.classes.Texture
	local add, drop = class.AddMaskTexture, class.RemoveMaskTexture
	class.AddMaskTexture = function(t, m) cuts[t] = (cuts[t] or 0) + 1 return add(t, m) end
	class.RemoveMaskTexture = function(t, m) cuts[t] = (cuts[t] or 0) - 1 return drop(t, m) end
	local good, err = pcall(function()
		local w, c = open()
		for _, id in ipairs(LOOKS) do look(w, c, id) end
		c.W.Theme.ApplyTheme("fel_fire", true)
		w:advance(1)
		local n, most = 0, 0
		for _, k in pairs(cuts) do n, most = n + 1, math.max(most, k) end
		ok(n > 20, "control: masks are counted (" .. n .. ")")
		ok(most <= 2, "the game draws at most three; two are the rule: " .. most)
		T.clean(w)
	end)
	class.AddMaskTexture, class.RemoveMaskTexture = add, drop
	if not good then error(err, 0) end
end)

test("v3 shell glass: every theme colours the glass, its line, the tab strip and the signs of the status line", function()
	local w, c, ui = open()
	local Theme, g = c.W.Theme, ui.phone.glass
	local ids = dofile(T.dir .. "/gallery/wear.lua").themes(c.W)
	eq(#ids, 18, "control: every theme")
	for _, id in ipairs(ids) do
		c.W.db.theme = id
		Theme.ApplyTheme(id, true)
		w:advance(0.1)
		local top, low = Theme.Look("win.top"), Theme.Look("win.low")
		local up, down = S[g.base[5]].gradient, S[g.base[7]].gradient -- the strip at the top and the one at the foot
		near(up[3].r, top[1], 0.06, id .. ": the glass's upper colour") near(down[2].b, low[3], 0.06, id .. ": its lower colour")
		local a = Theme.C.accent
		local foot = S[g.light.low].gradient
		near(foot[2].g, a[2], 0.35, id .. ": the line of light ends in the accent")
		local ink = { Theme.RGB("white") }
		local function same(t, what)
			local r, gr, b = t:GetVertexColor()
			near(r, ink[1], 0.01, id .. ": " .. what) near(gr, ink[2], 0.01, id .. ": " .. what) near(b, ink[3], 0.01, id .. ": " .. what)
		end
		same(ui.phone.charge, "the battery's charge") same(ui.phone.battery, "the battery") same(ui.phone.signal.dim, "the signal bars")
		local fill = Theme.Look("tabbar.fill")
		local r = g.foot.fill[1]:GetVertexColor()
		near(r, fill[1], 0.01, id .. ": the tab strip")
	end
	T.clean(w)
end)

test("v3 shell glass: until the new pictures are there the 2.9 handset is drawn, and it asks for no new file", function()
	-- (a /reload straight after the update: the game knows the files of the newest release packed for the tests, and no other)
	local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
	local w = T.newWorld()
	local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, screenW = 1920, screenH = 1080,
		saved = { Wuber = { coach = true } }, knownFiles = { Wuber = Old.get(Old.versions[#Old.versions]).known } })
	c.W.Char().frontDoor = true
	w:advance(10)
	-- (at login W.MissingParts asks for the number of one new picture, on a texture that is never shown: so it knows a restart is due)
	ok(c.unseen and c.unseen["media/eats_sign"], "control: the restart question was asked")
	c.unseen["media/eats_sign"] = nil
	c.W.UI.Toggle(true)
	w:advance(4)
	local ui = c.W.UI.state
	eq(c.W.Theme.HasArt(), false, "no new pictures")
	eq(ui.phone.glass, nil, "no glass")
	ok(ui.win.slices and ui.phone.ring and ui.win.bg, "the handset of 2.9")
	c.W.UI.SelectTab("Trips")
	w:advance(1)
	ride(w, c, "portal", { ritual = { phase = "h", tapped = 1, need = 2 } })
	c.W.UI.OpenSettings()
	w:advance(1)
	c.W.UI.CloseSettings()
	eq(c.W.UI.Halo(10, 10, 1), false, "no light to move, and no error")
	local asked = {}
	for path in pairs(c.unseen or {}) do asked[#asked + 1] = path end
	eq(#asked, 0, "new files asked for: " .. table.concat(asked, ", "))
	T.clean(w)
end)

test("v3 shell glass: opened in a fight it is whole, and nothing is blocked", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080, saved = { Wuber = { coach = true } } })
	w:advance(20)
	w:enterCombat(c)
	c.W.UI.Toggle(true)
	w:advance(3)
	local ui = c.W.UI.state
	if ui.win and ui.win:IsVisible() then
		local g = ui.phone.glass
		ok(g and g.base[5]:IsVisible(), "the glass is drawn")
		eq(g.walks, nil, "and nothing walks round it in a fight")
		c.W.Theme.SetLook("slab")
		w:advance(1)
		eq(ui.phone.clock:IsVisible(), false, "another look is taken in a fight too")
	end
	w:leaveCombat(c)
	w:advance(2)
	T.clean(w)
end)

test("v3 shell glass: the shine walks only with effects on Full, out of a fight and in sight", function()
	local w, c, ui = open({ db = { fx = "full" } })
	local W, g = c.W, ui.phone.glass
	local function moving(what, want)
		eq(g.edge:GetScript("OnUpdate") ~= nil, want, what)
		if not want then
			w:advance(0.1)
			ok(not g.bloom[5]:IsShown() and not g.bloom[1]:IsShown() and not g.light.run[1]:IsShown() and not g.light.bend[1].glint:IsShown(), what .. ": no light is left behind")
		end
	end
	moving("open, on Full", true)
	w:enterCombat(c)
	w:advance(0.5)
	moving("in a fight", false)
	w:leaveCombat(c)
	w:advance(1)
	moving("after the fight", true)
	for _, fx in ipairs({ "off", "light" }) do
		W.db.fx = fx
		W.Fire("SETTINGS", "fx")
		moving("effects " .. fx, false)
	end
	W.db.fx = "full"
	W.Fire("SETTINGS", "fx")
	moving("on Full again", true)
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	moving("Reduce motion", false)
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")
	moving("without it", true)
	W.db.particleIntensity = "off"
	W.Fire("SETTINGS", "particleIntensity")
	moving("a living theme's Intensity on Off", false)
	W.db.particleIntensity = nil
	W.Fire("SETTINGS", "particleIntensity")
	W.UI.Toggle(false)
	w:advance(1)
	eq(g.edge:GetScript("OnUpdate"), nil, "nothing runs while the window is shut")
	T.clean(w)
end)

test("v3 shell glass: once round is nine seconds, on the line only, and it makes nothing", function()
	local w, c, ui = open({ db = { fx = "full" } })
	local g = ui.phone.glass
	local step = g.edge:GetScript("OnUpdate")
	local n = #c.widgets
	local seen = {}
	g.shineK, g.shineA = 0, 1
	for _ = 1, 90 do
		step(g.edge, 0.1)
		local on = {}
		for i = 1, 4 do
			if g.light.run[i]:IsShown() then on[#on + 1] = i seen["run" .. i] = true end
			if g.light.bend[i].glint:IsShown() then on[#on + 1] = i seen["bend" .. i] = true end
		end
		ok(#on >= 1, "the light is on the line")
		-- its glow lies beside the window, never behind the glass
		local hull = H.rect(g.hull)
		for i = 5, 8 do
			local q = H.rect(g.bloom[i])
			ok(q.l + q.w <= hull.l + 0.01 or q.l >= hull.l + hull.w - 0.01 or q.b + q.h <= hull.b + 0.01 or q.b >= hull.b + hull.h - 0.01, "glow " .. i .. " is outside")
		end
	end
	near((g.shineK + 0.5) % 1, 0.5, 0.01, "back where it began")
	for i = 1, 4 do ok(seen["run" .. i] and seen["bend" .. i], "side and corner " .. i .. " were lit") end
	eq(#c.widgets, n, "no picture was made")
	T.clean(w)
end)

test("v3 shell glass: at Wuber's own place the window lands on whole pixels; the player's own place and a fight move only the picture", function()
	local w, c, ui = open({ physW = 2560, physH = 1440 })
	local win, UIParent = ui.win, c.env.UIParent
	local Glass = c.W.Mod("UI.Phone").Glass
	local function off()
		local px = c.W.Theme.PixelScale(win)
		local l, t = win:GetLeft() * px, win:GetTop() * px
		return math.max(math.abs(l - math.floor(l + 0.5)), math.abs(t - math.floor(t + 0.5)))
	end
	win:ClearAllPoints()
	win:SetPoint("CENTER", UIParent, "CENTER", 33.217, -11.131)
	ok(off() > 0.05, "control: between two pixels")
	Glass.Settle()
	ok(off() < 0.03, "on whole pixels: " .. off())
	local p, _, rp, x, y = win:GetPoint(1)
	eq(p, "CENTER", "its anchor stays") eq(rp, "CENTER", "of the same kind")
	near(x, 33.217, 1, "less than a pixel") near(y, -11.131, 1, "up and down too")
	near(c.W.UI.state.phone.glass.box:GetLeft(), win:GetLeft(), 1e-6, "the picture lies on the window")
	win:SetPoint("CENTER", UIParent, "CENTER", 33.217, -11.131)
	w:enterCombat(c)
	Glass.Settle()
	near(select(4, win:GetPoint(1)), 33.217, 1e-6, "not in a fight")
	ok(worstEdge(c) < 0.03, "but every edge of the picture is on a whole pixel")
	w:leaveCombat(c)
	-- a place the player chose
	c.W.db.pos = { "BOTTOMLEFT", "BOTTOMLEFT", 41, 97 }
	c.W.UI.PlaceWindow()
	local q, _, _, px_, py_ = win:GetPoint(1)
	eq(q .. "/" .. px_ .. "/" .. py_, "BOTTOMLEFT/41/97", "never moved")
	ok(off() > 0.05, "control: that is between two pixels: " .. off())
	local d, who = worstEdge(c)
	ok(d < 0.03, "the picture is on whole pixels: " .. who)
	T.clean(w)
end)

test("v3 shell island: at rest, during a ride and without one, in each look", function()
	local w, c, ui = open()
	local isl = ui.phone.island
	c.W.UI.SelectTab("Trips")
	w:advance(1)
	for _, id in ipairs(LOOKS) do
		look(w, c, id)
		local when = c.W.Theme.Look("island")
		ride(w, c, nil)
		eq(isl:IsVisible(), when == "always", id .. ": at rest")
		ride(w, c, "portal", { ritual = { phase = "h", tapped = 1, need = 2 } })
		eq(isl:IsVisible(), when ~= "off", id .. ": during a ride")
		if when ~= "off" then
			eq(isl.state:GetText(), "Portal opening", id .. ": what it says")
			eq(isl.step:GetText(), "1 of 2", id .. ": the short word")
			ok(isl.words:IsVisible() and isl.words:GetAlpha() > 0.99, id .. ": the words are there")
			local r, s, t = H.rect(isl), H.rect(isl.state), H.rect(isl.step)
			local p, bar = H.rect(isl.live), H.rect(ui.phone.status)
			ok(p.l >= r.l - 0.5 and p.l + p.w <= s.l + 0.5, id .. ": the portal stands left of the words")
			ok(s.l + isl.state:GetStringWidth() * r.w / isl:GetWidth() < t.l + 0.5, id .. ": the words end before the short one")
			ok(r.b >= bar.b - 0.01, id .. ": it stays inside the status line")
			local clock, signal = H.rect(ui.phone.clock), H.rect(ui.phone.signal)
			ok(clock.l + clock.w < r.l and signal.l > r.l + r.w, id .. ": clear of the clock and the signal bars")
			eq(c:topAt(isl), isl, id .. ": a click reaches it")
		end
		ride(w, c, nil)
		eq(isl.words:IsShown(), false, id .. ": the words go with the ride")
	end
	T.clean(w)
end)

test("v3 shell island: its colours are the island's own in every theme", function()
	local w, c, ui = open()
	local Theme, isl = c.W.Theme, ui.phone.island
	ride(w, c, "summoning")
	for _, id in ipairs({ "classic", "daylight", "parchment", "contrast", "fel_fire" }) do
		Theme.ApplyTheme(id, true)
		w:advance(0.1)
		local want = { Theme.RGB(Theme.Look("island.text")) }
		local r, g, b = isl.state:GetTextColor()
		near(r, want[1], 0.01, id .. ": words") near(g, want[2], 0.01, id .. ": words") near(b, want[3], 0.01, id .. ": words")
		local tag = { Theme.RGB(Theme.Look("island.tag")) }
		r, g, b = isl.step:GetTextColor()
		near(r, tag[1], 0.01, id .. ": the short word") near(g, tag[2], 0.01, id .. ": the short word") near(b, tag[3], 0.01, id .. ": the short word")
	end
	T.clean(w)
end)

test("v3 shell glass: a page moves the portal's light, by its own numbers, and it goes back", function()
	local w, c, ui = open()
	local g, UI = ui.phone.glass, c.W.UI
	local n = #c.widgets
	local x0, y0 = g.halo.x0, g.halo.y0
	local function strong() return select(4, g.halo[6]:GetVertexColor()) / c.W.Theme.Look("win.halo")[4] end
	near(strong(), 0.5, 0.02, "half as strong on a page without a portal: words may lie anywhere on it")
	eq(UI.Halo(180, 134), true, "taken")
	near(strong(), 1, 0.02, "whole where a portal stands")
	eq(UI.Halo(200, 300, 0.3), true, "taken")
	near(g.halo.x0 - x0, 20, 0.01, "to the right") near(g.halo.y0 - y0, 166, 0.01, "and down")
	near(strong(), 0.3, 0.02, "as strong as asked")
	eq(#c.widgets, n, "no picture was made")
	c.W.Theme.ApplyTheme("ember", true)
	w:advance(0.1)
	near(strong(), 0.3, 0.02, "a new theme keeps that")
	UI.Halo()
	near(g.halo.x0, x0, 0.01, "back") near(g.halo.y0, y0, 0.01, "back")
	near(strong(), 0.5, 0.02, "and half as strong again")
	T.clean(w)
end)

test("v3 shell glass: the tab strip's fill goes with the strip and comes back", function()
	local w, c, ui = open()
	local g = ui.phone.glass
	local function strength() return select(4, g.foot.fill[1]:GetVertexColor()) end
	local full = strength()
	near(full, c.W.Theme.Look("tabbar.fill")[4], 0.01, "the look's fill")
	c.W.UI.SelectTab("Ride")
	c.W.ride = { id = "r1", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = "accepted", at = c.env.GetTime() }
	c.W.UI.Show("found")
	w:advance(1)
	eq(c.W.UI.TabsHidden(), true, "control: the live ride has the strip's room")
	near(strength(), 0, 0.001, "gone with the strip")
	c.W.Theme.ApplyTheme("ember", true)
	w:advance(0.1)
	near(strength(), 0, 0.001, "a new theme does not bring it back alone")
	c.W.UI.SelectTab("Trips")
	w:advance(1)
	near(strength(), c.W.Theme.Look("tabbar.fill")[4], 0.01, "back with it")
	T.clean(w)
end)

test("v3 shell glass: under the logo of the first moment no page shows through", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080, saved = { Wuber = { coach = true, fx = "full" } } })
	c.W.UI.Toggle(true)
	w:advance(0.4)
	local ui = c.W.UI.state
	ok(ui.splashing and ui.splash:IsVisible(), "control: the logo is up")
	local ground = ui.phone.glass.grounds[1]
	ok(ground, "it has a ground of its own")
	for i = 1, 7 do
		local g = S[ground.fill[i]].gradient
		ok(g and math.abs(g[2].a - 1) < 1e-6 and math.abs(g[3].a - 1) < 1e-6, "not see-through, piece " .. i)
	end
	w:advance(4)
	eq(ui.splash:IsVisible(), false, "and it goes")
	T.clean(w)
end)

test("v3 shell: the hold is the owner's own: with UI.HoldSlots it is asked, without it nobody's longer time is cut short", function()
	local w, c, ui = open()
	local Mod, UI = c.W.Mod("UI.Window"), c.W.UI
	local realHold, realGo = UI.HoldSlots, UI.ReleaseSlots
	UI.HoldSlots, UI.ReleaseSlots = nil, nil
	Mod.hold("mine", 0.3)
	near(ui.animUntil, w.time + 0.3, 0.05, "as before")
	ui.animUntil = ui.animUntil + 5
	local theirs = ui.animUntil
	Mod.letGo("mine")
	eq(ui.animUntil, theirs, "somebody else's longer time stays")
	ui.animUntil = 0
	local log = {}
	UI.HoldSlots = function(owner, s) log[#log + 1] = tostring(owner) .. " " .. s return true end
	UI.ReleaseSlots = function(owner) log[#log + 1] = "go " .. tostring(owner) return true end
	Mod.hold("mine", 0.3)
	Mod.letGo("mine")
	eq(table.concat(log, ", "), "mine 0.3, go mine", "asked and let go")
	eq(ui.animUntil, 0, "and not both ways at once")
	UI.HoldSlots, UI.ReleaseSlots = realHold, realGo
	T.clean(w)
end)

-- While the window fades in the game drops a change of a picture's strength. What the ride and the page ask for in that moment is
-- drawn once it stands.
test("v3 shell glass: what is asked while the window opens is drawn when it stands: the portal's light and the tab strip", function()
	local w, c, ui = open()
	local g, UI = ui.phone.glass, c.W.UI
	local function halo() return select(4, g.halo[6]:GetVertexColor()) / g.haloC[4] end
	local function foot() return select(4, g.foot.fill[5]:GetVertexColor()) / c.W.Theme.Look("tabbar.fill")[4] end
	local function shut() UI.Toggle(false) w:advance(1) end
	local function stale() -- the glass's own pictures that are not as strong as they were asked to be
		local out = {}
		for _, t in ipairs(c.widgets) do
			if H.state[t].otype == "Texture" and t:GetParent() == ui.win and H.visible(t) then
				local drawn, asked = select(4, t:GetVertexColor()), select(4, H.vertexAsked(t))
				if math.abs((drawn or 1) - (asked or 1)) > 0.001 then out[#out + 1] = ("%s %.2f, asked %.2f"):format(tostring(H.state[t].texture), drawn or 1, asked or 1) end
			end
		end
		return table.concat(out, "; ")
	end
	local function rideNow(state)
		c.W.ride = state and { id = "r1", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = state, at = c.env.GetTime() } or nil
	end
	shut()
	UI.Toggle(true)
	UI.Halo(180, 134, 1)
	ok(H.underAlphaAnim(g.halo[6]) and halo() < 0.9, "control: the game does not take it yet")
	w:advance(1)
	near(halo(), 1, 0.01, "the portal's light")
	-- a ride came while the window was shut, or in the moment it opens
	shut()
	rideNow("accepted")
	UI.Toggle(true)
	w:advance(2)
	eq(UI.TabsHidden(), true, "control: the ride has the strip's room")
	near(foot(), 0, 0.01, "opened on a ride: no shade where the strip was")
	-- and it ended while the window was shut
	shut()
	rideNow(nil)
	UI.Toggle(true)
	w:advance(2)
	eq(UI.TabsHidden(), false, "control: the strip is back")
	near(foot(), 1, 0.01, "opened after it: the strip's shade")
	shut()
	UI.Toggle(true)
	w:advance(0.05)
	rideNow("accepted")
	UI.RefreshNow()
	w:advance(2)
	near(foot(), 0, 0.01, "a ride that came as it opened")
	-- another look and another theme in that moment
	for _, id in ipairs({ "slab", "phone", "glass", "mix" }) do
		shut()
		UI.Toggle(true)
		w:advance(0.05)
		c.W.Theme.SetLook(id)
		c.W.Theme.SetTheme(id == "slab" and "daylight" or "classic")
		ok(stale() ~= "", id .. ", control: the game does not take all of it yet")
		w:advance(2)
		eq(stale(), "", id .. ": the glass is as strong as it was asked to be")
	end
	T.clean(w)
end)

test("v3 shell glass: the window can be dragged by its frame, on every side, and by the glass beside the home strip", function()
	local w, c, ui = open()
	local g = ui.phone.glass
	for _, id in ipairs(LOOKS) do
		look(w, c, id)
		for i, f in ipairs(ui.phone.grips) do
			local r = H.rect(f)
			ok(r and r.w >= 4 and r.h >= 4, id .. ": strip " .. i .. " has a size: " .. (r and r.w .. " x " .. r.h or "none"))
		end
		local r, k = H.rect(g.hull), H.rect(g.hull).h / g.hull:GetHeight()
		local mid = r.b + r.h * 0.4
		for name, at in pairs({ left = { r.l + 1, mid }, right = { r.l + r.w - 1, mid }, foot = { r.l + r.w * 0.2, r.b + 8 * k }, below = { r.l + r.w / 2, r.b + 1 } }) do
			local f = c:frameAt(at[1], at[2])
			-- (a look without a frame: the page goes to the edge, and its own parts come first)
			if g.fr > 0 or name == "foot" then ok(f and S[f].drag and #S[f].drag > 0, id .. ", " .. name .. ": takes the drag") end
		end
	end
	look(w, c, "mix")
	local r, x = H.rect(g.hull), ui.win:GetLeft()
	c:drag(ui.phone.grips[1], 60, 0, { r.l + 1, r.b + r.h * 0.4 })
	w:advance(0.5)
	near(ui.win:GetLeft() - x, 60 / (H.rect(ui.win).w / ui.win:GetWidth()), 2, "and the window goes with it")
	T.clean(w)
end)

test("v3 shell glass: dragged to the screen's edge the whole glass stays on it, in every look; in a fight nothing is asked", function()
	local class = H.classes.Frame
	local was, last, n = class.SetClampRectInsets, {}, 0
	class.SetClampRectInsets = function(f, l, r, t, b)
		last[f], n = { l, r, t, b }, n + 1
		return was(f, l, r, t, b)
	end
	local good, err = pcall(function()
		local w, c, ui = open()
		local g, win = ui.phone.glass, ui.win
		local function covers(what)
			local hull, page, at = H.rect(g.hull), H.rect(win), last[win]
			local k = page.w / win:GetWidth()
			near(at[1] * k, hull.l - page.l, 0.6, what .. ": left")
			near(at[2] * k, hull.l + hull.w - page.l - page.w, 0.6, what .. ": right")
			near(at[3] * k, hull.b + hull.h - page.b - page.h, 0.6, what .. ": above")
			near(at[4] * k, hull.b - page.b, 0.6, what .. ": below")
		end
		for _, id in ipairs(LOOKS) do
			look(w, c, id)
			covers(id)
		end
		w:enterCombat(c, { stay = true })
		n = 0
		c.W.Theme.SetLook("phone")
		w:advance(0.5)
		eq(n, 0, "a new look in a fight: the window is left alone")
		w:leaveCombat(c)
		w:advance(0.5)
		covers("after the fight")
		T.clean(w)
	end)
	class.SetClampRectInsets = was
	if not good then error(err, 0) end
end)

test("v3 shell: the tabs stand in the middle of the window, narrow and wide, over the home strip", function()
	local w, c, ui = open()
	c.wide = true
	local UI = c.W.UI
	UI.SelectTab("Trips")
	w:advance(1)
	local seen = {}
	local function check(what)
		w:advance(1)
		local l, r, gap = 1e9, -1e9, nil
		for _, tab in ipairs(ui.tabs) do
			if tab.button:IsVisible() then
				local q = H.rect(tab.button)
				if r > 0 then near(q.l, r, 0.01, what .. ": side by side") end
				l, r = math.min(l, q.l), math.max(r, q.l + q.w)
				eq(c:topAt(tab.button), tab.button, what .. ": " .. tab.name .. " can be clicked")
			end
		end
		local win, home = H.rect(ui.win), H.rect(ui.phone.home)
		near((l + r) / 2, win.l + win.w / 2, 0.01, what .. ": in the middle")
		near((l + r) / 2, home.l + home.w / 2, 0.01, what .. ": over the home strip")
		near(r - l, 360 * win.w / ui.win:GetWidth(), 0.01, what .. ": a phone wide")
		seen[ui.win:GetWidth()] = true
	end
	check("as it opens")
	UI.Fold.Toggle()
	check("the other width")
	ok(seen[360] and seen[720], "control: both widths were seen")
	T.clean(w)
end)
