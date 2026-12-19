-- Tests for B.Clicked in Wuber/Drive/Button.lua: nil-plan guard, macro mark effects,
-- double-click deduplication, and non-macro plans preserving display fields.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	return w, d, d.W.Drive
end

test("B.Clicked does nothing when button or plan is missing", function()
	local w, d, DR = setup()
	local B = DR.Button
	local opened, marked = 0, 0
	DR.OpenBox = function() opened = opened + 1 end
	DR.MarkSent = function() marked = marked + 1 end

	local savedButton = DR.button
	DR.button = nil
	B.Clicked()
	eq(opened, 0, "nil button does not open a box")
	eq(marked, 0, "nil button does not mark sent")

	DR.button = savedButton
	DR.button.plan = nil
	B.Clicked()
	eq(opened, 0, "nil plan does not open a box")
	eq(marked, 0, "nil plan does not mark sent")
	eq(DR.button.plan, nil, "plan stays nil")
	T.clean(w)
end)

test("B.Clicked macro kick updates kick counts, entry, and optional crew removal", function()
	local w, d, DR = setup()
	local B = DR.Button
	local removed = {}
	DR.RemoveCrew = function(name) removed[#removed + 1] = name end

	local rider = { name = "Bea Jones", kicks = 1, entry = { kicks = 2 } }
	local crew = { name = "Testchar" }
	DR.button.plan = {
		type = "macro",
		marks = {
			{ kind = "kick", c = rider },
			{ kind = "kick", c = crew, crew = true },
		},
	}

	B.Clicked()
	eq(rider.kicks, 2, "rider kick count increments")
	eq(rider.entry.kicks, 3, "rider entry kick count increments")
	ok(type(rider.kickedAt) == "number", "rider kickedAt is set")
	eq(rider.entry.kickedAt, rider.kickedAt, "entry kickedAt matches rider kickedAt")
	eq(crew.kicks, 1, "crew kick count starts at 1")
	eq(#removed, 1, "only crew kick removes from crew")
	eq(removed[1], "Testchar", "removed crew member matches")
	T.clean(w)
end)

test("B.Clicked clears marks and box so a second click does not repeat them", function()
	local w, d, DR = setup()
	local B = DR.Button
	local sent, boxes = {}, {}
	DR.MarkSent = function(c, kind) sent[#sent + 1] = { c = c, kind = kind } end
	DR.OpenBox = function(c, kind) boxes[#boxes + 1] = { c = c, kind = kind } end

	local rider = { name = "Bea Jones" }
	DR.button.plan = {
		type = "macro",
		color = "green",
		title = "Summon",
		sub = "Bea Jones",
		paused = false,
		marks = {
			{ kind = "whisper", c = rider },
			{ kind = "callsum", c = rider, summoner = "Anita Lift" },
		},
		box = { c = rider, kind = "trade" },
	}

	B.Clicked()
	eq(#sent, 1, "unknown mark kind forwarded to MarkSent")
	eq(sent[1].c, rider, "MarkSent gets rider")
	eq(sent[1].kind, "whisper", "MarkSent gets kind")
	ok(type(rider.calledAt) == "number", "callsum sets calledAt on rider")
	eq(#boxes, 1, "OpenBox called once")
	eq(boxes[1].c, rider, "OpenBox gets rider")
	eq(boxes[1].kind, "trade", "OpenBox gets kind")

	local p = DR.button.plan
	eq(#p.marks, 0, "marks are cleared after click")
	eq(p.box, nil, "box is cleared after click")
	eq(p.color, "green", "color is preserved")
	eq(p.title, "Summon", "title is preserved")
	eq(p.sub, "Bea Jones", "sub is preserved")
	eq(p.type, "macro", "type is preserved")
	eq(p.paused, false, "paused is preserved")

	B.Clicked()
	eq(#sent, 1, "second click does not repeat MarkSent")
	eq(#boxes, 1, "second click does not repeat OpenBox")
	T.clean(w)
end)

test("B.Clicked non-macro plan ignores marks but still opens box", function()
	local w, d, DR = setup()
	local B = DR.Button
	local marked, opened = 0, 0
	DR.MarkSent = function() marked = marked + 1 end
	DR.OpenBox = function() opened = opened + 1 end

	local rider = { name = "Bea Jones" }
	DR.button.plan = {
		type = "info",
		title = "Wait",
		marks = {
			{ kind = "kick", c = rider },
			{ kind = "whisper", c = rider },
		},
		box = { c = rider, kind = "note" },
	}

	B.Clicked()
	eq(rider.kicks, nil, "non-macro plan does not process kick mark")
	eq(marked, 0, "non-macro plan does not call MarkSent")
	eq(opened, 1, "non-macro plan still opens box")
	eq(#DR.button.plan.marks, 0, "marks cleared on non-macro plan")
	eq(DR.button.plan.title, "Wait", "display fields preserved")
	T.clean(w)
end)
