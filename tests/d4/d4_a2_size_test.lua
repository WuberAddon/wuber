-- Design round 4, group A2: the live ride page draws the portal LARGE (the room the hidden tab bar left), never under the
-- header row, the headline under it, everything below in the same order; as large as fits, from the room.
-- (3.0.0: the page is one column that ends over a pinned foot. The portal is 220 and gives its height to the words; at its least size
-- the page scrolls instead.)
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function setup(opts)
	opts = opts or {}
	local w = T.newWorld()
	local r = T.rider(w, opts.who or T.TESTCHAR, { screenW = opts.sw or 1024, screenH = opts.sh or 768 })
	w:advance(15)
	r.W.db.coach = true
	if opts.simple then r.W.Advanced = function() return false end end
	if opts.founder then r.W.FounderSummon = function() return true end end
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W.UI.state, r.W.UI
end

local function ride(r, w, t)
	local base = { id = "d4a2", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = "accepted",
		at = r.env.GetTime(), service = "Bea's Rides" }
	for k, v in pairs(t or {}) do base[k] = v end
	r.W.ride = base
	r.W.Fire("RIDE")
	r.W.UI.Show("found")
	r.W.UI.RefreshNow()
	w:advance(3)
end

-- every live box in the page's own units (y up from the page's foot), nil when not shown
local function boxes(r, ui)
	local s = ui.screens.found
	local f = s.frame
	local pr = H.rect(f)
	local k = pr.w / f:GetWidth()
	local out = {}
	local function add(name, obj, force)
		local shown = force
		if shown == nil then shown = H.visible(obj) end
		if not shown then return end
		local o = H.rect(obj)
		out[name] = { l = (o.l - pr.l) / k, b = (o.b - pr.b) / k, w = o.w / k, h = o.h / k }
		out[name].t = out[name].b + out[name].h
		out[name].r = out[name].l + out[name].w
	end
	add("art", s.portal)
	for _, name in ipairs({ "title", "sub", "steps", "card", "queue", "taps", "alert", "pass", "cancel", "action" }) do add(name, s[name]) end
	add("head", s.back)
	add("route", s.route)
	out.page = { t = pr.h / k, w = pr.w / k }
	return out
end

