-- The route at the top of a page: beside a second name of two lines the crossing stands under the first name, not in a line of its own.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local inRealWords = dofile(T.dir .. "/v3_riderparts/realwords.lua")

local function rect(f) local b = H.rect(f) return { l = b.l, r = b.l + b.w, b = b.b, t = b.b + b.h, h = b.h } end

test("v300 route header pair: the crossing goes under a first name of one line when the second takes two", function() inRealWords(T, function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local h = r.W.Mod("UI.Rider.Booking").RouteHeader(r.env.UIParent, 324)
	h:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	local seen = 0
	for wide = 150, 324, 2 do
		h:SetMaxWidth(wide)
		h:Set("Undercity", "Thunder Bluff", "zeppelin")
		w:advance(0.1)
		local all, from, to, via = rect(h), rect(h.from), rect(h.to), rect(h.via)
		if h.viaBelow and to.h > from.h * 1.5 and to.l > from.r then
			seen = seen + 1
			ok(all.h <= math.max(to.h, from.h + via.h + 2) + 10.5, wide .. ": no line of its own: " .. all.h)
			ok(via.t <= from.b + 0.6 and via.r <= to.l + 0.6, wide .. ": under the first name, beside the second")
		end
		for _, x in ipairs({ from, to, via }) do ok(x.l >= all.l - 0.5 and x.r <= all.r + 0.5 and x.t <= all.t + 0.5 and x.b >= all.b - 0.5, wide .. ": inside") end
	end
	ok(seen > 0, "control: such widths are there")
	T.clean(w)
end) end)
