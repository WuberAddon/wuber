-- Group A proofs (job 415): the sheets (Report a bug, raincheck) and T.Sheet's dim. Temporary ids H24-06.. (the lead renumbers).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- r50 (job 2609): these bugs are fixed in 2.4.1; their proofs now run as normal tests
local FIXED = { ["H24-01"] = true, ["H24-02"] = true, ["H24-03"] = true, ["H24-04"] = true, ["H24-05"] = true, ["H24-08"] = true, ["H24-15"] = true, ["H24-06"] = true }
local function proof(id, name, fn)
	if os.getenv("WUBER_H24_PROOF") or FIXED[id] then
		test(id .. ": " .. name, fn)
	else
		test(id .. " (expected fail until fixed): " .. name, function()
			local okp = pcall(fn)
			assert(not okp, id .. " now passes: the bug looks fixed; make this a normal test")
		end)
	end
end

local function open()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1024, screenH = 768 })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W.UI.state, r.W.UI
end

local function ride(r, w, st)
	r.W.ride = { id = "h24a", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = st,
		at = r.env.GetTime(), service = "Bea's Rides" }
	r.W.Fire("RIDE")
	r.W.UI.RefreshNow()
	w:advance(2)
end

-- the alpha of the window art (Wuber/Media/winbg.tga, 32-bit, uncompressed or RLE) at texel (x, y) counted from the top left
local winbgPx, winbgW, winbgH, winbgTop
local function loadWinbg()
	if winbgPx then return winbgPx, winbgW, winbgH, winbgTop end
	local fh = assert(io.open("Wuber/Media/winbg.tga", "rb"))
	local d = fh:read("*a")
	fh:close()
	local idl, kind = d:byte(1), d:byte(3)
	local w = d:byte(13) + d:byte(14) * 256
	local h = d:byte(15) + d:byte(16) * 256
	local top = math.floor(d:byte(18) / 32) % 2 == 1
	local off, want = 18 + idl, w * h * 4
	local px
	if kind == 2 then
		assert(#d >= off + want, "winbg.tga truncated")
		px = d:sub(off + 1, off + want)
	elseif kind == 10 then
		local out, len, pos, n = {}, 0, off + 1, #d
		while len < want and pos <= n do
			local b = d:byte(pos)
			pos = pos + 1
			local run = b >= 128
			local cnt = (run and (b - 128) or b) + 1
			if run then
				local p = d:sub(pos, pos + 3)
				assert(#p == 4, "winbg.tga RLE run truncated")
				pos = pos + 4
				for _ = 1, cnt do out[#out + 1] = p end
			else
				local bytes = cnt * 4
				local chunk = d:sub(pos, pos + bytes - 1)
				assert(#chunk == bytes, "winbg.tga RLE raw chunk truncated")
				pos = pos + bytes
				out[#out + 1] = chunk
			end
			len = len + cnt * 4
		end
		assert(len == want, "winbg.tga RLE decoded length mismatch")
		px = table.concat(out)
	else
		error("winbg.tga unsupported TGA type: " .. tostring(kind))
	end
	winbgPx, winbgW, winbgH, winbgTop = px, w, h, top
	return winbgPx, winbgW, winbgH, winbgTop
end

local function texelAlpha(x, y)
	local px, w, h, top = loadWinbg()
	local row = top and y or (h - 1 - y)
	return px:byte((row * w + x) * 4 + 4)
end

local function near(a, b) return math.abs(a - b) <= 0.6 end

-- the corners of the window art that are clear (the window is rounded) while the dim's corner lies on them
local function bleed(ui, sh)
	local wr, dr = H.rect(ui.win), H.rect(sh.dim)
	local out = {}
	local pts = {
		{ "top left", dr.l, dr.b + dr.h, wr.l, wr.b + wr.h, 0, 0 },
		{ "top right", dr.l + dr.w, dr.b + dr.h, wr.l + wr.w, wr.b + wr.h, 503, 0 },
		{ "bottom left", dr.l, dr.b, wr.l, wr.b, 0, 839 },
		{ "bottom right", dr.l + dr.w, dr.b, wr.l + wr.w, wr.b, 503, 839 },
	}
	-- the dim's fill is what shows: round at the window art's own corner (T.CORNER.window) it lies inside the art
	local fill = sh.dim and sh.dim.fill
	if fill and fill.parts and (fill.px or 0) >= 7 then return out end
	for _, p in ipairs(pts) do
		if near(p[2], p[4]) and near(p[3], p[5]) and texelAlpha(p[6], p[7]) == 0 then out[#out + 1] = p[1] end
	end
	return out
end

proof("H24-06", "the dim of a sheet stays inside the window's rounded corners (Report a bug, top corners)", function()
	local w, r, ui, UI = open()
	ok(UI.Bug.Open(), "the report opens")
	w:advance(1)
	local b = bleed(ui, UI.Bug.frame)
	eq(#b, 0, "the dim's square corner lies on clear window art, so a dark corner shows outside the phone: " .. table.concat(b, ", "))
	T.clean(w)
end)

proof("H24-06", "the dim of a sheet stays inside the window's rounded corners (raincheck on the live ride page, all four corners)", function()
	local w, r, ui, UI = open()
	ride(r, w, "summoning")
	ok(UI.TabsHidden(), "the tab bar is away")
	r.W.Raincheck.Mine = function()
		return { { id = "h24a", state = "offered", driver = "Anita Lift", cover = 5000, expires = os.time() + 6 * 86400 } }
	end
	local f = UI.RaincheckOffer()
	w:advance(1)
	ok(f and f.dim, "the offer is the sheet inside the window")
	local b = bleed(ui, f)
	eq(#b, 0, "the dim's square corners lie on clear window art, so dark corners show outside the phone: " .. table.concat(b, ", "))
	T.clean(w)
end)

test("H24-06: texelAlpha decodes winbg.tga (clear corners, opaque interior)", function()
	eq(texelAlpha(0, 0), 0, "top-left corner is clear")
	eq(texelAlpha(503, 0), 0, "top-right corner is clear")
	eq(texelAlpha(0, 839), 0, "bottom-left corner is clear")
	eq(texelAlpha(503, 839), 0, "bottom-right corner is clear")
	ok((texelAlpha(250, 400) or 0) > 200, "interior texel is opaque")
end)
