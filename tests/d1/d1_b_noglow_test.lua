-- Design round 1, group B: nothing inside the phone window draws a glow. The glow picture (Media\glow), the shimmer
-- that swept across a driver card and the glowing outline picture (Media\edge) are never SHOWN with alpha above 0 on a
-- region under the Wuber window, the login tip card (the handset's own shadow, the map
-- pins on the game's map, the driver's big button banner and the floating button are not this test's).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state

local BAD = { glow = true, shimmer = true, edge = true }

local function fileOf(t)
	local ok2, p = pcall(t.GetTextureFilePath, t)
	if not ok2 or type(p) ~= "string" then return nil end
	return (p:match("([^\\/]+)$") or p):gsub("%.%w+$", "")
end

-- map pins sit on the picture of the game's map (item 18), the driver's big button banner is item 19: not here
-- (the slider knob's halo is in Theme/Widgets.lua, the handset's own aura is the window's own regions: group A and Phone.lua)
local function skip(path, name)
	if path:find("/dots/", 1, true) then return true end
	if path == "/WuberFrame" and name == "edge" then return true end
	if path:match("/top$") then return true end
	return false
end

local function keyOf(parent, obj)
	if type(parent) == "table" then
		for k, v in pairs(parent) do if v == obj and type(k) == "string" then return k end end
	end
	return "?"
end

local function found(root, out, seen, path)
	if type(root) ~= "table" or seen[root] then return end
	seen[root] = true
	local nm = root.GetName and root:GetName()
	path = path .. "/" .. tostring(nm or keyOf(root.GetParent and root:GetParent(), root))
	for _, r in ipairs({ root:GetRegions() }) do
		if r.GetObjectType and r:GetObjectType() == "Texture" and r:IsShown() and not seen[r] then
			local name = fileOf(r)
			local a = r.GetAlpha and r:GetAlpha() or 1
			local _, _, _, va = r:GetVertexColor()
			if name and BAD[name] and a > 0 and (va == nil or va > 0) and not skip(path, name) then
				out[#out + 1] = name .. " " .. keyOf(root, r) .. " under " .. path .. " (" .. tostring(S[r] and S[r].layer) .. ")"
			end
		end
	end
	for _, c in ipairs({ root:GetChildren() }) do found(c, out, seen, path) end
end

-- (3.0.0) the light that walks round the window's edge is the window's own: on the line and outside it, never behind the glass or a
-- page (tests/v3_shell/glass_test.lua proves where)
local function walking(c)
	local g, out = c.W.UI.state.phone.glass, {}
	if not g then return out end
	for i = 1, #g.bloom do out[g.bloom[i]] = true end
	for i = 1, 4 do out[g.light.run[i]], out[g.light.bend[i].glint] = true, true end
	return out
end

-- (3.0.0) nobody online: Ride home's portal stands over its words. The light in the middle of the ring is that picture's own, as on the
-- driver's empty queue below; whatever else of the page has a glow is still found
local function homePortal(c)
	local home = c.W.UI.state.screens.home
	local empty = home and home.parts and home.parts.empty
	return empty and empty.portal
end

local function scan(c, extra, picture)
	local out, seen = {}, walking(c)
	if picture then seen[picture] = true end
	local ring = homePortal(c)
	if ring then seen[ring] = true end
	found(c.env.WuberFrame, out, seen, "")
	for _, f in ipairs(extra or {}) do found(f, out, seen, "") end
	return out
end

test("d1 b: the rider's phone draws no glow, shine or glowing outline", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	w:advance(2)
	local W = c.W
	W.UI.Toggle(true)
	w:advance(5)
	local Tips = W.Mod("UI.Tips")
	pcall(Tips.ShowNow)
	w:advance(2)
	ok(homePortal(c) and homePortal(c):IsShown(), "control: the portal of the empty Ride home")
	local extra = { Tips.Card and Tips.Card() or nil }
	local out = scan(c, extra)
	ok(#out == 0, #out .. " glow textures shown:\n  " .. table.concat(out, "\n  "))
	-- (guard) a glow behind a button of that same page is still a find
	local bell = W.UI.state.screens.home.main
	local halo = bell:CreateTexture(nil, "ARTWORK")
	halo:SetTexture("Interface\\AddOns\\Wuber\\Media\\glow")
	halo:SetAllPoints(bell)
	eq(#scan(c, extra), 1, "a glow behind the page's gold button is found")
	T.clean(w)
end)

test("d1 b: the driver's phone draws no glow, shine or glowing outline", function()
	local w = T.newWorld()
	local d = T.driver(w, T.TESTCHAR)
	w:advance(2)
	T.openDrive(d)
	w:advance(3)
	-- (3.0.0) nobody in the queue: a portal stands there (W.FX.Portal), and its light is that picture's own, inside the ring
	local portal = d.W.Driver.ui.console.empty.portal
	ok(portal and H.visible(portal), "control: the empty queue's portal")
	local out = scan(d, nil, portal)
	ok(#out == 0, #out .. " glow textures shown:\n  " .. table.concat(out, "\n  "))
	T.clean(w)
end)
