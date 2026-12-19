local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pi282 Drive.Commands: /wuber drive ad none does not try to post an advert", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)

	local advertTried = false
	local origAdvertPlan = d.W.AdvertPlan
	d.W.AdvertPlan = function(...)
		advertTried = true
		return origAdvertPlan(...)
	end
	if d.W.Driver and type(d.W.Driver.AdvertPlan) == "function" then
		local origDriverPlan = d.W.Driver.AdvertPlan
		d.W.Driver.AdvertPlan = function(...)
			advertTried = true
			return origDriverPlan(...)
		end
	end

	d:slash("/wuber drive ad none")
	ok(d:said("Timed adverts are off."), "chat confirms timed adverts are off")
	eq(advertTried, false, "turning timed adverts off should not try to post an advert")

	T.clean(w)
end)
