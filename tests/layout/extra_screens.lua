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
	for name in p:read("*a"):gmatch("[^\r\n]+") do if name:match("^v3_[%w_]+$") then out[#out + 1] = name end end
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
