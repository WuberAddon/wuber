-- Living themes keep Wuber's phone (2.9.0, the maintainer: "please tell me it will still look like an iphone").
-- Every look draws the same handset as the default: the same rounded body and corners, bezel, status bar, island,
-- home bar and window boxes. A living skin may only add (1) a glow behind the handset in the phone's own rounded
-- shape and (2) a painted rim inside the bezel, in the screen's empty side margins; the bezel is drawn over both,
-- no skin art reaches past the handset's outline except that rounded glow, and no text sits on or under the rim.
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

test("living phone: the painted art is a rounded glow behind and a rim inside the bezel, under the bezel, never past the outline", function()
	local W, w, c = open()
	local ui = W.Mod("UI.Kit").ui
	local ph, win = ui.phone, W.UI.state.win
	local M = W.FX.Motion
	ok(win.wuberPhoneArt == nil and ph.art == nil, "the default look makes no painted look at all")
	look(W, w, SKINS[1])
	local art = win.wuberPhoneArt
	ok(art ~= nil and ph.art == art, "the first living skin attaches the painted look to the real phone")
	local bezelLvl = ph.bezel:GetFrameLevel()
	local pr, wr = H.rect(ph), H.rect(win)
	-- (rects are in screen units: the window's scale applies to the glow's reach too)
	local out = M.PHONE_GLOW_OUT * pr.w / W.UI.PHONE.w
	look(W, w, "classic")
	ok(not shown(art.rimL) and not shown(art.rimR), "default: no rim")
	for i = 1, #art.glowParts do ok(not shown(art.glowParts[i]), "default: no glow") end
	for _, id in ipairs(SKINS) do
		look(W, w, id)
		ok(shown(art.rimL) and shown(art.rimR), id .. ": the rim shows on the real phone")
		ok(skinArt(art.rimL) and S[art.rimL].texture:find("frame_", 1, true) ~= nil, id .. ": the rim is the skin's painted frame edge")
		local nGlow = 0
		for i = 1, #art.glowParts do
			local p = art.glowParts[i]
			if shown(p) then nGlow = nGlow + 1 end
			ok(tostring(S[p].texture):find("edge", 1, true) ~= nil, id .. ": the glow is the phone-shaped edge art, not a square frame")
			local r = H.rect(p)
			ok(r.l >= pr.l - out - 0.5 and r.l + r.w <= pr.l + pr.w + out + 0.5 and r.b >= pr.b - out - 0.5 and r.b + r.h <= pr.b + pr.h + out + 0.5,
				id .. ": the glow stays within " .. out .. " px of the handset (" .. r4(r) .. " vs " .. r4(pr) .. ")")
		end
		eq(nGlow, 8, id .. ": the glow's eight edge pieces show (its middle stays empty)")
		-- every skin texture drawn for the window: inside the screen (so inside the bezel) and under the bezel
		for _, obj in ipairs(c.env and S[c.env.UIParent].client.widgets or {}) do
			local s = S[obj]
			if s.otype == "Texture" and shown(obj) and skinArt(obj) then
				local o = owner(obj)
				local mine, p = false, o
				while p do if p == win then mine = true break end p = S[p].parent end
				if mine then
					local r = H.rect(obj)
					ok(r.l >= wr.l - 0.5 and r.l + r.w <= wr.l + wr.w + 0.5 and r.b >= wr.b - 0.5 and r.b + r.h <= wr.b + wr.h + 0.5,
						id .. ": skin art " .. tostring(s.texture) .. " stays inside the screen")
					ok(o:GetFrameLevel() < bezelLvl, id .. ": skin art lies under the bezel")
				end
			end
		end
		ok(S[art.rimL].layer == "BACKGROUND" and art.holder:GetFrameLevel() < bezelLvl, id .. ": the rim is under the bezel")
		local rl = H.rect(art.rimL)
		eq(rl.l, wr.l, id .. ": the rim starts at the bezel's inner edge")
		ok(rl.w <= W.Mod("UI.Kit").PAD / 2 * wr.w / W.Mod("UI.Kit").WIN_W + 0.01, id .. ": the rim is narrower than half the page margin")
	end
	look(W, w, "classic")
	ok(not shown(art.rimL) and not shown(art.rimR), "back to the default: the rim is gone")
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

test("living phone: the glow breathes on the real phone, and Intensity Off or Reduce motion keep it still", function()
	local W, w = open()
	look(W, w, "frost")
	local art = W.UI.state.win.wuberPhoneArt
	local seen = {}
	for _ = 1, 20 do
		w:advance(0.1)
		seen[("%.3f"):format(art.glowParts[1]:GetAlpha())] = true
	end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	ok(n > 3, "Medium: the glow's alpha moves (" .. n .. " values)")
	for _, how in ipairs({ "off", "reduce" }) do
		if how == "off" then W.db.particleIntensity = "off" else W.db.particleIntensity = "medium" W.db.reduceMotion = true end
		W.FX.Motion.Refresh()
		w:advance(0.2)
		local a0 = art.glowParts[1]:GetAlpha()
		local moved = false
		for _ = 1, 30 do
			w:advance(0.1)
			if math.abs(art.glowParts[1]:GetAlpha() - a0) > 1e-6 then moved = true end
		end
		ok(not moved, how .. ": the glow is still")
		ok(a0 > 0, how .. ": still drawn, just not moving")
		W.db.reduceMotion = false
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
								grad = (type(s.gradient) == "table" and s.gradient[1] == "VERTICAL") and {
									{ s.gradient[2].r, s.gradient[2].g, s.gradient[2].b }, { s.gradient[3].r, s.gradient[3].g, s.gradient[3].b } } or nil }
						else
							local ink = E.inkOf(obj, r) or { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }
							items[#items + 1] = { k = "text", z = z, box = { ink.l, ink.b, ink.r, ink.t }, a = obj:GetEffectiveAlpha(),
								text = s.text, color = s.textColor, size = s.font and s.font.size }
						end
					end
				end
			end
			local fh = assert(io.open(dir .. "/phone" .. (tab == "Drive" and "_drive" or "") .. "__" .. id .. ".json", "w"))
			fh:write(enc({ skin = id, crop = crop, items = items }))
			fh:close()
			written = written + 1
		end
		end
	end
	ok(dir == nil or written == #looks * 2, "scenes written: " .. written)
	T.clean(w)
end)
