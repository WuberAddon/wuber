-- The crown's glint, motes and the shared effects frame (from the garage's search): what is on screen is the same at
-- every step, with fewer game calls (no ClearAllPoints before the one CENTER anchor, no re-anchor, Show or Hide that
-- changes nothing).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local GLINTS = { { 0.18, 0.08 }, { -0.2, -0.18 }, { 0.05, 0.3 }, { 0.26, -0.2 }, { -0.08, 0.02 } }

local function near(a, b) return a and math.abs(a - b) < 1e-6 end

local function at(tex, what, book, x, y)
	eq(tex:GetNumPoints(), 1, what .. ": one anchor")
	local p, rel, rp, px, py = tex:GetPoint(1)
	ok(p == "CENTER" and rp == "CENTER" and rel == book and near(px, x) and near(py, y),
		("%s: anchored at %s,%s, expected %.4f,%.4f"):format(what, tostring(px), tostring(py), x, y))
end

local function expect(W, book, t, what)
	local size, ph, mode = book.size, book.phase, W.FX.Mode()
	local u, cyc = ((t + ph) % 2.6) / 2.6, math.floor((t + ph) / 2.6)
	local glint = mode ~= "off" and u < 0.16
	eq(book.glint:IsShown() == true, glint, what .. ": glint shown")
	if glint then
		local spot = GLINTS[(cyc + math.floor(ph)) % #GLINTS + 1]
		local k = math.sin(u / 0.16 * math.pi)
		at(book.glint, what .. " glint", book, spot[1] * size, spot[2] * size)
		ok(near(book.glint:GetWidth(), size * (0.25 + 0.35 * k)), what .. ": glint size")
		ok(near(book.glint:GetAlpha(), k), what .. ": glint alpha")
	end
	for i, m in ipairs(book.motes) do
		eq(m:IsShown() == true, mode == "full", what .. ": mote " .. i .. " shown")
		if mode == "full" then
			local a = t * 1.4 + ph + i * 2.094
			local depth = math.sin(a)
			at(m, what .. " mote " .. i, book, math.cos(a) * size * 0.56,
				-0.08 * size + depth * size * 0.12 + math.sin(t * 3 + i) * size * 0.05)
			ok(near(m:GetWidth(), size * (0.12 + 0.05 * depth)), what .. ": mote size")
			ok(near(m:GetAlpha(), 0.35 + 0.45 * (depth + 1) / 2), what .. ": mote alpha")
		end
	end
end

local function counter(objects, names)
	local n = { total = 0 }
	for _, o in ipairs(objects) do
		for _, name in ipairs(names) do
			local orig = o[name]
			o[name] = function(...)
				n.total = n.total + 1
				n[name] = (n[name] or 0) + 1
				return orig(...)
			end
		end
	end
	return n
end

local function setUp()
	local w = T.newWorld()
	local c = w:addClient(T.BOB, { spot = "Ratchet", class = "MAGE", addons = { "Wuber" } }) -- no crown of his own
	w:advance(2)
	local W, env = c.W, c.env
	W.db.fx = "full"
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(200, 200)
	host:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	local book = W.FX.Crown(host, 48, "probe")
	book:SetPoint("CENTER", host, "CENTER", 0, 0)
	return w, c, W, env, host, book
end

test("perf: the crown's glint and motes look the same at every step, with fewer calls", function()
	local w, c, W, env, host, book = setUp()
	local parts = { book.glint, book.motes[1], book.motes[2], book.motes[3] }
	local n = counter(parts, { "ClearAllPoints", "SetPoint", "Show", "Hide", "SetSize", "SetAlpha" })
	local t = 100
	local function run(steps, what)
		for _ = 1, steps do
			t = t + 0.05
			book.extra(book, t, 1)
			expect(W, book, t, what)
		end
	end
	run(104, "full") -- two glint periods
	local full = n.total
	W.db.fx = "light"
	run(52, "light")
	W.db.fx = "full"
	run(52, "full again")
	W.db.fx = "off"
	run(10, "off")
	W.db.fx = "full"
	book:SetCrownSize(30)
	run(104, "full, smaller")
	eq(n.ClearAllPoints or 0, 0, "no ClearAllPoints")
	ok(full <= 980, "game calls in 104 full steps: " .. full)
	T.clean(w)
end)

test("perf: the shared effects frame is shown and hidden only when that changes", function()
	local w, c, W, env, host, book = setUp()
	local driver
	for _, f in ipairs({ env.UIParent:GetChildren() }) do
		local fn = f:GetScript("OnUpdate")
		if fn and debug.getinfo(fn, "S").source:find("FX[/\\]Effects%.lua") then driver = f end
	end
	ok(driver, "the effects frame is there")
	ok(W.FX.Stats().driver, "a crown on screen: the frame runs")
	local n = counter({ driver }, { "Show", "Hide" })
	w:advance(2)
	ok(W.FX.Stats().driver, "still running")
	eq(n.total, 0, "no Show or Hide while nothing changes")
	host:Hide()
	w:advance(1)
	ok(not W.FX.Stats().driver, "nothing on screen: the frame stops")
	eq(n.Hide, 1, "hidden once")
	host:Show()
	w:advance(1)
	ok(W.FX.Stats().driver, "back on screen: the frame runs again")
	eq(n.Show, 1, "shown once")
	T.clean(w)
end)
