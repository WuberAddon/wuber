-- The made-up crew of the two gallery scenes (tests/gallery/screens/crew.lua, crew_wizard.lua). Not a test file.
-- set(g, d): d: crew = { { name, role, more fields } } (who is in it besides me), group (their classes, by name: in my group and in no crew),
-- offers = { [name] = state }, here (how many can click, me too), chosen (the summoners' names), no lock (another class), advanced
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
-- Scrolls a page to one of its parts (none: where it is), to the nearest place where the page's edge goes through no word
local function cut(region, top, bottom)
	for _, r in ipairs({ region:GetRegions() }) do
		if r:GetObjectType() == "FontString" and r:IsVisible() and (r:GetText() or "") ~= "" and r:GetTop() then
			local t, b = r:GetTop(), math.min(r:GetBottom(), r:GetTop() - r:GetStringHeight()) -- (a hint stands in the middle of its box)
			if (t > top and b < top) or (t > bottom and b < bottom) then return true end
		end
	end
	for _, c in ipairs({ region:GetChildren() }) do if c:IsVisible() and cut(c, top, bottom) then return true end end
	return false
end
-- (must: the whole part has to be there, though a word at the other edge is cut then)
local function reveal(g, column, part, must)
	local s = column.scroll
	if part then column:Reveal(part) end
	g.wait(1)
	local from = s.target
	for try, step in ipairs(must and { 3, 1 } or { 3, 1, 3 }) do -- (the whole part first; where that can't be, no cut word is what counts)
		for i = 0, 120 / step do
			for _, y in ipairs({ from + step * i, from - step * i }) do
				if y >= 0 and y <= s.max then
					s:ScrollTo(y, true)
					local whole = try == 3 or not part or (part:GetTop() <= s:GetTop() and part:GetBottom() >= s:GetBottom()) or part:GetHeight() > s:GetHeight()
					if whole and not cut(s.content, s:GetTop(), s:GetBottom()) then return end
				end
			end
		end
	end
	s:ScrollTo(from, true)
end
return { key = key, reveal = reveal, set = function(g, d)
	local W, DR = g.W, g.W.Drive
	W.SetAdvanced(d.advanced == true)
	if d.nolock then
		W.IsWarlock = function() return false end
		DR.IsWarlock, DR.Role = W.IsWarlock, function() return "driver" end
	end
	local crew = { { name = W.Me(), key = W.myKey, role = d.nolock and "helper" or "lock", app = true, me = true, here = true, shards = 5 } }
	for _, m in ipairs(d.crew or {}) do
		local e = { name = m[1], key = key(m[1]), role = m[2] or "helper", app = true, here = true, heard = true }
		for k, v in pairs(m[3] or {}) do e[k] = v end
		crew[#crew + 1] = e
	end
	DR.Crew = function() return crew end
	DR.CrewEntry = function(k) for _, m in ipairs(crew) do if m.key == k and not m.me then return m end end end
	DR.CrewOffline = function(k) for _, m in ipairs(crew) do if m.key == k then return m.offline == true end end return false end
	DR.CrewHere = function() return d.here or #crew end
	local roster = {}
	for _, p in ipairs(d.group or {}) do roster[#roster + 1] = { name = p[1], key = key(p[1]), class = p[2] or "MAGE" } end
	DR.Roster = function() return roster end
	DR.offers = {}
	for name, state in pairs(d.offers or {}) do DR.offers[key(name)] = { name = name, state = state, at = 0 } end
	if d.chosen then
		local list = {}
		for i, name in ipairs(d.chosen) do list[i] = name == "me" and W.myKey or key(name) end
		DR.Summoners = function() return list end
	end
end }
