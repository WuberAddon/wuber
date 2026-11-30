-- Tests that the box-on-box rule in tests/layout/engine.lua treats a box partly covered by a
-- shown modal sheet as covered by the sheet, without hiding ordinary box-on-box overlaps.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state
local root = T.root or H.root
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)

local function screen()
	local w = T.newWorld()
	local c = w:addClient("Sheet Cover", { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true, screenW = 1000, screenH = 800 })
	local env = c.env
	local function frame(parent, x, y, wd, ht, solid)
		local f = env.CreateFrame("Frame", nil, parent or env.UIParent)
		f:SetPoint("BOTTOMLEFT", parent or env.UIParent, "BOTTOMLEFT", x, y)
		f:SetSize(wd, ht)
		S[f].lcTag = "Wuber"
		if solid then
			local t = f:CreateTexture(nil, "BACKGROUND")
			t:SetAllPoints(f)
			t:SetColorTexture(0.1, 0.1, 0.1, 1)
		end
		return f
	end
	return w, c, frame
end

local function kinds(out)
	local k = {}
	for _, h in ipairs(out) do k[h.kind] = (k[h.kind] or 0) + 1 end
	return k
end

local function list(out)
	local s = {}
	for _, h in ipairs(out) do s[#s + 1] = h.kind .. ": " .. h.what .. " " .. h.detail end
	return table.concat(s, "\n  ")
end

test("layout engine: a box partly covered by a shown sheet does not report boxes", function()
	local _, c, frame = screen()
	local win = frame(nil, 100, 100, 300, 400, true)
	local pageBox = frame(win, 10, 100, 280, 250, true)
	local sh = frame(win, 0, 0, 300, 320, false)
	sh:SetFrameLevel(win:GetFrameLevel() + 20)
	local dim = frame(sh, 0, 0, 300, 320, true)
	local scard = frame(sh, 20, 40, 260, 240, true)
	scard:SetFrameLevel(dim:GetFrameLevel() + 5)
	sh.dim = dim
	sh.card = scard
	local out = E.check(c, { chrome = { win = win, own = {} } })
	eq(kinds(out).boxes or 0, 0, "sheet partly covering pageBox should not report boxes:\n  " .. list(out))
end)

test("layout engine: two ordinary overlapping boxes with no sheet still report boxes", function()
	local _, c, frame = screen()
	local win = frame(nil, 100, 100, 300, 400, true)
	local boxA = frame(win, 10, 100, 200, 80, true)
	local boxB = frame(win, 80, 130, 200, 80, true)
	boxB:SetFrameLevel(boxA:GetFrameLevel() + 5)
	local out = E.check(c, { chrome = { win = win, own = {} } })
	ok((kinds(out).boxes or 0) >= 1, "ordinary overlapping boxes should report boxes:\n  " .. list(out))
end)
