-- The tofu rule of the layout sweep (language simulation): a text that shows must be drawable by the font it is set in.
-- A shown FontString whose text is not valid UTF-8 (a byte-wise sub or upper of a multi-byte letter: what drew "\u{25AF}риглашения" on
-- a Russian client) or has a character its font does not cover (a Hangul syllable outside KS X 1001 on the Korean client, a
-- traditional-only Han character in ARKai_T ...) is a layout hit of kind "tofu" (key "tofu ..."), named by the shot, the text and
-- what was found. tests/layout/allow.lua can list it (known = ..., with locale = "ruRU"). The fonts are modelled by
-- tests/lib/locale_fonts.lua (Inter real; the others GUESSES, said there); a font it does not model is not judged.
local Tofu = {}

local function LF(root) return dofile(root .. "/tests/lib/locale_fonts.lua") end

-- fonts: { { text, path, size }, ... } as E.check lists them; returns hits { kind = "tofu", what, detail, key }
function Tofu.judge(fonts, root)
	local lf = LF(root)
	local hits, seen = {}, {}
	for _, f in ipairs(fonts or {}) do
		if type(f.text) == "string" and f.path then
			local why, how = lf.problem(f.path, f.text)
			if why then
				local text = lf.plain(f.text):gsub("%s+", " "):gsub("[%z\1-\31]", "?")
				if #text > 40 then text = text:sub(1, 37) .. "..." end
				local key = "tofu " .. how .. " " .. text .. " " .. tostring(f.path)
				if not seen[key] then
					seen[key] = true
					hits[#hits + 1] = { kind = "tofu", what = '"' .. text .. '"', detail = why, key = key }
				end
			end
		end
	end
	return hits
end

return Tofu
