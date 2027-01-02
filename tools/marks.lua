-- tools/marks.lua: the three marked parts of a screen file (version 3), checked against what each may do.
--   lua5.1 tools/marks.lua [--missing] [<file>...]     (from the repo root; no file: every .lua under Wuber/UI)
-- A screen file has `-- [data]`, `-- [acts]`, `-- [draw]` in this order, each at most once, and `-- [end]` after the last:
--   [data]  may read the engine and use the word functions; it may not touch a frame, T or FX, write anything or send anything
--   [acts]  may call the engine, write settings and open a screen; it may not touch the screen's frames
--   [draw]  may use T, FX, UI and the data it was given; it may not read or call the engine, nor write saved settings
-- A file without marks is an old one and is not looked at (--missing names them). Exit 0: clean, 1: something is wrong.
-- It reads words, not meaning: a frame behind a plain function, or an engine table that came in as an argument, is not seen.
-- tests/v3_safety/marks_test.lua runs it on every pull request, with a bad and a good example of each rule.
local M = {}

local function set(words) local t = {} for w in words:gmatch("%S+") do t[w] = true end return t end

-- allowed in all three parts: word functions, plumbing, and the cleaners of a value (they look at nothing but the value)
M.ANYWHERE = set("L Lf LC Plural Money ShowName PlaceLabel Mod Module Safe After Num Str Plain Error")
-- allowed in [draw] too: what the game's window is like now, not what the engine knows
M.DRAW = set("InCombat GamepadUI")
-- what stands under W and is no engine
M.HANDLES = { Theme = "theme", FX = "theme", UI = "ui", Driver = "console" }
-- reads that tidy up out-of-date entries by themselves, or whose name only sounds like a change
M.READS = set("OrderPrice Drive.BlockEntry Bounty.Demand BusyZones.Summary DriverList.PlaceSummary Drive.ServeHold Drive.OwesFare "
	.. "Drive.BookShareOn Drive.BookOwn Drive.MailNote Drive.Customers Drive.CustomerFacts Drive.GetAppState Drive.Cut PayOnItsWay "
	.. "DriverList.OpenNow") -- (4.2.1: "open" says what the drivers are: it returns a new list of them and changes nothing in the one it got)
-- the first word of an engine call that changes, sends or opens something
M.VERBS = set("Set Toggle Send Save Post Ask Request Cancel Accept Decline Open Close Start Stop Clear Reset Add Remove Delete Fire Toast "
	.. "Show Hide Pin Unpin Block Unblock Rate Pay Invite Uninvite Whisper Reply Announce Advertise Book Take Refresh Act Select Mark Note "
	.. "Forget Log Play Go Finish Begin End Ping Share Tell Join Leave Kick Summon Cast Buy Order Update Init Record Report Redraw "
	.. "Restore Sync Drop Dismiss Flush Settle Give Pump Skip Apply Retry Refuse Redeem Relay Register Prune Print Import Keep Learn "
	.. "Lock Unlock Merge Thank Tick Claim Award Blacklist Unblacklist Delist Expire Forward Do Run Rebuild Say")
-- the game's own calls that change, send or play something
M.GAME = set("SendChatMessage SendAddonMessage InviteUnit UninviteUnit LeaveParty AcceptGroup DeclineGroup PlaySound PlaySoundFile StopSound "
	.. "StaticPopup_Show StaticPopup_Hide SetRaidTarget CastSpellByName UseItemByName PickupPlayerMoney SetTradeMoney AcceptTrade "
	.. "ChatFrame_OpenChat C_Timer ReloadUI SetCVar JoinChannelByName LeaveChannelByName hooksecurefunc")
