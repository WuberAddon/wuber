-- Wuber Lab (developer only, never ship): more of the Auto check's own screens (job 242 Lab: the hand steps the game can do itself).
-- The tester's in-game session must be as short as possible. Each check below was a hand step; the game now does it by itself inside the
-- Auto check (local only: nothing is sent to a player or the network, only a button's or box's own insecure handler is called, WuberDB is
-- put back by the tour's snapshot, no secure frame is pressed or changed, nothing runs in combat). Each result carries the hidden step id
-- (the PR number of the pull request that fixed it) so tools/steps2lua.py --auto leaves the step out of his note when every result passed:
--   a_settings_asks  settings  PR-79  a question in the Settings search box ("how do I turn off sounds?"): the matching row shows, its section is named
--                              PR-78  Report a bug: the text has the class and level, the changed settings and the other-addons line
--                              PR-50  /wuber emblem off (SlashCmdList) with Settings open: "Badges over heads" shows OFF (then put back)
--                              PR-62  the back arrow of the pushed Settings page is the topmost mouse-enabled Wuber frame at its centre
--   a_driver_hits    driver    PR-97  Enter in the block-reason box (the box's own OnEnterPressed) blocks the rider; the block is put back
--                              PR-62  the Drive switch (Sell / Raid) is the topmost mouse-enabled Wuber frame at the centre of each half
--   a_pill_hit       rider     PR-45  the ride pill takes the mouse only where a click shows something new, is topmost there, and its
--                                     hit rectangle is the pill
--   a_rider_checks   rider     PR-116 the Trips count counts paid rides only (demo trips, some paid, some not; put back)
--                              PR-115 the celebration card's own OnClick opens Wuber on Trips
--                              PR-48  a world-map price tag is clear of its pin's aura frame (a scratch pin, measured in this game's units)
--   (passive)        PLAYER_LOGOUT / next login   PR-76  a checksum of WuberDB is kept at logout and compared at the next load:
--                              "saved data survived a restart" (pass or look), in WuberLabDB.autoCheck and as a Game facts entry
-- Not done: PR-61 (the blocked-call line): see the hand-back note; it cannot be raised without a real blocked call.
-- What none of them can do (each says so in its words): click with a real mouse. The hit-order checks compute what the game's
-- mouse would find from the frames' strata, levels, hit rectangles and clipping (the way the fake game does, which the Lab's
-- GetMouseFoci samples proved); a real click on the three controls stays a hand step only if one of these says look.
-- New file: needs a full game restart (a /reload does not find it). Same rules as AutoSteps.lua.

local _, L = ...

local K, P, X = L.PhotoKit, L.PhotoShotKit, L.AutoKit
local str, num = L.str, L.num
local fn = K.fn

