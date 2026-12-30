-- The layout checker's "covered" kind (job 211, group C; the covered-button / topmost check).
-- At every shot: every drawn, mouse-enabled Wuber button (Button / CheckButton) with, at its centre or near one of its edges (Top.POINTS),
-- another mouse-taking visible frame drawn above it (higher strata or level; Wuber's, another addon's or the game's) is a problem: a click on the
-- button would go to the frame above (the Tips card over Settings' back chevron, run 1). One hit a button.
-- The rule is tests/lib/topmost.lua's (job 206 BS1, used by tests/bs), asked for every button at once: the frames that take the
-- mouse are listed one time a shot. The hits are shaped like E.check's. Frames of the Lab (names starting "WuberLab": the tour's own catcher) are not counted as covers.
--   local Top = dofile(root .. "/tests/layout/topmost.lua")
--   Top.hits(H, E, client)            -> { { kind = "covered", what, detail, key }, ... }
--   Top.wrap(H, E)                    -> makes E.check add them to its hits; returns an undo function
-- Intended cases go in tests/layout/allow.lua (kind = "covered", key = the button's name, with a reason).
local Top = {}

local MIN_ALPHA = 0.05
-- where a button is tried, as shares of its width and height: the centre, then near each edge. Near an edge only what stands in the same
-- window counts: which window lies over the edge of another is the player's own doing, and the "windows" kind's
Top.POINTS = { { 0.5, 0.5, "at its centre" }, { 0.15, 0.5, "on its left" }, { 0.85, 0.5, "on its right" }, { 0.5, 0.2, "at its bottom" }, { 0.5, 0.8, "at its top" } }

-- the nearest scroll views' common box above a frame (as the engine's clipOf), or nil
local function clipBox(S, H, f)
	local box
	local under, p = f, S[f].parent
	while p do
		local s = S[p]
		if H.cutsOff(p, under) then
			local r = H.rect(p)
			if r then
				local b = { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }
				if not box then box = b else box = { l = math.max(box.l, b.l), b = math.max(box.b, b.b), r = math.min(box.r, b.r), t = math.min(box.t, b.t) } end
			end
		end
		under, p = p, s.parent
	end
	return box
end
local function inClip(box, x, y) return not box or (x >= box.l and x <= box.r and y >= box.b and y <= box.t) end

-- is this frame an ancestor of that one?
local function isAnc(S, anc, f)
	while f do if f == anc then return true end f = S[f] and S[f].parent end
	return false
end
local function zKey(H, f, idx) return H.STRATA_RANK(f:GetFrameStrata()) * 1e8 + (tonumber(f:GetFrameLevel()) or 0) * 1e4 + idx end

function Top.hits(H, E, c)
	local S = H.state
	local out = {}
	-- (a page hidden whole under another solid box drawn above it, as the engine's rule: its buttons are not on screen, whatever is
	-- over their centres: a Drive page under the Customers page, the console under a sheet)
	-- (job 2525, E) a page frame wholly under a visible modal sheet's dim is covered on purpose (E.sheets); one the dim cuts is sheet-edge's
	local sheetsUp = type(E.sheets) == "function" and E.sheets(c, E.chromeOf(c)) or {}
	local idx = {}
	for i, f in ipairs(c.frames) do idx[f] = i end
	local okScan, sc = pcall(E.scan, c)
	local boxes = okScan and sc.boxes or {}
	local function isButton(o) return S[o].otype == "Button" or S[o].otype == "CheckButton" end
	local function hiddenPage(f)
		local p = f
		while p do
			for _, b in ipairs(boxes) do
				if b.frame == p then
					local kb = zKey(H, p, idx[p] or 0)
					for _, o in ipairs(boxes) do
						-- (a button lying whole over another is no page over a page: the one below is lost to the player)
						if o ~= b and not (p == f and isButton(o.frame) and not S[o.frame].secure) and not isAnc(S, o.frame, p) and not isAnc(S, p, o.frame) and zKey(H, o.frame, idx[o.frame] or 0) > kb
							and b.rect.l >= o.rect.l - 1 and b.rect.r <= o.rect.r + 1 and b.rect.b >= o.rect.b - 1 and b.rect.t <= o.rect.t + 1 then
							return true
						end
					end
				end
			end
			p = S[p].parent
		end
		return false
	end
	-- the Lab's own apparatus (its full-screen photo catcher and the like) is not a game frame: it never covers a button for a player
	local ignore = {}
	for _, f in ipairs(c.frames) do
		local nm = S[f].name
		if nm and nm:find("^WuberLab") then ignore[f] = true end
	end
	-- every frame that can take a click now, the highest first (a secure click button lies on the control it clicks for, by design:
	-- UI.Secure, Drive.Button)
	local takers = {}
	for i, f in ipairs(c.frames) do
		local s = S[f]
		if s and not s.isUIParent and not s.secure and not ignore[f] and f:IsMouseEnabled() == true and H.visible(f) and (f:GetEffectiveAlpha() or 0) > MIN_ALPHA then
			local r = H.rect(f)
			if r and r.w > 0 and r.h > 0 then takers[#takers + 1] = { f = f, z = zKey(H, f, i), l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h, clip = clipBox(S, H, f) } end
		end
	end
	table.sort(takers, function(a, b) return a.z > b.z end)
	for i, f in ipairs(c.frames) do
		local s = S[f]
		local ot = s and s.otype
		if (ot == "Button" or ot == "CheckButton") and E.tagOf(f) == "Wuber" and f:IsMouseEnabled() == true
			and H.visible(f) and (f:GetEffectiveAlpha() or 0) > MIN_ALPHA then
			local r = H.rect(f)
			local sw, sh = c.env.UIParent:GetWidth(), c.env.UIParent:GetHeight()
			if r and r.w > 0 and r.h > 0 then
				local cx, cy = r.l + r.w / 2, r.b + r.h / 2
				-- (a button whose centre is off the screen is the offscreen kind's)
				if cx >= 0 and cy >= 0 and cx <= sw and cy <= sh then
					-- (scrolled out of its view the button is not drawn or clickable; a cover scrolled out of its view covers nothing)
					local top, where
					local mine, z, win = clipBox(S, H, f), zKey(H, f, i), E.rootOf(f, c.env.UIParent)
					for _, at in ipairs(Top.POINTS) do
						local x, y = r.l + r.w * at[1], r.b + r.h * at[2]
						for _, o in ipairs(not top and inClip(mine, x, y) and takers or {}) do
							if o.z <= z then break end
							if inClip(o, x, y) and inClip(o.clip, x, y) and not isAnc(S, f, o.f) and (at == Top.POINTS[1] or E.rootOf(o.f, c.env.UIParent) == win) then top, where = o.f, at[3] break end
						end
					end
					local under = false
					for _, m in ipairs(sheetsUp) do if m.under(f, { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }) then under = true end end
					if top and not hiddenPage(f) and not under then
						out[#out + 1] = { kind = "covered", what = E.nameOf(f),
							detail = ("button covered %s by %s"):format(where, E.nameOf(top)),
							key = E.nameOf(f) .. " covered by " .. E.nameOf(top) }
					end
				end
			end
		end
	end
	return out
end

function Top.wrap(H, E)
	local orig = E.check
	E.check = function(c, opts)
		local a, b, d, e = orig(c, opts)
		if type(a) == "table" then
			local ok, more = pcall(Top.hits, H, E, c)
			if ok then for _, h in ipairs(more) do a[#a + 1] = h end
			else a[#a + 1] = { kind = "covered", what = "topmost", detail = "the covered check threw: " .. tostring(more), key = "topmost threw" } end
		end
		return a, b, d, e
	end
	return function() E.check = orig end
end

return Top
