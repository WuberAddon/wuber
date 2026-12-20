-- 2.9.1: the whole Closed screen of the Drive tab is compact. The maintainer, testing the 2.9.1 RC: "I thought we were
-- supposed to make this more slimline, the closed button and all that. It's still taking up half the screen."
-- The status card holds the Drive row (drive_status_compact_291_test.lua), and the "Ready to drive?" card under it has one
-- short line per missing item with its button(s) on the same line (Draw.lua drawReady): no row of pills under the words
-- while the words fit two lines beside them.
-- With WUBER_SHOTS_DIR set it also writes the phone in Closed (the maintainer's: crew not in the group; and a new driver's,
-- with the first shift's ticks) / Paused / Open, Small and Large, under two living skins at
-- Glass 20, as scenes for tools/living-shots.py, and the measured heights to heights.txt there.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)
local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8, BLIZZARD = 9 }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

local function shown(obj)
	local okv, v = pcall(obj.IsVisible, obj)
	return okv and v == true
end

local function owner(obj)
	local s = S[obj]
	if s.kind == "frame" then return obj end
	return s.parent
end

-- the maintainer's Closed screen in the 2.9.1 RC: a crew of two saved, nobody in the group yet, the first shift done.
-- Two lines, the second with two buttons (the words Drive/Ready.lua and Drive/Service.lua give them).
local function crewMissing(W)
	local DR = W.Drive
	local function noop() end
	DR.Readiness = function()
		return {
			{ ok = false, text = W.Lf("Crew: %s of %s in your group - invite them.", 0, 2), fix = { W.L["Crew"], noop } },
			{ ok = false, text = W.Plural(2, "%d clicker to go", "%d clickers to go"), fix = { W.L["Invite my crew"], noop },
				fixes = { { W.L["Invite my crew"], noop }, { W.L["Find clickers"], noop } } },
		}
	end
	DR.FirstShiftTicks = function() return nil end
	local St = W.Mod("UI.Driver.State")
	local ch = St and St.Char and St.Char()
	if ch then ch.wizard = true end
end

-- a Warlock driver alone (no crew yet: the Ready card lists what is missing) with the Drive console up; state "crew":
-- closed, as the maintainer's screen was (crewMissing)
local function console(size, state, skin)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W = d.W
	W.db.reduceMotion = true -- (still pictures: the layers keep still, not hidden)
	if size then W.UI.SetSize(size) end
	W.UI.Toggle(true)
	w:advance(2)
	if skin then
		W.Theme.SetTheme(skin)
		if type(W.Theme.SetGlass) == "function" then W.Theme.SetGlass(20) end
		w:advance(0.5)
	end
	pcall(W.UI.SelectTab, "Drive")
	w:advance(2)
	local St = W.Mod("UI.Driver.State")
	local ch = St and St.Char and St.Char()
	if ch then ch.welcomed = true end
	pcall(W.Driver.Refresh)
	w:advance(1)
	if state == "crew" then crewMissing(W) end
	if state == "open" or state == "paused" then pcall(W.Driver.SetOnline, true) w:advance(2) end
	if state == "paused" then pcall(W.Driver.SetPaused, true) w:advance(1) end
	pcall(W.Driver.RefreshNow)
	w:advance(1)
	return w, d, W.Driver.ui and W.Driver.ui.console
end

-- heights in the game's own units (the window's size is a scale over them)
local function measure(v)
	local e = H.effScale(v)
	local top = H.rect(v)
	local m = { top = (top.b + top.h - (H.rect(v.scroll).b + H.rect(v.scroll).h)) / e, hero = v.hero:GetHeight() }
	if v.ready and v.ready:IsShown() then
		local rr = H.rect(v.ready)
		m.ready = v.ready:GetHeight()
		m.readyBottom = (top.b + top.h - rr.b) / e
		m.lines = 0
		for _, l in ipairs(v.ready.lines) do if l:IsShown() then m.lines = m.lines + 1 end end
	end
	m.screen = top.h / e
	return m
end

