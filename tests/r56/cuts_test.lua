-- #259..#270, #272: data-driven text-cut and overlap guards across Fit.SIZES x 2 screens (job 2885, #238).
-- Merged from the 13 tests/r56/cut_*.lua files so each screen/size config is rendered once instead of once per file.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")

local CUTS = {
	{
		label = "#259: the World view's continent names are not cut",
		screens = { "worldmap", "home" },
		patterns = { "^WorldMap%.lua:%d+" },
		kind = "cut",
		fmt = "key",
	},
	{
		label = "#260: the Drive queue rows' names are not cut",
		screens = { "raid", "console_summon" },
		patterns = { "^Rows%.lua:%d+" },
		kind = "cut",
		fmt = "key",
	},
	{
		label = "#261: Settings' Replay and Reset place buttons hold their words",
		screens = { "settings" },
		patterns = { "Rows%.lua:%d+.-\"Replay\"", "Rows%.lua:%d+.-\"Reset place\"" },
		kind = "cut",
		fmt = "what",
	},
	{
		label = "#262: the Places sheet's \"Where I stand\" is not cut",
		screens = { "sheet_places" },
		patterns = { "Sheets%.lua:%d+.-\"Where I stand\"" },
		kind = "cut",
		fmt = "what",
	},
	{
		label = "#263: the search title does not run under the Tell me when one opens button",
		screens = { "home_search_long" },
		patterns = { "\"Drivers to Feathermoon" },
		kind = "under",
		fmt = "what",
	},
	{
		label = "#264: the Earnings target's value is not cut",
		screens = { "earnings" },
		patterns = { "\"10g / hour\"", "\"50g / hour\"" },
		kind = "cut",
		fmt = "what",
	},
	{
		label = "#265: Help's \"Whispers are the backup\" paragraph is not cut",
		screens = { "help" },
		patterns = { "\"Whispers are the backup" },
		kind = "cut",
		fmt = "what",
	},
	{
		label = "#266: Settings' \"Always narrow\" is not cut",
		screens = { "settings_undo" },
		patterns = { "\"Always narrow\"" }, -- (by its words alone: the row moved to another file)
		kind = "cut",
		fmt = "what",
	},
	{
		label = "#267: the Messages lines are not cut",
		screens = { "messages_line" },
		patterns = { "\"You're next, Dan", "\"Welcome to Feathermoon", "\"Wuber whispers it without" },
		kind = "cut",
		fmt = "what",
	},
	{
		label = "#268: the bounty card's Custom pick is not cut",
		screens = { "home_bounty" },
		gone = { "inflight" }, -- (4.2.1) the card with the Wuber Helper's address was the last screen of that name
		patterns = { "Confirm%.lua:%d+.-\"Custom\"" },
		kind = "cut",
		fmt = "what",
	},
	{
		label = "#269: Settings' Founder (automatic) line is not cut",
		screens = { "settings_driving" },
		patterns = { "\"Founder %(automatic%)" },
		kind = "cut",
		fmt = "what",
	},
	{
		label = "#270: the group card's second line is not cut",
		screens = { "home_gf" },
		patterns = { "Cards%.lua:%d+.-\"To Thunder Bluff" },
		kind = "cut",
		fmt = "what",
	},
	{
		label = "#272: the floating Drive bar's owes-50s is not cut",
		screens = { "float_" },
		patterns = { "^Rows%.lua:%d+" },
		kind = "cut",
		fmt = "key",
	},
}

