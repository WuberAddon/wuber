-- What a card of UI.Bird says, as a player reads it from top to bottom: "Skip the boat? Mia summons to Ratchet · 1g".
-- local said = assert(loadfile(T.dir .. "/v3_bird/said.lua"))()
return function(card)
	local words = {}
	for _, fs in ipairs({ card.text, card.against, card.sub }) do
		local text = fs:IsShown() and (fs.wuberText or fs:GetText()) or ""
		if text ~= "" then words[#words + 1] = text end
	end
	return table.concat(words, " ") .. " · " .. (card.fare.wuberText or card.fare:GetText())
end
