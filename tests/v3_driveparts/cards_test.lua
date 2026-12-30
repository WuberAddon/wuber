-- Version 3: the waiting room is not only called a "plain" card, it is drawn as one: every part of its fill in the look's colour and
-- strength, every part of its line on screen. In a dark and in a light theme, changed while the page is open. Loaded by tests/run.lua.
local T = ...
local test, ok, H = T.test, T.ok, T.H
local function near(a, b) return math.abs((a or -1e9) - (b or 1e9)) < 0.02 end

test("v3 drive parts cards: the waiting room has a thin fill and a line that show, in dark and light", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, Th = a.W, a.W.Drive, a.W.Theme
	DR.Sorted = function() return {} end
	DR.customers = {}
	DR.IsOpen = function() return true end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	for _ = 1, 3 do
		W.Driver.RefreshNow()
		w:advance(1)
	end
	local card = W.Driver.ui.console.stayCard
	for _, id in ipairs({ "classic", "daylight" }) do
		Th.SetTheme(id)
		w:advance(1)
		ok(H.visible(card), id .. ": it shows")
		local R, G, B, A = Th.RGB(Th.Look("plain.fill"), Th.Look("plain.alpha"))
		local n = 0
		for k, t in pairs(card.surface.fill.parts) do
			n = n + 1
			ok(H.visible(t), id .. ": fill part " .. k .. " shows")
			local r, g, b, al = t:GetVertexColor()
			ok(near(r, R) and near(g, G) and near(b, B) and near(al, A), id .. ": fill part " .. k .. " has the look's colour and strength")
		end
		ok(n > 0, id .. ": it has a fill")
		local e = card.surface.edge
		ok(e and e.parts, id .. ": it has a line")
		n = 0
		for k, t in pairs(e.parts) do
			n = n + 1
			ok(H.visible(t), id .. ": line part " .. k .. " shows")
		end
		ok(n > 0, id .. ": the line has parts")
	end
	T.clean(w)
end)

test("v3 drive parts: a sheet over the console hides its header, and the mini console keeps its own", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	DR.IsOpen = function() return true end
	DR.IsPaused = function() return false end
	DR.AutoPauseReason = function() return nil end
	DR.CrewOnCall = function() return false end
	-- nothing wrong stands over the header (under a red card it is not there); the check sheet itself reads the real state: without one it closes
	local reach, state = W.Mod("UI.Driver.Reach"), D.ReachState
	local data, none = reach.Data, function() return nil end
	D.ReachState = none
	reach.Data = function(arg, out)
		D.ReachState = arg and arg.view == "sheet" and state or none
		local d = data(arg, out)
		D.ReachState = none
		return d
	end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	local box = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	box:SetSize(300, 200)
	box:SetPoint("CENTER", a.env.UIParent, "CENTER", 0, 0)
	local mini = D.BuildOpenHeader(box, 284) -- (as UI.Driver.Mini builds and paints it)
	local head = function() return D.ui.console.openHeader end
	local function look(sheet)
		D.RefreshNow()
		w:advance(1)
		D.RefreshNow()
		ok((D.PaintOpenHeader(mini, 284)), "the mini console's header shows")
		T.eq(head():IsShown() and true or false, not sheet, sheet and "a sheet: the console's header is away" or "the console's header shows")
	end
	look(false)
	local under = D.ui.console.stayCard:GetTop()
	for _, name in ipairs({ "sheet", "reach" }) do
		ok(D.ShowSheet(name) ~= false and D.SheetOpen(), name .. ": the sheet opens")
		look(true)
		if name == "reach" then ok(near(D.ui.console.stayCard:GetTop(), under), "under the check sheet the header's room is kept") end
		a:pressEscape()
		w:advance(1)
		ok(not D.SheetOpen(), name .. ": closed")
		look(false)
		ok(near(D.ui.console.stayCard:GetTop(), under), name .. ": all is where it was")
	end
	T.clean(w)
end)

test("v3 drive parts: the waiting room says the words the page gives it, so what stands elsewhere on the page is not said twice", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	local Build = W.Mod("UI.Driver.Build")
	DR.IsOpen = function() return true end
	DR.IsPaused = function() return false end
	D.AdvertPlan = function() return true end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.BusyZones.Summary = function() return { riders = 2, asking = 2, checking = 0, zones = {} } end
	local v = D.ui.console
	if v.busy then v.busy:Hide() end -- (the page says the count in a line of its own, not in this one)
	Build.drawStayCard(v, 10, "It can take a while. That is normal.\n\nClick Advertise above to post in chat.")
	T.eq(v.stayCard.text:GetText(), "It can take a while. That is normal.")
	T.eq(v.stayCard.more:GetText(), "Click Advertise above to post in chat.", "not how many riders looked: the page left it out")
	Build.drawStayCard(v, 10)
	T.eq(v.stayCard.more:GetText(), "2 riders looked in the last 10 minutes\nClick Advertise above to post in chat.", "no words given: all of them")
	T.clean(w)
end)
