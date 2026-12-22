-- Cases taken out of tests/probes2/b20_button_probes_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...

local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

local function assertTopmost(c, region, label, allowOverlay)
	ok(isVisible(region), label .. ": region is visible")
	local r = H.rect(region)
	ok(r and r.w > 0 and r.h > 0, label .. ": region has positive rect")
	local cx, cy = r.l + r.w / 2, r.b + r.h / 2
	local taker = c:frameAt(cx, cy)
	ok(taker ~= nil, label .. ": frameAt found a topmost frame")
	if allowOverlay and taker == allowOverlay then
		return taker
	end
	ok(taker == region or Lib.isUnder(taker, region),
		label .. ": topmost frame at centre is " .. Lib.describe(taker) .. ", expected " .. Lib.describe(region))
	return taker
end

---------------------------------------------------------------------------
-- 5. UI/Settings/Find.lua: search result buttons for post-2.4.5 settings & settings_search_pay
---------------------------------------------------------------------------

test("probes2 b20 Settings Find: search results for post-2.4.5 settings open target sections on click", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.SetAdvanced(true)
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.OpenSettings()
	w:advance(0.5)

	local Panel = W.Mod("UI.Settings.Panel")
	local st = W.UI.settings
	local f = st.find

	local cases = {
		{ query = "smaller payment", label = "Count a smaller payment as paid", sec = "driving" },
		{ query = "What riders see about you", label = "What riders see about you", sec = "driving" },
		{ query = "Lowest price I accept", label = "Lowest price I accept", sec = "driving" },
		{ query = "Guild rides on the house", label = "Guild rides on the house", sec = "driving" }, -- (2.8.2)
		{ query = "Regulars: rides needed", label = "Regulars: rides needed", sec = "driving" },
		{ query = "What would this line do", label = "What would this line do?", sec = "driving" },
		{ query = "Show sellers heard", label = "Show sellers heard in chat", sec = "riding" },
		{ query = "Show the Clickers board", label = "Show the Clickers board", sec = "riding" },
		{ query = "Show drivers' notes", label = "Show drivers' notes", sec = "riding" },
	}

	for _, tc in ipairs(cases) do
		Panel.search(tc.query)
		w:advance(0.3)
		local hitBtn
		for _, item in ipairs(f.items or {}) do
			if isVisible(item) and item.m and item.m.label == tc.label then
				hitBtn = item
				break
			end
		end
		ok(hitBtn ~= nil, "search '" .. tc.query .. "' showed result button '" .. tc.label .. "'")
		assertTopmost(c, hitBtn, "Settings search result " .. tc.label)
		c:clickOn(hitBtn)
		w:advance(0.4)
		eq(st.view, "section", "clicking '" .. tc.label .. "' opened section view")
		eq(st.sec, tc.sec, "clicking '" .. tc.label .. "' opened section " .. tc.sec)
		Panel.back()
		w:advance(0.3)
	end
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
