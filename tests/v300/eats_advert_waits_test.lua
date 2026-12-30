-- The Mage's advert button while it waits: grey, with its minutes, and usable again by itself when the wait is over.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)

test("v300 eats advert waits: grey while it waits, its minutes go down, and it is back by itself", function()
	local S = X.scene({ buyers = 1 })
	local w, m = S.w, S.m
	local function button()
		for _, o in ipairs(m.widgets) do
			local s = o.label and o.label.GetText and o.label:GetText()
			if s and s:find("^Advert") and o:IsVisible() then return o, s end
		end
	end
	local b, words = button()
	ok(b and not b.inactive, "control: it can be used")
	local plan = m.W.Eats.AdvertPlan()
	ok(plan, "control: a plan")
	m.W.Eats.AdvertClicked(plan)
	w:advance(1)
	local _, now = button()
	eq(now, "Advert 15m")
	eq(b.inactive, true, "grey")
	w:advance(125)
	eq(select(2, button()), "Advert 13m", "the minutes go on by themselves")
	w:advance(790)
	eq(select(2, button()), words, "over")
	ok(not b.inactive, "and it can be used")
	T.clean(w)
end)
