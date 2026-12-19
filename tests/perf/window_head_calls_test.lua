-- Window (Wuber/UI/Window.lua, UI.HeadPush and UI.HeadHit): the look at the pushed pages that every refresh makes asks each
-- page once whether it shows (not twice), reads the drag strip's width once, and builds no table for the children of a
-- page it walks. What must not change: the cog and the strip's hit rect come out as before for every pushed page that is
-- up or gone, and a page that makes its back arrow late is still found.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local function openWindow()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	r.wide = true
	T.settle(w)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W.UI, r.W.UI.state
end

-- a page with rows (each a frame with a few children), one of them holding a back arrow
local function makePage(env, ui, rows, arrow)
	local page = env.CreateFrame("Frame", nil, ui.win)
	page:SetAllPoints(ui.win)
	local list = { page }
	for i = 1, rows do
		local row = env.CreateFrame("Frame", nil, page)
		row:SetSize(300, 20)
		row:SetPoint("TOPLEFT", page, "TOPLEFT", 10, -40 - i * 22)
		list[#list + 1] = row
		for _ = 1, 2 do list[#list + 1] = env.CreateFrame("Frame", nil, row) end
	end
	local back
	if arrow then
		back = env.CreateFrame("Button", nil, page)
		back:SetSize(32, 32)
		back:SetPoint("TOPLEFT", page, "TOPLEFT", 12, -12)
		back.wuberBackArrow = true
		list[#list + 1] = back
	end
	return page, back, list
end

-- the calls the pushed pages are asked: IsVisible and GetChildren, on every frame of the pages
local function counting(frames)
	local n = { IsVisible = 0, GetChildren = 0 }
	for _, f in ipairs(frames) do
		for _, m in ipairs({ "IsVisible", "GetChildren" }) do
			local was = f[m]
			f[m] = function(...) n[m] = n[m] + 1 return was(...) end
		end
	end
	return n
end

test("perf window: a look at the pushed pages asks each page once and makes no table per frame", function()
	local w, r, UI, ui = openWindow()
	local env = r.env
	local all = {}
	local shownPage, back, l1 = makePage(env, ui, 20, true)
	local hiddenA, _, l2 = makePage(env, ui, 5, true)
	local hiddenB, _, l3 = makePage(env, ui, 5, false)
	for _, l in ipairs({ l1, l2, l3 }) do for _, f in ipairs(l) do all[#all + 1] = f end end
	UI.HeadPush(hiddenA) UI.HeadPush(hiddenB) UI.HeadPush(shownPage)
	hiddenA:Hide() hiddenB:Hide()
	UI.HeadPush() UI.HeadPush()
	local n = counting(all)
	UI.HeadPush()
	print(("perf window: one page up of three: IsVisible %d, GetChildren %d"):format(n.IsVisible, n.GetChildren))
	-- before this change: IsVisible 7 (the pages twice and the arrow), GetChildren 61, 10.0 KB per look
	ok(n.IsVisible <= 4, "IsVisible: three pages once, and the arrow: " .. n.IsVisible)
	shownPage:Hide()
	n.IsVisible, n.GetChildren = 0, 0
	UI.HeadPush()
	print(("perf window: none up: IsVisible %d, GetChildren %d"):format(n.IsVisible, n.GetChildren))
	-- before: IsVisible 6
	ok(n.IsVisible <= 3, "IsVisible with none up: " .. n.IsVisible)
	eq(n.GetChildren, 0, "a hidden page is not walked")
	shownPage:Show()
	local alloc = dofile(T.dir .. "/lib/alloc.lua")(T.H)
	local kb = alloc(function() for _ = 1, 20 do UI.HeadPush() end end) / 20
	print(("perf window: KB per look with a page up: %.2f"):format(kb))
	ok(kb < 7, "KB per look with a page up: " .. kb)
	shownPage:Hide()
	kb = alloc(function() for _ = 1, 20 do UI.HeadPush() end end) / 20
	print(("perf window: KB per look with none up: %.2f"):format(kb))
	ok(kb < 0.3, "KB per look with none up: " .. kb)
	T.clean(w)
end)

-- what the cog and the strip come to after a look, whichever road the look took: a look by HeadPush hands HeadHit the
-- answers it has just got; a HeadHit of its own asks again. The two must agree in every state.
test("perf window: the cog and the strip come out the same by HeadPush's look and by a look of HeadHit's own", function()
	local w, r, UI, ui = openWindow()
	local env = r.env
	local pageA, backA = makePage(env, ui, 3, true)
	local pageB, backB = makePage(env, ui, 3, false)
	UI.HeadPush(pageA) UI.HeadPush(pageB)
	pageA:Hide() pageB:Hide()
	local function state(what)
		local any = UI.HeadPush()
		local viaPush = ui.top.wuberHitLeft
		local cog = ui.gear:IsShown()
		local own = UI.HeadHit()
		eq(own, viaPush, what .. ": the strip")
		eq(ui.top.wuberHitLeft, viaPush, what .. ": the hit rect")
		eq(cog, not any, what .. ": the cog steps aside while a page is up")
		return any, viaPush
	end
	local any, plain = state("none up")
	pageA:Hide() pageB:Hide()
	state("both hidden")
	pageA:Show()
	local up, cut = state("A up")
	eq(up, true, "a page up")
	ok(cut > plain, "the strip starts past A's arrow")
	pageB:Show()
	state("both up")
	-- a page that makes its arrow after it was pushed is found at the next look
	local late = env.CreateFrame("Button", nil, pageB)
	late:SetSize(32, 32)
	late:SetPoint("TOPLEFT", pageB, "TOPLEFT", 60, -12)
	late.wuberBackArrow = true
	local _, wider = state("B made an arrow late")
	ok(wider >= cut, "the late arrow counts")
	late:Hide()
	state("the late arrow hidden")
	pageA:Hide() pageB:Hide()
	local gone, back = state("all gone")
	eq(gone, false, "no page up")
	eq(back, plain, "as at the start")
	T.clean(w)
end)