M.SAVED = set("WuberDB WuberCharDB")
M.STRINGS = set("format gsub find sub lower upper match gmatch rep byte len reverse")
-- methods of a frame, a text, a picture, an animation, and of the shared parts of version 3
M.FRAME = set("SetText SetFormattedText SetPoint SetAllPoints ClearAllPoints SetSize SetWidth SetHeight SetScale SetAlpha SetShown Show Hide "
	.. "SetTexture SetAtlas SetTexCoord SetColorTexture SetVertexColor SetTextColor SetFont SetFontObject SetJustifyH SetJustifyV SetBackdrop "
	.. "SetBackdropColor SetBackdropBorderColor SetScript HookScript SetParent SetFrameLevel SetFrameStrata SetToplevel EnableMouse "
	.. "EnableMouseWheel SetEnabled Enable Disable SetAttribute SetMinMaxValues SetValue SetChecked SetFocus ClearFocus CreateTexture "
	.. "CreateFontString CreateAnimationGroup CreateMaskTexture RegisterEvent RegisterForClicks RegisterForDrag GetWidth GetHeight GetLeft "
	.. "GetRight GetTop GetBottom GetCenter GetSize GetRect GetText GetStringWidth GetStringHeight GetParent GetChildren GetRegions "
	.. "GetEffectiveScale GetAlpha GetScale GetPoint GetScript IsShown IsVisible IsMouseOver IsEnabled Click Raise Lower Play Stop "
	.. "Offer Layout Paint Fit SetTitle SetPicked SetHeader SetBadgeIcon ScrollTo")
local KEYWORDS = set("and break do else elseif end false for function if in local nil not or repeat return then true until while")

