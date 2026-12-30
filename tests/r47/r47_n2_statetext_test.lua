local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
-- (round 47, AUD-168 follow-up) the state text and the sub line stay inside their card when they take two lines
local Row = dofile(T.dir .. "/v3_drivers/row.lua")
local function mkcard(r, extra)
	local row, it, host = Row(r, extra)
	return row, it.view, host, it
end
-- (words wrap as the game draws them: the shipped fonts' own widths)
local TL = dofile(T.dir .. "/../tools/preview/textlayout.lua")
local function wrapping(fn)
	return function()
		H.textMetrics = TL
		local ran, err = pcall(fn)
		H.textMetrics = nil
		if not ran then error(err, 0) end
	end
end

local function inside(c, fs, scale)
	local C, R = H.rect(c), H.rect(fs)
	-- the fake game measures one line: a font string that wraps to n lines is n lines tall
	local h = math.min((fs.wuberLines or 1) * (fs:GetStringHeight() or 0) * scale, math.max(R.h, (fs.wuberLines or 1) * (fs:GetStringHeight() or 0) * scale))
	-- the drawn lines are centred in the font string's box (SetJustifyV MIDDLE)
	local mid = R.b + R.h / 2
	return mid - h / 2 - C.b, C.b + C.h - (mid + h / 2)
end
for _, scale in ipairs({ 1, 1.5, 2.2 }) do
	test("r47 n2: AUD-168 a two-line state text and sub line stay inside the card at scale " .. scale, wrapping(function()
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 2662, screenH = 2089 })
		w:advance(15)
		local c, _, parent, it = mkcard(r, { state = "busy", queue = 99, seats = 0, dest = "Feathermoon Stronghold", summoner = "Bartholomewx" })
		parent:SetScale(scale)
		parent:ClearAllPoints()
		parent:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
		w:advance(0.5)
		-- (design 2) the state words are plain words under the name; the row is as tall as its lines
		-- (3.0.0) what finds no room before the fare stands on a line of its own under it (`more`), as wide as the row up to Ride
		-- (and the row says it shorter before it takes one line more: how many wait is then in its tooltip)
		ok(c.subText:find("Busy · Group full", 1, true), "control: busy and full, under the name: " .. c.subText)
		ok(it.tip():find("Busy · 99 waiting · Group full", 1, true), "the tooltip says how many wait: " .. it.tip())
		ok(c.more and H.visible(c.more), "control: the words take a second line")
		ok(c.title:GetTop() <= c:GetTop() + 0.01, "the name pokes above the row")
		for name, fs in pairs({ ["first line"] = c.sub, ["second line"] = c.more }) do
			ok(fs:GetBottom() >= c:GetBottom() - 0.01, string.format("the %s hangs %.1f below the row", name, c:GetBottom() - fs:GetBottom()))
			local lo = inside(c, fs, scale)
			ok(lo >= -0.01, string.format("the %s hangs %.1f px below the card", name, -lo))
		end
		ok(c.sub:GetBottom() >= c.more:GetTop() - 0.01, string.format("the two lines lie %.1f over each other", c.more:GetTop() - c.sub:GetBottom()))
		T.clean(w)
	end))
end
