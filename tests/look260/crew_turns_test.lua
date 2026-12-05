-- (2.6.0 look) The console's Crew block has one line under its heading that names the crew, me first ("You · Mia · Vex"),
-- with "Taking turns" at its right only while the summoners really take turns (a main caster set and two or more
-- summoners in the cast order: Draw.lua takingTurns). Nothing on the line is cut.
-- Before this change: there was no names line and no "Taking turns".
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

-- a driver with the console up (folded); queue: the stubbed DR.Sorted; crew: stubbed DR.Crew after me
local function console(queue, crew)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.Shards = function() return 12 end
	local cs = queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	if crew then
		DR.Crew = function()
			local out = { { name = T.ANITA, key = W.myKey, role = "lock", app = true, here = true, shards = 12, me = true } }
			for _, m in ipairs(crew) do out[#out + 1] = m end
			return out
		end
	end
	if W.UI and W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
	return w, a, W, DR
end

local function crew()
	return { { name = "Mia", key = "mia", role = "lock", app = true, here = true, shards = 10 },
		{ name = "Vex", key = "vex", role = "lock", app = true, here = true, shards = 8 } }
end

local function whole(fs, what)
	local t = plain(fs:GetText() or "")
	ok(not t:find("...", 1, true) and not t:find("\226\128\166", 1, true), what .. ": no '...' in " .. t)
	ok(not (fs.IsTruncated and fs:IsTruncated()), what .. ": not cut")
	ok((fs:GetStringWidth() or 0) <= (fs:GetWidth() or 0) + 0.5, what .. ": its words fit its box")
end

test("look260.crew turns: the names line says You · Mia · Vex, with Taking turns while the summoners take turns", function()
	local w, a, W, DR = console({ rider("Dan Rider", { state = "queued" }) }, crew())
	DR.MainCaster = function() return W.myKey end
	DR.CastOrder = function() return { W.myKey, "mia", "vex" } end
	DR.MayCast = function() return true, W.myKey end
	W.Driver.RefreshNow()
	local v = W.Driver.ui.console
	ok(v.crewNames and v.crewNames:IsVisible(), "the names line shows")
	eq(plain(v.crewNames:GetText()), "You · Mia · Vex", "me first, then the crew")
	whole(v.crewNames, "names")
	ok(v.crewTurns and v.crewTurns:IsVisible(), "Taking turns shows")
	eq(plain(v.crewTurns.label:GetText()), "Taking turns", "its words")
	whole(v.crewTurns.label, "Taking turns")
	ok(v.crewNames:GetRight() <= v.crewTurns:GetLeft() + 0.5 or v.crewTurns:GetTop() <= v.crewNames:GetBottom() + 0.5, "beside or under the names, never on them")
	ok(v.crewNames:GetBottom() >= v.crewHead:GetBottom() - 40 and v.crewNames:GetTop() <= v.crewHead:GetBottom() + 0.5, "under the Crew heading")
	ok(v.crewNames:GetBottom() >= v.chips[1]:GetTop() - 0.5, "above the chips")
	T.clean(w)
end)

test("look260.crew turns: whoever clicks (no main caster): the names line without Taking turns", function()
	local w, a, W, DR = console({ rider("Dan Rider", { state = "queued" }) }, crew())
	DR.MainCaster = function() return nil end
	DR.CastOrder = function() return { W.myKey, "mia", "vex" } end
	W.Driver.RefreshNow()
	local v = W.Driver.ui.console
	ok(v.crewNames and v.crewNames:IsVisible(), "the names line shows")
	eq(plain(v.crewNames:GetText()), "You · Mia · Vex", "me first, then the crew")
	whole(v.crewNames, "names")
	ok(not (v.crewTurns and v.crewTurns:IsVisible()), "no Taking turns")
	T.clean(w)
end)

test("look260.crew turns: a long crew wraps or moves Taking turns under the names, never cuts", function()
	local long = crew()
	for _, n in ipairs({ "Bartholomew", "Evangeline", "Maximiliana", "Theodoricus" }) do
		long[#long + 1] = { name = n, key = n:lower(), role = "lock", app = true, here = true, shards = 5 }
	end
	local w, a, W, DR = console({ rider("Dan Rider", { state = "queued" }) }, long)
	DR.MainCaster = function() return W.myKey end
	DR.CastOrder = function() return { W.myKey, "mia", "vex" } end
	DR.MayCast = function() return true, W.myKey end
	W.Driver.RefreshNow()
	local v = W.Driver.ui.console
	eq(plain(v.crewNames:GetText()), "You · Mia · Vex · Bartholomew · Evangeline · Maximiliana · Theodoricus", "every name, whole")
	ok(v.crewNames:IsVisible() and v.crewTurns:IsVisible(), "both show")
	whole(v.crewTurns.label, "Taking turns")
	ok(not (v.crewNames.IsTruncated and v.crewNames:IsTruncated()), "the names are not cut")
	ok(v.crewNames:GetRight() <= v.crewTurns:GetLeft() + 0.5 or v.crewTurns:GetTop() <= v.crewNames:GetBottom() + 0.5, "Taking turns is not on the names")
	ok(v.crewNames:GetBottom() >= v.chips[1]:GetTop() - 0.5 and v.crewTurns:GetBottom() >= v.chips[1]:GetTop() - 0.5, "both above the chips")
	T.clean(w)
end)

-- the console redrawn with its page's view this high (the scroll's own height, as the drawing reads it)
local function withView(W, v, h)
	v.scroll.GetHeight = function() return h end
	W.Driver.RefreshNow()
end

-- a region's top and bottom as offsets down the scrolled page (content units)
local function span(v, r)
	local top = v.scroll.content:GetTop()
	return top - r:GetTop(), top - r:GetBottom()
end

test("look260.crew turns: the names line (and Taking turns) is never cut by the page's bottom edge", function()
	local w, a, W, DR = console({ rider("Dan Rider", { state = "queued" }) }, crew())
	DR.MainCaster = function() return W.myKey end
	DR.CastOrder = function() return { W.myKey, "mia", "vex" } end
	DR.MayCast = function() return true, W.myKey end
	W.Driver.RefreshNow()
	local v = W.Driver.ui.console
	local t0 = span(v, v.crewNames)
	local real = v.scroll.GetHeight
	for h = math.floor(t0) - 30, math.floor(t0) + 40 do
		withView(W, v, h)
		for _, r in ipairs({ v.crewNames, v.crewTurns }) do
			local top, bottom = span(v, r)
			ok(not (top < h - 0.5 and bottom > h + 0.5), ("view %d: %s (%.1f to %.1f) is not cut by the bottom edge"):format(h, r == v.crewNames and "the names" or "Taking turns", top, bottom))
		end
	end
	v.scroll.GetHeight = real
	T.clean(w)
end)
