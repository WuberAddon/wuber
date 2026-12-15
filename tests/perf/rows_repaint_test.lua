-- From the garage's search (2.7.0): a queue row's layout leaves a region that is already in place alone, and reads each
-- size and shown state once per paint (Wuber/UI/Driver/Rows.lua, layRow). What must not change: a row painted through
-- many states lands every region exactly where a row painted once does. What must change: fewer game calls per repaint.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local PARTS = { "disc", "more", "right", "name", "what", "app", "owes", "coupon", "heard", "reply", "replyBtn", "station", "again", "getapp", "pass" }

local function setup()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local flags = { rides = 0 }
	W.Drive.GetAppState = function() return flags.getapp end
	W.Drive.RideCount = function() return flags.rides end
	W.Drive.ReplyStatus = function() return flags.reply end
	W.Drive.ManualReplyState = function() return flags.replyBtn end
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(400, 600)
	parent:SetPoint("CENTER")
	parent:Show()
	return w, W.Driver, parent, flags
end

local MSG = "any summons to Loch Modan please, I can pay well"
local STEPS = {
	{ c = { name = "Dan Rider", state = "joined", source = "whisper", at = 955 } },
	{ c = { name = "Dan Rider", state = "joined", source = "wuber", at = 955 }, rides = 3, getapp = "ok" }, -- chips
	{ c = { name = "Zep Ashrender", state = "lead", source = "public", msg = MSG, at = 955 }, rides = 1, reply = "sent", replyBtn = "live", getapp = "queued" },
	{ c = { name = "Zep Ashrender", state = "lead", source = "public", msg = MSG, at = 955, heardVia = "Somebody-Else" }, replyBtn = "grey" },
	{ c = { name = "Mo", state = "arrived", source = "whisper", price = 5000, paid = 0, at = 955 }, flat = true }, -- the owes tag
	{ c = { name = "Mo", state = "arrived", source = "whisper", price = 5000, paid = 0, at = 955 }, flat = true, rides = 2, getapp = "ok" },
	{ c = { name = "Averyveryveryverylongridername", state = "waiting", source = "wuber", at = 955 }, rides = 4 },
	{ raid = { name = "Ivy Moss", asked = 990, state = "queued", tries = 0 } },
	{ c = { name = "Dan Rider", state = "joined", source = "whisper", at = 955 } }, -- the chips gone again
}
local WIDTHS = { 420, 340, 260 }

local function paint(D, flags, r, step, wdt)
	flags.rides, flags.getapp, flags.reply, flags.replyBtn = step.rides or 0, step.getapp, step.reply, step.replyBtn
	r:SetSize(wdt, 52) -- as a list does before it paints
	D.FlatRow(r, step.flat == true)
	if step.raid then D.PaintRaidRow(r, step.raid, 1000) else D.PaintRow(r, step.c, 1000) end
end

local function newRow(D, parent, wdt, y)
	local r = D.Row(parent, wdt)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
	return r
end

local function look(r)
	local out = { "h=" .. r:GetHeight() }
	for _, key in ipairs(PARTS) do
		local x = r[key]
		if x and x:IsShown() then
			local text = x.GetText and x:GetText() or (x.label and x.label:GetText()) or ""
			out[#out + 1] = ("%s %.3f %.3f %.3f %.3f %s"):format(key, (x:GetLeft() or 0) - r:GetLeft(), r:GetTop() - (x:GetTop() or 0),
				x:GetWidth(), x:GetHeight(), tostring(text))
		end
	end
	return table.concat(out, "\n")
end

-- the twin forgets what it placed before every paint, so it re-anchors everything, as the code did before
local function forget(r)
	for _, key in ipairs(PARTS) do
		if r[key] then r[key].laySide = nil end
	end
	r.whatPlaced, r.moreH = nil, r.more:GetHeight()
end

