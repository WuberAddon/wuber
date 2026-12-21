local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi Theme.Widgets: pill resets hover and pressed state on hide", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme
	local b = Th.Pill(c.env.UIParent, "Book ride", "primary", 140, 40)

	b:GetScript("OnEnter")(b)
	b:GetScript("OnMouseDown")(b)
	ok(b.hover, "pill is hovered before hide")
	ok(b.pressed, "pill is pressed before hide")
	ok(b.wuberPressed, "pill has wuberPressed before hide")

	b:Hide()
	eq(b.hover, nil, "hover cleared on hide")
	eq(b.pressed, nil, "pressed cleared on hide")
	eq(b.wuberPressed, nil, "wuberPressed cleared on hide")

	T.clean(w)
end)
