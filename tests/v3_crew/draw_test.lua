-- Version 3, how the crew page, the setup and "Ask for clickers" stand on the screen: names clear of buttons, the same air in every row,
-- no hole between buttons. Long names, in the languages with the longest words. Loaded by tests/run.lua.
local T = ...
local H, eq, ok = T.H, T.eq, T.ok
-- the words are measured as the game draws them, in lines (the fake's usual measure knows one line only)
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local function test(name, fn)
	T.test(name, function()
		local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
		H.textMetrics = TL
		TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = 1080 / 1082, "round", "round", 1
		TL.LF.installCaseModel()
		local went, err = pcall(fn)
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
		if not went then error(err, 0) end
	end)
end
local CAL, MAX, WIL = "Christopherx Abercrombiex", "Maximiliana Featherstone", "Wilhelminaxx Mommersteegx"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function top(r) return r.b + r.h end
local function right(r) return r.l + r.w end
-- where a text's words are, all of its lines
local function words(fs)
	local r, k = H.rect(fs), fs:GetEffectiveScale()
	local h = fs:GetStringHeight() * k
	return { l = r.l, w = r.w, h = h, b = top(r) - h }
end
local function apart(a, b) return a.l >= right(b) - 0.5 or b.l >= right(a) - 0.5 or a.b >= top(b) - 0.5 or b.b >= top(a) - 0.5 end

-- a Warlock's page in a language. crew: names
local function open(loc, page, crew, before)
	local w = T.newWorld()
	if loc ~= "enUS" then w:setLocale(loc) end
	local saved = {}
	for _, n in ipairs(crew or {}) do saved[#saved + 1] = { name = n, role = "helper", app = true } end
	local a = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", shards = 5, locale = loc ~= "enUS" and loc or nil,
		saved = { Wuber = { languageTest = true, chars = { [T.ANITA:lower()] = { captain = "", crew = saved, frontDoor = true } } } },
		prepare = loc ~= "enUS" and function(env) env.GetLocale = function() return loc end end or nil })
	T.settle(w)
	local W = a.W
	W.db.coach, W.db.sizeAsked = true, true
	T.openDrive(a)
	if before then before(W, a) end
	W.Driver.ShowScreen(page) w:advance(1.5)
	return w, a, W, W.Driver.ui.subs[page]
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 crew drawing: with the my window switch every member's row is made the same way: Remove beside the name, the switch at the right edge under it", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w, _, _, v = open(loc, "crew", { "Bea Jones", MAX, WIL }, function(W) W.Drive.BookShareOn = function() return true end end)
		for _, row in ipairs(v.members.list) do
			local r, name, button, own, label = H.rect(row), words(row.title), H.rect(row.btn), H.rect(row.own), words(row.ownLabel)
			local at = loc .. " " .. row.title:GetText()
			ok(row.own:IsVisible() and row.ownLabel:IsVisible(), at .. ": has the switch")
			local sub = words(row.sub)
			ok(button.b < top(name) and top(button) > sub.b, at .. ": Remove stands beside the words: " .. ("button %.0f-%.0f, name %.0f-%.0f, sub %.0f-%.0f, own %.0f-%.0f, row %.0f-%.0f %s"):format(button.b, top(button), name.b, top(name), sub.b, top(sub), own.b, top(own), r.b, top(r), tostring(row.sub:GetText())))
			ok(button.l >= right(name) and button.l >= right(sub), at .. ": and clear of them")
			ok(top(own) <= button.b and top(own) <= sub.b, at .. ": the switch under both")
			ok(math.abs(right(own) - right(button)) < 1, at .. ": at the same right edge")
			ok(math.abs(label.l - name.l) < 1 and apart(label, own), at .. ": its words under the name")
			ok(own.b > r.b + 5, at .. ": in the card")
		end
		done(w)
	end
end)

test("v3 crew drawing: a row of three lines has as much air over and under its words as one of two", function()
	local LONG = "A small line that is long enough for a second line of its own"
	for _, loc in ipairs({ "enUS", "deDE" }) do
		local w, a, _, v = open(loc, "wizard", { "Bea Jones", MAX })
		local seen, said = {}, {}
		for _, line in ipairs({ a.W.L["Clicks the portal"], LONG }) do
			v.people:Set({ { id = "a", name = "Bea Jones", title = "Bea Jones", sub = line, icon = "click" } })
			v.column:Layout()
			local row = v.people.list[1]
			local r, name, sub = H.rect(row), words(row.title), words(row.sub)
			local over, under = (top(r) - top(name)) / row:GetEffectiveScale(), (sub.b - r.b) / row:GetEffectiveScale()
			seen[row.sub:GetNumLines()] = true
			said[#said + 1] = row.sub:GetText() .. " " .. sub.h
			ok(over >= 10 and over <= 14, loc .. " " .. line .. ": over " .. over)
			ok(under >= 8 and under <= 16, loc .. " " .. line .. ": under " .. under)
		end
		ok(seen[1] and seen[2], "control: a small line of one and of two: " .. T.list(said, "; "))
		done(w)
	end
end)

test("v3 crew drawing: the setup with nobody there: one button at the foot; what is left over stands half over the portal, half under the words", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w, _, _, v = open(loc, "wizard")
		local k = v.main:GetEffectiveScale()
		ok(v.main:IsVisible() and not v.second:IsVisible(), "one button")
		local main, text, hero = H.rect(v.main), words(v.text), H.rect(v.hero)
		local over, under = (top(H.rect(v.column)) - top(hero)) / k, (text.b - top(main)) / k
		ok(math.abs(over - under) <= 24, loc .. ": " .. over .. ", " .. under)
		done(w)
	end
end)
