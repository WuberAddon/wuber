local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle OtherCardUp ignores bird when except is bird", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	eq(W.UI.OtherCardUp(), nil, "control: no card up initially")
	local bird = W.Mod("UI.Bird")
	ok(type(bird) == "table", "UI.Bird module is loaded")
	local origCard = bird.Card
	bird.Card = function()
		return { IsShown = function() return true end }
	end
	eq(W.UI.OtherCardUp(), "bird", "reports bird card when no except is given")
	eq(W.UI.OtherCardUp("bird"), nil, "never returns bird when except is bird")
	bird.Card = origCard
	T.clean(w)
end)