local SCREENS = L.AUTO_SCREENS
local function screen(s)
	s.auto = true
	SCREENS[#SCREENS + 1] = s
	return s
end

local function tourScreen(id)
	for _, s in ipairs(L.PHOTO_SCREENS or {}) do if s.id == id then return s end end
	for _, s in ipairs(L.AUTO_SCREENS or {}) do if s.id == id then return s end end
	return nil
end
local function runOf(id)
	return function(W, view)
		local s = tourScreen(id)
		if not s then return "the tour has no screen " .. id end
		return s.run(W, view)
	end
end
local function data()
	local t = K.tour()
	if not t then return {} end
	t.autoData = t.autoData or {}
	return t.autoData
end
local function clock() return L.Now() end
local function result(name, status, detail, step)
	return { name = name, status = status, detail = detail, steps = step and { step } or nil }
end
-- a guarded method call: every value it gives, or nothing
local function callm(o, name, ...)
	if type(o) ~= "table" or not fn(o, name) then return nil end
	local r = { pcall(o[name], o, ...) }
	if not r[1] then return nil end
	return unpack(r, 2)
end
-- a boolean the game hides (a secret value) cannot be compared: it is read as "no" and the frame is skipped
local function isTrue(o, name)
	local v = callm(o, name)
	local sec = rawget(_G, "issecretvalue")
	if type(sec) == "function" and sec(v) then return false end
	return v == true
end
-- a round back arrow: the flag T.RoundButton sets (the real client's GetTexture() is a file id, not the name), else the glyph's path
local function isBackArrow(f)
	if type(f) ~= "table" then return false end
	if rawget(f, "wuberBackArrow") == true then return true end
	local g = rawget(f, "glyph")
	local p = type(g) == "table" and str(callm(g, "GetTextureFilePath")) or nil
	return p ~= nil and p:sub(-4) == "back"
end
local function script(f, name)
	if type(f) ~= "table" or not fn(f, "GetScript") then return nil end
	local ok, h = pcall(f.GetScript, f, name)
	return ok and type(h) == "function" and h or nil
end
local function textOf(fs)
	local t = callm(fs, "GetText")
	return str(t)
end
local function shown(f) return callm(f, "IsShown") == true end
local function settingsOf(W) return type(W.UI) == "table" and type(W.UI.settings) == "table" and W.UI.settings or nil end
local function uiState(W) return type(W.UI) == "table" and type(W.UI.state) == "table" and W.UI.state or nil end
local function modOf(W, name)
	if not fn(W, "Mod") then return nil end
	local ok, m = pcall(W.Mod, name)
	return ok and type(m) == "table" and m or nil
end
-- every check of a screen runs by itself: one that breaks says so and does not stop the others.
-- (12 Dec 2026) A check that breaks half-way never reaches its own put-back lines, so what it had changed by then is put back
-- here: Wuber's own functions it replaced (on W, W.Drive, W.Driver), Simple or Advanced, and the plain saved values of WuberDB
-- and of this character. In the 2.6.5 round check 11b broke ("script ran too long") after it had switched to Simple mode and
-- replaced the crew functions: every screen after it ran in Simple mode with no crew, and Earnings' "30 days" was failed for
-- drawing no heat map. Only a broken check is put back; one that ends puts its own changes back as before.
local function plainValue(v)
	local ty = type(v)
	return ty == "boolean" or ty == "number" or ty == "string"
end
local function isFunction(v) return type(v) == "function" end
local function keep()
	local W = L.W and L.W() or nil
	if type(W) ~= "table" then return function() end end
	local function fields(list, t, want)
		if type(t) ~= "table" then return end
		local copy = {}
		for k, v in pairs(t) do if want(v) then copy[k] = v end end
		list[#list + 1] = { t = t, copy = copy }
	end
	local fns, vals = {}, {}
	fields(fns, W, isFunction)
	fields(fns, W.Drive, isFunction)
	fields(fns, W.Driver, isFunction)
	local adv = fn(W, "Advanced") and W.Advanced() == true
	fields(vals, W.db, plainValue)
	local okC, ch = pcall(function() return fn(W, "Char") and W.Char() or nil end)
	fields(vals, okC and ch or nil, plainValue)
	return function()
		-- a replaced function back (one Wuber made meanwhile is left alone)
		for _, s in ipairs(fns) do
			for k, v in pairs(s.copy) do if s.t[k] ~= v then s.t[k] = v end end
		end
		-- the mode through Wuber's own switch, so its screens draw again
		if fn(W, "SetAdvanced") and fn(W, "Advanced") and (W.Advanced() == true) ~= adv then pcall(W.SetAdvanced, adv) end
		-- the plain values as they were; one the check added goes
		for _, s in ipairs(vals) do
			local added = {}
			for k, v in pairs(s.t) do if plainValue(v) and s.copy[k] == nil then added[#added + 1] = k end end
			for _, k in ipairs(added) do s.t[k] = nil end
			for k, v in pairs(s.copy) do if s.t[k] ~= v then s.t[k] = v end end
		end
	end
end
local function guarded(d, key, f)
	local back = keep()
	local ok, err = pcall(f)
	if not ok then
		d[key] = { broke = tostring(err):sub(1, 200) }
		pcall(back)
	end
end

---------------------------------------------------------------------------
-- The game's mouse: which Wuber frame is on top at a point
---------------------------------------------------------------------------
-- Ranked the way the fake game ranks it (tests/harness.lua Client:frameAt, proven by the Lab's GetMouseFoci samples: 122 of 122 rows
-- where level order and the game disagreed, none against): a frame cut off at the point by an ancestor that clips its children never
-- takes the mouse; a frame inside a clipping ancestor competes with frames OUTSIDE it at the clipping ancestor's own strata and level;
-- at an equal level the frame outside the clipping ancestor wins; otherwise strata, then level, then the later frame (here: the later
-- one in a walk of UIParent's children, which is creation order within a parent). Only Wuber's own frames compete (the window and its
-- parts, the frames named Wuber...); a frame of another addon over a control is not judged here. Geometry is read, nothing is called on
-- a frame but getters (a protected frame is read the same way: no script, no click, no change).

local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local MAX_FRAMES = 30000

local function rectOf(f, up)
	local l, b, w, h = callm(f, "GetScaledRect")
	l, b, w, h = num(l), num(b), num(w), num(h)
	if l and b and w and h and up > 0 then return { l = l / up, b = b / up, r = (l + w) / up, t = (b + h) / up } end
	l, b, w, h = num(callm(f, "GetLeft")), num(callm(f, "GetBottom")), num(callm(f, "GetWidth")), num(callm(f, "GetHeight"))
	local es = num(callm(f, "GetEffectiveScale")) or 1
	if not (l and b and w and h) then return nil end
	return { l = l * es / up, b = b * es / up, r = (l + w) * es / up, t = (b + h) * es / up }
end

-- the world of frames under UIParent: list in walk order, parent of each
local function gather(W)
	local upf = rawget(_G, "UIParent")
	local list, par, index = {}, {}, {}
	local function walk(f, depth)
		if #list >= MAX_FRAMES or depth > 40 then return end
		local kids = { callm(f, "GetChildren") }
		for _, c in ipairs(kids) do
			if type(c) == "table" and not index[c] then
				list[#list + 1] = c
				index[c] = #list
				par[c] = f
				walk(c, depth + 1)
			end
		end
	end
	walk(upf, 0)
	local st = uiState(W)
	local win = st and st.win
	local up = num(callm(upf, "GetEffectiveScale")) or 1
	local own = {}
	local function owned(f)
		local v = own[f]
		if v ~= nil then return v end
		local p, n, yes = f, 0, false
		while type(p) == "table" and n < 60 do
			if p == win then yes = true break end
			local name = str(callm(p, "GetName"))
			if name and name:find("^WuberLab") then break end -- the Lab's own frames (the photo catcher) are not Wuber's
			if name and name:find("^Wuber") then yes = true break end
			p, n = par[p], n + 1
		end
		own[f] = yes
		return yes
	end
	return { list = list, par = par, index = index, up = up, owned = owned }
end

local function chainOf(w, f)
	local out, n = {}, 0
	while f and n < 60 do out[#out + 1] = f f, n = w.par[f], n + 1 end
	return out
end
local function clips(f) return callm(f, "DoesClipChildren") == true end
local function standIn(w, chain, stop)
	local who
	for i = 1, #chain do
		local g = chain[i]
		if g == stop then break end
		if i > 1 and clips(g) then who = g end
	end
	return who or chain[1], who ~= nil
end
local function hitKey(f)
	local s = STRATA[str(callm(f, "GetFrameStrata")) or "MEDIUM"] or 3
	return s * 1e5 + (num(callm(f, "GetFrameLevel")) or 0)
end
local function above(w, a, b)
	local ca, cb = chainOf(w, a), chainOf(w, b)
	local inB = {}
	for _, g in ipairs(cb) do inB[g] = true end
	local lca
	for _, g in ipairs(ca) do if inB[g] then lca = g break end end
	local ra, clipA = standIn(w, ca, lca)
	local rb, clipB = standIn(w, cb, lca)
	if ra ~= rb then
		local ka, kb = hitKey(ra), hitKey(rb)
		if ka ~= kb then return ka > kb end
		if clipA ~= clipB then return clipB end
	end
	local ka, kb = hitKey(a), hitKey(b)
	if ka ~= kb then return ka > kb end
	return (w.index[a] or 0) > (w.index[b] or 0)
end
local function cutOff(w, f, x, y)
	local p, n = w.par[f], 0
	while p and n < 60 do
		if clips(p) then
			local r = rectOf(p, w.up)
			if not r or x < r.l or x > r.r or y < r.b or y > r.t then return true end
		end
		p, n = w.par[p], n + 1
	end
	return false
end
-- the mouse-enabled, visible Wuber frames whose hit rectangle holds the point, top first
local function framesAt(w, x, y)
	local cands = {}
	for _, f in ipairs(w.list) do
		if isTrue(f, "IsMouseEnabled") and isTrue(f, "IsVisible") and w.owned(f) then
			local r = rectOf(f, w.up)
			if r then
				local il, ir, it, ib = callm(f, "GetHitRectInsets")
				il, ir, it, ib = num(il) or 0, num(ir) or 0, num(it) or 0, num(ib) or 0
				local l, rr, t, b = r.l + il, r.r - ir, r.t - it, r.b + ib
				if x >= l and x <= rr and y >= b and y <= t and not cutOff(w, f, x, y) then cands[#cands + 1] = f end
			end
		end
	end
	local out = {}
	while #cands > 0 do
		local best = 1
		for k = 2, #cands do if above(w, cands[k], cands[best]) then best = k end end
		out[#out + 1] = cands[best]
		table.remove(cands, best)
	end
	return out
end
local function within(w, f, ctl)
	local n = 0
	while f and n < 60 do
		if f == ctl then return true end
		f, n = w.par[f], n + 1
	end
	return false
end
local function nameOfFrame(f)
	if type(f) ~= "table" then return "nothing" end
	local name = str(callm(f, "GetName"))
	local tex = type(rawget(f, "glyph")) == "table" and str(callm(rawget(f, "glyph"), "GetTextureFilePath")) or nil
	return (name or tex or str(callm(f, "GetObjectType")) or "a frame") .. " (strata " .. tostring(callm(f, "GetFrameStrata")) .. ", level "
		.. tostring(callm(f, "GetFrameLevel")) .. ")"
end
-- is this control the top Wuber frame at its own centre? -> true | false, why | nil, why (cannot judge)
local function topAtCentre(w, ctl, what)
	if not isTrue(ctl, "IsVisible") then return nil, what .. " is not shown" end
	if not isTrue(ctl, "IsMouseEnabled") then return false, what .. " does not take the mouse" end
	local r = rectOf(ctl, w.up)
	if not r then return nil, what .. " has no place yet" end
	local x, y = (r.l + r.r) / 2, (r.b + r.t) / 2
	local hits = framesAt(w, x, y)
	if #hits == 0 then return false, "no mouse-enabled Wuber frame is at the centre of " .. what end
	if within(w, hits[1], ctl) then return true end
	return false, ("the top Wuber frame at the centre of %s is %s, not %s"):format(what, nameOfFrame(hits[1]), nameOfFrame(ctl))
end

---------------------------------------------------------------------------
-- a_settings_asks: Settings' search, Report a bug, /wuber emblem off, the back arrow
---------------------------------------------------------------------------

local QUESTION = "how do I turn off sounds?"
local MATCH_LABEL = "Sounds"

local function backArrows(w)
	local out = {}
	for _, f in ipairs(w.list) do
		if w.owned(f) and callm(f, "GetObjectType") == "Button" and isTrue(f, "IsVisible") and isBackArrow(f) then out[#out + 1] = f end
	end
	return out
end

local function sectionName(W, key)
	local P2 = modOf(W, "UI.Settings.Panel")
	for _, s in ipairs(P2 and type(P2.SECTIONS) == "table" and P2.SECTIONS or {}) do
		if s[1] == key then return s[2] end
	end
	return nil
end

screen({ id = "a_settings_asks", side = "settings",
	title = "Settings: a question in the search box, the bug report's words, /wuber emblem off, the back arrow takes the mouse",
	covers = { any = { verify = { "PR-79", "PR-78", "PR-50", "PR-62" } } },
	run = function(W)
		return P.settings(W, function(UI) return true end)
	end,
	post = function(W)
		local d = data()
		d.sa = {}
		local sa = d.sa
		-- PR-79: the question
		guarded(sa, "ask", function()
			local st = settingsOf(W)
			local f = st and type(st.find) == "table" and st.find
			local eb = f and type(f.box) == "table" and f.box.edit
			local Pan = modOf(W, "UI.Settings.Panel")
			if type(eb) ~= "table" or not Pan then sa.ask = { none = true } return end
			pcall(eb.SetText, eb, QUESTION)
			local changed = script(eb, "OnTextChanged")
			if changed then pcall(changed, eb, true) end
			local a = { typed = textOf(eb) }
			for i, b in ipairs(type(f.items) == "table" and f.items or {}) do
				local m = type(b) == "table" and b.m
				if shown(b) and type(m) == "table" and m.label == MATCH_LABEL then
					a.row = { label = m.label, where = textOf(b.where), want = sectionName(W, m.key), i = i }
					break
				end
			end
			a.count = f.count
			sa.ask = a
			if Pan and fn(Pan, "search") then pcall(Pan.search, "") end
			if fn(eb, "ClearFocus") then pcall(eb.ClearFocus, eb) end
		end)
		-- PR-78: the report's words (one default setting is changed for a moment, then put back)
		guarded(sa, "bug", function()
			local B = type(W.UI) == "table" and W.UI.Bug
			if type(B) ~= "table" or not fn(B, "Report") then sa.bug = { none = true } return end
			local key, old
			for k, v in pairs(type(W.DEFAULTS) == "table" and W.DEFAULTS or {}) do
				if type(v) == "boolean" and type(W.db) == "table" and W.db[k] == v and k ~= "advanced" and (not key or k < key) then key = k end
			end
			if key then old = W.db[key] W.db[key] = not old end
			local ok, text = pcall(B.Report, "check")
			if key then W.db[key] = old end
			sa.bug = { text = ok and str(text) or nil, key = key, flipped = key and tostring(not old) or nil }
		end)
		-- PR-50: /wuber emblem off with Settings open
		guarded(sa, "emblem", function()
			local st = settingsOf(W)
			local sw = st and type(st.controls) == "table" and st.controls.plates
			local slash = type(rawget(_G, "SlashCmdList")) == "table" and rawget(_G, "SlashCmdList")["WUBER"]
			if type(sw) ~= "table" or type(slash) ~= "function" then sa.emblem = { none = true } return end
			local e = { before = sw.on, dbBefore = type(W.db) == "table" and W.db.emblems }
			if sw.on ~= true then sa.emblem = e e.notOn = true return end
			pcall(slash, "emblem off")
			e.after = sw.on
			pcall(slash, "emblem on")
			e.back = sw.on
			sa.emblem = e
		end)
		-- PR-62: the back arrow of the pushed Settings page
		guarded(sa, "back", function()
			local w = gather(W)
			local arrows = backArrows(w)
			if #arrows == 0 then sa.back = { none = true } return end
			table.sort(arrows, function(a, b) return hitKey(a) > hitKey(b) end)
			local ok, why = topAtCentre(w, arrows[1], "the back arrow")
			sa.back = { ok = ok, why = why, n = #arrows, frames = #w.list }
		end)
		return true
	end,
	verify = function()
		local sa = data().sa
		if not sa then return "skip", "the Settings screen did not set up" end
		local out = {}
		local function broke(key, name, step)
			local x = sa[key]
			if type(x) == "table" and x.broke then out[#out + 1] = result(name, "look", "the check itself broke: " .. x.broke, step) return true end
			if type(x) == "table" and x.none then out[#out + 1] = result(name, "skip", "this Wuber has no such widget the check knows", step) return true end
			return false
		end
		if not broke("ask", "question in the search box", "PR-79") then
			local a = sa.ask
			if not a.row then
				out[#out + 1] = result("question in the search box", "look", ('"%s" shows no "%s" row (%s rows)'):format(QUESTION, MATCH_LABEL, tostring(a.count)), "PR-79")
			elseif not a.row.where or a.row.where == "" or (a.row.want and not a.row.where:find(a.row.want, 1, true)) then
				out[#out + 1] = result("question in the search box", "look", ('the "%s" row does not name its section "%s": it says "%s"'):format(MATCH_LABEL, tostring(a.row.want), tostring(a.row.where)), "PR-79")
			else
				out[#out + 1] = result("question in the search box", "pass", ('"%s" shows the "%s" row, in %s'):format(QUESTION, MATCH_LABEL, a.row.where), "PR-79")
			end
		end
		if not broke("bug", "report a bug words", "PR-78") then
			local b = sa.bug
			local t = b.text or ""
			local miss = {}
			if not t:find("\nCharacter: %u+ level %d+") then miss[#miss + 1] = "class and level"
			end
			local cs = t:match("\nChanged settings:\n(.-)\n\n") or t:match("\nChanged settings:\n(.-)\n%S") or ""
			if b.key and not cs:find("  " .. b.key .. " = " .. tostring(b.flipped), 1, true) then miss[#miss + 1] = "the changed setting " .. b.key end
			if not t:find("\nOther addons: %d+ loaded") then miss[#miss + 1] = "the other-addons line" end
			if #miss == 0 then
				out[#out + 1] = result("report a bug words", "pass", "the report has class and level, the changed settings and the other-addons line", "PR-78")
			else
				out[#out + 1] = result("report a bug words", "look", "the report lacks: " .. table.concat(miss, ", "), "PR-78")
			end
		end
		if not broke("emblem", "emblem off with Settings open", "PR-50") then
			local e = sa.emblem
			if e.notOn then
				out[#out + 1] = result("emblem off with Settings open", "skip", "Badges over heads is already off, so the switch cannot show the change", "PR-50")
			elseif e.after == false and e.back == true then
				out[#out + 1] = result("emblem off with Settings open", "pass", 'after /wuber emblem off the "Badges over heads" row shows OFF; after emblem on it shows ON again', "PR-50")
			else
				out[#out + 1] = result("emblem off with Settings open", "look", ('after /wuber emblem off the "Badges over heads" row shows %s (it should show OFF); after emblem on it shows %s'):format(
					e.after == true and "ON" or "something else", e.back == true and "ON" or "OFF"), "PR-50")
			end
		end
		if not broke("back", "back arrow takes the mouse", "PR-62") then
			local b = sa.back
			if b.ok == true then
				out[#out + 1] = result("back arrow takes the mouse", "pass", "at the centre of the back arrow it is the top mouse-enabled Wuber frame (computed from strata, level, hit rectangle and clipping; a real click is not made)", "PR-62")
			elseif b.ok == nil then
				out[#out + 1] = result("back arrow takes the mouse", "skip", tostring(b.why), "PR-62")
			else
				out[#out + 1] = result("back arrow takes the mouse", "look", tostring(b.why), "PR-62")
			end
		end
		return out
	end })

---------------------------------------------------------------------------
-- BACK-REAL: the topmost mouse frame at the back arrow's centre IS the arrow, and ITS OnClick changes the page
---------------------------------------------------------------------------
-- (T243-1: the header drag strip took every real click on the arrows because the old finder compared GetTexture() with a name.)
-- Same ranking as above; the click is the OnClick of whatever is on top, never of the arrow itself. Each page is read after the slide:
-- Settings from the Drive cog opens at a section, so the arrow is clicked again until none shows (3 clicks at most).
local BACKREAL_STEP = "BACK-REAL"
local BACKREAL_SETTLE = 0.8
local backReal = {}

local function backRealClick(W, label, closed)
	local p = { name = "back arrow, real click: " .. label, clicks = 0, closed = closed }
	backReal[#backReal + 1] = p
	local timer = rawget(_G, "C_Timer")
	local function step()
		local ok, err = pcall(function()
			local w = gather(W)
			local arrows = backArrows(w)
			-- (T243 round 2) a chain on Settings stops once Settings is shut: an arrow showing then is the next page's (Your crew opens
			-- while this chain's last read is still to come), and clicking it would put that page away before its own check looks
			if closed and p.clicks > 0 and #arrows > 0 and type(W.UI) == "table" and fn(W.UI, "SettingsShown") and W.UI.SettingsShown() ~= true then
				p.done = true
				return
			end
			if #arrows == 0 then
				p.done = true
				if closed and type(W.UI) == "table" and fn(W.UI, "SettingsShown") and W.UI.SettingsShown() == true then
					p.fail = "no back arrow shows but Settings is still open"
				end
				return
			end
			if p.clicks >= 3 then p.fail = "a back arrow is still there after 3 clicks" return end
			table.sort(arrows, function(a, b) return hitKey(a) > hitKey(b) end)
			local a = arrows[1]
			local r = rectOf(a, w.up)
			if not r then p.fail = "the back arrow has no place yet" return end
			local hits = framesAt(w, (r.l + r.r) / 2, (r.b + r.t) / 2)
			local top = hits[1]
			if not top then p.fail = "no mouse-enabled Wuber frame is at the centre of the back arrow" return end
			if not within(w, top, a) then
				p.fail = ("a click at the centre of the back arrow lands on %s, not on the arrow"):format(nameOfFrame(top))
				return
			end
			local h = script(top, "OnClick")
			if not h then p.fail = "the frame on top has no OnClick" return end
			p.clicks = p.clicks + 1
			h(top, "LeftButton")
			if type(timer) == "table" and fn(timer, "After") then timer.After(BACKREAL_SETTLE, step) else p.fail = "no timer to wait for the slide" end
		end)
		if not ok then p.fail = "the check broke: " .. tostring(err):sub(1, 160) end
	end
	step()
end

local function backRealRows()
	local out = {}
	for _, p in ipairs(backReal) do
		if p.fail then out[#out + 1] = result(p.name, "look", "FAIL: " .. p.fail, BACKREAL_STEP)
		elseif p.done and p.clicks > 0 then
			out[#out + 1] = result(p.name, "pass", ("the arrow was the top frame at its centre; the OnClick of that frame (%d click%s) put the page away"):format(p.clicks, p.clicks == 1 and "" or "s"), BACKREAL_STEP)
		elseif p.done then out[#out + 1] = result(p.name, "skip", "no back arrow showed on this page", BACKREAL_STEP)
		else out[#out + 1] = result(p.name, "skip", "the page after the click was not read in time", BACKREAL_STEP) end
	end
	backReal = {}
	return out
end

local function driveSettingsRun(W)
	local UI = W.UI
	if type(UI) ~= "table" or not fn(UI, "SelectTab") then return "W.UI.SelectTab is missing" end
	UI.SelectTab("Drive")
	if not UI.OpenSettings() then return "Settings did not open from the Drive tab" end
	return true
end
for _, d in ipairs({
	{ "a_backreal_ride", "Settings from Ride", runOf("settings"), true, true },
	{ "a_backreal_drive", "Settings from the Drive cog", function(W)
		local r = runOf("settings")(W)
		if r ~= true and r ~= nil then return r end
		return driveSettingsRun(W)
	end, true, true },
	{ "a_backreal_crew", "Drive > Your crew", runOf("crew"), nil, false },
}) do
	screen({ id = d[1], side = "settings", unfold = d[4], title = "Back arrow, real click: " .. d[2] .. " (the top frame at the arrow's centre is the arrow and its click goes back)",
		run = d[3],
		verify = function(W)
			local rows = backRealRows() -- the page clicked on the screen before has settled by now
			backRealClick(W, d[2], d[5])
			return rows
		end })
end
screen({ id = "a_backreal_last", side = "settings", title = "Back arrow, real click: the last page, read after the slide",
	run = function(W) return runOf("home")(W) end,
	verify = function() return backRealRows() end })

---------------------------------------------------------------------------
-- a_driver_hits: Enter in the block-reason box, the Drive switch
---------------------------------------------------------------------------

local REASON = "lab check"

-- the blocklist table that holds key inside the saved data, or nil
local function blocklistHolding(key)
	local db = rawget(_G, "WuberDB")
	local seen = {}
	local function walk(t, depth)
		if type(t) ~= "table" or seen[t] or depth > 5 then return nil end
		seen[t] = true
		local bl = rawget(t, "blocklist")
		if type(bl) == "table" and bl[key] ~= nil then return bl end
		for _, v in pairs(t) do
			if type(v) == "table" then
				local r = walk(v, depth + 1)
				if r then return r end
			end
		end
		return nil
	end
	return walk(db, 0)
end

screen({ id = "a_driver_hits", side = "driver",
	title = "Drive: Enter in the block-reason box blocks the rider, and the Drive switch takes the mouse",
	covers = { any = { verify = { "PR-97", "PR-62" } } },
	run = function(W)
		return P.openConsole(W)
	end,
	post = function(W)
		local d = data()
		d.dh = {}
		local dh = d.dh
		local D = W.Driver
		-- PR-62: the Drive switch, both halves
		guarded(dh, "switch", function()
			local v = type(D) == "table" and type(D.ui) == "table" and D.ui.console
			local seg = type(v) == "table" and v.modeBar
			if type(seg) ~= "table" then dh.switch = { none = true } return end
			local btns = type(seg.buttons) == "table" and seg.buttons or {}
			if callm(seg, "IsVisible") ~= true or #btns == 0 then dh.switch = { hidden = true } return end
			local w = gather(W)
			local res = {}
			for i, b in ipairs(btns) do
				local ok, why = topAtCentre(w, b, "the Drive switch (part " .. i .. ")")
				res[#res + 1] = { ok = ok, why = why }
			end
			dh.switch = { res = res }
		end)
		-- PR-97: Enter in the block-reason box
		guarded(dh, "block", function()
			local DR = W.Drive
			local c = type(DR) == "table" and type(DR.customers) == "table" and DR.customers["dan rider"]
			if type(c) ~= "table" or not fn(D, "OpenMenu") or not fn(DR, "BlockEntry") then dh.block = { none = true } return end
			local key = c.key
			local had = DR.BlockEntry(key)
			if had then dh.block = { had = true } return end
			D.OpenMenu(c)
			local dv = type(W.UI) == "table" and W.UI.drive
			local s = type(dv) == "table" and (dv.menu or (type(dv.screens) == "table" and dv.screens.menu) or (type(dv.sheets) == "table" and dv.sheets.menu))
			if type(s) ~= "table" or not fn(s, "pick") or type(s.reason) ~= "table" then dh.block = { none = true } return end
			s.pick("block")
			local eb = s.reason.edit
			local b = { key = key }
			pcall(eb.SetText, eb, REASON)
			local enter = script(eb, "OnEnterPressed")
			if not enter then b.noEnter = true else b.ok, b.err = pcall(enter, eb) end
			local e = DR.BlockEntry(key)
			b.blocked = e ~= nil
			b.reason = e and e.reason
			b.saved = blocklistHolding(key) ~= nil
			b.closed = not (fn(D, "SheetOpen") and D.SheetOpen())
			-- put it back: the rider is not blocked, nothing was sent (the tour has every sender stubbed)
			local holder = blocklistHolding(key)
			if holder then holder[key] = nil end
			if type(DR.refusals) == "table" then DR.refusals[key] = nil end
			if type(DR.ignored) == "table" then DR.ignored[key] = nil end
			dh.block = b
		end)
		return true
	end,
	verify = function()
		local dh = data().dh
		if not dh then return "skip", "the Drive screen did not set up" end
		local out = {}
		local bl = dh.block
		if type(bl) ~= "table" then bl = { none = true } end
		if bl.broke then out[#out + 1] = result("Enter blocks the rider", "look", "the check itself broke: " .. bl.broke, "PR-97")
		elseif bl.none then out[#out + 1] = result("Enter blocks the rider", "skip", "no demo rider or no rider menu with a block box on this screen", "PR-97")
		elseif bl.had then out[#out + 1] = result("Enter blocks the rider", "skip", "the demo rider is already blocked", "PR-97")
		elseif bl.noEnter then out[#out + 1] = result("Enter blocks the rider", "look", "the block-reason box has no OnEnterPressed handler", "PR-97")
		elseif bl.ok == false then out[#out + 1] = result("Enter blocks the rider", "look", "Enter in the box broke: " .. tostring(bl.err), "PR-97")
		elseif not bl.blocked then out[#out + 1] = result("Enter blocks the rider", "look", "Enter in the block-reason box did not block the rider", "PR-97")
		elseif not bl.saved then out[#out + 1] = result("Enter blocks the rider", "look", "Enter blocked the rider but the block is not in WuberDB", "PR-97")
		elseif bl.reason ~= REASON then out[#out + 1] = result("Enter blocks the rider", "look", ('the block has the reason "%s", not the typed "%s"'):format(tostring(bl.reason), REASON), "PR-97")
		elseif not bl.closed then out[#out + 1] = result("Enter blocks the rider", "look", "Enter blocked the rider but the sheet stayed open", "PR-97")
		else out[#out + 1] = result("Enter blocks the rider", "pass", "Enter in the block-reason box blocked the rider with the typed reason, in WuberDB, and shut the sheet (put back after)", "PR-97") end
		local sw = dh.switch
		if type(sw) ~= "table" then sw = { none = true } end
		if sw.broke then out[#out + 1] = result("Drive switch takes the mouse", "look", "the check itself broke: " .. sw.broke, "PR-62")
		elseif sw.none then out[#out + 1] = result("Drive switch takes the mouse", "skip", "this Drive screen has no switch the check knows", "PR-62")
		elseif sw.hidden then out[#out + 1] = result("Drive switch takes the mouse", "skip", "the Drive switch is not shown on this screen", "PR-62")
		else
			local bad, nil_ = {}, nil
			for _, r in ipairs(sw.res) do
				if r.ok == false then bad[#bad + 1] = r.why elseif r.ok == nil then nil_ = r.why end
			end
			if #bad > 0 then out[#out + 1] = result("Drive switch takes the mouse", "look", table.concat(bad, "; "), "PR-62")
			elseif nil_ then out[#out + 1] = result("Drive switch takes the mouse", "skip", nil_, "PR-62")
			else out[#out + 1] = result("Drive switch takes the mouse", "pass", "at the centre of each half of the Drive switch it is the top mouse-enabled Wuber frame (computed; a real click is not made)", "PR-62") end
		end
		return out
	end })

---------------------------------------------------------------------------
-- a_pill_hit: the ride pill
---------------------------------------------------------------------------

local function pillOf(W)
	local st = uiState(W)
	local ph = st and st.phone
	local isl = type(ph) == "table" and ph.island
	return type(isl) == "table" and isl or nil
end
-- the pill's drawn rectangle: the union of its three fill parts
local function pillArt(isl, up)
	local fill = type(isl.fill) == "table" and isl.fill
	local u
	for _, t in ipairs(fill and type(fill.parts) == "table" and fill.parts or {}) do
		local r = rectOf(t, up)
		if r then
			u = u or { l = r.l, b = r.b, r = r.r, t = r.t }
			u.l, u.b, u.r, u.t = math.min(u.l, r.l), math.min(u.b, r.b), math.max(u.r, r.r), math.max(u.t, r.t)
		end
	end
	return u
end
local function pillRead(W, d)
	local isl = pillOf(W)
	if not isl then return { none = true } end
	local w = gather(W)
	local p = { shown = callm(isl, "IsVisible") == true, mouse = callm(isl, "IsMouseEnabled") == true }
	local r = rectOf(isl, w.up)
	if r then
		local il, ir, it, ib = callm(isl, "GetHitRectInsets")
		p.insets = (num(il) or 0) + (num(ir) or 0) + (num(it) or 0) + (num(ib) or 0)
		local art = pillArt(isl, w.up)
		if art then
			p.art = art
			p.off = math.max(math.abs(art.l - r.l - (num(il) or 0)), math.abs(art.r - r.r + (num(ir) or 0)),
				math.abs(art.t - r.t + (num(it) or 0)), math.abs(art.b - r.b - (num(ib) or 0)))
		end
		local x, y = (r.l + r.r) / 2, (r.b + r.t) / 2
		local hits = framesAt(w, x, y)
		p.top = hits[1]
		p.topIsPill = hits[1] ~= nil and within(w, hits[1], isl)
		p.topName = nameOfFrame(hits[1])
	end
	return p
end

screen({ id = "a_pill_hit", side = "rider", maxWait = 6,
	title = "Ride page: the ride pill takes a click only where it shows something new, and its hit rectangle is the pill",
	covers = { any = { verify = { "PR-45" } } },
	run = function(W)
		data().pill = { phase = 0 }
		return runOf("tracker")(W)
	end,
	ready = function(W)
		local d = data().pill
		if not d or d.phase == 2 then return true end
		local UI = W.UI
		if d.phase == 0 then
			guarded(d, "own", function() d.own = pillRead(W, d) end)
			if not fn(UI, "SelectTab") then d.noTab = true d.phase = 2 return true end
			UI.SelectTab("Trips")
			d.t1, d.phase = clock(), 1
			return false
		end
		if clock() - d.t1 >= 0.8 then
			guarded(d, "other", function() d.other = pillRead(W, d) end)
			if fn(UI, "SelectTab") then UI.SelectTab("Ride") end
			d.phase = 2
			return true
		end
		return false
	end,
	verify = function()
		local d = data().pill
		if not d then return "skip", "the ride screen did not set up" end
		local o, a = d.own, d.other
		if d.noTab or type(o) ~= "table" or type(a) ~= "table" or o.none or a.none then
			return "skip", "this Wuber has no ride pill (UI.state.phone.island) or no tab to leave the ride for"
		end
		if o.broke or a.broke then return "look", "the check itself broke: " .. tostring(o.broke or a.broke) end
		if not (o.shown and a.shown) then return "skip", "no ride pill showed (no ride under way in this screen)" end
		local out = {}
		if o.mouse or o.topIsPill then
			out[#out + 1] = result("pill on the ride's own screen", "look", "the ride is already on screen and the pill still takes the mouse: a click on it shows nothing new", "PR-45")
		else
			out[#out + 1] = result("pill on the ride's own screen", "pass", "on the ride's own screen the pill takes no click", "PR-45")
		end
		if not a.mouse then
			out[#out + 1] = result("pill on another tab", "look", "on another tab the pill does not take the mouse, so a click cannot bring back the ride", "PR-45")
		elseif not a.topIsPill then
			out[#out + 1] = result("pill on another tab", "look", "the top Wuber frame at the centre of the pill is " .. tostring(a.topName), "PR-45")
		elseif a.off == nil then
			out[#out + 1] = result("pill on another tab", "skip", "the pill's drawn parts have no place to compare with", "PR-45")
		elseif a.off > 1 then
			out[#out + 1] = result("pill on another tab", "look", ("the pill's hit rectangle differs from the drawn pill by %.1f units"):format(a.off), "PR-45")
		else
			out[#out + 1] = result("pill on another tab", "pass", "on another tab the pill takes the mouse, is on top at its centre, and its hit rectangle is the drawn pill (computed; a real click is not made)", "PR-45")
		end
		return out
	end })

---------------------------------------------------------------------------
-- a_rider_checks: Trips count, the celebration card, a price tag and its aura
---------------------------------------------------------------------------

local function tripRow(n, unpaid)
	return { at = 1700000000 + n * 86400, driver = "Demo Driver " .. n, driverKey = "demo driver " .. n, dest = "Orgrimmar", price = 5000 * n,
		stars = 5, unpaid = unpaid or nil }
end

-- the function the tour replaced with a sink, as it was before (the tour keeps it to put back)
local function originalOf(tbl, key)
	local t = K.tour()
	for _, s in ipairs(t and type(t.saved) == "table" and t.saved or {}) do
		if s[1] == tbl and s[2] == key and type(s[3]) == "function" then return s[3] end
	end
	return tbl[key]
end

local PRICES = { 100, 5000, 25000, 120000, 9990000 }
local function overlaps(a, b)
	return not (a.r <= b.l + 0.5 or b.r <= a.l + 0.5 or a.t <= b.b + 0.5 or b.t <= a.b + 0.5)
end

screen({ id = "a_rider_checks", side = "rider",
	title = "Trips: the count is paid rides only, the celebration card opens Trips, a map price tag is clear of its glow",
	covers = { any = { verify = { "PR-116", "PR-115", "PR-48" } } },
	run = runOf("trips"),
	post = function(W)
		local d = data()
		d.rc = {}
		local rc = d.rc
		local UI = W.UI
		-- PR-116: three paid trips and two unpaid
		guarded(rc, "trips", function()
			local TM = modOf(W, "UI.Rider.Trips")
			local tr = TM and fn(TM, "view") and TM.view()
			if type(W.db) ~= "table" or type(tr) ~= "table" or not fn(W, "RebuildTotals") or not fn(UI, "UpdateTrips") then rc.trips = { none = true } return end
			local oldRides, oldTotals = W.db.rides, W.db.totals
			W.db.rides = { tripRow(1), tripRow(2, true), tripRow(3), tripRow(4, true), tripRow(5) }
			W.db.totals = nil
			local t = {}
			local okR, errR = pcall(W.RebuildTotals)
			if okR then
				pcall(UI.UpdateTrips)
				t.count = textOf(tr.hCount)
				local s = fn(W, "Stats") and W.Stats()
				t.stats = type(s) == "table" and num(s.rides) or nil
				local tp = fn(W, "TierProgress") and { W.TierProgress() }
				t.tier = tp and num(tp[2]) or nil
			else
				t.err = tostring(errR)
			end
			W.db.rides, W.db.totals = oldRides, oldTotals
			pcall(UI.UpdateTrips)
			rc.trips = t
		end)
		-- PR-115: the celebration card, from another tab; its own OnClick
		guarded(rc, "pop", function()
			local st = uiState(W)
			if not st or not fn(UI, "Celebrate") or not fn(UI, "ShowNextPop") or not fn(UI, "SelectTab") then rc.pop = { none = true } return end
			UI.SelectTab("Ride")
			local sinkPop, sinkCelebrate = UI.ShowNextPop, UI.Celebrate
			local realPop, realCelebrate = originalOf(UI, "ShowNextPop"), originalOf(UI, "Celebrate")
			UI.ShowNextPop, UI.Celebrate = realPop, realCelebrate
			local okC, errC = pcall(realCelebrate, "firstride", { "firstride" })
			local pop = st.pop
			local p = { okC = okC, err = not okC and tostring(errC) or nil, shown = shown(pop) }
			if p.shown then
				local click = script(pop, "OnMouseUp") or script(pop, "OnClick")
				pop.since = nil -- (3.0.0: the card takes no click in its first 0.4 s)
				if click then
					local okK, errK = pcall(click, pop, "LeftButton", false)
					p.clicked, p.errK = okK, not okK and tostring(errK) or nil
				else
					p.noClick = true
				end
				p.tab = st.tab
				p.open = fn(UI, "IsShown") and UI.IsShown() == true
				pcall(pop.Hide, pop)
			end
			-- the tour's sinks are back exactly as they were
			UI.ShowNextPop, UI.Celebrate = sinkPop, sinkCelebrate
			rc.pop = p
		end)
		-- PR-48: a scratch pin, each price: the tag is clear of the aura frame
		guarded(rc, "pin", function()
			local PM = modOf(W, "UI.Map.Pins")
			local upf = rawget(_G, "UIParent")
			if not (PM and fn(PM, "NewPin") and fn(PM, "Paint") and type(upf) == "table" and type(rawget(_G, "CreateFrame")) == "function") then rc.pin = { none = true } return end
			local holder = L.pinHolder
			if not holder then
				holder = CreateFrame("Frame", nil, upf)
				holder:SetSize(600, 400)
				holder:SetPoint("CENTER", upf, "CENTER", 0, 0)
				L.pinHolder = holder
			end
			holder:Show()
			local up = num(callm(upf, "GetEffectiveScale")) or 1
			local pin = L.pinScratch
			if not pin then
				pin = PM.NewPin(holder)
				pin:SetPoint("CENTER", holder, "CENTER", 0, 0)
				L.pinScratch = pin
			end
			pin:Show()
			pin.key, pin.nx, pin.ny = "labcheck", 0.5, 0.5
			local rows = {}
			for _, price in ipairs(PRICES) do
				local okP, errP = pcall(PM.Paint, pin, { key = "labcheck", name = "Lab Check", service = "Z", state = "open", price = price, dest = "Ratchet", team = 1, seats = 4 }, true, 0, false)
				local ring = type(pin.auraRing) == "table" and pin.auraRing.frame
				local row = { price = price, ok = okP, err = not okP and tostring(errP) or nil }
				if okP and shown(pin.tag) and type(ring) == "table" and shown(ring) then
					local tr, ar = rectOf(pin.tag, up), rectOf(ring, up)
					if tr and ar then row.over = overlaps(tr, ar) row.measured = true end
				end
				rows[#rows + 1] = row
			end
			holder:Hide()
			rc.pin = { rows = rows }
		end)
		return true
	end,
	verify = function()
		local rc = data().rc
		if not rc then return "skip", "the Trips screen did not set up" end
		local out = {}
		local function bad(key, name, step)
			local x = rc[key]
			if type(x) == "table" and x.broke then out[#out + 1] = result(name, "look", "the check itself broke: " .. x.broke, step) return true end
			if type(x) ~= "table" or x.none then out[#out + 1] = result(name, "skip", "this Wuber has no such widget the check knows", step) return true end
			return false
		end
		if not bad("trips", "Trips count is paid rides only", "PR-116") then
			local t = rc.trips
			if t.err then out[#out + 1] = result("Trips count is paid rides only", "look", "the totals could not be worked out: " .. t.err, "PR-116")
			elseif t.count == "3 trips" and t.stats == 3 and (t.tier == nil or t.tier == 3) then
				out[#out + 1] = result("Trips count is paid rides only", "pass", "5 trips saved, 2 unpaid: the Trips page says 3 trips and 3 rides (put back after)", "PR-116")
			else
				out[#out + 1] = result("Trips count is paid rides only", "look", ("5 trips saved, 2 unpaid: the Trips list says %s, the stats count %s rides, the level counts %s (3 paid rides expected)"):format(
					tostring(t.count), tostring(t.stats), tostring(t.tier)), "PR-116")
			end
		end
		if not bad("pop", "celebration card opens Trips", "PR-115") then
			local p = rc.pop
			if not p.okC then out[#out + 1] = result("celebration card opens Trips", "look", "the card could not be raised: " .. tostring(p.err), "PR-115")
			elseif not p.shown then out[#out + 1] = result("celebration card opens Trips", "skip", "the card did not show (held for a ride or combat)", "PR-115")
			elseif p.noClick then out[#out + 1] = result("celebration card opens Trips", "look", "the card has no click handler", "PR-115")
			elseif p.clicked == false then out[#out + 1] = result("celebration card opens Trips", "look", "the card's click broke: " .. tostring(p.errK), "PR-115")
			elseif p.tab == "Trips" and p.open then out[#out + 1] = result("celebration card opens Trips", "pass", "the card's own click opened Wuber on Trips (the click is made on its handler, not with a real mouse)", "PR-115")
			else out[#out + 1] = result("celebration card opens Trips", "look", ("after the card's click Wuber is on the %s tab, %s"):format(tostring(p.tab), p.open and "open" or "not open"), "PR-115") end
		end
		if not bad("pin", "price tag clear of its glow", "PR-48") then
			local worst, n, errs = {}, 0, {}
			for _, r in ipairs(rc.pin.rows) do
				if not r.ok then errs[#errs + 1] = r.err
				elseif r.measured then
					n = n + 1
					if r.over then worst[#worst + 1] = tostring(r.price) end
				end
			end
			if #errs > 0 then out[#out + 1] = result("price tag clear of its glow", "look", "a pin could not be painted: " .. tostring(errs[1]), "PR-48")
			elseif n == 0 then out[#out + 1] = result("price tag clear of its glow", "skip", "the scratch pin showed no price tag and aura frame to measure", "PR-48")
			elseif #worst > 0 then out[#out + 1] = result("price tag clear of its glow", "look", "the price tag lies over its pin's aura frame at these prices (copper): " .. table.concat(worst, ", "), "PR-48")
			else out[#out + 1] = result("price tag clear of its glow", "pass", ("a price tag does not touch its pin's aura frame at %d prices (1s to 999g)"):format(n), "PR-48") end
		end
		return out
	end })

---------------------------------------------------------------------------
-- PR-76: saved data survived a restart (passive)
---------------------------------------------------------------------------
-- At PLAYER_LOGOUT: a canonical text of WuberDB (keys sorted, numbers as %.14g) is hashed twice (two moduli) and kept in
-- WuberLabDB.savedSum, per top-level key as well. At the next load of the Lab (ADDON_LOADED, after Wuber has filled its defaults
-- and before any login code has run) the same is worked out again and compared: the same -> pass, any difference -> look, naming the
-- top-level keys that differ. The kept sum is used once (a crash then gives "no sum", not a false look). A different Wuber version
-- between the two is not judged (the new version may add default keys). Result: WuberLabDB.autoCheck.steps["PR-76"] and a row in its
-- results (and again at the end of every Auto check, which replaces that table), plus the Game facts entry "PR-76".

local MOD_A, MOD_B = 2147483629, 2147483587
local function hashText(t)
	local a, b = 7, 11
	for i = 1, #t do
		local c = t:byte(i)
		a = (a * 131 + c) % MOD_A
		b = (b * 137 + c + i % 7) % MOD_B
	end
	return ("%d:%d:%d"):format(#t, a, b)
end
local function canon(v, out, seen, depth)
	local ty = type(v)
	if ty == "string" then
		out[#out + 1] = ("%q"):format(v)
	elseif ty == "number" then
		out[#out + 1] = ("%.14g"):format(v)
	elseif ty == "boolean" then
		out[#out + 1] = v and "true" or "false"
	elseif ty == "table" then
		if seen[v] or depth > 30 then out[#out + 1] = "<cycle>" return end
		seen[v] = true
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b)
			local ta, tb = type(a), type(b)
			if ta ~= tb then return ta < tb end
			if ta == "number" or ta == "string" then return a < b end
			return tostring(a) < tostring(b)
		end)
		out[#out + 1] = "{"
		for _, k in ipairs(keys) do
			out[#out + 1] = "["
			canon(k, out, seen, depth + 1)
			out[#out + 1] = "]="
			canon(v[k], out, seen, depth + 1)
			out[#out + 1] = ","
		end
		out[#out + 1] = "}"
		seen[v] = nil
	else
		out[#out + 1] = "<" .. ty .. ">"
	end
end
-- { all = hash of everything, keys = { top-level key -> hash } }
function L.SavedSum(db)
	if type(db) ~= "table" then return nil end
	local out = {}
	canon(db, out, {}, 0)
	local sum = { all = hashText(table.concat(out)), keys = {} }
	for k, v in pairs(db) do
		local o = {}
		canon(v, o, {}, 1)
		sum.keys[tostring(k)] = hashText(table.concat(o))
	end
	return sum
end

local function wuberVersion()
	local W = L.W and L.W()
	return W and str(W.VERSION) or nil
end

-- compare a kept sum with the saved data now -> status, detail
function L.SavedCompare(kept, db, version)
	if type(kept) ~= "table" or type(kept.sum) ~= "table" then return nil, "no checksum was kept at the last logout" end
	if kept.wuber and version and kept.wuber ~= version then return nil, ("Wuber changed from %s to %s since the last logout"):format(tostring(kept.wuber), tostring(version)) end
	local now = L.SavedSum(db)
	if not now then return "look", "WuberDB is not a table now" end
	if now.all == kept.sum.all then return "pass", "WuberDB read back as it was at the last logout (checksum " .. now.all .. ")" end
	local diff = {}
	for k, h in pairs(now.keys) do if kept.sum.keys[k] ~= h then diff[#diff + 1] = k end end
	for k in pairs(kept.sum.keys) do if now.keys[k] == nil then diff[#diff + 1] = k end end
	table.sort(diff)
	return "look", "WuberDB differs from the last logout in: " .. (#diff > 0 and table.concat(diff, ", ") or "its shape") .. " (checksum " .. now.all .. ", was " .. kept.sum.all .. ")"
end

local PR76 = "saved data survived a restart"
-- the result in the last Auto check's saved table, so the report shows it
local function putResult(status, detail)
	local db = L.db
	if type(db) ~= "table" then return end
	db.savedSurvived = { status = status, detail = detail, at = L.Epoch and L.Epoch() or 0, wuber = wuberVersion() }
	local ac = db.autoCheck
	if type(ac) == "table" then
		ac.steps = type(ac.steps) == "table" and ac.steps or {}
		ac.results = type(ac.results) == "table" and ac.results or {}
		ac.steps["PR-76"] = status
		local row
		for _, r in ipairs(ac.results) do if r.id == "a_saved_survived" then row = r break end end
		if not row then row = { id = "a_saved_survived", view = "login", kind = PR76 } ac.results[#ac.results + 1] = row end
		row.status, row.detail, row.steps = status, tostring(detail):sub(1, 900), "PR-76"
	end
end
function L.SavedPut(status, detail) putResult(status, detail) end

function L.SavedAtLogout()
	local db = L.db
	if type(db) ~= "table" then return false end
	local sum = L.SavedSum(rawget(_G, "WuberDB"))
	if not sum then db.savedSum = nil return false end
	db.savedSum = { sum = sum, wuber = wuberVersion(), at = L.Epoch and L.Epoch() or 0 }
	return true
end

function L.SavedAtLoad()
	local db = L.db
	if type(db) ~= "table" then return nil end
	local kept = db.savedSum
	db.savedSum = nil -- used once
	local status, detail = L.SavedCompare(kept, rawget(_G, "WuberDB"), wuberVersion())
	if not status then
		L.Log("auto", "saved data check not judged: " .. tostring(detail))
		return nil, detail
	end
	putResult(status, detail)
	L.Log("auto", ("%s %s %s: %s"):format(status == "look" and "LOOK" or status, "a_saved_survived", "login", detail))
	local G = L.GameFacts
	if type(G) == "table" and fn(G, "Put") then pcall(G.Put, "PR-76", PR76 .. ": " .. status .. " - " .. detail, { status = status }) end
	return status, detail
end

L.On("PLAYER_LOGOUT", function() pcall(L.SavedAtLogout) end)
L.On("ADDON_LOADED", function(name)
	if L.plain(name) ~= "WuberLab" then return end
	pcall(L.SavedAtLoad)
	-- an Auto check replaces autoCheck at its end: put the result in again (GameFacts.lua's instant part runs at the end of a run)
	local inst = L.GameFactsInstant
	if type(inst) == "function" and not L.savedWrapped then
		L.savedWrapped = true
		L.GameFactsInstant = function(...)
			local r = inst(...)
			local s = L.db and L.db.savedSurvived
			if type(s) == "table" and s.status then pcall(putResult, s.status, s.detail) end
			return r
		end
	end
end)


---------------------------------------------------------------------------
-- a_paused_clicks (T243-2, passive): the big button left in a fight
---------------------------------------------------------------------------
-- In a fight the big Drive button cannot be moved, hidden or made mouse-free, and "Paused during combat" must never be drawn off
-- its place or take the clicks of what lies under it. This check NEVER enters combat and changes nothing (getters only): it takes a
-- reading 1.5 and 6 seconds into any fight the player is in anyway (PLAYER_REGEN_DISABLED), keeps the worst, and the Auto check row
-- reports the last one. With no fight read since the Lab loaded, the row says "needs combat: skipped".
--   1. a label that is drawn (alpha above 0, its words "Paused during combat") lies inside the button's box, and the button lies on
--      the Drive slot it belongs to;
--   2. otherwise (the look is off: the slot was left), no shown Wuber control whose centre lies under the button has the button as
--      the top mouse-enabled Wuber frame at that centre (a click on it reaches the window, not the button).
local PAUSED = "Paused during combat"
local PAUSED_STEP = "T243-2"
local function inBox(r, box, slack)
	return r.l >= box.l - slack and r.r <= box.r + slack and r.b >= box.b - slack and r.t <= box.t + slack
end
function L.PausedRead()
	local W = L.W and L.W()
	local b = rawget(_G, "WuberDriveButton")
	if type(W) ~= "table" or type(b) ~= "table" then return "skip", "this Wuber has no big Drive button" end
	if not shown(b) then return "skip", "the big button is not shown" end
	local upf = rawget(_G, "UIParent")
	local up = num(callm(upf, "GetEffectiveScale")) or 1
	local br = rectOf(b, up)
	if not br then return "skip", "the big button has no place yet" end
	local title = rawget(b, "title")
	local alpha = num(callm(b, "GetAlpha")) or 1
	if alpha > 0 and textOf(title) == PAUSED then
		local tr = rectOf(title, up)
		if not tr then return "skip", "the label has no place yet" end
		if not inBox(tr, br, 1) then return "look", "the label is drawn off the button's box" end
		local DR = W.Drive
		local dockedFn = type(DR) == "table" and type(DR.Button) == "table" and fn(DR.Button, "Docked") and DR.Button.Docked
		if dockedFn and dockedFn() ~= true then
			return "pass", "the label lies on the floating button"
		end
		local D = W.Driver
		local slot = type(D) == "table" and type(D.ui) == "table" and type(D.ui.console) == "table" and D.ui.console.slot
		local sr = type(slot) == "table" and rectOf(slot, up)
		if sr and not (math.abs(sr.l - br.l) <= 2 and math.abs(sr.b - br.b) <= 2) then
			return "look", "the label is drawn but the button is not on the Drive slot (the window was moved)"
		end
		return "pass", "the label lies on the button, and the button on the Drive slot"
	end
	local st = uiState(W)
	local win = st and st.win
	if not (win and shown(win)) then return "pass", "the look is off and Wuber's window is shut: nothing of Wuber lies under the button" end
	local w = gather(W)
	local n, bad = 0, nil
	for _, f in ipairs(w.list) do
		if n >= 60 or bad then break end
		if f ~= b and not within(w, f, b) and within(w, f, win) and isTrue(f, "IsMouseEnabled") and isTrue(f, "IsVisible") then
			local r = rectOf(f, w.up)
			if r then
				local cx, cy = (r.l + r.r) / 2, (r.b + r.t) / 2
				if cx >= br.l and cx <= br.r and cy >= br.b and cy <= br.t then
					n = n + 1
					local top = framesAt(w, cx, cy)[1]
					if top and within(w, top, b) then bad = ("the top Wuber frame at the centre of %s is the big button"):format(nameOfFrame(f)) end
				end
			end
		end
	end
	if bad then return "look", "the big button, left behind in the fight, takes the click meant for a Wuber control: " .. bad end
	return "pass", ("the look is off and %d Wuber control(s) lie under the button's place, none with the button on top"):format(n)
end

local function pausedKeep(status, detail)
	local db = L.db
	if type(db) ~= "table" then return end
	local was = db.pausedClicks
	if type(was) == "table" and was.status == "look" and was.fight == L.pausedFight and status ~= "look" then return end -- the worst of this fight stays
	db.pausedClicks = { status = status, detail = tostring(detail):sub(1, 600), at = L.Epoch and L.Epoch() or 0, fight = L.pausedFight }
end
function L.PausedSample()
	local ok, status, detail = pcall(L.PausedRead)
	if not ok then status, detail = "look", "the check itself broke: " .. tostring(status):sub(1, 200) end
	if status == "skip" then return status, detail end
	pausedKeep(status, detail)
	return status, detail
end
L.On("PLAYER_REGEN_DISABLED", function()
	L.pausedFight = (L.pausedFight or 0) + 1
	local mine = L.pausedFight
	local function again() if mine == L.pausedFight then pcall(L.PausedSample) end end
	L.After(1.5, again)
	L.After(6, again)
end)

screen({ id = "a_paused_clicks", side = "driver", noWin = true, maxWait = 3,
	title = "Big button in a fight: the paused label stays on its button and no click on a Wuber control is lost to it (read, never made)",
	covers = { any = { verify = { PAUSED_STEP } } },
	run = function(W)
		local db = L.db
		if not (type(db) == "table" and type(db.pausedClicks) == "table") then return "needs combat: skipped" end
		return true
	end,
	verify = function()
		local s = L.db and L.db.pausedClicks
		if type(s) ~= "table" or not s.status then return "skip", "needs combat: skipped" end
		return { result("paused button in a fight", s.status, s.detail .. " (read in a fight on this login; nothing was pressed)", PAUSED_STEP) }
	end })

---------------------------------------------------------------------------
-- (job 2904) What the 2.4.4 round changed, walked by the Auto check: screens the tour did not reach, and the WATCH list
---------------------------------------------------------------------------
-- a_bird_card: Wuber's own "Skip the bird" card (the Book pill and the x; no "Don't show again" link) beside a stand-in for the flight map. The tour keeps
-- it behind a gate (it needs the flight map or a stand-in); the Auto check takes the stand-in version, hands off. Skipped, with the
-- reason, when the game has its own flight map open or no flight from here is long enough for a summon to beat it.
local function gatedShot(id)
	for _, g in ipairs(L.PHOTO_GATED or {}) do if g.id == id then return g end end
	return nil
end
screen({ id = "a_bird_card", side = "rider", noWin = true, maxWait = 6,
	title = "Skip the bird: Wuber's own card (the Book pill alone, the x and its tooltip, the card is whole)",
	run = function(W, view)
		local g = gatedShot("bird_card_text")
		if not g then return "the tour has no bird_card_text shot" end
		local need = g.need and g.need(W)
		if need ~= true and need ~= nil then return tostring(need) end
		return g.run(W, view)
	end })

-- a_retire_card: the Drive console's card for a character that still has the old summoning addon on (#248): the card shows, its
-- "Switch it off and reload" pill's tooltip is read (the checks hover every shown pill). Nothing is pressed: that pill would switch
-- the other addon off.
screen({ id = "a_retire_card", side = "driver", maxWait = 6,
	title = "Drive console: the old summoning addon's card, its Switch it off pill and tooltip (hovered, never pressed)",
	run = function(W, view)
		local s = tourScreen("console_open")
		if not s then return "the tour has no screen console_open" end
		local DR = W.Drive
		if type(DR) ~= "table" or type(W.db) ~= "table" then return "no Drive module" end
		local r = s.run(W, view)
		-- after the console's own set-up (it puts the tour's stubs in place first): the old addon is on and its data was copied in
		K.stub(DR, "Lock", function() return "rr" end)
		if type(W.db.drive) ~= "table" then W.db.drive = {} end
		W.db.drive.imported = W.db.drive.imported or { at = 1 }
		W.db.drive.rrCard = nil
		local D = W.Driver
		if fn(D, "RefreshNow") then pcall(D.RefreshNow) end
		return r
	end,
	verify = function(W, view, X)
		local S = X.scan(W)
		local card = X.find(S, "Your old summoning addon is still on", true)
		if not card then return "look", "the card for the old summoning addon did not show (Lock rr, data imported)" end
		local go = X.find(S, "Switch it off and reload", true)
		if not go then return "look", "the Switch it off and reload pill is not drawn" end
		return "pass", "the old addon's card and its pill are drawn"
	end })

-- a variant of an Auto check screen with its state made first: the same set-up, the same checks
local function variant(baseId, id, title, pre, extra)
	local base
	for _, s in ipairs(SCREENS) do if s.id == baseId then base = s end end
	if not base then return nil end
	local s = {}
	for k, v in pairs(base) do s[k] = v end
	s.id, s.title, s.covers, s.steps = id, title, nil, nil
	for k, v in pairs(extra or {}) do s[k] = v end
	s.run = function(W, view)
		pre(W)
		return base.run(W, view)
	end
	return screen(s)
end
-- a_settings_adv: Settings home in Advanced mode: the Report a bug card (its tooltip's words changed, #2884 round)
variant("a_set_riding", "a_hidden_row", "Settings > Riding with one hidden driver: the Hidden drivers row and its Show all pill",
	function(W) if type(W.db) == "table" then W.db.hidden = { ["demo-realm"] = true } end end)
local advBase = tourScreen("settings")
if advBase then
	local s = {}
	for k, v in pairs(advBase) do s[k] = v end
	s.id, s.title, s.auto, s.covers = "a_settings_adv", "Settings home in Advanced mode: every card, the Report a bug card's tooltip", true, nil
	s.run = function(W, view)
		if type(W.db) == "table" then W.db.advanced = true end
		return advBase.run(W, view)
	end
	SCREENS[#SCREENS + 1] = s
end
-- a_coach_2: the first-open tip "Pick a driver" (its words changed)
screen({ id = "a_coach_2", side = "rider", maxWait = 6,
	title = "First-open tip 2 of 5: Pick a driver",
	run = function(W)
		local UI = W.UI
		if not (type(UI) == "table" and fn(UI, "CoachStep") and fn(UI, "ReplayCoach")) then return "no coach in this Wuber" end
		P.homeBase(W, P.demoDrivers())
		if type(W.Drive) == "table" then K.stub(W.Drive, "Busy", function() return false end) end -- (as a_replay_tips)
		if type(W.db) == "table" then W.db.coach = false end
		if fn(UI, "Show") then pcall(UI.Show, "home") end
		pcall(UI.ReplayCoach)
		data().coach = { t0 = clock() }
		return true
	end,
	-- the tips start on a timer after Replay: go to the second one once the first is up, then let it settle
	ready = function(W)
		local d = data().coach
		if not d or d.done then return true end
		local ui = W.UI and W.UI.state
		local up = type(ui) == "table" and ui.coaching and type(ui.coach) == "table" and shown(ui.coach)
		if up and not d.went then
			pcall(W.UI.CoachStep, 2)
			d.went, d.t1 = true, clock()
			return false
		end
		if d.went and clock() - d.t1 >= 0.6 then d.done = true return true end
		if clock() - d.t0 > 4 then d.done = true return true end
		return false
	end })

-- a_tip_<id>: a first-open tip card whose words changed, shown as the login tip card (the tour's tipcard shot, with this tip as the
-- longest one): the card is whole and every line is drawn, not cut
for _, tid in ipairs({ "skip_the_bird", "drive_setup" }) do
	screen({ id = "a_tip_" .. tid, side = "rider", maxWait = 6,
		title = "Login tip card for the tip " .. tid .. " (its words changed in 2.4.4)",
		run = function(W, view)
			local s = tourScreen("tipcard")
			if not s then return "the tour has no screen tipcard" end
			local Tips, TT = modOf(W, "UI.Tips"), modOf(W, "UI.TipTexts")
			local tip
			for _, t in ipairs(TT and type(TT.list) == "table" and TT.list or {}) do if t.id == tid then tip = t end end
			if not tip then return "no tip " .. tid end
			if type(Tips) ~= "table" then return "no UI.Tips" end
			K.stub(Tips, "Longest", function() return tip end)
			return s.run(W, view)
		end })
end

---------------------------------------------------------------------------
-- a_pulse_ring: the "Waiting for riders" ring pulses once every 3 s (the play test said it flashed)
---------------------------------------------------------------------------
-- The open console with nobody in the list: the real game times the ring's alpha for about 9 s. Each time the alpha jumps up from a
-- faded ring a new ring starts; the gaps between starts must be about 3 s, with one ring only. Local only: no chat, no network, no click.
local RING_WATCH = 9.0
screen({ id = "a_pulse_ring", side = "driver", maxWait = 16,
	title = "Driver console: the Waiting for riders ring starts once every 3 seconds",
	run = function(W)
		data().ring = { phase = 0, starts = {}, samples = 0 }
		local r = runOf("console_open")(W)
		if r ~= true then return r end
		local DR = W.Drive
		if type(DR) == "table" and fn(DR, "Sorted") then K.stub(DR, "Sorted", function() return {} end) end
		local D = W.Driver
		if type(D) == "table" and fn(D, "RefreshNow") then D.RefreshNow() end
		return true
	end,
	ready = function(W)
		local d = data().ring
		if not d or d.phase == 2 then return true end
		local D = W.Driver
		local v = type(D) == "table" and type(D.ui) == "table" and D.ui.console or nil
		local pulse = type(v) == "table" and type(v.empty) == "table" and v.empty.pulse or nil
		local t = clock()
		if not d.t0 then d.t0 = t end
		guarded(d, "err", function()
			if type(pulse) ~= "table" or type(pulse.rings) ~= "table" or not pulse.rings[1] then d.none = true return end
			d.rings = #pulse.rings
			d.period = num(pulse.period)
			local a = num(callm(pulse.rings[1], "GetAlpha")) or 0
			d.samples = d.samples + 1
			d.peak = math.max(d.peak or 0, a)
			-- a start: the alpha rises again after it had faded (below a third of the peak so far)
			if d.last and a > d.last + 0.08 and d.low then
				d.starts[#d.starts + 1] = t
				d.low = false
			end
			if a < (d.peak or 0) / 3 then d.low = true end
			d.last = a
		end)
		if d.none or d.err or t - d.t0 >= RING_WATCH then d.phase = 2 return true end
		return false
	end,
	verify = function()
		local d = data().ring
		if not d then return "skip", "the console did not set up" end
		if d.err then return "look", "the check itself broke: " .. tostring(d.err.broke) end
		if d.none then return "skip", "no Waiting for riders ring on the console (UI.Driver ui.console.empty.pulse)" end
		if (d.peak or 0) <= 0 then return "skip", "the ring never showed any alpha (Reduce motion on, or the console is not open)" end
		local out = {}
		if d.rings ~= 1 then
			out[#out + 1] = result("one ring", "look", "the pulse has " .. tostring(d.rings) .. " rings, not one", nil)
		else
			out[#out + 1] = result("one ring", "pass", "the pulse has one ring", nil)
		end
		local n = #d.starts
		if n < 2 then
			out[#out + 1] = result("ring every 3 s", "look", ("only %d ring start(s) in %.0f s (%d samples, peak alpha %.2f): too slow or not measurable"):format(n, RING_WATCH, d.samples, d.peak or 0), nil)
		else
			local gap = (d.starts[n] - d.starts[1]) / (n - 1)
			if gap >= 2.6 and gap <= 3.4 then
				out[#out + 1] = result("ring every 3 s", "pass", ("a ring starts every %.2f s (%d starts, peak alpha %.2f)"):format(gap, n, d.peak or 0), nil)
			else
				out[#out + 1] = result("ring every 3 s", "look", ("a ring starts every %.2f s, not about 3 s (%d starts)"):format(gap, n), nil)
			end
		end
		return out
	end })

---------------------------------------------------------------------------
-- a_pulse_map: the rider Home map's you-dot ring pulses once every 3 s (the play test said the map pulse was too fast)
---------------------------------------------------------------------------
-- Same timing as a_pulse_ring, read from the Home map's you dot (UI state screens.home.map.me.pulse). Local only: no chat, no network, no click.
screen({ id = "a_pulse_map", side = "rider", maxWait = 16,
	title = "Home map: the you-dot ring starts once every 3 seconds",
	run = function(W)
		data().mring = { starts = {}, samples = 0 }
		return runOf("home_empty")(W)
	end,
	ready = function(W)
		local d = data().mring
		if not d or d.done then return true end
		local st = type(W.UI) == "table" and W.UI.state
		local hs = type(st) == "table" and type(st.screens) == "table" and st.screens.home
		local m = type(hs) == "table" and hs.map
		local pulse = type(m) == "table" and type(m.me) == "table" and m.me.pulse or nil
		local t = clock()
		if not d.t0 then d.t0 = t end
		guarded(d, "err", function()
			if type(pulse) ~= "table" or type(pulse.rings) ~= "table" or not pulse.rings[1] then d.none = true return end
			d.rings = #pulse.rings
			local a = num(callm(pulse.rings[1], "GetAlpha")) or 0
			d.samples = d.samples + 1
			d.peak = math.max(d.peak or 0, a)
			if d.last and a > d.last + 0.08 and d.low then
				d.starts[#d.starts + 1] = t
				d.low = false
			end
			if a < (d.peak or 0) / 3 then d.low = true end
			d.last = a
		end)
		if d.none or d.err or t - d.t0 >= RING_WATCH then d.done = true return true end
		return false
	end,
	verify = function()
		local d = data().mring
		if not d then return "skip", "the Home screen did not set up" end
		if d.err then return "look", "the check itself broke: " .. tostring(d.err.broke) end
		if d.none then return "skip", "no you-dot ring on the Home map (UI.state.screens.home.map.me.pulse)" end
		if (d.peak or 0) <= 0 then return "skip", "the ring never showed any alpha (Reduce motion on, or the map is not showing)" end
		local out = {}
		if d.rings ~= 1 then
			out[#out + 1] = result("one ring", "look", "the map pulse has " .. tostring(d.rings) .. " rings, not one", nil)
		else
			out[#out + 1] = result("one ring", "pass", "the map pulse has one ring", nil)
		end
		local n = #d.starts
		if n < 2 then
			out[#out + 1] = result("map ring every 3 s", "look", ("only %d ring start(s) in %.0f s (%d samples, peak alpha %.2f): too slow or not measurable"):format(n, RING_WATCH, d.samples, d.peak or 0), nil)
		else
			local gap = (d.starts[n] - d.starts[1]) / (n - 1)
			if gap >= 2.6 and gap <= 3.4 then
				out[#out + 1] = result("map ring every 3 s", "pass", ("a ring starts every %.2f s (%d starts, peak alpha %.2f)"):format(gap, n, d.peak or 0), nil)
			else
				out[#out + 1] = result("map ring every 3 s", "look", ("a ring starts every %.2f s, not about 3 s (%d starts)"):format(gap, n), nil)
			end
		end
		return out
	end })

-- the WATCH list (AutoCheck.lua): each thing the round changed, the words that must appear on a walked screen or in a tooltip, and the
-- screens that walk it. "tip": a tooltip a hover opened; "text": a drawn text. Judged at the end of a whole run.
local function watch(id, what, words, screens, on, steps)
	L.AUTO_WATCH[#L.AUTO_WATCH + 1] = { id = id, what = what, words = words, screens = screens, on = on, steps = steps }
end
watch("w259", "#259 World view: continent names", { "Eastern Kingdoms", "Kalimdor" }, { "worldmap", "worldmap_sea" }, "text")
watch("w260", "#260 Drive queue rows and the floating bar", nil, { "console_open", "float_queued", "float_queued_member", "customers_queued" })
watch("w261", "#261 Settings: Replay and Reset place buttons", { "Replay" }, { "a_set_window", "a_pos_reset" }, "text")
watch("w262", "#262 Places sheet: Where I stand", { "Where I stand" }, { "sheet_places" }, "text")
watch("w263", "#263 Home search: the Drivers to title", nil, { "home_search_long", "a_home_long", "home_search" })
watch("w264", "#264 Earnings: the target value", { "/ hour" }, { "earnings" }, "text")
watch("w266", "#266 Settings: Always narrow", { "Always narrow" }, { "a_set_window", "a_wide_reset" }, "text")
watch("w268", "#268 Bounty card: the Custom pick", { "Custom" }, { "home_bounty" }, "text")
watch("w265", "#265 Help: the whispers lines", { "Whispers are the backup" }, { "help" }, "text")
watch("w265b", "#265 Help: Wuber adds the [Wuber] tag", { "Wuber adds the [Wuber] tag" }, { "help" }, "text")
watch("w267", "#267 Messages lines (no-click promise)", { "Messages lines" }, { "a_welcome", "help" }, "text")
watch("w270", "#270 Group card sub line", nil, { "home_gf", "home_gf_busy", "gf_console_none" })
watch("w272", "#272 queue owes words", nil, { "float_summon_held", "console_summon_long" })
watch("w249", "#249 Group Finder note sheet", nil, { "sheet_gf_list" })
watch("w255", "#255 Big Drive button clear of the phone's controls", nil, { "earnings", "customers", "crew", "messages" })
watch("w248", "#248 Retire pill tooltip: type /reload", { "type /reload" }, { "a_retire_card" }, "tip")
watch("wcoach", "Coach tip: Click a card to see the fare", { "Click a card to see the fare, then Request summon" }, { "a_coach_2" }, "text")
watch("wcoachskip", "Coach: Skip tips tooltip", { "Settings > Riding > Tips > Replay" }, { "a_replay_tips" }, "tip")
watch("wwizard", "Crew wizard: Send offers tooltip", { "Yes or No thanks" }, { "wizard_noanswer_long", "crew_noanswer_long", "wizard_summoner" }, "tip")
watch("wbugcard", "Settings: Report a bug card's tooltip", { "player 1" }, { "a_settings_adv" }, "tip")
watch("whidden", "Settings: Hidden drivers row tooltip", { "In Advanced mode, right-click" }, { "a_hidden_row" }, "tip")
watch("wwhisper", "Settings: whisper Button tooltip", { "if your whispers do not go through" }, { "a_set_driving" }, "tip")
watch("wscale", "Settings: big button size and Fit tooltips", { "small screens" }, { "a_set_driving", "settings_merged_big" }, "tip")
watch("wkeep", "Settings: keep the big button tooltip", { "whether or not anyone is in your list" }, { "a_set_driving", "settings_merged_big" }, "tip")
watch("whelpfoot", "Help footer: the Messages lines you switch on", { "Messages lines you switch on" }, { "help" }, "text")
watch("wnews", "What's new 2.4.7: Lowest price I accept", { "Lowest price I accept" }, { "whatsnew_list" }, "text")
watch("wtipbird", "Tip skip_the_bird: the card that says Summon ... Fly", { "the card that says" }, { "a_tip_skip_the_bird" }, "text")
watch("wtipdrive", "Tip drive_setup: Set up driving", { "Set up driving" }, { "a_tip_drive_setup" }, "text")

---------------------------------------------------------------------------
-- 2.6.3 automated checks (moved from manual StepsData.lua into /lab auto)
---------------------------------------------------------------------------
-- Each check is strictly local (no network, no combat, no protected calls), puts WuberDB back
-- cleanly, and states clearly in its report what it proved.

do
	local function visibleTexts(root)
		local out, seen = {}, {}
		local function walk(f, depth)
			if type(f) ~= "table" or seen[f] or depth > 25 then return end
			seen[f] = true
			if callm(f, "IsShown") ~= true then return end
			local regs = { callm(f, "GetRegions") }
			for _, r in ipairs(regs) do
				if type(r) == "table" and callm(r, "GetObjectType") == "FontString" and callm(r, "IsShown") == true then
					local t = textOf(r)
					if t and t ~= "" then out[#out + 1] = t end
				end
			end
			local kids = { callm(f, "GetChildren") }
			for _, c in ipairs(kids) do walk(c, depth + 1) end
		end
		walk(root, 0)
		return out
	end

	local function hasText(list, needle)
		for _, t in ipairs(list) do
			if t:find(needle, 1, true) then return true end
		end
		return false
	end
	-- the words the client shows for an English key (another language: Wuber's own translation)
	local function own(W, key) return (P and P.say and P.say(W, key)) or key end

	-- a_263_rider: 03d (Simple vs Advanced Confirm), 05a (For you dismiss), 10a (Empty Ride seen-earlier + minimap),
	-- 10b (Empty Ride public-chat sellers), 10c (Empty Ride one button, More menu, Warlock block)
	screen({ id = "a_263_rider", side = "rider",
		title = "2.6.3 Rider checks: Simple Confirm, For you dismiss, empty Ride seen/heard/More",
		run = function(W)
			return runOf("confirm")(W)
		end,
		post = function(W)
			local d = data()
			d.r263 = {}
			local r = d.r263
			local UI = W.UI
			-- 03d: Simple mode Confirm hides flight dial, Advanced mode shows it
			guarded(r, "confirm03d", function()
				local C = modOf(W, "UI.Rider.Confirm")
				if not C then r.confirm03d = { none = true } return end
				local oldAdv = W.db.advanced
				local oldTS = W.TravelSaved
				W.TravelSaved = function() return 1500, "same continent", true end
				W.db.advanced = false
				if fn(UI, "Show") then UI.Show("confirm", "mia runner") end
				if fn(UI, "RefreshNow") then UI.RefreshNow() end
				local s = type(C.side) == "table" and C.side.conf or nil
				local simpleDial = s and s.dial and shown(s.dial) or false
				local simpleTexts = s and s.frame and visibleTexts(s.frame) or {}
				local simplePrice = hasText(simpleTexts, "50s") or hasText(simpleTexts, "1g") or hasText(simpleTexts, "Pay")
				W.db.advanced = true
				if fn(UI, "Show") then UI.Show("confirm", "mia runner") end
				if fn(UI, "RefreshNow") then UI.RefreshNow() end
				local advDial = s and s.dial and shown(s.dial) or false
				W.TravelSaved = oldTS
				W.db.advanced = oldAdv
				if fn(UI, "RefreshNow") then UI.RefreshNow() end
				r.confirm03d = { simpleDial = simpleDial, simplePrice = simplePrice, advDial = advDial }
			end)
			-- 05a: For you row dismiss (x) hides suggestion for today
			guarded(r, "forYou05a", function()
				local oldFY = W.ForYou
				local oldNS = W.db.nextStop
				local ch = fn(W, "Char") and W.Char() or nil
				local oldDis = ch and ch.forYouDismissed
				local disCopy = {}
				if type(oldDis) == "table" then for k, v in pairs(oldDis) do disCopy[k] = v end end
				if ch then ch.forYouDismissed = {} end
				W.db.nextStop = true
				W.ForYou = function()
					return { { kind = "next", place = "Booty Bay", driver = { name = "Mia Runner", key = "mia runner", price = 5000, state = "open", dest = "Booty Bay" } } }
				end
				if fn(UI, "Show") then UI.Show("home") end
				if fn(UI, "RefreshNow") then UI.RefreshNow() end
				local hs = uiState(W) and uiState(W).screens and uiState(W).screens.home
				local fy = hs and hs.forYou
				local row1 = fy and (fy.chips and fy.chips[1] or fy.rows and fy.rows[1]) -- (3.0.0: the row is chips[1]; before it, rows[1])
				local beforeShown = row1 and shown(fy) and shown(row1) or false
				local clicked = false
				if row1 and row1.close then
					local oc = script(row1.close, "OnClick")
					if oc then pcall(oc, row1.close, "LeftButton") clicked = true end
				end
				if fn(UI, "RefreshNow") then UI.RefreshNow() end
				local afterShown = row1 and shown(fy) and shown(row1) or false
				local savedDis = ch and type(ch.forYouDismissed) == "table" and next(ch.forYouDismissed) ~= nil
				W.ForYou = oldFY
				W.db.nextStop = oldNS
				if ch then ch.forYouDismissed = oldDis and disCopy or nil end
				if fn(UI, "RefreshNow") then UI.RefreshNow() end
				r.forYou05a = { before = beforeShown, clicked = clicked, after = afterShown, saved = savedDis }
			end)
			-- 10a / 10b / 10c: Empty Ride screen (seen-earlier + bells + minimap, Not Wuber drivers, 10c More menu)
			guarded(r, "empty10", function()
				local origDrivers = W.drivers
				local origSeen = W.DriverList and W.DriverList.SeenToday
				local origHeardList = type(W.Heard) == "table" and W.Heard.List
				local origHeardOpt = W.db.heardSellers
				local origAdv = W.db.advanced
				W.drivers = {}
				W.db.advanced = true
				W.db.heardSellers = true
				if type(W.Heard) == "table" then
					W.Heard.List = function()
						return { { name = "Bob Seller", key = "bob seller", dest = "Orgrimmar", place = "Orgrimmar", price = 5000, text = "WTS summon to Orgrimmar 50s", at = clock() } }
					end
				end
				if W.DriverList and origSeen then
					W.DriverList.SeenToday = function() return { { place = "Orgrimmar", count = 2, ago = 1800 } } end
				end
				if fn(UI, "Show") then UI.Show("home") end
				if fn(UI, "RefreshNow") then UI.RefreshNow() end
				local hs = uiState(W) and uiState(W).screens and uiState(W).screens.home
				local texts = hs and hs.frame and visibleTexts(hs.frame) or {}
				local hasSeen = hasText(texts, "Orgrimmar")
				local sb = hs and hs.empty and hs.empty.seenBlock
				local hasBell = sb and shown(sb) or false
				local hasNotWuber = hasText(texts, "Not Wuber drivers") or hasText(texts, "Bob Seller")
				-- 10a minimap hover check
				local mmTip = false
				local mmBtn = rawget(_G, "WuberMinimapButton")
				if type(mmBtn) == "table" then
					local oe = script(mmBtn, "OnEnter")
					local ol = script(mmBtn, "OnLeave")
					if oe then
						pcall(oe, mmBtn)
						local gt = rawget(_G, "GameTooltip")
						local wt = rawget(_G, "WuberTip")
						if gt and shown(gt) and hasText(visibleTexts(gt), "Orgrimmar") then mmTip = true end
						if wt and shown(wt) and hasText(visibleTexts(wt), "Orgrimmar") then mmTip = true end
						if ol then pcall(ol, mmBtn) end
					end
				end
				-- 10c check: one main button ("Tell me when a driver opens"), More menu, and Warlock wanted block
				local c10 = { present = false }
				local em = hs and hs.empty
				if em and em.more then
					c10.present = true
					c10.mainBtn = hasText(texts, "Tell me when a driver opens")
					c10.warlock = em.wanted and shown(em.wanted) and hasText(visibleTexts(em.wanted), "Warlock") or false
					local oc = script(em.more, "OnClick")
					if oc then
						pcall(oc, em.more, "LeftButton")
						if fn(UI, "RefreshNow") then UI.RefreshNow() end
						local menuTexts = em.moreMenu and shown(em.moreMenu) and visibleTexts(em.moreMenu) or {}
						c10.bounty = hasText(menuTexts, "Pin a bounty")
						c10.ping = hasText(menuTexts, "Ping drivers")
						c10.why = hasText(menuTexts, "Why can't I see anyone?")
						pcall(oc, em.more, "LeftButton")
						if fn(UI, "RefreshNow") then UI.RefreshNow() end
					end
				end
				W.drivers = origDrivers
				if W.DriverList and origSeen then W.DriverList.SeenToday = origSeen end
				if type(W.Heard) == "table" and origHeardList then W.Heard.List = origHeardList end
				W.db.heardSellers = origHeardOpt
				W.db.advanced = origAdv
				if fn(UI, "RefreshNow") then UI.RefreshNow() end
				r.empty10 = { hasSeen = hasSeen, hasBell = hasBell, hasNotWuber = hasNotWuber, mmTip = mmTip, c10 = c10 }
			end)
			-- 03b: Booking failover (2 drivers at same place -> d1 times out -> asks d2 -> late invite from d1 ignored)
			guarded(r, "book03b", function()
				if type(W.Booking) ~= "table" or not fn(W.Booking, "Start") or not fn(W.Booking, "State") then r.book03b = { none = true } return end
				local origDrivers = W.drivers
				local origRide = W.ride
				local origDbRide = W.db.ride
				local origAfter = W.After
				local origAlready = W.AlreadyAt
				local origIsBlocked = W.IsBlocked
				local origInGroup = W.InGroup
				local origCantSend = type(W.net) == "table" and W.net.cantSend
				local sinkReq, sinkCancel = W.RequestRide, W.CancelRide
				local realReq, realCancel = originalOf(W, "RequestRide"), originalOf(W, "CancelRide")
				if type(realReq) == "function" then W.RequestRide = realReq end
				if type(realCancel) == "function" then W.CancelRide = realCancel end
				local stepCb = nil
				W.After = function(secs, cb)
					if secs == 20 and type(cb) == "function" then stepCb = cb return end
					return origAfter(secs, cb)
				end
				W.AlreadyAt = function() return false end
				W.InGroup = function() return false end
				W.IsBlocked = function(what)
					if what == "decline" then return true end
					return type(origIsBlocked) == "function" and origIsBlocked(what) or false
				end
				if type(W.net) == "table" then W.net.cantSend = false end
				W.ride = nil
				local gt = (type(GetTime) == "function" and num(GetTime())) or clock()
				local rs = fn(W, "Ruleset") and W.Ruleset() or nil
				W.drivers = {
					["anaone"] = { key = "anaone", name = "Anaone", addr = "Anaone", dest = "Orgrimmar", price = 5000, state = "open", team = 3, seen = gt, at = gt, ruleset = rs },
					["beatwo"] = { key = "beatwo", name = "Beatwo", addr = "Beatwo", dest = "Orgrimmar", price = 6000, state = "open", team = 3, seen = gt, at = gt, ruleset = rs },
				}
				local r1 = W.Booking.Start("Orgrimmar", 10000)
				local st1 = W.Booking.State()
				local firstKey = st1 and st1.asking and st1.asking.key
				if stepCb then pcall(stepCb) end
				local st2 = W.Booking.State()
				local secondKey = st2 and st2.asking and st2.asking.key
				local rideKey2 = W.ride and W.ride.driverKey
				-- Simulate late group invite from driver 1 via W.frame's real OnEvent handler
				local lateFlag, keptDriver, noFrame = false, false, false
				if firstKey and secondKey and firstKey ~= secondKey then
					local tr = K.tour()
					local onEv = (tr and type(tr.frameScript) == "function" and tr.frameScript)
						or (type(W.frame) == "table" and script(W.frame, "OnEvent"))
					if type(W.frame) == "table" and type(onEv) == "function" then
						pcall(onEv, W.frame, "PARTY_INVITE_REQUEST", firstKey == "anaone" and "Anaone" or "Beatwo")
						local st3 = W.Booking.State()
						lateFlag = st3 and st3.lateInvite == true
						keptDriver = (W.ride and W.ride.driverKey == secondKey) and (W.ride.inviter ~= firstKey)
					else
						noFrame = true
					end
				end
				if fn(W.Booking, "Cancel") then pcall(W.Booking.Cancel) end
				W.RequestRide, W.CancelRide = sinkReq, sinkCancel
				W.After = origAfter
				W.AlreadyAt = origAlready
				W.IsBlocked = origIsBlocked
				W.InGroup = origInGroup
				if type(W.net) == "table" then W.net.cantSend = origCantSend end
				W.drivers = origDrivers
				W.ride = origRide
				W.db.ride = origDbRide
				r.book03b = { started = r1 ~= nil, firstKey = firstKey, secondKey = secondKey, rideKey2 = rideKey2, lateFlag = lateFlag, keptDriver = keptDriver, noFrame = noFrame }
			end)
			return true
		end,
		verify = function()
			local r = data().r263
			if not r then return "skip", "2.6.3 rider check did not set up" end
			local out = {}
			local c = r.confirm03d
			if type(c) ~= "table" or c.none then
				out[#out + 1] = result("03d Simple vs Advanced Confirm", "skip", "UI.Rider.Confirm not available", "263-03d")
			elseif c.broke then
				out[#out + 1] = result("03d Simple vs Advanced Confirm", "look", "check broke: " .. c.broke, "263-03d")
			elseif not c.simpleDial and c.simplePrice and c.advDial then
				out[#out + 1] = result("03d Simple vs Advanced Confirm", "pass", "proved Simple mode Confirm hides the flight dial (shows price) and Advanced mode shows the dial", "263-03d")
			else
				out[#out + 1] = result("03d Simple vs Advanced Confirm", "look", ("simpleDial=%s simplePrice=%q advDial=%s"):format(tostring(c.simpleDial), tostring(c.simplePrice), tostring(c.advDial)), "263-03d")
			end
			local fy = r.forYou05a
			if type(fy) ~= "table" then
				out[#out + 1] = result("05a For you dismiss", "skip", "For you row not available", "263-05a")
			elseif fy.broke then
				out[#out + 1] = result("05a For you dismiss", "look", "check broke: " .. fy.broke, "263-05a")
			elseif fy.before and fy.clicked and not fy.after and fy.saved then
				out[#out + 1] = result("05a For you dismiss", "pass", "proved clicking x on a For you suggestion hides it and records the dismissal for today", "263-05a")
			else
				out[#out + 1] = result("05a For you dismiss", "look", ("before=%s clicked=%s after=%s saved=%s"):format(tostring(fy.before), tostring(fy.clicked), tostring(fy.after), tostring(fy.saved)), "263-05a")
			end
			local e = r.empty10
			if type(e) ~= "table" then
				out[#out + 1] = result("10a/10b Empty Ride screen", "skip", "empty Ride check did not run", "263-10a")
			elseif e.broke then
				out[#out + 1] = result("10a/10b Empty Ride screen", "look", "check broke: " .. e.broke, "263-10a")
			else
				if e.hasSeen and e.hasBell and e.mmTip then
					out[#out + 1] = result("10a Empty Ride seen-earlier & minimap", "pass", "proved empty Ride lists places seen earlier with a bell and minimap hover names the place seen earlier", "263-10a")
				else
					out[#out + 1] = result("10a Empty Ride seen-earlier & minimap", "look", ("hasSeen=%s hasBell=%s mmTip=%s"):format(tostring(e.hasSeen), tostring(e.hasBell), tostring(e.mmTip)), "263-10a")
				end
				if e.hasNotWuber then
					out[#out + 1] = result("10b Empty Ride Not Wuber drivers", "pass", "proved empty Ride lists a public-chat summon seller under Not Wuber drivers", "263-10b")
				else
					out[#out + 1] = result("10b Empty Ride Not Wuber drivers", "look", "public-chat summon seller was not shown under Not Wuber drivers on empty Ride", "263-10b")
				end
				if e.c10 and e.c10.present then
					if e.c10.mainBtn and e.c10.bounty and e.c10.ping and e.c10.why and e.c10.warlock then
						out[#out + 1] = result("10c Empty Ride one button & More menu", "pass", "proved empty Ride shows Tell me when a driver opens, More menu (Pin a bounty, Ping drivers, Why can't I see anyone?), and the Warlock block", "263-10c")
					else
						out[#out + 1] = result("10c Empty Ride one button & More menu", "look", ("main=%s bounty=%s ping=%s why=%s warlock=%s"):format(
							tostring(e.c10.mainBtn), tostring(e.c10.bounty), tostring(e.c10.ping), tostring(e.c10.why), tostring(e.c10.warlock)), "263-10c")
					end
				end
			end
			local b3 = r.book03b
			if type(b3) ~= "table" or b3.none then
				out[#out + 1] = result("03b Booking failover & late invite", "skip", "W.Booking not available", "263-03b")
			elseif b3.broke then
				out[#out + 1] = result("03b Booking failover & late invite", "look", "check broke: " .. b3.broke, "263-03b")
			elseif b3.noFrame then
				out[#out + 1] = result("03b Booking failover & late invite", "look", "W.frame or its OnEvent handler is missing", "263-03b")
			elseif b3.started and b3.firstKey and b3.secondKey and b3.firstKey ~= b3.secondKey and b3.rideKey2 == b3.secondKey and b3.lateFlag and b3.keptDriver then
				out[#out + 1] = result("03b Booking failover & late invite", "pass", "proved booking advances from timed-out driver 1 to driver 2 and rejects driver 1's late group invite (lateInvite=true)", "263-03b")
			else
				out[#out + 1] = result("03b Booking failover & late invite", "look", ("started=%s d1=%s d2=%s late=%s kept=%s"):format(tostring(b3.started), tostring(b3.firstKey), tostring(b3.secondKey), tostring(b3.lateFlag), tostring(b3.keptDriver)), "263-03b")
			end
			return out
		end })

	-- a_263_driver: 08a (quiet stay card), 08b (day streak), 08c (Earnings All time + best shift + Weekly gold),
	-- 09a (15m clock pill), 09b (post-raid 15m offer card), 14d (Whisper back toggle sync & mini bounds)
	screen({ id = "a_263_driver", side = "driver",
		title = "2.6.3 Driver checks: quiet stay card, streak, Earnings/Weekly, 15m clock, raid card, Whisper back sync",
		run = function(W)
			return P.openConsole(W)
		end,
		post = function(W)
			local d = data()
			d.d263 = {}
			local r = d.d263
			local D, DR = W.Driver, W.Drive
			if type(D) ~= "table" or type(DR) ~= "table" then r.none = true return true end
			-- 08a: Quiet stay card after 10 quiet minutes
			guarded(r, "stay08a", function()
				if not fn(D, "StayLine") then r.stay08a = { none = true } return end
				local origSorted = DR.Sorted
				local origOpen = DR.IsOpen
				local origPaused = DR.IsPaused
				DR.Sorted = function() return {} end
				DR.IsOpen = function() return true end
				DR.IsPaused = function() return false end
				local withRiders = D.StayLine(true)
				local empty = D.StayLine(false)
				local origStay = D.StayLine
				D.StayLine = function() return empty end
				if fn(D, "RefreshNow") then D.RefreshNow() end
				local v = type(D.ui) == "table" and D.ui.console
				local cardShown = v and v.stayCard and shown(v.stayCard) or false
				local cardText = v and v.stayCard and v.stayCard.text and textOf(v.stayCard.text) or ""
				D.StayLine = origStay
				D.StayLine(true)
				DR.Sorted, DR.IsOpen, DR.IsPaused = origSorted, origOpen, origPaused
				if fn(D, "RefreshNow") then D.RefreshNow() end
				r.stay08a = { withRiders = withRiders, empty = empty, cardShown = cardShown, cardText = cardText }
			end)
			-- 08b & 08c: Day streak on console + Earnings All time & best shift + Weekly card gold
			guarded(r, "streak08bc", function()
				local db = W.db.drive
				if type(db) ~= "table" then r.streak08bc = { none = true } return end
				local oldLog = db.log
				local getSrv = rawget(_G, "GetServerTime")
				local nowT = (type(getSrv) == "function" and num(getSrv())) or (type(time) == "function" and num(time())) or 1796800000
				local today = math.floor(nowT) - 300
				local yest = today - 86400
				db.log = {
					rides = {
						yest .. ",10000,Orgrimmar,mia,,10000",
						today .. ",15000,Orgrimmar,bob,,15000",
					},
					team = {},
				}
				local origOpen, origPaused = DR.IsOpen, DR.IsPaused
				local origCard = D.ConsoleHasCard
				DR.IsOpen = function() return true end
				DR.IsPaused = function() return false end
				D.ConsoleHasCard = function() return false end
				if fn(D, "RefreshNow") then D.RefreshNow() end
				local v = type(D.ui) == "table" and D.ui.console
				local streakText = v and v.streakLine and shown(v.streakLine) and textOf(v.streakLine) or ""
				-- 08c: Earnings screen All time & best shift
				local allTime, bestShift = "", ""
				if fn(W.UI, "ShowDrive") then
					W.UI.ShowDrive("earnings")
					local es = type(D.ui) == "table" and type(D.ui.subs) == "table" and D.ui.subs.earnings
					if es then
						allTime = es.allTime and shown(es.allTime) and textOf(es.allTime) or ""
						bestShift = es.bestShift and shown(es.bestShift) and textOf(es.bestShift) or ""
					end
					W.UI.ShowDrive("console")
				end
				-- 08c: Weekly card gold
				local weeklyGold = false
				local Wk = modOf(W, "UI.Weekly")
				if Wk and fn(Wk, "Show") and fn(Wk, "Hide") then
					local shownW = Wk.Show("this", { week = { rides = 0, saved = 0, medals = {}, summons = 2, riders = 2, gold = 25000 } }, true)
					local wf = rawget(_G, "WuberWeeklyCard")
					if shownW and wf and shown(wf) then
						weeklyGold = hasText(visibleTexts(wf), "2g") or hasText(visibleTexts(wf), "50s")
					end
					pcall(Wk.Hide)
				end
				db.log = oldLog
				DR.IsOpen, DR.IsPaused, D.ConsoleHasCard = origOpen, origPaused, origCard
				if fn(D, "RefreshNow") then D.RefreshNow() end
				r.streak08bc = { streakText = streakText, allTime = allTime, bestShift = bestShift, weeklyGold = weeklyGold }
			end)
			-- 09a: 15-minute clock pill
			guarded(r, "clock09a", function()
				if not fn(D, "ShiftMinutes") or not fn(D, "SetShiftMinutes") then r.clock09a = { none = true } return end
				local oldM = D.ShiftMinutes()
				D.SetShiftMinutes(15)
				if fn(D, "RefreshNow") then D.RefreshNow() end
				local v = type(D.ui) == "table" and D.ui.console
				local lbl = v and v.clock and v.clock.label and textOf(v.clock.label) or ""
				D.SetShiftMinutes(oldM or 0)
				if fn(D, "RefreshNow") then D.RefreshNow() end
				r.clock09a = { lbl = lbl }
			end)
			-- 09b: Post-raid 15-minute offer card
			guarded(r, "raid09b", function()
				if not fn(D, "RaidCardDue") then r.raid09b = { none = true } return end
				local origOpen, origDue = DR.IsOpen, D.RaidCardDue
				DR.IsOpen = function() return false end
				D.RaidCardDue = function() return true end
				if fn(D, "RefreshNow") then D.RefreshNow() end
				local v = type(D.ui) == "table" and D.ui.console
				local rc = v and v.raidCard
				local rcShown = rc and shown(rc) or false
				local rcText = rc and rc.text and textOf(rc.text) or ""
				local btnShown = rc and rc.openBtn and shown(rc.openBtn) or false
				DR.IsOpen, D.RaidCardDue = origOpen, origDue
				if fn(D, "RefreshNow") then D.RefreshNow() end
				r.raid09b = { shown = rcShown, text = rcText, btn = btnShown }
			end)
			-- 14d: Whisper back toggle sync (Drive tab + small window + Settings opt) & mini bounds
			guarded(r, "reply14d", function()
				local oldAdv = W.db.advanced
				local oldAuto = fn(DR, "Opt") and DR.Opt("autoReply")
				local origOpen, origPaused = DR.IsOpen, DR.IsPaused
				W.db.advanced = true
				if fn(DR, "SetOpt") then DR.SetOpt("autoReply", true) end
				DR.IsOpen = function() return true end
				DR.IsPaused = function() return false end
				if fn(D, "RefreshNow") then D.RefreshNow() end
				local v = type(D.ui) == "table" and D.ui.console
				local chip = v and v.replyChip
				local beforeText = chip and shown(chip) and chip.label and textOf(chip.label) or ""
				local afterText, optOff, backText = "", nil, ""
				if chip and shown(chip) then
					local oc = script(chip, "OnClick")
					if oc then
						pcall(oc, chip, "LeftButton")
						afterText = chip.label and textOf(chip.label) or ""
						optOff = fn(DR, "Opt") and DR.Opt("autoReply") == false
						pcall(oc, chip, "LeftButton")
						backText = chip.label and textOf(chip.label) or ""
					end
				end
				if fn(DR, "SetOpt") and oldAuto ~= nil then DR.SetOpt("autoReply", oldAuto) end
				W.db.advanced = oldAdv
				DR.IsOpen, DR.IsPaused = origOpen, origPaused
				if fn(D, "RefreshNow") then D.RefreshNow() end
				r.reply14d = { before = beforeText, after = afterText, optOff = optOff, back = backText }
			end)
			-- 14a/14c: Clicker-in-another-city relay (whispered served lead, my-window unclear lead, stops when my-window off)
			guarded(r, "relay14ac", function()
				if not fn(DR, "Heard") then r.relay14ac = { none = true } return end
				local origInGroup = W.InGroup
				local origLeader = DR.IsLeader
				local origRole = DR.Role
				local origOpen = DR.IsOpen
				local origAutoPause = DR.AutoPauseReason
				local origTrust = DR.TrustKey
				local origShare = DR.BookShareOn
				local origOwn = DR.BookOwn
				local origOn = DR.on
				local sinkLead = DR.Lead
				local realLead = originalOf(DR, "Lead")
				if type(realLead) == "function" then DR.Lead = realLead end
				local ownOn = true
				DR.on = true
				W.InGroup = function() return true end
				DR.IsLeader = function() return true end
				DR.Role = function() return "driver" end
				DR.IsOpen = function() return true end
				DR.AutoPauseReason = function() return nil end
				DR.TrustKey = function(k) return k == "mia" end
				DR.BookShareOn = function() return true end
				DR.BookOwn = function(k) return ownOn and k == "mia" end
				local k1 = W.Key("Eva Relay")
				local k2 = W.Key("Tom Unclear")
				local k3 = W.Key("Sam Stopped")
				local sinkCust = DR.customers
				local realCust = DR.customers
				local tr = K.tour()
				for _, s in ipairs(tr and type(tr.saved) == "table" and tr.saved or {}) do
					if s[1] == DR and s[2] == "customers" and type(s[3]) == "table" then realCust = s[3] break end
				end
				if type(realCust) == "table" then DR.customers = realCust end
				local savedCust = {}
				if type(DR.customers) == "table" then
					for k, v in pairs(DR.customers) do savedCust[k] = v; DR.customers[k] = nil end
				end
				-- (a) served relayed Trade request
				local h1 = DR.Heard("mia", "Eva Relay", "i", "WTB summon to Orgrimmar")
				local c1 = DR.customers and DR.customers[k1]
				if c1 and fn(DR, "ReplyNote") then DR.ReplyNote(k1, true, nil, "auto") end
				local st1 = c1 and fn(DR, "ReplyStatus") and DR.ReplyStatus(c1) or nil
				local servedOk = h1 == true and c1 ~= nil and c1.heardVia == "mia" and c1.heardKind == "i" and st1 == "sent"
				-- (b) my-window unclear lead
				local h2 = DR.Heard("mia", "Tom Unclear", "l", "anyone doing summons today? need to get to Orgrimmar soon pls")
				local c2 = DR.customers and DR.customers[k2]
				local st2 = c2 and fn(DR, "ReplyStatus") and DR.ReplyStatus(c2) or nil
				local unclearOk = h2 == true and c2 ~= nil and c2.heardVia == "mia" and c2.heardKind == "l" and st2 == "not"
				-- (c) my-window switched off -> stops arriving
				ownOn = false
				local blocked = DR.Heard("mia", "Sam Stopped", "l", "need summon pls") == false and (not DR.customers or DR.customers[k3] == nil)
				-- Restore cleanly
				if type(DR.customers) == "table" then
					for k in pairs(DR.customers) do DR.customers[k] = nil end
					for k, v in pairs(savedCust) do DR.customers[k] = v end
				end
				DR.customers = sinkCust
				DR.Lead = sinkLead
				DR.on = origOn
				W.InGroup = origInGroup
				DR.IsLeader, DR.Role, DR.IsOpen, DR.AutoPauseReason = origLeader, origRole, origOpen, origAutoPause
				DR.TrustKey, DR.BookShareOn, DR.BookOwn = origTrust, origShare, origOwn
				if fn(D, "RefreshNow") then D.RefreshNow() end
				r.relay14ac = { servedOk = servedOk, unclearOk = unclearOk, blocked = blocked, h1 = h1, c1 = c1 ~= nil, st1 = st1, h2 = h2, c2 = c2 ~= nil, st2 = st2 }
			end)
			-- 17a: Double-clicker summon count (1 cast for Warlock + 1 click for EACH of 2 clickers)
			guarded(r, "cut17a", function()
				if not fn(DR, "Cut") then r.cut17a = { none = true } return end
				local db = W.db.drive
				if type(db) ~= "table" then r.cut17a = { none = true } return end
				local oldLog = db.log
				local oldCut = DR.cut
				local cutCopy = {}
				if type(oldCut) == "table" then
					for k, v in pairs(oldCut) do
						if type(v) == "table" then
							local sub = {}
							for sk, sv in pairs(v) do sub[sk] = sv end
							cutCopy[k] = sub
						else
							cutCopy[k] = v
						end
					end
				end
				db.log = { rides = {}, team = {}, shift = { start = 1796800123 } }
				if fn(DR, "CutTick") then DR.CutTick() end
				W.Fire("DRIVE_RITUAL", "Dan Rider", "h", { caster = W.myKey, helper = "bob clicker", helperName = "Bob Clicker" })
				W.Fire("DRIVE_RITUAL", "Dan Rider", "h", { caster = W.myKey, helper = "cam clicker", helperName = "Cam Clicker" })
				W.Fire("DRIVE_RITUAL", "Dan Rider", "s", { caster = W.myKey })
				local realCut = originalOf(DR, "Cut")
				local rows = (type(realCut) == "function" and realCut()) or {}
				local casts, bobClicks, camClicks = 0, 0, 0
				for _, row in ipairs(rows) do
					if row.key == W.myKey then casts = row.casts or 0 end
					if row.key == "bob clicker" then bobClicks = row.clicks or 0 end
					if row.key == "cam clicker" then camClicks = row.clicks or 0 end
				end
				db.log = oldLog
				if type(DR.cut) == "table" and type(oldCut) == "table" then
					for k in pairs(DR.cut) do DR.cut[k] = nil end
					for k, v in pairs(cutCopy) do DR.cut[k] = v end
				end
				if fn(DR, "CutTick") then DR.CutTick() end
				r.cut17a = { casts = casts, bobClicks = bobClicks, camClicks = camClicks }
			end)
			return true
		end,
		verify = function()
			local r = data().d263
			if not r or r.none then return "skip", "Driver console not available" end
			local out = {}
			local st = r.stay08a
			if type(st) ~= "table" or st.none then
				out[#out + 1] = result("08a Quiet stay card", "skip", "Driver.StayLine not available", "263-08a")
			elseif st.broke then
				out[#out + 1] = result("08a Quiet stay card", "look", "check broke: " .. st.broke, "263-08a")
			elseif st.withRiders == nil and st.empty and st.cardShown and st.cardText ~= "" then
				out[#out + 1] = result("08a Quiet stay card", "pass", "proved StayLine is nil with riders and shows the waiting room card while open and empty: " .. st.cardText, "263-08a")
			else
				out[#out + 1] = result("08a Quiet stay card", "look", ("withRiders=%s empty=%s cardShown=%s"):format(tostring(st.withRiders), tostring(st.empty), tostring(st.cardShown)), "263-08a")
			end
			local sk = r.streak08bc
			if type(sk) ~= "table" or sk.none then
				out[#out + 1] = result("08b/08c Streak & Earnings", "skip", "W.db.drive not available", "263-08b")
			elseif sk.broke then
				out[#out + 1] = result("08b/08c Streak & Earnings", "look", "check broke: " .. sk.broke, "263-08b")
			else
				if sk.streakText:find("Day 2", 1, true) then
					out[#out + 1] = result("08b Driver day streak", "pass", "proved driver console shows day streak with 2 consecutive days of paid rides: " .. sk.streakText, "263-08b")
				else
					out[#out + 1] = result("08b Driver day streak", "look", "streak line was: " .. tostring(sk.streakText), "263-08b")
				end
				if sk.allTime:find("All time:", 1, true) and sk.bestShift:find("Best shift:", 1, true) and sk.weeklyGold then
					out[#out + 1] = result("08c Earnings & Weekly gold", "pass", "proved Earnings shows All time and Best shift, and Weekly card shows the week's gold", "263-08c")
				else
					out[#out + 1] = result("08c Earnings & Weekly gold", "look", ("allTime=%q bestShift=%q weeklyGold=%s"):format(tostring(sk.allTime), tostring(sk.bestShift), tostring(sk.weeklyGold)), "263-08c")
				end
			end
			local cl = r.clock09a
			if type(cl) ~= "table" or cl.none then
				out[#out + 1] = result("09a 15-minute clock", "skip", "Driver.ShiftMinutes not available", "263-09a")
			elseif cl.broke then
				out[#out + 1] = result("09a 15-minute clock", "look", "check broke: " .. cl.broke, "263-09a")
			elseif cl.lbl == "15m" then
				out[#out + 1] = result("09a 15-minute clock", "pass", "proved setting the console clock to 15 minutes shows 15m on the clock pill", "263-09a")
			else
				out[#out + 1] = result("09a 15-minute clock", "look", "clock label was: " .. tostring(cl.lbl), "263-09a")
			end
			local rc = r.raid09b
			if type(rc) ~= "table" or rc.none then
				out[#out + 1] = result("09b Post-raid 15m card", "skip", "Driver.RaidCardDue not available", "263-09b")
			elseif rc.broke then
				out[#out + 1] = result("09b Post-raid 15m card", "look", "check broke: " .. rc.broke, "263-09b")
			elseif rc.shown and rc.btn and rc.text:find("15 minutes", 1, true) then
				out[#out + 1] = result("09b Post-raid 15m card", "pass", "proved closed console after raid summons shows the Open for 15 minutes offer card", "263-09b")
			else
				out[#out + 1] = result("09b Post-raid 15m card", "look", ("shown=%s btn=%s text=%q"):format(tostring(rc.shown), tostring(rc.btn), tostring(rc.text)), "263-09b")
			end
			local rp = r.reply14d
			if type(rp) ~= "table" then
				out[#out + 1] = result("14d Whisper back toggle sync", "skip", "reply chip not available", "263-14d")
			elseif rp.broke then
				out[#out + 1] = result("14d Whisper back toggle sync", "look", "check broke: " .. rp.broke, "263-14d")
			elseif rp.before:find("on", 1, true) and rp.after:find("off", 1, true) and rp.optOff and rp.back:find("on", 1, true) then
				out[#out + 1] = result("14d Whisper back toggle sync", "pass", "proved Whisper back chip toggles on -> off -> on and stays in sync with drive.autoReply", "263-14d")
			else
				out[#out + 1] = result("14d Whisper back toggle sync", "look", ("before=%q after=%q optOff=%s back=%q"):format(tostring(rp.before), tostring(rp.after), tostring(rp.optOff), tostring(rp.back)), "263-14d")
			end
			local rl = r.relay14ac
			if type(rl) ~= "table" or rl.none then
				out[#out + 1] = result("14a/14c Clicker relay", "skip", "Drive.Heard not available", "263-14ac")
			elseif rl.broke then
				out[#out + 1] = result("14a/14c Clicker relay", "look", "check broke: " .. rl.broke, "263-14ac")
			elseif rl.servedOk and rl.unclearOk and rl.blocked then
				out[#out + 1] = result("14a/14c Clicker relay", "pass", "proved relayed Trade lead shows whispered, my-window unclear lead arrives tagged heard by clicker with no whisper, and stops when my-window is off", "263-14ac")
			else
				out[#out + 1] = result("14a/14c Clicker relay", "look", ("served=%s(h1=%s c1=%s st1=%s) unclear=%s(h2=%s c2=%s st2=%s) blocked=%s"):format(
					tostring(rl.servedOk), tostring(rl.h1), tostring(rl.c1), tostring(rl.st1),
					tostring(rl.unclearOk), tostring(rl.h2), tostring(rl.c2), tostring(rl.st2), tostring(rl.blocked)), "263-14ac")
			end
			local ct = r.cut17a
			if type(ct) ~= "table" or ct.none then
				out[#out + 1] = result("17a Double-clicker credit", "skip", "Drive.Cut not available", "263-17a")
			elseif ct.broke then
				out[#out + 1] = result("17a Double-clicker credit", "look", "check broke: " .. ct.broke, "263-17a")
			elseif ct.casts == 1 and ct.bobClicks == 1 and ct.camClicks == 1 then
				out[#out + 1] = result("17a Double-clicker credit", "pass", "proved 1 summon cast with 2 clickers credits 1 cast to the Warlock and 1 click to each clicker", "263-17a")
			else
				out[#out + 1] = result("17a Double-clicker credit", "look", ("casts=%s bob=%s cam=%s"):format(tostring(ct.casts), tostring(ct.bobClicks), tostring(ct.camClicks)), "263-17a")
			end
			return out
		end })

	-- a_263_settings: 11a (Replay tips from Riding), 11b (Solo Warlock Simple mode Drive tab twice),
	-- 11c (Settings > Riding Simple vs Advanced), 15 (Driving hides Scroll hop rows), 17h (no VIG in Settings/Help)
	screen({ id = "a_263_settings", side = "settings",
		title = "2.6.3 Settings & Simple checks: Replay tips, solo Warlock door, Riding Simple/Adv, no Scroll hop rows, no VIG text",
		run = function(W)
			return P.settings(W, function() return true end)
		end,
		post = function(W)
			local d = data()
			d.s263 = {}
			local r = d.s263
			local UI = W.UI
			-- 11a: Settings > Riding > Tips > Replay starts 5 tips from step 1
			guarded(r, "replay11a", function()
				local oldCoach = W.db.coach
				if fn(UI, "OpenSettings") then UI.OpenSettings("riding") end
				local st = settingsOf(W)
				local btn = st and st.controls and st.controls.coach
				local started, step1 = false, false
				if btn then
					-- (3.0.0) the tips wait while a rider is being summoned: the pretend riders of the Lab's console step aside for this press
					local DR = W.Drive
					local riders = type(DR) == "table" and DR.customers
					if type(riders) == "table" then DR.customers = {} end
					local pressed = X.press(btn)
					if pressed and fn(UI, "RefreshNow") then UI.RefreshNow() end
					if pressed and fn(UI, "MaybeCoach") then UI.MaybeCoach() end
					if type(riders) == "table" then DR.customers = riders end
					local ui = uiState(W)
					started = ui and ui.coaching == true and W.db.coach == false or false
					step1 = started and (ui.coachStep == nil or ui.coachStep == 1) or false
				end
				local Coach = modOf(W, "UI.Coach")
				if Coach and fn(Coach, "stopCoachForNow") then Coach.stopCoachForNow() end
				W.db.coach = oldCoach
				r.replay11a = { hasBtn = btn ~= nil, started = started, step1 = step1 }
			end)
			-- 11c: Settings > Riding Simple vs Advanced (keeps saved values)
			guarded(r, "riding11c", function()
				local oldAdv = W.db.advanced
				local oldGS, oldCB = W.db.groupShare, W.db.clickersBoard
				W.db.groupShare = false
				W.db.clickersBoard = false
				if fn(W, "SetAdvanced") then W.SetAdvanced(false) else W.db.advanced = false end
				if fn(UI, "Show") then UI.Show("settings") end
				if fn(UI, "OpenSettings") then UI.OpenSettings("riding") end
				local win = uiState(W) and uiState(W).win
				local simpleTexts = win and visibleTexts(win) or {}
				if fn(W, "SetAdvanced") then W.SetAdvanced(true) else W.db.advanced = true end
				if fn(UI, "OpenSettings") then UI.OpenSettings("riding") end
				local advTexts = win and visibleTexts(win) or {}
				local gsKept = (W.db.groupShare == false)
				local cbKept = (W.db.clickersBoard == false)
				W.db.groupShare, W.db.clickersBoard = oldGS, oldCB
				if fn(W, "SetAdvanced") then W.SetAdvanced(oldAdv) else W.db.advanced = oldAdv end
				r.riding11c = {
					simpleHideShare = not hasText(simpleTexts, "Share drivers with my guild and group"),
					simpleHideBoard = not hasText(simpleTexts, "Show the Clickers board"),
					simpleKeepHeard = hasText(simpleTexts, "Show sellers heard in chat"),
					simpleKeepEats = hasText(simpleTexts, "Wuber Eats"),
					advShowShare = hasText(advTexts, "Share drivers with my guild and group"),
					advShowBoard = hasText(advTexts, "Show the Clickers board"),
					keptValues = gsKept and cbKept,
				}
			end)
			-- 15 & 17h: Settings > Driving has no Scroll hop rows; Settings & Help never mention VIG
			guarded(r, "drive15vig", function()
				if fn(UI, "Show") then UI.Show("settings") end
				if fn(UI, "OpenSettings") then UI.OpenSettings("drive") end
				local win = uiState(W) and uiState(W).win
				local driveTexts = win and visibleTexts(win) or {}
				local noScrollSwitch = not hasText(driveTexts, "Allow Scroll of Liminal Passage hops")
				local noHopFee = not hasText(driveTexts, "Hop fee")
				local noVigSettings = not hasText(driveTexts, "Very Important Geezer") and not hasText(driveTexts, "VIG")
				local noVigHelp = true
				if fn(UI, "Show") then UI.Show("help") end
				local ht = win and visibleTexts(win) or {}
				noVigHelp = not hasText(ht, "Very Important Geezer") and not hasText(ht, "VIG")
				r.drive15vig = { scrollOff = (W.SCROLL_HOP_ON ~= true), noScrollSwitch = noScrollSwitch, noHopFee = noHopFee, noVig = noVigSettings and noVigHelp }
			end)
			-- 11b: Solo Warlock in Simple mode sees Find two clickers / welcome card on Drive tab twice
			guarded(r, "solo11b", function()
				if type(W.IsWarlock) ~= "function" or not W.IsWarlock() then r.solo11b = { notLock = true } return end
				local oldAdv = W.db.advanced
				local ch = fn(W, "Char") and W.Char() or nil
				local oldWelc = ch and ch.welcomed
				local oldWiz = ch and ch.wizard
				local oldFD = ch and ch.frontDoor
				local D, DR = W.Driver, W.Drive
				local origCrew = DR and DR.Crew
				local origHere = DR and DR.CrewHere
				local origOpen = DR and DR.IsOpen
				local origSorted = DR and DR.Sorted
				local origCount = D and D.CrewCount
				local origInGroup = W.InGroup
				if fn(UI, "CloseSettings") then UI.CloseSettings(true) end
				if fn(W, "SetAdvanced") then W.SetAdvanced(false) else W.db.advanced = false end
				if DR then
					DR.Crew = function() return {} end
					DR.CrewHere = function() return 1 end
					DR.IsOpen = function() return false end
					DR.Sorted = function() return {} end
				end
				if D then D.CrewCount = function() return 0 end end
				W.InGroup = function() return false end
				if ch then ch.frontDoor, ch.welcomed = true, true end
				-- (12 Dec 2026) the window stays open and the second look leaves the Drive tab and comes back. Before, each look
				-- opened the window and shut it and a last call opened it again: three opens and two closes in this one script,
				-- after the Settings checks above. In the real game one open of the tour's window takes seconds, and the game
				-- stopped the script ("script ran too long", raised wherever Wuber happened to be: Toasts.lua, UI.ClearOfHud).
				local function checkOnce(again)
					if fn(UI, "Toggle") then UI.Toggle(true) end -- (nothing when it is open already)
					if again and fn(UI, "SelectTab") then UI.SelectTab("Ride") end
					if fn(UI, "SelectTab") then UI.SelectTab("Drive") end
					if D and fn(D, "RefreshNow") then D.RefreshNow() end
					local modeOk = D and fn(D, "Mode") and D.Mode() == "welcome"
					local cardOk = D and type(D.ui) == "table" and D.ui.welcome and shown(D.ui.welcome)
					return modeOk and cardOk
				end
				local first = checkOnce(false)
				if ch then ch.wizard = true end
				local second = checkOnce(true)
				if ch then ch.welcomed, ch.wizard, ch.frontDoor = oldWelc, oldWiz, oldFD end
				if DR then DR.Crew, DR.CrewHere, DR.IsOpen, DR.Sorted = origCrew, origHere, origOpen, origSorted end
				if D then D.CrewCount = origCount end
				W.InGroup = origInGroup
				if fn(W, "SetAdvanced") then W.SetAdvanced(oldAdv) else W.db.advanced = oldAdv end
				r.solo11b = { first = first, second = second }
			end)
			return true
		end,
		verify = function()
			local r = data().s263
			if not r then return "skip", "2.6.3 settings check did not set up" end
			local out = {}
			local rp = r.replay11a
			if type(rp) ~= "table" then
				out[#out + 1] = result("11a Replay tips", "skip", "Replay tips check did not run", "263-11a")
			elseif rp.broke then
				out[#out + 1] = result("11a Replay tips", "look", "check broke: " .. rp.broke, "263-11a")
			elseif rp.hasBtn and rp.started and rp.step1 then
				out[#out + 1] = result("11a Replay tips", "pass", "proved Settings > Riding > Tips > Replay starts the first-open tips from step 1", "263-11a")
			else
				out[#out + 1] = result("11a Replay tips", "look", ("hasBtn=%s started=%s step1=%s"):format(tostring(rp.hasBtn), tostring(rp.started), tostring(rp.step1)), "263-11a")
			end
			local rd = r.riding11c
			if type(rd) ~= "table" then
				out[#out + 1] = result("11c Riding Simple vs Advanced", "skip", "Riding settings check did not run", "263-11c")
			elseif rd.broke then
				out[#out + 1] = result("11c Riding Simple vs Advanced", "look", "check broke: " .. rd.broke, "263-11c")
			elseif rd.simpleHideShare and rd.simpleHideBoard and rd.simpleKeepHeard and rd.simpleKeepEats and rd.advShowShare and rd.advShowBoard and rd.keptValues then
				out[#out + 1] = result("11c Riding Simple vs Advanced", "pass", "proved Simple mode hides Share drivers and Clickers board while keeping Show sellers and Wuber Eats, and Advanced restores both with saved values", "263-11c")
			else
				out[#out + 1] = result("11c Riding Simple vs Advanced", "look", ("hideShare=%s hideBoard=%s keepHeard=%s keepEats=%s advShare=%s advBoard=%s kept=%s"):format(
					tostring(rd.simpleHideShare), tostring(rd.simpleHideBoard), tostring(rd.simpleKeepHeard), tostring(rd.simpleKeepEats),
					tostring(rd.advShowShare), tostring(rd.advShowBoard), tostring(rd.keptValues)), "263-11c")
			end
			local d15 = r.drive15vig
			if type(d15) ~= "table" then
				out[#out + 1] = result("15 Scroll hop rows & 17h VIG hidden", "skip", "Driving settings check did not run", "263-15")
			elseif d15.broke then
				out[#out + 1] = result("15 Scroll hop rows & 17h VIG hidden", "look", "check broke: " .. d15.broke, "263-15")
			else
				if not d15.scrollOff then
					out[#out + 1] = result("15 Scroll hop rows hidden", "skip", "W.SCROLL_HOP_ON is on in this build", "263-15")
				elseif d15.noScrollSwitch and d15.noHopFee then
					out[#out + 1] = result("15 Scroll hop rows hidden", "pass", "proved Settings > Driving shows neither Allow Scroll of Liminal Passage hops nor Hop fee", "263-15")
				else
					out[#out + 1] = result("15 Scroll hop rows hidden", "look", ("noSwitch=%s noFee=%s"):format(tostring(d15.noScrollSwitch), tostring(d15.noHopFee)), "263-15")
				end
				if d15.noVig then
					out[#out + 1] = result("17h VIG hidden from Settings/Help", "pass", "proved Settings and Help contain no mention of VIG", "263-17h")
				else
					out[#out + 1] = result("17h VIG hidden from Settings/Help", "look", "Settings or Help mentioned VIG", "263-17h")
				end
			end
			local s11 = r.solo11b
			if type(s11) ~= "table" then
				out[#out + 1] = result("11b Solo Warlock Simple Drive tab", "skip", "solo Warlock check did not run", "263-11b")
			elseif s11.broke then
				out[#out + 1] = result("11b Solo Warlock Simple Drive tab", "look", "check broke: " .. s11.broke, "263-11b")
			elseif s11.notLock then
				out[#out + 1] = result("11b Solo Warlock Simple Drive tab", "skip", "character is not a Warlock", "263-11b")
			elseif s11.first and s11.second then
				out[#out + 1] = result("11b Solo Warlock Simple Drive tab", "pass", "proved solo Warlock in Simple mode sees the Find two clickers card on both first and second Drive tab opens", "263-11b")
			else
				out[#out + 1] = result("11b Solo Warlock Simple Drive tab", "look", ("first=%s second=%s"):format(tostring(s11.first), tostring(s11.second)), "263-11b")
			end
			return out
		end })

	-- a_264_checks: local-only 2.6.4 checks (04 pioneer wiring, 05a clickers tab, 06a driving trophy shelf, 07 realm type)
	screen({ id = "a_264_checks", side = "settings",
		title = "2.6.4 local checks: Realm type, Pioneer wiring, Clickers tab, Driving Trophy shelf",
		run = function(W)
			return P.settings(W, function() return true end)
		end,
		post = function(W)
			local d = data()
			d.s264 = {}
			local r = d.s264
			local UI, DR = W.UI, W.Drive
			-- (12 Dec 2026) the realm type is W.Ruleset() ("EU-PvE"; nothing while the game names no realm and the player has not
			-- chosen one), and Settings > Window shows it on the "Realm type" row. Before, this asked W.RealmType, a name Wuber
			-- never had, so the row could only say "check returned false".
			guarded(r, "realm07", function()
				if not (fn(W, "Ruleset") and fn(W, "SetRuleset") and fn(W, "RulesetChosen")) then
					r.realm07 = { ok = false, why = "W.Ruleset, W.SetRuleset or W.RulesetChosen is missing" }
					return
				end
				local rs = W.Ruleset()
				local wellFormed = rs == nil or (type(rs) == "string" and rs:find("^%u+%-.+$") ~= nil)
				if fn(UI, "Show") then UI.Show("settings") end
				if fn(UI, "OpenSettings") then UI.OpenSettings("window") end
				local st = settingsOf(W)
				local row = st and st.realmTypeRow
				local win = uiState(W) and uiState(W).win
				local texts = win and visibleTexts(win) or {}
				local label = hasText(texts, "Realm type") or hasText(texts, own(W, "Realm type"))
				local unknown = hasText(texts, "Not known") or hasText(texts, own(W, "Not known"))
				local why
				if not wellFormed then
					why = "W.Ruleset() gave " .. tostring(rs) .. ", not a region and a realm type"
				elseif type(row) ~= "table" then
					why = "Settings has no Realm type row (settings.realmTypeRow)"
				elseif not label then
					why = 'Settings > Window does not draw "Realm type"'
				elseif rs == nil and not unknown then
					why = 'no realm type is known, yet the row does not say "Not known"'
				elseif rs ~= nil and unknown then
					why = "the realm type is " .. rs .. ', yet the row says "Not known"'
				end
				r.realm07 = { ok = why == nil, why = why, val = rs,
					note = rs and ("Settings > Window shows the Realm type row for " .. rs) or 'Settings > Window shows the Realm type row, "Not known" (the game names no realm and none is chosen)' }
			end)
			guarded(r, "pioneer04", function()
				local ri = DR and fn(DR, "RankInfo") and DR.RankInfo() or nil
				r.pioneer04 = {
					ok = type(ri) == "table" and type(W.PIONEERS) == "table" and type(W.PIONEER_LEFT) == "number",
				}
			end)
			guarded(r, "clickers05a", function()
				if fn(UI, "CloseSettings") then UI.CloseSettings(true) end
				if fn(UI, "Show") then UI.Show("clickers") end
				local win = uiState(W) and uiState(W).win
				local texts = win and visibleTexts(win) or {}
				if fn(UI, "Show") then UI.Show("settings") end
				r.clickers05a = { ok = #texts > 0 }
			end)
			-- (12 Dec 2026) the Trophy shelf is UI.OpenShelf (module UI.Rider.Shelf) over the Trips tab; 2.6.4 gave it the Driving
			-- group. Before, this asked for a module "UI.Shelf", a name Wuber never had, so the row could only say false.
			guarded(r, "shelf06a", function()
				if not (fn(UI, "OpenShelf") and fn(UI, "ShelfShown") and fn(UI, "ShelfFrame") and fn(UI, "CloseShelf")) then
					r.shelf06a = { ok = false, why = "UI.OpenShelf, UI.ShelfShown, UI.ShelfFrame or UI.CloseShelf is missing" }
					return
				end
				local medals = 0
				for _, ms in ipairs(type(W.MILESTONES) == "table" and W.MILESTONES or {}) do
					if type(ms) == "table" and ms.group == "driving" then medals = medals + 1 end
				end
				if fn(UI, "CloseSettings") then UI.CloseSettings(true) end
				if fn(UI, "SelectTab") then UI.SelectTab("Trips") end
				local sheet = UI.OpenShelf()
				local open = sheet ~= nil and UI.ShelfShown() == true
				local _, rows, heads = UI.ShelfFrame()
				local head, n = false, 0
				for _, h in ipairs(type(heads) == "table" and heads or {}) do
					if type(h) == "table" and h.group == "driving" and shown(h) then head = true end
				end
				for _, row in ipairs(type(rows) == "table" and rows or {}) do
					if type(row) == "table" and row.group == "driving" and shown(row) then n = n + 1 end
				end
				UI.CloseShelf()
				if fn(UI, "Show") then UI.Show("settings") end
				local why
				if not open then
					why = "the Trophy shelf did not open over the Trips tab"
				elseif medals == 0 then
					why = "Wuber has no driving medals (W.MILESTONES, group driving)"
				elseif not head then
					why = "the open shelf has no Driving heading"
				elseif n ~= medals then
					why = ("the shelf's Driving group shows %d medals, Wuber has %d"):format(n, medals)
				end
				r.shelf06a = { ok = why == nil, why = why, note = ("the Trophy shelf opened over Trips with its Driving group, %d medals"):format(n) }
			end)
			return true
		end,
		verify = function()
			local r = data().s264
			if not r then return "skip", "2.6.4 local checks did not set up" end
			local out = {}
			local function checkRow(key, name, step)
				local v = r[key]
				if type(v) ~= "table" then
					out[#out + 1] = result(name, "skip", "did not run", step)
				elseif v.broke then
					out[#out + 1] = result(name, "look", "check broke: " .. v.broke, step)
				elseif v.ok then
					out[#out + 1] = result(name, "pass", v.note or "proved locally", step)
				else
					out[#out + 1] = result(name, "look", v.why and ("fail: " .. v.why) or "check returned false", step)
				end
			end
			checkRow("realm07", "2.6.4 Realm type", "264-07")
			checkRow("pioneer04", "2.6.4 Pioneer wiring", "264-04")
			checkRow("clickers05a", "2.6.4 Clickers tab", "264-05a")
			checkRow("shelf06a", "2.6.4 Driving Trophy shelf", "264-06a")
			return out
		end })

	-- a_265_checks: local-only, self-restoring 2.6.5 checks (02 Tonight's goal, 05a Closed-crew wishes,
	-- 05b Riders looking, 09a Customers Block/Unblock, 09b /wuber improve, 09e Blocked list search & order,
	-- #762 Early leaver surname rendering, #766 Summons-only ride coupon, 09h Tall window)
	screen({ id = "a_265_checks", side = "settings",
		title = "2.6.5 local checks: Goal, Wishes, Riders looking, Block/Unblock, Improve, Blocked search, Surname, Coupon, Tall window",
		run = function(W)
			return P.settings(W, function() return true end)
		end,
		post = function(W)
			local d = data()
			d.s265 = {}
			local r = d.s265
			local UI, D, DR = W.UI, W.Driver, W.Drive
			-- 02: Tonight's goal sets, computes progress, and clears cleanly
			guarded(r, "goal02", function()
				if not (D and fn(D, "GoalCopper") and fn(D, "SetGoalCopper") and fn(D, "ShiftGoalState")) then
					r.goal02 = { skip = "Driver goal helpers not available" } return
				end
				local ch = fn(W, "Char") and W.Char() or nil
				local hadGoal = ch and ch.goal or nil
				D.SetGoalCopper(100000)
				local setOk = D.GoalCopper() == 100000
				local mid = D.ShiftGoalState({ copper = 50000 }, true)
				local midOk = type(mid) == "table" and mid.goal == 100000 and mid.earned == 50000 and mid.reached == false
				local hit = D.ShiftGoalState({ copper = 100000 }, true)
				local hitOk = type(hit) == "table" and hit.reached == true and hit.fraction == 1
				D.SetGoalCopper(0)
				local cleared = D.GoalCopper() == 0 and D.ShiftGoalState({ copper = 0 }, true) == nil
				D.SetGoalCopper(hadGoal or 0)
				if ch and hadGoal == nil then ch.goal = nil end
				r.goal02 = { ok = setOk and midOk and hitOk and cleared }
			end)
			-- 05a: Closed-crew wishes guard check & helper availability
			guarded(r, "wish05a", function()
				local Demand = modOf(W, "UI.Driver.Demand")
				if not (Demand and fn(Demand, "maybeCrewWishToast")) then
					r.wish05a = { skip = "UI.Driver.Demand not available" } return
				end
				local hasHelpers = fn(Demand, "List") and fn(Demand, "ridersLooking")
				local guardOk = true
				if type(W.db) == "table" and type(W.db.drive) == "table" then
					local oldWatch = W.db.drive.watchBounty
					W.db.drive.watchBounty = false
					guardOk = (Demand.maybeCrewWishToast() == false)
					W.db.drive.watchBounty = oldWatch
				end
				r.wish05a = { ok = hasHelpers and guardOk }
			end)
			-- 05b: Riders looking switch exists in Settings > Driving & toggles/restores cleanly
			guarded(r, "looking05b", function()
				if type(W.db) ~= "table" then r.looking05b = { skip = "W.db not ready" } return end
				if fn(UI, "Show") then UI.Show("settings") end
				if fn(UI, "OpenSettings") then UI.OpenSettings("drive") end
				local st = settingsOf(W)
				local hasCtrl = st and st.controls and st.controls.ridersWaiting ~= nil
				local oldRW = W.db.ridersWaiting
				W.db.ridersWaiting = false
				local Demand = modOf(W, "UI.Driver.Demand")
				local mutedOk = true
				if Demand and fn(Demand, "ridersLooking") then
					mutedOk = (Demand.ridersLooking() == nil)
				end
				W.db.ridersWaiting = true
				local onOk = (W.db.ridersWaiting == true)
				W.db.ridersWaiting = oldRW
				if fn(UI, "UpdateSettings") then UI.UpdateSettings() end
				r.looking05b = { ok = hasCtrl and mutedOk and onOk }
			end)
			-- 09a: Customers Block/Unblock round-trip on a fake name (zero network, cleaned up)
			guarded(r, "block09a", function()
				if not (DR and fn(DR, "Blacklist") and fn(DR, "Unblock") and fn(DR, "BlockEntry") and DR.db and type(DR.db.blocklist) == "table") then
					r.block09a = { skip = "Drive blocklist helpers not available" } return
				end
				local fakeName, fakeKey = "Lab Fake Rider", "lab fake rider"
				local prev = DR.db.blocklist[fakeKey]
				local prevRef = DR.refusals and DR.refusals[fakeKey] or nil
				local origSend = DR.Send
				DR.Send = function() end
				local blocked, unblocked = false, false
				local okRun = pcall(function()
					local k = DR.Blacklist(fakeName, "lab check", true)
					blocked = (k == fakeKey and DR.BlockEntry(fakeKey) ~= nil)
					local n = DR.Unblock(fakeName)
					unblocked = ((n or 0) >= 1 and DR.BlockEntry(fakeKey) == nil)
				end)
				DR.Send = origSend
				DR.db.blocklist[fakeKey] = prev
				if DR.refusals then DR.refusals[fakeKey] = prevRef end
				r.block09a = { ok = okRun and blocked and unblocked }
			end)
			-- 09b: /wuber improve opens & closes cleanly (empty/list path)
			guarded(r, "improve09b", function()
				local Bug = (UI and UI.Bug) or modOf(W, "UI.Bug")
				if not (Bug and fn(Bug, "OpenImprove") and fn(Bug, "CloseImprove") and fn(Bug, "ImproveShown")) then
					r.improve09b = { skip = "UI.Bug improve helpers not available" } return
				end
				local opened = Bug.OpenImprove() == true
				local isShown = Bug.ImproveShown() == true
				local copyEdit = Bug.frame and Bug.frame.copy and Bug.frame.copy.edit
				local txt = copyEdit and textOf(copyEdit) or nil
				local hasText = type(txt) == "string" and txt ~= ""
				Bug.CloseImprove(true)
				local closed = Bug.ImproveShown() == false
				r.improve09b = { ok = opened and isShown and hasText and closed }
			end)
			-- 09e: Blocked list search & newest-first order
			guarded(r, "blocked09e", function()
				if not (DR and fn(DR, "Blacklist") and fn(DR, "Unblacklist") and fn(DR, "BlockedList") and DR.db and type(DR.db.blocklist) == "table") then
					r.blocked09e = { skip = "DR.BlockedList not available" } return
				end
				local oldK, newK = "lab older rider", "lab newer rider"
				local prevOld, prevNew = DR.db.blocklist[oldK], DR.db.blocklist[newK]
				local newestFirst, searchOk = false, false
				local okRun = pcall(function()
					DR.Blacklist("Lab Older Rider", "old", true, "2026-12-01")
					DR.Blacklist("Lab Newer Rider", "new", true, "2026-12-10")
					local both = DR.BlockedList("lab ")
					local posNew, posOld
					for i, row in ipairs(both) do
						if row.key == newK then posNew = i
						elseif row.key == oldK then posOld = i end
					end
					newestFirst = (posNew ~= nil and posOld ~= nil and posNew < posOld)
					local onlyNew = DR.BlockedList("lab newer")
					searchOk = (#onlyNew == 1 and onlyNew[1].key == newK)
				end)
				DR.Unblacklist("Lab Older Rider", true)
				DR.Unblacklist("Lab Newer Rider", true)
				DR.db.blocklist[oldK] = prevOld
				DR.db.blocklist[newK] = prevNew
				r.blocked09e = { ok = okRun and newestFirst and searchOk }
			end)
			-- #762: Early leaver full Forever surname rendering via DR.CleanName
			guarded(r, "surname762", function()
				if not (DR and fn(DR, "CleanName")) then
					r.surname762 = { skip = "DR.CleanName not available" } return
				end
				local a = DR.CleanName("Jane Doe-ForeverPvE") == "Jane Doe"
				local b = DR.CleanName("Jane Doe") == "Jane Doe"
				local c = DR.CleanName("Dan-CAMWOWEU4Realm7PvE") == "Dan"
				r.surname762 = { ok = a and b and c }
			end)
			-- #766: Summons-only ride coupon round-trip (zero portal, cleaned up)
			guarded(r, "coupon766", function()
				if not (DR and fn(DR, "IssueCoupon") and fn(DR, "CouponDecide") and fn(DR, "CancelCoupon") and fn(DR, "CouponState")) then
					r.coupon766 = { skip = "Drive coupon helpers not available" } return
				end
				local fakeName, fakeKey = "Lab Coupon Rider", "lab coupon rider"
				local hadCoupons = type(W.db) == "table" and W.db.coupons ~= nil
				local prevRec = hadCoupons and type(W.db.coupons.list) == "table" and W.db.coupons.list[fakeKey] or nil
				local okAll = false
				local okRun = pcall(function()
					local issued, rec = DR.IssueCoupon(fakeName, "req-lab-1")
					local avail = issued == true and type(rec) == "table" and DR.CouponState(fakeName) == "available"
					local dSame = DR.CouponDecide(rec, { service = "summon", reqId = "req-lab-1" })
					local sameSkip = type(dSame) == "table" and dSame.zeroDue == false
					local dNext = DR.CouponDecide(rec, { service = "summon", reqId = "req-lab-2" })
					local nextApply = type(dNext) == "table" and dNext.zeroDue == true and dNext.tag == "available"
					local dPortal = DR.CouponDecide(rec, { service = "portal", reqId = "req-lab-2" })
					local noPortal = type(dPortal) == "table" and dPortal.zeroDue == false
					local cancelled = DR.CancelCoupon(fakeName) == true and DR.CouponState(fakeName) == nil
					okAll = avail and sameSkip and nextApply and noPortal and cancelled
				end)
				if type(W.db) == "table" then
					if not hadCoupons then
						W.db.coupons = nil
					elseif type(W.db.coupons) == "table" and type(W.db.coupons.list) == "table" then
						W.db.coupons.list[fakeKey] = prevRec
					end
				end
				r.coupon766 = { ok = okRun and okAll }
			end)
			-- 09h: Tall window height math, Settings > Window row, and normal -> tall -> normal restore
			guarded(r, "tall09h", function()
				if not (UI and fn(UI, "WantedHeight") and fn(UI, "ApplyHeight")) then
					r.tall09h = { skip = "Window height helpers not available" } return
				end
				if fn(UI, "Show") then UI.Show("settings") end
				if fn(UI, "OpenSettings") then UI.OpenSettings("window") end
				local st = settingsOf(W)
				local hasCtrl = st and st.controls and st.controls.winHeight ~= nil
				local win = uiState(W) and uiState(W).win
				local hasRowText = win and hasText(visibleTexts(win), "Window height") or false
				local nh, nf = UI.WantedHeight("normal")
				local th, tf = UI.WantedHeight("tall", 1080, 1.0)
				local mathOk = (nh == 600 and nf == false and type(th) == "number" and th > 600 and tf == false)
				local inC = type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown() == true
				local resizeOk = true
				if not inC and type(W.db) == "table" then
					local oldWH = W.db.winHeight
					local Kit = modOf(W, "UI.Kit")
					local function curH()
						if Kit and fn(Kit, "WinH") then return Kit.WinH() end
						return win and callm(win, "GetHeight") or nil
					end
					W.db.winHeight = "tall"
					UI.ApplyHeight(false)
					local _, curFellBack = UI.WantedHeight("tall")
					local tallH = curH()
					local tallOk = curFellBack or (type(tallH) == "number" and tallH > 600)
					W.db.winHeight = "normal"
					UI.ApplyHeight(false)
					local normH = curH()
					local normOk = (normH == 600)
					W.db.winHeight = oldWH
					UI.ApplyHeight(false)
					if fn(UI, "UpdateSettings") then UI.UpdateSettings() end
					resizeOk = tallOk and normOk
				end
				r.tall09h = { ok = hasCtrl and hasRowText and mathOk and resizeOk }
			end)
			return true
		end,
		verify = function()
			local r = data().s265
			if not r then return "skip", "2.6.5 local checks did not set up" end
			local out = {}
			local function checkRow(key, name, step)
				local v = r[key]
				if type(v) ~= "table" then
					out[#out + 1] = result(name, "skip", "did not run", step)
				elseif v.skip then
					out[#out + 1] = result(name, "skip", v.skip, step)
				elseif v.broke then
					out[#out + 1] = result(name, "look", "check broke: " .. v.broke, step)
				elseif v.ok then
					out[#out + 1] = result(name, "pass", "proved locally", step)
				else
					out[#out + 1] = result(name, "look", "check returned false", step)
				end
			end
			checkRow("goal02", "2.6.5 Tonight's goal", "265-02")
			checkRow("wish05a", "2.6.5 Closed-crew wishes", "265-05a")
			checkRow("looking05b", "2.6.5 Riders looking", "265-05b")
			checkRow("block09a", "2.6.5 Customers Block/Unblock", "265-09a")
			checkRow("improve09b", "2.6.5 /wuber improve", "265-09b")
			checkRow("blocked09e", "2.6.5 Blocked list search & order", "265-09e")
			checkRow("surname762", "2.6.5 Early leaver surname", "265-762")
			checkRow("coupon766", "2.6.5 Summons-only ride coupon", "265-766")
			checkRow("tall09h", "2.6.5 Tall window", "265-09h")
			return out
		end })

	-- a_eats_inn_fast: Wuber Eats faster delivery at an Inn (buyer card + Mage accepted offer console, local stubs restored)
	screen({ id = "a_eats_inn_fast", side = "rider",
		title = "Wuber Eats Inn fast: buyer and Mage accepted cards show resting hints, Scroll line and Ask button",
		run = function(W)
			return runOf("home")(W)
		end,
		post = function(W)
			local d = data()
			d.eatsInn = {}
			local r = d.eatsInn
			guarded(r, "check", function()
				local Eats = type(W.Eats) == "table" and W.Eats or nil
				if not (Eats and fn(Eats, "HomeCard") and fn(Eats, "Console") and fn(Eats, "IsResting")
					and fn(Eats, "BuyerInGroup") and fn(Eats, "SetBuyerResting") and fn(Eats, "HasScrollReady")) then
					r.check = { skip = "Eats Inn fast helpers not available" } return
				end
				local upf = rawget(_G, "UIParent")
				local cf = rawget(_G, "CreateFrame")
				if not (upf and type(cf) == "function") then
					r.check = { skip = "no UIParent/CreateFrame" } return
				end
				local savedEats, savedDb = {}, {}
				local keys = { "IsOn", "CardState", "IsMage", "SignedUp", "Delivering", "Couriers", "SilentText",
					"MyOrder", "Offers", "Stock", "IsResting", "BuyerInGroup", "HasScrollReady", "ActiveOrder", "InviteBlock",
					"FindLines", "PinView" }
				for _, k in ipairs(keys) do savedEats[k] = Eats[k] end
				if type(W.db) == "table" then
					savedDb.eatsCard = W.db.eatsCard
					savedDb.eatsOff = W.db.eatsOff
				end
				local holder = cf("Frame", nil, upf)
				holder:SetSize(360, 900)
				holder:SetPoint("CENTER")
				local okRun, errRun = pcall(function()
					if type(W.db) == "table" then W.db.eatsCard, W.db.eatsOff = true, false end
					local resting = false
					local inGroup = false
					local scrollReady = true
					local buyerOrder = { id = "labinn1", role = "buyer", mage = "mia-lab", mageName = "Miarosalind",
						state = "accepted", mageScroll = true, fee = 5000, at = 1, rows = { { item = "w", stacks = 1 } } }
					local mageOrder = { id = "labinn2", role = "mage", buyer = "bea-lab", buyerName = "Bea",
						map = 1411, level = 37, state = "accepted", fee = 5000, at = 1, acceptedAt = 0,
						buyerResting = false, rows = { { item = 8077, stacks = 1 } } }
					Eats.IsOn = function() return true end
					Eats.CardState = function() return "on" end
					Eats.SilentText = function() return nil end
					Eats.Couriers = function() return {} end
					Eats.IsResting = function() return resting end
					Eats.BuyerInGroup = function() return inGroup end
					Eats.HasScrollReady = function() return scrollReady end
					-- Buyer card: non-resting vs resting (with scroll) and hidden (no scroll)
					Eats.IsMage = function() return false end
					Eats.MyOrder = function() return buyerOrder end
					local card = Eats.HomeCard(holder, 320)
					local btWait = visibleTexts(card)
					local waitKey = own(W, "Faster delivery: wait at an Inn or in a city.")
					local atKey = own(W, "You're at an Inn: your Mage can reach you fast.")
					r.buyerWait = hasText(btWait, waitKey) and not hasText(btWait, atKey)
					resting = true
					Eats.RefreshCard()
					local btAt = visibleTexts(card)
					r.buyerAt = hasText(btAt, atKey) and not hasText(btAt, waitKey)
					buyerOrder.mageScroll = false
					Eats.RefreshCard()
					local btNoScroll = visibleTexts(card)
					r.buyerNoScroll = not hasText(btNoScroll, waitKey) and not hasText(btNoScroll, atKey)
					callm(card, "Hide")
					-- Mage console: buyer not resting vs resting + in group, with scrollReady true and false
					Eats.IsMage = function() return true end
					Eats.SignedUp = function() return true end
					Eats.Delivering = function() return true end
					Eats.MyOrder = function() return nil end
					Eats.Stock = function() return { water = 20, food = 0, byHand = false, rows = { { id = 8077, kind = "water", count = 20 } } } end
					Eats.Offers = function() return { mageOrder } end
					Eats.ActiveOrder = function() return mageOrder end
					Eats.InviteBlock = function() return inGroup and "grouped" or nil end
					local mNot = own(W, "Buyer is not at an Inn.")
					local mAt = own(W, "Buyer is at an Inn.")
					local mScroll = own(W, "Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast.")
					local mAsk = own(W, "Ask to meet at an Inn")
					local con = Eats.Console(holder, 320)
					local mtWait = visibleTexts(con)
					r.mageWait = hasText(mtWait, mNot) and hasText(mtWait, mAsk) and not hasText(mtWait, mAt) and not hasText(mtWait, mScroll)
					scrollReady = false
					Eats.RefreshConsole()
					local mtWaitNoScroll = visibleTexts(con)
					r.mageWaitNoScroll = hasText(mtWaitNoScroll, mNot) and not hasText(mtWaitNoScroll, mAsk) and not hasText(mtWaitNoScroll, mAt) and not hasText(mtWaitNoScroll, mScroll)
					scrollReady = true
					mageOrder.buyerResting = true
					inGroup = true
					Eats.RefreshConsole()
					local mtAt = visibleTexts(con)
					r.mageAt = hasText(mtAt, mAt) and hasText(mtAt, mScroll) and not hasText(mtAt, mNot) and not hasText(mtAt, mAsk)
					scrollReady = false
					Eats.RefreshConsole()
					local mtAtNoScroll = visibleTexts(con)
					r.mageAtNoScroll = hasText(mtAtNoScroll, mAt) and not hasText(mtAtNoScroll, mScroll) and not hasText(mtAtNoScroll, mNot) and not hasText(mtAtNoScroll, mAsk)
					r.check = { ok = r.buyerWait and r.buyerAt and r.buyerNoScroll and r.mageWait and r.mageWaitNoScroll and r.mageAt and r.mageAtNoScroll }
				end)
				for _, k in ipairs(keys) do Eats[k] = savedEats[k] end
				if type(W.db) == "table" then
					W.db.eatsCard = savedDb.eatsCard
					W.db.eatsOff = savedDb.eatsOff
				end
				callm(holder, "Hide")
				if not okRun then error(errRun, 0) end
			end)
			return true
		end,
		verify = function()
			local r = data().eatsInn
			if not r or type(r.check) ~= "table" then return "skip", "a_eats_inn_fast did not run" end
			if r.check.skip then return "skip", r.check.skip end
			if r.check.broke then return "look", "check broke: " .. r.check.broke end
			if r.check.ok then
				return "pass", "buyer card and Mage console switched cleanly between resting and non-resting states (stubs restored)"
			end
			return "look", ("buyerWait=%s buyerAt=%s buyerNoScroll=%s mageWait=%s mageWaitNoScroll=%s mageAt=%s mageAtNoScroll=%s"):format(
				tostring(r.buyerWait), tostring(r.buyerAt), tostring(r.buyerNoScroll),
				tostring(r.mageWait), tostring(r.mageWaitNoScroll), tostring(r.mageAt), tostring(r.mageAtNoScroll))
		end })

	-- Auto check: Summon callout setting default (OFF), Settings toggle row, and read-only helper gating.
	-- Local read-only check only: sends nothing, clicks nothing, changes no saved settings.
	screen({ id = "a_summon_callout", side = "driver",
		title = "Summon callout in group chat: OFF by default, Settings toggle row present, and helper gating",
		need = function(W)
			return type(W) == "table" and type(W.Drive) == "table"
				and type(W.Drive.Opt) == "function" and type(W.Drive.SummonCalloutLine) == "function"
		end,
		run = function(W, view)
			local r = runOf("settings_driving")(W, view)
			if r ~= true then return r end
			local DR = W.Drive
			local out = {}
			local function rec(name, ok, detail)
				out[#out + 1] = result(name, ok and "pass" or "look", detail)
			end
			local defVal = DR.OPT_LATE and DR.OPT_LATE.summonCallout
			rec("summon callout default OFF", defVal == false,
				"DR.OPT_LATE.summonCallout = " .. tostring(defVal))
			local curOff = DR.SummonCalloutLine("Sample Rider", false, true)
			local optIsOff = DR.Opt("summonCallout") == false
			rec("summon callout off when disabled", (not optIsOff) or curOff == nil,
				"Opt=" .. tostring(DR.Opt("summonCallout")) .. ", line=" .. tostring(curOff))
			local st = type(W.UI) == "table" and W.UI.settings
			local ctl = st and type(st.controls) == "table" and st.controls["drive.summonCallout"]
			rec("summon callout settings row", ctl ~= nil,
				ctl and "Settings > Driving switch drive.summonCallout present" or "missing drive.summonCallout switch")
			local sample = DR.SummonCalloutLine("Sample Rider", true, true)
			local gInst, gGroup = rawget(_G, "IsInInstance"), rawget(_G, "IsInGroup")
			local inInst = false
			if type(gInst) == "function" then
				local okI, inside, kind = pcall(gInst)
				if okI then
					local k = str(kind)
					inInst = (L.plain and L.plain(inside) == true) or (k ~= nil and k ~= "" and k ~= "none")
				end
			end
			local inGroup = false
			local inInstGroup = false
			if type(gGroup) == "function" then
				local okG, g = pcall(gGroup)
				inGroup = okG and (L.plain and L.plain(g) == true) or false
				local instCat = num(rawget(_G, "LE_PARTY_CATEGORY_INSTANCE"))
				local cat = instCat or 2
				local okIG, ig = pcall(gGroup, cat)
				if okIG and (L.plain and L.plain(ig) == true) then
					if instCat then
						inInstGroup = true
					else
						local okC, other = pcall(gGroup, -1)
						if not (okC and L.plain and L.plain(other) == true) then inInstGroup = true end
					end
				end
			end
			local expectNil = (not inGroup) or inInst or inInstGroup
			local helperOk
			if expectNil then
				helperOk = sample == nil
			else
				helperOk = type(sample) == "string" and (sample:find("^/ra ") ~= nil or sample:find("^/p ") ~= nil)
			end
			rec("summon callout helper", helperOk,
				"inGroup=" .. tostring(inGroup) .. ", inInst=" .. tostring(inInst) .. ", inInstGroup=" .. tostring(inInstGroup) .. ", line=" .. tostring(sample))
			data().summonCallout = out
			return true
		end,
		verify = function()
			return data().summonCallout or { result("summon callout", "skip", "did not run") }
		end })

	-- Auto check: Summon raid marker setting default (OFF), Settings toggle row, and read-only permission/env gating.
	-- Local read-only check only: sets no raid targets, changes no saved settings.
	screen({ id = "a_summon_marker", side = "driver",
		title = "Summon raid marker: OFF by default, Settings toggle row present, and party/raid read-only probe",
		need = function(W)
			return type(W) == "table" and type(W.Drive) == "table"
				and type(W.Drive.Opt) == "function" and type(W.Drive.CanMarkSummon) == "function"
				and type(W.Drive.SummonMarkerOf) == "function"
		end,
		run = function(W, view)
			local r = runOf("settings_driving")(W, view)
			if r ~= true then return r end
			local DR = W.Drive
			local out = {}
			local function rec(name, ok, detail)
				out[#out + 1] = result(name, ok and "pass" or "look", detail)
			end
			local defVal = DR.OPT_LATE and DR.OPT_LATE.summonMarker
			rec("summon marker default OFF", defVal == false,
				"DR.OPT_LATE.summonMarker = " .. tostring(defVal))
			local optIsOff = DR.Opt("summonMarker") == false
			local canWithOpt = DR.CanMarkSummon(false)
			local trackedOff = DR.SummonMarkerOf("Sample Rider")
			rec("summon marker off when disabled", (not optIsOff) or (canWithOpt == false and trackedOff == nil),
				"Opt=" .. tostring(DR.Opt("summonMarker")) .. ", canMark=" .. tostring(canWithOpt) .. ", tracked=" .. tostring(trackedOff))
			local st = type(W.UI) == "table" and W.UI.settings
			local ctl = st and type(st.controls) == "table" and st.controls["drive.summonMarker"]
			rec("summon marker settings row", ctl ~= nil,
				ctl and "Settings > Driving switch drive.summonMarker present" or "missing drive.summonMarker switch")
			local gInst, gGroup, gRaid = rawget(_G, "IsInInstance"), rawget(_G, "IsInGroup"), rawget(_G, "IsInRaid")
			local gGetMark, gSetMark = rawget(_G, "GetRaidTargetIndex"), rawget(_G, "SetRaidTarget")
			local inInst = false
			if type(gInst) == "function" then
				local okI, inside, kind = pcall(gInst)
				if okI then
					local k = str(kind)
					inInst = (L.plain and L.plain(inside) == true) or (k ~= nil and k ~= "" and k ~= "none")
				end
			end
			local inGroup, inRaid, inInstGroup = false, false, false
			if type(gRaid) == "function" then
				local okR, rd = pcall(gRaid)
				inRaid = okR and (L.plain and L.plain(rd) == true) or false
			end
			if type(gGroup) == "function" then
				local okG, g = pcall(gGroup)
				inGroup = inRaid or (okG and (L.plain and L.plain(g) == true) or false)
				local instCat = num(rawget(_G, "LE_PARTY_CATEGORY_INSTANCE"))
				local cat = instCat or 2
				local okIG, ig = pcall(gGroup, cat)
				if okIG and (L.plain and L.plain(ig) == true) then
					if instCat then
						inInstGroup = true
					else
						local okC, other = pcall(gGroup, -1)
						if not (okC and L.plain and L.plain(other) == true) then inInstGroup = true end
					end
				end
			end
			local raidPerm = false
			if inRaid then
				for _, fnName in ipairs({ "UnitIsGroupLeader", "UnitIsGroupAssistant", "UnitIsRaidOfficer" }) do
					local gfn = rawget(_G, fnName)
					if type(gfn) == "function" then
						local okP, v = pcall(gfn, "player")
						if okP and L.plain and L.plain(v) == true then raidPerm = true break end
					end
				end
			end
			local inCombat = (type(W.InCombat) == "function" and W.InCombat() == true) or false
			local hasApis = type(gGetMark) == "function" and type(gSetMark) == "function"
			local canSkipOpt = DR.CanMarkSummon(true)
			local expectCan = hasApis and (not inCombat) and inGroup and (not inInst) and (not inInstGroup) and ((not inRaid) or raidPerm)
			rec("summon marker gating", hasApis and canSkipOpt == expectCan,
				"apis=" .. tostring(hasApis) .. ", canMark=" .. tostring(canSkipOpt) .. ", expect=" .. tostring(expectCan)
				.. ", inGroup=" .. tostring(inGroup) .. ", inRaid=" .. tostring(inRaid)
				.. ", raidPerm=" .. tostring(raidPerm) .. ", inInst=" .. tostring(inInst))
			data().summonMarker = out
			return true
		end,
		verify = function()
			return data().summonMarker or { result("summon marker", "skip", "did not run") }
		end })
end
