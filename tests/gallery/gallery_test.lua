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
	local function allow(more)
		local a = { kind = "cut", state = "a", reason = "meant to be so" }
		for k, v in pairs(more) do a[k] = v end
		return good({ allow = { a } })
	end
	eq(table.concat(D.check(allow({ words = { "No trips yet" } }), "x"), "; "), "", "an exception for one text")
	eq(table.concat(D.check(allow({ kind = "outside", key = "^Trips%.lua:%d+ Frame outside Trips%.lua:%d+ medal$" }), "x"), "; "), "", "one for a named frame")
	says(allow({ state = "b", words = { "No trips yet" } }), "no state called b")
	says(good({ allow = { { kind = "cut", words = { "x1" }, reason = "meant to be so" } } }), "needs the state")
	says(allow({ key = "^Trips%.lua:%d+%(Tokens%.lua%) label" }), "a cut exception names its words")
	says(allow({ kind = "outside" }), "needs a key")
	says(allow({ kind = "outside", key = "^Trips%.lua:%d+%(Tokens%.lua%) " }), "takes the whole file")
	says(allow({ words = { "%s" } }), "names no word")
	says(good({ states = { { id = "a", shows = { { "Trips", whole = true } } } } }), "unknown field whole")
	local d = good()
	d.frame = nil
	says(d, "frame is missing")
end)

