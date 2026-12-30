-- (3.0.0; from the names line of 2.6.0) The Drive tab's Crew block names everyone once: a row each, me first ("You", then the crew),
-- with "Taking turns" beside the heading only while the summoners really take turns ("Choose who summons" on, a main
-- caster set and two or more summoners in the cast order: Draw.lua takingTurns). Nothing in it is cut.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = assert(loadfile("tests/v3_consolebody/page.lua"))(T)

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

-- the crew's rows in their order: the names, none of them cut
local function names(v)
	local out = {}
	for _, b in ipairs(v.chips) do
		if b:IsShown() then
			whole(b.name, "a name")
			whole(b.count, "what stands under it")
			out[#out + 1] = plain(b.name:GetText())
		end
	end
	return table.concat(out, " · ")
end
local function takeTurns(W, DR)
	DR.ChoosesCaster = function() return true end -- (3.0.0: turns are there only while the captain chooses who summons)
	DR.MainCaster = function() return W.myKey end
	DR.CastOrder = function() return { W.myKey, "mia", "vex" } end
	DR.MayCast = function() return true, W.myKey end
	W.Driver.RefreshNow()
end

test("look260.crew turns: the rows say You, Mia, Vex, with Taking turns while the summoners take turns", function()
	local w, a, W, DR = console({ rider("Dan Rider", { state = "queued" }) }, crew())
	takeTurns(W, DR)
	local v = W.Driver.ui.console
	eq(names(v), "You · Mia · Vex", "me first, then the crew")
	ok(v.crewTurns and v.crewTurns:IsVisible(), "Taking turns shows")
	eq(plain(v.crewTurns.text:GetText()), "Taking turns", "its words")
	whole(v.crewTurns.text, "Taking turns")
	ok(v.crewTurns:GetLeft() >= v.crewHead:GetLeft() + v.crewHead:GetStringWidth() - 0.5, "beside the heading, not on it")
	ok(v.crewTurns:GetRight() <= v.shards:GetRight() - v.shards:GetStringWidth() + 0.5, "nor on the team's shards")
	ok(v.crewTurns:GetBottom() >= v.chips[1]:GetTop() - 0.5, "above the rows")
	ok(v.chips[1].star:IsVisible() and not v.chips[2].star:IsVisible(), "the star is at the one whose turn it is")
	T.clean(w)
end)

test("look260.crew turns: whoever clicks (no main caster): the rows without Taking turns", function()
	local w, a, W, DR = console({ rider("Dan Rider", { state = "queued" }) }, crew())
	DR.MainCaster = function() return nil end
	DR.CastOrder = function() return { W.myKey, "mia", "vex" } end
	W.Driver.RefreshNow()
	local v = W.Driver.ui.console
	eq(names(v), "You · Mia · Vex", "me first, then the crew")
	ok(not (v.crewTurns and v.crewTurns:IsVisible()), "no Taking turns")
	T.clean(w)
end)

test("look260.crew turns: a long crew has a row for everyone, and no name is cut", function()
	local long = crew()
	for _, n in ipairs({ "Bartholomew", "Evangeline", "Maximiliana", "Theodoricus" }) do
		long[#long + 1] = { name = n, key = n:lower(), role = "lock", app = true, here = true, shards = 5 }
	end
	local w, a, W, DR = console({ rider("Dan Rider", { state = "queued" }) }, long)
	takeTurns(W, DR)
	local v = W.Driver.ui.console
	eq(names(v), "You · Mia · Vex · Bartholomew · Evangeline · Maximiliana · Theodoricus", "every name, whole")
	ok(v.crewTurns:IsVisible(), "Taking turns shows")
	whole(v.crewTurns.text, "Taking turns")
	T.clean(w)
end)

test("look260.crew turns: Taking turns and the rows are never cut by the page's bottom edge", function()
	local w, a, W, DR = console({ rider("Dan Rider", { state = "queued" }) }, crew())
	takeTurns(W, DR)
	local v = W.Driver.ui.console
	local function span(r)
		local top = v.scroll.content:GetTop()
		return top - r:GetTop(), top - r:GetBottom()
	end
	local t0 = span(v.crewTurns)
	local real = v.scroll.GetHeight
	for h = math.floor(t0) - 30, math.floor(t0) + 70 do
		v.scroll.GetHeight = function() return h end
		W.Driver.RefreshNow()
		local edge = P.ends(v, h, 90, "view " .. h) -- what is drawn: the list ends on a whole row
		for _, r in ipairs({ v.crewTurns, v.chips[1], v.chips[2] }) do
			local top, bottom = span(r)
			ok(not (top < edge - 0.5 and bottom > edge + 0.5), ("view %d: a part at %.1f to %.1f is cut by the bottom edge"):format(h, top, bottom))
		end
	end
	v.scroll.GetHeight = real
	T.clean(w)
end)
