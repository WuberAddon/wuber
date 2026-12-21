-- 20261219-052050-H-Wuber-Net-ForYou-lua
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle ForYou merges handin and Heading.Best using SamePlace", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	ok(W.SamePlace("Orgrimmar", "orgrimmar"), "precondition: SamePlace ignores case")

	local origHandins = W.PolestarHandins
	local origHeading = W.Heading
	W.PolestarHandins = function()
		return { { id = 1001, place = "Orgrimmar", map = 1411, x = 0.5, y = 0.5 } }
	end
	W.Heading = {
		Best = function()
			return { place = "orgrimmar", source = "quest" }
		end,
	}

	W.ForYouInvalidate()
	local out = W.ForYou()

	W.PolestarHandins = origHandins
	W.Heading = origHeading

	eq(#out, 1, "handin and next for the same place merge into one suggestion")
	eq(out[1].kind, "handin", "merged suggestion stays kind=handin")
	eq(out[1].next, true, "merged handin is marked next=true")

	T.clean(w)
end)
