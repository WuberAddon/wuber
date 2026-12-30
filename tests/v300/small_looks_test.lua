-- Small things a player sees for a moment: Reduce motion, the game's own options page, a light that comes back, a Stowaway going in.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 small looks: Reduce motion: what would glide is there at once, also when it is switched on in the middle", function()
	local w = T.newWorld({ frameStep = 0.02 })
	local c = T.rider(w, "Pat Rider")
	w:advance(5)
	local Theme, UI = c.W.Theme, c.W.UI
	local f, at = c.env.CreateFrame("Frame", nil, c.env.UIParent), 0
	local function apply(_, v) at = v end
	Theme.Tween(f, 0, 1, apply)
	w:advance(0.03)
	ok(at < 1, "control: it glides: " .. at)
	c.W.db.reduceMotion = true
	c.W.Fire("SETTINGS")
	eq(at, 1, "switched on: it is there")
	Theme.Tween(f, 1, 0, apply)
	eq(at, 0, "and never glides again")
	T.clean(w)
end)

test("v300 small looks: Wuber's lines in the game's own options stay light in a light theme", function()
	local w = T.newWorld()
	local c = T.rider(w, "Pat Rider", { prepare = function(env, client) T.H.fakeOptionsList(env, client, "new") end })
	w:advance(5)
	local f = c.settingsCats[1].frame
	c.W.Theme.ApplyTheme("daylight")
	w:advance(1)
	ok(c.W.Theme.IsLight(), "control: a light theme")
	for _, line in ipairs({ f.line, f.status }) do
		local r, g, b = line:GetTextColor()
		ok(r > 0.6 and g > 0.6 and b > 0.6, ("%.2f %.2f %.2f"):format(r, g, b))
	end
	T.clean(w)
end)

test("v300 small looks: a drifting light that left at the top comes back from nothing", function()
	local w = T.newWorld()
	local c = T.rider(w, "Pat Rider")
	T.settle(w)
	c.W.db.fx = "high"
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetSize(300, 400)
	host:SetPoint("CENTER")
	local h = c.W.LivingParticles.Attach(host, { skin = "fel_fire" })
	w:advance(1)
	local seen, worst = 0, 0
	for _ = 1, 40 do
		local p
		for _, q in ipairs(h.pool or h.layer and h.layer.pool or {}) do if q.active and not q.burst then p = q break end end
		ok(p, "control: a light")
		p.life, p.y = p.maxLife * 0.5, 4000
		w:advance(0.02)
		if p.active and p.y < 1000 then
			seen = seen + 1
			worst = math.max(worst, (select(4, p.tex:GetVertexColor())))
		end
	end
	ok(seen > 0, "control: some came back")
	ok(worst < 0.1, "the brightest of them at its first moment: " .. worst)
	T.clean(w)
end)

test("v300 small looks: a Stowaway goes in: how it is played is gone, and the portal has its picture of full size", function()
	local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)
	local w, c, S = L.load()
	local s = L.stage(w, c, S, "s1")
	ok(s.hint:IsVisible(), "control: the words are there while it is played")
	local px
	s.portal:HookScript("OnShow", function(self) px = px or self:GetEffectiveScale() end)
	local x, y = L.centre(s.area)
	for _ = 1, 3000 do -- (the button is held while the pad is under the creature's place)
		local g = s.game
		if s.pay then break end
		if g.h + g.speed * 0.15 < g.creature * 388 - 44 then c:hold(x, y, 0.06) else w:advance(0.06) end
	end
	ok(s.pay, "control: it goes in")
	ok(not s.hint:IsVisible(), "the words are gone")
	ok(s.portal:IsVisible() and s.portal:GetScale() < 0.5, "control: the portal opens from small")
	ok(px and px > s.area:GetEffectiveScale() * 0.9, "it was first seen at " .. tostring(px))
	T.clean(w)
end)
