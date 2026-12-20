-- A player in a battleground (Discord #help, 20 Dec 2026: "Still no Allerts inside BG") saw "Interface action failed
-- because of an AddOn" and "Wuber: the game blocked one of Wuber's actions." right after joining the battleground's
-- group. Inside a battleground or arena match the game keeps an addon restriction active (PvPMatch,
-- Blizzard_APIDocumentationGenerated/RestrictedActionsConstantsDocumentation.lua) out of combat too, and refuses every
-- call marked HasRestrictions: SetPropagateMouseClicks (SimpleScriptRegionAPIDocumentation.lua) and
-- SetPropagateKeyboardInput (SimpleFrameAPIDocumentation.lua). Wuber met a cut label on the redraw the new raid roster
-- starts, and its whole-text hover (Theme.Forms) called SetPropagateMouseClicks, guarded for a fight only.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local LONG = "Aaaaaaaaaaaaaaa-Bbbbbbbbbbbbbbbbbbb of the Very Long Realm Name"

local function setup(bg)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	d.W.db.bgAlerts = bg or nil
	return w, d, d.W
end

-- into an instance of this kind ("pvp", "arena", "party"), past the loading screen's wait
local function enter(w, c, kind)
	c.player.instance = kind
	c:fire("PLAYER_LEAVING_WORLD")
	c:fire("PLAYER_ENTERING_WORLD", false, false)
	w:advance(6)
end

local function cutLabel(w, d, W)
	local env = d.env
	local row = env.CreateFrame("Frame", nil, env.UIParent)
	row:SetSize(120, 30)
	row:SetPoint("CENTER")
	row:Show()
	local fs = W.Theme.Text(row, "body", "white", "LEFT", "bold")
	fs:SetPoint("LEFT", row, "LEFT", 4, 0)
	fs:SetWidth(100)
	fs:SetText(LONG)
	w:advance(1) -- the hover is set a moment after the label is laid out
	return fs
end

for _, kind in ipairs({ { "pvp", "a battleground" }, { "arena", "an arena" } }) do
	test("bg blocked: a cut label drawn in " .. kind[2] .. " calls nothing the game restricts there", function()
		local w, d, W = setup(true)
		enter(w, d, kind[1])
		local before, blocked = #w.violations, #W.blockedAt
		local fs = cutLabel(w, d, W)
		ok(fs:IsTruncated(), "setup: the label is cut")
		eq(#w.violations, before, "nothing restricted was called: " .. tostring(w.violations[before + 1]))
		eq(#W.blockedAt, blocked, "the game blocked nothing")
		ok(fs.wuberWhole ~= nil, "the whole text can still be hovered")
		T.clean(w)
	end)
end

test("bg blocked: the battleground's raid roster redraws the open window without a blocked action", function()
	local w, d, W = setup(true)
	W.UI.Show()
	w:advance(2)
	enter(w, d, "pvp")
	local before, blocked = #w.violations, #W.blockedAt
	for _ = 1, 3 do
		d:fire("GROUP_ROSTER_UPDATE")
		w:advance(1)
	end
	eq(#w.violations, before, "nothing restricted was called: " .. tostring(w.violations[before + 1]))
	eq(#W.blockedAt, blocked, "the game blocked nothing")
	T.clean(w)
end)

test("bg blocked: W.Restricted says when the game restricts addons", function()
	local w, d, W = setup()
	eq(W.Restricted(), false, "the open world: no restriction")
	enter(w, d, "pvp")
	eq(W.Restricted(), true, "a battleground match")
	enter(w, d, "party")
	eq(W.Restricted(), false, "a dungeon with no boss fight: the game says none")
	d.player.restrictions = { [1] = true }
	eq(W.Restricted(), true, "a boss fight (Encounter)")
	d.player.restrictions = nil
	d.env.C_RestrictedActions = {} -- (an older client: no IsAddOnRestrictionActive)
	eq(W.Restricted(), true, "a client that cannot say: any instance counts")
	enter(w, d, nil)
	eq(W.Restricted(), false, "and the open world does not")
	T.clean(w)
end)

test("bg blocked: the setting's words promise only what can reach a battleground", function()
	local f = assert(io.open(T.dir .. "/../Wuber/UI/Settings/Rows.lua", "rb"))
	local src = f:read("*a")
	f:close()
	local s = src:find("local function bgAlertsRow", 1, true)
	ok(s ~= nil, "setup: the row is found")
	local body = src:sub(s, (src:find("\nend\n", s, true) or #src))
	ok(not body:find("riders and possible buyers, just as in the open world", 1, true), "no promise of riders and buyers")
	ok(body:find("Trade chat", 1, true) ~= nil, "says Trade chat is not there")
end)
