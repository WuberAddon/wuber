-- "Add rider": a rider's friend who joined the group ("came with Dan?") becomes a rider with one click on their row
-- (Wuber/UI/Driver/Rows.lua: D.CanAddRider, D.AddRider, the pill; Sheets.lua: the row menu's first choice, in the same words).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, BOB, CAM = "Ana Smith", "Bea Jones", "Bob Helper", "Cam Helper"
local DAN, EVE, FAY = "Dan Miller", "Eve Moss", "Fay Reed"
local SPOT, FAR = "Undercity", "Orgrimmar"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

-- Ana drives for crew Bea (a Warlock with Wuber), Bob and Cam (clickers); Dan waits for his summon and his friends join.
local function story(o)
	o = o or {}
	local w = H.NewWorld({})
	w.helperEvents = false
	if o.loc then w:setLocale(o.loc) end
	local function saved(me)
		return { Wuber = { chars = { [key(me)] = { captain = me == ANA and "" or ANA, wizard = true, crew = {
			{ name = me == ANA and BEA or ANA, role = "lock", app = true },
			{ name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false } } } } } }
	end
	local function client(n)
		return w:addClient(n, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(n),
			screenW = o.screenW, screenH = o.screenH, physW = o.physW, physH = o.physH })
	end
	local ana = client(ANA)
	local bea = o.crew and client(BEA) or nil
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	for _, n in ipairs({ DAN, EVE, FAY }) do w:addBot(n, { spot = o.near and n ~= DAN and SPOT or FAR, class = "ROGUE", acceptsInvites = true }) end
	-- (a party holds five)
	w:group(bea and { ANA, BEA, BOB } or o.friends and { ANA, BOB } or { ANA, BOB, CAM })
	w:advance(2)
	local W = ana.W
	W.db.holdTip = true
	if o.scale then W.db.scale, W.db.pos = o.scale, { "CENTER", "CENTER", 0, 0 } end -- (moved by the player: it may widen over the chat)
	ok(W.Drive.SetOpen(true), "open")
	w:advance(4)
	W.Drive.Request(DAN, "manual")
	w:advance(8)
	eq(W.Drive.customers[key(DAN)].state, "joined", "control: Dan waits for his summon")
	for _, n in ipairs(o.friends or { EVE }) do
		w:invite(ana, n)
		w:advance(5)
		local c = W.Drive.customers[key(n)]
		eq(c and c.state, "lead", "control: " .. n .. " is not a rider yet")
		eq(c and c.cameWith, DAN, "control: " .. n .. " came with Dan")
	end
	W.UI.ShowDrive("console")
	w:advance(2)
	if o.fold ~= nil then
		ana.wide = true -- (the harness keeps the window narrow unless a test asks for room)
		if W.UI.Fold.IsUnfolded() ~= o.fold then W.UI.Fold.Toggle() w:advance(3) end
		eq(W.UI.Fold.IsUnfolded(), o.fold, "control: the window is " .. (o.fold and "unfolded" or "folded"))
	end
	return w, ana, W, bea
end

local function cust(c, name) return c.W.Drive.customers[key(name)] end

local function rowOf(a, name)
	for _, r in ipairs(a.W.Driver.ui.console.rows) do
		if r:IsShown() and r.c and r.c.key == key(name) then return r end
	end
end

-- the pill on name's row, scrolled into view as a player would (and the row)
local function pill(a, name)
	local r = rowOf(a, name)
	ok(r, name .. " has a row")
	ok(r.addBtn and H.visible(r.addBtn), name .. "'s row shows Add rider")
	if not a:onScreen(r.addBtn) then a:scrollIntoView(r.addBtn) end
	return r.addBtn, r
end

local function noPill(r) return not (r and r.addBtn and r.addBtn:IsShown()) end

