-- The mouse-over text of the big button's Skip / Gift ride pill (main window and small console), and that
-- what it says is what the click does. Daylight UI is on.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local DRIVER, RIDER = "Ana Smith", "Wuber TestCharacter"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local SKIP = {
	"Skip this rider",
	"Takes Wuber off your list.",
	"No whisper, no charge. If they use Wuber, they see you can't take the ride. They can ask again.",
	"Shift-click: skip and block them.",
}
local GIFT = {
	"Gift this ride",
	"Wuber pays no fare for this ride.",
	"No pay reminder, nobody is blocked. They're told you gifted it: in Wuber if they booked there, or by whisper if they whispered you.",
	"Adds no earnings. If they use Wuber, it can still count toward your rank.",
}

local TL = dofile(T.dir .. "/../tools/preview/textlayout.lua")

local function scene(scale)
	local w = H.NewWorld({})
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	Daylight.attach(H, w, d, { unitFrames = true, flightTimer = false })
	d.env.UIParent:SetScale(scale)
	w:advance(15)
	d.W.Drive.SetOpen(true)
	w:advance(8)
	ok(r.W.RequestRide(key(DRIVER)), "requested")
	w:advance(9)
	d.W.db.advanced = true
	d.W.Fire("SETTINGS", "advanced")
	w:advance(2)
	local DR = d.W.Drive
	local c = DR.customers[key(RIDER)]
	ok(c and c.wuberRide, "the driver took the Wuber ride")
	H.textMetrics = TL -- the shipped fonts' widths, so the card wraps as in game (put back by done)
	return { w = w, d = d, r = r, DR = DR, c = c }
end

-- the mouse over a pill: the words of the card that comes up, and the card
local function hover(s, pill)
	s.d:moveMouse(0, 0)
	s.w:advance(1)
	eq(s.d:hoverOn(pill), pill, "nothing covers the pill")
	s.w:advance(1)
	local card = s.d.env.WuberTip
	ok(card and card:IsShown() and s.d.W.Theme.TipOwner() == pill, "its card is up")
	local out = {}
	for _, fs in ipairs(card.shown) do out[#out + 1] = fs:GetText() end
	return out, card
end

local function done(s)
	H.textMetrics = nil
	T.clean(s.w)
end

local function reads(got, want, where)
	eq(table.concat(got, "\n"), table.concat(want, "\n"), where)
end

local function onScreen(s, card, where)
	for i, fs in ipairs(card.shown) do
		ok(not fs:IsTruncated(), where .. ": line " .. i .. " is whole")
		ok(fs:GetRight() <= card:GetRight() + 1 and fs:GetBottom() >= card:GetBottom() - 1, where .. ": line " .. i .. " is inside the card")
	end
	ok(card.shown[3]:GetNumLines() > 1, where .. ": a long line wraps")
	local sw, sh = s.d.env.UIParent:GetWidth(), s.d.env.UIParent:GetHeight()
	ok(card:GetLeft() >= -1 and card:GetBottom() >= -1 and card:GetRight() <= sw + 1 and card:GetTop() <= sh + 1,
		where .. ": the whole card is on the screen")
end

local function both(s, want, label, where, miniField)
	local d, Dr = s.d, s.d.W.Driver
	d.env.WuberFrame:Hide()
	s.w:advance(2)
	local mini = d.env.WuberDriveMini
	local mbtn = mini[miniField or "skip"]
	ok(mbtn and mbtn:IsShown(), where .. ": driving bar icon button is shown")
	local got, card = hover(s, mbtn)
	reads(got, want, where .. ": small console")
	onScreen(s, card, where .. ": small console")
	d.W.UI.Show("drive")
	s.w:advance(2)
	local con = Dr.ui.console
	eq(con.skip.label:GetText(), label, where .. ": window word")
	got, card = hover(s, con.skip)
	reads(got, want, where .. ": main window")
	onScreen(s, card, where .. ": main window")
end

local function underWay(s)
	s.DR.SetState(s.c, "summoning")
	s.c.tries = 1
	s.DR.Changed()
	s.w:advance(3)
	s.w:move(RIDER, "Undercity")
	s.w:advance(30)
end

for _, scale in ipairs({ 1.0, 2.2 }) do
	test("pill tip: Skip and Gift ride say what they do, on the window and the small console, at x" .. scale, function()
		local s = scene(scale)
		both(s, SKIP, "Skip", "skip x" .. scale, "skip")
		underWay(s)
		both(s, GIFT, "Gift ride", "gift x" .. scale, "gift")
		done(s)
	end)
end

test("pill tip: a gifted ride adds no earnings and no ride count, and a Wuber rider's arrival counts for the rank", function()
	local s = scene(1)
	local n = s.d.W.Drive.RankCount()
	s.DR.SetState(s.c, "summoning")
	s.c.tries = 1
	ok(s.DR.GiftRide(s.c), "gifted")
	s.w:advance(3)
	s.w:move(RIDER, "Undercity")
	s.w:advance(30)
	eq(s.DR.session.copper, 0, "no earnings")
	eq(s.DR.session.rides, 0, "no ride in the session's count")
	eq(s.d.W.Drive.RankCount(), n + 1, "the rank count")
	done(s)
end)