---------------------------------------------------------------------------
-- Words of a source: { t = "name" | "op" | "str" | "num", v =, line = }, and its marks { part, index of the next word, line }
---------------------------------------------------------------------------
function M.words(src)
	local out, marks, i, line, n = {}, {}, 1, 1, #src
	local function long(at) -- the end of [[..]] or [=[..]=] that starts at `at`, or nil
		local eqs = src:match("^%[(=*)%[", at)
		if not eqs then return nil end
		local _, e = src:find("]" .. eqs .. "]", at, true)
		return e or n
	end
	local function newlines(a, b) local _, c = src:sub(a, b):gsub("\n", "") line = line + c end
	while i <= n do
		local ch = src:sub(i, i)
		if ch == "\n" then line, i = line + 1, i + 1
		elseif ch:find("%s") then i = i + 1
		elseif src:find("^%-%-", i) then
			local e = long(i + 2)
			if e then newlines(i, e) i = e + 1
			else
				e = src:find("\n", i, true) or n + 1
				local part = src:sub(i, e - 1):match("^%-%- %[(%l+)%]%s*$")
				if part == "data" or part == "acts" or part == "draw" or part == "end" then marks[#marks + 1] = { part, #out + 1, line } end
				i = e
			end
		elseif ch == '"' or ch == "'" then
			local j = i + 1
			while j <= n and src:sub(j, j) ~= ch do j = j + (src:sub(j, j) == "\\" and 2 or 1) end
			out[#out + 1] = { t = "str", v = src:sub(i + 1, j - 1), line = line }
			newlines(i, j)
			i = j + 1
		elseif ch == "[" and long(i) then
			local e = long(i)
			out[#out + 1] = { t = "str", v = src:sub(i, e), line = line }
			newlines(i, e)
			i = e + 1
		elseif ch:find("[%a_]") then
			local w = src:match("^[%w_]+", i)
			out[#out + 1] = { t = KEYWORDS[w] and "op" or "name", v = w, line = line }
			i = i + #w
		elseif ch:find("%d") then
			local w = src:match("^0[xX]%x+", i) or src:match("^%d*%.?%d*[eE][+-]?%d+", i) or src:match("^%d+%.?%d*", i)
			out[#out + 1] = { t = "num", v = w, line = line }
			i = i + #w
		else
			local w = src:match("^%.%.%.", i) or src:match("^%.%.", i) or src:match("^[=~<>]=", i) or ch
			out[#out + 1] = { t = "op", v = w, line = line }
			i = i + #w
		end
	end
	return out, marks
end

---------------------------------------------------------------------------
-- What a path of names stands for
---------------------------------------------------------------------------

-- the path that starts at word i: its names, and the index after it (an index in brackets ends the names but not the path)
local function path(words, i)
	local names, j, open = { words[i].v }, i + 1, true
	while words[j] do
		local v = words[j].t == "op" and words[j].v
		if v == "." and words[j + 1] and words[j + 1].t == "name" then
			if open then names[#names + 1] = words[j + 1].v end
			j = j + 2
		elseif v == "[" then
			local depth = 0
			repeat
				local x = words[j].t == "op" and words[j].v
				if x == "[" then depth = depth + 1 elseif x == "]" then depth = depth - 1 end
				j = j + 1
			until depth == 0 or not words[j]
			open = false
		else break end
	end
	return names, j
end

-- "Drive.Cast" -> what W.Mod of that name gives
local function moduleKind(name)
	local first = name:match("^%a+")
	if first == "UI" or first == "Theme" or first == "FX" then return first == "UI" and "ui" or "theme" end
	return "engine"
end

-- the kind of a path ("engine", "theme", "ui", "console", "word") and its name under W, by the handles known so far
local function kindOf(names, known)
	local h = known[names[1]]
	if not h then return nil end
	if h.kind ~= "W" then return h.kind, (h.name and h.name .. "." or "") .. table.concat(names, ".", 2) end
	local first = names[2]
	if not first then return "W", "" end
	if M.HANDLES[first] then return M.HANDLES[first], table.concat(names, ".", 3) end
	if M.ANYWHERE[first] then return "word", first end
	return "engine", table.concat(names, ".", 2)
end

---------------------------------------------------------------------------
-- One file
---------------------------------------------------------------------------

-- the things wrong in one source: a list of { line =, part =, what = }; nil when it has no marks
function M.check(src)
	local words, marks = M.words(src)
	if #marks == 0 then return nil end
	local bad = {}
	local said = {}
	local function say(line, part, what)
		local key = line .. "|" .. what
		if not said[key] then said[key] = true bad[#bad + 1] = { line = line, part = part, what = what } end
	end
	-- the marks themselves
	local ORDER, last = { data = 1, acts = 2, draw = 3, ["end"] = 4 }, 0
	for _, m in ipairs(marks) do
		if ORDER[m[1]] <= last then say(m[3], m[1], "the marks stand in the order data, acts, draw, end, each once") end
		last = ORDER[m[1]]
	end
	if marks[#marks][1] ~= "end" then say(marks[#marks][3], marks[#marks][1], "no -- [end] after the last part") end
	local partAt, k = {}, 1
	local now
	for i = 1, #words do
		while marks[k] and marks[k][2] <= i do now = marks[k][1] if now == "end" then now = nil end k = k + 1 end
		partAt[i] = now
	end
	-- names that stand for something, wherever they were made (W itself is always known)
	local known = { W = { kind = "W" } }
	local function isOp(i, v) return words[i] and words[i].t == "op" and words[i].v == v end
	local ENDS = set("local return if for while do end then else elseif until repeat function ;")
	-- `local a, b = W.X, W.Mod("Y")`: what each name stands for
	local outside, inner = {}, {} -- the locals made outside the parts so far; the names made inside this part
	local function readLocal(i)
		local names, j = {}, i + 1
		if isOp(j, "function") then names[1] = words[j + 1].v return names, j end
		while words[j] and words[j].t == "name" do
			names[#names + 1] = words[j].v
			j = j + 1
			if not isOp(j, ",") then break end
			j = j + 1
		end
		if not isOp(j, "=") then return names, j end
		j = j + 1
		for n = 1, #names do
			known[names[n]] = nil
			if words[j] and words[j].t == "name" then
				local p, e = path(words, j)
				local kind, full = kindOf(p, known)
				local stop = words[e]
				if (kind == "word" and p[2] == "Mod") and isOp(e, "(") and words[e + 1] and words[e + 1].t == "str" then
					known[names[n]] = { kind = moduleKind(words[e + 1].v), name = words[e + 1].v }
					e = e + 3
				elseif kind == "W" then known[names[n]] = { kind = "W" }
				elseif kind and kind ~= "word" and not (stop and stop.t ~= "name" and stop.t ~= "num" and (stop.v == "(" or stop.v == ":")) then
					-- (a value of the engine, not the answer of a call: `W.db`, `W.drivers[key]`, `W.Drive`; an `or` after it changes nothing)
					if not (stop and stop.t == "op" and stop.v:find("^[=~<>.+*/%%^-]") ) then
						known[names[n]] = { kind = kind, name = full ~= "" and full or nil, value = p[3] ~= nil or kind == "engine" }
					end
				end
				j = e
			end
			-- on to the next value of the list
			local depth = 0
			while words[j] do
				local v = words[j].t == "op" and words[j].v
				if v == "(" or v == "{" or v == "[" or v == "function" then depth = depth + 1
				elseif v == ")" or v == "}" or v == "]" or (v == "end" and depth > 0) then depth = depth - 1
				elseif depth <= 0 and (v == "," or ENDS[v or ""] or words[j].line > words[j - 1].line and not isOp(j, "and") and not isOp(j, "or") and not isOp(j, "..")) then break end
				if depth < 0 then break end
				j = j + 1
			end
			if not isOp(j, ",") then break end
			j = j + 1
		end
		return names
	end
	local prev
	for i = 1, #words do
		local w, part = words[i], partAt[i]
		if part ~= prev then inner = {} end
		prev = part
		if isOp(i, "local") then
			for _, name in ipairs(readLocal(i)) do
				if part then inner[name] = true else outside[name] = true end
			end
		elseif part and isOp(i, "function") then -- its parameters are names of this part, whatever they were before
			local j = i + 1
			while words[j] and not isOp(j, "(") do j = j + 1 end
			while words[j] and not isOp(j, ")") do if words[j].t == "name" then inner[words[j].v] = true known[words[j].v] = nil end j = j + 1 end
		elseif part and isOp(i, "for") then
			local j = i + 1
			while words[j] and not isOp(j, "=") and not isOp(j, "in") do if words[j].t == "name" then inner[words[j].v] = true known[words[j].v] = nil end j = j + 1 end
		end
		-- a path starts here (not a field, not a method, not the key of a table being written out)
		if part and w.t == "name" and not isOp(i - 1, ".") and not isOp(i - 1, ":") and not isOp(i - 1, "local") then
			local names, e = path(words, i)
			local kind, full = kindOf(names, known)
			local call = isOp(e, "(") or (words[e] and words[e].t == "str") or isOp(e, "{")
			local shown = table.concat(names, ".")
			local depthKey = isOp(e, "=") and (isOp(i - 1, "{") or isOp(i - 1, ","))
			local target = isOp(e, "=") and not depthKey and not isOp(i - 1, "for")
			local define = isOp(i - 1, "function") or (target and isOp(e + 1, "function"))
			local own = names[#names]
			local verb = M.VERBS[own:match("^%u%l*") or ""]
			if names[1] == "CreateFrame" and part ~= "draw" then say(w.line, part, "makes a frame") end
			if part == "data" then
				if kind == "theme" and not define then say(w.line, part, "uses " .. shown) end
				if M.GAME[names[1]] and (call or #names > 1) then say(w.line, part, "calls " .. shown) end
				if M.SAVED[names[1]] and target then say(w.line, part, "writes " .. shown) end
				if call and kind and kind ~= "theme" and kind ~= "word" and verb and not M.READS[full] then
					say(w.line, part, "calls " .. shown .. ", which changes, sends or opens something")
				end
				if target and not define then
					if kind and #names > 1 then say(w.line, part, "writes " .. shown)
					elseif outside[names[1]] and not inner[names[1]] then say(w.line, part, "writes " .. shown .. ", which was made outside this part") end
				end
				if names[1] == "table" and (own == "insert" or own == "sort" or own == "remove") or names[1] == "wipe" then
					local a = words[e + 1]
					if call and a and a.t == "name" then
						local p2 = path(words, e + 1)
						local k2 = kindOf(p2, known)
						if k2 and k2 ~= "word" then say(w.line, part, "changes " .. table.concat(p2, ".") .. " with " .. shown) end
					end
				end
			elseif part == "draw" then
				if kind == "engine" and not define and not (M.DRAW[full] and call) then say(w.line, part, (target and "writes " or call and "calls " or "reads ") .. shown)
				elseif kind == "console" and full ~= "" and not full:find("^ui%f[^%w]") then -- (W.Driver.ui: the console's own widgets)
					say(w.line, part, (target and "writes " or call and "calls " or "reads ") .. shown)
				elseif M.SAVED[names[1]] then say(w.line, part, "uses " .. shown)
				elseif M.GAME[names[1]] and names[1] ~= "C_Timer" and names[1] ~= "hooksecurefunc" and call then say(w.line, part, "calls " .. shown) end
				if names[1] == "W" and names[2] == "Mod" and isOp(e, "(") and words[e + 1] and words[e + 1].t == "str" and moduleKind(words[e + 1].v) == "engine" then
					say(w.line, part, "asks for the engine's " .. words[e + 1].v)
				end
			end
		end
		-- a method: thing:Name(
		if part and part ~= "draw" and isOp(i, ":") and words[i + 1] and words[i + 1].t == "name"
			and (isOp(i + 2, "(") or isOp(i + 2, "{") or (words[i + 2] and words[i + 2].t == "str")) then
			local name = words[i + 1].v
			if M.FRAME[name] then say(w.line, part, "touches a frame: " .. name)
			elseif part == "data" and not M.STRINGS[name] then say(w.line, part, "calls the method " .. name) end
		end
	end
	return bad
end

---------------------------------------------------------------------------
-- The files
---------------------------------------------------------------------------
local function read(p) local f = io.open(p, "rb") local s = f and f:read("*a") if f then f:close() end return s end

function M.files(root)
	local windows = package.config:sub(1, 1) == "\\"
	local dir = root .. "/Wuber/UI"
	local p = io.popen(windows and ('dir /s /b /a-d "' .. dir:gsub("/", "\\") .. '" 2>nul') or ('find "' .. dir .. '" -type f 2>/dev/null'))
	local out = {}
	for line in (p and p:read("*a") or ""):gmatch("[^\r\n]+") do
		local rel = line:gsub("\\", "/"):match("(Wuber/UI/.*%.lua)$")
		if rel then out[#out + 1] = rel end
	end
	if p then p:close() end
	table.sort(out)
	return out
end

-- every marked file under root (or the files named): lines "<file>:<line> [part] what", the number of marked files, the unmarked
function M.run(root, files)
	local lines, marked, missing = {}, 0, {}
	for _, f in ipairs(files or M.files(root)) do
		local src = read(root .. "/" .. f) or read(f)
		if not src then lines[#lines + 1] = f .. ": no such file"
		else
			local bad = M.check(src:gsub("\r\n", "\n"))
			if bad then
				marked = marked + 1
				for _, b in ipairs(bad) do lines[#lines + 1] = ("%s:%d [%s] %s"):format(f, b.line, b.part, b.what) end
			else missing[#missing + 1] = f end
		end
	end
	return lines, marked, missing
end

if arg and arg[0] and arg[0]:gsub("\\", "/"):find("tools/marks%.lua$") then
	local root = arg[0]:gsub("\\", "/"):match("^(.*)/tools/marks%.lua$") or "."
	local files, showMissing = nil, false
	for _, a in ipairs(arg) do
		if a == "--missing" then showMissing = true else files = files or {} files[#files + 1] = (a:gsub("\\", "/")) end
	end
	local lines, marked, missing = M.run(root, files)
	for _, l in ipairs(lines) do print(l) end
	if showMissing then for _, f in ipairs(missing) do print("no marks: " .. f) end end
	print(("marks: %d marked files, %d without marks, %d wrong"):format(marked, #missing, #lines))
	os.exit(#lines == 0 and 0 or 1)
end
return M