-- what the group heard from Wuber since mark, the lines that name a person
local function wires(w, mark, name)
	local out = {}
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.prefix == "WUBERT" and e.text:find(name, 1, true) then out[#out + 1] = e.from .. " " .. e.text:gsub("~%d+$", "") end
	end
	return out
end

-- Ana works the big button (the helpers click each portal) until name's summon was cast
local function driveTo(w, a, name)
	for _ = 1, 14 do
		local c = cust(a, name)
		if c and (c.tries or 0) > 0 then return true end
		local b = a.env.WuberDriveButton
		if b and H.visible(b) then a:clickOn(b) end
		w:advance(1)
		w:clickPortal(BOB) w:clickPortal(BEA)
		w:advance(12)
	end
	return false
end

local function whispers(w, name)
	local out = {}
	for _, x in ipairs(w:whispersTo(name)) do out[#out + 1] = x.text end
	return out
end

local function choose(w, a, how)
	if how == "pill" then
		a:clickOn((pill(a, EVE)))
		w:advance(3)
	else
		a:clickOn(rowOf(a, EVE).more)
		w:advance(1.5)
		a:clickOn(a.W.Driver.ui.sheets.menu.items.invite)
		w:advance(1.5)
	end
end

local function result(how)
	local w, a, _, bea = story({ crew = true })
	eq(cust(bea, EVE), nil, "control: the crew window does not list Eve before the choice")
	local mark, invites = #w.addonLog, #w.invites
	choose(w, a, how)
	local c = cust(a, EVE)
	local out = { state = c and c.state, price = c and c.price, source = c and c.source, with = tostring(c and c.cameWith) .. tostring(c and c.helperOf),
		invites = #w.invites - invites, early = table.concat(whispers(w, EVE), "|"), wires = table.concat(wires(w, mark, EVE), "\n"),
		crew = cust(bea, EVE) and cust(bea, EVE).state, dan = cust(a, DAN).state }
	out.cast = driveTo(w, a, EVE)
	out.lines = table.concat(whispers(w, EVE), "|")
	T.clean(w)
	return out
end

test("add rider: one click does exactly what the menu's choice does: state, price, crew message, whisper", function()
	local a, b = result("pill"), result("menu")
	eq(a.state, "joined", "one click: Eve is ready to summon")
	eq(a.crew, "joined", "the crew window lists her too")
	eq(a.invites, 0, "nobody is invited: she is in the group already")
	eq(a.early, "", "the click itself whispers nothing")
	ok(a.wires:find("ADD~%d+~" .. EVE), "the crew hears ADD: " .. a.wires)
	eq(a.dan, "joined", "Dan keeps his place")
	ok(a.cast, "her summon came round")
	ok(a.lines:find("1g", 1, true), "she was told the price: " .. a.lines)
	for k, v in pairs(b) do eq(a[k], v, "the same as the menu's choice: " .. k) end
end)

test("add rider: not summoned, not billed: a friend added by mistake owes and hears nothing", function()
	local w, a, W = story({ near = true })
	a:clickOn((pill(a, EVE)))
	w:advance(60)
	local c = cust(a, EVE)
	eq(#w:whispersTo(EVE), 0, "nothing was whispered to her")
	-- (she stands by the portal already: the row says "is here (no ride)")
	ok(c and c.walked and (c.tries or 0) == 0, "no ride of hers is counted: " .. tostring(c and c.state))
	W.Driver.RefreshNow()
	eq(rowOf(a, EVE).right:GetText(), "", "her row asks for no money")
	w:leave(EVE)
	w:advance(5)
	eq(cust(a, EVE), nil, "she leaves: off the list")
	eq(W.Drive.owing[key(EVE)], nil, "and she owes nothing")
	T.clean(w)
end)

test("add rider: two friends, one click each; a double-click adds only one", function()
	local w, a = story({ friends = { EVE, FAY } })
	a:clickOn((pill(a, FAY)))
	eq(cust(a, FAY).state, "joined", "Fay is added")
	a:clickOn((pill(a, EVE))) -- the second half of a double-click, on the row that moved under the mouse
	eq(cust(a, EVE).state, "lead", "the double-click does not add Eve")
	w:advance(1)
	a:clickOn((pill(a, EVE)))
	eq(cust(a, EVE).state, "joined", "her own click does")
	w:advance(1)
	ok(noPill(rowOf(a, EVE)) and noPill(rowOf(a, FAY)), "no pill is left on either row")
	T.clean(w)
end)

test("add rider: they left the group before the click: nothing is added and nothing is sent", function()
	local w, a, W = story()
	local b, r = pill(a, EVE)
	local c = r.c
	w:leave(EVE)
	a:clickOn(b) -- in the same moment, on the row as it is still drawn
	w:advance(3)
	eq(cust(a, EVE), nil, "she is off the list")
	eq(W.Driver.AddRider(c), false, "a late click adds nobody")
	eq(cust(a, EVE), nil, "still not listed")
	eq(#w:whispersTo(EVE), 0, "nothing whispered")
	T.clean(w)
end)

test("add rider: no click on the pill reaches the row, and a right-click does nothing", function()
	local w, a, W = story()
	local D = W.Driver
	local rows, menus, orig, origMenu = 0, 0, D.RowClick, D.OpenMenu
	-- stub: D.RowClick and D.OpenMenu are only counted, then run as they are
	D.RowClick = function(...) rows = rows + 1 return orig(...) end
	-- stub: counted only
	D.OpenMenu = function(...) menus = menus + 1 return origMenu(...) end
	local b = pill(a, EVE)
	eq(a:topAt(b), b, "the pill is on top at its own place")
	a:clickOn(b, "RightButton")
	w:advance(1)
	eq(cust(a, EVE) and cust(a, EVE).state, "lead", "a right-click takes nobody off and adds nobody")
	a:clickOn(b)
	w:advance(1)
	eq(rows, 0, "the row was not clicked")
	eq(menus, 0, "no menu opened")
	eq(cust(a, EVE).state, "joined", "Eve is added")
	T.clean(w)
end)

test("add rider: only for a friend in the group, never in raid summons; works in a fight as the menu does", function()
	local w, a, W = story()
	local D, DR = W.Driver, W.Drive
	ok(noPill(rowOf(a, DAN)), "no pill on a rider's row")
	local c = cust(a, EVE)
	eq(D.CanAddRider(c), true, "Eve may be added")
	local mode = DR.Mode
	DR.Mode = function() return "raid" end
	eq(D.CanAddRider(c), false, "not in raid summons")
	DR.Mode = mode
	local unit = DR.units[c.key]
	DR.units[c.key] = nil
	eq(D.CanAddRider(c), false, "not out of the group")
	DR.units[c.key] = unit
	eq(D.CanAddRider({ key = "zed", name = "Zed", state = "lead" }), false, "not an ordinary lead")
	w:enterCombat(a)
	D.RefreshNow()
	a:clickOn((pill(a, EVE)))
	eq(cust(a, EVE).state, "joined", "added in a fight")
	w:leaveCombat(a)
	w:advance(1)
	T.clean(w)
end)

test("add rider: the menu says Add rider for the friend, Invite for a lead; Not a rider stays", function()
	local w, a, W = story()
	local D = W.Driver
	a:clickOn(rowOf(a, EVE).more)
	w:advance(1.5)
	local items = D.ui.sheets.menu.items
	eq(items.invite.label:GetText(), "Add rider", "the friend's first choice")
	eq(items.invite.sub:GetText(), "They want a summon too: puts them in your queue.", "and its line")
	ok(items.helper:IsShown(), "Not a rider (a clicker) is still there")
	a:clickOn(items.helper)
	w:advance(1.5)
	eq(cust(a, EVE), nil, "a helper leaves the list")
	ok(W.Drive.helpers[key(EVE)], "and is never a rider")
	W.Drive.Lead("Gus Oak", "any summons?", "whisper")
	D.RefreshNow()
	w:advance(0.5) -- (Gus stands where Eve stood: a click counts once his name could be read, not in the same moment)
	a:clickOn(rowOf(a, "Gus Oak").more)
	w:advance(1.5)
	eq(items.invite.label:GetText(), "Invite", "a lead who is not in the group is still invited")
	T.clean(w)
end)

test("add rider: names stay hidden while Streaming hides them", function()
	local w, a, W = story()
	W.db.streamHide = true
	W.Fire("SETTINGS", "streamHide")
	W.Driver.RefreshNow()
	w:advance(1)
	local b, r = pill(a, EVE)
	b:GetScript("OnEnter")(b)
	local lines = table.concat(T.S[a.env.GameTooltip].tipLines or {}, " ")
	ok(lines:find("Add rider", 1, true), "the pill has its tooltip: " .. lines)
	for _, s in ipairs({ lines, r.name:GetText(), r.what:GetText(), b.label:GetText() }) do
		ok(not s:find("Eve", 1, true) and not s:find("Dan", 1, true), "no name: " .. s)
	end
	b:GetScript("OnLeave")(b)
	a:clickOn(b)
	w:advance(1)
	eq(cust(a, EVE).state, "joined", "the click works as before")
	T.clean(w)
end)

local function overlap(x, y)
	return x.l < y.l + y.w - 0.01 and y.l < x.l + x.w - 0.01 and x.b < y.b + y.h - 0.01 and y.b < x.b + x.h - 0.01
end

-- the pills on one drawn row (3.0.4: "Clicker" too): inside the row, clear of its words and the Options button, whole words, high enough
local checkRow
function checkRow(r, what, field)
	if not field then
		checkRow(r, what .. ", Clicker", "clickBtn")
		ok(not overlap(H.rect(r.addBtn), H.rect(r.clickBtn)), what .. ": the two pills are apart")
	end
	local b = r[field or "addBtn"]
	ok(b and H.visible(b), what .. ": the pill shows")
	local R, B = H.rect(r), H.rect(b)
	ok(B.l >= R.l and B.b >= R.b - 0.01 and B.l + B.w <= R.l + R.w and B.b + B.h <= R.b + R.h + 0.01, what .. ": inside its row")
	for _, n in ipairs({ "more", "name", "what", "disc" }) do
		local o = H.rect(r[n])
		-- (a label's box is taller than its letters: only its middle counts)
		if n == "name" or n == "what" then o = { l = o.l, w = o.w, b = o.b + o.h / 2 - 1, h = 2 } end
		ok(not overlap(B, o), what .. ": clear of " .. n)
	end
	ok(b:GetHeight() >= 20, what .. ": as high as the other buttons a row can have")
	ok(not b.label:IsTruncated(), what .. ": its words are whole")
end

-- where every row of a list sits
local function places(rows)
	local out = {}
	for i, r in ipairs(rows) do
		if r:IsShown() then local q = H.rect(r) out[#out + 1] = ("%d %.1f %.1f"):format(i, q.b, q.h) end
	end
	return table.concat(out, "; ")
end

for _, loc in ipairs({ "enUS", "deDE", "koKR", "frFR" }) do
	for _, size in ipairs({ { "smallest", 0.4 }, { "largest", 2 } }) do
		test("add rider: it fits and moves no row, " .. loc .. ", " .. size[1] .. " window, folded and unfolded", function()
			for _, fold in ipairs({ false, true }) do
				local w, a, W = story({ loc = loc ~= "enUS" and loc or nil, scale = size[2], fold = fold, friends = { EVE, FAY },
					screenW = 2730, screenH = 1536, physW = 2560, physH = 1440 })
				local D = W.Driver
				local what = loc .. " " .. size[1] .. (fold and " unfolded" or " folded")
				-- they rode before: the rides chip wants the same line
				-- stub: twelve earlier rides without writing twelve log lines
				D.RideCount = function() return 12 end
				D.RefreshNow()
				w:advance(1)
				local rows = D.ui.console.rows
				checkRow(rowOf(a, EVE), what)
				checkRow(rowOf(a, FAY), what)
				local with = places(rows)
				local can, clicks = D.CanAddRider, W.Drive.CanBeClicker
				-- stub: the same list as it was before this button, to compare the rows' places
				D.CanAddRider = function() return false end
				W.Drive.CanBeClicker = D.CanAddRider -- stub: nor the other one
				D.RefreshNow()
				w:advance(1)
				ok(noPill(rowOf(a, EVE)), what .. ": control: no pill")
				eq(with, places(rows), what .. ": no row moved")
				D.CanAddRider, W.Drive.CanBeClicker = can, clicks
				D.RefreshNow()
				-- the small list under the big button draws the same rows, 284 wide and 44 high
				local host = a.env.CreateFrame("Frame", nil, a.env.UIParent)
				host:SetSize(400, 100)
				host:SetPoint("CENTER")
				local m = D.Row(host, 284)
				m:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
				local h0 = m:GetHeight()
				D.PaintRow(m, cust(a, EVE))
				checkRow(m, what .. ", small list")
				eq(m:GetHeight(), h0, what .. ", small list: the row keeps its height")
				if fold then T.clean(w) end
			end
		end)
	end
end
