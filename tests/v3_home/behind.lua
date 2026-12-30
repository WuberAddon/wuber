-- The layout checker's "behind" kind: a portal that is a page's background lies behind everything a player reads or presses.
--   local Behind = dofile("tests/v3_home/behind.lua")
--   Behind.hits(H, E, client) -> { { kind = "behind", what, detail, key }, ... }     Behind.portals(H, E, client) -> the portals on screen
--   Behind.wrap(H, E)         -> E.check adds them to its hits; returns an undo function
-- For every portal on screen (W.FX.Portal marks its frame: wuberFX, kind "portal"), every text, every button, every box to type in and
-- every drawn row that takes the mouse, if it shares room with it, must
--   1. be drawn above it by strata or frame level. The same level is a hit too: there the game draws in an order nobody promised;
--   2. not let it through: what lies between the portal and the words (the button's own fill, a card) covers it, Behind.THROUGH at most.
-- A portal inside a button or a row is that one's own picture: the button is not judged, its words are, and nothing of another window is
-- (the minimap button may stand anywhere on the screen). The portal's own dots are its own.
-- A bare dot (a flight point on the world map) gives way to a sign that lies on it, and a portal there is a sign: not judged either.
-- What a sheet or a card lies over is not judged: the portal on that sheet hides nothing the sheet does not.
local Behind = { THROUGH = 0.2, SLOP = 1.5, SWIRL = 0.9, DOT = 8 } -- SWIRL: the outer rim of a bare swirl is next to nothing

local function cut(a, b)
	if not b then return a end
	return { l = math.max(a.l, b.l), b = math.max(a.b, b.b), r = math.min(a.r, b.r), t = math.min(a.t, b.t) }
end
local function has(r, x, y) return x >= r.l and x <= r.r and y >= r.b and y <= r.t end

local function orderOf(c)
	local order = {}
	for i, o in ipairs(c.widgets) do order[o] = i end
	return order
end

-- A portal is as wide as its frame says (FX.Portal: the ring, else the disc, else the swirl). Its picture files are wider: they have an empty
-- edge, and the deeper swirl is cut off at the disc.
-- the portals that show: { frame, z (its uppermost picture), x, y, radius, seen (what its window and its scroll view leave of it) }
function Behind.portals(H, E, c)
	local S, order, out = H.state, orderOf(c), {}
	local of = {}
	for _, p in ipairs(c.widgets) do
		if S[p] and S[p].kind == "frame" and rawget(p, "kind") == "portal" and rawget(p, "wuberFX") and H.visible(p) then of[p] = {} end
	end
	for _, t in ipairs(c.widgets) do
		local list = S[t] and S[t].otype == "Texture" and of[S[t].parent]
		if list and H.visible(t) and E.effAlpha(t) * E.texAlpha(S[t]) >= E.K.ALPHA then list[#list + 1] = t end
	end
	for p, list in pairs(of) do
		if #list > 0 then
			local z
			for _, t in ipairs(list) do
				local tz = E.zOf(t, order)
				if not z or E.above(tz, z) then z = tz end
			end
			local r = H.rect(p)
			if r and r.w > 0 and r.h > 0 then
				local x, y, radius = r.l + r.w / 2, r.b + r.h / 2, math.min(r.w, r.h) / 2 * ((p.ringed or p.disced) and 1 or Behind.SWIRL)
				local seen = cut({ l = x - radius, b = y - radius, r = x + radius, t = y + radius }, E.clipOf(list[1]))
				if seen.r - seen.l > Behind.SLOP and seen.t - seen.b > Behind.SLOP then
					out[#out + 1] = { frame = p, z = z, x = x, y = y, radius = radius, seen = seen, root = E.rootOf(p, c.env.UIParent), age = order[p] }
				end
			end
		end
	end
	table.sort(out, function(a, b) return a.age < b.age end)
	return out
end

-- is the portal the picture of a button?
local function ofButton(S, f)
	while f and S[f] do
		if S[f].otype == "Button" or S[f].otype == "CheckButton" then return true end
		f = S[f].parent
	end
	return false
end

local STEPS = 8
-- the places of a box that lie on the portal. corner: how round the box is (a button's corners are not its own)
local function shared(box, p, corner)
	local out = {}
	for i = 0, STEPS do
		for j = 0, STEPS do
			local x, y = box.l + (box.r - box.l) * i / STEPS, box.b + (box.t - box.b) * j / STEPS
			local dx, dy = math.max(box.l + corner - x, x - box.r + corner, 0), math.max(box.b + corner - y, y - box.t + corner, 0)
			if (corner == 0 or dx * dx + dy * dy < corner * corner * 0.9) and has(p.seen, x, y) and (x - p.x) ^ 2 + (y - p.y) ^ 2 < p.radius ^ 2 then out[#out + 1] = { x, y } end
		end
	end
	return out
end

function Behind.hits(H, E, c)
	local S, hits = H.state, {}
	local portals = Behind.portals(H, E, c)
	if #portals == 0 then return hits end
	local sc, order = E.scan(c), orderOf(c)
	-- every picture and fill that shows, with its box: what may lie between
	local fills = {}
	for _, t in ipairs(c.widgets) do
		local s = S[t]
		if s and s.otype == "Texture" and (s.texture or s.color or s.atlas) and s.layer ~= "HIGHLIGHT" and H.visible(t) then
			local a = E.effAlpha(t) * E.texAlpha(s)
			local r = a >= 0.02 and H.rect(t)
			if r then fills[#fills + 1] = { obj = t, a = math.min(1, a), box = cut(E.box(r), E.clipOf(t)), z = E.zOf(t, order) } end
		end
	end
	-- the controls, and the drawn boxes that are one without being a button: a row that takes the mouse, the field round a box to type in
	local controls, known = {}, {}
	local paints = {}
	for _, f in ipairs(fills) do paints[S[f.obj].parent] = true end
	for _, b in ipairs(sc.controls) do
		if S[b.frame].otype == "EditBox" then
			-- the frame that draws the field, however faint its glass is: the box itself draws nothing
			local up = S[b.frame].parent
			if up and not paints[up] then up = S[up].parent end
			if up and paints[up] then
				controls[#controls + 1], known[up] = { frame = up, rect = E.box(H.rect(up)), clip = E.clipOf(up), z = E.zOf(up, order) }, true
			end
		end
	end
	for _, b in ipairs(sc.controls) do controls[#controls + 1], known[b.frame] = b, true end
	for _, b in ipairs(sc.boxes) do
		if not known[b.frame] and b.frame:IsMouseEnabled() then controls[#controls + 1] = { frame = b.frame, rect = b.rect, clip = b.clip, z = E.zOf(b.frame, order) } end
	end
	local function judge(p, obj, box, z, name, mine)
		box = { l = box.l + Behind.SLOP, b = box.b + Behind.SLOP, r = box.r - Behind.SLOP, t = box.t - Behind.SLOP }
		if box.r <= box.l or box.t <= box.b then return end
		local at = shared(box, p, mine and math.min((box.r - box.l) / 2, (box.t - box.b) / 2, 20) or 0)
		if #at == 0 then return end
		local who = E.nameOf(p.frame)
		-- how much is left between two depths, over all the places they share
		local function left(counts)
			local sum = 0
			for _, xy in ipairs(at) do
				local through = 1
				for _, f in ipairs(fills) do if has(f.box, xy[1], xy[2]) and counts(f) then through = through * (1 - f.a) end end
				sum = sum + through
			end
			return sum / #at
		end
		local function hit(why, key) hits[#hits + 1] = { kind = "behind", what = name, detail = why, key = name .. " " .. key .. " " .. who, frame = obj } end
		if z[1] < p.z[1] or z[1] == p.z[1] and z[2] <= p.z[2] then
			local covered = left(function(f) return E.above(f.z, z) and E.above(p.z, f.z) and S[f.obj].parent ~= p.frame and S[f.obj].parent ~= obj and not E.isAncestor(obj, f.obj) end)
			if covered > Behind.THROUGH then
				hit(("the portal %s is drawn %s it (level %d, the portal's %d)"):format(who, z[1] == p.z[1] and z[2] == p.z[2] and "at the same level as" or "over", z[2], p.z[2]), "under")
			end
			return
		end
		-- (a button's own fill and picture, whatever their layer; else what is drawn under the words)
		local through = left(function(f) return E.above(f.z, p.z) and (E.above(z, f.z) or mine and (S[f.obj].parent == obj or E.isAncestor(obj, f.obj))) end)
		if through > Behind.THROUGH then hit(("the portal %s shines through it (%d%% of it)"):format(who, through * 100 + 0.5), "through") end
	end
	for _, p in ipairs(portals) do
		local own = ofButton(S, p.frame)
		local function apart(obj) return own and E.rootOf(obj, c.env.UIParent) ~= p.root end
		for _, t in ipairs(sc.texts) do
			if not E.isAncestor(p.frame, t.obj) and not apart(S[t.obj].parent) then judge(p, t.obj, cut(t.ink, t.clip), t.z, '"' .. t.text .. '"', false) end
		end
		for _, b in ipairs(controls) do
			local drawn, big = false, 0
			for _, f in ipairs(fills) do
				if S[f.obj].parent == b.frame or E.isAncestor(b.frame, f.obj) then drawn, big = true, math.max(big, f.box.r - f.box.l, f.box.t - f.box.b) end
			end
			if drawn and big > Behind.DOT and not apart(b.frame) and not E.isAncestor(p.frame, b.frame) and not E.isAncestor(b.frame, p.frame) then
				judge(p, b.frame, cut(b.rect, b.clip), b.z, "button " .. E.nameOf(b.frame), true)
			end
		end
	end
	return hits
end

function Behind.wrap(H, E)
	local real = E.check
	E.check = function(c, ...)
		local out, a, b, d = real(c, ...)
		for _, h in ipairs(Behind.hits(H, E, c)) do out[#out + 1] = h end
		return out, a, b, d
	end
	return function() E.check = real end
end

return Behind
