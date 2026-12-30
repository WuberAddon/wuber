local T = ...
local test = T.test

test("v292 pi listbar: recent place chip reappears after being hidden on a longer list", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)

	c.W.DriverList = c.W.DriverList or {}
	c.W.DriverList.RecentPlaces = function()
		return { { place = "Orgrimmar", count = 2 } }
	end

	local content = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	content:SetSize(400, 900)
	content:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 40, -40)
	content:Show()
	local s = {}
	-- (3.0.0: the foot is the page's block "foot"; shown = how many drivers stand over it)
	local function foot(shown)
		c.W.UI.Drivers = function()
			local out = {}
			for i = 1, shown do out[i] = { name = "Mia " .. i, key = "mia " .. i, dest = "Ratchet", price = 10000, state = "open", team = 3 } end
			return out
		end
		c.W.UI.BlockArg("home", {})
		s.listFoot = c.W.UI.BlockPart("home", "foot", content)
		s.listFoot:Fit(328)
	end

	foot(2)
	T.ok(s.listFoot.places[1]:IsShown(), "recent place chip shown on short list")

	foot(4)
	T.ok(not s.listFoot.places[1]:IsShown(), "recent place chip hidden on long list")

	foot(2)
	T.ok(s.listFoot.places[1]:IsShown(), "recent place chip shown again when list shrinks")

	T.clean(w)
end)
