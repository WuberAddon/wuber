-- tests/v3_art/pictures_test.lua: the pictures of version 3 and the mark that says they are there (Theme/Pictures.lua, T.ART and
-- T.HasArt in Theme/Tokens.lua). Every picture the table names lies in Media/v3 at the size the table says. After a start of the
-- game everything is drawn with them. After an update and a /reload, when the game still has the file list of the older version,
-- nothing asks for one of them. tools/art/test_make_v3_art.py proves what is IN the pictures, and that the table is theirs.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local FOLDER = H.ADDONS.Wuber .. "/Media/v3/"
local KINDS = { "plain", "raised", "alert", "warn", "gold", "vig", "founder", "sheet", "float" }

-- the file list of an older version: that of 2.9.0 (tests/attacks/files_290.txt), or today's without the mark (2.9.5's)
local function list290()
	local old = {}
	for line in io.lines(T.dir .. "/attacks/files_290.txt") do old[(line:gsub("%s+$", ""))] = true end
	return function(file) return old[file] == true end
end
local function list295() return function(file) return file ~= "Theme/Pictures.lua" end end

-- fn() with a game that knows only the files keep(file) says yes to
local function withList(keep, fn)
	local real = H.tocFiles
	local left = 0
	H.tocFiles = function(addon, ...)
		local files, dir = real(addon, ...)
		if addon ~= "Wuber" then return files, dir end
		local out = {}
		for _, f in ipairs(files) do if keep(f) then out[#out + 1] = f else left = left + 1 end end
		return out, dir
	end
	local good, c = pcall(fn)
	H.tocFiles = real
	if not good then error(c, 0) end
	ok(left > 0, "control: a file is missing")
	return c
end

local function isNew(path) return tostring(path):find("\\Media\\v3\\", 1, true) ~= nil end
-- how many textures and masks of this game hold a new picture, and the first of them
local function newOnes(c)
	local n, first = 0, nil
	for _, t in ipairs(c.widgets) do
		local s = S[t]
		if s and isNew(s.texture) then n, first = n + 1, first or tostring(s.texture) end
	end
	return n, first
end
-- (the soft shadow under a floating card is the older one in both cases: Theme/Tokens.lua draws it with that)
local SHADOW = "\\Media\\shadow"
local function pictures(frame)
	local new, old = 0, 0
	for _, t in ipairs({ frame:GetRegions() }) do
		local p = t:IsShown() and t.GetTextureFilePath and t:GetTextureFilePath() or nil
		if p and p ~= "" and p:sub(-#SHADOW) ~= SHADOW then if isNew(p) then new = new + 1 else old = old + 1 end end
	end
	return new, old
end

-- every tab of the window and its settings, in an ordinary, a light and a living theme; then a card of each kind, a portal and a
-- living theme's glass. Answers the cards' pictures (new, old), the portal, the glass and how many new ones the window itself holds
local function look(w, c)
	local W = c.W
	local Th, UI = W.Theme, W.UI
	W.db.fx = "full"
	W.Fire("SETTINGS", "fx")
	UI.Toggle(true)
	w:advance(1)
	local seen = 0
	for _, theme in ipairs({ "classic", "daylight", "frost" }) do
		W.db.theme = theme
		Th.ApplyTheme(theme, true)
		W.Fire("SETTINGS", "theme")
		for _, tab in ipairs(UI.state.tabs) do
			if UI.SelectTab(tab.name) then seen = seen + 1 end
			w:advance(0.5)
		end
		UI.Show("settings")
		w:advance(0.5)
		UI.Show("home")
		w:advance(0.5)
	end
	ok(seen >= 6, "control: the tabs were looked at: " .. seen)
	local own = newOnes(c)
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetPoint("CENTER") host:SetSize(360, 640)
	local new, old = 0, 0
	for _, kind in ipairs(KINDS) do
		local a, b = pictures(Th.Card(host, 300, 120, { kind = kind }))
		ok(a + b >= 9, kind .. ": the card is drawn")
		new, old = new + a, old + b
	end
	local portal = W.FX.Portal(host, 220, { ring = true, dots = 2 })
	portal:SetPoint("CENTER", host, "CENTER", 0, 0)
	local glass = W.FX.Motion.LivingGlass(host, { corner = 33 })
	w:advance(1)
	return new, old, portal, glass, own
end
local function file(t) return tostring(S[t].texture):match("Media\\(.+)$") end

local function fine(w, c, what)
	eq(#w.errors, 0, what .. ": no error: " .. tostring(w.errors[1]))
	eq(c.W.lastError, nil, what .. ": and none that was caught")
	for path in pairs(w.missingFiles) do ok(false, what .. ": a picture that is not there: " .. path) end
end

local function checkNew(w, c, what)
	eq(c.W.Theme.PICTURES, 3, what .. ": the mark")
	eq(c.W.Theme.HasArt(), true, what .. ": T.HasArt")
	local new, old, portal, glass, own = look(w, c)
	ok(own > 0, what .. ": the window's own pages have some of them too: " .. own)
	eq(old, 0, what .. ": no older picture on a card") ok(new >= 9 * 9, what .. ": every kind of card is drawn with the new ones: " .. new)
	ok(file(portal.swirl):find("^v3\\swirl_%d+$"), what .. ": the grey swirl: " .. file(portal.swirl)) -- (which step: v3_foundation/portal_test)
	ok(file(portal.runes):find("^v3\\runes_%d+$"), what .. ": its ring: " .. file(portal.runes))
	for k = 1, 3 do eq(file(glass.pieces[k][6]), "v3\\" .. c.W.Theme.ART.layer["frost_" .. k][1], what .. ": Frost's own layer " .. k) end
	fine(w, c, what)
end
local function checkOld(w, c, what)
	eq(c.W.Theme.PICTURES, nil, what .. ": no mark")
	ok(type(c.W.Theme.ART) == "table", what .. ": control: the table is there all the same")
	eq(c.W.Theme.HasArt(), false, what .. ": T.HasArt")
	local new, old, portal, glass = look(w, c)
	eq(new, 0, what .. ": no new picture on a card") ok(old >= 9 * 9, what .. ": the older ones draw every kind: " .. old)
	eq(file(portal.swirl), "portal_still", what .. ": the swirl of 2.9") eq(file(portal.runes), "fx\\runes", what .. ": its ring")
	for k = 1, 3 do ok(file(glass.pieces[k][1]):find("^skins\\"), what .. ": 2.9's layer " .. k) end
	local n, first = newOnes(c)
	eq(n, 0, what .. ": no part of the addon holds a new picture: " .. tostring(first))
	fine(w, c, what)
end

for _, side in ipairs({ "rider", "driver" }) do
	test("v3 pictures: after a start of the game the mark is there and the " .. side .. "'s window, cards, portal and glass are drawn with them", function()
		local w = T.newWorld()
		local c = side == "rider" and T.rider(w, T.TESTCHAR) or T.driver(w, T.ANITA)
		T.settle(w)
		checkNew(w, c, side)
		T.clean(w)
	end)
	for _, old in ipairs({ { "2.9.0", list290 }, { "2.9.5", list295 } }) do
		test("v3 pictures: with the file list of " .. old[1] .. " the " .. side .. " sees the older pictures and no error; the restart brings the new ones", function()
			local w = T.newWorld()
			local c = withList(old[2](), function() return side == "rider" and T.rider(w, T.TESTCHAR) or T.driver(w, T.ANITA) end)
			T.settle(w)
			checkOld(w, c, side .. ", " .. old[1])
			c = w:reload(c)
			w:advance(15)
			checkNew(w, c, side .. ", after the restart")
			T.clean(w)
		end)
	end
end

---------------------------------------------------------------------------
-- The table and the files
---------------------------------------------------------------------------

-- the size a picture says it has; nil when it is not there. (32-bit TGA, run-length packed: what the game is known to read)
local function sizeOf(name)
	local f = io.open(FOLDER .. name .. ".tga", "rb")
	if not f then return nil end
	local b = { f:read(18):byte(1, 18) }
	f:close()
	eq(b[3], 10, name .. ": run-length packed") eq(b[17], 32, name .. ": 32 bits")
	return b[13] + b[14] * 256, b[15] + b[16] * 256
end

test("v3 pictures: every picture T.ART leads to is there, at the size it says, and every place lies inside its sheet", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local A = c.W.Theme.ART
	local wanted = 0
	local function want(name, wide, tall)
		local x, y = sizeOf(name)
		ok(x, name .. " is missing") eq(x, wide, name .. ": its width") eq(y, tall or wide, name .. ": its height")
		wanted = wanted + 1
	end
	local known = { sheet = true, layer = true, hole = true }
	for _, name in ipairs({ "disc", "runes", "swirl", "streak" }) do
		known[name] = true
		for i = 1, #A[name], 2 do
			want(name .. "_" .. A[name][i], A[name][i + 1])
			ok(A[name][i] <= A[name][i + 1], name .. ": the drawing fits its picture")
		end
	end
	for i = 1, #A.hole, 2 do want(("hole_%d_%d"):format(A.hole[i] * 1000 + 0.5, A.hole[i + 1]), A.hole[i + 1]) end
	for _, name in ipairs({ "corner", "edge", "edge_thick", "glyph", "mark", "mark_big" }) do want(name, A.sheet) end
	for id, l in pairs(A.layer) do
		want(l[1], 512)
		ok(l[1] == "layer_" .. id or l[1] == "layer_" .. id .. "_own", id .. ": its own layer")
		if l[1] ~= "layer_" .. id then want("layer_" .. id, 512) end -- (the white one, for a colour of the player's own)
	end
	for _, name in ipairs({ "fall", "glow", "runes_glow", "discglow", "vig", "wave", "shadow" }) do want(name, 256) end
	want("spark", 64) want("grain", 128) want("dust", 512) want("sweep", 512) want("fade", 8, 256)
	ok(wanted > 90, "control: " .. wanted .. " pictures")
	-- the places
	local places = 0
	for kind, text in pairs(A) do
		if type(text) == "string" then
			for part in text:gmatch("%S+") do
				local n, x, y, more = part:match("^(%d+)=(%d+),(%d+)(.*)$")
				ok(n, kind .. ": " .. part)
				local wide, tall = more:match("^,(%d+),(%d+)$")
				ok(more == "" or wide, kind .. ": " .. part)
				n, x, y = tonumber(n), tonumber(x), tonumber(y)
				ok(x >= 1 and y >= 1 and x + (tonumber(wide) or n) < A.sheet and y + (tonumber(tall) or n) < A.sheet, kind .. " " .. part .. " lies in its sheet")
				places = places + 1
			end
		else
			ok(known[kind], "a part of the table this test does not know: " .. tostring(kind))
		end
	end
	ok(places > 1000, "control: " .. places .. " places")
	T.clean(w)
end)
