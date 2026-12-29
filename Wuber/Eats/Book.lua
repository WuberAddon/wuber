-- Module: Eats.Book
-- Purpose: Wuber Eats' own book (#1282): what a Mage earned and delivered, what a buyer spent and got, and the last
--   deliveries, so Eats has the profit and the history rides have in Trips and Earnings. Written once per order, on
--   EATS "delivered" (the hand-over's proof or the buyer's "I got it"), never for an order that ended another way. The money
--   is the order's own fee: Wuber cannot see a tip. Kept apart from the rides: Eats never calls W.AddTrip.
-- API: Eats.BookSum, Eats.BookLog, Eats.BookHas, Eats.BOOK_MAX
-- Internals: KEEP_DAYS, open, side, stamp, dayOf, book, num, write, rate, delivered
-- Uses: Eats.Core, Eats.Switch, Eats.Order, Eats.Handover
-- Later: UI.Eats.Tab (the Eats tab draws it)
-- Events: listens Listen EATS; fires EATS ("book": an order was written, or its stars came)
-- Standalone: no
-- Test: tests/eats/book_test.lua
-- From: new (#1282)
--
-- Saved (the account, as W.db.rides): WuberDB.eatsBook = {
--   log = { { at = time(), side = "mage" | "buyer", who = the other player's name, rows = { { item, stacks } }, fee, stars } },
--     oldest first, at most Eats.BOOK_MAX,
--   days = { [day number] = { mage = { n, fee }, buyer = { n, fee } } } for the last KEEP_DAYS days,
--   all = { mage = { n, fee }, buyer = { n, fee } } }.
-- Never a position or a zone, never an order id.
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Book", { "Eats.Core", "Eats.Switch", "Eats.Order", "Eats.Handover" })
if not Eats.ENABLED then return end

Eats.BOOK_MAX = 100 -- the deliveries kept one by one (as many as Trips keeps rides); the sums go on past it
local KEEP_DAYS = 31

local open = {} -- order id -> its line in the log, while its stars can still come (session only)

local function num(v)
	v = tonumber(W.Plain(v))
	return (v and v > 0 and v < 2 ^ 53) and math.floor(v) or 0
end

local function stamp()
	if type(time) == "function" then
		local ok, v = pcall(time)
		if ok and type(v) == "number" then return v end
	end
	return 0
end

local function dayOf(at)
	local ok, day, _, wday = pcall(W.DayInfo, at)
	if ok and type(day) == "number" then return day, wday end
	return math.floor(at / 86400), nil
end

-- "mage" and "buyer": food and water (the Eats tab); "pmage" and "pbuyer": portals (Drive, Ride), kept apart
local SIDES = { mage = "mage", buyer = "buyer", pmage = "pmage", pbuyer = "pbuyer" }
local function side(v) return SIDES[v] or "buyer" end

-- the saved book; create: made on the first delivery (nothing is saved for a player who never uses Wuber Eats)
local function book(create)
	local db = W.db
	if type(db) ~= "table" then return nil end
	local b = db.eatsBook
	if type(b) ~= "table" then
		if not create then return nil end
		b = {}
		db.eatsBook = b
	end
	for _, k in ipairs({ "log", "days", "all" }) do
		if type(b[k]) ~= "table" then b[k] = {} end
	end
	return b
end

local function add(t, key, fee)
	if type(t[key]) ~= "table" then t[key] = {} end
	local s = t[key]
	s.n, s.fee = num(s.n) + 1, num(s.fee) + fee
end

local function write(o)
	local b = book(true)
	if not b then return end
	local mage = o.role == "mage"
	local at, fee, who = stamp(), num(o.fee), side((Eats.KindOf(o) == "portal" and "p" or "") .. (mage and "mage" or "buyer"))
	local rows = {}
	for i, r in ipairs(o.rows or {}) do rows[i] = { item = r.item, stacks = num(r.stacks) } end
	local line = { at = at, side = who, who = tostring((mage and o.buyerName or o.mageName) or "?"), rows = rows, fee = fee }
	b.log[#b.log + 1] = line
	while #b.log > Eats.BOOK_MAX do table.remove(b.log, 1) end
	local day = dayOf(at)
	for k in pairs(b.days) do
		if type(k) ~= "number" or k <= day - KEEP_DAYS then b.days[k] = nil end
	end
	if type(b.days[day]) ~= "table" then b.days[day] = {} end
	add(b.days[day], who, fee)
	add(b.all, who, fee)
	open[o.id] = line
	W.Fire("EATS", "book")
end

-- the stars of a line written this session: given by the buyer, or heard by the Mage
local function rate()
	local news = false
	for id, line in pairs(open) do
		local stars = num(Eats.Rated(id))
		if stars >= 1 and stars <= 5 then
			line.stars, open[id], news = stars, nil, true
		end
	end
	if news then W.Fire("EATS", "book") end
end

-- Eats.BookHas(side) -> true when the book has a delivery of that side ("mage": brought, "buyer": got)
function Eats.BookHas(who)
	local b = book(false)
	local s = b and b.all[side(who)]
	return type(s) == "table" and num(s.n) > 0
end

-- Eats.BookSum(side) -> { n, fee (ever), today = { n, fee }, week = { n, fee } (today and the 6 days before),
-- days = the same 7 days oldest first: { n, fee, wday (1 Sunday .. 7 Saturday, nil when the client cannot say) } }
function Eats.BookSum(who)
	who = side(who)
	local b = book(false) or { days = {}, all = {} }
	local function of(t)
		local s = type(t) == "table" and t[who] or nil
		if type(s) ~= "table" then return 0, 0 end
		return num(s.n), num(s.fee)
	end
	local n, fee = of(b.all)
	local out = { n = n, fee = fee, week = { n = 0, fee = 0 }, days = {} }
	local day, wday = dayOf(stamp())
	for back = 6, 0, -1 do
		local dn, df = of(b.days[day - back])
		local d = { n = dn, fee = df, wday = wday and ((wday - 1 - back) % 7 + 1) or nil }
		out.days[#out.days + 1] = d
		out.week.n, out.week.fee = out.week.n + dn, out.week.fee + df
	end
	out.today = { n = out.days[7].n, fee = out.days[7].fee }
	return out
end

-- Eats.BookLog(side) -> that side's saved deliveries, newest first (the saved lines themselves: read only)
function Eats.BookLog(who)
	who = side(who)
	local out, b = {}, book(false)
	for i = b and #b.log or 0, 1, -1 do
		local line = b.log[i]
		if type(line) == "table" and line.side == who then out[#out + 1] = line end
	end
	return out
end

W.Listen("EATS", function(what, id)
	if what == "book" then return end
	if what == "delivered" then
		Eats.Safe("book", function()
			local o = Eats.Order(id)
			if o and o.state == "delivered" and not open[o.id] then write(o) end
		end)
	elseif next(open) ~= nil then
		Eats.Safe("book-stars", rate)
	end
end)
Mod.write = write
