-- The type rule of the layout sweep (design round 3): every text that shows in a Wuber frame is drawn at one of the
-- seven sizes of T.SCALE and in one of the files of T.FONTS. A text drawn at any other size (a raw fs:SetFont(path, 13)),
-- or in another font file (the game's own Arial, Friz Quadrata), is a layout hit of kind "type" (key "type"), named by
-- the shot, the text and what was found. tests/layout/allow.lua can allow it (reason = ...) or list it (known = ...).
-- E.check (tests/layout/engine.lua) lists the font of every text that shows (its 4th result); tests/layout/run.lua
-- judges the list here, as it does the word rule (tests/layout/words.lua).
local Type = {}

-- The sizes and files the theme allows, from a client's Wuber: { sizes = { [px] = true }, files = { [path] = true } },
-- or nil when that client has no theme (a made-up screen with no addon: the caller passes its own).
function Type.allowed(c)
	local W = type(c) == "table" and c.W
	local T = type(W) == "table" and W.Theme
	if type(T) ~= "table" or type(T.FONTS) ~= "table" then return nil end
	local out = { sizes = {}, files = {} }
	-- (a tree from before the scale, T.SCALE missing, is judged by the same seven)
	for _, px in ipairs(type(T.SCALE) == "table" and T.SCALE or { 11, 12, 14, 17, 22, 28, 40 }) do out.sizes[px] = true end
	for _, path in pairs(T.FONTS) do out.files[tostring(path):gsub("/", "\\"):lower()] = true end
	-- (localisation) a Russian, Korean or Chinese client draws Wuber in its own font (Core/Locale.lua W.Locale.font),
	-- the theme's one file then: Inter has no Cyrillic, Hangul or Han
	local lf = type(W.Locale) == "table" and W.Locale.font
	if type(lf) == "string" then
		out.files[lf:gsub("/", "\\"):lower()] = true
		-- (language simulation) a client font is drawn 12% larger than Inter's size (Theme/Tokens.lua setFile: the seven sizes x 1.12, rounded)
		for _, px in ipairs(type(T.SCALE) == "table" and T.SCALE or { 11, 12, 14, 17, 22, 28, 40 }) do out.sizes[math.floor(px * 1.12 + 0.5)] = true end
	end
	-- (3.0.0) a text whose letters that font lacks (another player's name) is drawn in the game's font that has them, at that font's sizes
	if type(T.FaceSize) == "function" then
		out.face = function(text, path, size)
			if W.Locale.ScriptFont(text, T.poppins == false and T.FONT or nil) ~= path then return false end
			for _, px in ipairs(T.SCALE) do if T.FaceSize(path, px) == size then return true end end
			return false
		end
	end
	return out
end

-- fonts: { { text, path, size }, ... } (one per text that shows; path and size nil when no font was set);
-- returns the hits: { kind = "type", what, detail, key }
function Type.judge(fonts, allowed)
	local hits, seen = {}, {}
	if not allowed then return hits end
	for _, f in ipairs(fonts or {}) do
		local text = tostring(f.text or ""):gsub("%s+", " ")
		if #text > 40 then text = text:sub(1, 37) .. "..." end
		local why
		if f.size == nil or f.path == nil then
			why = "no font set"
		elseif allowed.face and allowed.face(tostring(f.text or ""), f.path, f.size) then
			why = nil
		elseif not allowed.sizes[f.size] then
			why = ("drawn at size %s, not one of the seven"):format(tostring(f.size))
		elseif not allowed.files[tostring(f.path):gsub("/", "\\"):lower()] then
			why = ("drawn in %s, not a theme font"):format(tostring(f.path))
		end
		if why then
			local key = "type " .. text .. " " .. tostring(f.size) .. " " .. tostring(f.path)
			if not seen[key] then
				seen[key] = true
				hits[#hits + 1] = { kind = "type", what = '"' .. text .. '"', detail = why, key = key }
			end
		end
	end
	return hits
end

return Type
