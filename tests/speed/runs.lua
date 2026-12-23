-- tests/speed/runs.lua: the player paths whose single script runs are measured (tests/lib/runmeter.lua).
-- The game stops a script that runs too long in one go; these are the places where Wuber does the most in one go for a
-- real player: login, the window's first open and every open and close after, each tab and page, list redraws, a burst
-- of whispers to a driver, a burst of public chat, toasts, and the search for a place clear of the action bars.
--   Runs.play(H, M) -> { { id, label, r } }   r: the costliest single run of that path ({ where, ops, api, new, cost })
--   Runs.BUDGET[id] = { ops, api, new }         what that run may cost at most (tests/speed/script_run_test.lua)
-- Print the table: lua5.1 tools/script-runs.lua   (--addon <dir> measures another copy of the addon)
-- A path over its budget: spread the work over frames or cap it. Raise a budget only with the reason written beside it.
local Runs = {}

local function scenes(H) return dofile(H.root .. "/tests/speed/scenes.lua") end

local function worst(sess)
	local r = sess:worst()
	sess:reset()
	return r or { where = "nothing ran", ops = 0, api = 0, new = 0, cost = 0 }
end

-- the action bars of a UI pack: n bars in rows above the bottom edge
Runs.BARS = { "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight", "MultiBar5", "MultiBar6", "MultiBar7",
	"StanceBar", "PetActionBar", "MicroMenuContainer", "BagsBar", "MainStatusTrackingBarContainer", "PartyFrame",
	"DaylightUIBar1", "DaylightUIBar2", "DaylightUIBar3", "DaylightUIBar4", "DaylightUIBar5", "DaylightUIBar6", "DaylightUIBar7", "DaylightUIBar8",
	"DaylightUIStanceBar", "DaylightUIPetBar", "DaylightUITotemBar", "DaylightUIPartyHeader", "DaylightUIReputationBar", "DaylightUIDataBar", "DaylightUIInfoPanel" }
function Runs.bars(c, n)
	local env = c.env
	for i = 1, n or #Runs.BARS do
		local name = Runs.BARS[i]
		local fr = rawget(env, name) or env.CreateFrame("Frame", name, env.UIParent)
		fr:ClearAllPoints()
		fr:SetSize(300, 36)
		fr:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 40 + (i % 5) * 330, 20 + math.floor(i / 5) * 150)
		fr:Show()
	end
end

local function name2(prefix, i) return prefix .. string.char(96 + (i % 26) + 1) .. string.char(96 + math.floor(i / 26) + 1) end

