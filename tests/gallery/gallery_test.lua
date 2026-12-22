-- Tests of the gallery (tests/gallery/README.md): the declared screens, their real parent, the "outside" rule, the drawing lists,
-- and that the layout check stops on a broken declaration. lua tests/run.lua --files=gallery/gallery_test
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state
local root = T.root or H.root
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
local Inside = assert(loadfile(root .. "/tests/layout/inside.lua"))(H, E)
local Scene = assert(loadfile(root .. "/tests/gallery/scene.lua"))(H, E)
local Wear = dofile(root .. "/tests/gallery/wear.lua")
local function declared(folder)
	local D = assert(loadfile(root .. "/tests/gallery/declared.lua"))(H, root)
	if folder then D.use(root .. "/tests/gallery/fixtures/" .. folder) end
	return D
end

---------------------------------------------------------------------------
-- Declarations
---------------------------------------------------------------------------

test("gallery: every declared screen is well written", function()
	local D = declared()
	ok(#D.list() > 0, "at least one screen is declared")
	eq(table.concat(D.problems, "\n"), "", "declarations with a mistake")
end)

test("gallery: a mistake in a declaration is named", function()
	local D = declared()
	local function good(more)
		local d = { id = "x", files = { "UI/Rider/Trips.lua" }, open = function() end, frame = function() end, states = { { id = "a" } } }
		for k, v in pairs(more or {}) do d[k] = v end
		return d
	end
	eq(table.concat(D.check(good(), "x"), "; "), "", "a good one")
	local function says(d, words)
		local got = table.concat(D.check(d, "x"), "; ")
		ok(got:find(words, 1, true), ("wanted %q, got %q"):format(words, got))
	end
	says("no table", "must return a table")
	says(good({ stats = {} }), "unknown field stats")
	says(good({ id = "y" }), "id must be the file's name (x)")
	says(good({ files = { "UI/NoSuch.lua" } }), "no Wuber/UI/NoSuch.lua")
	says(good({ open = "Trips" }), "open must be a function")
	says(good({ parent = "phone" }), "parent is")
	says(good({ views = { "wide" } }), "not wide")
	says(good({ states = { { id = "a" }, { id = "a" } } }), "two states called a")
	says(good({ states = { { id = "a", show = { "Trips" } } } }), "unknown field show")
	says(good({ allow = { { kind = "cut" } } }), "needs a kind and a reason")
	says(good({ allow = { { kind = "cut", reason = "meant to be so", screen = "x" } } }), "unknown field screen")
	local d = good()
	d.frame = nil
	says(d, "frame is missing")
end)

test("gallery: a changed file leads to its declared screen", function()
	local D = declared()
	eq(table.concat(D.forFile("UI/Rider/Trips.lua"), ","), "trips.", "Trips.lua")
	eq(#D.forFile("UI/Window.lua"), 0, "a file no declaration names")
end)

---------------------------------------------------------------------------
-- Nothing outside its parent
---------------------------------------------------------------------------

local function screen()
	local w = T.newWorld()
	local c = w:addClient("Lay Out", { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true, screenW = 1000, screenH = 800 })
	local function frame(kind, parent, x, y, wd, ht, solid)
		local f = c.env.CreateFrame(kind, nil, parent or c.env.UIParent)
		f:SetPoint("BOTTOMLEFT", parent or c.env.UIParent, "BOTTOMLEFT", x, y)
		f:SetSize(wd, ht)
		S[f].lcTag = "Wuber"
		if solid then
			local t = f:CreateTexture(nil, "BACKGROUND")
			t:SetAllPoints(f)
			t:SetColorTexture(0.1, 0.1, 0.1, 1)
		end
		return f
	end
	local function text(parent, x, y, s)
		local fs = parent:CreateFontString(nil, "OVERLAY")
		fs:SetFont("Fonts\\FRIZQT__.TTF", 12)
		fs:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, y)
		fs:SetText(s)
		S[fs].lcTag = "Wuber"
		return fs
	end
	return c, frame, text
end
local function outside(c, within)
	local out = {}
	for _, h in ipairs(Inside.judge(c, E.scan(c), within)) do out[#out + 1] = h.what .. ": " .. h.detail end
	return table.concat(out, "\n")
end

test("gallery outside: what stands past its card, its window or its button is told", function()
	local c, frame, text = screen()
	local win = frame("Frame", nil, 100, 100, 400, 400, true)
	local card = frame("Frame", win, 20, 200, 200, 80, true)
	text(card, 10, 10, "inside")
	local b = frame("Button", card, 10, 40, 100, 24, true)
	eq(outside(c), "", "all inside")
	b:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 130, 40)
	ok(outside(c):find("30 past the right edge", 1, true), "a button past its card: " .. outside(c))
	c, frame, text = screen()
	win = frame("Frame", nil, 100, 100, 400, 400, true)
	b = frame("Button", win, 350, 10, 100, 24)
	ok(outside(c):find("50 past the right edge", 1, true), "a button past its window: " .. outside(c))
	b:Hide()
	eq(outside(c), "", "a hidden one is not on the screen")
	text(win, 380, 10, "runs out of the window")
	ok(outside(c):find("past the right edge", 1, true), "a text past its window: " .. outside(c))
end)

test("gallery outside: a holder that draws nothing is no edge, and a scroll view cuts", function()
	local c, frame, text = screen()
	local win = frame("Frame", nil, 100, 100, 400, 400, true)
	local holder = frame("Frame", win, 20, 200, 10, 10)
	frame("Button", holder, 20, 0, 60, 24, true)
	eq(outside(c), "", "a button beside an icon")
	local view = frame("Frame", win, 0, 20, 400, 100)
	view:SetClipsChildren(true)
	local page = frame("Frame", view, 0, -300, 400, 400)
	frame("Button", page, 10, 5, 100, 24, true)
	eq(outside(c), "", "scrolled out of its view, so not on the screen")
end)

test("gallery outside: a declared screen keeps to its own frame", function()
	local c, frame, text = screen()
	local win = frame("Frame", nil, 100, 100, 400, 400, true)
	local page = frame("Frame", win, 100, 100, 200, 200)
	text(page, 10, -30, "under the page")
	eq(outside(c), "", "inside the window")
	ok(outside(c, page):find("past the bottom edge", 1, true), "but not inside its own page: " .. outside(c, page))
end)

---------------------------------------------------------------------------
-- The drawing list
---------------------------------------------------------------------------

test("gallery scene: the drawing holds what shows, in its colours", function()
	local c, frame, text = screen()
	local win = frame("Frame", nil, 100, 100, 400, 300, true)
	text(win, 10, 10, "|cffff0000red|r and plain")
	text(win, 10, 40, "hidden words"):Hide()
	local scene = Scene.take(c)
	local words, boxes = {}, 0
	for _, i in ipairs(scene.items) do if i.k == "text" then words[#words + 1] = E.plain(i.text) else boxes = boxes + 1 end end
	eq(table.concat(words, "|"), "red and plain", "the words")
	eq(boxes, 1, "the window's fill")
	eq(scene.crop[1] < 100 and scene.crop[3] > 500, true, "the picture holds the whole window")
	local runs = Scene.runs("|cffff0000red|r and plain", { "red and plain" })[1]
	eq(runs[1].t .. "/" .. tostring(runs[1].c and runs[1].c[1]), "red/1", "the first run is red")
	eq(runs[2].t .. "/" .. tostring(runs[2].c), " and plain/nil", "the rest has the text's own colour")
end)

---------------------------------------------------------------------------
-- Themes and looks
---------------------------------------------------------------------------

test("gallery wear: themes and looks are Wuber's own tables, and an unknown one is refused", function()
	local put = {}
	local W = { Theme = { THEMES = { night = {}, classic = {}, extra = {} }, THEME_ORDER = { "classic", "night" }, SetTheme = function(id) put[#put + 1] = id end } }
	eq(table.concat(Wear.themes(W), ","), "classic,night,extra", "in the players' order, the rest after it")
	eq(#Wear.looks(W), 0, "no look table yet")
	eq(Wear.put(W, { theme = "night" }), true, "a theme")
	eq(Wear.put(W, nil), false, "nothing asked")
	local good, why = pcall(Wear.put, W, { theme = "nigth" })
	ok(not good and why:find("classic, night, extra", 1, true), "a typing mistake: " .. tostring(why))
	good, why = pcall(Wear.put, W, { look = "one" })
	ok(not good and why:find("none yet", 1, true), "no look yet: " .. tostring(why))
	W.Theme.LOOKS, W.Theme.LOOK_ORDER = { one = {}, two = {} }, { "two", "one" }
	W.Theme.SetLook = function(id) put[#put + 1] = id end
	eq(table.concat(Wear.looks(W), ","), "two,one", "the look table, once there is one")
	Wear.put(W, { look = "two", theme = "classic" })
	eq(table.concat(put, ","), "night,two,classic", "each one was put on")
end)

---------------------------------------------------------------------------
-- The whole way, through the layout check itself (a process of its own: it brings its own fonts)
---------------------------------------------------------------------------

local LUA = arg and arg[-1] or "lua5.1"
local function q(s) return '"' .. s .. '"' end
local function layout(args)
	local cmd = q(LUA) .. " " .. q(root .. "/tools/layout-check.lua") .. " --config 1920x1080@1 " .. args .. " 2>&1"
	if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end
	local p = assert(io.popen(cmd))
	local text = p:read("*a")
	p:close()
	return text, text:match("GAUNTLET layout result=(%a+)"), tonumber(text:match("shots=(%d+)"))
end

test("gallery: each mistake in a screen is caught, and the good one passes", function()
	local text, result = layout("--declared " .. q(root .. "/tests/gallery/fixtures/cases") .. " --screen cases.")
	local function line(id, ...)
		for l in text:gmatch("[^\n]+") do
			local all = l:find("cases." .. id .. "/folded", 1, true) ~= nil
			for _, x in ipairs({ ... }) do all = all and l:find(x, 1, true) ~= nil end
			if all then return true end
		end
		return false
	end
	ok(not line("good"), "the good state has no problem:\n" .. text)
	ok(line("hidden", "parent: the screen itself is hidden"), "a hidden screen:\n" .. text)
	ok(line("elsewhere", "parent: the screen is not inside Wuber's window"), "a frame outside the window:\n" .. text)
	ok(line("nothing", "parent: frame(g) did not return"), "no frame:\n" .. text)
	ok(line("missing", "missing:", "Gold Rider"), "words that are not there:\n" .. text)
	ok(line("under", "missing:", "New rider"), "words under another page:\n" .. text)
	ok(line("covered", "covered: button covered"), "a button under a card:\n" .. text)
	ok(line("makes", "never makes a frame"), "a frame the declaration made:\n" .. text)
	ok(line("shows", "Show: a declaration never places"), "a frame the declaration showed:\n" .. text)
	ok(line("tailmakes", "never makes a frame"), "a frame made as the last thing it does:\n" .. text)
	ok(line("tail", "Show: a declaration never places"), "the same as the last thing it does:\n" .. text)
	ok(text:find("cases.narrow/unfolded[^\n]*parent: the window is"), "a screen that does not open wide:\n" .. text)
	ok(line("moves", "SetPoint: a declaration never places"), "a frame the declaration moved:\n" .. text)
	eq(result, "error", "a run with broken states")
end)

test("gallery: a broken declaration stops the run, also when another screen was asked for", function()
	local text, result = layout("--declared " .. q(root .. "/tests/gallery/fixtures/broken") .. " --screen fine.")
	eq(result, "error", "the run")
	ok(text:find("broken.lua: unknown field stats", 1, true), "it says which file and why:\n" .. text)
end)

test("gallery: a screen nobody declared is an error, not a pass", function()
	local text, result = layout("--screen nosuchscreen.")
	ok(result ~= "pass", "the run:\n" .. text)
end)

test("gallery: the real Trips screen passes in two themes, and a theme that does not exist is an error", function()
	local text, result, shots = layout("--screen trips.empty --themes classic,fel")
	eq(result, "pass", text)
	eq(shots, 4, "two widths, two themes:\n" .. text)
	text, result = layout("--screen trips.empty --themes nosuch")
	eq(result, "error", "an unknown theme:\n" .. text)
	ok(text:find("no theme called nosuch", 1, true), "it names the theme:\n" .. text)
end)
