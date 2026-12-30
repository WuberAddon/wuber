-- The code of the made-up feature (Feature.lua beside it)
local _, W = ...
local Mod = W.Module("Features.Sample.Main", {})
Mod.starts, Mod.stops, Mod.heard = 0, 0, 0

function Mod.Start() Mod.starts = Mod.starts + 1 end
function Mod.Stop()
	Mod.stops = Mod.stops + 1
	if Mod.card then Mod.card:Hide() end
end

function Mod.Heard() Mod.heard = Mod.heard + 1 end

function Mod.Card(parent, width, pad, top)
	local c = Mod.card or CreateFrame("Frame", nil, parent)
	Mod.card = c
	c:SetSize(width, 40)
	c:SetPoint("TOPLEFT", parent, "TOPLEFT", pad, -top)
	c:Show()
	return 48, c
end

function Mod.Words(n) return W.Lf("%d samples", n) end
