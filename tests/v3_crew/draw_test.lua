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

test("v3 crew drawing: Ask for clickers: the names of the offers stand clear of the button, in the card, however long; Crew page and Clickers tab", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		local list = {}
		for _, n in ipairs({ CAL, MAX, "Ida Reed" }) do list[#list + 1] = { key = key(n), name = n, age = 5 } end
		local w, _, W, v = open(loc, "crew", {}, function(W)
			local cl = W.Clickers
			cl.Built, cl.CanAsk, cl.Asking = function() return true end, function() return true end, function() return true end
			cl.Offers = function() return list end
		end)
		local function look(card, where)
			eq(#card.rows, 3)
			local box = H.rect(card)
			for _, row in ipairs({ card.top, card.rows[1], card.rows[2], card.rows[3] }) do
				local r, title, sub, button = H.rect(row), words(row.title), words(row.sub), H.rect(row.btn or card.toggle)
				local at = loc .. " " .. where .. ", " .. row.title:GetText()
				ok(r.l >= box.l - 0.5 and right(r) <= right(box) + 0.5 and r.b >= box.b - 0.5, at .. ": in the card")
				ok(apart(title, button) and apart(sub, button) and apart(title, sub), at .. ": nothing lies over the button")
				for name, part in pairs({ title = title, sub = sub, button = button }) do
					ok(part.l >= r.l and right(part) <= right(r) + 0.5 and part.b >= r.b and top(part) <= top(r), at .. ": the " .. name .. " is in its row")
				end
				eq(row.cardKind, "plain", "the look's own card")
			end
		end
		look(v.clickersCard, "crew page")
		W.UI.SelectTab("Clickers") w:advance(1)
		look(W.UI.ClickersBoard.Board().need, "tab")
		done(w)
	end
end)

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
	for _, loc in ipairs({ "enUS", "deDE" }) do
		local w, _, _, v = open(loc, "wizard")
		local seen, said = {}, {}
		for _, row in ipairs(v.choices.order) do
			local r, name, sub = H.rect(row), words(row.title), words(row.sub)
			local over, under = (top(r) - top(name)) / row:GetEffectiveScale(), (sub.b - r.b) / row:GetEffectiveScale()
			seen[row.sub:GetNumLines()] = true
			said[#said + 1] = row.sub:GetText() .. " " .. sub.h
			ok(over >= 10 and over <= 14, loc .. " " .. row.title:GetText() .. ": over " .. over)
			ok(under >= 8 and under <= 16, loc .. " " .. row.title:GetText() .. ": under " .. under)
		end
		ok(loc ~= "deDE" or seen[2], "control: German has a small line of two: " .. T.list(said, "; "))
		done(w)
	end
end)

test("v3 crew drawing: Find two clickers with nobody on the board: its buttons stand together at the foot", function()
	local w, a, _, v = open("enUS", "wizard", nil, function(_, a) a.env.IsInGuild = function() return true end end)
	a:clickOn(v.choices:Row("solo")) w:advance(0.5) a:clickOn(v.main) w:advance(1)
	eq(v.kind, "find")
	local k = v.main:GetEffectiveScale()
	local invite, guild, none, hero = H.rect(v.inviteCrew), H.rect(v.askGuild), words(v.none), H.rect(v.hero)
	ok((invite.b - top(guild)) / k <= 20, "no hole over Ask my guild: " .. (invite.b - top(guild)) / k)
	local over, under = (top(H.rect(v.column)) - top(hero)) / k, (none.b - top(invite)) / k
	ok(math.abs(over - under) <= 24, "what is left over stands half over the portal, half under the words: " .. over .. ", " .. under)
	done(w)
end)
