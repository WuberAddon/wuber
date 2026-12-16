-- lab/WuberLab/Auto270.lua and the Auto check's resume after a /reload. The checks run here against whatever Wuber this is:
-- a part that is there must pass, a part that is not must be "skip"; nothing is ever sent.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/Auto270.lua") then
	test("lab look270: Auto270.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function setup()
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, faction = "Horde",
		addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	c.W.UI.Toggle(true)
	w:advance(2)
	return w, c, c.ns.WuberLab
end

local function watchSends(w, c)
	local n, chat = #w.addonLog, 0
	c.env.SendChatMessage = function() chat = chat + 1 end
	return function()
		eq(#w.addonLog, n, "no addon message")
		eq(chat, 0, "no chat")
	end
end

local function finish(w, L, limit)
	for _ = 1, limit or 4000 do
		if not L.AutoRunning() then return end
		w:advance(1)
	end
	ok(false, "the Auto check did not end")
end

local IDS = { "a270_stow_factions", "a270_stow_shelf", "a270_stow_lift", "a270_stow_address", "a270_stow_eyes", "a270_settings",
	"a270_flightmap", "a270_oops", "a270_remember_tip", "a270_not_built" }

local function look(c) return (c.env.WuberLabDB.look270 or {})["Anita Lift"] or {} end

test("lab look270: the screens are there, before the one that leaves a ride under way", function()
	local _, _, L = setup()
	local at = {}
	for i, s in ipairs(L.AUTO_SCREENS) do at[s.id] = i end
	for _, id in ipairs(IDS) do
		ok(at[id], "screen " .. id)
		if at.pay_part then ok(at[id] < at.pay_part, id .. " before pay_part") end
	end
end)

test("lab look270: each check writes a named line with its value; nothing fails, nothing is sent, everything is put back", function()
	local w, c, L = setup()
	local db = c.W.db
	local stowOff, easy, card, list, tipPct = db.stowOff, db.stowEasy, db.flightMapCard, db.stow, db.tipPct
	local fly = c.W.Char().fly
	local nothingSent = watchSends(w, c)
	ok(L.AutoStart({ words = IDS, exact = true }), "started")
	finish(w, L)
	local r = look(c)
	local failed = {}
	for name, e in pairs(r) do
		if e.status == "fail" then failed[#failed + 1] = name .. ": " .. e.value end
		ok(type(e.value) == "string" and e.value ~= "" and e.taintLog and e.blocked == 0, "a value and the taint state: " .. name)
	end
	table.sort(failed)
	eq(table.concat(failed, "\n"), "", "no check fails on this Wuber")
	ok(r.time_is_gold and r.languages and r.crew_offer_summary, "the parts with no check say so")
	-- what this Wuber has must have been really checked
	local has = c.W.Stow and {
		"stow_faction_safe_H", "stow_faction_safe_A", "stow_shelf", "stow_lift_eases", "stow_lift_finishes", "stow_lift_in_list",
		"stow_address_eases", "stow_address_hint", "stow_address_finishes", "stow_address_in_list", "stow_eyes",
		"settings_stowaways", "settings_easy_pickups" } or {}
	for _, name in ipairs(has) do eq(r[name] and r[name].status, "pass", name .. ": " .. tostring(r[name] and r[name].value)) end
	if c.W.UI.FlightMap then
		eq(r.fm_page_list and r.fm_page_list.status, "pass", "flight map page")
		eq(r.settings_flight_map_card and r.settings_flight_map_card.status, "pass", "flight map switch")
	end
	if c.W.Drive and c.W.Drive.OopsPortal then eq(r.oops_hold and r.oops_hold.status, "pass", "oops hold") end
	eq(r.pay_remember_tip and r.pay_remember_tip.status, "pass", "pay remember tip: " .. tostring(r.pay_remember_tip and r.pay_remember_tip.value))
	if not c.W.Stow then
		eq(r.a270_stow_shelf and r.a270_stow_shelf.status, "skip", "no Stowaways: skip")
		eq(r.a270_stow_lift and r.a270_stow_lift.status, "skip")
	end
	eq(db.stowOff, stowOff) eq(db.stowEasy, easy) eq(db.flightMapCard, card) eq(db.tipPct, tipPct, "tipPct restored")
	eq(db.stow, list, "the Passenger list as it was")
	eq(c.W.Char().fly == nil, fly == nil, "the flight paths as they were")
	nothingSent()
	clean(w)
end)

test("lab look270: a flight map the player opens is compared with what Wuber saved", function()
	local w, c, L = setup()
	L.db.taxi = L.db.taxi or {}
	local open = { at = L.Epoch() - 10, nodes = { { slot = 1, name = "Orgrimmar, Durotar", type = "CURRENT", id = 23 } }, compare = { missing = {} } }
	L.db.taxi[L.me] = { opens = { open }, paths = {} }
	w:advance(3)
	local r = look(c)
	ok(r.fm_needed, "a line for the open map")
	eq(r.fm_needed.status, c.W.FlightKnown and r.fm_needed.status or "skip")
	clean(w)
end)

test("lab look270: a run cut off by a /reload goes on with what is left and keeps the first part", function()
	local w, c, L = setup()
	local ids = { "a270_stow_factions", "a270_stow_shelf", "a270_settings", "a270_oops", "a270_not_built" }
	ok(L.AutoStart({ words = ids, exact = true }), "started")
	for _ = 1, 200 do
		w:advance(0.25)
		if look(c).a270_stow_factions or look(c).stow_faction_safe_H then break end
	end
	ok(L.AutoRunning(), "still running")
	L.TourStop("logout")
	local p = L.db.autoResume
	ok(p and p.prior and #p.prior.screens >= 1, "the cut-off run is kept")
	local first = p.prior.screens[1].id
	ok(L.AutoStart(), "the next press goes on")
	finish(w, L)
	local seen = {}
	for _, row in ipairs(L.lastAuto.screens) do seen[row.id .. row.view] = (seen[row.id .. row.view] or 0) + 1 end
	for k, n in pairs(seen) do eq(n, 1, "once each: " .. k) end
	ok(seen[first .. "folded"], "the first part's screen is in the result")
	ok(seen.a270_not_builtfolded, "and the last screen")
	ok(L.lastAuto.resumed, "said to be resumed")
	eq(L.db.autoResume, nil, "nothing pending")
	clean(w)
end)

test("lab look270: /lab auto stop forgets a pending run, and words of its own start afresh", function()
	local _, _, L = setup()
	L.db.autoResume = { char = L.me, wuber = "x", at = 0, opts = {}, prior = {} }
	eq(L.AutoStop(), true)
	eq(L.db.autoResume, nil)
	eq(L.AutoStop(), false, "nothing to stop")
end)

test("lab look270: the real pickup happens where you stand, and Stowaways is put back as it was", function()
	local w, c, L = setup()
	local S = c.W.Stow
	if not (S and S.OpenShelf) then return clean(w) end
	c.W.db.stow = { list = { s1 = { n = 3, first = 1, where = "Ratchet" } }, toast = true }
	c.W.Char().stow = { got = { ["1:c1"] = true } }
	local nothingSent = watchSends(w, c)
	ok(L.AutoStart({ words = { "a270_stow_lift", "a270_stow_address" }, exact = true }), "started")
	finish(w, L)
	local r = look(c)
	for _, game in ipairs({ "lift", "address" }) do
		for _, part in ipairs({ "pickup", "eases", "finishes", "portal", "saved", "in_list" }) do
			local name = "stow_" .. game .. "_" .. part
			eq(r[name] and r[name].status, "pass", name .. ": " .. tostring(r[name] and r[name].value or (r["a270_stow_" .. game] or {}).value))
		end
	end
	eq(S.LabSpotOverride, nil, "the pretend switch is off again")
	local list = c.W.db.stow.list
	eq(list.s1.n, 3, "the list as it was")
	local n = 0
	for _ in pairs(list) do n = n + 1 end
	eq(n, 1, "nobody new on it")
	eq(c.W.db.stow.toast, true)
	eq(c.W.Char().stow.got["1:c1"], true, "today's marks as they were")
	eq(L.db.stowSnap, nil, "no copy left")
	nothingSent()
	clean(w)
end)

test("lab look270: a pickup check cut off by a /reload is put back at the next login", function()
	local w, c, L = setup()
	if not c.W.Stow then return clean(w) end
	c.W.db.stow = { list = { s2 = { n = 9 } } }
	L.db.stowSnap = { who = L.me, account = { list = { s1 = { n = 1 } } }, char = nil }
	c = w:reload(c)
	settle(w)
	w:advance(3)
	eq(c.W.db.stow.list.s2, nil, "what the check saved is gone")
	eq(c.W.db.stow.list.s1.n, 1, "what was there is back")
	eq(c.W.Stow.LabSpotOverride, nil)
	eq(c.ns.WuberLab.db.stowSnap, nil)
	clean(w)
end)
