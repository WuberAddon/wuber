-- A page has one gold button: the thing to do now. Everything else on it that can be clicked waits in the quiet colour.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = assert(loadfile("tests/v3_consolebody/page.lua"))(T)

-- the words of the gold buttons of the console that a player sees and can use
local function golds(a)
	local out = {}
	for _, o in ipairs(a.widgets) do
		if o.SetStyle and o.style == "primary" and not o.inactive and o:IsVisible() and o.label and o.label.GetText then out[#out + 1] = tostring(o.label:GetText()) end
	end
	table.sort(out)
	return table.concat(out, ", ")
end

test("v300 one gold: the console, closed with a question on it: Open is the gold one", function()
	local w, a, v, redraw = P.page({ closed = true, hour = true })
	ok(v.wuberHourCard:IsVisible() and v.open:IsVisible(), "control: both are there")
	eq(golds(a), tostring(v.open.label:GetText()))
	eq(v.wuberHourCard.joinBtn.style, "dark", "the question waits")
	-- the driver opens: the question is the thing to do now
	a.W.Drive.IsOpen = function() return true end
	redraw()
	eq(golds(a), "Join today")
	redraw()
	eq(golds(a), "Join today", "and it stays so")
	T.clean(w)
end)

test("v300 one gold: the console, two questions at once: the first one from the top", function()
	local w, a, v = P.page({ hour = true, raidCard = true })
	ok(v.wuberHourCard:IsVisible() and v.raidCard:IsVisible(), "control: both are there")
	eq(golds(a), "Open for 15 minutes")
	T.clean(w)
end)

-- Ana drives with two who could click in her group, and neither is in the crew yet
local function unmarked()
	local w = T.newWorld()
	local a = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK", saved = { Wuber = { chars = { ["ana smith"] = {
		captain = "", wizard = true, welcomed = true, crew = {} } } } } })
	a.crewRule = true
	for _, n in ipairs({ "Bea Jones", "Cal Brown" }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	T.settle(w)
	w:group({ "Ana Smith", "Bea Jones", "Cal Brown" })
	w:advance(2)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	return w, a
end

test("v300 one gold: the console, Open can't be used yet: what puts it right is the gold one", function()
	local w, a = unmarked()
	eq(golds(a), "Add to crew")
	T.clean(w)
end)

test("v300 one gold: Can riders see you?: beside the button that puts it right Check again is quiet, alone it is the gold one", function()
	local w, a = unmarked()
	local DR, D = a.W.Drive, a.W.Driver
	a.crewRule = false
	ok(DR.SetOpen(true) ~= false, "control: open")
	a.crewRule = true
	D.ShowSheet("reach")
	w:advance(1)
	local s = a.W.UI.drive.screens.reach
	ok(s.card.mend:IsVisible() and s.again:IsVisible(), "control: both are there")
	eq(s.card.mend.style, "primary") eq(s.again.style, "dark")
	DR.CrewGuests = function() return nil end
	s.update()
	ok(not s.card.mend:IsVisible(), "control: nothing to add") eq(s.again.style, "primary")
	T.clean(w)
end)
