-- Design round 1 group D: gold only for prices and the one main button on the rider screens. A caption, a count or a
-- fact is grey, what is chosen is violet (words on it ink), a warning is red. Colours only.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function same(a, b)
	return math.abs((a or 0) - (b or 0)) < 0.005
end
-- every FontString and texture under the game's UIParent, found by walking the frame tree
local function walk(root, fn, seen)
	seen = seen or {}
	if seen[root] then return end
	seen[root] = true
	fn(root)
	if root.GetRegions then for _, r in ipairs({ root:GetRegions() }) do fn(r) end end
	if root.GetChildren then for _, ch in ipairs({ root:GetChildren() }) do walk(ch, fn, seen) end end
end
local function texts(c, want)
	local out = {}
	walk(c.env.UIParent, function(r)
		if r.GetText and r.GetTextColor then
			local ok2, t = pcall(r.GetText, r)
			if ok2 and t == want then out[#out + 1] = r end
		end
	end)
	return out
end

local function world()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	c.W.UI.Toggle(true)
	w:advance(2)
	local _ = c.W.UI.state.screens.done, c.W.UI.state.screens.found
	return w, c
end
local function colourIs(c, fs, name)
	local R, G, B = c.W.Theme.RGB(name)
	local r, g, b = fs:GetTextColor()
	return same(r, R) and same(g, G) and same(b, B)
end

-- (3.0.0) no caption any more: "Your usual" is the page's one gold button, and its words are the button's dark ink
test("d1 d: Your usual is the page's one gold button, with ink words, and no gold caption beside it", function()
	local w, c = world()
	local W, UI = c.W, c.W.UI
	local list = { { name = "Mia", key = "mia", short = "Mia", dest = "Thunder Bluff", price = 12000, state = "open", team = 3, service = "Mia's Rides",
		heard = c.env.GetTime(), queue = 0 } }
	UI.Drivers = function() return list end
	UI.Driver = function(key) return key == "mia" and list[1] or nil end
	W.Usual = function() return { dest = "Thunder Bluff", driverKey = "mia" } end
	W.AlreadyAt = function() return nil end
	W.SetAdvanced(true)
	UI.Show("home")
	UI.Refresh(true)
	w:advance(1)
	local main = UI.state.screens.home.main
	ok(main:IsVisible() and main.mode == "usual", "the button is there")
	eq(main.style, "primary", "it is the gold one")
	ok((main.label:GetText() or ""):find("Ride again", 1, true), "its words: " .. tostring(main.label:GetText()))
	ok(colourIs(c, main.label, "ink"), "they are ink")
	for _, f in ipairs(texts(c, "Your usual")) do ok(not colourIs(c, f, "gold"), "no caption is gold") end
	T.clean(w)
end)

-- a texture or text colour equals a token
local function isTex(c, tex, name)
	local R, G, B = c.W.Theme.RGB(name)
	local r, g, b = tex:GetVertexColor()
	return same(r, R) and same(g, G) and same(b, B)
end

-- (3.0.0) the Done page asks for no stars; the ones that were given show in Trips
test("d1 d: the stars of a ride in Trips: a given one is gold, the others are not", function()
	local w, c = world()
	c.W.AddTrip({ id = "star-ride", at = c.env.time() - 60, driver = "Mia Runner", driverKey = "mia runner", dest = "Orgrimmar", price = 5000, stars = 3 })
	c.W.UI.SelectTab("Trips")
	w:advance(2)
	local rows = 0
	walk(c.env.UIParent, function(r)
		if type(r.stars) == "table" and r.trip and T.H.visible(r) then
			rows = rows + 1
			for i = 1, 5 do
				ok(T.H.visible(r.stars[i]), "star " .. i .. " shows")
				eq(isTex(c, r.stars[i], "gold"), i <= 3, "gold when it was given: " .. i)
			end
		end
	end)
	eq(rows, 1, "the ride's row")
	T.clean(w)
end)

-- (3.0.0) the look paints a chosen key: the "picked" ground with its violet line. Its words stay white, as on every picked thing.
test("d1 d: a tip key chosen is on the picked ground; the others are plain; the words are white on both", function()
	local w, c = world()
	local keys = {}
	walk(c.env.UIParent, function(r)
		if r.SetOn and r.surface and r.top and r.foot then keys[#keys + 1] = r end
	end)
	ok(#keys >= 4, "tip keys found: " .. #keys)
	local k = keys[1]
	k:Offer({ words = "10%", foot = "+1s", act = "tip" })
	k:SetOn(true)
	eq(k.surface.kind, "picked", "a chosen key is picked")
	ok(colourIs(c, k.top, "white"), "chosen words are white")
	ok(colourIs(c, k.foot, "quiet"), "the gold under them is quiet")
	k:SetOn(false)
	eq(k.surface.kind, "plain", "an unchosen key is plain")
	ok(colourIs(c, k.top, "white"), "unchosen words are white")
	T.clean(w)
end)
