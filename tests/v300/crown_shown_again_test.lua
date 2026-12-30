-- 3.0.0: the turning crown is one picture out of a sheet, turned by the game's own animation where the game has it. The game stops that
-- animation when the picture is hidden: shown again it turns again, and one that stands still shows one picture, never the whole sheet.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function crown()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	W.db.fx, W.db.reduceMotion = nil, false
	W.FX.Refresh()
	local b = W.FX.Crown(c.env.UIParent, 32, "seed")
	w:advance(0.5)
	ok(b and b.nativeGroup and b.nativeGroup:IsPlaying(), "control: the game's animation turns it")
	return w, W, b
end

test("v300 crown: hidden and shown again it turns again", function()
	local w, _, b = crown()
	for _ = 1, 2 do
		b:Hide()
		b.nativeGroup:Stop() -- (as the game does with the animations of a hidden frame)
		w:advance(0.5)
		b:Show()
		w:advance(0.5)
		ok(b.nativeGroup:IsPlaying(), "it turns")
	end
	T.clean(w)
end)

test("v300 crown: stopped, it stands on one picture of the sheet", function()
	local w, W, b = crown()
	b:Stop()
	w:advance(0.5)
	eq(b.nativeGroup:IsPlaying(), false, "nothing runs")
	local got, want = { b.tex:GetTexCoord() }, { W.FX.FrameCoords("crown", 0) }
	eq(got[1], want[1], "left")
	ok(got[1] ~= 0 or got[7] ~= 1 and got[5] ~= 1, "not the whole sheet: " .. table.concat(got, " "))
	T.clean(w)
end)
