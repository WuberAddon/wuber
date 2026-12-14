-- The minimap button's place (from the garage's search): the same spot as the plain geometry gives, with fewer game
-- calls. With neither drive button on screen nothing else is measured; with one, each frame is read with one GetRect.
local T = ...
local test, ok = T.test, T.ok

local NAMES = { "WuberDriveButton", "WuberDriveMini" }

-- the reference: the dodge written the long way, one getter per value
local function expectedDeg(env, b, baseDeg, r)
	local mini, ui = env.Minimap, env.UIParent
	local ue = ui:GetEffectiveScale()
	local sw, sh = ui:GetWidth(), ui:GetHeight()
	local me = mini:GetEffectiveScale()
	local mx, my = mini:GetCenter()
	local avoid = {}
	for _, name in ipairs(NAMES) do
		local f = rawget(env, name)
		if f and f:IsVisible() and f:GetLeft() then
			local k = f:GetEffectiveScale() / ue
			avoid[#avoid + 1] = { f:GetLeft() * k, f:GetRight() * k, f:GetBottom() * k, f:GetTop() * k }
		end
	end
	if #avoid == 0 then return baseDeg end
	local k = me / ue
	local bw, bh = b:GetWidth() * k, b:GetHeight() * k
	local function clearAt(deg, checkScreen)
		local x = mx * k + math.cos(math.rad(deg)) * r * k
		local y = my * k + math.sin(math.rad(deg)) * r * k
		local box = { x - bw / 2, x + bw / 2, y - bh / 2, y + bh / 2 }
		if checkScreen and (box[1] < 0 or box[2] > sw or box[3] < 0 or box[4] > sh) then return false end
		for _, a in ipairs(avoid) do
			if box[1] < a[2] and box[2] > a[1] and box[3] < a[4] and box[4] > a[3] then return false end
		end
		return true
	end
	if clearAt(baseDeg, true) then return baseDeg end
	for step = 15, 180, 15 do
		if clearAt(baseDeg + step, true) then return baseDeg + step end
		if step < 180 and clearAt(baseDeg - step, true) then return baseDeg - step end
	end
	for step = 0, 180, 15 do
		if clearAt(baseDeg + step, false) then return baseDeg + step end
		if step > 0 and step < 180 and clearAt(baseDeg - step, false) then return baseDeg - step end
	end
	return baseDeg
end

-- game calls made by UI/Minimap.lua itself while fn runs
local function calls(env, b, fn)
	local n, put = 0, {}
	local frames = { env.Minimap, env.UIParent, b }
	for _, name in ipairs(NAMES) do frames[#frames + 1] = rawget(env, name) end
	for _, f in ipairs(frames) do
		for _, m in ipairs({ "IsVisible", "GetWidth", "GetHeight", "GetSize", "GetRect", "GetLeft", "GetRight", "GetBottom",
			"GetTop", "GetEffectiveScale", "GetCenter", "GetParent", "GetPoint" }) do
			local orig = f[m]
			if orig then
				put[#put + 1] = { f, m, rawget(f, m) }
				f[m] = function(...)
					if debug.getinfo(2, "S").source:find("UI[/\\]Minimap%.lua") then n = n + 1 end
					return orig(...)
				end
			end
		end
	end
	fn()
	for _, p in ipairs(put) do p[1][p[2]] = p[3] end
	return n
end

test("perf: the minimap button takes the same spot as before, after every change of its inputs, with fewer calls", function()
	local w = T.newWorld()
	local c = w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", addons = { "Wuber" } })
	w:advance(2)
	local W, env = c.W, c.env
	local Mod = W.Mod("UI.Minimap")
	local b = env.WuberMinimapButton
	-- stand-ins for the two drive frames, moved about by hand
	local saved = {}
	for _, name in ipairs(NAMES) do
		saved[name] = rawget(env, name)
		local f = env.CreateFrame("Frame", nil, env.UIParent)
		f:Hide()
		env[name] = f
	end
	local function put(name, dx, dy, width, height, scale)
		local f = env[name]
		f:SetScale(scale or 1)
		f:SetSize(width, height)
		f:ClearAllPoints()
		f:SetPoint("CENTER", env.Minimap, "CENTER", dx, dy)
		f:Show()
	end
	local counted = {}
	local function check(what)
		local r = env.Minimap:GetWidth() / 2 + 10
		local base = W.db.minimapAngle or 215
		local deg = expectedDeg(env, b, base, r)
		b.wuberAt = nil
		counted[what] = calls(env, b, function() Mod.placeMinimap(b) end)
		local _, _, _, x, y = b:GetPoint(1)
		local ex, ey = math.cos(math.rad(deg)) * r, math.sin(math.rad(deg)) * r
		ok(math.abs(x - ex) < 1e-6 and math.abs(y - ey) < 1e-6,
			("%s: at %.3f,%.3f, expected %.3f,%.3f"):format(what, x, y, ex, ey))
		return deg
	end

	ok(check("none") == 215, "no drive frame: the saved angle")
	W.db.minimapAngle = 40
	ok(check("none, angle moved") == 40, "the new saved angle")
	W.db.minimapAngle = 215
	local mw = env.Minimap:GetWidth()
	local r = mw / 2 + 10
	local hx, hy = math.cos(math.rad(215)) * r, math.sin(math.rad(215)) * r
	put("WuberDriveButton", hx, hy, 40, 40)
	ok(check("one") ~= 215, "the button on the icon's spot: dodged")
	put("WuberDriveButton", hx, hy, 90, 60, 1.6)
	check("one, bigger and scaled")
	put("WuberDriveMini", 0, -r, 120, 30, 0.8)
	check("two")
	env.Minimap:SetSize(mw + 60, mw + 60)
	check("two, a bigger minimap")
	env.WuberDriveButton:Hide()
	env.WuberDriveMini:Hide()
	ok(check("hidden again") == 215, "both hidden: the saved angle")
	env.Minimap:SetSize(mw, mw)

	local got = ("none=%d one=%d two=%d"):format(counted.none, counted.one, counted.two)
	ok(counted.none <= 5, "calls with no drive frame: " .. got)
	ok(counted.one <= 12 and counted.two <= 14, "calls with drive frames: " .. got)
	for _, name in ipairs(NAMES) do env[name] = saved[name] end
	T.clean(w)
end)
