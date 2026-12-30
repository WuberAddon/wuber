-- Every other player's name as a player of another realm has it, for the pictures and the tests of tests/v3_names: made-up names, one
-- script each. names(W, script) puts them where every screen asks for a name to show (W.ShowName, display only); nothing sent changes.
local Names = {}
Names.SCRIPTS = { "latin", "cyrillic", "hangul", "han", "simplified" }
Names.OF = {
	latin = { "Éloïse", "Jürgen", "Señora", "Ærik", "Łukasz", "Žofie", "Françoise", "Håkon" },
	cyrillic = { "Метелица", "Гринвальд", "Ёжиков", "Щербатый", "Любава", "Юрбан", "Фёклаша", "Цапля" },
	hangul = { "바람소리", "돌쇠", "뷁뷁", "꽃샘추위", "하얀늑대", "쾅쾅", "늦잠꾸러기", "별빛" },
	han = { "山風", "龍吟月", "鐵匠老張", "雲中鶴", "夢迴", "霧峰", "聽雨", "劍歌" },
	simplified = { "风铃", "龙啸", "铁匠", "云雾", "梦回", "听雨声", "剑歌", "叶红" },
}
Names.OF.mixed = {} -- one after another: Cyrillic, Hangul, Han, simplified Han, Latin
for i = 1, 8 do for _, s in ipairs({ "cyrillic", "hangul", "han", "simplified", "latin" }) do Names.OF.mixed[#Names.OF.mixed + 1] = Names.OF[s][i] end end
function Names.put(W, script)
	local list, given, n = Names.OF[script], {}, 0
	local show = W.ShowName
	W.ShowName = function(name, role, form)
		if type(name) ~= "string" or name == "" or name == "?" or W.Key(name) == W.myKey then return show(name, role, form) end
		local key = W.Key(name) or name
		for _, have in ipairs(list) do if name == have then return name end end
		if not given[key] then
			n = n + 1
			given[key] = list[(n - 1) % #list + 1]
		end
		return given[key]
	end
end
-- whether a text on the screen holds one of them (whole)
function Names.inside(text, script)
	for _, have in ipairs(Names.OF[script]) do if text:find(have, 1, true) then return have end end
end
return Names
