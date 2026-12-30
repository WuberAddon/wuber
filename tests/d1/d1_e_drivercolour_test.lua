-- Design round 1, group E: the driver screens use gold only for money; violet marks what is chosen or in progress,
-- grey is for facts, red is for warnings. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rgbOf(d, token)
	local TH = d.W.Theme or d.W.T or d.W.UI.T
	return { TH.RGB(token) }
end
local function near(a, b) return math.abs(a[1] - b[1]) < 0.02 and math.abs(a[2] - b[2]) < 0.02 and math.abs(a[3] - b[3]) < 0.02 end
local function textIs(d, fs, token) local r, g, b = fs:GetTextColor() return near({ r, g, b }, rgbOf(d, token)) end

-- (3.0.0: the set-up has nothing to choose any more; the message picked in the wide window's list is the same violet card)
test("d1 e: the picked message in the wide window's list is the violet card, its words as easy to read as the others'", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.openDrive(d)
	d.wide, d.W.db.fold = true, nil -- (the wide window: list and editor side by side)
	d.W.UI.Fold.Apply() w:advance(1)
	d.W.Driver.ShowScreen("messages") w:advance(1)
	local sc = d.W.Driver.ui.subs.messages
	local on, off = sc.rows[2], sc.rows[1]
	d:clickOn(on) w:advance(0.5)
	eq(on.picked, true, "control: one message is picked") eq(off.picked, false, "another is not")
	eq(on.wuberSurface.kind, "picked", "the picked one is the look's violet card") ok(on.wuberSurface.fill.parts.TL:IsShown())
	ok(textIs(d, on.title, "white"), "its title is in the words' own colour, which is made to read on it")
	ok(textIs(d, off.title, "white"), "an unpicked title stays white")
	ok(not (off.wuberSurface and off.wuberSurface.fill.parts.TL:IsShown()), "an unpicked one has no fill")
	on:GetScript("OnEnter")(on)
	on:GetScript("OnLeave")(on)
	eq(on.wuberSurface.kind, "picked", "hover on and off keeps the violet fill") ok(on.wuberSurface.fill.parts.TL:IsShown())
	T.clean(w)
end)

-- (3.0.0: no longer a two-way switch with a chosen part: the place is said by its name, with a pin before it)
test("d1 e: Where I stand (the place riders are summoned to) has a violet pin, never gold or amber", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowSheet("sheet") w:advance(1)
	local fs = d:findText("Where I stand")[1]
	ok(fs, "the set-up sheet shows Where I stand")
	ok(textIs(d, fs, "quiet"), "its words are quiet")
	local s = d.W.Driver.ui.sheets.sheet
	ok(s and s.where, "control: the sheet keeps its summon-to control")
	ok(textIs(d, s.spot, "white"), "the place's name is plain")
	local pr, pg, pb = s.pin:GetVertexColor()
	local r, g, b = (d.W.Theme or d.W.T).RGB("accent")
	ok(math.abs(pr - r) < 0.01 and math.abs(pg - g) < 0.01 and math.abs(pb - b) < 0.01, "the pin is the violet token")
	T.clean(w)
end)

test("d1 e: the queue's states and a returning rider's chip are not gold or amber", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	local D = d.W.Driver
	ok(D.STATE.summoning ~= "gold" and D.STATE.waiting ~= "gold", "summoning and waiting are violet (progress), not gold")
	ok(D.STATE.arrived ~= "amber", "arrived is not amber")
	local UI = d.W.Theme or d.W.T or d.W.UI.T
	local parent = d.env.CreateFrame("Frame", nil, d.env.UIParent)
	local r = D.Row(parent, 340)
	D.RideCount = function() return 2 end
	D.PaintRow(r, { name = "Mia Tester", key = "mia tester", state = "joined", source = "whisper", at = 0 }, 10)
	ok((r.again.label:GetText() or ""):find("3rd ride with you", 1, true), "it says so")
	local cr, cg, cb = r.again.label:GetTextColor()
	local qr, qg, qb = UI.RGB("quiet")
	ok(math.abs(cr - qr) < 0.01 and math.abs(cg - qg) < 0.01 and math.abs(cb - qb) < 0.01, "in the quiet words' colour")
	T.clean(w)
end)

test("d1 e: today's take stays gold (money)", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.openDrive(d)
	w:advance(1)
	local st = d.W.Driver.ui.console.status
	local gold = st and st.gold
	ok(gold, "control: the console's status line has its money text")
	ok(textIs(d, gold, "fare"), "the money line is gold") -- (3.0.0: the gold that is also read on Daylight's window)
	T.clean(w)
end)
