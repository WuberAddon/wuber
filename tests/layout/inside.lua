-- The layout checker's "outside" kind: nothing stands outside its parent.
--   local Inside = assert(loadfile("tests/layout/inside.lua"))(H, E)
--   Inside.judge(c, sc[, within]) -> hits      sc = E.scan(c) (E.check's second answer)
--   Inside.wrap(E)                             adds the kind to E.check; opts.within = the frame of a declared screen
-- A control or a drawn box is held by the nearest edge a player can see round it: the first frame above it that draws a box of its
-- own (a card, a pill, a sheet), or else its window. A holder that draws nothing is no edge. A text is held by its window; a text
-- that runs out of its own card or button is E.check's "spill" and "pill", which know how much room a line really takes.
-- Only what really shows counts: what a scroll view cuts off is measured where it is cut.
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
	local function edgeOf(obj, root, isText)
		local o = not isText and S[obj].parent or nil
		while o and S[o] and o ~= up do
			if drawn[o] then return o, drawn[o] end
			if o == root then break end
			o = S[o].parent
		end
		if root and root ~= obj and root ~= up then
			local r = H.rect(root)
			if r and r.w >= 1 and r.h >= 1 then return root, E.box(r) end -- (a window with no size of its own holds nothing: "offscreen" judges what is in it)
		end
	end
	local function judge(obj, vis, root, name, isText)
		if not vis or E.tagOf(obj) ~= "Wuber" then return end
		local f, r = edgeOf(obj, root, isText)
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
			out[#out + 1] = { kind = "outside", what = name, key = E.nameOf(obj) .. " outside " .. E.nameOf(f),
				detail = ("%.0f past the %s edge of %s"):format(d / e, sideOf(vis, r, d), E.nameOf(f)) }
		end
	end
	for _, t in ipairs(sc.texts) do judge(t.obj, E.clipTo(t.ink, t.clip), t.root, E.nameOf(t.obj) .. ' "' .. E.short(t.text) .. '"', true) end
	for _, b in ipairs(sc.controls) do judge(b.frame, E.clipTo(b.rect, b.clip), b.root, E.nameOf(b.frame)) end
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
