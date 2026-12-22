-- Cases taken out of tests/mutation/b17_ui_drive_guards_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local SRC = dofile(T.dir .. "/lib/srctext.lua") -- (anchors) the version from Wuber/Core/Base.lua, never a literal

local function setupClient(opts)
	local w = T.newWorld()
	opts = opts or {}
	local c = w:addClient(opts.name or "Ana Smith", {
		spot = opts.spot or "Orgrimmar",
		class = opts.class or "WARLOCK",
		faction = opts.faction or "Horde",
		saved = opts.saved,
	})
	w:advance(2)
	return w, c, c.W, c.W.Drive, c.W.UI
end

---------------------------------------------------------------------------
-- UI.WhatsNew
---------------------------------------------------------------------------

-- guards Wuber/UI/WhatsNew.lua:79 (cmp ~=->==: already seen version does not re-queue on login)
test("mutation b17 whatsnew seen version is not queued again on login", function()
	local w, c, W = setupClient({ saved = { Wuber = { coach = true, newsSeen = SRC.release() } } })
	local Mod = W.Mod("UI.WhatsNew")
	eq(Mod.Pending(), nil, "already seen version is not pending")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:83 (if cond negated: fresh install records newsSeen silently without showing card)
test("mutation b17 whatsnew fresh install records version silently without pending card", function()
	local w, c, W = setupClient({ saved = { Wuber = {} } })
	local Mod = W.Mod("UI.WhatsNew")
	eq(Mod.Pending(), nil, "fresh install has no pending card")
	ok(W.db.newsSeen ~= nil, "fresh install records newsSeen")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:104 (cmp ==->~=: Block returns flight while on taxi)
test("mutation b17 whatsnew Block returns flight while on taxi", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.WhatsNew")
	w:advance(10)
	local orig = W.OnTaxi
	W.OnTaxi = function() return false end
	ok(Mod.Block() ~= "flight", "not blocked by flight when off taxi")
	W.OnTaxi = function() return true end
	eq(Mod.Block(), "flight", "blocked by flight when on taxi")
	W.OnTaxi = orig
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:105 (cmp ==->~=: Block returns toast while toast is showing)
test("mutation b17 whatsnew Block returns toast while toast is showing", function()
	local w, c, W, _, UI = setupClient()
	local Mod = W.Mod("UI.WhatsNew")
	w:advance(10)
	local orig = UI.ToastShowing
	UI.ToastShowing = function() return false end
	ok(Mod.Block() ~= "toast", "not blocked by toast when none showing")
	UI.ToastShowing = function() return true end
	eq(Mod.Block(), "toast", "blocked by toast when toast is showing")
	UI.ToastShowing = orig
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:129 (if cond negated: Why reports no room when Show failed for lack of room)
test("mutation b17 whatsnew Why reports no room when screen cannot fit card", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.WhatsNew")
	w:advance(10)
	local uiParent = c.env.UIParent
	local origW, origH = uiParent.GetWidth, uiParent.GetHeight
	uiParent.GetWidth = function() return 100 end
	uiParent.GetHeight = function() return 100 end
	eq(Mod.Show("2.4.7"), false, "Show returns false when screen too small")
	local why = Mod.Why()
	uiParent.GetWidth, uiParent.GetHeight = origW, origH
	ok(type(why) == "string" and why:find("no room", 1, true) ~= nil, "Why reports no room")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:339 (if cond negated: Expand returns false when card is hidden)
test("mutation b17 whatsnew Expand returns false when card is hidden and true when shown", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.WhatsNew")
	Mod.Hide()
	eq(Mod.Expand(), false, "Expand returns false when hidden")
	ok(Mod.Show("2.4.7", false), "Show succeeds in collapsed mode")
	eq(Mod.Expand(), true, "Expand returns true when shown")
	T.clean(w)
end)
