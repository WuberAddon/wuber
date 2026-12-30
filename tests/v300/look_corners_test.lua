-- Another look: what is on the screen that moment gets the new corners at once, also what never asked for a corner of its own.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 look corners: plain cards and pills on the screen take the new look's corner at once", function()
	local w = T.newWorld()
	local c = T.rider(w, "Pat Rider", {})
	w:advance(5)
	local Th, env = c.W.Theme, c.env
	ok(Th.HasArt(), "control: the new pictures are there")
	local function frame(h)
		local f = env.CreateFrame("Frame", nil, env.UIParent)
		f:SetSize(200, h)
		f:SetPoint("CENTER")
		return f
	end
	Th.SetLook("glass")
	local wash, card, pill, button = Th.Wash(frame(120), "card"), Th.Rounded(frame(120), "card"), Th.PillFill(frame(44), "card", 44), Th.PillFill(frame(44), "card", 44, nil, nil, "primary.radius")
	local function near(got, want, what) ok(math.abs(got - want) <= 1, ("%s: a corner of %s, not %s"):format(what, want, got)) end
	for _, look in ipairs({ "slab", "glass", "mix", "slab" }) do
		Th.SetLook(look)
		local r = Th.Look("plain.radius")
		near(wash.px, r, "a wash in " .. look)
		near(card.px, r, "a card in " .. look)
		near(pill.art.px, r, "a choice in " .. look)
		local round = Th.Look("pill.round") >= 44
		eq(button.capsule, round, "a button is round in " .. look)
		near(button.art.px, round and 22 or Th.Look("primary.radius"), "a button in " .. look)
	end
	T.clean(w)
end)
