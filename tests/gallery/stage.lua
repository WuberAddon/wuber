-- The gallery's stage: one declared screen (tests/gallery/declared.lua) in one state and one width, opened in a fake game of its own on
-- made-up data, the way a player opens it, with Wuber alone in it: no Lab, no other player, nothing left over from another screen.
--   local Stage = assert(loadfile("tests/gallery/stage.lua"))(H, E, { newClient, sizes, wear })   (the kit: tests/layout/run.lua's)
--   Stage.run(shot, view, cfg, wears, each) -> w, problems, note
--     wears: the looks and themes to try, { { theme, look }, ... }; each(c, wear, i, frame) is called for each, the screen settled;
--            it returns the words a player can see
--     problems: kind "parent" (the screen is not where players see it) and "missing" (words the state must show are not there)
-- A declaration opens and fills its screen; it never makes, moves, shows or hides a frame. A screen put up by hand once passed every
-- check while its button was hidden in the real window. So a frame call straight from the declaration's file is an error here, and the
-- frame it names must be Wuber's own, visible, and inside its real parent.
local H, E, kit = ...
local S = H.state
local Stage = {}

-- frame calls a declaration may not make itself (the same calls made by Wuber's code while it runs are what a player gets)
local PLACING = { "SetParent", "SetPoint", "SetAllPoints", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "SetAlpha", "Show", "Hide",
	"SetShown", "SetFrameStrata", "SetFrameLevel", "Raise", "Lower", "SetScrollChild" }

-- is the code that called this method the declaration's own? (the first Lua code on the stack that is not the fake game's)
-- "return f:Show()" is a tail call: its caller is gone from the stack and one "tail" level stands for it. So one lost caller right
-- above this file is the declaration itself; a lost caller above the declaration was a function of Wuber's that it called.
-- own: the tail calls the fake game itself makes on the way here (its CreateFrame hands over to newWidget with one).
local function fromFile(path, own)
	local lost = -(own or 0)
	for level = 3, 30 do
		local info = debug.getinfo(level, "S")
		if not info then return false end
		if info.what == "tail" then lost = lost + 1
		elseif info.what ~= "C" then
			local src = info.source:gsub("\\", "/")
			if src:find(path, 1, true) then return lost == 0 end
			if src:find("/gallery/stage%.lua$") then return lost == 1 end
			if not src:find("/tests/harness%.lua$") then return false end
		end
	end
	return false
end

-- fn runs with the declaration's hands tied; everything is put back whatever happens
local function tied(path, fn, ...)
	local undo = {}
	for _, class in pairs(H.classes) do
		for _, m in ipairs(PLACING) do
			local real = rawget(class, m)
			if real then
				undo[#undo + 1] = function() class[m] = real end
				class[m] = function(self, ...)
					if fromFile(path) then error(m .. ": a declaration never places Wuber's frames: open the screen the way a player does", 0) end
					return real(self, ...)
				end
			end
		end
	end
	local maker = H.newWidget
	H.newWidget = function(...)
		if fromFile(path, 1) then error("CreateFrame: a declaration never makes a frame: name the one Wuber made", 0) end
		return maker(...)
	end
	local ok, a = pcall(fn, ...)
	for _, u in ipairs(undo) do u() end
	H.newWidget = maker
	return ok, a
end

local function ui(c) return type(c.W.UI) == "table" and type(c.W.UI.state) == "table" and c.W.UI.state or {} end

---------------------------------------------------------------------------
-- The window's width
---------------------------------------------------------------------------

local function wantWidth(c, view)
	local Kit = c.W.Mod("UI.Kit")
	return view == "unfolded" and Kit.WIDE_W or Kit.WIN_W
end
-- as the player's own choice for every page, made before the window opens
local function chooseWidth(c, view)
	local Fold, pages = c.W.Mod("UI.Fold"), {}
	if view == "folded" then for p in pairs(type(Fold) == "table" and Fold.PAGES or {}) do pages[p] = "closed" end end
	c.W.db.fold = { v = 1, pages = pages, narrow = false }
end

---------------------------------------------------------------------------
-- Settled: no splash, no fold on its way, and the same words in the same places twice in a row
---------------------------------------------------------------------------

local STEP, LEAST, MOST = 0.25, 1, 6
local TOASTS = 30 -- a message that made-up data set off (a milestone) is waited out, at most this long
local function signature(c)
	local out = {}
	for _, t in ipairs(E.scan(c).texts) do out[#out + 1] = ("%s@%.0f,%.0f"):format(t.text, t.rect.l, t.rect.b) end
	return table.concat(out, "\n")
end
local function moving(c)
	local st, Fold = ui(c), c.W.Mod("UI.Fold")
	if st.splashing then return true end
	if type(Fold) == "table" and type(Fold.state) == "table" and Fold.state.tween then return true end
	if tonumber(st.animUntil) and c.W.Now and st.animUntil > c.W.Now() then return true end
	return st.win ~= nil and H.visible(st.win) and (st.win:GetAlpha() or 1) < 0.99
end
local function toasts(w, c)
	local up = c.W.UI and c.W.UI.ToastShowing
	for _ = 1, TOASTS do
		if type(up) ~= "function" or not up() then return end
		w:advance(1)
	end
end
function Stage.settle(w, c)
	w:advance(LEAST)
	local last, waited = signature(c), LEAST
	while waited < MOST do
		w:advance(STEP)
		waited = waited + STEP
		local now = signature(c)
		if now == last and not moving(c) then return true end
		last = now
	end
	return false
end

---------------------------------------------------------------------------
-- The real parent
---------------------------------------------------------------------------

local function isFrame(f) return type(f) == "table" and S[f] ~= nil and S[f].kind == "frame" end

-- nil when the screen stands where players see it, else what is wrong
function Stage.parentProblem(c, d, frame, parent)
	if not isFrame(frame) then return "frame(g) did not return one of Wuber's frames" end
	if S[frame].client ~= c then return "frame(g) returned a frame of another game" end
	if E.tagOf(frame) ~= "Wuber" then return "the frame was not made by Wuber" end
	local win = ui(c).win
	if d.parent == nil or d.parent == "window" then
		if not isFrame(win) then return "Wuber's window was never built" end
		if frame ~= win and not E.isAncestor(win, frame) then return "the screen is not inside Wuber's window" end
	elseif d.parent == "screen" then
		if S[frame].parent ~= c.env.UIParent then return "the frame is not a window of its own (its parent is not the screen)" end
	else
		if not isFrame(parent) then return "parent(g) did not return one of Wuber's frames" end
		if not E.isAncestor(parent, frame) then return "the screen is not inside " .. E.nameOf(parent) end
	end
	-- shown, with every frame it stands in
	local o = frame
	while o and o ~= c.env.UIParent do
		if not S[o].shown then return (o == frame and "the screen itself is hidden" or "hidden: it stands in " .. E.nameOf(o) .. ", which is not shown") end
		o = S[o].parent
	end
	if o ~= c.env.UIParent then return "nothing holds the screen: its parents do not lead to the game's own screen" end
	if E.effAlpha(frame) < E.K.ALPHA then return "the screen is see-through: nobody can see it" end
	local r = H.rect(frame)
	if not r or r.w < 1 or r.h < 1 then return "the screen has no size" end
	return nil
end

---------------------------------------------------------------------------
-- The words a state must show (an English key; the client's own language is looked for)
---------------------------------------------------------------------------

-- texts: the words a player can really see (what each() returns: E.check's list, without those cut away or under something)
function Stage.missing(c, shows, texts)
	local all, out = "\n" .. E.plain(table.concat(texts, "\n")) .. "\n", {}
	for _, key in ipairs(shows or {}) do
		local words = E.plain(c.W.L[key] or key)
		if not all:find(words, 1, true) then out[#out + 1] = words end
	end
	return out
end

---------------------------------------------------------------------------
-- One shot
---------------------------------------------------------------------------

function Stage.run(shot, view, cfg, wears, each)
	local d, s = shot.decl, shot.state
	local path = d.path
	local w, c = kit.newClient(cfg, d.name or "Pip Rider", { alone = true, addons = { "Wuber" }, spot = d.spot or "Orgrimmar",
		class = d.class or ((d.side == "driver") and "WARLOCK" or "MAGE") })
	w:advance(15)
	local W = c.W
	if not d.fresh then -- a player who has been here before: no first-run marks over the screen
		W.db.coach, W.db.sizeAsked = true, true
		if W.Char then W.Char().frontDoor = true W.Char().wizard = true end
	end
	kit.sizes(c, cfg)
	chooseWidth(c, view)
	local problems = {}
	local function problem(kind, what, detail) problems[#problems + 1] = { kind = kind, what = what, detail = detail, key = what .. " " .. kind } end
	local g = { W = W, UI = W.UI, w = w, c = c, env = c.env, view = view, state = s.id, data = type(s.data) ~= "function" and s.data or nil }
	function g.wait(secs) w:advance(secs) end
	function g.click(region, button) return c:clickOn(region, button) end
	local function step(what, fn, ...)
		if not fn then return nil end
		local ok, res = tied(path, fn, ...)
		if not ok then error(shot.id .. ": " .. what .. ": " .. tostring(res), 0) end
		return res
	end
	step("data", d.data, g)
	if type(s.data) == "function" then g.data = step("states." .. s.id .. ".data", s.data, g) end
	-- made-up rides and fares are old ones: what they earn is marked as earned, as at a first login, and no card celebrates it
	if type(W.CheckMilestones) == "function" then W.CheckMilestones(true) end
	if d.parent ~= "screen" then W.UI.Toggle(true) w:advance(2) end
	step("open", d.open, g)
	Stage.settle(w, c)
	if not s.after then toasts(w, c) end -- (a state with an after sets the moment itself, a toast of its own included)
	if s.after then step("states." .. s.id .. ".after", s.after, g) end
	local calm = Stage.settle(w, c)
	local frame = step("frame", d.frame, g)
	local parent = type(d.parent) == "function" and step("parent", d.parent, g) or nil
	local wrong = Stage.parentProblem(c, d, frame, parent)
	if wrong then problem("parent", d.id, wrong) end
	local win = ui(c).win
	if not wrong and d.parent ~= "screen" and win and math.abs(win:GetWidth() - wantWidth(c, view)) > 0.5 then
		problem("parent", d.id, ("the window is %.0f wide, not %.0f: this screen has no %s form (views = { \"%s\" })"):format(win:GetWidth(), wantWidth(c, view), view,
			view == "unfolded" and "folded" or "unfolded"))
	end
	for i, wear in ipairs(wears) do
		if kit.wear(c, wear) then Stage.settle(w, c) end
		local texts = each(c, wear, i, frame)
		if i == 1 then
			for _, words in ipairs(Stage.missing(c, s.shows, texts or {})) do problem("missing", '"' .. words .. '"', "this state must show these words and does not") end
		end
	end
	return w, problems, not calm and "still moving after " .. MOST .. " s; looked at anyway" or nil
end

return Stage
