-- Living themes keep Wuber's phone (2.9.0, the maintainer: "please tell me it will still look like an iphone").
-- Every look draws the same handset as the default: the same rounded body and corners, bezel, status bar, island,
-- home bar and window boxes. A living skin draws nothing outside the handset's outline (19 Dec, the maintainer:
-- "The edge of the phone needs to be crisp. It needs to look like the edge of a phone."): no glow, halo or box round
-- the phone, no painted rim against the bezel; its art lies inside the screen, under the bezel.
-- The painted look shows on the real screens (Home, Drive, Settings), not only in the Settings previews.
-- With WUBER_SHOTS_DIR set it also writes each look's whole phone as a scene for tools/living-shots.py.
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

local function open(opts)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	c.W.Theme.PICTURES = nil -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell
	T.settle(w)
	local W = c.W
	W.db.reduceMotion = false
	W.db.particleIntensity = (opts and opts.intensity) or "medium"
	W.UI.Toggle(true)
	w:advance(2)
	return W, w, c
end

local function look(W, w, id)
	W.Theme.SetTheme(id)
	w:advance(0.5)
end

local function shown(obj)
	local okv, v = pcall(obj.IsVisible, obj)
	return okv and v == true
end

local function owner(obj)
	local s = S[obj]
	if s.kind == "frame" then return obj end
	return s.parent
end

local function r4(r) return ("%.1f,%.1f,%.1f,%.1f"):format(r.l, r.b, r.w, r.h) end
local function toBox(r) return { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h } end

-- The handset's geometry: every box a player sees as "the phone".
local function geometry(W)
	local ui = W.Mod("UI.Kit").ui
	local ph, win = ui.phone, W.UI.state.win
	local g = { phone = r4(H.rect(ph)), win = r4(H.rect(win)), status = r4(H.rect(ph.status)), island = r4(H.rect(ph.island)),
		home = r4(H.rect(ph.home)), bezelLevel = ph.bezel:GetFrameLevel() - win:GetFrameLevel() }
	for k, p in pairs(ph.ring.parts) do
		g["ring" .. k] = r4(H.rect(p)) .. (shown(p) and "|shown" or "|hidden") .. "|" .. tostring(S[p].texture)
	end
	return g
end

local function skinArt(obj)
	local p = S[obj].texture
	return type(p) == "string" and p:lower():find("[/\\]skins[/\\]") ~= nil
end

