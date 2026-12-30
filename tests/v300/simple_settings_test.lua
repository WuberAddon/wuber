-- Settings in Simple: fifteen rows wait for Advanced mode, with what was chosen still in force and still found by the search; Advanced
-- mode is the last thing on the first page; the OpenMap line is in the tip.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local RIDING = { "flightMapCard", "suggestions", "showDriverNotes", "listButtons", "heardSellers", "thankSellers", "acceptSeller", "stowEasy",
	"ballerShades", "ballerOthers", "glowMine", "glowOthers" }
local DRIVING = { "drive.guildHouse", "bgAlerts", "badge" }

local function open(simple, page)
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Undercity", simple = simple })
	w:advance(3)
	c.W.db.ballerOthers, c.W.db.glowOthers = false, false -- (3.0.0: their rows are made for whoever switched them off)
	c.W.UI.Toggle(true)
	if not page then c.W.UI.OpenSettings("driving") w:advance(1) end -- (Driving is made when a driver first asks for it)
	c.W.UI.OpenSettings(page)
	w:advance(1)
	return w, c, c.W.UI.settings
end
local function row(c, arg, id)
	local p = c.W.Mod("UI.Settings.Rows").Shown(arg, c.W.Mod(arg == "driving" and "UI.Settings.Pages" or "UI.Settings.Rows"))
	return p.rows[id]
end

for _, page in ipairs({ { "riding", RIDING }, { "driving", DRIVING } }) do
	test("v300 settings: rows of " .. page[1] .. " that wait for Advanced mode: gone in Simple, all there in Advanced", function()
		local w, c = open(true, page[1])
		for _, id in ipairs(page[2]) do eq(row(c, page[1], id):IsVisible(), false, id .. " in Simple") end
		c.W.SetAdvanced(true)
		w:advance(1)
		for _, id in ipairs(page[2]) do
			local r = row(c, page[1], id)
			ok(r:IsShown() and r.group:IsShown(), id .. " in Advanced")
		end
		c.W.SetAdvanced(false)
		w:advance(1)
		for _, id in ipairs(page[2]) do eq(row(c, page[1], id):IsVisible(), false, id .. " in Simple again") end
		T.clean(w)
	end)
end

test("v300 settings: what was chosen in Advanced goes on in Simple", function()
	local w, c = open(false, "riding")
	local Rows, Pages = c.W.Mod("UI.Settings.Rows"), c.W.Mod("UI.Settings.Pages")
	c.W.UI.Act(Rows, "set", { id = "listButtons", on = true })
	c.W.UI.Act(Rows, "set", { id = "ballerShades", on = false })
	c.W.Drive.SetOpt("guildHouse", true)
	c.W.Char().badge = "star"
	c.W.SetAdvanced(false)
	w:advance(1)
	eq(Rows.Value("listButtons"), true)
	eq(Rows.Value("ballerShades"), false)
	eq(Pages.Value("drive.guildHouse"), true)
	eq(c.W.Char().badge, "star")
	T.clean(w)
end)

test("v300 settings: the search in Simple finds each of the fifteen and says that they are in Advanced", function()
	local w, c, st = open(true)
	local Find = c.W.Mod("UI.Settings.Find")
	for page, ids in pairs({ riding = RIDING, driving = DRIVING }) do
		for _, id in ipairs(ids) do
			local r, hit = row(c, page, id), nil
			for _, m in ipairs(Find.Data({ find = r.titleText }).rows) do if m.m.rec and m.m.rec.frame == r then hit = m end end
			ok(hit, id .. " is found by its name: " .. tostring(r.titleText))
			ok(hit.m.adv, id .. " waits for Advanced")
			ok(hit.where:find("Advanced", 1, true), id .. ": " .. hit.where)
		end
	end
	-- a match of these leads to the switch, at the end of the first page
	c.W.Mod("UI.Settings.Panel").openResult(Find.Data({ find = "Easy pickups" }).rows[1].m)
	w:advance(1)
	ok(c:onScreen(st.find.advQuick), "the Advanced mode switch is in view")
	c.W.SetAdvanced(true)
	w:advance(1)
	for _, m in ipairs(Find.Data({ find = "Easy pickups" }).rows) do ok(not m.m.adv, "in Advanced it is an ordinary match") end
	T.clean(w)
end)

test("v300 settings: Advanced mode stands last on the first page, stays under the mouse when it is switched, and is last on This window", function()
	local w, c, st = open(true)
	local f = st.find
	local last = f.groups[#f.groups]
	eq(last.rows[1], f.advQuick, "the last group")
	for i = 1, #f.groups - 1 do
		if f.groups[i]:IsShown() then ok(f.groups[i]:GetBottom() > last:GetTop(), "group " .. i .. " stands over it") end
	end
	f.home:ScrollTo(1e6, true)
	for _, want in ipairs({ true, false, true }) do
		ok(c:onScreen(f.advQuick.switch), "in view")
		c:clickOn(f.advQuick.switch)
		w:advance(1)
		eq(c.W.Advanced(), want)
	end
	ok(c:onScreen(f.advQuick.switch), "still in view")
	local groups = c.W.Mod("UI.Settings.ThemePicker").Data("window").groups
	eq(groups[#groups].rows[1].id, "advanced")
	T.clean(w)
end)

test("v300 settings: OpenMap is a line of the tip, not of the row", function()
	local w, c = open(true, "map")
	eq(#c:findText("OpenMap"), 0, "nothing on the page")
	local r = row(c, "map", "mapPins")
	local tip = r.wuberTip.text
	if type(tip) == "function" then tip = tip(r) end
	ok(tip:find("Best with OpenMap: not installed", 1, true), tip)
	T.clean(w)
end)
