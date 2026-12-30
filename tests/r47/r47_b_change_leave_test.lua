local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- (the Settings diet) the Who summons row, with its Change button, left Settings; the point stays: a button on a row keeps its
-- raised fill after the mouse leaves it (the row's card colour would make it vanish). Guarded on the buttons that are there now.
local function rgba(c, colour) -- a colour by its name or its numbers, as text
  if type(colour) == "table" then return table.concat({ colour[1], colour[2], colour[3], colour[4] or 1 }, " ") end
  local r, g, b, a = c.W.Theme.RGB(colour)
  return table.concat({ r, g, b, a or 1 }, " ")
end
test("r47 b: AUD-148  the buttons on Settings rows (Replay, Reset place, Test the alert, Forget) keep their raised fill after the mouse leaves", function()
  local w = T.newWorld()
  local c = T.driver(w, T.BOB)
  T.settle(w)
  c.W.UI.Toggle(true) w:advance(3)
  c.W.UI.OpenSettings("drive") w:advance(1)
  local ctl = c.W.UI.settings.controls
  for _, key in ipairs({ "drive.resetPos", "drive.bellTest", "drive.bellForget", "coach" }) do
    local b = ctl[key]
    if key == "coach" then -- (3.0.0) the guide's Replay is on the Help page, a click away from Settings
      c.W.UI.OpenHelp("settings") w:advance(1)
      b = c:button("Replay")
    end
    ok(b and b.fill, key .. ": the button is found")
    if b and b.fill then
      -- (3.0.0) a button of a page drawn from data rests in the look's own button colour, not in "raised": the same before and
      -- after, and not the card's
      local rest = rgba(c, b.fill.colour)
      ok(rest ~= rgba(c, b.row.group.bg.colour), key .. ": the button's colour is not the card's")
      b:GetScript("OnEnter")(b)
      ok(rgba(c, b.fill.colour) ~= rest, key .. ": the mouse on it changes its fill")
      b:GetScript("OnLeave")(b)
      eq(rgba(c, b.fill.colour), rest, key .. ": after the mouse leaves its fill (the row's own card colour: the button vanishes into the row)")
    end
  end
  T.clean(w)
end)
