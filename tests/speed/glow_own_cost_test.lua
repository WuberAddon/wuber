-- (3.0.1) What the player's OWN glow costs at BLAZING and SUPERNOVA, the two tiers whose light goes round the whole body. A player saw
-- the game run much slower with it. The fake game cannot measure frames a second, so this holds down what can be counted: the calls the
-- glow makes to the game each second, the area of see-through light it lays over the screen, and that nothing of it is drawn or moved
-- in first person, where nobody sees it. The other half of the promise is that it looks the same: every lit pixel of the sheets is
-- still drawn, a star is never an eighth of a pixel from its place on the wave, and the colour never more than a step behind.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")
local FPS = 60
local BODY = { [3] = { "aura", "beam", "embers" }, [4] = { "vortex", "snova", "flares" } }
-- game calls a second on the holder, its backdrop and all their pictures. 3.0.0 made 629 at BLAZING and 800 at SUPERNOVA
local BUDGET = { [3] = 290, [4] = 430 }

local function own(tier)
	local w = T.newWorld({ frameStep = 1 / FPS })
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W, P = c.W, c.W.Plates
	local zoom = { at = 12 }
	c.env.GetCameraZoom = function() return zoom.at end -- stub: how far the camera stands
	W.Drive.GlowTierNow = function() return tier, tier == 4 and 10 or 6 end -- stub: the count is Drive.Glow's; this test owns the picture
	W.Drive.Selling = function() return true end -- stub: on the road without a whole driver session
	W.Fire("DRIVE_GLOW", tier, tier, "state")
	w:advance(1)
	local h = P.GlowSelf()
	ok(h and h.tier == tier and h.moving, "your own glow is up and moves, tier " .. tier)
	local list, seen = {}, {}
	for _, root in ipairs({ h, h.back }) do
		for _, x in ipairs(CC.collect(root, { [c.env.UIParent] = true })) do
			if not seen[x] then seen[x] = true list[#list + 1] = x end
		end
	end
	for _, set in ipairs({ h.stars, h.bright }) do
		for _, x in ipairs(set) do if not seen[x] then seen[x] = true list[#list + 1] = x end end
	end
	return w, c, h, P.GLOW, CC.count(list), zoom
end

for tier, name in pairs({ [3] = "BLAZING", [4] = "SUPERNOVA" }) do
	test("own glow cost: " .. name .. " makes at most " .. BUDGET[tier] .. " game calls a second", function()
		local w, _, h, GL, n = own(tier)
		h.glintAt = 1e9 -- (the rare glint comes at random: not counted)
		local steps, real = 0, GL.step
		GL.step = function(...) steps = steps + 1 return real(...) end -- stub: counts the steps; the real one runs
		n.on = true
		w:advance(GL.NOVA_CYCLE)
		n.on = false
		GL.step = real
		local a = n.all / GL.NOVA_CYCLE
		print(("  own glow, %s: %.0f game calls a second (SetPoint %.0f, ClearAllPoints %.0f, SetTexCoord %.0f, SetVertexColor %.0f, IsShown %.0f)"):format(name, a,
			(n.SetPoint or 0) / GL.NOVA_CYCLE, (n.ClearAllPoints or 0) / GL.NOVA_CYCLE, (n.SetTexCoord or 0) / GL.NOVA_CYCLE,
			(n.SetVertexColor or 0) / GL.NOVA_CYCLE, (n.IsShown or 0) / GL.NOVA_CYCLE))
		ok(steps > 20 * GL.NOVA_CYCLE, "it still moves as often (" .. steps .. " steps)")
		ok((n.SetTexCoord or 0) > 100 * GL.NOVA_CYCLE, "and its sheets still turn their frames")
		ok(a <= BUDGET[tier], ("%.0f calls a second, over %d"):format(a, BUDGET[tier]))
		eq(n.ClearAllPoints or 0, 0, "no star is taken off its anchor to be moved")
		eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
		T.clean(w)
	end)

	test("own glow cost: " .. name .. " lays at least a fifth less see-through light over the screen than its whole cells", function()
		local w, _, h, GL = own(tier)
		local whole, drawn = 0, 0
		for _, part in ipairs(BODY[tier]) do
			local t = h[part]
			ok(t:IsShown(), part .. " shows")
			local _, wd, hh = GL.bodyBox(GL.PLACE[part], tier)
			whole, drawn = whole + wd * hh, drawn + t:GetWidth() * t:GetHeight()
		end
		print(("  own glow, %s: %.0f square units of light over the screen, %.0f with the cells' dark edges"):format(name, drawn, whole))
		ok(drawn <= whole * 0.8, ("%.0f of %.0f"):format(drawn, whole))
		T.clean(w)
	end)

	test("own glow cost: " .. name .. " in first person draws no sheet and moves nothing, and is back when the camera is", function()
		local w, _, h, GL, n, zoom = own(tier)
		zoom.at = 0
		w:advance(0.5)
		eq(h.back:IsShown(), false, "first person: the sheets are not drawn")
		eq(h:GetAlpha(), 0, "nor the stars")
		n.on = true
		w:advance(2)
		n.on = false
		for _, m in ipairs({ "SetPoint", "SetTexCoord", "SetVertexColor", "SetSize" }) do eq(n[m] or 0, 0, "first person: no " .. m) end
		zoom.at = 12
		w:advance(0.5)
		ok(h.back:IsShown() and h:GetAlpha() == 1, "the camera behind you: it is there again")
		local f = h[BODY[tier][1]].fi
		w:advance(0.1)
		ok(h[BODY[tier][1]].fi ~= f, "and moves")
		eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
		T.clean(w)
	end)
end

test("own glow cost: the stars keep to their wave and SUPERNOVA to its colours, as close as the eye can tell", function()
	local w, c, h, GL = own(4)
	local t0 = c.env.GetTime()
	local n = #h.stars
	for f = 1, 200 do
		local t = t0 + f / 30
		GL.step(t)
		for i = 1, n do
			local want = h.ry * math.sin(2 * math.pi * t / GL.ORBIT_FAST + 2 * math.pi * (i - 1) / n)
			local pt, rel, _, x, y = h.stars[i]:GetPoint(1)
			ok(pt == "CENTER" and rel == h and h.stars[i]:GetNumPoints() == 1, "star " .. i .. " has its one anchor")
			ok(math.abs(y - want) <= 0.125 + 1e-6, "star " .. i .. " is on the wave (" .. y .. " / " .. want .. ")")
			eq(x, (i - (n + 1) / 2) * (h.star + GL.STAR_GAP), "and in its place in the row")
		end
		local col = GL.novaColour(t)
		for _, part in ipairs(BODY[4]) do
			local r, g, b = h[part]:GetVertexColor()
			ok(math.abs(r - col[1]) < GL.HUE_STEP and math.abs(g - col[2]) < GL.HUE_STEP and math.abs(b - col[3]) < GL.HUE_STEP, part .. " wears the colour of the moment")
		end
	end
	-- the colours painted again (a new theme): the next step puts the moment's colour back
	GL.tints(h, 4)
	GL.step(t0 + 200 / 30)
	local col = GL.novaColour(t0 + 200 / 30)
	ok(math.abs(select(3, h.snova:GetVertexColor()) - col[3]) < 1e-6, "after a repaint: the colour of the moment")
	T.clean(w)
end)

test("own glow cost: a sheet's box holds every lit pixel of all its frames, with one pixel of dark round them", function()
	local w = T.newWorld()
	local W = T.rider(w, T.TESTCHAR).W
	local GL, byte, boxes = W.Plates.GLOW, string.byte, 0
	for name, sh in pairs(GL.SHEETS) do
		local b = sh.box
		if b then
			boxes = boxes + 1
			local f = assert(io.open("Wuber/Media/fx/glow_up/" .. sh.file .. ".tga", "rb"))
			local d = f:read("*a")
			f:close()
			local wd, ht = byte(d, 13) + byte(d, 14) * 256, byte(d, 15) + byte(d, 16) * 256
			eq(sh.cw * sh.cols .. "x" .. sh.ch * sh.rows, wd .. "x" .. ht, name .. ": the cell's size")
			eq(byte(d, 3) .. " " .. byte(d, 17), "10 32", name .. ": the kind of file this test reads")
			local down = math.floor(byte(d, 18) / 32) % 2 == 1 -- (else its first row is the lowest)
			local x0, x1, y0, y1 = sh.cw, 0, sh.ch, 0
			local n, pos, total = 0, 19 + byte(d, 1), wd * ht
			local function lit(p, at)
				if byte(d, p + 3) == 0 then return end -- (see-through: added light of nothing)
				local x, y = at % wd % sh.cw, math.floor(at / wd)
				if not down then y = ht - 1 - y end
				y = y % sh.ch
				if x < x0 then x0 = x end
				if x + 1 > x1 then x1 = x + 1 end
				if y < y0 then y0 = y end
				if y + 1 > y1 then y1 = y + 1 end
			end
			while n < total do
				local head = byte(d, pos)
				pos = pos + 1
				local count = head % 128 + 1
				for i = 0, count - 1 do lit(head >= 128 and pos or pos + 4 * i, n + i) end
				pos, n = pos + 4 * (head >= 128 and 1 or count), n + count
			end
			eq(table.concat(b, " "), table.concat({ x0 - 1, x1 + 1, y0 - 1, y1 + 1 }, " "), name .. ": the box round its light")
		end
	end
	eq(boxes, 8, "the sheets of the body and of the tier-up have one")
	T.clean(w)
end)
