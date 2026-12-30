-- A raider asks in raid chat and the list of who is not here moves under the mouse: "+" queues the raider it stood beside, or nobody.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P, R = X.P, X.R
local LEAD, CAP, SECOND = "Lea Dorn", T.CAL, T.BEA
local AWAY = { "Raider Ra", "Raider Rb", "Raider Rc" }

-- a raid of ten: a Warlock with assist runs the summons, a second Warlock has Wuber too, three raiders are far away
local function scene(o)
	o = o or {}
	local w = T.newWorld()
	w:addBot(LEAD, { spot = "Blackrock Mountain", class = "WARRIOR" })
	local d = w:addClient(CAP, { spot = "Blackrock Mountain", class = "WARLOCK", shards = 20 })
	d.wide = o.wide or nil
	local e = w:addClient(SECOND, { spot = "Blackrock Mountain", class = "WARLOCK", shards = 20 })
	local names = { LEAD, CAP, SECOND }
	for i = 1, o.size or 7 do
		local n = "Raider R" .. string.char(96 + i)
		w:addBot(n, { spot = i <= (o.away or 3) and "Orgrimmar" or "Blackrock Mountain", class = "WARRIOR" })
		names[#names + 1] = n
	end
	w:group(names)
	if o.assist ~= false then w:setAssist(CAP, true) end
	T.settle(w)
	for _, c in ipairs({ d, e }) do
		c.W.db.coach, c.W.db.sizeAsked = true, true
		c.W.Char().wizard, c.W.Char().frontDoor = true, true
	end
	local s = X.hands({ w = w, d = d, second = e })
	if o.assist ~= false then
		ok(s.DR.SetMode("raid"), "control: raid summons")
		for _, c in ipairs({ d, e }) do
			ok(s.DR.RaidPick(c.player.name, true), "control: picked")
			w:advance(1)
			if c ~= d then ok(c.W.Drive.AnswerOffer(CAP, true) ~= false, "control: says yes") end
			w:advance(2)
		end
	end
	if o.run then ok(s.DR.SetOpen(true), "control: started") w:advance(2) end
	X.width(d, o.wide)
	T.openDrive(d)
	s.UI.ShowDrive("console")
	w:advance(1.5)
	return s
end
local function queue(c)
	local out = {}
	for _, x in ipairs(c.W.Drive.RaidQueue()) do out[#out + 1] = x.name end
	return table.concat(out, ", ")
end
local function publicNothing(s)
	eq(s:posts(), 0, "public lines")
	s:done()
end

-- the list of who is not here, opened where it folds -> the "+" beside each raider, from the top down
local function plus(s)
	local head = s.d:findText("^Not here %(%d+%)$")[1]
	ok(head, "the header of who is not here")
	local out = {}
	local function find()
		out = {}
		for _, f in ipairs(s.d.widgets) do
			local st = H.state[f]
			if st.otype == "FontString" and st.text == "+" and H.visible(f) then out[#out + 1] = st.parent end
		end
		table.sort(out, function(a, b) return H.rect(a).b > H.rect(b).b end)
		return out
	end
	if #find() == 0 then
		if type(head) == "table" and H.state[head] and H.state[head].otype == "FontString" then head = H.state[head].parent end
		ok(s.d:scrollIntoView(head), "the header of who is not here can be reached")
		s.w:advance(0.6)
		-- (a header under the page's edge is not drawn; the words "Not here (3) below" stand there instead, and a click on them scrolls to it)
		for _ = 1, 3 do
			local cue = s.d:findText("^Not here %(%d+%) below$")[1] or s.d:findText("more below")[1]
			if cue then s.d:clickOn(cue) s.w:advance(1) end
			if #find() == 0 then s.d:clickOn(head) s.w:advance(1) end
			for _ = 1, 8 do
				if #find() > 0 then return out end
				local r = H.rect(s:slot())
				s.d:wheel(r.l + r.w / 2, r.b - 150, -1)
				s.w:advance(0.3)
			end
		end
	end
	return out
end


for _, view in ipairs({ { "narrow" }, { "wide", wide = true } }) do
	test("v3 console raid plus: somebody asks in raid chat 0.1 s before a click on a \"+\": the click queues who stood there, or nobody, " .. view[1], function()
		local s = scene({ run = true, size = 9, away = 9, wide = view.wide })
		s.w:groupSay("Raider Ri", "123") s.w:advance(1)
		s:redraw(1)
		local bad = {}
		for at = 1, 4 do
			local b = plus(s)[at]
			ok(b and s.d:scrollIntoView(b), "the + can be reached")
			s.w:advance(0.8)
			local want
			for _, f in ipairs(s.d.widgets) do
				local st = H.state[f]
				if f.add == b or (type(b.wuberOffer) == "table") then want = b.wuberOffer and b.wuberOffer.arg and b.wuberOffer.arg.name end
			end
			local x, y = s:middle(b)
			local had = {}
			for _, r in ipairs(s.DR.RaidQueue()) do had[r.name] = true end
			local asker = "Raider R" .. string.char(105 - at) -- (h, g, f, e: they stand under the one clicked)
			s.w:groupSay(asker, "123")
			had[asker] = true
			s.w:advance(0.1)
			s.D.RefreshNow()
			s.w:advance(0.1)
			s.d:clickAt(x, y)
			s.w:advance(1)
			for _, r in ipairs(s.DR.RaidQueue()) do
				if not had[r.name] and r.name ~= want then bad[#bad + 1] = ("aimed at %s, queued %s"):format(tostring(want), r.name) end
			end
			s:redraw(1)
		end
		eq(table.concat(bad, "; "), "", "queued without having asked")
	end)
end

test("v3 console raid plus: more raiders than rows: the line that says so is never read through the button over the page's edge", function()
	local s = scene({ run = true, size = 25, away = 25 })
	for i = 1, 14 do s.w:groupSay("Raider R" .. string.char(96 + i), "123") s.w:advance(0.5) end
	s:redraw(1)
	local v = s.D.ui.console
	local hidden, read, bad = 0, 0, 0
	for _ = 1, 12 do
		local cue = s.d:findText("below")[1]
		if v.more:IsShown() then
			local under = cue and v.more:GetBottom() < cue:GetTop()
			if v.more:GetAlpha() == 0 then hidden = hidden + 1 else read = read + 1 end
			if under and v.more:GetAlpha() > 0 then bad = bad + 1 end
			if not cue then eq(v.more:GetAlpha(), 1, "no button: the line is read") end
		end
		v.scroll:ScrollTo((v.scroll.offset or 0) + 60, true)
		s.w:advance(0.6)
	end
	ok(hidden > 0 and read > 0, ("control: under the button %d times, clear of it %d times"):format(hidden, read))
	eq(bad, 0, "read through the button")
	s:done()
end)