local function dump(b)
	local keys = {}
	for key in pairs(b) do keys[#keys + 1] = key end
	table.sort(keys)
	local t = {}
	for _, key in ipairs(keys) do
		local v = b[key]
		t[#t + 1] = string.format("%s t%.0f b%.0f", key, v.t or 0, v.b or 0)
	end
	return table.concat(t, " | ")
end

-- the live states: name, the ride's fields, and CROWDED when the amber card, the queue line and more fill the page so that
-- even the picture's wanted minimum cannot fit without overlap (the largest that fits is drawn)
local STATES = {
	{ "accepted", { state = "accepted" } },
	{ "accepted, queue line", { state = "accepted", position = 2, eta = 50 } },
	{ "invited, a long driver's name", { state = "invited", driver = "Bartholomewlongname", driverKey = "bartholomewlongname" } },
	{ "ingroup (no second line)", { state = "ingroup" } },
	{ "ingroup, pass phrase", { state = "ingroup", showPass = true } },
	{ "summoning, a long place", { state = "summoning", dest = "Feathermoon Stronghold" } },
	{ "portal", { state = "portal" } },
	{ "tracker", { state = "summoning", ritual = { phase = "h", tapped = 1, need = 2 } } },
	{ "pvp card", { state = "accepted", ritual = { danger = 3 } } },
	{ "pvp card, queue line", { state = "accepted", position = 2, eta = 50, ritual = { danger = 3 }, crowded = true } },
	{ "pvp card, queue line, pass phrase", { state = "ingroup", position = 2, eta = 50, showPass = true, ritual = { danger = 3 }, crowded = true } },
}
local BODY, FOOT = { "head", "route", "art", "title", "sub", "steps", "alert", "card", "queue", "taps", "pass" }, { "cancel", "action" }
local MOST, LEAST = 220, 104

-- every check of one live state; label says where we are
local function checkState(r, w, ui, label, spec)
	local s = ui.screens.found
	local b = boxes(r, ui)
	ok(b.art, label .. ": the portal shows")
	if not b.art then return end
	local P = b.art.w
	ok(math.abs(b.art.h - P) < 0.6, label .. ": it is as high as it is wide, got " .. b.art.w .. " x " .. b.art.h)
	ok(math.abs(b.art.l + b.art.w / 2 - b.page.w / 2) < 0.6, label .. ": centred")
	ok(b.art.t <= b.head.b + 0.5 and (not b.route or b.art.t <= b.route.b + 0.5), label .. ": it stands under the header row")
	ok(b.title.t <= b.art.b + 0.5, label .. ": the headline is under it (title " .. b.title.t .. ", portal " .. b.art.b .. ")")
	ok(P >= LEAST and P <= MOST, label .. ": the size " .. P .. " is from " .. LEAST .. " to " .. MOST)
	-- no box touches another (the foot is pinned: what scrolls is cut where it starts)
	for _, names in ipairs({ BODY, FOOT }) do
		for i = 1, #names do
			for j = i + 1, #names do
				local x, y = b[names[i]], b[names[j]]
				if x and y then
					local apart = (names[i] == "title" and names[j] == "sub") -- the two line boxes meet by design (the lines never touch)
						or x.b >= y.t - 0.3 or y.b >= x.t - 0.3 or x.l >= y.r - 0.3 or y.l >= x.r - 0.3
					ok(apart, label .. ": " .. names[i] .. " and " .. names[j] .. " overlap (" .. dump({ [names[i]] = x, [names[j]] = y }) .. ")")
				end
			end
		end
	end
	-- the portal is as large as the room allows: smaller only for words, and the page scrolls only when it can give no more
	local full, room = s.column.full, s.column:GetHeight()
	ok(P > MOST - 1 or room - full < 3, label .. ": as large as fits: " .. P .. ", " .. (room - full) .. " are left over")
	ok(P < LEAST + 1 or full <= room + 1, label .. ": it scrolls only when the portal is at its least (" .. P .. ")")
	return P
end

local function run(label, opts)
	local w, r, ui = setup(opts)
	local sizes = {}
	for _, st in ipairs(STATES) do
		ride(r, w, st[2])
		sizes[st[1]] = checkState(r, w, ui, label .. ", " .. st[1], st[2])
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
	return sizes
end

test("d4 a2: the live ride page draws the portal large, clear of the header, the headline under it, nothing touching (every state)", function()
	local sizes = run("violet")
	eq(sizes["portal"], MOST, "with the room the portal is drawn at its full size")
	ok(sizes["tracker"] >= 134 and sizes["accepted, queue line"] >= 134, "with a line and the driver: 134 or more: " .. tostring(sizes["tracker"]) .. ", " .. tostring(sizes["accepted, queue line"]))
end)

test("d4 a2: the same for a founder's gold summon", function()
	run("founder", { founder = true })
end)

test("d4 a2: and in Simple mode", function()
	run("simple", { simple = true })
end)

test("d4 a2: the size follows the room: a fuller page gets a smaller picture, never a typed number per state", function()
	local w, r, ui = setup()
	local s = ui.screens.found
	ride(r, w, { state = "portal" })
	local roomy = s.spot:GetHeight()
	ride(r, w, { state = "accepted", position = 2, eta = 50, ritual = { danger = 3 } })
	local full = s.spot:GetHeight()
	ok(roomy > full + 40, "portal " .. roomy .. " against the warning with a queue line " .. full)
	ride(r, w, { state = "portal" })
	eq(s.spot:GetHeight(), roomy, "and back to the same size when the page empties again")
	T.clean(w)
end)

test("d4 a2: the unfolded window's ride page keeps the same rule", function()
	-- the ride page (UI.Fold.Page() is nil for it) is one pane, the phone's size, whether the window is unfolded or not
	local w, r, ui, UI = setup({ sw = 3840, sh = 2160 })
	UI.Fold.IsUnfolded = function() return true end
	UI.Show("home")
	w:advance(1)
	for _, st in ipairs(STATES) do
		ride(r, w, st[2])
		checkState(r, w, ui, "unfolded, " .. st[1], st[2])
	end
	T.clean(w)
end)

test("d4 a2: a smaller portal turns too, and as fast", function()
	local w, r, ui = setup()
	local s = ui.screens.found
	local function speed(st)
		ride(r, w, st)
		local a0 = s.portal.swirl:GetRotation() or 0
		w:advance(0.5)
		return ((s.portal.swirl:GetRotation() or 0) - a0) % (2 * math.pi)
	end
	local roomy = speed({ state = "ingroup" })
	local high = s.spot:GetHeight()
	local full = speed({ state = "ingroup", position = 2, eta = 50, showPass = true, ritual = { danger = 3 } })
	ok(s.spot:GetHeight() < high - 20, "control: it is smaller")
	ok(roomy > 0.01, "it turns")
	ok(math.abs(full - roomy) < 0.05, "the small one as well: " .. full .. " against " .. roomy)
	T.clean(w)
end)