test("living phone: every look keeps the default handset's exact shape (body, corners, bezel, status bar, island, home bar)", function()
	local W, w = open()
	look(W, w, "classic")
	local base = geometry(W)
	ok(base.ringTL:find("|shown", 1, true) ~= nil, "the default bezel's corner is drawn")
	for _, id in ipairs(SKINS) do
		look(W, w, id)
		eq(W.Theme.activeTheme, id, id .. " applied")
		local g = geometry(W)
		for k, v in pairs(base) do eq(g[k], v, id .. ": " .. k .. " is the default phone's") end
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- every shown texture of the window (the handset and everything on it) that reaches past the handset's outline
local function outside(W, c, pr)
	local win = W.UI.state.win
	local list = {}
	for _, obj in ipairs(S[c.env.UIParent].client.widgets) do
		local s = S[obj]
		if s.otype == "Texture" and shown(obj) then
			local p, mine = owner(obj), false
			while p do if p == win then mine = true break end p = S[p].parent end
			local r = mine and H.rect(obj)
			if r and r.w > 0 and r.h > 0 and (r.l < pr.l - 0.5 or r.l + r.w > pr.l + pr.w + 0.5 or r.b < pr.b - 0.5 or r.b + r.h > pr.b + pr.h + 0.5) then
				list[obj] = r4(r) .. "|" .. tostring(s.texture)
			end
		end
	end
	return list
end

test("living phone: no skin draws anything outside the handset's outline (no glow, no halo, no rim), any time, Reduce motion or not", function()
	local W, w, c = open()
	local ui = W.Mod("UI.Kit").ui
	local ph, win = ui.phone, W.UI.state.win
	ok(win.wuberPhoneArt == nil and ph.art == nil, "the default look makes no painted look at all")
	look(W, w, "classic")
	local pr = H.rect(ph)
	-- the default phone: only its own drop shadow, faint aura and side keys reach past the outline
	local base = outside(W, c, pr)
	local aura = {}
	for _, p in pairs(win.aura.parts) do aura[p] = true end
	local nBase = 0
	for _ in pairs(base) do nBase = nBase + 1 end
	ok(nBase > 0, "the default phone's shadow is seen past the outline (the check sees outside textures)")
	local bezelLvl = ph.bezel:GetFrameLevel()
	local wr = H.rect(win)
	local checked = 0
	for _, id in ipairs(SKINS) do
		look(W, w, id)
		ok(win.wuberPhoneArt ~= nil and ph.art == win.wuberPhoneArt, id .. ": the painted look is attached to the real phone")
		for _, reduce in ipairs({ false, true }) do
			W.db.reduceMotion = reduce
			W.FX.Motion.Refresh()
			for _, tab in ipairs({ "Ride", "Drive" }) do
				pcall(W.UI.SelectTab, tab)
				for _, dt in ipairs({ 0.05, 0.37, 1.1, 2.6 }) do
					w:advance(dt)
					checked = checked + 1
					for obj, desc in pairs(outside(W, c, pr)) do
						ok(base[obj] == desc and not aura[obj], id .. (reduce and " (reduce motion)" or "") .. " " .. tab .. ": drawn outside the phone: " .. desc)
					end
					-- the skin's own art: inside the screen and under the bezel
					local wbox = toBox(wr)
					for _, obj in ipairs(S[c.env.UIParent].client.widgets) do
						local s = S[obj]
						if s.otype == "Texture" and shown(obj) and skinArt(obj) then
							local o = owner(obj)
							local r = H.rect(obj)
							if r and r.w > 0 and r.h > 0 then
								ok(E.inside(toBox(r), wbox, E.K.SLOP),
									id .. ": skin art " .. tostring(s.texture) .. " stays inside the screen (" .. r4(r) .. ")")
								ok(o:GetFrameLevel() < bezelLvl, id .. ": skin art lies under the bezel")
							end
						end
					end
				end
			end
		end
		W.db.reduceMotion = false
		for p in pairs(aura) do ok(not shown(p), id .. ": the coloured aura round the phone is off") end
		-- (2.9.0 polish) the 2 px living edge: inside the screen on both sides, in the BACKGROUND layer, under the bezel
		local art = win.wuberPhoneArt
		ok(type(art.edgeL) == "table" and #art.edgeL >= 3 and type(art.edgeR) == "table" and #art.edgeR >= 3,
			id .. ": multi-segment living inner edge on both sides")
		local wbox = toBox(wr)
		for s = 1, #art.edgeL do
			ok(shown(art.edgeL[s]) and shown(art.edgeR[s]), id .. ": living edge segment " .. s .. " shown")
			local rl, rr = H.rect(art.edgeL[s]), H.rect(art.edgeR[s])
			ok(E.inside(toBox(rl), wbox, E.K.SLOP) and rl.l <= wr.l + E.K.SLOP, id .. ": left edge inside the screen")
			ok(E.inside(toBox(rr), wbox, E.K.SLOP) and rr.l + rr.w >= wr.l + wr.w - E.K.SLOP, id .. ": right edge inside the screen")
			ok(S[art.edgeL[s]].layer == "BACKGROUND", id .. ": left edge in the BACKGROUND layer")
		end
		ok(art.holder:GetFrameLevel() < bezelLvl, id .. ": the living edge holder is under the bezel")
	end
	ok(checked == #SKINS * 16, "every skin checked at every step (" .. checked .. ")")
	look(W, w, "classic")
	for p in pairs(aura) do ok(shown(p), "back to the default: its own faint aura is back") end
	ok(not shown(win.wuberPhoneArt.rimL) and not shown(win.wuberPhoneArt.rimR), "back to the default: the living inner edge is gone")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- The theme's own screen colour (no art) keeps the handset's rounded corners: no square fill reaches the corners
-- of the screen, just inside the bezel (before 2.9.0 a skin's flat fill showed as square corners round the phone).
test("living phone: a skin's screen colour is rounded like the default screen art, never a square fill in the corners", function()
	local W, w, c = open()
	local ui = W.Mod("UI.Kit").ui
	local ph, win = ui.phone, W.UI.state.win
	local client = S[c.env.UIParent].client
	local pr = H.rect(ph)
	local k = pr.w / W.UI.PHONE.w
	local inset = (W.UI.PHONE.bezel + 2) * k
	local corners = {
		{ pr.l + inset, pr.b + pr.h - inset }, { pr.l + pr.w - inset, pr.b + pr.h - inset },
		{ pr.l + inset, pr.b + inset }, { pr.l + pr.w - inset, pr.b + inset },
	}
	for _, id in ipairs(SKINS) do
		look(W, w, id)
		local bad = {}
		for _, obj in ipairs(client.widgets) do
			local s = S[obj]
			if s.otype == "Texture" and shown(obj) and owner(obj) == win and (s.texture == nil or s.texture == "color" or s.color ~= nil) then
				local r = H.rect(obj)
				for _, pt in ipairs(corners) do
					if r and pt[1] >= r.l and pt[1] <= r.l + r.w and pt[2] >= r.b and pt[2] <= r.b + r.h then bad[#bad + 1] = r4(r) end
				end
			end
		end
		eq(#bad, 0, id .. ": square fills in the handset's corners: " .. table.concat(bad, "; "))
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- Texts on Home, Drive and Settings never touch the rim (it lies in the page margin).
test("living phone: no text on Home, Drive or Settings sits on or under the painted rim, every skin", function()
	local W, w, c = open()
	local win = W.UI.state.win
	look(W, w, SKINS[1])
	local art = win.wuberPhoneArt
	local client = S[c.env.UIParent].client
	local bad = {}
	local pages = {
		{ "Home", function() W.UI.SelectTab("Ride") end },
		{ "Drive", function() W.UI.SelectTab("Drive") end },
		{ "Settings", function() W.UI.OpenSettings() end },
	}
	for _, id in ipairs(SKINS) do
		look(W, w, id)
		for _, pg in ipairs(pages) do
			pcall(pg[2])
			w:advance(1)
			local rims = { H.rect(art.rimL), H.rect(art.rimR) }
			for _, obj in ipairs(client.widgets) do
				local s = S[obj]
				if s.otype == "FontString" and type(s.text) == "string" and s.text ~= "" and shown(obj) and obj:GetEffectiveAlpha() > 0.05 then
					local r = H.rect(obj)
					local ink = r and E.inkOf(obj, r)
					if ink then
						for _, rr in ipairs(rims) do
							if ink.l < rr.l + rr.w and ink.r > rr.l and ink.b < rr.b + rr.h and ink.t > rr.b then
								bad[#bad + 1] = id .. "/" .. pg[1] .. ": " .. s.text
							end
						end
					end
				end
			end
			if pg[1] == "Settings" and W.UI.CloseSettings then pcall(W.UI.CloseSettings) w:advance(0.5) end
		end
	end
	eq(#bad, 0, #bad .. " texts on the rim: " .. table.concat(bad, "; ", 1, math.min(#bad, 8)))
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("living phone: the living inner edge rises over time, and Intensity Off or Reduce motion keep it still", function()
	local W, w = open()
	look(W, w, "frost")
	local art = W.UI.state.win.wuberPhoneArt
	local seen = {}
	for _ = 1, 20 do
		w:advance(0.1)
		seen[("%.3f"):format(art.lastPhase or 0)] = true
	end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	ok(n > 3, "Medium: the living inner edge phase rises over time (" .. n .. " values)")
	for _, how in ipairs({ "off", "reduce" }) do
		if how == "off" then W.db.particleIntensity = "off" else W.db.particleIntensity = "medium" W.db.reduceMotion = true end
		W.FX.Motion.Refresh()
		w:advance(0.2)
		local p0 = art.lastPhase or 0
		local moved = false
		for _ = 1, 30 do
			w:advance(0.1)
			if math.abs((art.lastPhase or 0) - p0) > 1e-6 then moved = true end
		end
		ok(not moved, how .. ": the living inner edge is still")
		ok(shown(art.edgeL[1]) and shown(art.edgeR[1]), how .. ": still drawn, just not moving")
		W.db.reduceMotion = false
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("living phone: bottom tab bar is one solid strip with equal-width tabs, no per-tab boxes (the clean bar)", function()
	local W, w = open()
	local ui = W.Mod("UI.Kit").ui
	local bar = ui.tabbar
	for _, id in ipairs({ "classic", "arcane_plasma", "daylight_deluxe" }) do
		look(W, w, id)
		ok(shown(bar.fill) and shown(bar.line), id .. ": solid strip and top hairline shown")
		local widths = {}
		for _, tab in ipairs(ui.tabs) do
			if tab.button and shown(tab.button) then
				widths[#widths + 1] = tab.button:GetWidth()
				-- no per-tab rounded chip textures behind tab buttons
				local regs = { tab.button:GetRegions() }
				local bgTex = 0
				for _, rg in ipairs(regs) do
					local st = S[rg]
					if st and st.otype == "Texture" and st.layer == "BACKGROUND" and shown(rg) then bgTex = bgTex + 1 end
				end
				eq(bgTex, 0, id .. "/" .. tab.name .. ": no per-tab box textures")
			end
		end
		ok(#widths >= 2, id .. ": multiple tabs shown")
		for i = 2, #widths do
			ok(math.abs(widths[i] - widths[1]) <= E.K.SLOP, id .. ": equal tab widths (" .. widths[i] .. " vs " .. widths[1] .. ")")
		end
	end
	ok(bar.wuberTabUnderline == nil, "the clean bar has no underline or other switchable extra")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("living phone: header art has top/bottom fade scrims, and Drive's welcome, which has none, keeps its text wrapped & aligned", function()
	local W, w, c = open()
	local win = W.UI.state.win
	local wr = H.rect(win)
	-- (3.0.0) no page has painted header art any more; what a page of a feature would get is looked at on a head of the test's own
	local head = c.env.CreateFrame("Frame", nil, win)
	head:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
	head:SetSize(300, 200)
	W.FX.Motion.ArtSpot("test_head", head, { band = "top", pockets = 2, gap = 14 })
	look(W, w, "arcane_plasma")
	-- Check header art spots have fade scrims
	local checked = 0
	for _, sp in ipairs(W.FX.Motion.artSpots or {}) do
		-- (3.0.0: Ride home has no header art any more, but a light in its corner: tests/v3_home/behind_test.lua)
		ok(sp.name ~= "home_map", "Ride home has no header art; if it comes back, its scrims are looked at here")
		-- (3.0.0: nor has Drive's welcome: its logo stands too high for any, and an empty place was looked through twice a second)
		ok(sp.name ~= "drive_head", "Drive's welcome has no header art; if it comes back, it needs 42 units over the logo")
		if sp.name == "test_head" then
			ok(sp.fadeTop ~= nil and sp.fadeBot ~= nil, sp.name .. ": has top & bottom fade scrims")
			ok(sp.fadeTop:IsShown() and sp.fadeBot:IsShown(), sp.name .. ": and shows them")
			checked = checked + 1
		end
	end
	eq(checked, 1, "a header's art was looked at")
	-- Check Drive welcome layout
	pcall(W.UI.SelectTab, "Drive")
	w:advance(0.5)
	local driveBody = W.UI.GetTab("Drive")
	ok(driveBody ~= nil and shown(driveBody), "Drive tab shown")
	-- Verify all visible FontStrings on Drive stay strictly inside win bounds and are not truncated
	local wbox = toBox(wr)
	local client = S[W.UI.state.win:GetParent()].client
	for _, obj in ipairs(client.widgets) do
		local st = S[obj]
		if st.otype == "FontString" and type(st.text) == "string" and st.text ~= "" and shown(obj) then
			local p, inDrive = st.parent, false
			while p do if p == driveBody then inDrive = true break end p = S[p].parent end
			if inDrive then
				local r = H.rect(obj)
				ok(E.inside(toBox(r), wbox, E.K.SLOP),
					"Drive text stays inside screen: " .. st.text .. " (" .. r4(r) .. " vs " .. r4(wr) .. ")")
				ok(obj.IsTruncated == nil or obj:IsTruncated() ~= true,
					"Drive text is not truncated: " .. st.text)
			end
		end
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- Pictures: with WUBER_SHOTS_DIR set, the whole phone (Home) in the default look and every skin, for tools/living-shots.py.
local function enc(v)
	local t = type(v)
	if t == "number" then return ("%.4f"):format(v) end
	if t == "boolean" then return tostring(v) end
	if t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(ch) return ("\\u%04x"):format(ch:byte()) end) .. '"'
	end
	if t == "table" then
		local o = {}
		if #v > 0 or next(v) == nil then
			for i = 1, #v do o[i] = enc(v[i]) end
			return "[" .. table.concat(o, ",") .. "]"
		end
		for k, x in pairs(v) do o[#o + 1] = enc(tostring(k)) .. ":" .. enc(x) end
		return "{" .. table.concat(o, ",") .. "}"
	end
	return "null"
end

-- one picture of the whole phone as it is drawn now (a scene for tools/living-shots.py)
local function phoneScene(W, client, ph, pr, id)
	local order = {}
	for i, o in ipairs(client.widgets) do order[o] = i end
	local items = {}
	local crop = { pr.l - 30, pr.b - 30, pr.l + pr.w + 30, pr.b + pr.h + 30 }
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if shown(obj) and (s.otype == "Texture" or (s.otype == "FontString" and type(s.text) == "string" and s.text ~= "")) then
			local r = H.rect(obj)
			if r and r.w > 0 and r.h > 0 and r.l < crop[3] and r.l + r.w > crop[1] and r.b < crop[4] and r.b + r.h > crop[2] then
				local f = owner(obj)
				local z = { STRATA[f:GetFrameStrata()] or 3, f:GetFrameLevel(), order[f] or 0, LAYER[s.layer or "ARTWORK"] or 3, s.sublevel or 0, order[obj] or 0 }
				local a = E.effAlpha(obj)
				if s.otype == "Texture" then
					if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
					if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
					items[#items + 1] = { k = "tex", z = z, box = { r.l, r.b, r.l + r.w, r.b + r.h }, a = a,
						path = type(s.texture) == "string" and s.texture or "", color = s.color, vertex = s.vertex,
						blend = s.blend, coord = s.texCoord, rot = tonumber(s.rotation) or 0,
						-- (Google's polish) the gradient's direction and its alpha: the living edge's corner caps and the art's fade
						-- scrims are alpha gradients, some of them horizontal
						gradDir = type(s.gradient) == "table" and s.gradient[1] or nil,
						grad = (type(s.gradient) == "table" and (s.gradient[1] == "VERTICAL" or s.gradient[1] == "HORIZONTAL")) and {
							{ s.gradient[2].r, s.gradient[2].g, s.gradient[2].b, s.gradient[2].a or 1 },
							{ s.gradient[3].r, s.gradient[3].g, s.gradient[3].b, s.gradient[3].a or 1 } } or nil }
				else
					local ink = E.inkOf(obj, r) or { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }
					-- rect, justify and wrap too: the fake game's ink is one line (no font metrics here), so the picture tool
					-- wraps the words in the label's own box and places each line by its justify, as the game does
					items[#items + 1] = { k = "text", z = z, box = { ink.l, ink.b, ink.r, ink.t }, a = obj:GetEffectiveAlpha(),
						text = s.text, color = s.textColor, size = s.font and s.font.size, font = s.font and s.font.path,
						rect = { r.l, r.b, r.l + r.w, r.b + r.h }, justify = s.justifyH or "CENTER", justifyV = s.justifyV or "MIDDLE",
						wrap = s.wrap ~= false and (s.w ~= nil or #(s.points or {}) >= 2), scale = H.effScale(obj) }
				end
			end
		end
	end
	local wr = H.rect(W.UI.state.win)
	return { skin = id, crop = crop, items = items, win = wr and { wr.l, wr.b, wr.l + wr.w, wr.b + wr.h } or nil }
end

test("living phone: shots of the whole phone in every look are written for the picture tool", function()
	local dir = os.getenv("WUBER_SHOTS_DIR")
	local W, w, c = open()
	local client = S[c.env.UIParent].client
	local ph = W.Mod("UI.Kit").ui.phone
	local written = 0
	local looks = { "classic" }
	for _, id in ipairs(SKINS) do looks[#looks + 1] = id end
	for _, id in ipairs(looks) do
		if dir == nil and id ~= "classic" then break end
		look(W, w, id)
		for _, tab in ipairs({ "Ride", "Drive" }) do
		pcall(W.UI.SelectTab, tab)
		w:advance(1)
		local pr = H.rect(ph)
		ok(pr ~= nil, "the handset has a box")
		if dir and pr then
			local fh = assert(io.open(dir .. "/phone" .. (tab == "Drive" and "_drive" or "") .. "__" .. id .. ".json", "w"))
			fh:write(enc(phoneScene(W, client, ph, pr, id)))
			fh:close()
			written = written + 1
		end
		end
	end
	ok(dir == nil or written == #looks * 2, "scenes written: " .. written)
	T.clean(w)
end)

-- Moving pictures (the maintainer wants to see the looks' motion on his phone): with WUBER_ANIM_DIR set, each look's
-- whole phone (Ride and Drive) is written frame by frame while the fake game's clock steps the real motion code
-- (FX/Living/Motion.lua, Particles.lua) at 60 game frames a second, one scene every 1/20 s, Reduce motion off,
-- Intensity medium (the default), for one turn of the living edge (4 s for the default look, which has no motion); then still.json
-- with Reduce motion on. Without WUBER_ANIM_DIR it only checks the clock can be stepped that finely.
test("living phone: animation frames of every look are written for the picture tool", function()
	local dir = os.getenv("WUBER_ANIM_DIR")
	local W, w, c = open()
	local client = S[c.env.UIParent].client
	local ph = W.Mod("UI.Kit").ui.phone
	local FPS = tonumber(os.getenv("WUBER_ANIM_FPS")) or 20 -- (WUBER_ANIM_FPS: scenes a second, e.g. 30 for a smooth side-by-side)
	w.frameStep = 1 / 60
	local only = os.getenv("WUBER_ANIM_ONLY")
	local looks = { "classic" }
	for _, id in ipairs(SKINS) do looks[#looks + 1] = id end
	local written = 0
	for _, id in ipairs(looks) do
		if dir == nil and id ~= "classic" then break end
		if not only or only == id then
			look(W, w, id)
			local skins = W.Theme and W.Theme.Skins
			local def = skins and skins.Get and skins.Get(id)
			local speed = type(def) == "table" and tonumber(def.borderSpeed) or nil
			-- Two things move on the phone: the living edge (one turn = 4 segments at 0.45 * borderSpeed a second, Motion.lua
			-- 12b) and the art's flipbook pockets (16 frames at the Intensity's 10 a second, crossfaded since 2.9.1). The loop
			-- is one turn of the edge, so its smooth colour flow joins; where the pockets' flipbook stands at the join shows
			-- as one small jump.
			local secs = (speed and speed > 0) and 4 / (0.45 * speed) or 4
			local n = math.floor(secs * FPS + 0.5)
			for _, tab in ipairs({ "Ride", "Drive" }) do
				W.db.reduceMotion = false
				pcall(W.UI.SelectTab, tab)
				w:advance(2)
				local name = "phone" .. (tab == "Drive" and "_drive" or "") .. "__" .. id
				local pr = H.rect(ph)
				ok(pr ~= nil, "the handset has a box")
				if dir and pr then
					os.execute('mkdir "' .. (dir .. "/" .. name):gsub("/", "\\") .. '" 2>nul')
					for f = 0, n - 1 do
						if f > 0 then w:advance(1 / FPS) end
						local fh = assert(io.open(("%s/%s/f%04d.json"):format(dir, name, f), "w"))
						local sc = phoneScene(W, client, ph, pr, id)
						sc.t, sc.fps, sc.loop = w.time, FPS, secs
						fh:write(enc(sc))
						fh:close()
					end
					W.db.reduceMotion = true
					if W.Fire then W.Fire("SETTINGS", "reduceMotion") end
					w:advance(1)
					local fh = assert(io.open(("%s/%s/still.json"):format(dir, name), "w"))
					fh:write(enc(phoneScene(W, client, ph, pr, id)))
					fh:close()
					W.db.reduceMotion = false
					if W.Fire then W.Fire("SETTINGS", "reduceMotion") end
					written = written + 1
				end
			end
		end
	end
	ok(dir == nil or written >= 2, "animations written: " .. written)
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
