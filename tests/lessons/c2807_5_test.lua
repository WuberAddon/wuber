-- c2807 #5: the promise "never in chat without your click" must name the auto-reply exception while the auto-reply is on by default.
-- The maintainer approved these words (wording page of 24 Nov, Q1).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local EXC = "except the short auto-reply to riders who ask in public and the Messages lines you switch on (Settings can turn the auto-reply off)"

local function read(rel)
	local f = assert(io.open(T.dir .. "/../" .. rel, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end

test("c2807 #5 the Help footer says that Wuber answers riders by itself", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	-- (3.0.0) said the other way round, in a few words: what Wuber sends by itself
	eq(c.W.UI.HELP_FOOTER, "Wuber answers riders and thanks your driver for you. Settings can turn both off.", "the Help footer")
	T.clean(w)
end)

-- the lines of a source that promise it (comments aside), and those of them without the exception
local function promises(src)
	local n, bad = 0, {}
	for line in src:gmatch("[^\n]+") do
		if line:find("in chat without your click", 1, true) and not line:find("^%s*%-%-") then
			n = n + 1
			if not line:find(EXC, 1, true) then bad[#bad + 1] = line end
		end
	end
	return n, bad
end

test("c2807 #5 the no-click promise exists only with the exception while the auto-reply is on by default", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	eq(c.W.Drive.OPT_DEFAULTS.autoReply, true, "the auto-reply is on by default")
	-- (the cut for 3.0) every file the game loads, not a list of names: the rows of Settings moved to other files and the list
	-- no longer read them
	for _, file in ipairs((T.H.tocFiles("Wuber"))) do
		local _, bad = promises(read("Wuber/" .. file))
		eq(#bad, 0, file .. " promises no chat without a click but omits the exception: " .. tostring(bad[1]))
	end
	local _, bad = promises("\ty = row(sound, y, W.L[\"Driver sounds\"], W.L[\"Wuber never sends anything in chat without your click.\"])\n")
	eq(#bad, 1, "control: the promise without the exception is caught")
	T.clean(w)
end)

-- (3.0.0) The intro page with its points is gone from the Drive tab. What a new driver has to know of it stands over "Start": that Wuber
-- whispers for them. It is shown, whole, above the button, at the smallest and the largest window and scale.
local WHISPERS = "Wuber invites and whispers riders for you."
test("c2807 #5 the driver's first page says over Start that Wuber whispers, whole and above the button, at every window and scale", function()
	local old = T.H.textMetrics
	T.H.textMetrics = dofile("tools/preview/textlayout.lua") -- the shipped fonts' widths: the words wrap as in the game
	for _, cfg in ipairs({ { 1920, 1080, 2 }, { 1920, 1080, 1 }, { 3840, 2160, 2 }, { 3840, 2160, 1 } }) do
		local label = cfg[1] .. "x" .. cfg[2] .. " scale " .. cfg[3]
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA, { spot = "Undercity", screenW = cfg[1], screenH = cfg[2] })
		for _, n in ipairs({ "Mia Mage", "Wim Mage" }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
		w:group({ T.ANITA, "Mia Mage", "Wim Mage" })
		w:advance(15)
		a.W.db.scale = cfg[3]
		a.W.UI.Toggle(true)
		w:advance(1)
		a.W.UI.SelectTab("Drive")
		w:advance(3)
		local fs, go = a:findText(WHISPERS, false, true)[1], a:findText("^Start$")[1]
		ok(fs, label .. ": the line is shown")
		ok(go, label .. ": the button is shown")
		ok(not (fs.IsTruncated and fs:IsTruncated()), label .. ": the line is whole")
		local top = go:GetParent():GetTop()
		ok(fs:GetBottom() > top, label .. ": it ends above the button: " .. tostring(fs:GetBottom()) .. " vs " .. tostring(top))
		T.clean(w)
	end
	T.H.textMetrics = old
end)
