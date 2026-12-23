-- Extra tour screens for the layout sweep (tools/layout-check.lua), added to the lab's L.PHOTO_SCREENS at run time so
-- the lab (a separate repo) need not change. This file only finds and runs them: each part of Wuber lists its own shots in
-- tests/v3_<part>/tour.lua, which returns a list of entries:
--   { at = 260, install = function(L, W, X, added) ... end }     shots written in that file: append each to L.PHOTO_SCREENS and
--                                                                its id to `added` (X.mod, X.homeWith, X.shot, X.shotStub help)
--   { at = 1040, file = "weekly_screens.lua" }                   shots in tests/layout/weekly_screens.lua (its install(L, W))
--   only = "WUBER_LAYOUT_TAXI260"                                added only when that is set (as a global or in the environment)
-- They run in the order of `at`, over all parts: a shot finds the game as the shot before it left it, so the order is part
-- of the result. A new shot takes a number no other entry has. Add a shot only when the Wuber module it shows is present.
-- X.install(L, W) adds the screens and returns the ids it added; X.errors names every entry that could not run.
local X = {}

function X.mod(W, name)
	local ok, m = pcall(W.Mod, name)
	if ok and type(m) == "table" then return m end
end

-- the longest text of UI.TipTexts (strings, or tables with a text/body/msg field)
function X.longest(list)
	local best, bestId = "", nil
	for k, v in pairs(type(list) == "table" and list or {}) do
		local s = type(v) == "string" and v or (type(v) == "table" and (v.text or v.body or v.msg or v[1])) or nil
		if type(s) == "string" and #s > #best then best, bestId = s, (type(v) == "table" and v.id) or k end
	end
	return best, bestId
end

function X.homeWith(W)
	W.db.coach = true
	local Coach = X.mod(W, "UI.Coach") -- the first-open marks may be up already; tips start once they are done
	if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
	W.UI.Show("home")
	return true
end

-- realistic, DIFFERENT world sizes for the two continents (the harness gives both the same fake
-- 10000-yard square, so a scale rule could never fail). u runs along -y and v along -x, as the game's maps:
-- Kalimdor from the author's saved calibration (u = 0.4507 - 4.1085e-5 wy, v = 0.5123 - 4.1085e-5 wx); the Eastern
-- Kingdoms taller than wide (33333 yards along y, 21739 along x).
X.CAL = {
	[1414] = { cont = 1, u0 = 0.4507, du = 4.1085e-5, v0 = 0.5123, dv = 4.1085e-5 },
	[1415] = { cont = 0, u0 = 0.55, du = 3.0e-5, v0 = 0.5, dv = 4.6e-5 },
}
function X.stubWorld(c)
	local CM = c.env and c.env.C_Map
	if not (CM and CM.GetWorldPosFromMapPos) then return false end
	local orig = CM.GetWorldPosFromMapPos
	CM.GetWorldPosFromMapPos = function(id, pos)
		local k = X.CAL[id]
		if k and type(pos) == "table" and type(pos.x) == "number" then
			local cont, p = orig(id, pos)
			if not p then return nil end
			local wy, wx = (k.u0 - pos.x) / k.du, (k.v0 - pos.y) / k.dv
			local vec = type(p.GetXY) == "function" and p or nil
			if vec and p.SetXY then p:SetXY(wx, wy) return k.cont, p end
			p.x, p.y = wx, wy
			return k.cont, p
		end
		return orig(id, pos)
	end
	local okm, WM = pcall(c.W.Mod, "UI.Rider.WorldMap")
	if okm and type(WM) == "table" and type(WM.Reset) == "function" then WM.Reset() end
	return true
end

