-- Design round 3, group H1: heights that follow the text. A paragraph, the Messages preview bubble and the
-- Wizard's crew row are at least as tall as their lines need (n x drawn size + (n - 1) x spacing, plus padding).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local TEXTS = {
	"Hi.",
	"Hello Dan, I am a Wuber driver and I can summon you to the Undercity portal right now, whenever you are ready for it.",
	string.rep("Hello Dan, I can summon you to the portal when you are ready, just say so and I will start. ", 3),
}

-- with the letters' real widths, so the words wrap as in the game
local function realWidths(fn)
	local TL = dofile("tools/preview/textlayout.lua")
	local was = T.H.textMetrics
	T.H.textMetrics = TL
	local good, err = pcall(fn)
	T.H.textMetrics = was
	if not good then error(err, 0) end
end

test("d3 h1: the Messages preview bubble and its paragraph are as tall as their lines need, for 1, 2 and 3+ lines", function() realWidths(function()
	local w = T.newWorld()
	local d = T.driver(w, T.TESTCHAR)
	T.settle(w)
	local W, D = d.W, d.W.Driver
	W.db.coach, W.db.sizeAsked, W.Char().wizard = true, true, true
	T.openDrive(d)
	D.ShowScreen("messages") w:advance(1)
	local s = W.UI.drive.screens.messages
	local Th = W.Theme
	for i, text in ipairs(TEXTS) do
		s.edit("advert") w:advance(1)
		local e = s.editor
		e.field:SetText(text)
		s.preview()
		local size = e.prev.wuberBase
		local n = e.prev:GetNumLines() -- (the lines the game draws)
		eq(T.H.truncation(e.prev), nil, "text " .. i .. ": nothing is cut")
		ok(n >= math.min(i, 3), "text " .. i .. " wraps: " .. n)
		local need = n * Th.DrawnSize(size) + (n - 1) * Th.Spacing(size)
		ok(e.prev:GetHeight() >= need, "text " .. i .. ": the paragraph holds its " .. n .. " lines")
		ok(e.bubble:GetHeight() >= 2 * Th.Look("pad.card") + need, "text " .. i .. ": the bubble holds them plus its padding")
	end
end) end)
