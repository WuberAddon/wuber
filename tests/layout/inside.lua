-- The layout checker's "outside" kind: nothing stands outside its parent.
--   local Inside = assert(loadfile("tests/layout/inside.lua"))(H, E)
--   Inside.judge(c, sc[, within]) -> hits      sc = E.scan(c) (E.check's second answer)
--   Inside.wrap(E)                             adds the kind to E.check; opts.within = the frame of a declared screen
-- A control or a drawn box is held by the nearest edge a player can see round it: the first frame above it that draws a box of its
-- own (a card, a pill, a sheet), or else its window. A holder that draws nothing is no edge, and so is a window that draws nothing: the
-- driver's big button standing in the Drive tab hides its own face, and what it lies on (the console's card) is the edge then.
-- A text is held by its window; a text that runs out of its own card or button is E.check's "spill" and "pill", which know how much
-- room a line really takes.
-- Only what really shows counts: what a scroll view cuts off is measured where it is cut. But a button cut off at the side of its view is
-- told (no page scrolls sideways), and so is a button with a label and no size: there is nothing to press.
-- within: all that belongs to that frame must also stand inside it (a new screen keeps to its own ground).
local H, E = ...
local S = H.state
local Inside = { TOL = 1.5 } -- (a hair's rounding of a scaled window)

local function past(v, r) return math.max(r.l - v.l, v.r - r.r, r.b - v.b, v.t - r.t) end
local function sideOf(v, r, d)
	if r.l - v.l == d then return "left" elseif v.r - r.r == d then return "right" elseif r.b - v.b == d then return "bottom" end
	return "top"
end

function Inside.judge(c, sc, within)
	local out, up = {}, c.env.UIParent
	local drawn = {}
	for _, b in ipairs(sc.boxes) do drawn[b.frame] = b.rect end
	-- how much of each window its own pictures and colours fill, however see-through (glass is an edge too)
	local filled = {}
	for _, obj in ipairs(c.widgets) do
		local s = S[obj]
		local f = s.parent
		if s.otype == "Texture" and f and S[f].parent == up and s.layer ~= "HIGHLIGHT" and (s.texture or s.color or s.atlas) and H.visible(obj)
			and E.effAlpha(obj) * E.texAlpha(s) >= E.K.ALPHA then
			local r, fr = H.rect(obj), H.rect(f)
			if r and fr and fr.w > 0 and fr.h > 0 then
				local w, h = E.inter(E.box(r), E.box(fr))
				filled[f] = (filled[f] or 0) + w * h / (fr.w * fr.h)
			end
		end
	end
	local edges = {}
	local function windowEdge(root)
		local r = H.rect(root)
		if not r or r.w < 1 or r.h < 1 then return end -- (a window with no size of its own holds nothing: "offscreen" judges what is in it)
		r = E.box(r)
		if drawn[root] or (filled[root] or 0) >= E.K.FILL then return { root, r } end
		-- a card of its own over all of it is its face (the effects showcase), the biggest of them: what lies behind is no edge then
		local best, area, edge
		for _, b in ipairs(sc.boxes) do
			local a = (b.rect.r - b.rect.l) * (b.rect.t - b.rect.b)
			if b.root == root and E.inside(r, b.rect, Inside.TOL) and (not area or a > area) then best, area = b, a end
		end
		if best then return { best.frame, best.rect } end
		-- it draws nothing: the smallest box it stands in, as much of that as shows (a card scrolled away under it holds nothing)
		for _, b in ipairs(sc.boxes) do
			local see = b.root ~= root and E.clipTo(b.rect, b.clip)
			local a = see and (see.r - see.l) * (see.t - see.b)
			if see and E.inside(r, see, 3) and (not area or a < area) then best, area, edge = b, a, see end
		end
		return best and { best.frame, edge }
	end
	local function edgeOf(obj, root, isText)
		local o = not isText and S[obj].parent or nil
		while o and S[o] and o ~= up do
			if drawn[o] then return o, drawn[o] end
			if o == root then break end
			o = S[o].parent
		end
		if root and root ~= obj and root ~= up then
			if edges[root] == nil then edges[root] = windowEdge(root) or false end
			if edges[root] then return edges[root][1], edges[root][2] end
		end
	end
	local function judge(obj, vis, root, name, text)
		if not vis or E.tagOf(obj) ~= "Wuber" then return end
		local f, r = edgeOf(obj, root, text ~= nil)
		local d = f and past(vis, r) or 0
		local function over() -- by more than a hair, on the screen and in the parent's own units
			local e = f and H.effScale(f) or 1
			return d > Inside.TOL * math.max(1, e), e > 0 and e or 1
		end
		if not over() and within and obj ~= within and E.isAncestor(within, obj) then
			local wr = H.rect(within)
			if wr then f, r = within, E.box(wr) d = past(vis, r) end
		end
		local bad, e = over()
		if bad then
			-- told in the parent's own units, so it reads the same at every window size (and an allow entry can name it)
			out[#out + 1] = { kind = "outside", what = name, text = text, key = E.nameOf(obj) .. " outside " .. E.nameOf(f),
				detail = ("%.0f past the %s edge of %s"):format(d / e, sideOf(vis, r, d), E.nameOf(f)) }
		end
	end
	for _, t in ipairs(sc.texts) do judge(t.obj, E.clipTo(t.ink, t.clip), t.root, E.nameOf(t.obj) .. ' "' .. E.short(t.text) .. '"', t.text) end
	for _, b in ipairs(sc.controls) do
		local vis = E.clipTo(b.rect, b.clip)
		judge(b.frame, vis, b.root, E.nameOf(b.frame))
		local cut = vis and math.max(vis.l - b.rect.l, b.rect.r - vis.r) or 0
		if cut > Inside.TOL * math.max(1, H.effScale(b.frame)) then
			out[#out + 1] = { kind = "outside", what = E.nameOf(b.frame), key = E.nameOf(b.frame) .. " cut at the side",
				detail = ("%.0f cut off at the side of its view %s"):format(cut / H.effScale(b.frame), E.nameOf(b.clip.frame)) }
		end
	end
	for _, t in ipairs(sc.texts) do
		local f = S[t.obj].parent
		local r = (S[f].otype == "Button" or S[f].otype == "CheckButton") and (H.rect(f) or { w = 0, h = 0 })
		if r and (r.w < 1 or r.h < 1) and f:IsMouseEnabled() then
			out[#out + 1] = { kind = "outside", what = E.nameOf(f) .. ' "' .. E.short(t.text) .. '"', text = t.text, key = E.nameOf(f) .. " no size",
				detail = "a button without a size: its words show and there is nothing to press" }
		end
	end
	for _, b in ipairs(sc.boxes) do judge(b.frame, E.clipTo(b.rect, b.clip), b.root, E.nameOf(b.frame)) end
	return out
end

function Inside.wrap(engine)
	local check = engine.check
	engine.check = function(c, opts)
		local hits, sc, words, fonts = check(c, opts)
		local ok, more = pcall(Inside.judge, c, sc, opts and opts.within)
		if not ok then more = { { kind = "outside", what = "inside", detail = "the outside check threw: " .. tostring(more), key = "inside threw" } } end
		local seen = {}
		for _, h in ipairs(more) do
			local k = h.key .. h.what -- (a button that is also a box is one problem)
			if not seen[k] then seen[k] = true hits[#hits + 1] = h end
		end
		return hits, sc, words, fonts
	end
end

return Inside
