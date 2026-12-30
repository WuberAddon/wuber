-- What comes by itself moves the page under the mouse: a scroll warning that comes above another one, or over the riders. The click that was
-- already on its way answers nobody else's warning and invites nobody else; one made after reading counts.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P, R = X.P, X.R
local function scene(...)
	local s = X.console({ open = true })
	local names = {}
	for i, x in ipairs({ ... }) do names[i] = x[2] end
	s:guests(unpack(names))
	for _, x in ipairs({ ... }) do s:warn(x[1], x[2]) end
	s:redraw(1.2)
	return s
end
local function read(s, name) -- the warning about them was answered
	local k = R.key(name)
	local a, c = s.DR.scrollAbuse[k], s.DR.customers[k]
	return a ~= nil and a.dismissed == true or c ~= nil and c.arrivedWarnDismissed == true
end

for _, c in ipairs({ { "Block", "early" }, { "Block", "hopped" }, { "Dismiss", "early" }, { "Dismiss", "hopped" } }) do
	local label, kind = c[1], c[2]
	test("v3 console moved: " .. label .. " (" .. kind .. ") on Dora; Cora's warning comes above it 0.1 s before the click: Cora is not answered", function()
		local s = scene({ kind, "Dora Moss" })
		s:guests("Cora Frost", "Dora Moss")
		s:redraw(1)
		local x, y = s:middle(s:need(s:buttons(label)[1], label))
		s:warn(kind, "Cora Frost")
		s.D.RefreshNow()
		s.w:advance(0.1)
		eq(#s:buttons("Dismiss"), 2, "control: two warnings")
		s.d:clickAt(x, y)
		s.w:advance(0.2)
		eq(s:blockedName("Cora Frost"), false, "Cora, whom nobody has read about, is blocked")
		eq(read(s, "Cora Frost"), false, "Cora's warning is put away unread")
		s.w:advance(1)
		s.d:clickOn(s:buttons(label)[1])
		s.w:advance(0.2)
		ok(read(s, "Cora Frost") or s:blockedName("Cora Frost"), "a click made after reading counts")
	end)
end

test("v3 console moved: a scroll warning comes and pushes the riders down under the mouse: a click on Eve does not invite Dan", function()
	local s = X.console({ open = true })
	s.DR.opts().autoInvite = false
	for _, name in ipairs({ "Dan Miller", "Eve Long", "Fay Moss", "Gus Hill" }) do
		s.w:addBot(name, { spot = "Ratchet", class = "MAGE" })
		s.w:botWhisper(name, s.d, "how much is a summon?")
		s.w:advance(1)
	end
	s:redraw(2)
	local rows = {}
	for _, f in ipairs(s.d.widgets) do
		if f.wuberShown and f.wuberShown.does and H.visible(f) and type(f.Fit) == "function" and f.more then rows[#rows + 1] = f end
	end
	table.sort(rows, function(a, b) return H.rect(a).b > H.rect(b).b end)
	local function states()
		local t = {}
		for _, c in pairs(s.DR.customers) do t[#t + 1] = c.name .. " " .. c.state end
		table.sort(t)
		return table.concat(t, ", ")
	end
	local before = states()
	eq(rows[2].wuberShown.name, "Eve Long", "control")
	local e = H.rect(rows[2])
	local x, y = e.l + 60, e.b + 14
	s:warn("hopped", "Cora Frost")
	s.D.RefreshNow()
	s.w:advance(0.1)
	s.d:clickAt(x, y)
	s.w:advance(0.3)
	eq(states(), before, "nobody is invited")
end)

-- A busy evening: riders ask and leave, guests come and go and warnings stand up, something each second. The pause after such a move must be
-- over 0.6 s after the last one, and it never lies over the big button.
for _, wide in ipairs({ false, true }) do
	test("v3 console moved: a busy evening, " .. (wide and "wide" or "narrow") .. ": no button rests longer than its 0.6 s after a move, the big button never", function()
		local s = X.console({ open = true })
		s.DR.opts().autoInvite = false
		if wide then X.width(s.d, true) s:redraw(1) end
		local v = s.D.ui.console
		-- where each part and row stands now, and whom it is about
		local function look()
			local t = {}
			local function add(f, key) if f:IsShown() then t[#t + 1] = tostring(f) .. " " .. math.floor((f:GetTop() or 0) + 0.5) .. " " .. tostring(key or "") end end
			for _, f in ipairs({ v.scroll.content:GetChildren() }) do
				add(f, f.key or type(f.c) == "table" and f.c.key)
				if f:IsShown() and type(f.rows) == "table" then for _, row in ipairs(f.rows) do add(row, row.key) end end
			end
			table.sort(t)
			return table.concat(t, "\n")
		end
		local NAMES = { "Abe Moss", "Bob Hill", "Cora Frost", "Dora Vale", "Eve Long", "Fay Reed", "Gus Lake", "Hal Birch" }
		for _, n in ipairs(NAMES) do s.w:addBot(n, { spot = "Ratchet", class = "MAGE" }) end
		local was, movedAt, rests, worst = look(), -10, 0, 0
		local function tick(seconds)
			for _ = 1, math.floor(seconds / 0.1 + 0.5) do
				s.w:advance(0.1)
				local is, t = look(), s.env.GetTime()
				if is ~= was then was, movedAt = is, t end
				local still = v.still
				if still and still:IsShown() then
					rests, worst = rests + 1, math.max(worst, t - movedAt)
					local a, b = H.rect(still), H.rect(s:big())
					ok(a.b >= b.b + b.h - 0.5 or a.b + a.h <= b.b + 0.5 or a.l >= b.l + b.w or a.l + a.w <= b.l, "the pause lies over the big button")
				end
				s:docked("a busy evening")
			end
		end
		for i = 1, 24 do
			local n = NAMES[(i - 1) % #NAMES + 1]
			if i % 3 == 1 then s.w:botWhisper(n, s.d, "how much is a summon?")
			elseif i % 3 == 2 then
				s:warn(i % 2 == 0 and "hopped" or "early", n)
			else
				local k = R.key(NAMES[(i - 3) % #NAMES + 1])
				if s.DR.scrollAbuse[k] then s.DR.scrollAbuse[k] = nil end
				if s.DR.customers[k] then s.DR.Remove(s.DR.customers[k], "left") end
			end
			s.D.RefreshNow()
			tick(1)
		end
		ok(rests > 5, "control: the page did move under the mouse (" .. rests .. ")")
		ok(worst <= 0.75, ("a button rested for %.1f s after the last move"):format(worst))
		tick(1)
		ok(not v.still:IsShown(), "at rest: nothing is held up")
		local b = s:need(s:buttons("Dismiss")[1], "a warning's Dismiss")
		ok(s.d:scrollIntoView(b), "it can be reached")
		local n = #s:buttons("Dismiss")
		s.w:advance(0.7)
		s.d:clickOn(b)
		s.w:advance(0.2)
		ok(#s:buttons("Dismiss") < n, "and it takes its click")
		s:done()
	end)
end
