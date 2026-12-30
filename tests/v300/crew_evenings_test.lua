-- 3.0.0: random evenings of one player with two or three Warlocks: any crews saved before, one server or two, a party or a raid, a
-- /reload in any window at any moment, the question answered on the card or on the page. After one click on the setup, each second:
-- who counts as linked has said so in their own window, and a question that waits is on the screen or a row on the page. At the end all
-- are one crew and stay it, and in two rides whoever clicks first casts, and nobody else is offered that rider any more.
-- WUBER_EVENINGS=200 plays more of them (default 8), WUBER_EVENING=17 that one alone. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local NAMES = { "Ana Smith", "Bea Jones", "Cal Brown" }
local A, OLD = NAMES[1], "Old Captain"
local EVENINGS = tonumber(os.getenv("WUBER_EVENINGS") or "") or 8
local ONE = tonumber(os.getenv("WUBER_EVENING") or "")

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function captain(c) return c.W.Drive.char().captain end
local function texts(c)
	local out = {}
	for _, s in ipairs(c:visibleTexts()) do out[#out + 1] = type(s) == "table" and s:GetText() or tostring(s) end
	return "|" .. table.concat(out, "|") .. "|"
end
local function card(c)
	local f = rawget(c.env, "WuberCrewOffer")
	return f and f:IsVisible() and (f:GetAlpha() or 1) > 0.5 and f or nil
end
-- (own numbers: math.random gives others on the hosted machines)
local function dice(seed)
	local x = seed * 7919 + 17
	return function(n) x = (x * 16807) % 2147483647 return x % n + 1 end
end

-- what a window remembers: nothing, a crew of its own, somebody's old crew, the crew of another of the three
local function remembers(roll, names, i)
	local others = {}
	for j, n in ipairs(names) do if j ~= i then others[#others + 1] = { name = n, role = "lock", app = roll(5) > 1 } end end
	local kind, ch = roll(5), { wizard = true, price = 10000 }
	if kind == 2 then ch.crew = others
	elseif kind == 3 then ch.captain, ch.crew = OLD, { { name = OLD, role = "lock", app = true } }
	elseif kind == 4 then ch.captain, ch.crew = others[roll(#others)].name, others
	elseif kind == 5 then ch.crew = { { name = OLD, role = "lock", app = true }, others[1] } end
	return ch, ({ "nothing", "own crew", "old crew", "a crew of the three", "old crew of its own" })[kind]
end

local function evening(seed)
	local roll, story = dice(seed), {}
	local function tell(...) story[#story + 1] = string.format(...) end
	local names = { NAMES[1], NAMES[2], roll(3) > 1 and NAMES[3] or nil }
	local w = H.NewWorld({ latency = 0.1 })
	w.helperEvents = false
	local cs, group = {}, {}
	for i, n in ipairs(names) do
		local ch, was = remembers(roll, names, i)
		local db = { coach = true, chars = { [key(n)] = ch } }
		if i > 1 and roll(4) == 1 then db.drive = { blocklist = { [key(A)] = { reason = "you left without paying last time (1g)", at = os.time(), name = A } } } was = was .. ", blocked by Wuber" end
		local copy = roll(3) == 1 and "other" or nil
		cs[i] = w:addClient(n, { spot = "Undercity", class = "WARLOCK", shards = 20, crewRule = true, youDecide = true, saved = { Wuber = db }, channelCopy = copy })
		group[i] = n
		tell("%s: %s%s", n, was, copy and ", the other server" or "")
	end
	local raid = roll(2) == 1
	for i = 1, raid and 5 or 5 - #names - 1 do local n = "Pat " .. ({ "One", "Two", "Three", "Four", "Five" })[i] w:addBot(n, { spot = "Undercity", class = "ROGUE" }) group[#group + 1] = n end
	w:group(group)
	tell(raid and "raid" or "party")
	w:advance(8)
	local function fail(why) error(("evening %d: %s\n  %s"):format(seed, why, table.concat(story, "\n  ")), 0) end
	local function reload(i, when)
		cs[i] = w:reload(cs[i], { gap = 1 + roll(4) })
		tell("%s: /reload %s", names[i], when)
	end
	local function drivePage(c)
		if not c.W.UI.IsShown() then c.W.UI.Toggle(true) w:advance(1) end
		c.W.UI.SelectTab("Drive") w:advance(1)
	end

	if roll(4) == 1 then reload(roll(#names), "before anything") w:advance(6) end
	-- one click on the setup
	drivePage(cs[1])
	cs[1].W.UI.ShowDrive("wizard") w:advance(1)
	if captain(cs[1]) ~= "" then cs[1].W.Drive.LeaveCrew() w:advance(1) tell("%s leaves the old crew", A) cs[1].W.UI.ShowDrive("wizard") w:advance(1) end
	-- (3.0.0: another window's question comes before the setup; Ana wants a crew of her own tonight)
	if texts(cs[1]):find("|No thanks|", 1, true) then cs[1]:clickText("No thanks") tell("%s says no to a crew", A) w:advance(1) cs[1].W.UI.ShowDrive("wizard") w:advance(1) end
	-- (in a raid the one button is "Raid summons": it takes along and asks whom Ana knows. Everybody else has a button of their own)
	for _ = 1, 6 do
		local wiz = cs[1].W.Driver.ui.subs.wizard
		if texts(cs[1]):find("|Start|", 1, true) then cs[1]:clickText("Start") tell("%s clicks Start", A) break end
		local now, own = {}, nil
		for _, row in ipairs(wiz.people.list) do if row:IsShown() then now[row.person.key] = row end end
		for i = 2, #names do
			local row, k = now[key(names[i])], key(names[i])
			if not row then fail(names[i] .. " is not on the setup") end
			if row.btn and row.btn:IsVisible() then own = own or row
			elseif not cs[1].W.Drive.CrewEntry(k) and not table.concat(wiz.data.keys, ","):find(k, 1, true) then
				fail(names[i] .. " stands there without a button: " .. tostring(row.sub:GetText()))
			end
		end
		-- (two Warlocks and no third to click: one of the others in the raid)
		local pat = now[key("Pat One")]
		if not own and #names == 2 and pat and pat.btn and pat.btn:IsVisible() then own = pat end
		if own then
			tell("%s clicks %s at %s", A, tostring(own.btn.label:GetText()), own.person.key)
			cs[1]:clickOn(own.btn) w:advance(1.5)
		else
			if wiz.data.main.act ~= "raid" then fail("the setup's button is " .. tostring(wiz.data.main.label)) end
			cs[1]:clickOn(wiz.main) w:advance(1)
			cs[1].W.Drive.SetMode("sell") w:advance(0.5)
			tell("%s clicks Raid summons, and sells again", A)
			break
		end
	end

	local answerAt, reloadAt = {}, {}
	for i = 2, #names do answerAt[i] = 3 + roll(25) end
	for i = 1, #names do if roll(3) == 1 then reloadAt[i] = roll(40) end end
	local onPage = {}
	for i = 2, #names do onPage[i] = roll(3) == 1 end
	local all
	for s = 1, 150 do
		w:advance(1)
		for i = 1, #names do if reloadAt[i] == s then reload(i, "after " .. s .. " s") end end
		local a = cs[1]
		all = captain(a) == ""
		for i = 2, #names do
			local c, k = cs[i], key(names[i])
			local entry = a.W.Drive.CrewEntry(k)
			local linked = entry ~= nil and entry.app ~= false and not a.W.Drive.Unlinked(k)
			if linked and captain(c) ~= A then fail(("after %d s %s counts as linked, and their own window says '%s'"):format(s, names[i], captain(c))) end
			all = all and linked
			if s >= answerAt[i] and captain(c) ~= A and next(c.W.Drive.pendingOffers or {}) then
				local f = card(c)
				if f and not onPage[i] then w:advance(0.6) if f:IsVisible() then c:clickOn(f.yes) tell("%s: Yes on the card after %d s", names[i], s) end
				elseif not f then
					drivePage(c)
					-- (the page may bring the card back; else the question is a row there)
					if card(c) then w:advance(0.6) c:clickOn(card(c).yes) tell("%s: Yes on the card after %d s", names[i], s)
					elseif c.W.Drive.pendingOffers[key(A)] then
						if not texts(c):find("Join Ana Smith's summoning crew?", 1, true) and not texts(c):find("blocked list", 1, true) then fail(names[i] .. " is asked, and neither the card nor the page says so") end
						c:clickText("Yes") tell("%s: Yes on the page after %d s", names[i], s)
					end
				elseif s >= answerAt[i] + 12 then onPage[i] = false end
			end
		end
		if all and s > 45 then break end
		-- (somebody was not asked, or did not hear it: the player clicks "Ask again")
		if not all and s % 40 == 0 then a.W.Drive.AskUnlinked() tell("%s: Ask again after %d s", A, s) end
	end
	local function oneCrew(when)
		if captain(cs[1]) ~= "" then fail(when .. ": " .. A .. " is in the crew of " .. captain(cs[1])) end
		for i = 2, #names do
			if captain(cs[i]) ~= A then fail(("%s: %s's window says '%s'"):format(when, names[i], captain(cs[i]))) end
			if cs[1].W.Drive.Unlinked(key(names[i])) then fail(when .. ": " .. names[i] .. " is not linked") end
		end
	end
	oneCrew("after the questions")
	w:advance(45)
	oneCrew("a while later")

	-- two rides, each cast by whoever clicks first
	if not cs[1].W.Drive.IsOpen() then cs[1].W.Drive.SetOpen(true) w:advance(2) end
	for ride = 1, 2 do
		local rider = ({ "Fay Miller", "Gus Hill" })[ride]
		w:addBot(rider, { spot = "Orgrimmar", class = "PRIEST", money = 500000 })
		w:join(w:player(A), w:player(rider))
		w:advance(5)
		local want, first = "Summon " .. rider:match("^%a+"), roll(#names)
		local function title(i) cs[i].W.Drive.Button.Refresh() return cs[i].W.Drive.Plan().title end
		for i = 1, #names do if title(i) ~= want then fail(("ride %d: %s's button says '%s'"):format(ride, names[i], title(i))) end end
		local up
		for _ = 1, 8 do
			local b = cs[first].env.WuberDriveButton
			if b and H.visible(b) then cs[first]:clickOn(b) end
			w:advance(0.8)
			up = w.rituals and w.rituals[names[first]]
			if up then break end
		end
		if not up then fail(("ride %d: %s clicks and nothing is cast"):format(ride, names[first])) end
		tell("ride %d: %s casts", ride, names[first])
		w:advance(1)
		local function offered(when) for i = 1, #names do if i ~= first and title(i) == want then fail(("ride %d, %s: %s is offered the same rider"):format(ride, when, names[i])) end end end
		offered("the portal is up")
		local n = 0
		for i = 1, #names do if i ~= first then w:clickPortal(cs[i]) n = n + 1 w:advance(0.4) end end
		if n < 2 then w:clickPortal("Pat One") end
		w:advance(1.5)
		local p = w:player(rider)
		if p.pendingSummon then w:answerSummon(rider, true) end
		w:advance(4)
		offered("landed")
		local back = roll(#names)
		if back ~= first then reload(back, "after the landing of ride " .. ride) w:advance(6) offered("landed, after a /reload") end
		if w:openTrade(p, cs[first]) then
			w:advance(1) w:typeTradeMoney(p, 1, 0, 0) w:advance(0.5) w:tradeAccept(p) w:advance(0.5)
			if cs[first].player.trade then w:tradeAccept(cs[first]) end
		end
		w:advance(5)
		offered("paid")
		if p.group then w:leave(rider) end
		w:advance(3)
		offered("gone")
	end
	oneCrew("at the end of the evening")
	T.clean(w)
end

for seed = ONE or 1, ONE or EVENINGS do
	test("crew evenings: one player's Warlocks, whatever they remember, random evening " .. seed, function() evening(seed) end)
end
