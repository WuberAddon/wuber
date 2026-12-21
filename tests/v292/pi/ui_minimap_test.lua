local T = ...
local test, ok = T.test, T.ok

test("pitrickle bestPlacesLine picks the cheapest open driver per place", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", addons = { "Wuber" } })
	w:advance(2)

	local b = a.env.WuberMinimapButton
	local origDrivers = a.W.UI.Drivers
	local origTipShow = a.W.Theme.TipShow
	local captured

	a.W.UI.Drivers = function()
		return {
			{ name = "Testchar", dest = "Orgrimmar", state = "open", price = 50000 },
			{ name = "Otherlock", dest = "Orgrimmar", state = "open", price = 20000 },
		}
	end
	a.W.Theme.TipShow = function(_, _, lines)
		captured = lines
	end

	b:GetScript("OnEnter")(b)

	a.W.UI.Drivers = origDrivers
	a.W.Theme.TipShow = origTipShow

	local cheap = a.W.Money(20000)
	local found = false
	for _, line in ipairs(captured or {}) do
		local text = type(line) == "table" and line[1] or line
		if type(text) == "string" and text:find(cheap, 1, true) then
			found = true
			break
		end
	end
	ok(found, "tooltip should show the cheapest open driver price (" .. tostring(cheap) .. ")")
	T.clean(w)
end)
