-- tests/v3_toasts/clear_test.lua: a toast (UI/Toasts.lua) never covers a button that asks, pays or casts, wherever the button stands and
-- whatever the screen's size; it moves away from one that comes up later; and a click on a toast never goes to an invisible button under
-- it. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots/setup.lua")(T)

local SIZES = { { 1024, 768 }, { 1365, 768 }, { 1820, 1024 } }
local WORDS = "Mia now drives to Undercity for 50s"

local function rider(sw, sh)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.db.coach = true
	H.state[r.env.UIParent].w, H.state[r.env.UIParent].h = sw, sh
	r:fire("DISPLAY_SIZE_CHANGED")
	w:advance(1)
	return w, r, r.W
end
-- one of the game's own windows, or a drawn button, at a place of the screen
local function box(r, name, l, b, w, h)
	local f = r.env[name] or r.env.CreateFrame("Button", name, r.env.UIParent)
	r.env[name] = f
	f:SetParent(r.env.UIParent)
	f:SetSize(w, h)
	f:ClearAllPoints()
	f:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", l, b)
	f:Show()
	return f
end
local function hits(a, b) return a.l < b.l + b.w - 0.5 and a.l + a.w > b.l + 0.5 and a.b < b.b + b.h - 0.5 and a.b + a.h > b.b + 0.5 end
local function clear(toast, f, sw, sh, what)
	local t, b = H.rect(toast), H.rect(f)
	ok(H.visible(toast) and H.visible(f), what .. ": both on the screen")
	ok(not hits(t, b), ("%s: the toast (%.0f,%.0f %.0fx%.0f) lies over the button (%.0f,%.0f %.0fx%.0f)"):format(what, t.l, t.b, t.w, t.h, b.l, b.b, b.w, b.h))
	ok(t.l >= -0.5 and t.b >= -0.5 and t.l + t.w <= sw + 0.5 and t.b + t.h <= sh + 0.5, what .. ": the toast is on the screen")
end

test("toasts clear: the game's Accept, Trade and Send windows are never under a toast, on three screens", function()
	for _, size in ipairs(SIZES) do
		local sw, sh = size[1], size[2]
		local w, r, W = rider(sw, sh)
		for _, name in ipairs({ "StaticPopup1", "StaticPopup2", "TradeFrame", "SendMailFrame" }) do
			-- where the toast goes by itself
			local f = box(r, name, sw / 2 - 160, sh - 200, 320, 190)
			local t = W.UI.Toast(WORDS .. " " .. name, "warn")
			clear(t, f, sw, sh, name .. " at " .. sw)
			w:advance(1)
			clear(t, f, sw, sh, name .. " at " .. sw .. ", a second later")
			f:Hide()
			w:advance(12)
		end
		T.clean(w)
	end
end)

test("toasts clear: a button that comes up under a toast is free within half a second", function()
	local w, r, W = rider(1365, 768)
	local t = W.UI.Toast(WORDS, "favonline", function() end, true, { label = "Ride", fn = function() end })
	w:advance(1)
	local at = H.rect(t)
	local f = box(r, "StaticPopup1", at.l, at.b, 320, 100)
	ok(hits(H.rect(t), H.rect(f)), "control: it comes up right under the toast")
	w:advance(0.5)
	clear(t, f, 1365, 768, "the popup")
	local x = H.rect(t).l
	w:advance(2)
	eq(H.rect(t).l, x, "and the toast stands still there")
	T.clean(w)
end)

test("toasts clear: wherever the window stands, narrow or wide, its own Request button is free", function()
	for _, size in ipairs(SIZES) do
		local S = X.scene()
		local sw, sh = size[1], size[2]
		H.state[S.env.UIParent].w, H.state[S.env.UIParent].h = sw, sh
		S.r:fire("DISPLAY_SIZE_CHANGED")
		for _, wide in ipairs({ false, true }) do
			S.r.wide = wide
			S.UI.Toggle(true)
			S.w:advance(2)
			S.UI.Show("confirm", S.akey)
			S.w:advance(2)
			local b = S.UI.SlotButtons().request
			ok(b and H.visible(b), "control: Request is drawn")
			for _, at in ipairs({ { "TOP", 0, -10 }, { "CENTER", 0, 0 }, { "TOPLEFT", 10, -10 }, { "TOPRIGHT", -10, -10 }, { "BOTTOM", 0, 10 } }) do
				local win = S.UI.state.win
				win:ClearAllPoints()
				win:SetPoint(at[1], S.env.UIParent, at[1], at[2], at[3])
				local t = S.UI.Toast(WORDS .. at[1] .. tostring(wide), "favonline", function() end, true, { label = "Ride", fn = function() end })
				S.w:advance(0.6)
				clear(t, b, sw, sh, ("window %s at %d, %s"):format(at[1], sw, wide and "wide" or "narrow"))
			end
		end
		T.clean(S.w)
	end
end)

test("toasts clear: the driver's big button in the way: the toast goes somewhere else, also in a fight", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	d.W.Char().wizard = true
	T.goOnline(d)
	w:advance(12)
	local b = d.env.WuberDriveButton
	ok(b and H.visible(b), "control: the big button is up")
	local sw, sh = d.env.UIParent:GetSize()
	b:ClearAllPoints()
	b:SetPoint("TOP", d.env.UIParent, "TOP", 0, -20)
	local t = d.W.UI.Toast(WORDS, "warn")
	clear(t, b, sw, sh, "the big button")
	w:advance(0.6)
	clear(t, b, sw, sh, "the big button, later")
	T.clean(w)
end)

