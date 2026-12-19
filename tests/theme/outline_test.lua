local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	return w, c
end

test("T.Outline draws four lines round the frame, at the given thickness", function()
	local w, c = world()
	local Th = c.W.Theme
	local frame = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	frame:SetSize(100, 60)

	local o = Th.Outline(frame, "accent", 4)
	eq(#o.parts, 4, "four lines")
	eq(o.colour, "accent", "keeps its colour name")
	eq(o.parts[1]:GetHeight(), 4, "top line is as thick as asked")
	eq(o.parts[2]:GetHeight(), 4, "bottom line is as thick as asked")
	eq(o.parts[3]:GetWidth(), 4, "left line is as thick as asked")
	eq(o.parts[4]:GetWidth(), 4, "right line is as thick as asked")

	local d = Th.Outline(frame)
	eq(d.colour, "accent", "default colour is the accent")
	eq(d.parts[1]:GetHeight(), 2, "default thickness is 2")

	local t = Th.Outline(frame, { 1, 0.5, 0 }, 1)
	eq(#t.parts, 4, "an RGB table colour also builds the four lines")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("T.Outline: SetColor, SetAlpha and SetShown reach all four lines", function()
	local w, c = world()
	local Th = c.W.Theme
	local frame = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	frame:SetSize(100, 60)
	local o = Th.Outline(frame, "accent", 2)

	o:SetColor({ 0.2, 0.8, 0.4 })
	eq(o.colour[1], 0.2, "SetColor keeps the colour it was given")
	o:SetColor("accent")
	eq(o.colour, "accent", "SetColor back to a name")

	o:SetAlpha(0.5)
	for i, part in ipairs(o.parts) do eq(part:GetAlpha(), 0.5, "line " .. i .. " has the alpha") end

	o:SetShown(false)
	for i, part in ipairs(o.parts) do ok(not part:IsShown(), "line " .. i .. " is hidden") end
	o:SetShown(true)
	for i, part in ipairs(o.parts) do ok(part:IsShown(), "line " .. i .. " is shown") end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
