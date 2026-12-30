-- What a screen can wear in the gallery: the colour themes and living themes (W.Theme.THEMES) and, once Wuber has them, the looks.
--   local Wear = dofile("tests/gallery/wear.lua")
--   Wear.themes(W) -> ids, in the order players see them      Wear.looks(W) -> ids ({} while Wuber has no look table)
--   Wear.put(W, { theme = id, look = id }) -> true when something changed; an unknown id is an error that names the known ones
-- The look table is Wuber's own, like the theme table: W.Theme.LOOKS (id -> its values), LOOK_ORDER and SetLook(id). Nothing
-- about how a look draws is written here: the gallery only puts each one on.
local Wear = {}

local function order(all, first)
	local out, seen = {}, {}
	for _, id in ipairs(type(first) == "table" and first or {}) do if all[id] and not seen[id] then seen[id] = true out[#out + 1] = id end end
	local rest = {}
	for id in pairs(all) do if type(id) == "string" and not seen[id] then rest[#rest + 1] = id end end
	table.sort(rest)
	for _, id in ipairs(rest) do out[#out + 1] = id end
	return out
end

function Wear.themes(W)
	local T = W.Theme
	-- (a living theme is built when something first asks for it: a client that never showed one does not know their names)
	if type(T.Skins) == "table" and type(T.Skins.Flush) == "function" then T.Skins.Flush() end
	return order(type(T.THEMES) == "table" and T.THEMES or {}, T.THEME_ORDER)
end

function Wear.looks(W)
	local T = W.Theme
	return order(type(T.LOOKS) == "table" and T.LOOKS or {}, T.LOOK_ORDER)
end

local function known(id, list, what)
	for _, x in ipairs(list) do if x == id then return end end
	error(("no %s called %s (%s)"):format(what, tostring(id), #list > 0 and table.concat(list, ", ") or "Wuber has none yet"), 0)
end

function Wear.put(W, wear)
	local T, did = W.Theme, false
	if wear and wear.look then
		known(wear.look, Wear.looks(W), "look")
		if type(T.SetLook) ~= "function" then error("Wuber has looks but no W.Theme.SetLook", 0) end
		T.SetLook(wear.look)
		did = true
	end
	if wear and wear.theme then
		known(wear.theme, Wear.themes(W), "theme")
		T.SetTheme(wear.theme)
		did = true
	end
	return did
end

return Wear
