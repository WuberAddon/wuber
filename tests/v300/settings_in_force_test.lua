-- Two rows in Settings that did not say, or not take, what is in force.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

for _, case in ipairs({
	{ saved = 5000, shown = "min", name = "one saved under today's lowest fare reads as the lowest fare" },
	{ saved = 15000, shown = 15000, name = "a higher one reads as it was typed" },
	{ saved = nil, shown = nil, name = "none stays empty" },
}) do
	test("v300 settings: the lowest price I accept: " .. case.name, function()
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA, { spot = "Undercity" })
		T.settle(w)
		local W, DR = d.W, d.W.Drive
		DR.SetPrice(20000)
		DR.opts().skipLowOffers = false
		W.Char().lowestPrice = case.saved -- (as a character whose saved floor was counted already has it)
		local want = case.shown == "min" and W.MIN_PRICE or case.shown
		eq(DR.LowestPrice(), want, "control: the price in force")
		eq(W.Mod("UI.Settings.Pages").Value("drive.lowestPrice"), want and W.Money(want) or "", "the row says the same")
		eq(W.Char().lowestPrice, case.saved, "reading it saves nothing")
		T.clean(w)
	end)
end

test("v300 settings: Glass takes every number, also the look's own, while the window is not glass yet", function()
	local w = T.newWorld()
	local c = T.rider(w, T.BEA, { class = "MAGE" })
	T.settle(w)
	local Th, Page = c.W.Theme, c.W.Mod("UI.Settings.ThemePicker")
	Th.GlassWindow(false)
	local own = Th.LOOKS[Th.LookId()].glass
	for _, v in ipairs({ own - 1, own, own + 1, own }) do
		Page.Acts.look({ id = "glass", value = v })
		eq(Th.GlassSetting(), v, "asked for " .. v)
	end
	T.clean(w)
end)
