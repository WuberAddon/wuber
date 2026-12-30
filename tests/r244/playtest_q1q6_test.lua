-- Q1: Simple mode shows Messages, with the advert line in it (3.0.0: the driver's four lines; Customers stays Advanced).
-- Q6: the "Waiting for riders" pulse is one soft ring every 3 s.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function console(adv)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.Char().crew = {
		{ name = T.BEA, role = "helper", app = false },
		{ name = "Cal Brown", role = "helper", app = false },
	}
	W.SetAdvanced(adv)
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, W.Driver.ui.console
end

local function vis(f) return f and H.visible(f) end

test("playtest Q1: Simple mode shows Messages, with My advert line in it, and not Customers", function()
	local w, a, W, v = console(false)
	ok(v.links.messages, "the messages row exists")
	ok(vis(v.links.messages), "Simple: Messages shows")
	ok(not v.links.advert, "Simple: no second row for the advert")
	ok(not vis(v.links.customers), "Simple: Customers stays hidden")
	eq(v.links.messages.title:GetText(), "Messages", "its words")
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local line = W.Driver.ui.subs.messages.easy.lines[4]
	ok(vis(line), "the advert's line shows")
	eq(line.title:GetText(), "My advert line", "its words")
	T.clean(w)
end)

-- guard: Advanced keeps the whole Messages row and has no second advert row
test("playtest Q1: Advanced shows Messages and Customers, not the single advert row", function()
	local w, a, W, v = console(true)
	ok(vis(v.links.messages) and vis(v.links.customers), "Advanced: Messages and Customers")
	ok(not vis(v.links.advert), "Advanced: no extra advert row")
	T.clean(w)
end)

test("playtest Q1: opened on My advert line, the advert editor shows, and Back leaves in Simple", function()
	local w, a, W, v = console(false)
	W.Driver.ShowScreen("messages", "advert")
	w:advance(1)
	eq(W.Driver.CurrentScreen(), "messages", "the Messages screen is open")
	local s = W.Driver.ui.subs.messages
	eq(s.kind, "advert", "on the advert line")
	ok(s.editor and s.editor.field, "the editor is there")
	a:clickOn(s.back)
	w:advance(1)
	eq(W.Driver.CurrentScreen(), "console", "Back in Simple leaves the screen, it does not list the other messages")
	T.clean(w)
end)

-- guard: Advanced Back still shows the list of messages
test("playtest Q1: in Advanced, Back from an editor shows the list", function()
	local w, a, W, v = console(true)
	W.Driver.ShowScreen("messages", "advert")
	w:advance(1)
	local s = W.Driver.ui.subs.messages
	ok(s.onBack() == true, "Back shows the list")
	w:advance(1)
	eq(W.Driver.CurrentScreen(), "messages", "the same screen")
	eq(s.kind, nil, "no message is open")
	T.clean(w)
end)

test("playtest Q6: the Waiting for riders page moves softly: one portal, no pulsing rings", function()
	local w, a, W, v = console(false)
	ok(v.empty.portal and v.empty.portal.kind == "portal", "the portal stands there")
	eq(v.empty.pulse.rings, nil, "no rings going out from it")
	ok(v.empty.portal.rate <= 2 * math.pi / 20, "one turn takes 20 seconds or more: " .. tostring(v.empty.portal.rate))
	T.clean(w)
end)
