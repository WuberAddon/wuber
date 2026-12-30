-- Readability hard rules for the living themes, proved with the fake game's draw order:
--   * every text sits on a solid opaque panel; no animation, particle or Big Moment draws over a text, and anything
--     moving that lies under a text is separated from it by an opaque panel drawn between them;
--   * button liquid is a strip of at most 4 px; every Big Moment is over within 1.5 s.
-- Covers the three Big Moments (PaidBurst, ReadyFlash, DriverAccept) for all 9 skins (colourblind off and on),
-- the 20 s showcase frame, the mini Ride previews, Quick Setup, and the button attachments.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)

local SKINS = {
	"arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe",
}
local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8, BLIZZARD = 9 }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local MOMENT_MAX = 1.5

local function loadWorld(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	T.settle(w)
	W.db = W.db or {}
	W.db.reduceMotion = false
	W.db.particleIntensity = "medium"
	for k, v in pairs(opts or {}) do W.db[k] = v end
	return W, w, r.env, r
end

local function clientOf(env) return S[env.UIParent].client end

local function ownerOf(obj)
	local s = S[obj]
	if s.kind == "frame" then return obj end
	return s.parent
end

local function zOf(obj, order)
	local s = S[obj]
	local f = ownerOf(obj)
	return { STRATA[f:GetFrameStrata()] or 3, f:GetFrameLevel(), order[f] or 0, LAYER[s.layer or "ARTWORK"] or 3, s.sublevel or 0, order[obj] or 0 }
end

local function shown(obj)
	local okv, v = pcall(obj.IsVisible, obj)
	return okv and v == true
end

local function clipBox(obj, b)
	local p = S[obj].parent
	while p do
		local ps = S[p]
		if ps.clips or ps.otype == "ScrollFrame" then
			local r = H.rect(p)
			if r then
				b = { l = math.max(b.l, r.l), b = math.max(b.b, r.b), r = math.min(b.r, r.l + r.w), t = math.min(b.t, r.b + r.h) }
			end
		end
		p = ps.parent
	end
	return b
end

local function pathOf(s)
	local p = s.texture
	if type(p) ~= "string" then return "" end
	return p
end
local function isFxPath(p)
	return p:lower():find("[/\\]skins[/\\]") ~= nil
end

-- Everything drawn right now: texts with their ink, textures with their box, draw order and alpha.
local function scan(client)
	local order = {}
	for i, o in ipairs(client.widgets) do order[o] = i end
	local texts, texs = {}, {}
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if s.otype == "FontString" then
			local txt = s.text
			if type(txt) == "string" and txt ~= "" and shown(obj) and obj:GetEffectiveAlpha() > 0.05 then
				local r = H.rect(obj)
				local ink = r and E.inkOf(obj, r)
				if ink then
					local cb = clipBox(obj, ink)
					if cb.r > cb.l and cb.t > cb.b then
						texts[#texts + 1] = {
						obj = obj, text = txt, ink = cb, z = zOf(obj, order), a = obj:GetEffectiveAlpha(),
						rect = r, color = s.textColor, size = s.font and s.font.size, justify = s.justifyH,
					}
					end
				end
			end
		elseif s.otype == "Texture" and shown(obj) then
			local own = (s.alpha or 1)
			if type(s.color) == "table" then own = own * (tonumber(s.color[4]) or 1) end
			if type(s.vertex) == "table" then own = own * (tonumber(s.vertex[4]) or 1) end
			local a = E.effAlpha(obj)
			if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
			if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
			if own > 0.001 then
				local r = H.rect(obj)
				if r and r.w > 0 and r.h > 0 then
					local b = E.box(r)
					local rot = tonumber(s.rotation) or 0
					if math.abs(rot) > 1e-3 then -- a turned texture: its square of reach
						local cx, cy, d = (b.l + b.r) / 2, (b.b + b.t) / 2, math.max(r.w, r.h) * 0.7071
						b = { l = cx - d, r = cx + d, b = cy - d, t = cy + d }
					end
					b = clipBox(obj, b)
					if b.r > b.l and b.t > b.b then
						texs[#texs + 1] = {
							obj = obj, box = b, a = a, z = zOf(obj, order), path = pathOf(s),
							color = s.color, vertex = s.vertex, blend = s.blend, coord = s.texCoord, rot = rot,
							key = (function()
								-- relative to the frame it lives in: a card that slides carries its own panel and text with it
								local o = H.rect(ownerOf(obj)) or { l = 0, b = 0 }
								return ("%.1f|%.1f|%.1f|%.1f|%.2f|%.3f"):format(b.l - o.l, b.b - o.b, b.r - o.l, b.t - o.b, own, rot)
							end)(),
						}
					end
				end
			end
		end
	end
	-- (3.0.0) a card's corner is the one its caller asks for, so a head can lie over two of the nine parts of the card's fill. They
	-- are one panel: the middle part stands for all of it.
	for _, m in ipairs(texs) do
		local c = m.coord
		if m.path:find("[/\\]rounded$") and type(c) == "table" and c[1] == 0.25 and c[2] == 0.75 and c[3] == 0.25 and c[4] == 0.75 then
			local whole = { l = m.box.l, r = m.box.r, b = m.box.b, t = m.box.t }
			for _, o in ipairs(texs) do
				if o.path == m.path and S[o.obj].parent == S[m.obj].parent and o.z[4] == m.z[4] and o.z[5] == m.z[5] then
					whole.l, whole.r = math.min(whole.l, o.box.l), math.max(whole.r, o.box.r)
					whole.b, whole.t = math.min(whole.b, o.box.b), math.max(whole.t, o.box.t)
				end
			end
			m.whole = whole
		end
	end
	-- (3.0.0, the new pictures) the same for a card or a button whose nine parts are all cut from the sheet of corners
	local shapes = {}
	for _, m in ipairs(texs) do
		if m.path:find("[/\\]v3[/\\]corner$") then
			local on, k = S[m.obj].parent, m.z[4] .. "|" .. m.z[5]
			shapes[on] = shapes[on] or {}
			shapes[on][k] = shapes[on][k] or {}
			table.insert(shapes[on][k], m)
		end
	end
	for _, layers in pairs(shapes) do
		for _, nine in pairs(layers) do
			if #nine == 9 then
				local whole = { l = math.huge, r = -math.huge, b = math.huge, t = -math.huge }
				for _, o in ipairs(nine) do
					whole.l, whole.r = math.min(whole.l, o.box.l), math.max(whole.r, o.box.r)
					whole.b, whole.t = math.min(whole.b, o.box.b), math.max(whole.t, o.box.t)
				end
				for _, o in ipairs(nine) do o.whole = whole end
			end
		end
	end
	for _, m in ipairs(texs) do if m.whole then m.box = m.whole end end
	return { texts = texts, texs = texs }
end

local function describe(tx)
	local s = S[tx.obj]
	local what = tx.path ~= "" and tx.path:gsub("^.*[/\\]", "") or "colour"
	return ("%s [%d..%d x %d..%d] on %s"):format(what, tx.box.l, tx.box.r, tx.box.b, tx.box.t, s.parent and tostring(S[s.parent].name or S[s.parent].otype) or "?")
end

-- The rule. A texture is moving when it is skin art, or its box (in its own frame), its own alpha or its turn differs between samples.
local function judge(samples, label, bad, seen, extraMoving)
	local moving, firstKey, vis = {}, {}, {}
	for _, sm in ipairs(samples) do
		for _, tx in ipairs(sm.texs) do
			vis[tx.obj] = (vis[tx.obj] or 0) + 1
			if isFxPath(tx.path) or (extraMoving and extraMoving[tx.obj]) then moving[tx.obj] = true end
			if firstKey[tx.obj] == nil then firstKey[tx.obj] = tx.key elseif firstKey[tx.obj] ~= tx.key then moving[tx.obj] = "key " .. firstKey[tx.obj] .. " -> " .. tx.key end
		end
	end
	local checked = 0
	for si, sm in ipairs(samples) do
		for _, tx in ipairs(sm.texs) do
			if moving[tx.obj] and tx.a > 0.02 then
				for _, ft in ipairs(sm.texts) do
					local w, h = E.inter(tx.box, ft.ink)
					if w > 1 and h > 1 then
						-- a text hidden under an opaque panel drawn above it (another window) is not on screen
						local hidden = false
						for _, p in ipairs(sm.texs) do
							if not moving[p.obj] and p.a >= 0.99 * ft.a and not isFxPath(p.path)
								and E.above(p.z, ft.z) and E.inside(ft.ink, p.box, E.K.SLOP) then
								hidden = true
								break
							end
						end
						if not hidden then checked = checked + 1 end
						local ov = { l = math.max(tx.box.l, ft.ink.l), r = math.min(tx.box.r, ft.ink.r), b = math.max(tx.box.b, ft.ink.b), t = math.min(tx.box.t, ft.ink.t) }
						local verdict
						if hidden then
							verdict = nil
						elseif E.above(tx.z, ft.z) then
							verdict = "draws over"
						else
							local covered = false
							for _, p in ipairs(sm.texs) do
								if not moving[p.obj] and p.a >= 0.99 * ft.a and not isFxPath(p.path)
									and E.above(p.z, tx.z) and E.above(ft.z, p.z) and E.inside(ov, p.box, E.K.SLOP) then
									covered = true
									break
								end
							end
							if not covered then verdict = "lies under, with no opaque panel between," end
						end
						if verdict then
							local k = label .. "|" .. tostring(tx.obj) .. "|" .. tostring(ft.obj) .. "|" .. verdict
							if not seen[k] then
								seen[k] = true
								bad[#bad + 1] = ("%s sample %d: %s %s the text '%s' (moving: %s)"):format(label, si, describe(tx), verdict, tostring(ft.text):sub(1, 24), tostring(moving[tx.obj]))
							end
						end
					end
				end
			end
		end
	end
	return checked
end

local function sampleWindow(w, client, from, secs, step, into, extra)
	local t = 0
	while t <= secs + 1e-6 do
		into[#into + 1] = scan(client)
		w:advance(step)
		t = t + step
	end
end

local function setSkin(W, id, cb)
	local Sk = W.Theme.Skins
	Sk.SetColorblind(cb and true or false)
	Sk.Apply(id, true)
end

local function report(bad, n)
	local head = {}
	for i = 1, math.min(#bad, 12) do head[i] = bad[i] end
	return ("%d readability breaks: %s%s"):format(#bad, table.concat(head, "; "), #bad > 12 and "; ..." or "")
end

---------------------------------------------------------------------------

test("LivingReadability.Showcase: the 20 s showcase keeps every text clear of motion, all skins, colourblind off and on", function()
	local W, w, env = loadWorld()
	local TP = W.UI.ThemePicker
	local client = clientOf(env)
	local bad, seen, compared, coins = {}, {}, 0, 0
	for _, cb in ipairs({ false, true }) do
		for _, id in ipairs(SKINS) do
			setSkin(W, id, cb)
			local label = id .. (cb and " (cb)" or "")
			TP.RunTest()
			ok(TP.IsTesting(), label .. ": showcase runs")
			w:advance(7.95) -- up to the Driver accept stage (8 s)
			local win1 = {}
			sampleWindow(w, client, 8, 1.6, 0.1, win1)
			w:advance(2.4)
			w:advance(0.1)
			local win2 = {}
			sampleWindow(w, client, 12, 1.6, 0.1, win2) -- Paid burst & ready flash stage (12 s)
			local win3 = {}
			sampleWindow(w, client, 14, 2.0, 0.25, win3)
			for _, win in ipairs({ win1, win2, win3 }) do
				compared = compared + judge(win, label, bad, seen)
			end
			for _, sm in ipairs(win2) do
				for _, tx in ipairs(sm.texs) do
					if tx.path:find("coin_burst_sheet", 1, true) then coins = coins + 1 end
				end
			end
			TP.StopTest()
		end
	end
	ok(coins > 0, "the Paid burst was really drawn in the showcase (" .. coins .. " coin samples)")
	ok(compared > 0, "moving art was compared against the showcase texts (" .. compared .. ")")
	eq(#bad, 0, report(bad))
	T.clean(w)
end)


---------------------------------------------------------------------------
-- The three Big Moments and the button attachments, run straight on a card that holds texts and a button.
---------------------------------------------------------------------------

local function buildFixture(W, env)
	local TH = W.Theme
	local up = env.UIParent
	-- (2.9.1) solid: the Big Moments play only on the showcase's own cards, which stay solid whatever the Glass
	-- (UI.ThemePicker's test frame: T.Card { solid = true }); a see-through page card never hosts one
	local card = TH.Card(up, 240, 110, { colour = "panel", radius = 16, border = "accent", shadow = true, solid = true })
	card:SetPoint("CENTER", up, "CENTER", 0, 0)
	card:SetFrameStrata("DIALOG")
	card:SetFrameLevel(50)
	local title = TH.Text(card, "heading", "white", "CENTER", "bold")
	title:SetPoint("TOP", card, "TOP", 0, -14)
	title:SetText("Driver accepted")
	local sub = TH.Text(card, "sub", "muted", "CENTER", "regular")
	sub:SetPoint("TOP", title, "BOTTOM", 0, -6)
	sub:SetText("On the way to you")
	local btn = TH.Pill(card, "Request a ride", "gold", 150, 30)
	btn:SetPoint("BOTTOM", card, "BOTTOM", 0, 12)
	local M = W.FX.Motion
	local liquid = M.AttachLiquid(btn, {})
	local cta = M.AttachCTA(btn, {})
	local shimmer = M.AttachShimmer(btn, {})
	return card, btn, liquid, cta, shimmer
end

local MOMENTS = {
	{ name = "DriverAccept", run = function(M, card) M.DriverAccept(card, { fromY = -18, duration = 0.38 }) end },
	{ name = "ReadyFlash", run = function(M, card) M.ReadyFlash(card) end },
	{ name = "PaidBurst", run = function(M, card) M.PaidBurst(card, 0, 0) end },
}

test("LivingReadability.Moments: PaidBurst, ReadyFlash and DriverAccept never draw over a text or under it without an opaque panel", function()
	local W, w, env = loadWorld()
	local M = W.FX.Motion
	local client = clientOf(env)
	local card, btn, liquid = buildFixture(W, env)
	local bad, seen, compared = {}, {}, 0
	for _, cb in ipairs({ false, true }) do
		for _, id in ipairs(SKINS) do
			setSkin(W, id, cb)
			local label = id .. (cb and " (cb)" or "")
			for _, mo in ipairs(MOMENTS) do
				w:advance(1.7) -- the last moment is over
				liquid:ShowHover()
				mo.run(M, card)
				local win = {}
				sampleWindow(w, client, 0, 1.6, 0.1, win)
				compared = compared + judge(win, label .. " " .. mo.name, bad, seen)
			end
		end
	end
	ok(compared > 0, "the moments were compared against the texts they pass (" .. compared .. ")")
	eq(#bad, 0, report(bad))
	T.clean(w)
end)

test("LivingReadability.Moments: every Big Moment is over within 1.5 s (fake clock), all skins", function()
	local W, w, env = loadWorld()
	local M = W.FX.Motion
	local card = buildFixture(W, env)
	local slow = {}
	for _, id in ipairs(SKINS) do
		setSkin(W, id, false)
		for _, mo in ipairs(MOMENTS) do
			w:advance(1.7)
			mo.run(M, card)
			local t, endedAt = 0, nil
			local function alive()
				if M.Stats().burstUsed > 0 or card.wuberSpring then return true end
				for _, key in ipairs({ "wuberFlashTex", "wuberReadyRingTex", "wuberAcceptShineTex" }) do
					local tex = card[key]
					if tex and shown(tex) and (S[tex].alpha or 1) > 0.02 then return true end
				end
				-- (painted art) the moments' flipbooks (ready flash, coin burst, driver accept)
				for _, key in ipairs({ "wuberReadyFlip", "wuberPaidFlip", "wuberAcceptFlip" }) do
					local h = card[key]
					if h and h.tex and shown(h.tex) and (S[h.tex].alpha or 1) > 0.02 then return true end
				end
				return false
			end
			ok(alive(), id .. " " .. mo.name .. " starts")
			while t < 3 do
				w:advance(0.05)
				t = t + 0.05
				if not alive() then endedAt = t break end
			end
			if not endedAt or endedAt > MOMENT_MAX + 0.06 then slow[#slow + 1] = ("%s %s ends at %s s"):format(id, mo.name, tostring(endedAt)) end
		end
	end
	eq(#slow, 0, "moments longer than 1.5 s: " .. table.concat(slow, "; "))
	T.clean(w)
end)

test("LivingReadability.Liquid: button liquid never rises above a 4 px strip, and no strip covers a button label", function()
	local W, w, env = loadWorld()
	local card, btn, liquid = buildFixture(W, env)
	local client = clientOf(env)
	local worst, strips = 0, 0
	for _, id in ipairs(SKINS) do
		setSkin(W, id, false)
		for _, act in ipairs({ "ShowHover", "ShowPress", "HideFill" }) do
			liquid[act](liquid)
			for _ = 1, 20 do
				w:advance(0.05)
				local br = H.rect(btn)
				for _, part in ipairs({ liquid.body, liquid.wave }) do
					if shown(part) and (S[part].alpha or 1) > 0.01 then
						local r = H.rect(part)
						local rise = (r.b + r.h) - br.b
						if rise > worst then worst = rise end
						strips = strips + 1
					end
				end
			end
		end
	end
	local MAX_LIQUID_RISE_PX = 4
	ok(strips > 0, "the liquid was drawn (" .. strips .. " samples)")
	ok(worst <= MAX_LIQUID_RISE_PX + 0.01, ("liquid rose %.2f px above the button's bottom edge"):format(worst))
	T.clean(w)
end)

test("LivingReadability.MiniRide: the mini Ride previews in Settings and Quick Setup keep texts clear of motion", function()
	local W, w, env, r = loadWorld()
	local client = clientOf(env)
	local bad, seen = {}, {}
	r:slash("/wuber settings")
	T.settle(w)
	-- the previews live on This window (Pages.fxRow) and are made the first time their row shows: open that page
	W.UI.OpenSettings("window")
	T.settle(w)
	local minis = 0
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if s.otype == "Texture" and pathOf(s):find("skin_border_glow", 1, true) then minis = minis + 1 end
	end
	ok(minis >= 9, "a mini Ride preview per skin was built (" .. minis .. ")")
	-- by layout: no text of a preview card reaches into its animated canvas
	local labelled = 0
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if s.otype == "Texture" and pathOf(s):find("skin_border_glow", 1, true) and s.parent and S[s.parent].parent then
			local mini, card = s.parent, S[s.parent].parent
			local mr = H.rect(mini)
			for _, kid in ipairs(S[card].children or {}) do
				local ks = S[kid]
				if ks.otype == "FontString" and type(ks.text) == "string" and ks.text ~= "" then
					local lr = H.rect(kid)
					local ink = lr and E.inkOf(kid, lr)
					if ink and mr then
						labelled = labelled + 1
						local iw, ih = E.inter(ink, { l = mr.l - 2, b = mr.b - 2, r = mr.l + mr.w + 2, t = mr.b + mr.h + 2 })
						ok(iw <= 0 or ih <= 0, "the label '" .. ks.text .. "' stays out of its animated preview canvas")
					end
				end
			end
		end
	end
	ok(labelled >= 9, "every preview card has a label to check (" .. labelled .. ")")
	for _, id in ipairs(SKINS) do
		setSkin(W, id, false)
		local win = {}
		sampleWindow(w, client, 0, 1.2, 0.2, win)
		judge(win, "settings " .. id, bad, seen)
	end
	W.UI.QuickSetup.Open()
	T.settle(w)
	ok(W.UI.QuickSetup.IsShown(), "Quick Setup is open")
	for _, id in ipairs(SKINS) do
		setSkin(W, id, false)
		local win = {}
		sampleWindow(w, client, 0, 1.2, 0.2, win)
		judge(win, "quick setup " .. id, bad, seen)
	end
	W.UI.QuickSetup.Close()
	eq(#bad, 0, report(bad))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The showcase's own colours: every text against the opaque panel really drawn under it (the colours set on the
-- textures, not the palette), when the showcase starts and when the skin changes under it.
---------------------------------------------------------------------------

local function lum(c)
	local function ch(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * ch(c[1]) + 0.7152 * ch(c[2]) + 0.0722 * ch(c[3])
end
local function contrast(a, b)
	local x, y = lum(a), lum(b)
	if x < y then x, y = y, x end
	return (x + 0.05) / (y + 0.05)
end

local function inShowcase(obj, root)
	local p = obj
	while p do
		if p == root then return true end
		p = S[p].parent
	end
	return false
end

-- the colour a panel texture really draws: a colour fill's own, an art piece's tint
local function panelColour(tx)
	if tx.path == "color" and tx.color then return tx.color end
	return tx.vertex or { 1, 1, 1, 1 }
end

local function showcaseContrast(client, root, label, bad, counted)
	local sm = scan(client)
	for _, ft in ipairs(sm.texts) do
		if inShowcase(ft.obj, root) and ft.a > 0.9 then
			local under
			for _, tx in ipairs(sm.texs) do
				if not isFxPath(tx.path) and tx.a >= 0.99 * ft.a and E.above(ft.z, tx.z) and E.inside(ft.ink, tx.box, E.K.SLOP)
					and (not under or E.above(tx.z, under.z)) then
					under = tx
				end
			end
			if under then
				counted.n = counted.n + 1
				local tc = ft.color or { 1, 1, 1, 1 }
				local r = contrast(tc, panelColour(under))
				if r < 4.5 then
					bad[#bad + 1] = ("%s: '%s' (%.2f %.2f %.2f) on its panel %s (%.2f %.2f %.2f) %.2f < 4.5"):format(label, tostring(ft.text):sub(1, 20), tc[1], tc[2], tc[3], under.path:gsub("^.*[/\\]", ""), panelColour(under)[1], panelColour(under)[2], panelColour(under)[3], r)
				end
			else
				bad[#bad + 1] = label .. ": '" .. tostring(ft.text):sub(1, 20) .. "' has no opaque panel under it"
			end
		end
	end
end

test("LivingReadability.ShowcaseContrast: every showcase text has 4.5:1 against the panel under it, all skins, at start and on a live switch", function()
	local W, w, env = loadWorld()
	local TP = W.UI.ThemePicker
	local client = clientOf(env)
	local bad, counted = {}, { n = 0 }
	for _, cb in ipairs({ false, true }) do
		-- 1. the showcase starts under the skin
		for _, id in ipairs(SKINS) do
			setSkin(W, id, cb)
			TP.RunTest()
			local root = env.WuberThemeTestFrame
			local label = id .. (cb and " (cb)" or "")
			w:advance(0.1)
			showcaseContrast(client, root, label .. " start", bad, counted)
			w:advance(8.6) -- Driver accept has settled: the rolling number shows
			showcaseContrast(client, root, label .. " 8s", bad, counted)
			TP.StopTest()
		end
		-- 2. the skin changes while it runs
		setSkin(W, SKINS[1], cb)
		TP.RunTest()
		w:advance(8.8)
		for _, id in ipairs(SKINS) do
			setSkin(W, id, cb)
			w:advance(0.1)
			showcaseContrast(client, env.WuberThemeTestFrame, id .. (cb and " (cb)" or "") .. " live", bad, counted)
		end
		TP.StopTest()
	end
	ok(counted.n > 100, "showcase texts were measured (" .. counted.n .. ")")
	eq(#bad, 0, report(bad))
	T.clean(w)
end)


test("LivingReadability.ParticleLayer: an attached particle layer, ambient and burst, never draws over a text on its host", function()
	local W, w, env = loadWorld({ particleIntensity = "high" })
	local LP = W.LivingParticles
	local TH = W.Theme
	local client = clientOf(env)
	local bad, seen, compared = {}, {}, 0
	-- (2.9.1) solid: a particle layer is attached only on the showcase's stage, on its solid card (see buildFixture)
	local card = TH.Card(env.UIParent, 260, 120, { colour = "panel", radius = 16, border = "accent", shadow = true, solid = true })
	card:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	card:SetFrameStrata("DIALOG")
	card:SetFrameLevel(60)
	local layer = LP.Attach(card, {}) -- attached first, the texts come after, as screens are built
	local title = TH.Text(card, "heading", "white", "CENTER", "bold")
	title:SetPoint("CENTER", card, "CENTER", 0, 12)
	title:SetText("Driver accepted")
	local sub = TH.Text(card, "sub", "muted", "CENTER", "regular")
	sub:SetPoint("TOP", title, "BOTTOM", 0, -6)
	sub:SetText("On the way to you")
	ok(layer ~= nil, "the layer attached")
	for _, id in ipairs(SKINS) do
		setSkin(W, id, false)
		LP.SetSkin(layer, id)
		local win = {}
		for i = 1, 8 do
			if i == 2 then LP.Burst(layer, "coin", 16, 130, 60) end
			win[#win + 1] = scan(client)
			w:advance(0.15)
		end
		compared = compared + judge(win, id, bad, seen)
	end
	ok(compared > 0, "particles passed the card's texts (" .. compared .. ")")
	eq(#bad, 0, report(bad))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Pictures: with WUBER_SHOTS_DIR set, this writes the showcase's scenes during each Big Moment for every skin as
-- plain data files that tools/living-shots.py turns into PNGs. Without it the test only checks the run goes through.
---------------------------------------------------------------------------

local function enc(v)
	local t = type(v)
	if t == "number" then return ("%.4f"):format(v) end
	if t == "boolean" then return tostring(v) end
	if t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c) return ("\\u%04x"):format(c:byte()) end) .. '"'
	end
	if t == "table" then
		local out = {}
		if #v > 0 or next(v) == nil then
			for i = 1, #v do out[i] = enc(v[i]) end
			return "[" .. table.concat(out, ",") .. "]"
		end
		for k, x in pairs(v) do out[#out + 1] = enc(tostring(k)) .. ":" .. enc(x) end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return "null"
end

test("LivingReadability.Shots: the showcase scenes of every Big Moment are written out for the picture tool", function()
	local dir = os.getenv("WUBER_SHOTS_DIR")
	local W, w, env = loadWorld()
	local TP = W.UI.ThemePicker
	local client = clientOf(env)
	local MOMENT_AT = { { "driver_accept", 8.2 }, { "ready_flash", 12.15 }, { "paid_burst", 12.35 } }
	local written = 0
	for _, id in ipairs(SKINS) do
		if dir == nil and id ~= SKINS[1] then break end
		setSkin(W, id, false)
		TP.RunTest()
		local clock = 0
		for _, mo in ipairs(MOMENT_AT) do
			w:advance(mo[2] - clock)
			clock = mo[2]
			local sm = scan(client)
			local card = env.WuberThemeTestFrame
			local cr = card and H.rect(card)
			ok(cr ~= nil, "the showcase frame has a box")
			if dir and cr then
				local items = {}
				for _, tx in ipairs(sm.texs) do
					local b = tx.box
					if b.r > cr.l - 40 and b.l < cr.l + cr.w + 40 and b.t > cr.b - 40 and b.b < cr.b + cr.h + 40 then
						items[#items + 1] = { k = "tex", z = tx.z, box = { b.l, b.b, b.r, b.t }, a = tx.a, path = tx.path,
							color = tx.color, vertex = tx.vertex, blend = tx.blend, coord = tx.coord, rot = tx.rot }
					end
				end
				for _, ft in ipairs(sm.texts) do
					local b = ft.ink
					if b.r > cr.l - 40 and b.l < cr.l + cr.w + 40 and b.t > cr.b - 40 and b.b < cr.b + cr.h + 40 then
						local fs, rr = S[ft.obj], ft.rect
						items[#items + 1] = { k = "text", z = ft.z, box = { b.l, b.b, b.r, b.t }, a = ft.a, text = ft.text,
							color = ft.color, size = ft.size, font = fs.font and fs.font.path, justify = ft.justify or "CENTER",
							justifyV = fs.justifyV or "MIDDLE", wrap = fs.wrap ~= false and (fs.w ~= nil or #(fs.points or {}) >= 2), scale = H.effScale(ft.obj),
							rect = rr and { rr.l, rr.b, rr.l + rr.w, rr.b + rr.h } or nil }
					end
				end
				local fh = assert(io.open(dir .. "/" .. id .. "__" .. mo[1] .. ".json", "w"))
				fh:write(enc({ skin = id, moment = mo[1], t = mo[2], crop = { cr.l - 24, cr.b - 24, cr.l + cr.w + 24, cr.b + cr.h + 24 }, items = items,
					win = { cr.l, cr.b, cr.l + cr.w, cr.b + cr.h } }))
				fh:close()
				written = written + 1
			end
		end
		TP.StopTest()
	end
	ok(dir == nil or written == #SKINS * #MOMENT_AT, "scenes written: " .. written)
	T.clean(w)
end)
