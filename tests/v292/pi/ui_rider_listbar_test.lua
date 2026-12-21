local T = ...
local test = T.test

test("pitrickle listbar: recent place chip reappears after being hidden on a longer list", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)

	local LB = c.W.Mod("UI.Rider.ListBar")
	c.W.DriverList = c.W.DriverList or {}
	c.W.DriverList.RecentPlaces = function()
		return { { place = "Orgrimmar", count = 2 } }
	end

	local content = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	content:SetSize(400, 900)
	content:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 40, -40)
	content:Show()
	local s = { content = content }
	s.listBar, s.listFoot = LB.Build(s, content)

	LB.LayoutFoot(s, 0, 2, 100)
	T.ok(s.listFoot.places[1]:IsShown(), "recent place chip shown on short list")

	LB.LayoutFoot(s, 0, 4, 100)
	T.ok(not s.listFoot.places[1]:IsShown(), "recent place chip hidden on long list")

	LB.LayoutFoot(s, 0, 2, 100)
	T.ok(s.listFoot.places[1]:IsShown(), "recent place chip shown again when list shrinks")

	T.clean(w)
end)
