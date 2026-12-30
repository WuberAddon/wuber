-- The gallery's stage: one declared screen (tests/gallery/declared.lua) in one state and one width, opened in a fake game of its own on
-- made-up data, the way a player opens it, with Wuber alone in it: no Lab, no other player, nothing left over from another screen.
--   local Stage = assert(loadfile("tests/gallery/stage.lua"))(H, E, { newClient, sizes, wear })   (the kit: tests/layout/run.lua's)
--   Stage.run(shot, view, cfg, wears, each) -> w, note
--     wears: the looks and themes to try, { { theme, look }, ... }; each(c, wear, frame, judge) is called for each, the screen settled:
--            it looks at the screen and calls judge(texts), texts = { { text, obj }, ... }: the ones a player can really see (E.check's list,
--            without those cut away or under something) -> problems, the texts that are the words the state must show ({ [obj] = words })
--     problems: kind "parent" (the screen is not where players see it), "missing" (words the state must show are not there) and "reach" (a
--            button no scrolling brings into view; judged in the last look and theme)
--     w is nil when this window has no room for the wide form: no shot, the note says so (as the Lab's tour skips it)
-- A declaration opens and fills its screen; it never makes, moves, shows or hides a frame. A screen put up by hand once passed every
-- check while its button was hidden in the real window. So a frame call from the declaration's file is an error here, at once or later (a
-- timer it set), and the frame it names must be Wuber's own, visible, and inside its real parent.
local H, E, kit = ...
local S = H.state
local Stage = {}
local Words = assert(loadfile(kit.root .. "/tests/gallery/words.lua"))(E)

-- frame calls a declaration may not make itself (the same calls made by Wuber's code while it runs are what a player gets)
local PLACING = { "SetParent", "SetPoint", "SetAllPoints", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "SetAlpha", "Show", "Hide",
	"SetShown", "SetFrameStrata", "SetFrameLevel", "Raise", "Lower", "SetScrollChild" }

local stepping = false -- one of the declaration's own functions is running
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
			if src:find("/gallery/stage%.lua$") then return stepping and lost == 1 end
			if not src:find("/tests/harness%.lua$") then return false end
			if lost > 0 then return false end -- (the lost caller is one the fake game ran: a script or a timer)
		end
	end
	return false
end

-- fn runs with the declaration's hands tied, all that time; everything is put back whatever happens. A call refused inside something that
-- swallows errors (a timer of Wuber's) is still told, after fn.
local function tied(path, fn, ...)
	local undo, refused = {}, nil
	local function refuse(words) refused = refused or words error(words, 0) end
	for _, class in pairs(H.classes) do
		for _, m in ipairs(PLACING) do
			local real = rawget(class, m)
			if real then
				undo[#undo + 1] = function() class[m] = real end
				class[m] = function(self, ...)
					if fromFile(path) then refuse(m .. ": a declaration never places Wuber's frames: open the screen the way a player does") end
					return real(self, ...)
				end
			end
		end
	end
	local maker = H.newWidget
	H.newWidget = function(...)
		if fromFile(path, 1) then refuse("CreateFrame: a declaration never makes a frame: name the one Wuber made") end
		return maker(...)
	end
	local ok, a, b = pcall(fn, ...)
	for _, u in ipairs(undo) do u() end
	H.newWidget = maker
	stepping = false
	if ok and refused then return false, refused end
	return ok, a, b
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
		if frame == win then return "frame(g) returned Wuber's whole window: name the screen's own frame, or nobody knows which screen is up" end
		if not E.isAncestor(win, frame) then return "the screen is not inside Wuber's window" end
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
-- The words a state must show (tests/gallery/words.lua), each a whole text in the screen's own frame
---------------------------------------------------------------------------

-- -> the ones that are not there ({ words, why }), and the texts that are they ({ [obj] = words })
function Stage.words(c, shows, texts, frame)
	local missing, found = {}, {}
	for _, want in ipairs(shows or {}) do
		local words, there, away = Words.say(c.W, want), false, false
		for _, t in ipairs(texts) do
			if Words.is(c.W, want, t.text) then
				if (type(want) == "table" and want.anywhere) or (isFrame(frame) and E.isAncestor(frame, t.obj)) then there, found[t.obj] = true, words
				else away = true end
			end
		end
		if not there then
			missing[#missing + 1] = { words = words, why = away and "they stand only outside the screen's own frame, as a tab's name does"
				or "this state must show these words, a whole text of their own, and does not" }
		end
	end
	return missing, found
end

---------------------------------------------------------------------------
-- Every button can be scrolled to
---------------------------------------------------------------------------

local NOTCHES = 60 -- of the mouse wheel; a page longer than that is told
-- the shown buttons in the screen's frame that no turn of the wheel brings into their view, by their middle
function Stage.unreachable(c, frame)
	local out = {}
	for _, ctl in ipairs(E.scan(c).controls) do
		local f = ctl.frame
		if S[f].otype ~= "EditBox" and f:IsMouseEnabled() and E.isAncestor(frame, f) and H.visible(f) then
			local r, k = H.rect(f), E.clipOf(f)
			local x, y = r.l + r.w / 2, r.b + r.h / 2
			-- (one whose middle is cut off at a side is the "outside" kind's)
			if k and x >= k.l and x <= k.r and (y < k.b or y > k.t) then
				local ok, there = pcall(c.scrollIntoView, c, f, NOTCHES)
				-- (gone while the page scrolled: a list that draws only the rows in view)
				if not (ok and there) and H.visible(f) then
					out[#out + 1] = { kind = "reach", what = E.nameOf(f), key = E.nameOf(f) .. " reach", detail = "the page does not scroll as far as this button: nobody can press it" }
				end
			end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- One shot
---------------------------------------------------------------------------

local function play(shot, view, cfg, wears, each)
	local d, s = shot.decl, shot.state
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
	local g = { W = W, UI = W.UI, w = w, c = c, env = c.env, view = view, state = s.id, data = type(s.data) ~= "function" and s.data or nil }
	local function game(fn, ...) -- (the game runs on inside a declaration's function: what happens then is not the declaration's doing)
		local was = stepping
		stepping = false
		local ok, a = pcall(fn, ...)
		stepping = was
		if not ok then error(a, 0) end
		return a
	end
	function g.wait(secs) game(w.advance, w, secs) end
	function g.click(region, button) return game(c.clickOn, c, region, button) end
	local function step(what, fn, ...)
		if not fn then return nil end
		stepping = true
		local ok, res = pcall(fn, ...)
		stepping = false
		if not ok then error(what .. ": " .. tostring(res), 0) end
		return res
	end
	step("data", d.data, g)
	if type(s.data) == "function" then g.data = step("states." .. s.id .. ".data", s.data, g) end
	-- made-up rides and fares are old ones: what they earn is marked as earned, as at a first login, and no card celebrates it
	if type(W.CheckMilestones) == "function" then W.CheckMilestones(true) end
	if d.parent ~= "screen" then W.UI.Toggle(true) w:advance(2) end
	if cfg.names then cfg.names(W) end -- (tests/v3_names: every other player's name as another realm writes it)
	step("open", d.open, g)
	Stage.settle(w, c)
	local win = ui(c).win
	local function narrow() return d.parent ~= "screen" and win and math.abs(win:GetWidth() - wantWidth(c, view)) > 0.5 end
	local function noRoom()
		-- no room for the wide window here (Wuber's own rule): there is nothing to look at, and nothing wrong with the screen
		if view ~= "unfolded" or not narrow() then return nil end
		local Fold = c.W.UI.Fold
		local fits, why = true, nil
		if type(Fold) == "table" and type(Fold.Fits) == "function" then fits, why = Fold.Fits() end
		return not fits and ("skipped: the window doesn't unfold here (%s)"):format(tostring(why)) or nil
	end
	local skipped = noRoom() -- (before the state's own hand: what it reaches for in the wide window was never made)
	if skipped then return nil, skipped end
	if not s.after then toasts(w, c) end -- (a state with an after sets the moment itself, a toast of its own included)
	if s.after then step("states." .. s.id .. ".after", s.after, g) end
	local calm = Stage.settle(w, c)
	skipped = noRoom()
	if skipped then return nil, skipped end
	for i, wear in ipairs(wears) do
		if kit.wear(c, wear) then calm = Stage.settle(w, c) and calm end
		local frame = step("frame", d.frame, g)
		local parent = type(d.parent) == "function" and step("parent", d.parent, g) or nil
		each(c, wear, frame, function(texts)
			local problems = {}
			local function problem(kind, what, detail) problems[#problems + 1] = { kind = kind, what = what, detail = detail, key = what .. " " .. kind } end
			local wrong = Stage.parentProblem(c, d, frame, parent)
			if wrong then problem("parent", d.id, wrong)
			elseif narrow() then
				problem("parent", d.id, ("the window is %.0f wide, not %.0f, though it has the room: the screen has no %s form (then views = { \"%s\" }), or did not take it"):format(
					win:GetWidth(), wantWidth(c, view), view, view == "unfolded" and "folded" or "unfolded"))
			end
			local missing, found = Stage.words(c, s.shows, texts, frame)
			for _, m in ipairs(missing) do problem("missing", '"' .. m.words .. '"', m.why) end
			if i == #wears and isFrame(frame) then for _, p in ipairs(Stage.unreachable(c, frame)) do problems[#problems + 1] = p end end
			return problems, found
		end)
	end
	return w, not calm and "still moving after " .. MOST .. " s; looked at anyway" or nil
end

function Stage.run(shot, ...)
	local ok, w, note = tied(shot.decl.path, play, shot, ...)
	if not ok then error(w, 0) end
	return w, note
end

return Stage
