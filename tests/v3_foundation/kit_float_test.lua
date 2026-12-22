-- tests/v3_foundation/kit_float_test.lua: UI.Float (UI/Kit.lua): one card outside the window for tips, news, the flight card and
-- the offers. It asks before it opens, keeps off the buttons that summon, moves with the window and always says when it went.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- (the column is the layout part's: a small one to its interface stands in where it is not there yet)
local function needColumn(c)
	local Th = c.W.Theme
	if Th.Column then return end
	function Th.Column(parent, opts)
		local col = c.env.CreateFrame("Frame", nil, parent)
		col:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
		col:SetSize(opts.width, 1)
		col.body, col.parts, col.laid = col, {}, 0
		function col.Add(self, part) self.parts[#self.parts + 1] = part return self end
		function col.Layout(self)
			local h = #self.parts > 0 and 24 or 0
			for _, p in ipairs(self.parts) do
				p:ClearAllPoints()
				p:SetPoint("TOPLEFT", self, "TOPLEFT", 12, 12 - h)
				h = h + p:GetHeight()
			end
			local shown = math.min(h, opts.maxHeight)
			local was = self.laid
			self.laid = shown
			self:SetHeight(math.max(1, shown))
			if was ~= shown and self.onHeight then self.onHeight(shown, h) end
			return shown, h
		end
		return col
	end
end

-- a rider with Wuber's window open; covers: what UI.Cover was told last about each card
local function rider(opts)
	local w = T.newWorld()
	opts = opts or {}
	opts.saved = { Wuber = { coach = true, sizeAsked = true, tipsOn = false } }
	local c = T.rider(w, T.TESTCHAR, opts)
	w:advance(15)
	if c.env.WuberNewsCard then c.env.WuberNewsCard:Hide() end
	needColumn(c)
	local covers = {}
	c.W.UI.Cover = function(frame, on) covers[frame] = on end
	return w, c, c.W.UI, covers
end

local function card(c, name, opts, h)
	opts.width = opts.width or 300
	local f = c.W.UI.Float(name, opts)
	local part = c.env.CreateFrame("Frame", nil, f.column.body)
	part:SetSize(200, h or 80)
	f.column:Add(part)
	return f, part
end

local function over(a, b)
	a, b = H.rect(a), H.rect(b)
	return a.l < b.l + b.w - 0.5 and b.l < a.l + a.w - 0.5 and a.b < b.b + b.h - 0.5 and b.b < a.b + a.h - 0.5
end
local function whole(c, f)
	local r, s = H.rect(f), H.rect(c.env.UIParent)
	return r.l >= -0.5 and r.b >= -0.5 and r.l + r.w <= s.w + 0.5 and r.b + r.h <= s.h + 0.5
end
local function plain(c, w, h, x, y)
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetSize(w, h)
	f:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", x, -y)
	return f
end

test("v3 kit float: it asks before it opens, is as tall as its content and says once how it went", function()
	local w, c, UI, covers = rider()
	local closed = {}
	local f, part = card(c, "WuberTestCard", { what = "helperNudge", near = "top", title = "A title", onClose = function(by) closed[#closed + 1] = by end })
	eq(c.env.WuberTestCard, f, "the name others look for") eq(UI.Float("WuberTestCard"), f, "asked again: the same card")
	ok(not H.visible(f), "made, not opened")
	c.W.db.onlyWhenOpened = true
	local fine, why = f:Open()
	eq(fine, false) eq(why, "quiet", "the player's own switch") eq(f:Why(), "quiet") ok(not H.visible(f), "still hidden") eq(covers[f], nil, "covers nothing")
	eq(f:Open(true), true, "the player's own click opens it") ok(H.visible(f))
	eq(f:Why(), nil, "nothing holds it back") eq(covers[f], true, "the slots know")
	c.W.db.onlyWhenOpened = nil
	eq(f:Open(), true, "open already: fine")
	local tall = f:GetHeight()
	part:SetHeight(140)
	f.column:Layout()
	ok(f:GetHeight() - tall > 55 and f:GetHeight() - tall < 65, "it grows with its content: " .. tall .. " to " .. f:GetHeight())
	local r = H.rect(part)
	ok(r.b >= H.rect(f).b and r.b + r.h <= H.rect(f).b + f:GetHeight(), "the content is inside")
	eq(f:Close(), true) ok(H.visible(f), "it fades") eq(covers[f], true, "and covers what it lies over until it is gone")
	eq(f:Close(true), false, "closed already")
	w:advance(1)
	ok(not H.visible(f), "gone") eq(covers[f], false, "covers nothing any more")
	eq(#closed, 1, "told once") eq(closed[1], false, "not by the player")
	ok(f:Open()) w:advance(1)
	c:clickOn(f.x) w:advance(1)
	ok(not H.visible(f), "the x closes it") eq(#closed, 2) eq(closed[2], true, "by the player")
	ok(f:Open()) f:Hide()
	eq(#closed, 3, "hidden by somebody else: told too") eq(covers[f], false, "and it covers nothing")
	T.clean(w)
end)

test("v3 kit float: beside the window, and it moves with it", function()
	local w, c, UI = rider({ screenW = 1600, screenH = 900 })
	UI.Show("home")
	w:advance(1)
	local win = UI.state.win
	local f = card(c, "WuberTestCard", { near = "window", title = "Beside" })
	win:ClearAllPoints()
	win:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
	ok(f:Open()) w:advance(1)
	ok(not over(f, UI.state.phone), "not over the handset") ok(whole(c, f), "on the screen")
	local gap = H.rect(f).l - H.rect(win).l
	win:ClearAllPoints()
	win:SetPoint("CENTER", c.env.UIParent, "CENTER", -100, 0)
	ok(math.abs(H.rect(f).l - H.rect(win).l - gap) < 1, "it comes along at once")
	win:ClearAllPoints()
	win:SetPoint("RIGHT", c.env.UIParent, "RIGHT", -10, 0)
	c.W.Fire("WINDOW_DRAG", false)
	ok(whole(c, f), "no room on that side: the other one") ok(not over(f, UI.state.phone), "still beside it")
	UI.Toggle(false)
	w:advance(2)
	ok(H.visible(f) and whole(c, f), "the window is shut: it stays on the screen")
	T.clean(w)
end)

test("v3 kit float: it stands clear of a slot's drawn button and of the big button, and moves off one that comes under it", function()
	local w, c, UI, covers = rider({ screenW = 1600, screenH = 900 })
	UI.Toggle(false)
	local f = card(c, "WuberTestCard", { near = "top", title = "Top" })
	ok(f:Open()) w:advance(1)
	local r = H.rect(f)
	ok(math.abs(r.l + r.w / 2 - 800) < 1, "the top middle when nothing is there: " .. r.l)
	local slot = c.env.WuberShareButton
	ok(slot, "the slot's invisible button is there")
	local was = slot.pill
	slot.pill = plain(c, 200, 40, 700, 200)
	ok(over(f, slot.pill), "the drawn button came under the card")
	local mouse = f.IsMouseOver
	f.IsMouseOver = function() return true end
	w:advance(2)
	ok(over(f, slot.pill), "never moved while the mouse is on it")
	f.IsMouseOver = mouse
	w:advance(1.5)
	ok(not over(f, slot.pill), "then it steps aside") ok(whole(c, f), "on the screen") eq(covers[f], true, "the slots are told again")
	f:Close() w:advance(1)
	ok(f:Open()) ok(not over(f, slot.pill), "opened with the button there: beside it at once")
	slot.pill = was
	T.clean(w)
end)

test("v3 kit float: a driver's big button and small console stay clear", function()
	local w = T.newWorld()
	local d = w:addClient("D1", { spot = "Orgrimmar", class = "WARLOCK", screenW = 1024, screenH = 768, saved = { Wuber = { tipsOn = false } } })
	d.W.Char().frontDoor = true
	w:advance(15)
	d.W.Driver.SetOnline(true)
	w:advance(20)
	needColumn(d)
	if d.env.WuberNewsCard then d.env.WuberNewsCard:Hide() end
	local big, mini = d.env.WuberDriveButton, d.env.WuberDriveMini
	ok(H.visible(big), "the big button floats")
	big:ClearAllPoints()
	big:SetPoint("TOP", d.env.UIParent, "TOP", 0, -170 / (big:GetScale() or 1))
	local f = card(d, "WuberTestCard", { near = "top", title = "Top" })
	ok(f:Open(true))
	ok(not over(f, big), "clear of the big button") ok(whole(d, f), "on the screen")
	if mini and H.visible(mini) then ok(not over(f, mini), "and of the console") end
	T.clean(w)
end)

test("v3 kit float: beside a given frame, or not at all", function()
	local w, c, UI = rider({ screenW = 1200, screenH = 768 })
	UI.Toggle(false)
	local map = plain(c, 500, 500, 100, 100)
	local f = card(c, "WuberTestCard", { near = function() return map end, title = "Map" })
	ok(f:Open()) w:advance(1)
	ok(not over(f, map), "beside it") ok(whole(c, f))
	f:Close() w:advance(1)
	map:SetSize(1180, 750) map:ClearAllPoints() map:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
	local fine, why = f:Open()
	eq(fine, false, "no place beside it") eq(why, "room") eq(f:Why(), "room") ok(not H.visible(f), "it waits")
	T.clean(w)
end)

test("v3 kit float: no room anywhere: drawn above what it lies over, and the slots are told", function()
	local w, c, UI, covers = rider({ screenW = 1024, screenH = 768 })
	UI.Show("home") w:advance(1)
	local f = card(c, "WuberTestCard", { near = "window", title = "Big", width = 700 }, 400)
	ok(f:Open()) w:advance(1)
	ok(over(f, UI.state.win), "it can't stand clear of the window here") ok(whole(c, f), "but on the screen")
	local rank = c.W.Mod("UI.Kit").strataRank
	ok(rank(f:GetFrameStrata()) > rank(UI.state.win:GetFrameStrata()), "above the window: " .. f:GetFrameStrata())
	eq(covers[f], true, "UI.Cover knows")
	T.clean(w)
end)

test("v3 kit float: the place the player dragged it to is kept while it is on the screen", function()
	local w, c, UI = rider({ screenW = 1600, screenH = 900 })
	UI.Toggle(false)
	local x, y = 200, 300
	local f = card(c, "WuberTestCard", { near = "top", title = "Mine", at = function() return x, y end })
	ok(f:Open())
	local r = H.rect(f)
	ok(math.abs(r.l - 200) < 1 and math.abs(r.b - 300) < 1, "there: " .. r.l .. ", " .. r.b)
	f:Close() w:advance(1)
	x = 1500
	ok(f:Open()) ok(whole(c, f), "a place off the screen is not used")
	T.clean(w)
end)

test("v3 kit float: the Don't show again link acts and then the card goes; an act that says no keeps it", function()
	local w, c, UI = rider()
	local L = c.W.L
	local got, answer = {}, false
	local mod = { Acts = { hush = function(arg) got[#got + 1] = arg return answer, "locked" end } }
	local by
	local f = card(c, "WuberTestCard", { near = "top", title = "Tip", never = { label = L["Don't show again"], act = "hush", arg = "tip7" }, mod = mod,
		onClose = function(p) by = p end })
	ok(f:Open()) w:advance(1)
	ok(H.rect(f.link).b >= H.rect(f).b, "the link is inside the card")
	c:clickOn(f.link)
	eq(got[1], "tip7", "the act ran") ok(H.visible(f), "it said no: the card stays")
	answer = nil
	c:clickOn(f.link) w:advance(1)
	eq(#got, 2) ok(not H.visible(f), "gone") eq(by, true, "by the player")
	T.clean(w)
end)

-- a rider with one driver open to Ratchet, on a page with a button that asks or cancels
local MIA = "mia runner"
local function asking(opts)
	local w = T.newWorld()
	local d = T.driver(w, "Mia Runner", { spot = "Ratchet", netOnly = true })
	T.goOnline(d, { price = 5000 })
	opts = opts or {}
	opts.saved = { Wuber = { coach = true, scale = 1, sizeAsked = true } }
	local c = T.rider(w, T.TESTCHAR, opts)
	T.settle(w)
	w:advance(15)
	if c.env.WuberNewsCard then c.env.WuberNewsCard:Hide() end
	needColumn(c)
	return w, c, c.W.UI
end
local function noSplash(w, UI)
	if UI.state.splashing then UI.EndSplash() end
	UI.RefreshNow()
	w:advance(2)
end

test("v3 kit float: the second click of a double click on its x never reaches the button the card lay over", function()
	local w, c, UI = asking({ screenW = 1600, screenH = 900 })
	-- UI.Cover as it is promised: the invisible button is away while a card that was told is on the screen
	local on, sync = {}, UI.SyncSecure
	function UI.SyncSecure()
		for f in pairs(on) do
			if H.visible(f) then return c.env.WuberRequestButton:Hide() end
		end
		sync()
	end
	function UI.Cover(f, yes) on[f] = yes or nil UI.SyncSecure() end
	T.openConfirm(c, MIA)
	local over, request = c.env.WuberRequestButton, UI.state.screens.confirm.request
	eq(c:topAt(request), over, "control: a click on Request asks")
	local r = H.rect(request)
	local f = card(c, "WuberTestCard", { near = "top", title = "Tip", at = function(self) -- its x in the middle of Request
		return r.l + r.w / 2 + 20 - self.wide, r.b + r.h / 2 + 20 - self.tall
	end })
	ok(f:Open(true)) w:advance(1)
	eq(c:clickOn(f.x), f.x, "control: the first click is on the x")
	w:advance(0.05)
	ok(H.visible(f), "control: the card is still fading")
	c:clickOn(request)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "the second click asked nobody")
	ok(not H.visible(f), "gone") eq(on[f], nil, "UI.Cover knows now")
	eq(c:topAt(request), over, "and Request works again")
	T.clean(w)
end)

test("v3 kit float: opened again while it fades, it never stops covering", function()
	local w, c, UI, covers = rider()
	local said = {}
	UI.Cover = function(f, on) covers[f] = on said[#said + 1] = tostring(on) end
	local f = card(c, "WuberTestCard", { near = "top", title = "Tip" })
	ok(f:Open()) w:advance(1)
	f:Close() w:advance(0.1)
	eq(covers[f], true, "still there: still covering")
	ok(f:Open()) w:advance(1)
	ok(H.visible(f)) eq(table.concat(said, " "):find("false"), nil, "never told off in between")
	f:Close() w:advance(1)
	eq(covers[f], false, "off once it is gone")
	T.clean(w)
end)

test("v3 kit float: with the mouse on it, new words, more content and a second Open change its size, not its place", function()
	local w, c, UI, covers = rider({ screenW = 1600, screenH = 900 })
	UI.Toggle(false)
	local f, part = card(c, "WuberTestCard", { near = "top", title = "Top" })
	ok(f:Open()) w:advance(1)
	local slot = c.env.WuberShareButton
	local was = slot.pill
	slot.pill = plain(c, 200, 40, 700, 200)
	ok(over(f, slot.pill), "control: a slot's drawn button came under the card")
	c:hoverOn(f.x)
	local x = H.rect(f.x)
	local function stays(what)
		local r = H.rect(f.x)
		ok(math.abs(r.l - x.l) < 1 and math.abs(r.b - x.b) < 1, what .. ": the x is where the mouse is, not " .. (r.l - x.l) .. ", " .. (r.b - x.b) .. " away")
		eq(covers[f], true, what .. ": the slots are told")
	end
	local tall = f:GetHeight()
	f:SetTitle("Another title") stays("a title")
	covers[f] = nil
	part:SetHeight(160) f.column:Layout()
	ok(f:GetHeight() > tall + 60, "control: it grew") stays("more content")
	eq(f:Open(), true, "asked to open once more") stays("a second Open")
	w:advance(3) stays("later")
	c:moveMouse(5, 5)
	w:advance(1.5)
	ok(not over(f, slot.pill), "the mouse left: it steps aside") ok(whole(c, f), "on the screen")
	-- nothing else moved, only its size did: it still looks for its place when the mouse has left
	slot.pill = was
	f:Close() w:advance(1) ok(f:Open()) w:advance(2)
	local mid = H.rect(f)
	c:hoverOn(f.x)
	part:SetHeight(700) f.column:Layout()
	c:moveMouse(5, 5)
	w:advance(1.5)
	ok(f:GetHeight() > mid.h + 100, "control: much taller") ok(whole(c, f), "whole on the screen once the mouse has left")
	T.clean(w)
end)

test("v3 kit float: a Don't show again without its act is seen when the card is made, and the whole offer reaches the link", function()
	local w, c, UI = rider()
	local W, Th = c.W, c.W.Theme
	local label = W.L["Don't show again"]
	local function seen(name, opts)
		UI.Float(name, opts)
		local e = tostring(W.lastError)
		W.lastError = nil
		ok(e:find(name, 1, true) and e:find("hush", 1, true), "said at once: " .. e)
	end
	seen("WuberTestCardA", { near = "top", never = { label = label, act = "hush" } })
	seen("WuberTestCardB", { near = "top", never = { label = label, act = "hush" }, mod = { Acts = {} } })
	-- a button that takes offers gets all of it; only the act is the card's own (it closes after it)
	local real, got, gotMod = Th.Pill, nil, nil
	Th.Pill = function(...)
		local b = real(...)
		b.Offer = function(_, offer, mod) got, gotMod = offer, mod end
		return b
	end
	local ran = 0
	local mod = { Acts = { hush = function(arg) ran = ran + arg end } }
	local offer = { label = label, act = "hush", arg = 7, tip = "Why", foot = "Small", sure = "Sure?" }
	local f = card(c, "WuberTestCardC", { near = "top", never = offer, mod = mod })
	Th.Pill = real
	for _, k in ipairs({ "label", "arg", "tip", "foot", "sure" }) do eq(got[k], offer[k], k .. " is handed on") end
	eq(offer.act, "hush", "the offer it was given is not changed")
	ok(f:Open()) w:advance(1)
	eq(UI.Act(gotMod, got.act, got.arg), nil, "the act answers") eq(ran, 7, "it ran")
	w:advance(1) ok(not H.visible(f), "and the card went")
	T.clean(w)
end)

test("v3 kit float: a Don't show again that is off says why and does nothing", function()
	local w, c, UI = rider()
	local said, ran = {}, 0
	UI.Toast = function(text) said[#said + 1] = text end
	local f = card(c, "WuberTestCard", { near = "top", title = "Tip", mod = { Acts = { hush = function() ran = ran + 1 end } },
		never = { label = c.W.L["Don't show again"], act = "hush", off = "After combat" } })
	ok(f:Open()) w:advance(1)
	c:clickOn(f.link) w:advance(1)
	eq(ran, 0, "the act did not run") eq(said[1], "After combat", "the reason") ok(H.visible(f), "the card stays")
	T.clean(w)
end)

test("v3 kit float: shown by its name it is a whole card all the same, and that mistake is seen", function()
	local w, c, UI, covers = rider()
	local by = {}
	local f = card(c, "WuberTestCard", { near = "top", title = "Tip", onClose = function(p) by[#by + 1] = p end })
	ok(f:Open()) w:advance(1) f:Hide()
	c.env.WuberTestCard:Show()
	ok(tostring(c.W.lastError):find("WuberTestCard", 1, true), "said: " .. tostring(c.W.lastError))
	c.W.lastError = nil
	ok(H.visible(f)) eq(covers[f], true, "the slots know") eq(f:Why(), nil, "it is open")
	w:advance(1)
	c:clickOn(f.x) w:advance(1)
	ok(not H.visible(f), "its x closes it") eq(covers[f], false) eq(#by, 2) eq(by[2], true, "by the player")
	T.clean(w)
end)

test("v3 kit float: the whole interface hidden and back: an open card stays open, one that was leaving stays gone", function()
	local w, c, UI, covers = rider()
	local closed = 0
	local f = card(c, "WuberTestCard", { near = "top", title = "Tip", onClose = function() closed = closed + 1 end })
	ok(f:Open()) w:advance(1)
	c.env.UIParent:Hide() w:advance(3) c.env.UIParent:Show() w:advance(1)
	ok(H.visible(f), "still open") eq(closed, 0) eq(covers[f], true)
	f:Close() w:advance(0.05)
	c.env.UIParent:Hide() c.env.UIParent:Show()
	w:advance(1)
	ok(not H.visible(f), "gone") eq(closed, 1, "once") eq(covers[f], false) eq(c.W.lastError, nil, "and nothing to report")
	T.clean(w)
end)

-- (the game sends no OnHide for a frame that is hidden while the whole interface is: Alt-Z, a cinematic)
test("v3 kit float: put away while the whole interface is hidden it is closed like any other time, and it comes again", function()
	for _, how in ipairs({ "Hide", "Close" }) do
		local w, c, UI, covers = rider()
		local by = {}
		local f = card(c, "WuberTestCard", { what = "helperNudge", near = "top", title = "Tip", onClose = function(p) by[#by + 1] = p end })
		ok(f:Open()) w:advance(1)
		c.env.UIParent:Hide()
		w:advance(1)
		f[how](f)
		eq(#by, 1, how .. ": its owner is told") eq(by[1], false, "not by the player")
		eq(f.open, nil, how .. ": it is closed") eq(covers[f], false, how .. ": the slots know")
		eq(UI.OtherCardUp(), nil, how .. ": nothing waits for it")
		w:advance(1)
		c.env.UIParent:Show()
		w:advance(1)
		ok(not H.visible(f), how .. ": still away when the interface is back")
		ok(f:Open()) w:advance(1)
		ok(H.visible(f), how .. ": and it comes again") eq(covers[f], true) eq(#by, 1, "told once")
		f[how](f) w:advance(1)
		ok(not H.visible(f)) eq(#by, 2, how .. ": as ever")
		eq(c.W.lastError, nil)
		T.clean(w)
	end
end)

test("v3 kit float: opened again by its owner the moment it is put away, it stays open, the interface hidden or not", function()
	for _, hidden in ipairs({ false, true }) do
		local w, c, UI, covers = rider()
		local f, again
		f = card(c, "WuberTestCard", { near = "top", title = "Tip", onClose = function() if again then again = nil f:Open(true) end end })
		ok(f:Open()) w:advance(1)
		if hidden then c.env.UIParent:Hide() end
		again = true
		f:Hide()
		c.env.UIParent:Show()
		w:advance(1)
		ok(H.visible(f), "it is there") eq(f.open, true) eq(covers[f], true)
		T.clean(w)
	end
end)

test("v3 kit float: a frame whose scale reads 0 is where UIParent's scale puts it: dropped like that, the card stays there", function()
	local w, c, UI = rider({ screenW = 1600, screenH = 900 })
	UI.Toggle(false)
	local told
	local f = card(c, "WuberTestCard", { near = "top", title = "Mine", drag = function(l, t) told = { l, t } end })
	ok(f:Open()) w:advance(0.5)
	local was = H.rect(f)
	local scale = f.GetEffectiveScale
	f.GetEffectiveScale = function() return 0 end
	f:GetScript("OnDragStart")(f, "LeftButton")
	f:GetScript("OnDragStop")(f, "LeftButton")
	f.GetEffectiveScale = scale
	ok(told and math.abs(told[1] - was.l) < 1 and math.abs(told[2] - was.b - was.h) < 1, "the place it was left at: " .. tostring(told and told[1]) .. ", " .. tostring(told and told[2]))
	ok(math.abs(H.rect(f).l - was.l) < 1 and math.abs(H.rect(f).b - was.b) < 1, "and it is still there")
	T.clean(w)
end)

test("v3 kit float: the Don't show again words have the same room above and below, and touch nothing", function()
	local w, c, UI = rider()
	local f = card(c, "WuberTestCard", { near = "top", title = "Tip", mod = { Acts = { hush = function() end } },
		never = { label = c.W.L["Don't show again"], act = "hush" } })
	local b = c.W.Theme.Pill(f.column.foot, "Go", "primary", 100)
	f.column:Foot(b)
	ok(f:Open()) w:advance(1)
	local card_, words, button, link = H.rect(f), H.rect(f.link.label), H.rect(b), H.rect(f.link)
	local above, below = button.b - (words.b + words.h), words.b - card_.b
	ok(math.abs(above - below) <= 2, "above " .. above .. ", below " .. below)
	ok(above >= 8 and above <= 18, "neither tight nor loose: " .. above)
	ok(link.b + link.h <= button.b and link.b >= card_.b, "it can't be hit in place of the button")
	T.clean(w)
end)

-- Is there a height at which the card covers the button in a fight although there was room for it out of one? open(w, c, UI)
-- shows the page, button(UI) is its drawn button.
local function sameInFight(open, button, before)
	local function run(fight)
		local w, c, UI = asking({ screenW = 1024, screenH = 768 })
		if before then before(w, c, UI) end
		if fight then w:enterCombat(c) end
		local out, cards = {}, {}
		for i, h in ipairs({ 120, 220, 320, 420 }) do cards[i] = card(c, "WuberTestCard" .. i, { near = "window", title = "Card", width = 320 }, h) end
		open(w, c, UI)
		local b = button(UI)
		ok(H.visible(b), "control: the button is drawn")
		for i, f in ipairs(cards) do
			ok(f:Open(true)) w:advance(2.5)
			out[i] = over(f, b)
			if fight and not out[i] then ok(c:topAt(b) ~= f, "a click on it does not land on the card") end
			f:Close() w:advance(1)
		end
		T.clean(w)
		return out
	end
	local calm, fight = run(false), run(true)
	ok(not (calm[1] and calm[2] and calm[3] and calm[4]), "control: out of a fight there is room for some of them")
	for i, covered in ipairs(calm) do
		if not covered then ok(not fight[i], "card " .. i .. ": there is room, so it stands clear in a fight too") end
	end
end

test("v3 kit float: in a fight it stands clear of a Request button on a page that was first opened in that fight", function()
	sameInFight(function(w, _, UI) UI.Show("confirm", MIA) noSplash(w, UI) end, function(UI) return UI.state.screens.confirm.request end)
	sameInFight(function(w, c, UI) c.W.SetAdvanced(false) UI.state.wherePlace = "Ratchet" UI.Show("home") noSplash(w, UI) end,
		function(UI) return UI.state.screens.home.where.go end)
end)

test("v3 kit float: in a fight it stands clear of Cancel on a page that was first opened in that fight", function()
	sameInFight(function(w, _, UI) UI.Toggle(true) noSplash(w, UI) end, function(UI)
		eq(UI.state.screen, "finding", "control: the page that looks for a driver")
		return UI.state.screens.finding.cancel
	end, function(w, c) ok(c.W.RequestRide(MIA), "control: asked") w:advance(0.5) end)
end)

test("v3 kit float: Where to? opened in a fight under an open card: the card steps aside and Summon me asks", function()
	local w, c, UI = asking({ screenW = 1024, screenH = 768 })
	c.W.SetAdvanced(false)
	w:enterCombat(c)
	local f = card(c, "WuberTestCard", { near = "window", title = "Card", width = 320 }, 196)
	ok(f:Open(true)) w:advance(1)
	UI.state.wherePlace = "Ratchet"
	UI.Show("home") noSplash(w, UI)
	local go = UI.state.screens.home.where.go
	ok(H.visible(go) and H.visible(f), "control: both are up")
	ok(not over(f, go), "clear of Summon me")
	c:clickOn(go) w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 1, "one click, one request")
	T.clean(w)
end)

-- what a card may ask for beside its place (opts.layer, solid, edge, room, drag, follow)
test("v3 kit float: never lower than the layer it asks for, and over the open world map, also when the map is raised later", function()
	local w, c, UI = rider({ screenW = 1600, screenH = 900 })
	UI.Toggle(false)
	local rank = c.W.Mod("UI.Kit").StrataRank
	local low = card(c, "WuberTestLow", { near = "top", title = "Low" })
	ok(low:Open())
	ok(rank(low:GetFrameStrata()) < rank("FULLSCREEN_DIALOG"), "control: by itself it stands low: " .. low:GetFrameStrata())
	low:Close() w:advance(1)
	local high = card(c, "WuberTestHigh", { near = "top", title = "High", layer = "FULLSCREEN_DIALOG" })
	ok(high:Open())
	eq(high:GetFrameStrata(), "FULLSCREEN_DIALOG", "as asked")
	high:Close() w:advance(1)
	local map = c.env.WorldMapFrame
	map:ClearAllPoints() map:SetAllPoints(c.env.UIParent) map:SetFrameStrata("FULLSCREEN") map:SetFrameLevel(300) map:Show()
	local function above(when)
		local cs, ms = rank(low:GetFrameStrata()), rank(map:GetFrameStrata())
		ok(cs > ms or cs == ms and low:GetFrameLevel() > map:GetFrameLevel(), ("%s: card %s %d, map %s %d"):format(when, low:GetFrameStrata(), low:GetFrameLevel(), map:GetFrameStrata(), map:GetFrameLevel()))
	end
	ok(low:Open(true)) w:advance(0.5)
	above("a click opens it over the map")
	map:SetFrameStrata("FULLSCREEN_DIALOG") map:SetFrameLevel(2000)
	w:advance(1.5)
	above("the game raised the map")
	eq(c.W.lastError, nil)
	T.clean(w)
end)

test("v3 kit float: with room for its tallest page its upper left corner stays while the pages change", function()
	local w, c, UI = rider({ screenW = 1600, screenH = 900 })
	UI.Toggle(true) w:advance(1)
	local f, part = card(c, "WuberTestCard", { near = "window", title = "Pages", room = 500 }, 300)
	ok(f:Open()) w:advance(0.5)
	local r = H.rect(f)
	local top, left = r.b + r.h, r.l
	for _, h in ipairs({ 60, 420, 120 }) do
		part:SetHeight(h)
		f.column:Layout()
		w:advance(1.5)
		r = H.rect(f)
		ok(math.abs(r.b + r.h - top) < 1 and math.abs(r.l - left) < 1, h .. " high: its corner moved to " .. r.l .. ", " .. (r.b + r.h) .. " from " .. left .. ", " .. top)
		ok(whole(c, f), h .. " high: whole on the screen")
	end
	eq(c.W.lastError, nil)
	T.clean(w)
end)

test("v3 kit float: dragged it stays where the player left it, with its top kept, never off the screen; not in a fight", function()
	local w, c, UI, covers = rider({ screenW = 1600, screenH = 900 })
	UI.Toggle(true) w:advance(1)
	local told
	local f, part = card(c, "WuberTestCard", { near = "window", title = "Mine", drag = function(l, t) told = { l, t } end }, 100)
	ok(f:Open()) w:advance(0.5)
	local function drop(l, t)
		f:GetScript("OnDragStart")(f, "LeftButton")
		f:ClearAllPoints() f:SetPoint("TOPLEFT", c.env.UIParent, "BOTTOMLEFT", l, t) -- (what StartMoving does with the mouse)
		w:advance(2)
		f:GetScript("OnDragStop")(f, "LeftButton")
		w:advance(2)
	end
	local s = H.rect(c.env.UIParent)
	drop(700, 500)
	local r = H.rect(f)
	ok(math.abs(r.l - 700) < 1 and math.abs(r.b + r.h - 500) < 1, "where it was left: " .. r.l .. ", " .. r.b + r.h)
	ok(told and math.abs(told[1] - 700) < 1 and math.abs(told[2] - 500) < 1, "its owner is told, to save it") eq(covers[f], true, "and it still covers")
	part:SetHeight(220) f.column:Layout() w:advance(1.5)
	r = H.rect(f)
	ok(math.abs(r.b + r.h - 500) < 1, "more in it: its top stays")
	drop(s.w - 40, 30)
	ok(whole(c, f), "left half off the screen: whole on it again")
	local before = H.rect(f)
	w:enterCombat(c)
	f:GetScript("OnDragStart")(f, "LeftButton")
	ok(not f.dragging, "a fight: it is not picked up")
	w:leaveCombat(c)
	eq(H.rect(f).l, before.l)
	f:Close() w:advance(1)
	f.put = { 100, 600 }
	ok(f:Open()) w:advance(0.5)
	r = H.rect(f)
	ok(math.abs(r.l - 100) < 1 and math.abs(r.b + r.h - 600) < 1, "a saved place is used at Open")
	eq(c.W.lastError, nil)
	T.clean(w)
end)

test("v3 kit float: a place that belongs to the window goes along while the window is dragged; any other stays", function()
	local w, c, UI = rider({ screenW = 1600, screenH = 900 })
	UI.Toggle(true) w:advance(1)
	local win = c.env.WuberFrame
	local function at() return 900, 200 end
	local along, stays = card(c, "WuberTestAlong", { near = "window", at = at, follow = true }), card(c, "WuberTestStays", { near = "window", at = function() return 1250, 200 end })
	ok(along:Open()) ok(stays:Open()) w:advance(0.5)
	local a, b, p = H.rect(along), H.rect(stays), H.rect(win)
	ok(math.abs(a.l - 900) < 1 and math.abs(a.b - 200) < 1, "control: its place")
	win:ClearAllPoints() win:SetPoint("BOTTOMLEFT", c.env.UIParent, "BOTTOMLEFT", 60, 120)
	local a2, b2, p2 = H.rect(along), H.rect(stays), H.rect(win)
	ok(math.abs(p2.l - p.l) > 5, "control: the window moved")
	ok(math.abs((a2.l - a.l) - (p2.l - p.l)) < 1 and math.abs((a2.b - a.b) - (p2.b - p.b)) < 1, "it went along")
	ok(math.abs(b2.l - b.l) < 0.01, "the other stayed")
	T.clean(w)
end)

test("v3 kit float: a solid one lets nothing through, and an edge it asks for is one colour all round, in every theme", function()
	local w, c, UI = rider()
	local Th = c.W.Theme
	local f = card(c, "WuberTestCard", { near = "top", title = "Whole", solid = true, edge = "gold" })
	ok(f:Open()) w:advance(0.5)
	for _, theme in ipairs({ "daylight", "molten", "classic" }) do
		Th.SetTheme(theme)
		local _, _, _, a = f.under.parts.M:GetVertexColor()
		ok(a == 1 and f.under.parts.M:IsShown(), theme .. ": full")
		local r, g, b = Th.RGB("gold")
		for _, k in ipairs({ "TL", "BR" }) do
			local t = f.card.border.parts[k]
			local r2, g2, b2, a2 = t:GetVertexColor()
			local fade = H.state[t].gradient -- (a line that faded once is always drawn with a gradient: then both its ends are the colour)
			for n = 2, fade and 3 or 1 do
				local x = fade[n]
				ok(math.abs(x.r - r) + math.abs(x.g - g) + math.abs(x.b - b) < 0.02 and x.a == 1, theme .. ": the edge at " .. k .. ", end " .. n .. ", is as strong as anywhere")
			end
			ok(fade or a2 == 1 and math.abs(r - r2) < 0.02 and math.abs(g - g2) < 0.02 and math.abs(b - b2) < 0.02, theme .. ": the edge at " .. k)
		end
	end
	T.clean(w)
end)