local ALL_SCREENS = {}
do
	local seen = {}
	for _, entry in ipairs(CUTS) do
		for _, s in ipairs(entry.screens) do
			if not seen[s] then
				seen[s] = true
				ALL_SCREENS[#ALL_SCREENS + 1] = s
			end
		end
	end
end

local CONFIGS = {
	{ w = 1920, h = 1080, scale = Fit.defaultScale(), ui = 0.71 },
	{ w = 3840, h = 2160, scale = Fit.SIZES[4] or Fit.defaultScale(), ui = 1.0 },
}
for _, cfg in ipairs(CONFIGS) do
	cfg.id = ("%dx%d@%s,ui%s"):format(cfg.w, cfg.h, tostring(cfg.scale), tostring(cfg.ui))
end

local function shotMatches(shot, screens)
	local id = tostring(shot or ""):match("^([^/]+)") or tostring(shot or "")
	for _, x in ipairs(screens) do
		if id == x or id:sub(1, #x) == x then return true end
	end
	return false
end

-- (speed, 3.0.0) What the 13 tests look at has two parts, and a process that got one of them drew both parts for all 13:
--   * the Lab's tour is one walk through one game: a screen is seen as the screens before it left the game, so the walk stays whole.
--     It is walked once per process and size;
--   * each declared screen (tests/gallery/screens) opens in a fresh game of its own: which others are drawn makes no difference to it,
--     so a test draws only those that it looks at, each once per process.
-- Every game is given back once it has been looked at (T.letGo judges it first, as at a test's end): all kept, they came to 9 GB.
local Run
local seen = {} -- [cfg.id] = { hits = { ... }, shots = { ... }, drawn = { [declared screen's id] = true } }
local function draw(cfg, opts)
	local into = seen[cfg.id] or { hits = {}, shots = {}, drawn = {} }
	opts.scenes, opts.release = true, T.letGo
	local res = Run.config(cfg, opts)
	for _, h in ipairs(res.hits) do into.hits[#into.hits + 1] = h end
	for _, s in ipairs(res.words) do into.shots[#into.shots + 1] = s.shot end -- (a line for every shot that was taken)
	seen[cfg.id] = into
end
local function look(screens)
	local oldLab = H.ADDONS.WuberLab
	H.ADDONS.WuberLab = H.root .. "/lab/WuberLab"
	local good, err = pcall(function()
		if not Run then
			local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)
			Run = assert(loadfile(H.root .. "/tests/layout/run.lua"))(H, E, H.root)
		end
		for _, cfg in ipairs(CONFIGS) do
			if not seen[cfg.id] then draw(cfg, { screens = ALL_SCREENS, declared = false }) end
			local drawn, new = seen[cfg.id].drawn, {}
			for _, s in ipairs(Run.declaredList()) do
				if shotMatches(s.id, screens) and not drawn[s.id] then new[#new + 1] = "=" .. s.id end
			end
			if new[1] then draw(cfg, { screens = new }) end
			for _, id in ipairs(new) do drawn[id:sub(2)] = true end
		end
	end)
	H.measuredCut = nil
	H.ADDONS.WuberLab = oldLab
	if not good then error(err, 0) end
	return seen
end

for _, entry in ipairs(CUTS) do
	test(entry.label, function()
		local runs = look(entry.screens)
		for _, cfg in ipairs(CONFIGS) do
			for _, screen in ipairs(entry.screens) do
				local n = 0
				for _, shot in ipairs(runs[cfg.id].shots) do if shotMatches(shot, { screen }) then n = n + 1 end end
				ok(n > 0, cfg.id .. ": " .. screen .. " was on screen")
			end
			for _, screen in ipairs(entry.gone or {}) do
				local n = 0
				for _, shot in ipairs(runs[cfg.id].shots) do if shotMatches(shot, { screen }) then n = n + 1 end end
				for _, s in ipairs(Run.declaredList()) do if shotMatches(s.id, { screen }) then n = n + 1 end end
				eq(n, 0, cfg.id .. ": " .. screen .. " is no screen any more, drawn or declared")
			end
			local hits = {}
			for _, h in ipairs(runs[cfg.id].hits) do
				if (not entry.kind or h.kind == entry.kind) and shotMatches(h.shot, entry.screens) then
					for _, p in ipairs(entry.patterns) do
						if tostring(h.key):find(p) or tostring(h.what):find(p) then
							hits[#hits + 1] = h
							break
						end
					end
				end
			end
			local detail = ""
			if hits[1] then
				detail = hits[1].shot .. " " .. tostring(entry.fmt == "key" and hits[1].key or hits[1].what)
			end
			eq(#hits, 0, cfg.id .. ": " .. detail)
		end
	end)
end