test("compact Closed screen: each Ready to drive line keeps its button(s) on its own line, and the card is short", function()
	for _, size in ipairs({ "small", "medium", "large" }) do
		local w, d, v = console(size, "crew")
		local how = size .. ": "
		ok(v ~= nil and v.ready ~= nil and v.ready:IsShown(), how .. "the Ready card shows (the crew is not in the group)")
		if v and v.ready and v.ready:IsShown() then
			local shownLines = 0
			for _, l in ipairs(v.ready.lines) do
				if l:IsShown() then
					shownLines = shownLines + 1
					local lr = H.rect(l)
					local tr = H.rect(l.text)
					local pills = { l.fix }
					for _, p in ipairs(l.extraFixes or {}) do pills[#pills + 1] = p end
					for _, p in ipairs(pills) do
						if p:IsShown() then
							local pr = H.rect(p)
							local mid = pr.b + pr.h / 2
							ok(mid >= tr.b - 1 and mid <= tr.b + tr.h + 1, how .. "a fix button is on its line's words' line: " .. tostring(l.text.wuberText))
							ok(pr.l >= tr.l + tr.w - 0.5, how .. "the button is right of the words: " .. tostring(l.text.wuberText))
							ok(pr.l + pr.w <= lr.l + lr.w + 0.5, how .. "the button is inside its line")
						end
					end
					ok(l:GetHeight() <= 40, how .. "a line is at most 40 tall: " .. tostring(l:GetHeight()))
				end
			end
			eq(shownLines, 2, how .. "the two missing items listed")
			local two = v.ready.lines[2]
			ok(two and two.extraFixes[1] and two.extraFixes[1]:IsShown(), how .. "the clickers line shows both its buttons")
			local m = measure(v)
			-- the title (8 + 16 + 4), each line (24 to 40, 2 apart), 6 under
			ok(m.ready <= 8 + 16 + 4 + shownLines * 42 + 6 + 0.5, how .. "the card is no taller than its lines: " .. tostring(m.ready))
			-- the whole Closed screen (status line, card with its row, the Ready card) fits in the top half and a bit
			ok(m.readyBottom <= m.screen * 0.75, ("%sthe Ready card ends at %.0f of %.0f"):format(how, m.readyBottom, m.screen))
		end
		eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
		T.clean(w)
	end
end)

local function enc(v)
	local t = type(v)
	if t == "number" then return ("%.4f"):format(v) end
	if t == "boolean" then return tostring(v) end
	if t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(ch) return ("\\u%04x"):format(ch:byte()) end) .. '"'
	end
	if t == "table" then
		local o = {}
		if #v > 0 or next(v) == nil then
			for i = 1, #v do o[i] = enc(v[i]) end
			return "[" .. table.concat(o, ",") .. "]"
		end
		for k, x in pairs(v) do o[#o + 1] = enc(tostring(k)) .. ":" .. enc(x) end
		return "{" .. table.concat(o, ",") .. "}"
	end
	return "null"
end

-- one picture of the whole phone as it is drawn now (a scene for tools/living-shots.py)
local function phoneScene(W, client, ph, pr, id)
	local order = {}
	for i, o in ipairs(client.widgets) do order[o] = i end
	local items = {}
	local crop = { pr.l - 30, pr.b - 30, pr.l + pr.w + 30, pr.b + pr.h + 30 }
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if shown(obj) and (s.otype == "Texture" or (s.otype == "FontString" and type(s.text) == "string" and s.text ~= "")) then
			local r = H.rect(obj)
			if r and r.w > 0 and r.h > 0 and r.l < crop[3] and r.l + r.w > crop[1] and r.b < crop[4] and r.b + r.h > crop[2] then
				local f = owner(obj)
				local z = { STRATA[f:GetFrameStrata()] or 3, f:GetFrameLevel(), order[f] or 0, LAYER[s.layer or "ARTWORK"] or 3, s.sublevel or 0, order[obj] or 0 }
				local a = E.effAlpha(obj)
				if s.otype == "Texture" then
					if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
					if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
					items[#items + 1] = { k = "tex", z = z, box = { r.l, r.b, r.l + r.w, r.b + r.h }, a = a,
						path = type(s.texture) == "string" and s.texture or "", color = s.color, vertex = s.vertex,
						blend = s.blend, coord = s.texCoord, rot = tonumber(s.rotation) or 0,
						-- (Google's polish) the gradient's direction and its alpha: the living edge's corner caps and the art's fade
						-- scrims are alpha gradients, some of them horizontal
						gradDir = type(s.gradient) == "table" and s.gradient[1] or nil,
						grad = (type(s.gradient) == "table" and (s.gradient[1] == "VERTICAL" or s.gradient[1] == "HORIZONTAL")) and {
							{ s.gradient[2].r, s.gradient[2].g, s.gradient[2].b, s.gradient[2].a or 1 },
							{ s.gradient[3].r, s.gradient[3].g, s.gradient[3].b, s.gradient[3].a or 1 } } or nil }
				else
					local ink = E.inkOf(obj, r) or { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }
					-- rect, justify and wrap too: the fake game's ink is one line (no font metrics here), so the picture tool
					-- wraps the words in the label's own box and places each line by its justify, as the game does
					items[#items + 1] = { k = "text", z = z, box = { ink.l, ink.b, ink.r, ink.t }, a = obj:GetEffectiveAlpha(),
						text = s.text, color = s.textColor, size = s.font and s.font.size, font = s.font and s.font.path,
						rect = { r.l, r.b, r.l + r.w, r.b + r.h }, justify = s.justifyH or "CENTER", justifyV = s.justifyV or "MIDDLE",
						wrap = s.wrap ~= false and (s.w ~= nil or #(s.points or {}) >= 2), scale = H.effScale(obj) }
				end
			end
		end
	end
	local wr = H.rect(W.UI.state.win)
	return { skin = id, crop = crop, items = items, win = wr and { wr.l, wr.b, wr.l + wr.w, wr.b + wr.h } or nil }
end


-- one picture of the whole phone as it is drawn now (a scene for tools/living-shots.py)
local function phoneScene(W, client, ph, pr, id)
	local order = {}
	for i, o in ipairs(client.widgets) do order[o] = i end
	local items = {}
	local crop = { pr.l - 30, pr.b - 30, pr.l + pr.w + 30, pr.b + pr.h + 30 }
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if shown(obj) and (s.otype == "Texture" or (s.otype == "FontString" and type(s.text) == "string" and s.text ~= "")) then
			local r = H.rect(obj)
			if r and r.w > 0 and r.h > 0 and r.l < crop[3] and r.l + r.w > crop[1] and r.b < crop[4] and r.b + r.h > crop[2] then
				local f = owner(obj)
				local z = { STRATA[f:GetFrameStrata()] or 3, f:GetFrameLevel(), order[f] or 0, LAYER[s.layer or "ARTWORK"] or 3, s.sublevel or 0, order[obj] or 0 }
				local a = E.effAlpha(obj)
				if s.otype == "Texture" then
					if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
					if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
					items[#items + 1] = { k = "tex", z = z, box = { r.l, r.b, r.l + r.w, r.b + r.h }, a = a,
						path = type(s.texture) == "string" and s.texture or "", color = s.color, vertex = s.vertex,
						blend = s.blend, coord = s.texCoord, rot = tonumber(s.rotation) or 0,
						gradDir = type(s.gradient) == "table" and s.gradient[1] or nil,
						grad = (type(s.gradient) == "table" and (s.gradient[1] == "VERTICAL" or s.gradient[1] == "HORIZONTAL")) and {
							{ s.gradient[2].r, s.gradient[2].g, s.gradient[2].b, s.gradient[2].a or 1 },
							{ s.gradient[3].r, s.gradient[3].g, s.gradient[3].b, s.gradient[3].a or 1 } } or nil }
				else
					local ink = E.inkOf(obj, r) or { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }
					items[#items + 1] = { k = "text", z = z, box = { ink.l, ink.b, ink.r, ink.t }, a = obj:GetEffectiveAlpha(),
						text = s.text, color = s.textColor, size = s.font and s.font.size, font = s.font and s.font.path,
						rect = { r.l, r.b, r.l + r.w, r.b + r.h }, justify = s.justifyH or "CENTER", justifyV = s.justifyV or "MIDDLE",
						wrap = s.wrap ~= false and (s.w ~= nil or #(s.points or {}) >= 2), scale = H.effScale(obj) }
				end
			end
		end
	end
	local wr = H.rect(W.UI.state.win)
	return { skin = id, crop = crop, items = items, win = wr and { wr.l, wr.b, wr.l + wr.w, wr.b + wr.h } or nil }
end

test("compact Closed screen: Closed, Paused and Open at Small and Large under two living skins at Glass 20 (pictures, heights)", function()
	local dir = os.getenv("WUBER_SHOTS_DIR")
	local out = dir and assert(io.open(dir .. "/heights.txt", "w"))
	local done = 0
	for _, skin in ipairs({ "arcane_plasma", "frost" }) do
		for _, size in ipairs({ "small", "large" }) do
			for _, state in ipairs({ "crew", "closed", "paused", "open" }) do
				local w, d, v = console(size, state, skin)
				local how = skin .. " " .. size .. " " .. state .. ": "
				ok(v ~= nil and v.hero:IsVisible(), how .. "the console is up")
				if v then
					local m = measure(v)
					if out then
						out:write(("%s top=%.0f hero=%.0f ready=%s readyBottom=%s lines=%s screen=%.0f\n"):format(how, m.top, m.hero,
							tostring(m.ready and math.floor(m.ready + 0.5)), tostring(m.readyBottom and math.floor(m.readyBottom + 0.5)), tostring(m.lines), m.screen))
					end
					if dir then
						local client = S[d.env.UIParent].client
						local ph = d.W.Mod("UI.Kit").ui.phone
						local pr = ph and H.rect(ph)
						if pr then
							local fh = assert(io.open(dir .. "/drive_" .. state .. "_" .. size .. "__" .. skin .. ".json", "w"))
							fh:write(enc(phoneScene(d.W, client, ph, pr, skin)))
							fh:close()
						end
					end
					done = done + 1
				end
				eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
				T.clean(w)
			end
		end
	end
	if out then out:close() end
	eq(done, 16, "scenes drawn")
end)
