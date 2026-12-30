-- 3.0.0: an offer to join a crew that was turned down, or is over, takes nobody out of the crew they are in now.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ONE, TWO, ME = P.DRIVER, P.SECOND, P.THIRD

test("v300 crew offer: a yes to an offer already turned down changes nothing; a yes to one that waits joins", function()
	local w = T.newWorld()
	local cs = {}
	for i, n in ipairs({ ONE, TWO, ME }) do cs[i] = w:addClient(n, { spot = P.SPOT, class = "WARLOCK", shards = 20 }) cs[i].W.Char().wizard = true end
	w:group({ ONE, TWO, ME })
	T.settle(w)
	local DR = cs[3].W.Drive
	ok(cs[1].W.Drive.OfferCrew(ME), "the first asks")
	w:advance(3)
	ok(DR.pendingOffers[P.key(ONE)], "control: their offer waits")
	DR.AnswerOffer(ONE, false)
	w:advance(3)
	ok(cs[2].W.Drive.OfferCrew(ME), "the second asks")
	w:advance(3)
	DR.AnswerOffer(TWO, true)
	w:advance(5)
	eq(DR.CaptainKey(), P.key(TWO), "control: in the second one's crew")
	eq(DR.AnswerOffer(ONE, true), false, "yes to the first after all")
	w:advance(5)
	eq(DR.CaptainKey(), P.key(TWO), "still in the second one's crew")
	ok(cs[2].W.Drive.CrewEntry(P.key(ME)), "who has them on the list")
	T.clean(w)
end)

-- The card of an offer that is over must not say that the player is in that crew now.
test("v300 crew offer: Yes on the card of an offer that is over says nothing about a crew; Yes to one that waits says it", function()
	local w = T.newWorld()
	local cs = {}
	for i, n in ipairs({ ONE, TWO, ME }) do cs[i] = w:addClient(n, { spot = P.SPOT, class = "WARLOCK", shards = 20 }) cs[i].W.Char().wizard = true end
	w:group({ ONE, TWO, ME })
	T.settle(w)
	local W = cs[3].W
	local DR, Acts = W.Drive, W.Mod("UI.Driver.Mini").Acts
	local said, was = {}, W.UI.Toast
	W.UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return was(text, ...) end
	local function joined() for _, text in ipairs(said) do if text:find("crew", 1, true) and text:find("You're in", 1, true) then return text end end end
	ok(cs[2].W.Drive.OfferCrew(ME), "the second asks")
	w:advance(3)
	eq(Acts.answer({ from = TWO, raid = false, yes = true }), true)
	ok(joined(), "control: the card says so: " .. table.concat(said, " | "))
	w:advance(5)
	eq(DR.CaptainKey(), P.key(TWO), "control: in their crew")
	for i = #said, 1, -1 do said[i] = nil end
	local done, why = Acts.answer({ from = ONE, raid = false, yes = true })
	eq(done, false) eq(why, "changed")
	eq(joined(), nil, "in nobody else's crew")
	eq(DR.CaptainKey(), P.key(TWO))
	T.clean(w)
end)
