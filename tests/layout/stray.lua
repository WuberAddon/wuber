-- What stands where it does not belong: the stray checker (tools/stray.lua runs it over every declared screen, tests/layout/stray_test.lua
-- over the main ones). The layout check judges texts, buttons and filled boxes at rest; this one walks EVERY drawn piece, pictures, rings,
-- lights and lines too, and also looks while things move and after a page was left.
--   local Stray = assert(loadfile("tests/layout/stray.lua"))(H, E)      (H: the fake game, E: tests/layout/engine.lua; load it before the game)
--   Stray.drawn(c)        -> every drawn piece of Wuber's: { obj, name, rect, vis (what its scroll views leave of it), root, clip }
--   Stray.judge(c[, seen]) -> hits now, { kind, what, detail, key }:
--       edge    a piece past the edge of the window it belongs to
--       loose   a piece that hangs on something in a scroll view without lying in that view itself, and shows where the view cuts that off
--       orphan  a piece that hangs on something of another part which is no longer shown
--       layer   a window of Wuber's (or a part of one) in a higher layer than Wuber's window: it lies on top wherever the two meet
--   Stray.walk(w, c, steps, say) -> a walk there and back, { { "name", go, back } ... }
--   Stray.marks(c)        -> what is drawn and where, to compare two moments with;  Stray.left(before, after) -> hits of kind "left"
--   Stray.way(c, step, n) -> hits of kind "way": pieces that left the straight way between their first and their last place, and every
--       hit of the moments between that neither end has. step() lets a moment go by.
-- Meant to be so: tests/layout/stray_allow.lua, each with its reason.
local H, E = ...
local S = H.state
local Stray = { TOL = 2, WAY = 14, ALPHA = 0.08 }

-- the masks on a texture: what shows is only what lies in them (the fake game does not keep them)
local masks = setmetatable({}, { __mode = "k" })
do
	local Tex = H.classes.Texture
	local add, remove = Tex.AddMaskTexture, Tex.RemoveMaskTexture
	function Tex.AddMaskTexture(t, m) add(t, m) masks[t] = masks[t] or {} masks[t][m] = true end
	function Tex.RemoveMaskTexture(t, m) remove(t, m) if masks[t] then masks[t][m] = nil end end
end

local function rank(f) return H.STRATA_RANK(f:GetFrameStrata()) end
local function fileOf(s) return s.texture and (tostring(s.texture):gsub("\\", "/"):match("([^/]+)$") or tostring(s.texture)):lower() or s.atlas and "atlas" or "colour" end

-- the name says what made it, and for a picture its file
local function nameOf(obj)
	local s = S[obj]
	local n = E.nameOf(obj)
	if s.otype == "Texture" then n = n .. " <" .. fileOf(s) .. ">" end
	return n
end
Stray.nameOf = nameOf

