-- (2.6.5) Small game windows: every big Wuber piece sizes itself from the screen (UIParent after the UI scale), so on
-- a short screen nothing takes more than its share and no two pieces lie on each other; big screens keep their sizes.
-- The maintainer, 12 Dec 2026: "we need it to just scale properly down to tiny windows" (a player's ~1250x700 window:
-- the big button, its console, the phone and the chat on top of each other).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")

-- a game window of physW x physH pixels at UI scale ui: UIParent is 768 / ui units tall (the game's rule)
local function units(physW, physH, ui)
	local uh = 768 / ui
	return uh * physW / physH, uh
end

-- a Warlock driver, open for riders, the window open on the Ride tab, a toast up
local function scene(physW, physH, ui, opts)
	opts = opts or {}
	local uw, uh = units(physW, physH, ui)
	local w = Fit.freshWorld()
	local d = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", screenW = uw, screenH = uh, physW = physW, physH = physH })
	d.W.Char().frontDoor = true
	T.settle(w)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	-- the chat frame at the game's own place (bottom left), as in tests/ui/chatclear_test.lua
	local chat = d.env.DEFAULT_CHAT_FRAME
	chat:ClearAllPoints()
	chat:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", 32, 95)
	chat:SetSize(430, 120)
	chat:Show()
	if opts.scale then W.Drive.SetScale(opts.scale) end
	if opts.winScale then W.db.scale = opts.winScale end
	W.Driver.SetOnline(true)
	w:advance(2)
	if opts.riders then
		-- four riders waiting: the console at its tallest (as in tests/ui/driver/mini_test.lua)
		W.Drive.Sorted = function()
			return {
				{ key = "r1", name = "RiderOne", class = "MAGE", state = "waiting" },
				{ key = "r2", name = "RiderTwo", class = "PRIEST", state = "waiting" },
				{ key = "r3", name = "RiderThree", class = "ROGUE", state = "waiting" },
				{ key = "r4", name = "RiderFour", class = "WARRIOR", state = "waiting" },
			}
		end
		local m = W.UI.drive and W.UI.drive.mini
		if m then m.dirty = true end
		w:advance(2)
	end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Toast(W.L["Window height changes after combat"], "info")
	w:advance(1.5)
	return w, d, W, uw, uh
end

local function box(r) return r and { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h } or nil end
local function shown(f) return type(f) == "table" and f.IsVisible and f:IsVisible() and box(H.rect(f)) or nil end

-- the boxes of the big pieces now, in UIParent units: { name = { l, b, r, t } }
local function pieces(d)
	local env, W = d.env, d.W
	local out = {}
	local win = env.WuberFrame
	local wb = shown(win)
	if wb then
		-- the handset hangs outside WuberFrame: the bezel at the sides, the status bar on top, the home strip below
		local Kit = W.Mod("UI.Kit")
		local s = win:GetScale() / env.UIParent:GetScale()
		local bz, st, hm = Kit.BEZEL * s, (Kit.STATUS_H + Kit.BEZEL) * s, (Kit.HOME_H + Kit.BEZEL) * s
		out.phone = { l = wb.l - bz, b = wb.b - hm, r = wb.r + bz, t = wb.t + st }
	end
	out.button = shown(env.WuberDriveButton)
	out.console = shown(env.WuberDriveMini)
	local c = W.UI.ChatBox and W.UI.ChatBox()
	if c then out.chat = { l = c[1], r = c[2], b = c[3], t = c[4] } end
	local kids = { env.UIParent:GetChildren() }
	for _, f in ipairs(kids) do
		if f.card and f.mark and f.glyph and f:IsVisible() then out.toast = box(H.rect(f)) end
	end
	return out
end

local function share(b, uw, uh) return (b.r - b.l) / uw, (b.t - b.b) / uh end
local function overlap(a, b) return a.l < b.r - 0.5 and b.l < a.r - 0.5 and a.b < b.t - 0.5 and b.b < a.t - 0.5 end
local function union(a, b)
	if not a then return b end
	if not b then return a end
	return { l = math.min(a.l, b.l), b = math.min(a.b, b.b), r = math.max(a.r, b.r), t = math.max(a.t, b.t) }
end

-- the shares on a short screen (1280x720 at UI scale 1 is 1365x768 units)
local PHONE_W, PHONE_H = 0.37, 0.80
local BUTTON_W, BUTTON_H = 0.31, 0.46 -- the button with its console at its tallest (300)
local TOAST_W, TOAST_H = 0.31, 0.12

local SIZES = { { 1280, 720, 1 }, { 1280, 720, 0.8 }, { 1280, 720, 0.64 } }
-- no two pieces on each other: at the four small windows the maintainer named, each at UI scale 1, 0.8 and 0.64
local OVERLAP = {}
for _, s in ipairs({ { 1024, 768 }, { 1280, 720 }, { 1366, 768 }, { 1250, 700 } }) do
	for _, ui in ipairs({ 1, 0.8, 0.64 }) do OVERLAP[#OVERLAP + 1] = { s[1], s[2], ui } end
end

for _, sz in ipairs(SIZES) do
	local name = ("%dx%d at UI scale %.2f"):format(sz[1], sz[2], sz[3])
	test("tiny window 2.6.5: at " .. name .. " no big piece takes more than its share of the screen", function()
		local w, d, W, uw, uh = scene(sz[1], sz[2], sz[3])
		local p = pieces(d)
		ok(p.phone and p.button and p.toast, "the phone, the big button and a toast are up")
		local pw, ph = share(p.phone, uw, uh)
		ok(pw <= PHONE_W and ph <= PHONE_H, ("the phone takes %.0f%% x %.0f%% of the screen (at most %.0f%% x %.0f%%)"):format(pw * 100, ph * 100, PHONE_W * 100, PHONE_H * 100))
		-- the button at its scale with its console at its tallest (300 tall at the button's scale, under it)
		local bs = d.env.WuberDriveButton:GetScale() / d.env.UIParent:GetScale()
		local bw, bh = 340 * bs / uw, (100 + 300) * bs / uh
		ok(bw <= BUTTON_W and bh <= BUTTON_H, ("the big button and its tallest console take %.0f%% x %.0f%% (at most %.0f%% x %.0f%%)"):format(bw * 100, bh * 100, BUTTON_W * 100, BUTTON_H * 100))
		local cw, ch = share(union(p.button, p.console), uw, uh)
		ok(cw <= BUTTON_W and ch <= BUTTON_H, ("the big button and its console as drawn take %.0f%% x %.0f%%"):format(cw * 100, ch * 100))
		local tw, th = share(p.toast, uw, uh)
		ok(tw <= TOAST_W and th <= TOAST_H, ("a toast takes %.0f%% x %.0f%%"):format(tw * 100, th * 100))
		ok(bs >= 0.8 - 1e-6, "the button never goes under 0.8 (its texts stay readable): " .. bs)
		ok(d.env.WuberFrame:GetScale() >= 0.8 - 1e-6, "the phone never goes under 0.8: " .. d.env.WuberFrame:GetScale())
		T.clean(w)
	end)
end

for _, sz in ipairs(OVERLAP) do
	local name = ("%dx%d at UI scale %.2f"):format(sz[1], sz[2], sz[3])
	test("tiny window 2.6.5: at " .. name .. " no two big pieces lie on each other", function()
		local w, d = scene(sz[1], sz[2], sz[3], { riders = true })
		local p = pieces(d)
		local names = { "phone", "button", "console", "chat", "toast" }
		local hits = {}
		for i = 1, #names do for j = i + 1, #names do
			local a, b = p[names[i]], p[names[j]]
			if a and b and overlap(a, b) then hits[#hits + 1] = names[i] .. "/" .. names[j] end
		end end
		eq(table.concat(hits, ", "), "", "no overlap")
		T.clean(w)
	end)
end

test("tiny window 2.6.5: the alert banner takes at most 14% of a short screen, its usual 120 on a tall one", function()
	local function bannerH(physW, physH, ui)
		local w, d, W, uw, uh = scene(physW, physH, ui)
		W.Drive.BellSet(d.name or "Anita")
		W.db.drive.bell.name = "Somebody"
		local Bell = d.env.WuberBell
		local okShow = pcall(function() W.Drive.BellAlert("Whisper from Dan: summon pls") end)
		local b = shown(d.env.WuberBell)
		local h = b and (b.t - b.b) or nil
		T.clean(w)
		return h, uh, okShow
	end
	local h, uh = bannerH(1280, 720, 1)
	ok(h and h / uh <= 0.14, ("the banner at 1280x720: %s of %d"):format(tostring(h), uh))
	local h2 = bannerH(1920, 1080, 0.711)
	ok(h2 and math.abs(h2 - 120) < 0.5, "a tall screen keeps the 120 tall banner: " .. tostring(h2))
end)

test("tiny window 2.6.5: big screens keep their sizes (phone at the default, the button's own size)", function()
	local w, d, W = scene(1920, 1080, 0.711)
	ok(math.abs(d.env.WuberFrame:GetScale() - Fit.defaultScale(d)) < 0.001, "phone at the default on 1920x1080 at UI scale 0.71: " .. d.env.WuberFrame:GetScale())
	eq(W.Drive.Scale(), W.Drive.AutoScale(), "the button keeps its own size for the screen (1.7 at 1080 pixels)")
	T.clean(w)
	local w2, d2, W2 = scene(3840, 2160, 0.5)
	ok(math.abs(d2.env.WuberFrame:GetScale() - Fit.defaultScale(d2)) < 0.001, "phone at the default on 4K")
	eq(W2.Drive.Scale(), W2.Drive.AutoScale(), "the button keeps its size on 4K")
	T.clean(w2)
end)

test("tiny window 2.6.5: a 1366x768 laptop screen draws the big button no bigger than a 1280x720 window", function()
	local w, d, W = scene(1366, 768, 0.8)
	eq(W.Drive.AutoScale(), 1, "no bigger button for a screen 768 px tall")
	ok(W.Drive.Scale() <= 1, "the size used: " .. W.Drive.Scale())
	T.clean(w)
end)

test("tiny window 2.6.5: the sliders still win (a chosen big button size and window size are kept on a short screen)", function()
	local w, d, W = scene(1280, 720, 1, { scale = 1.3, winScale = 1.0 })
	eq(W.Drive.Scale(), 1.3, "the chosen big button size")
	ok(math.abs(d.env.WuberFrame:GetScale() - 1.0) < 0.001, "the chosen window size: " .. d.env.WuberFrame:GetScale())
	T.clean(w)
end)

test("tiny window 2.6.5: the button is sized again when the game window shrinks", function()
	local w, d, W = scene(1920, 1080, 0.711)
	local before = W.Drive.Scale()
	H.state[d.env.UIParent].w, H.state[d.env.UIParent].h = 1365, 768
	d.physW, d.physH = 1366, 768
	d:fire("DISPLAY_SIZE_CHANGED")
	w:advance(1)
	local s = d.env.WuberDriveButton:GetScale() / d.env.UIParent:GetScale()
	ok(s < before and s <= 0.9, ("the button follows the smaller window: %.2f, was %.2f"):format(s, before))
	T.clean(w)
end)

-- (tools) the boxes at every size, for the photos: TINY_WINDOW_DUMP=1 prints them
if os.getenv("TINY_WINDOW_DUMP") then
	test("tiny window 2.6.5: dump", function()
		local out = {}
		for _, sz in ipairs({ { 1024, 768 }, { 1280, 720 }, { 1366, 768 }, { 1250, 700 }, { 1920, 1080 } }) do
			for _, ui in ipairs({ 1, 0.8, 0.64 }) do
				local w, d, W, uw, uh = scene(sz[1], sz[2], ui, { riders = true })
				local p = pieces(d)
				local parts = { ("size %dx%d ui %.2f units %.0f %.0f btn %.2f win %.3f"):format(sz[1], sz[2], ui, uw, uh, W.Drive.Scale(), d.env.WuberFrame:GetScale()) }
				for _, n in ipairs({ "phone", "button", "console", "chat", "toast" }) do
					local b = p[n]
					if b then parts[#parts + 1] = ("%s %.0f %.0f %.0f %.0f"):format(n, b.l, b.b, b.r, b.t) end
				end
				out[#out + 1] = table.concat(parts, " | ")
				T.clean(w)
			end
		end
		io.stderr:write("\nDUMP\n" .. table.concat(out, "\n") .. "\nENDDUMP\n")
	end)
end
