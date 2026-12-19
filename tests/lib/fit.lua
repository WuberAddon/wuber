-- tests/lib/fit.lua: shared layout and size test helper (Part A1).
-- Loaded with: local Fit = dofile(T.dir .. "/lib/fit.lua")  (or dofile(H.root .. "/tests/lib/fit.lua"))
-- Reuses tests/layout/engine.lua (E.scan / E.check) and tests/layout/run.lua (Run.sizes) instead of
-- copying geometry or scale logic into individual test files.
local H = require("harness")
local S = H.state

local cached = package.loaded["wuber_test_fit"]
if cached then return cached end

local E_mod, Run_mod
local function getEngine()
	if not E_mod then
		E_mod = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)
	end
	return E_mod
end

local function getRun()
	if not Run_mod then
		local E = getEngine()
		-- Preserve global harness widget tagger so loading run.lua never leaks E.tag into unrelated tests.
		local origNew, origTag = H.newWidget, H.tagActive
		Run_mod = assert(loadfile(H.root .. "/tests/layout/run.lua"))(H, E, H.root)
		H.newWidget, H.tagActive = origNew, origTag
	end
	return Run_mod
end

local Fit = {}

local cachedDefaultScale = nil
local function readDefaultScale()
	if cachedDefaultScale then return cachedDefaultScale end
	local path = H.ADDONS.Wuber .. "/UI/Kit.lua"
	local f = assert(io.open(path, "rb"), "Fit.defaultScale: cannot open " .. path)
	local src = f:read("*a")
	f:close()
	local n = src:match("UI%.DEFAULT_SCALE%s*=%s*([%d%.]+)")
	assert(n, "Fit.defaultScale: UI.DEFAULT_SCALE not found in " .. path)
	cachedDefaultScale = assert(tonumber(n), "Fit.defaultScale: invalid number " .. tostring(n))
	return cachedDefaultScale
end

function Fit.defaultScale(c)
	if type(c) == "table" and type(c.W) == "table" and type(c.W.UI) == "table" and type(c.W.UI.DEFAULT_SCALE) == "number" then
		return c.W.UI.DEFAULT_SCALE
	end
	return readDefaultScale()
end

