-- Version 3: what stands on the small console, a toast, the crew offer and the cards over the screen stands where it belongs. Loaded by tests/run.lua.
local T = ...
local test, ok, H = T.test, T.ok, T.H
local function near(a, b, by, what) ok(math.abs(a - b) <= by, ("%s: %.1f and %.1f"):format(what, a, b)) end
local function middle(r) return r.l + r.w / 2, r.b + r.h / 2 end

for _, locale in ipairs({ "enUS", "deDE", "zhCN" }) do
	test("mini places: Drag to move stands under the grip, the GLOW UP chip has as much room left as right, " .. locale, function()
		local w = T.newWorld()
		local d = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK", shards = 10, locale = locale, languageOn = locale ~= "enUS" or nil })
		w:advance(10)
		local W = d.W
		W.db.dragTipSeen, W.db.glowMine = nil, true
		W.SetAdvanced(true)
		W.Drive.SetOpen(true)
		W.Drive.Selling = function() return true end
		W.Drive.GlowInfo = function() return { tier = 2, bars = 5, left = 2460 } end
		w:advance(5)
		local m = d.env.WuberDriveMini
		m.dirty = true
		W.Driver.UpdateMini()
		ok(H.visible(m.gripTip) and H.visible(m.grip) and H.visible(m.reply) and H.visible(m.glow), "control: all of them are there")
		local tip, grip, box = H.rect(m.gripTip), H.rect(m.grip), H.rect(m)
		local under = grip.b - (tip.b + tip.h)
		ok(under >= 0 and under <= 8, "right under the grip: " .. under)
		near(tip.l, grip.l, 6, "and begins where the grip does")
		ok(tip.b >= box.b + 2, "inside the console: " .. tip.b - box.b)
		for _, name in ipairs({ "pause", "close", "main", "skip", "gift", "reply" }) do
			local r = H.rect(m[name])
			ok(r.b >= tip.b + tip.h or r.l >= tip.l + tip.w, name .. " is clear of it")
		end
		local chip, badge, text = H.rect(m.glow), H.rect(m.glow.badge), H.rect(m.glow.text)
		local words = W.Theme.TextWidth(m.glow.text, m.glow.text:GetText())
		near(badge.l - chip.l, chip.l + chip.w - (text.l + words), 3, "the chip's room left and right")
		-- once it was dragged the line goes, and its room with it
		W.db.dragTipSeen = true
		m.dirty = true
		W.Driver.UpdateMini()
		ok(not H.visible(m.gripTip), "seen: gone")
		near(H.rect(m).h, box.h - 16, 0.5, "the console is a line shorter")
		T.clean(w)
	end)
end

test("mini places: a toast's medal stands in the middle of it, also with its buttons under the words", function()
	local w = T.newWorld()
	local d = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARRIOR" })
	w:advance(10)
	local UI, L = d.W.UI, d.W.L
	local two = { { label = L["Stay"], fn = function() end }, { label = L["Leave"], fn = function() end } }
	for _, x in ipairs({ { "You left your group" }, { "Stay a minute for the next portal?", two }, { "Put the fare in the trade window and click Trade", two } }) do
		local t = UI.Toast(L[x[1]], x[2] and "stay" or "info", nil, true, x[2])
		w:advance(1)
		local _, at = middle(H.rect(t.medal))
		local _, card = middle(H.rect(t))
		near(at, card, 1, x[1])
		w:advance(20)
	end
	T.clean(w)
end)

test("mini places: the crew offer beside the card of the week lies on no part of the minimap button", function()
	local w = T.newWorld()
	local d = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARRIOR" })
	w:advance(15)
	local W, icon = d.W, d.env.WuberMinimapButton
	-- (something of Wuber's in the middle of the screen, so that the offer has to stand at the side the minimap is on)
	local week = d.env.CreateFrame("Frame", nil, d.env.UIParent)
	week:SetSize(380, 700)
	week:SetPoint("TOPRIGHT", d.env.UIParent, "TOP", 60, 0)
	d.env.WuberWeeklyCard = week
	-- (and the icon where the offer would go)
	icon:ClearAllPoints()
	icon:SetPoint("CENTER", d.env.UIParent, "TOP", 60 + 330, -130)
	ok(W.UI.CrewOffer("Mia Runner", "Mia's Magic Taxi"), "the offer shows")
	w:advance(1)
	local a, b, c = H.rect(d.env.WuberCrewOffer), H.rect(icon), H.rect(week)
	local function meet(p, q) return p.l < q.l + q.w and q.l < p.l + p.w and p.b < q.b + q.h and q.b < p.b + p.h end
	ok(icon:IsVisible(), "control: the icon is there")
	ok(not meet(a, b), "clear of the icon")
	ok(not meet(a, c), "and of the other card")
	T.clean(w)
end)

test("mini places: the light along the BALLER and the VIG card runs from corner to corner, never past the card", function()
	local w = T.newWorld()
	local d = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARRIOR" })
	w:advance(10)
	local W, M = d.W, d.W.Mod("FX.Moments")
	W.db.fx, W.db.reduceMotion = "full", false
	for name, play in pairs({ BallerCard = function() W.FX.OnBaller() end, VigCard = function() W.FX.OnVig(true) end }) do
		play()
		local card, seen = M[name](), 0
		for _ = 1, 60 do
			w:advance(0.05)
			if card.streak:IsVisible() then
				local s, p = H.rect(card.streak), H.rect(card.plate)
				seen = seen + 1
				ok(s.l >= p.l + 20 and s.l + s.w <= p.l + p.w - 20, ("%s: %.0f..%.0f on %.0f..%.0f"):format(name, s.l, s.l + s.w, p.l, p.l + p.w))
			end
		end
		ok(seen > 3, "control: " .. name .. " shows its light: " .. seen)
		w:advance(10)
	end
	T.clean(w)
end)
