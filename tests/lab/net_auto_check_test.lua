-- Wuber Lab Bar, Network test, the two "Auto check" buttons (lab/WuberLabBar/NetAuto.lua): two characters run the
-- whole two-account channel check; A only presses Next, B presses once more for the other join, and both save it.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq

local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(BAR_DIR .. "/NetAuto.lua") then
	test("lab auto check: not found (skipped)", function() end)
	return
end

local function load(c)
	for _, f in ipairs({ "NetTest.lua", "NetAuto.lua" }) do
		local chunk = assert(loadfile(BAR_DIR .. "/" .. f))
		setfenv(chunk, c.env)
		chunk("WuberLabBar", {})
	end
	c.env.WuberLabNetTest.Toggle()
	return c.env.WuberLabNetTest
end

test("lab auto check: A and B run the whole check and save every step", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK" })
	local b = w:addClient("Second Rider", { spot = "Undercity", class = "PRIEST" })
	T.settle(w)
	local PA, PB = load(a), load(b)
	PA.actions["Make channel"]()
	w:advance(6)
	PB.actions["Auto check (B)"]()
	w:advance(3)
	PA.actions["Auto check (A)"]()
	local clicks, bPresses = 0, 0
	for _ = 1, 600 do
		w:advance(1)
		local runs = a.env.WuberLabNetLog.runs
		if runs[#runs].done then break end
		if PA.buttons["Next"]:GetText():find("^Next: ") then
			clicks = clicks + 1
			PA.actions["Next"]()
		end
		if PB.buttons["Auto check (B)"]:GetText():find("^PRESS") then
			bPresses = bPresses + 1
			PB.actions["Auto check (B)"]()
		end
	end
	local ra, rb = a.env.WuberLabNetLog.runs[1], b.env.WuberLabNetLog.runs[1]
	ok(ra.done, "A finished")
	ok(rb.done, "B finished")
	eq(clicks, 10, "A presses Next once per protected call")
	eq(bPresses, 1, "B presses once more, for the other join")
	local answered, asked, echo = 0, 0, 0
	for _, s in ipairs(ra.steps) do
		if s.by == "B" then
			asked = asked + 1
			if s.b and s.b ~= "no answer from B" then answered = answered + 1 end
			if s.b and s.b:find("echo=yes", 1, true) then echo = echo + 1 end
		end
	end
	eq(answered, asked, "B answered every step")
	ok(echo >= 1, "a sent line came back at least once")
	ok(#rb.steps >= asked, "B saved its own steps")
	eq(#(a.errors or {}), 0, "no errors on A")
	eq(#(b.errors or {}), 0, "no errors on B")
end)
