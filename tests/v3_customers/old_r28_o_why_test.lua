-- Cases taken out of tests/r28/r28_o_why_test.lua when version 3 was split up: they look at the screens of the part "customers" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local clean = T.clean

-- a driver on the unfolded Customers pane, Dan in the queue (a whisper lead), Eve a past customer
local DAN, EVE = "Dan Rider", "Eve Night"
local function customersPane()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local dan = { name = DAN, key = DAN:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	DR.Sorted = function() return { dan } end
	DR.customers = { [dan.key] = dan }
	DR.IsOpen = function() return true end
	a.wide = true
	W.db.coach = true
	W.UI.WindowWide(true)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	local t0 = a.env.time()
	local l = DR.Log()
	l.rides[#l.rides + 1] = table.concat({ t0 - 90000, 5000, EVE, "Orgrimmar", "t", 5000 }, ",")
	l.rides[#l.rides + 1] = table.concat({ t0 - 600, 5000, DAN, "Undercity", "t", 5000 }, ",")
	W.Driver.ShowScreen("customers")
	w:advance(2)
	return w, a, W, DR, dan
end
local function invitePill(a)
	for _, f in ipairs(a.frames) do
		if f.label and f.label.GetText and f.label:GetText() == "Invite to Wuber" and H.visible(f) then return f end
	end
	return nil
end
local function repaint(w, W)
	W.Driver.RefreshNow()
	w:advance(1)
end

test("r28 REC-01: /wuber why says why the Customers pane has no Invite to Wuber pill, rule by rule", function()
	local w, a, W, DR, dan = customersPane()
	local Cust = W.Mod("UI.Driver.Customers")
	ok(type(Cust.WhyInvite) == "function", "UI.Driver.Customers.WhyInvite")
	local s = W.Driver.ui.subs.customers
	eq(s.picked, DAN, "Dan picked (newest first)")
	ok(invitePill(a), "the pill shows for Dan")
	eq(Cust.WhyInvite(), nil, "shown: nil")
	local function hidden(what, line)
		repaint(w, W)
		ok(not invitePill(a), "no pill: " .. what)
		eq(Cust.WhyInvite(), line, what)
	end
	-- the Get Wuber text cleans to nothing
	W.db.drive.templates.getapp = "||"
	hidden("empty text", "Invite to Wuber: your whisper text is empty.")
	W.db.drive.templates.getapp = nil
	repaint(w, W)
	ok(invitePill(a), "back with its text")
	-- whispers off
	local chat = DR.ChatMode
	DR.ChatMode = function() return "off" end
	hidden("whispers off", "Invite to Wuber: whispers to customers are off.")
	DR.ChatMode = chat
	-- raid mode
	local mode = DR.ModeNow
	DR.ModeNow = function() return "raid" end
	hidden("raid", "Invite to Wuber: not in raid mode.")
	DR.ModeNow = mode
	-- already has Wuber
	local has = DR.HasWuber
	DR.HasWuber = function() return "heard" end
	hidden("has Wuber", "Invite to Wuber: this rider already has Wuber.")
	DR.HasWuber = function() return "crew" end
	hidden("crew", "Invite to Wuber: this rider is one of your crew.")
	DR.HasWuber = has
	repaint(w, W)
	ok(invitePill(a), "the pill once more")
	-- sent today
	DR.GetAppSent(dan)
	hidden("sent today", "Invite to Wuber: already sent today.")
	-- a past customer, not in the queue
	a:click(s.pool.list[2])
	w:advance(1)
	eq(s.picked, EVE, "Eve picked")
	ok(not invitePill(a), "no pill for a past customer")
	eq(Cust.WhyInvite(), "Invite to Wuber: only for a rider in your queue now.", "not in the queue")
	-- folded: no pane, nothing to say
	W.UI.Fold.Toggle()
	w:advance(2)
	eq(Cust.WhyInvite(), nil, "folded: nil")
	clean(w)
end)