function Stray.drawn(c)
	local up, out = c.env.UIParent, {}
	local clips, alphas = {}, {}
	local function alphaOf(f)
		local a = alphas[f]
		if not a then a = E.effAlpha(f) alphas[f] = a end
		return a
	end
	for _, obj in ipairs(c.widgets) do
		local s = S[obj]
		local ot = s.otype
		if (ot == "Texture" or ot == "FontString") and s.shown and s.parent and s.layer ~= "HIGHLIGHT" and H.visible(obj) and E.tagOf(obj) == "Wuber" then
			local a = s.ignoreParentAlpha and (s.alpha or 1) or (s.alpha or 1) * alphaOf(s.parent)
			local there
			if ot == "Texture" then a = a * E.texAlpha(s) there = s.texture or s.color or s.atlas
			else a = a * (s.textColor and tonumber(s.textColor[4]) or 1) there = E.plain(s.text):match("%S") end
			if there and a >= Stray.ALPHA then
				local r = H.rect(obj)
				if r and r.w > 0.5 and r.h > 0.5 then
					local b = E.box(r)
					if ot == "FontString" then b = E.inkOf(obj, r) end
					for m in pairs(masks[obj] or {}) do
						local mr = b and S[m].shown and H.rect(m)
						if mr then b = E.clipTo(b, E.box(mr)) end
					end
					local clip = clips[s.parent]
					if clip == nil then clip = E.clipOf(obj) or false clips[s.parent] = clip end
					local vis = b and E.clipTo(b, clip or nil)
					if vis then
						local root = obj
						while S[root].parent and S[root].parent ~= up do root = S[root].parent end
						out[#out + 1] = { obj = obj, rect = b, vis = vis, clip = clip or nil, root = root, alpha = a, frame = s.parent }
					end
				end
			end
		end
	end
	return out
end

-- does this frame, or one it stands in, cut off at another place than the piece's own frames?
local function viewsOf(obj)
	local out, under, p = {}, obj, S[obj].parent
	while p do
		if H.cutsOff(p, under) then out[p] = true end
		under, p = p, S[p].parent
	end
	return out
end

-- what a piece hangs on: its own points, and those of the frames it stands in, up to its window
local function hangsOn(obj, root)
	local out, o = {}, obj
	while o and o ~= root do
		for _, p in ipairs(S[o].points or {}) do
			local t = p.rel
			if t and S[t] and t ~= S[o].parent and not E.isAncestor(t, o) then out[#out + 1] = { by = o, to = t } end
		end
		o = S[o].parent
	end
	return out
end

local function past(v, r)
	local side, n = nil, 0
	for k, d in pairs({ left = r.l - v.l, right = v.r - r.r, bottom = r.b - v.b, top = v.t - r.t }) do if d > n or d == n and side and k < side then side, n = k, d end end
	return n, side
end

-- light and shade: no edge of their own, so they hold nothing and may run past what they lie on
local LIGHT = { glow = true, shadow = true, fall = true, halo = true }
local function isLight(s) return LIGHT[fileOf(s)] == true end
-- what a card, a button or a field is made of; every other picture is a thing of its own, also where it fills its frame
local GROUND = { corner = true, edge = true, rounded = true, pill = true, circle = true, color = true, colour = true, white = true, card = true }

-- a round picture in its square: does the disc itself reach into this place?
local function discIn(s, d, k, slack)
	local f = fileOf(s) or ""
	if not (f:find("^runes") or f:find("^swirl") or f:find("^streak") or f:find("^disc")) then return true end
	local r = d.rect
	local x, y = (r.l + r.r) / 2, (r.b + r.t) / 2
	local dx, dy = x - math.max(k.l, math.min(k.r, x)), y - math.max(k.b, math.min(k.t, y))
	local air = f:find("^runes") and 0.9 or 1 -- (the ring of runes has air round it in its picture)
	return dx * dx + dy * dy < (math.max(0, math.min(r.r - r.l, r.t - r.b) / 2 * air - slack)) ^ 2
end

function Stray.judge(c, drawn)
	drawn = drawn or Stray.drawn(c)
	local out, had = {}, {}
	local function hit(kind, d, detail, on)
		local key = d.name .. (on and " on " .. on or "")
		if not had[kind .. key] then
			had[kind .. key] = true
			out[#out + 1] = { kind = kind, what = d.name, detail = detail, key = key, obj = d.obj }
		end
	end
	local ui = c.W and c.W.UI and c.W.UI.state or {}
	local winRank = H.STRATA_RANK("HIGH")
	if ui.win and H.visible(ui.win) then winRank = rank(ui.win) end
	local rects = {}
	for _, d in ipairs(drawn) do
		local function named() d.name = d.name or nameOf(d.obj) return d end
		local e = H.effScale(d.root)
		-- past its window
		local r = rects[d.root]
		if r == nil then
			-- (Wuber's window ends where its handset ends: the status line and the home strip stand outside WuberFrame itself)
			r = H.rect(d.root == ui.win and ui.phone or d.root)
			r = r and r.w > 1 and r.h > 1 and E.box(r) or false
			rects[d.root] = r
		end
		if r and (d.root == ui.win or not isLight(S[d.obj])) then -- (a floating card's light and shade go round it)
			local n, side = past(d.vis, r)
			if n > Stray.TOL * e then hit("edge", named(), ("%.0f past the %s of %s"):format(n / e, side, E.nameOf(d.root))) end
		end
		-- hangs on something that is cut off, or gone
		local mine
		for _, h in ipairs(hangsOn(d.obj, d.root)) do
			local ts = S[h.to]
			if ts.kind == "frame" and not H.visible(h.to) and not ts.isUIParent then
				hit("orphan", named(), "hangs on " .. E.nameOf(h.to) .. ", which is not shown", E.nameOf(h.to))
			else
				local clip = E.clipOf(h.to)
				mine = mine or viewsOf(d.obj)
				if clip and not mine[clip.frame] then
					local tr = H.rect(h.to)
					local tv = tr and E.clipTo(E.box(tr), clip)
					if tr and (not tv or tv.t - tv.b < tr.h - Stray.TOL * e) and past(d.vis, clip) > Stray.TOL * e then
						hit("loose", named(), "not cut off with " .. E.nameOf(h.to) .. ", which lies in " .. E.nameOf(clip.frame), E.nameOf(h.to))
					end
				end
			end
		end
	end
	-- cards, buttons and fields: a frame that its own pictures and colours fill, however see-through (glass is an edge too)
	local fill, cards = {}, {}
	for _, d in ipairs(drawn) do
		if S[d.obj].otype == "Texture" and GROUND[fileOf(S[d.obj])] then
			local f = fill[d.frame]
			if not f then
				local r = H.rect(d.frame)
				f = { frame = d.frame, r = r and r.w > 4 and r.h > 4 and E.box(r) or false, area = 0, clip = d.clip, root = d.root }
				fill[d.frame], fill[#fill + 1] = f, f
			end
			if f.r then
				local w, h = E.inter(d.rect, f.r)
				f.area = f.area + w * h
				d.own = w * h
			end
		end
	end
	for _, f in ipairs(fill) do
		f.vis = f.r and f.area >= 0.7 * (f.r.r - f.r.l) * (f.r.t - f.r.b) and E.clipTo(f.r, f.clip)
		if f.vis then cards[#cards + 1] = f cards[f.frame] = f end
	end
	-- (a sheet lies over its page on purpose, and so does anything in a higher layer: that has its own rule)
	local sheets = {}
	local function sheetOf(f)
		if sheets[f] == nil then
			local o = f
			while o and not tostring(S[o].name or ""):find("^WuberSheet") do o = S[o].parent end
			sheets[f] = o or false
		end
		return sheets[f]
	end
	for _, d in ipairs(drawn) do
		local s = S[d.obj]
		if not cards[d.frame] and not isLight(s) then
			local e = H.effScale(d.root)
			-- the nearest card it stands in: does it run out of it?
			local o = S[d.frame].parent
			while o and not cards[o] and o ~= d.root do o = S[o].parent end
			local home = o and o ~= d.root and cards[o]
			if home then
				local n, side = past(d.vis, home.vis)
				if n > Stray.TOL * e then hit("card", (function() d.name = d.name or nameOf(d.obj) return d end)(), ("%.0f past the %s of %s"):format(n / e, side, E.nameOf(o)), E.nameOf(o)) end
			end
			-- half over, or half under, a card of another part of the same window
			for _, k in ipairs(cards) do
				-- (made on the same line: two parts of one thing, a slider's knob on its track)
				d.line = d.line or E.nameOf(d.obj):match("^[^(]+%(") or false
				k.line = k.line or E.nameOf(k.frame):match("^[^(]+%(") or true
				if d.line ~= k.line and k.root == d.root and k ~= home and rank(k.frame) == rank(d.frame) and sheetOf(k.frame) == sheetOf(d.frame) and not E.isAncestor(k.frame, d.obj) and not E.isAncestor(d.frame, k.frame) then
					local w, h = E.inter(d.vis, k.vis)
					if w > 3 * e and h > 3 * e and past(d.vis, k.vis) > 3 * e and past(k.vis, d.vis) > 3 * e and discIn(s, d, k.vis, 3 * e) then
						hit("across", (function() d.name = d.name or nameOf(d.obj) return d end)(), ("lies across the edge of %s (%.0f x %.0f)"):format(E.nameOf(k.frame), w / e, h / e), E.nameOf(k.frame))
					end
				end
			end
		end
	end
	-- layers: by frame, the highest one that starts a new layer
	local seen = {}
	for _, d in ipairs(drawn) do
		local f = d.frame
		if rank(f) > winRank then
			while S[f].parent and S[f].parent ~= c.env.UIParent and rank(S[f].parent) == rank(f) do f = S[f].parent end
			if not seen[f] then
				seen[f] = true
				hit("layer", { obj = f, name = E.nameOf(f) }, ("in the layer %s, above Wuber's window"):format(f:GetFrameStrata()))
			end
		end
	end
	return out
end

function Stray.marks(c)
	local m = {}
	for _, d in ipairs(Stray.drawn(c)) do
		local r = d.vis
		m[("%s|%.0f|%.0f|%.0f|%.0f"):format(nameOf(d.obj), r.l, r.b, r.r, r.t)] = d
	end
	return m
end
-- the pieces drawn now that were not there before (by what made them and their place: a list hands its rows round)
function Stray.left(before, after)
	local out, had, was = {}, {}, {}
	for _, d in pairs(before) do
		local n = nameOf(d.obj)
		was[n] = was[n] or {}
		table.insert(was[n], d.vis)
	end
	local function same(n, v) -- (a pixel's rounding is no move)
		for _, o in ipairs(was[n] or {}) do
			if math.abs(o.l - v.l) <= Stray.TOL and math.abs(o.r - v.r) <= Stray.TOL and math.abs(o.b - v.b) <= Stray.TOL and math.abs(o.t - v.t) <= Stray.TOL then return true end
		end
	end
	for k, d in pairs(after) do
		if not before[k] then
			local n = nameOf(d.obj)
			if not had[n] and not same(n, d.vis) then had[n] = true out[#out + 1] = { kind = "left", what = n, key = n, detail = ("still shown at %.0f, %.0f"):format(d.vis.l, d.vis.b), obj = d.obj } end
		end
	end
	table.sort(out, function(x, y) return x.key < y.key end)
	return out
end

function Stray.way(c, step, n)
	local all, hits, at = {}, {}, {}
	for i = 0, n do
		if i > 0 then step() end
		local drawn = Stray.drawn(c)
		all[i] = {}
		for _, d in ipairs(drawn) do all[i][d.obj] = d end
		at[i] = Stray.judge(c, drawn)
	end
	local ends = {}
	for _, i in ipairs({ 0, n }) do for _, h in ipairs(at[i]) do ends[h.kind .. h.key] = true end end
	local had = {}
	for i = 1, n - 1 do
		for _, h in ipairs(at[i]) do
			local k = h.kind .. h.key
			if not ends[k] and not had[k] then had[k] = true h.detail = h.detail .. (" (moment %d of %d)"):format(i, n) hits[#hits + 1] = h end
		end
	end
	for obj, a in pairs(all[0]) do
		local z = all[n][obj]
		if z then
			local e = H.effScale(a.root)
			for i = 1, n - 1 do
				local d = all[i][obj]
				if d then
					local hull = { l = math.min(a.rect.l, z.rect.l), r = math.max(a.rect.r, z.rect.r), b = math.min(a.rect.b, z.rect.b), t = math.max(a.rect.t, z.rect.t) }
					local far, side = past(d.rect, hull)
					if far > Stray.WAY * e then
						local nm = nameOf(obj)
						if not had["way" .. nm] then
							had["way" .. nm] = true
							hits[#hits + 1] = { kind = "way", what = nm, key = nm, detail = ("%.0f out to the %s of its way (moment %d of %d)"):format(far / e, side, i, n), obj = obj }
						end
						break
					end
				end
			end
		end
	end
	table.sort(hits, function(x, y) return x.kind .. x.key < y.kind .. y.key end)
	return hits
end

-- A walk through the open window: there and back again. say(where, hits) hears of every step. Every way is looked at in N moments of DT
-- seconds each, and after every way back only what was there before may be there.
Stray.N, Stray.DT = 7, 0.06
function Stray.walk(w, c, steps, say)
	local function go(name, fn)
		local n = 0
		say(name .. ", on the way", Stray.way(c, function()
			n = n + 1
			if n == 1 then fn() end
			w:advance(n < Stray.N and Stray.DT or 1.5)
		end, Stray.N))
		say(name, Stray.judge(c))
	end
	for _, s in ipairs(steps) do
		local before = Stray.marks(c)
		go(s[1], s[2])
		if s[3] then
			go(s[1] .. " and back", s[3])
			say(s[1] .. " and back", Stray.left(before, Stray.marks(c)))
		end
	end
end

return Stray
