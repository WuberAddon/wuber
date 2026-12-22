-- tests/v3_shell/page_test.lua: UI.Page (UI/Window.lua), a page pushed over a tab: the way back, a header that keeps clear of the
-- window's buttons, the slide, and that no invisible button lies still while something moves. UI.Driver.Screens' Screen is a
-- cover of it.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function rider(opts)
	local w = T.newWorld()
	opts = opts or {}
	opts.saved = { Wuber = { coach = true } }
	local c = T.rider(w, T.TESTCHAR, opts)
	c.W.UI.Toggle(true)
	w:advance(4)
	return w, c, c.W.UI
end
-- a page in the Trips tab, over a frame of the tab's own
local function pageIn(w, c, opts)
	local UI = c.W.UI
	UI.SelectTab("Trips")
	w:advance(1)
	local body = UI.GetTab("Trips")
	local p = UI.Page(body, opts)
	return p, body
end
local function part(c, page, h)
	local f = c.env.CreateFrame("Frame", nil, page.column.body)
	f:SetHeight(h)
	page.column:Add(f)
	return f
end
local function shown(body, skip)
	local list = {}
	for _, f in ipairs({ body:GetChildren() }) do if f ~= skip and f:IsShown() then list[#list + 1] = f end end
	return list
end
local function near(a, b, tol, what) ok(math.abs(a - b) <= tol, what .. ": " .. a .. " is " .. b) end
local function apart(a, b)
	a, b = H.rect(a), H.rect(b)
	return a.l >= b.l + b.w or b.l >= a.l + a.w or a.b >= b.b + b.h or b.b >= a.b + a.h
end

test("v3 shell page: it opens over the tab, the way back closes it and the tab is as it was", function()
	local w, c, UI = rider()
	local heard = {}
	local p, body = pageIn(w, c, { title = "One trip", onBack = function() heard[#heard + 1] = "back" end })
	p.enter = function(arg) heard[#heard + 1] = "enter " .. tostring(arg) end
	p.leaveScreen = function() heard[#heard + 1] = "leave" end
	local before = shown(body, p.frame)
	ok(#before > 0, "control: the tab shows something")
	ok(p.frame:IsShown() == false and p:IsOpen() == false, "a new page is shut")
	eq(p:Open("x"), true, "it opens")
	eq(p:Open(), false, "once")
	w:advance(1)
	ok(p.frame:IsVisible(), "it is on screen")
	eq(#shown(body, p.frame), 0, "nothing of the tab shows beside it: a page on glass has no wall behind it")
	local b, f = H.rect(body), H.rect(p.frame)
	near(f.l, b.l, 0.01, "in its place") near(f.w, b.w, 0.01, "as wide")
	eq(UI.state.gear:IsShown(), false, "the cog steps aside while a pushed page shows")
	ok(c:topAt(p.back) == p.back, "the mouse reaches the way back")
	p.back:Click()
	w:advance(1)
	eq(p.frame:IsShown(), false, "gone")
	eq(p:IsOpen(), false, "and it knows")
	local after = shown(body, p.frame)
	eq(#after, #before, "the tab shows what it showed")
	for i = 1, #before do ok(before[i] == after[i], "the same parts") end
	eq(UI.state.gear:IsShown(), true, "the cog is back")
	eq(table.concat(heard, ","), "enter x,back,leave", "what the page hears, in this order")
	T.clean(w)
end)

test("v3 shell page: onBack may keep the page open, for a step back inside it", function()
	local w, c = rider()
	local step = 2
	local p = pageIn(w, c, { title = "Crew", onBack = function()
		if step > 1 then step = step - 1 return true end
	end })
	p:Open()
	w:advance(1)
	p.back:Click()
	w:advance(1)
	eq(step, 1, "one step back")
	ok(p.frame:IsVisible(), "still there")
	p.back:Click()
	w:advance(1)
	eq(p.frame:IsShown(), false, "from the first step it closes")
	T.clean(w)
end)

test("v3 shell page: no invisible button lies still while it slides, and they are laid again when it stands", function()
	local w, c, UI = rider()
	local p = pageIn(w, c, { title = "One trip" })
	w:advance(1)
	ok(UI.state.animUntil <= w.time, "control: nothing moves")
	p:Open()
	ok(UI.state.animUntil > w.time, "while it slides (the older way)")
	w:advance(1)
	ok(UI.state.animUntil <= w.time, "it stands")
	-- the shared call, once UI.Secure has it
	local held, let, synced = {}, {}, 0
	UI.HoldSlots = function(owner, seconds)
		ok(type(seconds) == "number" and seconds > 0 and seconds <= 1, "never without an end")
		held[owner] = (held[owner] or 0) + 1
		return true
	end
	UI.ReleaseSlots = function(owner) let[owner] = (let[owner] or 0) + 1 return true end
	p:Close()
	eq(held[p], 1, "the page holds them") eq(let[p], nil, "for as long as it moves")
	w:advance(1)
	eq(let[p], 1, "and lets go when it stands")
	UI.SelectTab("Ride")
	w:advance(1)
	ok(held.tab, "a chosen tab holds them too")
	T.clean(w)
end)

test("v3 shell page: in a fight nothing travels, it is there and gone at once", function()
	local w, c, UI = rider()
	local p, body = pageIn(w, c, { title = "One trip" })
	w:enterCombat(c, { stay = true })
	p:Open()
	local b, f = H.rect(body), H.rect(p.frame)
	ok(p.frame:IsVisible(), "it shows")
	near(f.l, b.l, 0.01, "in its place at once")
	eq(#shown(body, p.frame), 0, "alone")
	p:Close()
	eq(p.frame:IsShown(), false, "gone at once")
	ok(#shown(body, p.frame) > 0, "the tab is back at once")
	w:leaveCombat(c)
	w:advance(1)
	T.clean(w)
end)

test("v3 shell page: a page over a page; the lower one closed first; the lit tab and another Ride screen put all away", function()
	local w, c, UI = rider()
	local p, body = pageIn(w, c, { title = "One" })
	local q = UI.Page(body, { title = "Two" })
	local before = shown(body)
	p:Open() w:advance(1)
	q:Open() w:advance(1)
	ok(q.frame:IsVisible() and not p.frame:IsShown(), "only the upper one shows")
	q:Close() w:advance(1)
	ok(p.frame:IsVisible() and not q.frame:IsShown(), "and back")
	q:Open() w:advance(1)
	p:Close() w:advance(1)
	ok(q.frame:IsVisible(), "the lower one went: the upper one stays")
	q:Close() w:advance(1)
	eq(#shown(body), #before, "the tab is back")
	p:Open() w:advance(1)
	UI.SelectTab("Trips")
	w:advance(1)
	eq(p.frame:IsShown(), false, "the lit tab goes back to the tab's own page")
	eq(#shown(body), #before, "which shows")
	-- over the Ride tab
	UI.SelectTab("Ride")
	w:advance(1)
	local ride = UI.GetTab("Ride")
	local r = UI.Page(ride, { title = "Three" })
	r:Open() w:advance(1)
	ok(r.frame:IsVisible(), "over Home")
	UI.Show("home")
	w:advance(1)
	eq(r.frame:IsShown(), false, "Home was asked for: nothing lies over it")
	ok(UI.state.screens.home.frame:IsVisible(), "and Home shows")
	T.clean(w)
end)

test("v3 shell page: the header wraps and never runs under the window's buttons; what lies below starts under it", function()
	for _, lang in ipairs({ "enUS", "deDE" }) do
		local w, c, UI = rider({ locale = lang })
		local p = pageIn(w, c, { title = "Trip" })
		p:Open()
		w:advance(1)
		local function check(what)
			local buttons = { UI.state.close, UI.state.phone.fold }
			for _, fs in ipairs({ p.title, p.small }) do
				if (fs:GetText() or "") ~= "" then
					eq(fs:IsTruncated(), false, what .. ": whole")
					for _, b in ipairs(buttons) do if b:IsVisible() then ok(apart(fs, b), what .. ": clear of the window's buttons") end end
					ok(apart(fs, p.back), what .. ": clear of the way back")
					local a, s = H.rect(fs), H.rect(p.stage)
					ok(a.b >= s.b + s.h - 0.6, what .. ": above the content")
				end
			end
		end
		check("short")
		local one = p.stageTop
		p:SetTitle("Undercity to Everlook, in Winterspring", "Yesterday, 50s")
		w:advance(0.5)
		check("long")
		ok(p.stageTop >= one, "a taller header moves the content down")
		-- step dots: clear of everything in the header
		p:SetTitle("Your crew")
		p:Steps(3, 2)
		w:advance(0.5)
		check("dots")
		ok(p.dotRow:IsVisible(), "the dots show")
		for _, o in ipairs({ UI.state.close, UI.state.phone.fold, p.title, p.back }) do
			if o:IsVisible() then ok(apart(p.dotRow, o), "the dots are clear of the header") end
		end
		local d, s = H.rect(p.dotRow), H.rect(p.stage)
		ok(d.b >= s.b + s.h - 0.6, "and above the content")
		p:Steps(0)
		eq(p.dotRow:IsShown(), false, "no steps, no dots")
		T.clean(w)
	end
end)

test("v3 shell page: a slide between two steps moves only the content, and the new step stands at its end", function()
	local w, c, UI = rider()
	local p = pageIn(w, c, { title = "Crew", foot = true })
	local a, b = part(c, p, 60), part(c, p, 80)
	b:Hide()
	p.column:Layout()
	p:Open()
	w:advance(1)
	local head, home = H.rect(p.back).l, H.rect(p.column).l
	p:Turn(true, function() a:Hide() b:Show() p.column:Layout() end)
	ok(H.rect(p.column).l > home + 1, "the new step comes in from the right")
	near(H.rect(p.back).l, head, 0.01, "the header stands")
	ok(UI.state.animUntil > w.time, "no invisible button lies still meanwhile")
	w:advance(1)
	near(H.rect(p.column).l, home, 0.01, "it has arrived")
	ok(b:IsVisible() and not a:IsVisible(), "with the new step")
	p:Turn(false, function() b:Hide() a:Show() p.column:Layout() end)
	ok(H.rect(p.column).l < home - 1, "back: from the left")
	w:advance(1)
	near(H.rect(p.column).l, home, 0.01, "it has arrived")
	ok(a:IsVisible() and p.column:IsVisible(), "the first step again")
	T.clean(w)
end)

test("v3 shell page: over a map the sheet stands as high as its content asks, between its two distances", function()
	local w, c = rider()
	local p = pageIn(w, c, { title = "Where to?", over = { min = 90, max = 300 }, foot = true })
	local said = {}
	p.onTop = function(top) said[#said + 1] = top end
	local x = part(c, p, 40)
	p.column:Layout()
	p:Open()
	w:advance(1)
	eq(p:Top(), 300, "little in it: as low as it may go")
	local page = H.rect(p.frame)
	local function top() local r = H.rect(p.sheet) return page.b + page.h - r.b - r.h end
	near(top(), 300, 0.6, "and there it stands")
	x:SetHeight(330)
	p.column:Layout()
	w:advance(0.2)
	ok(p:Top() < 300 and p:Top() > 90, "more in it: higher (" .. p:Top() .. ")")
	near(top(), p:Top(), 0.6, "where it says")
	eq(said[#said], p:Top(), "the map is told")
	ok(p.column.scroll.max < 1, "all of it shows: nothing to scroll")
	x:SetHeight(1200)
	p.column:Layout()
	w:advance(0.2)
	eq(p:Top(), 90, "never over its highest place")
	ok(p.column.scroll.max > 100, "the rest scrolls")
	ok(H.rect(p.behind).h > 300, "the map goes on under the sheet's round corners")
	T.clean(w)
end)

test("v3 shell page: the driver's pages are made with it and stand where they stood", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local UI = d.W.UI
	UI.Toggle(true)
	w:advance(4)
	UI.SelectTab("Drive")
	w:advance(1)
	local make = d.W.Mod("UI.Driver.Screens").Screen
	local s = make(UI.GetTab("Drive"), "Blocked", 40)
	ok(s.page and s.frame == s.page.frame and s.back == s.page.back, "one page underneath")
	for _, k in ipairs({ "frame", "back", "title", "right", "scroll", "content", "bar" }) do ok(type(s[k]) == "table", "s." .. k) end
	eq(s.scrollY, 50, "the scroll area starts where it did")
	eq(s.title:GetText(), "Blocked", "the title")
	local p, _, _, x, y = s.back:GetPoint(1)
	eq(p .. x .. y, "TOPLEFT14-12", "the way back stands where it stood")
	local back = 0
	s.onBack = function() back = back + 1 return true end
	s.frame:Show()
	s.back:Click()
	eq(back, 1, "a page's own way back is asked first")
	T.clean(w)
end)