-- (R2.2) Window size range is 0.6..1.6 (Small 0.8, Medium 1.0, Large 1.25), plus UI.DEFAULT_SCALE if not listed.
Fit.SIZES = { 0.6, 0.8, 1.0, 1.25, 1.6 }
do
	local def = Fit.defaultScale()
	local found = false
	for _, s in ipairs(Fit.SIZES) do
		if math.abs(s - def) < 1e-6 then found = true break end
	end
	if not found then
		Fit.SIZES[#Fit.SIZES + 1] = def
		table.sort(Fit.SIZES)
	end
end

Fit.MIN_PX = 9
Fit.MIN_HIT = 18
Fit.SLOP = 1.5 -- matches tests/layout/engine.lua E.K.SLOP

-- Apply window and/or driving-window size using tests/layout/run.lua Run.sizes (R2.2: reuse, do not copy).
function Fit.applySize(c, cfg)
	if type(cfg) == "number" then cfg = { scale = cfg } end
	getRun().sizes(c, cfg)
end

-- World with the first-run size card already answered (W.db.sizeAsked = true); pass { firstRun = true } to see the card.
function Fit.freshWorld(opts)
	opts = opts or {}
	local w = H.NewWorld(opts)
	if not opts.firstRun then
		local origAdd = w.addClient
		w.addClient = function(self, name, copts, ...)
			local c = origAdd(self, name, copts, ...)
			if c and c.W and c.W.db and c.W.db.sizeAsked == nil then
				c.W.db.sizeAsked = true
			end
			return c
		end
	end
	return w
end

-- Screen-space center (UIParent units) of a frame for clicks, replacing manual "r.l + 120 * s" offsets.
function Fit.centerOf(frame)
	local r = H.rect(frame)
	if not r then return nil, nil end
	return r.l + r.w / 2, r.b + r.h / 2
end

local function isDescendant(obj, root)
	if not root then return true end
	local cur = obj
	while cur do
		if cur == root then return true end
		local s = S[cur]
		cur = s and s.parent or nil
	end
	return false
end

local function toBox(r)
	if not r then return nil end
	if r.r and r.t then return r end
	return { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }
end

local function insideBox(inner, outer, slop)
	slop = slop or 0
	return inner.l >= outer.l - slop and inner.r <= outer.r + slop
		and inner.b >= outer.b - slop and inner.t <= outer.t + slop
end

local function spillMsg(inner, outer, slop)
	local parts = {}
	if inner.l < outer.l - slop then parts[#parts + 1] = ("left by %.1f"):format(outer.l - inner.l) end
	if inner.r > outer.r + slop then parts[#parts + 1] = ("right by %.1f"):format(inner.r - outer.r) end
	if inner.b < outer.b - slop then parts[#parts + 1] = ("bottom by %.1f"):format(outer.b - inner.b) end
	if inner.t > outer.t + slop then parts[#parts + 1] = ("top by %.1f"):format(inner.t - outer.t) end
	return #parts > 0 and table.concat(parts, ", ") or nil
end

local function kindsSet(list)
	local out = {}
	for _, k in ipairs(list or { "inside", "clipped", "truncated", "small" }) do
		out[k] = true
	end
	return out
end

local function measureGrowthContent(content)
	if type(content) == "number" then return content, 18 end
	if type(content) == "table" and content.GetStringHeight then
		local h = tonumber(content:GetStringHeight()) or 0
		local _, sz = nil, nil
		if content.GetFont then _, sz = content:GetFont() end
		local line = (tonumber(sz) or 12) * 1.4
		return h, line
	end
	if type(content) == "table" then
		local sum, maxLine = 0, 18
		for _, item in ipairs(content) do
			local h, line = measureGrowthContent(item)
			sum = sum + h
			if line > maxLine then maxLine = line end
		end
		return sum, maxLine
	end
	return 0, 18
end

local function checkGrowth(out, spec, slop, prefix)
	local E = getEngine()
	local list = (spec.frame ~= nil) and { spec } or spec
	for _, g in ipairs(list) do
		local f = g.frame
		if f and f.GetHeight then
			local fh = tonumber(f:GetHeight()) or 0
			local ch, defLine = measureGrowthContent(g.content)
			local pad = tonumber(g.pad) or 0
			local line = tonumber(g.line) or defLine
			local minH = ch + 2 * pad
			local maxH = minH + line
			local name = E.nameOf(f)
			if fh < minH - slop then
				out[#out + 1] = {
					kind = "growth",
					what = name,
					detail = ("%stoo short: height %.1f < content %.1f + 2*pad %.1f"):format(prefix, fh, ch, pad),
				}
			elseif fh >= maxH + slop then
				out[#out + 1] = {
					kind = "growth",
					what = name,
					detail = ("%stoo tall: height %.1f >= %.1f (content %.1f + 2*pad %.1f + line %.1f)"):format(prefix, fh, maxH, ch, pad, line),
				}
			end
		end
	end
end

local function hitInRoot(hit, root, allowedNames)
	if not root then return true end
	local key = tostring(hit.key or "")
	local k1 = key:match("^(.-) cut$")
		or key:match("^(.-) stale$")
		or key:match("^(.-) clipped$")
		or key:match("^(.-) off screen$")
		or key:match("^(.-) spills$")
		or key:match("^(.-) pill$")
		or key:match("^(.-) empty$")
	if k1 then return allowedNames[k1] == true end
	local a, b = key:match("^(.-) x (.*)$")
	if not a then a, b = key:match("^(.-) over (.*)$") end
	if not a then a, b = key:match("^(.-) under (.*)$") end
	if not a then a, b = key:match("^(.-) straddles (.*)$") end
	if a and b then return allowedNames[a] == true or allowedNames[b] == true end
	return allowedNames[key] == true
end

local function checkOnce(c, root, opts, want, isSweep, prefix)
	local E = getEngine()
	local out = {}
	local slop = opts.slop or E.K.SLOP
	local skip = opts.skip
	local scrollMode = opts.scroll or "clip"

	-- Temporarily tag untagged target frames so E.scan/E.check sees them without leaking a global E.tag hook.
	local restored = {}
	local function tempTag(f)
		if f and S[f] and E.tagOf(f) == nil then
			restored[#restored + 1] = { f = f, prev = S[f].lcTag }
			S[f].lcTag = "Wuber"
		end
	end
	if root then
		tempTag(root)
	else
		local env = c and c.env
		local ui = c and c.W and c.W.UI and c.W.UI.state
		if ui and ui.phone then tempTag(ui.phone) end
		if env then
			tempTag(env.WuberFrame)
			tempTag(env.WuberDriveButton)
			tempTag(env.WuberDriveMini)
			tempTag(env.WuberTip)
		end
	end

	local hits, sc = E.check(c, opts.engineOpts)

	for i = #restored, 1, -1 do
		S[restored[i].f].lcTag = restored[i].prev
	end

	-- Index visible objects inside root (excluding skipped ones).
	local allowedNames = {}
	local function include(obj)
		if not obj then return false end
		if not isDescendant(obj, root) then return false end
		if skip and skip(obj) then return false end
		allowedNames[E.nameOf(obj)] = true
		return true
	end

	for _, t in ipairs(sc.texts) do include(t.obj) end
	for _, b in ipairs(sc.boxes) do include(b.frame) end
	for _, ctl in ipairs(sc.controls) do include(ctl.frame) end
	if root then include(root) end

	-- 1. Engine hits: truncated ("cut"), clipped ("clipped", skipping scrolled in size sweeps per R2.4), and any requested engine kinds.
	for _, h in ipairs(hits) do
		if hitInRoot(h, root, allowedNames) then
			if h.kind == "cut" and (want.truncated or want.cut or want.all) then
				out[#out + 1] = { kind = "truncated", what = h.what, detail = prefix .. h.detail, key = h.key }
			elseif h.kind == "clipped" and (want.clipped or want.all) then
				if not (isSweep and h.scrolled) then
					out[#out + 1] = { kind = "clipped", what = h.what, detail = prefix .. h.detail, key = h.key, scrolled = h.scrolled }
				end
			elseif h.kind == "offscreen" and (want.inside or want.offscreen or want.all) then
				out[#out + 1] = { kind = "inside", what = h.what, detail = prefix .. h.detail, key = h.key }
			elseif h.kind ~= "cut" and h.kind ~= "clipped" and h.kind ~= "offscreen" and (want[h.kind] or want.all) then
				out[#out + 1] = { kind = h.kind, what = h.what, detail = prefix .. h.detail, key = h.key }
			end
		end
	end

	-- 2. Inside root: every visible descendant (texts, boxes, controls, and plain child frames) must lie inside root's box.
	if want.inside and root then
		local rr = toBox(H.rect(root))
		if rr then
			local seenFrame = {}
			local function checkRect(obj, rect, clip)
				local vis = (scrollMode == "ignore") and rect or E.clipTo(rect, clip)
				if not vis then return end
				local msg = spillMsg(vis, rr, slop)
				if msg then
					out[#out + 1] = {
						kind = "inside",
						what = E.nameOf(obj),
						detail = ("%soutside %s (%s)"):format(prefix, E.nameOf(root), msg),
					}
				end
			end
			for _, t in ipairs(sc.texts) do
				if include(t.obj) then checkRect(t.obj, t.ink, t.clip) end
			end
			for _, b in ipairs(sc.boxes) do
				if b.frame ~= root and include(b.frame) then
					seenFrame[b.frame] = true
					checkRect(b.frame, b.rect, b.clip)
				end
			end
			for _, ctl in ipairs(sc.controls) do
				if ctl.frame ~= root and not seenFrame[ctl.frame] and include(ctl.frame) then
					seenFrame[ctl.frame] = true
					checkRect(ctl.frame, ctl.rect, ctl.clip)
				end
			end
			-- Also catch plain visible child frames (with no solid texture or text) sticking outside root.
			local function walkChildren(f, clip)
				if not (f and f.GetChildren) then return end
				local kids = { f:GetChildren() }
				for _, ch in ipairs(kids) do
					if H.visible(ch) and not (skip and skip(ch)) then
						local nextClip = clip
						if S[ch] and S[ch].clips then
							local cr = toBox(H.rect(ch))
							if cr then nextClip = clip and E.clipTo(cr, clip) or cr end
						end
						if not seenFrame[ch] then
							local cr = toBox(H.rect(ch))
							if cr and (cr.r - cr.l) > 0.5 and (cr.t - cr.b) > 0.5 then
								seenFrame[ch] = true
								checkRect(ch, cr, clip)
							end
						end
						walkChildren(ch, nextClip)
					end
				end
			end
			local rootClip = (S[root] and S[root].clips) and rr or nil
			walkChildren(root, rootClip)
		end
	end

	-- 3. Small: readable font size * effective scale >= MIN_PX, and control hit size >= MIN_HIT.
	if want.small then
		local minPx = opts.minPx or Fit.MIN_PX
		local minHit = opts.minHit or Fit.MIN_HIT
		for _, t in ipairs(sc.texts) do
			if include(t.obj) then
				local fs = t.obj
				local _, fsz = nil, nil
				if fs.GetFont then _, fsz = fs:GetFont() end
				fsz = tonumber(fsz) or (S[fs] and tonumber(S[fs].fontSize))
				local eff = (fs.GetEffectiveScale and tonumber(fs:GetEffectiveScale())) or 1
				if fsz and fsz > 0 and fsz * eff < minPx - 1e-6 then
					out[#out + 1] = {
						kind = "small",
						what = E.nameOf(fs),
						detail = ("%sfont %.1f px * %.2f = %.1f < %.1f"):format(prefix, fsz, eff, fsz * eff, minPx),
					}
				end
			end
		end
		for _, ctl in ipairs(sc.controls) do
			if include(ctl.frame) then
				local w = ctl.rect.r - ctl.rect.l
				local h = ctl.rect.t - ctl.rect.b
				if w < minHit - 1e-6 or h < minHit - 1e-6 then
					out[#out + 1] = {
						kind = "small",
						what = E.nameOf(ctl.frame),
						detail = ("%scontrol %.1fx%.1f < %.1f"):format(prefix, w, h, minHit),
					}
				end
			end
		end
	end

	-- 4. Growth: card/row height grows with its content without excessive slack.
	if opts.growth then
		checkGrowth(out, opts.growth, slop, prefix)
	end

	return out
end

function Fit.check(c, root, opts)
	opts = opts or {}
	local want = kindsSet(opts.kinds)
	local all = {}

	-- Optional temporary screen override: { w, h, ui }
	local up = c.env and c.env.UIParent
	local savedUpW, savedUpH, savedUpScale
	if opts.screen and up then
		savedUpW, savedUpH = up:GetWidth(), up:GetHeight()
		savedUpScale = up:GetScale()
		local ui = opts.screen.ui or 1
		local unitH = 768 / ui
		local unitW = (opts.screen.w / opts.screen.h) * unitH
		up:SetSize(unitW, unitH)
		up:SetScale(ui)
	end

	local sizes = opts.sizes
	if not sizes then
		local isSweep = opts.sizeSweep == true
		local res = checkOnce(c, root, opts, want, isSweep, "")
		for _, p in ipairs(res) do all[#all + 1] = p end
	else
		local isSweep = (#sizes > 1) or (opts.sizeSweep == true)
		local W = c.W
		local savedScale = W and W.db and W.db.scale
		local savedMini = W and W.db and W.db.miniScale
		for _, sz in ipairs(sizes) do
			local cfg = type(sz) == "table" and sz or { scale = sz }
			getRun().sizes(c, cfg)
			if c.world and c.world.advance then c.world:advance(1) end
			if type(opts.at) == "function" then opts.at(sz, cfg) end
			local tag = cfg.drive
				and ("[scale %s, drive %s] "):format(tostring(cfg.scale), tostring(cfg.drive))
				or ("[scale %s] "):format(tostring(cfg.scale))
			local res = checkOnce(c, root, opts, want, isSweep, tag)
			for _, p in ipairs(res) do
				p.size = sz
				all[#all + 1] = p
			end
		end
		if W and W.db then
			W.db.scale = savedScale
			W.db.miniScale = savedMini
			if W.UI and type(W.UI.ApplyScale) == "function" then pcall(W.UI.ApplyScale) end
		end
	end

	if opts.screen and up and savedUpW and savedUpH then
		up:SetSize(savedUpW, savedUpH)
		if savedUpScale then up:SetScale(savedUpScale) end
	end

	return all
end

function Fit.expect(T, c, root, opts)
	local probs = Fit.check(c, root, opts)
	if #probs == 0 then
		T.eq(0, 0, "Fit.expect: no problems")
		return probs
	end
	local lines = {}
	local n = math.min(#probs, 3)
	for i = 1, n do
		local p = probs[i]
		lines[#lines + 1] = ("%d) [%s] %s: %s"):format(i, tostring(p.kind), tostring(p.what), tostring(p.detail))
	end
	if #probs > 3 then
		lines[#lines + 1] = ("... and %d more"):format(#probs - 3)
	end
	T.eq(#probs, 0, "Fit.expect found " .. #probs .. " problem(s):\n  " .. table.concat(lines, "\n  "))
	return probs
end

package.loaded["wuber_test_fit"] = Fit
return Fit
