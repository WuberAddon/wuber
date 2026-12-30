-- Wuber 2.4 fix round 3, group L (stage B, surface 4): a coach mark takes its height from its text.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- about twice the longest real mark
local LONG = "Nothing up front. After the summon your driver opens a trade: type the fare yourself and click Trade. "
	.. "Nothing up front. After the summon your driver opens a trade: type the fare yourself and click Trade. "
	.. "Wuber only tells you what to type."
local LONG_TITLE = "Pay when you land, in your own time, and only when you are happy"

local function rectOf(f) return { l = f:GetLeft(), r = f:GetRight(), t = f:GetTop(), b = f:GetBottom() } end

local function start(text, title)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = false } } })
	T.settle(w)
	local UI = r.W.UI
	if text then UI.COACH[1].text = text end
	if title then UI.COACH[1].title = title end
	UI.Toggle(true)
	w:advance(3)
	UI.ReplayCoach() -- (Help > Replay: since 3.0.0 the guide comes only when it is asked for)
	for _ = 1, 400 do
		if UI.state.coach and UI.state.coaching then break end
		w:advance(0.05)
	end
	w:advance(1)
	return w, r, UI.state.coach
end

test("v24 f3l: a coach mark with twice the longest text and a long title shows both whole, the card grown, beside the phone", function()
	local w, r, b = start(LONG, LONG_TITLE)
	ok(b and H.visible(b), "the mark shows")
	eq(b.text:GetText(), LONG_TITLE, "the title is whole")
	eq(b.line:GetText(), LONG, "the text is whole")
	ok(H.truncation(b.line, true) == nil, "the text is not cut")
	ok(H.truncation(b.text, true) == nil, "the title is not cut")
	local _, size = b.line:GetFont()
	ok(size and size >= 11, "no shrunk text: " .. tostring(size))
	local _, tsize = b.text:GetFont()
	ok(tsize and tsize >= 14, "no shrunk title: " .. tostring(tsize))
	local t, nx, br = rectOf(b.line), rectOf(b.next), rectOf(b)
	ok(t.b >= nx.t - 0.5, "the text stays above the buttons: text bottom " .. t.b .. ", buttons top " .. nx.t)
	ok(nx.b >= br.b - 0.5, "Next is inside the card")
	ok(b:GetHeight() > 126, "the card grew: " .. b:GetHeight())
	local win = rectOf(r.env.WuberFrame)
	ok(br.l >= win.r - 0.5 or br.r <= win.l + 0.5, "(3.0.0) beside the phone, not over it: " .. br.l .. ".." .. br.r .. " by " .. win.l .. ".." .. win.r)
	T.clean(w)
end)

test("v24 f3l: the card keeps one height through all five real steps, so Next stays under the mouse", function()
	local w, r, b = start()
	ok(b and H.visible(b), "the mark shows")
	local h, at = b:GetHeight(), rectOf(b.next)
	for i = 1, #r.W.UI.COACH do
		r.W.UI.CoachStep(i)
		w:advance(0.3)
		if not H.visible(b) then break end
		eq(b:GetHeight(), h, "step " .. i .. ": the height")
		ok(math.abs(rectOf(b.next).b - at.b) < 0.5, "step " .. i .. ": Next stands where it stood")
	end
	T.clean(w)
end)

-- (3.0.0) tip 2 says "click a driver": with nobody listed the ring stood round the empty top of the page
test("v24 f3l: the ring of the second tip is there only when a driver is listed", function()
	local w, r = start()
	local UI = r.W.UI
	UI.CoachStep(2)
	w:advance(0.3)
	eq(UI.state.coachStep, 2)
	ok(not (UI.state.coach.ring and UI.state.coach.ring:IsShown()), "nobody listed: no ring")
	r.W.drivers["bob stone"] = { name = T.BOB, key = "bob stone", dest = "Ratchet", price = 10000, state = "open", team = 3, crew = 3, queue = 0, service = "Bob's Rides", heard = r.env.GetTime() }
	r.W.Fire("DRIVERS")
	UI.Refresh(true)
	w:advance(1)
	UI.CoachStep(2)
	w:advance(0.3)
	ok(UI.state.coach.ring and UI.state.coach.ring:IsShown(), "a driver listed: the ring")
	T.clean(w)
end)
