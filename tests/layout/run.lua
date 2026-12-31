-- The layout checker's runs (tools/layout-check.lua): one game window and Wuber size, the photo
-- tour of Wuber Lab with E.check at every shot, then the late-font scenes (the font arrives after login).
--   local Run = dofile("tests/layout/run.lua")(H, E, root)
--   Run.config({ w, h, ui, scale[, drive] }, { screens = { "trips", "side:driver" }, scenes = true })
--     -> { hits, errors, broken, notes, words, shots, secs }   (words: { shot, n, budget, kind } per tour shot: the word rule)
--   errors: Lua errors in the fake game; broken: the run itself went wrong (the checker threw, the tour did not
--   finish, a screen errored or a wanted screen got no shot); notes: the rest (a page that doesn't unfold here); unused: exceptions of
--   declared screens that matched nothing (opts.judgeUnused: only a run at the gate's own size and width of words can tell)
--     opts.declared = false: the tour and the scenes only, without the declared screens
--     opts.themes / opts.looks (lists of ids): the whole run once per look and theme (a hit says which: h.theme, h.look)
--     opts.share = { k, n }: only the k-th of n shares of the run (Run.deal below); res.deal = { k, n, all, mine, tried, tour } says what it did
--     opts.pictures = "<folder>": a drawing list of every shot (tests/gallery/scene.lua), res.pictures = { { shot, file, theme, look } }
--   Run.shotList() -> { { id, side, title, views } } (the tour and the scenes)      Run.declaredList(): the declared screens
-- The declared screens (tests/gallery/screens/<id>.lua, one file a screen) are shots too, "<screen>.<state>", each opened alone in a fake
-- game of its own (tests/gallery/stage.lua): the same check, the same sizes and languages as the tour's shots.
local H, E, root = ...
local S = H.state
local Run = {}
local ALLOW = dofile(root .. "/tests/layout/allow.lua")
local WORDS = dofile(root .. "/tests/layout/words.lua")
local TYPE = dofile(root .. "/tests/layout/type.lua")
local TOFU = dofile(root .. "/tests/layout/tofu.lua")
assert(loadfile(root .. "/tests/layout/inside.lua"))(H, E).wrap(E) -- the "outside" kind
local Wear = dofile(root .. "/tests/gallery/wear.lua")
local Words = assert(loadfile(root .. "/tests/gallery/words.lua"))(E)
local Scene = assert(loadfile(root .. "/tests/gallery/scene.lua"))(H, E)
local Declared = assert(loadfile(root .. "/tests/gallery/declared.lua"))(H, root)
Run.Declared = Declared

local TL = dofile(root .. "/tools/preview/textlayout.lua")
-- (speed) the same words are measured again and again while the tour lays its screens out: remember each answer
-- (TL.PX / SNAP are fixed for a run; the caches start empty for each run)
do
	local width, layout = TL.width, TL.layout
	local wc, lc = {}, {}
	function TL.resetCache() wc, lc = {}, {} end
	function TL.width(path, size, text, scale)
		local k = tostring(path) .. "\1" .. tostring(size) .. "\1" .. tostring(scale) .. "\1" .. tostring(text)
		local v = wc[k]
		if v == nil then v = width(path, size, text, scale) wc[k] = v end
		return v
	end
	function TL.layout(path, size, text, o)
		o = o or {}
		local k = table.concat({ tostring(path), tostring(size), tostring(text), tostring(o.width), tostring(o.height), tostring(o.wrap),
			tostring(o.maxLines), tostring(o.spacing), tostring(o.scale) }, "\1")
		local v = lc[k]
		if v == nil then v = layout(path, size, text, o) lc[k] = v end
		return v
	end
end
-- every widget knows which addon's code made it (only Wuber's are checked)
E.tag({ Wuber = H.ADDONS.Wuber, WuberLab = H.ADDONS.WuberLab })

local function norm(p) return (tostring(p):gsub("\\", "/")) end

-- the world: the lab's tour client, at the game window's size in UIParent units
local function newClient(cfg, name, opts)
	local unitH = 768 / cfg.ui
	local unitW = cfg.w / cfg.h * unitH
	-- the tour: the shipped fonts' real metrics (tools/preview). The late-font scenes: the harness's own text
	-- rule, which models a string laid out before the font loaded (H.truncation's stale; button_test.lua)
	H.textMetrics = not (opts and opts.fontLate) and TL or nil
	TL.PX = cfg.h / unitH
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	TL.resetCache()
	local w = H.NewWorld({})
	w.oneKeyboard = true -- (tests/gallery/scene.lua)
	if opts and opts.fontLate then w.fontReadyAt = (w.time or 0) + 25 end
	if not (opts and opts.alone) then w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK", locale = Run.locale, languageOn = Run.locale ~= nil }) end
	local c = w:addClient(name or "Anita Lift", { spot = (opts and opts.spot) or "Undercity", class = (opts and opts.class) or "WARLOCK", money = 100000, locale = Run.locale, languageOn = Run.locale ~= nil,
		addons = (opts and opts.addons) or { "Wuber", "WuberLab" }, screenW = unitW, screenH = unitH, physW = cfg.w, physH = cfg.h })
	-- (the Daylight sweep) WUBER_LAYOUT_DAYLIGHT=1: the player always has Daylight UI on: its flight-map skin, its flight bar and its party frames
	if os.getenv("WUBER_LAYOUT_DAYLIGHT") then
		local Daylight = dofile(root .. "/tests/lib/fakes_daylight.lua")
		Daylight.attach(H, w, c, { flightTimer = true, unitFrames = true, taxiDelay = 0.2, moveTo = { 180, -80 }, banners = os.getenv("WUBER_LAYOUT_DAYLIGHT") == "banners" })
	end
	-- the chat frame where the game puts it
	local chat = c.env.DEFAULT_CHAT_FRAME
	if chat then
		chat:ClearAllPoints()
		chat:SetPoint("BOTTOMLEFT", c.env.UIParent, "BOTTOMLEFT", 32, 95)
		chat:SetSize(430, 120)
	end
	return w, c
end

local function sizes(c, cfg)
	local W = c.W
	W.db.scale = cfg.scale
	if cfg.winH then
		local K = W.Mod and W.Mod("UI.Kit")
		if K and type(K.SetWinH) == "function" then pcall(K.SetWinH, cfg.winH) end
	end
	local DR = W.Drive
	if DR and type(DR.SetScale) == "function" then pcall(DR.SetScale, cfg.scale) end
	-- (2.9.0, any size) the driving window's own size (cfg.drive: 0.8 Small, 1.25 Large), saved as the size card saves it
	if cfg.drive then
		W.db.miniScale = cfg.drive ~= 1 and cfg.drive or nil
		if type(W.Fire) == "function" then pcall(W.Fire, "SETTINGS", "miniScale") end
	end
	if W.UI and type(W.UI.ApplyScale) == "function" then pcall(W.UI.ApplyScale) end
	Wear.put(W, Run.wearing) -- the gallery's look and theme for this run, when it asks for one
end
Run.sizes = sizes

-- does a selector list take this screen? (an id, an id prefix, =<id> for that one only, side:<side>)
local function wanted(sel, s)
	if not sel then return true end
	for _, x in ipairs(sel) do
		if x:sub(1, 1) == "=" and s.id == x:sub(2) then return true end
		local side = x:match("^side:(.*)$")
		if side then
			if s.side == side then return true end
		elseif s.id == x or s.id:sub(1, #x) == x then return true end
	end
	return false
end
Run.wanted = wanted

local function listed(list, x) return x ~= nil and (", " .. list:gsub("[,%s]+", ", ") .. ","):find(", " .. x .. ",", 1, true) ~= nil end
-- every text of this problem (two, when two texts overlap) is one of the words the entry names
local function wordsFit(a, h, W)
	if not a.words then return true end
	local function named(text)
		for _, want in ipairs(a.words) do if Words.is(W, want, text) then return true end end
		return false
	end
	return h.text ~= nil and named(h.text) and (h.other == nil or named(h.other))
end

-- own: the shot's own declaration, { decl, W }, whose allow list (each entry with its reason) counts for its own shots only
local function allowed(shot, h, own)
	for _, a in ipairs(own and own.decl.allow or {}) do
		if a.kind == h.kind and listed(a.state, shot:match("%.([^./]+)/")) and (not a.key or h.key:find(a.key)) and (not a.detail or h.detail:find(a.detail))
			and (not a.locale or listed(a.locale, Run.locale or "enUS")) and wordsFit(a, h, own.W) then -- (a run with no language named is English)
			a.used = true
			return a.reason or a.known, a.known ~= nil
		end
	end
	for _, a in ipairs(ALLOW) do
		-- (language simulation) locale = "ruRU" (or a list "ruRU,deDE"): the entry is for that client language only; none: every run
		if (not a.locale or (Run.locale and (", " .. a.locale:gsub("[,%s]+", ", ") .. ","):find(", " .. Run.locale .. ",", 1, true)))
			and (not a.kind or a.kind == h.kind) and (not a.screen or shot:find(a.screen)) and (not a.key or h.key:find(a.key))
			and (not a.what or h.what:find(a.what)) and (not a.detail or h.detail:find(a.detail)) then
			if a.known then return a.known, true end
			return a.reason or "allowed"
		end
	end
	-- (2.9.0, any size) a language at another window size (tools/layout-check.lua --sizes --languages-only): which row lies across
	-- the top or bottom edge of a list that scrolls changes with every size and language (the rows above are a line taller or
	-- shorter), and the row is whole once scrolled. Those edges are judged at the gate's own size, by the entries above and the
	-- known list; here only what no scrolling mends is: a text cut short, overlapping, off the screen, or cut at a side
	if Run.sizeLang and h.kind == "clipped" and h.scrolled then
		return "the size sweep in the languages: a scrolled list's top or bottom edge (whole once scrolled; judged at the gate's own size)"
	end
	return nil
end
Run.allowed = allowed

-- the word rule: one "words" hit when the shot shows more words than its kind's budget; res.words gets a line per shot
function Run.wordHit(shot, n, words)
	local kind, budget = WORDS.budget(shot)
	if words then kind, budget = "declared", words[shot:match("/(.*)$")] or budget end -- (a declared screen's own: words = { folded = n, unfolded = n })
	local hit
	if n > budget then
		hit = { kind = "words", what = shot, detail = ("%d words, budget %d (%s)"):format(n, budget, kind), key = "words" }
	end
	return hit, kind, budget
end

local function record(res, shot, hits, nwords, typeHits, own, words)
	local seen = {}
	if res.took then res.took[#res.took + 1] = shot end -- (every shot that was judged: tools/layout-check.lua --shots)
	local worn = Run.wearing or {}
	for _, h in ipairs(typeHits or {}) do hits[#hits + 1] = h end
	if nwords then
		local hit, kind, budget = Run.wordHit(shot, nwords, words)
		res.words[#res.words + 1] = { shot = shot, n = nwords, budget = budget, kind = kind }
		if hit then hits[#hits + 1] = hit end
	end
	for _, h in ipairs(hits) do
		local k = h.kind .. "|" .. h.key
		if not seen[k] then
			seen[k] = true
			h.shot, h.theme, h.look = shot, worn.theme, worn.look
			h.allowed, h.known = allowed(shot, h, own)
			res.hits[#res.hits + 1] = h
		end
	end
end

-- the drawing list of the screen E.check has just looked at (Run.config sets Run.lastScene when pictures are asked for)
local function picture(res, shot, scene)
	if not (res.pictures and scene) then return end
	local worn = Run.wearing or {}
	res.pictureN = (res.pictureN or 0) + 1
	local file = ("%s-%04d.json"):format(res.pictureTag, res.pictureN)
	Scene.write(res.pictureDir .. "/" .. file, scene)
	res.pictures[#res.pictures + 1] = { shot = shot, file = file, theme = worn.theme, look = worn.look }
end

local function errorsFrom(res, w, from)
	for i = from + 1, #w.errors do
		local e = tostring(w.errors[i])
		res.errors[#res.errors + 1] = e:match("^[^\n]*")
	end
	return #w.errors
end
-- Wuber catches its own errors (W.Error): the game's list never hears of them
local function caughtBy(res, name, W)
	for _, e in ipairs(W and W.errorLog or {}) do res.errors[#res.errors + 1] = ("%s: Wuber caught an error in %s: %s"):format(name, e.where, e.text:match("^[^\n]*")) end
end

-- The Lab's own tour shots for two Settings rows this tree removed for good ("Who summons" and "Report a bug"). The
-- Lab's shot list stays as it is for older branches, so the tour skips them here ("no setting called ..."): they are
-- neither a broken run nor asked for. Nothing else is ever listed here.
local GONE_SHOTS = { settings_summoner = true, settings_bug = true }

-- What a shot leaves open stands beside every later page, is counted with its words and holds back the notes other shots are about.
-- Before every shot of the tour, and at its end, every card of UI.Float is off the screen: the shot's own clean-up comes first, and a card
-- it forgot is closed here and named in a note, so that nobody takes it for the next page's. (A shot that shows a card opens it itself.)
function Run.clearCards(L, c, res)
	local reset, last = L.PhotoReset, "the start"
	for _, s in ipairs(L.PHOTO_SCREENS) do
		local run = s.run
		if type(run) == "function" then s.run = function(...) last = s.id return run(...) end end
	end
	L.PhotoReset = function(...)
		if type(reset) == "function" then reset(...) end
		local left = {}
		for name, f in pairs(c.env) do
			if type(name) == "string" and name:find("^Wuber") and type(f) == "table" and rawget(f, "hold") and rawget(f, "column") and rawget(f, "open") == true
				and type(f.Close) == "function" then left[#left + 1] = name end
		end
		table.sort(left)
		for _, name in ipairs(left) do
			c.env[name]:Close(true)
			c.env[name]:Hide()
			res.notes[#res.notes + 1] = last .. " left " .. name .. " open: closed before the next shot"
		end
	end
end

-- the tour at this size: E.check at each Screenshot()
local function tour(cfg, res, sel)
	local w, c = newClient(cfg)
	w:advance(15)
	local W = c.W
	W.db.rides[#W.db.rides + 1] = { dest = "Ratchet", driver = "Real Driver", price = 5000, at = 1700000000, stars = 4 }
	W.db.favs["real driver"] = true
	W.db.tipPct = 10
	W.db.fx = W.db.fx or "full"
	-- (2.8.2) the realm type question (UI.InFlight): this world names no realm type, so its row would stand on Ride home from 60 s after
	-- login on, in every shot of it. Not now, as a player says it; its own pictures are the gallery's (home_realm)
	local Kept = W.Mod("UI.InFlight")
	if type(Kept) == "table" and type(Kept.Acts) == "table" and type(Kept.Acts.later) == "function" then Kept.Acts.later() end
	sizes(c, cfg)
	local L = c.ns.WuberLab
	if not (L and L.TourStart and L.PHOTO_SCREENS) then error("Wuber Lab has no photo tour (L.TourStart)") end
	-- a client in another language: the Lab names Settings rows and searches by their ENGLISH text, which that client no
	-- longer shows. Row names go through the client's own words (W.L, the same key the code uses); the one search the Lab
	-- types as a word ("passphrase") types the row's own translated label, the row found by what the client shows.
	if Run.locale then
		local openSetting = L.PhotoOpenSetting
		if type(openSetting) == "function" then
			L.PhotoOpenSetting = function(UI, P, label) return openSetting(UI, P, W.L[label]) end
		end
		local okp, Panel = pcall(W.Mod, "UI.Settings.Panel")
		if okp and type(Panel) == "table" and type(Panel.search) == "function" then
			local search = Panel.search
			Panel.search = function(q, ...)
				if q == "passphrase" then q = W.L["Show ride passphrase"]:lower() end
				return search(q, ...)
			end
		end
	end
	-- the tip card and the new World map: tests/layout/extra_screens.lua adds them when their modules exist
	do
		local ch = loadfile(root .. "/tests/layout/extra_screens.lua")
		if ch then
			local okx, X = pcall(ch)
			if okx and type(X) == "table" then
				if X.stubWorld then pcall(X.stubWorld, c) end
				local oki, why = pcall(X.install, L, W)
				if not oki then res.broken[#res.broken + 1] = "extra screens: " .. tostring(why) end
			end
		end
	end
	Run.clearCards(L, c, res)
	-- the game's flight map, open at a flight master's: the lab's gated "bird" shot (Wuber's "Skip the
	-- bird" card, UI.Bird, beside the map) is taken in every sweep. The harness can't time flights: Wuber's own
	-- lookups are answered like tests/ui/bird_test.lua does. (Mia, the demo driver, summons to Thunder Bluff.)
	W.FlightCost = function(_, to) if to == "Thunder Bluff" then return 4700, 1 elseif to == "Crossroads" then return 300, 1 end end
	W.FlightTime = function(_, to) if to == "Thunder Bluff" then return 420, "est" elseif to == "Crossroads" then return 150, "est" end end
	-- the longest bird card: a 12-letter short name, "Thunder Bluff", gold+silver+copper, "about", the "really" branch
	do
		local drivers = W.UI.Drivers
		W.UI.Drivers = function(...)
			local out = {}
			for i, d in ipairs(drivers(...)) do
				local x = {}
				for k, v in pairs(d) do x[k] = v end
				if x.dest == "Thunder Bluff" or x.key == "mia runner" then x.short, x.dest, x.price = "Wolfgangbert", "Thunder Bluff", 1234567 end
				out[i] = x
			end
			return out
		end
	end
	local ids
	local hasBird, needsMap = false, false
	if res.screens then
		ids = {}
		for _, s in ipairs(L.PhotoScreens and L.PhotoScreens() or L.PHOTO_SCREENS) do
			if wanted(res.screens, s) and not GONE_SHOTS[s.id] and (s.id == "bird" or not s.need) then
				ids[#ids + 1] = s.id
				if s.id == "bird" then hasBird = true
				elseif s.id == "cant_fly_card" then needsMap = true end -- (it reads the points of a map opened earlier)
			end
		end
		if #ids == 0 then return 0 end
	end
	if not ids or hasBird or needsMap then
		w:openTaxiMap(c, { { name = "Orgrimmar, Durotar", type = "CURRENT", cost = 0, x = 0.6, y = 0.3 },
			{ name = "Crossroads, The Barrens", type = "REACHABLE", cost = 300, x = 0.5, y = 0.5 },
			{ name = "Thunder Bluff, Mulgore", type = "REACHABLE", cost = 500, x = 0.4, y = 0.6 } }) -- (rec: TaxiFrame, the frame the real client shows, at its measured size)
		if ids and not hasBird then
			local tf = c.env.TaxiFrame
			if tf and tf.Hide then tf:Hide() end
			c.W.Fire("TAXIMAP_CLOSED")
		end
	end
	local n, byShot, wordsOf, typeOf, sceneOf = 0, {}, {}, {}, {}
	c.env.Screenshot = function()
		n = n + 1
		local ok, hits, _, nwords, fonts = pcall(E.check, c, { TL = TL, collect = Run.collectFn })
		if not ok then res.broken[#res.broken + 1] = "the checker threw: " .. tostring(hits) hits = {} nwords = nil end
		if ok and os.getenv("WUBER_LAYOUT_DAYLIGHT") then
			Run.dayOverlap = Run.dayOverlap or assert(loadfile(root .. "/tests/layout/daylight.lua"))(H, E, root).overlapTop
			for _, h in ipairs(Run.dayOverlap(c)) do hits[#hits + 1] = h end
		end
		byShot[n] = hits
		wordsOf[n] = nwords
		sceneOf[n] = Run.lastScene
		-- (debugging) WUBER_LAYOUT_DUMP="<lua pattern>|<file>": append the box, ink and font of every shown text matching the pattern
		local dumpEnv = os.getenv("WUBER_LAYOUT_DUMP")
		if dumpEnv and ok then
			local pat, path = dumpEnv:match("^(.*)|(.-)$")
			local fh = pat and io.open(path, "a")
			if fh then
				local okS, sc = pcall(E.scan, c)
				for _, t in ipairs(okS and sc.texts or {}) do
					if t.text:find(pat) then
						local s = H.state[t.obj]
						local o = H.state[t.obj].parent
						local pr = o and H.rect(o)
						fh:write(("n=%d %s | %q | rect %.0fx%.0f ink %.0fx%.0f | font %s %s | owner %s %s\n"):format(n, tostring(Run.locale), t.text, t.rect.r - t.rect.l, t.rect.t - t.rect.b,
							t.ink.r - t.ink.l, t.ink.t - t.ink.b, tostring(s.font and s.font.path), tostring(s.font and s.font.size), tostring(o and H.state[o].otype),
							pr and ("%.0fx%.0f"):format(pr.w, pr.h) or "-"))
					end
				end
				fh:close()
			end
		end
		typeOf[n] = ok and TYPE.judge(fonts, TYPE.allowed(c)) or nil
		if ok then -- (language simulation) the tofu kind: a text its font cannot draw
			typeOf[n] = typeOf[n] or {}
			for _, h in ipairs(TOFU.judge(fonts, root)) do typeOf[n][#typeOf[n] + 1] = h end
		end
		c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end)
	end
	c:slash("/lab")
	w:advance(1)
	W.UI.Toggle(true)
	w:advance(2)
	-- why the lab skipped a shot (its log line "skip i/n <id> <view>: <why>")
	local skips = {}
	local log = L.Log
	L.Log = function(area, msg, ...)
		if area == "photo" then
			local id, view, why = tostring(msg):match("^skip %d+/%d+ (%S+) (%S+): (.*)$")
			if id then skips[#skips + 1] = { id = id, view = view, why = why } end
		end
		if log then return log(area, msg, ...) end
	end
	local errs = #w.errors
	if not L.TourStart(ids and { only = ids, subset = "layout" } or nil) then error("the tour did not start") end
	for _ = 1, 4000 do
		if not L.Touring() then break end
		w:advance(0.5)
	end
	L.Log = log
	if L.Touring() then res.broken[#res.broken + 1] = "the tour was still running after 33 game minutes" end
	local pt = c.env.WuberLabDB and c.env.WuberLabDB.photoTour or {}
	local got = {}
	for k = 1, n do
		local r = (pt.shots or {})[k] or {}
		if r.id then got[r.id] = true end
		record(res, tostring(r.id or ("shot" .. k)) .. "/" .. tostring(r.view or "?"), byShot[k] or {}, wordsOf[k], typeOf[k])
		picture(res, tostring(r.id or ("shot" .. k)) .. "/" .. tostring(r.view or "?"), sceneOf[k])
	end
	-- a page that doesn't unfold at this size is the tour's rule (a note); any other skip is a broken run
	local fine = {}
	for _, s in ipairs(skips) do
		if GONE_SHOTS[s.id] then
			res.notes[#res.notes + 1] = "skipped " .. s.id .. " " .. s.view .. ": " .. s.why .. " (a shot this tree no longer has)"
		elseif s.why:find("doesn't unfold here", 1, true) or s.why:find("its folded shot was skipped", 1, true) then
			fine[s.id] = true
			res.notes[#res.notes + 1] = "skipped " .. s.id .. " " .. s.view .. ": " .. s.why
		else
			res.broken[#res.broken + 1] = "the tour skipped " .. s.id .. " " .. s.view .. ": " .. s.why
		end
	end
	local lt = L.lastTour or {}
	for _, s in ipairs(lt.missed or {}) do if not GONE_SHOTS[tostring(s):match("^[%w_]+")] then res.broken[#res.broken + 1] = "the tour took no shot of " .. tostring(s) end end
	for _, id in ipairs(ids or {}) do
		if not got[id] and not fine[id] then res.broken[#res.broken + 1] = "no shot of " .. id .. " (asked for)" end
	end
	errorsFrom(res, w, errs)
	caughtBy(res, "the tour", W)
	return n
end

---------------------------------------------------------------------------
-- Scenes the tour can't show: the font arrives after login (the Paused bar, "Advertis...")
---------------------------------------------------------------------------

local SCENES = {}
-- the floating Drive bar, open and Paused, the window never opened; the font arrives 25 s after login
SCENES[#SCENES + 1] = { id = "login_paused", side = "driver", run = function(cfg, res)
	local w, c = newClient(cfg, "Anita Lift", { fontLate = true, alone = true, addons = { "Wuber" }, spot = "Orgrimmar" })
	w:advance(15)
	sizes(c, cfg)
	local W = c.W
	if not (W.Driver and W.Driver.SetOnline and W.Driver.SetPaused) then return "no W.Driver.SetPaused" end
	W.Driver.SetOnline(true)
	W.Driver.SetPaused(true)
	w:advance(1)
	w:advance(math.max(0, w.fontReadyAt - w.time) + 3)
	return E.check(c, { TL = TL, collect = Run.collectFn }), w
end }
-- the window opened on the Drive tab while the font loads, then it arrives
SCENES[#SCENES + 1] = { id = "login_drive", side = "driver", run = function(cfg, res)
	local w, c = newClient(cfg, "Anita Lift", { fontLate = true, alone = true, addons = { "Wuber" }, spot = "Orgrimmar" })
	w:advance(15)
	sizes(c, cfg)
	local W = c.W
	W.db.coach = true
	if W.Char then W.Char().frontDoor = true end
	W.Char().wizard = true
	W.UI.Toggle(true)
	w:advance(2)
	if not W.UI.SelectTab then return "no W.UI.SelectTab" end
	W.UI.SelectTab("Drive")
	w:advance(2)
	w:advance(math.max(0, w.fontReadyAt - w.time) + 3)
	return E.check(c, { TL = TL, collect = Run.collectFn }), w
end }
-- (2.9.1) WUBER HOUR: Rider list row with WUBER HOUR badge
SCENES[#SCENES + 1] = { id = "wuberhour_list", side = "rider", run = function(cfg, res)
	local w, c = newClient(cfg, "Pip Rider", { alone = true, addons = { "Wuber" }, spot = "Orgrimmar" })
	w:advance(15)
	sizes(c, cfg)
	local W = c.W
	W.db.coach = true
	if W.Char then W.Char().frontDoor = true end
	local now = W.Now and W.Now() or 100
	W.drivers = W.drivers or {}
	W.drivers["wuberhourlock"] = {
		key = "wuberhourlock", name = "Wuberhourlock", service = "Wuberhourlock",
		dest = "Undercity", mapID = 1458, x = 0.5, y = 0.5, price = 6700, state = "open",
		team = 3, seats = 4, queue = 0, heard = now, ver = W.VERSION, glow = "3", glowTier = 2,
		wuberHour = true,
	}
	W.drivers["normallock"] = {
		key = "normallock", name = "Normallock", service = "Normallock",
		dest = "Undercity", mapID = 1458, x = 0.5, y = 0.5, price = 10000, state = "open",
		team = 3, seats = 4, queue = 0, heard = now, ver = W.VERSION,
	}
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	W.UI.Refresh(true)
	w:advance(1)
	return E.check(c, { TL = TL, collect = Run.collectFn }), w
end }
-- (2.9.1) WUBER HOUR: Rider Confirm card with WUBER HOUR banner
SCENES[#SCENES + 1] = { id = "wuberhour_confirm", side = "rider", run = function(cfg, res)
	local w, c = newClient(cfg, "Pip Rider", { alone = true, addons = { "Wuber" }, spot = "Orgrimmar" })
	w:advance(15)
	sizes(c, cfg)
	local W = c.W
	W.db.coach = true
	if W.Char then W.Char().frontDoor = true end
	local now = W.Now and W.Now() or 100
	W.drivers = W.drivers or {}
	W.drivers["wuberhourlock"] = {
		key = "wuberhourlock", name = "Wuberhourlock", service = "Wuberhourlock",
		dest = "Undercity", mapID = 1458, x = 0.5, y = 0.5, price = 6700, state = "open",
		team = 3, seats = 4, queue = 0, heard = now, ver = W.VERSION, glow = "3", glowTier = 2,
		wuberHour = true,
	}
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("confirm", "wuberhourlock")
	W.UI.Refresh(true)
	w:advance(1)
	return E.check(c, { TL = TL, collect = Run.collectFn }), w
end }
-- (2.9.1) WUBER HOUR: Rider Pay card with crossed-out 5g -> 2g 50s BALLER button + GLOW UP sign
SCENES[#SCENES + 1] = { id = "wuberhour_pay", side = "rider", run = function(cfg, res)
	local w, c = newClient(cfg, "Pip Rider", { alone = true, addons = { "Wuber" }, spot = "Undercity" })
	w:advance(15)
	sizes(c, cfg)
	local W = c.W
	W.db.coach = true
	if W.Char then W.Char().frontDoor = true end
	local now = W.Now and W.Now() or 100
	W.drivers = W.drivers or {}
	W.drivers["wuberhourlock"] = {
		key = "wuberhourlock", name = "Wuberhourlock", service = "Wuberhourlock",
		dest = "Undercity", mapID = 1458, x = 0.5, y = 0.5, price = 6700, state = "open",
		team = 3, seats = 4, queue = 0, heard = now, ver = W.VERSION, glow = "3", glowTier = 2,
		wuberHour = true,
	}
	W.ride = {
		id = "whpay1", driver = "Wuberhourlock", addr = "Wuberhourlock", driverKey = "wuberhourlock",
		service = "Wuberhourlock", dest = "Undercity", price = 6700, state = "arrived",
		wuberHour = true, startedAt = now - 30, arrivedAt = now - 5,
	}
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("found")
	W.UI.Refresh(true)
	w:advance(1)
	return E.check(c, { TL = TL, collect = Run.collectFn }), w
end }
-- (2.9.1) WUBER HOUR: Driver Drive-tab 4:15 "Join today / Not today" card
SCENES[#SCENES + 1] = { id = "drive_wuberhour_card", side = "driver", run = function(cfg, res)
	local w, c = newClient(cfg, "Anita Lift", { alone = true, addons = { "Wuber" }, spot = "Undercity" })
	w:advance(15)
	sizes(c, cfg)
	local W = c.W
	W.db.coach = true
	if W.Char then W.Char().frontDoor = true end
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	c.env.GetGameTime = function() return 16, 15 end
	c.env.GetServerTime = function() return 1797783300 end
	W.UI.Toggle(true)
	w:advance(2)
	if not W.UI.SelectTab then return "no W.UI.SelectTab" end
	W.UI.SelectTab("Drive")
	if W.Driver and W.Driver.Refresh then W.Driver.Refresh(true) end
	w:advance(1)
	return E.check(c, { TL = TL, collect = Run.collectFn }), w
end }
-- (2.9.2) Floating driving bar with Skip and Gift icon buttons: empty vs rider, Small vs Large, two living skins + Daylight
local function miniSkipGiftScene(cfg, o)
	local w, c = newClient(cfg, "Anita Lift", { alone = true, addons = { "Wuber" }, spot = "Undercity" })
	if o.daylightAddon then
		local Daylight = dofile(root .. "/tests/lib/fakes_daylight.lua")
		Daylight.attach(H, w, c, { flightTimer = false, unitFrames = true })
	end
	w:advance(15)
	sizes(c, cfg)
	local W = c.W
	W.db.advanced = true
	W.db.coach = true
	W.db.dragTipSeen = true
	if W.Char then W.Char().frontDoor = true W.Char().wizard = true end
	if type(W.Fire) == "function" then W.Fire("SETTINGS", "advanced") end
	if o.skin then
		if W.Theme and W.Theme.Skins and type(W.Theme.Skins.Set) == "function" then
			pcall(W.Theme.Skins.Set, o.skin)
		elseif W.Theme and type(W.Theme.SetTheme) == "function" then
			pcall(W.Theme.SetTheme, o.skin)
		end
	elseif o.theme and W.Theme and type(W.Theme.SetTheme) == "function" then
		pcall(W.Theme.SetTheme, o.theme)
	end
	if o.driveSize and W.UI and type(W.UI.SetDriveSize) == "function" then
		pcall(W.UI.SetDriveSize, o.driveSize)
	end
	local DR, D = W.Drive, W.Driver
	if not (DR and D and DR.Button and D.UpdateMini) then return "no Drive mini console" end
	local r
	if o.withRider then
		r = w:addClient("Dan Rider", { spot = "Orgrimmar", class = "MAGE", money = 100000 })
		w:advance(15)
	end
	DR.SetOpen(true)
	if o.withRider and r then
		w:advance(8)
		r.W.RequestRide("anita lift")
		w:advance(9)
	else
		w:advance(15)
	end
	if W.UI and W.UI.IsShown and W.UI.IsShown() then W.UI.Toggle(false) end
	w:advance(2)
	if DR.Button.Refresh then DR.Button.Refresh() end
	if D.SyncMini then D.SyncMini() end
	local m = c.env.WuberDriveMini
	if m then m.dirty = true end
	D.UpdateMini()
	w:advance(0.5)
	m = c.env.WuberDriveMini
	if not (m and m:IsShown()) then return "WuberDriveMini did not show" end
	if o.withRider then
		if not (m.skip and m.skip:IsShown() and m.gift and m.gift:IsShown()) then
			return "Skip and Gift icon buttons did not show with a rider"
		end
	else
		-- (3.0.0: with nobody in the queue the two stay where they are, off, each with its reason: a picture to judge like the others)
		for _, b in ipairs({ m.skip or false, m.gift or false }) do
			if b and b:IsShown() and not b.inactive then error("Skip or Gift can be used with an empty queue") end
		end
	end
	return E.check(c, { TL = TL, collect = Run.collectFn }), w
end

SCENES[#SCENES + 1] = { id = "mini_sg_empty_small", side = "driver", run = function(cfg)
	return miniSkipGiftScene(cfg, { withRider = false, driveSize = "small", skin = "arcane_plasma" })
end }
SCENES[#SCENES + 1] = { id = "mini_sg_rider_small", side = "driver", run = function(cfg)
	return miniSkipGiftScene(cfg, { withRider = true, driveSize = "small", skin = "arcane_plasma" })
end }
SCENES[#SCENES + 1] = { id = "mini_sg_empty_large", side = "driver", run = function(cfg)
	return miniSkipGiftScene(cfg, { withRider = false, driveSize = "large", skin = "fel_fire" })
end }
SCENES[#SCENES + 1] = { id = "mini_sg_rider_large", side = "driver", run = function(cfg)
	return miniSkipGiftScene(cfg, { withRider = true, driveSize = "large", skin = "fel_fire" })
end }
SCENES[#SCENES + 1] = { id = "mini_sg_empty_daylight", side = "driver", run = function(cfg)
	return miniSkipGiftScene(cfg, { withRider = false, driveSize = "small", theme = "daylight", daylightAddon = true })
end }
SCENES[#SCENES + 1] = { id = "mini_sg_rider_daylight", side = "driver", run = function(cfg)
	return miniSkipGiftScene(cfg, { withRider = true, driveSize = "large", theme = "daylight", daylightAddon = true })
end }

---------------------------------------------------------------------------
-- The declared screens (tests/gallery/screens): each state and width in a fake game of its own
---------------------------------------------------------------------------

local Stage = assert(loadfile(root .. "/tests/gallery/stage.lua"))(H, E, { root = root, newClient = newClient, sizes = sizes, wear = function(c, wear) return Wear.put(c.W, wear) end })
Run.Stage = Stage

-- One run dealt onto n processes (tools/layout-check.lua --deal N), so that the cores of one machine walk it together. The Lab's tour is one
-- walk, each shot standing where the one before left it: it is never cut, and share 1 has all of it, with the late-font scenes. A declared
-- screen opens in a fake game of its own, so these can be dealt: whole files, the largest first, each to the share with the least to do (the
-- lower one of two), in every share by the same list. Run.deal() -> { { [screen id] = true }, ... }, every screen in exactly one share.
Run.TOUR_COST = 250 -- what the tour and the scenes take, counted in declared shots
function Run.deal(n)
	local size, order, out, load = {}, {}, {}, {}
	for _, d in ipairs(Declared.list()) do size[d.id] = 0 order[#order + 1] = d.id end
	for _, s in ipairs(Declared.shots()) do size[s.decl.id] = size[s.decl.id] + #s.views end
	table.sort(order, function(a, b) if size[a] ~= size[b] then return size[a] > size[b] end return a < b end)
	for k = 1, n do out[k], load[k] = {}, 0 end
	load[1] = Run.TOUR_COST
	for _, id in ipairs(order) do
		local best = 1
		for k = 2, n do if load[k] < load[best] then best = k end end
		out[best][id], load[best] = true, load[best] + size[id]
	end
	return out
end

-- wears: every look and theme asked for; the screen is opened once and changes its clothes, as in Settings
-- over(): called when a shot's game is no longer needed
local function declaredShots(cfg, res, sel, wears, plain, over)
	-- WUBER_LAYOUT_NAMES=cyrillic (latin, hangul, han, simplified, mixed): every other player on these screens has a name in those letters
	if os.getenv("WUBER_LAYOUT_NAMES") then
		local Names = dofile(root .. "/tests/v3_names/names.lua")
		cfg.names = function(W) Names.put(W, os.getenv("WUBER_LAYOUT_NAMES")) end
	end
	local ran = {} -- shot -> how many of its widths
	local share = res.deal
	local mine = share and Run.deal(share.n)[share.k]
	for _, shot in ipairs(Declared.shots()) do
		local asked = wanted(sel, shot)
		if share and asked then
			share.all = share.all + #shot.views
			if mine[shot.decl.id] then share.mine = share.mine + #shot.views end
		end
		if asked and (not share or mine[shot.decl.id]) then
			for _, view in ipairs(shot.views) do
				local name = shot.id .. "/" .. view
				if share then share.tried[#share.tried + 1] = name end
				Run.wearing = nil
				local W
				local ok, w, note = pcall(Stage.run, shot, view, cfg, wears, function(c, wear, frame, judge)
					Run.wearing, W = wear, c.W
					local hits, _, nwords, fonts = E.check(c, { TL = TL, collect = Run.collectFn, within = shot.decl.parent ~= "screen" and frame or nil })
					local more = TYPE.judge(fonts, TYPE.allowed(c)) or {}
					for _, h in ipairs(TOFU.judge(fonts, root)) do more[#more + 1] = h end
					local problems, named = judge(fonts)
					for _, h in ipairs(problems) do more[#more + 1] = h end
					-- the picture says whether the words the state must show can be read (tools/gallery.py)
					if Run.lastScene then for obj, words in pairs(named) do Run.lastScene.of[obj].must = words end end
					record(res, name, hits, nwords, more, { decl = shot.decl, W = W }, shot.state.words or shot.decl.words)
					picture(res, name, Run.lastScene)
					res.shots = res.shots + 1
				end)
				if not ok then res.broken[#res.broken + 1] = name .. ": " .. tostring(w)
				else
					if note then res.notes[#res.notes + 1] = name .. ": " .. note end
					if w then
						errorsFrom(res, w, 0)
						caughtBy(res, name, W)
						ran[shot.id] = (ran[shot.id] or 0) + 1
					end
				end
				Run.wearing = nil
				over()
			end
		end
	end
	-- an exception that matched nothing, though each of its states ran in both widths: it hides nothing any more and should go
	if plain then
		local all = {}
		for _, shot in ipairs(Declared.shots()) do all[shot.id] = ran[shot.id] == #shot.views end
		for _, d in ipairs(Declared.list()) do
			for i, a in ipairs(d.allow or {}) do
				local judged = not a.used and (not a.locale or listed(a.locale, Run.locale))
				for s in a.state:gmatch("[^,%s]+") do judged = judged and all[d.id .. "." .. s] end
				if judged then
					res.unused[#res.unused + 1] = ("%s.lua: allow[%d] (%s: %s) matches nothing%s: take it out"):format(d.id, i, a.kind, a.reason or a.known, a.locale and " in " .. Run.locale or "")
				end
			end
		end
	end
	for _, p in ipairs(Declared.problems) do res.broken[#res.broken + 1] = "declared screen " .. p end
end

-- every look and theme asked for, as { { theme, look }, ... }; none asked for: one plain entry, whatever Wuber opens with
local function wearsOf(opts)
	local out = {}
	for _, look in ipairs(opts.looks or { false }) do
		for _, theme in ipairs(opts.themes or { false }) do out[#out + 1] = { theme = theme or nil, look = look or nil } end
	end
	return out
end

-- a selector with a dot ("trips.", "trips.empty") names declared screens only: the tour need not start for those
local function toursToo(sel)
	if not sel then return true end
	for _, x in ipairs(sel) do if not x:find(".", 1, true) then return true end end
	return false
end

function Run.config(cfg, opts)
	opts = opts or {}
	local t0 = os.clock()
	local res = { hits = {}, errors = {}, broken = {}, notes = {}, unused = {}, words = {}, took = {}, shots = 0, screens = opts.screens }
	if opts.share then res.deal = { k = opts.share.k, n = opts.share.n, all = 0, mine = 0, tried = {} } end
	if opts.pictures then res.pictures, res.pictureDir, res.pictureTag = {}, opts.pictures, opts.pictureTag or "shot" end
	local plainCheck = E.check
	if opts.pictures then
		-- the picture is of the moment the check looks at: the same frames, places and words
		E.check = function(c, o)
			local a, b, n, f = plainCheck(c, o)
			Run.lastScene = Scene.take(c)
			return a, b, n, f
		end
	end
	TL.STRETCH = opts.stretch and (1 + opts.stretch / 100) or 1 -- (tools/layout-check.lua --stretch N)
	Run.locale = opts.locale -- (tools/layout-check.lua --locale xxYY) the clients' language
	Run.sizeLang = opts.sizeLang and true or nil -- (2.9.0, any size) a language at another window size: allowed() above
	-- (job 2893) --text-rule flat: the first draft's flat 6%; --probe <fixture>: what a probe run measured decides "cut" for the strings it measured
	-- (tests/lib/probe_learn.lua); opts.collect(fs, t, name): called for every shown text (tools/rec/probe-labels.lua)
	TL.FLAT = opts.textRule == "flat" or nil
	if Run.locale then TL.LF.installCaseModel() end -- (language simulation) a letter cut in two and upper-cased breaks, as the real client's
	Run.collectFn = opts.collect
	if opts.labels then -- every drawn string with a box: res.labels[key] = { text, font, size, box, maxLines, wrap, effs = { eff = true } }
		res.labels = {}
		local PL = dofile(root .. "/tests/lib/probe_learn.lua")
		Run.collectFn = function(fs)
			local path, size, text, box, maxLines, wrap, eff = H.textBox(fs)
			if not box or text == "" then return end
			local key = PL.labelKey(path, size, text, box, maxLines, wrap)
			local row = res.labels[key]
			if not row then
				row = { text = TL.plain(text):gsub("\n", "\n"), font = (tostring(path or ""):gsub("\\", "/"):match("([^/]+)$") or ""):lower(), size = size, box = tonumber(("%.1f"):format(box)),
					maxLines = maxLines or 0, wrap = wrap, effs = {} }
				res.labels[key] = row
			end
			row.effs[("%.3f"):format(eff or 1)] = true
		end
	end
	H.measuredCut, H.measuredCutSeen = nil, nil
	if opts.probe then
		local PL = dofile(root .. "/tests/lib/probe_learn.lua")
		local fx = assert(PL.load(opts.probe))
		local seen = {}
		H.measuredCut, H.measuredCutSeen = PL.cutFn(fx, seen), seen
		res.probe = { fx = fx, seen = seen }
	end
	local wears = wearsOf(opts)
	-- (3.0.0) opts.release (tools/layout-check.lua's own runs): a game that has been looked at is given back at once. The fake game keeps
	-- every one until H.release, and each declared screen opens one of its own: some 15 MB a shot, 3 to 5 GB a run. A test keeps its games:
	-- what they did wrong is read after it (tests/run.lua). One that looks at very many gives release = T.letGo, which reads that first.
	local function over()
		if not opts.release then return end
		Run.lastScene = nil
		if type(opts.release) == "function" then opts.release() else H.release() end
	end
	local tours = toursToo(opts.screens)
	if res.deal then
		res.deal.tour = not tours and "none" or res.deal.k == 1 and "here" or "-" -- (none: the screens asked for are all declared ones)
		tours = res.deal.tour == "here"
	end
	for _, wear in ipairs(tours and wears or {}) do
		Run.wearing = wear
		res.shots = res.shots + tour(cfg, res, opts.screens)
		over()
		for _, sc in ipairs(opts.scenes ~= false and SCENES or {}) do
			if wanted(opts.screens, sc) then
				Run.lastScene = nil
				local ok, hits, w = pcall(sc.run, cfg, res)
				if not ok then res.broken[#res.broken + 1] = sc.id .. ": " .. tostring(hits)
				elseif type(hits) == "string" then res.notes[#res.notes + 1] = sc.id .. " skipped: " .. hits
				else
					record(res, sc.id .. "/folded", hits)
					picture(res, sc.id .. "/folded", Run.lastScene)
					res.shots = res.shots + 1
					if w then errorsFrom(res, w, 0) end
				end
				over()
			end
		end
	end
	Run.wearing = nil
	if opts.scenes ~= false and opts.declared ~= false then declaredShots(cfg, res, opts.screens, wears, opts.judgeUnused, over) end
	E.check, Run.lastScene = plainCheck, nil
	res.secs = os.clock() - t0
	if res.probe then -- the learner's count: how many of the strings the sweep drew were never measured
		local PL = dofile(root .. "/tests/lib/probe_learn.lua")
		res.probeNote = PL.coverageLine(res.probe.seen)
		H.measuredCut = nil
	end
	TL.FLAT, Run.collectFn = nil, nil
	TL.LF.removeCaseModel()
	return res
end

function Run.shotList()
	local cfg = { w = 1920, h = 1080, ui = 1, scale = 1 }
	local w, c = newClient(cfg)
	local L = c.ns.WuberLab
	local out = {}
	for _, s in ipairs(L.PHOTO_SCREENS or {}) do
		out[#out + 1] = { id = s.id, side = s.side or "?", title = s.title or "", views = (s.only == "unfolded" and "unfolded") or (s.unfold and "folded+unfolded") or "folded" }
	end
	for _, s in ipairs(SCENES) do out[#out + 1] = { id = s.id, side = s.side, title = "(scene) the font arrives after login", views = "folded" } end
	return out, { themes = Wear.themes(c.W), looks = Wear.looks(c.W) }
end
-- the declared screens, in the same form (apart: they are no screens of the Lab's tour, which must know every one of shotList's)
function Run.declaredList()
	local out = {}
	for _, s in ipairs(Declared.shots()) do out[#out + 1] = { id = s.id, side = s.side, title = s.title, views = table.concat(s.views, "+") } end
	return out
end
Run.SCENES = SCENES

return Run