test("perf rows: a row repainted through many states lands where a row that re-anchors everything does", function()
	local w, D, parent, flags = setup()
	for _, wdt in ipairs(WIDTHS) do
		local used, twin = newRow(D, parent, wdt, 0), newRow(D, parent, wdt, 0)
		local function both(step, at, what)
			paint(D, flags, used, step, at)
			forget(twin)
			paint(D, flags, twin, step, at)
			eq(look(used), look(twin), what)
		end
		for round = 1, 2 do
			for i, step in ipairs(STEPS) do
				both(step, wdt, "step " .. i .. ", round " .. round .. ", width " .. wdt)
				both(step, wdt, "step " .. i .. " again, width " .. wdt)
			end
		end
		-- and a width that changes under a row in use
		for _, other in ipairs(WIDTHS) do
			both(STEPS[3], other, "width " .. wdt .. " to " .. other)
		end
		used:Hide()
		twin:Hide()
	end
	T.clean(w)
end)

-- the layout calls a repaint of an unchanged row makes on the row and its parts
local CALLS = { "ClearAllPoints", "SetPoint", "IsShown", "GetWidth", "GetHeight", "SetHeight" }
local function counted(r, n)
	local seen = {}
	local function wrap(x)
		if type(x) ~= "table" or seen[x] then return end
		seen[x] = true
		for _, m in ipairs(CALLS) do
			local f = x[m]
			x[m] = function(...)
				n[m] = (n[m] or 0) + 1
				n.all = n.all + 1
				return f(...)
			end
		end
	end
	wrap(r)
	for _, key in ipairs(PARTS) do wrap(r[key]) end
end

test("perf rows: a repaint that changes nothing moves no region and makes far fewer layout calls", function()
	local w, D, parent, flags = setup()
	-- before this change, for these three rows: 19, 37 and 32 calls
	local moved = {}
	for i, case in ipairs({ { STEPS[1] }, { STEPS[3] }, { STEPS[6] } }) do
		local r = newRow(D, parent, 340, 0)
		paint(D, flags, r, case[1], 340)
		paint(D, flags, r, case[1], 340)
		local n = { all = 0 }
		counted(r, n)
		D.PaintRow(r, case[1].c, 1000)
		print(("perf rows: case %d: %d calls, ClearAllPoints %d, SetPoint %d, IsShown %d, GetWidth %d, GetHeight %d"):format(i, n.all,
			n.ClearAllPoints or 0, n.SetPoint or 0, n.IsShown or 0, n.GetWidth or 0, n.GetHeight or 0))
		moved[i] = (n.ClearAllPoints or 0) + (n.SetPoint or 0)
		r:Hide()
	end
	for i, count in ipairs(moved) do eq(count, 0, "nothing is cleared or placed again, case " .. i) end
	T.clean(w)
end)

-- the "owes" tag: beside the state words where it fits there whole, else first on the line under the name
test("perf rows: the owes tag sits beside the name on a wide row and under it on a narrow one", function()
	local w, D, parent, flags = setup()
	local step = STEPS[5] -- landed, has not paid
	local function middle(x) return (x:GetTop() + x:GetBottom()) / 2 end

	local wide = newRow(D, parent, 340, 0)
	paint(D, flags, wide, step, 340)
	ok(wide.owes and wide.owes:IsShown(), "wide: the tag shows")
	eq(wide.owes:GetLeft() - wide.what:GetRight(), 6, "wide: right after the state words")
	eq(middle(wide.owes), middle(wide.name), "wide: on the name's line")
	ok(wide.owes:GetRight() <= wide.more:GetLeft(), "wide: clear of the Options button")

	local narrow = newRow(D, parent, 260, 100)
	paint(D, flags, narrow, step, 260)
	ok(narrow.owes and narrow.owes:IsShown(), "narrow: the tag shows")
	ok(middle(narrow.more) > middle(narrow), "narrow: the Options button is still on the name's line, so only the tag had no room")
	eq(narrow.owes:GetLeft(), narrow.name:GetLeft(), "narrow: starts where the name does")
	ok(narrow.owes:GetTop() <= narrow.name:GetBottom(), "narrow: on the line under the name")
	T.clean(w)
end)
