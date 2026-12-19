-- 2.9.0: the Wuber Helper's Data.lua is there and well-formed, but holds no list (the Helper runs with no character
-- ticked, or has not fetched a list yet). Wuber 2.8.2 said "not installed" then; now the signal bars say the truth:
-- installed, no driver list for this character yet, and what to do. Staleness does not apply: a Helper with nothing
-- ticked rewrites the file only now and then.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local PVP = "CAMWOW EU5 Realm 5 PvP"

-- Shaped as the Helper 1.1.4 writes it when it holds no list.
local function emptyFile(now, age, extra)
	local d = { v = 1, made = 0, checked = now - (age or 60), helper = "1.1.4" }
	for k, v in pairs(extra or {}) do d[k] = v end
	return d
end

local function client(w, data)
	local c = w:addClient("Rider Nolist", { spot = "Orgrimmar", class = "MAGE", faction = "Horde", realm = PVP, allowMissing = true })
	c.env.WuberHelperData = type(data) == "function" and data(c.env.time()) or data
	c.W.Mod("Net.Discovery").loadHelperList()
	return c
end

local function tipOf(c)
	c.W.UI.Toggle(true)
	c.W.UI.UpdateStatusBar()
	local sig = c.W.UI.state.phone.signal
	local body = sig.wuberTip and sig.wuberTip.text
	if type(body) == "function" then return body(sig) end
	return body or ""
end

local function near(a, b) return math.abs((a or 0) - (b or 0)) < 0.02 end

test("helper nolist 290: a file with no list -> 'nolist', the tip says installed and what to do", function()
	local w = T.newWorld({ realm = PVP })
	local c = client(w, function(now) return emptyFile(now) end)
	eq(c.W.HelperStatus(), "nolist", "the file is there, it just holds no list")
	eq(c.W.HelperListInfo(), nil, "no list in use")
	eq(c.W.HelperElsewhere(), nil, "not a list for another realm type or side")
	local tip = tipOf(c)
	ok(not tip:find("not installed", 1, true), "never says not installed: " .. tip)
	ok(tip:find("Wuber Helper is installed, but has no driver list for this character yet.", 1, true), "says what is true: " .. tip)
	ok(tip:find("Open it from its icon by your clock, tick this character, then type /reload.", 1, true), "says what to do: " .. tip)
	local r, g, b = c.W.UI.state.phone.signal.lit:GetVertexColor()
	local er, eg, eb = c.W.Theme.RGB("helperAmber")
	ok(near(r, er) and near(g, eg) and near(b, eb), "amber bars, not red")
	T.clean(w)
end)

test("helper nolist 290: an old file with no list is still 'nolist', not 'stale'", function()
	local w = T.newWorld({ realm = PVP })
	local c = client(w, function(now) return emptyFile(now, 26 * 3600) end)
	eq(c.W.HelperStatus(), "nolist", "a Helper with nothing ticked writes only now and then")
	local tip = tipOf(c)
	ok(not tip:find("not updating", 1, true), "not the stale words: " .. tip)
	T.clean(w)
end)

test("helper nolist 290: a file with only the feedbackSent line is 'nolist'", function()
	local w = T.newWorld({ realm = PVP })
	local c = client(w, function(now) return emptyFile(now, 60, { feedbackSent = "123-456" }) end)
	eq(c.W.HelperStatus(), "nolist")
	T.clean(w)
end)

test("helper nolist 290: no file, or a file Wuber cannot read, is still 'none'", function()
	local w = T.newWorld({ realm = PVP })
	local c = client(w, nil)
	eq(c.W.HelperStatus(), "none", "no WuberHelperData at all")
	c.env.WuberHelperData = { v = 2, made = 0 }
	c.W.Mod("Net.Discovery").loadHelperList()
	eq(c.W.HelperStatus(), "none", "an unknown file version")
	c.env.WuberHelperData = { v = 1, made = "x" }
	c.W.Mod("Net.Discovery").loadHelperList()
	eq(c.W.HelperStatus(), "none", "a broken file")
	T.clean(w)
end)

test("helper nolist 290: a list arriving later turns 'nolist' into 'ok'", function()
	local w = T.newWorld({ realm = PVP })
	local c = client(w, function(now) return emptyFile(now) end)
	eq(c.W.HelperStatus(), "nolist")
	local now = c.env.time()
	c.env.WuberHelperData = { v = 1, made = now - 60, checked = now - 60, helper = "1.1.4", ["EU-PvP"] = { H = { "Moxie Gearspark|d|0|0" } } }
	c.W.Mod("Net.Discovery").loadHelperList()
	eq(c.W.HelperStatus(), "ok", "the ticked character's list is used")
	T.clean(w)
end)
