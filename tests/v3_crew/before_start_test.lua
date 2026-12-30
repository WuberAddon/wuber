-- Version 3, the crew setup: what stands in the way of the first ride is said before "Start", and a driver's question comes before it.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local TWO = { "Eve Moss", "Finn Oakley" }
local EVE, FINN = "eve moss", "finn oakley"
local READY = "1g to Orgrimmar\nWuber invites and whispers riders for you."

local function driver(o)
	o = o or {}
	o.group = o.group or TWO
	local w, a, W, DR = C.driver(o)
	W.SetAdvanced(false)
	return w, a, W, DR, function() return C.data(a, C.wizardMod(a), { page = C.wizardMod(a).page }) end
end
local function subs(d)
	local out = {}
	for i, it in ipairs(d.people) do out[i] = it.title .. ": " .. it.sub end
	return T.list(out, "; ")
end

test("v3 before Start: nothing in the way: ready, and the price stands there", function()
	local w, _, _, DR, page = driver()
	local d = page()
	eq(d.head, "You're ready to drive!") eq(d.text, READY) eq(d.main.label, "Start") eq(d.main.off, nil)
	T.clean(w)
end)

test("v3 before Start: a friend leads the group: Start rests, and the page says who has to do what", function()
	local w, a, W, DR, page = driver()
	w:group({ "Eve Moss", T.ANITA, "Finn Oakley" })
	w:advance(3)
	local d = page()
	eq(d.head, "Riders can't see you")
	eq(d.text, "Eve Moss leads the group: only the leader can invite. Ask Eve Moss to make you leader.")
	eq(d.main.label, "Start") eq(d.main.off, d.text, "a click on it says why")
	-- a leader with Wuber is asked for the lead by Start itself
	DR.apps[EVE] = true
	d = page()
	eq(d.main.off, nil) eq(d.head, "You're ready to drive!")
	DR.apps[EVE] = nil
	w:group({ T.ANITA, "Eve Moss", "Finn Oakley" })
	w:advance(3)
	eq(page().head, "You're ready to drive!", "and the lead back: as before")
	T.clean(w)
end)

test("v3 before Start: friends who are far away are not counted as clickers here, but lock nobody out", function()
	local w, _, _, DR, page = driver()
	local near = { [EVE] = true, [FINN] = true }
	local function of(unit) for k, u in pairs(DR.units) do if u == unit then return k end end end
	DR.Visible = function(unit) return near[of(unit)] == true end -- stub: what the game sees
	DR.SameMap = function(unit) return near[of(unit)] == true end
	near[FINN] = nil
	local d = page()
	eq(d.head, "You need 1 clicker") eq(d.portal.dots, 1, "one dot") ok(subs(d):find("Finn Oakley: Not here", 1, true), subs(d)) ok(not subs(d):find("Eve Moss: Not here", 1, true), subs(d))
	eq(d.main.label, "Start") eq(d.main.off, nil, "the game may be wrong about it")
	near[EVE] = nil
	eq(page().head, "You need 2 clickers")
	T.clean(w)
end)

test("v3 before Start: the only Warlock has no Soul Shards: said before the first rider, not after", function()
	local w, _, _, DR, page = driver()
	DR.Shards = function() return 0 end
	local d = page()
	eq(d.head, "No Soul Shards on this Warlock") eq(d.text, "Drain Soul a mob as it dies to make more.") eq(d.main.off, nil)
	T.clean(w)
	w, _, _, DR, page = driver({ group = { "Bea Jones", "Eve Moss" }, classes = { ["Bea Jones"] = "WARLOCK" } })
	DR.Shards = function() return 0 end
	eq(page().head, "You're ready to drive!", "a second Warlock may have some")
	T.clean(w)
end)

test("v3 before Start: somebody in the group asks me into their crew: only the question, until it is answered", function()
	local w, _, W, DR, page = driver()
	eq(page().main.label, "Start")
	DR.pendingOffers[EVE] = { name = "Eve Moss", service = "sell", role = "helper", at = 1 }
	local d = page()
	ok(d.main.label ~= "Start", "no Start beside the question, but " .. d.main.label)
	ok((d.head .. " " .. (d.text or "")):find("Eve", 1, true), "it says whose crew: " .. d.head)
	DR.pendingOffers[EVE] = nil
	eq(page().main.label, "Start", "answered: Start is back")
	DR.pendingOffers["zed far"] = { name = "Zed Far", service = "sell", role = "helper", at = 1 }
	eq(page().main.label, "Start", "a stranger's whisper hides nothing")
	T.clean(w)
end)
