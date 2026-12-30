local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- the width the line needs against the room left of the button, both in the row's own units
local function overlap(d, row)
		local s, b = H.rect(row.sub), H.rect(row.btn)
	local e = H.effScale(row.sub)
	local room = (b.l - s.l) / e
	local need = d.W.Theme.MeasureText(row.sub:GetText(), row.sub.wuberPx or 10, "regular")
	if row.sub:CanWordWrap() and row.sub:GetMaxLines() == 0 then need = math.min(need, row.sub:GetWidth()) end -- it wraps inside its own box, as many lines as it takes
	if b.b + b.h <= s.b + 0.5 then room = 9999 end -- (the button has a line of its own, under the words)
	return need, room
end
test("r47 a: the line about no answer runs behind the Add anyway button", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:addBot("Wanda Lock", { spot = "Ratchet", class = "WARLOCK" })
	T.settle(w)
	T.openDrive(d)
	-- (3.0.0: on the Crew page, for a name typed there: whoever stands here is taken with one click)
	d.W.Driver.ShowScreen("crew") w:advance(1)
	local s = d.W.Driver.ui.subs.crew
	s.column:Reveal(s.adder) w:advance(1)
	d:type(s.adder.field.edit, "Wanda Lock", false)
	d:clickOn(s.adder.add) w:advance(26)
	local row = s.others.list[1]
	ok(H.visible(row.btn) and #d:findText("Add anyway") > 0, "control: the Add anyway button shows on the row")
	local need, room = overlap(d, row)
	ok(need > 0 and need < 400, "control: the line was measured (" .. tostring(need) .. ")")
	ok(need <= room, string.format("the line '%s' needs %.0f px but only %.0f px are free left of the Add anyway button: the last words hide behind it", row.sub:GetText(), need, room))
	T.clean(w)
end)