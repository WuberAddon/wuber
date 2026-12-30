local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

test("r47 f4: opening Crew over the console leaves the invisible Advertise overlay clickable", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.goOnline(a)
	w:advance(20)
	local W = a.W
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	local adv = a.env.WuberAdvertButton
	ok(adv, "the advert overlay exists")
	ok(adv:IsShown(), "control: on the console the Advertise overlay lies over its pill")
	W.UI.ShowDrive("crew")
	w:advance(0.1)
	eq(W.Driver.CurrentScreen(), "crew", "the Crew screen is open")
	ok(not adv:IsShown(), "the Crew screen is open but the invisible Advertise overlay still lies over it (shown, level " .. tostring(adv:GetFrameLevel()) .. ") for up to a second: a tap there posts an advert instead of hitting Crew")
	w:advance(1.2)
	ok(not adv:IsShown(), "control: a second later the overlay has gone")
	T.clean(w)
end)
test("r47 f4: closing a bottom sheet leaves the Advertise pill without its secure overlay for a moment", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.goOnline(a)
	w:advance(20)
	local W = a.W
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	local adv = a.env.WuberAdvertButton
	ok(adv and adv:IsShown(), "control: on the console the Advertise overlay lies over its pill")
	w:advance(16 * 60) -- (the advert after Go online keeps the next one back for 15 minutes)
	W.Driver.RefreshNow()
	w:advance(1)
	ok(W.Driver.ShowSheet("sheet"), "the price sheet opens")
	w:advance(1.5)
	ok(W.Driver.SheetOpen(), "the sheet is open")
	ok(not adv:IsShown(), "control: while the sheet is open the overlay is off the pill")
	local x, y = W.Driver.ui.console.advertise and W.Driver.ui.console.advertise:GetCenter()
	if not x then x, y = adv:GetCenter() end
	a:clickOn(P.button(a, "Save") or error("the price sheet has no Save button: " .. P.words(a)))
	w:advance(0.05)
	ok(not W.Driver.SheetOpen(), "the sheet closed")
	-- (3.0.0) the sheet slides out for a moment. Until it is gone it lies over the pill and takes the click itself; then the overlay is there
	local function overPill()
		local f = a:frameAt(x, y)
		while f do
			if f == adv then return "overlay" end
			for _, s in pairs(W.Driver.ui.sheets) do if f == s.frame or f == s.frame.dim then return "sheet" end end
			f = f:GetParent()
		end
		return "pill"
	end
	local last = 0
	for i = 1, 9 do
		local on = overPill()
		ok(on ~= "pill", ("%.2f s after Save a tap meets the bare Advertise pill, which posts nothing"):format(0.05 * i))
		if on == "sheet" then last = i end
		w:advance(0.05)
	end
	ok(last <= 6, "the sheet is gone after 0.3 s, not " .. 0.05 * last)
	ok(adv:IsShown(), "the sheet is closed and the Advertise pill is back, but its secure overlay is not: a tap on Advertise right now finds no advert macro (it comes back at the next 1 s tick)")
	-- and the player's own clicks there: just after Save the pill has only come back, so the first one is told to wait (nothing is
	-- silent); half a second later one click posts the advert
	local posts = #(w.chatPosts or {})
	a:clickAt(x, y)
	w:advance(0.1)
	if #(w.chatPosts or {}) == posts then ok(P.words(a):find(W.L["One moment - click again"], 1, true), "a click that comes too early says so") end
	w:advance(0.5)
	if #(w.chatPosts or {}) == posts then a:clickAt(x, y) end
	w:advance(0.5)
	eq(#(w.chatPosts or {}), posts + 1, "a click on Advertise after the sheet posts one advert in chat")
	T.clean(w)
end)