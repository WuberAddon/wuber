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

-- (17 Dec 2026) the Lab's channel guard (lab/WuberLab/ChanGuard.lua), loaded as the Lab loads it, with the live game's
-- switch on (/lab chantests on): without it every channel call of the bar is refused
local function guard(c)
	local chunk = assert(loadfile(H.root .. "/lab/WuberLab/ChanGuard.lua"))
	setfenv(chunk, c.env)
	chunk("WuberLab", { W = function() return rawget(c.env, "Wuber") end })
	c.env.WuberLabDB = c.env.WuberLabDB or {}
	c.env.WuberLabDB.chanTests = true
end

test("lab auto check: A and B run the whole check and save every step", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK" })
	local b = w:addClient("Second Rider", { spot = "Undercity", class = "PRIEST" })
	T.settle(w)
	guard(a)
	guard(b)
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

	-- Auto check 2: a new run, the first one stays
	local first = #a.env.WuberLabNetLog.runs
	PB.actions["Auto check 2 (B)"]()
	w:advance(3)
	PA.actions["Auto check 2 (A)"]()
	clicks = 0
	for _ = 1, 600 do
		w:advance(1)
		local runs = a.env.WuberLabNetLog.runs
		if runs[#runs].done then break end
		if PA.buttons["Next"]:GetText():find("^Next: ") then
			clicks = clicks + 1
			PA.actions["Next"]()
		end
	end
	local a2, b2 = a.env.WuberLabNetLog.runs[first + 1], b.env.WuberLabNetLog.runs[#b.env.WuberLabNetLog.runs]
	ok(a2.done and b2.done, "run 2 finished on both")
	eq(a2.check, 2, "run 2 is marked")
	ok(a.env.WuberLabNetLog.runs[1] == ra, "run 1 is kept")
	eq(clicks, 3, "A presses Next for kick, ban and unban")
	local watches = 0
	for _, s in ipairs(b2.steps) do
		if s.samples then
			watches = watches + 1
			eq(#s.samples, 6, "a sample at once and every 3 s for 15 s")
		end
	end
	eq(watches, 2, "B watched after the kick and after the ban")
	ok(type(b2.log) == "table", "run 2 keeps a timeline")
	for _, s in ipairs(a2.steps) do
		if s.by == "B" then ok(s.b ~= "no answer from B", "B answered step " .. s.n) end
	end
	eq(#(a.errors or {}), 0, "no errors on A in run 2")
	eq(#(b.errors or {}), 0, "no errors on B in run 2")

	-- Auto check 3: ban with no kick before it; then a kick, with B's joins blocked for 30 s to make it retry
	local second = #a.env.WuberLabNetLog.runs
	PB.actions["Auto check 3 (B)"]()
	w:advance(3)
	PA.actions["Auto check 3 (A)"]()
	local pressed = {}
	local join, blocked = b.env.JoinTemporaryChannel, nil
	for _ = 1, 900 do
		w:advance(1)
		local runs = a.env.WuberLabNetLog.runs
		if runs[#runs].done then break end
		local text = PA.buttons["Next"]:GetText()
		if text:find("^Next: ") then
			pressed[#pressed + 1] = text:match("^Next: (%a+)")
			if text:find("Kick") then
				blocked = 30
				b.env.JoinTemporaryChannel = function() end
			end
			PA.actions["Next"]()
		end
		if blocked then
			blocked = blocked - 1
			if blocked <= 0 then b.env.JoinTemporaryChannel, blocked = join, nil end
		end
	end
	local a3, b3 = a.env.WuberLabNetLog.runs[second + 1], b.env.WuberLabNetLog.runs[#b.env.WuberLabNetLog.runs]
	ok(a3.done and b3.done, "run 3 finished on both")
	eq(a3.check, 3, "run 3 is marked")
	ok(a.env.WuberLabNetLog.runs[1] == ra and a.env.WuberLabNetLog.runs[first + 1] == a2, "runs 1 and 2 are kept")
	eq(table.concat(pressed, " "), "Ban Unban Kick", "ban first, the kick only at the end")
	local stuck
	for _, s in ipairs(b3.steps) do
		if s.what:find("after the kick", 1, true) then stuck = s end
		if s.what:find("^B watches") then eq(#s.samples, 7, "a sample at once and every 3 s for 20 s") end
	end
	ok(stuck and stuck.tries >= 4 and stuck.worked and stuck.worked >= 30, "the stuck time is the first try that echoed")
	for _, s in ipairs(a3.steps) do
		if s.by == "B" then ok(s.b ~= "no answer from B", "B answered step " .. s.n) end
	end
	eq(#(a.errors or {}), 0, "no errors on A in run 3")
	eq(#(b.errors or {}), 0, "no errors on B in run 3")
end)
