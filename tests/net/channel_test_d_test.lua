local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("ChannelTestD returns false when not driving", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	local called = false
	c.W.SendChannelOn = function()
		called = true
		return true
	end
	eq(c.W.ChannelTestD("WuberTest"), false, "returns false when not driving")
	eq(called, false, "does not call SendChannelOn when not driving")
	T.clean(w)
end)

test("ChannelTestD forwards channel and D when driving and checks SendChannelOn result", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	c.W.SetDriving(true)

	c.W.SendChannelOn = nil
	eq(c.W.ChannelTestD("WuberTest"), false, "returns false when SendChannelOn is not a function")

	local gotName, gotTag, gotArgs
	c.W.SendChannelOn = function(name, tag, ...)
		gotName, gotTag, gotArgs = name, tag, { ... }
		return false
	end
	eq(c.W.ChannelTestD("WuberTest"), false, "returns false when SendChannelOn returns false")

	c.W.SendChannelOn = function(name, tag, ...)
		gotName, gotTag, gotArgs = name, tag, { ... }
		return true
	end
	eq(c.W.ChannelTestD("WuberTest"), true, "returns true when SendChannelOn returns true")
	eq(gotName, "WuberTest", "passes channel name")
	eq(gotTag, "D", "passes D tag")
	ok(#gotArgs > 0, "passes beacon args")

	T.clean(w)
end)
