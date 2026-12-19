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
					for _, obj in ipairs(S[c.env.UIParent].client.widgets) do
						local s = S[obj]
						if s.otype == "Texture" and shown(obj) and skinArt(obj) then
							local o = owner(obj)
							local r = H.rect(obj)
							if r and r.w > 0 and r.h > 0 then
								ok(r.l >= wr.l - 0.5 and r.l + r.w <= wr.l + wr.w + 0.5 and r.b >= wr.b - 0.5 and r.b + r.h <= wr.b + wr.h + 0.5,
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
	end
	ok(checked == #SKINS * 16, "every skin checked at every step (" .. checked .. ")")
	look(W, w, "classic")
	for p in pairs(aura) do ok(shown(p), "back to the default: its own faint aura is back") end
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
			local fh = assert(io.open(dir .. "/phone" .. (tab == "Drive" and "_drive" or "") .. "__" .. id .. ".json", "w"))
			local wr = H.rect(W.UI.state.win)
			fh:write(enc({ skin = id, crop = crop, items = items, win = wr and { wr.l, wr.b, wr.l + wr.w, wr.b + wr.h } or nil }))
			fh:close()
			written = written + 1
		end
		end
	end
	ok(dir == nil or written == #looks * 2, "scenes written: " .. written)
	T.clean(w)
end)
