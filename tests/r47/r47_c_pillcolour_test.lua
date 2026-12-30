local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Row = dofile(T.dir .. "/v3_drivers/row.lua")
local function mkcard(r, extra)
	local row, it, host = Row(r, extra)
	return row, it.view, host
end

test("r47 c: C26r-1: Hide this driver loses its red warning colour after the first hover", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	local c = mkcard(r)
	c:GetScript("OnClick")(c, "RightButton")
	w:advance(0.6)
	local fs = r:findText("Block driver")[1]
	ok(fs, "the right-click menu shows Block driver")
	local pill = fs:GetParent()
	local red = { r.W.Mod("Theme.Core") and 0 }
	local function col() local a, b, cc = fs:GetTextColor() return { a, b, cc } end
	local before = col()
	ok(before[1] > 0.6 and before[2] < 0.5, "control: before hover the label is red, got " .. table.concat(before, ","))
	pill:GetScript("OnEnter")(pill)
	pill:GetScript("OnLeave")(pill)
	local after = col()
	ok(after[1] > 0.6 and after[2] < 0.5, "after one hover the red Block driver label is " .. table.concat(after, ",") .. " (white) and stays that way")
	T.clean(w)
end)


local function rgb(disc) local r, g, b = disc:GetVertexColor() return { r or -1, g or -1, b or -1 } end

test("r47 c: C53r-5: the way back to the console keeps the look of the mouse after one hover", function()
  local w = T.newWorld()
  local a = T.driver(w, T.ANITA, { spot = "Ratchet" })
  w:advance(15)
  local W = a.W
  W.SetAdvanced(true) -- (3.0: in Simple a Warlock has no such way back, not even a hidden one)
  T.openDrive(a)
  W.Char().wizard, W.Char().welcomed = nil, nil -- (3.0: the setup is the Drive tab's first page, "Back" on it leads to the console)
  W.Driver.RefreshNow()
  w:advance(2)
  local v = W.Mod("UI.Driver.Wizard").view
  ok(v and v.back and v.back:IsVisible(), "setup: the setup's way back is there")
  local sk = v.back
  local m = rgb(sk.bg) -- (3.0.0: a round button with an arrow, no words: its disc)
  sk:GetScript("OnEnter")(sk)
  ok(table.concat(rgb(sk.bg), ",") ~= table.concat(m, ","), "control: the disc is lit under the mouse, rgb " .. table.concat(m, ","))
  sk:GetScript("OnLeave")(sk)
  local after = rgb(sk.bg)
  local same = math.abs(after[1] - m[1]) < 0.01 and math.abs(after[2] - m[2]) < 0.01 and math.abs(after[3] - m[3]) < 0.01
  ok(same, "after the pointer touched and left the button it is still lit: rgb " .. table.concat(after, ",") .. " (was " .. table.concat(m, ",") .. ")")
  T.clean(w)
end)
