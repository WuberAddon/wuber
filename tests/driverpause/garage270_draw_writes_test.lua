-- (speed, 2.7.0, from the garage's search) The driver console's controls and big-button card are written only where
-- they differ. Each step here is also drawn a second time with everything painted afresh: both look the same.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SETTERS = { "SetVertexColor", "SetTextColor", "SetText", "Show", "Hide" }

local function parts(slice)
	local keys = {}
	for k in pairs(slice.parts) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = slice.parts[k] end
	return out
end

local function widgets(v)
	local list = { v.slot.title, v.slot.sub, v.slot.bar, v.skip, v.open, v.pause, v.clock, v.advert, v.pick, v.modeBar,
		v.open.label, v.pause.label, v.pick.label, v.clock.label }
	for _, slice in ipairs({ v.slot.barFill, v.hero.glow, v.hero.rim, v.clock.fill, v.open.fill, v.pause.fill, v.pick.fill }) do
		for _, t in ipairs(parts(slice)) do list[#list + 1] = t end
	end
	return list
end

local function watch(v, tally)
	for _, f in ipairs(widgets(v)) do
		for _, name in ipairs(SETTERS) do
			local raw = f[name]
			if type(raw) == "function" then
				f[name] = function(...)
					tally.n = tally.n + 1
					return raw(...)
				end
			end
		end
	end
end

-- what the player sees of those widgets
local function seen(v)
	local out = {}
	for i, f in ipairs(widgets(v)) do
		local row = { i }
		if f.IsShown then row[#row + 1] = tostring(f:IsShown()) end
		if f.GetText then row[#row + 1] = tostring(f:GetText()) end
		for _, get in ipairs({ "GetVertexColor", "GetTextColor" }) do
			if f[get] then
				local r, g, b, a = f[get](f)
				row[#row + 1] = table.concat({ tostring(r), tostring(g), tostring(b), tostring(a) }, ",")
			end
		end
		if f.GetAlpha then row[#row + 1] = tostring(f:GetAlpha()) end
		out[i] = table.concat(row, " ")
	end
	return table.concat(out, "\n")
end

-- forget everything a draw compares against, so the next draw writes it all
local function forget(v)
	v.wuberDrawn, v.slot.wuberDrawn = nil, nil
	for _, slice in ipairs({ v.slot.barFill, v.hero.glow, v.hero.rim, v.clock.fill }) do slice.colour = nil end
	for _, fs in ipairs({ v.slot.title, v.slot.sub, v.clock.label }) do fs.wuberText = nil end
	for _, pill in ipairs({ v.open, v.pause, v.pick }) do pill.style, pill.inactive = nil, nil end
end

test("garage270 console draw: an unchanged card and controls are not painted again; every change still is", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	T.openDrive(a)
	local v = D.ui.console

	local tally = { n = 0 }
	watch(v, tally)
	D.RefreshNow()
	tally.n = 0
	for _ = 1, 10 do D.RefreshNow() end
	ok(tally.n <= 60, "writes over ten unchanged draws (560 before): " .. tally.n)

	local function check(what)
		D.RefreshNow()
		local got = seen(v)
		forget(v)
		D.RefreshNow()
		eq(got, seen(v), what)
	end

	check("closed")
	D.SetOnline(true)
	ok(DR.IsOpen(), "open")
	check("open")
	D.SetPaused(true)
	check("paused")
	D.SetPaused(false)
	check("resumed")
	for _, id in ipairs({ "daylight", "daylight", "classic" }) do
		W.Theme.SetTheme(id)
		check("open, theme " .. id)
	end
	for _, pill in ipairs({ v.open, v.pause }) do
		pill:GetScript("OnEnter")(pill)
		check("hovered")
		pill:GetScript("OnLeave")(pill)
		check("left")
	end
	v.clock:GetScript("OnEnter")(v.clock)
	check("clock hovered")
	D.SetOnline(false)
	check("closed again")
	W.Theme.SetTheme("daylight")
	check("closed, daylight")
	W.db.advanced = false
	check("simple")
	W.db.advanced = true
	DR.SetMode("raid")
	check("raid, closed")
	D.SetOnline(true)
	check("raid, running")
	D.SetOnline(false)
	DR.SetMode("sell")
	check("selling again")
	DR.char().captain = "bea click"
	check("helper")
	DR.char().captain = ""
	check("own service again")
	W.Theme.SetTheme("classic")

	T.clean(w)
end)
