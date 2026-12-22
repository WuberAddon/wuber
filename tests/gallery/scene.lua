-- The gallery's drawing list: everything the fake game has on screen now, back to front, as plain data that
-- tools/living-shots.py turns into a picture. Written at the same moment the layout check looks (tests/layout/run.lua).
--   local Scene = assert(loadfile("tests/gallery/scene.lua"))(H, E)
--   Scene.take(c)            -> { crop, win, screen, px, items, of }, or nil when nothing of Wuber's is on screen (of: { [text widget] = its
--                               item }; screen: its size; px: the screen pixels Wuber takes one unit for, T.PixelScale. The fake game keeps
--                               the game's own UI scale out of a frame's scale, so with one of 0.53 a picture is larger than on that screen)
--   Scene.json(v)            -> v as JSON text
--   Scene.write(path, scene)
-- What is drawn and what is not: every shown texture, text and typed text, each cut to the scroll views it lies in, in the
-- game's order (strata, level, layer). Texts are the lines the layout check measured, with their colours. HIGHLIGHT layers
-- (only under the mouse) and 3D models are left out; art that ships with the game, not with Wuber, is a grey block.
-- Loaded with the harness H and the layout engine E.
local H, E = ...
local S = H.state
local Scene = {}

-- What a picture needs and the fake game takes without keeping: the masks on a texture (round corners), and whether a texture asked to lie
-- where it is, not on whole screen pixels. Noted from here on, so this file is loaded before the game is started.
local masks, free = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
do
	local Tex = H.classes.Texture
	local add, remove, snap = Tex.AddMaskTexture, Tex.RemoveMaskTexture, Tex.SetSnapToPixelGrid
	function Tex.AddMaskTexture(t, m)
		add(t, m)
		local on = masks[t] or {}
		masks[t] = on
		for _, x in ipairs(on) do if x == m then return end end
		on[#on + 1] = m
	end
	function Tex.RemoveMaskTexture(t, m)
		remove(t, m)
		for i, x in ipairs(masks[t] or {}) do if x == m then table.remove(masks[t], i) return end end
	end
	function Tex.SetSnapToPixelGrid(t, on)
		snap(t, on)
		free[t] = on == false or nil
	end
	-- a typed box: its colour and where its words begin; and one keyboard: the box that had it loses it to the next one. That only in a
	-- world that is drawn (world.oneKeyboard, set by whoever makes it): this file changes the fake game for the whole process, and a test
	-- that runs after it (the click walks of tests/buttons) must find the same game as when it runs alone
	local Box = H.classes.EditBox
	function Box.SetTextColor(e, r, g, b, a) S[e].textColor = { r, g, b, a or 1 } end
	function Box.SetJustifyH(e, to) S[e].justifyH = to end
	function Box.SetSpacing(e, n) S[e].spacing = tonumber(n) end
	function Box.SetShadowColor(e, r, g, b, a) S[e].shadowColor = { r, g, b, a or 1 } end
	function Box.SetShadowOffset(e, x, y) S[e].shadowOffset = { x, y } end
	local focus = Box.SetFocus
	function Box.SetFocus(e)
		local had = S[e].client.focusedEdit
		if S[e].client.world.oneKeyboard and had and had ~= e and S[had] and S[had].focus then had:ClearFocus() end
		return focus(e)
	end
end

local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local MARGIN = 24 -- units of world around what Wuber draws

---------------------------------------------------------------------------
-- JSON
---------------------------------------------------------------------------

local function enc(v, out)
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = "0"
		elseif v == math.floor(v) and math.abs(v) < 1e15 then out[#out + 1] = ("%d"):format(v)
		else out[#out + 1] = ("%.6f"):format(v) end -- (a place in a picture of 1024 pixels is a small number)
	elseif t == "boolean" then out[#out + 1] = tostring(v)
	elseif t == "string" then
		out[#out + 1] = '"' .. v:gsub('[%c"\\]', function(ch) return ("\\u%04x"):format(ch:byte()) end) .. '"'
	elseif t == "table" then
		if #v > 0 or next(v) == nil then
			out[#out + 1] = "["
			for i = 1, #v do if i > 1 then out[#out + 1] = "," end enc(v[i], out) end
			out[#out + 1] = "]"
		else
			local keys = {}
			for k in pairs(v) do keys[#keys + 1] = tostring(k) end
			table.sort(keys)
			out[#out + 1] = "{"
			for i, k in ipairs(keys) do
				if i > 1 then out[#out + 1] = "," end
				enc(k, out)
				out[#out + 1] = ":"
				enc(v[k], out)
			end
			out[#out + 1] = "}"
		end
	else out[#out + 1] = "null" end
end
function Scene.json(v)
	local out = {}
	enc(v, out)
	return table.concat(out)
end

function Scene.write(path, scene)
	local fh = assert(io.open(path, "wb"), "can't write " .. tostring(path))
	fh:write(Scene.json({ crop = scene.crop, win = scene.win, screen = scene.screen, px = scene.px, items = scene.items, blocks = scene.blocks }))
	fh:close()
end

---------------------------------------------------------------------------
-- Texts: the measured lines, with the colours written into the words
---------------------------------------------------------------------------

-- a text with the game's escapes -> { { ch, colour or nil } ... }; an inline picture |T...|t is one piece
local function pieces(raw)
	local out, i, colour = {}, 1, nil
	raw = tostring(raw or "")
	while i <= #raw do
		local hex = raw:match("^|c%x%x(%x%x%x%x%x%x)", i)
		local pic = not hex and raw:match("^|T.-|t", i)
		local link = not hex and not pic and raw:match("^|H.-|h", i)
		if hex then
			colour = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
			i = i + 10
		elseif pic then out[#out + 1] = { pic, colour } i = i + #pic
		elseif link then i = i + #link
		elseif raw:find("^|r", i) then colour = nil i = i + 2
		elseif raw:find("^|h", i) then i = i + 2
		elseif raw:find("^|n", i) then out[#out + 1] = { "\n" } i = i + 2
		elseif raw:find("^||", i) then out[#out + 1] = { "|", colour } i = i + 2
		else
			local ch = raw:match("^[%z\1-\127\194-\244][\128-\191]*", i) or raw:sub(i, i)
			out[#out + 1] = { ch, colour }
			i = i + #ch
		end
	end
	return out
end

local function same(a, b)
	if a == b then return true end
	return a ~= nil and b ~= nil and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

-- the lines as { { { t = "words", c = colour }, { pic = "|T..|t" } }, ... }: each line's letters found again, in order, in the
-- text with its colours (a line starts and ends without the space it was broken at; the dots of a cut line are not in the text)
function Scene.runs(raw, lines)
	local ps, at, out = pieces(raw), 1, {}
	for n, line in ipairs(lines) do
		local runs, last = {}, nil
		for _, p in ipairs(pieces(line)) do
			local k = at
			while ps[k] and ps[k][1] ~= p[1] and ps[k][1]:find("^%s$") do k = k + 1 end
			local colour = last
			if ps[k] and ps[k][1] == p[1] then colour, at = ps[k][2], k + 1 end
			local r = runs[#runs]
			if p[1]:find("^|T") then runs[#runs + 1] = { pic = p[1] }
			elseif r and r.t and same(r.c, colour) then r.t = r.t .. p[1]
			else runs[#runs + 1] = { t = p[1], c = colour } end
			last = colour
		end
		out[n] = runs
	end
	return out
end

-- typed text: from the left, a box of several lines from its top and wrapped, a box of one line in its middle; cut at the box
local function typedItem(obj, r, z, a, clip)
	local s, e = S[obj], H.effScale(obj)
	z[4] = LAYER.OVERLAY
	local box = { r.l, r.b, r.l + r.w, r.b + r.h }
	local c = clip
	clip = c and { math.max(c[1], box[1]), math.max(c[2], box[2]), math.min(c[3], box[3]), math.min(c[4], box[4]) } or box
	if clip[3] <= clip[1] or clip[4] <= clip[2] then return nil end
	local font = s.font or {}
	local item = { k = "text", z = z, a = a * (s.textColor and tonumber(s.textColor[4]) or 1), text = s.text, color = s.textColor, size = font.size or 14, font = font.path,
		justify = s.justifyH or "LEFT", box = box, rect = box, scale = e, clip = clip }
	if s.shadowOffset and (s.shadowOffset[1] ~= 0 or s.shadowOffset[2] ~= 0) then
		item.shadow, item.shadowColor = { s.shadowOffset[1] * e, s.shadowOffset[2] * e }, s.shadowColor
	end
	if H.textMetrics then
		local L = H.textMetrics.layout(font.path, item.size, s.text, { width = s.multiLine and r.w / e or nil, wrap = s.multiLine or false, spacing = s.spacing, scale = e })
		local lh, tall = L.lineH * e, L.height * e
		local top = s.multiLine and r.b + r.h or r.b + (r.h + tall) / 2
		local runs = Scene.runs(s.text, L.lines)
		item.lines = {}
		for i, line in ipairs(L.lines) do
			local w = L.widths[i] * e
			local l = item.justify == "RIGHT" and r.l + r.w - w or item.justify == "CENTER" and r.l + (r.w - w) / 2 or r.l
			local t = top - (i - 1) * lh
			item.lines[i] = { text = line, box = { l, t - lh + (tonumber(s.spacing) or 0) * e, l + w, t }, runs = runs[i] }
		end
	end
	return item
end

local function textItem(obj, r, z, a, clip)
	local s = S[obj]
	local e = H.effScale(obj)
	a = a * (s.textColor and tonumber(s.textColor[4]) or 1)
	local item = { k = "text", z = z, a = a, text = s.text, color = s.textColor, size = s.font and s.font.size, font = s.font and s.font.path,
		rect = { r.l, r.b, r.l + r.w, r.b + r.h }, justify = s.justifyH or "CENTER", justifyV = s.justifyV or "MIDDLE", scale = e, clip = clip }
	local ink = E.inkOf(obj, r)
	if not ink then return nil end
	item.box = { ink.l, ink.b, ink.r, ink.t }
	if s.shadowOffset and (s.shadowOffset[1] ~= 0 or s.shadowOffset[2] ~= 0) then
		item.shadow = { s.shadowOffset[1] * e, s.shadowOffset[2] * e }
		item.shadowColor = s.shadowColor
	end
	if H.textMetrics then
		local L = H.metricLayout(obj)
		local runs = Scene.runs(s.text, L.lines)
		local lh, tall = L.lineH * e, L.height * e
		local top = item.justifyV == "TOP" and r.b + r.h or item.justifyV == "BOTTOM" and r.b + tall or r.b + (r.h + tall) / 2
		-- the glyphs stand in the line's height without the spacing under it
		local face = lh - (tonumber(s.spacing) or 0) * e
		item.lines = {}
		for i, line in ipairs(L.lines) do
			local w = L.widths[i] * e
			local l = item.justify == "LEFT" and r.l or item.justify == "RIGHT" and r.l + r.w - w or r.l + (r.w - w) / 2
			local t = top - (i - 1) * lh
			item.lines[i] = { text = line, box = { l, t - face, l + w, t }, runs = runs[i] }
		end
	else item.wrap = s.wrap ~= false and (s.w ~= nil or #(s.points or {}) >= 2) end
	return item
end

---------------------------------------------------------------------------
-- Textures
---------------------------------------------------------------------------

-- a texture whose sheet a native FlipBook animation turns: the fake game keeps no page size, and the whole sheet at once is no picture
local function flips(s)
	for _, g in ipairs(s.animGroups or {}) do
		for _, a in ipairs(S[g].playing and S[g].anims or {}) do if S[a].otype == "FlipBook" then return true end end
	end
	return false
end

local function tiles(s)
	local across, down = s.wrapH == "REPEAT" or s.wrapH == true or s.htile, s.wrapV == "REPEAT" or s.wrapV == true or s.vtile
	return (across or down) and { across and true or false, down and true or false } or nil
end

-- a mask cuts wherever it lies: a hidden one cuts nothing. Beyond its picture's edge the last pixel goes on, unless it was told to be empty there
local function masksOf(obj)
	local out
	for _, m in ipairs(masks[obj] or {}) do
		local s, r = S[m], H.rect(m)
		if s.shown and r and s.texture then
			out = out or {}
			out[#out + 1] = { path = tostring(s.texture), box = { r.l, r.b, r.l + r.w, r.b + r.h }, coord = s.texCoord and { unpack(s.texCoord) }, rot = tonumber(s.rotation) or 0,
				wrap = tostring(s.wrapH):find("^CLAMPTOBLACK") and "BLACK" or "CLAMP" }
		end
	end
	return out
end

-- (a copy: the game's stand-in writes the next colour into the same table, and the pictures of a run are written when its last screen is up)
local function kept(c) return type(c) == "table" and { unpack(c) } or c end
local function gradStop(c) return { c.r, c.g, c.b, c.a or 1 } end
local function texItem(obj, r, z, a, clip)
	local s = S[obj]
	if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
	if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
	local path = s.texture
	if path == nil and s.atlas then path = "atlas:" .. tostring(s.atlas) end
	if path == nil or path == "" or flips(s) then return nil end
	local g = type(s.gradient) == "table" and s.gradient or nil
	return { k = "tex", z = z, a = a, box = { r.l, r.b, r.l + r.w, r.b + r.h }, clip = clip, path = tostring(path), color = kept(s.color), vertex = kept(s.vertex),
		blend = s.blend, coord = s.texCoord and { unpack(s.texCoord) }, tile = tiles(s), masks = masksOf(obj), free = free[obj], rot = tonumber(s.rotation) or 0, grey = s.desaturated or nil,
		gradDir = g and g[1] or nil, grad = g and { gradStop(g[2]), gradStop(g[3]) } or nil }
end

---------------------------------------------------------------------------
-- The scene
---------------------------------------------------------------------------

local function clipBox(obj)
	local k = E.clipOf(obj)
	return k and { k.l, k.b, k.r, k.t } or nil
end

local function grow(box, l, b, r, t)
	if not box then return { l, b, r, t } end
	return { math.min(box[1], l), math.min(box[2], b), math.max(box[3], r), math.max(box[4], t) }
end

function Scene.take(c)
	local order, up = {}, H.rect(c.env.UIParent)
	for i, o in ipairs(c.widgets) do order[o] = i end
	local items, of, own, any = {}, {}, nil, nil
	for _, obj in ipairs(c.widgets) do
		local s = S[obj]
		local ot = s.otype
		local isText = (ot == "FontString" or ot == "EditBox") and type(s.text) == "string" and s.text:find("%S") ~= nil
		if (ot == "Texture" or isText) and H.visible(obj) and s.layer ~= "HIGHLIGHT" then
			local r, a = H.rect(obj), E.effAlpha(obj)
			if r and r.w > 0 and r.h > 0 and a > 0 then
				local z, clip = E.zOf(obj, order), clipBox(obj)
				z = { z[1], z[2], z[3], z[4], z[5], z[6] }
				local item
				if ot == "Texture" then item = texItem(obj, r, z, a, clip)
				elseif ot == "FontString" then item = textItem(obj, r, z, a, clip)
				else item = typedItem(obj, r, z, a, clip) end
				if item and item.a > 0.004 then
					items[#items + 1] = item
					of[obj] = item
					-- the picture holds what Wuber draws, cut to its scroll views; a shade over the whole screen does not widen it
					if E.tagOf(obj) == "Wuber" and item.a > 0.03 and not (r.w >= up.w * 0.98 and r.h >= up.h * 0.98) then
						local l, b, rr, t = r.l, r.b, r.l + r.w, r.b + r.h
						if clip then l, b, rr, t = math.max(l, clip[1]), math.max(b, clip[2]), math.min(rr, clip[3]), math.min(t, clip[4]) end
						if rr > l and t > b then
							any = grow(any, l, b, rr, t)
							-- Wuber's own windows; its badge on the game's minimap stands far off and would shrink them
							if E.tagOf(E.rootOf(obj, c.env.UIParent)) == "Wuber" then own = grow(own, l, b, rr, t) end
						end
					end
				end
			end
		end
	end
	local seen = own or any
	if not seen then return nil end
	local ui = type(c.W) == "table" and type(c.W.UI) == "table" and c.W.UI.state
	local win = type(ui) == "table" and ui.win and H.visible(ui.win) and H.rect(ui.win) or nil
	local _, tall = c.env.GetPhysicalScreenSize()
	return { items = items, of = of, blocks = true, screen = { up.w, up.h }, px = tall / 768, win = win and { win.l, win.b, win.l + win.w, win.b + win.h } or nil,
		crop = { math.max(up.l, seen[1] - MARGIN), math.max(up.b, seen[2] - MARGIN), math.min(up.l + up.w, seen[3] + MARGIN), math.min(up.b + up.h, seen[4] + MARGIN) } }
end

return Scene