test("toasts clear: on a screen that is all button a click on the toast asks nobody, and the button is back when the toast has gone", function()
	local S = X.scene()
	local sw, sh = S.env.UIParent:GetSize()
	local b = X.button(S, 0, 0)
	b:SetSize(sw, sh)
	S.UI.Slot("request", b, S.offer)
	X.settle(S)
	ok(H.visible(S.env.WuberRequestButton), "control: the invisible button is up")
	local ran = 0
	local t = S.UI.Toast(WORDS, "warn", function() ran = ran + 1 end)
	S.w:advance(0.5)
	ok(hits(H.rect(t), H.rect(b)), "control: there is no other place for it")
	eq(S.UI.Covered(b), true, "UI.Cover was told")
	local sent = X.click(S, t)
	X.asked(S, sent, 0, "a click on the toast")
	eq(ran, 1, "the toast's own click ran")
	S.w:advance(1)
	ok(not H.visible(t), "the toast has gone")
	eq(S.UI.Covered(b), false, "UI.Cover was told off")
	X.asked(S, (X.press(S, 100, 100)), 1, "the button")
	T.clean(S.w)
end)

test("toasts clear: it steps aside for Wuber's own cards", function()
	local w, r, W = rider(1365, 768)
	local card = box(r, W.UI.SELF_CARDS[1], 1365 / 2 - 150, 768 - 120, 300, 110)
	local t = W.UI.Toast(WORDS, "info")
	w:advance(1)
	clear(t, card, 1365, 768, "a card")
	T.clean(w)
end)

test("toasts clear: with the mouse on it a toast stands still when a Request button comes up under it, and the click is the toast's", function()
	for _, wait in ipairs({ 0, 0.03, 0.3, 1 }) do
		local S = X.scene()
		local ran = 0
		local t = S.UI.Toast(WORDS, "warn", function() ran = ran + 1 end)
		S.w:advance(1.03)
		local at = H.rect(t)
		local x, y = at.l + 160, at.b + 28
		S.r:moveMouse(x, y)
		S.w:advance(0.2)
		local b = X.button(S, at.l + 60, at.b + 8)
		S.UI.Slot("request", b, S.offer)
		if S.UI.SyncSecure then S.UI.SyncSecure() end
		S.w:advance(wait)
		local r = H.rect(t)
		ok(hits(r, H.rect(b)), "control: the button is under the toast")
		eq(r.l, at.l, "it stands still, " .. wait .. " s later")
		eq(r.b, at.b, "at its height, " .. wait .. " s later")
		eq(S.UI.Covered(b), true, "UI.Cover knows, " .. wait .. " s later")
		local sent = X.press(S, x, y)
		X.asked(S, sent, 0, "the click on the toast, " .. wait .. " s later")
		eq(ran, 1, "the toast's own click ran, " .. wait .. " s later")
		T.clean(S.w)
	end
end)

test("toasts clear: it moves off the button once the mouse has left it", function()
	local S = X.scene()
	local t = S.UI.Toast(WORDS, "favonline", function() end, true, { label = "Ride", fn = function() end })
	S.w:advance(1)
	local at = H.rect(t)
	S.r:moveMouse(at.l + 160, at.b + 28)
	local f = box(S.r, "StaticPopup1", at.l, at.b, 320, 100)
	S.w:advance(0.6)
	ok(hits(H.rect(t), H.rect(f)), "control: held")
	S.r:moveMouse(1, 1)
	S.w:advance(0.6)
	ok(not hits(H.rect(t), H.rect(f)), "free half a second after the mouse has left")
	T.clean(S.w)
end)

test("toasts clear: a double-click on a toast over a button asks nobody", function()
	for _, gap in ipairs({ 0.05, 0.15, 0.25, 0.4 }) do
		local S = X.scene()
		local b = X.button(S, 0, 0)
		b:SetSize(S.env.UIParent:GetSize())
		S.UI.Slot("request", b, S.offer)
		X.settle(S)
		local t = S.UI.Toast(WORDS, "warn", function() end)
		S.w:advance(0.5)
		local r = H.rect(t)
		X.C.mark(S)
		S.r:hold(r.l + 100, r.b + 28, 0.03)
		S.w:advance(gap)
		S.r:hold(r.l + 100, r.b + 28, 0.03)
		S.w:advance(0.1)
		eq(#X.C.sent(S).asks, 0, "asked with the second click after " .. gap)
		S.w:advance(1)
		eq(S.UI.Covered(b), false, "and then the button is free")
		T.clean(S.w)
	end
end)

test("toasts clear: \"CLICK THE PORTAL\" and an Undo toast both move clear of a popup, moving and standing still", function()
	for _, still in ipairs({ false, true }) do
		local w, r, W = rider(1365, 768)
		W.db.reduceMotion = still
		local pop = box(r, "StaticPopup1", 1365 / 2 - 160, 100, 320, 768 - 100 - 100)
		local a = W.UI.Toast("CLICK THE PORTAL", "portal")
		w:advance(1.5)
		local before = H.rect(a).l
		local b = W.UI.UndoToast("3 settings reset.", function() end)
		w:advance(0.6)
		local accept = box(r, "StaticPopup2", 1365 / 2 - 160, 768 - 100, 320, 90) -- where the first one stood alone
		w:advance(2)
		clear(a, accept, 1365, 768, "the portal toast and a second popup")
		clear(b, accept, 1365, 768, "the Undo toast and a second popup")
		clear(a, pop, 1365, 768, "the portal toast")
		clear(b, pop, 1365, 768, "the Undo toast")
		ok(math.abs(H.rect(a).l - before) > 1, "control: there was no room for two where the first one stood")
		local ra, rb = H.rect(a), H.rect(b)
		ok(math.abs((ra.l + ra.w / 2) - (rb.l + rb.w / 2)) < 1, "one above the other")
		ok(not hits(ra, rb), "not on each other")
		T.clean(w)
	end
end)
