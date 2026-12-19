-- tests/lab/tour_eats_ask_test.lua: while the Lab's tour or Auto check runs, Wuber Eats' "any Mages?" ask (2.8.3, Eats.AskMages)
-- does not run. The tour opens Ride home and the order screen, each an opening of Wuber Eats; the ask found W.SendChannel
-- dropped, tried again every 2 s, and a try after the tour had put W.SendChannel back went on the channel for real (hosted l26
-- lab auto coverage, parts 1, 3 and 4: "E~1~e1~a~H").
-- Skipped with one passing note when the Lab isn't there. Wuber Lab is never shipped.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoCheck.lua") then
	test("lab tour eats ask: Wuber Lab's AutoCheck.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local ME = "Anita Lift"

-- the Eats asks this client sent after mark
local function asksAfter(w, mark)
	local out = {}
	local log = w.addonLog or {}
	for i = mark + 1, #log do
		local e = log[i]
		if e.from == ME and type(e.text) == "string" and e.text:match("^E~[^~]*~e1~a~") then
			out[#out + 1] = tostring(e.chatType) .. ": " .. e.text
		end
	end
	return out
end

test("lab tour eats ask: an ask made while the Auto check runs sends nothing, during it or after it", function()
	local w = newWorld()
	local c = w:addClient(ME, { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.IsInGuild = function() return true end
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	local L, W = c.ns.WuberLab, c.W
	ok(type(W.Eats) == "table" and type(W.Eats.AskMages) == "function", "Wuber Eats has its ask")
	if not (type(W.Eats) == "table" and type(W.Eats.AskMages) == "function") then return end
	-- (more than a minute after login: the once-a-minute limit says yes)
	w:advance(70)
	local mark = #(w.addonLog or {})
	local started, why = L.AutoStart({ words = { "home_gf" } })
	ok(started, "the Auto check started: " .. tostring(why))
	if not started then return end
	w:advance(1)
	ok(L.AutoRunning(), "the Auto check runs")
	-- the window is open (the check opened it): Wuber Eats opened while the check runs, then the check ends at once
	W.UI.Toggle(true)
	W.Eats.AskMages()
	if type(W.Eats.OpenOrder) == "function" then W.Eats.OpenOrder(nil) end
	L.AutoStop("the test")
	ok(not L.AutoRunning(), "the Auto check stopped")
	eq(W.Eats.AskMages ~= nil and W.Eats.SendAsk ~= nil, true, "the ask is put back after the check")
	-- the ask's tries go 2 s apart for 20 s, only while the window is open: it stays open, and wait past all of them. (A new
	-- ask the window's own redraw would make now is a real one, not the check's: only that door is shut here, so what is
	-- counted is what the check's moments left behind, which calls Eats.SendAsk itself)
	local realAsk = W.Eats.AskMages
	W.Eats.AskMages = function() return false end -- stub: the real one asks for this new opening (the player's own, not the check's); only what the check left behind is counted here
	W.UI.Toggle(true)
	w:advance(25)
	W.Eats.AskMages = realAsk
	local sent = asksAfter(w, mark)
	eq(#sent, 0, "asks sent during or after the Auto check: " .. table.concat(sent, " | "))
	clean(w)
end)
