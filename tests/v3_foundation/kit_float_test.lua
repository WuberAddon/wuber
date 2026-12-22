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
	opts.saved = { Wuber = { coach = true } }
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

local function click(b) H.state[b].scripts.OnClick(b, "LeftButton") end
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
	eq(f:Close(), true) eq(covers[f], false, "covers nothing any more")
	eq(f:Close(true), false, "closed already")
	w:advance(1)
	ok(not H.visible(f), "gone")
	eq(#closed, 1, "told once") eq(closed[1], false, "not by the player")
	ok(f:Open()) w:advance(1)
	click(f.x) w:advance(1)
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
	click(f.link)
	eq(got[1], "tip7", "the act ran") ok(H.visible(f), "it said no: the card stays")
	answer = nil
	click(f.link) w:advance(1)
	eq(#got, 2) ok(not H.visible(f), "gone") eq(by, true, "by the player")
	T.clean(w)
end)
