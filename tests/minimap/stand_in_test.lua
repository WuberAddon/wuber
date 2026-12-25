-- 2.9.19: another addon (Leatrix Plus) hides the minimap buttons it does not know and puts one of its own there for each, made with
-- LibDBIcon some seconds after login. Its tip tells the player to write to the addon's author; Wuber's own tip stands there instead.
-- The library and the other addon are stand-ins, written here from what they do.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, S = T.test, T.eq, T.ok, T.S
local NAME = "LeaPlusCustomIcon_WuberMinimapButton"

-- a LibDBIcon with the three things Wuber asks of it; old: one from before it told others about new buttons
local function library(env, old)
	local lib, icons, heard = {}, {}, {}
	function lib:GetMinimapButton(name) return icons[name] end
	if not old then function lib.RegisterCallback(target, event, fn) heard[#heard + 1] = { target, event, fn } end end
	-- the other addon's part: the button, told to all who listen, and only then the tip of its own
	function lib.make(name)
		local b = env.CreateFrame("Button", nil, env.Minimap)
		b:SetSize(31, 31)
		b:SetPoint("CENTER", env.Minimap, "CENTER", 60, 0)
		icons[name] = b
		for _, h in ipairs(heard) do h[3](h[2], b, name) end
		b:HookScript("OnEnter", function(self)
			env.GameTooltip:SetOwner(self, "ANCHOR_TOP")
			env.GameTooltip:AddLine("This is a custom button.")
			env.GameTooltip:Show()
		end)
		b:HookScript("OnLeave", function() env.GameTooltip:Hide() end)
		return b
	end
	env.LibStub = setmetatable({ GetLibrary = function(_, name) return name == "LibDBIcon-1.0" and lib or nil end }, { __call = function(self, ...) return self.GetLibrary(self, ...) end })
	return lib
end
-- a client whose game has the library before Wuber's first file is read
local function with(w, name, fn)
	local made = false
	local r = w:addClient(name, { spot = "Orgrimmar", class = "MAGE", addons = { "Wuber" }, rewrite = function(_, _, text)
		if not made then
			made = true
			fn(w.clients[#w.clients].env)
		end
		return text
	end })
	T.settle(w)
	ok(made, "control: the library was there first")
	return r
end
local function tip(c)
	local card, out = c.env.WuberTip, {}
	if card and card:IsShown() then
		out[1] = card.title:GetText()
		for _, fs in ipairs(card.lines or {}) do if fs:IsShown() then out[#out + 1] = fs:GetText() end end
	end
	return table.concat(out, " | ")
end
local function hover(b, on)
	local f = b:GetScript(on and "OnEnter" or "OnLeave")
	if f then f(b) end
end

for _, o in ipairs({ { "made 6 s after login" }, { "there before Wuber looked, with an older library", early = true } }) do
	test("minimap stand-in: another addon's button in place of Wuber's shows Wuber's own tip, with the count of open drivers: " .. o[1], function()
		local w = T.newWorld()
		local lib, b
		local r = with(w, T.TESTCHAR, function(env)
			lib = library(env, o.early)
			if o.early then b = lib.make(NAME) end
		end)
		if not o.early then
			w:advance(6)
			lib.make("LeaPlusCustomIcon_Other")
			b = lib.make(NAME)
		end
		w:advance(1)
		r.W.drivers["anita lift"] = { key = "anita lift", name = "Anita Lift", dest = "Undercity", price = 10000, state = "open", heard = r.env.GetTime() }
		local gone = 0
		r.env.GameTooltip:HookScript("OnHide", function() gone = gone + 1 end)
		hover(b, true)
		local own = tip(r)
		ok(own:find("Wuber", 1, true) == 1 and own:find("1 driver open now", 1, true), "Wuber's own tip: " .. own)
		eq(gone, 1, "the other one is gone")
		hover(b, false)
		w:advance(1)
		eq(tip(r), "", "and it goes with the mouse")
		-- the same words as on Wuber's own button
		hover(r.env.WuberMinimapButton, true)
		eq(tip(r), own, "as on Wuber's button")
		hover(r.env.WuberMinimapButton, false)
		T.clean(w)
	end)
end

test("minimap stand-in: without that addon nothing is asked and nothing changes; a button for another addon is left alone", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	eq(r.W.Mod("UI.Minimap").standIn, nil, "no library")
	local lib
	local c = with(w, "Dan Moss", function(env) lib = library(env) end)
	local b = lib.make("LeaPlusCustomIcon_Other")
	w:advance(20)
	hover(b, true)
	eq(tip(c), "", "not Wuber's button")
	eq(c.env.GameTooltip:IsShown(), true, "its own tip stays")
	eq(c.W.Mod("UI.Minimap").standIn, nil, "nothing taken")
	T.clean(w)
end)