-- (round 37, REV-r37-2) what the booking card's map strip draws for the route, in the strip's own units (x right, y down
-- from its top): the sheet's top (s.cardTop), the route header's box, the destination pin's, the you dot's, the driver
-- pins' and the route's two ends (ends: { from = {x, y}, to = {x, y} } as fractions, from W.Map.RouteOnPanel's calls)
local function shown(f) return f and f.IsVisible and f:IsVisible() end
function X.stripBox(m, f)
	if not (shown(m) and shown(f)) then return nil end
	local me, fe = m:GetEffectiveScale(), f:GetEffectiveScale()
	local ml, mt, fl, ft = m:GetLeft(), m:GetTop(), f:GetLeft(), f:GetTop()
	if not (ml and mt and fl and ft) then return nil end
	local l, t = (fl * fe - ml * me) / me, (mt * me - ft * fe) / me
	local w, h = f:GetWidth() * fe / me, f:GetHeight() * fe / me
	return { l = l, r = l + w, t = t, b = t + h }
end
function X.stripBoxes(s, ends)
	local m = s.map
	local out = { cardTop = s.cardTop, header = X.stripBox(m, s.route), pin = X.stripBox(m, m.destPin), you = X.stripBox(m, m.me), drivers = {} }
	for _, p in ipairs(m.pins or {}) do local b = X.stripBox(m, p) if b then out.drivers[#out.drivers + 1] = b end end
	if ends and ends.from and ends.to then
		local w, h = m.mapW or m:GetWidth(), m.mapH or m:GetHeight()
		out.from = { x = ends.from[1] * w, y = ends.from[2] * h }
		out.to = { x = ends.to[1] * w, y = ends.to[2] * h }
	end
	return out
end
local function fmtBox(b) return b and string.format("x %d..%d y %d..%d", math.floor(b.l + 0.5), math.floor(b.r + 0.5), math.floor(b.t + 0.5), math.floor(b.b + 0.5)) or "none" end
function X.stripText(o)
	local t = { "sheet top " .. tostring(o.cardTop), "header " .. fmtBox(o.header), "pin " .. fmtBox(o.pin), "you " .. fmtBox(o.you) }
	for i, d in ipairs(o.drivers) do t[#t + 1] = "driver pin " .. i .. " " .. fmtBox(d) end
	if o.from then t[#t + 1] = string.format("route (%d,%d) to (%d,%d)", math.floor(o.from.x + 0.5), math.floor(o.from.y + 0.5), math.floor(o.to.x + 0.5), math.floor(o.to.y + 0.5)) end
	return table.concat(t, "; ")
end
-- the problems: anything of the route under the sheet (y below its top) or in the header's box (1 px of rounding)
function X.stripProblems(o)
	local bad, top, hd = {}, o.cardTop or 168, o.header
	local function inHeader(b) return hd and b.l < hd.r - 1 and b.r > hd.l + 1 and b.t < hd.b - 1 and b.b > hd.t + 1 end
	local function point(name, p)
		if not p then return end
		if p.y > top + 1 then bad[#bad + 1] = name .. " at y " .. math.floor(p.y + 0.5) .. " is under the sheet (top " .. top .. ")" end
		if hd and p.x > hd.l + 1 and p.x < hd.r - 1 and p.y > hd.t + 1 and p.y < hd.b - 1 then bad[#bad + 1] = name .. " is in the route header" end
	end
	local function box(name, b)
		if not b then return end
		if b.b > top + 1 then bad[#bad + 1] = name .. " (" .. fmtBox(b) .. ") goes under the sheet (top " .. top .. ")" end
		if inHeader(b) then bad[#bad + 1] = name .. " (" .. fmtBox(b) .. ") is in the route header (" .. fmtBox(hd) .. ")" end
	end
	box("the destination pin", o.pin)
	box("the you dot", o.you)
	for i, d in ipairs(o.drivers) do if inHeader(d) then bad[#bad + 1] = "driver pin " .. i .. " is in the route header" end end
	point("the route's start", o.from)
	point("the route's end", o.to)
	return bad
end

-- the strip drawn again with the route's ends recorded (W.Map.RouteOnPanel is put back at once): true, or the problems.
-- Folded only: unfolded the map is docked beside the sheet (nothing covers it)
function X.stripCheck(w, s, what)
	if not (s and s.map) then return what .. ": no booking card" end
	if s.wide then return true end
	local Map, ends = w.Map, nil
	local route = type(Map) == "table" and Map.RouteOnPanel
	if type(route) == "function" and s.map:IsVisible() then
		local HM = X.mod(w, "UI.Rider.HomeMap")
		Map.RouteOnPanel = function(m, a, b, o) if m == s.map and a then ends = { from = a, to = b } end return route(m, a, b, o) end
		local ok = HM and pcall(HM.updateMap, s.map, w.UI.Drivers())
		Map.RouteOnPanel = route
		if not ok then return what .. ": the map strip could not be drawn" end
	end
	local o = X.stripBoxes(s, ends)
	if os and os.getenv and os.getenv("WUBER_STRIP_PROBE") then print("STRIP " .. what .. ": " .. X.stripText(o)) end
	local bad = X.stripProblems(o)
	if #bad > 0 then return what .. ": " .. table.concat(bad, "; ") .. " [" .. X.stripText(o) .. "]" end
	return true
end

-- the tour's own shot with this id (the last one, as a later file may replace it)
function X.shot(L, id)
	local found
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then found = s end end
	return found
end

-- a stub for one shot only, as the tour's own shotStub: L.PhotoReset puts it back before the next screen
function X.shotStub(L)
	local K = L.PhotoKit
	return function(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
end

-- Ride home for a shot that is judged alone: the big button and the small console of the driver shots before it step aside
-- (the button's own saved choice, for this shot only). A tip or a map beside the window has no room next to them.
function X.homeAlone(L, W)
	local Cast, DR, D = X.mod(W, "Drive.Cast"), W.Drive, W.Driver
	local kept = Cast and type(Cast.btnDB) == "function" and Cast.btnDB()
	if type(kept) == "table" then X.shotStub(L)(kept, "shown", false) end
	local ok = X.homeWith(W) -- (first: in the Drive tab's own place the button always shows)
	if type(DR) == "table" and type(DR.Button) == "table" and type(DR.Button.Refresh) == "function" then DR.Button.Refresh() end
	if type(D) == "table" and type(D.SyncMini) == "function" then D.SyncMini() end
	return ok
end

local HERE = (debug.getinfo(1, "S").source:match("^@(.*)[/\\]") or "tests/layout"):gsub("\\", "/")

-- the names of the folders tests/v3_*, sorted
local function partFolders()
	local dir = HERE .. "/.."
	local windows = package.config:sub(1, 1) == "\\"
	local p = io.popen(windows and ('dir /b /ad "' .. dir:gsub("/", "\\") .. '" 2>nul') or ('ls -1 "' .. dir .. '" 2>/dev/null'))
	local out = {}
	if not p then return out end
	for name in p:read("*a"):gmatch("[^\r\n]+") do if name:match("^v3_%w+$") then out[#out + 1] = name end end
	p:close()
	table.sort(out)
	return out
end

-- every part's entries, in the order of the tour: { at, part, install | file, only }
function X.entries()
	if X.found then return X.found end
	local out = {}
	X.errors = {}
	for _, folder in ipairs(partFolders()) do
		local path = HERE .. "/../" .. folder .. "/tour.lua"
		local f = io.open(path, "r")
		if f then
			f:close()
			local ch, why = loadfile(path)
			local ok, list = pcall(ch or function() error(why, 0) end)
			if ok and type(list) == "table" then
				for _, e in ipairs(list) do e.part = folder:sub(4) out[#out + 1] = e end
			else
				X.errors[#X.errors + 1] = folder .. "/tour.lua: " .. tostring(ok and "it returns no list" or list)
			end
		end
	end
	table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.part < b.part end)
	X.found = out
	return out
end

local function wanted(name)
	return name == nil or rawget(_G, name) or (os and os.getenv and os.getenv(name))
end

function X.install(L, W)
	local added = {}
	local entries = X.entries()
	for _, e in ipairs(entries) do
		if wanted(e.only) then
			if e.install then
				e.install(L, W, X, added)
			else
				-- (a file of shots that cannot run adds nothing, and says so in X.errors)
				local ch, why = loadfile(HERE .. "/" .. tostring(e.file))
				local ok, R = pcall(ch or function() error(why, 0) end)
				local ids = R
				if ok and type(R) == "table" then
					local fn = R.install or R.glowRiderScreens
					if type(fn) == "function" then ok, ids = pcall(fn, L, W) else ok, ids = false, "it has no install" end
				end
				if ok and type(ids) == "table" then
					for _, id in ipairs(ids) do added[#added + 1] = id end
				else
					X.errors[#X.errors + 1] = e.part .. "/tour.lua, " .. tostring(e.file) .. ": " .. tostring(ids)
				end
			end
		end
	end
	return added
end

return X
