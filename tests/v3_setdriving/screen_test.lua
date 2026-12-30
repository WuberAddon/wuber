-- Settings > Driving on the screen, as a driver uses it: real clicks at what is in view.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function open(opts)
	opts = opts or {}
	local w = T.newWorld()
	local c = T.driver(w, T.BOB, opts.client)
	T.settle(w)
	c.W.db.coach = true
	if opts.before then opts.before(c) end
	c.W.SetAdvanced(opts.advanced ~= false)
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings("driving")
	w:advance(1)
	return w, c, c.W.UI.settings, c.W.Mod("UI.Settings.Rows"), c.W.Mod("UI.Settings.Pages")
end
local function press(w, c, b)
	ok(c:scrollIntoView(b, 200), "in view")
	c:clickOn(b)
	w:advance(0.5)
end
local function subOf(b) return b.row.desc:GetText() end

test("setdriving screen: every control of both pages can be scrolled to, from the top down and back up", function()
	local w, c, st, Rows, Pages = open()
	local list = {}
	for _, arg in ipairs({ "driving", "drivingAdv" }) do
		for _, box in ipairs(Rows.Shown(arg, Pages).order) do
			ok(box:IsShown() and #box.rows > 0, box.id .. " has rows")
			for _, r in ipairs(box.rows) do list[#list + 1] = r end
		end
	end
	ok(#list >= 50, "rows: " .. #list)
	local controls = 0
	for i = 1, #list * 2 do
		local r = list[i <= #list and i or #list * 2 + 1 - i]
		for _, k in ipairs({ r.switch or r.button or r.part, r.extra }) do
			if H.visible(k) and H.rect(k).h < 300 then
				controls = controls + 1
				ok(c:scrollIntoView(k, 200) and c:onScreen(k), r.id .. ": comes into view")
			end
		end
	end
	ok(controls >= 100, "controls seen: " .. controls)
	T.clean(w)
end)

test("setdriving screen: nothing is cut and nothing stands over anything, folded and wide, in English, German and Russian", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w, c, st, Rows, Pages = open({ client = { locale = loc } })
		for _, wide in ipairs({ false, true }) do
			c.wide = wide
			c.W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
			c.W.UI.Fold.Apply()
			w:advance(1)
			for _, arg in ipairs({ "driving", "drivingAdv" }) do
				local p, last = Rows.Shown(arg, Pages), nil
				for _, box in ipairs(p.order) do
					if last then ok(last - box:GetTop() >= 24 - 0.01, loc .. " " .. box.id .. ": air over the card") end
					last = box:GetBottom()
					local under = box:GetTop()
					for _, r in ipairs(box.rows) do
						local at = loc .. (wide and " wide " or " ") .. r.id
						ok(r:GetTop() <= under + 0.5, at .. " stands under the row before it")
						under = r:GetBottom()
						-- (the fake game counts Cyrillic letters twice without real letter widths: the gallery judges the other languages' words)
						if loc == "enUS" then
							ok(not r.title:IsTruncated(), at .. ": the title is whole")
							ok(r.subText == "" or not r.sub:IsTruncated(), at .. ": its line is whole")
						end
						local right = r.switch or r.button or (r.rightFrame ~= nil and r.rightFrame) or nil
						if right and right:IsShown() and not r.under then
							ok(H.rect(right).l >= H.rect(r.title).l + H.rect(r.title).w - 0.5, at .. ": the control is beside the title")
						end
						for _, k in ipairs({ r.part, r.extra }) do
							if H.visible(k) then
								local k1, r1 = H.rect(k), H.rect(r)
								ok(k1.l >= r1.l and k1.l + k1.w <= r1.l + r1.w + 0.5 and k1.b >= r1.b - 0.5, at .. ": its control is inside the row")
							end
						end
						if r.part and r.extra and H.visible(r.extra) then
							local a, b = H.rect(r.part), H.rect(r.extra)
							ok(a.l + a.w <= b.l + 0.5 or b.b + b.h <= a.b + 0.5, at .. ": its button is beside or under the rest")
						end
					end
					ok(under >= box:GetBottom() - 0.5, loc .. " " .. box.id .. ": all inside the card")
				end
			end
		end
		T.clean(w)
	end
end)

test("setdriving screen: a click on a badge picks it, names it and rings it; None takes it off", function()
	local w, c, st = open()
	local star, none
	for _, b in ipairs(st.badges) do
		if b.id == "star" then star = b elseif b.id == "" then none = b end
	end
	press(w, c, star)
	eq(c.W.Char().badge, "star") eq(st.badgeName:GetText(), "Star") ok(star.chosen and star.ring:IsShown() and not none.ring:IsShown(), "only Star is ringed")
	press(w, c, none)
	eq(c.W.Char().badge, "") eq(st.badgeName:GetText(), "None")
	T.clean(w)
end)

test("setdriving screen: Set waits for a key and says which it is; a fight ends the waiting; Clear takes it away", function()
	local w, c, st = open()
	local set, clear = st.controls["drive.key"], nil
	for _, ch in ipairs({ st.keyRow:GetChildren() }) do if ch.label and ch.label:GetText() == "Clear" then clear = ch end end
	eq(subOf(set), "None set")
	press(w, c, set)
	eq(set.label:GetText(), "Press...")
	c:fire("PLAYER_REGEN_DISABLED")
	eq(set.label:GetText(), "Set", "a fight starts: the keyboard is the game's again")
	c:fire("PLAYER_REGEN_ENABLED")
	w:advance(0.5)
	press(w, c, set)
	local cap
	for _, ch in ipairs({ st.keyRow:GetChildren() }) do if ch:GetScript("OnKeyDown") then cap = ch end end
	cap:GetScript("OnKeyDown")(cap, "F7")
	w:advance(0.5)
	eq(c.W.db.drive.button.key, "F7") eq(subOf(set), "On F7") eq(set.label:GetText(), "Set")
	press(w, c, clear)
	eq(c.W.db.drive.button.key, nil) eq(subOf(set), "None set")
	T.clean(w)
end)

test("setdriving screen: Reset my earnings asks first; the question goes with the page, and only its own Reset resets", function()
	local w, c, st, Rows, Pages = open()
	local resets, real = 0, c.W.Drive.ResetEarnings
	c.W.Drive.ResetEarnings = function() resets = resets + 1 return real() end
	local b, q = st.controls["drive.resetEarnings"], st.resetEarningsConfirm
	local page = Rows.Shown("driving", Pages)
	local tall = page.height
	press(w, c, b)
	ok(q:IsShown() and not b:IsShown(), "the question stands, the first button is gone")
	ok(c:onScreen(st.resetEarningsYes) and c:onScreen(st.resetEarningsCancel) and page.height > tall, "whole and in view")
	c:clickOn(st.resetEarningsCancel)
	w:advance(0.5)
	ok(not q:IsShown() and b:IsShown(), "Cancel closes it")
	eq(page.height, tall, "and the page closes up")
	press(w, c, b)
	c.W.UI.CloseSettings()
	w:advance(1)
	c.W.UI.OpenSettings("driving")
	w:advance(1)
	ok(not q:IsShown(), "it doesn't wait for you when you come back")
	eq(resets, 0, "nothing was reset so far")
	press(w, c, b)
	c:clickOn(st.resetEarningsYes)
	w:advance(0.5)
	eq(resets, 1) ok(not q:IsShown(), "done")
	T.clean(w)
end)

test("setdriving screen: a note with a web address is not saved, and says why until a good one is", function()
	local w, c, st = open()
	local f = st.controls.driverNote
	local function typed(text)
		c:scrollIntoView(f)
		c:clickOn(f.edit)
		f.edit:SetText(text)
		f.edit:GetScript("OnEnterPressed")(f.edit)
		f.edit:ClearFocus()
		w:advance(0.5)
	end
	typed("Fast rides")
	eq(c.W.Char().driverNote, "Fast rides")
	ok(not f.stat:IsShown(), "nothing to say")
	typed("buy at www.cheap.com")
	eq(c.W.Char().driverNote, "Fast rides", "the note before stays")
	ok(f.stat:IsShown() and f.stat:GetText():find("Not saved", 1, true), "it says so: " .. tostring(f.stat:GetText()))
	typed("Back at nine")
	eq(c.W.Char().driverNote, "Back at nine") ok(not f.stat:IsShown(), "and stops saying it")
	T.clean(w)
end)

test("setdriving screen: the lowest price waits for no switch, and says Wuber's lowest fare", function()
	local w, c, st = open()
	local low = st.controls["drive.lowestPrice"]
	eq(st.controls["drive.skipLowOffers"], nil, "one row for it (3.0.0)")
	ok(not low.disabled) eq(subOf(low), "Empty: lower offers are skipped.")
	eq(low.row.note:GetText(), "Wuber's lowest fare is 1g, except during WUBER HOUR.")
	c:scrollIntoView(low)
	c:clickOn(low.edit)
	low.edit:SetText("horse")
	low.edit:GetScript("OnEnterPressed")(low.edit)
	low.edit:ClearFocus()
	w:advance(0.5)
	eq(c.W.Char().lowestPrice, nil, "no price: nothing is saved") ok(subOf(low):find("isn't a price", 1, true), "and it says so")
	T.clean(w)
end)

test("setdriving screen: the line tester answers for both kinds of line and sends nothing", function()
	local w, c, st = open()
	c.W.Drive.SetOpen(true)
	w:advance(1)
	local seg, f = st.controls["drive.lineTestSource"], st.controls["drive.lineTest"]
	local sent = #w.whispers
	c:scrollIntoView(f)
	c:clickOn(f.edit)
	f.edit:SetText("lf summon paying 5g")
	f.edit:GetScript("OnEnterPressed")(f.edit)
	f.edit:ClearFocus()
	w:advance(0.5)
	ok(st.lineTestShown:find("^Would "), "an answer: " .. st.lineTestShown)
	press(w, c, seg.buttons[2])
	eq(seg.value, "whisper") ok(st.lineTestShown:find("^Would "), "and for a whisper: " .. st.lineTestShown)
	eq(#w.whispers, sent, "nothing was sent")
	T.clean(w)
end)

test("setdriving screen: My own window is found by its plain words and opens the Crew page, where each member has the switch", function()
	local w, c, st = open({ before = function(c)
		c.W.Drive.char().crew = { { name = "Bea", role = "lock", app = true }, { name = "Cal", role = "lock", app = true } }
	end })
	for _, words in ipairs({ "account", "multibox", "alt", "my own window" }) do
		local hit = false
		for _, m in ipairs(c.W.Mod("UI.Settings.Find").match(words)) do hit = hit or m.label == "My own window" end
		ok(hit, "found by \"" .. words .. "\"")
	end
	press(w, c, st.controls.ownWindow)
	w:advance(1)
	eq(c.W.Driver.sub, "crew", "the Drive tab's Crew page")
	ok(#c:findText("Bea", true, true) > 0 and #c:findText("My own window", true, true) > 0, "with the crew and the switch")
	T.clean(w)
end)

test("setdriving screen: Who summons? is there while the driver chooses, and opens the list on the Drive tab", function()
	local w, c, st = open()
	eq(st.controls.whoSummons and st.controls.whoSummons:IsVisible() or false, false, "not there by itself")
	press(w, c, st.controls["drive.chooseCaster"])
	w:advance(0.5)
	press(w, c, st.controls.whoSummons)
	w:advance(1)
	local v = c.W.Mod("UI.Driver.Wizard").view
	ok(v and v.frame:IsVisible(), "the page is there") eq(v.step, 3, "on the list")
	ok(#c:findText("Who summons?", true, true) > 0, "with its title")
	T.clean(w)
end)

test("setdriving screen: in somebody else's crew the captain's settings stand and can't be changed here", function()
	local w, c, st = open({ before = function(c) c.W.Drive.IsCaptain = function() return false end end })
	local kick, pass = st.controls["drive.kickAfter"], st.controls["drive.showPass"]
	local was = kick.value
	eq(subOf(kick), "Follows your driver's setting.") eq(subOf(pass), "Follows your driver's setting.")
	c:scrollIntoView(kick)
	for _, b in ipairs(kick.buttons) do c:clickOn(b) w:advance(0.3) eq(kick.value, was, "it goes back") end
	eq(c.W.Drive.opts().kickNow or false, was == "now")
	local on = pass.on
	press(w, c, pass)
	eq(pass.on, on) ok(pass.inactive, "greyed")
	T.clean(w)
end)

test("setdriving screen: changed somewhere else, the page shows it at once", function()
	local w, c, st = open()
	c.W.Drive.SetOpt("autoReply", false)
	c.W.Fire("SETTINGS", "drive.autoReply")
	eq(st.controls["drive.autoReply"].on, false) ok(st.controls["drive.answerPortals"].inactive, "and what needs it is off")
	c.W.Drive.char().crew = { { name = "Bea", role = "lock" }, { name = "Cal", role = "lock" } }
	c.W.Fire("DRIVE_CREW")
	ok(not st.controls["drive.crewOnCall"].inactive, "two crew members: it can be switched")
	T.clean(w)
end)
