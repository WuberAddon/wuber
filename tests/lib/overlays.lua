-- What a click at a point really hits, where Wuber's invisible buttons are about (dofile it with the test table T).
-- Whispers and summons need secure buttons. They hang on UIParent, are laid over the drawn button they serve (b.pill) and cannot be moved, hidden or lifted in a
-- fight. So two things can go wrong at any time, and nobody sees either on the screen:
--   * stray: an invisible button takes a click on a place where its own drawn button is not what the player sees (it was left behind);
--   * dead: the drawn button is there, but the click falls on something else than its invisible button.
-- Both are asked of the fake game's hit test at a grid of points, never of the addon's own notes.
local H = require("harness")
local S = H.state

local O = {}
O.NAMES = { "WuberRequestButton", "WuberCancelButton", "WuberGoButton", "WuberAdvertButton", "WuberHeardButton", "WuberShareButton",
	"WuberScrollKickButton", "WuberScrollHopButton", "WuberEatsAdvertButton", "WuberEatsTargetButton" }

function O.name(f)
	local out, p = {}, f
	while p and not S[p].isUIParent do
		out[#out + 1] = S[p].name or S[p].otype
		if S[p].name then break end
		p = S[p].parent
	end
	return #out > 0 and table.concat(out, " of ") or "nothing"
end

function O.isUnder(f, top)
	while f do
		if f == top then return true end
		f = S[f].parent
	end
	return false
end

-- the points of a frame's rect that are asked: 7 across, 3 down, and one unit inside each corner and the middle of each edge (a button a few units
-- out of its place is dead along one edge and sticks out over the other)
O.ALL = 29
function O.points(f)
	local r, out = H.rect(f), {}
	if not r or r.w <= 2 or r.h <= 2 then return out end
	for _, x in ipairs({ r.l + 1, r.l + r.w / 2, r.l + r.w - 1 }) do
		for _, y in ipairs({ r.b + 1, r.b + r.h / 2, r.b + r.h - 1 }) do
			if not (x == r.l + r.w / 2 and y == r.b + r.h / 2) then out[#out + 1] = { x, y } end
		end
	end
	for i = 1, 7 do
		for j = 1, 3 do out[#out + 1] = { r.l + r.w * (i - 0.5) / 7, r.b + r.h * (j - 0.5) / 3 } end
	end
	return out
end

-- the faults on the screen now, as sentences (an empty list: none)
function O.faults(c)
	local out = {}
	for _, nm in ipairs(O.NAMES) do
		local b = c.env[nm]
		if b and H.visible(b) then
			for _, p in ipairs(O.points(b)) do
				local hits = c:framesAt(p[1], p[2])
				if hits[1] == b then
					local under = hits[2]
					if not (b.pill and under and O.isUnder(under, b.pill)) then
						out[#out + 1] = nm .. " takes the click on " .. O.name(under)
						break
					end
				end
			end
		end
	end
	-- a secure button these tests have never heard of is a fault too: add it to O.NAMES, so it is attacked like the others
	for _, f in ipairs(S[c.env.UIParent].children) do
		local s = S[f]
		if s.secure and s.otype == "Button" and f ~= c.env.WuberDriveButton and H.visible(f) then
			local known = false
			for _, nm in ipairs(O.NAMES) do known = known or c.env[nm] == f end
			if not known then out[#out + 1] = "a secure button not in O.NAMES (tests/lib/overlays.lua): " .. O.name(f) end
		end
	end
	-- the big button is drawn, unless a fight left it behind: then it is clear (alpha 0) and must not be hit. Seen or clear, over the window it belongs on its slot
	-- only: anywhere else there (another page, a sheet over the slot) it takes a click that was meant for what lies under it.
	local big, UI = c.env.WuberDriveButton, c.W.UI
	if big and H.visible(big) then
		local console = c.W.Driver and c.W.Driver.ui and c.W.Driver.ui.console
		local slot, win = console and console.slot, UI and UI.state and UI.state.win
		for _, p in ipairs(O.points(big)) do
			local hits = c:framesAt(p[1], p[2])
			if hits[1] == big then
				local under = hits[2]
				if big:GetAlpha() == 0 then
					out[#out + 1] = "the big button, left behind and clear, takes the click on " .. O.name(under)
					break
				elseif win and under and O.isUnder(under, win) and not (slot and H.visible(slot) and O.isUnder(under, slot)) then
					out[#out + 1] = "the big button lies over the window and takes the click on " .. O.name(under)
					break
				end
			end
		end
	end
	return out
end

-- the points of drawn button `pill` that can be seen (inside every list it is in), and how many of them reach `b`
function O.reach(c, pill, b)
	local seen, got = 0, 0
	for _, p in ipairs(O.points(pill)) do
		local cut, f = false, pill
		while S[f].parent and not cut do
			local up = S[f].parent
			local r = H.cutsOff(up, f) and H.rect(up)
			if r and (p[1] < r.l or p[1] > r.l + r.w or p[2] < r.b or p[2] > r.b + r.h) then cut = true end
			f = up
		end
		if not cut then
			seen = seen + 1
			if c:frameAt(p[1], p[2]) == b then got = got + 1 end
		end
	end
	return seen, got
end

-- true when b is drawn strictly over f and everything f stands on: a higher strata, or a higher level in the same one. An equal level is not enough: at the last
-- level (10000) the game decided such a tie against the big button (2.9.5: "it lay behind the window"), whatever the fake game's own tie rule says.
function O.above(b, f)
	local br, bl = H.STRATA_RANK(b:GetFrameStrata()), b:GetFrameLevel()
	while f and not S[f].isUIParent do
		local r = H.STRATA_RANK(f:GetFrameStrata())
		if r > br or (r == br and f:GetFrameLevel() >= bl) then return false, O.name(f) .. " " .. f:GetFrameStrata() .. "/" .. f:GetFrameLevel() end
		f = S[f].parent
	end
	return true
end

return O
