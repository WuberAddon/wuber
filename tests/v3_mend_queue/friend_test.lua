-- Somebody the driver invited by hand while a rider waited ("came with Dan?") and who stands far away: with nothing else to do the big
-- button offers them, "Add rider" and their name. One click makes them a rider, as the small button on their row does (Wuber/Drive/Plan.lua,
-- DR.FriendAway in Drive/Queue.lua). Nobody is a rider, or asked for gold, without that click.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)
local DAN, EVE = S.DAN, S.EVE

-- Dan waits for his summon as Ana invites Eve by hand
local function both(o)
	local w, d, DR = S.start(o)
	S.join(w, d, DAN)
	w:invite(d, EVE)
	w:advance(5)
	local c = S.row(d, EVE)
	eq(c and c.state, "lead", "control: Eve is no rider yet")
	eq(c and c.cameWith, DAN, "control: she came with Dan")
	return w, d, DR, c
end
-- Dan's ride is over: landed and paid; the click that thanks him takes him out of the group
local function danDone(w, d, DR)
	S.bring(w, d, DAN)
	DR.Do("PAID", DAN, DR.Due(S.row(d, DAN)))
	w:advance(1)
	local before = #w:whispersTo(DAN)
	S.click(d)
	w:advance(2)
	eq(#w:whispersTo(DAN), before + 1, "control: Dan is thanked")
	eq(S.state(d, DAN), nil, "control: Dan is done")
	eq(w:player(DAN).group, nil, "control: and out of the group")
	ok(w:player(EVE).group ~= nil, "control: Eve is still in it")
	w:advance(2)
end
local function told(w, name) return #w:whispersTo(name) end

test("friend far away: with nothing else to do the button offers Add rider and the name, and one click adds them", function()
	local w, d, DR, c = both()
	ok(S.says(d):find("Summon Dan", 1, true), "Dan's summon goes first: " .. S.says(d))
	danDone(w, d, DR)
	local title, sub = S.says(d)
	eq(title, "Add rider · Eve", "what the button says")
	eq(sub, "came with Dan?", "the line under it")
	eq(c.state, "lead", "nobody is a rider without the click")
	eq(told(w, EVE), 0, "nothing said to Eve")
	S.click(d)
	w:advance(1)
	c = S.row(d, EVE)
	eq(c.state, "joined", "a rider with one click")
	eq(c.cameWith, nil, "no friend who came along any more")
	eq(c.price, d.W.Char().price, "for the fare everybody pays")
	eq(S.says(d), "Summon Eve", "the next click summons her")
	S.bring(w, d, EVE)
	eq(S.state(d, EVE), "arrived", "she lands")
	eq(DR.Due(S.row(d, EVE)), d.W.Char().price, "and owes the fare")
	eq(#w.violations, 0, "nothing blocked")
	T.clean(w)
end)

test("friend far away: the tooltip says what the click does", function()
	local w, d, DR = both()
	danDone(w, d, DR)
	S.says(d)
	eq(S.button(d).plan.say, "puts Eve in your queue", "in the words of a click")
	T.clean(w)
end)

test("friend far away: a click that was meant for the words before adds nobody", function()
	local w, d, DR, c = both()
	danDone(w, d, DR)
	DR.customers[S.key(EVE)] = nil
	w:advance(1)
	eq(S.says(d):find("Add rider", 1, true), nil, "control: nobody to add")
	DR.customers[S.key(EVE)] = c
	S.says(d)
	S.click(d)
	eq(c.state, "lead", "the words had only just come")
	w:advance(1)
	S.click(d)
	w:advance(1)
	eq(S.state(d, EVE), "joined", "a click on words that stood there counts")
	T.clean(w)
end)

test("friend beside the driver: the button never offers them, they came to click", function()
	local w, d, DR = both({ near = { [EVE] = true } })
	danDone(w, d, DR)
	w:advance(20)
	eq(S.state(d, EVE), "lead", "control: still the friend's row")
	eq(S.says(d):find("Add rider", 1, true), nil, "not offered: " .. S.says(d))
	T.clean(w)
end)

test("friend far away: not offered while they are offline or dead, once marked as a helper, or while the driver is paused", function()
	local w, d, DR, c = both()
	danDone(w, d, DR)
	eq(S.says(d), "Add rider · Eve", "control: offered")
	local p = w:player(EVE)
	p.online = false
	eq(S.says(d):find("Add rider", 1, true), nil, "offline: " .. S.says(d))
	p.online = true
	p.dead = true
	eq(S.says(d):find("Add rider", 1, true), nil, "dead: " .. S.says(d))
	p.dead = nil
	DR.SetPaused(true)
	eq(S.says(d), "Paused", "paused: the click resumes")
	DR.SetPaused(false)
	eq(S.says(d), "Add rider · Eve", "control: offered again")
	DR.NotRider(c)
	w:advance(1)
	eq(S.says(d):find("Add rider", 1, true), nil, "a helper: " .. S.says(d))
	T.clean(w)
end)
