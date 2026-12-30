-- (2.8.2) The words of the Drive tab's first page fit in every language: German's longer words once made its link 405 px wide on the 360 px
-- page. (3.0.0) That page is the setup: its headline, its line and its one big button, for a Warlock and for any other class, with nobody
-- there, one friend, and two.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "welcome skip fit"
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq

-- the shipped fonts' real metrics, as the layout check measures (the plain harness counts bytes: Cyrillic twice as wide)
local TL = dofile("tools/preview/textlayout.lua")

local function setup(loc, class, friends)
	local w = T.newWorld()
	local c = w:addClient("Anita", { spot = "Orgrimmar", class = class, locale = loc, languageOn = loc ~= "enUS", simple = false })
	local group = { "Anita" }
	for i = 1, friends do
		group[#group + 1] = "Mia Mage" .. string.char(96 + i)
		w:addBot(group[#group], { spot = "Orgrimmar", class = "MAGE" })
	end
	T.settle(w)
	if friends > 0 then w:group(group) end
	c.W.SetAdvanced(true) -- (Advanced: the way back and the title show too)
	local ch = c.W.Char()
	ch.wizard, ch.welcomed = false, false
	c.W.UI.Toggle(true)
	w:advance(2.5)
	c.W.UI.SelectTab("Drive")
	w:advance(3)
	return w, c, c.W.Mod("UI.Driver.Wizard").view
end

for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("welcome skip fit: " .. loc .. " the setup's words and its button stay inside the page and are not cut", function()
		local old = H.textMetrics
		H.textMetrics = TL
		local good, err = pcall(function()
			for _, class in ipairs({ "WARLOCK", "MAGE" }) do
				for friends = 0, 2 do
					local w, _, v = setup(loc, class, friends)
					local at = class .. " with " .. friends .. ": "
					ok(v and v.main:IsVisible(), at .. "the setup and its button show")
					local page = v.frame
					for name, f in pairs({ button = v.main, headline = v.head, line = v.text:IsShown() and v.text or v.head }) do
						ok(f:GetLeft() >= page:GetLeft() + 1 and f:GetRight() <= page:GetRight() - 1, at .. "the " .. name .. " stays inside the page")
					end
					ok(not v.main.label:IsTruncated(), at .. "'" .. tostring(v.main.label:GetText()) .. "' fits the button, not cut")
					ok(not v.head:IsTruncated() and not v.text:IsTruncated(), at .. "the words are whole")
					eq(v.column.scroll.max, 0, at .. "nothing to scroll")
					T.clean(w)
				end
			end
		end)
		H.textMetrics = old
		if not good then error(err, 0) end
	end)
end