test("gallery: a changed file leads to its declared screen", function()
	local D = declared()
	eq(table.concat(D.forFile("UI/Rider/Trips.lua"), ","), "trips.,trips_shelf.", "Trips.lua: the page, and the shelf that lies on it")
	eq(select(2, D.forFile("UI/Rider/Trips.lua")), false, "the month's recap uses it too, and has no declared screen: every other screen is drawn as well")
	eq(table.concat(D.forFile("UI/Rider/Shelf.lua"), ","), "trips_shelf.", "Shelf.lua")
	eq(#D.forFile("Net/Base.lua"), 0, "a file no declaration names")
	D = declared("shared")
	eq(table.concat(D.forFile("UI/Kit.lua"), ","), "kit.", "a shared file named by a declaration")
	ok(not select(2, D.forFile("UI/Kit.lua")), "still draws every other screen")
end)

test("gallery words: a text is the whole text, what Wuber fills in is anything, and part must be asked for", function()
	local Words = assert(loadfile(root .. "/tests/gallery/words.lua"))(E)
	local W = { L = { ["New rider"] = "Neuer Fahrgast", ["%s more to %s"] = "noch %1$s bis %2$s" } }
	eq(Words.is(W, "New rider", "|cffffffffNeuer  Fahrgast|r"), true, "in the client's language, colours and spaces aside")
	eq(Words.is(W, "New rider", "Neuer Fahrgastplatz"), false, "a longer word")
	eq(Words.is(W, "%s more to %s", "noch 9 bis Bronze"), true, "filled in")
	eq(Words.is(W, "%s more to %s", "40 Fahrten, noch 9 bis Bronze"), false, "with words before it")
	eq(Words.is(W, { "%s more to %s", part = true }, "40 Fahrten, noch 9 bis Bronze"), true, "part of a line")
	eq(Words.is(W, "100%% (sure)", "100% (sure)"), true, "signs are only signs")
	W.PlaceLabel = function(place) return place == "Winterspring" and "Winterquell" or place end
	eq(Words.is(W, { "Winterspring", place = true }, "Winterquell"), true, "a place, by its name in the client's language")
	eq(Words.is(W, { "Winterspring", place = true }, "Winterspring"), false, "and not by the English one")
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

-- (3.0.0) tests/gallery/scene.lua changes the fake game of the whole process. When its one keyboard held in every world, the click walk
-- rider3 found another control name after any test that had loaded the layout check, and was red in one part of the hosted suite only.
test("gallery scene: the one keyboard holds in a world that is drawn, and a test after it finds the fake game as it was", function()
	for _, drawn in ipairs({ true, false }) do
		local c, frame = screen()
		c.world.oneKeyboard = drawn or nil
		local one, two = frame("EditBox", nil, 10, 10, 100, 20), frame("EditBox", nil, 10, 40, 100, 20)
		one:SetFocus()
		two:SetFocus()
		eq(two:HasFocus(), true, "the second box has the keyboard")
		eq(one:HasFocus(), not drawn, "the first box, drawn " .. tostring(drawn))
	end
end)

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

test("gallery outside: a window that draws nothing is no edge, what it lies on is", function()
	local c, frame, text = screen()
	local win = frame("Frame", nil, 100, 100, 400, 400, true)
	local card = frame("Frame", win, 20, 200, 200, 100, true)
	local over = frame("Button", nil, 130, 310, 180, 50) -- (the driver's big button, standing on the console's card)
	local fs = text(over, 10, 42, "taller than its button")
	eq(outside(c), "", "inside the card it lies on")
	fs:SetPoint("BOTTOMLEFT", over, "BOTTOMLEFT", 10, 90)
	ok(outside(c):find("past the top edge", 1, true), "past that card: " .. outside(c))
	c, frame, text = screen()
	local glass = frame("Frame", nil, 100, 100, 200, 100)
	local t = glass:CreateTexture(nil, "BACKGROUND")
	t:SetAllPoints(glass)
	t:SetColorTexture(1, 1, 1, 0.2)
	text(glass, 10, 95, "past the glass")
	ok(outside(c):find("past the top edge", 1, true), "a see-through window is an edge: " .. outside(c))
end)

test("gallery outside: a card scrolled away under a window holds nothing", function()
	local c, frame, text = screen()
	local win = frame("Frame", nil, 100, 100, 400, 400, true)
	local hero = frame("Frame", win, 20, 200, 200, 100, true)
	local view = frame("Frame", win, 0, 20, 400, 170)
	view:SetClipsChildren(true)
	local page = frame("Frame", view, 0, 0, 400, 400)
	local gone = frame("Frame", page, 20, 220, 190, 52, true) -- (it lies behind the button, all of it past the view's top edge)
	local over = frame("Button", nil, 122, 340, 186, 50) -- (the big button on the hero card)
	local fs = text(over, 10, 42, "taller than its button")
	eq(outside(c), "", "inside the hero card")
	view:SetClipsChildren(false)
	ok(outside(c):find("past the top edge", 1, true), "control: the same card in sight holds it: " .. outside(c))
	view:SetClipsChildren(true)
	fs:SetPoint("BOTTOMLEFT", over, "BOTTOMLEFT", 10, 60)
	ok(outside(c):find("past the top edge", 1, true), "past the hero card is told: " .. outside(c))
	ok(hero and gone, "drawn")
end)

test("gallery outside: a window whose own card fills it is its own edge", function()
	local c, frame, text = screen()
	frame("Frame", nil, 100, 100, 400, 400, true)
	local pop = frame("Frame", nil, 98, 200, 200, 100) -- (a window of its own that happens to stand 2 past the one behind it)
	local card = frame("Frame", pop, 0, 0, 200, 100, true)
	eq(outside(c), "", "the window behind it is not its holder")
	local button = frame("Button", pop, 150, 10, 80, 24, true)
	ok(outside(c):find("30 past the right edge", 1, true), "past its own card is told: " .. outside(c))
	button:Hide()
	text(card, 10, 95, "past its own card")
	ok(outside(c):find("past the top edge", 1, true), "and so is a text: " .. outside(c))
	c, frame, text = screen()
	local peg = frame("Frame", nil, 300, 300, 1, 1) -- (a card much bigger than the bare frame it hangs on)
	card = frame("Frame", peg, -100, -100, 200, 200, true)
	text(card, 10, 10, "inside the card")
	eq(outside(c), "", "the card is the edge, not the frame it hangs on")
end)

test("gallery outside: a button cut off at the side of its view, and a button with no size", function()
	local c, frame, text = screen()
	local win = frame("Frame", nil, 100, 100, 400, 400, true)
	local view = frame("Frame", win, 0, 20, 300, 300)
	view:SetClipsChildren(true)
	local b = frame("Button", view, 250, 50, 100, 24, true)
	ok(outside(c):find("50 cut off at the side", 1, true), "half a button: " .. outside(c))
	b:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 150, 290)
	eq(outside(c), "", "one that runs out at the top is scrolled into view")
	b = frame("Button", win, 50, 350, 0, 0)
	b:EnableMouse(true)
	text(b, 0, 0, "Claim now")
	ok(outside(c):find("a button without a size", 1, true), "only its words: " .. outside(c))
end)

test("gallery covered: two buttons on one spot, and a button half under something nobody sees", function()
	local Top = dofile(root .. "/tests/layout/topmost.lua")
	local function covered(c)
		local out = {}
		for _, h in ipairs(Top.hits(H, E, c)) do out[#out + 1] = h.detail end
		return table.concat(out, "\n")
	end
	local c, frame = screen()
	local win = frame("Frame", nil, 100, 100, 400, 400, true)
	local a = frame("Button", win, 50, 50, 120, 30, true)
	a:EnableMouse(true)
	eq(covered(c), "", "one button")
	frame("Button", win, 50, 50, 120, 30, true):EnableMouse(true)
	ok(covered(c):find("covered at its centre", 1, true), "another on the same spot: " .. covered(c))
	c, frame = screen()
	win = frame("Frame", nil, 100, 100, 400, 400, true)
	frame("Button", win, 50, 50, 120, 30, true):EnableMouse(true)
	local ghost = frame("Frame", win, 50, 50, 55, 30)
	ghost:EnableMouse(true)
	ok(covered(c):find("covered on its left", 1, true), "its left half: " .. covered(c))
	ghost:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 200, 50)
	eq(covered(c), "", "beside it")
	-- a page's button under a whole other page is not on the screen
	local page = frame("Frame", win, 0, 0, 400, 400, true)
	page:SetFrameLevel(50)
	page:EnableMouse(true)
	eq(covered(c), "", "under another page")
end)

test("gallery reach: a button the page never scrolls to is told", function()
	local Stage = assert(loadfile(root .. "/tests/gallery/stage.lua"))(H, E, { root = root })
	local c, frame = screen()
	local win = frame("Frame", nil, 100, 100, 400, 400, true)
	local view = frame("Frame", win, 0, 0, 400, 300)
	view:SetClipsChildren(true)
	view:EnableMouseWheel(true)
	local page, at, most = frame("Frame", view, 0, -300, 400, 600), 0, 300
	view:SetScript("OnMouseWheel", function(_, delta)
		at = math.max(0, math.min(most, at - delta * 60))
		page:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, -300 + at)
	end)
	frame("Button", page, 10, 20, 100, 24, true):EnableMouse(true)
	eq(#Stage.unreachable(c, win), 0, "at the end of the page")
	view:GetScript("OnMouseWheel")(view, 100)
	most = 100
	eq(#Stage.unreachable(c, win), 1, "the page stops 200 short of it")
end)

---------------------------------------------------------------------------
-- The drawing list
---------------------------------------------------------------------------

test("gallery scene: the drawing holds what shows, in its colours", function()
	local c, frame, text = screen()
	local win = frame("Frame", nil, 100, 100, 400, 300, true)
	text(win, 10, 10, "|cffff0000red|r and plain")
	text(win, 10, 40, "hidden words"):Hide()
	local clear = text(win, 10, 70, "words in a clear colour")
	clear:SetTextColor(1, 1, 1, 0)
	eq(#E.scan(c).texts, 1, "the check does not see words in a clear colour either")
	local scene = Scene.take(c)
	local words, boxes = {}, 0
	for _, i in ipairs(scene.items) do if i.k == "text" then words[#words + 1] = E.plain(i.text) else boxes = boxes + 1 end end
	eq(table.concat(words, "|"), "red and plain", "the words")
	eq(boxes, 1, "the window's fill")
	eq(scene.crop[1] < 100 and scene.crop[3] > 500, true, "the picture holds the whole window")
	local runs = Scene.runs("|cffff0000red|r and plain", { "red and plain" })[1]
	eq(runs[1].t .. "/" .. tostring(runs[1].c and runs[1].c[1]), "red/1", "the first run is red")
	eq(runs[2].t .. "/" .. tostring(runs[2].c), " and plain/nil", "the rest has the text's own colour")
	-- (the pictures of a run are written when its last screen is up: what a fill turns into later is not in this one)
	local fill
	for _, i in ipairs(scene.items) do if i.k ~= "text" then fill = i end end
	for _, r in ipairs({ win:GetRegions() }) do if r:GetObjectType() == "Texture" then r:SetVertexColor(0.25, 0.5, 0.75, 1) end end
	local again
	for _, i in ipairs(Scene.take(c).items) do if i.k ~= "text" then again = i end end
	for _, r in ipairs({ win:GetRegions() }) do if r:GetObjectType() == "Texture" then r:SetVertexColor(1, 0, 0, 1) end end
	eq(again.vertex and again.vertex[1], 0.25, "the colour it had when the picture was taken")
	eq(fill.vertex and fill.vertex[1] or 1, 1, "and the first picture has the first one")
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
-- A long run holds one fake game at a time (kept until the end they came to 3 to 5 GB, and the hosted machine stopped the check)
---------------------------------------------------------------------------

test("gallery: a screen's game is given back once it has been looked at, and a test that asks for no such thing keeps its own", function()
	local keep = { H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD, H.NewWorld }
	local function most(release) -- -> how many earlier games were still held when a shot opened its own, shots, res
		local untag, held, games = nil, 0, 0
		H.release()
		H.NewWorld = function(...)
			held, games = math.max(held, #H.made), games + 1
			return keep[4](...)
		end
		local good, res = pcall(function()
			local E2 = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
			local tag = E2.tag
			E2.tag = function(...) untag = tag(...) return untag end
			local Run = assert(loadfile(root .. "/tests/layout/run.lua"))(H, E2, root)
			return Run.config({ w = 1920, h = 1080, ui = 1, scale = 1 }, { screens = { "trips.empty", "trips.first" }, release = release })
		end)
		if type(untag) == "function" then untag() end
		H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD, H.NewWorld = keep[1], keep[2], keep[3], keep[4]
		if not good then error(res, 0) end
		eq(table.concat(res.broken, " | ") .. table.concat(res.errors, " | "), "", "the shots ran")
		ok(res.shots >= 2 and games == res.shots, "a game for each shot: " .. games .. " for " .. res.shots)
		return held, res
	end
	local held, res = most(true)
	eq(held, 0, "no earlier game is held when the next shot begins")
	eq(#H.made, 0, "nor at the end")
	local kept, same = most(nil)
	eq(kept, same.shots - 1, "control: without it they are all kept")
	eq(#res.hits, #same.hits, "the same is found either way")
	local tool = assert(io.open(root .. "/tools/layout-check.lua", "rb"))
	local text = tool:read("*a")
	tool:close()
	ok(text:find("release = true", 1, true), "the layout check asks for it")
end)

---------------------------------------------------------------------------
-- The whole way, through the layout check itself (a process of its own: it brings its own fonts)
---------------------------------------------------------------------------

local LUA = arg and arg[-1] or "lua5.1"
local function q(s) return '"' .. s .. '"' end
local function layout(args, config)
	local cmd = q(LUA) .. " " .. q(root .. "/tools/layout-check.lua") .. " --config " .. (config or "1920x1080@1") .. " " .. args .. " 2>&1"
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
	ok(line("window", "Wuber's whole window"), "the window named as the screen:\n" .. text)
	ok(line("half", "missing:", "New ride"), "half a word is not the word:\n" .. text)
	ok(line("tabword", "only outside the screen's own frame"), "a tab's name is no word of the screen:\n" .. text)
	ok(text:find("Lua error[^\n]*cases%.breaks/folded[^\n]*planted: the screen broke"), "an error Wuber caught itself:\n" .. text)
	ok(line("later", "Show: a declaration never places"), "a frame shown a moment later:\n" .. text)
	ok(line("moves", "SetPoint: a declaration never places"), "a frame the declaration moved:\n" .. text)
	eq(result, "error", "a run with broken states")
end)

test("gallery: a screen that is gone in one theme only is told, and that theme is named", function()
	for _, themes in ipairs({ "classic,fel", "fel,classic" }) do
		local text, result = layout("--declared " .. q(root .. "/tests/gallery/fixtures/cases") .. " --screen cases.theme --jobs 1 --themes " .. themes)
		eq(result, "fail", themes .. ":\n" .. text)
		ok(text:find("missing:[^\n]*%(in fel%)"), "the words, in fel:\n" .. text)
		ok(not text:find("in classic", 1, true), "classic is fine:\n" .. text)
	end
end)

test("gallery: an exception hides its own words only, and one that matches nothing is told", function()
	local text, result = layout("--declared " .. q(root .. "/tests/gallery/fixtures/excuse") .. " --screen excuse. --locales deDE")
	eq(result, "fail", "the squeezed words are still told:\n" .. text)
	ok(text:find("excuse.lua: allow[1] (cut", 1, true) and text:find("matches nothing in deDE", 1, true), "and the exception is useless:\n" .. text)
end)

test("gallery: a window with no room for the wide form skips it, with no problem", function()
	local text, result, shots = layout("--screen trips.empty --verbose", "2662x2089@1.5")
	eq(result, "pass", text)
	eq(shots, 1, "the folded one:\n" .. text)
	ok(text:find("trips.empty/unfolded: skipped", 1, true), "the note:\n" .. text)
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
