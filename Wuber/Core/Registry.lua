--[==[
       .---------.                                           .-----.
     .'     _o    '.                                        ( WUBER )
    /     _/        \                                        '-----'
   |   .---------.   |                            .-----.      /|\      .-----.
   | (|  O     O  |) |                           ( WUBER )     / \     ( WUBER )
   |   \  \___/  /   |                            '-----'               '-----'
    \   '-------'   /                               /|\      .-----.      /|\
     '.___________.'                                / \     ( WUBER )     / \
            |                                                '-----'
        ----+----                                     .-----.  /|\
            |                                        ( WUBER ) / \
           / \                                        '-----'
          /   \                                         /|\
         /     \                                        / \

====================================================================================

       .---------.                                         .---------.
     .'     _o    '.                                      (   WUBER   )
    /     _/        \               .---.                  '---------'
   |   .---------.   |             /     \                    /   \
   | (|  O     O  |) |            |       |                  /     \
   |   \  \___/  /   |            |       |                 /       \
    \   '-------'   /          .--'       '---.            /         \
     '.___________.'          /   .------.     `----------'           \
            |                |   (________)                            \
        ----+----            |   .------.            .-----.            \
            |                |  (________)          ( WUBER )    .-----.
           / \               |   .------.     .-----.'-----'    ( WUBER )
          /   \               \ (________)   / ( WUBER )/|\      '-----'
         /     \               \  .------.  /   '-----' / \        /|\
                                `-(______)-'      /|\    .-----.   / \
                                                  / \   ( WUBER )
                                                         '-----'
                                                           /|\
                                                           / \

====================================================================================

       .---------.                                           .-----.
     .'     _o    '.                                        ( WUBER )
    /     _/        \                                        '-----'
   |   .---------.   |                            .-----.      /|\      .-----.
   | (|  O     O  |) |                           ( WUBER )     / \     ( WUBER )
   |   \  \___/  /   |                            '-----'               '-----'
    \   '-------'   /                               /|\      .-----.      /|\
     '.___________.'                                / \     ( WUBER )     / \
            |                                                '-----'
        ----+----                                     .-----.  /|\
            |                                        ( WUBER ) / \
           / \                                        '-----'
          /   \                                         /|\
         /     \                                        / \

====================================================================================


  Thank you to every driver who opened a portal, every clicker who stood in the rain,
  and every rider who said thanks on the way out.

  The code is free. Pick it up and ride on.

  Long days and pleasant nights.
  Anita Lift

====================================================================================

               .                 .          *           |            .
   *                                                    |                          |    .
                        *              .     \          |          /     *        /|\
         .                                    \                   /           |  /_|_\  |
                                                  ____.....____              /^\ |   | /^\
                              .     '-.      _.--'             '--._      .-'|_|_|_o_|_|_|
                                           .'        _.-"-._        '.        \ '.       /
       _           .                    .'         .'  .--. '.         '.      |  '.   |
      | |  _                           .'         /  .' .-.\  \          '.    |    '. |
    _ | | | |               .         /          |\  | (@) /  /|          \    |'.    '|
   | || |_| |                        /           | '-.'--'.-'  |           \   |  '.   |
   | '.    .'         .             /             \    \/     /             \ /     '.  \
    '-. |--'                       |               '-._||_.-'                 |'.     ' |
______| |__________________________|___________________||_____________________|__'._____|_
     _| |_                 .-"-._.-"-.             ._  ||  _.                   /     /
                          /           \            \'. || .'/                   '.    '.
                         |             |             '-||-'                       '.    \
              .          |=============|          .   .-.-.                              |
               '-._      |_____________|      _.-'   (_|_|_)        (             .'    /
                   '-.._                 _..-'        |   |      .  )\  .      .-'     .'
                        '|'''-------'''|'            /   /      ( \ ( \/ )   .'     .-'
                        (|  -.-    (o) |)           /   /        \ V   . \   |      |
      _-'''-_            |      \      |           /   /          )  ( )  )  \      \
    .'        '.          \    .--.   /           /   /          (   '-' (     \     '.
   /            \          '-._   _.-'           /   /          __'.___.'__           '
  /   \_         \  __.--'''\  '-'  /'''--.._    /   /         (_)(__)(_)(_)
 /      \        .-'         \     /         '--'   /   ___
 |      /      .'    .        \   /                /_.-'   '-._                     .--.
|      /      /     /          \ /        ___...--''     _     '.                .--.  |
|            |     /|           :        |     .'       /    \   '.             /   |  |
|            |    | |           :        |    .'       /      '.   '.          |    |  |
|            |    | |=|=|=|=[ # ]=|=|=|=||_  /        /         '.   '.       _|    |  |
|             \    \                _.-'    '--._                 '-._  \x\____'    | (
|              '.   '-._              _          '-._                 ' |x|        (   |_
 |               '-._   '-.-.-.   .--'               ''---..__          |x|         |_   |
 |             \     '-.__(_|_|_)                             ''''--... |x|           |__|
 ''---...___    '-.   __.-''''''-._         __.--''---._              _ /x/___________|
                   '''             ''-----''            ''-...---'''''

                                      Ka is a wheel.
]==]
-- Module: Core.Registry
-- Purpose: NEW. The module registry. Every other file starts with
--   local Mod = W.Module("Area.Name", { "Dep.One", ... })
-- and reaches another module's internals only through W.Mod("Area.Name").
-- W.CheckModules runs once, at PLAYER_LOGIN. And the features (docs/FEATURES.md): a folder Wuber/Features/<Name>/ declares
-- itself once through W.Feature; the login start, the on/off switch, the settings rows, the cards and the words follow from that.
-- API: W.Module, W.Mod, W.modules, W.CheckModules, W.Feature, W.features, W.FEATURE_PARTS, W.FeatureOn, W.FeatureShown, W.SetFeature,
--   W.FeatureSetting, W.FeatureCards, W.FeatureCommand
-- Internals: (none)
-- Uses: (none)
-- Later: Core.Runtime (W.OnLogin, W.Safe, W.Fire, W.Print), Core.Locale (Locale.Add), Net.Base (W.NetKind, netHandler), UI.Settings.Rows
--   (UI.settings: is the page built?): only when a feature declares itself, starts or is switched
-- Events: listens login (one for each feature: its start); fires SETTINGS (Core.Runtime's PLAYER_LOGIN handler calls W.CheckModules)
-- Standalone: no
-- Test: tests/core/registry_test.lua
-- From: new (REFACTOR-MAP 3.2; the code was at the end of Core.lua since restructure step 0)
--
local _, W = ...

local tables, order, wanted = {}, {}, {}
W.modules = {} -- name -> { seq, deps, opts }: read by tools/map.lua (in game: /dump), tests

local function slot(name)
	local t = tables[name]
	if not t then
		t = {}
		tables[name] = t
	end
	return t
end

-- Defines a module; returns its private table (the same table W.Mod(name) gives anyone).
function W.Module(name, deps, opts)
	if W.modules[name] then error("Wuber: module " .. tostring(name) .. " is defined twice", 2) end
	order[#order + 1] = name
	W.modules[name] = { seq = #order, deps = deps or {}, opts = opts or {} }
	return slot(name)
end

-- Another module's private table. It may be filled later in the load (a late ref); it is
-- only checked at login.
function W.Mod(name)
	wanted[name] = true
	return slot(name)
end

-- Every declared dependency loaded, and loaded first (a module that names itself as a dependency
-- did not load before itself, so it is reported too); every W.Mod target exists (skipped when
-- the test harness loads only part of the addon: W.partialLoad). Problems go to W.Error
-- (so W.lastError fails every test); returns the list, sorted.
function W.CheckModules()
	local problems = {}
	for _, name in ipairs(order) do
		local me = W.modules[name]
		for _, dep in ipairs(me.deps) do
			local d = W.modules[dep]
			if not d then
				problems[#problems + 1] = name .. " needs " .. tostring(dep) .. ", which is not loaded"
			elseif d.seq >= me.seq then
				problems[#problems + 1] = name .. " loads before its dependency " .. dep
			end
		end
	end
	if not W.partialLoad then
		for name in pairs(wanted) do
			if not W.modules[name] then problems[#problems + 1] = "no module named " .. name end
		end
	end
	table.sort(problems)
	for _, p in ipairs(problems) do W.Error("modules", p) end
	return problems
end

---------------------------------------------------------------------------
-- Features
---------------------------------------------------------------------------

-- Every file of every feature this version ships. This file is an old one, so a /reload after an update reads the new list while
-- the game still has the old file list: W.MissingParts then asks for a restart, and the feature is simply absent until then.
-- BEGIN FEATURES (written by lua5.1 tools/features.lua --write, never by hand)
W.FEATURE_PARTS = {
	"Features.BagMarks.Feature", "Features.BagMarks.Marks",
}
-- END FEATURES

W.features = {} -- in load order, and by id: { id, spec, running }

-- a function of the feature's code file (the first of its `files`), looked up at each call; nil when it is not loaded
local function codeOf(f, name)
	local code = "Features." .. tostring(f.spec.folder) .. "." .. tostring(f.spec.files and f.spec.files[1])
	local fn = W.modules[code] and tables[code][name]
	return type(fn) == "function" and fn or nil
end

-- Is it switched on? The player's own saved choice, else what the declaration says; an unfinished one is off until this player
-- switches it on. Only W.SetFeature writes the choice, and only the player reaches that (Settings, /wuber feature): nothing another
-- player sends can switch a feature (tools/features.lua checks who calls it).
function W.FeatureOn(id)
	local f = W.features[id]
	if not f then return false end
	local choices = type(W.db) == "table" and W.db.features
	if type(choices) == "table" and type(choices[id]) == "boolean" then return choices[id] end
	return f.spec.on == true and not f.spec.unfinished
end

-- Does Settings show its rows? Always, but for an unfinished feature only once this player switched it on.
function W.FeatureShown(id)
	local f = W.features[id]
	return f ~= nil and (not f.spec.unfinished or W.FeatureOn(id))
end

-- what a setting is now: the player's own choice, else its declared default (W.db holds nothing until the player changes it)
local defaults = {}
function W.FeatureSetting(key)
	local v
	if type(W.db) == "table" then v = W.db[key] end
	if v == nil then v = defaults[key] end
	return v
end

-- its messages, once: Start may run again after Stop. A letter that somebody hears already stays theirs.
local function hear(f)
	if f.hears then return end
	f.hears = true
	for _, m in ipairs(f.spec.messages or {}) do
		if W.Mod("Net.Base").netHandler(m.kind) then error("the message " .. tostring(m.kind) .. " has an owner already") end
		W.NetKind(m.kind, m, function(...)
			local heard = f.running and W.FeatureOn(f.id) and codeOf(f, m.heard)
			if heard then W.Safe("feature " .. f.id, heard, ...) end
		end)
	end
end

local function startFeature(f)
	if f.running or not W.FeatureOn(f.id) then return end
	-- every one of its files, or nothing: a /reload after an update has the old file list, which may hold only some of them
	for _, name in ipairs(f.spec.files or {}) do
		if not W.modules["Features." .. tostring(f.spec.folder) .. "." .. tostring(name)] then return end
	end
	local start = codeOf(f, "Start")
	if not start then return end
	f.running = true
	W.Safe("feature " .. f.id, hear, f)
	W.Safe("feature " .. f.id, start)
end

-- The declaration (Wuber/Features/<Name>/Feature.lua): plain data, every field in docs/FEATURES.md.
function W.Feature(spec)
	local f = { id = spec.id, spec = spec, running = false }
	W.features[#W.features + 1] = f
	W.features[spec.id] = f
	for _, r in ipairs(spec.settings or {}) do defaults[r.key] = r.default end
	if spec.words then
		if type(W.Locale) == "table" and type(W.Locale.Add) == "function" then W.Locale.Add(spec.words) end
		spec.words = nil -- (the client's language is kept by Core.Locale; the other eight are let go)
	end
	W.OnLogin(function() startFeature(f) end)
end

-- The player switches a feature. Saved only while it differs from the declaration, so a feature that ships finished later comes on
-- for everybody who never chose. One without a Stop keeps running until the next /reload.
function W.SetFeature(id, on)
	local f, db = W.features[id], W.db
	if not f or type(db) ~= "table" then return false end
	on = on and true or false
	local all = type(db.features) == "table" and db.features or {}
	all[id] = nil
	db.features = all
	if W.FeatureOn(id) ~= on then all[id] = on end
	if next(all) == nil then db.features = nil end
	if on then
		startFeature(f)
	elseif f.running then
		local stop = codeOf(f, "Stop")
		if stop then
			f.running = false
			W.Safe("feature " .. id, stop)
		end
	end
	W.Fire("SETTINGS", "feature." .. id)
	return true
end

-- The cards features put on a screen (place: "home"), under each other from `top` down. draw(parent, width, pad, top) gives the
-- height it took and its frame, as UI.Rider.ScrollHop's HomeSlot does. -> the height of all, the last frame
function W.FeatureCards(place, parent, width, pad, top)
	local total, last = 0, nil
	for _, f in ipairs(W.features) do
		local draw = f.running and W.FeatureOn(f.id) and f.spec.cards and f.spec.cards[place]
		draw = draw and codeOf(f, draw)
		if draw then
			local ok, h, frame = W.Safe("feature " .. f.id, draw, parent, width, pad, top + total)
			h = ok and tonumber(h) or 0
			if h > 0 then total, last = total + h, frame or last end
		end
	end
	return total, last
end

-- "/wuber feature <id> on|off": the way to a feature that is not finished, on this player's own PC. -> false when it names none.
-- It says "(/reload)" when that is needed: a feature that can't stop at once, or a Settings page built without (or with) its rows.
function W.FeatureCommand(rest)
	local id, want = tostring(rest or ""):lower():match("^%s*(%S+)%s*(%S*)%s*$")
	local f = id and W.features[id]
	if not f then return false end
	local shown = W.FeatureShown(id)
	if want == "on" or want == "off" then W.SetFeature(id, want == "on") end
	local on = W.FeatureOn(id)
	local page = type(W.UI) == "table" and type(W.UI.settings) == "table" and W.UI.settings.panel
	local rows = page and (f.spec.switch or f.spec.settings) and shown ~= W.FeatureShown(id)
	W.Print(id .. ": " .. (on and W.L["on"] or W.L["off"]) .. ((f.running ~= on or rows) and " (/reload)" or ""))
	return true
end

-- the registry is a module too (registered once W.Module exists)
local Mod = W.Module("Core.Registry", {})
