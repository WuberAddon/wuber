-- Bug hunt wave 4 (issue 211): promises for three Wuber screens that had none in the hunt: the driver's row menu
-- (w4menu.*), the end-of-shift card (w4shift.*) and the rider's live portal tracker (w4track.*). PROMISES-W4.md lists
-- them and the judged failures. Loads tests/hunt/lib.lua and adds this folder's promise files to its loadAll, so the
-- shared sweep (tools/hunt/sweep.lua, through run_sweep.lua) runs them too. Not a *_test.lua file.
local SRC = (debug.getinfo(1, "S").source or ""):gsub("^@", ""):gsub("\\", "/")
local HERE = SRC:match("^(.*)/[^/]*$") or "tests/hunt-w4"
local ROOT = HERE:gsub("/?tests/hunt%-w4$", "")
if ROOT == "" or ROOT == HERE then ROOT = "." end
local Hunt = dofile(ROOT .. "/tests/hunt/lib.lua")

-- helpers the three promise files share
local X = {}
Hunt.w4 = X
function X.strip(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
-- the words a control shows: its label, else its own text
function X.words(f)
	if not f then return "" end
	local l = f.label or f.text
	if l and l.GetText then return X.strip(l:GetText()) end
	return f.GetText and X.strip(f:GetText()) or ""
end
function X.tip(f)
	local t = f and f.wuberTip
	if not t then return nil end
	local function v(x) if type(x) == "function" then local ok, s = pcall(x, f) return ok and s or nil end return x end -- (as T.Tip asks: with the frame)
	local s = X.strip((v(t.title) or "") .. " " .. (v(t.text) or ""))
	return s:match("%S") and s or nil
end
function X.has(ctx, words)
	for _, t in ipairs(ctx:texts()) do if X.strip(t):find(words, 1, true) then return true end end
	return false
end
function X.seen(ctx) return "on screen: " .. Hunt.oneLine(X.strip(table.concat(ctx:texts(), " | ")), 600) end
-- a inside b (2 px slack), both shown
function X.inside(a, b)
	local ra, rb = Hunt.H.rect(a), Hunt.H.rect(b)
	if not (ra and rb) then return true end
	return ra.l >= rb.l - 2 and ra.l + ra.w <= rb.l + rb.w + 2 and ra.b >= rb.b - 2 and ra.b + ra.h <= rb.b + rb.h + 2
end

local loadAll = Hunt.loadAll
function Hunt.loadAll()
	loadAll()
	for _, n in ipairs({ "w4_menu", "w4_shift", "w4_track" }) do Hunt.loadFile(Hunt.ROOT .. "/tests/hunt-w4/" .. n .. ".lua") end
end
Hunt.init({})
Hunt.Sit.useCache = false -- (never mixes these promises' pairwise sets into tests/out/hunt/cache)
return Hunt
