-- Theme/Tokens.lua (from the garage's search): the same widgets on screen with fewer game calls. A label's text is
-- measured only where the width is read, an empty label's anchors are not asked, a widget's type is asked once.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local EXPECTED = [[
short|grows|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short|kept|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short|kept two|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short|two|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short|max|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short|locked|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short|pinned|120.0 x 28.0|px 14 room 104.0 lines nil wrapped false|fits
short|unplaced|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
long|grows|364.0 x 28.0|px 12 room 348.0 lines nil wrapped false|fits
long|kept|100.0 x 28.0|px 11 room 84.0 lines nil wrapped false|cut need 378.0 room 84.0
long|kept two|100.0 x 46.0|px 11 room 84.0 lines 2 wrapped true|fits
long|two|364.0 x 46.0|px 14 room 348.0 lines 2 wrapped false|fits
long|max|150.0 x 28.0|px 11 room 134.0 lines nil wrapped false|cut need 378.0 room 134.0
long|locked|100.0 x 28.0|px 11 room 84.0 lines nil wrapped false|cut need 378.0 room 84.0
long|pinned|120.0 x 28.0|px 11 room 104.0 lines nil wrapped false|cut need 378.0 room 104.0
long|unplaced|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short again|grows|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short again|kept|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short again|kept two|100.0 x 28.0|px 14 room 84.0 lines 2 wrapped false|fits
short again|two|100.0 x 28.0|px 14 room 84.0 lines 2 wrapped false|fits
short again|max|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short again|locked|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
short again|pinned|120.0 x 28.0|px 14 room 104.0 lines nil wrapped false|fits
short again|unplaced|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
empty|grows|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
empty|kept|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
empty|kept two|100.0 x 28.0|px 14 room 84.0 lines 2 wrapped false|fits
empty|two|100.0 x 28.0|px 14 room 84.0 lines 2 wrapped false|fits
empty|max|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
empty|locked|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
empty|pinned|120.0 x 28.0|px 14 room 104.0 lines nil wrapped false|fits
empty|unplaced|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
middle|grows|130.0 x 28.0|px 14 room 114.0 lines nil wrapped false|fits
middle|kept|100.0 x 28.0|px 11 room 84.0 lines nil wrapped false|fits
middle|kept two|100.0 x 46.0|px 14 room 84.0 lines 2 wrapped true|fits
middle|two|130.0 x 28.0|px 14 room 114.0 lines 2 wrapped false|fits
middle|max|130.0 x 28.0|px 14 room 114.0 lines nil wrapped false|fits
middle|locked|100.0 x 28.0|px 11 room 84.0 lines nil wrapped false|fits
middle|pinned|120.0 x 28.0|px 12 room 104.0 lines nil wrapped false|fits
middle|unplaced|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
refreshed|grows|130.0 x 28.0|px 14 room 114.0 lines nil wrapped false|fits
refreshed|kept|100.0 x 28.0|px 11 room 84.0 lines nil wrapped false|fits
refreshed|kept two|100.0 x 46.0|px 14 room 84.0 lines 2 wrapped true|fits
refreshed|two|130.0 x 28.0|px 14 room 114.0 lines 2 wrapped false|fits
refreshed|max|130.0 x 28.0|px 14 room 114.0 lines nil wrapped false|fits
refreshed|locked|100.0 x 28.0|px 11 room 84.0 lines nil wrapped false|fits
refreshed|pinned|120.0 x 28.0|px 12 room 104.0 lines nil wrapped false|fits
refreshed|unplaced|100.0 x 28.0|px 14 room 84.0 lines nil wrapped false|fits
]]

local LONG = "Ride to Thunder Bluff now please, it is a long way"
local KINDS = {
	{ "grows", {} },
	{ "kept", { grow = false } },
	{ "kept two", { grow = false, lines = 2, tall = true } },
	{ "two", { lines = 2, tall = true } },
	{ "max", { max = 150 } },
	{ "locked", {}, locked = true },
	{ "pinned", {}, pinned = true },
	{ "unplaced", {}, unplaced = true },
}

local function setUp()
	local w = T.newWorld()
	local c = w:addClient(T.BOB, { spot = "Ratchet", class = "MAGE", addons = { "Wuber" } })
	w:advance(2)
	return w, c, c.W, c.env
end

local function build(TH, env)
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(400, 600)
	host:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	local made = {}
	for i, k in ipairs(KINDS) do
		local f = env.CreateFrame("Frame", nil, host)
		f:SetSize(100, 28)
		if k.pinned then
			f:SetPoint("TOPLEFT", host, "TOPLEFT", 20, -i * 50)
			f:SetPoint("TOPRIGHT", host, "TOPLEFT", 140, -i * 50)
		elseif not k.unplaced then
			f:SetPoint("TOPLEFT", host, "TOPLEFT", 20, -i * 50)
		end
		local fs = TH.Text(f, "body", "white", "CENTER")
		fs:SetPoint("LEFT", f, "LEFT", 8, 0)
		fs:SetPoint("RIGHT", f, "RIGHT", -8, 0)
		local opts = {}
		for n, v in pairs(k[2]) do opts[n] = v end
		local box = TH.Box(fs, f, opts)
		if k.locked then box.locked = true end
		made[i] = { name = k[1], f = f, fs = fs }
	end
	return made
end

local function snapshot(TH, made, what, out)
	for _, m in ipairs(made) do
		local fs, f = m.fs, m.f
		local e = fs.wuberFail
		out[#out + 1] = ("%s|%s|%.1f x %.1f|px %s room %s lines %s wrapped %s|%s"):format(what, m.name, f:GetWidth(), f:GetHeight(),
			tostring(fs.wuberPx), fs.wuberBoxRoom and ("%.1f"):format(fs.wuberBoxRoom) or "-", tostring(fs.wuberLines),
			tostring(fs.wuberWrapped), e and ("cut need %.1f room %.1f"):format(e.need, e.room or -1) or "fits")
	end
end

test("perf: every kind of box takes the same width, height, size and cut report as before", function()
	local w, c, W, env = setUp()
	local TH, out = W.Theme, {}
	local made = build(TH, env)
	local function all(text, what)
		for _, m in ipairs(made) do m.fs:SetText(text) end
		w:advance(0.2)
		snapshot(TH, made, what, out)
	end
	all("Go", "short")
	all(LONG, "long")
	all("Go", "short again")
	all("", "empty")
	all("Ride to Ratchet", "middle")
	TH.RefreshText()
	w:advance(0.2)
	snapshot(TH, made, "refreshed", out)
	local got = table.concat(out, "\n") .. "\n"
	eq(got, EXPECTED, "the boxes")
	T.clean(w)
end)

test("perf: a box is measured only where the width is read, an empty label's anchors are not asked", function()
	local w, c, W, env = setUp()
	local TH = W.Theme
	local made = build(TH, env)
	local n, real = 0, TH.FitWidth
	TH.FitWidth = function(...) n = n + 1 return real(...) end
	local function measured(i, text)
		n = 0
		made[i].fs:SetText(text)
		return n
	end
	local kept, locked, pinned, grows = measured(2, "Ratchet"), measured(6, "Ratchet"), measured(7, "Ratchet"), measured(1, "Ratchet")
	TH.FitWidth = real
	eq(kept, 0, "a box that never grows: not measured")
	eq(locked, 0, "a locked box: not measured")
	eq(pinned, 0, "a box pinned on both sides: not measured")
	ok(grows >= 1, "a box that grows is measured")

	local f = env.CreateFrame("Frame", nil, env.UIParent)
	local fs = TH.Text(f, "body", "white")
	fs:SetPoint("LEFT", f, "LEFT", 0, 0)
	fs:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	local asked, num = 0, fs.GetNumPoints
	fs.GetNumPoints = function(...) asked = asked + 1 return num(...) end
	fs:SetText("")
	eq(asked, 0, "an empty label: its anchors are not asked")
	T.clean(w)
end)

test("perf: a widget's object type is asked once, and the pill fill keeps its art", function()
	local w, c, W, env = setUp()
	local TH = W.Theme
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	local fs = f:CreateFontString(nil, "OVERLAY")
	local asked, real = 0, fs.GetObjectType
	fs.GetObjectType = function(...) asked = asked + 1 return real(...) end
	eq(TH.Try(fs, "GetObjectType"), "FontString", "the type")
	eq(TH.Try(fs, "GetObjectType"), "FontString", "the same again")
	eq(TH.Try(f, "GetObjectType"), "Frame", "another widget has its own")
	eq(asked, 1, "asked once")
	eq(TH.Try(nil, "GetObjectType"), nil, "nothing")
	eq(TH.Try({}, "GetObjectType"), nil, "no such method")

	local ref = f:CreateTexture()
	ref:SetTexture(TH.MEDIA .. "pill")
	local pill = TH.PillFill(f, "card", 24)
	local want = { { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }
	for i, t in ipairs(pill.parts) do
		local c = { t:GetTexCoord() }
		local r = #c == 8 and c[5] or c[2]
		local bottom = c[4]
		local top = #c == 8 and c[2] or c[3]
		eq(("%.2f %.2f %g %g"):format(c[1], r, top, bottom), ("%.2f %.2f 0 1"):format(want[i][1], want[i][2]), "part " .. i)
		eq(t:GetTexture(), ref:GetTexture(), "part " .. i .. " texture")
	end
	T.clean(w)
end)
