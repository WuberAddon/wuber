-- Wuber Lab (developer only, never ship): AutoSteps8.lua, the Auto check screen "a_glow_fx" (2.9.0 GLOW UP five stars).
--
-- What it settles in the REAL game for the GLOW UP stars (the effects study's "unproven" techniques; until these read yes,
-- FX/Nameplates.lua keeps the proven way: frames stepped by SetTexCoord from one shared OnUpdate):
--   A  animation groups made ON A TEXTURE (not a frame): Alpha, Scale with SetOrigin("BOTTOM") and Rotation with
--      SetOrigin("BOTTOM") on a texture of a UIParent holder anchored over a friendly nameplate when one is up (else mid
--      screen): IsPlaying at 0.1 s and 1 s, and whether the texture's alpha moved
--   B  the engine FlipBook animation on our own sheet (Media/fx/glow_up/star_gold_shimmer.tga, 4 x 2, 8 frames): does
--      CreateAnimation("FlipBook") exist, take SetFlipBookRows/Columns/Frames, and play (IsPlaying at 0.25 s and 0.5 s)
--   C  SetLooping("BOUNCE") on an Alpha group and a Rotation group: accepted, and GetProgress over two cycles (does it
--      run backwards)
-- Same kind of check as a_anim (AutoSteps4.lua): an AUTO CHECK screen with a ready(W) state machine; its own throwaway
-- holder and textures only (never Wuber's), sends nothing, hooks nothing, takes everything down at the end. Each result
-- is an "info" line; the numbers are kept in the facts entry "GLOWFX" (G.Put) when the Game facts kit is there.

local _, L = ...

local K = L.PhotoKit
local num, plain = L.num, L.plain

local SCREENS = L.AUTO_SCREENS
local function data()
	local t = K.tour()
	if not t then return {} end
	t.autoData = t.autoData or {}
	return t.autoData
end
local function result(name, status, detail) return { name = name, status = status, detail = detail } end
local function now() return L.Now() end
local function r2(x) x = num(x) return x and math.floor(x * 100 + 0.5) / 100 or nil end
local function try(o, k, ...)
	if type(o) ~= "table" or type(o[k]) ~= "function" then return "missing" end
	local ok, a = pcall(o[k], o, ...)
	if not ok then return "error" end
	return plain(a)
end

local ART = "Interface\\AddOns\\Wuber\\Media\\fx\\glow_up\\star_gold_shimmer"
local MAX_SECS = 4

local function plateAnchor()
	local np = rawget(_G, "C_NamePlate")
	if type(np) == "table" and type(np.GetNamePlates) == "function" then
		local ok, list = pcall(np.GetNamePlates, false)
		if ok and type(list) == "table" and list[1] then return list[1], true end
	end
	return UIParent, false
end

local function start(D)
	D.a = { onPlate = false }
	local anchor, onPlate = plateAnchor()
	D.a.onPlate = onPlate
	local h = CreateFrame("Frame", nil, UIParent)
	h:SetSize(64, 64)
	h:SetFrameStrata("BACKGROUND")
	if onPlate then h:SetPoint("BOTTOM", anchor, "TOP", 0, 40) else h:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end
	h:Show()
	D.h, D.groups = h, {}
	local function tex()
		local t = h:CreateTexture(nil, "ARTWORK")
		t:SetTexture(ART)
		t:SetTexCoord(0, 0.25, 0, 0.5)
		t:SetSize(32, 32)
		t:SetPoint("CENTER", h, "CENTER", 0, 0)
		return t
	end
	-- A: groups on textures
	local A = {}
	for _, kind in ipairs({ "Alpha", "Scale", "Rotation" }) do
		local t = tex()
		local g = t:CreateAnimationGroup()
		g:SetLooping("REPEAT")
		local an = g:CreateAnimation(kind)
		an:SetDuration(0.8)
		if kind == "Alpha" then pcall(an.SetFromAlpha, an, 1) pcall(an.SetToAlpha, an, 0.2)
		elseif kind == "Scale" then pcall(an.SetScaleFrom, an, 1, 1) pcall(an.SetScaleTo, an, 1.5, 1.5) pcall(an.SetOrigin, an, "BOTTOM", 0, 0)
		else pcall(an.SetDegrees, an, -90) pcall(an.SetOrigin, an, "BOTTOM", 0, 0) end
		local ok = pcall(g.Play, g)
		A[kind] = { t = t, g = g, played = ok }
		D.groups[#D.groups + 1] = g
	end
	D.A = A
	-- B: the FlipBook
	local ft = tex()
	ft:SetTexCoord(0, 1, 0, 1)
	local fg = ft:CreateAnimationGroup()
	local okF, fb = pcall(fg.CreateAnimation, fg, "FlipBook")
	local B = { made = okF and type(fb) == "table" }
	if B.made then
		B.rows = try(fb, "SetFlipBookRows", 2)
		B.cols = try(fb, "SetFlipBookColumns", 4)
		B.frames = try(fb, "SetFlipBookFrames", 8)
		pcall(fb.SetDuration, fb, 1)
		fg:SetLooping("REPEAT")
		B.played = pcall(fg.Play, fg)
		D.groups[#D.groups + 1] = fg
	end
	D.B, D.fg = B, fg
	-- C: BOUNCE
	local C = {}
	for _, kind in ipairs({ "Alpha", "Rotation" }) do
		local t = tex()
		local g = t:CreateAnimationGroup()
		C[kind] = { accepted = pcall(g.SetLooping, g, "BOUNCE"), looping = nil, p = {} }
		C[kind].looping = try(g, "GetLooping")
		local an = g:CreateAnimation(kind)
		an:SetDuration(0.5)
		if kind == "Alpha" then pcall(an.SetFromAlpha, an, 1) pcall(an.SetToAlpha, an, 0) else pcall(an.SetDegrees, an, 60) end
		pcall(g.Play, g)
		C[kind].g = g
		D.groups[#D.groups + 1] = g
	end
	D.C = C
	D.t0 = now()
	-- readings
	local function read(at)
		local ra = {}
		for kind, r in pairs(A) do ra[kind] = { playing = try(r.g, "IsPlaying"), alpha = r2(try(r.t, "GetAlpha")) } end
		D.a["A" .. at] = ra
		if B.made then D.a["B" .. at] = { playing = try(fg, "IsPlaying") } end
		for kind, r in pairs(C) do r.p[#r.p + 1] = r2(try(r.g, "GetProgress")) end
	end
	for _, at in ipairs({ 0.1, 0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2 }) do
		L.After(at, function() pcall(read, at) end)
	end
	L.After(2.2, function() D.done = true end)
	L.After(MAX_SECS, function() if not D.done then D.done, D.timeout = true, true end end)
end

local function takeDown(D)
	for _, g in ipairs(D.groups or {}) do pcall(g.Stop, g) end
	if D.h then pcall(D.h.Hide, D.h) end
	D.groups = {}
end

SCREENS[#SCREENS + 1] = { id = "a_glow_fx", side = "rider", maxWait = 8, auto = true,
	title = "GLOW UP effects in the real game: groups on textures over a plate, FlipBook on our sheet, BOUNCE looping (throwaway frames; measured, nothing judged)",
	run = function() return true end,
	ready = function()
		local D = data()
		D.glowfx = D.glowfx or { phase = 0 }
		local d = D.glowfx
		if d.phase == 0 then
			d.phase = 1
			local ok, err = pcall(start, d)
			if not ok then d.startErr = tostring(err):sub(1, 200) d.done = true end
			return false
		end
		return d.done == true
	end,
	verify = function()
		local d = data().glowfx or {}
		if d.startErr then return { result("glow fx", "look", "the check itself broke: " .. d.startErr) } end
		if not d.a then return "skip", "the GLOW UP effects check did not start" end
		takeDown(d)
		local a, out = d.a, {}
		for _, kind in ipairs({ "Alpha", "Scale", "Rotation" }) do
			local s1, s2 = a["A0.1"] and a["A0.1"][kind], a.A1 and a.A1[kind]
			out[#out + 1] = result("A " .. kind .. " on a texture", "info", ("%s: played %s, IsPlaying at 0.1 s %s, at 1 s %s; alpha %s then %s"):format(
				a.onPlate and "over a plate" or "mid-screen (no plate up)", tostring(d.A[kind].played), tostring(s1 and s1.playing),
				tostring(s2 and s2.playing), tostring(s1 and s1.alpha), tostring(s2 and s2.alpha)))
		end
		local B = d.B or {}
		out[#out + 1] = result("B FlipBook", "info", ("CreateAnimation(\"FlipBook\") %s; rows %s cols %s frames %s; played %s; IsPlaying at 0.25 s %s, at 0.5 s %s"):format(
			tostring(B.made), tostring(B.rows), tostring(B.cols), tostring(B.frames), tostring(B.played),
			tostring(a["B0.25"] and a["B0.25"].playing), tostring(a["B0.5"] and a["B0.5"].playing)))
		for _, kind in ipairs({ "Alpha", "Rotation" }) do
			local c = d.C and d.C[kind] or {}
			local p = {}
			for _, v in ipairs(c.p or {}) do p[#p + 1] = tostring(v) end
			out[#out + 1] = result("C BOUNCE " .. kind, "info", ("SetLooping(\"BOUNCE\") accepted %s, GetLooping %s; progress every 0.25 s: %s"):format(
				tostring(c.accepted), tostring(c.looping), table.concat(p, " ")))
		end
		if d.timeout then out[#out + 1] = result("glow fx", "info", "stopped by its own time limit") end
		local G = L.GameFacts
		if type(G) == "table" and type(G.Put) == "function" then pcall(G.Put, "GLOWFX", { a = a }) end
		return out
	end,
}