function Runs.play(H, M)
	local Scenes = scenes(H)
	local out = {}
	local function add(id, label, r) out[#out + 1] = { id = id, label = label, r = r } end

	-- login: everything Wuber does in the PLAYER_LOGIN event and the 15 s after
	do
		local w = H.NewWorld({})
		w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
		local sess = M.open(nil, w)
		w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", money = 1000000, screenW = 1920, screenH = 1080, addons = { "Wuber" } })
		w:advance(15)
		add("login", "logging in (the costliest run of the login and the 15 s after)", worst(sess))
		sess:close()
	end

	-- the window: every step of tests/speed/scenes.lua (40 drivers on Home, 60 trips); the call and the second after it
	do
		local w, c = Scenes.world(H, {})
		local sess = M.open(c)
		for _, st in ipairs(Scenes.STEPS) do
			sess:run(st[1] .. " (the call)", function() st[3](c, w) end)
			w:advance(st[4] or 1)
			add(st[1], st[2], worst(sess))
		end
		sess:close()
		out.errors = #w.errors
	end

	-- (2.9.0) the size card's one show ("How big should Wuber be?", once per account): built, laid out and placed in one go
	do
		local w, c = Scenes.world(H, {})
		local W = c.W
		W.UI.Toggle(true)
		w:advance(3)
		local sess = M.open(c)
		W.db.sizeAsked = nil
		sess:run("the size card (the call)", function() W.UI.MaybeSize() end)
		w:advance(2)
		add("size_card", "the size card's first show (once per account)", worst(sess))
		sess:close()
		out.errors = (out.errors or 0) + #w.errors
	end

	-- a driver: 20 whispers in one frame, 50 public lines in one frame, 5 toasts, a place clear of 29 action bars
	do
		local w, c = Scenes.world(H, {})
		local W = c.W
		W.Driver.SetOnline(true)
		w:advance(3)
		W.UI.Toggle(true)
		W.UI.SelectTab("Drive")
		w:advance(3)
		local sess = M.open(c)
		for i = 1, 20 do w:botWhisper(name2("Rider", i), c, "summon pls") end
		add("whisper", "one whisper to a driver (the costliest of 20 in one frame)", worst(sess))
		w:advance(2)
		add("whisper_after", "the 2 s after 20 whispers (the console draws its queue)", worst(sess))
		for i = 1, 50 do w:chatFrom(name2("Seller", i), "WTS summon to Undercity " .. i .. "g pst", "CHANNEL", "Trade") end
		add("chat_line", "one public chat line (the costliest of 50 in one frame)", worst(sess))
		w:advance(2)
		sess:reset()
		sess:run("5 toasts", function() for i = 1, 5 do W.UI.Toast("Toast number " .. i, "info") end end)
		add("toasts", "5 toasts in one go", worst(sess))
		w:advance(2)
		sess:reset()
		Runs.bars(c)
		sess:run("ClearOfHud", function() W.UI.ClearOfHud(60, 30, 500, 700) end)
		add("hud_search", "a place clear of 29 action bars (UI.ClearOfHud)", worst(sess))
		sess:close()
		out.errors = (out.errors or 0) + #w.errors
	end
	return out
end

-- What each path's costliest single run may cost: { ops, api, new } (see tests/lib/runmeter.lua for the three counters).
-- Each is about one and a half times what the path cost when the budget was written (12 Dec 2026), so ordinary changes
-- fit and a path that doubles fails.
Runs.BUDGET = {
	login = { ops = 1750000, api = 61500, new = 3050 },
	-- (2.9.0) ops was 2600000. The first open stood at 2517100 before the size choice (97% of that); Settings gained the
	-- rows "Size" and "Driving window size" (79 widgets, built with the window: about 82000), and text is measured at
	-- the window's own size (about 10000 to 25000). Counted between 2603500 and 2626700 from run to run.
	open1 = { ops = 2700000, api = 35500, new = 2650 },
	close1 = { ops = 1250000, api = 3500, new = 20 },
	open2 = { ops = 2050000, api = 10500, new = 50 },
	home_refresh = { ops = 1250000, api = 3500, new = 20 },
	trips1 = { ops = 1100000, api = 19000, new = 1950 },
	ride1 = { ops = 1250000, api = 3000, new = 20 },
	trips2 = { ops = 800000, api = 3000, new = 20 },
	trips_refresh = { ops = 750000, api = 3000, new = 20 },
	-- api was 3500: 3541 with the page's new cards, which ask where each of their parts stands (version 3, to be set again when the Drive page and the sheets are joined)
	drive1 = { ops = 400000, api = 3600, new = 100 },
	ride2 = { ops = 1250000, api = 3000, new = 20 },
	drive2 = { ops = 300000, api = 2000, new = 20 },
	earn1 = { ops = 1100000, api = 25000, new = 1250 },
	earn_back = { ops = 150000, api = 1500, new = 20 },
	earn2 = { ops = 350000, api = 2500, new = 20 },
	earn_back2 = { ops = 150000, api = 1500, new = 20 },
	cust1 = { ops = 150000, api = 2500, new = 100 },
	cust_back = { ops = 200000, api = 1500, new = 20 },
	-- api was 4500 and new 250: 4709 and 336. The page opens with the portal and who stands at it (893 calls), and holds its people, the
	-- fair split and the clickers asked for in one column (version 3; opened by hand, once a login)
	crew1 = { ops = 300000, api = 4900, new = 350 },
	crew_back = { ops = 150000, api = 1500, new = 20 },
	-- new was 20, then 30: 36, the page has the new head with its way back, and its sheet is made of more pictures (version 3; opened by
	-- hand, once a login)
	demand1 = { ops = 200000, api = 1500, new = 40 },
	demand_back = { ops = 150000, api = 1500, new = 20 },
	msgs1 = { ops = 600000, api = 10000, new = 600 },
	msgs_back = { ops = 150000, api = 1500, new = 20 },
	-- ops was 200000 and new 200: 204000 and 210, its fields and buttons have the new shapes (version 3, to be set again when the Drive page and the sheets are joined)
	sheet1 = { ops = 210000, api = 3000, new = 215 },
	drive_refresh = { ops = 150000, api = 1500, new = 20 },
	ride3 = { ops = 1000000, api = 2000, new = 20 },
	settings1 = { ops = 400000, api = 2500, new = 50 },
	settings_back1 = { ops = 1000000, api = 2000, new = 20 },
	settings2 = { ops = 200000, api = 2000, new = 20 },
	settings_refresh = { ops = 550000, api = 1500, new = 20 },
	settings_back2 = { ops = 1000000, api = 2000, new = 20 },
	help1 = { ops = 1300000, api = 10500, new = 300 },
	help_back = { ops = 1000000, api = 2000, new = 20 },
	confirm1 = { ops = 950000, api = 2500, new = 100 },
	confirm_home = { ops = 750000, api = 7000, new = 20 },
	confirm2 = { ops = 850000, api = 2500, new = 20 },
	confirm_home2 = { ops = 750000, api = 7000, new = 20 },
	unfold = { ops = 1250000, api = 3500, new = 20 },
	fold = { ops = 1000000, api = 2000, new = 20 },
	idle_open = { ops = 1000000, api = 2000, new = 20 },
	close2 = { ops = 1050000, api = 12000, new = 20 },
	-- new was 20: 21, the helper card comes up by itself here and the edges and the light of its two buttons are made one frame after
	-- it is seen (version 3, to be set again when the Drive page and the sheets are joined). Then 23: that card's buttons have the
	-- approved size, 44 high and not 24, and the light on so tall a main button has a left and a right side
	idle_closed = { ops = 600000, api = 500, new = 23 },
	whisper = { ops = 450000, api = 500, new = 50 },
	whisper_after = { ops = 1200000, api = 20000, new = 1650 },
	chat_line = { ops = 400000, api = 500, new = 20 },
	toasts = { ops = 100000, api = 1500, new = 150 },
	hud_search = { ops = 100000, api = 500, new = 20 },
	-- (2.9.0) cost 103100, 1642, 86 when written, with ops 150000, api 2500 and new 130 allowed. Version 3: 190900, 3007, 142. It is one of the
	-- shared cards now, with a column, two rows of choices and a place found clear of every button (once per account)
	size_card = { ops = 200000, api = 3150, new = 150 },
}

-- No single run of any path, old or new, may cost more than this (M.cost). The costliest today is the login (about 62,000:
-- every screen's frames are made in the one PLAYER_LOGIN event, because secure frames must exist before a fight can start).
Runs.CEILING = 95000

return Runs
