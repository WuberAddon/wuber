-- Textures as the game draws them: the client-faithful fake keeps a texture's alpha where the
-- game would (a SetVertexColor alpha change on a drawn texture that is hidden, or was
-- just shown again, or under an Alpha animation, is not drawn). Wuber's looks never change a texture's
-- vertex alpha after it is made: a second texture is shown or hidden, or the region's alpha changes.
-- Loaded by tests/run.lua with its helper table T. lab_photo's tour checks the same over every screen.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state

-- the Wuber lines whose alpha change the game would not draw (world.alphaKept, by line)
local function held(w)
	local out = {}
	for line in pairs(w.alphaKept or {}) do
		if line:find("^Wuber/") and not (H.alphaKnown or {})[line] then out[#out + 1] = line end -- known: tests/fixtures/alpha-known.txt
	end
	table.sort(out)
	return table.concat(out, ", ")
end

-- the shown textures whose drawn alpha is not the one Wuber last asked for
local function stale(c)
	local out = {}
	for _, o in ipairs(c.widgets) do
		local s = S[o]
		if s and (s.otype == "Texture" or s.otype == "Line") and H.visible(o) then
			local _, _, _, drawn = o:GetVertexColor()
			local _, _, _, asked = H.vertexAsked(o)
			if math.abs((drawn or 1) - (asked or 1)) > 1e-6 then
				out[#out + 1] = ("%s %.2f (asked %.2f)"):format(tostring(s.texture or s.otype), drawn or 1, asked or 1)
			end
		end
	end
	return table.concat(out, ", ")
end

test("ui.alpha: a rider's Home cards and Trips, the window shut and opened again, draw the alpha Wuber asks for", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB, { netOnly = true })
	local r = T.rider(w)
	T.settle(w)
	T.goOnline(d)
	local UI = r.W.UI
	r.W.db.coach = true
	UI.Toggle(true)
	w:advance(3)
	ok(UI.state.cards["bob stone"], "Bob's card")
	for _ = 1, 2 do
		UI.Toggle(false)
		w:advance(1)
		UI.Toggle(true)
		w:advance(0.1)
		UI.Show("trips")
		w:advance(2)
		UI.Show("home")
		w:advance(2)
	end
	eq(held(w), "", "lines whose alpha change the game would not draw")
	eq(stale(r), "", "shown textures not at the asked alpha")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("ui.alpha: the badge picker's ring follows the chosen badge, chosen while Settings is shut (its own ring, shown or hidden)", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W, UI = d.W, d.W.UI
	W.db.coach = true
	UI.Toggle(true)
	w:advance(3)
	UI.OpenSettings("driving")
	w:advance(1)
	local st = UI.settings
	local picks = {}
	for _, b in ipairs(st.badges or {}) do if b.id ~= "" then picks[#picks + 1] = b end end
	ok(#picks >= 3, "the picker's badges (" .. #picks .. ")")
	W.Char().badge = picks[1].id
	UI.UpdateSettings()
	w:advance(1)
	-- shut, another badge chosen, opened again
	UI.CloseSettings()
	w:advance(1)
	W.Char().badge = picks[2].id
	UI.UpdateSettings()
	UI.OpenSettings("driving")
	w:advance(2)
	for _, b in ipairs(st.badges) do
		local on = b.id == picks[2].id
		local ring = on and b.ring or b.ringOff
		ok(ring and H.visible(ring), b.id .. ": its ring shows")
		ok(not H.visible(on and b.ringOff or b.ring), b.id .. ": the other ring is hidden")
		local _, _, _, a = ring:GetVertexColor()
		eq(("%.2f"):format(a), on and "1.00" or "0.60", b.id .. ": the ring's drawn alpha")
	end
	eq(held(w), "", "lines whose alpha change the game would not draw")
	eq(stale(d), "", "shown textures not at the asked alpha")
	T.clean(w)
end)

test("ui.alpha: the world map's dashed routes keep alpha 1 in their colour; a route's alpha is the line's own (lines are reused)", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = "Orgrimmar" })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Rider.WorldMap")
	Mod.Reset()
	for k in pairs(Mod.cache.maps) do Mod.cache.maps[k] = nil end
	Mod.cache.last = nil
	W.UI.Fold.IsUnfolded = function() return true end
	local holder = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	holder:SetSize(360, 544)
	holder:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 400, -100)
	Mod.Build(holder)
	Mod.Show("world")
	w:advance(1)
	local wm = Mod.cache.maps[holder]
	ok(wm and wm.hasLines and wm.lines.used > 0, "routes drawn with lines")
	local bad, soft = {}, 0
	for i = 1, wm.lines.used do
		local l = wm.lines.list[i]
		local _, _, _, va = l:GetVertexColor()
		if math.abs((va or 1) - 1) > 1e-6 then bad[#bad + 1] = i .. ": " .. va end
		if (l:GetAlpha() or 1) < 1 then soft = soft + 1 end
	end
	eq(table.concat(bad, ", "), "", "lines with a colour alpha under 1")
	ok(soft > 0, "the dashed routes are soft by the line's own alpha (" .. soft .. ")")
	Mod.Refresh()
	w:advance(1)
	eq(held(w), "", "lines whose alpha change the game would not draw")
	for path in pairs(w.missingFiles) do
		if path:match("Media\\dash$") then w.missingFiles[path] = nil end
	end
	T.clean(w)
end)

-- (3.0.0) While a page fades in, the game takes no change of a texture's strength. So a faint fill that is made full first and
-- set to its strength afterwards stays full: a search match was a solid violet card.
test("ui.alpha: a faint fill made while its page fades in is faint from its first colour on", function()
	local w = T.newWorld()
	local c = T.rider(w)
	w:advance(2)
	local Th, env = c.W.Theme, c.env
	local page = env.CreateFrame("Frame", nil, env.UIParent)
	page:SetSize(400, 400)
	page:SetPoint("CENTER")
	local group = page:CreateAnimationGroup()
	local a = group:CreateAnimation("Alpha")
	a:SetFromAlpha(0)
	a:SetToAlpha(1)
	a:SetDuration(5)
	group:Play()
	ok(H.underAlphaAnim(page), "the page fades")
	local function drawn(slice)
		local _, piece = next(slice.parts)
		return select(4, piece:GetVertexColor())
	end
	local g = Th.RowGroup(page, 360)
	local row = g:Row({ title = "Size" })
	g:Layout()
	row:Wash()
	eq(drawn(row.wash.fill), 0.18, "the wash of a search match")
	local item = Th.ItemRow(page, {})
	item:SetSize(360, 60)
	item:SetPoint("TOP", page, "TOP")
	item:Set({ kind = "plain", title = "Bob Stone", chips = { { text = "Raid" } } })
	eq(drawn(item.chips[1].fill), 0.30, "the bed of a chip")
	eq(drawn(item.chips[1].line), 0.45, "the line of a chip")
	local card = Th.Card(page, 100, 40, { border = { 1, 0.5, 0, 0.4 } })
	eq(drawn(card.border), 0.4, "the line of a card")
	Th.Badge(page, "NEW", "good"):SetPoint("TOP", page, "TOP")
	eq(held(w), "", "lines whose strength the game would not take (a badge's edge was one)")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- (3.0.0) The window itself fades in as it opens. A page that is built in that moment, because Wuber opens on it, asks for its
-- strengths in vain: a disc of 18 percent was solid and hid its icon, a locked medal shone like one that was earned.
test("ui.alpha: Trips and Drive, built while the window fades in, are as strong as asked once it stands", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	local r = T.rider(w)
	T.settle(w)
	r.W.db.coach, d.W.db.coach = true, true
	-- (a texture's own strength too, not only its colour's)
	local function weak(c)
		local out = { stale(c) }
		for _, o in ipairs(c.widgets) do
			local s = S[o]
			if s and s.otype == "Texture" and H.visible(o) and math.abs(H.alphaAsked(o) - o:GetAlpha()) > 0.02 then
				out[#out + 1] = ("%s %.2f (asked %.2f)"):format(tostring(s.texture), o:GetAlpha(), H.alphaAsked(o))
			end
		end
		return table.concat(out, ", ")
	end
	for _, at in ipairs({ { r, "Trips" }, { d, "Drive" } }) do
		local c, tab = at[1], at[2]
		c.W.UI.Toggle(true)
		c.W.UI.SelectTab(tab)
		ok(H.underAlphaAnim(c.W.UI.GetTab(tab)), "control: " .. tab .. " is built while the window fades in")
		w:advance(2)
		eq(c.W.UI.state.tab, tab, "control: " .. tab .. " is up")
		eq(weak(c), "", tab .. ": pictures not as strong as asked")
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- (3.0.0) A portal that is alive breathes: its lights take a new strength eight times a second. When its page faded in again (back
-- to Home, the window shut and opened), each of them was asked for in vain.
test("ui.alpha: a living portal keeps its strengths while its page fades in again, and breathes on after it", function()
	local w = T.newWorld()
	local c = T.rider(w)
	c.W.db.fx = "full"
	w:advance(2)
	local Th, env = c.W.Theme, c.env
	local page = env.CreateFrame("Frame", nil, env.UIParent)
	page:SetSize(400, 400)
	page:SetPoint("CENTER")
	local inner = env.CreateFrame("Frame", nil, page)
	inner:SetAllPoints(page)
	local p = c.W.FX.Portal(inner, 220, { ring = true, dots = 2 })
	p:SetPoint("CENTER", inner, "CENTER")
	p:Show()
	w:advance(2)
	local function breaths(seconds)
		local seen, last = 0, nil
		for _ = 1, seconds * 20 do
			w:advance(0.05)
			if p.breath ~= last then seen, last = seen + 1, p.breath end
		end
		return seen
	end
	ok(p.turningAt and breaths(1) > 4, "control: the portal is alive and breathes")
	for _ = 1, 2 do
		Th.Animate.SlideIn(page, 20, 0.6)
		ok(H.underAlphaAnim(page), "control: its page fades in again")
		w:advance(2)
		eq(held(w), "", "lines whose strength the game would not take")
		eq(stale(c), "", "pictures not as strong as asked once the page stands")
	end
	ok(p.turningAt and breaths(1) > 4, "it breathes on")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
